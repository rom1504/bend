import Base
# s2_polybench_lu: PolyBench/C 4.2.1 lu (F32, N=64, ROUNDS=60)

type LuSt is Type:
  LS{a0: Array<F32>, a: Array<F32>, +acc: U32}

type Pair2 is Type:
  P2{a: Array<F32>, b: Array<F32>}

type DotSt is Type:
  DS{a: Array<F32>, +sum: F32}

type ChkSt is Type:
  CK{a: Array<F32>, +acc: U32}

def fdiv(+n: U32, +d: U32) -> F32:
  F32.div(U32.to_f32(n), U32.to_f32(d))

def init_a_lt(lt: Bool, +j: U32, +z: F32, +one: F32) -> F32:
  match lt:
    case True{}:
      F32.add(F32.neg(fdiv(j, 64)), one)
    case False{}:
      z

def init_a_val(eq: Bool, +lt: Bool, +j: U32, +z: F32, +one: F32) -> F32:
  match eq:
    case True{}:
      one
    case False{}:
      init_a_lt(lt, j, z, one)

def init_a_row(+rem: Nat, +i: U32, +j: U32, +z: F32, +one: F32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      +v = init_a_val(U32.is_eq(j, i), U32.is_lt(j, i), j, z, one)
      init_a_row(p, i, U32.inc(j), z, one, Array.set(F32, a, U32.add(U32.shln(i, 6n), j), v))

def init_a(+rem: Nat, +i: U32, +z: F32, +one: F32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      init_a(p, U32.inc(i), z, one, init_a_row(64n, i, 0, z, one, a))

def spd_s3(+idx: U32, +art: F32, +ast: F32, a: Array<F32>, r: Array<F32> & F32) -> Pair2:
  (b, +brs) = r
  P2{a, Array.set(F32, b, idx, F32.add(brs, F32.mul(art, ast)))}

def spd_s2(+idx: U32, +art: F32, r: Array<F32> & F32, b: Array<F32>) -> Pair2:
  (a, +ast) = r
  spd_s3(idx, art, ast, a, Array.get(F32, b, idx))

def spd_s(+rem: Nat, +r: U32, +s: U32, +t: U32, +art: F32, pr: Pair2) -> Pair2:
  match rem:
    case 0n:
      pr
    case 1n+p:
      P2{a, b} = pr
      +idx = U32.add(U32.shln(r, 6n), s)
      spd_s(p, r, U32.inc(s), t, art, spd_s2(idx, art, Array.get(F32, a, U32.add(U32.shln(s, 6n), t)), b))

def spd_r_step(+r: U32, +t: U32, res: Array<F32> & F32, b: Array<F32>) -> Pair2:
  (a, +art) = res
  spd_s(64n, r, 0, t, art, P2{a, b})

def spd_r(+rem: Nat, +r: U32, +t: U32, pr: Pair2) -> Pair2:
  match rem:
    case 0n:
      pr
    case 1n+p:
      P2{a, b} = pr
      spd_r(p, U32.inc(r), t, spd_r_step(r, t, Array.get(F32, a, U32.add(U32.shln(r, 6n), t)), b))

def spd_t(+rem: Nat, +t: U32, pr: Pair2) -> Pair2:
  match rem:
    case 0n:
      pr
    case 1n+p:
      spd_t(p, U32.inc(t), spd_r(64n, 0, t, pr))

def copy_step(+idx: U32, r: Array<F32> & F32, dst: Array<F32>) -> Pair2:
  (src, +v) = r
  P2{src, Array.set(F32, dst, idx, v)}

def copy_mat(+rem: Nat, +idx: U32, pr: Pair2) -> Pair2:
  match rem:
    case 0n:
      pr
    case 1n+p:
      P2{src, dst} = pr
      copy_mat(p, U32.inc(idx), copy_step(idx, Array.get(F32, src, idx), dst))

def lu_dot_s2(+aik: F32, +sum: F32, r: Array<F32> & F32) -> DotSt:
  (a, +akj) = r
  DS{a, F32.sub(sum, F32.mul(aik, akj))}

def lu_dot_s1(+k: U32, +j: U32, +sum: F32, r: Array<F32> & F32) -> DotSt:
  (a, +aik) = r
  lu_dot_s2(aik, sum, Array.get(F32, a, U32.add(U32.shln(k, 6n), j)))

def lu_dot(+rem: Nat, +ibase: U32, +j: U32, +k: U32, ds: DotSt) -> DotSt:
  match rem:
    case 0n:
      ds
    case 1n+p:
      DS{a, +sum} = ds
      lu_dot(p, ibase, j, U32.inc(k), lu_dot_s1(k, j, sum, Array.get(F32, a, U32.add(ibase, k))))

def lu_lo_div(+idx: U32, +sum: F32, r: Array<F32> & F32) -> Array<F32>:
  (a, +ajj) = r
  Array.set(F32, a, idx, F32.div(sum, ajj))

def lu_lo_fin(+idx: U32, +jdiag: U32, ds: DotSt) -> Array<F32>:
  DS{a, +sum} = ds
  lu_lo_div(idx, sum, Array.get(F32, a, jdiag))

def lu_lo_step(+ibase: U32, +j: U32, r: Array<F32> & F32) -> Array<F32>:
  (a, +aij) = r
  lu_lo_fin(U32.add(ibase, j), U32.add(U32.shln(j, 6n), j), lu_dot(U32.to_nat(j), ibase, j, 0, DS{a, aij}))

def lu_lo_j(+rem: Nat, +ibase: U32, +j: U32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      lu_lo_j(p, ibase, U32.inc(j), lu_lo_step(ibase, j, Array.get(F32, a, U32.add(ibase, j))))

def lu_hi_fin(+idx: U32, ds: DotSt) -> Array<F32>:
  DS{a, +sum} = ds
  Array.set(F32, a, idx, sum)

def lu_hi_step(+i: U32, +ibase: U32, +j: U32, r: Array<F32> & F32) -> Array<F32>:
  (a, +aij) = r
  lu_hi_fin(U32.add(ibase, j), lu_dot(U32.to_nat(i), ibase, j, 0, DS{a, aij}))

def lu_hi_j(+rem: Nat, +i: U32, +ibase: U32, +j: U32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      lu_hi_j(p, i, ibase, U32.inc(j), lu_hi_step(i, ibase, j, Array.get(F32, a, U32.add(ibase, j))))

def lu_i(+rem: Nat, +i: U32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      +ibase = U32.shln(i, 6n)
      a1 = lu_lo_j(U32.to_nat(i), ibase, 0, a)
      a2 = lu_hi_j(U32.to_nat(U32.sub(64, i)), i, ibase, i, a1)
      lu_i(p, U32.inc(i), a2)

def chk_step(+acc: U32, r: Array<F32> & F32) -> ChkSt:
  (a, +v) = r
  CK{a, U32.xor(U32.mul(acc, 16777619), F32.bits(v))}

def chk_loop(+rem: Nat, +i: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n:
      ck
    case 1n+p:
      CK{a, +acc} = ck
      chk_loop(p, U32.inc(i), chk_step(acc, Array.get(F32, a, U32.add(U32.shln(i, 6n), i))))

def rr_pack(a0: Array<F32>, ck: ChkSt) -> LuSt:
  CK{a, +acc} = ck
  LS{a0, a, acc}

def rr_step(+acc: U32, pr: Pair2) -> LuSt:
  P2{a0, a} = pr
  a1 = lu_i(64n, 0, a)
  rr_pack(a0, chk_loop(64n, 0, CK{a1, acc}))

def run_rounds(+rem: Nat, st: LuSt) -> U32:
  match rem:
    case 0n:
      LS{a0, a, +acc} = st
      acc
    case 1n+p:
      LS{a0, a, +acc} = st
      run_rounds(p, rr_step(acc, copy_mat(4096n, 0, P2{a0, a})))

def start_lu(pr: Pair2) -> U32:
  P2{a, a0} = pr
  run_rounds(60n, LS{a0, a, 2166136261})

def main() -> U32:
  +z = U32.to_f32(0)
  +one = U32.to_f32(1)
  a = init_a(64n, 0, z, one, Array.new(F32, 12n, z))
  b = Array.new(F32, 12n, z)
  start_lu(spd_t(64n, 0, P2{a, b}))
