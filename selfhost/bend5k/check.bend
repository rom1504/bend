type KA is Data:
  MA{}
  MM{}
  MZ{}
  M4{head: U32,arg: Expr}
  MAD{head: U32,a1: Expr,a2: Expr}
  M1{sym: U32}
  MH{head: String,args: List<&2,KA>}
  MK{pdup: Bool,per: Bool,arg: KA,ret: KA}
  MO{lhs: Expr,rhs: Expr,car: KA,strict: Bool}
type KP<-A: Data,-B: Data> is Data:
  CP{a: A,b: B}
type KM is Data:
  KM{a: KA,b: KA}
type KY is Data:
  MI{e: Expr}
  MV{es: List<&2,Expr>}
type KS is Data:
  ML{t: KA}
  M3{ts: List<&2,KA>}
type KV is Data:
  MS{t: KA}
  MAG{s: String}
type CheckRes is Data:
  CheckRes{ok: Bool,err: String,book: Book}
type KE is Data:
  KE{type_name: String,arity: U32,fdups: List<&2,Bool>,fers: List<&2,Bool>,ftys: List<&2,KA>}
type KD is Data:
  KD{name: String,tname: String,arity: U32}
type KH is Data:
  KH{arity: U32,total_arity: U32,n_comp: U32,ret_arrows: U32,is_import: Bool,def_idx: U32,
    param_tys: List<&2,KA>,live_tys: List<&2,KA>,param_ers: List<&2,Bool>,ret_ty: KA}
type KF is Data:
  KF{arg_tys: List<&2,KA>,arg_ers: List<&2,Bool>,ret_ty: KA}
def ct_set(-A: Data,t: RaVec<Maybe<&2,A>>,+k: U32,v: A) -> RaVec<Maybe<&2,A>>:
  ra_vec_set(Maybe<&2,A>,7n,k,Some{v},t)
def ct_get(-A: Data,t: RaVec<Maybe<&2,A>>,+k: U32) -> Maybe<&2,A>:
  ra_vec_get(Maybe<&2,A>,7n,None{},k,t)
type KB is Data:
  KB{syms: SymTab,types: RaVec<Maybe<&2,U32>>,ctors: RaVec<Maybe<&2,KE>>,defs: RaVec<Maybe<&2,KH>>,
    laws: RaVec<Maybe<&2,LawDef>>,dasts: RaVec<Maybe<&2,Def>>,tdefs: List<&2,TypeDef>}
type KC is Data:
  KC{sym: U32,dup: Bool,erased: Bool,is_local: Bool,is_comp: Bool,typ: KA}
type KN is Data:
  KN{pat: Pat,dup_inh: Bool,typ_inh: KA}
type KQ is Data:
  MT{}
  M6{dup: Bool,erased: Bool,is_local: Bool,typ: KA}
type KT is Data:
  MAC{binds: List<&2,KC>}
  MAE{err: String}
type KK is Data:
  MF{uses: List<&2,U32>}
  ME{err: String}
type KU is Data:
  MD{env: List<&2,KC>,goal: KA,e: Expr}
  MP{env: List<&2,KC>,goals: List<&2,KA>,ers: List<&2,Bool>,ncomp: U32,es: List<&2,Expr>}
  MAA{env: List<&2,KC>,goal: KA,sdups: List<&2,Bool>,stys: List<&2,KA>,ssyms: List<&2,U32>,
    cs: List<&2,Case>}
  M9{env: List<&2,KC>,goal: KA,pr: KT,wstrip: List<&2,KC>,body: Expr}
  MQ{env: List<&2,KC>,goal: KA,ss: List<&2,Stmt>}
  M0{env: List<&2,KC>,goal: KA,pr: KT,val: Expr,rest: List<&2,Stmt>}
  MN{err: String,w: KU}
  M8{got: KA,goal: KA,w: KU}
  MAM{env: List<&2,KC>,goal: KA,fun: Expr,args: List<&2,Expr>,nargs: U32,nt: U32}
  MAK{env: List<&2,KC>,goal: KA,params: List<&2,Param>,body: Expr}
  MAL{env: List<&2,KC>,goal: KA,scruts: List<&2,Expr>,stys: List<&2,KA>,cases: List<&2,Case>}
def cch(c: List<&2,String>,b: Bool,+a: Bool,+s: String) -> Bool:
  match c b a:
    case _ True{} _: True{}
    case Nil{} False{} _: False{}
    case Con{h,t} False{} True{}: cch(t,String.starts_with(s,h),True{},s)
    case Con{h,t} False{} False{}: cch(t,String.eq(h,s),False{},s)
def b5k_chk_str_match(+a: Bool,b: List<&2,String>,+s: String) -> Bool: cch(b,False{},a,s)
def b5k_chk_is_universe(+a: String) -> Bool:
  match a:
    case SCon{Chr{84},_}: String.eq(a,"Type")
    case SCon{Chr{68},_}: String.eq(a,"Data")
    case SCon{Chr{75},_}: String.eq(a,"Kind")
    case SCon{Chr{83},_}: String.eq(a,"Set")
    case SCon{Chr{81},_}: String.eq(a,"Quant")
    case _: False{}
def cd3(+a: String) -> Bool:
  Bool.or(b5k_chk_str_match(True{},["U32.","F32.","Char.","String.","Bool.","Nat.","List.","Maybe.",
    "Pair.","Array.","IO.","Map.","File.","NativeHost.","Either.","Result.","Sigma.","Cmp.","Word.",
    "Poll.","Tool.","Event.","Image.","App.","Socket.","Listener","Window","Audio","Chan","Set.",
    "Base.","Equal.","Empty.","Quant.","TCP.","UDP.","Process."],a),
    b5k_chk_str_match(False{},["fst","snd","pair","absurd","id"],a))
def cel() -> List<&2,KD>: [KD{"Unit","Unit",0},KD{"False","Bool",0},KD{"True","Bool",0},
  KD{"LT","Cmp",0},KD{"EQ","Cmp",0},KD{"GT","Cmp",0},KD{"Inl","Either",1},KD{"Inr","Either",1},
  KD{"Tuple","Sigma",2},KD{"Pair","Pair",2},KD{"Zero","Nat",0},KD{"Succ","Nat",1},
  KD{"None","Maybe",0},KD{"Some","Maybe",1},KD{"Fail","Result",1},KD{"Done","Result",1},
  KD{"Ready","Poll",1},KD{"Wait","Poll",1},KD{"Nil","List",0},KD{"Con","List",2},
  KD{"WNil","Word.Nil",0},KD{"WCon","Word.Con",2},KD{"U32","U32",1},KD{"F32","F32",1},
  KD{"Chr","Char",1},KD{"SNil","String",0},KD{"SCon","String",2},KD{"ALeaf","Array",1},
  KD{"ANode","Array",2},KD{"MTip","Map",0},KD{"MLeaf","Map",2},KD{"MNode","Map",3},
  KD{"Emit","IO.OP",1},KD{"Halt","IO.OP",2},KD{"Exit","IO.OP",1},KD{"Pix","Image",1},
  KD{"Qua","Image",4},KD{"App","App",2},KD{"Key","Event",2},KD{"Text","Event",1},
  KD{"Press","Event",7},KD{"Move","Event",5},KD{"Leave","Event",1},KD{"Lost","Event",1},
  KD{"Look","Event",2},KD{"Scroll","Event",4},KD{"Focus","Event",1},KD{"Close","Event",0},
  KD{"Tool.Mouse","Tool",0},KD{"Tool.Finger","Tool",3},KD{"Tool.Pen","Tool",5}]
def chk_if(-A: Data,c: Bool,t: U32 -> A,f: U32 -> A) -> A:
  match c:
    case True{}: t(0)
    case False{}: f(0)
def cab(a: String) -> KA: MH{a,Nil{}}
def cgl(a: U32) -> String:
  match a:
    case 0: "U32"
    case 1: "Bool"
    case 2: "Nat"
    case 3: "F32"
    case 4: "String"
    case 5: "Char"
    case _: "Cmp"
def ccq(+a: String,c: U32) -> U32:
  match a c:
    case SCon{Chr{85},_} 1: u32_sel(b5k_chk_str_match(False{},
      ["U32.inc","U32.not","U32.shl","U32.shr"],a),1,u32_sel(String.starts_with(a,"U32.is_"),2,
      u32_sel(b5k_chk_str_match(False{},["U32.to_nat","U32.log2","U32.popcount","U32.ctz"],a),3,
      u32_sel(String.eq(a,"U32.from_nat"),17,u32_sel(String.eq(a,"U32.to_f32"),4,
      u32_sel(b5k_chk_str_match(False{},["U32.show","U32.hex"],a),5,0))))))
    case SCon{Chr{85},_} 2:
      f = b5k_chk_str_match(False{},["U32.add","U32.sub","U32.mul","U32.div","U32.mod","U32.and",
        "U32.or","U32.xor","U32.min","U32.max"],a)
      u32_sel(f,64,u32_sel(String.starts_with(a,"U32.is_"),65,
        u32_sel(b5k_chk_str_match(False{},["U32.shln","U32.shrn","U32.pow"],a),129,
        u32_sel(String.eq(a,"U32.cmp"),70,0))))
    case SCon{Chr{66},_} 1:
      u32_sel(String.eq(a,"Bool.not"),10,u32_sel(String.eq(a,"Bool.to_u32"),9,0))
    case SCon{Chr{66},_} 2: u32_sel(b5k_chk_str_match(False{},["Bool.and","Bool.or","Bool.xor"],a),
      73,u32_sel(String.eq(a,"Bool.cmp"),78,0))
    case SCon{Chr{66},_} 4: u32_sel(String.eq(a,"Bool.pick"),128,0)
    case SCon{Chr{83},_} 1:
      u32_sel(String.eq(a,"String.is_empty"),34,u32_sel(b5k_chk_str_match(False{},
        ["String.reverse","String.quote"],a),37,u32_sel(String.eq(a,"String.length"),35,0)))
    case SCon{Chr{83},_} 2:
      d = Bool.or(String.starts_with(a,"String.is_"),b5k_chk_str_match(False{},
        ["String.eq","String.starts_with","String.ends_with","String.contains"],a))
      u32_sel(String.eq(a,"String.append"),100,u32_sel(d,97,0))
    case SCon{Chr{67},_} 1: u32_sel(String.eq(a,"Char.to_u32"),41,
      u32_sel(String.eq(a,"Char.from_u32"),6,u32_sel(String.starts_with(a,"Char.is_"),42,
      u32_sel(b5k_chk_str_match(False{},["Char.to_upper","Char.to_lower"],a),46,0))))
    case SCon{Chr{67},_} 2:
      u32_sel(String.eq(a,"Char.is_eq"),105,u32_sel(String.eq(a,"Char.quote"),130,0))
    case SCon{Chr{78},_} 1: u32_sel(String.eq(a,"Nat.double"),19,0)
    case SCon{Chr{78},_} 2:
      e = b5k_chk_str_match(False{},["Nat.add","Nat.sub","Nat.mul","Nat.min","Nat.max","Nat.div",
        "Nat.mod","Nat.pow"],a)
      u32_sel(e,82,u32_sel(String.starts_with(a,"Nat.is_"),81,0))
    case SCon{Chr{70},_} 1:
      b = b5k_chk_str_match(False{},["F32.neg","F32.abs","F32.sqrt","F32.exp","F32.log","F32.log2",
        "F32.log10","F32.sin","F32.cos","F32.tan","F32.floor","F32.ceil","F32.trunc","F32.round",
        "F32.square"],a)
      u32_sel(b,28,u32_sel(b5k_chk_str_match(False{},["F32.to_u32","F32.bits"],a),25,
        u32_sel(String.eq(a,"F32.to_nat"),27,u32_sel(String.eq(a,"F32.from_nat"),20,
        u32_sel(String.eq(a,"F32.show"),29,0)))))
    case SCon{Chr{70},_} 2:
      b = b5k_chk_str_match(False{},["F32.add","F32.sub","F32.mul","F32.div","F32.mod","F32.pow",
        "F32.atan2","F32.min","F32.max","F32.hypot"],a)
      u32_sel(b,91,u32_sel(String.starts_with(a,"F32.is_"),89,0))
    case _ _: 0
def cea(+e: String,a: U32) -> KF:
  +t = ccq(e,a)
  +b = U32.is_ge(t,64)
  +k = u32_sel(b,U32.sub(t,64),U32.sub(t,1))
  +c = cab(cgl(U32.shrn(k,3n)))
  d: KF = KF{Bool.pick(List<&2,KA>,b,[c,c],[c]),Nil{},cab(cgl(U32.and(k,7)))}
  Bool.pick(KF,U32.is_zero(t),KF{Nil{},Nil{},MA{}},Bool.pick(KF,U32.is_eq(t,128),
    KF{[MA{},cab("Bool"),MA{},MA{}],[True{},False{},False{},False{}],MA{}},
    Bool.pick(KF,U32.is_eq(t,129),KF{[cab("U32"),cab("Nat")],Nil{},cab("U32")},
    Bool.pick(KF,U32.is_eq(t,130),KF{[cab("U32"),cab("Char")],Nil{},cab("String")},d))))
def chk_maybe(-A: Data,-B: Data,m: Maybe<&2,A>,d: B,f: A -> B) -> B:
  match m:
    case None{}: d
    case Some{x}: f(x)
def cai(b: Bool,a: String,c: String) -> String:
  match b:
    case True{}: "check: " ++ a ++ c
    case False{}: ""
def chk_hd(-A: Data,a: List<&2,A>,d: A) -> A:
  match a:
    case Nil{}: d
    case Con{h,_}: h
def ceq(-A: Data,a: List<&2,A>) -> List<&2,A>:
  match a:
    case Nil{}: Nil{}
    case Con{_,t}: t
def chk_nth(-A: Data,n: Nat,a: List<&2,A>,d: A) -> A:
  match n a:
    case 0n Con{h,_}: h
    case 1n+p Con{_,t}: chk_nth(A,p,t,d)
    case _ _: d
def cg1(-A: Data,n: Nat,+x: A) -> List<&2,A>:
  match n:
    case 0n: Nil{}
    case 1n+p: Con{x,cg1(A,p,x)}
def chk_any(~A: Data,~C: Data,~f: C -> A -> Bool,+c: C,a: List<&2,A>) -> Bool:
  match a:
    case Nil{}: False{}
    case Con{+h,t}: Bool.or(f(c,h),chk_any(~A,~C,~f,c,t))
def chk_all(~A: Data,~C: Data,~f: C -> A -> Bool,+c: C,a: List<&2,A>) -> Bool:
  match a:
    case Nil{}: True{}
    case Con{+h,t}: Bool.and(f(c,h),chk_all(~A,~C,~f,c,t))
def chk_map(~A: Data,~B: Data,~C: Data,~f: C -> A -> B,+c: C,a: List<&2,A>) -> List<&2,B>:
  match a:
    case Nil{}: Nil{}
    case Con{+h,t}: Con{f(c,h),chk_map(~A,~B,~C,~f,c,t)}
def chk_map2(~A: Data,~B: Data,~C1: Data,~C2: Data,~f: C1 -> C2 -> A -> B,+a: C1,+b: C2,c: List<&2,
  A>) -> List<&2,B>:
  match c:
    case Nil{}: Nil{}
    case Con{+h,t}: Con{f(a,b,h),chk_map2(~A,~B,~C1,~C2,~f,a,b,t)}
def chk_fold(~A: Data,~S: Data,~C: Data,~f: C -> A -> S -> S,+c: C,b: List<&2,A>,+a: S) -> S:
  match b:
    case Nil{}: a
    case Con{+h,t}: chk_fold(~A,~S,~C,~f,c,t,f(c,h,a))
def ccd(-A: Data,-B: Data,-R: Type,p: KP<A,B>,k: A -> B -> R) -> R:
  CP{a,b} = p
  k(a,b)
def cc7(-R: Type,a: TypeDef,k: U32 -> List<&2,Param> -> Bool -> List<&2,CtorDef> -> R) -> R:
  TypeDef{s,b,d,c} = a
  k(s,b,d,c)
def cf7(-R: Type,d: Def,k: U32 -> List<&2,Param> -> Maybe<&2,
  Expr> -> Expr -> Bool -> String -> R) -> R:
  Def{s,a,r,b,i,p} = d
  k(s,a,r,b,i,p)
def chl(-R: Type,l: LawDef,k: U32 -> List<&2,Param> -> Expr -> R) -> R:
  LawDef{s,a,r} = l
  k(s,a,r)
def cfu(-R: Type,b: KF,k: List<&2,KA> -> List<&2,Bool> -> KA -> R) -> R:
  KF{a,e,r} = b
  k(a,e,r)
def chv(a: TypeDef) -> U32:
  TypeDef{s,_,_,_} = a
  s
def cha(d: Def) -> List<&2,Param>:
  Def{_,a,_,_,_,_} = d
  a
def chk_td_cs(a: TypeDef) -> List<&2,CtorDef>:
  TypeDef{_,_,_,b} = a
  b
def chk_pm_sym(p: Param) -> U32:
  Param{s,_,_,_} = p
  s
def chk_def_sym(d: Def) -> U32:
  Def{s,_,_,_,_,_} = d
  s
def chk_cd_sym(c: CtorDef) -> U32:
  CtorDef{s,_,_} = c
  s
def chk_case_ps(c: Case) -> List<&2,Pat>:
  Case{a,_} = c
  a
def cfe(b: KB) -> SymTab:
  KB{a,_,_,_,_,_,_} = b
  a
def caq(b: KB,c: U32) -> String:
  KB{a,_,_,_,_,_,_} = b
  symtab_name(a,c)
def cag(e: Expr) -> U32:
  match e:
    case ERefl{}: 1
    case EVar{_}: 2
    case ECtr{_,_}: 3
    case EAnn{_,ERefl{}}: 4
    case EAnn{ENum{_},ESet{}}: 5
    case ELam{_,_}: 6
    case EApp{_,_}: 7
    case _: 0
def chk_expr_sym1(e: Expr) -> U32:
  match e:
    case EVar{s}: U32.add(s,1)
    case ERef{s}: U32.add(s,1)
    case _: 0
def cey(e: Expr) -> U32:
  match e:
    case EVar{s}: U32.add(s,1)
    case EAnn{EVar{s},ESet{}}: U32.add(s,1)
    case _: 0
def ccn(e: Expr,f: U32,+t: List<&2,Expr>) -> List<&2,Expr>:
  match e f:
    case EApp{_,d} 4: b5k_list_app(Expr,d,t)
    case EApp{i,d} _: Con{i,b5k_list_app(Expr,d,t)}
    case ECtr{_,j} _: b5k_list_app(Expr,j,t)
    case EAnn{v,g} 2: Con{v,Con{g,t}}
    case EAnn{v,_} _: Con{v,t}
    case EOp{_,a,b} _: Con{a,Con{b,t}}
    case EPair{a,b} _: Con{a,Con{b,t}}
    case EEq{a,b} _: Con{a,Con{b,t}}
    case EList{k} _: b5k_list_app(Expr,k,t)
    case EUnOp{_,v} _: Con{v,t}
    case _ 0: t
    case _ 3: t
    case _ 4: t
    case ELam{_,b} _: Con{b,t}
    case ELet{_,v,b} _: Con{v,Con{b,t}}
    case EMat{h,Nil{}} _: b5k_list_app(Expr,h,t)
    case EMat{h,Con{Case{_,b},l}} _: Con{b,Con{EMat{h,l},t}}
    case EAll{Param{_,Some{g},_,_},b} _: Con{g,Con{b,t}}
    case EAll{Param{_,None{},_,_},b} _: Con{b,t}
    case EIf{c,a,b} _: Con{c,Con{a,Con{b,t}}}
    case _ _: t
def ca9(~C: Data,~p: C -> U32 -> Bool,+a: U32,+b: Nat,+c: C,h: List<&2,Expr>) -> Bool:
  match b h:
    case 0n _: False{}
    case _ Nil{}: False{}
    case 1n+f Con{+e,+t}:
      +g = chk_expr_sym1(e)
      d = Bool.and(U32.is_gt(g,0),Bool.or(U32.is_lt(a,3),U32.is_eq(cag(e),2)))
      Bool.pick(Bool,d,Bool.or(p(c,U32.sub(g,1)),ca9(~C,~p,a,f,c,t)),ca9(~C,~p,a,f,c,ccn(e,a,t)))
def cco(b: List<&2,Param>,a: List<&2,Expr>) -> List<&2,Expr>:
  match b:
    case Nil{}: a
    case Con{Param{_,Some{c},_,_},t}: Con{c,cco(t,a)}
    case Con{_,t}: cco(t,a)
def cez(b: List<&2,CtorDef>,a: List<&2,Expr>) -> List<&2,Expr>:
  match b:
    case Nil{}: a
    case Con{CtorDef{_,_,c},t}: cco(c,cez(t,a))
def b5k_chk_is_some(-A: Data,m: Maybe<&2,A>) -> Bool:
  match m:
    case Some{_}: True{}
    case None{}: False{}
def caj(m: Maybe<&2,U32>) -> Bool: U32.is_gt(Maybe.default(&2,U32,m,0),0)
def b5k_chk_u32_mem(a: List<&2,U32>,+x: U32) -> Bool: p_u32_mem(a,x)
def cci(c: SymTab,a: RaVec<Maybe<&2,U32>>,+b: U32) -> KA:
  +e = symtab_name(c,b)
  Bool.pick(KA,String.eq(e,"Data"),cab("#Data"),Bool.pick(KA,b5k_chk_is_universe(e),MM{},
    Bool.pick(KA,caj(ct_get(U32,a,b)),cab(e),M1{b})))
def cc9(a: KS,b: KS) -> KS:
  match a b:
    case ML{MH{h,c}} M3{d}: ML{MH{h,b5k_list_app(KA,c,d)}}
    case ML{MM{}} _: ML{MM{}}
    case _ _: ML{MZ{}}
def caw(r: KS) -> KA:
  match r:
    case ML{t}: t
    case M3{_}: MA{}
def cgt(r: KS) -> List<&2,KA>:
  match r:
    case M3{a}: a
    case ML{_}: Nil{}
def cam(+m: Nat,+d: SymTab,+c: RaVec<Maybe<&2,U32>>,w: KY) -> KS:
  match m w:
    case 0n MI{_}: ML{MA{}}
    case 0n MV{_}: M3{Nil{}}
    case 1n+_ MV{Nil{}}: M3{Nil{}}
    case 1n+f MV{Con{h,t}}: M3{Con{caw(cam(f,d,c,MI{h})),cgt(cam(f,d,c,MV{t}))}}
    case 1n+_ MI{EVar{e}}: ML{cci(d,c,e)}
    case 1n+_ MI{ERef{e}}: ML{cci(d,c,e)}
    case 1n+f MI{EApp{EAnn{j,ESet{}},g}}: cc9(cam(f,d,c,MI{j}),cam(f,d,c,MV{g}))
    case 1n+f MI{EApp{EVar{+e},Con{+o,Nil{}}}}:
      k = Bool.and(caj(ct_get(U32,c,e)),Bool.not(String.eq(symtab_name(d,e),"Kind")))
      Bool.pick(KS,k,cc9(ML{cci(d,c,e)},cam(f,d,c,MV{[o]})),ML{M4{e,o}})
    case 1n+f MI{EApp{EVar{+e},Con{+s,Con{+u,Nil{}}}}}:
      Bool.pick(KS,caj(ct_get(U32,c,e)),cc9(ML{cci(d,c,e)},cam(f,d,c,MV{[s,u]})),ML{MAD{e,s,u}})
    case 1n+f MI{EApp{j,g}}: cc9(cam(f,d,c,MI{j}),cam(f,d,c,MV{g}))
    case 1n+f MI{EAnn{EAll{p,b},ESet{}}}: cam(f,d,c,MI{EAll{p,b}})
    case 1n+f MI{EAll{Param{_,Some{r},+q,l},i}}:
      ML{MK{Bool.or(q,l),q,caw(cam(f,d,c,MI{r})),caw(cam(f,d,c,MI{i}))}}
    case 1n+f MI{EAll{Param{_,None{},+q,l},i}}: ML{MK{Bool.or(q,l),q,MA{},caw(cam(f,d,c,MI{i}))}}
    case 1n+_ MI{EEq{a,b}}: ML{MO{a,b,MA{},False{}}}
    case 1n+_ MI{EAnn{ELet{PWild{},EAnn{ERefl{},EEq{_,_}},_},_}}: ML{cab("#StuckRwt")}
    case 1n+f MI{EAnn{EOp{20,a,b},x}}: ML{MO{a,b,caw(cam(f,d,c,MI{x})),False{}}}
    case 1n+_ MI{EAnn{EOp{21,a,b},_}}: ML{MK{False{},False{},MO{a,b,MA{},False{}},cab("Empty")}}
    case 1n+_ MI{EOp{5,EOp{5,_,_},_}}: ML{cab("Sigma")}
    case 1n+_ MI{EOp{5,_,EOp{5,_,_}}}: ML{cab("Sigma")}
    case 1n+f MI{EOp{5,a,b}}: ML{MH{"Sigma",[caw(cam(f,d,c,MI{a})),caw(cam(f,d,c,MI{b}))]}}
    case 1n+_ MI{EAnn{ENum{+n},EUnit{}}}:
      Bool.pick(KS,U32.is_le(n,2),ML{cab("&" ++ b5k_u32_to_str(n))},ML{MA{}})
    case 1n+_ MI{ENum{+n}}: Bool.pick(KS,U32.is_le(n,2),ML{cab("&" ++ b5k_u32_to_str(n))},ML{MA{}})
    case 1n+_ MI{_}: ML{MA{}}
def cb2(+b: SymTab,+a: RaVec<Maybe<&2,U32>>,e: Expr) -> KA: caw(cam(32n,b,a,MI{e}))
type KG is Data:
  MG{}
  MC{v: U32}
  MAJ{b: U32}
  MAH{c: U32}
  MY{s: String}
  MJ{b: Bool}
  M5{sym: U32,fs: List<&2,KG>}
  MAF{a: KG,b: KG}
  MX{es: List<&2,KG>}
  MW{sym: U32}
  MR{sym: U32,args: List<&2,KG>}
type KL is Data:
  KL{sym: U32,val: KG}
type KO is Data:
  KO{cenv: List<&2,KL>,e: Expr}
type KW is Data:
  MB{cenv: List<&2,KL>,e: Expr}
  MAN{cenv: List<&2,KL>,v: KG,t: Expr,el: Expr}
  MU{m: Maybe<&2,KO>}
def cc8(a: U32,c: Maybe<&2,KH>) -> U32:
  match a c:
    case 0 Some{KH{_,_,_,_,_,b,_,_,_,_}}: b
    case 1 Some{KH{_,_,d,_,_,_,_,_,_,_}}: d
    case 2 Some{KH{_,_,_,_,False{},b,_,_,_,_}}: b
    case _ _: 0
def ca3(v: KG) -> U32:
  match v:
    case MG{}: 0
    case MW{_}: 1
    case MR{_,_}: 2
    case MC{_}: 3
    case M5{_,_}: 3
    case MJ{_}: 4
    case MY{_}: 5
    case _: 6
def cah(v: KG) -> Bool: U32.is_gt(ca3(v),0)
def cg4(a: KG,b: KG,c: U32) -> KG:
  match a b c:
    case MC{x} MC{y} 0: MC{U32.add(x,y)}
    case MC{x} MC{y} 1: MC{U32.sub(x,y)}
    case MC{x} MC{y} 2: MC{U32.mul(x,y)}
    case MC{x} MC{+y} 3: Bool.pick(KG,U32.is_zero(y),MG{},MC{U32.div(x,y)})
    case MC{x} MC{+y} 4: Bool.pick(KG,U32.is_zero(y),MG{},MC{U32.mod(x,y)})
    case MC{x} MC{y} 5: MC{U32.and(x,y)}
    case MC{x} MC{y} 6: MC{U32.or(x,y)}
    case MC{x} MC{y} 7: MC{U32.xor(x,y)}
    case MC{x} MC{y} 20: MJ{U32.is_eq(x,y)}
    case MC{x} MC{y} 21: MJ{U32.is_ne(x,y)}
    case MC{x} MC{y} 22: MJ{U32.is_lt(x,y)}
    case MC{x} MC{y} 23: MJ{U32.is_le(x,y)}
    case MC{x} MC{y} 24: MJ{U32.is_gt(x,y)}
    case MC{x} MC{y} 25: MJ{U32.is_ge(x,y)}
    case _ _ _: MG{}
def chb(+a: String,v: KG) -> KG:
  match v:
    case MC{+x}:
      c = Bool.pick(KG,String.eq(a,"Nat.double"),MC{U32.mul(x,2)},MG{})
      d = Bool.pick(KG,String.eq(a,"U32.is_zero"),MJ{U32.is_zero(x)},c)
      e = Bool.pick(KG,String.eq(a,"U32.not"),MC{U32.not(x)},d)
      Bool.pick(KG,String.eq(a,"U32.inc"),MC{U32.add(x,1)},e)
    case MJ{+b}: Bool.pick(KG,String.eq(a,"Bool.not"),MJ{Bool.not(b)},MG{})
    case _: MG{}
def chc(+c: String,f: KG,g: KG) -> KG:
  match f g:
    case MC{+x} MC{+y}:
      h = Bool.pick(KG,String.eq(c,"U32.is_lt"),MJ{U32.is_lt(x,y)},MG{})
      i = Bool.pick(KG,String.eq(c,"U32.is_ne"),MJ{U32.is_ne(x,y)},h)
      j = Bool.pick(KG,String.eq(c,"U32.is_eq"),MJ{U32.is_eq(x,y)},i)
      e = Bool.pick(KG,Bool.or(String.eq(c,"U32.mul"),String.eq(c,"Nat.mul")),MC{U32.mul(x,y)},j)
      d = Bool.pick(KG,Bool.or(String.eq(c,"U32.sub"),String.eq(c,"Nat.sub")),MC{U32.sub(x,y)},e)
      Bool.pick(KG,Bool.or(String.eq(c,"U32.add"),String.eq(c,"Nat.add")),MC{U32.add(x,y)},d)
    case MJ{+a} MJ{+b}:
      e = Bool.pick(KG,String.eq(c,"Bool.xor"),MJ{Bool.xor(a,b)},MG{})
      d = Bool.pick(KG,String.eq(c,"Bool.or"),MJ{Bool.or(a,b)},e)
      Bool.pick(KG,String.eq(c,"Bool.and"),MJ{Bool.and(a,b)},d)
    case MY{+a} MY{+b}:
      d = Bool.pick(KG,String.eq(c,"String.eq"),MJ{String.eq(a,b)},MG{})
      Bool.pick(KG,String.eq(c,"String.append"),MY{a ++ b},d)
    case _ _: MG{}
def cef(+b: SymTab,+a: U32,e: List<&2,KG>) -> KG:
  match e:
    case Nil{}:
      +d = symtab_name(b,a)
      Bool.pick(KG,String.eq(d,"Zero"),MC{0},Bool.pick(KG,String.eq(d,"True"),MJ{True{}},
        Bool.pick(KG,String.eq(d,"False"),MJ{False{}},M5{a,Nil{}})))
    case Con{MC{+k},Nil{}}:
      Bool.pick(KG,String.eq(symtab_name(b,a),"Succ"),MC{U32.add(k,1)},M5{a,[MC{k}]})
    case c: M5{a,c}
def cfh(a: List<&2,KL>,+b: U32) -> KG:
  match a:
    case Nil{}: MG{}
    case Con{KL{s,v},t}: Bool.pick(KG,U32.is_eq(s,b),v,cfh(t,b))
def cap(+i: Nat,+a: SymTab,q: List<&2,Pat>,r: List<&2,KG>,c: List<&2,KL>) -> Maybe<&2,List<&2,KL>>:
  match i q r:
    case 0n _ _: None{}
    case _ Nil{} Nil{}: Some{c}
    case 1n+f Con{PWild{},e} Con{_,g}: cap(f,a,e,g,c)
    case 1n+f Con{PVar{s,_},e} Con{m,g}: cap(f,a,e,g,Con{KL{s,m},c})
    case 1n+f Con{PNum{k},e} Con{MC{x},g}:
      Bool.pick(Maybe<&2,List<&2,KL>>,U32.is_eq(k,x),cap(f,a,e,g,c),None{})
    case 1n+f Con{PCtr{d,Nil{}},e} Con{MJ{+b},g}:
      +p = symtab_name(a,d)
      j = Bool.or(Bool.and(b,String.eq(p,"True")),Bool.and(Bool.not(b),String.eq(p,"False")))
      Bool.pick(Maybe<&2,List<&2,KL>>,j,cap(f,a,e,g,c),None{})
    case 1n+f Con{PCtr{d,Nil{}},e} Con{MC{x},g}:
      j = Bool.and(String.eq(symtab_name(a,d),"Zero"),U32.is_zero(x))
      Bool.pick(Maybe<&2,List<&2,KL>>,j,cap(f,a,e,g,c),None{})
    case 1n+f Con{PCtr{d,Con{t,Nil{}}},e} Con{MC{+x},g}:
      j = Bool.and(String.eq(symtab_name(a,d),"Succ"),U32.is_gt(x,0))
      Bool.pick(Maybe<&2,List<&2,KL>>,j,cap(f,a,Con{t,e},Con{MC{U32.sub(x,1)},g},c),None{})
    case 1n+f Con{PCtr{d,n},e} Con{M5{l,o},g}:
      h = cap(f,a,b5k_list_app(Pat,n,e),b5k_list_app(KG,o,g),c)
      Bool.pick(Maybe<&2,List<&2,KL>>,U32.is_eq(d,l),h,None{})
    case _ _ _: None{}
def cdh(i: List<&2,Case>,f: Maybe<&2,List<&2,KL>>,a: Expr,+b: SymTab,+g: KG,+c: List<&2,
  KL>) -> Maybe<&2,KO>:
  match i f:
    case _ Some{h}: Some{KO{h,a}}
    case Nil{} None{}: None{}
    case Con{Case{Con{p,Nil{}},e},d} None{}: cdh(d,cap(16n,b,[p],[g],c),e,b,g,c)
    case Con{_,d} None{}: cdh(d,None{},a,b,g,c)
def ceg(f: U32,c: KG,e: KG,g: Maybe<&2,Def>) -> Maybe<&2,KO>:
  match f g:
    case 0 Some{Def{_,Nil{},_,a,False{},_}}: Some{KO{Nil{},a}}
    case 1 Some{Def{_,Con{Param{b,_,False{},_},Nil{}},_,a,False{},_}}: Some{KO{[KL{b,c}],a}}
    case 2 Some{Def{_,Con{Param{b,_,False{},_},Con{Param{d,_,False{},_},Nil{}}},_,a,False{},_}}:
      Some{KO{[KL{d,e},KL{b,c}],a}}
    case 2 Some{Def{_,Nil{},_,ELam{Con{Param{b,_,_,_},Nil{}},ELam{Con{Param{d,_,_,_},Nil{}},a}},
      False{},_}}: Some{KO{[KL{d,e},KL{b,c}],a}}
    case _ _: None{}
def cc5(a: Bool,d: Maybe<&2,Def>) -> Bool:
  match a d:
    case False{} Some{Def{_,Con{Param{b,_,False{},_},Nil{}},_,EMat{Con{EVar{c},Nil{}},_},False{},
      _}}: U32.is_eq(b,c)
    case True{} Some{Def{_,Con{Param{b,_,False{},_},Con{Param{_,_,False{},_},Nil{}}},_,
      EMat{Con{EVar{c},Nil{}},_},False{},_}}: U32.is_eq(b,c)
    case _ _: False{}
def ca3_bad(v: KG) -> Bool:
  +q = ca3(v)
  Bool.and(U32.is_ge(q,3),U32.is_ne(q,5))
def ca3_12(v: KG) -> Bool: u32_eq2(ca3(v),1,2)
def caa(+i: KB,+a0: Nat,+d: Bool,+g: U32,w: KW) -> KG:
  KB{+k,+x,_,+a1,_,+n,_} = i
  match a0 w:
    case 0n _: MG{}
    case 1n+f MAN{ce,MJ{b},t,el}: caa(i,f,d,g,MB{ce,Bool.pick(Expr,b,t,el)})
    case 1n+_ MAN{_,_,_,_}: MG{}
    case 1n+f MU{Some{KO{ce,e}}}: caa(i,f,d,g,MB{ce,e})
    case 1n+_ MU{None{}}: MG{}
    case 1n+_ MB{_,ENum{v}}: MC{v}
    case 1n+_ MB{_,EFlt{b}}: MAJ{b}
    case 1n+_ MB{_,EChr{c}}: MAH{c}
    case 1n+_ MB{_,EStr{s}}: MY{s}
    case 1n+_ MB{h,EVar{+j}}:
      +cv = cfh(h,j)
      +y = symtab_name(k,j)
      z = Bool.or(Bool.and(U32.is_gt(g,0),U32.is_gt(cc8(2,ct_get(KH,a1,j)),g)),
        Bool.and(d,Bool.not(b5k_chk_is_some(Def,ct_get(Def,n,j)))))
      Bool.pick(KG,cah(cv),cv,Bool.pick(KG,Bool.or(String.eq(y,"Data"),String.eq(y,"Type")),
        MY{"#U:" ++ y},Bool.pick(KG,caj(ct_get(U32,x,j)),MY{"#T:" ++ y},
        Bool.pick(KG,z,MW{j},MG{}))))
    case 1n+f MB{+h,ELam{Con{Param{p,_,_,_},Nil{}},r}}:
      caa(i,f,d,g,MB{Con{KL{p,MW{U32.add(100000,b5k_list_len(KL,h))}},h},r})
    case 1n+f MB{h,EUnOp{1,v}}: caa(i,f,d,g,MB{h,v})
    case 1n+f MB{h,EAnn{EOp{0,EAnn{ENum{1},ESet{}},b},EVar{tn}}}:
      Bool.pick(KG,String.eq(symtab_name(k,tn),"Nat"),MG{},caa(i,f,d,g,MB{h,EOp{0,ENum{1},b}}))
    case 1n+f MB{h,EAnn{EOp{0,ENum{1},b},EVar{tn}}}:
      Bool.pick(KG,String.eq(symtab_name(k,tn),"Nat"),MG{},caa(i,f,d,g,MB{h,EOp{0,ENum{1},b}}))
    case 1n+f MB{h,EAnn{v,_}}: caa(i,f,d,g,MB{h,v})
    case 1n++f MB{+h,EOp{+op,a,b}}:
      +l = caa(i,f,d,g,MB{h,a})
      +o = caa(i,f,d,g,MB{h,b})
      +u = cg4(l,o,op)
      m = Bool.and(Bool.or(d,U32.is_eq(op,5)),Bool.and(cah(l),cah(o)))
      Bool.pick(KG,cah(u),u,Bool.pick(KG,m,MR{U32.add(200000,op),[l,o]},MG{}))
    case 1n++f MB{+h,EIf{c,t,el}}: caa(i,f,d,g,MAN{h,caa(i,f,d,g,MB{h,c}),t,el})
    case 1n++f MB{+h,EMat{Con{sc,Nil{}},cs}}:
      +sv = caa(i,f,d,g,MB{h,sc})
      Bool.pick(KG,ca3_bad(sv),caa(i,f,d,g,MU{cdh(cs,None{},EUnit{},k,sv,h)}),MG{})
    case 1n+f MB{_,ECtr{j,Nil{}}}: cef(k,j,Nil{})
    case 1n+f MB{h,ECtr{j,Con{a,Nil{}}}}: cef(k,j,[caa(i,f,d,g,MB{h,a})])
    case 1n++f MB{+h,ECtr{j,Con{a,Con{b,Nil{}}}}}:
      cef(k,j,[caa(i,f,d,g,MB{h,a}),caa(i,f,d,g,MB{h,b})])
    case 1n++f MB{+h,EPair{a,b}}:
      +l = caa(i,f,d,g,MB{h,a})
      +o = caa(i,f,d,g,MB{h,b})
      Bool.pick(KG,Bool.and(cah(l),cah(o)),MAF{l,o},MG{})
    case 1n++f MB{+h,EApp{ELam{Con{Param{p1,_,_,_},Nil{}},ELam{Con{Param{p2,_,_,_},Nil{}},r}},
      Con{a,Con{b,Nil{}}}}}:
      +l = caa(i,f,d,g,MB{h,a})
      +o = caa(i,f,d,g,MB{h,b})
      Bool.pick(KG,Bool.and(cah(l),cah(o)),caa(i,f,d,g,MB{[KL{p2,o},KL{p1,l}],r}),MG{})
    case 1n+f MB{_,EApp{EVar{+j},Nil{}}}: caa(i,f,d,g,MU{ceg(0,MG{},MG{},ct_get(Def,n,j))})
    case 1n++f MB{h,EApp{EVar{+j},Con{a,Nil{}}}}:
      +l = caa(i,f,d,g,MB{h,a})
      +u = chb(symtab_name(k,j),l)
      +md = ct_get(Def,n,j)
      +r1 = Bool.pick(KG,cah(u),u,Bool.pick(KG,cah(l),caa(i,f,d,g,MU{ceg(1,l,MG{},md)}),MG{}))
      m = Bool.and(d,Bool.and(ca3_12(l),cc5(False{},md)))
      Bool.pick(KG,cah(r1),r1,Bool.pick(KG,m,MR{j,[l]},MG{}))
    case 1n++f MB{+h,EApp{EVar{+j},Con{a,Con{b,Nil{}}}}}:
      +l = caa(i,f,d,g,MB{h,a})
      +o = caa(i,f,d,g,MB{h,b})
      +y = symtab_name(k,j)
      +u = chc(y,l,o)
      +md = ct_get(Def,n,j)
      +r1 = Bool.pick(KG,cah(u),u,Bool.pick(KG,Bool.and(cah(l),cah(o)),
        caa(i,f,d,g,MU{ceg(2,l,o,md)}),MG{}))
      m = Bool.and(d,Bool.and(ca3_12(l),Bool.and(cah(o),
        Bool.or(cc5(True{},md),String.eq(y,"Nat.add")))))
      Bool.pick(KG,cah(r1),r1,Bool.pick(KG,m,MR{j,[l,o]},MG{}))
    case 1n++f MB{+h,EApp{EVar{+j},Con{a,Con{b,Con{c,Nil{}}}}}}:
      +l = caa(i,f,d,g,MB{h,a})
      +o = caa(i,f,d,g,MB{h,b})
      +vc = caa(i,f,d,g,MB{h,c})
      m = Bool.and(d,Bool.and(ca3_12(vc),Bool.and(Bool.not(ca3_bad(l)),Bool.not(ca3_bad(o)))))
      Bool.pick(KG,m,MR{j,[vc]},MG{})
    case _ _: MG{}
def cbc(+g: Nat,a: KG,b: KG) -> Bool:
  match g a b:
    case 0n _ _: False{}
    case _ MC{x} MC{y}: U32.is_ne(x,y)
    case _ MAJ{x} MAJ{y}: U32.is_ne(x,y)
    case _ MAH{x} MAH{y}: U32.is_ne(x,y)
    case _ MY{x} MY{y}: Bool.not(String.eq(x,y))
    case _ MJ{x} MJ{y}: Bool.xor(x,y)
    case _ MW{h} MW{i}: U32.is_ne(h,i)
    case 1n+f MAF{o,p} MAF{q,r}: Bool.or(cbc(f,o,q),cbc(f,p,r))
    case 1n+f MR{h,d} MR{i,e}: Bool.or(U32.is_ne(h,i),cbc(f,MX{d},MX{e}))
    case 1n+f M5{h,d} M5{i,e}: Bool.or(U32.is_ne(h,i),cbc(f,MX{d},MX{e}))
    case 1n+f MX{Con{m,Nil{}}} MX{Con{n,Nil{}}}: cbc(f,m,n)
    case 1n+f MX{Con{m,Con{s,Nil{}}}} MX{Con{n,Con{t,Nil{}}}}: Bool.or(cbc(f,m,n),cbc(f,s,t))
    case _ x y:
      +j = ca3(x)
      +k = ca3(y)
      l = Bool.and(U32.is_gt(j,0),Bool.and(U32.is_le(j,4),Bool.and(U32.is_gt(k,0),U32.is_le(k,4))))
      c = Bool.not(Bool.or(Bool.and(U32.is_eq(j,2),U32.is_eq(k,4)),
        Bool.and(U32.is_eq(j,4),U32.is_eq(k,2))))
      Bool.and(l,Bool.and(U32.is_ne(j,k),c))
def cas(+e: KB,+c: U32,+d: Bool,a: Expr,b: Expr) -> Bool:
  cbc(16n,caa(e,24n,d,c,MB{Nil{},a}),caa(e,24n,d,c,MB{Nil{},b}))
def caf(t: KA) -> U32:
  match t:
    case MA{}: 1
    case MM{}: 2
    case MH{+h,_}: u32_sel(String.eq(h,"#Data"),3,u32_sel(String.eq(h,"Empty"),8,
      u32_sel(String.eq(h,"Quant"),9,4)))
    case MO{_,_,_,_}: 5
    case MK{_,_,_,_}: 6
    case M1{_}: 7
    case _: 0
def cfz(h: List<&2,KA>,i: List<&2,KA>,c: List<&2,KM>) -> List<&2,KM>:
  match h i:
    case Con{+f,j} Con{+g,k}:
      +e = caf(g)
      +a: List<&2,KM> = Con{KM{f,g},c}
      cfz(j,k,Bool.pick(List<&2,KM>,Bool.or(u32_eq2(caf(f),2,3),u32_eq2(e,2,3)),Con{KM{g,f},a},a))
    case _ _: c
def ced(+b: String,+a: String) -> Bool:
  c = Bool.or(Bool.and(String.eq(b,"Bool"),String.ends_with(a,".Bool")),
    Bool.and(String.eq(a,"Bool"),String.ends_with(b,".Bool")))
  d = Bool.or(Bool.and(String.eq(b,"List"),String.ends_with(a,".List")),
    Bool.and(String.eq(a,"List"),String.ends_with(b,".List")))
  e = Bool.or(Bool.and(String.eq(b,"&2"),Bool.or(String.eq(a,"&1"),String.eq(a,"&0"))),
    Bool.and(String.eq(b,"&1"),String.eq(a,"&0")))
  Bool.or(String.eq(b,a),Bool.or(c,Bool.or(d,e)))
def cfx(a: Expr,b: Expr) -> Bool:
  match a b:
    case EVar{x} EApp{_,Con{EVar{y},_}}: U32.is_eq(x,y)
    case EApp{_,Con{EVar{x},_}} EVar{y}: U32.is_eq(x,y)
    case EOp{5,_,_} EVar{_}: True{}
    case _ _: False{}
def cae(+j: Nat,+d: KB,q: List<&2,KM>) -> Bool:
  match j q:
    case 0n _: True{}
    case _ Nil{}: True{}
    case 1n+f Con{KM{MM{},MH{h,_}},c}: Bool.pick(Bool,String.eq(h,"#Data"),False{},cae(f,d,c))
    case 1n+f Con{KM{MH{h,_},MM{}},c}: Bool.pick(Bool,String.eq(h,"#Data"),cae(f,d,c),False{})
    case 1n+f Con{KM{M4{+k,+e},M4{+l,+g}},c}:
      i = Bool.or(cas(d,0,False{},EApp{EVar{k},[e]},EApp{EVar{l},[g]}),
        Bool.and(U32.is_eq(k,l),Bool.or(cas(d,0,False{},e,g),cfx(e,g))))
      Bool.pick(Bool,i,False{},cae(f,d,c))
    case 1n+f Con{KM{MAD{h,e,g},M1{v}},c}:
      Bool.pick(Bool,cas(d,0,True{},EApp{EVar{h},[e,g]},EVar{v}),False{},cae(f,d,c))
    case 1n+f Con{KM{M1{v},MAD{h,e,g}},c}:
      Bool.pick(Bool,cas(d,0,True{},EVar{v},EApp{EVar{h},[e,g]}),False{},cae(f,d,c))
    case 1n+f Con{KM{MK{o,m,e,p},MK{r,n,g,s}},c}: Bool.pick(Bool,
      Bool.or(Bool.xor(m,n),Bool.and(o,Bool.not(r))),False{},cae(f,d,Con{KM{g,e},Con{KM{p,s},c}}))
    case 1n+f Con{KM{MK{_,_,_,_},MH{h,_}},c}:
      Bool.pick(Bool,String.eq(h,"Sigma"),cae(f,d,c),False{})
    case 1n+f Con{KM{MH{h,_},MK{_,_,_,_}},c}:
      Bool.pick(Bool,String.eq(h,"Sigma"),cae(f,d,c),False{})
    case 1n+f Con{KM{MK{_,_,_,_},MO{_,_,_,_}},_}: False{}
    case 1n+f Con{KM{MO{_,_,_,_},MK{_,_,_,_}},_}: False{}
    case 1n+f Con{KM{MO{e,t,_,_},MO{g,u,_,_}},c}:
      Bool.pick(Bool,Bool.or(cas(d,0,False{},e,g),cas(d,0,False{},t,u)),False{},cae(f,d,c))
    case 1n+f Con{KM{MO{a,b,_,_},MH{+h,_}},c}:
      w = Bool.or(String.eq(h,"Equal"),Bool.and(String.eq(h,"Empty"),cas(d,0,False{},a,b)))
      Bool.pick(Bool,w,cae(f,d,c),False{})
    case 1n+f Con{KM{MH{h,_},MO{_,_,_,_}},c}:
      Bool.pick(Bool,String.eq(h,"Equal"),cae(f,d,c),False{})
    case 1n+f Con{KM{MH{k,+e},MH{l,+g}},+c}:
      x = Bool.pick(List<&2,KM>,U32.is_eq(b5k_list_len(KA,e),b5k_list_len(KA,g)),cfz(e,g,c),c)
      Bool.pick(Bool,ced(k,l),cae(f,d,x),False{})
    case 1n+f Con{_,c}: cae(f,d,c)
def cfq(b: KB,c: KA,a: KA) -> Bool:
  match c a:
    case MA{} _: True{}
    case _ MA{}: True{}
    case MH{d,Nil{}} MH{e,Nil{}}: ced(d,e)
    case f g: cae(64n,b,[KM{f,g}])
def cd7(b: List<&2,KA>,a: List<&2,KV>) -> List<&2,KV>:
  match b:
    case Nil{}: a
    case Con{h,Nil{}}: Con{MS{h},a}
    case Con{h,t}: Con{MS{h},Con{MAG{", "},cd7(t,a)}}
def cak(b: Nat,q: List<&2,KV>) -> String:
  match b q:
    case 0n _: ""
    case _ Nil{}: ""
    case 1n+f Con{MAG{s},a}: s ++ cak(f,a)
    case 1n+f Con{MS{MZ{}},a}: "TypeFamily" ++ cak(f,a)
    case 1n+f Con{MS{M4{_,_}},a}: "TypeFamily" ++ cak(f,a)
    case 1n+f Con{MS{MM{}},a}: "Type" ++ cak(f,a)
    case 1n+f Con{MS{MK{_,_,_,_}},a}: "Fn" ++ cak(f,a)
    case 1n+f Con{MS{MO{_,_,_,_}},a}: "Equal" ++ cak(f,a)
    case 1n+f Con{MS{MH{h,Nil{}}},a}: h ++ cak(f,a)
    case 1n+f Con{MS{MH{h,c}},a}: h ++ "<" ++ cak(f,cd7(c,Con{MAG{">"},a}))
    case 1n+f Con{MS{_},a}: "_" ++ cak(f,a)
def cbi(a: String,c: KA,b: KA) -> String:
  "check: " ++ a ++ ": type mismatch (expected " ++ cak(64n,[MS{b}])
    ++ ", got " ++ cak(64n,[MS{c}]) ++ ")"
def cbk(d: KB,a: String,+c: KA,+b: KA,e: KK) -> KK: Bool.pick(KK,cfq(d,c,b),e,ME{cbi(a,c,b)})
def cbw(+a: Bool,d: List<&2,Param>) -> List<&2,Bool>:
  match d:
    case Nil{}: Nil{}
    case Con{Param{_,_,+c,b},t}: Con{Bool.pick(Bool,a,Bool.or(c,b),c),cbw(a,t)}
def cb5(+a: Bool,+d: SymTab,+b: RaVec<Maybe<&2,U32>>,i: List<&2,Param>) -> List<&2,KA>:
  match i:
    case Nil{}: Nil{}
    case Con{Param{_,h,c,_},g}:
      +f = cb5(a,d,b,g)
      Bool.pick(List<&2,KA>,Bool.and(a,c),f,Con{chk_maybe(Expr,KA,h,MA{},e => cb2(d,b,e)),f})
def cgu(-A: Data,m: Maybe<&2,U32>,v: A,t: RaVec<Maybe<&2,A>>) -> RaVec<Maybe<&2,A>>:
  match m:
    case None{}: t
    case Some{s}: ct_set(A,t,s,v)
def cec(+c: SymTab,+f: RaVec<Maybe<&2,U32>>,+b: String,h: List<&2,CtorDef>,g: RaVec<Maybe<&2,
  KE>>) -> RaVec<Maybe<&2,KE>>:
  match h:
    case Nil{}: g
    case Con{CtorDef{d,_,+a},e}: cec(c,f,b,e,ct_set(KE,g,d,
      KE{b,b5k_list_len(Param,a),cbw(True{},a),cbw(False{},a),cb5(False{},c,f,a)}))
def cdu(a: List<&2,Param>,b: RaVec<Maybe<&2,U32>>) -> RaVec<Maybe<&2,U32>>:
  match a:
    case Nil{}: b
    case Con{Param{s,_,_,_},t}: cdu(t,ct_set(U32,b,s,0))
def ccx(+a: SymTab,+f: RaVec<Maybe<&2,U32>>,h: List<&2,TypeDef>,g: RaVec<Maybe<&2,
  KE>>) -> RaVec<Maybe<&2,KE>>:
  match h:
    case Nil{}: g
    case Con{TypeDef{b,d,_,i},c}: ccx(a,f,c,cec(a,cdu(d,f),symtab_name(a,b),i,g))
def cdw(c: RaVec<Maybe<&2,U32>>,e: Expr,+a: U32) -> U32:
  match e:
    case EAll{_,b}: cdw(c,b,U32.add(a,1))
    case EVar{s}: u32_sel(caj(ct_get(U32,c,s)),a,U32.add(a,16))
    case EApp{EVar{s},_}: u32_sel(caj(ct_get(U32,c,s)),a,U32.add(a,16))
    case _: U32.add(a,16)
def cbu(j: List<&2,Param>,e: List<&2,Param>) -> List<&2,Param>:
  match j e:
    case Nil{} _: Nil{}
    case Con{p,a} Nil{}: Con{p,a}
    case Con{Param{f,g,k,h},a} Con{Param{_,c,i,d},b}:
      Con{Param{f,Maybe.or(&2,Expr,g,c),Bool.or(k,i),Bool.or(h,d)},cbu(a,b)}
def cfj(c: List<&2,Param>,ret: Maybe<&2,Expr>) -> Maybe<&2,Expr>:
  match c ret:
    case Con{_,a} Some{EAll{_,b}}: cfj(a,Some{b})
    case _ r: r
def cdn(i: List<&2,Param>,ret: Maybe<&2,Expr>) -> List<&2,Param>:
  match i ret:
    case Con{Param{f,None{},j,g},a} Some{EAll{Param{_,d,h,e},b}}:
      Con{Param{f,d,Bool.or(j,h),Bool.or(g,e)},cdn(a,Some{b})}
    case Con{p,a} Some{EAll{_,b}}: Con{p,cdn(a,Some{b})}
    case c _: c
def cc1(b: List<&2,Param>,d: Maybe<&2,LawDef>) -> List<&2,Param>:
  match d:
    case None{}: b
    case Some{LawDef{_,Nil{},a}}: cdn(b,Some{a})
    case Some{LawDef{_,c,_}}: cbu(b,c)
def cdq(b: List<&2,Param>,ret: Maybe<&2,Expr>,c: Maybe<&2,LawDef>) -> Maybe<&2,Expr>:
  match ret c:
    case None{} Some{LawDef{_,Nil{},a}}: cfj(b,Some{a})
    case None{} Some{LawDef{_,_,a}}: Some{a}
    case r _: r
type KR is Data:
  KR{syms: SymTab,tm: RaVec<Maybe<&2,U32>>,ds: List<&2,Def>,ps: List<&2,Param>}
def che(f: KR,+a: U32) -> Bool:
  KR{e,g,h,i} = f
  c = Bool.or(cd3(symtab_name(e,a)),Bool.or(caj(ct_get(U32,g,a)),
    chk_any(~Def,~U32,~(s => d => U32.is_eq(chk_def_sym(d),s)),a,h)))
  Bool.and(Bool.not(chk_any(~Param,~U32,~(s => p => U32.is_eq(chk_pm_sym(p),s)),a,i)),Bool.not(c))
def chj(h: SymTab,l: RaVec<Maybe<&2,U32>>,d: List<&2,Def>,i: List<&2,Param>,c: Bool,j: KA) -> KA:
  match c j:
    case True{} MO{+a,+b,k,m}:
      Bool.pick(KA,ca9(~KR,~(e => s => che(e,s)),4,32n,KR{h,l,d,i},[a,b]),cab("Sigma"),MO{a,b,k,m})
    case _ g: g
def cb3(+a: Bool,d: List<&2,Param>,+b: U32) -> U32:
  match a d:
    case True{} Con{Param{_,_,True{},True{}},c}: cb3(True{},c,U32.add(b,1))
    case False{} Con{Param{_,_,e,_},t}: cb3(False{},t,u32_sel(e,b,U32.add(b,1)))
    case _ _: b
def cb5_live(ts: List<&2,KA>,es: List<&2,Bool>) -> List<&2,KA>:
  match ts es:
    case Con{t,tt} Con{False{},et}: Con{t,cb5_live(tt,et)}
    case Con{_,tt} Con{True{},et}: cb5_live(tt,et)
    case _ _: Nil{}
def cen(+a: SymTab,+i: RaVec<Maybe<&2,U32>>,+m: RaVec<Maybe<&2,LawDef>>,+d: List<&2,Def>,o: List<&2,
  Def>,+j: U32,n: RaVec<Maybe<&2,KH>>) -> RaVec<Maybe<&2,KH>>:
  match o:
    case Nil{}: n
    case Con{Def{+g,+f,+ret,_,b,_},k}:
      +l = ct_get(LawDef,m,g)
      +c = cc1(f,l)
      +h = cdq(f,ret,l)
      +p = Bool.and(Bool.not(b5k_chk_is_some(Expr,ret)),b5k_chk_is_some(LawDef,l))
      +pts = cb5(False{},a,i,c)
      +pes = cbw(False{},c)
      cen(a,i,m,d,k,U32.add(j,1),ct_set(KH,n,g,KH{cb3(False{},c,0),b5k_list_len(Param,c),
        cb3(True{},c,0),chk_maybe(Expr,U32,h,16,e => cdw(i,e,0)),b,j,pts,
        cb5_live(pts,pes),pes,chj(a,i,d,c,p,chk_maybe(Expr,KA,h,MA{},e => cb2(a,i,e)))}))
def cho(a: SymTab,b: KD,m: RaVec<Maybe<&2,KE>>) -> RaVec<Maybe<&2,KE>>:
  KD{c,d,e} = b
  cgu(KE,symtab_lookup(a,c),KE{d,e,Nil{},Nil{},Nil{}},m)
def cg2(+b: List<&2,TypeDef>,+c: List<&2,Def>,g: List<&2,LawDef>,+a: SymTab) -> KB:
  e = chk_fold(~String,~RaVec<Maybe<&2,U32>>,~SymTab,~(o => p => m =>
    cgu(U32,symtab_lookup(o,p),1,m)),a,["Empty","Unit","Bool","Cmp","Either","Sigma","Pair","Nat",
    "Maybe","Result","Poll","List","Word","Word.Nil","Word.Con","U32","F32","Char","String","Array",
    "Image","Tool","Event","Map","IO","IO.OP","App","File","Socket","Listener","Window","Audio",
    "Chan","Quant","Type","Data","Kind","Set"],RVEmpty{})
  h = chk_fold(~Def,~RaVec<Maybe<&2,U32>>,~Unit,~(_ => d => m => ct_set(U32,m,chk_def_sym(d),0)),
    Unit{},c,e)
  +i = chk_fold(~TypeDef,~RaVec<Maybe<&2,U32>>,~Unit,~(_ => q => m => ct_set(U32,m,chv(q),2)),
    Unit{},b,h)
  j = chk_fold(~KD,~RaVec<Maybe<&2,KE>>,~SymTab,~cho,a,cel(),RVEmpty{})
  +n = chk_fold(~LawDef,~RaVec<Maybe<&2,LawDef>>,~Unit,
    ~(_ => l => m => chl(RaVec<Maybe<&2,LawDef>>,l,+s => k => ret =>
    ct_set(LawDef,m,s,LawDef{s,k,ret}))),Unit{},g,RVEmpty{})
  f = chk_fold(~Def,~RaVec<Maybe<&2,Def>>,~Unit,~(_ => +d => m => ct_set(Def,m,chk_def_sym(d),d)),
    Unit{},c,RVEmpty{})
  KB{a,i,ccx(a,i,b,j),cen(a,i,n,c,c,1,RVEmpty{}),n,f,b}
def cd6(g: List<&2,TypeDef>,e: Bool,h: Maybe<&2,TypeDef>,+b: SymTab,+a: Bool,+c: U32,
  +f: String) -> Maybe<&2,TypeDef>:
  match g e:
    case _ True{}: h
    case Nil{} False{}: None{}
    case Con{TypeDef{+s,i,d,j},t} False{}:
      k = Bool.pick(Bool,a,U32.is_eq(s,c),String.eq(symtab_name(b,s),f))
      cd6(t,k,Some{TypeDef{s,i,d,j}},b,a,c,f)
def b5k_chk_find_tdef(+b: SymTab,d: List<&2,TypeDef>,+a: Bool,+c: U32,
  +e: String) -> Maybe<&2,TypeDef>: cd6(d,False{},None{},b,a,c,e)
def cew(s: String,a: String) -> String:
  match s:
    case SNil{}: a
    case SCon{+c,t}: cew(t,Bool.pick(String,U32.is_eq(Char.to_u32(c),46),SNil{},SCon{c,a}))
def cbh(e: KB,+c: U32) -> Maybe<&2,KE>:
  KB{+b,_,+a,d,_,_,_} = e
  chk_maybe(KE,Maybe<&2,KE>,ct_get(KE,a,c),chk_maybe(KH,Maybe<&2,KE>,ct_get(KH,d,c),None{},_ =>
    chk_maybe(U32,Maybe<&2,KE>,symtab_lookup(b,String.reverse(cew(symtab_name(b,c),SNil{}))),None{},
    f => ct_get(KE,a,f))),g => Some{g})
def cbx(g: KB,+a: U32) -> Bool:
  KB{d,b,c,e,f,_,_} = g
  chk_maybe(KH,Bool,ct_get(KH,e,a),Bool.or(Bool.or(b5k_chk_is_some(KE,ct_get(KE,c,a)),
    Bool.or(b5k_chk_is_some(U32,ct_get(U32,b,a)),b5k_chk_is_some(LawDef,ct_get(LawDef,f,a)))),
    cd3(symtab_name(d,a))),_ => True{})
def cds(e: List<&2,KC>,f: Bool,d: Bool,i: Bool,g: Bool,t: KA,+a: U32) -> KQ:
  match e f:
    case _ True{}: M6{d,i,g,t}
    case Nil{} False{}: MT{}
    case Con{KC{s,j,h,b,_,k},c} False{}: cds(c,U32.is_eq(s,a),j,h,b,k,a)
def cao(a: List<&2,KC>,+b: U32) -> KQ: cds(a,False{},False{},False{},False{},MA{},b)
def cfc(+a: String,c: List<&2,U32>,+b: List<&2,U32>) -> KK:
  match c:
    case Nil{}: MF{b}
    case Con{+h,t}: chk_if(KK,b5k_chk_u32_mem(b,h),_ =>
      ME{"check: " ++ a ++ ": affine variable consumed more than allowed"},_ => cfc(a,t,Con{h,b}))
def ceu(c: List<&2,U32>,+b: List<&2,U32>,+a: List<&2,U32>) -> List<&2,U32>:
  match c:
    case Nil{}: a
    case Con{+h,t}: ceu(t,b,Bool.pick(List<&2,U32>,b5k_chk_u32_mem(b,h),a,Con{h,a}))
def cbq(b: List<&2,KC>,+a: U32) -> Bool:
  match b:
    case Nil{}: False{}
    case Con{KC{s,_,_,_,_,_},t}: Bool.or(U32.is_eq(s,a),cbq(t,a))
def cev(+b: List<&2,KC>,u: List<&2,U32>,+a: List<&2,U32>) -> List<&2,U32>:
  match u:
    case Nil{}: a
    case Con{+h,t}: cev(b,t,Bool.pick(List<&2,U32>,cbq(b,h),a,Con{h,a}))
def ce8(a: RaVec<Maybe<&2,Def>>,e: Expr) -> Expr:
  match e:
    case EApp{EVar{+s},Nil{}}: chk_maybe(Def,Expr,ct_get(Def,a,s),EApp{EVar{s},Nil{}},d =>
      cf7(Expr,d,_ => g => _ => c => f => _ => Bool.pick(Expr,
      Bool.and(U32.is_zero(b5k_list_len(Param,g)),Bool.not(f)),c,EApp{EVar{s},Nil{}})))
    case b: b
def cce(+j: KB,+a: Bool,p: List<&2,Param>) -> List<&2,KC>:
  KB{+c,+f,_,_,_,+g,_} = j
  match p:
    case Nil{}: Nil{}
    case Con{Param{+k,n,+b,+h},l}:
      +d = cce(j,a,l)
      m = Bool.and(b,Bool.and(Bool.not(h),Bool.not(a)))
      o = chk_maybe(Expr,KA,n,MA{},e => cb2(c,f,ce8(g,e)))
      Bool.pick(List<&2,KC>,String.eq(symtab_name(c,k),"_"),d,
        Con{KC{k,Bool.or(a,Bool.or(b,h)),m,False{},Bool.and(b,h),o},d})
def ccp(b: List<&2,KC>) -> List<&2,KC>:
  match b:
    case Nil{}: Nil{}
    case Con{KC{s,_,_,c,d,t},a}: Con{KC{s,True{},False{},c,d,t},ccp(a)}
def cbn(b: List<&2,KC>) -> List<&2,KC>:
  match b:
    case Nil{}: Nil{}
    case Con{KC{s,_,_,c,True{},t},a}: Con{KC{s,True{},False{},c,True{},t},cbn(a)}
    case Con{_,a}: cbn(a)
def cc3(+a: Bool,+b: Bool,e: List<&2,KC>) -> List<&2,KC>:
  match e:
    case Nil{}: Nil{}
    case Con{KC{s,d,_,_,f,t},c}: Con{KC{s,Bool.or(d,a),a,b,f,t},cc3(a,b,c)}
def cfv(d: Maybe<&2,KE>,c: U32,e: KA) -> Bool:
  match d e:
    case None{} _: False{}
    case Some{KE{+a,b,_,_,_}} MH{+g,_}:
      f = Bool.or(Bool.and(String.eq(a,"Sigma"),String.eq(g,"Pair")),
        Bool.and(String.eq(a,"Pair"),String.eq(g,"Sigma")))
      h = Bool.and(String.eq(g,"Word"),Bool.or(String.eq(a,"Word.Nil"),String.eq(a,"Word.Con")))
      Bool.and(U32.is_eq(c,b),Bool.or(String.eq(a,g),Bool.or(f,h)))
    case Some{KE{_,_,_,_,_}} MK{_,_,_,_}: False{}
    case Some{KE{_,_,_,_,_}} MO{_,_,_,_}: False{}
    case Some{KE{_,b,_,_,_}} _: U32.is_eq(c,b)
def cep(a: Bool,c: Maybe<&2,KE>) -> List<&2,Bool>:
  match c:
    case None{}: Nil{}
    case Some{KE{_,_,b,d,_}}: Bool.pick(List<&2,Bool>,a,b,d)
def ccr(e: Maybe<&2,KE>,f: KA) -> List<&2,KA>:
  match e f:
    case None{} _: Nil{}
    case Some{KE{+c,+d,_,_,Nil{}}} MH{_,Con{+a,Nil{}}}:
      Bool.pick(List<&2,KA>,Bool.and(String.eq(c,"Array"),U32.is_eq(d,1)),[a],
        Bool.pick(List<&2,KA>,Bool.and(String.eq(c,"Array"),U32.is_eq(d,2)),
        [MH{"Array",[a]},MH{"Array",[a]}],Nil{}))
    case Some{KE{+c,+d,_,_,Nil{}}} MH{_,Con{+a,Con{+b,Nil{}}}}:
      Bool.pick(List<&2,KA>,Bool.and(String.eq(c,"Maybe"),U32.is_eq(d,1)),[b],
        Bool.pick(List<&2,KA>,Bool.and(String.eq(c,"List"),U32.is_eq(d,2)),[b,MH{"List",[a,b]}],
        Bool.pick(List<&2,KA>,Bool.and(Bool.or(String.eq(c,"Pair"),String.eq(c,"Sigma")),
        U32.is_eq(d,2)),[a,b],Nil{})))
    case Some{KE{_,_,_,_,g}} _: g
def ceo(c: KA) -> List<&2,KA>:
  match c:
    case MH{+h,Con{a,Con{b,Nil{}}}}:
      Bool.pick(List<&2,KA>,Bool.or(String.eq(h,"Sigma"),String.eq(h,"Pair")),[a,b],Nil{})
    case _: Nil{}
def cfl(c: List<&2,Expr>,b: KA) -> List<&2,KA>:
  match b:
    case MH{_,Con{_,Con{MA{},Nil{}}}}: Nil{}
    case MH{h,Con{_,Con{a,Nil{}}}}:
      Bool.pick(List<&2,KA>,String.eq(h,"List"),cg1(KA,U32.to_nat(b5k_list_len(Expr,c)),a),Nil{})
    case _: Nil{}
def ccj(d: List<&2,Pat>,+b: List<&2,Bool>,+c: List<&2,KA>,+a: Bool) -> List<&2,KN>:
  match d:
    case Nil{}: Nil{}
    case Con{p,e}:
      Con{KN{p,Bool.or(chk_hd(Bool,b,False{}),a),chk_hd(KA,c,MA{})},ccj(e,ceq(Bool,b),ceq(KA,c),a)}
def ceh(-A: Data,a: KQ,d: A,f: Bool -> KA -> A) -> A:
  match a:
    case M6{b,_,_,t}: f(b,t)
    case MT{}: d
def ca6(a: List<&2,KC>,e: Expr) -> Bool:
  match e:
    case EVar{b}: ceh(Bool,cao(a,b),False{},d => _ => d)
    case EAnn{c,_}: ca6(a,c)
    case ENum{_}: True{}
    case EFlt{_}: True{}
    case EChr{_}: True{}
    case EStr{_}: True{}
    case EUnit{}: True{}
    case _: False{}
def cb7(e: Expr) -> U32:
  match e:
    case EVar{s}: U32.add(s,1)
    case EAnn{v,_}: cb7(v)
    case _: 0
def cdx(a: List<&2,Pat>) -> Bool:
  match a:
    case Con{PVar{_,d},Nil{}}: d
    case Con{PVar{_,d},t}: Bool.and(d,cdx(t))
    case _: False{}
def cc2(d: List<&2,Pat>,e: List<&2,U32>) -> List<&2,KC>:
  match d e:
    case Con{PWild{},b} Con{+s,c}:
      +a = cc2(b,c)
      Bool.pick(List<&2,KC>,U32.is_zero(s),a,Con{KC{U32.sub(s,1),False{},False{},False{},False{},
        MA{}},a})
    case Con{_,b} Con{_,c}: cc2(b,c)
    case _ _: Nil{}
def ccs(e: List<&2,Pat>,f: List<&2,U32>,g: List<&2,KA>) -> List<&2,KC>:
  match e f g:
    case Con{PCtr{_,h},b} Con{+s,c} Con{i,d}:
      +a = ccs(b,c,d)
      j = Bool.and(cdx(h),Bool.not(U32.is_zero(s)))
      Bool.pick(List<&2,KC>,j,Con{KC{U32.sub(s,1),True{},False{},False{},False{},i},a},a)
    case Con{_,b} Con{_,c} Con{_,d}: ccs(b,c,d)
    case _ _ _: Nil{}
def cbe(l: Nat,+g: KB,+a: String,q: List<&2,KN>,d: List<&2,KC>) -> KT:
  match l q:
    case 0n _: MAC{b5k_list_rev(KC,d)}
    case _ Nil{}: MAC{b5k_list_rev(KC,d)}
    case 1n+f Con{KN{PVar{j,n},c,r},b}:
      cbe(f,g,a,b,Con{KC{j,Bool.or(n,c),False{},False{},False{},r},d})
    case 1n+f Con{KN{PCtr{j,+e},c,+i},b}:
      +h = cbh(g,j)
      z = ccj(e,cep(True{},h),ccr(h,i),c)
      Bool.pick(KT,cfv(h,b5k_list_len(Pat,e),i),cbe(f,g,a,b5k_list_app(KN,z,b),d),
        MAE{"check: " ++ a ++ ": constructor does not belong to goal or field count differs"})
    case 1n+f Con{KN{PPair{o,p},+c,i},b}:
      +m = ceo(i)
      cbe(f,g,a,Con{KN{o,c,chk_hd(KA,m,MA{})},Con{KN{p,c,chk_hd(KA,ceq(KA,m),MA{})},b}},d)
    case 1n+f Con{KN{PList{k},c,_},b}: cbe(f,g,a,b5k_list_app(KN,ccj(k,Nil{},Nil{},c),b),d)
    case 1n+f Con{KN{_,_,_},b}: cbe(f,g,a,b,d)
def ca4(+d: KB,e: Expr) -> KA:
  KB{c,a,_,_,_,b,_} = d
  cb2(c,a,ce8(b,e))
def cge(f: KH,+b: U32,c: KB,d: U32) -> Bool:
  KH{e,a,_,r,_,_,_,_,_,_} = f
  Bool.pick(Bool,Bool.or(U32.is_gt(b,U32.add(a,r)),
    Bool.and(U32.is_zero(b),Bool.not(U32.is_zero(e)))),
    Bool.not(Bool.and(U32.is_eq(b,2),String.eq(caq(c,d),"String.append"))),False{})
def cgr(h: KQ,+c: KB,b: String,+d: U32,+a: U32,md: Maybe<&2,KH>) -> String:
  match h:
    case MT{}:
      g = chk_maybe(KH,Bool,md,Bool.and(U32.is_gt(a,1),Bool.and(U32.is_zero(ccq(caq(c,d),a)),
        U32.is_gt(ccq(caq(c,d),1),0))),i => cge(i,a,c,d))
      Bool.pick(String,g,"check: " ++ b ++ ": call arity mismatch for " ++ caq(c,d),"")
    case _: ""
def cb4(n: Nat,d: KA,b: List<&2,KA>,c: List<&2,Bool>) -> KF:
  match n d:
    case 0n r: KF{b5k_list_rev(KA,b),b5k_list_rev(Bool,c),r}
    case 1n+p MK{_,e,a,r}: cb4(p,r,Con{a,b},Con{e,c})
    case _ _: KF{Nil{},Nil{},MA{}}
def chn(h: Maybe<&2,KH>,d: SymTab,i: U32,+b: U32,+m: U32) -> KF:
  match h:
    case None{}: cea(symtab_name(d,i),b)
    case Some{KH{+f,+a,_,_,_,_,+e,+j,+c,+g}}:
      Bool.pick(KF,Bool.and(U32.is_eq(b,2),String.eq(symtab_name(d,i),"String.append")),
        KF{[cab("String"),cab("String")],Nil{},cab("String")},
        Bool.pick(KF,U32.is_eq(b,a),KF{e,c,g},Bool.pick(KF,Bool.and(U32.is_eq(b,f),U32.is_zero(m)),
        KF{j,Nil{},g},chk_if(KF,U32.is_gt(b,a),_ => cfu(KF,
        cb4(U32.to_nat(U32.sub(b,a)),g,Nil{},Nil{}),k => l => n =>
        KF{b5k_list_app(KA,e,k),b5k_list_app(Bool,c,l),n}),_ =>
        Bool.pick(KF,Bool.and(U32.is_gt(b,0),U32.is_lt(b,a)),
        KF{Nil{},c,MK{False{},chk_nth(Bool,U32.to_nat(b),c,False{}),MA{},MA{}}},
        KF{Nil{},Nil{},MA{}})))))
def cdd(h: KQ,g: KB,+c: U32,b: U32,i: U32) -> KF:
  match h g:
    case MT{} KB{e,_,_,f,_,_,_}: chn(ct_get(KH,f,c),e,c,b,i)
    case M6{_,_,_,MK{d,j,a,r}} _: cb4(U32.to_nat(b),MK{d,j,a,r},Nil{},Nil{})
    case _ _: KF{Nil{},Nil{},MA{}}
def cfg(+c: KB,d: List<&2,KC>,e: Expr,a: U32,g: U32) -> KF:
  match e:
    case EVar{+b}: cdd(cao(d,b),c,b,a,g)
    case ERef{+b}: cdd(cao(d,b),c,b,a,g)
    case EAnn{_,f}: cb4(U32.to_nat(a),ca4(c,f),Nil{},Nil{})
    case _: KF{Nil{},Nil{},MA{}}
def caz(e: Expr) -> Bool:
  match e:
    case EOp{+c,a,b}: Bool.or(U32.is_ge(c,20),Bool.and(Bool.or(U32.is_eq(c,B5K_OP_AND()),
      U32.is_eq(c,B5K_OP_OR())),Bool.or(caz(a),caz(b))))
    case _: False{}
def cc4(e: Expr,c: KA) -> KA:
  match e:
    case EOp{+f,a,b}:
      d = Bool.and(Bool.or(U32.is_eq(f,B5K_OP_AND()),U32.is_eq(f,B5K_OP_OR())),
        Bool.or(caz(a),caz(b)))
      Bool.pick(KA,U32.is_ge(f,22),cab("Bool"),Bool.pick(KA,U32.is_ge(f,20),MA{},
        Bool.pick(KA,d,cab("Bool"),c)))
    case _: c
def cdo(e: Bool,d: U32,f: KB,+a: Expr,+b: Expr,+c: Expr) -> Maybe<&2,KF>:
  match e d:
    case False{} _: None{}
    case True{} 0: Some{KF{[MM{},cab("Empty")],[True{},False{}],ca4(f,a)}}
    case True{} 1: Some{KF{[MM{},MA{},MA{},MO{a,b,MA{},False{}}],[True{},True{},True{},False{}],
      MO{b,a,MA{},False{}}}}
    case True{} _: Some{KF{[MM{},MA{},MA{},MA{},MO{a,b,MA{},False{}},MO{b,c,MA{},False{}}],
      [True{},True{},True{},True{},False{},False{}],MO{a,c,MA{},False{}}}}
def cd9(+d: KB,g: Expr,f: List<&2,Expr>) -> Maybe<&2,KF>:
  match g f:
    case EVar{e} Con{t,Con{_,Nil{}}}: cdo(String.eq(caq(d,e),"Empty.absurd"),0,d,t,EUnit{},EUnit{})
    case EVar{e} Con{_,Con{a,Con{b,Con{_,Nil{}}}}}:
      cdo(String.eq(caq(d,e),"Equal.sym"),1,d,a,b,EUnit{})
    case EVar{e} Con{_,Con{a,Con{b,Con{c,Con{_,Con{_,Nil{}}}}}}}:
      cdo(String.eq(caq(d,e),"Equal.trans"),2,d,a,b,c)
    case _ _: None{}
def cex(m: Maybe<&2,KE>) -> String:
  match m:
    case None{}: ""
    case Some{KE{a,_,_,_,_}}: a
def cbm(+a: KB,+d: List<&2,KC>,e: Expr) -> KA:
  match e:
    case EFlt{_}: cab("F32")
    case EChr{_}: cab("Char")
    case EStr{_}: cab("String")
    case EUnit{}: cab("Unit")
    case EPair{_,_}: cab("Sigma")
    case EList{_}: cab("List")
    case EArrNew{_}: cab("Array")
    case EVar{c}: ceh(KA,cao(d,c),MA{},_ => t => t)
    case ECtr{c,_}:
      +j = cex(cbh(a,c))
      Bool.pick(KA,String.is_empty(j),MA{},cab(j))
    case EAnn{g,h}: cc4(g,ca4(a,h))
    case EOp{k,_,_}: Bool.pick(KA,U32.is_ge(k,20),cab("Bool"),MA{})
    case EApp{+f,+b}:
      cfu(KA,Maybe.default(&2,KF,cd9(a,f,b),cfg(a,d,f,b5k_list_len(Expr,b),0)),_ => _ => i => i)
    case _: MA{}
def cgw(+k: KB,+a: U32,+b: String,+c: U32,md: Maybe<&2,KH>) -> Bool:
  KB{f,_,_,_,h,e,_} = k
  i = Bool.and(U32.is_gt(a,0),U32.is_gt(cc8(0,md),a))
  Bool.and(i,Bool.and(Bool.not(String.contains(b,".")),
    chk_maybe(LawDef,Bool,ct_get(LawDef,h,c),True{},_ =>
    chk_maybe(U32,Bool,symtab_lookup(f,b),True{},m => Bool.not(chk_maybe(Def,Bool,ct_get(Def,e,c),
    False{},d => cf7(Bool,d,_ => _ => _ => j => l => _ =>
    Bool.and(Bool.not(l),ca9(~U32,~(n => s => U32.is_eq(s,n)),1,128n,m,[j])))))))))
def cfo(d: SymTab,f: U32,h: Maybe<&2,KH>) -> KA:
  match h:
    case Some{KH{_,a,_,_,_,_,Con{i,Nil{}},_,+b,c}}:
      +e = chk_nth(Bool,0n,b,False{})
      Bool.pick(KA,U32.is_eq(a,1),MK{False{},e,i,c},MK{False{},e,MA{},MA{}})
    case Some{KH{_,a,_,_,_,_,_,_,+b,c}}:
      Bool.pick(KA,U32.is_gt(a,0),MK{False{},chk_nth(Bool,0n,b,False{}),MA{},MA{}},c)
    case None{}: cfu(KA,cea(symtab_name(d,f),1),+g => _ => c =>
      Bool.pick(KA,U32.is_eq(b5k_list_len(KA,g),1),MK{False{},False{},chk_hd(KA,g,MA{}),c},MA{}))
def cb8(+a: SymTab,b: List<&2,Param>) -> Bool:
  match b:
    case Nil{}: False{}
    case Con{Param{_,None{},_,_},_}: True{}
    case Con{Param{_,Some{EVar{s}},_,_},t}: Bool.or(String.eq(symtab_name(a,s),"Quant"),cb8(a,t))
    case Con{_,t}: cb8(a,t)
def ccf(+b: SymTab,c: List<&2,TypeDef>,a: Bool,e: U32,f: String) -> Bool:
  chk_maybe(TypeDef,Bool,b5k_chk_find_tdef(b,c,a,e,f),False{},g =>
    cc7(Bool,g,_ => h => d => _ => Bool.and(Bool.not(d),Bool.not(cb8(b,h)))))
def cgg(f: KA,+h: KB,+a: String,+c: U32) -> String:
  match f h:
    case MA{} _: ""
    case M1{_} _: ""
    case MM{} KB{b,_,_,_,_,_,_}:
      d = b5k_chk_str_match(False{},["List","Maybe","Either","Result","Array","Map","Sigma","Pair",
        "Poll","Chan"],symtab_name(b,c))
      cai(d,a,": bare parametric datatype requires '<...>'")
    case MH{+g,as} KB{+b,_,_,_,_,_,e}:
      Bool.pick(String,b5k_chk_is_universe(symtab_name(b,c)),cbi(a,MM{},MH{g,as}),
        Bool.pick(String,String.eq(g,"#Data"),cai(ccf(b,e,True{},c,""),a,
        ": Type-kinded datatype does not fit Data: " ++ symtab_name(b,c)),""))
    case g KB{b,_,_,_,_,_,_}:
      Bool.pick(String,b5k_chk_is_universe(symtab_name(b,c)),cbi(a,MM{},g),"")
def cg5(c: Bool,d: KB,a: String,e: U32,b: Bool) -> KK:
  match c:
    case True{}: MF{Nil{}}
    case False{}: ME{"check: " ++ a ++ Bool.pick(String,b,": unbound reference: ",
      ": unbound variable: ") ++ caq(d,e)}
def ces(p: KQ,+b: KB,+e: U32,+a: String,+c: KA,+d: U32,+f: Bool) -> KK:
  match p:
    case M6{m,q,_,+i}:
      +n = caf(i)
      Bool.pick(KK,Bool.and(q,Bool.and(Bool.not(U32.is_eq(caf(c),2)),Bool.not(u32_eq3(n,2,3,9)))),
        ME{"check: " ++ a ++ ": erased variable used in live position"},
        cbk(b,a,i,c,MF{Bool.pick(List<&2,U32>,m,Nil{},Con{d,Nil{}})}))
    case MT{}:
      KB{j,_,_,k,_,_,_} = b
      +md = ct_get(KH,k,d)
      +h = cgg(c,b,a,d)
      +l = cg5(Bool.or(b5k_chk_is_some(KH,md),cbx(b,d)),b,a,d,f)
      g = Bool.pick(KK,U32.is_eq(caf(c),1),l,cbk(b,a,cfo(j,d,md),c,l))
      Bool.pick(KK,Bool.not(String.is_empty(h)),ME{h},Bool.pick(KK,cgw(b,e,a,d,md),
        ME{"check: " ++ a ++ ": forward reference to later def: " ++ caq(b,d)},g))
def cav(b: Bool,a: String,f: KK,g: KK) -> KK:
  match b f g:
    case _ ME{c} _: ME{c}
    case _ MF{_} ME{c}: ME{c}
    case True{} MF{e} MF{+d}: MF{ceu(e,d,d)}
    case False{} MF{e} MF{d}: cfc(a,e,d)
def cdg(+b: List<&2,KC>,r: KK) -> KK:
  match r:
    case ME{a}: ME{a}
    case MF{u}: MF{cev(b,u,Nil{})}
def cba(b: Bool,r: KK) -> KK:
  match b r:
    case True{} MF{_}: MF{Nil{}}
    case _ a: a
def ccv(b: KB,h: U32,c: Expr) -> Bool:
  KB{_,_,_,_,_,a,_} = b
  match c:
    case EVar{_}: cc5(False{},ct_get(Def,a,h))
    case _: False{}
def cg9(+i: KB,b: Bool,j: Bool,k: KA,+a: String,+c: String,+d: Bool) -> KK:
  KB{l,_,f,_,_,_,_} = i
  match b k:
    case True{} _: ME{"check: " ++ a ++ ": shadowed " ++ c ++ " lacks literal constructor"}
    case False{} MA{}: MF{Nil{}}
    case False{} M1{_}: MF{Nil{}}
    case False{} MAD{_,_,_}: MF{Nil{}}
    case False{} MZ{}: MF{Nil{}}
    case False{} M4{h,m}: Bool.pick(KK,Bool.and(j,ccv(i,h,m)),
      ME{"check: " ++ a ++ ": literal does not match stuck type family"},MF{Nil{}})
    case False{} MM{}: MF{Nil{}}
    case False{} MH{+g,_}:
      +n = cex(chk_maybe(U32,Maybe<&2,KE>,symtab_lookup(l,"U32"),None{},o => ct_get(KE,f,o)))
      e = Bool.and(Bool.not(String.is_empty(n)),String.eq(n,g))
      p = Bool.or(String.eq(g,c),Bool.and(d,Bool.or(String.eq(g,"Quant"),e)))
      Bool.pick(KK,Bool.not(p),ME{"check: " ++ a ++ ": literal type mismatch (" ++ c ++ ")"},
        MF{Nil{}})
    case False{} _: ME{"check: " ++ a ++ ": literal type mismatch (" ++ c ++ ")"}
def cga(a: KA) -> Bool:
  match a:
    case MH{+g,_}: Bool.or(String.eq(g,"Sigma"),Bool.or(String.eq(g,"Pair"),
      Bool.or(String.eq(g,"Tuple"),String.ends_with(g,".Tuple"))))
    case MO{_,_,_,_}: False{}
    case _: True{}
def cgp(b: KA) -> KA:
  match b:
    case MH{+h,+a}: Bool.pick(KA,String.eq(h,"IO"),chk_nth(KA,0n,a,MA{}),
      Bool.pick(KA,String.eq(h,"Maybe"),chk_nth(KA,1n,a,MA{}),
      Bool.pick(KA,String.eq(h,"Result"),chk_nth(KA,3n,a,MA{}),MA{})))
    case _: MA{}
def cg6(+f: KB,d: U32,e: Bool,c: String,i: KA) -> KK:
  match i:
    case MO{a,b,_,k}: Bool.pick(KK,cas(f,d,Bool.or(k,e),a,b),
      ME{"check: " ++ c ++ ": reflexivity mismatch"},MF{Nil{}})
    case M4{h,j}: Bool.pick(KK,ccv(f,h,j),ME{"check: " ++ c ++
      ": cannot check refl against stuck type family"},MF{Nil{}})
    case MH{+g,_}: Bool.pick(KK,String.eq(g,"Equal"),MF{Nil{}},ME{cbi(c,cab("Equal"),MH{g,Nil{}})})
    case MK{_,_,_,_}: ME{cbi(c,cab("Equal"),MK{False{},False{},MA{},MA{}})}
    case _: MF{Nil{}}
def chm(a: KA) -> Bool:
  match a:
    case MM{}: True{}
    case MK{d,_,_,r}: Bool.or(d,U32.is_eq(caf(r),2))
    case _: False{}
def chi(a: KA) -> KA:
  match a:
    case MM{}: MM{}
    case MK{_,_,_,r}: r
    case _: MA{}
def cdk(+a: SymTab,e: Expr) -> Bool:
  match e:
    case EVar{+b}:
      Bool.or(b5k_chk_is_universe(symtab_name(a,b)),String.eq(symtab_name(a,b),"Empty"))
    case EApp{EVar{b},_}: b5k_chk_is_universe(symtab_name(a,b))
    case EAnn{v,_}: caz(v)
    case EEq{_,_}: True{}
    case EAll{_,c}: cdk(a,c)
    case _: False{}
type KJ is Data:
  KJ{vsym: U32,psym: U32}
type KI is Data:
  KI{fn_sym: U32,cur_idx: U32,params: List<&2,U32>,sub: List<&2,KJ>,sub2: List<&2,KJ>,lit_max: U32,
    after_let: Bool,in_match: Bool,banned: List<&2,U32>,lit_bad: U32}
def cej(d: U32,l: KI) -> KI:
  match d l:
    case 0 KI{i,_,b,c,a,e,j,f,g,h}: KI{i,0,b,c,a,e,j,f,g,h}
    case 1 KI{_,k,b,c,a,e,j,f,g,h}: KI{0,k,b,c,a,e,j,f,g,h}
    case _ KI{i,k,b,c,a,e,_,f,g,h}: KI{i,k,b,c,a,e,False{},f,g,h}
def cbb(a: U32,b: KI) -> U32:
  match a b:
    case 0 KI{c,_,_,_,_,_,_,_,_,_}: c
    case 1 KI{_,d,_,_,_,_,_,_,_,_}: d
    case 2 KI{_,_,_,_,_,_,_,_,_,e}: e
    case 3 KI{_,_,_,_,_,_,f,_,_,_}: Bool.to_u32(f)
    case _ KI{_,_,_,_,_,_,_,g,_,_}: Bool.to_u32(g)
def cd5(b: List<&2,KJ>,+p: U32,+a: List<&2,U32>) -> List<&2,U32>:
  match b:
    case Nil{}: a
    case Con{KJ{v,s},t}:
      cd5(t,p,Bool.pick(List<&2,U32>,Bool.or(U32.is_zero(p),U32.is_eq(s,p)),Con{v,a},a))
def ccu(a: List<&2,KJ>,+v: U32) -> U32:
  match a:
    case Nil{}: 0
    case Con{KJ{b,c},t}: u32_sel(U32.is_eq(b,v),c,ccu(t,v))
def cat(+d: Nat,e: List<&2,Pat>,c: List<&2,U32>) -> List<&2,U32>:
  match d e:
    case 0n _: c
    case _ Nil{}: c
    case 1n+f Con{PVar{s,_},t}: cat(f,t,Con{s,c})
    case 1n+f Con{PCtr{_,g},t}: cat(f,b5k_list_app(Pat,g,t),c)
    case 1n+f Con{PPair{a,b},t}: cat(f,Con{a,Con{b,t}},c)
    case 1n+f Con{PList{h},t}: cat(f,b5k_list_app(Pat,h,t),c)
    case 1n+f Con{_,t}: cat(f,t,c)
def cax(e: Nat,g: List<&2,Pat>,c: List<&2,U32>) -> List<&2,U32>:
  match e g:
    case _ Nil{}: c
    case 0n Con{PCtr{_,f},t}: cax(0n,t,cat(U32.to_nat(512),f,c))
    case 0n Con{PPair{a,b},t}: cax(0n,t,cat(64n,[a,b],c))
    case 0n Con{PList{h},t}: cax(0n,t,cat(64n,h,c))
    case 1n++d Con{PCtr{_,f},t}: cax(1n+d,t,cax(d,f,c))
    case 1n++d Con{PPair{a,b},t}: cax(1n+d,t,cax(d,[a,b],c))
    case d Con{_,t}: cax(d,t,c)
def cac(+c: Bool,+g: Nat,+e: List<&2,U32>,+d: List<&2,U32>,j: List<&2,Expr>) -> Bool:
  match g j:
    case 0n _: False{}
    case _ Nil{}: c
    case 1n+f Con{EVar{+s},+t}:
      +h = b5k_chk_u32_mem(e,s)
      Bool.pick(Bool,c,Bool.and(h,cac(c,f,e,d,t)),Bool.or(h,cac(c,f,e,d,t)))
    case 1n++f Con{ECtr{_,+i},+t}:
      Bool.pick(Bool,c,Bool.and(cac(c,f,d,d,i),cac(c,f,e,d,t)),cac(c,f,e,d,b5k_list_app(Expr,i,t)))
    case 1n+f Con{EList{k},t}: cac(c,f,e,d,b5k_list_app(Expr,k,t))
    case 1n+f Con{EPair{a,b},t}: cac(c,f,e,d,Con{a,Con{b,t}})
    case 1n+f Con{EAnn{v,_},t}: cac(c,f,e,d,Con{v,t})
    case 1n+f Con{ENum{_},t}: cac(c,f,e,d,t)
    case 1n+f Con{_,t}: Bool.pick(Bool,c,False{},cac(c,f,e,d,t))
def cet(+a: SymTab,p: Pat,+b: U32) -> U32:
  match p:
    case PCtr{s,Con{_,Con{c,Nil{}}}}:
      u32_sel(String.eq(symtab_name(a,s),"SCon"),cet(a,c,U32.add(b,1)),b)
    case _: b
def cbs(+a: SymTab,f: List<&2,Pat>,+b: U32) -> U32:
  match f:
    case Nil{}: b
    case Con{PNum{+v},t}: cbs(a,t,u32_sel(U32.is_gt(v,b),v,b))
    case Con{PCtr{+s,g},t}:
      +e = cet(a,PCtr{s,g},0)
      +c = u32_sel(U32.is_gt(e,b),e,b)
      cbs(a,t,u32_sel(Bool.and(String.eq(symtab_name(a,s),"Succ"),U32.is_zero(c)),1,c))
    case Con{_,t}: cbs(a,t,b)
def cer(+c: List<&2,U32>,+a: List<&2,U32>,+b: U32,e: Expr) -> Bool:
  match e:
    case EVar{s}: b5k_chk_u32_mem(c,s)
    case ECtr{_,Con{+h,+t}}: Bool.and(cac(True{},32n,c,a,Con{h,t}),cac(False{},32n,a,a,Con{h,t}))
    case EOp{0,ENum{1},v}: cac(True{},32n,a,a,[v])
    case EOp{0,EAnn{ENum{1},ESet{}},v}: cac(True{},32n,a,a,[v])
    case ENum{k}: U32.is_lt(k,b)
    case EStr{s}: U32.is_lt(U32.from_nat(String.length(s)),b)
    case EAnn{v,_}: cer(c,a,b,v)
    case _: False{}
def cfr(+a: U32,c: List<&2,U32>,b: List<&2,KJ>) -> List<&2,KJ>:
  match c:
    case Nil{}: b
    case Con{v,t}: cfr(a,t,Con{KJ{v,a},b})
def cc6(+d: Bool,g: List<&2,Pat>,c: List<&2,U32>,+a: List<&2,KJ>,e: List<&2,KJ>) -> List<&2,KJ>:
  match g c:
    case Con{+p,h} Con{+s,i}:
      +b = u32_sel(U32.is_gt(s,0),ccu(a,U32.sub(s,1)),0)
      +f = u32_sel(U32.is_gt(b,0),b,s)
      cc6(d,h,i,a,cfr(f,cax(Bool.pick(Nat,Bool.and(d,U32.is_zero(b)),1n,0n),[p],Nil{}),e))
    case _ _: e
def cee(+p: U32,+a: List<&2,U32>,+b: U32,e: Expr) -> Bool:
  match e:
    case EVar{s}: U32.is_eq(s,p)
    case ENum{k}: U32.is_le(k,b)
    case EOp{0,ENum{1},EVar{x}}: b5k_chk_u32_mem(a,x)
    case EOp{0,EAnn{ENum{1},ESet{}},EVar{x}}: b5k_chk_u32_mem(a,x)
    case ECtr{_,Nil{}}: True{}
    case ECtr{_,Con{+h,+t}}: Bool.and(cac(True{},32n,a,a,Con{h,t}),cac(False{},32n,a,a,Con{h,t}))
    case EAnn{v,_}: cee(p,a,b,v)
    case _: False{}
def cf3(+d: List<&2,KJ>,+c: List<&2,KJ>,+b: U32,g: List<&2,U32>,e: List<&2,Expr>) -> Bool:
  match g e:
    case Con{+p,j} Con{+a,k}:
      +i = cd5(d,p,Nil{})
      f = Bool.or(U32.is_zero(p),cee(U32.sub(p,1),i,b,a))
      Bool.pick(Bool,cer(i,cd5(c,p,Nil{}),b,a),True{},Bool.pick(Bool,f,cf3(d,c,b,j,k),False{}))
    case _ _: False{}
def cbz(b: List<&2,Expr>) -> Bool:
  match b:
    case Nil{}: False{}
    case Con{EUnOp{1,h},t}:
      +a = cag(h)
      Bool.or(Bool.or(U32.is_eq(a,3),U32.is_ge(a,6)),cbz(t))
    case Con{_,t}: cbz(t)
def cgf(j: KI,f: Expr,+b: List<&2,Expr>,+a: String) -> String:
  KI{c,_,g,h,d,e,_,_,_,_} = j
  match f:
    case EVar{i}:
      chk_if(String,U32.is_eq(c,U32.add(i,1)),_ => Bool.pick(String,cbz(b),"check: " ++ a ++
        ": growing comptime '~' argument in recursive template",
        cai(Bool.not(cf3(h,d,e,g,b)),a,": non-decreasing self-recursion")),_ => "")
    case _: ""
def cgd(p: KP<U32,U32>,a: KJ) -> KJ:
  CP{o,n} = p
  KJ{v,+x} = a
  KJ{v,u32_sel(U32.is_eq(x,o),n,x)}
def cd8(c: List<&2,Pat>,b: List<&2,U32>,+a: List<&2,U32>) -> List<&2,U32>:
  match c b:
    case Con{PVar{g,_},e} Con{+s,f}:
      d = Bool.pick(List<&2,U32>,U32.is_gt(s,0),chk_map(~U32,~U32,~KP<U32,U32>,
        ~(p => +h => ccd(U32,U32,U32,p,o => n => u32_sel(U32.is_eq(h,o),n,h))),CP{s,U32.add(g,1)},
        a),a)
      cd8(e,f,d)
    case Con{_,e} Con{_,f}: cd8(e,f,a)
    case _ _: a
def ccw(c: List<&2,Pat>,b: List<&2,U32>,+a: List<&2,KJ>) -> List<&2,KJ>:
  match c b:
    case Con{PVar{g,_},e} Con{+s,f}:
      d = Bool.pick(List<&2,KJ>,U32.is_gt(s,0),chk_map(~KJ,~KJ,~KP<U32,U32>,~cgd,CP{s,U32.add(g,1)},
        a),a)
      ccw(e,f,d)
    case Con{_,e} Con{_,f}: ccw(e,f,a)
    case _ _: a
def chp(k: KI,+b: List<&2,Pat>,+a: List<&2,U32>,d: List<&2,KJ>,c: List<&2,KJ>,+e: U32,f: List<&2,
  U32>) -> KI:
  KI{l,m,h,i,g,+j,_,_,n,o} = k
  KI{l,m,cd8(b,a,h),b5k_list_app(KJ,d,ccw(b,a,i)),b5k_list_app(KJ,c,ccw(b,a,g)),
    u32_sel(U32.is_gt(e,j),e,j),False{},True{},b5k_list_app(U32,f,n),o}
def cf0(v: KI,m: Pat,+q: Expr) -> KI:
  KI{+g,+i,+c,+b,+a,+j,+r,+t,+k,+l} = v
  match m:
    case PVar{+s,_}:
      +d = cb7(q)
      +u = u32_sel(U32.is_gt(d,0),ccu(b,U32.sub(d,1)),0)
      +e = u32_sel(U32.is_gt(d,0),ccu(a,U32.sub(d,1)),0)
      f = Bool.pick(List<&2,U32>,U32.is_gt(d,0),chk_map(~U32,~U32,~KP<U32,U32>,
        ~(p => +h => ccd(U32,U32,U32,p,o => n => u32_sel(U32.is_eq(h,o),n,h))),CP{d,U32.add(s,1)},
        c),c)
      KI{g,i,f,Bool.pick(List<&2,KJ>,U32.is_gt(u,0),Con{KJ{s,u},b},b),
        Bool.pick(List<&2,KJ>,U32.is_gt(e,0),Con{KJ{s,e},a},a),j,True{},t,k,l}
    case PPair{_,_}: KI{g,i,c,b,a,j,r,True{},k,l}
    case PCtr{_,_}: KI{g,i,c,b,a,j,r,True{},k,l}
    case _: KI{g,i,c,b,a,j,r,t,k,l}
def cgx(a: Expr,b: Expr) -> Bool:
  match a b:
    case EHole{} EVar{_}: True{}
    case _ _: False{}
def cgi(a: List<&2,Pat>,b: List<&2,Case>) -> Bool:
  match a b:
    case Con{PWild{},Nil{}} Con{Case{Con{PWild{},Nil{}},_},Nil{}}: True{}
    case _ _: False{}
def b5k_chk_un_elist(e: Expr) -> List<&2,Expr>:
  match e:
    case EList{a}: a
    case _: Nil{}
def cad(+g: Nat,+c: U32,+d: Expr,e: Expr) -> Expr:
  match g e:
    case 0n x: x
    case _ EVar{+s}: Bool.pick(Expr,U32.is_eq(s,c),d,EVar{s})
    case 1n++f EApp{j,i}: EApp{cad(f,c,d,j),b5k_chk_un_elist(cad(f,c,d,EList{i}))}
    case 1n+f ECtr{s,k}: ECtr{s,b5k_chk_un_elist(cad(f,c,d,EList{k}))}
    case 1n++f EList{Con{h,t}}: EList{Con{cad(f,c,d,h),b5k_chk_un_elist(cad(f,c,d,EList{t}))}}
    case 1n++f EOp{l,a,b}: EOp{l,cad(f,c,d,a),cad(f,c,d,b)}
    case 1n+f EAnn{v,m}: EAnn{cad(f,c,d,v),m}
    case 1n++f EPair{a,b}: EPair{cad(f,c,d,a),cad(f,c,d,b)}
    case _ x: x
def cdf(+c: List<&2,Param>,b: List<&2,Expr>,e: Expr) -> Expr:
  match c b:
    case Con{Param{s,_,_,_},d} Con{a,f}: cdf(d,f,cad(64n,s,a,e))
    case _ _: e
def cck(+a: Nat,b: Pat) -> Maybe<&2,Expr>:
  match a b:
    case 0n _: None{}
    case _ PVar{s,_}: Some{EVar{s}}
    case _ PNum{k}: Some{ENum{k}}
    case _ PCtr{s,Nil{}}: Some{ECtr{s,Nil{}}}
    case 1n+f PCtr{s,Con{c,Nil{}}}:
      chk_maybe(Expr,Maybe<&2,Expr>,cck(f,c),None{},d => Some{ECtr{s,[d]}})
    case 1n++f PCtr{s,Con{c,Con{e,Nil{}}}}: chk_maybe(Expr,Maybe<&2,Expr>,cck(f,c),None{},d =>
      chk_maybe(Expr,Maybe<&2,Expr>,cck(f,e),None{},g => Some{ECtr{s,[d,g]}}))
    case _ _: None{}
def cgo(i: Maybe<&2,Expr>,+c: KA,+e: U32) -> KA:
  match i c:
    case Some{+d} MO{a,b,f,_}: MO{cad(16n,e,d,a),cad(16n,e,d,b),f,True{}}
    case Some{d} M4{h,EVar{+v}}: Bool.pick(KA,U32.is_eq(v,e),M4{h,d},M4{h,EVar{v}})
    case _ g: g
def cg8(+a: KA,c: List<&2,Pat>,b: List<&2,U32>) -> KA:
  match c b:
    case Con{+p,Nil{}} Con{+s,Nil{}}:
      d = Bool.and(U32.is_gt(s,0),Bool.not(p_pat_is_name(p)))
      Bool.pick(KA,d,cgo(cck(4n,p),a,U32.sub(s,1)),a)
    case _ _: a
def cbv(a: SymTab,+e: Expr) -> Bool:
  Bool.and(U32.is_eq(cag(e),2),String.eq(symtab_name(a,U32.sub(chk_expr_sym1(e),1)),"_"))
def cgy(+b: KB,j: KA,i: Expr) -> Bool:
  KB{a,_,_,_,_,_,_} = b
  match j i:
    case MH{h,_} _: Bool.not(String.eq(h,"Equal"))
    case MO{_,_,d,_} EAnn{EOp{20,e,f},g}:
      Bool.and(Bool.or(cbv(a,e),cbv(a,f)),Bool.not(cfq(b,ca4(b,g),d)))
    case _ _: False{}
def cg0(+b: KB,c: List<&2,KC>,e: Expr,d: Expr) -> Bool:
  match e:
    case ENum{_}: True{}
    case ECtr{_,_}: True{}
    case a: cgy(b,cbm(b,c,a),d)
def cbl(a: SymTab,c: Expr,+e: Expr) -> Expr:
  chk_maybe(U32,Expr,symtab_lookup(a,"_"),e,b => cad(64n,b,c,e))
def cgc(+a: SymTab,j: Maybe<&2,Def>,k: Maybe<&2,LawDef>,e: List<&2,Expr>,f: Expr,g: Expr,
  b: Bool) -> KA:
  match j k:
    case Some{Def{_,h,_,_,_,_}} Some{LawDef{_,i,EAnn{EOp{20,c,_},_}}}:
      +d = cdf(cbu(h,i),e,c)
      MO{cbl(a,d,f),cbl(a,d,g),MA{},b}
    case Some{Def{_,h,Some{EAnn{EOp{20,c,_},_}},_,_,_}} _:
      +d = cdf(h,e,c)
      MO{cbl(a,d,f),cbl(a,d,g),MA{},b}
    case _ _: MZ{}
def cf1(i: KB,k: Expr,j: Expr) -> KA:
  KB{+a,_,_,_,g,d,_} = i
  match k j:
    case EApp{EVar{+f},h} EAnn{EOp{20,+b,+c},_}:
      cgc(a,ct_get(Def,d,f),ct_get(LawDef,g,f),h,b,c,Bool.or(cbv(a,b),cbv(a,c)))
    case _ _: MZ{}
def cd4(c: KQ,a: Bool) -> Bool:
  match c:
    case M6{_,d,b,_}: Bool.or(b,Bool.and(d,Bool.not(a)))
    case MT{}: False{}
def ccc(b: List<&2,KC>,a: Bool,e: Expr) -> Bool:
  match e:
    case EVar{s}: cd4(cao(b,s),a)
    case EAnn{v,_}: ccc(b,a,v)
    case _: True{}
def cdi(+b: List<&2,KC>,+a: Bool,c: List<&2,Expr>,d: List<&2,KA>) -> Bool:
  match c d:
    case Nil{} _: False{}
    case Con{_,_} Con{MK{_,_,_,_},_}: True{}
    case Con{e,f} Con{_,g}: Bool.or(ccc(b,a,e),cdi(b,a,f,g))
    case Con{e,f} Nil{}: Bool.or(ccc(b,a,e),cdi(b,a,f,Nil{}))
def ca8(a: List<&2,KC>) -> Bool:
  match a:
    case Nil{}: False{}
    case Con{KC{_,_,d,_,_,e},t}:
      +c = caf(e)
      Bool.or(Bool.and(Bool.not(d),Bool.or(U32.is_zero(c),U32.is_eq(c,8))),ca8(t))
def cf4(a: SymTab,p: Pat) -> String:
  match p:
    case PCtr{s,_}: symtab_name(a,s)
    case PNum{0}: "Zero"
    case PNum{_}: "Succ"
    case PList{Nil{}}: "Nil"
    case PList{Con{_,_}}: "Con"
    case PPair{_,_}: "Tuple"
    case _: ""
def cdl(c: List<&2,KD>,+b: String) -> List<&2,String>:
  match c:
    case Nil{}: Nil{}
    case Con{KD{d,e,_},t}:
      +a = cdl(t,b)
      Bool.pick(List<&2,String>,String.eq(e,b),Con{d,a},a)
def cby_bi(+a: String) -> Maybe<&2,List<&2,String>>:
  Bool.pick(Maybe<&2,List<&2,String>>,String.eq(a,"Bool"),Some{["False","True"]},
    Bool.pick(Maybe<&2,List<&2,String>>,String.eq(a,"List"),Some{["Nil","Con"]},
    Bool.pick(Maybe<&2,List<&2,String>>,String.eq(a,"Maybe"),Some{["None","Some"]},
    Bool.pick(Maybe<&2,List<&2,String>>,String.eq(a,"Nat"),Some{["Zero","Succ"]},
    Bool.pick(Maybe<&2,List<&2,String>>,String.eq(a,"String"),Some{["SNil","SCon"]},
    Bool.pick(Maybe<&2,List<&2,String>>,String.eq(a,"Pair"),Some{["Tuple"]},
    Bool.pick(Maybe<&2,List<&2,String>>,String.eq(a,"Empty"),Some{Nil{}},
    chk_if(Maybe<&2,List<&2,String>>,True{},_ =>
      chk_if(Maybe<&2,List<&2,String>>,p_is_nil(String,cdl(cel(),a)),_ => None{},
      _ => Some{cdl(cel(),a)}),_ => None{}))))))))
def cby(e: KB,+a: String) -> Maybe<&2,List<&2,String>>:
  KB{+b,+ty,_,_,_,_,d} = e
  chk_maybe(U32,Maybe<&2,List<&2,String>>,symtab_lookup(b,a),cby_bi(a),+sym =>
    Bool.pick(Maybe<&2,List<&2,String>>,U32.is_eq(Maybe.default(&2,U32,ct_get(U32,ty,sym),0),2),
    chk_maybe(TypeDef,Maybe<&2,List<&2,String>>,b5k_chk_find_tdef(b,d,True{},sym,""),cby_bi(a),
    i => Some{chk_map(~CtorDef,~String,~SymTab,~(j => c => symtab_name(j,chk_cd_sym(c))),b,
    chk_td_cs(i))}),cby_bi(a)))
def cg7(a: KB,p: Pat) -> String:
  match p:
    case PCtr{s,_}: cex(cbh(a,s))
    case PList{_}: "List"
    case _: ""
def cgj(a: Maybe<&2,KE>) -> U32:
  match a:
    case Some{KE{_,b,_,_,_}}: b
    case None{}: 0
def cgn(p: Pat) -> List<&2,Pat>:
  match p:
    case PCtr{_,c}: c
    case PNum{0}: Nil{}
    case PNum{k}: [PNum{U32.sub(k,1)}]
    case PList{Con{h,t}}: [h,PList{t}]
    case PPair{a,b}: [a,b]
    case _: Nil{}
def cde(+b: SymTab,+a: String,+g: U32,e: List<&2,List<&2,Pat>>) -> List<&2,List<&2,Pat>>:
  match e:
    case Nil{}: Nil{}
    case Con{Con{+h,+i},c}:
      +d = cde(b,a,g,c)
      +f = cf4(b,h)
      j = Bool.or(String.eq(f,a),Bool.or(Bool.and(Bool.not(String.is_empty(f)),
        String.ends_with(a,"." ++ f)),Bool.and(Bool.not(String.is_empty(a)),
        String.ends_with(f,"." ++ a))))
      Bool.pick(List<&2,List<&2,Pat>>,p_pat_is_name(h),
        Con{b5k_list_app(Pat,cg1(Pat,U32.to_nat(g),PWild{}),i),d},
        Bool.pick(List<&2,List<&2,Pat>>,j,Con{b5k_list_app(Pat,cgn(h),i),d},d))
    case Con{Nil{},c}: cde(b,a,g,c)
def cb1(c: List<&2,List<&2,Pat>>) -> List<&2,List<&2,Pat>>:
  match c:
    case Nil{}: Nil{}
    case Con{Con{d,e},a}:
      +b = cb1(a)
      Bool.pick(List<&2,List<&2,Pat>>,p_pat_is_name(d),Con{e,b},b)
    case Con{Nil{},a}: cb1(a)
def cdc(+a: KB,b: List<&2,List<&2,Pat>>,d: String) -> String:
  match b d:
    case Nil{} SNil{}: ""
    case _ SCon{c,t}: SCon{c,t}
    case Con{r,t} SNil{}: cdc(a,t,cg7(a,chk_hd(Pat,r,PWild{})))
def cgz(+b: KB,c: KA,a: List<&2,List<&2,Pat>>) -> String:
  match c:
    case MH{h,_}: h
    case _: cdc(b,a,"")
type KX is Data:
  M2{stys: List<&2,KA>,rows: List<&2,List<&2,Pat>>}
  MAB{has_w: Bool,has_c: Bool,ty0: KA,rtys: List<&2,KA>,rows: List<&2,List<&2,Pat>>}
  MAI{m: Maybe<&2,List<&2,String>>,ty0: KA,rtys: List<&2,KA>,rows: List<&2,List<&2,Pat>>}
  M7{cns: List<&2,String>,ty0: KA,rest_tys: List<&2,KA>,rows: List<&2,List<&2,Pat>>}
def cbj(+j: Nat,+c: KB,w: KX) -> Bool:
  match j c w:
    case 0n _ _: True{}
    case 1n+_ _ M2{Nil{},Nil{}}: False{}
    case 1n+_ _ M2{Con{MH{h,_},_},Nil{}}:
      chk_maybe(List<&2,String>,Bool,cby(c,h),False{},t => p_is_nil(String,t))
    case 1n+_ _ M2{_,Nil{}}: False{}
    case 1n+_ _ M2{Nil{},Con{_,_}}: True{}
    case 1n+f _ M2{Con{d,b},+a}:
      hw = chk_any(~List<&2,Pat>,~Unit,~(_ => r => chk_all(~Pat,~Unit,~(_ => p => p_pat_is_name(p)),
        Unit{},r)),Unit{},a)
      u = chk_any(~List<&2,Pat>,~Unit,~(_ => r => Bool.not(p_pat_is_name(chk_hd(Pat,r,PWild{})))),
        Unit{},a)
      cbj(f,c,MAB{hw,u,d,b,a})
    case 1n+_ _ MAB{True{},_,_,_,_}: True{}
    case 1n+f _ MAB{False{},False{},_,b,a}: cbj(f,c,M2{b,cb1(a)})
    case 1n+f _ MAB{False{},True{},+d,b,+a}:
      +o = cgz(c,d,a)
      cbj(f,c,MAI{Bool.pick(Maybe<&2,List<&2,String>>,String.is_empty(o),None{},cby(c,o)),d,b,a})
    case 1n+_ _ MAI{None{},_,_,_}: True{}
    case 1n+f _ MAI{Some{l},d,b,a}: cbj(f,c,M7{l,d,b,a})
    case 1n+_ _ M7{Nil{},_,_,_}: True{}
    case 1n+f KB{+e,_,i,_,_,_,_} M7{Con{+q,v},+d,+b,+a}:
      +s = chk_maybe(U32,Maybe<&2,KE>,symtab_lookup(e,q),None{},x => ct_get(KE,i,x))
      +n = cgj(s)
      +g = ccr(s,d)
      k = Bool.pick(List<&2,KA>,U32.is_eq(b5k_list_len(KA,g),n),g,cg1(KA,U32.to_nat(n),MA{}))
      Bool.and(cbj(f,c,M2{b5k_list_app(KA,k,b),cde(e,q,n,a)}),cbj(f,c,M7{v,d,b,a}))
def cct(b: List<&2,Pat>,+a: List<&2,U32>) -> List<&2,U32>:
  match b:
    case Nil{}: a
    case Con{PVar{s,_},+t}:
      nn = chk_any(~Pat,~Unit,~(_ => p => Bool.not(p_pat_is_name(p))),Unit{},t)
      cct(t,Bool.pick(List<&2,U32>,nn,Con{s,a},a))
    case Con{_,t}: cct(t,a)
def cca(b: List<&2,Expr>,+a: Bool) -> Bool:
  match b:
    case Nil{}: False{}
    case Con{EUnOp{1,_},t}: Bool.or(a,cca(t,a))
    case Con{_,t}: cca(t,True{})
def ccz(a: List<&2,Expr>,+b: U32) -> U32:
  match a:
    case Con{EUnOp{1,_},t}: ccz(t,U32.add(b,1))
    case _: b
def cfn(d: KB,e: Expr,+h: U32) -> Bool:
  KB{a,_,_,b,_,_,_} = d
  match h:
    case 0: False{}
    case n:
      +f = chk_expr_sym1(e)
      +c = U32.sub(f,1)
      +g = ct_get(KH,b,c)
      i = Bool.pick(Bool,b5k_chk_is_some(KH,g),U32.is_le(n,cc8(1,g)),
        Bool.not(b5k_chk_str_match(True{},["Nat.","U32.","F32.","Bool.","Char."],symtab_name(a,c))))
      Bool.and(U32.is_gt(f,0),Bool.not(i))
def cfw(b: KB,a: List<&2,KA>) -> Bool:
  match a:
    case Nil{}: False{}
    case Con{MH{h,_},_}: chk_maybe(List<&2,String>,Bool,cby(b,h),False{},c => p_is_nil(String,c))
    case Con{MK{_,_,_,_},_}: False{}
    case _: True{}
def cfy(b: Expr) -> U32:
  match b:
    case ERef{a}: U32.add(a,1)
    case _: 0
def ccb(a: List<&2,KC>) -> Bool:
  match a:
    case Nil{}: False{}
    case Con{KC{_,_,b,_,_,c},t}: Bool.or(Bool.and(b,U32.is_eq(caf(c),2)),ccb(t))
def cgh(+d: KB,+a: List<&2,KC>,e: Pat,f: Expr,g: KA) -> Bool:
  KB{c,_,_,_,_,_,b} = d
  match e:
    case PVar{_,True{}}:
      match f g:
        case ELam{_,_} _: True{}
        case _ MK{_,_,_,_}: True{}
        case _ MH{h,_}: ccf(c,b,False{},0,h)
        case EVar{s} MA{}: Bool.and(Bool.not(ca6(a,EVar{s})),ccb(a))
        case EVar{s} M1{_}: Bool.and(Bool.not(ca6(a,EVar{s})),ccb(a))
        case _ _: False{}
    case _: False{}
def cg3(b: KB,c: Expr) -> U32:
  KB{_,_,_,a,_,_,_} = b
  +d = chk_expr_sym1(c)
  u32_sel(U32.is_zero(d),0,cc8(1,ct_get(KH,a,U32.sub(d,1))))
def cff(d: List<&2,KC>,+a: U32,+b: List<&2,U32>) -> List<&2,U32>:
  match d:
    case Nil{}: b
    case Con{KC{+s,_,_,_,_,_},c}: Bool.pick(List<&2,U32>,U32.is_eq(s,a),Con{s,b},cff(c,a,Con{s,b}))
def cdz(b: List<&2,Param>) -> Bool:
  match b:
    case Nil{}: False{}
    case Con{Param{_,_,c,a},t}: Bool.or(Bool.and(Bool.not(c),a),cdz(t))
def chf(g: U32,c: KB,e: Expr,a: List<&2,Bool>) -> List<&2,Bool>:
  match g:
    case 0: a
    case _:
      KB{_,_,_,_,_,b,_} = c
      +f = chk_expr_sym1(e)
      h = Bool.pick(Bool,U32.is_zero(f),True{},chk_maybe(Def,Bool,ct_get(Def,b,U32.sub(f,1)),True{},
        d => cdz(cha(d))))
      Con{h,ceq(Bool,a)}
def cdt(b: Bool,t: KA) -> KA:
  match b t:
    case True{} MK{_,d,a,r}: MK{True{},d,a,r}
    case _ c: c
def cbr(b: List<&2,Case>,+a: List<&2,U32>) -> Bool:
  match b:
    case Nil{}: False{}
    case Con{Case{_,EAnn{_,ERef{+s}}},t}: Bool.or(b5k_chk_u32_mem(a,s),cbr(t,Con{s,a}))
    case Con{_,t}: cbr(t,a)
def cfa(c: Case) -> U32:
  match c:
    case Case{_,EAnn{_,ERef{s}}}: U32.add(s,1)
    case _: 0
def cfa_hit(r: KP<SymTab,String>,c: Case) -> Bool:
  CP{l,+a} = r
  +m = cfa(c)
  +h = Bool.pick(String,U32.is_gt(m,0),symtab_name(l,U32.sub(m,1)),"")
  Bool.and(U32.is_gt(m,0),Bool.or(String.eq(h,a),Bool.or(Bool.and(Bool.not(String.is_empty(h)),
    String.ends_with(a,"." ++ h)),Bool.and(Bool.not(String.is_empty(a)),
    String.ends_with(h,"." ++ a)))))
def cfi(+d: KB,e: KA,f: Expr) -> Bool:
  match e f:
    case MK{_,_,MH{n,_},_} EMat{_,+g}:
      b = chk_any(~Case,~Unit,~(_ => c => U32.is_zero(cfa(c))),Unit{},g)
      i = chk_maybe(List<&2,String>,Bool,cby(d,n),True{},j =>
        chk_all(~String,~KP<SymTab,List<&2,Case>>,~(p => o =>
        ccd(SymTab,List<&2,Case>,Bool,p,q => k => chk_any(~Case,~KP<SymTab,String>,~cfa_hit,CP{q,o},
        k))),CP{cfe(d),g},j))
      Bool.or(cbr(g,Nil{}),Bool.and(Bool.not(b),Bool.not(i)))
    case _ EMat{_,g}: cbr(g,Nil{})
    case _ _: False{}
def cgb(k: List<&2,KC>,f: KA) -> List<&2,KC>:
  match k f:
    case Con{KC{s,d,g,b,h,MA{}},a} MK{i,c,j,r}:
      Con{KC{s,Bool.or(d,i),Bool.or(g,Bool.and(c,Bool.not(U32.is_eq(caf(r),2)))),b,h,j},a}
    case Con{KC{s,d,g,b,h,l},a} MK{i,c,_,r}:
      Con{KC{s,Bool.or(d,i),Bool.or(g,Bool.and(c,Bool.not(U32.is_eq(caf(r),2)))),b,h,l},a}
    case e _: e
def cau(+a: SymTab,b: RaVec<Maybe<&2,U32>>,g: List<&2,TypeDef>,+f: String,+h: String) -> Bool:
  d = chk_maybe(U32,Bool,symtab_lookup(a,f),False{},i =>
    U32.is_eq(Maybe.default(&2,U32,ct_get(U32,b,i),0),2))
  Bool.and(d,chk_maybe(TypeDef,Bool,b5k_chk_find_tdef(a,g,False{},0,f),False{},j =>
    Bool.not(chk_any(~CtorDef,~KP<SymTab,String>,~(k => c =>
    ccd(SymTab,String,Bool,k,l => e => String.eq(symtab_name(l,chk_cd_sym(c)),e))),CP{a,h},
    chk_td_cs(j)))))
def ca1(f: KB,+d: String,e: Bool) -> Bool:
  KB{+c,+a,_,_,_,_,+b} = f
  match e:
    case True{}: Bool.or(cau(c,a,b,"U32","U32"),cau(c,a,b,"Nat","Zero"))
    case False{}:
      Bool.pick(Bool,String.eq(d,"String"),Bool.or(cau(c,a,b,"String","SCon"),
        cau(c,a,b,"String","SNil")),Bool.pick(Bool,String.eq(d,"Char"),cau(c,a,b,"Char","Chr"),
        Bool.pick(Bool,String.eq(d,"F32"),cau(c,a,b,"F32","F32"),
        Bool.pick(Bool,String.eq(d,"List"),cau(c,a,b,"List","Con"),False{}))))
def cft(d: List<&2,KC>,+a: U32,+b: U32) -> U32:
  match d:
    case Nil{}: 0
    case Con{KC{s,_,_,_,_,_},c}: u32_sel(U32.is_eq(s,a),U32.add(b,1),cft(c,a,U32.add(b,1)))
def cc0(+c: List<&2,KC>,g: List<&2,Expr>,+a: U32) -> Bool:
  match g:
    case Nil{}: False{}
    case Con{e,t}:
      +f = cb7(e)
      +b = u32_sel(U32.is_gt(f,0),cft(c,U32.sub(f,1),0),0)
      Bool.or(Bool.and(U32.is_gt(a,0),Bool.and(U32.is_gt(b,0),U32.is_le(b,a))),cc0(c,t,b))
def cdr(+b: KI,d: List<&2,Expr>) -> Bool:
  KI{_,_,_,_,_,_,_,_,f,_} = b
  match d:
    case Nil{}: False{}
    case Con{e,t}:
      +c = cb7(e)
      Bool.or(Bool.and(U32.is_gt(c,0),b5k_chk_u32_mem(f,U32.sub(c,1))),cdr(b,t))
def cbp(+all: Bool,+d: Nat,e: Expr,+c: List<&2,Expr>) -> List<&2,Expr>:
  match d e:
    case 0n x: Con{x,c}
    case 1n+f EOp{+g,+a,+b}: Bool.pick(List<&2,Expr>,Bool.or(all,U32.is_lt(g,20)),
      cbp(all,f,a,cbp(all,f,b,c)),Con{EOp{g,a,b},c})
    case _ x: Con{x,c}
def cfp(c: List<&2,Param>,b: List<&2,U32>) -> List<&2,U32>:
  match c:
    case Nil{}: b
    case Con{Param{s,_,_,_},t}: cfp(t,chk_fold(~U32,~List<&2,U32>,~U32,
      ~(v => +h => +a => Bool.pick(List<&2,U32>,U32.is_eq(h,v),a,Con{h,a})),s,b,Nil{}))
def ca7(+b: Nat,+a: List<&2,U32>,g: List<&2,Expr>) -> Bool:
  match b g:
    case 0n _: False{}
    case _ Nil{}: False{}
    case 1n+f Con{EVar{s},t}: Bool.or(b5k_chk_u32_mem(a,s),ca7(f,a,t))
    case 1n+f Con{ELam{d,c},t}: Bool.or(ca7(f,cfp(d,a),[c]),ca7(f,a,t))
    case 1n+f Con{e,t}: ca7(f,a,ccn(e,0,t))
def cfd(d: KB,e: List<&2,KC>,f: Expr) -> Bool:
  KB{_,a,b,c,_,_,_} = d
  match f:
    case EVar{+s}:
      chk_maybe(KE,Bool,ct_get(KE,b,s),False{},_ => Bool.and(Bool.not(cbq(e,s)),
        Bool.and(Bool.not(b5k_chk_is_some(KH,ct_get(KH,c,s))),Bool.not(caj(ct_get(U32,a,s))))))
    case _: False{}
def cdp(+g: Nat,e: Expr,+c: KA,+d: List<&2,KA>) -> List<&2,KA>:
  match g e:
    case 0n _: Con{c,d}
    case 1n++f EOp{+i,+a,+b}:
      h = Bool.pick(KA,u32_eq2(i,8,9),MA{},c)
      Bool.pick(List<&2,KA>,U32.is_lt(i,20),cdp(f,a,c,cdp(f,b,h,d)),Con{c,d})
    case _ _: Con{c,d}
def ccl(+a: KB,+b: List<&2,KC>,e: Expr) -> Maybe<&2,U32>:
  match e:
    case EApp{EVar{+s},_}:
      Bool.pick(Maybe<&2,U32>,Bool.and(Bool.not(cbq(b,s)),Bool.not(cbx(a,s))),Some{s},None{})
    case _: None{}
def cd2(+h: Nat,+b: KB,+c: List<&2,KC>,+j: Expr,t: KA) -> KA:
  match h t:
    case 0n x: x
    case 1n+f MK{d,l,a,r}: MK{d,l,a,cd2(f,b,c,j,r)}
    case 1n+_ MO{+e,+g,+i,n}:
      m = Maybe.or(&2,U32,ccl(b,c,g),ccl(b,c,e))
      chk_maybe(U32,KA,m,MO{e,g,i,n},+k => MO{cad(16n,k,j,e),cad(16n,k,j,g),i,True{}})
    case _ x: x
def cfm(+e: KB,+f: List<&2,KC>,a: List<&2,KA>,c: List<&2,Expr>) -> List<&2,KA>:
  match a c:
    case Con{g,Con{h,d}} Con{ELam{+i,+b},Con{_,_}}: Con{g,Con{cd2(8n,e,f,ELam{i,b},h),d}}
    case j _: j
def cf2(+a: List<&2,KC>,b: Pat,c: Expr) -> Bool:
  match b c:
    case PCtr{_,_} EVar{v}: cd4(cao(a,v),True{})
    case PPair{_,_} EApp{_,_}: True{}
    case _ _: False{}
def cfk(+a: U32,+b: Nat,p: Pat) -> Bool:
  match b p:
    case _ PCtr{s,c}: Bool.and(U32.is_eq(s,a),Bool.not(p_pat_is_name(chk_nth(Pat,b,c,PWild{}))))
    case 1n PList{Con{_,Con{_,_}}}: True{}
    case _ _: False{}
def cdb(+a: U32,+c: Nat,+b: Nat,d: List<&2,Case>) -> Bool:
  match d:
    case Nil{}: False{}
    case Con{Case{e,_},t}: Bool.or(cfk(a,b,chk_nth(Pat,c,e,PWild{})),cdb(a,c,b,t))
def ccg(g: List<&2,Pat>,+a: U32,+e: Nat,+b: Nat,+c: List<&2,Case>,+d: List<&2,U32>) -> List<&2,U32>:
  match g:
    case Nil{}: d
    case Con{PVar{s,_},t}: ccg(t,a,e,Succ{b},c,Bool.pick(List<&2,U32>,cdb(a,e,b,c),Con{s,d},d))
    case Con{_,t}: ccg(t,a,e,Succ{b},c,d)
def cb0(e: List<&2,Pat>,+b: Nat,+a: List<&2,Case>,+c: List<&2,U32>) -> List<&2,U32>:
  match e:
    case Nil{}: c
    case Con{PCtr{d,f},t}: cb0(t,Succ{b},a,ccg(f,d,b,0n,a,c))
    case Con{_,t}: cb0(t,Succ{b},a,c)
def cf5_e(a: SymTab,+e: Expr) -> Bool:
  Bool.and(U32.is_eq(cag(e),2),String.eq(symtab_name(a,U32.sub(chk_expr_sym1(e),1)),"Type"))
def cf5(a: SymTab,p: Param) -> Bool:
  Param{_,b,_,_} = p
  chk_maybe(Expr,Bool,b,False{},e => cf5_e(a,e))
def cgv(h: KB,+a: String,+c: U32) -> Bool:
  KB{+b,_,_,_,_,e,f} = h
  chk_maybe(TypeDef,Bool,b5k_chk_find_tdef(b,f,False{},0,a),False{},i =>
    cc7(Bool,i,_ => j => _ => _ => Bool.and(U32.is_gt(b5k_list_len(Param,j),c),
    chk_maybe(U32,Bool,symtab_lookup(b,a ++ ".pure"),False{},g =>
    chk_maybe(Def,Bool,ct_get(Def,e,g),False{},d => cf5(b,
    chk_hd(Param,cha(d),Param{0,None{},False{},False{}})))))))
def cda(c: KB,d: Expr) -> Bool:
  KB{_,a,_,b,_,_,_} = c
  match d:
    case EAnn{EVar{+s},ESet{}}:
      Bool.and(b5k_chk_is_some(KH,ct_get(KH,b,s)),Bool.not(caj(ct_get(U32,a,s))))
    case _: False{}
def cbd(c: U32,a: String) -> String:
  match c:
    case 1: "check: " ++ a ++ ": cannot apply non-function value"
    case 2: "check: " ++ a ++ ": constructor requires braces Ctor{...}, not Ctor(...)"
    case 3: "check: " ++ a ++ ": '<...>' type arguments only allowed on datatypes"
    case 4: "check: " ++ a ++ ": invalid comptime '~' argument"
    case 5: "check: " ++ a ++ ": cannot check lambda against equation (no funext)"
    case 6: "check: " ++ a ++ ": match lambda requires type annotation"
    case 7: "check: " ++ a ++ ": cannot match erased parameter in live region"
    case 8: "check: " ++ a ++ ": non-exhaustive or duplicate constructor in match lambda"
    case 9: "check: " ++ a ++ ": invalid match scrutinee"
    case 10: "check: " ++ a ++ ": empty match on non-Empty type"
    case 11: "check: " ++ a ++ ": invalid constructor destructure on local binder"
    case 12: "check: " ++ a ++ ": bare constructor in let requires type annotation"
    case 13: "check: " ++ a ++ ": '+' let binder requires Data type"
    case _: ""
def cgs_k(kh: KH) -> U32:
  KH{_,+tot,_,_,_,_,_,_,_,rt} = kh
  u32_sel(U32.is_gt(tot,0),6,caf(rt))
def cgs_def(+d: KB,k: KI,+h: List<&2,KC>,+a: String,+s: U32,+f: List<&2,Expr>,+e: U32,+l: U32,
  +md: Maybe<&2,KH>) -> String:
  +b: Expr = EVar{s}
  +i = chk_maybe(KH,U32,md,0,kh => cgs_k(kh))
  +c = Bool.pick(U32,Bool.and(U32.is_gt(e,0),Bool.or(U32.is_eq(i,3),
    Bool.or(U32.is_eq(i,4),U32.is_ge(i,8)))),1,
    Bool.pick(U32,Bool.and(Bool.not(b5k_chk_is_some(KH,md)),cfd(d,h,b)),2,
    Bool.pick(U32,Bool.or(cca(f,False{}),cfn(d,b,l)),4,0)))
  +g = Bool.pick(String,U32.is_ne(c,0),cbd(c,a),cgr(MT{},d,a,s,e,md))
  Bool.pick(String,String.is_empty(g),cgf(k,b,f,a),g)
def cgs_loc(+d: KB,k: KI,+h: List<&2,KC>,+a: String,+s: U32,+f: List<&2,Expr>,+e: U32,+l: U32,
  lo: KQ) -> String:
  KB{_,_,_,ds,_,_,_} = d
  match lo:
    case MT{}: cgs_def(d,k,h,a,s,f,e,l,ct_get(KH,ds,s))
    case M6{_,_,_,ty}:
      +i = caf(ty)
      +c = Bool.pick(U32,Bool.and(U32.is_gt(e,0),Bool.or(U32.is_eq(i,3),
        Bool.or(U32.is_eq(i,4),U32.is_ge(i,8)))),1,
        Bool.pick(U32,Bool.or(cca(f,False{}),cfn(d,EVar{s},l)),4,0))
      Bool.pick(String,U32.is_zero(c),cgf(k,EVar{s},f,a),cbd(c,a))
def cgs(+d: KB,k: KI,+h: List<&2,KC>,+a: String,+b: Expr,+f: List<&2,Expr>,+e: U32,
  +l: U32) -> String:
  KB{_,_,_,ds,_,_,_} = d
  match b:
    case EVar{+s}: cgs_loc(d,k,h,a,s,f,e,l,cao(h,s))
    case _:
      +i = caf(cbm(d,h,b))
      +c = Bool.pick(U32,Bool.and(U32.is_gt(e,0),Bool.or(U32.is_eq(i,3),
        Bool.or(U32.is_eq(i,4),U32.is_ge(i,8)))),1,Bool.pick(U32,cfd(d,h,b),2,
        Bool.pick(U32,cda(d,b),3,Bool.pick(U32,Bool.or(cca(f,False{}),cfn(d,b,l)),4,0))))
      +j = chk_expr_sym1(b)
      +g = Bool.pick(String,U32.is_zero(j),"",
        cgr(cao(h,U32.sub(j,1)),d,a,U32.sub(j,1),e,ct_get(KH,ds,U32.sub(j,1))))
      Bool.pick(String,U32.is_zero(c),Bool.pick(String,String.is_empty(g),cgf(k,b,f,a),g),cbd(c,a))
def cgq(e: KB,f: List<&2,KC>,b: String,h: KA,c: List<&2,Param>,i: Expr) -> String:
  match h c i:
    case MO{_,_,_,_} _ _: cbd(5,b)
    case MA{} Con{Param{0,None{},False{},True{}},Nil{}} EMat{Con{EVar{0},Nil{}},_}: cbd(6,b)
    case MK{d,True{},a,+r} Con{Param{0,None{},False{},True{}},Nil{}} EMat{Con{EVar{0},Nil{}},j}:
      k = u32_sel(Bool.and(Bool.not(ca8(f)),cfi(e,MK{d,True{},a,r},EMat{Con{EVar{0},Nil{}},j})),8,0)
      cbd(u32_sel(Bool.not(U32.is_eq(caf(r),2)),7,k),b)
    case g Con{Param{0,None{},False{},True{}},Nil{}} EMat{Con{EVar{0},Nil{}},j}:
      cbd(u32_sel(Bool.and(Bool.not(ca8(f)),cfi(e,g,EMat{Con{EVar{0},Nil{}},j})),8,0),b)
    case _ _ _: ""
def cgm(+m: KB,+o: KI,+l: List<&2,KC>,+b: String,n: KA,+a: List<&2,Expr>,+e: List<&2,KA>,
  +f: List<&2,Case>) -> String:
  +g = p_is_nil(Case,f)
  +d = ca8(l)
  j = Bool.and(U32.is_ne(cbb(3,o),0),Bool.not(g))
  h = Bool.or(cc0(l,a,0),cdr(o,a))
  i = Bool.and(g,Bool.not(Bool.pick(Bool,d,True{},cfw(m,e))))
  +c = u32_sel(Bool.or(j,Bool.or(h,cdi(l,U32.is_eq(caf(n),2),a,e))),9,u32_sel(i,10,0))
  k = Bool.or(d,cbj(64n,m,M2{e,chk_map(~Case,~List<&2,Pat>,~Unit,~(_ => p => chk_case_ps(p)),Unit{},
    f)}))
  Bool.pick(String,U32.is_zero(c),cai(Bool.not(k),b,": non-exhaustive match"),cbd(c,b))
def cdy(b: Bool,c: Bool,a: List<&2,KC>) -> List<&2,KC>:
  match b c:
    case True{} _: cbn(a)
    case False{} True{}: ccp(a)
    case False{} False{}: a
def cem(+b: List<&2,KC>,c: List<&2,U32>,+a: List<&2,U32>) -> List<&2,U32>:
  match c:
    case Nil{}: a
    case Con{+s,t}: cem(b,t,Bool.pick(List<&2,U32>,U32.is_gt(s,0),cff(b,U32.sub(s,1),a),a))
def chs(c: Unit,b: KC,a: List<&2,U32>) -> List<&2,U32>:
  match b:
    case KC{_,_,_,_,True{},_}: a
    case KC{s,_,_,_,False{},_}: Con{s,a}
def cb9(e: KB,+h: KI,+c: U32,d: KA,a: String,f: String,b: Bool) -> KK:
  cg9(e,Bool.and(U32.is_gt(c,0),U32.is_ne(U32.and(cbb(2,h),c),0)),U32.is_ne(cbb(4,h),0),d,a,f,b)
def caf_is_ty(t: KA) -> Bool:
  +tg = caf(t)
  Bool.and(U32.is_ge(tg,3),Bool.and(U32.is_ne(tg,5),U32.is_ne(tg,7)))
def co(+ba: Nat,+j: KB,+m: KI,+d: String,w: KU) -> KK:
  match ba:
    case 0n: MF{Nil{}}
    case 1n+f:
      KI{_,aw,am,+au,_,_,_,ax,_,_} = m
      match w:
        case MN{SNil{},w2}: co(f,j,m,d,w2)
        case MN{ab,_}: ME{ab}
        case M8{b0,g,w2}: cbk(j,d,b0,g,co(f,j,m,d,w2))
        case MAM{+i,+g,+a2,+x,a3,+nt}:
          bb = co(f,j,Bool.pick(KI,U32.is_eq(cag(a2),2),cej(1,m),m),d,MD{i,MA{},a2})
          cfu(KK,Maybe.default(&2,KF,cd9(j,a2,x),cfg(j,i,a2,a3,nt)),an => b1 => b2 =>
            cbk(j,d,b2,g,cav(False{},d,bb,co(f,j,m,d,MP{i,cfm(j,i,an,x),chf(nt,j,a2,b1),cg3(j,a2),
            x}))))
        case MAK{i,+g,z,n}:
          +bs = cgb(cce(j,chm(g),z),g)
          cdg(bs,co(f,j,cej(2,m),d,MD{b5k_list_app(KC,bs,i),chi(g),n}))
        case MAL{+i,g,+q,v,a4}:
          a5 = chk_map(~Expr,~Bool,~List<&2,KC>,~(ev => e => ca6(ev,e)),i,q)
          o = chk_map(~Expr,~U32,~Unit,~(_ => +e => u32_sel(U32.is_eq(cag(e),2),chk_expr_sym1(e),
            0)),Unit{},q)
          cav(False{},d,co(f,j,m,d,MP{i,Nil{},Nil{},0,q}),co(f,j,m,d,MAA{i,g,a5,v,o,a4}))
        case MP{_,_,_,_,Nil{}}: MF{Nil{}}
        case MP{+i,+gs,+ac,+nc,Con{EUnOp{1,+h},t}}:
          ad = chk_fold(~KC,~List<&2,U32>,~Unit,~chs,Unit{},i,Nil{})
          g1 = cdt(chk_hd(Bool,ac,True{}),chk_hd(KA,gs,MA{}))
          r1 = cba(True{},co(f,j,m,d,MN{cai(ca7(64n,ad,[h]),d,
            ": comptime '~' argument captures runtime variable"),MD{cbn(i),g1,h}}))
          b4 = u32_sel(U32.is_gt(nc,0),U32.sub(nc,1),0)
          cav(False{},d,r1,co(f,j,m,d,MP{i,ceq(KA,gs),ceq(Bool,ac),b4,t}))
        case MP{+i,+gs,+ac,+nc,Con{h,t}}:
          +ae = U32.is_gt(nc,0)
          +er = chk_hd(Bool,ac,False{})
          +af = Bool.or(ae,er)
          g1 = Bool.pick(KA,af,cdt(True{},chk_hd(KA,gs,MA{})),chk_hd(KA,gs,MA{}))
          r1 = cba(af,co(f,j,Bool.pick(KI,er,cej(0,m),m),d,MD{cdy(ae,er,i),g1,h}))
          cav(False{},d,r1,co(f,j,m,d,MP{i,ceq(KA,gs),ceq(Bool,ac),u32_sel(ae,U32.sub(nc,1),0),t}))
        case MAA{_,_,_,_,_,Nil{}}: MF{Nil{}}
        case MAA{+i,+g,+a5,+v,+o,Con{Case{+r,n},+p}}:
          bp = cb0(r,0n,p,cct(r,cem(i,o,Nil{})))
          br = chp(m,r,o,cc6(False{},r,o,au,Nil{}),cc6(True{},r,o,au,Nil{}),cbs(cfe(j),r,0),bp)
          aa = Bool.pick(KK,cgi(r,p),MF{Nil{}},co(f,j,m,d,MAA{i,g,a5,v,o,p}))
          pr = cbe(U32.to_nat(1024),j,d,ccj(r,a5,v,False{}),Nil{})
          b5 = co(f,j,br,d,M9{b5k_list_app(KC,ccs(r,o,v),i),cg8(g,r,o),pr,cc2(r,o),n})
          Bool.pick(KK,U32.is_eq(b5k_list_len(Pat,r),b5k_list_len(KA,v)),cav(True{},d,b5,aa),
            ME{"check: " ++ d ++ ": match case pattern count mismatch"})
        case M9{_,_,MAE{ab},_,_}: ME{ab}
        case M9{i,g,MAC{+bs},ws,n}:
          cdg(b5k_list_app(KC,bs,ws),co(f,j,m,d,MD{b5k_list_app(KC,bs,i),g,n}))
        case M0{_,_,MAE{ab},_,_}: ME{ab}
        case M0{+i,g,MAC{+bf},+l,p}:
          +bs = cc3(U32.is_eq(cag(l),4),U32.is_eq(b5k_list_len(KC,bf),1),bf)
          cav(False{},d,co(f,j,m,d,MD{i,MA{},l}),cdg(bs,co(f,j,m,d,MQ{b5k_list_app(KC,bs,i),g,p})))
        case MQ{_,_,Nil{}}: MF{Nil{}}
        case MQ{_,_,Con{StBind{_,_},Nil{}}}:
          ME{"check: " ++ d ++ ": do-block bind requires continuation"}
        case MQ{i,g,Con{StBind{y,l},p}}:
          co(f,j,m,d,M0{i,g,cbe(U32.to_nat(1024),j,d,[KN{y,False{},MA{}}],Nil{}),l,p})
        case MQ{+i,g,Con{StLet{+y,+l},p}}:
          pr = cbe(U32.to_nat(1024),j,d,[KN{y,ca6(i,l),cbm(j,i,l)}],Nil{})
          k = cai(Bool.not(p_pat_is_name(y)),d,": do-block let requires a variable binder")
          co(f,j,cf0(m,y,l),d,MN{k,M0{i,g,pr,l,p}})
        case MQ{i,g,Con{StExpr{l},Nil{}}}: co(f,j,m,d,MD{i,g,l})
        case MQ{+i,g,Con{StExpr{l},p}}:
          cav(False{},d,co(f,j,m,d,MD{i,MA{},l}),co(f,j,m,d,MQ{i,g,p}))
        case MQ{i,g,Con{StRet{l},Nil{}}}: co(f,j,m,d,MD{i,cgp(g),l})
        case MQ{+i,g,Con{StRet{l},p}}: cav(False{},d,co(f,j,m,d,MD{i,MA{},l}),co(f,j,m,d,MQ{i,g,p}))
        case MD{_,_,EHole{}}: ME{"check: " ++ d ++ ": unfilled hole"}
        case MD{_,_,EAnn{ENum{_},EUnit{}}}: MF{Nil{}}
        case MD{_,g,EAnn{ENum{_},ESet{}}}:
          cg9(j,ca1(j,"Nat",True{}),U32.is_ne(cbb(4,m),0),g,d,"Nat",False{})
        case MD{_,g,ENum{_}}: cb9(j,m,1,g,d,"U32",True{})
        case MD{_,g,EFlt{_}}: cb9(j,m,2,g,d,"F32",False{})
        case MD{_,g,EChr{_}}: cb9(j,m,4,g,d,"Char",False{})
        case MD{_,g,EStr{_}}: cb9(j,m,8,g,d,"String",False{})
        case MD{_,g,EUnit{}}: cb9(j,m,0,g,d,"Unit",False{})
        case MD{_,g,ERefl{}}: cg6(j,aw,Bool.and(Bool.not(ax),Bool.not(p_is_nil(U32,am))),d,g)
        case MD{i,g,EVar{+a0}}: Bool.pick(KK,U32.is_eq(cbb(0,m),U32.add(a0,1)),
          ME{"check: " ++ d ++ ": non-decreasing 0-arg self-recursion"},
          ces(cao(i,a0),j,cbb(1,m),d,g,a0,False{}))
        case MD{i,g,ERef{+a0}}: ces(cao(i,a0),j,cbb(1,m),d,g,a0,True{})
        case MD{+i,+g,EApp{+a2,+x}}:
          +a3 = b5k_list_len(Expr,x)
          +nt = ccz(x,0)
          co(f,j,m,d,MN{cgs(j,m,i,d,a2,x,a3,nt),MAM{i,g,a2,x,a3,nt}})
        case MD{+i,+g,ELam{+z,+n}}: co(f,j,m,d,MN{cgq(j,i,d,g,z,n),MAK{i,g,z,n}})
        case MD{+i,_,ELet{PWild{},EAnn{ERefl{},EEq{+eq,+bh}},n}}:
          bi = cba(True{},co(f,j,m,d,MN{cai(cg0(j,i,eq,bh),d,
            ": rewrite premise must be a matching equation"),MD{ccp(i),MA{},eq}}))
          cav(False{},d,bi,co(f,j,m,d,MD{i,cf1(j,eq,bh),n}))
        case MD{+i,+g,ELet{+y,+l,n}}:
          +bk = cbm(j,i,l)
          lc = u32_sel(cf2(i,y,l),11,u32_sel(U32.is_eq(cag(l),3),12,u32_sel(cgh(j,i,y,l,bk),13,0)))
          pr = cbe(U32.to_nat(1024),j,d,[KN{y,ca6(i,l),bk}],Nil{})
          g2 = Bool.pick(KA,U32.is_eq(cag(l),1),MA{},g)
          co(f,j,cf0(m,y,l),d,MN{cbd(lc,d),M0{i,g2,pr,l,[StExpr{n}]}})
        case MD{+i,+g,EMat{+q,+a4}}:
          +v = chk_map2(~Expr,~KA,~KB,~List<&2,KC>,~(c => ev => e => cbm(c,ev,e)),j,i,q)
          co(f,j,m,d,MN{cgm(j,m,i,d,g,q,v,a4),MAL{i,g,q,v,a4}})
        case MD{i,+g,ECtr{a0,+a9}}:
          +ag = cbh(j,a0)
          k = cai(Bool.not(cfv(ag,b5k_list_len(Expr,a9),g)),d,
            ": constructor does not belong to goal or field count differs")
          co(f,j,m,d,MN{k,MP{i,ccr(ag,g),cep(False{},ag),0,a9}})
        case MD{+i,+g,EAnn{ELet{y,l,n},+a6}}: co(f,j,m,d,MD{i,g,ELet{y,l,EAnn{n,a6}}})
        case MD{+i,+g,EAnn{EOp{+op,+a,+b},+a6}}:
          +u = U32.is_eq(cag(a6),1)
          +s = caz(EOp{op,a,b})
          +ah = cc4(EOp{op,a,b},ca4(j,a6))
          ao = Bool.and(Bool.not(u),Bool.and(U32.is_le(op,9),
            Bool.and(Bool.not(U32.is_eq(op,5)),Bool.not(s))))
          bu = Bool.pick(List<&2,KA>,ao,cdp(32n,EOp{op,a,b},ah,Nil{}),Nil{})
          bl = co(f,j,m,d,MP{cdy(False{},Bool.or(u,s),i),bu,Nil{},0,cbp(s,32n,EOp{op,a,b},Nil{})})
          cbk(j,d,ah,g,cba(u,bl))
        case MD{+i,+g,EAnn{EDo{a8},EAnn{EApp{EVar{+bm},b7},ESet{}}}}:
          +aj = caq(j,bm)
          k = cai(cgv(j,aj,b5k_list_len(Expr,b7)),d,": do-block header quantity padding mismatch")
          co(f,j,m,d,MN{k,M8{cab(aj),g,MQ{i,g,a8}}})
        case MD{+i,+g,EAnn{l,EAnn{EVar{+a0},ESet{}}}}:
          ap = ceh(Bool,cao(i,a0),False{},_ => t => caf_is_ty(t))
          k = cai(ap,d,": expected Type in do-block bind")
          cav(False{},d,cba(True{},co(f,j,m,d,MN{k,MD{i,MA{},EVar{a0}}})),co(f,j,m,d,MD{i,g,l}))
        case MD{+i,+g,EAnn{+l,+a6}}:
          +av = cfy(a6)
          +a1 = U32.is_gt(av,0)
          +al = Bool.pick(Maybe<&2,KE>,a1,cbh(j,U32.sub(av,1)),None{})
          +u = U32.is_eq(cag(a6),1)
          +s = caz(l)
          +ah = Bool.pick(KA,a1,MA{},cc4(l,ca4(j,a6)))
          bw = Bool.pick(KA,Bool.or(u,Bool.and(a1,U32.is_gt(cgj(al),0))),MA{},
            Bool.pick(KA,Bool.or(a1,cgx(a6,l)),g,Bool.pick(KA,s,MA{},ah)))
          k = cai(Bool.and(a1,Bool.not(b5k_chk_is_some(KE,al))),d,
            ": unknown constructor in match lambda")
          cbk(j,d,ah,g,cba(u,co(f,j,m,d,MN{k,MD{cdy(False{},Bool.or(u,s),i),bw,l}})))
        case MD{i,_,EEq{a,b}}: co(f,j,m,d,MP{i,Nil{},Nil{},0,[a,b]})
        case MD{i,g,EOp{+op,a,b}}:
          k = cai(U32.is_le(op,4),d,": binary operator requires '(a op b : T)' type annotation")
          b0 = Bool.pick(KA,U32.is_ge(op,20),cab("Bool"),MA{})
          co(f,j,m,d,MN{k,M8{b0,g,MP{i,Nil{},Nil{},0,[a,b]}}})
        case MD{i,_,EUnOp{+op,l}}:
          k = cai(U32.is_eq(op,1),d,": '~' only allowed in template call arguments")
          co(f,j,m,d,MN{k,MD{i,MA{},l}})
        case MD{i,g,EArrNew{a7}}: cbk(j,d,cab("Array"),g,co(f,j,m,d,MP{i,Nil{},Nil{},0,a7}))
        case MD{i,_,EArrGet{b8,b9}}:
          co(f,j,m,d,MP{i,Nil{},Nil{},0,Con{b8,cbp(False{},32n,b9,Nil{})}})
        case MD{i,_,EArrSet{b8,b9,l}}:
          co(f,j,m,d,MP{i,Nil{},Nil{},0,Con{b8,Con{l,cbp(False{},32n,b9,Nil{})}}})
        case MD{+i,+g,EIf{bn,ar,at}}:
          c0 = co(f,j,m,d,MD{i,cab("Bool"),bn})
          cav(False{},d,c0,cav(True{},d,co(f,j,m,d,MD{i,g,ar}),co(f,j,m,d,MD{i,g,at})))
        case MD{i,g,EDo{a8}}: co(f,j,m,d,MQ{i,g,a8})
        case MD{i,+g,EPair{a,b}}:
          k = Bool.pick(String,cga(g),"",cbi(d,cab("Sigma"),g))
          co(f,j,m,d,MN{k,MP{i,ceo(g),Nil{},0,[a,b]}})
        case MD{i,+g,EList{+a7}}:
          k = cai(U32.is_ne(U32.and(cbb(2,m),16),0),d,": shadowed List lacks literal constructor")
          co(f,j,m,d,MN{k,M8{cab("List"),g,MP{i,cfl(a7,g),Nil{},0,a7}}})
        case MD{_,g,EAll{_,_}}:
          k = cai(U32.is_eq(caf(g),3),d,": function type is Type, not Data")
          co(f,j,m,d,MN{k,MP{Nil{},Nil{},Nil{},0,Nil{}}})
        case MD{_,_,_}: MF{Nil{}}
def ca2(b: String,a: U32 -> String) -> String:
  match b:
    case SNil{}: a(0)
    case SCon{c,t}: SCon{c,t}
def ccm(~A: Data,~C: Data,~f: C -> A -> String,+c: C,a: List<&2,A>) -> String:
  match a:
    case Nil{}: ""
    case Con{h,t}: ca2(f(c,h),_ => ccm(~A,~C,~f,c,t))
def chd(r: KK) -> String:
  match r:
    case MF{_}: ""
    case ME{a}: a
def chh(f: KB,h: List<&2,KC>,c: Bool,g: KA) -> KA:
  match c g:
    case True{} MO{+a,+b,i,j}:
      d = ca9(~KP<KB,List<&2,KC>>,~(k => +s => ccd(KB,List<&2,KC>,Bool,k,l => m =>
        Bool.and(Bool.not(cbq(m,s)),Bool.not(cbx(l,s))))),3,32n,CP{f,h},[a,b])
      Bool.pick(KA,d,cab("Sigma"),MO{a,b,i,j})
    case _ e: e
def cdv(+c: SymTab,+b: String,+a: Bool,g: List<&2,Param>,+d: List<&2,U32>) -> String:
  match g:
    case Nil{}: ""
    case Con{Param{+s,_,_,_},t}:
      e = Bool.and(b5k_chk_u32_mem(d,s),Bool.or(a,Bool.not(String.eq(symtab_name(c,s),"_"))))
      f = Bool.pick(String,a,": duplicate field: ",": duplicate parameter: ")
      Bool.pick(String,e,"check: " ++ b ++ f ++ symtab_name(c,s),cdv(c,b,a,t,Con{s,d}))
def ccy(+a: SymTab,e: Expr) -> Bool:
  match e:
    case EVar{b}:
      +nm = symtab_name(a,b)
      Bool.or(String.eq(nm,"Type"),String.eq(nm,"Kind"))
    case EApp{c,_}: ccy(a,c)
    case _: False{}
def cgk(e: Expr) -> U32:
  match e:
    case ENum{n}: U32.add(n,1)
    case EAnn{ENum{n},EUnit{}}: U32.add(n,1)
    case _: 0
def cbo(+c: SymTab,+g: List<&2,U32>,k: Expr) -> Bool:
  match k:
    case EAll{_,_}: True{}
    case EOp{5,a,b}: Bool.or(cbo(c,g,a),cbo(c,g,b))
    case EVar{+s}:
      Bool.pick(Bool,b5k_chk_u32_mem(g,s),True{},
        Bool.or(String.eq(symtab_name(c,s),"Type"),String.eq(symtab_name(c,s),"Kind")))
    case EApp{+f,+d}:
      Bool.pick(Bool,u32_eq2(cgk(chk_hd(Expr,d,EUnit{})),1,2),
        Bool.pick(Bool,Bool.and(U32.is_gt(chk_expr_sym1(f),0),b5k_chk_str_match(False{},
        ["List","Maybe","Either","Result","Map","Sigma","Pair"],
        symtab_name(c,U32.sub(chk_expr_sym1(f),1)))),True{},cbo(c,g,f)),
        Bool.pick(Bool,chk_any(~Expr,~Unit,~(_ => e => U32.is_eq(cgk(e),3)),Unit{},d),
        False{},cbo(c,g,f)))
    case _: False{}
def cfb(+b: SymTab,+a: String,i: List<&2,Param>,+d: List<&2,U32>) -> String:
  match i:
    case Nil{}: ""
    case Con{Param{s,+c,j,e},t}:
      f = Bool.and(Bool.not(j),Bool.and(e,chk_maybe(Expr,Bool,c,False{},g => cbo(b,d,g))))
      h = Bool.pick(List<&2,U32>,chk_maybe(Expr,Bool,c,False{},g => ccy(b,g)),Con{s,d},d)
      Bool.pick(String,f,"check: " ++ a ++ ": '+' binder requires Data type",cfb(b,a,t,h))
def cay(+g: KB,+l: Nat,+d: Bool,+c: String,p: List<&2,Expr>) -> String:
  KB{_,i,j,_,_,_,_} = g
  match l p:
    case 0n _: ""
    case _ Nil{}: ""
    case 1n+f Con{EVar{_},t}: cay(g,f,d,c,t)
    case 1n+f Con{ECtr{+s,q},t}:
      h = Bool.and(caj(ct_get(U32,i,s)),Bool.not(b5k_chk_is_some(KE,ct_get(KE,j,s))))
      Bool.pick(String,h,"check: " ++ c ++ ": datatype arguments require '<...>', not '{...}'",
        cay(g,f,d,c,b5k_list_app(Expr,q,t)))
    case 1n+f Con{EApp{+m,Con{EAnn{ENum{2},EUnit{}},Con{EOp{5,_,_},Nil{}}}},t}:
      +o = cey(m)
      n = Bool.and(U32.is_gt(o,0),String.eq(caq(g,U32.sub(o,1)),"List"))
      Bool.pick(String,n,"check: " ++ c ++ ": datatype arguments require '<...>', not '{...}'",
        cay(g,f,d,c,t))
    case 1n+_ Con{EAnn{_,EHole{}},_}:
      "check: " ++ c ++ ": datatype arguments require '<...>', not '{...}'"
    case 1n+f Con{EAnn{EOp{_,+a,+b},EVar{r}},t}:
      k = Bool.and(d,Bool.and(String.eq(caq(g,r),"U32"),
        Bool.or(U32.is_eq(cag(a),5),U32.is_eq(cag(b),5))))
      Bool.pick(String,k,"check: U32 operator given Nat literal",cay(g,f,d,c,t))
    case 1n+f Con{EOp{+u,a,b},t}:
      k = Bool.and(d,U32.is_le(u,4))
      Bool.pick(String,k,"check: binary operator in type requires '(a op b : T)'",
        cay(g,f,d,c,Con{a,Con{b,t}}))
    case 1n+f Con{e,t}: cay(g,f,d,c,ccn(e,2,t))
def cdj(+c: SymTab,+b: List<&2,TypeDef>,+a: List<&2,U32>,e: Expr) -> Bool:
  match e:
    case EAll{_,_}: True{}
    case EVar{+s}: Bool.or(b5k_chk_u32_mem(a,s),ccf(c,b,True{},s,""))
    case EApp{d,_}:
      +f = cey(d)
      Bool.and(U32.is_gt(f,0),ccf(c,b,True{},U32.sub(f,1),""))
    case EAnn{v,_}: cdj(c,b,a,v)
    case _: False{}
def cek(+d: SymTab,+c: List<&2,TypeDef>,+b: List<&2,U32>,h: List<&2,Param>,e: List<&2,
  Expr>) -> Bool:
  match h e:
    case Con{Param{_,Some{EVar{s}},_,_},f} Con{a,g}:
      Bool.or(Bool.and(String.eq(symtab_name(d,s),"Data"),cdj(d,c,b,a)),cek(d,c,b,f,g))
    case Con{_,f} Con{_,g}: cek(d,c,b,f,g)
    case _ _: False{}
def cb6_td(ts: List<&2,TypeDef>) -> List<&2,TypeDef>:
  match ts:
    case Nil{}: Nil{}
    case Con{TypeDef{s,+p,+d,cs},t}:
      +r = cb6_td(t)
      Bool.pick(List<&2,TypeDef>,Bool.or(Bool.not(p_is_nil(Param,p)),Bool.not(d)),
        Con{TypeDef{s,p,d,cs},r},r)
def cb6(+g: Nat,+c: SymTab,+b: List<&2,TypeDef>,+a: List<&2,U32>,l: List<&2,Expr>) -> Bool:
  match g b l:
    case 0n _ _: False{}
    case _ Nil{} _: False{}
    case _ _ Nil{}: False{}
    case 1n+f _ Con{EApp{h,+d},t}:
      +k = cey(h)
      i = Bool.and(U32.is_gt(k,0),chk_maybe(TypeDef,Bool,
        b5k_chk_find_tdef(c,b,True{},U32.sub(k,1),""),False{},m =>
        cc7(Bool,m,_ => j => _ => _ => cek(c,b,a,j,d))))
      Bool.or(i,cb6(f,c,b,a,b5k_list_app(Expr,d,t)))
    case 1n+f _ Con{e,t}: cb6(f,c,b,a,ccn(e,2,t))
def cbf(+a: SymTab,d: List<&2,Param>,+b: List<&2,U32>) -> List<&2,U32>:
  match d:
    case Nil{}: b
    case Con{Param{s,c,_,_},t}:
      cbf(a,t,Bool.pick(List<&2,U32>,chk_maybe(Expr,Bool,c,False{},e => ccy(a,e)),Con{s,b},b))
def cf8(b: KB,a: Maybe<&2,Expr>) -> Bool:
  match a:
    case Some{EApp{c,_}}: cda(b,c)
    case _: False{}
def cei(m: Maybe<&2,Expr>,a: List<&2,Expr>) -> List<&2,Expr>:
  match m:
    case None{}: a
    case Some{e}: Con{e,a}
def chr(b: Unit,p: Param) -> U32:
  Param{s,_,a,_} = p
  u32_sel(a,0,U32.add(s,1))
def chu_body(+b: KB,+c: SymTab,a: String,+f: Maybe<&2,Expr>,+k: List<&2,Param>,j: String,
  ret: Maybe<&2,Expr>,ld: Maybe<&2,LawDef>,o: U32,n: U32,m: U32,u: Expr) -> String:
  +p = chk_maybe(Expr,Bool,f,False{},e => cdk(c,e))
  +z = cce(b,p,k)
  +h = String.eq(j,"@unsafe")
  l = Bool.and(Bool.not(b5k_chk_is_some(Expr,ret)),b5k_chk_is_some(LawDef,ld))
  +gg = chk_maybe(Expr,KA,f,MA{},e => ca4(b,e))
  a0 = chh(b,z,l,Bool.pick(KA,Bool.and(p,U32.is_eq(caf(gg),1)),MM{},gg))
  q = chk_map(~Param,~U32,~Unit,~chr,Unit{},k)
  ki: KI = KI{u32_sel(h,0,U32.add(o,1)),u32_sel(h,0,n),q,Nil{},Nil{},0,False{},False{},Nil{},m}
  chd(co(U32.to_nat(4096),b,ki,a,MD{z,a0,u}))
def chu(+b: KB,i: List<&2,U32>,pt: List<&2,TypeDef>,+m: U32,+n: U32,d: Def) -> String:
  KB{+c,_,_,_,t,_,_} = b
  match d:
    case Def{+o,_,_,_,True{},_}:
      +a = caq(b,o)
      ok = b5k_chk_str_match(False{},["IO.args","IO.args_bytes","IO.print","IO.now","IO.print_err",
        "File.open","File.open_bytes","File.read","File.read_line","File.read_bytes","File.read_at",
        "File.size","File.write","File.write_at","File.write_bytes","File.close","NativeHost.read",
        "NativeHost.path","NativeHost.publish"],a)
      Bool.pick(String,ok,"","compile: foreign provider unavailable in fixed runtime: " ++ a)
    case Def{+o,+g,+ret,u,False{},j}:
      +a = caq(b,o)
      +ld = ct_get(LawDef,t,o)
      +k = cc1(g,ld)
      +f = cdq(g,ret,ld)
      +r = cai(cb6(64n,c,pt,cbf(c,k,Nil{}),cei(f,Nil{})),a,
        ": non-Data argument for Data-bounded type parameter")
      +w = cai(Bool.and(Bool.not(b5k_chk_is_some(Expr,ret)),Bool.not(b5k_chk_is_some(LawDef,ld))),a,
        ": untyped def without matching law")
      +y = cai(cf8(b,f),a,": '<...>' type arguments only allowed on datatypes")
      +e1 = Bool.pick(String,String.is_empty(r),cay(b,64n,True{},a,cei(f,Nil{})),r)
      +e2 = Bool.pick(String,String.is_empty(e1),w,e1)
      +e3 = Bool.pick(String,String.is_empty(e2),cay(b,U32.to_nat(128),False{},a,cco(k,Nil{})),e2)
      +e4 = Bool.pick(String,String.is_empty(e3),y,e3)
      +e5 = Bool.pick(String,String.is_empty(e4),cdv(c,a,False{},k,Nil{}),e4)
      a1 = Bool.pick(String,String.is_empty(e5),cfb(c,a,k,i),e5)
      ca2(a1,_ => chu_body(b,c,a,f,k,j,ret,ld,o,n,m,u))
def b5k_chk_has_tdef(+a: SymTab,b: List<&2,TypeDef>,+c: String) -> Bool:
  b5k_chk_is_some(TypeDef,b5k_chk_find_tdef(a,b,False{},0,c))
def b5k_chk_is_reserved_def(+a: SymTab,+b: List<&2,TypeDef>,+c: String) -> Bool:
  Bool.pick(Bool,b5k_chk_str_match(False{},["Nat.add","Nat.sub","Nat.mul"],c),
    Bool.not(b5k_chk_has_tdef(a,b,"Nat")),Bool.pick(Bool,String.eq(c,"U32"),
    Bool.not(b5k_chk_has_tdef(a,b,"U32")),False{}))
def ceb(e: List<&2,Def>,d: Bool,a: U32,+b: SymTab,+c: RaVec<Bool>) -> String:
  match e d:
    case _ True{}: "check: duplicate declaration: " ++ symtab_name(b,a)
    case Nil{} False{}: ""
    case Con{Def{+s,_,_,_,_,_},t} False{}:
      ceb(t,ra_vec_get(Bool,8n,False{},s,c),s,b,ra_vec_set(Bool,8n,s,True{},c))
def ce7(+b: SymTab,+c: String,d: List<&2,CtorDef>,+a: List<&2,U32>) -> String:
  match d:
    case Nil{}: ""
    case Con{CtorDef{+s,_,e},t}:
      f = Bool.pick(String,b5k_chk_u32_mem(a,s),"check: duplicate constructor: " ++
        symtab_name(b,s),cdv(b,c,True{},e,Nil{}))
      ca2(f,_ => ce7(b,c,t,Con{s,a}))
def ce6(+e: SymTab,i: List<&2,TypeDef>,+b: List<&2,U32>,+d: List<&2,U32>) -> String:
  match i:
    case Nil{}: ""
    case Con{TypeDef{+s,_,_,+g},t}:
      +h = symtab_name(e,s)
      j = Bool.pick(String,b5k_chk_u32_mem(b,s),"check: duplicate type: " ++ h,ce7(e,h,g,d))
      f = chk_fold(~CtorDef,~List<&2,U32>,~Unit,~(_ => c => a => Con{chk_cd_sym(c),a}),Unit{},g,d)
      ca2(j,_ => ce6(e,t,Con{s,b},f))
def cfs(e: List<&2,Def>,+c: KB,+a: List<&2,U32>,+pt: List<&2,TypeDef>,+b: U32,
  +d: U32) -> String:
  match e:
    case Nil{}: ""
    case Con{h,t}: ca2(chu(c,a,pt,b,d,h),_ => cfs(t,c,a,pt,b,U32.add(d,1)))
def cht(+b: KB,g: List<&2,Def>,pt: List<&2,TypeDef>,f: U32) -> String:
  KB{_,_,_,_,_,_,c} = b
  h = U32.or(U32.or(Bool.to_u32(ca1(b,"U32",True{})),u32_sel(ca1(b,"F32",False{}),2,0)),
    U32.or(u32_sel(ca1(b,"Char",False{}),4,0),U32.or(u32_sel(ca1(b,"String",False{}),8,0),
    u32_sel(ca1(b,"List",False{}),16,0))))
  d = chk_fold(~TypeDef,~List<&2,U32>,~Unit,~(_ => i => +a =>
    cc7(List<&2,U32>,i,s => j => e => _ => Bool.pick(List<&2,U32>,
    Bool.and(p_is_nil(Param,j),Bool.not(e)),Con{s,a},a))),Unit{},c,Nil{})
  cfs(g,b,d,pt,h,f)
def cbg(+a: Bool,+d: List<&2,U32>,f: List<&2,Param>) -> Bool:
  match f:
    case Nil{}: False{}
    case Con{Param{_,Some{EAll{_,_}},b,c},t}: Bool.or(Bool.and(Bool.not(b),Bool.or(a,c)),cbg(a,d,t))
    case Con{Param{_,Some{EVar{e}},b,c},t}:
      Bool.or(Bool.and(Bool.not(b),Bool.and(Bool.or(a,c),b5k_chk_u32_mem(d,e))),cbg(a,d,t))
    case Con{_,t}: cbg(a,d,t)
def cdm(+a: Bool,+b: SymTab,+c: List<&2,U32>,e: List<&2,CtorDef>) -> Bool:
  match e:
    case Nil{}: False{}
    case Con{CtorDef{_,_,+d},t}: Bool.or(cbg(a,cbf(b,d,c),d),cdm(a,b,c,t))
def ca5(+d: Nat,+c: U32,g: List<&2,Expr>) -> String:
  match d g:
    case 0n _: ""
    case _ Nil{}: ""
    case 1n+f Con{EList{_},t}: Bool.pick(String,U32.is_ne(U32.and(c,1),0),ca5(f,c,t),
      "check: list literal requires List (import Base)")
    case 1n+f Con{EPair{a,b},t}: Bool.pick(String,U32.is_ne(U32.and(c,4),0),
      ca5(f,c,Con{a,Con{b,t}}),"check: tuple literal requires Sigma/Pair (import Base)")
    case 1n+f Con{ENum{v},t}: Bool.pick(String,Bool.or(U32.is_ne(U32.and(c,8),0),U32.is_le(v,1)),
      ca5(f,c,t),"check: numeric literal requires Nat/U32 (import Base)")
    case 1n+f Con{EOp{21,a,b},t}: Bool.pick(String,U32.is_ne(U32.and(c,2),0),
      ca5(f,c,Con{a,Con{b,t}}),"check: '!=' requires Empty (import Base)")
    case 1n+f Con{EAnn{EAll{_,_},ESet{}},t}: Bool.pick(String,U32.is_ne(U32.and(c,16),0),ca5(f,c,t),
      "check: inline exists '&' requires Exists (import Base)")
    case 1n+f Con{EApp{EAnn{_,ESet{}},_},t}: ca5(f,c,t)
    case 1n+f Con{e,t}: ca5(f,c,ccn(e,1,t))
def cf6(+b: SymTab,+a: List<&2,TypeDef>,i: List<&2,Def>) -> String:
  c = Bool.or(b5k_chk_has_tdef(b,a,"Sigma"),Bool.or(b5k_chk_has_tdef(b,a,"Pair"),
    b5k_chk_has_tdef(b,a,"Tuple")))
  e = Bool.or(b5k_chk_has_tdef(b,a,"Nat"),Bool.or(b5k_chk_has_tdef(b,a,"U32"),
    b5k_chk_has_tdef(b,a,"Word")))
  +j = U32.or(U32.or(Bool.to_u32(b5k_chk_has_tdef(b,a,"List")),
    u32_sel(b5k_chk_has_tdef(b,a,"Empty"),2,0)),U32.or(u32_sel(c,4,0),
    U32.or(u32_sel(e,8,0),u32_sel(b5k_chk_has_tdef(b,a,"Exists"),16,0))))
  Bool.pick(String,U32.is_eq(j,31),"",ccm(~Def,~U32,~(f => d => cf7(String,d,_ => _ => _ => g =>
    h => _ => Bool.pick(String,h,"",ca5(256n,f,[g])))),j,i))
def chq(+a: SymTab,d: Def) -> Bool:
  match d:
    case Def{_,e,b,c,False{},f}:
      Bool.or(String.eq(f,"@unsafe"),ca9(~SymTab,~(g => s =>
        b5k_chk_str_match(False{},["Array.join","Array.fork","Array.get_unchecked"],
        symtab_name(g,s))),2,U32.to_nat(256),a,Con{c,cco(e,cei(b,Nil{}))}))
    case _: False{}
def cf9(+a: SymTab,f: List<&2,TypeDef>,+e: List<&2,Def>) -> String:
  b = chk_any(~Def,~SymTab,~(c => d => String.eq(symtab_name(c,chk_def_sym(d)),"main")),a,e)
  chk_if(String,b,_ => "",_ => Bool.pick(String,Bool.or(chk_any(~Def,~SymTab,~(c => d => chq(c,d)),
    a,e),chk_any(~TypeDef,~SymTab,~(c => g => cc7(Bool,g,_ => h => _ => i =>
    ca9(~SymTab,~(c => s => b5k_chk_str_match(False{},["Array.join","Array.fork",
    "Array.get_unchecked"],symtab_name(c,s))),2,U32.to_nat(256),c,cco(h,cez(i,Nil{}))))),a,f)),
    "check: proof module relies on @unsafe",""))
def b5k_check_ex(e: Bool,+g: Book) -> CheckRes:
  Book{+a,+c,+h,+b} = g
  +pt = cb6_td(a)
  +j = ca2(ce6(b,a,Nil{},Nil{}),_ => ca2(ceb(c,False{},0,b,RVEmpty{}),_ =>
    ca2(ccm(~LawDef,~KP<SymTab,List<&2,Def>>,~(p => l =>
    ccd(SymTab,List<&2,Def>,String,p,f => q => chl(String,l,+s => _ => _ =>
    Bool.pick(String,chk_any(~Def,~U32,~(k => d => U32.is_eq(chk_def_sym(d),k)),s,q),"",
    "check: law without def (TODO): " ++ symtab_name(f,s))))),CP{b,c},h),_ =>
    ca2(ccm(~TypeDef,~SymTab,~(+f => n => cc7(String,n,s => i => m => o =>
    cai(cdm(m,f,cbf(f,i,Nil{}),o),symtab_name(f,s),": non-Data field in Data type"))),b,a),_ =>
    ca2(ccm(~TypeDef,~KP<SymTab,List<&2,TypeDef>>,~(p => n =>
    ccd(SymTab,List<&2,TypeDef>,String,p,+f => r => cc7(String,n,s => i => _ => o =>
    cai(cb6(U32.to_nat(256),f,r,cbf(f,i,Nil{}),cez(o,Nil{})),symtab_name(f,s),
    ": non-Data argument for Data-bounded type parameter")))),CP{b,pt},a),_ =>
    ca2(Bool.pick(String,e,"",cf6(b,a,c)),_ => ca2(cf9(b,a,c),_ => cht(cg2(a,c,h,b),c,pt,1))))))))
  CheckRes{String.is_empty(j),j,g}
