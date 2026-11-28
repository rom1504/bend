import Base
# s1_crypto_sha1: SHA-1 (FIPS 180-2) from B-Con/crypto-algorithms/sha1.c
# BUF_LEN = 1024, ROUNDS = 3000, FNV-1a U32 checksum over 20-byte digests.

type Sha1St is Data:
  S1{+h0: U32, +h1: U32, +h2: U32, +h3: U32, +h4: U32}

type RoundSt is Type:
  RS{buf: Array<U32>, w: Array<U32>, +acc: U32}

type BlkSt is Type:
  BS{buf: Array<U32>, w: Array<U32>, +st: Sha1St}

type CompSt is Type:
  CS{w: Array<U32>, +st: Sha1St}

type BufW is Type:
  BW{buf: Array<U32>, w: Array<U32>}

def rotl(+x: U32, +n: Nat, +rn: Nat) -> U32:
  U32.or(U32.shln(x, n), U32.shrn(x, rn))

def init_buf(+rem: Nat, +i: U32, buf: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      buf
    case 1n+p:
      +v = U32.and(U32.add(U32.mul(i, 73), 19), 255)
      init_buf(p, U32.inc(i), Array.set(U32, buf, i, v))

def load_w_s3(+b0: U32, +b1: U32, +b2: U32, +wi: U32, r: Array<U32> & U32, w: Array<U32>) -> BufW:
  (buf, +b3) = r
  +word = U32.add(U32.add(U32.shln(b0, 24n), U32.shln(b1, 16n)), U32.add(U32.shln(b2, 8n), b3))
  BW{buf, Array.set(U32, w, wi, word)}

def load_w_s2(+b0: U32, +b1: U32, +j: U32, +wi: U32, r: Array<U32> & U32, w: Array<U32>) -> BufW:
  (buf, +b2) = r
  load_w_s3(b0, b1, b2, wi, Array.get(U32, buf, U32.add(j, 3)), w)

def load_w_s1(+b0: U32, +j: U32, +wi: U32, r: Array<U32> & U32, w: Array<U32>) -> BufW:
  (buf, +b1) = r
  load_w_s2(b0, b1, j, wi, Array.get(U32, buf, U32.add(j, 2)), w)

def load_w_s0(+j: U32, +wi: U32, r: Array<U32> & U32, w: Array<U32>) -> BufW:
  (buf, +b0) = r
  load_w_s1(b0, j, wi, Array.get(U32, buf, U32.inc(j)), w)

def load_w16(+rem: Nat, +i: U32, +base: U32, bw: BufW) -> BufW:
  match rem:
    case 0n:
      bw
    case 1n+p:
      BW{buf, w} = bw
      +j = U32.add(base, U32.shln(i, 2n))
      load_w16(p, U32.inc(i), base, load_w_s0(j, i, Array.get(U32, buf, j), w))

def expand_w_s4(+x0: U32, +x1: U32, +x2: U32, +i: U32, r: Array<U32> & U32) -> Array<U32>:
  (w, +x3) = r
  +v = U32.xor(U32.xor(x0, x1), U32.xor(x2, x3))
  Array.set(U32, w, i, rotl(v, 1n, 31n))

def expand_w_s3(+x0: U32, +x1: U32, +i: U32, r: Array<U32> & U32) -> Array<U32>:
  (w, +x2) = r
  expand_w_s4(x0, x1, x2, i, Array.get(U32, w, U32.sub(i, 16)))

def expand_w_s2(+x0: U32, +i: U32, r: Array<U32> & U32) -> Array<U32>:
  (w, +x1) = r
  expand_w_s3(x0, x1, i, Array.get(U32, w, U32.sub(i, 14)))

def expand_w_s1(+i: U32, r: Array<U32> & U32) -> Array<U32>:
  (w, +x0) = r
  expand_w_s2(x0, i, Array.get(U32, w, U32.sub(i, 8)))

def expand_w(+rem: Nat, +i: U32, w: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      w
    case 1n+p:
      expand_w(p, U32.inc(i), expand_w_s1(i, Array.get(U32, w, U32.sub(i, 3))))

def sha1_f2(is2: Bool, +b: U32, +c: U32, +d: U32) -> U32:
  match is2:
    case True{}:
      U32.xor(U32.xor(U32.and(b, c), U32.and(b, d)), U32.and(c, d))
    case False{}:
      U32.xor(U32.xor(b, c), d)

def sha1_f0(is0: Bool, +phase: U32, +b: U32, +c: U32, +d: U32) -> U32:
  match is0:
    case True{}:
      U32.xor(U32.and(b, c), U32.and(U32.not(b), d))
    case False{}:
      sha1_f2(U32.is_eq(phase, 2), b, c, d)

def sha1_step(+phase: U32, +kval: U32, +st: Sha1St, r: Array<U32> & U32) -> CompSt:
  S1{+a, +b, +c, +d, +e} = st
  (w1, +mi) = r
  +f = sha1_f0(U32.is_eq(phase, 0), phase, b, c, d)
  +t = U32.add(U32.add(U32.add(rotl(a, 5n, 27n), f), U32.add(e, kval)), mi)
  CS{w1, S1{t, a, rotl(b, 30n, 2n), c, d}}

def sha1_loop(+rem: Nat, +i: U32, +phase: U32, +kval: U32, cs: CompSt) -> CompSt:
  match rem:
    case 0n:
      cs
    case 1n+p:
      CS{w, +st} = cs
      sha1_loop(p, U32.inc(i), phase, kval, sha1_step(phase, kval, st, Array.get(U32, w, i)))

def sha1_fin(+h0: U32, +h1: U32, +h2: U32, +h3: U32, +h4: U32, cs: CompSt) -> CompSt:
  CS{w5, +st4} = cs
  S1{+a4, +b4, +c4, +d4, +e4} = st4
  CS{w5, S1{U32.add(h0, a4), U32.add(h1, b4), U32.add(h2, c4), U32.add(h3, d4), U32.add(h4, e4)}}

def sha1_compress(+st: Sha1St, w: Array<U32>) -> CompSt:
  S1{+h0, +h1, +h2, +h3, +h4} = st
  w1 = expand_w(64n, 16, w)
  cs1 = sha1_loop(20n, 0, 0, 1518500249, CS{w1, st})
  cs2 = sha1_loop(20n, 20, 1, 1859775393, cs1)
  cs3 = sha1_loop(20n, 40, 2, 2400959708, cs2)
  cs4 = sha1_loop(20n, 60, 3, 3395469782, cs3)
  sha1_fin(h0, h1, h2, h3, h4, cs4)

def hb_pack(buf1: Array<U32>, cs: CompSt) -> BlkSt:
  CS{w2, +st1} = cs
  BS{buf1, w2, st1}

def hb_step(+st: Sha1St, bw: BufW) -> BlkSt:
  BW{buf1, w1} = bw
  hb_pack(buf1, sha1_compress(st, w1))

def hash_blocks(+rem: Nat, +off: U32, bs: BlkSt) -> BlkSt:
  match rem:
    case 0n:
      bs
    case 1n+p:
      BS{buf, w, +st} = bs
      hash_blocks(p, U32.add(off, 64), hb_step(st, load_w16(16n, 0, off, BW{buf, w})))

def zero_w(+rem: Nat, +i: U32, w: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      w
    case 1n+p:
      zero_w(p, U32.inc(i), Array.set(U32, w, i, 0))

def fold_word(+acc: U32, +x: U32) -> U32:
  +a1 = U32.xor(U32.mul(acc, 16777619), U32.and(U32.shrn(x, 24n), 255))
  +a2 = U32.xor(U32.mul(a1, 16777619), U32.and(U32.shrn(x, 16n), 255))
  +a3 = U32.xor(U32.mul(a2, 16777619), U32.and(U32.shrn(x, 8n), 255))
  U32.xor(U32.mul(a3, 16777619), U32.and(x, 255))

def fold_sha1(+acc: U32, +st: Sha1St) -> U32:
  S1{+h0, +h1, +h2, +h3, +h4} = st
  fold_word(fold_word(fold_word(fold_word(fold_word(acc, h0), h1), h2), h3), h4)

def rr_pack(+acc: U32, buf3: Array<U32>, cs: CompSt) -> RoundSt:
  CS{w5, +st2} = cs
  RS{buf3, w5, fold_sha1(acc, st2)}

def rr_pad(+acc: U32, bs: BlkSt) -> RoundSt:
  BS{buf3, w1, +st1} = bs
  w2 = zero_w(16n, 0, w1)
  w3 = Array.set(U32, w2, 0, 2147483648)
  w4 = Array.set(U32, w3, 15, 8192)
  rr_pack(acc, buf3, sha1_compress(st1, w4))

def run_rounds(+rem: Nat, +r: U32, rs: RoundSt) -> U32:
  match rem:
    case 0n:
      RS{buf, w, +acc} = rs
      acc
    case 1n+p:
      RS{buf, w, +acc} = rs
      buf1 = Array.set(U32, buf, 0, U32.and(r, 255))
      buf2 = Array.set(U32, buf1, 1, U32.and(U32.shrn(r, 8n), 255))
      run_rounds(p, U32.inc(r), rr_pad(acc, hash_blocks(16n, 0, BS{buf2, w, S1{1732584193, 4023233417, 2562383102, 271733878, 3285377520}})))

def main() -> U32:
  buf = init_buf(1024n, 0, Array.new(U32, 10n, 0))
  w = Array.new(U32, 7n, 0)
  run_rounds(3000n, 0, RS{buf, w, 2166136261})
