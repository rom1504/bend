import Base
# s5_crypto_md5: MD5 (RFC 1321) from B-Con/crypto-algorithms/md5.c
# BUF_LEN = 1024, ROUNDS = 4500, FNV-1a U32 checksum over 16-byte digests.

type Md5St is Type:
  M5{+a: U32, +b: U32, +c: U32, +d: U32}

type RoundSt is Type:
  RS{buf: Array<U32>, m: Array<U32>, +acc: U32}

type BlkSt is Type:
  BS{buf: Array<U32>, m: Array<U32>, +h0: U32, +h1: U32, +h2: U32, +h3: U32}

type CompSt is Type:
  CS{m: Array<U32>, +a: U32, +b: U32, +c: U32, +d: U32}

type BufM is Type:
  BM{buf: Array<U32>, m: Array<U32>}

def rotl(+x: U32, +n: Nat, +rn: Nat) -> U32:
  U32.or(U32.shln(x, n), U32.shrn(x, rn))

def init_buf(+rem: Nat, +i: U32, buf: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      buf
    case 1n+p:
      init_buf(p, U32.inc(i), Array.set(U32, buf, i, U32.and(U32.add(U32.mul(i, 97), 23), 255)))

def load_m_s3(+b0: U32, +b1: U32, +b2: U32, +mi: U32, r: Array<U32> & U32, m: Array<U32>) -> BufM:
  (buf, +b3) = r
  +word = U32.add(U32.add(b0, U32.shln(b1, 8n)), U32.add(U32.shln(b2, 16n), U32.shln(b3, 24n)))
  BM{buf, Array.set(U32, m, mi, word)}

def load_m_s2(+b0: U32, +b1: U32, +j: U32, +mi: U32, r: Array<U32> & U32, m: Array<U32>) -> BufM:
  (buf, +b2) = r
  load_m_s3(b0, b1, b2, mi, Array.get(U32, buf, U32.add(j, 3)), m)

def load_m_s1(+b0: U32, +j: U32, +mi: U32, r: Array<U32> & U32, m: Array<U32>) -> BufM:
  (buf, +b1) = r
  load_m_s2(b0, b1, j, mi, Array.get(U32, buf, U32.add(j, 2)), m)

def load_m_s0(+j: U32, +mi: U32, r: Array<U32> & U32, m: Array<U32>) -> BufM:
  (buf, +b0) = r
  load_m_s1(b0, j, mi, Array.get(U32, buf, U32.inc(j)), m)

def load_m16(+rem: Nat, +i: U32, +base: U32, bm: BufM) -> BufM:
  match rem:
    case 0n:
      bm
    case 1n+p:
      BM{buf, m} = bm
      +j = U32.add(base, U32.shln(i, 2n))
      load_m16(p, U32.inc(i), base, load_m_s0(j, i, Array.get(U32, buf, j), m))

def ff(+a: U32, +b: U32, +c: U32, +d: U32, +mj: U32, +s: Nat, +rs: Nat, +t: U32) -> U32:
  +f = U32.or(U32.and(b, c), U32.and(U32.not(b), d))
  U32.add(b, rotl(U32.add(U32.add(a, f), U32.add(mj, t)), s, rs))

def gg(+a: U32, +b: U32, +c: U32, +d: U32, +mj: U32, +s: Nat, +rs: Nat, +t: U32) -> U32:
  +f = U32.or(U32.and(b, d), U32.and(c, U32.not(d)))
  U32.add(b, rotl(U32.add(U32.add(a, f), U32.add(mj, t)), s, rs))

def hh(+a: U32, +b: U32, +c: U32, +d: U32, +mj: U32, +s: Nat, +rs: Nat, +t: U32) -> U32:
  +f = U32.xor(U32.xor(b, c), d)
  U32.add(b, rotl(U32.add(U32.add(a, f), U32.add(mj, t)), s, rs))

def ii(+a: U32, +b: U32, +c: U32, +d: U32, +mj: U32, +s: Nat, +rs: Nat, +t: U32) -> U32:
  +f = U32.xor(c, U32.or(b, U32.not(d)))
  U32.add(b, rotl(U32.add(U32.add(a, f), U32.add(mj, t)), s, rs))
def step_ff(+s: Nat, +rs: Nat, +t: U32, +x: U32, +y: U32, +z: U32, +w: U32, r: Array<U32> & U32) -> CompSt:
  (m, +mj) = r
  +nx = ff(x, y, z, w, mj, s, rs, t)
  CS{m, w, nx, y, z}

def step_gg(+s: Nat, +rs: Nat, +t: U32, +x: U32, +y: U32, +z: U32, +w: U32, r: Array<U32> & U32) -> CompSt:
  (m, +mj) = r
  +nx = gg(x, y, z, w, mj, s, rs, t)
  CS{m, w, nx, y, z}

def step_hh(+s: Nat, +rs: Nat, +t: U32, +x: U32, +y: U32, +z: U32, +w: U32, r: Array<U32> & U32) -> CompSt:
  (m, +mj) = r
  +nx = hh(x, y, z, w, mj, s, rs, t)
  CS{m, w, nx, y, z}

def step_ii(+s: Nat, +rs: Nat, +t: U32, +x: U32, +y: U32, +z: U32, +w: U32, r: Array<U32> & U32) -> CompSt:
  (m, +mj) = r
  +nx = ii(x, y, z, w, mj, s, rs, t)
  CS{m, w, nx, y, z}

def r_0(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(7n, 25n, 3614090360, x, y, z, w, Array.get(U32, m, 0))

def r_1(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(12n, 20n, 3905402710, x, y, z, w, Array.get(U32, m, 1))

def r_2(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(17n, 15n, 606105819, x, y, z, w, Array.get(U32, m, 2))

def r_3(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(22n, 10n, 3250441966, x, y, z, w, Array.get(U32, m, 3))

def r_4(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(7n, 25n, 4118548399, x, y, z, w, Array.get(U32, m, 4))

def r_5(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(12n, 20n, 1200080426, x, y, z, w, Array.get(U32, m, 5))

def r_6(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(17n, 15n, 2821735955, x, y, z, w, Array.get(U32, m, 6))

def r_7(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(22n, 10n, 4249261313, x, y, z, w, Array.get(U32, m, 7))

def r_8(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(7n, 25n, 1770035416, x, y, z, w, Array.get(U32, m, 8))

def r_9(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(12n, 20n, 2336552879, x, y, z, w, Array.get(U32, m, 9))

def r_10(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(17n, 15n, 4294925233, x, y, z, w, Array.get(U32, m, 10))

def r_11(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(22n, 10n, 2304563134, x, y, z, w, Array.get(U32, m, 11))

def r_12(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(7n, 25n, 1804603682, x, y, z, w, Array.get(U32, m, 12))

def r_13(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(12n, 20n, 4254626195, x, y, z, w, Array.get(U32, m, 13))

def r_14(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(17n, 15n, 2792965006, x, y, z, w, Array.get(U32, m, 14))

def r_15(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ff(22n, 10n, 1236535329, x, y, z, w, Array.get(U32, m, 15))

def r_16(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(5n, 27n, 4129170786, x, y, z, w, Array.get(U32, m, 1))

def r_17(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(9n, 23n, 3225465664, x, y, z, w, Array.get(U32, m, 6))

def r_18(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(14n, 18n, 643717713, x, y, z, w, Array.get(U32, m, 11))

def r_19(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(20n, 12n, 3921069994, x, y, z, w, Array.get(U32, m, 0))

def r_20(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(5n, 27n, 3593408605, x, y, z, w, Array.get(U32, m, 5))

def r_21(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(9n, 23n, 38016083, x, y, z, w, Array.get(U32, m, 10))

def r_22(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(14n, 18n, 3634488961, x, y, z, w, Array.get(U32, m, 15))

def r_23(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(20n, 12n, 3889429448, x, y, z, w, Array.get(U32, m, 4))

def r_24(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(5n, 27n, 568446438, x, y, z, w, Array.get(U32, m, 9))

def r_25(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(9n, 23n, 3275163606, x, y, z, w, Array.get(U32, m, 14))

def r_26(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(14n, 18n, 4107603335, x, y, z, w, Array.get(U32, m, 3))

def r_27(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(20n, 12n, 1163531501, x, y, z, w, Array.get(U32, m, 8))

def r_28(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(5n, 27n, 2850285829, x, y, z, w, Array.get(U32, m, 13))

def r_29(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(9n, 23n, 4243563512, x, y, z, w, Array.get(U32, m, 2))

def r_30(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(14n, 18n, 1735328473, x, y, z, w, Array.get(U32, m, 7))

def r_31(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_gg(20n, 12n, 2368359562, x, y, z, w, Array.get(U32, m, 12))

def r_32(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(4n, 28n, 4294588738, x, y, z, w, Array.get(U32, m, 5))

def r_33(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(11n, 21n, 2272392833, x, y, z, w, Array.get(U32, m, 8))

def r_34(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(16n, 16n, 1839030562, x, y, z, w, Array.get(U32, m, 11))

def r_35(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(23n, 9n, 4259657740, x, y, z, w, Array.get(U32, m, 14))

def r_36(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(4n, 28n, 2763975236, x, y, z, w, Array.get(U32, m, 1))

def r_37(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(11n, 21n, 1272893353, x, y, z, w, Array.get(U32, m, 4))

def r_38(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(16n, 16n, 4139469664, x, y, z, w, Array.get(U32, m, 7))

def r_39(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(23n, 9n, 3200236656, x, y, z, w, Array.get(U32, m, 10))

def r_40(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(4n, 28n, 681279174, x, y, z, w, Array.get(U32, m, 13))

def r_41(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(11n, 21n, 3936430074, x, y, z, w, Array.get(U32, m, 0))

def r_42(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(16n, 16n, 3572445317, x, y, z, w, Array.get(U32, m, 3))

def r_43(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(23n, 9n, 76029189, x, y, z, w, Array.get(U32, m, 6))

def r_44(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(4n, 28n, 3654602809, x, y, z, w, Array.get(U32, m, 9))

def r_45(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(11n, 21n, 3873151461, x, y, z, w, Array.get(U32, m, 12))

def r_46(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(16n, 16n, 530742520, x, y, z, w, Array.get(U32, m, 15))

def r_47(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_hh(23n, 9n, 3299628645, x, y, z, w, Array.get(U32, m, 2))

def r_48(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(6n, 26n, 4096336452, x, y, z, w, Array.get(U32, m, 0))

def r_49(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(10n, 22n, 1126891415, x, y, z, w, Array.get(U32, m, 7))

def r_50(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(15n, 17n, 2878612391, x, y, z, w, Array.get(U32, m, 14))

def r_51(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(21n, 11n, 4237533241, x, y, z, w, Array.get(U32, m, 5))

def r_52(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(6n, 26n, 1700485571, x, y, z, w, Array.get(U32, m, 12))

def r_53(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(10n, 22n, 2399980690, x, y, z, w, Array.get(U32, m, 3))

def r_54(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(15n, 17n, 4293915773, x, y, z, w, Array.get(U32, m, 10))

def r_55(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(21n, 11n, 2240044497, x, y, z, w, Array.get(U32, m, 1))

def r_56(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(6n, 26n, 1873313359, x, y, z, w, Array.get(U32, m, 8))

def r_57(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(10n, 22n, 4264355552, x, y, z, w, Array.get(U32, m, 15))

def r_58(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(15n, 17n, 2734768916, x, y, z, w, Array.get(U32, m, 6))

def r_59(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(21n, 11n, 1309151649, x, y, z, w, Array.get(U32, m, 13))

def r_60(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(6n, 26n, 4149444226, x, y, z, w, Array.get(U32, m, 4))

def r_61(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(10n, 22n, 3174756917, x, y, z, w, Array.get(U32, m, 11))

def r_62(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(15n, 17n, 718787259, x, y, z, w, Array.get(U32, m, 2))

def r_63(cs: CompSt) -> CompSt:
  CS{m, +x, +y, +z, +w} = cs
  step_ii(21n, 11n, 3951481745, x, y, z, w, Array.get(U32, m, 9))

def grp_0(cs: CompSt) -> CompSt:
  c1 = r_0(cs)
  c2 = r_1(c1)
  c3 = r_2(c2)
  c4 = r_3(c3)
  c5 = r_4(c4)
  c6 = r_5(c5)
  c7 = r_6(c6)
  c8 = r_7(c7)
  c9 = r_8(c8)
  c10 = r_9(c9)
  c11 = r_10(c10)
  c12 = r_11(c11)
  c13 = r_12(c12)
  c14 = r_13(c13)
  c15 = r_14(c14)
  c16 = r_15(c15)
  c16

def grp_1(cs: CompSt) -> CompSt:
  c1 = r_16(cs)
  c2 = r_17(c1)
  c3 = r_18(c2)
  c4 = r_19(c3)
  c5 = r_20(c4)
  c6 = r_21(c5)
  c7 = r_22(c6)
  c8 = r_23(c7)
  c9 = r_24(c8)
  c10 = r_25(c9)
  c11 = r_26(c10)
  c12 = r_27(c11)
  c13 = r_28(c12)
  c14 = r_29(c13)
  c15 = r_30(c14)
  c16 = r_31(c15)
  c16

def grp_2(cs: CompSt) -> CompSt:
  c1 = r_32(cs)
  c2 = r_33(c1)
  c3 = r_34(c2)
  c4 = r_35(c3)
  c5 = r_36(c4)
  c6 = r_37(c5)
  c7 = r_38(c6)
  c8 = r_39(c7)
  c9 = r_40(c8)
  c10 = r_41(c9)
  c11 = r_42(c10)
  c12 = r_43(c11)
  c13 = r_44(c12)
  c14 = r_45(c13)
  c15 = r_46(c14)
  c16 = r_47(c15)
  c16

def grp_3(cs: CompSt) -> CompSt:
  c1 = r_48(cs)
  c2 = r_49(c1)
  c3 = r_50(c2)
  c4 = r_51(c3)
  c5 = r_52(c4)
  c6 = r_53(c5)
  c7 = r_54(c6)
  c8 = r_55(c7)
  c9 = r_56(c8)
  c10 = r_57(c9)
  c11 = r_58(c10)
  c12 = r_59(c11)
  c13 = r_60(c12)
  c14 = r_61(c13)
  c15 = r_62(c14)
  c16 = r_63(c15)
  c16

def md5_fin(+h0: U32, +h1: U32, +h2: U32, +h3: U32, cs: CompSt) -> CompSt:
  CS{m, +a, +b, +c, +d} = cs
  CS{m, U32.add(h0, a), U32.add(h1, b), U32.add(h2, c), U32.add(h3, d)}

def md5_compress(+h0: U32, +h1: U32, +h2: U32, +h3: U32, m: Array<U32>) -> CompSt:
  md5_fin(h0, h1, h2, h3, grp_3(grp_2(grp_1(grp_0(CS{m, h0, h1, h2, h3})))))

def hb_pack(buf: Array<U32>, cs: CompSt) -> BlkSt:
  CS{m, +h0, +h1, +h2, +h3} = cs
  BS{buf, m, h0, h1, h2, h3}

def hb_step(+h0: U32, +h1: U32, +h2: U32, +h3: U32, bm: BufM) -> BlkSt:
  BM{buf, m} = bm
  hb_pack(buf, md5_compress(h0, h1, h2, h3, m))

def hash_blocks(+rem: Nat, +off: U32, bs: BlkSt) -> BlkSt:
  match rem:
    case 0n:
      bs
    case 1n+p:
      BS{buf, m, +h0, +h1, +h2, +h3} = bs
      hash_blocks(p, U32.add(off, 64), hb_step(h0, h1, h2, h3, load_m16(16n, 0, off, BM{buf, m})))

def zero_m(+rem: Nat, +i: U32, m: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      m
    case 1n+p:
      zero_m(p, U32.inc(i), Array.set(U32, m, i, 0))

def fold_le(+acc: U32, +x: U32) -> U32:
  +a1 = U32.xor(U32.mul(acc, 16777619), U32.and(x, 255))
  +a2 = U32.xor(U32.mul(a1, 16777619), U32.and(U32.shrn(x, 8n), 255))
  +a3 = U32.xor(U32.mul(a2, 16777619), U32.and(U32.shrn(x, 16n), 255))
  U32.xor(U32.mul(a3, 16777619), U32.and(U32.shrn(x, 24n), 255))

def rr_pack(+acc: U32, buf: Array<U32>, cs: CompSt) -> RoundSt:
  CS{m, +h0, +h1, +h2, +h3} = cs
  +acc1 = fold_le(fold_le(fold_le(fold_le(acc, h0), h1), h2), h3)
  RS{buf, m, acc1}

def rr_pad(+acc: U32, bs: BlkSt) -> RoundSt:
  BS{buf, m, +h0, +h1, +h2, +h3} = bs
  m1 = zero_m(16n, 0, m)
  m2 = Array.set(U32, m1, 0, 128)
  m3 = Array.set(U32, m2, 14, 8192)
  rr_pack(acc, buf, md5_compress(h0, h1, h2, h3, m3))

def run_rounds(+rem: Nat, +r: U32, rs: RoundSt) -> U32:
  match rem:
    case 0n:
      RS{buf, m, +acc} = rs
      acc
    case 1n+p:
      RS{buf, m, +acc} = rs
      buf1 = Array.set(U32, Array.set(U32, buf, 0, U32.and(r, 255)), 1, U32.and(U32.shrn(r, 8n), 255))
      run_rounds(p, U32.inc(r), rr_pad(acc, hash_blocks(16n, 0, BS{buf1, m, 1732584193, 4023233417, 2562383102, 271733878})))

def main() -> U32:
  buf = init_buf(1024n, 0, Array.new(U32, 10n, 0))
  m = Array.new(U32, 4n, 0)
  run_rounds(4500n, 0, RS{buf, m, 2166136261})
