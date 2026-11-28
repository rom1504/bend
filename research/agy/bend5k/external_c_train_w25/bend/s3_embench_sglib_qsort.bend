import Base
# s3_embench_sglib_qsort: In-place iterative Quicksort from Embench-IoT sglib-combined/sglib.h
# ARR_N = 256, ROUNDS = 1500, LCG input, FNV-1a U32 checksum over sorted array samples.

type FillSt is Type:
  FS{arr: Array<U32>, +seed: U32}

type ScanSt is Type:
  SS{arr: Array<U32>, +idx: U32, +done: Bool}

type PartSt is Type:
  PS{arr: Array<U32>, +i: U32, +j: U32, +done: Bool}

type QsSt is Type:
  QS{arr: Array<U32>, slo: Array<U32>, shi: Array<U32>, +sp: U32}

type ChkSt is Type:
  CK{arr: Array<U32>, +acc: U32}

type RoundSt is Type:
  RS{arr: Array<U32>, slo: Array<U32>, shi: Array<U32>, +seed: U32, +acc: U32}

def bool_and(a: Bool, b: Bool) -> Bool:
  match a:
    case True{}:
      b
    case False{}:
      False{}

def fill_arr(+rem: Nat, +i: U32, fs: FillSt) -> FillSt:
  match rem:
    case 0n:
      fs
    case 1n+p:
      FS{arr, +seed} = fs
      +s1 = U32.add(U32.mul(seed, 1664525), 1013904223)
      fill_arr(p, U32.inc(i), FS{Array.set(U32, arr, i, U32.and(s1, 65535)), s1})

def scan_l_chk(lt: Bool, +i: U32, arr: Array<U32>) -> ScanSt:
  match lt:
    case True{}:
      SS{arr, U32.inc(i), False{}}
    case False{}:
      SS{arr, i, True{}}

def scan_l_step(+i: U32, +piv: U32, r: Array<U32> & U32) -> ScanSt:
  (arr, +v) = r
  scan_l_chk(U32.is_lt(v, piv), i, arr)

def scan_l(+rem: Nat, +piv: U32, ss: ScanSt) -> ScanSt:
  match rem:
    case 0n:
      ss
    case 1n+p:
      SS{arr, +i, +done} = ss
      match done:
        case True{}:
          SS{arr, i, True{}}
        case False{}:
          scan_l(p, piv, scan_l_step(i, piv, Array.get(U32, arr, i)))

def scan_r_chk(gt: Bool, +j: U32, arr: Array<U32>) -> ScanSt:
  match gt:
    case True{}:
      SS{arr, U32.sub(j, 1), False{}}
    case False{}:
      SS{arr, j, True{}}

def scan_r_step(+j: U32, +piv: U32, r: Array<U32> & U32) -> ScanSt:
  (arr, +v) = r
  scan_r_chk(U32.is_gt(v, piv), j, arr)

def scan_r(+rem: Nat, +piv: U32, ss: ScanSt) -> ScanSt:
  match rem:
    case 0n:
      ss
    case 1n+p:
      SS{arr, +j, +done} = ss
      match done:
        case True{}:
          SS{arr, j, True{}}
        case False{}:
          scan_r(p, piv, scan_r_step(j, piv, Array.get(U32, arr, j)))

def swap_s2(+i: U32, +j: U32, +vi: U32, r: Array<U32> & U32) -> Array<U32>:
  (arr, +vj) = r
  Array.set(U32, Array.set(U32, arr, i, vj), j, vi)

def swap_s1(+i: U32, +j: U32, r: Array<U32> & U32) -> Array<U32>:
  (arr, +vi) = r
  swap_s2(i, j, vi, Array.get(U32, arr, j))

def part_branch(le: Bool, +i: U32, +j: U32, arr: Array<U32>) -> PartSt:
  match le:
    case True{}:
      arr1 = swap_s1(i, j, Array.get(U32, arr, i))
      +i1 = U32.inc(i)
      +j1 = U32.sub(j, 1)
      # If j was 0, j1 wraps to 0xFFFFFFFF; stop immediately
      +stop = U32.is_ge(j1, 256)
      PS{arr1, i1, j1, stop}
    case False{}:
      PS{arr, i, j, True{}}

def part_after_r(+i: U32, ss: ScanSt) -> PartSt:
  SS{arr, +j, +d} = ss
  part_branch(U32.is_le(i, j), i, j, arr)

def part_after_l(+j: U32, +piv: U32, ss: ScanSt) -> PartSt:
  SS{arr, +i, +d} = ss
  part_after_r(i, scan_r(256n, piv, SS{arr, j, False{}}))

def part_loop(+rem: Nat, +piv: U32, ps: PartSt) -> PartSt:
  match rem:
    case 0n:
      ps
    case 1n+p:
      PS{arr, +i, +j, +done} = ps
      match done:
        case True{}:
          PS{arr, i, j, True{}}
        case False{}:
          part_loop(p, piv, part_after_l(j, piv, scan_l(256n, piv, SS{arr, i, False{}})))

def qs_push(cond: Bool, +lo: U32, +hi: U32, qs: QsSt) -> QsSt:
  match cond:
    case True{}:
      QS{arr, slo, shi, +sp} = qs
      QS{arr, Array.set(U32, slo, sp, lo), Array.set(U32, shi, sp, hi), U32.inc(sp)}
    case False{}:
      qs

def qs_after_part(+lo: U32, +hi: U32, slo: Array<U32>, shi: Array<U32>, +sp: U32, ps: PartSt) -> QsSt:
  PS{arr, +i, +j, +done} = ps
  +push_l = bool_and(U32.is_lt(j, 256), U32.is_lt(lo, j))
  qs1 = qs_push(push_l, lo, j, QS{arr, slo, shi, sp})
  qs_push(U32.is_lt(i, hi), i, hi, qs1)

def qs_with_piv(+lo: U32, +hi: U32, r: Array<U32> & U32, slo: Array<U32>, shi: Array<U32>, +sp: U32) -> QsSt:
  (arr, +piv) = r
  qs_after_part(lo, hi, slo, shi, sp, part_loop(256n, piv, PS{arr, lo, hi, False{}}))

def qs_pop_hi(+lo: U32, arr: Array<U32>, slo: Array<U32>, r: Array<U32> & U32, +sp: U32) -> QsSt:
  (shi, +hi) = r
  +mid = U32.shrn(U32.add(lo, hi), 1n)
  qs_with_piv(lo, hi, Array.get(U32, arr, mid), slo, shi, sp)

def qs_pop_lo(arr: Array<U32>, r: Array<U32> & U32, shi: Array<U32>, +sp: U32) -> QsSt:
  (slo, +lo) = r
  qs_pop_hi(lo, arr, slo, Array.get(U32, shi, sp), sp)

def qs_step(empty: Bool, arr: Array<U32>, slo: Array<U32>, shi: Array<U32>, +sp: U32) -> QsSt:
  match empty:
    case True{}:
      QS{arr, slo, shi, 0}
    case False{}:
      +sp1 = U32.sub(sp, 1)
      qs_pop_lo(arr, Array.get(U32, slo, sp1), shi, sp1)

def qs_loop(+rem: Nat, qs: QsSt) -> QsSt:
  match rem:
    case 0n:
      qs
    case 1n+p:
      QS{arr, slo, shi, +sp} = qs
      qs_loop(p, qs_step(U32.is_eq(sp, 0), arr, slo, shi, sp))

def chk_step(+acc: U32, r: Array<U32> & U32) -> ChkSt:
  (arr, +v) = r
  CK{arr, U32.xor(U32.mul(acc, 16777619), v)}

def chk_loop(+rem: Nat, +i: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n:
      ck
    case 1n+p:
      CK{arr, +acc} = ck
      chk_loop(p, U32.add(i, 16), chk_step(acc, Array.get(U32, arr, i)))

def rr_fin(slo: Array<U32>, shi: Array<U32>, +seed1: U32, ck: ChkSt) -> RoundSt:
  CK{arr, +acc1} = ck
  RS{arr, slo, shi, seed1, acc1}

def rr_after_qs(+seed1: U32, +acc: U32, qs: QsSt) -> RoundSt:
  QS{arr, slo, shi, +sp} = qs
  rr_fin(slo, shi, seed1, chk_loop(16n, 0, CK{arr, acc}))

def rr_after_fill(slo: Array<U32>, shi: Array<U32>, +acc: U32, fs: FillSt) -> RoundSt:
  FS{arr, +seed1} = fs
  slo1 = Array.set(U32, slo, 0, 0)
  shi1 = Array.set(U32, shi, 0, 255)
  rr_after_qs(seed1, acc, qs_loop(512n, QS{arr, slo1, shi1, 1}))

def run_rounds(+rem: Nat, rs: RoundSt) -> U32:
  match rem:
    case 0n:
      RS{arr, slo, shi, +seed, +acc} = rs
      acc
    case 1n+p:
      RS{arr, slo, shi, +seed, +acc} = rs
      run_rounds(p, rr_after_fill(slo, shi, acc, fill_arr(256n, 0, FS{arr, seed})))

def main() -> U32:
  arr = Array.new(U32, 8n, 0)
  slo = Array.new(U32, 6n, 0)
  shi = Array.new(U32, 6n, 0)
  run_rounds(1500n, RS{arr, slo, shi, 123456789, 2166136261})
