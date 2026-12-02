def opt_if(-A: Data,c: Bool,t: U32 -> A,f: U32 -> A) -> A: low_if(A,c,t,f)
def opt_maybe(-A: Data,-B: Data,m: Maybe<&2,A>,d: U32 -> B,f: A -> B) -> B:
  match m:
    case None{}: d(0)
    case Some{v}: f(v)
type CA<A: Data,B: Data> is Data:
  CA{a: A,b: B}
def bj(-A: Data,-B: Data,-R: Type,p: CA<A,B>,k: A -> B -> R) -> R:
  CA{a,b} = p
  k(a,b)
type CB<A: Data,B: Data,C: Data> is Data:
  CB{a: A,b: B,c: C}
def cq(-A: Data,-B: Data,-C: Data,-R: Type,t: CB<A,B,C>,k: A -> B -> C -> R) -> R:
  CB{a,b,c} = t
  k(a,b,c)
def wu(-A: Type,-B: Type,-R: Type,p: A & B,k: A -> B -> R) -> R:
  (a,b) = p
  k(a,b)
def opt_un_blk(-R: Type,b: IrBlock,k: U32 -> List<&2,IrOp> -> IrTerm -> R) -> R:
  IrBlock{id,ops,term} = b
  k(id,ops,term)
def opt_un_arm(-R: Type,a: IrSwitchArm,k: U32 -> U32 -> R) -> R:
  IrArm{tag,tgt} = a
  k(tag,tgt)
def opt_un_fn(-R: Type,f: IrFn,k: U32 -> String -> U32 -> U32 -> Bool -> Bool -> Bool -> List<&2,IrBlock> -> R) -> R:
  IrFn{fid,nm,ar,nr,esc,eff,is_m,blks} = f
  k(fid,nm,ar,nr,esc,eff,is_m,blks)
def ee(~S: Data,~f: U32 -> List<&2,IrOp> -> IrTerm -> S -> S,blks: List<&2,IrBlock>,+st: S) -> S:
  match blks:
    case Nil{}: st
    case Con{IrBlock{+id,+ops,+term},t}: ee(~S,~f,t,f(id,ops,term,st))
def opt_fold_blks(~E: Data,~S: Data,~f: E -> U32 -> List<&2,IrOp> -> IrTerm -> S -> S,+e: E,blks: List<&2,
  IrBlock>,+st: S) -> S:
  match blks:
    case Nil{}: st
    case Con{IrBlock{+id,+ops,+term},t}: opt_fold_blks(~E,~S,~f,e,t,f(e,id,ops,term,st))
def ew(~S: Data,~f: IrOp -> S -> S,blks: List<&2,IrBlock>,+st: S) -> S:
  ee(~S,~(_ => ops => _ => s => opt_foldl0(~IrOp,~S,~f,ops,s)),blks,st)
def d7(~E: Data,~S: Data,~f: E -> IrOp -> S -> S,+e: E,blks: List<&2,IrBlock>,+st: S) -> S:
  opt_fold_blks(~E,~S,~(ev => _ => ops => _ => s => opt_foldl(~IrOp,~E,~S,~f,ev,ops,s)),e,blks,st)
def hj(~E: Data,~p: E -> U32 -> List<&2,IrOp> -> IrTerm -> Bool,+e: E,blks: List<&2,IrBlock>) -> Bool:
  match blks:
    case Nil{}: True{}
    case Con{IrBlock{+id,+ops,+term},t}: Bool.and(p(e,id,ops,term),hj(~E,~p,e,t))
def g3(term: IrTerm) -> U32:
  match term:
    case TTailCall{cfid,_}: U32.add(cfid,1)
    case _: 0
def jg(term: IrTerm) -> U32:
  match term:
    case TJmp{_}: 1
    case TRet{_}: 2
    case TTailCall{_,_}: 3
    case TFail{_}: 5
    case _: 4
def e7(+m: U32Map,+k: U32) -> U32Map: um_set(m,k,U32.add(um_get(m,k),1))
def bg(+m: U32Map,+v: U32) -> U32:
  +got = um_get(m,v)
  Bool.pick(U32,U32.is_zero(got),v,U32.sub(got,1))
def c8(-A: Data,+defv: A,+id: U32,m: RaVec<A>) -> A:
  Bool.pick(A,U32.is_lt(id,1024),ra_vec_get(A,5n,defv,id,m),defv)
def opt_rv_put(-A: Data,ok: Bool,d: Nat,+id: U32,v: A,m: RaVec<A>) -> RaVec<A>:
  match ok:
    case True{}: ra_vec_set(A,d,id,v,m)
    case False{}: m
def ak(+bmap: RaVec<Maybe<&2,IrBlock>>,+id: U32) -> Maybe<&2,IrBlock>:
  c8(Maybe<&2,IrBlock>,None{},id,bmap)
def bz(+preds: U32Map,+id: U32,+tgt: U32) -> Bool:
  Bool.and(U32.is_lt(tgt,1024),Bool.and(U32.is_ne(tgt,id),U32.is_eq(um_get(preds,tgt),1)))
def iw(+preds: U32Map,+id: U32,+tb: U32,+fb: U32) -> Bool:
  Bool.and(U32.is_ne(tb,fb),Bool.and(bz(preds,id,tb),bz(preds,id,fb)))
type B4 is Data:
  FL{}
  ET{}
  E0{v: U32}
  DV{al: U32Map}
  FM{al: U32Map}
def ig(act: B4,+v: U32,+m: U32Map) -> U32Map:
  match act:
    case FL{}: e7(m,v)
    case ET{}: (+c = um_get(m,v); Bool.pick(U32Map,U32.is_zero(c),m,um_set(m,v,U32.sub(c,1))))
    case E0{val}: um_set(m,v,val)
    case DV{al}: (+a = um_get(al,v); Bool.pick(U32Map,U32.is_ne(a,0),um_set(m,U32.sub(a,1),1),m))
    case FM{al}: Bool.pick(U32Map,U32.is_ne(um_get(al,v),0),um_set(m,0,1),m)
def jh(+act: B4,xs: List<&2,U32>,m: U32Map) -> U32Map:
  opt_foldl(~U32,~B4,~U32Map,~(e => v => acc => ig(e,v,acc)),act,xs,m)
def du(xs: List<&2,U32>,m: U32Map) -> U32Map: jh(FL{},xs,m)
def ja(xs: List<&2,U32>,val: U32,m: U32Map) -> U32Map: jh(E0{val},xs,m)
type BQ is Data:
  DJ{m: U32Map}
  EF{base: U32}
  FN{ar: U32,d: U32}
  RMZero{jl: U32}
def cj(rm: BQ,+v: U32) -> U32:
  match rm:
    case DJ{m}: bg(m,v)
    case EF{b}: U32.add(b,v)
    case FN{ar,d}: Bool.pick(U32,U32.is_ge(v,ar),U32.add(v,d),v)
    case RMZero{jl}: Bool.pick(U32,U32.is_zero(v),jl,v)
def e9(+rm: BQ,xs: List<&2,U32>) -> List<&2,U32>:
  opt_mapl(~U32,~BQ,~U32,~(e => v => cj(e,v)),rm,xs)
def dy(rw: Bool,rm: BQ,+d: U32) -> U32: Bool.pick(U32,rw,cj(rm,d),d)
def nx(+rw: Bool,+rm: BQ,op: IrOp) -> IrOp:
  match op:
    case IConst{d,v}: IConst{dy(rw,rm,d),v}
    case IFlt{d,b}: IFlt{dy(rw,rm,d),b}
    case ICopy{d,s}: ICopy{dy(rw,rm,d),cj(rm,s)}
    case IBin{d,bop,a,b}: IBin{dy(rw,rm,d),bop,cj(rm,a),cj(rm,b)}
    case IUn{d,uop,s}: IUn{dy(rw,rm,d),uop,cj(rm,s)}
    case ICmp{d,cop,a,b}: ICmp{dy(rw,rm,d),cop,cj(rm,a),cj(rm,b)}
    case ICallDirect{d,fid,args}: ICallDirect{dy(rw,rm,d),fid,e9(rm,args)}
    case ICallClosure{d,fid,caps}: ICallClosure{dy(rw,rm,d),fid,e9(rm,caps)}
    case IApply{d,c,a}: IApply{dy(rw,rm,d),cj(rm,c),cj(rm,a)}
    case ICtor{d,cid,fs}: ICtor{dy(rw,rm,d),cid,e9(rm,fs)}
    case ITake{+ds,s}: ITake{Bool.pick(List<&2,U32>,rw,e9(rm,ds),ds),cj(rm,s)}
    case ITag{d,s}: ITag{dy(rw,rm,d),cj(rm,s)}
    case IKeep{d,s}: IKeep{dy(rw,rm,d),cj(rm,s)}
    case ISink{s}: ISink{cj(rm,s)}
    case IReuse{d,sl,cid,fs}: IReuse{dy(rw,rm,d),cj(rm,sl),cid,e9(rm,fs)}
    case IStatic{d,idx}: IStatic{dy(rw,rm,d),idx}
    case IArrOp{+ds,aop,args}: IArrOp{Bool.pick(List<&2,U32>,rw,e9(rm,ds),ds),aop,e9(rm,args)}
    case IAlloca{d,w}: IAlloca{dy(rw,rm,d),w}
    case ILoad{d,b,off}: ILoad{dy(rw,rm,d),cj(rm,b),off}
    case IStore{b,off,v}: IStore{cj(rm,b),off,cj(rm,v)}
    case IMutField{o,idx,v}: IMutField{cj(rm,o),idx,cj(rm,v)}
    case ILut{d,iv,dv,vs}: ILut{dy(rw,rm,d),cj(rm,iv),dv,vs}
    case IFail{c}: IFail{c}
def opt_op_dst1(op: IrOp) -> U32:
  match op:
    case IConst{d,_}: U32.add(d,1)
    case IFlt{d,_}: U32.add(d,1)
    case ICopy{d,_}: U32.add(d,1)
    case IBin{d,_,_,_}: U32.add(d,1)
    case IUn{d,_,_}: U32.add(d,1)
    case ICmp{d,_,_,_}: U32.add(d,1)
    case ICallDirect{d,_,_}: U32.add(d,1)
    case ICallClosure{d,_,_}: U32.add(d,1)
    case IApply{d,_,_}: U32.add(d,1)
    case ICtor{d,_,_}: U32.add(d,1)
    case ITag{d,_}: U32.add(d,1)
    case IKeep{d,_}: U32.add(d,1)
    case IReuse{d,_,_,_}: U32.add(d,1)
    case IStatic{d,_}: U32.add(d,1)
    case IAlloca{d,_}: U32.add(d,1)
    case ILoad{d,_,_}: U32.add(d,1)
    case ILut{d,_,_,_}: U32.add(d,1)
    case _: 0
def opt_op_dsts(op: IrOp) -> List<&2,U32>:
  match op:
    case ITake{ds,_}: ds
    case IArrOp{ds,_,_}: ds
    case o: (+d1 = opt_op_dst1(o); Bool.pick(List<&2,U32>,U32.is_zero(d1),Nil{},Con{U32.sub(d1,1),Nil{}}))
def opt_op_uses_list(op: IrOp) -> List<&2,U32>:
  match op:
    case ICopy{_,s}: [s]
    case IBin{_,_,l,r}: [l,r]
    case IUn{_,_,s}: [s]
    case ICmp{_,_,l,r}: [l,r]
    case ICallDirect{_,_,args}: args
    case ICallClosure{_,_,caps}: caps
    case IApply{_,c,a}: [c,a]
    case ICtor{_,_,fs}: fs
    case ITake{_,s}: [s]
    case ITag{_,s}: [s]
    case IKeep{_,s}: [s]
    case ISink{s}: [s]
    case IReuse{_,sl,_,fs}: Con{sl,fs}
    case IArrOp{_,_,args}: args
    case ILoad{_,b,_}: [b]
    case IStore{b,_,v}: [b,v]
    case IMutField{o,_,v}: [o,v]
    case ILut{_,iv,_,_}: [iv]
    case _: Nil{}
def opt_term_uses_list(term: IrTerm) -> List<&2,U32>:
  match term:
    case TBr{c,_,_}: [c]
    case TSwitch{s,_,_}: [s]
    case TRet{v}: [v]
    case TTailCall{_,args}: args
    case _: Nil{}
def fx(+act: B4,op: IrOp,+m: U32Map) -> U32Map:
  match op:
    case IKeep{+d,+s}: Bool.pick(U32Map,U32.is_eq(d,s),m,ig(act,d,m))
    case o: jh(act,opt_op_dsts(o),m)
def g7(op: IrOp,m: U32Map) -> U32Map: fx(FL{},op,m)
def c9(op: IrOp,m: U32Map) -> U32Map: fx(E0{0},op,m)
def lg(+act: B4,op: IrOp,m: U32Map) -> U32Map: jh(act,opt_op_uses_list(op),m)
def g6(op: IrOp,m: U32Map) -> U32Map: lg(FL{},op,m)
def lj(op: IrOp) -> U32:
  match op:
    case IConst{d,_}: U32.add(d,1)
    case IFlt{d,_}: U32.add(d,1)
    case ICopy{d,_}: U32.add(d,1)
    case IBin{d,_,_,_}: U32.add(d,1)
    case IUn{d,_,_}: U32.add(d,1)
    case ICmp{d,_,_,_}: U32.add(d,1)
    case ITag{d,_}: U32.add(d,1)
    case ICtor{d,_,Nil{}}: U32.add(d,1)
    case ILut{d,_,_,_}: U32.add(d,1)
    case _: 0
def ai(+aaw: U32Map,+ar: U32,+r: U32) -> Bool:
  +dc = um_get(aaw,r)
  Bool.pick(Bool,U32.is_lt(r,ar),U32.is_zero(dc),U32.is_le(dc,1))
def ii(+aaw: U32Map,+ar: U32,xs: List<&2,U32>) -> Bool:
  opt_alll2(~U32,~U32Map,~U32,~(d => a => r => ai(d,a,r)),aaw,ar,xs)
def ez(xs: List<&2,IrOp>) -> Bool:
  match xs:
    case Nil{}: True{}
    case _: False{}
def zl(+a0: U32,+al: U32Map,+sc: U32Map,+op: IrOp) -> Bool:
  match op:
    case IArrOp{Con{+d,Nil{}},71,Con{vc,Con{vv,Nil{}}}}:
      Bool.and(U32.is_zero(um_get(al,vc)),
        Bool.and(U32.is_zero(um_get(al,vv)),Bool.or(U32.is_eq(d,a0),U32.is_zero(um_get(al,d)))))
    case IArrOp{Con{+da,Con{+dv,Nil{}}},72,Con{+a,Con{+i,Nil{}}}}:
      Bool.and(U32.is_zero(um_get(al,i)),Bool.and(U32.is_zero(um_get(al,dv)),U32.is_eq(um_get(al,da),um_get(al,a))))
    case IArrOp{Con{+dv,Nil{}},78,Con{_,Con{+i,Nil{}}}}: Bool.and(U32.is_zero(um_get(al,i)),U32.is_zero(um_get(al,dv)))
    case IArrOp{Con{+da,Nil{}},+aop,Con{+a,Con{+i,Con{+v,Nil{}}}}}:
      Bool.and(U32.is_zero(um_get(al,i)),Bool.and(U32.is_zero(um_get(al,v)),
        Bool.and(U32.is_eq(um_get(al,da),um_get(al,a)),Bool.or(U32.is_zero(um_get(al,a)),
        Bool.and(Bool.or(U32.is_eq(aop,73),U32.is_eq(aop,79)),U32.is_eq(um_get(sc,v),1))))))
    case IArrOp{Con{+da,Con{+dold,Nil{}}},74,Con{+a,Con{+i,Con{+v,Nil{}}}}}:
      Bool.and(U32.is_zero(um_get(al,i)),Bool.and(U32.is_zero(um_get(al,v)),Bool.and(U32.is_zero(um_get(al,dold)),
        Bool.and(U32.is_eq(um_get(al,da),um_get(al,a)),Bool.or(U32.is_zero(um_get(al,a)),U32.is_eq(um_get(sc,v),1))))))
    case ICopy{d,s}: U32.is_eq(um_get(al,d),um_get(al,s))
    case ISink{_}: True{}
    case +other: U32.is_zero(um_get(fx(FM{al},other,lg(FM{al},other,UM0{})),0))
type BZ is Data:
  D3{leaf: Bool,fid: U32}
  C6{aa3: Bool}
  DA{}
  DU{}
  FZ{}
  DZ{}
  FI{}
  EU{}
  FD{rds: U32Map}
  F7{a0: U32,al: U32Map,sc: U32Map}
  EL{fid: U32}
  EN{ex: U32Map}
  F6{cid: U32}
  DT{}
  DI{rp: U32,allow_tag: Bool}
  F0{rp: U32}
def wx(p: BZ,op: IrOp) -> Bool:
  match p op:
    case D3{leaf,fid} ICallDirect{_,cfid,_}: Bool.and(Bool.not(leaf),U32.is_ne(cfid,fid))
    case D3{leaf,_} ICallClosure{_,_,_}: Bool.not(leaf)
    case D3{leaf,_} IApply{_,_,_}: Bool.not(leaf)
    case C6{_} ICallDirect{_,_,_}: False{}
    case C6{_} ICallClosure{_,_,_}: False{}
    case C6{_} IApply{_,_,_}: False{}
    case C6{aa3} IArrOp{_,_,_}: aa3
    case C6{aa3} ICtor{_,_,_}: aa3
    case C6{_} ITake{_,_}: False{}
    case C6{_} IReuse{_,_,_,_}: False{}
    case DA{} IConst{_,_}: True{}
    case DA{} ICopy{_,_}: True{}
    case DA{} IBin{_,_,_,_}: True{}
    case DA{} IUn{_,_,_}: True{}
    case DA{} ICmp{_,_,_,_}: True{}
    case DA{} ILut{_,_,_,_}: True{}
    case DA{} _: False{}
    case DU{} _: U32.is_ne(lj(op),0)
    case FZ{} ICtor{_,_,_}: False{}
    case DZ{} IArrOp{_,aop,_}: U32.is_ge(aop,1000)
    case DZ{} ICallDirect{_,_,_}: False{}
    case DZ{} ICallClosure{_,_,_}: False{}
    case DZ{} IApply{_,_,_}: False{}
    case FI{} IArrOp{_,_,_}: False{}
    case EU{} IAlloca{_,_}: False{}
    case FD{+rds} IBin{_,_,l,r}: Bool.and(U32.is_zero(um_get(rds,l)),U32.is_zero(um_get(rds,r)))
    case F7{a0,al,sc} _: zl(a0,al,sc,op)
    case EL{fid} ICallDirect{_,cfid,_}: U32.is_ne(cfid,fid)
    case EN{+ex} ICopy{d,s}: U32.is_eq(Bool.to_u32(U32.is_ne(um_get(ex,d),0)),Bool.to_u32(U32.is_ne(um_get(ex,s),0)))
    case EN{+ex} IKeep{d,s}: U32.is_eq(Bool.to_u32(U32.is_ne(um_get(ex,d),0)),Bool.to_u32(U32.is_ne(um_get(ex,s),0)))
    case F6{c0} ICtor{_,c,_}: U32.is_ne(c,c0)
    case DT{} IConst{_,_}: True{}
    case DT{} ICmp{_,_,_,_}: True{}
    case DT{} ITag{_,_}: True{}
    case DT{} _: False{}
    case DI{_,True{}} ITag{_,_}: True{}
    case DI{_,True{}} ITake{_,_}: True{}
    case DI{_,_} ISink{_}: True{}
    case DI{rp,_} o: opt_alll(~U32,~U32,~(r => u => U32.is_ne(u,r)),rp,opt_op_uses_list(o))
    case F0{rp} ISink{s}: U32.is_ne(s,rp)
    case _ _: True{}
def dq(+p: BZ,ops: List<&2,IrOp>) -> Bool:
  opt_alll(~IrOp,~BZ,~(e => op => wx(e,op)),p,ops)
def dz(+p: BZ,blks: List<&2,IrBlock>) -> Bool:
  opt_alll(~IrBlock,~BZ,~(e => b => opt_un_blk(Bool,b,_ => ops => _ => dq(e,ops))),p,blks)
type BW is Data:
  ER{}
  GP{}
  E5{aay: U32Map}
  F3{aaw: U32Map,ar: U32}
  D2{poison: Bool}
  D8{aaw: U32Map,ar: U32}
  F4{}
  E6{aa6: U32,sc: U32Map,orig: U32Map}
  GI{}
  GM{aaw: U32Map,km: U32Map,ar: U32}
  GU{}
  GZ{aaw: U32Map,ar: U32}
  E9{aaw: U32Map,ar: U32}
  FR{}
  DR{arm: U32Map,aaz: U32Map,aa1: U32Map}
  FW{}
  EG{}
  FH{}
  FA{al: U32Map}
  EJ{}
  GL{}
  GG{aaw: U32Map,ar: U32}
  D7{}
  F1{aaw: U32Map,ar: U32}
def cz(+m: U32Map,+d: U32) -> U32Map: Bool.pick(U32Map,U32.is_zero(um_get(m,d)),um_set(m,d,1),m)
def xh(+aay: U32Map,op: IrOp,+m: U32Map) -> U32Map:
  match op:
    case IConst{d,_}: cz(m,d)
    case IFlt{d,_}: cz(m,d)
    case IBin{d,_,_,_}: cz(m,d)
    case IUn{d,_,_}: cz(m,d)
    case ICmp{d,_,_,_}: cz(m,d)
    case ITag{d,_}: cz(m,d)
    case ILut{d,_,_,_}: cz(m,d)
    case ICallDirect{+d,fid,_}: Bool.pick(U32Map,U32.is_ne(um_get(aay,fid),0),cz(m,d),um_set(m,d,2))
    case ICallClosure{d,_,_}: um_set(m,d,3)
    case IApply{d,_,_}: um_set(m,d,2)
    case ICtor{d,_,_}: um_set(m,d,3)
    case ITake{ds,_}: ja(ds,2,m)
    case IReuse{d,_,_,_}: um_set(m,d,3)
    case IStatic{d,_}: um_set(m,d,3)
    case IArrOp{Con{r0,Con{r1,Nil{}}},75,_}: cz(um_set(m,r0,3),r1)
    case IArrOp{ds,_,_}: ja(ds,2,m)
    case IAlloca{d,_}: um_set(m,d,3)
    case ILoad{d,_,_}: um_set(m,d,2)
    case _: m
def p5(poison: Bool,+d: U32,s: U32,+m: U32Map) -> U32Map:
  match poison:
    case False{}: Bool.pick(U32Map,Bool.and(U32.is_zero(um_get(m,d)),U32.is_eq(um_get(m,s),1)),um_set(m,d,1),m)
    case True{}: Bool.pick(U32Map,U32.is_ne(um_get(m,s),1),um_set(m,d,2),m)
def zg(+aaw: U32Map,+ar: U32,op: IrOp,+m: U32Map) -> U32Map:
  match op:
    case IBin{_,0,+a,+b}:
      +ma = um_get(m,a)
      +mb = um_get(m,b)
      +m1 = Bool.pick(U32Map,Bool.and(U32.is_eq(mb,1),Bool.and(U32.is_ne(ma,1),ai(aaw,ar,a))),um_set(m,a,1),m)
      Bool.pick(U32Map,Bool.and(U32.is_eq(ma,1),Bool.and(U32.is_ne(mb,1),ai(aaw,ar,b))),um_set(m1,b,1),m1)
    case IBin{_,+bop,+a,+b}:
      Bool.pick(U32Map,
        Bool.or(Bool.and(U32.is_ge(bop,1),U32.is_le(bop,9)),Bool.or(U32.is_eq(bop,15),U32.is_eq(bop,16))),
        um_set(um_set(m,a,1),b,1),m)
    case IUn{_,+uop,+s}: Bool.pick(U32Map,U32.is_le(uop,1),um_set(m,s,1),m)
    case ICmp{_,+cop,+a,+b}:
      Bool.pick(U32Map,Bool.and(U32.is_ge(cop,2),
        Bool.and(U32.is_le(cop,5),Bool.and(U32.is_ne(um_get(m,a),3),U32.is_ne(um_get(m,b),3)))),
        um_set(um_set(m,a,1),b,1),m)
    case ICopy{d,+s}: Bool.pick(U32Map,Bool.and(U32.is_eq(um_get(m,d),1),U32.is_ne(um_get(m,s),3)),um_set(m,s,1),m)
    case IKeep{d,+s}: Bool.pick(U32Map,Bool.and(U32.is_eq(um_get(m,d),1),U32.is_ne(um_get(m,s),3)),um_set(m,s,1),m)
    case _: m
def o5(+aaw: U32Map,+ar: U32,+d: U32,s: U32,+m0: U32Map) -> U32Map:
  +os = um_get(m0,s)
  Bool.pick(U32Map,Bool.and(U32.is_ne(os,0),Bool.and(U32.is_ge(d,ar),U32.is_eq(um_get(aaw,d),1))),um_set(m0,d,os),m0)
def opt_map_ops_rm(+rw: Bool,+rm: BQ,ops: List<&2,IrOp>) -> List<&2,IrOp>:
  opt_mapl2(~IrOp,~Bool,~BQ,~IrOp,~(w => r => op => nx(w,r,op)),rw,rm,ops)
def m3(+fid: U32,+idx: U32) -> U32: U32.or(U32.shln(fid,6n),idx)
def ny(+fid: U32,+psc: U32Map,n: Nat,+idx: U32,m: U32Map) -> U32Map:
  match n:
    case 0n: m
    case 1n+p:
      ok = Bool.and(U32.is_lt(fid,2048),Bool.and(U32.is_lt(idx,64),U32.is_eq(um_get(psc,m3(fid,idx)),1)))
      ny(fid,psc,p,U32.add(idx,1),um_set(m,idx,Bool.pick(U32,ok,1,2)))
def c7(+sm: Bool,+sc: U32Map,ops: List<&2,IrOp>,+cm: U32Map,+acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match ops:
    case Nil{}: b5k_list_rev(IrOp,acc)
    case Con{IKeep{+d,+s},t}:
      acc1 = Bool.pick(List<&2,IrOp>,U32.is_eq(um_get(sc,s),1),
        Bool.pick(List<&2,IrOp>,U32.is_eq(d,s),acc,Con{ICopy{d,s},acc}),Con{IKeep{d,s},acc})
      c7(sm,sc,t,Bool.pick(U32Map,sm,um_set(cm,d,0),cm),acc1)
    case Con{ISink{+s},t}: c7(sm,sc,t,cm,Bool.pick(List<&2,IrOp>,U32.is_eq(um_get(sc,s),1),acc,Con{ISink{s},acc}))
    case Con{ITag{+d,+s},t}:
      c7(sm,sc,t,Bool.pick(U32Map,sm,um_set(cm,d,0),cm),
        Con{Bool.pick(IrOp,U32.is_eq(um_get(sc,s),1),IConst{d,0},ITag{d,s}),acc})
    case Con{ICmp{+d,+cop,+a,+b},t}:
      disj = Bool.and(sm,Bool.and(U32.is_le(cop,1),
        Bool.or(Bool.and(U32.is_eq(um_get(sc,a),1),U32.is_ne(um_get(cm,b),0)),
        Bool.and(U32.is_eq(um_get(sc,b),1),U32.is_ne(um_get(cm,a),0)))))
      c7(sm,sc,t,Bool.pick(U32Map,sm,um_set(cm,d,0),cm),Con{Bool.pick(IrOp,disj,IConst{d,cop},ICmp{d,cop,a,b}),acc})
    case Con{ICtor{+d,cid,fs},t}: c7(sm,sc,t,Bool.pick(U32Map,sm,um_set(cm,d,1),cm),Con{ICtor{d,cid,fs},acc})
    case Con{IReuse{+d,sl,cid,fs},t}: c7(sm,sc,t,Bool.pick(U32Map,sm,um_set(cm,d,1),cm),Con{IReuse{d,sl,cid,fs},acc})
    case Con{IArrOp{+ds,73,Con{a,Con{i,Con{+v,Nil{}}}}},t}:
      c7(sm,sc,t,Bool.pick(U32Map,sm,ja(ds,0,cm),cm),
        Con{IArrOp{ds,Bool.pick(U32,Bool.and(sm,U32.is_eq(um_get(sc,v),1)),79,73),[a,i,v]},acc})
    case Con{+op,t}: c7(sm,sc,t,Bool.pick(U32Map,sm,c9(op,cm),cm),Con{op,acc})
def d9(n: Nat,+idx: U32,m: U32Map) -> U32Map:
  match n:
    case 0n: m
    case 1n+p: d9(p,U32.add(idx,1),um_set(m,idx,U32.add(idx,1)))
def ly(+aax: U32,+cfid: U32,+sc: U32Map,+orig: U32Map,args: List<&2,U32>,+idx: U32,+obs: U32Map) -> U32Map:
  match args:
    case Nil{}: obs
    case Con{+a,t}:
      is_self_pass = Bool.and(U32.is_eq(cfid,aax),U32.is_eq(um_get(orig,a),U32.add(idx,1)))
      ok_range = Bool.and(U32.is_lt(cfid,2048),U32.is_lt(idx,64))
      +k = m3(cfid,idx)
      +cur = um_get(obs,k)
      +nv = Bool.pick(U32,U32.is_eq(um_get(sc,a),1),Bool.pick(U32,U32.is_zero(cur),1,cur),2)
      ly(aax,cfid,sc,orig,t,U32.add(idx,1),
        Bool.pick(U32Map,Bool.and(ok_range,Bool.not(is_self_pass)),um_set(obs,k,nv),obs))
type CR is Data:
  CR{aay: U32Map,psc: U32Map,chg: Bool}
def kj(+fid: U32,+obs: U32Map,n: Nat,+idx: U32,aay: U32Map,+psc: U32Map,chg: Bool) -> CR:
  match n:
    case 0n: CR{aay,psc,chg}
    case 1n+p:
      +k = m3(fid,idx)
      +prom = Bool.and(U32.is_lt(idx,64),Bool.and(U32.is_zero(um_get(psc,k)),U32.is_eq(um_get(obs,k),1)))
      kj(fid,obs,p,U32.add(idx,1),aay,Bool.pick(U32Map,prom,um_set(psc,k,1),psc),Bool.or(chg,prom))
def nq(+bad: U32Map,+obs: U32Map,fns: List<&2,IrFn>,st: CR) -> CR:
  match fns st:
    case Nil{} _: st
    case Con{IrFn{+fid,_,+ar,_,_,_,_,_},t} CR{+aay,+psc,+chg}:
      st1 = low_if(CR,U32.is_zero(um_get(bad,fid)),_ => kj(fid,obs,U32.to_nat(U32.min(ar,64)),0,aay,psc,chg),
        _ => CR{aay,psc,chg})
      nq(bad,obs,t,st1)
def iy(blks: List<&2,IrBlock>,+m: U32Map) -> U32Map:
  match blks:
    case Nil{}: m
    case Con{IrBlock{_,Con{IBin{+t2,0,+va,_},Con{ICopy{+dst,+s},Nil{}}},TJmp{_}},t}:
      +oa = um_get(m,va)
      ok = Bool.and(U32.is_eq(t2,s),Bool.and(U32.is_ne(oa,0),U32.is_zero(um_get(m,dst))))
      iy(t,Bool.pick(U32Map,ok,um_set(m,dst,oa),m))
    case Con{_,t}: iy(t,m)
def aaa(+bad: U32Map,+fns: List<&2,IrFn>,acz: U32Map,sc: CR) -> CR:
  match sc:
    case CR{ret1,obs1,chg1}: nq(bad,obs1,fns,CR{ret1,acz,chg1})
type BT is Data:
  D6{}
  EM{vreg: U32,fs: List<&2,U32>}
def hq(ops: List<&2,IrOp>,+cids: U32Map,+acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match ops:
    case Nil{}: b5k_list_rev(IrOp,acc)
    case Con{ICtor{+d,+cid,fs},t}: hq(t,um_set(cids,d,U32.add(cid,1)),Con{ICtor{d,cid,fs},acc})
    case Con{IReuse{+d,sl,+cid,fs},t}: hq(t,um_set(cids,d,U32.add(cid,1)),Con{IReuse{d,sl,cid,fs},acc})
    case Con{ITag{+d,+s},t}:
      +got = um_get(cids,s)
      hq(t,um_set(cids,d,0),Con{Bool.pick(IrOp,U32.is_ne(got,0),IConst{d,U32.sub(got,1)},ITag{d,s}),acc})
    case Con{IArrOp{Con{+r0,Con{+r1,Nil{}}},72,Con{+a,Con{+i,Nil{}}}},t}:
      acc1 = Bool.pick(List<&2,IrOp>,U32.is_ne(r1,a),Con{ICopy{r0,a},Con{IArrOp{[r1],78,[a,i]},acc}},
        Con{IArrOp{[r0,r1],72,[a,i]},acc})
      hq(t,c9(IArrOp{[r0,r1],72,[a,i]},cids),acc1)
    case Con{+op,t}: hq(t,c9(op,cids),Con{op,acc})
def ed(ds: List<&2,U32>,fs: List<&2,U32>,acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match ds fs:
    case Con{d,dt} Con{f,ft}: ed(dt,ft,Con{ICopy{d,f},acc})
    case _ _: acc
def je(fs: List<&2,U32>,acc: List<&2,IrOp>) -> List<&2,IrOp>:
  opt_foldl0(~U32,~List<&2,IrOp>,~(f => a => Con{ISink{f},a}),fs,acc)
type CJ is Data:
  CJ{ops_rev: List<&2,IrOp>,aa2: U32Map}
def gw(+aa2: U32Map,ops_rev: List<&2,IrOp>,+acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match ops_rev:
    case Nil{}: acc
    case Con{ICtor{+d,cid,fs},t}:
      gw(aa2,t,Bool.pick(List<&2,IrOp>,U32.is_ne(um_get(aa2,d),0),acc,Con{ICtor{d,cid,fs},acc}))
    case Con{op,t}: gw(aa2,t,Con{op,acc})
def zy(ce: BT,+ds: List<&2,U32>,+s: U32,+aa2: U32Map,+acc: List<&2,IrOp>) -> CJ:
  match ce:
    case EM{v,+fs}:
      +ok = Bool.and(U32.is_eq(v,s),U32.is_eq(b5k_u32_list_len(ds),b5k_u32_list_len(fs)))
      CJ{Bool.pick(List<&2,IrOp>,ok,ed(ds,fs,acc),Con{ITake{ds,s},acc}),Bool.pick(U32Map,ok,um_set(aa2,s,1),aa2)}
    case D6{}: CJ{Con{ITake{ds,s},acc},aa2}
def zs(ce: BT,+s: U32,+aa2: U32Map,+acc: List<&2,IrOp>) -> CJ:
  match ce:
    case EM{v,fs}:
      +ok = U32.is_eq(v,s)
      CJ{Bool.pick(List<&2,IrOp>,ok,je(fs,acc),Con{ISink{s},acc}),Bool.pick(U32Map,ok,um_set(aa2,s,1),aa2)}
    case D6{}: CJ{Con{ISink{s},acc},aa2}
def iu(+aaw: U32Map,+uses: U32Map,+ar: U32,ops: List<&2,IrOp>,+abx: RaVec<BT>,st: CJ) -> CJ:
  match ops st:
    case Nil{} _: st
    case Con{ICtor{+d,cid,+fs},t} CJ{acc,aa2}:
      iu(aaw,uses,ar,t,opt_rv_put(BT,Bool.and(U32.is_lt(d,4096),Bool.and(U32.is_eq(um_get(aaw,d),1),
          Bool.and(U32.is_eq(um_get(uses,d),1),ii(aaw,ar,fs)))),6n,d,EM{d,fs},abx),CJ{Con{ICtor{d,cid,fs},acc},aa2})
    case Con{ITake{ds,+s},t} CJ{acc,aa2}: iu(aaw,uses,ar,t,abx,zy(ra_vec_get(BT,6n,D6{},s,abx),ds,s,aa2,acc))
    case Con{ISink{+s},t} CJ{acc,aa2}: iu(aaw,uses,ar,t,abx,zs(ra_vec_get(BT,6n,D6{},s,abx),s,aa2,acc))
    case Con{op,t} CJ{acc,aa2}: iu(aaw,uses,ar,t,abx,CJ{Con{op,acc},aa2})
def vj(id: U32,term: IrTerm,r: CJ) -> IrBlock:
  match r:
    case CJ{rev,aa2}: IrBlock{id,gw(aa2,rev,Nil{}),term}
def zq(+op: U32,+a: U32,+b: U32) -> U32:
  match op:
    case 0: U32.add(a,b)
    case 1: U32.sub(a,b)
    case 2: U32.mul(a,b)
    case 3: Bool.pick(U32,U32.is_zero(b),0,U32.div(a,b))
    case 4: Bool.pick(U32,U32.is_zero(b),a,U32.mod(a,b))
    case 5: U32.and(a,b)
    case 6: U32.or(a,b)
    case 7: U32.xor(a,b)
    case 8: U32.shln(a,U32.to_nat(b))
    case 15: U32.sub(a,b)
    case 16: U32.or(U32.shln(a,U32.to_nat(b)),U32.shrn(a,U32.to_nat(U32.sub(32,b))))
    case _: U32.shrn(a,U32.to_nat(b))
def zu(op: U32,a: U32,b: U32) -> U32:
  match op:
    case 0: Bool.to_u32(U32.is_eq(a,b))
    case 1: Bool.to_u32(U32.is_ne(a,b))
    case 2: Bool.to_u32(U32.is_lt(a,b))
    case 3: Bool.to_u32(U32.is_le(a,b))
    case 4: Bool.to_u32(U32.is_gt(a,b))
    case _: Bool.to_u32(U32.is_ge(a,b))
def ym(fuel: Nat,+x: U32,+acc: U32) -> U32:
  match fuel:
    case 0n: acc
    case 1n+p: Bool.pick(U32,U32.is_le(x,1),acc,ym(p,U32.shr(x),U32.add(acc,1)))
def ph(+c: U32) -> U32:
  Bool.pick(U32,Bool.and(U32.is_ge(c,2),Bool.and(U32.is_le(c,1073741824),U32.is_zero(U32.and(c,U32.sub(c,1))))),
    ym(31n,c,0),0)
type CD is Data:
  CD{has: U32Map,val: U32Map,nregs: U32,ops_rev: List<&2,IrOp>}
def cy(has: U32Map,val: U32Map,nr: U32,rev: List<&2,IrOp>,+d: U32,+v: U32) -> CD:
  CD{um_set(has,d,1),um_set(val,d,v),nr,Con{IConst{d,v},rev}}
def jz(has: U32Map,val: U32Map,nr: U32,rev: List<&2,IrOp>,+d: U32,+bits: U32) -> CD:
  CD{um_set(has,d,2),um_set(val,d,bits),nr,Con{IFlt{d,bits},rev}}
def dj(+has: U32Map,+val: U32Map,nr: U32,rev: List<&2,IrOp>,+d: U32,+s: U32) -> CD:
  CD{um_set(has,d,um_get(has,s)),um_set(val,d,um_get(val,s)),nr,Con{ICopy{d,s},rev}}
def ro(has: U32Map,val: U32Map,+nr: U32,rev: List<&2,IrOp>,+d: U32,sop: U32,x: U32,imm: U32) -> CD:
  CD{um_set(has,d,0),val,U32.add(nr,1),Con{IBin{d,sop,x,nr},Con{IConst{nr,imm},rev}}}
def o9(+is_rhs: Bool,+has: U32Map,+val: U32Map,+nr: U32,+rev: List<&2,IrOp>,+d: U32,+op: U32,
  +a: U32,+b: U32,+x: U32,+c: U32) -> CD:
  match op:
    case 0: Bool.pick(CD,U32.is_zero(c),dj(has,val,nr,rev,d,x),CD{um_set(has,d,0),val,nr,Con{IBin{d,0,a,b},rev}})
    case 1:
      Bool.pick(CD,U32.is_zero(c),Bool.pick(CD,is_rhs,dj(has,val,nr,rev,d,a),
        CD{um_set(has,d,0),val,nr,Con{IUn{d,0,b},rev}}),CD{um_set(has,d,0),val,nr,Con{IBin{d,1,a,b},rev}})
    case 2:
      +p2 = ph(c)
      Bool.pick(CD,U32.is_zero(c),cy(has,val,nr,rev,d,0),Bool.pick(CD,U32.is_eq(c,1),dj(has,val,nr,rev,d,x),
        Bool.pick(CD,U32.is_ne(p2,0),ro(has,val,nr,rev,d,B5K_OP_SHL(),x,p2),
        CD{um_set(has,d,0),val,nr,Con{IBin{d,2,a,b},rev}})))
    case 3:
      +p2 = ph(c)
      Bool.pick(CD,Bool.and(is_rhs,U32.is_eq(c,1)),dj(has,val,nr,rev,d,a),
        Bool.pick(CD,Bool.and(is_rhs,U32.is_ne(p2,0)),ro(has,val,nr,rev,d,B5K_OP_SHR(),a,p2),
        CD{um_set(has,d,0),val,nr,Con{IBin{d,3,a,b},rev}}))
    case 4:
      +p2 = ph(c)
      +is255 = Bool.and(is_rhs,Bool.and(U32.is_ge(c,15),Bool.and(U32.is_le(c,85),U32.is_zero(U32.mod(255,c)))))
      Bool.pick(CD,Bool.and(is_rhs,U32.is_eq(c,1)),cy(has,val,nr,rev,d,0),Bool.pick(CD,Bool.and(is_rhs,U32.is_ne(p2,0)),
        ro(has,val,nr,rev,d,B5K_OP_AND(),a,U32.sub(c,1)),low_if(CD,is255,_ => (
          o1 : List<&2,IrOp> = Con{IBin{U32.add(nr,4),0,U32.add(nr,1),U32.add(nr,3)},
            Con{IBin{U32.add(nr,3),9,a,U32.add(nr,2)},
            Con{IConst{U32.add(nr,2),16},Con{IBin{U32.add(nr,1),5,a,nr},Con{IConst{nr,65535},rev}}}}};
          o2 : List<&2,IrOp> = Con{IBin{U32.add(nr,9),0,U32.add(nr,6),U32.add(nr,8)},
            Con{IBin{U32.add(nr,8),9,U32.add(nr,4),U32.add(nr,7)},Con{IConst{U32.add(nr,7),8},
            Con{IBin{U32.add(nr,6),5,U32.add(nr,4),U32.add(nr,5)},Con{IConst{U32.add(nr,5),255},o1}}}}};
          o3 : List<&2,IrOp> = Con{IBin{d,1,U32.add(nr,9),U32.add(nr,13)},Con{IBin{U32.add(nr,13),2,U32.add(nr,12),b},
            Con{IBin{U32.add(nr,12),9,U32.add(nr,11),U32.add(nr,2)},
            Con{IBin{U32.add(nr,11),2,U32.add(nr,9),U32.add(nr,10)},
            Con{IConst{U32.add(nr,10),U32.div(U32.add(65535,c),c)},o2}}}}};
          CD{um_set(has,d,0),val,U32.add(nr,14),o3}),_ => CD{um_set(has,d,0),val,nr,Con{IBin{d,4,a,b},rev}})))
    case 5:
      Bool.pick(CD,U32.is_zero(c),cy(has,val,nr,rev,d,0),Bool.pick(CD,U32.is_eq(c,4294967295),dj(has,val,nr,rev,d,x),
        CD{um_set(has,d,0),val,nr,Con{IBin{d,5,a,b},rev}}))
    case 6:
      Bool.pick(CD,U32.is_zero(c),dj(has,val,nr,rev,d,x),
        Bool.pick(CD,U32.is_eq(c,4294967295),cy(has,val,nr,rev,d,4294967295),
        CD{um_set(has,d,0),val,nr,Con{IBin{d,6,a,b},rev}}))
    case 7:
      Bool.pick(CD,U32.is_zero(c),dj(has,val,nr,rev,d,x),
        Bool.pick(CD,U32.is_eq(c,4294967295),CD{um_set(has,d,0),val,nr,Con{IUn{d,1,x},rev}},
        CD{um_set(has,d,0),val,nr,Con{IBin{d,7,a,b},rev}}))
    case 15:
      Bool.pick(CD,Bool.and(is_rhs,U32.is_zero(c)),dj(has,val,nr,rev,d,a),
        CD{um_set(has,d,0),val,nr,Con{IBin{d,15,a,b},rev}})
    case 16: CD{um_set(has,d,0),val,nr,Con{IBin{d,16,a,b},rev}}
    case +op0:
      Bool.pick(CD,U32.is_zero(c),Bool.pick(CD,is_rhs,dj(has,val,nr,rev,d,a),cy(has,val,nr,rev,d,0)),
        CD{um_set(has,d,0),val,nr,Con{IBin{d,op0,a,b},rev}})
def aal(+has: U32Map,+val: U32Map,nr: U32,rev: List<&2,IrOp>,+d: U32,+op: U32,+a: U32) -> CD:
  match op:
    case 1: cy(has,val,nr,rev,d,0)
    case 5: dj(has,val,nr,rev,d,a)
    case 6: dj(has,val,nr,rev,d,a)
    case 7: cy(has,val,nr,rev,d,0)
    case _: CD{um_set(has,d,0),val,nr,Con{IBin{d,op,a,a},rev}}
def yd(ha: Bool,hb: Bool,+has: U32Map,+val: U32Map,+nr: U32,+rev: List<&2,IrOp>,+d: U32,+op: U32,+a: U32,+b: U32) -> CD:
  match ha hb:
    case True{} True{}:
      +cb = um_get(val,b)
      Bool.pick(CD,Bool.and(Bool.and(U32.is_ge(op,8),U32.is_le(op,9)),U32.is_ge(cb,32)),
        CD{um_set(has,d,0),val,nr,Con{IBin{d,op,a,b},rev}},cy(has,val,nr,rev,d,zq(op,um_get(val,a),cb)))
    case False{} True{}: o9(True{},has,val,nr,rev,d,op,a,b,a,um_get(val,b))
    case True{} False{}: o9(False{},has,val,nr,rev,d,op,a,b,b,um_get(val,a))
    case False{} False{}:
      Bool.pick(CD,U32.is_eq(a,b),aal(has,val,nr,rev,d,op,a),CD{um_set(has,d,0),val,nr,Con{IBin{d,op,a,b},rev}})
def zz(+c: U32) -> U32:
  match c:
    case 0: 0
    case +n:
      +e = U32.from_nat(U32.log2(n))
      +hi = U32.is_gt(e,23)
      +sh = Bool.pick(U32,hi,U32.sub(e,23),0)
      +q0 = U32.shrn(n,U32.to_nat(sh))
      +rem = U32.and(n,U32.sub(U32.shln(1,U32.to_nat(sh)),1))
      +half = Bool.pick(U32,hi,U32.shln(1,U32.to_nat(U32.sub(sh,1))),0)
      +q1 = Bool.pick(U32,
        Bool.and(hi,Bool.or(U32.is_gt(rem,half),Bool.and(U32.is_eq(rem,half),U32.is_eq(U32.and(q0,1),1)))),
        U32.add(q0,1),q0)
      +ov = Bool.and(hi,U32.is_eq(q1,16777216))
      U32.or(U32.shln(U32.add(127,Bool.pick(U32,ov,U32.add(e,1),e)),23n),
        Bool.pick(U32,hi,Bool.pick(U32,ov,0,U32.and(q1,8388607)),
          U32.and(U32.shln(n,U32.to_nat(U32.sub(23,e))),8388607)))
def ky(+bits: U32) -> U32:
  +exp = U32.shrn(bits,23n)
  +ac0 = Bool.and(U32.is_ge(exp,127),U32.is_le(exp,142))
  +sh = Bool.pick(U32,ac0,U32.sub(150,exp),0)
  +mant = U32.and(bits,8388607)
  Bool.pick(U32,Bool.and(ac0,U32.is_zero(U32.and(mant,U32.sub(U32.shln(1,U32.to_nat(sh)),1)))),
    U32.shrn(U32.or(8388608,mant),U32.to_nat(sh)),0)
def mq(+up: Bool,fuel: Nat,go: Bool,+a: U32,+b: U32,+exp: U32) -> CB<U32,U32,U32>:
  match fuel go:
    case 1n+p True{}:
      +a1 = Bool.pick(U32,up,U32.shln(a,1n),a)
      +b1 = Bool.pick(U32,up,b,U32.shln(b,1n))
      mq(up,p,Bool.pick(Bool,up,U32.is_lt(a1,b1),U32.is_ge(a1,U32.shln(b1,1n))),a1,b1,
        Bool.pick(U32,up,U32.sub(exp,1),U32.add(exp,1)))
    case _ _: CB{a,b,exp}
def tq(n: Nat,+a: U32,+b: U32,+q: U32) -> CB<U32,U32,U32>:
  match n:
    case 0n: CB{a,b,q}
    case 1n+p:
      +a1 = U32.shln(a,1n)
      +ge = U32.is_ge(a1,b)
      tq(p,Bool.pick(U32,ge,U32.sub(a1,b),a1),b,Bool.pick(U32,ge,U32.or(U32.shln(q,1n),1),U32.shln(q,1n)))
def opt_fdiv_bits(+a0: U32,+b0: U32) -> U32:
  cq(U32,U32,U32,U32,mq(True{},20n,U32.is_lt(a0,b0),a0,b0,127),+a1 => +b1 => e1 => cq(U32,U32,U32,U32,
      mq(False{},20n,U32.is_ge(a1,U32.shln(b1,1n)),a1,b1,e1),
      a2 => +b2 => +e2 => cq(U32,U32,U32,U32,tq(23n,U32.sub(a2,b2),b2,0),rem => +b3 => +q0 => (+r2 = U32.shln(rem,1n);
          +q1 = Bool.pick(U32,Bool.or(U32.is_gt(r2,b3),Bool.and(U32.is_eq(r2,b3),U32.is_eq(U32.and(q0,1),1))),
            U32.add(q0,1),q0);
          +ov = U32.is_eq(q1,8388608);
          U32.or(U32.shln(Bool.pick(U32,ov,U32.add(e2,1),e2),23n),Bool.pick(U32,ov,0,q1))))))
def gj(blks: List<&2,IrBlock>,m: U32Map) -> U32Map:
  match blks:
    case Nil{}: m
    case Con{IrBlock{_,_,TJmp{tgt}},t}: gj(t,e7(m,tgt))
    case Con{IrBlock{_,_,TBr{_,tb,fb}},t}: gj(t,e7(e7(m,tb),fb))
    case Con{IrBlock{_,_,TSwitch{_,arms,db}},t}:
      gj(t,opt_foldl0(~IrSwitchArm,~U32Map,~(a => acc => opt_un_arm(U32Map,a,_ => tgt => e7(acc,tgt))),arms,e7(m,db)))
    case Con{_,t}: gj(t,m)
def bq(blks: List<&2,IrBlock>) -> U32Map: gj(blks,um_set(UM0{},0,2))
type AY is Data:
  D0{}
  EK{v: U32,k: U32}
  EI{v: U32,k: U32}
type CS is Data:
  CS{has: U32Map,val: U32Map,hit: Bool,cop: U32,a: U32,b: U32}
def ey(+c: U32,ops: List<&2,IrOp>,st: CS) -> CS:
  match ops st:
    case Nil{} _: st
    case Con{IConst{+d,v},t} CS{has,val,hit,cop,a,b}:
      ey(c,t,CS{um_set(has,d,1),um_set(val,d,v),Bool.and(hit,U32.is_ne(d,c)),cop,a,b})
    case Con{ICopy{+d,+s},t} CS{+has,+val,hit,cop,a,b}:
      ey(c,t,CS{um_set(has,d,um_get(has,s)),um_set(val,d,um_get(val,s)),Bool.and(hit,U32.is_ne(d,c)),cop,a,b})
    case Con{ICmp{+d,+nc,+na,+nb},t} CS{+has,+val,hit,cop,a,b}:
      st1 = Bool.pick(CS,Bool.and(U32.is_eq(d,c),U32.is_le(nc,1)),CS{um_set(has,d,0),val,True{},nc,na,nb},
        CS{um_set(has,d,0),val,Bool.and(hit,U32.is_ne(d,c)),cop,a,b})
      ey(c,t,st1)
    case Con{+op,t} CS{has,val,hit,cop,a,b}: ey(c,t,CS{c9(op,has),val,hit,cop,a,b})
def ko(+preds: U32Map,+bid: U32,+tgt: U32,f: AY,fm: RaVec<AY>) -> RaVec<AY>:
  opt_rv_put(AY,Bool.and(U32.is_ne(tgt,0),bz(preds,bid,tgt)),5n,tgt,f,fm)
def zt(+aaw: U32Map,+ar: U32,+preds: U32Map,+bid: U32,+c: U32,+tb: U32,+fb: U32,sc: CS,+fm: RaVec<AY>) -> RaVec<AY>:
  match sc:
    case CS{+has,+val,True{},+cop,+a,+b}:
      +ha = U32.is_ne(um_get(has,a),0)
      +hb = U32.is_ne(um_get(has,b),0)
      +acq = Bool.pick(U32,U32.is_zero(cop),tb,fb)
      +acr = Bool.pick(U32,U32.is_zero(cop),fb,tb)
      +fm1 = Bool.pick(RaVec<AY>,Bool.and(hb,Bool.and(Bool.not(ha),ai(aaw,ar,a))),
        ko(preds,bid,acr,EI{a,um_get(val,b)},ko(preds,bid,acq,EK{a,um_get(val,b)},fm)),fm)
      Bool.pick(RaVec<AY>,Bool.and(ha,Bool.and(Bool.not(hb),ai(aaw,ar,b))),
        ko(preds,bid,acr,EI{b,um_get(val,a)},ko(preds,bid,acq,EK{b,um_get(val,a)},fm1)),fm1)
    case CS{_,_,False{},_,_,_}:
      Bool.pick(RaVec<AY>,ai(aaw,ar,c),ko(preds,bid,tb,EI{c,0},ko(preds,bid,fb,EK{c,0},fm)),fm)
def io(+aaw: U32Map,+ar: U32,+preds: U32Map,blks: List<&2,IrBlock>,fm: RaVec<AY>) -> RaVec<AY>:
  match blks:
    case Nil{}: fm
    case Con{IrBlock{id,ops,TBr{+c,tb,fb}},t}:
      io(aaw,ar,preds,t,zt(aaw,ar,preds,id,c,tb,fb,ey(c,ops,CS{UM0{},UM0{},False{},0,0,0}),fm))
    case Con{_,t}: io(aaw,ar,preds,t,fm)
def rj(+acj: U32,+acn: U32,st: CD,op: IrOp) -> CD:
  match st op:
    case CD{has,val,nr,rev} IConst{d,v}: cy(has,val,nr,rev,d,v)
    case CD{has,val,nr,rev} IFlt{d,bits}: jz(has,val,nr,rev,d,bits)
    case CD{has,val,nr,rev} ICopy{d,s}: dj(has,val,nr,rev,d,s)
    case CD{+has,+val,+nr,+rev} IBin{+d,+bop,+a,+b}:
      low_if(CD,U32.is_ge(bop,10),_ => (+fok = Bool.and(U32.is_eq(um_get(has,a),2),U32.is_eq(um_get(has,b),2));
        +va = um_get(val,a); +vb = um_get(val,b);
        +nb = Bool.pick(U32,U32.is_zero(U32.and(vb,2147483647)),0,U32.xor(vb,2147483648));
        +na = Bool.pick(U32,Bool.and(fok,U32.is_eq(bop,13)),ky(va),0);
        +db = Bool.pick(U32,U32.is_ne(na,0),ky(vb),0);
        Bool.pick(CD,Bool.and(fok,Bool.and(U32.is_eq(bop,11),U32.is_zero(va))),jz(has,val,nr,rev,d,nb),
          Bool.pick(CD,U32.is_ne(db,0),jz(has,val,nr,rev,d,opt_fdiv_bits(na,db)),
            CD{um_set(has,d,0),val,nr,Con{IBin{d,bop,a,b},rev}}))),
        _ => yd(U32.is_eq(um_get(has,a),1),U32.is_eq(um_get(has,b),1),has,val,nr,rev,d,bop,a,b))
    case CD{+has,+val,+nr,+rev} IUn{+d,+uop,+s}:
      +hs = um_get(has,s)
      +vs = um_get(val,s)
      Bool.pick(CD,Bool.and(U32.is_lt(uop,2),U32.is_eq(hs,1)),
        cy(has,val,nr,rev,d,Bool.pick(U32,U32.is_zero(uop),U32.sub(0,vs),U32.xor(vs,4294967295))),
        Bool.pick(CD,Bool.and(U32.is_eq(uop,2),U32.is_eq(hs,2)),jz(has,val,nr,rev,d,U32.xor(vs,2147483648)),
          Bool.pick(CD,Bool.and(U32.is_eq(uop,4),U32.is_eq(hs,1)),jz(has,val,nr,rev,d,zz(vs)),
            CD{um_set(has,d,0),val,nr,Con{IUn{d,uop,s},rev}})))
    case CD{+has,+val,+nr,+rev} ICmp{+d,+cop,+a,+b}:
      +ha = U32.is_eq(um_get(has,a),1)
      +hb = U32.is_eq(um_get(has,b),1)
      +nv = U32.sub(acj,1)
      ne_hit = Bool.and(U32.is_ne(acj,0),Bool.and(U32.is_le(cop,1),
          Bool.or(Bool.and(U32.is_eq(a,nv),Bool.and(hb,U32.is_eq(um_get(val,b),acn))),
            Bool.and(U32.is_eq(b,nv),Bool.and(ha,U32.is_eq(um_get(val,a),acn))))))
      same_v = Bool.to_u32(Bool.or(U32.is_eq(cop,0),Bool.or(U32.is_eq(cop,3),U32.is_eq(cop,5))))
      Bool.pick(CD,Bool.and(U32.is_lt(cop,6),Bool.and(ha,hb)),cy(has,val,nr,rev,d,zu(cop,um_get(val,a),um_get(val,b))),
        Bool.pick(CD,Bool.and(U32.is_lt(cop,6),U32.is_eq(a,b)),cy(has,val,nr,rev,d,same_v),
          Bool.pick(CD,ne_hit,cy(has,val,nr,rev,d,cop),CD{um_set(has,d,0),val,nr,Con{ICmp{d,cop,a,b},rev}})))
    case CD{has,val,nr,rev} +op0: CD{c9(op0,has),val,nr,Con{op0,rev}}
def wv(arms: List<&2,IrSwitchArm>,+tag: U32,def_blk: U32) -> U32:
  match arms:
    case Nil{}: def_blk
    case Con{IrArm{t,tgt},rest}: Bool.pick(U32,U32.is_eq(t,tag),tgt,wv(rest,tag,def_blk))
def z5(+acj: U32,+acn: U32,+has: U32Map,+val: U32Map,term: IrTerm) -> IrTerm:
  match term:
    case TBr{+c,+tb,+fb}:
      +ne_nz = Bool.and(U32.is_ne(acj,0),Bool.and(U32.is_eq(c,U32.sub(acj,1)),U32.is_zero(acn)))
      Bool.pick(IrTerm,U32.is_eq(um_get(has,c),1),TJmp{Bool.pick(U32,U32.is_zero(um_get(val,c)),fb,tb)},
        Bool.pick(IrTerm,ne_nz,TJmp{tb},TBr{c,tb,fb}))
    case TSwitch{+s,+arms,+def_blk}:
      Bool.pick(IrTerm,U32.is_eq(um_get(has,s),1),TJmp{wv(arms,um_get(val,s),def_blk)},TSwitch{s,arms,def_blk})
    case other: other
type B9 is Data:
  B9{blks: List<&2,IrBlock>,nregs: U32}
type CC is Data:
  CC{ghas: U32Map,gval: U32Map}
def qi(+aaw: U32Map,+ar: U32,ops: List<&2,IrOp>,st: CC) -> CC:
  match ops st:
    case Nil{} _: st
    case Con{IConst{+d,v},t} CC{+gh,+gv}:
      ok = Bool.and(U32.is_ge(d,ar),U32.is_eq(um_get(aaw,d),1))
      qi(aaw,ar,t,Bool.pick(CC,ok,CC{um_set(gh,d,1),um_set(gv,d,v)},CC{gh,gv}))
    case Con{ICopy{+d,+s},t} CC{+gh,+gv}:
      ok = Bool.and(U32.is_ge(d,ar),Bool.and(U32.is_eq(um_get(aaw,d),1),U32.is_ne(um_get(gh,s),0)))
      qi(aaw,ar,t,Bool.pick(CC,ok,CC{um_set(gh,d,1),um_set(gv,d,um_get(gv,s))},CC{gh,gv}))
    case Con{_,t} _: qi(aaw,ar,t,st)
def gl(+aaw: U32Map,+ar: U32,blks: List<&2,IrBlock>,st: CC) -> CC:
  opt_foldl2(~IrBlock,~U32Map,~U32,~CC,
    ~(d => a => b => s => opt_un_blk(CC,b,_ => ops => _ => qi(d,a,ops,s))),aaw,ar,blks,st)
def f7(-R: Type,g: CC,k: U32Map -> U32Map -> R) -> R:
  CC{gh,gv} = g
  k(gh,gv)
def px(+acj: U32,+acn: U32,id: U32,term: IrTerm,acc: List<&2,IrBlock>,st: CD) -> B9:
  CD{has,val,nr1,rev} = st
  B9{Con{IrBlock{id,b5k_list_rev(IrOp,rev),z5(acj,acn,has,val,term)},acc},nr1}
def aae(f: AY,+gh: U32Map,+gv: U32Map,id: U32,ops: List<&2,IrOp>,term: IrTerm,acc: List<&2,IrBlock>,nr: U32) -> B9:
  match f:
    case D0{}:
      px(0,0,id,term,acc,opt_foldl2(~IrOp,~U32,~U32,~CD,~(v => k => o => s => rj(v,k,s,o)),0,0,ops,CD{gh,gv,nr,Nil{}}))
    case EK{+v,k}:
      px(0,0,id,term,acc,opt_foldl2(~IrOp,~U32,~U32,~CD,
        ~(v0 => k0 => o => s => rj(v0,k0,s,o)),0,0,ops,CD{um_set(gh,v,1),um_set(gv,v,k),nr,Nil{}}))
    case EI{+v,+k}:
      px(U32.add(v,1),k,id,term,acc,opt_foldl2(~IrOp,~U32,~U32,~CD,
        ~(v0 => k0 => o => s => rj(v0,k0,s,o)),U32.add(v,1),k,ops,CD{gh,gv,nr,Nil{}}))
def ry(+fm: RaVec<AY>,+gh: U32Map,+gv: U32Map,blks: List<&2,IrBlock>,st: B9) -> B9:
  match blks st:
    case Nil{} B9{acc,nr}: B9{b5k_list_rev(IrBlock,acc),nr}
    case Con{IrBlock{+id,ops,term},t} B9{acc,nr}: ry(fm,gh,gv,t,aae(c8(AY,D0{},id,fm),gh,gv,id,ops,term,acc,nr))
def g4(fid: U32,nm: String,ar: U32,esc: Bool,eff: Bool,is_m: Bool,r: B9) -> IrFn:
  B9{blks2,nr2} = r
  IrFn{fid,nm,ar,nr2,esc,eff,is_m,blks2}
type A2 is Data:
  F2{}
  E7{k: U32,op: U32,a: U32,b: U32,dst: U32}
def zo(e: A2,+k: U32,+op: U32,+a: U32,+b: U32) -> U32:
  match e:
    case F2{}: 0
    case E7{ek,eop,ea,eb,dst}:
      Bool.pick(U32,Bool.and(U32.is_eq(ek,k),Bool.and(U32.is_eq(eop,op),Bool.and(U32.is_eq(ea,a),U32.is_eq(eb,b)))),
        U32.add(dst,1),0)
type DB is Data:
  DB{cm: U32Map,abl: U32Map,abk: RaVec<A2>,aa8: RaVec<A2>,abc: U32,acc: List<&2,IrOp>}
def fj(+aaw: U32Map,+ar: U32,+k: U32,+op: U32,+a: U32,+b: U32,+d: U32,+orig_op: IrOp,
  +ok_ops: Bool,+cm: U32Map,+abl: U32Map,+abk: RaVec<A2>,+aa8: RaVec<A2>,+abc: U32,+acc: List<&2,IrOp>) -> DB:
  +h1 = U32.xor(U32.mul(a,2654435761),U32.mul(b,2246822519))
  +h = U32.and(U32.xor(U32.shrn(h1,16n),U32.xor(h1,U32.add(U32.shln(k,4n),op))),1023)
  +hit = zo(ra_vec_get(A2,5n,F2{},h,abk),k,op,a,b)
  +rs = U32.sub(hit,1)
  low_if(DB,U32.is_ne(hit,0),_ => (+bd1 = ig(ET{},d,abl); DB{Bool.pick(U32Map,
        Bool.and(U32.is_ne(d,rs),Bool.or(ai(aaw,ar,rs),U32.is_zero(um_get(bd1,rs)))),um_set(cm,d,hit),um_set(cm,d,0)),
        bd1,abk,aa8,abc,Bool.pick(List<&2,IrOp>,U32.is_eq(d,rs),acc,Con{ICopy{d,rs},acc})}),
    _ => (+can_ins = Bool.and(ok_ops,ai(aaw,ar,d)); +is_dom_op = Bool.or(Bool.and(U32.is_eq(k,4),
        Bool.or(U32.is_eq(op,5),Bool.or(U32.is_eq(op,9),U32.is_eq(op,2)))),U32.is_eq(k,5));
      +d_ok = Bool.and(can_ins,Bool.or(U32.is_eq(k,1),Bool.and(U32.is_lt(abc,6),is_dom_op)));
      DB{um_set(cm,d,0),ig(ET{},d,abl),opt_rv_put(A2,can_ins,5n,h,E7{k,op,a,b,d},abk),
        opt_rv_put(A2,d_ok,5n,h,E7{k,op,a,b,d},aa8),
        Bool.pick(U32,Bool.and(d_ok,is_dom_op),U32.add(abc,1),abc),Con{orig_op,acc}}))
def e6(+aaw: U32Map,+ar: U32,ops: List<&2,IrOp>,st: DB) -> CB<List<&2,IrOp>,U32Map,CA<RaVec<A2>,U32>>:
  match ops st:
    case Nil{} DB{cm,_,_,aa8,abc,acc}: CB{b5k_list_rev(IrOp,acc),cm,CA{aa8,abc}}
    case Con{ICopy{+d,s},t} DB{+cm0,abl,abk,aa8,abc,+acc}:
      +rs = bg(cm0,s)
      +bd1 = ig(ET{},d,abl)
      e6(aaw,ar,t,DB{Bool.pick(U32Map,Bool.and(U32.is_ne(d,rs),Bool.or(ai(aaw,ar,rs),U32.is_zero(um_get(bd1,rs)))),
        um_set(cm0,d,U32.add(rs,1)),um_set(cm0,d,0)),bd1,abk,aa8,abc,
        Bool.pick(List<&2,IrOp>,U32.is_eq(d,rs),acc,Con{ICopy{d,rs},acc})})
    case Con{IConst{+d,+v},t} DB{cm,abl,abk,aa8,abc,acc}:
      e6(aaw,ar,t,fj(aaw,ar,1,0,v,0,d,IConst{d,v},True{},cm,abl,abk,aa8,abc,acc))
    case Con{IFlt{+d,+bits},t} DB{cm,abl,abk,aa8,abc,acc}:
      e6(aaw,ar,t,fj(aaw,ar,2,0,bits,0,d,IFlt{d,bits},True{},cm,abl,abk,aa8,abc,acc))
    case Con{IUn{+d,+uop,s},t} DB{+cm0,abl,abk,aa8,abc,acc}:
      +rs = bg(cm0,s)
      e6(aaw,ar,t,fj(aaw,ar,3,uop,rs,0,d,IUn{d,uop,rs},ai(aaw,ar,rs),cm0,abl,abk,aa8,abc,acc))
    case Con{IBin{+d,+bop,a,b},t} DB{+cm0,abl,abk,aa8,abc,acc}:
      +ra = bg(cm0,a)
      +rb = bg(cm0,b)
      +acu = Bool.or(U32.is_eq(bop,0),Bool.or(U32.is_eq(bop,2),Bool.or(U32.is_eq(bop,5),
        Bool.or(U32.is_eq(bop,6),Bool.or(U32.is_eq(bop,7),Bool.or(U32.is_eq(bop,10),U32.is_eq(bop,12)))))))
      e6(aaw,ar,t,fj(aaw,ar,4,bop,Bool.pick(U32,acu,U32.min(ra,rb),ra),
        Bool.pick(U32,acu,U32.max(ra,rb),rb),d,IBin{d,bop,ra,rb},
        Bool.and(ai(aaw,ar,ra),ai(aaw,ar,rb)),cm0,abl,abk,aa8,abc,acc))
    case Con{ICmp{+d,+cop,a,b},t} DB{+cm0,abl,abk,aa8,abc,acc}:
      +ra = bg(cm0,a)
      +rb = bg(cm0,b)
      +acu = U32.is_le(cop,1)
      e6(aaw,ar,t,fj(aaw,ar,5,cop,Bool.pick(U32,acu,U32.min(ra,rb),ra),
        Bool.pick(U32,acu,U32.max(ra,rb),rb),d,ICmp{d,cop,ra,rb},
        Bool.and(ai(aaw,ar,ra),ai(aaw,ar,rb)),cm0,abl,abk,aa8,abc,acc))
    case Con{ITag{+d,s},t} DB{+cm0,abl,abk,aa8,abc,acc}:
      +rs = bg(cm0,s)
      e6(aaw,ar,t,fj(aaw,ar,6,0,rs,0,d,ITag{d,rs},ai(aaw,ar,rs),cm0,abl,abk,aa8,abc,acc))
    case Con{op,t} DB{+cm0,abl,abk,aa8,abc,acc}:
      +op2 = nx(False{},DJ{cm0},op)
      e6(aaw,ar,t,DB{c9(op2,cm0),fx(ET{},op2,abl),abk,aa8,abc,Con{op2,acc}})
def kz(blks: List<&2,IrBlock>,m: U32Map) -> U32Map:
  match blks:
    case Nil{}: m
    case Con{IrBlock{id,_,TJmp{tgt}},t}: kz(t,um_set(m,id,U32.add(tgt,1)))
    case Con{_,t}: kz(t,m)
def wl(+preds: U32Map,+ab1: U32Map,+id: U32,term: IrTerm,+dc: CA<RaVec<A2>,U32>,
  +abx: RaVec<CA<RaVec<A2>,U32>>) -> RaVec<CA<RaVec<A2>,U32>>:
  match term:
    case TJmp{+tgt}: opt_rv_put(CA<RaVec<A2>,U32>,bz(preds,id,tgt),5n,tgt,dc,abx)
    case TBr{_,+tb,+fb}:
      +ok_t = bz(preds,id,tb)
      +ok_f = bz(preds,id,fb)
      +cm1 = opt_rv_put(CA<RaVec<A2>,U32>,ok_f,5n,fb,dc,opt_rv_put(CA<RaVec<A2>,U32>,ok_t,5n,tb,dc,abx))
      +jt = um_get(ab1,tb)
      +m = U32.sub(jt,1)
      ok_m = Bool.and(ok_t,Bool.and(ok_f,Bool.and(U32.is_ne(tb,fb),Bool.and(U32.is_ne(jt,0),
        Bool.and(U32.is_eq(jt,um_get(ab1,fb)),
          Bool.and(U32.is_lt(m,1024),Bool.and(U32.is_ne(m,id),U32.is_eq(um_get(preds,m),2))))))))
      opt_rv_put(CA<RaVec<A2>,U32>,ok_m,5n,m,dc,cm1)
    case _: abx
def m6(+m: U32Map,chg: Bool,+bid: U32) -> CA<U32Map,Bool>:
  Bool.pick(CA<U32Map,Bool>,U32.is_zero(um_get(m,bid)),CA{um_set(m,bid,1),True{}},CA{m,chg})
def en(st: CA<U32Map,Bool>,bid: U32) -> CA<U32Map,Bool>:
  CA{m,chg} = st
  m6(m,chg,bid)
def y3(term: IrTerm,st: CA<U32Map,Bool>) -> CA<U32Map,Bool>:
  match term:
    case TJmp{tgt}: en(st,tgt)
    case TBr{_,tb,fb}: en(en(st,tb),fb)
    case TSwitch{_,arms,db}:
      opt_foldl0(~IrSwitchArm,~CA<U32Map,Bool>,~(a => s => opt_un_arm(CA<U32Map,Bool>,a,_ => tgt => en(s,tgt))),
        arms,en(st,db))
    case _: st
def sj(fuel: Nat,+blks: List<&2,IrBlock>,st: CA<U32Map,Bool>) -> U32Map:
  match fuel st:
    case 0n CA{m,_}: m
    case _ CA{m,False{}}: m
    case 1n+p CA{m,True{}}:
      sj(p,blks,ee(~CA<U32Map,Bool>,~(id => _ => term => s => bj(U32Map,Bool,CA<U32Map,Bool>,s,
        +m0 => +chg => Bool.pick(CA<U32Map,Bool>,U32.is_ne(um_get(m0,id),0),
          y3(term,CA{m0,chg}),CA{m0,chg}))),blks,CA{m,False{}}))
def d4(+blks: List<&2,IrBlock>) -> List<&2,IrBlock>:
  reach = sj(U32.to_nat(b5k_list_len(IrBlock,blks)),blks,CA{um_set(UM0{},0,1),True{}})
  b5k_list_rev(IrBlock,opt_fold_blks(~U32Map,~List<&2,IrBlock>,
    ~(r => +id => ops => term => +acc => Bool.pick(List<&2,IrBlock>,U32.is_ne(um_get(r,id),0),
    Con{IrBlock{id,ops,term},acc},acc)),reach,blks,Nil{}))
def opt_index_blks(blks: List<&2,IrBlock>,m: RaVec<Maybe<&2,IrBlock>>) -> RaVec<Maybe<&2,IrBlock>>:
  opt_foldl0(~IrBlock,~RaVec<Maybe<&2,IrBlock>>,~(b => acc => opt_un_blk(RaVec<Maybe<&2,IrBlock>>,b,
    id => ops => term => (+i = id;
    opt_rv_put(Maybe<&2,IrBlock>,U32.is_lt(i,1024),5n,i,Some{IrBlock{i,ops,term}},acc)))),blks,m)
type C4 is Data:
  C4{skip: U32Map,used: U32Map,acc: List<&2,IrBlock>}
def x7(mb: Maybe<&2,IrBlock>,+id: U32,ops: List<&2,IrOp>,+tgt: U32,sk0: U32Map,us0: U32Map,acc: List<&2,IrBlock>) -> C4:
  match mb:
    case None{}: C4{sk0,us0,Con{IrBlock{id,ops,TJmp{tgt}},acc}}
    case Some{IrBlock{_,bops,bterm}}:
      C4{um_set(sk0,tgt,1),um_set(us0,id,1),Con{IrBlock{id,b5k_list_app(IrOp,ops,bops),bterm},acc}}
def ze(skipped: Bool,+bmap: RaVec<Maybe<&2,IrBlock>>,+preds: U32Map,+id: U32,+ops: List<&2,IrOp>,
  term: IrTerm,+sk0: U32Map,+us0: U32Map,+acc: List<&2,IrBlock>) -> C4:
  match skipped term:
    case True{} _: C4{sk0,us0,acc}
    case False{} TJmp{+tgt}:
      can = Bool.and(bz(preds,id,tgt),Bool.and(U32.is_zero(um_get(sk0,tgt)),U32.is_zero(um_get(us0,tgt))))
      low_if(C4,can,_ => x7(ra_vec_get(Maybe<&2,IrBlock>,5n,None{},tgt,bmap),id,ops,tgt,sk0,us0,acc),
        _ => C4{sk0,us0,Con{IrBlock{id,ops,TJmp{tgt}},acc}})
    case False{} other: C4{sk0,us0,Con{IrBlock{id,ops,other},acc}}
def ui(+bmap: RaVec<Maybe<&2,IrBlock>>,+preds: U32Map,blks: List<&2,IrBlock>,st: C4) -> List<&2,IrBlock>:
  match blks st:
    case Nil{} C4{_,_,acc}: b5k_list_rev(IrBlock,acc)
    case Con{IrBlock{+id,ops,term},t} C4{+sk0,used,acc}:
      ui(bmap,preds,t,ze(U32.is_ne(um_get(sk0,id),0),bmap,preds,id,ops,term,sk0,used,acc))
def qr(k: Nat,+blks: List<&2,IrBlock>) -> List<&2,IrBlock>:
  match k:
    case 0n: blks
    case 1n+p: qr(p,ui(opt_index_blks(blks,RVEmpty{}),bq(blks),blks,C4{UM0{},UM0{},Nil{}}))
type CK is Data:
  CK{fid: U32,arity: U32,nregs: U32,max_blk: U32,blks: List<&2,IrBlock>}
type InlBank is Data:
  InlBank{has: U32Map,trie: RaVec<Maybe<&2,CK>>}
type B8 is Data:
  FMLocal{small: Bool,aay: U32Map,psc: U32Map}
  FMMid{}
  FMInl{aa0: Bool,sa_only: Bool,bud0: U32,bank: InlBank}
  G2{ac1: U32Map,par: U32Map,ac3: U32Map}
  EB{}
  F5{}
  FMTcoLarge{}
  FQ{cf: U32Map,cn: U32Map}
  FMMsroa{}
  GA{}
  EW{aay: U32Map,psc: U32Map}
  FV{}
  GK{}
def jw(blks: List<&2,IrBlock>,acc: U32) -> U32:
  opt_foldl0(~IrBlock,~U32,~(b => a => opt_un_blk(U32,b,_ => ops => _ => U32.add(a,b5k_list_len(IrOp,ops)))),blks,acc)
def opt_blks_max_id(blks: List<&2,IrBlock>,acc: U32) -> U32:
  opt_foldl0(~IrBlock,~U32,~(b => a => opt_un_blk(U32,b,id => _ => _ => U32.max(a,id))),blks,acc)
def fy(ops: List<&2,IrOp>,st: CA<U32Map,Bool>) -> CA<U32Map,Bool>:
  match ops st:
    case Nil{} _: st
    case Con{ICallDirect{_,cfid,_},t} CA{m,chg}: fy(t,m6(m,chg,cfid))
    case Con{ICallClosure{_,cfid,_},t} CA{m,chg}: fy(t,m6(m,chg,cfid))
    case Con{_,t} _: fy(t,st)
def opt_collect_put(ok: Bool,+fid: U32,ar: U32,nregs: U32,+blks: List<&2,IrBlock>,has: U32Map,tr: RaVec<Maybe<&2,
  CK>>) -> InlBank:
  match ok:
    case False{}: InlBank{has,tr}
    case True{}:
      InlBank{um_set(has,fid,1),ra_vec_set(Maybe<&2,CK>,6n,fid,Some{CK{fid,ar,nregs,opt_blks_max_id(blks,0),blks}},tr)}
def opt_shift_arms(+bb: U32,arms: List<&2,IrSwitchArm>) -> List<&2,IrSwitchArm>:
  opt_mapl(~IrSwitchArm,~U32,~IrSwitchArm,
    ~(e => a => opt_un_arm(IrSwitchArm,a,tag => tgt => IrArm{tag,U32.add(e,tgt)})),bb,arms)
def he(args: List<&2,U32>,+base: U32,+idx: U32,acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match args:
    case Nil{}: acc
    case Con{a,t}: he(t,base,U32.add(idx,1),Con{ICopy{U32.add(base,idx),a},acc})
def cu(+base: U32,ops: List<&2,IrOp>,acc: List<&2,IrOp>) -> List<&2,IrOp>:
  opt_foldl(~IrOp,~U32,~List<&2,IrOp>,~(e => op => a => Con{nx(True{},EF{e},op),a}),base,ops,acc)
def n7(+p2: Bool,+bv: U32,+car: U32,+scr: U32,args: List<&2,U32>,+idx: U32,+acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match args:
    case Nil{}: acc
    case Con{+a,t}:
      acc1 = Bool.pick(List<&2,IrOp>,p2,Bool.pick(List<&2,IrOp>,U32.is_eq(a,idx),acc,
        Con{ICopy{U32.add(bv,idx),Bool.pick(U32,U32.is_lt(a,car),U32.add(scr,idx),U32.add(bv,a))},acc}),
        Bool.pick(List<&2,IrOp>,Bool.and(U32.is_ne(a,idx),U32.is_lt(a,car)),
        Con{ICopy{U32.add(scr,idx),U32.add(bv,a)},acc},acc))
      n7(p2,bv,car,scr,t,U32.add(idx,1),acc1)
type CH is Data:
  CH{cur_id: U32,ops_rev: List<&2,IrOp>,blks_rev: List<&2,IrBlock>,nr: U32,nb: U32,bud: U32}
def jd(xs: List<&2,U32>,+idx: U32,+cur: U32,+f0: U32,tail: List<&2,U32>) -> List<&2,U32>:
  match xs:
    case Nil{}: tail
    case Con{v,t}: Con{Bool.pick(U32,U32.is_eq(cur,idx),f0,v),jd(t,idx,U32.add(cur,1),f0,tail)}
def opt_ww_seq(n: Nat,+b: U32) -> List<&2,U32>:
  match n:
    case 0n: Nil{}
    case 1n+p: Con{b,opt_ww_seq(p,U32.add(b,1))}
def jk(+al: U32Map,ops: List<&2,IrOp>,+tgs: U32Map,+acv: U32Map) -> U32Map:
  match ops:
    case Nil{}: acv
    case Con{ITag{d,s},t}: jk(al,t,Bool.pick(U32Map,U32.is_ne(um_get(al,s),0),um_set(tgs,d,1),tgs),acv)
    case Con{ICmp{d,_,a,b},t}:
      jk(al,t,tgs,Bool.pick(U32Map,Bool.or(U32.is_ne(um_get(tgs,a),0),U32.is_ne(um_get(tgs,b),0)),um_set(acv,d,1),acv))
    case Con{_,t}: jk(al,t,tgs,acv)
def k6(+al: U32Map,blks: List<&2,IrBlock>,+m: U32Map) -> U32Map:
  match blks:
    case Nil{}: m
    case Con{IrBlock{_,ops,TBr{c,tb,_}},t}:
      k6(al,t,Bool.pick(U32Map,U32.is_ne(um_get(jk(al,ops,UM0{},UM0{}),c),0),um_set(m,tb,1),m))
    case Con{_,t}: k6(al,t,m)
type CG is Data:
  CG{bp: U32Map,tk_ar: U32Map,has_tag: U32Map,has_self: U32Map,has_raw: U32Map,abz: U32Map}
def xn(+abj: Bool,+al: U32Map,ds: List<&2,U32>,s: U32,st: CG) -> CG:
  match st:
    case CG{+bp,+ta,ht,hs,+hr,hrt}:
      +a = um_get(al,s)
      +k = b5k_u32_list_len(ds)
      +p = U32.sub(a,1)
      +cur = um_get(ta,p)
      +ok = Bool.and(U32.is_ge(k,2),Bool.and(U32.is_le(k,16),Bool.or(U32.is_zero(cur),U32.is_eq(cur,k))))
      CG{Bool.pick(U32Map,Bool.and(U32.is_ne(a,0),Bool.not(ok)),um_set(bp,p,1),bp),
        Bool.pick(U32Map,Bool.and(U32.is_ne(a,0),ok),um_set(ta,p,k),ta),ht,hs,
        Bool.pick(U32Map,Bool.and(U32.is_ne(a,0),Bool.and(ok,Bool.not(abj))),um_set(hr,p,1),hr),hrt}
def o4(+al: U32Map,+d: U32,+s: U32,st: CG) -> CG:
  match st:
    case CG{+bp,ta,ht,hs,hr,hrt}:
      +as0 = um_get(al,s)
      CG{Bool.pick(U32Map,Bool.or(U32.is_zero(as0),Bool.or(U32.is_eq(d,s),U32.is_eq(um_get(al,d),as0))),bp,
        um_set(bp,U32.sub(as0,1),1)),ta,ht,hs,hr,hrt}
def d6(+abj: Bool,+al: U32Map,ops: List<&2,IrOp>,st: CG) -> CG:
  match ops st:
    case Nil{} _: st
    case Con{ITake{ds,s},t} _: d6(abj,al,t,xn(abj,al,ds,s,st))
    case Con{ITag{_,s},t} CG{bp,ta,+ht,hs,hr,hrt}: d6(abj,al,t,CG{bp,ta,ig(DV{al},s,ht),hs,hr,hrt})
    case Con{ISink{_},t} _: d6(abj,al,t,st)
    case Con{ICopy{d,s},t} _: d6(abj,al,t,o4(al,d,s,st))
    case Con{IKeep{d,s},t} _: d6(abj,al,t,o4(al,d,s,st))
    case Con{ICtor{_,_,fs},t} CG{bp,ta,ht,hs,hr,hrt}: d6(abj,al,t,CG{bp,ta,ht,hs,hr,jh(DV{al},fs,hrt)})
    case Con{op,t} CG{bp,ta,ht,hs,hr,hrt}: d6(abj,al,t,CG{lg(DV{al},op,bp),ta,ht,hs,hr,hrt})
def p8(+al: U32Map,args: List<&2,U32>,+idx: U32,st: CG) -> CG:
  match args st:
    case Nil{} _: st
    case Con{v,t} CG{+bp,ta,ht,+hs,hr,hrt}:
      +a = um_get(al,v)
      +is_sp = U32.is_eq(a,U32.add(idx,1))
      p8(al,t,U32.add(idx,1),
        CG{Bool.pick(U32Map,Bool.and(U32.is_ne(a,0),Bool.not(is_sp)),um_set(bp,U32.sub(a,1),1),bp),ta,ht,
        Bool.pick(U32Map,is_sp,um_set(hs,idx,1),hs),hr,hrt})
def gg(+al: U32Map,+p1: U32,ops: List<&2,IrOp>) -> Bool:
  match ops:
    case Nil{}: False{}
    case Con{ITake{_,s},t}: Bool.or(U32.is_eq(um_get(al,s),p1),gg(al,p1,t))
    case Con{ICtor{_,_,fs},t}:
      Bool.or(Bool.not(opt_alll2(~U32,~U32Map,~U32,~(a => p => v => U32.is_ne(um_get(a,v),p)),al,p1,fs)),gg(al,p1,t))
    case Con{_,t}: gg(al,p1,t)
def vy(+fid: U32,+al: U32Map,+idx: U32,+av: U32Map,term: IrTerm) -> Bool:
  match term:
    case TJmp{tgt}: U32.is_ne(um_get(av,tgt),0)
    case TBr{_,tb,fb}: Bool.or(U32.is_ne(um_get(av,tb),0),U32.is_ne(um_get(av,fb),0))
    case TSwitch{_,arms,defb}:
      Bool.or(U32.is_ne(um_get(av,defb),0),Bool.not(opt_alll(~IrSwitchArm,~U32Map,
        ~(a => arm => opt_un_arm(Bool,arm,_ => tgt => U32.is_zero(um_get(a,tgt)))),av,arms)))
    case TTailCall{cfid,args}:
      low_if(Bool,U32.is_eq(cfid,fid),
        _ => Bool.pick(Bool,U32.is_eq(um_get(al,low_nth(U32,U32.to_nat(idx),4294967295,args)),U32.add(idx,1)),
        U32.is_ne(um_get(av,0),0),True{}),_ => True{})
    case TRet{rv}: U32.is_ne(um_get(al,rv),U32.add(idx,1))
    case _: True{}
def oe(+fid: U32,+al: U32Map,+idx: U32,blks: List<&2,IrBlock>,st: CA<U32Map,Bool>) -> CA<U32Map,Bool>:
  match blks st:
    case Nil{} _: st
    case Con{IrBlock{+bid,ops,term},t} CA{+av,+chg}:
      +hit = Bool.and(U32.is_zero(um_get(av,bid)),Bool.and(Bool.not(gg(al,U32.add(idx,1),ops)),vy(fid,al,idx,av,term)))
      oe(fid,al,idx,t,CA{Bool.pick(U32Map,hit,um_set(av,bid,1),av),Bool.or(chg,hit)})
def p7(fuel: Nat,+fid: U32,+al: U32Map,+idx: U32,+ab9: List<&2,IrBlock>,av: U32Map) -> Bool:
  match fuel:
    case 0n: True{}
    case 1n+p:
      +p1 = p
      bj(U32Map,Bool,Bool,oe(fid,al,idx,ab9,CA{av,False{}}),av1 => chg => (+av2 = av1;
          low_if(Bool,chg,_ => p7(p1,fid,al,idx,ab9,av2),_ => U32.is_ne(um_get(av2,0),0))))
def og(+fid: U32,+ar: U32,+aaw: U32Map,+al: U32Map,+ab9: List<&2,IrBlock>,st: CG,n: Nat,
  +idx: U32,+cm: U32Map) -> U32Map:
  match st n:
    case _ 0n: cm
    case CG{+bp,+ta,+ht,+hs,+hr,+hrt} 1n+p:
      +k = um_get(ta,idx)
      +ok = Bool.and(U32.is_zero(um_get(aaw,idx)),Bool.and(U32.is_zero(um_get(bp,idx)),
          Bool.and(U32.is_ge(k,2),Bool.and(U32.is_le(k,16),U32.is_le(U32.add(ar,k),32)))))
      +mt = low_if(Bool,Bool.and(ok,U32.is_ne(um_get(hr,idx),0)),
        _ => Bool.not(p7(16n,fid,al,idx,ab9,UM0{})),_ => False{})
      +can_h = Bool.and(mt,Bool.and(U32.is_zero(um_get(hrt,idx)),U32.is_ne(um_get(hs,idx),0)))
      ab2 = Bool.and(mt,Bool.and(Bool.not(can_h),U32.is_zero(um_get(ht,idx))))
      code = U32.add(k,Bool.pick(U32,can_h,Bool.pick(U32,U32.is_ne(um_get(ht,idx),0),64,32),Bool.pick(U32,ab2,96,0)))
      og(fid,ar,aaw,al,ab9,CG{bp,ta,ht,hs,hr,hrt},p,U32.add(idx,1),Bool.pick(U32Map,ok,um_set(cm,m3(fid,idx),code),cm))
type AO is Data:
  D4{}
  DK{vreg: U32,cid: U32,ar: U32,fs: List<&2,U32>}
def yy(pe: AO,+a: U32,+ck: U32,+k: U32,+obs: U32Map) -> U32Map:
  match pe:
    case D4{}:
      +cur = um_get(obs,k)
      +ab2 = U32.is_ge(ck,96)
      +nv = Bool.pick(U32,ab2,Bool.pick(U32,U32.is_zero(cur),4294967292,cur),
        Bool.pick(U32,Bool.and(U32.is_ge(ck,32),U32.is_ne(cur,4294967295)),4294967294,4294967295))
      um_set(obs,k,nv)
    case DK{v,+cid,ar,_}:
      +cur = um_get(obs,k)
      +ab2 = U32.is_ge(ck,96)
      +fb = Bool.pick(U32,Bool.and(Bool.not(ab2),Bool.and(U32.is_ge(ck,32),U32.is_ne(cur,4294967295))),
        4294967294,4294967295)
      +c1 = U32.add(cid,1)
      um_set(obs,k,Bool.pick(U32,Bool.and(U32.is_eq(v,a),U32.is_eq(ar,U32.and(ck,31))),
        Bool.pick(U32,Bool.or(U32.is_zero(cur),U32.is_eq(cur,4294967292)),c1,
        Bool.pick(U32,U32.is_eq(cur,c1),cur,fb)),fb))
def kx(+aa6: U32,+cfid: U32,+cand: U32Map,+al: U32Map,+pc: RaVec<AO>,args: List<&2,U32>,
  +idx: U32,+obs: U32Map) -> U32Map:
  match args:
    case Nil{}: obs
    case Con{+a,t}:
      +k = m3(cfid,idx)
      +ck = Bool.pick(U32,Bool.and(U32.is_lt(cfid,2048),U32.is_lt(idx,64)),um_get(cand,k),0)
      chk = Bool.and(U32.is_ne(ck,0),Bool.not(Bool.and(U32.is_eq(cfid,aa6),U32.is_eq(um_get(al,a),U32.add(idx,1)))))
      kx(aa6,cfid,cand,al,pc,t,U32.add(idx,1),Bool.pick(U32Map,chk,yy(ra_vec_get(AO,6n,D4{},a,pc),a,ck,k,obs),obs))
type C5 is Data:
  C5{pc: RaVec<AO>,obs: U32Map}
def jo(+aa6: U32,+aaw: U32Map,+uses: U32Map,+ar: U32,+al: U32Map,+cand: U32Map,+rc: U32Map,
  ops: List<&2,IrOp>,st: C5) -> C5:
  match ops st:
    case Nil{} _: st
    case Con{ICtor{+d,cid,+fs},+t} C5{pc,obs}:
      +k = b5k_u32_list_len(fs)
      +su_d = Bool.and(U32.is_lt(d,4095),Bool.and(U32.is_eq(um_get(aaw,d),1),U32.is_eq(um_get(uses,d),1)))
      ok = Bool.and(U32.is_ge(k,2),Bool.and(U32.is_le(k,16),Bool.and(su_d,Bool.or(ii(aaw,ar,fs),ez(t)))))
      jo(aa6,aaw,uses,ar,al,cand,rc,t,C5{opt_rv_put(AO,ok,6n,d,DK{d,cid,k,fs},pc),obs})
    case Con{ICallDirect{+d,+cfid,args},t} C5{+pc,obs}:
      +re = um_get(rc,cfid)
      ok = Bool.and(U32.is_ne(re,0),
        Bool.and(U32.is_lt(d,4095),Bool.and(U32.is_eq(um_get(aaw,d),1),U32.is_eq(um_get(uses,d),1))))
      jo(aa6,aaw,uses,ar,al,cand,rc,t,
        C5{opt_rv_put(AO,ok,6n,d,DK{d,U32.sub(U32.shrn(re,5n),1),U32.and(re,31),Nil{}},pc),
        kx(aa6,cfid,cand,al,pc,args,0,obs)})
    case Con{_,t} _: jo(aa6,aaw,uses,ar,al,cand,rc,t,st)
type C9 is Data:
  C9{ac1: U32Map,par: U32Map,ac3: U32Map,any: Bool}
def oh(+fid: U32,+cand: U32Map,+obs: U32Map,n: Nat,+idx: U32,pl: C9) -> C9:
  match n pl:
    case 0n _: pl
    case 1n+p C9{+pi,+pa,+pc,+any}:
      +k = m3(fid,idx)
      +ck = um_get(cand,k)
      +c = um_get(obs,k)
      ok = Bool.and(U32.is_ne(ck,0),Bool.and(U32.is_ne(c,0),Bool.and(U32.is_ne(c,4294967295),U32.is_ne(c,4294967292))))
      cinfo = Bool.pick(U32,U32.is_eq(c,4294967294),Bool.pick(U32,U32.is_ge(ck,64),4294967294,4294967293),c)
      Bool.pick(C9,ok,C9{um_set(pi,fid,U32.add(idx,1)),um_set(pa,fid,U32.and(ck,31)),um_set(pc,fid,cinfo),True{}},
        oh(fid,cand,obs,p,U32.add(idx,1),C9{pi,pa,pc,any}))
def gf(+pi1: U32,+k1: U32,+al: U32Map,ops: List<&2,IrOp>,st: CA<U32Map,U32>) -> CA<U32Map,U32>:
  match ops st:
    case Nil{} _: st
    case Con{ICopy{+d,+s},t} CA{+ex,+nr}:
      need = Bool.and(U32.is_ne(d,s),Bool.and(U32.is_eq(um_get(al,d),pi1),U32.is_zero(um_get(ex,d))))
      gf(pi1,k1,al,t,Bool.pick(CA<U32Map,U32>,need,CA{um_set(ex,d,U32.add(nr,1)),U32.add(nr,k1)},CA{ex,nr}))
    case Con{IKeep{+d,+s},t} CA{+ex,+nr}:
      need = Bool.and(U32.is_ne(d,s),Bool.and(U32.is_eq(um_get(al,d),pi1),U32.is_zero(um_get(ex,d))))
      gf(pi1,k1,al,t,Bool.pick(CA<U32Map,U32>,need,CA{um_set(ex,d,U32.add(nr,1)),U32.add(nr,k1)},CA{ex,nr}))
    case Con{_,t} _: gf(pi1,k1,al,t,st)
def ep(+v: U32,+ex: U32Map,+k1: U32) -> List<&2,U32>:
  Con{v,opt_ww_seq(U32.to_nat(k1),U32.sub(um_get(ex,v),1))}
def jx(ds: List<&2,U32>,ss: List<&2,U32>,acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match ds ss:
    case Con{d,dt} Con{s,st}: jx(dt,st,Con{IKeep{d,s},acc})
    case _ _: acc
def ud(+ar: U32,+pi1: U32,+k1: U32,+cinfo: U32,+al: U32Map,+ex: U32Map,op: IrOp,+acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match op:
    case ITake{+ds,+s}: Bool.pick(List<&2,IrOp>,U32.is_eq(um_get(al,s),pi1),ed(ds,ep(s,ex,k1),acc),Con{ITake{ds,s},acc})
    case ITag{+d,+s}:
      Con{Bool.pick(IrOp,U32.is_eq(um_get(al,s),pi1),
        Bool.pick(IrOp,U32.is_eq(cinfo,4294967294),ICopy{d,U32.add(ar,k1)},IConst{d,U32.sub(cinfo,1)}),ITag{d,s}),acc}
    case ISink{+s}: Bool.pick(List<&2,IrOp>,U32.is_eq(um_get(al,s),pi1),je(ep(s,ex,k1),acc),Con{ISink{s},acc})
    case IKeep{+d,+s}:
      Bool.pick(List<&2,IrOp>,U32.is_eq(um_get(al,s),pi1),jx(ep(d,ex,k1),ep(s,ex,k1),acc),Con{IKeep{d,s},acc})
    case ICopy{+d,+s}:
      Bool.pick(List<&2,IrOp>,U32.is_eq(um_get(al,s),pi1),ed(ep(d,ex,k1),ep(s,ex,k1),acc),Con{ICopy{d,s},acc})
    case other: Con{other,acc}
type CU is Data:
  CU{aa7: List<&2,IrOp>,nr: U32}
def oi(+pi1: U32,+k1: U32,+cid: U32,+al: U32Map,+ex: U32Map,fs: List<&2,U32>,+aa7: List<&2,
  IrOp>,+nr: U32) -> CB<List<&2,U32>,List<&2,IrOp>,U32>:
  match fs:
    case Nil{}: CB{Nil{},aa7,nr}
    case Con{+v,t}:
      +hit = U32.is_eq(um_get(al,v),pi1)
      cq(List<&2,U32>,List<&2,IrOp>,U32,CB<List<&2,U32>,List<&2,IrOp>,U32>,oi(pi1,k1,cid,al,ex,t,
          Bool.pick(List<&2,IrOp>,hit,Con{ICtor{nr,cid,ep(v,ex,k1)},aa7},aa7),Bool.pick(U32,hit,U32.add(nr,1),nr)),
        ft => or2 => nr2 => CB{Con{Bool.pick(U32,hit,nr,v),ft},or2,nr2})
def ij(+ar: U32,+pi1: U32,+k1: U32,+cinfo: U32,+al: U32Map,+ex: U32Map,ops: List<&2,IrOp>,st: CU) -> CU:
  match ops st:
    case Nil{} _: st
    case Con{ICtor{d,c2,fs},t} CU{acc,nr}:
      ij(ar,pi1,k1,cinfo,al,ex,t,cq(List<&2,U32>,List<&2,IrOp>,U32,CU,oi(pi1,k1,U32.sub(cinfo,1),al,ex,fs,acc,nr),
          fs2 => orev2 => nr2 => CU{Con{ICtor{d,c2,fs2},orev2},nr2}))
    case Con{op,t} CU{acc,nr}: ij(ar,pi1,k1,cinfo,al,ex,t,CU{ud(ar,pi1,k1,cinfo,al,ex,op,acc),nr})
def wy(+rm: BQ,term: IrTerm) -> IrTerm:
  match term:
    case TBr{c,tb,fb}: TBr{cj(rm,c),tb,fb}
    case TSwitch{s,arms,db}: TSwitch{cj(rm,s),arms,db}
    case TRet{v}: TRet{cj(rm,v)}
    case TTailCall{fid,args}: TTailCall{fid,e9(rm,args)}
    case other: other
def eo(term: IrTerm,m: U32Map) -> U32Map: du(opt_term_uses_list(term),m)
def gq(+aax: U32,+aay: U32Map,+sc: U32Map,blks: List<&2,IrBlock>,abz: Bool) -> Bool:
  match blks:
    case Nil{}: abz
    case Con{IrBlock{_,_,TRet{rv}},t}: Bool.and(U32.is_eq(um_get(sc,rv),1),gq(aax,aay,sc,t,True{}))
    case Con{IrBlock{_,_,TTailCall{+cfid,_}},t}:
      +is_other_sc = Bool.and(U32.is_ne(cfid,aax),U32.is_ne(um_get(aay,cfid),0))
      Bool.and(Bool.or(U32.is_eq(cfid,aax),is_other_sc),gq(aax,aay,sc,t,Bool.or(abz,is_other_sc)))
    case Con{_,t}: gq(aax,aay,sc,t,abz)
def qt(cm: U32Map,term: IrTerm) -> IrTerm: wy(DJ{cm},term)
def qh(+aaw: U32Map,+ar: U32,+gcm: U32Map,+preds: U32Map,+ab1: U32Map,blks: List<&2,IrBlock>,
  +abx: RaVec<CA<RaVec<A2>,U32>>) -> List<&2,IrBlock>:
  match blks:
    case Nil{}: Nil{}
    case Con{IrBlock{+id,+ops,+term},t}:
      bj(RaVec<A2>,U32,List<&2,IrBlock>,c8(CA<RaVec<A2>,U32>,CA{RVEmpty{},0},id,abx),
        +cm0 => cnt0 => cq(List<&2,IrOp>,U32Map,CA<RaVec<A2>,U32>,List<&2,IrBlock>,
        e6(aaw,ar,ops,DB{gcm,opt_foldl0(~IrOp,~U32Map,~(o => a => g7(o,a)),ops,UM0{}),cm0,cm0,cnt0,Nil{}}),
        abq => cm2 => dc2 => Con{IrBlock{id,abq,qt(cm2,term)},
        qh(aaw,ar,gcm,preds,ab1,t,wl(preds,ab1,id,term,dc2,abx))}))
def y4(+id: U32,+aax: U32,rev: List<&2,IrOp>,+rv: U32) -> IrBlock:
  match rev:
    case Con{ICallDirect{+d,+cfid,+args},+rest}:
      Bool.pick(IrBlock,Bool.and(U32.is_eq(d,rv),U32.is_eq(cfid,aax)),
        IrBlock{id,b5k_list_rev(IrOp,rest),TTailCall{cfid,args}},
        IrBlock{id,b5k_list_rev(IrOp,Con{ICallDirect{d,cfid,args},rest}),TRet{rv}})
    case r: IrBlock{id,b5k_list_rev(IrOp,r),TRet{rv}}
def py(fuel: Nat,+fns: List<&2,IrFn>,st: CA<U32Map,Bool>) -> U32Map:
  match fuel st:
    case 0n CA{m,_}: m
    case _ CA{m,False{}}: m
    case 1n+p CA{m,True{}}:
      py(p,fns,opt_foldl0(~IrFn,~CA<U32Map,Bool>,~(f => s => opt_un_fn(CA<U32Map,Bool>,f,
        fid => _ => _ => _ => _ => _ => _ => blks => bj(U32Map,Bool,CA<U32Map,Bool>,s,
        +m0 => +chg => Bool.pick(CA<U32Map,Bool>,U32.is_ne(um_get(m0,fid),0),ee(~CA<U32Map,Bool>,
            ~(_ => ops => tm => s0 => (+s1 = fy(ops,s0); +cf = g3(tm);
            Bool.pick(CA<U32Map,Bool>,U32.is_zero(cf),s1,en(s1,U32.sub(cf,1))))),
            blks,CA{m0,chg}),CA{m0,chg})))),fns,CA{m,False{}}))
def oz(+fns: List<&2,IrFn>) -> U32Map:
  py(32n,fns,CA{opt_foldl0(~IrFn,~U32Map,~(f => acc => opt_un_fn(U32Map,f,
    +fi => _ => _ => _ => esc => eff => is_m => _ => (+ac = acc;
    Bool.pick(U32Map,Bool.or(U32.is_lt(fi,3),Bool.or(esc,Bool.or(eff,is_m))),um_set(ac,fi,1),ac)))),fns,UM0{}),True{}})
def j0(+abm: Bool,+cc: U32Map,+leaf: Bool,+ab0: U32,+abu: U32,fns: List<&2,IrFn>,bank: InlBank) -> InlBank:
  match fns bank:
    case Nil{} _: bank
    case Con{IrFn{+fid,_,+ar,+nregs,_,eff,is_m,+blks},t} InlBank{+has,+tr}:
      acw = Bool.and(U32.is_ge(fid,3),Bool.and(Bool.not(eff),Bool.not(is_m)))
      b1 = low_if(InlBank,acw,_ => opt_collect_put(Bool.and(Bool.or(Bool.not(abm),U32.is_eq(um_get(cc,fid),1)),
          Bool.and(U32.is_lt(fid,2048),Bool.and(U32.is_le(nregs,Bool.pick(U32,abm,640,320)),
              Bool.and(U32.is_ge(b5k_list_len(IrBlock,blks),1),Bool.and(U32.is_le(b5k_list_len(IrBlock,blks),abu),
                  Bool.and(U32.is_le(jw(blks,0),ab0),hj(~CB<Bool,Bool,U32>,
                  ~(e => _ => ops => tm => cq(Bool,Bool,U32,Bool,e,+lf => tco => +fi0 => (+cf = g3(tm);
                    Bool.and(dq(D3{lf,fi0},ops),Bool.or(U32.is_zero(cf),
                        Bool.and(Bool.not(Bool.and(lf,Bool.not(tco))),U32.is_ne(U32.sub(cf,1),fi0))))))),
                  CB{leaf,abm,fid},blks))))))),fid,ar,nregs,blks,has,tr),_ => InlBank{has,tr})
      j0(abm,cc,leaf,ab0,abu,t,b1)
def hn(+aa3: Bool,+fid: U32,blks: List<&2,IrBlock>,has_tc: Bool) -> Bool:
  match blks:
    case Nil{}: has_tc
    case Con{IrBlock{_,ops,TTailCall{+cfid,_}},t}:
      Bool.and(U32.is_eq(cfid,fid),Bool.and(dq(C6{aa3},ops),hn(aa3,fid,t,True{})))
    case Con{IrBlock{_,ops,_},t}: Bool.and(dq(C6{aa3},ops),hn(aa3,fid,t,has_tc))
def j3(+abr: Bool,+cc: U32Map,fns: List<&2,IrFn>,bank: InlBank) -> InlBank:
  match fns bank:
    case Nil{} _: bank
    case Con{IrFn{+fid,_,+ar,+nregs,_,eff,is_m,+blks},t} InlBank{+has,+tr}:
      acw = Bool.and(U32.is_ge(fid,3),Bool.and(Bool.not(eff),Bool.not(is_m)))
      +cc_f = um_get(cc,fid)
      +acx = Bool.and(abr,Bool.and(U32.is_ge(cc_f,1),U32.is_le(cc_f,8)))
      +max_ar = Bool.pick(U32,acx,12,8)
      +max_bk = Bool.pick(U32,acx,14,6)
      +max_op = Bool.pick(U32,acx,96,36)
      +aa3 = Bool.and(abr,Bool.and(U32.is_le(cc_f,8),
          Bool.and(U32.is_le(ar,Bool.pick(U32,acx,12,6)),Bool.not(dz(FI{},blks)))))
      +max_nr = Bool.pick(U32,aa3,512,Bool.pick(U32,acx,128,48))
      b1 = low_if(InlBank,Bool.and(acw,Bool.or(Bool.not(abr),aa3)),_ => opt_collect_put(Bool.and(U32.is_lt(fid,2048),
          Bool.and(U32.is_le(ar,max_ar),Bool.and(U32.is_le(nregs,max_nr),
              Bool.and(U32.is_ge(b5k_list_len(IrBlock,blks),1),Bool.and(U32.is_le(b5k_list_len(IrBlock,blks),max_bk),
                  Bool.and(U32.is_le(jw(blks,0),max_op),hn(aa3,fid,blks,False{}))))))),fid,ar,nregs,blks,has,tr),
        _ => InlBank{has,tr})
      j3(abr,cc,t,b1)
def z7(is_self: Bool,is_tail: Bool,+bv: U32,+bb: U32,+car: U32,+scr: U32,+dst: U32,+cont: U32,id: U32,
  ops: List<&2,IrOp>,cfid: U32,+args: List<&2,U32>) -> IrBlock:
  match is_self is_tail:
    case True{} _:
      IrBlock{U32.add(bb,id),b5k_list_rev(IrOp,n7(True{},bv,car,scr,args,0,
        n7(False{},bv,car,scr,args,0,cu(bv,ops,Nil{})))),TJmp{bb}}
    case False{} True{}: IrBlock{U32.add(bb,id),b5k_list_rev(IrOp,cu(bv,ops,Nil{})),TTailCall{cfid,e9(EF{bv},args)}}
    case False{} False{}:
      IrBlock{U32.add(bb,id),b5k_list_rev(IrOp,Con{ICallDirect{dst,cfid,e9(EF{bv},args)},cu(bv,ops,Nil{})}),TJmp{cont}}
def wg(is_tail: Bool,+aa0: Bool,+callee: U32,+car: U32,+scr: U32,+bv: U32,+bb: U32,+dst: U32,
  +cont: U32,blk: IrBlock) -> IrBlock:
  match is_tail blk:
    case True{} IrBlock{id,ops,TRet{rv}}:
      IrBlock{U32.add(bb,id),b5k_list_rev(IrOp,cu(bv,ops,Nil{})),TRet{U32.add(bv,rv)}}
    case False{} IrBlock{id,ops,TRet{rv}}:
      IrBlock{U32.add(bb,id),b5k_list_rev(IrOp,Con{ICopy{dst,U32.add(bv,rv)},cu(bv,ops,Nil{})}),TJmp{cont}}
    case _ IrBlock{id,ops,TTailCall{+cfid,+args}}:
      z7(Bool.and(aa0,Bool.and(U32.is_eq(cfid,callee),U32.is_eq(b5k_u32_list_len(args),car))),
        is_tail,bv,bb,car,scr,dst,cont,id,ops,cfid,args)
    case _ IrBlock{id,ops,TJmp{tgt}}: IrBlock{U32.add(bb,id),b5k_list_rev(IrOp,cu(bv,ops,Nil{})),TJmp{U32.add(bb,tgt)}}
    case _ IrBlock{id,ops,TBr{c,tb,fb}}:
      IrBlock{U32.add(bb,id),b5k_list_rev(IrOp,cu(bv,ops,Nil{})),TBr{U32.add(bv,c),U32.add(bb,tb),U32.add(bb,fb)}}
    case _ IrBlock{id,ops,TSwitch{s,arms,db}}:
      IrBlock{U32.add(bb,id),b5k_list_rev(IrOp,cu(bv,ops,Nil{})),
        TSwitch{U32.add(bv,s),opt_shift_arms(bb,arms),U32.add(bb,db)}}
    case _ IrBlock{id,ops,TFail{c}}: IrBlock{U32.add(bb,id),b5k_list_rev(IrOp,cu(bv,ops,Nil{})),TFail{c}}
def m8(+is_tail: Bool,+aa0: Bool,+callee: U32,+car: U32,+scr: U32,+bv: U32,+bb: U32,+dst: U32,
  +cont: U32,blks: List<&2,IrBlock>,acc: List<&2,IrBlock>) -> List<&2,IrBlock>:
  match blks:
    case Nil{}: acc
    case Con{b,t}:
      m8(is_tail,aa0,callee,car,scr,bv,bb,dst,cont,t,Con{wg(is_tail,aa0,callee,car,scr,bv,bb,dst,cont,b),acc})
def wj(ok: Bool,+aa0: Bool,+car: U32,+cnr: U32,+cmb: U32,cblks: List<&2,IrBlock>,+d: U32,
  +cfid: U32,+args: List<&2,U32>,+cid: U32,+aa7: List<&2,IrOp>,+aa4: List<&2,IrBlock>,+nr: U32,+nb: U32,
  +bud: U32) -> CH:
  match ok cblks:
    case False{} _: CH{cid,Con{ICallDirect{d,cfid,args},aa7},aa4,nr,nb,bud}
    case True{} Con{IrBlock{_,cops,TRet{+rv}},Nil{}}:
      a2 = cu(nr,cops,he(args,nr,0,aa7))
      CH{cid,Con{ICopy{d,U32.add(nr,rv)},a2},aa4,U32.add(nr,U32.max(cnr,U32.max(car,U32.add(rv,1)))),nb,U32.sub(bud,1)}
    case True{} cblks0:
      +scr = U32.add(nr,U32.max(cnr,U32.max(car,1)))
      +cont = U32.add(nb,U32.add(cmb,1))
      brev1 = m8(False{},aa0,cfid,car,scr,nr,nb,d,cont,cblks0,
        Con{IrBlock{cid,b5k_list_rev(IrOp,he(args,nr,0,aa7)),TJmp{nb}},aa4})
      CH{cont,Nil{},brev1,Bool.pick(U32,aa0,U32.add(scr,car),scr),U32.add(cont,1),U32.sub(bud,1)}
def v6(+aa0: Bool,me: Maybe<&2,CK>,d: U32,cfid: U32,+args: List<&2,U32>,st: CH) -> CH:
  match me st:
    case None{} CH{cid,aa7,aa4,nr,nb,bud}: CH{cid,Con{ICallDirect{d,cfid,args},aa7},aa4,nr,nb,bud}
    case Some{CK{_,+car,cnr,cmb,cblks}} CH{cid,aa7,aa4,nr,nb,bud}:
      wj(U32.is_eq(b5k_u32_list_len(args),car),aa0,car,cnr,cmb,cblks,d,cfid,args,cid,aa7,aa4,nr,nb,bud)
def qq(+aa0: Bool,+aax: U32,+has: U32Map,+tr: RaVec<Maybe<&2,CK>>,ops: List<&2,IrOp>,st: CH) -> CH:
  match ops st:
    case Nil{} _: st
    case Con{ICallDirect{+d,+cfid,+args},t} CH{+cid,+aa7,+aa4,+nr,+nb,+bud}:
      can = Bool.and(U32.is_ne(cfid,aax),Bool.and(U32.is_gt(bud,0),Bool.and(U32.is_lt(nr,4096),
            Bool.and(U32.is_lt(nb,Bool.pick(U32,aa0,1024,512)),U32.is_ne(um_get(has,cfid),0)))))
      st1 = low_if(CH,can,_ => v6(aa0,ra_vec_get(Maybe<&2,CK>,6n,None{},cfid,tr),d,cfid,args,CH{cid,aa7,aa4,nr,nb,bud}),
        _ => CH{cid,Con{ICallDirect{d,cfid,args},aa7},aa4,nr,nb,bud})
      qq(aa0,aax,has,tr,t,st1)
    case Con{op,t} CH{cid,aa7,aa4,nr,nb,bud}: qq(aa0,aax,has,tr,t,CH{cid,Con{op,aa7},aa4,nr,nb,bud})
def vz(+aa0: Bool,me: Maybe<&2,CK>,+cfid: U32,+args: List<&2,U32>,st: CH) -> CH:
  match me st:
    case Some{CK{_,+car,+cnr,+cmb,+cblks}} CH{+cid,+aa7,+aa4,+nr,+nb,+bud}:
      +scr = U32.add(nr,U32.max(cnr,U32.max(car,1)))
      low_if(CH,U32.is_eq(b5k_u32_list_len(args),car),_ => CH{cid,Nil{},m8(True{},aa0,cfid,car,scr,nr,nb,0,0,cblks,
            Con{IrBlock{cid,b5k_list_rev(IrOp,he(args,nr,0,aa7)),TJmp{nb}},aa4}),
          Bool.pick(U32,aa0,U32.add(scr,car),scr),U32.add(nb,U32.add(cmb,1)),U32.sub(bud,1)},
        _ => CH{cid,Nil{},Con{IrBlock{cid,b5k_list_rev(IrOp,aa7),TTailCall{cfid,args}},aa4},nr,nb,bud})
    case None{} CH{+cid,aa7,aa4,nr,nb,bud}:
      CH{cid,Nil{},Con{IrBlock{cid,b5k_list_rev(IrOp,aa7),TTailCall{cfid,args}},aa4},nr,nb,bud}
def xf(+aa0: Bool,+aax: U32,+has: U32Map,+tr: RaVec<Maybe<&2,CK>>,term: IrTerm,st: CH) -> CH:
  match term st:
    case TTailCall{+cfid,+args} CH{+cid,+aa7,+aa4,+nr,+nb,+bud}:
      can = Bool.and(U32.is_ne(cfid,aax),Bool.and(U32.is_gt(bud,0),
          Bool.and(U32.is_lt(nr,2048),Bool.and(U32.is_lt(nb,256),U32.is_ne(um_get(has,cfid),0)))))
      low_if(CH,can,_ => vz(aa0,ra_vec_get(Maybe<&2,CK>,6n,None{},cfid,tr),cfid,args,CH{cid,aa7,aa4,nr,nb,bud}),
        _ => CH{cid,Nil{},Con{IrBlock{cid,b5k_list_rev(IrOp,aa7),TTailCall{cfid,args}},aa4},nr,nb,bud})
    case other CH{+cid,aa7,aa4,nr,nb,bud}: CH{cid,Nil{},Con{IrBlock{cid,b5k_list_rev(IrOp,aa7),other},aa4},nr,nb,bud}
def uy(+aa0: Bool,+aax: U32,+has: U32Map,+tr: RaVec<Maybe<&2,CK>>,blks: List<&2,IrBlock>,st: CH) -> B9:
  match blks st:
    case Nil{} CH{_,_,aa4,nr,_,_}: B9{b5k_list_rev(IrBlock,aa4),nr}
    case Con{IrBlock{id,ops,term},t} CH{_,_,aa4,nr,nb,bud}:
      uy(aa0,aax,has,tr,t,xf(aa0,aax,has,tr,term,qq(aa0,aax,has,tr,ops,CH{id,Nil{},aa4,nr,nb,bud})))
def g8(+has: U32Map,ops: List<&2,IrOp>,st: U32) -> U32:
  match ops:
    case Nil{}: st
    case Con{IArrOp{_,71,_},t}: g8(has,t,2)
    case Con{ICallDirect{_,cfid,_},t}: Bool.pick(U32,U32.is_ne(um_get(has,cfid),0),g8(has,t,st),0)
    case Con{ICallClosure{_,_,_},_}: 0
    case Con{IApply{_,_,_},_}: 0
    case Con{_,t}: g8(has,t,st)
def pz(+has: U32Map,blks: List<&2,IrBlock>,st: U32) -> Bool:
  match blks:
    case Nil{}: U32.is_eq(st,2)
    case Con{IrBlock{_,ops,term},t}:
      +cf = g3(term)
      +tok = Bool.or(U32.is_zero(cf),U32.is_ne(um_get(has,U32.sub(cf,1)),0))
      +s1 = Bool.pick(U32,tok,g8(has,ops,st),0)
      Bool.and(U32.is_ne(s1,0),pz(has,t,s1))
def opt_stc_is_pass(+aop: U32) -> Bool:
  Bool.or(Bool.and(U32.is_ge(aop,72),U32.is_le(aop,75)),Bool.and(U32.is_ge(aop,79),U32.is_le(aop,81)))
type BJ is Data:
  EO{}
  DM{}
  DP{p: U32}
  DH{fs: List<&2,U32>}
def d5(+cur: U32,+nv: U32) -> U32:
  Bool.pick(U32,U32.is_zero(nv),cur,Bool.pick(U32,Bool.or(U32.is_zero(cur),U32.is_eq(cur,nv)),nv,4294967295))
def j7(+rv: U32,+org: U32Map,+car: U32,ops_rev: List<&2,IrOp>) -> BJ:
  match ops_rev:
    case Nil{}:
      +o0 = um_get(org,rv)
      +o = Bool.pick(U32,Bool.and(U32.is_gt(o0,0),Bool.and(U32.is_le(o0,car),U32.is_le(o0,31))),o0,0)
      Bool.pick(BJ,U32.is_ne(o,0),DP{o},DM{})
    case Con{ICtor{d,_,fs},t}:
      Bool.pick(BJ,U32.is_eq(d,rv),DH{opt_mapl2(~U32,~U32Map,~U32,~U32,~(o => c => f => (+x = um_get(o,f);
          Bool.pick(U32,Bool.and(U32.is_gt(x,0),Bool.and(U32.is_le(x,c),U32.is_le(x,31))),x,0))),
        org,car,fs)},j7(rv,org,car,t))
    case Con{_,t}: j7(rv,org,car,t)
def p6(xs: List<&2,U32>,ys: List<&2,U32>) -> List<&2,U32>:
  match xs ys:
    case Con{+x,xt} Con{+y,yt}: Con{Bool.pick(U32,U32.is_eq(x,y),x,0),p6(xt,yt)}
    case _ _: Nil{}
def wh(a: BJ,b: BJ) -> BJ:
  match a b:
    case EO{} r: r
    case DP{+p1} DP{+p2}: Bool.pick(BJ,U32.is_eq(p1,p2),DP{p1},DM{})
    case DH{+f1} DH{+f2}: Bool.pick(BJ,U32.is_eq(b5k_u32_list_len(f1),b5k_u32_list_len(f2)),DH{p6(f1,f2)},DM{})
    case _ _: DM{}
def j8(+org: U32Map,+car: U32,blks: List<&2,IrBlock>,st: BJ) -> BJ:
  match blks:
    case Nil{}: st
    case Con{IrBlock{_,ops,TRet{rv}},t}: j8(org,car,t,wh(st,j7(rv,org,car,b5k_list_rev(IrOp,ops))))
    case Con{_,t}: j8(org,car,t,st)
def i3(op: IrOp,+org: U32Map) -> U32Map:
  match op:
    case ICopy{+d,s}: um_set(org,d,d5(um_get(org,d),um_get(org,s)))
    case IArrOp{Con{+da,_},+aop,Con{a,_}}:
      Bool.pick(U32Map,opt_stc_is_pass(aop),um_set(org,da,d5(um_get(org,da),um_get(org,a))),org)
    case _: org
def qb(+car: U32,+blks: List<&2,IrBlock>) -> U32Map:
  o1 = ew(~U32Map,~(op => o => i3(op,o)),blks,d9(U32.to_nat(car),0,UM0{}))
  ew(~U32Map,~(op => o => i3(op,o)),blks,ew(~U32Map,~(op => o => i3(op,o)),blks,o1))
def wc(me: Maybe<&2,CK>) -> BJ:
  match me:
    case Some{CK{_,+car,_,_,+cblks}}: j8(qb(car,cblks),car,cblks,EO{})
    case None{}: DM{}
def qe(ds: List<&2,U32>,os: List<&2,U32>,+org: U32Map) -> U32Map:
  match ds os:
    case Con{+d,dt} Con{+o,ot}: qe(dt,ot,Bool.pick(U32Map,U32.is_ne(o,0),um_set(org,d,d5(um_get(org,d),o)),org))
    case _ _: org
def xg(+d: U32,+args: List<&2,U32>,r: BJ,st: CA<U32Map,RaVec<List<&2,U32>>>) -> CA<U32Map,RaVec<List<&2,U32>>>:
  match r st:
    case DP{+p} CA{+org,rfs}:
      +a = low_nth(U32,U32.to_nat(U32.sub(p,1)),4294967295,args)
      +ao = Bool.pick(U32,U32.is_eq(a,4294967295),0,um_get(org,a))
      CA{Bool.pick(U32Map,U32.is_ne(ao,0),um_set(org,d,d5(um_get(org,d),ao)),org),rfs}
    case DH{fs} CA{+org,rfs}:
      CA{org,opt_rv_put(List<&2,U32>,U32.is_lt(d,4096),6n,d,
        opt_mapl2(~U32,~U32Map,~List<&2,U32>,~U32,~(o => ag => +p => (+a = Bool.pick(U32,U32.is_zero(p),
          4294967295,low_nth(U32,U32.to_nat(U32.sub(p,1)),4294967295,ag));
          Bool.pick(U32,U32.is_eq(a,4294967295),0,um_get(o,a)))),org,args,fs),rfs)}
    case _ s: s
def mz(ev: InlBank,op: IrOp,st: CA<U32Map,RaVec<List<&2,U32>>>) -> CA<U32Map,RaVec<List<&2,U32>>>:
  InlBank{+has,+tr} = ev
  match op st:
    case ICopy{+d,s} CA{+org,rfs}: CA{um_set(org,d,d5(um_get(org,d),um_get(org,s))),rfs}
    case IArrOp{Con{+da,_},+aop,Con{a,_}} CA{+org,rfs}:
      CA{Bool.pick(U32Map,opt_stc_is_pass(aop),um_set(org,da,d5(um_get(org,da),um_get(org,a))),org),rfs}
    case ICallDirect{+d,+cfid,+args} +s:
      low_if(CA<U32Map,RaVec<List<&2,U32>>>,U32.is_ne(um_get(has,cfid),0),
        _ => xg(d,args,wc(ra_vec_get(Maybe<&2,CK>,6n,None{},cfid,tr)),s),_ => s)
    case ITake{ds,+s} CA{org,+rfs}:
      os = Bool.pick(List<&2,U32>,U32.is_lt(s,4096),ra_vec_get(List<&2,U32>,6n,Nil{},s,rfs),Nil{})
      CA{qe(ds,os,org),rfs}
    case _ s: s
def yw(ev: CA<U32Map,U32>,op: IrOp,+m: U32) -> U32:
  CA{org,+ar} = ev
  match op:
    case IArrOp{_,+aop,Con{a,_}}:
      +ao = um_get(org,a)
      +ok = Bool.and(Bool.or(Bool.and(U32.is_ge(aop,72),U32.is_le(aop,74)),
        Bool.and(U32.is_ge(aop,78),U32.is_le(aop,81))),
        Bool.and(U32.is_gt(ao,0),Bool.and(U32.is_le(ao,ar),U32.is_le(ao,31))))
      Bool.pick(U32,ok,U32.or(m,U32.shln(1,U32.to_nat(U32.sub(ao,1)))),m)
    case _: m
def uw(me: Maybe<&2,CK>) -> U32:
  match me:
    case Some{CK{_,+car,_,_,+cblks}}:
      d7(~CA<U32Map,U32>,~U32,~(e => op => k => yw(e,op,k)),CA{qb(car,cblks),car},cblks,0)
    case None{}: 0
def nj(+aca: U32Map,+car: U32,+apm: U32,args: List<&2,U32>,+idx: U32,+am: U32) -> U32:
  match args:
    case Nil{}: am
    case Con{+a,t}:
      +need = Bool.and(U32.is_lt(idx,31),U32.is_ne(U32.and(apm,U32.shln(1,U32.to_nat(idx))),0))
      +ao = um_get(aca,a)
      +is_p = Bool.and(U32.is_gt(ao,0),Bool.and(U32.is_le(ao,car),U32.is_le(ao,31)))
      +am1 = Bool.pick(U32,need,Bool.pick(U32,is_p,U32.or(am,U32.shln(1,U32.to_nat(U32.sub(ao,1)))),4294967295),am)
      Bool.pick(U32,U32.is_eq(am1,4294967295),4294967295,nj(aca,car,apm,t,U32.add(idx,1),am1))
def vq(n: Nat,+m: U32,+acc: U32) -> U32:
  match n:
    case 0n: acc
    case 1n+p: vq(p,U32.shrn(m,1n),U32.add(acc,U32.and(m,1)))
type CQ is Data:
  CQ{mask: U32,am: U32,nc: U32,bad_tc: U32}
type DN is Data:
  DN{fid: U32,has: U32Map,tr: RaVec<Maybe<&2,CK>>,aca: U32Map,car: U32,gh: U32Map,gv: U32Map}
def wi(+ar: U32,op: IrOp,st: CC) -> CC:
  match op st:
    case IConst{+d,v} CC{+gh,+gv}:
      Bool.pick(CC,Bool.and(U32.is_ge(d,ar),U32.is_zero(um_get(gh,d))),
        CC{um_set(gh,d,1),um_set(gv,d,v)},CC{um_set(gh,d,2),gv})
    case _ CC{gh,gv}: CC{fx(E0{2},op,gh),gv}
def q8(me: Maybe<&2,CK>) -> Bool:
  match me:
    case Some{CK{_,_,_,_,cblks}}:
      U32.is_ge(ee(~U32,~(_ => _ => tm => +a => Bool.pick(U32,U32.is_eq(jg(tm),2),U32.add(a,1),a)),cblks,0),2)
    case None{}: False{}
def xk(+early: Bool,+gh: U32Map,+gv: U32Map,args: List<&2,U32>) -> Bool:
  match args:
    case Con{+a0,_}: Bool.and(U32.is_eq(um_get(gh,a0),1),U32.is_ge(um_get(gv,a0),Bool.pick(U32,early,513,128)))
    case Nil{}: False{}
def xy(ev: DN,op: IrOp,st: CQ) -> CQ:
  DN{_,+has,+tr,+aca,+car,+gh,+gv} = ev
  match op st:
    case ICallDirect{_,+cfid,+args} CQ{+m,+am,+nc,btc}:
      +has_f = U32.is_ne(um_get(has,cfid),0)
      +me = Bool.pick(Maybe<&2,CK>,has_f,ra_vec_get(Maybe<&2,CK>,6n,None{},cfid,tr),None{})
      +in_h = Bool.and(has_f,Bool.not(xk(q8(me),gh,gv,args)))
      +apm = Bool.pick(U32,in_h,uw(me),0)
      +am1 = Bool.pick(U32,in_h,nj(aca,car,apm,args,0,am),4294967295)
      +bad = Bool.or(Bool.not(in_h),U32.is_eq(am1,4294967295))
      CQ{Bool.pick(U32,bad,U32.or(m,8),U32.or(m,1)),Bool.pick(U32,bad,am,am1),U32.add(nc,1),btc}
    case IArrOp{_,+aop,Con{a,_}} CQ{+m,+am,nc,btc}:
      +ao = um_get(aca,a)
      +ok = Bool.and(Bool.or(Bool.and(U32.is_ge(aop,72),U32.is_le(aop,74)),
        Bool.and(U32.is_ge(aop,78),U32.is_le(aop,81))),
        Bool.and(U32.is_gt(ao,0),Bool.and(U32.is_le(ao,car),U32.is_le(ao,31))))
      CQ{m,Bool.pick(U32,ok,U32.or(am,U32.shln(1,U32.to_nat(U32.sub(ao,1)))),am),nc,btc}
    case IFlt{_,_} CQ{m,am,nc,btc}: CQ{U32.or(m,8),am,nc,btc}
    case IBin{_,+bop,_,_} CQ{+m,am,nc,btc}:
      CQ{Bool.pick(U32,Bool.and(U32.is_ge(bop,10),U32.is_le(bop,13)),U32.or(m,8),m),am,nc,btc}
    case _ _: st
def we(ev: DN,term: IrTerm,st: CQ) -> CQ:
  DN{+fid,_,_,+aca,_,_,_} = ev
  match term st:
    case TTailCall{cfid,args} CQ{+m1,+am1,+nc1,+btc}:
      Bool.pick(CQ,U32.is_eq(cfid,fid),CQ{U32.or(m1,2),am1,nc1,bj(U32,U32,U32,opt_foldl(~U32,~U32Map,~CA<U32,U32>,
          ~(o => a => s => bj(U32,U32,CA<U32,U32>,s,+ix => +b => CA{U32.add(ix,1),
            Bool.pick(U32,Bool.and(U32.is_lt(ix,24),U32.is_ne(um_get(o,a),U32.add(ix,1))),
              U32.or(b,U32.shln(1,U32.to_nat(ix))),b)})),aca,args,CA{0,btc}),_ => b => b)},CQ{m1,am1,nc1,btc})
    case _ s: s
def u9(st: CQ) -> Bool:
  CQ{m,+am,nc,btc} = st
  Bool.and(U32.is_eq(m,3),Bool.and(U32.is_le(nc,6),Bool.and(U32.is_le(vq(24n,am,0),8),U32.is_zero(U32.and(am,btc)))))
def xv(+aa6: U32,+al: U32Map,term: IrTerm,st: CG) -> CG:
  match term st:
    case TTailCall{cfid,+args} CG{+bp,+ta,+ht,+hs,+hr,+hrt}:
      Bool.pick(CG,U32.is_eq(cfid,aa6),p8(al,args,0,CG{bp,ta,ht,hs,hr,hrt}),CG{jh(DV{al},args,bp),ta,ht,hs,hr,hrt})
    case TBr{c,_,_} CG{bp,ta,ht,hs,hr,hrt}: CG{ig(DV{al},c,bp),ta,ht,hs,hr,hrt}
    case TSwitch{s,_,_} CG{bp,ta,ht,hs,hr,hrt}: CG{ig(DV{al},s,bp),ta,ht,hs,hr,hrt}
    case TRet{v} CG{bp,ta,ht,hs,hr,hrt}: CG{bp,ta,ht,hs,hr,ig(DV{al},v,hrt)}
    case _ _: st
def yn(+aa6: U32,+al: U32Map,+cand: U32Map,term: IrTerm,st: C5) -> U32Map:
  match term st:
    case TTailCall{cfid,args} C5{pc,obs}: kx(aa6,cfid,cand,al,pc,args,0,obs)
    case _ C5{_,obs}: obs
def qo(+aa6: U32,+aaw: U32Map,+uses: U32Map,+ar: U32,+al: U32Map,+cand: U32Map,+rc: U32Map,
  blks: List<&2,IrBlock>,obs: U32Map) -> U32Map:
  match blks:
    case Nil{}: obs
    case Con{IrBlock{_,ops,term},t}:
      qo(aa6,aaw,uses,ar,al,cand,rc,t,yn(aa6,al,cand,term,jo(aa6,aaw,uses,ar,al,cand,rc,ops,C5{RVEmpty{},obs})))
def qd(id: U32,+aa6: U32,+ar: U32,+pi1: U32,+k1: U32,+cinfo: U32,+al: U32Map,+ex: U32Map,
  r: CU,term: IrTerm,abh: List<&2,IrBlock>) -> B9:
  match r term:
    case CU{aa7,nr2} TTailCall{+cfid,+args}:
      B9{Con{IrBlock{id,b5k_list_rev(IrOp,aa7),low_if(IrTerm,U32.is_eq(cfid,aa6),_ => (+pi = U32.sub(pi1,1);
          +a = low_nth(U32,U32.to_nat(pi),4294967295,args);
          +acb = opt_ww_seq(U32.to_nat(k1),U32.sub(um_get(ex,a),1));
          tail = Bool.pick(List<&2,U32>,U32.is_eq(cinfo,4294967294),
            b5k_list_app(U32,acb,Con{U32.add(ar,k1),Nil{}}),acb);
          TTailCall{cfid,Bool.pick(List<&2,U32>,Bool.and(U32.is_ne(a,4294967295),U32.is_eq(um_get(al,a),pi1)),
            jd(args,pi,0,a,tail),args)}),_ => TTailCall{cfid,args})},abh},nr2}
    case CU{+aa7,+nr2} TRet{+v}:
      +hit = U32.is_eq(um_get(al,v),pi1)
      B9{Con{IrBlock{id,b5k_list_rev(IrOp,
        Bool.pick(List<&2,IrOp>,hit,Con{ICtor{nr2,U32.sub(cinfo,1),ep(v,ex,k1)},aa7},aa7)),
        TRet{Bool.pick(U32,hit,nr2,v)}},abh},Bool.pick(U32,hit,U32.add(nr2,1),nr2)}
    case CU{aa7,nr2} other: B9{Con{IrBlock{id,b5k_list_rev(IrOp,aa7),other},abh},nr2}
def kh(+aa6: U32,+ar: U32,+pi1: U32,+k1: U32,+cinfo: U32,+al: U32Map,+ex: U32Map,blks: List<&2,IrBlock>,st: B9) -> B9:
  match blks st:
    case Nil{} B9{abh,nr}: B9{b5k_list_rev(IrBlock,abh),nr}
    case Con{IrBlock{id,ops,term},t} B9{abh,nr}:
      kh(aa6,ar,pi1,k1,cinfo,al,ex,t,qd(id,aa6,ar,pi1,k1,cinfo,al,ex,
        ij(ar,pi1,k1,cinfo,al,ex,ops,CU{Nil{},nr}),term,abh))
def rn(+x: U32,xs: List<&2,U32>) -> Bool:
  match xs:
    case Nil{}: False{}
    case Con{h,t}: Bool.or(U32.is_eq(h,x),rn(x,t))
def k8(+a: U32,acc: List<&2,IrOp>) -> Bool:
  match acc:
    case Nil{}: False{}
    case Con{ICallDirect{d,_,args},t}: Bool.pick(Bool,rn(a,args),False{},Bool.or(U32.is_eq(d,a),k8(a,t)))
    case Con{op,t}: Bool.pick(Bool,rn(a,opt_op_uses_list(op)),False{},k8(a,t))
def hw(+a: U32,+tk: IrOp,acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match acc:
    case Nil{}: Con{tk,Nil{}}
    case Con{ICallDirect{+d,+cfid,+args},+t}:
      Bool.pick(List<&2,IrOp>,U32.is_eq(d,a),Con{tk,Con{ICallDirect{d,cfid,args},t}},
        Con{ICallDirect{d,cfid,args},hw(a,tk,t)})
    case Con{op,t}: Con{op,hw(a,tk,t)}
def ki(+a: U32,+pi: U32,+k: U32,+cinfo: U32,+args: List<&2,U32>,+acc: List<&2,IrOp>,+drop: U32Map,+nr: U32) -> CO:
  +abi = U32.is_eq(cinfo,4294967294)
  +tg = U32.add(nr,k)
  +acb = opt_ww_seq(U32.to_nat(U32.sub(k,1)),U32.add(nr,1))
  +tk: IrOp = ITake{opt_ww_seq(U32.to_nat(k),nr),a}
  acc1 = Bool.pick(List<&2,IrOp>,Bool.and(Bool.not(abi),k8(a,acc)),
    hw(a,tk,acc),Con{tk,Bool.pick(List<&2,IrOp>,abi,Con{ITag{tg,a},acc},acc)})
  CO{jd(args,pi,0,nr,Bool.pick(List<&2,U32>,abi,b5k_list_app(U32,acb,Con{tg,Nil{}}),acb)),acc1,drop,
    Bool.pick(U32,abi,U32.add(tg,1),tg)}
type CO is Data:
  CO{args: List<&2,U32>,acc: List<&2,IrOp>,drop: U32Map,nr: U32}
def v5(pe: AO,+a: U32,+pi: U32,+k: U32,+cinfo: U32,+args: List<&2,U32>,+acc: List<&2,
  IrOp>,+drop: U32Map,+nr: U32) -> CO:
  match pe:
    case DK{+v,+cid,ar,Con{+f0,+ft}}:
      +abi = U32.is_eq(cinfo,4294967294)
      low_if(CO,Bool.and(U32.is_eq(v,a),U32.is_eq(ar,k)),_ => CO{jd(args,pi,0,f0,
        Bool.pick(List<&2,U32>,abi,b5k_list_app(U32,ft,Con{nr,Nil{}}),ft)),
        Bool.pick(List<&2,IrOp>,abi,Con{IConst{nr,cid},acc},acc),um_set(drop,v,1),
        Bool.pick(U32,abi,U32.add(nr,1),nr)},_ => ki(a,pi,k,cinfo,args,acc,drop,nr))
    case _: ki(a,pi,k,cinfo,args,acc,drop,nr)
type CW is Data:
  CW{pc: RaVec<AO>,acc: List<&2,IrOp>,drop: U32Map,nr: U32}
def yc(-R: Type,r: CO,k: List<&2,U32> -> List<&2,IrOp> -> U32Map -> U32 -> R) -> R:
  CO{a,b,c,d} = r
  k(a,b,c,d)
type C7 is Data:
  C7{zinv: U32Map,suba: U32Map,subb: U32Map,sq: U32Map}
def gn(+aaw: U32Map,+uses: U32Map,+ar: U32,+b01: U32Map,+gh: U32Map,+gv: U32Map,ops: List<&2,IrOp>,st: C7) -> C7:
  match ops st:
    case Nil{} _: st
    case Con{ICmp{+d,0,+a,+b},t} C7{+zi,sa,sb,sq}:
      +za = Bool.and(U32.is_ne(um_get(gh,b),0),Bool.and(U32.is_zero(um_get(gv,b)),U32.is_ne(um_get(b01,a),0)))
      +zb = Bool.and(U32.is_ne(um_get(gh,a),0),Bool.and(U32.is_zero(um_get(gv,a)),U32.is_ne(um_get(b01,b),0)))
      +nv = Bool.pick(U32,za,U32.add(a,1),Bool.pick(U32,zb,U32.add(b,1),0))
      gn(aaw,uses,ar,b01,gh,gv,t,C7{Bool.pick(U32Map,U32.is_ne(nv,0),um_set(zi,d,nv),zi),sa,sb,sq})
    case Con{IBin{+d,1,+a,+b},t} C7{zi,+sa,+sb,sq}:
      +ok = Bool.and(U32.is_ge(d,ar),Bool.and(U32.is_eq(um_get(aaw,d),1),Bool.and(ai(aaw,ar,a),ai(aaw,ar,b))))
      gn(aaw,uses,ar,b01,gh,gv,t,C7{zi,Bool.pick(U32Map,ok,um_set(sa,d,U32.add(a,1)),sa),
        Bool.pick(U32Map,ok,um_set(sb,d,U32.add(b,1)),sb),sq})
    case Con{IBin{_,2,+a,+b},t} C7{zi,sa,sb,+sq}:
      gn(aaw,uses,ar,b01,gh,gv,t,C7{zi,sa,sb,
        Bool.pick(U32Map,Bool.and(U32.is_eq(a,b),U32.is_eq(um_get(uses,a),2)),um_set(sq,a,1),sq)})
    case Con{_,t} _: gn(aaw,uses,ar,b01,gh,gv,t,st)
def pg(+aaw: U32Map,+uses: U32Map,+ar: U32,+b01: U32Map,+gh: U32Map,+gv: U32Map,blks: List<&2,IrBlock>,st: C7) -> C7:
  match blks:
    case Nil{}: st
    case Con{IrBlock{_,ops,_},t}: pg(aaw,uses,ar,b01,gh,gv,t,gn(aaw,uses,ar,b01,gh,gv,ops,st))
type B2 is Data:
  GJ{}
  E4{d: U32,v: U32,j: U32}
  GC{d: U32,s: U32,j: U32}
def wp(mb: Maybe<&2,IrBlock>,+gh: U32Map,+gv: U32Map) -> B2:
  match mb:
    case Some{IrBlock{_,Con{IConst{d,v},Nil{}},TJmp{j}}}: E4{d,v,j}
    case Some{IrBlock{_,Con{ICopy{+d,+s},Nil{}},TJmp{+j}}}:
      Bool.pick(B2,U32.is_ne(um_get(gh,s),0),E4{d,um_get(gv,s),j},GC{d,s,j})
    case _: GJ{}
def z2(at: B2,af: B2,+sa: U32Map,+sb: U32Map,+sq: U32Map,+id: U32,+ops: List<&2,IrOp>,+c: U32,
  tb: U32,fb: U32,+nr: U32,+acc: List<&2,IrBlock>) -> B9:
  match at af:
    case E4{+dt,+vt,+jt} E4{df,+vf,jf}:
      +same = Bool.and(U32.is_eq(dt,df),U32.is_eq(jt,jf))
      +inv = U32.xor(vf,4294967295)
      +sar = Bool.and(U32.is_ge(vf,2147483648),
        Bool.and(U32.is_lt(vf,4294967295),U32.is_zero(U32.and(inv,U32.add(inv,1)))))
      Bool.pick(B9,Bool.and(same,Bool.and(U32.is_zero(vt),Bool.and(U32.is_ne(vf,0),Bool.not(sar)))),B9{Con{IrBlock{id,
          b5k_list_app(IrOp,ops,[IConst{nr,1},IBin{U32.add(nr,1),1,c,nr},IConst{U32.add(nr,2),vf},
            IBin{dt,5,U32.add(nr,1),U32.add(nr,2)}]),TJmp{jt}},acc},U32.add(nr,3)},
        Bool.pick(B9,Bool.and(same,Bool.and(U32.is_zero(vf),U32.is_ne(vt,0))),B9{Con{IrBlock{id,b5k_list_app(IrOp,ops,
              Bool.pick(List<&2,IrOp>,U32.is_eq(vt,1),[ICopy{dt,c}],
                [IUn{nr,0,c},IConst{U32.add(nr,1),vt},IBin{dt,5,nr,U32.add(nr,1)}])),TJmp{jt}},acc},
            Bool.pick(U32,U32.is_eq(vt,1),nr,U32.add(nr,2))},B9{Con{IrBlock{id,ops,TBr{c,tb,fb}},acc},nr}))
    case GC{+dt,+st,+jt} GC{df,+sf,jf}:
      +neg_sq = Bool.and(U32.is_eq(dt,df),Bool.and(U32.is_eq(jt,jf),Bool.and(U32.is_ne(um_get(sq,dt),0),
        Bool.and(U32.is_ne(um_get(sa,st),0),
        Bool.and(U32.is_eq(um_get(sa,st),um_get(sb,sf)),U32.is_eq(um_get(sb,st),um_get(sa,sf)))))))
      Bool.pick(B9,neg_sq,B9{Con{IrBlock{id,b5k_list_app(IrOp,ops,[ICopy{dt,st}]),TJmp{jt}},acc},nr},
        B9{Con{IrBlock{id,ops,TBr{c,tb,fb}},acc},nr})
    case _ _: B9{Con{IrBlock{id,ops,TBr{c,tb,fb}},acc},nr}
def r7(+b01: U32Map,+gh: U32Map,+gv: U32Map,+zi: U32Map,+sa: U32Map,+sb: U32Map,+sq: U32Map,
  +preds: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,blks: List<&2,IrBlock>,st: B9) -> B9:
  match blks st:
    case Nil{} B9{acc,nr}: B9{b5k_list_rev(IrBlock,acc),nr}
    case Con{IrBlock{+id,ops,TBr{+c0,+tb0,+fb0}},t} B9{acc,nr}:
      +inv = um_get(zi,c0)
      +c = Bool.pick(U32,U32.is_ne(inv,0),U32.sub(inv,1),c0)
      +tb = Bool.pick(U32,U32.is_ne(inv,0),fb0,tb0)
      +fb = Bool.pick(U32,U32.is_ne(inv,0),tb0,fb0)
      ok = Bool.and(U32.is_ne(um_get(b01,c),0),iw(preds,id,tb,fb))
      r7(b01,gh,gv,zi,sa,sb,sq,preds,bmap,t,
        z2(Bool.pick(B2,ok,wp(ra_vec_get(Maybe<&2,IrBlock>,5n,None{},tb,bmap),gh,gv),GJ{}),
          wp(ra_vec_get(Maybe<&2,IrBlock>,5n,None{},fb,bmap),gh,gv),sa,sb,sq,id,ops,c,tb,fb,nr,acc))
    case Con{b,t} B9{acc,nr}: r7(b01,gh,gv,zi,sa,sb,sq,preds,bmap,t,B9{Con{b,acc},nr})
def z4(mt2: Maybe<&2,IrBlock>,mf2: Maybe<&2,IrBlock>,+tb1: U32,acd: List<&2,IrOp>,+fb1: U32,
  ace: List<&2,IrOp>,rep: RaVec<Maybe<&2,IrBlock>>) -> RaVec<Maybe<&2,IrBlock>>:
  match mt2 mf2:
    case Some{IrBlock{_,opsT2,termT2}} Some{IrBlock{_,opsF2,termF2}}:
      ra_vec_set(Maybe<&2,IrBlock>,5n,fb1,Some{IrBlock{fb1,b5k_list_app(IrOp,ace,opsF2),termF2}},
        ra_vec_set(Maybe<&2,IrBlock>,5n,tb1,Some{IrBlock{tb1,b5k_list_app(IrOp,acd,opsT2),termT2}},rep))
    case _ _: rep
def aaf(mj: Maybe<&2,IrBlock>,+preds: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,+c: U32,+tb1: U32,
  acd: List<&2,IrOp>,+fb1: U32,ace: List<&2,IrOp>,+j1: U32,rep: RaVec<Maybe<&2,IrBlock>>) -> RaVec<Maybe<&2,IrBlock>>:
  match mj:
    case Some{IrBlock{_,Nil{},TBr{c2,+tb2,+fb2}}}:
      z4(Bool.pick(Maybe<&2,IrBlock>,Bool.and(U32.is_eq(c2,c),iw(preds,j1,tb2,fb2)),
        ra_vec_get(Maybe<&2,IrBlock>,5n,None{},tb2,bmap),None{}),
        ra_vec_get(Maybe<&2,IrBlock>,5n,None{},fb2,bmap),tb1,acd,fb1,ace,rep)
    case _: rep
def y9(mt1: Maybe<&2,IrBlock>,mf1: Maybe<&2,IrBlock>,+preds: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,
  +id: U32,+c: U32,+tb1: U32,+fb1: U32,rep: RaVec<Maybe<&2,IrBlock>>) -> RaVec<Maybe<&2,IrBlock>>:
  match mt1 mf1:
    case Some{IrBlock{_,acd,TJmp{+jt}}} Some{IrBlock{_,ace,TJmp{jf}}}:
      aaf(Bool.pick(Maybe<&2,IrBlock>,Bool.and(U32.is_eq(jt,jf),
        Bool.and(U32.is_lt(jt,1024),Bool.and(U32.is_ne(jt,id),U32.is_eq(um_get(preds,jt),2)))),
        ra_vec_get(Maybe<&2,IrBlock>,5n,None{},jt,bmap),None{}),preds,bmap,c,tb1,acd,fb1,ace,jt,rep)
    case _ _: rep
def n3(+aaw: U32Map,+ar: U32,+preds: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,blks: List<&2,IrBlock>,
  rep: RaVec<Maybe<&2,IrBlock>>) -> RaVec<Maybe<&2,IrBlock>>:
  match blks:
    case Nil{}: rep
    case Con{IrBlock{+id,_,TBr{+c,+tb1,+fb1}},t}:
      n3(aaw,ar,preds,bmap,t,y9(Bool.pick(Maybe<&2,IrBlock>,Bool.and(ai(aaw,ar,c),iw(preds,id,tb1,fb1)),
        ra_vec_get(Maybe<&2,IrBlock>,5n,None{},tb1,bmap),None{}),
        ra_vec_get(Maybe<&2,IrBlock>,5n,None{},fb1,bmap),preds,bmap,id,c,tb1,fb1,rep))
    case Con{_,t}: n3(aaw,ar,preds,bmap,t,rep)
def wo(op: IrOp) -> Bool:
  match op:
    case IConst{_,_}: True{}
    case IFlt{_,_}: True{}
    case ICopy{_,_}: True{}
    case IBin{_,_,_,_}: True{}
    case IUn{_,_,_}: True{}
    case ICmp{_,_,_,_}: True{}
    case ITag{_,_}: True{}
    case IArrOp{Con{_,Nil{}},78,_}: True{}
    case _: False{}
def zh(+aaw: U32Map,+ar: U32,+ab3: Bool,+pd: U32Map,op: IrOp) -> U32:
  match op:
    case IBin{+d,+bop,a,b}:
      Bool.pick(U32,Bool.and(U32.is_ne(bop,3),Bool.and(U32.is_ne(bop,4),Bool.and(U32.is_ge(d,ar),
        Bool.and(U32.is_eq(um_get(aaw,d),1),Bool.and(U32.is_zero(um_get(pd,a)),U32.is_zero(um_get(pd,b))))))),
        U32.or(U32.shln(U32.add(d,1),3n),Bool.pick(U32,U32.is_eq(bop,2),4,1)),0)
    case IUn{+d,_,s}:
      Bool.pick(U32,Bool.and(U32.is_ge(d,ar),Bool.and(U32.is_eq(um_get(aaw,d),1),U32.is_zero(um_get(pd,s)))),
        U32.or(U32.shln(U32.add(d,1),3n),1),0)
    case ICmp{+d,_,a,b}:
      Bool.pick(U32,Bool.and(U32.is_ge(d,ar),Bool.and(U32.is_eq(um_get(aaw,d),1),
        Bool.and(U32.is_zero(um_get(pd,a)),U32.is_zero(um_get(pd,b))))),
        U32.or(U32.shln(U32.add(d,1),3n),1),0)
    case IConst{+d,_}:
      Bool.pick(U32,Bool.and(U32.is_ge(d,ar),U32.is_eq(um_get(aaw,d),1)),U32.or(U32.shln(U32.add(d,1),3n),1),0)
    case IArrOp{Con{+d,Nil{}},78,Con{+a,Con{+i,Nil{}}}}:
      Bool.pick(U32,Bool.and(ab3,Bool.and(U32.is_ge(d,ar),Bool.and(U32.is_eq(um_get(aaw,d),1),
        Bool.and(U32.is_zero(um_get(pd,a)),U32.is_zero(um_get(pd,i)))))),U32.or(U32.shln(U32.add(d,1),3n),4),0)
    case _: 0
type CX is Data:
  CX{ut: U32Map,uf: U32Map,keep: List<&2,IrOp>,st: List<&2,IrOp>,sf: List<&2,IrOp>,ct: U32,cf: U32}
def y6(acy: Bool,ac4: Bool,+op: IrOp,abt: U32,ut: U32Map,uf: U32Map,keep: List<&2,IrOp>,
  st: List<&2,IrOp>,sf: List<&2,IrOp>,ct: U32,cf: U32) -> CX:
  match acy ac4:
    case True{} _: CX{g6(op,ut),uf,keep,Con{op,st},sf,U32.add(ct,abt),cf}
    case False{} True{}: CX{ut,g6(op,uf),keep,st,Con{op,sf},ct,U32.add(cf,abt)}
    case _ _: CX{ut,uf,Con{op,keep},st,sf,ct,cf}
def j6(+aaw: U32Map,+uses: U32Map,+ar: U32,+okt: Bool,+okf: Bool,ops_rev: List<&2,IrOp>,
  +ab3: Bool,+pd: U32Map,s: CX) -> CX:
  match ops_rev s:
    case Nil{} _: s
    case Con{+op,t} CX{+ut,+uf,keep,st,sf,ct,cf}:
      +inf = zh(aaw,ar,ab3,pd,op)
      +d = U32.sub(U32.shrn(inf,3n),1)
      +tu = Bool.pick(U32,U32.is_ne(inf,0),um_get(uses,d),0)
      +acy = Bool.and(okt,Bool.and(U32.is_ne(tu,0),U32.is_eq(um_get(ut,d),tu)))
      +ac4 = Bool.and(Bool.not(acy),Bool.and(okf,Bool.and(U32.is_ne(tu,0),U32.is_eq(um_get(uf,d),tu))))
      +kept = Bool.not(Bool.or(acy,ac4))
      +m1 = Bool.pick(Bool,kept,Bool.and(ab3,wo(op)),ab3)
      +pd1 = Bool.pick(U32Map,kept,g7(op,pd),pd)
      j6(aaw,uses,ar,okt,okf,t,m1,pd1,y6(acy,ac4,op,U32.and(inf,7),ut,uf,keep,st,sf,ct,cf))
type CE is Data:
  CE{blks_rev: List<&2,IrBlock>,abb: RaVec<List<&2,IrOp>>}
def tj(is_t: Bool,id: U32,c: U32,+tb: U32,+fb: U32,s: CX,acc: List<&2,IrBlock>,abb: RaVec<List<&2,IrOp>>) -> CE:
  match is_t s:
    case True{} CX{_,_,k2,st2,_,_,_}: CE{Con{IrBlock{id,k2,TBr{c,tb,fb}},acc},ra_vec_set(List<&2,IrOp>,5n,tb,st2,abb)}
    case False{} CX{_,_,k2,_,sf2,_,_}: CE{Con{IrBlock{id,k2,TBr{c,tb,fb}},acc},ra_vec_set(List<&2,IrOp>,5n,fb,sf2,abb)}
def yo(wt: Bool,wf: Bool,id: U32,orig: List<&2,IrOp>,c: U32,+tb: U32,+fb: U32,aaw: U32Map,
  uses: U32Map,ar: U32,ut0: U32Map,uf0: U32Map,keep: List<&2,IrOp>,st: List<&2,IrOp>,sf: List<&2,IrOp>,
  acc: List<&2,IrBlock>,abb: RaVec<List<&2,IrOp>>) -> CE:
  match wt wf:
    case False{} False{}: CE{Con{IrBlock{id,orig,TBr{c,tb,fb}},acc},abb}
    case True{} True{}:
      CE{Con{IrBlock{id,keep,TBr{c,tb,fb}},acc},
        ra_vec_set(List<&2,IrOp>,5n,fb,sf,ra_vec_set(List<&2,IrOp>,5n,tb,st,abb))}
    case True{} False{}:
      tj(True{},id,c,tb,fb,j6(aaw,uses,ar,True{},False{},b5k_list_rev(IrOp,orig),True{},UM0{},
        CX{ut0,UM0{},Nil{},Nil{},Nil{},0,0}),acc,abb)
    case False{} True{}:
      tj(False{},id,c,tb,fb,j6(aaw,uses,ar,False{},True{},b5k_list_rev(IrOp,orig),True{},UM0{},
        CX{UM0{},uf0,Nil{},Nil{},Nil{},0,0}),acc,abb)
type AU is Data:
  EA{}
  EC{src: U32,cid: U32}
  GW{src: U32,cid: U32}
def k9(xs: List<&2,U32>,ys: List<&2,U32>) -> Bool:
  match xs ys:
    case Nil{} Nil{}: True{}
    case Con{x,xt} Con{y,yt}: Bool.and(U32.is_eq(x,y),k9(xt,yt))
    case _ _: False{}
def iq(+preds: U32Map,+bid: U32,+tgt: U32,tf: AU,fm: RaVec<AU>) -> RaVec<AU>:
  opt_rv_put(AU,Bool.and(U32.is_ne(tgt,0),bz(preds,bid,tgt)),5n,tgt,tf,fm)
def yq(tf: AU) -> Bool:
  match tf:
    case EA{}: True{}
    case _: False{}
def zw(+tm: U32Map,+preds: U32Map,+bid: U32,+tb: U32,+fb: U32,sc: CS,+fm: RaVec<AU>) -> RaVec<AU>:
  match sc:
    case CS{+has,+val,True{},+cop,+a,+b}:
      +acq = Bool.pick(U32,U32.is_zero(cop),tb,fb)
      +acr = Bool.pick(U32,U32.is_zero(cop),fb,tb)
      +ta = um_get(tm,a); +tb2 = um_get(tm,b)
      +can_ne = yq(c8(AU,EA{},bid,fm))
      +ok_a = Bool.and(U32.is_ne(ta,0),U32.is_ne(um_get(has,b),0))
      +ok_b = Bool.and(U32.is_ne(tb2,0),U32.is_ne(um_get(has,a),0))
      +fm1 = Bool.pick(RaVec<AU>,ok_a,iq(preds,bid,acq,EC{U32.sub(ta,1),um_get(val,b)},fm),fm)
      +fm2 = Bool.pick(RaVec<AU>,Bool.and(ok_a,can_ne),iq(preds,bid,acr,GW{U32.sub(ta,1),um_get(val,b)},fm1),fm1)
      +fm3 = Bool.pick(RaVec<AU>,ok_b,iq(preds,bid,acq,EC{U32.sub(tb2,1),um_get(val,a)},fm2),fm2)
      Bool.pick(RaVec<AU>,Bool.and(ok_b,can_ne),iq(preds,bid,acr,GW{U32.sub(tb2,1),um_get(val,a)},fm3),fm3)
    case _: fm
def j4(ops: List<&2,IrOp>,+tm: U32Map) -> U32Map:
  match ops:
    case Nil{}: tm
    case Con{ITag{d,s},t}: j4(t,um_set(tm,d,U32.add(s,1)))
    case Con{op,t}:
      +d1 = opt_op_dst1(op)
      j4(t,Bool.pick(U32Map,U32.is_ne(d1,0),um_set(tm,U32.sub(d1,1),0),tm))
def f4(+tm: U32Map,+gh: U32Map,+gv: U32Map,+preds: U32Map,blks: List<&2,IrBlock>,+fm: RaVec<AU>) -> RaVec<AU>:
  match blks:
    case Nil{}: fm
    case Con{IrBlock{+id,+ops,TBr{c,tb,fb}},t}:
      f4(tm,gh,gv,preds,t,zw(j4(ops,tm),preds,id,tb,fb,ey(c,ops,CS{gh,gv,False{},0,0,0}),fm))
    case Con{IrBlock{+id,+ops,TSwitch{s,arms,_}},t}:
      +ts = um_get(j4(ops,tm),s)
      f4(tm,gh,gv,preds,t,Bool.pick(RaVec<AU>,U32.is_ne(ts,0),opt_foldl3(~IrSwitchArm,~U32Map,~U32,~U32,~RaVec<AU>,
          ~(pr => bi => sr => a => m => opt_un_arm(RaVec<AU>,a,
          k => tgt => iq(pr,bi,tgt,EC{sr,k},m))),preds,id,U32.sub(ts,1),arms,fm),fm))
    case Con{_,t}: f4(tm,gh,gv,preds,t,fm)
def jq(+o: U32,ds: List<&2,U32>,+m: U32Map) -> U32Map:
  match ds:
    case Nil{}: m
    case Con{+d,t}: jq(o,t,Bool.pick(U32Map,U32.is_zero(um_get(m,d)),um_set(m,d,o),m))
def qw(args: List<&2,U32>,+idx: U32,+m: U32Map) -> U32Map:
  match args:
    case Nil{}: m
    case Con{a,t}: qw(t,U32.add(idx,1),um_set(m,a,U32.add(idx,1)))
def f5(ops_rev: List<&2,IrOp>,+m: U32Map) -> U32Map:
  match ops_rev:
    case Nil{}: m
    case Con{ICopy{d,s},t}:
      +v = um_get(m,d)
      f5(t,Bool.pick(U32Map,U32.is_ne(v,0),um_set(m,s,v),m))
    case Con{IKeep{d,s},t}:
      +v = um_get(m,d)
      f5(t,Bool.pick(U32Map,U32.is_ne(v,0),um_set(m,s,v),m))
    case Con{_,t}: f5(t,m)
def jr(+fid: U32,blks: List<&2,IrBlock>,+m: U32Map) -> U32Map:
  match blks:
    case Nil{}: m
    case Con{IrBlock{_,ops,TTailCall{tfid,args}},t}:
      jr(fid,t,f5(b5k_list_rev(IrOp,ops),Bool.pick(U32Map,U32.is_eq(tfid,fid),qw(args,0,m),m)))
    case Con{IrBlock{_,ops,_},t}: jr(fid,t,f5(b5k_list_rev(IrOp,ops),m))
type EY is Data:
  EY{orig: U32Map,tcm: U32Map,cpm: U32Map,has_c0: Bool,is_ne: Bool,aaw: U32Map,uses: U32Map,ar: U32,src: U32,cid: U32}
type DD is Data:
  DD{ops_rev: List<&2,IrOp>,has_tk: Bool,tk_src: U32,tk_ds: List<&2,U32>,hit: Bool}
def it(+ev: EY,ops: List<&2,IrOp>,st: DD) -> DD:
  EY{+orig,+tcm,+cpm,+has_c0,+is_ne,+aaw,+uses,+ar,+src,+cid} = ev
  match ops st:
    case Nil{} _: st
    case Con{ITake{+ds,+s},t} DD{+rev,+htk,+tsrc,+tds,+hit}:
      +ok = Bool.and(Bool.not(htk),Bool.and(Bool.not(hit),
        Bool.and(Bool.or(U32.is_eq(s,src),U32.is_eq(um_get(cpm,s),U32.add(src,1))),
        Bool.and(U32.is_ne(b5k_u32_list_len(ds),0),opt_alll3(~U32,~U32Map,~U32Map,~U32,
          ~(d => u => a => +v0 => Bool.and(U32.is_ge(v0,a),
            Bool.and(U32.is_eq(um_get(d,v0),1),U32.is_eq(um_get(u,v0),1)))),aaw,uses,ar,ds)))))
      it(ev,t,Bool.pick(DD,ok,DD{Con{ITake{ds,s},rev},True{},s,ds,False{}},DD{Con{ITake{ds,s},rev},htk,tsrc,tds,hit}))
    case Con{ICtor{+d,+c2,+fs},t} DD{+rev,+htk,+tsrc,+tds,+hit}:
      +so = um_get(orig,tsrc)
      +ne_ok = Bool.and(U32.is_ne(c2,cid),Bool.or(Bool.and(U32.is_ne(so,0),U32.is_eq(um_get(tcm,d),so)),
        Bool.and(has_c0,Bool.or(U32.is_eq(c2,U32.add(cid,1)),U32.is_eq(cid,U32.add(c2,1))))))
      +ok = Bool.and(htk,Bool.and(Bool.pick(Bool,is_ne,ne_ok,U32.is_eq(c2,cid)),k9(tds,fs)))
      it(ev,t,Bool.pick(DD,ok,DD{Con{ICopy{d,tsrc},rev},False{},tsrc,tds,True{}},
        DD{Con{ICtor{d,c2,fs},rev},htk,tsrc,tds,hit}))
    case Con{op,t} DD{rev,htk,tsrc,tds,hit}: it(ev,t,DD{Con{op,rev},htk,tsrc,tds,hit})
def j9(+src: U32,+tds: List<&2,U32>,ops_rev: List<&2,IrOp>,+dropped: Bool,+acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match ops_rev:
    case Nil{}: acc
    case Con{ITake{+ds,+s},t}:
      +dn = Bool.and(Bool.not(dropped),Bool.and(U32.is_eq(s,src),k9(ds,tds)))
      j9(src,tds,t,Bool.or(dropped,dn),Bool.pick(List<&2,IrOp>,dn,acc,Con{ITake{ds,s},acc}))
    case Con{op,t}: j9(src,tds,t,dropped,Con{op,acc})
def qx(orig: List<&2,IrOp>,r: DD) -> List<&2,IrOp>:
  DD{rev,_,tsrc,tds,hit} = r
  Bool.pick(List<&2,IrOp>,hit,j9(tsrc,tds,rev,False{},Nil{}),orig)
def zk(+orig: U32Map,+tcm: U32Map,+cpm: U32Map,+blks: List<&2,IrBlock>,tf: AU,aaw: U32Map,
  uses: U32Map,ar: U32,+ops: List<&2,IrOp>) -> List<&2,IrOp>:
  match tf:
    case EA{}: ops
    case EC{+src,cid}:
      qx(ops,it(EY{orig,tcm,cpm,False{},False{},aaw,uses,ar,src,cid},ops,DD{Nil{},False{},0,Nil{},False{}}))
    case GW{+src,+cid}:
      qx(ops,it(EY{orig,tcm,cpm,Bool.not(dz(F6{cid},blks)),True{},aaw,uses,ar,src,cid},ops,
        DD{Nil{},False{},0,Nil{},False{}}))
type DC is Data:
  DC{p1_rev: List<&2,IrOp>,p2_rev: List<&2,IrOp>,nr: U32}
def o8(+ar: U32,+fu: U32Map,+bu: U32Map,+au: U32Map,args: List<&2,U32>,+idx: U32,+fm: U32Map) -> U32Map:
  match args:
    case Nil{}: fm
    case Con{+a,t}:
      ok = Bool.and(U32.is_ge(a,ar),Bool.and(U32.is_eq(um_get(fu,a),1),Bool.and(U32.is_zero(um_get(bu,a)),
        Bool.and(U32.is_eq(um_get(au,a),1),Bool.and(U32.is_zero(um_get(au,idx)),U32.is_eq(um_get(bu,idx),1))))))
      o8(ar,fu,bu,au,t,U32.add(idx,1),Bool.pick(U32Map,ok,um_set(fm,a,U32.add(idx,1)),fm))
def ke(+fm: U32Map,ops: List<&2,IrOp>,+done: U32Map,+acc: List<&2,IrOp>) -> CA<List<&2,IrOp>,U32Map>:
  match ops:
    case Nil{}: CA{b5k_list_rev(IrOp,acc),done}
    case Con{IBin{+d,bop,+x,+y},t}:
      +f = um_get(fm,d)
      +pi = U32.sub(f,1)
      +hit = Bool.and(U32.is_ne(f,0),Bool.or(U32.is_eq(x,pi),U32.is_eq(y,pi)))
      ke(fm,t,Bool.pick(U32Map,hit,um_set(done,pi,1),done),Con{IBin{Bool.pick(U32,hit,pi,d),bop,x,y},acc})
    case Con{op,t}: ke(fm,t,done,Con{op,acc})
def f9(+ar: U32,+done: U32Map,args: List<&2,U32>,+idx: U32,st: DC) -> DC:
  match args st:
    case Nil{} _: st
    case Con{+a,t} DC{+p1,+p2,+nr}:
      +skip = Bool.or(U32.is_eq(a,idx),U32.is_ne(um_get(done,idx),0))
      +nt = Bool.and(Bool.not(skip),U32.is_lt(a,ar))
      f9(ar,done,t,U32.add(idx,1),DC{Bool.pick(List<&2,IrOp>,nt,Con{ICopy{nr,a},p1},p1),
        Bool.pick(List<&2,IrOp>,skip,p2,Con{ICopy{idx,Bool.pick(U32,nt,nr,a)},p2}),Bool.pick(U32,nt,U32.add(nr,1),nr)})
def sg(-R: Type,st: DC,k: List<&2,IrOp> -> List<&2,IrOp> -> U32 -> R) -> R:
  DC{a,b,c} = st
  k(a,b,c)
type AL is Data:
  FX{slot: U32,ar: U32}
type B3 is Data:
  GB{}
  FJ{slot: U32,rest: List<&2,AL>}
def eh(+m: U32Map,ps: List<&2,AL>) -> List<&2,AL>:
  match ps:
    case Nil{}: Nil{}
    case Con{FX{+sl,ar},t}:
      +rest = eh(m,t)
      Bool.pick(List<&2,AL>,U32.is_zero(um_get(m,sl)),Con{FX{sl,ar},rest},rest)
def w7(h: AL,pk: B3) -> B3:
  match pk:
    case GB{}: GB{}
    case FJ{sl,rest}: FJ{sl,Con{h,rest}}
def yk(+n: U32) -> U32:
  Bool.pick(U32,U32.is_le(n,1),0,Bool.pick(U32,U32.is_eq(n,2),1,Bool.pick(U32,U32.is_le(n,4),2,3)))
def q3(+k: U32,ps: List<&2,AL>) -> B3:
  match ps:
    case Nil{}: GB{}
    case Con{FX{+sl,+ar},+t}: Bool.pick(B3,U32.is_eq(yk(ar),yk(k)),FJ{sl,t},w7(FX{sl,ar},q3(k,t)))
def yr(pk: B3,pool: List<&2,AL>,+d: U32,cid: U32,fs: List<&2,U32>,seen: U32Map,
  rev: List<&2,IrOp>) -> CB<List<&2,AL>,U32Map,List<&2,IrOp>>:
  match pk:
    case FJ{sl,rest}: CB{eh(um_set(UM0{},d,1),rest),seen,Con{IReuse{d,sl,cid,fs},rev}}
    case GB{}: CB{eh(um_set(UM0{},d,1),pool),seen,Con{ICtor{d,cid,fs},rev}}
def oo(+ack: U32Map,+bu: U32Map,ops: List<&2,IrOp>,
  st: CB<List<&2,AL>,U32Map,List<&2,IrOp>>) -> CB<List<&2,AL>,U32Map,List<&2,IrOp>>:
  match ops st:
    case Nil{} _: st
    case Con{ITake{+ds,+s},t} CB{pool,seen,rev}:
      +seen1 = e7(seen,s)
      +k = b5k_u32_list_len(ds)
      +dm = du(ds,UM0{})
      +p1 = eh(dm,pool)
      ok = Bool.and(U32.is_ge(k,1),Bool.and(U32.is_le(k,8),Bool.and(U32.is_zero(um_get(ack,s)),
        Bool.and(U32.is_zero(um_get(dm,s)),U32.is_eq(um_get(seen1,s),um_get(bu,s))))))
      oo(ack,bu,t,CB{Bool.pick(List<&2,AL>,ok,Con{FX{s,k},p1},p1),seen1,Con{ITake{ds,s},rev}})
    case Con{ICtor{+d,cid,+fs},t} CB{+pool,seen,rev}:
      oo(ack,bu,t,yr(q3(b5k_u32_list_len(fs),pool),pool,d,cid,fs,du(fs,seen),rev))
    case Con{+op,t} CB{pool,seen,rev}: oo(ack,bu,t,CB{eh(g7(op,UM0{}),pool),g6(op,seen),Con{op,rev}})
def l7(mb: Maybe<&2,IrBlock>) -> Bool:
  match mb:
    case Some{IrBlock{_,ops,_}}: Bool.not(dq(FZ{},ops))
    case None{}: False{}
type A3 is Data:
  DQ{}
  DY{v: U32,k: U32,is_ne: Bool,tb: U32,fb: U32}
type AP is Data:
  GF{p: U32}
  F9{p: U32,val: U32}
type B7 is Data:
  FT{small: Bool,sc: U32Map}
  DL{}
  EX{aaw: U32Map,uses: U32Map,ar: U32}
  G1{aaw: U32Map,ar: U32,gcm: U32Map}
  G0{uses: U32Map}
  FK{aa6: U32,orig: U32Map}
  GD{em: RaVec<Maybe<&2,IrTerm>>}
  FP{ar: U32,e: U32}
  EH{rep: RaVec<Maybe<&2,IrBlock>>}
  ES{abb: RaVec<List<&2,IrOp>>}
  GQ{orig: U32Map,tcm: U32Map,cpm: U32Map,blks: List<&2,IrBlock>,aaw: U32Map,uses: U32Map,ar: U32,fm: RaVec<AU>}
  EV{aaw: U32Map,ar: U32,gh: U32Map,gv: U32Map,fm: RaVec<AY>,jtm: RaVec<A3>}
  EP{ab6: U32,hits: U32Map}
  FB{fid: U32,ar: U32,pn: U32,eb: U32,dp1: U32,abg: U32Map,gh: U32Map,gv: U32Map,fm: RaVec<AU>,bfm: RaVec<List<&2,AP>>}
  FO{cf: U32Map,cn: U32Map,aaw: U32Map,uses: U32Map,ar: U32}
  GH{arm: U32Map,aaz: U32Map,ex: U32Map}
  GY{no_arr: Bool,cs: U32Map,gcs: U32Map,uses: U32Map}
  GN{a0: U32,al: U32Map,c: U32,nw: U32}
def y5(+cop: U32,+a: U32,+b: U32,+ha: Bool,+va: U32,+hb: Bool,+vb: U32,+tb: U32,+fb: U32) -> A3:
  +ne = U32.is_eq(cop,1)
  Bool.pick(A3,Bool.and(U32.is_le(cop,1),Bool.and(hb,Bool.not(ha))),DY{a,vb,ne,tb,fb},
    Bool.pick(A3,Bool.and(U32.is_le(cop,1),Bool.and(ha,Bool.not(hb))),DY{b,va,ne,tb,fb},DQ{}))
def x9(+uses: U32Map,+gh: U32Map,+gv: U32Map,ops: List<&2,IrOp>,term: IrTerm) -> A3:
  match ops term:
    case Con{IConst{+kr,+kv},Con{ICmp{+cr,+cop,+a,+b},Nil{}}} TBr{+c,tb,fb}:
      Bool.pick(A3,Bool.and(U32.is_eq(cr,c),Bool.and(U32.is_eq(um_get(uses,cr),1),U32.is_eq(um_get(uses,kr),1))),
        y5(cop,a,b,U32.is_eq(a,kr),kv,U32.is_eq(b,kr),kv,tb,fb),DQ{})
    case Con{ICmp{+cr,+cop,+a,+b},Nil{}} TBr{+c,tb,fb}:
      Bool.pick(A3,Bool.and(U32.is_eq(cr,c),U32.is_eq(um_get(uses,cr),1)),
        y5(cop,a,b,U32.is_ne(um_get(gh,a),0),um_get(gv,a),U32.is_ne(um_get(gh,b),0),um_get(gv,b),tb,fb),DQ{})
    case _ _: DQ{}
def aac(jt: A3,ac5: AY,+tgt: U32) -> U32:
  match jt ac5:
    case DY{tv,+tk,is_ne,tb,fb} EK{fv,fk}:
      +eq = U32.is_eq(tk,fk)
      Bool.pick(U32,U32.is_eq(tv,fv),Bool.pick(U32,Bool.pick(Bool,is_ne,Bool.not(eq),eq),tb,fb),tgt)
    case DY{tv,tk,is_ne,tb,fb} EI{fv,fk}:
      Bool.pick(U32,Bool.and(U32.is_eq(tv,fv),U32.is_eq(tk,fk)),Bool.pick(U32,is_ne,tb,fb),tgt)
    case _ _: tgt
def hy(fuel: Nat,+jtm: RaVec<A3>,+ac5: AY,+tgt: U32) -> U32:
  match fuel:
    case 0n: tgt
    case 1n+p:
      +nxt = aac(c8(A3,DQ{},tgt,jtm),ac5,tgt)
      Bool.pick(U32,U32.is_eq(nxt,tgt),tgt,hy(p,jtm,ac5,nxt))
def q4(is_t: Bool,+aaw: U32Map,+ar: U32,sc: CS) -> AY:
  match sc:
    case CS{+has,+val,True{},+cop,+a,+b}:
      +ha = U32.is_ne(um_get(has,a),0)
      +hb = U32.is_ne(um_get(has,b),0)
      +ie = Bool.pick(Bool,is_t,U32.is_zero(cop),U32.is_ne(cop,0))
      Bool.pick(AY,Bool.and(hb,Bool.and(Bool.not(ha),ai(aaw,ar,a))),
        Bool.pick(AY,ie,EK{a,um_get(val,b)},EI{a,um_get(val,b)}),
        Bool.pick(AY,Bool.and(ha,Bool.and(Bool.not(hb),ai(aaw,ar,b))),
          Bool.pick(AY,ie,EK{b,um_get(val,a)},EI{b,um_get(val,a)}),D0{}))
    case _: D0{}
def yj(jt: A3,v: U32,k: U32) -> U32:
  match jt:
    case DY{tv,tk,is_ne,tb,fb}:
      Bool.pick(U32,Bool.and(U32.is_eq(tv,v),U32.is_eq(tk,k)),U32.add(Bool.pick(U32,is_ne,tb,fb),1),0)
    case DQ{}: 0
def nn(fuel: Nat,+jtm: RaVec<A3>,+v: U32,+k: U32,+tgt: U32) -> Bool:
  match fuel:
    case 0n: True{}
    case 1n+p:
      +n1 = yj(c8(A3,DQ{},tgt,jtm),v,k)
      Bool.and(U32.is_ne(n1,0),nn(p,jtm,v,U32.add(k,1),U32.sub(n1,1)))
def rk(jt: A3,jtm: RaVec<A3>) -> Bool:
  match jt:
    case DY{v,0,is_ne,tb,fb}: nn(4n,jtm,v,1,Bool.pick(U32,is_ne,tb,fb))
    case _: False{}
type BV is Data:
  FS{}
  GX{ops: List<&2,IrOp>,tk: IrOp}
def q9(ops_rev: List<&2,IrOp>,tail: List<&2,IrOp>,+pu: U32Map,+pd: U32Map) -> BV:
  match ops_rev:
    case Nil{}: FS{}
    case Con{ITake{+ds,+s},rest}:
      +k = b5k_u32_list_len(ds)
      Bool.pick(BV,Bool.and(U32.is_ge(k,1),Bool.and(U32.is_le(k,8),
        Bool.and(opt_alll(~U32,~U32Map,~(m0 => x => U32.is_zero(um_get(m0,x))),pu,ds),
          Bool.and(U32.is_zero(um_get(pu,s)),U32.is_zero(um_get(pd,s)))))),
        GX{b5k_list_app(IrOp,b5k_list_rev(IrOp,rest),tail),ITake{ds,s}},FS{})
    case Con{+op,rest}: Bool.pick(BV,wx(DT{},op),q9(rest,Con{op,tail},g6(op,pu),g7(op,pd)),FS{})
def yh(r: BV,id: U32,orig: List<&2,IrOp>,c: U32,+tb: U32,+fb: U32,acc: List<&2,IrBlock>,
  abb: RaVec<List<&2,IrOp>>) -> CE:
  match r:
    case FS{}: CE{Con{IrBlock{id,orig,TBr{c,tb,fb}},acc},abb}
    case GX{nops,+tk}:
      CE{Con{IrBlock{id,nops,TBr{c,tb,fb}},acc},
        ra_vec_set(List<&2,IrOp>,5n,fb,Con{tk,Nil{}},ra_vec_set(List<&2,IrOp>,5n,tb,Con{tk,Nil{}},abb))}
def l9(+preds: U32Map,blks: List<&2,IrBlock>,r: CE) -> CE:
  match blks r:
    case Nil{} _: r
    case Con{IrBlock{+id,+ops,TBr{+c,+tb,+fb}},t} CE{acc,abb}:
      l9(preds,t,yh(Bool.pick(BV,iw(preds,id,tb,fb),
        q9(b5k_list_rev(IrOp,ops),Nil{},um_set(UM0{},c,1),UM0{}),FS{}),id,ops,c,tb,fb,acc,abb))
    case Con{b,t} CE{acc,abb}: l9(preds,t,CE{Con{b,acc},abb})
type BX is Data:
  GS{}
  F8{c1: U32,c2: U32,x: U32,y: U32}
def s7(mb: Maybe<&2,IrBlock>) -> BX:
  match mb:
    case Some{IrBlock{_,Con{ICtor{+l1,+c1,Con{+x,Nil{}}},
      Con{ICtor{+l2,c1b,Con{+y,Nil{}}},Con{ICtor{+r,c2,Con{a,Con{b,Nil{}}}},Nil{}}}},TRet{rv}}}:
      Bool.pick(BX,Bool.and(U32.is_eq(c1,c1b),
        Bool.and(U32.is_ne(l1,l2),Bool.and(U32.is_eq(a,l1),Bool.and(U32.is_eq(b,l2),U32.is_eq(r,rv))))),
        F8{c1,c2,x,y},GS{})
    case _: GS{}
def y0(+sc: U32Map,at: BX,af: BX,+id: U32,+ops: List<&2,IrOp>,+c: U32,tb: U32,fb: U32,
  +nr: U32,+acc: List<&2,IrBlock>) -> B9:
  match at af:
    case F8{+c1,+c2,+y,+x} F8{c1b,c2b,xb,yb}:
      ok = Bool.and(U32.is_eq(c1,c1b),Bool.and(U32.is_eq(c2,c2b),Bool.and(U32.is_eq(x,xb),Bool.and(U32.is_eq(y,yb),
              Bool.and(U32.is_ne(x,y),Bool.and(U32.is_eq(um_get(sc,x),1),U32.is_eq(um_get(sc,y),1)))))))
      Bool.pick(B9,ok,B9{Con{IrBlock{id,b5k_list_app(IrOp,ops,
            [IConst{nr,0},ICmp{U32.add(nr,1),1,c,nr},IUn{U32.add(nr,2),0,U32.add(nr,1)},IBin{U32.add(nr,3),7,x,y},
              IBin{U32.add(nr,4),5,U32.add(nr,3),U32.add(nr,2)},IBin{U32.add(nr,5),7,x,U32.add(nr,4)},
                IBin{U32.add(nr,6),7,y,U32.add(nr,4)},
              ICtor{U32.add(nr,7),c1,[U32.add(nr,5)]},ICtor{U32.add(nr,8),c1,[U32.add(nr,6)]},
              ICtor{U32.add(nr,9),c2,[U32.add(nr,7),U32.add(nr,8)]}]),TRet{U32.add(nr,9)}},acc},U32.add(nr,10)},
        B9{Con{IrBlock{id,ops,TBr{c,tb,fb}},acc},nr})
    case _ _: B9{Con{IrBlock{id,ops,TBr{c,tb,fb}},acc},nr}
def o7(+sc: U32Map,+preds: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,blks: List<&2,IrBlock>,st: B9) -> B9:
  match blks st:
    case Nil{} B9{acc,nr}: B9{d4(b5k_list_rev(IrBlock,acc)),nr}
    case Con{IrBlock{+id,ops,TBr{+c,+tb,+fb}},t} B9{acc,nr}:
      o7(sc,preds,bmap,t,y0(sc,Bool.pick(BX,iw(preds,id,tb,fb),s7(ak(bmap,tb)),GS{}),
        s7(ak(bmap,fb)),id,ops,c,tb,fb,nr,acc))
    case Con{b,t} B9{acc,nr}: o7(sc,preds,bmap,t,B9{Con{b,acc},nr})
def ku(+aaw: U32Map,n: Nat,+idx: U32) -> Bool:
  match n:
    case 0n: True{}
    case 1n+p: Bool.and(U32.is_zero(um_get(aaw,idx)),ku(aaw,p,U32.add(idx,1)))
def h8(+aaw: U32Map,+ar: U32,+gh: U32Map,+gv: U32Map,ops: List<&2,IrOp>,
  st: CB<U32Map,U32Map,U32Map>) -> CB<U32Map,U32Map,U32Map>:
  match ops st:
    case Nil{} _: st
    case Con{IBin{+d,+bop,+a,+b},t} CB{+abg,+ors,zcs}:
      +is_dec = Bool.and(Bool.or(U32.is_eq(bop,1),U32.is_eq(bop,15)),Bool.and(U32.is_eq(um_get(aaw,d),1),
        Bool.and(U32.is_lt(a,ar),Bool.and(U32.is_ne(um_get(gh,b),0),U32.is_eq(um_get(gv,b),1)))))
      +p = Bool.pick(U32,U32.is_lt(a,ar),U32.add(a,1),Bool.pick(U32,U32.is_lt(b,ar),U32.add(b,1),0))
      +is_or = Bool.and(U32.is_eq(bop,6),Bool.and(U32.is_eq(um_get(aaw,d),1),U32.is_ne(p,0)))
      h8(aaw,ar,gh,gv,t,CB{Bool.pick(U32Map,is_dec,um_set(abg,d,U32.add(a,1)),abg),
          Bool.pick(U32Map,is_or,um_set(ors,d,p),ors),zcs})
    case Con{ICmp{+d,0,+a,+b},t} CB{abg,ors,+zcs}:
      +ev = Bool.pick(U32,Bool.and(U32.is_ne(um_get(gh,b),0),U32.is_zero(um_get(gv,b))),U32.add(a,1),
        Bool.pick(U32,Bool.and(U32.is_ne(um_get(gh,a),0),U32.is_zero(um_get(gv,a))),U32.add(b,1),0))
      h8(aaw,ar,gh,gv,t,CB{abg,ors,Bool.pick(U32Map,Bool.and(U32.is_eq(um_get(aaw,d),1),U32.is_ne(ev,0)),
          um_set(zcs,d,ev),zcs)})
    case Con{_,t} _: h8(aaw,ar,gh,gv,t,st)
def ju(+aaw: U32Map,+ar: U32,+gh: U32Map,+gv: U32Map,blks: List<&2,IrBlock>,
  st: CB<U32Map,U32Map,U32Map>) -> CB<U32Map,U32Map,U32Map>:
  match blks:
    case Nil{}: st
    case Con{IrBlock{_,ops,_},t}: ju(aaw,ar,gh,gv,t,h8(aaw,ar,gh,gv,ops,st))
def gz(+c: U32,ops: List<&2,IrOp>,+m: U32Map) -> Maybe<&2,U32Map>:
  match ops:
    case Nil{}: Some{m}
    case Con{ICopy{+d,s},t}: gz(c,t,um_set(m,d,U32.add(bg(m,s),1)))
    case Con{IBin{+d,0,+a,+b},+t}:
      Bool.pick(Maybe<&2,U32Map>,U32.is_eq(b,c),gz(c,t,um_set(m,d,U32.add(bg(m,a),1))),
        Bool.pick(Maybe<&2,U32Map>,U32.is_eq(a,c),gz(c,t,um_set(m,d,U32.add(bg(m,b),1))),None{}))
    case _: None{}
def ou(+pn: U32,+pe: U32,+e2: U32,+abg: U32Map,+fcm: U32Map,args: List<&2,U32>,+idx: U32) -> Bool:
  match args:
    case Nil{}: True{}
    case Con{+a,t}:
      +v = bg(fcm,a)
      Bool.and(Bool.pick(Bool,U32.is_eq(idx,pn),U32.is_eq(um_get(abg,a),U32.add(pn,1)),
        Bool.pick(Bool,U32.is_eq(idx,pe),U32.is_eq(v,e2),U32.is_eq(v,idx))),ou(pn,pe,e2,abg,fcm,t,U32.add(idx,1)))
def xu(mm: Maybe<&2,U32Map>,+fid: U32,+ar: U32,+pn: U32,+pe: U32,+e2: U32,+abg: U32Map,+c: U32,
  mj: Maybe<&2,IrBlock>) -> Bool:
  match mm mj:
    case Some{m1} Some{IrBlock{_,jops,TTailCall{cfid,+args}}}:
      Bool.and(U32.is_eq(cfid,fid),Bool.and(U32.is_eq(b5k_u32_list_len(args),ar),
        opt_maybe(U32Map,Bool,gz(c,jops,m1),_ => False{},m2 => ou(pn,pe,e2,abg,m2,args,0))))
    case _ _: False{}
def yu(mb: Maybe<&2,IrBlock>,+fid: U32,+ar: U32,+pn: U32,+pe: U32,+e2: U32,+abg: U32Map,
  +bmap: RaVec<Maybe<&2,IrBlock>>,+c: U32) -> Bool:
  match mb:
    case Some{IrBlock{_,fops,TJmp{+jb}}}:
      Bool.and(U32.is_lt(jb,1024),xu(gz(c,fops,UM0{}),fid,ar,pn,pe,e2,abg,c,ak(bmap,jb)))
    case _: False{}
def kq(+fid: U32,+ar: U32,+pn: U32,+ab6: U32,+preds: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,
  ei: CB<U32Map,U32Map,U32Map>,blks: List<&2,IrBlock>,+hits: U32Map) -> U32Map:
  match ei blks:
    case _ Nil{}: hits
    case CB{+abg,+ors,+zcs} Con{IrBlock{_,_,TBr{+c,_,+fb}},t}:
      +ev1 = um_get(zcs,c)
      +e2 = U32.sub(ev1,1)
      +pe1 = Bool.pick(U32,U32.is_ne(ev1,0),um_get(ors,e2),0)
      +pe = U32.sub(pe1,1)
      ok = Bool.and(U32.is_ne(pe1,0),Bool.and(U32.is_ne(pe,pn),Bool.and(U32.is_ne(pe,ab6),
        Bool.and(U32.is_lt(fb,1024),Bool.and(U32.is_eq(um_get(preds,fb),1),
          yu(ak(bmap,fb),fid,ar,pn,pe,e2,abg,bmap,c))))))
      kq(fid,ar,pn,ab6,preds,bmap,CB{abg,ors,zcs},t,Bool.pick(U32Map,ok,um_set(hits,fb,1),hits))
    case ei0 Con{_,t}: kq(fid,ar,pn,ab6,preds,bmap,ei0,t,hits)
def opt_esc_ret_param(mb: Maybe<&2,IrBlock>,+ar: U32) -> U32:
  match mb:
    case Some{IrBlock{_,Nil{},TRet{+rv}}}: Bool.pick(U32,U32.is_lt(rv,ar),U32.add(rv,1),0)
    case _: 0
def fq(ops: List<&2,IrOp>,st: CC) -> CC:
  match ops st:
    case Nil{} _: st
    case Con{IConst{+d,v},t} CC{gh,gv}: fq(t,CC{um_set(gh,d,1),um_set(gv,d,v)})
    case Con{ICopy{+d,+s},t} CC{+gh,+gv}:
      +hs = U32.is_eq(um_get(gh,s),1)
      fq(t,CC{Bool.pick(U32Map,hs,um_set(gh,d,1),um_set(gh,d,0)),Bool.pick(U32Map,hs,um_set(gv,d,um_get(gv,s)),gv)})
    case Con{op,t} CC{gh,gv}: fq(t,CC{fx(E0{0},op,gh),gv})
def l8(+c: U32,+ar: U32,+gh: U32Map,+gv: U32Map,ops: List<&2,IrOp>,+id: U32,+tb: U32,+fb: U32,
  +preds: U32Map,+fs: List<&2,AP>,+bfm: RaVec<List<&2,AP>>) -> RaVec<List<&2,AP>>:
  match ops:
    case Nil{}:
      +m1 = opt_rv_put(List<&2,AP>,bz(preds,id,tb),5n,tb,fs,bfm)
      opt_rv_put(List<&2,AP>,bz(preds,id,fb),5n,fb,fs,m1)
    case Con{ICmp{+d,+cop,+a,+b},t}:
      low_if(RaVec<List<&2,AP>>,Bool.and(U32.is_eq(d,c),U32.is_le(cop,1)),
        _ => (+pa = Bool.and(U32.is_lt(a,ar),U32.is_eq(um_get(gh,b),1));
          +pb = Bool.and(U32.is_lt(b,ar),U32.is_eq(um_get(gh,a),1));
          +p = Bool.pick(U32,pa,a,b);
          +kv = Bool.pick(U32,pa,um_get(gv,b),um_get(gv,a));
          +ok = Bool.or(pa,pb);
          +is_eq = U32.is_zero(cop);
          +ft : List<&2,AP> = Bool.pick(List<&2,AP>,Bool.and(ok,is_eq),Con{F9{p,kv},fs},
            Bool.pick(List<&2,AP>,Bool.and(ok,U32.is_zero(kv)),Con{GF{p},fs},fs));
          +ff : List<&2,AP> = Bool.pick(List<&2,AP>,Bool.and(ok,Bool.not(is_eq)),Con{F9{p,kv},fs},
            Bool.pick(List<&2,AP>,Bool.and(ok,U32.is_zero(kv)),Con{GF{p},fs},fs));
          +m1 = opt_rv_put(List<&2,AP>,bz(preds,id,tb),5n,tb,ft,bfm);
          opt_rv_put(List<&2,AP>,bz(preds,id,fb),5n,fb,ff,m1)),_ => l8(c,ar,gh,gv,t,id,tb,fb,preds,fs,bfm))
    case Con{_,t}: l8(c,ar,gh,gv,t,id,tb,fb,preds,fs,bfm)
def gu(+ar: U32,+gh: U32Map,+gv: U32Map,+preds: U32Map,blks: List<&2,IrBlock>,
  +bfm: RaVec<List<&2,AP>>) -> RaVec<List<&2,AP>>:
  match blks:
    case Nil{}: bfm
    case Con{IrBlock{+id,+ops,TJmp{+tgt}},t}:
      +fs = c8(List<&2,AP>,Nil{},id,bfm)
      gu(ar,gh,gv,preds,t,opt_rv_put(List<&2,AP>,bz(preds,id,tgt),5n,tgt,fs,bfm))
    case Con{IrBlock{+id,+ops,TBr{+c,+tb,+fb}},t}:
      +fs = c8(List<&2,AP>,Nil{},id,bfm)
      +bfm1 = low_if(RaVec<List<&2,AP>>,U32.is_lt(c,ar),
        _ => (+m1 = opt_rv_put(List<&2,AP>,bz(preds,id,tb),5n,tb,Con{GF{c},fs},bfm);
          opt_rv_put(List<&2,AP>,bz(preds,id,fb),5n,fb,Con{F9{c,0},fs},m1)),
        _ => f7(RaVec<List<&2,AP>>,fq(ops,CC{gh,gv}),lh => lv => l8(c,ar,lh,lv,ops,id,tb,fb,preds,fs,bfm)))
      gu(ar,gh,gv,preds,t,bfm1)
    case Con{_,t}: gu(ar,gh,gv,preds,t,bfm)
def k4(fs: List<&2,AP>,+idx: U32,+kv: U32) -> Bool:
  match fs:
    case Nil{}: False{}
    case Con{F9{p,val},t}: Bool.or(Bool.and(U32.is_eq(p,idx),U32.is_eq(val,kv)),k4(t,idx,kv))
    case Con{GF{p},t}: Bool.or(Bool.and(U32.is_eq(p,idx),U32.is_ne(kv,0)),k4(t,idx,kv))
def y8(tf: AU,+zcs: U32Map,+idx: U32,+a: U32) -> Bool:
  match tf:
    case EC{src,cid}: Bool.and(U32.is_eq(src,idx),U32.is_eq(U32.add(cid,1),um_get(zcs,a)))
    case _: False{}
def uu(+pn: U32,+abg: U32Map,+zcs: U32Map,+tf: AU,+bf: List<&2,AP>,+lh: U32Map,+lv: U32Map,
  args: List<&2,U32>,+idx: U32) -> Bool:
  match args:
    case Nil{}: True{}
    case Con{+a,t}:
      +ok = Bool.or(U32.is_eq(a,idx),Bool.or(y8(tf,zcs,idx,a),
        Bool.and(U32.is_eq(um_get(lh,a),1),k4(bf,idx,um_get(lv,a)))))
      Bool.and(Bool.pick(Bool,U32.is_eq(idx,pn),U32.is_eq(um_get(abg,a),U32.add(pn,1)),ok),
        uu(pn,abg,zcs,tf,bf,lh,lv,t,U32.add(idx,1)))
def ri(+dp: U32,+lh: U32Map,+lv: U32Map,fs1: List<&2,U32>,fs2: List<&2,U32>) -> Bool:
  match fs1 fs2:
    case Nil{} Nil{}: True{}
    case Con{+a,t1} Con{+b,t2}:
      +eq = Bool.or(U32.is_eq(a,b),
        Bool.and(U32.is_eq(a,dp),Bool.and(U32.is_eq(um_get(lh,b),1),U32.is_eq(um_get(lv,b),1))))
      Bool.and(eq,ri(dp,lh,lv,t1,t2))
    case _ _: False{}
def jv(+rv: U32,ops: List<&2,IrOp>) -> AO:
  match ops:
    case Nil{}: D4{}
    case Con{ICtor{+d,cid,fs},Nil{}}: Bool.pick(AO,U32.is_eq(d,rv),DK{d,cid,0,fs},D4{})
    case Con{_,t}: jv(rv,t)
def v7(+dp: U32,+gh: U32Map,+gv: U32Map,+abq: List<&2,IrOp>,c1: AO,c2: AO) -> Bool:
  match c1 c2:
    case DK{_,cid1,_,fs1} DK{_,cid2,_,fs2}:
      Bool.and(U32.is_eq(cid1,cid2),f7(Bool,fq(abq,CC{gh,gv}),lh => lv => ri(dp,lh,lv,fs1,fs2)))
    case _ _: False{}
def xz(+dp: U32,+gh: U32Map,+gv: U32Map,+abq: List<&2,IrOp>,+rv2: U32,ebm: Maybe<&2,IrBlock>) -> Bool:
  match ebm:
    case Some{IrBlock{_,+ops1,TRet{+rv1}}}:
      low_if(Bool,Bool.and(U32.is_eq(rv1,rv2),Bool.and(ez(ops1),ez(abq))),_ => True{},
        _ => v7(dp,gh,gv,abq,jv(rv1,ops1),jv(rv2,abq)))
    case _: False{}
def xo(+dp: U32,+eb: U32,ebm: Maybe<&2,IrBlock>,+gh: U32Map,+gv: U32Map,bd: Maybe<&2,IrBlock>) -> Bool:
  match bd:
    case Some{IrBlock{_,abq,TJmp{tgt}}}: Bool.and(U32.is_eq(tgt,eb),dq(DU{},abq))
    case Some{IrBlock{_,abq,TRet{rv2}}}: xz(dp,gh,gv,abq,rv2,ebm)
    case _: False{}
def zd(+ar: U32,+pn: U32,+eb: U32,ebm: Maybe<&2,IrBlock>,+gh: U32Map,+gv: U32Map,
  +bmap: RaVec<Maybe<&2,IrBlock>>,nzm: Maybe<&2,IrBlock>) -> U32:
  match nzm:
    case Some{IrBlock{_,ops,TBr{+dp,+b_done,_}}}:
      +ok = Bool.and(U32.is_lt(dp,ar),Bool.and(U32.is_ne(dp,pn),Bool.and(dq(DU{},ops),
            xo(dp,eb,ebm,gh,gv,ak(bmap,b_done)))))
      Bool.pick(U32,ok,U32.add(dp,1),0)
    case _: 0
def opt_esc_b0_pn(+c0: U32,+ar: U32,ops: List<&2,IrOp>,+zm: U32Map) -> U32:
  match ops:
    case Nil{}: 0
    case Con{IConst{+d,v},t}: opt_esc_b0_pn(c0,ar,t,Bool.pick(U32Map,U32.is_zero(v),um_set(zm,d,1),zm))
    case Con{ICmp{+d,0,+a,+b},t}:
      +p = Bool.pick(U32,Bool.and(U32.is_eq(d,c0),Bool.and(U32.is_lt(a,ar),U32.is_ne(um_get(zm,b),0))),U32.add(a,1),
        Bool.pick(U32,Bool.and(U32.is_eq(d,c0),Bool.and(U32.is_lt(b,ar),U32.is_ne(um_get(zm,a),0))),U32.add(b,1),0))
      Bool.pick(U32,U32.is_ne(p,0),p,opt_esc_b0_pn(c0,ar,t,zm))
    case Con{_,t}: opt_esc_b0_pn(c0,ar,t,zm)
type BF is Data:
  C3{}
  C0{pre: List<&2,IrOp>,c: U32,cid: U32,fs: List<&2,U32>,args: List<&2,U32>,acf: U32}
type B5 is Data:
  DW{}
  D9{pre: List<&2,IrOp>,rec: U32,args: List<&2,U32>,post: List<&2,IrOp>}
type BS is Data:
  FE{}
  FF{c: U32,cid: U32,fs: List<&2,U32>,args: List<&2,U32>}
  FG{args: List<&2,U32>}
type CF is Data:
  CF{ok: Bool,cnt: U32,hidx1: U32,maxb: U32,aba: U32Map,arms: RaVec<BS>}
type CN is Data:
  CN{main_rev: List<&2,IrBlock>,extra_rev: List<&2,IrBlock>,nr: U32,nb: U32}
def lp(fs: List<&2,U32>,+rec: U32,+idx: U32) -> U32:
  match fs:
    case Nil{}: 0
    case Con{+x,Nil{}}:
      Bool.pick(U32,Bool.and(U32.is_eq(x,rec),Bool.and(U32.is_ge(idx,1),U32.is_le(idx,7))),U32.add(idx,1),0)
    case Con{+x,t}: Bool.pick(U32,U32.is_eq(x,rec),0,lp(t,rec,U32.add(idx,1)))
def tp(fs: List<&2,U32>,+z: U32) -> List<&2,U32>:
  match fs:
    case Nil{}: Nil{}
    case Con{_,Nil{}}: Con{z,Nil{}}
    case Con{x,t}: Con{x,tp(t,z)}
def e8(fid: U32,ops: List<&2,IrOp>) -> Bool: dq(EL{fid},ops)
def z3(+fid: U32,+ar: U32,term: IrTerm) -> Bool:
  match term:
    case TJmp{tgt}: U32.is_ne(tgt,0)
    case TBr{_,tb,fb}: Bool.and(U32.is_ne(tb,0),U32.is_ne(fb,0))
    case TSwitch{_,arms,db}:
      Bool.and(U32.is_ne(db,0),
        opt_alll(~IrSwitchArm,~U32,~(_ => a => opt_un_arm(Bool,a,_ => tgt => U32.is_ne(tgt,0))),0,arms))
    case TTailCall{cfid,args}: Bool.and(U32.is_eq(cfid,fid),U32.is_eq(b5k_u32_list_len(args),ar))
    case _: True{}
def hg(ops: List<&2,IrOp>,+v: U32) -> U32:
  match ops:
    case Nil{}: U32.add(v,1)
    case Con{ICopy{d,s},t}: Bool.pick(U32,U32.is_eq(s,v),hg(t,d),0)
    case _: 0
def ol(fuel: Nat,+bmap: RaVec<Maybe<&2,IrBlock>>,mb: Maybe<&2,IrBlock>,+v: U32) -> Bool:
  match fuel mb:
    case 0n _: False{}
    case 1n+p Some{IrBlock{_,ops,TRet{+rv}}}:
      +v1 = hg(ops,v)
      Bool.and(U32.is_ne(v1,0),U32.is_eq(U32.sub(v1,1),rv))
    case 1n+p Some{IrBlock{_,ops,TJmp{+nxt}}}:
      +v1 = hg(ops,v)
      Bool.and(U32.is_ne(v1,0),ol(p,bmap,ak(bmap,nxt),U32.sub(v1,1)))
    case _ _: False{}
def n9(+fid: U32,+ar: U32,+bmap: RaVec<Maybe<&2,IrBlock>>,+tgt: U32,ops: List<&2,IrOp>,+rev: List<&2,IrOp>) -> BF:
  match ops:
    case Con{ICallDirect{+rec,+cfid,+args},Con{ICtor{+c,+cid,+fs},+tail}}:
      +h1 = lp(fs,rec,0)
      +v1 = hg(tail,c)
      Bool.pick(BF,Bool.and(U32.is_eq(cfid,fid),Bool.and(U32.is_eq(b5k_u32_list_len(args),ar),Bool.and(U32.is_ne(h1,0),
        Bool.and(U32.is_ne(v1,0),Bool.and(e8(fid,rev),ol(8n,bmap,ak(bmap,tgt),U32.sub(v1,1))))))),
        C0{b5k_list_rev(IrOp,rev),c,cid,fs,args,U32.sub(h1,1)},C3{})
    case Con{op,t}: n9(fid,ar,bmap,tgt,t,Con{op,rev})
    case Nil{}: C3{}
def n4(+fid: U32,+ar: U32,+rv: U32,ops: List<&2,IrOp>,+rev: List<&2,IrOp>) -> BF:
  match ops:
    case Con{ICallDirect{+rec,+cfid,+args},Con{ICtor{+c,+cid,+fs},Nil{}}}:
      +h1 = lp(fs,rec,0)
      Bool.pick(BF,Bool.and(U32.is_eq(cfid,fid),Bool.and(U32.is_eq(b5k_u32_list_len(args),ar),
        Bool.and(U32.is_eq(c,rv),Bool.and(U32.is_ne(h1,0),e8(fid,rev))))),
        C0{b5k_list_rev(IrOp,rev),c,cid,fs,args,U32.sub(h1,1)},C3{})
    case Con{op,t}: n4(fid,ar,rv,t,Con{op,rev})
    case Nil{}: C3{}
def uh(+rec: U32,+am: U32Map,ops: List<&2,IrOp>) -> Bool:
  match ops:
    case Nil{}: True{}
    case Con{+op,t}:
      +d1 = lj(op)
      Bool.and(Bool.and(U32.is_ne(d1,0),
        Bool.and(U32.is_zero(um_get(am,U32.sub(d1,1))),U32.is_zero(um_get(g6(op,UM0{}),rec)))),uh(rec,am,t))
def my(+fid: U32,+ar: U32,ops: List<&2,IrOp>,+rev: List<&2,IrOp>) -> B5:
  match ops:
    case Nil{}: DW{}
    case Con{ICallDirect{+rec,+cfid,+args},+post}:
      Bool.pick(B5,Bool.and(U32.is_eq(cfid,fid),Bool.and(U32.is_eq(b5k_u32_list_len(args),ar),
        Bool.and(e8(fid,rev),uh(rec,du(args,UM0{}),post)))),D9{b5k_list_rev(IrOp,rev),rec,args,post},DW{})
    case Con{op,t}: my(fid,ar,t,Con{op,rev})
def s9(mb: Maybe<&2,IrBlock>,+rec: U32) -> BF:
  match mb:
    case Some{IrBlock{_,Con{ICtor{+c,+cid,+fs},Nil{}},TRet{+rv}}}:
      +h1 = lp(fs,rec,0)
      Bool.pick(BF,Bool.and(U32.is_eq(c,rv),U32.is_ne(h1,0)),C0{Nil{},c,cid,fs,Nil{},U32.sub(h1,1)},C3{})
    case _: C3{}
def ux(+cur: U32,+cid: U32,+acf: U32) -> U32:
  +h1 = U32.add(U32.or(U32.shln(cid,4n),acf),1)
  Bool.pick(U32,Bool.or(U32.is_zero(cur),U32.is_eq(cur,h1)),h1,4294967295)
def qy(cd: BF,sk: Bool,+id: U32,+cbid: U32,+sbid: U32,+args: List<&2,U32>,st: CF) -> CF:
  match cd sk st:
    case C0{_,c,+cid,fs,_,acf} True{} CF{ok,cnt,h1,mb,aba,arms}:
      +nh = ux(h1,cid,acf)
      CF{Bool.and(ok,U32.is_ne(nh,4294967295)),U32.add(cnt,1),nh,mb,um_set(aba,id,1),ra_vec_set(BS,5n,sbid,FG{args},
        ra_vec_set(BS,5n,cbid,FF{c,cid,fs,args},arms))}
    case _ _ CF{_,cnt,h1,mb,aba,arms}: CF{False{},cnt,h1,mb,aba,arms}
def te(dh: BF,+fid: U32,ops: List<&2,IrOp>,st: CF) -> CF:
  match dh st:
    case C0{_,_,cid,_,_,acf} CF{ok,cnt,h1,mb,aba,arms}:
      +nh = ux(h1,cid,acf)
      CF{Bool.and(ok,U32.is_ne(nh,4294967295)),U32.add(cnt,1),nh,mb,aba,arms}
    case C3{} CF{ok,cnt,h1,mb,aba,arms}: CF{Bool.and(ok,e8(fid,ops)),cnt,h1,mb,aba,arms}
def m5(tc: DC,+aa5: U32,+rh: U32,+rp: U32,+cidx: U32,+nid: U32,pre: List<&2,IrOp>,+c: U32,
  cid: U32,fs: List<&2,U32>,abd: List<&2,IrBlock>,abe: List<&2,IrBlock>,+nb: U32) -> CN:
  match tc:
    case DC{p1r,p2r,+nr2}:
      +cops = b5k_list_app(IrOp,b5k_list_rev(IrOp,p1r),b5k_list_rev(IrOp,p2r))
      CN{Con{IrBlock{nb,Con{IMutField{rp,cidx,c},Con{ICopy{rp,c},cops}},TJmp{aa5}},
        Con{IrBlock{nid,b5k_list_app(IrOp,pre,[IConst{nr2,0},ICtor{c,cid,tp(fs,nr2)}]),TBr{rp,nb,U32.add(nb,1)}},abd}},
        Con{IrBlock{U32.add(nb,1),Con{ICopy{rh,c},Con{ICopy{rp,c},cops}},TJmp{aa5}},abe},U32.add(nr2,1),U32.add(nb,2)}
def yx(flt: B5,orig: List<&2,IrOp>) -> List<&2,IrOp>:
  match flt:
    case D9{pre,_,_,post}: b5k_list_app(IrOp,pre,post)
    case DW{}: orig
def aak(dh: BF,ar: U32,aa5: U32,rh: U32,+rp: U32,cidx: U32,nid: U32,ops: List<&2,IrOp>,+rv: U32,rw: CN) -> CN:
  match dh rw:
    case C0{pre,c,cid,fs,args,_} CN{abd,abe,nr,nb}:
      m5(f9(ar,UM0{},args,0,DC{Nil{},Nil{},nr}),aa5,rh,rp,cidx,nid,pre,c,cid,fs,abd,abe,nb)
    case C3{} CN{abd,abe,nr,+nb}:
      CN{Con{IrBlock{U32.add(nb,1),Nil{},TRet{rv}},Con{IrBlock{nb,[IMutField{rp,cidx,rv}],TRet{rh}},
        Con{IrBlock{nid,ops,TBr{rp,nb,U32.add(nb,1)}},abd}}},abe,nr,U32.add(nb,2)}
def aag(+fid: U32,+ar: U32,+aa5: U32,+rh: U32,+rp: U32,+cidx: U32,+nid: U32,+ops: List<&2,IrOp>,
  +rv: U32,arm: BS,rw: CN) -> CN:
  match arm rw:
    case FF{c,cid,fs,args} CN{abd,abe,nr,nb}:
      m5(f9(ar,UM0{},args,0,DC{Nil{},Nil{},nr}),aa5,rh,rp,cidx,nid,Nil{},c,cid,fs,abd,abe,nb)
    case FG{args} CN{abd,abe,nr,nb}:
      sg(CN,f9(ar,UM0{},args,0,DC{Nil{},Nil{},nr}),p1r => p2r => nr2 => CN{Con{IrBlock{nid,
        b5k_list_app(IrOp,ops,b5k_list_app(IrOp,b5k_list_rev(IrOp,p1r),b5k_list_rev(IrOp,p2r))),TJmp{aa5}},
        abd},abe,nr2,nb})
    case FE{} rw0: aak(n4(fid,ar,rv,ops,Nil{}),ar,aa5,rh,rp,cidx,nid,ops,rv,rw0)
def aad(dh: BF,ar: U32,aa5: U32,rh: U32,+rp: U32,cidx: U32,nid: U32,ops: List<&2,IrOp>,tgt: U32,rw: CN) -> CN:
  match dh rw:
    case C0{pre,c,cid,fs,args,_} CN{abd,abe,nr,nb}:
      m5(f9(ar,UM0{},args,0,DC{Nil{},Nil{},nr}),aa5,rh,rp,cidx,nid,pre,c,cid,fs,abd,abe,nb)
    case C3{} CN{abd,abe,nr,nb}: CN{Con{IrBlock{nid,ops,TJmp{tgt}},abd},abe,nr,nb}
def hz(+fid: U32,+ar: U32,+aa5: U32,+rh: U32,+rp: U32,+cidx: U32,+bmap: RaVec<Maybe<&2,IrBlock>>,
  +aba: U32Map,+arms: RaVec<BS>,blks: List<&2,IrBlock>,rw: CN) -> CB<List<&2,IrBlock>,List<&2,IrBlock>,U32>:
  match blks rw:
    case Nil{} CN{abd,abe,nr,_}: CB{abd,abe,nr}
    case Con{IrBlock{+id,+ops,TRet{rv}},t} rw0:
      hz(fid,ar,aa5,rh,rp,cidx,bmap,aba,arms,t,aag(fid,ar,aa5,rh,rp,cidx,Bool.pick(U32,U32.is_zero(id),aa5,id),ops,rv,
        c8(BS,FE{},id,arms),rw0))
    case Con{IrBlock{+id,+ops,TJmp{+tgt}},t} rw0:
      hz(fid,ar,aa5,rh,rp,cidx,bmap,aba,arms,t,aad(n9(fid,ar,bmap,tgt,ops,Nil{}),ar,aa5,rh,rp,cidx,
        Bool.pick(U32,U32.is_zero(id),aa5,id),ops,tgt,rw0))
    case Con{IrBlock{+id,+ops,TBr{c,tb,fb}},t} CN{abd,abe,nr,nb}:
      hz(fid,ar,aa5,rh,rp,cidx,bmap,aba,arms,t,CN{Con{IrBlock{Bool.pick(U32,U32.is_zero(id),aa5,id),
        Bool.pick(List<&2,IrOp>,U32.is_ne(um_get(aba,id),0),
        yx(my(fid,ar,ops,Nil{}),ops),ops),TBr{c,tb,fb}},abd},abe,nr,nb})
    case Con{IrBlock{+id,+ops,TTailCall{_,args}},t} CN{abd,abe,nr,nb}:
      hz(fid,ar,aa5,rh,rp,cidx,bmap,aba,arms,t,sg(CN,f9(ar,UM0{},args,0,DC{Nil{},Nil{},nr}),
          p1r => p2r => nr2 => CN{Con{IrBlock{Bool.pick(U32,U32.is_zero(id),aa5,id),
            b5k_list_app(IrOp,ops,b5k_list_app(IrOp,b5k_list_rev(IrOp,p1r),b5k_list_rev(IrOp,p2r))),
            TJmp{aa5}},abd},abe,nr2,nb}))
    case Con{IrBlock{+id,ops,term},t} CN{abd,abe,nr,nb}:
      hz(fid,ar,aa5,rh,rp,cidx,bmap,aba,arms,t,
        CN{Con{IrBlock{Bool.pick(U32,U32.is_zero(id),aa5,id),ops,term},abd},abe,nr,nb})
def zn(+fid: U32,+nm: String,+ar: U32,+nregs: U32,+esc: Bool,+eff: Bool,+is_m: Bool,
  +bmap: RaVec<Maybe<&2,IrBlock>>,+blks: List<&2,IrBlock>,sc: CF) -> IrFn:
  match sc:
    case CF{True{},cnt,+h1,+maxb,aba,arms}:
      +rh = U32.max(nregs,ar)
      +aa5 = U32.add(maxb,1)
      low_if(IrFn,Bool.and(U32.is_gt(cnt,0),Bool.and(U32.is_ne(h1,0),U32.is_ne(h1,4294967295))),
        _ => cq(List<&2,IrBlock>,List<&2,IrBlock>,U32,IrFn,
          hz(fid,ar,aa5,rh,U32.add(rh,1),U32.sub(h1,1),bmap,aba,arms,blks,
            CN{Nil{},Nil{},U32.add(rh,2),U32.add(maxb,2)}),abd => abe => nr => IrFn{fid,nm,ar,nr,esc,eff,is_m,
            Con{IrBlock{0,[IConst{rh,0},IConst{U32.add(rh,1),0}],TJmp{aa5}},
              b5k_list_app(IrBlock,b5k_list_rev(IrBlock,abd),b5k_list_rev(IrBlock,abe))}}),
        _ => IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks})
    case _: IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks}
type CY is Data:
  CY{cfid: U32Map,cnc: U32Map}
def aar(mb: Maybe<&2,IrBlock>,+cid: U32,st: CY) -> CY:
  match mb st:
    case Some{IrBlock{_,Con{ITake{caps,0},Con{ICallDirect{_,tfid,_},Nil{}}},TRet{_}}} CY{cf,cn}:
      CY{um_set(cf,cid,U32.add(tfid,1)),um_set(cn,cid,b5k_u32_list_len(caps))}
    case Some{IrBlock{_,Con{ISink{0},Con{ICallDirect{_,tfid,_},Nil{}}},TRet{_}}} CY{cf,cn}:
      CY{um_set(cf,cid,U32.add(tfid,1)),um_set(cn,cid,0)}
    case _ _: st
def vk(fns: List<&2,IrFn>) -> CY:
  match fns:
    case Nil{}: CY{UM0{},UM0{}}
    case Con{IrFn{0,_,_,_,_,_,_,Con{IrBlock{0,_,TSwitch{_,arms,_}},rest}},_}:
      opt_foldl(~IrSwitchArm,~RaVec<Maybe<&2,IrBlock>>,~CY,~(bm => a => +s => opt_un_arm(CY,a,+c => +t =>
        Bool.pick(CY,Bool.and(U32.is_ne(c,38),U32.is_lt(t,1024)),
        aar(ak(bm,t),c,s),s))),opt_index_blks(rest,RVEmpty{}),arms,CY{UM0{},UM0{}})
    case Con{_,t}: vk(t)
def wn(pe: AO,+cf: U32Map,+cn: U32Map,+d: U32,+c: U32,+arg: U32,+acc: List<&2,IrOp>,+aa2: U32Map) -> CJ:
  match pe:
    case DK{v,+cid,+k,+fs}:
      +ok = Bool.and(U32.is_eq(v,c),Bool.and(U32.is_ne(um_get(cf,cid),0),U32.is_eq(k,um_get(cn,cid))))
      CJ{Con{Bool.pick(IrOp,ok,ICallDirect{d,U32.sub(um_get(cf,cid),1),b5k_list_app(U32,fs,[arg])},
        ICallDirect{d,0,[c,arg]}),acc},Bool.pick(U32Map,ok,um_set(aa2,c,1),aa2)}
    case D4{}: CJ{Con{ICallDirect{d,0,[c,arg]},acc},aa2}
def i7(+cf: U32Map,+cn: U32Map,+aaw: U32Map,+uses: U32Map,+ar: U32,ops: List<&2,IrOp>,+pc: RaVec<AO>,st: CJ) -> CJ:
  match ops st:
    case Nil{} _: st
    case Con{ICtor{+d,+cid,+fs},t} CJ{acc,aa2}:
      i7(cf,cn,aaw,uses,ar,t,opt_rv_put(AO,Bool.and(U32.is_ne(um_get(cf,cid),0),Bool.and(U32.is_lt(d,4096),
          Bool.and(U32.is_eq(um_get(aaw,d),1),Bool.and(U32.is_eq(um_get(uses,d),1),ii(aaw,ar,fs))))),6n,d,
        DK{d,cid,b5k_u32_list_len(fs),fs},pc),CJ{Con{ICtor{d,cid,fs},acc},aa2})
    case Con{ICallDirect{d,0,Con{+c,Con{+arg,Nil{}}}},t} CJ{acc,aa2}:
      i7(cf,cn,aaw,uses,ar,t,pc,wn(ra_vec_get(AO,6n,D4{},c,pc),cf,cn,d,c,arg,acc,aa2))
    case Con{op,t} CJ{acc,aa2}: i7(cf,cn,aaw,uses,ar,t,pc,CJ{Con{op,acc},aa2})
type CM is Data:
  CM{arm: U32Map,aaz: U32Map,bad: U32Map,aa1: U32Map}
def f6(ops: List<&2,IrOp>,st: CM) -> CM:
  match ops st:
    case Nil{} _: st
    case Con{ICtor{+d,+cid,+fs},t} CM{+arm,+aaz,+bad,aa1}:
      +k = b5k_u32_list_len(fs)
      +ok = Bool.and(U32.is_lt(d,4096),Bool.and(U32.is_ge(k,2),
          Bool.and(U32.is_le(k,16),Bool.or(U32.is_zero(um_get(arm,d)),U32.is_eq(um_get(arm,d),k)))))
      f6(t,CM{Bool.pick(U32Map,ok,um_set(arm,d,k),arm),
          Bool.pick(U32Map,ok,um_set(aaz,d,d5(um_get(aaz,d),U32.add(cid,1))),aaz),
          Bool.pick(U32Map,ok,du(fs,bad),um_set(du(fs,bad),d,1)),aa1})
    case Con{ITake{+ds,+s},t} CM{+arm,aaz,+bad,aa1}:
      +k = b5k_u32_list_len(ds)
      +ok = Bool.and(U32.is_lt(s,4096),Bool.and(U32.is_ge(k,2),
        Bool.and(U32.is_le(k,16),Bool.or(U32.is_zero(um_get(arm,s)),U32.is_eq(um_get(arm,s),k)))))
      f6(t,CM{Bool.pick(U32Map,ok,um_set(arm,s,k),arm),aaz,Bool.pick(U32Map,ok,du(ds,bad),um_set(du(ds,bad),s,1)),aa1})
    case Con{ICopy{_,_},t} _: f6(t,st)
    case Con{IKeep{_,_},t} _: f6(t,st)
    case Con{ISink{+s},t} CM{arm,aaz,+bad,aa1}:
      f6(t,CM{arm,aaz,Bool.pick(U32Map,U32.is_lt(s,4096),bad,um_set(bad,s,1)),aa1})
    case Con{ITag{+d,+s},t} CM{arm,aaz,bad,aa1}: f6(t,CM{arm,aaz,um_set(bad,d,1),um_set(aa1,s,1)})
    case Con{+op,t} CM{arm,aaz,bad,aa1}: f6(t,CM{arm,aaz,g7(op,g6(op,bad)),aa1})
def vw(-R: Type,m: CM,k: U32Map -> U32Map -> U32Map -> U32Map -> R) -> R:
  CM{a,b,c,d} = m
  k(a,b,c,d)
def vn(+d: U32,+s: U32,st: CM) -> CM:
  match st:
    case CM{+arm,+aaz,+bad,+aa1}:
      +ad = um_get(arm,d)
      +as0 = um_get(arm,s)
      +ac6 = Bool.or(U32.is_ge(d,4096),Bool.or(U32.is_ge(s,4096),Bool.or(U32.is_ne(um_get(bad,d),0),
            Bool.or(U32.is_ne(um_get(bad,s),0),
              Bool.and(U32.is_ne(ad,0),Bool.and(U32.is_ne(as0,0),U32.is_ne(ad,as0)))))))
      +a2 = Bool.pick(U32,U32.is_ne(ad,0),ad,as0)
      Bool.pick(CM,U32.is_eq(d,s),CM{arm,aaz,bad,aa1},
        CM{Bool.pick(U32Map,Bool.and(Bool.not(ac6),U32.is_ne(a2,0)),um_set(um_set(arm,d,a2),s,a2),arm),
          Bool.pick(U32Map,ac6,aaz,um_set(aaz,d,d5(um_get(aaz,d),um_get(aaz,s)))),
          Bool.pick(U32Map,ac6,um_set(um_set(bad,d,1),s,1),bad),Bool.pick(U32Map,
            Bool.and(Bool.not(ac6),Bool.or(U32.is_ne(um_get(aa1,d),0),U32.is_ne(um_get(aa1,s),0))),
            um_set(um_set(aa1,d,1),s,1),aa1)})
def aao(op: IrOp,st: CM) -> CM:
  match op:
    case ICopy{d,s}: vn(d,s,st)
    case IKeep{d,s}: vn(d,s,st)
    case _: st
def v4(k: Nat,+blks: List<&2,IrBlock>,st: CM) -> CM:
  match k:
    case 0n: st
    case 1n+p: v4(p,blks,ew(~CM,~(op => s => aao(op,s)),blks,st))
def aam(+arm: U32Map,+aaz: U32Map,+bad: U32Map,+aa1: U32Map,+v: U32) -> Bool:
  Bool.and(U32.is_zero(um_get(bad,v)),Bool.and(U32.is_ge(um_get(arm,v),2),Bool.and(U32.is_ne(um_get(aaz,v),0),
    Bool.or(U32.is_zero(um_get(aa1,v)),U32.is_ne(um_get(aaz,v),4294967295)))))
def kg(+arm: U32Map,+aaz: U32Map,+aa1: U32Map,+v: U32,+bad: U32Map) -> U32Map:
  Bool.pick(U32Map,aam(arm,aaz,bad,aa1,v),bad,um_set(bad,v,1))
def w8(k: BW,op: IrOp,+m: U32Map) -> U32Map:
  match k op:
    case ER{} _: g7(op,m)
    case GP{} _: g6(op,m)
    case E5{aay} _: xh(aay,op,m)
    case F3{aaw,ar} _: zg(aaw,ar,op,m)
    case D2{p} ICopy{d,s}: p5(p,d,s,m)
    case D2{p} IKeep{d,s}: p5(p,d,s,m)
    case D8{aaw,ar} ICopy{d,s}: o5(aaw,ar,d,s,m)
    case D8{aaw,ar} IKeep{d,s}: o5(aaw,ar,d,s,m)
    case F4{} ICallClosure{_,fid,_}: um_set(m,fid,1)
    case E6{aa6,sc,orig} ICallDirect{_,cfid,args}: ly(aa6,cfid,sc,orig,args,0,m)
    case GI{} IKeep{d,_}: um_set(m,d,1)
    case GM{+aaw,+km,+ar} ICopy{+d,s}:
      +rs = bg(m,s)
      Bool.pick(U32Map,Bool.and(U32.is_ge(d,ar),Bool.and(U32.is_eq(um_get(aaw,d),1),Bool.and(U32.is_zero(um_get(km,d)),
        Bool.and(U32.is_zero(um_get(km,rs)),Bool.and(U32.is_ne(d,rs),ai(aaw,ar,rs)))))),um_set(m,d,U32.add(rs,1)),m)
    case GU{} ICallDirect{_,cfid,_}: e7(m,cfid)
    case GU{} ICallClosure{_,cfid,_}: e7(m,cfid)
    case GZ{aaw,ar} ICmp{+d,+cop,_,_}:
      Bool.pick(U32Map,Bool.and(U32.is_lt(cop,6),Bool.and(U32.is_ge(d,ar),U32.is_eq(um_get(aaw,d),1))),um_set(m,d,1),m)
    case E9{+aaw,+ar} ITag{+d,+s}: Bool.pick(U32Map,Bool.and(ai(aaw,ar,d),ai(aaw,ar,s)),um_set(m,d,U32.add(s,1)),m)
    case FR{} IKeep{_,s}: um_set(m,s,1)
    case DR{+arm,+aaz,+aa1} ICopy{d,s}: kg(arm,aaz,aa1,d,kg(arm,aaz,aa1,s,m))
    case DR{+arm,+aaz,+aa1} IKeep{d,s}: kg(arm,aaz,aa1,d,kg(arm,aaz,aa1,s,m))
    case DR{arm,aaz,aa1} ITake{_,s}: kg(arm,aaz,aa1,s,m)
    case DR{arm,aaz,aa1} ITag{_,s}: kg(arm,aaz,aa1,s,m)
    case DR{arm,aaz,aa1} ISink{s}: kg(arm,aaz,aa1,s,m)
    case FW{} IConst{d,_}: um_set(m,d,1)
    case EG{} ICtor{d,cid,Nil{}}: um_set(m,d,U32.add(cid,1))
    case FH{} IConst{d,v}: um_set(m,d,U32.add(v,1))
    case FA{al} IArrOp{Con{_,Con{dv,Nil{}}},72,Con{a,_}}: Bool.pick(U32Map,U32.is_ne(um_get(al,a),0),um_set(m,dv,1),m)
    case FA{al} IArrOp{Con{dv,Nil{}},78,Con{a,_}}: Bool.pick(U32Map,U32.is_ne(um_get(al,a),0),um_set(m,dv,1),m)
    case EJ{} ICopy{d,s}: Bool.pick(U32Map,U32.is_ne(um_get(m,s),0),um_set(m,d,1),m)
    case EJ{} IArrOp{Con{da,_},+aop,Con{a,_}}:
      Bool.pick(U32Map,Bool.and(Bool.or(Bool.and(U32.is_ge(aop,72),U32.is_le(aop,74)),
        Bool.and(U32.is_ge(aop,79),U32.is_le(aop,81))),U32.is_ne(um_get(m,a),0)),um_set(m,da,1),m)
    case GL{} ITag{d,s}: um_set(m,d,U32.add(s,1))
    case GL{} op0: (+d1 = opt_op_dst1(op0); Bool.pick(U32Map,U32.is_ne(d1,0),um_set(m,U32.sub(d1,1),0),m))
    case GG{aaw,ar} ICopy{+d,s}:
      Bool.pick(U32Map,Bool.and(U32.is_ge(d,ar),U32.is_eq(um_get(aaw,d),1)),um_set(m,d,U32.add(s,1)),m)
    case D7{} ICopy{d,s}:
      (+o = um_get(m,s); Bool.pick(U32Map,U32.is_ne(o,0),jq(o,Con{d,Nil{}},m),m))
    case D7{} IKeep{d,s}:
      (+o = um_get(m,s); Bool.pick(U32Map,U32.is_ne(o,0),jq(o,Con{d,Nil{}},m),m))
    case D7{} ITake{ds,s}:
      (+o = um_get(m,s); Bool.pick(U32Map,U32.is_ne(o,0),jq(o,ds,m),m))
    case F1{aaw,ar} IConst{+d,_}: Bool.pick(U32Map,Bool.and(U32.is_ge(d,ar),U32.is_eq(um_get(aaw,d),1)),um_set(m,d,1),m)
    case _ _: m
def ej(+k: BW,ops: List<&2,IrOp>,m: U32Map) -> U32Map:
  opt_foldl(~IrOp,~BW,~U32Map,~(e => op => acc => w8(e,op,acc)),k,ops,m)
def az(+k: BW,blks: List<&2,IrBlock>,m: U32Map) -> U32Map:
  opt_foldl(~IrBlock,~BW,~U32Map,~(e => b => acc => opt_un_blk(U32Map,b,_ => ops => _ => ej(e,ops,acc))),k,blks,m)
def gx(+k: BW,n: Nat,+blks: List<&2,IrBlock>,m: U32Map) -> U32Map:
  match n:
    case 0n: m
    case 1n+p: gx(k,p,blks,az(k,blks,m))
def hv(ops: List<&2,IrOp>,m: U32Map) -> U32Map: ej(ER{},ops,m)
def ay(blks: List<&2,IrBlock>,m: U32Map) -> U32Map: az(ER{},blks,m)
def eg(ops: List<&2,IrOp>,m: U32Map) -> U32Map: ej(GP{},ops,m)
def dd(blks: List<&2,IrBlock>,m: U32Map) -> U32Map:
  opt_foldl0(~IrBlock,~U32Map,~(b => acc => opt_un_blk(U32Map,b,_ => ops => term => eo(term,eg(ops,acc)))),blks,m)
def f8(+small: Bool,+aay: U32Map,+psc: U32Map,+fid: U32,+ar: U32,+blks: List<&2,IrBlock>) -> U32Map:
  m0 = az(E5{aay},blks,ny(fid,psc,U32.to_nat(ar),0,UM0{}))
  +pn = Bool.pick(Nat,small,2n,1n)
  +m1 = gx(D2{True{}},pn,blks,gx(D2{False{}},pn,blks,m0))
  low_if(U32Map,Bool.and(small,U32.is_ge(fid,3)),_ => gx(F3{ay(blks,UM0{}),ar},6n,blks,m1),_ => m1)
def pw(aaw: U32Map,ar: U32,blks: List<&2,IrBlock>,m: U32Map) -> U32Map:
  az(D8{aaw,ar},blks,m)
def mh(fns: List<&2,IrFn>,m: U32Map) -> U32Map:
  opt_foldl0(~IrFn,~U32Map,~(f => acc => opt_un_fn(U32Map,f,
    fid => _ => _ => _ => esc => _ => is_m => blks => (+fi = fid; +ac = acc; az(F4{},blks,
    Bool.pick(U32Map,Bool.or(U32.is_lt(fi,3),Bool.or(U32.is_ge(fi,2048),Bool.or(esc,is_m))),um_set(ac,fi,1),
    ac))))),fns,m)
def k3(+aax: U32,+sc: U32Map,+orig: U32Map,blks: List<&2,IrBlock>,obs: U32Map) -> U32Map:
  match blks:
    case Nil{}: obs
    case Con{IrBlock{_,ops,TTailCall{cfid,args}},t}:
      k3(aax,sc,orig,t,ly(aax,cfid,sc,orig,args,0,ej(E6{aax,sc,orig},ops,obs)))
    case Con{IrBlock{_,ops,_},t}: k3(aax,sc,orig,t,ej(E6{aax,sc,orig},ops,obs))
def qm(+small: Bool,+psc: U32Map,fns: List<&2,IrFn>,st: CR) -> CR:
  match fns st:
    case Nil{} _: st
    case Con{IrFn{+fid,_,+ar,_,_,_,_,+blks},t} CR{+aay,obs,chg}:
      +sc = f8(small,aay,psc,fid,ar,blks)
      orig = iy(blks,pw(ay(blks,UM0{}),ar,blks,d9(U32.to_nat(ar),0,UM0{})))
      obs1 = k3(fid,sc,orig,blks,obs)
      +new_ret = Bool.and(U32.is_ge(fid,3),Bool.and(U32.is_zero(um_get(aay,fid)),gq(fid,aay,sc,blks,False{})))
      qm(small,psc,t,CR{Bool.pick(U32Map,new_ret,um_set(aay,fid,1),aay),obs1,Bool.or(chg,new_ret)})
def yl(fuel: Nat,+small: Bool,+bad: U32Map,+fns: List<&2,IrFn>,st: CR) -> CR:
  match fuel st:
    case 0n _: st
    case _ CR{aay,psc,False{}}: CR{aay,psc,False{}}
    case 1n+p CR{aay,+acz,True{}}: yl(p,small,bad,fns,aaa(bad,fns,acz,qm(small,acz,fns,CR{aay,UM0{},False{}})))
def m4(+small: Bool,+fns: List<&2,IrFn>,aay: U32Map) -> CR:
  yl(Bool.pick(Nat,small,16n,1n),small,mh(fns,UM0{}),fns,CR{aay,UM0{},True{}})
type C8 is Data:
  C8{gh: U32Map,gv: U32Map,sx: U32Map,sk: U32Map,nr: U32,rev: List<&2,IrOp>}
def aap(+aaw: U32Map,+ar: U32,op: IrOp,st: C8) -> C8:
  match op st:
    case IConst{+d,+v} C8{gh,gv,sx,sk,nr,rev}:
      C8{um_set(gh,d,1),um_set(gv,d,v),um_set(sx,d,0),sk,nr,Con{IConst{d,v},rev}}
    case ICopy{+d,+s} C8{+gh,+gv,+sx,+sk,nr,rev}:
      g1 = um_set(gh,d,um_get(gh,s))
      v1 = um_set(gv,d,um_get(gv,s))
      x1 = um_set(sx,d,um_get(sx,s))
      k1 = um_set(sk,d,um_get(sk,s))
      C8{g1,v1,x1,k1,nr,Con{ICopy{d,s},rev}}
    case IBin{+d,+bop,+a,+b} C8{+gh,+gv,+sx,+sk,+nr,+rev}:
      +k = um_get(gv,b)
      +k_ok = Bool.and(U32.is_eq(um_get(gh,b),1),Bool.and(U32.is_ge(k,1),U32.is_le(k,31)))
      +is_sh = Bool.and(Bool.or(U32.is_eq(bop,8),U32.is_eq(bop,9)),Bool.and(k_ok,ai(aaw,ar,a)))
      +xa = um_get(sx,a)
      +xb = um_get(sx,b)
      +ka = um_get(sk,a)
      +kb = um_get(sk,b)
      +oa = U32.shrn(ka,5n)
      +aa = U32.and(ka,31)
      +ob = U32.shrn(kb,5n)
      +ab = U32.and(kb,31)
      +pair_ok = Bool.and(U32.is_ne(xa,0),Bool.and(U32.is_eq(xa,xb),U32.is_ne(oa,ob)))
      +is_rot = Bool.and(Bool.or(U32.is_eq(bop,6),U32.is_eq(bop,7)),Bool.and(pair_ok,U32.is_eq(U32.add(aa,ab),32)),)
      +rl = Bool.pick(U32,U32.is_eq(oa,8),aa,ab)
      sx1 = Bool.pick(U32Map,is_sh,um_set(sx,d,U32.add(a,1)),um_set(sx,d,0))
      sk1 = Bool.pick(U32Map,is_sh,um_set(sk,d,U32.or(U32.shln(bop,5n),k)),sk)
      low_if(C8,is_rot,_ => C8{um_set(gh,d,0),gv,um_set(sx,d,0),sk,U32.add(nr,1),
          Con{IBin{d,16,U32.sub(xa,1),nr},Con{IConst{nr,rl},rev}},},
        _ => C8{um_set(gh,d,0),gv,sx1,sk1,nr,Con{IBin{d,bop,a,b},rev}},)
    case +op0 C8{gh,gv,sx,sk,nr,rev}: C8{c9(op0,gh),gv,c9(op0,sx),sk,nr,Con{op0,rev}}
def z8(id: U32,term: IrTerm,acc: List<&2,IrBlock>,st: C8) -> B9:
  C8{_,_,_,_,nr1,rev} = st
  B9{Con{IrBlock{id,b5k_list_rev(IrOp,rev),term},acc},nr1}
def ur(+aaw: U32Map,+ar: U32,+gh: U32Map,+gv: U32Map,blks: List<&2,IrBlock>,st: B9) -> B9:
  match blks st:
    case Nil{} B9{acc,nr}: B9{b5k_list_rev(IrBlock,acc),nr}
    case Con{IrBlock{id,ops,term},t} B9{acc,nr}:
      s1 = z8(id,term,acc,opt_foldl2(~IrOp,~U32Map,~U32,~C8,
        ~(d => a => op => s => aap(d,a,op,s)),aaw,ar,ops,C8{gh,gv,UM0{},UM0{},nr,Nil{}}))
      ur(aaw,ar,gh,gv,t,s1)
def aah(aaw: U32Map,ar: U32,gh: U32Map,gv: U32Map,r: B9) -> B9:
  B9{blks1,nr1} = r
  ur(aaw,ar,gh,gv,blks1,B9{Nil{},nr1})
def ng(do_facts: Bool,f: IrFn) -> IrFn:
  match do_facts f:
    case False{} IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks}:
      g4(fid,nm,ar,esc,eff,is_m,ry(RVEmpty{},UM0{},UM0{},blks,B9{Nil{},nregs}))
    case True{} IrFn{fid,nm,+ar,nregs,esc,eff,is_m,+blks}:
      +aaw = ay(blks,UM0{})
      f7(IrFn,gl(aaw,ar,blks,gl(aaw,ar,blks,CC{UM0{},UM0{}})),+gh => +gv => g4(fid,nm,ar,esc,eff,is_m,aah(aaw,ar,gh,gv,
          ry(io(aaw,ar,bq(blks),blks,RVEmpty{}),gh,gv,blks,B9{Nil{},nregs}))))
def yf(+reach: U32Map,fns: List<&2,IrFn>,m: U32Map) -> U32Map:
  opt_foldl(~IrFn,~U32Map,~U32Map,~(r => f => +ac => opt_un_fn(U32Map,f,fid => _ => _ => _ => _ => _ => _ => blks =>
    Bool.pick(U32Map,U32.is_ne(um_get(r,fid),0),ee(~U32Map,
      ~(_ => ops => tm => acc => (+m1 = ej(GU{},ops,acc); +cf = g3(tm);
      Bool.pick(U32Map,U32.is_zero(cf),m1,e7(m1,U32.sub(cf,1))))),blks,ac),ac))),reach,fns,m)
def l6(+abm: Bool,+leaf: Bool,+ab0: U32,+abu: U32,+fns: List<&2,IrFn>,bank: InlBank) -> InlBank:
  j0(abm,low_if(U32Map,abm,_ => yf(oz(fns),fns,UM0{}),_ => UM0{}),leaf,ab0,abu,fns,bank)
def i5(+abr: Bool,+fns: List<&2,IrFn>,bank: InlBank) -> InlBank:
  j3(abr,low_if(U32Map,abr,_ => yf(oz(fns),fns,UM0{}),_ => UM0{}),fns,bank)
def pq(+aaw: U32Map,+ar: U32,+blks: List<&2,IrBlock>) -> U32Map:
  gx(D8{aaw,ar},2n,blks,d9(U32.to_nat(ar),0,UM0{}))
def q5(+v: U32,ops: List<&2,IrOp>,+cur: U32) -> U32:
  match ops:
    case Con{ICtor{d,+cid,+fs},Nil{}}:
      +k = b5k_u32_list_len(fs)
      +enc = U32.or(U32.shln(U32.add(cid,1),5n),k)
      +ok = Bool.and(U32.is_eq(d,v),
        Bool.and(U32.is_ge(k,2),Bool.and(U32.is_le(k,16),Bool.or(U32.is_zero(cur),U32.is_eq(cur,enc)))))
      Bool.pick(U32,ok,enc,4294967295)
    case Con{_,Nil{}}: 4294967295
    case Con{_,t}: q5(v,t,cur)
    case Nil{}: 4294967295
def jc(+fid: U32,blks: List<&2,IrBlock>,cur: U32) -> U32:
  match blks:
    case Nil{}: cur
    case Con{IrBlock{_,ops,TRet{v}},t}: jc(fid,t,q5(v,ops,cur))
    case Con{IrBlock{_,_,TTailCall{tfid,_}},t}: jc(fid,t,Bool.pick(U32,U32.is_eq(tfid,fid),cur,4294967295))
    case Con{_,t}: jc(fid,t,cur)
def aaq(-R: Type,s: C7,k: U32Map -> U32Map -> U32Map -> U32Map -> R) -> R:
  C7{a,b,c,d} = s
  k(a,b,c,d)
def qn(mb: Maybe<&2,IrBlock>) -> U32Map:
  match mb:
    case Some{IrBlock{_,ops,term}}: eo(term,eg(ops,UM0{}))
    case None{}: UM0{}
def aaj(-R: Type,s: CX,k: List<&2,IrOp> -> List<&2,IrOp> -> List<&2,IrOp> -> U32 -> U32 -> R) -> R:
  CX{_,_,keep,st,sf,ct,cf} = s
  k(keep,st,sf,ct,cf)
def n5(+aaw: U32Map,+uses: U32Map,+ar: U32,+preds: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,
  blks: List<&2,IrBlock>,r: CE) -> CE:
  match blks r:
    case Nil{} _: r
    case Con{IrBlock{+id,+ops,TBr{+c,+tb,+fb}},t} CE{+acc,+abb}:
      +okt = Bool.and(U32.is_ne(tb,fb),bz(preds,id,tb))
      +okf = Bool.and(U32.is_ne(tb,fb),bz(preds,id,fb))
      r1 = low_if(CE,Bool.or(okt,okf),_ => (+ut0 = Bool.pick(U32Map,okt,qn(ak(bmap,tb)),UM0{});
          +uf0 = Bool.pick(U32Map,okf,qn(ak(bmap,fb)),UM0{});
          aaj(CE,j6(aaw,uses,ar,okt,okf,b5k_list_rev(IrOp,ops),True{},UM0{},CX{ut0,uf0,Nil{},Nil{},Nil{},0,0}),
            keep => st => sf => ct => cf => yo(U32.is_ge(ct,1),U32.is_ge(cf,1),id,ops,c,tb,fb,
              aaw,uses,ar,ut0,uf0,keep,st,sf,acc,abb))),_ => CE{Con{IrBlock{id,ops,TBr{c,tb,fb}},acc},abb})
      n5(aaw,uses,ar,preds,bmap,t,r1)
    case Con{b,t} CE{acc,abb}: n5(aaw,uses,ar,preds,bmap,t,CE{Con{b,acc},abb})
def o6(+fid: U32,+ar: U32,+hdr: U32,+fu: U32Map,blks: List<&2,IrBlock>,st: B9) -> B9:
  match blks st:
    case Nil{} B9{acc,nr}: B9{b5k_list_rev(IrBlock,acc),nr}
    case Con{IrBlock{+id,+ops,TTailCall{+cfid,+args}},t} B9{+acc,+nr}:
      st1 = low_if(B9,Bool.and(U32.is_eq(cfid,fid),U32.is_eq(b5k_u32_list_len(args),ar)),
        _ => bj(List<&2,IrOp>,U32Map,B9,ke(o8(ar,fu,eg(ops,UM0{}),du(args,UM0{}),args,0,UM0{}),ops,UM0{},Nil{}),
          abq => done => sg(B9,f9(ar,done,args,0,DC{Nil{},Nil{},nr}),p1r => p2r => nr2 => B9{Con{IrBlock{id,
              b5k_list_app(IrOp,abq,b5k_list_app(IrOp,b5k_list_rev(IrOp,p1r),b5k_list_rev(IrOp,p2r))),
              TJmp{hdr}},acc},nr2})),_ => B9{Con{IrBlock{id,ops,TTailCall{cfid,args}},acc},nr})
      o6(fid,ar,hdr,fu,t,st1)
    case Con{b,t} B9{acc,nr}: o6(fid,ar,hdr,fu,t,B9{Con{b,acc},nr})
def ye(fid: U32,ar: U32,+id: U32,ops: List<&2,IrOp>,+val: U32,rev: List<&2,IrOp>) -> IrBlock:
  match rev:
    case Con{ICallDirect{dst,+cfid,+args},rest}:
      Bool.pick(IrBlock,Bool.and(U32.is_eq(dst,val),Bool.and(U32.is_eq(cfid,fid),U32.is_eq(b5k_u32_list_len(args),ar))),
        IrBlock{id,b5k_list_rev(IrOp,rest),TTailCall{cfid,args}},IrBlock{id,ops,TRet{val}})
    case _: IrBlock{id,ops,TRet{val}}
def x5(+fid: U32,+ar: U32,b: IrBlock) -> IrBlock:
  match b:
    case IrBlock{id,+ops,TRet{val}}: ye(fid,ar,id,ops,val,b5k_list_rev(IrOp,ops))
    case other: other
def opt_self_tc_blks(+fid: U32,+ar: U32,blks: List<&2,IrBlock>) -> List<&2,IrBlock>:
  opt_mapl2(~IrBlock,~U32,~U32,~IrBlock,~(f => a => b => x5(f,a,b)),fid,ar,blks)
def x8(f: IrFn) -> IrFn:
  match f:
    case IrFn{+fid,+nm,+ar,+nregs,+esc,+eff,+is_m,Con{IrBlock{+hdr,ops0,t0},rest}}:
      +blks : List<&2,IrBlock> = opt_self_tc_blks(fid,ar,Con{IrBlock{hdr,ops0,t0},rest})
      low_if(IrFn,U32.is_gt(ar,32),_ => g4(fid,nm,ar,esc,eff,is_m,
        o6(fid,ar,hdr,dd(blks,UM0{}),blks,B9{Nil{},U32.max(nregs,ar)})),_ => IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks})
    case other: other
def su(mb: Maybe<&2,IrBlock>,m: U32Map) -> U32Map:
  match mb:
    case Some{IrBlock{_,+ops,term}}: hv(ops,eo(term,eg(ops,m)))
    case None{}: m
def aab(+preds: U32Map,+ab1: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,+id: U32,term: IrTerm,ps: List<&2,
  AL>,+ab7: RaVec<List<&2,AL>>) -> RaVec<List<&2,AL>>:
  match term ps:
    case _ Nil{}: ab7
    case TJmp{+tgt} Con{h,t}: opt_rv_put(List<&2,AL>,bz(preds,id,tgt),5n,tgt,Con{h,t},ab7)
    case TBr{_,+tb,+fb} Con{+h,+t}:
      +diam = iw(preds,id,tb,fb)
      +jt = um_get(ab1,tb)
      +m = U32.sub(jt,1)
      +mbt = ak(bmap,tb)
      +mbf = ak(bmap,fb)
      +ok_m = Bool.and(Bool.not(Bool.or(l7(mbt),l7(mbf))),
        Bool.and(diam,Bool.and(U32.is_ne(jt,0),Bool.and(U32.is_eq(jt,um_get(ab1,fb)),
          Bool.and(U32.is_lt(m,1024),Bool.and(U32.is_ne(m,id),U32.is_eq(um_get(preds,m),2)))))))
      Bool.pick(RaVec<List<&2,AL>>,ok_m,ra_vec_set(List<&2,AL>,5n,m,eh(su(mbf,su(mbt,UM0{})),Con{h,t}),ab7),
        opt_rv_put(List<&2,AL>,bz(preds,id,fb),5n,fb,Con{h,t},
          opt_rv_put(List<&2,AL>,bz(preds,id,tb),5n,tb,Con{h,t},ab7)))
    case TSwitch{_,arms,+db} Con{+h,+t}:
      opt_rv_put(List<&2,AL>,bz(preds,id,db),5n,db,Con{h,t},
        opt_foldl3(~IrSwitchArm,~U32Map,~U32,~List<&2,AL>,~RaVec<List<&2,AL>>,
          ~(pr => i0 => p0 => a => pm => opt_un_arm(RaVec<List<&2,AL>>,a,
            _ => +tg => opt_rv_put(List<&2,AL>,bz(pr,i0,tg),5n,tg,p0,pm))),preds,id,Con{h,t},arms,ab7))
    case _ _: ab7
def w4(+ack: U32Map,+preds: U32Map,+ab1: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,blks: List<&2,IrBlock>,
  +ab7: RaVec<List<&2,AL>>) -> List<&2,IrBlock>:
  match blks:
    case Nil{}: Nil{}
    case Con{IrBlock{+id,+ops,+term},t}:
      +bu = eo(term,eg(ops,UM0{}))
      cq(List<&2,AL>,U32Map,List<&2,IrOp>,List<&2,IrBlock>,oo(ack,bu,ops,
        CB{eh(bu,c8(List<&2,AL>,Nil{},id,ab7)),UM0{},Nil{}}),
        pool => _ => rev => Con{IrBlock{id,b5k_list_rev(IrOp,rev),term},
        w4(ack,preds,ab1,bmap,t,aab(preds,ab1,bmap,id,term,pool,ab7))})
def y7(mb: Maybe<&2,IrBlock>,+pn: U32) -> Bool:
  match mb:
    case Some{IrBlock{_,ops,TRet{rv}}}: U32.is_zero(um_get(eo(TRet{rv},eg(ops,UM0{})),pn))
    case _: False{}
def tz(mb: Maybe<&2,IrBlock>,+fid: U32,+rec: U32) -> Bool:
  match mb:
    case Some{IrBlock{_,+sops,TRet{rv}}}:
      Bool.and(U32.is_eq(rv,rec),Bool.and(e8(fid,sops),U32.is_zero(um_get(eg(sops,UM0{}),rec))))
    case _: False{}
def yi(ct: BF,fid: U32,+rec: U32,id: U32,tb: U32,fb: U32,mt: Maybe<&2,IrBlock>,mf: Maybe<&2,
  IrBlock>,args: List<&2,U32>,st: CF) -> CF:
  match ct:
    case C0{pre,c,cid,fs,a0,acf}: qy(C0{pre,c,cid,fs,a0,acf},tz(mf,fid,rec),id,tb,fb,args,st)
    case C3{}: qy(s9(mf,rec),tz(mt,fid,rec),id,fb,tb,args,st)
def zf(+fid: U32,+preds: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,+id: U32,+tb: U32,+fb: U32,flt: B5,st: CF) -> CF:
  match flt st:
    case D9{_,+rec,+args,_} _:
      +br_ok = Bool.and(U32.is_ne(tb,fb),Bool.and(U32.is_lt(tb,1024),
          Bool.and(U32.is_lt(fb,1024),Bool.and(U32.is_eq(um_get(preds,tb),1),U32.is_eq(um_get(preds,fb),1)))))
      +mt = Bool.pick(Maybe<&2,IrBlock>,br_ok,ra_vec_get(Maybe<&2,IrBlock>,5n,None{},tb,bmap),None{})
      +mf = Bool.pick(Maybe<&2,IrBlock>,br_ok,ra_vec_get(Maybe<&2,IrBlock>,5n,None{},fb,bmap),None{})
      yi(s9(mt,rec),fid,rec,id,tb,fb,mt,mf,args,st)
    case DW{} CF{_,cnt,h1,mb,aba,arms}: CF{False{},cnt,h1,mb,aba,arms}
def hh(+fid: U32,+ar: U32,+preds: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,blks: List<&2,IrBlock>,st: CF) -> CF:
  match blks st:
    case Nil{} _: st
    case Con{IrBlock{+id,+ops,TRet{rv}},t} CF{ok,cnt,h1,mb,aba,arms}:
      hh(fid,ar,preds,bmap,t,te(n4(fid,ar,rv,ops,Nil{}),fid,ops,CF{ok,cnt,h1,U32.max(mb,id),aba,arms}))
    case Con{IrBlock{+id,+ops,TJmp{+tgt}},t} CF{ok,cnt,h1,mb,aba,arms}:
      +st0 : CF = CF{Bool.and(ok,U32.is_ne(tgt,0)),cnt,h1,U32.max(mb,id),aba,arms}
      hh(fid,ar,preds,bmap,t,Bool.pick(CF,e8(fid,ops),st0,te(n9(fid,ar,bmap,tgt,ops,Nil{}),fid,ops,st0)))
    case Con{IrBlock{+id,+ops,TBr{_,+tb,+fb}},t} CF{ok,cnt,h1,mb,aba,arms}:
      +st0 : CF = CF{Bool.and(ok,Bool.and(U32.is_ne(tb,0),U32.is_ne(fb,0))),cnt,h1,U32.max(mb,id),aba,arms}
      hh(fid,ar,preds,bmap,t,Bool.pick(CF,e8(fid,ops),st0,zf(fid,preds,bmap,id,tb,fb,my(fid,ar,ops,Nil{}),st0)))
    case Con{IrBlock{+id,+ops,+term},t} CF{ok,cnt,h1,mb,aba,arms}:
      hh(fid,ar,preds,bmap,t,CF{Bool.and(Bool.and(ok,z3(fid,ar,term)),e8(fid,ops)),cnt,h1,U32.max(mb,id),aba,arms})
def aai(f: IrFn) -> IrFn:
  match f:
    case IrFn{+fid,+nm,+ar,+nregs,+esc,+eff,+is_m,+blks}:
      low_if(IrFn,Bool.and(U32.is_ge(fid,3),
        Bool.and(Bool.not(eff),Bool.and(Bool.not(is_m),Bool.and(U32.is_ge(ar,1),U32.is_le(ar,16))))),
        _ => (+bm = opt_index_blks(blks,RVEmpty{}); zn(fid,nm,ar,nregs,esc,eff,is_m,bm,blks,
        hh(fid,ar,bq(blks),bm,blks,CF{True{},0,0,0,UM0{},RVEmpty{}}))),_ => IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks})
def jm(+arm: U32Map,+aaz: U32Map,+bad: U32Map,+aa1: U32Map,+v: U32,st: CA<U32Map,U32>) -> CA<U32Map,U32>:
  match st:
    case CA{+ex,+nr}:
      Bool.pick(CA<U32Map,U32>,Bool.and(U32.is_zero(um_get(ex,v)),Bool.and(U32.is_lt(nr,7500),aam(arm,aaz,bad,aa1,v))),
        CA{um_set(ex,v,U32.add(nr,1)),U32.add(nr,um_get(arm,v))},CA{ex,nr})
def h5(+arm: U32Map,+aaz: U32Map,+bad: U32Map,+aa1: U32Map,ops: List<&2,IrOp>,st: CA<U32Map,U32>) -> CA<U32Map,U32>:
  match ops:
    case Nil{}: st
    case Con{ICtor{d,_,_},t}: h5(arm,aaz,bad,aa1,t,jm(arm,aaz,bad,aa1,d,st))
    case Con{ICopy{d,s},t}: h5(arm,aaz,bad,aa1,t,jm(arm,aaz,bad,aa1,d,jm(arm,aaz,bad,aa1,s,st)))
    case Con{IKeep{d,s},t}: h5(arm,aaz,bad,aa1,t,jm(arm,aaz,bad,aa1,d,jm(arm,aaz,bad,aa1,s,st)))
    case Con{ITake{_,s},t}: h5(arm,aaz,bad,aa1,t,jm(arm,aaz,bad,aa1,s,st))
    case Con{_,t}: h5(arm,aaz,bad,aa1,t,st)
def tw(+arm: U32Map,+aaz: U32Map,+bad: U32Map,+aa1: U32Map,blks: List<&2,IrBlock>,st: CA<U32Map,U32>) -> CA<U32Map,U32>:
  match blks:
    case Nil{}: st
    case Con{IrBlock{_,ops,_},t}: tw(arm,aaz,bad,aa1,t,h5(arm,aaz,bad,aa1,ops,st))
def h6(+arm: U32Map,+aaz: U32Map,+ex: U32Map,ops: List<&2,IrOp>,+acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match ops:
    case Nil{}: b5k_list_rev(IrOp,acc)
    case Con{ICtor{+d,cid,+fs},t}:
      h6(arm,aaz,ex,t,Bool.pick(List<&2,IrOp>,U32.is_ne(um_get(ex,d),0),
        ed(opt_ww_seq(U32.to_nat(um_get(arm,d)),U32.sub(um_get(ex,d),1)),fs,acc),Con{ICtor{d,cid,fs},acc}))
    case Con{ICopy{+d,+s},t}:
      h6(arm,aaz,ex,t,Bool.pick(List<&2,IrOp>,Bool.and(U32.is_ne(um_get(ex,d),0),U32.is_ne(um_get(ex,s),0)),
        ed(opt_ww_seq(U32.to_nat(um_get(arm,d)),U32.sub(um_get(ex,d),1)),
        opt_ww_seq(U32.to_nat(um_get(arm,s)),U32.sub(um_get(ex,s),1)),acc),Con{ICopy{d,s},acc}))
    case Con{IKeep{+d,+s},t}:
      h6(arm,aaz,ex,t,Bool.pick(List<&2,IrOp>,Bool.and(U32.is_ne(um_get(ex,d),0),U32.is_ne(um_get(ex,s),0)),
        jx(opt_ww_seq(U32.to_nat(um_get(arm,d)),U32.sub(um_get(ex,d),1)),
        opt_ww_seq(U32.to_nat(um_get(arm,s)),U32.sub(um_get(ex,s),1)),acc),Con{IKeep{d,s},acc}))
    case Con{ITake{+ds,+s},t}:
      h6(arm,aaz,ex,t,Bool.pick(List<&2,IrOp>,U32.is_ne(um_get(ex,s),0),
        ed(ds,opt_ww_seq(U32.to_nat(um_get(arm,s)),U32.sub(um_get(ex,s),1)),acc),Con{ITake{ds,s},acc}))
    case Con{ISink{+s},t}:
      h6(arm,aaz,ex,t,Bool.pick(List<&2,IrOp>,U32.is_ne(um_get(ex,s),0),
        je(opt_ww_seq(U32.to_nat(um_get(arm,s)),U32.sub(um_get(ex,s),1)),acc),Con{ISink{s},acc}))
    case Con{ITag{+d,+s},t}:
      h6(arm,aaz,ex,t,Con{Bool.pick(IrOp,U32.is_ne(um_get(ex,s),0),IConst{d,U32.sub(um_get(aaz,s),1)},ITag{d,s}),acc})
    case Con{op,t}: h6(arm,aaz,ex,t,Con{op,acc})
def yp(+uses: U32Map,+dv: U32,+a_exp: U32,+i: U32,+v2: U32,+bop: U32,+bl: U32,+aco: U32,+a2: U32,
  +i2: U32,+v3: U32,+acl: Bool,+acg: Bool) -> Bool:
  Bool.and(Bool.and(acg,Bool.and(U32.is_le(bop,1),Bool.or(U32.is_eq(aco,73),U32.is_eq(aco,79)))),
    Bool.and(Bool.and(U32.is_eq(bl,dv),Bool.and(U32.is_eq(v3,v2),Bool.and(U32.is_eq(a2,a_exp),U32.is_eq(i2,i)))),
      Bool.and(U32.is_eq(um_get(uses,dv),1),Bool.and(U32.is_eq(um_get(uses,v2),1),acl))))
def vu(+gcs: U32Map,+lcs: U32Map,+uses: U32Map,+orig: IrOp,+dv: U32,+achk: U32,+a: U32,+i: U32,
  +acl: Bool,rest: List<&2,IrOp>,+acc: List<&2,IrOp>) -> Nat & List<&2,IrOp>:
  match rest:
    case Con{IBin{+v2,+bop,+bl,+cv},Con{IArrOp{Con{+da2,Nil{}},+aco,Con{+a2,Con{+i2,Con{+v3,Nil{}}}}},_}}:
      +acg = Bool.or(U32.is_ne(um_get(lcs,cv),0),U32.is_ne(um_get(gcs,cv),0))
      Bool.pick(Nat & List<&2,IrOp>,yp(uses,dv,achk,i,v2,bop,bl,aco,a2,i2,v3,acl,acg),
        (2n,Con{IArrOp{[da2],U32.add(80,bop),[a,i,cv]},acc}),(0n,Con{orig,acc}))
    case Con{IConst{+c1,+c0},Con{IBin{+v2,+bop,+bl,+cv},
      Con{IArrOp{Con{+da2,Nil{}},+aco,Con{+a2,Con{+i2,Con{+v3,Nil{}}}}},_}}}:
      +acg = Bool.or(U32.is_eq(cv,c1),Bool.or(U32.is_ne(um_get(lcs,cv),0),U32.is_ne(um_get(gcs,cv),0)))
      Bool.pick(Nat & List<&2,IrOp>,yp(uses,dv,achk,i,v2,bop,bl,aco,a2,i2,v3,acl,acg),
        (3n,Con{IArrOp{[da2],U32.add(80,bop),[a,i,cv]},Con{IConst{c1,c0},acc}}),(0n,Con{orig,acc}))
    case _: (0n,Con{orig,acc})
def p9(op: IrOp,+lcs: U32Map) -> U32Map:
  match op:
    case IConst{d,_}: um_set(lcs,d,1)
    case o: c9(o,lcs)
def gy(ops: List<&2,IrOp>,skip: Nat,+gcs: U32Map,+uses: U32Map,+lcs: U32Map,acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match ops skip:
    case Nil{} _: b5k_list_rev(IrOp,acc)
    case Con{op,t} 1n+p: gy(t,p,gcs,uses,p9(op,lcs),acc)
    case Con{IArrOp{Con{+dv,Nil{}},78,Con{+a,Con{+i,Nil{}}}},+rest} 0n:
      wu(Nat,List<&2,IrOp>,List<&2,IrOp>,vu(gcs,lcs,uses,IArrOp{[dv],78,[a,i]},dv,a,a,i,True{},rest,acc),
        sk => a1 => gy(rest,sk,gcs,uses,um_set(lcs,dv,0),a1))
    case Con{IArrOp{Con{+da,Con{+dv,Nil{}}},72,Con{+a,Con{+i,Nil{}}}},+rest} 0n:
      wu(Nat,List<&2,IrOp>,List<&2,IrOp>,
        vu(gcs,lcs,uses,IArrOp{[da,dv],72,[a,i]},dv,da,a,i,U32.is_eq(um_get(uses,da),1),rest,acc),
        sk => a1 => gy(rest,sk,gcs,uses,um_set(um_set(lcs,da,0),dv,0),a1))
    case Con{+op,t} 0n: gy(t,0n,gcs,uses,p9(op,lcs),Con{op,acc})
def ih(+no_arr: Bool,+cs: U32Map,+uses: U32Map,+id: U32,ops: List<&2,IrOp>,+cm: U32Map,
  +term: IrTerm,+acc: List<&2,IrOp>) -> IrBlock:
  match ops:
    case Nil{}: IrBlock{id,b5k_list_rev(IrOp,acc),qt(cm,term)}
    case Con{IArrOp{Con{+da,Nil{}},+aop,Con{+a0,+ra0}},+t}:
      +a = bg(cm,a0)
      +is_w = Bool.or(U32.is_eq(aop,73),Bool.and(U32.is_ge(aop,79),U32.is_le(aop,81)))
      +lu = eg(t,eo(term,UM0{}))
      +ok = Bool.and(Bool.and(is_w,U32.is_ne(da,a)),Bool.and(U32.is_zero(um_get(lu,a0)),
        Bool.and(U32.is_zero(um_get(lu,a)),
          Bool.and(U32.is_eq(um_get(lu,da),um_get(uses,da)),U32.is_zero(um_get(hv(t,UM0{}),da))))))
      ih(no_arr,cs,uses,id,t,Bool.pick(U32Map,ok,um_set(cm,da,U32.add(a,1)),cm),term,
        Con{IArrOp{[Bool.pick(U32,ok,a,da)],aop,Con{a,e9(DJ{cm},ra0)}},acc})
    case Con{IBin{+da,+bop,+l0,+r0},+t}:
      +l = bg(cm,l0)
      +r = bg(cm,r0)
      +is_b = Bool.and(no_arr,Bool.and(Bool.and(U32.is_ne(l,0),U32.is_zero(um_get(cs,l))),
        Bool.or(U32.is_le(bop,2),Bool.or(U32.is_eq(bop,15),Bool.and(U32.is_ge(bop,5),U32.is_le(bop,7))))))
      +lu = eg(t,eo(term,UM0{}))
      +td = hv(t,UM0{})
      +l_dead = Bool.and(U32.is_zero(um_get(lu,l0)),U32.is_zero(um_get(lu,l)))
      +ok_out = Bool.or(U32.is_eq(jg(term),3),U32.is_eq(um_get(td,l),1))
      +ok = Bool.and(Bool.and(is_b,Bool.and(U32.is_ne(da,l),U32.is_ne(l,r))),Bool.and(l_dead,
        Bool.and(ok_out,Bool.and(U32.is_eq(um_get(lu,da),um_get(uses,da)),U32.is_zero(um_get(td,da))))))
      ih(no_arr,cs,uses,id,t,Bool.pick(U32Map,ok,um_set(cm,da,U32.add(l,1)),cm),term,
        Con{IBin{Bool.pick(U32,ok,l,da),bop,l,r},acc})
    case Con{op,t}: ih(no_arr,cs,uses,id,t,cm,term,Con{nx(False{},DJ{cm},op),acc})
type BY is Data:
  FC{}
  FU{a0: U32,vc: U32,c: U32,vv: U32}
def qc(+cm: U32Map,ops: List<&2,IrOp>) -> BY:
  match ops:
    case Nil{}: FC{}
    case Con{IArrOp{Con{+a0,Nil{}},71,Con{+vc,Con{+vv,Nil{}}}},t}:
      +cv = um_get(cm,vc)
      +c = U32.sub(cv,1)
      Bool.pick(BY,Bool.and(U32.is_ne(cv,0),Bool.and(U32.is_ge(c,1),U32.is_le(c,9))),FU{a0,vc,c,vv},qc(cm,t))
    case Con{_,t}: qc(cm,t)
def d8(+a0: U32,+al: U32Map,+c: U32,+nw: U32,ops: List<&2,IrOp>,+acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match ops:
    case Nil{}: b5k_list_rev(IrOp,acc)
    case Con{IArrOp{Con{+d,Nil{}},71,Con{+vc,Con{+vv,Nil{}}}},+t}:
      d8(a0,al,c,nw,t,Bool.pick(List<&2,IrOp>,U32.is_eq(d,a0),
        Con{IArrOp{Nil{},U32.add(1000,c),[a0,vv]},Con{IAlloca{a0,nw},acc}},Con{IArrOp{[d],71,[vc,vv]},acc}))
    case Con{IArrOp{Con{+da,Con{+dv,Nil{}}},72,Con{+a,Con{+i,Nil{}}}},+t}:
      d8(a0,al,c,nw,t,Bool.pick(List<&2,IrOp>,U32.is_ne(um_get(al,a),0),Con{IArrOp{[dv],U32.add(1100,c),[a0,i]},acc},
        Con{IArrOp{[da,dv],72,[a,i]},acc}))
    case Con{IArrOp{Con{+dv,Nil{}},78,Con{+a,Con{+i,Nil{}}}},+t}:
      d8(a0,al,c,nw,t,Bool.pick(List<&2,IrOp>,U32.is_ne(um_get(al,a),0),Con{IArrOp{[dv],U32.add(1100,c),[a0,i]},acc},
        Con{IArrOp{[dv],78,[a,i]},acc}))
    case Con{IArrOp{Con{+da,Nil{}},+aop,Con{+a,Con{+i,Con{+v,Nil{}}}}},+t}:
      d8(a0,al,c,nw,t,Bool.pick(List<&2,IrOp>,
        Bool.and(U32.is_ne(um_get(al,a),0),Bool.or(U32.is_eq(aop,73),U32.is_eq(aop,79))),
        Con{IArrOp{Nil{},U32.add(1200,c),[a0,i,v]},acc},Con{IArrOp{[da],aop,[a,i,v]},acc}))
    case Con{IArrOp{Con{+da,Con{+dold,Nil{}}},74,Con{+a,Con{+i,Con{+v,Nil{}}}}},+t}:
      d8(a0,al,c,nw,t,Bool.pick(List<&2,IrOp>,U32.is_ne(um_get(al,a),0),
        Con{IArrOp{Nil{},U32.add(1200,c),[a0,i,v]},Con{IArrOp{[dold],U32.add(1100,c),[a0,i]},acc}},
        Con{IArrOp{[da,dold],74,[a,i,v]},acc}))
    case Con{ICopy{+d,+s},t}:
      d8(a0,al,c,nw,t,Bool.pick(List<&2,IrOp>,U32.is_ne(um_get(al,s),0),acc,Con{ICopy{d,s},acc}))
    case Con{ISink{+s},t}: d8(a0,al,c,nw,t,Bool.pick(List<&2,IrOp>,U32.is_ne(um_get(al,s),0),acc,Con{ISink{s},acc}))
    case Con{op,t}: d8(a0,al,c,nw,t,Con{op,acc})
def w9(k: B7,b: IrBlock) -> IrBlock:
  match k b:
    case FT{sm,sc} IrBlock{id,ops,term}: IrBlock{id,c7(sm,sc,ops,UM0{},Nil{}),term}
    case DL{} IrBlock{id,ops,term}: IrBlock{id,hq(ops,UM0{},Nil{}),term}
    case EX{aaw,uses,ar} IrBlock{id,ops,term}: vj(id,term,iu(aaw,uses,ar,ops,RVEmpty{},CJ{Nil{},UM0{}}))
    case G1{aaw,ar,gcm} IrBlock{id,+ops,term}:
      cq(List<&2,IrOp>,U32Map,CA<RaVec<A2>,U32>,IrBlock,
        e6(aaw,ar,ops,DB{gcm,ej(ER{},ops,UM0{}),RVEmpty{},RVEmpty{},0,Nil{}}),
        abq => cm2 => _ => IrBlock{id,abq,qt(cm2,term)})
    case G0{uses} IrBlock{id,ops,term}:
      IrBlock{id,b5k_list_rev(IrOp,opt_foldl(~IrOp,~U32Map,~List<&2,IrOp>,~(u => +op => +a => (+pd = lj(op);
        Bool.pick(List<&2,IrOp>,Bool.and(U32.is_ne(pd,0),U32.is_zero(um_get(u,U32.sub(pd,1)))),a,
          Con{op,a}))),uses,ops,Nil{})),term}
    case FK{+aa6,orig} IrBlock{id,ops,TTailCall{+cfid,+args}}:
      IrBlock{id,ops,TTailCall{cfid,Bool.pick(List<&2,U32>,U32.is_eq(cfid,aa6),
        bj(U32,List<&2,U32>,List<&2,U32>,opt_foldl(~U32,~U32Map,~CA<U32,List<&2,U32>>,
          ~(o => +a => s => bj(U32,List<&2,U32>,CA<U32,List<&2,U32>>,s,+ix => ac =>
            CA{U32.add(ix,1),Con{Bool.pick(U32,U32.is_eq(um_get(o,a),U32.add(ix,1)),ix,a),ac}})),
          orig,args,CA{0,Nil{}}),_ => ac => b5k_list_rev(U32,ac)),args)}}
    case FK{aa6,_} IrBlock{id,ops,TRet{rv}}: y4(id,aa6,b5k_list_rev(IrOp,ops),rv)
    case FK{_,_} other: other
    case GD{em} IrBlock{+id,ops,TJmp{+tgt}}:
      IrBlock{id,ops,low_if(IrTerm,Bool.and(U32.is_ne(tgt,id),U32.is_lt(tgt,1024)),
        _ => opt_maybe(IrTerm,IrTerm,ra_vec_get(Maybe<&2,IrTerm>,5n,None{},tgt,em),_ => TJmp{tgt},t2 => t2),
        _ => TJmp{tgt})}
    case GD{_} other: other
    case FP{+ar,+e} IrBlock{id,ops,term}: IrBlock{id,opt_map_ops_rm(True{},FN{ar,e},ops),wy(FN{ar,e},term)}
    case EH{rep} IrBlock{+id,ops,term}: opt_maybe(IrBlock,IrBlock,ak(rep,id),_ => IrBlock{id,ops,term},nb => nb)
    case ES{abb} IrBlock{+id,ops,term}: IrBlock{id,b5k_list_app(IrOp,c8(List<&2,IrOp>,Nil{},id,abb),ops),term}
    case GQ{orig,tcm,cpm,blks,aaw,uses,ar,fm} IrBlock{+id,ops,term}:
      IrBlock{id,zk(orig,tcm,cpm,blks,c8(AU,EA{},id,fm),aaw,uses,ar,ops),term}
    case EV{+aaw,+ar,gh,gv,fm,+jtm} IrBlock{+id,+ops,TBr{+c,tb,fb}}:
      +inf = c8(AY,D0{},id,fm)
      +sc = ey(c,ops,CS{gh,gv,False{},0,0,0})
      IrBlock{id,ops,TBr{c,hy(8n,jtm,inf,hy(8n,jtm,q4(True{},aaw,ar,sc),tb)),
        hy(8n,jtm,inf,hy(8n,jtm,q4(False{},aaw,ar,sc),fb))}}
    case EV{_,_,_,_,fm,+jtm} IrBlock{+id,ops,TJmp{+tgt}}:
      IrBlock{id,ops,TJmp{Bool.pick(U32,rk(c8(A3,DQ{},tgt,jtm),jtm),tgt,hy(8n,jtm,c8(AY,D0{},id,fm),tgt))}}
    case EV{_,_,_,_,_,_} other: other
    case EP{ab6,hits} IrBlock{+id,ops,term}:
      Bool.pick(IrBlock,U32.is_ne(um_get(hits,id),0),IrBlock{id,Nil{},TRet{ab6}},IrBlock{id,ops,term})
    case FB{fid,+ar,+pn,+eb,+dp1,abg,gh,gv,fm,bfm} IrBlock{+id,+ops,TTailCall{+cfid,+args}}:
      +go0 = Bool.and(U32.is_eq(cfid,fid),Bool.and(U32.is_eq(b5k_u32_list_len(args),ar),U32.is_ne(id,eb)))
      low_if(IrBlock,go0,_ => f7(IrBlock,fq(ops,CC{gh,gv}),lh => lv => (+lh1 = lh; +lv1 = lv;
            +hit_abs = Bool.and(dq(DU{},ops),uu(pn,abg,ej(EG{},ops,UM0{}),c8(AU,EA{},id,fm),
                c8(List<&2,AP>,Nil{},id,bfm),lh1,lv1,args,0));
            +adp = Bool.pick(U32,U32.is_ne(dp1,0),low_nth(U32,U32.to_nat(U32.sub(dp1,1)),4294967295,args),4294967295);
            +hit_done = Bool.and(U32.is_ne(dp1,0),Bool.and(U32.is_eq(um_get(lh1,adp),1),
              Bool.and(U32.is_eq(um_get(lv1,adp),1),bj(U32,Bool,Bool,opt_foldl2(~U32,~U32,~U32,
                ~CA<U32,Bool>,~(p => r => +a => s => bj(U32,Bool,CA<U32,Bool>,s,+ix => ok =>
                  CA{U32.add(ix,1),Bool.and(ok,Bool.or(U32.is_eq(ix,p),Bool.or(U32.is_eq(a,ix),
                    U32.is_ge(a,r))))})),pn,ar,args,CA{0,True{}}),_ => ok => ok))));
            Bool.pick(IrBlock,hit_abs,IrBlock{id,ops,TJmp{eb}},Bool.pick(IrBlock,hit_done,
              IrBlock{id,b5k_list_app(IrOp,ops,b5k_list_rev(IrOp,bj(U32,List<&2,IrOp>,List<&2,IrOp>,
                opt_foldl(~U32,~U32,~CA<U32,List<&2,IrOp>>,~(p => +a => s => bj(U32,List<&2,IrOp>,
                  CA<U32,List<&2,IrOp>>,s,+ix => +ac => CA{U32.add(ix,1),
                  Bool.pick(List<&2,IrOp>,Bool.and(U32.is_ne(ix,p),U32.is_ne(a,ix)),Con{ICopy{ix,a},ac},ac)})),
                pn,args,CA{0,Nil{}}),_ => ac => ac))),TJmp{eb}},IrBlock{id,ops,TTailCall{cfid,args}})))),
        _ => IrBlock{id,ops,TTailCall{cfid,args}})
    case FB{_,_,_,_,_,_,_,_,_,_} other: other
    case FO{cf,cn,aaw,uses,ar} IrBlock{id,ops,term}: vj(id,term,i7(cf,cn,aaw,uses,ar,ops,RVEmpty{},CJ{Nil{},UM0{}}))
    case GH{arm,aaz,ex} IrBlock{id,ops,term}: IrBlock{id,h6(arm,aaz,ex,ops,Nil{}),term}
    case GY{+no_arr,cs,gcs,+uses} IrBlock{+id,ops,+term}:
      +ops1 = gy(ops,0n,gcs,uses,UM0{},Nil{})
      +tt = jg(term)
      +do_inpl = Bool.or(Bool.or(U32.is_eq(tt,2),Bool.or(U32.is_eq(tt,3),U32.is_eq(tt,5))),
        Bool.and(no_arr,U32.is_eq(tt,1)))
      +is_b = Bool.and(no_arr,Bool.or(U32.is_eq(tt,3),U32.is_eq(tt,1)))
      Bool.pick(IrBlock,do_inpl,ih(is_b,cs,uses,id,ops1,UM0{},term,Nil{}),IrBlock{id,ops1,term})
    case GN{a0,al,c,nw} IrBlock{id,ops,term}: IrBlock{id,d8(a0,al,c,nw,ops,Nil{}),term}
def aq(+k: B7,blks: List<&2,IrBlock>) -> List<&2,IrBlock>:
  opt_mapl(~IrBlock,~B7,~IrBlock,~(e => b => w9(e,b)),k,blks)
def j5(+blks: List<&2,IrBlock>) -> List<&2,IrBlock>: aq(G0{dd(blks,UM0{})},blks)
def i9(do_merge: Bool,f: IrFn) -> IrFn:
  match do_merge f:
    case True{} IrFn{+fid,nm,+ar,nregs,esc,eff,is_m,blks}:
      +b0 = qr(5n,d4(blks))
      +em0 = ee(~RaVec<Maybe<&2,IrTerm>>,~(+id => ops => +tm => acc => opt_rv_put(Maybe<&2,IrTerm>,
        Bool.and(U32.is_lt(id,1024),Bool.and(U32.is_zero(b5k_list_len(IrOp,ops)),U32.is_le(jg(tm),3))),
        5n,id,Some{tm},acc)),b0,RVEmpty{})
      +b1 = d4(aq(GD{em0},b0))
      +aaw = ay(b1,UM0{})
      +b1b = aq(FK{fid,pw(aaw,ar,b1,d9(U32.to_nat(ar),0,UM0{}))},b1)
      gcm = gx(GM{aaw,az(GI{},b1b,UM0{}),ar},2n,b1b,UM0{})
      b2 = qh(aaw,ar,gcm,bq(b1b),kz(b1b,UM0{}),b1b,RVEmpty{})
      IrFn{fid,nm,ar,nregs,esc,eff,is_m,j5(j5(b2))}
    case False{} IrFn{fid,nm,+ar,nregs,esc,eff,is_m,blks}:
      +b1 = d4(blks)
      IrFn{fid,nm,ar,nregs,esc,eff,is_m,j5(aq(G1{ay(b1,UM0{}),ar,UM0{}},b1))}
def uj(r: CE) -> List<&2,IrBlock>:
  CE{rev,abb} = r
  aq(ES{abb},b5k_list_rev(IrBlock,rev))
def uq(+ar: U32,+blks: List<&2,IrBlock>) -> List<&2,IrBlock>:
  +aaw = ay(blks,UM0{})
  f7(List<&2,IrBlock>,gl(aaw,ar,blks,CC{UM0{},UM0{}}),+gh => +gv => d4(aq(EV{aaw,ar,gh,gv,
      io(aaw,ar,bq(blks),blks,RVEmpty{}),opt_foldl3(~IrBlock,~U32Map,~U32Map,~U32Map,~RaVec<A3>,
        ~(u => h => v => b => acc => opt_un_blk(RaVec<A3>,b,
          +i => ops => tm => opt_rv_put(A3,U32.is_lt(i,1024),5n,i,x9(u,h,v,ops,tm),acc))),
        dd(blks,UM0{}),gh,gv,blks,RVEmpty{})},blks)))
def lw(+v: U32,+gh: U32Map,+gv: U32Map,ops: List<&2,IrOp>,+lz: U32Map,+st: U32) -> Bool:
  match ops:
    case Nil{}: U32.is_eq(st,1)
    case Con{IConst{+d,+val},t}:
      +iz = U32.is_zero(val)
      lw(v,gh,gv,t,um_set(lz,d,Bool.to_u32(iz)),Bool.pick(U32,U32.is_eq(d,v),Bool.pick(U32,iz,1,2),st))
    case Con{ICopy{+d,+s},t}:
      +iz = Bool.or(U32.is_ne(um_get(lz,s),0),Bool.and(U32.is_eq(um_get(gh,s),1),U32.is_zero(um_get(gv,s))))
      lw(v,gh,gv,t,um_set(lz,d,Bool.to_u32(iz)),Bool.pick(U32,U32.is_eq(d,v),Bool.pick(U32,iz,1,2),st))
    case Con{+op,t}:
      +dm = g7(op,UM0{})
      lw(v,gh,gv,t,c9(op,lz),Bool.pick(U32,U32.is_ne(um_get(dm,v),0),2,st))
def qa(+tgt: U32,term: IrTerm) -> Bool:
  match term:
    case TJmp{b}: U32.is_eq(b,tgt)
    case TBr{_,tb,fb}: Bool.or(U32.is_eq(tb,tgt),U32.is_eq(fb,tgt))
    case TSwitch{_,arms,db}:
      Bool.or(U32.is_eq(db,tgt),
        Bool.not(opt_alll(~IrSwitchArm,~U32,~(tg => a => opt_un_arm(Bool,a,_ => b => U32.is_ne(b,tg))),tgt,arms)))
    case _: False{}
def kt(+hdr: U32,+v: U32,+gh: U32Map,+gv: U32Map,blks: List<&2,IrBlock>,+cnt: U32) -> Bool:
  match blks:
    case Nil{}: U32.is_ge(cnt,1)
    case Con{IrBlock{_,+ops,term},+t}:
      low_if(Bool,qa(hdr,term),_ => Bool.and(lw(v,gh,gv,ops,UM0{},0),kt(hdr,v,gh,gv,t,U32.add(cnt,1))),
        _ => kt(hdr,v,gh,gv,t,cnt))
def m9(+ar: U32,+preds: U32Map,+gh: U32Map,+gv: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,
  +acm: List<&2,IrBlock>,blks: List<&2,IrBlock>,+chg: Bool,acc: List<&2,IrBlock>) -> CA<List<&2,IrBlock>,Bool>:
  match blks:
    case Nil{}: CA{b5k_list_rev(IrBlock,acc),chg}
    case Con{IrBlock{+id,+ops,TBr{+v,+tb,+fb}},t}:
      +cand = Bool.and(U32.is_ne(id,0),Bool.and(U32.is_ge(v,ar),
          Bool.and(U32.is_eq(um_get(preds,id),1),U32.is_zero(um_get(hv(ops,UM0{}),v)))))
      +hdr = Bool.pick(U32,cand,opt_fold_blks(~U32,~U32,~(nz => +bi => _ => tm => +ac =>
        Bool.pick(U32,Bool.and(U32.is_zero(ac),Bool.and(U32.is_ne(bi,0),qa(nz,tm))),bi,ac)),id,acm,0),0)
      +nd = opt_maybe(IrBlock,Bool,ak(bmap,hdr),_ => False{},
        b => opt_un_blk(Bool,b,_ => bops => _ => U32.is_zero(um_get(hv(bops,UM0{}),v))))
      +ok = Bool.and(U32.is_ne(hdr,0),Bool.and(U32.is_ne(hdr,id),Bool.and(nd,kt(hdr,v,gh,gv,acm,0))))
      m9(ar,preds,gh,gv,bmap,acm,t,Bool.or(chg,ok),Con{IrBlock{id,ops,Bool.pick(IrTerm,ok,TJmp{fb},TBr{v,tb,fb})},acc})
    case Con{b,t}: m9(ar,preds,gh,gv,bmap,acm,t,chg,Con{b,acc})
def zj(ok: Bool,ab8: Bool,+fid: U32,nm: String,+ar: U32,nregs: U32,esc: Bool,eff: Bool,is_m: Bool,
  +pn: U32,+eb: U32,+nzb: U32,+ab6: U32,+aaw: U32Map,+bmap: RaVec<Maybe<&2,IrBlock>>,+blks: List<&2,IrBlock>,
  gc: CC) -> IrFn:
  match ok ab8 gc:
    case True{} _ CC{gh,gv}:
      IrFn{fid,nm,ar,nregs,esc,eff,is_m,aq(EP{ab6,kq(fid,ar,pn,ab6,bq(blks),bmap,
        ju(aaw,ar,gh,gv,blks,CB{UM0{},UM0{},UM0{}}),blks,UM0{})},blks)}
    case False{} True{} CC{+gh,+gv}:
      +preds = bq(blks)
      +dp1 = zd(ar,pn,eb,ak(bmap,eb),gh,gv,bmap,ak(bmap,nzb))
      cq(U32Map,U32Map,U32Map,IrFn,ju(aaw,ar,gh,gv,blks,CB{UM0{},UM0{},UM0{}}),
        abg => _ => _ => IrFn{fid,nm,ar,nregs,esc,eff,is_m,aq(FB{fid,ar,pn,eb,dp1,abg,gh,gv,
        f4(az(E9{aaw,ar},blks,UM0{}),gh,gv,preds,blks,RVEmpty{}),
        gu(ar,gh,gv,preds,blks,gu(ar,gh,gv,preds,blks,RVEmpty{}))},blks)})
    case _ _ _: IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks}
def rq(f: IrFn) -> IrFn:
  match f:
    case IrFn{fid,nm,+ar,nregs,esc,+eff,is_m,Con{IrBlock{0,+ops0,TBr{+c0,+tb,+fb}},rest}}:
      +blks : List<&2,IrBlock> = Con{IrBlock{0,ops0,TBr{c0,tb,fb}},rest}
      +zp = opt_esc_b0_pn(c0,ar,ops0,UM0{})
      +pn = Bool.pick(U32,U32.is_lt(c0,ar),c0,U32.sub(zp,1))
      +eb = Bool.pick(U32,U32.is_lt(c0,ar),fb,tb)
      +nzb = Bool.pick(U32,U32.is_lt(c0,ar),tb,fb)
      +bmap = opt_index_blks(blks,RVEmpty{})
      +ebm = Bool.pick(Maybe<&2,IrBlock>,Bool.or(U32.is_lt(c0,ar),U32.is_ne(zp,0)),ak(bmap,eb),None{})
      +pr1 = opt_esc_ret_param(ebm,ar)
      +aaw = ay(blks,UM0{})
      +clean = ku(aaw,U32.to_nat(ar),0)
      +pure_b = hj(~U32,~(_ => _ => ops => tm => Bool.and(U32.is_ne(jg(tm),5),dq(DA{},ops))),0,blks)
      +ok = Bool.and(U32.is_ne(pr1,0),Bool.and(U32.is_ne(U32.sub(pr1,1),pn),Bool.and(pure_b,clean)))
      +ab8 = Bool.and(Bool.not(ok),Bool.and(Bool.not(eff),Bool.and(clean,y7(ebm,pn))))
      zj(ok,ab8,fid,nm,ar,nregs,esc,eff,is_m,pn,eb,nzb,U32.sub(pr1,1),aaw,bmap,blks,
        low_if(CC,Bool.or(ok,ab8),_ => gl(aaw,ar,blks,CC{UM0{},UM0{}}),_ => CC{UM0{},UM0{}}))
    case other: other
def z6(cand: BY,fid: U32,nm: String,+ar: U32,nregs: U32,esc: Bool,eff: Bool,is_m: Bool,
  +blks: List<&2,IrBlock>,+sc: U32Map) -> IrFn:
  match cand:
    case FC{}: IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks}
    case FU{+a0,_,+c,vv}:
      +al = gx(EJ{},6n,blks,um_set(UM0{},a0,1))
      +vv_ok = Bool.or(U32.is_eq(um_get(sc,vv),1),Bool.not(dz(FD{az(FA{al},blks,UM0{})},blks)))
      +ok = Bool.and(vv_ok,Bool.and(U32.is_zero(um_get(jh(FM{al},opt_ww_seq(U32.to_nat(ar),0),UM0{}),0)),
        Bool.and(hj(~U32Map,~(a => _ => _ => tm => opt_alll(~U32,~U32Map,
          ~(m => r => U32.is_zero(um_get(m,r))),a,opt_term_uses_list(tm))),al,blks),dz(F7{a0,al,sc},blks))))
      IrFn{fid,nm,ar,nregs,esc,eff,is_m,
        Bool.pick(List<&2,IrBlock>,ok,aq(GN{a0,al,c,U32.shln(1,U32.to_nat(c))},blks),blks)}
def aau(+aay: U32Map,+psc: U32Map,f: IrFn) -> IrFn:
  match f:
    case IrFn{+fid,nm,+ar,+nregs,esc,+eff,+is_m,Con{IrBlock{0,+ops0,+t0},+rest}}:
      +blks : List<&2,IrBlock> = Con{IrBlock{0,ops0,t0},rest}
      +can = Bool.and(U32.is_ge(fid,3),Bool.and(Bool.not(eff),
          Bool.and(Bool.not(is_m),Bool.and(U32.is_lt(nregs,2048),dz(EU{},blks)))))
      +sc = Bool.pick(U32Map,can,f8(True{},aay,psc,fid,ar,blks),UM0{})
      z6(Bool.pick(BY,can,qc(ej(FH{},ops0,UM0{}),ops0),FC{}),fid,nm,ar,nregs,esc,eff,is_m,blks,sc)
    case other: other
type BK is Data:
  D1{}
  DS{idx: U32,kv: U32,is_ne: Bool,tb: U32,fb: U32,pre: List<&2,IrOp>}
type A4 is Data:
  DG{}
  CV{is_ret: Bool,dst: U32,join: U32,val: U32}
type BU is Data:
  DO{}
  EE{is_ret: Bool,dst: U32,join: U32,def_val: U32,vals: List<&2,U32>}
def qp(+cop: U32,+a: U32,+b: U32,+ha: Bool,+va: U32,+hb: Bool,+vb: U32,+tb: U32,+fb: U32,+pre: List<&2,IrOp>) -> BK:
  +ne = U32.is_eq(cop,1)
  Bool.pick(BK,Bool.and(U32.is_le(cop,1),Bool.and(hb,Bool.not(ha))),DS{a,vb,ne,tb,fb,pre},
    Bool.pick(BK,Bool.and(U32.is_le(cop,1),Bool.and(ha,Bool.not(hb))),DS{b,va,ne,tb,fb,pre},D1{}))
def w5(+aa9: Bool,+gh: U32Map,+gv: U32Map,rev: List<&2,IrOp>,+c: U32,+tb: U32,+fb: U32) -> BK:
  match rev:
    case Con{ICmp{+cr,+cop,+a,+b},Con{IConst{+kr,+kv},+rest}}:
      +ok = Bool.and(U32.is_eq(cr,c),Bool.or(aa9,ez(rest)))
      +ha = Bool.or(U32.is_eq(a,kr),U32.is_ne(um_get(gh,a),0))
      +va = Bool.pick(U32,U32.is_eq(a,kr),kv,um_get(gv,a))
      +hb = Bool.or(U32.is_eq(b,kr),U32.is_ne(um_get(gh,b),0))
      +vb = Bool.pick(U32,U32.is_eq(b,kr),kv,um_get(gv,b))
      Bool.pick(BK,ok,qp(cop,a,b,ha,va,hb,vb,tb,fb,
          Bool.pick(List<&2,IrOp>,aa9,b5k_list_rev(IrOp,Con{IConst{kr,kv},rest}),Nil{})),D1{})
    case Con{ICmp{+cr,+cop,+a,+b},+rest}:
      +ok = Bool.and(U32.is_eq(cr,c),Bool.or(aa9,ez(rest)))
      Bool.pick(BK,ok,qp(cop,a,b,U32.is_ne(um_get(gh,a),0),um_get(gv,a),U32.is_ne(um_get(gh,b),0),
        um_get(gv,b),tb,fb,Bool.pick(List<&2,IrOp>,aa9,b5k_list_rev(IrOp,rest),Nil{})),D1{})
    case +rest:
      Bool.pick(BK,Bool.or(aa9,ez(rest)),
        DS{c,0,True{},tb,fb,Bool.pick(List<&2,IrOp>,aa9,b5k_list_rev(IrOp,rest),Nil{})},D1{})
def po(aa9: Bool,+gh: U32Map,+gv: U32Map,ops: List<&2,IrOp>,term: IrTerm) -> BK:
  match term:
    case TBr{c,tb,fb}: w5(aa9,gh,gv,b5k_list_rev(IrOp,ops),c,tb,fb)
    case _: D1{}
def fg(+gh: U32Map,+gv: U32Map,ops: List<&2,IrOp>,term: IrTerm) -> A4:
  match ops term:
    case Nil{} TRet{+r}: Bool.pick(A4,U32.is_ne(um_get(gh,r),0),CV{True{},0,0,um_get(gv,r)},DG{})
    case Con{IConst{+d,+v},Nil{}} TRet{+r}:
      Bool.pick(A4,U32.is_eq(d,r),CV{True{},0,0,v},
        Bool.pick(A4,U32.is_ne(um_get(gh,r),0),CV{True{},0,0,um_get(gv,r)},DG{}))
    case Con{ICopy{+d,+s},Nil{}} TRet{+r}:
      Bool.pick(A4,Bool.and(U32.is_eq(d,r),U32.is_ne(um_get(gh,s),0)),CV{True{},0,0,um_get(gv,s)},DG{})
    case Con{IConst{+d1,+v},Con{ICopy{+d2,+s},Nil{}}} TRet{+r}:
      Bool.pick(A4,Bool.and(U32.is_eq(d1,s),U32.is_eq(d2,r)),CV{True{},0,0,v},DG{})
    case Con{IConst{+d,+v},Nil{}} TJmp{j}: CV{False{},d,j,v}
    case Con{ICopy{+d,+s},Nil{}} TJmp{j}: Bool.pick(A4,U32.is_ne(um_get(gh,s),0),CV{False{},d,j,um_get(gv,s)},DG{})
    case Con{IConst{+d1,+v},Con{ICopy{+d2,+s},Nil{}}} TJmp{j}: Bool.pick(A4,U32.is_eq(d1,s),CV{False{},d2,j,v},DG{})
    case Con{IBin{_,1,_,_},rest} tm: fg(gh,gv,rest,tm)
    case Con{IBin{_,15,_,_},rest} tm: fg(gh,gv,rest,tm)
    case _ _: DG{}
def qf(+gh: U32Map,+gv: U32Map,mb: Maybe<&2,IrBlock>) -> A4:
  match mb:
    case Some{IrBlock{_,ops,term}}: fg(gh,gv,ops,term)
    case None{}: DG{}
def lk(+k: U32,+is_ret: Bool,+dst: U32,+join: U32,a: A4,acc: List<&2,U32>) -> BU:
  match is_ret a:
    case True{} CV{True{},_,_,dv}: Bool.pick(BU,U32.is_ge(k,4),EE{True{},0,0,dv,b5k_list_rev(U32,acc)},DO{})
    case False{} CV{False{},d,j,dv}:
      Bool.pick(BU,Bool.and(U32.is_ge(k,4),Bool.and(U32.is_eq(d,dst),U32.is_eq(j,join))),
        EE{False{},dst,join,dv,b5k_list_rev(U32,acc)},DO{})
    case _ _: DO{}
type BO is Data:
  D5{ac7: U32,val: U32}
  DE{w: BU}
def xq(+is_ret: Bool,+dst: U32,+join: U32,+ne_blk: U32,a: A4) -> BO:
  match is_ret a:
    case True{} CV{True{},_,_,v}: D5{ne_blk,v}
    case False{} CV{False{},d,j,v}: Bool.pick(BO,Bool.and(U32.is_eq(d,dst),U32.is_eq(j,join)),D5{ne_blk,v},DE{DO{}})
    case _ _: DE{DO{}}
type CZ is Data:
  CZ{bmap: RaVec<Maybe<&2,IrBlock>>,preds: U32Map,gh: U32Map,gv: U32Map}
def wm(+ev: CZ,+idx: U32,+k: U32,+is_ret: Bool,+dst: U32,+join: U32,+ops: List<&2,IrOp>,
  +term: IrTerm,t: BK,+acc: List<&2,U32>) -> BO:
  CZ{+bmap,_,+gh,+gv} = ev
  match t:
    case DS{tv,tk,+is_ne,+tb,+fb,_}:
      +ok = Bool.and(U32.is_eq(tv,idx),U32.is_eq(tk,k))
      +eq_b = Bool.pick(U32,is_ne,fb,tb)
      +ac7 = Bool.pick(U32,is_ne,tb,fb)
      Bool.pick(BO,ok,xq(is_ret,dst,join,ac7,qf(gh,gv,ak(bmap,eq_b))),DE{lk(k,is_ret,dst,join,fg(gh,gv,ops,term),acc)})
    case D1{}: DE{lk(k,is_ret,dst,join,fg(gh,gv,ops,term),acc)}
def xc(+ev: CZ,+idx: U32,+k: U32,+is_ret: Bool,+dst: U32,+join: U32,+bid: U32,
  mb: Maybe<&2,IrBlock>,+acc: List<&2,U32>) -> BO:
  CZ{_,+preds,+gh,+gv} = ev
  match mb:
    case Some{IrBlock{_,+ops,+term}}:
      Bool.pick(BO,U32.is_eq(um_get(preds,bid),1),wm(ev,idx,k,is_ret,dst,join,ops,term,po(False{},gh,gv,ops,term),acc),
        DE{lk(k,is_ret,dst,join,fg(gh,gv,ops,term),acc)})
    case None{}: DE{DO{}}
def v9(fuel: Nat,ev: CZ,+idx: U32,+k: U32,+is_ret: Bool,+dst: U32,+join: U32,st: BO,+acc: List<&2,U32>) -> BU:
  match fuel ev st:
    case 0n _ _: DO{}
    case _ _ DE{w}: w
    case 1n+p CZ{+bmap,+preds,+gh,+gv} D5{+bid,+v}:
      +ev1 : CZ = CZ{bmap,preds,gh,gv}
      v9(p,ev1,idx,U32.add(k,1),is_ret,dst,join,xc(ev1,idx,U32.add(k,1),is_ret,dst,join,bid,ak(bmap,bid),Con{v,acc}),
        Con{v,acc})
def yz(w: BU,id: U32,+idx: U32,ops: List<&2,IrOp>,term: IrTerm,pre: List<&2,IrOp>,+nr: U32) -> CB<IrBlock,U32,Bool>:
  match w:
    case EE{True{},_,_,dv,vs}:
      CB{IrBlock{id,b5k_list_app(IrOp,pre,Con{ILut{nr,idx,dv,vs},Nil{}}),TRet{nr}},U32.add(nr,1),True{}}
    case EE{False{},d,j,dv,vs}: CB{IrBlock{id,b5k_list_app(IrOp,pre,Con{ILut{d,idx,dv,vs},Nil{}}),TJmp{j}},nr,True{}}
    case DO{}: CB{IrBlock{id,ops,term},nr,False{}}
def xi(a: A4,+ev: CZ,id: U32,+idx: U32,+ac7: U32,ops: List<&2,IrOp>,term: IrTerm,
  pre: List<&2,IrOp>,nr: U32) -> CB<IrBlock,U32,Bool>:
  match a:
    case CV{+is_ret,+dst,+join,+v0}: yz(v9(256n,ev,idx,0,is_ret,dst,join,D5{ac7,v0},Nil{}),id,idx,ops,term,pre,nr)
    case DG{}: CB{IrBlock{id,ops,term},nr,False{}}
def yv(t: BK,ev: CZ,id: U32,ops: List<&2,IrOp>,term: IrTerm,nr: U32) -> CB<IrBlock,U32,Bool>:
  match t ev:
    case DS{+idx,0,+is_ne,+tb,+fb,pre} CZ{+bmap,+preds,+gh,+gv}:
      xi(qf(gh,gv,ak(bmap,Bool.pick(U32,is_ne,fb,tb))),
        CZ{bmap,preds,gh,gv},id,idx,Bool.pick(U32,is_ne,tb,fb),ops,term,pre,nr)
    case _ _: CB{IrBlock{id,ops,term},nr,False{}}
def vp(+ev: CZ,blks: List<&2,IrBlock>,st: CB<List<&2,IrBlock>,U32,Bool>) -> CB<List<&2,IrBlock>,U32,Bool>:
  CZ{_,_,+gh,+gv} = ev
  match blks st:
    case Nil{} CB{acc,nr,chg}: CB{b5k_list_rev(IrBlock,acc),nr,chg}
    case Con{IrBlock{+id,+ops,+term},t} CB{acc,nr,chg}:
      cq(IrBlock,U32,Bool,CB<List<&2,IrBlock>,U32,Bool>,yv(po(True{},gh,gv,ops,term),ev,id,ops,term,nr),
        nb => nr1 => hit => vp(ev,t,CB{Con{nb,acc},nr1,Bool.or(chg,hit)}))
def k5(ops: List<&2,IrOp>) -> List<&2,IrOp>:
  match ops:
    case Con{IConst{_,_},t}: k5(t)
    case xs: xs
def xj(fid: U32,nm: String,+ar: U32,nr: U32,esc: Bool,eff: Bool,is_m: Bool,+ops: List<&2,IrOp>,
  +r: U32,stripped: List<&2,IrOp>) -> IrFn:
  match stripped:
    case Con{ILut{+d,+iv,+dv,+vs},Nil{}}:
      +ok = Bool.and(U32.is_eq(d,r),U32.is_lt(iv,ar))
      IrFn{fid,nm,ar,Bool.pick(U32,ok,U32.add(ar,1),nr),esc,eff,is_m,
        Con{IrBlock{0,Bool.pick(List<&2,IrOp>,ok,Con{ILut{ar,iv,dv,vs},Nil{}},ops),TRet{Bool.pick(U32,ok,ar,r)}},Nil{}}}
    case _: IrFn{fid,nm,ar,nr,esc,eff,is_m,Con{IrBlock{0,ops,TRet{r}},Nil{}}}
def xw(fid: U32,nm: String,+ar: U32,nr: U32,esc: Bool,eff: Bool,is_m: Bool,blks: List<&2,IrBlock>) -> IrFn:
  match blks:
    case Con{IrBlock{0,+ops,TRet{+r}},Nil{}}: xj(fid,nm,ar,nr,esc,eff,is_m,ops,r,k5(ops))
    case bs: IrFn{fid,nm,ar,nr,esc,eff,is_m,bs}
type CI is Data:
  CI{cid: U32,is_def: Bool,bid: U32,byp: U32,dsts: List<&2,U32>}
type BL is Data:
  ED{}
  GO{has_f: Bool,fp: U32,abv: U32,abw: U32,z_uses_rp: Bool,ab4: Maybe<&2,IrBlock>,rp: U32,arms: List<&2,CI>,nb: U32}
type B1 is Data:
  GV{}
  G3{cid: U32,fs: List<&2,U32>,rest_ops: List<&2,IrOp>}
type CT is Data:
  CT{blks_rev: List<&2,IrBlock>,nr: U32,nb: U32,chg: Bool}
type DF is Data:
  DF{fid: U32,ar: U32,uses: U32Map,has_f: Bool,fp: U32,abv: U32,abw: U32,ac8: Bool,
    ab4: Maybe<&2,IrBlock>,rp: U32,arms: List<&2,CI>}
def uk(+rp: U32,mb: Maybe<&2,IrBlock>) -> List<&2,U32>:
  match mb:
    case Some{IrBlock{_,Con{ITake{ds,s},_},_}}: Bool.pick(List<&2,U32>,U32.is_eq(s,rp),ds,Nil{})
    case _: Nil{}
def gd(+rp: U32,+cid: U32,+is_def: Bool,+bid: U32,+bmap: RaVec<Maybe<&2,IrBlock>>,+arms: List<&2,
  CI>,+nb: U32) -> CA<List<&2,CI>,U32>:
  +ds = uk(rp,ak(bmap,bid))
  Bool.pick(CA<List<&2,CI>,U32>,U32.is_ne(b5k_u32_list_len(ds),0),
    CA{Con{CI{cid,is_def,bid,nb,ds},arms},U32.add(nb,1)},CA{arms,nb})
def oq(+rp: U32,+bmap: RaVec<Maybe<&2,IrBlock>>,sw: List<&2,IrSwitchArm>,+db: U32,arms: List<&2,
  CI>,+nb: U32) -> CA<List<&2,CI>,U32>:
  match sw:
    case Nil{}: gd(rp,0,True{},db,bmap,arms,nb)
    case Con{IrArm{cid,tgt},t}:
      bj(List<&2,CI>,U32,CA<List<&2,CI>,U32>,gd(rp,cid,False{},tgt,bmap,arms,nb),a1 => nb1 => oq(rp,bmap,t,db,a1,nb1))
def g9(+c0: U32,+tr: U32,ops: List<&2,IrOp>,+cm: U32Map) -> U32:
  match ops:
    case Nil{}: 0
    case Con{IConst{d,v},t}: g9(c0,tr,t,um_set(cm,d,U32.add(v,1)))
    case Con{ICmp{d,+cop,+l,+r},t}:
      +k1 = um_get(cm,r)
      +ok = Bool.and(U32.is_eq(d,c0),Bool.and(U32.is_le(cop,1),Bool.and(U32.is_eq(l,tr),U32.is_ne(k1,0))))
      Bool.pick(U32,ok,U32.or(U32.shln(k1,1n),cop),g9(c0,tr,t,cm))
    case Con{_,t}: g9(c0,tr,t,cm)
def qz(d: Nat,mb: Maybe<&2,IrBlock>,+rp: U32,+tr: U32,+bmap: RaVec<Maybe<&2,IrBlock>>,+bid: U32,
  +arms: List<&2,CI>,+nb: U32) -> CA<List<&2,CI>,U32>:
  match d mb:
    case 0n _: CA{arms,nb}
    case 1n+p Some{IrBlock{_,+ops,TBr{c0,+tb,+fb}}}:
      +cc = g9(c0,tr,ops,UM0{})
      +cid = U32.sub(U32.shrn(cc,1n),1)
      +is_ne = U32.is_eq(U32.and(cc,1),1)
      +hit_b = Bool.pick(U32,is_ne,fb,tb)
      +else_b = Bool.pick(U32,is_ne,tb,fb)
      low_if(CA<List<&2,CI>,U32>,U32.is_ne(cc,0),_ => bj(List<&2,CI>,U32,CA<List<&2,CI>,U32>,
          gd(rp,cid,False{},hit_b,bmap,arms,nb),a1 => nb1 => qz(p,ak(bmap,else_b),rp,tr,bmap,else_b,a1,nb1)),
        _ => gd(rp,0,True{},bid,bmap,arms,nb))
    case _ _: gd(rp,0,True{},bid,bmap,arms,nb)
def gb(+ar: U32,+has_f: Bool,+fp: U32,ops: List<&2,IrOp>,+cm: U32Map,+abv: U32,+tr: U32,+rp: U32) -> CB<U32,U32,U32>:
  match ops:
    case Nil{}: CB{abv,tr,rp}
    case Con{IConst{d,v},t}: gb(ar,has_f,fp,t,um_set(cm,d,U32.add(v,1)),abv,tr,rp)
    case Con{IBin{+d,+bop,+a,+b},t}:
      +ok = Bool.and(has_f,Bool.and(Bool.or(U32.is_eq(bop,1),U32.is_eq(bop,15)),
        Bool.and(U32.is_eq(a,fp),U32.is_eq(um_get(cm,b),2))))
      gb(ar,has_f,fp,t,cm,Bool.pick(U32,ok,U32.add(d,1),abv),tr,rp)
    case Con{ITag{+d,+s},t}:
      +ok = Bool.and(U32.is_lt(s,ar),Bool.or(Bool.not(has_f),U32.is_ne(s,fp)))
      gb(ar,has_f,fp,t,cm,abv,Bool.pick(U32,ok,U32.add(d,1),tr),Bool.pick(U32,ok,U32.add(s,1),rp))
    case Con{_,t}: gb(ar,has_f,fp,t,cm,abv,tr,rp)
def fh(+rp: U32,ops: List<&2,IrOp>) -> List<&2,IrOp>:
  match ops:
    case Nil{}: Nil{}
    case Con{ISink{+s},+t}: Bool.pick(List<&2,IrOp>,U32.is_eq(s,rp),fh(rp,t),Con{ISink{s},fh(rp,t)})
    case Con{o,t}: Con{o,fh(rp,t)}
def qj(+rp: U32,mb: Maybe<&2,IrBlock>) -> Bool:
  match mb:
    case Some{IrBlock{_,ops,TRet{rv}}}: Bool.and(U32.is_ne(rv,rp),dq(DI{rp,False{}},ops))
    case _: False{}
def ue(+rp: U32,mb: Maybe<&2,IrBlock>) -> Maybe<&2,IrBlock>:
  match mb:
    case Some{IrBlock{+id,+ops,TRet{+rv}}}:
      Bool.pick(Maybe<&2,IrBlock>,Bool.and(qj(rp,Some{IrBlock{id,ops,TRet{rv}}}),Bool.not(dq(F0{rp},ops))),
        Some{IrBlock{id,fh(rp,ops),TRet{rv}}},None{})
    case _: None{}
def un(+rp: U32,+tr: U32,+bid: U32,+bmap: RaVec<Maybe<&2,IrBlock>>,+nb0: U32,term: IrTerm) -> CA<List<&2,CI>,U32>:
  match term:
    case TSwitch{s,sw,db}: Bool.pick(CA<List<&2,CI>,U32>,U32.is_eq(s,tr),oq(rp,bmap,sw,db,Nil{},nb0),CA{Nil{},nb0})
    case TBr{_,_,_}: qz(4n,ak(bmap,bid),rp,tr,bmap,bid,Nil{},nb0)
    case _: CA{Nil{},nb0}
def n6(+ar: U32,+has_f: Bool,+fp: U32,+abw: U32,+bmap: RaVec<Maybe<&2,IrBlock>>,+blks: List<&2,
  IrBlock>,+nb0: U32,mb: Maybe<&2,IrBlock>) -> BL:
  match mb:
    case Some{IrBlock{+bid,+ops,+term}}:
      cq(U32,U32,U32,BL,gb(ar,has_f,fp,ops,UM0{},0,0,0),
        +fd1 => +tr1 => +rp1 => (+rp = U32.sub(rp1,1); +tr = U32.sub(tr1,1); +fd = U32.sub(fd1,1);
          +rp_ok = hj(~U32,~(+r => _ => ops1 => tm1 => Bool.and(dq(DI{r,True{}},ops1),
              opt_alll(~U32,~U32,~(r0 => u => U32.is_ne(u,r0)),r,opt_term_uses_list(tm1)))),rp,blks);
          +ok_r = Bool.and(Bool.or(Bool.not(has_f),U32.is_ne(fd1,0)),
            Bool.and(U32.is_ne(tr1,0),Bool.and(U32.is_ne(rp1,0),rp_ok)));
          +zmb = ak(bmap,abw);
          low_if(BL,ok_r,_ => bj(List<&2,CI>,U32,BL,un(rp,tr,bid,bmap,nb0,term),
              +arms => nb1 => Bool.pick(BL,U32.is_ge(b5k_list_len(CI,arms),2),
                GO{has_f,fp,fd,abw,Bool.not(qj(rp,zmb)),ue(rp,zmb),rp,arms,nb1},ED{})),_ => ED{})))
    case _: ED{}
def w6(+ar: U32,+bmap: RaVec<Maybe<&2,IrBlock>>,+blks: List<&2,IrBlock>,+nb0: U32) -> BL:
  match blks:
    case Con{IrBlock{0,+ops0,TBr{+c0,+tb,+fb}},_}:
      +zp = opt_esc_b0_pn(c0,ar,ops0,UM0{})
      +is_f = Bool.or(U32.is_lt(c0,ar),U32.is_ne(zp,0))
      +fp = Bool.pick(U32,U32.is_lt(c0,ar),c0,U32.sub(zp,1))
      +nz_b = Bool.pick(U32,U32.is_lt(c0,ar),tb,fb)
      +z_b = Bool.pick(U32,U32.is_lt(c0,ar),fb,tb)
      low_if(BL,is_f,_ => n6(ar,True{},fp,z_b,bmap,blks,nb0,ak(bmap,nz_b)),
        _ => n6(ar,False{},0,0,bmap,blks,nb0,Some{IrBlock{0,ops0,TBr{c0,tb,fb}}}))
    case Con{IrBlock{0,ops0,TSwitch{s,sw,db}},_}:
      n6(ar,False{},0,0,bmap,blks,nb0,Some{IrBlock{0,ops0,TSwitch{s,sw,db}}})
    case _: ED{}
def uz(+fid: U32,+tgt: U32,mb: Maybe<&2,IrBlock>) -> IrTerm:
  match mb:
    case Some{IrBlock{_,Nil{},TTailCall{+cfid,args}}}:
      Bool.pick(IrTerm,U32.is_eq(cfid,fid),TTailCall{cfid,args},TJmp{tgt})
    case _: TJmp{tgt}
def yg(+fid: U32,+bmap: RaVec<Maybe<&2,IrBlock>>,term: IrTerm) -> IrTerm:
  match term:
    case TJmp{+tgt}: uz(fid,tgt,ak(bmap,tgt))
    case t: t
def js(+v: U32,ops_rev: List<&2,IrOp>) -> U32:
  match ops_rev:
    case Nil{}: v
    case Con{ICopy{+d,+s},t}: Bool.pick(U32,U32.is_eq(d,v),s,js(v,t))
    case Con{_,t}: js(v,t)
def h9(+v0: U32,+v: U32,ops: List<&2,IrOp>) -> List<&2,IrOp>:
  match ops:
    case Nil{}: Nil{}
    case Con{ICopy{+d,+s},+t}:
      Bool.pick(List<&2,IrOp>,Bool.and(U32.is_eq(d,v0),U32.is_eq(s,v)),h9(v0,v,t),Con{ICopy{d,s},h9(v0,v,t)})
    case Con{op,t}: Con{op,h9(v0,v,t)}
def ji(+v0: U32,+v: U32,ops: List<&2,IrOp>,+acc: List<&2,IrOp>) -> B1:
  match ops:
    case Nil{}: GV{}
    case Con{ICtor{+d,+cid,+fs},+t}:
      +hit = U32.is_eq(d,v)
      +td = Bool.pick(U32Map,hit,hv(t,UM0{}),UM0{})
      +ok = Bool.and(hit,opt_alll(~U32,~U32Map,~(m => f => U32.is_zero(um_get(m,f))),td,fs))
      Bool.pick(B1,ok,G3{cid,fs,b5k_list_rev_go(IrOp,acc,Bool.pick(List<&2,IrOp>,U32.is_eq(v0,v),t,h9(v0,v,t)))},
        ji(v0,v,t,Con{ICtor{d,cid,fs},acc}))
    case Con{op,t}: ji(v0,v,t,Con{op,acc})
def l4(+cid: U32,+nf: U32,arms: List<&2,CI>,+def_a: Maybe<&2,CI>) -> Maybe<&2,CI>:
  match arms:
    case Nil{}: def_a
    case Con{CI{+c,+is_d,+bid,+byp,+ds},t}:
      +ok_d = Bool.and(is_d,U32.is_eq(b5k_u32_list_len(ds),nf))
      +ac0 = Bool.and(Bool.not(is_d),Bool.and(U32.is_eq(c,cid),U32.is_eq(b5k_u32_list_len(ds),nf)))
      Bool.pick(Maybe<&2,CI>,ac0,Some{CI{c,is_d,bid,byp,ds}},l4(cid,nf,t,
        Bool.pick(Maybe<&2,CI>,ok_d,Some{CI{c,is_d,bid,byp,ds}},def_a)))
def k7(+rp: U32,args: List<&2,U32>,+idx: U32,+nr: U32,+acc: List<&2,IrOp>) -> CA<List<&2,IrOp>,U32>:
  match args:
    case Nil{}: CA{acc,nr}
    case Con{+a,+t}:
      Bool.pick(CA<List<&2,IrOp>,U32>,Bool.or(U32.is_eq(idx,rp),U32.is_eq(a,idx)),k7(rp,t,U32.add(idx,1),nr,acc),
        k7(rp,t,U32.add(idx,1),U32.add(nr,1),Con{ICopy{nr,a},acc}))
def lq(+rp: U32,args: List<&2,U32>,+idx: U32,+nr: U32,+acc: List<&2,IrOp>) -> List<&2,IrOp>:
  match args:
    case Nil{}: acc
    case Con{+a,+t}:
      Bool.pick(List<&2,IrOp>,Bool.or(U32.is_eq(idx,rp),U32.is_eq(a,idx)),lq(rp,t,U32.add(idx,1),nr,acc),
        lq(rp,t,U32.add(idx,1),U32.add(nr,1),Con{ICopy{idx,nr},acc}))
def x6(ac8: Bool,ab4: Maybe<&2,IrBlock>,+abw: U32,+rp: U32,+cid: U32,+ds: List<&2,U32>,
  +nb0: U32,+fp: U32,b_dec: IrBlock,+bid: U32,abo: List<&2,IrOp>,aa4: List<&2,IrBlock>,+nr2: U32) -> CT:
  match ac8 ab4:
    case True{} _:
      +aci = U32.add(nb0,1)
      CT{Con{IrBlock{aci,[ICtor{rp,cid,ds}],TJmp{abw}},
        Con{b_dec,Con{IrBlock{bid,abo,TBr{fp,nb0,aci}},aa4}}},U32.add(nr2,1),U32.add(nb0,2),True{}}
    case False{} Some{IrBlock{_,zops,zterm}}:
      +aci = U32.add(nb0,1)
      CT{Con{IrBlock{aci,je(ds,zops),zterm},
        Con{b_dec,Con{IrBlock{bid,abo,TBr{fp,nb0,aci}},aa4}}},U32.add(nr2,1),U32.add(nb0,2),True{}}
    case False{} None{}: CT{Con{b_dec,Con{IrBlock{bid,abo,TBr{fp,nb0,abw}},aa4}},U32.add(nr2,1),U32.add(nb0,1),True{}}
def ya(+cx: DF,+bid: U32,+ops: List<&2,IrOp>,+cfid: U32,+args: List<&2,U32>,
  +rest: List<&2,IrOp>,+cid: U32,+fs: List<&2,U32>,ma: Maybe<&2,CI>,st: CT) -> CT:
  DF{_,_,_,+has_f,+fp,+abv,+abw,+ac8,+ab4,+rp,_} = cx
  match ma st:
    case None{} CT{aa4,nr,nb,chg}: CT{Con{IrBlock{bid,ops,TTailCall{cfid,args}},aa4},nr,nb,chg}
    case Some{CI{_,_,_,+byp,+ds}} CT{+aa4,+nr0,+nb0,_}:
      bj(List<&2,IrOp>,U32,CT,k7(rp,args,0,nr0,Nil{}),
        p1a => +nr1 => bj(List<&2,IrOp>,U32,CT,opt_foldl0(~U32,~CA<List<&2,IrOp>,U32>,
          ~(f => s => bj(List<&2,IrOp>,U32,CA<List<&2,IrOp>,U32>,s,
            ac => +n => CA{Con{ICopy{n,f},ac},U32.add(n,1)})),fs,CA{p1a,nr1}),
          p1b => +nr2 => (+cops = b5k_list_rev(IrOp,bj(List<&2,IrOp>,U32,List<&2,IrOp>,
            opt_foldl0(~U32,~CA<List<&2,IrOp>,U32>,~(d => s => bj(List<&2,IrOp>,U32,
              CA<List<&2,IrOp>,U32>,s,ac => +n => CA{Con{ICopy{d,n},ac},U32.add(n,1)})),
              ds,CA{lq(rp,args,0,nr0,p1b),nr1}),ac => _ => ac));
            +abo = b5k_list_app(IrOp,rest,cops);
            low_if(CT,has_f,_ => x6(ac8,ab4,abw,rp,cid,ds,nb0,fp,
                IrBlock{nb0,[IConst{nr2,1},IBin{abv,15,fp,nr2}],TJmp{byp}},bid,abo,aa4,nr2),
              _ => CT{Con{IrBlock{bid,abo,TJmp{byp}},aa4},nr2,nb0,True{}}))))
def x4(+cx: DF,+bid: U32,+ops: List<&2,IrOp>,+cfid: U32,+args: List<&2,U32>,cc: B1,st: CT) -> CT:
  DF{_,_,_,_,_,_,_,_,_,_,+arms} = cx
  match cc st:
    case GV{} CT{aa4,nr,nb,chg}: CT{Con{IrBlock{bid,ops,TTailCall{cfid,args}},aa4},nr,nb,chg}
    case G3{+cid,+fs,+rest} s: ya(cx,bid,ops,cfid,args,rest,cid,fs,l4(cid,b5k_u32_list_len(fs),arms,None{}),s)
def kc(+cx: DF,blks: List<&2,IrBlock>,st: CT) -> CB<List<&2,IrBlock>,U32,Bool>:
  DF{+fid,+ar,+uses,_,_,_,_,_,_,+rp,_} = cx
  match blks st:
    case Nil{} CT{aa4,nr,_,chg}: CB{aa4,nr,chg}
    case Con{IrBlock{+bid,+ops,TTailCall{+cfid,+args}},t} s:
      +v_req0 = low_nth(U32,U32.to_nat(rp),4294967295,args)
      +v_req = js(v_req0,b5k_list_rev(IrOp,ops))
      +ok0 = Bool.and(U32.is_eq(cfid,fid),
        Bool.and(U32.is_eq(b5k_u32_list_len(args),ar),U32.is_eq(um_get(uses,v_req),1)))
      kc(cx,t,x4(cx,bid,ops,cfid,args,Bool.pick(B1,ok0,ji(v_req0,v_req,ops,Nil{}),GV{}),s))
    case Con{b,t} CT{aa4,nr,nb,chg}: kc(cx,t,CT{Con{b,aa4},nr,nb,chg})
def qk(+bid: U32,arms: List<&2,CI>) -> U32:
  match arms:
    case Nil{}: 0
    case Con{CI{_,_,ab,byp,_},t}: Bool.pick(U32,U32.is_eq(ab,bid),U32.add(byp,1),qk(bid,t))
def i6(+arms: List<&2,CI>,blks: List<&2,IrBlock>,+acc: List<&2,IrBlock>) -> List<&2,IrBlock>:
  match blks:
    case Nil{}: b5k_list_rev(IrBlock,acc)
    case Con{IrBlock{+bid,Con{ITake{+ds,+s},+rest},+term},t}:
      +b1 = qk(bid,arms)
      i6(arms,t,Bool.pick(List<&2,IrBlock>,U32.is_ne(b1,0),
        Con{IrBlock{U32.sub(b1,1),rest,term},Con{IrBlock{bid,[ITake{ds,s}],TJmp{U32.sub(b1,1)}},acc}},
        Con{IrBlock{bid,Con{ITake{ds,s},rest},term},acc}))
    case Con{b,t}: i6(arms,t,Con{b,acc})
def zc(+fid: U32,+nm: String,+ar: U32,+nregs: U32,+esc: Bool,+eff: Bool,+is_m: Bool,+blks: List<&2,
  IrBlock>,info: BL) -> IrFn:
  match info:
    case ED{}: IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks}
    case GO{hf,fp,fd,zb,zrp,zsink,rp,+arms,nb0}:
      +tblks = opt_mapl2(~IrBlock,~U32,~RaVec<Maybe<&2,IrBlock>>,~IrBlock,
        ~(fi => bm => b => opt_un_blk(IrBlock,b,id => ops => tm => IrBlock{id,ops,yg(fi,bm,tm)})),
        fid,opt_index_blks(blks,RVEmpty{}),blks)
      cq(List<&2,IrBlock>,U32,Bool,IrFn,kc(DF{fid,ar,dd(tblks,UM0{}),
        hf,fp,fd,zb,zrp,zsink,rp,arms},tblks,CT{Nil{},nregs,nb0,False{}}),aa4 => nr1 => chg => low_if(IrFn,chg,
          _ => i9(True{},ng(True{},IrFn{fid,nm,ar,nr1,esc,eff,is_m,aq(DL{},i6(arms,b5k_list_rev(IrBlock,aa4),Nil{}))})),
          _ => IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks}))
type CL is Data:
  CL{inv: U32Map,abt: U32Map,up: U32Map,abn: RaVec<Maybe<&2,IrOp>>,best_r: U32,best_c: U32}
type AW is Data:
  EZ{}
  E8{ar: U32,ac9: U32,aby: List<&2,IrOp>}
def jy(+fid: U32,+ar: U32,blks: List<&2,IrBlock>,st: CA<Bool,U32Map>) -> CA<Bool,U32Map>:
  match blks st:
    case Nil{} _: st
    case Con{IrBlock{_,_,TTailCall{cfid,+args}},t} CA{hs,+bp}:
      +hit = Bool.and(U32.is_eq(cfid,fid),U32.is_eq(b5k_u32_list_len(args),ar))
      jy(fid,ar,t,CA{Bool.or(hs,hit),Bool.pick(U32Map,hit,
        bj(U32,U32Map,U32Map,opt_foldl0(~U32,~CA<U32,U32Map>,~(a => s => bj(U32,U32Map,
          CA<U32,U32Map>,s,+ix => +m => CA{U32.add(ix,1),
          Bool.pick(U32Map,U32.is_eq(a,ix),m,um_set(m,ix,1))})),args,CA{0,bp}),_ => m => m),bp)})
    case Con{_,t} _: jy(fid,ar,t,st)
def oj(+aaw: U32Map,n: Nat,+idx: U32,+bp: U32Map) -> U32Map:
  match n:
    case 0n: bp
    case 1n+p: oj(aaw,p,U32.add(idx,1),Bool.pick(U32Map,U32.is_zero(um_get(aaw,idx)),bp,um_set(bp,idx,1)))
def bx(+ar: U32,+bp: U32Map,+m: U32Map,+r: U32) -> Bool:
  Bool.pick(Bool,U32.is_lt(r,ar),U32.is_zero(um_get(bp,r)),U32.is_ne(um_get(m,r),0))
def ga(+d: U32,+c: U32,+u: Bool,+op: IrOp,st: CL) -> CL:
  match st:
    case CL{inv,abt,+up,abn,+br,+bc}:
      +beat = Bool.and(u,U32.is_gt(c,bc))
      CL{um_set(inv,d,1),um_set(abt,d,c),Bool.pick(U32Map,u,um_set(up,d,1),up),
        ra_vec_set(Maybe<&2,IrOp>,6n,d,Some{op},abn),Bool.pick(U32,beat,d,br),Bool.pick(U32,beat,c,bc)}
def od(op: IrOp) -> U32:
  match op:
    case IArrOp{Con{d,Nil{}},78,_}: U32.add(d,1)
    case o: opt_op_dst1(o)
def xx(op: IrOp,st: CA<Bool,U32Map>) -> CA<Bool,U32Map>:
  match op st:
    case ICallDirect{_,_,_} CA{_,ba}: CA{True{},ba}
    case IApply{_,_,_} CA{_,ba}: CA{True{},ba}
    case ICopy{_,s} CA{hc,ba}: CA{hc,um_set(ba,s,1)}
    case IKeep{_,s} CA{hc,ba}: CA{hc,um_set(ba,s,1)}
    case IArrOp{_,+aop,Con{a,_}} CA{hc,+ba}:
      CA{hc,Bool.pick(U32Map,Bool.or(U32.is_eq(aop,78),U32.is_eq(aop,75)),ba,um_set(ba,a,1))}
    case _ _: st
def fz(+ar: U32,+aaw: U32Map,+d: U32) -> Bool:
  Bool.and(U32.is_ge(d,ar),Bool.and(U32.is_lt(d,2048),U32.is_eq(um_get(aaw,d),1)))
type DX is Data:
  DX{ar: U32,aaw: U32Map,bp: U32Map,hc: Bool,ba: U32Map}
def xl(ev: DX,+op: IrOp,+st: CL) -> CL:
  DX{+ar,+aaw,+bp,+hc,+ba} = ev
  match op st:
    case IConst{+d,_} _: low_if(CL,fz(ar,aaw,d),_ => ga(d,0,False{},op,st),_ => st)
    case IFlt{+d,_} _: low_if(CL,fz(ar,aaw,d),_ => ga(d,0,False{},op,st),_ => st)
    case ICopy{+d,+s} CL{+inv,+abt,+up,_,_,_}:
      low_if(CL,Bool.and(fz(ar,aaw,d),bx(ar,bp,inv,s)),_ => ga(d,um_get(abt,s),bx(ar,bp,up,s),op,st),_ => st)
    case IUn{+d,_,+a} CL{+inv,+abt,+up,_,_,_}:
      low_if(CL,Bool.and(fz(ar,aaw,d),bx(ar,bp,inv,a)),_ => ga(d,U32.add(um_get(abt,a),2),bx(ar,bp,up,a),op,st),_ => st)
    case IBin{+d,+bop,+a,+b} CL{+inv,+abt,+up,_,_,_}:
      +bc = Bool.pick(U32,Bool.or(U32.is_eq(bop,3),Bool.or(U32.is_eq(bop,4),U32.is_eq(bop,13))),10,1)
      low_if(CL,Bool.and(fz(ar,aaw,d),Bool.and(bx(ar,bp,inv,a),bx(ar,bp,inv,b))),
        _ => ga(d,U32.add(U32.add(um_get(abt,a),um_get(abt,b)),bc),
          Bool.or(bx(ar,bp,up,a),bx(ar,bp,up,b)),op,st),_ => st)
    case ICmp{+d,_,+a,+b} CL{+inv,+abt,+up,_,_,_}:
      low_if(CL,Bool.and(fz(ar,aaw,d),Bool.and(bx(ar,bp,inv,a),bx(ar,bp,inv,b))),
        _ => ga(d,U32.add(U32.add(um_get(abt,a),um_get(abt,b)),1),Bool.or(bx(ar,bp,up,a),bx(ar,bp,up,b)),op,st),_ => st)
    case IArrOp{Con{+d,Nil{}},78,Con{+a,Con{+i,Nil{}}}} CL{+inv,_,_,_,_,_}:
      +ok = Bool.and(Bool.not(hc),Bool.and(fz(ar,aaw,d),Bool.and(U32.is_lt(a,ar),Bool.and(U32.is_zero(um_get(ba,a)),
          Bool.and(bx(ar,bp,inv,a),bx(ar,bp,inv,i))))))
      low_if(CL,ok,_ => ga(d,10,True{},op,st),_ => st)
    case _ _: st
def aas(-R: Type,s: CL,k: RaVec<Maybe<&2,IrOp>> -> U32 -> U32 -> R) -> R:
  CL{_,_,_,abn,br,bc} = s
  k(abn,br,bc)
def jj(fuel: Nat,+ar: U32,+abn: RaVec<Maybe<&2,IrOp>>,rs: List<&2,U32>,
  st: CB<U32Map,List<&2,IrOp>,Bool>) -> CB<U32Map,List<&2,IrOp>,Bool>:
  match fuel rs st:
    case _ Nil{} _: st
    case 0n _ CB{seen,rev,_}: CB{seen,rev,False{}}
    case 1n+p Con{+r,+t} CB{+seen,+rev,+ok}:
      +p1 = p
      low_if(CB<U32Map,List<&2,IrOp>,Bool>,Bool.not(ok),_ => CB{seen,rev,False{}},
        _ => low_if(CB<U32Map,List<&2,IrOp>,Bool>,Bool.or(U32.is_lt(r,ar),U32.is_ne(um_get(seen,r),0)),
          _ => jj(1n+p1,ar,abn,t,CB{seen,rev,True{}}),
          _ => opt_maybe(IrOp,CB<U32Map,List<&2,IrOp>,Bool>,ra_vec_get(Maybe<&2,IrOp>,6n,None{},r,abn),
            _ => CB{seen,rev,False{}},op => (+op1 = op; cq(U32Map,List<&2,IrOp>,Bool,CB<U32Map,List<&2,IrOp>,Bool>,
                jj(p1,ar,abn,opt_op_uses_list(op1),CB{seen,rev,True{}}),s1 => rev1 => ok1 => jj(p1,ar,abn,t,
                  CB{um_set(s1,r,1),Con{op1,rev1},ok1}))))))
def l3(+ab5: U32Map,fns: List<&2,IrFn>,+pl: CB<U32Map,RaVec<AW>,Bool>) -> CB<U32Map,RaVec<AW>,Bool>:
  match fns:
    case Nil{}: pl
    case Con{IrFn{+fid,_,+ar,+nregs,_,eff,is_m,+blks},t}:
      +acw = Bool.and(U32.is_ge(fid,3),Bool.and(U32.is_lt(fid,2048),
        Bool.and(U32.is_zero(um_get(ab5,fid)),Bool.and(Bool.not(eff),Bool.and(Bool.not(is_m),
          Bool.and(U32.is_ge(ar,1),Bool.and(U32.is_le(ar,28),U32.is_lt(nregs,2048))))))))
      pl1 = low_if(CB<U32Map,RaVec<AW>,Bool>,acw,_ => (+aaw = ay(blks,UM0{});
        bj(Bool,U32Map,CB<U32Map,RaVec<AW>,Bool>,jy(fid,ar,blks,CA{False{},oj(aaw,U32.to_nat(ar),0,UM0{})}),
          hs => +bp1 => low_if(CB<U32Map,RaVec<AW>,Bool>,Bool.and(hs,dz(EL{fid},blks)),
            _ => bj(Bool,U32Map,CB<U32Map,RaVec<AW>,Bool>,
              ew(~CA<Bool,U32Map>,~(op => s => xx(op,s)),blks,CA{False{},UM0{}}),
              hc => ba => aas(CB<U32Map,RaVec<AW>,Bool>,d7(~DX,~CL,~(ev => op => s => xl(ev,op,s)),
                  DX{ar,aaw,bp1,hc,ba},blks,CL{UM0{},UM0{},UM0{},RVEmpty{},0,0}),
                abn => +br1 => bc => low_if(CB<U32Map,RaVec<AW>,Bool>,U32.is_ge(bc,10),
                  _ => cq(U32Map,List<&2,IrOp>,Bool,CB<U32Map,RaVec<AW>,Bool>,
                    jj(12n,ar,abn,Con{br1,Nil{}},CB{UM0{},Nil{},True{}}),
                    _ => rev => ok => (+aby = b5k_list_rev(IrOp,rev);
                      +good = Bool.and(ok,Bool.and(U32.is_ge(b5k_list_len(IrOp,aby),1),
                        U32.is_le(b5k_list_len(IrOp,aby),12)));
                      cq(U32Map,RaVec<AW>,Bool,CB<U32Map,RaVec<AW>,Bool>,pl,
                        +h => +tr0 => any => Bool.pick(CB<U32Map,RaVec<AW>,Bool>,good,
                        CB{um_set(h,fid,1),ra_vec_set(AW,6n,fid,E8{ar,br1,aby},tr0),True{}},CB{h,tr0,any})))),
                  _ => pl))),_ => pl))),_ => pl)
      l3(ab5,t,pl1)
def qv(+fid: U32,+ar: U32,+r1: U32,b: IrBlock) -> IrBlock:
  match b:
    case IrBlock{id,ops,TTailCall{+cfid,+args}}:
      +tm : IrTerm = Bool.pick(IrTerm,Bool.and(U32.is_eq(cfid,fid),U32.is_eq(b5k_u32_list_len(args),ar)),
        TTailCall{cfid,b5k_list_app(U32,args,Con{ar,Nil{}})},TTailCall{cfid,args})
      IrBlock{id,opt_mapl2(~IrOp,~U32,~U32,~IrOp,~(+r => +a => op => (+o = op; +d1 = od(o);
        Bool.pick(IrOp,Bool.and(U32.is_ne(d1,0),U32.is_eq(U32.sub(d1,1),r)),ICopy{r,a},o))),r1,ar,ops),tm}
    case IrBlock{id,ops,tm}:
      IrBlock{id,opt_mapl2(~IrOp,~U32,~U32,~IrOp,~(+r => +a => op => (+o = op; +d1 = od(o);
        Bool.pick(IrOp,Bool.and(U32.is_ne(d1,0),U32.is_eq(U32.sub(d1,1),r)),ICopy{r,a},o))),r1,ar,ops),tm}
def qs(ent: AW,+fid: U32,+nm: String,+ar: U32,+nregs: U32,+esc: Bool,+eff: Bool,
  +is_m: Bool,+blks: List<&2,IrBlock>) -> IrFn:
  match ent:
    case E8{_,+ac9,_}:
      +b1 = aq(FP{ar,1},blks)
      IrFn{fid,nm,U32.add(ar,1),U32.add(U32.max(nregs,ar),1),esc,eff,is_m,opt_mapl2(~IrBlock,~U32,~CA<U32,U32>,~IrBlock,
          ~(fi => p => b => bj(U32,U32,IrBlock,p,a => r => qv(fi,a,r,b))),fid,CA{ar,U32.add(ac9,1)},b1)}
    case EZ{}: IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks}
def l5(aby: List<&2,IrOp>,st: CB<U32Map,List<&2,IrOp>,U32>) -> CB<U32Map,List<&2,IrOp>,U32>:
  match aby st:
    case Nil{} _: st
    case Con{+op,t} CB{rm,acc,+nr}:
      +rm1 = um_set(rm,U32.sub(od(op),1),U32.add(nr,1))
      l5(t,CB{rm1,Con{nx(True{},DJ{rm1},op),acc},U32.add(nr,1)})
def wk(ent: AW,+args: List<&2,U32>,+acc: List<&2,IrOp>,+nr: U32) -> CO:
  match ent:
    case E8{car,+ac9,aby}:
      low_if(CO,U32.is_eq(b5k_u32_list_len(args),car),_ => cq(U32Map,List<&2,IrOp>,U32,CO,l5(aby,
          CB{bj(U32,U32Map,U32Map,opt_foldl0(~U32,~CA<U32,U32Map>,~(a => s => bj(U32,U32Map,CA<U32,U32Map>,s,
              +i => rm => CA{U32.add(i,1),um_set(rm,i,U32.add(a,1))})),args,CA{0,UM0{}}),_ => rm => rm),acc,nr}),
          rm1 => acc1 => nr1 => CO{b5k_list_app(U32,args,Con{U32.sub(um_get(rm1,ac9),1),Nil{}}),acc1,UM0{},nr1}),
        _ => CO{args,acc,UM0{},nr})
    case EZ{}: CO{args,acc,UM0{},nr}
type BR is Data:
  GR{aa6: U32,aaw: U32Map,uses: U32Map,ar: U32,ac1: U32Map,par: U32Map,ac3: U32Map}
  FY{aa6: U32,has: U32Map,tr: RaVec<AW>}
def u8(sc: BR,+cfid: U32,+pc: RaVec<AO>,+args: List<&2,U32>,+acc: List<&2,IrOp>,+drop: U32Map,+nr: U32) -> CO:
  match sc:
    case GR{aa6,_,_,ar,ac1,par,ac3}:
      +pi1 = Bool.pick(U32,Bool.and(U32.is_eq(cfid,aa6),U32.is_ge(b5k_u32_list_len(args),ar)),0,um_get(ac1,cfid))
      low_if(CO,U32.is_ne(pi1,0),_ => (+pi = U32.sub(pi1,1); +a = low_nth(U32,U32.to_nat(pi),4294967295,args);
          low_if(CO,U32.is_ne(a,4294967295),_ => v5(ra_vec_get(AO,6n,D4{},a,pc),a,pi,um_get(par,cfid),
              um_get(ac3,cfid),args,acc,drop,nr),_ => CO{args,acc,drop,nr})),_ => CO{args,acc,drop,nr})
    case FY{aa6,has,tr}:
      low_if(CO,Bool.and(U32.is_ne(cfid,aa6),U32.is_ne(um_get(has,cfid),0)),
        _ => wk(ra_vec_get(AW,6n,EZ{},cfid,tr),args,acc,nr),_ => CO{args,acc,drop,nr})
def zx(sc: BR,+d: U32,+cid: U32,+fs: List<&2,U32>,is_end: Bool,pc: RaVec<AO>) -> RaVec<AO>:
  match sc:
    case GR{_,+aaw,uses,+ar,_,_,_}:
      +k = b5k_u32_list_len(fs)
      +su_d = Bool.and(U32.is_lt(d,4096),Bool.and(U32.is_eq(um_get(aaw,d),1),U32.is_eq(um_get(uses,d),1)))
      ok = Bool.and(U32.is_ge(k,2),Bool.and(U32.is_le(k,16),Bool.and(su_d,Bool.or(ii(aaw,ar,fs),is_end))))
      opt_rv_put(AO,ok,6n,d,DK{d,cid,k,fs},pc)
    case FY{_,_,_}: pc
def g5(+sc: BR,ops: List<&2,IrOp>,st: CW) -> CW:
  match ops st:
    case Nil{} _: st
    case Con{ICtor{+d,+cid,+fs},+t} CW{pc,acc,drop,nr}:
      g5(sc,t,CW{zx(sc,d,cid,fs,ez(t),pc),Con{ICtor{d,cid,fs},acc},drop,nr})
    case Con{ICallDirect{dst,+cfid,args},t} CW{+pc,acc,drop,nr}:
      g5(sc,t,yc(CW,u8(sc,cfid,pc,args,acc,drop,nr),
        a2 => ac2 => dr2 => nr2 => CW{pc,Con{ICallDirect{dst,cfid,a2},ac2},dr2,nr2}))
    case Con{op,t} CW{pc,acc,drop,nr}: g5(sc,t,CW{pc,Con{op,acc},drop,nr})
def ug(id: U32,+sc: BR,term: IrTerm,abh: List<&2,IrBlock>,st: CW) -> B9:
  match term st:
    case TTailCall{+cfid,args} CW{pc,acc,drop,nr}:
      yc(B9,u8(sc,cfid,pc,args,acc,drop,nr),
        a2 => ac2 => dr2 => nr2 => B9{Con{IrBlock{id,gw(dr2,ac2,Nil{}),TTailCall{cfid,a2}},abh},nr2})
    case other CW{_,acc,drop,nr}: B9{Con{IrBlock{id,gw(drop,acc,Nil{}),other},abh},nr}
def i4(+sc: BR,blks: List<&2,IrBlock>,st: B9) -> B9:
  match blks st:
    case Nil{} B9{abh,nr}: B9{b5k_list_rev(IrBlock,abh),nr}
    case Con{IrBlock{id,ops,term},t} B9{abh,nr}: i4(sc,t,ug(id,sc,term,abh,g5(sc,ops,CW{RVEmpty{},Nil{},UM0{},nr})))
def wq(f: IrFn) -> IrFn:
  IrFn{fid,nm,+ar,nregs,esc,eff,is_m,+blks} = f
  IrFn{fid,nm,ar,nregs,esc,eff,is_m,aq(EX{ay(blks,UM0{}),dd(blks,UM0{}),ar},blks)}
def z9(small: Bool,+aay: U32Map,+psc: U32Map,f: IrFn) -> IrFn:
  match small f:
    case True{} IrFn{+fid,nm,+ar,nregs,esc,eff,is_m,+blks}:
      opt_un_fn(IrFn,i9(True{},ng(True{},IrFn{fid,nm,ar,nregs,esc,eff,is_m,aq(DL{},
        aq(FT{True{},f8(True{},aay,psc,fid,ar,blks)},blks))})),
        fi2 => nm2 => ar2 => nr2 => es2 => ef2 => im2 => b2 => i9(False{},
        wq(IrFn{fi2,nm2,ar2,nr2,es2,ef2,im2,aq(DL{},b2)})))
    case False{} IrFn{+fid,nm,+ar,nregs,esc,eff,is_m,+blks}:
      ng(False{},IrFn{fid,nm,ar,nregs,esc,eff,is_m,aq(FT{False{},f8(False{},aay,psc,fid,ar,blks)},blks)})
def om(f: IrFn) -> IrFn:
  IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks} = f
  i9(True{},wq(ng(True{},IrFn{fid,nm,ar,nregs,esc,eff,is_m,aq(DL{},blks)})))
def vo(f: IrFn) -> IrFn:
  IrFn{+fid,+nm,+ar,+nregs,+esc,+eff,+is_m,+blks} = f
  low_if(IrFn,Bool.and(U32.is_ge(fid,3),U32.is_lt(nregs,4096)),_ => vw(IrFn,v4(8n,blks,ee(~CM,
      ~(_ => ops => tm => s => vw(CM,s,arm => aaz => bad => aa1 => f6(ops,CM{arm,aaz,eo(tm,bad),aa1}))),
      blks,CM{UM0{},UM0{},ja(opt_ww_seq(U32.to_nat(ar),0),1,UM0{}),UM0{}})),+arm0 => +cidm0 => bd0 => +htag0 => vw(IrFn,
        v4(8n,blks,CM{arm0,cidm0,az(DR{arm0,cidm0,htag0},blks,bd0),htag0}),
        +arm => +aaz => bd1 => h1 => bj(U32Map,U32,IrFn,tw(arm,aaz,bd1,h1,blks,CA{UM0{},nregs}),
          +ex => +nr2 => (+ok = Bool.and(U32.is_gt(nr2,nregs),Bool.and(U32.is_lt(nr2,7500),dz(EN{ex},blks)));
            IrFn{fid,nm,ar,Bool.pick(U32,ok,nr2,nregs),esc,eff,is_m,
              Bool.pick(List<&2,IrBlock>,ok,aq(GH{arm,aaz,ex},blks),blks)})))),
    _ => IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks})
def opt_map_fn_step(k: B8,f: IrFn) -> IrFn:
  match k:
    case FMLocal{sm,aay,psc}: z9(sm,aay,psc,f)
    case FMMid{}: om(f)
    case FMInl{+lt,+so,+bud0,InlBank{+has,+tr}}:
      IrFn{+fid,+nm,+ar,+nregs,+esc,+eff,+is_m,+blks} = f
      +is_sa = Bool.and(so,pz(has,blks,1))
      +stc_ok = low_if(Bool,Bool.and(so,Bool.and(Bool.not(is_sa),Bool.and(U32.is_ge(fid,3),
        Bool.and(U32.is_le(ar,24),Bool.and(U32.is_le(b5k_list_len(IrBlock,blks),48),U32.is_le(jw(blks,0),256)))))),
        _ => f7(Bool,d7(~U32,~CC,~(a => op => s => wi(a,op,s)),
          ar,blks,CC{UM0{},UM0{}}),gh => gv => (+bk : InlBank = InlBank{has,tr};
          s1 = d7(~InlBank,~CA<U32Map,RaVec<List<&2,U32>>>,
            ~(e => op => o => mz(e,op,o)),bk,blks,CA{d9(U32.to_nat(ar),0,UM0{}),RVEmpty{}});
          s2 = d7(~InlBank,~CA<U32Map,RaVec<List<&2,U32>>>,~(e => op => o => mz(e,op,o)),bk,blks,s1);
          s3 = d7(~InlBank,~CA<U32Map,RaVec<List<&2,U32>>>,~(e => op => o => mz(e,op,o)),bk,blks,s2);
          u9(opt_fold_blks(~DN,~CQ,~(+ev => _ => ops => tm => s => we(ev,tm,
              opt_foldl(~IrOp,~DN,~CQ,~(e => op => s0 => xy(e,op,s0)),ev,ops,s))),
            DN{fid,has,tr,bj(U32Map,RaVec<List<&2,U32>>,U32Map,s3,org => _ => org),ar,gh,gv},
            blks,CQ{0,0,0,0})))),_ => False{})
      low_if(IrFn,Bool.or(Bool.not(so),Bool.or(is_sa,stc_ok)),_ => g4(fid,nm,ar,esc,eff,is_m,uy(lt,fid,has,tr,blks,
          CH{0,Nil{},Nil{},nregs,U32.add(opt_blks_max_id(blks,0),1),
          Bool.pick(U32,Bool.or(Bool.not(so),is_sa),bud0,6)})),_ => IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks})
    case G2{+pi,+pa,+pc}:
      IrFn{+fid,+nm,+ar,+nregs,+esc,+eff,+is_m,+blks} = f
      +pi1 = um_get(pi,fid)
      f1 = low_if(IrFn,U32.is_ne(pi1,0),_ => (+k0 = um_get(pa,fid); +ci = um_get(pc,fid); +k1 = U32.sub(k0,1);
        +ec = Bool.pick(U32,U32.is_eq(ci,4294967294),k0,k1);
        +b1 = aq(FP{ar,ec},blks); +al = pq(ay(b1,UM0{}),ar,b1);
        bj(U32Map,U32,IrFn,opt_foldl3(~IrBlock,~U32,~U32,~U32Map,~CA<U32Map,U32>,
          ~(p => k_ => a => b => s => opt_un_blk(CA<U32Map,U32>,b,_ => ops => _ => gf(p,k_,a,ops,s))),
          pi1,k1,al,b1,CA{um_set(UM0{},U32.sub(pi1,1),U32.add(ar,1)),U32.add(U32.max(nregs,ar),ec)}),
          ex => nr2 => g4(fid,nm,U32.add(ar,ec),esc,eff,is_m,kh(fid,ar,pi1,k1,ci,al,ex,b1,B9{Nil{},nr2})))),
        _ => IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks})
      opt_un_fn(IrFn,f1,+fi2 => nm2 => +a2 => nr2 => es2 => ef2 => im2 => +b2 => om(g4(fi2,nm2,a2,es2,ef2,im2,
          i4(GR{fi2,ay(b2,UM0{}),dd(b2,UM0{}),a2,pi,pa,pc},b2,B9{Nil{},nr2}))))
    case EB{}:
      IrFn{fid,nm,+ar,nregs,esc,eff,is_m,+blks} = f
      +aaw = ay(blks,UM0{})
      +b01 = az(GZ{aaw,ar},blks,UM0{})
      f7(IrFn,gl(aaw,ar,blks,CC{UM0{},UM0{}}),+gh => +gv => aaq(IrFn,pg(aaw,dd(blks,UM0{}),ar,b01,gh,gv,blks,
          C7{UM0{},UM0{},UM0{},UM0{}}),zi => sa => sb => sq => g4(fid,nm,ar,esc,eff,is_m,
          r7(b01,gh,gv,zi,sa,sb,sq,bq(blks),opt_index_blks(blks,RVEmpty{}),blks,B9{Nil{},nregs}))))
    case F5{}:
      IrFn{+fid,nm,+ar,nregs,esc,eff,is_m,+blks} = f
      +aaw = ay(blks,UM0{})
      +orig = gx(D7{},2n,blks,d9(U32.to_nat(ar),0,UM0{}))
      +tcm = jr(fid,blks,jr(fid,blks,UM0{}))
      +cpm = az(GG{aaw,ar},blks,UM0{})
      f7(IrFn,gl(aaw,ar,blks,CC{UM0{},UM0{}}),gh => gv => IrFn{fid,nm,ar,nregs,esc,eff,is_m,
        aq(GQ{orig,tcm,cpm,blks,aaw,dd(blks,UM0{}),ar,f4(az(E9{aaw,ar},blks,UM0{}),gh,gv,bq(blks),blks,
        RVEmpty{})},blks)})
    case FMTcoLarge{}: x8(f)
    case FQ{cf,cn}:
      IrFn{+fid,nm,+ar,nregs,esc,eff,is_m,+blks} = f
      IrFn{fid,nm,ar,nregs,esc,eff,is_m,low_if(List<&2,IrBlock>,U32.is_ge(fid,3),
        _ => aq(FO{cf,cn,ay(blks,UM0{}),dd(blks,UM0{}),ar},blks),_ => blks)}
    case FMMsroa{}: vo(f)
    case EW{r,p}: aau(r,p,f)
    case GA{}:
      IrFn{+fid,+nm,+ar,+nregs,+esc,+eff,+is_m,+blks} = f
      +go = Bool.and(U32.is_ge(fid,3),
        Bool.and(U32.is_ge(b5k_list_len(IrBlock,blks),10),U32.is_le(b5k_list_len(IrBlock,blks),512)))
      low_if(IrFn,go,_ => f7(IrFn,gl(ay(blks,UM0{}),ar,blks,CC{UM0{},UM0{}}),
          gh => gv => cq(List<&2,IrBlock>,U32,Bool,IrFn,vp(CZ{opt_index_blks(blks,RVEmpty{}),bq(blks),gh,gv},blks,
              CB{Nil{},nregs,False{}}),blks1 => nr1 => chg => xw(fid,nm,ar,nr1,esc,eff,is_m,
              Bool.pick(List<&2,IrBlock>,chg,d4(blks1),blks)))),_ => IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks})
    case FV{}:
      opt_un_fn(IrFn,om(vo(f)),+fid => +nm => +ar => +nregs => +esc => +eff => +is_m => +blks => (
        +has_stc = Bool.not(hj(~U32,~(fi => _ => _ => tm => U32.is_ne(g3(tm),U32.add(fi,1))),fid,blks));
        +go = Bool.and(U32.is_ge(fid,3),Bool.and(Bool.not(eff),Bool.and(Bool.not(is_m),
          Bool.and(U32.is_le(ar,16),Bool.and(U32.is_le(b5k_list_len(IrBlock,blks),128),has_stc)))));
        om(rq(rq(low_if(IrFn,go,_ => zc(fid,nm,ar,nregs,esc,eff,is_m,blks,
            w6(ar,opt_index_blks(blks,RVEmpty{}),blks,U32.add(opt_blks_max_id(blks,0),1))),
          _ => IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks}))))))
    case GK{}:
      f1 = opt_un_fn(IrFn,f,fid => nm => +ar => nr => esc => eff => is_m => +blks => (
        +b1 = d4(aq(EH{n3(ay(blks,UM0{}),ar,bq(blks),opt_index_blks(blks,RVEmpty{}),blks,RVEmpty{})},blks));
        IrFn{fid,nm,ar,nr,esc,eff,is_m,uj(n5(ay(b1,UM0{}),dd(b1,UM0{}),ar,bq(b1),opt_index_blks(b1,RVEmpty{}),b1,
          CE{Nil{},RVEmpty{}}))}))
      f2 = opt_un_fn(IrFn,aai(rq(f1)),+fid => nm => +ar => nr => esc => eff => is_m => +blks => (
        +b0 = f7(List<&2,IrBlock>,gl(ay(blks,UM0{}),ar,blks,CC{UM0{},UM0{}}),
          gh => gv => bj(List<&2,IrBlock>,Bool,List<&2,IrBlock>,
            m9(ar,bq(blks),gh,gv,opt_index_blks(blks,RVEmpty{}),blks,blks,False{},
              Nil{}),blks1 => chg => low_if(List<&2,IrBlock>,chg,_ => j5(qr(2n,d4(blks1))),_ => blks)));
        +b1 = uq(ar,uq(ar,b0));
        +b2a = uj(l9(bq(b1),b1,CE{Nil{},RVEmpty{}}));
        +b2 = uj(n5(ay(b2a,UM0{}),dd(b2a,UM0{}),ar,bq(b2a),opt_index_blks(b2a,RVEmpty{}),b2a,CE{Nil{},RVEmpty{}}));
        g4(fid,nm,ar,esc,eff,is_m,o7(f8(True{},UM0{},UM0{},fid,ar,b2),
          bq(b2),opt_index_blks(b2,RVEmpty{}),b2,B9{Nil{},nr}))))
      f3 = opt_un_fn(IrFn,f2,fid => nm => ar => nr => esc => eff => is_m => +blks =>
        IrFn{fid,nm,ar,nr,esc,eff,is_m,w4(az(FR{},blks,UM0{}),
          bq(blks),kz(blks,UM0{}),opt_index_blks(blks,RVEmpty{}),blks,RVEmpty{})})
      opt_un_fn(IrFn,x8(f3),fid => nm => +ar => +nregs => esc => eff => is_m => +blks => (
        +gcs = az(F1{ay(blks,UM0{}),ar},blks,UM0{});
        +no_a = Bool.and(U32.is_le(nregs,128),dz(DZ{},blks));
        +cs = az(FW{},blks,UM0{});
        IrFn{fid,nm,ar,nregs,esc,eff,is_m,aq(GY{no_a,cs,gcs,dd(blks,UM0{})},blks)}))
def opt_map_fns(+k: B8,fns: List<&2,IrFn>) -> List<&2,IrFn>:
  opt_mapl(~IrFn,~B8,~IrFn,~(e => f => opt_map_fn_step(e,f)),k,fns)
def aat(-R: Type,pl: C9,k: U32Map -> U32Map -> U32Map -> Bool -> R) -> R:
  C9{pi,pa,pc,any} = pl
  k(pi,pa,pc,any)
def wz(fuel: Nat,+fns: List<&2,IrFn>) -> List<&2,IrFn>:
  match fuel:
    case 0n: fns
    case 1n+p:
      +ab5 = mh(fns,UM0{})
      +cand = opt_foldl(~IrFn,~U32Map,~U32Map,
        ~(bf => f => +ac => opt_un_fn(U32Map,f,+fi => _ => +a => _ => _ => _ => _ => +blks =>
        low_if(U32Map,Bool.and(U32.is_zero(um_get(bf,fi)),Bool.and(U32.is_ge(a,1),U32.is_lt(a,30))),
        _ => (+aaw = ay(blks,UM0{}); +al = pq(aaw,a,blks); og(fi,a,aaw,al,b5k_list_rev(IrBlock,blks),
            opt_foldl3(~IrBlock,~U32,~U32Map,~U32Map,~CG,~(sf => +a0 => tg => b => s => opt_un_blk(CG,b,
              id => ops => tm => xv(sf,a0,tm,d6(U32.is_ne(um_get(tg,id),0),a0,ops,
                s)))),fi,al,k6(al,blks,UM0{}),blks,CG{UM0{},UM0{},UM0{},UM0{},UM0{},UM0{}}),
            U32.to_nat(a),0,ac)),_ => ac))),ab5,fns,UM0{})
      +rc = opt_foldl0(~IrFn,~U32Map,~(f => +ac => opt_un_fn(U32Map,f,
        +fi => _ => _ => _ => esc => eff => is_m => blks => (+r = Bool.pick(U32,
          Bool.and(U32.is_ge(fi,3),Bool.and(Bool.not(esc),Bool.and(Bool.not(eff),Bool.not(is_m)))),jc(fi,blks,0),0);
        Bool.pick(U32Map,Bool.and(U32.is_ne(r,0),U32.is_lt(r,4294967295)),um_set(ac,fi,r),ac)))),fns,UM0{})
      +obs = opt_foldl3(~IrFn,~U32Map,~U32Map,~U32Map,~U32Map,
        ~(re => ca => rc0 => f => +ac => opt_un_fn(U32Map,f,+fi => _ => +ar => _ => _ => _ => _ => +blks =>
        low_if(U32Map,U32.is_ne(um_get(re,fi),0),_ => (+aaw = ay(blks,UM0{});
            qo(fi,aaw,dd(blks,UM0{}),ar,pq(aaw,ar,blks),ca,rc0,blks,ac)),_ => ac))),oz(fns),cand,rc,fns,UM0{})
      aat(List<&2,IrFn>,opt_foldl3(~IrFn,~U32Map,~U32Map,~U32Map,~C9,
        ~(bf => ca => ob => f => +p => opt_un_fn(C9,f,+fi => _ => +a => _ => _ => _ => _ => _ =>
          Bool.pick(C9,Bool.and(U32.is_zero(um_get(bf,fi)),Bool.and(U32.is_ge(a,1),U32.is_lt(a,30))),
            oh(fi,ca,ob,U32.to_nat(a),0,p),p))),ab5,cand,obs,fns,C9{UM0{},UM0{},UM0{},False{}}),
        pi1 => pa1 => pc1 => any => low_if(List<&2,IrFn>,any,_ => wz(p,opt_map_fns(G2{pi1,pa1,pc1},fns)),_ => fns))
def qg(ct: CY,fns: List<&2,IrFn>) -> List<&2,IrFn>:
  CY{cf,cn} = ct
  opt_map_fns(FQ{cf,cn},fns)
def aav(ip: CR,fns: List<&2,IrFn>) -> List<&2,IrFn>:
  CR{r,p,_} = ip
  opt_map_fns(FMMid{},opt_map_fns(EW{r,p},fns))
def qu(+small: Bool,fns3: List<&2,IrFn>,ip1: CR) -> List<&2,IrFn>:
  CR{ret1,psc1,_} = ip1
  opt_map_fns(FMLocal{small,ret1,psc1},fns3)
def h7(sc: Bool,leaf: Bool,mo: U32,mb: U32,bud: U32,+fns: List<&2,IrFn>) -> List<&2,IrFn>:
  opt_map_fns(FMMid{},opt_map_fns(FMInl{False{},False{},bud,l6(sc,leaf,mo,mb,fns,InlBank{UM0{},RVEmpty{}})},fns))
def oy(acp: CY,sc: Bool,leaf: Bool,mo: U32,mb: U32,bud: U32,+fns: List<&2,IrFn>) -> List<&2,IrFn>:
  opt_map_fns(FMMid{},qg(acp,opt_map_fns(FMInl{False{},False{},bud,l6(sc,leaf,mo,mb,fns,InlBank{UM0{},RVEmpty{}})},
    fns)))
def ti(fuel: Nat,+fns: List<&2,IrFn>) -> List<&2,IrFn>:
  match fuel:
    case 0n: fns
    case 1n+p:
      +p1 = p
      +pl0 : CB<U32Map,RaVec<AW>,Bool> = CB{UM0{},RVEmpty{},False{}}
      cq(U32Map,RaVec<AW>,Bool,List<&2,IrFn>,l3(mh(fns,UM0{}),fns,pl0),has => tr => any => low_if(List<&2,IrFn>,any,
          _ => ti(p1,opt_map_fns(FMMid{},opt_mapl2(~IrFn,~U32Map,~RaVec<AW>,~IrFn,
            ~(+h => +t => f => opt_un_fn(IrFn,f,+fi => +nm => +ar => +nr => +es => +ef => +im => +bs =>
              opt_un_fn(IrFn,low_if(IrFn,U32.is_ne(um_get(h,fi),0),
                _ => qs(ra_vec_get(AW,6n,EZ{},fi,t),fi,nm,ar,nr,es,ef,im,bs),_ => IrFn{fi,nm,ar,nr,es,ef,im,bs}),
                +fi2 => nm2 => +a2 => nr2 => es2 => ef2 => im2 => b2 => g4(fi2,nm2,a2,es2,ef2,im2,
                    i4(FY{fi2,h,t},b2,B9{Nil{},U32.max(nr2,a2)}))))),has,tr,fns))),_ => fns))
def aan(small: Bool,+fns: List<&2,IrFn>) -> List<&2,IrFn>:
  match small:
    case True{}:
      +acp = vk(fns)
      +ret0 = opt_foldl0(~IrFn,~U32Map,~(f => +ac => opt_un_fn(U32Map,f,
        +fi => _ => +a => _ => _ => _ => _ => +bl => Bool.pick(U32Map,
        Bool.and(U32.is_ge(fi,3),gq(fi,ac,f8(True{},ac,UM0{},fi,a,bl),bl,False{})),um_set(ac,fi,1),ac))),fns,UM0{})
      +fns0 = opt_map_fns(GA{},qu(True{},fns,m4(True{},fns,ret0)))
      +fns2 = h7(False{},True{},224,40,64,h7(False{},True{},160,24,64,
          h7(False{},True{},128,20,64,oy(acp,False{},True{},64,16,64,fns0))))
      +fns3d = h7(True{},False{},512,64,48,h7(True{},False{},512,64,48,
          h7(True{},False{},512,64,48,oy(acp,False{},False{},160,28,48,fns2))))
      +fns3e = opt_map_fns(GA{},opt_map_fns(FMMid{},qg(acp,h7(False{},False{},32,4,16,
              h7(False{},True{},224,40,64,oy(acp,True{},False{},512,64,48,fns3d))))))
      +fns4a = opt_map_fns(FV{},wz(6n,fns3e))
      +fns4b = opt_map_fns(FMMid{},
        opt_map_fns(FMInl{False{},False{},4,i5(False{},fns4a,InlBank{UM0{},RVEmpty{}})},fns4a))
      +fns4c = opt_map_fns(FMMid{},
        opt_map_fns(FMInl{True{},False{},4,i5(False{},fns4b,InlBank{UM0{},RVEmpty{}})},fns4b))
      +fns4 = ti(2n,opt_map_fns(FMMid{},opt_map_fns(FMMsroa{},opt_map_fns(FMMid{},
            opt_map_fns(FMInl{True{},True{},4,i5(True{},fns4c,InlBank{UM0{},RVEmpty{}})},fns4c)))))
      +fns5 = opt_map_fns(F5{},opt_map_fns(EB{},qu(True{},fns4,m4(True{},fns4,ret0))))
      +ip6 = m4(True{},fns5,ret0)
      +fns6 = opt_map_fns(FMMid{},opt_map_fns(EB{},qu(True{},fns5,ip6)))
      opt_map_fns(GK{},aav(ip6,fns6))
    case False{}: opt_map_fns(FMTcoLarge{},opt_map_fns(FMLocal{False{},UM0{},UM0{}},fns))
def b5k_opt(prog: IrProg) -> IrProg:
  match prog:
    case IrProg{+fns,ctors,statics,main_fid,main_pure,effects,show_desc,show_names}:
      IrProg{aan(U32.is_le(b5k_list_len(IrFn,fns),384),fns),ctors,statics,main_fid,main_pure,effects,
        show_desc,show_names}
