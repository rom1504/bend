import Base

# rt_x64.bend — Pure-Bend Emitted x86-64 Runtime for bend5k (safe, verified)
# =====================================================================
# Emits a standalone relocatable ELF64 object (rt_x64.o) implementing all 15
# Phase111/113/118 runtime symbols, linking with rt_os_shim.o (no runtime-agy.o).

# --- 1. Byte Buffer & Utilities ---

type Buf is Data:
  Buf{len: U32, rev: List<&2, U32>}

def b_new() -> Buf:
  Buf{0, Nil{}}

def b_len(b: Buf) -> U32:
  Buf{n, _} = b
  n

def b_u8(b: Buf, v: U32) -> Buf:
  Buf{n, r} = b
  Buf{U32.add(n, 1), Con{U32.and(v, 255), r}}

def b_u16(b: Buf, +v: U32) -> Buf:
  b_u8(b_u8(b, v), U32.shrn(v, 8n))

def b_u32(b: Buf, +v: U32) -> Buf:
  b_u16(b_u16(b, v), U32.shrn(v, 16n))

def b_u64(b: Buf, lo: U32, hi: U32) -> Buf:
  b_u32(b_u32(b, lo), hi)

def b_zeros_go(n: Nat, b: Buf) -> Buf:
  match n:
    case 0n: b
    case 1n+p: b_zeros_go(p, b_u8(b, 0))

def b_zeros(b: Buf, n: U32) -> Buf: b_zeros_go(U32.to_nat(n), b)

def b_pad(b: Buf, +al: U32) -> Buf:
  Buf{+n, r} = b
  +m = U32.and(n, U32.sub(al, 1))
  b_zeros(Buf{n, r}, Bool.pick(U32, U32.is_zero(m), 0, U32.sub(al, m)))

def b_str_go(s: String, b: Buf) -> Buf:
  match s:
    case SNil{}: b
    case SCon{Chr{c}, t}: b_str_go(t, b_u8(b, c))

def b_str(b: Buf, s: String) -> Buf: b_str_go(s, b)

def b_cstr(b: Buf, s: String) -> Buf: b_u8(b_str(b, s), 0)

def l_rev_go(-A: Data, xs: List<&2, A>, acc: List<&2, A>) -> List<&2, A>:
  match xs:
    case Nil{}: acc
    case Con{h, t}: l_rev_go(A, t, Con{h, acc})

def l_rev(-A: Data, xs: List<&2, A>) -> List<&2, A>: l_rev_go(A, xs, Nil{})

def l_len_go(-A: Data, xs: List<&2, A>, acc: U32) -> U32:
  match xs:
    case Nil{}: acc
    case Con{_, t}: l_len_go(A, t, U32.add(acc, 1))

def l_len(-A: Data, xs: List<&2, A>) -> U32: l_len_go(A, xs, 0)

def l_app_rev(-A: Data, xs: List<&2, A>, acc: List<&2, A>) -> List<&2, A>:
  match xs:
    case Nil{}: acc
    case Con{h, t}: l_app_rev(A, t, Con{h, acc})

def l_app(-A: Data, xs: List<&2, A>, ys: List<&2, A>) -> List<&2, A>:
  l_app_rev(A, l_rev(A, xs), ys)

def b_to_list(b: Buf) -> List<&2, U32>:
  Buf{_, r} = b
  l_rev(U32, r)

def b_app_list_go(xs: List<&2, U32>, b: Buf) -> Buf:
  match xs:
    case Nil{}: b
    case Con{h, t}: b_app_list_go(t, b_u8(b, h))

def b_app_list(b: Buf, xs: List<&2, U32>) -> Buf: b_app_list_go(xs, b)

def b_app(a: Buf, b: Buf) -> Buf: b_app_list(a, b_to_list(b))

def s_eq(a: String, b: String) -> Bool:
  match a b:
    case SNil{} SNil{}: True{}
    case SCon{Chr{x}, xt} SCon{Chr{y}, yt}: Bool.and(U32.is_eq(x, y), s_eq(xt, yt))
    case _ _: False{}

# --- 2. Compact x86-64 Assembler IR ---
# Regs: 0=RAX 1=RCX 2=RDX 3=RBX 4=RSP 5=RBP 6=RSI 7=RDI 8=R8..15=R15
# CC:   2=B 3=AE 4=E 5=NE 6=BE 7=A 8=S 9=NS 12=L 13=GE 14=LE 15=G

type Inst is Data:
  ILbl{id: U32}
  IGlb{name: String, is_g: Bool}
  IPush{r: U32}
  IPop{r: U32}
  IRet{}
  IMovRR{w64: Bool, d: U32, s: U32}
  IMov32{d: U32, imm: U32}
  IMov64{d: U32, lo: U32, hi: U32}
  ILd64{d: U32, b: U32, disp: U32}
  ISt64{b: U32, disp: U32, s: U32}
  ILd32{d: U32, b: U32, disp: U32}
  ISt32{b: U32, disp: U32, s: U32}
  ILd8{d: U32, b: U32, disp: U32}
  ISt8{b: U32, disp: U32, s: U32}
  ILdIdx64{d: U32, b: U32, idx: U32, sc: U32}
  IStIdx64{b: U32, idx: U32, sc: U32, s: U32}
  ILdIdx32{d: U32, b: U32, idx: U32, sc: U32}
  IStIdx32{b: U32, idx: U32, sc: U32, s: U32}
  ILdIdx8{d: U32, b: U32, idx: U32}
  IStIdx8{b: U32, idx: U32, s: U32}
  ILea{d: U32, b: U32, disp: U32}
  ILeaRip{d: U32, sym: String, add: U32}
  IAluRR{op: U32, w64: Bool, d: U32, s: U32}
  IAluRI{op: U32, w64: Bool, d: U32, imm: U32}
  ITestRR{w64: Bool, a: U32, b: U32}
  ITestRI{d: U32, imm: U32}
  IShI{op: U32, w64: Bool, d: U32, amt: U32}
  IShCL{op: U32, w64: Bool, d: U32}
  IUnary{op: U32, w64: Bool, d: U32}
  IImulRR{w64: Bool, d: U32, s: U32}
  IBsr{d: U32, s: U32}
  ISetCC{cc: U32, d: U32}
  ICmovCC{cc: U32, d: U32, s: U32}
  IJmp{lbl: U32}
  IJcc{cc: U32, lbl: U32}
  ICallLbl{lbl: U32}
  ICallSym{sym: String}
  IJmpSym{sym: String}
  ICallReg{r: U32}
  ICmpxchg32{b: U32, s: U32}
  ICmpxchg64{b: U32, s: U32}
  IXadd64{b: U32, s: U32}
  IXchg32{b: U32, s: U32}
  ISse{op: U32, a: U32, b: U32}
  IRaw{n: U32, w: U32}

type Asm is Data:
  Asm{rev: List<&2, Inst>, nlbl: U32}

def a_new() -> Asm: Asm{Nil{}, 1}

def em(a: Asm, i: Inst) -> Asm:
  Asm{r, n} = a
  Asm{Con{i, r}, n}

def ems_go(xs: List<&2, Inst>, a: Asm) -> Asm:
  match xs:
    case Nil{}: a
    case Con{h, t}: ems_go(t, em(a, h))

def ems(a: Asm, xs: List<&2, Inst>) -> Asm: ems_go(xs, a)

def a_lbl(a: Asm) -> Asm & U32:
  Asm{r, +n} = a
  (Asm{r, U32.add(n, 1)}, n)

# REX / ModRM / SIB encoding helpers
def rex_b(w: U32, r: U32, x: U32, b: U32) -> U32:
  U32.or(64, U32.or(U32.shln(w, 3n),
    U32.or(U32.shln(U32.and(U32.shrn(r, 3n), 1), 2n),
    U32.or(U32.shln(U32.and(U32.shrn(x, 3n), 1), 1n),
      U32.and(U32.shrn(b, 3n), 1)))))

def b_if(c: Bool, b: Buf, t: Buf -> Buf, f: Buf -> Buf) -> Buf:
  match c:
    case True{}: t(b)
    case False{}: f(b)

def b_rex(buf: Buf, w64: Bool, +r: U32, +x: U32, +b: U32) -> Buf:
  +v = rex_b(Bool.to_u32(w64), r, x, b)
  b_if(U32.is_eq(v, 64), buf, x => x, x => b_u8(x, v))

def b_rex_force(buf: Buf, w64: Bool, +r: U32, +x: U32, +b: U32) -> Buf:
  b_u8(buf, rex_b(Bool.to_u32(w64), r, x, b))

def modrm(md: U32, reg: U32, rm: U32) -> U32:
  U32.or(U32.shln(md, 6n), U32.or(U32.shln(U32.and(reg, 7), 3n), U32.and(rm, 7)))

def sib(sc: U32, idx: U32, base: U32) -> U32:
  U32.or(U32.shln(sc, 6n), U32.or(U32.shln(U32.and(idx, 7), 3n), U32.and(base, 7)))

def b_disp_go(is_z: Bool, is_i8: Bool, is_rsp: Bool, buf: Buf, +reg: U32, +b7: U32,
  +disp: U32) -> Buf:
  match is_z is_i8:
    case True{} _:
      b0 = b_u8(buf, modrm(0, reg, b7))
      b_if(is_rsp, b0, x => b_u8(x, 36), x => x)
    case False{} True{}:
      b0 = b_u8(buf, modrm(1, reg, b7))
      b1 = b_if(is_rsp, b0, x => b_u8(x, 36), x => x)
      b_u8(b1, disp)
    case False{} False{}:
      b0 = b_u8(buf, modrm(2, reg, b7))
      b1 = b_if(is_rsp, b0, x => b_u8(x, 36), x => x)
      b_u32(b1, disp)

def b_disp(buf: Buf, +reg: U32, +base: U32, +disp: U32) -> Buf:
  +b7 = U32.and(base, 7)
  +is_rsp = U32.is_eq(b7, 4)
  +is_z = Bool.and(U32.is_zero(disp), U32.is_ne(b7, 5))
  +is_i8 = Bool.or(U32.is_le(disp, 127), U32.is_ge(disp, 4294967168))
  b_disp_go(is_z, is_i8, is_rsp, buf, reg, b7, disp)

def b_sib_mem(buf: Buf, +reg: U32, +base: U32, +idx: U32, +sc: U32) -> Buf:
  +b7 = U32.and(base, 7)
  b_if(U32.is_eq(b7, 5), buf,
    x => b_u8(b_u8(b_u8(x, modrm(1, reg, 4)), sib(sc, idx, b7)), 0),
    x => b_u8(b_u8(x, modrm(0, reg, 4)), sib(sc, idx, b7)))

def alu_rr_opc(op: U32) -> U32:
  match op:
    case 0: 1
    case 1: 9
    case 4: 33
    case 5: 41
    case 6: 49
    case _: 57

def b_alu_ri_go(is_i8: Bool, b0: Buf, op: U32, d: U32, imm: U32) -> Buf:
  match is_i8:
    case True{}: b_u8(b_u8(b_u8(b0, 131), modrm(3, op, d)), imm)
    case False{}: b_u32(b_u8(b_u8(b0, 129), modrm(3, op, d)), imm)

def b_alu_ri(buf: Buf, +op: U32, w64: Bool, +d: U32, +imm: U32) -> Buf:
  +is_i8 = Bool.or(U32.is_le(imm, 127), U32.is_ge(imm, 4294967168))
  b_alu_ri_go(is_i8, b_rex(buf, w64, 0, 0, d), op, d, imm)

def b_sse(buf: Buf, +op: U32, +a: U32, +b: U32) -> Buf:
  match op:
    case 0: b_u8(b_u8(b_u8(b_rex(b_u8(buf, 102), False{}, a, 0, b), 15), 110), modrm(3, a, b))
    case 1: b_u8(b_u8(b_u8(b_rex(b_u8(buf, 102), False{}, b, 0, a), 15), 126), modrm(3, b, a))
    case 2: b_u8(b_u8(b_u8(b_rex(b_u8(buf, 243), False{}, a, 0, b), 15), 88), modrm(3, a, b))
    case 3: b_u8(b_u8(b_u8(b_rex(b_u8(buf, 243), False{}, a, 0, b), 15), 92), modrm(3, a, b))
    case 4: b_u8(b_u8(b_u8(b_rex(b_u8(buf, 243), False{}, a, 0, b), 15), 89), modrm(3, a, b))
    case 5: b_u8(b_u8(b_u8(b_rex(b_u8(buf, 243), False{}, a, 0, b), 15), 94), modrm(3, a, b))
    case 6: b_u8(b_u8(b_u8(b_rex(b_u8(buf, 243), False{}, a, 0, b), 15), 81), modrm(3, a, b))
    case 7: b_u8(b_u8(b_u8(b_rex(buf, False{}, a, 0, b), 15), 46), modrm(3, a, b))
    case 8: b_u8(b_u8(b_u8(b_rex(b_u8(buf, 243), True{}, a, 0, b), 15), 42), modrm(3, a, b))
    case _: b_u8(b_u8(b_u8(b_rex(b_u8(buf, 243), True{}, a, 0, b), 15), 44), modrm(3, a, b))

def b_raw(buf: Buf, n: U32, +w: U32) -> Buf:
  match n:
    case 0: buf
    case 1: b_u8(buf, w)
    case 2: b_u16(buf, w)
    case 3: b_u8(b_u16(buf, w), U32.shrn(w, 16n))
    case _: b_u32(buf, w)

# --- 3. 2-Pass Label Resolution & Encoding ---

type LblEnt is Data:
  LblEnt{id: U32, off: U32}

type SymDef is Data:
  SymDef{name: String, is_g: Bool, off: U32}

type Reloc is Data:
  Reloc{off: U32, sym: String, rtype: U32, add: U32}

def lbl_find(ls: List<&2, LblEnt>, +id: U32) -> U32:
  match ls:
    case Nil{}: 0
    case Con{LblEnt{k, v}, t}: Bool.pick(U32, U32.is_eq(k, id), v, lbl_find(t, id))

def enc_inst(inst: Inst, ls: List<&2, LblEnt>, +buf: Buf,
  rels: List<&2, Reloc>) -> Buf & List<&2, Reloc>:
  match inst:
    case ILbl{_}: (buf, rels)
    case IGlb{_, _}: (buf, rels)
    case IPush{+r}: (b_u8(b_rex(buf, False{}, 0, 0, r), U32.add(80, U32.and(r, 7))), rels)
    case IPop{+r}: (b_u8(b_rex(buf, False{}, 0, 0, r), U32.add(88, U32.and(r, 7))), rels)
    case IRet{}: (b_u8(buf, 195), rels)
    case IMovRR{w, +d, +s}: (b_u8(b_u8(b_rex(buf, w, s, 0, d), 137), modrm(3, s, d)), rels)
    case IMov32{+d, imm}:
      (b_u32(b_u8(b_rex(buf, False{}, 0, 0, d), U32.add(184, U32.and(d, 7))), imm), rels)
    case IMov64{+d, lo, hi}:
      (b_u64(b_u8(b_rex(buf, True{}, 0, 0, d), U32.add(184, U32.and(d, 7))), lo, hi), rels)
    case ILd64{+d, +b, disp}: (b_disp(b_u8(b_rex(buf, True{}, d, 0, b), 139), d, b, disp), rels)
    case ISt64{+b, disp, +s}: (b_disp(b_u8(b_rex(buf, True{}, s, 0, b), 137), s, b, disp), rels)
    case ILd32{+d, +b, disp}: (b_disp(b_u8(b_rex(buf, False{}, d, 0, b), 139), d, b, disp), rels)
    case ISt32{+b, disp, +s}: (b_disp(b_u8(b_rex(buf, False{}, s, 0, b), 137), s, b, disp), rels)
    case ILd8{+d, +b, disp}:
      (b_disp(b_u8(b_u8(b_rex(buf, False{}, d, 0, b), 15), 182), d, b, disp), rels)
    case ISt8{+b, disp, +s}:
      b0 = b_if(Bool.or(U32.is_ge(s, 4), U32.is_ge(b, 8)), buf,
        x => b_rex_force(x, False{}, s, 0, b), x => x)
      (b_disp(b_u8(b0, 136), s, b, disp), rels)
    case ILdIdx64{+d, +b, +idx, sc}:
      (b_sib_mem(b_u8(b_rex(buf, True{}, d, idx, b), 139), d, b, idx, sc), rels)
    case IStIdx64{+b, +idx, sc, +s}:
      (b_sib_mem(b_u8(b_rex(buf, True{}, s, idx, b), 137), s, b, idx, sc), rels)
    case ILdIdx32{+d, +b, +idx, sc}:
      (b_sib_mem(b_u8(b_rex(buf, False{}, d, idx, b), 139), d, b, idx, sc), rels)
    case IStIdx32{+b, +idx, sc, +s}:
      (b_sib_mem(b_u8(b_rex(buf, False{}, s, idx, b), 137), s, b, idx, sc), rels)
    case ILdIdx8{+d, +b, +idx}:
      (b_sib_mem(b_u8(b_u8(b_rex(buf, False{}, d, idx, b), 15), 182), d, b, idx, 0), rels)
    case IStIdx8{+b, +idx, +s}:
      b0 = b_if(Bool.or(U32.is_ge(s, 4), Bool.or(U32.is_ge(b, 8), U32.is_ge(idx, 8))), buf,
        x => b_rex_force(x, False{}, s, idx, b), x => x)
      (b_sib_mem(b_u8(b0, 136), s, b, idx, 0), rels)
    case ILea{+d, +b, disp}: (b_disp(b_u8(b_rex(buf, True{}, d, 0, b), 141), d, b, disp), rels)
    case ILeaRip{+d, sym, add}:
      +off = b_len(buf)
      b0 = b_u32(b_u8(b_u8(b_rex(buf, True{}, d, 0, 0), 141), modrm(0, d, 5)), 0)
      (b0, Con{Reloc{U32.add(off, 3), sym, 2, U32.sub(add, 4)}, rels})
    case IAluRR{op, w, +d, +s}:
      (b_u8(b_u8(b_rex(buf, w, s, 0, d), alu_rr_opc(op)), modrm(3, s, d)), rels)
    case IAluRI{op, w, d, imm}: (b_alu_ri(buf, op, w, d, imm), rels)
    case ITestRR{w, +a, +b}: (b_u8(b_u8(b_rex(buf, w, b, 0, a), 133), modrm(3, b, a)), rels)
    case ITestRI{+d, imm}:
      (b_u32(b_u8(b_u8(b_rex(buf, False{}, 0, 0, d), 247), modrm(3, 0, d)), imm), rels)
    case IShI{op, w, +d, amt}:
      (b_u8(b_u8(b_u8(b_rex(buf, w, 0, 0, d), 193), modrm(3, op, d)), amt), rels)
    case IShCL{op, w, +d}:
      (b_u8(b_u8(b_rex(buf, w, 0, 0, d), 211), modrm(3, op, d)), rels)
    case IUnary{op, w, +d}:
      (b_u8(b_u8(b_rex(buf, w, 0, 0, d), 247), modrm(3, op, d)), rels)
    case IImulRR{w, +d, +s}:
      (b_u8(b_u8(b_u8(b_rex(buf, w, d, 0, s), 15), 175), modrm(3, d, s)), rels)
    case IBsr{+d, +s}:
      (b_u8(b_u8(b_u8(b_rex(buf, False{}, d, 0, s), 15), 189), modrm(3, d, s)), rels)
    case ISetCC{cc, +d}:
      b0 = b_if(U32.is_ge(d, 4), buf, x => b_rex_force(x, False{}, 0, 0, d), x => x)
      b1 = b_u8(b_u8(b_u8(b0, 15), U32.add(144, cc)), modrm(3, 0, d))
      b2 = b_if(U32.is_ge(d, 4), b1, x => b_rex_force(x, False{}, d, 0, d), x => x)
      (b_u8(b_u8(b_u8(b2, 15), 182), modrm(3, d, d)), rels)
    case ICmovCC{cc, +d, +s}:
      (b_u8(b_u8(b_u8(b_rex(buf, True{}, d, 0, s), 15), U32.add(64, cc)), modrm(3, d, s)), rels)
    case IJmp{lbl}:
      +off = b_len(buf)
      +tgt = lbl_find(ls, lbl)
      (b_u32(b_u8(buf, 233), U32.sub(tgt, U32.add(off, 5))), rels)
    case IJcc{cc, lbl}:
      +off = b_len(buf)
      +tgt = lbl_find(ls, lbl)
      (b_u32(b_u8(b_u8(buf, 15), U32.add(128, cc)), U32.sub(tgt, U32.add(off, 6))), rels)
    case ICallLbl{lbl}:
      +off = b_len(buf)
      +tgt = lbl_find(ls, lbl)
      (b_u32(b_u8(buf, 232), U32.sub(tgt, U32.add(off, 5))), rels)
    case ICallSym{sym}:
      +off = b_len(buf)
      (b_u32(b_u8(buf, 232), 0), Con{Reloc{U32.add(off, 1), sym, 4, U32.sub(0, 4)}, rels})
    case IJmpSym{sym}:
      +off = b_len(buf)
      (b_u32(b_u8(buf, 233), 0), Con{Reloc{U32.add(off, 1), sym, 4, U32.sub(0, 4)}, rels})
    case ICallReg{+r}:
      (b_u8(b_u8(b_rex(buf, False{}, 0, 0, r), 255), modrm(3, 2, r)), rels)
    case ICmpxchg32{+b, +s}:
      b0 = b_u8(b_u8(b_rex(b_u8(buf, 240), False{}, s, 0, b), 15), 177)
      (b_disp(b0, s, b, 0), rels)
    case ICmpxchg64{+b, +s}:
      b0 = b_u8(b_u8(b_rex(b_u8(buf, 240), True{}, s, 0, b), 15), 177)
      (b_disp(b0, s, b, 0), rels)
    case IXadd64{+b, +s}:
      b0 = b_u8(b_u8(b_rex(b_u8(buf, 240), True{}, s, 0, b), 15), 193)
      (b_disp(b0, s, b, 0), rels)
    case IXchg32{+b, +s}:
      b0 = b_u8(b_rex(buf, False{}, s, 0, b), 135)
      (b_disp(b0, s, b, 0), rels)
    case ISse{op, a, b}: (b_sse(buf, op, a, b), rels)
    case IRaw{n, w}: (b_raw(buf, n, w), rels)

type Pass1Res is Data:
  Pass1Res{off: U32, lbls: List<&2, LblEnt>, syms: List<&2, SymDef>}

def un_pair(-A: Data, -B: Data, -R: Type, p: A & B, k: A -> B -> R) -> R:
  match p:
    case (a, b): k(a)(b)

def pass1_go(xs: List<&2, Inst>, st: Pass1Res) -> Pass1Res:
  match xs st:
    case Nil{} Pass1Res{off, ls, ss}: Pass1Res{off, ls, l_rev(SymDef, ss)}
    case Con{ILbl{id}, t} Pass1Res{+off, ls, ss}:
      pass1_go(t, Pass1Res{off, Con{LblEnt{id, off}, ls}, ss})
    case Con{IGlb{nm, g}, t} Pass1Res{+off, ls, ss}:
      pass1_go(t, Pass1Res{off, ls, Con{SymDef{nm, g, off}, ss}})
    case Con{i, t} Pass1Res{off, ls, ss}:
      un_pair(Buf, List<&2, Reloc>, Pass1Res, enc_inst(i, Nil{}, Buf{off, Nil{}}, Nil{}),
        b0 => _ => pass1_go(t, Pass1Res{b_len(b0), ls, ss}))

def pass2_go(xs: List<&2, Inst>, +ls: List<&2, LblEnt>, buf: Buf,
  rels: List<&2, Reloc>) -> Buf & List<&2, Reloc>:
  match xs:
    case Nil{}: (buf, l_rev(Reloc, rels))
    case Con{i, t}:
      un_pair(Buf, List<&2, Reloc>, Buf & List<&2, Reloc>, enc_inst(i, ls, buf, rels),
        b1 => r1 => pass2_go(t, ls, b1, r1))

# --- 4. .rodata String Pool & BSS Layout ---
# BSS layout (rt_bss, 32768 bytes):
#   0: prog   8: mem   16: heap_bump   24: heap_limit   32: heap_off
#   40: io_argc   48: io_argv   56: exit_cid(u32)
#   64..135:  core_cids[18] (u32 each)
#   144..199: eff_cids[14]  (u32 each)
#   256..1023: alc[96] (u64: 0..31 heads, 32..63 lens, 64..95 cold)
#   1024..3111: state (P111State: 2088 B)
#   4096..20479: cont_stack[2048] (16384 B)
#   20480..24575: scratch[4096] (4096 B)

type RoData is Data:
  RoData{buf: Buf, core_offs: List<&2, U32>, eff_offs: List<&2, U32>,
    o_exit: U32, o_prts: U32, o_mrts: U32, o_drts: U32,
    o_mr: U32, o_mrp: U32, o_mw: U32, o_ma: U32, o_mx: U32, o_mwx: U32,
    o_eqeq: U32, o_comma: U32, o_con: U32, o_nil: U32, o_tup: U32,
    o_hex: U32, o_err_heap: U32, o_err_fail: U32, o_err_exit: U32,
    o_err_eff: U32, o_err_op: U32}

def ro_add_list(xs: List<&2, String>, +b: Buf, acc: List<&2, U32>) -> Buf & List<&2, U32>:
  match xs:
    case Nil{}: (b, l_rev(U32, acc))
    case Con{s, t}:
      +off = b_len(b)
      ro_add_list(t, b_cstr(b, s), Con{off, acc})

def build_rodata_fin(+b2: Buf, co: List<&2, U32>, eo: List<&2, U32>) -> RoData:
  +o_exit = b_len(b2)
  +b3 = b_cstr(b2, "Exit")
  +o_prts = b_len(b3)
  +b4 = b_cstr(b3, "+RTS")
  +o_mrts = b_len(b4)
  +b5 = b_cstr(b4, "-RTS")
  +o_drts = b_len(b5)
  +b6 = b_cstr(b5, "--RTS")
  +o_mr = b_len(b6)
  +b7 = b_cstr(b6, "r")
  +o_mrp = b_len(b7)
  +b8 = b_cstr(b7, "r+")
  +o_mw = b_len(b8)
  +b9 = b_cstr(b8, "w")
  +o_ma = b_len(b9)
  +b10 = b_cstr(b9, "a")
  +o_mx = b_len(b10)
  +b11 = b_cstr(b10, "x")
  +o_mwx = b_len(b11)
  +b11x = b_cstr(b11, "wx")
  +o_eq = b_len(b11x)
  +b12 = b_cstr(b11x, "{==}")
  +o_cm = b_len(b12)
  +b13 = b_cstr(b12, ", ")
  +o_con = b_len(b13)
  +b14 = b_cstr(b13, "Con")
  +o_nil = b_len(b14)
  +b15 = b_cstr(b14, "Nil")
  +o_tup = b_len(b15)
  +b16 = b_cstr(b15, "Tuple")
  +o_hex = b_len(b16)
  +b17 = b_cstr(b16, "0123456789abcdef")
  +o_eh = b_len(b17)
  +b18 = b_cstr(b17, "heap exhausted")
  +o_ef = b_len(b18)
  +b19 = b_cstr(b18, "runtime failure")
  +o_ex = b_len(b19)
  +b20 = b_cstr(b19, "exit code must be in 0..255")
  +o_ee = b_len(b20)
  +b21 = b_cstr(b20, "unsupported IO effect")
  +o_eo = b_len(b21)
  b22 = b_cstr(b21, "unknown primitive op")
  RoData{b22, co, eo, o_exit, o_prts, o_mrts, o_drts, o_mr, o_mrp, o_mw, o_ma, o_mx, o_mwx,
    o_eq, o_cm, o_con, o_nil, o_tup, o_hex, o_eh, o_ef, o_ex, o_ee, o_eo}

def build_rodata() -> RoData:
  core_names: List<&2, String> = ["SNil", "SCon", "WNil", "WCon", "Nil", "Con", "Tuple", "Unit",
    "None", "Some", "Fail", "Done", "Emit", "Halt", "True", "LT", "EQ", "GT"]
  eff_names: List<&2, String> = ["IO.print", "IO.print_err", "IO.args", "IO.args_bytes", "IO.now",
    "File.open", "File.open_bytes", "File.read", "File.read_line", "File.read_bytes",
    "File.size", "File.write", "File.write_bytes", "File.close"]
  un_pair(Buf, List<&2, U32>, RoData, ro_add_list(core_names, b_new(), Nil{}),
    b1 => co => un_pair(Buf, List<&2, U32>, RoData, ro_add_list(eff_names, b1, Nil{}),
      b2 => eo => build_rodata_fin(b2, co, eo)))

# --- 5. Core Runtime Helpers (Heap, RC, Term, Ctor/Take) ---

# L_CLS_FIT (100): edi = count -> eax = cls
def emit_cls_fit(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_le1 = nl_a
  a_: Asm = Asm{r_a, U32.add(nl_a, 1)}
  ems(a_, [
    ILbl{100},
    IAluRI{7, False{}, 7, 1},
    IJcc{6, l_le1},
    IAluRI{5, False{}, 7, 1},
    IBsr{0, 7},
    IAluRI{0, False{}, 0, 1},
    IRet{},
    ILbl{l_le1},
    IMov32{0, 0},
    IRet{}
  ])

# L_STREQ (109): rdi = s1, rsi = s2 -> eax = 1 if equal else 0
def emit_streq(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_lp = nl_a
  +l_no = U32.add(nl_a, 1)
  +l_yes = U32.add(nl_a, 2)
  a_: Asm = Asm{r_a, U32.add(nl_a, 3)}
  ems(a_, [
    ILbl{109},
    ILbl{l_lp},
    ILd8{0, 7, 0},
    ILd8{1, 6, 0},
    IAluRR{7, False{}, 0, 1},
    IJcc{5, l_no},
    ITestRR{False{}, 0, 0},
    IJcc{4, l_yes},
    IAluRI{0, True{}, 7, 1},
    IAluRI{0, True{}, 6, 1},
    IJmp{l_lp},
    ILbl{l_yes},
    IMov32{0, 1},
    IRet{},
    ILbl{l_no},
    IMov32{0, 0},
    IRet{}
  ])

# L_HEAP_ALLOC (101): rdi = mem, rsi = alc, edx = cls -> rax = loc
# Preserves callee-saved regs; clobbers rax, rcx, rdx, r8, r9, r10, r11.
def emit_heap_alloc(a: Asm, o_eh: U32) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_miss = nl_a
  +l_bump = U32.add(nl_a, 1)
  +l_n1 = U32.add(nl_a, 2)
  +l_fill = U32.add(nl_a, 3)
  +l_lnk = U32.add(nl_a, 4)
  +l_lnk_end = U32.add(nl_a, 5)
  +l_done_fill = U32.add(nl_a, 6)
  +l_oom = U32.add(nl_a, 7)
  a_: Asm = Asm{r_a, U32.add(nl_a, 8)}
  _c0_a_ = ems(a_, [
    ILbl{101},
    IMovRR{False{}, 1, 2},
    ILdIdx64{0, 6, 1, 3},
    ITestRR{True{}, 0, 0},
    IJcc{4, l_miss},
    ILdIdx64{8, 7, 0, 3},
    IStIdx64{6, 1, 3, 8},
    IMov32{9, 1},
    IShCL{4, True{}, 9},
    ILea{10, 1, 32},
    ILdIdx64{11, 6, 10, 3},
    IAluRR{5, True{}, 11, 9},
    IStIdx64{6, 10, 3, 11},
    IRet{},
    ILbl{l_miss},
    ILea{10, 1, 64},
    ILdIdx64{0, 6, 10, 3},
    ITestRR{True{}, 0, 0},
    IJcc{4, l_bump},
    IMov32{8, 0},
    IStIdx64{6, 10, 3, 8},
    ILdIdx64{8, 7, 0, 3},
    IStIdx64{6, 1, 3, 8},
    IMov32{9, 1},
    IShCL{4, True{}, 9}
  ])
  _c1 = ems(_c0_a_, [
    IMov32{11, 32768},
    IAluRR{5, True{}, 11, 9},
    ILea{10, 1, 32},
    IStIdx64{6, 10, 3, 11},
    IRet{},
    ILbl{l_bump},
    IMov32{9, 1},
    IShCL{4, True{}, 9},
    IAluRI{7, False{}, 1, 8},
    IJcc{3, l_n1},
    IMov32{8, 1024},
    IShCL{5, True{}, 8},
    IMov32{10, 1024},
    IJmp{l_fill},
    ILbl{l_n1},
    IMov32{8, 1},
    IMovRR{True{}, 10, 9},
    ILbl{l_fill},
    ILeaRip{11, ".bss", 16},
    ILd64{0, 11, 0},
    IMovRR{True{}, 2, 0},
    IAluRR{0, True{}, 2, 10},
    ILd64{10, 11, 8},
    IAluRR{7, True{}, 2, 10},
    IJcc{7, l_oom}
  ])
  _c2 = ems(_c1, [
    ISt64{11, 0, 2},
    IAluRI{5, True{}, 8, 1},
    ITestRR{True{}, 8, 8},
    IJcc{4, l_done_fill},
    IMovRR{True{}, 2, 0},
    IAluRR{0, True{}, 2, 9},
    IStIdx64{6, 1, 3, 2},
    IMovRR{True{}, 11, 8},
    IShCL{4, True{}, 11},
    ILea{10, 1, 32},
    IStIdx64{6, 10, 3, 11},
    ILbl{l_lnk},
    IAluRI{7, True{}, 8, 1},
    IJcc{6, l_lnk_end},
    IMovRR{True{}, 10, 2},
    IAluRR{0, True{}, 10, 9},
    IStIdx64{7, 2, 3, 10},
    IMovRR{True{}, 2, 10},
    IAluRI{5, True{}, 8, 1},
    IJmp{l_lnk},
    ILbl{l_lnk_end},
    IMov32{10, 0},
    IStIdx64{7, 2, 3, 10},
    ILbl{l_done_fill},
    IRet{}
  ])
  ems(_c2, [
    ILbl{l_oom},
    ILeaRip{7, ".rodata", o_eh},
    IJmpSym{"b5k_os_fail"}
  ])

# L_HEAP_FREE (102): rdi = mem, rsi = alc, edx = cls, rcx = loc
# Checks loc >= heap_off (spare_free semantics). Hands to cold if len >= 32768.
def emit_heap_free(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_ret = nl_a
  +l_nohand = U32.add(nl_a, 1)
  a_: Asm = Asm{r_a, U32.add(nl_a, 2)}
  _c0_a_ = ems(a_, [
    ILbl{102},
    ILeaRip{8, ".bss", 32},
    ILd64{8, 8, 0},
    IAluRR{7, True{}, 1, 8},
    IJcc{2, l_ret},
    IMovRR{False{}, 8, 2},
    ILdIdx64{9, 6, 8, 3},
    IStIdx64{7, 1, 3, 9},
    IStIdx64{6, 8, 3, 1},
    IMovRR{False{}, 1, 8},
    IMov32{9, 1},
    IShCL{4, True{}, 9},
    ILea{10, 8, 32},
    ILdIdx64{11, 6, 10, 3},
    IAluRR{0, True{}, 11, 9},
    IStIdx64{6, 10, 3, 11},
    IAluRI{7, True{}, 11, 32768},
    IJcc{2, l_nohand},
    ILea{11, 8, 64},
    ILdIdx64{9, 6, 11, 3},
    ITestRR{True{}, 9, 9},
    IJcc{5, l_nohand},
    ILdIdx64{9, 6, 8, 3},
    IStIdx64{6, 11, 3, 9},
    IMov32{9, 0}
  ])
  ems(_c0_a_, [
    IStIdx64{6, 8, 3, 9},
    IStIdx64{6, 10, 3, 9},
    ILbl{l_nohand},
    ILbl{l_ret},
    IRet{}
  ])

# L_RFC_WRAP (103): rdi = mem, rsi = alc, rdx = term, ecx = cnt -> rax = wrapped
def emit_rfc_wrap(a: Asm) -> Asm:
  ems(a, [
    ILbl{103},
    IPush{3},
    IPush{12},
    IPush{13},
    IMovRR{True{}, 3, 2},
    IMovRR{False{}, 12, 1},
    IMovRR{True{}, 13, 7},
    IMov32{2, 0},
    ICallLbl{101},
    IMovRR{True{}, 8, 3},
    IShI{4, True{}, 8, 24},
    IAluRR{1, True{}, 8, 12},
    IStIdx64{13, 0, 3, 8},
    IMov64{9, 0, 4294967040},
    IAluRR{4, True{}, 3, 9},
    IMov64{9, 0, 2147483648},
    IAluRR{1, True{}, 3, 9},
    IAluRR{1, True{}, 0, 3},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_RFC_SEAL (104): rdi = mem, rsi = alc, rdx = term -> rax = sealed
def emit_rfc_seal(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_ret = nl_a
  a_: Asm = Asm{r_a, U32.add(nl_a, 1)}
  ems(a_, [
    ILbl{104},
    IMovRR{True{}, 0, 2},
    IMovRR{True{}, 8, 2},
    IShI{5, True{}, 8, 56},
    IAluRI{7, False{}, 8, 2},
    IJcc{5, l_ret},
    IMov32{1, 1},
    ICallLbl{103},
    ILbl{l_ret},
    IRet{}
  ])

# L_TERM_PEEK (105): rdi = mem, rsi = term -> rax = loc
def emit_term_peek(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_raw = nl_a
  a_: Asm = Asm{r_a, U32.add(nl_a, 1)}
  ems(a_, [
    ILbl{105},
    IMovRR{True{}, 0, 6},
    IMov64{8, 4294967295, 255},
    IAluRR{4, True{}, 0, 8},
    ITestRR{True{}, 6, 6},
    IJcc{9, l_raw},
    ILdIdx64{0, 7, 0, 3},
    IShI{5, True{}, 0, 24},
    ILbl{l_raw},
    IRet{}
  ])

# L_TERM_KEEP (106): rdi = mem, rsi = alc, rdx = term -> rax = term
def emit_term_keep(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_not_rfc = nl_a
  +l_ret = U32.add(nl_a, 1)
  a_: Asm = Asm{r_a, U32.add(nl_a, 2)}
  _c0_a_ = ems(a_, [
    ILbl{106},
    IMovRR{True{}, 0, 2},
    ITestRR{True{}, 2, 2},
    IJcc{9, l_not_rfc},
    IMovRR{True{}, 8, 2},
    IMov64{9, 4294967295, 255},
    IAluRR{4, True{}, 8, 9},
    ILdIdx64{9, 7, 8, 3},
    IAluRI{0, True{}, 9, 1},
    IStIdx64{7, 8, 3, 9},
    IRet{},
    ILbl{l_not_rfc},
    IMovRR{True{}, 8, 2},
    IShI{5, True{}, 8, 56},
    IAluRI{7, False{}, 8, 1},
    IJcc{6, l_ret},
    IMovRR{True{}, 8, 2},
    IAluRI{7, True{}, 8, 4294967295},
    IJcc{4, l_ret},
    IMovRR{True{}, 8, 2},
    IMov64{9, 4294967295, 255},
    IAluRR{4, True{}, 8, 9},
    ILeaRip{9, ".bss", 32},
    ILd64{9, 9, 0},
    IAluRR{7, True{}, 8, 9}
  ])
  ems(_c0_a_, [
    IJcc{2, l_ret},
    IMov32{1, 2},
    ICallLbl{103},
    ILbl{l_ret},
    IRet{}
  ])

# L_TERM_DROP (107): rdi = mem, rsi = alc, rdx = term
# Exact Deutsch-Schorr-Waite iterative pointer-reversal drop.
# Callee-saved: rbx=mem, r12=alc, r13=t, r14=cur, r15=c0
def emit_term_drop(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_outer = nl_a
  +l_chk_triv = U32.add(nl_a, 1)
  +l_not_rfc = U32.add(nl_a, 2)
  +l_unbox_done = U32.add(nl_a, 3)
  +l_not_buf = U32.add(nl_a, 4)
  +l_not_arr = U32.add(nl_a, 5)
  +l_not_ctr = U32.add(nl_a, 6)
  +l_got_ar = U32.add(nl_a, 7)
  +l_push = U32.add(nl_a, 8)
  +l_inner = U32.add(nl_a, 9)
  +l_in_not_arr = U32.add(nl_a, 10)
  +l_in_step = U32.add(nl_a, 11)
  +l_in_c0 = U32.add(nl_a, 12)
  +l_in_have_c = U32.add(nl_a, 13)
  +l_in_inc_cur = U32.add(nl_a, 14)
  +l_in_pop = U32.add(nl_a, 15)
  +l_exit = U32.add(nl_a, 16)
  +l_buf_w0 = U32.add(nl_a, 17)
  a_: Asm = Asm{r_a, U32.add(nl_a, 18)}
  _c0_a_ = ems(a_, [
    ILbl{107},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{True{}, 13, 2},
    IMov32{14, 0},
    IMov32{15, 0},
    ILbl{l_outer},
    IMovRR{True{}, 8, 13},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 1},
    IJcc{6, l_inner},
    IAluRI{7, True{}, 13, 4294967295},
    IJcc{4, l_inner},
    IMovRR{True{}, 9, 13},
    IMov64{10, 4294967295, 255},
    IAluRR{4, True{}, 9, 10},
    ILeaRip{10, ".bss", 32},
    ILd64{10, 10, 0},
    IAluRR{7, True{}, 9, 10}
  ])
  _c1 = ems(_c0_a_, [
    IJcc{2, l_inner},
    ITestRR{True{}, 13, 13},
    IJcc{9, l_not_rfc},
    ILdIdx64{10, 3, 9, 3},
    IMovRR{False{}, 11, 10},
    IAluRI{4, False{}, 11, 16777215},
    IAluRI{7, False{}, 11, 1},
    IJcc{4, l_unbox_done},
    IAluRI{5, True{}, 10, 1},
    IStIdx64{3, 9, 3, 10},
    IJmp{l_inner},
    ILbl{l_unbox_done},
    IShI{5, True{}, 10, 24},
    IMov64{11, 0, 2147483392},
    IAluRR{4, True{}, 13, 11},
    IAluRR{1, True{}, 13, 10},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMov32{2, 0},
    IMovRR{True{}, 1, 9},
    ICallLbl{102},
    IMovRR{True{}, 9, 13},
    IMov64{10, 4294967295, 255},
    IAluRR{4, True{}, 9, 10},
    ILeaRip{10, ".bss", 32}
  ])
  _c2 = ems(_c1, [
    ILd64{10, 10, 0},
    IAluRR{7, True{}, 9, 10},
    IJcc{2, l_inner},
    ILbl{l_not_rfc},
    IMovRR{True{}, 8, 13},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 4},
    IJcc{5, l_not_buf},
    IMovRR{True{}, 2, 13},
    IShI{5, True{}, 2, 40},
    IAluRI{4, False{}, 2, 31},
    ITestRR{False{}, 2, 2},
    IJcc{4, l_buf_w0},
    IAluRI{5, False{}, 2, 1},
    ILbl{l_buf_w0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 1, 9},
    ICallLbl{102},
    IJmp{l_inner},
    ILbl{l_not_buf},
    IMovRR{True{}, 10, 13},
    IShI{5, True{}, 10, 40},
    IAluRI{4, False{}, 10, 65535}
  ])
  _c3 = ems(_c2, [
    IAluRI{7, False{}, 8, 6},
    IJcc{5, l_not_arr},
    IAluRI{4, False{}, 10, 31},
    IAluRI{1, False{}, 10, 64},
    IMov32{11, 0},
    IJmp{l_push},
    ILbl{l_not_arr},
    ILeaRip{0, ".bss", 0},
    ILd64{0, 0, 0},
    IAluRI{7, False{}, 8, 2},
    IJcc{5, l_not_ctr},
    ILd64{0, 0, 128},
    ILdIdx8{11, 0, 10},
    IJmp{l_got_ar},
    ILbl{l_not_ctr},
    ILd64{0, 0, 104},
    ILdIdx8{11, 0, 10},
    IAluRI{5, False{}, 11, 1},
    ILbl{l_got_ar},
    IMovRR{False{}, 7, 11},
    ICallLbl{100},
    IMovRR{False{}, 10, 0},
    ILbl{l_push},
    ILdIdx64{15, 3, 9, 3},
    IStIdx64{3, 9, 3, 14}
  ])
  _c4 = ems(_c3, [
    IShI{4, True{}, 11, 48},
    IShI{4, True{}, 10, 56},
    IMovRR{True{}, 14, 9},
    IAluRR{1, True{}, 14, 11},
    IAluRR{1, True{}, 14, 10},
    ILbl{l_inner},
    ITestRR{True{}, 14, 14},
    IJcc{4, l_exit},
    IMovRR{True{}, 9, 14},
    IMov64{0, 4294967295, 255},
    IAluRR{4, True{}, 9, 0},
    IMovRR{True{}, 8, 14},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 255},
    IMovRR{True{}, 11, 14},
    IShI{5, True{}, 11, 48},
    IAluRI{4, False{}, 11, 255},
    IMovRR{True{}, 10, 14},
    IShI{5, True{}, 10, 56},
    IMovRR{False{}, 2, 8},
    IAluRI{7, False{}, 10, 63},
    IJcc{6, l_in_not_arr},
    IAluRI{4, False{}, 10, 63},
    IMovRR{False{}, 1, 10},
    IMov32{11, 1}
  ])
  _c5 = ems(_c4, [
    IShCL{4, False{}, 11},
    IAluRI{7, False{}, 8, 2},
    IJcc{5, l_in_step},
    ILea{0, 9, 1},
    ILdIdx64{2, 3, 0, 3},
    IMovRR{False{}, 2, 2},
    IJmp{l_in_step},
    ILbl{l_in_not_arr},
    ILbl{l_in_step},
    IAluRR{7, False{}, 2, 11},
    IJcc{3, l_in_pop},
    ITestRR{False{}, 2, 2},
    IJcc{4, l_in_c0},
    IMovRR{True{}, 0, 9},
    IAluRR{0, True{}, 0, 2},
    ILdIdx64{13, 3, 0, 3},
    IJmp{l_in_have_c},
    ILbl{l_in_c0},
    IMovRR{True{}, 13, 15},
    ILbl{l_in_have_c},
    IMovRR{True{}, 0, 14},
    IShI{5, True{}, 0, 56},
    IAluRI{7, False{}, 0, 63},
    IJcc{6, l_in_inc_cur},
    ITestRR{False{}, 2, 2}
  ])
  ems(_c5, [
    IJcc{4, l_in_inc_cur},
    ILea{1, 9, 1},
    ILea{0, 2, 1},
    IStIdx64{3, 1, 3, 0},
    IAluRI{7, False{}, 8, 2},
    IJcc{3, l_outer},
    ILbl{l_in_inc_cur},
    IMov64{0, 0, 256},
    IAluRR{0, True{}, 14, 0},
    IJmp{l_outer},
    ILbl{l_in_pop},
    ILdIdx64{14, 3, 9, 3},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{False{}, 2, 10},
    IMovRR{True{}, 1, 9},
    ICallLbl{102},
    IJmp{l_inner},
    ILbl{l_exit},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_CTR_TAKE (108): rdi = mem, rsi = alc, rdx = term, ecx = n, r8 = out -> rax = free_loc
def emit_ctr_take(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_sh = nl_a
  +l_u_lp = U32.add(nl_a, 1)
  +l_u_end = U32.add(nl_a, 2)
  +l_s_lp = U32.add(nl_a, 3)
  +l_s_end = U32.add(nl_a, 4)
  +l_s_rc1 = U32.add(nl_a, 5)
  +l_f_lp = U32.add(nl_a, 6)
  +l_f_nxt = U32.add(nl_a, 7)
  +l_f_end = U32.add(nl_a, 8)
  a_: Asm = Asm{r_a, U32.add(nl_a, 9)}
  _c0_a_ = ems(a_, [
    ILbl{108},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{True{}, 13, 2},
    IMovRR{False{}, 14, 1},
    IMovRR{True{}, 15, 8},
    ITestRR{True{}, 13, 13},
    IJcc{8, l_sh},
    IMovRR{True{}, 0, 13},
    IMov64{9, 4294967295, 255},
    IAluRR{4, True{}, 0, 9},
    IMov32{9, 0},
    ILbl{l_u_lp},
    IAluRR{7, False{}, 9, 14},
    IJcc{3, l_u_end},
    IMovRR{True{}, 10, 0},
    IAluRR{0, True{}, 10, 9},
    ILdIdx64{11, 3, 10, 3},
    IStIdx64{15, 9, 3, 11},
    IAluRI{0, False{}, 9, 1}
  ])
  _c1 = ems(_c0_a_, [
    IJmp{l_u_lp},
    ILbl{l_u_end},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_sh},
    IMovRR{True{}, 8, 13},
    IMov64{9, 4294967295, 255},
    IAluRR{4, True{}, 8, 9},
    ILdIdx64{9, 3, 8, 3},
    IMovRR{True{}, 0, 9},
    IShI{5, True{}, 0, 24},
    IMov32{10, 0},
    ILbl{l_s_lp},
    IAluRR{7, False{}, 10, 14},
    IJcc{3, l_s_end},
    IMovRR{True{}, 11, 0},
    IAluRR{0, True{}, 11, 10},
    ILdIdx64{1, 3, 11, 3},
    IStIdx64{15, 10, 3, 1},
    IAluRI{0, False{}, 10, 1},
    IJmp{l_s_lp}
  ])
  _c2 = ems(_c1, [
    ILbl{l_s_end},
    IMovRR{False{}, 10, 9},
    IAluRI{4, False{}, 10, 16777215},
    IAluRI{7, False{}, 10, 1},
    IJcc{4, l_s_rc1},
    IMov32{10, 0},
    ILbl{l_f_lp},
    IAluRR{7, False{}, 10, 14},
    IJcc{3, l_f_end},
    ILdIdx64{11, 15, 10, 3},
    ITestRR{True{}, 11, 11},
    IJcc{9, l_f_nxt},
    IMov64{1, 4294967295, 255},
    IAluRR{4, True{}, 11, 1},
    ILdIdx64{1, 3, 11, 3},
    IAluRI{0, True{}, 1, 1},
    IStIdx64{3, 11, 3, 1},
    ILbl{l_f_nxt},
    IAluRI{0, False{}, 10, 1},
    IJmp{l_f_lp},
    ILbl{l_f_end},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 13},
    ICallLbl{107}
  ])
  ems(_c2, [
    IMov32{0, 0},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_s_rc1},
    IPush{0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMov32{2, 0},
    IMovRR{True{}, 1, 8},
    ICallLbl{102},
    IPop{0},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# --- 6. Sealing, Word, and Array/Block Helpers ---

# L_IO_SEAL (120): rdi = mem, rsi = alc, rdx = v, ecx = cid -> rax = sealed
# If (prog->capabilities & 8) && !prog->cid_hot[cid], return v; else rfc_seal(v).
def emit_io_seal(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_seal = nl_a
  a_: Asm = Asm{r_a, U32.add(nl_a, 1)}
  ems(a_, [
    ILbl{120},
    IMovRR{True{}, 0, 2},
    ILeaRip{8, ".bss", 0},
    ILd64{8, 8, 0},
    ILd64{9, 8, 88},
    ITestRI{9, 8},
    IJcc{4, l_seal},
    ILd64{9, 8, 136},
    IMovRR{False{}, 1, 1},
    ILdIdx8{9, 9, 1},
    ITestRR{False{}, 9, 9},
    IJcc{5, l_seal},
    IRet{},
    ILbl{l_seal},
    ICallLbl{104},
    IRet{}
  ])

# L_IO_BOX (121): rdi = mem, rsi = alc, edx = cid, rcx = v -> rax = term_ctr(cid, loc)
def emit_io_box(a: Asm) -> Asm:
  _c0_a = ems(a, [
    ILbl{121},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{False{}, 13, 2},
    IMovRR{True{}, 14, 1},
    IMovRR{True{}, 2, 14},
    IMovRR{False{}, 1, 13},
    ICallLbl{120},
    IMovRR{True{}, 14, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMov32{2, 0},
    ICallLbl{101},
    IStIdx64{3, 0, 3, 14},
    IShI{4, True{}, 13, 40},
    IMov64{8, 0, 33554432},
    IAluRR{1, True{}, 0, 13},
    IAluRR{1, True{}, 0, 8},
    IPop{15},
    IPop{14}
  ])
  ems(_c0_a, [
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_IO_TUP (122): rdi = mem, rsi = alc, rdx = a, rcx = b -> rax = Tuple{a, b}
def emit_io_tup(a: Asm) -> Asm:
  _c0_a = ems(a, [
    ILbl{122},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{True{}, 13, 2},
    IMovRR{True{}, 14, 1},
    ILeaRip{8, ".bss", 88},
    ILd32{15, 8, 0},
    IMovRR{True{}, 2, 13},
    IMovRR{False{}, 1, 15},
    ICallLbl{120},
    IMovRR{True{}, 13, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 14},
    IMovRR{False{}, 1, 15},
    ICallLbl{120},
    IMovRR{True{}, 14, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMov32{2, 1}
  ])
  ems(_c0_a, [
    ICallLbl{101},
    IStIdx64{3, 0, 3, 13},
    ILea{8, 0, 1},
    IStIdx64{3, 8, 3, 14},
    IShI{4, True{}, 15, 40},
    IMov64{8, 0, 33554432},
    IAluRR{1, True{}, 0, 15},
    IAluRR{1, True{}, 0, 8},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_TERM_WORD (135): rdi = mem, rsi = alc, rdx = w -> rax = u32 (sinks w)
def emit_term_word(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_lp = nl_a
  +l_end = U32.add(nl_a, 1)
  a_: Asm = Asm{r_a, U32.add(nl_a, 2)}
  _c0_a_ = ems(a_, [
    ILbl{135},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{True{}, 13, 2},
    IMovRR{True{}, 14, 2},
    IMov32{15, 0},
    IMov32{1, 0},
    ILbl{l_lp},
    IAluRI{7, False{}, 1, 32},
    IJcc{3, l_end},
    IMovRR{True{}, 8, 14},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 65535},
    ILeaRip{9, ".bss", 76},
    ILd32{9, 9, 0},
    IAluRR{7, False{}, 8, 9},
    IJcc{5, l_end},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 14},
    ICallLbl{105}
  ])
  ems(_c0_a_, [
    ILdIdx64{8, 3, 0, 3},
    IAluRI{4, False{}, 8, 1},
    IShCL{4, False{}, 8},
    IAluRR{1, False{}, 15, 8},
    ILea{9, 0, 1},
    ILdIdx64{14, 3, 9, 3},
    IAluRI{0, False{}, 1, 1},
    IJmp{l_lp},
    ILbl{l_end},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 13},
    ICallLbl{107},
    IMovRR{False{}, 0, 15},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_NATIVE_WORD (136): rdi = mem, rsi = alc, edx = x -> rax = Word (32 WCon + WNil)
def emit_native_word(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_lp = nl_a
  +l_end = U32.add(nl_a, 1)
  a_: Asm = Asm{r_a, U32.add(nl_a, 2)}
  _c0_a_ = ems(a_, [
    ILbl{136},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{False{}, 13, 2},
    ILeaRip{8, ".bss", 72},
    ILd32{14, 8, 0},
    IShI{4, True{}, 14, 40},
    IMov64{8, 0, 16777216},
    IAluRR{1, True{}, 14, 8},
    IMov32{15, 32},
    ILbl{l_lp},
    ITestRR{False{}, 15, 15},
    IJcc{4, l_end},
    IAluRI{5, False{}, 15, 1},
    ILeaRip{8, ".bss", 76},
    ILd32{1, 8, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 14},
    ICallLbl{120}
  ])
  _c1 = ems(_c0_a_, [
    IMovRR{True{}, 14, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMov32{2, 1},
    ICallLbl{101},
    IMovRR{False{}, 1, 15},
    IMovRR{False{}, 8, 13},
    IShCL{5, False{}, 8},
    IAluRI{4, False{}, 8, 1},
    IStIdx64{3, 0, 3, 8},
    ILea{9, 0, 1},
    IStIdx64{3, 9, 3, 14},
    ILeaRip{8, ".bss", 76},
    ILd32{8, 8, 0},
    IShI{4, True{}, 8, 40},
    IMov64{9, 0, 33554432},
    IAluRR{1, True{}, 8, 9},
    IAluRR{1, True{}, 0, 8},
    IMovRR{True{}, 14, 0},
    IJmp{l_lp},
    ILbl{l_end},
    IMovRR{True{}, 0, 14},
    IPop{15},
    IPop{14},
    IPop{13}
  ])
  ems(_c1, [
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_BLK_KEEP (110): rdi = mem, rsi = alc, rdx = at -> rax = kept term
def emit_blk_keep(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_same = nl_a
  a_: Asm = Asm{r_a, U32.add(nl_a, 1)}
  ems(a_, [
    ILbl{110},
    IPush{3},
    IPush{12},
    IPush{13},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 2},
    ILdIdx64{13, 3, 12, 3},
    IMovRR{True{}, 2, 13},
    ICallLbl{106},
    IAluRR{7, True{}, 0, 13},
    IJcc{4, l_same},
    IStIdx64{3, 12, 3, 0},
    ILbl{l_same},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_BLK_FREE (115): rdi = mem, rsi = alc, rdx = a
def emit_blk_free(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_rfc = nl_a
  +l_arr = U32.add(nl_a, 1)
  +l_w0 = U32.add(nl_a, 2)
  a_: Asm = Asm{r_a, U32.add(nl_a, 3)}
  ems(a_, [
    ILbl{115},
    ITestRR{True{}, 2, 2},
    IJcc{8, l_rfc},
    IMovRR{True{}, 1, 2},
    IMov64{8, 4294967295, 255},
    IAluRR{4, True{}, 1, 8},
    IMovRR{True{}, 8, 2},
    IShI{5, True{}, 8, 56},
    IShI{5, True{}, 2, 40},
    IAluRI{4, False{}, 2, 31},
    IAluRI{7, False{}, 8, 6},
    IJcc{4, l_arr},
    ITestRR{False{}, 2, 2},
    IJcc{4, l_w0},
    IAluRI{5, False{}, 2, 1},
    ILbl{l_w0},
    ILbl{l_arr},
    ICallLbl{102},
    IRet{},
    ILbl{l_rfc},
    ICallLbl{107},
    IRet{}
  ])

# L_BLK_NEW (111): rdi = mem, rsi = alc, edx = arr(0|1), rcx = depth, r8 = init -> rax = term
def emit_blk_new(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_wcls = nl_a
  +l_w0 = U32.add(nl_a, 1)
  +l_alloc = U32.add(nl_a, 2)
  +l_no_rc = U32.add(nl_a, 3)
  +l_do_wrap = U32.add(nl_a, 4)
  +l_fill = U32.add(nl_a, 5)
  +l_lp_arr = U32.add(nl_a, 6)
  +l_lp_buf = U32.add(nl_a, 7)
  +l_done = U32.add(nl_a, 8)
  a_: Asm = Asm{r_a, U32.add(nl_a, 9)}
  _c0_a_ = ems(a_, [
    ILbl{111},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{False{}, 13, 2},
    IMovRR{False{}, 14, 1},
    IMovRR{True{}, 15, 8},
    IMovRR{False{}, 2, 14},
    ITestRR{False{}, 13, 13},
    IJcc{5, l_alloc},
    ITestRR{False{}, 2, 2},
    IJcc{4, l_w0},
    IAluRI{5, False{}, 2, 1},
    ILbl{l_w0},
    ILbl{l_alloc},
    ICallLbl{101},
    IPush{0},
    ITestRR{False{}, 13, 13},
    IJcc{4, l_no_rc},
    ITestRR{False{}, 14, 14},
    IJcc{4, l_no_rc}
  ])
  _c1 = ems(_c0_a_, [
    IMovRR{True{}, 8, 15},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 1},
    IJcc{6, l_no_rc},
    IMovRR{True{}, 8, 15},
    IMov64{9, 4294967295, 255},
    IAluRR{4, True{}, 8, 9},
    ILeaRip{9, ".bss", 32},
    ILd64{9, 9, 0},
    IAluRR{7, True{}, 8, 9},
    IJcc{2, l_no_rc},
    IMovRR{False{}, 1, 14},
    IMov32{9, 1},
    IShCL{4, False{}, 9},
    ITestRR{True{}, 15, 15},
    IJcc{9, l_do_wrap},
    IAluRI{5, False{}, 9, 1},
    ILdIdx64{10, 3, 8, 3},
    IAluRR{0, True{}, 10, 9},
    IStIdx64{3, 8, 3, 10},
    IJmp{l_no_rc},
    ILbl{l_do_wrap},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12}
  ])
  _c2 = ems(_c1, [
    IMovRR{True{}, 2, 15},
    IMovRR{False{}, 1, 9},
    ICallLbl{103},
    IMovRR{True{}, 15, 0},
    ILbl{l_no_rc},
    IPop{0},
    IMovRR{False{}, 1, 14},
    IMov32{8, 1},
    IShCL{4, True{}, 8},
    IMov32{9, 0},
    ITestRR{False{}, 13, 13},
    IJcc{4, l_lp_buf},
    ILbl{l_lp_arr},
    IAluRR{7, True{}, 9, 8},
    IJcc{3, l_done},
    IMovRR{True{}, 10, 0},
    IAluRR{0, True{}, 10, 9},
    IStIdx64{3, 10, 3, 15},
    IAluRI{0, True{}, 9, 1},
    IJmp{l_lp_arr},
    ILbl{l_lp_buf},
    IMovRR{True{}, 10, 0},
    IShI{4, True{}, 10, 3},
    IAluRR{0, True{}, 10, 3},
    ILbl{l_fill}
  ])
  ems(_c2, [
    IAluRR{7, True{}, 9, 8},
    IJcc{3, l_done},
    IStIdx32{10, 9, 2, 15},
    IAluRI{0, True{}, 9, 1},
    IJmp{l_fill},
    ILbl{l_done},
    IMov32{8, 4},
    IMov32{9, 6},
    ITestRR{False{}, 13, 13},
    ICmovCC{5, 8, 9},
    IShI{4, True{}, 8, 56},
    IShI{4, True{}, 14, 40},
    IAluRR{1, True{}, 0, 14},
    IAluRR{1, True{}, 0, 8},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_BLK_COPY (112): rdi = mem, rsi = alc, rdx = a -> rax = copy
def emit_blk_copy(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_w0 = nl_a
  +l_alloc = U32.add(nl_a, 1)
  +l_lp = U32.add(nl_a, 2)
  +l_raw = U32.add(nl_a, 3)
  +l_st = U32.add(nl_a, 4)
  +l_done = U32.add(nl_a, 5)
  a_: Asm = Asm{r_a, U32.add(nl_a, 6)}
  _c0_a_ = ems(a_, [
    ILbl{112},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{True{}, 13, 2},
    IMovRR{True{}, 6, 13},
    ICallLbl{105},
    IMovRR{True{}, 14, 0},
    IMovRR{True{}, 8, 13},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IMovRR{True{}, 15, 13},
    IShI{5, True{}, 15, 40},
    IAluRI{4, False{}, 15, 31},
    IAluRI{7, False{}, 8, 6},
    IJcc{4, l_alloc},
    ITestRR{False{}, 15, 15},
    IJcc{4, l_w0},
    IAluRI{5, False{}, 15, 1},
    ILbl{l_w0},
    ILbl{l_alloc}
  ])
  _c1 = ems(_c0_a_, [
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{False{}, 2, 15},
    ICallLbl{101},
    IPush{0},
    IMov32{9, 0},
    IPush{9},
    ILbl{l_lp},
    ILd64{9, 4, 0},
    IMovRR{False{}, 1, 15},
    IMov32{8, 1},
    IShCL{4, True{}, 8},
    IAluRR{7, True{}, 9, 8},
    IJcc{3, l_done},
    IMovRR{True{}, 8, 13},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 6},
    IJcc{5, l_raw},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 14},
    IAluRR{0, True{}, 2, 9},
    ICallLbl{110},
    IJmp{l_st}
  ])
  ems(_c1, [
    ILbl{l_raw},
    IMovRR{True{}, 10, 14},
    IAluRR{0, True{}, 10, 9},
    ILdIdx64{0, 3, 10, 3},
    ILbl{l_st},
    ILd64{9, 4, 0},
    ILd64{10, 4, 8},
    IAluRR{0, True{}, 10, 9},
    IStIdx64{3, 10, 3, 0},
    IAluRI{0, True{}, 9, 1},
    ISt64{4, 0, 9},
    IJmp{l_lp},
    ILbl{l_done},
    IPop{9},
    IPop{0},
    IMov64{8, 0, 2147483392},
    IAluRR{4, True{}, 13, 8},
    IAluRR{1, True{}, 0, 13},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_BLK_NODE (113): rdi = mem, rsi = alc, rdx = l, rcx = r -> rax = node
def emit_blk_node(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_not_c0 = nl_a
  +l_lp = U32.add(nl_a, 1)
  +l_lraw = U32.add(nl_a, 2)
  +l_lst = U32.add(nl_a, 3)
  +l_rraw = U32.add(nl_a, 4)
  +l_rst = U32.add(nl_a, 5)
  +l_done = U32.add(nl_a, 6)
  +l_w0 = U32.add(nl_a, 7)
  a_: Asm = Asm{r_a, U32.add(nl_a, 8)}
  _c0_a_ = ems(a_, [
    ILbl{113},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 48},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    ISt64{4, 0, 2},
    ISt64{4, 8, 1},
    IMovRR{True{}, 8, 2},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 6},
    ISetCC{4, 13},
    IMovRR{True{}, 14, 2},
    IShI{5, True{}, 14, 40},
    IAluRI{4, False{}, 14, 31},
    IMovRR{True{}, 6, 2},
    ICallLbl{105},
    ISt64{4, 16, 0},
    IMovRR{True{}, 7, 3},
    ILd64{6, 4, 8},
    ICallLbl{105}
  ])
  _c1 = ems(_c0_a_, [
    ISt64{4, 24, 0},
    IMovRR{False{}, 2, 14},
    IAluRR{0, False{}, 2, 13},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ICallLbl{101},
    ISt64{4, 32, 0},
    ITestRR{False{}, 13, 13},
    IJcc{5, l_not_c0},
    ITestRR{False{}, 14, 14},
    IJcc{5, l_not_c0},
    ILd64{8, 4, 16},
    ILd64{9, 4, 24},
    ILdIdx32{10, 3, 8, 3},
    ILdIdx32{11, 3, 9, 3},
    IShI{4, True{}, 11, 32},
    IAluRR{1, True{}, 10, 11},
    IStIdx64{3, 0, 3, 10},
    IJmp{l_done},
    ILbl{l_not_c0},
    IMovRR{False{}, 1, 14},
    ITestRR{False{}, 13, 13},
    IJcc{5, l_w0},
    IAluRI{5, False{}, 1, 1},
    ILbl{l_w0}
  ])
  _c2 = ems(_c1, [
    IMov32{15, 1},
    IShCL{4, True{}, 15},
    IMov32{9, 0},
    ISt64{4, 40, 9},
    ILbl{l_lp},
    ILd64{9, 4, 40},
    IAluRR{7, True{}, 9, 15},
    IJcc{3, l_done},
    ITestRR{False{}, 13, 13},
    IJcc{4, l_lraw},
    ILd64{8, 4, 0},
    ITestRR{True{}, 8, 8},
    IJcc{9, l_lraw},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{2, 4, 16},
    IAluRR{0, True{}, 2, 9},
    ICallLbl{110},
    IJmp{l_lst},
    ILbl{l_lraw},
    ILd64{8, 4, 16},
    IAluRR{0, True{}, 8, 9},
    ILdIdx64{0, 3, 8, 3},
    ILbl{l_lst},
    ILd64{9, 4, 40}
  ])
  _c3 = ems(_c2, [
    ILd64{10, 4, 32},
    IAluRR{0, True{}, 10, 9},
    IStIdx64{3, 10, 3, 0},
    ITestRR{False{}, 13, 13},
    IJcc{4, l_rraw},
    ILd64{8, 4, 8},
    ITestRR{True{}, 8, 8},
    IJcc{9, l_rraw},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{2, 4, 24},
    IAluRR{0, True{}, 2, 9},
    ICallLbl{110},
    IJmp{l_rst},
    ILbl{l_rraw},
    ILd64{8, 4, 24},
    IAluRR{0, True{}, 8, 9},
    ILdIdx64{0, 3, 8, 3},
    ILbl{l_rst},
    ILd64{9, 4, 40},
    ILd64{10, 4, 32},
    IAluRR{0, True{}, 10, 15},
    IAluRR{0, True{}, 10, 9},
    IStIdx64{3, 10, 3, 0},
    IAluRI{0, True{}, 9, 1}
  ])
  _c4 = ems(_c3, [
    ISt64{4, 40, 9},
    IJmp{l_lp},
    ILbl{l_done},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{2, 4, 0},
    ICallLbl{115},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{2, 4, 8},
    ICallLbl{115},
    ILd64{0, 4, 32},
    IMov32{8, 4},
    IMov32{9, 6},
    ITestRR{False{}, 13, 13},
    ICmovCC{5, 8, 9},
    IShI{4, True{}, 8, 56},
    IAluRI{0, False{}, 14, 1},
    IShI{4, True{}, 14, 40},
    IAluRR{1, True{}, 0, 14},
    IAluRR{1, True{}, 0, 8},
    IAluRI{0, True{}, 4, 48},
    IPop{15},
    IPop{14},
    IPop{13}
  ])
  ems(_c4, [
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_BLK_HALF (114): rdi = mem, rsi = alc, rdx = a, ecx = hi -> rax = half
def emit_blk_half(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_w0 = nl_a
  +l_alloc = U32.add(nl_a, 1)
  +l_not_c0 = U32.add(nl_a, 2)
  +l_lp = U32.add(nl_a, 3)
  +l_raw = U32.add(nl_a, 4)
  +l_st = U32.add(nl_a, 5)
  +l_done = U32.add(nl_a, 6)
  +l_nofree = U32.add(nl_a, 7)
  a_: Asm = Asm{r_a, U32.add(nl_a, 8)}
  _c0_a_ = ems(a_, [
    ILbl{114},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 48},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    ISt64{4, 0, 2},
    ISt64{4, 8, 1},
    IMovRR{True{}, 8, 2},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 6},
    ISetCC{4, 13},
    IMovRR{True{}, 14, 2},
    IShI{5, True{}, 14, 40},
    IAluRI{4, False{}, 14, 31},
    IAluRI{5, False{}, 14, 1},
    ISt64{4, 40, 14},
    IMovRR{False{}, 15, 14},
    ITestRR{False{}, 13, 13},
    IJcc{5, l_alloc},
    ITestRR{False{}, 15, 15}
  ])
  _c1 = ems(_c0_a_, [
    IJcc{4, l_w0},
    IAluRI{5, False{}, 15, 1},
    ILbl{l_w0},
    ILbl{l_alloc},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{False{}, 2, 15},
    ICallLbl{101},
    ISt64{4, 24, 0},
    IMovRR{True{}, 7, 3},
    ILd64{6, 4, 0},
    ICallLbl{105},
    ISt64{4, 16, 0},
    ITestRR{False{}, 13, 13},
    IJcc{5, l_not_c0},
    ITestRR{False{}, 14, 14},
    IJcc{5, l_not_c0},
    IShI{4, True{}, 0, 3},
    IAluRR{0, True{}, 0, 3},
    ILd64{8, 4, 8},
    ILdIdx32{9, 0, 8, 2},
    ILd64{10, 4, 24},
    IStIdx64{3, 10, 3, 9},
    IJmp{l_done},
    ILbl{l_not_c0}
  ])
  _c2 = ems(_c1, [
    ILd64{8, 4, 8},
    IMovRR{False{}, 1, 15},
    IShCL{4, True{}, 8},
    IAluRR{0, True{}, 0, 8},
    ISt64{4, 16, 0},
    IMov32{14, 1},
    IShCL{4, True{}, 14},
    IMov32{9, 0},
    ISt64{4, 32, 9},
    ILbl{l_lp},
    ILd64{9, 4, 32},
    IAluRR{7, True{}, 9, 14},
    IJcc{3, l_done},
    ITestRR{False{}, 13, 13},
    IJcc{4, l_raw},
    ILd64{8, 4, 0},
    ITestRR{True{}, 8, 8},
    IJcc{9, l_raw},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{2, 4, 16},
    IAluRR{0, True{}, 2, 9},
    ICallLbl{110},
    IJmp{l_st},
    ILbl{l_raw}
  ])
  _c3 = ems(_c2, [
    ILd64{8, 4, 16},
    IAluRR{0, True{}, 8, 9},
    ILdIdx64{0, 3, 8, 3},
    ILbl{l_st},
    ILd64{9, 4, 32},
    ILd64{10, 4, 24},
    IAluRR{0, True{}, 10, 9},
    IStIdx64{3, 10, 3, 0},
    IAluRI{0, True{}, 9, 1},
    ISt64{4, 32, 9},
    IJmp{l_lp},
    ILbl{l_done},
    ILd64{8, 4, 8},
    ITestRR{True{}, 8, 8},
    IJcc{4, l_nofree},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{2, 4, 0},
    ICallLbl{115},
    ILbl{l_nofree},
    ILd64{0, 4, 24},
    IMov32{8, 4},
    IMov32{9, 6},
    ITestRR{False{}, 13, 13},
    ICmovCC{5, 8, 9}
  ])
  ems(_c3, [
    IShI{4, True{}, 8, 56},
    ILd64{14, 4, 40},
    IShI{4, True{}, 14, 40},
    IAluRR{1, True{}, 0, 14},
    IAluRR{1, True{}, 0, 8},
    IAluRI{0, True{}, 4, 48},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_ARR_GET (116): rdi = mem, rsi = alc, rdx = a, ecx = i -> rax = val
def emit_arr_get(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_buf = nl_a
  a_: Asm = Asm{r_a, U32.add(nl_a, 1)}
  _c0_a_ = ems(a_, [
    ILbl{116},
    IPush{3},
    IPush{12},
    IPush{13},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{True{}, 8, 2},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 31},
    IMovRR{False{}, 13, 1},
    IMovRR{False{}, 1, 8},
    IMov32{9, 1},
    IShCL{4, True{}, 9},
    IAluRI{5, True{}, 9, 1},
    IAluRR{4, True{}, 13, 9},
    IMovRR{True{}, 8, 2},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IPush{8},
    IMovRR{True{}, 6, 2},
    ICallLbl{105},
    IPop{8},
    IAluRI{7, False{}, 8, 4},
    IJcc{4, l_buf},
    IMovRR{True{}, 7, 3}
  ])
  ems(_c0_a_, [
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 0},
    IAluRR{0, True{}, 2, 13},
    ICallLbl{110},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_buf},
    IShI{4, True{}, 0, 3},
    IAluRR{0, True{}, 0, 3},
    ILdIdx32{0, 0, 13, 2},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_ARR_SET (117): rdi = mem, rsi = alc, rdx = a, ecx = i, r8 = v
def emit_arr_set(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_buf = nl_a
  a_: Asm = Asm{r_a, U32.add(nl_a, 1)}
  _c0_a_ = ems(a_, [
    ILbl{117},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{True{}, 14, 8},
    IMovRR{True{}, 8, 2},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 31},
    IMovRR{False{}, 13, 1},
    IMovRR{False{}, 1, 8},
    IMov32{9, 1},
    IShCL{4, True{}, 9},
    IAluRI{5, True{}, 9, 1},
    IAluRR{4, True{}, 13, 9},
    IMovRR{True{}, 15, 2},
    IShI{5, True{}, 15, 56},
    IAluRI{4, False{}, 15, 127},
    IMovRR{True{}, 6, 2},
    ICallLbl{105},
    IAluRI{7, False{}, 15, 4},
    IJcc{4, l_buf}
  ])
  _c1 = ems(_c0_a_, [
    IAluRR{0, True{}, 0, 13},
    IMovRR{True{}, 13, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILdIdx64{2, 3, 13, 3},
    ICallLbl{107},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 14},
    ICallLbl{104},
    IStIdx64{3, 13, 3, 0},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_buf},
    IShI{4, True{}, 0, 3},
    IAluRR{0, True{}, 0, 3},
    IStIdx32{0, 13, 2, 14},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12}
  ])
  ems(_c1, [
    IPop{3},
    IRet{}
  ])

# L_ARR_SWAP (118): rdi = mem, rsi = alc, rdx = a, ecx = i, r8 = v -> rax = old
def emit_arr_swap(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_buf = nl_a
  a_: Asm = Asm{r_a, U32.add(nl_a, 1)}
  _c0_a_ = ems(a_, [
    ILbl{118},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{True{}, 14, 8},
    IMovRR{True{}, 8, 2},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 31},
    IMovRR{False{}, 13, 1},
    IMovRR{False{}, 1, 8},
    IMov32{9, 1},
    IShCL{4, True{}, 9},
    IAluRI{5, True{}, 9, 1},
    IAluRR{4, True{}, 13, 9},
    IMovRR{True{}, 15, 2},
    IShI{5, True{}, 15, 56},
    IAluRI{4, False{}, 15, 127},
    IMovRR{True{}, 6, 2},
    ICallLbl{105},
    IAluRI{7, False{}, 15, 4},
    IJcc{4, l_buf}
  ])
  _c1 = ems(_c0_a_, [
    IAluRR{0, True{}, 0, 13},
    IMovRR{True{}, 13, 0},
    ILdIdx64{15, 3, 13, 3},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 14},
    ICallLbl{104},
    IStIdx64{3, 13, 3, 0},
    IMovRR{True{}, 0, 15},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_buf},
    IShI{4, True{}, 0, 3},
    IAluRR{0, True{}, 0, 3},
    ILdIdx32{15, 0, 13, 2},
    IStIdx32{0, 13, 2, 14},
    IMovRR{False{}, 0, 15},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12}
  ])
  ems(_c1, [
    IPop{3},
    IRet{}
  ])

# L_ARR_ATOMIC (119): rdi = mem, rsi = a, edx = i, ecx = v, r8d = x, r9d = op -> rax = old
def emit_arr_atomic(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_buf = nl_a
  +l_ptr = U32.add(nl_a, 1)
  +l_lp = U32.add(nl_a, 2)
  +l_op2 = U32.add(nl_a, 3)
  +l_op3 = U32.add(nl_a, 4)
  +l_op4 = U32.add(nl_a, 5)
  +l_op5 = U32.add(nl_a, 6)
  +l_op6 = U32.add(nl_a, 7)
  +l_op8 = U32.add(nl_a, 8)
  +l_op9 = U32.add(nl_a, 9)
  +l_cas = U32.add(nl_a, 10)
  a_: Asm = Asm{r_a, U32.add(nl_a, 11)}
  _c0_a_ = ems(a_, [
    ILbl{119},
    IPush{3},
    IPush{12},
    IPush{13},
    IMovRR{True{}, 3, 7},
    IMovRR{False{}, 12, 1},
    IMovRR{False{}, 13, 8},
    IMovRR{True{}, 10, 6},
    IShI{5, True{}, 10, 40},
    IAluRI{4, False{}, 10, 31},
    IMovRR{False{}, 1, 10},
    IMov32{11, 1},
    IShCL{4, True{}, 11},
    IAluRI{5, True{}, 11, 1},
    IMovRR{False{}, 10, 2},
    IAluRR{4, True{}, 10, 11},
    IMovRR{True{}, 11, 6},
    IShI{5, True{}, 11, 56},
    IAluRI{4, False{}, 11, 127},
    IPush{9},
    IPush{10},
    IPush{11},
    ICallLbl{105},
    IPop{11},
    IPop{10}
  ])
  _c1 = ems(_c0_a_, [
    IPop{9},
    IShI{4, True{}, 0, 3},
    IAluRR{0, True{}, 0, 3},
    IAluRI{7, False{}, 11, 4},
    IJcc{4, l_buf},
    IShI{4, True{}, 10, 3},
    IJmp{l_ptr},
    ILbl{l_buf},
    IShI{4, True{}, 10, 2},
    ILbl{l_ptr},
    IAluRR{0, True{}, 0, 10},
    IMovRR{True{}, 11, 0},
    ILd32{0, 11, 0},
    ILbl{l_lp},
    IMovRR{False{}, 10, 12},
    IAluRI{7, False{}, 9, 1},
    IJcc{5, l_op2},
    IAluRR{0, False{}, 10, 0},
    IJmp{l_cas},
    ILbl{l_op2},
    IAluRI{7, False{}, 9, 2},
    IJcc{5, l_op3},
    IAluRR{7, False{}, 0, 12},
    ICmovCC{2, 10, 0},
    IJmp{l_cas}
  ])
  _c2 = ems(_c1, [
    ILbl{l_op3},
    IAluRI{7, False{}, 9, 3},
    IJcc{5, l_op4},
    IAluRR{7, False{}, 0, 12},
    ICmovCC{7, 10, 0},
    IJmp{l_cas},
    ILbl{l_op4},
    IAluRI{7, False{}, 9, 4},
    IJcc{5, l_op5},
    IAluRR{4, False{}, 10, 0},
    IJmp{l_cas},
    ILbl{l_op5},
    IAluRI{7, False{}, 9, 5},
    IJcc{5, l_op6},
    IAluRR{1, False{}, 10, 0},
    IJmp{l_cas},
    ILbl{l_op6},
    IAluRI{7, False{}, 9, 6},
    IJcc{5, l_op8},
    IAluRR{6, False{}, 10, 0},
    IJmp{l_cas},
    ILbl{l_op8},
    IAluRI{7, False{}, 9, 8},
    IJcc{5, l_op9},
    IMovRR{False{}, 10, 0}
  ])
  ems(_c2, [
    IAluRR{7, False{}, 0, 12},
    ICmovCC{4, 10, 13},
    IJmp{l_cas},
    ILbl{l_op9},
    IAluRI{7, False{}, 9, 9},
    IJcc{5, l_cas},
    ISse{0, 0, 0},
    ISse{0, 1, 12},
    ISse{2, 0, 1},
    ISse{1, 10, 0},
    ILbl{l_cas},
    ICmpxchg32{11, 10},
    IJcc{5, l_lp},
    IMovRR{False{}, 0, 0},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# --- 7. String/List IO Conversion & show_val Formatting ---

# L_WRITE_CSTR (132): edi = fd, rsi = cstr
def emit_write_cstr(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_lp = nl_a
  +l_end = U32.add(nl_a, 1)
  a_: Asm = Asm{r_a, U32.add(nl_a, 2)}
  ems(a_, [
    ILbl{132},
    IMov32{2, 0},
    ILbl{l_lp},
    ILdIdx8{8, 6, 2},
    ITestRR{False{}, 8, 8},
    IJcc{4, l_end},
    IAluRI{0, True{}, 2, 1},
    IJmp{l_lp},
    ILbl{l_end},
    IJmpSym{"b5k_os_write_fd"}
  ])

# L_WRITE_CH (133): edi = fd, esi = ch
def emit_write_ch(a: Asm) -> Asm:
  ems(a, [
    ILbl{133},
    IPush{6},
    IMovRR{True{}, 6, 4},
    IMov32{2, 1},
    ICallSym{"b5k_os_write_fd"},
    IPop{6},
    IRet{}
  ])

# L_IO_STR (123): rdi = mem, rsi = alc, rdx = ptr, rcx = len -> rax = String (UTF-8 decoded)
def emit_io_str(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_lp = nl_a
  +l_ascii = U32.add(nl_a, 1)
  +l_u2 = U32.add(nl_a, 2)
  +l_u3 = U32.add(nl_a, 3)
  +l_u4 = U32.add(nl_a, 4)
  +l_emit = U32.add(nl_a, 5)
  +l_first = U32.add(nl_a, 6)
  +l_next = U32.add(nl_a, 7)
  +l_done = U32.add(nl_a, 8)
  +l_ret = U32.add(nl_a, 9)
  a_: Asm = Asm{r_a, U32.add(nl_a, 10)}
  _c0_a_ = ems(a_, [
    ILbl{123},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 48},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    ISt64{4, 0, 2},
    ISt64{4, 8, 1},
    IMov32{8, 0},
    ISt64{4, 16, 8},
    ISt64{4, 32, 8},
    ILeaRip{8, ".bss", 64},
    ILd32{8, 8, 0},
    IShI{4, True{}, 8, 40},
    IMov64{9, 0, 16777216},
    IAluRR{1, True{}, 8, 9},
    ISt64{4, 24, 8},
    ILeaRip{8, ".bss", 68},
    ILd32{8, 8, 0},
    ISt64{4, 40, 8},
    ILbl{l_lp},
    ILd64{13, 4, 16}
  ])
  _c1 = ems(_c0_a_, [
    ILd64{14, 4, 8},
    IAluRR{7, True{}, 13, 14},
    IJcc{3, l_done},
    ILd64{15, 4, 0},
    ILdIdx8{8, 15, 13},
    IAluRI{0, True{}, 13, 1},
    IAluRI{7, False{}, 8, 128},
    IJcc{2, l_ascii},
    IAluRI{7, False{}, 8, 194},
    IJcc{2, l_u2},
    IAluRI{7, False{}, 8, 224},
    IJcc{2, l_u2},
    IAluRI{7, False{}, 8, 240},
    IJcc{2, l_u3},
    IAluRI{4, False{}, 8, 7},
    IShI{4, False{}, 8, 18},
    ILdIdx8{9, 15, 13},
    IAluRI{4, False{}, 9, 63},
    IShI{4, False{}, 9, 12},
    IAluRR{1, False{}, 8, 9},
    ILea{10, 13, 1},
    ILdIdx8{9, 15, 10},
    IAluRI{4, False{}, 9, 63},
    IShI{4, False{}, 9, 6},
    IAluRR{1, False{}, 8, 9}
  ])
  _c2 = ems(_c1, [
    ILea{10, 13, 2},
    ILdIdx8{9, 15, 10},
    IAluRI{4, False{}, 9, 63},
    IAluRR{1, False{}, 8, 9},
    IAluRI{0, True{}, 13, 3},
    IJmp{l_emit},
    ILbl{l_u3},
    IAluRI{4, False{}, 8, 15},
    IShI{4, False{}, 8, 12},
    ILdIdx8{9, 15, 13},
    IAluRI{4, False{}, 9, 63},
    IShI{4, False{}, 9, 6},
    IAluRR{1, False{}, 8, 9},
    ILea{10, 13, 1},
    ILdIdx8{9, 15, 10},
    IAluRI{4, False{}, 9, 63},
    IAluRR{1, False{}, 8, 9},
    IAluRI{0, True{}, 13, 2},
    IJmp{l_emit},
    ILbl{l_u2},
    IAluRI{7, False{}, 8, 194},
    IJcc{3, l_u4},
    IMov32{8, 65533},
    IJmp{l_emit},
    ILbl{l_u4}
  ])
  _c3 = ems(_c2, [
    IAluRI{4, False{}, 8, 31},
    IShI{4, False{}, 8, 6},
    ILdIdx8{9, 15, 13},
    IAluRI{4, False{}, 9, 63},
    IAluRR{1, False{}, 8, 9},
    IAluRI{0, True{}, 13, 1},
    ILbl{l_ascii},
    ILbl{l_emit},
    ISt64{4, 16, 13},
    IMovRR{False{}, 14, 8},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMov32{2, 1},
    ICallLbl{101},
    IStIdx64{3, 0, 3, 14},
    ILd32{15, 4, 40},
    IShI{4, True{}, 15, 40},
    IMov64{8, 0, 33554432},
    IAluRR{1, True{}, 15, 8},
    IAluRR{1, True{}, 15, 0},
    ILd64{13, 4, 32},
    ILea{8, 0, 1},
    ISt64{4, 32, 8},
    ITestRR{True{}, 13, 13},
    IJcc{4, l_first}
  ])
  _c4 = ems(_c3, [
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 15},
    ILd64{1, 4, 40},
    ICallLbl{120},
    IStIdx64{3, 13, 3, 0},
    IJmp{l_lp},
    ILbl{l_first},
    ISt64{4, 24, 15},
    IJmp{l_lp},
    ILbl{l_done},
    ILd64{13, 4, 32},
    ITestRR{True{}, 13, 13},
    IJcc{4, l_ret},
    ILeaRip{2, ".bss", 64},
    ILd32{2, 2, 0},
    IShI{4, True{}, 2, 40},
    IMov64{8, 0, 16777216},
    IAluRR{1, True{}, 2, 8},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{1, 4, 40},
    ICallLbl{120},
    IStIdx64{3, 13, 3, 0},
    ILbl{l_ret}
  ])
  ems(_c4, [
    ILd64{0, 4, 24},
    IAluRI{0, True{}, 4, 48},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_IO_LIST (124): rdi = mem, rsi = alc, rdx = ptr, rcx = len -> rax = List<U32>
def emit_io_list(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_lp = nl_a
  +l_first = U32.add(nl_a, 1)
  +l_done = U32.add(nl_a, 2)
  +l_ret = U32.add(nl_a, 3)
  a_: Asm = Asm{r_a, U32.add(nl_a, 4)}
  _c0_a_ = ems(a_, [
    ILbl{124},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 48},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    ISt64{4, 0, 2},
    ISt64{4, 8, 1},
    IMov32{8, 0},
    ISt64{4, 16, 8},
    ISt64{4, 32, 8},
    ILeaRip{8, ".bss", 80},
    ILd32{8, 8, 0},
    IShI{4, True{}, 8, 40},
    IMov64{9, 0, 16777216},
    IAluRR{1, True{}, 8, 9},
    ISt64{4, 24, 8},
    ILeaRip{8, ".bss", 84},
    ILd32{8, 8, 0},
    ISt64{4, 40, 8},
    ILbl{l_lp},
    ILd64{13, 4, 16}
  ])
  _c1 = ems(_c0_a_, [
    ILd64{14, 4, 8},
    IAluRR{7, True{}, 13, 14},
    IJcc{3, l_done},
    ILd64{15, 4, 0},
    ILdIdx8{14, 15, 13},
    IAluRI{0, True{}, 13, 1},
    ISt64{4, 16, 13},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMov32{2, 1},
    ICallLbl{101},
    IStIdx64{3, 0, 3, 14},
    ILd32{15, 4, 40},
    IShI{4, True{}, 15, 40},
    IMov64{8, 0, 33554432},
    IAluRR{1, True{}, 15, 8},
    IAluRR{1, True{}, 15, 0},
    ILd64{13, 4, 32},
    ILea{8, 0, 1},
    ISt64{4, 32, 8},
    ITestRR{True{}, 13, 13},
    IJcc{4, l_first},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 15}
  ])
  _c2 = ems(_c1, [
    ILd64{1, 4, 40},
    ICallLbl{120},
    IStIdx64{3, 13, 3, 0},
    IJmp{l_lp},
    ILbl{l_first},
    ISt64{4, 24, 15},
    IJmp{l_lp},
    ILbl{l_done},
    ILd64{13, 4, 32},
    ITestRR{True{}, 13, 13},
    IJcc{4, l_ret},
    ILeaRip{2, ".bss", 80},
    ILd32{2, 2, 0},
    IShI{4, True{}, 2, 40},
    IMov64{8, 0, 16777216},
    IAluRR{1, True{}, 2, 8},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{1, 4, 40},
    ICallLbl{120},
    IStIdx64{3, 13, 3, 0},
    ILbl{l_ret},
    ILd64{0, 4, 24},
    IAluRI{0, True{}, 4, 48},
    IPop{15}
  ])
  ems(_c2, [
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_IO_CSTR (125): rdi = mem, rsi = alc, rdx = str_term, rcx = out_len_ptr -> rax = malloc_ptr
# Walks SCon list twice (count UTF-8 bytes, alloc, fill, NUL-terminate), then sinks str_term.
def emit_io_cstr(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_c1 = nl_a
  +l_c1_e = U32.add(nl_a, 1)
  +l_c1_2 = U32.add(nl_a, 2)
  +l_c1_3 = U32.add(nl_a, 3)
  +l_c1_add = U32.add(nl_a, 4)
  +l_f1 = U32.add(nl_a, 5)
  +l_f1_e = U32.add(nl_a, 6)
  +l_f1_2 = U32.add(nl_a, 7)
  +l_f1_3 = U32.add(nl_a, 8)
  +l_f1_4 = U32.add(nl_a, 9)
  a_: Asm = Asm{r_a, U32.add(nl_a, 10)}
  _c0_a_ = ems(a_, [
    ILbl{125},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 32},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    ISt64{4, 0, 2},
    ISt64{4, 8, 1},
    ILeaRip{8, ".bss", 68},
    ILd32{15, 8, 0},
    IMovRR{True{}, 13, 2},
    IMov32{14, 0},
    ILbl{l_c1},
    IMovRR{True{}, 8, 13},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 65535},
    IAluRR{7, False{}, 8, 15},
    IJcc{5, l_c1_e},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 13},
    ICallLbl{105},
    ILdIdx64{8, 3, 0, 3}
  ])
  _c1 = ems(_c0_a_, [
    ILea{9, 0, 1},
    ILdIdx64{13, 3, 9, 3},
    IMov32{9, 1},
    IAluRI{7, False{}, 8, 128},
    IJcc{2, l_c1_add},
    IMov32{9, 2},
    IAluRI{7, False{}, 8, 2048},
    IJcc{2, l_c1_add},
    IMov32{9, 3},
    IAluRI{7, False{}, 8, 65536},
    IJcc{2, l_c1_add},
    IMov32{9, 4},
    ILbl{l_c1_add},
    IAluRR{0, True{}, 14, 9},
    IJmp{l_c1},
    ILbl{l_c1_e},
    ISt64{4, 24, 14},
    ILd64{8, 4, 8},
    ISt64{8, 0, 14},
    ILea{7, 14, 1},
    ICallSym{"b5k_os_alloc"},
    ISt64{4, 16, 0},
    ILd64{13, 4, 0},
    IMov32{14, 0},
    ILbl{l_f1}
  ])
  _c2 = ems(_c1, [
    IMovRR{True{}, 8, 13},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 65535},
    IAluRR{7, False{}, 8, 15},
    IJcc{5, l_f1_e},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 13},
    ICallLbl{105},
    ILdIdx64{8, 3, 0, 3},
    ILea{9, 0, 1},
    ILdIdx64{13, 3, 9, 3},
    ILd64{10, 4, 16},
    IAluRI{7, False{}, 8, 128},
    IJcc{3, l_f1_2},
    IStIdx8{10, 14, 8},
    IAluRI{0, True{}, 14, 1},
    IJmp{l_f1},
    ILbl{l_f1_2},
    IAluRI{7, False{}, 8, 2048},
    IJcc{3, l_f1_3},
    IMovRR{False{}, 9, 8},
    IShI{5, False{}, 9, 6},
    IAluRI{1, False{}, 9, 192},
    IStIdx8{10, 14, 9},
    IAluRI{0, True{}, 14, 1}
  ])
  _c3 = ems(_c2, [
    IAluRI{4, False{}, 8, 63},
    IAluRI{1, False{}, 8, 128},
    IStIdx8{10, 14, 8},
    IAluRI{0, True{}, 14, 1},
    IJmp{l_f1},
    ILbl{l_f1_3},
    IAluRI{7, False{}, 8, 65536},
    IJcc{3, l_f1_4},
    IMovRR{False{}, 9, 8},
    IShI{5, False{}, 9, 12},
    IAluRI{1, False{}, 9, 224},
    IStIdx8{10, 14, 9},
    IAluRI{0, True{}, 14, 1},
    IMovRR{False{}, 9, 8},
    IShI{5, False{}, 9, 6},
    IAluRI{4, False{}, 9, 63},
    IAluRI{1, False{}, 9, 128},
    IStIdx8{10, 14, 9},
    IAluRI{0, True{}, 14, 1},
    IAluRI{4, False{}, 8, 63},
    IAluRI{1, False{}, 8, 128},
    IStIdx8{10, 14, 8},
    IAluRI{0, True{}, 14, 1},
    IJmp{l_f1},
    ILbl{l_f1_4}
  ])
  _c4 = ems(_c3, [
    IMovRR{False{}, 9, 8},
    IShI{5, False{}, 9, 18},
    IAluRI{1, False{}, 9, 240},
    IStIdx8{10, 14, 9},
    IAluRI{0, True{}, 14, 1},
    IMovRR{False{}, 9, 8},
    IShI{5, False{}, 9, 12},
    IAluRI{4, False{}, 9, 63},
    IAluRI{1, False{}, 9, 128},
    IStIdx8{10, 14, 9},
    IAluRI{0, True{}, 14, 1},
    IMovRR{False{}, 9, 8},
    IShI{5, False{}, 9, 6},
    IAluRI{4, False{}, 9, 63},
    IAluRI{1, False{}, 9, 128},
    IStIdx8{10, 14, 9},
    IAluRI{0, True{}, 14, 1},
    IAluRI{4, False{}, 8, 63},
    IAluRI{1, False{}, 8, 128},
    IStIdx8{10, 14, 8},
    IAluRI{0, True{}, 14, 1},
    IJmp{l_f1},
    ILbl{l_f1_e},
    ILd64{10, 4, 16},
    IMov32{9, 0}
  ])
  ems(_c4, [
    IStIdx8{10, 14, 9},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{2, 4, 0},
    ICallLbl{107},
    ILd64{0, 4, 16},
    IAluRI{0, True{}, 4, 32},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_IO_CBUF (126): rdi = mem, rsi = alc, rdx = list_term, rcx = out_len_ptr, r8d = cons_cid
# Returns malloc_ptr (or 0 if any byte > 255); sinks list_term.
def emit_io_cbuf(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_c1 = nl_a
  +l_c1_e = U32.add(nl_a, 1)
  +l_bad = U32.add(nl_a, 2)
  +l_f1 = U32.add(nl_a, 3)
  +l_f1_e = U32.add(nl_a, 4)
  a_: Asm = Asm{r_a, U32.add(nl_a, 5)}
  _c0_a_ = ems(a_, [
    ILbl{126},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 32},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    ISt64{4, 0, 2},
    ISt64{4, 8, 1},
    IMovRR{False{}, 15, 8},
    IMovRR{True{}, 13, 2},
    IMov32{14, 0},
    ILbl{l_c1},
    IMovRR{True{}, 8, 13},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 65535},
    IAluRR{7, False{}, 8, 15},
    IJcc{5, l_c1_e},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 13},
    ICallLbl{105},
    ILdIdx64{8, 3, 0, 3},
    IAluRI{7, True{}, 8, 255}
  ])
  _c1 = ems(_c0_a_, [
    IJcc{7, l_bad},
    ILea{9, 0, 1},
    ILdIdx64{13, 3, 9, 3},
    IAluRI{0, True{}, 14, 1},
    IJmp{l_c1},
    ILbl{l_bad},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{2, 4, 0},
    ICallLbl{107},
    IMov32{0, 0},
    IAluRI{0, True{}, 4, 32},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_c1_e},
    ILd64{8, 4, 8},
    ISt64{8, 0, 14},
    ILea{7, 14, 1},
    ICallSym{"b5k_os_alloc"},
    ISt64{4, 16, 0},
    ILd64{13, 4, 0}
  ])
  _c2 = ems(_c1, [
    IMov32{14, 0},
    ILbl{l_f1},
    IMovRR{True{}, 8, 13},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 65535},
    IAluRR{7, False{}, 8, 15},
    IJcc{5, l_f1_e},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 13},
    ICallLbl{105},
    ILdIdx64{8, 3, 0, 3},
    ILea{9, 0, 1},
    ILdIdx64{13, 3, 9, 3},
    ILd64{10, 4, 16},
    IStIdx8{10, 14, 8},
    IAluRI{0, True{}, 14, 1},
    IJmp{l_f1},
    ILbl{l_f1_e},
    ILd64{10, 4, 16},
    IMov32{9, 0},
    IStIdx8{10, 14, 9},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{2, 4, 0},
    ICallLbl{107}
  ])
  ems(_c2, [
    ILd64{0, 4, 16},
    IAluRI{0, True{}, 4, 32},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_IO_FAIL (127): rdi = mem, rsi = alc, edx = errno -> rax = Fail{(errno, msg)}
def emit_io_fail(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_len = nl_a
  +l_len_e = U32.add(nl_a, 1)
  a_: Asm = Asm{r_a, U32.add(nl_a, 2)}
  _c0_a_ = ems(a_, [
    ILbl{127},
    IPush{3},
    IPush{12},
    IPush{13},
    IMovRR{True{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{False{}, 13, 2},
    IMovRR{False{}, 7, 13},
    ICallSym{"b5k_os_strerror"},
    IMov32{1, 0},
    ILbl{l_len},
    ILdIdx8{8, 0, 1},
    ITestRR{False{}, 8, 8},
    IJcc{4, l_len_e},
    IAluRI{0, True{}, 1, 1},
    IJmp{l_len},
    ILbl{l_len_e},
    IMovRR{True{}, 2, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ICallLbl{123},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{False{}, 2, 13},
    IMovRR{True{}, 1, 0}
  ])
  ems(_c0_a_, [
    ICallLbl{122},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILeaRip{8, ".bss", 104},
    ILd32{2, 8, 0},
    IMovRR{True{}, 1, 0},
    ICallLbl{121},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_SHOW_U64 (129): rdi = val -> writes unsigned decimal to fd 1
def emit_show_u64(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_lp = nl_a
  a_: Asm = Asm{r_a, U32.add(nl_a, 1)}
  ems(a_, [
    ILbl{129},
    IAluRI{5, True{}, 4, 40},
    ILea{8, 4, 32},
    IMovRR{True{}, 0, 7},
    IMov32{9, 10},
    ILbl{l_lp},
    IMov32{2, 0},
    IUnary{6, True{}, 9},
    IAluRI{0, False{}, 2, 48},
    IAluRI{5, True{}, 8, 1},
    ISt8{8, 0, 2},
    ITestRR{True{}, 0, 0},
    IJcc{5, l_lp},
    IMov32{7, 1},
    IMovRR{True{}, 6, 8},
    ILea{2, 4, 32},
    IAluRR{5, True{}, 2, 8},
    ICallSym{"b5k_os_write_fd"},
    IAluRI{0, True{}, 4, 40},
    IRet{}
  ])

# L_SHOW_CHR (128): rdi = codepoint, esi = quote_ch -> prints escaped char to fd 1
def emit_show_chr(a: Asm, o_hex: U32) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_not_n = nl_a
  +l_not_t = U32.add(nl_a, 1)
  +l_not_r = U32.add(nl_a, 2)
  +l_not_0 = U32.add(nl_a, 3)
  +l_not_esc = U32.add(nl_a, 4)
  +l_do_esc = U32.add(nl_a, 5)
  +l_do_hex = U32.add(nl_a, 6)
  +l_hex_lp = U32.add(nl_a, 7)
  +l_utf8 = U32.add(nl_a, 8)
  +l_u2 = U32.add(nl_a, 9)
  +l_u3 = U32.add(nl_a, 10)
  +l_u4 = U32.add(nl_a, 11)
  +l_wbuf = U32.add(nl_a, 12)
  a_: Asm = Asm{r_a, U32.add(nl_a, 13)}
  _c0_a_ = ems(a_, [
    ILbl{128},
    IPush{3},
    IAluRI{5, True{}, 4, 32},
    IMovRR{True{}, 3, 7},
    IAluRI{7, True{}, 3, 10},
    IJcc{5, l_not_n},
    IMov32{8, 110},
    IJmp{l_do_esc},
    ILbl{l_not_n},
    IAluRI{7, True{}, 3, 9},
    IJcc{5, l_not_t},
    IMov32{8, 116},
    IJmp{l_do_esc},
    ILbl{l_not_t},
    IAluRI{7, True{}, 3, 13},
    IJcc{5, l_not_r},
    IMov32{8, 114},
    IJmp{l_do_esc},
    ILbl{l_not_r},
    ITestRR{True{}, 3, 3},
    IJcc{5, l_not_0},
    IMov32{8, 48},
    IJmp{l_do_esc},
    ILbl{l_not_0},
    IAluRI{7, True{}, 3, 92}
  ])
  _c1 = ems(_c0_a_, [
    IJcc{4, l_do_esc},
    IMovRR{False{}, 8, 6},
    IAluRR{7, True{}, 3, 8},
    IJcc{5, l_not_esc},
    ILbl{l_do_esc},
    IMov32{9, 92},
    ISt8{4, 0, 9},
    IMovRR{False{}, 9, 3},
    IAluRI{7, True{}, 3, 92},
    ICmovCC{4, 8, 9},
    ISt8{4, 1, 8},
    IMov32{7, 1},
    IMovRR{True{}, 6, 4},
    IMov32{2, 2},
    ICallSym{"b5k_os_write_fd"},
    IAluRI{0, True{}, 4, 32},
    IPop{3},
    IRet{},
    ILbl{l_not_esc},
    IAluRI{7, True{}, 3, 32},
    IJcc{2, l_do_hex},
    IAluRI{7, True{}, 3, 127},
    IJcc{4, l_do_hex},
    IAluRI{7, True{}, 3, 1114111},
    IJcc{7, l_do_hex}
  ])
  _c2 = ems(_c1, [
    IMovRR{True{}, 8, 3},
    IAluRI{5, True{}, 8, 55296},
    IAluRI{7, True{}, 8, 2047},
    IJcc{7, l_utf8},
    ILbl{l_do_hex},
    IMov32{9, 125},
    ISt8{4, 31, 9},
    ILea{8, 4, 31},
    ILeaRip{10, ".rodata", o_hex},
    ILbl{l_hex_lp},
    IMovRR{False{}, 9, 3},
    IAluRI{4, False{}, 9, 15},
    ILdIdx8{9, 10, 9},
    IAluRI{5, True{}, 8, 1},
    ISt8{8, 0, 9},
    IShI{5, True{}, 3, 4},
    ITestRR{True{}, 3, 3},
    IJcc{5, l_hex_lp},
    IMov32{9, 123},
    IAluRI{5, True{}, 8, 1},
    ISt8{8, 0, 9},
    IMov32{9, 117},
    IAluRI{5, True{}, 8, 1},
    ISt8{8, 0, 9},
    IMov32{9, 92}
  ])
  _c3 = ems(_c2, [
    IAluRI{5, True{}, 8, 1},
    ISt8{8, 0, 9},
    IMov32{7, 1},
    IMovRR{True{}, 6, 8},
    ILea{2, 4, 32},
    IAluRR{5, True{}, 2, 8},
    ICallSym{"b5k_os_write_fd"},
    IAluRI{0, True{}, 4, 32},
    IPop{3},
    IRet{},
    ILbl{l_utf8},
    IAluRI{7, False{}, 3, 128},
    IJcc{3, l_u2},
    ISt8{4, 0, 3},
    IMov32{2, 1},
    IJmp{l_wbuf},
    ILbl{l_u2},
    IAluRI{7, False{}, 3, 2048},
    IJcc{3, l_u3},
    IMovRR{False{}, 8, 3},
    IShI{5, False{}, 8, 6},
    IAluRI{1, False{}, 8, 192},
    ISt8{4, 0, 8},
    IMovRR{False{}, 8, 3},
    IAluRI{4, False{}, 8, 63}
  ])
  _c4 = ems(_c3, [
    IAluRI{1, False{}, 8, 128},
    ISt8{4, 1, 8},
    IMov32{2, 2},
    IJmp{l_wbuf},
    ILbl{l_u3},
    IAluRI{7, False{}, 3, 65536},
    IJcc{3, l_u4},
    IMovRR{False{}, 8, 3},
    IShI{5, False{}, 8, 12},
    IAluRI{1, False{}, 8, 224},
    ISt8{4, 0, 8},
    IMovRR{False{}, 8, 3},
    IShI{5, False{}, 8, 6},
    IAluRI{4, False{}, 8, 63},
    IAluRI{1, False{}, 8, 128},
    ISt8{4, 1, 8},
    IMovRR{False{}, 8, 3},
    IAluRI{4, False{}, 8, 63},
    IAluRI{1, False{}, 8, 128},
    ISt8{4, 2, 8},
    IMov32{2, 3},
    IJmp{l_wbuf},
    ILbl{l_u4},
    IMovRR{False{}, 8, 3},
    IShI{5, False{}, 8, 18}
  ])
  ems(_c4, [
    IAluRI{1, False{}, 8, 240},
    ISt8{4, 0, 8},
    IMovRR{False{}, 8, 3},
    IShI{5, False{}, 8, 12},
    IAluRI{4, False{}, 8, 63},
    IAluRI{1, False{}, 8, 128},
    ISt8{4, 1, 8},
    IMovRR{False{}, 8, 3},
    IShI{5, False{}, 8, 6},
    IAluRI{4, False{}, 8, 63},
    IAluRI{1, False{}, 8, 128},
    ISt8{4, 2, 8},
    IMovRR{False{}, 8, 3},
    IAluRI{4, False{}, 8, 63},
    IAluRI{1, False{}, 8, 128},
    ISt8{4, 3, 8},
    IMov32{2, 4},
    ILbl{l_wbuf},
    IMov32{7, 1},
    IMovRR{True{}, 6, 4},
    ICallSym{"b5k_os_write_fd"},
    IAluRI{0, True{}, 4, 32},
    IPop{3},
    IRet{}
  ])

# L_SHOW_ARR (130): rdi = mem, esi = d, rdx = t, ecx = lo, r8d = c
def emit_show_arr(a: Asm, o_cm: U32) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_leaf = nl_a
  +l_buf = U32.add(nl_a, 1)
  +l_st = U32.add(nl_a, 2)
  a_: Asm = Asm{r_a, U32.add(nl_a, 3)}
  _c0_a_ = ems(a_, [
    ILbl{130},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 16},
    IMovRR{True{}, 3, 7},
    IMovRR{False{}, 12, 6},
    IMovRR{True{}, 13, 2},
    IMovRR{False{}, 14, 1},
    IMovRR{False{}, 15, 8},
    ILeaRip{8, ".bss", 0},
    ILd64{8, 8, 0},
    ILd64{8, 8, 160},
    ILea{9, 12, 2},
    ILdIdx32{9, 8, 9, 2},
    IAluRR{7, False{}, 15, 9},
    IJcc{6, l_leaf},
    IAluRI{5, False{}, 15, 1},
    IMovRR{True{}, 7, 3},
    IMovRR{False{}, 6, 12},
    IMovRR{True{}, 2, 13},
    IMovRR{False{}, 1, 14},
    IMovRR{False{}, 8, 15}
  ])
  _c1 = ems(_c0_a_, [
    ICallLbl{130},
    IMov32{7, 1},
    ILeaRip{6, ".rodata", o_cm},
    IMov32{2, 2},
    ICallSym{"b5k_os_write_fd"},
    IMovRR{False{}, 1, 15},
    IMov32{9, 1},
    IShCL{4, False{}, 9},
    IAluRR{0, False{}, 14, 9},
    IMovRR{True{}, 7, 3},
    IMovRR{False{}, 6, 12},
    IMovRR{True{}, 2, 13},
    IMovRR{False{}, 1, 14},
    IMovRR{False{}, 8, 15},
    ICallLbl{130},
    IAluRI{0, True{}, 4, 16},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_leaf},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 13}
  ])
  _c2 = ems(_c1, [
    ICallLbl{105},
    IMovRR{True{}, 8, 13},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 4},
    IJcc{4, l_buf},
    IAluRR{0, True{}, 0, 14},
    ILdIdx64{9, 3, 0, 3},
    IJmp{l_st},
    ILbl{l_buf},
    IShI{4, True{}, 0, 3},
    IAluRR{0, True{}, 0, 3},
    ILdIdx32{9, 0, 14, 2},
    ILbl{l_st},
    ISt64{4, 0, 9},
    ILeaRip{8, ".bss", 0},
    ILd64{8, 8, 0},
    ILd64{8, 8, 160},
    ILea{9, 12, 1},
    ILdIdx32{6, 8, 9, 2},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 2, 4},
    IMov32{1, 0},
    ICallLbl{131},
    IAluRI{0, True{}, 4, 16}
  ])
  ems(_c2, [
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# L_SHOW_VAL (131): rdi = mem, esi = d, rdx = w_ptr, ecx = chain
def emit_show_val(a: Asm, ro: RoData) -> Asm:
  Asm{r_a, +nl_a} = a
  RoData{_, _, _, _, _, _, _, _, _, _, _, _, _, +o_eq, +o_cm, +o_con, +o_nil, +o_tup,
    _, _, _, _, _, _} = ro
  +l_tail = nl_a
  +l_c1 = U32.add(nl_a, 1)
  +l_c2 = U32.add(nl_a, 2)
  +l_c3 = U32.add(nl_a, 3)
  +l_c3_raw = U32.add(nl_a, 4)
  +l_c4 = U32.add(nl_a, 5)
  +l_c4_lp = U32.add(nl_a, 6)
  +l_c4_e = U32.add(nl_a, 7)
  +l_c5 = U32.add(nl_a, 8)
  +l_c6 = U32.add(nl_a, 9)
  +l_def = U32.add(nl_a, 10)
  +l_unbox = U32.add(nl_a, 11)
  +l_arm_lp = U32.add(nl_a, 12)
  +l_arm_unb = U32.add(nl_a, 13)
  +l_arm_nxt = U32.add(nl_a, 14)
  +l_arm_ok = U32.add(nl_a, 15)
  +l_w_pak = U32.add(nl_a, 16)
  +l_w_ok = U32.add(nl_a, 17)
  +l_chk_nil = U32.add(nl_a, 18)
  +l_chk_tup = U32.add(nl_a, 19)
  +l_is_list = U32.add(nl_a, 20)
  +l_is_tup = U32.add(nl_a, 21)
  +l_br_ok = U32.add(nl_a, 22)
  +l_open_ch = U32.add(nl_a, 23)
  +l_open_end = U32.add(nl_a, 24)
  +l_fld_lp = U32.add(nl_a, 25)
  +l_fld_sep = U32.add(nl_a, 26)
  +l_fld_nosep = U32.add(nl_a, 27)
  +l_fld_rec = U32.add(nl_a, 28)
  +l_done = U32.add(nl_a, 29)
  +l_pop_z = U32.add(nl_a, 30)
  +l_ret = U32.add(nl_a, 31)
  a_: Asm = Asm{r_a, U32.add(nl_a, 32)}
  _c0_a_ = ems(a_, [
    ILbl{131},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 96},
    ISt64{4, 0, 7},
    IMovRR{False{}, 12, 6},
    ISt64{4, 8, 2},
    IMovRR{False{}, 13, 1},
    IMov32{8, 0},
    ISt64{4, 32, 8},
    ILeaRip{8, ".bss", 0},
    ILd64{8, 8, 0},
    ILd64{3, 8, 160},
    ILbl{l_tail},
    ILdIdx32{8, 3, 12, 2},
    ITestRR{False{}, 8, 8},
    IJcc{5, l_c1},
    ILd64{7, 4, 8},
    ILd32{7, 7, 0},
    ICallLbl{129},
    IJmp{l_done},
    ILbl{l_c1}
  ])
  _c1 = ems(_c0_a_, [
    IAluRI{7, False{}, 8, 1},
    IJcc{5, l_c2},
    ILd64{7, 4, 8},
    ILd32{7, 7, 0},
    ILea{6, 4, 72},
    IMov32{2, 1},
    ICallSym{"b5k_os_f32_fmt"},
    IMov32{7, 1},
    ILea{6, 4, 72},
    IMovRR{False{}, 2, 0},
    ICallSym{"b5k_os_write_fd"},
    IJmp{l_done},
    ILbl{l_c2},
    IAluRI{7, False{}, 8, 2},
    IJcc{5, l_c3},
    ILd64{7, 4, 8},
    ILd64{7, 7, 0},
    ICallLbl{129},
    IMov32{7, 1},
    IMov32{6, 110},
    ICallLbl{133},
    IJmp{l_done},
    ILbl{l_c3},
    IAluRI{7, False{}, 8, 3},
    IJcc{5, l_c4}
  ])
  _c2 = ems(_c1, [
    IMov32{7, 1},
    IMov32{6, 39},
    ICallLbl{133},
    ILd64{7, 4, 8},
    ILd64{7, 7, 0},
    ILea{9, 12, 1},
    ILdIdx32{9, 3, 9, 2},
    ITestRR{False{}, 9, 9},
    IJcc{4, l_c3_raw},
    IMov64{9, 4294967295, 255},
    IAluRR{4, True{}, 7, 9},
    ILbl{l_c3_raw},
    IMov32{6, 39},
    ICallLbl{128},
    IMov32{7, 1},
    IMov32{6, 39},
    ICallLbl{133},
    IJmp{l_done},
    ILbl{l_c4},
    IAluRI{7, False{}, 8, 4},
    IJcc{5, l_c5},
    IMov32{7, 1},
    IMov32{6, 34},
    ICallLbl{133},
    ILd64{14, 4, 8}
  ])
  _c3 = ems(_c2, [
    ILd64{14, 14, 0},
    ILeaRip{9, ".bss", 68},
    ILd32{15, 9, 0},
    ILbl{l_c4_lp},
    IMovRR{True{}, 8, 14},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 65535},
    IAluRR{7, False{}, 8, 15},
    IJcc{5, l_c4_e},
    ILd64{7, 4, 0},
    IMovRR{True{}, 6, 14},
    ICallLbl{105},
    ILd64{8, 4, 0},
    ILdIdx64{7, 8, 0, 3},
    ILea{9, 0, 1},
    ILdIdx64{14, 8, 9, 3},
    IMov32{6, 34},
    ICallLbl{128},
    IJmp{l_c4_lp},
    ILbl{l_c4_e},
    IMov32{7, 1},
    IMov32{6, 34},
    ICallLbl{133},
    IJmp{l_done},
    ILbl{l_c5}
  ])
  _c4 = ems(_c3, [
    IAluRI{7, False{}, 8, 5},
    IJcc{5, l_c6},
    IMov32{7, 1},
    ILeaRip{6, ".rodata", o_eq},
    IMov32{2, 4},
    ICallSym{"b5k_os_write_fd"},
    IJmp{l_done},
    ILbl{l_c6},
    IAluRI{7, False{}, 8, 6},
    IJcc{5, l_def},
    IMov32{7, 1},
    IMov32{6, 91},
    ICallLbl{133},
    ILd64{2, 4, 8},
    ILd64{2, 2, 0},
    IMovRR{True{}, 8, 2},
    IShI{5, True{}, 8, 40},
    IAluRI{4, False{}, 8, 31},
    ILd64{7, 4, 0},
    IMovRR{False{}, 6, 12},
    IMov32{1, 0},
    ICallLbl{130},
    IMov32{7, 1},
    IMov32{6, 93},
    ICallLbl{133}
  ])
  _c5 = ems(_c4, [
    IJmp{l_done},
    ILbl{l_def},
    ILd64{14, 4, 8},
    ILd64{14, 14, 0},
    ILea{8, 12, 1},
    ILdIdx32{15, 3, 8, 2},
    ITestRR{False{}, 15, 15},
    IJcc{4, l_unbox},
    IMovRR{True{}, 9, 14},
    IShI{5, True{}, 9, 40},
    IAluRI{4, False{}, 9, 65535},
    IJmp{l_arm_lp},
    ILbl{l_unbox},
    IMov32{9, 0},
    ILea{8, 12, 2},
    ILdIdx32{8, 3, 8, 2},
    IAluRI{7, False{}, 8, 1},
    ICmovCC{7, 9, 14},
    ILbl{l_arm_lp},
    ILea{10, 12, 3},
    IMov32{11, 0},
    ILbl{l_arm_unb},
    ITestRR{False{}, 15, 15},
    IJcc{4, l_arm_nxt},
    ILea{8, 10, 1}
  ])
  _c6 = ems(_c5, [
    ILdIdx32{8, 3, 8, 2},
    IAluRR{7, False{}, 8, 9},
    IJcc{4, l_arm_ok},
    IJmp{l_w_pak},
    ILbl{l_arm_nxt},
    IAluRR{7, False{}, 11, 9},
    IJcc{4, l_arm_ok},
    ILbl{l_w_pak},
    ILea{8, 10, 2},
    ILdIdx32{8, 3, 8, 2},
    IAluRR{0, False{}, 8, 8},
    IAluRI{0, False{}, 8, 3},
    IAluRR{0, False{}, 10, 8},
    IAluRI{0, False{}, 11, 1},
    IJmp{l_arm_unb},
    ILbl{l_arm_ok},
    ISt64{4, 48, 10},
    ITestRR{False{}, 15, 15},
    IJcc{4, l_w_ok},
    IMovRR{True{}, 8, 14},
    IMov64{9, 4294967295, 255},
    IAluRR{4, True{}, 8, 9},
    ISt64{4, 16, 8},
    IMovRR{True{}, 8, 14},
    IShI{5, True{}, 8, 56}
  ])
  _c7 = ems(_c6, [
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 1},
    IJcc{5, l_chk_nil},
    ILea{8, 4, 16},
    ISt64{4, 8, 8},
    IJmp{l_w_ok},
    ILbl{l_chk_nil},
    ILd64{7, 4, 0},
    IMovRR{True{}, 6, 14},
    ICallLbl{105},
    IShI{4, True{}, 0, 3},
    ILd64{8, 4, 0},
    IAluRR{0, True{}, 0, 8},
    ISt64{4, 8, 0},
    ILbl{l_w_ok},
    ILd64{10, 4, 48},
    ILdIdx32{8, 3, 10, 2},
    ILeaRip{9, ".bss", 0},
    ILd64{9, 9, 0},
    ILd64{9, 9, 168},
    ILdIdx64{14, 9, 8, 3},
    IMovRR{True{}, 7, 14},
    ILeaRip{6, ".rodata", o_con},
    ICallLbl{109},
    ITestRR{False{}, 0, 0}
  ])
  _c8 = ems(_c7, [
    IJcc{5, l_is_list},
    IMovRR{True{}, 7, 14},
    ILeaRip{6, ".rodata", o_nil},
    ICallLbl{109},
    ITestRR{False{}, 0, 0},
    IJcc{5, l_is_list},
    IMovRR{True{}, 7, 14},
    ILeaRip{6, ".rodata", o_tup},
    ICallLbl{109},
    ITestRR{False{}, 0, 0},
    IJcc{5, l_is_tup},
    IMov32{15, 123},
    IMov32{9, 125},
    IJmp{l_br_ok},
    ILbl{l_is_list},
    IMov32{15, 91},
    IMov32{9, 93},
    IJmp{l_br_ok},
    ILbl{l_is_tup},
    IMov32{15, 40},
    IMov32{9, 41},
    ILbl{l_br_ok},
    ISt32{4, 40, 15},
    ISt32{4, 44, 9},
    IAluRI{7, False{}, 15, 123}
  ])
  _c9 = ems(_c8, [
    IJcc{5, l_open_ch},
    IMov32{7, 1},
    IMovRR{True{}, 6, 14},
    ICallLbl{132},
    IMov32{7, 1},
    IMov32{6, 123},
    ICallLbl{133},
    ILd32{9, 4, 44},
    ILd64{8, 4, 32},
    ILea{10, 4, 24},
    IStIdx8{10, 8, 9},
    IAluRI{0, True{}, 8, 1},
    ISt64{4, 32, 8},
    IJmp{l_open_end},
    ILbl{l_open_ch},
    IAluRR{7, False{}, 13, 15},
    IJcc{4, l_open_end},
    IMov32{7, 1},
    IMovRR{False{}, 6, 15},
    ICallLbl{133},
    ILd32{9, 4, 44},
    ILd64{8, 4, 32},
    ILea{10, 4, 24},
    IStIdx8{10, 8, 9},
    IAluRI{0, True{}, 8, 1}
  ])
  _c10 = ems(_c9, [
    ISt64{4, 32, 8},
    ILbl{l_open_end},
    ILd64{10, 4, 48},
    ILea{8, 10, 2},
    ILdIdx32{8, 3, 8, 2},
    ISt64{4, 64, 8},
    IMov32{8, 0},
    ISt64{4, 56, 8},
    ILbl{l_fld_lp},
    ILd64{14, 4, 56},
    ILd64{8, 4, 64},
    IAluRR{7, False{}, 14, 8},
    IJcc{3, l_done},
    ILd32{15, 4, 40},
    IAluRI{7, False{}, 15, 91},
    IJcc{5, l_chk_tup},
    ITestRR{False{}, 14, 14},
    IJcc{5, l_fld_nosep},
    IAluRI{7, False{}, 13, 91},
    IJcc{4, l_fld_sep},
    IJmp{l_fld_nosep},
    ILbl{l_chk_tup},
    ITestRR{False{}, 14, 14},
    IJcc{4, l_fld_nosep},
    ILbl{l_fld_sep}
  ])
  _c11 = ems(_c10, [
    IMov32{7, 1},
    ILeaRip{6, ".rodata", o_cm},
    IMov32{2, 2},
    ICallSym{"b5k_os_write_fd"},
    ILbl{l_fld_nosep},
    ILd64{10, 4, 48},
    IMovRR{False{}, 8, 14},
    IAluRR{0, False{}, 8, 8},
    IAluRR{0, False{}, 8, 10},
    ILea{9, 8, 3},
    ILdIdx32{9, 3, 9, 2},
    IShI{4, True{}, 9, 3},
    ILd64{2, 4, 8},
    IAluRR{0, True{}, 2, 9},
    ILea{9, 8, 4},
    ILdIdx32{6, 3, 9, 2},
    IAluRI{7, False{}, 14, 1},
    IJcc{5, l_fld_rec},
    ILd32{15, 4, 40},
    IAluRI{7, False{}, 15, 123},
    IJcc{4, l_fld_rec},
    IMovRR{False{}, 12, 6},
    ISt64{4, 8, 2},
    IMovRR{False{}, 13, 15},
    IJmp{l_tail}
  ])
  _c12 = ems(_c11, [
    ILbl{l_fld_rec},
    ILd64{7, 4, 0},
    IMov32{1, 0},
    ICallLbl{131},
    ILd64{14, 4, 56},
    IAluRI{0, True{}, 14, 1},
    ISt64{4, 56, 14},
    IJmp{l_fld_lp},
    ILbl{l_done},
    ILbl{l_pop_z},
    ILd64{8, 4, 32},
    ITestRR{True{}, 8, 8},
    IJcc{4, l_ret},
    IAluRI{5, True{}, 8, 1},
    ISt64{4, 32, 8},
    ILea{10, 4, 24},
    ILdIdx8{6, 10, 8},
    IMov32{7, 1},
    ICallLbl{133},
    IJmp{l_pop_z},
    ILbl{l_ret},
    IAluRI{0, True{}, 4, 96},
    IPop{15},
    IPop{14},
    IPop{13}
  ])
  ems(_c12, [
    IPop{12},
    IPop{3},
    IRet{}
  ])

# --- 8. Exported Phase111/113/118 ABI Functions (1..14) ---

# 1. p111_rt_keep(rdi=state, rsi=term) -> rax=term
def emit_rt_keep(a: Asm) -> Asm:
  ems(a, [
    IGlb{"p111_rt_keep", True{}},
    IMovRR{True{}, 2, 6},
    ILd64{6, 7, 8},
    ILd64{7, 7, 0},
    IJmp{106}
  ])

# 2. p111_rt_sink(rdi=state, rsi=term) -> rax=0
def emit_rt_sink(a: Asm) -> Asm:
  ems(a, [
    IGlb{"p111_rt_sink", True{}},
    IMovRR{True{}, 2, 6},
    ILd64{6, 7, 8},
    ILd64{7, 7, 0},
    ICallLbl{107},
    IMov32{0, 0},
    IRet{}
  ])

# 3. p111_rt_tag(rdi=state, rsi=term) -> rax=aux
def emit_rt_tag(a: Asm) -> Asm:
  ems(a, [
    IGlb{"p111_rt_tag", True{}},
    IMovRR{True{}, 0, 6},
    IShI{5, True{}, 0, 40},
    IAluRI{4, False{}, 0, 65535},
    IRet{}
  ])

# 4. p111_rt_ctor(rdi=state, esi=cid, rdx=fields, ecx=count) -> rax=term
def emit_rt_ctor(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_z = nl_a
  +l_seal_lp = U32.add(nl_a, 1)
  +l_raw_lp = U32.add(nl_a, 2)
  +l_done = U32.add(nl_a, 3)
  +l_do_seal = U32.add(nl_a, 4)
  a_: Asm = Asm{r_a, U32.add(nl_a, 5)}
  _c0_a_ = ems(a_, [
    IGlb{"p111_rt_ctor", True{}},
    ITestRR{False{}, 1, 1},
    IJcc{4, l_z},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 32},
    ILd64{3, 7, 0},
    ILd64{12, 7, 8},
    ISt64{4, 0, 3},
    ISt64{4, 8, 12},
    IMovRR{False{}, 13, 6},
    IMovRR{True{}, 14, 2},
    IMovRR{False{}, 15, 1},
    IMovRR{False{}, 7, 15},
    ICallLbl{100},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{False{}, 2, 0},
    ICallLbl{101},
    ISt64{4, 16, 0},
    ILeaRip{8, ".bss", 0},
    ILd64{8, 8, 0}
  ])
  _c1 = ems(_c0_a_, [
    ILd64{9, 8, 88},
    ITestRI{9, 8},
    IJcc{4, l_do_seal},
    ILd64{9, 8, 136},
    ILdIdx8{9, 9, 13},
    ITestRR{False{}, 9, 9},
    IJcc{5, l_do_seal},
    IMov32{9, 0},
    ILbl{l_raw_lp},
    IAluRR{7, False{}, 9, 15},
    IJcc{3, l_done},
    ILdIdx64{10, 14, 9, 3},
    IMovRR{True{}, 11, 0},
    IAluRR{0, True{}, 11, 9},
    IStIdx64{3, 11, 3, 10},
    IAluRI{0, False{}, 9, 1},
    IJmp{l_raw_lp},
    ILbl{l_do_seal},
    IMov32{9, 0},
    ISt64{4, 24, 9},
    ILbl{l_seal_lp},
    ILd64{9, 4, 24},
    IAluRR{7, False{}, 9, 15},
    IJcc{3, l_done},
    IMovRR{True{}, 7, 3}
  ])
  _c2 = ems(_c1, [
    IMovRR{True{}, 6, 12},
    ILdIdx64{2, 14, 9, 3},
    ICallLbl{104},
    ILd64{9, 4, 24},
    ILd64{11, 4, 16},
    IAluRR{0, True{}, 11, 9},
    IStIdx64{3, 11, 3, 0},
    IAluRI{0, False{}, 9, 1},
    ISt64{4, 24, 9},
    IJmp{l_seal_lp},
    ILbl{l_done},
    ILd64{0, 4, 16},
    IShI{4, True{}, 13, 40},
    IMov64{8, 0, 33554432},
    IAluRR{1, True{}, 0, 13},
    IAluRR{1, True{}, 0, 8},
    IAluRI{0, True{}, 4, 32},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_z},
    IMovRR{False{}, 0, 6}
  ])
  ems(_c2, [
    IShI{4, True{}, 0, 40},
    IMov64{8, 0, 16777216},
    IAluRR{1, True{}, 0, 8},
    IRet{}
  ])

# 5. p111_rt_take(rdi=state, rsi=term, rdx=out, ecx=count) -> rax=count
def emit_rt_take(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_z = nl_a
  +l_ctr = U32.add(nl_a, 1)
  a_: Asm = Asm{r_a, U32.add(nl_a, 2)}
  _c0_a_ = ems(a_, [
    IGlb{"p111_rt_take", True{}},
    ITestRR{False{}, 1, 1},
    IJcc{4, l_z},
    IAluRI{7, False{}, 1, 1},
    IJcc{5, l_ctr},
    IMovRR{True{}, 8, 6},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 1},
    IJcc{5, l_ctr},
    IMov64{8, 4294967295, 255},
    IAluRR{4, True{}, 6, 8},
    ISt64{2, 0, 6},
    IMov32{0, 1},
    IRet{},
    ILbl{l_ctr},
    IPush{3},
    IPush{12},
    IPush{13},
    ILd64{3, 7, 0},
    ILd64{12, 7, 8},
    IMovRR{False{}, 13, 1},
    IMovRR{True{}, 8, 2},
    IMovRR{True{}, 2, 6},
    IMovRR{True{}, 7, 3}
  ])
  ems(_c0_a_, [
    IMovRR{True{}, 6, 12},
    ICallLbl{108},
    IPush{0},
    IMovRR{False{}, 7, 13},
    ICallLbl{100},
    IMovRR{False{}, 2, 0},
    IPop{1},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ICallLbl{102},
    IMovRR{False{}, 0, 13},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_z},
    IMov32{0, 0},
    IRet{}
  ])

# 6. p111_rt_closure(rdi=state, esi=fid, rdx=fields, ecx=count) -> rax=term
def emit_rt_closure(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_z = nl_a
  +l_lp = U32.add(nl_a, 1)
  +l_done = U32.add(nl_a, 2)
  a_: Asm = Asm{r_a, U32.add(nl_a, 3)}
  _c0_a_ = ems(a_, [
    IGlb{"p111_rt_closure", True{}},
    ITestRR{False{}, 1, 1},
    IJcc{4, l_z},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    ILd64{3, 7, 0},
    ILd64{12, 7, 8},
    IMovRR{False{}, 13, 6},
    IMovRR{True{}, 14, 2},
    IMovRR{False{}, 15, 1},
    IMovRR{False{}, 7, 15},
    ICallLbl{100},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{False{}, 2, 0},
    ICallLbl{101},
    IMov32{9, 0},
    ILbl{l_lp},
    IAluRR{7, False{}, 9, 15},
    IJcc{3, l_done},
    ILdIdx64{10, 14, 9, 3},
    IMovRR{True{}, 11, 0}
  ])
  ems(_c0_a_, [
    IAluRR{0, True{}, 11, 9},
    IStIdx64{3, 11, 3, 10},
    IAluRI{0, False{}, 9, 1},
    IJmp{l_lp},
    ILbl{l_done},
    IShI{4, True{}, 13, 40},
    IMov64{8, 0, 50331648},
    IAluRR{1, True{}, 0, 13},
    IAluRR{1, True{}, 0, 8},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_z},
    IMovRR{False{}, 0, 6},
    IShI{4, True{}, 0, 40},
    IMov64{8, 0, 50331648},
    IAluRR{1, True{}, 0, 8},
    IRet{}
  ])

# 7. p111_rt_return(rdi=state, rsi=values, edx=count) -> rax=0
def emit_rt_return(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_lp = nl_a
  +l_done = U32.add(nl_a, 1)
  a_: Asm = Asm{r_a, U32.add(nl_a, 2)}
  ems(a_, [
    IGlb{"p111_rt_return", True{}},
    IMov32{8, 0},
    ILea{9, 7, 40},
    ILbl{l_lp},
    IAluRR{7, False{}, 8, 2},
    IJcc{3, l_done},
    ILdIdx64{10, 6, 8, 3},
    IStIdx64{9, 8, 3, 10},
    IAluRI{0, False{}, 8, 1},
    IJmp{l_lp},
    ILbl{l_done},
    ISt32{7, 28, 2},
    ILd64{8, 7, 16},
    IAluRI{5, True{}, 8, 8},
    ISt64{7, 16, 8},
    ILd32{9, 8, 0},
    ISt32{7, 32, 9},
    IMov32{0, 0},
    IRet{}
  ])

# 8. p111_rt_fail(rdi=state, esi=code) -> exits with failure
def emit_rt_fail(a: Asm, o_ef: U32) -> Asm:
  ems(a, [
    IGlb{"p111_rt_fail", True{}},
    ILeaRip{7, ".rodata", o_ef},
    IJmpSym{"b5k_os_fail"}
  ])

# 9. p111_rt_special_ctor(rdi=state, esi=kind, rdx=args, ecx=count) -> rax=term
def emit_rt_special_ctor(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_t = nl_a
  +l_s = U32.add(nl_a, 1)
  +l_c = U32.add(nl_a, 2)
  +l_w = U32.add(nl_a, 3)
  +l_al = U32.add(nl_a, 4)
  +l_an = U32.add(nl_a, 5)
  a_: Asm = Asm{r_a, U32.add(nl_a, 6)}
  _c0_a_ = ems(a_, [
    IGlb{"p111_rt_special_ctor", True{}},
    IAluRI{7, False{}, 6, 2},
    IJcc{4, l_t},
    IAluRI{7, False{}, 6, 4},
    IJcc{4, l_s},
    IAluRI{7, False{}, 6, 5},
    IJcc{4, l_c},
    IAluRI{7, False{}, 6, 6},
    IJcc{4, l_w},
    IAluRI{7, False{}, 6, 7},
    IJcc{4, l_w},
    IAluRI{7, False{}, 6, 8},
    IJcc{4, l_al},
    IAluRI{7, False{}, 6, 9},
    IJcc{4, l_an},
    IMov32{0, 0},
    IRet{},
    ILbl{l_t},
    IMov32{0, 1},
    IRet{},
    ILbl{l_s},
    ILd64{0, 2, 0},
    IAluRI{0, True{}, 0, 1},
    IRet{},
    ILbl{l_c}
  ])
  ems(_c0_a_, [
    ILd64{0, 2, 0},
    IRet{},
    ILbl{l_w},
    ILd64{6, 7, 8},
    ILd64{7, 7, 0},
    ILd64{2, 2, 0},
    IJmp{135},
    ILbl{l_al},
    ILd64{8, 2, 0},
    ILd64{6, 7, 8},
    ILd64{7, 7, 0},
    ILeaRip{9, ".bss", 0},
    ILd64{9, 9, 0},
    ILd64{9, 9, 88},
    ITestRI{9, 2},
    ISetCC{4, 2},
    IMov32{1, 0},
    IJmp{111},
    ILbl{l_an},
    ILd64{1, 2, 8},
    ILd64{2, 2, 0},
    ILd64{6, 7, 8},
    ILd64{7, 7, 0},
    IJmp{113}
  ])

# 10. p111_rt_special_test(rdi=state, esi=kind, rdx=term) -> rax=0|1
def emit_rt_special_test(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_t = nl_a
  +l_z = U32.add(nl_a, 1)
  +l_s = U32.add(nl_a, 2)
  +l_al = U32.add(nl_a, 3)
  +l_an = U32.add(nl_a, 4)
  +l_one = U32.add(nl_a, 5)
  a_: Asm = Asm{r_a, U32.add(nl_a, 6)}
  _c0_a_ = ems(a_, [
    IGlb{"p111_rt_special_test", True{}},
    IAluRI{7, False{}, 6, 1},
    IJcc{5, l_t},
    ITestRR{True{}, 2, 2},
    ISetCC{4, 0},
    IRet{},
    ILbl{l_t},
    IAluRI{7, False{}, 6, 2},
    IJcc{5, l_z},
    ITestRR{True{}, 2, 2},
    ISetCC{5, 0},
    IRet{},
    ILbl{l_z},
    IAluRI{7, False{}, 6, 3},
    IJcc{5, l_s},
    ITestRR{True{}, 2, 2},
    ISetCC{4, 0},
    IRet{},
    ILbl{l_s},
    IAluRI{7, False{}, 6, 4},
    IJcc{5, l_al},
    ITestRR{True{}, 2, 2},
    ISetCC{5, 0},
    IRet{},
    ILbl{l_al}
  ])
  ems(_c0_a_, [
    IAluRI{7, False{}, 6, 8},
    IJcc{5, l_an},
    IShI{5, True{}, 2, 40},
    IAluRI{4, False{}, 2, 31},
    ITestRR{False{}, 2, 2},
    ISetCC{4, 0},
    IRet{},
    ILbl{l_an},
    IAluRI{7, False{}, 6, 9},
    IJcc{5, l_one},
    IShI{5, True{}, 2, 40},
    IAluRI{4, False{}, 2, 31},
    ITestRR{False{}, 2, 2},
    ISetCC{5, 0},
    IRet{},
    ILbl{l_one},
    IMov32{0, 1},
    IRet{}
  ])

# 11. p111_rt_special_take(rdi=state, esi=kind, rdx=term, rcx=out, r8d=count) -> rax=count
def emit_rt_special_take(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_c = nl_a
  +l_w = U32.add(nl_a, 1)
  +l_al = U32.add(nl_a, 2)
  +l_al_buf = U32.add(nl_a, 3)
  +l_al_raw = U32.add(nl_a, 4)
  +l_al_st = U32.add(nl_a, 5)
  +l_an = U32.add(nl_a, 6)
  +l_ret = U32.add(nl_a, 7)
  +l_done = U32.add(nl_a, 8)
  a_: Asm = Asm{r_a, U32.add(nl_a, 9)}
  _c0_a_ = ems(a_, [
    IGlb{"p111_rt_special_take", True{}},
    IAluRI{7, False{}, 6, 4},
    IJcc{5, l_c},
    IAluRI{5, True{}, 2, 1},
    ISt64{1, 0, 2},
    IMov32{0, 1},
    IRet{},
    ILbl{l_c},
    IAluRI{7, False{}, 6, 5},
    IJcc{5, l_w},
    ISt64{1, 0, 2},
    IMov32{0, 1},
    IRet{},
    ILbl{l_w},
    IAluRI{7, False{}, 6, 6},
    IJcc{4, l_ret},
    IAluRI{7, False{}, 6, 7},
    IJcc{5, l_al},
    ILbl{l_ret},
    IPush{1},
    ILd64{6, 7, 8},
    ILd64{7, 7, 0},
    ICallLbl{136},
    IPop{1},
    ISt64{1, 0, 0}
  ])
  _c1 = ems(_c0_a_, [
    IMov32{0, 1},
    IRet{},
    ILbl{l_al},
    IAluRI{7, False{}, 6, 8},
    IJcc{5, l_an},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    ILd64{3, 7, 0},
    ILd64{12, 7, 8},
    IMovRR{True{}, 13, 2},
    IMovRR{True{}, 14, 1},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 13},
    ICallLbl{105},
    IMovRR{True{}, 8, 13},
    IShI{5, True{}, 8, 56},
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 4},
    IJcc{4, l_al_buf},
    ITestRR{True{}, 13, 13},
    IJcc{9, l_al_raw},
    IMovRR{True{}, 7, 3}
  ])
  _c2 = ems(_c1, [
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 0},
    ICallLbl{110},
    IJmp{l_al_st},
    ILbl{l_al_raw},
    ILdIdx64{0, 3, 0, 3},
    IJmp{l_al_st},
    ILbl{l_al_buf},
    ILdIdx32{0, 3, 0, 3},
    ILbl{l_al_st},
    ISt64{14, 0, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 13},
    ICallLbl{115},
    IMov32{0, 1},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_an},
    IAluRI{7, False{}, 6, 9},
    IJcc{5, l_done}
  ])
  _c3 = ems(_c2, [
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    ILd64{3, 7, 0},
    ILd64{12, 7, 8},
    IMovRR{True{}, 13, 2},
    IMovRR{True{}, 14, 1},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 13},
    IMov32{1, 0},
    ICallLbl{114},
    ISt64{14, 0, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 13},
    IMov32{1, 1},
    ICallLbl{114},
    ISt64{14, 8, 0},
    IMov32{0, 2},
    IPop{15},
    IPop{14},
    IPop{13}
  ])
  ems(_c3, [
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_done},
    IMovRR{False{}, 0, 8},
    IRet{}
  ])

# 12. p113_rt_array_pair(rdi=state, esi=op, rdx=args, ecx=count, r8=out, r9d=out_cnt) -> rax=0
def emit_rt_array_pair(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_swap = nl_a
  +l_size = U32.add(nl_a, 1)
  +l_clone = U32.add(nl_a, 2)
  +l_st = U32.add(nl_a, 3)
  a_: Asm = Asm{r_a, U32.add(nl_a, 4)}
  _c0_a_ = ems(a_, [
    IGlb{"p113_rt_array_pair", True{}},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    ILd64{3, 7, 0},
    ILd64{12, 7, 8},
    IMovRR{True{}, 13, 8},
    ILd64{14, 2, 0},
    IMovRR{True{}, 15, 2},
    IAluRI{7, False{}, 6, 72},
    IJcc{5, l_swap},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 14},
    ILd32{1, 15, 8},
    ICallLbl{116},
    IJmp{l_st},
    ILbl{l_swap},
    IAluRI{7, False{}, 6, 74},
    IJcc{5, l_size},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 14}
  ])
  _c1 = ems(_c0_a_, [
    ILd32{1, 15, 8},
    ILd64{8, 15, 16},
    ICallLbl{118},
    IJmp{l_st},
    ILbl{l_size},
    IAluRI{7, False{}, 6, 75},
    IJcc{5, l_clone},
    IMovRR{True{}, 1, 14},
    IShI{5, True{}, 1, 40},
    IAluRI{4, False{}, 1, 31},
    IMov32{0, 1},
    IShCL{4, True{}, 0},
    IJmp{l_st},
    ILbl{l_clone},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 14},
    ICallLbl{112},
    ILbl{l_st},
    ISt64{13, 0, 14},
    ISt64{13, 8, 0},
    IMov32{0, 0},
    IPop{15},
    IPop{14},
    IPop{13}
  ])
  ems(_c1, [
    IPop{12},
    IPop{3},
    IRet{}
  ])

# 13. p118_rt_finish(rdi=state, rsi=root, rdx=parent, rcx=result) -> rax=root_or_result
def emit_rt_finish(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_empty = nl_a
  a_: Asm = Asm{r_a, U32.add(nl_a, 1)}
  _c0_a_ = ems(a_, [
    IGlb{"p118_rt_finish", True{}},
    ITestRR{True{}, 2, 2},
    IJcc{4, l_empty},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    ILd64{3, 7, 0},
    ILd64{12, 7, 8},
    IMovRR{True{}, 13, 6},
    IMovRR{True{}, 14, 2},
    IMovRR{True{}, 15, 2},
    IShI{5, True{}, 15, 40},
    IAluRI{4, False{}, 15, 65535},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 1},
    IMovRR{False{}, 1, 15},
    ICallLbl{120},
    ILeaRip{8, ".bss", 0},
    ILd64{8, 8, 0},
    ILd64{8, 8, 128},
    ILdIdx8{8, 8, 15},
    IAluRI{5, True{}, 8, 1}
  ])
  ems(_c0_a_, [
    IMov64{9, 4294967295, 255},
    IAluRR{4, True{}, 14, 9},
    IAluRR{0, True{}, 14, 8},
    IStIdx64{3, 14, 3, 0},
    IMovRR{True{}, 0, 13},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_empty},
    IMovRR{True{}, 0, 1},
    IRet{}
  ])

# 14. p111_rt_op(rdi=state, esi=op, rdx=args, ecx=count) -> rax=result
# Split cleanly into U32 (1..25), F32 (26..61, 86), Nat/Bool/Array (62..85).
def emit_rt_op_u32(a: Asm, l_f32: U32, +l_ret: U32) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_2 = nl_a
  +l_3 = U32.add(nl_a, 1)
  +l_4 = U32.add(nl_a, 2)
  +l_5 = U32.add(nl_a, 3)
  +l_6 = U32.add(nl_a, 4)
  +l_7 = U32.add(nl_a, 5)
  +l_8 = U32.add(nl_a, 6)
  +l_9 = U32.add(nl_a, 7)
  +l_10 = U32.add(nl_a, 8)
  +l_11 = U32.add(nl_a, 9)
  +l_12 = U32.add(nl_a, 10)
  +l_13 = U32.add(nl_a, 11)
  +l_14 = U32.add(nl_a, 12)
  +l_15 = U32.add(nl_a, 13)
  +l_16 = U32.add(nl_a, 14)
  +l_17 = U32.add(nl_a, 15)
  +l_18 = U32.add(nl_a, 16)
  +l_19 = U32.add(nl_a, 17)
  +l_20 = U32.add(nl_a, 18)
  +l_21 = U32.add(nl_a, 19)
  +l_22 = U32.add(nl_a, 20)
  +l_23 = U32.add(nl_a, 21)
  +l_24 = U32.add(nl_a, 22)
  +l_25 = U32.add(nl_a, 23)
  +l_z = U32.add(nl_a, 24)
  +l_mod0 = U32.add(nl_a, 25)
  +l_cmp_gt = U32.add(nl_a, 26)
  +l_cmp_eq = U32.add(nl_a, 27)
  a_: Asm = Asm{r_a, U32.add(nl_a, 28)}
  _c0_a_ = ems(a_, [
    IAluRI{7, False{}, 15, 25},
    IJcc{7, l_f32},
    ILd64{8, 14, 0},
    IAluRI{7, False{}, 15, 1}, IJcc{5, l_2},
    IMovRR{False{}, 0, 8}, ILd32{9, 14, 8}, IAluRR{0, False{}, 0, 9}, IJmp{l_ret},
    ILbl{l_2}, IAluRI{7, False{}, 15, 2}, IJcc{5, l_3},
    IMovRR{False{}, 0, 8}, ILd32{9, 14, 8}, IAluRR{5, False{}, 0, 9}, IJmp{l_ret},
    ILbl{l_3}, IAluRI{7, False{}, 15, 3}, IJcc{5, l_4},
    IMovRR{False{}, 0, 8}, ILd32{9, 14, 8}, IAluRR{4, False{}, 0, 9}, IJmp{l_ret},
    ILbl{l_4}, IAluRI{7, False{}, 15, 4}, IJcc{5, l_5},
    IMovRR{False{}, 0, 8}, ILd32{9, 14, 8}, IAluRR{1, False{}, 0, 9}, IJmp{l_ret},
    ILbl{l_5}, IAluRI{7, False{}, 15, 5}, IJcc{5, l_6},
    IMovRR{False{}, 0, 8}, ILd32{9, 14, 8}, IAluRR{6, False{}, 0, 9}, IJmp{l_ret},
    ILbl{l_6}, IAluRI{7, False{}, 15, 6}, IJcc{5, l_7},
    IMovRR{False{}, 0, 8}, ILd32{9, 14, 8}, IImulRR{False{}, 0, 9}, IJmp{l_ret},
    ILbl{l_7}, IAluRI{7, False{}, 15, 7}, IJcc{5, l_8},
    ILd32{9, 14, 8}, IAluRR{7, False{}, 8, 9}, ISetCC{4, 0}, IJmp{l_ret},
    ILbl{l_8}, IAluRI{7, False{}, 15, 8}, IJcc{5, l_9},
    ILd32{9, 14, 8}, IAluRR{7, False{}, 8, 9}, ISetCC{5, 0}, IJmp{l_ret},
    ILbl{l_9}, IAluRI{7, False{}, 15, 9}, IJcc{5, l_10},
    ILd32{9, 14, 8}, IAluRR{7, False{}, 8, 9}, ISetCC{2, 0}, IJmp{l_ret},
    ILbl{l_10}, IAluRI{7, False{}, 15, 10}, IJcc{5, l_11},
    ILd32{9, 14, 8}, IAluRR{7, False{}, 8, 9}, ISetCC{6, 0}, IJmp{l_ret},
    ILbl{l_11}, IAluRI{7, False{}, 15, 11}, IJcc{5, l_12},
    ILd32{9, 14, 8}, IAluRR{7, False{}, 8, 9}, ISetCC{7, 0}, IJmp{l_ret}
  ])
  _c1 = ems(_c0_a_, [
    ILbl{l_12}, IAluRI{7, False{}, 15, 12}, IJcc{5, l_13},
    ILd32{9, 14, 8}, IAluRR{7, False{}, 8, 9}, ISetCC{3, 0}, IJmp{l_ret},
    ILbl{l_13}, IAluRI{7, False{}, 15, 13}, IJcc{5, l_14},
    IMovRR{False{}, 0, 8}, IAluRI{0, False{}, 0, 1}, IJmp{l_ret},
    ILbl{l_14}, IAluRI{7, False{}, 15, 14}, IJcc{5, l_15},
    IMovRR{False{}, 0, 8}, IShI{4, False{}, 0, 1}, IJmp{l_ret},
    ILbl{l_15}, IAluRI{7, False{}, 15, 15}, IJcc{5, l_16},
    IMovRR{False{}, 0, 8}, IShI{5, False{}, 0, 1}, IJmp{l_ret},
    ILbl{l_16}, IAluRI{7, False{}, 15, 16}, IJcc{5, l_17},
    ILd64{1, 14, 8}, IAluRI{7, True{}, 1, 32}, IJcc{3, l_z},
    IMovRR{False{}, 0, 8}, IShCL{4, False{}, 0}, IJmp{l_ret},
    ILbl{l_17}, IAluRI{7, False{}, 15, 17}, IJcc{5, l_18},
    ILd64{1, 14, 8}, IAluRI{7, True{}, 1, 32}, IJcc{3, l_z},
    IMovRR{False{}, 0, 8}, IShCL{5, False{}, 0}, IJmp{l_ret},
    ILbl{l_18}, IAluRI{7, False{}, 15, 18}, IJcc{5, l_19},
    ILd32{9, 14, 8}, ITestRR{False{}, 9, 9}, IJcc{4, l_z},
    IMovRR{False{}, 0, 8}, IMov32{2, 0}, IUnary{6, False{}, 9}, IJmp{l_ret},
    ILbl{l_19}, IAluRI{7, False{}, 15, 19}, IJcc{5, l_20},
    ILd32{9, 14, 8}, ITestRR{False{}, 9, 9}, IJcc{4, l_mod0},
    IMovRR{False{}, 0, 8}, IMov32{2, 0}, IUnary{6, False{}, 9}, IMovRR{False{}, 0, 2}, IJmp{l_ret},
    ILbl{l_mod0}, IMovRR{False{}, 0, 8}, IJmp{l_ret},
    ILbl{l_z}, IMov32{0, 0}, IJmp{l_ret},
    ILbl{l_20}, IAluRI{7, False{}, 15, 20}, IJcc{5, l_21},
    IMovRR{False{}, 0, 8}, IUnary{2, False{}, 0}, IJmp{l_ret},
    ILbl{l_21}, IAluRI{7, False{}, 15, 21}, IJcc{5, l_22}
  ])
  ems(_c1, [
    ITestRR{False{}, 8, 8}, ISetCC{4, 0}, IJmp{l_ret},
    ILbl{l_22}, IAluRI{7, False{}, 15, 22}, IJcc{5, l_23},
    ILd32{9, 14, 8}, IAluRR{7, False{}, 8, 9},
    IJcc{7, l_cmp_gt}, IJcc{4, l_cmp_eq},
    ILeaRip{0, ".bss", 124}, ILd32{0, 0, 0}, IShI{4, True{}, 0, 40},
    IMov64{9, 0, 16777216}, IAluRR{1, True{}, 0, 9}, IJmp{l_ret},
    ILbl{l_cmp_eq},
    ILeaRip{0, ".bss", 128}, ILd32{0, 0, 0}, IShI{4, True{}, 0, 40},
    IMov64{9, 0, 16777216}, IAluRR{1, True{}, 0, 9}, IJmp{l_ret},
    ILbl{l_cmp_gt},
    ILeaRip{0, ".bss", 132}, ILd32{0, 0, 0}, IShI{4, True{}, 0, 40},
    IMov64{9, 0, 16777216}, IAluRR{1, True{}, 0, 9}, IJmp{l_ret},
    ILbl{l_23}, IAluRI{7, False{}, 15, 23}, IJcc{5, l_24},
    IMovRR{False{}, 8, 8}, ISse{8, 0, 8}, ISse{1, 0, 0}, IJmp{l_ret},
    ILbl{l_24}, IAluRI{7, False{}, 15, 24}, IJcc{5, l_25},
    IMovRR{True{}, 0, 8}, IJmp{l_ret},
    ILbl{l_25},
    IMovRR{False{}, 0, 8}, IJmp{l_ret}
  ])

def emit_rt_op_f32(a: Asm, l_f32: U32, l_nat: U32, +l_ret: U32) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_27 = nl_a
  +l_28 = U32.add(nl_a, 1)
  +l_29 = U32.add(nl_a, 2)
  +l_30 = U32.add(nl_a, 3)
  +l_31 = U32.add(nl_a, 4)
  +l_32 = U32.add(nl_a, 5)
  +l_33 = U32.add(nl_a, 6)
  +l_34 = U32.add(nl_a, 7)
  +l_35 = U32.add(nl_a, 8)
  +l_36 = U32.add(nl_a, 9)
  +l_53 = U32.add(nl_a, 10)
  +l_57 = U32.add(nl_a, 11)
  +l_58 = U32.add(nl_a, 12)
  +l_59 = U32.add(nl_a, 13)
  +l_60 = U32.add(nl_a, 14)
  +l_61 = U32.add(nl_a, 15)
  +l_math = U32.add(nl_a, 16)
  +l_mcall = U32.add(nl_a, 17)
  +l_f2u_z = U32.add(nl_a, 18)
  +l_r_none = U32.add(nl_a, 19)
  +l_nan_f = U32.add(nl_a, 20)
  +l_nan_t = U32.add(nl_a, 21)
  +l_86 = U32.add(nl_a, 22)
  a_: Asm = Asm{r_a, U32.add(nl_a, 23)}
  _c0_a_ = ems(a_, [
    ILbl{l_f32},
    IAluRI{7, False{}, 15, 86}, IJcc{4, l_86},
    IAluRI{7, False{}, 15, 61}, IJcc{7, l_nat},
    ILd32{8, 14, 0},
    IAluRI{7, False{}, 15, 26}, IJcc{5, l_27},
    ILd32{9, 14, 8}, ISse{0, 0, 8}, ISse{0, 1, 9}, ISse{2, 0, 1}, ISse{1, 0, 0}, IJmp{l_ret},
    ILbl{l_27}, IAluRI{7, False{}, 15, 27}, IJcc{5, l_28},
    ILd32{9, 14, 8}, ISse{0, 0, 8}, ISse{0, 1, 9}, ISse{3, 0, 1}, ISse{1, 0, 0}, IJmp{l_ret},
    ILbl{l_28}, IAluRI{7, False{}, 15, 28}, IJcc{5, l_29},
    ILd32{9, 14, 8}, ISse{0, 0, 8}, ISse{0, 1, 9}, ISse{4, 0, 1}, ISse{1, 0, 0}, IJmp{l_ret},
    ILbl{l_29}, IAluRI{7, False{}, 15, 29}, IJcc{5, l_30},
    ILd32{9, 14, 8}, ISse{0, 0, 8}, ISse{0, 1, 9}, ISse{5, 0, 1}, ISse{1, 0, 0}, IJmp{l_ret},
    ILbl{l_30}, IAluRI{7, False{}, 15, 30}, IJcc{5, l_31},
    ILd32{9, 14, 8}, ISse{0, 0, 8}, ISse{0, 1, 9}, ISse{7, 0, 1},
    IJcc{10, l_nan_f}, ISetCC{4, 0}, IJmp{l_ret},
    ILbl{l_31}, IAluRI{7, False{}, 15, 31}, IJcc{5, l_32},
    ILd32{9, 14, 8}, ISse{0, 0, 8}, ISse{0, 1, 9}, ISse{7, 0, 1},
    IJcc{10, l_nan_t}, ISetCC{5, 0}, IJmp{l_ret},
    ILbl{l_32}, IAluRI{7, False{}, 15, 32}, IJcc{5, l_33},
    ILd32{9, 14, 8}, ISse{0, 0, 8}, ISse{0, 1, 9}, ISse{7, 1, 0},
    IJcc{10, l_nan_f}, ISetCC{7, 0}, IJmp{l_ret},
    ILbl{l_33}, IAluRI{7, False{}, 15, 33}, IJcc{5, l_34},
    ILd32{9, 14, 8}, ISse{0, 0, 8}, ISse{0, 1, 9}, ISse{7, 1, 0},
    IJcc{10, l_nan_f}, ISetCC{3, 0}, IJmp{l_ret},
    ILbl{l_34}, IAluRI{7, False{}, 15, 34}, IJcc{5, l_35}
  ])
  _c1 = ems(_c0_a_, [
    ILd32{9, 14, 8}, ISse{0, 0, 8}, ISse{0, 1, 9}, ISse{7, 0, 1},
    IJcc{10, l_nan_f}, ISetCC{7, 0}, IJmp{l_ret},
    ILbl{l_35}, IAluRI{7, False{}, 15, 35}, IJcc{5, l_36},
    ILd32{9, 14, 8}, ISse{0, 0, 8}, ISse{0, 1, 9}, ISse{7, 0, 1},
    IJcc{10, l_nan_f}, ISetCC{3, 0}, IJmp{l_ret},
    ILbl{l_nan_f}, IMov32{0, 0}, IJmp{l_ret},
    ILbl{l_nan_t}, IMov32{0, 1}, IJmp{l_ret},
    ILbl{l_36}, IAluRI{7, False{}, 15, 36}, IJcc{5, l_53},
    ISse{0, 0, 8}, ISse{6, 0, 0}, ISse{1, 0, 0}, IJmp{l_ret},
    ILbl{l_53}, IAluRI{7, False{}, 15, 53}, IJcc{5, l_57},
    IMovRR{False{}, 0, 8}, IAluRI{4, False{}, 0, 2147483647}, IJmp{l_ret},
    ILbl{l_57}, IAluRI{7, False{}, 15, 57}, IJcc{5, l_58},
    IMovRR{False{}, 0, 8}, IAluRI{6, False{}, 0, 2147483648}, IJmp{l_ret},
    ILbl{l_58}, IAluRI{7, False{}, 15, 58}, IJcc{5, l_59},
    ISse{0, 0, 8}, IMov32{9, 0}, ISse{0, 1, 9}, ISse{7, 0, 1},
    IJcc{10, l_f2u_z}, IJcc{2, l_f2u_z},
    IMov32{9, 1333788672}, ISse{0, 1, 9}, ISse{7, 0, 1},
    IJcc{3, l_f2u_z},
    ISse{9, 0, 0}, IMovRR{False{}, 0, 0}, IJmp{l_ret},
    ILbl{l_f2u_z}, IMov32{0, 0}, IJmp{l_ret},
    ILbl{l_59}, IAluRI{7, False{}, 15, 59}, IJcc{5, l_60},
    IMovRR{False{}, 0, 8}, IJmp{l_ret},
    ILbl{l_60}, IAluRI{7, False{}, 15, 60}, IJcc{5, l_61},
    IMovRR{False{}, 7, 8}, ILea{6, 4, 0}, IMov32{2, 0},
    ICallSym{"b5k_os_f32_fmt"}
  ])
  _c2 = ems(_c1, [
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILea{2, 4, 0}, IMovRR{False{}, 1, 0},
    ICallLbl{123}, IJmp{l_ret},
    ILbl{l_61}, IAluRI{7, False{}, 15, 61}, IJcc{5, l_math},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 14, 0}, ILea{1, 4, 0},
    ICallLbl{125},
    ISt64{4, 16, 0},
    IMovRR{True{}, 7, 0}, ILd64{6, 4, 0}, ILea{2, 4, 8},
    ICallSym{"b5k_os_f32_parse"},
    ISt64{4, 24, 0},
    ILd64{7, 4, 16},
    ICallSym{"b5k_os_free"},
    ILd64{8, 4, 24},
    ITestRR{False{}, 8, 8},
    IJcc{4, l_r_none},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12},
    ILeaRip{2, ".bss", 100}, ILd32{2, 2, 0}, ILd32{1, 4, 8},
    ICallLbl{121}, IJmp{l_ret},
    ILbl{l_r_none},
    ILeaRip{0, ".bss", 96}, ILd32{0, 0, 0}, IShI{4, True{}, 0, 40},
    IMov64{9, 0, 16777216}, IAluRR{1, True{}, 0, 9}, IJmp{l_ret},
    ILbl{l_86},
    ILd64{8, 14, 0}, ISse{8, 0, 8}, ISse{1, 0, 0}, IJmp{l_ret},
    ILbl{l_math},
    IMovRR{False{}, 7, 15}, IMovRR{False{}, 6, 8}, IMov32{2, 0},
    IAluRI{7, False{}, 15, 54}, IJcc{2, l_mcall}
  ])
  ems(_c2, [
    ILd32{2, 14, 8},
    ILbl{l_mcall},
    ICallSym{"b5k_os_f32_math"}, IJmp{l_ret}
  ])

def emit_rt_op_nat_arr(a: Asm, l_nat: U32, +l_ret: U32, o_eo: U32) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_63 = nl_a
  +l_64 = U32.add(nl_a, 1)
  +l_65 = U32.add(nl_a, 2)
  +l_66 = U32.add(nl_a, 3)
  +l_67 = U32.add(nl_a, 4)
  +l_68 = U32.add(nl_a, 5)
  +l_69 = U32.add(nl_a, 6)
  +l_70 = U32.add(nl_a, 7)
  +l_71 = U32.add(nl_a, 8)
  +l_72 = U32.add(nl_a, 9)
  +l_73 = U32.add(nl_a, 10)
  +l_74 = U32.add(nl_a, 11)
  +l_75 = U32.add(nl_a, 12)
  +l_76 = U32.add(nl_a, 13)
  +l_77 = U32.add(nl_a, 14)
  +l_sub0 = U32.add(nl_a, 15)
  +l_dm0 = U32.add(nl_a, 16)
  +l_nc_gt = U32.add(nl_a, 17)
  +l_nc_eq = U32.add(nl_a, 18)
  +l_at_cas = U32.add(nl_a, 19)
  +l_at_go = U32.add(nl_a, 20)
  +l_unk = U32.add(nl_a, 21)
  a_: Asm = Asm{r_a, U32.add(nl_a, 22)}
  _c0_a_ = ems(a_, [
    ILbl{l_nat},
    ILd64{8, 14, 0},
    IAluRI{7, False{}, 15, 62}, IJcc{5, l_63},
    ILd64{9, 14, 8}, IMovRR{True{}, 0, 8}, IAluRR{0, True{}, 0, 9}, IJmp{l_ret},
    ILbl{l_63}, IAluRI{7, False{}, 15, 63}, IJcc{5, l_64},
    ILd64{9, 14, 8}, IAluRR{7, True{}, 8, 9}, IJcc{2, l_sub0},
    IMovRR{True{}, 0, 8}, IAluRR{5, True{}, 0, 9}, IJmp{l_ret},
    ILbl{l_sub0}, IMov32{0, 0}, IJmp{l_ret},
    ILbl{l_64}, IAluRI{7, False{}, 15, 64}, IJcc{5, l_65},
    ILd64{9, 14, 8}, IMovRR{True{}, 0, 8}, IImulRR{True{}, 0, 9}, IJmp{l_ret},
    ILbl{l_65}, IAluRI{7, False{}, 15, 65}, IJcc{5, l_66},
    IMovRR{True{}, 0, 8}, IAluRR{0, True{}, 0, 8}, IJmp{l_ret},
    ILbl{l_66}, IAluRI{7, False{}, 15, 66}, IJcc{5, l_67},
    ILd64{9, 14, 8}, IAluRR{7, True{}, 8, 9},
    IJcc{7, l_nc_gt}, IJcc{4, l_nc_eq},
    ILeaRip{0, ".bss", 124}, ILd32{0, 0, 0}, IShI{4, True{}, 0, 40},
    IMov64{9, 0, 16777216}, IAluRR{1, True{}, 0, 9}, IJmp{l_ret},
    ILbl{l_nc_eq},
    ILeaRip{0, ".bss", 128}, ILd32{0, 0, 0}, IShI{4, True{}, 0, 40},
    IMov64{9, 0, 16777216}, IAluRR{1, True{}, 0, 9}, IJmp{l_ret},
    ILbl{l_nc_gt},
    ILeaRip{0, ".bss", 132}, ILd32{0, 0, 0}, IShI{4, True{}, 0, 40},
    IMov64{9, 0, 16777216}, IAluRR{1, True{}, 0, 9}, IJmp{l_ret},
    ILbl{l_67}, IAluRI{7, False{}, 15, 67}, IJcc{5, l_68},
    ILd64{9, 14, 8}, IAluRR{7, True{}, 8, 9}, ISetCC{2, 0}, IJmp{l_ret}
  ])
  _c1 = ems(_c0_a_, [
    ILbl{l_68}, IAluRI{7, False{}, 15, 68}, IJcc{5, l_69},
    ILd64{9, 14, 8}, ITestRR{True{}, 8, 8}, ISetCC{5, 8},
    ITestRR{True{}, 9, 9}, ISetCC{5, 9}, IMovRR{False{}, 0, 8},
    IAluRR{1, False{}, 0, 9}, IJmp{l_ret},
    ILbl{l_69}, IAluRI{7, False{}, 15, 69}, IJcc{5, l_70},
    ILd64{9, 14, 8}, ITestRR{True{}, 8, 8}, ISetCC{5, 8},
    ITestRR{True{}, 9, 9}, ISetCC{5, 9}, IMovRR{False{}, 0, 8},
    IAluRR{6, False{}, 0, 9}, IJmp{l_ret},
    ILbl{l_70}, IAluRI{7, False{}, 15, 70}, IJcc{5, l_71},
    ILd64{9, 14, 8}, ITestRR{True{}, 9, 9}, IJcc{4, l_dm0},
    IMovRR{True{}, 0, 8}, IMov32{2, 0}, IUnary{6, True{}, 9},
    IMovRR{True{}, 1, 2}, IMovRR{True{}, 2, 0},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ICallLbl{122}, IJmp{l_ret},
    ILbl{l_dm0},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, IMov32{2, 0}, IMovRR{True{}, 1, 8},
    ICallLbl{122}, IJmp{l_ret},
    ILbl{l_71}, IAluRI{7, False{}, 15, 71}, IJcc{5, l_72},
    ILeaRip{9, ".bss", 0}, ILd64{9, 9, 0}, ILd64{9, 9, 88},
    ITestRI{9, 2}, ISetCC{4, 2},
    IMovRR{True{}, 1, 8}, ILd64{8, 14, 8},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12},
    ICallLbl{111}, IJmp{l_ret},
    ILbl{l_72}, IAluRI{7, False{}, 15, 72}, IJcc{5, l_73},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, IMovRR{True{}, 2, 8}, ILd32{1, 14, 8},
    ICallLbl{116},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 14, 0}, IMovRR{True{}, 1, 0},
    ICallLbl{122}, IJmp{l_ret}
  ])
  _c2 = ems(_c1, [
    ILbl{l_73}, IAluRI{7, False{}, 15, 73}, IJcc{5, l_74},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, IMovRR{True{}, 2, 8},
    ILd32{1, 14, 8}, ILd64{8, 14, 16},
    ICallLbl{117}, ILd64{0, 14, 0}, IJmp{l_ret},
    ILbl{l_74}, IAluRI{7, False{}, 15, 74}, IJcc{5, l_75},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, IMovRR{True{}, 2, 8},
    ILd32{1, 14, 8}, ILd64{8, 14, 16},
    ICallLbl{118},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 14, 0}, IMovRR{True{}, 1, 0},
    ICallLbl{122}, IJmp{l_ret},
    ILbl{l_75}, IAluRI{7, False{}, 15, 75}, IJcc{5, l_76},
    IMovRR{True{}, 1, 8}, IShI{5, True{}, 1, 40}, IAluRI{4, False{}, 1, 31},
    IMov32{9, 1}, IShCL{4, True{}, 9},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, IMovRR{True{}, 2, 8}, IMovRR{True{}, 1, 9},
    ICallLbl{122}, IJmp{l_ret},
    ILbl{l_76}, IAluRI{7, False{}, 15, 76}, IJcc{5, l_77},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, IMovRR{True{}, 2, 8},
    ICallLbl{112},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 14, 0}, IMovRR{True{}, 1, 0},
    ICallLbl{122}, IJmp{l_ret},
    ILbl{l_77},
    IAluRI{7, False{}, 15, 85}, IJcc{7, l_unk},
    IMovRR{False{}, 9, 15}, IAluRI{5, False{}, 9, 76},
    IMov32{8, 0},
    IAluRI{7, False{}, 15, 84}, IJcc{5, l_at_go}
  ])
  ems(_c2, [
    ILd32{8, 14, 24},
    ILbl{l_at_go},
    IMovRR{True{}, 7, 3}, ILd64{6, 14, 0}, ILd32{2, 14, 8}, ILd32{1, 14, 16},
    ICallLbl{119},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 14, 0}, IMovRR{True{}, 1, 0},
    ICallLbl{122}, IJmp{l_ret},
    ILbl{l_unk},
    ILeaRip{7, ".rodata", o_eo},
    IJmpSym{"b5k_os_fail"}
  ])

def emit_rt_op(a: Asm, o_eo: U32) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_f32 = nl_a
  +l_nat = U32.add(nl_a, 1)
  +l_ret = U32.add(nl_a, 2)
  a_: Asm = Asm{r_a, U32.add(nl_a, 3)}
  a1 = ems(a_, [
    IGlb{"p111_rt_op", True{}},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 64},
    ILd64{3, 7, 0},
    ILd64{12, 7, 8},
    IMovRR{True{}, 14, 2},
    IMovRR{False{}, 15, 6}
  ])
  a2 = emit_rt_op_u32(a1, l_f32, l_ret)
  a3 = emit_rt_op_f32(a2, l_f32, l_nat, l_ret)
  a4 = emit_rt_op_nat_arr(a3, l_nat, l_ret, o_eo)
  ems(a4, [
    ILbl{l_ret},
    IAluRI{0, True{}, 4, 64},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# --- 9. CID Binding, IO Effect Trampoline & p111_rt_main ---

# L_LOOKUP_CID (134): rdi = prog, rsi = name_cstr -> eax = cid (or 0xFFFFFFFF)
def emit_lookup_cid(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_lp = nl_a
  +l_no = U32.add(nl_a, 1)
  +l_yes = U32.add(nl_a, 2)
  a_: Asm = Asm{r_a, U32.add(nl_a, 3)}
  _c0_a_ = ems(a_, [
    ILbl{134},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    ILd64{3, 7, 144},
    ILd64{12, 7, 24},
    IMovRR{True{}, 13, 6},
    IMov32{14, 0},
    ILbl{l_lp},
    IAluRR{7, True{}, 14, 12},
    IJcc{3, l_no},
    ILdIdx64{7, 3, 14, 3},
    IMovRR{True{}, 6, 13},
    ICallLbl{109},
    ITestRR{False{}, 0, 0},
    IJcc{5, l_yes},
    IAluRI{0, True{}, 14, 1},
    IJmp{l_lp},
    ILbl{l_yes},
    IMovRR{False{}, 0, 14},
    IPop{15},
    IPop{14},
    IPop{13}
  ])
  ems(_c0_a_, [
    IPop{12},
    IPop{3},
    IRet{},
    ILbl{l_no},
    IMov32{0, 4294967295},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

def emit_bind_cids_go(offs: List<&2, U32>, +bss_off: U32, a: Asm) -> Asm:
  match offs:
    case Nil{}: a
    case Con{ro_off, t}:
      a1 = ems(a, [
        IMovRR{True{}, 7, 13},
        ILeaRip{6, ".rodata", ro_off},
        ICallLbl{134},
        ILeaRip{8, ".bss", bss_off},
        ISt32{8, 0, 0}
      ])
      emit_bind_cids_go(t, U32.add(bss_off, 4), a1)

def emit_bind_cids(a: Asm, offs: List<&2, U32>, bss_off: U32) -> Asm:
  emit_bind_cids_go(offs, bss_off, a)

# Effect dispatch inside p111_rt_main:
# r3=mem, r12=alc, r13=prog, r14=cid, [rsp+64..127]=fs[0..7], [rsp+8]=item_out
# Jumps to l_loop after setting [rsp+8] = result item.
def emit_io_eff_dispatch(a: Asm, ro: RoData, +l_loop: U32) -> Asm:
  Asm{r_a, +nl_a} = a
  RoData{_, _, _, _, _, _, _, +o_mr, +o_mrp, +o_mw, +o_ma, +o_mx, +o_mwx,
    _, _, _, _, _, _, _, _, _, +o_ee, _} = ro
  +l_e1 = nl_a
  +l_e2 = U32.add(nl_a, 1)
  +l_e3 = U32.add(nl_a, 2)
  +l_e4 = U32.add(nl_a, 3)
  +l_e5 = U32.add(nl_a, 4)
  +l_e6 = U32.add(nl_a, 5)
  +l_e7 = U32.add(nl_a, 6)
  +l_e8 = U32.add(nl_a, 7)
  +l_e9 = U32.add(nl_a, 8)
  +l_e10 = U32.add(nl_a, 9)
  +l_e11 = U32.add(nl_a, 10)
  +l_e12 = U32.add(nl_a, 11)
  +l_e13 = U32.add(nl_a, 12)
  +l_unk = U32.add(nl_a, 13)
  +l_args_lp = U32.add(nl_a, 14)
  +l_args_len = U32.add(nl_a, 15)
  +l_args_le = U32.add(nl_a, 16)
  +l_args_b = U32.add(nl_a, 17)
  +l_args_con = U32.add(nl_a, 18)
  +l_args_done = U32.add(nl_a, 19)
  +l_open_go = U32.add(nl_a, 20)
  +l_open_m1 = U32.add(nl_a, 21)
  +l_open_m2 = U32.add(nl_a, 22)
  +l_open_m3 = U32.add(nl_a, 23)
  +l_open_m4 = U32.add(nl_a, 24)
  +l_open_mbad = U32.add(nl_a, 25)
  +l_open_sys = U32.add(nl_a, 26)
  +l_open_err = U32.add(nl_a, 27)
  +l_open_done = U32.add(nl_a, 28)
  +l_read_go = U32.add(nl_a, 29)
  +l_read_err = U32.add(nl_a, 30)
  +l_read_b = U32.add(nl_a, 31)
  +l_read_pack = U32.add(nl_a, 32)
  +l_sz_err = U32.add(nl_a, 33)
  +l_sz_pack = U32.add(nl_a, 34)
  +l_wr_go = U32.add(nl_a, 35)
  +l_wr_err = U32.add(nl_a, 36)
  +l_wr_pack = U32.add(nl_a, 37)
  +l_wr_bad = U32.add(nl_a, 38)
  +l_open_m5 = U32.add(nl_a, 39)
  +l_open_mode = U32.add(nl_a, 40)
  a_: Asm = Asm{r_a, U32.add(nl_a, 41)}
  _c0_a_ = ems(a_, [
    ILeaRip{8, ".bss", 144}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_e1},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 64}, ILea{1, 4, 24},
    ICallLbl{125}, ISt64{4, 32, 0},
    IMov32{7, 1}, IMovRR{True{}, 6, 0}, ILd64{2, 4, 24}, ICallSym{"b5k_os_write_fd"},
    IMov32{7, 1}, IMov32{6, 10}, ICallLbl{133},
    ILd64{7, 4, 32}, ICallSym{"b5k_os_free"},
    ILeaRip{0, ".bss", 92}, ILd32{0, 0, 0}, IShI{4, True{}, 0, 40},
    IMov64{8, 0, 16777216}, IAluRR{1, True{}, 0, 8}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_e1},
    ILeaRip{8, ".bss", 148}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_e2},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 64}, ILea{1, 4, 24},
    ICallLbl{125}, ISt64{4, 32, 0},
    IMov32{7, 2}, IMovRR{True{}, 6, 0}, ILd64{2, 4, 24}, ICallSym{"b5k_os_write_fd"},
    IMov32{7, 2}, IMov32{6, 10}, ICallLbl{133},
    ILd64{7, 4, 32}, ICallSym{"b5k_os_free"},
    ILeaRip{0, ".bss", 92}, ILd32{0, 0, 0}, IShI{4, True{}, 0, 40},
    IMov64{8, 0, 16777216}, IAluRR{1, True{}, 0, 8}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_e2},
    IMov32{9, 0},
    ILeaRip{8, ".bss", 152}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{4, l_e3},
    IMov32{9, 1},
    ILeaRip{8, ".bss", 156}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_e4},
    ILbl{l_e3},
    ISt64{4, 24, 9},
    ILeaRip{8, ".bss", 80}, ILd32{8, 8, 0}, IShI{4, True{}, 8, 40}
  ])
  _c1 = ems(_c0_a_, [
    IMov64{9, 0, 16777216}, IAluRR{1, True{}, 8, 9}, ISt64{4, 32, 8},
    ILeaRip{8, ".bss", 40}, ILd64{8, 8, 0}, ISt64{4, 40, 8},
    ILbl{l_args_lp},
    ILd64{8, 4, 40}, ITestRR{True{}, 8, 8}, IJcc{4, l_args_done},
    IAluRI{5, True{}, 8, 1}, ISt64{4, 40, 8},
    ILeaRip{9, ".bss", 48}, ILd64{9, 9, 0}, ILdIdx64{2, 9, 8, 3},
    IMov32{1, 0},
    ILbl{l_args_len},
    ILdIdx8{10, 2, 1}, ITestRR{False{}, 10, 10}, IJcc{4, l_args_le},
    IAluRI{0, True{}, 1, 1}, IJmp{l_args_len},
    ILbl{l_args_le},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12},
    ILd64{8, 4, 24}, ITestRR{False{}, 8, 8}, IJcc{5, l_args_b},
    ICallLbl{123}, IJmp{l_args_con},
    ILbl{l_args_b},
    ICallLbl{124},
    ILbl{l_args_con},
    ISt64{4, 48, 0},
    ILeaRip{8, ".bss", 84}, ILd32{15, 8, 0},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, IMovRR{True{}, 2, 0}, IMovRR{False{}, 1, 15},
    ICallLbl{120}, ISt64{4, 48, 0},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 32}, IMovRR{False{}, 1, 15},
    ICallLbl{120}, ISt64{4, 32, 0},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, IMov32{2, 1}, ICallLbl{101},
    ILd64{8, 4, 48}, IStIdx64{3, 0, 3, 8}
  ])
  _c2 = ems(_c1, [
    ILea{9, 0, 1}, ILd64{8, 4, 32}, IStIdx64{3, 9, 3, 8},
    IShI{4, True{}, 15, 40}, IMov64{8, 0, 33554432},
    IAluRR{1, True{}, 0, 15}, IAluRR{1, True{}, 0, 8}, ISt64{4, 32, 0},
    IJmp{l_args_lp},
    ILbl{l_args_done},
    ILd64{0, 4, 32}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_e4},
    ILeaRip{8, ".bss", 160}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_e5},
    ICallSym{"b5k_os_now_ms"}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_e5},
    ILeaRip{8, ".bss", 164}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_e6},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 64}, ILea{1, 4, 24},
    ICallLbl{125}, ISt64{4, 32, 0}, IJmp{l_open_go},
    ILbl{l_e6},
    ILeaRip{8, ".bss", 168}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_e7},
    ILeaRip{8, ".bss", 84}, ILd32{8, 8, 0},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 64}, ILea{1, 4, 24},
    ICallLbl{126}, ISt64{4, 32, 0},
    ILbl{l_open_go},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 72}, ILea{1, 4, 48},
    ICallLbl{125}, ISt64{4, 40, 0},
    IMovRR{True{}, 7, 0}, ILeaRip{6, ".rodata", o_mr}, ICallLbl{109},
    ITestRR{False{}, 0, 0}, IJcc{4, l_open_m1}, IMov32{15, 0}, IJmp{l_open_sys},
    ILbl{l_open_m1},
    ILd64{7, 4, 40}, ILeaRip{6, ".rodata", o_mrp}, ICallLbl{109}
  ])
  _c3 = ems(_c2, [
    ITestRR{False{}, 0, 0}, IJcc{4, l_open_m2}, IMov32{15, 2}, IJmp{l_open_sys},
    ILbl{l_open_m2},
    ILd64{7, 4, 40}, ILeaRip{6, ".rodata", o_mw}, ICallLbl{109},
    ITestRR{False{}, 0, 0}, IJcc{4, l_open_m3}, IMov32{15, 577}, IJmp{l_open_sys},
    ILbl{l_open_m3},
    ILd64{7, 4, 40}, ILeaRip{6, ".rodata", o_ma}, ICallLbl{109},
    ITestRR{False{}, 0, 0}, IJcc{4, l_open_m4}, IMov32{15, 1089}, IJmp{l_open_sys},
    ILbl{l_open_m4},
    ILd64{7, 4, 40}, ILeaRip{6, ".rodata", o_mx}, ICallLbl{109},
    ITestRR{False{}, 0, 0}, IJcc{4, l_open_m5}, IMov32{15, 193}, IJmp{l_open_sys},
    ILbl{l_open_m5},
    ILd64{7, 4, 40}, ILeaRip{6, ".rodata", o_mwx}, ICallLbl{109},
    ITestRR{False{}, 0, 0}, IJcc{4, l_open_mbad}, IMov32{15, 1073742401}, IJmp{l_open_sys},
    ILbl{l_open_mbad},
    IMov32{15, 4294967295},
    ILbl{l_open_sys},
    ILd64{7, 4, 40}, ICallSym{"b5k_os_free"},
    ILd64{7, 4, 32}, ITestRR{True{}, 7, 7}, IJcc{4, l_open_err},
    IAluRI{7, False{}, 15, 4294967295}, IJcc{4, l_open_err},
    IMov32{2, 420},
    ITestRI{15, 1073741824}, IJcc{4, l_open_mode},
    IMov32{2, 493}, IAluRI{4, False{}, 15, 65535},
    ILbl{l_open_mode},
    IMovRR{False{}, 6, 15}, ICallSym{"b5k_os_open"}, ISt64{4, 48, 0},
    ILd64{7, 4, 32}, ICallSym{"b5k_os_free"},
    ILd64{8, 4, 48}, ITestRR{True{}, 8, 8}, IJcc{8, l_open_done},
    IMov64{9, 0, 16777216}, IAluRR{1, True{}, 8, 9},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12},
    ILeaRip{2, ".bss", 108}, ILd32{2, 2, 0}, IMovRR{True{}, 1, 8},
    ICallLbl{121}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_open_err},
    ILd64{7, 4, 32}, ICallSym{"b5k_os_free"}
  ])
  _c4 = ems(_c3, [
    IMov32{2, 22}, IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12},
    ICallLbl{127}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_open_done},
    IMovRR{True{}, 2, 8}, IUnary{3, True{}, 2},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12},
    ICallLbl{127}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_e7},
    IMov32{15, 0},
    ILeaRip{8, ".bss", 172}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{4, l_read_go},
    IMov32{15, 1},
    ILeaRip{8, ".bss", 176}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{4, l_read_go},
    IMov32{15, 2},
    ILeaRip{8, ".bss", 180}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_e10},
    ILbl{l_read_go},
    ISt64{4, 24, 15},
    ILd64{7, 4, 72}, IAluRI{0, True{}, 7, 1}, ICallSym{"b5k_os_alloc"},
    ISt64{4, 32, 0},
    ILd64{7, 4, 64}, IMov64{8, 4294967295, 255}, IAluRR{4, True{}, 7, 8},
    IMovRR{True{}, 6, 0}, ILd64{2, 4, 72},
    ILd64{8, 4, 24}, IAluRI{7, False{}, 8, 1}, ISetCC{4, 1},
    ICallSym{"b5k_os_read_fd"}, ISt64{4, 40, 0},
    ITestRR{True{}, 0, 0}, IJcc{8, l_read_err},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 32}, IMovRR{True{}, 1, 0},
    ILd64{8, 4, 24}, IAluRI{7, False{}, 8, 2}, IJcc{4, l_read_b},
    ICallLbl{123}, IJmp{l_read_pack}
  ])
  _c5 = ems(_c4, [
    ILbl{l_read_b},
    ICallLbl{124},
    ILbl{l_read_pack},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12},
    ILeaRip{2, ".bss", 108}, ILd32{2, 2, 0}, IMovRR{True{}, 1, 0},
    ICallLbl{121}, ISt64{4, 48, 0},
    ILd64{7, 4, 32}, ICallSym{"b5k_os_free"},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 64}, ILd64{1, 4, 48},
    ICallLbl{122}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_read_err},
    ILd64{7, 4, 32}, ICallSym{"b5k_os_free"},
    ILd64{2, 4, 40}, IUnary{3, True{}, 2},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ICallLbl{127},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 64}, IMovRR{True{}, 1, 0},
    ICallLbl{122}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_e10},
    ILeaRip{8, ".bss", 184}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_e11},
    ILd64{7, 4, 64}, IMov64{8, 4294967295, 255}, IAluRR{4, True{}, 7, 8},
    ICallSym{"b5k_os_fsize"},
    ITestRR{True{}, 0, 0}, IJcc{8, l_sz_err},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12},
    ILeaRip{2, ".bss", 108}, ILd32{2, 2, 0}, IMovRR{True{}, 1, 0},
    ICallLbl{121}, IJmp{l_sz_pack},
    ILbl{l_sz_err},
    IMovRR{True{}, 2, 0}, IUnary{3, True{}, 2}
  ])
  _c6 = ems(_c5, [
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ICallLbl{127},
    ILbl{l_sz_pack},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 64}, IMovRR{True{}, 1, 0},
    ICallLbl{122}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_e11},
    ILeaRip{8, ".bss", 188}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_e12},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 72}, ILea{1, 4, 24},
    ICallLbl{125}, ISt64{4, 32, 0}, IJmp{l_wr_go},
    ILbl{l_e12},
    ILeaRip{8, ".bss", 192}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_e13},
    ILeaRip{8, ".bss", 84}, ILd32{8, 8, 0},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 72}, ILea{1, 4, 24},
    ICallLbl{126}, ISt64{4, 32, 0},
    ITestRR{True{}, 0, 0}, IJcc{4, l_wr_bad},
    ILbl{l_wr_go},
    ILd64{7, 4, 64}, IMov64{8, 4294967295, 255}, IAluRR{4, True{}, 7, 8},
    ILd64{6, 4, 32}, ILd64{2, 4, 24},
    ICallSym{"b5k_os_write_fd"}, ISt64{4, 40, 0},
    ILd64{7, 4, 32}, ICallSym{"b5k_os_free"},
    ILd64{8, 4, 40}, ITestRR{True{}, 8, 8}, IJcc{8, l_wr_err},
    ILeaRip{1, ".bss", 92}, ILd32{1, 1, 0}, IShI{4, True{}, 1, 40},
    IMov64{8, 0, 16777216}, IAluRR{1, True{}, 1, 8},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12},
    ILeaRip{2, ".bss", 108}, ILd32{2, 2, 0},
    ICallLbl{121}, IJmp{l_wr_pack}
  ])
  ems(_c6, [
    ILbl{l_wr_bad},
    IMov32{2, 22}, IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ICallLbl{127}, IJmp{l_wr_pack},
    ILbl{l_wr_err},
    IMovRR{True{}, 2, 8}, IUnary{3, True{}, 2},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ICallLbl{127},
    ILbl{l_wr_pack},
    IMovRR{True{}, 7, 3}, IMovRR{True{}, 6, 12}, ILd64{2, 4, 64}, IMovRR{True{}, 1, 0},
    ICallLbl{122}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_e13},
    ILeaRip{8, ".bss", 196}, ILd32{8, 8, 0}, IAluRR{7, False{}, 14, 8}, IJcc{5, l_unk},
    ILd64{7, 4, 64}, IMov64{8, 4294967295, 255}, IAluRR{4, True{}, 7, 8},
    ICallSym{"b5k_os_close"},
    ILeaRip{0, ".bss", 92}, ILd32{0, 0, 0}, IShI{4, True{}, 0, 40},
    IMov64{8, 0, 16777216}, IAluRR{1, True{}, 0, 8}, ISt64{4, 8, 0}, IJmp{l_loop},
    ILbl{l_unk},
    ILeaRip{7, ".rodata", o_ee},
    IJmpSym{"b5k_os_fail"}
  ])

# 15. p111_rt_main(edi=argc, rsi=argv, rdx=program) -> eax=exit_code
def emit_rt_main(a: Asm, +ro: RoData) -> Asm:
  Asm{r_a, +nl_a} = a
  RoData{_, co, eo, +o_exit, +o_prts, +o_mrts, +o_drts, _, _, _, _, _, _, _, _, _, _, _,
    _, +o_eh, _, +o_ex, _, _} = ro
  +l_arg_lp = nl_a
  +l_arg_lit = U32.add(nl_a, 1)
  +l_arg_chk = U32.add(nl_a, 2)
  +l_arg_m = U32.add(nl_a, 3)
  +l_arg_keep = U32.add(nl_a, 4)
  +l_arg_nxt = U32.add(nl_a, 5)
  +l_arg_done = U32.add(nl_a, 6)
  +l_oom = U32.add(nl_a, 7)
  +l_st_lp = U32.add(nl_a, 8)
  +l_st_done = U32.add(nl_a, 9)
  +l_io = U32.add(nl_a, 10)
  +l_loop = U32.add(nl_a, 11)
  +l_cap_lp = U32.add(nl_a, 12)
  +l_cap_done = U32.add(nl_a, 13)
  +l_cap_nofree = U32.add(nl_a, 14)
  +l_not_emit = U32.add(nl_a, 15)
  +l_not_halt = U32.add(nl_a, 16)
  +l_not_exit = U32.add(nl_a, 17)
  +l_exit_ctr = U32.add(nl_a, 18)
  +l_exit_go = U32.add(nl_a, 19)
  +l_exit_bad = U32.add(nl_a, 20)
  +l_ret_0 = U32.add(nl_a, 21)
  +l_ret_code = U32.add(nl_a, 22)
  a_: Asm = Asm{r_a, U32.add(nl_a, 23)}
  _c0_a_ = ems(a_, [
    IGlb{"p111_rt_main", True{}},
    IPush{3},
    IPush{12},
    IPush{13},
    IPush{14},
    IPush{15},
    IAluRI{5, True{}, 4, 144},
    IMovRR{True{}, 13, 2},
    ILeaRip{8, ".bss", 0},
    ISt64{8, 0, 13},
    IMovRR{False{}, 14, 7},
    IMovRR{True{}, 15, 6},
    ILeaRip{8, ".bss", 48},
    ISt64{8, 0, 15},
    ITestRR{False{}, 14, 14},
    ISetCC{7, 3},
    IMov32{12, 0},
    IMov32{8, 1},
    ISt64{4, 16, 8},
    ILbl{l_arg_lp},
    ILd64{8, 4, 16},
    IAluRR{7, False{}, 8, 14},
    IJcc{3, l_arg_done},
    ILdIdx64{7, 15, 8, 3},
    ILeaRip{6, ".rodata", o_drts}
  ])
  _c1 = ems(_c0_a_, [
    ICallLbl{109},
    ITestRR{False{}, 0, 0},
    IJcc{4, l_arg_chk},
    ILd64{8, 4, 16},
    IAluRI{0, True{}, 8, 1},
    ILbl{l_arg_lit},
    IAluRR{7, False{}, 8, 14},
    IJcc{3, l_arg_done},
    ILdIdx64{9, 15, 8, 3},
    IStIdx64{15, 3, 3, 9},
    IAluRI{0, True{}, 3, 1},
    IAluRI{0, True{}, 8, 1},
    IJmp{l_arg_lit},
    ILbl{l_arg_chk},
    ILd64{8, 4, 16},
    ILdIdx64{7, 15, 8, 3},
    ILeaRip{6, ".rodata", o_prts},
    ICallLbl{109},
    ITestRR{False{}, 0, 0},
    IJcc{4, l_arg_m},
    IMov32{12, 1},
    IJmp{l_arg_nxt},
    ILbl{l_arg_m},
    ILd64{8, 4, 16},
    ILdIdx64{7, 15, 8, 3}
  ])
  a1 = ems(_c1, [
    ILeaRip{6, ".rodata", o_mrts},
    ICallLbl{109},
    ITestRR{False{}, 0, 0},
    IJcc{4, l_arg_keep},
    IMov32{12, 0},
    IJmp{l_arg_nxt},
    ILbl{l_arg_keep},
    ITestRR{False{}, 12, 12},
    IJcc{5, l_arg_nxt},
    ILd64{8, 4, 16},
    ILdIdx64{9, 15, 8, 3},
    IStIdx64{15, 3, 3, 9},
    IAluRI{0, True{}, 3, 1},
    ILbl{l_arg_nxt},
    ILd64{8, 4, 16},
    IAluRI{0, True{}, 8, 1},
    ISt64{4, 16, 8},
    IJmp{l_arg_lp},
    ILbl{l_arg_done},
    ILeaRip{8, ".bss", 40},
    ISt64{8, 0, 3}
  ])
  # Bind 18 core CIDs (bss+64..135), 14 effect CIDs (bss+144..199), and Exit (bss+56)
  a2 = emit_bind_cids(a1, co, 64)
  a3 = emit_bind_cids(a2, eo, 144)
  _c0_a3 = ems(a3, [
    IMovRR{True{}, 7, 13},
    ILeaRip{6, ".rodata", o_exit},
    ICallLbl{134},
    ILeaRip{8, ".bss", 56},
    ISt32{8, 0, 0},
    IMov32{7, 1610612736},
    ICallSym{"b5k_os_mmap"},
    ITestRR{True{}, 0, 0},
    IJcc{4, l_oom},
    IMovRR{True{}, 3, 0},
    ILeaRip{12, ".bss", 256},
    ILeaRip{8, ".bss", 8},
    ISt64{8, 0, 3},
    ILd64{9, 13, 64},
    IMovRR{True{}, 10, 9},
    IAluRI{0, True{}, 10, 127},
    IAluRI{4, True{}, 10, 4294967168},
    IMov32{11, 51413504},
    IAluRR{0, True{}, 10, 11},
    ILeaRip{8, ".bss", 16},
    ISt64{8, 0, 10},
    IMov32{11, 201326592},
    ISt64{8, 8, 11},
    ISt64{8, 16, 10},
    ILd64{10, 13, 152}
  ])
  _c1 = ems(_c0_a3, [
    IMov32{11, 0},
    IMov32{14, 51413504},
    ILbl{l_st_lp},
    IAluRR{7, True{}, 11, 9},
    IJcc{3, l_st_done},
    ILdIdx64{15, 10, 11, 3},
    IMovRR{True{}, 8, 14},
    IAluRR{0, True{}, 8, 11},
    IStIdx64{3, 8, 3, 15},
    IAluRI{0, True{}, 11, 1},
    IJmp{l_st_lp},
    ILbl{l_st_done},
    ILeaRip{7, ".bss", 1024},
    ISt64{7, 0, 3},
    ISt64{7, 8, 12},
    ILeaRip{8, ".bss", 4096},
    IMov32{9, 0},
    ISt64{8, 0, 9},
    IAluRI{0, True{}, 8, 8},
    ISt64{7, 16, 8},
    IMov32{9, 1},
    ISt32{7, 24, 9},
    ILd64{8, 13, 32},
    ILd64{9, 13, 96},
    ILdIdx64{0, 9, 8, 3}
  ])
  _c2 = ems(_c1, [
    ICallReg{0},
    ILd64{8, 13, 40},
    ITestRR{True{}, 8, 8},
    IJcc{4, l_io},
    IMovRR{True{}, 7, 3},
    IMov32{6, 0},
    ILeaRip{2, ".bss", 1064},
    IMov32{1, 0},
    ICallLbl{131},
    IMov32{7, 1},
    IMov32{6, 10},
    ICallLbl{133},
    IJmp{l_ret_0},
    ILbl{l_io},
    ILeaRip{8, ".bss", 1064},
    ILd64{9, 8, 0},
    ISt64{4, 0, 9},
    ILd64{9, 13, 16},
    IShI{4, True{}, 9, 40},
    IMov64{8, 0, 50331648},
    IAluRR{1, True{}, 9, 8},
    ISt64{4, 8, 9},
    ILbl{l_loop},
    ILd64{14, 4, 0},
    IMovRR{True{}, 15, 14}
  ])
  _c3 = ems(_c2, [
    IShI{5, True{}, 15, 40},
    IAluRI{4, False{}, 15, 65535},
    ILd64{8, 13, 16},
    IAluRR{7, True{}, 15, 8},
    IJcc{3, l_ret_0},
    ILd64{8, 13, 104},
    ILdIdx8{9, 8, 15},
    IAluRI{5, False{}, 9, 1},
    ITestRR{False{}, 9, 9},
    IJcc{4, l_cap_done},
    ISt64{4, 16, 9},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 14},
    ICallLbl{105},
    ILd64{9, 4, 16},
    ILeaRip{10, ".bss", 1064},
    IMov32{11, 0},
    ILbl{l_cap_lp},
    IAluRR{7, False{}, 11, 9},
    IJcc{3, l_cap_nofree},
    IMovRR{True{}, 8, 0},
    IAluRR{0, True{}, 8, 11},
    ILdIdx64{1, 3, 8, 3},
    IStIdx64{10, 11, 3, 1},
    IAluRI{0, False{}, 11, 1}
  ])
  _c4 = ems(_c3, [
    IJmp{l_cap_lp},
    ILbl{l_cap_nofree},
    ITestRR{True{}, 14, 14},
    IJcc{8, l_cap_done},
    ISt64{4, 24, 0},
    IMovRR{False{}, 7, 9},
    ICallLbl{100},
    IMovRR{False{}, 2, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{1, 4, 24},
    ICallLbl{102},
    ILd64{9, 4, 16},
    ILbl{l_cap_done},
    ILeaRip{10, ".bss", 1064},
    ILd64{8, 4, 8},
    IStIdx64{10, 9, 3, 8},
    ILeaRip{7, ".bss", 1024},
    ILd64{8, 7, 16},
    IMov32{9, 0},
    ISt64{8, 0, 9},
    IAluRI{0, True{}, 8, 8},
    ISt64{7, 16, 8},
    ILd64{9, 13, 96},
    ILdIdx64{0, 9, 15, 3}
  ])
  _c5 = ems(_c4, [
    ICallReg{0},
    ILeaRip{8, ".bss", 1064},
    ILd64{15, 8, 0},
    IMovRR{True{}, 14, 15},
    IShI{5, True{}, 14, 40},
    IAluRI{4, False{}, 14, 65535},
    ILeaRip{8, ".bss", 112},
    ILd32{8, 8, 0},
    IAluRR{7, False{}, 14, 8},
    IJcc{5, l_not_emit},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    IMovRR{True{}, 2, 15},
    ICallLbl{107},
    IJmp{l_ret_0},
    ILbl{l_not_emit},
    ILeaRip{8, ".bss", 116},
    ILd32{8, 8, 0},
    IAluRR{7, False{}, 14, 8},
    IJcc{5, l_not_halt},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 15},
    ICallLbl{105},
    ILdIdx64{8, 3, 0, 3},
    ISt64{4, 16, 8}
  ])
  _c6 = ems(_c5, [
    ILea{9, 0, 1},
    ILdIdx64{2, 3, 9, 3},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILea{1, 4, 24},
    ICallLbl{125},
    ISt64{4, 32, 0},
    IMov32{7, 2},
    IMovRR{True{}, 6, 0},
    ILd64{2, 4, 24},
    ICallSym{"b5k_os_write_fd"},
    IMov32{7, 2},
    IMov32{6, 10},
    ICallLbl{133},
    ILd64{7, 4, 32},
    ICallSym{"b5k_os_free"},
    ILd64{0, 4, 16},
    IJmp{l_exit_go},
    ILbl{l_not_halt},
    ILeaRip{8, ".bss", 56},
    ILd32{8, 8, 0},
    IAluRR{7, False{}, 14, 8},
    IJcc{5, l_not_exit},
    IMovRR{True{}, 8, 15},
    IShI{5, True{}, 8, 56}
  ])
  _c7 = ems(_c6, [
    IAluRI{4, False{}, 8, 127},
    IAluRI{7, False{}, 8, 1},
    IJcc{5, l_exit_ctr},
    IMovRR{True{}, 0, 15},
    IMov64{8, 4294967295, 255},
    IAluRR{4, True{}, 0, 8},
    IJmp{l_exit_go},
    ILbl{l_exit_ctr},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 15},
    ICallLbl{105},
    ILdIdx64{0, 3, 0, 3},
    ILbl{l_exit_go},
    IAluRI{7, True{}, 0, 255},
    IJcc{7, l_exit_bad},
    IJmp{l_ret_code},
    ILbl{l_exit_bad},
    ILeaRip{7, ".rodata", o_ex},
    IJmpSym{"b5k_os_fail"},
    ILbl{l_not_exit},
    ILd64{8, 13, 128},
    ILdIdx8{9, 8, 14},
    ISt64{4, 16, 9},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12}
  ])
  a4 = ems(_c7, [
    IMovRR{True{}, 2, 15},
    IMovRR{False{}, 1, 9},
    ILea{8, 4, 64},
    ICallLbl{108},
    ISt64{4, 24, 0},
    ILd64{7, 4, 16},
    ICallLbl{100},
    IMovRR{False{}, 2, 0},
    IMovRR{True{}, 7, 3},
    IMovRR{True{}, 6, 12},
    ILd64{1, 4, 24},
    ICallLbl{102},
    ILd64{9, 4, 16},
    IAluRI{5, True{}, 9, 1},
    ILea{8, 4, 64},
    ILdIdx64{8, 8, 9, 3},
    ISt64{4, 0, 8}
  ])
  a5 = emit_io_eff_dispatch(a4, ro, l_loop)
  ems(a5, [
    ILbl{l_oom},
    ILeaRip{7, ".rodata", o_eh},
    IJmpSym{"b5k_os_fail"},
    ILbl{l_ret_0},
    IMov32{0, 0},
    ILbl{l_ret_code},
    IAluRI{0, True{}, 4, 144},
    IPop{15},
    IPop{14},
    IPop{13},
    IPop{12},
    IPop{3},
    IRet{}
  ])

# --- 9b. Zero-C Direct Linux x86-64 Syscall + x87 Runtime (--zero-c) ---

type ZcRo is Data:
  ZcRo{buf: Buf, o_pfx: U32, o_rterr: U32, o_e2: U32, o_e5: U32, o_e9: U32,
    o_e12: U32, o_e13: U32, o_e17: U32, o_e21: U32, o_e22: U32, o_e75: U32,
    o_edef: U32, o_bth: U32, o_th: U32, o_theq: U32, o_fork: U32}

def build_zc_ro(+b0: Buf) -> ZcRo:
  +o_pfx = b_len(b0)
  +b1 = b_cstr(b0, "bend: ")
  +o_rterr = b_len(b1)
  +b2 = b_cstr(b1, "runtime error")
  +o_e2 = b_len(b2)
  +b3 = b_cstr(b2, "No such file or directory")
  +o_e5 = b_len(b3)
  +b4 = b_cstr(b3, "Input/output error")
  +o_e9 = b_len(b4)
  +b5 = b_cstr(b4, "Bad file descriptor")
  +o_e12 = b_len(b5)
  +b6 = b_cstr(b5, "Cannot allocate memory")
  +o_e13 = b_len(b6)
  +b7 = b_cstr(b6, "Permission denied")
  +o_e17 = b_len(b7)
  +b8 = b_cstr(b7, "File exists")
  +o_e21 = b_len(b8)
  +b9 = b_cstr(b8, "Is a directory")
  +o_e22 = b_len(b9)
  +b10 = b_cstr(b9, "Invalid argument")
  +o_e75 = b_len(b10)
  +b11 = b_cstr(b10, "Value too large")
  +o_edef = b_len(b11)
  +b12 = b_cstr(b11, "OS error")
  +o_bth = b_len(b12)
  +b13 = b_cstr(b12, "BEND_THREADS=")
  +o_th = b_len(b13)
  +b14 = b_cstr(b13, "--threads")
  +o_theq = b_len(b14)
  +b15 = b_cstr(b14, "--threads=")
  +o_fork = b_len(b15)
  b16 = b_cstr(b15, "__b5k_fork__")
  ZcRo{b16, o_pfx, o_rterr, o_e2, o_e5, o_e9, o_e12, o_e13, o_e17, o_e21, o_e22,
    o_e75, o_edef, o_bth, o_th, o_theq, o_fork}

# _start: Linux x86-64 ELF entry point (0 libc, 0 crt1.o)
def emit_zc_start(a: Asm) -> Asm:
  ems(a, [
    IGlb{"_start", True{}},
    IMov32{5, 0},
    ILd64{7, 4, 0},
    ILea{6, 4, 8},
    IMovRR{True{}, 2, 7},
    IAluRI{0, True{}, 2, 1},
    IShI{4, True{}, 2, 3},
    IAluRR{0, True{}, 2, 6},
    IAluRI{4, True{}, 4, 4294967280},
    IMovRR{True{}, 12, 7},
    IMovRR{True{}, 13, 6},
    ICallSym{"b5k_par_init"},
    IMovRR{True{}, 7, 12},
    IMovRR{True{}, 6, 13},
    ICallSym{"main"},
    IMovRR{False{}, 7, 0},
    IMov32{0, 231},
    IRaw{2, 1295}
  ])

# b5k_os_mmap, b5k_os_alloc, b5k_os_free via SYS_mmap(9) / SYS_munmap(11)
def emit_zc_mem(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_mok = nl_a
  +l_afail = U32.add(nl_a, 1)
  +l_fret = U32.add(nl_a, 2)
  a_: Asm = Asm{r_a, U32.add(nl_a, 3)}
  c0 = ems(a_, [
    IGlb{"b5k_os_mmap", True{}},
    IMovRR{True{}, 6, 7},
    IMov32{7, 0},
    IMov32{2, 3},
    IMov32{10, 16418},
    IMov64{8, 4294967295, 4294967295},
    IMov32{9, 0},
    IMov32{0, 9},
    IRaw{2, 1295},
    IAluRI{7, True{}, 0, 4294963201},
    IJcc{2, l_mok},
    IMov32{0, 0},
    ILbl{l_mok},
    IRet{},
    IGlb{"b5k_os_alloc", True{}},
    IAluRI{0, True{}, 7, 16},
    IMovRR{True{}, 6, 7},
    IMov32{7, 0},
    IMov32{2, 3},
    IMov32{10, 34},
    IMov64{8, 4294967295, 4294967295},
    IMov32{9, 0},
    IMov32{0, 9},
    IRaw{2, 1295}
  ])
  ems(c0, [
    IAluRI{7, True{}, 0, 4294963201},
    IJcc{3, l_afail},
    ISt64{0, 0, 6},
    IAluRI{0, True{}, 0, 16},
    IRet{},
    ILbl{l_afail},
    IMov32{0, 0},
    IRet{},
    IGlb{"b5k_os_free", True{}},
    ITestRR{True{}, 7, 7},
    IJcc{4, l_fret},
    IAluRI{5, True{}, 7, 16},
    ILd64{6, 7, 0},
    IMov32{0, 11},
    IRaw{2, 1295},
    ILbl{l_fret},
    IRet{}
  ])

# b5k_os_write_fd, b5k_os_open, b5k_os_read_fd, b5k_os_fsize, b5k_os_close
def emit_zc_io(a: Asm, o_fork: U32) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_wlp = nl_a
  +l_wtr = U32.add(nl_a, 1)
  +l_weio = U32.add(nl_a, 2)
  +l_wdn = U32.add(nl_a, 3)
  +l_wrt = U32.add(nl_a, 4)
  +l_otr = U32.add(nl_a, 5)
  +l_rlp = U32.add(nl_a, 6)
  +l_rtr = U32.add(nl_a, 7)
  +l_rgo = U32.add(nl_a, 8)
  +l_rer = U32.add(nl_a, 9)
  +l_rdn = U32.add(nl_a, 10)
  +l_rrt = U32.add(nl_a, 11)
  +l_fsr = U32.add(nl_a, 12)
  +l_oret = U32.add(nl_a, 13)
  +l_fork = U32.add(nl_a, 14)
  +l_fk_ch = U32.add(nl_a, 15)
  +l_fk_err = U32.add(nl_a, 16)
  +l_fk_ret = U32.add(nl_a, 17)
  +l_fs_p = U32.add(nl_a, 18)
  +l_fs_norm = U32.add(nl_a, 19)
  +l_cl_norm = U32.add(nl_a, 20)
  +l_cl_done = U32.add(nl_a, 21)
  +l_cl_w = U32.add(nl_a, 22)
  a_: Asm = Asm{r_a, U32.add(nl_a, 23)}
  c0 = ems(a_, [
    IGlb{"b5k_os_write_fd", True{}},
    IAluRI{4, False{}, 7, 65535},
    IMovRR{True{}, 8, 6},
    IMovRR{True{}, 9, 2},
    IMov32{10, 0},
    ILbl{l_wlp},
    IAluRR{7, True{}, 10, 9},
    IJcc{3, l_wdn},
    ILbl{l_wtr},
    IMovRR{True{}, 6, 8},
    IAluRR{0, True{}, 6, 10},
    IMovRR{True{}, 2, 9},
    IAluRR{5, True{}, 2, 10},
    IMov32{0, 1},
    IRaw{2, 1295},
    IAluRI{7, True{}, 0, 4294967292},
    IJcc{4, l_wtr},
    ITestRR{True{}, 0, 0},
    IJcc{8, l_wrt},
    IJcc{4, l_weio},
    IAluRR{0, True{}, 10, 0},
    IJmp{l_wlp},
    ILbl{l_weio},
    IMov64{0, 4294967291, 4294967295},
    IRet{}
  ])
  c1 = ems(c0, [
    ILbl{l_wdn},
    IMovRR{True{}, 0, 10},
    ILbl{l_wrt},
    IRet{},
    IGlb{"b5k_os_open", True{}},
    IMovRR{True{}, 8, 7},
    IMovRR{False{}, 9, 6},
    IMovRR{False{}, 10, 2},
    ILeaRip{6, ".rodata", o_fork},
    ICallLbl{109},
    ITestRR{False{}, 0, 0},
    IJcc{5, l_fork},
    IMovRR{True{}, 7, 8},
    IMovRR{False{}, 6, 9},
    IMovRR{False{}, 2, 10},
    IMovRR{False{}, 10, 2},
    IMovRR{False{}, 2, 6},
    IMovRR{True{}, 6, 7},
    IMov64{7, 4294967196, 4294967295},
    ILbl{l_otr},
    IMov32{0, 257},
    IRaw{2, 1295},
    IAluRI{7, True{}, 0, 4294967292},
    IJcc{4, l_otr},
    ITestRR{True{}, 0, 0},
    IJcc{8, l_oret},
    IAluRI{7, False{}, 10, 493},
    IJcc{5, l_oret},
    IMovRR{True{}, 8, 0},
    IMovRR{True{}, 7, 8},
    IMov32{6, 493},
    IMov32{0, 91},
    IRaw{2, 1295},
    IMovRR{True{}, 0, 8},
    ILbl{l_oret},
    IRet{},
    ILbl{l_fork},
    IAluRI{5, True{}, 4, 16},
    IMovRR{True{}, 7, 4},
    IMov32{0, 22},
    IRaw{2, 1295},
    ITestRR{True{}, 0, 0},
    IJcc{8, l_fk_ret},
    IMov32{0, 57},
    IRaw{2, 1295},
    ITestRR{True{}, 0, 0},
    IJcc{8, l_fk_err},
    IJcc{4, l_fk_ch},
    IMovRR{True{}, 8, 0},
    ILd32{7, 4, 4},
    IMov32{0, 3},
    IRaw{2, 1295},
    ILd32{0, 4, 0},
    IMovRR{False{}, 9, 0},
    IAluRI{4, False{}, 9, 63},
    ILeaRip{10, ".bss", 26688},
    IStIdx32{10, 9, 2, 8},
    IAluRI{1, False{}, 0, 536870912},
    IAluRI{0, True{}, 4, 16},
    IRet{},
    ILbl{l_fk_ch},
    ILd32{7, 4, 0},
    IMov32{0, 3},
    IRaw{2, 1295},
    ILd32{0, 4, 4},
    IAluRI{1, False{}, 0, 1073741824},
    IAluRI{0, True{}, 4, 16},
    IRet{},
    ILbl{l_fk_err},
    IMovRR{True{}, 8, 0},
    ILd32{7, 4, 0},
    IMov32{0, 3},
    IRaw{2, 1295},
    ILd32{7, 4, 4},
    IMov32{0, 3},
    IRaw{2, 1295},
    IMovRR{True{}, 0, 8},
    ILbl{l_fk_ret},
    IAluRI{0, True{}, 4, 16},
    IRet{},
    IGlb{"b5k_os_read_fd", True{}},
    IPush{3},
    IAluRI{4, False{}, 7, 65535},
    IMovRR{True{}, 8, 6},
    IMovRR{True{}, 9, 2},
    IMovRR{False{}, 3, 1},
    IMov32{10, 0},
    ILbl{l_rlp},
    IAluRR{7, True{}, 10, 9},
    IJcc{3, l_rdn}
  ])
  c2 = ems(c1, [
    ILbl{l_rtr},
    IMovRR{True{}, 6, 8},
    IAluRR{0, True{}, 6, 10},
    IMovRR{True{}, 2, 9},
    IAluRR{5, True{}, 2, 10},
    ITestRR{False{}, 3, 3},
    IJcc{4, l_rgo},
    IMov32{2, 1},
    ILbl{l_rgo},
    IMov32{0, 0},
    IRaw{2, 1295},
    IAluRI{7, True{}, 0, 4294967292},
    IJcc{4, l_rtr},
    ITestRR{True{}, 0, 0},
    IJcc{8, l_rer},
    IJcc{4, l_rdn},
    IAluRR{0, True{}, 10, 0},
    ITestRR{False{}, 3, 3},
    IJcc{4, l_rlp},
    ILea{11, 10, 4294967295},
    ILdIdx8{0, 8, 11},
    IAluRI{7, False{}, 0, 10},
    IJcc{4, l_rdn},
    IJmp{l_rlp}
  ])
  ems(c2, [
    ILbl{l_rer},
    ITestRR{True{}, 10, 10},
    IJcc{4, l_rrt},
    ILbl{l_rdn},
    IMovRR{True{}, 0, 10},
    ILbl{l_rrt},
    IPop{3},
    IRet{},
    IGlb{"b5k_os_fsize", True{}},
    ITestRI{7, 1073741824},
    IJcc{4, l_fs_p},
    IMov32{0, 0},
    IRet{},
    ILbl{l_fs_p},
    ITestRI{7, 536870912},
    IJcc{4, l_fs_norm},
    IMov32{0, 1},
    IRet{},
    ILbl{l_fs_norm},
    IAluRI{5, True{}, 4, 160},
    IMovRR{True{}, 6, 4},
    IMov32{0, 5},
    IRaw{2, 1295},
    ITestRR{True{}, 0, 0},
    IJcc{8, l_fsr},
    ILd64{0, 4, 48},
    IMov32{8, 4294967295},
    IAluRR{7, True{}, 0, 8},
    IJcc{6, l_fsr},
    IMov64{0, 4294967221, 4294967295},
    ILbl{l_fsr},
    IAluRI{0, True{}, 4, 160},
    IRet{},
    IGlb{"b5k_os_close", True{}},
    ITestRI{7, 536870912},
    IJcc{4, l_cl_norm},
    IAluRI{4, False{}, 7, 65535},
    IMovRR{False{}, 8, 7},
    IMov32{0, 3},
    IRaw{2, 1295},
    IAluRI{4, False{}, 8, 63},
    ILeaRip{9, ".bss", 26688},
    ILdIdx32{7, 9, 8, 2},
    IMov32{10, 0},
    IStIdx32{9, 8, 2, 10},
    ITestRR{False{}, 7, 7},
    IJcc{4, l_cl_done},
    IAluRI{5, True{}, 4, 16},
    ILbl{l_cl_w},
    IMovRR{True{}, 6, 4},
    IMov32{2, 0},
    IMov32{10, 0},
    IMov32{0, 61},
    IRaw{2, 1295},
    IAluRI{7, True{}, 0, 4294967292},
    IJcc{4, l_cl_w},
    IAluRI{0, True{}, 4, 16},
    ILbl{l_cl_done},
    IMov32{0, 0},
    IRet{},
    ILbl{l_cl_norm},
    IAluRI{4, False{}, 7, 65535},
    IMov32{0, 3},
    IRaw{2, 1295},
    IRet{}
  ])

# b5k_os_now_ms, b5k_os_exit, b5k_os_fail, b5k_os_strerror
def emit_zc_misc(a: Asm, zro: ZcRo) -> Asm:
  Asm{r_a, +nl_a} = a
  ZcRo{_, +o_pfx, +o_rterr, +o_e2, +o_e5, +o_e9, +o_e12, +o_e13, +o_e17, +o_e21, +o_e22,
    +o_e75, +o_edef, _, _, _, _} = zro
  +l_fhas = nl_a
  +l_s5 = U32.add(nl_a, 1)
  +l_s9 = U32.add(nl_a, 2)
  +l_s12 = U32.add(nl_a, 3)
  +l_s13 = U32.add(nl_a, 4)
  +l_s17 = U32.add(nl_a, 5)
  +l_s21 = U32.add(nl_a, 6)
  +l_s22 = U32.add(nl_a, 7)
  +l_s75 = U32.add(nl_a, 8)
  +l_sdef = U32.add(nl_a, 9)
  a_: Asm = Asm{r_a, U32.add(nl_a, 10)}
  c0 = ems(a_, [
    IGlb{"b5k_os_now_ms", True{}},
    IAluRI{5, True{}, 4, 32},
    IMov32{7, 1},
    IMovRR{True{}, 6, 4},
    IMov32{0, 228},
    IRaw{2, 1295},
    ILd64{8, 4, 0},
    IMov32{9, 1000},
    IImulRR{True{}, 8, 9},
    ILd64{0, 4, 8},
    IMov32{2, 0},
    IMov32{9, 1000000},
    IUnary{6, True{}, 9},
    IAluRR{0, True{}, 0, 8},
    IAluRI{0, True{}, 4, 32},
    IRet{},
    IGlb{"b5k_os_exit", True{}},
    IMov32{0, 231},
    IRaw{2, 1295},
    IGlb{"b5k_os_fail", True{}},
    IPush{3},
    IMovRR{True{}, 3, 7},
    ITestRR{True{}, 3, 3},
    IJcc{5, l_fhas},
    ILeaRip{3, ".rodata", o_rterr}
  ])
  c1 = ems(c0, [
    ILbl{l_fhas},
    IMov32{7, 2},
    ILeaRip{6, ".rodata", o_pfx},
    IMov32{2, 6},
    ICallSym{"b5k_os_write_fd"},
    IMov32{7, 2},
    IMovRR{True{}, 6, 3},
    ICallLbl{132},
    IMov32{7, 2},
    IMov32{6, 10},
    ICallLbl{133},
    IMov32{7, 1},
    IMov32{0, 231},
    IRaw{2, 1295},
    IGlb{"b5k_os_strerror", True{}},
    IAluRI{7, False{}, 7, 2}, IJcc{5, l_s5}, ILeaRip{0, ".rodata", o_e2}, IRet{},
    ILbl{l_s5}, IAluRI{7, False{}, 7, 5}, IJcc{5, l_s9}, ILeaRip{0, ".rodata", o_e5}, IRet{},
    ILbl{l_s9}, IAluRI{7, False{}, 7, 9}, IJcc{5, l_s12}, ILeaRip{0, ".rodata", o_e9}, IRet{}
  ])
  ems(c1, [
    ILbl{l_s12}, IAluRI{7, False{}, 7, 12}, IJcc{5, l_s13}, ILeaRip{0, ".rodata", o_e12}, IRet{},
    ILbl{l_s13}, IAluRI{7, False{}, 7, 13}, IJcc{5, l_s17}, ILeaRip{0, ".rodata", o_e13}, IRet{},
    ILbl{l_s17}, IAluRI{7, False{}, 7, 17}, IJcc{5, l_s21}, ILeaRip{0, ".rodata", o_e17}, IRet{},
    ILbl{l_s21}, IAluRI{7, False{}, 7, 21}, IJcc{5, l_s22}, ILeaRip{0, ".rodata", o_e21}, IRet{},
    ILbl{l_s22}, IAluRI{7, False{}, 7, 22}, IJcc{5, l_s75}, ILeaRip{0, ".rodata", o_e22}, IRet{},
    ILbl{l_s75}, IAluRI{7, False{}, 7, 75}, IJcc{5, l_sdef}, ILeaRip{0, ".rodata", o_e75}, IRet{},
    ILbl{l_sdef}, ILeaRip{0, ".rodata", o_edef}, IRet{}
  ])

# b5k_os_f32_math(edi=op, esi=a, edx=b) -> eax=res (pure x87 80-bit FPU)
def emit_zc_f32_math(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_38 = nl_a
  +l_39 = U32.add(nl_a, 1)
  +l_40 = U32.add(nl_a, 2)
  +l_41 = U32.add(nl_a, 3)
  +l_42 = U32.add(nl_a, 4)
  +l_43 = U32.add(nl_a, 5)
  +l_44 = U32.add(nl_a, 6)
  +l_45 = U32.add(nl_a, 7)
  +l_46 = U32.add(nl_a, 8)
  +l_47 = U32.add(nl_a, 9)
  +l_48 = U32.add(nl_a, 10)
  +l_49 = U32.add(nl_a, 11)
  +l_50 = U32.add(nl_a, 12)
  +l_51 = U32.add(nl_a, 13)
  +l_52 = U32.add(nl_a, 14)
  +l_54 = U32.add(nl_a, 15)
  +l_55 = U32.add(nl_a, 16)
  +l_56 = U32.add(nl_a, 17)
  +l_def = U32.add(nl_a, 18)
  +l_done = U32.add(nl_a, 19)
  +l_exp2 = U32.add(nl_a, 20)
  +l_fmlp = U32.add(nl_a, 21)
  +l_p0 = U32.add(nl_a, 22)
  +l_p1 = U32.add(nl_a, 23)
  a_: Asm = Asm{r_a, U32.add(nl_a, 24)}
  c0 = ems(a_, [
    IGlb{"b5k_os_f32_math", True{}},
    IAluRI{5, True{}, 4, 32},
    ISt32{4, 0, 6},
    ISt32{4, 4, 2},
    IAluRI{7, False{}, 7, 37}, IJcc{5, l_38},
    IRaw{3, 2360537}, IRaw{2, 60121}, IRaw{2, 51678}, ICallLbl{l_exp2}, IJmp{l_done},
    ILbl{l_38}, IAluRI{7, False{}, 7, 38}, IJcc{5, l_39},
    IRaw{2, 60889}, IRaw{3, 2360537}, IRaw{2, 61913}, IJmp{l_done},
    ILbl{l_39}, IAluRI{7, False{}, 7, 39}, IJcc{5, l_40},
    IRaw{2, 59609}, IRaw{3, 2360537}, IRaw{2, 61913}, IJmp{l_done},
    ILbl{l_40}, IAluRI{7, False{}, 7, 40}, IJcc{5, l_41},
    IRaw{2, 60633}, IRaw{3, 2360537}, IRaw{2, 61913}, IJmp{l_done}
  ])
  c1 = ems(c0, [
    ILbl{l_41}, IAluRI{7, False{}, 7, 41}, IJcc{5, l_42},
    IRaw{3, 2360537}, IRaw{2, 65241}, IJmp{l_done},
    ILbl{l_42}, IAluRI{7, False{}, 7, 42}, IJcc{5, l_43},
    IRaw{3, 2360537}, IRaw{2, 65497}, IJmp{l_done},
    ILbl{l_43}, IAluRI{7, False{}, 7, 43}, IJcc{5, l_44},
    IRaw{3, 2360537}, IRaw{2, 62169}, IRaw{2, 55517}, IJmp{l_done},
    ILbl{l_44}, IAluRI{7, False{}, 7, 44}, IJcc{5, l_45},
    IRaw{3, 2360537}, IRaw{2, 49369}, IRaw{2, 51416}, IRaw{2, 59609},
    IRaw{2, 57822}, IRaw{2, 64217}, IRaw{2, 62425}, IJmp{l_done}
  ])
  c2 = ems(c1, [
    ILbl{l_45}, IAluRI{7, False{}, 7, 45}, IJcc{5, l_46},
    IRaw{3, 2360537}, IRaw{2, 49369}, IRaw{2, 51416}, IRaw{2, 59609},
    IRaw{2, 57822}, IRaw{2, 64217}, IRaw{2, 51673}, IRaw{2, 62425}, IJmp{l_done},
    ILbl{l_46}, IAluRI{7, False{}, 7, 46}, IJcc{5, l_47},
    IRaw{3, 2360537}, IRaw{2, 59609}, IRaw{2, 62425}, IJmp{l_done},
    ILbl{l_47}, IAluRI{7, False{}, 7, 47}, IJcc{5, l_48},
    IRaw{3, 2360537}, IRaw{2, 60121}, IRaw{2, 51678}, ICallLbl{l_exp2},
    IRaw{2, 49369}, IRaw{2, 59609}, IRaw{2, 61918}, IRaw{2, 59870},
    IRaw{2, 59609}, IRaw{2, 59609}, IRaw{2, 49630}, IRaw{2, 63966}, IJmp{l_done}
  ])
  c3 = ems(c2, [
    ILbl{l_48}, IAluRI{7, False{}, 7, 48}, IJcc{5, l_49},
    IRaw{3, 2360537}, IRaw{2, 60121}, IRaw{2, 51678}, ICallLbl{l_exp2},
    IRaw{2, 49369}, IRaw{2, 59609}, IRaw{2, 61918}, IRaw{2, 49630},
    IRaw{2, 59609}, IRaw{2, 59609}, IRaw{2, 49630}, IRaw{2, 63966}, IJmp{l_done},
    ILbl{l_49}, IAluRI{7, False{}, 7, 49}, IJcc{5, l_50},
    IRaw{3, 2360537}, IRaw{2, 49369}, IRaw{2, 49630}, IRaw{2, 60121}, IRaw{2, 51678},
    ICallLbl{l_exp2}, IRaw{2, 49369}, IRaw{2, 59609}, IRaw{2, 59870},
    IRaw{2, 51673}, IRaw{2, 59609}, IRaw{2, 49630}, IRaw{2, 63966}, IJmp{l_done}
  ])
  c4 = ems(c3, [
    ILbl{l_50}, IAluRI{7, False{}, 7, 50}, IJcc{5, l_51},
    IMov32{8, 1919}, ISt32{4, 8, 8}, IRaw{4, 136604889}, IRaw{3, 2360537},
    IRaw{2, 64729}, IMov32{8, 895}, ISt32{4, 8, 8}, IRaw{4, 136604889}, IJmp{l_done},
    ILbl{l_51}, IAluRI{7, False{}, 7, 51}, IJcc{5, l_52},
    IMov32{8, 2943}, ISt32{4, 8, 8}, IRaw{4, 136604889}, IRaw{3, 2360537},
    IRaw{2, 64729}, IMov32{8, 895}, ISt32{4, 8, 8}, IRaw{4, 136604889}, IJmp{l_done},
    ILbl{l_52}, IAluRI{7, False{}, 7, 52}, IJcc{5, l_54},
    IMov32{8, 3967}, ISt32{4, 8, 8}, IRaw{4, 136604889}, IRaw{3, 2360537},
    IRaw{2, 64729}, IMov32{8, 895}, ISt32{4, 8, 8}, IRaw{4, 136604889}, IJmp{l_done}
  ])
  c5 = ems(c4, [
    ILbl{l_54}, IAluRI{7, False{}, 7, 54}, IJcc{5, l_55},
    IMovRR{False{}, 8, 6}, IAluRI{4, False{}, 8, 2147483647},
    ITestRR{False{}, 8, 8}, IJcc{4, l_p0},
    IRaw{4, 69485785}, IRaw{3, 2360537}, IRaw{2, 61913}, ICallLbl{l_exp2}, IJmp{l_done},
    ILbl{l_p0},
    IMovRR{False{}, 8, 2}, IAluRI{4, False{}, 8, 2147483647},
    ITestRR{False{}, 8, 8}, IJcc{4, l_p1},
    IMov32{0, 0}, IAluRI{0, True{}, 4, 32}, IRet{},
    ILbl{l_p1},
    IMov32{0, 1065353216}, IAluRI{0, True{}, 4, 32}, IRet{},
    ILbl{l_55}, IAluRI{7, False{}, 7, 55}, IJcc{5, l_56},
    IRaw{3, 2360537}, IRaw{4, 69485785}, IRaw{2, 62425}, IJmp{l_done}
  ])
  ems(c5, [
    ILbl{l_56}, IAluRI{7, False{}, 7, 56}, IJcc{5, l_def},
    IRaw{4, 69485785}, IRaw{3, 2360537},
    ILbl{l_fmlp}, IRaw{2, 63705}, IRaw{2, 57567}, ITestRI{0, 1024}, IJcc{5, l_fmlp},
    IRaw{2, 55773}, IJmp{l_done},
    ILbl{l_def}, IMov32{0, 0}, IAluRI{0, True{}, 4, 32}, IRet{},
    ILbl{l_done},
    IRaw{3, 2366681}, ILd32{0, 4, 0}, IAluRI{0, True{}, 4, 32}, IRet{},
    ILbl{l_exp2},
    IRaw{2, 49369}, IRaw{2, 64729}, IRaw{2, 59868}, IRaw{2, 51673},
    IRaw{2, 61657}, IRaw{2, 59609}, IRaw{2, 49630}, IRaw{2, 64985}, IRaw{2, 55773}, IRet{}
  ])

# b5k_os_f32_fmt(edi=bits, rsi=out, edx=as_lit) -> eax=len
def emit_zc_f32_fmt(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_pos = nl_a
  +l_notinf = U32.add(nl_a, 1)
  +l_notz = U32.add(nl_a, 2)
  +l_zdone = U32.add(nl_a, 3)
  +l_up = U32.add(nl_a, 4)
  +l_dn = U32.add(nl_a, 5)
  +l_d9ok = U32.add(nl_a, 6)
  +l_plp = U32.add(nl_a, 7)
  +l_ncar = U32.add(nl_a, 8)
  +l_rtup = U32.add(nl_a, 9)
  +l_rtdn = U32.add(nl_a, 10)
  +l_rtst = U32.add(nl_a, 11)
  +l_fnd = U32.add(nl_a, 12)
  +l_stz = U32.add(nl_a, 13)
  +l_dig = U32.add(nl_a, 14)
  +l_sci = U32.add(nl_a, 15)
  +l_sc1 = U32.add(nl_a, 16)
  +l_sc2 = U32.add(nl_a, 17)
  +l_sce = U32.add(nl_a, 18)
  +l_scpos = U32.add(nl_a, 19)
  +l_sc1d = U32.add(nl_a, 20)
  +l_fix = U32.add(nl_a, 21)
  +l_fneg = U32.add(nl_a, 22)
  +l_fnz = U32.add(nl_a, 23)
  +l_fnlp = U32.add(nl_a, 24)
  +l_fge = U32.add(nl_a, 25)
  +l_fgd = U32.add(nl_a, 26)
  +l_fgz = U32.add(nl_a, 27)
  +l_fgl = U32.add(nl_a, 28)
  +l_fmid = U32.add(nl_a, 29)
  +l_fm1 = U32.add(nl_a, 30)
  +l_fm2 = U32.add(nl_a, 31)
  +l_ret = U32.add(nl_a, 32)
  +l_fgtz = U32.add(nl_a, 33)
  +l_fgtz_lp = U32.add(nl_a, 34)
  +l_fgtz_l = U32.add(nl_a, 35)
  a_: Asm = Asm{r_a, U32.add(nl_a, 36)}
  c0 = ems(a_, [
    IGlb{"b5k_os_f32_fmt", True{}},
    IPush{3}, IPush{12}, IPush{13}, IPush{14}, IPush{15},
    IAluRI{5, True{}, 4, 80},
    IMovRR{False{}, 3, 7},
    IMovRR{True{}, 12, 6},
    IMovRR{True{}, 13, 6},
    IMovRR{False{}, 14, 2},
    IMovRR{False{}, 15, 7},
    IAluRI{4, False{}, 15, 2147483647},
    IAluRI{7, False{}, 15, 2139095040},
    IJcc{6, l_pos},
    IMov32{8, 110}, ISt8{13, 0, 8},
    IMov32{8, 97}, ISt8{13, 1, 8},
    IMov32{8, 110}, ISt8{13, 2, 8},
    IAluRI{0, True{}, 13, 3}, IJmp{l_ret},
    ILbl{l_pos},
    ITestRR{False{}, 3, 3}, IJcc{9, l_notinf},
    IMov32{8, 45}, ISt8{13, 0, 8}, IAluRI{0, True{}, 13, 1},
    ILbl{l_notinf}
  ])
  c1 = ems(c0, [
    IAluRI{7, False{}, 15, 2139095040}, IJcc{5, l_notz},
    IMov32{8, 105}, ISt8{13, 0, 8},
    IMov32{8, 110}, ISt8{13, 1, 8},
    IMov32{8, 102}, ISt8{13, 2, 8},
    IAluRI{0, True{}, 13, 3}, IJmp{l_ret},
    ILbl{l_notz},
    ITestRR{False{}, 15, 15}, IJcc{5, l_zdone},
    IMov32{8, 48}, ISt8{13, 0, 8}, IAluRI{0, True{}, 13, 1},
    ITestRR{False{}, 14, 14}, IJcc{4, l_ret},
    IMov32{8, 46}, ISt8{13, 0, 8}, IMov32{8, 48}, ISt8{13, 1, 8},
    IAluRI{0, True{}, 13, 2}, IJmp{l_ret},
    ILbl{l_zdone},
    IMov32{8, 10}, ISt32{4, 16, 8},
    IMov32{8, 100000000}, ISt32{4, 20, 8},
    IMov32{8, 1000000000}, ISt32{4, 24, 8},
    ISt32{4, 0, 15}, IRaw{3, 2360537}, IMov32{8, 8}
  ])
  c2 = ems(c1, [
    ILbl{l_up},
    IRaw{4, 337921243}, IRaw{2, 61919}, IJcc{6, l_dn},
    IRaw{4, 270812379}, IRaw{2, 51678},
    IAluRI{5, True{}, 8, 1}, IJmp{l_up},
    ILbl{l_dn},
    IRaw{4, 405030107}, IRaw{2, 61919}, IJcc{7, l_d9ok},
    IRaw{4, 270812379}, IRaw{2, 63966},
    IAluRI{0, True{}, 8, 1}, IJmp{l_dn},
    ILbl{l_d9ok},
    IRaw{3, 2374879}, ILd64{9, 4, 0},
    IMov32{10, 1000000000}, IAluRR{7, True{}, 9, 10}, IJcc{2, l_plp},
    IMov32{9, 100000000}, IAluRI{0, True{}, 8, 1},
    ILbl{l_plp},
    ISt64{4, 32, 9}, ISt64{4, 40, 8},
    IMov32{3, 1}, IMov32{11, 100000000}
  ])
  c3 = ems(c2, [
    ILbl{l_ncar},
    IMovRR{True{}, 0, 11}, IShI{5, True{}, 0, 1},
    ILd64{9, 4, 32}, IAluRR{0, True{}, 0, 9},
    IMov32{2, 0}, IUnary{6, True{}, 11},
    IMovRR{True{}, 9, 0},
    IMovRR{True{}, 10, 9}, IImulRR{True{}, 10, 11},
    IMov32{1, 1000000000}, IAluRR{7, True{}, 10, 1}, IJcc{5, l_rtup},
    IMov32{9, 1}, IMov32{3, 1}, ILd64{8, 4, 40}, IAluRI{0, True{}, 8, 1}, IJmp{l_rtdn},
    ILbl{l_rtup},
    ILd64{8, 4, 40},
    ILbl{l_rtdn},
    ISt64{4, 0, 9}, IRaw{3, 2370783},
    IMovRR{True{}, 10, 8}, IAluRR{5, True{}, 10, 3}, IAluRI{0, True{}, 10, 1},
    ILbl{l_rtst},
    ITestRR{True{}, 10, 10}, IJcc{4, l_fnd}, IJcc{8, l_stz},
    IRaw{4, 270812379}, IRaw{2, 51678}, IAluRI{5, True{}, 10, 1}, IJmp{l_rtst}
  ])
  c4 = ems(c3, [
    ILbl{l_stz},
    IRaw{4, 270812379}, IRaw{2, 63966}, IAluRI{0, True{}, 10, 1},
    ITestRR{True{}, 10, 10}, IJcc{5, l_stz},
    ILbl{l_fnd},
    IRaw{3, 2366681}, ILd32{0, 4, 0},
    IAluRR{7, False{}, 0, 15}, IJcc{4, l_dig},
    IAluRI{7, False{}, 3, 9}, IJcc{3, l_dig},
    IMovRR{True{}, 0, 11}, IMov32{2, 0}, IMov32{10, 10}, IUnary{6, True{}, 10},
    IMovRR{True{}, 11, 0}, IAluRI{0, False{}, 3, 1}, IJmp{l_ncar},
    ILbl{l_dig},
    ISt64{4, 40, 8},
    IMovRR{True{}, 0, 9},
    ILbl{l_sci},
    IAluRI{7, False{}, 3, 1}, IJcc{6, l_sc1},
    IMovRR{True{}, 10, 0}, IMov32{2, 0}, IMov32{11, 10}, IUnary{6, True{}, 11},
    ITestRR{True{}, 2, 2}, IJcc{5, l_sc2},
    IAluRI{5, False{}, 3, 1}, IJmp{l_sci}
  ])
  c5 = ems(c4, [
    ILbl{l_sc2},
    IMovRR{True{}, 0, 10},
    ILbl{l_sc1},
    IMovRR{False{}, 10, 3},
    ILbl{l_sce},
    ITestRR{False{}, 10, 10}, IJcc{4, l_scpos},
    IAluRI{5, False{}, 10, 1},
    IMov32{2, 0}, IMov32{11, 10}, IUnary{6, True{}, 11},
    IAluRI{0, False{}, 2, 48},
    ILea{1, 4, 48}, IStIdx8{1, 10, 2}, IJmp{l_sce},
    ILbl{l_scpos},
    ILd64{8, 4, 40},
    IAluRI{7, True{}, 8, 21}, IJcc{13, l_sc1d},
    IAluRI{7, True{}, 8, 4294967289}, IJcc{15, l_fix},
    ILbl{l_sc1d},
    ILd8{0, 4, 48}, ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1},
    IAluRI{7, False{}, 3, 1}, IJcc{7, l_fneg},
    ITestRR{False{}, 14, 14}, IJcc{4, l_fnz},
    IMov32{0, 46}, ISt8{13, 0, 0}, IMov32{0, 48}, ISt8{13, 1, 0},
    IAluRI{0, True{}, 13, 2}, IJmp{l_fnz}
  ])
  c6 = ems(c5, [
    ILbl{l_fneg},
    IMov32{0, 46}, ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1},
    IMov32{10, 1}, ILea{1, 4, 48},
    ILbl{l_fnlp},
    IAluRR{7, False{}, 10, 3}, IJcc{3, l_fnz},
    ILdIdx8{0, 1, 10}, ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1},
    IAluRI{0, False{}, 10, 1}, IJmp{l_fnlp},
    ILbl{l_fnz},
    IMov32{0, 101}, ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1},
    IMov32{0, 43}, ITestRR{True{}, 8, 8}, IJcc{9, l_fge},
    IMov32{0, 45}, IUnary{3, True{}, 8},
    ILbl{l_fge},
    ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1},
    IAluRI{7, True{}, 8, 10}, IJcc{2, l_fgd},
    IMovRR{True{}, 0, 8}, IMov32{2, 0}, IMov32{11, 10}, IUnary{6, True{}, 11},
    IAluRI{0, False{}, 0, 48}, ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1},
    IMovRR{True{}, 8, 2},
    ILbl{l_fgd},
    IAluRI{0, False{}, 8, 48}, ISt8{13, 0, 8}, IAluRI{0, True{}, 13, 1}, IJmp{l_ret}
  ])
  c7 = ems(c6, [
    ILbl{l_fix},
    ITestRR{True{}, 8, 8}, IJcc{9, l_fgz},
    IMov32{0, 48}, ISt8{13, 0, 0}, IMov32{0, 46}, ISt8{13, 1, 0},
    IAluRI{0, True{}, 13, 2},
    IUnary{3, True{}, 8}, IAluRI{5, True{}, 8, 1},
    ILbl{l_fgl},
    ITestRR{True{}, 8, 8}, IJcc{4, l_fmid},
    IMov32{0, 48}, ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1},
    IAluRI{5, True{}, 8, 1}, IJmp{l_fgl},
    ILbl{l_fmid},
    IMov32{10, 0}, ILea{1, 4, 48},
    ILbl{l_fm1},
    IAluRR{7, False{}, 10, 3}, IJcc{3, l_ret},
    ILdIdx8{0, 1, 10}, ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1},
    IAluRI{0, False{}, 10, 1}, IJmp{l_fm1},
    ILbl{l_fgz},
    IMov32{10, 0}, ILea{1, 4, 48},
    IAluRI{0, True{}, 8, 1},
    ILbl{l_fm2}
  ])
  ems(c7, [
    IAluRR{7, True{}, 10, 3}, IJcc{3, l_fgtz},
    ILdIdx8{0, 1, 10}, ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1},
    IAluRI{0, True{}, 10, 1},
    IAluRR{7, True{}, 10, 8}, IJcc{5, l_fm2},
    IAluRR{7, True{}, 10, 3}, IJcc{3, l_fm2},
    IMov32{0, 46}, ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1}, IJmp{l_fm2},
    ILbl{l_fgtz},
    IAluRR{7, True{}, 10, 8}, IJcc{7, l_ret},
    ILbl{l_fgtz_lp},
    IAluRR{7, True{}, 10, 8}, IJcc{3, l_fgtz_l},
    IMov32{0, 48}, ISt8{13, 0, 0}, IAluRI{0, True{}, 13, 1},
    IAluRI{0, True{}, 10, 1}, IJmp{l_fgtz_lp},
    ILbl{l_fgtz_l},
    ITestRR{False{}, 14, 14}, IJcc{4, l_ret},
    IMov32{0, 46}, ISt8{13, 0, 0}, IMov32{0, 48}, ISt8{13, 1, 0},
    IAluRI{0, True{}, 13, 2},
    ILbl{l_ret},
    IMov32{0, 0}, ISt8{13, 0, 0},
    IMovRR{True{}, 0, 13}, IAluRR{5, True{}, 0, 12},
    IAluRI{0, True{}, 4, 80},
    IPop{15}, IPop{14}, IPop{13}, IPop{12}, IPop{3}, IRet{}
  ])

# b5k_os_f32_parse(rdi=s, rsi=len, rdx=out_bits) -> eax=ok(0/1)
def emit_zc_f32_parse(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_bad = nl_a
  +l_nsgn = U32.add(nl_a, 1)
  +l_ilp = U32.add(nl_a, 2)
  +l_iskp = U32.add(nl_a, 3)
  +l_idot = U32.add(nl_a, 4)
  +l_flp = U32.add(nl_a, 5)
  +l_fskp = U32.add(nl_a, 6)
  +l_exp = U32.add(nl_a, 7)
  +l_esgn = U32.add(nl_a, 8)
  +l_elp = U32.add(nl_a, 9)
  +l_edone = U32.add(nl_a, 10)
  +l_fin = U32.add(nl_a, 11)
  +l_m0 = U32.add(nl_a, 12)
  +l_ovf = U32.add(nl_a, 13)
  +l_scup = U32.add(nl_a, 14)
  +l_scdn = U32.add(nl_a, 15)
  +l_scgo = U32.add(nl_a, 16)
  +l_ok = U32.add(nl_a, 17)
  +l_xup = U32.add(nl_a, 18)
  +l_xdn = U32.add(nl_a, 19)
  +l_xneg = U32.add(nl_a, 20)
  +l_xst = U32.add(nl_a, 21)
  +l_st = U32.add(nl_a, 22)
  a_: Asm = Asm{r_a, U32.add(nl_a, 23)}
  c0 = ems(a_, [
    IGlb{"b5k_os_f32_parse", True{}},
    IPush{3}, IPush{12}, IPush{13}, IPush{14}, IPush{15},
    IAluRI{5, True{}, 4, 32},
    IMovRR{True{}, 12, 7},
    IMovRR{True{}, 13, 6},
    IMovRR{True{}, 14, 2},
    ITestRR{True{}, 13, 13}, IJcc{4, l_bad},
    IMov32{3, 0}, IMov32{15, 0}, IMov32{8, 0}, IMov32{9, 0}, IMov32{10, 0},
    ILd8{0, 12, 0},
    IAluRI{7, False{}, 0, 45}, IJcc{5, l_nsgn},
    IMov32{15, 1}, IMov32{3, 1}, IJmp{l_ilp},
    ILbl{l_nsgn},
    IAluRI{7, False{}, 0, 43}, IJcc{5, l_ilp},
    IMov32{3, 1}
  ])
  c1 = ems(c0, [
    ILbl{l_ilp},
    IAluRR{7, True{}, 3, 13}, IJcc{3, l_exp},
    ILdIdx8{0, 12, 3},
    IAluRI{5, False{}, 0, 48}, IAluRI{7, False{}, 0, 9}, IJcc{7, l_idot},
    IAluRI{1, False{}, 15, 2},
    IAluRI{7, False{}, 10, 18}, IJcc{3, l_iskp},
    IMovRR{True{}, 11, 8}, IAluRR{1, True{}, 11, 0},
    ITestRR{True{}, 11, 11}, IJcc{4, l_fskp},
    IMov32{11, 10}, IImulRR{True{}, 8, 11}, IAluRR{0, True{}, 8, 0},
    IAluRI{0, False{}, 10, 1}, IJmp{l_fskp},
    ILbl{l_iskp},
    IAluRI{0, True{}, 9, 1},
    ILbl{l_fskp},
    IAluRI{0, True{}, 3, 1}, IJmp{l_ilp}
  ])
  c2 = ems(c1, [
    ILbl{l_idot},
    ILdIdx8{0, 12, 3},
    IAluRI{7, False{}, 0, 46}, IJcc{5, l_exp},
    IAluRI{0, True{}, 3, 1},
    ILbl{l_flp},
    IAluRR{7, True{}, 3, 13}, IJcc{3, l_exp},
    ILdIdx8{0, 12, 3},
    IAluRI{5, False{}, 0, 48}, IAluRI{7, False{}, 0, 9}, IJcc{7, l_exp},
    IAluRI{1, False{}, 15, 2},
    IAluRI{7, False{}, 10, 18}, IJcc{3, l_edone},
    IMovRR{True{}, 11, 8}, IAluRR{1, True{}, 11, 0},
    ITestRR{True{}, 11, 11}, IJcc{4, l_esgn},
    IMov32{11, 10}, IImulRR{True{}, 8, 11}, IAluRR{0, True{}, 8, 0},
    IAluRI{0, False{}, 10, 1},
    ILbl{l_esgn},
    IAluRI{5, True{}, 9, 1},
    ILbl{l_edone},
    IAluRI{0, True{}, 3, 1}, IJmp{l_flp}
  ])
  c3 = ems(c2, [
    ILbl{l_exp},
    ITestRI{15, 2}, IJcc{4, l_bad},
    IAluRR{7, True{}, 3, 13}, IJcc{3, l_fin},
    ILdIdx8{0, 12, 3},
    IAluRI{1, False{}, 0, 32}, IAluRI{7, False{}, 0, 101}, IJcc{5, l_bad},
    IAluRI{0, True{}, 3, 1},
    IAluRR{7, True{}, 3, 13}, IJcc{3, l_bad},
    IMov32{10, 0}, IMov32{1, 0}, IMov32{2, 0},
    ILdIdx8{0, 12, 3},
    IAluRI{7, False{}, 0, 45}, IJcc{5, l_elp},
    IMov32{10, 1}, IAluRI{0, True{}, 3, 1}, IJmp{l_elp}
  ])
  c4 = ems(c3, [
    ILbl{l_elp},
    IAluRR{7, True{}, 3, 13}, IJcc{3, l_scup},
    ILdIdx8{0, 12, 3},
    IAluRI{7, False{}, 0, 43}, IJcc{5, l_scdn},
    ITestRR{False{}, 2, 2}, IJcc{5, l_bad},
    ITestRR{False{}, 10, 10}, IJcc{5, l_bad},
    IAluRI{0, True{}, 3, 1}, IJmp{l_elp},
    ILbl{l_scdn},
    IAluRI{5, False{}, 0, 48}, IAluRI{7, False{}, 0, 9}, IJcc{7, l_bad},
    IMov32{2, 1},
    IAluRI{7, True{}, 1, 1000}, IJcc{3, l_scgo},
    IMov32{11, 10}, IImulRR{True{}, 1, 11}, IAluRR{0, True{}, 1, 0},
    ILbl{l_scgo},
    IAluRI{0, True{}, 3, 1}, IJmp{l_elp},
    ILbl{l_scup},
    ITestRR{False{}, 2, 2}, IJcc{4, l_bad},
    ITestRR{False{}, 10, 10}, IJcc{4, l_m0},
    IUnary{3, True{}, 1},
    ILbl{l_m0},
    IAluRR{0, True{}, 9, 1}
  ])
  c5 = ems(c4, [
    ILbl{l_fin},
    IAluRR{7, True{}, 3, 13}, IJcc{5, l_bad},
    ITestRR{True{}, 8, 8}, IJcc{4, l_ovf},
    IAluRI{7, True{}, 9, 50}, IJcc{15, l_ok},
    IAluRI{7, True{}, 9, 4294967236}, IJcc{12, l_ovf},
    IMov32{0, 10}, ISt32{4, 16, 0},
    ISt64{4, 0, 8}, IRaw{3, 2370783},
    ILbl{l_xup},
    ITestRR{True{}, 9, 9}, IJcc{4, l_xneg}, IJcc{8, l_xdn},
    IRaw{4, 270812379}, IRaw{2, 51678}, IAluRI{5, True{}, 9, 1}, IJmp{l_xup},
    ILbl{l_xdn},
    IRaw{4, 270812379}, IRaw{2, 63966}, IAluRI{0, True{}, 9, 1},
    ITestRR{True{}, 9, 9}, IJcc{5, l_xdn},
    ILbl{l_xneg},
    ITestRI{15, 1}, IJcc{4, l_xst}, IRaw{2, 57561},
    ILbl{l_xst},
    IRaw{3, 2366681}, ILd32{0, 4, 0}, IJmp{l_st}
  ])
  ems(c5, [
    ILbl{l_ovf},
    IMov32{0, 0}, ITestRI{15, 1}, IJcc{4, l_st}, IMov32{0, 2147483648}, IJmp{l_st},
    ILbl{l_ok},
    IMov32{0, 2139095040}, ITestRI{15, 1}, IJcc{4, l_st}, IAluRI{1, False{}, 0, 2147483648},
    ILbl{l_st},
    ISt32{14, 0, 0}, IMov32{0, 1},
    IAluRI{0, True{}, 4, 32}, IPop{15}, IPop{14}, IPop{13}, IPop{12}, IPop{3}, IRet{},
    ILbl{l_bad},
    IAluRI{0, True{}, 4, 32},
    IPop{15}, IPop{14}, IPop{13}, IPop{12}, IPop{3}, IMov32{0, 0}, IRet{}
  ])

# --- 9c. Zero-C Pure-Bend Multi-Core Thread Pool (SYS_clone + SYS_futex) ---
# BSS layout (24576..26943):
#   24576: b5k_par_budget(u64, global)  24584: g_nthreads(u32)  24588: g_pool_started(u32)
#   24592: g_mu(u32)  24596: g_work_seq(u32)  24600: g_done_seq(u32)
#   24604: g_head(u32)  24608: g_tail(u32)  24612: g_count(u32)
#   24640..26687: g_ring[256] (u64* each)  26688..26943: g_fork_pids[64] (u32 each)

def emit_zc_par_core(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_ml_lp = nl_a
  +l_ml_dn = U32.add(nl_a, 1)
  +l_mu_dn = U32.add(nl_a, 2)
  +l_ex_nr = U32.add(nl_a, 3)
  +l_wk_lp = U32.add(nl_a, 4)
  +l_wk_sl = U32.add(nl_a, 5)
  +l_pi_lp = U32.add(nl_a, 6)
  +l_pi_nx = U32.add(nl_a, 7)
  +l_pi_dn = U32.add(nl_a, 8)
  +l_pi_ul = U32.add(nl_a, 9)
  +l_pi_rt = U32.add(nl_a, 10)
  +l_pf_lp = U32.add(nl_a, 11)
  +l_pf_dn = U32.add(nl_a, 12)
  a_: Asm = Asm{r_a, U32.add(nl_a, 13)}
  c0 = ems(a_, [
    ILbl{200},
    IMov32{0, 0}, IMov32{1, 1}, ICmpxchg32{7, 1}, IJcc{4, l_ml_dn},
    ILbl{l_ml_lp},
    IMov32{1, 2}, IXchg32{7, 1}, ITestRR{False{}, 1, 1}, IJcc{4, l_ml_dn},
    IMov32{6, 128}, IMov32{2, 2}, IMov32{10, 0}, IMov32{0, 202}, IRaw{2, 1295},
    IJmp{l_ml_lp},
    ILbl{l_ml_dn}, IRet{},
    ILbl{201},
    IMov32{0, 0}, IXchg32{7, 0}, IAluRI{7, False{}, 0, 1}, IJcc{4, l_mu_dn},
    IMov32{6, 129}, IMov32{2, 1}, IMov32{0, 202}, IRaw{2, 1295},
    ILbl{l_mu_dn}, IRet{},
    ILbl{202},
    IPush{3}, IMovRR{True{}, 3, 7},
    ILd64{0, 3, 0}, ILd64{7, 3, 8}, ICallReg{0},
    ILd64{1, 3, 16}, ITestRR{True{}, 1, 1}, IJcc{4, l_ex_nr},
    ISt64{1, 0, 0},
    ILbl{l_ex_nr},
    IMov32{0, 1}, ISt32{3, 24, 0}, IPop{3}, IRet{}
  ])
  c1 = ems(c0, [
    ILbl{l_wk_lp},
    ILeaRip{7, ".bss", 24592}, ICallLbl{200},
    ILeaRip{8, ".bss", 24612}, ILd32{0, 8, 0},
    ITestRR{False{}, 0, 0}, IJcc{4, l_wk_sl},
    ILeaRip{9, ".bss", 24604}, ILd32{1, 9, 0},
    ILeaRip{10, ".bss", 24640}, ILdIdx64{3, 10, 1, 3},
    IAluRI{0, False{}, 1, 1}, IAluRI{4, False{}, 1, 255}, ISt32{9, 0, 1},
    IAluRI{5, False{}, 0, 1}, ISt32{8, 0, 0},
    ICallLbl{201},
    IMovRR{True{}, 7, 3}, ICallLbl{202},
    ILeaRip{7, ".bss", 24592}, ICallLbl{200},
    ILeaRip{8, ".bss", 24600}, ILd32{0, 8, 0}, IAluRI{0, False{}, 0, 1}, ISt32{8, 0, 0},
    ICallLbl{201},
    ILeaRip{7, ".bss", 24600}, IMov32{6, 129}, IMov32{2, 2147483647},
    IMov32{0, 202}, IRaw{2, 1295}, IJmp{l_wk_lp},
    ILbl{l_wk_sl},
    ILeaRip{8, ".bss", 24596}, ILd32{3, 8, 0}, ICallLbl{201},
    ILeaRip{7, ".bss", 24596}, IMov32{6, 128}, IMovRR{False{}, 2, 3},
    IMov32{10, 0}, IMov32{0, 202}, IRaw{2, 1295}, IJmp{l_wk_lp}
  ])
  c2 = ems(c1, [
    ILbl{203},
    ILeaRip{0, ".bss", 24588}, ILd32{0, 0, 0},
    ITestRR{False{}, 0, 0}, IJcc{5, l_pi_rt},
    IPush{3}, IPush{12}, IPush{13},
    ILeaRip{7, ".bss", 24592}, ICallLbl{200},
    ILeaRip{0, ".bss", 24588}, ILd32{0, 0, 0},
    ITestRR{False{}, 0, 0}, IJcc{5, l_pi_ul},
    ILeaRip{0, ".bss", 24584}, ILd32{12, 0, 0}, IMov32{3, 1},
    ILbl{l_pi_lp},
    IAluRR{7, False{}, 3, 12}, IJcc{3, l_pi_dn},
    IMov32{7, 0}, IMov32{6, 1048576}, IMov32{2, 3}, IMov32{10, 34},
    IMov64{8, 4294967295, 4294967295}, IMov32{9, 0}, IMov32{0, 9}, IRaw{2, 1295},
    IAluRI{7, True{}, 0, 4294963201}, IJcc{3, l_pi_nx},
    ILea{6, 0, 1048576}, IMov32{7, 69376},
    IMov32{2, 0}, IMov32{10, 0}, IMov32{8, 0}, IMov32{0, 56}, IRaw{2, 1295},
    ITestRR{True{}, 0, 0}, IJcc{4, l_wk_lp},
    ILbl{l_pi_nx},
    IAluRI{0, False{}, 3, 1}, IJmp{l_pi_lp},
    ILbl{l_pi_dn},
    ILeaRip{0, ".bss", 24588}, IMov32{1, 1}, ISt32{0, 0, 1},
    ILbl{l_pi_ul},
    ILeaRip{7, ".bss", 24592}, ICallLbl{201},
    IPop{13}, IPop{12}, IPop{3},
    ILbl{l_pi_rt}, IRet{}
  ])
  ems(c2, [
    IGlb{"b5k_pfor_worker", True{}},
    ILbl{204},
    IPush{3}, IPush{12}, IPush{13},
    IMovRR{True{}, 3, 7},
    ILbl{l_pf_lp},
    ILd64{0, 3, 24}, ILea{8, 3, 32}, IXadd64{8, 0},
    ILd64{12, 3, 16}, IAluRR{7, True{}, 0, 12}, IJcc{3, l_pf_dn},
    IMovRR{True{}, 2, 0}, ILd64{8, 3, 24}, IAluRR{0, True{}, 2, 8},
    IAluRR{7, True{}, 2, 12}, ICmovCC{7, 2, 12},
    ILd64{7, 3, 8}, IMovRR{True{}, 6, 0}, ILd64{0, 3, 0}, ICallReg{0},
    IJmp{l_pf_lp},
    ILbl{l_pf_dn},
    IMov32{0, 0}, IPop{13}, IPop{12}, IPop{3}, IRet{}
  ])

def emit_zc_par_init(a: Asm, zro: ZcRo) -> Asm:
  Asm{r_a, +nl_a} = a
  ZcRo{_, _, _, _, _, _, _, _, _, _, _, _, _, +o_bth, +o_th, +o_theq, _} = zro
  +l_nt_ok = nl_a
  +l_st_g1 = U32.add(nl_a, 1)
  +l_st_l64 = U32.add(nl_a, 2)
  +l_st_bd = U32.add(nl_a, 3)
  +l_st_dn = U32.add(nl_a, 4)
  +l_px_lp = U32.add(nl_a, 5)
  +l_px_ok = U32.add(nl_a, 6)
  +l_px_no = U32.add(nl_a, 7)
  +l_pd_lp = U32.add(nl_a, 8)
  +l_pd_ok = U32.add(nl_a, 9)
  +l_pd_fb = U32.add(nl_a, 10)
  +l_in_ev = U32.add(nl_a, 11)
  +l_in_en = U32.add(nl_a, 12)
  +l_in_ar = U32.add(nl_a, 13)
  +l_in_al = U32.add(nl_a, 14)
  +l_in_eq = U32.add(nl_a, 15)
  +l_in_an = U32.add(nl_a, 16)
  +l_in_dn = U32.add(nl_a, 17)
  +l_pfx = U32.add(nl_a, 18)
  +l_pdec = U32.add(nl_a, 19)
  +l_pd_nx = U32.add(nl_a, 20)
  a_: Asm = Asm{r_a, U32.add(nl_a, 21)}
  c0 = ems(a_, [
    IGlb{"b5k_par_num_threads", True{}},
    ILeaRip{8, ".bss", 24584}, ILd32{0, 8, 0},
    ITestRR{False{}, 0, 0}, IJcc{5, l_nt_ok}, IMov32{0, 1},
    ILbl{l_nt_ok}, IRet{},
    IGlb{"b5k_par_set_threads", True{}},
    ILeaRip{8, ".bss", 24588}, ILd32{0, 8, 0},
    ITestRR{False{}, 0, 0}, IJcc{5, l_st_dn},
    IAluRI{7, False{}, 7, 1}, IJcc{13, l_st_g1}, IMov32{7, 1},
    ILbl{l_st_g1},
    IAluRI{7, False{}, 7, 64}, IJcc{14, l_st_l64}, IMov32{7, 64},
    ILbl{l_st_l64},
    ILeaRip{8, ".bss", 24584}, ISt32{8, 0, 7},
    IMov32{0, 0}, IAluRI{7, False{}, 7, 1}, IJcc{14, l_st_bd},
    IMovRR{False{}, 0, 7}, IShI{4, False{}, 0, 3},
    IAluRI{7, False{}, 0, 240}, IJcc{6, l_st_bd}, IMov32{0, 240},
    ILbl{l_st_bd},
    ILeaRip{8, ".bss", 24576}, ISt64{8, 0, 0},
    ILbl{l_st_dn}, IRet{}
  ])
  c1 = ems(c0, [
    ILbl{l_pfx},
    ILbl{l_px_lp},
    ILd8{1, 6, 0}, ITestRR{False{}, 1, 1}, IJcc{4, l_px_ok},
    ILd8{2, 7, 0}, IAluRR{7, False{}, 1, 2}, IJcc{5, l_px_no},
    IAluRI{0, True{}, 7, 1}, IAluRI{0, True{}, 6, 1}, IJmp{l_px_lp},
    ILbl{l_px_ok}, IMovRR{True{}, 0, 7}, IRet{},
    ILbl{l_px_no}, IMov32{0, 0}, IRet{},
    ILbl{l_pdec},
    ITestRR{True{}, 7, 7}, IJcc{4, l_pd_fb},
    ILd8{1, 7, 0}, ITestRR{False{}, 1, 1}, IJcc{4, l_pd_fb},
    IMov32{0, 0},
    ILbl{l_pd_lp},
    ILd8{1, 7, 0}, ITestRR{False{}, 1, 1}, IJcc{4, l_pd_ok},
    IAluRI{5, False{}, 1, 48}, IAluRI{7, False{}, 1, 9}, IJcc{7, l_pd_fb},
    IMov32{2, 10}, IImulRR{False{}, 0, 2}, IAluRR{0, False{}, 0, 1},
    IAluRI{7, False{}, 0, 64}, IJcc{6, l_pd_nx}, IMov32{0, 64},
    ILbl{l_pd_nx},
    IAluRI{0, True{}, 7, 1}, IJmp{l_pd_lp},
    ILbl{l_pd_ok}, IRet{},
    ILbl{l_pd_fb}, IMovRR{False{}, 0, 6}, IRet{}
  ])
  ems(c1, [
    IGlb{"b5k_par_init", True{}},
    IPush{3}, IPush{12}, IPush{13}, IPush{14}, IPush{15},
    IMovRR{False{}, 12, 7}, IMovRR{True{}, 13, 6}, IMovRR{True{}, 14, 2},
    IMov32{3, 1},
    ITestRR{True{}, 14, 14}, IJcc{4, l_in_ar},
    IMov32{15, 0},
    ILbl{l_in_ev},
    ILdIdx64{7, 14, 15, 3}, ITestRR{True{}, 7, 7}, IJcc{4, l_in_ar},
    ILeaRip{6, ".rodata", o_bth}, ICallLbl{l_pfx},
    ITestRR{True{}, 0, 0}, IJcc{4, l_in_en},
    IMovRR{True{}, 7, 0}, IMovRR{False{}, 6, 3}, ICallLbl{l_pdec},
    IMovRR{False{}, 3, 0},
    ILbl{l_in_en},
    IAluRI{0, True{}, 15, 1}, IJmp{l_in_ev},
    ILbl{l_in_ar},
    ITestRR{True{}, 13, 13}, IJcc{4, l_in_dn},
    IMov32{15, 1},
    ILbl{l_in_al},
    IAluRR{7, False{}, 15, 12}, IJcc{3, l_in_dn},
    ILdIdx64{7, 13, 15, 3}, ITestRR{True{}, 7, 7}, IJcc{4, l_in_an},
    ILeaRip{6, ".rodata", o_th}, ICallLbl{109},
    ITestRR{False{}, 0, 0}, IJcc{4, l_in_eq},
    IAluRI{0, True{}, 15, 1}, IAluRR{7, False{}, 15, 12}, IJcc{3, l_in_dn},
    ILdIdx64{7, 13, 15, 3}, IMovRR{False{}, 6, 3}, ICallLbl{l_pdec},
    IMovRR{False{}, 3, 0}, IJmp{l_in_an},
    ILbl{l_in_eq},
    ILdIdx64{7, 13, 15, 3}, ILeaRip{6, ".rodata", o_theq}, ICallLbl{l_pfx},
    ITestRR{True{}, 0, 0}, IJcc{4, l_in_an},
    IMovRR{True{}, 7, 0}, IMovRR{False{}, 6, 3}, ICallLbl{l_pdec},
    IMovRR{False{}, 3, 0},
    ILbl{l_in_an},
    IAluRI{0, True{}, 15, 1}, IJmp{l_in_al},
    ILbl{l_in_dn},
    IMovRR{False{}, 7, 3}, ICallSym{"b5k_par_set_threads"},
    IPop{15}, IPop{14}, IPop{13}, IPop{12}, IPop{3}, IRet{}
  ])

def emit_zc_par_fork2(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_cl_lp = nl_a
  +l_seq = U32.add(nl_a, 1)
  +l_p_no = U32.add(nl_a, 2)
  +l_w_lp = U32.add(nl_a, 3)
  +l_w_sl = U32.add(nl_a, 4)
  +l_w_ul = U32.add(nl_a, 5)
  +l_w_dn = U32.add(nl_a, 6)
  +l_ep = U32.add(nl_a, 7)
  a_: Asm = Asm{r_a, U32.add(nl_a, 8)}
  c0 = ems(a_, [
    IGlb{"b5k_par_fork2", True{}},
    IPush{3}, IPush{5}, IPush{12}, IPush{13}, IPush{14}, IPush{15},
    IAluRI{5, True{}, 4, 40},
    IMovRR{True{}, 12, 7}, IMovRR{True{}, 13, 6},
    IMovRR{True{}, 14, 2}, IMovRR{True{}, 15, 1},
    IMovRR{True{}, 3, 8}, IMovRR{True{}, 5, 9},
    ILeaRip{8, ".bss", 24584}, ILd32{0, 8, 0},
    IAluRI{7, False{}, 0, 1}, IJcc{6, l_seq},
    ILeaRip{8, ".bss", 24576}, ILd64{0, 8, 0},
    ILbl{l_cl_lp},
    ITestRR{True{}, 0, 0}, IJcc{4, l_seq},
    ILea{9, 0, 4294967295}, ICmpxchg64{8, 9}, IJcc{5, l_cl_lp},
    ICallLbl{203},
    ISt64{4, 0, 12}, ISt64{4, 8, 13}, ISt64{4, 16, 3},
    IMov32{0, 0}, ISt64{4, 24, 0},
    ILeaRip{7, ".bss", 24592}, ICallLbl{200},
    ILeaRip{8, ".bss", 24612}, ILd32{0, 8, 0},
    IAluRI{7, False{}, 0, 256}, IJcc{3, l_p_no},
    ILeaRip{9, ".bss", 24608}, ILd32{1, 9, 0},
    ILeaRip{10, ".bss", 24640}, IStIdx64{10, 1, 3, 4},
    IAluRI{0, False{}, 1, 1}, IAluRI{4, False{}, 1, 255}, ISt32{9, 0, 1},
    IAluRI{0, False{}, 0, 1}, ISt32{8, 0, 0},
    ILeaRip{8, ".bss", 24596}, ILd32{0, 8, 0}, IAluRI{0, False{}, 0, 1}, ISt32{8, 0, 0},
    ICallLbl{201},
    ILeaRip{7, ".bss", 24596}, IMov32{6, 129}, IMov32{2, 1},
    IMov32{0, 202}, IRaw{2, 1295}
  ])
  ems(c0, [
    IMovRR{True{}, 7, 15}, ICallReg{14}, ISt64{5, 0, 0},
    ILbl{l_w_lp},
    ILd32{0, 4, 24}, ITestRR{False{}, 0, 0}, IJcc{5, l_w_dn},
    ILeaRip{7, ".bss", 24592}, ICallLbl{200},
    ILd32{0, 4, 24}, ITestRR{False{}, 0, 0}, IJcc{5, l_w_ul},
    ILeaRip{8, ".bss", 24612}, ILd32{0, 8, 0},
    ITestRR{False{}, 0, 0}, IJcc{4, l_w_sl},
    ILeaRip{9, ".bss", 24608}, ILd32{1, 9, 0},
    IAluRI{5, False{}, 1, 1}, IAluRI{4, False{}, 1, 255}, ISt32{9, 0, 1},
    IAluRI{5, False{}, 0, 1}, ISt32{8, 0, 0},
    ILeaRip{10, ".bss", 24640}, ILdIdx64{12, 10, 1, 3},
    ICallLbl{201},
    IMovRR{True{}, 7, 12}, ICallLbl{202},
    IAluRR{7, True{}, 12, 4}, IJcc{4, l_w_dn},
    ILeaRip{7, ".bss", 24592}, ICallLbl{200},
    ILeaRip{8, ".bss", 24600}, ILd32{0, 8, 0}, IAluRI{0, False{}, 0, 1}, ISt32{8, 0, 0},
    ICallLbl{201},
    ILeaRip{7, ".bss", 24600}, IMov32{6, 129}, IMov32{2, 2147483647},
    IMov32{0, 202}, IRaw{2, 1295}, IJmp{l_w_lp},
    ILbl{l_w_sl},
    ILeaRip{8, ".bss", 24600}, ILd32{12, 8, 0}, ICallLbl{201},
    ILeaRip{7, ".bss", 24600}, IMov32{6, 128}, IMovRR{False{}, 2, 12},
    IMov32{10, 0}, IMov32{0, 202}, IRaw{2, 1295}, IJmp{l_w_lp},
    ILbl{l_w_ul},
    ICallLbl{201},
    ILbl{l_w_dn},
    ILeaRip{8, ".bss", 24576}, IMov32{0, 1}, IXadd64{8, 0}, IJmp{l_ep},
    ILbl{l_p_no},
    ICallLbl{201},
    ILeaRip{8, ".bss", 24576}, IMov32{0, 1}, IXadd64{8, 0},
    ILbl{l_seq},
    IMovRR{True{}, 7, 13}, ICallReg{12}, ISt64{3, 0, 0},
    IMovRR{True{}, 7, 15}, ICallReg{14}, ISt64{5, 0, 0},
    ILbl{l_ep},
    IAluRI{0, True{}, 4, 40},
    IPop{15}, IPop{14}, IPop{13}, IPop{12}, IPop{5}, IPop{3}, IRet{}
  ])

def emit_zc_par_for(a: Asm) -> Asm:
  Asm{r_a, +nl_a} = a
  +l_ret0 = nl_a
  +l_seq = U32.add(nl_a, 1)
  +l_gok = U32.add(nl_a, 2)
  +l_gnz = U32.add(nl_a, 3)
  +l_plp = U32.add(nl_a, 4)
  +l_pdn = U32.add(nl_a, 5)
  +l_wfor = U32.add(nl_a, 6)
  +l_wlp = U32.add(nl_a, 7)
  +l_wsl = U32.add(nl_a, 8)
  +l_wul = U32.add(nl_a, 9)
  +l_wnx = U32.add(nl_a, 10)
  +l_wdn = U32.add(nl_a, 11)
  +l_p_nw = U32.add(nl_a, 12)
  +l_p_go = U32.add(nl_a, 13)
  a_: Asm = Asm{r_a, U32.add(nl_a, 14)}
  c0 = ems(a_, [
    IGlb{"b5k_par_for", True{}},
    ITestRR{True{}, 2, 2}, IJcc{4, l_ret0},
    ILeaRip{8, ".bss", 24584}, ILd32{8, 8, 0},
    IAluRI{7, False{}, 8, 1}, IJcc{6, l_seq},
    ITestRR{True{}, 1, 1}, IJcc{5, l_gok},
    IMovRR{True{}, 0, 2}, IMovRR{False{}, 9, 8}, IShI{4, True{}, 9, 2},
    IMovRR{True{}, 10, 2}, IMov32{2, 0}, IUnary{6, True{}, 9},
    IMovRR{True{}, 2, 10}, IMovRR{True{}, 1, 0},
    ITestRR{True{}, 1, 1}, IJcc{5, l_gnz}, IMov32{1, 1},
    ILbl{l_gnz},
    ILbl{l_gok},
    IAluRR{7, True{}, 2, 1}, IJcc{6, l_seq},
    IPush{3}, IPush{5}, IPush{12}, IPush{13}, IPush{14}, IPush{15},
    IAluRI{5, True{}, 4, 2104},
    ISt64{4, 0, 7}, ISt64{4, 8, 6}, ISt64{4, 16, 2}, ISt64{4, 24, 1},
    IMov32{0, 0}, ISt64{4, 32, 0},
    IMovRR{False{}, 12, 8}, IAluRI{5, False{}, 12, 1},
    ICallLbl{203},
    IMov32{13, 0},
    ILeaRip{7, ".bss", 24592}, ICallLbl{200},
    ILeaRip{14, "b5k_pfor_worker", 0},
    ILbl{l_plp},
    IAluRR{7, False{}, 13, 12}, IJcc{3, l_pdn},
    ILeaRip{8, ".bss", 24612}, ILd32{0, 8, 0},
    IAluRI{7, False{}, 0, 256}, IJcc{3, l_pdn},
    IMovRR{True{}, 3, 13}, IShI{4, True{}, 3, 5},
    ILea{5, 4, 48}, IAluRR{0, True{}, 3, 5},
    ISt64{3, 0, 14}, ISt64{3, 8, 4}, IMov32{1, 0}, ISt64{3, 16, 1}, ISt64{3, 24, 1},
    ILeaRip{9, ".bss", 24608}, ILd32{1, 9, 0},
    ILeaRip{10, ".bss", 24640}, IStIdx64{10, 1, 3, 3},
    IAluRI{0, False{}, 1, 1}, IAluRI{4, False{}, 1, 255}, ISt32{9, 0, 1},
    IAluRI{0, False{}, 0, 1}, ISt32{8, 0, 0},
    IAluRI{0, False{}, 13, 1}, IJmp{l_plp}
  ])
  ems(c0, [
    ILbl{l_pdn},
    ITestRR{False{}, 13, 13}, IJcc{4, l_p_nw},
    ILeaRip{8, ".bss", 24596}, ILd32{0, 8, 0}, IAluRI{0, False{}, 0, 1}, ISt32{8, 0, 0},
    ICallLbl{201},
    ILeaRip{7, ".bss", 24596}, IMov32{6, 129}, IMov32{2, 2147483647},
    IMov32{0, 202}, IRaw{2, 1295}, IJmp{l_p_go},
    ILbl{l_p_nw},
    ICallLbl{201},
    ILbl{l_p_go},
    IMovRR{True{}, 7, 4}, ICallLbl{204},
    IMov32{14, 0},
    ILbl{l_wfor},
    IAluRR{7, False{}, 14, 13}, IJcc{3, l_wdn},
    IMovRR{True{}, 3, 14}, IShI{4, True{}, 3, 5},
    ILea{5, 4, 48}, IAluRR{0, True{}, 3, 5},
    ILbl{l_wlp},
    ILd32{0, 3, 24}, ITestRR{False{}, 0, 0}, IJcc{5, l_wnx},
    ILeaRip{7, ".bss", 24592}, ICallLbl{200},
    ILd32{0, 3, 24}, ITestRR{False{}, 0, 0}, IJcc{5, l_wul},
    ILeaRip{8, ".bss", 24612}, ILd32{0, 8, 0},
    ITestRR{False{}, 0, 0}, IJcc{4, l_wsl},
    ILeaRip{9, ".bss", 24608}, ILd32{1, 9, 0},
    IAluRI{5, False{}, 1, 1}, IAluRI{4, False{}, 1, 255}, ISt32{9, 0, 1},
    IAluRI{5, False{}, 0, 1}, ISt32{8, 0, 0},
    ILeaRip{10, ".bss", 24640}, ILdIdx64{15, 10, 1, 3},
    ICallLbl{201},
    IMovRR{True{}, 7, 15}, ICallLbl{202},
    ILeaRip{7, ".bss", 24592}, ICallLbl{200},
    ILeaRip{8, ".bss", 24600}, ILd32{0, 8, 0}, IAluRI{0, False{}, 0, 1}, ISt32{8, 0, 0},
    ICallLbl{201},
    ILeaRip{7, ".bss", 24600}, IMov32{6, 129}, IMov32{2, 2147483647},
    IMov32{0, 202}, IRaw{2, 1295}, IJmp{l_wlp},
    ILbl{l_wsl},
    ILeaRip{8, ".bss", 24600}, ILd32{15, 8, 0}, ICallLbl{201},
    ILeaRip{7, ".bss", 24600}, IMov32{6, 128}, IMovRR{False{}, 2, 15},
    IMov32{10, 0}, IMov32{0, 202}, IRaw{2, 1295}, IJmp{l_wlp},
    ILbl{l_wul},
    ICallLbl{201},
    ILbl{l_wnx},
    IAluRI{0, False{}, 14, 1}, IJmp{l_wfor},
    ILbl{l_wdn},
    IAluRI{0, True{}, 4, 2104},
    IPop{15}, IPop{14}, IPop{13}, IPop{12}, IPop{5}, IPop{3}, IRet{},
    ILbl{l_seq},
    IPush{3}, IMovRR{True{}, 10, 7}, IMovRR{True{}, 7, 6}, IMov32{6, 0},
    ICallReg{10}, IPop{3},
    ILbl{l_ret0}, IRet{}
  ])

def emit_zc_all(a: Asm, +zro: ZcRo) -> Asm:
  ZcRo{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, +o_fork} = zro
  a1 = emit_zc_start(a)
  a2 = emit_zc_mem(a1)
  a3 = emit_zc_io(a2, o_fork)
  a4 = emit_zc_misc(a3, zro)
  a5 = emit_zc_f32_math(a4)
  a6 = emit_zc_f32_fmt(a5)
  a7 = emit_zc_f32_parse(a6)
  a8 = emit_zc_par_core(a7)
  a9 = emit_zc_par_init(a8, zro)
  a10 = emit_zc_par_fork2(a9)
  emit_zc_par_for(a10)

# --- 10. ELF64 Relocatable Object Writer & CLI Driver ---

def build_rt_asm(+ro: RoData) -> Asm:
  RoData{_, _, _, _, _, _, _, _, _, _, _, _, _, _, +o_cm, _, _, _, +o_hex, +o_eh, +o_ef,
    _, _, +o_eo} = ro
  a0: Asm = Asm{Nil{}, 1000}
  a1 = emit_cls_fit(a0)
  a2 = emit_streq(a1)
  a3 = emit_heap_alloc(a2, o_eh)
  a4 = emit_heap_free(a3)
  a5 = emit_rfc_wrap(a4)
  a6 = emit_rfc_seal(a5)
  a7 = emit_term_peek(a6)
  a8 = emit_term_keep(a7)
  a9 = emit_term_drop(a8)
  a10 = emit_ctr_take(a9)
  a11 = emit_io_seal(a10)
  a12 = emit_io_box(a11)
  a13 = emit_io_tup(a12)
  a14 = emit_term_word(a13)
  a15 = emit_native_word(a14)
  a16 = emit_blk_keep(a15)
  a17 = emit_blk_free(a16)
  a18 = emit_blk_new(a17)
  a19 = emit_blk_copy(a18)
  a20 = emit_blk_node(a19)
  a21 = emit_blk_half(a20)
  a22 = emit_arr_get(a21)
  a23 = emit_arr_set(a22)
  a24 = emit_arr_swap(a23)
  a25 = emit_arr_atomic(a24)
  a26 = emit_write_cstr(a25)
  a27 = emit_write_ch(a26)
  a28 = emit_io_str(a27)
  a29 = emit_io_list(a28)
  a30 = emit_io_cstr(a29)
  a31 = emit_io_cbuf(a30)
  a32 = emit_io_fail(a31)
  a33 = emit_show_u64(a32)
  a34 = emit_show_chr(a33, o_hex)
  a35 = emit_show_arr(a34, o_cm)
  a36 = emit_show_val(a35, ro)
  a37 = emit_lookup_cid(a36)
  a38 = emit_rt_keep(a37)
  a39 = emit_rt_sink(a38)
  a40 = emit_rt_tag(a39)
  a41 = emit_rt_ctor(a40)
  a42 = emit_rt_take(a41)
  a43 = emit_rt_closure(a42)
  a44 = emit_rt_return(a43)
  a45 = emit_rt_fail(a44, o_ef)
  a46 = emit_rt_special_ctor(a45)
  a47 = emit_rt_special_test(a46)
  a48 = emit_rt_special_take(a47)
  a49 = emit_rt_array_pair(a48)
  a50 = emit_rt_finish(a49)
  a51 = emit_rt_op(a50, o_eo)
  emit_rt_main(a51, ro)

type SymEnt is Data:
  SymEnt{name: String, info: U32, shndx: U32, val: U32}

def sym_has(xs: List<&2, String>, +s: String) -> Bool:
  match xs:
    case Nil{}: False{}
    case Con{h, t}: Bool.or(s_eq(h, s), sym_has(t, s))

def sym_idx_go(xs: List<&2, SymEnt>, +s: String, +i: U32) -> U32:
  match xs:
    case Nil{}: 0
    case Con{SymEnt{nm, _, _, _}, t}:
      Bool.pick(U32, s_eq(nm, s), i, sym_idx_go(t, s, U32.add(i, 1)))

def collect_undefs(rels: List<&2, Reloc>, +known: List<&2, String>,
  +acc: List<&2, String>) -> List<&2, String>:
  match rels:
    case Nil{}: l_rev(String, acc)
    case Con{Reloc{_, +nm, _, _}, t}:
      +skip = Bool.or(sym_has(known, nm), sym_has(acc, nm))
      collect_undefs(t, known, Bool.pick(List<&2, String>, skip, acc, Con{nm, acc}))

def defs_to_ents(ds: List<&2, SymDef>) -> List<&2, SymEnt>:
  match ds:
    case Nil{}: Nil{}
    case Con{SymDef{nm, _, off}, t}: Con{SymEnt{nm, 18, 1, off}, defs_to_ents(t)}

def defs_names(ds: List<&2, SymDef>) -> List<&2, String>:
  match ds:
    case Nil{}: Nil{}
    case Con{SymDef{nm, _, _}, t}: Con{nm, defs_names(t)}

def undefs_to_ents(us: List<&2, String>) -> List<&2, SymEnt>:
  match us:
    case Nil{}: Nil{}
    case Con{nm, t}: Con{SymEnt{nm, 16, 0, 0}, undefs_to_ents(t)}

def emit_symtab_go(xs: List<&2, SymEnt>, sb: Buf, +st: Buf) -> Buf & Buf:
  match xs:
    case Nil{}: (sb, st)
    case Con{SymEnt{+nm, +info, shndx, val}, t}:
      +is_sec = Bool.or(s_eq(nm, ""), U32.is_eq(info, 3))
      +noff = Bool.pick(U32, is_sec, 0, b_len(st))
      st1 = b_if(is_sec, st, x => x, x => b_cstr(x, nm))
      sb1 = b_u64(b_u64(b_u16(b_u8(b_u8(b_u32(sb, noff), info), 0), shndx), val, 0), 0, 0)
      emit_symtab_go(t, sb1, st1)

def emit_rela_go(rs: List<&2, Reloc>, +syms: List<&2, SymEnt>, b: Buf) -> Buf:
  match rs:
    case Nil{}: b
    case Con{Reloc{off, nm, rtype, +add}, t}:
      +si = sym_idx_go(syms, nm, 0)
      +ahi = Bool.pick(U32, U32.is_ge(add, 2147483648), 4294967295, 0)
      b1 = b_u64(b_u64(b_u64(b, off, 0), rtype, si), add, ahi)
      emit_rela_go(t, syms, b1)

def emit_shdr(b: Buf, name: U32, stype: U32, flags: U32, off: U32, sz: U32,
  link: U32, info: U32, align: U32, esz: U32) -> Buf:
  b9 = b_u64(b_u64(b_u32(b_u32(b_u64(b_u64(b_u64(b_u64(b_u32(b_u32(b, name), stype),
    flags, 0), 0, 0), off, 0), sz, 0), link), info), align, 0), esz, 0)
  b9

def emit_elf64_pack(+ro_buf: Buf, +text_buf: Buf, +sym_buf: Buf, +str_buf: Buf,
  +rela_buf: Buf) -> List<&2, U32>:
  +sh0 = b_u8(b_new(), 0)
  +sn_text = b_len(sh0)
  +sh1 = b_cstr(sh0, ".text")
  +sn_ro = b_len(sh1)
  +sh2 = b_cstr(sh1, ".rodata")
  +sn_bss = b_len(sh2)
  +sh3 = b_cstr(sh2, ".bss")
  +sn_rela = b_len(sh3)
  +sh4 = b_cstr(sh3, ".rela.text")
  +sn_sym = b_len(sh4)
  +sh5 = b_cstr(sh4, ".symtab")
  +sn_str = b_len(sh5)
  +sh6 = b_cstr(sh5, ".strtab")
  +sn_shstr = b_len(sh6)
  +shstr_buf = b_cstr(sh6, ".shstrtab")
  +t_off: U32 = 64
  +t_sz = b_len(text_buf)
  +t_pad_buf = b_pad(text_buf, 8)
  +r_off = U32.add(t_off, b_len(t_pad_buf))
  +r_sz = b_len(ro_buf)
  +r_pad_buf = b_pad(ro_buf, 8)
  +re_off = U32.add(r_off, b_len(r_pad_buf))
  +re_sz = b_len(rela_buf)
  +sy_off = U32.add(re_off, re_sz)
  +sy_sz = b_len(sym_buf)
  +st_off = U32.add(sy_off, sy_sz)
  +st_sz = b_len(str_buf)
  +sh_off = U32.add(st_off, st_sz)
  +sh_sz = b_len(shstr_buf)
  +sh_pad_buf = b_pad(shstr_buf, 8)
  +shdr_off = U32.add(sh_off, b_len(sh_pad_buf))
  eh0 = b_u32(b_new(), 1179403647)
  eh1 = b_u8(b_u8(b_u8(b_u8(eh0, 2), 1), 1), 0)
  eh2 = b_zeros(eh1, 8)
  eh3 = b_u32(b_u16(b_u16(eh2, 1), 62), 1)
  eh4 = b_u64(b_u64(b_u64(eh3, 0, 0), 0, 0), shdr_off, 0)
  eh5 = b_u16(b_u16(b_u16(b_u16(b_u16(b_u16(b_u32(eh4, 0), 64), 0), 0), 64), 8), 7)
  s0 = emit_shdr(b_new(), 0, 0, 0, 0, 0, 0, 0, 0, 0)
  s1 = emit_shdr(s0, sn_text, 1, 6, t_off, t_sz, 0, 0, 16, 0)
  s2 = emit_shdr(s1, sn_ro, 1, 2, r_off, r_sz, 0, 0, 8, 0)
  s3 = emit_shdr(s2, sn_bss, 8, 3, r_off, 32768, 0, 0, 16, 0)
  s4 = emit_shdr(s3, sn_rela, 4, 64, re_off, re_sz, 5, 1, 8, 24)
  s5 = emit_shdr(s4, sn_sym, 2, 0, sy_off, sy_sz, 6, 4, 8, 24)
  s6 = emit_shdr(s5, sn_str, 3, 0, st_off, st_sz, 0, 0, 1, 0)
  s7 = emit_shdr(s6, sn_shstr, 3, 0, sh_off, sh_sz, 0, 0, 1, 0)
  full = b_app(b_app(b_app(b_app(b_app(b_app(b_app(eh5, t_pad_buf), r_pad_buf), rela_buf),
    sym_buf), str_buf), sh_pad_buf), s7)
  b_to_list(full)

def emit_elf64_s2(+zero_c: Bool, ro_buf: Buf, +defs: List<&2, SymDef>, text_buf: Buf,
  +rels: List<&2, Reloc>) -> List<&2, U32>:
  locals: List<&2, SymEnt> = [SymEnt{"", 0, 0, 0}, SymEnt{".text", 3, 1, 0},
    SymEnt{".rodata", 3, 2, 0}, SymEnt{".bss", 3, 3, 0}]
  bss_globs: List<&2, SymEnt> = Bool.pick(List<&2, SymEnt>, zero_c,
    [SymEnt{"b5k_par_budget", 17, 3, 24576}], Nil{})
  +known0: List<&2, String> = Con{".text", Con{".rodata", Con{".bss", defs_names(defs)}}}
  known: List<&2, String> = Bool.pick(List<&2, String>, zero_c,
    Con{"b5k_par_budget", known0}, known0)
  undefs = collect_undefs(rels, known, Nil{})
  +all_syms = l_app(SymEnt, locals, l_app(SymEnt, bss_globs,
    l_app(SymEnt, defs_to_ents(defs), undefs_to_ents(undefs))))
  rela_buf = emit_rela_go(rels, all_syms, b_new())
  un_pair(Buf, Buf, List<&2, U32>, emit_symtab_go(all_syms, b_new(), b_u8(b_new(), 0)),
    sym_buf => str_buf => emit_elf64_pack(ro_buf, text_buf, sym_buf, str_buf, rela_buf))

def emit_elf64_s1(zero_c: Bool, ro_buf: Buf, insts: List<&2, Inst>, p1: Pass1Res) -> List<&2, U32>:
  Pass1Res{_, ls, defs} = p1
  un_pair(Buf, List<&2, Reloc>, List<&2, U32>, pass2_go(insts, ls, b_new(), Nil{}),
    text_buf => rels => emit_elf64_s2(zero_c, ro_buf, defs, text_buf, rels))

def emit_elf64_s0(zero_c: Bool, ro_buf: Buf, a: Asm) -> List<&2, U32>:
  Asm{rev_insts, _} = a
  +insts = l_rev(Inst, rev_insts)
  emit_elf64_s1(zero_c, ro_buf, insts, pass1_go(insts, Pass1Res{0, Nil{}, Nil{}}))

def emit_elf64_zc(+zro: ZcRo, a: Asm) -> List<&2, U32>:
  ZcRo{zbuf, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = zro
  emit_elf64_s0(True{}, zbuf, emit_zc_all(a, zro))

def emit_elf64_mode(zero_c: Bool, ro_buf: Buf, a: Asm) -> List<&2, U32>:
  match zero_c:
    case False{}: emit_elf64_s0(False{}, ro_buf, a)
    case True{}: emit_elf64_zc(build_zc_ro(ro_buf), a)

def emit_elf64_ro(zero_c: Bool, +ro: RoData) -> List<&2, U32>:
  RoData{ro_buf, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _} = ro
  emit_elf64_mode(zero_c, ro_buf, build_rt_asm(ro))

def emit_elf64(zero_c: Bool) -> List<&2, U32>:
  emit_elf64_ro(zero_c, build_rodata())

def rt_die(msg: String) -> IO(Unit):
  IO.bind(Unit, Unit, IO.print_err(msg), _ => IO.exit(1))

def rt_write_done(f: File, r: Result<&1, &1, U32 & String, Unit>) -> IO(Unit):
  match r:
    case Done{_}: File.close(f)
    case Fail{(_, msg)}: IO.bind(Unit, Unit, File.close(f), _ => rt_die("write failed: " ++ msg))

def rt_write_got(got: File & Result<&1, &1, U32 & String, Unit>) -> IO(Unit):
  match got:
    case (f2, r2): rt_write_done(f2, r2)

def rt_write_opened(bs: List<&2, U32>, res: Result<&1, &1, U32 & String, File>) -> IO(Unit):
  match res:
    case Fail{(_, msg)}: rt_die("open failed: " ++ msg)
    case Done{f}:
      IO.bind(File & Result<&1, &1, U32 & String, Unit>, Unit, File.write_bytes(f, bs),
        got => rt_write_got(got))

def rt_write_file(path: String, bs: List<&2, U32>) -> IO(Unit):
  IO.bind(Result<&1, &1, U32 & String, File>, Unit, File.open(path, "w"),
    res => rt_write_opened(bs, res))

def rt_run_zc(rest: List<&1, String>) -> IO(Unit):
  match rest:
    case Con{out_path, _}: rt_write_file(out_path, emit_elf64(True{}))
    case Nil{}: rt_write_file("rt_x64_zeroc.o", emit_elf64(True{}))

def rt_run_a1(is_zc: Bool, a1: String, rest: List<&1, String>) -> IO(Unit):
  match is_zc:
    case True{}: rt_run_zc(rest)
    case False{}: rt_write_file(a1, emit_elf64(False{}))

def rt_run_args(args: List<&1, String>) -> IO(Unit):
  match args:
    case Con{_, Con{+a1, rest}}: rt_run_a1(s_eq(a1, "--zero-c"), a1, rest)
    case _: rt_write_file("rt_x64.o", emit_elf64(False{}))

def main() -> IO(Unit):
  IO.bind(List<&1, String>, Unit, IO.args(), args => rt_run_args(args))
