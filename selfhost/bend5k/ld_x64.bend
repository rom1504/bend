import Base

# selfhost/bend5k/ld_x64.bend — Standalone Pure-Bend Static ELF64 x86-64 Linker
# Links relocatable ELF64 (.o) files directly into a static Linux x86-64 ET_EXEC.
# CLI: ld_x64 <in1.o> [in2.o ...] -o <out_exe>

# --- 1. Core Helpers & 64-bit Arithmetic ---

type U64 is Data:
  U64{lo: U32, hi: U32}

type U32Pair is Data:
  U32Pair{fst: U32, snd: U32}

type LdRes<-A: Data> is Data:
  LdOk{val: A}
  LdErr{msg: String}

def ld_u64(v: U32) -> U64: U64{v, 0}

def u64_lo(v: U64) -> U32:
  U64{lo, _} = v
  lo

def u64_hi(v: U64) -> U32:
  U64{_, hi} = v
  hi

def un_pair(-A: Data, -B: Data, -R: Type, p: A & B, f: A -> B -> R) -> R:
  (a, b) = p
  f(a, b)

def un_res(-A: Data, -R: Type, r: LdRes<A>, on_err: String -> R, on_ok: A -> R) -> R:
  match r:
    case LdErr{msg}: on_err(msg)
    case LdOk{v}: on_ok(v)

def u64_add(a: U64, b: U64) -> U64:
  U64{+alo, ahi} = a
  U64{blo, bhi} = b
  +lo = U32.add(alo, blo)
  carry = Bool.to_u32(U32.is_lt(lo, alo))
  U64{lo, U32.add(U32.add(ahi, bhi), carry)}

def u64_sub(a: U64, b: U64) -> U64:
  U64{+alo, ahi} = a
  U64{+blo, bhi} = b
  lo = U32.sub(alo, blo)
  borrow = Bool.to_u32(U32.is_lt(alo, blo))
  U64{lo, U32.sub(U32.sub(ahi, bhi), borrow)}

def rev_go(-A: Data, xs: List<&2, A>, acc: List<&2, A>) -> List<&2, A>:
  match xs:
    case Nil{}: acc
    case Con{h, t}: rev_go(A, t, Con{h, acc})

def list_rev(-A: Data, xs: List<&2, A>) -> List<&2, A>: rev_go(A, xs, Nil{})

def list_app(-A: Data, xs: List<&2, A>, ys: List<&2, A>) -> List<&2, A>:
  rev_go(A, rev_go(A, xs, Nil{}), ys)

def u32_to_str_go(fuel: Nat, +n: U32, acc: String, z: Bool) -> String:
  match fuel z:
    case 1n+p False{}:
      +q = U32.div(n, 10)
      u32_to_str_go(p, q, SCon{Char.from_u32(U32.add(48, U32.mod(n, 10))), acc}, U32.is_zero(q))
    case _ _: acc

def u32_to_str(+n: U32) -> String:
  Bool.pick(String, U32.is_zero(n), "0", u32_to_str_go(12n, n, "", False{}))

def u32_max(+a: U32, +b: U32) -> U32: Bool.pick(U32, U32.is_ge(a, b), a, b)

def align_up(+v: U32, +al: U32) -> U32:
  Bool.pick(U32, U32.is_le(al, 1), v,
    (+m = U32.sub(al, 1); U32.and(U32.add(v, m), U32.xor(m, 4294967295))))

def str_rev_go(s: String, acc: String) -> String:
  match s:
    case SNil{}: acc
    case SCon{c, t}: str_rev_go(t, SCon{c, acc})

# --- 2. Dense 4-Way Bit-Trie (RaVec) & String Map (StrMap) ---

type RaVec<-A: Data> is Data:
  RVEmpty{}
  RVLeaf{val: A}
  RVNode{c0: RaVec<A>, c1: RaVec<A>, c2: RaVec<A>, c3: RaVec<A>}

def rv_set_q(-A: Data, d: Nat, +idx: U32, val: A, t: RaVec<A>, q: U32) -> RaVec<A>:
  match d t q:
    case 0n _ _: RVLeaf{val}
    case 1n+p RVNode{c0, c1, c2, c3} 0:
      +ni = U32.shrn(idx, 2n)
      RVNode{rv_set_q(A, p, ni, val, c0, U32.and(ni, 3)), c1, c2, c3}
    case 1n+p RVNode{c0, c1, c2, c3} 1:
      +ni = U32.shrn(idx, 2n)
      RVNode{c0, rv_set_q(A, p, ni, val, c1, U32.and(ni, 3)), c2, c3}
    case 1n+p RVNode{c0, c1, c2, c3} 2:
      +ni = U32.shrn(idx, 2n)
      RVNode{c0, c1, rv_set_q(A, p, ni, val, c2, U32.and(ni, 3)), c3}
    case 1n+p RVNode{c0, c1, c2, c3} _:
      +ni = U32.shrn(idx, 2n)
      RVNode{c0, c1, c2, rv_set_q(A, p, ni, val, c3, U32.and(ni, 3))}
    case 1n+p _ 0:
      +ni = U32.shrn(idx, 2n)
      RVNode{rv_set_q(A, p, ni, val, RVEmpty{}, U32.and(ni, 3)), RVEmpty{}, RVEmpty{}, RVEmpty{}}
    case 1n+p _ 1:
      +ni = U32.shrn(idx, 2n)
      RVNode{RVEmpty{}, rv_set_q(A, p, ni, val, RVEmpty{}, U32.and(ni, 3)), RVEmpty{}, RVEmpty{}}
    case 1n+p _ 2:
      +ni = U32.shrn(idx, 2n)
      RVNode{RVEmpty{}, RVEmpty{}, rv_set_q(A, p, ni, val, RVEmpty{}, U32.and(ni, 3)), RVEmpty{}}
    case 1n+p _ _:
      +ni = U32.shrn(idx, 2n)
      RVNode{RVEmpty{}, RVEmpty{}, RVEmpty{}, rv_set_q(A, p, ni, val, RVEmpty{}, U32.and(ni, 3))}

def rv_set(-A: Data, d: Nat, +idx: U32, val: A, t: RaVec<A>) -> RaVec<A>:
  rv_set_q(A, d, idx, val, t, U32.and(idx, 3))

def rv_get_q(-A: Data, d: Nat, +idx: U32, defv: A, t: RaVec<A>, q: U32) -> A:
  match d t q:
    case _ RVEmpty{} _: defv
    case _ RVLeaf{v} _: v
    case 0n RVNode{_, _, _, _} _: defv
    case 1n+p RVNode{c0, _, _, _} 0:
      +ni = U32.shrn(idx, 2n)
      rv_get_q(A, p, ni, defv, c0, U32.and(ni, 3))
    case 1n+p RVNode{_, c1, _, _} 1:
      +ni = U32.shrn(idx, 2n)
      rv_get_q(A, p, ni, defv, c1, U32.and(ni, 3))
    case 1n+p RVNode{_, _, c2, _} 2:
      +ni = U32.shrn(idx, 2n)
      rv_get_q(A, p, ni, defv, c2, U32.and(ni, 3))
    case 1n+p RVNode{_, _, _, c3} _:
      +ni = U32.shrn(idx, 2n)
      rv_get_q(A, p, ni, defv, c3, U32.and(ni, 3))

def rv_get(-A: Data, d: Nat, defv: A, +idx: U32, t: RaVec<A>) -> A:
  rv_get_q(A, d, idx, defv, t, U32.and(idx, 3))

type StrEnt is Data:
  StrEnt{key: String, val: U64}

def str_hash_go(s: String, +h: U32) -> U32:
  match s:
    case SNil{}: h
    case SCon{c, t}: str_hash_go(t, U32.xor(U32.mul(h, 33), Char.to_u32(c)))

def str_hash(s: String) -> U32: U32.and(str_hash_go(s, 5381), 16383)

def sm_find_go(xs: List<&2, StrEnt>, hit: Bool, v: U64, +k: String) -> Maybe<&2, U64>:
  match xs hit:
    case _ True{}: Some{v}
    case Nil{} False{}: None{}
    case Con{StrEnt{ek, ev}, t} False{}: sm_find_go(t, String.eq(ek, k), ev, k)

def sm_get(m: RaVec<List<&2, StrEnt>>, +k: String) -> Maybe<&2, U64>:
  sm_find_go(rv_get(List<&2, StrEnt>, 7n, Nil{}, str_hash(k), m), False{}, U64{0, 0}, k)

def sm_put(+m: RaVec<List<&2, StrEnt>>, +k: String, v: U64) -> RaVec<List<&2, StrEnt>>:
  +h = str_hash(k)
  bucket = rv_get(List<&2, StrEnt>, 7n, Nil{}, h, m)
  rv_set(List<&2, StrEnt>, 7n, h, Con{StrEnt{k, v}, bucket}, m)

# --- 3. Byte Stream, Word Packing & String Table ---

def drop_n_go(xs: List<&2, U32>, +n: U32, z: Bool) -> List<&2, U32>:
  match xs z:
    case _ True{}: xs
    case Nil{} False{}: Nil{}
    case Con{_, t} False{}:
      +n1 = U32.sub(n, 1)
      drop_n_go(t, n1, U32.is_zero(n1))

def drop_n(xs: List<&2, U32>, +n: U32) -> List<&2, U32>:
  drop_n_go(xs, n, U32.is_zero(n))

def take_n_go(xs: List<&2, U32>, +n: U32, z: Bool, acc: List<&2, U32>) ->
  List<&2, U32> & List<&2, U32>:
  match xs z:
    case _ True{}: (list_rev(U32, acc), xs)
    case Nil{} False{}: (list_rev(U32, acc), Nil{})
    case Con{h, t} False{}:
      +n1 = U32.sub(n, 1)
      take_n_go(t, n1, U32.is_zero(n1), Con{h, acc})

def take_n(xs: List<&2, U32>, +n: U32) -> List<&2, U32> & List<&2, U32>:
  take_n_go(xs, n, U32.is_zero(n), Nil{})

def pack_b(b: U32, bidx: U32) -> U32:
  match bidx:
    case 0: b
    case 1: U32.shln(b, 8n)
    case 2: U32.shln(b, 16n)
    case _: U32.shln(b, 24n)

def bytes_to_u32s_go(bs: List<&2, U32>, bidx: U32, cur: U32, acc: List<&2, U32>) -> List<&2, U32>:
  match bs bidx:
    case Nil{} 0: list_rev(U32, acc)
    case Nil{} _: list_rev(U32, Con{cur, acc})
    case Con{b, t} 0: bytes_to_u32s_go(t, 1, b, acc)
    case Con{b, t} 1: bytes_to_u32s_go(t, 2, U32.or(cur, U32.shln(b, 8n)), acc)
    case Con{b, t} 2: bytes_to_u32s_go(t, 3, U32.or(cur, U32.shln(b, 16n)), acc)
    case Con{b, t} _: bytes_to_u32s_go(t, 0, 0, Con{U32.or(cur, U32.shln(b, 24n)), acc})

def bytes_to_u32s(bs: List<&2, U32>) -> List<&2, U32>:
  bytes_to_u32s_go(bs, 0, 0, Nil{})

def strtab_fill(ws: List<&2, U32>, +idx: U32, t: RaVec<U32>) -> RaVec<U32>:
  match ws:
    case Nil{}: t
    case Con{w, rest}: strtab_fill(rest, U32.add(idx, 1), rv_set(U32, 9n, idx, w, t))

def strtab_build(bs: List<&2, U32>) -> RaVec<U32>:
  strtab_fill(bytes_to_u32s(bs), 0, RVEmpty{})

def strtab_byte_q(w: U32, q: U32) -> U32:
  match q:
    case 0: U32.and(w, 255)
    case 1: U32.and(U32.shrn(w, 8n), 255)
    case 2: U32.and(U32.shrn(w, 16n), 255)
    case _: U32.and(U32.shrn(w, 24n), 255)

def strtab_byte(tab: RaVec<U32>, +off: U32) -> U32:
  strtab_byte_q(rv_get(U32, 9n, 0, U32.shrn(off, 2n), tab), U32.and(off, 3))

def strtab_read_go(fuel: Nat, +tab: RaVec<U32>, +off: U32, b: U32, acc: String) -> String:
  match fuel b:
    case _ 0: str_rev_go(acc, "")
    case 0n _: str_rev_go(acc, "")
    case 1n+p ch:
      +no = U32.add(off, 1)
      strtab_read_go(p, tab, no, strtab_byte(tab, no), SCon{Char.from_u32(ch), acc})

def strtab_read(+tab: RaVec<U32>, +off: U32) -> String:
  strtab_read_go(1024n, tab, off, strtab_byte(tab, off), "")

def push_le2(+v: U32, acc: List<&2, U32>) -> List<&2, U32>:
  Con{U32.and(U32.shrn(v, 8n), 255), Con{U32.and(v, 255), acc}}

def push_le4(+v: U32, acc: List<&2, U32>) -> List<&2, U32>:
  Con{U32.and(U32.shrn(v, 24n), 255), Con{U32.and(U32.shrn(v, 16n), 255),
    Con{U32.and(U32.shrn(v, 8n), 255), Con{U32.and(v, 255), acc}}}}

def push_le8(v: U64, acc: List<&2, U32>) -> List<&2, U32>:
  U64{lo, hi} = v
  push_le4(hi, push_le4(lo, acc))

def zeros_go(fuel: Nat, acc: List<&2, U32>) -> List<&2, U32>:
  match fuel:
    case 0n: acc
    case 1n+p: zeros_go(p, Con{0, acc})

# --- 4. ELF64 Object Types & Parser ---

type Shdr is Data:
  Shdr{idx: U32, name_off: U32, sh_type: U32, flags: U32, off: U32,
    size: U32, link: U32, info: U32, align: U32}

type Sym is Data:
  Sym{name: String, bind: U32, stype: U32, shndx: U32, val: U64}

type Rela is Data:
  Rela{off: U32, rtype: U32, sym_idx: U32, addend: U64}

type ObjSec is Data:
  ObjSec{shndx: U32, bucket: U32, size: U32, align: U32,
    bytes: List<&2, U32>, relas: List<&2, Rela>}

type Obj is Data:
  Obj{path: String, syms: RaVec<Sym>, nsyms: U32, secs: List<&2, ObjSec>}

def parse_shdrs_go(ws: List<&2, U32>, +idx: U32, acc: List<&2, Shdr>) -> List<&2, Shdr>:
  match ws:
    case Con{w0, Con{w1, Con{w2, Con{_, Con{_, Con{_, Con{w6, Con{_,
      Con{w8, Con{_, Con{w10, Con{w11, Con{w12, Con{_, Con{_, Con{_, rest}}}}}}}}}}}}}}}}:
      parse_shdrs_go(rest, U32.add(idx, 1), Con{Shdr{idx, w0, w1, w2, w6, w8, w10, w11, w12}, acc})
    case _: list_rev(Shdr, acc)

def shdr_insert(+sh: Shdr, xs: List<&2, Shdr>) -> List<&2, Shdr>:
  Shdr{_, _, _, _, +off, _, _, _, _} = sh
  match xs:
    case Nil{}: Con{sh, Nil{}}
    case Con{+h, +t}:
      Shdr{_, _, _, _, hoff, _, _, _, _} = h
      Bool.pick(List<&2, Shdr>, U32.is_le(off, hoff), Con{sh, Con{h, t}}, Con{h, shdr_insert(sh, t)})

def shdr_sort_file(xs: List<&2, Shdr>, +acc: List<&2, Shdr>) -> List<&2, Shdr>:
  match xs:
    case Nil{}: acc
    case Con{+sh, t}:
      Shdr{_, _, +st, _, _, +sz, _, _, _} = sh
      keep = Bool.and(U32.is_ne(st, 0), Bool.and(U32.is_ne(st, 8), U32.is_gt(sz, 0)))
      acc2 = Bool.pick(List<&2, Shdr>, keep, shdr_insert(sh, acc), acc)
      shdr_sort_file(t, acc2)

def slice_secs_go(shs: List<&2, Shdr>, raw: List<&2, U32>, +pos: U32,
  acc: RaVec<List<&2, U32>>) -> RaVec<List<&2, U32>>:
  match shs:
    case Nil{}: acc
    case Con{Shdr{idx, _, _, _, +off, +sz, _, _, _}, t}:
      skip = Bool.pick(U32, U32.is_ge(off, pos), U32.sub(off, pos), 0)
      raw1 = drop_n(raw, skip)
      un_pair(List<&2, U32>, List<&2, U32>, RaVec<List<&2, U32>>, take_n(raw1, sz),
        bs => raw2 =>
          slice_secs_go(t, raw2, U32.add(off, sz), rv_set(List<&2, U32>, 8n, idx, bs, acc)))

def parse_syms_go(ws: List<&2, U32>, +idx: U32, +stab: RaVec<U32>,
  acc: RaVec<Sym>) -> U32 & RaVec<Sym>:
  match ws:
    case Con{w0, Con{+w1, Con{w2, Con{w3, Con{_, Con{_, rest}}}}}}:
      +info = U32.and(w1, 255)
      bind = U32.shrn(info, 4n)
      stype = U32.and(info, 15)
      shndx = U32.shrn(w1, 16n)
      name = strtab_read(stab, w0)
      parse_syms_go(rest, U32.add(idx, 1), stab,
        rv_set(Sym, 8n, idx, Sym{name, bind, stype, shndx, U64{w2, w3}}, acc))
    case _: (idx, acc)

def parse_relas_go(ws: List<&2, U32>, acc: List<&2, Rela>) -> List<&2, Rela>:
  match ws:
    case Con{w0, Con{_, Con{w2, Con{w3, Con{w4, Con{w5, rest}}}}}}:
      parse_relas_go(rest, Con{Rela{w0, w2, w3, U64{w4, w5}}, acc})
    case _: list_rev(Rela, acc)

def collect_relas(shs: List<&2, Shdr>, +sec_bs: RaVec<List<&2, U32>>,
  +acc: RaVec<List<&2, Rela>>) -> RaVec<List<&2, Rela>>:
  match shs:
    case Nil{}: acc
    case Con{Shdr{idx, _, 4, _, _, _, _, +info, _}, t}:
      rbs = rv_get(List<&2, U32>, 8n, Nil{}, idx, sec_bs)
      rs = parse_relas_go(bytes_to_u32s(rbs), Nil{})
      prev = rv_get(List<&2, Rela>, 8n, Nil{}, info, acc)
      collect_relas(t, sec_bs, rv_set(List<&2, Rela>, 8n, info, list_app(Rela, prev, rs), acc))
    case Con{_, t}: collect_relas(t, sec_bs, acc)

def find_symtab(shs: List<&2, Shdr>) -> Maybe<&2, U32Pair>:
  match shs:
    case Nil{}: None{}
    case Con{Shdr{idx, _, 2, _, _, _, link, _, _}, _}: Some{U32Pair{idx, link}}
    case Con{_, t}: find_symtab(t)

def sec_bucket(+sh_type: U32, +flags: U32) -> U32:
  Bool.pick(U32, U32.is_zero(U32.and(flags, 2)), 99,
    Bool.pick(U32, U32.is_eq(sh_type, 8), 3,
      Bool.pick(U32, U32.is_ne(sh_type, 1), 99,
        Bool.pick(U32, U32.is_ne(U32.and(flags, 4), 0), 0,
          Bool.pick(U32, U32.is_ne(U32.and(flags, 1), 0), 2, 1)))))

def collect_obj_secs(shs: List<&2, Shdr>, +sec_bs: RaVec<List<&2, U32>>,
  +rel_map: RaVec<List<&2, Rela>>, +acc: List<&2, ObjSec>) -> List<&2, ObjSec>:
  match shs:
    case Nil{}: list_rev(ObjSec, acc)
    case Con{Shdr{+idx, _, sh_type, flags, _, size, _, _, align}, t}:
      +bkt = sec_bucket(sh_type, flags)
      bs = rv_get(List<&2, U32>, 8n, Nil{}, idx, sec_bs)
      rs = rv_get(List<&2, Rela>, 8n, Nil{}, idx, rel_map)
      acc2 = Bool.pick(List<&2, ObjSec>, U32.is_lt(bkt, 4),
        Con{ObjSec{idx, bkt, size, align, bs, rs}, acc}, acc)
      collect_obj_secs(t, sec_bs, rel_map, acc2)

def parse_ehdr_ws(ws: List<&2, U32>, path: String) -> LdRes<U32Pair>:
  match ws:
    case Con{w0, Con{w1, Con{_, Con{_, Con{w4, Con{_, Con{_, Con{_,
      Con{_, Con{_, Con{w10, Con{_, Con{_, Con{_, Con{_, Con{w15, _}}}}}}}}}}}}}}}}:
      ok = Bool.and(U32.is_eq(w0, 1179403647),
        Bool.and(U32.is_eq(U32.and(w1, 65535), 258), U32.is_eq(w4, 4063233)))
      shnum = U32.and(w15, 65535)
      Bool.pick(LdRes<U32Pair>, ok, LdOk{U32Pair{w10, shnum}},
        LdErr{"ld_x64: not an ELF64 x86-64 ET_REL: " ++ path})
    case _: LdErr{"ld_x64: truncated ELF header: " ++ path}

def parse_ehdr(path: String, raw: List<&2, U32>) -> LdRes<U32Pair>:
  un_pair(List<&2, U32>, List<&2, U32>, LdRes<U32Pair>, take_n(raw, 64),
    hdr_bs => _ => parse_ehdr_ws(bytes_to_u32s(hdr_bs), path))

def finish_obj_syms(st: Maybe<&2, U32Pair>, path: String,
  +sec_bs: RaVec<List<&2, U32>>, secs: List<&2, ObjSec>) -> LdRes<Obj>:
  match st:
    case None{}: LdOk{Obj{path, RVEmpty{}, 0, secs}}
    case Some{U32Pair{sym_idx, str_idx}}:
      stab = strtab_build(rv_get(List<&2, U32>, 8n, Nil{}, str_idx, sec_bs))
      sym_ws = bytes_to_u32s(rv_get(List<&2, U32>, 8n, Nil{}, sym_idx, sec_bs))
      un_pair(U32, RaVec<Sym>, LdRes<Obj>, parse_syms_go(sym_ws, 0, stab, RVEmpty{}),
        nsyms => syms => LdOk{Obj{path, syms, nsyms, secs}})

def parse_elf_sh(sh_bs: List<&2, U32>, path: String, +raw: List<&2, U32>) -> LdRes<Obj>:
  +shdrs = parse_shdrs_go(bytes_to_u32s(sh_bs), 0, Nil{})
  sorted = shdr_sort_file(shdrs, Nil{})
  +sec_bs = slice_secs_go(sorted, raw, 0, RVEmpty{})
  rel_map = collect_relas(shdrs, sec_bs, RVEmpty{})
  secs = collect_obj_secs(shdrs, sec_bs, rel_map, Nil{})
  finish_obj_syms(find_symtab(shdrs), path, sec_bs, secs)

def parse_elf_body(hdr: LdRes<U32Pair>, path: String, +raw: List<&2, U32>) -> LdRes<Obj>:
  match hdr:
    case LdErr{msg}: LdErr{msg}
    case LdOk{U32Pair{shoff, shnum}}:
      un_pair(List<&2, U32>, List<&2, U32>, LdRes<Obj>,
        take_n(drop_n(raw, shoff), U32.mul(shnum, 64)),
        sh_bs => _ => parse_elf_sh(sh_bs, path, raw))

def parse_elf_obj(+path: String, +raw: List<&2, U32>) -> LdRes<Obj>:
  parse_elf_body(parse_ehdr(path, raw), path, raw)

# --- 5. Layout, Global Symbol Resolution & Relocation Patching ---

type PlacedSec is Data:
  PlacedSec{obj_idx: U32, shndx: U32, bucket: U32, pad: U32, vaddr: U32,
    size: U32, bytes: List<&2, U32>, relas: List<&2, Rela>}

type Layout is Data:
  Layout{seg0: List<&2, PlacedSec>, seg1: List<&2, PlacedSec>,
    seg0_filesz: U32, seg1_fileoff: U32, seg1_filesz: U32, seg1_memsz: U32,
    vmap: RaVec<U32>}

type Patch is Data:
  Patch{off: U32, width: U32, lo: U32, hi: U32}

type PlaceSt is Data:
  PlaceSt{cur: U32, vmap: RaVec<U32>, acc: List<&2, PlacedSec>}

def un_pst(-R: Data, st: PlaceSt, f: U32 -> RaVec<U32> -> List<&2, PlacedSec> -> R) -> R:
  PlaceSt{c, vm, a} = st
  f(c, vm, a)

def vmap_key(obj_idx: U32, shndx: U32) -> U32:
  U32.or(U32.shln(obj_idx, 8n), U32.and(shndx, 255))

def place_one(eq: Bool, +obj_idx: U32, +shndx: U32, +bkt: U32, +min_al: U32,
  +base_vaddr: U32, +cur: U32, +sz: U32, al: U32, bs: List<&2, U32>,
  rs: List<&2, Rela>, vmap: RaVec<U32>, acc: List<&2, PlacedSec>) -> PlaceSt:
  match eq:
    case False{}: PlaceSt{cur, vmap, acc}
    case True{}:
      +eal = u32_max(min_al, al)
      +aligned = align_up(cur, eal)
      pad = U32.sub(aligned, cur)
      +va = U32.add(base_vaddr, aligned)
      vm2 = rv_set(U32, 8n, vmap_key(obj_idx, shndx), va, vmap)
      PlaceSt{U32.add(aligned, sz), vm2, Con{PlacedSec{obj_idx, shndx, bkt, pad, va, sz, bs, rs}, acc}}

def place_bucket_secs(secs: List<&2, ObjSec>, +obj_idx: U32, +bkt: U32, +min_al: U32,
  +base_vaddr: U32, st: PlaceSt) -> PlaceSt:
  match secs:
    case Nil{}: st
    case Con{ObjSec{shndx, sbkt, sz, al, bs, rs}, t}:
      PlaceSt{cur, vmap, acc} = st
      st2 = place_one(U32.is_eq(sbkt, bkt), obj_idx, shndx, bkt, min_al,
        base_vaddr, cur, sz, al, bs, rs, vmap, acc)
      place_bucket_secs(t, obj_idx, bkt, min_al, base_vaddr, st2)

def place_bucket_objs(objs: List<&2, Obj>, +oidx: U32, +bkt: U32, +min_al: U32,
  +base_va: U32, st: PlaceSt) -> PlaceSt:
  match objs:
    case Nil{}: st
    case Con{Obj{_, _, _, secs}, t}:
      st2 = place_bucket_secs(secs, oidx, bkt, min_al, base_va, st)
      place_bucket_objs(t, U32.add(oidx, 1), bkt, min_al, base_va, st2)

def layout_seg1(+objs: List<&2, Obj>, +vbase: U32, +s0_fsz: U32, vm2: RaVec<U32>,
  a_s0: List<&2, PlacedSec>) -> Layout:
  +s1_foff = align_up(s0_fsz, 4096)
  +s1_va = U32.add(vbase, s1_foff)
  st_dat = place_bucket_objs(objs, 0, 2, 8, s1_va, PlaceSt{0, vm2, Nil{}})
  un_pst(Layout, st_dat, +s1_fsz => vm3 => a_dat =>
    un_pst(Layout, place_bucket_objs(objs, 0, 3, 16, s1_va, PlaceSt{s1_fsz, vm3, Nil{}}),
      c_bss => vm4 => _ =>
        Layout{list_rev(PlacedSec, a_s0), list_rev(PlacedSec, a_dat),
          s0_fsz, s1_foff, s1_fsz, c_bss, vm4}))

def layout_objs(+objs: List<&2, Obj>) -> Layout:
  +vbase: U32 = 4194304
  st_txt = place_bucket_objs(objs, 0, 0, 16, vbase, PlaceSt{176, RVEmpty{}, Nil{}})
  st_s0 = place_bucket_objs(objs, 0, 1, 16, vbase, st_txt)
  un_pst(Layout, st_s0, s0_fsz => vm2 => a_s0 => layout_seg1(objs, vbase, s0_fsz, vm2, a_s0))

def sym_vaddr(+oidx: U32, +shndx: U32, +val: U64, vmap: RaVec<U32>) -> U64:
  sec_va = rv_get(U32, 8n, 0, vmap_key(oidx, shndx), vmap)
  Bool.pick(U64, U32.is_eq(shndx, 65521), val, u64_add(ld_u64(sec_va), val))

def sm_put_if_absent(prev: Maybe<&2, U64>, +gmap: RaVec<List<&2, StrEnt>>,
  name: String, va: U64) -> RaVec<List<&2, StrEnt>>:
  match prev:
    case Some{_}: gmap
    case None{}: sm_put(gmap, name, va)

def reg_one_sym(is_def: Bool, is_weak: Bool, +oidx: U32, shndx: U32, +name: String,
  val: U64, vmap: RaVec<U32>, +gmap: RaVec<List<&2, StrEnt>>) -> RaVec<List<&2, StrEnt>>:
  match is_def is_weak:
    case False{} _: gmap
    case True{} False{}: sm_put(gmap, name, sym_vaddr(oidx, shndx, val, vmap))
    case True{} True{}:
      sm_put_if_absent(sm_get(gmap, name), gmap, name, sym_vaddr(oidx, shndx, val, vmap))

def reg_sym_ent(sym: Sym, oidx: U32, vmap: RaVec<U32>,
  gmap: RaVec<List<&2, StrEnt>>) -> RaVec<List<&2, StrEnt>>:
  Sym{name, +bind, _, +shndx, val} = sym
  is_def = Bool.and(U32.is_ne(shndx, 0), Bool.or(U32.is_eq(bind, 1), U32.is_eq(bind, 2)))
  reg_one_sym(is_def, U32.is_eq(bind, 2), oidx, shndx, name, val, vmap, gmap)

def reg_obj_syms_go(fuel: Nat, +oidx: U32, +idx: U32, +syms: RaVec<Sym>,
  +vmap: RaVec<U32>, gmap: RaVec<List<&2, StrEnt>>) -> RaVec<List<&2, StrEnt>>:
  match fuel:
    case 0n: gmap
    case 1n+p:
      gm2 = reg_sym_ent(rv_get(Sym, 8n, Sym{"", 0, 0, 0, U64{0, 0}}, idx, syms), oidx, vmap, gmap)
      reg_obj_syms_go(p, oidx, U32.add(idx, 1), syms, vmap, gm2)

def build_globals(objs: List<&2, Obj>, +oidx: U32, +vmap: RaVec<U32>,
  gmap: RaVec<List<&2, StrEnt>>) -> RaVec<List<&2, StrEnt>>:
  match objs:
    case Nil{}: gmap
    case Con{Obj{_, syms, nsyms, _}, t}:
      gm2 = reg_obj_syms_go(U32.to_nat(nsyms), oidx, 0, syms, vmap, gmap)
      build_globals(t, U32.add(oidx, 1), vmap, gm2)

def build_sym_tables(objs: List<&2, Obj>, +oidx: U32, acc: RaVec<RaVec<Sym>>) -> RaVec<RaVec<Sym>>:
  match objs:
    case Nil{}: acc
    case Con{Obj{_, syms, _, _}, t}:
      build_sym_tables(t, U32.add(oidx, 1), rv_set(RaVec<Sym>, 8n, oidx, syms, acc))

def resolve_global(found: Maybe<&2, U64>, name: String) -> LdRes<U64>:
  match found:
    case Some{va}: LdOk{va}
    case None{}: LdErr{"ld_x64: undefined symbol: " ++ name}

def resolve_sym(oidx: U32, sym: Sym, vmap: RaVec<U32>,
  gmap: RaVec<List<&2, StrEnt>>) -> LdRes<U64>:
  Sym{+name, bind, _, shndx, val} = sym
  match bind:
    case 0: LdOk{sym_vaddr(oidx, shndx, val, vmap)}
    case _: resolve_global(sm_get(gmap, name), name)

def make_patch_u64(off: U32, +rtype: U32, +sa: U64, p: U64) -> LdRes<Patch>:
  match rtype:
    case 1: LdOk{Patch{off, 8, u64_lo(sa), u64_hi(sa)}}
    case 2: LdOk{Patch{off, 4, u64_lo(u64_sub(sa, p)), 0}}
    case 4: LdOk{Patch{off, 4, u64_lo(u64_sub(sa, p)), 0}}
    case 10: LdOk{Patch{off, 4, u64_lo(sa), 0}}
    case 11: LdOk{Patch{off, 4, u64_lo(sa), 0}}
    case _: LdErr{"ld_x64: unsupported relocation type " ++ u32_to_str(rtype)}

def make_patch(off: U32, rtype: U32, s: U64, a: U64, p: U64) -> LdRes<Patch>:
  make_patch_u64(off, rtype, u64_add(s, a), p)

def resolve_one_rela(r: Rela, oidx: U32, sec_va: U32, syms: RaVec<Sym>,
  vmap: RaVec<U32>, gmap: RaVec<List<&2, StrEnt>>) -> LdRes<Patch>:
  Rela{+off, rtype, sidx, addend} = r
  sym = rv_get(Sym, 8n, Sym{"", 0, 0, 0, U64{0, 0}}, sidx, syms)
  un_res(U64, LdRes<Patch>, resolve_sym(oidx, sym, vmap, gmap),
    msg => LdErr{msg},
    s_va => make_patch(off, rtype, s_va, addend, ld_u64(U32.add(sec_va, off))))

def cons_patch(pr: LdRes<Patch>, ps: List<&2, Patch>) -> LdRes<List<&2, Patch>>:
  match pr:
    case LdErr{msg}: LdErr{msg}
    case LdOk{pt}: LdOk{Con{pt, ps}}

def resolve_relas(rs: List<&2, Rela>, +oidx: U32, +sec_va: U32, +syms: RaVec<Sym>,
  +vmap: RaVec<U32>, +gmap: RaVec<List<&2, StrEnt>>, acc: LdRes<List<&2, Patch>>) ->
  LdRes<List<&2, Patch>>:
  match rs acc:
    case _ LdErr{msg}: LdErr{msg}
    case Nil{} LdOk{ps}: LdOk{ps}
    case Con{r, t} LdOk{ps}:
      resolve_relas(t, oidx, sec_va, syms, vmap, gmap,
        cons_patch(resolve_one_rela(r, oidx, sec_va, syms, vmap, gmap), ps))

# --- 6. 16-Pass Base-4 LSD Radix Sort for Patches (O(R), Tail-Recursive) ---

type R4Bkts is Data:
  R4Bkts{b0: List<&2, Patch>, b1: List<&2, Patch>, b2: List<&2, Patch>, b3: List<&2, Patch>}

def rsort_add(q: U32, pt: Patch, b: R4Bkts) -> R4Bkts:
  match q b:
    case 0 R4Bkts{b0, b1, b2, b3}: R4Bkts{Con{pt, b0}, b1, b2, b3}
    case 1 R4Bkts{b0, b1, b2, b3}: R4Bkts{b0, Con{pt, b1}, b2, b3}
    case 2 R4Bkts{b0, b1, b2, b3}: R4Bkts{b0, b1, Con{pt, b2}, b3}
    case _ R4Bkts{b0, b1, b2, b3}: R4Bkts{b0, b1, b2, Con{pt, b3}}

def rsort_part(xs: List<&2, Patch>, +sh: Nat, b: R4Bkts) -> List<&2, Patch>:
  match xs:
    case Nil{}:
      R4Bkts{b0, b1, b2, b3} = b
      r3 = rev_go(Patch, b3, Nil{})
      r2 = rev_go(Patch, b2, r3)
      r1 = rev_go(Patch, b1, r2)
      rev_go(Patch, b0, r1)
    case Con{+pt, t}:
      Patch{off, _, _, _} = pt
      rsort_part(t, sh, rsort_add(U32.and(U32.shrn(off, sh), 3), pt, b))

def rsort_patches(xs: List<&2, Patch>) -> List<&2, Patch>:
  x1 = rsort_part(xs, 0n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x2 = rsort_part(x1, 2n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x3 = rsort_part(x2, 4n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x4 = rsort_part(x3, 6n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x5 = rsort_part(x4, 8n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x6 = rsort_part(x5, 10n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x7 = rsort_part(x6, 12n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x8 = rsort_part(x7, 14n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x9 = rsort_part(x8, 16n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x10 = rsort_part(x9, 18n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x11 = rsort_part(x10, 20n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x12 = rsort_part(x11, 22n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x13 = rsort_part(x12, 24n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x14 = rsort_part(x13, 26n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  x15 = rsort_part(x14, 28n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})
  rsort_part(x15, 30n, R4Bkts{Nil{}, Nil{}, Nil{}, Nil{}})

# --- 7. ELF64 ET_EXEC Header & Streaming Chunked Patch-Writer ---

def push_phdr(flags: U32, +off: U32, +vaddr: U32, filesz: U32, memsz: U32,
  acc: List<&2, U32>) -> List<&2, U32>:
  a1 = push_le4(1, acc)
  a2 = push_le4(flags, a1)
  a3 = push_le8(ld_u64(off), a2)
  a4 = push_le8(ld_u64(vaddr), a3)
  a5 = push_le8(ld_u64(vaddr), a4)
  a6 = push_le8(ld_u64(filesz), a5)
  a7 = push_le8(ld_u64(memsz), a6)
  push_le8(ld_u64(4096), a7)

def build_exec_hdr(entry: U64, +s0_fsz: U32, +s1_foff: U32,
  s1_fsz: U32, s1_msz: U32) -> List<&2, U32>:
  a0 = push_le4(1179403647, Nil{})
  a1 = push_le4(65794, a0)
  a2 = push_le8(U64{0, 0}, a1)
  a3 = push_le2(2, a2)
  a4 = push_le2(62, a3)
  a5 = push_le4(1, a4)
  a6 = push_le8(entry, a5)
  a7 = push_le8(ld_u64(64), a6)
  a8 = push_le8(U64{0, 0}, a7)
  a9 = push_le4(0, a8)
  a10 = push_le2(64, a9)
  a11 = push_le2(56, a10)
  a12 = push_le2(2, a11)
  a13 = push_le2(0, a12)
  a14 = push_le2(0, a13)
  a15 = push_le2(0, a14)
  a16 = push_phdr(5, 0, 4194304, s0_fsz, s0_fsz, a15)
  a17 = push_phdr(6, s1_foff, U32.add(4194304, s1_foff), s1_fsz, s1_msz, a16)
  list_rev(U32, a17)

type ChunkOut is Data:
  ChunkOut{chunk: List<&2, U32>, rem_bs: List<&2, U32>,
    rem_ps: List<&2, Patch>, next_off: U32}

def un_chunk(-R: Type, co: ChunkOut,
  f: List<&2, U32> -> List<&2, U32> -> List<&2, Patch> -> U32 -> R) -> R:
  ChunkOut{c, rbs, rps, noff} = co
  f(c, rbs, rps, noff)

def head_poff(ps: List<&2, Patch>) -> U32:
  match ps:
    case Nil{}: 4294967295
    case Con{Patch{poff, _, _, _}, _}: poff

def take_chunk_go(bs: List<&2, U32>, ps: List<&2, Patch>, done: Bool, skip: U32,
  is_hit: Bool, +cur: U32, +lim: U32, acc: List<&2, U32>) -> ChunkOut:
  match bs ps done skip is_hit:
    case _ _ True{} 0 _: ChunkOut{list_rev(U32, acc), bs, ps, cur}
    case Nil{} _ _ _ _: ChunkOut{list_rev(U32, acc), Nil{}, ps, cur}
    case Con{_, bt} Con{Patch{_, 8, plo, phi}, +pt} False{} 0 True{}:
      +nc = U32.add(cur, 1)
      take_chunk_go(bt, pt, U32.is_ge(nc, lim), 7, U32.is_eq(nc, head_poff(pt)),
        nc, lim, push_le8(U64{plo, phi}, acc))
    case Con{_, bt} Con{Patch{_, _, plo, _}, +pt} False{} 0 True{}:
      +nc = U32.add(cur, 1)
      take_chunk_go(bt, pt, U32.is_ge(nc, lim), 3, U32.is_eq(nc, head_poff(pt)),
        nc, lim, push_le4(plo, acc))
    case Con{b, bt} +ps2 False{} 0 _:
      +nc = U32.add(cur, 1)
      take_chunk_go(bt, ps2, U32.is_ge(nc, lim), 0, U32.is_eq(nc, head_poff(ps2)),
        nc, lim, Con{b, acc})
    case Con{_, bt} +ps2 _ sk _:
      +nc = U32.add(cur, 1)
      take_chunk_go(bt, ps2, U32.is_ge(nc, lim), U32.sub(sk, 1), U32.is_eq(nc, head_poff(ps2)),
        nc, lim, acc)

# --- 8. IO Helpers & Main Linker Pipeline ---

def ld_die(msg: String) -> IO(Unit):
  IO.bind(Unit, Unit, IO.print_err(msg), _ => IO.exit(1))

def close_res(-A: Data, f: File, r: LdRes<A>) -> IO(LdRes<A>):
  IO.bind(Unit, LdRes<A>, File.close(f), _ => IO.pure(LdRes<A>, r))

def write_bs_got(path: String, got: File & Result<&1, &1, U32 & String, Unit>,
  k: File -> IO(LdRes<Unit>)) -> IO(LdRes<Unit>):
  match got:
    case (f2, Done{_}): k(f2)
    case (f2, Fail{(_, msg)}): close_res(Unit, f2, LdErr{"write failed: " ++ path ++ ": " ++ msg})

def write_bs(path: String, f: File, bs: List<&2, U32>,
  k: File -> IO(LdRes<Unit>)) -> IO(LdRes<Unit>):
  match bs:
    case Nil{}: k(f)
    case Con{h, t}:
      IO.bind(File & Result<&1, &1, U32 & String, Unit>, LdRes<Unit>,
        File.write_bytes(f, Con{h, t}), got => write_bs_got(path, got, k))

def write_zeros_go(is_z: Bool, path: String, f: File, n: U32,
  k: File -> IO(LdRes<Unit>)) -> IO(LdRes<Unit>):
  match is_z:
    case True{}: k(f)
    case False{}: write_bs(path, f, zeros_go(U32.to_nat(n), Nil{}), k)

def write_zeros(path: String, f: File, +n: U32, k: File -> IO(LdRes<Unit>)) -> IO(LdRes<Unit>):
  write_zeros_go(U32.is_zero(n), path, f, n, k)

def write_chunks_go(fuel: Nat, +path: String, f: File, bs: List<&2, U32>,
  +ps: List<&2, Patch>, +cur: U32, k: File -> IO(LdRes<Unit>)) -> IO(LdRes<Unit>):
  match fuel bs:
    case _ Nil{}: k(f)
    case 0n _: close_res(Unit, f, LdErr{"ld_x64: section exceeds chunk limit"})
    case 1n+p Con{h, t}:
      un_chunk(IO(LdRes<Unit>),
        take_chunk_go(Con{h, t}, ps, False{}, 0, U32.is_eq(cur, head_poff(ps)), cur,
          U32.add(cur, 65536), Nil{}),
        ch => rbs => rps => noff =>
          write_bs(path, f, ch, f2 => write_chunks_go(p, path, f2, rbs, rps, noff, k)))

def un_res_f(-A: Data, -R: Type, r: LdRes<A>, f: File,
  on_err: File -> String -> R, on_ok: File -> A -> R) -> R:
  match r:
    case LdErr{msg}: on_err(f, msg)
    case LdOk{v}: on_ok(f, v)

def write_placed_secs(secs: List<&2, PlacedSec>, +path: String, f: File,
  +sym_tabs: RaVec<RaVec<Sym>>, +vmap: RaVec<U32>, +gmap: RaVec<List<&2, StrEnt>>,
  k: File -> IO(LdRes<Unit>)) -> IO(LdRes<Unit>):
  match secs:
    case Nil{}: k(f)
    case Con{PlacedSec{+oidx, _, _, pad, va, sz, bs, rs}, t}:
      syms = rv_get(RaVec<Sym>, 8n, RVEmpty{}, oidx, sym_tabs)
      un_res_f(List<&2, Patch>, IO(LdRes<Unit>),
        resolve_relas(rs, oidx, va, syms, vmap, gmap, LdOk{Nil{}}), f,
        f0 => msg => close_res(Unit, f0, LdErr{msg}),
        f0 => ps => write_zeros(path, f0, pad,
          f1 => write_chunks_go(U32.to_nat(U32.add(U32.shrn(sz, 16n), 2)), path, f1, bs,
            rsort_patches(ps), 0,
            f2 => write_placed_secs(t, path, f2, sym_tabs, vmap, gmap, k))))

def write_exec_opened(res: Result<&1, &1, U32 & String, File>, +out_path: String,
  hdr: List<&2, U32>, seg0: List<&2, PlacedSec>, gap: U32, seg1: List<&2, PlacedSec>,
  +sym_tabs: RaVec<RaVec<Sym>>, +vmap: RaVec<U32>, +gmap: RaVec<List<&2, StrEnt>>) ->
  IO(LdRes<Unit>):
  match res:
    case Fail{(_, msg)}: IO.pure(LdRes<Unit>, LdErr{"open failed: " ++ out_path ++ ": " ++ msg})
    case Done{f}:
      write_bs(out_path, f, hdr,
        f1 => write_placed_secs(seg0, out_path, f1, sym_tabs, vmap, gmap,
          f2 => write_zeros(out_path, f2, gap,
            f3 => write_placed_secs(seg1, out_path, f3, sym_tabs, vmap, gmap,
              f4 => close_res(Unit, f4, LdOk{Unit{}})))))

def write_exec(+out_path: String, entry: U64, lay: Layout,
  sym_tabs: RaVec<RaVec<Sym>>, gmap: RaVec<List<&2, StrEnt>>) -> IO(LdRes<Unit>):
  Layout{seg0, seg1, +s0_fsz, +s1_foff, s1_fsz, s1_msz, vmap} = lay
  hdr = build_exec_hdr(entry, s0_fsz, s1_foff, s1_fsz, s1_msz)
  gap = U32.sub(s1_foff, s0_fsz)
  IO.bind(Result<&1, &1, U32 & String, File>, LdRes<Unit>, File.open(out_path, "wx"),
    res => write_exec_opened(res, out_path, hdr, seg0, gap, seg1, sym_tabs, vmap, gmap))

def read_obj_bytes(+path: String, got: File & Result<&1, &1, U32 & String, List<&2, U32>>) ->
  IO(LdRes<Obj>):
  match got:
    case (f, Fail{(_, msg)}): close_res(Obj, f, LdErr{"read failed: " ++ path ++ ": " ++ msg})
    case (f, Done{bs}): close_res(Obj, f, parse_elf_obj(path, bs))

def read_obj_sized(+path: String, got: File & Result<&1, &1, U32 & String, U32>) -> IO(LdRes<Obj>):
  match got:
    case (f, Fail{(_, msg)}): close_res(Obj, f, LdErr{"size failed: " ++ path ++ ": " ++ msg})
    case (f, Done{sz}):
      IO.bind(File & Result<&1, &1, U32 & String, List<&2, U32>>, LdRes<Obj>,
        File.read_bytes(f, sz), r => read_obj_bytes(path, r))

def read_obj_opened(+path: String, res: Result<&1, &1, U32 & String, File>) -> IO(LdRes<Obj>):
  match res:
    case Fail{(_, msg)}: IO.pure(LdRes<Obj>, LdErr{"open failed: " ++ path ++ ": " ++ msg})
    case Done{f}:
      IO.bind(File & Result<&1, &1, U32 & String, U32>, LdRes<Obj>, File.size(f),
        r2 => read_obj_sized(path, r2))

def read_obj(+path: String) -> IO(LdRes<Obj>):
  IO.bind(Result<&1, &1, U32 & String, File>, LdRes<Obj>, File.open(path, "r"),
    res => read_obj_opened(path, res))

def read_all_objs(paths: List<&2, String>, acc: List<&2, Obj>) -> IO(LdRes<List<&2, Obj>>):
  match paths:
    case Nil{}: IO.pure(LdRes<List<&2, Obj>>, LdOk{list_rev(Obj, acc)})
    case Con{p, t}:
      IO.bind(LdRes<Obj>, LdRes<List<&2, Obj>>, read_obj(p),
        r => un_res(Obj, IO(LdRes<List<&2, Obj>>), r,
          msg => IO.pure(LdRes<List<&2, Obj>>, LdErr{msg}),
          obj => read_all_objs(t, Con{obj, acc})))

def finish_io(r: LdRes<Unit>) -> IO(Unit):
  match r:
    case LdErr{msg}: ld_die(msg)
    case LdOk{_}: IO.pure(Unit, Unit{})

def link_with_entry(ent: Maybe<&2, U64>, out_path: String, lay: Layout,
  sym_tabs: RaVec<RaVec<Sym>>, gmap: RaVec<List<&2, StrEnt>>) -> IO(Unit):
  match ent:
    case None{}: ld_die("ld_x64: undefined entry symbol _start")
    case Some{entry}:
      IO.bind(LdRes<Unit>, Unit, write_exec(out_path, entry, lay, sym_tabs, gmap),
        r => finish_io(r))

def lay_vmap(lay: Layout) -> RaVec<U32>:
  Layout{_, _, _, _, _, _, vmap} = lay
  vmap

def link_objs(out_path: String, +objs: List<&2, Obj>) -> IO(Unit):
  +lay = layout_objs(objs)
  vmap = lay_vmap(lay)
  +gmap = build_globals(objs, 0, vmap, RVEmpty{})
  sym_tabs = build_sym_tables(objs, 0, RVEmpty{})
  link_with_entry(sm_get(gmap, "_start"), out_path, lay, sym_tabs, gmap)

type CliArgs is Data:
  CliArgs{ins: List<&2, String>, out: Maybe<&2, String>}

def parse_cli_go(xs: List<&1, String>, want_o: Bool, +ins: List<&2, String>,
  out: Maybe<&2, String>) -> LdRes<CliArgs>:
  match xs want_o:
    case Nil{} True{}: LdErr{"ld_x64: missing path after -o"}
    case Nil{} False{}: LdOk{CliArgs{list_rev(String, ins), out}}
    case Con{op, t} True{}: parse_cli_go(t, False{}, ins, Some{op})
    case Con{+a, t} False{}:
      +is_o = String.eq(a, "-o")
      +is_st = String.eq(a, "-static")
      ins2 = Bool.pick(List<&2, String>, Bool.or(is_o, is_st), ins, Con{a, ins})
      parse_cli_go(t, is_o, ins2, out)

def run_loaded(r: LdRes<List<&2, Obj>>, op: String) -> IO(Unit):
  match r:
    case LdErr{msg}: ld_die(msg)
    case LdOk{objs}: link_objs(op, objs)

def run_cli_res(res: LdRes<CliArgs>) -> IO(Unit):
  match res:
    case LdErr{msg}: ld_die(msg)
    case LdOk{CliArgs{ins, out}}:
      match ins out:
        case Nil{} _: ld_die("usage: ld_x64 <in1.o> [in2.o ...] -o <out_exe>")
        case _ None{}: ld_die("usage: ld_x64 <in1.o> [in2.o ...] -o <out_exe>")
        case Con{h, t} Some{op}:
          IO.bind(LdRes<List<&2, Obj>>, Unit, read_all_objs(Con{h, t}, Nil{}),
            r => run_loaded(r, op))

def run_cli(argv: List<&1, String>) -> IO(Unit):
  match argv:
    case Nil{}: ld_die("usage: ld_x64 <in1.o> [in2.o ...] -o <out_exe>")
    case Con{_, rest}: run_cli_res(parse_cli_go(rest, False{}, Nil{}, None{}))

def main() -> IO(Unit):
  IO.bind(List<&1, String>, Unit, IO.args(), argv => run_cli(argv))
