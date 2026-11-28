import Base
# s2_polybench_mvt: PolyBench/C 4.2.1 mvt (F32, N=128, ROUNDS=350)
# x1[i] += A[i][j] * y1[j]; x2[i] += A[j][i] * y2[j]

type MvtSt is Type:
  MV{a: Array<F32>, x1: Array<F32>, x2: Array<F32>, y1: Array<F32>, y2: Array<F32>, +acc: U32}

type DotSt is Type:
  DS{a: Array<F32>, y: Array<F32>, +sum: F32}

type PassSt is Type:
  PS{a: Array<F32>, x: Array<F32>, y: Array<F32>}

def fdiv(+n: U32, +d: U32) -> F32:
  F32.div(U32.to_f32(n), U32.to_f32(d))

def init_a_row(+rem: Nat, +i: U32, +j: U32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      +v = fdiv(U32.and(U32.mul(i, j), 127), 128)
      init_a_row(p, i, U32.inc(j), Array.set(F32, a, U32.add(U32.shln(i, 7n), j), v))

def init_a(+rem: Nat, +i: U32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      init_a(p, U32.inc(i), init_a_row(128n, i, 0, a))

def init_vec(+rem: Nat, +i: U32, +off: U32, v: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      v
    case 1n+p:
      init_vec(p, U32.inc(i), off, Array.set(F32, v, i, fdiv(U32.and(U32.add(i, off), 127), 128)))

def dot_s2(+av: F32, +sum: F32, a: Array<F32>, r: Array<F32> & F32) -> DotSt:
  (y, +yv) = r
  DS{a, y, F32.add(sum, F32.mul(av, yv))}

def dot_s1(+j: U32, +sum: F32, r: Array<F32> & F32, y: Array<F32>) -> DotSt:
  (a, +av) = r
  dot_s2(av, sum, a, Array.get(F32, y, j))

def p1_j(+rem: Nat, +ibase: U32, +j: U32, ds: DotSt) -> DotSt:
  match rem:
    case 0n:
      ds
    case 1n+p:
      DS{a, y, +sum} = ds
      p1_j(p, ibase, U32.inc(j), dot_s1(j, sum, Array.get(F32, a, U32.add(ibase, j)), y))

def p1_pack(+i: U32, x: Array<F32>, ds: DotSt) -> PassSt:
  DS{a, y, +sum} = ds
  PS{a, Array.set(F32, x, i, sum), y}

def p1_step(+i: U32, a: Array<F32>, y: Array<F32>, r: Array<F32> & F32) -> PassSt:
  (x, +xi) = r
  p1_pack(i, x, p1_j(128n, U32.shln(i, 7n), 0, DS{a, y, xi}))

def p1_i(+rem: Nat, +i: U32, ps: PassSt) -> PassSt:
  match rem:
    case 0n:
      ps
    case 1n+p:
      PS{a, x, y} = ps
      p1_i(p, U32.inc(i), p1_step(i, a, y, Array.get(F32, x, i)))

def p2_j(+rem: Nat, +i: U32, +j: U32, ds: DotSt) -> DotSt:
  match rem:
    case 0n:
      ds
    case 1n+p:
      DS{a, y, +sum} = ds
      p2_j(p, i, U32.inc(j), dot_s1(j, sum, Array.get(F32, a, U32.add(U32.shln(j, 7n), i)), y))

def p2_step(+i: U32, a: Array<F32>, y: Array<F32>, r: Array<F32> & F32) -> PassSt:
  (x, +xi) = r
  p1_pack(i, x, p2_j(128n, i, 0, DS{a, y, xi}))

def p2_i(+rem: Nat, +i: U32, ps: PassSt) -> PassSt:
  match rem:
    case 0n:
      ps
    case 1n+p:
      PS{a, x, y} = ps
      p2_i(p, U32.inc(i), p2_step(i, a, y, Array.get(F32, x, i)))

def rr_fin2(+v1: U32, +acc: U32, a: Array<F32>, x1: Array<F32>, y1: Array<F32>, y2: Array<F32>, r: Array<F32> & F32) -> MvtSt:
  (x2, +f2) = r
  +acc1 = U32.xor(U32.xor(U32.mul(acc, 16777619), v1), F32.bits(f2))
  MV{a, x1, x2, y1, y2, acc1}

def rr_fin1(+idx2: U32, +acc: U32, a: Array<F32>, x2: Array<F32>, y1: Array<F32>, y2: Array<F32>, r: Array<F32> & F32) -> MvtSt:
  (x1, +f1) = r
  rr_fin2(F32.bits(f1), acc, a, x1, y1, y2, Array.get(F32, x2, idx2))

def rr_after_p2(+r: U32, +acc: U32, x1: Array<F32>, y1: Array<F32>, ps2: PassSt) -> MvtSt:
  PS{a, x2, y2} = ps2
  +idx1 = U32.and(r, 127)
  +idx2 = U32.and(U32.mul(r, 7), 127)
  rr_fin1(idx2, acc, a, x2, y1, y2, Array.get(F32, x1, idx1))

def rr_after_p1(+r: U32, +acc: U32, x2: Array<F32>, y2: Array<F32>, ps1: PassSt) -> MvtSt:
  PS{a, x1, y1} = ps1
  rr_after_p2(r, acc, x1, y1, p2_i(128n, 0, PS{a, x2, y2}))

def run_rounds(+rem: Nat, +r: U32, st: MvtSt) -> U32:
  match rem:
    case 0n:
      MV{a, x1, x2, y1, y2, +acc} = st
      acc
    case 1n+p:
      MV{a, x1, x2, y1, y2, +acc} = st
      x1a = init_vec(128n, 0, 0, x1)
      x2a = init_vec(128n, 0, 1, x2)
      run_rounds(p, U32.inc(r), rr_after_p1(r, acc, x2a, y2, p1_i(128n, 0, PS{a, x1a, y1})))

def main() -> U32:
  +z = U32.to_f32(0)
  a = init_a(128n, 0, Array.new(F32, 14n, z))
  x1 = Array.new(F32, 7n, z)
  x2 = Array.new(F32, 7n, z)
  y1 = init_vec(128n, 0, 3, Array.new(F32, 7n, z))
  y2 = init_vec(128n, 0, 4, Array.new(F32, 7n, z))
  run_rounds(350n, 0, MV{a, x1, x2, y1, y2, 2166136261})
