import Base
# s2_polybench_fdtd2d: PolyBench/C 4.2.1 fdtd-2d (F32, TMAX=20, NX=64, NY=64, ROUNDS=30)

type FdtdSt is Type:
  FD{ex: Array<F32>, ey: Array<F32>, hz: Array<F32>}

type Pair2 is Type:
  P2{a: Array<F32>, b: Array<F32>}

type ChkSt is Type:
  CK{hz: Array<F32>, +acc: U32}

def fdiv(+n: U32, +d: U32) -> F32:
  F32.div(U32.to_f32(n), U32.to_f32(d))

def init_row(+rem: Nat, +i: U32, +j: U32, st: FdtdSt) -> FdtdSt:
  match rem:
    case 0n:
      st
    case 1n+p:
      FD{ex, ey, hz} = st
      +idx = U32.add(U32.shln(i, 6n), j)
      +fi = U32.to_f32(i)
      +fn = U32.to_f32(64)
      +vex = F32.div(F32.mul(fi, U32.to_f32(U32.inc(j))), fn)
      +vey = F32.div(F32.mul(fi, U32.to_f32(U32.add(j, 2))), fn)
      +vhz = F32.div(F32.mul(fi, U32.to_f32(U32.add(j, 3))), fn)
      init_row(p, i, U32.inc(j), FD{Array.set(F32, ex, idx, vex), Array.set(F32, ey, idx, vey), Array.set(F32, hz, idx, vhz)})

def init_all(+rem: Nat, +i: U32, st: FdtdSt) -> FdtdSt:
  match rem:
    case 0n:
      st
    case 1n+p:
      init_all(p, U32.inc(i), init_row(64n, i, 0, st))

def set_ey0(+rem: Nat, +j: U32, +ft: F32, ey: Array<F32>) -> Array<F32>:
  match rem:
    case 0n:
      ey
    case 1n+p:
      set_ey0(p, U32.inc(j), ft, Array.set(F32, ey, j, ft))

def upd_ey_s3(+idx: U32, +c05: F32, +eyv: F32, +hcur: F32, ey: Array<F32>, r: Array<F32> & F32) -> Pair2:
  (hz, +hprev) = r
  +nv = F32.sub(eyv, F32.mul(c05, F32.sub(hcur, hprev)))
  P2{Array.set(F32, ey, idx, nv), hz}

def upd_ey_s2(+idx: U32, +pidx: U32, +c05: F32, +eyv: F32, ey: Array<F32>, r: Array<F32> & F32) -> Pair2:
  (hz, +hcur) = r
  upd_ey_s3(idx, c05, eyv, hcur, ey, Array.get(F32, hz, pidx))

def upd_ey_s1(+idx: U32, +pidx: U32, +c05: F32, r: Array<F32> & F32, hz: Array<F32>) -> Pair2:
  (ey, +eyv) = r
  upd_ey_s2(idx, pidx, c05, eyv, ey, Array.get(F32, hz, idx))

def upd_ey_j(+rem: Nat, +ibase: U32, +pbase: U32, +j: U32, +c05: F32, pr: Pair2) -> Pair2:
  match rem:
    case 0n:
      pr
    case 1n+p:
      P2{ey, hz} = pr
      +idx = U32.add(ibase, j)
      +pidx = U32.add(pbase, j)
      upd_ey_j(p, ibase, pbase, U32.inc(j), c05, upd_ey_s1(idx, pidx, c05, Array.get(F32, ey, idx), hz))

def upd_ey_i(+rem: Nat, +i: U32, +c05: F32, pr: Pair2) -> Pair2:
  match rem:
    case 0n:
      pr
    case 1n+p:
      +ibase = U32.shln(i, 6n)
      +pbase = U32.shln(U32.sub(i, 1), 6n)
      upd_ey_i(p, U32.inc(i), c05, upd_ey_j(64n, ibase, pbase, 0, c05, pr))

def upd_ex_j(+rem: Nat, +ibase: U32, +j: U32, +c05: F32, pr: Pair2) -> Pair2:
  match rem:
    case 0n:
      pr
    case 1n+p:
      P2{ex, hz} = pr
      +idx = U32.add(ibase, j)
      +pidx = U32.sub(idx, 1)
      upd_ex_j(p, ibase, U32.inc(j), c05, upd_ey_s1(idx, pidx, c05, Array.get(F32, ex, idx), hz))

def upd_ex_i(+rem: Nat, +i: U32, +c05: F32, pr: Pair2) -> Pair2:
  match rem:
    case 0n:
      pr
    case 1n+p:
      upd_ex_i(p, U32.inc(i), c05, upd_ex_j(63n, U32.shln(i, 6n), 1, c05, pr))

def upd_hz_s5(+idx: U32, +c07: F32, +ex1: F32, +ex0: F32, +ey1: F32, +ey0: F32, ex: Array<F32>, ey: Array<F32>, r: Array<F32> & F32) -> FdtdSt:
  (hz, +hzv) = r
  +diff = F32.sub(F32.add(F32.sub(ex1, ex0), ey1), ey0)
  FD{ex, ey, Array.set(F32, hz, idx, F32.sub(hzv, F32.mul(c07, diff)))}

def upd_hz_s4(+idx: U32, +c07: F32, +ex1: F32, +ex0: F32, +ey1: F32, ex: Array<F32>, r: Array<F32> & F32, hz: Array<F32>) -> FdtdSt:
  (ey, +ey0) = r
  upd_hz_s5(idx, c07, ex1, ex0, ey1, ey0, ex, ey, Array.get(F32, hz, idx))

def upd_hz_s3(+idx: U32, +c07: F32, +ex1: F32, +ex0: F32, ex: Array<F32>, r: Array<F32> & F32, hz: Array<F32>) -> FdtdSt:
  (ey, +ey1) = r
  upd_hz_s4(idx, c07, ex1, ex0, ey1, ex, Array.get(F32, ey, idx), hz)

def upd_hz_s2(+idx: U32, +nidx: U32, +c07: F32, +ex1: F32, r: Array<F32> & F32, ey: Array<F32>, hz: Array<F32>) -> FdtdSt:
  (ex, +ex0) = r
  upd_hz_s3(idx, c07, ex1, ex0, ex, Array.get(F32, ey, nidx), hz)

def upd_hz_s1(+idx: U32, +nidx: U32, +c07: F32, r: Array<F32> & F32, ey: Array<F32>, hz: Array<F32>) -> FdtdSt:
  (ex, +ex1) = r
  upd_hz_s2(idx, nidx, c07, ex1, Array.get(F32, ex, idx), ey, hz)

def upd_hz_j(+rem: Nat, +ibase: U32, +nbase: U32, +j: U32, +c07: F32, st: FdtdSt) -> FdtdSt:
  match rem:
    case 0n:
      st
    case 1n+p:
      FD{ex, ey, hz} = st
      +idx = U32.add(ibase, j)
      +nidx = U32.add(nbase, j)
      upd_hz_j(p, ibase, nbase, U32.inc(j), c07, upd_hz_s1(idx, nidx, c07, Array.get(F32, ex, U32.inc(idx)), ey, hz))

def upd_hz_i(+rem: Nat, +i: U32, +c07: F32, st: FdtdSt) -> FdtdSt:
  match rem:
    case 0n:
      st
    case 1n+p:
      upd_hz_i(p, U32.inc(i), c07, upd_hz_j(63n, U32.shln(i, 6n), U32.shln(U32.inc(i), 6n), 0, c07, st))

def tstep_after_ex(+c07: F32, ey: Array<F32>, pr: Pair2) -> FdtdSt:
  P2{ex, hz} = pr
  upd_hz_i(63n, 0, c07, FD{ex, ey, hz})

def tstep_after_ey(+c05: F32, +c07: F32, ex: Array<F32>, pr: Pair2) -> FdtdSt:
  P2{ey, hz} = pr
  tstep_after_ex(c07, ey, upd_ex_i(64n, 0, c05, P2{ex, hz}))

def t_loop(+rem: Nat, +t: U32, +c05: F32, +c07: F32, st: FdtdSt) -> FdtdSt:
  match rem:
    case 0n:
      st
    case 1n+p:
      FD{ex, ey, hz} = st
      ey1 = set_ey0(64n, 0, U32.to_f32(t), ey)
      t_loop(p, U32.inc(t), c05, c07, tstep_after_ey(c05, c07, ex, upd_ey_i(63n, 1, c05, P2{ey1, hz})))

def chk_step(+acc: U32, r: Array<F32> & F32) -> ChkSt:
  (hz, +v) = r
  CK{hz, U32.xor(U32.mul(acc, 16777619), F32.bits(v))}

def chk_loop(+rem: Nat, +i: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n:
      ck
    case 1n+p:
      CK{hz, +acc} = ck
      chk_loop(p, U32.inc(i), chk_step(acc, Array.get(F32, hz, U32.add(U32.shln(i, 6n), i))))

type RSt is Type:
  RST{st: FdtdSt, +acc: U32}

def rr_pack(ex: Array<F32>, ey: Array<F32>, ck: ChkSt) -> RSt:
  CK{hz, +acc} = ck
  RST{FD{ex, ey, hz}, acc}

def rr_after_t(+acc: U32, st: FdtdSt) -> RSt:
  FD{ex, ey, hz} = st
  rr_pack(ex, ey, chk_loop(64n, 0, CK{hz, acc}))

def run_rounds(+rem: Nat, +c05: F32, +c07: F32, rs: RSt) -> U32:
  match rem:
    case 0n:
      RST{st, +acc} = rs
      acc
    case 1n+p:
      RST{st, +acc} = rs
      st1 = init_all(64n, 0, st)
      run_rounds(p, c05, c07, rr_after_t(acc, t_loop(20n, 0, c05, c07, st1)))

def main() -> U32:
  +z = U32.to_f32(0)
  ex = Array.new(F32, 12n, z)
  ey = Array.new(F32, 12n, z)
  hz = Array.new(F32, 12n, z)
  run_rounds(30n, fdiv(1, 2), fdiv(7, 10), RST{FD{ex, ey, hz}, 2166136261})
