;; ============================================================================
;; lower.wat — AST -> Flat IR Lowering (builtins, ADTs, patterns, closures, TCO)
;; Part of selfhost/bend_wat (concatenated inside a single (module ...))
;; ============================================================================

  ;; IR sub-region base addresses (all inside $IR_BASE 0x00AD0000..0x00CD0000)
  (global $IR_FNS_BASE    i32 (i32.const 0x00AD0000)) ;; 2048 * 32B
  (global $IR_CTORS_BASE  i32 (i32.const 0x00AE0000)) ;; 2048 * 16B
  (global $IR_STRS_BASE   i32 (i32.const 0x00AE8000)) ;; 2048 * 16B
  (global $IR_NODES_BASE  i32 (i32.const 0x00AF0000)) ;; 65536 * 24B
  (global $LW_SCOPE_BASE  i32 (i32.const 0x00C70000)) ;; 8192 * 8B (sym, local_idx)
  (global $LW_CAPS_BASE   i32 (i32.const 0x00C80000)) ;; 4096 * 8B (sym, outer_local_idx)
  (global $LW_SAVED_BASE  i32 (i32.const 0x00C90000)) ;; nested lambda state stack
  (global $LW_CONT_BASE   i32 (i32.const 0x00C94000)) ;; nested pattern continuation stack (16B/frame)
  (global $lw_cont_sp     (mut i32) (i32.const 0))

  ;; Shared IR counters (consumed by emit.wat)
  (global $ir_fn_cnt        (mut i32) (i32.const 0))
  (global $ir_ctor_cnt      (mut i32) (i32.const 0))
  (global $ir_next_tag      (mut i32) (i32.const 20))
  (global $ir_str_cnt       (mut i32) (i32.const 0))
  (global $ir_str_data_cur  (mut i32) (i32.const 0x0100))
  (global $ir_table_cnt     (mut i32) (i32.const 0))
  (global $ir_main_fn       (mut i32) (i32.const -1))
  (global $ir_node_cnt      (mut i32) (i32.const 1))

  ;; Lowering per-function mutable state
  (global $lw_nlocals       (mut i32) (i32.const 0))
  (global $lw_scope_len     (mut i32) (i32.const 0))
  (global $lw_scope_base    (mut i32) (i32.const 0))
  (global $lw_parent_base   (mut i32) (i32.const -1))
  (global $lw_parent_end    (mut i32) (i32.const 0))
  (global $lw_caps_base     (mut i32) (i32.const 0))
  (global $lw_caps_len      (mut i32) (i32.const 0))
  (global $lw_saved_sp      (mut i32) (i32.const 0))

  ;; Static builtin name strings in lower.wat data region (0x0000A000..0x0000BFFF)
  (data (i32.const 0x0000A000) "main")          ;; 0xA000 len 4
  (data (i32.const 0x0000A008) "False")         ;; 0xA008 len 5
  (data (i32.const 0x0000A010) "True")          ;; 0xA010 len 4
  (data (i32.const 0x0000A018) "Unit")          ;; 0xA018 len 4
  (data (i32.const 0x0000A020) "Nil")           ;; 0xA020 len 3
  (data (i32.const 0x0000A028) "Con")           ;; 0xA028 len 3
  (data (i32.const 0x0000A030) "Cons")          ;; 0xA030 len 4
  (data (i32.const 0x0000A038) "Pair")          ;; 0xA038 len 4
  (data (i32.const 0x0000A040) "None")          ;; 0xA040 len 4
  (data (i32.const 0x0000A048) "Some")          ;; 0xA048 len 4
  (data (i32.const 0x0000A050) "Left")          ;; 0xA050 len 4
  (data (i32.const 0x0000A058) "Right")         ;; 0xA058 len 5
  (data (i32.const 0x0000A060) "SNil")          ;; 0xA060 len 4
  (data (i32.const 0x0000A068) "SCon")          ;; 0xA068 len 4

  ;; Prefixes & builtin names
  (data (i32.const 0x0000A080) "U32.")          ;; 0xA080 len 4
  (data (i32.const 0x0000A088) "F32.")          ;; 0xA088 len 4
  (data (i32.const 0x0000A090) "Nat.")          ;; 0xA090 len 4
  (data (i32.const 0x0000A098) "Array.")        ;; 0xA098 len 6
  (data (i32.const 0x0000A0A0) "IO.")           ;; 0xA0A0 len 3
  (data (i32.const 0x0000A0A8) "String.")       ;; 0xA0A8 len 7
  (data (i32.const 0x0000A0B0) "Bool.")         ;; 0xA0B0 len 5
  (data (i32.const 0x0000A0B8) "Char.")         ;; 0xA0B8 len 5

  ;; Suffixes (all 8-byte or 16-byte aligned for clarity)
  (data (i32.const 0x0000A100) "add")           ;; 0xA100 len 3
  (data (i32.const 0x0000A108) "sub")           ;; 0xA108 len 3
  (data (i32.const 0x0000A110) "mul")           ;; 0xA110 len 3
  (data (i32.const 0x0000A118) "div")           ;; 0xA118 len 3
  (data (i32.const 0x0000A120) "mod")           ;; 0xA120 len 3
  (data (i32.const 0x0000A128) "and")           ;; 0xA128 len 3
  (data (i32.const 0x0000A130) "or")            ;; 0xA130 len 2
  (data (i32.const 0x0000A138) "xor")           ;; 0xA138 len 3
  (data (i32.const 0x0000A140) "shl")           ;; 0xA140 len 3
  (data (i32.const 0x0000A148) "shr")           ;; 0xA148 len 3
  (data (i32.const 0x0000A150) "eq")            ;; 0xA150 len 2
  (data (i32.const 0x0000A158) "ne")            ;; 0xA158 len 2
  (data (i32.const 0x0000A160) "lt")            ;; 0xA160 len 2
  (data (i32.const 0x0000A168) "le")            ;; 0xA168 len 2
  (data (i32.const 0x0000A170) "gt")            ;; 0xA170 len 2
  (data (i32.const 0x0000A178) "ge")            ;; 0xA178 len 2
  (data (i32.const 0x0000A180) "is_eq")         ;; 0xA180 len 5
  (data (i32.const 0x0000A188) "is_ne")         ;; 0xA188 len 5
  (data (i32.const 0x0000A190) "is_lt")         ;; 0xA190 len 5
  (data (i32.const 0x0000A198) "is_le")         ;; 0xA198 len 5
  (data (i32.const 0x0000A1A0) "is_gt")         ;; 0xA1A0 len 5
  (data (i32.const 0x0000A1A8) "is_ge")         ;; 0xA1A8 len 5
  (data (i32.const 0x0000A1B0) "is_zero")       ;; 0xA1B0 len 7
  (data (i32.const 0x0000A1B8) "to_f32")        ;; 0xA1B8 len 6
  (data (i32.const 0x0000A1C0) "to_nat")        ;; 0xA1C0 len 6
  (data (i32.const 0x0000A1C8) "to_char")       ;; 0xA1C8 len 7
  (data (i32.const 0x0000A1D0) "show")          ;; 0xA1D0 len 4
  (data (i32.const 0x0000A1D8) "neg")           ;; 0xA1D8 len 3
  (data (i32.const 0x0000A1E0) "sqrt")          ;; 0xA1E0 len 4
  (data (i32.const 0x0000A1E8) "abs")           ;; 0xA1E8 len 3
  (data (i32.const 0x0000A1F0) "floor")         ;; 0xA1F0 len 5
  (data (i32.const 0x0000A1F8) "to_u32")        ;; 0xA1F8 len 6
  (data (i32.const 0x0000A200) "from_u32")      ;; 0xA200 len 8
  (data (i32.const 0x0000A210) "bits")          ;; 0xA210 len 4
  (data (i32.const 0x0000A218) "from_bits")     ;; 0xA218 len 9
  (data (i32.const 0x0000A228) "new")           ;; 0xA228 len 3
  (data (i32.const 0x0000A230) "alloc")         ;; 0xA230 len 5
  (data (i32.const 0x0000A238) "get")           ;; 0xA238 len 3
  (data (i32.const 0x0000A240) "set")           ;; 0xA240 len 3
  (data (i32.const 0x0000A248) "len")           ;; 0xA248 len 3
  (data (i32.const 0x0000A250) "slice")         ;; 0xA250 len 5
  (data (i32.const 0x0000A258) "push")          ;; 0xA258 len 4
  (data (i32.const 0x0000A260) "print")         ;; 0xA260 len 5
  (data (i32.const 0x0000A268) "bind")          ;; 0xA268 len 4
  (data (i32.const 0x0000A270) "pure")          ;; 0xA270 len 4
  (data (i32.const 0x0000A278) "done")          ;; 0xA278 len 4
  (data (i32.const 0x0000A280) "append")        ;; 0xA280 len 6
  (data (i32.const 0x0000A288) "not")           ;; 0xA288 len 3

  ;; AST field accessors
  (func $lw_ast_tag  (param $id i32) (result i32) (i32.load          (call $ast_off (local.get $id))))
  (func $lw_ast_a    (param $id i32) (result i32) (i32.load offset=4 (call $ast_off (local.get $id))))
  (func $lw_ast_b    (param $id i32) (result i32) (i32.load offset=8 (call $ast_off (local.get $id))))
  (func $lw_ast_c    (param $id i32) (result i32) (i32.load offset=12 (call $ast_off (local.get $id))))
  (func $lw_ast_d    (param $id i32) (result i32) (i32.load offset=16 (call $ast_off (local.get $id))))
  (func $lw_ast_next (param $id i32) (result i32) (i32.load offset=20 (call $ast_off (local.get $id))))

  ;; IR node allocator & accessors
  (func $ir_off (param $id i32) (result i32)
    (i32.add (global.get $IR_NODES_BASE) (i32.mul (local.get $id) (i32.const 24)))
  )

  (func $ir_new (param $op i32) (param $a i32) (param $b i32) (param $c i32) (param $d i32) (result i32)
    (local $id i32)
    (local $off i32)
    (local.set $id (global.get $ir_node_cnt))
    (global.set $ir_node_cnt (i32.add (local.get $id) (i32.const 1)))
    (local.set $off (call $ir_off (local.get $id)))
    (i32.store          (local.get $off) (local.get $op))
    (i32.store offset=4 (local.get $off) (local.get $a))
    (i32.store offset=8 (local.get $off) (local.get $b))
    (i32.store offset=12 (local.get $off) (local.get $c))
    (i32.store offset=16 (local.get $off) (local.get $d))
    (i32.store offset=20 (local.get $off) (i32.const 0))
    (local.get $id)
  )

  (func $ir_set_next (param $id i32) (param $nxt i32)
    (i32.store offset=20 (call $ir_off (local.get $id)) (local.get $nxt))
  )

  ;; String comparison helpers on interned symbols
  (func $lw_sym_eq (param $sid i32) (param $ptr i32) (param $len i32) (result i32)
    (if (i32.ne (call $sym_len (local.get $sid)) (local.get $len))
      (then (return (i32.const 0))))
    (call $bytes_eq (call $sym_ptr (local.get $sid)) (local.get $ptr) (local.get $len))
  )

  (func $lw_slice_eq (param $p1 i32) (param $l1 i32) (param $p2 i32) (param $l2 i32) (result i32)
    (if (i32.ne (local.get $l1) (local.get $l2))
      (then (return (i32.const 0))))
    (call $bytes_eq (local.get $p1) (local.get $p2) (local.get $l1))
  )

  (func $lw_sym_has_prefix (param $sid i32) (param $ptr i32) (param $len i32) (result i32)
    (if (i32.lt_u (call $sym_len (local.get $sid)) (local.get $len))
      (then (return (i32.const 0))))
    (call $bytes_eq (call $sym_ptr (local.get $sid)) (local.get $ptr) (local.get $len))
  )

  ;; Function table helpers (IR_FNS_BASE, 32 bytes per fn)
  (func $ir_fn_off (param $fid i32) (result i32)
    (i32.add (global.get $IR_FNS_BASE) (i32.shl (local.get $fid) (i32.const 5)))
  )

  (func $lw_add_fn (param $sym i32) (param $arity i32) (param $flags i32) (result i32)
    (local $fid i32)
    (local $off i32)
    (local.set $fid (global.get $ir_fn_cnt))
    (global.set $ir_fn_cnt (i32.add (local.get $fid) (i32.const 1)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store          (local.get $off) (local.get $sym))
    (i32.store offset=4 (local.get $off) (local.get $arity))
    (i32.store offset=8 (local.get $off) (local.get $arity))
    (i32.store offset=12 (local.get $off) (i32.const 0))
    (i32.store offset=16 (local.get $off) (local.get $flags))
    (i32.store offset=20 (local.get $off) (i32.const -1))
    (i32.store offset=24 (local.get $off) (i32.const 0))
    (i32.store offset=28 (local.get $off) (i32.const 0))
    (local.get $fid)
  )

  (func $lw_find_fn (param $sym i32) (result i32)
    (local $i i32)
    (local $off i32)
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (global.get $ir_fn_cnt)))
        (local.set $off (call $ir_fn_off (local.get $i)))
        ;; Only match non-closure named functions (flags & 1 == 0)
        (if (i32.and
              (i32.eqz (i32.and (i32.load offset=16 (local.get $off)) (i32.const 1)))
              (i32.eq (i32.load (local.get $off)) (local.get $sym)))
          (then (return (local.get $i))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (i32.const -1)
  )

  ;; Constructor table helpers (IR_CTORS_BASE, 16 bytes per ctor: sym, tag, arity, type_sym)
  (func $lw_find_ctor (param $sym i32) (result i32)
    (local $i i32)
    (local $off i32)
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (global.get $ir_ctor_cnt)))
        (local.set $off (i32.add (global.get $IR_CTORS_BASE) (i32.shl (local.get $i) (i32.const 4))))
        (if (i32.eq (i32.load (local.get $off)) (local.get $sym))
          (then (return (local.get $i))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (i32.const -1)
  )

  (func $lw_reg_ctor (param $sym i32) (param $tag i32) (param $arity i32) (param $tsym i32)
    (local $idx i32)
    (local $off i32)
    (if (i32.ge_s (call $lw_find_ctor (local.get $sym)) (i32.const 0))
      (then (return)))
    (local.set $idx (global.get $ir_ctor_cnt))
    (global.set $ir_ctor_cnt (i32.add (local.get $idx) (i32.const 1)))
    (local.set $off (i32.add (global.get $IR_CTORS_BASE) (i32.shl (local.get $idx) (i32.const 4))))
    (i32.store          (local.get $off) (local.get $sym))
    (i32.store offset=4 (local.get $off) (local.get $tag))
    (i32.store offset=8 (local.get $off) (local.get $arity))
    (i32.store offset=12 (local.get $off) (local.get $tsym))
  )

  ;; Lookup constructor tag by name_sym; auto-registers unknown ctors if needed
  (func $lw_ctor_tag (param $sym i32) (result i32)
    (local $idx i32)
    (local $tag i32)
    (local.set $idx (call $lw_find_ctor (local.get $sym)))
    (if (i32.ge_s (local.get $idx) (i32.const 0))
      (then
        (return (i32.load offset=4 (i32.add (global.get $IR_CTORS_BASE) (i32.shl (local.get $idx) (i32.const 4)))))))
    (local.set $tag (global.get $ir_next_tag))
    (global.set $ir_next_tag (i32.add (local.get $tag) (i32.const 1)))
    (call $lw_reg_ctor (local.get $sym) (local.get $tag) (i32.const 0) (i32.const 0))
    (local.get $tag)
  )

  ;; Intern static string literal into IR_STRS -> str_idx
  (func $lw_intern_str (param $sym i32) (result i32)
    (local $i i32)
    (local $off i32)
    (local $idx i32)
    (local $len i32)
    (local $addr i32)
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (global.get $ir_str_cnt)))
        (local.set $off (i32.add (global.get $IR_STRS_BASE) (i32.shl (local.get $i) (i32.const 4))))
        (if (i32.eq (i32.load (local.get $off)) (local.get $sym))
          (then (return (local.get $i))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (local.set $idx (global.get $ir_str_cnt))
    (global.set $ir_str_cnt (i32.add (local.get $idx) (i32.const 1)))
    (local.set $len (call $sym_len (local.get $sym)))
    ;; 4-byte align static string node address
    (local.set $addr (i32.and (i32.add (global.get $ir_str_data_cur) (i32.const 3)) (i32.const -4)))
    (global.set $ir_str_data_cur
      (i32.and (i32.add (i32.add (local.get $addr) (i32.add (i32.const 12) (local.get $len))) (i32.const 3)) (i32.const -4)))
    (local.set $off (i32.add (global.get $IR_STRS_BASE) (i32.shl (local.get $idx) (i32.const 4))))
    (i32.store          (local.get $off) (local.get $sym))
    (i32.store offset=4 (local.get $off) (local.get $addr))
    (i32.store offset=8 (local.get $off) (local.get $len))
    (i32.store offset=12 (local.get $off) (i32.const 0))
    (local.get $idx)
  )

  ;; Local variable & scope helpers
  (func $lw_alloc_local (result i32)
    (local $id i32)
    (local.set $id (global.get $lw_nlocals))
    (global.set $lw_nlocals (i32.add (local.get $id) (i32.const 1)))
    (local.get $id)
  )

  (func $lw_scope_push (param $sym i32) (param $lidx i32)
    (local $off i32)
    (local.set $off (i32.add (global.get $LW_SCOPE_BASE) (i32.shl (global.get $lw_scope_len) (i32.const 3))))
    (i32.store          (local.get $off) (local.get $sym))
    (i32.store offset=4 (local.get $off) (local.get $lidx))
    (global.set $lw_scope_len (i32.add (global.get $lw_scope_len) (i32.const 1)))
  )

  ;; Search scope[base..end) from top down -> local_idx or -1
  (func $lw_scope_find (param $sym i32) (param $base i32) (param $end i32) (result i32)
    (local $i i32)
    (local $off i32)
    (local.set $i (local.get $end))
    (block $done
      (loop $lp
        (br_if $done (i32.le_s (local.get $i) (local.get $base)))
        (local.set $i (i32.sub (local.get $i) (i32.const 1)))
        (local.set $off (i32.add (global.get $LW_SCOPE_BASE) (i32.shl (local.get $i) (i32.const 3))))
        (if (i32.eq (i32.load (local.get $off)) (local.get $sym))
          (then (return (i32.load offset=4 (local.get $off)))))
        (br $lp)
      )
    )
    (i32.const -1)
  )

  ;; Find or add capture (sym, outer_lidx) in current lambda capture slice -> cap_idx
  (func $lw_cap_add (param $sym i32) (param $outer_lidx i32) (result i32)
    (local $i i32)
    (local $base i32)
    (local $end i32)
    (local $off i32)
    (local.set $base (global.get $lw_caps_base))
    (local.set $end (global.get $lw_caps_len))
    (local.set $i (local.get $base))
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (local.get $end)))
        (local.set $off (i32.add (global.get $LW_CAPS_BASE) (i32.shl (local.get $i) (i32.const 3))))
        (if (i32.eq (i32.load (local.get $off)) (local.get $sym))
          (then (return (i32.sub (local.get $i) (local.get $base)))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (local.set $off (i32.add (global.get $LW_CAPS_BASE) (i32.shl (local.get $end) (i32.const 3))))
    (i32.store          (local.get $off) (local.get $sym))
    (i32.store offset=4 (local.get $off) (local.get $outer_lidx))
    (global.set $lw_caps_len (i32.add (local.get $end) (i32.const 1)))
    (i32.sub (local.get $end) (local.get $base))
  )

  ;; Count linked AST nodes via next
  (func $lw_list_len (param $head i32) (result i32)
    (local $n i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (local.set $n (i32.add (local.get $n) (i32.const 1)))
        (local.set $cur (call $lw_ast_next (local.get $cur)))
        (br $lp)
      )
    )
    (local.get $n)
  )

  ;; Get k-th AST node (0-based) from linked list
  (func $lw_list_nth (param $head i32) (param $k i32) (result i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.or (i32.eqz (local.get $cur)) (i32.le_s (local.get $k) (i32.const 0))))
        (local.set $cur (call $lw_ast_next (local.get $cur)))
        (local.set $k (i32.sub (local.get $k) (i32.const 1)))
        (br $lp)
      )
    )
    (local.get $cur)
  )

  ;; Lower a linked list of AST exprs into a linked list of IR exprs (preserving order)
  (func $lw_lower_expr_list (param $head i32) (result i32)
    (local $cur i32)
    (local $first i32)
    (local $last i32)
    (local $node i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (local.set $node (call $lw_expr (local.get $cur) (i32.const 0)))
        (if (i32.eqz (local.get $first))
          (then (local.set $first (local.get $node)))
          (else (call $ir_set_next (local.get $last) (local.get $node))))
        (local.set $last (local.get $node))
        (local.set $cur (call $lw_ast_next (local.get $cur)))
        (br $lp)
      )
    )
    (local.get $first)
  )

  ;; Wrap a top-level D_DEF as a closure value (creates a small wrapper in table)
  (func $lw_wrap_fn_as_clos (param $fid i32) (result i32)
    (local $arity i32)
    (local $wfid i32)
    (local $tidx i32)
    (local $i i32)
    (local $args_head i32)
    (local $args_tail i32)
    (local $arg i32)
    (local $body i32)
    (local $off i32)
    (local.set $arity (i32.load offset=4 (call $ir_fn_off (local.get $fid))))
    ;; Wrapper signature: (env, p0..p{arity-1}) -> return_call fid(p0..p{arity-1})
    (local.set $wfid (call $lw_add_fn (i32.const 0) (i32.add (local.get $arity) (i32.const 1)) (i32.const 5)))
    (local.set $tidx (global.get $ir_table_cnt))
    (global.set $ir_table_cnt (i32.add (local.get $tidx) (i32.const 1)))
    (local.set $i (i32.const 0))
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (local.get $arity)))
        (local.set $arg (call $ir_new (i32.const 2) (i32.add (local.get $i) (i32.const 1)) (i32.const 0) (i32.const 0) (i32.const 0)))
        (if (i32.eqz (local.get $args_head))
          (then (local.set $args_head (local.get $arg)))
          (else (call $ir_set_next (local.get $args_tail) (local.get $arg))))
        (local.set $args_tail (local.get $arg))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (local.set $body (call $ir_new (i32.const 8) (local.get $fid) (local.get $args_head) (local.get $arity) (i32.const 1)))
    (local.set $off (call $ir_fn_off (local.get $wfid)))
    (i32.store offset=8  (local.get $off) (i32.add (local.get $arity) (i32.const 1)))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (i32.store offset=20 (local.get $off) (local.get $tidx))
    (call $ir_new (i32.const 14) (local.get $tidx) (i32.const 0) (i32.const 0) (i32.const 0))
  )

  ;; Try lowering a builtin call `sym(args_head)`. Returns IR node id, or 0 if not a builtin.
  (func $lw_try_builtin (param $sym i32) (param $args_head i32) (param $is_tail i32) (result i32)
    (local $ptr i32)
    (local $len i32)
    (local $sp i32)
    (local $sl i32)
    (local $argc i32)
    (local $a0 i32)
    (local $a1 i32)
    (local $a2 i32)
    (local $bop i32)
    (local $tmp i32)
    (local $cont_ir i32)
    (local $val_ir i32)
    (local.set $ptr (call $sym_ptr (local.get $sym)))
    (local.set $len (call $sym_len (local.get $sym)))
    (local.set $argc (call $lw_list_len (local.get $args_head)))

    ;; --- U32.* and Nat.* ---
    (if (i32.or
          (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A080) (i32.const 4))
          (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A090) (i32.const 4)))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 4)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 4)))
        (local.set $bop (i32.const -1))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA100) (i32.const 3)) (then (local.set $bop (i32.const 0))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA108) (i32.const 3)) (then (local.set $bop (i32.const 1))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA110) (i32.const 3)) (then (local.set $bop (i32.const 2))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA118) (i32.const 3)) (then (local.set $bop (i32.const 3))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA120) (i32.const 3)) (then (local.set $bop (i32.const 4))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA128) (i32.const 3)) (then (local.set $bop (i32.const 5))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA130) (i32.const 2)) (then (local.set $bop (i32.const 6))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA138) (i32.const 3)) (then (local.set $bop (i32.const 7))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA140) (i32.const 3)) (then (local.set $bop (i32.const 8))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA148) (i32.const 3)) (then (local.set $bop (i32.const 9))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA150) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA180) (i32.const 5))) (then (local.set $bop (i32.const 10))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA158) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA188) (i32.const 5))) (then (local.set $bop (i32.const 11))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA160) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA190) (i32.const 5))) (then (local.set $bop (i32.const 12))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA168) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA198) (i32.const 5))) (then (local.set $bop (i32.const 13))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA170) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1A0) (i32.const 5))) (then (local.set $bop (i32.const 14))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA178) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1A8) (i32.const 5))) (then (local.set $bop (i32.const 15))))
        (if (i32.ge_s (local.get $bop) (i32.const 0))
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (local.get $bop) (local.get $a0) (local.get $a1) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1B0) (i32.const 7)) ;; is_zero
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 6) (i32.const 2) (local.get $a0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1B8) (i32.const 6)) ;; to_f32
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 6) (i32.const 7) (local.get $a0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4)) ;; show
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 6) (i32.const 9) (local.get $a0) (i32.const 0) (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1C0) (i32.const 6)) ;; to_nat
            (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1C8) (i32.const 7)) ;; to_char
            (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1F8) (i32.const 6)) ;; to_u32
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA200) (i32.const 8))))) ;; from_u32
          (then
            (return (call $lw_expr (local.get $args_head) (i32.const 0)))))
      )
    )

    ;; --- F32.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A088) (i32.const 4))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 4)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 4)))
        (local.set $bop (i32.const -1))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA100) (i32.const 3)) (then (local.set $bop (i32.const 20))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA108) (i32.const 3)) (then (local.set $bop (i32.const 21))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA110) (i32.const 3)) (then (local.set $bop (i32.const 22))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA118) (i32.const 3)) (then (local.set $bop (i32.const 23))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA150) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA180) (i32.const 5))) (then (local.set $bop (i32.const 24))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA158) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA188) (i32.const 5))) (then (local.set $bop (i32.const 25))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA160) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA190) (i32.const 5))) (then (local.set $bop (i32.const 26))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA168) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA198) (i32.const 5))) (then (local.set $bop (i32.const 27))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA170) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1A0) (i32.const 5))) (then (local.set $bop (i32.const 28))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA178) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1A8) (i32.const 5))) (then (local.set $bop (i32.const 29))))
        (if (i32.ge_s (local.get $bop) (i32.const 0))
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (local.get $bop) (local.get $a0) (local.get $a1) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D8) (i32.const 3)) ;; neg
          (then (return (call $ir_new (i32.const 6) (i32.const 3) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1E0) (i32.const 4)) ;; sqrt
          (then (return (call $ir_new (i32.const 6) (i32.const 4) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1E8) (i32.const 3)) ;; abs
          (then (return (call $ir_new (i32.const 6) (i32.const 5) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1F0) (i32.const 5)) ;; floor
          (then (return (call $ir_new (i32.const 6) (i32.const 6) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1F8) (i32.const 6)) ;; to_u32
          (then (return (call $ir_new (i32.const 6) (i32.const 8) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA200) (i32.const 8)) ;; from_u32
          (then (return (call $ir_new (i32.const 6) (i32.const 7) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA210) (i32.const 4)) ;; bits
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA218) (i32.const 9))) ;; from_bits
          (then (return (call $lw_expr (local.get $args_head) (i32.const 0)))))
      )
    )

    ;; --- Array.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A098) (i32.const 6))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 6)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 6)))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA228) (i32.const 3))  ;; new
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA230) (i32.const 5))) ;; alloc
          (then
            (if (i32.eq (local.get $argc) (i32.const 1))
              (then
                (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
                (local.set $a1 (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))))
              (else
                ;; Take last 2 args (handles both (n, init) and (T, n, init))
                (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
                (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))))
            (return (call $ir_new (i32.const 16) (local.get $a0) (local.get $a1) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA238) (i32.const 3)) ;; get
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 17) (local.get $a0) (local.get $a1) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA240) (i32.const 3)) ;; set
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 18) (local.get $a0) (local.get $a1) (local.get $a2) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA248) (i32.const 3)) ;; len
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 6) (i32.const 13) (local.get $a0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA250) (i32.const 5)) ;; slice
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 19) (local.get $a0) (local.get $a1) (local.get $a2) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA258) (i32.const 4)) ;; push
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 20) (local.get $a0) (local.get $a1) (i32.const 0) (i32.const 0)))))
      )
    )

    ;; --- IO.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A0A0) (i32.const 3))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 3)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 3)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA260) (i32.const 5)) ;; print
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 6) (i32.const 12) (local.get $a0) (i32.const 0) (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA270) (i32.const 4))  ;; pure
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA278) (i32.const 4))) ;; done
          (then
            (return (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA268) (i32.const 4)) ;; bind
          (then
            ;; Last 2 args are (action, cont)
            (local.set $val_ir (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $cont_ir (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir)
                (call $ir_new (i32.const 9) (local.get $cont_ir)
                  (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                  (i32.const 1) (local.get $is_tail))
                (i32.const 0)))))
      )
    )

    ;; --- String.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A0A8) (i32.const 7))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 7)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 7)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA280) (i32.const 6)) ;; append
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 40) (local.get $a0) (local.get $a1) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4)) ;; show
          (then (return (call $lw_expr (local.get $args_head) (local.get $is_tail)))))
      )
    )

    ;; --- Bool.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A0B0) (i32.const 5))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 5)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 5)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4)) ;; show
          (then (return (call $ir_new (i32.const 6) (i32.const 10) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA288) (i32.const 3)) ;; not
          (then (return (call $ir_new (i32.const 6) (i32.const 2) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA128) (i32.const 3)) ;; and
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 16) (local.get $a0) (local.get $a1) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA130) (i32.const 2)) ;; or
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 17) (local.get $a0) (local.get $a1) (i32.const 0)))))
      )
    )

    ;; --- Char.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A0B8) (i32.const 5))
      (then
        (return (call $lw_expr (local.get $args_head) (local.get $is_tail)))))

    (i32.const 0)
  )

  ;; Bind an irrefutable pattern (for let / do-bind) against val_ir, wrapping body_ir
  (func $lw_bind_pat (param $pat i32) (param $val_ir i32) (param $body_ir i32) (result i32)
    (local $ptag i32)
    (local $lidx i32)
    (local $tmp i32)
    (local $inner i32)
    (if (i32.eqz (local.get $pat))
      (then (return (call $ir_new (i32.const 4) (local.get $val_ir) (local.get $body_ir) (i32.const 0) (i32.const 0)))))
    (local.set $ptag (call $lw_ast_tag (local.get $pat)))
    ;; P_VAR (50) or D_PARAM (4)
    (if (i32.or (i32.eq (local.get $ptag) (i32.const 50)) (i32.eq (local.get $ptag) (i32.const 4)))
      (then
        (local.set $lidx (call $lw_alloc_local))
        (call $lw_scope_push (call $lw_ast_a (local.get $pat)) (local.get $lidx))
        (return (call $ir_new (i32.const 3) (local.get $lidx) (local.get $val_ir) (local.get $body_ir) (i32.const 0)))))
    ;; P_WILD (51)
    (if (i32.eq (local.get $ptag) (i32.const 51))
      (then (return (call $ir_new (i32.const 4) (local.get $val_ir) (local.get $body_ir) (i32.const 0) (i32.const 0)))))
    ;; P_PAIR (55)
    (if (i32.eq (local.get $ptag) (i32.const 55))
      (then
        (local.set $tmp (call $lw_alloc_local))
        (local.set $inner
          (call $lw_bind_pat (call $lw_ast_a (local.get $pat))
            (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $lw_bind_pat (call $lw_ast_b (local.get $pat))
              (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
              (local.get $body_ir))))
        (return (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir) (local.get $inner) (i32.const 0)))))
    ;; Default: discard
    (call $ir_new (i32.const 4) (local.get $val_ir) (local.get $body_ir) (i32.const 0) (i32.const 0))
  )

  ;; Lower a single pattern `pat` against value `val_ir`:
  ;; On match, binds variables into scope and runs `then_ir`; on mismatch, jumps to `else_ir`.
  ;; `next_pat`, `next_scrut_arr_idx`, `nscruts`, `scrut_base_local`, `case_body_ast`, `is_tail`
  ;; handle multi-scrutinee and nested patterns cleanly by continuation!
  (func $lw_match_pat
    (param $pat i32) (param $val_ir i32) (param $cont_kind i32)
    (param $arg1 i32) (param $arg2 i32) (param $arg3 i32)
    (param $else_ir i32) (param $is_tail i32) (result i32)
    (local $ptag i32)
    (local $saved_scope i32)
    (local $lidx i32)
    (local $tmp i32)
    (local $sym i32)
    (local $tag i32)
    (local $cond i32)
    (local $then_ir i32)
    (local $sub_val i32)
    (local $fields i32)
    (local $fidx i32)
    (local $cur_pat i32)
    (local $uncons_tmp i32)

    (local.set $saved_scope (global.get $lw_scope_len))
    (local.set $ptag (call $lw_ast_tag (local.get $pat)))

    ;; P_WILD (51)
    (if (i32.eq (local.get $ptag) (i32.const 51))
      (then
        (return (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))

    ;; P_VAR (50)
    (if (i32.eq (local.get $ptag) (i32.const 50))
      (then
        (local.set $lidx (call $lw_alloc_local))
        (call $lw_scope_push (call $lw_ast_a (local.get $pat)) (local.get $lidx))
        (local.set $then_ir (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))
        (global.set $lw_scope_len (local.get $saved_scope))
        (return (call $ir_new (i32.const 3) (local.get $lidx) (local.get $val_ir) (local.get $then_ir) (i32.const 0)))))

    ;; P_U32 (52) or P_CHAR (57)
    (if (i32.or (i32.eq (local.get $ptag) (i32.const 52)) (i32.eq (local.get $ptag) (i32.const 57)))
      (then
        (local.set $cond
          (call $ir_new (i32.const 5) (i32.const 10) (local.get $val_ir)
            (call $ir_new (i32.const 1) (call $lw_ast_a (local.get $pat)) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
        (local.set $then_ir (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))
        (global.set $lw_scope_len (local.get $saved_scope))
        (return (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)))))

    ;; P_NAT (53): a=val, b=succ_pat (0 = literal n, nonzero = val + p)
    (if (i32.eq (local.get $ptag) (i32.const 53))
      (then
        (if (i32.eqz (call $lw_ast_b (local.get $pat)))
          (then
            (local.set $cond
              (call $ir_new (i32.const 5) (i32.const 10) (local.get $val_ir)
                (call $ir_new (i32.const 1) (call $lw_ast_a (local.get $pat)) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (local.set $then_ir (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail))))
          (else
            ;; val >= k, sub_val = val - k
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cond
              (call $ir_new (i32.const 5) (i32.const 15) ;; ge_u
                (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 1) (call $lw_ast_a (local.get $pat)) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (local.set $sub_val
              (call $ir_new (i32.const 5) (i32.const 1) ;; sub
                (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 1) (call $lw_ast_a (local.get $pat)) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (local.set $then_ir
              (call $lw_match_pat (call $lw_ast_b (local.get $pat)) (local.get $sub_val)
                (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))
            (global.set $lw_scope_len (local.get $saved_scope))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir)
                (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)) (i32.const 0)))))
        (global.set $lw_scope_len (local.get $saved_scope))
        (return (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)))))

    ;; P_CTOR (54): a=name_sym, b=fields_head
    (if (i32.eq (local.get $ptag) (i32.const 54))
      (then
        (local.set $sym (call $lw_ast_a (local.get $pat)))
        ;; Special unboxed False / True / Unit
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA008) (i32.const 5)) ;; False
          (then
            (local.set $cond (call $ir_new (i32.const 5) (i32.const 10) (local.get $val_ir) (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (local.set $then_ir (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))
            (global.set $lw_scope_len (local.get $saved_scope))
            (return (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)))))
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA010) (i32.const 4)) ;; True
          (then
            (local.set $cond (call $ir_new (i32.const 5) (i32.const 11) (local.get $val_ir) (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (local.set $then_ir (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))
            (global.set $lw_scope_len (local.get $saved_scope))
            (return (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)))))
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA018) (i32.const 4)) ;; Unit
          (then
            (return (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))

        (local.set $tag (call $lw_ctor_tag (local.get $sym)))
        (local.set $tmp (call $lw_alloc_local))
        ;; If matching SNil (10) or SCon (11), normalize TAG_STR_SLICE first
        (if (i32.or (i32.eq (local.get $tag) (i32.const 10)) (i32.eq (local.get $tag) (i32.const 11)))
          (then (local.set $val_ir (call $ir_new (i32.const 21) (local.get $val_ir) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (local.set $cond
          (call $ir_new (i32.const 5) (i32.const 10)
            (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 1) (local.get $tag) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
        ;; Match field patterns sequentially against IR_FIELD(tmp, i)
        (local.set $fields (call $lw_ast_b (local.get $pat)))
        (local.set $then_ir
          (call $lw_match_fields (local.get $fields) (local.get $tmp) (i32.const 0)
            (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))
        (global.set $lw_scope_len (local.get $saved_scope))
        (return
          (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir)
            (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)) (i32.const 0)))))

    ;; P_PAIR (55): a=fst, b=snd
    (if (i32.eq (local.get $ptag) (i32.const 55))
      (then
        (local.set $tmp (call $lw_alloc_local))
        (local.set $then_ir
          (call $lw_match_pat (call $lw_ast_a (local.get $pat))
            (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (i32.const 2) ;; cont_kind=2: match second pair element
            (call $lw_ast_b (local.get $pat)) (local.get $tmp)
            ;; Pack outer cont via helper? Simpler: bind fst, then match snd!
            ;; Actually for P_PAIR we can only nest 1 level in cont_kind=2 if we pass outer cont,
            ;; so let's handle P_PAIR directly when cont_kind==0 (common) or bind fields:
            (local.get $arg1) (local.get $else_ir) (local.get $is_tail)))
        (global.set $lw_scope_len (local.get $saved_scope))
        (return (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir) (local.get $then_ir) (i32.const 0)))))

    ;; Fallback: treat as wildcard
    (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail))
  )

  ;; Match linked list of constructor field patterns starting at field index `fidx`
  (func $lw_match_fields
    (param $fpat i32) (param $obj_local i32) (param $fidx i32)
    (param $cont_kind i32) (param $arg1 i32) (param $arg2 i32) (param $arg3 i32)
    (param $else_ir i32) (param $is_tail i32) (result i32)
    (local $ptag i32)
    (local $lidx i32)
    (local $field_ir i32)
    (local $rest_ir i32)
    (local $saved_scope i32)
    (if (i32.eqz (local.get $fpat))
      (then
        (return (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))
    (local.set $saved_scope (global.get $lw_scope_len))
    (local.set $ptag (call $lw_ast_tag (local.get $fpat)))
    (local.set $field_ir
      (call $ir_new (i32.const 11)
        (call $ir_new (i32.const 2) (local.get $obj_local) (i32.const 0) (i32.const 0) (i32.const 0))
        (local.get $fidx) (i32.const 0) (i32.const 0)))
    ;; Fast path for P_WILD
    (if (i32.eq (local.get $ptag) (i32.const 51))
      (then
        (return
          (call $lw_match_fields (call $lw_ast_next (local.get $fpat)) (local.get $obj_local) (i32.add (local.get $fidx) (i32.const 1))
            (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))
    ;; Fast path for P_VAR
    (if (i32.eq (local.get $ptag) (i32.const 50))
      (then
        (local.set $lidx (call $lw_alloc_local))
        (call $lw_scope_push (call $lw_ast_a (local.get $fpat)) (local.get $lidx))
        (local.set $rest_ir
          (call $lw_match_fields (call $lw_ast_next (local.get $fpat)) (local.get $obj_local) (i32.add (local.get $fidx) (i32.const 1))
            (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))
        (global.set $lw_scope_len (local.get $saved_scope))
        (return (call $ir_new (i32.const 3) (local.get $lidx) (local.get $field_ir) (local.get $rest_ir) (i32.const 0)))))
    ;; Nested pattern (literal/ctor/nat) inside field:
    ;; If there are no remaining fields, delegate directly to $lw_match_pat with outer cont
    (if (i32.eqz (call $lw_ast_next (local.get $fpat)))
      (then
        (return
          (call $lw_match_pat (local.get $fpat) (local.get $field_ir)
            (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))
    ;; Otherwise push outer continuation onto $LW_CONT_BASE and match this field with cont_kind=3
    (local.set $rest_ir (i32.add (global.get $LW_CONT_BASE) (i32.shl (global.get $lw_cont_sp) (i32.const 4))))
    (i32.store          (local.get $rest_ir) (local.get $cont_kind))
    (i32.store offset=4 (local.get $rest_ir) (local.get $arg1))
    (i32.store offset=8 (local.get $rest_ir) (local.get $arg2))
    (i32.store offset=12 (local.get $rest_ir) (local.get $arg3))
    (global.set $lw_cont_sp (i32.add (global.get $lw_cont_sp) (i32.const 1)))
    (local.set $rest_ir
      (call $lw_match_pat (local.get $fpat) (local.get $field_ir)
        (i32.const 3) (call $lw_ast_next (local.get $fpat)) (local.get $obj_local) (i32.add (local.get $fidx) (i32.const 1))
        (local.get $else_ir) (local.get $is_tail)))
    (global.set $lw_cont_sp (i32.sub (global.get $lw_cont_sp) (i32.const 1)))
    (local.get $rest_ir)
  )

  ;; Continuation dispatcher for pattern matching:
  ;; cont_kind == 0: arg1 = case_body_ast (lower body!)
  ;; cont_kind == 1: arg1 = next_pat_ast, arg2 = next_scrut_local, arg3 = case_body_ast
  ;; cont_kind == 2: arg1 = snd_pat_ast, arg2 = pair_local, arg3 = case_body_ast
  ;; cont_kind == 3: arg1 = next_fpat, arg2 = obj_local, arg3 = next_fidx (pops outer cont from $LW_CONT_BASE)
  (func $lw_match_cont
    (param $cont_kind i32) (param $arg1 i32) (param $arg2 i32) (param $arg3 i32)
    (param $else_ir i32) (param $is_tail i32) (result i32)
    (local $nxt_pat i32)
    (local $foff i32)
    (if (i32.eqz (local.get $cont_kind))
      (then (return (call $lw_expr (local.get $arg1) (local.get $is_tail)))))
    (if (i32.eq (local.get $cont_kind) (i32.const 1))
      (then
        (if (i32.eqz (local.get $arg1))
          (then (return (call $lw_expr (local.get $arg3) (local.get $is_tail)))))
        (local.set $nxt_pat (call $lw_ast_next (local.get $arg1)))
        (return
          (call $lw_match_pat (local.get $arg1)
            (call $ir_new (i32.const 2) (local.get $arg2) (i32.const 0) (i32.const 0) (i32.const 0))
            (select (i32.const 0) (i32.const 1) (i32.eqz (local.get $nxt_pat)))
            (select (local.get $arg3) (local.get $nxt_pat) (i32.eqz (local.get $nxt_pat)))
            (i32.add (local.get $arg2) (i32.const 1))
            (local.get $arg3)
            (local.get $else_ir) (local.get $is_tail)))))
    (if (i32.eq (local.get $cont_kind) (i32.const 3))
      (then
        (local.set $foff (i32.add (global.get $LW_CONT_BASE) (i32.shl (i32.sub (global.get $lw_cont_sp) (i32.const 1)) (i32.const 4))))
        (return
          (call $lw_match_fields (local.get $arg1) (local.get $arg2) (local.get $arg3)
            (i32.load          (local.get $foff))
            (i32.load offset=4 (local.get $foff))
            (i32.load offset=8 (local.get $foff))
            (i32.load offset=12 (local.get $foff))
            (local.get $else_ir) (local.get $is_tail)))))
    ;; cont_kind == 2: match snd of pair
    (call $lw_match_pat (local.get $arg1)
      (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $arg2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
      (i32.const 0) (local.get $arg3) (i32.const 0) (i32.const 0) (local.get $else_ir) (local.get $is_tail))
  )

  ;; Lower E_MATCH cases recursively (builds if-else chain ending in IR_TRAP)
  (func $lw_match_cases (param $case_ast i32) (param $scrut_base i32) (param $is_tail i32) (result i32)
    (local $else_ir i32)
    (local $pats i32)
    (local $body i32)
    (if (i32.eqz (local.get $case_ast))
      (then (return (call $ir_new (i32.const 22) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (local.set $else_ir (call $lw_match_cases (call $lw_ast_next (local.get $case_ast)) (local.get $scrut_base) (local.get $is_tail)))
    (local.set $pats (call $lw_ast_a (local.get $case_ast)))
    (local.set $body (call $lw_ast_b (local.get $case_ast)))
    (call $lw_match_cont (i32.const 1) (local.get $pats) (local.get $scrut_base) (local.get $body) (local.get $else_ir) (local.get $is_tail))
  )

  ;; Lower E_DO statement list
  (func $lw_do_stmts (param $stmt i32) (param $is_tail i32) (result i32)
    (local $kind i32)
    (local $pat i32)
    (local $val i32)
    (local $nxt i32)
    (local $val_ir i32)
    (local $rest_ir i32)
    (local $saved_scope i32)
    (if (i32.eqz (local.get $stmt))
      (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (local.set $kind (call $lw_ast_a (local.get $stmt)))
    (local.set $pat  (call $lw_ast_b (local.get $stmt)))
    (local.set $val  (call $lw_ast_c (local.get $stmt)))
    (local.set $nxt  (call $lw_ast_next (local.get $stmt)))
    ;; kind 3 = return, or last stmt with kind 0 = expr
    (if (i32.or (i32.eq (local.get $kind) (i32.const 3))
                (i32.and (i32.eqz (local.get $kind)) (i32.eqz (local.get $nxt))))
      (then (return (call $lw_expr (local.get $val) (local.get $is_tail)))))
    ;; kind 0 = expr followed by more stmts
    (if (i32.eqz (local.get $kind))
      (then
        (local.set $val_ir (call $lw_expr (local.get $val) (i32.const 0)))
        (local.set $rest_ir (call $lw_do_stmts (local.get $nxt) (local.get $is_tail)))
        (return (call $ir_new (i32.const 4) (local.get $val_ir) (local.get $rest_ir) (i32.const 0) (i32.const 0)))))
    ;; kind 1 = let, kind 2 = bind (pat <- val)
    (local.set $val_ir (call $lw_expr (local.get $val) (i32.const 0)))
    (call $lw_do_bind_stmt (local.get $pat) (local.get $val_ir) (local.get $nxt) (local.get $is_tail))
  )

  ;; Helper: push pat binding into scope BEFORE lowering remaining do-stmts
  (func $lw_do_bind_stmt (param $pat i32) (param $val_ir i32) (param $nxt i32) (param $is_tail i32) (result i32)
    (local $saved_scope i32)
    (local $ptag i32)
    (local $lidx i32)
    (local $rest_ir i32)
    (local.set $saved_scope (global.get $lw_scope_len))
    (if (i32.ne (local.get $pat) (i32.const 0))
      (then
        (local.set $ptag (call $lw_ast_tag (local.get $pat)))
        (if (i32.or (i32.eq (local.get $ptag) (i32.const 50)) (i32.eq (local.get $ptag) (i32.const 4)))
          (then
            (local.set $lidx (call $lw_alloc_local))
            (call $lw_scope_push (call $lw_ast_a (local.get $pat)) (local.get $lidx))
            (local.set $rest_ir (call $lw_do_stmts (local.get $nxt) (local.get $is_tail)))
            (global.set $lw_scope_len (local.get $saved_scope))
            (return (call $ir_new (i32.const 3) (local.get $lidx) (local.get $val_ir) (local.get $rest_ir) (i32.const 0)))))))
    (local.set $rest_ir (call $lw_do_stmts (local.get $nxt) (local.get $is_tail)))
    (global.set $lw_scope_len (local.get $saved_scope))
    (call $ir_new (i32.const 4) (local.get $val_ir) (local.get $rest_ir) (i32.const 0) (i32.const 0))
  )

  ;; Lower E_LAM with single-pass closure capture lifting
  (func $lw_lambda (param $params_head i32) (param $body_ast i32) (result i32)
    (local $sp i32)
    (local $save_off i32)
    (local $fid i32)
    (local $tidx i32)
    (local $p i32)
    (local $arity i32)
    (local $lidx i32)
    (local $body_ir i32)
    (local $ncaps i32)
    (local $cbase i32)
    (local $off i32)
    (local $i i32)
    (local $caps_head i32)
    (local $caps_tail i32)
    (local $cap_ir i32)

    ;; Save enclosing function's lowering state (6 words = 24 bytes)
    (local.set $sp (global.get $lw_saved_sp))
    (local.set $save_off (i32.add (global.get $LW_SAVED_BASE) (i32.mul (local.get $sp) (i32.const 24))))
    (i32.store          (local.get $save_off) (global.get $lw_nlocals))
    (i32.store offset=4 (local.get $save_off) (global.get $lw_scope_base))
    (i32.store offset=8 (local.get $save_off) (global.get $lw_scope_len))
    (i32.store offset=12 (local.get $save_off) (global.get $lw_parent_base))
    (i32.store offset=16 (local.get $save_off) (global.get $lw_parent_end))
    (i32.store offset=20 (local.get $save_off) (global.get $lw_caps_base))
    (global.set $lw_saved_sp (i32.add (local.get $sp) (i32.const 1)))

    ;; Enter lambda scope: parent = enclosing scope, local 0 = $env
    (global.set $lw_parent_base (global.get $lw_scope_base))
    (global.set $lw_parent_end  (global.get $lw_scope_len))
    (global.set $lw_scope_base  (global.get $lw_scope_len))
    (global.set $lw_caps_base   (global.get $lw_caps_len))
    (global.set $lw_nlocals     (i32.const 1)) ;; local 0 = $env

    (local.set $p (local.get $params_head))
    (local.set $arity (i32.const 1))
    (block $p_done
      (loop $p_lp
        (br_if $p_done (i32.eqz (local.get $p)))
        (local.set $lidx (call $lw_alloc_local))
        (call $lw_scope_push (call $lw_ast_a (local.get $p)) (local.get $lidx))
        (local.set $arity (i32.add (local.get $arity) (i32.const 1)))
        (local.set $p (call $lw_ast_next (local.get $p)))
        (br $p_lp)
      )
    )

    ;; Lower lambda body in tail position
    (local.set $body_ir (call $lw_expr (local.get $body_ast) (i32.const 1)))

    ;; Register lifted closure function & table entry
    (local.set $cbase (global.get $lw_caps_base))
    (local.set $ncaps (i32.sub (global.get $lw_caps_len) (local.get $cbase)))
    (local.set $fid (call $lw_add_fn (i32.const 0) (local.get $arity) (i32.const 5)))
    (local.set $tidx (global.get $ir_table_cnt))
    (global.set $ir_table_cnt (i32.add (local.get $tidx) (i32.const 1)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8  (local.get $off) (global.get $lw_nlocals))
    (i32.store offset=12 (local.get $off) (local.get $body_ir))
    (i32.store offset=20 (local.get $off) (local.get $tidx))
    (i32.store offset=24 (local.get $off) (local.get $ncaps))

    ;; Restore enclosing state (keep caps_len reset to cbase after reading captures)
    (global.set $lw_saved_sp (local.get $sp))
    (global.set $lw_nlocals     (i32.load          (local.get $save_off)))
    (global.set $lw_scope_base  (i32.load offset=4 (local.get $save_off)))
    (global.set $lw_scope_len   (i32.load offset=8 (local.get $save_off)))
    (global.set $lw_parent_base (i32.load offset=12 (local.get $save_off)))
    (global.set $lw_parent_end  (i32.load offset=16 (local.get $save_off)))
    (global.set $lw_caps_base   (i32.load offset=20 (local.get $save_off)))

    ;; Build capture value IR list (IR_LOCAL_GET of outer locals)
    (local.set $i (i32.const 0))
    (block $c_done
      (loop $c_lp
        (br_if $c_done (i32.ge_u (local.get $i) (local.get $ncaps)))
        (local.set $off (i32.add (global.get $LW_CAPS_BASE) (i32.shl (i32.add (local.get $cbase) (local.get $i)) (i32.const 3))))
        (local.set $cap_ir (call $ir_new (i32.const 2) (i32.load offset=4 (local.get $off)) (i32.const 0) (i32.const 0) (i32.const 0)))
        (if (i32.eqz (local.get $caps_head))
          (then (local.set $caps_head (local.get $cap_ir)))
          (else (call $ir_set_next (local.get $caps_tail) (local.get $cap_ir))))
        (local.set $caps_tail (local.get $cap_ir))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $c_lp)
      )
    )
    (global.set $lw_caps_len (local.get $cbase))
    (call $ir_new (i32.const 14) (local.get $tidx) (local.get $caps_head) (local.get $ncaps) (i32.const 0))
  )

  ;; Main expression lowering: AST node_id -> IR node_id
  (func $lw_expr (param $id i32) (param $is_tail i32) (result i32)
    (local $tag i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $lidx i32)
    (local $fid i32)
    (local $bop i32)
    (local $uop i32)
    (local $res i32)
    (local $args_ir i32)
    (local $argc i32)
    (local $saved_scope i32)
    (local $scrut_base i32)
    (local $cur i32)
    (local $nscruts i32)
    (local $i i32)
    (local $body_ir i32)
    (local $tmp i32)
    (local $tail_ir i32)

    (if (i32.eqz (local.get $id))
      (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))

    (local.set $tag (call $lw_ast_tag (local.get $id)))
    (local.set $a   (call $lw_ast_a   (local.get $id)))
    (local.set $b   (call $lw_ast_b   (local.get $id)))
    (local.set $c   (call $lw_ast_c   (local.get $id)))

    ;; E_VAR (10)
    (if (i32.eq (local.get $tag) (i32.const 10))
      (then
        ;; 1. Current function scope
        (local.set $lidx (call $lw_scope_find (local.get $a) (global.get $lw_scope_base) (global.get $lw_scope_len)))
        (if (i32.ge_s (local.get $lidx) (i32.const 0))
          (then (return (call $ir_new (i32.const 2) (local.get $lidx) (i32.const 0) (i32.const 0) (i32.const 0)))))
        ;; 2. Enclosing scope (closure capture!)
        (if (i32.ge_s (global.get $lw_parent_base) (i32.const 0))
          (then
            (local.set $lidx (call $lw_scope_find (local.get $a) (global.get $lw_parent_base) (global.get $lw_parent_end)))
            (if (i32.ge_s (local.get $lidx) (i32.const 0))
              (then
                (local.set $i (call $lw_cap_add (local.get $a) (local.get $lidx)))
                (return
                  (call $ir_new (i32.const 11)
                    (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                    (local.get $i) (i32.const 0) (i32.const 0)))))))
        ;; 3. Top-level function used as first-class value -> wrap as closure
        (local.set $fid (call $lw_find_fn (local.get $a)))
        (if (i32.ge_s (local.get $fid) (i32.const 0))
          (then
            ;; Zero-arg top-level def? Or fn value? Wrap as closure.
            (return (call $lw_wrap_fn_as_clos (local.get $fid)))))
        ;; 4. Special constants False/True/Unit
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA010) (i32.const 4)) ;; True
          (then (return (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))

    ;; E_U32 (11), E_NAT (12), E_F32 (13), E_CHAR (14) -> IR_CONST
    (if (i32.and (i32.ge_u (local.get $tag) (i32.const 11)) (i32.le_u (local.get $tag) (i32.const 14)))
      (then (return (call $ir_new (i32.const 1) (local.get $a) (i32.const 0) (i32.const 0) (i32.const 0)))))

    ;; E_STR (15) -> IR_STR
    (if (i32.eq (local.get $tag) (i32.const 15))
      (then (return (call $ir_new (i32.const 13) (call $lw_intern_str (local.get $a)) (i32.const 0) (i32.const 0) (i32.const 0)))))

    ;; E_APP (16): a=fn_expr, b=args_head
    (if (i32.eq (local.get $tag) (i32.const 16))
      (then
        ;; Check if fn_expr is E_VAR
        (if (i32.eq (call $lw_ast_tag (local.get $a)) (i32.const 10))
          (then
            (local.set $i (call $lw_ast_a (local.get $a))) ;; fn_sym
            ;; 1. Builtin?
            (local.set $res (call $lw_try_builtin (local.get $i) (local.get $b) (local.get $is_tail)))
            (if (i32.ne (local.get $res) (i32.const 0))
              (then (return (local.get $res))))
            ;; 2. Local variable (closure) shadows top-level fn?
            (local.set $lidx (call $lw_scope_find (local.get $i) (global.get $lw_scope_base) (global.get $lw_scope_len)))
            (if (i32.lt_s (local.get $lidx) (i32.const 0))
              (then
                ;; Also check parent scope
                (if (i32.ge_s (global.get $lw_parent_base) (i32.const 0))
                  (then (local.set $lidx (call $lw_scope_find (local.get $i) (global.get $lw_parent_base) (global.get $lw_parent_end)))))))
            ;; 3. Direct call to known top-level D_DEF
            (if (i32.lt_s (local.get $lidx) (i32.const 0))
              (then
                (local.set $fid (call $lw_find_fn (local.get $i)))
                (if (i32.ge_s (local.get $fid) (i32.const 0))
                  (then
                    (local.set $args_ir (call $lw_lower_expr_list (local.get $b)))
                    (local.set $argc (call $lw_list_len (local.get $b)))
                    (return (call $ir_new (i32.const 8) (local.get $fid) (local.get $args_ir) (local.get $argc) (local.get $is_tail)))))))))
        ;; Indirect closure call
        (local.set $res (call $lw_expr (local.get $a) (i32.const 0)))
        (local.set $args_ir (call $lw_lower_expr_list (local.get $b)))
        (local.set $argc (call $lw_list_len (local.get $b)))
        (return (call $ir_new (i32.const 9) (local.get $res) (local.get $args_ir) (local.get $argc) (local.get $is_tail)))))

    ;; E_LAM (17)
    (if (i32.eq (local.get $tag) (i32.const 17))
      (then (return (call $lw_lambda (local.get $a) (local.get $b)))))

    ;; E_LET (18): a=pat, b=val_expr, c=body_expr
    (if (i32.eq (local.get $tag) (i32.const 18))
      (then
        (local.set $saved_scope (global.get $lw_scope_len))
        (local.set $res (call $lw_expr (local.get $b) (i32.const 0)))
        ;; Push pattern binding into scope BEFORE lowering body_expr
        (if (i32.ne (local.get $a) (i32.const 0))
          (then
            (if (i32.or (i32.eq (call $lw_ast_tag (local.get $a)) (i32.const 50))
                        (i32.eq (call $lw_ast_tag (local.get $a)) (i32.const 4)))
              (then
                (local.set $lidx (call $lw_alloc_local))
                (call $lw_scope_push (call $lw_ast_a (local.get $a)) (local.get $lidx))
                (local.set $body_ir (call $lw_expr (local.get $c) (local.get $is_tail)))
                (global.set $lw_scope_len (local.get $saved_scope))
                (return (call $ir_new (i32.const 3) (local.get $lidx) (local.get $res) (local.get $body_ir) (i32.const 0)))))))
        ;; Complex pattern (e.g. P_PAIR) or wildcard
        (if (i32.and (i32.ne (local.get $a) (i32.const 0)) (i32.eq (call $lw_ast_tag (local.get $a)) (i32.const 55)))
          (then
            (local.set $tmp (call $lw_alloc_local))
            (local.set $body_ir
              (call $lw_match_pat (local.get $a)
                (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (i32.const 0) (local.get $c) (i32.const 0) (i32.const 0)
                (call $ir_new (i32.const 22) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                (local.get $is_tail)))
            (global.set $lw_scope_len (local.get $saved_scope))
            (return (call $ir_new (i32.const 3) (local.get $tmp) (local.get $res) (local.get $body_ir) (i32.const 0)))))
        (local.set $body_ir (call $lw_expr (local.get $c) (local.get $is_tail)))
        (global.set $lw_scope_len (local.get $saved_scope))
        (return (call $ir_new (i32.const 4) (local.get $res) (local.get $body_ir) (i32.const 0) (i32.const 0)))))

    ;; E_MATCH (19): a=scruts_head, b=cases_head
    (if (i32.eq (local.get $tag) (i32.const 19))
      (then
        ;; Allocate contiguous locals for scrutinees
        (local.set $nscruts (call $lw_list_len (local.get $a)))
        (local.set $scrut_base (global.get $lw_nlocals))
        (global.set $lw_nlocals (i32.add (local.get $scrut_base) (local.get $nscruts)))
        (local.set $body_ir (call $lw_match_cases (local.get $b) (local.get $scrut_base) (local.get $is_tail)))
        ;; Wrap scrutinee evaluations right-to-left (or left-to-right via reverse pass)
        (local.set $i (local.get $nscruts))
        (block $s_done
          (loop $s_lp
            (br_if $s_done (i32.le_s (local.get $i) (i32.const 0)))
            (local.set $i (i32.sub (local.get $i) (i32.const 1)))
            (local.set $cur (call $lw_list_nth (local.get $a) (local.get $i)))
            (local.set $body_ir
              (call $ir_new (i32.const 3)
                (i32.add (local.get $scrut_base) (local.get $i))
                (call $lw_expr (local.get $cur) (i32.const 0))
                (local.get $body_ir) (i32.const 0)))
            (br $s_lp)
          )
        )
        (return (local.get $body_ir))))

    ;; E_CTOR (21): a=name_sym, b=fields_head
    (if (i32.eq (local.get $tag) (i32.const 21))
      (then
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA008) (i32.const 5)) ;; False -> 0
          (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA010) (i32.const 4)) ;; True -> 1
          (then (return (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA018) (i32.const 4)) ;; Unit -> 0
          (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (local.set $args_ir (call $lw_lower_expr_list (local.get $b)))
        (local.set $argc (call $lw_list_len (local.get $b)))
        (return (call $ir_new (i32.const 10) (call $lw_ctor_tag (local.get $a)) (local.get $args_ir) (local.get $argc) (i32.const 0)))))

    ;; E_IF (22): a=cond, b=then_e, c=else_e
    (if (i32.eq (local.get $tag) (i32.const 22))
      (then
        (return
          (call $ir_new (i32.const 7)
            (call $lw_expr (local.get $a) (i32.const 0))
            (call $lw_expr (local.get $b) (local.get $is_tail))
            (call $lw_expr (local.get $c) (local.get $is_tail))
            (i32.const 0)))))

    ;; E_BIN (23): a=op_tok, b=lhs, c=rhs
    (if (i32.eq (local.get $tag) (i32.const 23))
      (then
        (local.set $bop (i32.const 0))
        (if (i32.eq (local.get $a) (i32.const 53)) (then (local.set $bop (i32.const 0))))  ;; +
        (if (i32.eq (local.get $a) (i32.const 54)) (then (local.set $bop (i32.const 1))))  ;; -
        (if (i32.eq (local.get $a) (i32.const 55)) (then (local.set $bop (i32.const 2))))  ;; *
        (if (i32.eq (local.get $a) (i32.const 56)) (then (local.set $bop (i32.const 3))))  ;; /
        (if (i32.eq (local.get $a) (i32.const 57)) (then (local.set $bop (i32.const 4))))  ;; %
        (if (i32.eq (local.get $a) (i32.const 58)) (then (local.set $bop (i32.const 5))))  ;; &
        (if (i32.eq (local.get $a) (i32.const 59)) (then (local.set $bop (i32.const 6))))  ;; |
        (if (i32.eq (local.get $a) (i32.const 60)) (then (local.set $bop (i32.const 7))))  ;; ^
        (if (i32.eq (local.get $a) (i32.const 69)) (then (local.set $bop (i32.const 8))))  ;; <<
        (if (i32.eq (local.get $a) (i32.const 70)) (then (local.set $bop (i32.const 9))))  ;; >>
        (if (i32.eq (local.get $a) (i32.const 63)) (then (local.set $bop (i32.const 10)))) ;; ==
        (if (i32.eq (local.get $a) (i32.const 64)) (then (local.set $bop (i32.const 11)))) ;; !=
        (if (i32.eq (local.get $a) (i32.const 65)) (then (local.set $bop (i32.const 12)))) ;; <
        (if (i32.eq (local.get $a) (i32.const 66)) (then (local.set $bop (i32.const 13)))) ;; <=
        (if (i32.eq (local.get $a) (i32.const 67)) (then (local.set $bop (i32.const 14)))) ;; >
        (if (i32.eq (local.get $a) (i32.const 68)) (then (local.set $bop (i32.const 15)))) ;; >=
        (if (i32.eq (local.get $a) (i32.const 72)) (then (local.set $bop (i32.const 16)))) ;; &&
        (if (i32.eq (local.get $a) (i32.const 73)) (then (local.set $bop (i32.const 17)))) ;; ||
        (if (i32.eq (local.get $a) (i32.const 71)) (then (local.set $bop (i32.const 40)))) ;; ++
        (return
          (call $ir_new (i32.const 5) (local.get $bop)
            (call $lw_expr (local.get $b) (i32.const 0))
            (call $lw_expr (local.get $c) (i32.const 0)) (i32.const 0)))))

    ;; E_UN (24): a=op_tok, b=operand
    (if (i32.eq (local.get $tag) (i32.const 24))
      (then
        (local.set $uop (i32.const 0)) ;; -
        (if (i32.eq (local.get $a) (i32.const 61)) (then (local.set $uop (i32.const 1)))) ;; ~
        (if (i32.eq (local.get $a) (i32.const 62)) (then (local.set $uop (i32.const 2)))) ;; !
        (return (call $ir_new (i32.const 6) (local.get $uop) (call $lw_expr (local.get $b) (i32.const 0)) (i32.const 0) (i32.const 0)))))

    ;; E_ANN (25), E_UNSAFE (37): transparent wrapper
    (if (i32.or (i32.eq (local.get $tag) (i32.const 25)) (i32.eq (local.get $tag) (i32.const 37)))
      (then (return (call $lw_expr (local.get $a) (local.get $is_tail)))))

    ;; E_REWRITE (35): a=eq_expr, b=body -> lower body
    (if (i32.eq (local.get $tag) (i32.const 35))
      (then (return (call $lw_expr (local.get $b) (local.get $is_tail)))))

    ;; E_LIST (28): build Con(e0, Con(e1, ... Nil))
    (if (i32.eq (local.get $tag) (i32.const 28))
      (then
        (local.set $argc (call $lw_list_len (local.get $a)))
        (local.set $tail_ir (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0))) ;; Nil
        (local.set $i (local.get $argc))
        (block $l_done
          (loop $l_lp
            (br_if $l_done (i32.le_s (local.get $i) (i32.const 0)))
            (local.set $i (i32.sub (local.get $i) (i32.const 1)))
            (local.set $res (call $lw_expr (call $lw_list_nth (local.get $a) (local.get $i)) (i32.const 0)))
            (call $ir_set_next (local.get $res) (local.get $tail_ir))
            (local.set $tail_ir (call $ir_new (i32.const 10) (i32.const 3) (local.get $res) (i32.const 2) (i32.const 0))) ;; Con
            (br $l_lp)
          )
        )
        (return (local.get $tail_ir))))

    ;; E_PAIR (29): Pair{fst, snd} (tag 4)
    (if (i32.eq (local.get $tag) (i32.const 29))
      (then
        (local.set $res (call $lw_expr (local.get $a) (i32.const 0)))
        (call $ir_set_next (local.get $res) (call $lw_expr (local.get $b) (i32.const 0)))
        (return (call $ir_new (i32.const 10) (i32.const 4) (local.get $res) (i32.const 2) (i32.const 0)))))

    ;; E_ARR_NEW (30): a=elems_head
    (if (i32.eq (local.get $tag) (i32.const 30))
      (then
        (local.set $args_ir (call $lw_lower_expr_list (local.get $a)))
        (local.set $argc (call $lw_list_len (local.get $a)))
        (return (call $ir_new (i32.const 15) (local.get $args_ir) (local.get $argc) (i32.const 0) (i32.const 0)))))

    ;; E_ARR_GET (31): a=arr, b=idx
    (if (i32.eq (local.get $tag) (i32.const 31))
      (then
        (return
          (call $ir_new (i32.const 17)
            (call $lw_expr (local.get $a) (i32.const 0))
            (call $lw_expr (local.get $b) (i32.const 0)) (i32.const 0) (i32.const 0)))))

    ;; E_ARR_SET (32): a=arr, b=idx, c=val
    (if (i32.eq (local.get $tag) (i32.const 32))
      (then
        (return
          (call $ir_new (i32.const 18)
            (call $lw_expr (local.get $a) (i32.const 0))
            (call $lw_expr (local.get $b) (i32.const 0))
            (call $lw_expr (local.get $c) (i32.const 0)) (i32.const 0)))))

    ;; E_DO (33): a=stmts_head
    (if (i32.eq (local.get $tag) (i32.const 33))
      (then (return (call $lw_do_stmts (local.get $a) (local.get $is_tail)))))

    ;; Fallback: constant 0
    (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
  )

  ;; Pre-register standard constructors (Nil, Con, Cons, Pair, None, Some, Left, Right, SNil, SCon)
  (func $lw_init_builtin_ctors
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA020) (i32.const 3)) (i32.const 2) (i32.const 0) (i32.const 0)) ;; Nil
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA028) (i32.const 3)) (i32.const 3) (i32.const 2) (i32.const 0)) ;; Con
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA030) (i32.const 4)) (i32.const 3) (i32.const 2) (i32.const 0)) ;; Cons
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA038) (i32.const 4)) (i32.const 4) (i32.const 2) (i32.const 0)) ;; Pair
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA040) (i32.const 4)) (i32.const 5) (i32.const 0) (i32.const 0)) ;; None
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA048) (i32.const 4)) (i32.const 6) (i32.const 1) (i32.const 0)) ;; Some
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA050) (i32.const 4)) (i32.const 7) (i32.const 1) (i32.const 0)) ;; Left
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA058) (i32.const 5)) (i32.const 8) (i32.const 1) (i32.const 0)) ;; Right
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA060) (i32.const 4)) (i32.const 10) (i32.const 0) (i32.const 0)) ;; SNil
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA068) (i32.const 4)) (i32.const 11) (i32.const 2) (i32.const 0)) ;; SCon
  )

  ;; Top-level entry: lower AST decls linked list -> flat IR tables in $IR_BASE
  (func $lower (param $decls i32) (result i32)
    (local $d i32)
    (local $dtag i32)
    (local $c i32)
    (local $fid i32)
    (local $p i32)
    (local $arity i32)
    (local $lidx i32)
    (local $body_ir i32)
    (local $off i32)
    (local $tag i32)

    ;; Reset IR state
    (global.set $ir_fn_cnt (i32.const 0))
    (global.set $ir_ctor_cnt (i32.const 0))
    (global.set $ir_next_tag (i32.const 20))
    (global.set $ir_str_cnt (i32.const 0))
    (global.set $ir_str_data_cur (i32.const 0x0100))
    (global.set $ir_table_cnt (i32.const 0))
    (global.set $ir_main_fn (i32.const -1))
    (global.set $ir_node_cnt (i32.const 1))
    (global.set $lw_saved_sp (i32.const 0))
    (global.set $lw_cont_sp (i32.const 0))
    (global.set $lw_caps_len (i32.const 0))
    (call $lw_init_builtin_ctors)

    ;; Pass 1: register all D_TYPE/D_CTOR tags and D_DEF function headers
    (local.set $d (local.get $decls))
    (block $p1_done
      (loop $p1_lp
        (br_if $p1_done (i32.eqz (local.get $d)))
        (local.set $dtag (call $lw_ast_tag (local.get $d)))
        ;; D_TYPE (2): register all D_CTOR children in c=ctors_head
        (if (i32.eq (local.get $dtag) (i32.const 2))
          (then
            (local.set $c (call $lw_ast_c (local.get $d)))
            (block $c_done
              (loop $c_lp
                (br_if $c_done (i32.eqz (local.get $c)))
                (local.set $tag (global.get $ir_next_tag))
                (if (i32.lt_s (call $lw_find_ctor (call $lw_ast_a (local.get $c))) (i32.const 0))
                  (then
                    (global.set $ir_next_tag (i32.add (local.get $tag) (i32.const 1)))
                    (call $lw_reg_ctor
                      (call $lw_ast_a (local.get $c))
                      (local.get $tag)
                      (call $lw_list_len (call $lw_ast_c (local.get $c)))
                      (call $lw_ast_a (local.get $d)))))
                (local.set $c (call $lw_ast_next (local.get $c)))
                (br $c_lp)
              )
            )
          )
        )
        ;; Standalone D_CTOR (3)
        (if (i32.eq (local.get $dtag) (i32.const 3))
          (then
            (if (i32.lt_s (call $lw_find_ctor (call $lw_ast_a (local.get $d))) (i32.const 0))
              (then
                (local.set $tag (global.get $ir_next_tag))
                (global.set $ir_next_tag (i32.add (local.get $tag) (i32.const 1)))
                (call $lw_reg_ctor (call $lw_ast_a (local.get $d)) (local.get $tag)
                  (call $lw_list_len (call $lw_ast_c (local.get $d))) (call $lw_ast_d (local.get $d)))))))
        ;; D_DEF (1)
        (if (i32.eq (local.get $dtag) (i32.const 1))
          (then
            (local.set $arity (call $lw_list_len (call $lw_ast_b (local.get $d))))
            (local.set $fid (call $lw_add_fn (call $lw_ast_a (local.get $d)) (local.get $arity) (i32.const 0)))
            (if (call $lw_sym_eq (call $lw_ast_a (local.get $d)) (i32.const 0xA000) (i32.const 4)) ;; "main"
              (then
                (global.set $ir_main_fn (local.get $fid))
                (i32.store offset=16 (call $ir_fn_off (local.get $fid)) (i32.const 2))))))
        (local.set $d (call $lw_ast_next (local.get $d)))
        (br $p1_lp)
      )
    )

    ;; Pass 2: lower each D_DEF body
    (local.set $d (local.get $decls))
    (local.set $fid (i32.const 0))
    (block $p2_done
      (loop $p2_lp
        (br_if $p2_done (i32.eqz (local.get $d)))
        (if (i32.eq (call $lw_ast_tag (local.get $d)) (i32.const 1))
          (then
            (global.set $lw_nlocals (i32.const 0))
            (global.set $lw_scope_base (i32.const 0))
            (global.set $lw_scope_len (i32.const 0))
            (global.set $lw_parent_base (i32.const -1))
            (global.set $lw_parent_end (i32.const 0))
            (global.set $lw_caps_base (i32.const 0))
            (global.set $lw_caps_len (i32.const 0))
            (local.set $p (call $lw_ast_b (local.get $d)))
            (block $pm_done
              (loop $pm_lp
                (br_if $pm_done (i32.eqz (local.get $p)))
                (local.set $lidx (call $lw_alloc_local))
                (call $lw_scope_push (call $lw_ast_a (local.get $p)) (local.get $lidx))
                (local.set $p (call $lw_ast_next (local.get $p)))
                (br $pm_lp)
              )
            )
            (local.set $body_ir (call $lw_expr (call $lw_ast_d (local.get $d)) (i32.const 1)))
            (local.set $off (call $ir_fn_off (local.get $fid)))
            (i32.store offset=8  (local.get $off) (global.get $lw_nlocals))
            (i32.store offset=12 (local.get $off) (local.get $body_ir))
            (local.set $fid (i32.add (local.get $fid) (i32.const 1)))))
        (local.set $d (call $lw_ast_next (local.get $d)))
        (br $p2_lp)
      )
    )

    (i32.const 1)
  )
