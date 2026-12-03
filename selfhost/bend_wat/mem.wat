;; ============================================================================
;; mem.wat — Bump Arenas, Open-Addressed String Interner, Byte Buffer & LEB128
;; Part of selfhost/bend_wat (concatenated inside a single (module ...))
;; ============================================================================

  (memory (export "memory") 256)

  ;; Fixed base addresses (match SPEC.md)
  (global $ERR_BASE  i32 (i32.const 0x00001000))
  (global $SRC_BASE  i32 (i32.const 0x00010000))
  (global $STR_DATA  i32 (i32.const 0x00210000))
  (global $STR_TAB   i32 (i32.const 0x00310000))
  (global $STR_HASH  i32 (i32.const 0x00390000))
  (global $TOK_BASE  i32 (i32.const 0x003D0000))
  (global $AST_BASE  i32 (i32.const 0x005D0000))
  (global $LIST_BASE i32 (i32.const 0x009D0000))
  (global $IR_BASE   i32 (i32.const 0x00AD0000))
  (global $OUT_BASE  i32 (i32.const 0x00CD0000))

  ;; Mutable bump pointers / counters
  (global $err_len   (mut i32) (i32.const 0))
  (global $str_pos   (mut i32) (i32.const 0))
  (global $sym_cnt   (mut i32) (i32.const 0))
  (global $tok_cnt   (mut i32) (i32.const 0))
  (global $ast_cnt   (mut i32) (i32.const 1)) ;; 0 = null
  (global $list_cnt  (mut i32) (i32.const 1)) ;; 0 = Nil
  (global $ir_cnt    (mut i32) (i32.const 1)) ;; 0 = none
  (global $out_len   (mut i32) (i32.const 0))

  ;; O(1) arena reset between compiles
  (func $mem_reset (export "reset")
    (global.set $err_len (i32.const 0))
    (global.set $str_pos (i32.const 0))
    (global.set $sym_cnt (i32.const 0))
    (global.set $tok_cnt (i32.const 0))
    (global.set $ast_cnt (i32.const 1))
    (global.set $list_cnt (i32.const 1))
    (global.set $ir_cnt (i32.const 1))
    (global.set $out_len (i32.const 0))
    ;; Clear 256 KiB string hash table (65536 * 4 bytes)
    (memory.fill (global.get $STR_HASH) (i32.const 0) (i32.const 0x40000))
  )

  (func $alloc_src (export "alloc_src") (param $len i32) (result i32)
    (call $mem_reset)
    (global.get $SRC_BASE)
  )

  (func $get_out_ptr (export "out_ptr") (result i32)
    (global.get $OUT_BASE)
  )

  (func $get_err_ptr (export "err_ptr") (result i32)
    (global.get $ERR_BASE)
  )

  (func $get_err_len (export "err_len") (result i32)
    (global.get $err_len)
  )

  ;; Set error message from (ptr, len) if not already set
  (func $set_err (param $ptr i32) (param $len i32)
    (if (i32.eqz (global.get $err_len))
      (then
        (if (i32.gt_u (local.get $len) (i32.const 4095))
          (then (local.set $len (i32.const 4095))))
        (memory.copy (global.get $ERR_BASE) (local.get $ptr) (local.get $len))
        (global.set $err_len (local.get $len))
      )
    )
  )

  ;; Byte-slice equality
  (func $bytes_eq (param $a i32) (param $b i32) (param $len i32) (result i32)
    (local $i i32)
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (local.get $len)))
        (if (i32.ne
              (i32.load8_u (i32.add (local.get $a) (local.get $i)))
              (i32.load8_u (i32.add (local.get $b) (local.get $i))))
          (then (return (i32.const 0))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (i32.const 1)
  )

  ;; FNV-1a 32-bit hash
  (func $fnv1a (param $ptr i32) (param $len i32) (result i32)
    (local $h i32)
    (local $i i32)
    (local.set $h (i32.const 2166136261))
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (local.get $len)))
        (local.set $h
          (i32.mul
            (i32.xor (local.get $h) (i32.load8_u (i32.add (local.get $ptr) (local.get $i))))
            (i32.const 16777619)))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (local.get $h)
  )

  ;; Intern UTF-8 slice (ptr, len) -> sym_id (0-based)
  (func $sym_intern (param $ptr i32) (param $len i32) (result i32)
    (local $h i32)
    (local $slot i32)
    (local $ent i32)
    (local $sid i32)
    (local $toff i32)
    (local $dst i32)
    (local.set $h (call $fnv1a (local.get $ptr) (local.get $len)))
    (local.set $slot (i32.and (local.get $h) (i32.const 65535)))
    (loop $probe
      (local.set $ent
        (i32.load (i32.add (global.get $STR_HASH) (i32.shl (local.get $slot) (i32.const 2)))))
      (if (i32.eqz (local.get $ent))
        (then
          ;; Insert new symbol
          (local.set $sid (global.get $sym_cnt))
          (global.set $sym_cnt (i32.add (local.get $sid) (i32.const 1)))
          (local.set $dst (i32.add (global.get $STR_DATA) (global.get $str_pos)))
          (memory.copy (local.get $dst) (local.get $ptr) (local.get $len))
          (global.set $str_pos (i32.add (global.get $str_pos) (local.get $len)))
          (local.set $toff (i32.add (global.get $STR_TAB) (i32.mul (local.get $sid) (i32.const 12))))
          (i32.store (local.get $toff) (local.get $dst))
          (i32.store offset=4 (local.get $toff) (local.get $len))
          (i32.store offset=8 (local.get $toff) (local.get $h))
          (i32.store
            (i32.add (global.get $STR_HASH) (i32.shl (local.get $slot) (i32.const 2)))
            (i32.add (local.get $sid) (i32.const 1)))
          (return (local.get $sid))
        )
      )
      (local.set $sid (i32.sub (local.get $ent) (i32.const 1)))
      (local.set $toff (i32.add (global.get $STR_TAB) (i32.mul (local.get $sid) (i32.const 12))))
      (if (i32.and
            (i32.eq (i32.load offset=8 (local.get $toff)) (local.get $h))
            (i32.eq (i32.load offset=4 (local.get $toff)) (local.get $len)))
        (then
          (if (call $bytes_eq (i32.load (local.get $toff)) (local.get $ptr) (local.get $len))
            (then (return (local.get $sid))))))
      (local.set $slot (i32.and (i32.add (local.get $slot) (i32.const 1)) (i32.const 65535)))
      (br $probe)
    )
    (i32.const 0)
  )

  (func $sym_ptr (param $sid i32) (result i32)
    (i32.load (i32.add (global.get $STR_TAB) (i32.mul (local.get $sid) (i32.const 12))))
  )

  (func $sym_len (param $sid i32) (result i32)
    (i32.load offset=4 (i32.add (global.get $STR_TAB) (i32.mul (local.get $sid) (i32.const 12))))
  )

  ;; AST node allocator (24 bytes per node: tag, a, b, c, d, next) -> node_id (>= 1)
  (func $ast_new (param $tag i32) (param $a i32) (param $b i32) (param $c i32) (param $d i32) (result i32)
    (local $id i32)
    (local $off i32)
    (local.set $id (global.get $ast_cnt))
    (global.set $ast_cnt (i32.add (local.get $id) (i32.const 1)))
    (local.set $off (i32.add (global.get $AST_BASE) (i32.mul (local.get $id) (i32.const 24))))
    (i32.store (local.get $off) (local.get $tag))
    (i32.store offset=4 (local.get $off) (local.get $a))
    (i32.store offset=8 (local.get $off) (local.get $b))
    (i32.store offset=12 (local.get $off) (local.get $c))
    (i32.store offset=16 (local.get $off) (local.get $d))
    (i32.store offset=20 (local.get $off) (i32.const 0))
    (local.get $id)
  )

  (func $ast_off (param $id i32) (result i32)
    (i32.add (global.get $AST_BASE) (i32.mul (local.get $id) (i32.const 24)))
  )

  (func $ast_set_next (param $id i32) (param $nxt i32)
    (i32.store offset=20 (call $ast_off (local.get $id)) (local.get $nxt))
  )

  ;; List cell allocator (8 bytes: head, tail) -> cell_id (>= 1)
  (func $list_cons (param $hd i32) (param $tl i32) (result i32)
    (local $id i32)
    (local $off i32)
    (local.set $id (global.get $list_cnt))
    (global.set $list_cnt (i32.add (local.get $id) (i32.const 1)))
    (local.set $off (i32.add (global.get $LIST_BASE) (i32.shl (local.get $id) (i32.const 3))))
    (i32.store (local.get $off) (local.get $hd))
    (i32.store offset=4 (local.get $off) (local.get $tl))
    (local.get $id)
  )

  ;; Ensure linear memory has space for $OUT_BASE + $out_len + $need
  (func $out_ensure (param $need i32)
    (local $end i32)
    (local $cur_bytes i32)
    (local $add_pages i32)
    (local.set $end (i32.add (i32.add (global.get $OUT_BASE) (global.get $out_len)) (local.get $need)))
    (local.set $cur_bytes (i32.shl (memory.size) (i32.const 16)))
    (if (i32.gt_u (local.get $end) (local.get $cur_bytes))
      (then
        (local.set $add_pages
          (i32.add
            (i32.shr_u (i32.sub (local.get $end) (local.get $cur_bytes)) (i32.const 16))
            (i32.const 4)))
        (drop (memory.grow (local.get $add_pages)))
      )
    )
  )

  (func $out_u8 (param $b i32)
    (call $out_ensure (i32.const 16))
    (i32.store8 (i32.add (global.get $OUT_BASE) (global.get $out_len)) (local.get $b))
    (global.set $out_len (i32.add (global.get $out_len) (i32.const 1)))
  )

  (func $out_bytes (param $ptr i32) (param $len i32)
    (call $out_ensure (local.get $len))
    (memory.copy (i32.add (global.get $OUT_BASE) (global.get $out_len)) (local.get $ptr) (local.get $len))
    (global.set $out_len (i32.add (global.get $out_len) (local.get $len)))
  )

  ;; Unsigned LEB128 (u32)
  (func $out_uleb (param $v i32)
    (local $b i32)
    (loop $lp
      (local.set $b (i32.and (local.get $v) (i32.const 0x7f)))
      (local.set $v (i32.shr_u (local.get $v) (i32.const 7)))
      (if (i32.ne (local.get $v) (i32.const 0))
        (then
          (call $out_u8 (i32.or (local.get $b) (i32.const 0x80)))
          (br $lp)
        )
      )
      (call $out_u8 (local.get $b))
    )
  )

  ;; Signed LEB128 (i32)
  (func $out_sleb (param $v i32)
    (local $b i32)
    (local $more i32)
    (loop $lp
      (local.set $b (i32.and (local.get $v) (i32.const 0x7f)))
      (local.set $v (i32.shr_s (local.get $v) (i32.const 7)))
      (local.set $more
        (i32.eqz
          (i32.or
            (i32.and (i32.eqz (local.get $v)) (i32.eqz (i32.and (local.get $b) (i32.const 0x40))))
            (i32.and (i32.eq (local.get $v) (i32.const -1)) (i32.ne (i32.and (local.get $b) (i32.const 0x40)) (i32.const 0))))))
      (if (local.get $more)
        (then
          (call $out_u8 (i32.or (local.get $b) (i32.const 0x80)))
          (br $lp)
        )
      )
      (call $out_u8 (local.get $b))
    )
  )

  ;; Reserve 5-byte fixed-width uleb128 placeholder (for section / body sizes) -> offset
  (func $out_reserve_len (result i32)
    (local $pos i32)
    (local.set $pos (global.get $out_len))
    (call $out_ensure (i32.const 8))
    (global.set $out_len (i32.add (local.get $pos) (i32.const 5)))
    (local.get $pos)
  )

  ;; Patch 5-byte fixed-width uleb128 at $pos with value $val
  (func $out_patch_len (param $pos i32) (param $val i32)
    (local $p i32)
    (local.set $p (i32.add (global.get $OUT_BASE) (local.get $pos)))
    (i32.store8 offset=0 (local.get $p) (i32.or (i32.and (local.get $val) (i32.const 0x7f)) (i32.const 0x80)))
    (i32.store8 offset=1 (local.get $p) (i32.or (i32.and (i32.shr_u (local.get $val) (i32.const 7)) (i32.const 0x7f)) (i32.const 0x80)))
    (i32.store8 offset=2 (local.get $p) (i32.or (i32.and (i32.shr_u (local.get $val) (i32.const 14)) (i32.const 0x7f)) (i32.const 0x80)))
    (i32.store8 offset=3 (local.get $p) (i32.or (i32.and (i32.shr_u (local.get $val) (i32.const 21)) (i32.const 0x7f)) (i32.const 0x80)))
    (i32.store8 offset=4 (local.get $p) (i32.and (i32.shr_u (local.get $val) (i32.const 28)) (i32.const 0x0f)))
  )
