import Base
# s5_embench_depthconv: Quantized int8 depthwise 2D convolution from Embench-IoT depthconv/depthconv.c
# IH=16, IW=16, CH=8, FH=3, FW=3, OH=14, OW=14, ROUNDS=200, FNV-1a U32 checksum over output.

type U64 is Type:
  W64{+hi: U32, +lo: U32}

type ConvSt is Type:
  CS{inp: Array<U32>, flt: Array<U32>, out: Array<U32>, +acc: U32}

type AccSt is Type:
  AS{inp: Array<U32>, flt: Array<U32>, +sum: U32}

type ChkSt is Type:
  CK{out: Array<U32>, +acc: U32}

def neg32(+x: U32) -> U32:
  U32.sub(0, x)

def mul32x32(+a: U32, +b: U32) -> U64:
  +a0 = U32.and(a, 65535)
  +a1 = U32.shrn(a, 16n)
  +b0 = U32.and(b, 65535)
  +b1 = U32.shrn(b, 16n)
  +p00 = U32.mul(a0, b0)
  +p01 = U32.mul(a0, b1)
  +p10 = U32.mul(a1, b0)
  +p11 = U32.mul(a1, b1)
  +mid1 = U32.add(U32.shrn(p00, 16n), U32.and(p01, 65535))
  +mid2 = U32.add(mid1, U32.and(p10, 65535))
  +lo = U32.or(U32.and(p00, 65535), U32.shln(U32.and(mid2, 65535), 16n))
  +hi = U32.add(U32.add(p11, U32.shrn(p01, 16n)), U32.add(U32.shrn(p10, 16n), U32.shrn(mid2, 16n)))
  W64{hi, lo}

# Exact signed (x * 1152862902LL + (1LL << 37)) >> 38
def qmult_pos(p: U64) -> U32:
  W64{+hi, +lo} = p
  # add 1<<37 = (hi += 32, lo += 0)
  +hi1 = U32.add(hi, 32)
  U32.shrn(hi1, 6n)

def qmult_neg(p: U64) -> U32:
  W64{+hi, +lo} = p
  # signed value is -p; (-p + (1<<37)) >> 38
  # two's complement of (hi, lo):
  +nlo = neg32(lo)
  +br = Bool.pick(U32, U32.is_eq(lo, 0), 0, 1)
  +nhi = U32.sub(neg32(hi), br)
  # add (1<<37) => nhi += 32
  +nhi1 = U32.add(nhi, 32)
  # arithmetic shift right by 38 = shift nhi1 right by 6 with sign extension
  +s = U32.shrn(nhi1, 6n)
  Bool.pick(U32, U32.is_ge(nhi1, 2147483648), U32.or(s, 4227858432), s)

def qmult_branch(is_neg: Bool, +x: U32) -> U32:
  match is_neg:
    case True{}:
      qmult_neg(mul32x32(neg32(x), 1152862902))
    case False{}:
      qmult_pos(mul32x32(x, 1152862902))

def clamp_i8(+x: U32) -> U32:
  # signed clamp to [-128, 127], return as uint8 (x & 255)
  +is_neg = U32.is_ge(x, 2147483648)
  +c1 = Bool.pick(U32, is_neg, Bool.pick(U32, U32.is_lt(x, 4294967168), 4294967168, x), Bool.pick(U32, U32.is_gt(x, 127), 127, x))
  U32.and(c1, 255)

def init_inp(+rem: Nat, +i: U32, inp: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      inp
    case 1n+p:
      +v = U32.sub(U32.and(U32.add(U32.mul(i, 37), 13), 255), 128)
      init_inp(p, U32.inc(i), Array.set(U32, inp, i, v))

def init_flt(+rem: Nat, +i: U32, flt: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      flt
    case 1n+p:
      +v = U32.sub(U32.and(U32.add(U32.mul(i, 53), 7), 127), 64)
      init_flt(p, U32.inc(i), Array.set(U32, flt, i, v))

def acc_s2(+ival: U32, +sum: U32, inp: Array<U32>, r: Array<U32> & U32) -> AccSt:
  (flt, +fval) = r
  AS{inp, flt, U32.add(sum, U32.mul(fval, U32.add(ival, 128)))}

def acc_s1(+fidx: U32, +sum: U32, r: Array<U32> & U32, flt: Array<U32>) -> AccSt:
  (inp, +ival) = r
  acc_s2(ival, sum, inp, Array.get(U32, flt, fidx))

def fx_loop(+rem: Nat, +oy: U32, +ox: U32, +ch: U32, +fy: U32, +fx: U32, ast: AccSt) -> AccSt:
  match rem:
    case 0n:
      ast
    case 1n+p:
      AS{inp, flt, +sum} = ast
      +iy = U32.add(oy, fy)
      +ix = U32.add(ox, fx)
      +iidx = U32.add(U32.shln(U32.add(U32.shln(iy, 4n), ix), 3n), ch)
      +fidx = U32.add(U32.shln(U32.add(U32.mul(fy, 3), fx), 3n), ch)
      fx_loop(p, oy, ox, ch, fy, U32.inc(fx), acc_s1(fidx, sum, Array.get(U32, inp, iidx), flt))

def fy_loop(+rem: Nat, +oy: U32, +ox: U32, +ch: U32, +fy: U32, ast: AccSt) -> AccSt:
  match rem:
    case 0n:
      ast
    case 1n+p:
      fy_loop(p, oy, ox, ch, U32.inc(fy), fx_loop(3n, oy, ox, ch, fy, 0, ast))

def ch_pack(+oidx: U32, +ch: U32, out: Array<U32>, +acc: U32, ast: AccSt) -> ConvSt:
  AS{inp, flt, +sum} = ast
  +bias = U32.sub(U32.mul(ch, 19), 50)
  +s1 = U32.add(sum, bias)
  +q = qmult_branch(U32.is_ge(s1, 2147483648), s1)
  CS{inp, flt, Array.set(U32, out, oidx, clamp_i8(q)), acc}

def ch_loop(+rem: Nat, +oy: U32, +ox: U32, +ch: U32, st: ConvSt) -> ConvSt:
  match rem:
    case 0n:
      st
    case 1n+p:
      CS{inp, flt, out, +acc} = st
      +oidx = U32.add(U32.shln(U32.add(U32.mul(oy, 14), ox), 3n), ch)
      ch_loop(p, oy, ox, U32.inc(ch), ch_pack(oidx, ch, out, acc, fy_loop(3n, oy, ox, ch, 0, AS{inp, flt, 0})))

def ox_loop(+rem: Nat, +oy: U32, +ox: U32, st: ConvSt) -> ConvSt:
  match rem:
    case 0n:
      st
    case 1n+p:
      ox_loop(p, oy, U32.inc(ox), ch_loop(8n, oy, ox, 0, st))

def oy_loop(+rem: Nat, +oy: U32, st: ConvSt) -> ConvSt:
  match rem:
    case 0n:
      st
    case 1n+p:
      oy_loop(p, U32.inc(oy), ox_loop(14n, oy, 0, st))

def chk_step(+acc: U32, r: Array<U32> & U32) -> ChkSt:
  (out, +v) = r
  CK{out, U32.xor(U32.mul(acc, 16777619), v)}

def chk_loop(+rem: Nat, +i: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n:
      ck
    case 1n+p:
      CK{out, +acc} = ck
      chk_loop(p, U32.add(i, 16), chk_step(acc, Array.get(U32, out, i)))

def rr_fin(inp: Array<U32>, flt: Array<U32>, ck: ChkSt) -> ConvSt:
  CK{out, +acc1} = ck
  CS{inp, flt, out, acc1}

def rr_after_conv(st: ConvSt) -> ConvSt:
  CS{inp, flt, out, +acc} = st
  rr_fin(inp, flt, chk_loop(98n, 0, CK{out, acc}))

def run_rounds(+rem: Nat, +r: U32, st: ConvSt) -> U32:
  match rem:
    case 0n:
      CS{inp, flt, out, +acc} = st
      acc
    case 1n+p:
      CS{inp, flt, out, +acc} = st
      inp1 = Array.set(U32, inp, 0, U32.sub(U32.and(r, 127), 64))
      run_rounds(p, U32.inc(r), rr_after_conv(oy_loop(14n, 0, CS{inp1, flt, out, acc})))

def main() -> U32:
  inp = init_inp(2048n, 0, Array.new(U32, 11n, 0))
  flt = init_flt(72n, 0, Array.new(U32, 7n, 0))
  out = Array.new(U32, 11n, 0)
  run_rounds(200n, 0, CS{inp, flt, out, 2166136261})
