import Base
# s4_embench_sglib_heap: Binary max-heap priority queue from Embench-IoT sglib-combined/sglib.h
# HEAP_N = 256, ROUNDS = 2000, FNV-1a U32 checksum over every 16th popped max element.

type HeapSt is Type:
  HS{h: Array<U32>, +n: U32}

type SiftUpSt is Type:
  SU{h: Array<U32>, +i: U32, +done: Bool}

type SiftDnSt is Type:
  SD{h: Array<U32>, +i: U32, +done: Bool}

type PushSt is Type:
  PS{h: Array<U32>, +n: U32, +seed: U32}

type PopSt is Type:
  PP{h: Array<U32>, +n: U32, +acc: U32}

type RoundSt is Type:
  RS{h: Array<U32>, +seed: U32, +acc: U32}

def su_cmp(gt: Bool, +i: U32, +par: U32, +vi: U32, +vp: U32, h: Array<U32>) -> SiftUpSt:
  match gt:
    case True{}:
      h1 = Array.set(U32, Array.set(U32, h, i, vp), par, vi)
      SU{h1, par, False{}}
    case False{}:
      SU{h, i, True{}}

def su_s2(+i: U32, +par: U32, +vi: U32, r: Array<U32> & U32) -> SiftUpSt:
  (h, +vp) = r
  su_cmp(U32.is_gt(vi, vp), i, par, vi, vp, h)

def su_s1(+i: U32, +par: U32, r: Array<U32> & U32) -> SiftUpSt:
  (h, +vi) = r
  su_s2(i, par, vi, Array.get(U32, h, par))

def su_pos(gt0: Bool, +i: U32, h: Array<U32>) -> SiftUpSt:
  match gt0:
    case True{}:
      +par = U32.shrn(i, 1n)
      su_s1(i, par, Array.get(U32, h, i))
    case False{}:
      SU{h, 0, True{}}

def su_go(done: Bool, +i: U32, h: Array<U32>) -> SiftUpSt:
  match done:
    case True{}:
      SU{h, i, True{}}
    case False{}:
      su_pos(U32.is_gt(i, 0), i, h)

def sift_up(+rem: Nat, st: SiftUpSt) -> Array<U32>:
  match rem:
    case 0n:
      SU{h, +i, +done} = st
      h
    case 1n+p:
      SU{h, +i, +done} = st
      sift_up(p, su_go(done, i, h))

def push_loop(+rem: Nat, ps: PushSt) -> PushSt:
  match rem:
    case 0n:
      ps
    case 1n+p:
      PS{h, +n, +seed} = ps
      +s1 = U32.add(U32.mul(seed, 1664525), 1013904223)
      +v = U32.and(s1, 65535)
      h1 = sift_up(9n, SU{Array.set(U32, h, n, v), n, False{}})
      push_loop(p, PS{h1, U32.inc(n), s1})

def sd_swap(gt: Bool, +i: U32, +best: U32, +vi: U32, +vb: U32, h: Array<U32>) -> SiftDnSt:
  match gt:
    case True{}:
      h1 = Array.set(U32, Array.set(U32, h, i, vb), best, vi)
      SD{h1, best, False{}}
    case False{}:
      SD{h, i, True{}}

def sd_pick_r(gt: Bool, +i: U32, +l: U32, +ridx: U32, +vi: U32, +vl: U32, +vr: U32, h: Array<U32>) -> SiftDnSt:
  match gt:
    case True{}:
      sd_swap(U32.is_gt(vr, vi), i, ridx, vi, vr, h)
    case False{}:
      sd_swap(U32.is_gt(vl, vi), i, l, vi, vl, h)

def sd_get_r(+i: U32, +l: U32, +ridx: U32, +vi: U32, +vl: U32, res: Array<U32> & U32) -> SiftDnSt:
  (h, +vr) = res
  sd_pick_r(U32.is_gt(vr, vl), i, l, ridx, vi, vl, vr, h)

def sd_has_r(hasr: Bool, +i: U32, +l: U32, +ridx: U32, +vi: U32, +vl: U32, h: Array<U32>) -> SiftDnSt:
  match hasr:
    case True{}:
      sd_get_r(i, l, ridx, vi, vl, Array.get(U32, h, ridx))
    case False{}:
      sd_swap(U32.is_gt(vl, vi), i, l, vi, vl, h)

def sd_get_l(+i: U32, +l: U32, +n: U32, +vi: U32, res: Array<U32> & U32) -> SiftDnSt:
  (h, +vl) = res
  +ridx = U32.inc(l)
  sd_has_r(U32.is_lt(ridx, n), i, l, ridx, vi, vl, h)

def sd_get_i(+i: U32, +l: U32, +n: U32, res: Array<U32> & U32) -> SiftDnSt:
  (h, +vi) = res
  sd_get_l(i, l, n, vi, Array.get(U32, h, l))

def sd_has_l(hasl: Bool, +i: U32, +l: U32, +n: U32, h: Array<U32>) -> SiftDnSt:
  match hasl:
    case True{}:
      sd_get_i(i, l, n, Array.get(U32, h, i))
    case False{}:
      SD{h, i, True{}}

def sd_go(done: Bool, +i: U32, +n: U32, h: Array<U32>) -> SiftDnSt:
  match done:
    case True{}:
      SD{h, i, True{}}
    case False{}:
      +l = U32.inc(U32.shln(i, 1n))
      sd_has_l(U32.is_lt(l, n), i, l, n, h)

def sift_down(+rem: Nat, +n: U32, st: SiftDnSt) -> Array<U32>:
  match rem:
    case 0n:
      SD{h, +i, +done} = st
      h
    case 1n+p:
      SD{h, +i, +done} = st
      sift_down(p, n, sd_go(done, i, n, h))

def pop_s2(+n1: U32, +acc1: U32, r: Array<U32> & U32) -> PopSt:
  (h, +last) = r
  h1 = sift_down(9n, n1, SD{Array.set(U32, h, 0, last), 0, False{}})
  PP{h1, n1, acc1}

def pop_s1(+k: U32, +n: U32, +acc: U32, r: Array<U32> & U32) -> PopSt:
  (h, +top) = r
  +acc1 = Bool.pick(U32, U32.is_eq(U32.and(k, 15), 0), U32.xor(U32.mul(acc, 16777619), top), acc)
  +n1 = U32.sub(n, 1)
  pop_s2(n1, acc1, Array.get(U32, h, n1))

def pop_loop(+rem: Nat, +k: U32, pp: PopSt) -> PopSt:
  match rem:
    case 0n:
      pp
    case 1n+p:
      PP{h, +n, +acc} = pp
      pop_loop(p, U32.inc(k), pop_s1(k, n, acc, Array.get(U32, h, 0)))

def rr_fin(+seed1: U32, pp: PopSt) -> RoundSt:
  PP{h, +n, +acc1} = pp
  RS{h, seed1, acc1}

def rr_after_push(+acc: U32, ps: PushSt) -> RoundSt:
  PS{h, +n, +seed1} = ps
  rr_fin(seed1, pop_loop(256n, 0, PP{h, n, acc}))

def run_rounds(+rem: Nat, rs: RoundSt) -> U32:
  match rem:
    case 0n:
      RS{h, +seed, +acc} = rs
      acc
    case 1n+p:
      RS{h, +seed, +acc} = rs
      run_rounds(p, rr_after_push(acc, push_loop(256n, PS{h, 0, seed})))

def main() -> U32:
  h = Array.new(U32, 9n, 0)
  run_rounds(2000n, RS{h, 987654321, 2166136261})
