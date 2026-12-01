# bend5_wasm/wasm.bend — Pure-Bend WebAssembly MVP Binary Backend (IrProg -> .wasm)
# =================================================================================
# Linear memory layout:
#   0..4095       : reserved guard
#   4096..        : static string image (word 512..), then show_desc (u32[]), show_names (cstr[])
#   heap_start    : bump-allocated 64-bit word heap (global 0 = $heap_ptr word index)
#
# Function index table:
#   0..9          : env imports (print_str, print_err, print_result, fail, exit,
#                                f32_op, f32_show, io_now, f32_read, io_args)
#   10            : $rt_alloc(words: i32) -> i32
#   11            : $rt_arr_new(depth: i64, init: i64) -> i64
#   12            : $rt_arr_clone(arr: i64) -> i64
#   13            : $rt_nat_divmod(a: i64, b: i64) -> i64
#   14            : $rt_nat_cmp(a: i64, b: i64) -> i64
#   15            : $wasm_main() -> ()  [exported as "main"]
#   16 + idx      : compiled IrFn #idx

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
def wi_i32_store(b: ByteBuf, off: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(bb_emit_u8(b, 54), 2), off)
def wi_i64_store(b: ByteBuf, off: U32) -> ByteBuf: wasm_uleb(bb_emit_u8(bb_emit_u8(b, 55), 3), off)
def wi_block(b: ByteBuf) -> ByteBuf: bb_emit_u8(bb_emit_u8(b, 2), 64)
def wi_loop(b: ByteBuf) -> ByteBuf: bb_emit_u8(bb_emit_u8(b, 3), 64)
def wi_if(b: ByteBuf) -> ByteBuf: bb_emit_u8(bb_emit_u8(b, 4), 64)
def wi_if_i32(b: ByteBuf) -> ByteBuf: bb_emit_u8(bb_emit_u8(b, 4), 127)
def wi_if_i64(b: ByteBuf) -> ByteBuf: bb_emit_u8(bb_emit_u8(b, 4), 126)
def wi_else(b: ByteBuf) -> ByteBuf: bb_emit_u8(b, 5)
def wi_end(b: ByteBuf) -> ByteBuf: bb_emit_u8(b, 11)

# --- Runtime Function Bodies (10..15) ---

# Func 10: $rt_alloc(words: i32) -> i32
# Locals: 0=words(i32), 1=ptr(i32), 2=next(i32), 3=need_bytes(i32), 4=cur_pages(i32), 5=need_pages(i32)
def wasm_body_rt_alloc() -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 5), 127)
  b1 = wi_lset(wi_gget(b0, 0), 1)
  b2 = wi_lset(wi_u8(wi_lget(wi_lget(b1, 1), 0), 106), 2)
  b3 = wi_lset(wi_u8(wi_i32c(wi_lget(b2, 2), 3), 116), 3)
  b4 = wi_lset(bb_emit_u8(wi_u8(b3, 63), 0), 4)
  b5 = wi_if(wi_u8(wi_u8(wi_i32c(wi_lget(wi_lget(b4, 3), 4), 16), 116), 75))
  b6 = wi_lset(wi_u8(wi_lget(wi_u8(wi_i32c(wi_u8(wi_i32c(wi_lget(b5, 3), 65535), 106), 16), 118), 4), 107), 5)
  b7 = wi_if(wi_u8(wi_i32c(wi_lget(b6, 5), 16), 73))
  b8 = wi_end(wi_lset(wi_i32c(b7, 16), 5))
  b9 = wi_end(wi_u8(bb_emit_u8(wi_u8(wi_lget(b8, 5), 64), 0), 26))
  wi_end(wi_lget(wi_gset(wi_lget(b9, 2), 0), 1))

# Func 11: $rt_arr_new(depth: i64, init: i64) -> i64
# Locals: 0=depth(i64), 1=init(i64), 2=d(i32), 3=len(i32), 4=ptr(i32), 5=i(i32)
def wasm_body_rt_arr_new() -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 4), 127)
  b1 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_lget(b0, 0), 167), 31), 113), 2)
  b2 = wi_lset(wi_u8(wi_lget(wi_i32c(b1, 1), 2), 116), 3)
  b3 = wi_lset(wi_call(wi_lget(b2, 3), 10), 4)
  b4 = wi_loop(wi_block(wi_lset(wi_i32c(b3, 0), 5)))
  b5 = wi_br_if(wi_u8(wi_lget(wi_lget(b4, 5), 3), 79), 1)
  b6 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b5, 4), 5), 106), 3), 116), 1), 0)
  b7 = wi_end(wi_end(wi_br(wi_lset(wi_u8(wi_i32c(wi_lget(b6, 5), 1), 106), 5), 0)))
  b8 = wi_u8(wi_u8(wi_i64c(wi_u8(wi_lget(wi_i64c2(b7, 0, 100663296), 2), 173), 40), 134), 132)
  wi_end(wi_u8(wi_u8(wi_lget(b8, 4), 173), 132))

# Func 12: $rt_arr_clone(arr: i64) -> i64
# Locals: 0=arr(i64), 1=d(i32), 2=len(i32), 3=src(i32), 4=dst(i32), 5=i(i32)
def wasm_body_rt_arr_clone() -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 5), 127)
  b1 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(b0, 0), 40), 136), 167), 31), 113), 1)
  b2 = wi_lset(wi_u8(wi_lget(wi_i32c(b1, 1), 1), 116), 2)
  b3 = wi_lset(wi_u8(wi_lget(b2, 0), 167), 3)
  b4 = wi_lset(wi_call(wi_lget(b3, 2), 10), 4)
  b5 = wi_loop(wi_block(wi_lset(wi_i32c(b4, 0), 5)))
  b6 = wi_br_if(wi_u8(wi_lget(wi_lget(b5, 5), 2), 79), 1)
  b7 = wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b6, 4), 5), 106), 3), 116)
  b8 = wi_i64_store(wi_i64_load(wi_u8(wi_i32c(wi_u8(wi_lget(wi_lget(b7, 3), 5), 106), 3), 116), 0), 0)
  b9 = wi_end(wi_end(wi_br(wi_lset(wi_u8(wi_i32c(wi_lget(b8, 5), 1), 106), 5), 0)))
  b10 = wi_u8(wi_u8(wi_i64c(wi_u8(wi_lget(wi_i64c2(b9, 0, 100663296), 1), 173), 40), 134), 132)
  wi_end(wi_u8(wi_u8(wi_lget(b10, 4), 173), 132))

# Func 13: $rt_nat_divmod(a: i64, b: i64) -> i64 (Tuple{q, r}, cid=6)
# Locals: 0=a(i64), 1=b(i64), 2=q(i64), 3=r(i64), 4=ptr(i32)
def wasm_body_rt_nat_divmod() -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 2), 2), 126), 1), 127)
  b1 = wi_if(wi_u8(wi_lget(b0, 1), 80))
  b2 = wi_else(wi_lset(wi_i64c(wi_lset(wi_i64c(b1, 0), 2), 0), 3))
  b3 = wi_lset(wi_u8(wi_lget(wi_lget(b2, 0), 1), 128), 2)
  b4 = wi_end(wi_lset(wi_u8(wi_lget(wi_lget(b3, 0), 1), 130), 3))
  b5 = wi_lset(wi_call(wi_i32c(b4, 2), 10), 4)
  b6 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_lget(b5, 4), 3), 116), 2), 0)
  b7 = wi_i64_store(wi_lget(wi_u8(wi_i32c(wi_lget(b6, 4), 3), 116), 3), 8)
  # Tuple tag: 0x02 << 56 | 6 << 40 => hi = 0x02000600 = 33555968
  wi_end(wi_u8(wi_u8(wi_lget(wi_i64c2(b7, 0, 33555968), 4), 173), 132))

# Func 14: $rt_nat_cmp(a: i64, b: i64) -> i64 (LT=15, EQ=16, GT=17)
def wasm_body_rt_nat_cmp() -> ByteBuf:
  b0 = bb_emit_u8(bb_new(), 0)
  b1 = wi_if(wi_u8(wi_lget(wi_lget(b0, 0), 1), 84))
  b2 = wi_end(wi_u8(wi_i64c2(b1, 0, 16781056), 15))
  b3 = wi_if(wi_u8(wi_lget(wi_lget(b2, 0), 1), 86))
  b4 = wi_end(wi_u8(wi_i64c2(b3, 0, 16781568), 15))
  wi_end(wi_i64c2(b4, 0, 16781312))

# Func 15: $wasm_main() -> ()
def wasm_body_main_pure(main_wfn: U32, d_ptr: U32, d_len: U32, n_ptr: U32, n_len: U32) -> ByteBuf:
  b0 = bb_emit_u8(bb_new(), 0)
  b1 = wi_call(b0, main_wfn)
  wi_end(wi_call(wi_i32c(wi_i32c(wi_i32c(wi_i32c(b1, d_ptr), d_len), n_ptr), n_len), 2))

# IO trampoline locals: 0=clo(i64), 1=arg(i64), 2=eff(i64), 3=ptr(i32), 4=fid(i32), 5=cid(i32), 6=eptr(i32)
def wasm_body_main_io(main_wfn: U32) -> ByteBuf:
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 2), 3), 126), 4), 127)
  b1 = wi_lset(wi_i64c(wi_lset(wi_call(b0, main_wfn), 0), 0), 1)
  b2 = wi_loop(wi_block(b1))
  b3 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_lget(b2, 0), 167), 3), 116), 3)
  b4 = wi_lset(wi_u8(wi_i64_load(wi_lget(b3, 3), 0), 167), 4)
  # call_indirect type 9 = (i64, i64) -> i64, table 0
  b5 = wi_lset(bb_emit_u8(wi_op1(wi_lget(wi_lget(wi_i64_load(wi_lget(b4, 3), 8), 1), 4), 17, 9), 0), 2)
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
  # unknown effect -> env.fail(cid); break
  wi_end(wi_end(wi_end(wi_br(wi_call(wi_lget(b17, 5), 3), 1))))

# --- IrFn Codegen Context & Helpers ---

type WasmFnCtx is Data:
  WasmFnCtx{cur_fid: U32, arity: U32, tmp0: U32, tmp1: U32, pc: U32, it0: U32, it1: U32,
    fn_map: RaVec<U32>, blk_map: RaVec<U32>, n_blks: U32, entry_idx: U32}

def wasm_fn_idx(fn_map: RaVec<U32>, +fid: U32) -> U32:
  ra_vec_get(U32, 9n, U32.add(16, fid), fid, fn_map)

def wasm_blk_idx(blk_map: RaVec<U32>, +bid: U32) -> U32:
  ra_vec_get(U32, 8n, 0, bid, blk_map)

def wasm_emit_lgets(vs: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  match vs:
    case Nil{}: b
    case Con{v, t}: wasm_emit_lgets(t, wi_lget(b, v))

def wasm_emit_lsets_rev(n: Nat, +i: U32, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+p: wasm_emit_lsets_rev(p, U32.sub(i, 1), wi_lset(b, i))

def wasm_emit_store_fields(+base_it: U32, fs: List<&2, U32>, +off: U32, b: ByteBuf) -> ByteBuf:
  match fs:
    case Nil{}: b
    case Con{f, t}:
      wasm_emit_store_fields(base_it, t, U32.add(off, 8), wi_i64_store(wi_lget(wi_lget(b, base_it), f), off))

def wasm_emit_load_fields(+base_it: U32, ds: List<&2, U32>, +off: U32, b: ByteBuf) -> ByteBuf:
  match ds:
    case Nil{}: b
    case Con{d, t}:
      wasm_emit_load_fields(base_it, t, U32.add(off, 8), wi_lset(wi_i64_load(wi_lget(b, base_it), off), d))

# Compute byte address of arr[idx] into $it0:
#   mask = (1 << ((arr >>> 40) & 31)) - 1
#   $it0 = (i32.wrap(arr) + (i32.wrap(idx) & mask)) << 3
def wasm_emit_arr_addr(+it0: U32, +a: U32, idx: U32, b: ByteBuf) -> ByteBuf:
  b1 = wi_u8(wi_lget(b, a), 167)
  b2 = wi_u8(wi_lget(b1, idx), 167)
  b3 = wi_u8(wi_i32c(wi_u8(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(wi_i32c(b2, 1), a), 40), 136), 167), 31), 113),
    116), 1), 107)
  wi_lset(wi_u8(wi_i32c(wi_u8(wi_u8(b3, 113), 106), 3), 116), it0)

# --- IrOp Emission ---

def wasm_emit_ibin_u32(+op: U32, +lhs: U32, +rhs: U32, b: ByteBuf) -> ByteBuf:
  match op:
    case 3:
      b1 = wi_if_i32(wi_u8(wi_u8(wi_lget(b, rhs), 167), 69))
      b2 = wi_else(wi_i32c(b1, 0))
      wi_u8(wi_end(wi_u8(wi_u8(wi_lget(wi_u8(wi_lget(b2, lhs), 167), rhs), 167), 110)), 173)
    case 4:
      b1 = wi_if_i32(wi_u8(wi_u8(wi_lget(b, rhs), 167), 69))
      b2 = wi_else(wi_u8(wi_lget(b1, lhs), 167))
      wi_u8(wi_end(wi_u8(wi_u8(wi_lget(wi_u8(wi_lget(b2, lhs), 167), rhs), 167), 112)), 173)
    case _:
      +wop = Bool.pick(U32, U32.is_zero(op), 106,
        Bool.pick(U32, U32.is_eq(op, 1), 107,
        Bool.pick(U32, U32.is_eq(op, 2), 108,
        Bool.pick(U32, U32.is_eq(op, 5), 113,
        Bool.pick(U32, U32.is_eq(op, 6), 114,
        Bool.pick(U32, U32.is_eq(op, 7), 115,
        Bool.pick(U32, U32.is_eq(op, 8), 116,
        Bool.pick(U32, U32.is_eq(op, 9), 118, 119))))))))
      wi_u8(wi_u8(wi_u8(wi_lget(wi_u8(wi_lget(b, lhs), 167), rhs), 167), wop), 173)

def wasm_emit_ibin(dst: U32, +op: U32, +lhs: U32, +rhs: U32, b: ByteBuf) -> ByteBuf:
  match op:
    case 14: wi_lset(wi_u8(wi_lget(wi_lget(b, lhs), rhs), 124), dst)
    case 15: wi_lset(wi_u8(wi_lget(wi_lget(b, lhs), rhs), 125), dst)
    case 10:
      wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(wi_u8(wi_u8(wi_lget(b, lhs), 167), 190), rhs), 167), 190), 146),
        188), 173), dst)
    case 11:
      wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(wi_u8(wi_u8(wi_lget(b, lhs), 167), 190), rhs), 167), 190), 147),
        188), 173), dst)
    case 12:
      wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(wi_u8(wi_u8(wi_lget(b, lhs), 167), 190), rhs), 167), 190), 148),
        188), 173), dst)
    case 13:
      wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(wi_u8(wi_u8(wi_lget(b, lhs), 167), 190), rhs), 167), 190), 149),
        188), 173), dst)
    case _: wi_lset(wasm_emit_ibin_u32(op, lhs, rhs, b), dst)

def wasm_emit_f2u(+src: U32, b: ByteBuf) -> ByteBuf:
  # Safe F32 -> U32: if f >= 0.0 && f < 4294967296.0 (0x4F800000 = 1333788672) then trunc_f32_u else 0
  c0 = wi_u8(wi_u8(wi_i32c(wi_u8(wi_u8(wi_lget(b, src), 167), 190), 0), 190), 96)
  c1 = wi_u8(wi_u8(wi_i32c(wi_u8(wi_u8(wi_lget(c0, src), 167), 190), 1333788672), 190), 93)
  b2 = wi_if_i32(wi_u8(c1, 113))
  b3 = wi_else(wi_u8(wi_u8(wi_u8(wi_lget(b2, src), 167), 190), 169))
  wi_u8(wi_end(wi_i32c(b3, 0)), 173)

def wasm_emit_iun(dst: U32, uop: U32, src: U32, b: ByteBuf) -> ByteBuf:
  match uop:
    case 0: wi_lset(wi_u8(wi_u8(wi_u8(wi_lget(wi_i32c(b, 0), src), 167), 107), 173), dst)
    case 1: wi_lset(wi_u8(wi_u8(wasm_sleb_i32_neg1(wi_u8(wi_u8(wi_lget(b, src), 167), 65)), 115), 173), dst)
    case 2: wi_lset(wi_u8(wi_u8(wi_i32c(wi_u8(wi_lget(b, src), 167), 2147483648), 115), 173), dst)
    case 3: wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(b, src), 167), 190), 145), 188), 173), dst)
    case 4: wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(b, src), 167), 179), 188), 173), dst)
    case _: wi_lset(wasm_emit_f2u(src, b), dst)

def wasm_emit_icmp(+dst: U32, +cop: U32, +lhs: U32, +rhs: U32, b: ByteBuf) -> ByteBuf:
  w_if(U32.is_ge(cop, 6), b,
    x => wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(wi_u8(wi_u8(wi_lget(x, lhs), 167), 190), rhs), 167), 190),
      Bool.pick(U32, U32.is_eq(cop, 6), 91,
        Bool.pick(U32, U32.is_eq(cop, 7), 92,
        Bool.pick(U32, U32.is_eq(cop, 8), 93,
        Bool.pick(U32, U32.is_eq(cop, 9), 95,
        Bool.pick(U32, U32.is_eq(cop, 10), 94, 96)))))), 173), dst),
    x => wi_lset(wi_u8(wi_u8(wi_lget(wi_lget(x, lhs), rhs),
      Bool.pick(U32, U32.is_zero(cop), 81,
        Bool.pick(U32, U32.is_eq(cop, 1), 82,
        Bool.pick(U32, U32.is_eq(cop, 2), 84,
        Bool.pick(U32, U32.is_eq(cop, 3), 88,
        Bool.pick(U32, U32.is_eq(cop, 4), 86, 90)))))), 173), dst))

def wasm_emit_ctor(+it0: U32, +it1: U32, dst: U32, +cid: U32, fields: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  match fields:
    case Nil{}:
      wi_lset(wi_i64c2(b, 0, U32.or(16777216, U32.shln(cid, 8n))), dst)
    case +fs:
      +cnt = b5k_u32_list_len(fs)
      b1 = wi_lset(wi_u8(wi_i32c(wi_ltee(wi_call(wi_i32c(b, cnt), 10), it0), 3), 116), it1)
      b2 = wasm_emit_store_fields(it1, fs, 0, b1)
      wi_lset(wi_u8(wi_u8(wi_lget(wi_i64c2(b2, 0, U32.or(33554432, U32.shln(cid, 8n))), it0), 173), 132), dst)

def wasm_emit_closure(+it0: U32, +it1: U32, dst: U32, fid: U32, +caps: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  +cnt = b5k_u32_list_len(caps)
  b1 = wi_lset(wi_u8(wi_i32c(wi_ltee(wi_call(wi_i32c(b, U32.add(cnt, 1)), 10), it0), 3), 116), it1)
  b2 = wi_i64_store(wi_i64c(wi_lget(b1, it1), fid), 0)
  b3 = wasm_emit_store_fields(it1, caps, 8, b2)
  wi_lset(wi_u8(wi_u8(wi_lget(wi_i64c2(b3, 0, U32.or(67108864, U32.shln(cnt, 8n))), it0), 173), 132), dst)

def wasm_emit_f32_math(aop: U32, dst: U32, args: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  match aop args:
    case 150 Con{a, _}: wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(b, a), 167), 190), 142), 188), 173), dst)
    case 151 Con{a, _}: wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(b, a), 167), 190), 141), 188), 173), dst)
    case 152 Con{a, _}: wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(b, a), 167), 190), 143), 188), 173), dst)
    case 153 Con{a, _}: wi_lset(wi_u8(wi_u8(wi_u8(wi_u8(wi_u8(wi_lget(b, a), 167), 190), 139), 188), 173), dst)
    case _ Con{a, Con{b2, _}}:
      b1 = wi_u8(wi_u8(wi_lget(wi_u8(wi_u8(wi_lget(wi_i32c(b, aop), a), 167), 190), b2), 167), 190)
      wi_lset(wi_u8(wi_u8(wi_call(b1, 5), 188), 173), dst)
    case _ Con{a, Nil{}}:
      b1 = wi_u8(wi_i32c(wi_u8(wi_u8(wi_lget(wi_i32c(b, aop), a), 167), 190), 0), 190)
      wi_lset(wi_u8(wi_u8(wi_call(b1, 5), 188), 173), dst)
    case _ _: wi_lset(wi_i64c(b, 0), dst)

def wasm_emit_arrop(+it0: U32, +aop: U32, dsts: List<&2, U32>, args: List<&2, U32>, b: ByteBuf) -> ByteBuf:
  match aop dsts args:
    case 71 Con{dst, _} Con{d, Con{v, _}}: wi_lset(wi_call(wi_lget(wi_lget(b, d), v), 11), dst)
    case 72 Con{da, Con{dv, _}} Con{+a, Con{i, _}}:
      b1 = wi_lset(wi_lget(b, a), da)
      wi_lset(wi_i64_load(wi_lget(wasm_emit_arr_addr(it0, a, i, b1), it0), 0), dv)
    case 78 Con{dv, _} Con{a, Con{i, _}}:
      wi_lset(wi_i64_load(wi_lget(wasm_emit_arr_addr(it0, a, i, b), it0), 0), dv)
    case 73 Con{da, _} Con{+a, Con{i, Con{v, _}}}:
      wi_lset(wi_lget(wi_i64_store(wi_lget(wi_lget(wasm_emit_arr_addr(it0, a, i, b), it0), v), 0), a), da)
    case 79 Con{da, _} Con{+a, Con{i, Con{v, _}}}:
      wi_lset(wi_lget(wi_i64_store(wi_lget(wi_lget(wasm_emit_arr_addr(it0, a, i, b), it0), v), 0), a), da)
    case 74 Con{da, Con{dold, _}} Con{+a, Con{i, Con{v, _}}}:
      b1 = wasm_emit_arr_addr(it0, a, i, b)
      b2 = wi_lset(wi_i64_load(wi_lget(b1, it0), 0), dold)
      wi_lset(wi_lget(wi_i64_store(wi_lget(wi_lget(b2, it0), v), 0), a), da)
    case 75 Con{da, Con{dsz, _}} Con{+a, _}:
      b1 = wi_lset(wi_lget(b, a), da)
      wi_lset(wi_u8(wi_u8(wi_u8(wi_i32c(wi_u8(wi_u8(wi_i64c(wi_lget(wi_i32c(b1, 1), a), 40), 136), 167), 31), 113),
        116), 173), dsz)
    case 76 Con{da, Con{dcl, _}} Con{+a, _}:
      wi_lset(wi_call(wi_lget(wi_lset(wi_lget(b, a), da), a), 12), dcl)
    case 80 Con{da, _} Con{+a, Con{i, Con{v, _}}}:
      b1 = wasm_emit_arr_addr(it0, a, i, b)
      b2 = wi_i64_store(wi_u8(wi_u8(wi_u8(wi_lget(wi_u8(wi_i64_load(wi_lget(wi_lget(b1, it0), it0), 0), 167), v), 167),
        106), 173), 0)
      wi_lset(wi_lget(b2, a), da)
    case 81 Con{da, _} Con{+a, Con{i, Con{v, _}}}:
      b1 = wasm_emit_arr_addr(it0, a, i, b)
      b2 = wi_i64_store(wi_u8(wi_u8(wi_u8(wi_lget(wi_u8(wi_i64_load(wi_lget(wi_lget(b1, it0), it0), 0), 167), v), 167),
        107), 173), 0)
      wi_lset(wi_lget(b2, a), da)
    case 160 Con{dst, _} Con{a, _}:
      wi_lset(wi_call(wi_u8(wi_u8(wi_lget(b, a), 167), 190), 6), dst)
    case 161 Con{dst, _} Con{a, _}:
      wi_lset(wi_call(wi_lget(b, a), 8), dst)
    case 162 Con{dst, _} Con{a, Con{c, _}}: wi_lset(wi_u8(wi_lget(wi_lget(b, a), c), 124), dst)
    case 163 Con{dst, _} Con{+a, Con{+c, _}}:
      b1 = wi_if_i64(wi_u8(wi_lget(wi_lget(b, a), c), 86))
      b2 = wi_else(wi_u8(wi_lget(wi_lget(b1, a), c), 125))
      wi_lset(wi_end(wi_i64c(b2, 0)), dst)
    case 164 Con{dst, _} Con{a, Con{c, _}}: wi_lset(wi_u8(wi_lget(wi_lget(b, a), c), 126), dst)
    case 165 Con{dst, _} Con{a, _}: wi_lset(wi_u8(wi_i64c(wi_lget(b, a), 1), 134), dst)
    case 166 Con{dst, _} Con{a, Con{c, _}}: wi_lset(wi_call(wi_lget(wi_lget(b, a), c), 14), dst)
    case 167 Con{dst, _} Con{a, Con{c, _}}: wi_lset(wi_u8(wi_u8(wi_lget(wi_lget(b, a), c), 84), 173), dst)
    case 170 Con{dst, _} Con{a, Con{c, _}}: wi_lset(wi_call(wi_lget(wi_lget(b, a), c), 13), dst)
    case 186 Con{dst, _} Con{a, _}: wi_lset(wi_u8(wi_u8(wi_u8(wi_lget(b, a), 181), 188), 173), dst)
    case _ Con{+dst, _} xs:
      w_if(Bool.and(U32.is_ge(aop, 137), U32.is_le(aop, 156)), b,
        x => wasm_emit_f32_math(aop, dst, xs, x), x => wi_lset(wi_i64c(x, 0), dst))
    case _ _ _: b

def wasm_emit_lut_go(vals: List<&2, U32>, +iv: U32, +dst: U32, +idx: U32, b: ByteBuf) -> ByteBuf:
  match vals:
    case Nil{}: b
    case Con{v, t}:
      b1 = wi_end(wi_lset(wi_i64c(wi_if(wi_u8(wi_i64c(wi_lget(b, iv), idx), 81)), v), dst))
      wasm_emit_lut_go(t, iv, dst, U32.add(idx, 1), b1)

def wasm_emit_op(+ctx: WasmFnCtx, op: IrOp, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{_, _, _, _, _, +it0, +it1, fn_map, _, _, _} = ctx
  match op:
    case IConst{dst, val}: wi_lset(wi_i64c(b, val), dst)
    case IFlt{dst, bits}: wi_lset(wi_i64c(b, bits), dst)
    case ICopy{dst, src}: wi_lset(wi_lget(b, src), dst)
    case IBin{dst, bop, lhs, rhs}: wasm_emit_ibin(dst, bop, lhs, rhs, b)
    case IUn{dst, uop, src}: wasm_emit_iun(dst, uop, src, b)
    case ICmp{dst, cop, lhs, rhs}: wasm_emit_icmp(dst, cop, lhs, rhs, b)
    case ICallDirect{dst, fid, args}: wi_lset(wi_call(wasm_emit_lgets(args, b), wasm_fn_idx(fn_map, fid)), dst)
    case ICallClosure{dst, fid, caps}: wasm_emit_closure(it0, it1, dst, fid, caps, b)
    case IApply{dst, clo, arg}: wi_lset(wi_call(wi_lget(wi_lget(b, clo), arg), wasm_fn_idx(fn_map, 0)), dst)
    case ICtor{dst, cid, fields}: wasm_emit_ctor(it0, it1, dst, cid, fields, b)
    case ITake{dsts, src}:
      match dsts:
        case Nil{}: b
        case ds:
          b1 = wi_lset(wi_u8(wi_i32c(wi_u8(wi_lget(b, src), 167), 3), 116), it0)
          wasm_emit_load_fields(it0, ds, 0, b1)
    case ITag{dst, src}: wi_lset(wi_u8(wi_i64c(wi_u8(wi_i64c(wi_lget(b, src), 40), 136), 65535), 131), dst)
    case IKeep{dst, src}: wi_lset(wi_lget(b, src), dst)
    case ISink{_}: b
    case IReuse{dst, _, cid, fields}: wasm_emit_ctor(it0, it1, dst, cid, fields, b)
    case IStatic{dst, idx}: wi_lset(wi_i64_load(wi_i32c(b, U32.add(4096, U32.mul(idx, 8))), 0), dst)
    case IArrOp{dsts, aop, args}: wasm_emit_arrop(it0, aop, dsts, args, b)
    case IAlloca{dst, +words}:
      wi_lset(wi_u8(wi_u8(wi_i32c(wi_call(wi_i32c(b, Bool.pick(U32, U32.is_zero(words), 1, words)), 10), 3), 116),
        173), dst)
    case ILoad{+dst, +base, +off}:
      w_if(U32.is_ge(off, 65536), b,
        x => wi_lset(wi_u8(wi_i32_load(wi_u8(wi_lget(x, base), 167), U32.mul(U32.sub(off, 65536), 4)), 173), dst),
        x => wi_lset(wi_i64_load(wi_u8(wi_lget(x, base), 167), U32.mul(off, 8)), dst))
    case IStore{+base, +off, +val}:
      w_if(U32.is_ge(off, 65536), b,
        x => wi_i32_store(wi_u8(wi_lget(wi_u8(wi_lget(x, base), 167), val), 167), U32.mul(U32.sub(off, 65536), 4)),
        x => wi_i64_store(wi_lget(wi_u8(wi_lget(x, base), 167), val), U32.mul(off, 8)))
    case IMutField{obj, cidx, val}:
      b1 = wi_u8(wi_i32c(wi_u8(wi_lget(b, obj), 167), 3), 116)
      wi_i64_store(wi_lget(b1, val), U32.mul(U32.and(cidx, 15), 8))
    case ILut{+dst, iv, dv, vals}:
      wasm_emit_lut_go(vals, iv, dst, 0, wi_lset(wi_i64c(b, dv), dst))
    case IFail{code}: wi_u8(wi_call(wi_i32c(b, code), 3), 0)

def wasm_emit_ops(+ctx: WasmFnCtx, ops: List<&2, IrOp>, b: ByteBuf) -> ByteBuf:
  match ops:
    case Nil{}: b
    case Con{op, t}: wasm_emit_ops(ctx, t, wasm_emit_op(ctx, op, b))

# --- IrTerm Emission ---

def wasm_emit_sw_arms(arms: List<&2, IrSwitchArm>, +blk_map: RaVec<U32>, +pc: U32, +scrut: U32, +br_if_d: U32,
  b: ByteBuf) -> ByteBuf:
  match arms:
    case Nil{}: b
    case Con{IrArm{tag, tgt}, t}:
      b1 = wi_if(wi_u8(wi_i64c(wi_lget(b, scrut), tag), 81))
      b2 = wi_end(wi_br(wi_lset(wi_i32c(b1, wasm_blk_idx(blk_map, tgt)), pc), br_if_d))
      wasm_emit_sw_arms(t, blk_map, pc, scrut, br_if_d, b2)

def wasm_emit_term(+ctx: WasmFnCtx, +br_d: U32, term: IrTerm, b: ByteBuf) -> ByteBuf:
  WasmFnCtx{+cur_fid, +arity, _, _, +pc, _, _, fn_map, blk_map, _, +entry_idx} = ctx
  match term:
    case TJmp{tgt}: wi_br(wi_lset(wi_i32c(b, wasm_blk_idx(blk_map, tgt)), pc), br_d)
    case TBr{cond, thn, els}:
      b1 = wi_u8(wi_u8(wi_lget(wi_i32c(wi_i32c(b, wasm_blk_idx(blk_map, els)), wasm_blk_idx(blk_map, thn)), cond), 80),
        27)
      wi_br(wi_lset(b1, pc), br_d)
    case TSwitch{scrut, arms, db}:
      b1 = wasm_emit_sw_arms(arms, blk_map, pc, scrut, U32.add(br_d, 1),
        wi_lset(wi_i32c(b, wasm_blk_idx(blk_map, db)), pc))
      wi_br(b1, br_d)
    case TRet{val}: wi_u8(wi_lget(b, val), 15)
    case TTailCall{+fid, +args}:
      w_if(U32.is_eq(fid, cur_fid), b,
        x => wi_br(wi_lset(wi_i32c(wasm_emit_lsets_rev(U32.to_nat(arity), U32.sub(arity, 1), wasm_emit_lgets(args, x)),
          entry_idx), pc), br_d),
        x => wi_u8(wi_call(wasm_emit_lgets(args, x), wasm_fn_idx(fn_map, fid)), 15))
    case TFail{code}: wi_u8(wi_call(wi_i32c(b, code), 3), 0)

# --- Block-Dispatcher Loop for IrFn ---

def wasm_build_bmap(blks: List<&2, IrBlock>, +idx: U32, m: RaVec<U32>) -> RaVec<U32>:
  match blks:
    case Nil{}: m
    case Con{IrBlock{bid, _, _}, t}: wasm_build_bmap(t, U32.add(idx, 1), ra_vec_set(U32, 8n, bid, idx, m))

def wasm_emit_open_blks(n: Nat, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+p: wasm_emit_open_blks(p, wi_block(b))

def wasm_emit_br_tbl_idx(n: Nat, +i: U32, b: ByteBuf) -> ByteBuf:
  match n:
    case 0n: b
    case 1n+p: wasm_emit_br_tbl_idx(p, U32.add(i, 1), wasm_uleb(b, i))

def wasm_emit_blk_bodies(blks: List<&2, IrBlock>, +ctx: WasmFnCtx, +k: U32, +n_blks: U32, b: ByteBuf) -> ByteBuf:
  match blks:
    case Nil{}: b
    case Con{IrBlock{_, ops, term}, t}:
      +br_d = U32.sub(U32.sub(n_blks, 1), k)
      b1 = wasm_emit_term(ctx, br_d, term, wasm_emit_ops(ctx, ops, wi_end(b)))
      wasm_emit_blk_bodies(t, ctx, U32.add(k, 1), n_blks, b1)

def wasm_compile_fn(fn_map: RaVec<U32>, f: IrFn) -> ByteBuf:
  IrFn{fid, _, +arity, +nregs, _, _, _, +blks} = f
  +nr = U32.max(arity, nregs)
  +extra_i64 = U32.add(U32.sub(nr, arity), 2)
  +tmp0 = nr
  +tmp1 = U32.add(nr, 1)
  +pc = U32.add(nr, 2)
  +it0 = U32.add(nr, 3)
  +it1 = U32.add(nr, 4)
  +n_blks = b5k_list_len(IrBlock, blks)
  +bmap = wasm_build_bmap(blks, 0, RVEmpty{})
  +entry_idx = wasm_blk_idx(bmap, 0)
  +ctx: WasmFnCtx = WasmFnCtx{fid, arity, tmp0, tmp1, pc, it0, it1, fn_map, bmap, n_blks, entry_idx}
  # Locals header: 2 groups: (extra_i64 x i64), (3 x i32: pc, it0, it1)
  b0 = bb_emit_u8(bb_emit_u8(bb_emit_u8(wasm_uleb(bb_emit_u8(bb_new(), 2), extra_i64), 126), 3), 127)
  w_if(U32.is_zero(n_blks), b0, x => wi_end(wi_i64c(x, 0)),
    x => wi_end(wi_u8(wi_end(wasm_emit_blk_bodies(blks, ctx, 0, n_blks,
      wasm_uleb(wasm_emit_br_tbl_idx(U32.to_nat(n_blks), 0,
        wasm_uleb(wi_u8(wi_lget(wasm_emit_open_blks(U32.to_nat(n_blks),
          wi_loop(wi_lset(wi_i32c(x, entry_idx), pc))), pc), 14), n_blks)), 0))), 0)))

# --- Module Sections Assembly ---

def wasm_build_fn_map(fns: List<&2, IrFn>, +idx: U32, m: RaVec<U32>) -> RaVec<U32>:
  match fns:
    case Nil{}: m
    case Con{IrFn{fid, _, _, _, _, _, _, _}, t}:
      wasm_build_fn_map(t, U32.add(idx, 1), ra_vec_set(U32, 9n, fid, U32.add(16, idx), m))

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
  b0 = wasm_uleb(bb_new(), U32.add(7, n_ar))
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
  # Type 7 + k: (i64 x k) -> i64
  wasm_emit_fn_types(U32.to_nat(n_ar), 0, b7)

def wasm_imp_fn(b: ByteBuf, nm: String, tidx: U32) -> ByteBuf:
  wasm_uleb(bb_emit_u8(wasm_emit_name(wasm_emit_name(b, "env"), nm), 0), tidx)

def wasm_sec_imports() -> ByteBuf:
  b0 = wasm_uleb(bb_new(), 10)
  b1 = wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(b0, "print_str", 1), "print_err", 1),
    "print_result", 2), "fail", 3), "exit", 3)
  wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(wasm_imp_fn(b1, "f32_op", 4), "f32_show", 5), "io_now", 7),
    "f32_read", 8), "io_args", 7)

def wasm_emit_fn_tidxs(fns: List<&2, IrFn>, b: ByteBuf) -> ByteBuf:
  match fns:
    case Nil{}: b
    case Con{IrFn{_, _, ar, _, _, _, _, _}, t}: wasm_emit_fn_tidxs(t, wasm_uleb(b, U32.add(7, ar)))

def wasm_sec_funcs(fns: List<&2, IrFn>, n_fns: U32) -> ByteBuf:
  b0 = wasm_uleb(bb_new(), U32.add(6, n_fns))
  # 10:$rt_alloc(6), 11:$rt_arr_new(9), 12:$rt_arr_clone(8), 13:$rt_nat_divmod(9), 14:$rt_nat_cmp(9), 15:$wasm_main(0)
  b1 = wasm_uleb(wasm_uleb(wasm_uleb(wasm_uleb(wasm_uleb(wasm_uleb(b0, 6), 9), 8), 9), 9), 0)
  wasm_emit_fn_tidxs(fns, b1)

def wasm_sec_table() -> ByteBuf:
  # 1 funcref table, min=3 entries (0=unused, 1=__b5k_io_run, 2=__b5k_io_cont)
  bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 112), 0), 3)

def wasm_sec_memory() -> ByteBuf:
  # 1 memory, min=16 pages (1 MiB), growable
  wasm_uleb(bb_emit_u8(bb_emit_u8(bb_new(), 1), 0), 16)

def wasm_sec_globals(heap_word: U32) -> ByteBuf:
  # Global 0: (mut i32) = heap_word
  wi_end(wi_i32c(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(), 1), 127), 1), heap_word))

def wasm_sec_exports() -> ByteBuf:
  b0 = wasm_uleb(bb_new(), 3)
  b1 = wasm_uleb(bb_emit_u8(wasm_emit_name(b0, "memory"), 2), 0)
  b2 = wasm_uleb(bb_emit_u8(wasm_emit_name(b1, "main"), 0), 15)
  wasm_uleb(bb_emit_u8(wasm_emit_name(b2, "rt_alloc"), 0), 10)

def wasm_sec_elems(+fn_map: RaVec<U32>) -> ByteBuf:
  # Active segment: table 0, offset 0, 3 entries: [fn(0), fn(1), fn(2)]
  b0 = wasm_uleb(wi_end(wi_i32c(bb_emit_u8(bb_emit_u8(bb_new(), 1), 0), 0)), 3)
  wasm_uleb(wasm_uleb(wasm_uleb(b0, wasm_fn_idx(fn_map, 0)), wasm_fn_idx(fn_map, 1)), wasm_fn_idx(fn_map, 2))

def wasm_emit_fn_bodies(+fn_map: RaVec<U32>, fns: List<&2, IrFn>, b: ByteBuf) -> ByteBuf:
  match fns:
    case Nil{}: b
    case Con{f, t}: wasm_emit_fn_bodies(fn_map, t, wasm_emit_body(b, wasm_compile_fn(fn_map, f)))

def wasm_sec_code(fn_map: RaVec<U32>, fns: List<&2, IrFn>, n_fns: U32, +main_wfn: U32, main_pure: Bool,
  d_ptr: U32, d_len: U32, n_ptr: U32, n_len: U32) -> ByteBuf:
  b0 = wasm_uleb(bb_new(), U32.add(6, n_fns))
  b1 = wasm_emit_body(wasm_emit_body(wasm_emit_body(wasm_emit_body(wasm_emit_body(b0,
    wasm_body_rt_alloc()), wasm_body_rt_arr_new()), wasm_body_rt_arr_clone()),
    wasm_body_rt_nat_divmod()), wasm_body_rt_nat_cmp())
  b2 = wasm_emit_body(b1, opt_if(ByteBuf, main_pure,
    _ => wasm_body_main_pure(main_wfn, d_ptr, d_len, n_ptr, n_len), _ => wasm_body_main_io(main_wfn)))
  wasm_emit_fn_bodies(fn_map, fns, b2)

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

def wasm_emit_prog(prog: IrProg) -> ByteBuf:
  IrProg{+fns, _, statics, +main_fid, +main_pure, _, +show_desc_in, show_names} = prog
  +show_desc = Bool.pick(List<&2, U32>, Bool.and(main_pure, U32.is_zero(b5k_u32_list_len(show_desc_in))),
    Con{0, Nil{}}, show_desc_in)
  +n_fns = b5k_list_len(IrFn, fns)
  +max_ar = wasm_max_arity(fns, 2)
  +fn_map = wasm_build_fn_map(fns, 0, RVEmpty{})
  +main_wfn = wasm_fn_idx(fn_map, main_fid)
  +d0 = wasm_emit_statics_go(statics, bb_new())
  +d_ptr = U32.add(4096, bb_len(d0))
  +d_len = b5k_u32_list_len(show_desc)
  +d1 = wasm_emit_u32_arr(show_desc, d0)
  +n_ptr = U32.add(4096, bb_len(d1))
  +d2 = wasm_emit_cstrs(show_names, d1)
  +n_len = U32.sub(U32.add(4096, bb_len(d2)), n_ptr)
  +end_byte = U32.add(4096, bb_len(d2))
  +heap_byte = U32.max(65536, U32.and(U32.add(end_byte, 63), U32.sub(0, 64)))
  +heap_word = U32.shrn(heap_byte, 3n)
  # Magic \0asm + version 1
  m0 = bb_emit_u32(bb_emit_u32(bb_new(), 1836278016), 1)
  m1 = wasm_emit_sec(m0, 1, wasm_sec_types(max_ar))
  m2 = wasm_emit_sec(m1, 2, wasm_sec_imports())
  m3 = wasm_emit_sec(m2, 3, wasm_sec_funcs(fns, n_fns))
  m4 = wasm_emit_sec(m3, 4, wasm_sec_table())
  m5 = wasm_emit_sec(m4, 5, wasm_sec_memory())
  m6 = wasm_emit_sec(m5, 6, wasm_sec_globals(heap_word))
  m7 = wasm_emit_sec(m6, 7, wasm_sec_exports())
  m8 = wasm_emit_sec(m7, 9, wasm_sec_elems(fn_map))
  m9 = wasm_emit_sec(m8, 10, wasm_sec_code(fn_map, fns, n_fns, main_wfn, main_pure, d_ptr, d_len, n_ptr, n_len))
  wasm_emit_sec(m9, 11, wasm_sec_data(d2))

def wasm_emit_module(is_o2: Bool, +prog0: IrProg) -> ByteBuf:
  wasm_emit_prog(opt_if(IrProg, is_o2, _ => b5k_opt(prog0), _ => prog0))
