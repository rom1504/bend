# bend5_wasm/wasm.bend — Pure-Bend WebAssembly MVP Binary Backend (IrProg -> .wasm)
# =================================================================================
# Linear memory layout:
#   0..4095       : reserved guard
#   4096..        : static string image (word 512..), show_desc (u32[]), show_names (cstr[])
#   sink_stack    : 128 KiB iterative RC sink stack (16384 x i64)
#   heap_start    : RC + size-class free-list 64-bit word heap (global 0 = $heap_ptr, 1..5 = $fl0..$fl4)
#
# Function index table:
#   0..15         : env imports (print_str, print_err, print_result, fail, exit,
#                                f32_op, f32_show, io_now, f32_read, io_args,
#                                file_open, file_read, file_size, file_write, file_write_bytes, file_close)
#   16            : $rt_alloc(words: i32) -> i32
#   17            : $rt_free(ptr: i32, nf: i32) -> ()
#   18            : $rt_keep(val: i64) -> ()
#   19            : $rt_sink(val: i64) -> ()
#   20            : $rt_take_post(baddr: i32) -> ()
#   21            : $rt_arr_new(depth: i64, init: i64) -> i64
#   22            : $rt_arr_clone(arr: i64) -> i64
#   23            : $rt_nat_divmod(a: i64, b: i64) -> i64
#   24            : $rt_nat_cmp(a: i64, b: i64) -> i64
#   25            : $wasm_main() -> ()  [exported as "main"]
#   26 + idx      : compiled IrFn #idx

# --- LEB128 & Section Encoding Helpers ---

def wasm_append_rev(rev_src: List<&2, U32>, dst: ByteBuf) -> ByteBuf:
  match rev_src:
    case Nil{}: dst
    case Con{b, t}: wasm_append_rev(t, bb_emit_u8(dst, b))

def wasm_append_bb(dst: ByteBuf, src: ByteBuf) -> ByteBuf:
  wasm_append_rev(bb_to_bytes(src), dst)

def w_if(c: Bool, b: ByteBuf, t: ByteBuf -> ByteBuf, f: ByteBuf -> ByteBuf) -> ByteBuf:
  match c:
    case True{}: t(b)
    case False{}: f(b)

def wasm_uleb_go(fuel: Nat, +v: U32, b: ByteBuf) -> ByteBuf:
  match fuel:
    case 0n: b
    case 1n+p:
      +lo = U32.and(v, 127)
      +rest = U32.shrn(v, 7n)
      w_if(U32.is_zero(rest), b, x => bb_emit_u8(x, lo),
        x => wasm_uleb_go(p, rest, bb_emit_u8(x, U32.or(lo, 128))))

def wasm_uleb(b: ByteBuf, v: U32) -> ByteBuf: wasm_uleb_go(6n, v, b)

def wasm_sleb_u32_go(fuel: Nat, +v: U32, b: ByteBuf) -> ByteBuf:
  match fuel:
    case 0n: b
    case 1n+p:
      +lo = U32.and(v, 127)
      +rest = U32.shrn(v, 7n)
      +done = Bool.and(U32.is_zero(rest), U32.is_zero(U32.and(lo, 64)))
      w_if(done, b, x => bb_emit_u8(x, lo),
        x => wasm_sleb_u32_go(p, rest, bb_emit_u8(x, U32.or(lo, 128))))

def wasm_sleb_i32_5(+v: U32, b: ByteBuf) -> ByteBuf:
  b0 = bb_emit_u8(b, U32.or(U32.and(v, 127), 128))
  b1 = bb_emit_u8(b0, U32.or(U32.and(U32.shrn(v, 7n), 127), 128))
  b2 = bb_emit_u8(b1, U32.or(U32.and(U32.shrn(v, 14n), 127), 128))
  b3 = bb_emit_u8(b2, U32.or(U32.and(U32.shrn(v, 21n), 127), 128))
  +top = U32.and(U32.shrn(v, 28n), 15)
  bb_emit_u8(b3, Bool.pick(U32, U32.is_ge(top, 8), U32.or(top, 112), top))

def wasm_sleb_u32(b: ByteBuf, +v: U32) -> ByteBuf:
  w_if(U32.is_ge(v, 2147483648), b, x => wasm_sleb_i32_5(v, x), x => wasm_sleb_u32_go(6n, v, x))

def wasm_sleb_i32_neg1(b: ByteBuf) -> ByteBuf: bb_emit_u8(b, 127)

def wasm_sleb_u64_go(fuel: Nat, +lo: U32, +hi: U32, b: ByteBuf) -> ByteBuf:
  match fuel:
    case 0n: b
    case 1n+p:
      +byte = U32.and(lo, 127)
      +nlo = U32.or(U32.shrn(lo, 7n), U32.shln(U32.and(hi, 127), 25n))
      +nhi = U32.shrn(hi, 7n)
      +done = Bool.and(Bool.and(U32.is_zero(nlo), U32.is_zero(nhi)), U32.is_zero(U32.and(byte, 64)))
      w_if(done, b, x => bb_emit_u8(x, byte),
        x => wasm_sleb_u64_go(p, nlo, nhi, bb_emit_u8(x, U32.or(byte, 128))))

def wasm_sleb_u64(b: ByteBuf, lo: U32, hi: U32) -> ByteBuf: wasm_sleb_u64_go(11n, lo, hi, b)

def wasm_str_len_go(s: String, acc: U32) -> U32:
  match s:
    case SNil{}: acc
    case SCon{_, t}: wasm_str_len_go(t, U32.add(acc, 1))

def wasm_emit_name(b: ByteBuf, +s: String) -> ByteBuf:
  bb_emit_str_go(s, wasm_uleb(b, wasm_str_len_go(s, 0)))

def wasm_emit_sec(b: ByteBuf, sec_id: U32, +payload: ByteBuf) -> ByteBuf:
  wasm_append_bb(wasm_uleb(bb_emit_u8(b, sec_id), bb_len(payload)), payload)

def wasm_emit_body(b: ByteBuf, +body: ByteBuf) -> ByteBuf:
  wasm_append_bb(wasm_uleb(b, bb_len(body)), body)

def wasm_emit_rep(n: Nat, +byte: U32, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+p: wasm_emit_rep(p, byte, bb_emit_u8(b, byte))

# --- Instruction Shorthands ---

def wi_u8(b: ByteBuf, op: U32) -> ByteBuf: bb_emit_u8(b, op)
def wi_op1(b: ByteBuf, op: U32, a: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(b, op), a)
def wi_lget(b: ByteBuf, idx: U32) -> ByteBuf: wi_op1(b, 32, idx)
def wi_lset(b: ByteBuf, idx: U32) -> ByteBuf: wi_op1(b, 33, idx)
def wi_ltee(b: ByteBuf, idx: U32) -> ByteBuf: wi_op1(b, 34, idx)
def wi_gget(b: ByteBuf, idx: U32) -> ByteBuf: wi_op1(b, 35, idx)
def wi_gset(b: ByteBuf, idx: U32) -> ByteBuf: wi_op1(b, 36, idx)
def wi_call(b: ByteBuf, idx: U32) -> ByteBuf: wi_op1(b, 16, idx)
def wi_br(b: ByteBuf, depth: U32) -> ByteBuf: wi_op1(b, 12, depth)
def wi_br_if(b: ByteBuf, depth: U32) -> ByteBuf: wi_op1(b, 13, depth)
def wi_i32c(b: ByteBuf, v: U32) -> ByteBuf: wasm_sleb_u32(bb_emit_u8(b, 65), v)
def wi_i64c(b: ByteBuf, v: U32) -> ByteBuf: wasm_sleb_u64(bb_emit_u8(b, 66), v, 0)
def wi_i64c2(b: ByteBuf, lo: U32, hi: U32) -> ByteBuf: wasm_sleb_u64(bb_emit_u8(b, 66), lo, hi)
def wi_i32_load(b: ByteBuf, off: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(bb_emit_u8(b, 40), 2), off)
def wi_i64_load(b: ByteBuf, off: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(bb_emit_u8(b, 41), 3), off)
def wi_f32_load(b: ByteBuf, off: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(bb_emit_u8(b, 42), 2), off)
def wi_f32c(b: ByteBuf, bits: U32) -> ByteBuf: bb_emit_u32(bb_emit_u8(b, 67), bits)
def wi_i32_store(b: ByteBuf, off: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(bb_emit_u8(b, 54), 2), off)
def wi_i64_store(b: ByteBuf, off: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(bb_emit_u8(b, 55), 3), off)
def wi_f32_store(b: ByteBuf, off: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(bb_emit_u8(b, 56), 2), off)
def wi_vop(b: ByteBuf, op: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(b, 253), op)
def wi_v128_load(b: ByteBuf, off: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(wi_vop(b, 0), 2), off)
def wi_v128_store(b: ByteBuf, off: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(wi_vop(b, 11), 2), off)
def wi_v128_shuf4(b: ByteBuf, +a: U32, +c: U32, +d: U32, +e: U32) -> ByteBuf:
  bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(b, a), c), d), e)
def wi_v128_shuf_pack(b: ByteBuf) -> ByteBuf:
  b1 = wi_v128_shuf4(wi_v128_shuf4(wi_vop(b, 13), 0, 1, 2, 3), 8, 9, 10, 11)
  wi_v128_shuf4(wi_v128_shuf4(b1, 16, 17, 18, 19), 24, 25, 26, 27)
def wi_v128_shuf_unp_lo(b: ByteBuf) -> ByteBuf:
  b1 = wi_v128_shuf4(wi_v128_shuf4(wi_vop(b, 13), 0, 1, 2, 3), 16, 17, 18, 19)
  wi_v128_shuf4(wi_v128_shuf4(b1, 4, 5, 6, 7), 16, 17, 18, 19)
def wi_v128_shuf_unp_hi(b: ByteBuf) -> ByteBuf:
  b1 = wi_v128_shuf4(wi_v128_shuf4(wi_vop(b, 13), 8, 9, 10, 11), 16, 17, 18, 19)
  wi_v128_shuf4(wi_v128_shuf4(b1, 12, 13, 14, 15), 16, 17, 18, 19)
def wi_v128_shuf_swap64(b: ByteBuf) -> ByteBuf:
  b1 = wi_v128_shuf4(wi_v128_shuf4(wi_vop(b, 13), 8, 9, 10, 11), 12, 13, 14, 15)
  wi_v128_shuf4(wi_v128_shuf4(b1, 0, 1, 2, 3), 4, 5, 6, 7)
def wi_i32x4_extract(b: ByteBuf, lane: U32) -> ByteBuf: bb_emit_u8(wi_vop(b, 27), lane)
def wi_block(b: ByteBuf) -> ByteBuf: bb_emit_u8(bb_emit_u8(b, 2), 64)
def wi_loop(b: ByteBuf) -> ByteBuf: bb_emit_u8(bb_emit_u8(b, 3), 64)
def wi_if(b: ByteBuf) -> ByteBuf: bb_emit_u8(bb_emit_u8(b, 4), 64)
def wi_if_i32(b: ByteBuf) -> ByteBuf: bb_emit_u8(bb_emit_u8(b, 4), 127)
def wi_if_i64(b: ByteBuf) -> ByteBuf: bb_emit_u8(bb_emit_u8(b, 4), 126)
def wi_else(b: ByteBuf) -> ByteBuf: bb_emit_u8(b, 5)
def wi_end(b: ByteBuf) -> ByteBuf: bb_emit_u8(b, 11)

# --- Runtime Function Bodies (16..25) ---

def wasm_emit_rc_call(b: ByteBuf, +v: U32, fn_idx: U32) -> ByteBuf:
  b1 = wi_if(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(b, v), 56), 136), 167), 2), 79))
  wi_end(wi_call(wi_lget(b1, v), fn_idx))

def wasm_fl_pop(b: ByteBuf, +max_w: U32, +gidx: U32, br_d: U32) -> ByteBuf:
  b1 = wi_lset(wi_i32c(wi_if(wi_u8(wi_i32c(wi_lget(b, 0), max_w), 77)), max_w), 2)
  b2 = wi_lset(wi_gget(wi_if(wi_gget(b1, gidx)), gidx), 1)
  b3 = wi_gset(wi_i32_load(wi_u8(wi_i32c(wi_lget(b2, 1), 3), 116), 0), gidx)
  wi_else(wi_end(wi_br(b3, br_d)))

# Func 16: $rt_alloc(words: i32) -> i32
# Locals: 0=words(i32), 1=ptr(i32), 2=bwords(i32), 3=next/hdr(i32), 4=need_p(i32), 5=cur_p(i32)
def wasm_body_rt_alloc() -> ByteBuf:
  b0 = wi_block(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 5), 127))
  b1 = wasm_fl_pop(wasm_fl_pop(wasm_fl_pop(wasm_fl_pop(wasm_fl_pop(
    wasm_fl_pop(wasm_fl_pop(wasm_fl_pop(b0, 1, 1, 2), 2, 2, 3), 4, 3, 4), 8, 4, 5), 16, 5, 6),
    64, 6, 7), 256, 7, 8), 512, 8, 9)
  b2 = wi_end(wi_end(wi_end(wi_end(wi_end(wi_end(wi_end(wi_end(wi_lset(wi_lget(b1, 0), 2)))))))))
  b3 = wi_lset(wi_u8(wi_i32c(wi_gget(b2, 0), 1), 106), 1)
  b4 = wi_lset(wi_u8(wi_lget(wi_lget(b3, 1), 2), 106), 3)
  b5 = wi_if(wi_u8(wi_gget(wi_lget(b4, 3), 9), 75))
  b6 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_i32c(wi_lget(b5, 3), 8191), 106), 13), 118), 4)
  b7 = wi_lset(bb_emit_u8(wi_u8(b6, 63), 0), 5)
  b8 = wi_if(wi_u8(wi_lget(wi_lget(b7, 4), 5), 75))
  b9 = wi_lset(wi_u8(wi_lget(wi_lget(b8, 4), 5), 107), 4)
  b10 = wi_end(wi_lset(wi_i32c(wi_if(wi_u8(wi_i32c(wi_lget(b9, 4), 64), 73)), 64), 4))
  b11 = wi_end(wi_u8(bb_emit_u8(wi_u8(wi_lget(b10, 4), 64), 0), 26))
  b12 = wi_end(wi_gset(wi_u8(wi_i32c(bb_emit_u8(wi_u8(b11, 63), 0), 13), 116), 9))
  b13 = wi_end(wi_gset(wi_lget(b12, 3), 0))
  b14 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_i32c(wi_lget(b13, 1), 3), 116), 8), 107), 3)
  b15 = wi_i32_store(wi_i32c(wi_lget(b14, 3), 1), 0)
  wi_end(wi_lget(wi_i32_store(wi_lget(wi_lget(b15, 3), 0), 4), 1))

def wasm_fl_push(b: ByteBuf, max_w: U32, +gidx: U32) -> ByteBuf:
  b1 = wi_if(wi_u8(wi_i32c(wi_lget(b, 1), max_w), 77))
  b2 = wi_i32_store(wi_gget(wi_u8(wi_i32c(wi_lget(b1, 0), 3), 116), gidx), 0)
  wi_end(wi_u8(wi_gset(wi_lget(b2, 0), gidx), 15))

# Func 17: $rt_free(ptr: i32, nf: i32) -> ()
def wasm_body_rt_free() -> ByteBuf:
  b0 = bb_emit_u8(bb_new(), 0)
  wi_end(wasm_fl_push(wasm_fl_push(wasm_fl_push(wasm_fl_push(wasm_fl_push(
    wasm_fl_push(wasm_fl_push(wasm_fl_push(b0, 1, 1), 2, 2), 4, 3), 8, 4), 16, 5),
    64, 6), 256, 7), 512, 8))

# Func 18: $rt_keep(val: i64) -> ()
# Locals: 0=val(i64), 1=ptr(i32), 2=hdr(i32)
def wasm_body_rt_keep(heap_word: U32) -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 2), 127)
  b1 = wi_if(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(b0, 0), 56), 136), 167), 2), 79))
  b2 = wi_lset(wi_u8(wi_lget(b1, 0), 167), 1)
  b3 = wi_if(wi_u8(wi_i32c(wi_lget(b2, 1), heap_word), 79))
  b4 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_i32c(wi_lget(b3, 1), 3), 116), 8), 107), 2)
  b5 = wi_i32_store(wi_u8(wi_i32c(wi_i32_load(wi_lget(wi_lget(b4, 2), 2), 0), 1), 106), 0)
  wi_end(wi_end(wi_end(b5)))

# Func 19: $rt_sink(val: i64) -> ()
# Locals: 0=val(i64), 1=child(i64), 2=sp(i32), 3=ptr(i32), 4=hdr(i32), 5=rc(i32), 6=nf(i32), 7=i(i32)
def wasm_body_rt_sink(+heap_word: U32, +sink_base: U32) -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 2), 1), 126), 6), 127)
  b1 = wi_loop(wi_lset(wi_i32c(b0, 0), 2))
  b2 = wi_if(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(b1, 0), 56), 136), 167), 2), 79))
  b3 = wi_lset(wi_u8(wi_lget(b2, 0), 167), 3)
  b4 = wi_if(wi_u8(wi_i32c(wi_lget(b3, 3), heap_word), 79))
  b5 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_i32c(wi_lget(b4, 3), 3), 116), 8), 107), 4)
  b6 = wi_lset(wi_i32_load(wi_lget(b5, 4), 0), 5)
  b7 = wi_if(wi_u8(wi_i32c(wi_lget(b6, 5), 1), 75))
  b8 = wi_else(wi_i32_store(wi_u8(wi_i32c(wi_lget(wi_lget(b7, 4), 5), 1), 107), 0))
  b9 = wi_if(wi_u8(wi_i32c(wi_lget(b8, 5), 1), 70))
  b10 = wi_lset(wi_i32_load(wi_lget(wi_i32_store(wi_i32c(wi_lget(b9, 4), 0), 0), 4), 4), 6)
  b11 = wi_loop(wi_block(wi_lset(wi_i32c(b10, 0), 7)))
  b12 = wi_br_if(wi_u8(wi_lget(wi_lget(b11, 7), 6), 79), 1)
  b13 = wi_lset(wi_i64_load(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b12, 3), 7), 106), 3), 116), 0), 1)
  b14 = wi_if(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(b13, 1), 56), 136), 167), 2), 79))
  b15 = wi_if(wi_u8(wi_i32c(wi_u8(wi_lget(b14, 1), 167), heap_word), 79))
  b16 = wi_if(wi_u8(wi_i32c(wi_lget(b15, 2), 131072), 73))
  b17 = wi_lset(wi_u8(wi_i32c(wi_lget(wi_i64_store(wi_lget(wi_lget(b16, 2), 1), sink_base), 2), 8), 106), 2)
  b18 = wi_end(wi_end(wi_end(b17)))
  b19 = wi_end(wi_end(wi_br(wi_lset(wi_u8(wi_i32c(wi_lget(b18, 7), 1), 106), 7), 0)))
  b20 = wi_end(wi_end(wi_end(wi_end(wi_call(wi_lget(wi_lget(b19, 3), 6), 17)))))
  b21 = wi_if(wi_lget(b20, 2))
  b22 = wi_lset(wi_u8(wi_i32c(wi_lget(b21, 2), 8), 107), 2)
  b23 = wi_end(wi_br(wi_lset(wi_i64_load(wi_lget(b22, 2), sink_base), 0), 1))
  wi_end(wi_end(b23))

# Func 20: $rt_take_post(baddr: i32) -> ()
# Locals: 0=baddr(i32), 1=rc(i32), 2=nf(i32), 3=i(i32)
def wasm_body_rt_take_post(heap_byte: U32) -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 3), 127)
  b1 = wi_if(wi_u8(wi_i32c(wi_lget(b0, 0), heap_byte), 79))
  b2 = wi_lset(wi_i32_load(wi_u8(wi_i32c(wi_lget(b1, 0), 8), 107), 0), 1)
  b3 = wi_lset(wi_i32_load(wi_u8(wi_i32c(wi_lget(b2, 0), 4), 107), 0), 2)
  b4 = wi_if(wi_u8(wi_i32c(wi_lget(b3, 1), 1), 70))
  b5 = wi_i32_store(wi_i32c(wi_u8(wi_i32c(wi_lget(b4, 0), 8), 107), 0), 0)
  b6 = wi_else(wi_call(wi_lget(wi_u8(wi_i32c(wi_lget(b5, 0), 3), 118), 2), 17))
  b7 = wi_if(wi_u8(wi_i32c(wi_lget(b6, 1), 1), 75))
  b8 = wi_i32_store(wi_u8(wi_i32c(wi_lget(wi_u8(wi_i32c(wi_lget(b7, 0), 8), 107), 1), 1), 107), 0)
  b9 = wi_loop(wi_block(wi_lset(wi_i32c(b8, 0), 3)))
  b10 = wi_br_if(wi_u8(wi_lget(wi_lget(b9, 3), 2), 79), 1)
  b11 = wi_call(wi_i64_load(wi_u8(wi_u8(wi_i32c(wi_lget(wi_lget(b10, 0), 3), 3), 116), 106), 0), 18)
  b12 = wi_end(wi_end(wi_br(wi_lset(wi_u8(wi_i32c(wi_lget(b11, 3), 1), 106), 3), 0)))
  wi_end(wi_end(wi_end(wi_end(b12))))

# Func 21: $rt_arr_new(depth: i64, init: i64) -> i64
# Locals: 0=depth(i64), 1=init(i64), 2=d(i32), 3=len(i32), 4=ptr(i32), 5=i(i32)
def wasm_body_rt_arr_new(heap_word: U32) -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 4), 127)
  b1 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_lget(b0, 0), 167), 31), 113), 2)
  b2 = wi_lset(wi_u8(wi_lget(wi_i32c(b1, 1), 2), 116), 3)
  b3 = wi_lset(wi_call(wi_lget(b2, 3), 16), 4)
  b4 = wi_if(wi_u8(wi_i32c(wi_lget(b3, 3), 1), 75))
  b5 = wi_if(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(b4, 1), 56), 136), 167), 2), 79))
  b6 = wi_lset(wi_u8(wi_lget(b5, 1), 167), 5)
  b7 = wi_if(wi_u8(wi_i32c(wi_lget(b6, 5), heap_word), 79))
  b8 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_i32c(wi_lget(b7, 5), 3), 116), 8), 107), 5)
  b9 = wi_i32_store(wi_u8(wi_u8(wi_i32c(wi_lget(wi_i32_load(wi_lget(wi_lget(b8, 5), 5), 0), 3), 1), 107), 106), 0)
  b10 = wi_end(wi_end(wi_end(b9)))
  b11 = wi_loop(wi_block(wi_lset(wi_i32c(b10, 0), 5)))
  b12 = wi_br_if(wi_u8(wi_lget(wi_lget(b11, 5), 3), 79), 1)
  b13 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b12, 4), 5), 106), 3), 116), 1), 0)
  b14 = wi_end(wi_end(wi_br(wi_lset(wi_u8(wi_i32c(wi_lget(b13, 5), 1), 106), 5), 0)))
  b15 = wi_u8(wi_u8(wi_i64c(wi_u8(wi_lget(wi_i64c2(b14, 0, 100663296), 2), 173), 40), 134), 132)
  wi_end(wi_u8(wi_u8(wi_lget(b15, 4), 173), 132))

# Func 22: $rt_arr_clone(arr: i64) -> i64
# Locals: 0=arr(i64), 1=d(i32), 2=len(i32), 3=src(i32), 4=dst(i32), 5=i(i32), 6=elem(i64)
def wasm_body_rt_arr_clone() -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 2), 5), 127), 1), 126)
  b1 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(b0, 0), 40), 136), 167), 31), 113), 1)
  b2 = wi_lset(wi_u8(wi_lget(wi_i32c(b1, 1), 1), 116), 2)
  b3 = wi_lset(wi_u8(wi_lget(b2, 0), 167), 3)
  b4 = wi_lset(wi_call(wi_lget(b3, 2), 16), 4)
  b5 = wi_loop(wi_block(wi_lset(wi_i32c(b4, 0), 5)))
  b6 = wi_br_if(wi_u8(wi_lget(wi_lget(b5, 5), 2), 79), 1)
  b7 = wi_lset(wi_i64_load(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b6, 3), 5), 106), 3), 116), 0), 6)
  b8 = wasm_emit_rc_call(b7, 6, 18)
  b9 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b8, 4), 5), 106), 3), 116), 6), 0)
  b10 = wi_end(wi_end(wi_br(wi_lset(wi_u8(wi_i32c(wi_lget(b9, 5), 1), 106), 5), 0)))
  b11 = wi_u8(wi_u8(wi_i64c(wi_u8(wi_lget(wi_i64c2(b10, 0, 100663296), 1), 173), 40), 134), 132)
  wi_end(wi_u8(wi_u8(wi_lget(b11, 4), 173), 132))

# Func 23: $rt_nat_divmod(a: i64, b: i64) -> i64 (Tuple{q, r}, cid=6)
# Locals: 0=a(i64), 1=b(i64), 2=q(i64), 3=r(i64), 4=ptr(i32)
def wasm_body_rt_nat_divmod() -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 2), 2), 126), 1), 127)
  b1 = wi_if(wi_u8(wi_lget(b0, 1), 80))
  b2 = wi_else(wi_lset(wi_lget(wi_lset(wi_i64c(b1, 0), 2), 0), 3))
  b3 = wi_lset(wi_u8(wi_lget(wi_lget(b2, 0), 1), 128), 2)
  b4 = wi_end(wi_lset(wi_u8(wi_lget(wi_lget(b3, 0), 1), 130), 3))
  b5 = wi_lset(wi_call(wi_i32c(b4, 2), 16), 4)
  b6 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_lget(b5, 4), 3), 116), 2), 0)
  b7 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_lget(b6, 4), 3), 116), 3), 8)
  # Tuple tag: 0x02 << 56 | 6 << 40 => hi = 0x02000600 = 33555968
  wi_end(wi_u8(wi_u8(wi_lget(wi_i64c2(b7, 0, 33555968), 4), 173), 132))

# Func 26: $rt_arr_concat(l: i64, r: i64) -> i64
# Locals: 0=l(i64), 1=r(i64), 2=elem(i64), 3=d(i32), 4=len(i32), 5=sl(i32), 6=sr(i32), 7=dst(i32), 8=i(i32)
def wasm_body_rt_arr_concat() -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 2), 1), 126), 6), 127)
  b1 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(b0, 0), 40), 136), 167), 31), 113), 3)
  b2 = wi_lset(wi_u8(wi_lget(wi_i32c(b1, 1), 3), 116), 4)
  b3 = wi_lset(wi_u8(wi_lget(wi_lset(wi_u8(wi_lget(b2, 0), 167), 5), 1), 167), 6)
  b4 = wi_lset(wi_call(wi_u8(wi_i32c(wi_lget(b3, 4), 1), 116), 16), 7)
  b5 = wi_loop(wi_block(wi_lset(wi_i32c(b4, 0), 8)))
  b6 = wi_br_if(wi_u8(wi_lget(wi_lget(b5, 8), 4), 79), 1)
  b7 = wi_lset(wi_i64_load(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b6, 5), 8), 106), 3), 116), 0), 2)
  b8 = wasm_emit_rc_call(b7, 2, 18)
  b9 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b8, 7), 8), 106), 3), 116), 2), 0)
  b10 = wi_lset(wi_i64_load(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b9, 6), 8), 106), 3), 116), 0), 2)
  b11 = wasm_emit_rc_call(b10, 2, 18)
  b12 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_u8(wi_lget(wi_u8(wi_lget(wi_lget(b11, 7), 4), 106), 8),
    106), 3), 116), 2), 0)
  b13 = wi_end(wi_end(wi_br(wi_lset(wi_u8(wi_i32c(wi_lget(b12, 8), 1), 106), 8), 0)))
  b14 = wi_call(wi_lget(wi_call(wi_lget(b13, 0), 19), 1), 19)
  b15 = wi_u8(wi_u8(wi_i64c(wi_u8(wi_u8(wi_i32c(wi_lget(wi_i64c2(b14, 0, 100663296), 3), 1), 106), 173),
    40), 134), 132)
  wi_end(wi_u8(wi_u8(wi_lget(b15, 7), 173), 132))

# Func 27: $rt_arr_slice(a: i64, hi: i64) -> i64
# Locals: 0=a(i64), 1=hi(i64), 2=elem(i64), 3=d1(i32), 4=half(i32), 5=src(i32), 6=dst(i32), 7=i(i32)
def wasm_body_rt_arr_slice() -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 2), 1), 126), 5), 127)
  b1 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(b0, 0), 40), 136), 167), 31), 113), 1),
    107), 3)
  b2 = wi_lset(wi_u8(wi_lget(wi_i32c(b1, 1), 3), 116), 4)
  b3 = wi_lset(wi_u8(wi_u8(wi_lget(wi_u8(wi_lget(wi_u8(wi_lget(b2, 0), 167), 1), 167), 4), 108), 106), 5)
  b4 = wi_lset(wi_call(wi_lget(b3, 4), 16), 6)
  b5 = wi_loop(wi_block(wi_lset(wi_i32c(b4, 0), 7)))
  b6 = wi_br_if(wi_u8(wi_lget(wi_lget(b5, 7), 4), 79), 1)
  b7 = wi_lset(wi_i64_load(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b6, 5), 7), 106), 3), 116), 0), 2)
  b8 = wasm_emit_rc_call(b7, 2, 18)
  b9 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b8, 6), 7), 106), 3), 116), 2), 0)
  b10 = wi_end(wi_end(wi_br(wi_lset(wi_u8(wi_i32c(wi_lget(b9, 7), 1), 106), 7), 0)))
  b11 = wi_u8(wi_u8(wi_i64c(wi_u8(wi_lget(wi_i64c2(b10, 0, 100663296), 3), 173), 40), 134), 132)
  wi_end(wi_u8(wi_u8(wi_lget(b11, 6), 173), 132))

# Func 28: $rt_arr_cow(a: i64) -> i64
# Locals: 0=a(i64), 1=res(i64), 2=baddr(i32)
def wasm_body_rt_arr_cow(heap_byte: U32) -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 2), 1), 126), 1), 127)
  b1 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_lget(b0, 0), 167), 3), 116), 2)
  b2 = wi_if(wi_u8(wi_i32c(wi_lget(b1, 2), heap_byte), 79))
  b3 = wi_if(wi_u8(wi_i32c(wi_i32_load(wi_u8(wi_i32c(wi_lget(b2, 2), 8), 107), 0), 1), 75))
  b4 = wi_lset(wi_call(wi_lget(b3, 0), 22), 1)
  b5 = wi_end(wi_end(wi_u8(wi_lget(wi_call(wi_lget(b4, 0), 19), 1), 15)))
  wi_end(wi_lget(b5, 0))

# Func 29: $rt_arr_atomic(op: i64, a: i64, idx: i64, v1: i64, v2: i64) -> i64
# Locals: 5=baddr(i32), 6=old(i32), 7=nv(i32), 8=w1(i32), 9=w2(i32), 10=iop(i32), 11=ptr(i32)
def wasm_body_rt_arr_atomic() -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 7), 127)
  b1 = wi_lset(wi_u8(wi_lget(wi_lset(wi_u8(wi_lget(wi_lset(wi_u8(wi_lget(b0, 0), 167), 10), 3), 167), 8), 4),
    167), 9)
  b2 = wi_u8(wi_lget(wi_u8(wi_lget(b1, 1), 167), 2), 167)
  b3 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_u8(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(
    wi_i32c(b2, 1), 1), 40), 136), 167), 31), 113), 116), 1), 107), 113), 106), 3), 116), 5)
  b4 = wi_lset(wi_ltee(wi_i32_load(wi_lget(b3, 5), 0), 6), 7)
  b5 = wi_end(wi_lset(wi_u8(wi_lget(wi_lget(wi_if(wi_u8(wi_i32c(wi_lget(b4, 10), 177), 70)), 6), 8), 106), 7))
  b6 = wi_end(wi_lset(wi_u8(wi_u8(wi_lget(wi_lget(wi_lget(wi_lget(wi_if(wi_u8(wi_i32c(wi_lget(b5, 10), 178),
    70)), 6), 8), 6), 8), 73), 27), 7))
  b7 = wi_end(wi_lset(wi_u8(wi_u8(wi_lget(wi_lget(wi_lget(wi_lget(wi_if(wi_u8(wi_i32c(wi_lget(b6, 10), 179),
    70)), 6), 8), 6), 8), 75), 27), 7))
  b8 = wi_end(wi_lset(wi_u8(wi_lget(wi_lget(wi_if(wi_u8(wi_i32c(wi_lget(b7, 10), 180), 70)), 6), 8), 113), 7))
  b9 = wi_end(wi_lset(wi_u8(wi_lget(wi_lget(wi_if(wi_u8(wi_i32c(wi_lget(b8, 10), 181), 70)), 6), 8), 114), 7))
  b10 = wi_end(wi_lset(wi_u8(wi_lget(wi_lget(wi_if(wi_u8(wi_i32c(wi_lget(b9, 10), 182), 70)), 6), 8), 115), 7))
  b11 = wi_end(wi_lset(wi_lget(wi_if(wi_u8(wi_i32c(wi_lget(b10, 10), 183), 70)), 8), 7))
  b12 = wi_end(wi_lset(wi_u8(wi_u8(wi_lget(wi_lget(wi_lget(wi_lget(wi_if(wi_u8(wi_i32c(wi_lget(b11, 10), 184),
    70)), 9), 6), 6), 8), 70), 27), 7))
  b13 = wi_end(wi_lset(wi_u8(wi_u8(wi_u8(wi_lget(wi_u8(wi_lget(wi_if(wi_u8(wi_i32c(wi_lget(b12, 10), 185), 70)),
    6), 190), 8), 190), 146), 188), 7))
  b14 = wi_i64_store(wi_u8(wi_lget(wi_lget(b13, 5), 7), 173), 0)
  b15 = wi_lset(wi_call(wi_i32c(b14, 2), 16), 11)
  b16 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_lget(b15, 11), 3), 116), 1), 0)
  b17 = wi_i64_store(wi_u8(wi_lget(wi_u8(wi_i32c(wi_lget(b16, 11), 3), 116), 6), 173), 8)
  wi_end(wi_u8(wi_u8(wi_lget(wi_i64c2(b17, 0, 33555968), 11), 173), 132))

# Func 24: $rt_nat_cmp(a: i64, b: i64) -> i64 (LT=15, EQ=16, GT=17)
def wasm_body_rt_nat_cmp() -> ByteBuf:
  b0 = bb_emit_u8(bb_new(), 0)
  b1 = wi_if(wi_u8(wi_lget(wi_lget(b0, 0), 1), 84))
  b2 = wi_end(wi_u8(wi_i64c2(b1, 0, 16781056), 15))
  b3 = wi_if(wi_u8(wi_lget(wi_lget(b2, 0), 1), 86))
  b4 = wi_end(wi_u8(wi_i64c2(b3, 0, 16781568), 15))
  wi_end(wi_i64c2(b4, 0, 16781312))

# Func 25: $wasm_main() -> ()
def wasm_body_main_pure(main_wfn: U32, d_ptr: U32, d_len: U32, n_ptr: U32, n_len: U32) -> ByteBuf:
  b0 = bb_emit_u8(bb_new(), 0)
  b1 = wi_call(b0, main_wfn)
  wi_end(wi_call(wi_i32c(wi_i32c(wi_i32c(wi_i32c(b1, d_ptr), d_len), n_ptr), n_len), 2))

def wasm_io_eff2(b: ByteBuf, cid: U32, imp_fn: U32) -> ByteBuf:
  b1 = wi_if(wi_u8(wi_i32c(wi_lget(b, 5), cid), 70))
  b2 = wi_lset(wi_call(wi_i64_load(wi_lget(wi_i64_load(wi_lget(b1, 6), 0), 6), 8), imp_fn), 1)
  wi_end(wi_br(wi_lset(wi_i64_load(wi_lget(b2, 6), 16), 0), 1))

def wasm_io_eff1(b: ByteBuf, cid: U32, imp_fn: U32) -> ByteBuf:
  b1 = wi_if(wi_u8(wi_i32c(wi_lget(b, 5), cid), 70))
  b2 = wi_lset(wi_call(wi_i64_load(wi_lget(b1, 6), 0), imp_fn), 1)
  wi_end(wi_br(wi_lset(wi_i64_load(wi_lget(b2, 6), 8), 0), 1))

# IO trampoline locals: 0=clo(i64), 1=arg(i64), 2=eff(i64), 3=ptr(i32), 4=fid(i32), 5=cid(i32), 6=eptr(i32)
def wasm_body_main_io(main_wfn: U32) -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 2), 3), 126), 4), 127)
  b1 = wi_lset(wi_i64c(wi_lset(wi_call(b0, main_wfn), 0), 0), 1)
  b2 = wi_loop(wi_block(b1))
  b3 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_lget(b2, 0), 167), 3), 116), 3)
  b4 = wi_lset(wi_u8(wi_i64_load(wi_lget(b3, 3), 0), 167), 4)
  # call_indirect type 10 = (i64, i64) -> i64, table 0
  b5 = wi_lset(bb_emit_u8(wi_op1(wi_lget(wi_lget(wi_i64_load(wi_lget(b4, 3), 8), 1), 4), 17, 10), 0), 2)
  b6 = wi_lset(wi_u8(wi_u8(wi_i64c(wi_u8(wi_i64c(wi_lget(b5, 2), 40), 136), 65535), 131), 167), 5)
  b7 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_lget(b6, 2), 167), 3), 116), 6)
  # cid == 12 (Emit) -> break
  b8 = wi_end(wi_br(wi_if(wi_u8(wi_i32c(wi_lget(b7, 5), 12), 70)), 2))
  # cid == 27 (Exit) -> env.exit(code); break
  b9 = wi_end(wi_br(wi_call(wi_u8(wi_i64_load(wi_lget(wi_if(wi_u8(wi_i32c(wi_lget(b8, 5), 27), 70)), 6), 0), 167), 4),
    2))
  # cid == 28 (IO.print) -> env.print_str(s); clo = cont; arg = 0; continue
  b10 = wi_if(wi_u8(wi_i32c(wi_lget(b9, 5), 28), 70))
  b11 = wi_end(wi_br(wi_lset(wi_i64c(wi_lset(wi_i64_load(wi_lget(wi_call(wi_i64_load(wi_lget(b10, 6), 0), 0), 6), 8),
    0), 0), 1), 1))
  # cid == 29 (IO.print_err) -> env.print_err(s); clo = cont; arg = 0; continue
  b12 = wi_if(wi_u8(wi_i32c(wi_lget(b11, 5), 29), 70))
  b13 = wi_end(wi_br(wi_lset(wi_i64c(wi_lset(wi_i64_load(wi_lget(wi_call(wi_i64_load(wi_lget(b12, 6), 0), 1), 6), 8),
    0), 0), 1), 1))
  # cid == 30 (IO.args) -> arg = env.io_args(); clo = cont; continue
  b14 = wi_if(wi_u8(wi_i32c(wi_lget(b13, 5), 30), 70))
  b15 = wi_end(wi_br(wi_lset(wi_i64_load(wi_lget(wi_lset(wi_call(b14, 9), 1), 6), 0), 0), 1))
  # cid == 31 (IO.now) -> arg = env.io_now(); clo = cont; continue
  b16 = wi_if(wi_u8(wi_i32c(wi_lget(b15, 5), 31), 70))
  b17 = wi_end(wi_br(wi_lset(wi_i64_load(wi_lget(wi_lset(wi_call(b16, 7), 1), 6), 0), 0), 1))
  # cid == 32..37: File.open, File.read, File.size, File.write, File.write_bytes, File.close
  b18 = wasm_io_eff1(wasm_io_eff2(wasm_io_eff2(wasm_io_eff1(wasm_io_eff2(wasm_io_eff2(b17, 32, 10), 33, 11), 34, 12),
    35, 13), 36, 14), 37, 15)
  # unknown effect -> env.fail(cid); break
  wi_end(wi_end(wi_end(wi_br(wi_call(wi_lget(b18, 5), 3), 1))))

# --- IrFn Codegen Context, Type-Specialized Locals & Array Hoisting ---

type WasmFnCtx is Data:
  WasmFnCtx{cur_fid: U32, arity: U32, tmp0: U32, tmp1: U32, pc: U32, it0: U32, it1: U32,
    fn_map: RaVec<U32>, blk_map: RaVec<U32>, n_blks: U32, entry_idx: U32,
    vkind: RaVec<U32>, vloc: RaVec<U32>, arr_org: RaVec<U32>, arr_base: RaVec<U32>, heap_byte: U32,
    cmap: RaVec<U32>}

def wasm_fn_idx(fn_map: RaVec<U32>, +fid: U32) -> U32:
  ra_vec_get(U32, 9n, U32.add(26, fid), fid, fn_map)

def wasm_blk_idx(blk_map: RaVec<U32>, +bid: U32) -> U32:
  ra_vec_get(U32, 8n, 0, bid, blk_map)

def w_vkind(ctx: WasmFnCtx, +v: U32) -> U32:
  WasmFnCtx{_, _, _, _, _, _, _, _, _, _, _, vk, _, _, _, _, _} = ctx
  ra_vec_get(U32, 8n, 0, v, vk)

def w_vloc(ctx: WasmFnCtx, +v: U32) -> U32:
  WasmFnCtx{_, _, _, _, _, _, _, _, _, _, _, _, vl, _, _, _, _} = ctx
  ra_vec_get(U32, 8n, v, v, vl)

def w_cval(ctx: WasmFnCtx, +v: U32) -> U32:
  WasmFnCtx{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, cm} = ctx
  ra_vec_get(U32, 8n, 0, v, cm)

def w_get_i64_k(k: U32, l: U32, b: ByteBuf) -> ByteBuf:
  match k:
    case 1: wi_u8(wi_lget(b, l), 173)
    case 2: wi_u8(wi_u8(wi_lget(b, l), 188), 173)
    case _: wi_lget(b, l)

def w_get_i64(+ctx: WasmFnCtx, +v: U32, b: ByteBuf) -> ByteBuf:
  w_get_i64_k(w_vkind(ctx, v), w_vloc(ctx, v), b)

def w_get_i32_k(k: U32, l: U32, b: ByteBuf) -> ByteBuf:
  match k:
    case 1: wi_lget(b, l)
    case 2: wi_u8(wi_lget(b, l), 188)
    case _: wi_u8(wi_lget(b, l), 167)

def w_get_i32(+ctx: WasmFnCtx, +v: U32, b: ByteBuf) -> ByteBuf:
  w_get_i32_k(w_vkind(ctx, v), w_vloc(ctx, v), b)

def w_get_f32_k(k: U32, l: U32, b: ByteBuf) -> ByteBuf:
  match k:
    case 2: wi_lget(b, l)
    case 1: wi_u8(wi_lget(b, l), 190)
    case _: wi_u8(wi_u8(wi_lget(b, l), 167), 190)

def w_get_f32(+ctx: WasmFnCtx, +v: U32, b: ByteBuf) -> ByteBuf:
  w_get_f32_k(w_vkind(ctx, v), w_vloc(ctx, v), b)

def w_set_i64_k(k: U32, l: U32, b: ByteBuf) -> ByteBuf:
  match k:
    case 1: wi_lset(wi_u8(b, 167), l)
    case 2: wi_lset(wi_u8(wi_u8(b, 167), 190), l)
    case _: wi_lset(b, l)

def w_set_i64(+ctx: WasmFnCtx, +d: U32, b: ByteBuf) -> ByteBuf:
  w_set_i64_k(w_vkind(ctx, d), w_vloc(ctx, d), b)

def w_set_i32_k(k: U32, l: U32, b: ByteBuf) -> ByteBuf:
  match k:
    case 1: wi_lset(b, l)
    case 2: wi_lset(wi_u8(b, 190), l)
    case _: wi_lset(wi_u8(b, 173), l)

def w_set_i32(+ctx: WasmFnCtx, +d: U32, b: ByteBuf) -> ByteBuf:
  w_set_i32_k(w_vkind(ctx, d), w_vloc(ctx, d), b)

def w_set_f32_k(k: U32, l: U32, b: ByteBuf) -> ByteBuf:
  match k:
    case 2: wi_lset(b, l)
    case 1: wi_lset(wi_u8(b, 188), l)
    case _: wi_lset(wi_u8(wi_u8(b, 188), 173), l)

def w_set_f32(+ctx: WasmFnCtx, +d: U32, b: ByteBuf) -> ByteBuf:
  w_set_f32_k(w_vkind(ctx, d), w_vloc(ctx, d), b)

def wasm_emit_lgets(+ctx: WasmFnCtx, vs: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  match vs:
    case Nil{}: b
    case Con{+v, t}: wasm_emit_lgets(ctx, t, w_get_i64(ctx, v, b))

def wasm_emit_tc_args(+ctx: WasmFnCtx, args: List<&2, U32>, +i: U32, b: ByteBuf) -> ByteBuf:
  match args:
    case Nil{}: b
    case Con{+v, t}:
      b1 = w_if(U32.is_eq(v, i), b, x => x,
        x => +k = w_vkind(ctx, i);
          w_if(U32.is_eq(k, 1), x, y => w_get_i32(ctx, v, y),
            y => w_if(U32.is_eq(k, 2), y, z => w_get_f32(ctx, v, z), z => w_get_i64(ctx, v, z))))
      wasm_emit_tc_args(ctx, t, U32.add(i, 1), b1)

def wasm_emit_tc_sets_rev(+ctx: WasmFnCtx, rev_args: List<&2, U32>, +i: U32, b: ByteBuf) -> ByteBuf:
  match rev_args:
    case Nil{}: b
    case Con{+v, t}:
      b1 = w_if(U32.is_eq(v, i), b, x => x, x => wi_lset(x, w_vloc(ctx, i)))
      wasm_emit_tc_sets_rev(ctx, t, U32.sub(i, 1), b1)

def wasm_emit_store_fields(+ctx: WasmFnCtx, +base_it: U32, fs: List<&2, U32>, +off: U32, b: ByteBuf) -> ByteBuf:
  match fs:
    case Nil{}: b
    case Con{f, t}:
      b1 = wi_i64_store(w_get_i64(ctx, f, wi_lget(b, base_it)), off)
      wasm_emit_store_fields(ctx, base_it, t, U32.add(off, 8), b1)

def wasm_emit_load_fields(+ctx: WasmFnCtx, +base_it: U32, ds: List<&2, U32>, +off: U32, b: ByteBuf) -> ByteBuf:
  match ds:
    case Nil{}: b
    case Con{d, t}:
      b1 = w_set_i64(ctx, d, wi_i64_load(wi_lget(b, base_it), off))
      wasm_emit_load_fields(ctx, base_it, t, U32.add(off, 8), b1)

# Compute byte address of arr[idx] onto Wasm stack (hoisted base+mask fast path when invariant)
def wasm_emit_arr_addr_stk(+ctx: WasmFnCtx, +a: U32, +idx: U32, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, _, _, _, _, _, _, _, _, arr_org, arr_base, _, _} = ctx
  +org = ra_vec_get(U32, 8n, 0, a, arr_org)
  +bl = Bool.pick(U32, U32.is_zero(org), 0, ra_vec_get(U32, 8n, 0, U32.sub(org, 1), arr_base))
  w_if(U32.is_gt(bl, 0), b,
    x => wi_u8(wi_u8(wi_i32c(wi_u8(wi_lget(w_get_i32(ctx, idx, wi_lget(x, bl)), U32.add(bl, 1)), 113), 3),
      116), 106),
    x => b1 = w_get_i32(ctx, idx, w_get_i32(ctx, a, x));
      b2 = wi_u8(wi_i32c(wi_u8(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(w_get_i64(ctx, a, wi_i32c(b1, 1)), 40), 136), 167),
        31), 113), 116), 1), 107);
      wi_u8(wi_i32c(wi_u8(wi_u8(b2, 113), 106), 3), 116))

def wasm_emit_arr_addr(+ctx: WasmFnCtx, +a: U32, +idx: U32, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, +it0, _, _, _, _, _, _, _, _, _, _, _} = ctx
  wi_lset(wasm_emit_arr_addr_stk(ctx, a, idx, b), it0)

# --- IrOp Emission ---

def w_get_i32_c(+ctx: WasmFnCtx, +v: U32, b: ByteBuf) -> ByteBuf:
  +c = w_cval(ctx, v)
  w_if(Bool.and(U32.is_ge(c, 1), U32.is_le(c, 65536)), b,
    x => wi_i32c(x, U32.sub(c, 1)), x => w_get_i32(ctx, v, x))

def wasm_emit_ibin_u32_k(+ctx: WasmFnCtx, +op: U32, +lhs: U32, +rhs: U32, +rc: U32, b: ByteBuf) -> ByteBuf:
  match op:
    case 3:
      w_if(Bool.and(U32.is_ge(rc, 2), U32.is_le(rc, 65536)), b,
        x => wi_u8(wi_i32c(w_get_i32(ctx, lhs, x), U32.sub(rc, 1)), 110),
        x => b1 = wi_if_i32(wi_u8(w_get_i32(ctx, rhs, x), 69));
          b2 = wi_else(wi_i32c(b1, 0));
          wi_end(wi_u8(w_get_i32(ctx, rhs, w_get_i32(ctx, lhs, b2)), 110)))
    case 4:
      w_if(Bool.and(U32.is_ge(rc, 2), U32.is_le(rc, 65536)), b,
        x => wi_u8(wi_i32c(w_get_i32(ctx, lhs, x), U32.sub(rc, 1)), 112),
        x => b1 = wi_if_i32(wi_u8(w_get_i32(ctx, rhs, x), 69));
          b2 = wi_else(w_get_i32(ctx, lhs, b1));
          wi_end(wi_u8(w_get_i32(ctx, rhs, w_get_i32(ctx, lhs, b2)), 112)))
    case 8:
      w_if(Bool.and(U32.is_ge(rc, 1), U32.is_le(rc, 32)), b,
        x => wi_u8(wi_i32c(w_get_i32(ctx, lhs, x), U32.sub(rc, 1)), 116),
        x => w_if(Bool.and(U32.is_ge(rc, 33), U32.is_le(rc, 65536)), x,
          y => wi_i32c(y, 0),
          y => b1 = wi_if_i32(wi_u8(wi_i64c(w_get_i64(ctx, rhs, y), 32), 90));
            b2 = wi_else(wi_i32c(b1, 0));
            wi_end(wi_u8(w_get_i32(ctx, rhs, w_get_i32(ctx, lhs, b2)), 116))))
    case 9:
      w_if(Bool.and(U32.is_ge(rc, 1), U32.is_le(rc, 32)), b,
        x => wi_u8(wi_i32c(w_get_i32(ctx, lhs, x), U32.sub(rc, 1)), 118),
        x => w_if(Bool.and(U32.is_ge(rc, 33), U32.is_le(rc, 65536)), x,
          y => wi_i32c(y, 0),
          y => b1 = wi_if_i32(wi_u8(wi_i64c(w_get_i64(ctx, rhs, y), 32), 90));
            b2 = wi_else(wi_i32c(b1, 0));
            wi_end(wi_u8(w_get_i32(ctx, rhs, w_get_i32(ctx, lhs, b2)), 118))))
    case _:
      +wop = Bool.pick(U32, U32.is_zero(op), 106,
        Bool.pick(U32, U32.is_eq(op, 1), 107,
        Bool.pick(U32, U32.is_eq(op, 2), 108,
        Bool.pick(U32, U32.is_eq(op, 5), 113,
        Bool.pick(U32, U32.is_eq(op, 6), 114,
        Bool.pick(U32, U32.is_eq(op, 7), 115, 119))))))
      wi_u8(w_get_i32_c(ctx, rhs, w_get_i32(ctx, lhs, b)), wop)

def wasm_emit_ibin_u32(+ctx: WasmFnCtx, +op: U32, +lhs: U32, +rhs: U32, b: ByteBuf) -> ByteBuf:
  wasm_emit_ibin_u32_k(ctx, op, lhs, rhs, w_cval(ctx, rhs), b)

def wasm_emit_ibin(+ctx: WasmFnCtx, dst: U32, +op: U32, +lhs: U32, +rhs: U32, b: ByteBuf) -> ByteBuf:
  match op:
    case 14: w_set_i64(ctx, dst, wi_u8(w_get_i64(ctx, rhs, w_get_i64(ctx, lhs, b)), 124))
    case 15: w_set_i64(ctx, dst, wi_u8(w_get_i64(ctx, rhs, w_get_i64(ctx, lhs, b)), 125))
    case 10: w_set_f32(ctx, dst, wi_u8(w_get_f32(ctx, rhs, w_get_f32(ctx, lhs, b)), 146))
    case 11: w_set_f32(ctx, dst, wi_u8(w_get_f32(ctx, rhs, w_get_f32(ctx, lhs, b)), 147))
    case 12: w_set_f32(ctx, dst, wi_u8(w_get_f32(ctx, rhs, w_get_f32(ctx, lhs, b)), 148))
    case 13: w_set_f32(ctx, dst, wi_u8(w_get_f32(ctx, rhs, w_get_f32(ctx, lhs, b)), 149))
    case _: w_set_i32(ctx, dst, wasm_emit_ibin_u32(ctx, op, lhs, rhs, b))

def wasm_emit_f2u(+ctx: WasmFnCtx, +src: U32, b: ByteBuf) -> ByteBuf:
  c0 = wi_u8(wi_f32c(w_get_f32(ctx, src, b), 0), 96)
  c1 = wi_u8(wi_f32c(w_get_f32(ctx, src, c0), 1333788672), 93)
  b2 = wi_if_i32(wi_u8(c1, 113))
  b3 = wi_else(wi_u8(w_get_f32(ctx, src, b2), 169))
  wi_end(wi_i32c(b3, 0))

def wasm_emit_iun(+ctx: WasmFnCtx, dst: U32, uop: U32, src: U32, b: ByteBuf) -> ByteBuf:
  match uop:
    case 0: w_set_i32(ctx, dst, wi_u8(w_get_i32(ctx, src, wi_i32c(b, 0)), 107))
    case 1: w_set_i32(ctx, dst, wi_u8(wasm_sleb_i32_neg1(wi_u8(w_get_i32(ctx, src, b), 65)), 115))
    case 2: w_set_f32(ctx, dst, wi_u8(w_get_f32(ctx, src, b), 140))
    case 3: w_set_f32(ctx, dst, wi_u8(w_get_f32(ctx, src, b), 145))
    case 4: w_set_f32(ctx, dst, wi_u8(w_get_i32(ctx, src, b), 179))
    case _: w_set_i32(ctx, dst, wasm_emit_f2u(ctx, src, b))

def w_get_i64_c(+ctx: WasmFnCtx, +v: U32, b: ByteBuf) -> ByteBuf:
  +c = w_cval(ctx, v)
  w_if(Bool.and(U32.is_ge(c, 1), U32.is_le(c, 65536)), b,
    x => wi_i64c(x, U32.sub(c, 1)), x => w_get_i64(ctx, v, x))

def wasm_emit_icmp(+ctx: WasmFnCtx, +dst: U32, +cop: U32, +lhs: U32, +rhs: U32, b: ByteBuf) -> ByteBuf:
  +rc = w_cval(ctx, rhs)
  w_if(U32.is_ge(cop, 6), b,
    x => w_set_i32(ctx, dst, wi_u8(w_get_f32(ctx, rhs, w_get_f32(ctx, lhs, x)),
      Bool.pick(U32, U32.is_eq(cop, 6), 91,
        Bool.pick(U32, U32.is_eq(cop, 7), 92,
        Bool.pick(U32, U32.is_eq(cop, 8), 93,
        Bool.pick(U32, U32.is_eq(cop, 9), 95,
        Bool.pick(U32, U32.is_eq(cop, 10), 94, 96))))))),
    x => w_if(Bool.and(U32.is_eq(w_vkind(ctx, lhs), 1), U32.is_eq(w_vkind(ctx, rhs), 1)), x,
      y => w_if(Bool.and(U32.is_zero(cop), U32.is_eq(rc, 1)), y,
        z => w_set_i32(ctx, dst, wi_u8(w_get_i32(ctx, lhs, z), 69)),
        z => w_set_i32(ctx, dst, wi_u8(w_get_i32_c(ctx, rhs, w_get_i32(ctx, lhs, z)),
          Bool.pick(U32, U32.is_zero(cop), 70,
            Bool.pick(U32, U32.is_eq(cop, 1), 71,
            Bool.pick(U32, U32.is_eq(cop, 2), 73,
            Bool.pick(U32, U32.is_eq(cop, 3), 77,
            Bool.pick(U32, U32.is_eq(cop, 4), 75, 79)))))))),
      y => w_if(Bool.and(U32.is_zero(cop), U32.is_eq(rc, 1)), y,
        z => w_set_i32(ctx, dst, wi_u8(w_get_i64(ctx, lhs, z), 80)),
        z => w_set_i32(ctx, dst, wi_u8(w_get_i64_c(ctx, rhs, w_get_i64(ctx, lhs, z)),
          Bool.pick(U32, U32.is_zero(cop), 81,
            Bool.pick(U32, U32.is_eq(cop, 1), 82,
            Bool.pick(U32, U32.is_eq(cop, 2), 84,
            Bool.pick(U32, U32.is_eq(cop, 3), 88,
            Bool.pick(U32, U32.is_eq(cop, 4), 86, 90))))))))))

def wasm_fl_gidx(+cnt: U32) -> U32:
  Bool.pick(U32, U32.is_le(cnt, 1), 1, Bool.pick(U32, U32.is_eq(cnt, 2), 2, Bool.pick(U32, U32.is_le(cnt, 4), 3, 0)))

def wasm_emit_alloc_fast(+it0: U32, +it1: U32, +cnt: U32, +in_bump: Bool, b: ByteBuf) -> ByteBuf:
  +gidx = wasm_fl_gidx(cnt)
  +bw = Bool.pick(U32, U32.is_eq(cnt, 3), 4, cnt)
  w_if(U32.is_gt(gidx, 0), b,
    x => b1 = wi_if(wi_ltee(wi_gget(x, gidx), it0));
      b2 = wi_lset(wi_u8(wi_i32c(wi_lget(b1, it0), 3), 116), it1);
      b3 = wi_gset(wi_i32_load(wi_lget(b2, it1), 0), gidx);
      b4 = wi_else(wi_i64_store(wi_i64c2(wi_u8(wi_i32c(wi_lget(b3, it1), 8), 107), 1, cnt), 0));
      w_if(in_bump, b4,
        y => b5 = wi_lset(wi_u8(wi_i32c(wi_gget(y, 0), 1), 106), it0);
          b6 = wi_if(wi_u8(wi_gget(wi_ltee(wi_u8(wi_i32c(wi_lget(b5, it0), bw), 106), it1), 9), 77));
          b7 = wi_lset(wi_u8(wi_i32c(wi_lget(wi_gset(wi_lget(b6, it1), 0), it0), 3), 116), it1);
          b8 = wi_else(wi_i64_store(wi_i64c2(wi_u8(wi_i32c(wi_lget(b7, it1), 8), 107), 1, cnt), 0));
          wi_end(wi_end(wi_lset(wi_u8(wi_i32c(wi_ltee(wi_call(wi_i32c(b8, cnt), 16), it0), 3), 116), it1))),
        y => wi_end(wi_lset(wi_u8(wi_i32c(wi_ltee(wi_call(wi_i32c(y, cnt), 16), it0), 3), 116), it1))),
    x => wi_lset(wi_u8(wi_i32c(wi_ltee(wi_call(wi_i32c(x, cnt), 16), it0), 3), 116), it1))

def wasm_emit_ctor(+ctx: WasmFnCtx, +it0: U32, +it1: U32, dst: U32, +cid: U32, fields: List<&2, U32>,
  b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, _, _, _, _, +n_blks, _, _, _, _, _, _, _} = ctx
  match fields:
    case Nil{}:
      w_set_i64(ctx, dst, wi_i64c2(b, 0, U32.or(16777216, U32.shln(cid, 8n))))
    case +fs:
      +cnt = b5k_u32_list_len(fs)
      b1 = wasm_emit_alloc_fast(it0, it1, cnt, U32.is_le(n_blks, 24), b)
      b2 = wasm_emit_store_fields(ctx, it1, fs, 0, b1)
      w_set_i64(ctx, dst, wi_u8(wi_u8(wi_lget(wi_i64c2(b2, 0, U32.or(33554432, U32.shln(cid, 8n))), it0), 173), 132))

def wasm_emit_closure(+ctx: WasmFnCtx, +it0: U32, +it1: U32, dst: U32, fid: U32, +caps: List<&2, U32>,
  b: ByteBuf) -> ByteBuf:
  +cnt = b5k_u32_list_len(caps)
  b1 = wi_lset(wi_u8(wi_i32c(wi_ltee(wi_call(wi_i32c(b, U32.add(cnt, 1)), 16), it0), 3), 116), it1)
  b2 = wi_i64_store(wi_i64c(wi_lget(b1, it1), fid), 0)
  b3 = wasm_emit_store_fields(ctx, it1, caps, 8, b2)
  w_set_i64(ctx, dst, wi_u8(wi_u8(wi_lget(wi_i64c2(b3, 0, U32.or(67108864, U32.shln(cnt, 8n))), it0), 173), 132))

def wasm_emit_f32_math(+ctx: WasmFnCtx, aop: U32, dst: U32, args: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  match aop args:
    case 150 Con{a, _}: w_set_f32(ctx, dst, wi_u8(w_get_f32(ctx, a, b), 142))
    case 151 Con{a, _}: w_set_f32(ctx, dst, wi_u8(w_get_f32(ctx, a, b), 141))
    case 152 Con{a, _}: w_set_f32(ctx, dst, wi_u8(w_get_f32(ctx, a, b), 143))
    case 153 Con{a, _}: w_set_f32(ctx, dst, wi_u8(w_get_f32(ctx, a, b), 139))
    case _ Con{a, Con{b2, _}}:
      w_set_f32(ctx, dst, wi_call(w_get_f32(ctx, b2, w_get_f32(ctx, a, wi_i32c(b, aop))), 5))
    case _ Con{a, Nil{}}:
      w_set_f32(ctx, dst, wi_call(wi_f32c(w_get_f32(ctx, a, wi_i32c(b, aop)), 0), 5))
    case _ _: w_set_f32(ctx, dst, wi_f32c(b, 0))

def wasm_emit_arr_load_stk_k(k: U32, +l: U32, b: ByteBuf) -> ByteBuf:
  match k:
    case 2: wi_lset(wi_f32_load(b, 0), l)
    case 1: wi_lset(wi_i32_load(b, 0), l)
    case _: wasm_emit_rc_call(wi_lset(wi_i64_load(b, 0), l), l, 18)

def wasm_emit_arr_load_stk(+ctx: WasmFnCtx, +dv: U32, b: ByteBuf) -> ByteBuf:
  wasm_emit_arr_load_stk_k(w_vkind(ctx, dv), w_vloc(ctx, dv), b)

def wasm_emit_arr_copy(+ctx: WasmFnCtx, +da: U32, +a: U32, b: ByteBuf) -> ByteBuf:
  w_if(U32.is_eq(da, a), b, x => x, x => w_set_i64(ctx, da, w_get_i64(ctx, a, x)))

def wasm_emit_nat_chk(+tmp0: U32, b: ByteBuf) -> ByteBuf:
  b1 = wi_if(wi_u8(wi_i64c(wi_u8(wi_i64c(wi_lget(b, tmp0), 48), 136), 0), 82))
  wi_end(wi_u8(wi_call(wi_i32c(b1, 7), 3), 0))

def wasm_emit_arr_atomic(+ctx: WasmFnCtx, +aop: U32, dst: U32, args: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  match args:
    case Con{a, Con{i, Con{v1, Con{v2, _}}}}:
      b1 = w_get_i64(ctx, v2, w_get_i64(ctx, v1, w_get_i64(ctx, i, w_get_i64(ctx, a, wi_i64c(b, aop)))))
      w_set_i64(ctx, dst, wi_call(b1, 29))
    case Con{a, Con{i, Con{v1, _}}}:
      b1 = wi_i64c(w_get_i64(ctx, v1, w_get_i64(ctx, i, w_get_i64(ctx, a, wi_i64c(b, aop)))), 0)
      w_set_i64(ctx, dst, wi_call(b1, 29))
    case _: w_set_i64(ctx, dst, wi_i64c(b, 0))

def wasm_emit_arrop(+ctx: WasmFnCtx, +tmp0: U32, +it0: U32, +aop: U32, dsts: List<&2, U32>, args: List<&2, U32>,
  b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, +tmp1, _, _, _, _, _, _, _, _, _, _, _, _, _} = ctx
  match aop dsts args:
    case 8 Con{dst, _} Con{v, _}:
      w_set_i64(ctx, dst, wi_call(w_get_i64(ctx, v, wi_i64c(b, 0)), 21))
    case 9 Con{dst, _} Con{l, Con{r, _}}:
      w_set_i64(ctx, dst, wi_call(w_get_i64(ctx, r, w_get_i64(ctx, l, b)), 26))
    case 208 Con{dst, _} Con{a, _}:
      w_set_i32(ctx, dst, wi_u8(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(w_get_i64(ctx, a, b), 40), 136), 167),
        31), 113), 69))
    case 209 Con{dst, _} Con{a, _}:
      w_set_i32(ctx, dst, wi_u8(wi_i32c(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(w_get_i64(ctx, a, b), 40), 136), 167),
        31), 113), 0), 71))
    case 218 Con{dst, _} Con{a, _}:
      b1 = wi_lset(w_get_i64(ctx, a, b), tmp1)
      b2 = wi_lset(wi_i64_load(wi_u8(wi_i32c(wi_u8(wi_lget(b1, tmp1), 167), 3), 116), 0), tmp0)
      b3 = wi_call(wi_lget(wasm_emit_rc_call(b2, tmp0, 18), tmp1), 19)
      w_set_i64(ctx, dst, wi_lget(b3, tmp0))
    case 219 Con{dl, Con{dr, _}} Con{a, _}:
      b1 = wi_lset(w_get_i64(ctx, a, b), tmp1)
      b2 = w_set_i64(ctx, dl, wi_call(wi_i64c(wi_lget(b1, tmp1), 0), 27))
      b3 = w_set_i64(ctx, dr, wi_call(wi_i64c(wi_lget(b2, tmp1), 1), 27))
      wi_call(wi_lget(b3, tmp1), 19)
    case 71 Con{dst, _} Con{d, Con{v, _}}:
      w_set_i64(ctx, dst, wi_call(w_get_i64(ctx, v, w_get_i64(ctx, d, b)), 21))
    case 72 Con{da, Con{+dv, _}} Con{+a, Con{i, _}}:
      b1 = wasm_emit_arr_copy(ctx, da, a, b)
      wasm_emit_arr_load_stk(ctx, dv, wasm_emit_arr_addr_stk(ctx, a, i, b1))
    case 78 Con{+dv, _} Con{a, Con{i, _}}:
      wasm_emit_arr_load_stk(ctx, dv, wasm_emit_arr_addr_stk(ctx, a, i, b))
    case 73 Con{da, _} Con{+a, Con{i, Con{v, _}}}:
      b1 = wasm_emit_arr_addr(ctx, a, i, b)
      b2 = wi_lset(wi_i64_load(wi_lget(b1, it0), 0), tmp0)
      b3 = wasm_emit_arr_copy(ctx, da, a, wi_i64_store(w_get_i64(ctx, v, wi_lget(b2, it0)), 0))
      wasm_emit_rc_call(b3, tmp0, 19)
    case 79 Con{da, _} Con{+a, Con{i, Con{v, _}}}:
      b1 = wi_i64_store(w_get_i64(ctx, v, wasm_emit_arr_addr_stk(ctx, a, i, b)), 0)
      wasm_emit_arr_copy(ctx, da, a, b1)
    case 74 Con{da, Con{dold, _}} Con{+a, Con{i, Con{v, _}}}:
      b1 = wasm_emit_arr_addr(ctx, a, i, b)
      b2 = w_set_i64(ctx, dold, wi_i64_load(wi_lget(b1, it0), 0))
      w_set_i64(ctx, da, w_get_i64(ctx, a, wi_i64_store(w_get_i64(ctx, v, wi_lget(b2, it0)), 0)))
    case 75 Con{da, Con{dsz, _}} Con{+a, _}:
      b1 = w_set_i64(ctx, da, w_get_i64(ctx, a, b))
      w_set_i32(ctx, dsz, wi_u8(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(w_get_i64(ctx, a, wi_i32c(b1, 1)), 40), 136), 167),
        31), 113), 116))
    case 76 Con{da, Con{dcl, _}} Con{+a, _}:
      b1 = w_set_i64(ctx, da, w_get_i64(ctx, a, b))
      w_set_i64(ctx, dcl, wi_call(w_get_i64(ctx, a, b1), 22))
    case 80 Con{da, _} Con{+a, Con{i, Con{v, _}}}:
      b1 = wasm_emit_arr_addr(ctx, a, i, b)
      b2 = wi_i32_store(wi_u8(w_get_i32(ctx, v, wi_i32_load(wi_lget(wi_lget(b1, it0), it0), 0)), 106), 0)
      w_set_i64(ctx, da, w_get_i64(ctx, a, b2))
    case 81 Con{da, _} Con{+a, Con{i, Con{v, _}}}:
      b1 = wasm_emit_arr_addr(ctx, a, i, b)
      b2 = wi_i32_store(wi_u8(w_get_i32(ctx, v, wi_i32_load(wi_lget(wi_lget(b1, it0), it0), 0)), 107), 0)
      w_set_i64(ctx, da, w_get_i64(ctx, a, b2))
    case 160 Con{dst, _} Con{a, _}: w_set_i64(ctx, dst, wi_call(w_get_f32(ctx, a, b), 6))
    case 161 Con{dst, _} Con{a, _}: w_set_i64(ctx, dst, wi_call(w_get_i64(ctx, a, b), 8))
    case 162 Con{dst, _} Con{a, Con{c, _}}:
      b1 = wi_lset(wi_u8(w_get_i64(ctx, c, w_get_i64(ctx, a, b)), 124), tmp0)
      w_set_i64(ctx, dst, wi_lget(wasm_emit_nat_chk(tmp0, b1), tmp0))
    case 163 Con{dst, _} Con{+a, Con{+c, _}}:
      b1 = wi_if_i64(wi_u8(w_get_i64(ctx, c, w_get_i64(ctx, a, b)), 86))
      b2 = wi_else(wi_u8(w_get_i64(ctx, c, w_get_i64(ctx, a, b1)), 125))
      w_set_i64(ctx, dst, wi_end(wi_i64c(b2, 0)))
    case 164 Con{dst, _} Con{a, Con{c, _}}:
      b1 = wi_lset(w_get_i64(ctx, c, wi_lset(w_get_i64(ctx, a, b), tmp0)), tmp1)
      b2 = wi_if(wi_u8(wi_i64c(wi_lget(b1, tmp1), 0), 82))
      b3 = wi_if(wi_u8(wi_u8(wi_lget(wi_i64c2(wi_lget(b2, tmp0), 4294967295, 65535), tmp1), 128), 86))
      b4 = wi_end(wi_end(wi_u8(wi_call(wi_i32c(b3, 7), 3), 0)))
      w_set_i64(ctx, dst, wi_u8(wi_lget(wi_lget(b4, tmp0), tmp1), 126))
    case 165 Con{dst, _} Con{a, _}:
      b1 = wi_lset(wi_u8(wi_i64c(w_get_i64(ctx, a, b), 1), 134), tmp0)
      w_set_i64(ctx, dst, wi_lget(wasm_emit_nat_chk(tmp0, b1), tmp0))
    case 166 Con{dst, _} Con{a, Con{c, _}}:
      w_set_i64(ctx, dst, wi_call(w_get_i64(ctx, c, w_get_i64(ctx, a, b)), 24))
    case 167 Con{dst, _} Con{a, Con{c, _}}:
      w_set_i32(ctx, dst, wi_u8(w_get_i64(ctx, c, w_get_i64(ctx, a, b)), 84))
    case 170 Con{dst, _} Con{a, Con{c, _}}:
      w_set_i64(ctx, dst, wi_call(w_get_i64(ctx, c, w_get_i64(ctx, a, b)), 23))
    case 186 Con{dst, _} Con{a, _}: w_set_f32(ctx, dst, wi_u8(w_get_i64(ctx, a, b), 181))
    case _ Con{+dst, _} +xs:
      w_if(Bool.and(U32.is_ge(aop, 177), U32.is_le(aop, 185)), b,
        x => wasm_emit_arr_atomic(ctx, aop, dst, xs, x),
        x => w_if(Bool.and(U32.is_ge(aop, 137), U32.is_le(aop, 156)), x,
          y => wasm_emit_f32_math(ctx, aop, dst, xs, y), y => w_set_i64(ctx, dst, wi_i64c(y, 0))))
    case _ _ _: b

def wasm_emit_lut_go(+ctx: WasmFnCtx, vals: List<&2, U32>, +iv: U32, +dst: U32, +idx: U32, b: ByteBuf) -> ByteBuf:
  match vals:
    case Nil{}: b
    case Con{+v, t}:
      b1 = wi_end(w_set_i64(ctx, dst, wi_i64c(wi_if(wi_u8(wi_i64c(w_get_i64(ctx, iv, b), idx), 81)), v)))
      wasm_emit_lut_go(ctx, t, iv, dst, U32.add(idx, 1), b1)

def wasm_emit_copy_do(dk: U32, +ctx: WasmFnCtx, dst: U32, src: U32, b: ByteBuf) -> ByteBuf:
  match dk:
    case 1: wi_lset(w_get_i32(ctx, src, b), w_vloc(ctx, dst))
    case 2: wi_lset(w_get_f32(ctx, src, b), w_vloc(ctx, dst))
    case _: wi_lset(w_get_i64(ctx, src, b), w_vloc(ctx, dst))

def wasm_emit_copy_k(dk: U32, +ctx: WasmFnCtx, +dst: U32, +src: U32, b: ByteBuf) -> ByteBuf:
  w_if(U32.is_eq(dst, src), b, x => x, x => wasm_emit_copy_do(dk, ctx, dst, src, x))

def wasm_emit_take_fast(+it0: U32, +heap_byte: U32, +cnt: U32, b: ByteBuf) -> ByteBuf:
  +gidx = wasm_fl_gidx(cnt)
  w_if(U32.is_gt(gidx, 0), b,
    x => b1 = wi_if(wi_u8(wi_i32c(wi_lget(x, it0), heap_byte), 79));
      b2 = wi_if(wi_u8(wi_i32c(wi_i32_load(wi_u8(wi_i32c(wi_lget(b1, it0), 8), 107), 0), 1), 70));
      b4 = wi_i32_store(wi_gget(wi_lget(b2, it0), gidx), 0);
      b5 = wi_else(wi_gset(wi_u8(wi_i32c(wi_lget(b4, it0), 3), 118), gidx));
      wi_end(wi_end(wi_call(wi_lget(b5, it0), 20))),
    x => wi_call(wi_lget(x, it0), 20))

def wasm_emit_op(+ctx: WasmFnCtx, op: IrOp, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, +tmp0, _, _, +it0, +it1, fn_map, _, _, _, _, _, _, _, +heap_byte, _} = ctx
  match op:
    case IConst{dst, val}: w_set_i32(ctx, dst, wi_i32c(b, val))
    case IFlt{dst, bits}: w_set_f32(ctx, dst, wi_f32c(b, bits))
    case ICopy{+dst, src}: wasm_emit_copy_k(w_vkind(ctx, dst), ctx, dst, src, b)
    case IBin{dst, bop, lhs, rhs}: wasm_emit_ibin(ctx, dst, bop, lhs, rhs, b)
    case IUn{dst, uop, src}: wasm_emit_iun(ctx, dst, uop, src, b)
    case ICmp{dst, cop, lhs, rhs}: wasm_emit_icmp(ctx, dst, cop, lhs, rhs, b)
    case ICallDirect{dst, fid, args}:
      w_set_i64(ctx, dst, wi_call(wasm_emit_lgets(ctx, args, b), wasm_fn_idx(fn_map, fid)))
    case ICallClosure{dst, fid, caps}: wasm_emit_closure(ctx, it0, it1, dst, fid, caps, b)
    case IApply{dst, clo, arg}:
      w_set_i64(ctx, dst, wi_call(w_get_i64(ctx, arg, w_get_i64(ctx, clo, b)), wasm_fn_idx(fn_map, 0)))
    case ICtor{dst, cid, fields}: wasm_emit_ctor(ctx, it0, it1, dst, cid, fields, b)
    case ITake{dsts, src}:
      match dsts:
        case Nil{}: b
        case +ds:
          b1 = wi_lset(wi_u8(wi_i32c(w_get_i32(ctx, src, b), 3), 116), it0)
          wasm_emit_take_fast(it0, heap_byte, b5k_u32_list_len(ds), wasm_emit_load_fields(ctx, it0, ds, 0, b1))
    case ITag{dst, src}:
      w_set_i64(ctx, dst, wi_u8(wi_i64c(wi_u8(wi_i64c(w_get_i64(ctx, src, b), 40), 136), 65535), 131))
    case IKeep{+dst, +src}:
      +dk = w_vkind(ctx, dst)
      +dl = w_vloc(ctx, dst)
      w_if(U32.is_zero(dk), b,
        x => wasm_emit_rc_call(wi_lset(w_get_i64(ctx, src, x), dl), dl, 18),
        x => w_if(U32.is_eq(dk, 3), x,
          y => wasm_emit_rc_call(wi_lset(w_get_i64(ctx, src, y), dl), dl, 18),
          y => w_set_i64(ctx, dst, w_get_i64(ctx, src, y))))
    case ISink{+src}:
      +sk = w_vkind(ctx, src)
      w_if(Bool.or(U32.is_eq(sk, 1), U32.is_eq(sk, 2)), b, x => x,
        x => wasm_emit_rc_call(x, w_vloc(ctx, src), 19))
    case IReuse{dst, _, cid, fields}: wasm_emit_ctor(ctx, it0, it1, dst, cid, fields, b)
    case IStatic{dst, idx}: w_set_i64(ctx, dst, wi_i64_load(wi_i32c(b, U32.add(4096, U32.mul(idx, 8))), 0))
    case IArrOp{dsts, aop, args}: wasm_emit_arrop(ctx, tmp0, it0, aop, dsts, args, b)
    case IAlloca{dst, +words}:
      w_set_i64(ctx, dst, wi_u8(wi_u8(wi_i32c(wi_call(wi_i32c(b, Bool.pick(U32, U32.is_zero(words), 1, words)), 16),
        3), 116), 173))
    case ILoad{+dst, +base, +off}:
      w_if(U32.is_ge(off, 65536), b,
        x => w_set_i32(ctx, dst, wi_i32_load(w_get_i32(ctx, base, x), U32.mul(U32.sub(off, 65536), 4))),
        x => w_set_i64(ctx, dst, wi_i64_load(w_get_i32(ctx, base, x), U32.mul(off, 8))))
    case IStore{+base, +off, +val}:
      w_if(U32.is_ge(off, 65536), b,
        x => wi_i32_store(w_get_i32(ctx, val, w_get_i32(ctx, base, x)), U32.mul(U32.sub(off, 65536), 4)),
        x => wi_i64_store(w_get_i64(ctx, val, w_get_i32(ctx, base, x)), U32.mul(off, 8)))
    case IMutField{obj, cidx, val}:
      b1 = wi_u8(wi_i32c(w_get_i32(ctx, obj, b), 3), 116)
      wi_i64_store(w_get_i64(ctx, val, b1), U32.mul(U32.and(cidx, 15), 8))
    case ILut{+dst, iv, dv, vals}:
      wasm_emit_lut_go(ctx, vals, iv, dst, 0, w_set_i64(ctx, dst, wi_i64c(b, dv)))
    case IFail{code}: wi_u8(wi_call(wi_i32c(b, code), 3), 0)

def wasm_emit_ops(+ctx: WasmFnCtx, ops: List<&2, IrOp>, b: ByteBuf) -> ByteBuf:
  match ops:
    case Nil{}: b
    case Con{op, t}: wasm_emit_ops(ctx, t, wasm_emit_op(ctx, op, b))

def wasm_emit_last_ret(+ctx: WasmFnCtx, op: IrOp, +rv: U32, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, _, _, fn_map, _, _, _, _, _, _, _, _, _} = ctx
  match op:
    case ICallDirect{+dst, +fid, +args}:
      w_if(U32.is_eq(dst, rv), b,
        x => wi_op1(wasm_emit_lgets(ctx, args, x), 18, wasm_fn_idx(fn_map, fid)),
        x => wi_u8(w_get_i64(ctx, rv, wasm_emit_op(ctx, ICallDirect{dst, fid, args}, x)), 15))
    case IApply{+dst, +clo, +arg}:
      w_if(U32.is_eq(dst, rv), b,
        x => wi_op1(w_get_i64(ctx, arg, w_get_i64(ctx, clo, x)), 18, wasm_fn_idx(fn_map, 0)),
        x => wi_u8(w_get_i64(ctx, rv, wasm_emit_op(ctx, IApply{dst, clo, arg}, x)), 15))
    case other: wi_u8(w_get_i64(ctx, rv, wasm_emit_op(ctx, other, b)), 15)

def wasm_emit_ops_ret(+ctx: WasmFnCtx, ops: List<&2, IrOp>, +rv: U32, b: ByteBuf) -> ByteBuf:
  match ops:
    case Nil{}: wi_u8(w_get_i64(ctx, rv, b), 15)
    case Con{op, Nil{}}: wasm_emit_last_ret(ctx, op, rv, b)
    case Con{op, t}: wasm_emit_ops_ret(ctx, t, rv, wasm_emit_op(ctx, op, b))

# --- IrTerm Emission (Fallback br_table Dispatcher) ---

def wasm_emit_sw_arms(+ctx: WasmFnCtx, arms: List<&2, IrSwitchArm>, +blk_map: RaVec<U32>, +pc: U32, +scrut: U32,
  +br_if_d: U32, b: ByteBuf) -> ByteBuf:
  match arms:
    case Nil{}: b
    case Con{IrArm{tag, tgt}, t}:
      b1 = wi_if(wi_u8(wi_i64c(w_get_i64(ctx, scrut, b), tag), 81))
      b2 = wi_end(wi_br(wi_lset(wi_i32c(b1, wasm_blk_idx(blk_map, tgt)), pc), br_if_d))
      wasm_emit_sw_arms(ctx, t, blk_map, pc, scrut, br_if_d, b2)

def wasm_emit_term(+ctx: WasmFnCtx, +br_d: U32, term: IrTerm, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{+cur_fid, +arity, _, _, +pc, _, _, fn_map, blk_map, _, +entry_idx, _, _, _, _, _, _} = ctx
  match term:
    case TJmp{tgt}: wi_br(wi_lset(wi_i32c(b, wasm_blk_idx(blk_map, tgt)), pc), br_d)
    case TBr{+cond, thn, els}:
      b0 = wi_i32c(wi_i32c(b, wasm_blk_idx(blk_map, els)), wasm_blk_idx(blk_map, thn))
      b1 = w_if(U32.is_eq(w_vkind(ctx, cond), 1), b0,
        x => wi_u8(wi_u8(wi_lget(x, w_vloc(ctx, cond)), 69), 27),
        x => wi_u8(wi_u8(w_get_i64(ctx, cond, x), 80), 27))
      wi_br(wi_lset(b1, pc), br_d)
    case TSwitch{scrut, arms, db}:
      b1 = wasm_emit_sw_arms(ctx, arms, blk_map, pc, scrut, U32.add(br_d, 1),
        wi_lset(wi_i32c(b, wasm_blk_idx(blk_map, db)), pc))
      wi_br(b1, br_d)
    case TRet{val}: wi_u8(w_get_i64(ctx, val, b), 15)
    case TTailCall{+fid, +args}:
      w_if(U32.is_eq(fid, cur_fid), b,
        x => wi_br(wi_lset(wi_i32c(wasm_emit_tc_sets_rev(ctx, b5k_list_rev(U32, args), U32.sub(arity, 1),
          wasm_emit_tc_args(ctx, args, 0, x)), entry_idx), pc), br_d),
        x => wi_op1(wasm_emit_lgets(ctx, args, x), 18, wasm_fn_idx(fn_map, fid)))
    case TFail{code}: wi_u8(wi_call(wi_i32c(b, code), 3), 0)

# --- Direct Structured Control Flow (Stackifier Ladder) ---

type WasmSfInfo is Data:
  WasmSfInfo{ok: Bool, has_loop: Bool, loop_hdr: U32}

def wasm_sf_edge(+k: U32, +t: U32, +st: WasmSfInfo) -> WasmSfInfo:
  WasmSfInfo{+ok, +hl, +lh} = st
  Bool.pick(WasmSfInfo, Bool.not(ok), st,
    Bool.pick(WasmSfInfo, U32.is_gt(t, k), st,
      Bool.pick(WasmSfInfo, Bool.and(hl, U32.is_ne(lh, t)),
        WasmSfInfo{False{}, hl, lh}, WasmSfInfo{True{}, True{}, t})))

def wasm_sf_arms(+k: U32, +bmap: RaVec<U32>, arms: List<&2, IrSwitchArm>, st: WasmSfInfo) -> WasmSfInfo:
  match arms:
    case Nil{}: st
    case Con{IrArm{_, tgt}, rest}: wasm_sf_arms(k, bmap, rest, wasm_sf_edge(k, wasm_blk_idx(bmap, tgt), st))

def wasm_sf_scan_term(+cur_fid: U32, +entry_idx: U32, +bmap: RaVec<U32>, +k: U32, term: IrTerm,
  +st: WasmSfInfo) -> WasmSfInfo:
  match term:
    case TJmp{tgt}: wasm_sf_edge(k, wasm_blk_idx(bmap, tgt), st)
    case TBr{_, thn, els}:
      wasm_sf_edge(k, wasm_blk_idx(bmap, els), wasm_sf_edge(k, wasm_blk_idx(bmap, thn), st))
    case TSwitch{_, arms, db}:
      wasm_sf_arms(k, bmap, arms, wasm_sf_edge(k, wasm_blk_idx(bmap, db), st))
    case TTailCall{fid, _}: Bool.pick(WasmSfInfo, U32.is_eq(fid, cur_fid), wasm_sf_edge(k, entry_idx, st), st)
    case _: st

def wasm_sf_scan(+cur_fid: U32, +entry_idx: U32, +bmap: RaVec<U32>, blks: List<&2, IrBlock>, +k: U32,
  st: WasmSfInfo) -> WasmSfInfo:
  match blks:
    case Nil{}: st
    case Con{IrBlock{_, _, term}, t}:
      wasm_sf_scan(cur_fid, entry_idx, bmap, t, U32.add(k, 1), wasm_sf_scan_term(cur_fid, entry_idx, bmap, k, term, st))

def wasm_sf_pre_arms(+lh: U32, +bmap: RaVec<U32>, arms: List<&2, IrSwitchArm>) -> Bool:
  match arms:
    case Nil{}: True{}
    case Con{IrArm{_, tgt}, rest}:
      Bool.and(U32.is_le(wasm_blk_idx(bmap, tgt), lh), wasm_sf_pre_arms(lh, bmap, rest))

def wasm_sf_pre_term(+lh: U32, +bmap: RaVec<U32>, term: IrTerm) -> Bool:
  match term:
    case TJmp{tgt}: U32.is_le(wasm_blk_idx(bmap, tgt), lh)
    case TBr{_, thn, els}:
      Bool.and(U32.is_le(wasm_blk_idx(bmap, thn), lh), U32.is_le(wasm_blk_idx(bmap, els), lh))
    case TSwitch{_, arms, db}:
      Bool.and(U32.is_le(wasm_blk_idx(bmap, db), lh), wasm_sf_pre_arms(lh, bmap, arms))
    case _: True{}

def wasm_sf_pre_ok(+lh: U32, +bmap: RaVec<U32>, blks: List<&2, IrBlock>, +k: U32) -> Bool:
  match blks:
    case Nil{}: True{}
    case Con{IrBlock{_, _, term}, t}:
      Bool.pick(Bool, U32.is_ge(k, lh), True{},
        Bool.and(wasm_sf_pre_term(lh, bmap, term), wasm_sf_pre_ok(lh, bmap, t, U32.add(k, 1))))

def wasm_sf_depth(+k: U32, +t: U32, +n_blks: U32, +lh: U32, +in_loop: Bool) -> U32:
  Bool.pick(U32, Bool.and(in_loop, U32.is_eq(t, lh)), U32.sub(U32.sub(n_blks, 1), k), U32.sub(U32.sub(t, k), 1))

def wasm_sf_cond_nz(+ctx: WasmFnCtx, +cond: U32, b: ByteBuf) -> ByteBuf:
  w_if(U32.is_eq(w_vkind(ctx, cond), 1), b,
    x => wi_lget(x, w_vloc(ctx, cond)),
    x => wi_u8(wi_i64c(w_get_i64(ctx, cond, x), 0), 82))

def wasm_sf_cond_z(+ctx: WasmFnCtx, +cond: U32, b: ByteBuf) -> ByteBuf:
  w_if(U32.is_eq(w_vkind(ctx, cond), 1), b,
    x => wi_u8(wi_lget(x, w_vloc(ctx, cond)), 69),
    x => wi_u8(w_get_i64(ctx, cond, x), 80))

def wasm_sf_sw_arms(+ctx: WasmFnCtx, arms: List<&2, IrSwitchArm>, +scrut: U32, +k: U32, +n_blks: U32, +lh: U32,
  +in_loop: Bool, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, _, _, _, blk_map, _, _, _, _, _, _, _, _} = ctx
  match arms:
    case Nil{}: b
    case Con{IrArm{+tag, tgt}, t}:
      +d = wasm_sf_depth(k, wasm_blk_idx(blk_map, tgt), n_blks, lh, in_loop)
      b1 = w_if(U32.is_eq(w_vkind(ctx, scrut), 1), b,
        x => wi_br_if(wi_u8(wi_i32c(wi_lget(x, w_vloc(ctx, scrut)), tag), 70), d),
        x => wi_br_if(wi_u8(wi_i64c(w_get_i64(ctx, scrut, x), tag), 81), d))
      wasm_sf_sw_arms(ctx, t, scrut, k, n_blks, lh, in_loop, b1)

def wasm_sf_jmp(+k: U32, +t: U32, +n_blks: U32, +lh: U32, +in_loop: Bool, b: ByteBuf) -> ByteBuf:
  w_if(U32.is_eq(t, U32.add(k, 1)), b, x => x, x => wi_br(x, wasm_sf_depth(k, t, n_blks, lh, in_loop)))

type WasmSelArm is Data:
  WasmSelArm{dst: U32, is_c: Bool, src: U32, join: U32}

def wasm_build_sel_map(blks: List<&2, IrBlock>, m: RaVec<Maybe<&2, WasmSelArm>>) -> RaVec<Maybe<&2, WasmSelArm>>:
  match blks:
    case Nil{}: m
    case Con{IrBlock{bid, Con{ICopy{d, s}, Nil{}}, TJmp{j}}, t}:
      wasm_build_sel_map(t, ra_vec_set(Maybe<&2, WasmSelArm>, 8n, bid, Some{WasmSelArm{d, False{}, s, j}}, m))
    case Con{IrBlock{bid, Con{IConst{d, v}, Nil{}}, TJmp{j}}, t}:
      wasm_build_sel_map(t, ra_vec_set(Maybe<&2, WasmSelArm>, 8n, bid, Some{WasmSelArm{d, True{}, v, j}}, m))
    case Con{_, t}: wasm_build_sel_map(t, m)

def w_sel_i32(+ctx: WasmFnCtx, is_c: Bool, +v: U32, b: ByteBuf) -> ByteBuf:
  w_if(is_c, b, x => wi_i32c(x, v), x => w_get_i32(ctx, v, x))

def w_sel_i64(+ctx: WasmFnCtx, is_c: Bool, +v: U32, b: ByteBuf) -> ByteBuf:
  w_if(is_c, b, x => wi_i64c(x, v), x => w_get_i64(ctx, v, x))

def wasm_emit_select(+ctx: WasmFnCtx, +dst: U32, +ct: Bool, +vt: U32, +ce: Bool, +ve: U32, +cond: U32,
  b: ByteBuf) -> ByteBuf:
  +k = w_vkind(ctx, dst)
  +l = w_vloc(ctx, dst)
  w_if(U32.is_eq(k, 1), b,
    x => wi_lset(wi_u8(wasm_sf_cond_nz(ctx, cond, w_sel_i32(ctx, ce, ve, w_sel_i32(ctx, ct, vt, x))), 27), l),
    x => w_if(U32.is_eq(k, 2), x,
      y => wi_lset(wi_u8(wasm_sf_cond_nz(ctx, cond, w_get_f32(ctx, ve, w_get_f32(ctx, vt, y))), 27), l),
      y => wi_lset(wi_u8(wasm_sf_cond_nz(ctx, cond, w_sel_i64(ctx, ce, ve, w_sel_i64(ctx, ct, vt, y))), 27), l)))

def wasm_emit_sf_br_fb(+ctx: WasmFnCtx, +k: U32, +lh: U32, +in_loop: Bool, +cond: U32, +ti: U32, +ei: U32,
  b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, _, _, _, _, +n_blks, _, _, _, _, _, _, _} = ctx
  +nxt = U32.add(k, 1)
  w_if(U32.is_eq(ti, nxt), b,
    x => wi_br_if(wasm_sf_cond_z(ctx, cond, x), wasm_sf_depth(k, ei, n_blks, lh, in_loop)),
    x => w_if(U32.is_eq(ei, nxt), x,
      y => wi_br_if(wasm_sf_cond_nz(ctx, cond, y), wasm_sf_depth(k, ti, n_blks, lh, in_loop)),
      y => wi_br(wi_br_if(wasm_sf_cond_nz(ctx, cond, y), wasm_sf_depth(k, ti, n_blks, lh, in_loop)),
        wasm_sf_depth(k, ei, n_blks, lh, in_loop))))

def wasm_emit_sf_br_m(+ctx: WasmFnCtx, +k: U32, +lh: U32, +in_loop: Bool, +cond: U32, +ti: U32, +ei: U32,
  mt: Maybe<&2, WasmSelArm>, me: Maybe<&2, WasmSelArm>, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, _, _, _, blk_map, +n_blks, _, _, _, _, _, _, _} = ctx
  match mt me:
    case Some{WasmSelArm{+dt, +ct, +vt, +jt}} Some{WasmSelArm{+de, +ce, +ve, +je}}:
      +ji = wasm_blk_idx(blk_map, jt)
      +c_ok = Bool.or(U32.is_ne(w_vkind(ctx, dt), 2), Bool.not(Bool.or(ct, ce)))
      +ok = Bool.and(Bool.and(c_ok, Bool.and(U32.is_eq(dt, de), U32.is_eq(jt, je))),
        Bool.and(Bool.and(U32.is_gt(ti, k), U32.is_gt(ei, k)),
          Bool.or(U32.is_gt(ji, k), Bool.and(in_loop, U32.is_eq(ji, lh)))))
      w_if(ok, b,
        x => wasm_sf_jmp(k, ji, n_blks, lh, in_loop, wasm_emit_select(ctx, dt, ct, vt, ce, ve, cond, x)),
        x => wasm_emit_sf_br_fb(ctx, k, lh, in_loop, cond, ti, ei, x))
    case _ _: wasm_emit_sf_br_fb(ctx, k, lh, in_loop, cond, ti, ei, b)

def wasm_emit_sf_br(+ctx: WasmFnCtx, +sel_map: RaVec<Maybe<&2, WasmSelArm>>, +k: U32, +lh: U32, +in_loop: Bool,
  +cond: U32, +thn: U32, +els: U32, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, _, _, _, blk_map, _, _, _, _, _, _, _, _} = ctx
  wasm_emit_sf_br_m(ctx, k, lh, in_loop, cond, wasm_blk_idx(blk_map, thn), wasm_blk_idx(blk_map, els),
    ra_vec_get(Maybe<&2, WasmSelArm>, 8n, None{}, thn, sel_map),
    ra_vec_get(Maybe<&2, WasmSelArm>, 8n, None{}, els, sel_map), b)

def wasm_emit_sf_term(+ctx: WasmFnCtx, +sel_map: RaVec<Maybe<&2, WasmSelArm>>, +k: U32, +lh: U32, +in_loop: Bool,
  term: IrTerm, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{+cur_fid, +arity, _, _, _, _, _, fn_map, blk_map, +n_blks, +entry_idx, _, _, _, _, _, _} = ctx
  match term:
    case TJmp{tgt}: wasm_sf_jmp(k, wasm_blk_idx(blk_map, tgt), n_blks, lh, in_loop, b)
    case TBr{cond, thn, els}: wasm_emit_sf_br(ctx, sel_map, k, lh, in_loop, cond, thn, els, b)
    case TSwitch{+scrut, arms, db}:
      b1 = wasm_sf_sw_arms(ctx, arms, scrut, k, n_blks, lh, in_loop, b)
      wasm_sf_jmp(k, wasm_blk_idx(blk_map, db), n_blks, lh, in_loop, b1)
    case TRet{val}: wi_u8(w_get_i64(ctx, val, b), 15)
    case TTailCall{+fid, +args}:
      w_if(U32.is_eq(fid, cur_fid), b,
        x => wi_br(wasm_emit_tc_sets_rev(ctx, b5k_list_rev(U32, args), U32.sub(arity, 1),
          wasm_emit_tc_args(ctx, args, 0, x)), wasm_sf_depth(k, entry_idx, n_blks, lh, in_loop)),
        x => wi_op1(wasm_emit_lgets(ctx, args, x), 18, wasm_fn_idx(fn_map, fid)))
    case TFail{code}: wi_u8(wi_call(wi_i32c(b, code), 3), 0)

def wasm_emit_open_blks(n: Nat, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+p: wasm_emit_open_blks(p, wi_block(b))

def wasm_emit_sf_blk(+ctx: WasmFnCtx, +sel_map: RaVec<Maybe<&2, WasmSelArm>>, +k: U32, +lh: U32, +in_loop: Bool,
  ops: List<&2, IrOp>, term: IrTerm, b: ByteBuf) -> ByteBuf:
  match term:
    case TRet{rv}: wasm_emit_ops_ret(ctx, ops, rv, b)
    case other: wasm_emit_sf_term(ctx, sel_map, k, lh, in_loop, other, wasm_emit_ops(ctx, ops, b))

def wasm_emit_sf_blks_go(blks: List<&2, IrBlock>, done: Bool, +ctx: WasmFnCtx, +sel_map: RaVec<Maybe<&2, WasmSelArm>>,
  +k: U32, +stop: U32, +lh: U32, +in_loop: Bool, +close_last: Bool, b: ByteBuf) -> ByteBuf:
  match blks done:
    case Nil{} _: b
    case _ True{}: b
    case Con{IrBlock{_, ops, term}, t} False{}:
      b1 = wasm_emit_sf_blk(ctx, sel_map, k, lh, in_loop, ops, term, b)
      +k1 = U32.add(k, 1)
      b2 = w_if(Bool.or(U32.is_lt(k1, stop), close_last), b1, y => wi_end(y), y => y)
      wasm_emit_sf_blks_go(t, U32.is_ge(k1, stop), ctx, sel_map, k1, stop, lh, in_loop, close_last, b2)

def wasm_emit_sf_blks(+ctx: WasmFnCtx, +sel_map: RaVec<Maybe<&2, WasmSelArm>>, blks: List<&2, IrBlock>, +k: U32,
  +stop: U32, +lh: U32, +in_loop: Bool, +close_last: Bool, b: ByteBuf) -> ByteBuf:
  wasm_emit_sf_blks_go(blks, U32.is_ge(k, stop), ctx, sel_map, k, stop, lh, in_loop, close_last, b)

def wasm_drop_blks(n: Nat, blks: List<&2, IrBlock>) -> List<&2, IrBlock>:
  match n blks:
    case 0n xs: xs
    case 1n+p Con{_, t}: wasm_drop_blks(p, t)
    case _ Nil{}: Nil{}

def wasm_emit_sf(+ctx: WasmFnCtx, +blks: List<&2, IrBlock>, +n_blks: U32, +has_loop: Bool, +lh: U32,
  b: ByteBuf) -> ByteBuf:
  +sel_map = wasm_build_sel_map(blks, RVEmpty{})
  w_if(has_loop, b,
    x => b1 = w_if(U32.is_gt(lh, 0), x,
        y => wasm_emit_sf_blks(ctx, sel_map, blks, 0, lh, lh, False{}, True{}, wasm_emit_open_blks(U32.to_nat(lh), y)),
        y => y);
      +lcnt = U32.sub(n_blks, lh);
      b2 = wasm_emit_open_blks(U32.to_nat(U32.sub(lcnt, 1)), wi_loop(b1));
      b3 = wasm_emit_sf_blks(ctx, sel_map, wasm_drop_blks(U32.to_nat(lh), blks), lh, n_blks, lh, True{}, False{}, b2);
      wi_end(wi_u8(wi_end(b3), 0)),
    x => b1 = wasm_emit_sf_blks(ctx, sel_map, blks, 0, n_blks, n_blks, False{}, False{},
        wasm_emit_open_blks(U32.to_nat(U32.sub(n_blks, 1)), x));
      wi_end(wi_u8(b1, 0)))

# --- Vreg Kind Inference & Invariant Array Hoisting ---

def wk_merge(+v: U32, +c: U32, +m: RaVec<U32>) -> RaVec<U32>:
  +cur = ra_vec_get(U32, 8n, 0, v, m)
  Bool.pick(RaVec<U32>, U32.is_zero(cur), ra_vec_set(U32, 8n, v, c, m),
    Bool.pick(RaVec<U32>, U32.is_eq(cur, c), m, ra_vec_set(U32, 8n, v, 3, m)))

def wk_set_def(+arity: U32, +v: U32, +c: U32, +m: RaVec<U32>) -> RaVec<U32>:
  Bool.pick(RaVec<U32>, U32.is_lt(v, arity), m, wk_merge(v, c, m))

def wk_set_defs(+arity: U32, ds: List<&2, U32>, +c: U32, m: RaVec<U32>) -> RaVec<U32>:
  match ds:
    case Nil{}: m
    case Con{d, t}: wk_set_defs(arity, t, c, wk_set_def(arity, d, c, m))

def wk_merge_list(vs: List<&2, U32>, +c: U32, m: RaVec<U32>) -> RaVec<U32>:
  match vs:
    case Nil{}: m
    case Con{v, t}: wk_merge_list(t, c, wk_merge(v, c, m))

def wk_scan_use_arr(+aop: U32, args: List<&2, U32>, +m: RaVec<U32>) -> RaVec<U32>:
  match args:
    case Con{+a, Con{+i, _}}:
      +is_ha = Bool.or(Bool.and(U32.is_ge(aop, 72), U32.is_le(aop, 74)),
        Bool.or(Bool.and(U32.is_ge(aop, 78), U32.is_le(aop, 81)),
          Bool.and(U32.is_ge(aop, 177), U32.is_le(aop, 185))))
      +is_nat = Bool.or(U32.is_eq(aop, 9), Bool.and(U32.is_ge(aop, 162), U32.is_le(aop, 170)))
      +is_fm = Bool.and(U32.is_ge(aop, 137), U32.is_le(aop, 156))
      Bool.pick(RaVec<U32>, is_ha, wk_merge(i, 1, wk_merge(a, 3, m)),
        Bool.pick(RaVec<U32>, is_nat, wk_merge(i, 3, wk_merge(a, 3, m)),
          Bool.pick(RaVec<U32>, is_fm, wk_merge(i, 2, wk_merge(a, 2, m)),
            Bool.pick(RaVec<U32>, U32.is_eq(aop, 71), wk_merge(a, 3, m), m))))
    case Con{+a, Nil{}}:
      +is_f = Bool.or(U32.is_eq(aop, 160), Bool.and(U32.is_ge(aop, 137), U32.is_le(aop, 156)))
      +is_h = Bool.or(U32.is_eq(aop, 8), Bool.or(U32.is_eq(aop, 75), Bool.or(U32.is_eq(aop, 76),
        Bool.or(U32.is_eq(aop, 161), Bool.or(U32.is_eq(aop, 165), Bool.or(U32.is_eq(aop, 186),
          Bool.or(U32.is_eq(aop, 208), Bool.or(U32.is_eq(aop, 209),
            Bool.or(U32.is_eq(aop, 218), U32.is_eq(aop, 219))))))))))
      Bool.pick(RaVec<U32>, is_f, wk_merge(a, 2, m), Bool.pick(RaVec<U32>, is_h, wk_merge(a, 3, m), m))
    case _: m

def wk_scan_use_op(op: IrOp, +m: RaVec<U32>) -> RaVec<U32>:
  match op:
    case IBin{_, +bop, +l, r}:
      +is_sh = Bool.or(U32.is_eq(bop, 8), U32.is_eq(bop, 9))
      +c = Bool.pick(U32, Bool.or(U32.is_le(bop, 9), U32.is_eq(bop, 16)), 1, Bool.pick(U32, U32.is_le(bop, 13), 2, 3))
      Bool.pick(RaVec<U32>, is_sh, wk_merge(l, 1, m), wk_merge(r, c, wk_merge(l, c, m)))
    case IUn{_, +uop, s}:
      +c = Bool.pick(U32, Bool.or(U32.is_le(uop, 1), U32.is_eq(uop, 4)), 1, 2)
      wk_merge(s, c, m)
    case ICmp{_, +cop, l, r}:
      Bool.pick(RaVec<U32>, U32.is_ge(cop, 6), wk_merge(r, 2, wk_merge(l, 2, m)), m)
    case IArrOp{_, aop, args}: wk_scan_use_arr(aop, args, m)
    case ITake{_, s}: wk_merge(s, 3, m)
    case ITag{_, s}: wk_merge(s, 3, m)
    case IKeep{_, s}: wk_merge(s, 3, m)
    case ISink{s}: wk_merge(s, 3, m)
    case ICtor{_, _, fs}: wk_merge_list(fs, 3, m)
    case ICallClosure{_, _, caps}: wk_merge_list(caps, 3, m)
    case IReuse{_, sl, _, fs}: wk_merge_list(fs, 3, wk_merge(sl, 3, m))
    case IApply{_, c, a}: wk_merge(a, 3, wk_merge(c, 3, m))
    case ILoad{_, b, _}: wk_merge(b, 3, m)
    case IStore{b, _, v}: wk_merge(v, 3, wk_merge(b, 3, m))
    case IMutField{o, _, v}: wk_merge(v, 3, wk_merge(o, 3, m))
    case _: m

def wk_scan_uses_ops(ops: List<&2, IrOp>, m: RaVec<U32>) -> RaVec<U32>:
  match ops:
    case Nil{}: m
    case Con{op, t}: wk_scan_uses_ops(t, wk_scan_use_op(op, m))

def wk_scan_uses_term(term: IrTerm, m: RaVec<U32>) -> RaVec<U32>:
  match term:
    case TSwitch{s, _, _}: wk_merge(s, 3, m)
    case _: m

def wk_scan_uses_blks(blks: List<&2, IrBlock>, m: RaVec<U32>) -> RaVec<U32>:
  match blks:
    case Nil{}: m
    case Con{IrBlock{_, ops, term}, t}: wk_scan_uses_blks(t, wk_scan_uses_term(term, wk_scan_uses_ops(ops, m)))

def wk_scan_def_arr(+aop: U32, ds: List<&2, U32>, +arity: U32, +uk: RaVec<U32>, m: RaVec<U32>) -> RaVec<U32>:
  match aop ds:
    case 75 Con{da, Con{dsz, _}}: wk_set_def(arity, dsz, 1, wk_set_def(arity, da, 3, m))
    case 167 Con{d, _}: wk_set_def(arity, d, 1, m)
    case 208 Con{d, _}: wk_set_def(arity, d, 1, m)
    case 209 Con{d, _}: wk_set_def(arity, d, 1, m)
    case 186 Con{d, _}: wk_set_def(arity, d, 2, m)
    case 72 Con{da, Con{+dv, _}}:
      +u = ra_vec_get(U32, 8n, 0, dv, uk)
      +dk = Bool.pick(U32, Bool.or(U32.is_eq(u, 1), U32.is_eq(u, 2)), u, 3)
      wk_set_def(arity, dv, dk, wk_set_def(arity, da, 3, m))
    case 78 Con{+dv, _}:
      +u = ra_vec_get(U32, 8n, 0, dv, uk)
      wk_set_def(arity, dv, Bool.pick(U32, Bool.or(U32.is_eq(u, 1), U32.is_eq(u, 2)), u, 3), m)
    case _ Con{d, _}:
      wk_set_def(arity, d, Bool.pick(U32, Bool.and(U32.is_ge(aop, 137), U32.is_le(aop, 156)), 2, 3), m)
    case _ _: wk_set_defs(arity, ds, 3, m)

def wk_scan_def_op(+arity: U32, +uk: RaVec<U32>, op: IrOp, +m: RaVec<U32>) -> RaVec<U32>:
  match op:
    case IConst{d, _}: wk_set_def(arity, d, 1, m)
    case IFlt{d, _}: wk_set_def(arity, d, 2, m)
    case ICopy{+d, +s}:
      +u = ra_vec_get(U32, 8n, 0, d, uk)
      +sk = ra_vec_get(U32, 8n, 0, s, m)
      +c = Bool.pick(U32, Bool.or(U32.is_eq(u, 1), U32.is_eq(u, 2)), u,
        Bool.pick(U32, Bool.and(U32.is_zero(u), Bool.or(U32.is_eq(sk, 1), U32.is_eq(sk, 2))), sk, 3))
      wk_set_def(arity, d, c, m)
    case IBin{d, +bop, _, _}:
      wk_set_def(arity, d, Bool.pick(U32, Bool.or(U32.is_le(bop, 9), U32.is_eq(bop, 16)), 1,
        Bool.pick(U32, U32.is_le(bop, 13), 2, 3)), m)
    case IUn{d, +uop, _}:
      wk_set_def(arity, d, Bool.pick(U32, Bool.and(U32.is_ge(uop, 2), U32.is_le(uop, 4)), 2, 1), m)
    case ICmp{d, _, _, _}: wk_set_def(arity, d, 1, m)
    case IArrOp{ds, aop, _}: wk_scan_def_arr(aop, ds, arity, uk, m)
    case o: wk_set_defs(arity, opt_op_dsts(o), 3, m)

def wk_seed_params(n: Nat, +p: U32, +uk: RaVec<U32>, +m: RaVec<U32>) -> RaVec<U32>:
  match n:
    case 0n: m
    case 1n+r:
      +u = ra_vec_get(U32, 8n, 0, p, uk)
      +ok = Bool.or(U32.is_eq(u, 1), U32.is_eq(u, 2))
      wk_seed_params(r, U32.add(p, 1), uk, Bool.pick(RaVec<U32>, ok, ra_vec_set(U32, 8n, p, u, m), m))

def wk_scan_defs_ops(+arity: U32, +uk: RaVec<U32>, ops: List<&2, IrOp>, m: RaVec<U32>) -> RaVec<U32>:
  match ops:
    case Nil{}: m
    case Con{op, t}: wk_scan_defs_ops(arity, uk, t, wk_scan_def_op(arity, uk, op, m))

def wk_scan_defs_blks(+arity: U32, +uk: RaVec<U32>, blks: List<&2, IrBlock>, m: RaVec<U32>) -> RaVec<U32>:
  match blks:
    case Nil{}: m
    case Con{IrBlock{_, ops, _}, t}: wk_scan_defs_blks(arity, uk, t, wk_scan_defs_ops(arity, uk, ops, m))

type WasmArrSt is Data:
  WasmArrSt{org: RaVec<U32>, used: RaVec<Bool>, bad: RaVec<Bool>}

def wa_init_org(n: Nat, +i: U32, m: RaVec<U32>) -> RaVec<U32>:
  match n:
    case 0n: m
    case 1n+p: wa_init_org(p, U32.add(i, 1), ra_vec_set(U32, 8n, i, U32.add(i, 1), m))

def wa_kill(+arity: U32, +d: U32, st: WasmArrSt) -> WasmArrSt:
  WasmArrSt{org, used, +bad} = st
  WasmArrSt{ra_vec_set(U32, 8n, d, 0, org), used,
    Bool.pick(RaVec<Bool>, U32.is_lt(d, arity), ra_vec_set(Bool, 8n, d, True{}, bad), bad)}

def wa_kills(+arity: U32, ds: List<&2, U32>, st: WasmArrSt) -> WasmArrSt:
  match ds:
    case Nil{}: st
    case Con{d, t}: wa_kills(arity, t, wa_kill(arity, d, st))

def wa_prop(+arity: U32, +d: U32, +so: U32, +st: WasmArrSt) -> WasmArrSt:
  WasmArrSt{+org, +used, +bad} = st
  +co = ra_vec_get(U32, 8n, 0, d, org)
  +no = Bool.pick(U32, Bool.or(U32.is_zero(co), U32.is_eq(co, so)), so, 0)
  Bool.pick(WasmArrSt, U32.is_lt(d, arity),
    Bool.pick(WasmArrSt, U32.is_eq(so, U32.add(d, 1)), st, WasmArrSt{org, used, ra_vec_set(Bool, 8n, d, True{}, bad)}),
    WasmArrSt{ra_vec_set(U32, 8n, d, no, org), used, bad})

def wa_scan_arr_k(is_ho: Bool, aop: U32, ds: List<&2, U32>, +arity: U32, ao: U32, st1: WasmArrSt) -> WasmArrSt:
  match is_ho aop ds:
    case True{} 78 Con{dv, _}: wa_kill(arity, dv, st1)
    case True{} _ Con{da, t}: wa_kills(arity, t, wa_prop(arity, da, ao, st1))
    case _ _ _: wa_kills(arity, ds, st1)

def wa_scan_op(+arity: U32, op: IrOp, +st: WasmArrSt) -> WasmArrSt:
  match op st:
    case ICopy{d, s} WasmArrSt{org, _, _}: wa_prop(arity, d, ra_vec_get(U32, 8n, 0, s, org), st)
    case IKeep{d, s} WasmArrSt{org, _, _}: wa_prop(arity, d, ra_vec_get(U32, 8n, 0, s, org), st)
    case IArrOp{ds, +aop, Con{a, _}} WasmArrSt{+org, used, bad}:
      +is_ho = Bool.or(Bool.and(U32.is_ge(aop, 72), U32.is_le(aop, 75)),
        Bool.and(U32.is_ge(aop, 78), U32.is_le(aop, 81)))
      +ao = ra_vec_get(U32, 8n, 0, a, org)
      st1 = Bool.pick(WasmArrSt, Bool.and(is_ho, U32.is_gt(ao, 0)),
        WasmArrSt{org, ra_vec_set(Bool, 8n, U32.sub(ao, 1), True{}, used), bad}, st)
      wa_scan_arr_k(is_ho, aop, ds, arity, ao, st1)
    case o _: wa_kills(arity, opt_op_dsts(o), st)

def wa_scan_ops(+arity: U32, ops: List<&2, IrOp>, st: WasmArrSt) -> WasmArrSt:
  match ops:
    case Nil{}: st
    case Con{op, t}: wa_scan_ops(arity, t, wa_scan_op(arity, op, st))

def wa_scan_tc(args: List<&2, U32>, +idx: U32, +org: RaVec<U32>, +bad: RaVec<Bool>) -> RaVec<Bool>:
  match args:
    case Nil{}: bad
    case Con{a, t}:
      +ok = U32.is_eq(ra_vec_get(U32, 8n, 0, a, org), U32.add(idx, 1))
      wa_scan_tc(t, U32.add(idx, 1), org, Bool.pick(RaVec<Bool>, ok, bad, ra_vec_set(Bool, 8n, idx, True{}, bad)))

def wa_scan_term(+cur_fid: U32, term: IrTerm, +st: WasmArrSt) -> WasmArrSt:
  match term st:
    case TTailCall{fid, args} WasmArrSt{+org, +used, +bad}:
      Bool.pick(WasmArrSt, U32.is_eq(fid, cur_fid),
        WasmArrSt{org, used, wa_scan_tc(args, 0, org, bad)}, WasmArrSt{org, used, bad})
    case _ _: st

def wa_scan_blks(+cur_fid: U32, +arity: U32, blks: List<&2, IrBlock>, st: WasmArrSt) -> WasmArrSt:
  match blks:
    case Nil{}: st
    case Con{IrBlock{_, ops, term}, t}:
      wa_scan_blks(cur_fid, arity, t, wa_scan_term(cur_fid, term, wa_scan_ops(arity, ops, st)))

type WasmLocAcc is Data:
  WasmLocAcc{n64: U32, n32: U32, nf32: U32, vloc: RaVec<U32>, arr_base: RaVec<U32>}

def wasm_count_kinds(n: Nat, +v: U32, +vk: RaVec<U32>, +c64: U32, +c32: U32, +cf32: U32) -> WasmLocAcc:
  match n:
    case 0n: WasmLocAcc{c64, c32, cf32, RVEmpty{}, RVEmpty{}}
    case 1n+p:
      +k = ra_vec_get(U32, 8n, 0, v, vk)
      wasm_count_kinds(p, U32.add(v, 1), vk,
        Bool.pick(U32, Bool.or(U32.is_zero(k), U32.is_eq(k, 3)), U32.add(c64, 1), c64),
        Bool.pick(U32, U32.is_eq(k, 1), U32.add(c32, 1), c32),
        Bool.pick(U32, U32.is_eq(k, 2), U32.add(cf32, 1), cf32))

# --- Liveness-Interval Wasm Local-Slot Packing ---

type WasmLoopRng is Data:
  WasmLoopRng{ls: U32, le: U32}

type WasmLiveSt is Data:
  WasmLiveSt{lo: RaVec<U32>, hi: RaVec<U32>, multi: RaVec<Bool>,
    ubd: RaVec<Bool>, defd: RaVec<Bool>, order: List<&2, U32>}

type WasmOpScan is Data:
  WasmOpScan{pos: U32, st: WasmLiveSt}

type WasmScanRes is Data:
  WasmScanRes{st: WasmLiveSt, loops: List<&2, WasmLoopRng>}

def wl_set_u32(c: Bool, v: U32, x: U32, m: RaVec<U32>) -> RaVec<U32>:
  match c:
    case True{}: ra_vec_set(U32, 8n, v, x, m)
    case False{}: m

def wl_set_true(c: Bool, v: U32, m: RaVec<Bool>) -> RaVec<Bool>:
  match c:
    case True{}: ra_vec_set(Bool, 8n, v, True{}, m)
    case False{}: m

def wl_cons_if(c: Bool, v: U32, xs: List<&2, U32>) -> List<&2, U32>:
  match c:
    case True{}: Con{v, xs}
    case False{}: xs

def wl_touch_in(+pos: U32, +is_def: Bool, +v: U32, st: WasmLiveSt) -> WasmLiveSt:
  WasmLiveSt{+lo, hi, multi, ubd, +defd, order} = st
  +old_lo = ra_vec_get(U32, 8n, 0, v, lo)
  +is_new = U32.is_zero(old_lo)
  +was_def = ra_vec_get(Bool, 8n, False{}, v, defd)
  +is_md = Bool.and(is_def, was_def)
  +is_ubd = Bool.and(Bool.not(is_def), Bool.not(was_def))
  WasmLiveSt{
    wl_set_u32(is_new, v, pos, lo),
    ra_vec_set(U32, 8n, v, pos, hi),
    wl_set_true(is_md, v, multi),
    wl_set_true(is_ubd, v, ubd),
    wl_set_true(is_def, v, defd),
    wl_cons_if(is_new, v, order)}

def wl_touch_c(skip: Bool, +pos: U32, +is_def: Bool, +v: U32, st: WasmLiveSt) -> WasmLiveSt:
  match skip:
    case True{}: st
    case False{}: wl_touch_in(pos, is_def, v, st)

def wl_touch(+arity: U32, +pos: U32, +is_def: Bool, +v: U32, st: WasmLiveSt) -> WasmLiveSt:
  wl_touch_c(U32.is_lt(v, arity), pos, is_def, v, st)

def wl_touch_list(+arity: U32, +pos: U32, +is_def: Bool, vs: List<&2, U32>, st: WasmLiveSt) -> WasmLiveSt:
  match vs:
    case Nil{}: st
    case Con{v, t}: wl_touch_list(arity, pos, is_def, t, wl_touch(arity, pos, is_def, v, st))

def wl_op_dsts(op: IrOp) -> List<&2, U32>:
  match op:
    case IKeep{+d, +s}: Bool.pick(List<&2, U32>, U32.is_eq(d, s), Nil{}, Con{d, Nil{}})
    case o: opt_op_dsts(o)

def wl_scan_ops(+arity: U32, ops: List<&2, IrOp>, +pos: U32, st: WasmLiveSt) -> WasmOpScan:
  match ops:
    case Nil{}: WasmOpScan{pos, st}
    case Con{+op, t}:
      st1 = wl_touch_list(arity, pos, False{}, opt_op_uses_list(op), st)
      st2 = wl_touch_list(arity, pos, True{}, wl_op_dsts(op), st1)
      wl_scan_ops(arity, t, U32.add(pos, 1), st2)

def wl_edge_c(is_back: Bool, +t: U32, +end_pos: U32, +bstart: RaVec<U32>,
  loops: List<&2, WasmLoopRng>) -> List<&2, WasmLoopRng>:
  match is_back:
    case False{}: loops
    case True{}: Con{WasmLoopRng{ra_vec_get(U32, 8n, 1, t, bstart), end_pos}, loops}

def wl_edge(+k: U32, +t: U32, +end_pos: U32, +bstart: RaVec<U32>,
  loops: List<&2, WasmLoopRng>) -> List<&2, WasmLoopRng>:
  wl_edge_c(U32.is_le(t, k), t, end_pos, bstart, loops)

def wl_sw_edges(+k: U32, +bmap: RaVec<U32>, +end_pos: U32, +bstart: RaVec<U32>,
  arms: List<&2, IrSwitchArm>, loops: List<&2, WasmLoopRng>) -> List<&2, WasmLoopRng>:
  match arms:
    case Nil{}: loops
    case Con{IrArm{_, tgt}, rest}:
      wl_sw_edges(k, bmap, end_pos, bstart, rest, wl_edge(k, wasm_blk_idx(bmap, tgt), end_pos, bstart, loops))

def wl_term_edges(+k: U32, +bmap: RaVec<U32>, +end_pos: U32, +bstart: RaVec<U32>,
  term: IrTerm, loops: List<&2, WasmLoopRng>) -> List<&2, WasmLoopRng>:
  match term:
    case TJmp{tgt}: wl_edge(k, wasm_blk_idx(bmap, tgt), end_pos, bstart, loops)
    case TBr{_, thn, els}:
      wl_edge(k, wasm_blk_idx(bmap, els), end_pos, bstart,
        wl_edge(k, wasm_blk_idx(bmap, thn), end_pos, bstart, loops))
    case TSwitch{_, arms, db}:
      wl_edge(k, wasm_blk_idx(bmap, db), end_pos, bstart,
        wl_sw_edges(k, bmap, end_pos, bstart, arms, loops))
    case _: loops

type WasmBlkStep is Data:
  WasmBlkStep{pos: U32, st: WasmLiveSt, bstart: RaVec<U32>, loops: List<&2, WasmLoopRng>}

def wl_scan_blk_k(+arity: U32, +bmap: RaVec<U32>, +k: U32, +term: IrTerm, +bs1: RaVec<U32>,
  loops: List<&2, WasmLoopRng>, res: WasmOpScan) -> WasmBlkStep:
  WasmOpScan{+pos1, st1} = res
  st2 = wl_touch_list(arity, pos1, False{}, opt_term_uses_list(term), st1)
  WasmBlkStep{U32.add(pos1, 1), st2, bs1, wl_term_edges(k, bmap, pos1, bs1, term, loops)}

def wl_scan_blks(+arity: U32, +bmap: RaVec<U32>, blks: List<&2, IrBlock>, +k: U32, step: WasmBlkStep) -> WasmScanRes:
  match blks step:
    case Nil{} WasmBlkStep{_, st, _, loops}: WasmScanRes{st, loops}
    case Con{IrBlock{_, ops, term}, t} WasmBlkStep{+pos, st, bstart, loops}:
      wl_scan_blks(arity, bmap, t, U32.add(k, 1),
        wl_scan_blk_k(arity, bmap, k, term, ra_vec_set(U32, 8n, k, pos, bstart), loops,
          wl_scan_ops(arity, ops, pos, st)))

type WasmVarSpan is Data:
  WasmVarSpan{hi: U32, pinned: Bool}

def wl_ext_loops(loops: List<&2, WasmLoopRng>, +vlo: U32, +vhi: U32, +risk: Bool, +pinned: Bool) -> WasmVarSpan:
  match loops:
    case Nil{}: WasmVarSpan{vhi, pinned}
    case Con{h, rest}:
      WasmLoopRng{+ls, +le} = h
      +ext = Bool.and(U32.is_lt(vlo, ls), U32.is_ge(vhi, ls))
      +pin = Bool.and(risk, Bool.and(U32.is_ge(vlo, ls), U32.is_le(vlo, le)))
      wl_ext_loops(rest, vlo, Bool.pick(U32, ext, U32.max(vhi, le), vhi), risk, Bool.or(pinned, pin))

type WasmSlot is Data:
  WasmSlot{id: U32, free_at: U32}

type WasmPool is Data:
  WasmPool{cnt: U32, slots: List<&2, WasmSlot>}

type WasmAllocRes is Data:
  WasmAllocRes{id: U32, pool: WasmPool}

def wl_rev_slots(xs: List<&2, WasmSlot>, acc: List<&2, WasmSlot>) -> List<&2, WasmSlot>:
  match xs:
    case Nil{}: acc
    case Con{h, t}: wl_rev_slots(t, Con{h, acc})

def wl_pool_find_go(t: List<&2, WasmSlot>, hit: Bool, +id: U32, +fa: U32, +vlo: U32, +vhi: U32, +cnt: U32,
  acc: List<&2, WasmSlot>) -> WasmAllocRes:
  match t hit:
    case _ True{}: WasmAllocRes{id, WasmPool{cnt, wl_rev_slots(acc, Con{WasmSlot{id, vhi}, t})}}
    case Nil{} False{}:
      WasmAllocRes{cnt, WasmPool{U32.add(cnt, 1), Con{WasmSlot{cnt, vhi}, Con{WasmSlot{id, fa}, acc}}}}
    case Con{WasmSlot{+id2, +fa2}, t2} False{}:
      wl_pool_find_go(t2, U32.is_lt(fa2, vlo), id2, fa2, vlo, vhi, cnt, Con{WasmSlot{id, fa}, acc})

def wl_pool_find(xs: List<&2, WasmSlot>, +vlo: U32, +vhi: U32, +cnt: U32, acc: List<&2, WasmSlot>) -> WasmAllocRes:
  match xs:
    case Nil{}: WasmAllocRes{cnt, WasmPool{U32.add(cnt, 1), Con{WasmSlot{cnt, vhi}, acc}}}
    case Con{h, t}:
      WasmSlot{+id, +fa} = h
      wl_pool_find_go(t, U32.is_lt(fa, vlo), id, fa, vlo, vhi, cnt, acc)

def wl_pool_alloc(+vlo: U32, +vhi: U32, pinned: Bool, pool: WasmPool) -> WasmAllocRes:
  match pinned pool:
    case True{} WasmPool{+cnt, slots}: WasmAllocRes{cnt, WasmPool{U32.add(cnt, 1), slots}}
    case False{} WasmPool{+cnt, slots}: wl_pool_find(slots, vlo, vhi, cnt, Nil{})

type WasmPackSt is Data:
  WasmPackSt{p64: WasmPool, p32: WasmPool, pf32: WasmPool, sidx: RaVec<U32>}

def wl_pack_one_k(k: U32, +v: U32, p64: WasmPool, p32: WasmPool, pf32: WasmPool, sidx: RaVec<U32>,
  ar: WasmAllocRes) -> WasmPackSt:
  match k ar:
    case 1 WasmAllocRes{id, np}: WasmPackSt{p64, np, pf32, ra_vec_set(U32, 8n, v, id, sidx)}
    case 2 WasmAllocRes{id, np}: WasmPackSt{p64, p32, np, ra_vec_set(U32, 8n, v, id, sidx)}
    case _ WasmAllocRes{id, np}: WasmPackSt{np, p32, pf32, ra_vec_set(U32, 8n, v, id, sidx)}

def wl_pack_one(+v: U32, k: U32, +vlo: U32, +vhi: U32, +pinned: Bool, ps: WasmPackSt) -> WasmPackSt:
  match k ps:
    case 1 WasmPackSt{p64, p32, pf32, sidx}:
      wl_pack_one_k(1, v, p64, WasmPool{0, Nil{}}, pf32, sidx, wl_pool_alloc(vlo, vhi, pinned, p32))
    case 2 WasmPackSt{p64, p32, pf32, sidx}:
      wl_pack_one_k(2, v, p64, p32, WasmPool{0, Nil{}}, sidx, wl_pool_alloc(vlo, vhi, pinned, pf32))
    case _ WasmPackSt{p64, p32, pf32, sidx}:
      wl_pack_one_k(0, v, WasmPool{0, Nil{}}, p32, pf32, sidx, wl_pool_alloc(vlo, vhi, pinned, p64))

def wl_pack_v_k2(+v: U32, +vk: RaVec<U32>, +vlo: U32, ps: WasmPackSt, sp2: WasmVarSpan) -> WasmPackSt:
  WasmVarSpan{vhi2, pin2} = sp2
  wl_pack_one(v, ra_vec_get(U32, 8n, 0, v, vk), vlo, vhi2, pin2, ps)

def wl_pack_v_k1(+v: U32, +vk: RaVec<U32>, +loops: List<&2, WasmLoopRng>, +vlo: U32, +risk: Bool, ps: WasmPackSt,
  sp1: WasmVarSpan) -> WasmPackSt:
  WasmVarSpan{vhi1, pin1} = sp1
  wl_pack_v_k2(v, vk, vlo, ps, wl_ext_loops(loops, vlo, vhi1, risk, pin1))

def wl_pack_go(ord: List<&2, U32>, +vk: RaVec<U32>, +lo: RaVec<U32>, +hi: RaVec<U32>,
  +multi: RaVec<Bool>, +ubd: RaVec<Bool>, +loops: List<&2, WasmLoopRng>, ps: WasmPackSt) -> WasmPackSt:
  match ord:
    case Nil{}: ps
    case Con{+v, t}:
      +vlo = ra_vec_get(U32, 8n, 0, v, lo)
      +vhi0 = ra_vec_get(U32, 8n, vlo, v, hi)
      +risk = Bool.or(ra_vec_get(Bool, 8n, False{}, v, multi), ra_vec_get(Bool, 8n, False{}, v, ubd))
      wl_pack_go(t, vk, lo, hi, multi, ubd, loops,
        wl_pack_v_k1(v, vk, loops, vlo, risk, ps, wl_ext_loops(loops, vlo, vhi0, risk, False{})))

def wasm_pack_vlocs_k2(ps: WasmPackSt) -> WasmLocAcc:
  WasmPackSt{WasmPool{c64, _}, WasmPool{c32, _}, WasmPool{cf32, _}, sidx} = ps
  WasmLocAcc{c64, c32, cf32, sidx, RVEmpty{}}

def wasm_pack_vlocs_k1(+vk: RaVec<U32>, sr: WasmScanRes) -> WasmLocAcc:
  WasmScanRes{WasmLiveSt{lo, hi, multi, ubd, _, ord_rev}, loops} = sr
  wasm_pack_vlocs_k2(wl_pack_go(b5k_list_rev(U32, ord_rev), vk, lo, hi, multi, ubd, loops,
    WasmPackSt{WasmPool{0, Nil{}}, WasmPool{0, Nil{}}, WasmPool{0, Nil{}}, RVEmpty{}}))

def wasm_pack_vlocs(+arity: U32, +bmap: RaVec<U32>, blks: List<&2, IrBlock>, +vk: RaVec<U32>) -> WasmLocAcc:
  wasm_pack_vlocs_k1(vk, wl_scan_blks(arity, bmap, blks, 0,
    WasmBlkStep{1, WasmLiveSt{RVEmpty{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, Nil{}}, RVEmpty{}, Nil{}}))

def wasm_apply_vlocs(n: Nat, +v: U32, +vk: RaVec<U32>, +sidx: RaVec<U32>, +b64: U32, +b32: U32, +bf32: U32,
  vl: RaVec<U32>) -> RaVec<U32>:
  match n:
    case 0n: vl
    case 1n+p:
      +k = ra_vec_get(U32, 8n, 0, v, vk)
      +s = ra_vec_get(U32, 8n, 0, v, sidx)
      +loc = Bool.pick(U32, U32.is_eq(k, 1), U32.add(b32, s),
        Bool.pick(U32, U32.is_eq(k, 2), U32.add(bf32, s), U32.add(b64, s)))
      wasm_apply_vlocs(p, U32.add(v, 1), vk, sidx, b64, b32, bf32, ra_vec_set(U32, 8n, v, loc, vl))

def wasm_assign_vlocs(n: Nat, +v: U32, +vk: RaVec<U32>, +i64: U32, +i32: U32, +if32: U32,
  vl: RaVec<U32>) -> RaVec<U32>:
  match n:
    case 0n: vl
    case 1n+p:
      +k = ra_vec_get(U32, 8n, 0, v, vk)
      +is32 = U32.is_eq(k, 1)
      +isf = U32.is_eq(k, 2)
      +loc = Bool.pick(U32, is32, i32, Bool.pick(U32, isf, if32, i64))
      wasm_assign_vlocs(p, U32.add(v, 1), vk,
        Bool.pick(U32, Bool.or(is32, isf), i64, U32.add(i64, 1)),
        Bool.pick(U32, is32, U32.add(i32, 1), i32),
        Bool.pick(U32, isf, U32.add(if32, 1), if32),
        ra_vec_set(U32, 8n, v, loc, vl))

def wasm_assign_arr_locs(n: Nat, +p: U32, +used: RaVec<Bool>, +bad: RaVec<Bool>, +nxt: U32,
  +ab: RaVec<U32>) -> WasmLocAcc:
  match n:
    case 0n: WasmLocAcc{0, nxt, 0, RVEmpty{}, ab}
    case 1n+r:
      +inv = Bool.and(ra_vec_get(Bool, 8n, False{}, p, used), Bool.not(ra_vec_get(Bool, 8n, False{}, p, bad)))
      wasm_assign_arr_locs(r, U32.add(p, 1), used, bad, Bool.pick(U32, inv, U32.add(nxt, 2), nxt),
        Bool.pick(RaVec<U32>, inv, ra_vec_set(U32, 8n, p, nxt, ab), ab))

def wasm_emit_arr_inits(n: Nat, +p: U32, +ab: RaVec<U32>, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+r:
      +bl = ra_vec_get(U32, 8n, 0, p, ab)
      b1 = w_if(U32.is_gt(bl, 0), b,
        x => b_base = wi_lset(wi_u8(wi_i32c(wi_u8(wi_lget(x, p), 167), 3), 116), bl);
          wi_lset(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(wi_i32c(b_base, 1), p), 40), 136),
            167), 31), 113), 116), 1), 107), U32.add(bl, 1)),
        x => x)
      wasm_emit_arr_inits(r, U32.add(p, 1), ab, b1)

type WasmRpoSt is Data:
  WasmRpoSt{seen: RaVec<Bool>, order: List<&2, IrBlock>}

def wasm_rpo_index(blks: List<&2, IrBlock>, m: RaVec<Maybe<&2, IrBlock>>) -> RaVec<Maybe<&2, IrBlock>>:
  match blks:
    case Nil{}: m
    case Con{IrBlock{+bid, ops, term}, t}:
      wasm_rpo_index(t, ra_vec_set(Maybe<&2, IrBlock>, 8n, bid, Some{IrBlock{bid, ops, term}}, m))

def wasm_rev_u32_app(xs: List<&2, U32>, acc: List<&2, U32>) -> List<&2, U32>:
  match xs:
    case Nil{}: acc
    case Con{h, t}: wasm_rev_u32_app(t, Con{h, acc})

def wasm_rpo_sw_succs_rev(arms: List<&2, IrSwitchArm>, acc: List<&2, U32>) -> List<&2, U32>:
  match arms:
    case Nil{}: acc
    case Con{IrArm{_, tgt}, t}: wasm_rpo_sw_succs_rev(t, Con{tgt, acc})

def wasm_rpo_sw_succs(arms: List<&2, IrSwitchArm>, acc: List<&2, U32>) -> List<&2, U32>:
  wasm_rev_u32_app(wasm_rpo_sw_succs_rev(arms, Nil{}), acc)

def wasm_rpo_succs(flip_br: Bool, term: IrTerm) -> List<&2, U32>:
  match term:
    case TJmp{tgt}: Con{tgt, Nil{}}
    case TBr{_, +thn, +els}:
      Bool.pick(List<&2, U32>, flip_br, Con{els, Con{thn, Nil{}}}, Con{thn, Con{els, Nil{}}})
    case TSwitch{_, arms, db}: wasm_rpo_sw_succs(arms, Con{db, Nil{}})
    case _: Nil{}

type WasmRpoStep is Data:
  WasmRpoStep{work: List<&2, U32>, st: WasmRpoSt}

def wasm_rpo_step(is_fin: Bool, flip_br: Bool, mb: Maybe<&2, IrBlock>, +rbid: U32, +rest: List<&2, U32>,
  +st: WasmRpoSt) -> WasmRpoStep:
  match is_fin mb st:
    case True{} Some{blk} WasmRpoSt{seen, order}: WasmRpoStep{rest, WasmRpoSt{seen, Con{blk, order}}}
    case False{} Some{IrBlock{_, _, term}} WasmRpoSt{+seen, order}:
      +alr = ra_vec_get(Bool, 8n, False{}, rbid, seen)
      WasmRpoStep{
        Bool.pick(List<&2, U32>, alr, rest,
          b5k_list_app(U32, wasm_rpo_succs(flip_br, term), Con{U32.add(rbid, 2147483648), rest})),
        Bool.pick(WasmRpoSt, alr, st, WasmRpoSt{ra_vec_set(Bool, 8n, rbid, True{}, seen), order})}
    case _ None{} _: WasmRpoStep{rest, st}

def wasm_rpo_go(fuel: Nat, +flip_br: Bool, +bmap: RaVec<Maybe<&2, IrBlock>>, rs: WasmRpoStep) -> WasmRpoSt:
  match fuel rs:
    case 0n WasmRpoStep{_, st}: st
    case _ WasmRpoStep{Nil{}, st}: st
    case 1n+p WasmRpoStep{Con{+bid, rest}, st}:
      +is_fin = U32.is_ge(bid, 2147483648)
      +rbid = Bool.pick(U32, is_fin, U32.sub(bid, 2147483648), bid)
      wasm_rpo_go(p, flip_br, bmap,
        wasm_rpo_step(is_fin, flip_br, ra_vec_get(Maybe<&2, IrBlock>, 8n, None{}, rbid, bmap), rbid, rest, st))

def wasm_rpo_fin(+blks: List<&2, IrBlock>, st: WasmRpoSt) -> List<&2, IrBlock>:
  WasmRpoSt{_, +ord} = st
  Bool.pick(List<&2, IrBlock>, U32.is_zero(b5k_list_len(IrBlock, ord)), blks, ord)

def wasm_rpo_blks(+blks: List<&2, IrBlock>) -> List<&2, IrBlock>:
  +n = b5k_list_len(IrBlock, blks)
  +bm = wasm_rpo_index(blks, RVEmpty{})
  +fuel = U32.to_nat(U32.add(U32.mul(n, 4), 8))
  wasm_rpo_fin(blks, wasm_rpo_go(fuel, U32.is_gt(n, 16), bm,
    WasmRpoStep{Con{0, Nil{}}, WasmRpoSt{RVEmpty{}, Nil{}}}))

def wasm_build_bmap(blks: List<&2, IrBlock>, +idx: U32, m: RaVec<U32>) -> RaVec<U32>:
  match blks:
    case Nil{}: m
    case Con{IrBlock{bid, _, _}, t}: wasm_build_bmap(t, U32.add(idx, 1), ra_vec_set(U32, 8n, bid, idx, m))

def wasm_emit_br_tbl_idx(n: Nat, +i: U32, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+p: wasm_emit_br_tbl_idx(p, U32.add(i, 1), wasm_uleb(b, i))

def wasm_emit_fb_blk(+ctx: WasmFnCtx, +br_d: U32, ops: List<&2, IrOp>, term: IrTerm, b: ByteBuf) -> ByteBuf:
  match term:
    case TRet{rv}: wasm_emit_ops_ret(ctx, ops, rv, b)
    case other: wasm_emit_term(ctx, br_d, other, wasm_emit_ops(ctx, ops, b))

def wasm_emit_blk_bodies(blks: List<&2, IrBlock>, +ctx: WasmFnCtx, +k: U32, +n_blks: U32, b: ByteBuf) -> ByteBuf:
  match blks:
    case Nil{}: b
    case Con{IrBlock{_, ops, term}, t}:
      +br_d = U32.sub(U32.sub(n_blks, 1), k)
      b1 = wasm_emit_fb_blk(ctx, br_d, ops, term, wi_end(b))
      wasm_emit_blk_bodies(t, ctx, U32.add(k, 1), n_blks, b1)

def wasm_emit_locals_hdr(+c64: U32, +c32: U32, +cf32: U32, +cv128: U32) -> ByteBuf:
  +ng = U32.add(U32.add(Bool.to_u32(U32.is_gt(c64, 0)), Bool.to_u32(U32.is_gt(c32, 0))),
    U32.add(Bool.to_u32(U32.is_gt(cf32, 0)), Bool.to_u32(U32.is_gt(cv128, 0))))
  b0 = bb_emit_u8(bb_new(), ng)
  b1 = w_if(U32.is_gt(c64, 0), b0, x => bb_emit_u8(wasm_uleb(x, c64), 126), x => x)
  b2 = w_if(U32.is_gt(c32, 0), b1, x => bb_emit_u8(wasm_uleb(x, c32), 127), x => x)
  b3 = w_if(U32.is_gt(cf32, 0), b2, x => bb_emit_u8(wasm_uleb(x, cf32), 125), x => x)
  w_if(U32.is_gt(cv128, 0), b3, x => bb_emit_u8(wasm_uleb(x, cv128), 123), x => x)

def wasm_assign_plocs(n: Nat, +p: U32, +vk: RaVec<U32>, +i32: U32, +if32: U32, vl: RaVec<U32>) -> RaVec<U32>:
  match n:
    case 0n: vl
    case 1n+r:
      +k = ra_vec_get(U32, 8n, 0, p, vk)
      +is32 = U32.is_eq(k, 1)
      +isf = U32.is_eq(k, 2)
      +loc = Bool.pick(U32, is32, i32, Bool.pick(U32, isf, if32, p))
      wasm_assign_plocs(r, U32.add(p, 1), vk,
        Bool.pick(U32, is32, U32.add(i32, 1), i32),
        Bool.pick(U32, isf, U32.add(if32, 1), if32),
        ra_vec_set(U32, 8n, p, loc, vl))

def wasm_emit_param_unbox(n: Nat, +p: U32, +vk: RaVec<U32>, +vl: RaVec<U32>, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+r:
      +k = ra_vec_get(U32, 8n, 0, p, vk)
      +l = ra_vec_get(U32, 8n, p, p, vl)
      b1 = w_if(U32.is_eq(k, 1), b,
        x => wi_lset(wi_u8(wi_lget(x, p), 167), l),
        x => w_if(U32.is_eq(k, 2), x,
          y => wi_lset(wi_u8(wi_u8(wi_lget(y, p), 167), 190), l),
          y => y))
      wasm_emit_param_unbox(r, U32.add(p, 1), vk, vl, b1)

# --- Wasm SIMD128 (f32x4) 4-Wide SPMD Loop Vectorizer ---

type V4LoopInfo is Data:
  V4LoopInfo{fid: U32, wfn: U32, arity: U32, nr: U32, body_ops: List<&2, IrOp>, fargs: List<&2, U32>}

type V4ScanRes is Data:
  V4ScanRes{v4_map: RaVec<U32>, helpers: List<&2, V4LoopInfo>, next_wfn: U32}

type V4HdrSt is Data:
  V4HdrSt{is_z: RaVec<Bool>, eq_r: U32, ne_r: U32}

def v4_hdr_ops(ops: List<&2, IrOp>, +st: V4HdrSt) -> V4HdrSt:
  match ops st:
    case Nil{} _: st
    case Con{IConst{d, v}, t} V4HdrSt{+iz, +eqr, +ner}:
      v4_hdr_ops(t, V4HdrSt{Bool.pick(RaVec<Bool>, U32.is_zero(v), ra_vec_set(Bool, 8n, d, True{}, iz), iz), eqr, ner})
    case Con{ICmp{+d, +cop, +l, +r}, t} V4HdrSt{+iz, +eqr, +ner}:
      +lz = Bool.and(U32.is_zero(l), ra_vec_get(Bool, 8n, False{}, r, iz))
      +rz = Bool.and(U32.is_zero(r), ra_vec_get(Bool, 8n, False{}, l, iz))
      +hit = Bool.or(lz, rz)
      +neq = Bool.pick(U32, Bool.and(hit, U32.is_zero(cop)), U32.add(d, 1), eqr)
      +nne = Bool.pick(U32, Bool.and(hit, Bool.or(U32.is_eq(cop, 1), Bool.and(lz, U32.is_eq(cop, 4)))),
        U32.add(d, 1), ner)
      v4_hdr_ops(t, V4HdrSt{iz, neq, nne})
    case Con{_, t} _: v4_hdr_ops(t, st)

def v4_check_hdr_k(+bmap: RaVec<U32>, +cond: U32, thn: U32, els: U32, hs: V4HdrSt) -> Bool:
  V4HdrSt{_, +eqr, +ner} = hs
  +c1 = U32.add(cond, 1)
  Bool.or(Bool.and(U32.is_eq(eqr, c1), U32.is_eq(wasm_blk_idx(bmap, els), 1)),
    Bool.and(U32.is_eq(ner, c1), U32.is_eq(wasm_blk_idx(bmap, thn), 1)))

def v4_check_hdr(+bmap: RaVec<U32>, blks: List<&2, IrBlock>) -> Bool:
  match blks:
    case Con{IrBlock{_, ops, TBr{cond, thn, els}}, _}:
      v4_check_hdr_k(bmap, cond, thn, els, v4_hdr_ops(ops, V4HdrSt{RVEmpty{}, 0, 0}))
    case _: False{}

def v4_all_f32_params(n: Nat, +p: U32, +vk: RaVec<U32>) -> Bool:
  match n:
    case 0n: True{}
    case 1n+r: Bool.and(U32.is_eq(ra_vec_get(U32, 8n, 0, p, vk), 2), v4_all_f32_params(r, U32.add(p, 1), vk))

type V4BodySt is Data:
  V4BodySt{ok: Bool, has_c: RaVec<Bool>, cvals: RaVec<U32>, dec_r: U32, fops: U32}

def v4_check_body_ops(ops: List<&2, IrOp>, +st: V4BodySt) -> V4BodySt:
  match ops st:
    case Nil{} _: st
    case _ V4BodySt{False{}, _, _, _, _}: st
    case Con{IConst{+d, +v}, t} V4BodySt{True{}, +hc, +cv, +dr, +fo}:
      v4_check_body_ops(t, V4BodySt{True{}, ra_vec_set(Bool, 8n, d, True{}, hc), ra_vec_set(U32, 8n, d, v, cv), dr, fo})
    case Con{IFlt{_, _}, t} V4BodySt{True{}, _, _, _, _}: v4_check_body_ops(t, st)
    case Con{ICopy{_, s}, t} V4BodySt{True{}, +hc, +cv, +dr, +fo}:
      v4_check_body_ops(t, V4BodySt{U32.is_ne(s, 0), hc, cv, dr, fo})
    case Con{IKeep{_, _}, t} V4BodySt{True{}, _, _, _, _}: v4_check_body_ops(t, st)
    case Con{ISink{_}, t} V4BodySt{True{}, _, _, _, _}: v4_check_body_ops(t, st)
    case Con{IBin{+d, +bop, +l, +r}, t} V4BodySt{True{}, +hc, +cv, +dr, +fo}:
      +is_f = Bool.and(U32.is_ge(bop, 10), U32.is_le(bop, 13))
      +is_dec = Bool.and(Bool.or(U32.is_eq(bop, 15), U32.is_eq(bop, 1)),
        Bool.and(U32.is_zero(l), Bool.and(ra_vec_get(Bool, 8n, False{}, r, hc),
          U32.is_eq(ra_vec_get(U32, 8n, 0, r, cv), 1))))
      v4_check_body_ops(t, V4BodySt{Bool.or(is_f, is_dec), hc, cv, Bool.pick(U32, is_dec, U32.add(d, 1), dr),
        Bool.pick(U32, is_f, U32.add(fo, 1), fo)})
    case Con{IUn{_, +uop, +s}, t} V4BodySt{True{}, +hc, +cv, +dr, +fo}:
      +uok = Bool.or(Bool.or(U32.is_eq(uop, 2), U32.is_eq(uop, 3)),
        Bool.and(U32.is_eq(uop, 4), ra_vec_get(Bool, 8n, False{}, s, hc)))
      v4_check_body_ops(t, V4BodySt{uok, hc, cv, dr, U32.add(fo, 1)})
    case Con{IArrOp{_, +aop, _}, t} V4BodySt{True{}, +hc, +cv, +dr, +fo}:
      v4_check_body_ops(t, V4BodySt{Bool.and(U32.is_ge(aop, 150), U32.is_le(aop, 153)), hc, cv, dr, U32.add(fo, 1)})
    case Con{_, _} V4BodySt{True{}, +hc, +cv, +dr, +fo}: V4BodySt{False{}, hc, cv, dr, fo}

def v4_no_calls_ops(ops: List<&2, IrOp>) -> Bool:
  match ops:
    case Nil{}: True{}
    case Con{ICallDirect{_, _, _}, _}: False{}
    case Con{IApply{_, _, _}, _}: False{}
    case Con{_, t}: v4_no_calls_ops(t)

def v4_term_no_call(term: IrTerm) -> Bool:
  match term:
    case TTailCall{_, _}: False{}
    case _: True{}

def v4_no_calls_blks(blks: List<&2, IrBlock>) -> Bool:
  match blks:
    case Nil{}: True{}
    case Con{IrBlock{_, ops, term}, t}:
      Bool.and(Bool.and(v4_term_no_call(term), v4_no_calls_ops(ops)), v4_no_calls_blks(t))

def v4_try_f32_body_k(+fid: U32, +arity: U32, +nr: U32, +next_wfn: U32, +bops: List<&2, IrOp>, +tfid: U32,
  +cnt_n: U32, +fargs: List<&2, U32>, rest: List<&2, IrBlock>, bs: V4BodySt) -> Maybe<&2, V4LoopInfo>:
  V4BodySt{+bok, _, _, +dr, +fo} = bs
  +all_ok = Bool.and(Bool.and(bok, U32.is_eq(tfid, fid)),
    Bool.and(Bool.and(U32.is_eq(dr, U32.add(cnt_n, 1)), U32.is_eq(b5k_u32_list_len(fargs), U32.sub(arity, 1))),
      Bool.and(U32.is_ge(fo, 4), v4_no_calls_blks(rest))))
  Bool.pick(Maybe<&2, V4LoopInfo>, all_ok, Some{V4LoopInfo{fid, next_wfn, arity, nr, bops, fargs}}, None{})

def v4_try_f32_body(+fid: U32, +arity: U32, +nr: U32, +next_wfn: U32, blks: List<&2, IrBlock>) -> Maybe<&2, V4LoopInfo>:
  match blks:
    case Con{_, Con{IrBlock{_, +bops, TTailCall{tfid, Con{cnt_n, fargs}}}, rest}}:
      v4_try_f32_body_k(fid, arity, nr, next_wfn, bops, tfid, cnt_n, fargs, rest,
        v4_check_body_ops(bops, V4BodySt{True{}, RVEmpty{}, RVEmpty{}, 0, 0}))
    case _: None{}

def v4_try_f32_loop_s(+fid: U32, +arity: U32, +nregs: U32, +next_wfn: U32, +blks: List<&2, IrBlock>, +n_blks: U32,
  +bmap: RaVec<U32>, +entry_idx: U32, sfi: WasmSfInfo) -> Maybe<&2, V4LoopInfo>:
  WasmSfInfo{+sf_ok0, +has_loop, +lh} = sfi
  +sf_ok = Bool.and(Bool.and(sf_ok0, U32.is_zero(entry_idx)), Bool.and(has_loop, U32.is_zero(lh)))
  +uk = wk_scan_uses_blks(blks, RVEmpty{})
  +vk = wk_scan_defs_blks(arity, uk, blks, wk_seed_params(U32.to_nat(arity), 0, uk, RVEmpty{}))
  +pre_ok = Bool.and(Bool.and(sf_ok, U32.is_ge(n_blks, 3)),
    Bool.and(v4_check_hdr(bmap, blks), v4_all_f32_params(U32.to_nat(U32.sub(arity, 1)), 1, vk)))
  opt_if(Maybe<&2, V4LoopInfo>, pre_ok, _ => v4_try_f32_body(fid, arity, U32.max(arity, nregs), next_wfn, blks),
    _ => None{})

def v4_try_f32_loop_k(+fid: U32, +arity: U32, +nregs: U32, +next_wfn: U32, blks0: List<&2, IrBlock>) -> Maybe<&2,
  V4LoopInfo>:
  +blks = wasm_rpo_blks(blks0)
  +n_blks = b5k_list_len(IrBlock, blks)
  +bmap = wasm_build_bmap(blks, 0, RVEmpty{})
  +entry_idx = wasm_blk_idx(bmap, 0)
  v4_try_f32_loop_s(fid, arity, nregs, next_wfn, blks, n_blks, bmap, entry_idx,
    wasm_sf_scan(fid, entry_idx, bmap, blks, 0, WasmSfInfo{True{}, False{}, 0}))

def v4_try_f32_loop(f: IrFn, +next_wfn: U32) -> Maybe<&2, V4LoopInfo>:
  IrFn{+fid, _, +arity, +nregs, _, _, _, blks0} = f
  +ar_ok = Bool.and(U32.is_ge(arity, 2), U32.is_le(arity, 32))
  opt_if(Maybe<&2, V4LoopInfo>, ar_ok, _ => v4_try_f32_loop_k(fid, arity, nregs, next_wfn, blks0), _ => None{})

def v4_scan_step(m: Maybe<&2, V4LoopInfo>, vm: RaVec<U32>, hs: List<&2, V4LoopInfo>, +nw: U32) -> V4ScanRes:
  match m:
    case None{}: V4ScanRes{vm, hs, nw}
    case Some{V4LoopInfo{+fid, +wfn, ar, nr, bops, fargs}}:
      V4ScanRes{ra_vec_set(U32, 9n, fid, wfn, vm),
        Con{V4LoopInfo{fid, wfn, ar, nr, bops, fargs}, hs}, U32.add(nw, 1)}

def v4_scan_fns(fns: List<&2, IrFn>, st: V4ScanRes) -> V4ScanRes:
  match fns st:
    case Nil{} V4ScanRes{vm, hs, nw}: V4ScanRes{vm, b5k_list_rev(V4LoopInfo, hs), nw}
    case Con{f, t} V4ScanRes{vm, hs, +nw}: v4_scan_fns(t, v4_scan_step(v4_try_f32_loop(f, nw), vm, hs, nw))

def v4_emit_loads(n: Nat, +p: U32, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+r:
      b1 = wi_lset(wi_v128_load(wi_lget(b, 1), U32.mul(U32.sub(p, 1), 16)), U32.add(p, 2))
      v4_emit_loads(r, U32.add(p, 1), b1)

def v4_emit_stores(n: Nat, +p: U32, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+r:
      b1 = wi_v128_store(wi_lget(wi_lget(b, 1), U32.add(p, 2)), U32.mul(U32.sub(p, 1), 16))
      v4_emit_stores(r, U32.add(p, 1), b1)

def v4_emit_iun(d: U32, uop: U32, s: U32, +cv: RaVec<U32>, +vb: U32, b: ByteBuf) -> ByteBuf:
  match uop:
    case 2: wi_lset(wi_vop(wi_lget(b, U32.add(s, vb)), 225), U32.add(d, vb))
    case 3: wi_lset(wi_vop(wi_lget(b, U32.add(s, vb)), 227), U32.add(d, vb))
    case _: wi_lset(wi_vop(wi_u8(wi_i32c(b, ra_vec_get(U32, 8n, 0, s, cv)), 179), 19), U32.add(d, vb))

def v4_emit_body_ops(ops: List<&2, IrOp>, +cv: RaVec<U32>, +vb: U32, b: ByteBuf) -> ByteBuf:
  match ops:
    case Nil{}: b
    case Con{IConst{d, v}, t}: v4_emit_body_ops(t, ra_vec_set(U32, 8n, d, v, cv), vb, b)
    case Con{IFlt{d, bits}, t}:
      v4_emit_body_ops(t, cv, vb, wi_lset(wi_vop(wi_f32c(b, bits), 19), U32.add(d, vb)))
    case Con{ICopy{d, s}, t}:
      v4_emit_body_ops(t, cv, vb, wi_lset(wi_lget(b, U32.add(s, vb)), U32.add(d, vb)))
    case Con{IBin{d, +bop, l, r}, t}:
      b1 = w_if(Bool.and(U32.is_ge(bop, 10), U32.is_le(bop, 13)), b,
        x => wi_lset(wi_vop(wi_lget(wi_lget(x, U32.add(l, vb)), U32.add(r, vb)), U32.add(218, bop)), U32.add(d, vb)),
        x => x)
      v4_emit_body_ops(t, cv, vb, b1)
    case Con{IUn{d, uop, s}, t}: v4_emit_body_ops(t, cv, vb, v4_emit_iun(d, uop, s, cv, vb, b))
    case Con{IArrOp{Con{d, _}, +aop, Con{a, _}}, t}:
      b1 = w_if(Bool.and(U32.is_ge(aop, 150), U32.is_le(aop, 153)), b,
        x => +vop = Bool.pick(U32, U32.is_eq(aop, 150), 104,
            Bool.pick(U32, U32.is_eq(aop, 151), 103, Bool.pick(U32, U32.is_eq(aop, 152), 105, 224)));
          wi_lset(wi_vop(wi_lget(x, U32.add(a, vb)), vop), U32.add(d, vb)),
        x => x)
      v4_emit_body_ops(t, cv, vb, b1)
    case Con{_, t}: v4_emit_body_ops(t, cv, vb, b)

def v4_emit_push_fargs(fargs: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  match fargs:
    case Nil{}: b
    case Con{a, t}: v4_emit_push_fargs(t, wi_lget(b, U32.add(a, 2)))

def v4_emit_set_params_rev(n: Nat, +p: U32, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+r: v4_emit_set_params_rev(r, U32.sub(p, 1), wi_lset(b, U32.add(p, 2)))

def wasm_body_v4_helper(info: V4LoopInfo) -> ByteBuf:
  V4LoopInfo{_, _, +arity, +nr, body_ops, fargs} = info
  +nf = U32.sub(arity, 1)
  b0 = bb_emit_u8(wasm_uleb(bb_emit_u8(bb_new(), 1), nr), 123)
  b1 = v4_emit_loads(U32.to_nat(nf), 1, b0)
  b2 = wi_br_if(wi_u8(wi_lget(wi_loop(wi_block(b1)), 0), 69), 1)
  b3 = v4_emit_set_params_rev(U32.to_nat(nf), nf,
    v4_emit_push_fargs(fargs, v4_emit_body_ops(body_ops, RVEmpty{}, 2, b2)))
  b4 = wi_end(wi_end(wi_br(wi_lset(wi_u8(wi_i32c(wi_lget(b3, 0), 1), 107), 0), 0)))
  wi_end(v4_emit_stores(U32.to_nat(nf), 1, b4))

# --- 4-Wide SPMD Caller Batching (e.g. counting loop calling vectorizable F32 loop) ---

type V4CallerInfo is Data:
  V4No{}
  V4Yes{tfid: U32, v4_wfn: U32, w_reg: U32, steps_p: U32, fargs: List<&2, U32>,
    pre_ops: List<&2, IrOp>, live_pre: List<&2, IrOp>, post_ops: List<&2, IrOp>}

def v4_inv_init(n: Nat, +p: U32, m: RaVec<Bool>) -> RaVec<Bool>:
  match n:
    case 0n: m
    case 1n+r: v4_inv_init(r, U32.add(p, 1), ra_vec_set(Bool, 8n, p, U32.is_gt(p, 0), m))

def v4_inv_tc_args(args: List<&2, U32>, +p: U32, +corg: RaVec<U32>, +inv: RaVec<Bool>) -> RaVec<Bool>:
  match args:
    case Nil{}: inv
    case Con{a, t}:
      +same = U32.is_eq(ra_vec_get(U32, 8n, 0, a, corg), U32.add(p, 1))
      v4_inv_tc_args(t, U32.add(p, 1), corg, Bool.pick(RaVec<Bool>, same, inv, ra_vec_set(Bool, 8n, p, False{}, inv)))

def v4_inv_ops(ops: List<&2, IrOp>, +corg: RaVec<U32>) -> RaVec<U32>:
  match ops:
    case Nil{}: corg
    case Con{ICopy{d, s}, t}: v4_inv_ops(t, ra_vec_set(U32, 8n, d, ra_vec_get(U32, 8n, 0, s, corg), corg))
    case Con{IKeep{d, s}, t}: v4_inv_ops(t, ra_vec_set(U32, 8n, d, ra_vec_get(U32, 8n, 0, s, corg), corg))
    case Con{_, t}: v4_inv_ops(t, corg)

def v4_inv_term(+fid: U32, term: IrTerm, +c2: RaVec<U32>, +inv: RaVec<Bool>) -> RaVec<Bool>:
  match term:
    case TTailCall{tfid, args}: Bool.pick(RaVec<Bool>, U32.is_eq(tfid, fid), v4_inv_tc_args(args, 0, c2, inv), inv)
    case _: inv

def v4_inv_blks(+fid: U32, blks: List<&2, IrBlock>, +corg: RaVec<U32>, +inv: RaVec<Bool>) -> RaVec<Bool>:
  match blks:
    case Nil{}: inv
    case Con{IrBlock{_, ops, term}, t}:
      +c2 = v4_inv_ops(ops, corg)
      v4_inv_blks(fid, t, c2, v4_inv_term(fid, term, c2, inv))

def v4_uses_allowed(vs: List<&2, U32>, +inv: RaVec<Bool>, +defd: RaVec<Bool>) -> Bool:
  match vs:
    case Nil{}: True{}
    case Con{+v, t}:
      +ok = Bool.or(U32.is_zero(v),
        Bool.or(ra_vec_get(Bool, 8n, False{}, v, inv), ra_vec_get(Bool, 8n, False{}, v, defd)))
      Bool.and(ok, v4_uses_allowed(t, inv, defd))

def v4_mark_defs(ds: List<&2, U32>, m: RaVec<Bool>) -> RaVec<Bool>:
  match ds:
    case Nil{}: m
    case Con{d, t}: v4_mark_defs(t, ra_vec_set(Bool, 8n, d, True{}, m))

def v4_op_is_pure(op: IrOp) -> Bool:
  match op:
    case IConst{_, _}: True{}
    case IFlt{_, _}: True{}
    case ICopy{_, _}: True{}
    case IBin{_, _, _, _}: True{}
    case IUn{_, _, _}: True{}
    case ICmp{_, _, _, _}: True{}
    case IKeep{_, _}: True{}
    case ISink{_}: True{}
    case IArrOp{_, +aop, _}: Bool.or(Bool.and(U32.is_ge(aop, 137), U32.is_le(aop, 156)), U32.is_eq(aop, 186))
    case _: False{}

def v4_any_used(ds: List<&2, U32>, +used: RaVec<Bool>) -> Bool:
  match ds:
    case Nil{}: False{}
    case Con{d, t}: Bool.or(ra_vec_get(Bool, 8n, False{}, d, used), v4_any_used(t, used))

def v4_collect_used_ops(ops: List<&2, IrOp>, m: RaVec<Bool>) -> RaVec<Bool>:
  match ops:
    case Nil{}: m
    case Con{op, t}: v4_collect_used_ops(t, v4_mark_defs(opt_op_uses_list(op), m))

def v4_filter_live(rev_pre: List<&2, IrOp>, +used: RaVec<Bool>, +acc: List<&2, IrOp>) -> List<&2, IrOp>:
  match rev_pre:
    case Nil{}: acc
    case Con{+op, t}:
      +keep = v4_any_used(opt_op_dsts(op), used)
      +u2 = Bool.pick(RaVec<Bool>, keep, v4_mark_defs(opt_op_uses_list(op), used), used)
      v4_filter_live(t, u2, Bool.pick(List<&2, IrOp>, keep, Con{op, acc}, acc))

def v4_corg_op(op: IrOp, +corg: RaVec<U32>) -> RaVec<U32>:
  match op:
    case ICopy{d, s}: ra_vec_set(U32, 8n, d, ra_vec_get(U32, 8n, 0, s, corg), corg)
    case IKeep{d, s}: ra_vec_set(U32, 8n, d, ra_vec_get(U32, 8n, 0, s, corg), corg)
    case _: corg

def v4_split_call(ops: List<&2, IrOp>, +v4_map: RaVec<U32>, +inv: RaVec<Bool>, +corg: RaVec<U32>, +defd: RaVec<Bool>,
  +rev_pre: List<&2, IrOp>, +term: IrTerm) -> V4CallerInfo:
  match ops:
    case Nil{}: V4No{}
    case Con{ICallDirect{w_reg, +tfid, Con{+st_r, +fargs}}, +post}:
      +vwfn = ra_vec_get(U32, 9n, 0, tfid, v4_map)
      +st_org = ra_vec_get(U32, 8n, 0, st_r, corg)
      +st_ok = Bool.and(U32.is_gt(st_org, 0), ra_vec_get(Bool, 8n, False{}, U32.sub(st_org, 1), inv))
      +ok = Bool.and(U32.is_gt(vwfn, 0), Bool.and(st_ok, v4_uses_allowed(fargs, inv, defd)))
      opt_if(V4CallerInfo, ok, _ =>
        +used0 = v4_mark_defs(opt_term_uses_list(term), v4_collect_used_ops(post, RVEmpty{}));
        V4Yes{tfid, vwfn, w_reg, U32.sub(st_org, 1), fargs, b5k_list_rev(IrOp, rev_pre),
          v4_filter_live(rev_pre, used0, Nil{}), post},
        _ => V4No{})
    case Con{+op, t}:
      +ok = Bool.and(v4_op_is_pure(op), v4_uses_allowed(opt_op_uses_list(op), inv, defd))
      opt_if(V4CallerInfo, ok, _ =>
        v4_split_call(t, v4_map, inv, v4_corg_op(op, corg), v4_mark_defs(opt_op_dsts(op), defd),
          Con{op, rev_pre}, term),
        _ => V4No{})

def v4_check_caller_b1(+fid: U32, +arity: U32, +blks: List<&2, IrBlock>, +v4_map: RaVec<U32>,
  b1_ops: List<&2, IrOp>, +term: IrTerm) -> V4CallerInfo:
  match term:
    case TTailCall{tfid, Con{_, _}}:
      opt_if(V4CallerInfo, U32.is_eq(tfid, fid), _ =>
        +corg0 = wa_init_org(U32.to_nat(arity), 0, RVEmpty{});
        +inv = v4_inv_blks(fid, blks, corg0, v4_inv_init(U32.to_nat(arity), 0, RVEmpty{}));
        v4_split_call(b1_ops, v4_map, inv, corg0, RVEmpty{}, Nil{}, term),
        _ => V4No{})
    case _: V4No{}

def v4_check_caller_blks(+fid: U32, +arity: U32, +blks: List<&2, IrBlock>, +v4_map: RaVec<U32>) -> V4CallerInfo:
  match blks:
    case Con{_, Con{IrBlock{_, ops, term}, _}}: v4_check_caller_b1(fid, arity, blks, v4_map, ops, term)
    case _: V4No{}

def v4_check_caller(+fid: U32, +arity: U32, +sf_ok: Bool, +has_loop: Bool, +lh: U32, +n_blks: U32,
  +bmap: RaVec<U32>, +blks: List<&2, IrBlock>, +v4_map: RaVec<U32>) -> V4CallerInfo:
  +pre = Bool.and(Bool.and(sf_ok, has_loop), Bool.and(U32.is_zero(lh), Bool.and(U32.is_ge(n_blks, 3),
    v4_check_hdr(bmap, blks))))
  opt_if(V4CallerInfo, pre, _ => v4_check_caller_blks(fid, arity, blks, v4_map), _ => V4No{})

def v4_emit_store_fargs(+ctx: WasmFnCtx, +lane_l: U32, fargs: List<&2, U32>, +off: U32, b: ByteBuf) -> ByteBuf:
  match fargs:
    case Nil{}: b
    case Con{a, t}:
      b1 = wi_f32_store(w_get_f32(ctx, a, wi_u8(wi_i32c(wi_lget(b, lane_l), 2), 116)), off)
      v4_emit_store_fargs(ctx, lane_l, t, U32.add(off, 16), b1)

def v4_emit_load_fargs(+lane_l: U32, n: Nat, +off: U32, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+r:
      b1 = wi_u8(wi_u8(wi_f32_load(wi_u8(wi_i32c(wi_lget(b, lane_l), 2), 116), off), 188), 173)
      v4_emit_load_fargs(lane_l, r, U32.add(off, 16), b1)

def v4_emit_caller_blk1(+ctx: WasmFnCtx, ci: V4CallerInfo, +rem_l: U32, +idx_l: U32, +lane_l: U32, +sav_l: U32,
  b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, _, _, fn_map, _, _, _, _, _, _, _, _, _} = ctx
  match ci:
    case V4No{}: b
    case V4Yes{+tfid, +v4_wfn, +w_reg, +st_p, +fargs, +pre_ops, live_pre, post_ops}:
      +p0_is32 = U32.is_eq(w_vkind(ctx, 0), 1)
      +p0_loc = w_vloc(ctx, 0)
      +nf = b5k_u32_list_len(fargs)
      # if ($rem == 0) { if (p0 >= 4) { batch 4 lanes! } }
      b0 = wi_if(wi_u8(wi_lget(b, rem_l), 69))
      b1 = w_if(p0_is32, b0,
        x => wi_if(wi_u8(wi_i32c(wi_lget(x, p0_loc), 4), 79)),
        x => wi_if(wi_u8(wi_i64c(wi_lget(x, p0_loc), 4), 90)))
      b2 = w_if(p0_is32, b1,
        x => wi_lset(wi_u8(wi_lget(x, p0_loc), 173), sav_l),
        x => wi_lset(wi_lget(x, p0_loc), sav_l))
      b3 = wi_loop(wi_lset(wi_i32c(b2, 0), lane_l))
      b4 = w_if(p0_is32, b3,
        x => wi_lset(wi_u8(wi_lget(wi_u8(wi_lget(x, sav_l), 167), lane_l), 107), p0_loc),
        x => wi_lset(wi_u8(wi_u8(wi_lget(wi_lget(x, sav_l), lane_l), 173), 125), p0_loc))
      b5 = v4_emit_store_fargs(ctx, lane_l, fargs, 1024, wasm_emit_ops(ctx, pre_ops, b4))
      b6 = wi_end(wi_br_if(wi_u8(wi_i32c(wi_ltee(wi_u8(wi_i32c(wi_lget(b5, lane_l), 1), 106), lane_l), 4), 73), 0))
      b7 = w_if(p0_is32, b6,
        x => wi_lset(wi_u8(wi_lget(x, sav_l), 167), p0_loc),
        x => wi_lset(wi_lget(x, sav_l), p0_loc))
      b8 = wi_call(wi_i32c(w_get_i32(ctx, st_p, b7), 1024), v4_wfn)
      b9 = wi_loop(wi_lset(wi_i32c(b8, 0), lane_l))
      b10 = wi_i64_store(wi_call(v4_emit_load_fargs(lane_l, U32.to_nat(nf), 1024,
        wi_i64c(wi_u8(wi_i32c(wi_lget(b9, lane_l), 3), 116), 0)), wasm_fn_idx(fn_map, tfid)), 1536)
      b11 = wi_end(wi_br_if(wi_u8(wi_i32c(wi_ltee(wi_u8(wi_i32c(wi_lget(b10, lane_l), 1), 106), lane_l), 4), 73), 0))
      b12 = wi_end(wi_end(wi_lset(wi_i32c(wi_lset(wi_i32c(b11, 4), rem_l), 0), idx_l)))
      # if ($rem > 0) { live_pre; w = buf_res[$idx]; $idx++; $rem--; } else { pre_ops; call F; }
      b13 = wi_if(wi_lget(b12, rem_l))
      b14 = w_set_i64(ctx, w_reg, wi_i64_load(wi_u8(wi_i32c(wi_lget(wasm_emit_ops(ctx, live_pre, b13), idx_l), 3),
        116), 1536))
      b15 = wi_else(wi_lset(wi_u8(wi_i32c(wi_lget(wi_lset(wi_u8(wi_i32c(wi_lget(b14, idx_l), 1), 106), idx_l), rem_l),
        1), 107), rem_l))
      b16 = wi_end(w_set_i64(ctx, w_reg, wi_call(wasm_emit_lgets(ctx, Con{st_p, fargs},
        wasm_emit_ops(ctx, pre_ops, b15)), wasm_fn_idx(fn_map, tfid))))
      wasm_emit_ops(ctx, post_ops, b16)

def wasm_emit_sf_blks_v4(+ctx: WasmFnCtx, blks: List<&2, IrBlock>, +k: U32, +stop: U32, +lh: U32, +in_loop: Bool,
  +close_last: Bool, +ci: V4CallerInfo, +rem_l: U32, +idx_l: U32, +lane_l: U32, +sav_l: U32, b: ByteBuf) -> ByteBuf:
  match blks:
    case Nil{}: b
    case Con{IrBlock{_, ops, term}, t}:
      w_if(U32.is_ge(k, stop), b, x => x,
        x => b0 = w_if(U32.is_eq(k, 1), x,
            y => v4_emit_caller_blk1(ctx, ci, rem_l, idx_l, lane_l, sav_l, y),
            y => wasm_emit_ops(ctx, ops, y));
          b1 = wasm_emit_sf_term(ctx, RVEmpty{}, k, lh, in_loop, term, b0);
          +need_end = Bool.or(U32.is_lt(U32.add(k, 1), stop), close_last);
          b2 = w_if(need_end, b1, y => wi_end(y), y => y);
          wasm_emit_sf_blks_v4(ctx, t, U32.add(k, 1), stop, lh, in_loop, close_last, ci, rem_l, idx_l, lane_l, sav_l,
            b2))

def wasm_emit_sf_v4(+ctx: WasmFnCtx, +blks: List<&2, IrBlock>, +n_blks: U32, +ci: V4CallerInfo, +rem_l: U32,
  +idx_l: U32, +lane_l: U32, +sav_l: U32, b: ByteBuf) -> ByteBuf:
  b0 = wi_lset(wi_i32c(b, 0), rem_l)
  b1 = wasm_emit_open_blks(U32.to_nat(U32.sub(n_blks, 1)), wi_loop(b0))
  b2 = wasm_emit_sf_blks_v4(ctx, blks, 0, n_blks, 0, True{}, False{}, ci, rem_l, idx_l, lane_l, sav_l, b1)
  wi_end(wi_u8(wi_end(b2), 0))

# --- Contiguous Stride-8 Array<F32> & Array<U32> SIMD128 Auto-Vectorizer (f32x4 + i32x4) ---

type V4ArrInfo is Data:
  V4ArrNo{}
  V4ArrYes{is_i32: Bool, arr_p: U32, idx_p: U32, ld_reg: U32, st_reg: U32, dec_r: U32, inc_r: U32,
    body_ops: List<&2, IrOp>}
  V4ArrRed{arr_p: U32, idx_p: U32, acc_p: U32, acc_op: U32, ld_reg: U32, val_reg: U32, dec_r: U32, inc_r: U32,
    acc_r: U32, body_ops: List<&2, IrOp>}

type V4ArrScan is Data:
  V4ArrScan{ok: Bool, ek: U32, hc: RaVec<Bool>, cv: RaVec<U32>, corg: RaVec<U32>, dec_r: U32, inc_p: U32,
    inc_r: U32, arr_p: U32, ld_r: U32, st_r: U32, n_ld: U32, n_st: U32, fops: U32,
    acc_p: U32, acc_op: U32, acc_r: U32, val_r: U32}

def v4a_is_assoc_i32(+bop: U32) -> Bool:
  Bool.or(U32.is_zero(bop), Bool.or(U32.is_eq(bop, 2),
    Bool.or(U32.is_eq(bop, 5), Bool.or(U32.is_eq(bop, 6), U32.is_eq(bop, 7)))))

def v4a_is_i32_bop(+bop: U32, +r: U32, +hc: RaVec<Bool>, +cv: RaVec<U32>) -> Bool:
  +is_sh = Bool.or(U32.is_eq(bop, 8), U32.is_eq(bop, 9))
  +sh_ok = Bool.and(is_sh, Bool.and(ra_vec_get(Bool, 8n, False{}, r, hc),
    U32.is_lt(ra_vec_get(U32, 8n, 0, r, cv), 32)))
  Bool.or(Bool.or(U32.is_le(bop, 2), Bool.and(U32.is_ge(bop, 5), U32.is_le(bop, 7))), sh_ok)

def v4a_scan_arr_k(+aop: U32, ds: List<&2, U32>, args: List<&2, U32>, +aorg: RaVec<U32>, +vk: RaVec<U32>,
  +ek: U32, +hc: RaVec<Bool>, +cv: RaVec<U32>, +corg: RaVec<U32>, +dr: U32, +ip: U32, +ir: U32, +ap: U32,
  +lr: U32, +sr: U32, +nl: U32, +ns: U32, +fo: U32, +acp: U32, +aco: U32, +acr: U32, +vr: U32) -> V4ArrScan:
  match aop ds args:
    case 72 Con{_, Con{+dv, _}} Con{a, Con{i, _}}:
      +ao = ra_vec_get(U32, 8n, 0, a, aorg)
      +io = ra_vec_get(U32, 8n, 0, i, corg)
      +dk = ra_vec_get(U32, 8n, 0, dv, vk)
      +ek_ok = Bool.and(Bool.or(U32.is_eq(dk, 1), U32.is_eq(dk, 2)),
        Bool.or(U32.is_zero(ek), U32.is_eq(ek, dk)))
      +ok = Bool.and(Bool.and(U32.is_gt(ao, 0), U32.is_gt(io, 0)),
        Bool.and(ek_ok, Bool.and(U32.is_zero(nl), Bool.or(U32.is_zero(ap), U32.is_eq(ap, ao)))))
      V4ArrScan{ok, dk, hc, cv, corg, dr, Bool.pick(U32, U32.is_zero(ip), io, ip), ir, ao, dv, sr, 1, ns, fo,
        acp, aco, acr, vr}
    case 78 Con{+dv, _} Con{a, Con{i, _}}:
      +ao = ra_vec_get(U32, 8n, 0, a, aorg)
      +io = ra_vec_get(U32, 8n, 0, i, corg)
      +dk = ra_vec_get(U32, 8n, 0, dv, vk)
      +ek_ok = Bool.and(Bool.or(U32.is_eq(dk, 1), U32.is_eq(dk, 2)),
        Bool.or(U32.is_zero(ek), U32.is_eq(ek, dk)))
      +ok = Bool.and(Bool.and(U32.is_gt(ao, 0), U32.is_gt(io, 0)),
        Bool.and(ek_ok, Bool.and(U32.is_zero(nl), Bool.or(U32.is_zero(ap), U32.is_eq(ap, ao)))))
      V4ArrScan{ok, dk, hc, cv, corg, dr, Bool.pick(U32, U32.is_zero(ip), io, ip), ir, ao, dv, sr, 1, ns, fo,
        acp, aco, acr, vr}
    case 73 Con{_, _} Con{a, Con{i, Con{+v, _}}}:
      +ao = ra_vec_get(U32, 8n, 0, a, aorg)
      +io = ra_vec_get(U32, 8n, 0, i, corg)
      +ok = Bool.and(Bool.and(U32.is_eq(ao, ap), U32.is_eq(io, ip)),
        Bool.and(U32.is_eq(ra_vec_get(U32, 8n, 0, v, vk), ek), Bool.and(U32.is_eq(nl, 1), U32.is_zero(ns))))
      V4ArrScan{ok, ek, hc, cv, corg, dr, ip, ir, ap, lr, v, nl, 1, fo, acp, aco, acr, vr}
    case 79 Con{_, _} Con{a, Con{i, Con{+v, _}}}:
      +ao = ra_vec_get(U32, 8n, 0, a, aorg)
      +io = ra_vec_get(U32, 8n, 0, i, corg)
      +ok = Bool.and(Bool.and(U32.is_eq(ao, ap), U32.is_eq(io, ip)),
        Bool.and(U32.is_eq(ra_vec_get(U32, 8n, 0, v, vk), ek), Bool.and(U32.is_eq(nl, 1), U32.is_zero(ns))))
      V4ArrScan{ok, ek, hc, cv, corg, dr, ip, ir, ap, lr, v, nl, 1, fo, acp, aco, acr, vr}
    case _ _ _:
      +fok = Bool.and(Bool.or(U32.is_zero(ek), U32.is_eq(ek, 2)),
        Bool.and(U32.is_ge(aop, 150), U32.is_le(aop, 153)))
      V4ArrScan{fok, 2, hc, cv, corg, dr, ip, ir, ap, lr, sr, nl, ns, U32.add(fo, 1), acp, aco, acr, vr}

def v4a_scan_arr(+aop: U32, ds: List<&2, U32>, args: List<&2, U32>, +aorg: RaVec<U32>, +vk: RaVec<U32>,
  st: V4ArrScan) -> V4ArrScan:
  V4ArrScan{_, ek, hc, cv, corg, dr, ip, ir, ap, lr, sr, nl, ns, fo, acp, aco, acr, vr} = st
  v4a_scan_arr_k(aop, ds, args, aorg, vk, ek, hc, cv, corg, dr, ip, ir, ap, lr, sr, nl, ns, fo, acp, aco, acr, vr)

def v4a_mark_inv(args: List<&2, U32>, +p: U32, m: RaVec<Bool>) -> RaVec<Bool>:
  match args:
    case Nil{}: m
    case Con{a, t}:
      v4a_mark_inv(t, U32.add(p, 1), ra_vec_set(Bool, 8n, p, U32.is_eq(a, p), m))

def v4a_upd_ok(+o: U32, +ip: U32, +ap: U32, +invp: RaVec<Bool>) -> Bool:
  +u = Bool.and(U32.is_gt(o, 1), Bool.not(ra_vec_get(Bool, 8n, True{}, U32.sub(o, 1), invp)))
  Bool.and(u, Bool.and(U32.is_ne(o, ip), U32.is_ne(o, ap)))

def v4a_inv_ok(+o: U32, +invp: RaVec<Bool>) -> Bool:
  Bool.or(U32.is_zero(o), Bool.and(U32.is_gt(o, 1), ra_vec_get(Bool, 8n, False{}, U32.sub(o, 1), invp)))

def v4a_scan_ibin_k(+d: U32, +bop: U32, +l: U32, +r: U32, +lo: U32, +ro: U32, +is_f: Bool, +is_dec: Bool,
  +is_inc: Bool, +invp: RaVec<Bool>, +ek: U32, +hc: RaVec<Bool>, +cv: RaVec<U32>, +corg: RaVec<U32>,
  +dr: U32, +ip: U32, +ir: U32, +ap: U32, +lr: U32, +sr: U32, +nl: U32, +ns: U32, +fo: U32,
  +acp: U32, +aco: U32, +acr: U32, +vr: U32) -> V4ArrScan:
  +red_pre = Bool.and(U32.is_zero(acp), v4a_is_assoc_i32(bop))
  +is_red_l = Bool.and(red_pre, Bool.and(v4a_upd_ok(lo, ip, ap, invp), U32.is_zero(ro)))
  +is_red_r = Bool.and(Bool.not(is_red_l), Bool.and(red_pre, Bool.and(v4a_upd_ok(ro, ip, ap, invp), U32.is_zero(lo))))
  +ek1 = Bool.or(U32.is_zero(ek), U32.is_eq(ek, 1))
  +is_red = Bool.and(Bool.not(Bool.or(is_dec, is_inc)), Bool.and(ek1, Bool.or(is_red_l, is_red_r)))
  +i_ok = Bool.and(Bool.and(v4a_inv_ok(lo, invp), v4a_inv_ok(ro, invp)), v4a_is_i32_bop(bop, r, hc, cv))
  +is_i = Bool.and(Bool.not(Bool.or(is_dec, Bool.or(is_inc, is_red))), Bool.and(ek1, i_ok))
  V4ArrScan{Bool.or(is_f, Bool.or(is_i, Bool.or(is_red, Bool.or(is_dec, is_inc)))),
    Bool.pick(U32, is_f, 2, Bool.pick(U32, Bool.or(is_i, is_red), 1, ek)), hc, cv, corg,
    Bool.pick(U32, is_dec, U32.add(d, 1), dr), Bool.pick(U32, is_inc, lo, ip),
    Bool.pick(U32, is_inc, U32.add(d, 1), ir), ap, lr, sr, nl, ns,
    Bool.pick(U32, Bool.or(is_f, is_i), U32.add(fo, 1), fo),
    Bool.pick(U32, is_red, Bool.pick(U32, is_red_l, lo, ro), acp),
    Bool.pick(U32, is_red, bop, aco), Bool.pick(U32, is_red, U32.add(d, 1), acr),
    Bool.pick(U32, is_red, Bool.pick(U32, is_red_l, r, l), vr)}

def v4a_scan_ibin(+d: U32, +bop: U32, +l: U32, +r: U32, +invp: RaVec<Bool>, +ek: U32, +hc: RaVec<Bool>,
  +cv: RaVec<U32>, +corg: RaVec<U32>, +dr: U32, +ip: U32, +ir: U32, +ap: U32, +lr: U32, +sr: U32,
  +nl: U32, +ns: U32, +fo: U32, +acp: U32, +aco: U32, +acr: U32, +vr: U32) -> V4ArrScan:
  +is_f = Bool.and(Bool.or(U32.is_zero(ek), U32.is_eq(ek, 2)), Bool.and(U32.is_ge(bop, 10), U32.is_le(bop, 13)))
  +r_is1 = Bool.and(ra_vec_get(Bool, 8n, False{}, r, hc), U32.is_eq(ra_vec_get(U32, 8n, 0, r, cv), 1))
  +is_dec = Bool.and(Bool.or(U32.is_eq(bop, 15), U32.is_eq(bop, 1)), Bool.and(U32.is_zero(l), r_is1))
  +lo = ra_vec_get(U32, 8n, 0, l, corg)
  +ro = ra_vec_get(U32, 8n, 0, r, corg)
  +is_inc = Bool.and(U32.is_zero(ir), Bool.and(U32.is_zero(bop), Bool.and(U32.is_gt(lo, 1), r_is1)))
  v4a_scan_ibin_k(d, bop, l, r, lo, ro, is_f, is_dec, is_inc, invp, ek, hc, cv, corg,
    dr, ip, ir, ap, lr, sr, nl, ns, fo, acp, aco, acr, vr)

def v4a_scan_ops(ops: List<&2, IrOp>, +aorg: RaVec<U32>, +vk: RaVec<U32>, +invp: RaVec<Bool>,
  +st: V4ArrScan) -> V4ArrScan:
  match ops st:
    case Nil{} _: st
    case _ V4ArrScan{False{}, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _}: st
    case Con{IConst{+d, +v}, t} V4ArrScan{True{}, +ek, +hc, +cv, +corg, +dr, +ip, +ir, +ap, +lr, +sr, +nl, +ns,
      +fo, +acp, +aco, +acr, +vr}:
      v4a_scan_ops(t, aorg, vk, invp, V4ArrScan{True{}, ek, ra_vec_set(Bool, 8n, d, True{}, hc),
        ra_vec_set(U32, 8n, d, v, cv), corg, dr, ip, ir, ap, lr, sr, nl, ns, fo, acp, aco, acr, vr})
    case Con{IFlt{_, _}, t} V4ArrScan{True{}, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _}:
      v4a_scan_ops(t, aorg, vk, invp, st)
    case Con{ICopy{+d, +s}, t} V4ArrScan{True{}, +ek, +hc, +cv, +corg, +dr, +ip, +ir, +ap, +lr, +sr, +nl, +ns,
      +fo, +acp, +aco, +acr, +vr}:
      v4a_scan_ops(t, aorg, vk, invp, V4ArrScan{True{}, ek, hc, cv,
        ra_vec_set(U32, 8n, d, ra_vec_get(U32, 8n, 0, s, corg), corg), dr, ip, ir, ap, lr, sr, nl, ns, fo,
        acp, aco, acr, vr})
    case Con{IKeep{+d, +s}, t} V4ArrScan{True{}, +ek, +hc, +cv, +corg, +dr, +ip, +ir, +ap, +lr, +sr, +nl, +ns,
      +fo, +acp, +aco, +acr, +vr}:
      v4a_scan_ops(t, aorg, vk, invp, V4ArrScan{True{}, ek, hc, cv,
        ra_vec_set(U32, 8n, d, ra_vec_get(U32, 8n, 0, s, corg), corg), dr, ip, ir, ap, lr, sr, nl, ns, fo,
        acp, aco, acr, vr})
    case Con{ISink{_}, t} V4ArrScan{True{}, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _}:
      v4a_scan_ops(t, aorg, vk, invp, st)
    case Con{IBin{d, bop, l, r}, t} V4ArrScan{True{}, ek, hc, cv, corg, dr, ip, ir, ap, lr, sr,
      nl, ns, fo, acp, aco, acr, vr}:
      v4a_scan_ops(t, aorg, vk, invp,
        v4a_scan_ibin(d, bop, l, r, invp, ek, hc, cv, corg, dr, ip, ir, ap, lr, sr, nl, ns, fo, acp, aco, acr, vr))
    case Con{IUn{_, +uop, +s}, t} V4ArrScan{True{}, +ek, +hc, +cv, +corg, +dr, +ip, +ir, +ap, +lr, +sr, +nl, +ns,
      +fo, +acp, +aco, +acr, +vr}:
      +so = ra_vec_get(U32, 8n, 0, s, corg)
      +fok = Bool.and(Bool.or(U32.is_zero(ek), U32.is_eq(ek, 2)),
        Bool.or(Bool.or(U32.is_eq(uop, 2), U32.is_eq(uop, 3)),
          Bool.and(U32.is_eq(uop, 4), ra_vec_get(Bool, 8n, False{}, s, hc))))
      +s_ok = Bool.or(U32.is_zero(so), Bool.and(U32.is_gt(so, 1), ra_vec_get(Bool, 8n, False{}, U32.sub(so, 1), invp)))
      +iok = Bool.and(Bool.or(U32.is_zero(ek), U32.is_eq(ek, 1)), Bool.and(U32.is_le(uop, 1), s_ok))
      v4a_scan_ops(t, aorg, vk, invp, V4ArrScan{Bool.or(fok, iok), Bool.pick(U32, fok, 2, Bool.pick(U32, iok, 1, ek)),
        hc, cv, corg, dr, ip, ir, ap, lr, sr, nl, ns, U32.add(fo, 1), acp, aco, acr, vr})
    case Con{IArrOp{ds, aop, args}, t} V4ArrScan{True{}, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _}:
      v4a_scan_ops(t, aorg, vk, invp, v4a_scan_arr(aop, ds, args, aorg, vk, st))
    case Con{_, _} V4ArrScan{True{}, +ek, +hc, +cv, +corg, +dr, +ip, +ir, +ap, +lr, +sr, +nl, +ns, +fo,
      +acp, +aco, +acr, +vr}:
      V4ArrScan{False{}, ek, hc, cv, corg, dr, ip, ir, ap, lr, sr, nl, ns, fo, acp, aco, acr, vr}

def v4a_check_tc(args: List<&2, U32>, +p: U32, +dr: U32, +ip: U32, +ir: U32, +ap: U32, +acp: U32, +acr: U32,
  +aorg: RaVec<U32>, +corg: RaVec<U32>) -> Bool:
  match args:
    case Nil{}: True{}
    case Con{+a, t}:
      +p1 = U32.add(p, 1)
      +ok = Bool.pick(Bool, U32.is_zero(p), U32.is_eq(U32.add(a, 1), dr),
        Bool.pick(Bool, U32.is_eq(p1, ip), U32.is_eq(U32.add(a, 1), ir),
          Bool.pick(Bool, U32.is_eq(p1, ap), U32.is_eq(ra_vec_get(U32, 8n, 0, a, aorg), ap),
            Bool.pick(Bool, Bool.and(U32.is_gt(acp, 0), U32.is_eq(p1, acp)), U32.is_eq(U32.add(a, 1), acr),
              U32.is_eq(ra_vec_get(U32, 8n, 0, a, corg), p1)))))
      Bool.and(ok, v4a_check_tc(t, p1, dr, ip, ir, ap, acp, acr, aorg, corg))

def v4a_check_b1_k(+fid: U32, +aorg: RaVec<U32>, +abase: RaVec<U32>, +vk: RaVec<U32>, +ops: List<&2, IrOp>,
  +tfid: U32, args: List<&2, U32>, sc: V4ArrScan) -> V4ArrInfo:
  V4ArrScan{+ok, +ek, _, _, +corg, +dr, +ip, +ir, +ap, +lr, +sr, +nl, +ns, +fo, +acp, +aco, +acr, +vr} = sc
  +ab = Bool.pick(U32, U32.is_gt(ap, 0), ra_vec_get(U32, 8n, 0, U32.sub(ap, 1), abase), 0)
  +base_ok = Bool.and(Bool.and(ok, U32.is_eq(tfid, fid)),
    Bool.and(Bool.and(U32.is_gt(ab, 0), Bool.and(U32.is_gt(ip, 1), U32.is_gt(ir, 0))),
      Bool.and(U32.is_eq(nl, 1),
        Bool.and(U32.is_eq(ra_vec_get(U32, 8n, 0, U32.sub(ip, 1), vk), 1),
          v4a_check_tc(args, 0, dr, ip, ir, ap, acp, acr, aorg, corg)))))
  +map_ok = Bool.and(base_ok, Bool.and(U32.is_eq(ns, 1), Bool.and(U32.is_zero(acp), U32.is_ge(fo, 1))))
  +red_ok = Bool.and(base_ok, Bool.and(U32.is_eq(ek, 1),
    Bool.and(U32.is_zero(ns), Bool.and(U32.is_gt(acp, 1), U32.is_gt(acr, 0)))))
  Bool.pick(V4ArrInfo, map_ok,
    V4ArrYes{U32.is_eq(ek, 1), U32.sub(ap, 1), U32.sub(ip, 1), lr, sr, dr, ir, ops},
    Bool.pick(V4ArrInfo, red_ok,
      V4ArrRed{U32.sub(ap, 1), U32.sub(ip, 1), U32.sub(acp, 1), aco, lr, vr, dr, ir, acr, ops},
      V4ArrNo{}))

def v4a_check_b1(+fid: U32, +arity: U32, +aorg: RaVec<U32>, +abase: RaVec<U32>, +vk: RaVec<U32>,
  blks: List<&2, IrBlock>) -> V4ArrInfo:
  match blks:
    case Con{_, Con{IrBlock{_, +ops, TTailCall{tfid, +args}}, _}}:
      +corg0 = wa_init_org(U32.to_nat(arity), 0, RVEmpty{})
      +invp = v4a_mark_inv(args, 0, RVEmpty{})
      v4a_check_b1_k(fid, aorg, abase, vk, ops, tfid, args,
        v4a_scan_ops(ops, aorg, vk, invp, V4ArrScan{True{}, 0, RVEmpty{}, RVEmpty{}, corg0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
          0, 0, 0, 0}))
    case _: V4ArrNo{}

def v4a_check(+fid: U32, +arity: U32, +sf_ok: Bool, +has_loop: Bool, +lh: U32, +n_blks: U32, +bmap: RaVec<U32>,
  +blks: List<&2, IrBlock>, +aorg: RaVec<U32>, +abase: RaVec<U32>, +vk: RaVec<U32>) -> V4ArrInfo:
  +pre = Bool.and(Bool.and(sf_ok, has_loop), Bool.and(U32.is_zero(lh), Bool.and(U32.is_ge(n_blks, 3),
    v4_check_hdr(bmap, blks))))
  opt_if(V4ArrInfo, pre, _ => v4a_check_b1(fid, arity, aorg, abase, vk, blks), _ => V4ArrNo{})

def v4a_is_yes(ai: V4ArrInfo) -> Bool:
  match ai:
    case V4ArrYes{_, _, _, _, _, _, _, _}: True{}
    case V4ArrRed{_, _, _, _, _, _, _, _, _, _}: True{}
    case V4ArrNo{}: False{}

def v4a_is_i32(ai: V4ArrInfo) -> Bool:
  match ai:
    case V4ArrYes{is_i, _, _, _, _, _, _, _}: is_i
    case V4ArrRed{_, _, _, _, _, _, _, _, _, _}: True{}
    case V4ArrNo{}: False{}

def v4a_splat_params(+ctx: WasmFnCtx, +is_i32: Bool, n: Nat, +p: U32, +vb: U32, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+r:
      +k = w_vkind(ctx, p)
      b1 = w_if(Bool.and(is_i32, U32.is_eq(k, 1)), b,
        x => wi_lset(wi_vop(w_get_i32(ctx, p, x), 17), U32.add(vb, p)),
        x => w_if(Bool.and(Bool.not(is_i32), U32.is_eq(k, 2)), x,
          y => wi_lset(wi_vop(w_get_f32(ctx, p, y), 19), U32.add(vb, p)), y => y))
      v4a_splat_params(ctx, is_i32, r, U32.add(p, 1), vb, b1)

def v4_i32_vop(+bop: U32) -> U32:
  Bool.pick(U32, U32.is_zero(bop), 174,
    Bool.pick(U32, U32.is_eq(bop, 1), 177,
    Bool.pick(U32, U32.is_eq(bop, 2), 181,
    Bool.pick(U32, U32.is_eq(bop, 5), 78,
    Bool.pick(U32, U32.is_eq(bop, 6), 80, 81)))))

def v4_i32_sop(+bop: U32) -> U32:
  Bool.pick(U32, U32.is_zero(bop), 106,
    Bool.pick(U32, U32.is_eq(bop, 2), 108,
    Bool.pick(U32, U32.is_eq(bop, 5), 113,
    Bool.pick(U32, U32.is_eq(bop, 6), 114, 115))))

def v4_emit_i32_ops(ops: List<&2, IrOp>, +cv: RaVec<U32>, +vb: U32, +dr: U32, +ir: U32, +sr: U32,
  b: ByteBuf) -> ByteBuf:
  match ops:
    case Nil{}: b
    case Con{IConst{+d, +v}, t}:
      v4_emit_i32_ops(t, ra_vec_set(U32, 8n, d, v, cv), vb, dr, ir, sr,
        wi_lset(wi_vop(wi_i32c(b, v), 17), U32.add(vb, d)))
    case Con{ICopy{+d, +s}, t}:
      v4_emit_i32_ops(t, cv, vb, dr, ir, sr, wi_lset(wi_lget(b, U32.add(vb, s)), U32.add(vb, d)))
    case Con{IBin{+d, +bop, +l, +r}, t}:
      +d1 = U32.add(d, 1)
      +skip = Bool.or(U32.is_eq(d1, dr), Bool.or(U32.is_eq(d1, ir), U32.is_eq(d1, sr)))
      b1 = w_if(skip, b, x => x,
        x => w_if(Bool.or(U32.is_eq(bop, 8), U32.is_eq(bop, 9)), x,
          y => wi_lset(wi_vop(wi_i32c(wi_lget(y, U32.add(vb, l)), ra_vec_get(U32, 8n, 0, r, cv)),
            Bool.pick(U32, U32.is_eq(bop, 8), 171, 173)), U32.add(vb, d)),
          y => wi_lset(wi_vop(wi_lget(wi_lget(y, U32.add(vb, l)), U32.add(vb, r)),
            v4_i32_vop(bop)), U32.add(vb, d))))
      v4_emit_i32_ops(t, cv, vb, dr, ir, sr, b1)
    case Con{IUn{+d, +uop, +s}, t}:
      b1 = wi_lset(wi_vop(wi_lget(b, U32.add(vb, s)), Bool.pick(U32, U32.is_zero(uop), 161, 77)), U32.add(vb, d))
      v4_emit_i32_ops(t, cv, vb, dr, ir, sr, b1)
    case Con{_, t}: v4_emit_i32_ops(t, cv, vb, dr, ir, sr, b)

def v4a_emit_guard(+ctx: WasmFnCtx, +arr_p: U32, +idx_p: U32, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, +it0, +it1, _, _, _, _, _, _, _, abase, _, _} = ctx
  +p0_is32 = U32.is_eq(w_vkind(ctx, 0), 1)
  +p0_loc = w_vloc(ctx, 0)
  +idx_loc = w_vloc(ctx, idx_p)
  +bl = ra_vec_get(U32, 8n, 0, arr_p, abase)
  +ml = U32.add(bl, 1)
  c0 = w_if(p0_is32, b,
    x => wi_u8(wi_i32c(wi_lget(x, p0_loc), 4), 79),
    x => wi_u8(wi_i64c(wi_lget(x, p0_loc), 4), 90))
  c1 = wi_u8(wi_u8(wi_i32c(wi_lget(c0, ml), 3), 79), 113)
  c2 = wi_u8(wi_u8(wi_i32c(wi_lget(wi_ltee(wi_u8(wi_lget(wi_lget(c1, idx_loc), ml), 113), it1), ml), 3), 107), 77)
  b0 = wi_if(wi_u8(c2, 113))
  wi_lset(wi_u8(wi_u8(wi_i32c(wi_lget(wi_lget(b0, bl), it1), 3), 116), 106), it0)

def v4a_emit_step_end(+ctx: WasmFnCtx, +idx_p: U32, +n_blks: U32, b: ByteBuf) -> ByteBuf:
  +p0_is32 = U32.is_eq(w_vkind(ctx, 0), 1)
  +p0_loc = w_vloc(ctx, 0)
  +idx_loc = w_vloc(ctx, idx_p)
  b1 = w_if(p0_is32, b,
    x => wi_lset(wi_u8(wi_i32c(wi_lget(x, p0_loc), 4), 107), p0_loc),
    x => wi_lset(wi_u8(wi_i64c(wi_lget(x, p0_loc), 4), 125), p0_loc))
  b2 = wi_lset(wi_u8(wi_i32c(wi_lget(b1, idx_loc), 4), 106), idx_loc)
  wi_end(wi_br(b2, U32.sub(n_blks, 1)))

def v4a_emit_fast(+ctx: WasmFnCtx, ai: V4ArrInfo, +vb: U32, +vz: U32, +n_blks: U32, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, +it0, _, _, _, _, _, _, _, _, _, _, _} = ctx
  match ai:
    case V4ArrNo{}: b
    case V4ArrYes{+is_i32, +arr_p, +idx_p, +ld_r, +st_r, +dr, +ir, +bops}:
      b1 = v4a_emit_guard(ctx, arr_p, idx_p, b)
      b2 = wi_lset(wi_v128_shuf_pack(wi_v128_load(wi_lget(wi_v128_load(wi_lget(b1, it0), 0), it0), 16)),
        U32.add(vb, ld_r))
      b3 = w_if(is_i32, b2,
        x => v4_emit_i32_ops(bops, RVEmpty{}, vb, dr, ir, 0, x),
        x => v4_emit_body_ops(bops, RVEmpty{}, vb, x))
      b4 = wi_v128_store(wi_v128_shuf_unp_lo(wi_lget(wi_lget(wi_lget(b3, it0), U32.add(vb, st_r)), vz)), 0)
      b5 = wi_v128_store(wi_v128_shuf_unp_hi(wi_lget(wi_lget(wi_lget(b4, it0), U32.add(vb, st_r)), vz)), 16)
      v4a_emit_step_end(ctx, idx_p, n_blks, b5)
    case V4ArrRed{+arr_p, +idx_p, +acc_p, +acc_op, +ld_r, +val_r, +dr, +ir, +acr, bops}:
      +vv = U32.add(vb, val_r)
      +sop = v4_i32_sop(acc_op)
      b1 = v4a_emit_guard(ctx, arr_p, idx_p, b)
      b2 = wi_lset(wi_v128_shuf_pack(wi_v128_load(wi_lget(wi_v128_load(wi_lget(b1, it0), 0), it0), 16)),
        U32.add(vb, ld_r))
      b3 = v4_emit_i32_ops(bops, RVEmpty{}, vb, dr, ir, acr, b2)
      b4 = wi_lset(wi_vop(wi_v128_shuf_swap64(wi_lget(wi_lget(wi_lget(b3, vv), vv), vv)), v4_i32_vop(acc_op)), vz)
      b5 = w_set_i32(ctx, acc_p, wi_u8(wi_u8(wi_i32x4_extract(wi_lget(
        wi_i32x4_extract(wi_lget(w_get_i32(ctx, acc_p, b4), vz), 0), vz), 1), sop), sop))
      v4a_emit_step_end(ctx, idx_p, n_blks, b5)

def wasm_emit_sf_blks_v4a(+ctx: WasmFnCtx, blks: List<&2, IrBlock>, +k: U32, +stop: U32, +ai: V4ArrInfo, +vb: U32,
  +vz: U32, b: ByteBuf) -> ByteBuf:
  match blks:
    case Nil{}: b
    case Con{IrBlock{_, ops, term}, t}:
      w_if(U32.is_ge(k, stop), b, x => x,
        x => b0 = w_if(U32.is_eq(k, 1), x, y => v4a_emit_fast(ctx, ai, vb, vz, stop, y), y => y);
          b1 = wasm_emit_sf_term(ctx, RVEmpty{}, k, 0, True{}, term, wasm_emit_ops(ctx, ops, b0));
          b2 = w_if(U32.is_lt(U32.add(k, 1), stop), b1, y => wi_end(y), y => y);
          wasm_emit_sf_blks_v4a(ctx, t, U32.add(k, 1), stop, ai, vb, vz, b2))

def wasm_emit_sf_v4a(+ctx: WasmFnCtx, +blks: List<&2, IrBlock>, +arity: U32, +n_blks: U32, +ai: V4ArrInfo, +vb: U32,
  +vz: U32, b: ByteBuf) -> ByteBuf:
  b0 = wi_lset(wi_vop(wi_i32c(v4a_splat_params(ctx, v4a_is_i32(ai), U32.to_nat(arity), 0, vb, b), 0), 17), vz)
  b1 = wasm_emit_open_blks(U32.to_nat(U32.sub(n_blks, 1)), wi_loop(b0))
  b2 = wasm_emit_sf_blks_v4a(ctx, blks, 0, n_blks, ai, vb, vz, b1)
  wi_end(wi_u8(wi_end(b2), 0))

def v4_ci_is_yes(ci: V4CallerInfo) -> Bool:
  match ci:
    case V4Yes{_, _, _, _, _, _, _, _}: True{}
    case V4No{}: False{}

def wasm_emit_fn_body(mode: U32, +ctx: WasmFnCtx, +blks: List<&2, IrBlock>, +arity: U32, +n_blks: U32,
  +entry_idx: U32, +pc: U32, +has_loop: Bool, +lh: U32, +v4_ci: V4CallerInfo, +rem_l: U32, +idx_l: U32,
  +lane_l: U32, +sav_l: U32, +v4_ai: V4ArrInfo, +vb: U32, +vz: U32, b: ByteBuf) -> ByteBuf:
  match mode:
    case 4: wi_end(wi_i64c(b, 0))
    case 1: wasm_emit_sf_v4(ctx, blks, n_blks, v4_ci, rem_l, idx_l, lane_l, sav_l, b)
    case 2: wasm_emit_sf_v4a(ctx, blks, arity, n_blks, v4_ai, vb, vz, b)
    case 3: wasm_emit_sf(ctx, blks, n_blks, has_loop, lh, b)
    case _:
      wi_end(wi_u8(wi_end(wasm_emit_blk_bodies(blks, ctx, 0, n_blks,
        wasm_uleb(wasm_emit_br_tbl_idx(U32.to_nat(n_blks), 0,
          wasm_uleb(wi_u8(wi_lget(wasm_emit_open_blks(U32.to_nat(n_blks),
            wi_loop(wi_lset(wi_i32c(b, entry_idx), pc))), pc), 14), n_blks)), 0))), 0))

def wasm_compile_fn_k2(+fn_map: RaVec<U32>, +heap_byte: U32, +fid: U32, +arity: U32, +nr: U32,
  +blks: List<&2, IrBlock>, +n_blks: U32, +bmap: RaVec<U32>, +entry_idx: U32, +vk: RaVec<U32>, +sidx: RaVec<U32>,
  +arr_org: RaVec<U32>, +cmap: RaVec<U32>, +sf_ok: Bool, +has_loop: Bool, +lh: U32, +v4_ci: V4CallerInfo,
  +is_v4c: Bool, +c64: U32, +tmp0: U32, +tmp1: U32, +sav_l: U32, +i32_base: U32, +pc: U32, +it0: U32, +it1: U32,
  +p32_start: U32, +v32_start: U32, +pf32: U32, +vf32: U32, ala: WasmLocAcc) -> ByteBuf:
  WasmLocAcc{_, +arr_end, _, _, +arr_base} = ala
  +v4_ai = opt_if(V4ArrInfo, is_v4c, _ => V4ArrNo{},
    _ => v4a_check(fid, arity, sf_ok, has_loop, lh, n_blks, bmap, blks, arr_org, arr_base, vk))
  +is_v4a = v4a_is_yes(v4_ai)
  +rem_l = arr_end
  +idx_l = U32.add(arr_end, 1)
  +lane_l = U32.add(arr_end, 2)
  +i32_end = Bool.pick(U32, is_v4c, U32.add(arr_end, 3), arr_end)
  +c32 = U32.sub(i32_end, i32_base)
  +cf32 = U32.add(pf32, vf32)
  +v128_base = U32.add(i32_end, cf32)
  +cv128 = Bool.pick(U32, is_v4a, U32.add(nr, 1), 0)
  +vz_l = U32.add(v128_base, nr)
  +vl0 = wasm_assign_plocs(U32.to_nat(arity), 0, vk, p32_start, i32_end, RVEmpty{})
  +vloc = wasm_apply_vlocs(U32.to_nat(U32.sub(nr, arity)), arity, vk, sidx, arity, v32_start,
    U32.add(i32_end, pf32), vl0)
  +ctx: WasmFnCtx = WasmFnCtx{fid, arity, tmp0, tmp1, pc, it0, it1, fn_map, bmap, n_blks, entry_idx,
    vk, vloc, arr_org, arr_base, heap_byte, cmap}
  b0 = wasm_emit_locals_hdr(c64, c32, cf32, cv128)
  +mode = Bool.pick(U32, U32.is_zero(n_blks), 4,
    Bool.pick(U32, is_v4c, 1, Bool.pick(U32, is_v4a, 2, Bool.pick(U32, sf_ok, 3, 0))))
  b1 = w_if(U32.is_zero(n_blks), b0, x => x,
    x => wasm_emit_param_unbox(U32.to_nat(arity), 0, vk, vloc,
      wasm_emit_arr_inits(U32.to_nat(arity), 0, arr_base, x)))
  wasm_emit_fn_body(mode, ctx, blks, arity, n_blks, entry_idx, pc, has_loop, lh, v4_ci,
    rem_l, idx_l, lane_l, sav_l, v4_ai, v128_base, vz_l, b1)

def wasm_compile_fn_k1(+fn_map: RaVec<U32>, +v4_map: RaVec<U32>, +heap_byte: U32, +fid: U32, +arity: U32, +nr: U32,
  +blks: List<&2, IrBlock>, +n_blks: U32, +bmap: RaVec<U32>, +entry_idx: U32, +vk: RaVec<U32>, +cmap: RaVec<U32>,
  ast: WasmArrSt, sfi: WasmSfInfo, pk: WasmLocAcc, lk: WasmLocAcc) -> ByteBuf:
  WasmArrSt{+arr_org, arr_used, arr_bad} = ast
  WasmSfInfo{+sf_ok0, +has_loop, +lh} = sfi
  WasmLocAcc{_, +p32, +pf32, _, _} = pk
  WasmLocAcc{+v64, +v32, +vf32, +sidx, _} = lk
  +sf_ok = Bool.and(Bool.and(sf_ok0, U32.is_zero(entry_idx)),
    Bool.or(Bool.not(has_loop), Bool.or(U32.is_zero(lh), wasm_sf_pre_ok(lh, bmap, blks, 0))))
  +v4_ci = v4_check_caller(fid, arity, sf_ok, has_loop, lh, n_blks, bmap, blks, v4_map)
  +is_v4c = v4_ci_is_yes(v4_ci)
  +c64 = U32.add(v64, Bool.pick(U32, is_v4c, 3, 2))
  +tmp0 = U32.add(arity, v64)
  +tmp1 = U32.add(tmp0, 1)
  +sav_l = U32.add(tmp0, 2)
  +i32_base = U32.add(arity, c64)
  +pc = i32_base
  +it0 = U32.add(i32_base, 1)
  +it1 = U32.add(i32_base, 2)
  +p32_start = U32.add(i32_base, 3)
  +v32_start = U32.add(p32_start, p32)
  wasm_compile_fn_k2(fn_map, heap_byte, fid, arity, nr, blks, n_blks, bmap, entry_idx, vk, sidx, arr_org, cmap, sf_ok,
    has_loop, lh, v4_ci, is_v4c, c64, tmp0, tmp1, sav_l, i32_base, pc, it0, it1, p32_start, v32_start, pf32, vf32,
    wasm_assign_arr_locs(U32.to_nat(arity), 0, arr_used, arr_bad, U32.add(v32_start, v32), RVEmpty{}))

def wasm_cmap_init(n: Nat, +p: U32, m: RaVec<U32>) -> RaVec<U32>:
  match n:
    case 0n: m
    case 1n+r: wasm_cmap_init(r, U32.add(p, 1), ra_vec_set(U32, 8n, p, 65537, m))

def wasm_cmap_kill(ds: List<&2, U32>, m: RaVec<U32>) -> RaVec<U32>:
  match ds:
    case Nil{}: m
    case Con{d, t}: wasm_cmap_kill(t, ra_vec_set(U32, 8n, d, 65537, m))

def wasm_cmap_ops(ops: List<&2, IrOp>, +m: RaVec<U32>) -> RaVec<U32>:
  match ops:
    case Nil{}: m
    case Con{IConst{+d, +v}, t}:
      +cur = ra_vec_get(U32, 8n, 0, d, m)
      +tag = U32.add(v, 1)
      +ok = Bool.and(U32.is_lt(v, 65536), Bool.or(U32.is_zero(cur), U32.is_eq(cur, tag)))
      wasm_cmap_ops(t, ra_vec_set(U32, 8n, d, Bool.pick(U32, ok, tag, 65537), m))
    case Con{op, t}: wasm_cmap_ops(t, wasm_cmap_kill(opt_op_dsts(op), m))

def wasm_cmap_blks(blks: List<&2, IrBlock>, m: RaVec<U32>) -> RaVec<U32>:
  match blks:
    case Nil{}: m
    case Con{IrBlock{_, ops, _}, t}: wasm_cmap_blks(t, wasm_cmap_ops(ops, m))

def wasm_rotl0_ops(+zm: RaVec<U32>, ops: List<&2, IrOp>, acc: List<&2, IrOp>) -> List<&2, IrOp>:
  match ops:
    case Nil{}: b5k_list_rev(IrOp, acc)
    case Con{IBin{+d, 16, +l, +r}, t}:
      op1 = Bool.pick(IrOp, U32.is_eq(ra_vec_get(U32, 8n, 0, r, zm), 1), ICopy{d, l}, IBin{d, 16, l, r})
      wasm_rotl0_ops(zm, t, Con{op1, acc})
    case Con{op, t}: wasm_rotl0_ops(zm, t, Con{op, acc})

def wasm_rotl0_blks(+zm: RaVec<U32>, blks: List<&2, IrBlock>, acc: List<&2, IrBlock>) -> List<&2, IrBlock>:
  match blks:
    case Nil{}: b5k_list_rev(IrBlock, acc)
    case Con{IrBlock{bid, ops, term}, t}:
      wasm_rotl0_blks(zm, t, Con{IrBlock{bid, wasm_rotl0_ops(zm, ops, Nil{}), term}, acc})

def wasm_compile_fn(fn_map: RaVec<U32>, v4_map: RaVec<U32>, heap_byte: U32, f: IrFn) -> ByteBuf:
  IrFn{+fid, _, +arity, +nregs, _, _, _, blks0} = f
  +blks1 = wasm_rpo_blks(blks0)
  +nr = U32.max(arity, nregs)
  +n_blks = b5k_list_len(IrBlock, blks1)
  +bmap = wasm_build_bmap(blks1, 0, RVEmpty{})
  +entry_idx = wasm_blk_idx(bmap, 0)
  +uk = wk_scan_uses_blks(blks1, RVEmpty{})
  +vk0 = Bool.pick(RaVec<U32>, U32.is_zero(fid), RVEmpty{}, wk_seed_params(U32.to_nat(arity), 0, uk, RVEmpty{}))
  +vk = wk_scan_defs_blks(arity, uk, blks1, vk0)
  +cm = wasm_cmap_blks(blks1, wasm_cmap_init(U32.to_nat(arity), 0, RVEmpty{}))
  +blks = wasm_rotl0_blks(cm, blks1, Nil{})
  wasm_compile_fn_k1(fn_map, v4_map, heap_byte, fid, arity, nr, blks, n_blks, bmap, entry_idx, vk, cm,
    wa_scan_blks(fid, arity, blks, WasmArrSt{wa_init_org(U32.to_nat(arity), 0, RVEmpty{}), RVEmpty{}, RVEmpty{}}),
    wasm_sf_scan(fid, entry_idx, bmap, blks, 0, WasmSfInfo{True{}, False{}, 0}),
    wasm_count_kinds(U32.to_nat(arity), 0, vk, 0, 0, 0),
    wasm_pack_vlocs(arity, bmap, blks, vk))

# --- Module Sections Assembly ---

def wasm_build_fn_map(fns: List<&2, IrFn>, +idx: U32, m: RaVec<U32>) -> RaVec<U32>:
  match fns:
    case Nil{}: m
    case Con{IrFn{fid, _, _, _, _, _, _, _}, t}:
      wasm_build_fn_map(t, U32.add(idx, 1), ra_vec_set(U32, 9n, fid, U32.add(30, idx), m))

def wasm_max_arity(fns: List<&2, IrFn>, +acc: U32) -> U32:
  match fns:
    case Nil{}: acc
    case Con{IrFn{_, _, ar, _, _, _, _, _}, t}: wasm_max_arity(t, U32.max(acc, ar))

def wasm_emit_fn_types(n: Nat, +k: U32, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+p:
      wasm_emit_fn_types(p, U32.add(k, 1),
        bb_emit_u8(bb_emit_u8(wasm_emit_rep(U32.to_nat(k), 126, wasm_uleb(bb_emit_u8(b, 96), k)), 1), 126))

def wasm_sec_types(+max_ar: U32) -> ByteBuf:
  +n_ar = U32.add(U32.max(max_ar, 2), 1)
  b0 = wasm_uleb(bb_new(), U32.add(8, n_ar))
  # Type 0: () -> ()
  b1 = bb_emit_u8(bb_emit_u8(bb_emit_u8(b0, 96), 0), 0)
  # Type 1: (i64) -> ()
  b2 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(b1, 96), 1), 126), 0)
  # Type 2: (i64, i32, i32, i32, i32) -> ()
  b3 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(b2, 96), 5), 126), 127),
    127), 127), 127), 0)
  # Type 3: (i32) -> ()
  b4 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(b3, 96), 1), 127), 0)
  # Type 4: (i32, f32, f32) -> f32
  b5 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(b4, 96), 3), 127), 125), 125), 1),
    125)
  # Type 5: (f32) -> i64
  b6 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(b5, 96), 1), 125), 1), 126)
  # Type 6: (i32) -> i32
  b7 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(b6, 96), 1), 127), 1), 127)
  # Type 7: (i32, i32) -> ()
  b8 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(b7, 96), 2), 127), 127), 0)
  # Type 8 + k: (i64 x k) -> i64
  wasm_emit_fn_types(U32.to_nat(n_ar), 0, b8)

def wasm_imp_fn(b: ByteBuf, nm: String, tidx: U32) -> ByteBuf:
  wasm_uleb(bb_emit_u8(wasm_emit_name(wasm_emit_name(b, "env"), nm), 0), tidx)

def wasm_sec_imports() -> ByteBuf:
  b0 = wasm_uleb(bb_new(), 16)
  b1 = wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(b0, "print_str", 1), "print_err", 1),
    "print_result", 2), "fail", 3), "exit", 3)
  b2 = wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(b1, "f32_op", 4), "f32_show", 5), "io_now", 8),
    "f32_read", 9), "io_args", 8)
  wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(b2, "file_open", 10), "file_read", 10),
    "file_size", 9), "file_write", 10), "file_write_bytes", 10), "file_close", 9)

def wasm_emit_fn_tidxs(fns: List<&2, IrFn>, b: ByteBuf) -> ByteBuf:
  match fns:
    case Nil{}: b
    case Con{IrFn{_, _, ar, _, _, _, _, _}, t}: wasm_emit_fn_tidxs(t, wasm_uleb(b, U32.add(8, ar)))

def wasm_emit_v4_tidxs(n: Nat, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+p: wasm_emit_v4_tidxs(p, wasm_uleb(b, 7))

def wasm_sec_funcs(fns: List<&2, IrFn>, n_fns: U32, +n_v4: U32) -> ByteBuf:
  b0 = wasm_uleb(bb_new(), U32.add(U32.add(14, n_fns), n_v4))
  # 16:alloc 17:free 18:keep 19:sink 20:take 21:anew 22:acln 23:ndm 24:ncmp 25:main 26:acat 27:aslc 28:acow 29:aatm
  b1 = wasm_uleb(wasm_uleb(wasm_uleb(wasm_uleb(wasm_uleb(b0, 6), 7), 1), 1), 3)
  b2 = wasm_uleb(wasm_uleb(wasm_uleb(wasm_uleb(wasm_uleb(b1, 10), 9), 10), 10), 0)
  b3 = wasm_uleb(wasm_uleb(wasm_uleb(wasm_uleb(b2, 10), 10), 9), 13)
  wasm_emit_v4_tidxs(U32.to_nat(n_v4), wasm_emit_fn_tidxs(fns, b3))

def wasm_sec_table() -> ByteBuf:
  # 1 funcref table, min=3 entries (0=unused, 1=__b5k_io_run, 2=__b5k_io_cont)
  bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 112), 0), 3)

def wasm_sec_memory(init_pages: U32) -> ByteBuf:
  # 1 memory, min=init_pages, growable
  wasm_uleb(bb_emit_u8(bb_emit_u8(bb_new(), 1), 0), init_pages)

def wasm_emit_mut_i32(b: ByteBuf, v: U32) -> ByteBuf:
  wi_end(wi_i32c(bb_emit_u8(bb_emit_u8(b, 127), 1), v))

def wasm_sec_globals(heap_word: U32, heap_lim: U32) -> ByteBuf:
  # 10 mutable i32 globals: 0=$heap_ptr, 1..8=$fl0..$fl7, 9=$heap_lim
  b0 = wasm_emit_mut_i32(bb_emit_u8(bb_new(), 10), heap_word)
  b1 = wasm_emit_mut_i32(wasm_emit_mut_i32(wasm_emit_mut_i32(wasm_emit_mut_i32(b0, 0), 0), 0), 0)
  b2 = wasm_emit_mut_i32(wasm_emit_mut_i32(wasm_emit_mut_i32(wasm_emit_mut_i32(b1, 0), 0), 0), 0)
  wasm_emit_mut_i32(b2, heap_lim)

def wasm_sec_exports() -> ByteBuf:
  b0 = wasm_uleb(bb_new(), 3)
  b1 = wasm_uleb(bb_emit_u8(wasm_emit_name(b0, "memory"), 2), 0)
  b2 = wasm_uleb(bb_emit_u8(wasm_emit_name(b1, "main"), 0), 25)
  wasm_uleb(bb_emit_u8(wasm_emit_name(b2, "rt_alloc"), 0), 16)

def wasm_sec_elems(+fn_map: RaVec<U32>) -> ByteBuf:
  # Active segment: table 0, offset 0, 3 entries: [fn(0), fn(1), fn(2)]
  b0 = wasm_uleb(wi_end(wi_i32c(bb_emit_u8(bb_emit_u8(bb_new(), 1), 0), 0)), 3)
  wasm_uleb(wasm_uleb(wasm_uleb(b0, wasm_fn_idx(fn_map, 0)), wasm_fn_idx(fn_map, 1)), wasm_fn_idx(fn_map, 2))

def wasm_emit_fn_bodies(+fn_map: RaVec<U32>, +v4_map: RaVec<U32>, +heap_byte: U32, fns: List<&2, IrFn>,
  b: ByteBuf) -> ByteBuf:
  match fns:
    case Nil{}: b
    case Con{f, t}:
      wasm_emit_fn_bodies(fn_map, v4_map, heap_byte, t,
        wasm_emit_body(b, wasm_compile_fn(fn_map, v4_map, heap_byte, f)))

def wasm_emit_v4_bodies(hs: List<&2, V4LoopInfo>, b: ByteBuf) -> ByteBuf:
  match hs:
    case Nil{}: b
    case Con{h, t}: wasm_emit_v4_bodies(t, wasm_emit_body(b, wasm_body_v4_helper(h)))

def wasm_sec_code(fn_map: RaVec<U32>, v4_map: RaVec<U32>, v4_hs: List<&2, V4LoopInfo>, n_v4: U32,
  fns: List<&2, IrFn>, n_fns: U32, +main_wfn: U32, main_pure: Bool, d_ptr: U32, d_len: U32, n_ptr: U32, n_len: U32,
  +heap_word: U32, +heap_byte: U32, sink_base: U32) -> ByteBuf:
  b0 = wasm_uleb(bb_new(), U32.add(U32.add(14, n_fns), n_v4))
  b1 = wasm_emit_body(wasm_emit_body(wasm_emit_body(wasm_emit_body(wasm_emit_body(b0,
    wasm_body_rt_alloc()), wasm_body_rt_free()), wasm_body_rt_keep(heap_word)),
    wasm_body_rt_sink(heap_word, sink_base)), wasm_body_rt_take_post(heap_byte))
  b2 = wasm_emit_body(wasm_emit_body(wasm_emit_body(wasm_emit_body(b1,
    wasm_body_rt_arr_new(heap_word)), wasm_body_rt_arr_clone()),
    wasm_body_rt_nat_divmod()), wasm_body_rt_nat_cmp())
  b3 = wasm_emit_body(b2, opt_if(ByteBuf, main_pure,
    _ => wasm_body_main_pure(main_wfn, d_ptr, d_len, n_ptr, n_len), _ => wasm_body_main_io(main_wfn)))
  b4 = wasm_emit_body(wasm_emit_body(wasm_emit_body(wasm_emit_body(b3,
    wasm_body_rt_arr_concat()), wasm_body_rt_arr_slice()),
    wasm_body_rt_arr_cow(heap_byte)), wasm_body_rt_arr_atomic())
  wasm_emit_v4_bodies(v4_hs, wasm_emit_fn_bodies(fn_map, v4_map, heap_byte, fns, b4))

# --- Static Data Segment Builder ---

def wasm_emit_statics_go(xs: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  match xs:
    case Nil{}: b
    case Con{+x, t}:
      +is_hi = U32.is_ge(x, 2147483648)
      +is_nil = U32.is_eq(x, 2147483648)
      lo = Bool.pick(U32, is_hi, Bool.pick(U32, is_nil, 0, U32.add(512, U32.sub(x, 2147483649))), x)
      hi = Bool.pick(U32, is_hi, Bool.pick(U32, is_nil, 16777216, 33554688), 0)
      wasm_emit_statics_go(t, bb_emit_u64(b, lo, hi))

def wasm_emit_u32_arr(xs: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  match xs:
    case Nil{}: b
    case Con{x, t}: wasm_emit_u32_arr(t, bb_emit_u32(b, x))

def wasm_emit_cstrs(xs: List<&2, String>, b: ByteBuf) -> ByteBuf:
  match xs:
    case Nil{}: b
    case Con{s, t}: wasm_emit_cstrs(t, bb_emit_cstr(b, s))

def wasm_sec_data(+blob: ByteBuf) -> ByteBuf:
  # 1 active data segment at memory 0, byte offset 4096
  b0 = wi_end(wi_i32c(bb_emit_u8(bb_emit_u8(bb_new(), 1), 0), 4096))
  wasm_append_bb(wasm_uleb(b0, bb_len(blob)), blob)

# --- Top-Level Entry Point ---

def wasm_emit_prog_k(+fns: List<&2, IrFn>, statics: List<&2, U32>, +main_fid: U32, +main_pure: Bool,
  +show_desc: List<&2, U32>, show_names: List<&2, String>, +n_fns: U32, max_ar: U32, +fn_map: RaVec<U32>,
  v4sr: V4ScanRes) -> ByteBuf:
  V4ScanRes{v4_map, +v4_hs, _} = v4sr
  +n_v4 = b5k_list_len(V4LoopInfo, v4_hs)
  +main_wfn = wasm_fn_idx(fn_map, main_fid)
  +d0 = wasm_emit_statics_go(statics, bb_new())
  +d_ptr = U32.add(4096, bb_len(d0))
  +d_len = b5k_u32_list_len(show_desc)
  +d1 = wasm_emit_u32_arr(show_desc, d0)
  +n_ptr = U32.add(4096, bb_len(d1))
  +d2 = wasm_emit_cstrs(show_names, d1)
  +n_len = U32.sub(U32.add(4096, bb_len(d2)), n_ptr)
  +end_byte = U32.add(4096, bb_len(d2))
  +sink_base = U32.max(65536, U32.and(U32.add(end_byte, 63), U32.sub(0, 64)))
  +heap_byte = U32.add(sink_base, 131072)
  +heap_word = U32.shrn(heap_byte, 3n)
  +init_pages = U32.max(16, U32.add(U32.shrn(U32.add(heap_byte, 65535), 16n), 4))
  # Magic \0asm + version 1
  m0 = bb_emit_u32(bb_emit_u32(bb_new(), 1836278016), 1)
  m1 = wasm_emit_sec(m0, 1, wasm_sec_types(max_ar))
  m2 = wasm_emit_sec(m1, 2, wasm_sec_imports())
  m3 = wasm_emit_sec(m2, 3, wasm_sec_funcs(fns, n_fns, n_v4))
  m4 = wasm_emit_sec(m3, 4, wasm_sec_table())
  m5 = wasm_emit_sec(m4, 5, wasm_sec_memory(init_pages))
  m6 = wasm_emit_sec(m5, 6, wasm_sec_globals(heap_word, U32.shln(init_pages, 13n)))
  m7 = wasm_emit_sec(m6, 7, wasm_sec_exports())
  m8 = wasm_emit_sec(m7, 9, wasm_sec_elems(fn_map))
  m9 = wasm_emit_sec(m8, 10, wasm_sec_code(fn_map, v4_map, v4_hs, n_v4, fns, n_fns, main_wfn, main_pure, d_ptr, d_len,
    n_ptr, n_len, heap_word, heap_byte, sink_base))
  wasm_emit_sec(m9, 11, wasm_sec_data(d2))

def wasm_emit_prog(prog: IrProg) -> ByteBuf:
  IrProg{+fns, _, statics, main_fid, +main_pure, _, +show_desc_in, show_names} = prog
  +show_desc = Bool.pick(List<&2, U32>, Bool.and(main_pure, U32.is_zero(b5k_u32_list_len(show_desc_in))),
    Con{0, Nil{}}, show_desc_in)
  +n_fns = b5k_list_len(IrFn, fns)
  +max_ar = wasm_max_arity(fns, 5)
  +fn_map = wasm_build_fn_map(fns, 0, RVEmpty{})
  wasm_emit_prog_k(fns, statics, main_fid, main_pure, show_desc, show_names, n_fns, max_ar, fn_map,
    v4_scan_fns(fns, V4ScanRes{RVEmpty{}, Nil{}, U32.add(30, n_fns)}))

def wasm_emit_module(is_o2: Bool, +prog0: IrProg) -> ByteBuf:
  wasm_emit_prog(opt_if(IrProg, is_o2, _ => b5k_opt(prog0), _ => prog0))
