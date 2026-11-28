import Base
# s3_polybench_syr2k: PolyBench/C 4.2.1 syr2k (F32, N=64, M=64, ROUNDS=25)

type SyrSt is Type:
  SY{c: Array<F32>, a: Array<F32>, b: Array<F32>, +acc: U32}

type KerSt is Type:
  KS{c: Array<F32>, a: Array<F32>, b: Array<F32>}

type ChkSt is Type:
  CK{c: Array<F32>, +acc: U32}

def fdiv(+n: U32, +d: U32) -> F32:
  F32.div(U32.to_f32(n), U32.to_f32(d))

def init_ab_row(+rem: Nat, +i: U32, +j: U32, ks: KerSt) -> KerSt:
  match rem:
    case 0n:
      ks
    case 1n+p:
      KS{c, a, b} = ks
      +idx = U32.add(U32.shln(i, 6n), j)
      +ij = U32.mul(i, j)
      +va = fdiv(U32.and(U32.inc(ij), 63), 64)
      +vb = fdiv(U32.and(U32.add(ij, 2), 63), 64)
      init_ab_row(p, i, U32.inc(j), KS{c, Array.set(F32, a, idx, va), Array.set(F32, b, idx, vb)})

def init_ab(+rem: Nat, +i: U32, ks: KerSt) -> KerSt:
  match rem:
    case 0n:
      ks
    case 1n+p:
      init_ab(p, U32.inc(i), init_ab_row(64n, i, 0, ks))

def init_c_row(+rem: Nat, +i: U32, +j: U32, c: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      c
    case 1n+p:
      +idx = U32.add(U32.shln(i, 6n), j)
      +vc = fdiv(U32.and(U32.add(U32.mul(i, j), 3), 63), 64)
      init_c_row(p, i, U32.inc(j), Array.set(F32, c, idx, vc))

def init_c(+rem: Nat, +i: U32, c: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      c
    case 1n+p:
      init_c(p, U32.inc(i), init_c_row(64n, i, 0, c))

def scale_step(+idx: U32, +beta: F32, r: Array<F32> & F32) -> Array<F32>:
  (c, +cij) = r
  Array.set(F32, c, idx, F32.mul(cij, beta))

def scale_j(+rem: Nat, +ibase: U32, +j: U32, +beta: F32, c: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      c
    case 1n+p:
      +idx = U32.add(ibase, j)
      scale_j(p, ibase, U32.inc(j), beta, scale_step(idx, beta, Array.get(F32, c, idx)))

def upd_s3(+cidx: U32, +alpha: F32, +aik: F32, +bik: F32, +ajk: F32, +bjk: F32, r: Array<F32> & F32, a: Array<F32>, b: Array<F32>) -> KerSt:
  (c, +cij) = r
  +t1 = F32.mul(F32.mul(ajk, alpha), bik)
  +t2 = F32.mul(F32.mul(bjk, alpha), aik)
  KS{Array.set(F32, c, cidx, F32.add(cij, F32.add(t1, t2))), a, b}

def upd_s2(+cidx: U32, +alpha: F32, +aik: F32, +bik: F32, +ajk: F32, c: Array<F32>, a: Array<F32>, r: Array<F32> & F32) -> KerSt:
  (b, +bjk) = r
  upd_s3(cidx, alpha, aik, bik, ajk, bjk, Array.get(F32, c, cidx), a, b)

def upd_s1(+cidx: U32, +jkidx: U32, +alpha: F32, +aik: F32, +bik: F32, c: Array<F32>, r: Array<F32> & F32, b: Array<F32>) -> KerSt:
  (a, +ajk) = r
  upd_s2(cidx, alpha, aik, bik, ajk, c, a, Array.get(F32, b, jkidx))

def syr_j(+rem: Nat, +ibase: U32, +j: U32, +k: U32, +alpha: F32, +aik: F32, +bik: F32, ks: KerSt) -> KerSt:
  match rem:
    case 0n:
      ks
    case 1n+p:
      KS{c, a, b} = ks
      +cidx = U32.add(ibase, j)
      +jkidx = U32.add(U32.shln(j, 6n), k)
      syr_j(p, ibase, U32.inc(j), k, alpha, aik, bik, upd_s1(cidx, jkidx, alpha, aik, bik, c, Array.get(F32, a, jkidx), b))

def syr_k_s2(+i: U32, +ibase: U32, +k: U32, +alpha: F32, +aik: F32, c: Array<F32>, a: Array<F32>, r: Array<F32> & F32) -> KerSt:
  (b, +bik) = r
  syr_j(U32.to_nat(U32.inc(i)), ibase, 0, k, alpha, aik, bik, KS{c, a, b})

def syr_k_s1(+i: U32, +ibase: U32, +k: U32, +ikidx: U32, +alpha: F32, c: Array<F32>, r: Array<F32> & F32, b: Array<F32>) -> KerSt:
  (a, +aik) = r
  syr_k_s2(i, ibase, k, alpha, aik, c, a, Array.get(F32, b, ikidx))

def syr_k(+rem: Nat, +i: U32, +ibase: U32, +k: U32, +alpha: F32, ks: KerSt) -> KerSt:
  match rem:
    case 0n:
      ks
    case 1n+p:
      KS{c, a, b} = ks
      +ikidx = U32.add(ibase, k)
      syr_k(p, i, ibase, U32.inc(k), alpha, syr_k_s1(i, ibase, k, ikidx, alpha, c, Array.get(F32, a, ikidx), b))

def syr_i(+rem: Nat, +i: U32, +alpha: F32, +beta: F32, ks: KerSt) -> KerSt:
  match rem:
    case 0n:
      ks
    case 1n+p:
      KS{c, a, b} = ks
      +ibase = U32.shln(i, 6n)
      c1 = scale_j(U32.to_nat(U32.inc(i)), ibase, 0, beta, c)
      syr_i(p, U32.inc(i), alpha, beta, syr_k(64n, i, ibase, 0, alpha, KS{c1, a, b}))

def chk_step(+acc: U32, r: Array<F32> & F32) -> ChkSt:
  (c, +v) = r
  CK{c, U32.xor(U32.mul(acc, 16777619), F32.bits(v))}

def chk_loop(+rem: Nat, +i: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n:
      ck
    case 1n+p:
      CK{c, +acc} = ck
      chk_loop(p, U32.inc(i), chk_step(acc, Array.get(F32, c, U32.add(U32.shln(i, 6n), i))))

def rr_fin(a: Array<F32>, b: Array<F32>, ck: ChkSt) -> SyrSt:
  CK{c, +acc} = ck
  SY{c, a, b, acc}

def rr_after_ker(+acc: U32, ks: KerSt) -> SyrSt:
  KS{c, a, b} = ks
  rr_fin(a, b, chk_loop(64n, 0, CK{c, acc}))

def run_rounds(+rem: Nat, +alpha: F32, +beta: F32, st: SyrSt) -> U32:
  match rem:
    case 0n:
      SY{c, a, b, +acc} = st
      acc
    case 1n+p:
      SY{c, a, b, +acc} = st
      c0 = init_c(64n, 0, c)
      run_rounds(p, alpha, beta, rr_after_ker(acc, syr_i(64n, 0, alpha, beta, KS{c0, a, b})))

def start_syr(+alpha: F32, +beta: F32, ks: KerSt) -> U32:
  KS{c, a, b} = ks
  run_rounds(25n, alpha, beta, SY{c, a, b, 2166136261})

def main() -> U32:
  +z = U32.to_f32(0)
  c = Array.new(F32, 12n, z)
  a = Array.new(F32, 12n, z)
  b = Array.new(F32, 12n, z)
  start_syr(fdiv(3, 2), fdiv(6, 5), init_ab(64n, 0, KS{c, a, b}))
