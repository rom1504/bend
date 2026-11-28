import Base
# s3_embench_ud: Integer LU decomposition + solve from Embench-IoT ud/libud.c
# n = 5 (6x6 matrix), ROUNDS = 30000, signed 32-bit arithmetic.

type UdSt is Type:
  US{a: Array<U32>, b: Array<U32>, x: Array<U32>, y: Array<U32>, +acc: U32}

type InitRowSt is Type:
  IR{a: Array<U32>, +w: U32}

type InitSt is Type:
  IS{a: Array<U32>, b: Array<U32>}

type DotSt is Type:
  DS{a: Array<U32>, +w: U32}

type VecDot is Type:
  VD{a: Array<U32>, v: Array<U32>, +w: U32}

type FwdSt is Type:
  FS{a: Array<U32>, b: Array<U32>, y: Array<U32>}

type BwdSt is Type:
  BS{a: Array<U32>, x: Array<U32>, y: Array<U32>}

type ChkSt is Type:
  CK{x: Array<U32>, +acc: U32}

def neg32(+x: U32) -> U32:
  U32.sub(0, x)

def sdiv_sign(neg_res: Bool, +q: U32) -> U32:
  match neg_res:
    case True{}:
      neg32(q)
    case False{}:
      q

def bool_xor(a: Bool, b: Bool) -> Bool:
  match a:
    case True{}:
      match b:
        case True{}:
          False{}
        case False{}:
          True{}
    case False{}:
      b

def sdiv32(+a: U32, +b: U32) -> U32:
  +na = U32.is_ge(a, 2147483648)
  +nb = U32.is_ge(b, 2147483648)
  +ua = Bool.pick(U32, na, neg32(a), a)
  +ub = Bool.pick(U32, nb, neg32(b), b)
  sdiv_sign(bool_xor(na, nb), U32.div(ua, ub))

def init_j(+rem: Nat, +i: U32, +j: U32, +bump: U32, ir: InitRowSt) -> InitRowSt:
  match rem:
    case 0n:
      ir
    case 1n+p:
      IR{a, +w} = ir
      +v0 = U32.add(U32.add(U32.inc(i), U32.inc(j)), bump)
      +v = Bool.pick(U32, U32.is_eq(i, j), U32.shln(v0, 1n), v0)
      +idx = U32.add(U32.shln(i, 3n), j)
      init_j(p, i, U32.inc(j), bump, IR{Array.set(U32, a, idx, v), U32.add(w, v)})

def init_i_pack(+i: U32, b: Array<U32>, ir: InitRowSt) -> InitSt:
  IR{a, +w} = ir
  IS{a, Array.set(U32, b, i, w)}

def init_i(+rem: Nat, +i: U32, +bump: U32, st: InitSt) -> InitSt:
  match rem:
    case 0n:
      st
    case 1n+p:
      IS{a, b} = st
      init_i(p, U32.inc(i), bump, init_i_pack(i, b, init_j(6n, i, 0, bump, IR{a, 0})))

def dot_a_s2(+ajk: U32, +w: U32, r: Array<U32> & U32) -> DotSt:
  (a, +aki) = r
  DS{a, U32.sub(w, U32.mul(ajk, aki))}

def dot_a_s1(+k: U32, +col: U32, +w: U32, r: Array<U32> & U32) -> DotSt:
  (a, +ajk) = r
  dot_a_s2(ajk, w, Array.get(U32, a, U32.add(U32.shln(k, 3n), col)))

def dot_a(+rem: Nat, +rowbase: U32, +col: U32, +k: U32, ds: DotSt) -> DotSt:
  match rem:
    case 0n:
      ds
    case 1n+p:
      DS{a, +w} = ds
      dot_a(p, rowbase, col, U32.inc(k), dot_a_s1(k, col, w, Array.get(U32, a, U32.add(rowbase, k))))

def lu1_div(+idx: U32, +w: U32, r: Array<U32> & U32) -> Array<U32>:
  (a, +aii) = r
  Array.set(U32, a, idx, sdiv32(w, aii))

def lu1_fin(+idx: U32, +idiag: U32, ds: DotSt) -> Array<U32>:
  DS{a, +w} = ds
  lu1_div(idx, w, Array.get(U32, a, idiag))

def lu1_step(+i: U32, +j: U32, r: Array<U32> & U32) -> Array<U32>:
  (a, +aji) = r
  +jbase = U32.shln(j, 3n)
  lu1_fin(U32.add(jbase, i), U32.add(U32.shln(i, 3n), i), dot_a(U32.to_nat(i), jbase, i, 0, DS{a, aji}))

def lu1_j(+rem: Nat, +i: U32, +j: U32, a: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      lu1_j(p, i, U32.inc(j), lu1_step(i, j, Array.get(U32, a, U32.add(U32.shln(j, 3n), i))))

def lu2_fin(+idx: U32, ds: DotSt) -> Array<U32>:
  DS{a, +w} = ds
  Array.set(U32, a, idx, w)

def lu2_step(+i: U32, +j: U32, r: Array<U32> & U32) -> Array<U32>:
  (a, +ai1j) = r
  +rbase = U32.shln(U32.inc(i), 3n)
  lu2_fin(U32.add(rbase, j), dot_a(U32.to_nat(U32.inc(i)), rbase, j, 0, DS{a, ai1j}))

def lu2_j(+rem: Nat, +i: U32, +j: U32, a: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      lu2_j(p, i, U32.inc(j), lu2_step(i, j, Array.get(U32, a, U32.add(U32.shln(U32.inc(i), 3n), j))))

def lu_i(+rem: Nat, +i: U32, a: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      +cnt = U32.sub(5, i)
      a1 = lu1_j(U32.to_nat(cnt), i, U32.inc(i), a)
      a2 = lu2_j(U32.to_nat(cnt), i, U32.inc(i), a1)
      lu_i(p, U32.inc(i), a2)

def vdot_s2(+aij: U32, +w: U32, a: Array<U32>, r: Array<U32> & U32) -> VecDot:
  (v, +vj) = r
  VD{a, v, U32.sub(w, U32.mul(aij, vj))}

def vdot_s1(+j: U32, +w: U32, r: Array<U32> & U32, v: Array<U32>) -> VecDot:
  (a, +aij) = r
  vdot_s2(aij, w, a, Array.get(U32, v, j))

def vdot_loop(+rem: Nat, +ibase: U32, +j: U32, vd: VecDot) -> VecDot:
  match rem:
    case 0n:
      vd
    case 1n+p:
      VD{a, v, +w} = vd
      vdot_loop(p, ibase, U32.inc(j), vdot_s1(j, w, Array.get(U32, a, U32.add(ibase, j)), v))

def fwd_pack(+i: U32, b: Array<U32>, vd: VecDot) -> FwdSt:
  VD{a, y, +w} = vd
  FS{a, b, Array.set(U32, y, i, w)}

def fwd_step(+i: U32, a: Array<U32>, r: Array<U32> & U32, y: Array<U32>) -> FwdSt:
  (b, +bi) = r
  fwd_pack(i, b, vdot_loop(U32.to_nat(i), U32.shln(i, 3n), 0, VD{a, y, bi}))

def fwd_i(+rem: Nat, +i: U32, fs: FwdSt) -> FwdSt:
  match rem:
    case 0n:
      fs
    case 1n+p:
      FS{a, b, y} = fs
      fwd_i(p, U32.inc(i), fwd_step(i, a, Array.get(U32, b, i), y))

def fwd_init(a: Array<U32>, r: Array<U32> & U32, y: Array<U32>) -> FwdSt:
  (b, +b0) = r
  fwd_i(5n, 1, FS{a, b, Array.set(U32, y, 0, b0)})

def bwd_div(+i: U32, +w: U32, r: Array<U32> & U32, x: Array<U32>, y: Array<U32>) -> BwdSt:
  (a, +aii) = r
  BS{a, Array.set(U32, x, i, sdiv32(w, aii)), y}

def bwd_pack(+i: U32, y: Array<U32>, vd: VecDot) -> BwdSt:
  VD{a, x, +w} = vd
  bwd_div(i, w, Array.get(U32, a, U32.add(U32.shln(i, 3n), i)), x, y)

def bwd_step(+i: U32, a: Array<U32>, x: Array<U32>, r: Array<U32> & U32) -> BwdSt:
  (y, +yi) = r
  bwd_pack(i, y, vdot_loop(U32.to_nat(U32.sub(5, i)), U32.shln(i, 3n), U32.inc(i), VD{a, x, yi}))

def bwd_i(+rem: Nat, +i: U32, bs: BwdSt) -> BwdSt:
  match rem:
    case 0n:
      bs
    case 1n+p:
      BS{a, x, y} = bs
      bwd_i(p, U32.sub(i, 1), bwd_step(i, a, x, Array.get(U32, y, i)))

def bwd_init2(+y5: U32, r: Array<U32> & U32, x: Array<U32>, y: Array<U32>) -> BwdSt:
  (a, +a55) = r
  bwd_i(5n, 4, BS{a, Array.set(U32, x, 5, sdiv32(y5, a55)), y})

def bwd_init(a: Array<U32>, x: Array<U32>, r: Array<U32> & U32) -> BwdSt:
  (y, +y5) = r
  bwd_init2(y5, Array.get(U32, a, 45), x, y)

def chk_step(+acc: U32, r: Array<U32> & U32) -> ChkSt:
  (x, +v) = r
  CK{x, U32.xor(U32.mul(acc, 16777619), v)}

def chk_loop(+rem: Nat, +i: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n:
      ck
    case 1n+p:
      CK{x, +acc} = ck
      chk_loop(p, U32.inc(i), chk_step(acc, Array.get(U32, x, i)))

def rr_fin(a: Array<U32>, b: Array<U32>, y: Array<U32>, ck: ChkSt) -> UdSt:
  CK{x, +acc} = ck
  US{a, b, x, y, acc}

def rr_after_bwd(b: Array<U32>, +acc: U32, bs: BwdSt) -> UdSt:
  BS{a, x, y} = bs
  rr_fin(a, b, y, chk_loop(6n, 0, CK{x, acc}))

def rr_after_fwd(x: Array<U32>, +acc: U32, fs: FwdSt) -> UdSt:
  FS{a, b, y} = fs
  rr_after_bwd(b, acc, bwd_init(a, x, Array.get(U32, y, 5)))

def rr_after_init(x: Array<U32>, y: Array<U32>, +acc: U32, st: InitSt) -> UdSt:
  IS{a, b} = st
  a1 = lu_i(5n, 0, a)
  rr_after_fwd(x, acc, fwd_init(a1, Array.get(U32, b, 0), y))

def run_rounds(+rem: Nat, +r: U32, st: UdSt) -> U32:
  match rem:
    case 0n:
      US{a, b, x, y, +acc} = st
      acc
    case 1n+p:
      US{a, b, x, y, +acc} = st
      +bump = Bool.pick(U32, U32.is_eq(U32.and(r, 3), 0), 0, 1)
      run_rounds(p, U32.inc(r), rr_after_init(x, y, acc, init_i(6n, 0, bump, IS{a, b})))

def main() -> U32:
  a = Array.new(U32, 6n, 0)
  b = Array.new(U32, 3n, 0)
  x = Array.new(U32, 3n, 0)
  y = Array.new(U32, 3n, 0)
  run_rounds(30000n, 0, US{a, b, x, y, 2166136261})
