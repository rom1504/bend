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
  (global $lw_in_f32        (mut i32) (i32.const 0))
  (global $lw_do_monad      (mut i32) (i32.const 0)) ;; 0=IO, 1=Result, 2=Maybe
  ;; On-demand runtime helper function IDs (-1 = not yet emitted)
  (global $lw_rt_list_len   (mut i32) (i32.const -1))
  (global $lw_rt_str_len    (mut i32) (i32.const -1))
  (global $lw_rt_str_eq     (mut i32) (i32.const -1))
  (global $lw_rt_str_join   (mut i32) (i32.const -1))
  (global $lw_rt_list_cat   (mut i32) (i32.const -1))
  (global $lw_rt_list_map   (mut i32) (i32.const -1))
  (global $lw_rt_list_foldl (mut i32) (i32.const -1))
  (global $lw_rt_list_filt  (mut i32) (i32.const -1))
  (global $lw_rt_list_get   (mut i32) (i32.const -1))
  (global $lw_rt_list_set   (mut i32) (i32.const -1))
  (global $lw_rt_list_rev   (mut i32) (i32.const -1))
  (global $lw_rt_list_foldr (mut i32) (i32.const -1))
  (global $lw_rt_list_any   (mut i32) (i32.const -1))
  (global $lw_rt_list_all   (mut i32) (i32.const -1))
  (global $lw_rt_list_find  (mut i32) (i32.const -1))
  (global $lw_rt_list_zip   (mut i32) (i32.const -1))
  (global $lw_rt_f32_show   (mut i32) (i32.const -1))
  (global $lw_rt_f32_frac   (mut i32) (i32.const -1))
  (global $lw_decls         (mut i32) (i32.const 0))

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
  (data (i32.const 0x0000A290) "from_nat")      ;; 0xA290 len 8
  (data (i32.const 0x0000A2A0) "shln")          ;; 0xA2A0 len 4
  (data (i32.const 0x0000A2A8) "shrn")          ;; 0xA2A8 len 4
  (data (i32.const 0x0000A2B0) "double")        ;; 0xA2B0 len 6
  (data (i32.const 0x0000A2B8) "half")          ;; 0xA2B8 len 4
  (data (i32.const 0x0000A2C0) "pred")          ;; 0xA2C0 len 4
  (data (i32.const 0x0000A2C8) "succ")          ;; 0xA2C8 len 4
  (data (i32.const 0x0000A2D0) "is_even")       ;; 0xA2D0 len 7
  (data (i32.const 0x0000A2D8) "is_odd")        ;; 0xA2D8 len 6
  (data (i32.const 0x0000A2E0) "swap")          ;; 0xA2E0 len 4
  (data (i32.const 0x0000A2E8) "get_unchecked") ;; 0xA2E8 len 13
  (data (i32.const 0x0000A2F8) "Maybe.")        ;; 0xA2F8 len 6
  (data (i32.const 0x0000A300) "default")       ;; 0xA300 len 7
  (data (i32.const 0x0000A308) "now")           ;; 0xA308 len 3
  (data (i32.const 0x0000A310) "args")          ;; 0xA310 len 4
  (data (i32.const 0x0000A318) "min")           ;; 0xA318 len 3
  (data (i32.const 0x0000A320) "max")           ;; 0xA320 len 3
  (data (i32.const 0x0000A328) "Tuple")         ;; 0xA328 len 5
  (data (i32.const 0x0000A330) "Inl")           ;; 0xA330 len 3
  (data (i32.const 0x0000A338) "Inr")           ;; 0xA338 len 3
  (data (i32.const 0x0000A340) "LT")            ;; 0xA340 len 2
  (data (i32.const 0x0000A348) "EQ")            ;; 0xA348 len 2
  (data (i32.const 0x0000A350) "GT")            ;; 0xA350 len 2
  (data (i32.const 0x0000A358) "Fail")          ;; 0xA358 len 4
  (data (i32.const 0x0000A360) "Done")          ;; 0xA360 len 4
  ;; Format strings for non-IO main result printing
  (data (i32.const 0x0000A368) "Nat")           ;; 0xA368 len 3
  (data (i32.const 0x0000A370) "Bool")          ;; 0xA370 len 4
  (data (i32.const 0x0000A378) "String")        ;; 0xA378 len 6
  (data (i32.const 0x0000A380) "U32")           ;; 0xA380 len 3
  (data (i32.const 0x0000A388) "F32")           ;; 0xA388 len 3
  (data (i32.const 0x0000A390) "IO")            ;; 0xA390 len 2
  (data (i32.const 0x0000A398) "Equal")         ;; 0xA398 len 5
  (data (i32.const 0x0000A3A0) "Eq")            ;; 0xA3A0 len 2
  (data (i32.const 0x0000A3A8) "n")             ;; 0xA3A8 len 1
  (data (i32.const 0x0000A3B0) "{}")            ;; 0xA3B0 len 2
  (data (i32.const 0x0000A3B8) "Unit{}")        ;; 0xA3B8 len 6
  (data (i32.const 0x0000A3C0) "{==}")          ;; 0xA3C0 len 4
  (data (i32.const 0x0000A3C8) "\"")            ;; 0xA3C8 len 1
  (data (i32.const 0x0000A3D0) "(")             ;; 0xA3D0 len 1
  (data (i32.const 0x0000A3D8) ", ")            ;; 0xA3D8 len 2
  (data (i32.const 0x0000A3E0) ")")             ;; 0xA3E0 len 1
  (data (i32.const 0x0000A3E8) "Zero")          ;; 0xA3E8 len 4
  (data (i32.const 0x0000A3F0) "Succ")          ;; 0xA3F0 len 4
  (data (i32.const 0x0000A3F8) "Chr")           ;; 0xA3F8 len 3
  (data (i32.const 0x0000A400) "Result")        ;; 0xA400 len 6
  (data (i32.const 0x0000A408) "Maybe")         ;; 0xA408 len 5
  (data (i32.const 0x0000A410) "inc")           ;; 0xA410 len 3
  (data (i32.const 0x0000A418) "dec")           ;; 0xA418 len 3
  (data (i32.const 0x0000A420) "cmp")           ;; 0xA420 len 3
  (data (i32.const 0x0000A428) "size")          ;; 0xA428 len 4
  (data (i32.const 0x0000A430) "clone")         ;; 0xA430 len 5
  (data (i32.const 0x0000A438) "pick")          ;; 0xA438 len 4
  (data (i32.const 0x0000A440) "Pair.")         ;; 0xA440 len 5
  (data (i32.const 0x0000A448) "fst")           ;; 0xA448 len 3
  (data (i32.const 0x0000A450) "snd")           ;; 0xA450 len 3
  (data (i32.const 0x0000A458) "Cmp.")          ;; 0xA458 len 4
  (data (i32.const 0x0000A460) "Result.")       ;; 0xA460 len 7
  (data (i32.const 0x0000A468) "is_some")       ;; 0xA468 len 7
  (data (i32.const 0x0000A470) "is_none")       ;; 0xA470 len 7
  (data (i32.const 0x0000A478) "is_done")       ;; 0xA478 len 7
  (data (i32.const 0x0000A480) "is_fail")       ;; 0xA480 len 7
  (data (i32.const 0x0000A488) "List.")         ;; 0xA488 len 5
  (data (i32.const 0x0000A490) "is_empty")      ;; 0xA490 len 8
  (data (i32.const 0x0000A498) "head")          ;; 0xA498 len 4
  (data (i32.const 0x0000A4A0) "tail")          ;; 0xA4A0 len 4
  (data (i32.const 0x0000A4A8) "length")        ;; 0xA4A8 len 6
  (data (i32.const 0x0000A4B0) "hypot")         ;; 0xA4B0 len 5
  (data (i32.const 0x0000A4B8) "lerp")          ;; 0xA4B8 len 4
  (data (i32.const 0x0000A4C0) "round")         ;; 0xA4C0 len 5
  (data (i32.const 0x0000A4C8) "join")          ;; 0xA4C8 len 4
  (data (i32.const 0x0000A4D0) "concat")        ;; 0xA4D0 len 6
  (data (i32.const 0x0000A4D8) "reverse")       ;; 0xA4D8 len 7
  (data (i32.const 0x0000A4E0) "map")           ;; 0xA4E0 len 3
  (data (i32.const 0x0000A4E8) "foldl")         ;; 0xA4E8 len 5
  (data (i32.const 0x0000A4F0) "filter")        ;; 0xA4F0 len 6
  (data (i32.const 0x0000A4F8) "ALeaf")         ;; 0xA4F8 len 5
  (data (i32.const 0x0000A500) "ANode")         ;; 0xA500 len 5
  (data (i32.const 0x0000A508) "{")             ;; 0xA508 len 1
  (data (i32.const 0x0000A510) "}")             ;; 0xA510 len 1
  (data (i32.const 0x0000A518) "[")             ;; 0xA518 len 1
  (data (i32.const 0x0000A520) "]")             ;; 0xA520 len 1
  (data (i32.const 0x0000A528) "List")          ;; 0xA528 len 4
  (data (i32.const 0x0000A530) "foldr")         ;; 0xA530 len 5
  (data (i32.const 0x0000A538) "any")           ;; 0xA538 len 3
  (data (i32.const 0x0000A540) "all")           ;; 0xA540 len 3
  (data (i32.const 0x0000A548) "find")          ;; 0xA548 len 4
  (data (i32.const 0x0000A550) "contains")      ;; 0xA550 len 8
  (data (i32.const 0x0000A558) "zip")           ;; 0xA558 len 3
  (data (i32.const 0x0000A560) "Some(")         ;; 0xA560 len 5
  (data (i32.const 0x0000A568) "-")             ;; 0xA568 len 1
  (data (i32.const 0x0000A570) ".")             ;; 0xA570 len 1
  (data (i32.const 0x0000A578) ".0")            ;; 0xA578 len 2
  (data (i32.const 0x0000A580) "0")             ;; 0xA580 len 1
  (data (i32.const 0x0000A588) "inf")           ;; 0xA588 len 3
  (data (i32.const 0x0000A590) "-inf")          ;; 0xA590 len 4
  (data (i32.const 0x0000A598) "nan")           ;; 0xA598 len 3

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

  ;; Multi-level closure capture: find or add `sym` into depth `d` (1..31) capture table.
  ;; Per-depth capture table at LW_CAPS_BASE + d*1024 (64 entries * 16B: sym, src_kind, src_idx, 0)
  ;; Per-depth capture count at 0x00C93F00 + d*4
  (func $lw_capture_var (param $sym i32) (param $d i32) (result i32)
    (local $cbase i32)
    (local $cnt_addr i32)
    (local $cnt i32)
    (local $i i32)
    (local $off i32)
    (local $save_off i32)
    (local $lidx i32)
    (local $pcap i32)
    (if (i32.le_s (local.get $d) (i32.const 0)) (then (return (i32.const -1))))
    (local.set $cbase (i32.add (global.get $LW_CAPS_BASE) (i32.shl (local.get $d) (i32.const 10))))
    (local.set $cnt_addr (i32.add (i32.const 0x00C93F00) (i32.shl (local.get $d) (i32.const 2))))
    (local.set $cnt (i32.load (local.get $cnt_addr)))
    ;; Already captured at depth d?
    (block $fdone
      (loop $flp
        (br_if $fdone (i32.ge_u (local.get $i) (local.get $cnt)))
        (local.set $off (i32.add (local.get $cbase) (i32.shl (local.get $i) (i32.const 4))))
        (if (i32.eq (i32.load (local.get $off)) (local.get $sym))
          (then (return (local.get $i))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $flp)
      )
    )
    ;; Check immediately enclosing level d-1's scope (saved at LW_SAVED_BASE + (d-1)*24)
    (local.set $save_off (i32.add (global.get $LW_SAVED_BASE) (i32.mul (i32.sub (local.get $d) (i32.const 1)) (i32.const 24))))
    (local.set $lidx
      (call $lw_scope_find (local.get $sym)
        (i32.load offset=4 (local.get $save_off))
        (i32.load offset=8 (local.get $save_off))))
    (if (i32.ge_s (local.get $lidx) (i32.const 0))
      (then
        (local.set $off (i32.add (local.get $cbase) (i32.shl (local.get $cnt) (i32.const 4))))
        (i32.store          (local.get $off) (local.get $sym))
        (i32.store offset=4 (local.get $off) (i32.const 0)) ;; src_kind = 0 (local)
        (i32.store offset=8 (local.get $off) (local.get $lidx))
        (i32.store (local.get $cnt_addr) (i32.add (local.get $cnt) (i32.const 1)))
        (return (local.get $cnt))))
    ;; Otherwise recurse into d-1
    (if (i32.gt_s (local.get $d) (i32.const 1))
      (then
        (local.set $pcap (call $lw_capture_var (local.get $sym) (i32.sub (local.get $d) (i32.const 1))))
        (if (i32.ge_s (local.get $pcap) (i32.const 0))
          (then
            (local.set $off (i32.add (local.get $cbase) (i32.shl (local.get $cnt) (i32.const 4))))
            (i32.store          (local.get $off) (local.get $sym))
            (i32.store offset=4 (local.get $off) (i32.const 1)) ;; src_kind = 1 (env field)
            (i32.store offset=8 (local.get $off) (local.get $pcap))
            (i32.store (local.get $cnt_addr) (i32.add (local.get $cnt) (i32.const 1)))
            (return (local.get $cnt))))))
    (i32.const -1)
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

  ;; On-demand IR helper generators for Base List.* and String.* functions
  (func $lw_get_rt_list_len (result i32)
    (local $fid i32)
    (local $off i32)
    (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_len) (i32.const 0))
      (then (return (global.get $lw_rt_list_len))))
    ;; f(xs): TAG(xs) == 3 ? 1 + f(FIELD(xs, 1)) : 0
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (global.set $lw_rt_list_len (local.get $fid))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 5) (i32.const 0)
          (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 8) (local.get $fid)
            (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
            (i32.const 1) (i32.const 0))
          (i32.const 0))
        (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8  (local.get $off) (i32.const 1))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_str_len (result i32)
    (local $fid i32)
    (local $off i32)
    (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_str_len) (i32.const 0))
      (then (return (global.get $lw_rt_str_len))))
    ;; f(s): local 1 = UNCONS(s); TAG(1) == 11 ? 1 + f(FIELD(1, 1)) : 0
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (global.set $lw_rt_str_len (local.get $fid))
    (local.set $body
      (call $ir_new (i32.const 3) (i32.const 1)
        (call $ir_new (i32.const 21) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 7)
          (call $ir_new (i32.const 5) (i32.const 10)
            (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 1) (i32.const 11) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
          (call $ir_new (i32.const 5) (i32.const 0)
            (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 8) (local.get $fid)
              (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
              (i32.const 1) (i32.const 0))
            (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
          (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8  (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_str_eq (result i32)
    (local $fid i32)
    (local $off i32)
    (local $args i32)
    (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_str_eq) (i32.const 0))
      (then (return (global.get $lw_rt_str_eq))))
    ;; f(a=0, b=1): l2=UNCONS(0), l3=UNCONS(1); TAG(2)==10 ? (TAG(3)==10) : (TAG(3)==11 && FIELD(2,0)==FIELD(3,0) && f(FIELD(2,1), FIELD(3,1)))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_str_eq (local.get $fid))
    (local.set $args (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args)
      (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 3) (i32.const 2)
        (call $ir_new (i32.const 21) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 3) (i32.const 3)
          (call $ir_new (i32.const 21) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 7)
            (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
            (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
            (call $ir_new (i32.const 7)
              (call $ir_new (i32.const 5) (i32.const 16)
                (call $ir_new (i32.const 5) (i32.const 10)
                  (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                  (call $ir_new (i32.const 1) (i32.const 11) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                (call $ir_new (i32.const 5) (i32.const 10)
                  (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                  (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                (i32.const 0))
              (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 1))
              (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
              (i32.const 0))
            (i32.const 0))
          (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8  (local.get $off) (i32.const 4))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_str_join (result i32)
    (local $fid i32)
    (local $off i32)
    (local $args i32)
    (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_str_join) (i32.const 0))
      (then (return (global.get $lw_rt_str_join))))
    ;; f(xs=0, sep=1): TAG(0)==2 ? SNil : (TAG(FIELD(0,1))==2 ? FIELD(0,0) : FIELD(0,0) ++ sep ++ f(FIELD(0,1), sep))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_str_join (local.get $fid))
    (local.set $args (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) ;; SNil
        (call $ir_new (i32.const 7)
          (call $ir_new (i32.const 5) (i32.const 10)
            (call $ir_new (i32.const 12)
              (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
              (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
          (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 5) (i32.const 40)
            (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 5) (i32.const 40)
              (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 0))
              (i32.const 0))
            (i32.const 0))
          (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8  (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_cat (result i32)
    (local $fid i32)
    (local $off i32)
    (local $args i32)
    (local $pair i32)
    (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_cat) (i32.const 0))
      (then (return (global.get $lw_rt_list_cat))))
    ;; f(a=0, b=1): TAG(0)==2 ? b : Con(FIELD(0,0), f(FIELD(0,1), b))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_list_cat (local.get $fid))
    (local.set $args (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)))
    (local.set $pair (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $pair) (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 3) (local.get $pair) (i32.const 2) (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8  (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_map (result i32)
    (local $fid i32) (local $off i32) (local $args i32) (local $pair i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_map) (i32.const 0)) (then (return (global.get $lw_rt_list_map))))
    ;; f(fn=0, xs=1): TAG(1)==2 ? Nil : Con(CALL_CLOS(0, FIELD(1,0)), f(0, FIELD(1,1)))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_list_map (local.get $fid))
    (local.set $args (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $pair
      (call $ir_new (i32.const 9)
        (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (i32.const 1) (i32.const 0)))
    (call $ir_set_next (local.get $pair) (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 3) (local.get $pair) (i32.const 2) (i32.const 0)) (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_foldl (result i32)
    (local $fid i32) (local $off i32) (local $a0 i32) (local $a1 i32) (local $a2 i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_foldl) (i32.const 0)) (then (return (global.get $lw_rt_list_foldl))))
    ;; f(fn=0, xs=1, acc=2): TAG(1)==2 ? acc : f(0, FIELD(1,1), CALL_CLOS(CALL_CLOS(0, acc), FIELD(1,0)))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
    (global.set $lw_rt_list_foldl (local.get $fid))
    (local.set $a0 (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
    (local.set $a1 (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $a2
      (call $ir_new (i32.const 9)
        (call $ir_new (i32.const 9)
          (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0))
        (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (i32.const 1) (i32.const 0)))
    (call $ir_set_next (local.get $a0) (local.get $a1))
    (call $ir_set_next (local.get $a1) (local.get $a2))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 11) ;; tag != 3 (Con) -> base case (safe on Nil & 0)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 8) (local.get $fid) (local.get $a0) (i32.const 3) (i32.const 1)) (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 3))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_foldr (result i32)
    (local $fid i32) (local $off i32) (local $a0 i32) (local $a1 i32) (local $a2 i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_foldr) (i32.const 0)) (then (return (global.get $lw_rt_list_foldr))))
    ;; f(fn=0, xs=1, acc=2): TAG(1)==2 ? acc : CALL_CLOS(CALL_CLOS(0, FIELD(1,0)), f(0, FIELD(1,1), acc))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
    (global.set $lw_rt_list_foldr (local.get $fid))
    (local.set $a0 (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
    (local.set $a1 (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $a2 (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $a0) (local.get $a1))
    (call $ir_set_next (local.get $a1) (local.get $a2))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 9)
          (call $ir_new (i32.const 9)
            (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (i32.const 1) (i32.const 0))
          (call $ir_new (i32.const 8) (local.get $fid) (local.get $a0) (i32.const 3) (i32.const 0))
          (i32.const 1) (i32.const 1)) (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 3))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_filt (result i32)
    (local $fid i32) (local $off i32) (local $args i32) (local $args2 i32) (local $pair i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_filt) (i32.const 0)) (then (return (global.get $lw_rt_list_filt))))
    ;; f(p=0, xs=1): TAG(1)==2 ? Nil : (CALL_CLOS(0, FIELD(1,0)) ? Con(FIELD(1,0), f(0, FIELD(1,1))) : f(0, FIELD(1,1)))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_list_filt (local.get $fid))
    (local.set $args (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $args2 (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args2) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $pair (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $pair) (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 7)
          (call $ir_new (i32.const 9)
            (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (i32.const 1) (i32.const 0))
          (call $ir_new (i32.const 10) (i32.const 3) (local.get $pair) (i32.const 2) (i32.const 0))
          (call $ir_new (i32.const 8) (local.get $fid) (local.get $args2) (i32.const 2) (i32.const 1)) (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_get (result i32)
    (local $fid i32) (local $off i32) (local $args i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_get) (i32.const 0)) (then (return (global.get $lw_rt_list_get))))
    ;; f(xs=0, idx=1): TAG(0)==2 ? None : (idx==0 ? Some(FIELD(0,0)) : f(FIELD(0,1), idx-1))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_list_get (local.get $fid))
    (local.set $args (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args)
      (call $ir_new (i32.const 5) (i32.const 1) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 7)
          (call $ir_new (i32.const 6) (i32.const 2) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 10) (i32.const 6) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0))
          (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 1)) (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_set (result i32)
    (local $fid i32) (local $off i32) (local $a0 i32) (local $a1 i32) (local $a2 i32) (local $p0 i32) (local $p1 i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_set) (i32.const 0)) (then (return (global.get $lw_rt_list_set))))
    ;; f(xs=0, idx=1, val=2): TAG(0)==2 ? Nil : (idx==0 ? Con(val, FIELD(0,1)) : Con(FIELD(0,0), f(FIELD(0,1), idx-1, val)))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
    (global.set $lw_rt_list_set (local.get $fid))
    (local.set $p0 (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $p0) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $a0 (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $a1 (call $ir_new (i32.const 5) (i32.const 1) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
    (local.set $a2 (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $a0) (local.get $a1))
    (call $ir_set_next (local.get $a1) (local.get $a2))
    (local.set $p1 (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $p1) (call $ir_new (i32.const 8) (local.get $fid) (local.get $a0) (i32.const 3) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 7)
          (call $ir_new (i32.const 6) (i32.const 2) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 10) (i32.const 3) (local.get $p0) (i32.const 2) (i32.const 0))
          (call $ir_new (i32.const 10) (i32.const 3) (local.get $p1) (i32.const 2) (i32.const 0)) (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 3))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_rev (result i32)
    (local $fid i32) (local $off i32) (local $args i32) (local $pair i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_rev) (i32.const 0)) (then (return (global.get $lw_rt_list_rev))))
    ;; f(xs=0, acc=1): TAG(0)==2 ? acc : f(FIELD(0,1), Con(FIELD(0,0), acc))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_list_rev (local.get $fid))
    (local.set $pair (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $pair) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)))
    (local.set $args (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args) (call $ir_new (i32.const 10) (i32.const 3) (local.get $pair) (i32.const 2) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 1)) (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_f32_frac (result i32)
    (local $fid i32) (local $off i32) (local $args i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_f32_frac) (i32.const 0)) (then (return (global.get $lw_rt_f32_frac))))
    ;; strip_zeros(n=0): (n % 10 == 0 && n > 0) ? strip_zeros(n / 10) : n
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (global.set $lw_rt_f32_frac (local.get $fid))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 16)
          (call $ir_new (i32.const 5) (i32.const 14) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
          (call $ir_new (i32.const 6) (i32.const 2)
            (call $ir_new (i32.const 5) (i32.const 4) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (call $ir_new (i32.const 1) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
            (i32.const 0) (i32.const 0))
          (i32.const 0))
        (call $ir_new (i32.const 8) (local.get $fid)
          (call $ir_new (i32.const 5) (i32.const 3) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (call $ir_new (i32.const 1) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
          (i32.const 1) (i32.const 1))
        (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 1))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_f32_show (result i32)
    (local $fid i32) (local $off i32) (local $strip i32) (local $body i32) (local $pos_str i32)
    (if (i32.ge_s (global.get $lw_rt_f32_show) (i32.const 0)) (then (return (global.get $lw_rt_f32_show))))
    (local.set $strip (call $lw_get_rt_f32_frac))
    ;; f(x=0): l1=abs(x), l2=f32_to_u32(floor(l1)), l3=f32_to_u32((l1 - u32_to_f32(l2)) * 10000.0 + 0.5)
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (global.set $lw_rt_f32_show (local.get $fid))
    (local.set $pos_str
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 6) (i32.const 2) (call $ir_new (i32.const 2) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 6) (i32.const 9) (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 5) (i32.const 40)
          (call $ir_new (i32.const 6) (i32.const 9) (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 5) (i32.const 40)
            (call $lw_str_lit (i32.const 0xA570) (i32.const 1)) ;; "."
            (call $ir_new (i32.const 6) (i32.const 9)
              (call $ir_new (i32.const 8) (local.get $strip) (call $ir_new (i32.const 2) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0))
              (i32.const 0) (i32.const 0))
            (i32.const 0))
          (i32.const 0))
        (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 3) (i32.const 1)
        (call $ir_new (i32.const 6) (i32.const 5) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 7)
          (call $ir_new (i32.const 5) (i32.const 14) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (call $ir_new (i32.const 1) (i32.const 0x7F800000) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
          (call $lw_str_lit (i32.const 0xA598) (i32.const 3)) ;; "nan"
          (call $ir_new (i32.const 7)
            (call $ir_new (i32.const 5) (i32.const 10) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (call $ir_new (i32.const 1) (i32.const 0x7F800000) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
            (call $ir_new (i32.const 7)
              (call $ir_new (i32.const 5) (i32.const 9) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (call $ir_new (i32.const 1) (i32.const 31) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
              (call $lw_str_lit (i32.const 0xA590) (i32.const 4)) ;; "-inf"
              (call $lw_str_lit (i32.const 0xA588) (i32.const 3)) (i32.const 0)) ;; "inf"
            (call $ir_new (i32.const 3) (i32.const 2)
              (call $ir_new (i32.const 6) (i32.const 8) (call $ir_new (i32.const 6) (i32.const 6) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 3) (i32.const 3)
                (call $ir_new (i32.const 6) (i32.const 8)
                  (call $ir_new (i32.const 5) (i32.const 20)
                    (call $ir_new (i32.const 5) (i32.const 22)
                      (call $ir_new (i32.const 5) (i32.const 21)
                        (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0))
                        (call $ir_new (i32.const 6) (i32.const 7) (call $ir_new (i32.const 2) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0)) (i32.const 0))
                      (call $ir_new (i32.const 1) (i32.const 0x461C4000) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)) ;; 10000.0
                    (call $ir_new (i32.const 1) (i32.const 0x3F000000) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)) ;; 0.5
                  (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 7)
                  (call $ir_new (i32.const 5) (i32.const 9) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (call $ir_new (i32.const 1) (i32.const 31) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                  (call $ir_new (i32.const 5) (i32.const 40) (call $lw_str_lit (i32.const 0xA568) (i32.const 1)) (local.get $pos_str) (i32.const 0))
                  (local.get $pos_str) (i32.const 0))
                (i32.const 0))
              (i32.const 0))
            (i32.const 0))
          (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 4))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_any (result i32)
    (local $fid i32) (local $off i32) (local $args i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_any) (i32.const 0)) (then (return (global.get $lw_rt_list_any))))
    ;; f(p=0, xs=1): TAG(1)!=3 ? 0 : (CALL_CLOS(0, FIELD(1,0)) ? 1 : f(0, FIELD(1,1)))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_list_any (local.get $fid))
    (local.set $args (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 11)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 7)
          (call $ir_new (i32.const 9)
            (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (i32.const 1) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 1)) (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_all (result i32)
    (local $fid i32) (local $off i32) (local $args i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_all) (i32.const 0)) (then (return (global.get $lw_rt_list_all))))
    ;; f(p=0, xs=1): TAG(1)!=3 ? 1 : (CALL_CLOS(0, FIELD(1,0)) ? f(0, FIELD(1,1)) : 0)
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_list_all (local.get $fid))
    (local.set $args (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 11)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 7)
          (call $ir_new (i32.const 9)
            (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (i32.const 1) (i32.const 0))
          (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 1))
          (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_find (result i32)
    (local $fid i32) (local $off i32) (local $args i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_find) (i32.const 0)) (then (return (global.get $lw_rt_list_find))))
    ;; f(p=0, xs=1): TAG(1)!=3 ? None : (CALL_CLOS(0, FIELD(1,0)) ? Some(FIELD(1,0)) : f(0, FIELD(1,1)))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_list_find (local.get $fid))
    (local.set $args (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 11)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_new (i32.const 7)
          (call $ir_new (i32.const 9)
            (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (i32.const 1) (i32.const 0))
          (call $ir_new (i32.const 10) (i32.const 6) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0))
          (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 1)) (i32.const 0))
        (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
  )

  (func $lw_get_rt_list_zip (result i32)
    (local $fid i32) (local $off i32) (local $args i32) (local $p i32) (local $c i32) (local $body i32)
    (if (i32.ge_s (global.get $lw_rt_list_zip) (i32.const 0)) (then (return (global.get $lw_rt_list_zip))))
    ;; f(xs=0, ys=1): (TAG(0)==3 && TAG(1)==3) ? Con(Pair(FIELD(0,0), FIELD(1,0)), f(FIELD(0,1), FIELD(1,1))) : Nil
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (global.set $lw_rt_list_zip (local.get $fid))
    (local.set $p (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $p) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0)))
    (local.set $args (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $args) (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))
    (local.set $c (call $ir_new (i32.const 10) (i32.const 4) (local.get $p) (i32.const 2) (i32.const 0)))
    (call $ir_set_next (local.get $c) (call $ir_new (i32.const 8) (local.get $fid) (local.get $args) (i32.const 2) (i32.const 0)))
    (local.set $body
      (call $ir_new (i32.const 7)
        (call $ir_new (i32.const 5) (i32.const 16)
          (call $ir_new (i32.const 5) (i32.const 10)
            (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 1) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
          (call $ir_new (i32.const 5) (i32.const 10)
            (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 1) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 3) (local.get $c) (i32.const 2) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8 (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid)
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
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA140) (i32.const 3))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA2A0) (i32.const 4))) (then (local.set $bop (i32.const 8))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA148) (i32.const 3))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA2A8) (i32.const 4))) (then (local.set $bop (i32.const 9))))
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
            (if (i32.eq (local.get $argc) (i32.const 1))
              (then
                ;; Partial application of 2-arg U32/Nat builtin (e.g. U32.add!(1)) -> 1-arg closure!
                (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
                (local.set $tmp (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 5)))
                (local.set $cont_ir (global.get $ir_table_cnt))
                (global.set $ir_table_cnt (i32.add (local.get $cont_ir) (i32.const 1)))
                (local.set $val_ir (call $ir_fn_off (local.get $tmp)))
                (i32.store offset=8 (local.get $val_ir) (i32.const 2))
                (i32.store offset=12 (local.get $val_ir)
                  (call $ir_new (i32.const 5) (local.get $bop)
                    (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
                (i32.store offset=20 (local.get $val_ir) (local.get $cont_ir))
                (i32.store offset=24 (local.get $val_ir) (i32.const 1))
                (return (call $ir_new (i32.const 14) (local.get $cont_ir) (local.get $a0) (i32.const 1) (i32.const 0)))))
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            ;; Total U32/Nat div (bop=3) and mod (bop=4): divide by 0 returns 0
            (if (i32.or (i32.eq (local.get $bop) (i32.const 3)) (i32.eq (local.get $bop) (i32.const 4)))
              (then
                (local.set $tmp (call $lw_alloc_local))
                (return
                  (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a1)
                    (call $ir_new (i32.const 7)
                      (call $ir_new (i32.const 6) (i32.const 2) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 5) (local.get $bop) (local.get $a0) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                      (i32.const 0))
                    (i32.const 0)))))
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
            (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA200) (i32.const 8)) ;; from_u32
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA290) (i32.const 8)))))) ;; from_nat
          (then
            (return (call $lw_expr (local.get $args_head) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA2B0) (i32.const 6)) ;; double
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 8) (local.get $a0) (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA2B8) (i32.const 4)) ;; half
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 9) (local.get $a0) (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA2C8) (i32.const 4)) ;; succ
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 0) (local.get $a0) (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA2C0) (i32.const 4)) ;; pred
          (then
            (local.set $tmp (call $lw_alloc_local))
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 7)
                  (call $ir_new (i32.const 5) (i32.const 10)
                    (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                  (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                  (call $ir_new (i32.const 5) (i32.const 1)
                    (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                  (i32.const 0))
                (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA2D0) (i32.const 7)) ;; is_even
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 6) (i32.const 2)
              (call $ir_new (i32.const 5) (i32.const 5) (local.get $a0) (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
              (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA2D8) (i32.const 6)) ;; is_odd
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 5) (local.get $a0) (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA288) (i32.const 3)) ;; not
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 6) (i32.const 1) (local.get $a0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA410) (i32.const 3)) ;; inc
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 0) (local.get $a0) (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA418) (i32.const 3)) ;; dec
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 1) (local.get $a0) (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA318) (i32.const 3))  ;; min
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA320) (i32.const 3))) ;; max
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (local.set $bop (select (i32.const 12) (i32.const 14) (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA318) (i32.const 3))))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 3) (local.get $cont_ir) (local.get $a1)
                  (call $ir_new (i32.const 7)
                    (call $ir_new (i32.const 5) (local.get $bop)
                      (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 2) (local.get $cont_ir) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                    (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 2) (local.get $cont_ir) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                  (i32.const 0))
                (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA420) (i32.const 3)) ;; cmp -> LT(13)/EQ(14)/GT(15)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 3) (local.get $cont_ir) (local.get $a1)
                  (call $ir_new (i32.const 7)
                    (call $ir_new (i32.const 5) (i32.const 12) ;; lt_u
                      (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 2) (local.get $cont_ir) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                    (call $ir_new (i32.const 10) (i32.const 13) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 7)
                      (call $ir_new (i32.const 5) (i32.const 10) ;; eq
                        (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                        (call $ir_new (i32.const 2) (local.get $cont_ir) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                      (call $ir_new (i32.const 10) (i32.const 14) (i32.const 0) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 10) (i32.const 15) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                    (i32.const 0))
                  (i32.const 0))
                (i32.const 0)))))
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
            (if (i32.eq (local.get $argc) (i32.const 1))
              (then
                ;; Partial application of 2-arg U32/Nat builtin (e.g. U32.add!(1)) -> 1-arg closure!
                (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
                (local.set $tmp (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 5)))
                (local.set $cont_ir (global.get $ir_table_cnt))
                (global.set $ir_table_cnt (i32.add (local.get $cont_ir) (i32.const 1)))
                (local.set $val_ir (call $ir_fn_off (local.get $tmp)))
                (i32.store offset=8 (local.get $val_ir) (i32.const 2))
                (i32.store offset=12 (local.get $val_ir)
                  (call $ir_new (i32.const 5) (local.get $bop)
                    (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
                (i32.store offset=20 (local.get $val_ir) (local.get $cont_ir))
                (i32.store offset=24 (local.get $val_ir) (i32.const 1))
                (return (call $ir_new (i32.const 14) (local.get $cont_ir) (local.get $a0) (i32.const 1) (i32.const 0)))))
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            ;; Total U32/Nat div (bop=3) and mod (bop=4): divide by 0 returns 0
            (if (i32.or (i32.eq (local.get $bop) (i32.const 3)) (i32.eq (local.get $bop) (i32.const 4)))
              (then
                (local.set $tmp (call $lw_alloc_local))
                (return
                  (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a1)
                    (call $ir_new (i32.const 7)
                      (call $ir_new (i32.const 6) (i32.const 2) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 5) (local.get $bop) (local.get $a0) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                      (i32.const 0))
                    (i32.const 0)))))
            (return (call $ir_new (i32.const 5) (local.get $bop) (local.get $a0) (local.get $a1) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D8) (i32.const 3)) ;; neg
          (then (return (call $ir_new (i32.const 6) (i32.const 3) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1E0) (i32.const 4)) ;; sqrt
          (then (return (call $ir_new (i32.const 6) (i32.const 4) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1E8) (i32.const 3)) ;; abs
          (then (return (call $ir_new (i32.const 6) (i32.const 5) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1F0) (i32.const 5)) ;; floor
          (then (return (call $ir_new (i32.const 6) (i32.const 6) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4)) ;; show
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_f32_show) (local.get $a0) (i32.const 1) (local.get $is_tail)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1F8) (i32.const 6))  ;; to_u32
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1C0) (i32.const 6))) ;; to_nat
          (then (return (call $ir_new (i32.const 6) (i32.const 8) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4B0) (i32.const 5)) ;; hypot(x, y) = sqrt(x*x + y*y)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 3) (local.get $cont_ir) (local.get $a1)
                  (call $ir_new (i32.const 6) (i32.const 4) ;; sqrt
                    (call $ir_new (i32.const 5) (i32.const 20) ;; f32 add
                      (call $ir_new (i32.const 5) (i32.const 22)
                        (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                        (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                      (call $ir_new (i32.const 5) (i32.const 22)
                        (call $ir_new (i32.const 2) (local.get $cont_ir) (i32.const 0) (i32.const 0) (i32.const 0))
                        (call $ir_new (i32.const 2) (local.get $cont_ir) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                      (i32.const 0))
                    (i32.const 0) (i32.const 0))
                  (i32.const 0))
                (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4B8) (i32.const 4)) ;; lerp(a, b, t) = a + t * (b - a)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 2)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 5) (i32.const 20)
                  (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                  (call $ir_new (i32.const 5) (i32.const 22) (local.get $a2)
                    (call $ir_new (i32.const 5) (i32.const 21) (local.get $a1)
                      (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                    (i32.const 0))
                  (i32.const 0))
                (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA200) (i32.const 8))  ;; from_u32
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA290) (i32.const 8))) ;; from_nat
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
                ;; Take last 2 args (handles both (n, init) and Base Array.new(T, depth, init))
                (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
                (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
                ;; Base Array.new(T, depth, init) has argc >= 3 and name "new": size = 1 << depth
                (if (i32.and (i32.ge_u (local.get $argc) (i32.const 3))
                             (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA228) (i32.const 3)))
                  (then
                    (local.set $a0
                      (call $ir_new (i32.const 5) (i32.const 8)
                        (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0))
                        (local.get $a0) (i32.const 0)))))))
            (return (call $ir_new (i32.const 16) (local.get $a0) (local.get $a1) (i32.const 0) (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA238) (i32.const 3))  ;; get
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA2E8) (i32.const 13))) ;; get_unchecked
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            ;; 3-arg Array.get(T, arr, idx) returns linear Pair{arr, val} with wrapped index (idx % len)
            (if (i32.ge_u (local.get $argc) (i32.const 3))
              (then
                (local.set $tmp (call $lw_alloc_local))
                (local.set $val_ir (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)))
                (call $ir_set_next (local.get $val_ir)
                  (call $ir_new (i32.const 17)
                    (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 5) (i32.const 4) ;; rem_u
                      (local.get $a1)
                      (call $ir_new (i32.const 6) (i32.const 13) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
                      (i32.const 0))
                    (i32.const 0) (i32.const 0)))
                (return
                  (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                    (call $ir_new (i32.const 10) (i32.const 4) (local.get $val_ir) (i32.const 2) (i32.const 0))
                    (i32.const 0)))))
            (return (call $ir_new (i32.const 17) (local.get $a0) (local.get $a1) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA2E0) (i32.const 4)) ;; swap(T, arr, idx, val) -> Pair{arr', old}
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))      ;; arr
            (local.set $cont_ir (call $lw_alloc_local))  ;; wrapped idx
            (local.set $bop (call $lw_alloc_local))      ;; old
            (local.set $val_ir
              (call $ir_new (i32.const 18)
                (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 2) (local.get $cont_ir) (i32.const 0) (i32.const 0) (i32.const 0))
                (local.get $a2) (i32.const 0)))
            (call $ir_set_next (local.get $val_ir)
              (call $ir_new (i32.const 2) (local.get $bop) (i32.const 0) (i32.const 0) (i32.const 0)))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 3) (local.get $cont_ir)
                  (call $ir_new (i32.const 5) (i32.const 4) ;; idx % len
                    (local.get $a1)
                    (call $ir_new (i32.const 6) (i32.const 13) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
                    (i32.const 0))
                  (call $ir_new (i32.const 3) (local.get $bop)
                    (call $ir_new (i32.const 17)
                      (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 2) (local.get $cont_ir) (i32.const 0) (i32.const 0) (i32.const 0))
                      (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 10) (i32.const 4) (local.get $val_ir) (i32.const 2) (i32.const 0))
                    (i32.const 0))
                  (i32.const 0))
                (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA240) (i32.const 3)) ;; set
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (if (i32.ge_u (local.get $argc) (i32.const 4))
              (then
                (local.set $tmp (call $lw_alloc_local))
                (return
                  (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                    (call $ir_new (i32.const 18)
                      (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 5) (i32.const 4)
                        (local.get $a1)
                        (call $ir_new (i32.const 6) (i32.const 13) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
                        (i32.const 0))
                      (local.get $a2) (i32.const 0))
                    (i32.const 0)))))
            (return (call $ir_new (i32.const 18) (local.get $a0) (local.get $a1) (local.get $a2) (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA248) (i32.const 3))  ;; len
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA428) (i32.const 4))) ;; size
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 6) (i32.const 13) (local.get $a0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA430) (i32.const 5)) ;; clone(T, arr) -> Pair{arr, copy}
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $val_ir (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)))
            (call $ir_set_next (local.get $val_ir)
              (call $ir_new (i32.const 19)
                (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 6) (i32.const 13) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
                (i32.const 0)))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 10) (i32.const 4) (local.get $val_ir) (i32.const 2) (i32.const 0))
                (i32.const 0)))))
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
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA308) (i32.const 3)) ;; IO.now() -> 0
          (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA310) (i32.const 4)) ;; IO.args() -> Nil
          (then (return (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)))))
      )
    )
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
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4A8) (i32.const 6)) ;; length
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_str_len) (local.get $a0) (i32.const 1) (local.get $is_tail)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA150) (i32.const 2))  ;; eq
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA180) (i32.const 5))) ;; is_eq
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_str_eq) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4C8) (i32.const 4)) ;; join(xs, sep)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_str_join) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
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
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA138) (i32.const 3)) ;; xor
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 7) (local.get $a0) (local.get $a1) (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA150) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA180) (i32.const 5))) ;; eq / is_eq
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 10) (local.get $a0) (local.get $a1) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1F8) (i32.const 6)) ;; to_u32
          (then (return (call $lw_expr (local.get $args_head) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA438) (i32.const 4)) ;; pick(..., b, t, f)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (local.get $is_tail)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (local.get $is_tail)))
            (return (call $ir_new (i32.const 7) (local.get $a0) (local.get $a1) (local.get $a2) (i32.const 0)))))
      )
    )

    ;; --- Maybe.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A2F8) (i32.const 6))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 6)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 6)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA300) (i32.const 7)) ;; default(..., m, def)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 7)
                  (call $ir_new (i32.const 5) (i32.const 10)
                    (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 1) (i32.const 6) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                  (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                  (local.get $a1) (i32.const 0))
                (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA468) (i32.const 7)) ;; is_some
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (local.get $a0) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (i32.const 6) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA470) (i32.const 7)) ;; is_none
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (local.get $a0) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4)) ;; Maybe.show(..., f, m)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0))) ;; f
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0))) ;; m
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a1)
                (call $ir_new (i32.const 7)
                  (call $ir_new (i32.const 5) (i32.const 10)
                    (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 1) (i32.const 6) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                  (call $ir_new (i32.const 5) (i32.const 40)
                    (call $lw_str_lit (i32.const 0xA560) (i32.const 5)) ;; "Some("
                    (call $ir_new (i32.const 5) (i32.const 40)
                      (call $ir_new (i32.const 9) (local.get $a0)
                        (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                        (i32.const 1) (i32.const 0))
                      (call $lw_str_lit (i32.const 0xA3E0) (i32.const 1)) (i32.const 0))
                    (i32.const 0))
                  (call $lw_str_lit (i32.const 0xA040) (i32.const 4)) (i32.const 0)) ;; "None"
                (i32.const 0)))))))

    ;; --- Result.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A460) (i32.const 7))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 7)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 7)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA478) (i32.const 7)) ;; is_done
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (local.get $a0) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (i32.const 17) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA480) (i32.const 7)) ;; is_fail
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (local.get $a0) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (i32.const 16) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA300) (i32.const 7)) ;; default(..., r, def)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 7)
                  (call $ir_new (i32.const 5) (i32.const 10)
                    (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 1) (i32.const 17) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                  (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                  (local.get $a1) (i32.const 0))
                (i32.const 0)))))))

    ;; --- Pair.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A440) (i32.const 5))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 5)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 5)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA448) (i32.const 3)) ;; fst
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 11) (local.get $a0) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA450) (i32.const 3)) ;; snd
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 11) (local.get $a0) (i32.const 1) (i32.const 0) (i32.const 0)))))))

    ;; --- Cmp.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A458) (i32.const 4))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 4)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 4)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA180) (i32.const 5)) ;; is_eq(c)
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (local.get $a0) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (i32.const 14) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA190) (i32.const 5)) ;; is_lt(c)
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (local.get $a0) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (i32.const 13) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1A0) (i32.const 5)) ;; is_gt(c)
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (local.get $a0) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (i32.const 15) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))))

    ;; --- List.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A488) (i32.const 5))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 5)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 5)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4A8) (i32.const 6)) ;; length(..., xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_len) (local.get $a0) (i32.const 1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA490) (i32.const 8)) ;; is_empty(..., xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (local.get $a0) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA498) (i32.const 4)) ;; head(..., xs) -> Maybe
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 7)
                  (call $ir_new (i32.const 5) (i32.const 10)
                    (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 1) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                  (call $ir_new (i32.const 10) (i32.const 6)
                    (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                    (i32.const 1) (i32.const 0))
                  (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4A0) (i32.const 4)) ;; tail(..., xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $a0)
                (call $ir_new (i32.const 7)
                  (call $ir_new (i32.const 5) (i32.const 10)
                    (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 1) (i32.const 3) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                  (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
                  (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4D0) (i32.const 6))  ;; concat
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA280) (i32.const 6))) ;; append
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_cat) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4E0) (i32.const 3)) ;; map(..., f, xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_map) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4E8) (i32.const 5)) ;; foldl(..., f, xs, acc)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (local.get $a1))
            (call $ir_set_next (local.get $a1) (local.get $a2))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_foldl) (local.get $a0) (i32.const 3) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA530) (i32.const 5)) ;; foldr(..., f, xs, acc)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (local.get $a1))
            (call $ir_set_next (local.get $a1) (local.get $a2))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_foldr) (local.get $a0) (i32.const 3) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4F0) (i32.const 6)) ;; filter(..., p, xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_filt) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA238) (i32.const 3)) ;; get(..., xs, idx)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_get) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA240) (i32.const 3)) ;; set(..., xs, idx, val)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (local.get $a1))
            (call $ir_set_next (local.get $a1) (local.get $a2))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_set) (local.get $a0) (i32.const 3) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4D8) (i32.const 7)) ;; reverse(..., xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_rev) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA538) (i32.const 3)) ;; any(..., p, xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_any) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA540) (i32.const 3)) ;; all(..., p, xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_all) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA548) (i32.const 4)) ;; find(..., p, xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_find) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA558) (i32.const 3)) ;; zip(..., xs, ys)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_zip) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4)) ;; List.show(..., f, xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0))) ;; f
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0))) ;; xs
            (local.set $val_ir (call $ir_new (i32.const 8) (call $lw_get_rt_list_map) (local.get $a0) (i32.const 2) (i32.const 0)))
            (call $ir_set_next (local.get $val_ir) (call $lw_str_lit (i32.const 0xA3D8) (i32.const 2))) ;; ", "
            (return
              (call $ir_new (i32.const 5) (i32.const 40)
                (call $lw_str_lit (i32.const 0xA518) (i32.const 1)) ;; "["
                (call $ir_new (i32.const 5) (i32.const 40)
                  (call $ir_new (i32.const 8) (call $lw_get_rt_str_join) (local.get $val_ir) (i32.const 2) (i32.const 0))
                  (call $lw_str_lit (i32.const 0xA520) (i32.const 1)) (i32.const 0))
                (i32.const 0)))))))

    ;; --- Char.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A0B8) (i32.const 5))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 5)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 5)))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA150) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA180) (i32.const 5))) ;; eq / is_eq
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_new (i32.const 5) (i32.const 10) (local.get $a0) (local.get $a1) (i32.const 0)))))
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
        ;; Unboxed Nat: Zero{} -> val == 0; Succ{p} -> val >= 1, match p against val - 1
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA3E8) (i32.const 4)) ;; Zero
          (then
            (local.set $cond (call $ir_new (i32.const 5) (i32.const 10) (local.get $val_ir) (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (local.set $then_ir (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))
            (global.set $lw_scope_len (local.get $saved_scope))
            (return (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)))))
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA3F0) (i32.const 4)) ;; Succ{p}
          (then
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cond
              (call $ir_new (i32.const 5) (i32.const 15) ;; ge_u 1
                (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (local.set $sub_val
              (call $ir_new (i32.const 5) (i32.const 1) ;; sub 1
                (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (local.set $fields (call $lw_ast_b (local.get $pat)))
            (if (i32.ne (local.get $fields) (i32.const 0))
              (then
                (local.set $then_ir
                  (call $lw_match_pat (local.get $fields) (local.get $sub_val)
                    (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail))))
              (else
                (local.set $then_ir (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))
            (global.set $lw_scope_len (local.get $saved_scope))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir)
                (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)) (i32.const 0)))))
        ;; Unboxed Char: Chr{c} -> match c against val
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA3F8) (i32.const 3)) ;; Chr
          (then
            (local.set $fields (call $lw_ast_b (local.get $pat)))
            (if (i32.ne (local.get $fields) (i32.const 0))
              (then
                (return
                  (call $lw_match_pat (local.get $fields) (local.get $val_ir)
                    (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))
            (return (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))
        ;; Flat Array tree view: ALeaf{v} -> arr_len(a) == 1, v = arr_get(a, 0)
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA4F8) (i32.const 5)) ;; ALeaf
          (then
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cond
              (call $ir_new (i32.const 5) (i32.const 10)
                (call $ir_new (i32.const 6) (i32.const 13) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (local.set $sub_val
              (call $ir_new (i32.const 17)
                (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0)))
            (local.set $fields (call $lw_ast_b (local.get $pat)))
            (if (i32.ne (local.get $fields) (i32.const 0))
              (then
                (local.set $then_ir
                  (call $lw_match_pat (local.get $fields) (local.get $sub_val)
                    (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail))))
              (else
                (local.set $then_ir (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))
            (global.set $lw_scope_len (local.get $saved_scope))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir)
                (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)) (i32.const 0)))))
        ;; Flat Array tree view: ANode{xs, ys} -> arr_len(a) > 1, xs = slice(a, 0, len>>1), ys = slice(a, len>>1, len)
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA500) (i32.const 5)) ;; ANode
          (then
            (local.set $tmp (call $lw_alloc_local))
            (local.set $uncons_tmp (call $lw_alloc_local)) ;; len >> 1
            (local.set $cond
              (call $ir_new (i32.const 5) (i32.const 14) ;; gt_u 1
                (call $ir_new (i32.const 6) (i32.const 13) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (local.set $fields (call $lw_ast_b (local.get $pat)))
            ;; Bind xs = slice(tmp, 0, mid), ys = slice(tmp, mid, len) via Pair{xs, ys} tmp!
            (local.set $sub_val
              (call $ir_new (i32.const 19)
                (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 2) (local.get $uncons_tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
            (call $ir_set_next (local.get $sub_val)
              (call $ir_new (i32.const 19)
                (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 2) (local.get $uncons_tmp) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 6) (i32.const 13) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
                (i32.const 0)))
            (local.set $lidx (call $lw_alloc_local)) ;; synthetic pair holding (xs, ys)
            (local.set $then_ir
              (call $ir_new (i32.const 3) (local.get $uncons_tmp)
                (call $ir_new (i32.const 5) (i32.const 9)
                  (call $ir_new (i32.const 6) (i32.const 13) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0))
                  (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                (call $ir_new (i32.const 3) (local.get $lidx)
                  (call $ir_new (i32.const 10) (i32.const 4) (local.get $sub_val) (i32.const 2) (i32.const 0))
                  (call $lw_match_fields (local.get $fields) (local.get $lidx) (i32.const 0)
                    (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail))
                  (i32.const 0))
                (i32.const 0)))
            (global.set $lw_scope_len (local.get $saved_scope))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir)
                (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)) (i32.const 0)))))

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

    ;; P_PAIR (55): a=fst, b=snd (uses $LW_CONT_BASE stack for arbitrary tuple/ctor nesting!)
    (if (i32.eq (local.get $ptag) (i32.const 55))
      (then
        (local.set $tmp (call $lw_alloc_local))
        (local.set $fidx (global.get $lw_cont_sp))
        (local.set $cur_pat (i32.add (global.get $LW_CONT_BASE) (i32.shl (local.get $fidx) (i32.const 4))))
        (i32.store          (local.get $cur_pat) (local.get $cont_kind))
        (i32.store offset=4 (local.get $cur_pat) (local.get $arg1))
        (i32.store offset=8 (local.get $cur_pat) (local.get $arg2))
        (i32.store offset=12 (local.get $cur_pat) (local.get $arg3))
        (global.set $lw_cont_sp (i32.add (local.get $fidx) (i32.const 1)))
        (local.set $then_ir
          (call $lw_match_pat (call $lw_ast_a (local.get $pat))
            (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (i32.const 2) ;; cont_kind=2: match second pair element & pop outer cont
            (call $lw_ast_b (local.get $pat)) (local.get $tmp)
            (i32.const 0) (local.get $else_ir) (local.get $is_tail)))
        (global.set $lw_cont_sp (local.get $fidx))
        (global.set $lw_scope_len (local.get $saved_scope))
        (return (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir) (local.get $then_ir) (i32.const 0)))))

    ;; P_STR (58): a=sym (exact string match via SNil/SCon uncons chain)
    (if (i32.eq (local.get $ptag) (i32.const 58))
      (then
        (local.set $sym (call $lw_ast_a (local.get $pat)))
        (local.set $then_ir
          (call $lw_match_str_at
            (call $sym_ptr (local.get $sym))
            (call $sym_len (local.get $sym))
            (i32.const 0)
            (local.get $val_ir)
            (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3)
            (local.get $else_ir) (local.get $is_tail)))
        (global.set $lw_scope_len (local.get $saved_scope))
        (return (local.get $then_ir))))

    ;; Fallback: treat as wildcard
    (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail))
  )

  ;; Match UTF-8 byte sequence sptr[idx..slen) against val_ir via IR_STR_UNCONS
  (func $lw_match_str_at
    (param $sptr i32) (param $slen i32) (param $idx i32) (param $val_ir i32)
    (param $cont_kind i32) (param $arg1 i32) (param $arg2 i32) (param $arg3 i32)
    (param $else_ir i32) (param $is_tail i32) (result i32)
    (local $tmp i32)
    (local $uncons i32)
    (local $cond i32)
    (local $ch i32)
    (local $then_ir i32)
    (local.set $tmp (call $lw_alloc_local))
    (local.set $uncons (call $ir_new (i32.const 21) (local.get $val_ir) (i32.const 0) (i32.const 0) (i32.const 0)))
    (if (i32.ge_u (local.get $idx) (local.get $slen))
      (then
        ;; End of string: expect SNil (tag 10)
        (local.set $cond
          (call $ir_new (i32.const 5) (i32.const 10)
            (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_new (i32.const 1) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
        (local.set $then_ir
          (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))
        (return
          (call $ir_new (i32.const 3) (local.get $tmp) (local.get $uncons)
            (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)) (i32.const 0)))))
    ;; Expect SCon (tag 11) with head == sptr[idx]
    (local.set $ch (i32.load8_u (i32.add (local.get $sptr) (local.get $idx))))
    (local.set $cond
      (call $ir_new (i32.const 5) (i32.const 16) ;; log_and
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (i32.const 11) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_new (i32.const 5) (i32.const 10)
          (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_new (i32.const 1) (local.get $ch) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (i32.const 0)))
    (local.set $then_ir
      (call $lw_match_str_at
        (local.get $sptr) (local.get $slen) (i32.add (local.get $idx) (i32.const 1))
        (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
        (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))
    (call $ir_new (i32.const 3) (local.get $tmp) (local.get $uncons)
      (call $ir_new (i32.const 7) (local.get $cond) (local.get $then_ir) (local.get $else_ir) (i32.const 0)) (i32.const 0))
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
    ;; cont_kind == 2: match snd of pair & continue with popped outer cont from $LW_CONT_BASE
    (local.set $foff (i32.add (global.get $LW_CONT_BASE) (i32.shl (i32.sub (global.get $lw_cont_sp) (i32.const 1)) (i32.const 4))))
    (global.set $lw_cont_sp (i32.sub (global.get $lw_cont_sp) (i32.const 1)))
    (local.set $nxt_pat
      (call $lw_match_pat (local.get $arg1)
        (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $arg2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
        (i32.load          (local.get $foff))
        (i32.load offset=4 (local.get $foff))
        (i32.load offset=8 (local.get $foff))
        (i32.load offset=12 (local.get $foff))
        (local.get $else_ir) (local.get $is_tail)))
    (global.set $lw_cont_sp (i32.add (global.get $lw_cont_sp) (i32.const 1)))
    (local.get $nxt_pat)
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
    ;; kind 3 = return
    (if (i32.eq (local.get $kind) (i32.const 3))
      (then
        (if (i32.eq (global.get $lw_do_monad) (i32.const 1)) ;; Result -> Done{v} (tag 17)
          (then
            (return (call $ir_new (i32.const 10) (i32.const 17) (call $lw_expr (local.get $val) (i32.const 0)) (i32.const 1) (i32.const 0)))))
        (if (i32.eq (global.get $lw_do_monad) (i32.const 2)) ;; Maybe -> Some{v} (tag 6)
          (then
            (return (call $ir_new (i32.const 10) (i32.const 6) (call $lw_expr (local.get $val) (i32.const 0)) (i32.const 1) (i32.const 0)))))
        (return (call $lw_expr (local.get $val) (local.get $is_tail)))))
    ;; last stmt with kind 0 = expr
    (if (i32.and (i32.eqz (local.get $kind)) (i32.eqz (local.get $nxt)))
      (then (return (call $lw_expr (local.get $val) (local.get $is_tail)))))
    ;; kind 0 = expr followed by more stmts
    (if (i32.eqz (local.get $kind))
      (then
        (local.set $val_ir (call $lw_expr (local.get $val) (i32.const 0)))
        (local.set $rest_ir (call $lw_do_stmts (local.get $nxt) (local.get $is_tail)))
        (return (call $ir_new (i32.const 4) (local.get $val_ir) (local.get $rest_ir) (i32.const 0) (i32.const 0)))))
    ;; kind 2 = bind (pat <- val) in Result/Maybe monad: unwrap Done(17)/Some(6) or short-circuit!
    (local.set $val_ir (call $lw_expr (local.get $val) (i32.const 0)))
    (if (i32.and (i32.eq (local.get $kind) (i32.const 2)) (i32.ne (global.get $lw_do_monad) (i32.const 0)))
      (then
        (local.set $saved_scope (call $lw_alloc_local)) ;; tmp holding Result/Maybe
        (local.set $rest_ir
          (call $lw_do_bind_stmt (local.get $pat)
            (call $ir_new (i32.const 11)
              (call $ir_new (i32.const 2) (local.get $saved_scope) (i32.const 0) (i32.const 0) (i32.const 0))
              (i32.const 0) (i32.const 0) (i32.const 0))
            (local.get $nxt) (local.get $is_tail)))
        (return
          (call $ir_new (i32.const 3) (local.get $saved_scope) (local.get $val_ir)
            (call $ir_new (i32.const 7)
              (call $ir_new (i32.const 5) (i32.const 10)
                (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $saved_scope) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                (call $ir_new (i32.const 1)
                  (select (i32.const 17) (i32.const 6) (i32.eq (global.get $lw_do_monad) (i32.const 1)))
                  (i32.const 0) (i32.const 0) (i32.const 0))
                (i32.const 0))
              (local.get $rest_ir)
              (call $ir_new (i32.const 2) (local.get $saved_scope) (i32.const 0) (i32.const 0) (i32.const 0))
              (i32.const 0))
            (i32.const 0)))))
    ;; kind 1 = let, or IO bind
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
    ;; Reset capture count for this depth (sp + 1)
    (i32.store (i32.add (i32.const 0x00C93F00) (i32.shl (global.get $lw_saved_sp) (i32.const 2))) (i32.const 0))

    ;; Enter lambda scope: parent = enclosing scope, local 0 = $env
    (global.set $lw_parent_base (global.get $lw_scope_base))
    (global.set $lw_parent_end  (global.get $lw_scope_len))
    (global.set $lw_scope_base  (global.get $lw_scope_len))
    (global.set $lw_nlocals     (i32.const 1)) ;; local 0 = $env

    ;; Uniform 1-arg currying: bind at most 1 param; if more params exist, body is nested $lw_lambda!
    (local.set $p (local.get $params_head))
    (local.set $arity (i32.const 1))
    (if (i32.ne (local.get $p) (i32.const 0))
      (then
        (local.set $lidx (call $lw_alloc_local))
        (call $lw_scope_push (call $lw_ast_a (local.get $p)) (local.get $lidx))
        (local.set $arity (i32.const 2))
        (if (i32.ne (call $lw_ast_next (local.get $p)) (i32.const 0))
          (then (local.set $body_ir (call $lw_lambda (call $lw_ast_next (local.get $p)) (local.get $body_ast))))
          (else (local.set $body_ir (call $lw_expr (local.get $body_ast) (i32.const 1))))))
      (else
        (local.set $body_ir (call $lw_expr (local.get $body_ast) (i32.const 1)))))

    ;; Register lifted closure function & table entry
    (local.set $cbase (i32.add (global.get $LW_CAPS_BASE) (i32.shl (global.get $lw_saved_sp) (i32.const 10))))
    (local.set $ncaps (i32.load (i32.add (i32.const 0x00C93F00) (i32.shl (global.get $lw_saved_sp) (i32.const 2)))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (local.get $arity) (i32.const 5)))
    (local.set $tidx (global.get $ir_table_cnt))
    (global.set $ir_table_cnt (i32.add (local.get $tidx) (i32.const 1)))
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8  (local.get $off) (global.get $lw_nlocals))
    (i32.store offset=12 (local.get $off) (local.get $body_ir))
    (i32.store offset=20 (local.get $off) (local.get $tidx))
    (i32.store offset=24 (local.get $off) (local.get $ncaps))

    ;; Restore enclosing state
    (global.set $lw_saved_sp (local.get $sp))
    (global.set $lw_nlocals     (i32.load          (local.get $save_off)))
    (global.set $lw_scope_base  (i32.load offset=4 (local.get $save_off)))
    (global.set $lw_scope_len   (i32.load offset=8 (local.get $save_off)))
    (global.set $lw_parent_base (i32.load offset=12 (local.get $save_off)))
    (global.set $lw_parent_end  (i32.load offset=16 (local.get $save_off)))
    (global.set $lw_caps_base   (i32.load offset=20 (local.get $save_off)))

    ;; Build capture value IR list (src_kind=0 -> IR_LOCAL_GET, src_kind=1 -> IR_FIELD(local 0, idx))
    (local.set $i (i32.const 0))
    (block $c_done
      (loop $c_lp
        (br_if $c_done (i32.ge_u (local.get $i) (local.get $ncaps)))
        (local.set $off (i32.add (local.get $cbase) (i32.shl (local.get $i) (i32.const 4))))
        (if (i32.eqz (i32.load offset=4 (local.get $off)))
          (then
            (local.set $cap_ir (call $ir_new (i32.const 2) (i32.load offset=8 (local.get $off)) (i32.const 0) (i32.const 0) (i32.const 0))))
          (else
            (local.set $cap_ir
              (call $ir_new (i32.const 11)
                (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                (i32.load offset=8 (local.get $off)) (i32.const 0) (i32.const 0)))))
        (if (i32.eqz (local.get $caps_head))
          (then (local.set $caps_head (local.get $cap_ir)))
          (else (call $ir_set_next (local.get $caps_tail) (local.get $cap_ir))))
        (local.set $caps_tail (local.get $cap_ir))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $c_lp)
      )
    )
    (call $ir_new (i32.const 14) (local.get $tidx) (local.get $caps_head) (local.get $ncaps) (i32.const 0))
  )

  ;; Uniform 1-arg curried closure wrapper for top-level fn `fid` with `ncaps` already-supplied args
  (func $lw_curry_fn (param $fid i32) (param $cap_args i32) (param $ncaps i32) (result i32)
    (local $fn_arity i32)
    (local $rem i32)
    (local $wfid i32)
    (local $tidx i32)
    (local $i i32)
    (local $args_head i32)
    (local $args_tail i32)
    (local $node i32)
    (local $body i32)
    (local $off i32)
    (local.set $fn_arity (i32.load offset=4 (call $ir_fn_off (local.get $fid))))
    (local.set $rem (i32.sub (local.get $fn_arity) (local.get $ncaps)))
    ;; 0-arg wrapper (only if fn_arity == 0)
    (if (i32.le_s (local.get $rem) (i32.const 0))
      (then
        (local.set $wfid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 5)))
        (local.set $tidx (global.get $ir_table_cnt))
        (global.set $ir_table_cnt (i32.add (local.get $tidx) (i32.const 1)))
        (local.set $body (call $ir_new (i32.const 8) (local.get $fid) (i32.const 0) (i32.const 0) (i32.const 1)))
        (local.set $off (call $ir_fn_off (local.get $wfid)))
        (i32.store offset=8  (local.get $off) (i32.const 1))
        (i32.store offset=12 (local.get $off) (local.get $body))
        (i32.store offset=20 (local.get $off) (local.get $tidx))
        (return (call $ir_new (i32.const 14) (local.get $tidx) (i32.const 0) (i32.const 0) (i32.const 0)))))
    ;; Build [env.0, ..., env.(ncaps-1), local.1]
    (local.set $i (i32.const 0))
    (block $d1
      (loop $l1
        (br_if $d1 (i32.ge_u (local.get $i) (local.get $ncaps)))
        (local.set $node
          (call $ir_new (i32.const 11)
            (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
            (local.get $i) (i32.const 0) (i32.const 0)))
        (if (i32.eqz (local.get $args_head))
          (then (local.set $args_head (local.get $node)))
          (else (call $ir_set_next (local.get $args_tail) (local.get $node))))
        (local.set $args_tail (local.get $node))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $l1)
      )
    )
    (local.set $node (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)))
    (if (i32.eqz (local.get $args_head))
      (then (local.set $args_head (local.get $node)))
      (else (call $ir_set_next (local.get $args_tail) (local.get $node))))
    ;; If rem == 1: call fid directly; else return next curried closure!
    (if (i32.eq (local.get $rem) (i32.const 1))
      (then (local.set $body (call $ir_new (i32.const 8) (local.get $fid) (local.get $args_head) (local.get $fn_arity) (i32.const 1))))
      (else (local.set $body (call $lw_curry_fn (local.get $fid) (local.get $args_head) (i32.add (local.get $ncaps) (i32.const 1))))))
    (local.set $wfid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 5))) ;; (env, arg1)
    (local.set $tidx (global.get $ir_table_cnt))
    (global.set $ir_table_cnt (i32.add (local.get $tidx) (i32.const 1)))
    (local.set $off (call $ir_fn_off (local.get $wfid)))
    (i32.store offset=8  (local.get $off) (i32.const 2))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (i32.store offset=20 (local.get $off) (local.get $tidx))
    (i32.store offset=24 (local.get $off) (local.get $ncaps))
    (call $ir_new (i32.const 14) (local.get $tidx) (local.get $cap_args) (local.get $ncaps) (i32.const 0))
  )

  ;; Apply linked IR args_ir one-by-one to a curried closure via 1-arg IR_CALL_CLOS
  (func $lw_apply_clos (param $clos_ir i32) (param $args_ir i32) (param $argc i32) (param $is_tail i32) (result i32)
    (local $cur i32)
    (local $nxt i32)
    (local $res i32)
    (if (i32.eqz (local.get $argc))
      (then (return (call $ir_new (i32.const 9) (local.get $clos_ir) (i32.const 0) (i32.const 0) (local.get $is_tail)))))
    (local.set $res (local.get $clos_ir))
    (local.set $cur (local.get $args_ir))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (local.set $nxt (i32.load offset=20 (call $ir_off (local.get $cur))))
        (call $ir_set_next (local.get $cur) (i32.const 0))
        (local.set $res
          (call $ir_new (i32.const 9) (local.get $res) (local.get $cur) (i32.const 1)
            (select (local.get $is_tail) (i32.const 0) (i32.eqz (local.get $nxt)))))
        (local.set $cur (local.get $nxt))
        (br $lp)
      )
    )
    (local.get $res)
  )

  ;; Check if sym is a declared D_TYPE (for runtime type erasure in E_APP)
  (func $lw_is_type_sym (param $sym i32) (result i32)
    (local $d i32)
    (local.set $d (global.get $lw_decls))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $d)))
        (if (i32.and (i32.eq (call $lw_ast_tag (local.get $d)) (i32.const 2))
                     (i32.eq (call $lw_ast_a (local.get $d)) (local.get $sym)))
          (then (return (i32.const 1))))
        (local.set $d (call $lw_ast_next (local.get $d)))
        (br $lp)
      )
    )
    (i32.const 0)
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
        ;; 2. Enclosing scopes (arbitrary-depth closure capture!)
        (if (i32.gt_s (global.get $lw_saved_sp) (i32.const 0))
          (then
            (local.set $i (call $lw_capture_var (local.get $a) (global.get $lw_saved_sp)))
            (if (i32.ge_s (local.get $i) (i32.const 0))
              (then
                (return
                  (call $ir_new (i32.const 11)
                    (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                    (local.get $i) (i32.const 0) (i32.const 0)))))))
        ;; 3. Top-level function: if 0-arg def, call directly; else wrap as 1-arg curried closure
        (local.set $fid (call $lw_find_fn (local.get $a)))
        (if (i32.ge_s (local.get $fid) (i32.const 0))
          (then
            (if (i32.eqz (i32.load offset=4 (call $ir_fn_off (local.get $fid))))
              (then (return (call $ir_new (i32.const 8) (local.get $fid) (i32.const 0) (i32.const 0) (local.get $is_tail)))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))
        ;; 4. Builtin function used as first-class value (e.g. F32.show, U32.show, U32.add)
        (if (call $lw_sym_has_prefix (local.get $a) (i32.const 0x0000A088) (i32.const 4)) ;; F32.*
          (then
            (if (call $lw_slice_eq (i32.add (call $sym_ptr (local.get $a)) (i32.const 4)) (i32.sub (call $sym_len (local.get $a)) (i32.const 4)) (i32.const 0xA1D0) (i32.const 4))
              (then (return (call $lw_curry_fn (call $lw_get_rt_f32_show) (i32.const 0) (i32.const 0)))))))
        (if (call $lw_sym_has_prefix (local.get $a) (i32.const 0x0000A080) (i32.const 4)) ;; U32.*
          (then
            (if (call $lw_slice_eq (i32.add (call $sym_ptr (local.get $a)) (i32.const 4)) (i32.sub (call $sym_len (local.get $a)) (i32.const 4)) (i32.const 0xA1D0) (i32.const 4)) ;; U32.show
              (then
                (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 5)))
                (local.set $tmp (global.get $ir_table_cnt))
                (global.set $ir_table_cnt (i32.add (local.get $tmp) (i32.const 1)))
                (local.set $cur (call $ir_fn_off (local.get $fid)))
                (i32.store offset=8 (local.get $cur) (i32.const 2))
                (i32.store offset=12 (local.get $cur) (call $ir_new (i32.const 6) (i32.const 9) (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0)))
                (i32.store offset=20 (local.get $cur) (local.get $tmp))
                (return (call $ir_new (i32.const 14) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)))))
            (if (call $lw_slice_eq (i32.add (call $sym_ptr (local.get $a)) (i32.const 4)) (i32.sub (call $sym_len (local.get $a)) (i32.const 4)) (i32.const 0xA100) (i32.const 3)) ;; U32.add
              (then
                (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
                (local.set $cur (call $ir_fn_off (local.get $fid)))
                (i32.store offset=8 (local.get $cur) (i32.const 2))
                (i32.store offset=12 (local.get $cur)
                  (call $ir_new (i32.const 5) (i32.const 0)
                    (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
                (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))))
        ;; 5. Special constants False/True/Unit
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
            ;; 2. Local variable (or captured outer variable) shadows top-level fn?
            (local.set $lidx (call $lw_scope_find (local.get $i) (global.get $lw_scope_base) (global.get $lw_scope_len)))
            (if (i32.and (i32.lt_s (local.get $lidx) (i32.const 0)) (i32.gt_s (global.get $lw_saved_sp) (i32.const 0)))
              (then (local.set $lidx (call $lw_capture_var (local.get $i) (global.get $lw_saved_sp)))))
            ;; 3. Direct call to known top-level D_DEF
            (if (i32.lt_s (local.get $lidx) (i32.const 0))
              (then
                (local.set $fid (call $lw_find_fn (local.get $i)))
                (if (i32.ge_s (local.get $fid) (i32.const 0))
                  (then
                    (local.set $args_ir (call $lw_lower_expr_list (local.get $b)))
                    (local.set $argc (call $lw_list_len (local.get $b)))
                    ;; Packed >16-arity function (flags & 8): pass all args in a single tuple ctor!
                    (if (i32.and (i32.load offset=16 (call $ir_fn_off (local.get $fid))) (i32.const 8))
                      (then
                        (return
                          (call $ir_new (i32.const 8) (local.get $fid)
                            (call $ir_new (i32.const 10) (i32.const 0) (local.get $args_ir) (local.get $argc) (i32.const 0))
                            (i32.const 1) (local.get $is_tail)))))
                    (local.set $nscruts (i32.load offset=4 (call $ir_fn_off (local.get $fid)))) ;; fn_arity
                    ;; Exact arity match
                    (if (i32.eq (local.get $argc) (local.get $nscruts))
                      (then (return (call $ir_new (i32.const 8) (local.get $fid) (local.get $args_ir) (local.get $argc) (local.get $is_tail)))))
                    ;; Partial application: argc < fn_arity -> 1-arg curried closure thunk
                    (if (i32.lt_u (local.get $argc) (local.get $nscruts))
                      (then (return (call $lw_curry_fn (local.get $fid) (local.get $args_ir) (local.get $argc)))))
                    ;; Over-application: argc > fn_arity -> call fid with first fn_arity args, then curried apply rest
                    (if (i32.eqz (local.get $nscruts))
                      (then
                        (return
                          (call $lw_apply_clos
                            (call $ir_new (i32.const 8) (local.get $fid) (i32.const 0) (i32.const 0) (i32.const 0))
                            (local.get $args_ir) (local.get $argc) (local.get $is_tail)))))
                    ;; Split args_ir at fn_arity
                    (local.set $cur (local.get $args_ir))
                    (local.set $i (i32.const 1))
                    (block $sp_done
                      (loop $sp_lp
                        (br_if $sp_done (i32.ge_u (local.get $i) (local.get $nscruts)))
                        (local.set $cur (i32.load offset=20 (call $ir_off (local.get $cur))))
                        (local.set $i (i32.add (local.get $i) (i32.const 1)))
                        (br $sp_lp)
                      )
                    )
                    (local.set $tail_ir (i32.load offset=20 (call $ir_off (local.get $cur))))
                    (call $ir_set_next (local.get $cur) (i32.const 0))
                    (return
                      (call $lw_apply_clos
                        (call $ir_new (i32.const 8) (local.get $fid) (local.get $args_ir) (local.get $nscruts) (i32.const 0))
                        (local.get $tail_ir) (i32.sub (local.get $argc) (local.get $nscruts)) (local.get $is_tail)))))
                ;; 4. Type constructor application (e.g. Choice<...>) -> erased to 0 at runtime!
                (if (call $lw_is_type_sym (local.get $i))
                  (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))))))
        ;; Indirect closure call (uniform 1-arg curried application!)
        (local.set $res (call $lw_expr (local.get $a) (i32.const 0)))
        (local.set $args_ir (call $lw_lower_expr_list (local.get $b)))
        (local.set $argc (call $lw_list_len (local.get $b)))
        (return (call $lw_apply_clos (local.get $res) (local.get $args_ir) (local.get $argc) (local.get $is_tail)))))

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
        ;; Complex pattern (P_PAIR=55 or P_CTOR=54)
        (if (i32.and (i32.ne (local.get $a) (i32.const 0))
              (i32.or (i32.eq (call $lw_ast_tag (local.get $a)) (i32.const 55))
                      (i32.eq (call $lw_ast_tag (local.get $a)) (i32.const 54))))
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
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA3E8) (i32.const 4)) ;; Zero -> 0
          (then (return (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA3F0) (i32.const 4)) ;; Succ{x} -> x + 1
          (then
            (return
              (call $ir_new (i32.const 5) (i32.const 0)
                (call $lw_expr (local.get $b) (i32.const 0))
                (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
        (if (i32.or (call $lw_sym_eq (local.get $a) (i32.const 0xA3F8) (i32.const 3)) ;; Chr{c} -> c
            (i32.or (call $lw_sym_eq (local.get $a) (i32.const 0xA380) (i32.const 3)) ;; U32{x} -> x
                    (call $lw_sym_eq (local.get $a) (i32.const 0xA388) (i32.const 3)))) ;; F32{x} -> x
          (then (return (call $lw_expr (local.get $b) (local.get $is_tail)))))
        ;; ALeaf{v} -> 1-element flat array!
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA4F8) (i32.const 5)) ;; ALeaf
          (then
            (return (call $ir_new (i32.const 15) (call $lw_expr (local.get $b) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))))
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
        ;; If inside F32 annotation or either operand is E_F32, use F32 binary ops (20..29)
        (if (i32.or (global.get $lw_in_f32)
              (i32.or (i32.eq (call $lw_ast_tag (local.get $b)) (i32.const 13))
                      (i32.eq (call $lw_ast_tag (local.get $c)) (i32.const 13))))
          (then
            (if (i32.eq (local.get $a) (i32.const 53)) (then (local.set $bop (i32.const 20)))) ;; f32 +
            (if (i32.eq (local.get $a) (i32.const 54)) (then (local.set $bop (i32.const 21)))) ;; f32 -
            (if (i32.eq (local.get $a) (i32.const 55)) (then (local.set $bop (i32.const 22)))) ;; f32 *
            (if (i32.eq (local.get $a) (i32.const 56)) (then (local.set $bop (i32.const 23)))) ;; f32 /
            (if (i32.eq (local.get $a) (i32.const 63)) (then (local.set $bop (i32.const 24)))) ;; f32 ==
            (if (i32.eq (local.get $a) (i32.const 64)) (then (local.set $bop (i32.const 25)))) ;; f32 !=
            (if (i32.eq (local.get $a) (i32.const 65)) (then (local.set $bop (i32.const 26)))) ;; f32 <
            (if (i32.eq (local.get $a) (i32.const 66)) (then (local.set $bop (i32.const 27)))) ;; f32 <=
            (if (i32.eq (local.get $a) (i32.const 67)) (then (local.set $bop (i32.const 28)))) ;; f32 >
            (if (i32.eq (local.get $a) (i32.const 68)) (then (local.set $bop (i32.const 29)))))) ;; f32 >=
        (return
          (call $ir_new (i32.const 5) (local.get $bop)
            (call $lw_expr (local.get $b) (i32.const 0))
            (call $lw_expr (local.get $c) (i32.const 0)) (i32.const 0)))))

    ;; E_UN (24): a=op_tok, b=operand
    (if (i32.eq (local.get $tag) (i32.const 24))
      (then
        (if (i32.eq (local.get $a) (i32.const 53)) ;; unary '+' -> identity
          (then (return (call $lw_expr (local.get $b) (local.get $is_tail)))))
        (local.set $uop (i32.const 0)) ;; -
        (if (i32.and (i32.eq (local.get $a) (i32.const 54))
              (i32.or (global.get $lw_in_f32) (i32.eq (call $lw_ast_tag (local.get $b)) (i32.const 13))))
          (then (local.set $uop (i32.const 3)))) ;; f32_neg
        (if (i32.eq (local.get $a) (i32.const 61)) (then (local.set $uop (i32.const 1)))) ;; ~
        (if (i32.eq (local.get $a) (i32.const 62)) (then (local.set $uop (i32.const 2)))) ;; !
        (return (call $ir_new (i32.const 6) (local.get $uop) (call $lw_expr (local.get $b) (i32.const 0)) (i32.const 0) (i32.const 0)))))

    ;; E_ANN (25): track F32 type context for float operator chains
    (if (i32.eq (local.get $tag) (i32.const 25))
      (then
        (if (i32.and (i32.ne (local.get $b) (i32.const 0))
              (i32.and (i32.eq (call $lw_ast_tag (local.get $b)) (i32.const 10))
                       (call $lw_sym_eq (call $lw_ast_a (local.get $b)) (i32.const 0xA388) (i32.const 3)))) ;; F32
          (then
            (local.set $tmp (global.get $lw_in_f32))
            (global.set $lw_in_f32 (i32.const 1))
            (local.set $res (call $lw_expr (local.get $a) (local.get $is_tail)))
            (global.set $lw_in_f32 (local.get $tmp))
            (return (local.get $res))))
        (return (call $lw_expr (local.get $a) (local.get $is_tail)))))

    ;; E_UNSAFE (37): transparent wrapper
    (if (i32.eq (local.get $tag) (i32.const 37))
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

    ;; E_ARR_NEW (30): a=elems_head, b=ty, c=len_expr, d=mode (0=list, 1=*len, 2=^depth)
    (if (i32.eq (local.get $tag) (i32.const 30))
      (then
        (if (i32.ne (local.get $c) (i32.const 0))
          (then
            (local.set $res (call $lw_expr (local.get $c) (i32.const 0)))
            (if (i32.eq (call $lw_ast_d (local.get $id)) (i32.const 2)) ;; ^depth -> 1 << depth
              (then
                (local.set $res
                  (call $ir_new (i32.const 5) (i32.const 8)
                    (call $ir_new (i32.const 1) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0))
                    (local.get $res) (i32.const 0)))))
            (return (call $ir_new (i32.const 16) (local.get $res) (call $lw_expr (local.get $a) (i32.const 0)) (i32.const 0) (i32.const 0)))))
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

    ;; E_DO (33): a=stmts_head, b=monad_ty
    (if (i32.eq (local.get $tag) (i32.const 33))
      (then
        (local.set $tmp (global.get $lw_do_monad))
        (global.set $lw_do_monad (i32.const 0))
        (if (i32.ne (local.get $b) (i32.const 0))
          (then
            (local.set $cur (local.get $b))
            (if (i32.eq (call $lw_ast_tag (local.get $cur)) (i32.const 16))
              (then (local.set $cur (call $lw_ast_a (local.get $cur)))))
            (if (i32.eq (call $lw_ast_tag (local.get $cur)) (i32.const 10))
              (then
                (if (call $lw_sym_eq (call $lw_ast_a (local.get $cur)) (i32.const 0xA400) (i32.const 6)) ;; Result
                  (then (global.set $lw_do_monad (i32.const 1))))
                (if (call $lw_sym_eq (call $lw_ast_a (local.get $cur)) (i32.const 0xA408) (i32.const 5)) ;; Maybe
                  (then (global.set $lw_do_monad (i32.const 2))))))))
        (local.set $res (call $lw_do_stmts (local.get $a) (local.get $is_tail)))
        (global.set $lw_do_monad (local.get $tmp))
        (return (local.get $res))))

    ;; Fallback: constant 0
    (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
  )

  ;; Pre-register standard constructors (Nil, Con, Cons, Pair, None, Some, Left, Right, SNil, SCon)
  (func $lw_init_builtin_ctors
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA020) (i32.const 3)) (i32.const 2) (i32.const 0) (i32.const 0)) ;; Nil
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA028) (i32.const 3)) (i32.const 3) (i32.const 2) (i32.const 0)) ;; Con
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA030) (i32.const 4)) (i32.const 3) (i32.const 2) (i32.const 0)) ;; Cons
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA038) (i32.const 4)) (i32.const 4) (i32.const 2) (i32.const 0)) ;; Pair
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA328) (i32.const 5)) (i32.const 4) (i32.const 2) (i32.const 0)) ;; Tuple
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA040) (i32.const 4)) (i32.const 5) (i32.const 0) (i32.const 0)) ;; None
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA048) (i32.const 4)) (i32.const 6) (i32.const 1) (i32.const 0)) ;; Some
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA050) (i32.const 4)) (i32.const 7) (i32.const 1) (i32.const 0)) ;; Left
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA058) (i32.const 5)) (i32.const 8) (i32.const 1) (i32.const 0)) ;; Right
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA330) (i32.const 3)) (i32.const 7) (i32.const 1) (i32.const 0)) ;; Inl
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA338) (i32.const 3)) (i32.const 8) (i32.const 1) (i32.const 0)) ;; Inr
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA060) (i32.const 4)) (i32.const 10) (i32.const 0) (i32.const 0)) ;; SNil
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA068) (i32.const 4)) (i32.const 11) (i32.const 2) (i32.const 0)) ;; SCon
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA340) (i32.const 2)) (i32.const 13) (i32.const 0) (i32.const 0)) ;; LT
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA348) (i32.const 2)) (i32.const 14) (i32.const 0) (i32.const 0)) ;; EQ
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA350) (i32.const 2)) (i32.const 15) (i32.const 0) (i32.const 0)) ;; GT
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA358) (i32.const 4)) (i32.const 16) (i32.const 1) (i32.const 0)) ;; Fail
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA360) (i32.const 4)) (i32.const 17) (i32.const 1) (i32.const 0)) ;; Done
  )

  ;; Helper: emit IR_STR for a static literal in compiler memory
  (func $lw_str_lit (param $ptr i32) (param $len i32) (result i32)
    (call $ir_new (i32.const 13) (call $lw_intern_str (call $sym_intern (local.get $ptr) (local.get $len))) (i32.const 0) (i32.const 0) (i32.const 0))
  )

  ;; Find D_TYPE AST node by type name_sym (0 if not found)
  (func $lw_find_type_decl (param $sym i32) (result i32)
    (local $d i32)
    (local.set $d (global.get $lw_decls))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $d)))
        (if (i32.and (i32.eq (call $lw_ast_tag (local.get $d)) (i32.const 2))
                     (i32.eq (call $lw_ast_a (local.get $d)) (local.get $sym)))
          (then (return (local.get $d))))
        (local.set $d (call $lw_ast_next (local.get $d)))
        (br $lp)
      )
    )
    (i32.const 0)
  )

  ;; Format user ADT value of D_TYPE `dt` up to nesting depth `depth`
  (func $lw_format_adt (param $val_ir i32) (param $dt i32) (param $depth i32) (result i32)
    (local $tmp i32)
    (local $c i32)
    (local $ctag i32)
    (local $csym i32)
    (local $f i32)
    (local $fidx i32)
    (local $s i32)
    (local $fstr i32)
    (local $chain i32)
    (if (i32.le_s (local.get $depth) (i32.const 0))
      (then (return (call $ir_new (i32.const 6) (i32.const 9) (local.get $val_ir) (i32.const 0) (i32.const 0)))))
    (local.set $tmp (call $lw_alloc_local))
    (local.set $chain (call $ir_new (i32.const 6) (i32.const 9) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0)))
    (local.set $c (call $lw_ast_c (local.get $dt)))
    (block $cdone
      (loop $clp
        (br_if $cdone (i32.eqz (local.get $c)))
        (local.set $csym (call $lw_ast_a (local.get $c)))
        (local.set $ctag (call $lw_ctor_tag (local.get $csym)))
        ;; s = ctor_name ++ "{"
        (local.set $s
          (call $ir_new (i32.const 5) (i32.const 40)
            (call $ir_new (i32.const 13) (call $lw_intern_str (local.get $csym)) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $lw_str_lit (i32.const 0xA508) (i32.const 1)) (i32.const 0)))
        (local.set $f (call $lw_ast_c (local.get $c)))
        (local.set $fidx (i32.const 0))
        (block $fdone
          (loop $flp
            (br_if $fdone (i32.eqz (local.get $f)))
            (if (i32.gt_u (local.get $fidx) (i32.const 0))
              (then
                (local.set $s
                  (call $ir_new (i32.const 5) (i32.const 40) (local.get $s) (call $lw_str_lit (i32.const 0xA3D8) (i32.const 2)) (i32.const 0)))))
            (local.set $fstr
              (call $lw_format_val_d
                (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $fidx) (i32.const 0) (i32.const 0))
                (call $lw_ast_b (local.get $f)) (i32.const 0) (i32.sub (local.get $depth) (i32.const 1))))
            (if (i32.eqz (local.get $fstr))
              (then
                (local.set $fstr
                  (call $ir_new (i32.const 6) (i32.const 9)
                    (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $fidx) (i32.const 0) (i32.const 0))
                    (i32.const 0) (i32.const 0)))))
            (local.set $s (call $ir_new (i32.const 5) (i32.const 40) (local.get $s) (local.get $fstr) (i32.const 0)))
            (local.set $fidx (i32.add (local.get $fidx) (i32.const 1)))
            (local.set $f (call $lw_ast_next (local.get $f)))
            (br $flp)
          )
        )
        (local.set $s (call $ir_new (i32.const 5) (i32.const 40) (local.get $s) (call $lw_str_lit (i32.const 0xA510) (i32.const 1)) (i32.const 0)))
        (local.set $chain
          (call $ir_new (i32.const 7)
            (call $ir_new (i32.const 5) (i32.const 10)
              (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 1) (local.get $ctag) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
            (local.get $s)
            (local.get $chain) (i32.const 0)))
        (local.set $c (call $lw_ast_next (local.get $c)))
        (br $clp)
      )
    )
    (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir) (local.get $chain) (i32.const 0))
  )

  ;; Format right-nested Pair elements: (a, (b, c)) -> "a, b, c"
  (func $lw_format_pair_elems (param $val_ir i32) (param $ty_ast i32) (param $depth i32) (result i32)
    (local $tmp i32)
    (local $f1 i32)
    (local $f2 i32)
    (local $t2 i32)
    (local.set $tmp (call $lw_alloc_local))
    (local.set $f1 (call $lw_format_val_d
      (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
      (call $lw_ast_b (local.get $ty_ast)) (i32.const 0) (local.get $depth)))
    (local.set $t2 (call $lw_ast_c (local.get $ty_ast)))
    (if (i32.and (i32.ne (local.get $t2) (i32.const 0))
          (i32.and (i32.eq (call $lw_ast_tag (local.get $t2)) (i32.const 23))
                   (i32.eq (call $lw_ast_a (local.get $t2)) (i32.const 58))))
      (then
        (local.set $f2 (call $lw_format_pair_elems
          (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
          (local.get $t2) (local.get $depth))))
      (else
        (local.set $f2 (call $lw_format_val_d
          (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
          (local.get $t2) (i32.const 0) (local.get $depth)))))
    (if (i32.or (i32.eqz (local.get $f1)) (i32.eqz (local.get $f2)))
      (then (return (i32.const 0))))
    (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir)
      (call $ir_new (i32.const 5) (i32.const 40)
        (local.get $f1)
        (call $ir_new (i32.const 5) (i32.const 40)
          (call $lw_str_lit (i32.const 0xA3D8) (i32.const 2))
          (local.get $f2) (i32.const 0))
        (i32.const 0))
      (i32.const 0))
  )

  ;; Format a value of known AST type `ty_ast` into a Bend String IR node.
  (func $lw_format_val (param $val_ir i32) (param $ty_ast i32) (param $top i32) (result i32)
    (call $lw_format_val_d (local.get $val_ir) (local.get $ty_ast) (local.get $top) (i32.const 4))
  )

  (func $lw_format_val_d (param $val_ir i32) (param $ty_ast i32) (param $top i32) (param $depth i32) (result i32)
    (local $tag i32)
    (local $sym i32)
    (local $tmp i32)
    (local $f1 i32)
    (local $f2 i32)
    (local $dt i32)
    (local $fid i32)
    (local $off i32)
    (local $prev_nl i32)
    (if (i32.eqz (local.get $ty_ast)) (then (return (i32.const 0))))
    (local.set $tag (call $lw_ast_tag (local.get $ty_ast)))
    ;; E_EQ (27): equality proof -> "{==}"
    (if (i32.eq (local.get $tag) (i32.const 27))
      (then
        (return (call $ir_new (i32.const 4) (local.get $val_ir) (call $lw_str_lit (i32.const 0xA3C0) (i32.const 4)) (i32.const 0) (i32.const 0)))))
    ;; E_BIN (23) with '&' (58) -> Pair (T1 & T2 & ...)
    (if (i32.and (i32.eq (local.get $tag) (i32.const 23)) (i32.eq (call $lw_ast_a (local.get $ty_ast)) (i32.const 58)))
      (then
        (local.set $f1 (call $lw_format_pair_elems (local.get $val_ir) (local.get $ty_ast) (local.get $depth)))
        (if (i32.ne (local.get $f1) (i32.const 0))
          (then
            (return
              (call $ir_new (i32.const 5) (i32.const 40)
                (call $lw_str_lit (i32.const 0xA3D0) (i32.const 1)) ;; "("
                (call $ir_new (i32.const 5) (i32.const 40)
                  (local.get $f1)
                  (call $lw_str_lit (i32.const 0xA3E0) (i32.const 1)) ;; ")"
                  (i32.const 0))
                (i32.const 0)))))
        (return (i32.const 0))))
    ;; E_APP (16): IO(...) -> never wrap; Equal/Eq -> "{==}"; List<..., T> -> "[...]"; User ADT<...> -> ADT
    (if (i32.eq (local.get $tag) (i32.const 16))
      (then
        (if (i32.eq (call $lw_ast_tag (call $lw_ast_a (local.get $ty_ast))) (i32.const 10))
          (then
            (local.set $sym (call $lw_ast_a (call $lw_ast_a (local.get $ty_ast))))
            (if (i32.or (call $lw_sym_eq (local.get $sym) (i32.const 0xA398) (i32.const 5))  ;; Equal
                        (call $lw_sym_eq (local.get $sym) (i32.const 0xA3A0) (i32.const 2))) ;; Eq
              (then
                (return (call $ir_new (i32.const 4) (local.get $val_ir) (call $lw_str_lit (i32.const 0xA3C0) (i32.const 4)) (i32.const 0) (i32.const 0)))))
            ;; List<..., ElemTy> -> "[" ++ join_elems(xs) ++ "]"
            (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA528) (i32.const 4)) ;; List
              (then
                (local.set $dt (call $lw_ast_b (local.get $ty_ast)))
                (local.set $tmp (call $lw_list_len (local.get $dt)))
                (if (i32.gt_u (local.get $tmp) (i32.const 0))
                  (then
                    (local.set $dt (call $lw_list_nth (local.get $dt) (i32.sub (local.get $tmp) (i32.const 1))))
                    ;; Emit tiny recursive helper f(xs=0)
                    (local.set $prev_nl (global.get $lw_nlocals))
                    (global.set $lw_nlocals (i32.const 1))
                    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
                    (local.set $f1
                      (call $lw_format_val_d
                        (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                        (local.get $dt) (i32.const 0) (i32.sub (local.get $depth) (i32.const 1))))
                    (if (i32.eqz (local.get $f1))
                      (then
                        (local.set $f1 (call $ir_new (i32.const 6) (i32.const 9)
                          (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                          (i32.const 0) (i32.const 0)))))
                    (local.set $f2
                      (call $ir_new (i32.const 7)
                        (call $ir_new (i32.const 5) (i32.const 10)
                          (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                          (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                        (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))
                        (call $ir_new (i32.const 7)
                          (call $ir_new (i32.const 5) (i32.const 10)
                            (call $ir_new (i32.const 12)
                              (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
                              (i32.const 0) (i32.const 0) (i32.const 0))
                            (call $ir_new (i32.const 1) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                          (local.get $f1)
                          (call $ir_new (i32.const 5) (i32.const 40)
                            (local.get $f1)
                            (call $ir_new (i32.const 5) (i32.const 40)
                              (call $lw_str_lit (i32.const 0xA3D8) (i32.const 2))
                              (call $ir_new (i32.const 8) (local.get $fid)
                                (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0))
                                (i32.const 1) (i32.const 0))
                              (i32.const 0))
                            (i32.const 0))
                          (i32.const 0))
                        (i32.const 0)))
                    (local.set $off (call $ir_fn_off (local.get $fid)))
                    (i32.store offset=8  (local.get $off) (global.get $lw_nlocals))
                    (i32.store offset=12 (local.get $off) (local.get $f2))
                    (global.set $lw_nlocals (local.get $prev_nl))
                    (return
                      (call $ir_new (i32.const 5) (i32.const 40)
                        (call $lw_str_lit (i32.const 0xA518) (i32.const 1)) ;; "["
                        (call $ir_new (i32.const 5) (i32.const 40)
                          (call $ir_new (i32.const 8) (local.get $fid) (local.get $val_ir) (i32.const 1) (i32.const 0))
                          (call $lw_str_lit (i32.const 0xA520) (i32.const 1)) ;; "]"
                          (i32.const 0))
                        (i32.const 0)))))))
            ;; User parameterized ADT<...>
            (local.set $dt (call $lw_find_type_decl (local.get $sym)))
            (if (i32.ne (local.get $dt) (i32.const 0))
              (then (return (call $lw_format_adt (local.get $val_ir) (local.get $dt) (local.get $depth)))))))
        (return (i32.const 0))))
    ;; E_VAR (10): Nat, Bool, Unit, String, U32, or User D_TYPE
    (if (i32.eq (local.get $tag) (i32.const 10))
      (then
        (local.set $sym (call $lw_ast_a (local.get $ty_ast)))
        ;; Nat -> U32.show(v) ++ "n"
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA368) (i32.const 3))
          (then
            (return
              (call $ir_new (i32.const 5) (i32.const 40)
                (call $ir_new (i32.const 6) (i32.const 9) (local.get $val_ir) (i32.const 0) (i32.const 0))
                (call $lw_str_lit (i32.const 0xA3A8) (i32.const 1)) (i32.const 0)))))
        ;; Bool -> Bool.show(v) ++ "{}"
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA370) (i32.const 4))
          (then
            (return
              (call $ir_new (i32.const 5) (i32.const 40)
                (call $ir_new (i32.const 6) (i32.const 10) (local.get $val_ir) (i32.const 0) (i32.const 0))
                (call $lw_str_lit (i32.const 0xA3B0) (i32.const 2)) (i32.const 0)))))
        ;; Unit -> "Unit{}"
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA018) (i32.const 4))
          (then
            (return (call $ir_new (i32.const 4) (local.get $val_ir) (call $lw_str_lit (i32.const 0xA3B8) (i32.const 6)) (i32.const 0) (i32.const 0)))))
        ;; String -> "\"" ++ v ++ "\""
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA378) (i32.const 6))
          (then
            (return
              (call $ir_new (i32.const 5) (i32.const 40)
                (call $lw_str_lit (i32.const 0xA3C8) (i32.const 1))
                (call $ir_new (i32.const 5) (i32.const 40)
                  (local.get $val_ir)
                  (call $lw_str_lit (i32.const 0xA3C8) (i32.const 1)) (i32.const 0))
                (i32.const 0)))))
        ;; U32 (only format when nested inside Pair/List/ADT, not at top-level!)
        (if (i32.and (i32.eqz (local.get $top)) (call $lw_sym_eq (local.get $sym) (i32.const 0xA380) (i32.const 3)))
          (then
            (return (call $ir_new (i32.const 6) (i32.const 9) (local.get $val_ir) (i32.const 0) (i32.const 0)))))
        ;; F32 -> F32.show(v)
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA388) (i32.const 3))
          (then
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_f32_show) (local.get $val_ir) (i32.const 1) (i32.const 0)))))
        ;; Cmp -> LT{} / EQ{} / GT{}
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA458) (i32.const 3))
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_new (i32.const 3) (local.get $tmp) (local.get $val_ir)
                (call $ir_new (i32.const 7)
                  (call $ir_new (i32.const 5) (i32.const 10)
                    (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 1) (i32.const 13) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                  (call $ir_new (i32.const 5) (i32.const 40) (call $lw_str_lit (i32.const 0xA340) (i32.const 2)) (call $lw_str_lit (i32.const 0xA3B0) (i32.const 2)) (i32.const 0))
                  (call $ir_new (i32.const 7)
                    (call $ir_new (i32.const 5) (i32.const 10)
                      (call $ir_new (i32.const 12) (call $ir_new (i32.const 2) (local.get $tmp) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 1) (i32.const 14) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                    (call $ir_new (i32.const 5) (i32.const 40) (call $lw_str_lit (i32.const 0xA348) (i32.const 2)) (call $lw_str_lit (i32.const 0xA3B0) (i32.const 2)) (i32.const 0))
                    (call $ir_new (i32.const 5) (i32.const 40) (call $lw_str_lit (i32.const 0xA350) (i32.const 2)) (call $lw_str_lit (i32.const 0xA3B0) (i32.const 2)) (i32.const 0))
                    (i32.const 0))
                  (i32.const 0))
                (i32.const 0)))))
        ;; User D_TYPE -> Ctor{f0, f1, ...}
        (local.set $dt (call $lw_find_type_decl (local.get $sym)))
        (if (i32.ne (local.get $dt) (i32.const 0))
          (then (return (call $lw_format_adt (local.get $val_ir) (local.get $dt) (local.get $depth)))))))
    (i32.const 0)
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
    (global.set $lw_rt_list_len (i32.const -1))
    (global.set $lw_rt_str_len (i32.const -1))
    (global.set $lw_rt_str_eq (i32.const -1))
    (global.set $lw_rt_str_join (i32.const -1))
    (global.set $lw_rt_list_cat (i32.const -1))
    (global.set $lw_rt_list_map (i32.const -1))
    (global.set $lw_rt_list_foldl (i32.const -1))
    (global.set $lw_rt_list_filt (i32.const -1))
    (global.set $lw_rt_list_get (i32.const -1))
    (global.set $lw_rt_list_set (i32.const -1))
    (global.set $lw_rt_list_rev (i32.const -1))
    (global.set $lw_rt_list_foldr (i32.const -1))
    (global.set $lw_rt_list_any (i32.const -1))
    (global.set $lw_rt_list_all (i32.const -1))
    (global.set $lw_rt_list_find (i32.const -1))
    (global.set $lw_rt_list_zip (i32.const -1))
    (global.set $lw_rt_f32_show (i32.const -1))
    (global.set $lw_rt_f32_frac (i32.const -1))
    (global.set $lw_decls (local.get $decls))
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
        ;; D_DEF (1) with non-zero body (skip bodyless law declarations)
        (if (i32.and (i32.eq (local.get $dtag) (i32.const 1)) (i32.ne (call $lw_ast_d (local.get $d)) (i32.const 0)))
          (then
            (local.set $arity (call $lw_list_len (call $lw_ast_b (local.get $d))))
            (if (i32.gt_u (local.get $arity) (i32.const 16))
              (then
                (local.set $fid (call $lw_add_fn (call $lw_ast_a (local.get $d)) (i32.const 1) (i32.const 8)))
                (i32.store offset=28 (call $ir_fn_off (local.get $fid)) (local.get $arity)))
              (else
                (local.set $fid (call $lw_add_fn (call $lw_ast_a (local.get $d)) (local.get $arity) (i32.const 0)))))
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
        (if (i32.and (i32.eq (call $lw_ast_tag (local.get $d)) (i32.const 1)) (i32.ne (call $lw_ast_d (local.get $d)) (i32.const 0)))
          (then
            (global.set $lw_nlocals (i32.const 0))
            (global.set $lw_scope_base (i32.const 0))
            (global.set $lw_scope_len (i32.const 0))
            (global.set $lw_parent_base (i32.const -1))
            (global.set $lw_parent_end (i32.const 0))
            (global.set $lw_caps_base (i32.const 0))
            (global.set $lw_caps_len (i32.const 0))
            (local.set $off (call $ir_fn_off (local.get $fid)))
            (local.set $arity (i32.const 0))
            (if (i32.and (i32.load offset=16 (local.get $off)) (i32.const 8))
              (then
                ;; Packed >16-arity fn: local 0 = tuple, locals 1..true_arity = unpacked params
                (drop (call $lw_alloc_local))
                (local.set $arity (i32.load offset=28 (local.get $off)))))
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
            (if (i32.eq (local.get $fid) (global.get $ir_main_fn))
              (then
                (local.set $body_ir (call $lw_expr (call $lw_ast_d (local.get $d)) (i32.const 0)))
                (local.set $tag (call $lw_format_val (local.get $body_ir) (call $lw_ast_c (local.get $d)) (i32.const 1)))
                (if (i32.ne (local.get $tag) (i32.const 0))
                  (then
                    (local.set $body_ir
                      (call $ir_new (i32.const 4)
                        (call $ir_new (i32.const 6) (i32.const 12) (local.get $tag) (i32.const 0) (i32.const 0))
                        (call $ir_new (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                        (i32.const 0) (i32.const 0))))))
              (else
                (local.set $body_ir (call $lw_expr (call $lw_ast_d (local.get $d)) (i32.const 1)))))
            ;; If packed >16-arity, prepend unpacking local 1..arity = IR_FIELD(local 0, i)
            (if (i32.gt_u (local.get $arity) (i32.const 0))
              (then
                (local.set $lidx (local.get $arity))
                (block $up_done
                  (loop $up_lp
                    (br_if $up_done (i32.le_s (local.get $lidx) (i32.const 0)))
                    (local.set $lidx (i32.sub (local.get $lidx) (i32.const 1)))
                    (local.set $body_ir
                      (call $ir_new (i32.const 3)
                        (i32.add (local.get $lidx) (i32.const 1))
                        (call $ir_new (i32.const 11)
                          (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0))
                          (local.get $lidx) (i32.const 0) (i32.const 0))
                        (local.get $body_ir) (i32.const 0)))
                    (br $up_lp)
                  )
                )))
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
