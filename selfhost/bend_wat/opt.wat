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
  (global $OPT_UNPACK_AR  i32 (i32.const 0x00CA4000)) ;; 2048 * 4B (unpacked arity for >16-param fns)
  (global $OPT_PFACTS     i32 (i32.const 0x00CA6000)) ;; 64 * 12B (kind, var, val) path facts stack
  (global $OPT_ALIAS      i32 (i32.const 0x00CA7000)) ;; 4096 * 4B local copy alias map
  (global $OPT_VISITED    i32 (i32.const 0x00CB0000)) ;; 65536 * 1B (DAG-safe visited bitmap)
  (global $OPT_ESC_CNT    i32 (i32.const 0x00CC0000)) ;; 4096 * 4B non-destructuring use count
  (global $OPT_SRA_BASE   i32 (i32.const 0x00CC4000)) ;; 4096 * 4B SRA field base local (-1 = none)
  (global $OPT_FN_RETPTR  i32 (i32.const 0x00CC8000)) ;; 2048 * 4B (1 if fn may return heap ptr)
  (global $OPT_FN_ALLOCS  i32 (i32.const 0x00CCA000)) ;; 2048 * 4B (1 if fn allocates arrays/ctors)
  (global $OPT_TAG_ARITY  i32 (i32.const 0x00CCC000)) ;; 256 * 4B (arity by ctor tag)
  (global $OPT_CTOR_FPTR  i32 (i32.const 0x00CCC400)) ;; 64 * 8 * 4B (1 if ctor field may be ptr)
  (global $OPT_PARAM_PTR  i32 (i32.const 0x00CCD000)) ;; 256 * 32 * 1B (1 if fn param may be ptr)
  (global $OPT_LOC_PTR    i32 (i32.const 0x00CCF000)) ;; 4096 * 1B (1 if local may be ptr)
  (global $opt_pf_sp      (mut i32) (i32.const 0))

  ;; Function flags bits (stored in IR_FNS_BASE[fid].flags offset=16)
  (global $FN_FLAG_SELF_TCO    i32 (i32.const 4))
  (global $FN_FLAG_SIMD_LOOP   i32 (i32.const 8))
  (global $FN_FLAG_ARENA_RESET i32 (i32.const 16))
  (global $FN_FLAG_TCO_UNBOX   i32 (i32.const 32))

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
        (local.set $b (call $opt_fold (local.get $b)))
        (local.set $c (call $opt_fold (local.get $c)))
        ;; ANF flatten: let a = (let x = v in e) in c -> let x = v in (let a = e in c)
        (if (i32.and (i32.eq (call $opt_op (local.get $b)) (i32.const 3))
              (i32.and (i32.ne (call $opt_a (local.get $b)) (local.get $a))
                       (i32.ge_u (call $opt_a (local.get $b)) (global.get $opt_cur_arity))))
          (then
            (local.set $d (call $ir_new (i32.const 3) (local.get $a) (call $opt_c (local.get $b)) (local.get $c) (i32.const 0)))
            (return (call $opt_fold (call $ir_new (i32.const 3) (call $opt_a (local.get $b)) (call $opt_b (local.get $b)) (local.get $d) (i32.const 0))))))
        (i32.store offset=8  (local.get $off) (local.get $b))
        (i32.store offset=12 (local.get $off) (local.get $c))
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
            (i32.store (local.get $slot) (i32.add (i32.load (local.get $slot)) (i32.const 1)))
            (local.set $slot (i32.add (global.get $OPT_ESC_CNT) (i32.shl (local.get $a) (i32.const 2))))
            (i32.store (local.get $slot) (i32.add (i32.load (local.get $slot)) (i32.const 1)))))
        (return)))

    ;; 3: IR_LOCAL_SET
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then
            (local.set $slot (i32.add (global.get $OPT_DEF_CNT) (i32.shl (local.get $a) (i32.const 2))))
            (i32.store (local.get $slot) (i32.add (i32.load (local.get $slot)) (i32.const 1)))
            ;; Record candidate const, copy, or small IR_CTOR (for SRA) definition
            (if (i32.eq (i32.load (local.get $slot)) (i32.const 1))
              (then
                (if (i32.eq (call $opt_op (local.get $b)) (i32.const 1))
                  (then
                    (i32.store (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $a) (i32.const 2))) (i32.const 1))
                    (i32.store (i32.add (global.get $OPT_LOCAL_VAL)  (i32.shl (local.get $a) (i32.const 2))) (call $opt_a (local.get $b)))))
                (if (i32.eq (call $opt_op (local.get $b)) (i32.const 2))
                  (then
                    (i32.store (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $a) (i32.const 2))) (i32.const 2))
                    (i32.store (i32.add (global.get $OPT_LOCAL_VAL)  (i32.shl (local.get $a) (i32.const 2))) (call $opt_a (local.get $b)))))
                (if (i32.and (i32.eq (call $opt_op (local.get $b)) (i32.const 10))
                      (i32.and (i32.ge_u (call $opt_c (local.get $b)) (i32.const 1))
                               (i32.le_u (call $opt_c (local.get $b)) (i32.const 4))))
                  (then
                    (i32.store (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $a) (i32.const 2))) (i32.const 3))
                    (i32.store (i32.add (global.get $OPT_LOCAL_VAL)  (i32.shl (local.get $a) (i32.const 2))) (local.get $b)))))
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

    ;; 11: IR_FIELD, 12: IR_TAG (destructuring uses do NOT increment OPT_ESC_CNT!)
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $op) (i32.const 12)))
      (then
        (if (i32.and (i32.ne (local.get $a) (i32.const 0)) (i32.eq (call $opt_op (local.get $a)) (i32.const 2)))
          (then
            (local.set $b (call $opt_a (local.get $a)))
            (if (i32.lt_u (local.get $b) (i32.const 4096))
              (then
                (local.set $slot (i32.add (global.get $OPT_USE_CNT) (i32.shl (local.get $b) (i32.const 2))))
                (i32.store (local.get $slot) (i32.add (i32.load (local.get $slot)) (i32.const 1)))))
            (return)))
        (call $opt_scan (local.get $a))
        (return)))

    ;; 21: IR_STR_UNCONS
    (if (i32.eq (local.get $op) (i32.const 21))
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
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then
            (local.set $kind (i32.load (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $a) (i32.const 2)))))
            ;; SRA: replace let r = IR_CTOR(tag, [f0..fn]) in body with let fl0=f0..fln=fn in body!
            (if (i32.eq (local.get $kind) (i32.const 3))
              (then
                (local.set $val (i32.load (i32.add (global.get $OPT_SRA_BASE) (i32.shl (local.get $a) (i32.const 2)))))
                (local.set $c (call $opt_subst (local.get $c)))
                (return (call $opt_bind_inline_args (call $opt_subst_list (call $opt_b (local.get $b))) (i32.const 0) (local.get $val) (local.get $c)))))))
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

    ;; 11: IR_FIELD(obj, field_idx) — SRA rewrite if obj is a non-escaping ctor local!
    (if (i32.eq (local.get $op) (i32.const 11))
      (then
        (if (i32.and (i32.ne (local.get $a) (i32.const 0)) (i32.eq (call $opt_op (local.get $a)) (i32.const 2)))
          (then
            (local.set $uc (call $opt_a (local.get $a)))
            (if (i32.and (i32.lt_u (local.get $uc) (i32.const 4096))
                         (i32.eq (i32.load (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $uc) (i32.const 2)))) (i32.const 3)))
              (then
                (local.set $val (i32.load (i32.add (global.get $OPT_SRA_BASE) (i32.shl (local.get $uc) (i32.const 2)))))
                (return (call $ir_new (i32.const 2) (i32.add (local.get $val) (local.get $b)) (i32.const 0) (i32.const 0) (i32.const 0)))))))
        (i32.store offset=4 (local.get $off) (call $opt_subst (local.get $a)))
        (return (local.get $id))))

    ;; 12: IR_TAG(obj) — SRA rewrite if obj is a non-escaping ctor local!
    (if (i32.eq (local.get $op) (i32.const 12))
      (then
        (if (i32.and (i32.ne (local.get $a) (i32.const 0)) (i32.eq (call $opt_op (local.get $a)) (i32.const 2)))
          (then
            (local.set $uc (call $opt_a (local.get $a)))
            (if (i32.and (i32.lt_u (local.get $uc) (i32.const 4096))
                         (i32.eq (i32.load (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $uc) (i32.const 2)))) (i32.const 3)))
              (then
                (local.set $val (i32.load (i32.add (global.get $OPT_LOCAL_VAL) (i32.shl (local.get $uc) (i32.const 2)))))
                (return (call $ir_new (i32.const 1) (call $opt_a (local.get $val)) (i32.const 0) (i32.const 0) (i32.const 0)))))))
        (i32.store offset=4 (local.get $off) (call $opt_subst (local.get $a)))
        (return (local.get $id))))

    ;; 21: IR_STR_UNCONS
    (if (i32.eq (local.get $op) (i32.const 21))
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

  (func $opt_inline_cost_list (param $head i32) (result i32)
    (local $cur i32)
    (local $sum i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (local.set $sum (i32.add (local.get $sum) (call $opt_inline_cost (local.get $cur))))
        (if (i32.ge_u (local.get $sum) (i32.const 100)) (then (return (i32.const 100))))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
    (local.get $sum)
  )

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
    (if (i32.eq (local.get $op) (i32.const 8)) ;; IR_CALL (allow non-self calls!)
      (then
        (if (i32.eq (call $opt_a (local.get $id)) (global.get $opt_cur_fid))
          (then (return (i32.const 100))))
        (return (i32.add (i32.const 4) (call $opt_inline_cost_list (call $opt_b (local.get $id)))))))
    (if (i32.eq (local.get $op) (i32.const 10)) ;; IR_CTOR
      (then (return (i32.add (i32.const 2) (call $opt_inline_cost_list (call $opt_b (local.get $id)))))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $op) (i32.const 12)))
      (then (return (i32.add (i32.const 1) (call $opt_inline_cost (call $opt_a (local.get $id)))))))
    (if (i32.eq (local.get $op) (i32.const 17)) ;; IR_ARR_GET
      (then
        (return (i32.add (i32.const 2)
                  (i32.add (call $opt_inline_cost (call $opt_a (local.get $id)))
                           (call $opt_inline_cost (call $opt_b (local.get $id))))))))
    (if (i32.eq (local.get $op) (i32.const 18)) ;; IR_ARR_SET
      (then
        (local.set $c1 (call $opt_inline_cost (call $opt_a (local.get $id))))
        (local.set $c2 (call $opt_inline_cost (call $opt_b (local.get $id))))
        (local.set $c3 (call $opt_inline_cost (call $opt_c (local.get $id))))
        (return (i32.add (i32.const 2) (i32.add (local.get $c1) (i32.add (local.get $c2) (local.get $c3)))))))
    (if (i32.eq (local.get $op) (i32.const 22)) ;; IR_TRAP
      (then (return (i32.const 1))))
    ;; Disallow closures, allocs, etc. in inlinees
    (i32.const 100)
  )

  (func $opt_clone_shift_list (param $head i32) (param $base i32) (result i32)
    (local $cur i32)
    (local $f i32)
    (local $out_h i32)
    (local $out_t i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (local.set $f (call $opt_clone_shift (local.get $cur) (local.get $base) (i32.const 0)))
        (call $ir_set_next (local.get $f) (i32.const 0))
        (if (i32.eqz (local.get $out_h))
          (then (local.set $out_h (local.get $f)))
          (else (call $ir_set_next (local.get $out_t) (local.get $f))))
        (local.set $out_t (local.get $f))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
    (local.get $out_h)
  )

  ;; Clone an IR expression shifting all local indices by $base; preserve is_tail only when $ptail != 0
  (func $opt_clone_shift (param $id i32) (param $base i32) (param $ptail i32) (result i32)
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
                      (call $opt_clone_shift (local.get $b) (local.get $base) (i32.const 0))
                      (call $opt_clone_shift (local.get $c) (local.get $base) (local.get $ptail)) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 4))
      (then (return (call $ir_new (i32.const 4)
                      (call $opt_clone_shift (local.get $a) (local.get $base) (i32.const 0))
                      (call $opt_clone_shift (local.get $b) (local.get $base) (local.get $ptail)) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 5))
      (then (return (call $ir_new (i32.const 5) (local.get $a)
                      (call $opt_clone_shift (local.get $b) (local.get $base) (i32.const 0))
                      (call $opt_clone_shift (local.get $c) (local.get $base) (i32.const 0)) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 6))
      (then (return (call $ir_new (i32.const 6) (local.get $a)
                      (call $opt_clone_shift (local.get $b) (local.get $base) (i32.const 0)) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then (return (call $ir_new (i32.const 7)
                      (call $opt_clone_shift (local.get $a) (local.get $base) (i32.const 0))
                      (call $opt_clone_shift (local.get $b) (local.get $base) (local.get $ptail))
                      (call $opt_clone_shift (local.get $c) (local.get $base) (local.get $ptail)) (local.get $d)))))
    (if (i32.eq (local.get $op) (i32.const 8)) ;; IR_CALL: preserve is_tail only when in tail position!
      (then (return (call $ir_new (i32.const 8) (local.get $a)
                      (call $opt_clone_shift_list (local.get $b) (local.get $base))
                      (local.get $c) (i32.and (local.get $d) (local.get $ptail))))))
    (if (i32.eq (local.get $op) (i32.const 10)) ;; IR_CTOR
      (then (return (call $ir_new (i32.const 10) (local.get $a)
                      (call $opt_clone_shift_list (local.get $b) (local.get $base))
                      (local.get $c) (i32.const 0)))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $op) (i32.const 12)))
      (then (return (call $ir_new (local.get $op)
                      (call $opt_clone_shift (local.get $a) (local.get $base) (i32.const 0))
                      (local.get $b) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 17))
      (then (return (call $ir_new (i32.const 17)
                      (call $opt_clone_shift (local.get $a) (local.get $base) (i32.const 0))
                      (call $opt_clone_shift (local.get $b) (local.get $base) (i32.const 0)) (i32.const 0) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 18))
      (then (return (call $ir_new (i32.const 18)
                      (call $opt_clone_shift (local.get $a) (local.get $base) (i32.const 0))
                      (call $opt_clone_shift (local.get $b) (local.get $base) (i32.const 0))
                      (call $opt_clone_shift (local.get $c) (local.get $base) (i32.const 0)) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 22))
      (then (return (call $ir_new (i32.const 22) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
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
                (if (i32.and (i32.lt_u (i32.add (global.get $opt_cur_nlocs) (local.get $cnlocs)) (i32.const 512))
                             (i32.lt_u (global.get $ir_node_cnt) (i32.const 32000)))
                  (then
                    (local.set $base (global.get $opt_cur_nlocs))
                    (global.set $opt_cur_nlocs (i32.add (local.get $base) (local.get $cnlocs)))
                    (return
                      (call $opt_bind_inline_args
                        (local.get $b) (i32.const 0) (local.get $base)
                        (call $opt_clone_shift (i32.load offset=12 (local.get $coff)) (local.get $base)
                          (i32.load offset=16 (local.get $off)))))))))))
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
    (if (call $opt_vis_mark (local.get $id)) (then (return)))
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
  ;; Pass 0: Unbox Packed >16-Arity Functions (17..32 params -> native params)
  ;; Eliminates per-iteration heap tuple allocation in loops like nbody/loop3!
  ;; ==========================================================================

  (func $opt_vis_mark (param $id i32) (result i32)
    (local $p i32)
    (if (i32.or (i32.eqz (local.get $id)) (i32.ge_u (local.get $id) (i32.const 65536)))
      (then (return (i32.const 1))))
    (local.set $p (i32.add (global.get $OPT_VISITED) (local.get $id)))
    (if (i32.load8_u (local.get $p)) (then (return (i32.const 1))))
    (i32.store8 (local.get $p) (i32.const 1))
    (i32.const 0)
  )

  (func $opt_chk_unpack_list (param $head i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (call $opt_chk_unpack (local.get $cur))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
  )

  (func $opt_chk_unpack (param $id i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $ar i32)
    (if (call $opt_vis_mark (local.get $id)) (then (return)))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (if (i32.eq (local.get $op) (i32.const 3)) (then (call $opt_chk_unpack (local.get $b)) (call $opt_chk_unpack (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 4)) (then (call $opt_chk_unpack (local.get $a)) (call $opt_chk_unpack (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 5)) (then (call $opt_chk_unpack (local.get $b)) (call $opt_chk_unpack (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (call $opt_chk_unpack (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 7)) (then (call $opt_chk_unpack (local.get $a)) (call $opt_chk_unpack (local.get $b)) (call $opt_chk_unpack (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 8))
      (then
        (if (i32.lt_u (local.get $a) (i32.const 2048))
          (then
            (local.set $ar (i32.load (i32.add (global.get $OPT_UNPACK_AR) (i32.shl (local.get $a) (i32.const 2)))))
            (if (i32.gt_u (local.get $ar) (i32.const 0))
              (then
                (if (i32.eqz (i32.and (i32.eq (local.get $c) (i32.const 1))
                               (i32.and (i32.ne (local.get $b) (i32.const 0))
                                 (i32.and (i32.eq (call $opt_op (local.get $b)) (i32.const 10))
                                          (i32.eq (call $opt_c (local.get $b)) (local.get $ar))))))
                  (then
                    (i32.store (i32.add (global.get $OPT_UNPACK_AR) (i32.shl (local.get $a) (i32.const 2))) (i32.const 0))))))))
        (call $opt_chk_unpack_list (local.get $b))
        (return)))
    (if (i32.eq (local.get $op) (i32.const 9)) (then (call $opt_chk_unpack (local.get $a)) (call $opt_chk_unpack_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14))) (then (call $opt_chk_unpack_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.or (i32.eq (local.get $op) (i32.const 12)) (i32.eq (local.get $op) (i32.const 21))))
      (then (call $opt_chk_unpack (local.get $a)) (return)))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (call $opt_chk_unpack_list (local.get $a)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16)) (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (call $opt_chk_unpack (local.get $a)) (call $opt_chk_unpack (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (call $opt_chk_unpack (local.get $a)) (call $opt_chk_unpack (local.get $b)) (call $opt_chk_unpack (local.get $c)) (return)))
  )

  (func $opt_rw_unpack_list (param $head i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (call $opt_rw_unpack (local.get $cur))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
  )

  (func $opt_rw_unpack (param $id i32)
    (local $off i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $ar i32)
    (if (call $opt_vis_mark (local.get $id)) (then (return)))
    (local.set $off (call $ir_off (local.get $id)))
    (local.set $op (i32.load          (local.get $off)))
    (local.set $a  (i32.load offset=4 (local.get $off)))
    (local.set $b  (i32.load offset=8 (local.get $off)))
    (local.set $c  (i32.load offset=12 (local.get $off)))
    (if (i32.eq (local.get $op) (i32.const 3)) (then (call $opt_rw_unpack (local.get $b)) (call $opt_rw_unpack (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 4)) (then (call $opt_rw_unpack (local.get $a)) (call $opt_rw_unpack (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 5)) (then (call $opt_rw_unpack (local.get $b)) (call $opt_rw_unpack (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (call $opt_rw_unpack (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 7)) (then (call $opt_rw_unpack (local.get $a)) (call $opt_rw_unpack (local.get $b)) (call $opt_rw_unpack (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 8))
      (then
        (call $opt_rw_unpack_list (local.get $b))
        (if (i32.lt_u (local.get $a) (i32.const 2048))
          (then
            (local.set $ar (i32.load (i32.add (global.get $OPT_UNPACK_AR) (i32.shl (local.get $a) (i32.const 2)))))
            (if (i32.gt_u (local.get $ar) (i32.const 0))
              (then
                (i32.store offset=8  (local.get $off) (call $opt_b (local.get $b)))
                (i32.store offset=12 (local.get $off) (local.get $ar))))))
        (return)))
    (if (i32.eq (local.get $op) (i32.const 9)) (then (call $opt_rw_unpack (local.get $a)) (call $opt_rw_unpack_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14))) (then (call $opt_rw_unpack_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.or (i32.eq (local.get $op) (i32.const 12)) (i32.eq (local.get $op) (i32.const 21))))
      (then (call $opt_rw_unpack (local.get $a)) (return)))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (call $opt_rw_unpack_list (local.get $a)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16)) (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (call $opt_rw_unpack (local.get $a)) (call $opt_rw_unpack (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (call $opt_rw_unpack (local.get $a)) (call $opt_rw_unpack (local.get $b)) (call $opt_rw_unpack (local.get $c)) (return)))
  )

  (func $opt_shift_down1_list (param $head i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (call $opt_shift_down1 (local.get $cur))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
  )

  (func $opt_shift_down1 (param $id i32)
    (local $off i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (if (call $opt_vis_mark (local.get $id)) (then (return)))
    (local.set $off (call $ir_off (local.get $id)))
    (local.set $op (i32.load          (local.get $off)))
    (local.set $a  (i32.load offset=4 (local.get $off)))
    (local.set $b  (i32.load offset=8 (local.get $off)))
    (local.set $c  (i32.load offset=12 (local.get $off)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 2)) (i32.eq (local.get $op) (i32.const 3)))
      (then
        (if (i32.gt_u (local.get $a) (i32.const 0))
          (then (i32.store offset=4 (local.get $off) (i32.sub (local.get $a) (i32.const 1)))))
        (if (i32.eq (local.get $op) (i32.const 3))
          (then (call $opt_shift_down1 (local.get $b)) (call $opt_shift_down1 (local.get $c))))
        (return)))
    (if (i32.eq (local.get $op) (i32.const 4)) (then (call $opt_shift_down1 (local.get $a)) (call $opt_shift_down1 (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 5)) (then (call $opt_shift_down1 (local.get $b)) (call $opt_shift_down1 (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (call $opt_shift_down1 (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 7)) (then (call $opt_shift_down1 (local.get $a)) (call $opt_shift_down1 (local.get $b)) (call $opt_shift_down1 (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 8)) (then (call $opt_shift_down1_list (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 9)) (then (call $opt_shift_down1 (local.get $a)) (call $opt_shift_down1_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14))) (then (call $opt_shift_down1_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.or (i32.eq (local.get $op) (i32.const 12)) (i32.eq (local.get $op) (i32.const 21))))
      (then (call $opt_shift_down1 (local.get $a)) (return)))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (call $opt_shift_down1_list (local.get $a)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16)) (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (call $opt_shift_down1 (local.get $a)) (call $opt_shift_down1 (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (call $opt_shift_down1 (local.get $a)) (call $opt_shift_down1 (local.get $b)) (call $opt_shift_down1 (local.get $c)) (return)))
  )

  (func $opt_unpack_packed_fns
    (local $fid i32)
    (local $foff i32)
    (local $flags i32)
    (local $ar i32)
    (local $any i32)
    (local $body i32)
    (local $k i32)

    (if (i32.gt_u (global.get $ir_fn_cnt) (i32.const 2048)) (then (return)))
    (memory.fill (global.get $OPT_UNPACK_AR) (i32.const 0) (i32.shl (global.get $ir_fn_cnt) (i32.const 2)))

    ;; 1. Find candidates: flags&8 != 0, arity==1, 17 <= opt_meta1 <= 32, not in closure table (table_idx < 0)
    (local.set $fid (i32.const 0))
    (block $c_done
      (loop $c_lp
        (br_if $c_done (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (local.set $foff (call $ir_fn_off (local.get $fid)))
        (local.set $flags (i32.load offset=16 (local.get $foff)))
        (local.set $ar    (i32.load offset=28 (local.get $foff)))
        (if (i32.and (i32.ne (i32.and (local.get $flags) (i32.const 8)) (i32.const 0))
              (i32.and (i32.eq (i32.load offset=4 (local.get $foff)) (i32.const 1))
                (i32.and (i32.ge_u (local.get $ar) (i32.const 17))
                  (i32.and (i32.le_u (local.get $ar) (i32.const 32))
                           (i32.lt_s (i32.load offset=20 (local.get $foff)) (i32.const 0))))))
          (then
            (i32.store (i32.add (global.get $OPT_UNPACK_AR) (i32.shl (local.get $fid) (i32.const 2))) (local.get $ar))
            (local.set $any (i32.const 1))))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $c_lp)
      )
    )
    (if (i32.eqz (local.get $any)) (then (return)))

    ;; 2. Verify all call sites pass IR_CTOR(..., ar)
    (memory.fill (global.get $OPT_VISITED) (i32.const 0) (global.get $ir_node_cnt))
    (local.set $fid (i32.const 0))
    (block $v_done
      (loop $v_lp
        (br_if $v_done (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (call $opt_chk_unpack (i32.load offset=12 (call $ir_fn_off (local.get $fid))))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $v_lp)
      )
    )

    ;; 3. Peel leading unpack lets + shift locals down by 1 in each surviving candidate
    (local.set $fid (i32.const 0))
    (block $p_done
      (loop $p_lp
        (br_if $p_done (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (local.set $ar (i32.load (i32.add (global.get $OPT_UNPACK_AR) (i32.shl (local.get $fid) (i32.const 2)))))
        (if (i32.gt_u (local.get $ar) (i32.const 0))
          (then
            (local.set $foff (call $ir_fn_off (local.get $fid)))
            (local.set $body (i32.load offset=12 (local.get $foff)))
            (local.set $k (i32.const 0))
            (block $peel_done
              (loop $peel_lp
                (br_if $peel_done (i32.ge_u (local.get $k) (local.get $ar)))
                (if (i32.ne (call $opt_op (local.get $body)) (i32.const 3))
                  (then
                    (i32.store (i32.add (global.get $OPT_UNPACK_AR) (i32.shl (local.get $fid) (i32.const 2))) (i32.const 0))
                    (br $peel_done)))
                (local.set $body (call $opt_c (local.get $body)))
                (local.set $k (i32.add (local.get $k) (i32.const 1)))
                (br $peel_lp)
              )
            )
            (if (i32.gt_u (i32.load (i32.add (global.get $OPT_UNPACK_AR) (i32.shl (local.get $fid) (i32.const 2)))) (i32.const 0))
              (then
                (memory.fill (global.get $OPT_VISITED) (i32.const 0) (global.get $ir_node_cnt))
                (call $opt_shift_down1 (local.get $body))
                (i32.store offset=4  (local.get $foff) (local.get $ar))
                (i32.store offset=8  (local.get $foff) (i32.sub (i32.load offset=8 (local.get $foff)) (i32.const 1)))
                (i32.store offset=12 (local.get $foff) (local.get $body))
                (i32.store offset=16 (local.get $foff) (i32.and (i32.load offset=16 (local.get $foff)) (i32.const -9)))))))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $p_lp)
      )
    )

    ;; 4. Rewrite all call sites
    (memory.fill (global.get $OPT_VISITED) (i32.const 0) (global.get $ir_node_cnt))
    (local.set $fid (i32.const 0))
    (block $r_done
      (loop $r_lp
        (br_if $r_done (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (call $opt_rw_unpack (i32.load offset=12 (call $ir_fn_off (local.get $fid))))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $r_lp)
      )
    )
  )

  ;; ==========================================================================
  ;; Pass 0b: Path-Sensitive Decision-Tree Pruning (collapses multi-scrutinee
  ;; match DAGs like queens/solve from 1.3 MiB -> ~3 KiB!)
  ;; ==========================================================================

  (func $opt_pf_resolve (param $l i32) (result i32)
    (local $a i32)
    (if (i32.lt_u (local.get $l) (i32.const 4096))
      (then
        (local.set $a (i32.load (i32.add (global.get $OPT_ALIAS) (i32.shl (local.get $l) (i32.const 2)))))
        (if (i32.ge_s (local.get $a) (i32.const 0))
          (then (return (local.get $a))))))
    (local.get $l)
  )

  ;; Evaluate (op, var, val, is_tag) against active path facts:
  ;; returns 1=known true, 0=known false, -1=unknown
  (func $opt_pf_eval (param $op i32) (param $var i32) (param $val i32) (param $is_tag i32) (result i32)
    (local $i i32)
    (local $off i32)
    (local $fk i32)
    (local $fvar i32)
    (local $fval i32)
    (local.set $i (global.get $opt_pf_sp))
    (block $done
      (loop $lp
        (br_if $done (i32.le_s (local.get $i) (i32.const 0)))
        (local.set $i (i32.sub (local.get $i) (i32.const 1)))
        (local.set $off (i32.add (global.get $OPT_PFACTS) (i32.mul (local.get $i) (i32.const 12))))
        (local.set $fk   (i32.load          (local.get $off)))
        (local.set $fvar (i32.load offset=4 (local.get $off)))
        (local.set $fval (i32.load offset=8 (local.get $off)))
        (if (i32.eq (local.get $fvar) (local.get $var))
          (then
            ;; fk=0: barrier (local was redefined; stop scanning outer facts)
            (if (i32.eqz (local.get $fk)) (then (return (i32.const -1))))
            (if (i32.eqz (local.get $is_tag))
              (then
                ;; fk=1: var == fval
                (if (i32.eq (local.get $fk) (i32.const 1))
                  (then
                    (if (i32.eq (local.get $op) (i32.const 10)) (then (return (i32.eq (local.get $fval) (local.get $val)))))
                    (if (i32.eq (local.get $op) (i32.const 11)) (then (return (i32.ne (local.get $fval) (local.get $val)))))
                    (if (i32.eq (local.get $op) (i32.const 15)) (then (return (i32.ge_u (local.get $fval) (local.get $val)))))))
                ;; fk=2: var != fval
                (if (i32.eq (local.get $fk) (i32.const 2))
                  (then
                    (if (i32.and (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $fval) (local.get $val))) (then (return (i32.const 0))))
                    (if (i32.and (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $fval) (local.get $val))) (then (return (i32.const 1))))
                    (if (i32.and (i32.eq (local.get $op) (i32.const 15))
                                 (i32.and (i32.eqz (local.get $fval)) (i32.eq (local.get $val) (i32.const 1))))
                      (then (return (i32.const 1))))))
                ;; fk=3: var >= fval
                (if (i32.eq (local.get $fk) (i32.const 3))
                  (then
                    (if (i32.and (i32.eq (local.get $op) (i32.const 10)) (i32.lt_u (local.get $val) (local.get $fval))) (then (return (i32.const 0))))
                    (if (i32.and (i32.eq (local.get $op) (i32.const 11)) (i32.lt_u (local.get $val) (local.get $fval))) (then (return (i32.const 1))))
                    (if (i32.and (i32.eq (local.get $op) (i32.const 15)) (i32.ge_u (local.get $fval) (local.get $val))) (then (return (i32.const 1))))))
                ;; fk=4: var < fval
                (if (i32.eq (local.get $fk) (i32.const 4))
                  (then
                    (if (i32.and (i32.eq (local.get $op) (i32.const 10)) (i32.ge_u (local.get $val) (local.get $fval))) (then (return (i32.const 0))))
                    (if (i32.and (i32.eq (local.get $op) (i32.const 11)) (i32.ge_u (local.get $val) (local.get $fval))) (then (return (i32.const 1))))
                    (if (i32.and (i32.eq (local.get $op) (i32.const 15)) (i32.ge_u (local.get $val) (local.get $fval))) (then (return (i32.const 0)))))))
              (else
                ;; fk=5: tag(var) == fval
                (if (i32.eq (local.get $fk) (i32.const 5))
                  (then
                    (if (i32.eq (local.get $op) (i32.const 10)) (then (return (i32.eq (local.get $fval) (local.get $val)))))
                    (if (i32.eq (local.get $op) (i32.const 11)) (then (return (i32.ne (local.get $fval) (local.get $val)))))))
                ;; fk=6: tag(var) != fval
                (if (i32.eq (local.get $fk) (i32.const 6))
                  (then
                    (if (i32.and (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $fval) (local.get $val))) (then (return (i32.const 0))))
                    (if (i32.and (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $fval) (local.get $val))) (then (return (i32.const 1))))))))))
        (br $lp)
      )
    )
    (i32.const -1)
  )

  (func $opt_pf_push (param $fk i32) (param $var i32) (param $val i32) (result i32)
    (local $sp i32)
    (local $off i32)
    (local.set $sp (global.get $opt_pf_sp))
    (if (i32.ge_u (local.get $sp) (i32.const 64)) (then (return (i32.const 0))))
    (local.set $off (i32.add (global.get $OPT_PFACTS) (i32.mul (local.get $sp) (i32.const 12))))
    (i32.store          (local.get $off) (local.get $fk))
    (i32.store offset=4 (local.get $off) (local.get $var))
    (i32.store offset=8 (local.get $off) (local.get $val))
    (global.set $opt_pf_sp (i32.add (local.get $sp) (i32.const 1)))
    (i32.const 1)
  )

  (func $opt_prune (param $id i32) (result i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $old_al i32)
    (local $nb i32)
    (local $nc i32)
    (local $cop i32)
    (local $cl i32)
    (local $cr i32)
    (local $var i32)
    (local $val i32)
    (local $is_tag i32)
    (local $recog i32)
    (local $ev i32)
    (local $tk i32)
    (local $ek i32)
    (local $pushed i32)

    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))

    ;; IR_LOCAL_SET(lidx, val, body): track copy alias lidx -> resolve(src) + push redef barrier
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (local.set $old_al (i32.const -1))
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then
            (local.set $old_al (i32.load (i32.add (global.get $OPT_ALIAS) (i32.shl (local.get $a) (i32.const 2)))))
            (if (i32.and (i32.eq (call $opt_op (local.get $b)) (i32.const 2))
                         (i32.ne (call $opt_a (local.get $b)) (local.get $a)))
              (then
                (i32.store (i32.add (global.get $OPT_ALIAS) (i32.shl (local.get $a) (i32.const 2)))
                  (call $opt_pf_resolve (call $opt_a (local.get $b)))))
              (else
                (i32.store (i32.add (global.get $OPT_ALIAS) (i32.shl (local.get $a) (i32.const 2))) (i32.const -1))))))
        (local.set $pushed (call $opt_pf_push (i32.const 0) (local.get $a) (i32.const 0)))
        (local.set $nc (call $opt_prune (local.get $c)))
        (if (local.get $pushed) (then (global.set $opt_pf_sp (i32.sub (global.get $opt_pf_sp) (i32.const 1)))))
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then (i32.store (i32.add (global.get $OPT_ALIAS) (i32.shl (local.get $a) (i32.const 2))) (local.get $old_al))))
        (if (i32.ne (local.get $nc) (local.get $c))
          (then (return (call $ir_new (i32.const 3) (local.get $a) (local.get $b) (local.get $nc) (i32.const 0)))))
        (return (local.get $id))))

    ;; IR_IF(cond, then_e, else_e)
    (if (i32.eq (local.get $op) (i32.const 7))
      (then
        (local.set $recog (i32.const 0))
        (if (i32.eq (call $opt_op (local.get $a)) (i32.const 5))
          (then
            (local.set $cop (call $opt_a (local.get $a)))
            (local.set $cl  (call $opt_b (local.get $a)))
            (local.set $cr  (call $opt_c (local.get $a)))
            (if (i32.or (i32.eq (local.get $cop) (i32.const 10))
                        (i32.or (i32.eq (local.get $cop) (i32.const 11)) (i32.eq (local.get $cop) (i32.const 15))))
              (then
                ;; LOCAL_GET(x) op CONST(v)
                (if (i32.and (i32.eq (call $opt_op (local.get $cl)) (i32.const 2))
                             (i32.eq (call $opt_op (local.get $cr)) (i32.const 1)))
                  (then
                    (local.set $var (call $opt_pf_resolve (call $opt_a (local.get $cl))))
                    (local.set $val (call $opt_a (local.get $cr)))
                    (local.set $is_tag (i32.const 0))
                    (local.set $recog (i32.const 1))))
                ;; IR_TAG(LOCAL_GET(x)) ==/!= CONST(v)
                (if (i32.and (i32.eqz (local.get $recog))
                      (i32.and (i32.ne (local.get $cop) (i32.const 15))
                        (i32.and (i32.eq (call $opt_op (local.get $cl)) (i32.const 12))
                          (i32.and (i32.eq (call $opt_op (call $opt_a (local.get $cl))) (i32.const 2))
                                   (i32.eq (call $opt_op (local.get $cr)) (i32.const 1))))))
                  (then
                    (local.set $var (call $opt_pf_resolve (call $opt_a (call $opt_a (local.get $cl)))))
                    (local.set $val (call $opt_a (local.get $cr)))
                    (local.set $is_tag (i32.const 1))
                    (local.set $recog (i32.const 1))))))))

        (if (local.get $recog)
          (then
            (local.set $ev (call $opt_pf_eval (local.get $cop) (local.get $var) (local.get $val) (local.get $is_tag)))
            (if (i32.eq (local.get $ev) (i32.const 1)) (then (return (call $opt_prune (local.get $b)))))
            (if (i32.eq (local.get $ev) (i32.const 0)) (then (return (call $opt_prune (local.get $c)))))
            ;; Determine then/else fact kinds
            (if (i32.eqz (local.get $is_tag))
              (then
                (if (i32.eq (local.get $cop) (i32.const 10)) (then (local.set $tk (i32.const 1)) (local.set $ek (i32.const 2))))
                (if (i32.eq (local.get $cop) (i32.const 11)) (then (local.set $tk (i32.const 2)) (local.set $ek (i32.const 1))))
                (if (i32.eq (local.get $cop) (i32.const 15)) (then (local.set $tk (i32.const 3)) (local.set $ek (i32.const 4)))))
              (else
                (if (i32.eq (local.get $cop) (i32.const 10)) (then (local.set $tk (i32.const 5)) (local.set $ek (i32.const 6))))
                (if (i32.eq (local.get $cop) (i32.const 11)) (then (local.set $tk (i32.const 6)) (local.set $ek (i32.const 5))))))
            (local.set $pushed (call $opt_pf_push (local.get $tk) (local.get $var) (local.get $val)))
            (local.set $nb (call $opt_prune (local.get $b)))
            (if (local.get $pushed) (then (global.set $opt_pf_sp (i32.sub (global.get $opt_pf_sp) (i32.const 1)))))
            (local.set $pushed (call $opt_pf_push (local.get $ek) (local.get $var) (local.get $val)))
            (local.set $nc (call $opt_prune (local.get $c)))
            (if (local.get $pushed) (then (global.set $opt_pf_sp (i32.sub (global.get $opt_pf_sp) (i32.const 1)))))
            (if (i32.or (i32.ne (local.get $nb) (local.get $b)) (i32.ne (local.get $nc) (local.get $c)))
              (then (return (call $ir_new (i32.const 7) (local.get $a) (local.get $nb) (local.get $nc) (i32.const 0)))))
            (return (local.get $id))))

        (local.set $nb (call $opt_prune (local.get $b)))
        (local.set $nc (call $opt_prune (local.get $c)))
        (if (i32.or (i32.ne (local.get $nb) (local.get $b)) (i32.ne (local.get $nc) (local.get $c)))
          (then (return (call $ir_new (i32.const 7) (local.get $a) (local.get $nb) (local.get $nc) (i32.const 0)))))
        (return (local.get $id))))

    (local.get $id)
  )

  ;; ==========================================================================
  ;; Pass 4b: Self-TCO Ctor-Param Unboxing (eliminates heap record churn in
  ;; tail loops like editdist/row!) & Scalar-Return Arena Reset (editdist/pair!)
  ;; ==========================================================================

  (global $opt_ub_param (mut i32) (i32.const -1))
  (global $opt_ub_tag   (mut i32) (i32.const -1))
  (global $opt_ub_k     (mut i32) (i32.const 0))
  (global $opt_ub_ok    (mut i32) (i32.const 0))

  (func $opt_ub_chk_list (param $head i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (call $opt_ub_chk (local.get $cur))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
  )

  ;; Check all self-tail-calls in fid: arg $opt_ub_param must be IR_CTOR(same_tag, ..., same_k in 1..4)
  (func $opt_ub_chk (param $id i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $d i32)
    (local $cur i32)
    (local $i i32)
    (if (i32.or (i32.eqz (local.get $id)) (i32.eqz (global.get $opt_ub_ok))) (then (return)))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (local.set $d  (call $opt_d  (local.get $id)))
    (if (i32.eq (local.get $op) (i32.const 3)) (then (call $opt_ub_chk (local.get $b)) (call $opt_ub_chk (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 4)) (then (call $opt_ub_chk (local.get $a)) (call $opt_ub_chk (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 5)) (then (call $opt_ub_chk (local.get $b)) (call $opt_ub_chk (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (call $opt_ub_chk (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 7)) (then (call $opt_ub_chk (local.get $a)) (call $opt_ub_chk (local.get $b)) (call $opt_ub_chk (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 8))
      (then
        (if (i32.and (i32.eq (local.get $a) (global.get $opt_cur_fid)) (i32.ne (local.get $d) (i32.const 0)))
          (then
            (local.set $cur (local.get $b))
            (local.set $i (i32.const 0))
            (block $nth_done
              (loop $nth_lp
                (br_if $nth_done (i32.or (i32.eqz (local.get $cur)) (i32.eq (local.get $i) (global.get $opt_ub_param))))
                (local.set $cur (call $opt_nx (local.get $cur)))
                (local.set $i (i32.add (local.get $i) (i32.const 1)))
                (br $nth_lp)
              )
            )
            (if (i32.or (i32.eqz (local.get $cur))
                        (i32.or (i32.ne (call $opt_op (local.get $cur)) (i32.const 10))
                                (i32.or (i32.eqz (call $opt_c (local.get $cur)))
                                        (i32.gt_u (call $opt_c (local.get $cur)) (i32.const 4)))))
              (then (global.set $opt_ub_ok (i32.const 0)) (return)))
            (if (i32.lt_s (global.get $opt_ub_tag) (i32.const 0))
              (then
                (global.set $opt_ub_tag (call $opt_a (local.get $cur)))
                (global.set $opt_ub_k   (call $opt_c (local.get $cur))))
              (else
                (if (i32.or (i32.ne (call $opt_a (local.get $cur)) (global.get $opt_ub_tag))
                            (i32.ne (call $opt_c (local.get $cur)) (global.get $opt_ub_k)))
                  (then (global.set $opt_ub_ok (i32.const 0)) (return)))))))
        (call $opt_ub_chk_list (local.get $b))
        (return)))
    (if (i32.eq (local.get $op) (i32.const 9)) (then (call $opt_ub_chk (local.get $a)) (call $opt_ub_chk_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14))) (then (call $opt_ub_chk_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.or (i32.eq (local.get $op) (i32.const 12)) (i32.eq (local.get $op) (i32.const 21))))
      (then (call $opt_ub_chk (local.get $a)) (return)))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (call $opt_ub_chk_list (local.get $a)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16)) (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (call $opt_ub_chk (local.get $a)) (call $opt_ub_chk (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (call $opt_ub_chk (local.get $a)) (call $opt_ub_chk (local.get $b)) (call $opt_ub_chk (local.get $c)) (return)))
  )

  (func $opt_ub_rw_list (param $head i32) (param $p i32) (param $tag i32) (param $ubase i32) (result i32)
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
        (local.set $f (call $opt_ub_rw (local.get $cur) (local.get $p) (local.get $tag) (local.get $ubase)))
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

  (func $opt_ub_rw (param $id i32) (param $p i32) (param $tag i32) (param $ubase i32) (result i32)
    (local $off i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $off (call $ir_off (local.get $id)))
    (local.set $op (i32.load          (local.get $off)))
    (local.set $a  (i32.load offset=4 (local.get $off)))
    (local.set $b  (i32.load offset=8 (local.get $off)))
    (local.set $c  (i32.load offset=12 (local.get $off)))
    (if (i32.eq (local.get $op) (i32.const 11))
      (then
        (if (i32.and (i32.ne (local.get $a) (i32.const 0))
              (i32.and (i32.eq (call $opt_op (local.get $a)) (i32.const 2))
                       (i32.eq (call $opt_a (local.get $a)) (local.get $p))))
          (then (return (call $ir_new (i32.const 2) (i32.add (local.get $ubase) (local.get $b)) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (i32.store offset=4 (local.get $off) (call $opt_ub_rw (local.get $a) (local.get $p) (local.get $tag) (local.get $ubase)))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 12))
      (then
        (if (i32.and (i32.ne (local.get $a) (i32.const 0))
              (i32.and (i32.eq (call $opt_op (local.get $a)) (i32.const 2))
                       (i32.eq (call $opt_a (local.get $a)) (local.get $p))))
          (then (return (call $ir_new (i32.const 1) (local.get $tag) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (i32.store offset=4 (local.get $off) (call $opt_ub_rw (local.get $a) (local.get $p) (local.get $tag) (local.get $ubase)))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (i32.store offset=8  (local.get $off) (call $opt_ub_rw (local.get $b) (local.get $p) (local.get $tag) (local.get $ubase)))
        (i32.store offset=12 (local.get $off) (call $opt_ub_rw (local.get $c) (local.get $p) (local.get $tag) (local.get $ubase)))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 4))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_ub_rw (local.get $a) (local.get $p) (local.get $tag) (local.get $ubase)))
        (i32.store offset=8 (local.get $off) (call $opt_ub_rw (local.get $b) (local.get $p) (local.get $tag) (local.get $ubase)))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 5))
      (then
        (i32.store offset=8  (local.get $off) (call $opt_ub_rw (local.get $b) (local.get $p) (local.get $tag) (local.get $ubase)))
        (i32.store offset=12 (local.get $off) (call $opt_ub_rw (local.get $c) (local.get $p) (local.get $tag) (local.get $ubase)))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 6))
      (then (i32.store offset=8 (local.get $off) (call $opt_ub_rw (local.get $b) (local.get $p) (local.get $tag) (local.get $ubase))) (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then
        (i32.store offset=4  (local.get $off) (call $opt_ub_rw (local.get $a) (local.get $p) (local.get $tag) (local.get $ubase)))
        (i32.store offset=8  (local.get $off) (call $opt_ub_rw (local.get $b) (local.get $p) (local.get $tag) (local.get $ubase)))
        (i32.store offset=12 (local.get $off) (call $opt_ub_rw (local.get $c) (local.get $p) (local.get $tag) (local.get $ubase)))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 8))
      (then (i32.store offset=8 (local.get $off) (call $opt_ub_rw_list (local.get $b) (local.get $p) (local.get $tag) (local.get $ubase))) (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 9))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_ub_rw (local.get $a) (local.get $p) (local.get $tag) (local.get $ubase)))
        (i32.store offset=8 (local.get $off) (call $opt_ub_rw_list (local.get $b) (local.get $p) (local.get $tag) (local.get $ubase)))
        (return (local.get $id))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14)))
      (then (i32.store offset=8 (local.get $off) (call $opt_ub_rw_list (local.get $b) (local.get $p) (local.get $tag) (local.get $ubase))) (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 21))
      (then (i32.store offset=4 (local.get $off) (call $opt_ub_rw (local.get $a) (local.get $p) (local.get $tag) (local.get $ubase))) (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 15))
      (then (i32.store offset=4 (local.get $off) (call $opt_ub_rw_list (local.get $a) (local.get $p) (local.get $tag) (local.get $ubase))) (return (local.get $id))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16)) (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then
        (i32.store offset=4 (local.get $off) (call $opt_ub_rw (local.get $a) (local.get $p) (local.get $tag) (local.get $ubase)))
        (i32.store offset=8 (local.get $off) (call $opt_ub_rw (local.get $b) (local.get $p) (local.get $tag) (local.get $ubase)))
        (return (local.get $id))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then
        (i32.store offset=4  (local.get $off) (call $opt_ub_rw (local.get $a) (local.get $p) (local.get $tag) (local.get $ubase)))
        (i32.store offset=8  (local.get $off) (call $opt_ub_rw (local.get $b) (local.get $p) (local.get $tag) (local.get $ubase)))
        (i32.store offset=12 (local.get $off) (call $opt_ub_rw (local.get $c) (local.get $p) (local.get $tag) (local.get $ubase)))
        (return (local.get $id))))
    (local.get $id)
  )

  (func $opt_try_tco_unbox (param $fid i32)
    (local $foff i32)
    (local $arity i32)
    (local $nlocals i32)
    (local $body i32)
    (local $p i32)
    (local $ubase i32)
    (local $doff i32)
    (local.set $foff (call $ir_fn_off (local.get $fid)))
    (local.set $arity   (i32.load offset=4 (local.get $foff)))
    (local.set $nlocals (i32.load offset=8 (local.get $foff)))
    (local.set $body    (i32.load offset=12 (local.get $foff)))
    (if (i32.gt_u (local.get $nlocals) (i32.const 480)) (then (return)))
    (memory.fill (global.get $OPT_USE_CNT) (i32.const 0) (i32.shl (local.get $nlocals) (i32.const 2)))
    (memory.fill (global.get $OPT_ESC_CNT) (i32.const 0) (i32.shl (local.get $nlocals) (i32.const 2)))
    (memory.fill (global.get $OPT_DEF_CNT) (i32.const 0) (i32.shl (local.get $nlocals) (i32.const 2)))
    (global.set $opt_cur_fid (local.get $fid))
    (global.set $opt_cur_arity (local.get $arity))
    (call $opt_scan (local.get $body))
    (local.set $p (i32.const 0))
    (block $p_done
      (loop $p_lp
        (br_if $p_done (i32.ge_u (local.get $p) (local.get $arity)))
        (if (i32.and (i32.eqz (i32.load (i32.add (global.get $OPT_ESC_CNT) (i32.shl (local.get $p) (i32.const 2)))))
                     (i32.gt_u (i32.load (i32.add (global.get $OPT_USE_CNT) (i32.shl (local.get $p) (i32.const 2)))) (i32.const 0)))
          (then
            (global.set $opt_ub_param (local.get $p))
            (global.set $opt_ub_tag   (i32.const -1))
            (global.set $opt_ub_k     (i32.const 0))
            (global.set $opt_ub_ok    (i32.const 1))
            (call $opt_ub_chk (local.get $body))
            (if (i32.and (global.get $opt_ub_ok) (i32.gt_u (global.get $opt_ub_k) (i32.const 0)))
              (then
                (local.set $ubase (local.get $nlocals))
                (i32.store offset=8 (local.get $foff) (i32.add (local.get $nlocals) (global.get $opt_ub_k)))
                (local.set $body (call $opt_ub_rw (local.get $body) (local.get $p) (global.get $opt_ub_tag) (local.get $ubase)))
                (local.set $body (call $opt_fold (local.get $body)))
                (i32.store offset=12 (local.get $foff) (local.get $body))
                (local.set $doff (i32.add (global.get $OPT_SIMD_DESC) (i32.shl (local.get $fid) (i32.const 6))))
                (i32.store          (local.get $doff) (local.get $p))
                (i32.store offset=4 (local.get $doff) (global.get $opt_ub_k))
                (i32.store offset=8 (local.get $doff) (local.get $ubase))
                (i32.store offset=12 (local.get $doff) (global.get $opt_ub_tag))
                (i32.store offset=16 (local.get $foff) (i32.or (i32.load offset=16 (local.get $foff)) (global.get $FN_FLAG_TCO_UNBOX)))
                (i32.store offset=24 (local.get $foff) (local.get $doff))
                (return)))))
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (br $p_lp)
      )
    )
  )

  ;; Check if expression is guaranteed to return a scalar (not a heap pointer)
  (func $opt_expr_is_scalar (param $id i32) (result i32)
    (local $op i32)
    (local $a i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 1))))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (if (i32.eq (local.get $op) (i32.const 1)) (then (return (i32.const 1))))
    (if (i32.eq (local.get $op) (i32.const 3)) (then (return (call $opt_expr_is_scalar (call $opt_c (local.get $id))))))
    (if (i32.eq (local.get $op) (i32.const 4)) (then (return (call $opt_expr_is_scalar (call $opt_b (local.get $id))))))
    (if (i32.eq (local.get $op) (i32.const 5)) (then (return (i32.ne (local.get $a) (i32.const 40)))))
    (if (i32.eq (local.get $op) (i32.const 6))
      (then (return (i32.or (i32.le_u (local.get $a) (i32.const 8)) (i32.eq (local.get $a) (i32.const 13))))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then (return (i32.and (call $opt_expr_is_scalar (call $opt_b (local.get $id)))
                             (call $opt_expr_is_scalar (call $opt_c (local.get $id)))))))
    (if (i32.eq (local.get $op) (i32.const 8))
      (then
        (if (i32.lt_u (local.get $a) (i32.const 2048))
          (then (return (i32.eqz (i32.load (i32.add (global.get $OPT_FN_RETPTR) (i32.shl (local.get $a) (i32.const 2))))))))))
    (if (i32.eq (local.get $op) (i32.const 12)) (then (return (i32.const 1))))
    (if (i32.eq (local.get $op) (i32.const 22)) (then (return (i32.const 1))))
    (i32.const 0)
  )

  ;; Check if expression directly allocates an array (IR_ARR_NEW/ALLOC/SLICE/PUSH)
  (func $opt_has_arr_alloc_list (param $head i32) (result i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (if (call $opt_has_arr_alloc (local.get $cur)) (then (return (i32.const 1))))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
    (i32.const 0)
  )

  (func $opt_has_arr_alloc (param $id i32) (result i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 15))
                (i32.or (i32.eq (local.get $op) (i32.const 16))
                        (i32.or (i32.eq (local.get $op) (i32.const 19)) (i32.eq (local.get $op) (i32.const 20)))))
      (then (return (i32.const 1))))
    (if (i32.eq (local.get $op) (i32.const 3)) (then (return (i32.or (call $opt_has_arr_alloc (local.get $b)) (call $opt_has_arr_alloc (local.get $c))))))
    (if (i32.eq (local.get $op) (i32.const 4)) (then (return (i32.or (call $opt_has_arr_alloc (local.get $a)) (call $opt_has_arr_alloc (local.get $b))))))
    (if (i32.eq (local.get $op) (i32.const 5)) (then (return (i32.or (call $opt_has_arr_alloc (local.get $b)) (call $opt_has_arr_alloc (local.get $c))))))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (return (call $opt_has_arr_alloc (local.get $b)))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then (return (i32.or (call $opt_has_arr_alloc (local.get $a))
                            (i32.or (call $opt_has_arr_alloc (local.get $b)) (call $opt_has_arr_alloc (local.get $c)))))))
    (if (i32.eq (local.get $op) (i32.const 8)) (then (return (call $opt_has_arr_alloc_list (local.get $b)))))
    (if (i32.eq (local.get $op) (i32.const 10)) (then (return (call $opt_has_arr_alloc_list (local.get $b)))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $op) (i32.const 12))) (then (return (call $opt_has_arr_alloc (local.get $a)))))
    (if (i32.eq (local.get $op) (i32.const 17)) (then (return (i32.or (call $opt_has_arr_alloc (local.get $a)) (call $opt_has_arr_alloc (local.get $b))))))
    (if (i32.eq (local.get $op) (i32.const 18))
      (then (return (i32.or (call $opt_has_arr_alloc (local.get $a))
                            (i32.or (call $opt_has_arr_alloc (local.get $b)) (call $opt_has_arr_alloc (local.get $c)))))))
    (i32.const 0)
  )

  ;; Check if all uses of params 0..arity-1 in expr are strictly scalar (only binop/unop/cond/idx)
  (func $opt_params_scalar_list (param $head i32) (param $arity i32) (result i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (if (i32.eqz (call $opt_params_scalar (local.get $cur) (local.get $arity) (i32.const 0)))
          (then (return (i32.const 0))))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
    (i32.const 1)
  )

  (func $opt_params_scalar (param $id i32) (param $arity i32) (param $in_scalar i32) (result i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 1))))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (if (i32.eq (local.get $op) (i32.const 2))
      (then
        (if (i32.and (i32.lt_u (local.get $a) (local.get $arity)) (i32.eqz (local.get $in_scalar)))
          (then (return (i32.const 0))))
        (return (i32.const 1))))
    (if (i32.eq (local.get $op) (i32.const 3))
      (then (return (i32.and (call $opt_params_scalar (local.get $b) (local.get $arity) (i32.const 0))
                             (call $opt_params_scalar (local.get $c) (local.get $arity) (local.get $in_scalar))))))
    (if (i32.eq (local.get $op) (i32.const 4))
      (then (return (i32.and (call $opt_params_scalar (local.get $a) (local.get $arity) (i32.const 0))
                             (call $opt_params_scalar (local.get $b) (local.get $arity) (local.get $in_scalar))))))
    (if (i32.eq (local.get $op) (i32.const 5))
      (then
        (if (i32.eq (local.get $a) (i32.const 40)) (then (return (i32.const 0))))
        (return (i32.and (call $opt_params_scalar (local.get $b) (local.get $arity) (i32.const 1))
                         (call $opt_params_scalar (local.get $c) (local.get $arity) (i32.const 1))))))
    (if (i32.eq (local.get $op) (i32.const 6))
      (then
        (if (i32.le_u (local.get $a) (i32.const 8))
          (then (return (call $opt_params_scalar (local.get $b) (local.get $arity) (i32.const 1)))))
        (return (call $opt_params_scalar (local.get $b) (local.get $arity) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then (return (i32.and (call $opt_params_scalar (local.get $a) (local.get $arity) (i32.const 1))
                             (i32.and (call $opt_params_scalar (local.get $b) (local.get $arity) (local.get $in_scalar))
                                      (call $opt_params_scalar (local.get $c) (local.get $arity) (local.get $in_scalar)))))))
    (if (i32.eq (local.get $op) (i32.const 8)) (then (return (call $opt_params_scalar_list (local.get $b) (local.get $arity)))))
    (if (i32.eq (local.get $op) (i32.const 9)) (then (return (i32.const 0))))
    (if (i32.eq (local.get $op) (i32.const 10)) (then (return (call $opt_params_scalar_list (local.get $b) (local.get $arity)))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $op) (i32.const 12)))
      (then (return (call $opt_params_scalar (local.get $a) (local.get $arity) (i32.const 0)))))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (return (call $opt_params_scalar_list (local.get $a) (local.get $arity)))))
    (if (i32.eq (local.get $op) (i32.const 16))
      (then (return (i32.and (call $opt_params_scalar (local.get $a) (local.get $arity) (i32.const 1))
                             (call $opt_params_scalar (local.get $b) (local.get $arity) (i32.const 0))))))
    (if (i32.eq (local.get $op) (i32.const 17))
      (then (return (i32.and (call $opt_params_scalar (local.get $a) (local.get $arity) (i32.const 0))
                             (call $opt_params_scalar (local.get $b) (local.get $arity) (i32.const 1))))))
    (if (i32.eq (local.get $op) (i32.const 18))
      (then (return (i32.and (call $opt_params_scalar (local.get $a) (local.get $arity) (i32.const 0))
                             (i32.and (call $opt_params_scalar (local.get $b) (local.get $arity) (i32.const 1))
                                      (call $opt_params_scalar (local.get $c) (local.get $arity) (i32.const 0)))))))
    (i32.const 1)
  )

  (func $opt_mark_arena_reset
    (local $fid i32)
    (local $foff i32)
    (local $flags i32)
    (local $arity i32)
    (local $body i32)
    (local $round i32)
    (if (i32.gt_u (global.get $ir_fn_cnt) (i32.const 2048))
      (then (return)))
    ;; Assume all functions may return ptr (1), refine to 0 for guaranteed scalar returners
    (memory.fill (global.get $OPT_FN_RETPTR) (i32.const 1) (i32.shl (global.get $ir_fn_cnt) (i32.const 2)))
    (local.set $fid (i32.const 0))
    (block $init_d
      (loop $init_l
        (br_if $init_d (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (i32.store (i32.add (global.get $OPT_FN_RETPTR) (i32.shl (local.get $fid) (i32.const 2))) (i32.const 1))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $init_l)
      )
    )
    (local.set $round (i32.const 0))
    (block $fp_d
      (loop $fp_l
        (br_if $fp_d (i32.ge_u (local.get $round) (i32.const 3)))
        (local.set $fid (i32.const 0))
        (block $f_d
          (loop $f_l
            (br_if $f_d (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
            (local.set $body (i32.load offset=12 (call $ir_fn_off (local.get $fid))))
            (if (call $opt_expr_is_scalar (local.get $body))
              (then (i32.store (i32.add (global.get $OPT_FN_RETPTR) (i32.shl (local.get $fid) (i32.const 2))) (i32.const 0))))
            (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
            (br $f_l)
          )
        )
        (local.set $round (i32.add (local.get $round) (i32.const 1)))
        (br $fp_l)
      )
    )
    ;; Mark scalar-returning, scalar-param, array-allocating functions with FN_FLAG_ARENA_RESET
    (local.set $fid (i32.const 0))
    (block $m_d
      (loop $m_l
        (br_if $m_d (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (local.set $foff (call $ir_fn_off (local.get $fid)))
        (local.set $flags (i32.load offset=16 (local.get $foff)))
        (local.set $arity (i32.load offset=4 (local.get $foff)))
        (local.set $body  (i32.load offset=12 (local.get $foff)))
        (if (i32.and (i32.eqz (i32.and (local.get $flags) (i32.const 7)))
              (i32.and (i32.eqz (i32.load (i32.add (global.get $OPT_FN_RETPTR) (i32.shl (local.get $fid) (i32.const 2)))))
                (i32.and (call $opt_has_arr_alloc (local.get $body))
                         (call $opt_params_scalar (local.get $body) (local.get $arity) (i32.const 0)))))
          (then
            (i32.store offset=16 (local.get $foff) (i32.or (local.get $flags) (global.get $FN_FLAG_ARENA_RESET)))))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $m_l)
      )
    )
  )

  ;; ==========================================================================
  ;; Pass 5: Whole-Program Pointer Linearity Check + Linear-Match IR_FREE
  ;; Reclaims dead 8B..20B constructors via size-class freelists ($fl1..$fl4)
  ;; when the program is proven strictly linear for heap pointers (queens,
  ;; tree-bitonic, etc.) — 0 regressions on aliased/shared programs!
  ;; ==========================================================================

  (func $opt_uses_local_list (param $head i32) (param $l i32) (result i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (if (call $opt_uses_local (local.get $cur) (local.get $l)) (then (return (i32.const 1))))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
    (i32.const 0)
  )

  (func $opt_uses_local (param $id i32) (param $l i32) (result i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (if (i32.or (i32.eqz (local.get $id)) (i32.lt_s (local.get $l) (i32.const 0))) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (if (i32.eq (local.get $op) (i32.const 2)) (then (return (i32.eq (local.get $a) (local.get $l)))))
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (if (call $opt_uses_local (local.get $b) (local.get $l)) (then (return (i32.const 1))))
        (if (i32.eq (local.get $a) (local.get $l)) (then (return (i32.const 0))))
        (return (call $opt_uses_local (local.get $c) (local.get $l)))))
    (if (i32.eq (local.get $op) (i32.const 4))
      (then (return (i32.or (call $opt_uses_local (local.get $a) (local.get $l)) (call $opt_uses_local (local.get $b) (local.get $l))))))
    (if (i32.eq (local.get $op) (i32.const 5))
      (then (return (i32.or (call $opt_uses_local (local.get $b) (local.get $l)) (call $opt_uses_local (local.get $c) (local.get $l))))))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (return (call $opt_uses_local (local.get $b) (local.get $l)))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then (return (i32.or (call $opt_uses_local (local.get $a) (local.get $l))
                            (i32.or (call $opt_uses_local (local.get $b) (local.get $l)) (call $opt_uses_local (local.get $c) (local.get $l)))))))
    (if (i32.eq (local.get $op) (i32.const 8)) (then (return (call $opt_uses_local_list (local.get $b) (local.get $l)))))
    (if (i32.eq (local.get $op) (i32.const 9))
      (then (return (i32.or (call $opt_uses_local (local.get $a) (local.get $l)) (call $opt_uses_local_list (local.get $b) (local.get $l))))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14)))
      (then (return (call $opt_uses_local_list (local.get $b) (local.get $l)))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11))
                (i32.or (i32.eq (local.get $op) (i32.const 12)) (i32.eq (local.get $op) (i32.const 21))))
      (then (return (call $opt_uses_local (local.get $a) (local.get $l)))))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (return (call $opt_uses_local_list (local.get $a) (local.get $l)))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16))
                (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (return (i32.or (call $opt_uses_local (local.get $a) (local.get $l)) (call $opt_uses_local (local.get $b) (local.get $l))))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (return (i32.or (call $opt_uses_local (local.get $a) (local.get $l))
                            (i32.or (call $opt_uses_local (local.get $b) (local.get $l)) (call $opt_uses_local (local.get $c) (local.get $l)))))))
    (if (i32.eq (local.get $op) (i32.const 23))
      (then (return (i32.or (call $opt_uses_local (local.get $a) (local.get $l)) (call $opt_uses_local (local.get $c) (local.get $l))))))
    (i32.const 0)
  )

  ;; Count max escaping (non-destructuring) uses of local $l along any single path
  (func $opt_max_esc_list (param $head i32) (param $l i32) (result i32)
    (local $cur i32)
    (local $sum i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (local.set $sum (i32.add (local.get $sum) (call $opt_max_esc (local.get $cur) (local.get $l))))
        (if (i32.gt_u (local.get $sum) (i32.const 1)) (then (return (i32.const 2))))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
    (local.get $sum)
  )

  (func $opt_max_esc (param $id i32) (param $l i32) (result i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $u1 i32)
    (local $u2 i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (if (i32.eq (local.get $op) (i32.const 2)) (then (return (i32.eq (local.get $a) (local.get $l)))))
    ;; IR_FIELD(LOCAL_GET(l), any k) consumes ownership of l (count=1); IR_TAG is 0
    (if (i32.eq (local.get $op) (i32.const 11))
      (then
        (if (i32.and (i32.ne (local.get $a) (i32.const 0)) (i32.eq (call $opt_op (local.get $a)) (i32.const 2)))
          (then
            (if (i32.eq (call $opt_a (local.get $a)) (local.get $l))
              (then (return (i32.const 1))))
            (return (i32.const 0))))
        (return (call $opt_max_esc (local.get $a) (local.get $l)))))
    (if (i32.eq (local.get $op) (i32.const 12))
      (then
        (if (i32.and (i32.ne (local.get $a) (i32.const 0)) (i32.eq (call $opt_op (local.get $a)) (i32.const 2)))
          (then (return (i32.const 0))))
        (return (call $opt_max_esc (local.get $a) (local.get $l)))))
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        ;; If let dst = LOCAL_GET(l) in c: count escaping uses of dst in c + escaping uses of l in c!
        (if (i32.and (i32.eq (call $opt_op (local.get $b)) (i32.const 2))
              (i32.and (i32.eq (call $opt_a (local.get $b)) (local.get $l))
                       (i32.ne (local.get $a) (local.get $l))))
          (then
            (return (i32.add (call $opt_max_esc (local.get $c) (local.get $a))
                             (call $opt_max_esc (local.get $c) (local.get $l))))))
        ;; If let dst = IR_FIELD(LOCAL_GET(l), any k) in c (spine field unpack): max(1, max_esc(c, l))
        (if (i32.eq (call $opt_op (local.get $b)) (i32.const 11))
          (then
            (if (i32.ne (call $opt_a (local.get $b)) (i32.const 0))
              (then
                (if (i32.and (i32.eq (call $opt_op (call $opt_a (local.get $b))) (i32.const 2))
                             (i32.eq (call $opt_a (call $opt_a (local.get $b))) (local.get $l)))
                  (then
                    (local.set $u1 (call $opt_max_esc (local.get $c) (local.get $l)))
                    (return (select (local.get $u1) (i32.const 1) (i32.gt_u (local.get $u1) (i32.const 1))))))))))
        (return (i32.add (call $opt_max_esc (local.get $b) (local.get $l))
                         (call $opt_max_esc (local.get $c) (local.get $l))))))
    (if (i32.eq (local.get $op) (i32.const 4))
      (then
        ;; Dropped IR_FIELD in IR_SEQ does not count as an escaping use
        (if (i32.eq (call $opt_op (local.get $a)) (i32.const 11))
          (then (return (call $opt_max_esc (local.get $b) (local.get $l)))))
        (return (i32.add (call $opt_max_esc (local.get $a) (local.get $l)) (call $opt_max_esc (local.get $b) (local.get $l))))))
    (if (i32.eq (local.get $op) (i32.const 5))
      (then (return (i32.add (call $opt_max_esc (local.get $b) (local.get $l)) (call $opt_max_esc (local.get $c) (local.get $l))))))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (return (call $opt_max_esc (local.get $b) (local.get $l)))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then
        (local.set $u1 (call $opt_max_esc (local.get $b) (local.get $l)))
        (local.set $u2 (call $opt_max_esc (local.get $c) (local.get $l)))
        (return (i32.add (call $opt_max_esc (local.get $a) (local.get $l))
                         (select (local.get $u1) (local.get $u2) (i32.ge_u (local.get $u1) (local.get $u2)))))))
    (if (i32.eq (local.get $op) (i32.const 8)) (then (return (call $opt_max_esc_list (local.get $b) (local.get $l)))))
    (if (i32.eq (local.get $op) (i32.const 9))
      (then (return (i32.add (call $opt_max_esc (local.get $a) (local.get $l)) (call $opt_max_esc_list (local.get $b) (local.get $l))))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14)))
      (then (return (call $opt_max_esc_list (local.get $b) (local.get $l)))))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (return (call $opt_max_esc_list (local.get $a) (local.get $l)))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16))
                (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (return (i32.add (call $opt_max_esc (local.get $a) (local.get $l)) (call $opt_max_esc (local.get $b) (local.get $l))))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (return (i32.add (call $opt_max_esc (local.get $a) (local.get $l))
                             (i32.add (call $opt_max_esc (local.get $b) (local.get $l)) (call $opt_max_esc (local.get $c) (local.get $l)))))))
    (i32.const 0)
  )

  ;; Scan ctors to mark OPT_CTOR_FPTR[tag*8 + k] = 1 for any non-scalar field
  (func $opt_scan_cfptr_list (param $head i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (call $opt_scan_cfptr (local.get $cur))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
  )

  (func $opt_scan_cfptr (param $id i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $cur i32)
    (local $k i32)
    (if (call $opt_vis_mark (local.get $id)) (then (return)))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (if (i32.eq (local.get $op) (i32.const 10))
      (then
        (if (i32.lt_u (local.get $a) (i32.const 64))
          (then
            (local.set $cur (local.get $b))
            (local.set $k (i32.const 0))
            (block $f_d
              (loop $f_l
                (br_if $f_d (i32.or (i32.eqz (local.get $cur)) (i32.ge_u (local.get $k) (i32.const 8))))
                (if (i32.eq (call $opt_op (local.get $cur)) (i32.const 2))
                  (then
                    (if (i32.lt_u (call $opt_a (local.get $cur)) (i32.const 4096))
                      (then
                        (if (i32.load8_u (i32.add (global.get $OPT_LOC_PTR) (call $opt_a (local.get $cur))))
                          (then
                            (i32.store (i32.add (global.get $OPT_CTOR_FPTR)
                                         (i32.shl (i32.add (i32.shl (local.get $a) (i32.const 3)) (local.get $k)) (i32.const 2)))
                                       (i32.const 1)))))))
                  (else
                    (if (i32.eqz (call $opt_expr_is_scalar (local.get $cur)))
                      (then
                        (i32.store (i32.add (global.get $OPT_CTOR_FPTR)
                                     (i32.shl (i32.add (i32.shl (local.get $a) (i32.const 3)) (local.get $k)) (i32.const 2)))
                                   (i32.const 1))))))
                (local.set $cur (call $opt_nx (local.get $cur)))
                (local.set $k (i32.add (local.get $k) (i32.const 1)))
                (br $f_l)
              )
            )))
        (call $opt_scan_cfptr_list (local.get $b))
        (return)))
    (if (i32.eq (local.get $op) (i32.const 3)) (then (call $opt_scan_cfptr (local.get $b)) (call $opt_scan_cfptr (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 4)) (then (call $opt_scan_cfptr (local.get $a)) (call $opt_scan_cfptr (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 5)) (then (call $opt_scan_cfptr (local.get $b)) (call $opt_scan_cfptr (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (call $opt_scan_cfptr (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 7)) (then (call $opt_scan_cfptr (local.get $a)) (call $opt_scan_cfptr (local.get $b)) (call $opt_scan_cfptr (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 8)) (then (call $opt_scan_cfptr_list (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $op) (i32.const 12))) (then (call $opt_scan_cfptr (local.get $a)) (return)))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (call $opt_scan_cfptr_list (local.get $a)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16)) (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (call $opt_scan_cfptr (local.get $a)) (call $opt_scan_cfptr (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (call $opt_scan_cfptr (local.get $a)) (call $opt_scan_cfptr (local.get $b)) (call $opt_scan_cfptr (local.get $c)) (return)))
  )

  ;; Mark locals/params in $opt_cur_fid that may hold heap pointers (OPT_LOC_PTR / OPT_PARAM_PTR)
  (func $opt_mark_ptr_uses_list (param $head i32) (param $callee i32)
    (local $cur i32)
    (local $k i32)
    (local.set $cur (local.get $head))
    (local.set $k (i32.const 0))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (if (i32.and (i32.ge_s (local.get $callee) (i32.const 0))
              (i32.and (i32.lt_u (local.get $callee) (i32.const 256))
                (i32.and (i32.lt_u (local.get $k) (i32.const 32))
                         (i32.load8_u (i32.add (global.get $OPT_PARAM_PTR)
                                        (i32.add (i32.shl (local.get $callee) (i32.const 5)) (local.get $k)))))))
          (then
            (if (i32.eq (call $opt_op (local.get $cur)) (i32.const 2))
              (then
                (if (i32.lt_u (call $opt_a (local.get $cur)) (i32.const 4096))
                  (then (i32.store8 (i32.add (global.get $OPT_LOC_PTR) (call $opt_a (local.get $cur))) (i32.const 1))))))))
        (call $opt_mark_ptr_uses (local.get $cur))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (local.set $k (i32.add (local.get $k) (i32.const 1)))
        (br $lp)
      )
    )
  )

  (func $opt_mark_ptr_uses (param $id i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $cur i32)
    (local $k i32)
    (if (call $opt_vis_mark (local.get $id)) (then (return)))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    ;; Destructuring IR_TAG/IR_FIELD -> target local is definitely a pointer!
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $op) (i32.const 12)))
      (then
        (if (i32.and (i32.ne (local.get $a) (i32.const 0)) (i32.eq (call $opt_op (local.get $a)) (i32.const 2)))
          (then
            (if (i32.lt_u (call $opt_a (local.get $a)) (i32.const 4096))
              (then (i32.store8 (i32.add (global.get $OPT_LOC_PTR) (call $opt_a (local.get $a))) (i32.const 1))))))
        (call $opt_mark_ptr_uses (local.get $a))
        (return)))
    ;; IR_LOCAL_SET(l, val, body)
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (call $opt_mark_ptr_uses (local.get $b))
        (call $opt_mark_ptr_uses (local.get $c))
        ;; If val is IR_LOCAL_GET(src) and l is ptr -> src is ptr!
        (if (i32.and (i32.lt_u (local.get $a) (i32.const 4096))
                     (i32.load8_u (i32.add (global.get $OPT_LOC_PTR) (local.get $a))))
          (then
            (if (i32.and (i32.eq (call $opt_op (local.get $b)) (i32.const 2))
                         (i32.lt_u (call $opt_a (local.get $b)) (i32.const 4096)))
              (then (i32.store8 (i32.add (global.get $OPT_LOC_PTR) (call $opt_a (local.get $b))) (i32.const 1))))))
        ;; If val is IR_CTOR/IR_CALL(retptr) -> l is ptr! (short-circuit before i32.load!)
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then
            (if (i32.eq (call $opt_op (local.get $b)) (i32.const 10))
              (then (i32.store8 (i32.add (global.get $OPT_LOC_PTR) (local.get $a)) (i32.const 1))))
            (if (i32.eq (call $opt_op (local.get $b)) (i32.const 8))
              (then
                (local.set $k (call $opt_a (local.get $b)))
                (if (i32.lt_u (local.get $k) (i32.const 2048))
                  (then
                    (if (i32.ne (i32.load (i32.add (global.get $OPT_FN_RETPTR) (i32.shl (local.get $k) (i32.const 2)))) (i32.const 0))
                      (then (i32.store8 (i32.add (global.get $OPT_LOC_PTR) (local.get $a)) (i32.const 1))))))))))
        (return)))
    (if (i32.eq (local.get $op) (i32.const 4)) (then (call $opt_mark_ptr_uses (local.get $a)) (call $opt_mark_ptr_uses (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 5)) (then (call $opt_mark_ptr_uses (local.get $b)) (call $opt_mark_ptr_uses (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (call $opt_mark_ptr_uses (local.get $b)) (return)))
    (if (i32.eq (local.get $op) (i32.const 7)) (then (call $opt_mark_ptr_uses (local.get $a)) (call $opt_mark_ptr_uses (local.get $b)) (call $opt_mark_ptr_uses (local.get $c)) (return)))
    (if (i32.eq (local.get $op) (i32.const 8)) (then (call $opt_mark_ptr_uses_list (local.get $b) (local.get $a)) (return)))
    (if (i32.eq (local.get $op) (i32.const 10))
      (then
        ;; If ctor field k has OPT_CTOR_FPTR[tag*8+k]==1 and field is LOCAL_GET(l) -> l is ptr
        (if (i32.lt_u (local.get $a) (i32.const 64))
          (then
            (local.set $cur (local.get $b))
            (local.set $k (i32.const 0))
            (block $cf_d
              (loop $cf_l
                (br_if $cf_d (i32.or (i32.eqz (local.get $cur)) (i32.ge_u (local.get $k) (i32.const 8))))
                (if (i32.and (i32.eq (call $opt_op (local.get $cur)) (i32.const 2))
                      (i32.and (i32.lt_u (call $opt_a (local.get $cur)) (i32.const 4096))
                               (i32.load (i32.add (global.get $OPT_CTOR_FPTR)
                                           (i32.shl (i32.add (i32.shl (local.get $a) (i32.const 3)) (local.get $k)) (i32.const 2))))))
                  (then (i32.store8 (i32.add (global.get $OPT_LOC_PTR) (call $opt_a (local.get $cur))) (i32.const 1))))
                (local.set $cur (call $opt_nx (local.get $cur)))
                (local.set $k (i32.add (local.get $k) (i32.const 1)))
                (br $cf_l)
              )
            )))
        (call $opt_mark_ptr_uses_list (local.get $b) (i32.const -1))
        (return)))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (call $opt_mark_ptr_uses_list (local.get $a) (i32.const -1)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16)) (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (call $opt_mark_ptr_uses (local.get $a)) (call $opt_mark_ptr_uses (local.get $b)) (return)))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (call $opt_mark_ptr_uses (local.get $a)) (call $opt_mark_ptr_uses (local.get $b)) (call $opt_mark_ptr_uses (local.get $c)) (return)))
  )

  ;; Peel leading IR_LOCAL_SET(_, IR_FIELD/copy, ...) / IR_SEQ(IR_FIELD, ...) and insert IR_FREE(x, ar, inner)
  ;; when neither x nor alias_x is used in inner (descending into IR_IF arms if needed)!
  (func $opt_wrap_free_after_fields (param $id i32) (param $x i32) (param $ax i32) (param $ar i32) (result i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $nc i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    ;; Peel IR_LOCAL_SET whose RHS is IR_FIELD or IR_LOCAL_GET (copy/field unpack on match spine)
    (if (i32.and (i32.eq (local.get $op) (i32.const 3))
                 (i32.or (i32.eq (call $opt_op (local.get $b)) (i32.const 11))
                         (i32.eq (call $opt_op (local.get $b)) (i32.const 2))))
      (then
        (local.set $nc (call $opt_wrap_free_after_fields (local.get $c) (local.get $x) (local.get $ax) (local.get $ar)))
        (if (i32.ne (local.get $nc) (local.get $c))
          (then (return (call $ir_new (i32.const 3) (local.get $a) (local.get $b) (local.get $nc) (i32.const 0)))))
        (return (local.get $id))))
    ;; Peel IR_SEQ(IR_FIELD, second)
    (if (i32.and (i32.eq (local.get $op) (i32.const 4))
                 (i32.eq (call $opt_op (local.get $a)) (i32.const 11)))
      (then
        (local.set $nc (call $opt_wrap_free_after_fields (local.get $b) (local.get $x) (local.get $ax) (local.get $ar)))
        (if (i32.ne (local.get $nc) (local.get $b))
          (then (return (call $ir_new (i32.const 4) (local.get $a) (local.get $nc) (i32.const 0) (i32.const 0)))))
        (return (local.get $id))))
    ;; Reached inner body after field extractions: don't free on IR_TRAP
    (if (i32.eq (local.get $op) (i32.const 22)) (then (return (local.get $id))))
    ;; If x and alias_x are dead in entire inner body, free right here!
    (if (i32.eqz (i32.or (call $opt_uses_local (local.get $id) (local.get $x))
                         (call $opt_uses_local (local.get $id) (local.get $ax))))
      (then
        (return (call $ir_new (i32.const 23)
                  (call $ir_new (i32.const 2) (local.get $x) (i32.const 0) (i32.const 0) (i32.const 0))
                  (local.get $ar) (local.get $id) (i32.const 0)))))
    ;; Otherwise, if inner is IR_IF(cond, then_e, else_e) and cond doesn't use x/ax, push free into arms!
    (if (i32.and (i32.eq (local.get $op) (i32.const 7))
                 (i32.eqz (i32.or (call $opt_uses_local (local.get $a) (local.get $x))
                                  (call $opt_uses_local (local.get $a) (local.get $ax)))))
      (then
        (local.set $b (call $opt_wrap_free_after_fields (local.get $b) (local.get $x) (local.get $ax) (local.get $ar)))
        (local.set $c (call $opt_wrap_free_after_fields (local.get $c) (local.get $x) (local.get $ax) (local.get $ar)))
        (return (call $ir_new (i32.const 7) (local.get $a) (local.get $b) (local.get $c) (call $opt_d (local.get $id))))))
    (local.get $id)
  )

  (func $opt_insert_free_list (param $head i32) (result i32)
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
        (local.set $f (call $opt_insert_free (local.get $cur)))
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

  ;; Walk decision trees (including inlined call args/RHS) to insert IR_FREE on linear constructor matches
  (func $opt_insert_free (param $id i32) (result i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $old_al i32)
    (local $nb i32)
    (local $nc i32)
    (local $cl i32)
    (local $cr i32)
    (local $x i32)
    (local $ax i32)
    (local $tag i32)
    (local $ar i32)
    (if (i32.eqz (local.get $id)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (local.set $nb (call $opt_insert_free (local.get $b)))
        (local.set $old_al (i32.const -1))
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then
            (local.set $old_al (i32.load (i32.add (global.get $OPT_ALIAS) (i32.shl (local.get $a) (i32.const 2)))))
            (if (i32.eq (call $opt_op (local.get $nb)) (i32.const 2))
              (then (i32.store (i32.add (global.get $OPT_ALIAS) (i32.shl (local.get $a) (i32.const 2))) (call $opt_a (local.get $nb))))
              (else (i32.store (i32.add (global.get $OPT_ALIAS) (i32.shl (local.get $a) (i32.const 2))) (i32.const -1))))))
        (local.set $nc (call $opt_insert_free (local.get $c)))
        (if (i32.lt_u (local.get $a) (i32.const 4096))
          (then (i32.store (i32.add (global.get $OPT_ALIAS) (i32.shl (local.get $a) (i32.const 2))) (local.get $old_al))))
        (if (i32.or (i32.ne (local.get $nb) (local.get $b)) (i32.ne (local.get $nc) (local.get $c)))
          (then (return (call $ir_new (i32.const 3) (local.get $a) (local.get $nb) (local.get $nc) (i32.const 0)))))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 4))
      (then
        (local.set $nb (call $opt_insert_free (local.get $b)))
        (if (i32.ne (local.get $nb) (local.get $b))
          (then (return (call $ir_new (i32.const 4) (local.get $a) (local.get $nb) (i32.const 0) (i32.const 0)))))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 8))
      (then
        (local.set $nb (call $opt_insert_free_list (local.get $b)))
        (i32.store offset=8 (call $ir_off (local.get $id)) (local.get $nb))
        (return (local.get $id))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then
        (local.set $nb (call $opt_insert_free (local.get $b)))
        (local.set $nc (call $opt_insert_free (local.get $c)))
        ;; Check if cond is IR_TAG(LOCAL_GET(x)) == CONST(tag) with 1 <= tag_arity <= 4
        (if (i32.and (i32.eq (call $opt_op (local.get $a)) (i32.const 5))
                     (i32.eq (call $opt_a (local.get $a)) (i32.const 10)))
          (then
            (local.set $cl (call $opt_b (local.get $a)))
            (local.set $cr (call $opt_c (local.get $a)))
            (if (i32.and (i32.eq (call $opt_op (local.get $cl)) (i32.const 12))
                  (i32.and (i32.eq (call $opt_op (call $opt_a (local.get $cl))) (i32.const 2))
                           (i32.eq (call $opt_op (local.get $cr)) (i32.const 1))))
              (then
                (local.set $x   (call $opt_a (call $opt_a (local.get $cl))))
                (local.set $tag (call $opt_a (local.get $cr)))
                (if (i32.lt_u (local.get $tag) (i32.const 256))
                  (then
                    (local.set $ar (i32.load (i32.add (global.get $OPT_TAG_ARITY) (i32.shl (local.get $tag) (i32.const 2)))))
                    (if (i32.and (i32.ge_u (local.get $ar) (i32.const 1)) (i32.le_u (local.get $ar) (i32.const 4)))
                      (then
                        (local.set $ax (i32.const -1))
                        (if (i32.lt_u (local.get $x) (i32.const 4096))
                          (then (local.set $ax (i32.load (i32.add (global.get $OPT_ALIAS) (i32.shl (local.get $x) (i32.const 2)))))))
                        ;; Free if x/ax is a parameter OR else_e is IR_TRAP (exhaustive match, no outer fallback!)
                        (if (i32.or (i32.lt_u (local.get $x) (global.get $opt_cur_arity))
                              (i32.or (i32.and (i32.ge_s (local.get $ax) (i32.const 0))
                                               (i32.lt_u (local.get $ax) (global.get $opt_cur_arity)))
                                      (i32.eq (call $opt_op (local.get $c)) (i32.const 22))))
                          (then
                            (local.set $nb (call $opt_wrap_free_after_fields (local.get $nb) (local.get $x) (local.get $ax) (local.get $ar)))))))))))))
        (if (i32.or (i32.ne (local.get $nb) (local.get $b)) (i32.ne (local.get $nc) (local.get $c)))
          (then (return (call $ir_new (i32.const 7) (local.get $a) (local.get $nb) (local.get $nc) (call $opt_d (local.get $id))))))
        (return (local.get $id))))
    (local.get $id)
  )

  (func $opt_has_call_clos_list (param $head i32) (result i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (if (call $opt_has_call_clos (local.get $cur)) (then (return (i32.const 1))))
        (local.set $cur (call $opt_nx (local.get $cur)))
        (br $lp)
      )
    )
    (i32.const 0)
  )

  (func $opt_has_call_clos (param $id i32) (result i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (if (call $opt_vis_mark (local.get $id)) (then (return (i32.const 0))))
    (local.set $op (call $opt_op (local.get $id)))
    (local.set $a  (call $opt_a  (local.get $id)))
    (local.set $b  (call $opt_b  (local.get $id)))
    (local.set $c  (call $opt_c  (local.get $id)))
    (if (i32.eq (local.get $op) (i32.const 9)) (then (return (i32.const 1))))
    (if (i32.eq (local.get $op) (i32.const 3)) (then (return (i32.or (call $opt_has_call_clos (local.get $b)) (call $opt_has_call_clos (local.get $c))))))
    (if (i32.eq (local.get $op) (i32.const 4)) (then (return (i32.or (call $opt_has_call_clos (local.get $a)) (call $opt_has_call_clos (local.get $b))))))
    (if (i32.eq (local.get $op) (i32.const 5)) (then (return (i32.or (call $opt_has_call_clos (local.get $b)) (call $opt_has_call_clos (local.get $c))))))
    (if (i32.eq (local.get $op) (i32.const 6)) (then (return (call $opt_has_call_clos (local.get $b)))))
    (if (i32.eq (local.get $op) (i32.const 7))
      (then (return (i32.or (call $opt_has_call_clos (local.get $a))
                            (i32.or (call $opt_has_call_clos (local.get $b)) (call $opt_has_call_clos (local.get $c)))))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 8))
                (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14))))
      (then (return (call $opt_has_call_clos_list (local.get $b)))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 11)) (i32.eq (local.get $op) (i32.const 12))) (then (return (call $opt_has_call_clos (local.get $a)))))
    (if (i32.eq (local.get $op) (i32.const 15)) (then (return (call $opt_has_call_clos_list (local.get $a)))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 16)) (i32.or (i32.eq (local.get $op) (i32.const 17)) (i32.eq (local.get $op) (i32.const 20))))
      (then (return (i32.or (call $opt_has_call_clos (local.get $a)) (call $opt_has_call_clos (local.get $b))))))
    (if (i32.or (i32.eq (local.get $op) (i32.const 18)) (i32.eq (local.get $op) (i32.const 19)))
      (then (return (i32.or (call $opt_has_call_clos (local.get $a))
                            (i32.or (call $opt_has_call_clos (local.get $b)) (call $opt_has_call_clos (local.get $c)))))))
    (i32.const 0)
  )

  (func $opt_linear_free
    (local $i i32)
    (local $fid i32)
    (local $foff i32)
    (local $arity i32)
    (local $nlocals i32)
    (local $body i32)
    (local $off i32)
    (local $tag i32)
    (local $round i32)
    (local $l i32)

    ;; Bail if too many fns, any IR_CALL_CLOS exists, or any fn uses arena-reset
    (if (i32.gt_u (global.get $ir_fn_cnt) (i32.const 256)) (then (return)))
    (memory.fill (global.get $OPT_VISITED) (i32.const 0)
      (select (global.get $ir_node_cnt) (i32.const 65536) (i32.le_u (global.get $ir_node_cnt) (i32.const 65536))))
    (local.set $fid (i32.const 0))
    (block $ar_d
      (loop $ar_l
        (br_if $ar_d (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (local.set $foff (call $ir_fn_off (local.get $fid)))
        (if (i32.ne (i32.and (i32.load offset=16 (local.get $foff)) (global.get $FN_FLAG_ARENA_RESET)) (i32.const 0))
          (then (return)))
        (if (call $opt_has_call_clos (i32.load offset=12 (local.get $foff)))
          (then (return)))
        (if (call $opt_has_arr_alloc (i32.load offset=12 (local.get $foff)))
          (then (return)))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $ar_l)
      )
    )

    ;; 1. Build OPT_TAG_ARITY from IR_CTORS_BASE
    (memory.fill (global.get $OPT_TAG_ARITY) (i32.const 0) (i32.const 1024))
    (local.set $i (i32.const 0))
    (block $ct_d
      (loop $ct_l
        (br_if $ct_d (i32.ge_u (local.get $i) (global.get $ir_ctor_cnt)))
        (local.set $off (i32.add (global.get $IR_CTORS_BASE) (i32.shl (local.get $i) (i32.const 4))))
        (local.set $tag (i32.load offset=4 (local.get $off)))
        (if (i32.lt_u (local.get $tag) (i32.const 256))
          (then (i32.store (i32.add (global.get $OPT_TAG_ARITY) (i32.shl (local.get $tag) (i32.const 2)))
                  (i32.load offset=8 (local.get $off)))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $ct_l)
      )
    )

    ;; 2+3. Fixed-point propagate OPT_PARAM_PTR & OPT_CTOR_FPTR together (3 rounds)
    (memory.fill (global.get $OPT_CTOR_FPTR) (i32.const 0) (i32.const 2048))
    (memory.fill (global.get $OPT_PARAM_PTR) (i32.const 0) (i32.const 8192))
    (local.set $round (i32.const 0))
    (block $pr_d
      (loop $pr_l
        (br_if $pr_d (i32.ge_u (local.get $round) (i32.const 3)))
        (local.set $fid (i32.const 0))
        (block $pf_d
          (loop $pf_l
            (br_if $pf_d (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
            (local.set $foff (call $ir_fn_off (local.get $fid)))
            (local.set $arity   (i32.load offset=4 (local.get $foff)))
            (local.set $nlocals (i32.load offset=8 (local.get $foff)))
            (local.set $body    (i32.load offset=12 (local.get $foff)))
            (if (i32.le_u (local.get $nlocals) (i32.const 4096))
              (then
                (memory.fill (global.get $OPT_LOC_PTR) (i32.const 0) (local.get $nlocals))
                (local.set $l (i32.const 0))
                (block $ip0_d
                  (loop $ip0_l
                    (br_if $ip0_d (i32.or (i32.ge_u (local.get $l) (local.get $arity)) (i32.ge_u (local.get $l) (i32.const 32))))
                    (i32.store8 (i32.add (global.get $OPT_LOC_PTR) (local.get $l))
                      (i32.load8_u (i32.add (global.get $OPT_PARAM_PTR) (i32.add (i32.shl (local.get $fid) (i32.const 5)) (local.get $l)))))
                    (local.set $l (i32.add (local.get $l) (i32.const 1)))
                    (br $ip0_l)
                  )
                )
                (memory.fill (global.get $OPT_VISITED) (i32.const 0)
                  (select (global.get $ir_node_cnt) (i32.const 65536) (i32.le_u (global.get $ir_node_cnt) (i32.const 65536))))
                (call $opt_mark_ptr_uses (local.get $body))
                (memory.fill (global.get $OPT_VISITED) (i32.const 0)
                  (select (global.get $ir_node_cnt) (i32.const 65536) (i32.le_u (global.get $ir_node_cnt) (i32.const 65536))))
                (call $opt_scan_cfptr (local.get $body))
                (local.set $l (i32.const 0))
                (block $cp_d
                  (loop $cp_l
                    (br_if $cp_d (i32.or (i32.ge_u (local.get $l) (local.get $arity)) (i32.ge_u (local.get $l) (i32.const 32))))
                    (if (i32.load8_u (i32.add (global.get $OPT_LOC_PTR) (local.get $l)))
                      (then (i32.store8 (i32.add (global.get $OPT_PARAM_PTR) (i32.add (i32.shl (local.get $fid) (i32.const 5)) (local.get $l))) (i32.const 1))))
                    (local.set $l (i32.add (local.get $l) (i32.const 1)))
                    (br $cp_l)
                  )
                )))
            (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
            (br $pf_l)
          )
        )
        (local.set $round (i32.add (local.get $round) (i32.const 1)))
        (br $pr_l)
      )
    )

    ;; 4. Verify NO pointer-typed local in ANY function has max_esc > 1!
    (local.set $fid (i32.const 0))
    (block $chk_d
      (loop $chk_l
        (br_if $chk_d (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (local.set $foff (call $ir_fn_off (local.get $fid)))
        (local.set $arity   (i32.load offset=4 (local.get $foff)))
        (local.set $nlocals (i32.load offset=8 (local.get $foff)))
        (local.set $body    (i32.load offset=12 (local.get $foff)))
        (if (i32.gt_u (local.get $nlocals) (i32.const 4096)) (then (return)))
        (memory.fill (global.get $OPT_LOC_PTR) (i32.const 0) (local.get $nlocals))
        (local.set $l (i32.const 0))
        (block $ip_d
          (loop $ip_l
            (br_if $ip_d (i32.or (i32.ge_u (local.get $l) (local.get $arity)) (i32.ge_u (local.get $l) (i32.const 32))))
            (i32.store8 (i32.add (global.get $OPT_LOC_PTR) (local.get $l))
              (i32.load8_u (i32.add (global.get $OPT_PARAM_PTR) (i32.add (i32.shl (local.get $fid) (i32.const 5)) (local.get $l)))))
            (local.set $l (i32.add (local.get $l) (i32.const 1)))
            (br $ip_l)
          )
        )
        (memory.fill (global.get $OPT_VISITED) (i32.const 0) (global.get $ir_node_cnt))
        (call $opt_mark_ptr_uses (local.get $body))
        (local.set $l (i32.const 0))
        (block $ll_d
          (loop $ll_l
            (br_if $ll_d (i32.ge_u (local.get $l) (local.get $nlocals)))
            (if (i32.load8_u (i32.add (global.get $OPT_LOC_PTR) (local.get $l)))
              (then
                (if (i32.gt_u (call $opt_max_esc (local.get $body) (local.get $l)) (i32.const 1))
                  (then (return))))) ;; Pointer duplicated -> abort!
            (local.set $l (i32.add (local.get $l) (i32.const 1)))
            (br $ll_l)
          )
        )
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $chk_l)
      )
    )

    ;; 5. Program is 100% pointer-linear! Insert IR_FREE on dead matched constructors!
    (local.set $fid (i32.const 0))
    (block $ins_d
      (loop $ins_l
        (br_if $ins_d (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (local.set $foff (call $ir_fn_off (local.get $fid)))
        (global.set $opt_cur_arity (i32.load offset=4 (local.get $foff)))
        (local.set $nlocals (i32.load offset=8 (local.get $foff)))
        (if (i32.le_u (local.get $nlocals) (i32.const 4096))
          (then
            (memory.fill (global.get $OPT_ALIAS) (i32.const 0xff) (i32.shl (local.get $nlocals) (i32.const 2)))
            (i32.store offset=12 (local.get $foff) (call $opt_insert_free (i32.load offset=12 (local.get $foff))))))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $ins_l)
      )
    )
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
    (local $orig_nlocs i32)

    (local.set $foff (call $ir_fn_off (local.get $fid)))
    (local.set $arity   (i32.load offset=4 (local.get $foff)))
    (local.set $nlocals (i32.load offset=8 (local.get $foff)))
    (local.set $body    (i32.load offset=12 (local.get $foff)))
    (global.set $opt_cur_fid (local.get $fid))
    (global.set $opt_cur_arity (local.get $arity))

    ;; Round 1: Constant fold + algebraic identities + branch fold + ANF flatten
    (local.set $body (call $opt_fold (local.get $body)))

    ;; Round 2: Use/def scan + copy/const prop + SRA + dead-let elimination + self-TCO detection
    (if (i32.le_u (local.get $nlocals) (i32.const 4096))
      (then
        (memory.fill (global.get $OPT_LOCAL_KIND) (i32.const 0) (i32.shl (local.get $nlocals) (i32.const 2)))
        (memory.fill (global.get $OPT_USE_CNT)    (i32.const 0) (i32.shl (local.get $nlocals) (i32.const 2)))
        (memory.fill (global.get $OPT_DEF_CNT)    (i32.const 0) (i32.shl (local.get $nlocals) (i32.const 2)))
        (memory.fill (global.get $OPT_ESC_CNT)    (i32.const 0) (i32.shl (local.get $nlocals) (i32.const 2)))
        (local.set $l (i32.const 0))
        (block $pd
          (loop $pl
            (br_if $pd (i32.ge_u (local.get $l) (local.get $arity)))
            (i32.store (i32.add (global.get $OPT_DEF_CNT) (i32.shl (local.get $l) (i32.const 2))) (i32.const 1))
            (local.set $l (i32.add (local.get $l) (i32.const 1)))
            (br $pl)
          )
        )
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

        (local.set $orig_nlocs (local.get $nlocals))
        (local.set $l (local.get $arity))
        (block $vd
          (loop $vl
            (br_if $vd (i32.ge_u (local.get $l) (local.get $orig_nlocs)))
            (local.set $kind (i32.load (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $l) (i32.const 2)))))
            (if (i32.eq (local.get $kind) (i32.const 2))
              (then
                (local.set $src (i32.load (i32.add (global.get $OPT_LOCAL_VAL) (i32.shl (local.get $l) (i32.const 2)))))
                (if (i32.or (i32.ge_u (local.get $src) (local.get $orig_nlocs))
                            (i32.or (i32.ne (i32.load (i32.add (global.get $OPT_DEF_CNT) (i32.shl (local.get $src) (i32.const 2)))) (i32.const 1))
                                    (i32.ne (i32.load (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $src) (i32.const 2)))) (i32.const 0))))
                  (then
                    (i32.store (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $l) (i32.const 2))) (i32.const 0))))))
            ;; Validate SRA candidate (kind==3): must not escape (OPT_ESC_CNT==0), used > 0, and locals fit
            (if (i32.eq (local.get $kind) (i32.const 3))
              (then
                (local.set $src (call $opt_c (i32.load (i32.add (global.get $OPT_LOCAL_VAL) (i32.shl (local.get $l) (i32.const 2))))))
                (if (i32.and (i32.eqz (i32.load (i32.add (global.get $OPT_ESC_CNT) (i32.shl (local.get $l) (i32.const 2)))))
                      (i32.and (i32.gt_u (i32.load (i32.add (global.get $OPT_USE_CNT) (i32.shl (local.get $l) (i32.const 2)))) (i32.const 0))
                               (i32.lt_u (i32.add (local.get $nlocals) (local.get $src)) (i32.const 512))))
                  (then
                    (i32.store (i32.add (global.get $OPT_SRA_BASE) (i32.shl (local.get $l) (i32.const 2))) (local.get $nlocals))
                    (local.set $nlocals (i32.add (local.get $nlocals) (local.get $src))))
                  (else
                    (i32.store (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $l) (i32.const 2))) (i32.const 0))))))
            (local.set $l (i32.add (local.get $l) (i32.const 1)))
            (br $vl)
          )
        )
        (if (i32.gt_u (local.get $nlocals) (local.get $orig_nlocs))
          (then
            (memory.fill (i32.add (global.get $OPT_LOCAL_KIND) (i32.shl (local.get $orig_nlocs) (i32.const 2)))
                         (i32.const 0)
                         (i32.shl (i32.sub (local.get $nlocals) (local.get $orig_nlocs)) (i32.const 2)))
            (i32.store offset=8 (local.get $foff) (local.get $nlocals))))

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

    ;; Pass 0: Unbox packed >16-arity functions (17..32 params -> native params)
    (call $opt_unpack_packed_fns)

    ;; Pass A: clear opt flags + path-sensitive pruning + initial fold/prop/DCE/self-TCO
    (local.set $fid (i32.const 0))
    (block $a_done
      (loop $a_lp
        (br_if $a_done (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
        (local.set $foff (call $ir_fn_off (local.get $fid)))
        (i32.store offset=16 (local.get $foff) (i32.and (i32.load offset=16 (local.get $foff)) (i32.const 3)))
        (i32.store offset=24 (local.get $foff) (i32.const 0))
        (i32.store offset=28 (local.get $foff) (i32.const 0))
        (local.set $nlocals (i32.load offset=8 (local.get $foff)))
        (if (i32.le_u (local.get $nlocals) (i32.const 4096))
          (then
            (memory.fill (global.get $OPT_ALIAS) (i32.const 0xff) (i32.shl (local.get $nlocals) (i32.const 2)))
            (global.set $opt_pf_sp (i32.const 0))
            (i32.store offset=12 (local.get $foff) (call $opt_prune (i32.load offset=12 (local.get $foff))))))
        (call $opt_fn_cleanup (local.get $fid))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $a_lp)
      )
    )

    ;; Pass B: 5 rounds of small non-recursive inlining + post-inline fold/const-prop/SRA/DCE
    (local.set $round (i32.const 0))
    (block $r_done
      (loop $r_lp
        (br_if $r_done (i32.ge_u (local.get $round) (i32.const 5)))
        ;; Mark small non-recursive functions as inlinable (opt_meta1 = 1)
        (local.set $fid (i32.const 0))
        (block $m_done
          (loop $m_lp
            (br_if $m_done (i32.ge_u (local.get $fid) (global.get $ir_fn_cnt)))
            (local.set $foff (call $ir_fn_off (local.get $fid)))
            (local.set $flags   (i32.load offset=16 (local.get $foff)))
            (local.set $arity   (i32.load offset=4 (local.get $foff)))
            (local.set $nlocals (i32.load offset=8 (local.get $foff)))
            (local.set $body    (i32.load offset=12 (local.get $foff)))
            (global.set $opt_cur_fid (local.get $fid))
            (if (i32.and (i32.eqz (i32.and (local.get $flags) (i32.const 7)))
                  (i32.and (i32.le_u (local.get $arity) (i32.const 10))
                    (i32.and (i32.le_u (local.get $nlocals) (i32.const 64))
                             (i32.le_u (call $opt_inline_cost (local.get $body)) (i32.const 96)))))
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
            (memory.fill (global.get $OPT_VISITED) (i32.const 0) (global.get $ir_node_cnt))
            (global.set $opt_cur_arity (local.get $arity))
            (global.set $opt_cur_nlocs (local.get $arity))
            (call $opt_remap_locals (local.get $body))
            (i32.store offset=8 (local.get $foff) (global.get $opt_cur_nlocs))))
        (local.set $flags (i32.load offset=16 (local.get $foff)))
        (if (i32.and (i32.ne (i32.and (local.get $flags) (global.get $FN_FLAG_SELF_TCO)) (i32.const 0))
                     (i32.eqz (i32.and (local.get $flags) (i32.const 1))))
          (then
            (call $opt_try_simd (local.get $fid) (local.get $arity) (local.get $body))
            (if (i32.eqz (i32.and (i32.load offset=16 (local.get $foff)) (global.get $FN_FLAG_SIMD_LOOP)))
              (then (call $opt_try_tco_unbox (local.get $fid))))))
        (local.set $fid (i32.add (local.get $fid) (i32.const 1)))
        (br $s_lp)
      )
    )
    (call $opt_mark_arena_reset)
    (call $opt_linear_free)
    (i32.const 1)
  )
