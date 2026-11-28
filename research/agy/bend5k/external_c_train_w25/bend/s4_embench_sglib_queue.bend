import Base
# s4_embench_sglib_queue: Circular ring-buffer queue from Embench-IoT sglib-combined/sglib.h
# Q_CAP = 257, OPS = 512, ROUNDS = 5000, FNV-1a U32 checksum over dequeued elements.

type QSt is Type:
  QS{q: Array<U32>, +qi: U32, +qj: U32, +cnt: U32, +seed: U32, +acc: U32}

type RoundSt is Type:
  RS{q: Array<U32>, +seed: U32, +acc: U32}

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

def wrap_inc(+x: U32) -> U32:
  +x1 = U32.inc(x)
  Bool.pick(U32, U32.is_ge(x1, 257), 0, x1)

def op_pop(+qi: U32, +qj: U32, +cnt: U32, +s1: U32, +acc: U32, r: Array<U32> & U32) -> QSt:
  (q, +x) = r
  QS{q, wrap_inc(qi), qj, U32.sub(cnt, 1), s1, U32.xor(U32.mul(acc, 16777619), x)}

def op_else(nonempty: Bool, +qi: U32, +qj: U32, +cnt: U32, +s1: U32, +acc: U32, q: Array<U32>) -> QSt:
  match nonempty:
    case True{}:
      op_pop(qi, qj, cnt, s1, acc, Array.get(U32, q, qi))
    case False{}:
      QS{q, qi, qj, cnt, s1, acc}

def op_branch(do_push: Bool, +v: U32, +qi: U32, +qj: U32, +cnt: U32, +s1: U32, +acc: U32, q: Array<U32>) -> QSt:
  match do_push:
    case True{}:
      q1 = Array.set(U32, q, qj, v)
      QS{q1, qi, wrap_inc(qj), U32.inc(cnt), s1, acc}
    case False{}:
      op_else(U32.is_ne(qi, qj), qi, qj, cnt, s1, acc, q)

def ops_loop(+rem: Nat, qs: QSt) -> QSt:
  match rem:
    case 0n:
      qs
    case 1n+p:
      QS{q, +qi, +qj, +cnt, +seed, +acc} = qs
      +s1 = U32.add(U32.mul(seed, 1664525), 1013904223)
      +v = U32.and(s1, 65535)
      +do_push = bool_and(U32.is_lt(cnt, 200), bool_or(U32.is_ne(U32.and(v, 3), 0), U32.is_eq(cnt, 0)))
      ops_loop(p, op_branch(do_push, v, qi, qj, cnt, s1, acc, q))

def drain_step(nonempty: Bool, +qi: U32, +qj: U32, +cnt: U32, +seed: U32, +acc: U32, q: Array<U32>) -> QSt:
  match nonempty:
    case True{}:
      op_pop(qi, qj, cnt, seed, acc, Array.get(U32, q, qi))
    case False{}:
      QS{q, qi, qj, cnt, seed, acc}

def drain_loop(+rem: Nat, qs: QSt) -> RoundSt:
  match rem:
    case 0n:
      QS{q, +qi, +qj, +cnt, +seed, +acc} = qs
      RS{q, seed, acc}
    case 1n+p:
      QS{q, +qi, +qj, +cnt, +seed, +acc} = qs
      drain_loop(p, drain_step(U32.is_ne(qi, qj), qi, qj, cnt, seed, acc, q))

def run_rounds(+rem: Nat, rs: RoundSt) -> U32:
  match rem:
    case 0n:
      RS{q, +seed, +acc} = rs
      acc
    case 1n+p:
      RS{q, +seed, +acc} = rs
      run_rounds(p, drain_loop(256n, ops_loop(512n, QS{q, 0, 0, 0, seed, acc})))

def main() -> U32:
  q = Array.new(U32, 9n, 0)
  run_rounds(5000n, RS{q, 135792468, 2166136261})
