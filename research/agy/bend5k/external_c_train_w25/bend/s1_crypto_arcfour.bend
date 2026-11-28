import Base
# s1_crypto_arcfour: ARCFOUR (RC4) stream cipher from B-Con/crypto-algorithms/arcfour.c
# STREAM_LEN = 2048, ROUNDS = 1200, FNV-1a U32 checksum over generated stream bytes.

type Rc4St is Type:
  R4{state: Array<U32>, key: Array<U32>, +acc: U32}

type KsaSt is Type:
  KS{state: Array<U32>, key: Array<U32>, +j: U32}

type GenSt is Type:
  GS{state: Array<U32>, +i: U32, +j: U32, +acc: U32}

def init_key(+rem: Nat, +i: U32, key: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      key
    case 1n+p:
      +v = U32.and(U32.add(U32.mul(i, 29), 7), 255)
      init_key(p, U32.inc(i), Array.set(U32, key, i, v))

def init_state(+rem: Nat, +i: U32, st: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      st
    case 1n+p:
      init_state(p, U32.inc(i), Array.set(U32, st, i, i))

def ksa_s3(+i: U32, +j1: U32, +si: U32, r: Array<U32> & U32, key1: Array<U32>) -> KsaSt:
  (st2, +sj) = r
  st3 = Array.set(U32, st2, i, sj)
  st4 = Array.set(U32, st3, j1, si)
  KS{st4, key1, j1}

def ksa_s2(+i: U32, +j: U32, +si: U32, st1: Array<U32>, r: Array<U32> & U32) -> KsaSt:
  (key1, +ki) = r
  +j1 = U32.and(U32.add(U32.add(j, si), ki), 255)
  ksa_s3(i, j1, si, Array.get(U32, st1, j1), key1)

def ksa_s1(+i: U32, +j: U32, r: Array<U32> & U32, key: Array<U32>) -> KsaSt:
  (st1, +si) = r
  ksa_s2(i, j, si, st1, Array.get(U32, key, U32.and(i, 15)))

def ksa_loop(+rem: Nat, +i: U32, ks: KsaSt) -> KsaSt:
  match rem:
    case 0n:
      ks
    case 1n+p:
      KS{st, key, +j} = ks
      ksa_loop(p, U32.inc(i), ksa_s1(i, j, Array.get(U32, st, i), key))

def prga_s3(+i1: U32, +j1: U32, +acc: U32, r: Array<U32> & U32) -> GenSt:
  (st5, +b) = r
  GS{st5, i1, j1, U32.xor(U32.mul(acc, 16777619), b)}

def prga_s2(+i1: U32, +j1: U32, +si: U32, +acc: U32, r: Array<U32> & U32) -> GenSt:
  (st2, +sj) = r
  st3 = Array.set(U32, st2, i1, sj)
  st4 = Array.set(U32, st3, j1, si)
  prga_s3(i1, j1, acc, Array.get(U32, st4, U32.and(U32.add(sj, si), 255)))

def prga_s1(+i1: U32, +j: U32, +acc: U32, r: Array<U32> & U32) -> GenSt:
  (st1, +si) = r
  +j1 = U32.and(U32.add(j, si), 255)
  prga_s2(i1, j1, si, acc, Array.get(U32, st1, j1))

def prga_loop(+rem: Nat, gs: GenSt) -> GenSt:
  match rem:
    case 0n:
      gs
    case 1n+p:
      GS{st, +i, +j, +acc} = gs
      +i1 = U32.and(U32.inc(i), 255)
      prga_loop(p, prga_s1(i1, j, acc, Array.get(U32, st, i1)))

def rr_pack(key3: Array<U32>, gs: GenSt) -> Rc4St:
  GS{st2, +ie, +je, +acc1} = gs
  R4{st2, key3, acc1}

def rr_step(+acc: U32, ks: KsaSt) -> Rc4St:
  KS{st1, key3, +jend} = ks
  rr_pack(key3, prga_loop(2048n, GS{st1, 0, 0, acc}))

def run_rounds(+rem: Nat, +r: U32, rs: Rc4St) -> U32:
  match rem:
    case 0n:
      R4{st, key, +acc} = rs
      acc
    case 1n+p:
      R4{st, key, +acc} = rs
      key1 = Array.set(U32, key, 0, U32.and(r, 255))
      key2 = Array.set(U32, key1, 1, U32.and(U32.shrn(r, 8n), 255))
      st0 = init_state(256n, 0, st)
      run_rounds(p, U32.inc(r), rr_step(acc, ksa_loop(256n, 0, KS{st0, key2, 0})))

def main() -> U32:
  key = init_key(16n, 0, Array.new(U32, 4n, 0))
  st = Array.new(U32, 8n, 0)
  run_rounds(1200n, 0, R4{st, key, 2166136261})
