import Base
# s4_embench_sglib_hash: Chained hash table from Embench-IoT sglib-combined/sglib.h
# HTAB_SIZE = 64, N_KEYS = 256, ROUNDS = 3000, FNV-1a U32 checksum over used + query hits.

type HtabSt is Type:
  HT{buckets: Array<U32>, keys: Array<U32>, next: Array<U32>, +used: U32, +seed: U32}

type FindRes is Type:
  FR{keys: Array<U32>, next: Array<U32>, +cur: U32, +found: Bool}

type QuerySt is Type:
  QS{buckets: Array<U32>, keys: Array<U32>, next: Array<U32>, +hits: U32}

type RoundSt is Type:
  RS{buckets: Array<U32>, keys: Array<U32>, next: Array<U32>, +seed: U32, +acc: U32}

def clear_buckets(+rem: Nat, +i: U32, b: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      b
    case 1n+p:
      clear_buckets(p, U32.inc(i), Array.set(U32, b, i, 4294967295))

def find_next(eq: Bool, +cur: U32, keys: Array<U32>, r: Array<U32> & U32) -> FindRes:
  match eq:
    case True{}:
      (next, +nxt) = r
      FR{keys, next, cur, True{}}
    case False{}:
      (next, +nxt) = r
      FR{keys, next, nxt, False{}}

def find_check(+cur: U32, +target: U32, r: Array<U32> & U32, next: Array<U32>) -> FindRes:
  (keys, +k) = r
  find_next(U32.is_eq(k, target), cur, keys, Array.get(U32, next, cur))

def find_nonnull(is_null: Bool, +cur: U32, +target: U32, keys: Array<U32>, next: Array<U32>) -> FindRes:
  match is_null:
    case True{}:
      FR{keys, next, 4294967295, False{}}
    case False{}:
      find_check(cur, target, Array.get(U32, keys, cur), next)

def find_go(found: Bool, +cur: U32, +target: U32, keys: Array<U32>, next: Array<U32>) -> FindRes:
  match found:
    case True{}:
      FR{keys, next, cur, True{}}
    case False{}:
      find_nonnull(U32.is_eq(cur, 4294967295), cur, target, keys, next)

def find_chain(+rem: Nat, +target: U32, fr: FindRes) -> FindRes:
  match rem:
    case 0n:
      fr
    case 1n+p:
      FR{keys, next, +cur, +found} = fr
      find_chain(p, target, find_go(found, cur, target, keys, next))

def ins_do(found: Bool, +bidx: U32, +head: U32, +key: U32, +used: U32, +s1: U32, buckets: Array<U32>, keys: Array<U32>, next: Array<U32>) -> HtabSt:
  match found:
    case True{}:
      HT{buckets, keys, next, used, s1}
    case False{}:
      keys1 = Array.set(U32, keys, used, key)
      next1 = Array.set(U32, next, used, head)
      buckets1 = Array.set(U32, buckets, bidx, used)
      HT{buckets1, keys1, next1, U32.inc(used), s1}

def ins_after_find(+bidx: U32, +head: U32, +key: U32, +used: U32, +s1: U32, buckets: Array<U32>, fr: FindRes) -> HtabSt:
  FR{keys, next, +cur, +found} = fr
  ins_do(found, bidx, head, key, used, s1, buckets, keys, next)

def ins_step(+bidx: U32, +key: U32, +used: U32, +s1: U32, r: Array<U32> & U32, keys: Array<U32>, next: Array<U32>) -> HtabSt:
  (buckets, +head) = r
  ins_after_find(bidx, head, key, used, s1, buckets, find_chain(16n, key, FR{keys, next, head, False{}}))

def insert_loop(+rem: Nat, ht: HtabSt) -> HtabSt:
  match rem:
    case 0n:
      ht
    case 1n+p:
      HT{buckets, keys, next, +used, +seed} = ht
      +s1 = U32.add(U32.mul(seed, 1664525), 1013904223)
      +key = U32.and(s1, 1023)
      +bidx = U32.and(key, 63)
      insert_loop(p, ins_step(bidx, key, used, s1, Array.get(U32, buckets, bidx), keys, next))

def qry_after_find(+key: U32, +hits: U32, buckets: Array<U32>, fr: FindRes) -> QuerySt:
  FR{keys, next, +cur, +found} = fr
  +h1 = Bool.pick(U32, found, U32.add(hits, U32.inc(key)), hits)
  QS{buckets, keys, next, h1}

def qry_step(+key: U32, +hits: U32, r: Array<U32> & U32, keys: Array<U32>, next: Array<U32>) -> QuerySt:
  (buckets, +head) = r
  qry_after_find(key, hits, buckets, find_chain(16n, key, FR{keys, next, head, False{}}))

def query_loop(+rem: Nat, +q: U32, +r: U32, qs: QuerySt) -> QuerySt:
  match rem:
    case 0n:
      qs
    case 1n+p:
      QS{buckets, keys, next, +hits} = qs
      +key = U32.and(U32.add(U32.mul(q, 5), r), 1023)
      +bidx = U32.and(key, 63)
      query_loop(p, U32.inc(q), r, qry_step(key, hits, Array.get(U32, buckets, bidx), keys, next))

def rr_fin(+used: U32, +seed1: U32, +acc: U32, qs: QuerySt) -> RoundSt:
  QS{buckets, keys, next, +hits} = qs
  +acc1 = U32.xor(U32.xor(U32.mul(acc, 16777619), used), hits)
  RS{buckets, keys, next, seed1, acc1}

def rr_after_ins(+r: U32, +acc: U32, ht: HtabSt) -> RoundSt:
  HT{buckets, keys, next, +used, +seed1} = ht
  rr_fin(used, seed1, acc, query_loop(256n, 0, r, QS{buckets, keys, next, 0}))

def run_rounds(+rem: Nat, +r: U32, rs: RoundSt) -> U32:
  match rem:
    case 0n:
      RS{buckets, keys, next, +seed, +acc} = rs
      acc
    case 1n+p:
      RS{buckets, keys, next, +seed, +acc} = rs
      b0 = clear_buckets(64n, 0, buckets)
      run_rounds(p, U32.inc(r), rr_after_ins(r, acc, insert_loop(256n, HT{b0, keys, next, 0, seed})))

def main() -> U32:
  buckets = Array.new(U32, 6n, 4294967295)
  keys = Array.new(U32, 8n, 0)
  next = Array.new(U32, 8n, 4294967295)
  run_rounds(3000n, 0, RS{buckets, keys, next, 246813579, 2166136261})
