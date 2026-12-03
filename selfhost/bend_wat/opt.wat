;; ============================================================================
;; opt.wat — Flat-IR -O2 Optimizer & SIMD128 Loop Recognizer
;; Part of selfhost/bend_wat (concatenated inside a single (module ...))
;;
;; Passes (run when opt_lvl >= 2):
;;   1. Constant folding (i32 + f32), algebraic identities (x+0, x*1, x*2^k ->
;;      x<<k, x/2^k -> x>>k, x%2^k -> x&(2^k-1)), constant branch folding,
;;      dead pure IR_SEQ elimination, branchless select marking (IR_IF.d = 1).
;;   2. Single-def constant & copy propagation + dead-let elimination.
;;   3. Self-tail-call detection (FN_FLAG_SELF_TCO = 4) for loop+br codegen.
;;   4. Counted array map/reduction SIMD128 (i32x4 / f32x4) loop recognition
;;      (FN_FLAG_SIMD_LOOP = 8, descriptor at $OPT_SIMD_DESC + fid*64).
;; ============================================================================

  ;; Scratch regions inside unused tail of $IR_BASE (0x00C70000..0x00CD0000)
  (global $OPT_LOCAL_KIND i32 (i32.const 0x00C70000)) ;; 4096 * 4B
  (global $OPT_LOCAL_VAL  i32 (i32.const 0x00C74000)) ;; 4096 * 4B
  (global $OPT_USE_CNT    i32 (i32.const 0x00C78000)) ;; 4096 * 4B
  (global $OPT_DEF_CNT    i32 (i32.const 0x00C7C000)) ;; 4096 * 4B
  (global $OPT_SIMD_DESC  i32 (i32.const 0x00C80000)) ;; 2048 * 64B
  (global $OPT_LET_ENV    i32 (i32.const 0x00CA0000)) ;; 4096 * 4B

  ;; Function flags bits (stored in IR_FNS_BASE[fid].flags offset=16)
  (global $FN_FLAG_SELF_TCO  i32 (i32.const 4))
  (global $FN_FLAG_SIMD_LOOP i32 (i32.const 8))

  (global $opt_cur_fid   (mut i32) (i32.const 0))
  (global $opt_cur_arity (mut i32) (i32.const 0))
  (global $opt_cur_nlocs (mut i32) (i32.const 0))
  (global $opt_has_self  (mut i32) (i32.const 0))
  (global $opt_simd_is_f32 (mut i32) (i32.const 0))
  (global $opt_simd_idx_loc (mut i32) (i32.const 0))
  (global $opt_simd_dst_loc (mut i32) (i32.const -1))

  ;; Small helpers for IR node fields
  (func $opt_op (param $id i32) (result i32) (i32.load (call $ir_off (local.get $id))))
  (func $opt_a  (param $id i32) (result i32) (i32.load offset=4 (call $ir_off (local.get $id))))
  (func $opt_b  (param $id i32) (result i32) (i32.load offset=8 (call $ir_off (local.get $id))))
  (func $opt_c  (param $id i32) (result i32) (i32.load offset=12 (call $ir_off (local.get $id))))
  (func $opt_d  (param $id i32) (result i32) (i32.load offset=16 (call $ir_off (local.get $id))))
  (func $opt_nx (param $id i32) (result i32) (i32.load offset=20 (call $ir_off (local.get $id))))

  (func $opt_is_pow2 (param $v i32) (result i32)
    (i32.and
      (i32.gt_u (local.get $v) (i32.const 1))
      (i32.eqz (i32.and (local.get $v) (i32.sub (local.get $v) (i32.const 1)))))
  )

  ;; Check if IR expression is pure (no side effects, no traps)
  (func $opt_is_pure (param $id i32) (result i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 1))))
    (local.set $op (call $opt_op (local.get $id)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 1))
                (i32.or (i32.eq (local.get $op) (i32.const 2))
                        (i32.eq (local.get $op) (i32.const 13))))
      (then (return (i32.const 1))))
    (local.set $a (call $opt_a (local.get $id)))
    (local.set $b (call $opt_b (local.get $id)))
    (local.set $c (call $opt_c (local.get $id)))
    ;; IR_BINOP
    (if (i32.eq (local.get $op) (i32.const 5))
      (then
        (if (i32.eq (local.get $a) (i32.const 40)) (then (return (i32.const 0))))
        (if (i32.or (i32.eq (local.get $a) (i32.const 3)) (i32.eq (local.get $a) (i32.const 4)))
          (then
            ;; div_u / rem_u only pure if rhs is nonzero constant
            (if (i32.eqz (i32.and (i32.eq (call $opt_op (local.get $c)) (i32.const 1))
                                  (i32.ne (call $opt_a (local.get $c)) (i32.const 0))))
              (then (return (i32.const 0))))))
        (return (i32.and (call $opt_is_pure (local.get $b)) (call $opt_is_pure (local.get $c))))))
    ;; IR_UNOP
    (if (i32.eq (local.get $op) (i32.const 6))
      (then
        (if (i32.le_u (local.get $a) (i32.const 7))
          (then (return (call $opt_is_pure (local.get $b)))))
        (return (i32.const 0))))
    ;; IR_IF
    (if (i32.eq (local.get $op) (i32.const 7))
      (then
        (return (i32.and (call $opt_is_pure (local.get $a))
                         (i32.and (call $opt_is_pure (local.get $b))
                                  (call $opt_is_pure (local.get $c)))))))
    (i32.const 0)
  )

  ;; Count nodes (capped at 16) for branchless select heuristic
  (func $opt_node_cost (param $id i32) (result i32)
    (local $op i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 1))
                (i32.eq (local.get $op) (i32.const 2)))
      (then (return (i32.const 1))))
    (if (i32.eq (local.get $op) (i32.const 5))
      (then (return (i32.add (i32.const 1)
                      (i32.add (call $opt_node_cost (call $opt_b (local.get $id)))
                               (call $opt_node_cost (call $opt_c (local.get $id))))))))
    (if (i32.eq (local.get $op) (i32.const 6))
      (then (return (i32.add (i32.const 1) (call $opt_node_cost (call $opt_b (local.get $id)))))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then (return (i32.add (i32.const 2)
                      (i32.add (call $opt_node_cost (call $opt_a (local.get $id)))
                        (i32.add (call $opt_node_cost (call $opt_b (local.get $id)))
                                 (call $opt_node_cost (call $opt_c (local.get $id)))))))))
    (i32.const 16)
  )

  ;; Check if node produces a guaranteed 0/1 boolean value
  (func $opt_is_bool (param $id i32) (result i32)
    (local $op i32)
    (local $k i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (if (i32.eq (local.get $op) (i32.const 5))
      (then
        (local.set $k (call $opt_a (local.get $id)))
        (if (i32.and (i32.ge_u (local.get $k) (i32.const 10)) (i32.le_u (local.get $k) (i32.const 17)))
          (then (return (i32.const 1))))
        (if (i32.and (i32.ge_u (local.get $k) (i32.const 24)) (i32.le_u (local.get $k) (i32.const 29)))
          (then (return (i32.const 1))))))
    (if (i32.and (i32.eq (local.get $op) (i32.const 6)) (i32.eq (call $opt_a (local.get $id)) (i32.const 2)))
      (then (return (i32.const 1))))
    (i32.const 0)
  )

  ;; ==========================================================================
  ;; Pass 1: Constant Folding, Algebraic Identities & Branch Folding
  ;; ==========================================================================

  (func $opt_fold_list (param $head i32) (result i32)
    (local $cur i32)
    (local $nxt i32)
    (local $f i32)
    (local $out_h i32)
    (local $out_t i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (local.set $nxt (call $opt_nx (local.get $cur)))
        (call $ir_set_next (local.get $cur) (i32.const 0))
        (local.set $f (call $opt_fold (local.get $cur)))
        (call $ir_set_next (local.get $f) (i32.const 0))
        (if (i32.eqz (local.get $out_h))
          (then (local.set $out_h (local.get $f)))
          (else (call $ir_set_next (local.get $out_t) (local.get $f))))
        (local.set $out_t (local.get $f))
        (local.set $cur (local.get $nxt))
        (br $lp)
      )
    )
    (local.get $out_h)
  )

  (func $opt_fold_binop_const (param $k i32) (param $lv i32) (param $rv i32) (result i32)
    (local $lf f32)
    (local $rf f32)
    ;; i32 ops 0..15
    (if (i32.eq (local.get $k) (i32.const 0))  (then (return (i32.add (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 1))  (then (return (i32.sub (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 2))  (then (return (i32.mul (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 3))  (then (return (i32.div_u (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 4))  (then (return (i32.rem_u (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 5))  (then (return (i32.and (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 6))  (then (return (i32.or  (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 7))  (then (return (i32.xor (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 8))  (then (return (i32.shl (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 9))  (then (return (i32.shr_u (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 10)) (then (return (i32.eq (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 11)) (then (return (i32.ne (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 12)) (then (return (i32.lt_u (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 13)) (then (return (i32.le_u (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 14)) (then (return (i32.gt_u (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 15)) (then (return (i32.ge_u (local.get $lv) (local.get $rv)))))
    (if (i32.eq (local.get $k) (i32.const 16)) (then (return (i32.and (i32.ne (local.get $lv) (i32.const 0)) (i32.ne (local.get $rv) (i32.const 0))))))
    (if (i32.eq (local.get $k) (i32.const 17)) (then (return (i32.or  (i32.ne (local.get $lv) (i32.const 0)) (i32.ne (local.get $rv) (i32.const 0))))))
    ;; f32 ops 20..29
    (local.set $lf (f32.reinterpret_i32 (local.get $lv)))
    (local.set $rf (f32.reinterpret_i32 (local.get $rv)))
    (if (i32.eq (local.get $k) (i32.const 20)) (then (return (i32.reinterpret_f32 (f32.add (local.get $lf) (local.get $rf))))))
    (if (i32.eq (local.get $k) (i32.const 21)) (then (return (i32.reinterpret_f32 (f32.sub (local.get $lf) (local.get $rf))))))
    (if (i32.eq (local.get $k) (i32.const 22)) (then (return (i32.reinterpret_f32 (f32.mul (local.get $lf) (local.get $rf))))))
    (if (i32.eq (local.get $k) (i32.const 23)) (then (return (i32.reinterpret_f32 (f32.div (local.get $lf) (local.get $rf))))))
    (if (i32.eq (local.get $k) (i32.const 24)) (then (return (f32.eq (local.get $lf) (local.get $rf)))))
    (if (i32.eq (local.get $k) (i32.const 25)) (then (return (f32.ne (local.get $lf) (local.get $rf)))))
    (if (i32.eq (local.get $k) (i32.const 26)) (then (return (f32.lt (local.get $lf) (local.get $rf)))))
    (if (i32.eq (local.get $k) (i32.const 27)) (then (return (f32.le (local.get $lf) (local.get $rf)))))
    (if (i32.eq (local.get $k) (i32.const 28)) (then (return (f32.gt (local.get $lf) (local.get $rf)))))
    (if (i32.eq (local.get $k) (i32.const 29)) (then (return (f32.ge (local.get $lf) (local.get $rf)))))
    (i32.const 0)
  )

  (func $opt_fold (param $id i32) (result i32)
    (local $off i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $d i32)
    (local $lb i32)
    (local $rb i32)
    (local $lv i32)
    (local $rv i32)

    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $off (call $ir_off (local.get $id)))
    (local.set $op (i32.load          (local.get $off)))
    (local.set $a  (i32.load offset=4 (local.get $off)))
    (local.set $b  (i32.load offset=8 (local.get $off)))
    (local.set $c  (i32.load offset=12 (local.get $off)))
    (local.set $d  (i32.load offset=16 (local.get $off)))

    ;; 3: IR_LOCAL_SET(lidx, val, body)
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (i32.store offset=8  (local.get $off) (call $opt_fold (local.get $b)))
        (i32.store offset=12 (local.get $off) (call $opt_fold (local.get $c)))
        (return (local.get $id))))

    ;; 4: IR_SEQ(first, second)
    (if (i32.eq (local.get $op) (i32.const 4))
      (then
        (local.set $a (call $opt_fold (local.get $a)))
        (local.set $b (call $opt_fold (local.get $b)))
        (if (call $opt_is_pure (local.get $a))
          (then (return (local.get $b))))
        (i32.store offset=4 (local.get $off) (local.get $a))
        (i32.store offset=8 (local.get $off) (local.get $b))
        (return (local.get $id))))

    ;; 5: IR_BINOP(kind, lhs, rhs)
    (if (i32.eq (local.get $op) (i32.const 5))
      (then
        (local.set $b (call $opt_fold (local.get $b)))
        (local.set $c (call $opt_fold (local.get $c)))
        (i32.store offset=8  (local.get $off) (local.get $b))
        (i32.store offset=12 (local.get $off) (local.get $c))
        (if (i32.eq (local.get $a) (i32.const 40)) (then (return (local.get $id))))

        (local.set $lb (i32.eq (call $opt_op (local.get $b)) (i32.const 1)))
        (local.set $rb (i32.eq (call $opt_op (local.get $c)) (i32.const 1)))
        (if (local.get $lb) (then (local.set $lv (call $opt_a (local.get $b)))))
        (if (local.get $rb) (then (local.set $rv (call $opt_a (local.get $c)))))

        ;; Both constants -> fold!
        (if (i32.and (local.get $lb) (local.get $rb))
          (then
            (if (i32.or (i32.and (i32.ne (local.get $a) (i32.const 3)) (i32.ne (local.get $a) (i32.const 4)))
                        (i32.ne (local.get $rv) (i32.const 0)))
              (then
                (return (call $ir_new (i32.const 1)
                          (call $opt_fold_binop_const (local.get $a) (local.get $lv) (local.get $rv))
                          (i32.const 0) (i32.const 0) (i32.const 0)))))))

        ;; Algebraic identities (i32)
        ;; add: x + 0 -> x, 0 + x -> x
        (if (i32.eq (local.get $a) (i32.const 0))
          (then
            (if (i32.and (local.get $rb) (i32.eqz (local.get $rv))) (then (return (local.get $b))))
            (if (i32.and (local.get $lb) (i32.eqz (local.get $lv))) (then (return (local.get $c))))))
        ;; sub: x - 0 -> x, x - x -> 0 (same local)
        (if (i32.eq (local.get $a) (i32.const 1))
          (then
            (if (i32.and (local.get $rb) (i32.eqz (local.get $rv))) (then (return (local.get $b))))
            (if (i32.and (i32.eq (call $opt_op (local.get $b)) (i32.const 2))
                         (i32.and (i32.eq (call $opt_op (local.get $c)) (i32.const 2))
                                  (i32.eq (call $opt_a (local.get $b)) (call $opt_a (local.get $c)))))
              (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))))
        ;; mul: x * 0 -> 0, x * 1 -> x, x * 2^k -> x << k
        (if (i32.eq (local.get $a) (i32.const 2))
          (then
            (if (local.get $rb)
              (then
                (if (i32.and (i32.eqz (local.get $rv)) (call $opt_is_pure (local.get $b)))
                  (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
                (if (i32.eq (local.get $rv) (i32.const 1)) (then (return (local.get $b))))
                (if (call $opt_is_pow2 (local.get $rv))
                  (then
                    (i32.store offset=4 (local.get $off) (i32.const 8)) ;; shl
                    (i32.store offset=12 (local.get $off)
                      (call $ir_new (i32.const 1) (i32.ctz (local.get $rv)) (i32.const 0) (i32.const 0) (i32.const 0)))
                    (return (local.get $id))))))
            (if (local.get $lb)
              (then
                (if (i32.and (i32.eqz (local.get $lv)) (call $opt_is_pure (local.get $c)))
                  (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
                (if (i32.eq (local.get $lv) (i32.const 1)) (then (return (local.get $c))))
                (if (call $opt_is_pow2 (local.get $lv))
                  (then
                    (i32.store offset=4 (local.get $off) (i32.const 8)) ;; shl
                    (i32.store offset=8 (local.get $off) (local.get $c))
                    (i32.store offset=12 (local.get $off)
                      (call $ir_new (i32.const 1) (i32.ctz (local.get $lv)) (i32.const 0) (i32.const 0) (i32.const 0)))
                    (return (local.get $id))))))))
        ;; div_u: x / 1 -> x, x / 2^k -> x >> k
        (if (i32.and (i32.eq (local.get $a) (i32.const 3)) (local.get $rb))
          (then
            (if (i32.eq (local.get $rv) (i32.const 1)) (then (return (local.get $b))))
            (if (call $opt_is_pow2 (local.get $rv))
              (then
                (i32.store offset=4 (local.get $off) (i32.const 9)) ;; shr_u
                (i32.store offset=12 (local.get $off)
                  (call $ir_new (i32.const 1) (i32.ctz (local.get $rv)) (i32.const 0) (i32.const 0) (i32.const 0)))
                (return (local.get $id))))))
        ;; rem_u: x % 1 -> 0 (pure), x % 2^k -> x & (2^k - 1)
        (if (i32.and (i32.eq (local.get $a) (i32.const 4)) (local.get $rb))
          (then
            (if (i32.and (i32.eq (local.get $rv) (i32.const 1)) (call $opt_is_pure (local.get $b)))
              (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
            (if (call $opt_is_pow2 (local.get $rv))
              (then
                (i32.store offset=4 (local.get $off) (i32.const 5)) ;; and
                (i32.store offset=12 (local.get $off)
                  (call $ir_new (i32.const 1) (i32.sub (local.get $rv) (i32.const 1)) (i32.const 0) (i32.const 0) (i32.const 0)))
                (return (local.get $id))))))
        ;; and: x & 0 -> 0 (pure), x & -1 -> x
        (if (i32.eq (local.get $a) (i32.const 5))
          (then
            (if (i32.and (local.get $rb) (i32.eqz (local.get $rv)))
              (then (if (call $opt_is_pure (local.get $b)) (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))))
            (if (i32.and (local.get $rb) (i32.eq (local.get $rv) (i32.const -1))) (then (return (local.get $b))))
            (if (i32.and (local.get $lb) (i32.eq (local.get $lv) (i32.const -1))) (then (return (local.get $c))))))
        ;; or / xor / shl / shr_u with 0
        (if (i32.or (i32.eq (local.get $a) (i32.const 6)) (i32.eq (local.get $a) (i32.const 7)))
          (then
            (if (i32.and (local.get $rb) (i32.eqz (local.get $rv))) (then (return (local.get $b))))
            (if (i32.and (local.get $lb) (i32.eqz (local.get $lv))) (then (return (local.get $c))))))
        (if (i32.or (i32.eq (local.get $a) (i32.const 8)) (i32.eq (local.get $a) (i32.const 9)))
          (then
            (if (i32.and (local.get $rb) (i32.eqz (local.get $rv))) (then (return (local.get $b))))))
        ;; f32.mul by 1.0 (0x3f800000), f32.div by 1.0
        (if (i32.eq (local.get $a) (i32.const 22))
          (then
            (if (i32.and (local.get $rb) (i32.eq (local.get $rv) (i32.const 0x3f800000))) (then (return (local.get $b))))
            (if (i32.and (local.get $lb) (i32.eq (local.get $lv) (i32.const 0x3f800000))) (then (return (local.get $c))))))
        (if (i32.and (i32.eq (local.get $a) (i32.const 23)) (i32.and (local.get $rb) (i32.eq (local.get $rv) (i32.const 0x3f800000))))
          (then (return (local.get $b))))
        (return (local.get $id))))

    ;; 6: IR_UNOP(kind, operand)
    (if (i32.eq (local.get $op) (i32.const 6))
      (then
        (local.set $b (call $opt_fold (local.get $b)))
        (i32.store offset=8 (local.get $off) (local.get $b))
        (if (i32.eq (call $opt_op (local.get $b)) (i32.const 1))
          (then
            (local.set $lv (call $opt_a (local.get $b)))
            (if (i32.eq (local.get $a) (i32.const 0)) (then (return (call $ir_new (i32.const 1) (i32.sub (i32.const 0) (local.get $lv)) (i32.const 0) (i32.const 0) (i32.const 0)))))
            (if (i32.eq (local.get $a) (i32.const 1)) (then (return (call $ir_new (i32.const 1) (i32.xor (local.get $lv) (i32.const -1)) (i32.const 0) (i32.const 0) (i32.const 0)))))
            (if (i32.eq (local.get $a) (i32.const 2)) (then (return (call $ir_new (i32.const 1) (i32.eqz (local.get $lv)) (i32.const 0) (i32.const 0) (i32.const 0)))))
            (if (i32.eq (local.get $a) (i32.const 3)) (then (return (call $ir_new (i32.const 1) (i32.reinterpret_f32 (f32.neg (f32.reinterpret_i32 (local.get $lv)))) (i32.const 0) (i32.const 0) (i32.const 0)))))
            (if (i32.eq (local.get $a) (i32.const 4)) (then (return (call $ir_new (i32.const 1) (i32.reinterpret_f32 (f32.sqrt (f32.reinterpret_i32 (local.get $lv)))) (i32.const 0) (i32.const 0) (i32.const 0)))))
            (if (i32.eq (local.get $a) (i32.const 5)) (then (return (call $ir_new (i32.const 1) (i32.reinterpret_f32 (f32.abs (f32.reinterpret_i32 (local.get $lv)))) (i32.const 0) (i32.const 0) (i32.const 0)))))
            (if (i32.eq (local.get $a) (i32.const 6)) (then (return (call $ir_new (i32.const 1) (i32.reinterpret_f32 (f32.floor (f32.reinterpret_i32 (local.get $lv)))) (i32.const 0) (i32.const 0) (i32.const 0)))))
            (if (i32.eq (local.get $a) (i32.const 7)) (then (return (call $ir_new (i32.const 1) (i32.reinterpret_f32 (f32.convert_i32_u (local.get $lv))) (i32.const 0) (i32.const 0) (i32.const 0)))))))
        ;; Double neg / not
        (if (i32.and (i32.eq (call $opt_op (local.get $b)) (i32.const 6))
                     (i32.eq (call $opt_a (local.get $b)) (local.get $a)))
          (then
            (if (i32.or (i32.eq (local.get $a) (i32.const 0))
                        (i32.or (i32.eq (local.get $a) (i32.const 1)) (i32.eq (local.get $a) (i32.const 3))))
              (then (return (call $opt_b (local.get $b)))))))
        (return (local.get $id))))

    ;; 7: IR_IF(cond, then, else, flags)
    (if (i32.eq (local.get $op) (i32.const 7))
      (then
        (local.set $a (call $opt_fold (local.get $a)))
        (local.set $b (call $opt_fold (local.get $b)))
        (local.set $c (call $opt_fold (local.get $c)))
        ;; Constant branch folding!
        (if (i32.eq (call $opt_op (local.get $a)) (i32.const 1))
          (then
            (if (i32.ne (call $opt_a (local.get $a)) (i32.const 0))
              (then (return (local.get $b)))
              (else (return (local.get $c))))))
        ;; if (bool_cond) then 1 else 0 -> bool_cond
        (if (i32.and (call $opt_is_bool (local.get $a))
              (i32.and (i32.and (i32.eq (call $opt_op (local.get $b)) (i32.const 1)) (i32.eq (call $opt_a (local.get $b)) (i32.const 1)))
                       (i32.and (i32.eq (call $opt_op (local.get $c)) (i32.const 1)) (i32.eqz (call $opt_a (local.get $c))))))
          (then (return (local.get $a))))
        (i32.store offset=4  (local.get $off) (local.get $a))
        (i32.store offset=8  (local.get $off) (local.get $b))
        (i32.store offset=12 (local.get $off) (local.get $c))
        ;; Mark d=1 for branchless Wasm select (0x1b) when both arms are small & pure
        (if (i32.and (call $opt_is_pure (local.get $b))
              (i32.and (call $opt_is_pure (local.get $c))
                (i32.and (i32.le_u (call $opt_node_cost (local.get $b)) (i32.const 6))
                         (i32.le_u (call $opt_node_cost (local.get $c)) (i32.const 6)))))
          (then (i32.store offset=16 (local.get $off) (i32.const 1)))
          (else (i32.store offset=16 (local.get $off) (i32.const 0))))
        (return (local.get $id))))

    ;; 8: IR_CALL(fid, args_head, argc, is_tail)
    (if (i32.eq (local.get $op) (i32.const 8))
      (then
        (i32.store offset=8 (local.get $off) (call $opt_fold_list (local.get $b)))
        (return (local.get $id))))

    ;; 9: IR_CALL_CLOS(clos, args_head, argc, is_tail)
    (if (i32.eq (local.get $op) (i32.const 9))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_fold (local.get $a)))
        (i32.store offset=8 (local.get $off) (call $opt_fold_list (local.get $b)))
        (return (local.get $id))))

    ;; 10: IR_CTOR, 14: IR_CLOS
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14)))
      (then
        (i32.store offset=8 (local.get $off) (call $opt_fold_list (local.get $b)))
        (return (local.get $id))))

    ;; 11: IR_FIELD, 12: IR_TAG, 21: IR_STR_UNCONS
    (if (i32.or (i32.eq (local.get $op) (i32.const 11))
                (i32.or (i32.eq (local.get $op) (i32.const 12)) (i32.eq (local.get $op) (i32.const 21))))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_fold (local.get $a)))
        (return (local.get $id))))

    ;; 15: IR_ARR_NEW
    (if (i32.eq (local.get $op) (i32.const 15))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_fold_list (local.get $a)))
        (return (local.get $id))))

    ;; 16: IR_ARR_ALLOC, 17: IR_ARR_GET, 20: IR_ARR_PUSH
    (if (i32.or (i32.eq (local.get $op) (i32.const 16))
                (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_fold (local.get $a)))
        (i32.store offset=8 (local.get $off) (call $opt_fold (local.get $b)))
        (return (local.get $id))))

    ;; 18: IR_ARR_SET, 19: IR_ARR_SLICE
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then
        (i32.store offset=4  (local.get $off) (call $opt_fold (local.get $a)))
        (i32.store offset=8  (local.get $off) (call $opt_fold (local.get $b)))
        (i32.store offset=12 (local.get $off) (call $opt_fold (local.get $c)))
        (return (local.get $id))))

    (local.get $id)
  )

  ;; ==========================================================================
  ;; Pass 2: Use/Def Analysis, Constant/Copy Propagation & Dead-Let Elimination
  ;; ==========================================================================

  (func $opt_scan_list (param $head i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (call $opt_scan (local.get $cur))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
  )

  (func $opt_scan (param $id i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $d i32)
    (local $slot i32)

    (if (i32.eqz (local.get $id)) (then (return)))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (local.set $d  (call $opt_d  (local.get $id)))

    ;; 2: IR_LOCAL_GET
    (if (i32.eq (local.get $op) (i32.const 2))
      (then
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then
            (local.set $slot (i32.add (global.get $OPT_USE_CNT) (i32.shl (local.get $a) (i32.const 2))))
            (i32.store (local.get $slot) (i32.add (i32.load (local.get $slot)) (i32.const 1)))))
        (return)))

    ;; 3: IR_LOCAL_SET
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then
            (local.set $slot (i32.add (global.get $OPT_DEF_CNT) (i32.shl (local.get $a) (i32.const 2))))
            (i32.store (local.get $slot) (i32.add (i32.load (local.get $slot)) (i32.const 1)))
            ;; Record candidate const or copy definition
            (if (i32.eq (i32.load (local.get $slot)) (i32.const 1))
              (then
                (if (i32.eq (call $opt_op (local.get $b)) (i32.const 1))
                  (then
                    (i32.store (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $a) (i32.const 2))) (i32.const 1))
                    (i32.store (i32.add (global.get $OPT_LOCAL_VAL)  (i32.shl (local.get $a) (i32.const 2))) (call $opt_a (local.get $b)))))
                (if (i32.eq (call $opt_op (local.get $b)) (i32.const 2))
                  (then
                    (i32.store (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $a) (i32.const 2))) (i32.const 2))
                    (i32.store (i32.add (global.get $OPT_LOCAL_VAL)  (i32.shl (local.get $a) (i32.const 2))) (call $opt_a (local.get $b))))))
              (else
                ;; Multiple definitions: cannot propagate
                (i32.store (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $a) (i32.const 2))) (i32.const 0))))))
        (call $opt_scan (local.get $b))
        (call $opt_scan (local.get $c))
        (return)))

    ;; 4: IR_SEQ
    (if (i32.eq (local.get $op) (i32.const 4))
      (then (call $opt_scan (local.get $a)) (call $opt_scan (local.get $b)) (return)))

    ;; 5: IR_BINOP
    (if (i32.eq (local.get $op) (i32.const 5))
      (then (call $opt_scan (local.get $b)) (call $opt_scan (local.get $c)) (return)))

    ;; 6: IR_UNOP
    (if (i32.eq (local.get $op) (i32.const 6))
      (then (call $opt_scan (local.get $b)) (return)))

    ;; 7: IR_IF
    (if (i32.eq (local.get $op) (i32.const 7))
      (then (call $opt_scan (local.get $a)) (call $opt_scan (local.get $b)) (call $opt_scan (local.get $c)) (return)))

    ;; 8: IR_CALL (also detects self-tail-recursion!)
    (if (i32.eq (local.get $op) (i32.const 8))
      (then
        (if (i32.and (i32.eq (local.get $a) (global.get $opt_cur_fid)) (i32.ne (local.get $d) (i32.const 0)))
          (then (global.set $opt_has_self (i32.const 1))))
        (call $opt_scan_list (local.get $b))
        (return)))

    ;; 9: IR_CALL_CLOS
    (if (i32.eq (local.get $op) (i32.const 9))
      (then (call $opt_scan (local.get $a)) (call $opt_scan_list (local.get $b)) (return)))

    ;; 10: IR_CTOR, 14: IR_CLOS
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14)))
      (then (call $opt_scan_list (local.get $b)) (return)))

    ;; 11: IR_FIELD, 12: IR_TAG, 21: IR_STR_UNCONS
    (if (i32.or (i32.eq (local.get $op) (i32.const 11))
                (i32.or (i32.eq (local.get $op) (i32.const 12)) (i32.eq (local.get $op) (i32.const 21))))
      (then (call $opt_scan (local.get $a)) (return)))

    ;; 15: IR_ARR_NEW
    (if (i32.eq (local.get $op) (i32.const 15))
      (then (call $opt_scan_list (local.get $a)) (return)))

    ;; 16, 17, 20
    (if (i32.or (i32.eq (local.get $op) (i32.const 16))
                (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (call $opt_scan (local.get $a)) (call $opt_scan (local.get $b)) (return)))

    ;; 18, 19
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (call $opt_scan (local.get $a)) (call $opt_scan (local.get $b)) (call $opt_scan (local.get $c)) (return)))
  )

  (func $opt_subst_list (param $head i32) (result i32)
    (local $cur i32)
    (local $nxt i32)
    (local $f i32)
    (local $out_h i32)
    (local $out_t i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (local.set $nxt (call $opt_nx (local.get $cur)))
        (call $ir_set_next (local.get $cur) (i32.const 0))
        (local.set $f (call $opt_subst (local.get $cur)))
        (call $ir_set_next (local.get $f) (i32.const 0))
        (if (i32.eqz (local.get $out_h))
          (then (local.set $out_h (local.get $f)))
          (else (call $ir_set_next (local.get $out_t) (local.get $f))))
        (local.set $out_t (local.get $f))
        (local.set $cur (local.get $nxt))
        (br $lp)
      )
    )
    (local.get $out_h)
  )

  ;; Rewrite uses of single-def const/copy locals and eliminate dead IR_LOCAL_SET
  (func $opt_subst (param $id i32) (result i32)
    (local $off i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $kind i32)
    (local $val i32)
    (local $uc i32)

    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $off (call $ir_off (local.get $id)))
    (local.set $op (i32.load          (local.get $off)))
    (local.set $a  (i32.load offset=4 (local.get $off)))
    (local.set $b  (i32.load offset=8 (local.get $off)))
    (local.set $c  (i32.load offset=12 (local.get $off)))

    ;; 2: IR_LOCAL_GET(lidx)
    (if (i32.eq (local.get $op) (i32.const 2))
      (then
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then
            (local.set $kind (i32.load (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $a) (i32.const 2)))))
            (local.set $val  (i32.load (i32.add (global.get $OPT_LOCAL_VAL)  (i32.shl (local.get $a) (i32.const 2)))))
            (if (i32.eq (local.get $kind) (i32.const 1))
              (then (return (call $ir_new (i32.const 1) (local.get $val) (i32.const 0) (i32.const 0) (i32.const 0)))))
            (if (i32.eq (local.get $kind) (i32.const 2))
              (then (return (call $ir_new (i32.const 2) (local.get $val) (i32.const 0) (i32.const 0) (i32.const 0)))))))
        (return (local.get $id))))

    ;; 3: IR_LOCAL_SET(lidx, val, body)
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (local.set $b (call $opt_subst (local.get $b)))
        (local.set $c (call $opt_subst (local.get $c)))
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then
            (local.set $kind (i32.load (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $a) (i32.const 2)))))
            (local.set $uc   (i32.load (i32.add (global.get $OPT_USE_CNT)    (i32.shl (local.get $a) (i32.const 2)))))
            ;; Dead let (0 uses, or all uses substituted away)
            (if (i32.or (i32.eqz (local.get $uc))
                        (i32.or (i32.eq (local.get $kind) (i32.const 1)) (i32.eq (local.get $kind) (i32.const 2))))
              (then
                (if (call $opt_is_pure (local.get $b))
                  (then (return (local.get $c)))
                  (else (return (call $ir_new (i32.const 4) (local.get $b) (local.get $c) (i32.const 0) (i32.const 0)))))))))
        (i32.store offset=8  (local.get $off) (local.get $b))
        (i32.store offset=12 (local.get $off) (local.get $c))
        (return (local.get $id))))

    ;; 4: IR_SEQ
    (if (i32.eq (local.get $op) (i32.const 4))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_subst (local.get $a)))
        (i32.store offset=8 (local.get $off) (call $opt_subst (local.get $b)))
        (return (local.get $id))))

    ;; 5: IR_BINOP
    (if (i32.eq (local.get $op) (i32.const 5))
      (then
        (i32.store offset=8  (local.get $off) (call $opt_subst (local.get $b)))
        (i32.store offset=12 (local.get $off) (call $opt_subst (local.get $c)))
        (return (local.get $id))))

    ;; 6: IR_UNOP
    (if (i32.eq (local.get $op) (i32.const 6))
      (then
        (i32.store offset=8 (local.get $off) (call $opt_subst (local.get $b)))
        (return (local.get $id))))

    ;; 7: IR_IF
    (if (i32.eq (local.get $op) (i32.const 7))
      (then
        (i32.store offset=4  (local.get $off) (call $opt_subst (local.get $a)))
        (i32.store offset=8  (local.get $off) (call $opt_subst (local.get $b)))
        (i32.store offset=12 (local.get $off) (call $opt_subst (local.get $c)))
        (return (local.get $id))))

    ;; 8: IR_CALL
    (if (i32.eq (local.get $op) (i32.const 8))
      (then
        (i32.store offset=8 (local.get $off) (call $opt_subst_list (local.get $b)))
        (return (local.get $id))))

    ;; 9: IR_CALL_CLOS
    (if (i32.eq (local.get $op) (i32.const 9))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_subst (local.get $a)))
        (i32.store offset=8 (local.get $off) (call $opt_subst_list (local.get $b)))
        (return (local.get $id))))

    ;; 10, 14
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14)))
      (then
        (i32.store offset=8 (local.get $off) (call $opt_subst_list (local.get $b)))
        (return (local.get $id))))

    ;; 11, 12, 21
    (if (i32.or (i32.eq (local.get $op) (i32.const 11))
                (i32.or (i32.eq (local.get $op) (i32.const 12)) (i32.eq (local.get $op) (i32.const 21))))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_subst (local.get $a)))
        (return (local.get $id))))

    ;; 15
    (if (i32.eq (local.get $op) (i32.const 15))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_subst_list (local.get $a)))
        (return (local.get $id))))

    ;; 16, 17, 20
    (if (i32.or (i32.eq (local.get $op) (i32.const 16))
                (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_subst (local.get $a)))
        (i32.store offset=8 (local.get $off) (call $opt_subst (local.get $b)))
        (return (local.get $id))))

    ;; 18, 19
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then
        (i32.store offset=4  (local.get $off) (call $opt_subst (local.get $a)))
        (i32.store offset=8  (local.get $off) (call $opt_subst (local.get $b)))
        (i32.store offset=12 (local.get $off) (call $opt_subst (local.get $c)))
        (return (local.get $id))))

    (local.get $id)
  )

  ;; ==========================================================================
  ;; Pass 3: Small Leaf Function Inlining (enables constant folding of fl(),
  ;; branchless select for sel()/umin()/b2u(), zero-call prng()/asr8())
  ;; ==========================================================================

  (func $opt_inline_cost (param $id i32) (result i32)
    (local $op i32)
    (local $c1 i32)
    (local $c2 i32)
    (local $c3 i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 1))
                (i32.or (i32.eq (local.get $op) (i32.const 2)) (i32.eq (local.get $op) (i32.const 13))))
      (then (return (i32.const 1))))
    (if (i32.eq (local.get $op) (i32.const 3)) ;; IR_LOCAL_SET
      (then
        (local.set $c1 (call $opt_inline_cost (call $opt_b (local.get $id))))
        (local.set $c2 (call $opt_inline_cost (call $opt_c (local.get $id))))
        (return (i32.add (i32.const 1) (i32.add (local.get $c1) (local.get $c2))))))
    (if (i32.eq (local.get $op) (i32.const 4)) ;; IR_SEQ
      (then
        (return (i32.add (i32.const 1)
                  (i32.add (call $opt_inline_cost (call $opt_a (local.get $id)))
                           (call $opt_inline_cost (call $opt_b (local.get $id))))))))
    (if (i32.eq (local.get $op) (i32.const 5)) ;; IR_BINOP
      (then
        (return (i32.add (i32.const 1)
                  (i32.add (call $opt_inline_cost (call $opt_b (local.get $id)))
                           (call $opt_inline_cost (call $opt_c (local.get $id))))))))
    (if (i32.eq (local.get $op) (i32.const 6)) ;; IR_UNOP
      (then (return (i32.add (i32.const 1) (call $opt_inline_cost (call $opt_b (local.get $id)))))))
    (if (i32.eq (local.get $op) (i32.const 7)) ;; IR_IF
      (then
        (local.set $c1 (call $opt_inline_cost (call $opt_a (local.get $id))))
        (local.set $c2 (call $opt_inline_cost (call $opt_b (local.get $id))))
        (local.set $c3 (call $opt_inline_cost (call $opt_c (local.get $id))))
        (return (i32.add (i32.const 2) (i32.add (local.get $c1) (i32.add (local.get $c2) (local.get $c3)))))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $op) (i32.const 12)))
      (then (return (i32.add (i32.const 1) (call $opt_inline_cost (call $opt_a (local.get $id)))))))
    (if (i32.eq (local.get $op) (i32.const 17)) ;; IR_ARR_GET
      (then
        (return (i32.add (i32.const 2)
                  (i32.add (call $opt_inline_cost (call $opt_a (local.get $id)))
                           (call $opt_inline_cost (call $opt_b (local.get $id))))))))
    ;; Disallow calls, ctors, closures, traps, etc. in leaf inlinees
    (i32.const 100)
  )

  ;; Clone an IR expression shifting all local indices by $base
  (func $opt_clone_shift (param $id i32) (param $base i32) (result i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $d i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (local.set $d  (call $opt_d  (local.get $id)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 1)) (i32.eq (local.get $op) (i32.const 13)))
      (then (return (call $ir_new (local.get $op) (local.get $a) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 2))
      (then (return (call $ir_new (i32.const 2) (i32.add (local.get $a) (local.get $base)) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 3))
      (then (return (call $ir_new (i32.const 3) (i32.add (local.get $a) (local.get $base))
                      (call $opt_clone_shift (local.get $b) (local.get $base))
                      (call $opt_clone_shift (local.get $c) (local.get $base)) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 4))
      (then (return (call $ir_new (i32.const 4)
                      (call $opt_clone_shift (local.get $a) (local.get $base))
                      (call $opt_clone_shift (local.get $b) (local.get $base)) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 5))
      (then (return (call $ir_new (i32.const 5) (local.get $a)
                      (call $opt_clone_shift (local.get $b) (local.get $base))
                      (call $opt_clone_shift (local.get $c) (local.get $base)) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 6))
      (then (return (call $ir_new (i32.const 6) (local.get $a)
                      (call $opt_clone_shift (local.get $b) (local.get $base)) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then (return (call $ir_new (i32.const 7)
                      (call $opt_clone_shift (local.get $a) (local.get $base))
                      (call $opt_clone_shift (local.get $b) (local.get $base))
                      (call $opt_clone_shift (local.get $c) (local.get $base)) (local.get $d)))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $op) (i32.const 12)))
      (then (return (call $ir_new (local.get $op)
                      (call $opt_clone_shift (local.get $a) (local.get $base))
                      (local.get $b) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 17))
      (then (return (call $ir_new (i32.const 17)
                      (call $opt_clone_shift (local.get $a) (local.get $base))
                      (call $opt_clone_shift (local.get $b) (local.get $base)) (i32.const 0) (i32.const 0)))))
    (local.get $id)
  )

  ;; Recursively wrap cloned body with IR_LOCAL_SET(base+idx, arg, ...) in forward order
  (func $opt_bind_inline_args (param $arg i32) (param $idx i32) (param $base i32) (param $body i32) (result i32)
    (local $nxt i32)
    (local $inner i32)
    (if (i32.eqz (local.get $arg)) (then (return (local.get $body))))
    (local.set $nxt (call $opt_nx (local.get $arg)))
    (call $ir_set_next (local.get $arg) (i32.const 0))
    (local.set $inner (call $opt_bind_inline_args (local.get $nxt) (i32.add (local.get $idx) (i32.const 1)) (local.get $base) (local.get $body)))
    (call $ir_new (i32.const 3) (i32.add (local.get $base) (local.get $idx)) (local.get $arg) (local.get $inner) (i32.const 0))
  )

  (func $opt_inline_list (param $head i32) (result i32)
    (local $cur i32)
    (local $nxt i32)
    (local $f i32)
    (local $out_h i32)
    (local $out_t i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (local.set $nxt (call $opt_nx (local.get $cur)))
        (call $ir_set_next (local.get $cur) (i32.const 0))
        (local.set $f (call $opt_inline (local.get $cur)))
        (call $ir_set_next (local.get $f) (i32.const 0))
        (if (i32.eqz (local.get $out_h))
          (then (local.set $out_h (local.get $f)))
          (else (call $ir_set_next (local.get $out_t) (local.get $f))))
        (local.set $out_t (local.get $f))
        (local.set $cur (local.get $nxt))
        (br $lp)
      )
    )
    (local.get $out_h)
  )

  (func $opt_inline (param $id i32) (result i32)
    (local $off i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $coff i32)
    (local $cnlocs i32)
    (local $base i32)

    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $off (call $ir_off (local.get $id)))
    (local.set $op (i32.load          (local.get $off)))
    (local.set $a  (i32.load offset=4 (local.get $off)))
    (local.set $b  (i32.load offset=8 (local.get $off)))
    (local.set $c  (i32.load offset=12 (local.get $off)))

    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (i32.store offset=8  (local.get $off) (call $opt_inline (local.get $b)))
        (i32.store offset=12 (local.get $off) (call $opt_inline (local.get $c)))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 4))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_inline (local.get $a)))
        (i32.store offset=8 (local.get $off) (call $opt_inline (local.get $b)))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 5))
      (then
        (i32.store offset=8  (local.get $off) (call $opt_inline (local.get $b)))
        (i32.store offset=12 (local.get $off) (call $opt_inline (local.get $c)))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 6))
      (then
        (i32.store offset=8 (local.get $off) (call $opt_inline (local.get $b)))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then
        (i32.store offset=4  (local.get $off) (call $opt_inline (local.get $a)))
        (i32.store offset=8  (local.get $off) (call $opt_inline (local.get $b)))
        (i32.store offset=12 (local.get $off) (call $opt_inline (local.get $c)))
        (return (local.get $id))))
    ;; 8: IR_CALL(fid, args_head, argc, is_tail)
    (if (i32.eq (local.get $op) (i32.const 8))
      (then
        (local.set $b (call $opt_inline_list (local.get $b)))
        (i32.store offset=8 (local.get $off) (local.get $b))
        ;; Inline if callee != cur_fid, marked inlinable (opt_meta1 == 1), argc == callee.arity, and locals fit
        (if (i32.ne (local.get $a) (global.get $opt_cur_fid))
          (then
            (local.set $coff (call $ir_fn_off (local.get $a)))
            (if (i32.and (i32.eq (i32.load offset=28 (local.get $coff)) (i32.const 1))
                         (i32.eq (local.get $c) (i32.load offset=4 (local.get $coff))))
              (then
                (local.set $cnlocs (i32.load offset=8 (local.get $coff)))
                (if (i32.lt_u (i32.add (global.get $opt_cur_nlocs) (local.get $cnlocs)) (i32.const 512))
                  (then
                    (local.set $base (global.get $opt_cur_nlocs))
                    (global.set $opt_cur_nlocs (i32.add (local.get $base) (local.get $cnlocs)))
                    (return
                      (call $opt_bind_inline_args
                        (local.get $b) (i32.const 0) (local.get $base)
                        (call $opt_clone_shift (i32.load offset=12 (local.get $coff)) (local.get $base))))))))))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 9))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_inline (local.get $a)))
        (i32.store offset=8 (local.get $off) (call $opt_inline_list (local.get $b)))
        (return (local.get $id))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14)))
      (then (i32.store offset=8 (local.get $off) (call $opt_inline_list (local.get $b))) (return (local.get $id))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11))
                (i32.or (i32.eq (local.get $op) (i32.const 12)) (i32.eq (local.get $op) (i32.const 21))))
      (then (i32.store offset=4 (local.get $off) (call $opt_inline (local.get $a))) (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 15))
      (then (i32.store offset=4 (local.get $off) (call $opt_inline_list (local.get $a))) (return (local.get $id))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16))
                (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_inline (local.get $a)))
        (i32.store offset=8 (local.get $off) (call $opt_inline (local.get $b)))
        (return (local.get $id))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then
        (i32.store offset=4  (local.get $off) (call $opt_inline (local.get $a)))
        (i32.store offset=8  (local.get $off) (call $opt_inline (local.get $b)))
        (i32.store offset=12 (local.get $off) (call $opt_inline (local.get $c)))
        (return (local.get $id))))
    (local.get $id)
  )

  ;; ==========================================================================
  ;; Pass 3b: Compact Dead Local Slots (shrinks frame size after inlining/DCE)
  ;; ==========================================================================

  (func $opt_remap_list (param $head i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (call $opt_remap_locals (local.get $cur))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
  )

  (func $opt_remap_locals (param $id i32)
    (local $off i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $nl i32)
    (if (i32.eqz (local.get $id)) (then (return)))
    (local.set $off (call $ir_off (local.get $id)))
    (local.set $op (i32.load          (local.get $off)))
    (local.set $a  (i32.load offset=4 (local.get $off)))
    (local.set $b  (i32.load offset=8 (local.get $off)))
    (local.set $c  (i32.load offset=12 (local.get $off)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 2)) (i32.eq (local.get $op) (i32.const 3)))
      (then
        (if (i32.and (i32.ge_u (local.get $a) (global.get $opt_cur_arity)) (i32.lt_u (local.get $a) (i32.const 4096)))
          (then
            (local.set $nl (i32.load (i32.add (global.get $OPT_LOCAL_VAL) (i32.shl (local.get $a) (i32.const 2)))))
            (if (i32.lt_s (local.get $nl) (i32.const 0))
              (then
                (local.set $nl (global.get $opt_cur_nlocs))
                (global.set $opt_cur_nlocs (i32.add (local.get $nl) (i32.const 1)))
                (i32.store (i32.add (global.get $OPT_LOCAL_VAL) (i32.shl (local.get $a) (i32.const 2))) (local.get $nl))))
            (i32.store offset=4 (local.get $off) (local.get $nl))))
        (if (i32.eq (local.get $op) (i32.const 3))
          (then (call $opt_remap_locals (local.get $b)) (call $opt_remap_locals (local.get $c))))
        (return)))
    (if (i32.eq (local.get $op) (i32.const 4)) (then (call $opt_remap_locals (local.get $a)) (call $opt_remap_locals (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 5)) (then (call $opt_remap_locals (local.get $b)) (call $opt_remap_locals (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (call $opt_remap_locals (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 7)) (then (call $opt_remap_locals (local.get $a)) (call $opt_remap_locals (local.get $b)) (call $opt_remap_locals (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 8)) (then (call $opt_remap_list (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 9)) (then (call $opt_remap_locals (local.get $a)) (call $opt_remap_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14))) (then (call $opt_remap_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.or (i32.eq (local.get $op) (i32.const 12)) (i32.eq (local.get $op) (i32.const 21))))
      (then (call $opt_remap_locals (local.get $a)) (return)))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (call $opt_remap_list (local.get $a)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16)) (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (call $opt_remap_locals (local.get $a)) (call $opt_remap_locals (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (call $opt_remap_locals (local.get $a)) (call $opt_remap_locals (local.get $b)) (call $opt_remap_locals (local.get $c)) (return)))
  )

  ;; ==========================================================================
  ;; Pass 4: SIMD128 (i32x4 / f32x4) Counted Array/Reduction Loop Recognizer
  ;; ==========================================================================

  ;; Resolve local through $OPT_LET_ENV if it was bound by a peeled IR_LOCAL_SET
  (func $opt_resolve_let (param $id i32) (result i32)
    (local $lidx i32)
    (local $bound i32)
    (if (i32.and (i32.ne (local.get $id) (i32.const 0))
                 (i32.eq (call $opt_op (local.get $id)) (i32.const 2)))
      (then
        (local.set $lidx (call $opt_a (local.get $id)))
        (if (i32.lt_u (local.get $lidx) (i32.const 4096))
          (then
            (local.set $bound (i32.load (i32.add (global.get $OPT_LET_ENV) (i32.shl (local.get $lidx) (i32.const 2)))))
            (if (i32.ne (local.get $bound) (i32.const 0))
              (then (return (local.get $bound))))))))
    (local.get $id)
  )

  ;; Check if expression is vectorizable under i32x4 (is_f32=0) or f32x4 (is_f32=1)
  ;; Returns 1 if vectorizable, 0 otherwise; sets $opt_simd_is_f32=1 if any f32 op seen.
  (func $opt_vec_ok (param $id i32) (param $idx_loc i32) (param $arity i32) (result i32)
    (local $r i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local.set $r (call $opt_resolve_let (local.get $id)))
    (if (i32.eqz (local.get $r)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $r)))
    (local.set $a  (call $opt_a  (local.get $r)))
    (local.set $b  (call $opt_b  (local.get $r)))
    (local.set $c  (call $opt_c  (local.get $r)))

    ;; IR_CONST: always vectorizable via splat
    (if (i32.eq (local.get $op) (i32.const 1)) (then (return (i32.const 1))))

    ;; IR_LOCAL_GET: allowed if param < arity (either idx_loc for i32x4 or invariant param via splat)
    (if (i32.eq (local.get $op) (i32.const 2))
      (then
        (if (i32.lt_u (local.get $a) (local.get $arity))
          (then (return (i32.const 1))))
        (return (i32.const 0))))

    ;; IR_ARR_GET(arr_param, idx_loc) -> v128.load!
    (if (i32.eq (local.get $op) (i32.const 17))
      (then
        (local.set $a (call $opt_resolve_let (local.get $a)))
        (local.set $b (call $opt_resolve_let (local.get $b)))
        (if (i32.and
              (i32.and (i32.eq (call $opt_op (local.get $a)) (i32.const 2))
                       (i32.lt_u (call $opt_a (local.get $a)) (local.get $arity)))
              (i32.and (i32.eq (call $opt_op (local.get $b)) (i32.const 2))
                       (i32.eq (call $opt_a (local.get $b)) (local.get $idx_loc))))
          (then (return (i32.const 1))))
        (return (i32.const 0))))

    ;; IR_BINOP: i32 add(0)/sub(1)/mul(2) or f32 add(20)/sub(21)/mul(22)/div(23)
    (if (i32.eq (local.get $op) (i32.const 5))
      (then
        (if (i32.le_u (local.get $a) (i32.const 2))
          (then
            (return (i32.and (call $opt_vec_ok (local.get $b) (local.get $idx_loc) (local.get $arity))
                             (call $opt_vec_ok (local.get $c) (local.get $idx_loc) (local.get $arity))))))
        (if (i32.and (i32.ge_u (local.get $a) (i32.const 20)) (i32.le_u (local.get $a) (i32.const 23)))
          (then
            (global.set $opt_simd_is_f32 (i32.const 1))
            (return (i32.and (call $opt_vec_ok (local.get $b) (local.get $idx_loc) (local.get $arity))
                             (call $opt_vec_ok (local.get $c) (local.get $idx_loc) (local.get $arity))))))
        (return (i32.const 0))))

    ;; IR_UNOP: f32 neg(3)/sqrt(4)/abs(5)
    (if (i32.eq (local.get $op) (i32.const 6))
      (then
        (if (i32.and (i32.ge_u (local.get $a) (i32.const 3)) (i32.le_u (local.get $a) (i32.const 5)))
          (then
            (global.set $opt_simd_is_f32 (i32.const 1))
            (return (call $opt_vec_ok (local.get $b) (local.get $idx_loc) (local.get $arity)))))
        (return (i32.const 0))))

    (i32.const 0)
  )

  ;; Inline peeled let bindings into a fresh IR copy so emit.wat can emit it directly
  (func $opt_inline_lets (param $id i32) (result i32)
    (local $r i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local.set $r (call $opt_resolve_let (local.get $id)))
    (if (i32.eqz (local.get $r)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $r)))
    (local.set $a  (call $opt_a  (local.get $r)))
    (local.set $b  (call $opt_b  (local.get $r)))
    (local.set $c  (call $opt_c  (local.get $r)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 1)) (i32.eq (local.get $op) (i32.const 2)))
      (then (return (call $ir_new (local.get $op) (local.get $a) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 17))
      (then (return (call $ir_new (i32.const 17)
                      (call $opt_inline_lets (local.get $a))
                      (call $opt_inline_lets (local.get $b)) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 5))
      (then (return (call $ir_new (i32.const 5) (local.get $a)
                      (call $opt_inline_lets (local.get $b))
                      (call $opt_inline_lets (local.get $c)) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 6))
      (then (return (call $ir_new (i32.const 6) (local.get $a)
                      (call $opt_inline_lets (local.get $b)) (i32.const 0) (i32.const 0)))))
    (local.get $r)
  )

  ;; Try to recognize a counted SIMD128 array map or reduction loop in function $fid
  (func $opt_try_simd (param $fid i32) (param $arity i32) (param $body i32)
    (local $cond i32)
    (local $then_e i32)
    (local $else_e i32)
    (local $cop i32)
    (local $cl i32)
    (local $cr i32)
    (local $idx_loc i32)
    (local $len_loc i32)
    (local $cur i32)
    (local $arg i32)
    (local $p i32)
    (local $saw_idx_inc i32)
    (local $kind i32)
    (local $target_loc i32)
    (local $val_expr i32)
    (local $ab i32)
    (local $ac i32)
    (local $aop i32)
    (local $doff i32)
    (local $foff i32)

    ;; Must be top-level IR_IF(cond, then_e, else_e)
    (if (i32.ne (call $opt_op (local.get $body)) (i32.const 7)) (then (return)))
    (local.set $cond   (call $opt_a (local.get $body)))
    (local.set $then_e (call $opt_b (local.get $body)))
    (local.set $else_e (call $opt_c (local.get $body)))

    ;; cond must be IR_BINOP(eq=10 or ge_u=15, LOCAL_GET(idx), LOCAL_GET(len))
    (if (i32.ne (call $opt_op (local.get $cond)) (i32.const 5)) (then (return)))
    (local.set $cop (call $opt_a (local.get $cond)))
    (if (i32.and (i32.ne (local.get $cop) (i32.const 10)) (i32.ne (local.get $cop) (i32.const 15)))
      (then (return)))
    (local.set $cl (call $opt_b (local.get $cond)))
    (local.set $cr (call $opt_c (local.get $cond)))
    (if (i32.or (i32.ne (call $opt_op (local.get $cl)) (i32.const 2))
                (i32.ne (call $opt_op (local.get $cr)) (i32.const 2)))
      (then (return)))
    (local.set $idx_loc (call $opt_a (local.get $cl)))
    (local.set $len_loc (call $opt_a (local.get $cr)))
    (if (i32.or (i32.ge_u (local.get $idx_loc) (local.get $arity))
                (i32.ge_u (local.get $len_loc) (local.get $arity)))
      (then (return)))
    (if (i32.eq (local.get $idx_loc) (local.get $len_loc)) (then (return)))

    ;; Clear $OPT_LET_ENV for peeling lets in else_e
    (memory.fill (global.get $OPT_LET_ENV) (i32.const 0) (i32.const 16384))
    (local.set $cur (local.get $else_e))
    (block $peel_done
      (loop $peel_lp
        (br_if $peel_done (i32.ne (call $opt_op (local.get $cur)) (i32.const 3)))
        (if (i32.lt_u (call $opt_a (local.get $cur)) (i32.const 4096))
          (then
            (i32.store
              (i32.add (global.get $OPT_LET_ENV) (i32.shl (call $opt_a (local.get $cur)) (i32.const 2)))
              (call $opt_b (local.get $cur)))))
        (local.set $cur (call $opt_c (local.get $cur)))
        (br $peel_lp)
      )
    )

    ;; Inner expression must be self tail call: IR_CALL(fid, args, arity, 1)
    (if (i32.or (i32.ne (call $opt_op (local.get $cur)) (i32.const 8))
                (i32.or (i32.ne (call $opt_a (local.get $cur)) (local.get $fid))
                        (i32.eqz (call $opt_d (local.get $cur)))))
      (then (return)))

    ;; Inspect each argument p in 0..arity-1
    (local.set $arg (call $opt_b (local.get $cur)))
    (local.set $p (i32.const 0))
    (local.set $saw_idx_inc (i32.const 0))
    (local.set $kind (i32.const 0))
    (local.set $target_loc (i32.const -1))
    (local.set $val_expr (i32.const 0))
    (global.set $opt_simd_is_f32 (i32.const 0))

    (block $args_done
      (loop $args_lp
        (br_if $args_done (i32.ge_u (local.get $p) (local.get $arity)))
        (if (i32.eqz (local.get $arg)) (then (return)))
        (local.set $ab (call $opt_resolve_let (local.get $arg)))
        (local.set $aop (call $opt_op (local.get $ab)))

        ;; Case 1: idx_loc -> must be i + 1
        (if (i32.eq (local.get $p) (local.get $idx_loc))
          (then
            (if (i32.and (i32.eq (local.get $aop) (i32.const 5))
                         (i32.eq (call $opt_a (local.get $ab)) (i32.const 0)))
              (then
                (local.set $ac (call $opt_resolve_let (call $opt_b (local.get $ab))))
                (if (i32.and
                      (i32.and (i32.eq (call $opt_op (local.get $ac)) (i32.const 2))
                               (i32.eq (call $opt_a (local.get $ac)) (local.get $idx_loc)))
                      (i32.and (i32.eq (call $opt_op (call $opt_c (local.get $ab))) (i32.const 1))
                               (i32.eq (call $opt_a (call $opt_c (local.get $ab))) (i32.const 1))))
                  (then (local.set $saw_idx_inc (i32.const 1)))
                  (else (return))))
              (else (return))))
          (else
            ;; Case 2: invariant param (LOCAL_GET(p))
            (if (i32.and (i32.eq (local.get $aop) (i32.const 2))
                         (i32.eq (call $opt_a (local.get $ab)) (local.get $p)))
              (then (nop))
              (else
                ;; Must be the single updated param (either map dst or reduction acc)
                (if (i32.ne (local.get $kind) (i32.const 0)) (then (return)))

                ;; Subcase 2a: Array.set(dst, idx, val_expr) -> Map!
                (if (i32.eq (local.get $aop) (i32.const 18))
                  (then
                    (local.set $ac (call $opt_resolve_let (call $opt_a (local.get $ab))))
                    (if (i32.or (i32.ne (call $opt_op (local.get $ac)) (i32.const 2))
                                (i32.ne (call $opt_a (local.get $ac)) (local.get $p)))
                      (then (return)))
                    (local.set $ac (call $opt_resolve_let (call $opt_b (local.get $ab))))
                    (if (i32.or (i32.ne (call $opt_op (local.get $ac)) (i32.const 2))
                                (i32.ne (call $opt_a (local.get $ac)) (local.get $idx_loc)))
                      (then (return)))
                    (local.set $val_expr (call $opt_c (local.get $ab)))
                    (if (i32.eqz (call $opt_vec_ok (local.get $val_expr) (local.get $idx_loc) (local.get $arity)))
                      (then (return)))
                    (local.set $target_loc (local.get $p))
                    (local.set $kind (select (i32.const 2) (i32.const 1) (global.get $opt_simd_is_f32))))
                  (else
                    ;; Subcase 2b: add(acc, elem_expr) or f32.add(acc, elem_expr) -> Reduction!
                    (if (i32.and (i32.eq (local.get $aop) (i32.const 5))
                                 (i32.or (i32.eq (call $opt_a (local.get $ab)) (i32.const 0))
                                         (i32.eq (call $opt_a (local.get $ab)) (i32.const 20))))
                      (then
                        (local.set $ac (call $opt_resolve_let (call $opt_b (local.get $ab))))
                        (if (i32.and (i32.eq (call $opt_op (local.get $ac)) (i32.const 2))
                                     (i32.eq (call $opt_a (local.get $ac)) (local.get $p)))
                          (then (local.set $val_expr (call $opt_c (local.get $ab))))
                          (else
                            (local.set $ac (call $opt_resolve_let (call $opt_c (local.get $ab))))
                            (if (i32.and (i32.eq (call $opt_op (local.get $ac)) (i32.const 2))
                                         (i32.eq (call $opt_a (local.get $ac)) (local.get $p)))
                              (then (local.set $val_expr (call $opt_b (local.get $ab))))
                              (else (return)))))
                        (if (i32.eq (call $opt_a (local.get $ab)) (i32.const 20))
                          (then (global.set $opt_simd_is_f32 (i32.const 1))))
                        (if (i32.eqz (call $opt_vec_ok (local.get $val_expr) (local.get $idx_loc) (local.get $arity)))
                          (then (return)))
                        (local.set $target_loc (local.get $p))
                        (local.set $kind (select (i32.const 4) (i32.const 3) (i32.eq (call $opt_a (local.get $ab)) (i32.const 20)))))
                      (else (return)))))))))

        (local.set $arg (call $opt_nx (local.get $arg)))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $args_lp)
      )
    )

    (if (i32.or (i32.eqz (local.get $saw_idx_inc)) (i32.eqz (local.get $kind)))
      (then (return)))

    ;; Record SIMD128 loop descriptor at $OPT_SIMD_DESC + fid*64
    (local.set $doff (i32.add (global.get $OPT_SIMD_DESC) (i32.shl (local.get $fid) (i32.const 6))))
    (i32.store          (local.get $doff) (local.get $kind))
    (i32.store offset=4 (local.get $doff) (local.get $idx_loc))
    (i32.store offset=8 (local.get $doff) (local.get $len_loc))
    (i32.store offset=12 (local.get $doff) (local.get $target_loc))
    (i32.store offset=16 (local.get $doff) (call $opt_inline_lets (local.get $val_expr)))
    (i32.store offset=20 (local.get $doff) (local.get $cop))
    (i32.store offset=24 (local.get $doff) (local.get $then_e))
    (i32.store offset=28 (local.get $doff) (local.get $else_e))

    (local.set $foff (call $ir_fn_off (local.get $fid)))
    (i32.store offset=16 (local.get $foff) (i32.or (i32.load offset=16 (local.get $foff)) (global.get $FN_FLAG_SIMD_LOOP)))
    (i32.store offset=24 (local.get $foff) (local.get $doff))
  )

  ;; ==========================================================================
  ;; Top-Level Optimizer Entry Point: $opt(opt_lvl) -> 1
  ;; ==========================================================================

  (func $opt_fn_cleanup (param $fid i32)
    (local $foff i32)
    (local $arity i32)
    (local $nlocals i32)
    (local $body i32)
    (local $l i32)
    (local $src i32)
    (local $kind i32)

    (local.set $foff (call $ir_fn_off (local.get $fid)))
    (local.set $arity   (i32.load offset=4 (local.get $foff)))
    (local.set $nlocals (i32.load offset=8 (local.get $foff)))
    (local.set $body    (i32.load offset=12 (local.get $foff)))

    ;; Round 1: Constant fold + algebraic identities + branch fold
    (local.set $body (call $opt_fold (local.get $body)))

    ;; Round 2: Use/def scan + copy/const prop + dead-let elimination + self-TCO detection
    (if (i32.le_u (local.get $nlocals) (i32.const 4096))
      (then
        (memory.fill (global.get $OPT_LOCAL_KIND) (i32.const 0) (i32.shl (local.get $nlocals) (i32.const 2)))
        (memory.fill (global.get $OPT_USE_CNT)    (i32.const 0) (i32.shl (local.get $nlocals) (i32.const 2)))
        (memory.fill (global.get $OPT_DEF_CNT)    (i32.const 0) (i32.shl (local.get $nlocals) (i32.const 2)))
        (local.set $l (i32.const 0))
        (block $pd
          (loop $pl
            (br_if $pd (i32.ge_u (local.get $l) (local.get $arity)))
            (i32.store (i32.add (global.get $OPT_DEF_CNT) (i32.shl (local.get $l) (i32.const 2))) (i32.const 1))
            (local.set $l (i32.add (local.get $l) (i32.const 1)))
            (br $pl)
          )
        )
        (global.set $opt_cur_fid (local.get $fid))
        (global.set $opt_cur_arity (local.get $arity))
        (global.set $opt_has_self (i32.const 0))
        (call $opt_scan (local.get $body))

        (if (global.get $opt_has_self)
          (then
            (i32.store offset=16 (local.get $foff)
              (i32.or (i32.load offset=16 (local.get $foff)) (global.get $FN_FLAG_SELF_TCO)))
            (local.set $l (i32.const 0))
            (block $pd2
              (loop $pl2
                (br_if $pd2 (i32.ge_u (local.get $l) (local.get $arity)))
                (i32.store (i32.add (global.get $OPT_DEF_CNT) (i32.shl (local.get $l) (i32.const 2))) (i32.const 2))
                (local.set $l (i32.add (local.get $l) (i32.const 1)))
                (br $pl2)
              )
            )))

        (local.set $l (local.get $arity))
        (block $vd
          (loop $vl
            (br_if $vd (i32.ge_u (local.get $l) (local.get $nlocals)))
            (local.set $kind (i32.load (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $l) (i32.const 2)))))
            (if (i32.eq (local.get $kind) (i32.const 2))
              (then
                (local.set $src (i32.load (i32.add (global.get $OPT_LOCAL_VAL) (i32.shl (local.get $l) (i32.const 2)))))
                (if (i32.or (i32.ge_u (local.get $src) (local.get $nlocals))
                            (i32.or (i32.ne (i32.load (i32.add (global.get $OPT_DEF_CNT) (i32.shl (local.get $src) (i32.const 2)))) (i32.const 1))
                                    (i32.ne (i32.load (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $src) (i32.const 2)))) (i32.const 0))))
                  (then
                    (i32.store (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $l) (i32.const 2))) (i32.const 0))))))
            (local.set $l (i32.add (local.get $l) (i32.const 1)))
            (br $vl)
          )
        )

        (local.set $body (call $opt_subst (local.get $body)))
        (local.set $body (call $opt_fold (local.get $body)))
      )
    )
    (i32.store offset=12 (local.get $foff) (local.get $body))
  )

  (func $opt (param $opt_lvl i32) (result i32)
    (local $fid i32)
    (local $foff i32)
    (local $round i32)
    (local $flags i32)
    (local $arity i32)
    (local $nlocals i32)
    (local $body i32)

    (if (i32.lt_u (local.get $opt_lvl) (i32.const 2))
      (then (return (i32.const 1))))

    ;; Pass A: clear opt flags + initial fold/prop/DCE/self-TCO
    (local.set $fid (i32.const 0))
    (block $a_done
      (loop $a_lp
        (br_if $a_done (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (local.set $foff (call $ir_fn_off (local.get $fid)))
        (i32.store offset=16 (local.get $foff) (i32.and (i32.load offset=16 (local.get $foff)) (i32.const 3)))
        (i32.store offset=24 (local.get $foff) (i32.const 0))
        (i32.store offset=28 (local.get $foff) (i32.const 0))
        (call $opt_fn_cleanup (local.get $fid))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $a_lp)
      )
    )

    ;; Pass B: 2 rounds of leaf inlining + post-inline fold/const-prop/DCE
    (local.set $round (i32.const 0))
    (block $r_done
      (loop $r_lp
        (br_if $r_done (i32.ge_u (local.get $round) (i32.const 2)))
        ;; Mark small leaf functions as inlinable (opt_meta1 = 1)
        (local.set $fid (i32.const 0))
        (block $m_done
          (loop $m_lp
            (br_if $m_done (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
            (local.set $foff (call $ir_fn_off (local.get $fid)))
            (local.set $flags   (i32.load offset=16 (local.get $foff)))
            (local.set $arity   (i32.load offset=4 (local.get $foff)))
            (local.set $nlocals (i32.load offset=8 (local.get $foff)))
            (local.set $body    (i32.load offset=12 (local.get $foff)))
            (if (i32.and (i32.eqz (i32.and (local.get $flags) (i32.const 3)))
                  (i32.and (i32.le_u (local.get $arity) (i32.const 8))
                    (i32.and (i32.le_u (local.get $nlocals) (i32.const 16))
                             (i32.le_u (call $opt_inline_cost (local.get $body)) (i32.const 24)))))
              (then (i32.store offset=28 (local.get $foff) (i32.const 1)))
              (else (i32.store offset=28 (local.get $foff) (i32.const 0))))
            (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
            (br $m_lp)
          )
        )
        ;; Inline into callers + re-clean
        (local.set $fid (i32.const 0))
        (block $i_done
          (loop $i_lp
            (br_if $i_done (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
            (local.set $foff (call $ir_fn_off (local.get $fid)))
            (global.set $opt_cur_fid (local.get $fid))
            (global.set $opt_cur_nlocs (i32.load offset=8 (local.get $foff)))
            (local.set $body (call $opt_inline (i32.load offset=12 (local.get $foff))))
            (i32.store offset=8  (local.get $foff) (global.get $opt_cur_nlocs))
            (i32.store offset=12 (local.get $foff) (local.get $body))
            (call $opt_fn_cleanup (local.get $fid))
            (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
            (br $i_lp)
          )
        )
        (local.set $round (i32.add (local.get $round) (i32.const 1)))
        (br $r_lp)
      )
    )

    ;; Pass C: Compact dead locals + SIMD128 counted loop recognition
    (local.set $fid (i32.const 0))
    (block $s_done
      (loop $s_lp
        (br_if $s_done (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (local.set $foff (call $ir_fn_off (local.get $fid)))
        (local.set $arity   (i32.load offset=4 (local.get $foff)))
        (local.set $nlocals (i32.load offset=8 (local.get $foff)))
        (local.set $body    (i32.load offset=12 (local.get $foff)))
        (if (i32.and (i32.gt_u (local.get $nlocals) (local.get $arity)) (i32.le_u (local.get $nlocals) (i32.const 4096)))
          (then
            (memory.fill (global.get $OPT_LOCAL_VAL) (i32.const 0xff) (i32.shl (local.get $nlocals) (i32.const 2)))
            (global.set $opt_cur_arity (local.get $arity))
            (global.set $opt_cur_nlocs (local.get $arity))
            (call $opt_remap_locals (local.get $body))
            (i32.store offset=8 (local.get $foff) (global.get $opt_cur_nlocs))))
        (local.set $flags (i32.load offset=16 (local.get $foff)))
        (if (i32.and (i32.ne (i32.and (local.get $flags) (global.get $FN_FLAG_SELF_TCO)) (i32.const 0))
                     (i32.eqz (i32.and (local.get $flags) (i32.const 1))))
          (then
            (call $opt_try_simd (local.get $fid) (local.get $arity) (local.get $body))))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $s_lp)
      )
    )
    (i32.const 1)
  )
