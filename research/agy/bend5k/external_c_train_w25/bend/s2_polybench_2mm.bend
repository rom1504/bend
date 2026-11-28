import Base
# s2_polybench_2mm: PolyBench/C 4.2.1 2mm (F32, NI=NJ=NK=NL=64, ROUNDS=15)
# D := alpha*A*B*C + beta*D

type TwoMmSt is Type:
  TM{tmp: Array<F32>, a: Array<F32>, b: Array<F32>, c: Array<F32>, d: Array<F32>, +acc: U32}

type Dot3 is Type:
  D3{a: Array<F32>, b: Array<F32>, +sum: F32}

type P1St is Type:
  P1{tmp: Array<F32>, a: Array<F32>, b: Array<F32>}

type P2St is Type:
  P2{tmp: Array<F32>, c: Array<F32>, d: Array<F32>}

type ChkSt is Type:
  CK{d: Array<F32>, +acc: U32}

def fdiv(+n: U32, +d: U32) -> F32:
  F32.div(U32.to_f32(n), U32.to_f32(d))

def init_a_row(+rem: Nat, +i: U32, +j: U32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      +v = fdiv(U32.and(U32.inc(U32.mul(i, j)), 63), 64)
      init_a_row(p, i, U32.inc(j), Array.set(F32, a, U32.add(U32.shln(i, 6n), j), v))

def init_a(+rem: Nat, +i: U32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      init_a(p, U32.inc(i), init_a_row(64n, i, 0, a))

def init_b_row(+rem: Nat, +i: U32, +j: U32, b: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      b
    case 1n+p:
      +v = fdiv(U32.and(U32.mul(i, U32.inc(j)), 63), 64)
      init_b_row(p, i, U32.inc(j), Array.set(F32, b, U32.add(U32.shln(i, 6n), j), v))

def init_b(+rem: Nat, +i: U32, b: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      b
    case 1n+p:
      init_b(p, U32.inc(i), init_b_row(64n, i, 0, b))

def init_c_row(+rem: Nat, +i: U32, +j: U32, c: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      c
    case 1n+p:
      +v = fdiv(U32.and(U32.inc(U32.mul(i, U32.add(j, 3))), 63), 64)
      init_c_row(p, i, U32.inc(j), Array.set(F32, c, U32.add(U32.shln(i, 6n), j), v))

def init_c(+rem: Nat, +i: U32, c: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      c
    case 1n+p:
      init_c(p, U32.inc(i), init_c_row(64n, i, 0, c))

def init_d_row(+rem: Nat, +i: U32, +j: U32, d: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      d
    case 1n+p:
      +v = fdiv(U32.and(U32.mul(i, U32.add(j, 2)), 63), 64)
      init_d_row(p, i, U32.inc(j), Array.set(F32, d, U32.add(U32.shln(i, 6n), j), v))

def init_d(+rem: Nat, +i: U32, d: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      d
    case 1n+p:
      init_d(p, U32.inc(i), init_d_row(64n, i, 0, d))

def p1_k_s2(+alpha: F32, +aik: F32, +sum: F32, a: Array<F32>, r: Array<F32> & F32) -> Dot3:
  (b, +bkj) = r
  D3{a, b, F32.add(sum, F32.mul(F32.mul(alpha, aik), bkj))}

def p1_k_s1(+alpha: F32, +k: U32, +j: U32, +sum: F32, r: Array<F32> & F32, b: Array<F32>) -> Dot3:
  (a, +aik) = r
  p1_k_s2(alpha, aik, sum, a, Array.get(F32, b, U32.add(U32.shln(k, 6n), j)))

def p1_k_loop(+rem: Nat, +ibase: U32, +j: U32, +k: U32, +alpha: F32, dt: Dot3) -> Dot3:
  match rem:
    case 0n:
      dt
    case 1n+p:
      D3{a, b, +sum} = dt
      p1_k_loop(p, ibase, j, U32.inc(k), alpha, p1_k_s1(alpha, k, j, sum, Array.get(F32, a, U32.add(ibase, k)), b))

def p1_j_pack(+idx: U32, tmp: Array<F32>, dt: Dot3) -> P1St:
  D3{a, b, +sum} = dt
  P1{Array.set(F32, tmp, idx, sum), a, b}

def p1_j_loop(+rem: Nat, +ibase: U32, +j: U32, +alpha: F32, +z: F32, st: P1St) -> P1St:
  match rem:
    case 0n:
      st
    case 1n+p:
      P1{tmp, a, b} = st
      p1_j_loop(p, ibase, U32.inc(j), alpha, z, p1_j_pack(U32.add(ibase, j), tmp, p1_k_loop(64n, ibase, j, 0, alpha, D3{a, b, z})))

def p1_i_loop(+rem: Nat, +i: U32, +alpha: F32, +z: F32, st: P1St) -> P1St:
  match rem:
    case 0n:
      st
    case 1n+p:
      p1_i_loop(p, U32.inc(i), alpha, z, p1_j_loop(64n, U32.shln(i, 6n), 0, alpha, z, st))

def p2_k_s2(+tik: F32, +sum: F32, tmp: Array<F32>, r: Array<F32> & F32) -> Dot3:
  (c, +ckj) = r
  D3{tmp, c, F32.add(sum, F32.mul(tik, ckj))}

def p2_k_s1(+k: U32, +j: U32, +sum: F32, r: Array<F32> & F32, c: Array<F32>) -> Dot3:
  (tmp, +tik) = r
  p2_k_s2(tik, sum, tmp, Array.get(F32, c, U32.add(U32.shln(k, 6n), j)))

def p2_k_loop(+rem: Nat, +ibase: U32, +j: U32, +k: U32, dt: Dot3) -> Dot3:
  match rem:
    case 0n:
      dt
    case 1n+p:
      D3{tmp, c, +sum} = dt
      p2_k_loop(p, ibase, j, U32.inc(k), p2_k_s1(k, j, sum, Array.get(F32, tmp, U32.add(ibase, k)), c))

def p2_j_pack(+idx: U32, d: Array<F32>, dt: Dot3) -> P2St:
  D3{tmp, c, +sum} = dt
  P2{tmp, c, Array.set(F32, d, idx, sum)}

def p2_j_step(+ibase: U32, +j: U32, +beta: F32, tmp: Array<F32>, c: Array<F32>, r: Array<F32> & F32) -> P2St:
  (d, +dij) = r
  p2_j_pack(U32.add(ibase, j), d, p2_k_loop(64n, ibase, j, 0, D3{tmp, c, F32.mul(dij, beta)}))

def p2_j_loop(+rem: Nat, +ibase: U32, +j: U32, +beta: F32, st: P2St) -> P2St:
  match rem:
    case 0n:
      st
    case 1n+p:
      P2{tmp, c, d} = st
      p2_j_loop(p, ibase, U32.inc(j), beta, p2_j_step(ibase, j, beta, tmp, c, Array.get(F32, d, U32.add(ibase, j))))

def p2_i_loop(+rem: Nat, +i: U32, +beta: F32, st: P2St) -> P2St:
  match rem:
    case 0n:
      st
    case 1n+p:
      p2_i_loop(p, U32.inc(i), beta, p2_j_loop(64n, U32.shln(i, 6n), 0, beta, st))

def chk_step(+acc: U32, r: Array<F32> & F32) -> ChkSt:
  (d, +v) = r
  CK{d, U32.xor(U32.mul(acc, 16777619), F32.bits(v))}

def chk_loop(+rem: Nat, +i: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n:
      ck
    case 1n+p:
      CK{d, +acc} = ck
      chk_loop(p, U32.inc(i), chk_step(acc, Array.get(F32, d, U32.add(U32.shln(i, 6n), i))))

def rr_fin(tmp: Array<F32>, a: Array<F32>, b: Array<F32>, c: Array<F32>, ck: ChkSt) -> TwoMmSt:
  CK{d, +acc} = ck
  TM{tmp, a, b, c, d, acc}

def rr_after_p2(a: Array<F32>, b: Array<F32>, +acc: U32, p2: P2St) -> TwoMmSt:
  P2{tmp, c, d} = p2
  rr_fin(tmp, a, b, c, chk_loop(64n, 0, CK{d, acc}))

def rr_after_p1(+beta: F32, c: Array<F32>, d: Array<F32>, +acc: U32, p1: P1St) -> TwoMmSt:
  P1{tmp, a, b} = p1
  rr_after_p2(a, b, acc, p2_i_loop(64n, 0, beta, P2{tmp, c, d}))

def run_rounds(+rem: Nat, +alpha: F32, +beta: F32, +z: F32, st: TwoMmSt) -> U32:
  match rem:
    case 0n:
      TM{tmp, a, b, c, d, +acc} = st
      acc
    case 1n+p:
      TM{tmp, a, b, c, d, +acc} = st
      d1 = init_d(64n, 0, d)
      run_rounds(p, alpha, beta, z, rr_after_p1(beta, c, d1, acc, p1_i_loop(64n, 0, alpha, z, P1{tmp, a, b})))

def main() -> U32:
  +z = U32.to_f32(0)
  +alpha = fdiv(3, 2)
  +beta = fdiv(6, 5)
  tmp = Array.new(F32, 12n, z)
  a = init_a(64n, 0, Array.new(F32, 12n, z))
  b = init_b(64n, 0, Array.new(F32, 12n, z))
  c = init_c(64n, 0, Array.new(F32, 12n, z))
  d = Array.new(F32, 12n, z)
  run_rounds(15n, alpha, beta, z, TM{tmp, a, b, c, d, 2166136261})
