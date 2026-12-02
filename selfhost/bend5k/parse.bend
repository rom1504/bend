# bend5k/parse.bend — Continuation-Stack Layout-Aware Parser
type ParseRes is Data:
  ParseRes{ok: Bool,err: String,book: Book}
type PState is Data:
  PState{toks: List<&2,Tok>,syms: SymTab,next_cid: U32,err: String}
type PSym is Data:
  PSym{id: U32,st: PState}
type PBook is Data:
  PBook{ts: List<&2,TypeDef>,ds: List<&2,Def>,ls: List<&2,LawDef>}
type PVal is Data:
  VExpr{e: Expr}
  VExprs{es: List<&2,Expr>}
  VPat{p: Pat}
  VPats{ps: List<&2,Pat>}
  VParam{pm: Param}
  VParams{pms: List<&2,Param>}
  VCases{cs: List<&2,Case>}
  VStmts{ss: List<&2,Stmt>}
  VCtors{cs: List<&2,CtorDef>}
  VStr{s: String}
type PGoal is Data:
  GTop{bk: PBook}
  GExpr{}
  GUnary{}
  GPost{lhs: Expr}
  GBin{min_p: U32,lhs: Expr}
  GArrow{no_gt: Bool}
  GTypeArg{}
  GSuite{}
  GBlock{}
  GPat{}
  GParam{erased: Bool,dup: Bool,mode: U32}
  GExprList{cc: U32,acc: List<&2,Expr>}
  GPatList{cc: U32,eat: Bool,acc: List<&2,Pat>}
  GParams{cc: U32,acc: List<&2,Param>}
  GCases{acc: List<&2,Case>}
  GLamMat{acc: List<&2,Case>}
  GDo{acc: List<&2,Stmt>}
  GCtors{ind: Bool,acc: List<&2,CtorDef>}
  GLawBody{lsym: U32,pms: List<&2,Param>,bk: PBook}
  GFimp{path: String}
type PKont is Data:
  KPatList{cc: U32,eat: Bool,acc: List<&2,Pat>}
  KPatCtr{id: U32}
  KPatSucc{n: U32,sid: U32}
  KPatCons{lhs: Pat}
  KPWrap{is_list: Bool}
  KParamTy{id: U32,erased: Bool,dup: Bool}
  KParams{cc: U32,acc: List<&2,Param>}
  KExprList{cc: U32,acc: List<&2,Expr>}
  KWrapExprs{is_list: Bool}
  KParenTy{acc: List<&2,Expr>,e: Expr}
  KBrace{}
  KBraceTy{e: Expr}
  KBrackFirst{}
  KArrTy{e0: Expr}
  KArrLen{e0: Expr,is_mul: Bool}
  KPostCall{lhs: Expr,is_ctr: Bool}
  KPostArrIdx{lhs: Expr}
  KPostArrSet{lhs: Expr,idx: Expr}
  KUnOp{op: U32}
  KBinRhs0{min_p: U32,prec: U32,op: U32,lhs: Expr}
  KBinRhs{min_p: U32,op: U32,lhs: Expr}
  KArrowBin{no_gt: Bool}
  KArrowLhs{no_gt: Bool}
  KMatchScruts{}
  KMatchCases{sc: List<&2,Expr>}
  KCaseBody{acc: List<&2,Case>,pats: List<&2,Pat>}
  KCaseHead{acc: List<&2,Case>}
  KIfCond{}
  KIfThen{cond: Expr}
  KIfElse{cond: Expr,thn: Expr}
  KDoStmt{acc: List<&2,Stmt>,is_ret: Bool}
  KDoPat{acc: List<&2,Stmt>,is_bind: Bool}
  KDoVal{acc: List<&2,Stmt>,pt: Pat,is_bind: Bool}
  KEatExpr{sym: U32,msg: String}
  KDoHdr{msym: U32}
  KDoWrap{hdr: Expr}
  KBlkLetPat{er: Bool}
  KBlkForkPats{ps: List<&2,Pat>}
  KBlkForkExprs{cur: Pat,rem: List<&2,Pat>,ind: Bool}
  KBlkLetVal{pt: Pat,er: Bool,ty: Maybe<&2,Expr>}
  KBlkLetBody{pt: Pat,val: Expr}
  KBlkExpr{}
  KILetPat{}
  KILetVal{pt: Pat,ty: Maybe<&2,Expr>}
  KLetTy{sym: U32,msg: String,pt: Pat,er: Bool,is_blk: Bool}
  KLam{no_gt: Bool}
  KLamBody{pms: List<&2,Param>}
  KPiPm{no_gt: Bool,is_ex: Bool}
  KPiBody{pm: Param,is_ex: Bool}
  KBinOnly{no_gt: Bool}
  KRewriteEq{}
  KRewriteMot{eq: Expr}
  KRewriteBody{eq: Expr,mot: Expr}
  KLamMatArm{csym: U32,acc: List<&2,Case>}
  KCtorFs{ind: Bool,csym: U32,cid: U32,acc: List<&2,CtorDef>}
  KTypePms{tsym: U32,bk: PBook}
  KTypeCtors{tsym: U32,pms: List<&2,Param>,is_data: Bool,ksym: U32,bk: PBook}
  KLaw{kind: U32,lsym: U32,pms: List<&2,Param>,bk: PBook}
  KDefPms{dsym: U32,is_unsafe: Bool,bk: PBook}
  KDefRet{dsym: U32,is_unsafe: Bool,pms: List<&2,Param>,bk: PBook}
  KDefBody{dsym: U32,is_unsafe: Bool,pms: List<&2,Param>,ret: Maybe<&2,Expr>,bk: PBook}
type PStep is Data:
  SEval{g: PGoal,st: PState,ks: List<&2,PKont>}
  SApply{v: PVal,st: PState,ks: List<&2,PKont>}
  SDone{ts: List<&2,TypeDef>,ds: List<&2,Def>,ls: List<&2,LawDef>,st: PState}
def paa(st: PState) -> Bool:
  PState{_,_,_,err} = st
  Bool.not(String.is_empty(err))
def pab(st: PState,msg: String) -> PState:
  PState{toks,syms,ncid,+err} = st
  PState{toks,syms,ncid,Bool.pick(String,String.is_empty(err),msg,err)}
def pac(st: PState) -> TokKind:
  match st:
    case PState{Con{Tok{k,_},_},_,_,_}: k
    case _: TkEof{}
def pae(st: PState) -> List<&2,Tok>:
  PState{toks,_,_,_} = st
  toks
def paf(st: PState) -> PState:
  match st:
    case PState{Con{_,t},syms,ncid,err}: PState{t,syms,ncid,err}
    case PState{Nil{},syms,ncid,err}: PState{Nil{},syms,ncid,err}
def pag(st: PState,name: String,k: U32 -> PState -> PStep) -> PStep:
  PState{toks,syms,ncid,err} = st
  b5k_un_sym(PStep,symtab_intern(syms,name),syms2=>id=>k(id,PState{toks,syms2,ncid,err}))
def pah(st: PState,is_kw: Bool,code: U32) -> Bool:
  match st is_kw:
    case PState{Con{Tok{TkSym{c},_},_},_,_,_} False{}: U32.is_eq(c,code)
    case PState{Con{Tok{TkKw{c},_},_},_,_,_} True{}: U32.is_eq(c,code)
    case _ _: False{}
def pai(st: PState,code: U32) -> Bool: pah(st,False{},code)
def paj(st: PState,code: U32) -> Bool: pah(st,True{},code)
def pal(st: PState) -> U32:
  match st:
    case PState{Con{Tok{TkIndent{},_},_},_,_,_}: 1
    case PState{Con{Tok{TkIdent{_},_},_},_,_,_}: 2
    case PState{Con{Tok{TkNewline{},_},_},_,_,_}: 3
    case PState{Con{Tok{TkDedent{},_},_},_,_,_}: 4
    case PState{Con{Tok{TkEof{},_},_},_,_,_}: 5
    case PState{Nil{},_,_,_}: 5
    case _: 0
def pam(st: PState) -> Bool: U32.is_eq(pal(st),1)
def pan(+st: PState) -> Bool: Bool.or(paa(st),U32.is_ge(pal(st),4))
def pao(toks: List<&2,Tok>,mode: U32) -> List<&2,Tok>:
  match toks mode:
    case Con{Tok{TkNewline{},_},t} 0: pao(t,0)
    case xs 0: xs
    case Con{Tok{TkNewline{},_},t} 3: pao(t,3)
    case Con{Tok{TkIndent{},_},t} 3: pao(t,3)
    case Con{Tok{TkDedent{},_},t} 3: pao(t,3)
    case xs 3: xs
    case Nil{} _: Nil{}
    case Con{Tok{TkEof{},l},t} _: Con{Tok{TkEof{},l},t}
    case Con{Tok{TkNewline{},l},t} 2: Con{Tok{TkNewline{},l},t}
    case Con{Tok{TkNewline{},_},t} 1: t
    case Con{Tok{TkSym{58},l},t} 2: Con{Tok{TkSym{58},l},t}
    case Con{_,t} m: pao(t,m)
def paq(mode: U32,st: PState) -> PState:
  PState{toks,syms,ncid,err} = st
  PState{pao(toks,mode),syms,ncid,err}
def pas(st: PState) -> PState: paq(0,st)
def pau(st: PState) -> PState: paq(3,st)
def paw(st: PState,name: String) -> Bool:
  match st:
    case PState{Con{Tok{TkIdent{id},_},_},syms,_,_}: String.eq(symtab_name(syms,id),name)
    case _: False{}
def pax(+st: PState,code: U32,msg: String) -> PState:
  Bool.pick(PState,pai(st,code),paf(st),pab(st,msg))
def pay(+st: PState,code: U32,msg: String) -> PState:
  Bool.pick(PState,paj(st,code),paf(st),pab(st,msg))
def paz(+st: PState,+cc: U32) -> Bool:
  Bool.or(paa(st),Bool.or(Bool.or(pai(st,cc),Bool.and(U32.is_eq(cc,62),pai(st,270))),U32.is_eq(pal(st),5)) )
def pa0(st: PState,from_c: U32,to_c: U32) -> PState:
  match st:
    case PState{Con{Tok{TkSym{+c},l},t},syms,ncid,err}:
      PState{Con{Tok{TkSym{Bool.pick(U32,U32.is_eq(c,from_c),to_c,c)},l},t},syms,ncid,err}
    case other: other
def pa2(+st: PState,+cc: U32,msg: String) -> PState:
  Bool.pick(PState,Bool.and(U32.is_eq(cc,62),pai(st,270)),pa0(st,270,62),pax(st,cc,msg))
def pa3(ok: Bool,st: PState) -> PState:
  match ok:
    case True{}: paf(st)
    case False{}: st
def pa4(st: PState) -> PState:
  +st1 = pas(st)
  pa3(U32.is_eq(pal(st1),4),st1)
def pa5(+st: PState,code: U32) -> PState: pa3(pai(st,code),st)
def pa6(st: PState,id: U32,s: String) -> Bool:
  PState{_,syms,_,_} = st
  String.eq(symtab_name(syms,id),s)
def pa7(xs: List<&2,U32>,hit: Bool,+v: U32) -> Bool:
  match xs hit:
    case _ True{}: True{}
    case Nil{} False{}: False{}
    case Con{h,t} False{}: pa7(t,U32.is_eq(h,v),v)
def p_u32_mem(xs: List<&2,U32>,+v: U32) -> Bool: pa7(xs,False{},v)
def pa8(xs: List<&2,String>,+st: PState,+id: U32) -> Bool:
  match xs:
    case Nil{}: False{}
    case Con{h,t}: Bool.or(pa6(st,id,h),pa8(t,st,id))
def p_is_nil(-A: Data,xs: List<&2,A>) -> Bool:
  match xs:
    case Nil{}: True{}
    case _: False{}
def pa9(bk: PBook,st: PState) -> PStep:
  PBook{ts,ds,ls} = bk
  SDone{b5k_list_rev(TypeDef,ts),b5k_list_rev(Def,ds),b5k_list_rev(LawDef,ls),st}
def pba(c: U32) -> Bool:
  match c:
    case 59: True{}
    case 257: True{}
    case 61: True{}
    case 266: True{}
    case 41: True{}
    case 93: True{}
    case 125: True{}
    case _: False{}
def pbb(toks: List<&2,Tok>,done: Bool,hit: Bool,+target: U32,+d: U32) -> Bool:
  match toks done:
    case _ True{}: hit
    case Nil{} False{}: False{}
    case Con{Tok{TkNewline{},_},_} False{}: False{}
    case Con{Tok{TkIndent{},_},_} False{}: False{}
    case Con{Tok{TkDedent{},_},_} False{}: False{}
    case Con{Tok{TkEof{},_},_} False{}: False{}
    case Con{Tok{TkSym{+c},_},t} False{}:
      +z = U32.is_zero(d)
      +eq = Bool.and(z,U32.is_eq(c,target))
      pbb(t,Bool.or(eq,Bool.and(z,pba(c))),eq,target,lxaj(c,d))
    case Con{_,t} False{}: pbb(t,False{},False{},target,d)
def pbc(toks: List<&2,Tok>,target: U32) -> Bool:
  match toks:
    case Con{Tok{TkKw{_},_},_}: False{}
    case xs: pbb(xs,False{},False{},target,0)
def pbd(fuel: Nat,done: Bool,hit: Bool,toks: List<&2,Tok>,+d: U32) -> Bool:
  match fuel done toks:
    case _ True{} _: hit
    case 1n+p False{} Con{Tok{TkSym{40},_},t}: pbd(p,False{},False{},t,U32.add(d,1))
    case 1n+p False{} Con{Tok{TkSym{41},_},Con{Tok{TkSym{257},l},t}}:
      pbd(p,U32.is_eq(d,1),True{},Con{Tok{TkSym{257},l},t},U32.sub(d,1))
    case 1n+p False{} Con{Tok{TkSym{41},_},t}: pbd(p,U32.is_eq(d,1),False{},t,U32.sub(d,1))
    case 1n+p False{} Con{Tok{TkEof{},_},_}: False{}
    case 1n+p False{} Con{_,t}: pbd(p,False{},False{},t,d)
    case _ _ _: False{}
def pbe(toks: List<&2,Tok>) -> Bool:
  match toks:
    case Con{Tok{TkIdent{_},_},Con{Tok{TkSym{257},_},_}}: True{}
    case Con{Tok{TkSym{+c1},_},Con{Tok{TkIdent{_},_},Con{Tok{TkSym{257},_},_}}}:
      Bool.or(U32.is_eq(c1,43),Bool.or(U32.is_eq(c1,45),U32.is_eq(c1,126)))
    case Con{Tok{TkSym{40},_},t}: pbd(64n,False{},False{},t,1)
    case _: False{}
def pbf(toks: List<&2,Tok>) -> Bool:
  match toks:
    case Nil{}: True{}
    case Con{Tok{TkNewline{},_},_}: True{}
    case Con{Tok{TkDedent{},_},_}: True{}
    case Con{Tok{TkEof{},_},_}: True{}
    case Con{Tok{TkSym{c},_},_}:
      match c:
        case 40: True{}
        case 123: True{}
        case 44: True{}
        case 41: True{}
        case 93: True{}
        case 125: True{}
        case 58: True{}
        case 62: True{}
        case 270: True{}
        case 256: True{}
        case 38: True{}
        case 59: True{}
        case 266: True{}
        case 61: True{}
        case 42: True{}
        case 94: True{}
        case _: False{}
    case _: False{}
def pbg(toks: List<&2,Tok>,done: Bool,hit: Bool,+d: U32,+pd: U32) -> Bool:
  match toks done:
    case _ True{}: hit
    case Nil{} False{}: False{}
    case Con{Tok{TkEof{},_},_} False{}: False{}
    case Con{Tok{TkSym{59},_},t} False{}:
      Bool.pick(Bool,U32.is_zero(pd),False{},pbg(t,False{},False{},d,pd))
    case Con{Tok{TkSym{60},_},t} False{}:
      pbg(t,False{},False{},Bool.pick(U32,U32.is_zero(pd),U32.add(d,1),d),pd)
    case Con{Tok{TkSym{62},_},+t} False{}:
      +z = U32.is_zero(pd)
      +is1 = Bool.and(z,U32.is_eq(d,1))
      pbg(t,is1,Bool.and(is1,pbf(t)),Bool.pick(U32,z,U32.sub(d,1),d),pd)
    case Con{Tok{TkSym{270},l},+t} False{}:
      +z = U32.is_zero(pd)
      +is1 = Bool.and(z,U32.is_eq(d,1))
      +is2 = Bool.and(z,U32.is_eq(d,2))
      ok = Bool.pick(Bool,is2,pbf(t),Bool.and(is1,pbf(Con{Tok{TkSym{62},l},t})))
      pbg(t,Bool.or(is1,is2),ok,Bool.pick(U32,z,U32.sub(d,2),d),pd)
    case Con{Tok{TkSym{c},_},t} False{}: pbg(t,False{},False{},d,lxaj(c,pd))
    case Con{_,t} False{}: pbg(t,False{},False{},d,pd)
def pbh(c: U32) -> U32:
  match c:
    case 37: 580
    case 38: 389
    case 42: 578
    case 45: 513
    case 47: 579
    case 60: 214
    case 62: 216
    case 124: 262
    case 258: 212
    case 259: 213
    case 260: 215
    case 261: 217
    case 262: 133
    case 263: 70
    case 264: 543
    case 265: 478
    case 269: 456
    case 270: 457
    case 272: 389
    case 273: 389
    case 274: 262
    case 275: 327
    case 276: 512
    case 277: 544
    case _: 0
def pbi(ps: List<&2,Pat>) -> Pat:
  match ps:
    case Nil{}: PWild{}
    case Con{p,Nil{}}: p
    case Con{p,rest}: PPair{p,pbi(rest)}
def pbj(es: List<&2,Expr>) -> Expr:
  match es:
    case Nil{}: EUnit{}
    case Con{e,Nil{}}: e
    case Con{e,rest}: EPair{e,pbj(rest)}
def pbk(p: Pat,st: PState,ks: List<&2,PKont>) -> PStep:
  match st:
    case PState{Con{Tok{TkSym{265},_},t},syms,ncid,err}:
      SEval{GPat{},PState{t,syms,ncid,err},Con{KPatCons{p},ks}}
    case other: SApply{VPat{p},other,ks}
def pbl(n: Nat,+sid: U32,sub: Pat) -> Pat:
  match n:
    case 0n: sub
    case 1n+p: PCtr{sid,Con{pbl(p,sid,sub),Nil{}}}
def pbm(st1: PState,ks: List<&2,PKont>) -> PStep:
  match st1:
    case PState{Con{Tok{TkIdent{id},_},t},syms,ncid,err}:
      pbk(PVar{id,True{}},PState{t,syms,ncid,err},ks)
    case other: SEval{GPat{},other,ks}
def pbn(s: String,+sc: U32,+sn: U32) -> Pat:
  match s:
    case SNil{}: PCtr{sn,Nil{}}
    case SCon{c,t}: PCtr{sc,Con{PChr{Char.to_u32(c)},Con{pbn(t,sc,sn),Nil{}}}}
def pbo_id(+id: U32,st1: PState,ks: List<&2,PKont>) -> PStep:
  match st1:
    case PState{Con{Tok{TkSym{123},_},t},syms,ncid,err}:
      SEval{GPatList{125,True{},Nil{}},PState{t,syms,ncid,err},Con{KPatCtr{id},ks}}
    case +o: pbk(Bool.pick(Pat,pa6(o,id,"_"),PWild{},PVar{id,False{}}),o,ks)
def pbo_nm(n: U32,st1: PState,ks: List<&2,PKont>) -> PStep:
  match st1:
    case PState{Con{Tok{TkSym{277},_},t},syms,ncid,err}:
      pag(PState{t,syms,ncid,err},"Succ",sid=>st2=>SEval{GPat{},st2,Con{KPatSucc{n,sid},ks}})
    case PState{Con{Tok{TkSym{278},_},t},syms,ncid,err}:
      pag(PState{t,syms,ncid,err},"Succ",sid=>st2=>pbm(st2,Con{KPatSucc{n,sid},ks}))
    case o: pbk(PNum{n},o,ks)
def pbo(st: PState,ks: List<&2,PKont>,k: TokKind) -> PStep:
  match k:
    case TkSym{43}: pbm(paf(st),ks)
    case TkSym{45}: SEval{GPat{},paf(st),ks}
    case TkSym{126}: SEval{GPat{},paf(st),ks}
    case TkSym{279}: SEval{GPat{},paf(st),ks}
    case TkIdent{id}: pbo_id(id,paf(st),ks)
    case TkNum{0}: pbk(PNum{0},paf(st),ks)
    case TkNum{n}: pbo_nm(n,paf(st),ks)
    case TkFlt{b}: pbk(PNum{b},paf(st),ks)
    case TkChr{c}: pbk(PChr{c},paf(st),ks)
    case TkStr{str}: pag(paf(st),"SCon",sc=>st2=>pag(st2,"SNil",sn=>st3=>pbk(pbn(str,sc,sn),st3,ks)))
    case TkSym{40}: SEval{GPatList{41,True{},Nil{}},paf(st),Con{KPWrap{False{}},ks}}
    case TkSym{91}: SEval{GPatList{93,True{},Nil{}},paf(st),Con{KPWrap{True{}},ks}}
    case _: SApply{VPat{PWild{}},pab(st,"unexpected token in pattern"),ks}
def pbp_ty(+id: U32,+er: Bool,+dup: Bool,+mode: U32,st1: PState,+ks: List<&2,PKont>) -> PStep:
  match st1:
    case PState{Con{Tok{TkSym{58},_},t},syms,ncid,err}:
      +no_arr = U32.is_ge(mode,2)
      +no_gt = Bool.or(U32.is_eq(mode,1),U32.is_eq(mode,3))
      ks_ty = Bool.pick(List<&2,PKont>,no_arr,Con{KBinOnly{no_gt},Con{KParamTy{id,er,dup},ks}},
        Con{KParamTy{id,er,dup},ks})
      SEval{Bool.pick(PGoal,no_arr,GUnary{},Bool.pick(PGoal,no_gt,GTypeArg{},GExpr{})),PState{t,syms,ncid,err},ks_ty}
    case o: SApply{VParam{Param{id,None{},er,dup}},o,ks}
def pbp(+er: Bool,+dup: Bool,+mode: U32,+st: PState,+ks: List<&2,PKont>,k: TokKind) -> PStep:
  match k:
    case TkSym{43}: SEval{GParam{er,True{},mode},paf(st),ks}
    case TkSym{45}: SEval{GParam{True{},dup,mode},paf(st),ks}
    case TkSym{126}:
      Bool.pick(PStep,U32.is_ge(mode,2),
        SApply{VParam{Param{0,None{},er,dup}},pab(st,"unexpected '~' in function type"),ks},
        SEval{GParam{True{},True{},mode},paf(st),ks})
    case TkIdent{id}: pbp_ty(id,er,dup,mode,paf(st),ks)
    case _: SApply{VParam{Param{0,None{},er,dup}},pab(st,"expected parameter name"),ks}
def pbq_nl(st: PState,ks: List<&2,PKont>) -> PStep:
  match st:
    case PState{Con{Tok{TkNum{v},_},t},syms,ncid,err}: SEval{GPost{EAnn{ENum{v},ESet{}}},PState{t,syms,ncid,err},ks}
    case other: SApply{VExpr{EHole{}},pab(other,"expected nat literal"),ks}
def pbq_up(st: PState) -> Bool:
  match st:
    case PState{Con{Tok{TkIdent{id},_},_},syms,_,_}: lxaa(lxaf(symtab_name(syms,id)),65,90)
    case _: False{}
def pbq(+st: PState,+ks: List<&2,PKont>,k: TokKind) -> PStep:
  match k:
    case TkSym{279}: pbq_nl(paf(st),ks)
    case TkSym{43}:
      +st1 = paf(st)
      Bool.pick(PStep,pbq_up(st1),SEval{GUnary{},st1,ks},
        SApply{VExpr{EHole{}},pab(st,"unexpected '+' in expression"),ks})
    case TkSym{33}: SEval{GUnary{},paf(st),Con{KUnOp{1},ks}}
    case TkSym{126}: SEval{GUnary{},paf(st),Con{KUnOp{1},ks}}
    case TkSym{37}: SEval{GUnary{},paf(st),Con{KRewriteEq{},ks}}
    case TkSym{92}:
      +st1 = paf(st)
      Bool.pick(PStep,pai(st1,123),SEval{GLamMat{Nil{}},paf(st1),ks},
        SApply{VExpr{EHole{}},pab(st,"unexpected token in expression"),ks})
    case TkNum{v}: SEval{GPost{ENum{v}},paf(st),ks}
    case TkFlt{b}: SEval{GPost{EFlt{b}},paf(st),ks}
    case TkChr{c}: SEval{GPost{EChr{c}},paf(st),ks}
    case TkStr{str}: SEval{GPost{EStr{str}},paf(st),ks}
    case TkIdent{id}: SEval{GPost{EVar{id}},paf(st),ks}
    case TkSym{63}: SEval{GPost{EHole{}},paf(st),ks}
    case TkSym{267}: SEval{GPost{EAnn{ENum{1},EUnit{}}},paf(st),ks}
    case TkSym{268}: SEval{GPost{EAnn{ENum{2},EUnit{}}},paf(st),ks}
    case TkSym{271}: SEval{GPost{EAnn{ENum{0},EUnit{}}},paf(st),ks}
    case TkSym{40}: SEval{GExprList{41,Nil{}},paf(st),Con{KWrapExprs{False{}},ks}}
    case TkSym{91}:
      +st1 = paf(st)
      Bool.pick(PStep,pai(st1,93),SEval{GPost{EList{Nil{}}},paf(st1),ks},SEval{GExpr{},st1,Con{KBrackFirst{},ks}})
    case TkSym{123}:
      +st1 = paf(st)
      Bool.pick(PStep,pai(st1,125),SEval{GPost{ERefl{}},paf(st1),ks},
        Bool.pick(PStep,Bool.and(pai(st1,258),pai(paf(st1),125)),
          SEval{GPost{ERefl{}},paf(paf(st1)),ks},SEval{GExpr{},st1,Con{KBrace{},ks}}))
    case _: SApply{VExpr{EHole{}},pab(st,"unexpected token in expression"),ks}
def pbr(err: Bool,lhs: Expr,+st: PState,+ks: List<&2,PKont>,k: TokKind) -> PStep:
  match err lhs k:
    case True{} l _: SApply{VExpr{l},st,ks}
    case False{} l TkSym{40}: SEval{GExprList{41,Nil{}},paf(st),Con{KPostCall{l,False{}},ks}}
    case False{} +l TkSym{33}:
      +st1 = paf(st)
      Bool.pick(PStep,pai(st1,40),
        SEval{GExprList{41,Nil{}},paf(st1),Con{KPostCall{l,False{}},ks}},SApply{VExpr{l},st,ks})
    case False{} EVar{id} TkSym{123}: SEval{GExprList{125,Nil{}},paf(st),Con{KPostCall{EVar{id},True{}},ks}}
    case False{} l TkSym{91}: SEval{GExpr{},paf(st),Con{KPostArrIdx{l},ks}}
    case False{} EVar{+id} TkSym{60}:
      is_bt = pa8(["List","Array","Maybe","Either","Result","Map","Sigma","Pair","Poll","Chan","IO","Word"],st,id)
      fn = Bool.pick(Expr,is_bt,EVar{id},EAnn{EVar{id},ESet{}})
      Bool.pick(PStep,pbg(pae(paf(st)),False{},False{},1,0),
        SEval{GExprList{62,Nil{}},paf(st),Con{KPostCall{fn,False{}},ks}},SApply{VExpr{EVar{id}},st,ks})
    case False{} +l TkSym{60}:
      Bool.pick(PStep,pbg(pae(paf(st)),False{},False{},1,0),
        SEval{GExprList{62,Nil{}},paf(st),Con{KPostCall{l,False{}},ks}},SApply{VExpr{l},st,ks})
    case _ l _: SApply{VExpr{l},st,ks}
def pbs(err: Bool,+min_p: U32,+lhs: Expr,+st: PState,+ks: List<&2,PKont>,k: TokKind) -> PStep:
  match err k:
    case True{} _: SApply{VExpr{lhs},st,ks}
    case False{} TkSym{+c}:
      +no_gt = U32.is_ge(min_p,16)
      +mp = Bool.pick(U32,no_gt,U32.sub(min_p,16),min_p)
      +info = pbh(c)
      +prec = U32.shrn(info,6n)
      ok = Bool.and(Bool.and(U32.is_gt(prec,0),U32.is_ge(prec,mp)),
        Bool.not(Bool.and(no_gt,Bool.or(U32.is_eq(c,62),U32.is_eq(c,270)))) )
      Bool.pick(PStep,ok,SEval{GUnary{},pas(paf(st)),Con{KBinRhs0{min_p,prec,U32.and(info,63),lhs},ks}},
        SApply{VExpr{lhs},st,ks})
    case False{} TkNewline{}:
      +st1 = pau(st)
      +mp = Bool.pick(U32,U32.is_ge(min_p,16),U32.sub(min_p,16),min_p)
      Bool.pick(PStep,Bool.and(pai(st1,264),U32.is_ge(8,mp)),
        SEval{GUnary{},pas(paf(st1)),Con{KBinRhs0{min_p,8,31,lhs},ks}},
        Bool.pick(PStep,Bool.and(pai(st1,38),U32.is_ge(6,mp)),
          SEval{GUnary{},pas(paf(st1)),Con{KBinRhs0{min_p,6,B5K_OP_AND(),lhs},ks}},SApply{VExpr{lhs},st,ks}))
    case _ _: SApply{VExpr{lhs},st,ks}
def pbu_do(st1: PState,ks: List<&2,PKont>) -> PStep:
  match st1:
    case PState{Con{Tok{TkIdent{msym},_},Con{Tok{TkSym{60},_},t}},syms,ncid,e}:
      SEval{GExprList{62,Nil{}},PState{t,syms,ncid,e},Con{KDoHdr{msym},ks}}
    case o: SApply{VExpr{EHole{}},pab(o,"expected '<' after do monad"),ks}
def pbu(err: Bool,+st: PState,+ks: List<&2,PKont>,k: TokKind) -> PStep:
  match err k:
    case True{} _: SApply{VExpr{EHole{}},st,ks}
    case False{} TkKw{5}: SEval{GExprList{58,Nil{}},paf(st),Con{KMatchScruts{},ks}}
    case False{} TkKw{7}: SEval{GExpr{},paf(st),Con{KIfCond{},ks}}
    case False{} TkKw{9}: pbu_do(paf(st),ks)
    case False{} TkSym{64}: SEval{GParam{False{},False{},2},paf(st),Con{KPiPm{False{},False{}},ks}}
    case False{} TkSym{38}: SEval{GParam{False{},False{},2},paf(st),Con{KPiPm{False{},True{}},ks}}
    case _ _:
      Bool.pick(PStep,pbe(pae(st)),Bool.pick(PStep,pai(st,40),
        SEval{GParams{41,Nil{}},paf(st),Con{KLam{False{}},ks}},
        SEval{GParam{False{},False{},0},st,Con{KLam{False{}},ks}}),
        Bool.pick(PStep,pbc(pae(st),61),SEval{GPat{},st,Con{KILetPat{},ks}},SEval{GArrow{False{}},st,ks}))
def pbv(+path: String,st2: PState,ks: List<&2,PKont>) -> PStep:
  match st2:
    case PState{Con{Tok{TkStr{p},_},t},syms,ncid,err}:
      SEval{GFimp{Bool.pick(String,String.is_empty(path),p,path)},PState{t,syms,ncid,err},ks}
    case other: SEval{GFimp{path},paq(1,other),ks}
def pbw(st: PState) -> U32:
  match st:
    case PState{Con{Tok{TkIdent{kid},_},
      Con{Tok{TkSym{40},_},Con{Tok{TkIdent{asym},_},Con{Tok{TkSym{41},_},_}}}},syms,_,_}:
      Bool.pick(U32,String.eq(symtab_name(syms,kid),"Kind"),U32.add(asym,1),0)
    case _: 0
def pbx(+tsym: U32,+pms: List<&2,Param>,+st: PState,+bk: PBook) -> PStep:
  PBook{ts,ds,ls} = bk
  +st1 = pay(st,4,"expected 'is' in type")
  ok_k = Bool.or(paa(st1),Bool.or(paw(st1,"Data"),Bool.or(paw(st1,"Type"),paw(st1,"Kind"))) )
  +st1b = Bool.pick(PState,ok_k,st1,pab(st1,"expected kind (Data, Type, or Kind) after 'is'"))
  +is_data = paw(st1b,"Data")
  +ksym = pbw(st1b)
  +st3 = pas(pax(paq(2,st1b),58,"expected ':' in type"))
  Bool.pick(PStep,pam(st3),SEval{GCtors{True{},Nil{}},paf(st3),Con{KTypeCtors{tsym,pms,is_data,ksym,bk},Nil{}}},
    Bool.pick(PStep,U32.is_eq(pal(st3),2),
      SEval{GCtors{False{},Nil{}},st3,Con{KTypeCtors{tsym,pms,is_data,ksym,bk},Nil{}}},
      SEval{GTop{PBook{Con{TypeDef{tsym,pms,is_data,Nil{}},ts},ds,ls}},st3,Nil{}}))
def pby(+dsym: U32,+is_u: Bool,+pms: List<&2,Param>,+ret: Maybe<&2,Expr>,st: PState,+bk: PBook) -> PStep:
  +st1 = pax(pau(st),58,"expected ':' in def")
  +st2 = pas(st1)
  +ind = pam(st2)
  +st3 = pas(pa3(ind,st2))
  Bool.pick(PStep,Bool.or(ind,U32.is_eq(pal(st1),3)),Bool.pick(PStep,paj(st3,11),
      SEval{GFimp{""},st3,Con{KDefBody{dsym,is_u,pms,ret,bk},Nil{}}},
      SEval{GBlock{},st3,Con{KDefBody{dsym,is_u,pms,ret,bk},Nil{}}}),
    SEval{GExpr{},st2,Con{KDefBody{dsym,is_u,pms,ret,bk},Nil{}}})
def pbz(+dsym: U32,+is_u: Bool,+pms: List<&2,Param>,+st: PState,+bk: PBook) -> PStep:
  +st1 = pau(st)
  Bool.pick(PStep,pai(st1,256),SEval{GExpr{},pau(paf(st1)),Con{KDefRet{dsym,is_u,pms,bk},Nil{}}},
    pby(dsym,is_u,pms,None{},st,bk) )
def pb0(kind: U32,st: PState,+bk: PBook) -> PStep:
  match kind st:
    case 2 PState{Con{Tok{TkIdent{+sym},_},t},syms,ncid,err}:
      +st1: PState = PState{t,syms,ncid,err}
      +is_la = pai(st1,266)
      st_p = Bool.pick(PState,is_la,pa0(st1,266,45),paf(st1))
      Bool.pick(PStep,pai(st1,265),pbx(sym,Nil{},paf(st1),bk),Bool.pick(PStep,Bool.or(pai(st1,60),is_la),
          SEval{GParams{62,Nil{}},st_p,Con{KTypePms{sym,bk},Nil{}}},pbx(sym,Nil{},st1,bk) ) )
    case 3 PState{Con{Tok{TkIdent{sym},_},t},syms,ncid,err}:
      +st2 = pas(pax(PState{t,syms,ncid,err},58,"expected ':' after law"))
      SEval{GLawBody{sym,Nil{},bk},pa3(pam(st2),st2),Nil{}}
    case +k PState{Con{Tok{TkIdent{+sym},_},t},syms,ncid,err}:
      +st0: PState = PState{t,syms,ncid,err}
      +is_u = Bool.or(U32.is_eq(k,4),pai(st0,63))
      +st1 = pa5(st0,63)
      Bool.pick(PStep,pai(st1,40),SEval{GParams{41,Nil{}},paf(st1),Con{KDefPms{sym,is_u,bk},Nil{}}},
        pbz(sym,is_u,Nil{},st1,bk) )
    case _ other: pa9(bk,pab(other,"expected declaration name"))
def pb3(+st1: PState,+bk: PBook,k: TokKind) -> PStep:
  PBook{ts,ds,ls} = bk
  match k:
    case TkKw{11}:
      ok = Bool.and(p_is_nil(TypeDef,ts),Bool.and(p_is_nil(Def,ds),p_is_nil(LawDef,ls)))
      Bool.pick(PStep,ok,SEval{GTop{bk},paq(1,st1),Nil{}},pa9(bk,pab(st1,"import must appear before declarations")))
    case TkKw{2}: pb0(2,paf(st1),bk)
    case TkKw{3}: pb0(3,paf(st1),bk)
    case TkKw{17}: pb0(4,pay(pas(paf(st1)),1,"expected 'def' after @unsafe"),bk)
    case TkKw{1}: pb0(1,paf(st1),bk)
    case TkDedent{}: SEval{GTop{bk},paf(st1),Nil{}}
    case _: pa9(bk,pab(st1,"unexpected top-level token"))
def pb4(ps: List<&2,Param>) -> Bool:
  match ps:
    case Nil{}: False{}
    case Con{Param{_,_,er,dup},t}: Bool.or(Bool.not(Bool.and(er,dup)),pb4(t))
def pb5(val: Expr,ty: Maybe<&2,Expr>) -> Expr:
  match ty:
    case None{}: val
    case Some{t}: EAnn{val,t}
def pb6(stop: Bool,g: PGoal,+st: PState,+ks: List<&2,PKont>) -> PStep:
  match stop g:
    case True{} GTop{bk}: pa9(bk,st)
    case False{} GTop{bk}: pb3(st,bk,pac(st))
    case True{} GSuite{}: SEval{GBlock{},paf(st),ks}
    case False{} GSuite{}: SEval{GExpr{},st,ks}
    case True{} GTypeArg{}:
      Bool.pick(PStep,pai(st,40),SEval{GParams{41,Nil{}},paf(st),Con{KLam{True{}},ks}},
        SEval{GParam{False{},False{},0},st,Con{KLam{True{}},ks}})
    case False{} GTypeArg{}: SEval{GArrow{True{}},st,ks}
    case True{} GBlock{}: SApply{VExpr{EUnit{}},pa4(st),ks}
    case False{} GBlock{}:
      Bool.pick(PStep,pbc(pae(st),61),
        SEval{GPat{},st,Con{KBlkLetPat{pai(st,45)},ks}},SEval{GExpr{},st,Con{KBlkExpr{},ks}} )
    case True{} GExprList{+cc,acc}:
      st2 = Bool.pick(PState,U32.is_eq(cc,58),st,pa2(st,cc,"expected closing delimiter"))
      SApply{VExprs{b5k_list_rev(Expr,acc)},st2,ks}
    case False{} GExprList{+cc,+acc}:
      not_hd = Bool.and(Bool.not(pai(st,40)),
        Bool.and(Bool.not(pbe(pae(st))),Bool.and(Bool.not(pai(st,64)),Bool.not(pai(st,38)))) )
      first_ta = Bool.and(U32.is_eq(cc,62),Bool.and(p_is_nil(Expr,acc),not_hd))
      g_el = Bool.pick(PGoal,U32.is_eq(cc,58),GArrow{False{}},Bool.pick(PGoal,U32.is_eq(cc,62),GTypeArg{},GExpr{}))
      SEval{g_el,st,Con{KExprList{Bool.pick(U32,first_ta,63,cc),acc},ks}}
    case True{} GPatList{+cc,eat,acc}:
      SApply{VPats{b5k_list_rev(Pat,acc)},Bool.pick(PState,eat,pax(st,cc,"expected closing delimiter"),st),ks}
    case False{} GPatList{cc,eat,acc}: SEval{GPat{},st,Con{KPatList{cc,eat,acc},ks}}
    case True{} GParams{cc,acc}:
      SApply{VParams{b5k_list_rev(Param,acc)},pa2(st,cc,"expected closing delimiter"),ks}
    case False{} GParams{+cc,acc}:
      SEval{GParam{False{},False{},Bool.pick(U32,U32.is_eq(cc,62),1,0)},st,Con{KParams{cc,acc},ks}}
    case True{} GCases{acc}: SApply{VCases{b5k_list_rev(Case,acc)},pa4(st),ks}
    case False{} GCases{acc}: SEval{GPatList{58,False{},Nil{}},pay(st,6,"expected 'case'"),Con{KCaseHead{acc},ks}}
    case True{} GLamMat{acc}:
      SApply{VExpr{ELam{Con{Param{0,None{},False{},True{}},Nil{}},EMat{Con{EVar{0},Nil{}},b5k_list_rev(Case,acc)}}},
        pax(st,125,"expected '}'"),ks }
    case False{} GLamMat{acc}:
      match st:
        case PState{Con{Tok{TkIdent{+cid},_},Con{Tok{TkSym{58},_},t}},syms,ncid,err}:
          +st2: PState = PState{t,syms,ncid,err}
          SEval{GExpr{},st2,Con{KLamMatArm{Bool.pick(U32,pa6(st2,cid,"_"),0,U32.add(cid,1)),acc},ks}}
        case other: SEval{GExpr{},other,Con{KLamMatArm{0,acc},ks}}
    case True{} GDo{acc}: SApply{VStmts{b5k_list_rev(Stmt,acc)},pa4(st),ks}
    case False{} GDo{+acc}:
      +ts = pae(st)
      s2 = Bool.pick(PStep,pbc(ts,61),SEval{GPat{},st,Con{KDoPat{acc,False{}},ks}},
        SEval{GExpr{},st,Con{KDoStmt{acc,False{}},ks}})
      s1 = Bool.pick(PStep,pbc(ts,266),SEval{GPat{},st,Con{KDoPat{acc,True{}},ks}},s2)
      Bool.pick(PStep,paj(st,10),SEval{GExpr{},paf(st),Con{KDoStmt{acc,True{}},ks}},s1)
    case True{} GCtors{ind,acc}:
      SApply{VCtors{b5k_list_rev(CtorDef,acc)},Bool.pick(PState,ind,pa4(st),st),ks}
    case False{} GCtors{+ind,+acc}:
      match st:
        case PState{Con{Tok{TkIdent{+csym},_},t},syms2,+cid,err2}:
          +st3: PState = PState{t,syms2,U32.add(cid,1),err2}
          Bool.pick(PStep,pai(st3,123),SEval{GParams{125,Nil{}},paf(st3),Con{KCtorFs{ind,csym,cid,acc},ks}},
            SEval{GCtors{ind,Con{CtorDef{csym,cid,Nil{}},acc}},st3,ks})
        case other: SApply{VCtors{b5k_list_rev(CtorDef,acc)},pab(other,"expected ctor name"),ks}
    case _ _: SDone{Nil{},Nil{},Nil{},pab(st,"internal parser stop mismatch")}
def pb7(g: PGoal,+st: PState,+ks: List<&2,PKont>,pk: TokKind) -> PStep:
  match g pk:
    case GTop{bk} _:
      +st1 = pas(st)
      pb6(Bool.or(paa(st1),U32.is_eq(pal(st1),5)),GTop{bk},st1,ks)
    case GExpr{} p: pbu(paa(st),st,ks,p)
    case GUnary{} p: pbq(st,ks,p)
    case GPost{lhs} p: pbr(paa(st),lhs,st,ks,p)
    case GBin{min_p,lhs} p: pbs(paa(st),min_p,lhs,st,ks,p)
    case GArrow{+no_gt} TkSym{64}:
      SEval{GParam{False{},False{},Bool.pick(U32,no_gt,3,2)},paf(st),Con{KPiPm{no_gt,False{}},ks}}
    case GArrow{+no_gt} TkSym{38}:
      SEval{GParam{False{},False{},Bool.pick(U32,no_gt,3,2)},paf(st),Con{KPiPm{no_gt,True{}},ks}}
    case GArrow{no_gt} _: SEval{GUnary{},st,Con{KArrowBin{no_gt},ks}}
    case GTypeArg{} _: pb6(pbe(pae(st)),GTypeArg{},st,ks)
    case GSuite{} _:
      +st1 = pas(st)
      +st2 = pa3(U32.is_eq(pal(st1),4),st1)
      pb6(pam(st2),GSuite{},st2,ks)
    case GBlock{} _:
      +st1 = pas(st)
      pb6(pan(st1),GBlock{},st1,ks)
    case GPat{} p: pbo(st,ks,p)
    case GParam{er,dup,mode} p: pbp(er,dup,mode,st,ks,p)
    case GExprList{+cc,acc} _:
      +st1 = Bool.pick(PState,U32.is_eq(cc,62),pau(st),st)
      pb6(paz(st1,cc),GExprList{cc,acc},st1,ks)
    case GPatList{+cc,eat,acc} _: pb6(paz(st,cc),GPatList{cc,eat,acc},st,ks)
    case GParams{+cc,+acc} _:
      +st1 = Bool.pick(PState,U32.is_eq(cc,62),pau(st),st)
      bad_c = Bool.and(U32.is_eq(cc,41),Bool.and(pai(st1,126),pb4(acc)))
      Bool.pick(PStep,bad_c,SApply{VParams{Nil{}},pab(st1,"comptime '~' param must precede plain params"),ks},
        pb6(paz(st1,cc),GParams{cc,acc},st1,ks) )
    case GCases{acc} _:
      +st1 = pas(st)
      +st2 = pa3(Bool.and(Bool.or(pam(st1),U32.is_eq(pal(st1),4)),paj(paf(st1),6)),st1)
      pb6(pan(st2),GCases{acc},st2,ks)
    case GLamMat{acc} _:
      +st1 = pau(st)
      pb6(paz(st1,125),GLamMat{acc},st1,ks)
    case GDo{acc} _:
      +st0 = pas(st)
      +st1 = pa3(pam(st0),st0)
      do_end = Bool.or(pan(st1),Bool.or(pai(st1,41),Bool.or(pai(st1,93),Bool.or(pai(st1,125),pai(st1,44)))) )
      pb6(do_end,GDo{acc},st1,ks)
    case GCtors{+ind,acc} _:
      +st1 = pas(st)
      done = Bool.pick(Bool,ind,pan(st1),Bool.or(paa(st1),Bool.not(U32.is_eq(pal(st1),2))))
      pb6(done,GCtors{ind,acc},st1,ks)
    case GLawBody{+lsym,+pms,+bk} _:
      +st1 = pas(st)
      +st_for = paf(st1)
      s3 = Bool.pick(PStep,paw(st1,"where"),SEval{GExpr{},st_for,Con{KLaw{1,lsym,pms,bk},Nil{}}},
        SEval{GExpr{},st1,Con{KLaw{2,lsym,pms,bk},Nil{}}})
      s2 = Bool.pick(PStep,paw(st1,"exs"),SEval{GParam{False{},False{},0},st_for,Con{KLaw{1,lsym,pms,bk},Nil{}}},s3)
      s1 = Bool.pick(PStep,paj(st1,13),SEval{GParam{False{},False{},0},st_for,Con{KLaw{0,lsym,pms,bk},Nil{}}},s2)
      Bool.pick(PStep,Bool.and(paj(st1,13),Bool.and(pai(st_for,126),pb4(pms))),
        pa9(bk,pab(st_for,"comptime '~' clause must precede plain clauses")),s1 )
    case GFimp{+path} _:
      +st1 = pas(st)
      Bool.pick(PStep,U32.is_ge(pal(st1),4),SApply{VStr{path},pa4(st1),ks},
        Bool.pick(PStep,paj(st1,11),pbv(path,paf(st1),ks),SEval{GFimp{path},paq(1,st1),ks}) )
def pb8(ps: List<&2,Pat>,st: PState,ks: List<&2,PKont>) -> PStep:
  match ps:
    case Con{p0,rest}: SEval{GExpr{},st,Con{KBlkForkExprs{p0,rest,False{}},ks}}
    case Nil{}: SApply{VExpr{EUnit{}},pab(st,"expected pattern in let"),ks}
def pb9(+st: PState,+ksym: U32,ps: List<&2,Param>) -> List<&2,U32>:
  match ps:
    case Nil{}: Nil{}
    case Con{Param{s,Some{EApp{EVar{k},Con{EVar{g},Nil{}}}},_,_},t}:
      +rest = pb9(st,ksym,t)
      bad = Bool.and(pa6(st,k,"Kind"),Bool.not(U32.is_eq(U32.add(g,1),ksym)))
      Bool.pick(List<&2,U32>,bad,Con{s,rest},rest)
    case Con{_,t}: pb9(st,ksym,t)
def pca(+bad_pms: List<&2,U32>,fs: List<&2,Param>) -> Bool:
  match fs:
    case Nil{}: False{}
    case Con{Param{_,Some{EVar{s}},False{},_},t}: Bool.or(p_u32_mem(bad_pms,s),pca(bad_pms,t))
    case Con{_,t}: pca(bad_pms,t)
def pcb(+bad_pms: List<&2,U32>,cs: List<&2,CtorDef>) -> Bool:
  match cs:
    case Nil{}: False{}
    case Con{CtorDef{_,_,fs},t}: Bool.or(pca(bad_pms,fs),pcb(bad_pms,t))
def p_pat_is_name(p: Pat) -> Bool:
  match p:
    case PVar{_,_}: True{}
    case PWild{}: True{}
    case _: False{}
def pcc(pt: Pat) -> Pat:
  match pt:
    case PVar{sym,False{}}: PNum{U32.add(sym,1)}
    case _: PWild{}
def pcd(e0: Expr,+is_m: Bool,+n: U32,+st: PState,ks: List<&2,PKont>) -> PStep:
  bad = Bool.and(is_m,Bool.not(Bool.and(U32.is_gt(n,0),U32.is_zero(U32.and(n,U32.sub(n,1))))))
  tail = Bool.pick(List<&2,Expr>,is_m,Nil{},Con{EUnit{},Nil{}})
  st2 = Bool.pick(PState,bad,pab(st,"array count must be a power of two"),pax(st,93,"expected ']'"))
  SEval{GPost{EArrNew{Con{e0,Con{ENum{n},tail}}}},st2,ks}
def pce(k: PKont,v: PVal,+st: PState,+ks: List<&2,PKont>,pk: TokKind) -> PStep:
  match k v pk:
    case KPatList{cc,eat,acc} VPat{p} _: SEval{GPatList{cc,eat,Con{p,acc}},pa5(st,44),ks}
    case KPatCtr{id} VPats{fs} _: pbk(PCtr{id,fs},st,ks)
    case KPatSucc{n,sid} VPat{sub} _: pbk(pbl(U32.to_nat(n),sid,sub),st,ks)
    case KPatCons{lhs} VPat{rhs} _: pag(st,"Con",cid=>st2=>SApply{VPat{PCtr{cid,[lhs,rhs]}},st2,ks})
    case KPWrap{False{}} VPats{Nil{}} _:
      SApply{VPat{PWild{}},pab(st,"empty '()' is not a valid pattern"),ks}
    case KPWrap{is_list} VPats{+ps} _: pbk(Bool.pick(Pat,is_list,PList{ps},pbi(ps)),st,ks)
    case KParamTy{id,er,dup} VExpr{ty} _: SApply{VParam{Param{id,Some{ty},er,dup}},st,ks}
    case KParams{41,_} VParam{Param{_,None{},True{},True{}}} _:
      SApply{VParams{Nil{}},pab(st,"comptime '~' param requires type annotation"),ks}
    case KParams{cc,acc} VParam{pm} _: SEval{GParams{cc,Con{pm,acc}},pa5(st,44),ks}
    case KExprList{63,acc} VExpr{EAll{p,b}} _:
      SEval{GExprList{62,Con{EAnn{EAll{p,b},EHole{}},acc}},pa5(st,44),ks}
    case KExprList{63,acc} VExpr{EOp{+op,+a,+b}} _:
      is_ao = Bool.or(U32.is_eq(op,B5K_OP_AND()),U32.is_eq(op,B5K_OP_OR()))
      e2 = Bool.pick(Expr,is_ao,EAnn{EOp{op,a,b},EHole{}},EOp{op,a,b})
      SEval{GExprList{62,Con{e2,acc}},pa5(st,44),ks}
    case KExprList{63,acc} VExpr{e} _: SEval{GExprList{62,Con{e,acc}},pa5(st,44),ks}
    case KExprList{41,acc} VExpr{e} TkSym{58}: SEval{GExpr{},paf(st),Con{KParenTy{acc,e},ks}}
    case KExprList{cc,acc} VExpr{e} _: SEval{GExprList{cc,Con{e,acc}},pa5(st,44),ks}
    case KWrapExprs{False{}} VExprs{Nil{}} _:
      SApply{VExpr{EUnit{}},pab(st,"empty '()' is not a valid expression"),ks}
    case KWrapExprs{is_list} VExprs{+es} _: SEval{GPost{Bool.pick(Expr,is_list,EList{es},pbj(es))},st,ks}
    case KParenTy{acc,e} VExpr{ty} _:
      SApply{VExprs{b5k_list_rev(Expr,Con{EAnn{e,ty},acc})},pax(st,41,"expected ')'"),ks}
    case KBrace{} VExpr{ELet{_,_,_}} _:
      SApply{VExpr{EUnit{}},pab(st,"inline block '{let; expr}' is not allowed"),ks}
    case KBrace{} VExpr{e} TkSym{58}: SEval{GExpr{},paf(st),Con{KBraceTy{e},ks}}
    case KBrace{} VExpr{e} _: SEval{GPost{e},pax(st,125,"expected '}'"),ks}
    case KBraceTy{EOp{+op,a,b}} VExpr{ty} _:
      bad = Bool.and(Bool.not(U32.is_eq(op,20)),Bool.and(Bool.not(U32.is_eq(op,21)),Bool.not(U32.is_eq(op,5))))
      st2 = Bool.pick(PState,bad,pab(st,"operator requires '(a op b : T)' not '{...}'"),pax(st,125,"expected '}'"))
      SEval{GPost{EAnn{EOp{op,a,b},ty}},st2,ks}
    case KBraceTy{e} VExpr{ty} _: SEval{GPost{EAnn{e,ty}},pax(st,125,"expected '}'"),ks}
    case KBrackFirst{} VExpr{e0} TkSym{58}: SEval{GUnary{},paf(st),Con{KArrTy{e0},ks}}
    case KBrackFirst{} VExpr{e0} _:
      SEval{GExprList{93,Con{e0,Nil{}}},pa5(st,44),Con{KWrapExprs{True{}},ks}}
    case KArrTy{e0} VExpr{ty} TkSym{42}: SEval{GExpr{},paf(st),Con{KArrLen{EAnn{e0,ty},True{}},ks}}
    case KArrTy{e0} VExpr{ty} TkSym{94}: SEval{GExpr{},paf(st),Con{KArrLen{EAnn{e0,ty},False{}},ks}}
    case KArrTy{e0} VExpr{ty} _:
      SEval{GExpr{},pab(st,"expected '*' or '^' in array literal"),Con{KArrLen{EAnn{e0,ty},False{}},ks}}
    case KArrLen{e0,is_m} VExpr{EAnn{ENum{n},ESet{}}} _: pcd(e0,is_m,n,st,ks)
    case KArrLen{e0,is_m} VExpr{ENum{n}} _: pcd(e0,is_m,n,st,ks)
    case KArrLen{e0,is_m} VExpr{len} _:
      tail = Bool.pick(List<&2,Expr>,is_m,Nil{},Con{EUnit{},Nil{}})
      SEval{GPost{EArrNew{Con{e0,Con{len,tail}}}},pax(st,93,"expected ']'"),ks}
    case KPostCall{EVar{id},True{}} VExprs{args} _: SEval{GPost{ECtr{id,args}},st,ks}
    case KPostCall{lhs,_} VExprs{args} _: SEval{GPost{EApp{lhs,args}},st,ks}
    case KPostArrIdx{+lhs} VExpr{+idx} _:
      +st2 = pax(st,93,"expected ']'")
      Bool.pick(PStep,pai(st2,266),SEval{GExpr{},paf(st2),Con{KPostArrSet{lhs,idx},ks}},
        SEval{GPost{EArrGet{lhs,idx}},st2,ks} )
    case KPostArrSet{lhs,idx} VExpr{val} _: SEval{GPost{EArrSet{lhs,idx,val}},st,ks}
    case KUnOp{op} VExpr{e} _: SApply{VExpr{EUnOp{op,e}},st,ks}
    case KBinRhs0{+mp,+prec,+op,lhs} VExpr{r0} _:
      +next_p = Bool.pick(U32,Bool.or(U32.is_eq(op,30),U32.is_eq(op,31)),prec,U32.add(prec,1))
      p2 = Bool.pick(U32,U32.is_ge(mp,16),U32.add(16,next_p),next_p)
      SEval{GBin{p2,r0},st,Con{KBinRhs{mp,op,lhs},ks}}
    case KBinRhs{mp,30,lhs} VExpr{rhs} _: pag(st,"Con",id=>st2=>SEval{GBin{mp,ECtr{id,[lhs,rhs]}},st2,ks})
    case KBinRhs{mp,31,lhs} VExpr{rhs} _:
      pag(st,"String.append",id=>st2=>SEval{GBin{mp,EApp{EVar{id},[lhs,rhs]}},st2,ks})
    case KBinRhs{mp,32,EUnOp{1,v}} VExpr{rhs} _:
      pag(st,"Nat",nid=>st2=>SEval{GBin{mp,EUnOp{1,EAnn{EOp{B5K_OP_ADD(),EAnn{v,ESet{}},rhs},EVar{nid}}}},st2,ks})
    case KBinRhs{mp,32,v} VExpr{rhs} _:
      pag(st,"Nat",nid=>st2=>SEval{GBin{mp,EAnn{EOp{B5K_OP_ADD(),EAnn{v,ESet{}},rhs},EVar{nid}}},st2,ks})
    case KBinRhs{mp,op,lhs} VExpr{rhs} _: SEval{GBin{mp,EOp{op,lhs,rhs}},st,ks}
    case KArrowBin{+no_gt} VExpr{e0} _: SEval{GBin{Bool.pick(U32,no_gt,17,1),e0},st,Con{KArrowLhs{no_gt},ks}}
    case KArrowLhs{no_gt} VExpr{lhs} TkSym{256}:
      g2 = Bool.pick(PGoal,no_gt,GTypeArg{},GArrow{False{}})
      SEval{g2,pas(paf(st)),Con{KPiBody{Param{0,Some{lhs},False{},False{}},False{}},ks}}
    case KArrowLhs{_} VExpr{lhs} _: SApply{VExpr{lhs},st,ks}
    case KMatchScruts{} VExprs{+sc} _:
      +st3 = pas(pax(st,58,"expected ':' after match"))
      Bool.pick(PStep,pam(st3),SEval{GCases{Nil{}},paf(st3),Con{KMatchCases{sc},ks}},
        Bool.pick(PStep,paj(st3,6),SEval{GCases{Nil{}},st3,Con{KMatchCases{sc},ks}},
          SApply{VExpr{EMat{sc,Nil{}}},st3,ks}))
    case KMatchCases{sc} VCases{cs} _: SApply{VExpr{EMat{sc,cs}},st,ks}
    case KCaseHead{acc} VPats{pats} _:
      SEval{GSuite{},pax(st,58,"expected ':' after case"),Con{KCaseBody{acc,pats},ks}}
    case KCaseBody{acc,pats} VExpr{body} _: SEval{GCases{Con{Case{pats,body},acc}},st,ks}
    case KIfCond{} VExpr{cond} _: SEval{GSuite{},pax(st,58,"expected ':' after if"),Con{KIfThen{cond},ks}}
    case KIfThen{+cond} VExpr{+thn} _:
      +st4 = pas(st)
      +st5 = paf(st4)
      Bool.pick(PStep,paj(st4,8),Bool.pick(PStep,paj(st5,7),
          SEval{GExpr{},paf(st5),Con{KIfCond{},Con{KIfElse{cond,thn},ks}}},
          SEval{GSuite{},pax(st5,58,"expected ':' after else"),Con{KIfElse{cond,thn},ks}} ),
        SApply{VExpr{EIf{cond,thn,EUnit{}}},st4,ks} )
    case KIfElse{cond,thn} VExpr{els} _: SApply{VExpr{EIf{cond,thn,els}},st,ks}
    case KDoStmt{acc,True{}} VExpr{val} _:
      SApply{VStmts{b5k_list_rev(Stmt,Con{StRet{val},acc})},pa4(pa5(st,59)),ks}
    case KDoStmt{acc,False{}} VExpr{EArrSet{EVar{+sym},idx,rhs}} _:
      SEval{GDo{Con{StLet{PVar{sym,False{}},EArrSet{EVar{sym},idx,rhs}},acc}},pa5(st,59),ks}
    case KDoStmt{acc,False{}} VExpr{val} _: SEval{GDo{Con{StExpr{val},acc}},pa5(st,59),ks}
    case KDoPat{+acc,+is_bind} VPat{+pt} _:
      +sym = Bool.pick(U32,is_bind,266,61)
      +msg = Bool.pick(String,is_bind,"expected '<-'","expected '='")
      Bool.pick(PStep,pai(st,58),SEval{GArrow{False{}},paf(st),Con{KEatExpr{sym,msg},Con{KDoVal{acc,pt,is_bind},ks}}},
        Bool.pick(PStep,Bool.not(is_bind),
          SApply{VStmts{b5k_list_rev(Stmt,acc)},pab(st,"expected ':' in do-block let"),ks},Bool.pick(
            PStep,Bool.or(pai(st,60),pai(st,40)),
            SEval{GPost{EHole{}},st,Con{KEatExpr{266,"expected '<-'"},Con{KDoVal{acc,PWild{},True{}},ks}}},
            SEval{GSuite{},pax(st,sym,msg),Con{KDoVal{acc,pcc(pt),True{}},ks}} ) ) )
    case KEatExpr{sym,msg} VExpr{_} _: SEval{GSuite{},pax(st,sym,msg),ks}
    case KDoVal{acc,PNum{+s1},True{}} VExpr{+val} _:
      v2 = Bool.pick(Expr,U32.is_zero(s1),val,EAnn{val,EAnn{EVar{U32.sub(s1,1)},ESet{}}})
      SEval{GDo{Con{StBind{PWild{},v2},acc}},pa5(st,59),ks}
    case KDoVal{acc,+pt,is_bind} VExpr{+val} _:
      SEval{GDo{Con{Bool.pick(Stmt,is_bind,StBind{pt,val},StLet{pt,val}),acc}},pa5(st,59),ks}
    case KDoHdr{msym} VExprs{targs} _:
      +st4 = pas(pax(st,58,"expected ':' after do"))
      SEval{GDo{Nil{}},pa3(pam(st4),st4),Con{KDoWrap{EApp{EVar{msym},targs}},ks}}
    case KDoWrap{hdr} VStmts{ss} _: SApply{VExpr{EAnn{EDo{ss},EAnn{hdr,ESet{}}}},st,ks}
    case KBlkLetPat{er} VPat{pt} TkSym{61}: SEval{GSuite{},paf(st),Con{KBlkLetVal{pt,er,None{}},ks}}
    case KBlkLetPat{er} VPat{+pt} TkSym{58}:
      Bool.pick(PStep,p_pat_is_name(pt),
        SEval{GArrow{False{}},paf(st),Con{KLetTy{61,"expected '=' in let",pt,er,True{}},ks}},
        SApply{VExpr{EUnit{}},pab(st,"typed let requires a variable name"),ks} )
    case KBlkLetPat{_} VPat{pt} _: SEval{GPat{},st,Con{KBlkForkPats{Con{pt,Nil{}}},ks}}
    case KLetTy{sym,msg,pt,er,True{}} VExpr{ty} _:
      SEval{GSuite{},pax(st,sym,msg),Con{KBlkLetVal{pt,er,Some{ty}},ks}}
    case KLetTy{sym,msg,pt,_,False{}} VExpr{ty} _:
      SEval{GExpr{},pax(st,sym,msg),Con{KILetVal{pt,Some{ty}},ks}}
    case KBlkForkPats{ps} VPat{p} TkSym{61}: pb8(b5k_list_rev(Pat,Con{p,ps}),paf(st),ks)
    case KBlkForkPats{+ps} VPat{+p} _:
      Bool.pick(PStep,Bool.or(paa(st),U32.is_eq(pal(st),5)),SApply{VExpr{EUnit{}},pab(st,"expected '=' in let"),ks},
        SEval{GPat{},st,Con{KBlkForkPats{Con{p,ps}},ks}})
    case KBlkForkExprs{cur,Nil{},ind} VExpr{e} _:
      st2 = Bool.pick(PState,ind,pa4(pas(st)),st)
      SEval{GBlock{},pa5(st2,59),Con{KBlkLetBody{cur,e},ks}}
    case KBlkForkExprs{cur,Con{p_next,p_rest},+ind} VExpr{e} _:
      +st1 = pas(st)
      +is_ind = Bool.and(Bool.not(ind),pam(st1))
      SEval{GExpr{},pa3(is_ind,st1),Con{KBlkForkExprs{p_next,p_rest,Bool.or(ind,is_ind)},Con{KBlkLetBody{cur,e},ks}} }
    case KBlkLetVal{pt,er,ty} VExpr{+val} _:
      v2 = Bool.pick(Expr,er,EAnn{val,ERefl{}},pb5(val,ty))
      SEval{GBlock{},pa5(st,59),Con{KBlkLetBody{pt,v2},ks}}
    case KBlkLetBody{pt,val} VExpr{body} _: SApply{VExpr{ELet{pt,val,body}},st,ks}
    case KBlkExpr{} VExpr{EArrSet{EVar{+sym},+idx,+rhs}} _:
      +st4 = pas(pa5(st,59))
      +e: Expr = EArrSet{EVar{sym},idx,rhs}
      Bool.pick(PStep,U32.is_ge(pal(st4),4),SApply{VExpr{e},pa4(st4),ks},
        SEval{GBlock{},st4,Con{KBlkLetBody{PVar{sym,False{}},e},ks}} )
    case KBlkExpr{} VExpr{+e} _:
      +st4 = pas(pa5(st,59))
      Bool.pick(PStep,U32.is_ge(pal(st4),4),SApply{VExpr{e},pa4(st4),ks},
        SEval{GBlock{},st4,Con{KBlkLetBody{PWild{},e},ks}} )
    case KILetPat{} VPat{pt} TkSym{58}:
      SEval{GArrow{False{}},paf(st),Con{KLetTy{61,"expected '=' in let",pt,False{},False{}},ks}}
    case KILetPat{} VPat{pt} _:
      SEval{GExpr{},pax(st,61,"expected '=' in let"),Con{KILetVal{pt,None{}},ks}}
    case KILetVal{pt,ty} VExpr{val0} TkSym{59}:
      SEval{GExpr{},paf(st),Con{KBlkLetBody{pt,pb5(val0,ty)},ks}}
    case KILetVal{+pt,ty} VExpr{val0} _:
      +val = pb5(val0,ty)
      cont = Bool.not(Bool.or(pan(st),Bool.or(U32.is_eq(pal(st),3),
          Bool.or(pai(st,41),Bool.or(pai(st,93),Bool.or(pai(st,125),pai(st,44))))) ))
      Bool.pick(PStep,cont,SEval{GExpr{},st,Con{KBlkLetBody{pt,val},ks}},SApply{VExpr{ELet{pt,val,EUnit{}}},st,ks})
    case KLam{no_gt} VParams{pms} _:
      SEval{Bool.pick(PGoal,no_gt,GTypeArg{},GSuite{}),pax(st,257,"expected '=>'"),Con{KLamBody{pms},ks}}
    case KLam{no_gt} VParam{Param{+s,ty,er,dup}} _:
      Bool.pick(PStep,pa8(["Type","Data","Kind","Set"],st,s),
        SApply{VExpr{EHole{}},pab(st,"reserved name cannot be a lambda binder"),ks},
        SEval{Bool.pick(PGoal,no_gt,GTypeArg{},GSuite{}),pax(st,257,"expected '=>'"),
          Con{KLamBody{Con{Param{s,ty,er,dup},Nil{}}},ks}})
    case KLamBody{pms} VExpr{body} _: SApply{VExpr{ELam{pms,body}},st,ks}
    case KPiPm{no_gt,is_ex} VParam{pm} _:
      g2 = Bool.pick(PGoal,no_gt,GTypeArg{},GArrow{False{}})
      SEval{g2,pas(pax(st,256,"expected '->'")),Con{KPiBody{pm,is_ex},ks}}
    case KPiBody{+pm,is_ex} VExpr{+body} _:
      SApply{VExpr{Bool.pick(Expr,is_ex,EAnn{EAll{pm,body},ESet{}},EAll{pm,body})},st,ks}
    case KBinOnly{no_gt} VExpr{e0} _: SEval{GBin{Bool.pick(U32,no_gt,21,1),e0},st,ks}
    case KRewriteEq{} VExpr{_} TkSym{64}: SEval{GUnary{},paf(st),Con{KRewriteEq{},ks}}
    case KRewriteEq{} VExpr{eq} TkSym{58}: SEval{GExpr{},paf(st),Con{KRewriteMot{eq},ks}}
    case KRewriteEq{} VExpr{eq} _: SApply{VExpr{EAnn{ERefl{},EEq{eq,EHole{}}}},st,ks}
    case KRewriteMot{eq} VExpr{mot} TkSym{59}:
      SEval{GExpr{},pas(paf(st)),Con{KRewriteBody{eq,mot},ks}}
    case KRewriteMot{eq} VExpr{mot} _: SApply{VExpr{EAnn{ERefl{},EEq{eq,mot}}},st,ks}
    case KRewriteBody{eq,mot} VExpr{b} _: SApply{VExpr{ELet{PWild{},EAnn{ERefl{},EEq{eq,mot}},b}},st,ks}
    case KLamMatArm{+csym,acc} VExpr{+body} _:
      b2 = Bool.pick(Expr,U32.is_zero(csym),body,EAnn{body,ERef{U32.sub(csym,1)}})
      SEval{GLamMat{Con{Case{Con{PWild{},Nil{}},b2},acc}},pa5(st,59),ks}
    case KCtorFs{ind,csym,cid,acc} VParams{fs} _: SEval{GCtors{ind,Con{CtorDef{csym,cid,fs},acc}},st,ks}
    case KTypePms{tsym,bk} VParams{pms} _: pbx(tsym,pms,st,bk)
    case KTypeCtors{tsym,+pms,is_data,+ksym,PBook{ts,ds,ls}} VCtors{+cs} _:
      bad_g = Bool.and(U32.is_gt(ksym,0),pcb(pb9(st,ksym,pms),cs))
      st2 = Bool.pick(PState,bad_g,pab(st,"constructor field grade does not match type kind"),st)
      SEval{GTop{PBook{Con{TypeDef{tsym,pms,is_data,cs},ts},ds,ls}},st2,Nil{}}
    case KLaw{0,lsym,pms,bk} VParam{pm} _: SEval{GLawBody{lsym,Con{pm,pms},bk},st,Nil{}}
    case KLaw{1,lsym,Con{Param{sym,_,er,dup},t},bk} VExpr{_} _:
      SEval{GLawBody{lsym,Con{Param{sym,None{},er,dup},t},bk},st,Nil{}}
    case KLaw{1,lsym,pms,bk} _ _: SEval{GLawBody{lsym,pms,bk},st,Nil{}}
    case KLaw{_,lsym,pms,PBook{ts,ds,ls}} VExpr{ret} _:
      SEval{GTop{PBook{ts,ds,Con{LawDef{lsym,b5k_list_rev(Param,pms),ret},ls}}},pa4(st),Nil{}}
    case KDefPms{dsym,is_u,bk} VParams{pms} _: pbz(dsym,is_u,pms,st,bk)
    case KDefRet{dsym,is_u,pms,bk} VExpr{ret} _: pby(dsym,is_u,pms,Some{ret},st,bk)
    case KDefBody{dsym,is_u,pms,ret,PBook{ts,ds,ls}} VExpr{body} _:
      SEval{GTop{PBook{ts,Con{Def{dsym,pms,ret,body,False{},Bool.pick(String,is_u,"@unsafe","")},ds},ls}},st,Nil{} }
    case KDefBody{dsym,_,pms,ret,PBook{ts,ds,ls}} VStr{path} _:
      SEval{GTop{PBook{ts,Con{Def{dsym,pms,ret,EUnit{},True{},path},ds},ls}},st,Nil{}}
    case _ _ _: SDone{Nil{},Nil{},Nil{},pab(st,"internal parser continuation mismatch")}
def pcf(fuel: Nat,step: PStep) -> PStep:
  match fuel step:
    case _ SDone{ts,ds,ls,st}: SDone{ts,ds,ls,st}
    case 0n s: s
    case 1n+f SEval{g,+st,ks}: pcf(f,pb7(g,st,ks,pac(st)))
    case 1n+f SApply{_,st,Nil{}}: SDone{Nil{},Nil{},Nil{},pab(st,"unexpected empty continuation")}
    case 1n+f SApply{v,+st,Con{k,rest}}: pcf(f,pce(k,v,st,rest,pac(st)))
def pcg(outer: Nat,step: PStep) -> ParseRes:
  match outer step:
    case _ SDone{ts,ds,ls,PState{_,syms,_,+err}}: ParseRes{String.is_empty(err),err,Book{ts,ds,ls,syms}}
    case 0n SEval{_,PState{_,syms,_,_},_}: ParseRes{False{},"parser fuel exhausted",Book{Nil{},Nil{},Nil{},syms}}
    case 0n SApply{_,PState{_,syms,_,_},_}: ParseRes{False{},"parser fuel exhausted",Book{Nil{},Nil{},Nil{},syms}}
    case 1n+f s: pcg(f,pcf(U32.to_nat(512),s))
def pch(lr: LexRes) -> ParseRes:
  match lr:
    case LexRes{toks,syms1,SNil{}}:
      pcg(U32.to_nat(4096),SEval{GTop{PBook{Nil{},Nil{},Nil{}}},PState{toks,syms1,0,""},Nil{}})
    case LexRes{_,syms1,lerr}: ParseRes{False{},lerr,Book{Nil{},Nil{},Nil{},syms1}}
def b5k_parse(src: String,syms: SymTab) -> ParseRes:
  pch(lxbb(U32.to_nat(4096),LNext{src,True{},True{},Con{0,Nil{}},0,1,Nil{},syms}))
