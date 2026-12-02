# bend5k/lex.bend — Single-Pass Indentation-Aware Lexer
type LexRes is Data:
  LexRes{toks: List<&2,Tok>,syms: SymTab,err: String}
type StrScan is Data:
  StrScan{text: String,rest: String,ok: Bool}
type NumScan is Data:
  NumScan{val: U32,hi: U32,cnt: U32,sig: U32,exp: U32,rest: String}
type IndentScan is Data:
  IndentScan{col: U32,rest: String}
type IndentRes is Data:
  IndentRes{stk: List<&2,U32>,rev: List<&2,Tok>}
type LStep is Data:
  LDone{res: LexRes}
  LNext{s: String,bol: Bool,sp: Bool,stk: List<&2,U32>,depth: U32,line: U32,rev: List<&2,Tok>,syms: SymTab}
def laa(+c: U32,lo: U32,hi: U32) -> Bool: Bool.and(U32.is_ge(c,lo),U32.is_le(c,hi))
def lab(+c: U32) -> Bool: laa(c,48,57)
def lad(+c: U32) -> U32:
  Bool.pick(U32,lab(c),U32.sub(c,48),Bool.pick(U32,U32.is_ge(c,97),U32.sub(c,87),U32.sub(c,55)))
def lae(+c: U32) -> Bool: Bool.or(Bool.or(laa(c,97,122),laa(c,65,90)),U32.is_eq(c,95))
def laf(s: String) -> U32:
  match s:
    case SNil{}: 0
    case SCon{c,_}: Char.to_u32(c)
def lex_is_sp(u: U32) -> Bool:
  match u:
    case 32: True{}
    case 9: True{}
    case 10: True{}
    case 13: True{}
    case _: False{}
def lag(fuel: Nat,+first: Bool,s: String) -> Bool:
  match fuel s:
    case 0n _: False{}
    case _ SNil{}: Bool.not(first)
    case 1n+p SCon{Chr{+u},t}:
      is_d = Bool.or(lab(u),Bool.and(Bool.not(first),U32.is_eq(u,95)))
      Bool.pick(Bool,is_d,lag(p,False{},t),Bool.and(Bool.not(first),Bool.not(U32.is_eq(u,110))))
def lah(+w: String) -> U32:
  match w:
    case SCon{Chr{100},_}: Bool.pick(U32,String.eq(w,"def"),1,Bool.pick(U32,String.eq(w,"do"),9,0))
    case SCon{Chr{105},_}:
      k2 = Bool.pick(U32,String.eq(w,"if"),7,Bool.pick(U32,String.eq(w,"import"),11,0))
      Bool.pick(U32,String.eq(w,"is"),4,k2)
    case SCon{Chr{116},_}: Bool.pick(U32,String.eq(w,"type"),2,0)
    case SCon{Chr{108},_}: Bool.pick(U32,String.eq(w,"law"),3,0)
    case SCon{Chr{109},_}: Bool.pick(U32,String.eq(w,"match"),5,0)
    case SCon{Chr{99},_}: Bool.pick(U32,String.eq(w,"case"),6,0)
    case SCon{Chr{101},_}: Bool.pick(U32,String.eq(w,"else"),8,0)
    case SCon{Chr{114},_}: Bool.pick(U32,String.eq(w,"return"),10,0)
    case SCon{Chr{102},_}: Bool.pick(U32,String.eq(w,"for"),13,0)
    case _: 0
def lai(a: U32,b: U32) -> U32:
  match a b:
    case 45 62: 256
    case 61 62: 257
    case 61 61: 258
    case 33 61: 259
    case 60 61: 260
    case 60 62: 265
    case 60 45: 266
    case 60 60: 269
    case 62 61: 261
    case 62 62: 270
    case 38 38: 262
    case 38 49: 267
    case 38 50: 268
    case 38 48: 271
    case 124 124: 263
    case 43 43: 264
    case _ _: 0
def laj(u: U32,+d: U32) -> U32:
  match u:
    case 40: U32.add(d,1)
    case 91: U32.add(d,1)
    case 123: U32.add(d,1)
    case 41: Bool.pick(U32,U32.is_gt(d,0),U32.sub(d,1),d)
    case 93: Bool.pick(U32,U32.is_gt(d,0),U32.sub(d,1),d)
    case 125: Bool.pick(U32,U32.is_gt(d,0),U32.sub(d,1),d)
    case _: d
def lak(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{Chr{10},t}: SCon{Chr{10},t}
    case SCon{_,t}: lak(t)
def lal(s: String,col: U32) -> IndentScan:
  match s:
    case SNil{}: IndentScan{col,SNil{}}
    case SCon{Chr{32},t}: lal(t,U32.add(col,1))
    case SCon{Chr{9},t}: lal(t,U32.add(col,2))
    case SCon{Chr{13},t}: lal(t,col)
    case SCon{c,t}: IndentScan{col,SCon{c,t}}
def lam(s: String,mode: U32,hval: U32,acc: String) -> StrScan:
  match s mode:
    case SNil{} _: StrScan{"",SNil{},False{}}
    case SCon{Chr{34},t} 0: StrScan{String.reverse(acc),t,True{}}
    case SCon{Chr{92},t} 0: lam(t,1,0,acc)
    case SCon{c,t} 0: lam(t,0,0,SCon{c,acc})
    case SCon{Chr{117},t} 1: lam(t,2,0,acc)
    case SCon{Chr{48},t} 1: lam(t,0,0,SCon{Chr{0},acc})
    case SCon{Chr{114},t} 1: lam(t,0,0,SCon{Chr{13},acc})
    case SCon{Chr{116},t} 1: lam(t,0,0,SCon{Chr{9},acc})
    case SCon{Chr{110},t} 1: lam(t,0,0,SCon{Chr{10},acc})
    case SCon{Chr{92},t} 1: lam(t,0,0,SCon{Chr{92},acc})
    case SCon{Chr{39},t} 1: lam(t,0,0,SCon{Chr{39},acc})
    case SCon{Chr{34},t} 1: lam(t,0,0,SCon{Chr{34},acc})
    case SCon{_,_} 1: StrScan{"",SNil{},False{}}
    case SCon{Chr{123},t} 2: lam(t,3,0,acc)
    case SCon{Chr{125},t} 3: lam(t,0,0,SCon{Char.from_u32(hval),acc})
    case SCon{Chr{+u},t} 3:
      Bool.pick(StrScan,Bool.or(lab(u),Bool.or(laa(u,97,102),laa(u,65,70))),
        lam(t,3,U32.add(U32.mul(hval,16),lad(u)),acc),StrScan{"",SNil{},False{}})
    case _ _: StrScan{"",SNil{},False{}}
def lan(s: String,go: Bool,prev: Char,+acc: String) -> StrScan:
  match s go:
    case rest False{}: StrScan{String.reverse(acc),SCon{prev,rest},True{}}
    case SNil{} True{}: StrScan{String.reverse(acc),SNil{},True{}}
    case SCon{+c,+t} True{}:
      +u = Char.to_u32(c)
      +k = Bool.or(Bool.or(lae(u),lab(u)),Bool.and(U32.is_eq(u,46),lae(laf(t))))
      lan(t,k,c,Bool.pick(String,k,SCon{c,acc},acc))
def lao(is_hi: Bool,hi: U32,+lo: U32,+d: U32) -> U32:
  +t0 = U32.add(U32.mul(U32.and(lo,65535),10),d)
  +t1 = U32.add(U32.mul(U32.shrn(lo,16n),10),U32.shrn(t0,16n))
  Bool.pick(U32,is_hi,U32.add(U32.mul(hi,10),U32.shrn(t1,16n)),U32.or(U32.shln(U32.and(t1,65535),16n),U32.and(t0,65535))
  )
def lap(s: String,go: Bool,prev: Char,+is_hex: Bool,+val: U32,+hi: U32,+cnt: U32,+sig: U32,+exp: U32 ) -> NumScan:
  match s go:
    case rest False{}: NumScan{val,hi,cnt,sig,exp,SCon{prev,rest}}
    case SNil{} True{}: NumScan{val,hi,cnt,sig,exp,SNil{}}
    case SCon{+c,t} True{}:
      +u = Char.to_u32(c)
      +ok = Bool.pick(Bool,is_hex,Bool.or(lab(u),Bool.or(laa(u,97,102),laa(u,65,70))),lab(u))
      +d = Bool.pick(U32,is_hex,lad(u),U32.sub(u,48))
      +keep = Bool.and(ok,Bool.or(is_hex,U32.is_lt(sig,18)))
      v_new = Bool.pick(U32,is_hex,U32.add(U32.mul(val,16),d),lao(False{},hi,val,d))
      val2 = Bool.pick(U32,keep,v_new,val)
      hi2 = Bool.pick(U32,Bool.and(keep,Bool.not(is_hex)),lao(True{},hi,val,d),hi)
      sig2 = Bool.pick(U32,Bool.and(keep,Bool.or(U32.is_gt(sig,0),U32.is_gt(d,0))),U32.add(sig,1),sig)
      exp2 = Bool.pick(U32,Bool.and(ok,Bool.and(Bool.not(is_hex),U32.is_ge(sig,18))),U32.add(exp,1),exp)
      cnt2 = Bool.pick(U32,ok,U32.add(cnt,1),cnt)
      lap(t,Bool.or(ok,U32.is_eq(u,95)),c,is_hex,val2,hi2,cnt2,sig2,exp2)
def laq(s: String) -> Bool:
  match s:
    case SCon{Chr{+u},t}:
      Bool.pick(Bool,Bool.or(U32.is_eq(u,43),U32.is_eq(u,45)),lab(laf(t)),lab(u))
    case SNil{}: False{}
def lar(s: String,go: Bool,prev: Char,+mode: U32,+acc: String) -> StrScan:
  match s go:
    case rest False{}: StrScan{String.reverse(acc),SCon{prev,rest},True{}}
    case SNil{} True{}: StrScan{String.reverse(acc),SNil{},True{}}
    case SCon{Chr{+u},+t} True{}:
      +is_d = lab(u)
      +is_u = U32.is_eq(u,95)
      is_dot = Bool.and(U32.is_zero(mode),Bool.and(U32.is_eq(u,46),lab(laf(t))))
      +is_e = Bool.and(U32.is_le(mode,1),Bool.and(Bool.or(U32.is_eq(u,101),U32.is_eq(u,69)),laq(t)))
      is_m2 = Bool.and(U32.is_eq(mode,2),Bool.or(is_d,Bool.or(U32.is_eq(u,43),U32.is_eq(u,45))))
      m_dot = Bool.pick(U32,is_dot,1,Bool.pick(U32,is_e,2,4))
      +m2 = Bool.pick(U32,is_m2,3,Bool.pick(U32,Bool.and(U32.is_ne(mode,2),Bool.or(is_d,is_u)),mode,m_dot))
      +ch = Bool.pick(U32,is_e,101,Bool.pick(U32,Bool.and(U32.is_ne(mode,2),is_u),0,u))
      acc2 = Bool.pick(String,Bool.and(U32.is_lt(m2,4),U32.is_gt(ch,0)),SCon{Chr{ch},acc},acc)
      lar(t,U32.is_lt(m2,4),Chr{u},m2,acc2)
def las(rev: List<&2,Tok>) -> Bool:
  match rev:
    case Con{Tok{TkNewline{},_},_}: False{}
    case Con{Tok{TkIndent{},_},_}: False{}
    case Con{Tok{TkDedent{},_},_}: False{}
    case Con{_,_}: True{}
    case Nil{}: False{}
def lat(stk: List<&2,U32>) -> U32:
  match stk:
    case Nil{}: 0
    case Con{h,_}: h
def lau(stk: List<&2,U32>,go: Bool,top: U32,+col: U32,+line: U32,+rev: List<&2,Tok>,s1: String,d: U32,
  syms: SymTab) -> LStep:
  match stk go:
    case rest False{}: LNext{s1,False{},True{},Con{top,rest},d,line,rev,syms}
    case Nil{} True{}: LNext{s1,False{},True{},Con{0,Nil{}},d,line,rev,syms}
    case Con{+t,rest} True{}:
      +gt = U32.is_gt(t,col)
      lau(rest,gt,t,col,line,Bool.pick(List<&2,Tok>,gt,Con{Tok{TkDedent{},line},rev},rev),s1,d,syms)
def lav(stk: List<&2,U32>,+line: U32,rev: List<&2,Tok>) -> List<&2,Tok>:
  match stk:
    case Nil{}: rev
    case Con{0,rest}: lav(rest,line,rev)
    case Con{_,rest}: lav(rest,line,Con{Tok{TkDedent{},line},rev})
def lax(s: String,k: TokKind,stk: List<&2,U32>,d: U32,+ln: U32,rev: List<&2,Tok>,syms: SymTab) -> LStep:
  LNext{s,False{},False{},stk,d,ln,Con{Tok{k,ln},rev},syms}
def lay(syms: SymTab,msg: String) -> LStep: LDone{LexRes{Nil{},syms,msg}}
def laz(stk: List<&2,U32>,+ln: U32,+rev: List<&2,Tok>,syms: SymTab) -> LexRes:
  rev1 = Bool.pick(List<&2,Tok>,las(rev),Con{Tok{TkNewline{},ln},rev},rev)
  LexRes{b5k_list_rev(Tok,Con{Tok{TkEof{},ln},lav(stk,ln,rev1)}),syms,""}
def l_id(rest: String,stk: List<&2,U32>,d: U32,ln: U32,rev: List<&2,Tok>,sr: SymRes) -> LStep:
  SymRes{syms2,id} = sr
  lax(rest,TkIdent{id},stk,d,ln,rev,syms2)
def la7(word: String,rest: String,kw: U32,stk: List<&2,U32>,d: U32,ln: U32,rev: List<&2,Tok>,syms: SymTab) -> LStep:
  match kw:
    case 0: l_id(rest,stk,d,ln,rev,symtab_intern(syms,word))
    case k: lax(rest,TkKw{k},stk,d,ln,rev,syms)
def l_sc(tag: U32,+stk: List<&2,U32>,+d: U32,+ln: U32,+rev: List<&2,Tok>,+syms: SymTab,sc: StrScan) -> LStep:
  match tag sc:
    case 0 StrScan{fstr,rest,_}:
      lax(rest,TkFlt{F32.bits(Maybe.default(&2,F32,F32.read(fstr),0.0))},stk,d,ln,rev,syms)
    case 1 StrScan{val,rest,ok}:
      Bool.pick(LStep,ok,lax(rest,TkStr{val},stk,d,ln,rev,syms),lay(syms,"unterminated or invalid string literal"))
    case _ StrScan{+word,rest,_}: la7(word,rest,lah(word),stk,d,ln,rev,syms)
def la0(+stk: List<&2,U32>,+d: U32,+ln: U32,+rev: List<&2,Tok>,+syms: SymTab,sc: IndentScan) -> LStep:
  match sc:
    case IndentScan{_,SNil{}}: LDone{laz(stk,ln,rev,syms)}
    case IndentScan{+col,SCon{Chr{+u},+t}}:
      match u:
        case 10: LNext{t,True{},True{},stk,d,U32.add(ln,1),rev,syms}
        case 35: LNext{lak(t),True{},True{},stk,d,ln,rev,syms}
        case _:
          +s1: String = SCon{Chr{u},t}
          Bool.pick(LStep,U32.is_gt(col,lat(stk)),
            LNext{s1,False{},True{},Con{col,stk},d,ln,Con{Tok{TkIndent{},ln},rev},syms},
            lau(stk,True{},0,col,ln,rev,s1,d,syms))
def la1(+val: U32,rt: String,+stk: List<&2,U32>,+d: U32,+ln: U32,+rev: List<&2,Tok>,+syms: SymTab) -> LStep:
  match rt:
    case SCon{Chr{43},SCon{Chr{43},rt2}}:
      LNext{rt2,False{},False{},stk,d,ln,Con{Tok{TkSym{278},ln},Con{Tok{TkNum{val},ln},rev}},syms}
    case SCon{Chr{43},+rt1}:
      Bool.pick(LStep,lag(17n,True{},rt1),lay(syms,"nat successor requires Nat, not U32"),
        LNext{rt1,False{},False{},stk,d,ln,Con{Tok{TkSym{277},ln},Con{Tok{TkNum{val},ln},rev}},syms})
    case other:
      LNext{other,False{},False{},stk,d,ln,Con{Tok{TkNum{val},ln},Con{Tok{TkSym{279},ln},rev}},syms}
def la2(raw: String,+stk: List<&2,U32>,+d: U32,+ln: U32,+rev: List<&2,Tok>,+syms: SymTab,ns: NumScan) -> LStep:
  match ns:
    case NumScan{val,hi,_,_,exp,SNil{}}:
      Bool.pick(LStep,Bool.or(U32.is_gt(hi,0),U32.is_gt(exp,0)),lay(syms,"u32 literal overflow"),
        lax(SNil{},TkNum{val},stk,d,ln,rev,syms))
    case NumScan{+val,hi,_,_,exp,SCon{+rc,+rt}}:
      +ru = Char.to_u32(rc)
      is_f = Bool.or(Bool.and(U32.is_eq(ru,46),lab(laf(rt))),
        Bool.and(Bool.or(U32.is_eq(ru,101),U32.is_eq(ru,69)),laq(rt)))
      +ovf = Bool.or(U32.is_gt(hi,0),U32.is_gt(exp,0))
      Bool.pick(LStep,is_f,l_sc(0,stk,d,ln,rev,syms,lar(raw,True{},Chr{0},0,SNil{})),
        Bool.pick(LStep,U32.is_eq(ru,110),Bool.pick(LStep,ovf,lay(syms,"nat literal overflow (up to 4294967295n)"),
            la1(val,rt,stk,d,ln,rev,syms)),Bool.pick(LStep,ovf,lay(syms,"u32 literal overflow"),
            lax(SCon{rc,rt},TkNum{val},stk,d,ln,rev,syms))))
def la3(stk: List<&2,U32>,d: U32,ln: U32,rev: List<&2,Tok>,syms: SymTab,ns: NumScan) -> LStep:
  match ns:
    case NumScan{val,_,_,_,_,SCon{Chr{125},SCon{Chr{39},t2}}}: lax(t2,TkChr{val},stk,d,ln,rev,syms)
    case _: lay(syms,"unterminated char escape")
def la4(t: String,stk: List<&2,U32>,d: U32,ln: U32,rev: List<&2,Tok>,syms: SymTab) -> LStep:
  match t:
    case SCon{Chr{92},SCon{Chr{117},SCon{Chr{123},t3}}}:
      la3(stk,d,ln,rev,syms,lap(t3,True{},Chr{0},True{},0,0,0,0,0))
    case SCon{Chr{92},SCon{Chr{+ec},SCon{_,t3}}}:
      v = Bool.pick(U32,U32.is_eq(ec,48),0,Bool.pick(U32,U32.is_eq(ec,114),13,
        Bool.pick(U32,U32.is_eq(ec,116),9,Bool.pick(U32,U32.is_eq(ec,110),10,ec))))
      lax(t3,TkChr{v},stk,d,ln,rev,syms)
    case SCon{Chr{92},_}: lay(syms,"unterminated char escape")
    case SCon{c1,SCon{_,t2}}: lax(t2,TkChr{Char.to_u32(c1)},stk,d,ln,rev,syms)
    case _: lay(syms,"unterminated char literal")
def la6(+u: U32,t: String,sp: Bool,+stk: List<&2,U32>,+d: U32,+ln: U32,+rev: List<&2,Tok>,+syms: SymTab,is_u: Bool
) -> LStep:
  match t is_u:
    case _ True{}: lax(String.drop(t,6n),TkKw{17},stk,d,ln,rev,syms)
    case SNil{} False{}: lax(SNil{},TkSym{u},stk,laj(u,d),ln,rev,syms)
    case SCon{+c2,+t2} False{}:
      +u2 = Char.to_u32(c2)
      +u3 = laf(t2)
      is_lt = Bool.and(U32.is_eq(u,60),Bool.and(U32.is_eq(u2,38),U32.is_eq(u3,62)))
      +d_op = Bool.pick(U32,Bool.and(U32.is_eq(u,46),U32.is_eq(u3,46)),
        Bool.pick(U32,U32.is_eq(u2,38),273,Bool.pick(U32,U32.is_eq(u2,124),274,
          Bool.pick(U32,U32.is_eq(u2,94),275,0))),0)
      +dop = Bool.pick(U32,U32.is_gt(d_op,0),d_op,Bool.pick(U32,is_lt,272,0))
      +s2 = lai(u,u2)
      u_emit = Bool.pick(U32,Bool.and(U32.is_eq(u,43),Bool.and(sp,lex_is_sp(u2))),276,u)
      Bool.pick(LStep,U32.is_gt(dop,0),lax(String.drop(t2,1n),TkSym{dop},stk,d,ln,rev,syms),
        Bool.pick(LStep,U32.is_zero(s2),lax(SCon{c2,t2},TkSym{u_emit},stk,laj(u,d),ln,rev,syms),
          lax(t2,TkSym{s2},stk,d,ln,rev,syms)))
def la8(ch: Char,+u: U32,+t: String,sp: Bool,
  +stk: List<&2,U32>,+d: U32,+ln: U32,+rev: List<&2,Tok>,+syms: SymTab,alp: Bool,dig: Bool) -> LStep:
  match alp dig:
    case True{} _: l_sc(2,stk,d,ln,rev,syms,lan(t,True{},Chr{0},SCon{ch,SNil{}}))
    case False{} True{}:
      +pk = laf(t)
      +dg = U32.sub(u,48)
      Bool.pick(LStep,Bool.and(U32.is_eq(u,48),Bool.or(U32.is_eq(pk,120),U32.is_eq(pk,88))),
        lay(syms,"invalid hex literal"),la2(SCon{Chr{u},t},stk,d,ln,rev,syms,
          lap(t,True{},Chr{0},False{},dg,0,1,Bool.pick(U32,U32.is_gt(dg,0),1,0),0)))
    case False{} False{}:
      la6(u,t,sp,stk,d,ln,rev,syms,Bool.and(U32.is_eq(u,64),String.starts_with(t,"unsafe")))
def la9(s: String,sp: Bool,+stk: List<&2,U32>,+d: U32,+ln: U32,+rev: List<&2,Tok>,+syms: SymTab) -> LStep:
  match s:
    case SNil{}: LDone{laz(stk,ln,rev,syms)}
    case SCon{Chr{+u},t}:
      match u:
        case 32: LNext{t,False{},True{},stk,d,ln,rev,syms}
        case 9: LNext{t,False{},True{},stk,d,ln,rev,syms}
        case 13: LNext{t,False{},True{},stk,d,ln,rev,syms}
        case 35: LNext{lak(t),False{},True{},stk,d,ln,rev,syms}
        case 10:
          +z = U32.is_zero(d)
          rev2 = Bool.pick(List<&2,Tok>,Bool.and(z,las(rev)),Con{Tok{TkNewline{},ln},rev},rev)
          LNext{t,z,True{},stk,d,U32.add(ln,1),rev2,syms}
        case 34: l_sc(1,stk,d,ln,rev,syms,lam(t,0,0,SNil{}))
        case 39: la4(t,stk,d,ln,rev,syms)
        case _: la8(Chr{u},u,t,sp,stk,d,ln,rev,syms,lae(u),lab(u))
def lba(fuel: Nat,st: LStep) -> LStep:
  match fuel st:
    case _ LDone{res}: LDone{res}
    case 0n s: s
    case 1n+p LNext{s,True{},_,stk,0,ln,rev,syms}:
      lba(p,la0(stk,0,ln,rev,syms,lal(s,0)))
    case 1n+p LNext{s,_,sp,stk,d,ln,rev,syms}:
      lba(p,la9(s,sp,stk,d,ln,rev,syms))
def lbb(outer: Nat,st: LStep) -> LexRes:
  match outer st:
    case _ LDone{res}: res
    case 0n LNext{_,_,_,stk,_,ln,rev,syms}: laz(stk,ln,rev,syms)
    case 1n+p s: lbb(p,lba(U32.to_nat(512),s))
