;; ============================================================================
;; emit.wat — Wasm Binary Emitter + Inline Bend Runtime
;; Part of selfhost/bend_wat (concatenated inside a single (module ...))
;; ============================================================================

  ;; Constants for emitted Wasm function indices
  (global $EM_FN_IO_WRITE     i32 (i32.const 0))
  (global $EM_FN_IO_WRITE_U32 i32 (i32.const 1))
  (global $EM_FN_ALLOC        i32 (i32.const 2))
  (global $EM_FN_CTOR0        i32 (i32.const 3))
  (global $EM_FN_CTOR1        i32 (i32.const 4))
  (global $EM_FN_CTOR2        i32 (i32.const 5))
  (global $EM_FN_CTOR3        i32 (i32.const 6))
  (global $EM_FN_CTOR4        i32 (i32.const 7))
  (global $EM_FN_ARR_ALLOC    i32 (i32.const 8))
  (global $EM_FN_ARR_GET      i32 (i32.const 9))
  (global $EM_FN_ARR_SET      i32 (i32.const 10))
  (global $EM_FN_ARR_SLICE    i32 (i32.const 11))
  (global $EM_FN_ARR_PUSH     i32 (i32.const 12))
  (global $EM_FN_IO_PRINT     i32 (i32.const 13))
  (global $EM_FN_U32_SHOW     i32 (i32.const 14))
  (global $EM_FN_STR_CONCAT   i32 (i32.const 15))
  (global $EM_FN_STR_UNCONS   i32 (i32.const 16))
  (global $EM_FN_BOOL_SHOW    i32 (i32.const 17))
  (global $EM_USER_FN_BASE    i32 (i32.const 18))

  ;; Per-function emitter scratch state
  (global $em_tmp_base   (mut i32) (i32.const 0))
  (global $em_nest       (mut i32) (i32.const 0))
  (global $em_opt_lvl    (mut i32) (i32.const 0))
  (global $em_cur_fid    (mut i32) (i32.const -1))
  (global $em_cur_arity  (mut i32) (i32.const 0))
  (global $em_is_self_tco (mut i32) (i32.const 0))
  (global $em_loop_depth (mut i32) (i32.const 0))
  (global $em_is_arena_rst (mut i32) (i32.const 0))
  (global $em_tco_ub_p   (mut i32) (i32.const -1))
  (global $em_tco_ub_k   (mut i32) (i32.const 0))
  (global $em_tco_ub_base (mut i32) (i32.const 0))

  ;; Static strings for Wasm binary headers (0x0000F800..0x0000F9FF, safe above check.wat 0xF400)
  (data (i32.const 0x0000F800) "\00asm\01\00\00\00") ;; 8 B magic+version
  (data (i32.const 0x0000F810) "env")                 ;; 3 B
  (data (i32.const 0x0000F818) "io_write")            ;; 8 B
  (data (i32.const 0x0000F828) "io_write_u32")        ;; 12 B
  (data (i32.const 0x0000F840) "memory")              ;; 6 B
  (data (i32.const 0x0000F848) "main")                ;; 4 B
  ;; Prebuilt runtime data segment for 0x0010..0x0035 (37 bytes):
  ;; 0x10: '\n', 0,0,0
  ;; 0x14: [12, 0x20, 4]  ("True" slice node)
  ;; 0x20: "True"
  ;; 0x24: [12, 0x30, 5]  ("False" slice node)
  ;; 0x30: "False"
  (data (i32.const 0x0000F860) "\0a\00\00\00\0c\00\00\00\20\00\00\00\04\00\00\00True\0c\00\00\00\30\00\00\00\05\00\00\00False")

  ;; Little-endian i32 output helper (for Data section words)
  (func $em_u32_le (param $v i32)
    (call $out_u8 (i32.and (local.get $v) (i32.const 0xff)))
    (call $out_u8 (i32.and (i32.shr_u (local.get $v) (i32.const 8)) (i32.const 0xff)))
    (call $out_u8 (i32.and (i32.shr_u (local.get $v) (i32.const 16)) (i32.const 0xff)))
    (call $out_u8 (i32.and (i32.shr_u (local.get $v) (i32.const 24)) (i32.const 0xff)))
  )

  (func $em_name (param $ptr i32) (param $len i32)
    (call $out_uleb (local.get $len))
    (call $out_bytes (local.get $ptr) (local.get $len))
  )

  ;; Common instruction helpers
  (func $em_i32_const (param $v i32)
    (call $out_u8 (i32.const 0x41))
    (call $out_sleb (local.get $v))
  )
  (func $em_f32_const (param $bits i32)
    (call $out_u8 (i32.const 0x43))
    (call $em_u32_le (local.get $bits))
  )
  (func $em_simd_op (param $op i32)
    (call $out_u8 (i32.const 0xfd))
    (call $out_uleb (local.get $op))
  )
  (func $em_local_get (param $i i32)
    (call $out_u8 (i32.const 0x20))
    (call $out_uleb (local.get $i))
  )
  (func $em_local_set (param $i i32)
    (call $out_u8 (i32.const 0x21))
    (call $out_uleb (local.get $i))
  )
  (func $em_local_tee (param $i i32)
    (call $out_u8 (i32.const 0x22))
    (call $out_uleb (local.get $i))
  )
  (func $em_call (param $f i32)
    (call $out_u8 (i32.const 0x10))
    (call $out_uleb (local.get $f))
  )
  (func $em_load (param $off i32)
    (call $out_u8 (i32.const 0x28))
    (call $out_u8 (i32.const 0x02))
    (call $out_uleb (local.get $off))
  )
  (func $em_store (param $off i32)
    (call $out_u8 (i32.const 0x36))
    (call $out_u8 (i32.const 0x02))
    (call $out_uleb (local.get $off))
  )
  (func $em_load8_u (param $off i32)
    (call $out_u8 (i32.const 0x2d))
    (call $out_u8 (i32.const 0x00))
    (call $out_uleb (local.get $off))
  )
  (func $em_store8 (param $off i32)
    (call $out_u8 (i32.const 0x3a))
    (call $out_u8 (i32.const 0x00))
    (call $out_uleb (local.get $off))
  )

  ;; Begin/end a function body with `n_extra_i32_locals` locals (+ optional v128 locals)
  (func $em_body_begin_ex (param $n_extra i32) (param $n_v128 i32) (result i32)
    (local $pos i32)
    (local $ng i32)
    (local.set $pos (call $out_reserve_len))
    (local.set $ng (i32.add (i32.gt_u (local.get $n_extra) (i32.const 0)) (i32.gt_u (local.get $n_v128) (i32.const 0))))
    (call $out_uleb (local.get $ng))
    (if (i32.gt_u (local.get $n_extra) (i32.const 0))
      (then
        (call $out_uleb (local.get $n_extra))
        (call $out_u8 (i32.const 0x7f))))
    (if (i32.gt_u (local.get $n_v128) (i32.const 0))
      (then
        (call $out_uleb (local.get $n_v128))
        (call $out_u8 (i32.const 0x7b)))) ;; v128
    (local.get $pos)
  )

  (func $em_body_begin (param $n_extra i32) (result i32)
    (call $em_body_begin_ex (local.get $n_extra) (i32.const 0))
  )

  (func $em_body_end (param $pos i32)
    (call $out_u8 (i32.const 0x0b)) ;; end
    (call $out_patch_len (local.get $pos) (i32.sub (global.get $out_len) (i32.add (local.get $pos) (i32.const 5))))
  )

  ;; ==========================================================================
  ;; Inline Runtime Function Body Emitters (indices 2..17)
  ;; ==========================================================================

  ;; 2: $rt_alloc(bytes: i32) -> ptr
  ;; locals: 0=bytes, 1=ptr, 2=end, 3=cur_bytes
  (func $em_rt_alloc
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 3)))
    ;; bytes = (bytes + 3) & -4
    (call $em_local_get (i32.const 0))
    (call $em_i32_const (i32.const 3))
    (call $out_u8 (i32.const 0x6a))
    (call $em_i32_const (i32.const -4))
    (call $out_u8 (i32.const 0x71))
    (call $em_local_set (i32.const 0))
    ;; ptr = global.get 0 ($hp)
    (call $out_u8 (i32.const 0x23)) (call $out_u8 (i32.const 0))
    (call $em_local_tee (i32.const 1))
    ;; end = ptr + bytes
    (call $em_local_get (i32.const 0))
    (call $out_u8 (i32.const 0x6a))
    (call $em_local_tee (i32.const 2))
    ;; cur_bytes = memory.size << 16
    (call $out_u8 (i32.const 0x3f)) (call $out_u8 (i32.const 0))
    (call $em_i32_const (i32.const 16))
    (call $out_u8 (i32.const 0x74))
    (call $em_local_tee (i32.const 3))
    ;; if (end > cur_bytes) memory.grow(((end - cur_bytes) >> 16) + 4)
    (call $out_u8 (i32.const 0x4b)) ;; i32.gt_u
    (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40)) ;; if void
      (call $em_local_get (i32.const 2))
      (call $em_local_get (i32.const 3))
      (call $out_u8 (i32.const 0x6b)) ;; sub
      (call $em_i32_const (i32.const 16))
      (call $out_u8 (i32.const 0x76)) ;; shr_u
      (call $em_i32_const (i32.const 4))
      (call $out_u8 (i32.const 0x6a)) ;; add
      (call $out_u8 (i32.const 0x40)) (call $out_u8 (i32.const 0)) ;; memory.grow
      (call $out_u8 (i32.const 0x1a)) ;; drop
      ;; global.set 1 ($hp_limit) = memory.size << 16
      (call $out_u8 (i32.const 0x3f)) (call $out_u8 (i32.const 0))
      (call $em_i32_const (i32.const 16))
      (call $out_u8 (i32.const 0x74))
      (call $out_u8 (i32.const 0x24)) (call $out_u8 (i32.const 1))
    (call $out_u8 (i32.const 0x0b)) ;; end if
    ;; global.set 0 = end; return ptr
    (call $em_local_get (i32.const 2))
    (call $out_u8 (i32.const 0x24)) (call $out_u8 (i32.const 0))
    (call $em_local_get (i32.const 1))
    (call $em_body_end (local.get $pos))
  )

  ;; 3..7: $rt_ctorN(tag, f0..f{N-1}) -> ptr
  (func $em_rt_ctorN (param $n i32)
    (local $pos i32)
    (local $p_loc i32)
    (local $i i32)
    (local.set $p_loc (i32.add (local.get $n) (i32.const 1)))
    (local.set $pos (call $em_body_begin (i32.const 1)))
    ;; p = $rt_alloc((n + 1) * 4)
    (call $em_i32_const (i32.shl (i32.add (local.get $n) (i32.const 1)) (i32.const 2)))
    (call $em_call (global.get $EM_FN_ALLOC))
    (call $em_local_tee (local.get $p_loc))
    (call $em_local_get (i32.const 0))
    (call $em_store (i32.const 0))
    (local.set $i (i32.const 0))
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (local.get $n)))
        (call $em_local_get (local.get $p_loc))
        (call $em_local_get (i32.add (local.get $i) (i32.const 1)))
        (call $em_store (i32.shl (i32.add (local.get $i) (i32.const 1)) (i32.const 2)))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (call $em_local_get (local.get $p_loc))
    (call $em_body_end (local.get $pos))
  )

  ;; 8: $rt_arr_alloc(len: 0, init: 1) -> arr
  ;; extra locals: 2=cap, 3=hdr, 4=data, 5=i
  (func $em_rt_arr_alloc
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 4)))
    ;; cap = len < 4 ? 4 : len
    (call $em_local_get (i32.const 0))
    (call $em_i32_const (i32.const 4))
    (call $out_u8 (i32.const 0x49)) ;; lt_u
    (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x7f))
      (call $em_i32_const (i32.const 4))
    (call $out_u8 (i32.const 0x05))
      (call $em_local_get (i32.const 0))
    (call $out_u8 (i32.const 0x0b))
    (call $em_local_set (i32.const 2))
    ;; hdr = alloc(12); data = alloc(cap << 2)
    (call $em_i32_const (i32.const 12))
    (call $em_call (global.get $EM_FN_ALLOC))
    (call $em_local_set (i32.const 3))
    (call $em_local_get (i32.const 2))
    (call $em_i32_const (i32.const 2))
    (call $out_u8 (i32.const 0x74))
    (call $em_call (global.get $EM_FN_ALLOC))
    (call $em_local_set (i32.const 4))
    ;; hdr[0]=len, hdr[4]=cap, hdr[8]=data
    (call $em_local_get (i32.const 3)) (call $em_local_get (i32.const 0)) (call $em_store (i32.const 0))
    (call $em_local_get (i32.const 3)) (call $em_local_get (i32.const 2)) (call $em_store (i32.const 4))
    (call $em_local_get (i32.const 3)) (call $em_local_get (i32.const 4)) (call $em_store (i32.const 8))
    ;; fill loop: for i = 0..len-1: data[i*4] = init
    (call $out_u8 (i32.const 0x02)) (call $out_u8 (i32.const 0x40)) ;; block
      (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40)) ;; loop
        (call $em_local_get (i32.const 5))
        (call $em_local_get (i32.const 0))
        (call $out_u8 (i32.const 0x4f)) ;; ge_u
        (call $out_u8 (i32.const 0x0d)) (call $out_u8 (i32.const 1)) ;; br_if 1
        (call $em_local_get (i32.const 4))
        (call $em_local_get (i32.const 5))
        (call $em_i32_const (i32.const 2))
        (call $out_u8 (i32.const 0x74))
        (call $out_u8 (i32.const 0x6a))
        (call $em_local_get (i32.const 1))
        (call $em_store (i32.const 0))
        (call $em_local_get (i32.const 5))
        (call $em_i32_const (i32.const 1))
        (call $out_u8 (i32.const 0x6a))
        (call $em_local_set (i32.const 5))
        (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 0)) ;; br 0
      (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x0b))
    (call $em_local_get (i32.const 3))
    (call $em_body_end (local.get $pos))
  )

  ;; 9: $rt_arr_get(arr: 0, idx: 1) -> val
  (func $em_rt_arr_get
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 0)))
    (call $em_local_get (i32.const 0))
    (call $em_load (i32.const 8))
    (call $em_local_get (i32.const 1))
    (call $em_i32_const (i32.const 2))
    (call $out_u8 (i32.const 0x74))
    (call $out_u8 (i32.const 0x6a))
    (call $em_load (i32.const 0))
    (call $em_body_end (local.get $pos))
  )

  ;; 10: $rt_arr_set(arr: 0, idx: 1, val: 2) -> arr
  (func $em_rt_arr_set
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 0)))
    (call $em_local_get (i32.const 0))
    (call $em_load (i32.const 8))
    (call $em_local_get (i32.const 1))
    (call $em_i32_const (i32.const 2))
    (call $out_u8 (i32.const 0x74))
    (call $out_u8 (i32.const 0x6a))
    (call $em_local_get (i32.const 2))
    (call $em_store (i32.const 0))
    (call $em_local_get (i32.const 0))
    (call $em_body_end (local.get $pos))
  )

  ;; 11: $rt_arr_slice(arr: 0, start: 1, end: 2) -> new_arr
  ;; extra locals: 3=n, 4=out, 5=i, 6=src_d, 7=dst_d
  (func $em_rt_arr_slice
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 5)))
    ;; n = end - start
    (call $em_local_get (i32.const 2))
    (call $em_local_get (i32.const 1))
    (call $out_u8 (i32.const 0x6b))
    (call $em_local_tee (i32.const 3))
    (call $em_i32_const (i32.const 0))
    (call $em_call (global.get $EM_FN_ARR_ALLOC))
    (call $em_local_set (i32.const 4))
    (call $em_local_get (i32.const 0)) (call $em_load (i32.const 8)) (call $em_local_set (i32.const 6))
    (call $em_local_get (i32.const 4)) (call $em_load (i32.const 8)) (call $em_local_set (i32.const 7))
    (call $out_u8 (i32.const 0x02)) (call $out_u8 (i32.const 0x40))
      (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40))
        (call $em_local_get (i32.const 5))
        (call $em_local_get (i32.const 3))
        (call $out_u8 (i32.const 0x4f))
        (call $out_u8 (i32.const 0x0d)) (call $out_u8 (i32.const 1))
        ;; dst[i*4] = src[(start+i)*4]
        (call $em_local_get (i32.const 7))
        (call $em_local_get (i32.const 5)) (call $em_i32_const (i32.const 2)) (call $out_u8 (i32.const 0x74))
        (call $out_u8 (i32.const 0x6a))
        (call $em_local_get (i32.const 6))
        (call $em_local_get (i32.const 1)) (call $em_local_get (i32.const 5)) (call $out_u8 (i32.const 0x6a))
        (call $em_i32_const (i32.const 2)) (call $out_u8 (i32.const 0x74))
        (call $out_u8 (i32.const 0x6a))
        (call $em_load (i32.const 0))
        (call $em_store (i32.const 0))
        (call $em_local_get (i32.const 5)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6a))
        (call $em_local_set (i32.const 5))
        (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 0))
      (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x0b))
    (call $em_local_get (i32.const 4))
    (call $em_body_end (local.get $pos))
  )

  ;; 12: $rt_arr_push(arr: 0, val: 1) -> arr
  ;; extra locals: 2=len, 3=cap, 4=old_d, 5=new_d, 6=i
  (func $em_rt_arr_push
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 5)))
    (call $em_local_get (i32.const 0)) (call $em_load (i32.const 0)) (call $em_local_set (i32.const 2))
    (call $em_local_get (i32.const 0)) (call $em_load (i32.const 4)) (call $em_local_set (i32.const 3))
    (call $em_local_get (i32.const 0)) (call $em_load (i32.const 8)) (call $em_local_set (i32.const 4))
    ;; if (len >= cap) grow
    (call $em_local_get (i32.const 2)) (call $em_local_get (i32.const 3)) (call $out_u8 (i32.const 0x4f))
    (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
      (call $em_local_get (i32.const 3)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x74))
      (call $em_local_tee (i32.const 3))
      (call $em_i32_const (i32.const 2)) (call $out_u8 (i32.const 0x74))
      (call $em_call (global.get $EM_FN_ALLOC))
      (call $em_local_set (i32.const 5))
      (call $out_u8 (i32.const 0x02)) (call $out_u8 (i32.const 0x40))
        (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40))
          (call $em_local_get (i32.const 6)) (call $em_local_get (i32.const 2)) (call $out_u8 (i32.const 0x4f))
          (call $out_u8 (i32.const 0x0d)) (call $out_u8 (i32.const 1))
          (call $em_local_get (i32.const 5))
          (call $em_local_get (i32.const 6)) (call $em_i32_const (i32.const 2)) (call $out_u8 (i32.const 0x74))
          (call $out_u8 (i32.const 0x6a))
          (call $em_local_get (i32.const 4))
          (call $em_local_get (i32.const 6)) (call $em_i32_const (i32.const 2)) (call $out_u8 (i32.const 0x74))
          (call $out_u8 (i32.const 0x6a))
          (call $em_load (i32.const 0))
          (call $em_store (i32.const 0))
          (call $em_local_get (i32.const 6)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6a))
          (call $em_local_set (i32.const 6))
          (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 0))
        (call $out_u8 (i32.const 0x0b))
      (call $out_u8 (i32.const 0x0b))
      (call $em_local_get (i32.const 0)) (call $em_local_get (i32.const 3)) (call $em_store (i32.const 4))
      (call $em_local_get (i32.const 0)) (call $em_local_get (i32.const 5)) (call $em_store (i32.const 8))
      (call $em_local_get (i32.const 5)) (call $em_local_set (i32.const 4))
    (call $out_u8 (i32.const 0x0b))
    ;; data[len*4] = val; hdr[0] = len + 1
    (call $em_local_get (i32.const 4))
    (call $em_local_get (i32.const 2)) (call $em_i32_const (i32.const 2)) (call $out_u8 (i32.const 0x74))
    (call $out_u8 (i32.const 0x6a))
    (call $em_local_get (i32.const 1))
    (call $em_store (i32.const 0))
    (call $em_local_get (i32.const 0))
    (call $em_local_get (i32.const 2)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6a))
    (call $em_store (i32.const 0))
    (call $em_local_get (i32.const 0))
    (call $em_body_end (local.get $pos))
  )

  ;; 13: $rt_io_print(s: 0) -> 0
  ;; extra locals: 1=tag
  (func $em_rt_io_print
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 1)))
    (call $out_u8 (i32.const 0x02)) (call $out_u8 (i32.const 0x40)) ;; block $done
      (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40)) ;; loop $lp
        (call $em_local_get (i32.const 0))
        (call $out_u8 (i32.const 0x45)) ;; eqz
        (call $out_u8 (i32.const 0x0d)) (call $out_u8 (i32.const 1))
        (call $em_local_get (i32.const 0)) (call $em_load (i32.const 0))
        (call $em_local_tee (i32.const 1))
        ;; if tag == 12 (TAG_STR_SLICE)
        (call $em_i32_const (i32.const 12)) (call $out_u8 (i32.const 0x46))
        (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
          (call $em_local_get (i32.const 0)) (call $em_load (i32.const 4))
          (call $em_local_get (i32.const 0)) (call $em_load (i32.const 8))
          (call $em_call (global.get $EM_FN_IO_WRITE))
          (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 2)) ;; br $done
        (call $out_u8 (i32.const 0x0b))
        ;; if tag == 11 (TAG_SCON)
        (call $em_local_get (i32.const 1))
        (call $em_i32_const (i32.const 11)) (call $out_u8 (i32.const 0x46))
        (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
          (call $em_i32_const (i32.const 0x0040))
          (call $em_local_get (i32.const 0)) (call $em_load (i32.const 4))
          (call $em_store8 (i32.const 0))
          (call $em_i32_const (i32.const 0x0040))
          (call $em_i32_const (i32.const 1))
          (call $em_call (global.get $EM_FN_IO_WRITE))
          (call $em_local_get (i32.const 0)) (call $em_load (i32.const 8))
          (call $em_local_set (i32.const 0))
          (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 1)) ;; br $lp
        (call $out_u8 (i32.const 0x0b))
      (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x0b))
    ;; Print '\n' at 0x0010
    (call $em_i32_const (i32.const 0x0010))
    (call $em_i32_const (i32.const 1))
    (call $em_call (global.get $EM_FN_IO_WRITE))
    (call $em_i32_const (i32.const 0))
    (call $em_body_end (local.get $pos))
  )

  ;; 14: $rt_u32_show(v: 0) -> str_slice
  ;; extra locals: 1=pos (writes backwards in 0x0050..0x0060), 2=len, 3=buf, 4=i
  (func $em_rt_u32_show
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 4)))
    (call $em_i32_const (i32.const 0x0060))
    (call $em_local_set (i32.const 1))
    ;; do { pos--; mem[pos] = 48 + (v % 10); v /= 10; } while (v != 0)
    (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40))
      (call $em_local_get (i32.const 1)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6b))
      (call $em_local_tee (i32.const 1))
      (call $em_local_get (i32.const 0)) (call $em_i32_const (i32.const 10)) (call $out_u8 (i32.const 0x70))
      (call $em_i32_const (i32.const 48)) (call $out_u8 (i32.const 0x6a))
      (call $em_store8 (i32.const 0))
      (call $em_local_get (i32.const 0)) (call $em_i32_const (i32.const 10)) (call $out_u8 (i32.const 0x6e))
      (call $em_local_tee (i32.const 0))
      (call $out_u8 (i32.const 0x0d)) (call $out_u8 (i32.const 0)) ;; br_if loop
    (call $out_u8 (i32.const 0x0b))
    ;; len = 0x60 - pos; buf = alloc(len)
    (call $em_i32_const (i32.const 0x0060)) (call $em_local_get (i32.const 1)) (call $out_u8 (i32.const 0x6b))
    (call $em_local_tee (i32.const 2))
    (call $em_call (global.get $EM_FN_ALLOC))
    (call $em_local_set (i32.const 3))
    ;; copy len bytes from pos to buf
    (call $out_u8 (i32.const 0x02)) (call $out_u8 (i32.const 0x40))
      (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40))
        (call $em_local_get (i32.const 4)) (call $em_local_get (i32.const 2)) (call $out_u8 (i32.const 0x4f))
        (call $out_u8 (i32.const 0x0d)) (call $out_u8 (i32.const 1))
        (call $em_local_get (i32.const 3)) (call $em_local_get (i32.const 4)) (call $out_u8 (i32.const 0x6a))
        (call $em_local_get (i32.const 1)) (call $em_local_get (i32.const 4)) (call $out_u8 (i32.const 0x6a))
        (call $em_load8_u (i32.const 0))
        (call $em_store8 (i32.const 0))
        (call $em_local_get (i32.const 4)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6a))
        (call $em_local_set (i32.const 4))
        (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 0))
      (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x0b))
    ;; return ctor2(12, buf, len)
    (call $em_i32_const (i32.const 12))
    (call $em_local_get (i32.const 3))
    (call $em_local_get (i32.const 2))
    (call $em_call (global.get $EM_FN_CTOR2))
    (call $em_body_end (local.get $pos))
  )

  ;; 15: $rt_str_concat(a: 0, b: 1) -> str_slice
  ;; Handles TAG_STR_SLICE (12), TAG_SCON (11), TAG_SNIL (10)
  ;; extra locals: 2=lenA, 3=lenB, 4=buf, 5=out_p, 6=cur, 7=i
  (func $em_rt_str_concat
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 6)))
    ;; Compute lenA (into local 2)
    (call $em_local_get (i32.const 0)) (call $em_local_set (i32.const 6))
    (call $out_u8 (i32.const 0x02)) (call $out_u8 (i32.const 0x40))
      (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40))
        (call $em_local_get (i32.const 6)) (call $em_load (i32.const 0))
        (call $em_i32_const (i32.const 12)) (call $out_u8 (i32.const 0x46))
        (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
          (call $em_local_get (i32.const 2))
          (call $em_local_get (i32.const 6)) (call $em_load (i32.const 8))
          (call $out_u8 (i32.const 0x6a)) (call $em_local_set (i32.const 2))
          (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 2))
        (call $out_u8 (i32.const 0x0b))
        (call $em_local_get (i32.const 6)) (call $em_load (i32.const 0))
        (call $em_i32_const (i32.const 11)) (call $out_u8 (i32.const 0x46))
        (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
          (call $em_local_get (i32.const 2)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6a)) (call $em_local_set (i32.const 2))
          (call $em_local_get (i32.const 6)) (call $em_load (i32.const 8)) (call $em_local_set (i32.const 6))
          (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 1))
        (call $out_u8 (i32.const 0x0b))
      (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x0b))
    ;; Compute lenB (into local 3)
    (call $em_local_get (i32.const 1)) (call $em_local_set (i32.const 6))
    (call $out_u8 (i32.const 0x02)) (call $out_u8 (i32.const 0x40))
      (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40))
        (call $em_local_get (i32.const 6)) (call $em_load (i32.const 0))
        (call $em_i32_const (i32.const 12)) (call $out_u8 (i32.const 0x46))
        (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
          (call $em_local_get (i32.const 3))
          (call $em_local_get (i32.const 6)) (call $em_load (i32.const 8))
          (call $out_u8 (i32.const 0x6a)) (call $em_local_set (i32.const 3))
          (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 2))
        (call $out_u8 (i32.const 0x0b))
        (call $em_local_get (i32.const 6)) (call $em_load (i32.const 0))
        (call $em_i32_const (i32.const 11)) (call $out_u8 (i32.const 0x46))
        (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
          (call $em_local_get (i32.const 3)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6a)) (call $em_local_set (i32.const 3))
          (call $em_local_get (i32.const 6)) (call $em_load (i32.const 8)) (call $em_local_set (i32.const 6))
          (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 1))
        (call $out_u8 (i32.const 0x0b))
      (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x0b))
    ;; buf = alloc(lenA + lenB); out_p = buf
    (call $em_local_get (i32.const 2)) (call $em_local_get (i32.const 3)) (call $out_u8 (i32.const 0x6a))
    (call $em_call (global.get $EM_FN_ALLOC))
    (call $em_local_tee (i32.const 4))
    (call $em_local_set (i32.const 5))
    ;; Copy A bytes into out_p
    (call $em_rt_copy_str_to_outp (i32.const 0))
    ;; Copy B bytes into out_p
    (call $em_rt_copy_str_to_outp (i32.const 1))
    ;; Return ctor2(12, buf, lenA + lenB)
    (call $em_i32_const (i32.const 12))
    (call $em_local_get (i32.const 4))
    (call $em_local_get (i32.const 2)) (call $em_local_get (i32.const 3)) (call $out_u8 (i32.const 0x6a))
    (call $em_call (global.get $EM_FN_CTOR2))
    (call $em_body_end (local.get $pos))
  )

  ;; Helper emitted inside $rt_str_concat: copy string in local `src_loc` to `local 5 (out_p)` using locals 6, 7
  (func $em_rt_copy_str_to_outp (param $src_loc i32)
    (call $em_local_get (local.get $src_loc)) (call $em_local_set (i32.const 6))
    (call $out_u8 (i32.const 0x02)) (call $out_u8 (i32.const 0x40))
      (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40))
        (call $em_local_get (i32.const 6)) (call $em_load (i32.const 0))
        (call $em_i32_const (i32.const 12)) (call $out_u8 (i32.const 0x46))
        (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
          ;; slice loop: for i = 0..slice.len-1
          (call $em_i32_const (i32.const 0)) (call $em_local_set (i32.const 7))
          (call $out_u8 (i32.const 0x02)) (call $out_u8 (i32.const 0x40))
            (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40))
              (call $em_local_get (i32.const 7))
              (call $em_local_get (i32.const 6)) (call $em_load (i32.const 8))
              (call $out_u8 (i32.const 0x4f))
              (call $out_u8 (i32.const 0x0d)) (call $out_u8 (i32.const 1))
              (call $em_local_get (i32.const 5))
              (call $em_local_get (i32.const 6)) (call $em_load (i32.const 4))
              (call $em_local_get (i32.const 7)) (call $out_u8 (i32.const 0x6a))
              (call $em_load8_u (i32.const 0))
              (call $em_store8 (i32.const 0))
              (call $em_local_get (i32.const 5)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6a)) (call $em_local_set (i32.const 5))
              (call $em_local_get (i32.const 7)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6a)) (call $em_local_set (i32.const 7))
              (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 0))
            (call $out_u8 (i32.const 0x0b))
          (call $out_u8 (i32.const 0x0b))
          (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 2))
        (call $out_u8 (i32.const 0x0b))
        (call $em_local_get (i32.const 6)) (call $em_load (i32.const 0))
        (call $em_i32_const (i32.const 11)) (call $out_u8 (i32.const 0x46))
        (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
          (call $em_local_get (i32.const 5))
          (call $em_local_get (i32.const 6)) (call $em_load (i32.const 4))
          (call $em_store8 (i32.const 0))
          (call $em_local_get (i32.const 5)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6a)) (call $em_local_set (i32.const 5))
          (call $em_local_get (i32.const 6)) (call $em_load (i32.const 8)) (call $em_local_set (i32.const 6))
          (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 1))
        (call $out_u8 (i32.const 0x0b))
      (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x0b))
  )

  ;; 16: $rt_str_uncons(s: 0) -> SNil or SCon
  ;; extra locals: 1=ptr, 2=len
  (func $em_rt_str_uncons
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 2)))
    (call $em_local_get (i32.const 0)) (call $em_load (i32.const 0))
    (call $em_i32_const (i32.const 12)) (call $out_u8 (i32.const 0x46))
    (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x7f))
      (call $em_local_get (i32.const 0)) (call $em_load (i32.const 4)) (call $em_local_set (i32.const 1))
      (call $em_local_get (i32.const 0)) (call $em_load (i32.const 8)) (call $em_local_tee (i32.const 2))
      (call $out_u8 (i32.const 0x45)) ;; len == 0
      (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x7f))
        (call $em_i32_const (i32.const 10)) (call $em_call (global.get $EM_FN_CTOR0)) ;; SNil
      (call $out_u8 (i32.const 0x05))
        ;; SCon(mem[ptr], slice(ptr+1, len-1))
        (call $em_i32_const (i32.const 11))
        (call $em_local_get (i32.const 1)) (call $em_load8_u (i32.const 0))
        (call $em_i32_const (i32.const 12))
        (call $em_local_get (i32.const 1)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6a))
        (call $em_local_get (i32.const 2)) (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6b))
        (call $em_call (global.get $EM_FN_CTOR2))
        (call $em_call (global.get $EM_FN_CTOR2))
      (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x05))
      (call $em_local_get (i32.const 0))
    (call $out_u8 (i32.const 0x0b))
    (call $em_body_end (local.get $pos))
  )

  ;; 17: $rt_bool_show(v: 0) -> 0x0014 ("True") or 0x0024 ("False")
  (func $em_rt_bool_show
    (local $pos i32)
    (local.set $pos (call $em_body_begin (i32.const 0)))
    (call $em_local_get (i32.const 0))
    (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x7f))
      (call $em_i32_const (i32.const 0x0014))
    (call $out_u8 (i32.const 0x05))
      (call $em_i32_const (i32.const 0x0024))
    (call $out_u8 (i32.const 0x0b))
    (call $em_body_end (local.get $pos))
  )

  ;; ==========================================================================
  ;; Unboxed F32 Expression Chain Emitter (-O2, eliminates reinterpret pairs)
  ;; ==========================================================================

  (func $em_expr_f32 (param $id i32)
    (local $off i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (if (i32.eqz (local.get $id))
      (then (call $em_f32_const (i32.const 0)) (return)))
    (local.set $off (call $ir_off (local.get $id)))
    (local.set $op (i32.load          (local.get $off)))
    (local.set $a  (i32.load offset=4 (local.get $off)))
    (local.set $b  (i32.load offset=8 (local.get $off)))
    (local.set $c  (i32.load offset=12 (local.get $off)))
    ;; IR_CONST -> direct f32.const
    (if (i32.eq (local.get $op) (i32.const 1))
      (then (call $em_f32_const (local.get $a)) (return)))
    ;; IR_BINOP f32.add/sub/mul/div (20..23)
    (if (i32.and (i32.eq (local.get $op) (i32.const 5))
                 (i32.and (i32.ge_u (local.get $a) (i32.const 20)) (i32.le_u (local.get $a) (i32.const 23))))
      (then
        (call $em_expr_f32 (local.get $b))
        (call $em_expr_f32 (local.get $c))
        (if (i32.eq (local.get $a) (i32.const 20)) (then (call $out_u8 (i32.const 0x92)) (return)))
        (if (i32.eq (local.get $a) (i32.const 21)) (then (call $out_u8 (i32.const 0x93)) (return)))
        (if (i32.eq (local.get $a) (i32.const 22)) (then (call $out_u8 (i32.const 0x94)) (return)))
        (if (i32.eq (local.get $a) (i32.const 23)) (then (call $out_u8 (i32.const 0x95)) (return)))
        (return)))
    ;; IR_UNOP f32 neg(3)/sqrt(4)/abs(5)/floor(6) and u32_to_f32(7)
    (if (i32.eq (local.get $op) (i32.const 6))
      (then
        (if (i32.eq (local.get $a) (i32.const 3)) (then (call $em_expr_f32 (local.get $b)) (call $out_u8 (i32.const 0x8c)) (return)))
        (if (i32.eq (local.get $a) (i32.const 4)) (then (call $em_expr_f32 (local.get $b)) (call $out_u8 (i32.const 0x91)) (return)))
        (if (i32.eq (local.get $a) (i32.const 5)) (then (call $em_expr_f32 (local.get $b)) (call $out_u8 (i32.const 0x8b)) (return)))
        (if (i32.eq (local.get $a) (i32.const 6)) (then (call $em_expr_f32 (local.get $b)) (call $out_u8 (i32.const 0x8e)) (return)))
        (if (i32.eq (local.get $a) (i32.const 7)) (then (call $em_expr (local.get $b)) (call $out_u8 (i32.const 0xb3)) (return)))))
    ;; Fallback: emit i32 bits and reinterpret as f32
    (call $em_expr (local.get $id))
    (call $out_u8 (i32.const 0xbe)) ;; f32.reinterpret_i32
  )

  ;; ==========================================================================
  ;; Wasm SIMD128 (i32x4 & f32x4) Vectorized Loop Emitter (-O2)
  ;; ==========================================================================

  (func $em_v128_expr (param $id i32) (param $idx_loc i32) (param $is_f32 i32)
    (local $off i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local.set $off (call $ir_off (local.get $id)))
    (local.set $op (i32.load          (local.get $off)))
    (local.set $a  (i32.load offset=4 (local.get $off)))
    (local.set $b  (i32.load offset=8 (local.get $off)))
    (local.set $c  (i32.load offset=12 (local.get $off)))

    ;; IR_CONST -> f32x4.splat or i32x4.splat
    (if (i32.eq (local.get $op) (i32.const 1))
      (then
        (if (local.get $is_f32)
          (then (call $em_f32_const (local.get $a)) (call $em_simd_op (i32.const 19))) ;; f32x4.splat
          (else (call $em_i32_const (local.get $a)) (call $em_simd_op (i32.const 17)))) ;; i32x4.splat
        (return)))

    ;; IR_LOCAL_GET
    (if (i32.eq (local.get $op) (i32.const 2))
      (then
        ;; Loop index i -> i32x4.add(i32x4.splat(i), v128.const [0,1,2,3])
        (if (i32.eq (local.get $a) (local.get $idx_loc))
          (then
            (call $em_local_get (local.get $idx_loc))
            (call $em_simd_op (i32.const 17)) ;; i32x4.splat
            (call $em_simd_op (i32.const 12)) ;; v128.const [0,1,2,3]
            (call $em_u32_le (i32.const 0))
            (call $em_u32_le (i32.const 1))
            (call $em_u32_le (i32.const 2))
            (call $em_u32_le (i32.const 3))
            (call $em_simd_op (i32.const 174)) ;; i32x4.add
            (return)))
        ;; Loop-invariant parameter -> splat
        (if (local.get $is_f32)
          (then
            (call $em_local_get (local.get $a))
            (call $out_u8 (i32.const 0xbe)) ;; f32.reinterpret_i32
            (call $em_simd_op (i32.const 19))) ;; f32x4.splat
          (else
            (call $em_local_get (local.get $a))
            (call $em_simd_op (i32.const 17)))) ;; i32x4.splat
        (return)))

    ;; IR_ARR_GET(arr_param, idx_loc) -> v128.load align=2 offset=0
    (if (i32.eq (local.get $op) (i32.const 17))
      (then
        (call $em_local_get (i32.load offset=4 (call $ir_off (local.get $a))))
        (call $em_load (i32.const 8)) ;; arr.data_ptr
        (call $em_local_get (local.get $idx_loc))
        (call $em_i32_const (i32.const 2))
        (call $out_u8 (i32.const 0x74)) ;; shl
        (call $out_u8 (i32.const 0x6a)) ;; add
        (call $em_simd_op (i32.const 0)) ;; v128.load
        (call $out_u8 (i32.const 0x02))  ;; align=2 (4-byte)
        (call $out_u8 (i32.const 0x00))  ;; offset=0
        (return)))

    ;; IR_BINOP
    (if (i32.eq (local.get $op) (i32.const 5))
      (then
        (call $em_v128_expr (local.get $b) (local.get $idx_loc) (local.get $is_f32))
        (call $em_v128_expr (local.get $c) (local.get $idx_loc) (local.get $is_f32))
        (if (i32.eq (local.get $a) (i32.const 0))  (then (call $em_simd_op (i32.const 174)) (return))) ;; i32x4.add
        (if (i32.eq (local.get $a) (i32.const 1))  (then (call $em_simd_op (i32.const 177)) (return))) ;; i32x4.sub
        (if (i32.eq (local.get $a) (i32.const 2))  (then (call $em_simd_op (i32.const 181)) (return))) ;; i32x4.mul
        (if (i32.eq (local.get $a) (i32.const 20)) (then (call $em_simd_op (i32.const 228)) (return))) ;; f32x4.add
        (if (i32.eq (local.get $a) (i32.const 21)) (then (call $em_simd_op (i32.const 229)) (return))) ;; f32x4.sub
        (if (i32.eq (local.get $a) (i32.const 22)) (then (call $em_simd_op (i32.const 230)) (return))) ;; f32x4.mul
        (if (i32.eq (local.get $a) (i32.const 23)) (then (call $em_simd_op (i32.const 231)) (return))) ;; f32x4.div
        (return)))

    ;; IR_UNOP
    (if (i32.eq (local.get $op) (i32.const 6))
      (then
        (call $em_v128_expr (local.get $b) (local.get $idx_loc) (local.get $is_f32))
        (if (i32.eq (local.get $a) (i32.const 3)) (then (call $em_simd_op (i32.const 225)) (return))) ;; f32x4.neg
        (if (i32.eq (local.get $a) (i32.const 4)) (then (call $em_simd_op (i32.const 227)) (return))) ;; f32x4.sqrt
        (if (i32.eq (local.get $a) (i32.const 5)) (then (call $em_simd_op (i32.const 224)) (return))) ;; f32x4.abs
        (return)))
  )

  ;; Emit 4-wide SIMD128 vector prologue loop before scalar tail loop
  (func $em_simd_prologue (param $doff i32) (param $v_acc_loc i32)
    (local $kind i32)
    (local $idx_loc i32)
    (local $len_loc i32)
    (local $tgt_loc i32)
    (local $val_expr i32)
    (local $is_f32 i32)
    (local $lane i32)

    (local.set $kind     (i32.load          (local.get $doff)))
    (local.set $idx_loc  (i32.load offset=4 (local.get $doff)))
    (local.set $len_loc  (i32.load offset=8 (local.get $doff)))
    (local.set $tgt_loc  (i32.load offset=12 (local.get $doff)))
    (local.set $val_expr (i32.load offset=16 (local.get $doff)))
    (local.set $is_f32   (i32.or (i32.eq (local.get $kind) (i32.const 2)) (i32.eq (local.get $kind) (i32.const 4))))

    ;; Reduction init: $v_acc = i32x4.splat(0) for kind==3 (i32x4 reduction)
    (if (i32.eq (local.get $kind) (i32.const 3))
      (then
        (call $em_i32_const (i32.const 0))
        (call $em_simd_op (i32.const 17)) ;; i32x4.splat(0)
        (call $em_local_set (local.get $v_acc_loc))))

    ;; block $vdone { loop $vlp { ... } }
    (call $out_u8 (i32.const 0x02)) (call $out_u8 (i32.const 0x40))
      (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x40))
        ;; if (i >= n) br $vdone
        (call $em_local_get (local.get $idx_loc))
        (call $em_local_get (local.get $len_loc))
        (call $out_u8 (i32.const 0x4f)) ;; i32.ge_u
        (call $out_u8 (i32.const 0x0d)) (call $out_u8 (i32.const 1))
        ;; if ((n - i) < 4) br $vdone
        (call $em_local_get (local.get $len_loc))
        (call $em_local_get (local.get $idx_loc))
        (call $out_u8 (i32.const 0x6b)) ;; i32.sub
        (call $em_i32_const (i32.const 4))
        (call $out_u8 (i32.const 0x49)) ;; i32.lt_u
        (call $out_u8 (i32.const 0x0d)) (call $out_u8 (i32.const 1))

        (if (i32.le_u (local.get $kind) (i32.const 2))
          (then
            ;; Map: v128.store(dst.data + (i << 2), vec(val_expr))
            (call $em_local_get (local.get $tgt_loc))
            (call $em_load (i32.const 8))
            (call $em_local_get (local.get $idx_loc))
            (call $em_i32_const (i32.const 2))
            (call $out_u8 (i32.const 0x74))
            (call $out_u8 (i32.const 0x6a))
            (call $em_v128_expr (local.get $val_expr) (local.get $idx_loc) (local.get $is_f32))
            (call $em_simd_op (i32.const 11)) ;; v128.store
            (call $out_u8 (i32.const 0x02))   ;; align=2
            (call $out_u8 (i32.const 0x00)))  ;; offset=0
          (else
            (if (i32.eq (local.get $kind) (i32.const 3))
              (then
                ;; i32x4 Reduction (100% associative/bit-exact): $v_acc = i32x4.add($v_acc, vec(val_expr))
                (call $em_local_get (local.get $v_acc_loc))
                (call $em_v128_expr (local.get $val_expr) (local.get $idx_loc) (i32.const 0))
                (call $em_simd_op (i32.const 174)) ;; i32x4.add
                (call $em_local_set (local.get $v_acc_loc)))
              (else
                ;; f32x4 Reduction (bit-exact IEEE-754 order): compute 4-wide v128, then fold lanes 0..3 into acc
                (call $em_v128_expr (local.get $val_expr) (local.get $idx_loc) (i32.const 1))
                (call $em_local_set (local.get $v_acc_loc))
                (call $em_local_get (local.get $tgt_loc))
                (call $out_u8 (i32.const 0xbe)) ;; f32.reinterpret_i32
                (local.set $lane (i32.const 0))
                (block $h4_done
                  (loop $h4_lp
                    (br_if $h4_done (i32.ge_u (local.get $lane) (i32.const 4)))
                    (call $em_local_get (local.get $v_acc_loc))
                    (call $em_simd_op (i32.const 31)) ;; f32x4.extract_lane
                    (call $out_u8 (local.get $lane))
                    (call $out_u8 (i32.const 0x92))   ;; f32.add
                    (local.set $lane (i32.add (local.get $lane) (i32.const 1)))
                    (br $h4_lp)
                  )
                )
                (call $out_u8 (i32.const 0xbc)) ;; i32.reinterpret_f32
                (call $em_local_set (local.get $tgt_loc))))))

        ;; i += 4; br $vlp
        (call $em_local_get (local.get $idx_loc))
        (call $em_i32_const (i32.const 4))
        (call $out_u8 (i32.const 0x6a))
        (call $em_local_set (local.get $idx_loc))
        (call $out_u8 (i32.const 0x0c)) (call $out_u8 (i32.const 0))
      (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x0b))

    ;; Horizontal reduction epilogue for kind 3 (i32x4)
    (if (i32.eq (local.get $kind) (i32.const 3))
      (then
        (call $em_local_get (local.get $tgt_loc))
        (local.set $lane (i32.const 0))
        (block $h3_done
          (loop $h3_lp
            (br_if $h3_done (i32.ge_u (local.get $lane) (i32.const 4)))
            (call $em_local_get (local.get $v_acc_loc))
            (call $em_simd_op (i32.const 27)) ;; i32x4.extract_lane
            (call $out_u8 (local.get $lane))
            (call $out_u8 (i32.const 0x6a))   ;; i32.add
            (local.set $lane (i32.add (local.get $lane) (i32.const 1)))
            (br $h3_lp)
          )
        )
        (call $em_local_set (local.get $tgt_loc))))
  )

  ;; ==========================================================================
  ;; IR Expression -> Wasm Bytecode Emitter
  ;; ==========================================================================

  (func $em_expr (param $id i32)
    (local $off i32)
    (local $op i32)
    (local $a i32)
    (local $b i32)
    (local $c i32)
    (local $d i32)
    (local $cur i32)
    (local $tmp i32)
    (local $i i32)

    (if (i32.eqz (local.get $id))
      (then
        (call $em_i32_const (i32.const 0))
        (return)))

    (local.set $off (call $ir_off (local.get $id)))
    (local.set $op (i32.load          (local.get $off)))
    (local.set $a  (i32.load offset=4 (local.get $off)))
    (local.set $b  (i32.load offset=8 (local.get $off)))
    (local.set $c  (i32.load offset=12 (local.get $off)))
    (local.set $d  (i32.load offset=16 (local.get $off)))

    ;; 1: IR_CONST
    (if (i32.eq (local.get $op) (i32.const 1))
      (then (call $em_i32_const (local.get $a)) (return)))

    ;; 2: IR_LOCAL_GET
    (if (i32.eq (local.get $op) (i32.const 2))
      (then (call $em_local_get (local.get $a)) (return)))

    ;; 3: IR_LOCAL_SET (a=lidx, b=val, c=body)
    (if (i32.eq (local.get $op) (i32.const 3))
      (then
        (call $em_expr (local.get $b))
        (call $em_local_set (local.get $a))
        (call $em_expr (local.get $c))
        (return)))

    ;; 4: IR_SEQ (a=first, b=second)
    (if (i32.eq (local.get $op) (i32.const 4))
      (then
        (call $em_expr (local.get $a))
        (call $out_u8 (i32.const 0x1a)) ;; drop
        (call $em_expr (local.get $b))
        (return)))

    ;; 5: IR_BINOP (a=kind, b=lhs, c=rhs)
    (if (i32.eq (local.get $op) (i32.const 5))
      (then
        ;; 40: str_concat
        (if (i32.eq (local.get $a) (i32.const 40))
          (then
            (call $em_expr (local.get $b))
            (call $em_expr (local.get $c))
            (call $em_call (global.get $EM_FN_STR_CONCAT))
            (return)))
        ;; 20..29: F32 binary ops (at -O2, use unboxed f32 chains!)
        (if (i32.and (i32.ge_u (local.get $a) (i32.const 20)) (i32.le_u (local.get $a) (i32.const 29)))
          (then
            (if (i32.ge_u (global.get $em_opt_lvl) (i32.const 2))
              (then
                (call $em_expr_f32 (local.get $b))
                (call $em_expr_f32 (local.get $c)))
              (else
                (call $em_expr (local.get $b))
                (call $out_u8 (i32.const 0xbe)) ;; f32.reinterpret_i32
                (call $em_expr (local.get $c))
                (call $out_u8 (i32.const 0xbe)))) ;; f32.reinterpret_i32
            (if (i32.eq (local.get $a) (i32.const 20)) (then (call $out_u8 (i32.const 0x92)) (call $out_u8 (i32.const 0xbc)) (return)))
            (if (i32.eq (local.get $a) (i32.const 21)) (then (call $out_u8 (i32.const 0x93)) (call $out_u8 (i32.const 0xbc)) (return)))
            (if (i32.eq (local.get $a) (i32.const 22)) (then (call $out_u8 (i32.const 0x94)) (call $out_u8 (i32.const 0xbc)) (return)))
            (if (i32.eq (local.get $a) (i32.const 23)) (then (call $out_u8 (i32.const 0x95)) (call $out_u8 (i32.const 0xbc)) (return)))
            (if (i32.eq (local.get $a) (i32.const 24)) (then (call $out_u8 (i32.const 0x5b)) (return)))
            (if (i32.eq (local.get $a) (i32.const 25)) (then (call $out_u8 (i32.const 0x5c)) (return)))
            (if (i32.eq (local.get $a) (i32.const 26)) (then (call $out_u8 (i32.const 0x5d)) (return)))
            (if (i32.eq (local.get $a) (i32.const 27)) (then (call $out_u8 (i32.const 0x5f)) (return)))
            (if (i32.eq (local.get $a) (i32.const 28)) (then (call $out_u8 (i32.const 0x5e)) (return)))
            (if (i32.eq (local.get $a) (i32.const 29)) (then (call $out_u8 (i32.const 0x60)) (return)))
            (return)))
        ;; 16: log_and (short-circuit)
        (if (i32.eq (local.get $a) (i32.const 16))
          (then
            (call $em_expr (local.get $b))
            (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x7f))
            (global.set $em_loop_depth (i32.add (global.get $em_loop_depth) (i32.const 1)))
              (call $em_expr (local.get $c))
              (call $em_i32_const (i32.const 0)) (call $out_u8 (i32.const 0x47))
            (call $out_u8 (i32.const 0x05))
              (call $em_i32_const (i32.const 0))
            (call $out_u8 (i32.const 0x0b))
            (global.set $em_loop_depth (i32.sub (global.get $em_loop_depth) (i32.const 1)))
            (return)))
        ;; 17: log_or (short-circuit)
        (if (i32.eq (local.get $a) (i32.const 17))
          (then
            (call $em_expr (local.get $b))
            (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x7f))
            (global.set $em_loop_depth (i32.add (global.get $em_loop_depth) (i32.const 1)))
              (call $em_i32_const (i32.const 1))
            (call $out_u8 (i32.const 0x05))
              (call $em_expr (local.get $c))
              (call $em_i32_const (i32.const 0)) (call $out_u8 (i32.const 0x47))
            (call $out_u8 (i32.const 0x0b))
            (global.set $em_loop_depth (i32.sub (global.get $em_loop_depth) (i32.const 1)))
            (return)))
        ;; At -O2, fast-path power-of-2 rem_u (e.g. idx % arr.len where len is 256/512!)
        ;; Preserves trap-on-zero: if (rhs != 0 && (rhs & (rhs - 1)) == 0) (lhs & (rhs - 1)) else (lhs % rhs)
        (if (i32.and (i32.ge_u (global.get $em_opt_lvl) (i32.const 2))
              (i32.and (i32.eq (local.get $a) (i32.const 4))
                       (i32.le_u (i32.add (global.get $em_nest) (i32.const 2)) (i32.const 11))))
          (then
            (local.set $tmp (i32.add (global.get $em_tmp_base) (global.get $em_nest)))
            (call $em_expr (local.get $b))
            (call $em_local_set (local.get $tmp))
            (global.set $em_nest (i32.add (global.get $em_nest) (i32.const 1)))
            (call $em_expr (local.get $c))
            (call $em_local_set (i32.add (local.get $tmp) (i32.const 1)))
            (global.set $em_nest (i32.sub (global.get $em_nest) (i32.const 1)))
            ;; cond: (rhs != 0) & ((rhs & (rhs - 1)) == 0)
            (call $em_local_get (i32.add (local.get $tmp) (i32.const 1)))
            (call $em_i32_const (i32.const 0)) (call $out_u8 (i32.const 0x47)) ;; ne 0
            (call $em_local_get (i32.add (local.get $tmp) (i32.const 1)))
            (call $em_local_get (i32.add (local.get $tmp) (i32.const 1)))
            (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6b)) ;; rhs - 1
            (call $out_u8 (i32.const 0x71)) ;; and
            (call $out_u8 (i32.const 0x45)) ;; eqz
            (call $out_u8 (i32.const 0x71)) ;; and
            (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x7f)) ;; if i32
              (call $em_local_get (local.get $tmp))
              (call $em_local_get (i32.add (local.get $tmp) (i32.const 1)))
              (call $em_i32_const (i32.const 1)) (call $out_u8 (i32.const 0x6b))
              (call $out_u8 (i32.const 0x71)) ;; lhs & (rhs - 1)
            (call $out_u8 (i32.const 0x05))
              (call $em_local_get (local.get $tmp))
              (call $em_local_get (i32.add (local.get $tmp) (i32.const 1)))
              (call $out_u8 (i32.const 0x70)) ;; i32.rem_u
            (call $out_u8 (i32.const 0x0b))
            (return)))
        ;; 0..15: standard i32/U32 binary ops
        (call $em_expr (local.get $b))
        (call $em_expr (local.get $c))
        (if (i32.eq (local.get $a) (i32.const 0))  (then (call $out_u8 (i32.const 0x6a)) (return)))
        (if (i32.eq (local.get $a) (i32.const 1))  (then (call $out_u8 (i32.const 0x6b)) (return)))
        (if (i32.eq (local.get $a) (i32.const 2))  (then (call $out_u8 (i32.const 0x6c)) (return)))
        (if (i32.eq (local.get $a) (i32.const 3))  (then (call $out_u8 (i32.const 0x6e)) (return)))
        (if (i32.eq (local.get $a) (i32.const 4))  (then (call $out_u8 (i32.const 0x70)) (return)))
        (if (i32.eq (local.get $a) (i32.const 5))  (then (call $out_u8 (i32.const 0x71)) (return)))
        (if (i32.eq (local.get $a) (i32.const 6))  (then (call $out_u8 (i32.const 0x72)) (return)))
        (if (i32.eq (local.get $a) (i32.const 7))  (then (call $out_u8 (i32.const 0x73)) (return)))
        (if (i32.eq (local.get $a) (i32.const 8))  (then (call $out_u8 (i32.const 0x74)) (return)))
        (if (i32.eq (local.get $a) (i32.const 9))  (then (call $out_u8 (i32.const 0x76)) (return)))
        (if (i32.eq (local.get $a) (i32.const 10)) (then (call $out_u8 (i32.const 0x46)) (return)))
        (if (i32.eq (local.get $a) (i32.const 11)) (then (call $out_u8 (i32.const 0x47)) (return)))
        (if (i32.eq (local.get $a) (i32.const 12)) (then (call $out_u8 (i32.const 0x49)) (return)))
        (if (i32.eq (local.get $a) (i32.const 13)) (then (call $out_u8 (i32.const 0x4d)) (return)))
        (if (i32.eq (local.get $a) (i32.const 14)) (then (call $out_u8 (i32.const 0x4b)) (return)))
        (if (i32.eq (local.get $a) (i32.const 15)) (then (call $out_u8 (i32.const 0x4f)) (return)))
        (return)))

    ;; 6: IR_UNOP (a=kind, b=operand)
    (if (i32.eq (local.get $op) (i32.const 6))
      (then
        (if (i32.eq (local.get $a) (i32.const 0)) ;; i32_neg
          (then (call $em_i32_const (i32.const 0)) (call $em_expr (local.get $b)) (call $out_u8 (i32.const 0x6b)) (return)))
        (if (i32.eq (local.get $a) (i32.const 1)) ;; i32_not
          (then (call $em_expr (local.get $b)) (call $em_i32_const (i32.const -1)) (call $out_u8 (i32.const 0x73)) (return)))
        (if (i32.eq (local.get $a) (i32.const 2)) ;; log_not / is_zero
          (then (call $em_expr (local.get $b)) (call $out_u8 (i32.const 0x45)) (return)))
        (if (i32.eq (local.get $a) (i32.const 3)) ;; f32_neg
          (then
            (if (i32.ge_u (global.get $em_opt_lvl) (i32.const 2))
              (then (call $em_expr_f32 (local.get $b)) (call $out_u8 (i32.const 0x8c)) (call $out_u8 (i32.const 0xbc)) (return)))
            (call $em_expr (local.get $b)) (call $out_u8 (i32.const 0xbe)) (call $out_u8 (i32.const 0x8c)) (call $out_u8 (i32.const 0xbc)) (return)))
        (if (i32.eq (local.get $a) (i32.const 4)) ;; f32_sqrt
          (then
            (if (i32.ge_u (global.get $em_opt_lvl) (i32.const 2))
              (then (call $em_expr_f32 (local.get $b)) (call $out_u8 (i32.const 0x91)) (call $out_u8 (i32.const 0xbc)) (return)))
            (call $em_expr (local.get $b)) (call $out_u8 (i32.const 0xbe)) (call $out_u8 (i32.const 0x91)) (call $out_u8 (i32.const 0xbc)) (return)))
        (if (i32.eq (local.get $a) (i32.const 5)) ;; f32_abs
          (then
            (if (i32.ge_u (global.get $em_opt_lvl) (i32.const 2))
              (then (call $em_expr_f32 (local.get $b)) (call $out_u8 (i32.const 0x8b)) (call $out_u8 (i32.const 0xbc)) (return)))
            (call $em_expr (local.get $b)) (call $out_u8 (i32.const 0xbe)) (call $out_u8 (i32.const 0x8b)) (call $out_u8 (i32.const 0xbc)) (return)))
        (if (i32.eq (local.get $a) (i32.const 6)) ;; f32_floor
          (then
            (if (i32.ge_u (global.get $em_opt_lvl) (i32.const 2))
              (then (call $em_expr_f32 (local.get $b)) (call $out_u8 (i32.const 0x8e)) (call $out_u8 (i32.const 0xbc)) (return)))
            (call $em_expr (local.get $b)) (call $out_u8 (i32.const 0xbe)) (call $out_u8 (i32.const 0x8e)) (call $out_u8 (i32.const 0xbc)) (return)))
        (if (i32.eq (local.get $a) (i32.const 7)) ;; u32_to_f32
          (then (call $em_expr (local.get $b)) (call $out_u8 (i32.const 0xb3)) (call $out_u8 (i32.const 0xbc)) (return)))
        (if (i32.eq (local.get $a) (i32.const 8)) ;; f32_to_u32
          (then
            (if (i32.ge_u (global.get $em_opt_lvl) (i32.const 2))
              (then (call $em_expr_f32 (local.get $b)) (call $out_u8 (i32.const 0xa9)) (return)))
            (call $em_expr (local.get $b)) (call $out_u8 (i32.const 0xbe)) (call $out_u8 (i32.const 0xa9)) (return)))
        (if (i32.eq (local.get $a) (i32.const 9)) ;; u32_show
          (then (call $em_expr (local.get $b)) (call $em_call (global.get $EM_FN_U32_SHOW)) (return)))
        (if (i32.eq (local.get $a) (i32.const 10)) ;; bool_show
          (then (call $em_expr (local.get $b)) (call $em_call (global.get $EM_FN_BOOL_SHOW)) (return)))
        (if (i32.eq (local.get $a) (i32.const 12)) ;; io_print
          (then (call $em_expr (local.get $b)) (call $em_call (global.get $EM_FN_IO_PRINT)) (return)))
        (if (i32.eq (local.get $a) (i32.const 13)) ;; arr_len
          (then (call $em_expr (local.get $b)) (call $em_load (i32.const 0)) (return)))
        (call $em_expr (local.get $b))
        (return)))

    ;; 7: IR_IF (a=cond, b=then, c=else, d=select_flag)
    (if (i32.eq (local.get $op) (i32.const 7))
      (then
        ;; Branchless Wasm select (0x1b) for small pure scalar if at -O2
        (if (i32.and (i32.ge_u (global.get $em_opt_lvl) (i32.const 2)) (i32.eq (local.get $d) (i32.const 1)))
          (then
            (call $em_expr (local.get $b))
            (call $em_expr (local.get $c))
            (call $em_expr (local.get $a))
            (call $out_u8 (i32.const 0x1b)) ;; select!
            (return)))
        (call $em_expr (local.get $a))
        (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x7f))
        (global.set $em_loop_depth (i32.add (global.get $em_loop_depth) (i32.const 1)))
        (call $em_expr (local.get $b))
        (call $out_u8 (i32.const 0x05))
        (call $em_expr (local.get $c))
        (call $out_u8 (i32.const 0x0b))
        (global.set $em_loop_depth (i32.sub (global.get $em_loop_depth) (i32.const 1)))
        (return)))

    ;; 8: IR_CALL (a=fid, b=args_head, c=argc, d=is_tail)
    (if (i32.eq (local.get $op) (i32.const 8))
      (then
        ;; Self-tail-recursion -> pop args into params 0..argc-1 in reverse + br $em_loop_depth!
        (if (i32.and (global.get $em_is_self_tco)
              (i32.and (i32.ne (local.get $d) (i32.const 0))
                (i32.and (i32.eq (local.get $a) (global.get $em_cur_fid))
                         (i32.eq (local.get $c) (global.get $em_cur_arity)))))
          (then
            (local.set $cur (local.get $b))
            (local.set $i (i32.const 0))
            (block $sa_done
              (loop $sa_lp
                (br_if $sa_done (i32.eqz (local.get $cur)))
                (if (i32.eq (local.get $i) (global.get $em_tco_ub_p))
                  (then
                    ;; Unboxed ctor param: emit its k field expressions directly onto the stack!
                    (local.set $tmp (i32.load offset=8 (call $ir_off (local.get $cur))))
                    (block $sf_done
                      (loop $sf_lp
                        (br_if $sf_done (i32.eqz (local.get $tmp)))
                        (call $em_expr (local.get $tmp))
                        (local.set $tmp (i32.load offset=20 (call $ir_off (local.get $tmp))))
                        (br $sf_lp)
                      )
                    ))
                  (else
                    (call $em_expr (local.get $cur))))
                (local.set $i (i32.add (local.get $i) (i32.const 1)))
                (local.set $cur (i32.load offset=20 (call $ir_off (local.get $cur))))
                (br $sa_lp)
              )
            )
            (local.set $i (local.get $c))
            (block $st_done
              (loop $st_lp
                (br_if $st_done (i32.eqz (local.get $i)))
                (local.set $i (i32.sub (local.get $i) (i32.const 1)))
                (if (i32.eq (local.get $i) (global.get $em_tco_ub_p))
                  (then
                    (local.set $tmp (global.get $em_tco_ub_k))
                    (block $sp_done
                      (loop $sp_lp
                        (br_if $sp_done (i32.eqz (local.get $tmp)))
                        (local.set $tmp (i32.sub (local.get $tmp) (i32.const 1)))
                        (call $em_local_set (i32.add (global.get $em_tco_ub_base) (local.get $tmp)))
                        (br $sp_lp)
                      )
                    ))
                  (else
                    (call $em_local_set (local.get $i))))
                (br $st_lp)
              )
            )
            (call $out_u8 (i32.const 0x0c)) ;; br
            (call $out_uleb (global.get $em_loop_depth))
            (return)))
        (local.set $cur (local.get $b))
        (block $a_done
          (loop $a_lp
            (br_if $a_done (i32.eqz (local.get $cur)))
            (call $em_expr (local.get $cur))
            (local.set $cur (i32.load offset=20 (call $ir_off (local.get $cur))))
            (br $a_lp)
          )
        )
        (if (i32.and (i32.ne (local.get $d) (i32.const 0)) (i32.eqz (global.get $em_is_arena_rst)))
          (then (call $out_u8 (i32.const 0x12))) ;; return_call!
          (else (call $out_u8 (i32.const 0x10)))) ;; call
        (call $out_uleb (i32.add (global.get $EM_USER_FN_BASE) (local.get $a)))
        (return)))

    ;; 9: IR_CALL_CLOS (a=clos_ir, b=args_head, c=argc, d=is_tail)
    (if (i32.eq (local.get $op) (i32.const 9))
      (then
        (local.set $tmp (i32.add (global.get $em_tmp_base) (global.get $em_nest)))
        (call $em_expr (local.get $a))
        (call $em_local_tee (local.get $tmp)) ;; leaves $env on stack & saves in $tmp
        (global.set $em_nest (i32.add (global.get $em_nest) (i32.const 1)))
        (local.set $cur (local.get $b))
        (block $ca_done
          (loop $ca_lp
            (br_if $ca_done (i32.eqz (local.get $cur)))
            (call $em_expr (local.get $cur))
            (local.set $cur (i32.load offset=20 (call $ir_off (local.get $cur))))
            (br $ca_lp)
          )
        )
        (global.set $em_nest (i32.sub (global.get $em_nest) (i32.const 1)))
        ;; Push table_idx = i32.load(clos_ptr)
        (call $em_local_get (local.get $tmp))
        (call $em_load (i32.const 0))
        (if (i32.and (i32.ne (local.get $d) (i32.const 0)) (i32.eqz (global.get $em_is_arena_rst)))
          (then (call $out_u8 (i32.const 0x13))) ;; return_call_indirect!
          (else (call $out_u8 (i32.const 0x11)))) ;; call_indirect
        (call $out_uleb (i32.add (i32.const 3) (local.get $c))) ;; type = 2 + (1 + argc)
        (call $out_u8 (i32.const 0x00)) ;; table 0
        (return)))

    ;; 10: IR_CTOR (a=tag, b=fields_head, c=arity) & 14: IR_CLOS (a=table_idx, b=caps_head, c=ncaps)
    (if (i32.or (i32.eq (local.get $op) (i32.const 10)) (i32.eq (local.get $op) (i32.const 14)))
      (then
        ;; Unary U32.shl(x) / U32.shr(x) lowered as 1-cap closure (env.0 << y or env.0 >> y):
        ;; emit x << 1 / x >> 1 directly at BOTH -O0 and -O2 (zero closure allocation!)
        (if (i32.and (i32.eq (local.get $op) (i32.const 14))
                     (i32.and (i32.eq (local.get $c) (i32.const 1)) (i32.ne (local.get $b) (i32.const 0))))
          (then
            (local.set $i (i32.const 0))
            (block $sh_done
              (loop $sh_lp
                (br_if $sh_done (i32.ge_u (local.get $i) (global.get $ir_fn_cnt)))
                (local.set $tmp (call $ir_fn_off (local.get $i)))
                (if (i32.and (i32.eq (i32.load offset=20 (local.get $tmp)) (local.get $a))
                             (i32.eq (i32.load offset=4  (local.get $tmp)) (i32.const 2)))
                  (then
                    (local.set $cur (i32.load offset=12 (local.get $tmp))) ;; body
                    (if (i32.and (i32.ne (local.get $cur) (i32.const 0))
                                 (i32.eq (i32.load (call $ir_off (local.get $cur))) (i32.const 5)))
                      (then
                        (local.set $tmp (i32.load offset=4 (call $ir_off (local.get $cur)))) ;; binop kind
                        (if (i32.or (i32.eq (local.get $tmp) (i32.const 8)) (i32.eq (local.get $tmp) (i32.const 9)))
                          (then
                            (call $em_expr (local.get $b))
                            (call $em_i32_const (i32.const 1))
                            (if (i32.eq (local.get $tmp) (i32.const 8))
                              (then (call $out_u8 (i32.const 0x74))) ;; i32.shl
                              (else (call $out_u8 (i32.const 0x76)))) ;; i32.shr_u
                            (return)))))
                    (br $sh_done)))
                (local.set $i (i32.add (local.get $i) (i32.const 1)))
                (br $sh_lp)
              )
            )))
        ;; At -O2, 0-arity IR_CTOR with tag < 48 uses static pre-initialized table at 0x0040 + tag*4!
        (if (i32.and (i32.ge_u (global.get $em_opt_lvl) (i32.const 2))
              (i32.and (i32.eq (local.get $op) (i32.const 10))
                (i32.and (i32.eqz (local.get $c)) (i32.lt_u (local.get $a) (i32.const 48)))))
          (then
            (call $em_i32_const (i32.add (i32.const 0x0040) (i32.shl (local.get $a) (i32.const 2))))
            (return)))
        ;; At -O2, inline fast-path freelist + bump allocation for arity <= 4 (zero call on fast path!)
        ;; Evaluate fields BEFORE allocating so evaluation & heap order matches -O0!
        (if (i32.and (i32.ge_u (global.get $em_opt_lvl) (i32.const 2))
                     (i32.and (i32.le_u (local.get $c) (i32.const 4))
                              (i32.le_u (i32.add (global.get $em_nest) (i32.add (local.get $c) (i32.const 1))) (i32.const 11))))
          (then
            (local.set $tmp (i32.add (global.get $em_tmp_base) (global.get $em_nest)))
            (local.set $cur (local.get $b))
            (local.set $i (i32.const 0))
            (block $fe_done
              (loop $fe_lp
                (br_if $fe_done (i32.eqz (local.get $cur)))
                (call $em_expr (local.get $cur))
                (call $em_local_set (i32.add (local.get $tmp) (local.get $i)))
                (global.set $em_nest (i32.add (global.get $em_nest) (i32.const 1)))
                (local.set $i (i32.add (local.get $i) (i32.const 1)))
                (local.set $cur (i32.load offset=20 (call $ir_off (local.get $cur))))
                (br $fe_lp)
              )
            )
            (global.set $em_nest (i32.sub (global.get $em_nest) (local.get $i)))
            (local.set $cur (i32.add (local.get $tmp) (local.get $c)))
            (local.set $i (i32.shl (i32.add (local.get $c) (i32.const 1)) (i32.const 2)))
            ;; For IR_CTOR with 1 <= c <= 4, try size-class freelist global (1 + c) first!
            (if (i32.and (i32.eq (local.get $op) (i32.const 10)) (i32.gt_u (local.get $c) (i32.const 0)))
              (then
                (call $out_u8 (i32.const 0x23)) (call $out_u8 (i32.add (i32.const 1) (local.get $c))) ;; global.get fl_c
                (call $em_local_tee (local.get $cur))
                (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40)) ;; if ptr != 0
                  (call $em_local_get (local.get $cur))
                  (call $em_load (i32.const 0))
                  (call $out_u8 (i32.const 0x24)) (call $out_u8 (i32.add (i32.const 1) (local.get $c))) ;; global.set fl_c
                (call $out_u8 (i32.const 0x05)) ;; else bump alloc
                  (call $out_u8 (i32.const 0x23)) (call $out_u8 (i32.const 0))
                  (call $em_local_tee (local.get $cur))
                  (call $em_i32_const (local.get $i))
                  (call $out_u8 (i32.const 0x6a))
                  (call $out_u8 (i32.const 0x23)) (call $out_u8 (i32.const 1))
                  (call $out_u8 (i32.const 0x4b))
                  (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
                    (call $em_i32_const (local.get $i))
                    (call $em_call (global.get $EM_FN_ALLOC))
                    (call $em_local_set (local.get $cur))
                  (call $out_u8 (i32.const 0x05))
                    (call $em_local_get (local.get $cur))
                    (call $em_i32_const (local.get $i))
                    (call $out_u8 (i32.const 0x6a))
                    (call $out_u8 (i32.const 0x24)) (call $out_u8 (i32.const 0))
                  (call $out_u8 (i32.const 0x0b))
                (call $out_u8 (i32.const 0x0b)))
              (else
                ;; ptr = $hp; if (ptr + sz > $hp_limit) ptr = rt_alloc(sz) else $hp = ptr + sz
                (call $out_u8 (i32.const 0x23)) (call $out_u8 (i32.const 0)) ;; global.get 0 ($hp)
                (call $em_local_tee (local.get $cur))
                (call $em_i32_const (local.get $i))
                (call $out_u8 (i32.const 0x6a))
                (call $out_u8 (i32.const 0x23)) (call $out_u8 (i32.const 1)) ;; global.get 1 ($hp_limit)
                (call $out_u8 (i32.const 0x4b)) ;; gt_u
                (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40))
                  (call $em_i32_const (local.get $i))
                  (call $em_call (global.get $EM_FN_ALLOC))
                  (call $em_local_set (local.get $cur))
                (call $out_u8 (i32.const 0x05))
                  (call $em_local_get (local.get $cur))
                  (call $em_i32_const (local.get $i))
                  (call $out_u8 (i32.const 0x6a))
                  (call $out_u8 (i32.const 0x24)) (call $out_u8 (i32.const 0)) ;; global.set 0 ($hp)
                (call $out_u8 (i32.const 0x0b))))
            ;; Store tag and fields
            (call $em_local_get (local.get $cur))
            (call $em_i32_const (local.get $a))
            (call $em_store (i32.const 0))
            (local.set $i (i32.const 0))
            (block $fi_done
              (loop $fi_lp
                (br_if $fi_done (i32.ge_u (local.get $i) (local.get $c)))
                (call $em_local_get (local.get $cur))
                (call $em_local_get (i32.add (local.get $tmp) (local.get $i)))
                (call $em_store (i32.shl (i32.add (local.get $i) (i32.const 1)) (i32.const 2)))
                (local.set $i (i32.add (local.get $i) (i32.const 1)))
                (br $fi_lp)
              )
            )
            (call $em_local_get (local.get $cur))
            (return)))
        (if (i32.le_u (local.get $c) (i32.const 4))
          (then
            (call $em_i32_const (local.get $a))
            (local.set $cur (local.get $b))
            (block $f_done
              (loop $f_lp
                (br_if $f_done (i32.eqz (local.get $cur)))
                (call $em_expr (local.get $cur))
                (local.set $cur (i32.load offset=20 (call $ir_off (local.get $cur))))
                (br $f_lp)
              )
            )
            (call $em_call (i32.add (global.get $EM_FN_CTOR0) (local.get $c)))
            (return)))
        ;; General arity > 4 using scratch local
        (local.set $tmp (i32.add (global.get $em_tmp_base) (global.get $em_nest)))
        (call $em_i32_const (i32.shl (i32.add (local.get $c) (i32.const 1)) (i32.const 2)))
        (call $em_call (global.get $EM_FN_ALLOC))
        (call $em_local_tee (local.get $tmp))
        (call $em_i32_const (local.get $a))
        (call $em_store (i32.const 0))
        (global.set $em_nest (i32.add (global.get $em_nest) (i32.const 1)))
        (local.set $cur (local.get $b))
        (local.set $i (i32.const 1))
        (block $fg_done
          (loop $fg_lp
            (br_if $fg_done (i32.eqz (local.get $cur)))
            (call $em_local_get (local.get $tmp))
            (call $em_expr (local.get $cur))
            (call $em_store (i32.shl (local.get $i) (i32.const 2)))
            (local.set $i (i32.add (local.get $i) (i32.const 1)))
            (local.set $cur (i32.load offset=20 (call $ir_off (local.get $cur))))
            (br $fg_lp)
          )
        )
        (global.set $em_nest (i32.sub (global.get $em_nest) (i32.const 1)))
        (call $em_local_get (local.get $tmp))
        (return)))

    ;; 11: IR_FIELD (a=obj, b=field_idx)
    (if (i32.eq (local.get $op) (i32.const 11))
      (then
        (call $em_expr (local.get $a))
        (call $em_load (i32.shl (i32.add (local.get $b) (i32.const 1)) (i32.const 2)))
        (return)))

    ;; 12: IR_TAG (a=obj)
    (if (i32.eq (local.get $op) (i32.const 12))
      (then
        (call $em_expr (local.get $a))
        (call $em_load (i32.const 0))
        (return)))

    ;; 13: IR_STR (a=str_idx) -> i32.const static_node_addr
    (if (i32.eq (local.get $op) (i32.const 13))
      (then
        (call $em_i32_const
          (i32.load offset=4 (i32.add (global.get $IR_STRS_BASE) (i32.shl (local.get $a) (i32.const 4)))))
        (return)))

    ;; 15: IR_ARR_NEW (a=elems_head, b=count)
    (if (i32.eq (local.get $op) (i32.const 15))
      (then
        (local.set $tmp (i32.add (global.get $em_tmp_base) (global.get $em_nest)))
        (call $em_i32_const (local.get $b))
        (call $em_i32_const (i32.const 0))
        (call $em_call (global.get $EM_FN_ARR_ALLOC))
        (call $em_local_set (local.get $tmp))
        (global.set $em_nest (i32.add (global.get $em_nest) (i32.const 1)))
        (local.set $cur (local.get $a))
        (local.set $i (i32.const 0))
        (block $an_done
          (loop $an_lp
            (br_if $an_done (i32.eqz (local.get $cur)))
            (call $em_local_get (local.get $tmp))
            (call $em_load (i32.const 8)) ;; data_ptr
            (call $em_expr (local.get $cur))
            (call $em_store (i32.shl (local.get $i) (i32.const 2)))
            (local.set $i (i32.add (local.get $i) (i32.const 1)))
            (local.set $cur (i32.load offset=20 (call $ir_off (local.get $cur))))
            (br $an_lp)
          )
        )
        (global.set $em_nest (i32.sub (global.get $em_nest) (i32.const 1)))
        (call $em_local_get (local.get $tmp))
        (return)))

    ;; 16: IR_ARR_ALLOC (a=len, b=init)
    (if (i32.eq (local.get $op) (i32.const 16))
      (then
        (call $em_expr (local.get $a))
        (call $em_expr (local.get $b))
        (call $em_call (global.get $EM_FN_ARR_ALLOC))
        (return)))

    ;; 17: IR_ARR_GET (a=arr, b=idx)
    (if (i32.eq (local.get $op) (i32.const 17))
      (then
        (if (i32.ge_u (global.get $em_opt_lvl) (i32.const 2))
          (then
            ;; Inline unboxed array load: mem[mem[arr+8] + (idx << 2)]
            (call $em_expr (local.get $a))
            (call $em_load (i32.const 8))
            (call $em_expr (local.get $b))
            (call $em_i32_const (i32.const 2))
            (call $out_u8 (i32.const 0x74))
            (call $out_u8 (i32.const 0x6a))
            (call $em_load (i32.const 0))
            (return)))
        (call $em_expr (local.get $a))
        (call $em_expr (local.get $b))
        (call $em_call (global.get $EM_FN_ARR_GET))
        (return)))

    ;; 18: IR_ARR_SET (a=arr, b=idx, c=val)
    (if (i32.eq (local.get $op) (i32.const 18))
      (then
        (if (i32.and (i32.ge_u (global.get $em_opt_lvl) (i32.const 2)) (i32.lt_u (global.get $em_nest) (i32.const 10)))
          (then
            ;; Inline unboxed array store: mem[mem[arr+8] + (idx << 2)] = val; return arr
            (local.set $tmp (i32.add (global.get $em_tmp_base) (global.get $em_nest)))
            (call $em_expr (local.get $a))
            (call $em_local_tee (local.get $tmp))
            (call $em_load (i32.const 8))
            (global.set $em_nest (i32.add (global.get $em_nest) (i32.const 1)))
            (call $em_expr (local.get $b))
            (call $em_i32_const (i32.const 2))
            (call $out_u8 (i32.const 0x74))
            (call $out_u8 (i32.const 0x6a))
            (call $em_expr (local.get $c))
            (global.set $em_nest (i32.sub (global.get $em_nest) (i32.const 1)))
            (call $em_store (i32.const 0))
            (call $em_local_get (local.get $tmp))
            (return)))
        (call $em_expr (local.get $a))
        (call $em_expr (local.get $b))
        (call $em_expr (local.get $c))
        (call $em_call (global.get $EM_FN_ARR_SET))
        (return)))

    ;; 19: IR_ARR_SLICE (a=arr, b=start, c=end)
    (if (i32.eq (local.get $op) (i32.const 19))
      (then
        (call $em_expr (local.get $a))
        (call $em_expr (local.get $b))
        (call $em_expr (local.get $c))
        (call $em_call (global.get $EM_FN_ARR_SLICE))
        (return)))

    ;; 20: IR_ARR_PUSH (a=arr, b=val)
    (if (i32.eq (local.get $op) (i32.const 20))
      (then
        (call $em_expr (local.get $a))
        (call $em_expr (local.get $b))
        (call $em_call (global.get $EM_FN_ARR_PUSH))
        (return)))

    ;; 21: IR_STR_UNCONS (a=str)
    (if (i32.eq (local.get $op) (i32.const 21))
      (then
        (call $em_expr (local.get $a))
        (call $em_call (global.get $EM_FN_STR_UNCONS))
        (return)))

    ;; 22: IR_TRAP
    (if (i32.eq (local.get $op) (i32.const 22))
      (then (call $out_u8 (i32.const 0x00)) (return)))

    ;; 23: IR_FREE(ptr_ir, arity 1..4, body_ir) -> push ptr onto freelist global (1 + arity), eval body
    (if (i32.eq (local.get $op) (i32.const 23))
      (then
        (if (i32.and (i32.ge_u (local.get $b) (i32.const 1)) (i32.le_u (local.get $b) (i32.const 4)))
          (then
            (local.set $tmp (i32.add (global.get $em_tmp_base) (global.get $em_nest)))
            (call $em_expr (local.get $a))
            (call $em_local_tee (local.get $tmp))
            (call $em_i32_const (i32.const 0x10000))
            (call $out_u8 (i32.const 0x4f)) ;; ge_u (only free heap pointers >= 0x10000)
            (call $out_u8 (i32.const 0x04)) (call $out_u8 (i32.const 0x40)) ;; if void
              (call $em_local_get (local.get $tmp))
              (call $out_u8 (i32.const 0x23)) (call $out_u8 (i32.add (i32.const 1) (local.get $b))) ;; global.get fl_b
              (call $em_store (i32.const 0))
              (call $em_local_get (local.get $tmp))
              (call $out_u8 (i32.const 0x24)) (call $out_u8 (i32.add (i32.const 1) (local.get $b))) ;; global.set fl_b
            (call $out_u8 (i32.const 0x0b))))
        (call $em_expr (local.get $c))
        (return)))

    (call $em_i32_const (i32.const 0))
  )

  ;; ==========================================================================
  ;; Top-Level Wasm Module Emitter: $emit_wasm(opt_lvl) -> byte_len
  ;; ==========================================================================

  (func $emit_wasm (param $opt_lvl i32) (result i32)
    (local $sec_pos i32)
    (local $i i32)
    (local $j i32)
    (local $n_user i32)
    (local $need_dummy_main i32)
    (local $n_defined i32)
    (local $main_wasm_idx i32)
    (local $off i32)
    (local $arity i32)
    (local $nlocals i32)
    (local $body_ir i32)
    (local $bpos i32)
    (local $hp_init i32)
    (local $sid i32)
    (local $saddr i32)
    (local $slen i32)
    (local $data_end i32)
    (local $pad i32)

    ;; Reset output buffer & save opt level
    (global.set $out_len (i32.const 0))
    (global.set $em_opt_lvl (local.get $opt_lvl))

    (local.set $n_user (global.get $ir_fn_cnt))
    (local.set $need_dummy_main (i32.lt_s (global.get $ir_main_fn) (i32.const 0)))
    ;; 16 inline runtime funcs (indices 2..17) + n_user + optional dummy main
    (local.set $n_defined (i32.add (i32.const 16) (i32.add (local.get $n_user) (local.get $need_dummy_main))))
    (if (local.get $need_dummy_main)
      (then (local.set $main_wasm_idx (i32.add (global.get $EM_USER_FN_BASE) (local.get $n_user))))
      (else (local.set $main_wasm_idx (i32.add (global.get $EM_USER_FN_BASE) (global.get $ir_main_fn)))))

    ;; --- Header: Magic + Version ---
    (call $out_bytes (i32.const 0x0000F800) (i32.const 8))

    ;; --- Section 1: Type (35 types: 0=(i32,i32)->(), 1=(i32)->(), 2..34=(i32*k)->i32 for k=0..32) ---
    (call $out_u8 (i32.const 1))
    (local.set $sec_pos (call $out_reserve_len))
    (call $out_uleb (i32.const 35))
    ;; Type 0: (i32, i32) -> ()
    (call $out_u8 (i32.const 0x60)) (call $out_u8 (i32.const 2)) (call $out_u8 (i32.const 0x7f)) (call $out_u8 (i32.const 0x7f)) (call $out_u8 (i32.const 0))
    ;; Type 1: (i32) -> ()
    (call $out_u8 (i32.const 0x60)) (call $out_u8 (i32.const 1)) (call $out_u8 (i32.const 0x7f)) (call $out_u8 (i32.const 0))
    ;; Types 2..34: (i32 * k) -> (i32)
    (local.set $i (i32.const 0))
    (block $ty_done
      (loop $ty_lp
        (br_if $ty_done (i32.gt_u (local.get $i) (i32.const 32)))
        (call $out_u8 (i32.const 0x60))
        (call $out_uleb (local.get $i))
        (local.set $j (i32.const 0))
        (block $p_done
          (loop $p_lp
            (br_if $p_done (i32.ge_u (local.get $j) (local.get $i)))
            (call $out_u8 (i32.const 0x7f))
            (local.set $j (i32.add (local.get $j) (i32.const 1)))
            (br $p_lp)
          )
        )
        (call $out_u8 (i32.const 1)) (call $out_u8 (i32.const 0x7f))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $ty_lp)
      )
    )
    (call $out_patch_len (local.get $sec_pos) (i32.sub (global.get $out_len) (i32.add (local.get $sec_pos) (i32.const 5))))

    ;; --- Section 2: Import (env.io_write, env.io_write_u32) ---
    (call $out_u8 (i32.const 2))
    (local.set $sec_pos (call $out_reserve_len))
    (call $out_uleb (i32.const 2))
    (call $em_name (i32.const 0xF810) (i32.const 3))  ;; "env"
    (call $em_name (i32.const 0xF818) (i32.const 8))  ;; "io_write"
    (call $out_u8 (i32.const 0x00)) (call $out_uleb (i32.const 0)) ;; func type 0
    (call $em_name (i32.const 0xF810) (i32.const 3))  ;; "env"
    (call $em_name (i32.const 0xF828) (i32.const 12)) ;; "io_write_u32"
    (call $out_u8 (i32.const 0x00)) (call $out_uleb (i32.const 1)) ;; func type 1
    (call $out_patch_len (local.get $sec_pos) (i32.sub (global.get $out_len) (i32.add (local.get $sec_pos) (i32.const 5))))

    ;; --- Section 3: Function ---
    (call $out_u8 (i32.const 3))
    (local.set $sec_pos (call $out_reserve_len))
    (call $out_uleb (local.get $n_defined))
    ;; Runtime function type indices (2..17):
    (call $out_uleb (i32.const 3)) ;; 2: rt_alloc(1)
    (call $out_uleb (i32.const 3)) ;; 3: rt_ctor0(1)
    (call $out_uleb (i32.const 4)) ;; 4: rt_ctor1(2)
    (call $out_uleb (i32.const 5)) ;; 5: rt_ctor2(3)
    (call $out_uleb (i32.const 6)) ;; 6: rt_ctor3(4)
    (call $out_uleb (i32.const 7)) ;; 7: rt_ctor4(5)
    (call $out_uleb (i32.const 4)) ;; 8: rt_arr_alloc(2)
    (call $out_uleb (i32.const 4)) ;; 9: rt_arr_get(2)
    (call $out_uleb (i32.const 5)) ;; 10: rt_arr_set(3)
    (call $out_uleb (i32.const 5)) ;; 11: rt_arr_slice(3)
    (call $out_uleb (i32.const 4)) ;; 12: rt_arr_push(2)
    (call $out_uleb (i32.const 3)) ;; 13: rt_io_print(1)
    (call $out_uleb (i32.const 3)) ;; 14: rt_u32_show(1)
    (call $out_uleb (i32.const 4)) ;; 15: rt_str_concat(2)
    (call $out_uleb (i32.const 3)) ;; 16: rt_str_uncons(1)
    (call $out_uleb (i32.const 3)) ;; 17: rt_bool_show(1)
    ;; User function type indices (type = 2 + arity)
    (local.set $i (i32.const 0))
    (block $fn_done
      (loop $fn_lp
        (br_if $fn_done (i32.ge_u (local.get $i) (local.get $n_user)))
        (local.set $arity (i32.load offset=4 (call $ir_fn_off (local.get $i))))
        (call $out_uleb (i32.add (i32.const 2) (local.get $arity)))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $fn_lp)
      )
    )
    (if (local.get $need_dummy_main)
      (then (call $out_uleb (i32.const 2)))) ;; () -> i32
    (call $out_patch_len (local.get $sec_pos) (i32.sub (global.get $out_len) (i32.add (local.get $sec_pos) (i32.const 5))))

    ;; --- Section 4: Table (1 funcref table for closures) ---
    (call $out_u8 (i32.const 4))
    (local.set $sec_pos (call $out_reserve_len))
    (call $out_uleb (i32.const 1))
    (call $out_u8 (i32.const 0x70)) ;; funcref
    (call $out_u8 (i32.const 0x00)) ;; limits: min only
    (call $out_uleb (select (global.get $ir_table_cnt) (i32.const 1) (i32.gt_u (global.get $ir_table_cnt) (i32.const 0))))
    (call $out_patch_len (local.get $sec_pos) (i32.sub (global.get $out_len) (i32.add (local.get $sec_pos) (i32.const 5))))

    ;; --- Section 5: Memory (16 pages = 1 MiB initial, growable) ---
    (call $out_u8 (i32.const 5))
    (local.set $sec_pos (call $out_reserve_len))
    (call $out_uleb (i32.const 1))
    (call $out_u8 (i32.const 0x00))
    (call $out_uleb (i32.const 16))
    (call $out_patch_len (local.get $sec_pos) (i32.sub (global.get $out_len) (i32.add (local.get $sec_pos) (i32.const 5))))

    ;; --- Section 6: Global (0=$hp, 1=$hp_limit, 2..5=$fl1..$fl4 size-class freelists) ---
    (local.set $hp_init (i32.const 0x10000))
    (if (i32.gt_u (i32.add (global.get $ir_str_data_cur) (i32.const 256)) (local.get $hp_init))
      (then (local.set $hp_init (i32.and (i32.add (global.get $ir_str_data_cur) (i32.const 271)) (i32.const -16)))))
    (call $out_u8 (i32.const 6))
    (local.set $sec_pos (call $out_reserve_len))
    (call $out_uleb (i32.const 6))
    ;; global 0: $hp
    (call $out_u8 (i32.const 0x7f)) (call $out_u8 (i32.const 0x01))
    (call $em_i32_const (local.get $hp_init)) (call $out_u8 (i32.const 0x0b))
    ;; global 1: $hp_limit = 16 pages (0x100000)
    (call $out_u8 (i32.const 0x7f)) (call $out_u8 (i32.const 0x01))
    (call $em_i32_const (i32.const 0x100000)) (call $out_u8 (i32.const 0x0b))
    ;; globals 2..5: $fl1..$fl4 = 0
    (call $out_u8 (i32.const 0x7f)) (call $out_u8 (i32.const 0x01)) (call $em_i32_const (i32.const 0)) (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x7f)) (call $out_u8 (i32.const 0x01)) (call $em_i32_const (i32.const 0)) (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x7f)) (call $out_u8 (i32.const 0x01)) (call $em_i32_const (i32.const 0)) (call $out_u8 (i32.const 0x0b))
    (call $out_u8 (i32.const 0x7f)) (call $out_u8 (i32.const 0x01)) (call $em_i32_const (i32.const 0)) (call $out_u8 (i32.const 0x0b))
    (call $out_patch_len (local.get $sec_pos) (i32.sub (global.get $out_len) (i32.add (local.get $sec_pos) (i32.const 5))))

    ;; --- Section 7: Export ("memory", "main") ---
    (call $out_u8 (i32.const 7))
    (local.set $sec_pos (call $out_reserve_len))
    (call $out_uleb (i32.const 2))
    (call $em_name (i32.const 0xF840) (i32.const 6)) ;; "memory"
    (call $out_u8 (i32.const 0x02)) (call $out_uleb (i32.const 0))
    (call $em_name (i32.const 0xF848) (i32.const 4)) ;; "main"
    (call $out_u8 (i32.const 0x00)) (call $out_uleb (local.get $main_wasm_idx))
    (call $out_patch_len (local.get $sec_pos) (i32.sub (global.get $out_len) (i32.add (local.get $sec_pos) (i32.const 5))))

    ;; --- Section 9: Element (closure table entries, if ir_table_cnt > 0) ---
    (if (i32.gt_u (global.get $ir_table_cnt) (i32.const 0))
      (then
        (call $out_u8 (i32.const 9))
        (local.set $sec_pos (call $out_reserve_len))
        (call $out_uleb (i32.const 1)) ;; 1 active segment
        (call $out_u8 (i32.const 0x00)) ;; table 0
        (call $em_i32_const (i32.const 0)) (call $out_u8 (i32.const 0x0b))
        (call $out_uleb (global.get $ir_table_cnt))
        ;; Emit function indices in table_idx order 0..ir_table_cnt-1
        (local.set $i (i32.const 0))
        (block $el_done
          (loop $el_lp
            (br_if $el_done (i32.ge_u (local.get $i) (global.get $ir_table_cnt)))
            (local.set $j (i32.const 0))
            (block $find_done
              (loop $find_lp
                (br_if $find_done (i32.ge_u (local.get $j) (local.get $n_user)))
                (if (i32.eq (i32.load offset=20 (call $ir_fn_off (local.get $j))) (local.get $i))
                  (then
                    (call $out_uleb (i32.add (global.get $EM_USER_FN_BASE) (local.get $j)))
                    (br $find_done)))
                (local.set $j (i32.add (local.get $j) (i32.const 1)))
                (br $find_lp)
              )
            )
            (local.set $i (i32.add (local.get $i) (i32.const 1)))
            (br $el_lp)
          )
        )
        (call $out_patch_len (local.get $sec_pos) (i32.sub (global.get $out_len) (i32.add (local.get $sec_pos) (i32.const 5))))
      )
    )

    ;; --- Section 10: Code ---
    (call $out_u8 (i32.const 10))
    (local.set $sec_pos (call $out_reserve_len))
    (call $out_uleb (local.get $n_defined))
    ;; Emit 16 inline runtime helpers
    (call $em_rt_alloc)
    (call $em_rt_ctorN (i32.const 0))
    (call $em_rt_ctorN (i32.const 1))
    (call $em_rt_ctorN (i32.const 2))
    (call $em_rt_ctorN (i32.const 3))
    (call $em_rt_ctorN (i32.const 4))
    (call $em_rt_arr_alloc)
    (call $em_rt_arr_get)
    (call $em_rt_arr_set)
    (call $em_rt_arr_slice)
    (call $em_rt_arr_push)
    (call $em_rt_io_print)
    (call $em_rt_u32_show)
    (call $em_rt_str_concat)
    (call $em_rt_str_uncons)
    (call $em_rt_bool_show)
    ;; Emit user functions + lifted closures
    (local.set $i (i32.const 0))
    (block $code_done
      (loop $code_lp
        (br_if $code_done (i32.ge_u (local.get $i) (local.get $n_user)))
        (local.set $off (call $ir_fn_off (local.get $i)))
        (local.set $arity   (i32.load offset=4 (local.get $off)))
        (local.set $nlocals (i32.load offset=8 (local.get $off)))
        (local.set $body_ir (i32.load offset=12 (local.get $off)))
        (local.set $j       (i32.load offset=16 (local.get $off))) ;; flags
        ;; Reserve 12 scratch i32 locals at $nlocals..$nlocals+11 (+ 1 v128 local if SIMD loop)
        (global.set $em_tmp_base (local.get $nlocals))
        (global.set $em_nest (i32.const 0))
        (global.set $em_cur_fid (local.get $i))
        (global.set $em_cur_arity (local.get $arity))
        (global.set $em_loop_depth (i32.const 0))
        (global.set $em_is_self_tco
          (i32.and (i32.ge_u (local.get $opt_lvl) (i32.const 2))
                   (i32.ne (i32.and (local.get $j) (global.get $FN_FLAG_SELF_TCO)) (i32.const 0))))
        (global.set $em_is_arena_rst
          (i32.and (i32.ge_u (local.get $opt_lvl) (i32.const 2))
                   (i32.ne (i32.and (local.get $j) (i32.const 16)) (i32.const 0))))
        (global.set $em_tco_ub_p (i32.const -1))
        (local.set $bpos
          (call $em_body_begin_ex
            (i32.add (i32.sub (local.get $nlocals) (local.get $arity)) (i32.const 12))
            (i32.and (i32.ge_u (local.get $opt_lvl) (i32.const 2))
                     (i32.ne (i32.and (local.get $j) (global.get $FN_FLAG_SIMD_LOOP)) (i32.const 0)))))
        ;; If SIMD128 loop recognized, emit 4-wide vector prologue before scalar tail loop!
        (if (i32.and (i32.ge_u (local.get $opt_lvl) (i32.const 2))
                     (i32.ne (i32.and (local.get $j) (global.get $FN_FLAG_SIMD_LOOP)) (i32.const 0)))
          (then
            (call $em_simd_prologue
              (i32.load offset=24 (local.get $off))
              (i32.add (local.get $nlocals) (i32.const 12)))))
        ;; If TCO ctor-param unbox (bit 5 = 32): unpack param p into ubase..ubase+k-1 before loop!
        (if (i32.and (i32.ge_u (local.get $opt_lvl) (i32.const 2))
                     (i32.ne (i32.and (local.get $j) (i32.const 32)) (i32.const 0)))
          (then
            (local.set $sid (i32.load offset=24 (local.get $off))) ;; doff
            (global.set $em_tco_ub_p    (i32.load          (local.get $sid)))
            (global.set $em_tco_ub_k    (i32.load offset=4 (local.get $sid)))
            (global.set $em_tco_ub_base (i32.load offset=8 (local.get $sid)))
            (local.set $slen (i32.const 0))
            (block $ub_done
              (loop $ub_lp
                (br_if $ub_done (i32.ge_u (local.get $slen) (global.get $em_tco_ub_k)))
                (call $em_local_get (global.get $em_tco_ub_p))
                (call $em_load (i32.shl (i32.add (local.get $slen) (i32.const 1)) (i32.const 2)))
                (call $em_local_set (i32.add (global.get $em_tco_ub_base) (local.get $slen)))
                (local.set $slen (i32.add (local.get $slen) (i32.const 1)))
                (br $ub_lp)
              )
            )))
        ;; If arena-reset flag (bit 4 = 16) at -O2: save $hp into scratch local $nlocals+11
        (if (global.get $em_is_arena_rst)
          (then
            (call $out_u8 (i32.const 0x23)) (call $out_u8 (i32.const 0)) ;; global.get 0 ($hp)
            (call $em_local_set (i32.add (local.get $nlocals) (i32.const 11)))))
        ;; If self-TCO, wrap body in (loop (result i32) ... )
        (if (global.get $em_is_self_tco)
          (then
            (call $out_u8 (i32.const 0x03)) (call $out_u8 (i32.const 0x7f))
            (call $em_expr (local.get $body_ir))
            (call $out_u8 (i32.const 0x0b)))
          (else
            (call $em_expr (local.get $body_ir))))
        ;; If arena-reset flag (bit 4 = 16) at -O2: restore $hp before returning
        (if (global.get $em_is_arena_rst)
          (then
            (call $em_local_get (i32.add (local.get $nlocals) (i32.const 11)))
            (call $out_u8 (i32.const 0x24)) (call $out_u8 (i32.const 0)))) ;; global.set 0 ($hp)
        (call $em_body_end (local.get $bpos))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $code_lp)
      )
    )
    (if (local.get $need_dummy_main)
      (then
        (local.set $bpos (call $em_body_begin (i32.const 0)))
        (call $em_i32_const (i32.const 0))
        (call $em_body_end (local.get $bpos))))
    (call $out_patch_len (local.get $sec_pos) (i32.sub (global.get $out_len) (i32.add (local.get $sec_pos) (i32.const 5))))

    ;; --- Section 11: Data (runtime constants at 0x0010 + static 0-arity ctors at 0x0040 + static strings at 0x0100) ---
    (call $out_u8 (i32.const 11))
    (local.set $sec_pos (call $out_reserve_len))
    (call $out_uleb (i32.add (i32.const 2) (i32.gt_u (global.get $ir_str_cnt) (i32.const 0))))
    ;; Segment 0: runtime constants at 0x0010 (37 bytes: '\n', "True" slice, "False" slice)
    (call $out_u8 (i32.const 0x00))
    (call $em_i32_const (i32.const 0x0010)) (call $out_u8 (i32.const 0x0b))
    (call $out_uleb (i32.const 37))
    (call $out_bytes (i32.const 0x0000F860) (i32.const 37))
    ;; Segment 1: static 0-arity ctor table at 0x0040 (48 tags * 4B = 192 bytes)
    (call $out_u8 (i32.const 0x00))
    (call $em_i32_const (i32.const 0x0040)) (call $out_u8 (i32.const 0x0b))
    (call $out_uleb (i32.const 192))
    (local.set $i (i32.const 0))
    (block $z_done
      (loop $z_lp
        (br_if $z_done (i32.ge_u (local.get $i) (i32.const 48)))
        (call $em_u32_le (local.get $i))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $z_lp)
      )
    )
    ;; Segment 1: static strings at 0x0100..$ir_str_data_cur
    (if (i32.gt_u (global.get $ir_str_cnt) (i32.const 0))
      (then
        (call $out_u8 (i32.const 0x00))
        (call $em_i32_const (i32.const 0x0100)) (call $out_u8 (i32.const 0x0b))
        (local.set $data_end (i32.sub (global.get $ir_str_data_cur) (i32.const 0x0100)))
        (call $out_uleb (local.get $data_end))
        (local.set $i (i32.const 0))
        (block $str_done
          (loop $str_lp
            (br_if $str_done (i32.ge_u (local.get $i) (global.get $ir_str_cnt)))
            (local.set $off (i32.add (global.get $IR_STRS_BASE) (i32.shl (local.get $i) (i32.const 4))))
            (local.set $sid   (i32.load          (local.get $off)))
            (local.set $saddr (i32.load offset=4 (local.get $off)))
            (local.set $slen  (i32.load offset=8 (local.get $off)))
            ;; Emit 12-byte TAG_STR_SLICE header [12, saddr+12, slen] + UTF-8 bytes + 4-byte align padding
            (call $em_u32_le (i32.const 12))
            (call $em_u32_le (i32.add (local.get $saddr) (i32.const 12)))
            (call $em_u32_le (local.get $slen))
            (call $out_bytes (call $sym_ptr (local.get $sid)) (local.get $slen))
            (local.set $pad (i32.and (i32.sub (i32.const 4) (i32.and (local.get $slen) (i32.const 3))) (i32.const 3)))
            (block $pad_done
              (loop $pad_lp
                (br_if $pad_done (i32.eqz (local.get $pad)))
                (call $out_u8 (i32.const 0))
                (local.set $pad (i32.sub (local.get $pad) (i32.const 1)))
                (br $pad_lp)
              )
            )
            (local.set $i (i32.add (local.get $i) (i32.const 1)))
            (br $str_lp)
          )
        )
      )
    )
    (call $out_patch_len (local.get $sec_pos) (i32.sub (global.get $out_len) (i32.add (local.get $sec_pos) (i32.const 5))))

    (global.get $out_len)
  )
