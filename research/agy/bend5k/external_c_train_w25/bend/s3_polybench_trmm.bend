import Base
# s3_polybench_trmm: PolyBench/C 4.2.1 trmm (F32, M=64, N=64, ROUNDS=35)

type TrmmSt is Type:
  TS{a: Array<F32>, b: Array<F32>, +acc: U32}

type Pair2 is Type:
  P2{a: Array<F32>, b: Array<F32>}

type DotSt is Type:
  DS{a: Array<F32>, b: Array<F32>, +sum: F32}

type ChkSt is Type:
  CK{b: Array<F32>, +acc: U32}

def fdiv(+n: U32, +d: U32) -> F32:
  F32.div(U32.to_f32(n), U32.to_f32(d))

def init_a_j(+rem: Nat, +i: U32, +j: U32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      +v = fdiv(U32.and(U32.add(i, j), 63), 64)
      init_a_j(p, i, U32.inc(j), Array.set(F32, a, U32.add(U32.shln(i, 6n), j), v))

def init_a(+rem: Nat, +i: U32, +one: F32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      a1 = init_a_j(U32.to_nat(i), i, 0, a)
      a2 = Array.set(F32, a1, U32.add(U32.shln(i, 6n), i), one)
      init_a(p, U32.inc(i), one, a2)

def init_b_j(+rem: Nat, +i: U32, +j: U32, b: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      b
    case 1n+p:
      +v = fdiv(U32.and(U32.sub(U32.add(64, i), j), 63), 64)
      init_b_j(p, i, U32.inc(j), Array.set(F32, b, U32.add(U32.shln(i, 6n), j), v))

def init_b(+rem: Nat, +i: U32, b: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      b
    case 1n+p:
      init_b(p, U32.inc(i), init_b_j(64n, i, 0, b))

def dot_s2(+aki: F32, +sum: F32, a: Array<F32>, r: Array<F32> & F32) -> DotSt:
  (b, +bkj) = r
  DS{a, b, F32.add(sum, F32.mul(aki, bkj))}

def dot_s1(+kbase: U32, +j: U32, +sum: F32, r: Array<F32> & F32, b: Array<F32>) -> DotSt:
  (a, +aki) = r
  dot_s2(aki, sum, a, Array.get(F32, b, U32.add(kbase, j)))

def trmm_k(+rem: Nat, +i: U32, +j: U32, +k: U32, ds: DotSt) -> DotSt:
  match rem:
    case 0n:
      ds
    case 1n+p:
      DS{a, b, +sum} = ds
      +kbase = U32.shln(k, 6n)
      trmm_k(p, i, j, U32.inc(k), dot_s1(kbase, j, sum, Array.get(F32, a, U32.add(kbase, i)), b))

def trmm_j_pack(+idx: U32, +alpha: F32, ds: DotSt) -> Pair2:
  DS{a, b, +sum} = ds
  P2{a, Array.set(F32, b, idx, F32.mul(alpha, sum))}

def trmm_j_step(+i: U32, +idx: U32, +j: U32, +alpha: F32, a: Array<F32>, r: Array<F32> & F32) -> Pair2:
  (b, +bij) = r
  +kcnt = U32.sub(63, i)
  trmm_j_pack(idx, alpha, trmm_k(U32.to_nat(kcnt), i, j, U32.inc(i), DS{a, b, bij}))

def trmm_j(+rem: Nat, +i: U32, +ibase: U32, +j: U32, +alpha: F32, pr: Pair2) -> Pair2:
  match rem:
    case 0n:
      pr
    case 1n+p:
      P2{a, b} = pr
      +idx = U32.add(ibase, j)
      trmm_j(p, i, ibase, U32.inc(j), alpha, trmm_j_step(i, idx, j, alpha, a, Array.get(F32, b, idx)))

def trmm_i(+rem: Nat, +i: U32, +alpha: F32, pr: Pair2) -> Pair2:
  match rem:
    case 0n:
      pr
    case 1n+p:
      trmm_i(p, U32.inc(i), alpha, trmm_j(64n, i, U32.shln(i, 6n), 0, alpha, pr))

def chk_step(+acc: U32, r: Array<F32> & F32) -> ChkSt:
  (b, +v) = r
  CK{b, U32.xor(U32.mul(acc, 16777619), F32.bits(v))}

def chk_loop(+rem: Nat, +i: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n:
      ck
    case 1n+p:
      CK{b, +acc} = ck
      chk_loop(p, U32.inc(i), chk_step(acc, Array.get(F32, b, U32.add(U32.shln(i, 6n), i))))

def rr_fin(a: Array<F32>, ck: ChkSt) -> TrmmSt:
  CK{b, +acc} = ck
  TS{a, b, acc}

def rr_after_ker(+acc: U32, pr: Pair2) -> TrmmSt:
  P2{a, b} = pr
  rr_fin(a, chk_loop(64n, 0, CK{b, acc}))

def run_rounds(+rem: Nat, +alpha: F32, st: TrmmSt) -> U32:
  match rem:
    case 0n:
      TS{a, b, +acc} = st
      acc
    case 1n+p:
      TS{a, b, +acc} = st
      b0 = init_b(64n, 0, b)
      run_rounds(p, alpha, rr_after_ker(acc, trmm_i(64n, 0, alpha, P2{a, b0})))

def main() -> U32:
  +z = U32.to_f32(0)
  +one = U32.to_f32(1)
  a = init_a(64n, 0, one, Array.new(F32, 12n, z))
  b = Array.new(F32, 12n, z)
  run_rounds(35n, fdiv(3, 2), TS{a, b, 2166136261})
