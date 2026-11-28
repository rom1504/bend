import Base
# s5_lz4_block: LZ4 block compression + decompression (lz4/lib/lz4.c format)
# SRC_LEN = 2048, DST_CAP = 2560, ROUNDS = 5000, FNV-1a U32 checksum over decompressed output + dlen.

type Lz4St is Type:
  L4{src: Array<U32>, cmp: Array<U32>, dec: Array<U32>, ht: Array<U32>, +acc: U32}

type CmpSt is Type:
  CS{src: Array<U32>, cmp: Array<U32>, ht: Array<U32>, +ip: U32, +anchor: U32, +op: U32}

type CopySt is Type:
  CP{a: Array<U32>, b: Array<U32>}

type MatchSt is Type:
  MS{src: Array<U32>, +ml: U32, +done: Bool}

type ExtSt is Type:
  ES{cmp: Array<U32>, +op: U32, +len: U32, +done: Bool}

type DecSt is Type:
  DS{cmp: Array<U32>, dec: Array<U32>, +ip: U32, +op: U32, +done: Bool}

type LenSt is Type:
  LS{cmp: Array<U32>, +ip: U32, +len: U32, +done: Bool}

type ChkSt is Type:
  CK{dec: Array<U32>, +acc: U32}

def bool_and(a: Bool, b: Bool) -> Bool:
  match a:
    case True{}:
      b
    case False{}:
      False{}

def bool_not(a: Bool) -> Bool:
  match a:
    case True{}:
      False{}
    case False{}:
      True{}

def init_src(+rem: Nat, +i: U32, src: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      src
    case 1n+p:
      +blk = U32.and(i, 63)
      +v = Bool.pick(U32, U32.is_lt(blk, 40), U32.add(97, U32.and(blk, 7)), U32.add(32, U32.and(U32.add(U32.mul(i, 31), 7), 63)))
      init_src(p, U32.inc(i), Array.set(U32, src, i, v))

def clear_ht(+rem: Nat, +i: U32, ht: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      ht
    case 1n+p:
      clear_ht(p, U32.inc(i), Array.set(U32, ht, i, 4294967295))

def read4_s3(+b0: U32, +b1: U32, +b2: U32, r: Array<U32> & U32) -> Array<U32> & U32:
  (src, +b3) = r
  (src, U32.or(U32.or(b0, U32.shln(b1, 8n)), U32.or(U32.shln(b2, 16n), U32.shln(b3, 24n))))

def read4_s2(+b0: U32, +b1: U32, +p: U32, r: Array<U32> & U32) -> Array<U32> & U32:
  (src, +b2) = r
  read4_s3(b0, b1, b2, Array.get(U32, src, U32.add(p, 3)))

def read4_s1(+b0: U32, +p: U32, r: Array<U32> & U32) -> Array<U32> & U32:
  (src, +b1) = r
  read4_s2(b0, b1, p, Array.get(U32, src, U32.add(p, 2)))

def read4_s0(+p: U32, r: Array<U32> & U32) -> Array<U32> & U32:
  (src, +b0) = r
  read4_s1(b0, p, Array.get(U32, src, U32.inc(p)))

def read4(+p: U32, src: Array<U32>) -> Array<U32> & U32:
  read4_s0(p, Array.get(U32, src, p))

def ext_step(+op: U32, +len: U32, cmp: Array<U32>) -> ExtSt:
  +ge = U32.is_ge(len, 255)
  cmp1 = Array.set(U32, cmp, op, Bool.pick(U32, ge, 255, len))
  ES{cmp1, U32.inc(op), Bool.pick(U32, ge, U32.sub(len, 255), 0), bool_not(ge)}

def emit_ext_loop(+rem: Nat, es: ExtSt) -> ExtSt:
  match rem:
    case 0n:
      es
    case 1n+p:
      ES{cmp, +op, +len, +done} = es
      match done:
        case True{}:
          ES{cmp, op, len, True{}}
        case False{}:
          emit_ext_loop(p, ext_step(op, len, cmp))

def copy_bytes_step(+di: U32, r: Array<U32> & U32, dst: Array<U32>) -> CopySt:
  (src, +v) = r
  CP{src, Array.set(U32, dst, di, v)}

def copy_bytes(+rem: Nat, +si: U32, +di: U32, cp: CopySt) -> CopySt:
  match rem:
    case 0n:
      cp
    case 1n+p:
      CP{src, dst} = cp
      copy_bytes(p, U32.inc(si), U32.inc(di), copy_bytes_step(di, Array.get(U32, src, si), dst))

def match_cmp_go(eq: Bool, +ml: U32, src: Array<U32>) -> MatchSt:
  match eq:
    case True{}:
      MS{src, U32.inc(ml), False{}}
    case False{}:
      MS{src, ml, True{}}

def match_cmp(+b1: U32, +ml: U32, r: Array<U32> & U32) -> MatchSt:
  (src, +b2) = r
  match_cmp_go(U32.is_eq(b1, b2), ml, src)

def match_s1(+p2: U32, +ml: U32, r: Array<U32> & U32) -> MatchSt:
  (src, +b1) = r
  match_cmp(b1, ml, Array.get(U32, src, p2))

def match_go(ok: Bool, +ip: U32, +ref: U32, +ml: U32, src: Array<U32>) -> MatchSt:
  match ok:
    case True{}:
      match_s1(U32.add(ref, ml), ml, Array.get(U32, src, U32.add(ip, ml)))
    case False{}:
      MS{src, ml, True{}}

def extend_match(+rem: Nat, +ip: U32, +ref: U32, ms: MatchSt) -> MatchSt:
  match rem:
    case 0n:
      ms
    case 1n+p:
      MS{src, +ml, +done} = ms
      match done:
        case True{}:
          MS{src, ml, True{}}
        case False{}:
          extend_match(p, ip, ref, match_go(U32.is_lt(U32.add(ip, ml), 2043), ip, ref, ml, src))

def emit_match_fin(+ip_new: U32, src: Array<U32>, ht: Array<U32>, es: ExtSt) -> CmpSt:
  ES{cmp, +op, +len, +done} = es
  CS{src, cmp, ht, ip_new, ip_new, op}

def emit_match_ml_ext(is15: Bool, +ip_new: U32, +ml_rem: U32, +op1: U32, src: Array<U32>, cmp2: Array<U32>, ht: Array<U32>) -> CmpSt:
  match is15:
    case True{}:
      emit_match_fin(ip_new, src, ht, emit_ext_loop(10n, ES{cmp2, op1, ml_rem, False{}}))
    case False{}:
      CS{src, cmp2, ht, ip_new, ip_new, op1}

def emit_match_ml(+ip_new: U32, +ml_code: U32, +ml_rem: U32, +off: U32, +op: U32, ht: Array<U32>, cp: CopySt) -> CmpSt:
  CP{src, cmp} = cp
  cmp1 = Array.set(U32, cmp, op, U32.and(off, 255))
  cmp2 = Array.set(U32, cmp1, U32.inc(op), U32.and(U32.shrn(off, 8n), 255))
  emit_match_ml_ext(U32.is_eq(ml_code, 15), ip_new, ml_rem, U32.add(op, 2), src, cmp2, ht)

def emit_match_lits(+anchor: U32, +lit_len: U32, +ip_new: U32, +ml_code: U32, +ml_rem: U32, +off: U32, src: Array<U32>, ht: Array<U32>, es: ExtSt) -> CmpSt:
  ES{cmp, +op, +len, +done} = es
  emit_match_ml(ip_new, ml_code, ml_rem, off, U32.add(op, lit_len), ht, copy_bytes(U32.to_nat(lit_len), anchor, op, CP{src, cmp}))

def emit_match_ll_ext(is15: Bool, +anchor: U32, +lit_len: U32, +ip_new: U32, +ml_code: U32, +ml_rem: U32, +off: U32, +op1: U32, src: Array<U32>, cmp1: Array<U32>, ht: Array<U32>) -> CmpSt:
  match is15:
    case True{}:
      emit_match_lits(anchor, lit_len, ip_new, ml_code, ml_rem, off, src, ht, emit_ext_loop(10n, ES{cmp1, op1, U32.sub(lit_len, 15), False{}}))
    case False{}:
      emit_match_lits(anchor, lit_len, ip_new, ml_code, ml_rem, off, src, ht, ES{cmp1, op1, 0, True{}})

def emit_match(+ip: U32, +ref: U32, +anchor: U32, +op: U32, ht: Array<U32>, cmp: Array<U32>, ms: MatchSt) -> CmpSt:
  MS{src, +ml, +done} = ms
  +lit_len = U32.sub(ip, anchor)
  +ll_code = Bool.pick(U32, U32.is_ge(lit_len, 15), 15, lit_len)
  +ml_base = U32.sub(ml, 4)
  +ml_code = Bool.pick(U32, U32.is_ge(ml_base, 15), 15, ml_base)
  +tok = U32.or(U32.shln(ll_code, 4n), ml_code)
  cmp1 = Array.set(U32, cmp, op, tok)
  emit_match_ll_ext(U32.is_eq(ll_code, 15), anchor, lit_len, U32.add(ip, ml), ml_code, U32.sub(ml_base, 15), U32.sub(ip, ref), U32.inc(op), src, cmp1, ht)

def cmp_chk_match(eq: Bool, +ip: U32, +ref: U32, +anchor: U32, +op: U32, src: Array<U32>, cmp: Array<U32>, ht: Array<U32>) -> CmpSt:
  match eq:
    case True{}:
      emit_match(ip, ref, anchor, op, ht, cmp, extend_match(64n, ip, ref, MS{src, 4, False{}}))
    case False{}:
      CS{src, cmp, ht, U32.inc(ip), anchor, op}

def cmp_read_ref(+ip: U32, +ref: U32, +anchor: U32, +op: U32, +v4: U32, r: Array<U32> & U32, cmp: Array<U32>, ht: Array<U32>) -> CmpSt:
  (src, +rv4) = r
  cmp_chk_match(U32.is_eq(v4, rv4), ip, ref, anchor, op, src, cmp, ht)

def cmp_check_ref(valid: Bool, +ip: U32, +ref: U32, +anchor: U32, +op: U32, +v4: U32, src: Array<U32>, cmp: Array<U32>, ht: Array<U32>) -> CmpSt:
  match valid:
    case True{}:
      cmp_read_ref(ip, ref, anchor, op, v4, read4(ref, src), cmp, ht)
    case False{}:
      CS{src, cmp, ht, U32.inc(ip), anchor, op}

def cmp_after_ht(+ip: U32, +anchor: U32, +op: U32, +hidx: U32, +v4: U32, src: Array<U32>, cmp: Array<U32>, r: Array<U32> & U32) -> CmpSt:
  (ht, +ref) = r
  ht1 = Array.set(U32, ht, hidx, ip)
  +ok_ref = bool_and(U32.is_ne(ref, 4294967295), bool_and(U32.is_lt(ref, ip), U32.is_lt(U32.sub(ip, ref), 65536)))
  cmp_check_ref(ok_ref, ip, ref, anchor, op, v4, src, cmp, ht1)

def cmp_after_r4(+ip: U32, +anchor: U32, +op: U32, r: Array<U32> & U32, cmp: Array<U32>, ht: Array<U32>) -> CmpSt:
  (src, +v4) = r
  +hidx = U32.and(U32.shrn(U32.mul(v4, 2654435761), 20n), 4095)
  cmp_after_ht(ip, anchor, op, hidx, v4, src, cmp, Array.get(U32, ht, hidx))

def cmp_step(ok: Bool, +ip: U32, +anchor: U32, +op: U32, src: Array<U32>, cmp: Array<U32>, ht: Array<U32>) -> CmpSt:
  match ok:
    case True{}:
      cmp_after_r4(ip, anchor, op, read4(ip, src), cmp, ht)
    case False{}:
      CS{src, cmp, ht, ip, anchor, op}

def cmp_loop(+rem: Nat, cs: CmpSt) -> CmpSt:
  match rem:
    case 0n:
      cs
    case 1n+p:
      CS{src, cmp, ht, +ip, +anchor, +op} = cs
      cmp_loop(p, cmp_step(U32.is_lt(ip, 2036), ip, anchor, op, src, cmp, ht))

def cmp_tail_fin(+clen: U32, ht: Array<U32>, cp: CopySt) -> CmpSt:
  CP{src, cmp} = cp
  CS{src, cmp, ht, 2048, 2048, clen}

def cmp_tail_lits(+anchor: U32, +last_len: U32, src: Array<U32>, ht: Array<U32>, es: ExtSt) -> CmpSt:
  ES{cmp, +op, +len, +done} = es
  cmp_tail_fin(U32.add(op, last_len), ht, copy_bytes(U32.to_nat(last_len), anchor, op, CP{src, cmp}))

def cmp_finish_ext(is15: Bool, +anchor: U32, +last_len: U32, +op1: U32, src: Array<U32>, cmp1: Array<U32>, ht: Array<U32>) -> CmpSt:
  match is15:
    case True{}:
      cmp_tail_lits(anchor, last_len, src, ht, emit_ext_loop(10n, ES{cmp1, op1, U32.sub(last_len, 15), False{}}))
    case False{}:
      cmp_tail_lits(anchor, last_len, src, ht, ES{cmp1, op1, 0, True{}})

def cmp_finish(cs: CmpSt) -> CmpSt:
  CS{src, cmp, ht, +ip, +anchor, +op} = cs
  +last_len = U32.sub(2048, anchor)
  +ll_code = Bool.pick(U32, U32.is_ge(last_len, 15), 15, last_len)
  cmp1 = Array.set(U32, cmp, op, U32.shln(ll_code, 4n))
  cmp_finish_ext(U32.is_eq(ll_code, 15), anchor, last_len, U32.inc(op), src, cmp1, ht)

def dec_ext_step(+ip: U32, +len: U32, r: Array<U32> & U32) -> LenSt:
  (cmp, +b) = r
  LS{cmp, U32.inc(ip), U32.add(len, b), U32.is_ne(b, 255)}

def dec_ext_loop(+rem: Nat, ls: LenSt) -> LenSt:
  match rem:
    case 0n:
      ls
    case 1n+p:
      LS{cmp, +ip, +len, +done} = ls
      match done:
        case True{}:
          LS{cmp, ip, len, True{}}
        case False{}:
          dec_ext_loop(p, dec_ext_step(ip, len, Array.get(U32, cmp, ip)))

def dec_match_copy_s(+di: U32, r: Array<U32> & U32) -> Array<U32>:
  (dec, +b) = r
  Array.set(U32, dec, di, b)

def dec_match_copy(+rem: Nat, +si: U32, +di: U32, dec: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      dec
    case 1n+p:
      dec_match_copy(p, U32.inc(si), U32.inc(di), dec_match_copy_s(di, Array.get(U32, dec, si)))

def dec_after_ml(+op: U32, +off: U32, dec: Array<U32>, ls: LenSt) -> DecSt:
  LS{cmp, +ip, +ml, +done} = ls
  +ml4 = U32.add(ml, 4)
  dec1 = dec_match_copy(U32.to_nat(ml4), U32.sub(op, off), op, dec)
  DS{cmp, dec1, ip, U32.add(op, ml4), False{}}

def dec_off_ext(is15: Bool, +ip1: U32, +op: U32, +off: U32, +ml_code: U32, cmp: Array<U32>, dec: Array<U32>) -> DecSt:
  match is15:
    case True{}:
      dec_after_ml(op, off, dec, dec_ext_loop(10n, LS{cmp, ip1, 15, False{}}))
    case False{}:
      dec_after_ml(op, off, dec, LS{cmp, ip1, ml_code, True{}})

def dec_off_hi(+ip: U32, +op: U32, +lo: U32, +ml_code: U32, r: Array<U32> & U32, dec: Array<U32>) -> DecSt:
  (cmp, +hi) = r
  +off = U32.or(lo, U32.shln(hi, 8n))
  dec_off_ext(U32.is_eq(ml_code, 15), U32.inc(ip), op, off, ml_code, cmp, dec)

def dec_off_lo(+ip: U32, +op: U32, +ml_code: U32, r: Array<U32> & U32, dec: Array<U32>) -> DecSt:
  (cmp, +lo) = r
  dec_off_hi(U32.inc(ip), op, lo, ml_code, Array.get(U32, cmp, U32.inc(ip)), dec)

def dec_after_lits_chk(ge: Bool, +ip: U32, +op: U32, +ml_code: U32, cmp: Array<U32>, dec: Array<U32>) -> DecSt:
  match ge:
    case True{}:
      DS{cmp, dec, ip, op, True{}}
    case False{}:
      dec_off_lo(ip, op, ml_code, Array.get(U32, cmp, ip), dec)

def dec_after_lits(+ip: U32, +op: U32, +clen: U32, +ml_code: U32, cp: CopySt) -> DecSt:
  CP{cmp, dec} = cp
  dec_after_lits_chk(U32.is_ge(ip, clen), ip, op, ml_code, cmp, dec)

def dec_after_ll(+op: U32, +clen: U32, +ml_code: U32, dec: Array<U32>, ls: LenSt) -> DecSt:
  LS{cmp, +ip, +ll, +done} = ls
  dec_after_lits(U32.add(ip, ll), U32.add(op, ll), clen, ml_code, copy_bytes(U32.to_nat(ll), ip, op, CP{cmp, dec}))

def dec_tok_ext(is15: Bool, +ip1: U32, +op: U32, +clen: U32, +ll_code: U32, +ml_code: U32, cmp: Array<U32>, dec: Array<U32>) -> DecSt:
  match is15:
    case True{}:
      dec_after_ll(op, clen, ml_code, dec, dec_ext_loop(10n, LS{cmp, ip1, 15, False{}}))
    case False{}:
      dec_after_ll(op, clen, ml_code, dec, LS{cmp, ip1, ll_code, True{}})

def dec_tok(+ip: U32, +op: U32, +clen: U32, r: Array<U32> & U32, dec: Array<U32>) -> DecSt:
  (cmp, +tok) = r
  +ll_code = U32.shrn(tok, 4n)
  +ml_code = U32.and(tok, 15)
  dec_tok_ext(U32.is_eq(ll_code, 15), U32.inc(ip), op, clen, ll_code, ml_code, cmp, dec)

def dec_step(ok: Bool, +ip: U32, +op: U32, +clen: U32, cmp: Array<U32>, dec: Array<U32>) -> DecSt:
  match ok:
    case True{}:
      dec_tok(ip, op, clen, Array.get(U32, cmp, ip), dec)
    case False{}:
      DS{cmp, dec, ip, op, True{}}

def dec_loop(+rem: Nat, +clen: U32, ds: DecSt) -> DecSt:
  match rem:
    case 0n:
      ds
    case 1n+p:
      DS{cmp, dec, +ip, +op, +done} = ds
      match done:
        case True{}:
          DS{cmp, dec, ip, op, True{}}
        case False{}:
          dec_loop(p, clen, dec_step(U32.is_lt(ip, clen), ip, op, clen, cmp, dec))

def chk_step(+acc: U32, r: Array<U32> & U32) -> ChkSt:
  (dec, +v) = r
  CK{dec, U32.xor(U32.mul(acc, 16777619), v)}

def chk_loop(+rem: Nat, +i: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n:
      ck
    case 1n+p:
      CK{dec, +acc} = ck
      chk_loop(p, U32.add(i, 16), chk_step(acc, Array.get(U32, dec, i)))

def rr_fin(src: Array<U32>, cmp: Array<U32>, ht: Array<U32>, +dlen: U32, ck: ChkSt) -> Lz4St:
  CK{dec, +acc} = ck
  L4{src, cmp, dec, ht, U32.xor(U32.mul(acc, 16777619), dlen)}

def rr_after_dec(src: Array<U32>, ht: Array<U32>, +acc: U32, ds: DecSt) -> Lz4St:
  DS{cmp, dec, +ip, +dlen, +done} = ds
  rr_fin(src, cmp, ht, dlen, chk_loop(128n, 0, CK{dec, acc}))

def rr_after_cmp(dec: Array<U32>, +acc: U32, cs: CmpSt) -> Lz4St:
  CS{src, cmp, ht, +ip, +anchor, +clen} = cs
  rr_after_dec(src, ht, acc, dec_loop(2048n, clen, DS{cmp, dec, 0, 0, False{}}))

def run_rounds(+rem: Nat, +r: U32, st: Lz4St) -> U32:
  match rem:
    case 0n:
      L4{src, cmp, dec, ht, +acc} = st
      acc
    case 1n+p:
      L4{src, cmp, dec, ht, +acc} = st
      src1 = Array.set(U32, Array.set(U32, src, 0, U32.add(97, U32.and(r, 15))), 1, U32.add(65, U32.and(U32.shrn(r, 4n), 15)))
      ht0 = clear_ht(4096n, 0, ht)
      run_rounds(p, U32.inc(r), rr_after_cmp(dec, acc, cmp_finish(cmp_loop(2048n, CS{src1, cmp, ht0, 0, 0, 0}))))

def main() -> U32:
  src = init_src(2048n, 0, Array.new(U32, 11n, 0))
  cmp = Array.new(U32, 12n, 0)
  dec = Array.new(U32, 11n, 0)
  ht = Array.new(U32, 12n, 4294967295)
  run_rounds(5000n, 0, L4{src, cmp, dec, ht, 2166136261})
