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
  (global $ir_next_tag      (mut i32) (i32.const 24))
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
  ;; Wave C W3 additional Base strings (0x0000A5A0..)
  (data (i32.const 0x0000A5A0) "pow")           ;; 0xA5A0 len 3
  (data (i32.const 0x0000A5A8) "log2")          ;; 0xA5A8 len 4
  (data (i32.const 0x0000A5B0) "popcount")      ;; 0xA5B0 len 8
  (data (i32.const 0x0000A5B8) "ctz")           ;; 0xA5B8 len 3
  (data (i32.const 0x0000A5C0) "clamp")         ;; 0xA5C0 len 5
  (data (i32.const 0x0000A5C8) "divmod")        ;; 0xA5C8 len 6
  (data (i32.const 0x0000A5D0) "full_add")      ;; 0xA5D0 len 8
  (data (i32.const 0x0000A5D8) "fork")          ;; 0xA5D8 len 4
  (data (i32.const 0x0000A5E0) "atomic.")       ;; 0xA5E0 len 7
  (data (i32.const 0x0000A5E8) "exch")          ;; 0xA5E8 len 4
  (data (i32.const 0x0000A5F0) "cas")           ;; 0xA5F0 len 3
  (data (i32.const 0x0000A5F8) "write")         ;; 0xA5F8 len 5
  (data (i32.const 0x0000A600) "WNil")          ;; 0xA600 len 4
  (data (i32.const 0x0000A608) "WCon")          ;; 0xA608 len 4
  (data (i32.const 0x0000A610) "Bit.")          ;; 0xA610 len 4
  (data (i32.const 0x0000A618) "Word.")         ;; 0xA618 len 5
  (data (i32.const 0x0000A620) "die")           ;; 0xA620 len 3
  ;; Batch 2/3 Base strings (0x0000A628..)
  (data (i32.const 0x0000A628) "last")          ;; 0xA628 len 4
  (data (i32.const 0x0000A630) "take")          ;; 0xA630 len 4
  (data (i32.const 0x0000A638) "drop")          ;; 0xA638 len 4
  (data (i32.const 0x0000A640) "range")         ;; 0xA640 len 5
  (data (i32.const 0x0000A648) "replicate")     ;; 0xA648 len 9
  (data (i32.const 0x0000A658) "sort")          ;; 0xA658 len 4
  (data (i32.const 0x0000A660) "for_each")      ;; 0xA660 len 8
  (data (i32.const 0x0000A668) "starts_with")   ;; 0xA668 len 11
  (data (i32.const 0x0000A678) "ends_with")     ;; 0xA678 len 9
  (data (i32.const 0x0000A688) "order")         ;; 0xA688 len 5
  (data (i32.const 0x0000A690) "split")         ;; 0xA690 len 5
  (data (i32.const 0x0000A698) "lines")         ;; 0xA698 len 5
  (data (i32.const 0x0000A6A0) "repeat")        ;; 0xA6A0 len 6
  (data (i32.const 0x0000A6A8) "trim")          ;; 0xA6A8 len 4
  (data (i32.const 0x0000A6B0) "trim_start")    ;; 0xA6B0 len 10
  (data (i32.const 0x0000A6C0) "trim_end")      ;; 0xA6C0 len 8
  (data (i32.const 0x0000A6C8) "quote")         ;; 0xA6C8 len 5
  (data (i32.const 0x0000A6D0) "to_list")       ;; 0xA6D0 len 7
  (data (i32.const 0x0000A6D8) "from_list")     ;; 0xA6D8 len 9
  (data (i32.const 0x0000A6E8) "to_upper")      ;; 0xA6E8 len 8
  (data (i32.const 0x0000A6F0) "to_lower")      ;; 0xA6F0 len 8
  (data (i32.const 0x0000A6F8) "read")          ;; 0xA6F8 len 4
  (data (i32.const 0x0000A700) "is_digit")      ;; 0xA700 len 8
  (data (i32.const 0x0000A708) "is_alpha")      ;; 0xA708 len 8
  (data (i32.const 0x0000A710) "is_alnum")      ;; 0xA710 len 8
  (data (i32.const 0x0000A718) "is_space")      ;; 0xA718 len 8
  (data (i32.const 0x0000A720) "is_upper")      ;; 0xA720 len 8
  (data (i32.const 0x0000A728) "is_lower")      ;; 0xA728 len 8
  ;; Batch 4 Map.* strings (0x0000A730..)
  (data (i32.const 0x0000A730) "Map.")          ;; 0xA730 len 4
  (data (i32.const 0x0000A738) "MTip")          ;; 0xA738 len 4
  (data (i32.const 0x0000A740) "MLeaf")         ;; 0xA740 len 5
  (data (i32.const 0x0000A748) "MNode")         ;; 0xA748 len 5
  (data (i32.const 0x0000A750) "has")           ;; 0xA750 len 3
  (data (i32.const 0x0000A758) "pop")           ;; 0xA758 len 3
  (data (i32.const 0x0000A760) "del")           ;; 0xA760 len 3
  (data (i32.const 0x0000A768) "union")         ;; 0xA768 len 5
  (data (i32.const 0x0000A770) "keys")          ;; 0xA770 len 4
  (data (i32.const 0x0000A778) "values")        ;; 0xA778 len 6
  (data (i32.const 0x0000A780) "bit")           ;; 0xA780 len 3
  ;; Batch 5 F32.* math strings (0x0000A788..)
  (data (i32.const 0x0000A788) "ceil")          ;; 0xA788 len 4
  (data (i32.const 0x0000A790) "trunc")         ;; 0xA790 len 5
  (data (i32.const 0x0000A798) "square")        ;; 0xA798 len 6
  (data (i32.const 0x0000A7A0) "pi")            ;; 0xA7A0 len 2
  (data (i32.const 0x0000A7A8) "exp")           ;; 0xA7A8 len 3
  (data (i32.const 0x0000A7B0) "log")           ;; 0xA7B0 len 3
  (data (i32.const 0x0000A7B8) "log10")         ;; 0xA7B8 len 5
  (data (i32.const 0x0000A7C0) "sin")           ;; 0xA7C0 len 3
  (data (i32.const 0x0000A7C8) "cos")           ;; 0xA7C8 len 3
  (data (i32.const 0x0000A7D0) "tan")           ;; 0xA7D0 len 3
  (data (i32.const 0x0000A7D8) "sinh")          ;; 0xA7D8 len 4
  (data (i32.const 0x0000A7E0) "cosh")          ;; 0xA7E0 len 4
  (data (i32.const 0x0000A7E8) "tanh")          ;; 0xA7E8 len 4
  (data (i32.const 0x0000A7F0) "asin")          ;; 0xA7F0 len 4
  (data (i32.const 0x0000A7F8) "acos")          ;; 0xA7F8 len 4
  (data (i32.const 0x0000A800) "atan")          ;; 0xA800 len 4
  (data (i32.const 0x0000A808) "atan2")         ;; 0xA808 len 5
  (data (i32.const 0x0000A810) "Math.")         ;; 0xA810 len 5
  ;; Batch 6 Formatting / Escape strings (0x0000A818..)
  (data (i32.const 0x0000A818) "Char")          ;; 0xA818 len 4
  (data (i32.const 0x0000A820) "Array")         ;; 0xA820 len 5
  (data (i32.const 0x0000A828) "'")             ;; 0xA828 len 1
  (data (i32.const 0x0000A830) "\\n")           ;; 0xA830 len 2
  (data (i32.const 0x0000A838) "\\t")           ;; 0xA838 len 2
  (data (i32.const 0x0000A840) "\\r")           ;; 0xA840 len 2
  (data (i32.const 0x0000A848) "\\\\")          ;; 0xA848 len 2
  (data (i32.const 0x0000A850) "\\\"")          ;; 0xA850 len 2
  (data (i32.const 0x0000A858) "\\'")           ;; 0xA858 len 2
  (data (i32.const 0x0000A860) "\\u{")          ;; 0xA860 len 3
  (data (i32.const 0x0000A868) "Sigma")         ;; 0xA868 len 5
  (data (i32.const 0x0000A870) "Set.")          ;; 0xA870 len 4
  (data (i32.const 0x0000A878) "some")          ;; 0xA878 len 4
  (data (i32.const 0x0000A880) "set.fin")       ;; 0xA880 len 7
  (data (i32.const 0x0000A888) "zero")          ;; 0xA888 len 4
  (data (i32.const 0x0000A890) "add_comm")      ;; 0xA890 len 8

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

  ;; Compact IR constructors & on-demand RT function cache (0x00C98000, 256 i32 slots)
  (func $lw_rt_get (param $slot i32) (result i32)
    (i32.load (i32.add (i32.const 0x00C98000) (i32.shl (local.get $slot) (i32.const 2)))))
  (func $lw_rt_set (param $slot i32) (param $fid i32)
    (i32.store (i32.add (i32.const 0x00C98000) (i32.shl (local.get $slot) (i32.const 2))) (local.get $fid)))
  (func $lw_rt_finish (param $fid i32) (param $nlocals i32) (param $body i32) (result i32)
    (local $off i32)
    (local.set $off (call $ir_fn_off (local.get $fid)))
    (i32.store offset=8  (local.get $off) (local.get $nlocals))
    (i32.store offset=12 (local.get $off) (local.get $body))
    (local.get $fid))
  (func $ir_c (param $v i32) (result i32)
    (call $ir_new (i32.const 1) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))
  (func $ir_l (param $i i32) (result i32)
    (call $ir_new (i32.const 2) (local.get $i) (i32.const 0) (i32.const 0) (i32.const 0)))
  (func $ir_let (param $i i32) (param $v i32) (param $b i32) (result i32)
    (call $ir_new (i32.const 3) (local.get $i) (local.get $v) (local.get $b) (i32.const 0)))
  (func $ir_bin (param $op i32) (param $a i32) (param $b i32) (result i32)
    (call $ir_new (i32.const 5) (local.get $op) (local.get $a) (local.get $b) (i32.const 0)))
  (func $ir_un (param $op i32) (param $a i32) (result i32)
    (call $ir_new (i32.const 6) (local.get $op) (local.get $a) (i32.const 0) (i32.const 0)))
  (func $ir_if (param $c i32) (param $t i32) (param $e i32) (result i32)
    (call $ir_new (i32.const 7) (local.get $c) (local.get $t) (local.get $e) (i32.const 0)))
  (func $ir_fld (param $o i32) (param $i i32) (result i32)
    (call $ir_new (i32.const 11) (local.get $o) (local.get $i) (i32.const 0) (i32.const 0)))
  (func $ir_tag (param $o i32) (result i32)
    (call $ir_new (i32.const 12) (local.get $o) (i32.const 0) (i32.const 0) (i32.const 0)))
  (func $ir_call1 (param $fid i32) (param $a i32) (param $t i32) (result i32)
    (call $ir_new (i32.const 8) (local.get $fid) (local.get $a) (i32.const 1) (local.get $t)))
  (func $ir_call2 (param $fid i32) (param $a i32) (param $b i32) (param $t i32) (result i32)
    (call $ir_set_next (local.get $a) (local.get $b))
    (call $ir_new (i32.const 8) (local.get $fid) (local.get $a) (i32.const 2) (local.get $t)))
  (func $ir_call3 (param $fid i32) (param $a i32) (param $b i32) (param $c i32) (param $t i32) (result i32)
    (call $ir_set_next (local.get $a) (local.get $b))
    (call $ir_set_next (local.get $b) (local.get $c))
    (call $ir_new (i32.const 8) (local.get $fid) (local.get $a) (i32.const 3) (local.get $t)))
  (func $ir_call4 (param $fid i32) (param $a i32) (param $b i32) (param $c i32) (param $d i32) (param $t i32) (result i32)
    (call $ir_set_next (local.get $a) (local.get $b))
    (call $ir_set_next (local.get $b) (local.get $c))
    (call $ir_set_next (local.get $c) (local.get $d))
    (call $ir_new (i32.const 8) (local.get $fid) (local.get $a) (i32.const 4) (local.get $t)))
  (func $ir_pair (param $a i32) (param $b i32) (result i32)
    (call $ir_set_next (local.get $a) (local.get $b))
    (call $ir_new (i32.const 10) (i32.const 4) (local.get $a) (i32.const 2) (i32.const 0)))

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
    (local $fid i32) (local $fpad i32) (local $strip i32) (local $f2u i32) (local $body i32) (local $pos_str i32)
    (if (i32.ge_s (global.get $lw_rt_f32_show) (i32.const 0)) (then (return (global.get $lw_rt_f32_show))))
    (local.set $strip (call $lw_get_rt_f32_frac))
    (local.set $f2u (call $lw_get_rt_f32_to_u32))
    ;; Helper fpad(rem=0, scale=1, lim=2): while rem < 0.1 && lim > 0, prepend '0' and rem *= 10.0
    ;; then return u32_show(strip(f2u(rem * scale + 0.5)))
    (local.set $fpad (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 2)))
    (drop
      (call $lw_rt_finish (local.get $fpad) (i32.const 3)
        (call $ir_if
          (call $ir_bin (i32.const 16)
            (call $ir_bin (i32.const 14) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 0)))
            (call $ir_bin (i32.const 26) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x3DCCCCCD)))) ;; < 0.1
          (call $ir_bin (i32.const 40)
            (call $lw_str_lit (i32.const 0xA580) (i32.const 1)) ;; "0"
            (call $ir_call3 (local.get $fpad)
              (call $ir_bin (i32.const 22) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x41200000))) ;; * 10.0
              (call $ir_l (i32.const 1))
              (call $ir_bin (i32.const 1) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 1)))
              (i32.const 0)))
          (call $ir_un (i32.const 9)
            (call $ir_call1 (local.get $strip)
              (call $ir_call1 (local.get $f2u)
                (call $ir_bin (i32.const 20)
                  (call $ir_bin (i32.const 22) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)))
                  (call $ir_c (i32.const 0x3F000000)))
                (i32.const 0))
              (i32.const 0))))))
    ;; f(x=0): l1=abs(x), l2=f2u(floor(l1)), l3=l1 - u2f(l2) (frac in [0,1))
    ;; l4 = scale: l2==0 ? 1e8 (0x4CBEBC20) : (l2<10 ? 1e7 (0x4B189680) : 1e6 (0x49742400))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (global.set $lw_rt_f32_show (local.get $fid))
    (local.set $pos_str
      (call $ir_if (call $ir_bin (i32.const 27) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 0x322BCC77))) ;; <= 1e-8
        (call $ir_un (i32.const 9) (call $ir_l (i32.const 2)))
        (call $ir_bin (i32.const 40)
          (call $ir_un (i32.const 9) (call $ir_l (i32.const 2)))
          (call $ir_bin (i32.const 40)
            (call $lw_str_lit (i32.const 0xA570) (i32.const 1)) ;; "."
            (call $ir_call3 (local.get $fpad) (call $ir_l (i32.const 3)) (call $ir_l (i32.const 4)) (call $ir_c (i32.const 7)) (i32.const 0))))))
    (local.set $body
      (call $ir_let (i32.const 1) (call $ir_un (i32.const 5) (call $ir_l (i32.const 0)))
        (call $ir_if (call $ir_bin (i32.const 14) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x7F800000)))
          (call $lw_str_lit (i32.const 0xA598) (i32.const 3)) ;; "nan"
          (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x7F800000)))
            (call $ir_if (call $ir_bin (i32.const 9) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 31)))
              (call $lw_str_lit (i32.const 0xA590) (i32.const 4)) ;; "-inf"
              (call $lw_str_lit (i32.const 0xA588) (i32.const 3))) ;; "inf"
            (call $ir_let (i32.const 2) (call $ir_call1 (local.get $f2u) (call $ir_un (i32.const 6) (call $ir_l (i32.const 1))) (i32.const 0))
              (call $ir_let (i32.const 3) (call $ir_bin (i32.const 21) (call $ir_l (i32.const 1)) (call $ir_un (i32.const 7) (call $ir_l (i32.const 2))))
                (call $ir_let (i32.const 4)
                  (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (i32.const 2)))
                    (call $ir_c (i32.const 0x4B189680)) ;; 1e7 when int==0
                    (call $ir_if (call $ir_bin (i32.const 12) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 10)))
                      (call $ir_c (i32.const 0x4B189680)) ;; 1e7 when int<10
                      (call $ir_c (i32.const 0x49742400)))) ;; 1e6
                  (call $ir_if (call $ir_bin (i32.const 9) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 31)))
                    (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA568) (i32.const 1)) (local.get $pos_str))
                    (local.get $pos_str)))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 5) (local.get $body))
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

  ;; Wave C Batch 1 on-demand RT helpers (slots 0..6 in 0x00C98000)
  ;; Slot 0: u32_pow_go(base=0, exp=1, acc=2) -> tail-recursive O(log exp) binary exponentiation
  (func $lw_get_rt_u32_pow (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 0)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
    (call $lw_rt_set (i32.const 0) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_un (i32.const 2) (call $ir_l (i32.const 1))) ;; exp == 0
        (call $ir_l (i32.const 2))
        (call $ir_call3 (local.get $fid)
          (call $ir_bin (i32.const 2) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 0))) ;; base*base
          (call $ir_bin (i32.const 9) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1))) ;; exp>>1
          (call $ir_if
            (call $ir_bin (i32.const 5) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1))) ;; exp&1
            (call $ir_bin (i32.const 2) (call $ir_l (i32.const 2)) (call $ir_l (i32.const 0))) ;; acc*base
            (call $ir_l (i32.const 2)))
          (i32.const 1))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 1: u32_log2_go(n=0, acc=1) -> floor(log2(n)), 0 for n<=1
  (func $lw_get_rt_u32_log2 (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 1)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 1) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 13) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 1))) ;; n <= 1
        (call $ir_l (i32.const 1))
        (call $ir_call2 (local.get $fid)
          (call $ir_bin (i32.const 9) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 1)))
          (call $ir_bin (i32.const 0) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1)))
          (i32.const 1))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 2: u32_popcount(n=0) -> SWAR popcount
  (func $lw_get_rt_u32_popcount (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 2)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 2) (local.get $fid))
    ;; l1 = n - ((n >> 1) & 0x55555555)
    ;; l2 = (l1 & 0x33333333) + ((l1 >> 2) & 0x33333333)
    ;; (((l2 + (l2 >> 4)) & 0x0F0F0F0F) * 0x01010101) >> 24
    (local.set $body
      (call $ir_let (i32.const 1)
        (call $ir_bin (i32.const 1) (call $ir_l (i32.const 0))
          (call $ir_bin (i32.const 5) (call $ir_bin (i32.const 9) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 1))) (call $ir_c (i32.const 0x55555555))))
        (call $ir_let (i32.const 2)
          (call $ir_bin (i32.const 0)
            (call $ir_bin (i32.const 5) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x33333333)))
            (call $ir_bin (i32.const 5) (call $ir_bin (i32.const 9) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 2))) (call $ir_c (i32.const 0x33333333))))
          (call $ir_bin (i32.const 9)
            (call $ir_bin (i32.const 2)
              (call $ir_bin (i32.const 5)
                (call $ir_bin (i32.const 0) (call $ir_l (i32.const 2)) (call $ir_bin (i32.const 9) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 4))))
                (call $ir_c (i32.const 0x0F0F0F0F)))
              (call $ir_c (i32.const 0x01010101)))
            (call $ir_c (i32.const 24))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 3: safe f32_to_u32(x=0) -> never traps on NaN / negative / >= 2^32
  (func $lw_get_rt_f32_to_u32 (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 3)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 2)))
    (call $lw_rt_set (i32.const 3) (local.get $fid))
    ;; if (x == x) && (x > 0.0): if (x >= 4294967296.0) 0xFFFFFFFF else trunc_f32_u(x) else 0
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 16)
          (call $ir_bin (i32.const 24) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 0))) ;; x == x (not NaN)
          (call $ir_bin (i32.const 28) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0)))) ;; x > 0.0
        (call $ir_if
          (call $ir_bin (i32.const 29) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x4F800000))) ;; >= 2^32
          (call $ir_c (i32.const -1))
          (call $ir_un (i32.const 8) (call $ir_l (i32.const 0))))
        (call $ir_c (i32.const 0))))
    (call $lw_rt_finish (local.get $fid) (i32.const 1) (local.get $body))
  )

  ;; Slot 5: arr_copy(dst=0, src=1, di=2, si=3, n=4) -> copies n elems from src[si..] to dst[di..], returns dst
  (func $lw_get_rt_arr_copy (result i32)
    (local $fid i32) (local $body i32) (local $a0 i32) (local $a1 i32) (local $a2 i32) (local $a3 i32) (local $a4 i32)
    (local.set $fid (call $lw_rt_get (i32.const 5)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 5) (i32.const 4)))
    (call $lw_rt_set (i32.const 5) (local.get $fid))
    (local.set $a0
      (call $ir_new (i32.const 18) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 2))
        (call $ir_new (i32.const 17) (call $ir_l (i32.const 1)) (call $ir_l (i32.const 3)) (i32.const 0) (i32.const 0)) (i32.const 0)))
    (local.set $a1 (call $ir_l (i32.const 1)))
    (local.set $a2 (call $ir_bin (i32.const 0) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 1))))
    (local.set $a3 (call $ir_bin (i32.const 0) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 1))))
    (local.set $a4 (call $ir_bin (i32.const 1) (call $ir_l (i32.const 4)) (call $ir_c (i32.const 1))))
    (call $ir_set_next (local.get $a0) (local.get $a1))
    (call $ir_set_next (local.get $a1) (local.get $a2))
    (call $ir_set_next (local.get $a2) (local.get $a3))
    (call $ir_set_next (local.get $a3) (local.get $a4))
    (local.set $body
      (call $ir_if
        (call $ir_un (i32.const 2) (call $ir_l (i32.const 4))) ;; n == 0
        (call $ir_l (i32.const 0))
        (call $ir_new (i32.const 8) (local.get $fid) (local.get $a0) (i32.const 5) (i32.const 1))))
    (call $lw_rt_finish (local.get $fid) (i32.const 5) (local.get $body))
  )

  ;; Slot 4: arr_concat(a=0, b=1) -> new flat array [a..., b...] (used for ANode{xs, ys})
  (func $lw_get_rt_arr_join (result i32)
    (local $fid i32) (local $cpy i32) (local $body i32) (local $a0 i32) (local $a1 i32) (local $a2 i32) (local $a3 i32) (local $a4 i32) (local $call1 i32)
    (local.set $fid (call $lw_rt_get (i32.const 4)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $cpy (call $lw_get_rt_arr_copy))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 4) (local.get $fid))
    ;; l2 = arr_len(a), l3 = arr_len(b), l4 = arr_alloc(l2+l3, 0)
    ;; l5 = arr_copy(l4, a, 0, 0, l2); arr_copy(l5, b, l2, 0, l3)
    (local.set $a0 (call $ir_l (i32.const 4)))
    (local.set $a1 (call $ir_l (i32.const 0)))
    (local.set $a2 (call $ir_c (i32.const 0)))
    (local.set $a3 (call $ir_c (i32.const 0)))
    (local.set $a4 (call $ir_l (i32.const 2)))
    (call $ir_set_next (local.get $a0) (local.get $a1))
    (call $ir_set_next (local.get $a1) (local.get $a2))
    (call $ir_set_next (local.get $a2) (local.get $a3))
    (call $ir_set_next (local.get $a3) (local.get $a4))
    (local.set $call1 (call $ir_new (i32.const 8) (local.get $cpy) (local.get $a0) (i32.const 5) (i32.const 0)))
    (local.set $a0 (call $ir_l (i32.const 5)))
    (local.set $a1 (call $ir_l (i32.const 1)))
    (local.set $a2 (call $ir_l (i32.const 2)))
    (local.set $a3 (call $ir_c (i32.const 0)))
    (local.set $a4 (call $ir_l (i32.const 3)))
    (call $ir_set_next (local.get $a0) (local.get $a1))
    (call $ir_set_next (local.get $a1) (local.get $a2))
    (call $ir_set_next (local.get $a2) (local.get $a3))
    (call $ir_set_next (local.get $a3) (local.get $a4))
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_un (i32.const 13) (call $ir_l (i32.const 0)))
        (call $ir_let (i32.const 3) (call $ir_un (i32.const 13) (call $ir_l (i32.const 1)))
          (call $ir_let (i32.const 4)
            (call $ir_new (i32.const 16) (call $ir_bin (i32.const 0) (call $ir_l (i32.const 2)) (call $ir_l (i32.const 3))) (call $ir_c (i32.const 0)) (i32.const 0) (i32.const 0))
            (call $ir_let (i32.const 5) (local.get $call1)
              (call $ir_new (i32.const 8) (local.get $cpy) (local.get $a0) (i32.const 5) (i32.const 1)))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 6) (local.get $body))
  )

  ;; Slot 6: str_strip_nl(s=0) -> strips single trailing '\n' (10) if present
  (func $lw_get_rt_str_strip_nl (result i32)
    (local $fid i32) (local $body i32) (local $scon i32)
    (local.set $fid (call $lw_rt_get (i32.const 6)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 6) (local.get $fid))
    ;; l1 = UNCONS(s); if TAG(l1)==11: l2=UNCONS(FIELD(l1,1)); if TAG(l2)==10 && FIELD(l1,0)==10 -> SNil else SCon(FIELD(l1,0), strip(FIELD(l1,1))) else SNil
    (local.set $scon (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)))
    (call $ir_set_next (local.get $scon) (call $ir_call1 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (i32.const 0)))
    (local.set $body
      (call $ir_let (i32.const 1) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 11)))
          (call $ir_let (i32.const 2) (call $ir_new (i32.const 21) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_if
              (call $ir_bin (i32.const 16)
                (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 10)))
                (call $ir_bin (i32.const 10) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)) (call $ir_c (i32.const 10))))
              (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 10) (i32.const 11) (local.get $scon) (i32.const 2) (i32.const 0))))
          (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Batch 2: List.* & String.cmp RT helpers (slots 7..18)
  ;; Slot 7: list_concat(xss=0) -> flatten List<List<A>>
  (func $lw_get_rt_list_concat (result i32)
    (local $fid i32) (local $cat i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 7)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $cat (call $lw_get_rt_list_cat))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 7) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 3)))
        (call $ir_call2 (local.get $cat)
          (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0))
          (call $ir_call1 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1)) (i32.const 0))
          (i32.const 1))
        (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0))))
    (call $lw_rt_finish (local.get $fid) (i32.const 1) (local.get $body))
  )

  ;; Slot 9: list_last_go(xs=0, cur=1) -> Some(last)
  (func $lw_get_rt_list_last_go (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 9)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 9) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 3)))
        (call $ir_call2 (local.get $fid)
          (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1))
          (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0))
          (i32.const 1))
        (call $ir_new (i32.const 10) (i32.const 6) (call $ir_l (i32.const 1)) (i32.const 1) (i32.const 0))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 8: list_last(xs=0) -> Maybe<A>
  (func $lw_get_rt_list_last (result i32)
    (local $fid i32) (local $go i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 8)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $go (call $lw_get_rt_list_last_go))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 8) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 3)))
        (call $ir_call2 (local.get $go)
          (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1))
          (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0))
          (i32.const 1))
        (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0))))
    (call $lw_rt_finish (local.get $fid) (i32.const 1) (local.get $body))
  )

  ;; Slot 10: list_take(xs=0, n=1)
  (func $lw_get_rt_list_take (result i32)
    (local $fid i32) (local $con i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 10)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 10) (local.get $fid))
    (local.set $con (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)))
    (call $ir_set_next (local.get $con)
      (call $ir_call2 (local.get $fid)
        (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1))
        (call $ir_bin (i32.const 1) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1)))
        (i32.const 0)))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 16)
          (call $ir_bin (i32.const 14) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0)))
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 3))))
        (call $ir_new (i32.const 10) (i32.const 3) (local.get $con) (i32.const 2) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 11: list_drop(xs=0, n=1) -> tail-recursive
  (func $lw_get_rt_list_drop (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 11)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 11) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 16)
          (call $ir_bin (i32.const 14) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0)))
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 3))))
        (call $ir_call2 (local.get $fid)
          (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1))
          (call $ir_bin (i32.const 1) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1)))
          (i32.const 1))
        (call $ir_l (i32.const 0))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 12: list_range_go(n=0, acc=1) -> tail-recursive
  (func $lw_get_rt_list_range (result i32)
    (local $fid i32) (local $con i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 12)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 12) (local.get $fid))
    (local.set $con (call $ir_l (i32.const 2)))
    (call $ir_set_next (local.get $con) (call $ir_l (i32.const 1)))
    (local.set $body
      (call $ir_if
        (call $ir_un (i32.const 2) (call $ir_l (i32.const 0)))
        (call $ir_l (i32.const 1))
        (call $ir_let (i32.const 2) (call $ir_bin (i32.const 1) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 1)))
          (call $ir_call2 (local.get $fid)
            (call $ir_l (i32.const 2))
            (call $ir_new (i32.const 10) (i32.const 3) (local.get $con) (i32.const 2) (i32.const 0))
            (i32.const 1)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 13: list_rep_go(n=0, x=1, acc=2) -> tail-recursive
  (func $lw_get_rt_list_rep (result i32)
    (local $fid i32) (local $con i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 13)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
    (call $lw_rt_set (i32.const 13) (local.get $fid))
    (local.set $con (call $ir_l (i32.const 1)))
    (call $ir_set_next (local.get $con) (call $ir_l (i32.const 2)))
    (local.set $body
      (call $ir_if
        (call $ir_un (i32.const 2) (call $ir_l (i32.const 0)))
        (call $ir_l (i32.const 2))
        (call $ir_call3 (local.get $fid)
          (call $ir_bin (i32.const 1) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 1)))
          (call $ir_l (i32.const 1))
          (call $ir_new (i32.const 10) (i32.const 3) (local.get $con) (i32.const 2) (i32.const 0))
          (i32.const 1))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 14: list_contains(eq=0, xs=1, x=2) -> short-circuit tail-recursive
  (func $lw_get_rt_list_contains (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 14)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
    (call $lw_rt_set (i32.const 14) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 3)))
        (call $ir_if
          (call $ir_new (i32.const 9)
            (call $ir_new (i32.const 9) (call $ir_l (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)) (i32.const 1) (i32.const 0))
            (call $ir_l (i32.const 2)) (i32.const 1) (i32.const 0))
          (call $ir_c (i32.const 1))
          (call $ir_call3 (local.get $fid)
            (call $ir_l (i32.const 0))
            (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1))
            (call $ir_l (i32.const 2))
            (i32.const 1)))
        (call $ir_c (i32.const 0))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 15: list_for_each(f=0, xs=1) -> tail-recursive
  (func $lw_get_rt_list_for_each (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 15)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 15) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 3)))
        (call $ir_new (i32.const 4)
          (call $ir_new (i32.const 9) (call $ir_l (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)) (i32.const 1) (i32.const 0))
          (call $ir_call2 (local.get $fid) (call $ir_l (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (i32.const 1))
          (i32.const 0) (i32.const 0))
        (call $ir_c (i32.const 0))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 16: list_merge(le=0, xs=1, ys=2) -> stable merge
  (func $lw_get_rt_list_merge (result i32)
    (local $fid i32) (local $c1 i32) (local $c2 i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 16)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
    (call $lw_rt_set (i32.const 16) (local.get $fid))
    (local.set $c1 (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)))
    (call $ir_set_next (local.get $c1)
      (call $ir_call3 (local.get $fid) (call $ir_l (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (call $ir_l (i32.const 2)) (i32.const 0)))
    (local.set $c2 (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0)))
    (call $ir_set_next (local.get $c2)
      (call $ir_call3 (local.get $fid) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1)) (i32.const 0)))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 11) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 3)))
        (call $ir_l (i32.const 2))
        (call $ir_if
          (call $ir_bin (i32.const 11) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 3)))
          (call $ir_l (i32.const 1))
          (call $ir_if
            (call $ir_new (i32.const 9)
              (call $ir_new (i32.const 9) (call $ir_l (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)) (i32.const 1) (i32.const 0))
              (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0)) (i32.const 1) (i32.const 0))
            (call $ir_new (i32.const 10) (i32.const 3) (local.get $c1) (i32.const 2) (i32.const 0))
            (call $ir_new (i32.const 10) (i32.const 3) (local.get $c2) (i32.const 2) (i32.const 0))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 17: list_sort(le=0, xs=1) -> stable O(n log n) merge sort
  (func $lw_get_rt_list_sort (result i32)
    (local $fid i32) (local $flen i32) (local $ftake i32) (local $fdrop i32) (local $fmerge i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 17)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $flen (call $lw_get_rt_list_len))
    (local.set $ftake (call $lw_get_rt_list_take))
    (local.set $fdrop (call $lw_get_rt_list_drop))
    (local.set $fmerge (call $lw_get_rt_list_merge))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 17) (local.get $fid))
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_call1 (local.get $flen) (call $ir_l (i32.const 1)) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 13) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 1)))
          (call $ir_l (i32.const 1))
          (call $ir_let (i32.const 3) (call $ir_bin (i32.const 9) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 1)))
            (call $ir_call3 (local.get $fmerge)
              (call $ir_l (i32.const 0))
              (call $ir_call2 (local.get $fid) (call $ir_l (i32.const 0)) (call $ir_call2 (local.get $ftake) (call $ir_l (i32.const 1)) (call $ir_l (i32.const 3)) (i32.const 0)) (i32.const 0))
              (call $ir_call2 (local.get $fid) (call $ir_l (i32.const 0)) (call $ir_call2 (local.get $fdrop) (call $ir_l (i32.const 1)) (call $ir_l (i32.const 3)) (i32.const 0)) (i32.const 0))
              (i32.const 1))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
  )

  ;; Slot 18: str_cmp(a=0, b=1) -> 0 (LT), 1 (EQ), 2 (GT), tail-recursive
  (func $lw_get_rt_str_cmp (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 18)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 18) (local.get $fid))
    ;; l2 = UNCONS(a), l3 = UNCONS(b)
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_let (i32.const 3) (call $ir_new (i32.const 21) (call $ir_l (i32.const 1)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_if
            (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 10))) ;; a empty
            (call $ir_if
              (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 3))) (call $ir_c (i32.const 10)))
              (call $ir_c (i32.const 1)) ;; EQ
              (call $ir_c (i32.const 0))) ;; LT
            (call $ir_if
              (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 3))) (call $ir_c (i32.const 10))) ;; b empty
              (call $ir_c (i32.const 2)) ;; GT
              (call $ir_if
                (call $ir_bin (i32.const 12) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 3)) (i32.const 0)))
                (call $ir_c (i32.const 0)) ;; LT
                (call $ir_if
                  (call $ir_bin (i32.const 14) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 3)) (i32.const 0)))
                  (call $ir_c (i32.const 2)) ;; GT
                  (call $ir_call2 (local.get $fid)
                    (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1))
                    (call $ir_fld (call $ir_l (i32.const 3)) (i32.const 1))
                    (i32.const 1)))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
  )

  ;; Batch 3: String.* & U32/Nat.read RT helpers (slots 19..36)
  ;; Slot 19: str_starts_with(s=0, p=1) -> Bool (tail-recursive)
  (func $lw_get_rt_str_starts_with (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 19)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 19) (local.get $fid))
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_new (i32.const 21) (call $ir_l (i32.const 1)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 10))) ;; p empty -> True
          (call $ir_c (i32.const 1))
          (call $ir_let (i32.const 3) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
            (call $ir_if
              (call $ir_bin (i32.const 16)
                (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 3))) (call $ir_c (i32.const 11)))
                (call $ir_bin (i32.const 10) (call $ir_fld (call $ir_l (i32.const 3)) (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0))))
              (call $ir_call2 (local.get $fid)
                (call $ir_fld (call $ir_l (i32.const 3)) (i32.const 1))
                (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1))
                (i32.const 1))
              (call $ir_c (i32.const 0)))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
  )

  ;; Slot 20: str_contains(s=0, p=1) -> Bool (tail-recursive)
  (func $lw_get_rt_str_contains (result i32)
    (local $fid i32) (local $sw i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 20)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $sw (call $lw_get_rt_str_starts_with))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 20) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_call2 (local.get $sw) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)) (i32.const 0))
        (call $ir_c (i32.const 1))
        (call $ir_let (i32.const 2) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_if
            (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 11)))
            (call $ir_call2 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1)) (call $ir_l (i32.const 1)) (i32.const 1))
            (call $ir_c (i32.const 0))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 21: str_rev_go(s=0, acc=1) -> String (tail-recursive)
  (func $lw_get_rt_str_rev (result i32)
    (local $fid i32) (local $sc i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 21)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 21) (local.get $fid))
    (local.set $sc (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0)))
    (call $ir_set_next (local.get $sc) (call $ir_l (i32.const 1)))
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 11)))
          (call $ir_call2 (local.get $fid)
            (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1))
            (call $ir_new (i32.const 10) (i32.const 11) (local.get $sc) (i32.const 2) (i32.const 0))
            (i32.const 1))
          (call $ir_l (i32.const 1)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 22: str_ends_with(s=0, p=1) -> starts_with(rev(s), rev(p))
  (func $lw_get_rt_str_ends_with (result i32)
    (local $fid i32) (local $sw i32) (local $rev i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 22)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $sw (call $lw_get_rt_str_starts_with))
    (local.set $rev (call $lw_get_rt_str_rev))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 22) (local.get $fid))
    (local.set $body
      (call $ir_call2 (local.get $sw)
        (call $ir_call2 (local.get $rev) (call $ir_l (i32.const 0)) (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (call $ir_call2 (local.get $rev) (call $ir_l (i32.const 1)) (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
        (i32.const 1)))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 23: str_take(s=0, n=1) -> String
  (func $lw_get_rt_str_take (result i32)
    (local $fid i32) (local $sc i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 23)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 23) (local.get $fid))
    (local.set $sc (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0)))
    (call $ir_set_next (local.get $sc)
      (call $ir_call2 (local.get $fid)
        (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1))
        (call $ir_bin (i32.const 1) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1)))
        (i32.const 0)))
    (local.set $body
      (call $ir_if
        (call $ir_un (i32.const 2) (call $ir_l (i32.const 1)))
        (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_let (i32.const 2) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_if
            (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 11)))
            (call $ir_new (i32.const 10) (i32.const 11) (local.get $sc) (i32.const 2) (i32.const 0))
            (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 24: str_drop(s=0, n=1) -> String (tail-recursive)
  (func $lw_get_rt_str_drop (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 24)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 24) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_un (i32.const 2) (call $ir_l (i32.const 1)))
        (call $ir_l (i32.const 0))
        (call $ir_let (i32.const 2) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_if
            (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 11)))
            (call $ir_call2 (local.get $fid)
              (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1))
              (call $ir_bin (i32.const 1) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1)))
              (i32.const 1))
            (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 25: str_get(s=0, n=1) -> Maybe<Char> (tail-recursive)
  (func $lw_get_rt_str_get (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 25)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 25) (local.get $fid))
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 11)))
          (call $ir_if
            (call $ir_un (i32.const 2) (call $ir_l (i32.const 1)))
            (call $ir_new (i32.const 10) (i32.const 6) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0)) (i32.const 1) (i32.const 0))
            (call $ir_call2 (local.get $fid)
              (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1))
              (call $ir_bin (i32.const 1) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1)))
              (i32.const 1)))
          (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 26: str_to_list(s=0) -> List<Char>
  (func $lw_get_rt_str_to_list (result i32)
    (local $fid i32) (local $con i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 26)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 26) (local.get $fid))
    (local.set $con (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)))
    (call $ir_set_next (local.get $con) (call $ir_call1 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (i32.const 0)))
    (local.set $body
      (call $ir_let (i32.const 1) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 11)))
          (call $ir_new (i32.const 10) (i32.const 3) (local.get $con) (i32.const 2) (i32.const 0))
          (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 27: str_from_list(xs=0) -> String
  (func $lw_get_rt_str_from_list (result i32)
    (local $fid i32) (local $sc i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 27)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 27) (local.get $fid))
    (local.set $sc (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)))
    (call $ir_set_next (local.get $sc) (call $ir_call1 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1)) (i32.const 0)))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 3)))
        (call $ir_new (i32.const 10) (i32.const 11) (local.get $sc) (i32.const 2) (i32.const 0))
        (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))))
    (call $lw_rt_finish (local.get $fid) (i32.const 1) (local.get $body))
  )

  ;; Slot 28: str_concat(xs=0) -> String
  (func $lw_get_rt_str_concat (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 28)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 28) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 3)))
        (call $ir_bin (i32.const 40)
          (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0))
          (call $ir_call1 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1)) (i32.const 0)))
        (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))))
    (call $lw_rt_finish (local.get $fid) (i32.const 1) (local.get $body))
  )

  ;; Slot 29: str_split(s=0, sep=1) -> List<String> (via str_split_go(s=0, sep=1, cur_rev=2, acc_rev=3))
  (func $lw_get_rt_str_split (result i32)
    (local $fid i32) (local $rev i32) (local $lrev i32) (local $sc i32) (local $c1 i32) (local $c2 i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 29)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $rev (call $lw_get_rt_str_rev))
    (local.set $lrev (call $lw_get_rt_list_rev))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 4) (i32.const 4)))
    (call $lw_rt_set (i32.const 29) (local.get $fid))
    ;; l4 = UNCONS(s)
    ;; if SNil: lrev(Con(rev(cur_rev, SNil), acc_rev), Nil)
    ;; if ch == sep: go(tail, sep, SNil, Con(rev(cur_rev, SNil), acc_rev))
    ;; else: go(tail, sep, SCon(ch, cur_rev), acc_rev)
    (local.set $c1 (call $ir_call2 (local.get $rev) (call $ir_l (i32.const 2)) (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
    (call $ir_set_next (local.get $c1) (call $ir_l (i32.const 3)))
    (local.set $c2 (call $ir_call2 (local.get $rev) (call $ir_l (i32.const 2)) (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))
    (call $ir_set_next (local.get $c2) (call $ir_l (i32.const 3)))
    (local.set $sc (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 0)))
    (call $ir_set_next (local.get $sc) (call $ir_l (i32.const 2)))
    (local.set $body
      (call $ir_let (i32.const 4) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 4))) (call $ir_c (i32.const 10)))
          (call $ir_call2 (local.get $lrev)
            (call $ir_new (i32.const 10) (i32.const 3) (local.get $c1) (i32.const 2) (i32.const 0))
            (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0))
            (i32.const 1))
          (call $ir_if
            (call $ir_bin (i32.const 10) (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 0)) (call $ir_l (i32.const 1)))
            (call $ir_call4 (local.get $fid)
              (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 1))
              (call $ir_l (i32.const 1))
              (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 10) (i32.const 3) (local.get $c2) (i32.const 2) (i32.const 0))
              (i32.const 1))
            (call $ir_call4 (local.get $fid)
              (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 1))
              (call $ir_l (i32.const 1))
              (call $ir_new (i32.const 10) (i32.const 11) (local.get $sc) (i32.const 2) (i32.const 0))
              (call $ir_l (i32.const 3))
              (i32.const 1))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 5) (local.get $body))
  )

  ;; Slot 30: str_repeat_go(s=0, n=1, acc=2) -> String (tail-recursive)
  (func $lw_get_rt_str_repeat (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 30)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
    (call $lw_rt_set (i32.const 30) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_un (i32.const 2) (call $ir_l (i32.const 1)))
        (call $ir_l (i32.const 2))
        (call $ir_call3 (local.get $fid)
          (call $ir_l (i32.const 0))
          (call $ir_bin (i32.const 1) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1)))
          (call $ir_bin (i32.const 40) (call $ir_l (i32.const 2)) (call $ir_l (i32.const 0)))
          (i32.const 1))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 31: str_case(s=0, to_lower=1) -> String (to_upper if 0, to_lower if 1)
  (func $lw_get_rt_str_case (result i32)
    (local $fid i32) (local $sc i32) (local $ch i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 31)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 31) (local.get $fid))
    ;; l2 = UNCONS(s), l3 = ch
    (local.set $ch
      (call $ir_if (call $ir_l (i32.const 1))
        ;; to_lower: 'A'..='Z' -> +32
        (call $ir_if
          (call $ir_bin (i32.const 16)
            (call $ir_bin (i32.const 15) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 65)))
            (call $ir_bin (i32.const 13) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 90))))
          (call $ir_bin (i32.const 0) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 32)))
          (call $ir_l (i32.const 3)))
        ;; to_upper: 'a'..='z' -> -32
        (call $ir_if
          (call $ir_bin (i32.const 16)
            (call $ir_bin (i32.const 15) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 97)))
            (call $ir_bin (i32.const 13) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 122))))
          (call $ir_bin (i32.const 1) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 32)))
          (call $ir_l (i32.const 3)))))
    (local.set $sc (local.get $ch))
    (call $ir_set_next (local.get $sc)
      (call $ir_call2 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1)) (call $ir_l (i32.const 1)) (i32.const 0)))
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 11)))
          (call $ir_let (i32.const 3) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0))
            (call $ir_new (i32.const 10) (i32.const 11) (local.get $sc) (i32.const 2) (i32.const 0)))
          (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
  )

  ;; Slot 33: str_trim_start(s=0) -> String (tail-recursive)
  (func $lw_get_rt_str_trim_start (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 33)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 33) (local.get $fid))
    ;; l1 = UNCONS(s), l2 = ch; is_space = (ch==32 || (ch>=9 && ch<=13))
    (local.set $body
      (call $ir_let (i32.const 1) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 11)))
          (call $ir_let (i32.const 2) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0))
            (call $ir_if
              (call $ir_bin (i32.const 17)
                (call $ir_bin (i32.const 10) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 32)))
                (call $ir_bin (i32.const 16)
                  (call $ir_bin (i32.const 15) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 9)))
                  (call $ir_bin (i32.const 13) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 13)))))
              (call $ir_call1 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (i32.const 1))
              (call $ir_l (i32.const 1))))
          (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 35: u32_read_go(s=0, acc=1) -> Maybe<U32> (tail-recursive, with u32 overflow check)
  (func $lw_get_rt_u32_read_go (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 35)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 35) (local.get $fid))
    ;; l2 = UNCONS(s); if SNil -> Some(acc); else l3 = ch - 48; if l3 > 9 || acc > 429496729 || (acc == 429496729 && l3 > 5) -> None else go(tail, acc*10 + l3)
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 2))) (call $ir_c (i32.const 10)))
          (call $ir_new (i32.const 10) (i32.const 6) (call $ir_l (i32.const 1)) (i32.const 1) (i32.const 0))
          (call $ir_let (i32.const 3) (call $ir_bin (i32.const 1) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0)) (call $ir_c (i32.const 48)))
            (call $ir_if
              (call $ir_bin (i32.const 17)
                (call $ir_bin (i32.const 14) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 9)))
                (call $ir_bin (i32.const 17)
                  (call $ir_bin (i32.const 14) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 429496729)))
                  (call $ir_bin (i32.const 16)
                    (call $ir_bin (i32.const 10) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 429496729)))
                    (call $ir_bin (i32.const 14) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 5))))))
              (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_call2 (local.get $fid)
                (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1))
                (call $ir_bin (i32.const 0) (call $ir_bin (i32.const 2) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 10))) (call $ir_l (i32.const 3)))
                (i32.const 1)))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
  )

  ;; Slot 36: u32_read(s=0) -> Maybe<U32> (empty string -> None)
  (func $lw_get_rt_u32_read (result i32)
    (local $fid i32) (local $go i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 36)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $go (call $lw_get_rt_u32_read_go))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 36) (local.get $fid))
    (local.set $body
      (call $ir_let (i32.const 1) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if
          (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 10)))
          (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_call2 (local.get $go) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0)) (i32.const 1)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Batch 4: Map.* RT helpers (slots 40..49) using sorted MTip(18) / MLeaf(19, k, v) / MNode(20, k, v, rest)
  ;; Slot 40: map_set(m=0, k=1, v=2) -> Map
  (func $lw_get_rt_map_set (result i32)
    (local $fid i32) (local $cmp i32) (local $f0 i32) (local $f1 i32) (local $f2 i32) (local $f3 i32) (local $f4 i32) (local $f5 i32) (local $f6 i32) (local $f7 i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 40)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $cmp (call $lw_get_rt_str_cmp))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
    (call $lw_rt_set (i32.const 40) (local.get $fid))
    ;; MLeaf(k, v)
    (local.set $f0 (call $ir_l (i32.const 1))) (call $ir_set_next (local.get $f0) (call $ir_l (i32.const 2)))
    ;; MLeaf(k, v) for MLeaf EQ case
    (local.set $f1 (call $ir_l (i32.const 1))) (call $ir_set_next (local.get $f1) (call $ir_l (i32.const 2)))
    ;; MNode(k, v, m) for MLeaf LT case
    (local.set $f2 (call $ir_l (i32.const 1))) (call $ir_set_next (local.get $f2) (call $ir_l (i32.const 2))) (call $ir_set_next (call $ir_l (i32.const 2)) (i32.const 0))
    ;; Build MNode(k, v, m) cleanly with distinct nodes
    (local.set $f2 (call $ir_l (i32.const 1)))
    (local.set $f3 (call $ir_l (i32.const 2)))
    (call $ir_set_next (local.get $f2) (local.get $f3))
    (call $ir_set_next (local.get $f3) (call $ir_l (i32.const 0)))
    ;; MNode(mk, mv, MLeaf(k, v)) for MLeaf GT case
    (local.set $f4 (call $ir_l (i32.const 1))) (call $ir_set_next (local.get $f4) (call $ir_l (i32.const 2)))
    (local.set $f3 (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)))
    (local.set $f5 (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1)))
    (call $ir_set_next (local.get $f3) (local.get $f5))
    (call $ir_set_next (local.get $f5) (call $ir_new (i32.const 10) (i32.const 19) (local.get $f4) (i32.const 2) (i32.const 0)))
    ;; MNode(k, v, rest) for MNode EQ case
    (local.set $f4 (call $ir_l (i32.const 1)))
    (local.set $f5 (call $ir_l (i32.const 2)))
    (call $ir_set_next (local.get $f4) (local.get $f5))
    (call $ir_set_next (local.get $f5) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 2)))
    ;; MNode(k, v, m) for MNode LT case
    (local.set $f5 (call $ir_l (i32.const 1)))
    (local.set $f6 (call $ir_l (i32.const 2)))
    (call $ir_set_next (local.get $f5) (local.get $f6))
    (call $ir_set_next (local.get $f6) (call $ir_l (i32.const 0)))
    ;; MNode(mk, mv, map_set(rest, k, v)) for MNode GT case
    (local.set $f6 (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)))
    (local.set $f7 (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1)))
    (call $ir_set_next (local.get $f6) (local.get $f7))
    (call $ir_set_next (local.get $f7)
      (call $ir_call3 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 2)) (call $ir_l (i32.const 1)) (call $ir_l (i32.const 2)) (i32.const 0)))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 18))) ;; MTip
        (call $ir_new (i32.const 10) (i32.const 19) (local.get $f0) (i32.const 2) (i32.const 0))
        (call $ir_let (i32.const 3) (call $ir_call2 (local.get $cmp) (call $ir_l (i32.const 1)) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)) (i32.const 0))
          (call $ir_if
            (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 19))) ;; MLeaf
            (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 1)))
              (call $ir_new (i32.const 10) (i32.const 19) (local.get $f1) (i32.const 2) (i32.const 0))
              (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (i32.const 3)))
                (call $ir_new (i32.const 10) (i32.const 20) (local.get $f2) (i32.const 3) (i32.const 0))
                (call $ir_new (i32.const 10) (i32.const 20) (local.get $f3) (i32.const 3) (i32.const 0))))
            ;; MNode
            (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 1)))
              (call $ir_new (i32.const 10) (i32.const 20) (local.get $f4) (i32.const 3) (i32.const 0))
              (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (i32.const 3)))
                (call $ir_new (i32.const 10) (i32.const 20) (local.get $f5) (i32.const 3) (i32.const 0))
                (call $ir_new (i32.const 10) (i32.const 20) (local.get $f6) (i32.const 3) (i32.const 0))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
  )

  ;; Slot 41: map_lookup(m=0, k=1) -> Maybe<V> (tail-recursive)
  (func $lw_get_rt_map_lookup (result i32)
    (local $fid i32) (local $cmp i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 41)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $cmp (call $lw_get_rt_str_cmp))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 41) (local.get $fid))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 18))) ;; MTip
        (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)) ;; None
        (call $ir_let (i32.const 2) (call $ir_call2 (local.get $cmp) (call $ir_l (i32.const 1)) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)) (i32.const 0))
          (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 1))) ;; EQ
            (call $ir_new (i32.const 10) (i32.const 6) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1)) (i32.const 1) (i32.const 0)) ;; Some(v)
            (call $ir_if
              (call $ir_bin (i32.const 16)
                (call $ir_bin (i32.const 10) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 2))) ;; GT
                (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 20)))) ;; MNode
              (call $ir_call2 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 2)) (call $ir_l (i32.const 1)) (i32.const 1))
              (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 42: map_del(m=0, k=1) -> Map
  (func $lw_get_rt_map_del (result i32)
    (local $fid i32) (local $cmp i32) (local $f0 i32) (local $f1 i32) (local $f2 i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 42)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $cmp (call $lw_get_rt_str_cmp))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 42) (local.get $fid))
    (local.set $f0 (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)))
    (call $ir_set_next (local.get $f0) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1)))
    (local.set $f1 (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)))
    (local.set $f2 (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1)))
    (call $ir_set_next (local.get $f1) (local.get $f2))
    (call $ir_set_next (local.get $f2) (call $ir_l (i32.const 3)))
    (local.set $body
      (call $ir_if
        (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 18))) ;; MTip
        (call $ir_l (i32.const 0))
        (call $ir_let (i32.const 2) (call $ir_call2 (local.get $cmp) (call $ir_l (i32.const 1)) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)) (i32.const 0))
          (call $ir_if
            (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 19))) ;; MLeaf
            (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 1)))
              (call $ir_new (i32.const 10) (i32.const 18) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_l (i32.const 0)))
            ;; MNode
            (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 1)))
              (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 2))
              (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (i32.const 2)))
                (call $ir_l (i32.const 0))
                (call $ir_let (i32.const 3) (call $ir_call2 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 2)) (call $ir_l (i32.const 1)) (i32.const 0))
                  (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 3))) (call $ir_c (i32.const 18)))
                    (call $ir_new (i32.const 10) (i32.const 19) (local.get $f0) (i32.const 2) (i32.const 0))
                    (call $ir_new (i32.const 10) (i32.const 20) (local.get $f1) (i32.const 3) (i32.const 0))))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
  )

  ;; Slot 43: map_size_go(m=0, acc=1) -> Nat (tail-recursive)
  (func $lw_get_rt_map_size (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 43)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 43) (local.get $fid))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 18)))
        (call $ir_l (i32.const 1))
        (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 19)))
          (call $ir_bin (i32.const 0) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1)))
          (call $ir_call2 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 2))
            (call $ir_bin (i32.const 0) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1))) (i32.const 1)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 44: map_union(m=0, n=1) -> Map (tail-recursive, n overrides m)
  (func $lw_get_rt_map_union (result i32)
    (local $fid i32) (local $mset i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 44)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $mset (call $lw_get_rt_map_set))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 44) (local.get $fid))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 18)))
        (call $ir_l (i32.const 0))
        (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 19)))
          (call $ir_call3 (local.get $mset) (call $ir_l (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (i32.const 1))
          (call $ir_call2 (local.get $fid)
            (call $ir_call3 (local.get $mset) (call $ir_l (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (i32.const 0))
            (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 2))
            (i32.const 1)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 45: map_to_list(m=0, mode=1) -> mode 0: List<Pair<k,v>>, 1: List<k>, 2: List<v>
  (func $lw_get_rt_map_to_list (result i32)
    (local $fid i32) (local $e1 i32) (local $e2 i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 45)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 45) (local.get $fid))
    ;; l2 = mode==0 ? Pair(k,v) : (mode==1 ? k : v)
    (local.set $e1 (call $ir_l (i32.const 2)))
    (call $ir_set_next (local.get $e1) (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)))
    (local.set $e2 (call $ir_l (i32.const 2)))
    (call $ir_set_next (local.get $e2) (call $ir_call2 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 2)) (call $ir_l (i32.const 1)) (i32.const 0)))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 18)))
        (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_let (i32.const 2)
          (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (i32.const 1)))
            (call $ir_pair (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1)))
            (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1)))
              (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0))
              (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1))))
          (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 19)))
            (call $ir_new (i32.const 10) (i32.const 3) (local.get $e1) (i32.const 2) (i32.const 0))
            (call $ir_new (i32.const 10) (i32.const 3) (local.get $e2) (i32.const 2) (i32.const 0))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 48: map_from_list(kvs=0, acc=1) -> Map (tail-recursive)
  (func $lw_get_rt_map_from_list (result i32)
    (local $fid i32) (local $mset i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 48)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $mset (call $lw_get_rt_map_set))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 48) (local.get $fid))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 3)))
        (call $ir_let (i32.const 2) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0))
          (call $ir_call2 (local.get $fid)
            (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1))
            (call $ir_call3 (local.get $mset) (call $ir_l (i32.const 1)) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 0)) (call $ir_fld (call $ir_l (i32.const 2)) (i32.const 1)) (i32.const 0))
            (i32.const 1)))
        (call $ir_l (i32.const 1))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 49: map_bit(key=0, pos=1) -> Pair{key, Bool}
  (func $lw_get_rt_map_bit (result i32)
    (local $fid i32) (local $sget i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 49)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $sget (call $lw_get_rt_str_get))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 49) (local.get $fid))
    ;; l2 = pos / 33, l3 = pos % 33, l4 = str_get(key, l2)
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_bin (i32.const 3) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 33)))
        (call $ir_let (i32.const 3) (call $ir_bin (i32.const 4) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 33)))
          (call $ir_let (i32.const 4) (call $ir_call2 (local.get $sget) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 2)) (i32.const 0))
            (call $ir_pair (call $ir_l (i32.const 0))
              (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 4))) (call $ir_c (i32.const 5)))
                (call $ir_c (i32.const 0)) ;; out of bounds -> False
                (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (i32.const 3)))
                  (call $ir_c (i32.const 1)) ;; off == 0 -> True
                  (call $ir_bin (i32.const 5)
                    (call $ir_bin (i32.const 9)
                      (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 0))
                      (call $ir_bin (i32.const 1) (call $ir_c (i32.const 32)) (call $ir_l (i32.const 3))))
                    (call $ir_c (i32.const 1))))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 5) (local.get $body))
  )

  ;; Batch 5: F32.* math RT helpers (slots 50..59)
  ;; Slot 50: f32_round(x=0) -> floor(x + 0.5) preserving -0.0 and large/special values
  (func $lw_get_rt_f32_round (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 50)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 50) (local.get $fid))
    ;; l1 = abs(x); if !(l1 < 8388608.0) || l1 == 0.0 -> x
    ;; else l2 = floor(x); l3 = (x - l2 >= 0.5) ? (l2 + 1.0) : l2; if x < 0.0 && l3 == 0.0 -> -0.0 else l3
    (local.set $body
      (call $ir_let (i32.const 1) (call $ir_un (i32.const 5) (call $ir_l (i32.const 0)))
        (call $ir_if
          (call $ir_bin (i32.const 17)
            (call $ir_un (i32.const 2) (call $ir_bin (i32.const 26) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x4B000000))))
            (call $ir_bin (i32.const 24) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0))))
          (call $ir_l (i32.const 0))
          (call $ir_let (i32.const 2) (call $ir_un (i32.const 6) (call $ir_l (i32.const 0)))
            (call $ir_let (i32.const 3)
              (call $ir_if
                (call $ir_bin (i32.const 29) (call $ir_bin (i32.const 21) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 2))) (call $ir_c (i32.const 0x3F000000)))
                (call $ir_bin (i32.const 20) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 0x3F800000)))
                (call $ir_l (i32.const 2)))
              (call $ir_if
                (call $ir_bin (i32.const 16)
                  (call $ir_bin (i32.const 26) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0)))
                  (call $ir_bin (i32.const 24) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 0))))
                (call $ir_c (i32.const 0x80000000))
                (call $ir_l (i32.const 3))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
  )

  ;; Slot 51: f32_hypot(x=0, y=1) -> scaled overflow/underflow-safe hypot
  (func $lw_get_rt_f32_hypot (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 51)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 51) (local.get $fid))
    ;; l2=abs(x), l3=abs(y); if l2==inf || l3==inf -> inf; l4=max(l2,l3), l5=min(l2,l3)
    ;; if l4 == 0.0 -> 0.0; else l6 = l5/l4; l4 * sqrt(1.0 + l6*l6)
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_un (i32.const 5) (call $ir_l (i32.const 0)))
        (call $ir_let (i32.const 3) (call $ir_un (i32.const 5) (call $ir_l (i32.const 1)))
          (call $ir_if
            (call $ir_bin (i32.const 17)
              (call $ir_bin (i32.const 10) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 0x7F800000)))
              (call $ir_bin (i32.const 10) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 0x7F800000))))
            (call $ir_c (i32.const 0x7F800000))
            (call $ir_let (i32.const 4)
              (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 2)) (call $ir_l (i32.const 3))) (call $ir_l (i32.const 2)) (call $ir_l (i32.const 3)))
              (call $ir_let (i32.const 5)
                (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 2)) (call $ir_l (i32.const 3))) (call $ir_l (i32.const 3)) (call $ir_l (i32.const 2)))
                (call $ir_if (call $ir_bin (i32.const 24) (call $ir_l (i32.const 4)) (call $ir_c (i32.const 0)))
                  (call $ir_c (i32.const 0))
                  (call $ir_let (i32.const 6) (call $ir_bin (i32.const 23) (call $ir_l (i32.const 5)) (call $ir_l (i32.const 4)))
                    (call $ir_bin (i32.const 22) (call $ir_l (i32.const 4))
                      (call $ir_un (i32.const 4)
                        (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3F800000))
                          (call $ir_bin (i32.const 22) (call $ir_l (i32.const 6)) (call $ir_l (i32.const 6))))))))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 7) (local.get $body))
  )

  ;; Slot 52: f32_exp(x=0) -> range-reduced degree-6 Taylor + IEEE exponent scale
  (func $lw_get_rt_f32_exp (result i32)
    (local $fid i32) (local $f2u i32) (local $poly i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 52)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $f2u (call $lw_get_rt_f32_to_u32))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 52) (local.get $fid))
    ;; l1 = kf = floor(x * LOG2E + 0.5)
    ;; l2 = r = x - kf * LN2
    ;; l3 = poly(r) = 1 + r*(1 + r*(0.5 + r*(1/6 + r*(1/24 + r*(1/120 + r/720)))))
    ;; l4 = k_biased = f2u(kf + 127.0)  (safe since x in [-87.3, 88.7] => kf in [-126, 128])
    ;; return l3 * ((l4 << 23))
    (local.set $poly
      (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3F800000))
        (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2))
          (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3F800000))
            (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2))
              (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3F000000))
                (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2))
                  (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3E2AAAAB))
                    (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2))
                      (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3D2AAAAB))
                        (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2))
                          (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3C088889))
                            (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 0x3AB60B61)))))))))))))))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 25) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 0))) ;; NaN
        (call $ir_c (i32.const 0x7FC00000))
        (call $ir_if (call $ir_bin (i32.const 29) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x42B17218))) ;; >= 88.72
          (call $ir_c (i32.const 0x7F800000)) ;; +inf
          (call $ir_if (call $ir_bin (i32.const 27) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0xC2AEAC50))) ;; <= -87.33
            (call $ir_c (i32.const 0))
            (call $ir_let (i32.const 1)
              (call $ir_un (i32.const 6) (call $ir_bin (i32.const 20) (call $ir_bin (i32.const 22) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x3FB8AA3B))) (call $ir_c (i32.const 0x3F000000))))
              (call $ir_let (i32.const 2)
                (call $ir_bin (i32.const 21) (call $ir_l (i32.const 0)) (call $ir_bin (i32.const 22) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3F317218))))
                (call $ir_bin (i32.const 22) (local.get $poly)
                  (call $ir_bin (i32.const 8)
                    (call $ir_call1 (local.get $f2u) (call $ir_bin (i32.const 20) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x42FE0000))) (i32.const 0)) ;; + 127.0
                    (call $ir_c (i32.const 23))))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 53: f32_log(x=0) -> IEEE mantissa/exponent split + atanh series
  (func $lw_get_rt_f32_log (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 53)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 53) (local.get $fid))
    ;; l1 = exp_f = u32_to_f32((x >> 23) & 255) - 127.0
    ;; l2 = m = (x & 0x7FFFFF) | 0x3F800000
    ;; if m > sqrt(2) (0x3FB504F3): m *= 0.5, exp_f += 1.0 -> stored in l3 (m'), l4 (e')
    ;; l5 = u = (m' - 1) / (m' + 1), l6 = u*u
    ;; 2*u*(1 + u2*(1/3 + u2*(1/5 + u2*(1/7 + u2/9)))) + e' * LN2
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 17) (call $ir_bin (i32.const 25) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 0))) (call $ir_bin (i32.const 26) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0))))
        (call $ir_c (i32.const 0x7FC00000)) ;; NaN
        (call $ir_if (call $ir_bin (i32.const 24) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0)))
          (call $ir_c (i32.const 0xFF800000)) ;; -inf
          (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x7F800000)))
            (call $ir_c (i32.const 0x7F800000)) ;; +inf
            (call $ir_let (i32.const 1)
              (call $ir_bin (i32.const 21)
                (call $ir_un (i32.const 7) (call $ir_bin (i32.const 5) (call $ir_bin (i32.const 9) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 23))) (call $ir_c (i32.const 255))))
                (call $ir_c (i32.const 0x42FE0000)))
              (call $ir_let (i32.const 2)
                (call $ir_bin (i32.const 6) (call $ir_bin (i32.const 5) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x007FFFFF))) (call $ir_c (i32.const 0x3F800000)))
                (call $ir_let (i32.const 3)
                  (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 0x3FB504F3)))
                    (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 0x3F000000)))
                    (call $ir_l (i32.const 2)))
                  (call $ir_let (i32.const 4)
                    (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 0x3FB504F3)))
                      (call $ir_bin (i32.const 20) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3F800000)))
                      (call $ir_l (i32.const 1)))
                    (call $ir_let (i32.const 5)
                      (call $ir_bin (i32.const 23)
                        (call $ir_bin (i32.const 21) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 0x3F800000)))
                        (call $ir_bin (i32.const 20) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 0x3F800000))))
                      (call $ir_let (i32.const 6) (call $ir_bin (i32.const 22) (call $ir_l (i32.const 5)) (call $ir_l (i32.const 5)))
                        (call $ir_bin (i32.const 20)
                          (call $ir_bin (i32.const 22) (call $ir_l (i32.const 4)) (call $ir_c (i32.const 0x3F317218)))
                          (call $ir_bin (i32.const 22)
                            (call $ir_bin (i32.const 22) (call $ir_c (i32.const 0x40000000)) (call $ir_l (i32.const 5)))
                            (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3F800000))
                              (call $ir_bin (i32.const 22) (call $ir_l (i32.const 6))
                                (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3EAAAAAB))
                                  (call $ir_bin (i32.const 22) (call $ir_l (i32.const 6))
                                    (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3E4CCCCD))
                                      (call $ir_bin (i32.const 22) (call $ir_l (i32.const 6))
                                        (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3E124925))
                                          (call $ir_bin (i32.const 22) (call $ir_l (i32.const 6)) (call $ir_c (i32.const 0x3DE38E39))))))))))))))))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 7) (local.get $body))
  )

  ;; Slot 54: f32_pow(a=0, b=1) -> IEEE 754 pow
  (func $lw_get_rt_f32_pow (result i32)
    (local $fid i32) (local $fexp i32) (local $flog i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 54)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fexp (call $lw_get_rt_f32_exp))
    (local.set $flog (call $lw_get_rt_f32_log))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 54) (local.get $fid))
    ;; b==0 -> 1.0; a==1.0 -> 1.0; a==-1.0 && abs(b)==inf -> 1.0; a==0.0 -> (b>0 ? 0.0 : inf);
    ;; a < 0.0: if b == floor(b) -> exp(b*log(-a)) * (floor(b*0.5)*2 == b ? 1 : -1) else NaN
    ;; else exp(b * log(a))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 24) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0)))
        (call $ir_c (i32.const 0x3F800000))
        (call $ir_if (call $ir_bin (i32.const 24) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x3F800000)))
          (call $ir_c (i32.const 0x3F800000))
          (call $ir_if
            (call $ir_bin (i32.const 16)
              (call $ir_bin (i32.const 24) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0xBF800000)))
              (call $ir_bin (i32.const 10) (call $ir_un (i32.const 5) (call $ir_l (i32.const 1))) (call $ir_c (i32.const 0x7F800000))))
            (call $ir_c (i32.const 0x3F800000))
            (call $ir_if (call $ir_bin (i32.const 24) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0)))
              (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0)))
                (call $ir_c (i32.const 0)) (call $ir_c (i32.const 0x7F800000)))
              (call $ir_if (call $ir_bin (i32.const 26) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0)))
                (call $ir_if (call $ir_bin (i32.const 24) (call $ir_l (i32.const 1)) (call $ir_un (i32.const 6) (call $ir_l (i32.const 1))))
                  (call $ir_let (i32.const 2)
                    (call $ir_call1 (local.get $fexp) (call $ir_bin (i32.const 22) (call $ir_l (i32.const 1)) (call $ir_call1 (local.get $flog) (call $ir_un (i32.const 3) (call $ir_l (i32.const 0))) (i32.const 0))) (i32.const 0))
                    (call $ir_if
                      (call $ir_bin (i32.const 24)
                        (call $ir_bin (i32.const 22) (call $ir_un (i32.const 6) (call $ir_bin (i32.const 22) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3F000000)))) (call $ir_c (i32.const 0x40000000)))
                        (call $ir_l (i32.const 1)))
                      (call $ir_l (i32.const 2))
                      (call $ir_un (i32.const 3) (call $ir_l (i32.const 2)))))
                  (call $ir_c (i32.const 0x7FC00000)))
                (call $ir_call1 (local.get $fexp)
                  (call $ir_bin (i32.const 22) (call $ir_l (i32.const 1)) (call $ir_call1 (local.get $flog) (call $ir_l (i32.const 0)) (i32.const 0)))
                  (i32.const 1))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 3) (local.get $body))
  )

  ;; Slot 55: f32_sin(x=0) -> range-reduced degree-9 Taylor
  (func $lw_get_rt_f32_sin (result i32)
    (local $fid i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 55)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 55) (local.get $fid))
    ;; l1 = r = x - floor(x * INV_2PI + 0.5) * 2PI  (in [-pi, pi])
    ;; l2 = t = r > pi/2 ? pi - r : (r < -pi/2 ? -pi - r : r) (in [-pi/2, pi/2])
    ;; l3 = t*t; t*(1 + t2*(-1/6 + t2*(1/120 + t2*(-1/5040 + t2/362880))))
    (local.set $body
      (call $ir_let (i32.const 1)
        (call $ir_bin (i32.const 21) (call $ir_l (i32.const 0))
          (call $ir_bin (i32.const 22)
            (call $ir_un (i32.const 6) (call $ir_bin (i32.const 20) (call $ir_bin (i32.const 22) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x3E22F983))) (call $ir_c (i32.const 0x3F000000))))
            (call $ir_c (i32.const 0x40C90FDB))))
        (call $ir_let (i32.const 2)
          (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3FC90FDB)))
            (call $ir_bin (i32.const 21) (call $ir_c (i32.const 0x40490FDB)) (call $ir_l (i32.const 1)))
            (call $ir_if (call $ir_bin (i32.const 26) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0xBFC90FDB)))
              (call $ir_bin (i32.const 21) (call $ir_c (i32.const 0xC0490FDB)) (call $ir_l (i32.const 1)))
              (call $ir_l (i32.const 1))))
          (call $ir_let (i32.const 3) (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2)) (call $ir_l (i32.const 2)))
            (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2))
              (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3F800000))
                (call $ir_bin (i32.const 22) (call $ir_l (i32.const 3))
                  (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0xBE2AAAAB))
                    (call $ir_bin (i32.const 22) (call $ir_l (i32.const 3))
                      (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3C088889))
                        (call $ir_bin (i32.const 22) (call $ir_l (i32.const 3))
                          (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0xB9500D01))
                            (call $ir_bin (i32.const 22) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 0x3638EF1D)))))))))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
  )

  ;; Slot 57: f32_tanh(x=0)
  (func $lw_get_rt_f32_tanh (result i32)
    (local $fid i32) (local $fexp i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 57)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fexp (call $lw_get_rt_f32_exp))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 57) (local.get $fid))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 25) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 0)))
        (call $ir_c (i32.const 0x7FC00000))
        (call $ir_if (call $ir_bin (i32.const 29) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x41100000))) ;; >= 9.0
          (call $ir_c (i32.const 0x3F800000))
          (call $ir_if (call $ir_bin (i32.const 27) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0xC1100000))) ;; <= -9.0
            (call $ir_c (i32.const 0xBF800000))
            (call $ir_let (i32.const 1)
              (call $ir_call1 (local.get $fexp) (call $ir_bin (i32.const 22) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x40000000))) (i32.const 0))
              (call $ir_bin (i32.const 23)
                (call $ir_bin (i32.const 21) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3F800000)))
                (call $ir_bin (i32.const 20) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3F800000)))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 58: f32_atan(x=0) -> range-reduced to |u| <= 0.4142, degree-9 Taylor
  (func $lw_get_rt_f32_atan (result i32)
    (local $fid i32) (local $body i32) (local $poly i32)
    (local.set $fid (call $lw_rt_get (i32.const 58)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 58) (local.get $fid))
    ;; l1 = a = abs(x)
    ;; if a > 2.41421356 (0x401A827A): u = -1/a, off = pi/2 (0x3FC90FDB)
    ;; else if a > 0.41421356 (0x3ED413CD): u = (a-1)/(a+1), off = pi/4 (0x3F490FDB)
    ;; else: u = a, off = 0.0
    ;; l2 = u, l3 = off, l4 = u*u; res = off + u*(1 + u2*(-1/3 + u2*(1/5 + u2*(-1/7 + u2/9))))
    ;; return x < 0 ? -res : res
    (local.set $poly
      (call $ir_bin (i32.const 20) (call $ir_l (i32.const 3))
        (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2))
          (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3F800000))
            (call $ir_bin (i32.const 22) (call $ir_l (i32.const 4))
              (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0xBEAAAAAB))
                (call $ir_bin (i32.const 22) (call $ir_l (i32.const 4))
                  (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0x3E4CCCCD))
                    (call $ir_bin (i32.const 22) (call $ir_l (i32.const 4))
                      (call $ir_bin (i32.const 20) (call $ir_c (i32.const 0xBE124925))
                        (call $ir_bin (i32.const 22) (call $ir_l (i32.const 4)) (call $ir_c (i32.const 0x3DE38E39)))))))))))))
    (local.set $body
      (call $ir_let (i32.const 1) (call $ir_un (i32.const 5) (call $ir_l (i32.const 0)))
        (call $ir_let (i32.const 2)
          (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x401A827A)))
            (call $ir_bin (i32.const 23) (call $ir_c (i32.const 0xBF800000)) (call $ir_l (i32.const 1)))
            (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3ED413CD)))
              (call $ir_bin (i32.const 23)
                (call $ir_bin (i32.const 21) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3F800000)))
                (call $ir_bin (i32.const 20) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3F800000))))
              (call $ir_l (i32.const 1))))
          (call $ir_let (i32.const 3)
            (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x401A827A)))
              (call $ir_c (i32.const 0x3FC90FDB))
              (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3ED413CD)))
                (call $ir_c (i32.const 0x3F490FDB))
                (call $ir_c (i32.const 0))))
            (call $ir_let (i32.const 4) (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2)) (call $ir_l (i32.const 2)))
              (call $ir_if (call $ir_bin (i32.const 26) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0)))
                (call $ir_un (i32.const 3) (local.get $poly))
                (local.get $poly)))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 5) (local.get $body))
  )

  ;; Slot 59: f32_atan2(y=0, x=1)
  (func $lw_get_rt_f32_atan2 (result i32)
    (local $fid i32) (local $fatan i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 59)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fatan (call $lw_get_rt_f32_atan))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 59) (local.get $fid))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0))) ;; x > 0
        (call $ir_call1 (local.get $fatan) (call $ir_bin (i32.const 23) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1))) (i32.const 1))
        (call $ir_if (call $ir_bin (i32.const 26) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0))) ;; x < 0
          (call $ir_if (call $ir_bin (i32.const 29) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0)))
            (call $ir_bin (i32.const 20) (call $ir_call1 (local.get $fatan) (call $ir_bin (i32.const 23) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1))) (i32.const 0)) (call $ir_c (i32.const 0x40490FDB)))
            (call $ir_bin (i32.const 21) (call $ir_call1 (local.get $fatan) (call $ir_bin (i32.const 23) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1))) (i32.const 0)) (call $ir_c (i32.const 0x40490FDB))))
          ;; x == 0
          (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0)))
            (call $ir_c (i32.const 0x3FC90FDB))
            (call $ir_if (call $ir_bin (i32.const 26) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0)))
              (call $ir_c (i32.const 0xBFC90FDB))
              (call $ir_c (i32.const 0)))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 60: f32_read_exp(s=0, val=1, exp=2, flags=3) (bit0=neg, bit3=exp_neg, bit4=has_ed)
  (func $lw_get_rt_f32_read_exp (result i32)
    (local $fid i32) (local $fpow i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 60)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fpow (call $lw_get_rt_f32_pow))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 4) (i32.const 4)))
    (call $lw_rt_set (i32.const 60) (local.get $fid))
    ;; l4 = UNCONS(s), l5 = ch - 48, l6 = res
    (local.set $body
      (call $ir_let (i32.const 4) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 4))) (call $ir_c (i32.const 10)))
          (call $ir_if (call $ir_bin (i32.const 5) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 16)))
            (call $ir_let (i32.const 6)
              (call $ir_bin (i32.const 22) (call $ir_l (i32.const 1))
                (call $ir_call2 (local.get $fpow) (call $ir_c (i32.const 0x41200000)) ;; 10.0
                  (call $ir_if (call $ir_bin (i32.const 5) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 8)))
                    (call $ir_un (i32.const 3) (call $ir_un (i32.const 7) (call $ir_l (i32.const 2))))
                    (call $ir_un (i32.const 7) (call $ir_l (i32.const 2))))
                  (i32.const 0)))
              (call $ir_new (i32.const 10) (i32.const 6)
                (call $ir_if (call $ir_bin (i32.const 5) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 1)))
                  (call $ir_un (i32.const 3) (call $ir_l (i32.const 6)))
                  (call $ir_l (i32.const 6)))
                (i32.const 1) (i32.const 0)))
            (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)))
          (call $ir_let (i32.const 5) (call $ir_bin (i32.const 1) (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 0)) (call $ir_c (i32.const 48)))
            (call $ir_if (call $ir_bin (i32.const 13) (call $ir_l (i32.const 5)) (call $ir_c (i32.const 9)))
              (call $ir_call4 (local.get $fid)
                (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 1))
                (call $ir_l (i32.const 1))
                (call $ir_if (call $ir_bin (i32.const 14) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 10000)))
                  (call $ir_c (i32.const 10000))
                  (call $ir_bin (i32.const 0) (call $ir_bin (i32.const 2) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 10))) (call $ir_l (i32.const 5))))
                (call $ir_bin (i32.const 6) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 16)))
                (i32.const 1))
              (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 7) (local.get $body))
  )

  ;; Slot 61: f32_read_num(s=0, val=1, scale=2, flags=3) (bit0=neg, bit1=in_frac, bit2=has_d)
  (func $lw_get_rt_f32_read_num (result i32)
    (local $fid i32) (local $fexp i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 61)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fexp (call $lw_get_rt_f32_read_exp))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 4) (i32.const 4)))
    (call $lw_rt_set (i32.const 61) (local.get $fid))
    ;; l4 = UNCONS(s), l5 = ch, l6 = ns / next_u
    (local.set $body
      (call $ir_let (i32.const 4) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 4))) (call $ir_c (i32.const 10)))
          (call $ir_if (call $ir_bin (i32.const 5) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 4)))
            (call $ir_new (i32.const 10) (i32.const 6)
              (call $ir_if (call $ir_bin (i32.const 5) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 1)))
                (call $ir_un (i32.const 3) (call $ir_l (i32.const 1)))
                (call $ir_l (i32.const 1)))
              (i32.const 1) (i32.const 0))
            (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)))
          (call $ir_let (i32.const 5) (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 0))
            (call $ir_if (call $ir_bin (i32.const 13) (call $ir_bin (i32.const 1) (call $ir_l (i32.const 5)) (call $ir_c (i32.const 48))) (call $ir_c (i32.const 9)))
              (call $ir_if (call $ir_bin (i32.const 5) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 2)))
                ;; in_frac
                (call $ir_let (i32.const 6) (call $ir_bin (i32.const 22) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 0x3DCCCCCD))) ;; * 0.1
                  (call $ir_call4 (local.get $fid)
                    (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 1))
                    (call $ir_bin (i32.const 20) (call $ir_l (i32.const 1))
                      (call $ir_bin (i32.const 22) (call $ir_un (i32.const 7) (call $ir_bin (i32.const 1) (call $ir_l (i32.const 5)) (call $ir_c (i32.const 48)))) (call $ir_l (i32.const 6))))
                    (call $ir_l (i32.const 6))
                    (call $ir_bin (i32.const 6) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 4)))
                    (i32.const 1)))
                ;; int part
                (call $ir_call4 (local.get $fid)
                  (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 1))
                  (call $ir_bin (i32.const 20)
                    (call $ir_bin (i32.const 22) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x41200000))) ;; * 10.0
                    (call $ir_un (i32.const 7) (call $ir_bin (i32.const 1) (call $ir_l (i32.const 5)) (call $ir_c (i32.const 48)))))
                  (call $ir_l (i32.const 2))
                  (call $ir_bin (i32.const 6) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 4)))
                  (i32.const 1)))
              (call $ir_if
                (call $ir_bin (i32.const 16)
                  (call $ir_bin (i32.const 10) (call $ir_l (i32.const 5)) (call $ir_c (i32.const 46))) ;; '.'
                  (call $ir_un (i32.const 2) (call $ir_bin (i32.const 5) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 2)))))
                (call $ir_call4 (local.get $fid)
                  (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 1))
                  (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0x3F800000))
                  (call $ir_bin (i32.const 6) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 2))) (i32.const 1))
                (call $ir_if
                  (call $ir_bin (i32.const 16)
                    (call $ir_bin (i32.const 17) (call $ir_bin (i32.const 10) (call $ir_l (i32.const 5)) (call $ir_c (i32.const 101))) (call $ir_bin (i32.const 10) (call $ir_l (i32.const 5)) (call $ir_c (i32.const 69))))
                    (call $ir_bin (i32.const 5) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 4))))
                  (call $ir_let (i32.const 6) (call $ir_new (i32.const 21) (call $ir_fld (call $ir_l (i32.const 4)) (i32.const 1)) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 6))) (call $ir_c (i32.const 10)))
                      (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0))
                      (call $ir_if (call $ir_bin (i32.const 10) (call $ir_fld (call $ir_l (i32.const 6)) (i32.const 0)) (call $ir_c (i32.const 45)))
                        (call $ir_call4 (local.get $fexp) (call $ir_fld (call $ir_l (i32.const 6)) (i32.const 1)) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0)) (call $ir_bin (i32.const 6) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 8))) (i32.const 1))
                        (call $ir_if (call $ir_bin (i32.const 10) (call $ir_fld (call $ir_l (i32.const 6)) (i32.const 0)) (call $ir_c (i32.const 43)))
                          (call $ir_call4 (local.get $fexp) (call $ir_fld (call $ir_l (i32.const 6)) (i32.const 1)) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0)) (call $ir_l (i32.const 3)) (i32.const 1))
                          (call $ir_call4 (local.get $fexp) (call $ir_l (i32.const 6)) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0)) (call $ir_l (i32.const 3)) (i32.const 1))))))
                  (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 7) (local.get $body))
  )

  ;; Slot 62: f32_read(s=0) -> Maybe<F32>
  (func $lw_get_rt_f32_read (result i32)
    (local $fid i32) (local $trim i32) (local $fnum i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 62)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $trim (call $lw_get_rt_str_trim_start))
    (local.set $fnum (call $lw_get_rt_f32_read_num))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 62) (local.get $fid))
    (local.set $body
      (call $ir_let (i32.const 1) (call $ir_new (i32.const 21) (call $ir_call1 (local.get $trim) (call $ir_l (i32.const 0)) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 10)))
          (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0))
          (call $ir_if (call $ir_bin (i32.const 10) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)) (call $ir_c (i32.const 45)))
            (call $ir_call4 (local.get $fnum) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (call $ir_c (i32.const 0)) (call $ir_c (i32.const 0x3F800000)) (call $ir_c (i32.const 1)) (i32.const 1))
            (call $ir_if (call $ir_bin (i32.const 10) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)) (call $ir_c (i32.const 43)))
              (call $ir_call4 (local.get $fnum) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (call $ir_c (i32.const 0)) (call $ir_c (i32.const 0x3F800000)) (call $ir_c (i32.const 0)) (i32.const 1))
              (call $ir_call4 (local.get $fnum) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 0)) (call $ir_c (i32.const 0x3F800000)) (call $ir_c (i32.const 0)) (i32.const 1)))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Batch 6: String/Char escaping & hex RT helpers (slots 64..66)
  ;; Slot 66: u32_hex_go(n=0, acc=1) -> lowercase hex String (tail-recursive)
  (func $lw_get_rt_u32_hex (result i32)
    (local $fid i32) (local $sc i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 66)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 66) (local.get $fid))
    ;; l2 = n & 15; ch = l2 < 10 ? 48 + l2 : 87 + l2; if n < 16 -> SCon(ch, acc) else go(n >> 4, SCon(ch, acc))
    (local.set $sc
      (call $ir_if (call $ir_bin (i32.const 12) (call $ir_l (i32.const 2)) (call $ir_c (i32.const 10)))
        (call $ir_bin (i32.const 0) (call $ir_c (i32.const 48)) (call $ir_l (i32.const 2)))
        (call $ir_bin (i32.const 0) (call $ir_c (i32.const 87)) (call $ir_l (i32.const 2)))))
    (call $ir_set_next (local.get $sc) (call $ir_l (i32.const 1)))
    (local.set $body
      (call $ir_let (i32.const 2) (call $ir_bin (i32.const 5) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 15)))
        (call $ir_let (i32.const 3) (call $ir_new (i32.const 10) (i32.const 11) (local.get $sc) (i32.const 2) (i32.const 0))
          (call $ir_if (call $ir_bin (i32.const 12) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 16)))
            (call $ir_l (i32.const 3))
            (call $ir_call2 (local.get $fid) (call $ir_bin (i32.const 9) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 4))) (call $ir_l (i32.const 3)) (i32.const 1))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
  )

  ;; Slot 64: char_esc(ch=0, quote=1) -> escaped String for char ch inside delimiter quote (34='"' or 39='\'')
  (func $lw_get_rt_char_esc (result i32)
    (local $fid i32) (local $fhex i32) (local $sc i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 64)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fhex (call $lw_get_rt_u32_hex))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 64) (local.get $fid))
    (local.set $sc (call $ir_l (i32.const 0)))
    (call $ir_set_next (local.get $sc) (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 10)))
        (call $lw_str_lit (i32.const 0xA830) (i32.const 2)) ;; \n
        (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 9)))
          (call $lw_str_lit (i32.const 0xA838) (i32.const 2)) ;; \t
          (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 13)))
            (call $lw_str_lit (i32.const 0xA840) (i32.const 2)) ;; \r
            (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 92)))
              (call $lw_str_lit (i32.const 0xA848) (i32.const 2)) ;; \\
              (call $ir_if (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 10) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 34))) (call $ir_bin (i32.const 10) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 34))))
                (call $lw_str_lit (i32.const 0xA850) (i32.const 2)) ;; \"
                (call $ir_if (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 10) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 39))) (call $ir_bin (i32.const 10) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 39))))
                  (call $lw_str_lit (i32.const 0xA858) (i32.const 2)) ;; \'
                  (call $ir_if
                    (call $ir_bin (i32.const 17)
                      (call $ir_bin (i32.const 12) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 32)))
                      (call $ir_bin (i32.const 17)
                        (call $ir_bin (i32.const 10) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 127)))
                        (call $ir_bin (i32.const 17)
                          (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 15) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0xD800))) (call $ir_bin (i32.const 13) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0xDFFF))))
                          (call $ir_bin (i32.const 14) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 0x10FFFF))))))
                    (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA860) (i32.const 3))
                      (call $ir_bin (i32.const 40)
                        (call $ir_call2 (local.get $fhex) (call $ir_l (i32.const 0)) (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                        (call $lw_str_lit (i32.const 0xA510) (i32.const 1))))
                    (call $ir_new (i32.const 10) (i32.const 11) (local.get $sc) (i32.const 2) (i32.const 0))))))))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 65: str_quote_go(s=0) -> escaped body of string (without outer quotes)
  (func $lw_get_rt_str_quote_go (result i32)
    (local $fid i32) (local $fesc i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 65)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fesc (call $lw_get_rt_char_esc))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
    (call $lw_rt_set (i32.const 65) (local.get $fid))
    (local.set $body
      (call $ir_let (i32.const 1) (call $ir_new (i32.const 21) (call $ir_l (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
        (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 1))) (call $ir_c (i32.const 11)))
          (call $ir_bin (i32.const 40)
            (call $ir_call2 (local.get $fesc) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 0)) (call $ir_c (i32.const 34)) (i32.const 0))
            (call $ir_call1 (local.get $fid) (call $ir_fld (call $ir_l (i32.const 1)) (i32.const 1)) (i32.const 0)))
          (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Batch 7: Set.from_list (slot 67), Array.map (slot 68), Array.to_list (slot 69)
  (func $lw_get_rt_set_from_list (result i32)
    (local $fid i32) (local $mset i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 67)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $mset (call $lw_get_rt_map_set))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
    (call $lw_rt_set (i32.const 67) (local.get $fid))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (i32.const 0))) (call $ir_c (i32.const 3)))
        (call $ir_call2 (local.get $fid)
          (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 1))
          (call $ir_call3 (local.get $mset) (call $ir_l (i32.const 1)) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)) (call $ir_c (i32.const 0)) (i32.const 0))
          (i32.const 1))
        (call $ir_l (i32.const 1))))
    (call $lw_rt_finish (local.get $fid) (i32.const 2) (local.get $body))
  )

  ;; Slot 68: arr_map_go(dst=0, src=1, f=2, idx=3, len=4) -> dst
  (func $lw_get_rt_arr_map (result i32)
    (local $fid i32) (local $a0 i32) (local $a1 i32) (local $a2 i32) (local $a3 i32) (local $a4 i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 68)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 5) (i32.const 4)))
    (call $lw_rt_set (i32.const 68) (local.get $fid))
    (local.set $a0
      (call $ir_new (i32.const 18) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 3))
        (call $ir_new (i32.const 9) (call $ir_l (i32.const 2))
          (call $ir_new (i32.const 17) (call $ir_l (i32.const 1)) (call $ir_l (i32.const 3)) (i32.const 0) (i32.const 0))
          (i32.const 1) (i32.const 0)) (i32.const 0)))
    (local.set $a1 (call $ir_l (i32.const 1)))
    (local.set $a2 (call $ir_l (i32.const 2)))
    (local.set $a3 (call $ir_bin (i32.const 0) (call $ir_l (i32.const 3)) (call $ir_c (i32.const 1))))
    (local.set $a4 (call $ir_l (i32.const 4)))
    (call $ir_set_next (local.get $a0) (local.get $a1))
    (call $ir_set_next (local.get $a1) (local.get $a2))
    (call $ir_set_next (local.get $a2) (local.get $a3))
    (call $ir_set_next (local.get $a3) (local.get $a4))
    (local.set $body
      (call $ir_if (call $ir_bin (i32.const 15) (call $ir_l (i32.const 3)) (call $ir_l (i32.const 4)))
        (call $ir_l (i32.const 0))
        (call $ir_new (i32.const 8) (local.get $fid) (local.get $a0) (i32.const 5) (i32.const 1))))
    (call $lw_rt_finish (local.get $fid) (i32.const 5) (local.get $body))
  )

  ;; Slot 69: arr_to_list_go(arr=0, idx=1, acc=2) -> walks backwards from len to 0
  (func $lw_get_rt_arr_to_list (result i32)
    (local $fid i32) (local $con i32) (local $body i32)
    (local.set $fid (call $lw_rt_get (i32.const 69)))
    (if (i32.ge_s (local.get $fid) (i32.const 0)) (then (return (local.get $fid))))
    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
    (call $lw_rt_set (i32.const 69) (local.get $fid))
    (local.set $con (call $ir_new (i32.const 17) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 3)) (i32.const 0) (i32.const 0)))
    (call $ir_set_next (local.get $con) (call $ir_l (i32.const 2)))
    (local.set $body
      (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (i32.const 1)))
        (call $ir_l (i32.const 2))
        (call $ir_let (i32.const 3) (call $ir_bin (i32.const 1) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1)))
          (call $ir_call3 (local.get $fid) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 3))
            (call $ir_new (i32.const 10) (i32.const 3) (local.get $con) (i32.const 2) (i32.const 0)) (i32.const 1)))))
    (call $lw_rt_finish (local.get $fid) (i32.const 4) (local.get $body))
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
            ;; 1-arg U32.shl(a) = a << 1, U32.shr(a) = a >> 1
            (if (i32.and (i32.eq (local.get $argc) (i32.const 1))
                  (i32.or (i32.eq (local.get $bop) (i32.const 8)) (i32.eq (local.get $bop) (i32.const 9))))
              (then
                (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
                (return (call $ir_bin (local.get $bop) (local.get $a0) (call $ir_c (i32.const 1))))))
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
                  (if (result i32) (i32.or (i32.eq (local.get $bop) (i32.const 3)) (i32.eq (local.get $bop) (i32.const 4)))
                    (then
                      (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (i32.const 1)))
                        (if (result i32) (i32.eq (local.get $bop) (i32.const 4))
                          (then (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)))
                          (else (call $ir_c (i32.const 0))))
                        (call $ir_bin (local.get $bop) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)) (call $ir_l (i32.const 1)))))
                    (else
                      (call $ir_new (i32.const 5) (local.get $bop)
                        (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                        (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
                (i32.store offset=20 (local.get $val_ir) (local.get $cont_ir))
                (i32.store offset=24 (local.get $val_ir) (i32.const 1))
                (return (call $ir_new (i32.const 14) (local.get $cont_ir) (local.get $a0) (i32.const 1) (i32.const 0)))))
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            ;; Total U32/Nat div (bop=3: b==0 -> 0) and mod (bop=4: b==0 -> a)
            (if (i32.and (i32.eq (local.get $bop) (i32.const 1))
                         (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A090) (i32.const 4))) ;; Nat.sub saturates at 0!
              (then
                (local.set $tmp (call $lw_alloc_local))
                (local.set $cont_ir (call $lw_alloc_local))
                (return
                  (call $ir_let (local.get $cont_ir) (local.get $a0)
                    (call $ir_let (local.get $tmp) (local.get $a1)
                      (call $ir_if
                        (call $ir_bin (i32.const 13) (call $ir_l (local.get $cont_ir)) (call $ir_l (local.get $tmp)))
                        (call $ir_c (i32.const 0))
                        (call $ir_bin (i32.const 1) (call $ir_l (local.get $cont_ir)) (call $ir_l (local.get $tmp)))))))))
            (if (i32.or (i32.eq (local.get $bop) (i32.const 3)) (i32.eq (local.get $bop) (i32.const 4)))
              (then
                (local.set $tmp (call $lw_alloc_local))
                (local.set $cont_ir (call $lw_alloc_local))
                (return
                  (call $ir_let (local.get $cont_ir) (local.get $a0)
                    (call $ir_let (local.get $tmp) (local.get $a1)
                      (call $ir_if
                        (call $ir_un (i32.const 2) (call $ir_l (local.get $tmp)))
                        (if (result i32) (i32.eq (local.get $bop) (i32.const 4))
                          (then (call $ir_l (local.get $cont_ir)))
                          (else (call $ir_c (i32.const 0))))
                        (call $ir_bin (local.get $bop) (call $ir_l (local.get $cont_ir)) (call $ir_l (local.get $tmp)))))))))
            ;; Safe 2-arg shift (bop=8 shln / bop=9 shrn): n >= 32 -> 0
            (if (i32.or (i32.eq (local.get $bop) (i32.const 8)) (i32.eq (local.get $bop) (i32.const 9)))
              (then
                (local.set $tmp (call $lw_alloc_local))
                (return
                  (call $ir_let (local.get $tmp) (local.get $a1)
                    (call $ir_if
                      (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 32)))
                      (call $ir_c (i32.const 0))
                      (call $ir_bin (local.get $bop) (local.get $a0) (call $ir_l (local.get $tmp))))))))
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
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5A0) (i32.const 3)) ;; pow(a, n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call3 (call $lw_get_rt_u32_pow) (local.get $a0) (local.get $a1) (call $ir_c (i32.const 1)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5A8) (i32.const 4)) ;; log2(n)
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_u32_log2) (local.get $a0) (call $ir_c (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5B0) (i32.const 8)) ;; popcount(n)
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_call1 (call $lw_get_rt_u32_popcount) (local.get $a0) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5B8) (i32.const 3)) ;; ctz(n) = popcount((~n) & (n - 1))
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_call1 (call $lw_get_rt_u32_popcount)
                  (call $ir_bin (i32.const 5)
                    (call $ir_un (i32.const 1) (call $ir_l (local.get $tmp)))
                    (call $ir_bin (i32.const 1) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 1))))
                  (local.get $is_tail))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5C0) (i32.const 5)) ;; clamp(x, lo, hi)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 2)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (local.set $val_ir (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir) (local.get $a1)
                  (call $ir_let (local.get $val_ir) (local.get $a2)
                    (call $ir_if
                      (call $ir_bin (i32.const 12) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)))
                      (call $ir_l (local.get $cont_ir))
                      (call $ir_if
                        (call $ir_bin (i32.const 14) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $val_ir)))
                        (call $ir_l (local.get $val_ir))
                        (call $ir_l (local.get $tmp))))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5C8) (i32.const 6)) ;; divmod(a, b) -> Pair{q, r}
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir) (local.get $a1)
                  (call $ir_if
                    (call $ir_un (i32.const 2) (call $ir_l (local.get $cont_ir)))
                    (call $ir_pair (call $ir_c (i32.const 0)) (call $ir_l (local.get $tmp)))
                    (call $ir_pair
                      (call $ir_bin (i32.const 3) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)))
                      (call $ir_bin (i32.const 4) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir))))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6F8) (i32.const 4)) ;; read(s) -> Maybe<U32/Nat>
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_call1 (call $lw_get_rt_u32_read) (local.get $a0) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA890) (i32.const 8)) ;; add_comm -> erased proof 0
          (then (return (call $ir_c (i32.const 0)))))
      )
    )

    ;; --- Word.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A618) (i32.const 5))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 5)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 5)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA888) (i32.const 4)) ;; Word.zero(n) -> 0
          (then (return (call $ir_c (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA890) (i32.const 8)) ;; Word.add_comm -> 0
          (then (return (call $ir_c (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1C0) (i32.const 6)) ;; Word.to_nat(n, w) -> w & mask(n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0))) ;; n
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0))) ;; w
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_if (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 32)))
                  (local.get $a1)
                  (call $ir_bin (i32.const 5) (local.get $a1)
                    (call $ir_bin (i32.const 1) (call $ir_bin (i32.const 8) (call $ir_c (i32.const 1)) (call $ir_l (local.get $tmp))) (call $ir_c (i32.const 1)))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA100) (i32.const 3)) ;; Word.add(n, a, b) -> (a+b) & mask(n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0))) ;; n
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0))) ;; a
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 2)) (i32.const 0))) ;; b
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir) (call $ir_bin (i32.const 0) (local.get $a1) (local.get $a2))
                  (call $ir_if (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 32)))
                    (call $ir_l (local.get $cont_ir))
                    (call $ir_bin (i32.const 5) (call $ir_l (local.get $cont_ir))
                      (call $ir_bin (i32.const 1) (call $ir_bin (i32.const 8) (call $ir_c (i32.const 1)) (call $ir_l (local.get $tmp))) (call $ir_c (i32.const 1))))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA410) (i32.const 3)) ;; Word.inc(n, w)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir) (call $ir_bin (i32.const 0) (local.get $a1) (call $ir_c (i32.const 1)))
                  (call $ir_if (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 32)))
                    (call $ir_l (local.get $cont_ir))
                    (call $ir_bin (i32.const 5) (call $ir_l (local.get $cont_ir))
                      (call $ir_bin (i32.const 1) (call $ir_bin (i32.const 8) (call $ir_c (i32.const 1)) (call $ir_l (local.get $tmp))) (call $ir_c (i32.const 1))))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA288) (i32.const 3)) ;; Word.not(n, w)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_if (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 32)))
                  (call $ir_un (i32.const 1) (local.get $a1))
                  (call $ir_bin (i32.const 5) (call $ir_un (i32.const 1) (local.get $a1))
                    (call $ir_bin (i32.const 1) (call $ir_bin (i32.const 8) (call $ir_c (i32.const 1)) (call $ir_l (local.get $tmp))) (call $ir_c (i32.const 1)))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA128) (i32.const 3)) ;; Word.and(n, a, b)
          (then (return (call $ir_bin (i32.const 5) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 2)) (i32.const 0))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA130) (i32.const 2)) ;; Word.or(n, a, b)
          (then (return (call $ir_bin (i32.const 6) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 2)) (i32.const 0))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA138) (i32.const 3)) ;; Word.xor(n, a, b)
          (then (return (call $ir_bin (i32.const 7) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 2)) (i32.const 0))))))))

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
            ;; 1-arg U32.shl(a) = a << 1, U32.shr(a) = a >> 1
            (if (i32.and (i32.eq (local.get $argc) (i32.const 1))
                  (i32.or (i32.eq (local.get $bop) (i32.const 8)) (i32.eq (local.get $bop) (i32.const 9))))
              (then
                (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
                (return (call $ir_bin (local.get $bop) (local.get $a0) (call $ir_c (i32.const 1))))))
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
                  (if (result i32) (i32.or (i32.eq (local.get $bop) (i32.const 3)) (i32.eq (local.get $bop) (i32.const 4)))
                    (then
                      (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (i32.const 1)))
                        (if (result i32) (i32.eq (local.get $bop) (i32.const 4))
                          (then (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)))
                          (else (call $ir_c (i32.const 0))))
                        (call $ir_bin (local.get $bop) (call $ir_fld (call $ir_l (i32.const 0)) (i32.const 0)) (call $ir_l (i32.const 1)))))
                    (else
                      (call $ir_new (i32.const 5) (local.get $bop)
                        (call $ir_new (i32.const 11) (call $ir_new (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0) (i32.const 0))
                        (call $ir_new (i32.const 2) (i32.const 1) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0)))))
                (i32.store offset=20 (local.get $val_ir) (local.get $cont_ir))
                (i32.store offset=24 (local.get $val_ir) (i32.const 1))
                (return (call $ir_new (i32.const 14) (local.get $cont_ir) (local.get $a0) (i32.const 1) (i32.const 0)))))
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            ;; Total U32/Nat div (bop=3: b==0 -> 0) and mod (bop=4: b==0 -> a)
            (if (i32.and (i32.eq (local.get $bop) (i32.const 1))
                         (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A090) (i32.const 4))) ;; Nat.sub saturates at 0!
              (then
                (local.set $tmp (call $lw_alloc_local))
                (local.set $cont_ir (call $lw_alloc_local))
                (return
                  (call $ir_let (local.get $cont_ir) (local.get $a0)
                    (call $ir_let (local.get $tmp) (local.get $a1)
                      (call $ir_if
                        (call $ir_bin (i32.const 13) (call $ir_l (local.get $cont_ir)) (call $ir_l (local.get $tmp)))
                        (call $ir_c (i32.const 0))
                        (call $ir_bin (i32.const 1) (call $ir_l (local.get $cont_ir)) (call $ir_l (local.get $tmp)))))))))
            (if (i32.or (i32.eq (local.get $bop) (i32.const 3)) (i32.eq (local.get $bop) (i32.const 4)))
              (then
                (local.set $tmp (call $lw_alloc_local))
                (local.set $cont_ir (call $lw_alloc_local))
                (return
                  (call $ir_let (local.get $cont_ir) (local.get $a0)
                    (call $ir_let (local.get $tmp) (local.get $a1)
                      (call $ir_if
                        (call $ir_un (i32.const 2) (call $ir_l (local.get $tmp)))
                        (if (result i32) (i32.eq (local.get $bop) (i32.const 4))
                          (then (call $ir_l (local.get $cont_ir)))
                          (else (call $ir_c (i32.const 0))))
                        (call $ir_bin (local.get $bop) (call $ir_l (local.get $cont_ir)) (call $ir_l (local.get $tmp)))))))))
            ;; Safe 2-arg shift (bop=8 shln / bop=9 shrn): n >= 32 -> 0
            (if (i32.or (i32.eq (local.get $bop) (i32.const 8)) (i32.eq (local.get $bop) (i32.const 9)))
              (then
                (local.set $tmp (call $lw_alloc_local))
                (return
                  (call $ir_let (local.get $tmp) (local.get $a1)
                    (call $ir_if
                      (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 32)))
                      (call $ir_c (i32.const 0))
                      (call $ir_bin (local.get $bop) (local.get $a0) (call $ir_l (local.get $tmp))))))))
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
          (then (return (call $ir_call1 (call $lw_get_rt_f32_to_u32) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4B0) (i32.const 5)) ;; hypot(x, y)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_f32_hypot) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4B8) (i32.const 4)) ;; lerp(a, b, t) -> t==0?a : (t==1?b : (1-t)*a + t*b)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 2)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (local.set $val_ir (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir) (local.get $a1)
                  (call $ir_let (local.get $val_ir) (local.get $a2)
                    (call $ir_if (call $ir_bin (i32.const 24) (call $ir_l (local.get $val_ir)) (call $ir_c (i32.const 0)))
                      (call $ir_l (local.get $tmp))
                      (call $ir_if (call $ir_bin (i32.const 24) (call $ir_l (local.get $val_ir)) (call $ir_c (i32.const 0x3F800000)))
                        (call $ir_l (local.get $cont_ir))
                        (call $ir_bin (i32.const 20)
                          (call $ir_bin (i32.const 22) (call $ir_bin (i32.const 21) (call $ir_c (i32.const 0x3F800000)) (call $ir_l (local.get $val_ir))) (call $ir_l (local.get $tmp)))
                          (call $ir_bin (i32.const 22) (call $ir_l (local.get $val_ir)) (call $ir_l (local.get $cont_ir))))))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4C0) (i32.const 5)) ;; round
          (then (return (call $ir_call1 (call $lw_get_rt_f32_round) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA788) (i32.const 4)) ;; ceil(x) = -floor(-x)
          (then (return (call $ir_un (i32.const 3) (call $ir_un (i32.const 6) (call $ir_un (i32.const 3) (call $lw_expr (local.get $args_head) (i32.const 0))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA790) (i32.const 5)) ;; trunc(x)
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
                (call $ir_if (call $ir_bin (i32.const 26) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 0)))
                  (call $ir_un (i32.const 3) (call $ir_un (i32.const 6) (call $ir_un (i32.const 3) (call $ir_l (local.get $tmp)))))
                  (call $ir_un (i32.const 6) (call $ir_l (local.get $tmp))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA798) (i32.const 6)) ;; square(x)
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_bin (i32.const 22) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $tmp)))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7A0) (i32.const 2)) ;; pi()
          (then (return (call $ir_c (i32.const 0x40490FDB)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA318) (i32.const 3))  ;; min
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA320) (i32.const 3))) ;; max
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (local.set $bop (select (i32.const 26) (i32.const 28) (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA318) (i32.const 3))))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir) (local.get $a1)
                  (call $ir_if (call $ir_bin (i32.const 25) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $tmp)))
                    (call $ir_l (local.get $cont_ir))
                    (call $ir_if (call $ir_bin (i32.const 25) (call $ir_l (local.get $cont_ir)) (call $ir_l (local.get $cont_ir)))
                      (call $ir_l (local.get $tmp))
                      (call $ir_if (call $ir_bin (local.get $bop) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)))
                        (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir))))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5C0) (i32.const 5)) ;; clamp(x, lo, hi)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 2)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (local.set $val_ir (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir) (local.get $a1)
                  (call $ir_let (local.get $val_ir) (local.get $a2)
                    (call $ir_if (call $ir_bin (i32.const 26) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)))
                      (call $ir_l (local.get $cont_ir))
                      (call $ir_if (call $ir_bin (i32.const 28) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $val_ir)))
                        (call $ir_l (local.get $val_ir)) (call $ir_l (local.get $tmp))))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7A8) (i32.const 3)) ;; exp
          (then (return (call $ir_call1 (call $lw_get_rt_f32_exp) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7B0) (i32.const 3)) ;; log
          (then (return (call $ir_call1 (call $lw_get_rt_f32_log) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5A8) (i32.const 4)) ;; log2
          (then (return (call $ir_bin (i32.const 22) (call $ir_call1 (call $lw_get_rt_f32_log) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0)) (call $ir_c (i32.const 0x3FB8AA3B))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7B8) (i32.const 5)) ;; log10
          (then (return (call $ir_bin (i32.const 22) (call $ir_call1 (call $lw_get_rt_f32_log) (call $lw_expr (local.get $args_head) (i32.const 0)) (i32.const 0)) (call $ir_c (i32.const 0x3EDE5BD9))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5A0) (i32.const 3)) ;; pow(a, b)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_f32_pow) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7C0) (i32.const 3)) ;; sin
          (then (return (call $ir_call1 (call $lw_get_rt_f32_sin) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7C8) (i32.const 3)) ;; cos(x) = sin(x + pi/2)
          (then (return (call $ir_call1 (call $lw_get_rt_f32_sin) (call $ir_bin (i32.const 20) (call $lw_expr (local.get $args_head) (i32.const 0)) (call $ir_c (i32.const 0x3FC90FDB))) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7D0) (i32.const 3)) ;; tan(x) = sin(x)/cos(x)
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_bin (i32.const 23)
                (call $ir_call1 (call $lw_get_rt_f32_sin) (call $ir_l (local.get $tmp)) (i32.const 0))
                (call $ir_call1 (call $lw_get_rt_f32_sin) (call $ir_bin (i32.const 20) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 0x3FC90FDB))) (i32.const 0)))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7D8) (i32.const 4)) ;; sinh(x) = (exp(x) - exp(-x)) * 0.5
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_bin (i32.const 22)
                (call $ir_bin (i32.const 21)
                  (call $ir_call1 (call $lw_get_rt_f32_exp) (call $ir_l (local.get $tmp)) (i32.const 0))
                  (call $ir_call1 (call $lw_get_rt_f32_exp) (call $ir_un (i32.const 3) (call $ir_l (local.get $tmp))) (i32.const 0)))
                (call $ir_c (i32.const 0x3F000000)))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7E0) (i32.const 4)) ;; cosh(x) = (exp(x) + exp(-x)) * 0.5
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_bin (i32.const 22)
                (call $ir_bin (i32.const 20)
                  (call $ir_call1 (call $lw_get_rt_f32_exp) (call $ir_l (local.get $tmp)) (i32.const 0))
                  (call $ir_call1 (call $lw_get_rt_f32_exp) (call $ir_un (i32.const 3) (call $ir_l (local.get $tmp))) (i32.const 0)))
                (call $ir_c (i32.const 0x3F000000)))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7E8) (i32.const 4)) ;; tanh
          (then (return (call $ir_call1 (call $lw_get_rt_f32_tanh) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA800) (i32.const 4)) ;; atan
          (then (return (call $ir_call1 (call $lw_get_rt_f32_atan) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA808) (i32.const 5)) ;; atan2
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_f32_atan2) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7F0) (i32.const 4)) ;; asin(x) = atan2(x, sqrt(1 - x*x))
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_call2 (call $lw_get_rt_f32_atan2) (call $ir_l (local.get $tmp))
                (call $ir_un (i32.const 4) (call $ir_bin (i32.const 21) (call $ir_c (i32.const 0x3F800000)) (call $ir_bin (i32.const 22) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $tmp)))))
                (local.get $is_tail))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA7F8) (i32.const 4)) ;; acos(x) = atan2(sqrt(1 - x*x), x)
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_call2 (call $lw_get_rt_f32_atan2)
                (call $ir_un (i32.const 4) (call $ir_bin (i32.const 21) (call $ir_c (i32.const 0x3F800000)) (call $ir_bin (i32.const 22) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $tmp)))))
                (call $ir_l (local.get $tmp))
                (local.get $is_tail))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6F8) (i32.const 4)) ;; F32.read(s)
          (then (return (call $ir_call1 (call $lw_get_rt_f32_read) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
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
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA880) (i32.const 7)) ;; Array.set.fin(T, r) -> Pair.fst(r)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_fld (local.get $a0) (i32.const 0)))))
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
            ;; Base Array.size(T, a) -> Pair{a, len}; 1-arg Array.len(a) -> len
            (if (i32.and (i32.ge_u (local.get $argc) (i32.const 2))
                         (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA428) (i32.const 4)))
              (then
                (local.set $tmp (call $lw_alloc_local))
                (return
                  (call $ir_let (local.get $tmp) (local.get $a0)
                    (call $ir_pair (call $ir_l (local.get $tmp)) (call $ir_un (i32.const 13) (call $ir_l (local.get $tmp))))))))
            (return (call $ir_new (i32.const 6) (i32.const 13) (local.get $a0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5D8) (i32.const 4)) ;; fork(T, a) -> Pair{a, a}
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_pair (call $ir_l (local.get $tmp)) (call $ir_l (local.get $tmp)))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4C8) (i32.const 4)) ;; join(T, a, b) -> a
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 4) (local.get $a1) (local.get $a0) (i32.const 0) (i32.const 0)))))
        ;; Array.atomic.<op>(a, i, v) or Array.atomic.cas(a, i, x, v) -> Pair{a', old}
        (if (i32.and (i32.ge_u (local.get $sl) (i32.const 7))
                     (call $bytes_eq (local.get $sp) (i32.const 0xA5E0) (i32.const 7))) ;; atomic.
          (then
            (local.set $sp (i32.add (local.get $sp) (i32.const 7)))
            (local.set $sl (i32.sub (local.get $sl) (i32.const 7)))
            (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5F0) (i32.const 3)) ;; cas(a, i, x, v)
              (then
                (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 4))) (i32.const 0)))
                (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
                (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
                (local.set $val_ir (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
                (local.set $tmp (call $lw_alloc_local))      ;; arr
                (local.set $cont_ir (call $lw_alloc_local))  ;; idx % len
                (local.set $bop (call $lw_alloc_local))      ;; old
                (return
                  (call $ir_let (local.get $tmp) (local.get $a0)
                    (call $ir_let (local.get $cont_ir)
                      (call $ir_bin (i32.const 4) (local.get $a1) (call $ir_un (i32.const 13) (call $ir_l (local.get $tmp))))
                      (call $ir_let (local.get $bop)
                        (call $ir_new (i32.const 17) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)) (i32.const 0) (i32.const 0))
                        (call $ir_pair
                          (call $ir_if
                            (call $ir_bin (i32.const 10) (call $ir_l (local.get $bop)) (local.get $a2))
                            (call $ir_new (i32.const 18) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)) (local.get $val_ir) (i32.const 0))
                            (call $ir_l (local.get $tmp)))
                          (call $ir_l (local.get $bop)))))))))
            ;; 3-arg atomic: add, min, max, and, or, xor, exch
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))      ;; arr
            (local.set $cont_ir (call $lw_alloc_local))  ;; idx % len
            (local.set $bop (call $lw_alloc_local))      ;; old
            (local.set $val_ir (local.get $a2))          ;; default: exch -> v
            (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA100) (i32.const 3)) ;; add
              (then (local.set $val_ir (call $ir_bin (i32.const 0) (call $ir_l (local.get $bop)) (local.get $a2)))))
            (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA128) (i32.const 3)) ;; and
              (then (local.set $val_ir (call $ir_bin (i32.const 5) (call $ir_l (local.get $bop)) (local.get $a2)))))
            (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA130) (i32.const 2)) ;; or
              (then (local.set $val_ir (call $ir_bin (i32.const 6) (call $ir_l (local.get $bop)) (local.get $a2)))))
            (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA138) (i32.const 3)) ;; xor
              (then (local.set $val_ir (call $ir_bin (i32.const 7) (call $ir_l (local.get $bop)) (local.get $a2)))))
            (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA318) (i32.const 3)) ;; min
              (then
                (local.set $val_ir
                  (call $ir_if (call $ir_bin (i32.const 12) (call $ir_l (local.get $bop)) (local.get $a2))
                    (call $ir_l (local.get $bop)) (local.get $a2)))))
            (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA320) (i32.const 3)) ;; max
              (then
                (local.set $val_ir
                  (call $ir_if (call $ir_bin (i32.const 14) (call $ir_l (local.get $bop)) (local.get $a2))
                    (call $ir_l (local.get $bop)) (local.get $a2)))))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir)
                  (call $ir_bin (i32.const 4) (local.get $a1) (call $ir_un (i32.const 13) (call $ir_l (local.get $tmp))))
                  (call $ir_let (local.get $bop)
                    (call $ir_new (i32.const 17) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)) (i32.const 0) (i32.const 0))
                    (call $ir_pair
                      (call $ir_new (i32.const 18) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)) (local.get $val_ir) (i32.const 0))
                      (call $ir_l (local.get $bop)))))))))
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
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4E0) (i32.const 3)) ;; Array.map(..., f, a)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0))) ;; f
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0))) ;; a
            (local.set $tmp (call $lw_alloc_local))      ;; src
            (local.set $cont_ir (call $lw_alloc_local))  ;; len
            (local.set $a2 (call $ir_new (i32.const 16) (call $ir_l (local.get $cont_ir)) (call $ir_c (i32.const 0)) (i32.const 0) (i32.const 0))) ;; dst
            (local.set $val_ir (call $ir_l (local.get $tmp)))
            (call $ir_set_next (local.get $a2) (local.get $val_ir))
            (call $ir_set_next (local.get $val_ir) (local.get $a0))
            (local.set $bop (call $ir_c (i32.const 0)))
            (call $ir_set_next (local.get $a0) (local.get $bop))
            (call $ir_set_next (local.get $bop) (call $ir_l (local.get $cont_ir)))
            (return
              (call $ir_let (local.get $tmp) (local.get $a1)
                (call $ir_let (local.get $cont_ir) (call $ir_un (i32.const 13) (call $ir_l (local.get $tmp)))
                  (call $ir_new (i32.const 8) (call $lw_get_rt_arr_map) (local.get $a2) (i32.const 5) (local.get $is_tail)))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6D0) (i32.const 7)) ;; Array.to_list(..., a)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_call3 (call $lw_get_rt_arr_to_list) (call $ir_l (local.get $tmp))
                  (call $ir_un (i32.const 13) (call $ir_l (local.get $tmp)))
                  (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $is_tail))))))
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
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5F8) (i32.const 5)) ;; IO.write(s)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_un (i32.const 12) (call $ir_call1 (call $lw_get_rt_str_strip_nl) (local.get $a0) (i32.const 0))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA620) (i32.const 3)) ;; IO.die(s)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 4) (call $ir_un (i32.const 12) (local.get $a0)) (call $ir_new (i32.const 22) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0) (i32.const 0)))))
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
            (if (i32.eq (local.get $argc) (i32.const 1))
              (then (return (call $lw_curry_fn (call $lw_get_rt_str_eq) (local.get $a0) (i32.const 1)))))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_str_eq) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4C8) (i32.const 4)) ;; join(xs, sep)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_str_join) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA688) (i32.const 5))  ;; order
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA420) (i32.const 3))) ;; cmp -> Cmp (LT=13/EQ=14/GT=15)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (call $ir_call2 (call $lw_get_rt_str_cmp) (local.get $a0) (local.get $a1) (i32.const 0))
                (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (local.get $tmp)))
                  (call $ir_new (i32.const 10) (i32.const 13) (i32.const 0) (i32.const 0) (i32.const 0))
                  (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 1)))
                    (call $ir_new (i32.const 10) (i32.const 14) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_new (i32.const 10) (i32.const 15) (i32.const 0) (i32.const 0) (i32.const 0))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA190) (i32.const 5)) ;; is_lt -> cmp == 0
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_un (i32.const 2) (call $ir_call2 (call $lw_get_rt_str_cmp) (local.get $a0) (local.get $a1) (i32.const 0))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA198) (i32.const 5)) ;; is_le -> cmp <= 1
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_bin (i32.const 13) (call $ir_call2 (call $lw_get_rt_str_cmp) (local.get $a0) (local.get $a1) (i32.const 0)) (call $ir_c (i32.const 1))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1A0) (i32.const 5)) ;; is_gt -> cmp == 2
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_bin (i32.const 10) (call $ir_call2 (call $lw_get_rt_str_cmp) (local.get $a0) (local.get $a1) (i32.const 0)) (call $ir_c (i32.const 2))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1A8) (i32.const 5)) ;; is_ge -> cmp >= 1
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_bin (i32.const 15) (call $ir_call2 (call $lw_get_rt_str_cmp) (local.get $a0) (local.get $a1) (i32.const 0)) (call $ir_c (i32.const 1))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA490) (i32.const 8)) ;; is_empty(s)
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_new (i32.const 21) (local.get $a0) (i32.const 0) (i32.const 0) (i32.const 0))) (call $ir_c (i32.const 10))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4D8) (i32.const 7)) ;; reverse(s)
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_str_rev) (local.get $a0) (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA668) (i32.const 11)) ;; starts_with(s, p)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_str_starts_with) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA678) (i32.const 9)) ;; ends_with(s, p)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_str_ends_with) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA550) (i32.const 8)) ;; contains(s, p)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (if (i32.eq (local.get $argc) (i32.const 1))
              (then (return (call $lw_curry_fn (call $lw_get_rt_str_contains) (local.get $a0) (i32.const 1)))))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_str_contains) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA630) (i32.const 4)) ;; take(s, n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_str_take) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA638) (i32.const 4)) ;; drop(s, n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_str_drop) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA238) (i32.const 3)) ;; get(s, n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_str_get) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6D0) (i32.const 7)) ;; to_list(s)
          (then (return (call $ir_call1 (call $lw_get_rt_str_to_list) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6D8) (i32.const 9)) ;; from_list(cs)
          (then (return (call $ir_call1 (call $lw_get_rt_str_from_list) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4D0) (i32.const 6)) ;; concat(xs)
          (then (return (call $ir_call1 (call $lw_get_rt_str_concat) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA690) (i32.const 5)) ;; split(s, sep)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call4 (call $lw_get_rt_str_split) (local.get $a0) (local.get $a1)
              (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA698) (i32.const 5)) ;; lines(s)
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_call4 (call $lw_get_rt_str_split) (local.get $a0) (call $ir_c (i32.const 10))
              (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))
              (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6A0) (i32.const 6)) ;; repeat(s, n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call3 (call $lw_get_rt_str_repeat) (local.get $a0) (local.get $a1)
              (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6E8) (i32.const 8)) ;; to_upper(s)
          (then (return (call $ir_call2 (call $lw_get_rt_str_case) (call $lw_expr (local.get $args_head) (i32.const 0)) (call $ir_c (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6F0) (i32.const 8)) ;; to_lower(s)
          (then (return (call $ir_call2 (call $lw_get_rt_str_case) (call $lw_expr (local.get $args_head) (i32.const 0)) (call $ir_c (i32.const 1)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6B0) (i32.const 10)) ;; trim_start(s)
          (then (return (call $ir_call1 (call $lw_get_rt_str_trim_start) (call $lw_expr (local.get $args_head) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6C0) (i32.const 8)) ;; trim_end(s) = rev(trim_start(rev(s)))
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_str_rev)
              (call $ir_call1 (call $lw_get_rt_str_trim_start)
                (call $ir_call2 (call $lw_get_rt_str_rev) (local.get $a0) (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                (i32.const 0))
              (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))
              (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6C8) (i32.const 5)) ;; quote(s)
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return
              (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA3C8) (i32.const 1))
                (call $ir_bin (i32.const 40)
                  (call $ir_call1 (call $lw_get_rt_str_quote_go) (local.get $a0) (i32.const 0))
                  (call $lw_str_lit (i32.const 0xA3C8) (i32.const 1)))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6A8) (i32.const 4)) ;; trim(s) = rev(trim_start(rev(trim_start(s))))
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_str_rev)
              (call $ir_call1 (call $lw_get_rt_str_trim_start)
                (call $ir_call2 (call $lw_get_rt_str_rev)
                  (call $ir_call1 (call $lw_get_rt_str_trim_start) (local.get $a0) (i32.const 0))
                  (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)) (i32.const 0))
                (i32.const 0))
              (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))
              (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6C8) (i32.const 5)) ;; quote(s)
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (return
              (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA3C8) (i32.const 1))
                (call $ir_bin (i32.const 40)
                  (call $ir_call1 (call $lw_get_rt_str_quote_go) (local.get $a0) (i32.const 0))
                  (call $lw_str_lit (i32.const 0xA3C8) (i32.const 1)))))))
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
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA5D0) (i32.const 8)) ;; full_add(a, b, c) -> Pair{a^b^c, (a&b)|(c&(a^b))}
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 2)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (local.set $val_ir (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir) (local.get $a1)
                  (call $ir_let (local.get $val_ir) (local.get $a2)
                    (call $ir_pair
                      (call $ir_bin (i32.const 7) (call $ir_bin (i32.const 7) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir))) (call $ir_l (local.get $val_ir)))
                      (call $ir_bin (i32.const 6)
                        (call $ir_bin (i32.const 5) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)))
                        (call $ir_bin (i32.const 5) (call $ir_l (local.get $val_ir))
                          (call $ir_bin (i32.const 7) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir))))))))))))
      )
    )

    ;; --- Bit.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A610) (i32.const 4))
      (then (return (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (local.get $is_tail)))))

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
                (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA270) (i32.const 4))  ;; pure
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA878) (i32.const 4))) ;; some
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 10) (i32.const 6) (local.get $a0) (i32.const 1) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4E0) (i32.const 3)) ;; Maybe.map(..., f, m)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a1)
                (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (local.get $tmp))) (call $ir_c (i32.const 6)))
                  (call $ir_new (i32.const 10) (i32.const 6)
                    (call $ir_new (i32.const 9) (local.get $a0) (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 0)) (i32.const 1) (i32.const 0))
                    (i32.const 1) (i32.const 0))
                  (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA130) (i32.const 2)) ;; Maybe.or(..., m, n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (local.get $tmp))) (call $ir_c (i32.const 6)))
                  (call $ir_l (local.get $tmp)) (local.get $a1))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA268) (i32.const 4)) ;; Maybe.bind(..., m, f)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (local.get $tmp))) (call $ir_c (i32.const 6)))
                  (call $ir_new (i32.const 9) (local.get $a1) (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 0)) (i32.const 1) (local.get $is_tail))
                  (call $ir_new (i32.const 10) (i32.const 5) (i32.const 0) (i32.const 0) (i32.const 0)))))))))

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
                (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA270) (i32.const 4)) ;; Result.pure(..., x) -> Done{x}
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 10) (i32.const 17) (local.get $a0) (i32.const 1) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4E0) (i32.const 3)) ;; Result.map(..., f, r)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a1)
                (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (local.get $tmp))) (call $ir_c (i32.const 17)))
                  (call $ir_new (i32.const 10) (i32.const 17)
                    (call $ir_new (i32.const 9) (local.get $a0) (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 0)) (i32.const 1) (i32.const 0))
                    (i32.const 1) (i32.const 0))
                  (call $ir_l (local.get $tmp)))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA130) (i32.const 2)) ;; Result.or(..., r, alt)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (local.get $tmp))) (call $ir_c (i32.const 17)))
                  (call $ir_l (local.get $tmp)) (local.get $a1))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA268) (i32.const 4)) ;; Result.bind(..., r, f)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (local.get $tmp))) (call $ir_c (i32.const 17)))
                  (call $ir_new (i32.const 9) (local.get $a1) (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 0)) (i32.const 1) (local.get $is_tail))
                  (call $ir_l (local.get $tmp)))))))))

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
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA280) (i32.const 6)) ;; append(..., xs, ys)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_new (i32.const 8) (call $lw_get_rt_list_cat) (local.get $a0) (i32.const 2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA4D0) (i32.const 6)) ;; concat(..., xss) -> flatten!
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call1 (call $lw_get_rt_list_concat) (local.get $a0) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA628) (i32.const 4)) ;; last(..., xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call1 (call $lw_get_rt_list_last) (local.get $a0) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA630) (i32.const 4)) ;; take(..., xs, n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_list_take) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA638) (i32.const 4)) ;; drop(..., xs, n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_list_drop) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA640) (i32.const 5)) ;; range(n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_list_range) (local.get $a0) (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA648) (i32.const 9)) ;; replicate(..., n, x)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call3 (call $lw_get_rt_list_rep) (local.get $a0) (local.get $a1) (call $ir_new (i32.const 10) (i32.const 2) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA550) (i32.const 8)) ;; contains(..., eq, xs, x)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call3 (call $lw_get_rt_list_contains) (local.get $a0) (local.get $a1) (local.get $a2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA658) (i32.const 4)) ;; sort(..., le, xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_list_sort) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA660) (i32.const 8)) ;; for_each(..., f, xs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_list_for_each) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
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
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA880) (i32.const 7)) ;; Array.set.fin(T, r) -> Pair.fst(r)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_fld (local.get $a0) (i32.const 0)))))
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
            (return (call $ir_bin (i32.const 10) (local.get $a0) (local.get $a1)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4)) ;; show(c) -> SCon{c, SNil{}}
          (then
            (local.set $a0 (call $lw_expr (local.get $args_head) (i32.const 0)))
            (call $ir_set_next (local.get $a0) (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0)))
            (return (call $ir_new (i32.const 10) (i32.const 11) (local.get $a0) (i32.const 2) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA420) (i32.const 3)) ;; cmp(a, b) -> LT/EQ/GT
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir) (local.get $a1)
                  (call $ir_if (call $ir_bin (i32.const 12) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)))
                    (call $ir_new (i32.const 10) (i32.const 13) (i32.const 0) (i32.const 0) (i32.const 0))
                    (call $ir_if (call $ir_bin (i32.const 10) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)))
                      (call $ir_new (i32.const 10) (i32.const 14) (i32.const 0) (i32.const 0) (i32.const 0))
                      (call $ir_new (i32.const 10) (i32.const 15) (i32.const 0) (i32.const 0) (i32.const 0)))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA700) (i32.const 8)) ;; is_digit
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_bin (i32.const 16)
                (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 48)))
                (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 57))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA720) (i32.const 8)) ;; is_upper
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_bin (i32.const 16)
                (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 65)))
                (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 90))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA728) (i32.const 8)) ;; is_lower
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_bin (i32.const 16)
                (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 97)))
                (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 122))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA708) (i32.const 8)) ;; is_alpha
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_bin (i32.const 17)
                (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 65))) (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 90))))
                (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 97))) (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 122)))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA710) (i32.const 8)) ;; is_alnum
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_bin (i32.const 17)
                (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 48))) (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 57))))
                (call $ir_bin (i32.const 17)
                  (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 65))) (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 90))))
                  (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 97))) (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 122))))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA718) (i32.const 8)) ;; is_space
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_bin (i32.const 17)
                (call $ir_bin (i32.const 10) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 32)))
                (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 9))) (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 13)))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6E8) (i32.const 8)) ;; to_upper
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_if
                (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 97))) (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 122))))
                (call $ir_bin (i32.const 1) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 32)))
                (call $ir_l (local.get $tmp)))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6F0) (i32.const 8)) ;; to_lower
          (then
            (local.set $tmp (call $lw_alloc_local))
            (return (call $ir_let (local.get $tmp) (call $lw_expr (local.get $args_head) (i32.const 0))
              (call $ir_if
                (call $ir_bin (i32.const 16) (call $ir_bin (i32.const 15) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 65))) (call $ir_bin (i32.const 13) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 90))))
                (call $ir_bin (i32.const 0) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 32)))
                (call $ir_l (local.get $tmp)))))))
        (return (call $lw_expr (local.get $args_head) (local.get $is_tail)))))

    ;; --- Map.* ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A730) (i32.const 4))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 4)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 4)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA228) (i32.const 3)) ;; Map.new -> MTip
          (then (return (call $ir_new (i32.const 10) (i32.const 18) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA240) (i32.const 3)) ;; Map.set(..., m, k, v)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call3 (call $lw_get_rt_map_set) (local.get $a0) (local.get $a1) (local.get $a2) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA238) (i32.const 3)) ;; Map.get(..., d, m, k) -> Pair{m, v}
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 3))) (i32.const 0))) ;; d
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0))) ;; m
            (local.set $a2 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0))) ;; k
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a1)
                (call $ir_let (local.get $cont_ir) (call $ir_call2 (call $lw_get_rt_map_lookup) (call $ir_l (local.get $tmp)) (local.get $a2) (i32.const 0))
                  (call $ir_pair (call $ir_l (local.get $tmp))
                    (call $ir_if (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_l (local.get $cont_ir))) (call $ir_c (i32.const 6)))
                      (call $ir_fld (call $ir_l (local.get $cont_ir)) (i32.const 0))
                      (local.get $a0))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA750) (i32.const 3)) ;; Map.has(..., m, k) -> Pair{m, Bool}
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_pair (call $ir_l (local.get $tmp))
                  (call $ir_bin (i32.const 10)
                    (call $ir_tag (call $ir_call2 (call $lw_get_rt_map_lookup) (call $ir_l (local.get $tmp)) (local.get $a1) (i32.const 0)))
                    (call $ir_c (i32.const 6))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA758) (i32.const 3)) ;; Map.pop(..., m, k) -> Pair{m', Maybe<V>}
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (local.set $cont_ir (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_let (local.get $cont_ir) (local.get $a1)
                  (call $ir_pair
                    (call $ir_call2 (call $lw_get_rt_map_del) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)) (i32.const 0))
                    (call $ir_call2 (call $lw_get_rt_map_lookup) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $cont_ir)) (i32.const 0))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA760) (i32.const 3)) ;; Map.del(..., m, k)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_map_del) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA428) (i32.const 4)) ;; Map.size(..., m)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_map_size) (local.get $a0) (call $ir_c (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA768) (i32.const 5)) ;; Map.union(..., m, n)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 2))) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_map_union) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6D0) (i32.const 7)) ;; Map.to_list(..., m)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_map_to_list) (local.get $a0) (call $ir_c (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA770) (i32.const 4)) ;; Map.keys(..., m)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_map_to_list) (local.get $a0) (call $ir_c (i32.const 1)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA778) (i32.const 6)) ;; Map.values(..., m)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_map_to_list) (local.get $a0) (call $ir_c (i32.const 2)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6D8) (i32.const 9)) ;; Map.from_list(..., kvs)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.sub (local.get $argc) (i32.const 1))) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_map_from_list) (local.get $a0) (call $ir_new (i32.const 10) (i32.const 18) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA780) (i32.const 3)) ;; Map.bit(key, pos)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_map_bit) (local.get $a0) (local.get $a1) (local.get $is_tail)))))))

    ;; --- Set.* (backed by Map<&2, Unit>) ---
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A870) (i32.const 4))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 4)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 4)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA228) (i32.const 3)) ;; Set.new
          (then (return (call $ir_new (i32.const 10) (i32.const 18) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA100) (i32.const 3)) ;; Set.add(s, k)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call3 (call $lw_get_rt_map_set) (local.get $a0) (local.get $a1) (call $ir_c (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA750) (i32.const 3)) ;; Set.has(s, k) -> Pair{s, Bool}
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (local.set $tmp (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (local.get $a0)
                (call $ir_pair (call $ir_l (local.get $tmp))
                  (call $ir_bin (i32.const 10) (call $ir_tag (call $ir_call2 (call $lw_get_rt_map_lookup) (call $ir_l (local.get $tmp)) (local.get $a1) (i32.const 0))) (call $ir_c (i32.const 6))))))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA760) (i32.const 3)) ;; Set.del(s, k)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_map_del) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA428) (i32.const 4)) ;; Set.size(s)
          (then (return (call $ir_call2 (call $lw_get_rt_map_size) (call $lw_expr (local.get $args_head) (i32.const 0)) (call $ir_c (i32.const 0)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA768) (i32.const 5)) ;; Set.union(a, b)
          (then
            (local.set $a0 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 0)) (i32.const 0)))
            (local.set $a1 (call $lw_expr (call $lw_list_nth (local.get $args_head) (i32.const 1)) (i32.const 0)))
            (return (call $ir_call2 (call $lw_get_rt_map_union) (local.get $a0) (local.get $a1) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6D0) (i32.const 7)) ;; Set.to_list(s)
          (then (return (call $ir_call2 (call $lw_get_rt_map_to_list) (call $lw_expr (local.get $args_head) (i32.const 0)) (call $ir_c (i32.const 1)) (local.get $is_tail)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA6D8) (i32.const 9)) ;; Set.from_list(ks)
          (then (return (call $ir_call2 (call $lw_get_rt_set_from_list) (call $lw_expr (local.get $args_head) (i32.const 0)) (call $ir_new (i32.const 10) (i32.const 18) (i32.const 0) (i32.const 0) (i32.const 0)) (local.get $is_tail)))))))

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
        ;; Unboxed Char/U32/F32: Chr{c} / U32{w} / F32{w} -> match inner pat against val
        (if (i32.or (call $lw_sym_eq (local.get $sym) (i32.const 0xA3F8) (i32.const 3)) ;; Chr
            (i32.or (call $lw_sym_eq (local.get $sym) (i32.const 0xA380) (i32.const 3)) ;; U32
                    (call $lw_sym_eq (local.get $sym) (i32.const 0xA388) (i32.const 3)))) ;; F32
          (then
            (local.set $fields (call $lw_ast_b (local.get $pat)))
            (if (i32.ne (local.get $fields) (i32.const 0))
              (then
                (return
                  (call $lw_match_pat (local.get $fields) (local.get $val_ir)
                    (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))
            (return (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))
        ;; Unboxed Word: WNil{} -> unconditional match; WCon{head, tail} -> head = val & 1, tail = val >> 1
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA600) (i32.const 4)) ;; WNil
          (then
            (return (call $lw_match_cont (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail)))))
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA608) (i32.const 4)) ;; WCon{h, t}
          (then
            (local.set $tmp (call $lw_alloc_local))
            (local.set $lidx (call $lw_alloc_local)) ;; synthetic pair holding (val & 1, val >> 1)
            (local.set $fields (call $lw_ast_b (local.get $pat)))
            (local.set $sub_val
              (call $ir_pair
                (call $ir_bin (i32.const 5) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 1)))
                (call $ir_bin (i32.const 9) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 1)))))
            (local.set $then_ir
              (call $ir_let (local.get $lidx) (local.get $sub_val)
                (call $lw_match_fields (local.get $fields) (local.get $lidx) (i32.const 0)
                  (local.get $cont_kind) (local.get $arg1) (local.get $arg2) (local.get $arg3) (local.get $else_ir) (local.get $is_tail))))
            (global.set $lw_scope_len (local.get $saved_scope))
            (return (call $ir_let (local.get $tmp) (local.get $val_ir) (local.get $then_ir)))))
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

  ;; Wrap a 1-arg or 2-arg builtin symbol as a first-class curried closure (returns 0 if not a builtin)
  (func $lw_builtin_as_val (param $sym i32) (result i32)
    (local $ptr i32) (local $len i32) (local $sp i32) (local $sl i32)
    (local $fid i32) (local $bop i32) (local $body i32) (local $tmp i32) (local $cur i32)
    (local.set $ptr (call $sym_ptr (local.get $sym)))
    (local.set $len (call $sym_len (local.get $sym)))
    ;; U32.* or Nat.*
    (if (i32.or (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A080) (i32.const 4))
                (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A090) (i32.const 4)))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 4)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 4)))
        ;; 1-arg: show, inc, dec, not, is_zero
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4)) ;; show
          (then
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
            (drop (call $lw_rt_finish (local.get $fid) (i32.const 1) (call $ir_un (i32.const 9) (call $ir_l (i32.const 0)))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA410) (i32.const 3)) ;; inc
          (then
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
            (drop (call $lw_rt_finish (local.get $fid) (i32.const 1) (call $ir_bin (i32.const 0) (call $ir_l (i32.const 0)) (call $ir_c (i32.const 1)))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))
        ;; 2-arg binops
        (local.set $bop (i32.const -1))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA100) (i32.const 3)) (then (local.set $bop (i32.const 0))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA108) (i32.const 3)) (then (local.set $bop (i32.const 1))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA110) (i32.const 3)) (then (local.set $bop (i32.const 2))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA118) (i32.const 3)) (then (local.set $bop (i32.const 3))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA120) (i32.const 3)) (then (local.set $bop (i32.const 4))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA128) (i32.const 3)) (then (local.set $bop (i32.const 5))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA130) (i32.const 2)) (then (local.set $bop (i32.const 6))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA138) (i32.const 3)) (then (local.set $bop (i32.const 7))))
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
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
            (if (i32.or (i32.eq (local.get $bop) (i32.const 3)) (i32.eq (local.get $bop) (i32.const 4)))
              (then
                (drop (call $lw_rt_finish (local.get $fid) (i32.const 2)
                  (call $ir_if (call $ir_un (i32.const 2) (call $ir_l (i32.const 1)))
                    (if (result i32) (i32.eq (local.get $bop) (i32.const 4))
                      (then (call $ir_l (i32.const 0)))
                      (else (call $ir_c (i32.const 0))))
                    (call $ir_bin (local.get $bop) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)))))))
              (else
                (drop (call $lw_rt_finish (local.get $fid) (i32.const 2) (call $ir_bin (local.get $bop) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)))))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))))
    ;; F32.*
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A088) (i32.const 4))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 4)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 4)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4))
          (then (return (call $lw_curry_fn (call $lw_get_rt_f32_show) (i32.const 0) (i32.const 0)))))))
    ;; Bool.*
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A0B0) (i32.const 5))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 5)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 5)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4)) ;; Bool.show
          (then
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
            (drop (call $lw_rt_finish (local.get $fid) (i32.const 1) (call $ir_un (i32.const 10) (call $ir_l (i32.const 0)))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA288) (i32.const 3)) ;; Bool.not
          (then
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
            (drop (call $lw_rt_finish (local.get $fid) (i32.const 1) (call $ir_un (i32.const 2) (call $ir_l (i32.const 0)))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))))
    ;; String.*
    (if (call $lw_sym_has_prefix (local.get $sym) (i32.const 0x0000A0A8) (i32.const 7))
      (then
        (local.set $sp (i32.add (local.get $ptr) (i32.const 7)))
        (local.set $sl (i32.sub (local.get $len) (i32.const 7)))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1D0) (i32.const 4)) ;; String.show (identity)
          (then
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 1) (i32.const 4)))
            (drop (call $lw_rt_finish (local.get $fid) (i32.const 1) (call $ir_l (i32.const 0))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))
        (if (i32.or (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA150) (i32.const 2))
                    (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA180) (i32.const 5))) ;; eq
          (then (return (call $lw_curry_fn (call $lw_get_rt_str_eq) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA280) (i32.const 6)) ;; append
          (then
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
            (drop (call $lw_rt_finish (local.get $fid) (i32.const 2) (call $ir_bin (i32.const 40) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA198) (i32.const 5)) ;; is_le
          (then
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
            (drop (call $lw_rt_finish (local.get $fid) (i32.const 2)
              (call $ir_bin (i32.const 13) (call $ir_call2 (call $lw_get_rt_str_cmp) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)) (i32.const 0)) (call $ir_c (i32.const 1)))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA190) (i32.const 5)) ;; is_lt
          (then
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
            (drop (call $lw_rt_finish (local.get $fid) (i32.const 2)
              (call $ir_un (i32.const 2) (call $ir_call2 (call $lw_get_rt_str_cmp) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)) (i32.const 0)))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1A8) (i32.const 5)) ;; is_ge
          (then
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
            (drop (call $lw_rt_finish (local.get $fid) (i32.const 2)
              (call $ir_bin (i32.const 15) (call $ir_call2 (call $lw_get_rt_str_cmp) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)) (i32.const 0)) (call $ir_c (i32.const 1)))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))
        (if (call $lw_slice_eq (local.get $sp) (local.get $sl) (i32.const 0xA1A0) (i32.const 5)) ;; is_gt
          (then
            (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 2) (i32.const 4)))
            (drop (call $lw_rt_finish (local.get $fid) (i32.const 2)
              (call $ir_bin (i32.const 10) (call $ir_call2 (call $lw_get_rt_str_cmp) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)) (i32.const 0)) (call $ir_c (i32.const 2)))))
            (return (call $lw_curry_fn (local.get $fid) (i32.const 0) (i32.const 0)))))))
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
        ;; 4. Builtin function used as first-class value (e.g. F32.show, U32.show, Nat.show, U32.is_le, String.is_le, ...)
        (local.set $res (call $lw_builtin_as_val (local.get $a)))
        (if (i32.ne (local.get $res) (i32.const 0))
          (then (return (local.get $res))))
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
        ;; WNil{} -> 0; WCon{h, t} -> (t << 1) | (h & 1)
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA600) (i32.const 4)) ;; WNil
          (then (return (call $ir_c (i32.const 0)))))
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA608) (i32.const 4)) ;; WCon{h, t}
          (then
            (return
              (call $ir_bin (i32.const 6)
                (call $ir_bin (i32.const 8) (call $lw_expr (call $lw_list_nth (local.get $b) (i32.const 1)) (i32.const 0)) (call $ir_c (i32.const 1)))
                (call $ir_bin (i32.const 5) (call $lw_expr (call $lw_list_nth (local.get $b) (i32.const 0)) (i32.const 0)) (call $ir_c (i32.const 1)))))))
        ;; ALeaf{v} -> 1-element flat array!
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA4F8) (i32.const 5)) ;; ALeaf
          (then
            (return (call $ir_new (i32.const 15) (call $lw_expr (local.get $b) (i32.const 0)) (i32.const 1) (i32.const 0) (i32.const 0)))))
        ;; ANode{xs, ys} -> flat array concatenation!
        (if (call $lw_sym_eq (local.get $a) (i32.const 0xA500) (i32.const 5)) ;; ANode
          (then
            (return
              (call $ir_call2 (call $lw_get_rt_arr_join)
                (call $lw_expr (call $lw_list_nth (local.get $b) (i32.const 0)) (i32.const 0))
                (call $lw_expr (call $lw_list_nth (local.get $b) (i32.const 1)) (i32.const 0))
                (local.get $is_tail)))))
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
            (if (i32.eq (local.get $a) (i32.const 57)) ;; f32 % -> a - floor(a/b)*b
              (then
                (local.set $tmp (call $lw_alloc_local))
                (local.set $lidx (call $lw_alloc_local))
                (return
                  (call $ir_let (local.get $tmp) (call $lw_expr (local.get $b) (i32.const 0))
                    (call $ir_let (local.get $lidx) (call $lw_expr (local.get $c) (i32.const 0))
                      (call $ir_bin (i32.const 21)
                        (call $ir_l (local.get $tmp))
                        (call $ir_bin (i32.const 22)
                          (call $ir_un (i32.const 6) (call $ir_bin (i32.const 23) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $lidx))))
                          (call $ir_l (local.get $lidx)))))))))
            (if (i32.eq (local.get $a) (i32.const 63)) (then (local.set $bop (i32.const 24)))) ;; f32 ==
            (if (i32.eq (local.get $a) (i32.const 64)) (then (local.set $bop (i32.const 25)))) ;; f32 !=
            (if (i32.eq (local.get $a) (i32.const 65)) (then (local.set $bop (i32.const 26)))) ;; f32 <
            (if (i32.eq (local.get $a) (i32.const 66)) (then (local.set $bop (i32.const 27)))) ;; f32 <=
            (if (i32.eq (local.get $a) (i32.const 67)) (then (local.set $bop (i32.const 28)))) ;; f32 >
            (if (i32.eq (local.get $a) (i32.const 68)) (then (local.set $bop (i32.const 29)))))) ;; f32 >=
        ;; Total U32/Nat div (bop=3: b==0 -> 0) and mod (bop=4: b==0 -> a)
        (if (i32.or (i32.eq (local.get $bop) (i32.const 3)) (i32.eq (local.get $bop) (i32.const 4)))
          (then
            (local.set $tmp (call $lw_alloc_local))
            (local.set $lidx (call $lw_alloc_local))
            (return
              (call $ir_let (local.get $tmp) (call $lw_expr (local.get $b) (i32.const 0))
                (call $ir_let (local.get $lidx) (call $lw_expr (local.get $c) (i32.const 0))
                  (call $ir_if
                    (call $ir_un (i32.const 2) (call $ir_l (local.get $lidx)))
                    (if (result i32) (i32.eq (local.get $bop) (i32.const 4))
                      (then (call $ir_l (local.get $tmp)))
                      (else (call $ir_c (i32.const 0))))
                    (call $ir_bin (local.get $bop) (call $ir_l (local.get $tmp)) (call $ir_l (local.get $lidx)))))))))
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

    ;; E_ARR_GET (31): a=arr, b=idx -> Pair{arr, arr_get(arr, idx % len)}
    (if (i32.eq (local.get $tag) (i32.const 31))
      (then
        (local.set $tmp (call $lw_alloc_local))
        (return
          (call $ir_let (local.get $tmp) (call $lw_expr (local.get $a) (i32.const 0))
            (call $ir_pair (call $ir_l (local.get $tmp))
              (call $ir_new (i32.const 17) (call $ir_l (local.get $tmp))
                (call $ir_bin (i32.const 4) (call $lw_expr (local.get $b) (i32.const 0)) (call $ir_un (i32.const 13) (call $ir_l (local.get $tmp))))
                (i32.const 0) (i32.const 0)))))))

    ;; E_ARR_SET (32): a=arr, b=idx, c=val -> arr_set(arr, idx % len, val)
    (if (i32.eq (local.get $tag) (i32.const 32))
      (then
        (local.set $tmp (call $lw_alloc_local))
        (return
          (call $ir_let (local.get $tmp) (call $lw_expr (local.get $a) (i32.const 0))
            (call $ir_new (i32.const 18) (call $ir_l (local.get $tmp))
              (call $ir_bin (i32.const 4) (call $lw_expr (local.get $b) (i32.const 0)) (call $ir_un (i32.const 13) (call $ir_l (local.get $tmp))))
              (call $lw_expr (local.get $c) (i32.const 0)) (i32.const 0))))))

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
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA738) (i32.const 4)) (i32.const 18) (i32.const 0) (i32.const 0)) ;; MTip
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA740) (i32.const 5)) (i32.const 19) (i32.const 2) (i32.const 0)) ;; MLeaf
    (call $lw_reg_ctor (call $sym_intern (i32.const 0xA748) (i32.const 5)) (i32.const 20) (i32.const 3) (i32.const 0)) ;; MNode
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

  ;; Find D_DEF AST node by name symbol
  (func $lw_find_def_decl (param $sym i32) (result i32)
    (local $d i32)
    (local.set $d (global.get $lw_decls))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $d)))
        (if (i32.and (i32.eq (call $lw_ast_tag (local.get $d)) (i32.const 1))
                     (i32.eq (call $lw_ast_a (local.get $d)) (local.get $sym)))
          (then (return (local.get $d))))
        (local.set $d (call $lw_ast_next (local.get $d)))
        (br $lp)))
    (i32.const 0)
  )

  ;; Substitute a type param E_VAR against D_TYPE's params_head and call-site targs_head
  (func $lw_subst_ty (param $fty i32) (param $params_head i32) (param $targs_head i32) (result i32)
    (local $p i32) (local $a i32) (local $fsym i32)
    (if (i32.or (i32.eqz (local.get $fty)) (i32.eqz (local.get $targs_head))) (then (return (local.get $fty))))
    (if (i32.ne (call $lw_ast_tag (local.get $fty)) (i32.const 10)) (then (return (local.get $fty))))
    (local.set $fsym (call $lw_ast_a (local.get $fty)))
    (local.set $p (local.get $params_head))
    (local.set $a (local.get $targs_head))
    (block $done
      (loop $lp
        (br_if $done (i32.or (i32.eqz (local.get $p)) (i32.eqz (local.get $a))))
        (if (i32.eq (call $lw_ast_a (local.get $p)) (local.get $fsym))
          (then (return (local.get $a))))
        (local.set $p (call $lw_ast_next (local.get $p)))
        (local.set $a (call $lw_ast_next (local.get $a)))
        (br $lp)))
    (local.get $fty)
  )

  ;; Format user ADT value of D_TYPE `dt` with optional `targs_head` up to nesting depth `depth`
  (func $lw_format_adt (param $val_ir i32) (param $dt i32) (param $targs_head i32) (param $depth i32) (result i32)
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
                (call $lw_subst_ty (call $lw_ast_b (local.get $f)) (call $lw_ast_b (local.get $dt)) (local.get $targs_head))
                (i32.const 0) (i32.sub (local.get $depth) (i32.const 1))))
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

  ;; Extract (t1, t2) if ty_ast is a pair-like type (A & B, Pair(A,B), Sigma<...,A,_=>B>, E_ALL)
  ;; Writes t2 into local or returns 1 if pair-like; simpler: direct helper $lw_format_pair_elems(val, t1, t2, depth)
  (func $lw_format_pair_elems (param $val_ir i32) (param $t1 i32) (param $t2 i32) (param $depth i32) (result i32)
    (local $tmp i32)
    (local $f1 i32)
    (local $f2 i32)
    (local $sym i32)
    (local $args i32)
    (local $sub1 i32)
    (local $sub2 i32)
    (local.set $tmp (call $lw_alloc_local))
    (local.set $f1 (call $lw_format_val_d (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 0)) (local.get $t1) (i32.const 0) (local.get $depth)))
    (local.set $f2 (i32.const 0))
    ;; Right-flatten if t2 is A & B, Pair(A, B), or Sigma<..., A, _ => B>
    (if (i32.ne (local.get $t2) (i32.const 0))
      (then
        (if (i32.and (i32.eq (call $lw_ast_tag (local.get $t2)) (i32.const 23)) (i32.eq (call $lw_ast_a (local.get $t2)) (i32.const 58)))
          (then
            (local.set $f2 (call $lw_format_pair_elems (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 1))
              (call $lw_ast_b (local.get $t2)) (call $lw_ast_c (local.get $t2)) (local.get $depth)))))
        (if (i32.and (i32.eqz (local.get $f2))
              (i32.and (i32.eq (call $lw_ast_tag (local.get $t2)) (i32.const 16))
                       (i32.eq (call $lw_ast_tag (call $lw_ast_a (local.get $t2))) (i32.const 10))))
          (then
            (local.set $sym (call $lw_ast_a (call $lw_ast_a (local.get $t2))))
            (local.set $args (call $lw_ast_b (local.get $t2)))
            (if (i32.and (call $lw_sym_eq (local.get $sym) (i32.const 0xA038) (i32.const 4)) (i32.ge_u (call $lw_list_len (local.get $args)) (i32.const 2))) ;; Pair
              (then
                (local.set $f2 (call $lw_format_pair_elems (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 1))
                  (call $lw_list_nth (local.get $args) (i32.const 0)) (call $lw_list_nth (local.get $args) (i32.const 1)) (local.get $depth)))))
            (if (i32.and (call $lw_sym_eq (local.get $sym) (i32.const 0xA868) (i32.const 5)) (i32.ge_u (call $lw_list_len (local.get $args)) (i32.const 4))) ;; Sigma
              (then
                (local.set $sub1 (call $lw_list_nth (local.get $args) (i32.const 2)))
                (local.set $sub2 (call $lw_list_nth (local.get $args) (i32.const 3)))
                (if (i32.eq (call $lw_ast_tag (local.get $sub2)) (i32.const 17)) (then (local.set $sub2 (call $lw_ast_b (local.get $sub2)))))
                (local.set $f2 (call $lw_format_pair_elems (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 1))
                  (local.get $sub1) (local.get $sub2) (local.get $depth)))))))))
    (if (i32.eqz (local.get $f2))
      (then
        (local.set $f2 (call $lw_format_val_d (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 1)) (local.get $t2) (i32.const 0) (local.get $depth)))))
    (if (i32.and (i32.eqz (local.get $f1)) (i32.eqz (local.get $f2)))
      (then (return (i32.const 0))))
    (if (i32.eqz (local.get $f1))
      (then (local.set $f1 (call $ir_un (i32.const 9) (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 0))))))
    (if (i32.eqz (local.get $f2))
      (then (local.set $f2 (call $ir_un (i32.const 9) (call $ir_fld (call $ir_l (local.get $tmp)) (i32.const 1))))))
    (call $ir_let (local.get $tmp) (local.get $val_ir)
      (call $ir_bin (i32.const 40) (local.get $f1)
        (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA3D8) (i32.const 2)) (local.get $f2))))
  )

  ;; Format a value of known AST type `ty_ast` into a Bend String IR node.
  (func $lw_format_val (param $val_ir i32) (param $ty_ast i32) (param $top i32) (result i32)
    (call $lw_format_val_d (local.get $val_ir) (local.get $ty_ast) (local.get $top) (i32.const 8))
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
    ;; E_ALL (26): Sigma (&y:A -> B or exs y:A, B) -> format as (fst: A, snd: B)
    (if (i32.and (i32.eq (local.get $tag) (i32.const 26)) (i32.ne (call $lw_ast_a (local.get $ty_ast)) (i32.const 0)))
      (then
        (local.set $f1 (call $lw_format_pair_elems (local.get $val_ir)
          (call $lw_ast_b (call $lw_ast_a (local.get $ty_ast))) (call $lw_ast_b (local.get $ty_ast)) (local.get $depth)))
        (if (i32.ne (local.get $f1) (i32.const 0))
          (then
            (return
              (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA3D0) (i32.const 1))
                (call $ir_bin (i32.const 40) (local.get $f1) (call $lw_str_lit (i32.const 0xA3E0) (i32.const 1)))))))
        (return (i32.const 0))))
    ;; E_BIN (23) with '&' (58) -> Pair (T1 & T2 & ...)
    (if (i32.and (i32.eq (local.get $tag) (i32.const 23)) (i32.eq (call $lw_ast_a (local.get $ty_ast)) (i32.const 58)))
      (then
        (local.set $f1 (call $lw_format_pair_elems (local.get $val_ir)
          (call $lw_ast_b (local.get $ty_ast)) (call $lw_ast_c (local.get $ty_ast)) (local.get $depth)))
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
            ;; Pair(A, B) -> "(" ++ pair_elems(A, B) ++ ")"
            (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA038) (i32.const 4)) ;; Pair
              (then
                (local.set $dt (call $lw_ast_b (local.get $ty_ast)))
                (if (i32.ge_u (call $lw_list_len (local.get $dt)) (i32.const 2))
                  (then
                    (local.set $f1 (call $lw_format_pair_elems (local.get $val_ir)
                      (call $lw_list_nth (local.get $dt) (i32.const 0)) (call $lw_list_nth (local.get $dt) (i32.const 1)) (local.get $depth)))
                    (if (i32.ne (local.get $f1) (i32.const 0))
                      (then
                        (return
                          (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA3D0) (i32.const 1))
                            (call $ir_bin (i32.const 40) (local.get $f1) (call $lw_str_lit (i32.const 0xA3E0) (i32.const 1)))))))))))
            ;; Sigma<q1, q2, A, _ => B> -> "(" ++ pair_elems(A, B) ++ ")"
            (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA868) (i32.const 5)) ;; Sigma
              (then
                (local.set $dt (call $lw_ast_b (local.get $ty_ast)))
                (if (i32.ge_u (call $lw_list_len (local.get $dt)) (i32.const 4))
                  (then
                    (local.set $f2 (call $lw_list_nth (local.get $dt) (i32.const 3)))
                    (if (i32.eq (call $lw_ast_tag (local.get $f2)) (i32.const 17)) (then (local.set $f2 (call $lw_ast_b (local.get $f2)))))
                    (local.set $f1 (call $lw_format_pair_elems (local.get $val_ir)
                      (call $lw_list_nth (local.get $dt) (i32.const 2)) (local.get $f2) (local.get $depth)))
                    (if (i32.ne (local.get $f1) (i32.const 0))
                      (then
                        (return
                          (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA3D0) (i32.const 1))
                            (call $ir_bin (i32.const 40) (local.get $f1) (call $lw_str_lit (i32.const 0xA3E0) (i32.const 1)))))))))))
            ;; Array<..., ElemTy> -> "[" ++ join_elems(arr) ++ "]"
            (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA820) (i32.const 5)) ;; Array
              (then
                (local.set $dt (call $lw_ast_b (local.get $ty_ast)))
                (local.set $tmp (call $lw_list_len (local.get $dt)))
                (if (i32.gt_u (local.get $tmp) (i32.const 0))
                  (then
                    (local.set $dt (call $lw_list_nth (local.get $dt) (i32.sub (local.get $tmp) (i32.const 1))))
                    ;; Emit tiny recursive helper f(arr=0, idx=1, len=2)
                    (local.set $prev_nl (global.get $lw_nlocals))
                    (global.set $lw_nlocals (i32.const 3))
                    (local.set $fid (call $lw_add_fn (i32.const 0) (i32.const 3) (i32.const 4)))
                    (local.set $f1
                      (call $lw_format_val_d
                        (call $ir_new (i32.const 17) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)) (i32.const 0) (i32.const 0))
                        (local.get $dt) (i32.const 0) (i32.sub (local.get $depth) (i32.const 1))))
                    (if (i32.eqz (local.get $f1))
                      (then (local.set $f1 (call $ir_un (i32.const 9) (call $ir_new (i32.const 17) (call $ir_l (i32.const 0)) (call $ir_l (i32.const 1)) (i32.const 0) (i32.const 0))))))
                    (local.set $f2
                      (call $ir_if (call $ir_bin (i32.const 15) (call $ir_l (i32.const 1)) (call $ir_l (i32.const 2)))
                        (call $ir_new (i32.const 10) (i32.const 10) (i32.const 0) (i32.const 0) (i32.const 0))
                        (call $ir_if (call $ir_bin (i32.const 15) (call $ir_bin (i32.const 0) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1))) (call $ir_l (i32.const 2)))
                          (local.get $f1)
                          (call $ir_bin (i32.const 40) (local.get $f1)
                            (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA3D8) (i32.const 2))
                              (call $ir_call3 (local.get $fid) (call $ir_l (i32.const 0)) (call $ir_bin (i32.const 0) (call $ir_l (i32.const 1)) (call $ir_c (i32.const 1))) (call $ir_l (i32.const 2)) (i32.const 0)))))))
                    (drop (call $lw_rt_finish (local.get $fid) (global.get $lw_nlocals) (local.get $f2)))
                    (global.set $lw_nlocals (local.get $prev_nl))
                    (local.set $tmp (call $lw_alloc_local))
                    (return
                      (call $ir_let (local.get $tmp) (local.get $val_ir)
                        (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA518) (i32.const 1))
                          (call $ir_bin (i32.const 40)
                            (call $ir_call3 (local.get $fid) (call $ir_l (local.get $tmp)) (call $ir_c (i32.const 0)) (call $ir_un (i32.const 13) (call $ir_l (local.get $tmp))) (i32.const 0))
                            (call $lw_str_lit (i32.const 0xA520) (i32.const 1))))))))))
            ;; User parameterized ADT<...>
            (local.set $dt (call $lw_find_type_decl (local.get $sym)))
            (if (i32.ne (local.get $dt) (i32.const 0))
              (then (return (call $lw_format_adt (local.get $val_ir) (local.get $dt) (call $lw_ast_b (local.get $ty_ast)) (local.get $depth)))))
            ;; User type family / alias D_DEF (e.g. pick(U32) -> {t == t : Type}, Witness(x) -> Unit)
            (if (i32.gt_s (local.get $depth) (i32.const 0))
              (then
                (local.set $dt (call $lw_find_def_decl (local.get $sym)))
                (if (i32.ne (local.get $dt) (i32.const 0))
                  (then
                    (local.set $f1 (call $lw_ast_d (local.get $dt)))
                    (if (i32.and (i32.ne (local.get $f1) (i32.const 0)) (i32.eq (call $lw_ast_tag (local.get $f1)) (i32.const 17))) ;; E_LAM
                      (then (local.set $f1 (call $lw_ast_b (local.get $f1)))))
                    (if (i32.and (i32.ne (local.get $f1) (i32.const 0))
                          (i32.or (i32.eq (call $lw_ast_tag (local.get $f1)) (i32.const 27))
                          (i32.or (i32.eq (call $lw_ast_tag (local.get $f1)) (i32.const 23))
                                  (i32.eq (call $lw_ast_tag (local.get $f1)) (i32.const 10)))))
                      (then (return (call $lw_format_val_d (local.get $val_ir) (local.get $f1) (local.get $top) (i32.sub (local.get $depth) (i32.const 1))))))))))))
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
        ;; String -> "\"" ++ str_quote_go(v) ++ "\""
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA378) (i32.const 6))
          (then
            (return
              (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA3C8) (i32.const 1))
                (call $ir_bin (i32.const 40)
                  (call $ir_call1 (call $lw_get_rt_str_quote_go) (local.get $val_ir) (i32.const 0))
                  (call $lw_str_lit (i32.const 0xA3C8) (i32.const 1)))))))
        ;; Char -> "'" ++ char_esc(v, 39) ++ "'"
        (if (call $lw_sym_eq (local.get $sym) (i32.const 0xA818) (i32.const 4))
          (then
            (return
              (call $ir_bin (i32.const 40) (call $lw_str_lit (i32.const 0xA828) (i32.const 1))
                (call $ir_bin (i32.const 40)
                  (call $ir_call2 (call $lw_get_rt_char_esc) (local.get $val_ir) (call $ir_c (i32.const 39)) (i32.const 0))
                  (call $lw_str_lit (i32.const 0xA828) (i32.const 1)))))))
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
          (then (return (call $lw_format_adt (local.get $val_ir) (local.get $dt) (i32.const 0) (local.get $depth)))))
        ;; User 0-arg type alias D_DEF
        (if (i32.gt_s (local.get $depth) (i32.const 0))
          (then
            (local.set $dt (call $lw_find_def_decl (local.get $sym)))
            (if (i32.ne (local.get $dt) (i32.const 0))
              (then
                (local.set $f1 (call $lw_ast_d (local.get $dt)))
                (if (i32.and (i32.ne (local.get $f1) (i32.const 0))
                      (i32.or (i32.eq (call $lw_ast_tag (local.get $f1)) (i32.const 27))
                      (i32.or (i32.eq (call $lw_ast_tag (local.get $f1)) (i32.const 23))
                      (i32.or (i32.eq (call $lw_ast_tag (local.get $f1)) (i32.const 16))
                              (i32.eq (call $lw_ast_tag (local.get $f1)) (i32.const 10))))))
                  (then (return (call $lw_format_val_d (local.get $val_ir) (local.get $f1) (local.get $top) (i32.sub (local.get $depth) (i32.const 1))))))))))))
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
    (global.set $ir_next_tag (i32.const 24))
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
    (memory.fill (i32.const 0x00C98000) (i32.const 0xff) (i32.const 1024))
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
