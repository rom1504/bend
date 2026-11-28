import Base
# s1_embench_aha_mont64: 64-bit Montgomery modular multiplication from Embench-IoT aha-mont64/mont64.c
# Uses compact register-file Array<U32> (<= 5 args per function) for clean 64/128-bit arithmetic. ROUNDS = 4000.

type U64 is Type:
  W64{+hi: U32, +lo: U32}

type U128 is Type:
  W128{+h1: U32, +h0: U32, +l1: U32, +l0: U32}

type ModSt is Type:
  MS{+xh: U32, +xl: U32, +yh: U32, +yl: U32}

type GcdSt is Type:
  GS{reg: Array<U32>}

def bool_or(a: Bool, b: Bool) -> Bool:
  match a:
    case True{}:
      True{}
    case False{}:
      b

def bool_and(a: Bool, b: Bool) -> Bool:
  match a:
    case True{}:
      b
    case False{}:
      False{}

def bool_not(a: Bool) -> Bool:
  match a:
    case True{}:
      False{}
    case False{}:
      True{}

def u64_add(+ahi: U32, +alo: U32, +bhi: U32, +blo: U32) -> U64:
  +lo = U32.add(alo, blo)
  +c = Bool.pick(U32, U32.is_lt(lo, alo), 1, 0)
  W64{U32.add(U32.add(ahi, bhi), c), lo}

def u64_sub(+ahi: U32, +alo: U32, +bhi: U32, +blo: U32) -> U64:
  +lo = U32.sub(alo, blo)
  +br = Bool.pick(U32, U32.is_lt(alo, blo), 1, 0)
  W64{U32.sub(U32.sub(ahi, bhi), br), lo}

def u64_lt_eq(eqh: Bool, +alo: U32, +blo: U32) -> Bool:
  match eqh:
    case True{}:
      U32.is_lt(alo, blo)
    case False{}:
      False{}

def u64_lt_go(lth: Bool, +ahi: U32, +alo: U32, +bhi: U32, +blo: U32) -> Bool:
  match lth:
    case True{}:
      True{}
    case False{}:
      u64_lt_eq(U32.is_eq(ahi, bhi), alo, blo)

def u64_lt(+ahi: U32, +alo: U32, +bhi: U32, +blo: U32) -> Bool:
  u64_lt_go(U32.is_lt(ahi, bhi), ahi, alo, bhi, blo)

def u64_ge(+ahi: U32, +alo: U32, +bhi: U32, +blo: U32) -> Bool:
  bool_not(u64_lt(ahi, alo, bhi, blo))

def u64_eq(+ahi: U32, +alo: U32, +bhi: U32, +blo: U32) -> Bool:
  bool_and(U32.is_eq(ahi, bhi), U32.is_eq(alo, blo))

def u64_sub_if(cond: Bool, +ah: U32, +al: U32, +bh: U32, +bl: U32) -> U64:
  match cond:
    case True{}:
      u64_sub(ah, al, bh, bl)
    case False{}:
      W64{ah, al}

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

def mulul64_s5(+w0: U32, +t2l: U32, +t2h: U32, s1: U64) -> U128:
  W64{+s1h, +s1l} = s1
  +lo = U32.add(s1l, t2h)
  +c = Bool.pick(U32, U32.is_lt(lo, s1l), 1, 0)
  W128{U32.add(s1h, c), lo, t2l, w0}

def mulul64_s4(+w0: U32, +t1h: U32, +t2l: U32, +t2h: U32, p11: U64) -> U128:
  W64{+p11h, +p11l} = p11
  mulul64_s5(w0, t2l, t2h, u64_add(p11h, p11l, 0, t1h))

def mulul64_s3(+w0: U32, +t1h: U32, +u1: U32, +v1: U32, t2: U64) -> U128:
  W64{+t2h, +t2l} = t2
  mulul64_s4(w0, t1h, t2l, t2h, mul32x32(u1, v1))

def mulul64_s2b(+w0: U32, +t1h: U32, +t1l: U32, +u1: U32, +v1: U32, p01: U64) -> U128:
  W64{+p01h, +p01l} = p01
  mulul64_s3(w0, t1h, u1, v1, u64_add(p01h, p01l, 0, t1l))

def mulul64_s2(+w0: U32, +u0: U32, +u1: U32, +v1: U32, t1: U64) -> U128:
  W64{+t1h, +t1l} = t1
  mulul64_s2b(w0, t1h, t1l, u1, v1, mul32x32(u0, v1))

def mulul64_s1b(+w0: U32, +k: U32, +u0: U32, +u1: U32, +v1: U32, p10: U64) -> U128:
  W64{+p10h, +p10l} = p10
  mulul64_s2(w0, u0, u1, v1, u64_add(p10h, p10l, 0, k))

def mulul64_s1(+u0: U32, +u1: U32, +v0: U32, +v1: U32, p0: U64) -> U128:
  W64{+k, +w0} = p0
  mulul64_s1b(w0, k, u0, u1, v1, mul32x32(u1, v0))

def mulul64(+u1: U32, +u0: U32, +v1: U32, +v0: U32) -> U128:
  mulul64_s1(u0, u1, v0, v1, mul32x32(u0, v0))

def mul64_lo_s1(+u1: U32, +v0: U32, +u0: U32, +v1: U32, p0: U64) -> U64:
  W64{+k, +w0} = p0
  W64{U32.add(U32.add(k, U32.mul(u1, v0)), U32.mul(u0, v1)), w0}

def mul64_lo(+u1: U32, +u0: U32, +v1: U32, +v0: U32) -> U64:
  mul64_lo_s1(u1, v0, u0, v1, mul32x32(u0, v0))

def mh_const() -> U32:
  4209527079

def ml_const() -> U32:
  958986399

def modul64_loop(+rem: Nat, +xhi: U32, +xlo: U32, +yhi: U32, +ylo: U32) -> U64:
  match rem:
    case 0n:
      W64{xhi, xlo}
    case 1n+p:
      +zh = mh_const()
      +zl = ml_const()
      +t_sign = U32.shrn(xhi, 31n)
      +nxhi = U32.or(U32.shln(xhi, 1n), U32.shrn(xlo, 31n))
      +nxlo = U32.or(U32.shln(xlo, 1n), U32.shrn(yhi, 31n))
      +nyhi = U32.or(U32.shln(yhi, 1n), U32.shrn(ylo, 31n))
      +nylo = U32.shln(ylo, 1n)
      +gt_h = Bool.pick(U32, U32.is_gt(nxhi, zh), 1, 0)
      +eq_h = Bool.pick(U32, U32.is_eq(nxhi, zh), 1, 0)
      +ge_l = Bool.pick(U32, U32.is_ge(nxlo, zl), 1, 0)
      +do_sub = U32.is_ne(U32.or(t_sign, U32.or(gt_h, U32.and(eq_h, ge_l))), 0)
      +sub_lo = U32.sub(nxlo, zl)
      +br = Bool.pick(U32, U32.is_lt(nxlo, zl), 1, 0)
      +sub_hi = U32.sub(U32.sub(nxhi, zh), br)
      +inc_lo = U32.add(nylo, 1)
      +cy = Bool.pick(U32, U32.is_lt(inc_lo, nylo), 1, 0)
      +inc_hi = U32.add(nyhi, cy)
      +fxh = Bool.pick(U32, do_sub, sub_hi, nxhi)
      +fxl = Bool.pick(U32, do_sub, sub_lo, nxlo)
      +fyh = Bool.pick(U32, do_sub, inc_hi, nyhi)
      +fyl = Bool.pick(U32, do_sub, inc_lo, nylo)
      modul64_loop(p, fxh, fxl, fyh, fyl)

def modul64(+xh: U32, +xl: U32, +yh: U32, +yl: U32, +zh: U32, +zl: U32) -> U64:
  modul64_loop(64n, xh, xl, yh, yl)

# Pack m, mprime into 4-element Array<U32> [mh, ml, mph, mpl] so montmul stays <= 5 args!
def montmul_s4(c0: Bool, t: U128, uhi: U64, +mh: U32, +ml: U32) -> U64:
  W128{+th, +tl, +tlo_h, +tlo_l} = t
  W64{+uh, +ul} = uhi
  +ov = bool_or(u64_lt(uh, ul, th, tl), bool_and(u64_eq(uh, ul, th, tl), c0))
  u64_sub_if(bool_or(ov, u64_ge(uh, ul, mh, ml)), uh, ul, mh, ml)

def montmul_s3(c0: Bool, t: U128, uhi0: U64, +mh: U32, +ml: U32) -> U64:
  match c0:
    case True{}:
      W64{+uh0, +ul0} = uhi0
      montmul_s4(True{}, t, u64_add(uh0, ul0, 0, 1), mh, ml)
    case False{}:
      montmul_s4(False{}, t, uhi0, mh, ml)

def montmul_s2b(t: U128, tmm: U128, ulo0: U64, +mh: U32, +ml: U32) -> U64:
  W128{+th, +tl, +tlo_h, +tlo_l} = t
  W128{+tmmh, +tmml, +tmmlh, +tmmll} = tmm
  W64{+u0h, +u0l} = ulo0
  +c0 = u64_lt(u0h, u0l, tlo_h, tlo_l)
  montmul_s3(c0, W128{th, tl, tlo_h, tlo_l}, u64_add(th, tl, tmmh, tmml), mh, ml)

def montmul_s2(t: U128, tmm: U128, +mh: U32, +ml: U32) -> U64:
  W128{+th, +tl, +tlo_h, +tlo_l} = t
  W128{+tmmh, +tmml, +tmmlh, +tmmll} = tmm
  montmul_s2b(W128{th, tl, tlo_h, tlo_l}, W128{tmmh, tmml, tmmlh, tmmll}, u64_add(tlo_h, tlo_l, tmmlh, tmmll), mh, ml)

def montmul_s1b(t: U128, tm: U64, +mh: U32, +ml: U32) -> U64:
  W64{+tmh, +tml} = tm
  montmul_s2(t, mulul64(tmh, tml, mh, ml), mh, ml)

def montmul_s1(t: U128, mp: U64, +mh: U32, +ml: U32) -> U64:
  W128{+th, +tl, +tlo_h, +tlo_l} = t
  W64{+mph, +mpl} = mp
  montmul_s1b(W128{th, tl, tlo_h, tlo_l}, mul64_lo(tlo_h, tlo_l, mph, mpl), mh, ml)

def montmul(a: U64, b: U64, m: U64, mp: U64) -> U64:
  W64{+ah, +al} = a
  W64{+bh, +bl} = b
  W64{+mh, +ml} = m
  montmul_s1(mulul64(ah, al, bh, bl), mp, mh, ml)

# xbinGCD with flat U32 tail recursion (a = 2^63 always runs exactly 64 iterations)
type GcdBox is Type:
  GB{+uh: U32, +ul: U32, +vh: U32, +vl: U32}

def xbinGCD_loop(+rem: Nat, +uh: U32, +ul: U32, +vh: U32, +vl: U32) -> GcdBox:
  match rem:
    case 0n:
      GB{uh, ul, vh, vl}
    case 1n+p:
      +beth = mh_const()
      +betl = ml_const()
      +odd = U32.is_ne(U32.and(ul, 1), 0)
      +e_uh = U32.shrn(uh, 1n)
      +e_ul = U32.or(U32.shrn(ul, 1n), U32.shln(U32.and(uh, 1), 31n))
      +e_vh = U32.shrn(vh, 1n)
      +e_vl = U32.or(U32.shrn(vl, 1n), U32.shln(U32.and(vh, 1), 31n))
      +xh = U32.xor(uh, beth)
      +xl = U32.xor(ul, betl)
      +sxh = U32.shrn(xh, 1n)
      +sxl = U32.or(U32.shrn(xl, 1n), U32.shln(U32.and(xh, 1), 31n))
      +o_ul = U32.add(sxl, U32.and(ul, betl))
      +cu = Bool.pick(U32, U32.is_lt(o_ul, sxl), 1, 0)
      +o_uh = U32.add(U32.add(sxh, U32.and(uh, beth)), cu)
      +o_vh = U32.add(e_vh, 2147483648)
      +o_vl = e_vl
      xbinGCD_loop(p, Bool.pick(U32, odd, o_uh, e_uh), Bool.pick(U32, odd, o_ul, e_ul), Bool.pick(U32, odd, o_vh, e_vh), Bool.pick(U32, odd, o_vl, e_vl))

def rr_fin(+acc: U32, res: U64) -> U32:
  W64{+ph, +pl} = res
  U32.xor(U32.xor(U32.mul(acc, 16777619), pl), ph)

def rr_after_mul(+acc: U32, +mh: U32, +ml: U32, prod: U128) -> U32:
  W128{+phi_h, +phi_l, +plo_h, +plo_l} = prod
  rr_fin(acc, modul64(phi_h, phi_l, plo_h, plo_l, mh, ml))

def rr_p3(+acc: U32, +mh: U32, +ml: U32, rinv: U64, p3: U64) -> U32:
  W64{+rh, +rl} = rinv
  W64{+p3h, +p3l} = p3
  rr_after_mul(acc, mh, ml, mulul64(p3h, p3l, rh, rl))

def rr_p2(+acc: U32, m: U64, rinv: U64, mp: U64, p2: U64) -> U32:
  W64{+mh, +ml} = m
  W64{+p2h, +p2l} = p2
  rr_p3(acc, mh, ml, rinv, montmul(W64{p2h, p2l}, W64{p2h, p2l}, W64{mh, ml}, mp))

def rr_p1(+acc: U32, m: U64, rinv: U64, mp: U64, p1: U64) -> U32:
  W64{+mh, +ml} = m
  W64{+mph, +mpl} = mp
  W64{+p1h, +p1l} = p1
  rr_p2(acc, W64{mh, ml}, rinv, W64{mph, mpl}, montmul(W64{p1h, p1l}, W64{p1h, p1l}, W64{mh, ml}, W64{mph, mpl}))

def rr_after_gcd(+acc: U32, aa: U64, bb: U64, m: U64, gb: GcdBox) -> U32:
  W64{+aah, +aal} = aa
  W64{+bbh, +bbl} = bb
  W64{+mh, +ml} = m
  GB{+rh, +rl, +mph, +mpl} = gb
  abar = modul64(aah, aal, 0, 0, mh, ml)
  bbar = modul64(bbh, bbl, 0, 0, mh, ml)
  rr_p1(acc, W64{mh, ml}, W64{rh, rl}, W64{mph, mpl}, montmul(abar, bbar, W64{mh, ml}, W64{mph, mpl}))

def run_rounds(+rem: Nat, +r: U32, +acc: U32) -> U32:
  match rem:
    case 0n:
      acc
    case 1n+p:
      +mh = mh_const()
      +ml = ml_const()
      +ma = U32.mul(r, 65537)
      +mb = U32.mul(r, 257)
      +aa0h = U32.xor(88684321, ma)
      +aa0l = U32.xor(2267250671, ma)
      +bb0h = U32.xor(343109103, mb)
      +bb0l = U32.xor(3107128691, mb)
      aa = u64_sub_if(u64_ge(aa0h, aa0l, mh, ml), aa0h, aa0l, mh, ml)
      bb = u64_sub_if(u64_ge(bb0h, bb0l, mh, ml), bb0h, bb0l, mh, ml)
      gb = xbinGCD_loop(64n, 0, 1, 0, 0)
      +acc1 = rr_after_gcd(acc, aa, bb, W64{mh, ml}, gb)
      run_rounds(p, U32.inc(r), acc1)

def main() -> U32:
  run_rounds(4000n, 0, 2166136261)
