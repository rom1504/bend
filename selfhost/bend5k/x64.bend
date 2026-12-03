# bend5k/x64.bend — Direct x86-64 Codegen (-O0 Stack-Slot & -O2 RegAlloc, SysV AMD64 + P111 v11102)
# Regs: %rdi=state, %rsi/%rdx/%rcx/%r8/%r9=args0..4, %rax=ret; frame=[saved_callee|state|spills|128B scratch]
def fc(a:Nat,k:U32,m:RaVec<U32>)->U32: ra_vec_get(U32,a,0,k,m)
def xbk(a:Nat,k:U32,m:RaVec<Bool>)->Bool: ra_vec_get(Bool,a,False{},k,m)
def y2(a:Nat,k:U32,v:U32,m:RaVec<U32>)->RaVec<U32>: ra_vec_set(U32,a,k,v,m)
def xbc(a:Nat,k:U32,m:RaVec<Bool>)->RaVec<Bool>: ra_vec_set(Bool,a,k,True{},m)
def xrb(-R:Type,b:Maybe<&2,IrBlock>,c:U32->R,d:U32->List<&2,IrOp>->IrTerm->R)->R:
  match b:
    case None{}: c(0)
    case Some{IrBlock{e,a,f}}: d(e,a,f)
def em(i:X64Inst,a:List<&2,X64Inst>)->List<&2,X64Inst>: Con{i,a}
def g0(c:Bool,x:List<&2,X64Inst>,t:List<&2,X64Inst>->List<&2,X64Inst>,f:List<&2,X64Inst>->List<&2,
  X64Inst>)->List<&2,X64Inst>:
  match c:
    case True{}: t(x)
    case False{}: f(x)
def xh6(c:Bool,a:Nat,v:U32,m:RaVec<Bool>)->RaVec<Bool>: ra_vec_set_if(Bool,a,c,v,True{},m)
def xbi(-A:Data,-B:Data,c:Bool,x:A,t:A->B,f:A->B)->B:
  match c:
    case True{}: t(x)
    case False{}: f(x)
def vh(c:Bool,x:List<&2,X64Inst>,f:List<&2,X64Inst>->List<&2,X64Inst>)->List<&2,X64Inst>:
  match c:
    case True{}: f(x)
    case False{}: x
type XL is Data:
  XL{ha:U32,dp:U32,mk:U32,sc:Bool}
type Xp is Data:
  Xp{bpm:U32,bm:RaVec<U32>}
type XQ is Data:
  XQ{r0:U32,dv0:U32,vs0:List<&2,U32>,r1:U32,dv1:U32,vs1:List<&2,U32>}
def xms(a:XQ)->U32:
  XQ{b,_,_,_,_,_}=a
  b
def xmt(a:XQ)->U32:
  XQ{_,_,_,b,_,_}=a
  b
def xkl(g:XQ,a:U32,b:U32)->XQ:
  XQ{_,c,d,_,e,f}=g
  XQ{a,c,d,b,e,f}
type XG is Data:
  XG{m0:U32,r0:U32,m1:U32,r1:U32,t0c:U32,t0t:U32,t0e:U32,t0d:Bool,hl:XQ}
type X0 is Data:
  X0{csm:U32,map:RaVec<U32>,cur_fid:U32,cur_r2:U32,u2p:U32,u2o0:U32,u2o1:U32}
type X64R2Scan is Data:
  X64R2Scan{ret2:RaVec<U32>,u2p:RaVec<U32>}
type XI is Data:
  XI{is_leaf:Bool,hi_used:RaVec<Bool>,is_sc:RaVec<U32>,num_use:RaVec<Bool>,arr_org:RaVec<U32>,
    ha0:XL,ha1:XL,ha2:XL,hax:List<&2,XL>,no_chk:Bool,lbase:U32,cval:RaVec<U32>,cmat:RaVec<Bool>,
    r2:X0,hmag:XG,bor:Xp}
def xe9()->XI: XI{False{},RVEmpty{},RVEmpty{},RVEmpty{},RVEmpty{},XL{0,0,0,False{}},XL{0,0,0,False{
  }},XL{0,0,0,False{}},Nil{},False{},0,RVEmpty{},RVEmpty{},X0{0,RVEmpty{},0,0,0,0,0},XG{0,0,0,0,0,0,
  0,False{},XQ{0,0,Nil{},0,0,Nil{}}},Xp{0,RVEmpty{}}}
type XB is Data:
  XB{is_o2:Bool,reg_map:RaVec<U32>,vd:Nat,spill_base:U32,state_disp:U32,mem_reg:U32,mem_disp:U32,
    frame:U32,used_callee:List<&2,U32>,heap_off:U32,meta:XI}
def xdd(a:XB)->Nat:
  XB{_,_,b,_,_,_,_,_,_,_,_}=a
  b
def xep(a:XB,b:U32)->Bool:
  match a:
    case XB{False{},_,_,_,_,_,_,_,_,_,_}: True{}
    case XB{True{},_,c,_,_,_,_,_,_,_,XI{_,d,_,_,_,_,_,_,_,_,_,_,_,_,_,_}}: xbk(c,b,d)
def xf8(a:XB,v:U32)->U32:
  match a:
    case XB{True{},_,b,_,_,_,_,_,_,_,XI{_,_,c,_,_,_,_,_,_,_,_,_,_,_,_,_}}: fc(b,v,c)
    case _: 0
def xkm(a:XB,v:U32)->Bool:
  +s=xf8(a,v)
  Bool.and(U32.is_ge(s,1),U32.is_le(s,2))
def xfa(a:XB,v:U32)->Bool:
  match a:
    case XB{True{},_,b,_,_,_,_,_,_,_,XI{_,_,_,c,_,_,_,_,_,_,_,_,_,_,_,_}}: xbk(b,v,c)
    case _: False{}
def xcq(+a:U32,b:List<&2,XL>)->XL:
  match b:
    case Nil{}: XL{0,0,0,False{}}
    case Con{XL{+h,c,d,e},t}: Bool.pick(XL,Bool.and(U32.is_ne(h,0),U32.is_eq(a,h)),XL{h,c,d,e},
      xcq(a,t))
def xdx(b:XB,a:U32)->XL:
  match b:
    case XB{True{},_,g,_,_,_,_,_,_,_,XI{_,_,_,_,h,c,d,e,f,_,_,_,_,_,_,_}}: xcq(fc(g,a,h),Con{c,
      Con{d,Con{e,f}}})
    case _: XL{0,0,0,False{}}
def xho(-R:Type,h:XL,k:U32->U32->Bool->R)->R:
  XL{_,a,b,c}=h
  k(a,b,c)
def xak(b:Bool,c:XB,a:U32)->U32: xho(U32,xdx(c,a),d=>e=>_=>Bool.pick(U32,b,d,e))
def xbl(a:XB)->Bool:
  XB{b,_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,c,_,_,_,_,_,_}}=a
  Bool.and(b,c)
def xjb(+e:U32)->Bool: Bool.and(U32.is_gt(e,0),U32.is_lt(e,4294967295))
def hd(b:XB,a:RaVec<U32>,+v:U32)->U32:
  match b:
    case XB{True{},_,+c,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,f,_,_,_,_}}:
      +d=fc(c,v,a)
      +e=fc(c,v,f)
      Bool.pick(U32,U32.is_ne(d,0),d,Bool.pick(U32,xjb(e),e,0))
    case _: 0
def xnl(a:XB,+v:U32)->Bool:
  match a:
    case XB{True{},_,+b,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,c,d,_,_,_}}: Bool.and(xjb(fc(b,v,c)),
      Bool.not(xbk(b,v,d)))
    case _: False{}
def xdw(a:XB)->U32:
  XB{c,_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,X0{b,_,_,_,_,_,_},_,_}}=a
  Bool.pick(U32,c,U32.and(b,15),0)
def xon(a:XB)->Bool:
  XB{c,_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,X0{b,_,_,_,_,_,_},_,_}}=a
  Bool.and(c,U32.is_zero(U32.and(b,16)))
def xey(b:XB,+a:U32)->Bool:
  XB{e,_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,X0{c,_,d,_,_,_,_},_,_}}=b
  Bool.and(e,Bool.or(Bool.and(U32.is_zero(U32.and(c,16)),U32.is_le(a,8)),Bool.and(U32.is_ne(d,0),
    U32.is_le(a,4))))
def xk6(b:XB,+a:U32)->U32:
  match b:
    case XB{True{},_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,X0{_,c,_,_,_,_,_},_,_}}:
      Bool.pick(U32,U32.is_lt(a,65536),fc(8n,a,c),0)
    case _: 0
def xnm(a:XB,+m:U32)->U32:
  match a:
    case XB{True{},_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,_,XG{d,+b,e,+c,_,_,_,_,_},_}}:
      Bool.pick(U32,Bool.and(U32.is_ne(b,0),U32.is_eq(m,d)),b,Bool.pick(U32,Bool.and(U32.is_ne(c,0),
      U32.is_eq(m,e)),c,0))
    case _: 0
def xnn(c:List<&2,U32>,d:List<&2,U32>)->Bool:
  match c d:
    case Nil{} Nil{}: True{}
    case Con{a,e} Con{b,f}: Bool.and(U32.is_eq(a,b),xnn(e,f))
    case _ _: False{}
def xk8(b:XB,+g:U32,+a:List<&2,U32>)->U32:
  match b:
    case XB{True{},_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,_,XG{_,_,_,_,_,_,_,_,XQ{+h,c,d,+i,
      e,f}},_}}: Bool.pick(U32,Bool.and(U32.is_ne(h,0),Bool.and(U32.is_eq(g,c),xnn(a,d))),h,
      Bool.pick(U32,Bool.and(U32.is_ne(i,0),Bool.and(U32.is_eq(g,e),xnn(a,f))),i,0))
    case _: 0
def xdy(b:XB,v:U32)->Bool:
  match b:
    case XB{True{},_,c,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,_,_,Xp{+a,d}}}: Bool.and(
      U32.is_ne(a,0),U32.is_ne(U32.and(fc(c,v,d),a),0))
    case _: False{}
def xaz(a:List<&2,U32>,n:Nat)->U32: low_nth(U32,n,4294967295,a)
def x64_heap_off(a:List<&2,U32>)->U32: U32.add(51413504,U32.and(U32.add(b5k_u32_list_len(a),127),
  U32.sub(0,128)))
def xfb(+i:U32)->U32: Bool.pick(U32,U32.is_eq(i,0),6,Bool.pick(U32,U32.is_eq(i,1),2,Bool.pick(U32,
  U32.is_eq(i,2),1,Bool.pick(U32,U32.is_eq(i,3),8,9))))
def xh7(+a:U32)->U32: Bool.pick(U32,U32.is_eq(a,0),4,Bool.pick(U32,U32.is_eq(a,1),5,Bool.pick(U32,
  U32.is_eq(a,2),2,Bool.pick(U32,U32.is_eq(a,3),6,Bool.pick(U32,U32.is_eq(a,4),7,3)))))
def x64_align16(n:U32)->U32: U32.and(U32.add(n,15),U32.sub(0,16))
def x64_seg_sym(a:U32)->String: String.append("p111_seg_",b5k_u32_to_str(a))
def x64_build_fn_map_go(b:List<&2,IrFn>,m:RaVec<String>)->RaVec<String>: opt_foldl0(~IrFn,
  ~RaVec<String>,~(f=>c=>opt_un_fn(RaVec<String>,f,d=>a=>_=>_=>_=>_=>_=>_=>ra_vec_set(String,9n,d,
  String.append("$direct.",a),c))),b,m)
def xai(a:RaVec<String>,+b:U32)->String: ra_vec_get(String,9n,String.append("$direct.",
  b5k_u32_to_str(b)),b,a)
def vx(a:Bool,b:X64Inst,+c:List<&2,X64Inst>)->List<&2,X64Inst>: Bool.pick(List<&2,X64Inst>,a,Con{b,
  c},c)
def jn(a:XB,v:U32)->U32:
  match a:
    case XB{False{},_,_,_,_,_,_,_,_,_,_}: U32.add(100,v)
    case XB{True{},b,c,_,_,_,_,_,_,_,_}: fc(c,v,b)
def xaa(a:XB,b:U32)->U32:
  XB{_,_,_,c,_,_,_,_,_,_,_}=a
  U32.sub(0,U32.add(c,U32.mul(U32.sub(b,100),8)))
def xbh(a:XB)->Bool:
  XB{b,_,_,_,_,_,_,_,_,_,_}=a
  b
def zv(a:U32)->Bool: U32.is_lt(a,20)
def xa2(+a:U32)->Bool: Bool.and(U32.is_ge(a,20),U32.is_lt(a,100))
def xfc(+b:U32,a:U32)->U32: Bool.pick(U32,zv(b),b,a)
def xhp(a:XB,v:U32)->U32: xfc(jn(a,v),0)
def xmu(d:Bool,e:Bool,f:Bool,g:Bool,h:XB,b:U32,c:U32,a:List<&2,X64Inst>)->List<&2,X64Inst>:
  match d e f g:
    case True{} True{} _ _: Con{XLoad{b,5,xaa(h,c)},a}
    case False{} True{} _ _: Con{XStore{5,xaa(h,c),b},a}
    case True{} False{} True{} _: Con{XCvt{3,b,U32.sub(c,20)},a}
    case False{} False{} True{} _: Con{XCvt{2,U32.sub(c,20),b},a}
    case _ False{} False{} True{}: a
    case True{} False{} False{} False{}: Con{XMovRR{b,c},a}
    case False{} False{} False{} False{}: Con{XMovRR{c,b},a}
def gp(+b:XB,+c:U32,v:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  +a=jn(b,v)
  xmu(True{},U32.is_ge(a,100),xa2(a),U32.is_eq(a,c),b,c,a,d)
def kd(+b:XB,v:U32,+c:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  +a=jn(b,v)
  xmu(False{},U32.is_ge(a,100),xa2(a),U32.is_eq(a,c),b,c,a,d)
def xoo(+a:Bool,e:Bool,f:Bool,g:XB,+b:U32,+c:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  match a e f:
    case True{} True{} _: Con{XXmmLoad{b,5,xaa(g,c)},d}
    case False{} True{} _: Con{XXmmStore{5,xaa(g,c),b},d}
    case _ False{} True{}:
      +h=U32.sub(c,20)
      vx(U32.is_ne(h,b),XXmmRR{7,Bool.pick(U32,a,b,h),Bool.pick(U32,a,h,b)},d)
    case True{} False{} False{}: Con{XCvt{2,b,c},d}
    case False{} False{} False{}: Con{XCvt{3,c,b},d}
def xh8(+b:XB,c:U32,v:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  +a=jn(b,v)
  xoo(True{},U32.is_ge(a,100),xa2(a),b,c,a,d)
def xop(+b:XB,v:U32,c:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  +a=jn(b,v)
  xoo(False{},U32.is_ge(a,100),xa2(a),b,c,a,d)
def xa7(+d:XB,e:U32,+c:U32,f:List<&2,X64Inst>)->List<&2,X64Inst>:
  +b=jn(d,e)
  g0(U32.is_ge(b,100),f,a=>Con{XStore{5,xaa(d,b),0},Con{XMovRI32{0,c},a}},a=>g0(xa2(b),a,h=>
    g0(U32.is_zero(c),h,i=>Con{XXmmRR{6,U32.sub(b,20),U32.sub(b,20)},i},i=>Con{XCvt{2,U32.sub(b,20),
    0},Con{XMovRI32{0,c},i}}),h=>Con{XMovRI32{b,c},h}))
def xoq(+c:XB,+g:U32,+e:U32,h:List<&2,X64Inst>)->List<&2,X64Inst>:
  +b=jn(c,g)
  +d=jn(c,e)
  g0(U32.is_eq(hd(c,RVEmpty{},e),1),h,a=>xa7(c,g,0,a),a=>vh(U32.is_ne(b,d),a,k=>g0(U32.is_ge(b,100),
    k,i=>g0(U32.is_ge(d,100),i,f=>Con{XStore{5,xaa(c,b),0},Con{XLoad{0,5,xaa(c,d)},f}},f=>
    Con{Bool.pick(X64Inst,xa2(d),XXmmStore{5,xaa(c,b),U32.sub(d,20)},XStore{5,xaa(c,b),d}),f}),i=>
    g0(xa2(b),i,f=>xh8(c,U32.sub(b,20),e,f),f=>gp(c,b,e,f)))))
def xbj(a:XB,b:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>:
  XB{_,_,_,_,d,_,_,_,_,_,_}=a
  Con{XLoad{b,5,d},c}
def xk9(c:XB,+b:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  XB{_,_,_,_,h,+f,+g,_,_,_,_}=c
  g0(U32.is_ne(f,0),d,a=>Con{XMovRR{b,f},a},a=>g0(U32.is_ne(g,0),a,e=>Con{XLoad{b,5,g},e},e=>
    Con{XLoad{b,b,0},Con{XLoad{b,5,h},e}}))
def xbq(+b:Bool,+e:XB,j:List<&2,U32>,+h:U32,i:List<&2,X64Inst>)->List<&2,X64Inst>:
  match j:
    case Nil{}: i
    case Con{+v,t}:
      +f=U32.mul(h,8)
      +c=jn(e,v)
      +d=xa2(c)
      xbq(b,e,t,U32.add(h,1),g0(b,i,a=>g0(d,a,g=>em(XXmmStore{4,f,U32.sub(c,20)},g),g=>em(XStore{4,
        f,0},gp(e,0,v,g))),a=>g0(d,a,g=>em(XXmmLoad{U32.sub(c,20),4,f},g),g=>kd(e,v,0,em(XLoad{0,4,
        f},g)))))
def xcr(+c:XB,n:Nat,+b:U32,e:List<&2,X64Inst>)->List<&2,X64Inst>:
  match n:
    case 0n: e
    case 1n+p:
      +f=jn(c,b)
      xcr(c,p,U32.add(b,1),g0(U32.is_lt(b,5),e,a=>kd(c,b,Bool.pick(U32,xbh(c),Bool.pick(U32,
        U32.is_eq(b,0),6,Bool.pick(U32,U32.is_eq(b,1),2,Bool.pick(U32,U32.is_eq(b,2),1,Bool.pick(
        U32,U32.is_eq(b,3),0,7)))),xfb(b)),a),a=>g0(xa2(f),a,g=>Con{XXmmLoad{U32.sub(f,20),5,
        U32.add(16,U32.mul(U32.sub(b,5),8))},g},g=>kd(c,b,0,Con{XLoad{0,5,U32.add(16,U32.mul(
        U32.sub(b,5),8))},g}))))
def xb1(+c:XB,e:List<&2,U32>,+a:U32,b:Bool,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  match e b:
    case Nil{} _: d
    case _ False{}: d
    case Con{v,t} True{}: xb1(c,t,U32.add(a,1),U32.is_lt(U32.add(a,1),5),gp(c,Bool.pick(U32,xbh(c),
      Bool.pick(U32,U32.is_eq(a,0),6,Bool.pick(U32,U32.is_eq(a,1),2,Bool.pick(U32,U32.is_eq(a,2),1,
      Bool.pick(U32,U32.is_eq(a,3),0,7)))),xfb(a)),v,d))
def xc5(+e:XB,+g:String,+f:List<&2,U32>,i:List<&2,X64Inst>)->List<&2,X64Inst>:
  +b=b5k_u32_list_len(f)
  +h=U32.is_eq(U32.and(U32.sub(b,5),1),1)
  g0(U32.is_gt(b,5),i,a=>Con{XAddRsp{U32.mul(U32.add(U32.sub(b,5),Bool.to_u32(h)),8)},em(XCallSym{
    g},xbj(e,7,vh(xbh(e),xb1(e,f,0,True{},opt_foldl(~U32,~XB,~List<&2,X64Inst>,~(c=>v=>k=>Con{XPush{
    0},gp(c,0,v,k)}),e,b5k_list_rev(U32,low_drop(U32,5n,f)),vx(h,XSubRsp{8},a))),j=>vx(U32.is_ge(b,
    5),XMovRR{9,7},vx(U32.is_ge(b,4),XMovRR{8,0},j)))))},a=>Con{XCallSym{g},xbj(e,7,vh(xbh(e),xb1(e,
    f,0,True{},a),j=>vx(U32.is_ge(b,5),XMovRR{9,7},vx(U32.is_ge(b,4),XMovRR{8,0},j))))})
def xc6(+a:U32,b:List<&2,X64Inst>)->List<&2,X64Inst>: Con{XShift{9,a,32,False{}},Con{XShift{8,a,32,
  False{}},b}}
def xef(+a:U32,b:List<&2,X64Inst>)->List<&2,X64Inst>: Con{XShift{9,a,24,False{}},Con{XShift{8,a,24,
  False{}},b}}
def xdm(b:Bool,c:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>: vh(b,d,a=>xc6(c,a))
def xqk(c:Bool,+d:U32,+b:U32,a:List<&2,X64Inst>)->List<&2,X64Inst>:
  match d:
    case 2: xdm(c,0,Con{XMul{0,1},a})
    case 3: em(XLabel{b},em(XDiv{1,False{}},em(XMovRI32{2,0},em(XMovRR{0,2},em(XJcc{4,b},em(XTestRR{
      1,1},em(XMovRI32{0,0},em(XMovRR{2,0},a))))))))
    case 4: xc6(0,em(XLabel{b},em(XMovRR{0,2},em(XDiv{1,False{}},em(XMovRI32{2,0},em(XJcc{4,b},
      em(XTestRR{1,1},a)))))))
    case 8: xdm(c,0,Con{XShift{8,0,0,True{}},a})
    case 9: Con{XShift{9,0,0,True{}},a}
    case _: xdm(Bool.and(c,U32.is_le(d,1)),0,Con{XAluRR{d,0,1},a})
def xas(+a:U32)->Bool: Bool.or(U32.is_le(a,1),Bool.and(U32.is_ge(a,5),U32.is_le(a,7)))
def xa8(c:XB,+b:U32,+v:U32,d:U32,e:List<&2,X64Inst>)->List<&2,X64Inst>: g0(U32.is_eq(d,U32.add(v,
  1)),e,a=>vx(U32.is_ne(b,0),XXmmRR{7,b,0},a),a=>xh8(c,b,v,a))
def xla(s:Bool,h:Bool,+c:XB,t:U32,+r:U32,+g:U32,+m:U32,+k:U32,+f:U32,+b:U32,+d:U32,o:List<&2,
  X64Inst>)->List<&2,X64Inst>:
  match s:
    case True{}:
      +e=U32.sub(r,10)
      +i=xa2(b)
      +l=U32.sub(k,20)
      +v=U32.is_eq(d,U32.add(m,1))
      +p=xa2(f)
      g0(U32.is_eq(f,b),o,a=>em(XXmmRR{e,l,l},xa8(c,l,g,d,a)),a=>g0(U32.is_ne(k,b),a,q=>em(XXmmRR{e,
        l,Bool.pick(U32,i,U32.sub(b,20),Bool.pick(U32,v,0,1))},vh(Bool.not(Bool.or(i,v)),xa8(c,l,g,
        d,q),u=>xh8(c,1,m,u))),q=>g0(Bool.or(U32.is_eq(r,10),U32.is_eq(r,12)),q,j=>em(XXmmRR{e,l,
        Bool.pick(U32,p,U32.sub(f,20),1)},vh(Bool.not(p),j,u=>xa8(c,1,g,d,u))),j=>em(XXmmRR{7,l,0},
        em(XXmmRR{e,0,l},xa8(c,0,g,d,j))))))
    case False{}:
      +i=xa2(b)
      vh(Bool.not(h),g0(U32.is_eq(f,b),o,j=>em(XXmmRR{U32.sub(r,10),0,0},xa8(c,0,g,d,j)),j=>
        em(XXmmRR{U32.sub(r,10),0,Bool.pick(U32,i,U32.sub(b,20),1)},xa8(c,0,g,d,vh(Bool.not(i),j,w=>
        xa8(c,1,m,d,w))))),j=>xop(c,t,0,j))
def xme(i:Bool,d:Bool,+b:XB,+f:U32,+g:U32,l:U32,m:U32,+c:U32,o:U32,+e:U32,p:U32,j:List<&2,
  X64Inst>)->List<&2,X64Inst>:
  match i d:
    case True{} _:
      +r=zv(e)
      xdm(Bool.and(xep(b,f),U32.is_le(g,2)),c,em(Bool.pick(X64Inst,U32.is_eq(g,2),XMul{c,Bool.pick(
        U32,r,e,1)},XAluRR{g,c,Bool.pick(U32,r,e,1)}),vh(Bool.not(r),gp(b,c,l,j),k=>gp(b,1,m,k))))
    case False{} True{}: xdm(Bool.and(xep(b,f),U32.is_zero(g)),c,em(XAluRR{g,c,o},j))
    case False{} False{}:
      +h=Bool.and(xbh(b),Bool.and(zv(e),Bool.or(xas(g),U32.is_eq(g,2))))
      kd(b,f,0,g0(h,vh(Bool.not(h),gp(b,0,l,j),k=>gp(b,1,m,k)),a=>xdm(Bool.and(xep(b,f),U32.is_le(g,
        2)),0,em(Bool.pick(X64Inst,U32.is_eq(g,2),XMul{0,e},XAluRR{g,0,e}),a)),a=>xqk(xep(b,f),g,p,
        a)))
type Xt is Data:
  Xt{m:U32,s:U32,add1:Bool}
def xh9(n:Nat,+d:U32,+a:U32,+q:U32)->Xt:
  match n:
    case 0n: Xt{q,a,False{}}
    case 1n+p: xh9(p,d,Bool.pick(U32,U32.is_ge(U32.shln(a,1n),d),U32.sub(U32.shln(a,1n),d),U32.shln(
      a,1n)),Bool.pick(U32,U32.is_ge(U32.shln(a,1n),d),U32.or(U32.shln(q,1n),1),U32.shln(q,1n)))
def xos(b:Xt,+d:U32,+k:U32)->Xt:
  Xt{+q,+a,_}=b
  Bool.pick(Xt,U32.is_le(U32.sub(d,a),U32.shln(1,U32.to_nat(k))),Xt{U32.add(q,1),U32.add(32,k),
    False{}},Xt{U32.add(Bool.pick(U32,U32.is_ge(U32.shln(a,1n),d),U32.or(U32.shln(q,1n),1),U32.shln(
    q,1n)),1),U32.add(k,1),True{}})
def xqb(+d:U32)->Xt: xos(xh9(32n,d,U32.shln(1,U32.to_nat(U32.from_nat(U32.log2(d)))),0),d,
  U32.from_nat(U32.log2(d)))
def xgz(+c:U32)->Bool: Bool.and(U32.is_gt(c,0),U32.is_zero(U32.and(c,U32.sub(c,1))))
def xjx(+c:U32)->Bool: Bool.or(U32.is_le(c,1),Bool.or(xgz(c),Bool.or(U32.is_eq(c,3),Bool.or(
  U32.is_eq(c,5),Bool.or(U32.is_eq(c,9),U32.is_eq(c,10))))))
def xmf(+b:XB,+d:U32,+g:U32,+e:U32,+c:U32,+f:List<&2,X64Inst>)->List<&2,X64Inst>:
  match c:
    case 0: xa7(b,d,0,f)
    case 1:
      +a=xfc(e,0)
      kd(b,d,a,xdm(xep(b,d),a,gp(b,a,g,f)))
    case 10:
      +a=xfc(e,0)
      kd(b,d,a,xdm(xep(b,d),a,em(XShift{8,a,1,False{}},em(XMul{a,18},gp(b,a,g,f)))))
    case _:
      +a=xfc(e,0)
      +h=Bool.pick(U32,U32.is_eq(c,3),17,Bool.pick(U32,U32.is_eq(c,5),18,Bool.pick(U32,U32.is_eq(c,
        9),19,0)))
      kd(b,d,a,xdm(xep(b,d),a,em(Bool.pick(X64Inst,U32.is_ne(h,0),XMul{a,h},XShift{8,a,U32.from_nat(
        U32.log2(c)),False{}}),gp(b,a,g,f))))
def xia(d:Bool,+e:XB,+f:U32,+h:U32,+c:U32,j:List<&2,X64Inst>)->List<&2,X64Inst>:
  match d:
    case True{}:
      +b=xfc(jn(e,f),2)
      +k=Bool.pick(U32,U32.is_eq(c,3),17,Bool.pick(U32,U32.is_eq(c,5),18,Bool.pick(U32,U32.is_eq(c,
        9),19,0)))
      kd(e,f,b,em(XAluRR{1,b,0},gp(e,b,h,g0(U32.is_ne(k,0),j,a=>em(XMul{0,k},a),a=>g0(Bool.and(
        U32.is_ge(c,3),xgz(U32.sub(c,1))),a,i=>em(XAluRR{0,0,1},em(XShift{8,0,U32.from_nat(U32.log2(
        U32.sub(c,1))),False{}},em(XMovRR{1,0},i))),i=>em(XMul{0,1},em(XMovRI32{1,c},i)))))))
    case False{}: kd(e,f,0,j)
def xg2(b:Bool,+e:XB,+g:U32,+f:U32,+c:U32,j:Xt,h:List<&2,X64Inst>)->List<&2,X64Inst>:
  Xt{+m,s,+d}=j
  +i=xnm(e,m)
  xia(b,e,g,f,c,em(XShift{9,0,s,False{}},vh(d,g0(U32.is_ne(i,0),vx(d,XMovRR{2,0},gp(e,0,f,h)),a=>
    em(XMul{0,i},a),a=>em(XMul{0,1},em(XMovRI32{1,m},a))),a=>em(XAluRR{0,0,2},em(XShift{9,0,32,
    False{}},a)))))
def xmg(+a:XB,s:Bool,o:Bool,t:RaVec<U32>,+i:RaVec<U32>,x:U32,+f:U32,+g:U32,+h:U32,+m:U32,y:U32,
  w:List<&2,X64Inst>)->List<&2,X64Inst>:
  match s:
    case True{}:
      +d=jn(a,f)
      +la=Bool.pick(U32,Bool.and(xbh(a),U32.is_eq(g,13)),fc(xdd(a),h,i),0)
      +rb=Bool.pick(U32,U32.is_ne(la,0),fc(xdd(a),m,i),0)
      g0(U32.is_ne(rb,0),w,v=>xa7(a,f,opt_fdiv_bits(U32.sub(la,1),U32.sub(rb,1)),v),v=>xla(xa2(d),o,
        a,f,g,h,m,d,jn(a,h),jn(a,m),x,v))
    case False{}:
      +d=jn(a,f)
      +l=jn(a,h)
      +j=jn(a,m)
      +rc=hd(a,t,m)
      +e=U32.is_ne(rc,0)
      +c=U32.sub(rc,1)
      +k=Bool.and(e,xas(g))
      +p=Bool.and(e,Bool.or(U32.is_eq(g,3),U32.is_eq(g,4)))
      +b=xfc(d,0)
      +q=Bool.and(xbh(a),zv(d))
      g0(Bool.or(k,Bool.and(e,Bool.and(U32.is_ge(g,8),U32.is_lt(c,64)))),w,z=>kd(a,f,b,xdm(Bool.and(
        xep(a,f),Bool.or(U32.is_le(g,1),U32.is_eq(g,8))),b,em(Bool.pick(X64Inst,k,XAluRI{g,b,c},
        XShift{g,b,c,False{}}),gp(a,b,h,z)))),z=>g0(Bool.and(e,Bool.and(U32.is_eq(g,2),xjx(c))),z,
        v=>xmf(a,f,h,d,c,v),v=>g0(Bool.and(p,xgz(c)),v,a3=>kd(a,f,b,em(Bool.pick(X64Inst,U32.is_eq(
        g,3),XShift{9,b,U32.from_nat(U32.log2(c)),False{}},XAluRI{5,b,U32.sub(c,1)}),gp(a,b,h,a3))),
        a3=>g0(Bool.and(p,U32.is_ge(c,3)),a3,a4=>xg2(U32.is_eq(g,4),a,f,h,c,xqb(c),a4),a4=>
        xme(Bool.and(Bool.and(q,U32.is_ne(d,j)),Bool.or(xas(g),U32.is_eq(g,2))),Bool.and(Bool.and(q,
        Bool.and(zv(j),Bool.not(U32.is_ne(d,j)))),Bool.and(Bool.or(U32.is_zero(g),Bool.and(
        U32.is_ge(g,5),U32.is_le(g,7))),zv(l))),a,f,g,h,m,d,l,j,y,a4)))))
def xrl(+b:XB,j:RaVec<U32>,+f:U32,q:U32,+g:U32,i:List<&2,X64Inst>)->List<&2,X64Inst>:
  match q:
    case 0:
      +d=xhp(b,f)
      kd(b,f,d,xdm(xep(b,f),d,em(XMovRR{d,1},em(XAluRR{1,1,d},em(XMovRI32{1,0},gp(b,d,g,i))))))
    case 1:
      +d=xhp(b,f)
      kd(b,f,d,xc6(d,em(XAluRI{7,d,4294967295},gp(b,d,g,i))))
    case 2: kd(b,f,0,em(XAluRR{7,0,1},em(XMovRI32{1,2147483648},gp(b,0,g,i))))
    case 3:
      +h=jn(b,f)
      +e=jn(b,g)
      +k=Bool.and(xa2(h),xa2(e))
      vh(Bool.not(k),em(XXmmRR{4,Bool.pick(U32,k,U32.sub(h,20),0),Bool.pick(U32,k,U32.sub(e,20),0)},
        vh(Bool.not(k),i,m=>xh8(b,0,g,m))),a=>xop(b,f,0,a))
    case 4:
      +r=hd(b,j,g)
      +c=U32.sub(r,1)
      +h=jn(b,f)
      +e=jn(b,g)
      +o=xa2(h)
      +l=zv(e)
      g0(Bool.and(U32.is_ne(r,0),U32.is_le(c,65535)),i,a=>xa7(b,f,Bool.pick(U32,U32.is_zero(c),0,
        opt_fdiv_bits(c,1)),a),a=>vh(Bool.not(o),em(XCvt{0,Bool.pick(U32,o,U32.sub(h,20),0),
        Bool.pick(U32,l,e,0)},vh(Bool.not(l),a,s=>gp(b,0,g,s))),t=>xop(b,f,0,t)))
    case _:
      +e=jn(b,g)
      +p=xa2(e)
      kd(b,f,0,em(XCmov{5,0,2},em(XShift{9,1,32,False{}},em(XMovRR{1,0},em(XMovRI32{2,0},em(XCvt{1,
        0,Bool.pick(U32,p,U32.sub(e,20),0)},vh(Bool.not(p),i,m=>xh8(b,0,g,m))))))))
def xot(+a:U32,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match a:
    case 0: em(XAluRR{5,0,1},em(XSetcc{11,1},em(XSetcc{4,0},em(XMovRI32{1,0},em(XMovRI32{0,0},b)))))
    case 1: em(XAluRR{6,0,1},em(XSetcc{10,1},em(XSetcc{5,0},em(XMovRI32{1,0},em(XMovRI32{0,0},b)))))
    case _: em(XSetcc{Bool.pick(U32,Bool.or(U32.is_eq(a,2),U32.is_eq(a,4)),7,3),0},em(XMovRI32{0,0},
      b))
def xdn(d:Bool,i:Bool,+e:XB,+j:U32,g:U32,k:U32,+b:U32,h:U32,+c:U32,f:List<&2,X64Inst>)->List<&2,
  X64Inst>:
  match d i:
    case True{} _:
      +a=xfc(b,0)
      em(Bool.pick(X64Inst,Bool.and(U32.is_zero(c),U32.is_le(j,1)),XTestRR{a,a},XCmpRI{a,c}),gp(e,a,
        g,f))
    case False{} True{}: em(XCmpRR{b,h},f)
    case False{} False{}: em(XCmpRR{0,1},gp(e,1,k,gp(e,0,g,f)))
def xcs(+a:XB,b:RaVec<U32>,+g:U32,+f:U32,+e:U32,h:List<&2,X64Inst>)->List<&2,X64Inst>:
  +c=jn(a,f)
  +d=jn(a,e)
  +i=hd(a,b,e)
  xdn(U32.is_ne(i,0),Bool.and(zv(c),zv(d)),a,g,f,e,c,d,U32.sub(i,1),h)
def xdo(+b:XB,+k:U32,+f:U32,+g:U32,l:List<&2,X64Inst>)->List<&2,X64Inst>:
  +c=jn(b,f)
  +d=jn(b,g)
  +e=Bool.or(U32.is_eq(U32.sub(k,6),2),U32.is_eq(U32.sub(k,6),3))
  +i=xa2(c)
  +j=xa2(d)
  +o=Bool.pick(U32,j,U32.sub(d,20),1)
  em(XXmmRR{5,Bool.pick(U32,e,o,Bool.pick(U32,i,U32.sub(c,20),0)),Bool.pick(U32,e,Bool.pick(U32,i,
    U32.sub(c,20),0),o)},vh(Bool.not(j),vh(Bool.not(i),l,a=>xh8(b,0,f,a)),a=>xh8(b,1,g,a)))
def xby(+a:XB,d:RaVec<U32>,e:Bool,+j:U32,+f:U32,+k:U32,+g:U32,l:List<&2,X64Inst>)->List<&2,X64Inst>:
  match e:
    case True{}: kd(a,j,0,xot(U32.sub(f,6),xdo(a,f,k,g,l)))
    case False{}:
      +h=jn(a,k)
      +i=jn(a,g)
      +o=hd(a,d,g)
      +b=U32.is_ne(o,0)
      +m=Bool.and(xbh(a),Bool.and(zv(h),zv(i)))
      +c=Bool.pick(U32,Bool.or(b,m),xhp(a,j),0)
      kd(a,j,c,em(XSetcc{xh7(f),c},em(XMovRI32{c,0},xdn(b,m,a,f,k,g,h,i,U32.sub(o,1),l))))
def xg3(+r:U32)->Bool: Bool.or(U32.is_eq(r,10),U32.is_eq(r,11))
def xhq(h:XL,a:List<&2,X64Inst>)->List<&2,X64Inst>:
  XL{c,+b,d,_}=h
  vx(Bool.and(U32.is_ne(c,0),Bool.or(xg3(b),xg3(d))),XAluRR{7,b,b},a)
def xjc(b:XB,a:List<&2,X64Inst>)->List<&2,X64Inst>:
  match b:
    case XB{True{},_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,c,d,e,_,False{},_,_,_,_,_,_}}: xhq(e,xhq(d,xhq(c,
      a)))
    case _: a
def xad(+b:Bool,c:List<&2,U32>,d:List<&2,X64Inst>)->List<&2,X64Inst>: opt_foldl(~U32,~Bool,~List<&2,
  X64Inst>,~(e=>+r=>a=>Con{Bool.pick(X64Inst,e,XPush{r},XPop{r}),a}),b,c,d)
def xde(+a:Bool,n:Nat,+d:U32,+b:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>:
  match n:
    case 0n: c
    case 1n+p: xde(a,p,U32.add(d,1),U32.add(b,4),Con{Bool.pick(X64Inst,a,XXmmStore{4,b,U32.add(32,
      d)},XXmmLoad{d,4,b}),c})
def xmv(+a:Bool,c:U32,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match c:
    case 0: b
    case 1: xad(a,Bool.pick(List<&2,U32>,a,[8,9],[9,8]),b)
    case 2: xad(a,Bool.pick(List<&2,U32>,a,[10,11],[11,10]),b)
    case _: xad(a,Bool.pick(List<&2,U32>,a,[8,9,10,11],[11,10,9,8]),b)
def xeg(+b:Bool,+c:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  +g=U32.is_ne(U32.and(c,4),0)
  g0(b,d,a=>vh(g,xmv(True{},U32.and(c,3),a),e=>xde(True{},14n,2,0,em(XSubRsp{64},e))),a=>xmv(False{
    },U32.and(c,3),vh(g,a,e=>em(XAddRsp{64},xde(False{},14n,2,0,e)))))
def xib(+b:XB,c:List<&2,X64Inst>)->List<&2,X64Inst>:
  XB{_,_,_,_,_,+d,_,_,_,_,_}=b
  g0(U32.is_ne(d,0),c,a=>em(XAluRR{0,7,d},em(XShift{8,7,3,False{}},em(XMovRR{7,2},a))),a=>em(XAluRR{
    0,7,1},em(XShift{8,7,3,False{}},em(XMovRR{7,2},xk9(b,1,a)))))
def xg6(+a:U32,+c:U32,+b:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>: em(XJcc{5,b},em(XAluRI{5,a,255},
  em(XLoad{a,a,c},em(XLeaRip{a,"p111_cid_hot"},em(XJcc{4,b},em(XAluRI{5,a,8},em(XLoad{a,a,88},
  em(XLeaRip{a,"p111_program"},d))))))))
def xou(+c:XB,+a:U32,+b:U32,d:U32,+e:U32,f:List<&2,X64Inst>)->List<&2,X64Inst>: em(XStore{6,b,1},
  em(XAluRI{1,1,d},em(XLoad{1,6,b},em(XStore{6,a,1},em(XLoad{1,7,0},xib(c,em(XJcc{4,e},em(XTestRR{2,
  2},em(XLoad{2,6,a},em(XLoad{6,7,8},xbj(c,7,f)))))))))))
def xfr(+a:U32,b:Bool,c:List<&2,X64Inst>)->List<&2,X64Inst>: em(XAluRR{6,0,1},em(XMovRI64{1,0,
  2147483648},em(XAluRR{6,0,2},em(XShift{8,0,40,False{}},em(XShift{9,0,40,False{}},vx(b,XMovRR{0,a},
  em(XStore{7,0,1},em(XAluRI{6,1,1},em(XShift{8,1,24,False{}},em(XMovRR{1,a},em(XStore{6,256,1},
  em(XAluRI{1,1,1},em(XLoad{1,6,256},em(XStore{6,0,1},em(XLoad{1,7,0},c)))))))))))))))
def xhr(+c:XB,b:Bool,g:String,d:U32,+e:List<&2,U32>,h:U32,i:List<&2,X64Inst>)->List<&2,X64Inst>:
  +f=xdw(c)
  xeg(False{},f,em(XCallSym{g},vh(b,xeg(True{},f,em(XMovRI32{1,h},em(XMovRR{2,4},em(XMovRI32{6,d},
    xbj(c,7,xbq(True{},c,e,0,i)))))),a=>em(XMovRI32{9,2},em(XMovRR{8,2},a)))))
def xqc(+c:XB,g:String,+a:U32,+b:U32,h:List<&2,X64Inst>->List<&2,X64Inst>,d:List<&2,X64Inst>->
  List<&2,X64Inst>,e:List<&2,X64Inst>)->List<&2,X64Inst>:
  +f=xdw(c)
  em(XJmp{b},d(xeg(False{},f,em(XCallSym{g},xeg(True{},f,xbj(c,7,h(em(XLabel{a},e))))))))
type XA is Data:
  XA{insts:List<&2,X64Inst>,next_lbl:U32,cold:List<&2,X64Inst>}
def xct(+d:XB,c:List<&2,U32>,+g:U32,h:List<&2,X64Inst>)->List<&2,X64Inst>:
  match c:
    case Nil{}: h
    case Con{+f,t}:
      +b=jn(d,f)
      xct(d,t,U32.add(g,1),g0(zv(b),h,a=>em(XStore{7,U32.mul(g,8),b},a),a=>g0(xa2(b),a,i=>
        em(XXmmStore{7,U32.mul(g,8),U32.sub(b,20)},i),i=>em(XStore{7,U32.mul(g,8),0},gp(d,0,f,i)))))
def xdp(+b:XB,c:List<&2,U32>,+h:U32,k:XA)->XA:
  match c k:
    case Nil{} _: k
    case Con{+f,t} XA{j,+d,+e}:
      +g=jn(b,f)
      xdp(b,t,U32.add(h,1),xbi(List<&2,X64Inst>,XA,xa2(g),j,a=>XA{em(XXmmStore{7,U32.mul(h,8),
        U32.sub(g,20)},a),d,e},a=>XA{em(XStore{7,U32.mul(h,8),0},em(XLabel{d},em(XLoad{2,4,0},
        em(XLoad{7,4,8},xfr(0,False{},em(XAluRR{0,7,1},em(XShift{8,7,3,False{}},em(XMovRR{7,2},
        xk9(b,1,em(XLoad{2,6,0},em(XStore{4,8,7},em(XStore{4,0,2},em(XJcc{5,d},em(XCmpRI{1,2},
        em(XShift{9,1,56,False{}},em(XMovRR{1,0},gp(b,0,f,a))))))))))))))))),U32.add(d,1),e}))
def xov(-R:Type,b:XA,k:List<&2,X64Inst>->U32->List<&2,X64Inst>->R)->R:
  XA{a,l,c}=b
  k(a,l,c)
def xjy(+j:Bool,i:Bool,+d:XB,q:U32,+o:U32,+c:List<&2,U32>,+p:U32,+k:U32,+l:U32,r:U32,+w:U32,+e:U32,
  x:List<&2,X64Inst>,m:List<&2,X64Inst>)->XA:
  match i:
    case True{}:
      +b=U32.add(e,1)
      y=kd(d,q,0,em(XLabel{b},em(XAluRR{6,0,2},em(XMovRI64{0,0,w},xct(d,c,0,x)))))
      XA{y,U32.add(e,2),em(XJmp{b},xjc(d,xhr(d,False{},"p111_rt_ctor",o,c,p,em(XLabel{e},m))))}
    case False{}:
      +b=U32.add(e,1)
      +f=U32.add(e,2)
      +g=U32.add(e,3)
      s=em(XLabel{b},em(XAluRR{6,0,2},em(XMovRI64{0,0,w},em(XLabel{g},xct(d,c,0,xg6(1,o,f,x))))))
      xov(XA,xdp(d,c,0,XA{em(XLabel{U32.add(e,4)},em(XJmp{e},em(XStore{6,l,1},em(XAluRI{0,1,r},
        em(XLoad{1,6,l},em(XStore{6,k,2},vh(j,em(XJcc{7,U32.add(e,4)},em(XCmpRI{0,p},em(XLoad{0,6,
        256},vh(j,em(XLabel{f},m),a=>em(XLoad{6,0,8},xbj(d,0,a)))))),a=>em(XStore{7,0,1},em(XLoad{1,
        6,k},a))))))))),U32.add(e,5),Nil{}}),z=>nl=>_=>XA{kd(d,q,0,s),nl,em(XJmp{b},xjc(d,xhr(d,
        False{},"p111_rt_ctor",o,c,p,em(XLabel{e},em(XJmp{g},z)))))})
def xcg(o:Bool,r:Bool,p:Bool,+b:XB,+g:U32,+h:U32,+a:List<&2,U32>,+d:U32,+i:U32,q:List<&2,X64Inst>,
  e:List<&2,X64Inst>)->XA:
  match o r p:
    case True{} True{} _:
      +k=xhp(b,g)
      XA{kd(b,g,k,em(XMovRI64{k,0,U32.or(16777216,U32.shln(h,8n))},q)),i,e}
    case True{} False{} True{}:
      +j=Bool.pick(U32,U32.is_le(d,1),0,Bool.pick(U32,U32.is_eq(d,2),1,Bool.pick(U32,U32.is_le(d,4),
        2,3)))
      +l=U32.add(256,U32.mul(j,8))
      +m=Bool.pick(U32,U32.is_zero(j),1,Bool.pick(U32,U32.is_eq(j,1),2,Bool.pick(U32,U32.is_eq(j,2),
        4,8)))
      xjy(False{},opt_alll(~U32,~XB,~(c=>v=>xkm(c,v)),b,a),b,g,h,a,d,U32.mul(j,8),l,m,U32.or(
        33554432,U32.shln(h,8n)),i,xou(b,U32.mul(j,8),l,m,i,q),e)
    case _ _ _: XA{kd(b,g,0,xjc(b,xhr(b,False{},"p111_rt_ctor",h,a,d,q))),i,e}
def xjz(+b:XB,+c:U32,+d:U32,f:U32,e:List<&2,X64Inst>)->List<&2,X64Inst>:
  +a=xhp(b,c)
  kd(b,c,a,em(XAluRR{6,a,1},em(XMovRI64{1,0,U32.or(16777216,U32.shln(d,8n))},xc6(a,gp(b,a,f,e)))))
def xf9(b:List<&2,X64Inst>,a:U32,c:XA)->XA:
  XA{d,e,f}=c
  XA{b,e,b5k_list_app(X64Inst,f,em(XJmp{a},d))}
def xfs(+c:XB,+e:U32,+f:U32,+i:U32,+d:U32,h:List<&2,X64Inst>,g:List<&2,X64Inst>)->XA:
  +a=xhp(c,e)
  xf9(em(XLabel{U32.add(d,1)},kd(c,e,a,em(XAluRR{6,a,1},em(XMovRI64{1,0,U32.or(16777216,U32.shln(f,
    8n))},em(XJcc{5,d},em(XShift{9,1,32,False{}},em(XMovRR{1,a},gp(c,a,i,h)))))))),U32.add(d,1),
    xcg(True{},False{},True{},c,e,f,Con{i,Nil{}},1,U32.add(d,2),em(XLabel{d},g),Nil{}))
def xqd(+b:XB,+e:U32,+d:U32,+g:List<&2,U32>,+f:U32,h:List<&2,X64Inst>,+c:List<&2,X64Inst>)->XA:
  match g:
    case Con{+i,Nil{}}: xbi(List<&2,X64Inst>,XA,Bool.and(xbh(b),U32.is_ge(d,39)),h,a=>xbi(List<&2,
      X64Inst>,XA,U32.is_eq(xf8(b,i),2),a,k=>XA{xjz(b,e,d,i,k),f,c},k=>xbi(List<&2,X64Inst>,XA,
      xon(b),k,l=>xfs(b,e,d,i,f,l,c),l=>XA{kd(b,e,0,xjc(b,xhr(b,False{},"p111_rt_ctor",d,Con{i,
      Nil{}},1,l))),f,c})),a=>xcg(xon(b),False{},True{},b,e,d,Con{i,Nil{}},1,f,a,c))
    case Nil{}: xcg(xbh(b),True{},True{},b,e,d,Nil{},0,f,h,c)
    case m:
      +j=b5k_u32_list_len(m)
      xcg(xon(b),False{},U32.is_le(j,8),b,e,d,m,j,f,h,c)
def xfd(+b:Bool,+f:XB,i:U32,+g:U32,+k:List<&2,U32>,+c:U32,+j:U32,a:List<&2,X64Inst>,h:List<&2,
  X64Inst>)->XA:
  +d=Bool.pick(U32,U32.is_le(c,1),0,Bool.pick(U32,U32.is_eq(c,2),1,Bool.pick(U32,U32.is_le(c,4),2,
    3)))
  +e=U32.mul(d,8)
  xjy(True{},b,f,i,g,k,c,e,U32.add(256,e),Bool.pick(U32,U32.is_zero(d),1,Bool.pick(U32,U32.is_eq(d,
    1),2,Bool.pick(U32,U32.is_eq(d,2),4,8))),U32.or(33554432,U32.shln(g,8n)),j,xib(f,a),h)
def xkn(k:Bool,+b:XB,+h:U32,+j:U32,+f:U32,+i:List<&2,U32>,+q:U32,+d:U32,l:List<&2,X64Inst>,
  +e:List<&2,X64Inst>)->XA:
  match k i:
    case False{} p: xqd(b,h,f,p,d,l,e)
    case True{} Con{+m,Nil{}}:
      +g=U32.add(d,1)
      +o=U32.is_eq(xf8(b,m),2)
      xbi(List<&2,X64Inst>,XA,U32.is_ge(f,39),em(XTestRR{2,2},gp(b,2,j,l)),a=>xov(XA,xbi(List<&2,
        X64Inst>,XA,o,em(XJcc{5,d},a),r=>XA{xjz(b,h,f,m,r),U32.add(d,2),e},r=>xfs(b,h,f,m,U32.add(d,
        2),r,e)),s=>t=>u=>xf9(em(XLabel{g},s),g,xfd(Bool.or(o,opt_alll(~U32,~XB,~(c=>v=>xkm(c,v)),b,
        Con{m,Nil{}})),b,h,f,Con{m,Nil{}},1,t,em(XLabel{d},u),Nil{}))),a=>xfd(opt_alll(~U32,~XB,
        ~(c=>v=>xkm(c,v)),b,Con{m,Nil{}}),b,h,f,Con{m,Nil{}},1,d,em(XJcc{4,d},a),e))
    case True{} +p: xfd(opt_alll(~U32,~XB,~(c=>v=>xkm(c,v)),b,p),b,h,f,p,q,d,em(XJcc{4,d},
      em(XTestRR{2,2},gp(b,2,j,l))),e)
def xae(+c:XB,e:List<&2,U32>,+f:U32,g:List<&2,X64Inst>)->List<&2,X64Inst>:
  match e:
    case Nil{}: g
    case Con{+d,t}:
      +b=jn(c,d)
      xae(c,t,U32.add(f,1),g0(zv(b),g,a=>em(XLoad{b,7,U32.mul(f,8)},a),a=>kd(c,d,0,em(XLoad{0,7,
        U32.mul(f,8)},a))))
def xeh(+a:XB,b:List<&2,U32>,d:U32,e:U32,f:List<&2,X64Inst>)->List<&2,X64Inst>:
  +c=xdw(a)
  xbq(False{},a,b,0,xeg(False{},c,em(XCallSym{"p111_rt_take"},xeg(True{},c,em(XMovRI32{1,e},
    em(XMovRR{2,4},xbj(a,7,gp(a,6,d,f))))))))
def xdz(+c:Bool,n:Nat,+e:U32,+b:U32,+d:U32,g:List<&2,X64Inst>)->List<&2,X64Inst>:
  match n:
    case 0n: g
    case 1n+p: xdz(c,p,U32.add(e,1),b,d,em(XLabel{U32.add(d,e)},g0(c,em(XLoad{2,0,0},em(XAluRR{0,0,
      6},em(XShift{9,0,21,False{}},em(XShift{8,0,24,False{}},g0(c,em(XLoad{0,7,U32.mul(e,8)},g),a=>
      em(XJcc{9,b},em(XTestRR{0,0},em(XJcc{4,U32.add(d,e)},em(XShift{9,2,57,False{}},em(XMovRR{2,0},
      a))))),a=>em(XJcc{9,U32.add(d,e)},em(XTestRR{0,0},a))))))),a=>em(XJcc{3,b},em(XCmpRI{2,
      16777200},em(XAluRI{5,2,16777215},a))),a=>em(XStore{0,0,2},em(XAluRI{0,2,1},a)))))
def xez(+f:Bool,+d:XB,+i:List<&2,U32>,+m:U32,+g:U32,+c:U32,s:List<&2,X64Inst>,r:List<&2,X64Inst>)->
  XA:
  XB{_,_,_,_,_,_,_,_,_,+t,_}=d
  +q=Bool.pick(U32,U32.is_le(g,1),0,Bool.pick(U32,U32.is_eq(g,2),1,Bool.pick(U32,U32.is_le(g,4),2,
    3)))
  +j=U32.add(256,U32.mul(q,8))
  +b=U32.add(c,1)
  +e=U32.add(c,4)
  y=em(XLabel{b},g0(f,xae(d,i,0,xib(d,em(XLabel{e},vh(Bool.not(f),em(XJcc{2,U32.add(c,5)},em(XCmpRR{
    2,0},em(XMovRI32{0,t},xef(2,em(XJcc{5,U32.add(c,2)},em(XCmpRI{1,2},em(XShift{9,1,56,False{}},
    em(XMovRR{1,2},gp(d,2,m,s))))))))),a=>em(XJcc{3,c},em(XCmpRI{1,32760},em(XLoad{1,6,j},em(XLoad{
    6,7,8},xbj(d,7,a))))))))),a=>kd(d,m,2,a),a=>em(XStore{6,U32.mul(q,8),2},em(XStore{7,0,1},
    em(XLoad{1,6,U32.mul(q,8)},em(XStore{6,j,1},em(XAluRI{0,1,Bool.pick(U32,U32.is_zero(q),1,
    Bool.pick(U32,U32.is_eq(q,1),2,Bool.pick(U32,U32.is_eq(q,2),4,8)))},em(XLoad{1,6,j},a))))))))
  c6=em(XJmp{b},vh(f,xeh(d,i,m,g,em(XLabel{c},em(XJmp{e},em(XMovRR{2,0},em(XStore{6,256,2},
    em(XAluRI{0,2,1},em(XLoad{2,6,256},em(XStore{6,0,2},em(XLoad{2,4,0},em(XStore{1,0,2},em(XLoad{2,
    6,0},em(XJcc{3,c},em(XCmpRI{2,32760},em(XLoad{2,6,256},em(XJcc{3,c},em(XCmpRI{2,32760},em(XLoad{
    2,6,j},em(XLoad{6,7,8},xbj(d,7,em(XJcc{2,c},em(XCmpRR{0,2},em(XMovRI32{2,t},em(XStore{4,0,2},
    em(XShift{9,0,24,False{}},em(XLabel{U32.add(c,3)},em(XJmp{b},vh(f,xae(d,i,0,xdz(False{},
    U32.to_nat(g),0,0,U32.add(U32.add(c,6),g),em(XStore{1,0,0},em(XAluRI{1,0,1},em(XLoad{0,1,0},
    xdz(True{},U32.to_nat(g),0,c,U32.add(c,6),em(XAluRR{0,7,0},em(XShift{8,0,3,False{}},em(XShift{9,
    0,24,False{}},em(XMovRR{6,7},em(XJcc{2,c},em(XJcc{4,U32.add(c,3)},em(XCmpRI{6,1},em(XAluRI{5,6,
    16777215},em(XMovRR{6,0},em(XLoad{0,1,0},em(XAluRR{0,1,7},em(XShift{8,1,3,False{}},em(XMovRR{1,
    2},xk9(d,7,xef(2,em(XJcc{5,c},em(XCmpRI{1,130},em(XLabel{U32.add(c,2)},em(XJmp{b},vh(f,xae(d,i,
    0,xib(d,em(XLabel{U32.add(c,5)},r))),p=>kd(d,m,0,em(XAluRR{7,0,0},p)))))))))))))))))))))))))))),
    p=>kd(d,m,0,em(XAluRR{7,0,0},p))))))))))))))))))))))))))))),p=>kd(d,m,0,em(XAluRR{7,0,0},p))))
  XA{y,U32.add(U32.add(c,6),U32.mul(g,2)),c6}
def xj0(+b:XB,+a:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>: em(XLabel{a},em(XAluRR{0,7,1},em(XShift{
  8,7,3,False{}},em(XShift{9,7,24,False{}},em(XLoad{7,7,0},em(XJcc{9,a},em(XTestRR{2,2},em(XAluRR{0,
  7,1},em(XShift{8,7,3,False{}},xk9(b,1,xef(7,em(XMovRR{7,2},c))))))))))))
def xga(+l:Bool,+j:Bool,+b:XB,+m:List<&2,U32>,+g:U32,+e:U32,+i:List<&2,X64Inst>,+f:List<&2,
  X64Inst>)->XA:
  match m:
    case Nil{}: low_if(XA,l,_=>XA{i,e,f},_=>XA{xeh(b,Nil{},g,0,i),e,f})
    case Con{+o,Nil{}}:
      +d=xdy(b,g)
      +q=em(XLabel{U32.add(e,1)},vh(Bool.and(Bool.not(d),j),kd(b,o,2,xef(2,em(XJcc{5,e},em(XCmpRI{1,
        1},em(XShift{9,1,56,False{}},em(XMovRR{1,2},gp(b,2,g,i))))))),a=>kd(b,g,0,em(XAluRR{7,0,0},
        a))))
      low_if(XA,Bool.or(d,xey(b,1)),_=>xbi(List<&2,X64Inst>,XA,d,em(XLabel{e},f),c=>XA{q,U32.add(e,
        3),em(XJmp{U32.add(e,1)},xae(b,Con{o,Nil{}},0,xj0(b,U32.add(e,2),c)))},c=>xf9(q,U32.add(e,
        1),xez(j,b,Con{o,Nil{}},g,1,U32.add(e,2),c,Nil{}))),_=>XA{xeh(b,Con{o,Nil{}},g,1,i),e,f})
    case p:
      +k=b5k_u32_list_len(p)
      +d=Bool.and(xdy(b,g),Bool.and(U32.is_gt(k,0),U32.is_le(k,8)))
      low_if(XA,Bool.or(d,xey(b,k)),_=>low_if(XA,d,_=>XA{xae(b,p,0,xj0(b,e,gp(b,2,g,i))),U32.add(e,
        1),f},_=>xez(j,b,p,g,k,e,i,f)),_=>XA{xeh(b,p,g,k,i),e,f})
def xqy(+a:Bool,+c:Bool,+g:XB,+d:U32,+b:U32,+e:U32,+f:U32,h:List<&2,X64Inst>)->List<&2,X64Inst>:
  em(Bool.pick(X64Inst,c,XJmp{b},XLabel{b}),em(XStore{1,0,2},em(XAluRI{Bool.pick(U32,a,0,1),2,1},
  em(XJcc{Bool.pick(U32,a,3,6),e},em(XCmpRI{7,Bool.pick(U32,a,16777214,1)},em(XAluRI{5,7,16777215},
  em(XMovRR{7,2},em(XLoad{2,1,0},em(XAluRR{0,1,7},xk9(g,7,em(XShift{9,1,21,False{}},em(XShift{8,1,
  24,False{}},em(XMovRR{1,d},em(XJcc{9,f},em(XTestRR{d,d},em(XJcc{4,b},em(XShift{9,1,57,False{}},
  em(XMovRR{1,d},h))))))))))))))))))
def xc7(b:Bool,d:XB,e:U32,c:U32,+a:U32,f:List<&2,X64Inst>)->List<&2,X64Inst>: xqy(b,False{},d,e,c,a,
  a,f)
def xqz(b:XB,c:U32,a:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  XB{_,_,_,_,_,_,_,_,_,+e,_}=b
  em(XJcc{2,a},em(XCmpRR{1,2},em(XMovRI32{2,e},xef(1,em(XMovRR{1,c},d)))))
def xko(+f:XB,+d:U32,+c:U32,+b:U32,+e:U32,g:List<&2,X64Inst>)->List<&2,X64Inst>:
  XB{_,_,_,_,_,_,_,_,_,+h,_}=f
  em(XLabel{c},em(XStore{0,256,7},em(XShift{8,7,0,True{}},em(XMovRI32{7,1},em(XStore{7,0,6},
    em(XAluRR{0,7,2},em(XShift{8,2,3,False{}},xk9(f,7,em(XStore{0,0,2},em(XLoad{6,0,0},em(XJcc{5,b},
    em(XTestRR{6,6},em(XLoad{6,0,256},em(XAluRR{0,0,7},em(XShift{8,0,3,False{}},em(XMovRR{0,1},
    em(XLoad{7,7,8},xbj(f,7,em(XJcc{2,c},em(XCmpRR{2,0},em(XMovRI32{0,h},xef(2,em(XMovRR{2,d},
    em(XJcc{7,b},em(XCmpRI{1,11},em(XAluRI{5,1,31},em(XShift{9,1,40,False{}},em(XMovRR{1,d},
    vh(Bool.not(xbl(f)),em(XLabel{e},xqy(False{},True{},f,d,c,b,e,g)),a=>em(XJcc{5,b},em(XCmpRI{1,
    6},em(XShift{9,1,56,False{}},em(XMovRR{1,d},a)))))))))))))))))))))))))))))))))
def xri(q:Bool,m:Bool,+b:XB,+o:U32,+k:U32,+e:U32,p:List<&2,X64Inst>,+i:List<&2,X64Inst>)->XA:
  match q m:
    case +u False{}:
      +r=xdw(b)
      t=xeg(False{},r,em(XCallSym{Bool.pick(String,u,"p111_rt_keep","p111_rt_sink")},xeg(True{},r,
        xbj(b,7,gp(b,6,k,p)))))
      XA{vh(u,t,a=>kd(b,o,0,a)),e,i}
    case True{} True{}:
      +h=jn(b,o)
      +f=jn(b,k)
      +g=Bool.and(zv(h),zv(f))
      +d=U32.add(e,1)
      +l=Bool.pick(U32,g,h,0)
      w=vh(Bool.not(g),xc7(True{},b,l,e,d,g0(g,p,a=>vx(U32.is_ne(h,f),XMovRR{h,f},a),a=>gp(b,0,k,
        a))),a=>kd(b,o,0,a))
      XA{w,U32.add(e,2),xqc(b,"p111_rt_keep",d,e,a=>em(XMovRR{6,l},xqz(b,l,e,a)),a=>vx(g,XMovRR{h,
        0},a),i)}
    case False{} True{}:
      +f=jn(b,k)
      +j=zv(f)
      +d=U32.add(e,1)
      xbi(List<&2,X64Inst>,XA,Bool.and(j,Bool.and(xbl(b),xho(Bool,xdx(b,k),_=>_=>x=>x))),p,
        a=>XA{xko(b,f,e,d,U32.add(e,2),a),U32.add(e,3),
          xqc(b,"p111_rt_sink",d,e,c=>em(XMovRR{6,f},c),c=>c,i)},a=>XA{xc7(False{},b,Bool.pick(U32,j,f,6),e,d,vh(Bool.not(j),a,t=>gp(b,6,k,t))),
        U32.add(e,2),xqc(b,"p111_rt_sink",d,e,c=>vx(j,XMovRR{6,f},xqz(b,Bool.pick(U32,j,f,6),e,c)),
        c=>c,i)})
def xq0(+b:Bool,e:Bool,f:Bool,+c:XB,+g:U32,+h:U32,+i:U32,j:List<&2,X64Inst>,+d:List<&2,X64Inst>)->
  XA:
  match e f:
    case False{} _:
      k=em(XCallSym{Bool.pick(String,b,"p111_rt_keep","p111_rt_sink")},xbj(c,7,gp(c,6,h,j)))
      XA{vh(b,k,a=>kd(c,g,0,a)),i,d}
    case True{} True{}: XA{vh(b,j,a=>xoq(c,g,h,a)),i,d}
    case True{} False{}: xri(b,xon(c),c,g,h,i,j,d)
def xic(c:XB,a:List<&2,U32>,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match a:
    case Con{d,_}: kd(c,d,0,b)
    case Nil{}: b
def xb2(+b:XB,c:List<&2,U32>,d:U32,+a:List<&2,U32>,e:List<&2,X64Inst>)->List<&2,X64Inst>: xbq(False{
  },b,c,0,xhr(b,True{},"p113_rt_array_pair",d,a,b5k_u32_list_len(a),e))
def xa4(+b:XB,d:String,c:List<&2,U32>,e:U32,+a:List<&2,U32>,f:List<&2,X64Inst>)->List<&2,X64Inst>:
  xic(b,c,xhr(b,False{},d,e,a,b5k_u32_list_len(a),f))
def xd0(+c:XB,+f:U32,+d:List<&2,U32>,e:List<&2,X64Inst>)->List<&2,X64Inst>:
  +b=jn(c,f)
  g0(xa2(b),xhr(c,True{},"p113_rt_array_pair",72,d,2,e),a=>em(XXmmLoad{U32.sub(b,20),4,8},a),a=>
    kd(c,f,0,em(XLoad{0,4,8},a)))
def xpn(b:Bool,+c:XB,+e:List<&2,U32>,+f:U32,g:List<&2,U32>,h:List<&2,X64Inst>)->List<&2,X64Inst>:
  match g:
    case Nil{}: h
    case Con{v,_}:
      +d=xdw(c)
      g0(b,em(XMovRI32{6,f},xbj(c,7,gp(c,2,v,h))),a=>xbq(False{},c,e,0,xeg(False{},d,em(XCallSym{
        "p111_rt_special_take"},em(XMovRI32{8,Bool.pick(U32,U32.is_eq(f,8),1,2)},xeg(True{},d,
        em(XMovRR{1,4},a)))))),a=>xic(c,e,xeg(False{},d,em(XCallSym{"p111_rt_special_test"},
        xeg(True{},d,a)))))
def xlb(+e:XB,+b:U32,+c:List<&2,U32>,+d:List<&2,U32>,f:List<&2,X64Inst>)->List<&2,X64Inst>:
  match b c:
    case 78 Con{j,_}: xd0(e,j,d,f)
    case 78 Nil{}: f
    case _ _: g0(Bool.and(U32.is_ge(b,7),U32.is_le(b,9)),f,a=>xa4(e,"p111_rt_special_ctor",c,b,d,a),
      a=>xbi(List<&2,X64Inst>,List<&2,X64Inst>,Bool.or(U32.is_eq(b,71),Bool.or(U32.is_eq(b,73),
      U32.is_eq(b,79))),a,g=>xa4(e,"p111_rt_op",c,Bool.pick(U32,U32.is_eq(b,79),73,b),d,g),g=>
      xbi(List<&2,X64Inst>,List<&2,X64Inst>,Bool.or(Bool.and(U32.is_ge(b,208),U32.is_le(b,209)),
      Bool.and(U32.is_ge(b,218),U32.is_le(b,219))),g,h=>xpn(U32.is_ge(b,210),e,c,U32.mod(b,10),d,h),
      h=>g0(Bool.and(U32.is_ge(b,100),U32.is_lt(b,200)),h,i=>xa4(e,"p111_rt_op",c,U32.sub(b,100),d,
      i),i=>xb2(e,c,b,d,i)))))
def xgb(a:List<&2,X64Inst>)->List<&2,X64Inst>: em(XShift{8,0,0,True{}},em(XMovRI32{0,1},em(XAluRI{5,
  1,31},em(XShift{9,1,40,False{}},em(XMovRR{1,6},a)))))
def xd1(b:XB,+a:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>: em(XLabel{a},em(XShift{9,0,24,False{}},
  em(XLoad{0,0,0},em(XAluRR{0,0,7},em(XShift{8,0,3,False{}},em(XJcc{9,a},em(XTestRR{6,6},xef(0,
  em(XMovRR{0,6},xk9(b,7,c))))))))))
def xft(+b:XB,+d:U32,a:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>: vh(U32.is_ne(jn(b,d),jn(b,a)),c,
  e=>kd(b,d,6,e))
def xg7(+c:Bool,+f:XB,+v:U32,+d:U32,g:List<&2,X64Inst>)->List<&2,X64Inst>:
  +b=jn(f,v)
  +e=zv(b)
  g0(Bool.and(c,xa2(b)),g,a=>em(XXmmStore{7,0,U32.sub(b,20)},a),a=>em(XStore{7,0,Bool.pick(U32,e,b,
    0)},vh(Bool.not(c),vh(Bool.not(e),a,h=>gp(f,0,v,h)),j=>em(XJcc{4,d},em(XCmpRI{1,2},em(XShift{9,
    1,56,False{}},em(XMovRR{1,Bool.pick(U32,e,b,0)},j)))))))
def xcy(+a:U32,+b:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>: em(Bool.pick(X64Inst,U32.is_lt(a,16),
  XMovRR{a,b},XStore{5,a,b}),c)
def xap(f:Bool,+c:XB,+k:U32,+j:U32,a:U32,+i:U32,+b:U32,d:U32,g:List<&2,X64Inst>)->List<&2,X64Inst>:
  match f:
    case True{}:
      +l=Bool.pick(U32,U32.is_lt(k,16),k,2)
      em(XAluRR{0,7,l},em(XShift{8,7,3,False{}},g0(U32.is_lt(j,16),vh(Bool.not(xbl(c)),vx(Bool.not(
        U32.is_lt(k,16)),XLoad{2,5,k},gp(c,7,i,g)),h=>em(XJcc{4,b},em(XTestRR{l,l},h))),h=>
        em(XAluRR{5,7,j},h),h=>vh(U32.is_ne(j,65535),h,q=>em(XAluRR{5,7,0},em(XLoad{0,5,j},q))))))
    case False{}: em(XAluRR{0,7,0},em(XShift{8,0,3,False{}},em(XAluRR{0,0,2},xd1(c,d,em(XAluRR{5,2,
      0},em(XAluRI{1,0,1},xgb(em(XJcc{5,b},em(XCmpRI{0,6},em(XAluRI{5,0,127},em(XShift{9,0,56,False{
      }},em(XMovRR{0,6},gp(c,2,i,gp(c,6,a,g))))))))))))))
def xa3(b:Bool,+c:XB,+f:U32,+a:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>: g0(b,d,e=>xoq(c,f,a,e),e=>
  xft(c,f,a,e))
def xbm(i:Bool,c:Bool,+k:XB,l:U32,+g:U32,d:U32,e:U32,j:List<&2,X64Inst>,h:List<&2,X64Inst>,
  f:List<&2,X64Inst>->List<&2,X64Inst>)->XA:
  match i:
    case True{}: XA{j,g,h}
    case False{}:
      +b=U32.add(g,d)
      m=xjc(k,vh(c,f(em(XLabel{g},h)),a=>xcy(l,0,em(XAluRR{7,0,0},a))))
      XA{em(XLabel{b},j),U32.add(g,e),em(XJmp{b},m)}
def xid(+b:Bool,+d:XB,k:U32,f:List<&2,U32>,g:List<&2,U32>,+a:U32,i:U32,+v:U32,+e:U32,l:List<&2,
  X64Inst>,h:List<&2,X64Inst>)->XA:
  +m=xak(True{},d,a)
  +j=U32.is_ne(m,0)
  xbm(Bool.and(j,Bool.and(b,xbl(d))),j,d,m,e,2,3,xa3(j,d,k,a,xg7(Bool.or(b,xkm(d,v)),d,v,e,
    vh(Bool.not(b),xap(j,d,m,xak(False{},d,a),a,i,e,U32.add(e,1),l),q=>em(XJcc{5,e},em(XShift{9,0,
    57,False{}},em(XLoad{0,7,0},q)))))),h,c=>xa4(d,"p111_rt_op",f,73,g,c))
def xam(+a:Bool,n:Nat,+b:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>:
  match n:
    case 0n: c
    case 1n+p: xam(a,p,U32.add(b,Bool.pick(U32,a,16,8)),Con{Bool.pick(X64Inst,a,XXmmStore{7,b,16},
      XStore{7,b,0}),c})
def xch(d:Bool,c:U32,e:U32,+a:U32,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match d c:
    case _ 0: xam(False{},1n,0,b)
    case _ 1: xam(False{},2n,0,b)
    case _ 2: xam(False{},4n,0,b)
    case True{} 3: xam(True{},4n,0,em(XXmmRR{6,0,0},b))
    case True{} _: em(XJcc{5,a},em(XAluRI{1,1,1},em(XAluRI{0,7,128},xam(True{},8n,0,em(XLabel{a},
      em(XMovRI32{1,U32.shrn(e,4n)},em(XXmmRR{6,0,0},b)))))))
    case False{} _: em(XJcc{5,a},em(XAluRI{1,1,1},em(XAluRI{0,7,64},xam(False{},8n,0,em(XLabel{a},
      em(XMovRI32{1,U32.shrn(e,3n)},b))))))
def xdq(+f:Bool,+d:XB,+z:U32,+u:U32,+a:U32,+i:U32,+w:List<&2,U32>,+q:List<&2,U32>,+h:U32,a4:List<&2,
  X64Inst>,+x:List<&2,X64Inst>)->XA:
  +r=xak(True{},d,a)
  +v=U32.is_ne(r,0)
  +dl=jn(d,u)
  +e=Bool.or(xfa(d,u),Bool.or(xkm(d,u),xho(Bool,xdx(d,a),_=>_=>sc=>sc)))
  +k=Bool.and(xa2(dl),e)
  +b=jn(d,u)
  +s=xak(False{},d,a)
  +g=Bool.and(v,Bool.and(e,xbl(d)))
  +m=Bool.and(g,Bool.and(zv(b),Bool.and(U32.is_ne(b,0),Bool.and(U32.is_ne(b,2),Bool.and(U32.is_ne(b,
    r),Bool.and(U32.is_ne(b,s),Bool.or(Bool.not(f),Bool.and(U32.is_ne(b,jn(d,a)),U32.is_ne(b,jn(d,
    z))))))))))
  +o=Bool.pick(U32,Bool.or(m,Bool.and(Bool.and(zv(b),Bool.and(U32.is_ne(b,7),Bool.and(U32.is_ne(b,
    1),Bool.and(U32.is_ne(b,2),Bool.or(v,U32.is_ne(b,6)))))),Bool.and(U32.is_ne(b,jn(d,a)),Bool.and(
    U32.is_ne(b,jn(d,i)),Bool.or(Bool.not(f),U32.is_ne(b,jn(d,z))))))),b,0)
  xbm(Bool.and(v,Bool.and(e,xbl(d))),False{},d,0,h,2,4,vh(Bool.not(k),vh(f,vh(Bool.not(e),g0(k,a4,
    p=>g0(Bool.and(g,Bool.and(U32.is_lt(r,16),U32.is_eq(s,65535))),p,t=>em(XXmmLoad{U32.sub(dl,20),
    7,0},em(XAluRR{0,7,r},em(XShift{8,7,3,False{}},gp(d,7,i,t)))),t=>em(XXmmLoad{U32.sub(dl,20),7,
    0},xap(v,d,r,s,a,i,h,U32.add(h,1),t))),p=>xbi(List<&2,X64Inst>,List<&2,X64Inst>,m,p,t=>em(XLoad{
    o,o,0},em(XAluRR{0,o,Bool.pick(U32,U32.is_lt(r,16),r,2)},em(XShift{8,o,3,False{}},vx(Bool.not(
    U32.is_lt(r,16)),XLoad{2,5,r},g0(U32.is_lt(s,16),gp(d,o,i,t),y=>em(XAluRR{5,o,s},y),y=>
    vh(U32.is_ne(s,65535),y,a2=>em(XAluRR{5,o,0},em(XLoad{0,5,s},a2)))))))),t=>em(XLoad{o,7,0},
    xap(v,d,r,s,a,i,h,U32.add(h,1),t)))),p=>xc7(True{},d,o,U32.add(h,3),h,p)),p=>xa3(v,d,z,a,p)),p=>
    kd(d,u,o,p)),x,c=>g0(f,c,c0=>xb2(d,w,72,q,c0),c0=>xd0(d,u,q,c0)))
def xei(+b:XB,h:U32,a:U32,+i:U32,j:U32,+c:U32,+g:U32,e:List<&2,X64Inst>)->List<&2,X64Inst>:
  +d=xdw(b)
  kd(b,h,0,xeg(False{},d,em(XCallSym{"p111_rt_op"},xeg(True{},d,em(XMovRI32{1,3},em(XMovRR{2,4},
    em(XMovRI32{6,73},xbj(b,7,em(XStore{4,8,1},gp(b,1,i,em(XStore{4,16,0},xc6(0,g0(U32.is_ne(g,0),
    em(XLoad{0,4,8},xb2(b,Nil{},72,[a,i],e)),s=>em(XAluRI{c,0,U32.sub(g,1)},s),s=>em(XAluRR{c,0,1},
    gp(b,1,j,s)))))))))))))))
def xie(+b:XB,+j:U32,+a:U32,+i:U32,+o:U32,+f:U32,+h:U32,+k:U32,+d:U32,l:List<&2,X64Inst>,+e:List<&2,
  X64Inst>)->XA:
  +g=U32.is_ne(k,0)
  xbi(List<&2,X64Inst>,XA,U32.is_ne(h,0),l,m=>xbm(Bool.and(g,xbl(b)),g,b,k,d,2,3,xa3(g,b,j,a,
    em(XStore{7,0,0},xc6(0,em(XAluRI{f,0,U32.sub(h,1)},vh(Bool.not(g),em(XLoad{0,7,0},xap(g,b,k,
    xak(False{},b,a),a,i,d,U32.add(d,1),m)),p=>em(XJcc{5,d},em(XShift{9,1,57,False{}},em(XMovRR{1,
    0},p)))))))),e,c=>xei(b,j,a,i,o,f,h,c)),m=>XA{xei(b,j,a,i,o,f,h,m),d,e})
def xif(+a:XB,+b:U32,+i:U32,+c:U32,e:List<&2,X64Inst>)->List<&2,X64Inst>:
  +f=jn(a,b)
  +g=em(XShift{8,7,3,False{}},em(XAluRI{5,7,U32.sub(U32.shln(1,U32.to_nat(c)),1)},gp(a,7,i,e)))
  Bool.pick(List<&2,X64Inst>,zv(f),em(XAluRR{0,7,f},g),em(XAluRR{0,7,2},gp(a,2,b,g)))
def xow(+f:XB,d:RaVec<U32>,i:U32,j:U32,+m:U32,+a:U32,k:List<&2,X64Inst>,h:List<&2,X64Inst>)->XA:
  +c=U32.sub(i,1000)
  +l=U32.shln(1,U32.to_nat(c))
  +e=U32.is_eq(hd(f,d,m),1)
  +o=gp(f,7,j,gp(f,0,m,k))
  +b=Bool.and(Bool.not(e),U32.is_ge(c,3))
  g=em(XLabel{U32.add(a,3)},xch(False{},c,l,U32.add(a,2),em(XLabel{U32.add(a,1)},em(XJmp{U32.add(a,
    3)},xch(True{},c,l,a,em(XJcc{5,U32.add(a,1)},em(XTestRR{0,0},o)))))))
  XA{Bool.pick(List<&2,X64Inst>,b,g,xch(e,c,l,a,o)),U32.add(a,4),h}
def xkp(+b:XB,+f:RaVec<U32>,+c:U32,h:List<&2,U32>,j:List<&2,U32>,+d:U32,+e:List<&2,X64Inst>,
  +a:List<&2,X64Inst>)->XA:
  match h j:
    case _ Con{g,Con{+i,Con{+v,_}}}:
      +m=jn(b,v)
      low_if(XA,U32.is_ge(c,1200),_=>XA{g0(zv(m),xif(b,g,i,U32.sub(c,1200),e),k=>em(XStore{7,0,m},
        k),k=>em(XStore{7,0,0},gp(b,0,v,k))),d,a},_=>XA{e,d,a})
    case Con{+o,_} Con{+g,Con{+i,Nil{}}}:
      +l=jn(b,o)
      +p=Bool.pick(U32,Bool.and(zv(l),U32.is_ne(l,7)),l,0)
      low_if(XA,U32.is_ge(c,1100),_=>XA{kd(b,o,p,em(XLoad{p,7,0},xif(b,g,i,U32.sub(c,1100),e))),d,
        a},_=>xow(b,f,c,g,i,d,e,a))
    case Nil{} Con{g,Con{q,Nil{}}}: low_if(XA,U32.is_lt(c,1100),_=>xow(b,f,c,g,q,d,e,a),_=>XA{e,d,
      a})
    case _ _: XA{e,d,a}
def xrj(s:Bool,+b:XB,+h:RaVec<U32>,uc:RaVec<U32>,+l:U32,+f:List<&2,U32>,+g:List<&2,U32>,+e:U32,
  +j:List<&2,X64Inst>,+d:List<&2,X64Inst>)->XA:
  match s l f g:
    case False{} _ _ _: XA{xlb(b,l,f,g,j),e,d}
    case True{} 71 Con{+m,_} Con{vd,Con{+y,_}}:
      +dc=hd(b,h,vd)
      +c=U32.sub(dc,1)
      +p=U32.is_eq(hd(b,h,y),1)
      +nw=U32.shln(1,U32.to_nat(c))
      low_if(XA,Bool.and(U32.is_ne(dc,0),U32.is_le(c,12)),_=>xbm(False{},False{},b,0,e,1,3,kd(b,m,0,
        em(XAluRR{6,0,2},em(XMovRI64{0,0,U32.or(100663296,U32.shln(c,8n))},xch(p,c,nw,U32.add(e,2),
        xou(b,U32.mul(c,8),U32.add(256,U32.mul(c,8)),nw,e,vh(Bool.not(Bool.or(p,xkm(b,y))),gp(b,0,y,
        j),a=>em(XJcc{5,e},em(XShift{9,1,57,False{}},em(XMovRR{1,0},a))))))))),d,cl=>xa4(b,
        "p111_rt_op",f,71,g,cl)),_=>XA{xa4(b,"p111_rt_op",f,71,g,j),e,d})
    case True{} 72 Con{o,Con{z,_}} Con{a,Con{i,_}}: xdq(True{},b,o,z,a,i,f,g,e,j,d)
    case True{} 73 Con{m,_} Con{+a,Con{i,Con{+v,_}}}: xid(Bool.or(xho(Bool,xdx(b,a),_=>_=>sc=>sc),
      Bool.or(U32.is_eq(xf8(b,v),2),xfa(b,v))),b,m,f,g,a,i,v,e,j,d)
    case True{} 79 Con{m,_} Con{+a,Con{i,Con{+v,_}}}: xid(True{},b,m,f,g,a,i,v,e,j,d)
    case True{} 74 Con{o,Con{+r,_}} Con{+a,Con{i,Con{+v,_}}}:
      +k=U32.is_zero(fc(xdd(b),r,uc))
      +dp=xak(True{},b,a)
      +x=U32.is_ne(dp,0)
      +t=Bool.or(xkm(b,v),Bool.or(xfa(b,v),xho(Bool,xdx(b,a),_=>_=>sc=>sc)))
      xbm(Bool.and(x,Bool.and(t,xbl(b))),x,b,dp,e,2,3,vh(Bool.not(k),xa3(x,b,o,a,xg7(t,b,v,e,
        vx(Bool.not(k),XLoad{2,7,0},xap(x,b,dp,xak(False{},b,a),a,i,e,U32.add(e,1),j)))),a0=>kd(b,r,
        2,a0)),d,a5=>xb2(b,f,74,g,a5))
    case True{} 75 Con{o,Con{a6,_}} Con{+a,_}: XA{kd(b,a6,0,xft(b,o,a,xgb(gp(b,6,a,j)))),e,d}
    case True{} 78 Con{z,_} Con{a,Con{i,_}}: xdq(False{},b,0,z,a,i,f,g,e,j,d)
    case True{} 80 Con{o,_} Con{+a,Con{i,Con{+w,_}}}: xie(b,o,a,i,w,0,hd(b,h,w),xak(True{},b,a),e,j,
      d)
    case True{} 81 Con{o,_} Con{+a,Con{i,Con{+w,_}}}: xie(b,o,a,i,w,1,hd(b,h,w),xak(True{},b,a),e,j,
      d)
    case _ _ _ _: Bool.pick(XA,U32.is_ge(l,1000),xkp(b,h,l,f,g,e,j,d),XA{xlb(b,l,f,g,j),e,d})
def fe(b:Nat,v:U32,a:RaVec<U32>)->RaVec<U32>:
  match a:
    case RVEmpty{}: RVEmpty{}
    case _: y2(b,v,0,a)
def xlc(b:Nat,c:IrOp,a:RaVec<U32>)->RaVec<U32>:
  match a:
    case RVEmpty{}: RVEmpty{}
    case _: ra_vec_set_all(U32,b,0,opt_op_dsts(c),a)
def xej(e:Bool,c:Nat,a:U32,b:U32,d:RaVec<U32>)->RaVec<U32>:
  match e:
    case True{}: y2(c,a,U32.add(b,1),d)
    case False{}: fe(c,a,d)
def xig(a:Bool,e:Nat,f:IrOp,c:RaVec<U32>)->RaVec<U32>:
  match a f:
    case False{} _: c
    case True{} IConst{d,+b}: xej(U32.is_lt(b,2147483647),e,d,b,c)
    case True{} _: xlc(e,f,c)
def xmh(b:Bool,+e:XB,+h:Nat,a:RaVec<U32>,i:IrOp,d:RaVec<U32>)->RaVec<U32>:
  match b i:
    case False{} _: d
    case True{} IUn{f,4,g}:
      +j=hd(e,a,g)
      xej(Bool.and(U32.is_gt(j,1),U32.is_le(U32.sub(j,1),65535)),h,f,U32.sub(j,1),d)
    case True{} _: xlc(h,i,d)
def xld(+a:U32,+b:U32)->U32: Bool.pick(U32,U32.is_zero(a),b,Bool.pick(U32,U32.is_zero(b),a,U32.min(
  a,b)))
def xox(h:Bool,+g:XB,+e:Nat,+c:RaVec<U32>,m:IrOp,+d:RaVec<U32>)->RaVec<U32>:
  match h m:
    case False{} _: d
    case True{} IConst{a,+i}: xej(U32.is_lt(i,4294967295),e,a,i,d)
    case True{} ICopy{+a,j}:
      +u=fc(e,j,d)
      Bool.pick(RaVec<U32>,U32.is_ne(u,0),y2(e,a,u,d),fe(e,a,d))
    case True{} ICmp{a,_,_,_}: y2(e,a,2,d)
    case True{} IBin{+a,5,+l,+r}:
      +f=hd(g,c,r)
      +k=hd(g,c,l)
      +b=xld(xld(Bool.pick(U32,Bool.and(U32.is_ne(f,0),U32.is_lt(U32.sub(f,1),2147483648)),f,0),
        Bool.pick(U32,Bool.and(U32.is_ne(k,0),U32.is_lt(U32.sub(k,1),2147483648)),k,0)),xld(fc(e,l,
        d),fc(e,r,d)))
      Bool.pick(RaVec<U32>,U32.is_ne(b,0),y2(e,a,b,d),fe(e,a,d))
    case True{} IBin{+a,4,_,r}:
      +f=hd(g,c,r)
      Bool.pick(RaVec<U32>,U32.is_ge(f,2),y2(e,a,U32.sub(f,1),d),fe(e,a,d))
    case True{} IBin{+a,9,l,r}:
      +f=hd(g,c,r)
      +o=fc(e,l,d)
      Bool.pick(RaVec<U32>,Bool.and(U32.is_ge(f,2),U32.is_le(f,32)),y2(e,a,U32.add(U32.shrn(
        Bool.pick(U32,U32.is_ne(o,0),U32.sub(o,1),4294967295),U32.to_nat(U32.sub(f,1))),1),d),fe(e,
        a,d))
    case True{} IBin{+a,3,_,r}:
      +f=hd(g,c,r)
      Bool.pick(RaVec<U32>,U32.is_ge(f,3),y2(e,a,U32.add(U32.div(4294967295,U32.sub(f,1)),1),d),
        fe(e,a,d))
    case True{} _: xlc(e,m,d)
def xql(+b:XB,+a:RaVec<U32>,g:IrOp)->U32:
  match g:
    case IBin{+d,+c,e,f}: Bool.pick(U32,Bool.and(Bool.and(Bool.and(U32.is_ge(c,10),U32.is_le(c,13)),
      Bool.not(xa2(jn(b,d)))),U32.is_zero(Bool.pick(U32,U32.is_ne(Bool.pick(U32,Bool.and(xbh(b),
      U32.is_eq(c,13)),fc(xdd(b),e,a),0),0),fc(xdd(b),f,a),0))),U32.add(d,1),0)
    case _: 0
def xdf(n:Nat,+b:XB,+a:RaVec<U32>,+d:RaVec<U32>,+e:U32,f:List<&2,IrOp>)->Bool:
  match n f:
    case 0n _: False{}
    case _ Nil{}: False{}
    case 1n+p Con{IConst{_,_},t}: xdf(p,b,a,d,e,t)
    case 1n+p Con{IUn{i,4,j},t}:
      +g=hd(b,a,j)
      xdf(p,b,a,xej(Bool.and(U32.is_gt(g,1),U32.is_le(U32.sub(g,1),65535)),xdd(b),i,U32.sub(g,1),d),
        e,t)
    case _ Con{IBin{_,13,+l,+r},_}:
      +h=xdd(b)
      Bool.and(Bool.or(U32.is_eq(l,e),U32.is_eq(r,e)),Bool.and(U32.is_ne(fc(h,l,d),0),U32.is_ne(fc(
        h,r,d),0)))
    case _ _: False{}
def xle(+b:XB,+d:RaVec<U32>,+e:RaVec<U32>,+i:RaVec<U32>,o:IrOp,f:List<&2,IrOp>)->Bool:
  match o f:
    case IFlt{a,_} _: Bool.and(xbh(b),U32.is_zero(fc(xdd(b),a,i)))
    case IUn{+a,4,j} _:
      +k=xdd(b)
      +u=fc(k,a,i)
      +m=hd(b,d,j)
      Bool.and(xbh(b),Bool.or(U32.is_zero(u),Bool.and(Bool.and(U32.is_eq(u,1),Bool.and(U32.is_gt(m,
        1),U32.is_le(U32.sub(m,1),65535))),xdf(4n,b,d,y2(k,a,U32.add(U32.sub(m,1),1),e),a,f))))
    case IBin{+a,+h,_,_} Con{IBin{_,+g,l,r},_}: Bool.and(Bool.and(xbh(b),Bool.and(U32.is_ge(h,10),
      U32.is_le(h,13))),Bool.and(U32.is_eq(fc(xdd(b),a,i),1),Bool.and(Bool.and(U32.is_ge(g,10),
      U32.is_le(g,13)),Bool.or(U32.is_eq(l,a),U32.is_eq(r,a)))))
    case _ _: False{}
def xmw(e:Bool,f:Bool,g:Bool,+c:XB,a:U32,b:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  match e f g:
    case _ True{} True{}: em(XMovRR{0,1},em(XMovRR{2,0},em(XMovRR{1,2},d)))
    case True{} True{} False{}: gp(c,0,a,gp(c,2,b,d))
    case True{} False{} _: gp(c,2,b,gp(c,0,a,d))
    case False{} True{} False{}: kd(c,a,0,kd(c,b,2,d))
    case False{} False{} _: kd(c,b,2,kd(c,a,0,d))
def xmx(+a:XB,+d:U32,+b:U32,+c:List<&2,X64Inst>)->List<&2,X64Inst>:
  +e=jn(a,d)
  Bool.pick(List<&2,X64Inst>,zv(e),em(XLoad{e,5,b},c),kd(a,d,0,em(XLoad{0,5,b},c)))
def xlf(+a:XB,+d:Bool,+b:List<&2,U32>,+e:U32,+f:U32,+g:List<&2,X64Inst>,+c:List<&2,X64Inst>)->XA:
  match a b:
    case XB{True{},_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,X0{_,_,_,_,+h,i,j},_,_}} Con{k,
      Con{l,Nil{}}}: low_if(XA,Bool.and(U32.is_ne(h,0),U32.is_eq(U32.sub(h,1),e)),u=>XA{xmx(a,l,j,
      xmx(a,k,i,g)),f,c},u=>xga(True{},d,a,b,e,f,g,c))
    case _ _: xga(xbh(a),d,a,b,e,f,g,c)
def xj1(b:XB,c:U32)->Bool:
  match b:
    case XB{True{},_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,X0{_,_,_,_,+a,_,_},_,_}}:
      Bool.and(U32.is_ne(a,0),U32.is_eq(U32.sub(a,1),c))
    case _: False{}
def xd2(+c:U32,+e:U32,b:List<&2,U32>,d:List<&2,X64Inst>)->List<&2,X64Inst>: em(XExtReloc{1,"",e},
  opt_foldl0(~U32,~List<&2,X64Inst>,~(v=>a=>em(XExtReloc{1,"",v},a)),b,em(XExtReloc{2,"",c},d)))
def xfu(+a:XB,c:RaVec<U32>,d:U32,n:U32)->Bool:
  +b=fc(xdd(a),d,c)
  Bool.and(U32.is_ne(b,0),U32.is_le(U32.sub(b,1),n))
def xg8(+g:XB,+f:Bool,+c:U32,+l:U32,+p:U32,+h:List<&2,U32>,+n:U32,+i:U32,+e:U32,m:List<&2,
  X64Inst>)->List<&2,X64Inst>:
  +b=jn(g,l)
  +d=Bool.and(f,Bool.and(zv(b),Bool.and(U32.is_ne(b,4),Bool.or(U32.is_ne(c,0),U32.is_ne(b,0)))))
  em(XExtReloc{4,"",U32.or(Bool.pick(U32,U32.is_ne(c,0),c,0),U32.or(U32.shln(Bool.pick(U32,d,b,1),
    4n),U32.or(U32.shln(i,8n),U32.shln(e,12n))))},vh(U32.is_zero(c),g0(f,m,a=>vh(Bool.not(d),a,o=>
    gp(g,1,l,o)),a=>em(XCmov{3,1,2},em(XCmpRI{1,n},em(XMovRI32{2,n},gp(g,1,l,a))))),a=>xd2(0,p,h,
    a)))
def xjd(+b:XB,+h:U32,+j:U32,+d:U32,+k:Bool,+f:U32,l:List<&2,X64Inst>,i:List<&2,X64Inst>)->XA:
  +a=U32.add(f,2)
  +e=U32.add(f,3)
  m=em(XLabel{a},em(XStore{7,h,d},xib(b,xef(2,em(XLabel{U32.add(f,1)},xg6(6,j,f,l))))))
  q=em(XJmp{a},em(XStore{7,h,0},xib(b,xef(2,em(XLoad{2,4,0},xfr(d,k,xib(b,em(XMovRR{2,1},em(XStore{
    4,0,2},em(XJcc{4,e},em(XTestRR{1,1},em(XLoad{1,6,0},em(XLoad{6,7,8},xbj(b,7,em(XJcc{5,U32.add(f,
    1)},em(XCmpRI{1,2},em(XShift{9,1,56,False{}},em(XMovRR{1,d},em(XLabel{f},i)))))))))))))))))))
  XA{m,U32.add(f,4),xqc(b,"p118_rt_finish",e,a,c=>em(XMovRR{2,6},em(XMovRR{1,d},em(XStore{7,h,1},
    em(XMovRI64{1,4294967295,4294967295},xib(b,xef(2,em(XMovRR{6,2},c))))))),c=>xjc(b,c),q)}
def xmy(+b:XB,a5:RaVec<String>,u:RaVec<Bool>,o:Bool,i:RaVec<U32>,v:RaVec<U32>,ub:RaVec<U32>,as:U32,
  uc:RaVec<U32>,op:IrOp,f:List<&2,X64Inst>,d:List<&2,X64Inst>,+e:U32)->XA:
  match op:
    case IConst{+c,q}: XA{vh(Bool.not(xnl(b,c)),f,a=>xa7(b,c,q,a)),e,d}
    case IFlt{c,af}: XA{vh(Bool.not(o),f,a=>xa7(b,c,af,a)),e,d}
    case ICopy{c,h}: XA{xoq(b,c,h,f),e,d}
    case IBin{c,14,k,l}: XA{kd(b,c,0,em(XAluRR{0,0,1},gp(b,1,l,gp(b,0,k,f)))),e,d}
    case IBin{+c,15,+k,+l}:
      +j=jn(b,c)
      +w=jn(b,l)
      +g=xfc(j,0)
      +rc=hd(b,i,l)
      +rg=zv(w)
      a1=g0(U32.is_ne(rc,0),f,a=>kd(b,c,g,em(XAluRI{1,g,U32.sub(rc,1)},gp(b,g,k,a))),a=>g0(Bool.and(
        xbh(b),Bool.and(zv(j),U32.is_ne(j,w))),a,a0=>em(XAluRR{1,j,Bool.pick(U32,rg,w,1)},
        vh(Bool.not(rg),gp(b,j,k,a0),a2=>gp(b,1,l,a2))),a0=>kd(b,c,0,em(XAluRR{1,0,1},gp(b,1,l,gp(b,
        0,k,a0))))))
      XA{a1,e,d}
    case IBin{+c,16,+k,+l}:
      +g=xfc(jn(b,c),0)
      +rc=hd(b,i,l)
      +aj=Bool.pick(U32,U32.is_ne(rc,0),U32.sub(rc,1),0)
      a1=g0(U32.is_zero(aj),f,a=>xoq(b,c,k,a),a=>kd(b,c,g,em(XShift{11,g,aj,False{}},gp(b,g,k,a))))
      XA{a1,e,d}
    case IBin{c,+al,k,l}: XA{xmg(b,U32.is_ge(al,10),o,i,v,as,c,al,k,l,e,f),U32.add(e,1),d}
    case IUn{c,at,h}: XA{vh(Bool.not(o),f,a=>xrl(b,i,c,at,h,a)),e,d}
    case ICmp{c,+am,k,l}: XA{xby(b,i,U32.is_ge(am,6),c,am,k,l,f),e,d}
    case ICallDirect{c,+a7,x}:
      +r2=xk6(b,a7)
      a1=vh(U32.is_ne(r2,0),xc5(b,xai(a5,a7),x,f),a=>g0(U32.is_ge(r2,65536),a,a3=>em(XCallSym{
        "p111_rt_ctor"},em(XMovRI32{1,3},em(XMovRR{2,4},em(XMovRI32{6,U32.sub(U32.and(r2,65535),1)},
        xbj(b,7,em(XStore{4,16,1},em(XStore{4,8,2},em(XStore{4,0,0},a3)))))))),a2=>em(XCallSym{
        "p111_rt_ctor"},em(XMovRI32{1,2},em(XMovRR{2,4},em(XMovRI32{6,U32.sub(r2,1)},xbj(b,7,
        em(XStore{4,8,2},em(XStore{4,0,0},em(XCvt{3,2,0},a2))))))))))
      XA{kd(b,c,0,a1),e,d}
    case ICallClosure{c,a7,+a8}:
      a2=em(XMovRI32{1,b5k_u32_list_len(a8)},em(XMovRR{2,4},em(XMovRI32{6,a7},xbj(b,7,xbq(True{},b,
        a8,0,f)))))
      XA{kd(b,c,0,em(XCallSym{"p111_rt_closure"},a2)),e,d}
    case IApply{c,au,av}: XA{kd(b,c,0,em(XCallSym{"$b5k_apply"},xbj(b,7,gp(b,2,av,gp(b,6,au,f))))),
      e,d}
    case ICtor{c,y,m}: xqd(b,c,y,m,e,f,d)
    case ITake{z,+h}: xlf(b,Bool.and(xbh(b),xbk(xdd(b),h,u)),z,h,e,f,d)
    case ITag{+c,+h}:
      +g=xhp(b,c)
      a1=g0(xbh(b),f,a=>kd(b,c,g,em(XAluRI{5,g,65535},em(XShift{9,g,40,False{}},gp(b,g,h,a)))),a=>
        kd(b,c,0,em(XCallSym{"p111_rt_tag"},xbj(b,7,gp(b,6,h,a)))))
      XA{a1,e,d}
    case IKeep{c,+h}: xq0(True{},xbh(b),Bool.or(xkm(b,h),xdy(b,h)),b,c,h,e,f,d)
    case ISink{+h}: xq0(False{},xbh(b),Bool.or(Bool.or(xkm(b,h),xj1(b,h)),xdy(b,h)),b,0,h,e,f,d)
    case IReuse{c,+a9,y,+m}:
      +ad=b5k_u32_list_len(m)
      xkn(Bool.and(Bool.and(xon(b),Bool.and(U32.is_gt(ad,0),U32.is_le(ad,8))),xbk(xdd(b),a9,u)),b,c,
        a9,y,m,ad,e,f,d)
    case IStatic{c,aw}: XA{kd(b,c,0,em(XLoad{0,0,U32.mul(aw,8)},em(XLeaRip{0,"p111_static_image"},
      f))),e,d}
    case IArrOp{z,ax,x}: xrj(xbh(b),b,i,uc,ax,z,x,e,f,d)
    case IAlloca{+c,+ae}: XA{g0(U32.is_zero(ae),f,a=>kd(b,c,4,a),a=>kd(b,c,0,em(XAluRI{0,0,256},
      em(XMovRR{0,4},a)))),e,d}
    case ILoad{+c,r,+p}: XA{g0(U32.is_ge(p,65536),gp(b,0,r,f),a=>xop(b,c,0,em(XXmmLoad{0,0,U32.mul(
      U32.sub(p,65536),4)},a)),a=>kd(b,c,0,em(XLoad{0,0,U32.mul(p,8)},a))),e,d}
    case IStore{+r,+p,+q}: XA{g0(U32.is_ge(p,65536),f,a=>em(XXmmStore{0,U32.mul(U32.sub(p,65536),4),
      32},gp(b,0,r,xh8(b,0,q,a))),a=>em(XStore{0,U32.mul(p,8),1},gp(b,1,q,gp(b,0,r,a)))),e,d}
    case IMutField{b0,+aa,+q}:
      +s=d
      +t=jn(b,q)
      +vg=Bool.and(zv(t),Bool.and(U32.is_ne(t,6),U32.is_ne(t,7)))
      xbi(List<&2,X64Inst>,XA,xkm(b,q),vh(Bool.not(vg),gp(b,2,b0,f),a=>gp(b,0,q,a)),a=>XA{em(XStore{
        7,U32.mul(U32.and(aa,15),8),Bool.pick(U32,vg,t,0)},xib(b,xef(2,a))),e,s},a=>xjd(b,U32.mul(
        U32.and(aa,15),8),U32.shrn(aa,4n),Bool.pick(U32,vg,t,0),vg,e,a,s))
    case ILut{+c,+iv,+dv,+a4}:
      +n=b5k_u32_list_len(a4)
      +j=jn(b,c)
      +g=Bool.pick(U32,Bool.and(xbh(b),zv(j)),j,0)
      a1=xg8(b,Bool.and(xbh(b),xfu(b,ub,iv,n)),xk8(b,dv,a4),iv,dv,a4,n,g,0,f)
      XA{kd(b,c,g,a1),e,d}
    case IFail{ap}: XA{em(XCallSym{"p111_rt_fail"},em(XMovRI32{6,ap},xbj(b,7,f))),e,d}
def xb6(+d:U32,c:List<&2,IrSwitchArm>,e:List<&2,X64Inst>)->List<&2,X64Inst>: opt_foldl(~IrSwitchArm,
  ~U32,~List<&2,X64Inst>,~(r=>a=>g=>opt_un_arm(List<&2,X64Inst>,a,f=>b=>em(XJcc{4,b},em(XCmpRI{r,f},
  g)))),d,c,e)
def xmz(+e:U32,+a:U32,b:List<&2,IrSwitchArm>)->List<&2,IrSwitchArm>:
  match b:
    case Nil{}: Con{IrArm{e,a},Nil{}}
    case Con{IrArm{+f,+c},+d}: Bool.pick(List<&2,IrSwitchArm>,U32.is_le(e,f),Con{IrArm{e,a},
      Con{IrArm{f,c},d}},Con{IrArm{f,c},xmz(e,a,d)})
type Xw is Data:
  Xw{lo:List<&2,IrSwitchArm>,mtag:U32,mtgt:U32,hi:List<&2,IrSwitchArm>}
def xih(n:Nat,c:List<&2,IrSwitchArm>,b:List<&2,IrSwitchArm>)->Xw:
  match n c:
    case 0n Con{IrArm{d,e},f}: Xw{b5k_list_rev(IrSwitchArm,b),d,e,f}
    case 1n+p Con{a,t}: xih(p,t,Con{a,b})
    case _ _: Xw{b5k_list_rev(IrSwitchArm,b),0,0,Nil{}}
type Xm is Data:
  Xm{has_lbl:Bool,lbl:U32,arms:List<&2,IrSwitchArm>,n:U32}
type Xn is Data:
  Xn{todo:List<&2,Xm>,st:XA}
def xg9(+a:U32,+h:U32,b:List<&2,Xm>,i:XA)->XA:
  match b i:
    case Nil{} _: i
    case Con{Xm{j,k,c,_},d} XA{f,g,e}: xg9(a,h,d,XA{em(XJmp{h},xb6(a,c,vx(j,XLabel{k},f))),g,e})
def xno(h:Xw,g:U32,+b:U32,n:U32,c:List<&2,Xm>,i:List<&2,X64Inst>,+a:U32,d:List<&2,X64Inst>)->Xn:
  Xw{j,e,f,k}=h
  Xn{Con{Xm{False{},0,j,b},Con{Xm{True{},a,k,U32.sub(U32.sub(n,b),1)},c}},XA{em(XJcc{7,a},em(XJcc{4,
    f},em(XCmpRI{g,e},i))),U32.add(a,1),d}}
def xfe(e:Nat,+a:U32,+j:U32,f:Xn)->XA:
  match e f:
    case _ Xn{Nil{},k}: k
    case 0n Xn{g,k}: xg9(a,j,g,k)
    case 1n+p Xn{Con{Xm{q,r,+b,+n},+c},XA{l,+h,+d}}:
      +m=p
      +o=vx(q,XLabel{r},l)
      low_if(XA,U32.is_le(n,3),_=>xfe(m,a,j,Xn{c,XA{em(XJmp{j},xb6(a,b,o)),h,d}}),_=>xfe(m,a,j,
        xno(xih(U32.to_nat(U32.shrn(n,1n)),b,Nil{}),a,U32.shrn(n,1n),n,c,o,h,d)))
def xeq(a:List<&2,IrSwitchArm>,+c:U32,+d:U32)->U32&U32:
  match a:
    case Nil{}: (c,d)
    case Con{IrArm{+t,_},b}: xeq(b,U32.min(c,t),U32.max(d,t))
def xm1(+k:U32,b:List<&2,IrSwitchArm>)->List<&2,IrSwitchArm>:
  match b:
    case Nil{}: Nil{}
    case Con{IrArm{+t,c},+a}: low_if(List<&2,IrSwitchArm>,U32.is_lt(t,k),_=>xm1(k,a),_=>Con{IrArm{t,
      c},a})
def xnp(d:Bool,e:U32,t:U32,b:U32,a:List<&2,IrSwitchArm>,c:List<&2,X64Inst>)->List<&2,
  IrSwitchArm>&List<&2,X64Inst>:
  match d:
    case True{}: (a,em(XJcc{15,b},c))
    case False{}: (Con{IrArm{t,b},a},em(XJcc{15,e},c))
def xpo(k:U32,e:U32,a:List<&2,IrSwitchArm>,b:List<&2,X64Inst>)->List<&2,IrSwitchArm>&List<&2,
  X64Inst>:
  match a:
    case Nil{}: (Nil{},em(XJcc{15,e},b))
    case Con{IrArm{+t,d},c}: xnp(U32.is_eq(t,k),e,t,d,c,b)
def xj2(c:Nat,+k:U32,+d:U32,a:List<&2,IrSwitchArm>,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match c:
    case 0n: b
    case 1n+p: ra_un_pair(List<&2,IrSwitchArm>,List<&2,X64Inst>,List<&2,X64Inst>,xpo(k,d,xm1(k,a),
      b),e=>f=>xj2(p,U32.add(k,1),d,e,f))
def xii(m:Bool,+e:U32,c:List<&2,IrSwitchArm>,+n:U32,+h:U32,+d:U32,+i:U32,l:XA)->XA:
  match m l:
    case True{} XA{j,k,f}:
      +g=Bool.pick(U32,U32.is_ne(h,0),0,e)
      p=em(XExtReloc{5,"",U32.or(g,U32.shln(d,8n))},em(XJcc{3,i},em(XCmpRI{g,d},vh(U32.is_ne(h,0),j,
        a=>em(XAluRI{1,0,h},vx(U32.is_ne(e,0),XMovRR{0,e},a))))))
      XA{em(XExtReloc{6,"",0},xj2(U32.to_nat(d),h,i,c,p)),k,f}
    case False{} _: xfe(U32.to_nat(U32.mul(n,2)),e,i,Xn{Con{Xm{False{},0,c,n},Nil{}},l})
def xg4(+c:U32,b:List<&2,IrSwitchArm>,+n:U32,+d:U32,+e:U32,+f:U32,g:XA)->XA:
  +a=U32.add(U32.sub(e,d),1)
  xii(Bool.and(U32.is_ne(c,4),Bool.and(U32.is_le(d,2147483647),Bool.and(U32.is_le(d,e),Bool.and(
    U32.is_le(a,256),U32.is_ge(U32.mul(n,2),a))))),c,b,n,d,a,f,g)
def xje(c:Bool,+e:U32,d:List<&2,IrSwitchArm>,+n:U32,+j:U32,k:XA)->XA:
  match c k:
    case False{} XA{h,i,f}: XA{em(XJmp{j},xb6(e,d,h)),i,f}
    case True{} _:
      +b=opt_foldl0(~IrSwitchArm,~List<&2,IrSwitchArm>,~(a=>l=>opt_un_arm(List<&2,IrSwitchArm>,a,m=>
        g=>xmz(m,g,l))),d,Nil{})
      ra_un_pair(U32,U32,XA,xeq(b,4294967295,0),o=>p=>xg4(e,b,n,o,p,j,k))
def xij(+b:Bool,f:XB,c:X64Inst,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  match f:
    case XB{_,_,_,_,_,_,_,_,g,_,XI{True{},_,_,_,_,_,_,_,_,_,_,_,_,X0{h,_,_,_,_,_,_},_,_}}:
      g0(Bool.and(b,U32.is_ne(U32.and(h,8),0)),d,a=>em(XJmp{2147614717},a),a=>em(c,xad(False{},
      b5k_list_rev(U32,g),a)))
    case XB{_,_,_,_,_,_,_,_,Nil{},_,_}: em(c,em(XPop{5},em(XMovRR{4,5},d)))
    case XB{_,_,_,_,_,_,_,e,g,_,_}: em(c,em(XPop{5},xad(False{},b5k_list_rev(U32,g),em(XAddRsp{e},
      d))))
def xcp(x:U32,a:List<&2,U32>)->Bool: b5k_chk_u32_mem(a,x)
def xha(a:Bool,x:U32,+b:List<&2,U32>)->List<&2,U32>: Bool.pick(List<&2,U32>,a,Con{x,b},b)
def xbd(+h:Bool,+d:XB,+a:List<&2,U32>,e:List<&2,U32>,+f:U32,g:List<&2,U32>)->List<&2,U32>:
  match e:
    case Nil{}: g
    case Con{r,t}:
      +b=jn(d,r)
      +c=jn(d,f)
      xbd(h,d,a,t,U32.add(f,1),xha(Bool.and(U32.is_ne(b,c),Bool.or(Bool.not(h),xcp(c,a))),b,g))
def xer(+e:XB,+j:Bool,+b:List<&2,U32>,+d:List<&2,U32>,g:List<&2,U32>,+f:U32,h:List<&2,X64Inst>)->
  List<&2,X64Inst>:
  match g:
    case Nil{}: h
    case Con{+r,t}:
      +c=jn(e,f)
      xer(e,j,b,d,t,U32.add(f,1),vh(Bool.and(U32.is_ne(jn(e,r),c),Bool.pick(Bool,j,Bool.and(xcp(c,
        b),Bool.not(xcp(c,d))),Bool.not(xcp(c,b)))),h,a=>xoq(e,f,r,a)))
def xd3(+d:XB,+b:Bool,+e:List<&2,U32>,+f:List<&2,U32>,l:List<&2,U32>,+g:U32,m:List<&2,X64Inst>)->
  List<&2,X64Inst>:
  match l:
    case Nil{}: m
    case Con{+r,t}:
      +j=jn(d,r)
      +c=jn(d,g)
      +h=Bool.pick(U32,b,j,c)
      +i=U32.mul(g,8)
      xd3(d,b,e,f,t,U32.add(g,1),vh(Bool.and(U32.is_ne(j,c),Bool.and(xcp(c,e),xcp(c,f))),m,a=>g0(b,
        a,o=>g0(xa2(h),o,k=>em(XXmmStore{4,i,U32.sub(h,20)},k),k=>em(XStore{4,i,0},gp(d,0,r,k))),o=>
        g0(xa2(h),o,k=>em(XXmmLoad{U32.sub(h,20),4,i},k),k=>kd(d,g,0,em(XLoad{0,4,i},k))))))
def xfv(+c:U32,+d:U32,+e:U32,+b:U32,f:List<&2,X64Inst>)->List<&2,X64Inst>: g0(U32.is_eq(d,b),f,a=>
  em(XJcc{U32.xor(c,1),e},a),a=>g0(U32.is_eq(e,b),a,g=>em(XJcc{c,d},g),g=>em(XJmp{e},em(XJcc{c,d},
  g))))
def xik(c:Bool,+f:XB,+b:U32,i:U32,j:U32,g:U32,h:List<&2,X64Inst>)->List<&2,X64Inst>:
  +d=xaa(f,b)
  xfv(5,i,j,g,g0(c,h,a=>g0(U32.is_ge(b,100),a,e=>Con{XStore{5,d,0},Con{XAluRI{1,0,1},Con{XLoad{0,5,
    d},e}}},e=>em(XAluRI{1,b,1},e)),a=>g0(U32.is_ge(b,100),a,e=>em(XTestRR{0,0},Con{XLoad{0,5,d},
    e}),e=>em(XTestRR{b,b},e))))
def xkq(+b:XB,f:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  match b:
    case XB{True{},_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,c,_,_,_,XG{_,_,_,_,+e,g,h,i,_},_}}:
      g0(U32.is_ne(e,0),d,a=>xik(i,b,jn(b,U32.sub(e,1)),g,h,f,a),a=>em(XJmp{c},a))
    case _: em(XJmp{0},d)
type Xz is Data:
  Xz{cnt:U32,d0:U32,s0:U32,d1:U32,s1:U32}
def xek(+f:XB,+b:List<&2,U32>,+c:List<&2,U32>,h:List<&2,U32>,+i:U32,j:Xz)->Xz:
  match h j:
    case Nil{} _: j
    case Con{+r,t} Xz{+e,+m,+o,+p,+q}:
      +d=jn(f,r)
      +a=jn(f,i)
      +g=Bool.and(U32.is_ne(d,a),Bool.and(xcp(a,b),xcp(a,c)))
      +k=Bool.and(g,U32.is_zero(e))
      +l=Bool.and(g,U32.is_eq(e,1))
      xek(f,b,c,t,U32.add(i,1),Xz{Bool.pick(U32,g,U32.add(e,1),e),Bool.pick(U32,k,a,m),Bool.pick(
        U32,k,d,o),Bool.pick(U32,l,a,p),Bool.pick(U32,l,d,q)})
def xpp(+d:XB,+a:List<&2,U32>,+b:List<&2,U32>,+c:List<&2,U32>,g:U32,+i:List<&2,X64Inst>,j:Xz)->
  List<&2,X64Inst>:
  Xz{h,+e,+k,+f,+l}=j
  xkq(d,g,Bool.pick(List<&2,X64Inst>,Bool.and(U32.is_eq(h,2),Bool.and(Bool.and(U32.is_eq(e,l),
    U32.is_eq(f,k)),Bool.and(Bool.and(zv(e),zv(f)),Bool.and(U32.is_ne(e,0),U32.is_ne(f,0))))),
    em(XMovRR{f,0},em(XMovRR{e,f},em(XMovRR{0,e},i))),xd3(d,False{},a,b,c,0,xd3(d,True{},a,b,c,0,
    i))))
def xlg(+e:XB,+c:List<&2,U32>,f:U32,a:List<&2,X64Inst>)->List<&2,X64Inst>:
  +b=xbd(False{},e,Nil{},c,0,Nil{})
  +d=xbd(True{},e,b,c,0,Nil{})
  xpp(e,b,d,c,f,xer(e,True{},b,d,c,0,xer(e,False{},b,Nil{},c,0,a)),xek(e,b,d,c,0,Xz{0,0,0,0,0}))
def xj3(+b:XB,+g:RaVec<String>,i:IrTerm,j:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>:
  match i:
    case TJmp{h}: em(XJmp{h},c)
    case TBr{k,d,e}: xik(False{},b,jn(b,k),d,e,j,c)
    case TSwitch{_,_,p}: em(XJmp{p},c)
    case TRet{m}: xij(True{},b,XRet{},gp(b,0,m,c))
    case TTailCall{+o,+f}: g0(U32.is_le(b5k_u32_list_len(f),64),c,a=>xlg(b,f,j,a),a=>xij(True{},b,
      XRet{},xc5(b,xai(g,o),f,a)))
    case TFail{l}: xij(True{},b,XRet{},em(XCallSym{"p111_rt_fail"},em(XMovRI32{6,l},xbj(b,7,c))))
def xaj(+c:XB,+g:RaVec<String>,i:IrTerm,+p:U32,q:XA)->XA:
  match i q:
    case TSwitch{k,+j,e} XA{m,b,d}:
      +l=jn(c,k)
      +n=b5k_list_len(IrSwitchArm,j)
      xje(Bool.and(xbh(c),U32.is_ge(n,5)),Bool.pick(U32,U32.is_ge(l,100),0,l),j,n,e,XA{vh(U32.is_ge(
        l,100),m,a=>Con{XLoad{0,5,xaa(c,l)},a}),b,d})
    case TRet{+h} XA{m,+b,+d}: xbi(List<&2,X64Inst>,XA,Bool.and(xdy(c,h),Bool.not(xkm(c,h))),
      g0(U32.is_eq(hd(c,RVEmpty{},h),1),m,a=>em(XAluRR{7,0,0},a),a=>gp(c,0,h,a)),a=>XA{xij(True{},c,
      XRet{},xc7(True{},c,0,b,U32.add(b,1),a)),U32.add(b,2),em(XJmp{b},em(XCallSym{"p111_rt_keep"},
      xbj(c,7,em(XMovRR{6,0},em(XLabel{U32.add(b,1)},d)))))},a=>XA{xij(True{},c,XRet{},a),b,d})
    case _ XA{m,b,d}: XA{xj3(c,g,i,p,m),b,d}
type XJ is Data:
  XJ{skip:Nat,cs:RaVec<U32>,fcs:RaVec<U32>,ub:RaVec<U32>,xm0:U32,st:XA}
def xb7(+c:XB,e:RaVec<String>,f:RaVec<Bool>,+d:IrOp,o:List<&2,IrOp>,+a:RaVec<U32>,+b:RaVec<U32>,
  +l:RaVec<U32>,h:U32,+m:RaVec<U32>,i:List<&2,X64Inst>,g:List<&2,X64Inst>,j:U32)->XJ:
  +k=xdd(c)
  XJ{0n,xig(xbh(c),k,d,a),xmh(xbh(c),c,k,a,d,b),xox(xbh(c),c,k,a,d,l),xql(c,b,d),xmy(c,e,f,xle(c,a,
    b,m,d,o),a,b,l,h,m,d,i,g,j)}
def xq1(+b:XB,+e:RaVec<String>,+h:RaVec<Bool>,+q:IrOp,+t1:List<&2,IrOp>,+c:RaVec<U32>,+a:RaVec<U32>,
  +w:RaVec<U32>,+u:U32,+x:RaVec<U32>,+m:List<&2,X64Inst>,+g:List<&2,X64Inst>,+o:U32)->XJ:
  match q t1:
    case IConst{+d,+af} Con{ICopy{+cd,+cs},_}:
      +f=xdd(b)
      opt_if(XJ,Bool.and(xbh(b),Bool.and(U32.is_eq(d,cs),U32.is_eq(fc(f,d,x),1))),_=>XJ{1n,xig(True{
        },f,IConst{cd,af},c),fe(f,cd,a),xox(True{},b,f,c,IConst{cd,af},w),0,XA{xa7(b,cd,af,m),o,g}},
        _=>xb7(b,e,h,q,t1,c,a,w,u,x,m,g,o))
    case ILut{+p,+iv,+dv,+a3} Con{IBin{+d2,+a4,+l,+r},_}:
      +f=xdd(b)
      +a5=U32.is_eq(r,p)
      +y=Bool.pick(U32,U32.is_zero(a4),1,Bool.pick(U32,Bool.and(U32.is_eq(a4,1),a5),2,Bool.pick(U32,
        U32.is_eq(a4,5),3,Bool.pick(U32,U32.is_eq(a4,6),4,Bool.pick(U32,U32.is_eq(a4,7),5,0)))))
      +n=b5k_u32_list_len(a3)
      +z=Bool.and(xbh(b),xfu(b,w,iv,n))
      +s=xk8(b,dv,a3)
      +v=jn(b,iv)
      +k=jn(b,d2)
      +a7=Bool.and(zv(k),Bool.and(U32.is_ne(k,v),Bool.and(U32.is_ne(k,s),Bool.and(Bool.or(U32.is_ne(
        s,0),U32.is_ne(k,0)),Bool.or(z,Bool.and(U32.is_ne(k,1),U32.is_ne(k,2)))))))
      +a8=Bool.and(U32.is_ne(s,0),Bool.and(z,U32.is_ne(v,0)))
      +a9=Bool.pick(U32,a7,k,Bool.pick(U32,a8,0,2))
      low_if(XJ,Bool.and(Bool.and(xbh(b),U32.is_ne(y,0)),Bool.and(Bool.or(a5,U32.is_eq(l,p)),
        Bool.and(Bool.and(U32.is_ne(Bool.pick(U32,a5,l,r),p),U32.is_eq(fc(f,p,x),1)),Bool.or(a7,
        Bool.or(a8,Bool.and(U32.is_zero(s),Bool.and(z,U32.is_ne(v,2)))))))),_=>XJ{1n,fe(f,d2,c),
        fe(f,d2,a),fe(f,d2,w),0,XA{kd(b,d2,a9,xg8(b,z,s,iv,dv,a3,n,a9,y,gp(b,a9,Bool.pick(U32,a5,l,
        r),m))),o,g}},_=>xb7(b,e,h,q,t1,c,a,w,u,x,m,g,o))
    case ICallDirect{+p,+t,+ab} Con{ITake{Con{+d0,Con{+d1,Nil{}}},ac},_}:
      +f=xdd(b)
      +r2=xk6(b,t)
      low_if(XJ,Bool.and(Bool.and(Bool.and(U32.is_ne(r2,0),U32.is_lt(r2,65536)),U32.is_eq(p,ac)),
        Bool.and(Bool.and(U32.is_ne(d0,d1),U32.is_eq(fc(f,p,x),1)),Bool.not(xbk(f,p,h)))),_=>XJ{1n,
        fe(f,d1,fe(f,d0,c)),fe(f,d1,fe(f,d0,a)),fe(f,d1,fe(f,d0,w)),0,XA{xmw(False{},U32.is_eq(jn(b,
        d0),2),U32.is_zero(jn(b,d1)),b,d0,d1,em(XCvt{3,2,0},xc5(b,xai(e,t),ab,m))),o,g}},_=>xb7(b,e,
        h,q,t1,c,a,w,u,x,m,g,o))
    case ICallDirect{+p,+t,+ab} Con{ITake{Con{+d0,Con{+d1,Con{+d2,Nil{}}}},ac},_}:
      +f=xdd(b)
      low_if(XJ,Bool.and(Bool.and(U32.is_ge(xk6(b,t),65536),U32.is_eq(p,ac)),Bool.and(Bool.and(
        Bool.and(U32.is_ne(d0,d1),Bool.and(U32.is_ne(d0,d2),U32.is_ne(d1,d2))),U32.is_eq(fc(f,p,x),
        1)),Bool.not(xbk(f,p,h)))),_=>XJ{1n,fe(f,d2,fe(f,d1,fe(f,d0,c))),fe(f,d2,fe(f,d1,fe(f,d0,
        a))),fe(f,d2,fe(f,d1,fe(f,d0,w))),0,XA{kd(b,d2,1,kd(b,d1,2,kd(b,d0,0,xc5(b,xai(e,t),ab,
        m)))),o,g}},_=>xb7(b,e,h,q,t1,c,a,w,u,x,m,g,o))
    case IArrOp{Con{+i,Nil{}},78,Con{+aa,Con{+ai,Nil{}}}} Con{IBin{+j,16,+bl,+br},_}:
      +f=xdd(b)
      low_if(XJ,Bool.and(xbh(b),Bool.and(U32.is_eq(i,bl),Bool.and(U32.is_eq(fc(f,i,x),1),U32.is_eq(
        hd(b,c,br),1)))),_=>XJ{1n,fe(f,j,fe(f,i,c)),fe(f,j,fe(f,i,a)),fe(f,j,fe(f,i,w)),0,xdq(False{
        },b,0,j,aa,ai,[j],[aa,ai],o,m,g)},_=>xb7(b,e,h,q,t1,c,a,w,u,x,m,g,o))
    case IArrOp{Con{+i,Nil{}},78,Con{+aa,Con{+ai,Nil{}}}} Con{IConst{+ae,0},Con{IBin{+j,16,+bl,+br},
      _}}:
      +f=xdd(b)
      low_if(XJ,Bool.and(xbh(b),Bool.and(U32.is_eq(i,bl),Bool.and(U32.is_eq(ae,br),Bool.and(
        U32.is_eq(fc(f,i,x),1),U32.is_eq(fc(f,ae,x),1))))),_=>XJ{2n,fe(f,j,fe(f,i,c)),fe(f,j,fe(f,i,
        a)),fe(f,j,fe(f,i,w)),0,xdq(False{},b,0,j,aa,ai,[j],[aa,ai],o,m,g)},_=>xb7(b,e,h,q,t1,c,a,w,
        u,x,m,g,o))
    case _ _: xb7(b,e,h,q,t1,c,a,w,u,x,m,g,o)
def xcu(+f:XB,+e:RaVec<String>,+u:RaVec<Bool>,ag:List<&2,IrOp>,ab:XJ,+uc:RaVec<U32>,+a0:IrTerm,
  +o:U32)->XA:
  match f ag ab a0:
    case _ Nil{} XJ{_,_,_,_,_,st} _: xaj(f,e,a0,o,st)
    case _ Con{_,t} XJ{1n+p,cs,v,ub,q,st} _: xcu(f,e,u,t,XJ{p,cs,v,ub,q,st},uc,a0,o)
    case _ Con{IConst{+d,+l},Nil{}} XJ{0n,_,_,_,_,XA{+h,+i,+g}} TRet{+rv}: opt_if(XA,Bool.and(xbh(
      f),U32.is_eq(d,rv)),_=>XA{xij(True{},f,XRet{},em(Bool.pick(X64Inst,U32.is_zero(l),XAluRR{7,0,
      0},XMovRI32{0,l}),h)),i,g},_=>xaj(f,e,TRet{rv},o,xmy(f,e,u,False{},RVEmpty{},RVEmpty{},
      RVEmpty{},0,uc,IConst{d,l},h,g,i)))
    case _ Con{ICmp{+k,+w,+a8,+a9},Nil{}} XJ{0n,+m,_,_,_,XA{+h,+i,+g}} TBr{+a7,+tb,+eb}:
      +a1=U32.is_ge(w,8)
      +ac=U32.sub(w,6)
      low_if(XA,Bool.and(Bool.and(xbh(f),Bool.or(U32.is_lt(w,6),U32.is_ge(w,8))),Bool.and(U32.is_eq(
        k,a7),U32.is_eq(fc(xdd(f),k,uc),1))),_=>XA{xfv(Bool.pick(U32,a1,Bool.pick(U32,Bool.or(
        U32.is_eq(ac,2),U32.is_eq(ac,4)),7,3),xh7(w)),tb,eb,o,g0(a1,h,a=>xdo(f,w,a8,a9,a),a=>xcs(f,
        m,w,a8,a9,a))),i,g},_=>xaj(f,e,TBr{a7,tb,eb},o,XA{xby(f,m,U32.is_ge(w,6),k,w,a8,a9,h),i,g}))
    case XB{True{},_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,X0{_,_,_,j,_,_,_},_,_}} Con{ICtor{
      +k,+a3,Con{+a,Con{+b,Nil{}}}},Nil{}} XJ{0n,+cs,+v,+ub,+q,XA{+h,+i,+g}} TRet{+l}: low_if(XA,
      Bool.and(U32.is_eq(j,U32.add(a3,1)),U32.is_eq(k,l)),_=>XA{xij(True{},f,XRet{},em(XCvt{2,0,2},
      xmw(True{},U32.is_zero(jn(f,b)),U32.is_eq(jn(f,a),2),f,a,b,h))),i,g},_=>xaj(f,e,TRet{l},o,
      xmy(f,e,RVEmpty{},False{},cs,v,ub,q,RVEmpty{},ICtor{k,a3,Con{a,Con{b,Nil{}}}},h,g,i)))
    case XB{True{},_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,X0{_,_,_,j,_,_,_},_,_}} Con{ICtor{
      +k,+a3,Con{+a,Con{+b,Con{+c,Nil{}}}}},Nil{}} XJ{0n,+cs,+v,+ub,+q,XA{+h,+i,+g}} TRet{
      +l}: low_if(XA,Bool.and(U32.is_eq(j,U32.or(65536,U32.add(a3,1))),U32.is_eq(k,l)),_=>XA{xij(
      True{},f,XRet{},gp(f,1,c,gp(f,2,b,gp(f,0,a,h)))),i,g},_=>xaj(f,e,TRet{l},o,xmy(f,e,RVEmpty{},
      False{},cs,v,ub,q,RVEmpty{},ICtor{k,a3,Con{a,Con{b,Con{c,Nil{}}}}},h,g,i)))
    case XB{True{},_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,X0{_,_,+x,+j,+ad,+ae,+af},_,
      _}} Con{ICallDirect{+k,+r,+s},Nil{}} XJ{0n,+cs,+v,+ub,+q,XA{+h,+i,+g}} TTailCall{+a4,
      +y}: low_if(XA,Bool.and(Bool.and(U32.is_ne(ad,0),U32.is_eq(r,x)),Bool.and(U32.is_eq(a4,x),
      Bool.and(U32.is_eq(xaz(y,U32.to_nat(U32.sub(ad,1))),k),U32.is_eq(fc(xdd(f),k,uc),1)))),_=>
      XA{xj3(f,e,TTailCall{a4,y},o,kd(f,k,0,em(XMovRI64{0,0,U32.or(33554432,U32.shln(U32.sub(j,1),
      8n))},em(XStore{5,af,2},em(XStore{5,ae,0},em(XCvt{3,2,0},xc5(f,xai(e,r),s,h))))))),i,g},_=>
      xaj(f,e,TTailCall{a4,y},o,xmy(f,e,RVEmpty{},False{},cs,v,ub,q,RVEmpty{},ICallDirect{k,r,s},h,
      g,i)))
    case XB{_,_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,_,_,_,_,_,_,_,_,X0{_,_,_,j,_,_,_},_,_}} Con{
      ICallDirect{+k,+r,+s},Nil{}} XJ{0n,+cs,+v,+ub,+q,XA{+h,+i,+g}} TRet{+l}:
      +z=b5k_u32_list_len(s)
      low_if(XA,Bool.and(Bool.and(U32.is_eq(k,l),U32.is_le(z,5)),Bool.and(Bool.and(U32.is_zero(j),
        U32.is_zero(xk6(f,r))),Bool.not(xdy(f,l)))),_=>XA{xij(False{},f,XJmpSym{xai(e,r)},xbj(f,7,
        vh(xbh(f),xb1(f,s,0,True{},h),aj=>vx(U32.is_ge(z,5),XMovRR{9,7},vx(U32.is_ge(z,4),XMovRR{8,
        0},aj))))),i,g},_=>xaj(f,e,TRet{l},o,xmy(f,e,RVEmpty{},False{},cs,v,ub,q,RVEmpty{},
        ICallDirect{k,r,s},h,g,i)))
    case _ Con{al,+t1} XJ{0n,m,a5,ub,q,XA{h,i,g}} _: xcu(f,e,u,t1,xq1(f,e,u,al,t1,m,a5,ub,q,uc,h,g,
      i),uc,a0,o)
def xav(c:XA)->List<&2,X64Inst>:
  XA{a,_,b}=c
  b5k_list_app(X64Inst,b,a)
def xa0(+a:Nat,c:List<&2,U32>,+b:RaVec<U32>)->RaVec<U32>:
  match c:
    case Nil{}: b
    case Con{+v,t}: xa0(a,t,y2(a,v,U32.add(fc(a,v,b),1),b))
def xq2(+b:Nat,a:List<&2,IrOp>,c:RaVec<U32>)->RaVec<U32>:
  match a:
    case Nil{}: c
    case Con{d,t}: xq2(b,t,xa0(b,opt_op_uses_list(d),c))
def xhs(+c:Nat,a:List<&2,IrBlock>,e:RaVec<U32>)->RaVec<U32>:
  match a:
    case Nil{}: e
    case Con{IrBlock{_,d,b},t}: xhs(c,t,xq2(c,d,xa0(c,opt_term_uses_list(b),e)))
def xm2(+k:U32,+c:U32,d:IrOp)->Bool:
  match k d:
    case 0 ICtor{_,_,Con{_,_}}: True{}
    case 0 IReuse{_,_,_,Con{_,_}}: True{}
    case 0 ITake{Con{_,_},_}: True{}
    case 0 IKeep{_,_}: True{}
    case 0 ISink{_}: True{}
    case 0 IMutField{_,_,_}: True{}
    case 0 IArrOp{_,+a,_}: Bool.or(Bool.and(U32.is_ge(a,71),U32.is_le(a,74)),Bool.and(U32.is_ge(a,
      78),U32.is_le(a,79)))
    case 1 IReuse{_,_,_,_}: True{}
    case 2 ICallDirect{_,_,_}: True{}
    case 2 ICallClosure{_,_,_}: True{}
    case 2 IApply{_,_,_}: True{}
    case 3 ICallDirect{_,b,_}: U32.is_eq(b,c)
    case 4 IArrOp{_,_,_}: True{}
    case _ _: False{}
def xj4(+k:U32,+a:U32,c:List<&2,IrBlock>,e:List<&2,IrOp>)->Bool:
  match c e:
    case Nil{} Nil{}: False{}
    case Con{IrBlock{_,b,TTailCall{+d,_}},t} Nil{}: Bool.or(Bool.pick(Bool,U32.is_eq(k,2),U32.is_ne(
      d,a),Bool.and(U32.is_eq(k,3),U32.is_eq(d,a))),xj4(k,a,t,b))
    case Con{IrBlock{_,b,_},t} Nil{}: xj4(k,a,t,b)
    case _ Con{f,g}: Bool.or(xm2(k,a,f),xj4(k,a,c,g))
def xnq(+a:XB,+b:U32,c:List<&2,U32>)->Bool:
  match c:
    case Con{d,Nil{}}: Bool.and(U32.is_ge(b,39),U32.is_eq(xf8(a,d),2))
    case _: False{}
def xa5(+a:XB,+f:Nat,+s:U32,+b:U32,i:List<&2,IrOp>,+g:U32)->U32:
  match i:
    case Nil{}: g
    case Con{IReuse{+d,+l,+j,+h},t}:
      +c=b5k_u32_list_len(h)
      +e=Bool.pick(U32,U32.is_eq(l,s),Bool.pick(U32,Bool.and(Bool.and(U32.is_eq(g,2),Bool.not(xnq(a,
        j,h))),Bool.and(Bool.and(U32.is_ne(d,s),Bool.not(xcp(s,h))),Bool.and(Bool.and(U32.is_gt(c,
        0),U32.is_le(c,8)),U32.is_eq(Bool.pick(U32,U32.is_le(c,1),0,Bool.pick(U32,U32.is_eq(c,2),1,
        Bool.pick(U32,U32.is_le(c,4),2,3))),b)))),1,0),Bool.pick(U32,Bool.and(U32.is_ne(d,s),
        Bool.not(xcp(s,h))),g,0))
      Bool.pick(U32,U32.is_zero(e),0,xa5(a,f,s,b,t,e))
    case Con{+k,t}: Bool.pick(U32,Bool.or(xcp(s,opt_op_dsts(k)),U32.is_ne(fc(f,s,xa0(f,
      opt_op_uses_list(k),RVEmpty{})),0)),0,xa5(a,f,s,b,t,g))
def xgc(+a:U32,+b:RaVec<U32>)->RaVec<U32>: Bool.pick(RaVec<U32>,U32.is_lt(a,1024),y2(5n,a,U32.add(
  fc(5n,a,b),1),b),b)
def xoy(+a:XB,d:Maybe<&2,IrBlock>,e:Nat,s:U32)->U32:
  match d:
    case Some{IrBlock{_,b,TJmp{c}}}: Bool.pick(U32,U32.is_eq(xa5(a,e,s,99,b,2),2),U32.add(c,1),0)
    case _: 0
def xm3(a:List<&2,U32>,b:List<&2,U32>)->List<&2,U32>:
  match a b:
    case Con{x,c} Con{y,d}: b5k_list_app(U32,Con{x,c},Con{y,d})
    case _ _: Nil{}
def xm4(j:Nat,k:Bool,w:Bool,+c:XB,+b:RaVec<Maybe<&2,IrBlock>>,+a:RaVec<U32>,+f:Nat,+s:U32,+d:U32,
  +g:U32,l:IrTerm,x:Maybe<&2,IrBlock>)->List<&2,U32>:
  match j k w l x:
    case 0n _ _ _ _: Nil{}
    case _ True{} True{} _ _: Nil{}
    case 1n+p True{} False{} TJmp{+e} _: Bool.pick(List<&2,U32>,Bool.and(U32.is_lt(e,1024),Bool.and(
      U32.is_ne(e,g),U32.is_eq(fc(5n,e,a),1))),xm4(p,False{},False{},c,b,a,f,s,d,e,TJmp{0},
      ra_vec_get(Maybe<&2,IrBlock>,5n,None{},e,b)),Nil{})
    case 1n+y True{} False{} TBr{_,+h,+i} _:
      +p=y
      +q=Bool.and(Bool.and(U32.is_lt(h,1024),U32.is_lt(i,1024)),Bool.and(U32.is_ne(h,i),Bool.and(
        U32.is_eq(fc(5n,h,a),1),U32.is_eq(fc(5n,i,a),1))))
      +r=Bool.pick(U32,q,xoy(c,ra_vec_get(Maybe<&2,IrBlock>,5n,None{},h,b),f,s),0)
      +m=U32.sub(r,1)
      Bool.pick(List<&2,U32>,q,Bool.pick(List<&2,U32>,Bool.and(U32.is_ne(r,0),Bool.and(U32.is_eq(r,
        Bool.pick(U32,q,xoy(c,ra_vec_get(Maybe<&2,IrBlock>,5n,None{},i,b),f,s),0)),Bool.and(
        U32.is_lt(m,1024),Bool.and(U32.is_ne(m,g),U32.is_eq(fc(5n,m,a),2))))),xm4(p,False{},False{},
        c,b,a,f,s,d,m,TJmp{0},ra_vec_get(Maybe<&2,IrBlock>,5n,None{},m,b)),xm3(xm4(p,False{},False{
        },c,b,a,f,s,d,h,TJmp{0},ra_vec_get(Maybe<&2,IrBlock>,5n,None{},h,b)),xm4(p,False{},False{},
        c,b,a,f,s,d,i,TJmp{0},ra_vec_get(Maybe<&2,IrBlock>,5n,None{},i,b)))),Nil{})
    case 1n+p False{} _ _ Some{IrBlock{_,t,+u}}:
      +v=xa5(c,f,s,d,t,2)
      +o=U32.is_ne(fc(f,s,xa0(f,opt_term_uses_list(u),RVEmpty{})),0)
      Bool.pick(List<&2,U32>,U32.is_eq(v,1),Bool.pick(List<&2,U32>,o,Nil{},Con{g,Nil{}}),Bool.pick(
        List<&2,U32>,U32.is_eq(v,2),xm4(p,True{},o,c,b,a,f,s,d,g,u,None{}),Nil{}))
    case _ _ _ _ _: Nil{}
def xm5(+d:Nat,+s:U32,c:List<&2,U32>,+a:RaVec<RaVec<Bool>>)->RaVec<RaVec<Bool>>:
  match c:
    case Nil{}: a
    case Con{+b,t}: xm5(d,s,t,ra_vec_set(RaVec<Bool>,5n,b,xbc(d,s,ra_vec_get(RaVec<Bool>,5n,RVEmpty{
      },b,a)),a))
def xaw(+b:XB,+c:RaVec<Maybe<&2,IrBlock>>,+a:RaVec<U32>,+h:Nat,f:List<&2,IrBlock>,p:List<&2,IrOp>,
  +e:U32,+d:IrTerm,+g:RaVec<Bool>,+i:RaVec<RaVec<Bool>>)->RaVec<RaVec<Bool>>:
  match f p:
    case Nil{} Nil{}: i
    case Con{IrBlock{+q,k,j},t} Nil{}: xaw(b,c,a,h,t,Bool.pick(List<&2,IrOp>,U32.is_lt(q,1024),k,
      Nil{}),q,j,RVEmpty{},i)
    case _ Con{ITake{+r,+s},+t}:
      +l=b5k_u32_list_len(r)
      +m=Bool.pick(U32,U32.is_le(l,1),0,Bool.pick(U32,U32.is_eq(l,2),1,Bool.pick(U32,U32.is_le(l,4),
        2,3)))
      +u=Bool.pick(U32,Bool.and(Bool.and(U32.is_gt(l,0),U32.is_le(l,8)),Bool.and(Bool.not(xcp(s,r)),
        Bool.and(Bool.not(xj1(b,s)),Bool.and(Bool.not(xdy(b,s)),Bool.and(Bool.not(xbk(h,s,g)),
        Bool.not(xbk(h,s,ra_vec_get(RaVec<Bool>,5n,RVEmpty{},e,i)))))))),xa5(b,h,s,m,t,2),0)
      +v=U32.is_ne(fc(h,s,xa0(h,opt_term_uses_list(d),RVEmpty{})),0)
      xaw(b,c,a,h,f,t,e,d,xbc(h,s,g),xm5(h,s,xm3(Con{e,Nil{}},Bool.pick(List<&2,U32>,U32.is_eq(u,1),
        Bool.pick(List<&2,U32>,v,Nil{},Con{e,Nil{}}),Bool.pick(List<&2,U32>,U32.is_eq(u,2),xm4(24n,
        True{},v,b,c,a,h,s,m,e,d,None{}),Nil{}))),i))
    case _ Con{IReuse{_,s,_,_},t}: xaw(b,c,a,h,f,t,e,d,xbc(h,s,g),i)
    case _ Con{_,t}: xaw(b,c,a,h,f,t,e,d,g,i)
def xa6(c:List<&2,IrBlock>,d:RaVec<U32>)->RaVec<U32>:
  match c:
    case Nil{}: d
    case Con{IrBlock{_,_,TJmp{f}},t}: xa6(t,xgc(f,d))
    case Con{IrBlock{_,_,TBr{_,g,h}},t}: xa6(t,xgc(h,xgc(g,d)))
    case Con{IrBlock{_,_,TSwitch{_,e,i}},t}: xa6(t,xgc(i,opt_foldl0(~IrSwitchArm,~RaVec<U32>,~(a=>
      p=>opt_un_arm(RaVec<U32>,a,_=>b=>xgc(b,p))),e,d)))
    case Con{_,t}: xa6(t,d)
def xqe(b:Bool,c:XB,d:Nat,+a:List<&2,IrBlock>)->RaVec<RaVec<Bool>>:
  match b:
    case False{}: RVEmpty{}
    case True{}: xaw(c,opt_index_blks(a,RVEmpty{}),xa6(a,y2(5n,0,2,RVEmpty{})),d,a,Nil{},0,TJmp{0},
      RVEmpty{},RVEmpty{})
def xel(a:List<&2,IrBlock>)->RaVec<U32>:
  match a:
    case Con{b,Con{c,Con{d,t}}}: xa6(Con{b,Con{c,Con{d,t}}},y2(5n,0,2,RVEmpty{}))
    case _: RVEmpty{}
def xmi(a:List<&2,IrBlock>)->U32:
  match a:
    case Nil{}: 4294967295
    case Con{IrBlock{b,_,_},_}: b
type XN is Data:
  X7{dst:U32,src:U32}
  X4{dst:U32,val:U32}
  XAC{dst:U32,op:U32,lhs:U32,rhs:U32}
  X8{}
def xfw(+a:U32)->Bool: Bool.or(xas(a),U32.is_eq(a,2))
def xe0(b:List<&2,IrOp>)->XN:
  match b:
    case Con{ICopy{d,s},Nil{}}: X7{d,s}
    case Con{IConst{d,v},Nil{}}: X4{d,v}
    case Con{IConst{+t,v},Con{ICopy{d,+c},Nil{}}}: Bool.pick(XN,U32.is_eq(t,c),X4{d,v},X8{})
    case Con{IBin{+t,+a,l,r},Con{ICopy{d,+c},Nil{}}}: Bool.pick(XN,Bool.and(U32.is_eq(t,c),xfw(a)),
      XAC{d,a,l,r},X8{})
    case Con{IBin{d,+a,l,r},Nil{}}: Bool.pick(XN,xfw(a),XAC{d,a,l,r},X8{})
    case _: X8{}
def xgd(a:XN)->U32:
  match a:
    case X7{d,_}: d
    case X4{d,_}: d
    case XAC{d,_,_,_}: d
    case X8{}: 4294967295
def xhb(a:XN,+b:U32)->Bool:
  match a:
    case X7{_,s}: U32.is_ne(s,b)
    case X4{_,_}: True{}
    case XAC{_,_,l,r}: Bool.and(U32.is_ne(l,b),U32.is_ne(r,b))
    case X8{}: False{}
def xbf(a:XN)->U32:
  match a:
    case X7{_,s}: U32.add(s,1)
    case _: 0
def xb3(+b:XB,+p:RaVec<U32>,+h:U32,+c:U32,i:XN,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  match i:
    case X7{_,s}: gp(b,c,s,d)
    case X4{_,+v}: g0(U32.is_zero(v),d,a=>em(XAluRR{7,c,c},a),a=>em(XMovRI32{c,v},a))
    case XAC{_,+f,+l,+r}:
      +k=hd(b,p,r)
      +e=jn(b,r)
      +m=zv(e)
      +g=Bool.and(xep(b,h),U32.is_le(f,1))
      g0(Bool.and(U32.is_ne(k,0),xas(f)),gp(b,c,l,d),a=>xdm(g,c,em(XAluRI{f,c,U32.sub(k,1)},a)),a=>
        xdm(g,c,em(Bool.pick(X64Inst,U32.is_eq(f,2),XMul{c,Bool.pick(U32,m,e,2)},XAluRR{f,c,
        Bool.pick(U32,m,e,2)}),vh(Bool.not(m),a,t=>gp(b,2,r,t)))))
    case X8{}: d
def xge(b:Bool,+c:XB,m:U32,+h:U32,+o:U32,+p:U32,+l:U32,+i:U32,j:List<&2,X64Inst>)->List<&2,X64Inst>:
  match b:
    case True{}: vx(U32.is_ne(l,i),XJmp{l},kd(c,h,0,em(XCmov{m,0,1},j)))
    case False{}:
      +d=jn(c,o)
      +e=jn(c,h)
      +k=zv(d)
      +g=Bool.pick(U32,Bool.and(zv(e),U32.is_ne(e,Bool.pick(U32,k,d,1))),e,0)
      vx(U32.is_ne(l,i),XJmp{l},kd(c,h,g,em(XCmov{m,g,Bool.pick(U32,k,d,1)},vh(Bool.not(k),gp(c,g,p,
        j),a=>gp(c,1,o,a)))))
def xht(+b:XB,+p:RaVec<U32>,+d:U32,+e:U32,+q:XN,+r:XN,+j:U32,+h:U32,u:XA)->XA:
  XA{k,l,i}=u
  +f=jn(b,d)
  +m=zv(f)
  +c=Bool.pick(U32,m,f,2)
  +s=xbf(q)
  +t=xbf(r)
  g=g0(Bool.and(U32.is_ne(s,0),U32.is_ne(t,0)),k,a=>xge(False{},b,5,e,U32.sub(s,1),U32.sub(t,1),j,h,
    em(XTestRR{c,c},vh(Bool.not(m),a,o=>gp(b,2,d,o)))),a=>vx(U32.is_ne(j,h),XJmp{j},kd(b,e,0,
    em(XCmov{5,0,1},em(XTestRR{c,c},vh(Bool.not(m),xb3(b,p,e,1,q,xb3(b,p,e,0,r,a)),o=>gp(b,2,d,
    o)))))))
  XA{g,l,i}
def xil(+b:XB,+f:RaVec<U32>,+g:U32,+p:U32,+l:U32,+r:U32,+c:U32,+q:XN,+s:XN,+j:U32,+h:U32,k:List<&2,
  X64Inst>,m:U32,i:List<&2,X64Inst>)->XA:
  +t=xbf(q)
  +u=xbf(s)
  e=g0(Bool.and(U32.is_ne(t,0),U32.is_ne(u,0)),k,a=>xge(Bool.and(Bool.and(U32.is_zero(hd(b,f,r)),
    Bool.and(Bool.not(zv(jn(b,l))),Bool.not(zv(jn(b,r))))),Bool.and(U32.is_eq(U32.sub(u,1),l),
    U32.is_eq(U32.sub(t,1),r))),b,p,c,U32.sub(t,1),U32.sub(u,1),j,h,xcs(b,f,g,l,r,a)),a=>
    vx(U32.is_ne(j,h),XJmp{j},kd(b,c,0,em(XCmov{p,0,1},xcs(b,f,g,l,r,xb3(b,f,c,1,q,xb3(b,f,c,0,s,
    a)))))))
  XA{e,m,i}
def xfx(+a:XB,+c:RaVec<U32>,+l:U32,+r:U32,+d:XN,+e:XN)->Bool: Bool.or(Bool.and(U32.is_ne(xbf(d),0),
  U32.is_ne(xbf(e),0)),Bool.and(zv(jn(a,l)),Bool.or(zv(jn(a,r)),U32.is_ne(hd(a,c,r),0))))
def xdg(+a:XB,+d:RaVec<String>,+f:RaVec<Bool>,a1:List<&2,IrOp>,a0:XJ,+z:RaVec<U32>,+b:U32,+g:U32,
  +q:XN,+s:XN,+v:U32,+h:U32)->XA:
  match a1 a0:
    case Nil{} XJ{_,i,_,_,_,st}: xht(a,i,b,g,q,s,v,h,st)
    case Con{_,t} XJ{1n+p,i,a3,ub,w,st}: xdg(a,d,f,t,XJ{p,i,a3,ub,w,st},z,b,g,q,s,v,h)
    case Con{ICmp{+x,+m,+l,+r},Nil{}} XJ{0n,+i,_,_,_,XA{+j,+k,+c}}: low_if(XA,Bool.and(Bool.and(
      U32.is_lt(m,6),U32.is_eq(x,b)),Bool.and(U32.is_eq(fc(xdd(a),x,z),1),xfx(a,i,l,r,q,s))),_=>
      xil(a,i,m,xh7(m),l,r,g,q,s,v,h,j,k,c),_=>xht(a,i,b,g,q,s,v,h,XA{xby(a,i,U32.is_ge(m,6),x,m,l,
      r,j),k,c}))
    case Con{ICmp{+y,+e,+l1,+r1},Con{ICmp{+x,0,+l2,+r2},Nil{}}} XJ{0n,+i,_,_,_,XA{+j,+k,+c}}:
      +vd=xdd(a)
      low_if(XA,Bool.and(Bool.and(U32.is_lt(e,6),Bool.and(U32.is_eq(l2,y),U32.is_eq(x,b))),Bool.and(
        Bool.and(U32.is_eq(fc(vd,y,z),1),U32.is_eq(fc(vd,x,z),1)),Bool.and(U32.is_eq(hd(a,i,r2),1),
        xfx(a,i,l1,r1,q,s)))),_=>xil(a,i,e,U32.xor(xh7(e),1),l1,r1,g,q,s,v,h,j,k,c),_=>xht(a,i,b,g,
        q,s,v,h,XA{xby(a,fe(vd,y,i),False{},x,0,l2,r2,xby(a,i,U32.is_ge(e,6),y,e,l1,r1,j)),k,c}))
    case Con{a9,+y} XJ{0n,u,o,ub,w,XA{j,k,c}}: xdg(a,d,f,y,xq1(a,d,f,a9,y,u,o,ub,w,z,j,c,k),z,b,g,q,
      s,v,h)
def xd4(+d:XB,+a:RaVec<String>,+k:RaVec<U32>,+e:RaVec<RaVec<Bool>>,+f:U32,g:List<&2,IrOp>,b:IrTerm,
  h:U32,l:XA)->XA:
  XA{i,j,c}=l
  xcu(d,a,Bool.pick(RaVec<Bool>,U32.is_lt(f,1024),ra_vec_get(RaVec<Bool>,5n,RVEmpty{},f,e),RVEmpty{
    }),g,XJ{0n,RVEmpty{},RVEmpty{},RVEmpty{},0,XA{em(XLabel{f},i),j,c}},k,b,h)
def xan(+c:XB,+a:RaVec<String>,+o:RaVec<U32>,+d:RaVec<RaVec<Bool>>,+b:RaVec<U32>,s:List<&2,IrBlock>,
  u:Nat,v:XA)->XA:
  match s u:
    case Nil{} _: v
    case Con{_,t} 1n+p: xan(c,a,o,d,b,t,p,v)
    case Con{IrBlock{id,q,g},Nil{}} 0n: xd4(c,a,o,d,id,q,g,4294967295,v)
    case Con{IrBlock{+i,+j,TBr{+e,+tb,+eb}},Con{IrBlock{+f,+k,TJmp{+j1}},Con{IrBlock{+h,+l,
      TJmp{+j2}},+t3}}} 0n:
      XA{+w,+x,+m}=v
      +a1=xe0(k)
      +a2=xe0(l)
      +d1=xgd(a1)
      +o1=Bool.and(U32.is_eq(f,tb),U32.is_eq(h,eb))
      +ok=Bool.and(Bool.and(xbh(c),Bool.and(xhb(a1,e),xhb(a2,e))),Bool.and(Bool.and(U32.is_eq(d1,
        xgd(a2)),Bool.and(U32.is_eq(j1,j2),U32.is_ne(tb,eb))),Bool.and(Bool.or(o1,Bool.and(
        U32.is_eq(f,eb),U32.is_eq(h,tb))),Bool.and(Bool.and(U32.is_lt(f,1024),U32.is_lt(h,1024)),
        Bool.and(U32.is_eq(fc(5n,f,b),1),U32.is_eq(fc(5n,h,b),1))))))
      xan(c,a,o,d,b,Con{IrBlock{f,k,TJmp{j1}},Con{IrBlock{h,l,TJmp{j2}},t3}},Bool.pick(Nat,ok,2n,
        0n),low_if(XA,ok,_=>xdg(c,a,Bool.pick(RaVec<Bool>,U32.is_lt(i,1024),ra_vec_get(RaVec<Bool>,
        5n,RVEmpty{},i,d),RVEmpty{}),j,XJ{0n,RVEmpty{},RVEmpty{},RVEmpty{},0,XA{em(XLabel{i},w),x,
        m}},o,e,d1,Bool.pick(XN,o1,a1,a2),Bool.pick(XN,o1,a2,a1),j1,xmi(t3)),_=>xd4(c,a,o,d,i,j,
        TBr{e,tb,eb},f,XA{w,x,m})))
    case Con{IrBlock{id,q,g},Con{IrBlock{+y,z,r},t2}} 0n: xan(c,a,o,d,b,Con{IrBlock{y,z,r},t2},0n,
      xd4(c,a,o,d,id,q,g,y,v))
def xnr(c:IrOp,m:U32)->U32:
  match c:
    case ICtor{_,_,a}: U32.max(m,b5k_u32_list_len(a))
    case ITake{b,_}: U32.max(m,b5k_u32_list_len(b))
    case IReuse{_,_,_,a}: U32.max(m,b5k_u32_list_len(a))
    case ICallDirect{_,_,a}: U32.max(m,b5k_u32_list_len(a))
    case ICallClosure{_,_,a}: U32.max(m,b5k_u32_list_len(a))
    case _: m
def xlh(b:IrTerm,m:U32)->U32:
  match b:
    case TTailCall{_,a}: U32.max(m,b5k_u32_list_len(a))
    case _: m
def xgf(a:List<&2,IrBlock>,m:U32)->U32: opt_foldl0(~IrBlock,~U32,~(b=>c=>opt_un_blk(U32,b,_=>d=>e=>
  xlh(e,opt_foldl0(~IrOp,~U32,~xnr,d,c)))),a,m)
def x64_lower_fn(e:RaVec<String>,c:U32,f:IrFn)->X64Fn:
  match f:
    case IrFn{_,h,+a,+g,_,_,_,+b}:
      +d=x64_align16(U32.add(U32.add(16,U32.mul(xgf(b,U32.max(16,a)),8)),U32.mul(U32.max(g,a),8)))
      +i : XB=XB{False{},RVEmpty{},0n,16,U32.sub(0,8),0,0,d,Nil{},c,xe9()}
      l=xcr(i,U32.to_nat(a),0,em(XStore{5,U32.sub(0,8),7},em(XSubRsp{d},em(XMovRR{5,4},em(XPush{5},
        Nil{})))))
      X64Fn{String.append("$direct.",h),True{},b5k_list_rev(X64Inst,xav(xan(i,e,RVEmpty{},RVEmpty{},
        RVEmpty{},b,0n,XA{l,2147483648,Nil{}})))}
def xb8(+a:List<&2,U32>)->U32: Bool.pick(U32,xcp(15,a),Bool.pick(U32,xcp(14,a),Bool.pick(U32,xcp(13,
  a),Bool.pick(U32,xcp(12,a),Bool.pick(U32,xcp(3,a),0,3),12),13),14),15)
def xpq(a:Bool,b:Bool,d:U32,e:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>:
  match a b:
    case True{} _: em(XLoad{d,7,0},c)
    case False{} True{}: em(XStore{5,e,0},em(XLoad{0,7,0},c))
    case False{} False{}: c
type XC is Data:
  XC{c31:RaVec<U32>,sc:RaVec<U32>,nf:Bool,stc:Bool,harr:Bool,hc:Bool}
def xk7(-R:Type,d:XC,k:RaVec<U32>->RaVec<U32>->Bool->Bool->Bool->Bool->R)->R:
  XC{a,b,c,e,f,g}=d
  k(a,b,c,e,f,g)
def xim(+b:U32,+d:Nat,a:U32,+v:U32,+m:RaVec<U32>)->RaVec<U32>:
  +c=fc(d,v,m)
  ra_vec_set_if(U32,d,Bool.and(U32.is_ge(v,a),Bool.or(U32.is_zero(c),Bool.and(U32.is_eq(b,1),
    U32.is_eq(c,2)))),v,b,m)
def xrm(+b:Nat,a:U32,+v:U32,c:U32,+m:RaVec<U32>)->RaVec<U32>: Bool.pick(RaVec<U32>,Bool.and(
  U32.is_ge(v,a),U32.is_zero(fc(b,v,m))),y2(b,v,U32.add(c,1),m),y2(b,v,4294967295,m))
def xes(a:Nat,v:U32,m:RaVec<U32>)->RaVec<U32>: y2(a,v,4294967295,m)
def xm6(+c:Nat,b:U32,+d:U32,e:U32,g:U32,+f:RaVec<U32>)->RaVec<U32>&Bool:
  +a=Bool.and(U32.is_ge(e,39),U32.is_eq(fc(c,g,f),2))
  (Bool.pick(RaVec<U32>,a,xim(1,c,b,d,f),xes(c,d,f)),a)
def xq3(+e:Nat,+c:U32,v:IrOp,t:XC)->XC:
  match v t:
    case IConst{+d,+r} XC{+a,f,i,b,g,h}:
      w=Bool.pick(RaVec<U32>,U32.is_lt(r,2147483647),xrm(e,c,d,r,a),xes(e,d,a))
      XC{w,xim(2,e,c,d,f),i,b,g,h}
    case IFlt{+d,_} XC{a,f,i,b,g,h}: XC{xes(e,d,a),xim(2,e,c,d,f),i,b,g,h}
    case IBin{+d,_,_,_} XC{a,f,i,b,g,h}: XC{xes(e,d,a),xim(2,e,c,d,f),i,b,g,h}
    case IUn{+d,_,_} XC{a,f,i,b,g,h}: XC{xes(e,d,a),xim(2,e,c,d,f),i,b,g,h}
    case ICmp{+d,_,_,_} XC{a,f,i,b,g,h}: XC{xes(e,d,a),xim(1,e,c,d,f),i,b,g,h}
    case ITag{+d,_} XC{a,f,i,b,g,h}: XC{xes(e,d,a),xim(1,e,c,d,f),i,b,g,h}
    case ICtor{+d,_,Nil{}} XC{a,f,i,b,g,h}: XC{xes(e,d,a),xim(1,e,c,d,f),i,b,g,h}
    case ICtor{+d,m,Con{u,Nil{}}} XC{a,f,i,b,g,h}: ra_un_pair(RaVec<U32>,Bool,XC,xm6(e,c,d,m,u,f),
      p=>l=>XC{xes(e,d,a),p,Bool.or(i,Bool.not(l)),b,g,h})
    case ICtor{+d,_,Con{_,_}} XC{a,f,_,b,g,h}: XC{xes(e,d,a),xes(e,d,f),True{},b,g,h}
    case ICopy{+d,_} XC{a,f,i,b,g,h}: XC{xes(e,d,a),xes(e,d,f),i,b,g,h}
    case IStatic{+d,_} XC{a,f,i,b,g,h}: XC{xes(e,d,a),xes(e,d,f),i,b,g,h}
    case ILut{+d,_,_,_} XC{a,f,i,b,g,h}: XC{xes(e,d,a),xim(2,e,c,d,f),i,b,g,h}
    case ILoad{+d,_,_} XC{a,f,i,b,g,h}: XC{xes(e,d,a),xes(e,d,f),i,b,g,h}
    case IStore{_,_,_} _: t
    case ITake{Nil{},_} _: t
    case IArrOp{+s,+j,_} XC{a,f,_,b,g,h}:
      +k=Bool.or(Bool.and(U32.is_ge(j,72),U32.is_le(j,74)),Bool.and(U32.is_ge(j,78),U32.is_le(j,
        81)))
      +q=U32.is_ge(j,1000)
      XC{ra_vec_set_all(U32,e,4294967295,s,a),ra_vec_set_all(U32,e,4294967295,s,f),True{},b,Bool.or(
        g,k),Bool.or(h,Bool.not(Bool.or(k,Bool.or(q,U32.is_eq(j,75)))))}
    case IReuse{+d,_,m,Con{u,Nil{}}} XC{a,f,_,b,g,_}: ra_un_pair(RaVec<U32>,Bool,XC,xm6(e,c,d,m,u,
      f),p=>_=>XC{xes(e,d,a),p,True{},b,g,True{}})
    case IAlloca{+d,_} XC{a,f,_,b,g,h}: XC{xes(e,d,a),xes(e,d,f),True{},b,g,h}
    case o XC{a,f,_,b,g,_}:
      +s=opt_op_dsts(o)
      XC{ra_vec_set_all(U32,e,4294967295,s,a),ra_vec_set_all(U32,e,4294967295,s,f),True{},b,g,
        True{}}
def xpr(+b:U32,e:IrTerm,j:XC)->XC:
  match e j:
    case TTailCall{g,f} XC{c,h,k,d,i,l}:
      +a=Bool.and(U32.is_eq(g,b),U32.is_le(b5k_u32_list_len(f),64))
      XC{c,h,Bool.or(k,Bool.not(a)),Bool.or(d,a),i,Bool.or(l,Bool.not(a))}
    case TFail{_} XC{c,h,_,d,i,_}: XC{c,h,True{},d,i,True{}}
    case _ _: j
def xgg(+g:Nat,+c:U32,+a:U32,d:List<&2,IrBlock>,h:XC)->XC: opt_foldl3(~IrBlock,~Nat,~U32,~U32,~XC,
  ~(v=>i=>j=>b=>s=>opt_un_blk(XC,b,_=>e=>f=>opt_foldl2(~IrOp,~Nat,~U32,~XC,~(k=>l=>m=>o=>xq3(k,l,m,
  o)),v,i,e,xpr(j,f,s)))),g,c,a,d,h)
type XK is Data:
  XK{hu:RaVec<Bool>,cm:RaVec<Bool>}
def xrn(+a:Nat,+v:U32,b:XK)->XK:
  XK{c,d}=b
  XK{xbc(a,v,c),xbc(a,v,d)}
def xrf(+a:Nat,+b:List<&2,U32>,c:XK)->XK:
  XK{d,e}=c
  XK{ra_vec_set_all(Bool,a,True{},b,d),ra_vec_set_all(Bool,a,True{},b,e)}
def xrd(+d:Nat,+e:RaVec<U32>,y:IrOp,w:XK)->XK:
  match y w:
    case IBin{_,+b,+l,+r} XK{+f,k}:
      +q=fc(d,r,e)
      +c=U32.sub(q,1)
      g=Bool.or(Bool.or(xas(b),U32.is_eq(b,15)),Bool.and(xjb(q),Bool.or(Bool.and(Bool.or(U32.is_eq(
        b,8),Bool.or(U32.is_eq(b,9),U32.is_eq(b,16))),U32.is_lt(c,64)),Bool.or(Bool.and(U32.is_eq(b,
        2),xjx(c)),Bool.and(Bool.or(U32.is_eq(b,3),U32.is_eq(b,4)),U32.is_ge(c,2))))))
      t=Bool.pick(RaVec<Bool>,Bool.or(U32.is_le(b,2),U32.is_eq(b,16)),f,Bool.pick(RaVec<Bool>,
        U32.is_eq(b,8),xbc(d,r,f),Bool.pick(RaVec<Bool>,U32.is_eq(b,5),xh6(Bool.not(xjb(fc(d,l,e))),
        d,r,xh6(Bool.not(xjb(q)),d,l,f)),xbc(d,r,xbc(d,l,f)))))
      XK{t,xh6(Bool.not(g),d,r,xbc(d,l,k))}
    case IUn{_,+m,+s} XK{f,k}:
      +x=fc(d,s,e)
      h=Bool.and(U32.is_eq(m,4),Bool.and(xjb(x),U32.is_le(U32.sub(x,1),65535)))
      XK{xh6(U32.is_ne(m,0),d,s,f),xh6(Bool.not(h),d,s,k)}
    case ICmp{_,+u,+l,+r} XK{f,k}: XK{xbc(d,r,xbc(d,l,f)),xh6(U32.is_ge(u,6),d,r,xbc(d,l,k))}
    case IArrOp{_,+p,Con{a,Con{i,Con{+v,Nil{}}}}} XK{f,k}: xrn(d,i,xrn(d,a,XK{xbc(d,v,f),
      xh6(Bool.not(Bool.and(Bool.or(U32.is_eq(p,80),U32.is_eq(p,81)),xjb(fc(d,v,e)))),d,v,k)}))
    case o _: xrf(d,opt_op_uses_list(o),w)
def xq4(+c:Nat,+a:RaVec<U32>,b:List<&2,IrOp>,d:XK)->XK:
  match b:
    case Nil{}: d
    case Con{e,t}: xq4(c,a,t,xrd(c,a,e,d))
def xns(+d:Nat,+a:RaVec<U32>,b:List<&2,IrBlock>,f:XK)->XK:
  match b:
    case Nil{}: f
    case Con{IrBlock{_,e,c},t}: xns(d,a,t,xq4(d,a,e,xrf(d,opt_term_uses_list(c),f)))
def xm7(+b:Nat,+a:U32,d:RaVec<U32>,+v:U32,e:RaVec<Bool>)->RaVec<Bool>:
  +o=fc(b,v,d)
  xh6(Bool.and(U32.is_gt(o,0),U32.is_le(o,a)),b,U32.sub(o,1),xbc(b,v,e))
def xqf(+d:Nat,b:List<&2,U32>,+c:U32,+e:RaVec<Bool>)->RaVec<Bool>:
  match b:
    case Nil{}: e
    case Con{a,t}: xqf(d,t,U32.add(c,1),xh6(xbk(d,c,e),d,a,e))
def xgh(+e:Nat,b:List<&2,IrBlock>,j:List<&2,IrOp>,d:RaVec<Bool>)->RaVec<Bool>:
  match b j:
    case Nil{} Nil{}: d
    case Con{IrBlock{_,g,_},t} Nil{}: xgh(e,t,g,d)
    case _ Con{ITag{_,s},f}: xgh(e,b,f,xbc(e,s,d))
    case _ Con{ITake{_,s},f}: xgh(e,b,f,xbc(e,s,d))
    case _ Con{ICallDirect{_,_,h},f}: xgh(e,b,f,ra_vec_set_all(Bool,e,True{},h,d))
    case _ Con{ICallClosure{_,_,i},f}: xgh(e,b,f,ra_vec_set_all(Bool,e,True{},i,d))
    case _ Con{IApply{_,c,a},f}: xgh(e,b,f,xbc(e,a,xbc(e,c,d)))
    case _ Con{_,f}: xgh(e,b,f,d)
def xm8(h:Nat,b:U32,a:U32,i:RaVec<U32>,d:IrTerm,+f:RaVec<Bool>)->RaVec<Bool>:
  match d:
    case TBr{c,_,_}: xm7(h,b,i,c,f)
    case TTailCall{g,e}: Bool.pick(RaVec<Bool>,U32.is_eq(g,a),xqf(h,e,0,f),f)
    case _: f
def xm9(+f:Nat,+a:U32,+b:U32,+g:RaVec<U32>,+e:RaVec<Bool>,d:List<&2,IrBlock>,m:List<&2,IrOp>,
  c:IrTerm,+h:RaVec<Bool>)->RaVec<Bool>:
  match d m:
    case Nil{} Nil{}: xm8(f,a,b,g,c,h)
    case Con{IrBlock{_,k,i},t} Nil{}: xm9(f,a,b,g,e,t,k,i,xm8(f,a,b,g,c,h))
    case _ Con{IBin{_,o,+l,+r},j}: xm9(f,a,b,g,e,d,j,c,Bool.pick(RaVec<Bool>,Bool.or(U32.is_ne(o,0),
      Bool.not(Bool.or(xbk(f,l,e),xbk(f,r,e)))),xm7(f,a,g,r,xm7(f,a,g,l,h)),h))
    case _ Con{IUn{_,_,s},j}: xm9(f,a,b,g,e,d,j,c,xm7(f,a,g,s,h))
    case _ Con{ICmp{_,p,l,r},j}: xm9(f,a,b,g,e,d,j,c,Bool.pick(RaVec<Bool>,U32.is_ge(p,1),xm7(f,a,g,
      r,xm7(f,a,g,l,h)),h))
    case _ Con{_,j}: xm9(f,a,b,g,e,d,j,c,h)
type XD is Data:
  XD{org:RaVec<U32>,used:RaVec<U32>,bad:RaVec<Bool>,sc_arr:RaVec<Bool>,wrap:RaVec<U32>}
def xhu(+a:Bool,+c:Nat,n:Nat,+b:U32,m:RaVec<U32>)->RaVec<U32>:
  match n:
    case 0n: m
    case 1n+p: xhu(a,c,p,U32.add(b,1),y2(c,b,Bool.pick(U32,a,U32.shln(1,U32.to_nat(b)),U32.add(b,
      1)),m))
def xnt(b:Nat,v:U32,c:XD)->U32:
  match c:
    case XD{a,_,_,_,_}: fc(b,v,a)
def xli(+j:Nat,+b:U32,+d:U32,k:XD)->XD:
  match k:
    case XD{+c,e,+f,i,l}:
      g=Bool.pick(RaVec<U32>,U32.is_lt(d,b),c,y2(j,d,4294967295,c))
      h=Bool.pick(RaVec<Bool>,U32.is_lt(d,b),xbc(j,d,f),f)
      XD{g,e,h,i,l}
def xin(+a:U32,+b:U32)->U32: Bool.pick(U32,U32.is_zero(b),a,Bool.pick(U32,Bool.or(U32.is_zero(a),
  U32.is_eq(a,b)),b,4294967295))
def xqg(+j:Nat,+b:U32,+d:U32,+m:U32,o:XD)->XD:
  match o:
    case XD{+c,f,+g,k,p}:
      h=Bool.pick(RaVec<Bool>,Bool.and(U32.is_lt(d,b),U32.is_ne(m,U32.add(d,1))),xbc(j,d,g),g)
      i=Bool.pick(RaVec<U32>,U32.is_lt(d,b),c,y2(j,d,xin(fc(j,d,c),m),c))
      XD{i,f,h,k,p}
def xio(+b:Nat,+a:U32,+d:U32,f:U32,+c:XD)->XD:
  +e=xnt(b,f,c)
  Bool.pick(XD,Bool.and(U32.is_gt(e,65536),U32.is_le(e,U32.add(65536,a))),xqg(b,a,d,U32.sub(e,
    65536),c),xli(b,a,d,c))
def xjf(+f:Nat,+g:U32,a:U32,e:Bool,v:XD)->XD:
  match v:
    case XD{+j,+b,+k,+l,+q}:
      +r=fc(f,a,j)
      +d=Bool.pick(U32,U32.is_ge(r,65536),U32.sub(r,65536),r)
      +p=Bool.and(U32.is_gt(d,0),U32.is_le(d,g))
      +i=U32.sub(d,1)
      +u=Bool.pick(U32,U32.is_ge(r,65536),2,1)
      +s=fc(f,i,q)
      m=Bool.pick(RaVec<Bool>,Bool.and(p,Bool.and(U32.is_ne(s,0),U32.is_ne(s,u))),xbc(f,i,k),k)
      t=Bool.pick(RaVec<U32>,Bool.and(p,U32.is_zero(s)),y2(f,i,u,q),q)
      h=Bool.pick(RaVec<U32>,p,y2(f,i,U32.add(fc(f,i,b),1),b),b)
      o=Bool.pick(RaVec<Bool>,Bool.and(p,e),xbc(f,i,l),l)
      XD{j,h,m,o,t}
def xkr(+c:Nat,d:RaVec<U32>,+a:U32,b:List<&2,U32>)->Bool:
  match b:
    case Con{_,Con{_,Con{v,_}}}: Bool.or(Bool.and(U32.is_ge(a,79),U32.is_le(a,81)),Bool.and(Bool.or(
      U32.is_eq(a,73),U32.is_eq(a,74)),U32.is_eq(fc(c,v,d),2)))
    case _: False{}
def xps(+e:Nat,+b:U32,z:RaVec<U32>,v:IrOp,+f:XD)->XD:
  match v:
    case ICopy{d,s}: xqg(e,b,d,xnt(e,s,f),f)
    case IArrOp{+k,+c,+l}:
      match k l:
        case Con{+w,t} Con{+a,_}:
          +g=Bool.pick(XD,Bool.or(Bool.and(U32.is_ge(c,72),U32.is_le(c,74)),Bool.and(U32.is_ge(c,
            78),U32.is_le(c,81))),xjf(e,b,a,xkr(e,z,c,l),f),f)
          q=Bool.pick(XD,Bool.or(Bool.and(U32.is_ge(c,72),U32.is_le(c,75)),Bool.and(U32.is_ge(c,79),
            U32.is_le(c,81))),xqg(e,b,w,xnt(e,a,g),g),xli(e,b,w,g))
          opt_foldl2(~U32,~Nat,~U32,~XD,~(p=>h=>i=>j=>xli(p,h,i,j)),e,b,t,q)
        case _ _: opt_foldl2(~U32,~Nat,~U32,~XD,~(p=>h=>i=>j=>xli(p,h,i,j)),e,b,k,f)
    case ITake{Con{+x,t},s}:
      +r=xnt(e,s,f)
      g=Bool.pick(XD,Bool.and(U32.is_gt(r,0),U32.is_le(r,b)),xqg(e,b,x,U32.or(r,65536),f),xli(e,b,x,
        f))
      opt_foldl2(~U32,~Nat,~U32,~XD,~(p=>h=>i=>j=>xli(p,h,i,j)),e,b,t,g)
    case ITake{Nil{},_}: f
    case ICtor{d,_,Con{u,_}}: xio(e,b,d,u,f)
    case IReuse{d,_,_,Con{u,_}}: xio(e,b,d,u,f)
    case _:
      +y=opt_op_dst1(v)
      Bool.pick(XD,U32.is_zero(y),f,xli(e,b,U32.sub(y,1),f))
def xfy(+f:Nat,c:List<&2,U32>,+b:U32,+d:RaVec<U32>,+e:RaVec<Bool>)->RaVec<Bool>:
  match c:
    case Nil{}: e
    case Con{a,t}: xfy(f,t,U32.add(b,1),d,ra_vec_set_if(Bool,f,U32.is_ne(fc(f,a,d),U32.add(b,1)),b,
      True{},e))
def xnu(j:Nat,a:U32,b:IrTerm,i:XD)->XD:
  match b i:
    case TTailCall{g,c} XD{+d,e,+f,h,k}: XD{d,e,Bool.pick(RaVec<Bool>,U32.is_eq(g,a),xfy(j,c,0,d,f),
      f),h,k}
    case _ _: i
def xip(+f:Nat,+b:U32,+a:U32,+h:RaVec<U32>,d:List<&2,IrBlock>,i:XD)->XD:
  match d:
    case Nil{}: i
    case Con{IrBlock{_,e,c},t}: xip(f,b,a,h,t,xnu(f,a,c,opt_foldl3(~IrOp,~Nat,~U32,~RaVec<U32>,~XD,
      ~(j=>k=>g=>l=>m=>xps(j,k,g,l,m)),f,b,h,e,i)))
type Xd is Data:
  Xd{h0:U32,h0_sc:Bool,h1:U32,h1_sc:Bool,h2:U32,h2_sc:Bool,hx:List<&2,XL>}
def xcv(+h:Nat,n:Nat,+a:U32,+b:U32,+c:RaVec<U32>,+f:RaVec<Bool>,+g:RaVec<Bool>,+i:RaVec<U32>,+j:U32,
  +k:U32,+l:U32,m:Nat,+d:List<&2,XL>)->List<&2,XL>:
  match n m:
    case 0n _: d
    case _ 0n: d
    case 1n+p 1n+r:
      +o=p
      +q=r
      +e=Bool.pick(U32,U32.is_eq(fc(h,a,i),2),U32.or(U32.add(a,1),65536),U32.add(a,1))
      low_if(List<&2,XL>,Bool.and(U32.is_ge(fc(h,a,c),b),Bool.and(Bool.not(xbk(h,a,f)),Bool.and(
        U32.is_ne(e,j),Bool.and(U32.is_ne(e,k),U32.is_ne(e,l))))),_=>xcv(h,o,U32.add(a,1),b,c,f,g,i,
        j,k,l,q,Con{XL{e,0,0,xbk(h,a,g)},d}),_=>xcv(h,o,U32.add(a,1),b,c,f,g,i,j,k,l,1n+q,d))
def xiq(+k:Nat,n:Nat,+a:U32,+e:U32,+h:RaVec<U32>,+l:RaVec<Bool>,+m:RaVec<Bool>,+w:RaVec<U32>,+o:U32,
  +q:U32,+b:Bool,+r:U32,+s:U32,+c:Bool,+x:U32,+y:U32,+f:Bool)->Xd:
  match n:
    case 0n: Xd{o,b,r,c,x,f,Nil{}}
    case 1n+p:
      +u=fc(k,a,h)
      +t=Bool.and(U32.is_ge(u,e),Bool.not(xbk(k,a,l)))
      +d=xbk(k,a,m)
      +i=Bool.pick(U32,U32.is_eq(fc(k,a,w),2),U32.or(U32.add(a,1),65536),U32.add(a,1))
      +g=Bool.and(t,U32.is_gt(u,q))
      +j=Bool.and(t,Bool.and(Bool.not(g),U32.is_gt(u,s)))
      +v=Bool.and(t,Bool.and(Bool.not(g),Bool.and(Bool.not(j),U32.is_gt(u,y))))
      xiq(k,p,U32.add(a,1),e,h,l,m,w,Bool.pick(U32,g,i,o),Bool.pick(U32,g,u,q),Bool.pick(Bool,g,d,
        b),Bool.pick(U32,g,o,Bool.pick(U32,j,i,r)),Bool.pick(U32,g,q,Bool.pick(U32,j,u,s)),
        Bool.pick(Bool,g,b,Bool.pick(Bool,j,d,c)),Bool.pick(U32,Bool.or(g,j),r,Bool.pick(U32,v,i,
        x)),Bool.pick(U32,Bool.or(g,j),s,Bool.pick(U32,v,u,y)),Bool.pick(Bool,Bool.or(g,j),c,
        Bool.pick(Bool,v,d,f)))
def xjg(+l:Nat,+a:U32,+b:U32,+f:RaVec<U32>,+g:RaVec<Bool>,+h:RaVec<Bool>,+m:RaVec<U32>,o:Xd)->Xd:
  Xd{+j,c,+k,d,+i,e,_}=o
  Xd{j,c,k,d,i,e,Bool.pick(List<&2,XL>,U32.is_ne(i,0),xcv(l,U32.to_nat(a),0,b,f,g,h,m,j,k,i,5n,
    Nil{}),Nil{})}
def xb4(+c:Nat,+a:U32,+d:U32,+e:U32,+b:RaVec<U32>)->RaVec<U32>: Bool.pick(RaVec<U32>,U32.is_lt(d,a),
  b,y2(c,d,xin(fc(c,d,b),e),b))
def xaf(+c:Nat,+a:U32,+d:U32,+b:RaVec<U32>)->RaVec<U32>: Bool.pick(RaVec<U32>,U32.is_lt(d,a),b,y2(c,
  d,4294967295,b))
def xe1(+c:Nat,+a:U32,+d:U32,f:U32,+b:RaVec<U32>)->RaVec<U32>:
  +e=fc(c,f,b)
  Bool.pick(RaVec<U32>,Bool.and(U32.is_gt(e,65536),U32.is_le(e,U32.add(65536,a))),xb4(c,a,d,U32.sub(
    e,65536),b),xaf(c,a,d,b),)
def xlj(+e:Nat,+b:U32,r:IrOp,+c:RaVec<U32>)->RaVec<U32>:
  match r:
    case ICopy{d,s}: xb4(e,b,d,fc(e,s,c),c)
    case IArrOp{+h,+l,+i}:
      match h i:
        case Con{+u,t} Con{+a,_}:
          m=Bool.pick(RaVec<U32>,opt_stc_is_pass(l),xb4(e,b,u,fc(e,a,c),c),xaf(e,b,u,c),)
          opt_foldl2(~U32,~Nat,~U32,~RaVec<U32>,~(k=>f=>g=>o=>xaf(k,f,g,o)),e,b,t,m)
        case _ _: opt_foldl2(~U32,~Nat,~U32,~RaVec<U32>,~(k=>f=>g=>o=>xaf(k,f,g,o)),e,b,h,c)
    case ITake{Con{+v,t},s}:
      +p=fc(e,s,c)
      m=Bool.pick(RaVec<U32>,Bool.and(U32.is_gt(p,0),U32.is_le(p,b)),xb4(e,b,v,U32.or(p,65536),c),
        xaf(e,b,v,c),)
      opt_foldl2(~U32,~Nat,~U32,~RaVec<U32>,~(k=>f=>g=>o=>xaf(k,f,g,o)),e,b,t,m)
    case ITake{Nil{},_}: c
    case ICtor{+d,_,Con{q,_}}: xe1(e,b,d,q,c)
    case IReuse{+d,_,_,Con{q,_}}: xe1(e,b,d,q,c)
    case _:
      +w=opt_op_dst1(r)
      Bool.pick(RaVec<U32>,U32.is_zero(w),c,xaf(e,b,U32.sub(w,1),c))
def xe2(+f:Nat,+b:U32,c:List<&2,IrBlock>,d:RaVec<U32>)->RaVec<U32>:
  match c:
    case Nil{}: d
    case Con{IrBlock{_,e,_},t}: xe2(f,b,t,opt_foldl2(~IrOp,~Nat,~U32,~RaVec<U32>,~(v=>a=>h=>o=>
      xlj(v,a,h,o)),f,b,e,d))
def xe3(n:Nat,+d:Nat,+a:U32,+b:List<&2,IrBlock>,c:RaVec<U32>)->RaVec<U32>:
  match n:
    case 0n: c
    case 1n+p: xe3(p,d,a,b,xe2(d,a,b,c))
def xks(+c:XB,+e:U32,+f:U32,g:U32,+b:U32,a:List<&2,X64Inst>,d:List<&2,X64Inst>)->XA:
  l=em(XLabel{b},xcy(f,7,em(XAluRR{0,7,0},em(XShift{8,0,3,False{}},xd1(c,U32.add(b,1),xcy(g,0,
    em(XAluRI{1,0,1},xgb(em(XJcc{5,b},em(XCmpRI{0,6},em(XAluRI{5,0,127},em(XShift{9,0,56,False{}},
    em(XMovRR{0,6},vh(U32.is_ge(e,65536),xcy(f,0,em(XAluRR{7,0,0},gp(c,6,U32.sub(U32.and(e,65535),
    1),a))),j=>em(XLoad{6,7,0},em(XAluRR{0,7,0},em(XShift{8,0,3,False{}},xd1(c,U32.add(b,2),em(XJcc{
    5,b},em(XCmpRI{0,2},em(XAluRI{5,0,127},em(XShift{9,0,56,False{}},em(XMovRR{0,6},
    j)))))))))))))))))))))))
  XA{l,U32.add(b,3),d}
def xjh(+d:XB,+f:U32,+g:U32,h:U32,i:XA)->XA:
  XA{e,+c,+b}=i
  xbi(List<&2,X64Inst>,XA,U32.is_zero(f),e,a=>XA{a,c,b},a=>xks(d,f,g,h,c,a,b))
def wd(a:List<&2,IrOp>)->Bool:
  match a:
    case Nil{}: True{}
    case Con{IConst{_,_},t}: wd(t)
    case Con{ICmp{_,_,_,_},t}: wd(t)
    case Con{ITag{_,_},t}: wd(t)
    case Con{ICopy{_,_},t}: wd(t)
    case _: False{}
def xlk(e:Maybe<&2,IrBlock>,+p:U32,+a:U32,+b:U32)->Bool:
  match e:
    case Some{IrBlock{_,_,TFail{_}}}: True{}
    case Some{IrBlock{_,d,TBr{c,_,_}}}: Bool.or(U32.is_eq(b,a),Bool.and(U32.is_eq(c,p),wd(d)))
    case _: U32.is_eq(b,a)
def xll(k:Nat,l:Maybe<&2,IrBlock>,+d:U32,+p:U32,+e:U32,+h:U32,+f:RaVec<Maybe<&2,IrBlock>>)->U32:
  match k l:
    case 1n+q Some{IrBlock{_,Nil{},TRet{+j}}}: Bool.pick(U32,U32.is_lt(j,d),U32.add(j,1),0)
    case 1n+q Some{IrBlock{_,c,TBr{_,+i,+g}}}:
      +a=Bool.pick(U32,wd(c),opt_esc_ret_param(ra_vec_get(Maybe<&2,IrBlock>,5n,None{},i,f),d),0)
      +b=ra_vec_get(Maybe<&2,IrBlock>,5n,None{},g,f)
      Bool.pick(U32,Bool.and(U32.is_ne(a,0),Bool.or(U32.is_eq(opt_esc_ret_param(b,d),a),U32.is_ne(
        xll(q,b,d,p,e,a,f),0))),a,0)
    case 0n Some{IrBlock{_,c,TBr{_,+i,+g}}}: Bool.to_u32(Bool.and(wd(c),Bool.and(U32.is_eq(
      opt_esc_ret_param(ra_vec_get(Maybe<&2,IrBlock>,5n,None{},i,f),d),h),xlk(ra_vec_get(Maybe<&2,
      IrBlock>,5n,None{},g,f),p,e,g))))
    case _ _: 0
def xna(+b:U32,d:List<&2,IrBlock>)->U32:
  match d:
    case Con{IrBlock{0,+a,TBr{+c,+h,+i}},e}:
      +j=opt_esc_b0_pn(c,b,a,UM0{})
      +p=Bool.pick(U32,U32.is_lt(c,b),c,U32.sub(j,1))
      +k=Bool.pick(U32,U32.is_lt(c,b),i,h)
      +l=opt_index_blks(e,RVEmpty{})
      +f=Bool.pick(U32,Bool.and(U32.is_le(b,5),Bool.and(Bool.or(U32.is_lt(c,b),U32.is_ne(j,0)),
        Bool.and(U32.is_lt(k,1024),wd(a)))),xll(1n,ra_vec_get(Maybe<&2,IrBlock>,5n,None{},k,l),b,p,
        Bool.pick(U32,U32.is_lt(c,b),h,i),0,l),0)
      Bool.pick(U32,U32.is_ne(f,0),U32.or(U32.shln(f,4n),U32.add(p,1)),0)
    case _: 0
def xfz(e:Maybe<&2,IrBlock>,+p:U32)->Bool:
  match e:
    case Some{IrBlock{_,Con{ITake{Con{+a,Nil{}},+s},Nil{}},TRet{+b}}}: Bool.and(U32.is_eq(s,p),
      U32.is_eq(b,a))
    case Some{IrBlock{_,Con{ITake{Con{+a,Nil{}},+s},Con{IKeep{+c,+d},Nil{}}},TRet{+b}}}: Bool.and(
      U32.is_eq(s,p),Bool.and(U32.is_eq(d,a),U32.is_eq(b,c)))
    case Some{IrBlock{_,Con{ITake{Con{+a,Nil{}},+s},Con{ICopy{+c,+d},Nil{}}},TRet{+b}}}: Bool.and(
      U32.is_eq(s,p),Bool.and(U32.is_eq(d,a),U32.is_eq(b,c)))
    case _: False{}
def xff(+a:U32,+b:U32,c:List<&2,IrOp>)->U32:
  match c:
    case Nil{}: 0
    case Con{ITag{d,+p},t}: Bool.pick(U32,Bool.and(U32.is_eq(d,b),U32.is_lt(p,a)),U32.add(p,1),
      xff(a,b,t))
    case Con{_,t}: xff(a,b,t)
def xhc(+p:U32,+d:RaVec<Maybe<&2,IrBlock>>,b:List<&2,IrSwitchArm>)->U32:
  match b:
    case Nil{}: 0
    case Con{IrArm{+a,+c},t}: Bool.pick(U32,Bool.and(U32.is_ge(a,39),Bool.and(U32.is_lt(a,65536),
      Bool.and(U32.is_lt(c,1024),xfz(ra_vec_get(Maybe<&2,IrBlock>,5n,None{},c,d),p)))),a,xhc(p,d,t))
def xc8(+c:U32,+e:U32,+f:U32,+g:U32,+h:RaVec<Maybe<&2,IrBlock>>,m:List<&2,IrOp>,+i:U32Map,
  +b:U32Map)->U32:
  match m:
    case Nil{}: 0
    case Con{IConst{d,v},t}: xc8(c,e,f,g,h,t,um_set(i,d,U32.add(v,1)),b)
    case Con{ITag{d,+p},t}: xc8(c,e,f,g,h,t,i,Bool.pick(U32Map,U32.is_lt(p,c),um_set(b,d,U32.add(p,
      1)),b))
    case Con{ICmp{d,+j,+l,+r},t}:
      +o=um_get(b,l)
      +q=um_get(i,r)
      +k=Bool.pick(U32,U32.is_zero(j),f,g)
      Bool.pick(U32,Bool.and(U32.is_eq(d,e),Bool.and(U32.is_le(j,1),Bool.and(U32.is_ne(o,0),
        Bool.and(U32.is_ne(q,0),Bool.and(U32.is_ge(U32.sub(q,1),39),Bool.and(U32.is_lt(U32.sub(q,1),
        65536),Bool.and(U32.is_lt(k,1024),xfz(ra_vec_get(Maybe<&2,IrBlock>,5n,None{},k,h),U32.sub(o,
        1))))))))),U32.or(16777216,U32.or(U32.shln(U32.sub(q,1),4n),o)),xc8(c,e,f,g,h,t,i,b))
    case Con{_,t}: xc8(c,e,f,g,h,t,i,b)
def xmj(+f:U32,c:List<&2,IrBlock>)->U32:
  match c:
    case Con{IrBlock{0,+a,TSwitch{s,d,_}},b}:
      +g=Bool.pick(U32,Bool.and(U32.is_le(f,5),wd(a)),xff(f,s,a),0)
      +e=Bool.pick(U32,U32.is_ne(g,0),xhc(U32.sub(g,1),opt_index_blks(b,RVEmpty{}),d),0)
      Bool.pick(U32,U32.is_ne(e,0),U32.or(16777216,U32.or(U32.shln(e,4n),g)),0)
    case Con{IrBlock{0,+a,TBr{h,i,j}},b}: Bool.pick(U32,Bool.and(U32.is_le(f,5),wd(a)),xc8(f,h,i,j,
      opt_index_blks(b,RVEmpty{}),a,UM0{},UM0{}),0)
    case _: 0
type XU is Data:
  Xe{}
  XAE{p:U32,cid:U32,ops:List<&2,IrOp>,rv:U32}
def xf0(+b:Nat,+a:RaVec<U32>,v:U32)->Bool:
  +s=fc(b,v,a)
  Bool.and(U32.is_ge(s,1),U32.is_le(s,2))
def xcz(+a:U32,+b:U32Map,+v:U32)->Bool: Bool.or(U32.is_lt(v,a),U32.is_eq(um_get(b,v),1))
def xc0(+a:U32,+b:U32Map,+v:U32)->Bool: Bool.or(U32.is_lt(v,a),U32.is_ne(um_get(b,v),0))
def xgi(+h:Nat,+c:U32,+p:U32,+f:U32,+a:RaVec<U32>,u:List<&2,IrOp>,+i:U32,+e:U32Map,+j:U32Map,+k:U32,
  +b:U32)->Bool:
  match u:
    case Nil{}: Bool.and(U32.is_le(b,12),Bool.and(U32.is_le(k,U32.sub(8,c)),xc0(c,e,i)))
    case Con{ITake{Con{+w,Nil{}},+s},t}: Bool.and(U32.is_eq(s,p),Bool.and(U32.is_ge(f,39),Bool.and(
      U32.is_ge(w,c),Bool.and(U32.is_zero(um_get(e,w)),xgi(h,c,p,f,a,t,i,um_set(e,w,1),j,U32.add(k,
      1),U32.add(b,1))))))
    case Con{IConst{+d,+v},t}: Bool.and(U32.is_lt(v,2147483647),Bool.and(U32.is_ge(d,c),Bool.and(
      U32.is_zero(um_get(e,d)),xgi(h,c,p,f,a,t,i,um_set(e,d,2),um_set(j,d,U32.add(v,1)),k,U32.add(b,
      1)))))
    case Con{ICopy{+d,+s},t}: Bool.and(U32.is_ge(d,c),Bool.and(U32.is_zero(um_get(e,d)),Bool.and(
      xc0(c,e,s),xgi(h,c,p,f,a,t,i,um_set(e,d,Bool.pick(U32,xcz(c,e,s),1,2)),j,k,U32.add(b,1)))))
    case Con{IKeep{+d,+s},t}: Bool.and(U32.is_ge(d,c),Bool.and(U32.is_zero(um_get(e,d)),Bool.and(
      xc0(c,e,s),Bool.and(xf0(h,a,s),xgi(h,c,p,f,a,t,i,um_set(e,d,Bool.pick(U32,xcz(c,e,s),1,2)),j,
      k,U32.add(b,1))))))
    case Con{ISink{+s},t}: Bool.and(xf0(h,a,s),xgi(h,c,p,f,a,t,i,e,j,k,U32.add(b,1)))
    case Con{IUn{+d,+x,+s},t}: Bool.and(U32.is_le(x,1),Bool.and(U32.is_ge(d,c),Bool.and(U32.is_zero(
      um_get(e,d)),Bool.and(xcz(c,e,s),xgi(h,c,p,f,a,t,i,um_set(e,d,1),j,U32.add(k,1),U32.add(b,
      1))))))
    case Con{IBin{+d,+g,+l,+r},t}:
      +y=um_get(j,r)
      Bool.and(Bool.or(U32.is_le(g,2),Bool.or(Bool.and(U32.is_ge(g,5),U32.is_le(g,9)),U32.is_eq(g,
        15))),Bool.and(U32.is_ge(d,c),Bool.and(U32.is_zero(um_get(e,d)),Bool.and(xcz(c,e,l),
        Bool.and(Bool.pick(Bool,Bool.or(U32.is_eq(g,8),U32.is_eq(g,9)),Bool.and(U32.is_ne(y,0),
        U32.is_lt(U32.sub(y,1),64)),xc0(c,e,r)),xgi(h,c,p,f,a,t,i,um_set(e,d,1),j,U32.add(k,1),
        U32.add(b,1)))))))
    case _: False{}
def xir(+e:Nat,+f:U32,+p:U32,+c:U32,+b:RaVec<U32>,g:Maybe<&2,IrBlock>)->XU:
  match g:
    case Some{IrBlock{_,+a,TRet{+d}}}: Bool.pick(XU,xgi(e,f,p,c,b,a,d,UM0{},UM0{},0,0),XAE{p,c,a,d},
      Xe{})
    case _: Xe{}
def xgj(+g:Nat,+h:U32,+p:U32,+a:RaVec<U32>,+i:RaVec<Maybe<&2,IrBlock>>,b:List<&2,IrSwitchArm>,
  e:XU)->XU:
  match b e:
    case _ XAE{j,k,l,f}: XAE{j,k,l,f}
    case Nil{} Xe{}: Xe{}
    case Con{IrArm{+c,+d},t} Xe{}: xgj(g,h,p,a,i,t,Bool.pick(XU,Bool.and(U32.is_lt(c,65536),
      U32.is_lt(d,1024)),xir(g,h,p,c,a,ra_vec_get(Maybe<&2,IrBlock>,5n,None{},d,i)),Xe{}))
def xci(+e:Nat,+b:U32,+f:U32,+g:U32,+h:U32,+a:RaVec<U32>,+i:RaVec<Maybe<&2,IrBlock>>,q:List<&2,
  IrOp>,+j:U32Map,+c:U32Map)->XU:
  match q:
    case Nil{}: Xe{}
    case Con{IConst{d,v},t}: xci(e,b,f,g,h,a,i,t,um_set(j,d,U32.add(v,1)),c)
    case Con{ITag{d,+p},t}: xci(e,b,f,g,h,a,i,t,j,Bool.pick(U32Map,U32.is_lt(p,b),um_set(c,d,
      U32.add(p,1)),c))
    case Con{ICmp{d,+k,+l,+r},t}:
      +s=um_get(c,l)
      +u=um_get(j,r)
      Bool.pick(XU,Bool.and(U32.is_eq(d,f),Bool.and(U32.is_le(k,1),Bool.and(U32.is_ne(s,0),Bool.and(
        U32.is_ne(u,0),Bool.and(U32.is_lt(U32.sub(u,1),65536),U32.is_lt(Bool.pick(U32,U32.is_zero(
        k),g,h),1024)))))),xir(e,b,U32.sub(s,1),U32.sub(u,1),a,ra_vec_get(Maybe<&2,IrBlock>,5n,
        None{},Bool.pick(U32,U32.is_zero(k),g,h),i)),xci(e,b,f,g,h,a,i,t,j,c))
    case Con{_,t}: xci(e,b,f,g,h,a,i,t,j,c)
def xlm(+g:Nat,+d:U32,+b:RaVec<U32>,e:List<&2,IrBlock>)->XU:
  match e:
    case Con{IrBlock{0,+a,TSwitch{s,f,_}},c}:
      +h=Bool.pick(U32,Bool.and(U32.is_le(d,5),wd(a)),xff(d,s,a),0)
      Bool.pick(XU,U32.is_ne(h,0),xgj(g,d,U32.sub(h,1),b,opt_index_blks(c,RVEmpty{}),f,Xe{}),Xe{})
    case Con{IrBlock{0,+a,TBr{i,j,k}},c}: Bool.pick(XU,Bool.and(U32.is_le(d,5),wd(a)),xci(g,d,i,j,k,
      b,opt_index_blks(c,RVEmpty{}),a,UM0{},UM0{}),Xe{})
    case _: Xe{}
def xhd(n:Nat,+i:U32,m:U32Map)->U32Map:
  match n:
    case 0n: m
    case 1n+p: xhd(p,U32.add(i,1),um_set(m,i,U32.add(xfb(i),1)))
def xao(+e:U32,w:List<&2,IrOp>,+j:U32,+b:U32Map,+i:U32Map,o:List<&2,U32>,h:List<&2,X64Inst>)->
  List<&2,X64Inst>:
  match w o:
    case Nil{} _:
      +p=um_get(i,j)
      em(XLabel{2147614719},em(XRet{},g0(U32.is_ne(p,0),h,a=>em(XMovRI32{0,U32.sub(p,1)},a),a=>
        em(XMovRR{0,U32.sub(um_get(b,j),1)},a))))
    case Con{IConst{d,v},t} k: xao(e,t,j,b,um_set(i,d,U32.add(v,1)),k,h)
    case Con{ICopy{+d,+s},t} k: xao(e,t,j,um_set(b,d,um_get(b,s)),um_set(i,d,um_get(i,s)),k,h)
    case Con{IKeep{+d,+s},t} k: xao(e,t,j,um_set(b,d,um_get(b,s)),um_set(i,d,um_get(i,s)),k,h)
    case Con{ISink{_},t} k: xao(e,t,j,b,i,k,h)
    case Con{ITake{Con{d0,Nil{}},_},t} Con{+g,q}: xao(e,t,j,um_set(b,d0,U32.add(g,1)),i,q,xef(g,
      em(XMovRR{g,e},h)))
    case Con{IUn{d,+x,s},t} Con{+g,q}:
      +u=U32.sub(um_get(b,s),1)
      xao(e,t,j,um_set(b,d,U32.add(g,1)),i,q,g0(U32.is_zero(x),h,a=>xc6(g,em(XAluRR{1,g,u},
        em(XMovRI32{g,0},a))),a=>xc6(g,em(XAluRI{7,g,4294967295},em(XMovRR{g,u},a)))))
    case Con{IBin{d,+f,l,+r},t} Con{+g,q}:
      +u=U32.sub(um_get(b,l),1)
      +rr=U32.sub(um_get(b,r),1)
      +p=um_get(i,r)
      xao(e,t,j,um_set(b,d,U32.add(g,1)),i,q,g0(U32.is_ne(p,0),vx(U32.is_ne(g,u),XMovRR{g,u},h),a=>
        g0(U32.is_eq(f,2),a,m=>em(XMul{g,0},em(XMovRI32{0,U32.sub(p,1)},m)),m=>g0(Bool.or(U32.is_eq(
        f,8),U32.is_eq(f,9)),m,z=>xdm(U32.is_eq(f,8),g,em(XShift{f,g,U32.sub(p,1),False{}},z)),z=>
        xdm(U32.is_le(f,1),g,em(XAluRI{Bool.pick(U32,U32.is_eq(f,15),1,f),g,U32.sub(p,1)},z)))),a=>
        g0(U32.is_eq(f,2),a,m=>em(XMul{g,rr},m),m=>xdm(U32.is_le(f,1),g,em(XAluRR{Bool.pick(U32,
        U32.is_eq(f,15),1,f),g,rr},m)))))
    case _ _: h
def xln(+e:U32,f:XU,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match f:
    case Xe{}: b
    case XAE{+p,+c,d,g}:
      +a=xfb(p)
      xao(a,d,g,xhd(U32.to_nat(e),0,UM0{}),UM0{},b5k_list_app(U32,[10,11,7],low_drop(U32,U32.to_nat(
        e),[6,2,1,8,9])),em(XJcc{5,2147614719},em(XCmpRI{0,U32.or(65536,c)},em(XShift{9,0,40,False{
        }},em(XMovRR{0,a},b)))))
def xq5(+e:U32,+f:U32,g:XU,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  match f:
    case 0: xln(e,g,d)
    case +b:
      +c=xfb(U32.sub(U32.and(b,15),1))
      g0(U32.is_ne(U32.and(b,16777216),0),d,a=>em(XLabel{2147614719},em(XRet{},xef(0,em(XMovRR{0,c},
        em(XJcc{5,2147614719},em(XCmpRI{0,U32.or(65536,U32.and(U32.shrn(b,4n),65535))},em(XShift{9,
        0,40,False{}},em(XMovRR{0,c},a)))))))),a=>em(XLabel{2147614719},em(XRet{},em(XMovRR{0,
        xfb(U32.sub(U32.shrn(b,4n),1))},em(XJcc{5,2147614719},em(XTestRR{c,c},a))))))
def xfg(n:Nat,+c:U32,+d:U32,+b:U32,e:List<&2,X64Inst>)->List<&2,X64Inst>:
  match n:
    case 0n: e
    case 1n+p:
      +r=xfb(c)
      xfg(p,U32.add(c,1),d,b,vh(U32.is_ne(U32.and(d,U32.shln(1,U32.to_nat(c))),0),e,a=>em(XJcc{8,b},
        em(XTestRR{r,r},a))))
def xis(a:Bool,+i:U32,j:XU,+f:U32,+g:U32,h:List<&2,U32>,d:U32,k:U32,b:Bool,c:Bool,l:U32,m:U32)->
  List<&2,X64Inst>:
  match a:
    case True{}: xad(True{},h,Nil{})
    case False{}: xpq(b,c,l,m,em(XStore{5,k,7},em(XSubRsp{d},xad(True{},h,em(XMovRR{5,4},em(XPush{
      5},xfg(U32.to_nat(g),0,f,2147614718,xq5(g,i,j,Nil{}))))))))
def xit(+c:Nat,n:Nat,+a:U32,+d:RaVec<U32>,+b:U32)->U32:
  match n:
    case 0n: b
    case 1n+p:
      +r=fc(c,a,d)
      xit(c,p,U32.add(a,1),d,U32.or(b,U32.or(Bool.pick(U32,xa2(r),4,0),U32.or(Bool.pick(U32,Bool.or(
        U32.is_eq(r,8),U32.is_eq(r,9)),1,0),Bool.pick(U32,Bool.or(U32.is_eq(r,10),U32.is_eq(r,11)),
        2,0)))))
def xfh(b:List<&2,IrBlock>,+a:U32)->U32:
  match b:
    case Nil{}: a
    case Con{IrBlock{_,_,TRet{_}},t}: xfh(t,U32.add(a,1))
    case Con{_,t}: xfh(t,a)
def xj5(+b:Bool,a:Bool,+d:List<&2,U32>,+c:List<&2,U32>)->U32:
  +r=Bool.pick(U32,b,xb8(d),0)
  Bool.pick(U32,U32.is_ne(r,0),r,Bool.pick(U32,Bool.and(b,a),Bool.pick(U32,xcp(10,c),Bool.pick(U32,
    xcp(11,c),0,11),10),0))
def xdh(+a:XB,c:List<&2,IrBlock>)->Bool:
  match c:
    case Nil{}: False{}
    case Con{IrBlock{_,_,TTailCall{_,+b}},t}: Bool.or(ra_is_nonempty(xbd(True{},a,xbd(False{},a,
      Nil{},b,0,Nil{}),b,0,Nil{})),xdh(a,t))
    case Con{_,t}: xdh(a,t)
def xgk(+c:Nat,+d:RaVec<Bool>,+e:RaVec<U32>,+f:U32,b:List<&2,IrBlock>,i:List<&2,IrOp>)->Bool:
  match b i:
    case Nil{} Nil{}: False{}
    case Con{IrBlock{_,g,_},t} Nil{}: xgk(c,d,e,f,t,g)
    case _ Con{IArrOp{Con{_,Con{j,_}},72,Con{a,_}},h}: Bool.or(Bool.and(U32.is_eq(fc(c,a,e),f),
      xbk(c,j,d)),xgk(c,d,e,f,b,h))
    case _ Con{IArrOp{Con{j,_},78,Con{a,_}},h}: Bool.or(Bool.and(U32.is_eq(fc(c,a,e),f),xbk(c,j,d)),
      xgk(c,d,e,f,b,h))
    case _ Con{_,h}: xgk(c,d,e,f,b,h)
def xpt(+f:U32,+a:List<&2,U32>,i:XQ)->XQ:
  XQ{+g,+b,+c,+h,+d,+e}=i
  Bool.pick(XQ,U32.is_zero(g),XQ{1,f,a,h,d,e},Bool.pick(XQ,Bool.and(U32.is_zero(h),Bool.not(
    Bool.and(U32.is_eq(f,b),xnn(a,c)))),XQ{g,b,c,1,f,a},XQ{g,b,c,h,d,e}))
def xpu(g:Xt,s:XG)->XG:
  Xt{+m,_,_}=g
  XG{+a,h,+f,i,b,c,d,e,j}=s
  XG{Bool.pick(U32,U32.is_zero(a),m,a),h,Bool.pick(U32,Bool.and(U32.is_ne(a,0),Bool.and(U32.is_ne(a,
    m),U32.is_zero(f))),m,f),i,b,c,d,e,j}
def xlo(f:U32,a:List<&2,U32>,s:XG)->XG:
  XG{g,h,i,j,b,c,d,e,k}=s
  XG{g,h,i,j,b,c,d,e,xpt(f,a,k)}
def xc9(+d:Nat,+b:RaVec<U32>,a:List<&2,IrBlock>,j:List<&2,IrOp>,e:XG)->XG:
  match a j:
    case Nil{} Nil{}: e
    case Con{IrBlock{_,f,_},t} Nil{}: xc9(d,b,t,f,e)
    case _ Con{IBin{_,+g,_,r},h}:
      +k=fc(d,r,b)
      xc9(d,b,a,h,xbi(XG,XG,Bool.and(Bool.or(U32.is_eq(g,3),U32.is_eq(g,4)),Bool.and(xjb(k),
        Bool.and(U32.is_ge(U32.sub(k,1),3),Bool.not(xgz(U32.sub(k,1)))))),e,s=>xpu(xqb(U32.sub(k,
        1)),s),s=>s))
    case _ Con{ILut{_,_,m,i},h}: xc9(d,b,a,h,xlo(m,i,e))
    case _ Con{_,h}: xc9(d,b,a,h,e)
def xj6(+b:Nat,+a:RaVec<U32>,+e:RaVec<Bool>,c:List<&2,IrOp>)->List<&2,IrOp>:
  match c:
    case Con{IConst{+d,v},+t}: Bool.pick(List<&2,IrOp>,Bool.and(xjb(fc(b,d,a)),Bool.not(xbk(b,d,
      e))),xj6(b,a,e,t),Con{IConst{d,v},t})
    case f: f
type X6 is Data:
  X6{c:U32,tb:U32,eb:U32}
def xj7(e:Bool,+b:U32,p:U32,+c:U32,+d:U32)->X6:
  +a=U32.is_zero(b)
  X6{Bool.pick(U32,e,U32.add(p,1),0),Bool.pick(U32,a,d,c),Bool.pick(U32,a,c,d)}
def xoz(+e:Nat,+a:U32,+f:RaVec<U32>,+g:RaVec<U32>,h:List<&2,IrOp>,+c:U32,+i:U32,+j:U32)->X6:
  match h:
    case Nil{}: X6{Bool.pick(U32,U32.is_lt(c,a),U32.add(c,1),0),i,j}
    case Con{ICmp{+d,+b,+p,+k},Nil{}}: xj7(Bool.and(Bool.and(U32.is_le(b,1),Bool.and(U32.is_eq(d,c),
      U32.is_eq(fc(e,d,g),1))),Bool.and(U32.is_lt(p,a),U32.is_eq(fc(e,k,f),1))),b,p,i,j)
    case Con{IConst{+k,0},Con{ICmp{+d,+b,+p,l},Nil{}}}: xj7(Bool.and(Bool.and(U32.is_le(b,1),
      Bool.and(U32.is_eq(k,l),U32.is_eq(fc(e,k,g),1))),Bool.and(Bool.and(U32.is_eq(d,c),U32.is_eq(
      fc(e,d,g),1)),U32.is_lt(p,a))),b,p,i,j)
    case _: X6{0,0,0}
def xnv(+f:Nat,a:U32,+b:RaVec<U32>,g:RaVec<Bool>,h:RaVec<U32>,d:List<&2,IrBlock>)->X6:
  match d:
    case Con{IrBlock{0,e,TBr{c,i,j}},_}: xoz(f,a,b,h,xj6(f,b,g,e),c,i,j)
    case _: X6{0,0,0}
def xqh(-R:Type,t:X6,k:U32->U32->U32->R)->R:
  X6{c,a,b}=t
  k(c,a,b)
type XY is Data:
  XY{bm:RaVec<U32>,own:RaVec<Bool>}
def xbz(+b:Nat,+e:U32,+m:U32,+o:Bool,g:List<&2,U32>,f:XY)->XY:
  match g f:
    case Nil{} _: f
    case Con{+d,t} XY{+c,+a}: xbz(b,e,m,o,t,XY{Bool.pick(RaVec<U32>,U32.is_zero(m),c,y2(b,d,U32.or(
      fc(b,d,c),m),c)),Bool.pick(RaVec<Bool>,Bool.or(o,U32.is_lt(d,e)),xbc(b,d,a),a)})
def xj8(+c:Nat,+f:U32,b:List<&2,IrBlock>,i:List<&2,IrOp>,j:XY)->XY:
  match b i j:
    case Nil{} Nil{} _: j
    case Con{IrBlock{_,h,_},t} Nil{} _: xj8(c,f,t,h,j)
    case _ Con{ICopy{d,+s},g} XY{+e,+a}: xj8(c,f,b,g,xbz(c,f,fc(c,s,e),xbk(c,s,a),Con{d,Nil{}},XY{e,
      a}))
    case _ Con{IKeep{d,+s},g} XY{+e,+a}: xj8(c,f,b,g,xbz(c,f,fc(c,s,e),xbk(c,s,a),Con{d,Nil{}},XY{e,
      a}))
    case _ Con{ITake{k,+s},g} XY{+e,+a}: xj8(c,f,b,g,xbz(c,f,fc(c,s,e),xbk(c,s,a),k,XY{e,a}))
    case _ Con{IArrOp{k,_,_},g} XY{e,a}: xj8(c,f,b,g,xbz(c,f,0,True{},k,XY{e,a}))
    case _ Con{m,g} XY{e,+a}:
      +l=opt_op_dst1(m)
      xj8(c,f,b,g,XY{e,ra_vec_set_if(Bool,c,U32.is_ne(l,0),U32.sub(l,1),True{},a)})
type Xb is Data:
  Xb{bad:U32,htk:U32,hr:U32,hk:U32}
def xem(+b:Nat,+c:RaVec<U32>,d:List<&2,U32>)->U32: opt_foldl2(~U32,~Nat,~RaVec<U32>,~U32,~(e=>f=>v=>
  a=>U32.or(fc(e,v,f),a)),b,c,d,0)
def xgl(+e:Nat,+f:RaVec<U32>,b:List<&2,U32>,+c:U32)->U32:
  match b:
    case Nil{}: 0
    case Con{a,t}:
      +d=U32.shln(1,U32.to_nat(c))
      +m=fc(e,a,f)
      U32.or(Bool.pick(U32,U32.is_eq(m,d),0,U32.or(d,m)),xgl(e,f,t,U32.add(c,1)))
def xnb(+d:Nat,n:Nat,+a:U32,+e:RaVec<U32>,+b:RaVec<Bool>,+c:U32)->U32:
  match n:
    case 0n: c
    case 1n+p:
      +m=fc(d,a,e)
      xnb(d,p,U32.add(a,1),e,b,U32.or(c,Bool.pick(U32,Bool.and(U32.is_ne(m,0),Bool.or(xbk(d,a,b),
        U32.is_ne(U32.and(m,U32.sub(m,1)),0))),m,0)))
def xd5(+c:Nat,+b:U32,+d:RaVec<U32>,a:List<&2,IrBlock>,q:List<&2,IrOp>,l:Xb)->Xb:
  match a q l:
    case Nil{} Nil{} _: l
    case Con{IrBlock{_,i,TTailCall{o,+h}},t} Nil{} Xb{e,f,j,k}: xd5(c,b,d,t,i,Xb{U32.or(e,Bool.pick(
      U32,U32.is_eq(o,b),xgl(c,d,h,0),xem(c,d,h))),f,j,k})
    case Con{IrBlock{_,i,_},t} Nil{} _: xd5(c,b,d,t,i,l)
    case _ Con{ITake{r,s},g} Xb{e,f,j,k}:
      +n=b5k_u32_list_len(r)
      +m=fc(c,s,d)
      xd5(c,b,d,a,g,Xb{U32.or(e,Bool.pick(U32,U32.is_gt(n,8),m,0)),U32.or(f,Bool.pick(U32,Bool.and(
        U32.is_gt(n,0),U32.is_le(n,8)),m,0)),j,k})
    case _ Con{IKeep{_,s},g} Xb{e,f,j,k}: xd5(c,b,d,a,g,Xb{e,f,j,U32.or(k,fc(c,s,d))})
    case _ Con{ICallDirect{_,p,+h},g} Xb{e,f,j,k}: xd5(c,b,d,a,g,Xb{U32.or(e,Bool.pick(U32,
      U32.is_eq(p,b),xgl(c,d,h,0),xem(c,d,h))),f,j,k})
    case _ Con{IReuse{_,u,_,v},g} Xb{e,f,j,k}: xd5(c,b,d,a,g,Xb{U32.or(e,xem(c,d,v)),f,U32.or(j,
      fc(c,u,d)),k})
    case _ Con{ICopy{_,_},g} _: xd5(c,b,d,a,g,l)
    case _ Con{IBin{_,_,_,_},g} _: xd5(c,b,d,a,g,l)
    case _ Con{IUn{_,_,_},g} _: xd5(c,b,d,a,g,l)
    case _ Con{ICmp{_,_,_,_},g} _: xd5(c,b,d,a,g,l)
    case _ Con{ITag{_,_},g} _: xd5(c,b,d,a,g,l)
    case _ Con{ISink{_},g} _: xd5(c,b,d,a,g,l)
    case _ Con{ILut{_,_,_,_},g} _: xd5(c,b,d,a,g,l)
    case _ Con{w,g} Xb{e,f,j,k}: xd5(c,b,d,a,g,Xb{U32.or(e,xem(c,d,opt_op_uses_list(w))),f,j,k})
def xkt(e:RaVec<U32>,f:Xb)->Xp:
  Xb{b,c,g,+d}=f
  +a=U32.and(c,U32.xor(U32.or(b,U32.and(g,U32.xor(d,4294967295))),4294967295))
  Xp{U32.or(a,Bool.pick(U32,Bool.and(U32.is_ne(a,0),U32.is_zero(U32.and(a,d))),65536,0)),e}
def xku(+f:Nat,a:U32,c:U32,b:List<&2,IrBlock>,g:XY)->Xp:
  XY{+d,e}=g
  xkt(d,xd5(f,c,d,b,Nil{},Xb{xnb(f,U32.to_nat(a),0,d,e,0),0,0,0}))
def xcw(n:Nat,+b:U32,+c:U32,+a:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  match n:
    case 0n: d
    case 1n+p: xcw(p,b,U32.sub(c,1),a,em(XPush{0},em(XLoad{0,b,U32.add(a,U32.mul(c,8))},d)))
def xc1(+e:XB,h:Bool,n:Nat,+d:U32,+f:U32,k:XA)->XA:
  match h n k:
    case True{} 0n _: k
    case False{} 0n XA{l,b,c}: XA{em(XRet{},em(XPop{5},em(XMovRR{4,5},em(XLoad{0,5,U32.sub(0,16)},
      l)))),b,c}
    case True{} 1n+p XA{+g,b,c}:
      +i=U32.sub(0,U32.add(24,U32.mul(d,8)))
      xc1(e,True{},p,U32.add(d,1),f,XA{vh(U32.is_ne(U32.and(f,U32.shln(1,U32.to_nat(d))),0),g,a=>
        g0(U32.is_lt(d,5),a,j=>em(XStore{5,i,xfb(d)},j),j=>em(XStore{5,i,0},em(XLoad{0,5,U32.add(16,
        U32.mul(U32.sub(d,5),8))},j)))),b,c})
    case False{} 1n+p XA{+g,+b,+c}: xc1(e,False{},p,U32.add(d,1),f,Bool.pick(XA,U32.is_ne(U32.and(f,
      U32.shln(1,U32.to_nat(d))),0),XA{xc7(False{},e,6,b,U32.add(b,1),em(XLoad{6,5,U32.sub(0,
      U32.add(24,U32.mul(d,8)))},g)),U32.add(b,2),em(XJmp{b},em(XCallSym{"p111_rt_sink"},em(XLoad{7,
      5,U32.sub(0,8)},em(XLabel{U32.add(b,1)},c))))},XA{g,b,c}))
def xdi(+d:String,+h:U32,+e:U32,+b:U32,j:List<&2,X64Inst>)->List<&2,X64Inst>:
  +c : XB=XB{True{},RVEmpty{},0n,16,U32.sub(0,8),0,0,96,Nil{},0,xe9()}
  +f=String.append("$bor.",d)
  +i=U32.sub(h,5)
  xav(xc1(c,False{},U32.to_nat(h),0,e,XA{em(XStore{5,U32.sub(0,16),0},g0(U32.is_gt(h,5),xav(xc1(c,
    True{},U32.to_nat(h),0,e,XA{em(XStore{5,U32.sub(0,8),7},em(XSubRsp{96},em(XMovRR{5,4},em(XPush{
    5},j)))),b,Nil{}})),a=>em(XAddRsp{U32.mul(U32.add(i,Bool.to_u32(U32.is_eq(U32.and(i,1),1))),8)},
    em(XCallSym{f},xcw(U32.to_nat(i),5,U32.sub(i,1),16,vx(U32.is_eq(U32.and(i,1),1),XSubRsp{8},
    a)))),a=>em(XCallSym{f},a))),b,Nil{}}))
def xen(+a:XB,c:List<&2,XL>,b:XA)->XA:
  match c:
    case Nil{}: b
    case Con{XL{d,e,f,_},t}: xen(a,t,xjh(a,d,e,f,b))
def xdr(h:XL,+a:U32,+b:List<&2,X64Inst>)->List<&2,X64Inst>:
  XL{d,+c,_,_}=h
  Bool.pick(List<&2,X64Inst>,U32.is_zero(d),b,em(XJcc{4,a},Bool.pick(List<&2,X64Inst>,U32.is_lt(c,
    16),em(XTestRR{c,c},b),em(XTestRR{0,0},em(XLoad{0,5,c},b)))))
def xnw(+a:U32,b:IrTerm)->IrTerm:
  match b:
    case TJmp{e}: TJmp{U32.add(e,a)}
    case TBr{c,f,g}: TBr{c,U32.add(f,a),U32.add(g,a)}
    case TSwitch{s,d,h}: TSwitch{s,opt_shift_arms(a,d),U32.add(h,a)}
    case _: b
def xfi(+a:U32,b:List<&2,IrBlock>)->List<&2,IrBlock>:
  match b:
    case Nil{}: Nil{}
    case Con{IrBlock{e,d,c},t}: Con{IrBlock{U32.add(e,a),d,xnw(a,c)},xfi(a,t)}
def xlp(+e:Nat,n:Nat,+b:U32,+r:U32,+a:U32,+g:RaVec<U32>,+c:RaVec<U32>,+h:RaVec<Bool>)->Bool:
  match n:
    case 0n: False{}
    case 1n+p: Bool.or(Bool.and(Bool.not(Bool.or(U32.is_eq(b,a),Bool.and(xjb(fc(e,b,c)),Bool.not(
      xbk(e,b,h))))),U32.is_eq(fc(e,b,g),r)),xlp(e,p,U32.add(b,1),r,a,g,c,h))
def xhe(c:IrOp)->Bool:
  match c:
    case IConst{_,_}: True{}
    case IFlt{_,_}: True{}
    case ICopy{_,_}: True{}
    case IUn{_,_,_}: True{}
    case ICmp{_,_,_,_}: True{}
    case IBin{_,+b,_,_}: Bool.and(U32.is_ne(b,3),U32.is_ne(b,4))
    case IArrOp{_,+a,_}: Bool.or(U32.is_eq(a,72),Bool.or(U32.is_eq(a,73),Bool.and(U32.is_ge(a,78),
      U32.is_le(a,81))))
    case _: False{}
def xat(+a:U32,+f:RaVec<U32>,+g:Nat,e:List<&2,IrBlock>,h:List<&2,IrOp>,+d:U32)->Bool:
  match e h:
    case Nil{} Nil{}: True{}
    case Con{IrBlock{_,b,TRet{_}},t} Nil{}: xat(a,f,g,t,b,1)
    case Con{IrBlock{_,b,TTailCall{i,_}},t} Nil{}: Bool.and(U32.is_eq(i,a),xat(a,f,g,t,b,0))
    case Con{IrBlock{_,b,TBr{c,_,_}},t} Nil{}: Bool.and(zv(fc(g,c,f)),xat(a,f,g,t,b,0))
    case Con{IrBlock{_,b,_},t} Nil{}: xat(a,f,g,t,b,0)
    case _ Con{+j,k}: Bool.and(Bool.pick(Bool,U32.is_eq(d,2),Bool.not(xm2(4,0,j)),Bool.or(xhe(j),
      U32.is_eq(d,1))),xat(a,f,g,e,k,Bool.pick(U32,Bool.and(U32.is_eq(d,1),Bool.not(xhe(j))),2,d)))
type XH is Data:
  XH{kind:U32,a:U32,b:U32,off:U32}
def xd6(+c:Nat,+d:RaVec<U32>,+e:U32,+b:U32,a:U32)->Bool: Bool.and(U32.is_eq(fc(c,a,d),e),Bool.or(
  Bool.and(U32.is_ge(b,72),U32.is_le(b,74)),Bool.and(U32.is_ge(b,78),U32.is_le(b,81))))
def xah(+a:U32,+h:Nat,+c:RaVec<U32>,+v:U32,+p:U32,e:List<&2,IrBlock>,j:List<&2,IrOp>)->U32:
  match e j:
    case Nil{} Nil{}: 0
    case Con{IrBlock{_,i,_},t} Nil{}: xah(a,h,c,v,p,t,i)
    case _ Con{IBin{+d,+f,+l,+r},k}:
      +g=fc(h,r,c)
      +m=fc(h,l,c)
      +b=U32.is_eq(d,v)
      Bool.pick(U32,Bool.or(Bool.and(U32.is_zero(a),Bool.and(U32.is_zero(f),Bool.and(b,Bool.and(
        U32.is_eq(l,p),Bool.and(U32.is_ge(g,1),U32.is_le(g,17)))))),Bool.and(U32.is_ge(a,1),
        Bool.and(U32.is_eq(f,5),Bool.and(b,Bool.and(U32.is_ge(g,1),U32.is_le(g,Bool.pick(U32,
        U32.is_eq(a,2),4096,65536))))))),g,Bool.pick(U32,Bool.and(U32.is_ge(a,1),Bool.and(U32.is_eq(
        f,4),Bool.and(b,Bool.and(U32.is_ge(g,2),U32.is_le(g,Bool.pick(U32,U32.is_eq(a,2),1025,
        65536)))))),U32.sub(g,1),Bool.pick(U32,Bool.and(U32.is_zero(a),Bool.and(U32.is_zero(f),
        Bool.and(b,Bool.and(U32.is_eq(r,p),Bool.and(U32.is_ge(m,1),U32.is_le(m,17)))))),m,xah(a,h,c,
        v,p,e,k))))
    case _ Con{_,k}: xah(a,h,c,v,p,e,k)
def xau(+h:Nat,+c:RaVec<U32>,+d:U32,+p:U32,+b:List<&2,IrBlock>,e:List<&2,IrBlock>,+k:U32)->U32:
  match e:
    case Nil{}: k
    case Con{IrBlock{_,_,TTailCall{f,g}},t}:
      +a=xaz(g,U32.to_nat(p))
      +i=xah(1,h,c,a,p,b,Nil{})
      xau(h,c,d,p,b,t,Bool.pick(U32,U32.is_ne(f,d),99,Bool.pick(U32,U32.is_eq(a,p),Bool.pick(U32,
        U32.is_zero(k),1,k),Bool.pick(U32,U32.is_eq(xah(0,h,c,a,p,b,Nil{}),2),Bool.pick(U32,
        U32.is_le(k,2),2,99),Bool.pick(U32,U32.is_ne(i,0),Bool.pick(U32,Bool.or(U32.is_le(k,1),
        U32.is_eq(k,U32.add(100,i))),U32.add(100,i),99),99)))))
    case Con{_,t}: xau(h,c,d,p,b,t,k)
def xiu(b:List<&2,IrOp>,+c:U32,+d:U32,+e:U32,+f:U32)->U32:
  match b:
    case Nil{}: 0
    case Con{ICmp{+i,+a,+l,+r},Nil{}}: Bool.pick(U32,Bool.or(Bool.and(U32.is_eq(i,c),Bool.and(
      Bool.or(U32.is_eq(a,2),U32.is_eq(a,3)),Bool.and(U32.is_eq(d,l),Bool.and(U32.is_eq(e,r),
      U32.is_lt(r,f))))),Bool.and(U32.is_eq(i,c),Bool.and(Bool.or(U32.is_eq(a,4),U32.is_eq(a,5)),
      Bool.and(U32.is_eq(e,l),Bool.and(U32.is_eq(d,r),U32.is_lt(r,f)))))),U32.add(r,1),0)
    case Con{_,t}: xiu(t,c,d,e,f)
def xbr(a:List<&2,IrBlock>,+m:U32,+d:U32)->U32:
  match a:
    case Nil{}: 0
    case Con{IrBlock{_,b,TBr{c,+k,+l}},Con{IrBlock{+e,Con{ICopy{+o,+f},Nil{}},TJmp{+p}},Con{IrBlock{
      +g,Con{ICopy{+q,+h},Nil{}},TJmp{+r}},t}}}:
      +i=Bool.and(U32.is_eq(e,k),U32.is_eq(g,l))
      +s=Bool.pick(U32,Bool.and(Bool.and(U32.is_eq(o,m),U32.is_eq(q,m)),Bool.and(U32.is_eq(p,r),
        Bool.or(i,Bool.and(U32.is_eq(e,l),U32.is_eq(g,k))))),xiu(b,c,Bool.pick(U32,i,f,h),Bool.pick(
        U32,i,h,f),d),0)
      Bool.pick(U32,U32.is_ne(s,0),s,xbr(Con{IrBlock{e,Con{ICopy{o,f},Nil{}},TJmp{p}},Con{IrBlock{g,
        Con{ICopy{q,h},Nil{}},TJmp{r}},t}},m,d))
    case Con{_,t}: xbr(t,m,d)
def xa9(+g:Nat,+e:RaVec<U32>,+m:RaVec<U32>,+o:U32,+f:U32,+h:U32,+b:List<&2,IrBlock>,c:List<&2,
  IrBlock>,p:List<&2,IrOp>,+d:Bool,+j:U32)->U32:
  match c p:
    case Nil{} Nil{}: j
    case Con{IrBlock{w,k,_},t} Nil{}: xa9(g,e,m,o,f,h,b,t,k,U32.is_eq(w,f),j)
    case _ Con{IArrOp{_,q,Con{a,Con{+i,_}}},s}:
      +l=xd6(g,m,o,q,a)
      +u=U32.and(j,65535)
      +r=Bool.pick(U32,l,Bool.pick(U32,U32.is_eq(i,h),1,xah(0,g,e,i,h,b,Nil{})),1)
      +v=Bool.pick(U32,Bool.or(U32.is_zero(u),U32.is_zero(r)),0,U32.max(u,r))
      xa9(g,e,m,o,f,h,b,c,s,d,Bool.pick(U32,U32.is_zero(v),0,U32.or(v,Bool.pick(U32,Bool.or(
        U32.is_ge(j,65536),Bool.and(d,l)),65536,0))))
    case _ Con{_,s}: xa9(g,e,m,o,f,h,b,c,s,d,j)
def xcj(+f:Nat,+c:U32,+a:List<&2,IrBlock>,+b:U32,e:List<&2,IrOp>)->U32:
  match e:
    case Nil{}: 0
    case Con{IBin{+d,0,+l,+r},t}:
      +g=Bool.pick(U32,Bool.and(U32.is_eq(d,b),U32.is_lt(l,c)),xbr(a,r,c),0)
      +h=Bool.pick(U32,Bool.and(U32.is_eq(d,b),U32.is_lt(r,c)),xbr(a,l,c),0)
      Bool.pick(U32,U32.is_ne(g,0),U32.or(U32.shln(U32.add(l,1),16n),g),Bool.pick(U32,U32.is_ne(h,
        0),U32.or(U32.shln(U32.add(r,1),16n),h),xcj(f,c,a,b,t)))
    case Con{_,t}: xcj(f,c,a,b,t)
def xnx(+d:U32,+g:Nat,+e:RaVec<U32>,+h:U32,+j:U32,+b:List<&2,IrBlock>,+a:List<&2,IrOp>,+i:U32,
  +c:U32)->U32:
  match d:
    case 0:
      +f=xah(1,g,e,i,0,Nil{},a)
      Bool.to_u32(Bool.and(U32.is_ne(c,0),Bool.or(U32.is_eq(i,h),Bool.and(U32.is_ne(f,0),U32.is_le(
        U32.sub(f,1),j)))))
    case 1:
      +r=xcj(g,h,b,i,a)
      Bool.pick(U32,U32.is_zero(r),4294967294,Bool.pick(U32,U32.is_zero(c),r,Bool.pick(U32,
        U32.is_eq(c,r),c,4294967294)))
    case _:
      +f=xah(2,g,e,i,0,Nil{},a)
      Bool.pick(U32,Bool.or(U32.is_zero(f),U32.is_eq(c,4294967294)),4294967294,U32.max(c,f))
def xbs(+d:U32,+j:Nat,+g:RaVec<U32>,+k:RaVec<U32>,+l:U32,+m:U32,+o:U32,+b:List<&2,IrBlock>,
  e:List<&2,IrBlock>,p:List<&2,IrOp>,+c:List<&2,IrOp>,+f:U32)->U32:
  match e p:
    case Nil{} Nil{}: f
    case Con{IrBlock{_,+h,_},t} Nil{}: xbs(d,j,g,k,l,m,o,b,t,h,h,f)
    case _ Con{IArrOp{_,q,Con{a,Con{i,_}}},r}: xbs(d,j,g,k,l,m,o,b,e,r,c,Bool.pick(U32,xd6(j,k,l,q,
      a),xnx(d,j,g,m,o,b,c,i,f),f))
    case _ Con{_,r}: xbs(d,j,g,k,l,m,o,b,e,r,c,f)
def xe4(n:Nat,+p:U32,+f:Nat,+b:RaVec<U32>,+h:RaVec<U32>,+i:U32,+c:U32,+d:Bool,+e:U32,+k:U32,
  +a:List<&2,IrBlock>)->XH:
  match n:
    case 0n: XH{0,0,0,0}
    case 1n+r:
      +g=xau(f,b,c,p,a,a,0)
      +j=Bool.pick(U32,Bool.and(d,U32.is_eq(g,2)),xa9(f,b,h,i,e,p,a,a,Nil{},False{},1),0)
      +l=Bool.pick(U32,U32.is_gt(g,100),U32.sub(g,101),0)
      Bool.pick(XH,U32.is_ne(j,0),XH{Bool.pick(U32,U32.is_ge(j,65536),1,4),p,k,U32.sub(U32.and(j,
        65535),1)},Bool.pick(XH,Bool.and(U32.is_gt(g,100),U32.is_ne(xbs(0,f,b,h,i,p,l,a,a,Nil{},
        Nil{},1),0)),XH{2,p,l,0},xe4(r,U32.add(p,1),f,b,h,i,c,d,e,k,a)))
def xbt(+b:Nat,+c:RaVec<U32>,+d:U32,e:List<&2,IrOp>)->Bool:
  match e:
    case Nil{}: False{}
    case Con{IArrOp{_,f,Con{a,_}},t}: Bool.or(xd6(b,c,d,f,a),xbt(b,c,d,t))
    case Con{_,t}: xbt(b,c,d,t)
def y1(+a:Bool,+v:U32,+b:U32,c:List<&2,IrOp>)->U32:
  match a c:
    case _ Nil{}: 0
    case False{} Con{IBin{d,e,l,r},t}: Bool.pick(U32,Bool.and(U32.is_eq(d,v),U32.is_eq(e,b)),U32.or(
      U32.shln(U32.add(l,1),16n),U32.add(r,1)),y1(False{},v,b,t))
    case True{} Con{ICmp{d,f,l,r},t}: Bool.pick(U32,Bool.and(U32.is_eq(d,v),U32.is_eq(f,b)),U32.or(
      U32.shln(U32.add(l,1),16n),U32.add(r,1)),y1(True{},v,b,t))
    case _ Con{_,t}: y1(a,v,b,t)
def xdj(+h:Nat,+b:RaVec<U32>,+k:U32,+a:List<&2,IrOp>,m:List<&2,IrOp>)->XH:
  match m:
    case Nil{}: XH{0,0,0,0}
    case Con{IBin{+d,1,+l,+r},t}:
      +v=fc(h,l,b)
      +e=y1(False{},r,8,a)
      +o=Bool.pick(U32,U32.is_ne(e,0),U32.sub(U32.shrn(e,16n),1),r)
      +i=Bool.pick(U32,U32.is_ne(e,0),fc(h,U32.sub(U32.and(e,65535),1),b),1)
      +f=y1(False{},o,0,a)
      +g=y1(False{},Bool.pick(U32,U32.is_ne(f,0),U32.sub(U32.shrn(f,16n),1),o),1,a)
      Bool.pick(XH,Bool.and(Bool.and(U32.is_ne(v,0),Bool.and(U32.is_ge(U32.sub(v,1),64),U32.is_le(
        U32.sub(v,1),65536))),Bool.and(Bool.or(U32.is_eq(o,k),Bool.and(U32.is_eq(Bool.pick(U32,
        U32.is_ne(f,0),fc(h,U32.sub(U32.and(f,65535),1),b),0),2),Bool.and(U32.is_ne(g,0),Bool.and(
        U32.is_eq(U32.sub(U32.shrn(g,16n),1),k),U32.is_eq(fc(h,U32.sub(U32.and(g,65535),1),b),
        2))))),Bool.and(U32.is_ne(i,0),U32.is_le(U32.sub(i,1),3)))),XH{6,d,U32.sub(v,1),U32.sub(i,
        1)},xdj(h,b,k,a,t))
    case Con{_,t}: xdj(h,b,k,a,t)
def xc2(b:Nat,+f:Nat,+c:RaVec<U32>,+g:U32,+a:List<&2,IrOp>,+v:U32,+d:U32)->U32:
  match b:
    case 0n: 0
    case 1n+p:
      +e=y1(False{},v,0,a)
      Bool.pick(U32,U32.is_eq(v,g),U32.add(d,1),low_if(U32,U32.is_ne(e,0),_=>Bool.pick(U32,
        U32.is_eq(fc(f,U32.sub(U32.and(e,65535),1),c),2),xc2(p,f,c,g,a,U32.sub(U32.shrn(e,16n),1),
        U32.add(d,1)),0),_=>0))
def xe5(+b:Bool,+q:Nat,+h:RaVec<U32>,+c:U32,+a:List<&2,IrOp>,+j:U32,+d:U32)->Bool:
  +k=y1(False{},d,8,a)
  +u=Bool.pick(U32,U32.is_ne(k,0),fc(q,U32.sub(U32.and(k,65535),1),h),1)
  +r=y1(True{},Bool.pick(U32,U32.is_ne(k,0),U32.sub(U32.shrn(k,16n),1),d),Bool.pick(U32,b,2,4),a)
  +g=fc(q,U32.sub(U32.and(r,65535),1),h)
  +e=U32.is_ne(k,0)
  +t=y1(False{},U32.sub(U32.shrn(r,16n),1),Bool.pick(U32,e,9,5),a)
  +m=fc(q,U32.sub(U32.and(t,65535),1),h)
  +p=U32.sub(m,1)
  Bool.and(Bool.and(U32.is_ne(u,0),Bool.and(U32.is_ne(r,0),Bool.and(U32.is_ne(g,0),Bool.and(
    U32.is_ne(t,0),U32.is_ne(m,0))))),Bool.and(U32.is_eq(U32.sub(U32.shrn(t,16n),1),j),Bool.and(
    Bool.pick(Bool,b,Bool.pick(Bool,e,U32.is_eq(U32.sub(g,1),U32.sub(U32.shrn(c,U32.to_nat(U32.sub(
    u,1))),1)),U32.is_eq(U32.sub(g,1),p)),U32.is_zero(U32.sub(g,1))),Bool.pick(Bool,e,U32.is_eq(p,
    U32.sub(u,1)),Bool.and(U32.is_gt(p,0),U32.is_zero(U32.and(c,p)))))))
def xgm(+f:Nat,+e:RaVec<U32>,+o:RaVec<U32>,+p:U32,+i:U32,+c:U32,+d:U32,+b:List<&2,IrOp>,q:List<&2,
  IrOp>,+r:Bool)->Bool:
  match q:
    case Nil{}: r
    case Con{IArrOp{_,s,Con{a,Con{+g,_}}},t}:
      +w=xc2(8n,f,e,i,b,g,0)
      +u=y1(False{},g,0,b)
      +v=y1(False{},g,1,b)
      +x=U32.sub(U32.shrn(u,16n),1)
      +y=U32.sub(U32.shrn(v,16n),1)
      +j=Bool.pick(U32,U32.is_ne(u,0),xc2(8n,f,e,i,b,x,0),0)
      +k=Bool.pick(U32,U32.is_ne(v,0),xc2(8n,f,e,i,b,y,0),0)
      xgm(f,e,o,p,i,c,d,b,t,Bool.and(r,Bool.or(Bool.not(xd6(f,o,p,s,a)),Bool.or(Bool.and(U32.is_ne(
        w,0),U32.is_lt(U32.sub(w,1),d)),Bool.or(Bool.and(Bool.and(U32.is_ne(j,0),U32.is_lt(U32.sub(
        j,1),d)),xe5(True{},f,e,c,b,x,U32.sub(U32.and(u,65535),1))),Bool.and(Bool.and(U32.is_ne(k,
        0),U32.is_lt(U32.sub(k,1),d)),xe5(False{},f,e,c,b,y,U32.sub(U32.and(v,65535),1))))))))
    case Con{_,t}: xgm(f,e,o,p,i,c,d,b,t,r)
def xny(b:XH,+g:Nat,+f:RaVec<U32>,+h:RaVec<U32>,+i:U32,+j:U32,+d:List<&2,IrOp>,a:Bool,e:XH)->XH:
  match b e:
    case _ XH{99,_,_,_}: XH{99,0,0,0}
    case XH{6,+k,+c,+s} _: Bool.pick(XH,xgm(g,f,h,i,k,c,U32.shln(1,U32.to_nat(s)),d,d,True{}),XH{6,
      j,c,s},XH{99,0,0,0})
    case _ _: Bool.pick(XH,a,XH{99,0,0,0},e)
def xe6(+g:Nat,+c:RaVec<U32>,+h:RaVec<U32>,+i:U32,+j:U32,d:List<&2,IrBlock>,e:XH)->XH:
  match d:
    case Nil{}: e
    case Con{IrBlock{_,+b,_},t}:
      +a=xbt(g,h,i,b)
      xe6(g,c,h,i,j,t,xny(Bool.pick(XH,a,xdj(g,c,j,b,b),XH{0,0,0,0}),g,c,h,i,j,b,a,e))
def xo0(r:XH)->XH:
  match r:
    case XH{6,p,c,s}: XH{6,p,c,s}
    case _: XH{0,0,0,0}
def xd7(+i:Nat,+c:RaVec<U32>,+d:U32,+h:U32,e:List<&2,IrBlock>,a:Bool)->Bool:
  match e:
    case Nil{}: a
    case Con{IrBlock{_,+j,TTailCall{f,g}},t}:
      +b=U32.is_eq(f,d)
      +k=y1(False{},xaz(g,U32.to_nat(h)),1,j)
      Bool.and(Bool.or(Bool.not(b),Bool.and(U32.is_ne(k,0),Bool.and(U32.is_eq(U32.sub(U32.shrn(k,
        16n),1),h),U32.is_eq(fc(i,U32.sub(U32.and(k,65535),1),c),2)))),xd7(i,c,d,h,t,Bool.or(a,b)))
    case Con{_,t}: xd7(i,c,d,h,t,a)
type XE is Data:
  XE{kind:U32,pb:U32,hpn:U32,sh:U32,cpre:U32,cmax:U32,cmin:U32}
def xar()->XE: XE{0,0,0,0,0,0,0}
def xab(+a:Nat,+v:U32,+m:RaVec<U32>)->RaVec<U32>: y2(a,v,U32.add(fc(a,v,m),1),m)
def xnz(+a:Nat,f:IrOp,m:RaVec<U32>)->RaVec<U32>:
  match f:
    case IConst{d,_}: xab(a,d,m)
    case IFlt{d,_}: xab(a,d,m)
    case ICopy{d,_}: xab(a,d,m)
    case IBin{d,_,_,_}: xab(a,d,m)
    case IUn{d,_,_}: xab(a,d,m)
    case ICmp{d,_,_,_}: xab(a,d,m)
    case ICallDirect{d,_,_}: xab(a,d,m)
    case ICallClosure{d,_,_}: xab(a,d,m)
    case IApply{d,_,_}: xab(a,d,m)
    case ICtor{d,_,_}: xab(a,d,m)
    case ITake{b,_}: opt_foldl(~U32,~Nat,~RaVec<U32>,~(c=>x=>e=>xab(c,x,e)),a,b,m)
    case ITag{d,_}: xab(a,d,m)
    case IKeep{d,_}: xab(a,d,m)
    case IReuse{d,_,_,_}: xab(a,d,m)
    case IStatic{d,_}: xab(a,d,m)
    case IArrOp{b,_,_}: opt_foldl(~U32,~Nat,~RaVec<U32>,~(c=>x=>e=>xab(c,x,e)),a,b,m)
    case IAlloca{d,_}: xab(a,d,m)
    case ILoad{d,_,_}: xab(a,d,m)
    case ILut{d,_,_,_}: xab(a,d,m)
    case _: m
def xgn(+c:Nat,a:List<&2,IrBlock>,m:RaVec<U32>)->RaVec<U32>:
  match a:
    case Nil{}: m
    case Con{IrBlock{_,b,_},t}: xgn(c,t,opt_foldl(~IrOp,~Nat,~RaVec<U32>,~(v=>o=>d=>xnz(v,o,d)),c,b,
      m))
def xiv(a:List<&2,IrBlock>,+b:U32)->Maybe<&2,IrBlock>:
  match a:
    case Nil{}: None{}
    case Con{IrBlock{+e,d,c},t}: Bool.pick(Maybe<&2,IrBlock>,U32.is_eq(e,b),Some{IrBlock{e,d,c}},
      xiv(t,b))
def xbu(+e:Nat,+c:RaVec<U32>,+b:U32,+a:U32,f:List<&2,IrOp>)->U32:
  match f:
    case Nil{}: 0
    case Con{ICmp{d,g,l,r},t}: Bool.pick(U32,Bool.and(U32.is_eq(d,b),Bool.and(U32.is_eq(g,a),
      U32.is_eq(fc(e,r,c),1))),U32.add(l,1),xbu(e,c,b,a,t))
    case Con{_,t}: xbu(e,c,b,a,t)
def xiw(+e:Nat,+a:RaVec<U32>,+b:U32,f:Maybe<&2,IrBlock>)->U32:
  match f:
    case Some{IrBlock{_,+d,TBr{+c,+g,+h}}}:
      +v=xbu(e,a,c,1,d)
      Bool.pick(U32,U32.is_eq(h,b),xbu(e,a,c,0,d),Bool.pick(U32,U32.is_eq(g,b),Bool.pick(U32,
        U32.is_ne(v,0),v,U32.add(c,1)),0))
    case _: 0
def xc3(+g:Nat,+b:RaVec<U32>,+a:Bool,+v:U32,+c:U32,h:List<&2,IrOp>)->Bool:
  match h:
    case Nil{}: False{}
    case Con{IBin{d,+e,+l,+r},t}: Bool.or(Bool.and(U32.is_eq(d,c),Bool.and(Bool.pick(Bool,a,Bool.or(
      U32.is_eq(e,1),U32.is_eq(e,15)),U32.is_zero(e)),Bool.or(Bool.and(U32.is_eq(l,v),U32.is_eq(fc(
      g,r,b),2)),Bool.and(Bool.not(a),Bool.and(U32.is_eq(r,v),U32.is_eq(fc(g,l,b),2)))))),xc3(g,b,a,
      v,c,t))
    case Con{_,t}: xc3(g,b,a,v,c,t)
def xaq(+c:Nat,+a:RaVec<U32>,+v:U32,e:List<&2,IrOp>)->U32:
  match e:
    case Nil{}: 0
    case Con{IConst{d,+b},t}: Bool.pick(U32,Bool.and(U32.is_eq(d,v),U32.is_le(b,4096)),U32.add(b,1),
      xaq(c,a,v,t))
    case Con{ICopy{d,s},t}:
      +f=fc(c,s,a)
      Bool.pick(U32,Bool.and(U32.is_eq(d,v),Bool.and(U32.is_ge(f,1),U32.is_le(f,4097))),f,xaq(c,a,v,
        t))
    case Con{_,t}: xaq(c,a,v,t)
def xhf(+d:Nat,+a:RaVec<U32>,+r:U32,b:List<&2,IrBlock>)->U32&List<&2,IrOp>:
  match b:
    case Nil{}: (0,Nil{})
    case Con{IrBlock{_,+c,_},t}:
      +e=xaq(d,a,r,c)
      Bool.pick(U32&List<&2,IrOp>,U32.is_ge(e,2),(U32.sub(e,1),c),xhf(d,a,r,t))
def xck(+c:Nat,+b:RaVec<U32>,+r:U32,+a:List<&2,IrOp>,e:List<&2,IrOp>)->Bool:
  match e:
    case Nil{}: False{}
    case Con{ICopy{d,s},t}: Bool.or(Bool.and(U32.is_eq(d,r),xc3(c,b,True{},r,s,a)),xck(c,b,r,a,t))
    case Con{_,t}: xck(c,b,r,a,t)
def xet(+i:Nat,+e:RaVec<U32>,+d:RaVec<U32>,+l:U32,+h:U32,+a:List<&2,IrOp>,+b:List<&2,IrOp>,
  m:List<&2,IrOp>,+f:RaVec<U32>)->RaVec<U32>:
  match m:
    case Nil{}: f
    case Con{ICopy{+j,s},t}:
      +c=Bool.pick(U32,Bool.and(U32.is_ge(j,l),Bool.and(U32.is_eq(fc(i,j,d),2),xc3(i,e,False{},j,s,
        b))),xaq(i,e,j,a),0)
      +g=Bool.pick(U32,U32.is_ne(c,0),U32.sub(U32.add(U32.sub(c,1),h),1),0)
      xet(i,e,d,l,h,a,b,t,Bool.pick(RaVec<U32>,Bool.and(U32.is_ne(c,0),U32.is_le(g,65535)),y2(i,j,
        U32.or(U32.shln(g,16n),c),f),f))
    case Con{_,t}: xet(i,e,d,l,h,a,b,t,f)
def xd8(+g:Nat,+d:RaVec<U32>,+b:RaVec<U32>,+k:U32,+a:List<&2,IrBlock>,h:List<&2,IrBlock>,
  +e:RaVec<U32>)->RaVec<U32>:
  match h:
    case Nil{}: e
    case Con{IrBlock{+l,+c,TJmp{+m}},t}:
      +p=xiw(g,d,l,xiv(a,m))
      +r=U32.sub(p,1)
      xd8(g,d,b,k,a,t,low_if(RaVec<U32>,Bool.and(U32.is_ne(p,0),Bool.and(U32.is_ge(r,k),Bool.and(
        U32.is_eq(fc(g,r,b),2),xck(g,d,r,c,c)))),_=>ra_un_pair(U32,List<&2,IrOp>,RaVec<U32>,xhf(g,d,
        r,a),+j=>f=>Bool.pick(RaVec<U32>,U32.is_ne(j,0),xet(g,d,b,k,j,f,c,c,e),e)),_=>e))
    case Con{_,t}: xd8(g,d,b,k,a,t,e)
def xbg(+v:U32,a:List<&2,IrBlock>,e:List<&2,IrOp>)->Maybe<&2,IrOp>:
  match a e:
    case Nil{} Nil{}: None{}
    case Con{IrBlock{_,b,_},t} Nil{}: xbg(v,t,b)
    case _ Con{ICopy{+d,s},c}: Bool.pick(Maybe<&2,IrOp>,U32.is_eq(d,v),Some{ICopy{d,s}},xbg(v,a,c))
    case _ Con{IBin{+d,f,l,r},c}: Bool.pick(Maybe<&2,IrOp>,U32.is_eq(d,v),Some{IBin{d,f,l,r}},xbg(v,
      a,c))
    case _ Con{_,c}: xbg(v,a,c)
def xn0(a:XE,b:XE)->XE:
  match a b:
    case XE{1,_,_,_,_,+c,+d} XE{1,_,_,_,_,+e,+f}: Bool.pick(XE,U32.is_le(U32.add(c,e),65535),XE{1,0,
      0,0,0,U32.add(c,e),U32.add(d,f)},xar())
    case XE{2,j,i,k,g,+c,+d} XE{1,_,_,_,_,+e,+f}: Bool.pick(XE,U32.is_le(U32.add(c,e),65535),XE{2,j,
      i,k,g,U32.add(c,e),U32.add(d,f)},xar())
    case XE{1,_,_,_,_,+e,+f} XE{2,j,i,k,g,+c,+d}: Bool.pick(XE,U32.is_le(U32.add(c,e),65535),XE{2,j,
      i,k,g,U32.add(c,e),U32.add(d,f)},xar())
    case XE{2,+j,+i,+k,+g,+c,_} XE{2,+p2,+h2,+s2,+r2,+e,_}:
      +ok1=Bool.and(U32.is_zero(h2),Bool.and(U32.is_zero(s2),Bool.and(U32.is_zero(r2),U32.is_lt(p2,
        256))))
      +ok2=Bool.and(U32.is_zero(i),Bool.and(U32.is_zero(k),Bool.and(U32.is_zero(g),U32.is_lt(j,
        256))))
      +sum=U32.add(c,e)
      Bool.pick(XE,Bool.and(ok1,U32.is_le(sum,65535)),XE{4,j,i,k,g,sum,p2},Bool.pick(XE,Bool.and(
        ok2,U32.is_le(sum,65535)),XE{4,p2,h2,s2,r2,sum,j},xar()))
    case XE{4,j,i,k,g,+c,p2} XE{1,_,_,_,_,+e,_}: Bool.pick(XE,U32.is_le(U32.add(c,e),65535),
      XE{4,j,i,k,g,U32.add(c,e),p2},xar())
    case XE{1,_,_,_,_,+e,_} XE{4,j,i,k,g,+c,p2}: Bool.pick(XE,U32.is_le(U32.add(c,e),65535),
      XE{4,j,i,k,g,U32.add(c,e),p2},xar())
    case _ _: xar()
def xn1(a:XE,b:XE)->XE:
  XE{+i,+k,+h,+l,+e,+f,+d}=a
  XE{+m,_,_,_,_,+c,+j}=b
  +g=Bool.and(U32.is_eq(m,1),U32.is_eq(c,j))
  Bool.pick(XE,Bool.and(U32.is_eq(i,1),Bool.and(g,U32.is_ge(d,c))),XE{1,0,0,0,0,U32.sub(f,c),
    U32.sub(d,c)},Bool.pick(XE,Bool.and(U32.is_eq(i,2),Bool.and(g,U32.is_ge(d,c))),XE{2,k,h,l,e,
    U32.sub(f,c),U32.sub(d,c)},Bool.pick(XE,Bool.and(U32.is_eq(i,2),Bool.and(g,Bool.and(U32.is_eq(c,
    1),Bool.and(U32.is_eq(h,1),Bool.and(U32.is_zero(l),Bool.and(U32.is_zero(e),U32.is_zero(f))))))),
    XE{2,k,2,0,0,0,0},xar())))
def xn2(a:XE,+s:U32)->XE:
  match a:
    case XE{1,_,_,_,_,+b,+d}: Bool.pick(XE,Bool.and(U32.is_le(s,12),U32.is_le(U32.shln(b,U32.to_nat(
      s)),65535)),XE{1,0,0,0,0,U32.shln(b,U32.to_nat(s)),U32.shln(d,U32.to_nat(s))},xar())
    case XE{2,h,e,+i,+c,+b,_}: Bool.pick(XE,Bool.and(U32.is_zero(i),Bool.and(U32.is_le(s,12),
      U32.is_le(U32.add(c,b),15))),XE{2,h,e,s,U32.add(c,b),0,0},xar())
    case _: xar()
def xmk(+f:Nat,+b:RaVec<U32>,+c:U32,+d:Bool,+a:List<&2,IrBlock>,+v:U32)->XE:
  +e=xau(f,b,c,v,a,a,0)
  Bool.pick(XE,U32.is_eq(e,1),XE{2,v,0,0,0,0,0},Bool.pick(XE,Bool.and(d,U32.is_eq(e,2)),XE{2,v,1,0,
    0,0,0},xar()))
def xeo(i:Nat,u:Maybe<&2,IrOp>,+g:Nat,+c:RaVec<U32>,+b:RaVec<U32>,+d:RaVec<U32>,+e:U32,+h:U32,
  +f:Bool,+a:List<&2,IrBlock>,+v:U32)->XE:
  match i u:
    case 0n _: xar()
    case 1n+p Some{ICopy{_,s}}: xeo(p,None{},g,c,b,d,e,h,f,a,s)
    case 1n+p Some{IBin{_,0,l,r}}:
      +j=p
      xn0(xeo(j,None{},g,c,b,d,e,h,f,a,l),xeo(j,None{},g,c,b,d,e,h,f,a,r))
    case 1n+p Some{IBin{_,1,l,r}}:
      +j=p
      xn1(xeo(j,None{},g,c,b,d,e,h,f,a,l),xeo(j,None{},g,c,b,d,e,h,f,a,r))
    case 1n+p Some{IBin{_,8,l,r}}:
      +m=fc(g,r,c)
      Bool.pick(XE,Bool.and(U32.is_ge(m,2),U32.is_le(m,13)),xn2(xeo(p,None{},g,c,b,d,e,h,f,a,l),
        U32.sub(m,1)),xar())
    case 1n+p Some{IBin{_,5,l,r}}:
      +o=fc(g,r,c)
      +q=fc(g,l,c)
      Bool.pick(XE,Bool.and(U32.is_ge(o,1),U32.is_le(o,65536)),XE{1,0,0,0,0,U32.sub(o,1),0},
        Bool.pick(XE,Bool.and(U32.is_ge(q,1),U32.is_le(q,65536)),XE{1,0,0,0,0,U32.sub(q,1),0},
        xar()))
    case 1n+p Some{_}: xar()
    case 1n+p None{}:
      +k=fc(g,v,c)
      +t=fc(g,v,d)
      low_if(XE,Bool.and(U32.is_ge(k,1),U32.is_le(k,65536)),_=>XE{1,0,0,0,0,U32.sub(k,1),U32.sub(k,
        1)},_=>low_if(XE,U32.is_ne(t,0),_=>XE{1,0,0,0,0,U32.shrn(t,16n),U32.sub(U32.and(t,65535),
        1)},_=>low_if(XE,U32.is_lt(v,h),_=>xmk(g,c,e,f,a,v),_=>low_if(XE,U32.is_eq(fc(g,v,b),1),_=>
        xeo(p,xbg(v,a,Nil{}),g,c,b,d,e,h,f,a,v),_=>xar()))))
def xlq(a:XE,b:XE)->XE:
  match a b:
    case XE{3,_,_,_,_,_,_} l: l
    case XE{0,_,_,_,_,_,_} _: xar()
    case _ XE{0,_,_,_,_,_,_}: xar()
    case XE{1,_,_,_,_,+c,_} XE{1,_,_,_,_,+d,_}: XE{1,0,0,0,0,U32.max(c,d),0}
    case XE{2,+e,+h,+f,+g,+c,_} XE{2,i,+m,+j,+k,+d,_}: Bool.pick(XE,Bool.and(U32.is_eq(e,i),
      U32.is_eq(f,j)),XE{2,e,U32.max(h,m),f,U32.max(g,k),U32.max(c,d),0},xar())
    case XE{2,e,h,f,g,+c,_} XE{1,_,_,_,_,+d,_}: XE{2,e,h,f,g,U32.max(c,d),0}
    case XE{1,_,_,_,_,+d,_} XE{2,e,h,f,g,+c,_}: XE{2,e,h,f,g,U32.max(c,d),0}
    case XE{4,+e,+h,+f,+g,+c,+p2} XE{4,i,+m,+j,+k,+d,q2}: Bool.pick(XE,Bool.and(U32.is_eq(e,i),
      Bool.and(U32.is_eq(f,j),U32.is_eq(p2,q2))),XE{4,e,U32.max(h,m),f,U32.max(g,k),U32.max(c,d),
      p2},xar())
    case XE{4,e,h,f,g,+c,p2} XE{1,_,_,_,_,+d,_}: XE{4,e,h,f,g,U32.max(c,d),p2}
    case XE{1,_,_,_,_,+d,_} XE{4,e,h,f,g,+c,p2}: XE{4,e,h,f,g,U32.max(c,d),p2}
    case _ _: xar()
def xc4(+k:Nat,+f:RaVec<U32>,+o:RaVec<U32>,+c:RaVec<U32>,+g:RaVec<U32>,+p:U32,+h:U32,+q:U32,+j:Bool,
  +b:List<&2,IrBlock>,d:List<&2,IrBlock>,r:List<&2,IrOp>,+e:XE)->XE:
  match d r:
    case Nil{} Nil{}: e
    case Con{IrBlock{_,l,_},t} Nil{}: xc4(k,f,o,c,g,p,h,q,j,b,t,l,e)
    case _ Con{IArrOp{_,s,Con{a,Con{i,_}}},u}: xc4(k,f,o,c,g,p,h,q,j,b,d,u,Bool.pick(XE,xd6(k,o,p,s,
      a),xlq(e,xeo(10n,None{},k,f,c,g,h,q,j,b,i)),e))
    case _ Con{_,u}: xc4(k,f,o,c,g,p,h,q,j,b,d,u,e)
def xn3(+f:U32,c:XE)->XH:
  match c:
    case XE{1,_,_,_,_,d,_}: XH{5,d,0,0}
    case XE{2,g,e,h,a,d,_}:
      +b=U32.or(g,U32.or(U32.shln(e,8n),U32.or(U32.shln(h,16n),U32.shln(a,24n))))
      XH{7,b,f,d}
    case XE{4,g,e,h,a,d,p2}:
      +b=U32.or(g,U32.or(U32.shln(e,8n),U32.or(U32.shln(h,16n),U32.shln(a,24n))))
      XH{8,b,f,U32.or(p2,U32.shln(d,8n))}
    case _: XH{0,0,0,0}
def xn4(+c:Nat,+b:RaVec<U32>,+d:U32,e:Maybe<&2,IrOp>)->Bool:
  match e:
    case Some{IBin{_,+a,l,r}}: Bool.and(Bool.or(U32.is_eq(a,1),U32.is_eq(a,15)),Bool.and(U32.is_eq(
      l,d),U32.is_eq(fc(c,r,b),2)))
    case _: False{}
def xfj(+j:Nat,+e:RaVec<U32>,+b:RaVec<U32>,+f:U32,+a:List<&2,IrBlock>,g:List<&2,IrBlock>,c:Bool)->
  Bool:
  match g:
    case Nil{}: c
    case Con{IrBlock{_,_,TTailCall{h,i}},t}:
      +d=U32.is_eq(h,f)
      +q=xaz(i,0n)
      Bool.and(Bool.or(Bool.not(d),Bool.and(U32.is_eq(fc(j,q,b),1),xn4(j,e,0,xbg(q,a,Nil{})))),
        xfj(j,e,b,f,a,t,Bool.or(c,d)))
    case Con{_,t}: xfj(j,e,b,f,a,t,c)
def xn5(+e:Nat,+a:RaVec<U32>,b:List<&2,IrBlock>)->U32:
  match b:
    case Con{IrBlock{0,+d,TBr{+c,+g,+f}},_}: Bool.pick(U32,U32.is_zero(c),U32.add(f,1),Bool.pick(
      U32,U32.is_eq(xbu(e,a,c,0,d),1),U32.add(g,1),Bool.pick(U32,U32.is_eq(xbu(e,a,c,1,d),1),
      U32.add(f,1),0)))
    case _: 0
def xlr(+q:U32,+h:Nat,+c:RaVec<U32>,+r:RaVec<U32>,+i:U32,+s:U32,+d:Bool,+k:U32,+t:U32,+a:List<&2,
  IrBlock>)->XH:
  +b=xgn(h,a,RVEmpty{})
  +j=xn5(h,c,a)
  xn3(Bool.pick(U32,d,t,0),xc4(h,c,r,b,xd8(h,c,b,s,a,a,RVEmpty{}),q,i,s,Bool.and(Bool.or(d,Bool.and(
    Bool.not(d),Bool.and(U32.is_ne(j,0),xfj(h,c,b,i,a,a,False{})))),xrb(Bool,xiv(a,Bool.pick(U32,d,
    k,U32.sub(j,1))),_=>False{},_=>m=>_=>Bool.not(xbt(h,r,q,m)))),a,a,Nil{},XE{3,0,0,0,0,0,0}))
def xo1(f:XH,+g:U32,+h:Nat,+b:RaVec<U32>,+i:RaVec<U32>,+c:U32,+j:U32,+d:Bool,+e:U32,+k:U32,
  +a:List<&2,IrBlock>)->XH:
  match f:
    case XH{0,_,_,_}: low_if(XH,U32.is_le(b5k_list_len(IrBlock,a),160),_=>xlr(g,h,b,i,c,j,d,e,k,a),
      _=>XH{0,0,0,0})
    case l: l
def xn6(+f:U32,+d:Nat,+b:RaVec<U32>,+g:RaVec<U32>,+c:U32,+m:U32,+i:Bool,+j:U32,+q:U32,+a:List<&2,
  IrBlock>)->XH:
  +h=xbs(1,d,b,g,f,m,0,a,a,Nil{},Nil{},0)
  +p=Bool.and(Bool.and(U32.is_ne(h,0),U32.is_lt(h,4294967294)),Bool.and(U32.is_eq(xau(d,b,c,U32.sub(
    U32.shrn(h,16n),1),a,a,0),1),U32.is_eq(xau(d,b,c,U32.sub(U32.and(h,65535),1),a,a,0),1)))
  +k=Bool.pick(U32,p,0,xbs(2,d,b,g,f,0,0,a,a,Nil{},Nil{},0))
  Bool.pick(XH,p,XH{3,U32.sub(U32.shrn(h,16n),1),U32.sub(U32.and(h,65535),1),0},Bool.pick(XH,
    Bool.and(U32.is_ne(k,0),U32.is_lt(k,4294967294)),XH{5,U32.sub(k,1),0,0},xo1(Bool.pick(XH,xd7(d,
    b,c,0,a,False{}),xo0(xe6(d,b,g,f,0,a,XH{0,0,0,0})),XH{0,0,0,0}),f,d,b,g,c,m,i,j,q,a)))
def xqm(f:XH,+g:U32,+h:Nat,+b:RaVec<U32>,+i:RaVec<U32>,+c:U32,+j:U32,+d:Bool,+e:U32,+k:U32,
  +a:List<&2,IrBlock>)->XH:
  match f:
    case XH{0,_,_,_}: xn6(g,h,b,i,c,j,d,e,k,a)
    case _: f
def xbv(+f:U32,+g:Nat,+b:RaVec<U32>,+h:RaVec<U32>,+c:U32,+i:U32,+d:Bool,+e:U32,+j:U32,+a:List<&2,
  IrBlock>)->XH:
  match f:
    case 0: XH{0,0,0,0}
    case _: xqm(xe4(U32.to_nat(i),0,g,b,h,f,c,d,e,j,a),f,g,b,h,c,i,d,e,j,a)
def xbn(+d:U32,+a:U32,+b:Bool,+c:List<&2,X64Inst>)->List<&2,X64Inst>: em(XJcc{7,a},Bool.pick(
  List<&2,X64Inst>,U32.is_lt(d,16),Bool.pick(List<&2,X64Inst>,b,em(XCmpRR{0,1},em(XAluRI{0,1,1},
  em(XMovRR{1,d},c))),em(XCmpRR{0,d},c)),em(XCmpRR{0,1},vx(b,XAluRI{0,1,1},em(XLoad{1,5,d},c)))))
def xeu(+c:XB,+h:U32,m:XH,+b:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  match m:
    case XH{+k,+f,+i,+e}:
      match k:
        case 2: xbn(h,b,False{},em(XMovRI32{0,i},xbn(h,b,False{},gp(c,0,f,d))))
        case 3: xbn(h,b,False{},em(XAluRR{0,0,1},gp(c,1,i,gp(c,0,f,d))))
        case 5: xbn(h,b,False{},em(XMovRI32{0,f},d))
        case 6: xbn(h,b,False{},em(XMovRI32{0,U32.sub(i,1)},em(XJcc{7,b},em(XCmpRI{0,i},
          vx(U32.is_ne(e,0),XShift{8,0,e,False{}},gp(c,0,f,d))))))
        case 7:
          +l=U32.and(U32.shrn(f,16n),15)
          xbn(h,b,False{},vx(U32.is_ne(e,0),XAluRI{0,0,e},vx(U32.is_ne(l,0),XShift{8,0,l,False{}},
            vx(U32.is_ne(U32.and(U32.shrn(f,24n),15),0),XAluRI{0,0,U32.and(U32.shrn(f,24n),15)},
            vh(U32.is_ge(U32.and(U32.shrn(f,8n),255),1),vh(U32.is_eq(U32.and(U32.shrn(f,8n),255),2),
            gp(c,0,U32.and(f,255),d),a=>em(XJcc{4,b},em(XTestRR{0,0},a))),a=>em(XAluRI{1,0,1},
            em(XAluRR{0,0,1},em(XJcc{4,b},em(XTestRR{1,1},gp(c,1,i,a))))))))))
        case 8:
          +l=U32.and(U32.shrn(f,16n),15)
          +p2=U32.and(e,255)
          +po=U32.shrn(e,8n)
          xbn(h,b,False{},em(XAluRR{0,0,1},gp(c,1,p2,vx(U32.is_ne(po,0),XAluRI{0,0,po},
            vx(U32.is_ne(l,0),XShift{8,0,l,False{}},vx(U32.is_ne(U32.and(U32.shrn(f,24n),15),0),
            XAluRI{0,0,U32.and(U32.shrn(f,24n),15)},vh(U32.is_ge(U32.and(U32.shrn(f,8n),255),1),
            vh(U32.is_eq(U32.and(U32.shrn(f,8n),255),2),gp(c,0,U32.and(f,255),d),a=>em(XJcc{4,b},
            em(XTestRR{0,0},a))),a=>em(XAluRI{1,0,1},em(XAluRR{0,0,1},em(XJcc{4,b},em(XTestRR{1,1},
            gp(c,1,i,a))))))))))))
        case 0: d
        case _: xbn(h,b,U32.is_eq(k,4),vx(U32.is_ne(e,0),XAluRI{0,0,e},em(XAluRR{0,0,1},gp(c,1,i,
          gp(c,0,f,d)))))
def xji(t:Bool,+b:U32,+a:U32,d:Bool,e:Bool,f:Bool,g:XB)->XB:
  XB{u,v,w,x,y,z,md,fr,ce,ho,XI{il,hu,sc,nu,ao,XL{h0,d0,m0,s0},XL{h1,d1,m1,s1},XL{h2,d2,m2,s2},h,_,
    _,cv,cm,r2,XG{i,j,k,l,+c,m,o,p,hl},q}}=g
  +s=Bool.pick(U32,U32.is_ne(c,0),b,0)
  r=Bool.pick(U32,e,65535,Bool.pick(U32,U32.is_ne(a,0),a,m1))
  XB{u,v,w,x,y,z,md,fr,ce,ho,XI{il,hu,sc,nu,ao,XL{h0,d0,Bool.pick(U32,d,65535,m0),s0},XL{h1,d1,r,
    s1},XL{h2,d2,Bool.pick(U32,f,65535,m2),s2},h,t,b,cv,cm,r2,XG{i,j,k,l,c,U32.add(m,s),U32.add(o,
    s),p,hl},q}}
def xfk(a:XH)->Bool:
  XH{k,_,_,_}=a
  U32.is_ne(k,0)
def xjj(d:XB,g:XA)->XA:
  match d g:
    case XB{_,_,_,_,_,_,_,_,h,_,XI{True{},_,_,_,_,_,_,_,_,_,_,_,_,X0{e,_,_,_,_,_,_},_,_}} XA{b,f,
      c}: XA{vh(U32.is_ne(U32.and(e,8),0),b,a=>em(XRet{},xad(False{},b5k_list_rev(U32,h),em(XLabel{
      2147614717},a)))),f,c}
    case _ _: g
# General Counted Array<F32> Map & 2D Stencil Auto-Vectorizer (8-wide AVX1)
type Xo is Data:
  Xo{ap:U32,bp:U32,off:U32,dv:U32}
type Xr is Data:
  Xr{d:U32,bop:U32,l:U32,lc:U32,r:U32,rc:U32}
type XP is Data:
  XP{ok:Bool,fid:U32,name:String,ar:U32,nregs:U32,hdr_id:U32,rem_v:U32,idx_p:U32,lds:List<&2,Xo>,
    out_pb:U32,out_off:U32,out_val:U32,invs:List<&2,U32>,fops:List<&2,IrOp>,iops:List<&2,Xr>}
type XR is Data:
  XR{ok:Bool,aff:RaVec<U32>,amap:RaVec<U32>,alast:RaVec<U32>,lds:List<&2,Xo>,nld:U32,out_p:U32,
    out_bp:U32,out_off:U32,out_v:U32,nf:U32,fops:List<&2,IrOp>,inv_v:RaVec<Bool>,iops:List<&2,Xr>}
def xcl()->XP: XP{False{},0,"",0,0,0,0,0,Nil{},0,0,0,Nil{},Nil{},Nil{}}
def xls(+b:U32,+a:U32)->U32: U32.add(1,U32.or(U32.shln(b,8n),U32.and(U32.add(a,16),31)))
def xo2(+b:Nat,+c:U32,+a:RaVec<U32>,+v:U32)->U32: Bool.pick(U32,U32.is_eq(v,c),xls(0,0),fc(b,v,a))
def pf(+b:Nat,+c:U32,+a:RaVec<U32>,+v:U32)->U32:
  +m=fc(b,v,a)
  Bool.pick(U32,U32.is_ne(m,0),U32.sub(m,1),Bool.pick(U32,Bool.and(U32.is_gt(v,0),U32.is_lt(v,c)),v,
    0))
def xce(+b:Nat,+a:RaVec<U32>,+c:U32,e:List<&2,IrOp>)->U32&U32:
  match e:
    case Nil{}: (0,0)
    case Con{IBin{+d,0,+l,+r},t}:
      +f=Bool.and(U32.is_gt(l,0),Bool.and(U32.is_lt(l,c),U32.is_eq(fc(b,r,a),2)))
      Bool.pick(U32&U32,Bool.or(f,Bool.and(U32.is_gt(r,0),Bool.and(U32.is_lt(r,c),U32.is_eq(fc(b,l,
        a),2)))),(Bool.pick(U32,f,l,r),d),xce(b,a,c,t))
    case Con{_,t}: xce(b,a,c,t)
def xfl(+e:Nat,+b:U32,+f:U32,+c:U32,+d:RaVec<U32>,+a:RaVec<U32>,+v:U32)->Bool: Bool.or(U32.is_zero(
  v),Bool.or(U32.is_eq(v,b),Bool.or(U32.is_eq(v,f),Bool.or(U32.is_eq(v,c),Bool.or(U32.is_ne(fc(e,v,
  d),0),U32.is_ne(fc(e,v,a),0))))))
def xhv(+e:Nat,+f:RaVec<U32>,+h:U32,+d:RaVec<Bool>,+a:Bool,+b:U32,+i:U32,+c:RaVec<Bool>,+v:U32)->
  Bool:
  +g=fc(e,v,f)
  Bool.and(Bool.and(U32.is_ne(v,i),U32.is_ne(v,b)),Bool.or(xbk(e,v,c),Bool.pick(Bool,a,Bool.and(
    Bool.or(U32.is_zero(g),U32.is_gt(g,2147483647)),Bool.not(xbk(e,v,d))),Bool.and(U32.is_gt(v,0),
    U32.is_lt(v,h)))))
def xlt(+f:Nat,+d:RaVec<U32>,+h:U32,+e:RaVec<Bool>,+a:Bool,+b:U32,+i:U32,+c:RaVec<Bool>,+v:U32)->
  Bool:
  +g=fc(f,v,d)
  Bool.or(Bool.and(U32.is_ge(g,1),U32.is_le(g,2147483647)),xhv(f,d,h,e,a,b,i,c,v))
def xhg(+q:Nat,+u:RaVec<U32>,+ar:U32,+p:RaVec<Bool>,+g:Bool,+f:U32,+m:U32,+z:U32,+x:U32,bc:List<&2,
  IrOp>,st:XR)->XR:
  match bc st:
    case Nil{} _: st
    case _ XR{False{},_,_,_,_,_,_,_,_,_,_,_,_,_}: XR{False{},RVEmpty{},RVEmpty{},RVEmpty{},Nil{},0,
      0,0,0,0,0,Nil{},RVEmpty{},Nil{}}
    case Con{IConst{_,_},t} _: xhg(q,u,ar,p,g,f,m,z,x,t,st)
    case Con{IBin{+d,+v,+l,+r},t} XR{_,+i,+h,+c,y,w,op,a0,a2,ov,+nf,+j,+e,+k}:
      +ad=Bool.and(U32.is_eq(l,f),Bool.and(Bool.or(U32.is_eq(v,1),U32.is_eq(v,15)),Bool.and(
        U32.is_eq(d,m),U32.is_eq(fc(q,r,u),2))))
      +ae=Bool.and(U32.is_zero(v),U32.is_eq(d,x))
      +al=xo2(q,z,i,l)
      +a7=xo2(q,z,i,r)
      +cl=fc(q,l,u)
      +cr=fc(q,r,u)
      +ah=xhv(q,u,ar,p,g,f,z,e,l)
      +aj=xhv(q,u,ar,p,g,f,z,e,r)
      +at=Bool.and(U32.is_ne(al,0),Bool.and(U32.is_ge(cr,1),U32.is_le(cr,16)))
      +pa=Bool.pick(U32,U32.is_zero(v),Bool.pick(U32,Bool.and(U32.is_eq(l,z),aj),xls(U32.add(r,1),
        0),Bool.pick(U32,Bool.and(U32.is_eq(r,z),ah),xls(U32.add(l,1),0),Bool.pick(U32,at,
        xls(U32.shrn(U32.sub(al,1),8n),U32.add(U32.sub(U32.and(U32.sub(al,1),31),16),U32.sub(cr,
        1))),Bool.pick(U32,Bool.and(U32.is_ne(a7,0),Bool.and(U32.is_ge(cl,1),U32.is_le(cl,16))),
        xls(U32.shrn(U32.sub(a7,1),8n),U32.add(U32.sub(U32.and(U32.sub(a7,1),31),16),U32.sub(cl,
        1))),0)))),0)
      +a8=Bool.pick(U32,U32.is_ne(pa,0),pa,Bool.pick(U32,Bool.and(U32.is_eq(v,1),at),xls(U32.shrn(
        U32.sub(al,1),8n),U32.sub(U32.sub(U32.and(U32.sub(al,1),31),16),U32.sub(cr,1))),0))
      +a9=Bool.and(U32.is_zero(a8),Bool.and(Bool.or(U32.is_zero(v),U32.is_eq(v,1)),Bool.and(
        U32.is_ne(al,0),Bool.and(U32.is_ne(U32.shrn(U32.sub(al,1),8n),0),aj))))
      +aa=Bool.or(a9,Bool.and(U32.is_zero(a8),Bool.and(U32.is_zero(v),Bool.and(U32.is_ne(a7,0),
        Bool.and(U32.is_ne(U32.shrn(U32.sub(a7,1),8n),0),ah)))))
      +au=Bool.pick(U32,a9,al,a7)
      +af=Bool.pick(U32,aa,xls(U32.add(d,1),U32.sub(U32.and(U32.sub(au,1),31),16)),a8)
      +a3=Bool.and(Bool.not(Bool.or(ad,Bool.or(ae,U32.is_ne(af,0)))),Bool.and(Bool.or(U32.is_le(v,
        2),U32.is_eq(v,8)),Bool.and(U32.is_zero(al),Bool.and(U32.is_zero(a7),Bool.and(xlt(q,u,ar,p,
        g,f,z,e,l),xlt(q,u,ar,p,g,f,z,e,r))))))
      +b1=Bool.and(Bool.and(U32.is_ge(v,10),U32.is_le(v,13)),Bool.and(Bool.not(xfl(q,m,z,x,i,c,l)),
        Bool.not(xfl(q,m,z,x,i,c,r))))
      xhg(q,u,ar,p,g,f,m,z,x,t,XR{Bool.or(ad,Bool.or(ae,Bool.or(U32.is_ne(af,0),Bool.or(a3,b1)))),
        Bool.pick(RaVec<U32>,U32.is_ne(af,0),y2(q,d,af,i),i),h,c,y,w,op,a0,a2,ov,Bool.pick(U32,b1,
        U32.add(nf,1),nf),Bool.pick(List<&2,IrOp>,b1,Con{IBin{d,v,l,r},j},j),Bool.pick(RaVec<Bool>,
        Bool.or(aa,a3),xbc(q,d,e),e),Bool.pick(List<&2,Xr>,Bool.or(aa,a3),Con{Bool.pick(Xr,aa,Xr{d,
        v,U32.sub(U32.shrn(U32.sub(au,1),8n),1),0,Bool.pick(U32,a9,r,l),0},Xr{d,v,l,cl,r,cr}),k},
        k)})
    case Con{IArrOp{Con{+a1,Con{+x0,Nil{}}},72,Con{+a,Con{+iv,Nil{}}}},t} XR{_,+i,+h,+c,y,+w,op,a0,
      a2,ov,nf,j,e,k}:
      +ap=pf(q,ar,h,a)
      +av=xo2(q,z,i,iv)
      xhg(q,u,ar,p,g,f,m,z,x,t,XR{Bool.and(U32.is_ne(ap,0),Bool.and(U32.is_ne(av,0),U32.is_lt(w,
        6))),i,y2(q,a1,U32.add(ap,1),h),y2(q,ap,a1,c),Con{Xo{ap,U32.shrn(U32.sub(av,1),8n),U32.sub(
        U32.and(U32.sub(av,1),31),16),x0},y},U32.add(w,1),op,a0,a2,ov,nf,j,e,k})
    case Con{IArrOp{Con{+x0,Nil{}},78,Con{+a,Con{+iv,Nil{}}}},t} XR{_,+i,+h,+c,y,+w,op,a0,a2,ov,nf,
      j,e,k}:
      +ap=pf(q,ar,h,a)
      +av=xo2(q,z,i,iv)
      xhg(q,u,ar,p,g,f,m,z,x,t,XR{Bool.and(U32.is_ne(ap,0),Bool.and(U32.is_ne(av,0),U32.is_lt(w,
        6))),i,h,Bool.pick(RaVec<U32>,U32.is_zero(fc(q,ap,c)),y2(q,ap,ap,c),c),Con{Xo{ap,U32.shrn(
        U32.sub(av,1),8n),U32.sub(U32.and(U32.sub(av,1),31),16),x0},y},U32.add(w,1),op,a0,a2,ov,nf,
        j,e,k})
    case Con{IArrOp{Con{+o1,Nil{}},+ba,Con{+o,Con{+iv,Con{+nv,Nil{}}}}},t} XR{_,+i,+h,+c,y,w,+bf,_,
      _,_,nf,j,e,k}:
      +op=pf(q,ar,h,o)
      +av=xo2(q,z,i,iv)
      xhg(q,u,ar,p,g,f,m,z,x,t,XR{Bool.and(Bool.or(U32.is_eq(ba,73),U32.is_eq(ba,79)),Bool.and(
        U32.is_zero(bf),Bool.and(U32.is_ne(op,0),U32.is_ne(av,0)))),i,y2(q,o1,U32.add(op,1),h),y2(q,
        op,o1,c),y,w,op,U32.shrn(U32.sub(av,1),8n),U32.sub(U32.and(U32.sub(av,1),31),16),nv,nf,j,e,
        k})
    case Con{IFlt{d,b},t} XR{_,i,h,c,y,w,op,a0,a2,ov,nf,j,e,k}: xhg(q,u,ar,p,g,f,m,z,x,t,XR{True{},
      i,h,c,y,w,op,a0,a2,ov,U32.add(nf,1),Con{IFlt{d,b},j},e,k})
    case Con{ICopy{d,+s},t} XR{_,+i,+h,+c,y,w,op,a0,a2,ov,nf,j,e,k}: xhg(q,u,ar,p,g,f,m,z,x,t,
      XR{Bool.not(xfl(q,m,z,x,i,c,s)),i,h,c,y,w,op,a0,a2,ov,nf,Con{ICopy{d,s},j},e,k})
    case Con{IUn{d,+b3,+s},t} XR{_,+i,+h,+c,y,w,op,a0,a2,ov,nf,j,e,k}: xhg(q,u,ar,p,g,f,m,z,x,t,
      XR{Bool.and(Bool.or(U32.is_eq(b3,2),U32.is_eq(b3,3)),Bool.not(xfl(q,m,z,x,i,c,s))),i,h,c,y,w,
      op,a0,a2,ov,U32.add(nf,1),Con{IUn{d,b3,s},j},e,k})
    case _ _: XR{False{},RVEmpty{},RVEmpty{},RVEmpty{},Nil{},0,0,0,0,0,0,Nil{},RVEmpty{},Nil{}}
def xa1(+v:U32,b:List<&2,IrOp>)->Bool:
  match b:
    case Nil{}: False{}
    case Con{IBin{_,_,l,r},t}: Bool.or(Bool.or(U32.is_eq(l,v),U32.is_eq(r,v)),xa1(v,t))
    case Con{IUn{_,_,s},t}: Bool.or(U32.is_eq(s,v),xa1(v,t))
    case Con{ICopy{_,s},t}: Bool.or(U32.is_eq(s,v),xa1(v,t))
    case Con{IArrOp{_,_,a},t}: Bool.or(b5k_chk_u32_mem(a,v),xa1(v,t))
    case Con{_,t}: xa1(v,t)
def xfm(+e:U32,+a:U32,+b:U32,c:List<&2,Xo>)->Bool:
  match c:
    case Nil{}: True{}
    case Con{Xo{f,g,d,_},t}: Bool.and(Bool.or(U32.is_ne(f,e),Bool.and(U32.is_eq(g,a),U32.is_eq(d,
      b))),xfm(e,a,b,t))
def xlu(+k:Nat,+c:RaVec<U32>,+e:List<&2,IrOp>,+l:U32,p:List<&2,U32>,+m:U32,+j:U32,+b:U32,+d:List<&2,
  U32>)->Bool&List<&2,U32>:
  match p:
    case Nil{}: (True{},b5k_list_rev(U32,d))
    case Con{+a,t}:
      +f=U32.is_eq(b,m)
      +o=fc(k,b,c)
      +g=U32.is_ne(o,0)
      Bool.pick(Bool&List<&2,U32>,Bool.pick(Bool,f,U32.is_eq(a,j),Bool.pick(Bool,g,U32.is_eq(a,o),
        U32.is_eq(a,b))),xlu(k,c,e,l,t,m,j,U32.add(b,1),Bool.pick(List<&2,U32>,Bool.and(Bool.not(
        Bool.or(f,g)),Bool.or(U32.is_eq(b,l),xa1(b,e))),Con{b,d},d)),(False{},Nil{}))
def xgo(a:List<&2,IrBlock>,+b:U32)->Maybe<&2,IrBlock>:
  match a:
    case Nil{}: None{}
    case Con{IrBlock{+e,d,c},t}: Bool.pick(Maybe<&2,IrBlock>,U32.is_eq(e,b),Some{IrBlock{e,d,c}},
      xgo(t,b))
def xlv(+m:U32,+i:String,+w:U32,+f:U32,+x:Nat,+u:U32,+o:U32,+y:List<&2,U32>,z:XR)->XP:
  XR{+p,_,_,+g,+h,+q,+r,+j,+k,+v,+nf,+a,_,+b}=z
  +l=b5k_list_rev(Xo,h)
  +c=b5k_list_rev(IrOp,a)
  +d=b5k_list_rev(Xr,b)
  low_if(XP,Bool.and(p,Bool.and(U32.is_ge(nf,1),Bool.and(U32.is_ge(q,1),Bool.and(U32.is_ne(r,0),
    Bool.and(U32.is_le(b5k_list_len(Xr,d),16),xfm(r,j,k,l)))))),_=>ra_un_pair(Bool,List<&2,U32>,XP,
    xlu(x,g,c,v,y,u,o,1,Nil{}),t=>+e=>XP{Bool.and(t,U32.is_le(b5k_u32_list_len(e),8)),m,i,w,f,0,0,u,
    l,U32.or(r,U32.shln(j,8n)),k,v,e,c,d}),_=>xcl())
def xd9(+c:U32,+d:String,+i:U32,+b:U32,+j:Nat,+e:RaVec<U32>,o:Maybe<&2,IrBlock>)->XP:
  match o:
    case Some{IrBlock{_,+a,TTailCall{+f,Con{+g,+m}}}}: low_if(XP,Bool.and(U32.is_eq(f,c),U32.is_eq(
      b5k_u32_list_len(m),U32.sub(i,1))),_=>ra_un_pair(U32,U32,XP,xce(j,e,i,a),+l=>+h=>low_if(XP,
      U32.is_ne(l,0),_=>xlv(c,d,i,b,j,l,h,m,xhg(j,e,i,RVEmpty{},False{},0,g,l,h,a,XR{True{},RVEmpty{
      },RVEmpty{},RVEmpty{},Nil{},0,0,0,0,0,0,Nil{},RVEmpty{},Nil{}})),_=>xcl())),_=>xcl())
    case _: xcl()
def xn7(+f:U32,+d:String,+h:U32,+a:U32,+g:Nat,+e:RaVec<U32>,+b:List<&2,IrBlock>)->XP:
  match b:
    case Con{IrBlock{0,Nil{},TBr{0,+m,_}},_}: xd9(f,d,h,a,g,e,xgo(b,m))
    case Con{IrBlock{0,Con{IConst{+i,0},Con{ICmp{+j,0,0,+k},Nil{}}},TBr{+c,_,+l}},_}: Bool.pick(XP,
      Bool.and(U32.is_eq(i,k),U32.is_eq(j,c)),xd9(f,d,h,a,g,e,xgo(b,l)),xcl())
    case Con{IrBlock{0,Con{ICmp{+j,0,0,+i},Nil{}},TBr{+c,_,+l}},_}: Bool.pick(XP,Bool.and(U32.is_eq(
      fc(g,i,e),1),U32.is_eq(j,c)),xd9(f,d,h,a,g,e,xgo(b,l)),xcl())
    case _: xcl()
def xea(b:List<&2,IrOp>,a:List<&2,IrOp>)->List<&2,IrOp>&List<&2,IrOp>:
  match b:
    case Con{ICopy{d,s},t}: xea(t,Con{ICopy{d,s},a})
    case _: (b5k_list_rev(IrOp,b),a)
def xag(+a:Nat,b:List<&2,IrOp>,m:RaVec<Bool>)->RaVec<Bool>:
  match b:
    case Nil{}: m
    case Con{IConst{d,_},t}: xag(a,t,xbc(a,d,m))
    case Con{IFlt{d,_},t}: xag(a,t,xbc(a,d,m))
    case Con{IBin{d,_,_,_},t}: xag(a,t,xbc(a,d,m))
    case Con{IUn{d,_,_},t}: xag(a,t,xbc(a,d,m))
    case Con{ICopy{d,_},t}: xag(a,t,xbc(a,d,m))
    case Con{IArrOp{c,_,_},t}: xag(a,t,ra_vec_set_all(Bool,a,True{},c,m))
    case Con{_,t}: xag(a,t,m)
def xbe(+e:Nat,+b:RaVec<U32>,+a:U32,f:List<&2,IrOp>)->U32:
  match f:
    case Nil{}: 0
    case Con{IBin{d,+c,+l,+r},t}: Bool.pick(U32,Bool.and(U32.is_eq(l,a),Bool.and(Bool.or(U32.is_eq(
      c,1),U32.is_eq(c,15)),U32.is_eq(fc(e,r,b),2))),U32.add(d,1),xbe(e,b,a,t))
    case Con{_,t}: xbe(e,b,a,t)
def xcm(+c:Nat,+b:RaVec<U32>,+a:RaVec<Bool>,e:List<&2,IrOp>)->U32&U32:
  match e:
    case Nil{}: (0,0)
    case Con{IBin{+d,0,+l,+r},t}:
      +f=Bool.and(Bool.not(xbk(c,l,a)),U32.is_eq(fc(c,r,b),2))
      Bool.pick(U32&U32,Bool.or(f,Bool.and(Bool.not(xbk(c,r,a)),U32.is_eq(fc(c,l,b),2))),(Bool.pick(
        U32,f,l,r),d),xcm(c,b,a,t))
    case Con{_,t}: xcm(c,b,a,t)
def xlw(+c:Nat,+e:U32,g:List<&2,IrOp>,+b:RaVec<U32>)->RaVec<U32>:
  match g:
    case Nil{}: b
    case Con{ICopy{+d,+s},t}:
      +i=pf(c,e,b,s)
      xlw(c,e,t,Bool.pick(RaVec<U32>,Bool.and(U32.is_ne(i,0),U32.is_ge(d,e)),y2(c,d,U32.add(i,1),b),
        b))
    case Con{IArrOp{Con{+d,_},+h,Con{+a,_}},t}:
      +j=pf(c,e,b,a)
      xlw(c,e,t,Bool.pick(RaVec<U32>,Bool.and(Bool.or(U32.is_eq(h,72),Bool.or(U32.is_eq(h,73),
        U32.is_eq(h,79))),Bool.and(U32.is_ne(j,0),U32.is_ge(d,e))),y2(c,d,U32.add(j,1),b),b))
    case Con{_,t}: xlw(c,e,t,b)
def xfo(+c:Nat,+d:U32,a:List<&2,IrBlock>,e:RaVec<U32>)->RaVec<U32>:
  match a:
    case Nil{}: e
    case Con{IrBlock{_,b,_},t}: xfo(c,d,t,xlw(c,d,b,e))
type X3 is Data:
  X3{ok:Bool,got_r:Bool,got_i:Bool,tmps:RaVec<U32>}
def xix(+m:Nat,+u:U32,+b:U32,+i:U32,+v:U32,+o:U32,+c:RaVec<U32>,+j:List<&2,IrOp>,p:List<&2,IrOp>,
  w:X3)->X3:
  match p w:
    case Nil{} _: w
    case _ X3{False{},_,_,_}: X3{False{},False{},False{},RVEmpty{}}
    case Con{ICopy{+d,+s},t} X3{_,+y,+z,+e}:
      +x=fc(m,s,e)
      +q=Bool.pick(U32,U32.is_ne(x,0),U32.sub(x,1),s)
      +k=pf(m,u,c,q)
      +f=Bool.and(U32.is_eq(d,b),U32.is_eq(q,i))
      +g=Bool.and(U32.is_eq(d,v),U32.is_eq(q,o))
      +l=Bool.or(U32.is_eq(d,q),Bool.and(U32.is_ne(k,0),U32.is_eq(pf(m,u,c,d),k)))
      +a=Bool.and(Bool.and(Bool.not(f),Bool.and(Bool.not(g),Bool.not(l))),Bool.not(xa1(d,j)))
      xix(m,u,b,i,v,o,c,j,t,X3{Bool.or(f,Bool.or(g,Bool.or(l,a))),Bool.or(y,f),Bool.or(z,g),
        Bool.pick(RaVec<U32>,a,y2(m,d,U32.add(q,1),e),e)})
    case _ _: X3{False{},False{},False{},RVEmpty{}}
def xda(+c:Nat,+b:RaVec<Bool>,+v:U32,+a:List<&2,U32>)->List<&2,U32>: Bool.pick(List<&2,U32>,
  Bool.and(Bool.not(xbk(c,v,b)),Bool.not(b5k_chk_u32_mem(a,v))),Con{v,a},a)
def xdb(+c:Nat,+a:RaVec<Bool>,d:List<&2,IrOp>,b:List<&2,U32>)->List<&2,U32>:
  match d:
    case Nil{}: b5k_list_rev(U32,b)
    case Con{IBin{_,_,l,r},t}: xdb(c,a,t,xda(c,a,r,xda(c,a,l,b)))
    case Con{IUn{_,_,s},t}: xdb(c,a,t,xda(c,a,s,b))
    case Con{ICopy{_,s},t}: xdb(c,a,t,xda(c,a,s,b))
    case Con{_,t}: xdb(c,a,t,b)
def xpv(p:X3)->Bool:
  match p:
    case X3{a,b,c,_}: Bool.and(a,Bool.and(b,c))
def xpw(+s:U32,+j:String,+ar:U32,+h:U32,+t:Nat,+u:U32,+a:U32,+k:U32,+ip:U32,+v:U32,+d:RaVec<Bool>,
  +l:List<&2,IrOp>,+m:List<&2,IrOp>,sc:XR)->XP:
  XR{+w,_,+o,_,+i,+x,+y,+p,+q,+ov,+nf,+b,_,+c}=sc
  +r=b5k_list_rev(Xo,i)
  +e=b5k_list_rev(IrOp,b)
  +f=b5k_list_rev(Xr,c)
  +g=xdb(t,d,e,xda(t,d,ov,Nil{}))
  +ok=Bool.and(w,Bool.and(xpv(xix(t,ar,a,k,ip,v,o,l,m,X3{True{},False{},False{},RVEmpty{}})),
    Bool.and(U32.is_ge(nf,1),Bool.and(U32.is_ge(x,1),Bool.and(U32.is_ne(y,0),Bool.and(U32.is_le(
    b5k_list_len(Xr,f),16),Bool.and(xfm(y,p,q,r),U32.is_le(b5k_u32_list_len(g),8))))))))
  XP{ok,s,j,ar,h,u,a,ip,r,U32.or(y,U32.shln(p,8n)),q,ov,g,e,f}
def xnc(a:XP)->Bool:
  match a:
    case XP{True{},_,_,_,_,_,_,_,_,_,_,_,_,_,_}: True{}
    case _: False{}
def xgp(+l:U32,+g:String,+o:U32,+d:U32,+h:Nat,+e:RaVec<U32>,+p:RaVec<U32>,+m:U32,+a:U32,+b:List<&2,
  IrOp>,+i:List<&2,IrOp>)->XP:
  +c=xag(h,b,RVEmpty{})
  +f=xbe(h,e,a,b)
  low_if(XP,U32.is_ne(f,0),_=>ra_un_pair(U32,U32,XP,xcm(h,e,c,b),+k=>+j=>low_if(XP,Bool.and(
    U32.is_ne(k,0),U32.is_ne(k,a)),_=>xpw(l,g,o,d,h,m,a,U32.sub(f,1),k,j,c,b,i,xhg(h,e,o,c,True{},a,
    U32.sub(f,1),k,j,b,XR{True{},RVEmpty{},p,RVEmpty{},Nil{},0,0,0,0,0,0,Nil{},RVEmpty{},Nil{}})),
    _=>xcl())),_=>xcl())
def xb9(+e:U32,+c:String,+l:U32,+b:U32,+k:Nat,+d:RaVec<U32>,+m:RaVec<U32>,+a:List<&2,IrBlock>,
  g:List<&2,IrBlock>)->XP:
  match g:
    case Nil{}: xcl()
    case Con{IrBlock{+o,+h,TJmp{+f}},t}:
      +p=low_if(U32,U32.is_gt(f,0),_=>xiw(k,d,o,xgo(a,f)),_=>0)
      +r=low_if(XP,U32.is_ne(p,0),_=>ra_un_pair(List<&2,IrOp>,List<&2,IrOp>,XP,xea(b5k_list_rev(
        IrOp,h),Nil{}),i=>j=>xgp(e,c,l,b,k,d,m,f,U32.sub(p,1),i,j)),_=>xcl())
      low_if(XP,xnc(r),_=>r,_=>xb9(e,c,l,b,k,d,m,a,t))
    case Con{_,t}: xb9(e,c,l,b,k,d,m,a,t)
def xhh(+d:U32,+c:String,+f:U32,+b:U32,+g:Nat,+e:RaVec<U32>,+a:List<&2,IrBlock>)->XP:
  +h=xn7(d,c,f,b,g,e,a)
  low_if(XP,xnc(h),_=>h,_=>xb9(d,c,f,b,g,e,xfo(g,f,a,xfo(g,f,a,RVEmpty{})),a,a))
def xac(+a:Bool,b:XB,+p:U32)->U32:
  XB{_,_,_,_,_,_,_,_,_,_,XI{_,_,_,_,_,c,d,e,f,_,_,_,_,_,_,_}}=b
  xho(U32,xcq(U32.add(p,1),Con{c,Con{d,Con{e,f}}}),g=>h=>_=>Bool.pick(U32,a,g,h))
def xf1(+a:XB,b:List<&2,Xo>)->Bool:
  match b:
    case Nil{}: True{}
    case Con{Xo{+c,_,_,_},t}: Bool.and(Bool.and(U32.is_ne(xac(True{},a,c),0),U32.is_ne(xac(False{},
      a,c),0)),xf1(a,t))
def xhw(+a:Bool,+b:XB,d:List<&2,U32>,+m:U32,+c:List<&2,X64Inst>)->List<&2,X64Inst>:
  match d:
    case Nil{}: c
    case Con{+p,t}: xhw(a,b,t,U32.add(m,1),Bool.pick(List<&2,X64Inst>,a,xop(b,p,0,em(XXmmLoad{0,4,
      U32.mul(m,4)},c)),em(XXmmStore{4,U32.mul(m,4),32},xh8(b,0,p,c))))
def xjk(+d:XB,+i:Nat,+c:RaVec<U32>,+b:U32,+v:U32,+e:U32,f:List<&2,X64Inst>)->List<&2,X64Inst>:
  +h=fc(i,v,c)
  g0(Bool.and(U32.is_ge(e,1),U32.is_le(e,2147483647)),f,a=>em(XMovRI32{b,U32.sub(e,1)},a),a=>
    g0(U32.is_ne(h,0),a,g=>em(XLoad{b,4,U32.sub(h,1)},g),g=>gp(d,b,v,g)))
def xhi(+e:XB,+j:Nat,f:List<&2,Xr>,+k:U32,+a:RaVec<U32>,g:List<&2,X64Inst>)->RaVec<U32>&List<&2,
  X64Inst>:
  match f:
    case Nil{}: (a,g)
    case Con{Xr{+d,+b,+l,+m,+r,+o},t}: xhi(e,j,t,U32.add(k,1),y2(j,d,U32.add(U32.add(112,U32.mul(k,
      8)),1),a),em(XStore{4,U32.add(112,U32.mul(k,8)),0},em(Bool.pick(X64Inst,U32.is_zero(b),XAluRR{
      0,0,2},Bool.pick(X64Inst,U32.is_eq(b,1),XAluRR{1,0,2},Bool.pick(X64Inst,U32.is_eq(b,2),XMul{0,
      2},XShift{8,0,0,True{}}))),xjk(e,j,a,Bool.pick(U32,U32.is_eq(b,8),1,2),r,o,xjk(e,j,a,0,l,m,
      g)))))
def xf2(+d:XB,+k:Nat,+e:RaVec<U32>,+l:U32,+g:U32,+h:U32,+j:U32,+f:U32,+b:U32,+c:U32,i:List<&2,
  X64Inst>)->List<&2,X64Inst>: em(XStore{4,b,0},em(XAluRR{0,0,2},em(Bool.pick(X64Inst,U32.is_lt(g,
  16),XMovRR{2,g},XLoad{2,5,g}),em(XShift{8,0,3,False{}},em(XLoad{0,4,b},em(XJcc{7,c},em(XCmpRR{2,
  0},em(Bool.pick(X64Inst,U32.is_lt(h,16),XMovRR{0,h},XLoad{0,5,h}),em(XStore{4,b,0},em(XAluRR{0,2,
  1},em(XMovRR{2,0},em(XShift{9,0,32,False{}},em(XShift{8,0,32,False{}},vx(U32.is_ne(f,0),XAluRI{0,
  0,f},vh(U32.is_ne(j,0),gp(d,0,l,i),a=>em(XAluRR{0,0,2},xjk(d,k,e,2,U32.sub(j,1),0,
  a)))))))))))))))))
def xe7(+b:XB,+g:Nat,+c:RaVec<U32>,+h:U32,+a:U32,e:List<&2,Xo>,+k:U32,d:List<&2,X64Inst>)->List<&2,
  X64Inst>:
  match e:
    case Nil{}: d
    case Con{Xo{+i,+j,+f,_},t}: xe7(b,g,c,h,a,t,U32.add(k,1),xf2(b,g,c,h,xac(True{},b,i),xac(False{
      },b,i),j,f,U32.add(32,U32.mul(k,8)),a,d))
def xhx(+a:XB,+s:Nat,+m:String,+b:U32,+l:U32,+o:List<&2,Xo>,+f:U32,+g:U32,+q:U32,+r:U32,+h:List<&2,
  U32>,+e:U32,+j:U32,p:RaVec<U32>&List<&2,X64Inst>)->XA:
  (+i,k)=p
  +c=j
  z=em(XLabel{U32.add(j,1)},em(XAddRsp{e},em(XLabel{c},em(XJmp{U32.add(j,1)},kd(a,b,0,em(XAluRI{5,0,
    7},gp(a,0,b,kd(a,l,1,em(XAluRR{0,1,0},gp(a,1,l,em(XAluRI{5,0,4294967288},gp(a,0,b,em(XAddRsp{e},
    xhw(True{},a,h,0,em(XLoad{7,4,96},em(XLoad{6,4,88},em(XCallSym{m},em(XMovRR{1,4},em(XLoad{2,4,
    80},em(XShift{9,7,3,False{}},gp(a,7,b,em(XStore{4,96,7},em(XStore{4,88,6},xhw(False{},a,h,0,
    xf2(a,s,i,l,f,g,q,r,80,c,xe7(a,s,i,l,c,o,0,em(XAluRI{1,1,1},em(XAluRI{5,1,4294967288},gp(a,1,b,
    k)))))))))))))))))))))))))))))
  XA{z,U32.add(j,2),Nil{}}
def xhy(k:Bool,+c:XB,+l:String,+a:U32,+r:U32,+m:List<&2,Xo>,+d:U32,+e:U32,+o:U32,+p:U32,+i:List<&2,
  U32>,+f:List<&2,Xr>,+g:U32,j:List<&2,X64Inst>)->XA:
  match k:
    case False{}: XA{j,g,Nil{}}
    case True{}:
      +q=xdd(c)
      +b=Bool.pick(U32,U32.is_zero(b5k_list_len(Xr,f)),112,256)
      xhx(c,q,l,a,r,m,d,e,o,p,i,b,g,xhi(c,q,f,0,RVEmpty{},em(XSubRsp{b},em(XJcc{4,U32.add(g,1)},
        em(XTestRR{0,0},em(XShift{9,0,3,False{}},gp(c,0,a,j)))))))
def xf3(q:XP,+c:XB,+k:String,+e:U32,f:List<&2,X64Inst>)->XA:
  match q:
    case XP{True{},_,_,_,_,_,+d,+r,+g,+h,+l,_,+i,_,+j}:
      +a=xac(True{},c,U32.and(h,255))
      +b=xac(False{},c,U32.and(h,255))
      xhy(Bool.and(Bool.and(U32.is_ne(a,0),U32.is_ne(b,0)),xf1(c,g)),c,k,d,r,g,a,b,U32.shrn(h,8n),l,
        i,j,e,f)
    case _: XA{f,e,Nil{}}
def xeb(+c:U32,+b:List<&2,X64Inst>,d:List<&2,X64Inst>,e:List<&2,X64Inst>)->List<&2,X64Inst>:
  match d:
    case Nil{}: b5k_list_rev(X64Inst,e)
    case Con{XLabel{+f},+t}: g0(U32.is_eq(f,c),e,a=>b5k_list_rev_go(X64Inst,a,b5k_list_app(X64Inst,
      b,Con{XLabel{f},t})),a=>xeb(c,b,t,Con{XLabel{f},a}))
    case Con{h,t}: xeb(c,b,t,Con{h,e})
def xpx(b:XP)->U32:
  match b:
    case XP{True{},_,_,_,_,a,_,_,_,_,_,_,_,_,_}: a
    case _: 0
def xiy(+i:U32,+k:XB,+c:RaVec<String>,+l:RaVec<U32>,+d:List<&2,IrBlock>,+a:Bool,+j:U32,e:List<&2,
  X64Inst>,g:List<&2,X64Inst>,h:XA)->XA:
  XA{m,+b,_}=h
  f=xeb(i,vx(a,XLoad{2,5,j},m),e,Nil{})
  XA{f,b,xav(xan(xji(False{},65536,0,False{},False{},False{},k),c,l,RVEmpty{},RVEmpty{},xfi(65536,
    d),0n,XA{g,b,Nil{}}))}
def xhz(g:Bool,+o:XP,+i:U32,+j:String,+h:XB,+c:RaVec<String>,+m:RaVec<U32>,+d:List<&2,IrBlock>,
  +f:Bool,+k:U32,l:XA)->XA:
  match g l:
    case False{} XA{a,+e,b}: XA{a,e,xav(xan(xji(False{},65536,0,False{},False{},False{},h),c,m,
      RVEmpty{},RVEmpty{},xfi(65536,d),0n,XA{b,e,Nil{}}))}
    case True{} XA{a,+e,b}: xiy(i,h,c,m,d,f,k,a,b,xf3(o,h,j,e,Nil{}))
def xlx(a:Bool,f:XP,+d:XB,+c:String,+e:U32,b:List<&2,X64Inst>)->XA:
  match a:
    case True{}: xf3(f,d,c,e,b)
    case False{}: XA{b,e,Nil{}}
def xiz(+q:XP,+d:U32,+i:String,+f:XB,+c:RaVec<String>,+p:RaVec<U32>,+r:Nat,+a:List<&2,IrBlock>,
  +b:Bool,+e:U32,+l:Bool,+m:Bool,+o:Bool,s:List<&2,X64Inst>,g:XA)->XA:
  XA{j,k,_}=g
  xhz(U32.is_ne(d,0),q,d,i,f,c,p,a,b,e,xan(xji(True{},0,Bool.pick(U32,b,2,0),l,m,o,f),c,p,xqe(xj4(1,
    0,a,Nil{}),f,r,a),xel(a),a,0n,XA{vx(b,XLoad{2,5,e},j),k,s}))
def xds(+a:Bool,d:List<&2,IrBlock>)->List<&2,IrBlock>:
  match d:
    case Nil{}: Nil{}
    case Con{IrBlock{f,e,TRet{r}},t}: xbi(List<&2,IrBlock>,List<&2,IrBlock>,a,xds(a,t),c=>
      Con{IrBlock{f,e,TRet{r}},c},c=>c)
    case Con{b,t}: xbi(List<&2,IrBlock>,List<&2,IrBlock>,a,xds(a,t),c=>c,c=>Con{b,c})
def xjl(a:List<&2,IrBlock>)->List<&2,IrBlock>:
  match a:
    case Nil{}: Nil{}
    case Con{b,+t}: Con{b,b5k_list_app(IrBlock,xds(False{},t),xds(True{},t))}
type Xj is Data:
  Xj{kind:U32,rem_p:U32,exit_b:U32,dst_p:U32,di_p:U32,src_p:U32,si_p:U32,val_c:Bool,val_v:U32}
type XT is Data:
  XT{ok:Bool,cmh:RaVec<Bool>,cmv:RaVec<U32>,cp:RaVec<U32>,inc:RaVec<U32>,dec_v:U32,ldc:U32,ldv:U32,
    ldda:U32,lda:U32,ldi:U32,stc:U32,stda:U32,sta:U32,sti:U32,stv:U32}
def xi0()->Xj: Xj{0,0,0,0,0,0,0,False{},0}
def xbo(+a:Nat,b:RaVec<U32>,+v:U32)->U32:
  +r=fc(a,v,b)
  Bool.pick(U32,U32.is_ne(r,0),U32.sub(r,1),v)
type Xx is Data:
  Xx{ok:Bool,val:U32}
def xnd(+a:Nat,b:RaVec<Bool>,c:RaVec<U32>,d:RaVec<U32>,+v:U32)->Xx:
  +r=fc(a,v,d)
  low_if(Xx,xbk(a,v,b),_=>Xx{True{},fc(a,v,c)},_=>Bool.pick(Xx,Bool.and(U32.is_ne(r,0),U32.is_ne(r,
    4294967295)),Xx{True{},U32.sub(r,1)},Xx{False{},0}))
def xn8(c:Xx,a:U32)->Bool:
  Xx{d,b}=c
  Bool.and(d,U32.is_eq(b,a))
def xjm(+e:Nat,b:RaVec<Bool>,c:RaVec<U32>,d:RaVec<U32>,+v:U32,a:U32)->Bool: xn8(xnd(e,b,c,d,v),a)
def xax(+a:U32)->Bool: Bool.or(U32.is_eq(a,3),U32.is_ge(a,8))
def xbw(+g:Nat,+ar:U32,+e:U32,+j:RaVec<U32>,aa:List<&2,IrOp>,st:XT)->XT:
  match aa st:
    case Nil{} s: s
    case _ XT{False{},b,c,h,f,k,m,z,ldd,la,li,o,p,q,u,w}: XT{False{},b,c,h,f,k,m,z,ldd,la,li,o,p,q,
      u,w}
    case Con{IConst{+d,+v},t} XT{_,b,c,h,f,k,m,z,ldd,la,li,o,p,q,u,w}: xbw(g,ar,e,j,t,XT{True{},
      xbc(g,d,b),y2(g,d,v,c),h,f,k,m,z,ldd,la,li,o,p,q,u,w})
    case Con{ICopy{+d,+s},t} XT{_,b,c,+h,f,k,m,z,ldd,la,li,o,p,q,u,w}: xbw(g,ar,e,j,t,XT{True{},b,c,
      y2(g,d,U32.add(xbo(g,h,s),1),h),f,k,m,z,ldd,la,li,o,p,q,u,w})
    case Con{ISink{_},t} s: xbw(g,ar,e,j,t,s)
    case Con{IKeep{+d,+s},t} XT{_,b,c,+h,f,k,m,z,ldd,la,li,o,p,q,u,w}: xbw(g,ar,e,j,t,XT{True{},b,c,
      y2(g,d,U32.add(xbo(g,h,s),1),h),f,k,m,z,ldd,la,li,o,p,q,u,w})
    case Con{IBin{+d,+a4,+l,+r},t} XT{_,+b,+c,+h,+f,+k,m,z,ldd,la,li,o,p,q,u,w}:
      +lr=xbo(g,h,l)
      +x=Bool.and(Bool.or(U32.is_eq(a4,1),U32.is_eq(a4,15)),Bool.and(U32.is_eq(lr,e),xjm(g,b,c,j,r,
        1)))
      +y=Bool.and(U32.is_zero(a4),Bool.and(U32.is_lt(lr,ar),xjm(g,b,c,j,r,1)))
      +a2=Bool.and(U32.is_eq(a4,16),xjm(g,b,c,j,r,0))
      xbw(g,ar,e,j,t,XT{Bool.or(x,Bool.or(y,a2)),b,c,Bool.pick(RaVec<U32>,a2,y2(g,d,U32.add(lr,1),
        h),h),Bool.pick(RaVec<U32>,y,y2(g,d,U32.add(lr,1),f),f),Bool.pick(U32,x,U32.add(d,1),k),m,z,
        ldd,la,li,o,p,q,u,w})
    case Con{IArrOp{Con{+a6,Nil{}},78,Con{+a,Con{+i,Nil{}}}},t} XT{_,b,c,+h,f,k,+m,_,_,_,_,o,p,q,u,
      w}: xbw(g,ar,e,j,t,XT{U32.is_zero(m),b,c,h,f,k,1,a6,0,xbo(g,h,a),xbo(g,h,i),o,p,q,u,w})
    case Con{IArrOp{Con{+a5,Con{+a6,Nil{}}},72,Con{+a,Con{+i,Nil{}}}},t} XT{_,b,c,+h,f,k,+m,_,_,_,_,
      o,p,q,u,w}:
      +a7=xbo(g,h,a)
      xbw(g,ar,e,j,t,XT{U32.is_zero(m),b,c,y2(g,a5,U32.add(a7,1),h),f,k,1,a6,U32.add(a5,1),a7,xbo(g,
        h,i),o,p,q,u,w})
    case Con{IArrOp{Con{+a5,Nil{}},+a8,Con{+a,Con{+i,Con{+v,Nil{}}}}},t} XT{_,b,c,+h,f,k,m,z,ldd,la,
      li,+o,_,_,_,_}: xbw(g,ar,e,j,t,XT{Bool.and(U32.is_zero(o),Bool.or(U32.is_eq(a8,73),U32.is_eq(
      a8,79))),b,c,h,f,k,m,z,ldd,la,li,1,a5,xbo(g,h,a),xbo(g,h,i),xbo(g,h,v)})
    case _ XT{_,b,c,h,f,k,m,z,ldd,la,li,o,p,q,u,w}: XT{False{},b,c,h,f,k,m,z,ldd,la,li,o,p,q,u,w}
def xi1(+p:Nat,+q:RaVec<U32>,+l:RaVec<U32>,+m:Bool,+b:U32,+e:U32,+f:U32,+g:U32,+h:U32,+c:Bool,
  +d:U32,+i:U32,+j:U32,o:List<&2,U32>,+k:U32)->Bool:
  match o:
    case Nil{}: True{}
    case Con{+r,t}:
      +a=xbo(p,q,r)
      Bool.and(Bool.pick(Bool,U32.is_eq(k,b),Bool.pick(Bool,m,U32.is_eq(a,b),U32.is_eq(U32.add(a,1),
        e)),Bool.pick(Bool,U32.is_eq(k,f),U32.is_eq(a,g),Bool.pick(Bool,Bool.or(U32.is_eq(k,h),
        Bool.and(c,U32.is_eq(k,j))),U32.is_eq(fc(p,a,l),U32.add(k,1)),Bool.pick(Bool,Bool.and(c,
        U32.is_eq(k,d)),Bool.or(U32.is_eq(a,d),U32.is_eq(U32.add(a,1),i)),U32.is_eq(a,k))))),xi1(p,
        q,l,m,b,e,f,g,h,c,d,i,j,t,U32.add(k,1)))
def xfp(+e:XB,+f:U32,+a:U32,+c:U32,+b:Bool,+d:U32,g:List<&2,U32>)->Bool:
  match g:
    case Nil{}: True{}
    case Con{+v,t}: Bool.and(Bool.or(U32.is_ge(v,f),Bool.and(U32.is_ne(v,a),Bool.and(U32.is_ne(v,c),
      Bool.and(Bool.or(Bool.not(b),U32.is_ne(v,d)),xax(jn(e,v)))))),xfp(e,f,a,c,b,d,t))
def xj9(+e:XB,+g:U32,+a:U32,+c:U32,+b:Bool,+d:U32,f:List<&2,IrOp>)->Bool:
  match f:
    case Nil{}: True{}
    case Con{h,t}: Bool.and(xfp(e,g,a,c,b,d,opt_op_uses_list(h)),xj9(e,g,a,c,b,d,t))
def xn9(+e:XB,+g:U32,+a:U32,+c:U32,+b:Bool,+d:U32,h:Maybe<&2,IrBlock>)->Bool:
  match h:
    case Some{IrBlock{_,f,TRet{i}}}: Bool.and(xfp(e,g,a,c,b,d,[i]),xj9(e,g,a,c,b,d,f))
    case _: False{}
def xqn(c:Xx)->Bool:
  Xx{a,_}=c
  a
def xq6(c:Xx)->U32:
  Xx{_,v}=c
  v
def xly(+c:XB,+vd:Nat,+m:U32,+y:RaVec<U32>,+z:Bool,+b:U32,+eb:U32,q:List<&2,IrBlock>,l:List<&2,U32>,
  st:XT)->Xj:
  XT{+ok,+a0,+a1,+cp,+a2,+dv,+lc,+lv,+ldd,+r,+s,+sc,+sd,+o,+p,+j}=st
  +a=Bool.and(ok,Bool.and(U32.is_eq(lc,1),Bool.and(U32.is_eq(sc,1),U32.is_eq(j,lv))))
  +t=xac(True{},c,o)
  +u=xac(False{},c,o)
  +ldp=xac(True{},c,r)
  +v=xac(False{},c,r)
  +k=xnd(vd,a0,a1,y,j)
  +d=xqn(k)
  Bool.pick(Xj,Bool.and(Bool.and(Bool.or(Bool.and(ok,Bool.and(U32.is_zero(lc),U32.is_eq(sc,1))),a),
    Bool.and(Bool.and(U32.is_lt(o,m),Bool.and(U32.is_lt(p,m),Bool.and(U32.is_ne(t,0),U32.is_ne(u,
    0)))),Bool.and(Bool.or(Bool.not(a),Bool.and(U32.is_lt(r,m),Bool.and(U32.is_lt(s,m),Bool.and(
    U32.is_ne(ldp,0),U32.is_ne(v,0))))),Bool.and(Bool.or(a,Bool.or(d,Bool.and(U32.is_lt(j,m),
    Bool.and(U32.is_ne(j,b),Bool.and(U32.is_ne(j,p),Bool.and(U32.is_ne(j,o),xax(jn(c,j)))))))),
    Bool.and(xax(jn(c,b)),Bool.and(xax(jn(c,p)),Bool.and(xax(t),Bool.and(xax(u),Bool.or(Bool.not(a),
    Bool.and(xax(jn(c,s)),Bool.and(xax(ldp),xax(v)))))))))))),Bool.and(xi1(vd,cp,a2,z,b,dv,o,sd,p,a,
    r,ldd,s,l,0),xn9(c,m,b,p,a,s,xiv(q,eb)))),Xj{Bool.pick(U32,a,2,1),b,eb,o,p,r,s,d,Bool.pick(U32,
    d,xq6(k),j)},xi0())
def xkv(+h:XB,+k:Nat,+c:U32,+i:U32,+e:RaVec<U32>,+j:Bool,+a:U32,+l:U32,+f:List<&2,IrBlock>,
  m:Maybe<&2,IrBlock>)->Xj:
  match m:
    case Some{IrBlock{_,d,TTailCall{+g,+b}}}: low_if(Xj,Bool.and(U32.is_eq(g,c),U32.is_eq(
      b5k_u32_list_len(b),i)),_=>xly(h,k,i,e,j,a,l,f,b,xbw(k,i,a,e,d,XT{True{},RVEmpty{},RVEmpty{},
      RVEmpty{},RVEmpty{},0,0,0,0,0,0,0,0,0,0,0})),_=>xi0())
    case _: xi0()
def xpy(+d:XB,+i:Nat,+b:U32,+j:U32,+e:RaVec<U32>,+c:U32,+f:U32,+g:U32,+h:Bool,+a:List<&2,IrBlock>)->
  Xj: low_if(Xj,Bool.and(U32.is_ne(c,0),U32.is_le(b5k_list_len(IrBlock,a),4)),_=>xkv(d,i,b,j,e,h,
  U32.sub(c,1),g,a,xiv(a,f)),_=>xi0())
def xlz(+d:XB,+b:U32,+c:U32,+e:U32,+a:U32,f:List<&2,X64Inst>)->List<&2,X64Inst>: em(XJcc{7,a},
  em(XCmpRR{0,2},em(XAluRR{0,0,1},gp(d,0,c,em(XJcc{7,a},em(XCmpRR{1,2},gp(d,1,b,em(XAluRI{0,2,1},
  em(Bool.pick(X64Inst,U32.is_lt(e,16),XMovRR{2,e},XLoad{2,5,e}),f)))))))))
def xl0(+d:XB,+b:U32,+c:U32,+e:U32,f:List<&2,X64Inst>)->List<&2,X64Inst>: g0(U32.is_lt(e,16),
  em(XShift{8,b,3,False{}},gp(d,b,c,f)),a=>em(XAluRR{0,b,e},a),a=>em(XAluRR{0,b,0},em(XLoad{0,5,e},
  a)))
def xo3(n:Nat,+a:U32,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match n:
    case 0n: b
    case 1n+p: xo3(p,U32.add(a,8),em(XStore{7,a,0},em(XLoad{0,6,a},b)))
def xqo(bk:Xj,+c:XB,+f:U32,p:List<&2,X64Inst>)->XA:
  match bk:
    case Xj{1,+e,+r,+g,+h,_,_,+q,+j}:
      +b=f
      +i=U32.add(f,3)
      a4=em(XLabel{b},em(XJmp{r},em(XJcc{5,i},em(XAluRI{1,2,1},em(XAluRI{0,7,8},em(XStore{7,0,0},
        em(XLabel{i},em(XJcc{4,r},em(XTestRR{2,2},em(XLabel{U32.add(f,2)},em(XJcc{5,U32.add(f,1)},
        em(XAluRI{1,1,1},em(XAluRI{0,7,64},xam(False{},8n,0,em(XLabel{U32.add(f,1)},em(XJcc{4,
        U32.add(f,2)},em(XTestRR{1,1},em(XShift{9,1,3,False{}},em(XAluRI{5,2,7},em(XMovRR{2,1},gp(c,
        1,e,g0(q,xl0(c,7,h,xac(True{},c,g),xlz(c,e,h,xac(False{},c,g),b,p)),a=>em(Bool.pick(X64Inst,
        U32.is_zero(j),XAluRR{7,0,0},XMovRI32{0,j}),a),a=>gp(c,0,j,a)))))))))))))))))))))))
      XA{a4,U32.add(f,4),Nil{}}
    case Xj{2,+e,+r,+g,+h,+l,+m,_,_}:
      +b=f
      z=em(XLabel{b},em(XJmp{r},em(XJcc{5,U32.add(f,3)},em(XAluRI{1,2,1},em(XAluRI{0,7,8},em(XAluRI{
        0,6,8},em(XStore{7,0,0},em(XLoad{0,6,0},em(XLabel{U32.add(f,3)},em(XJcc{4,r},em(XTestRR{2,
        2},em(XLabel{U32.add(f,2)},em(XJcc{5,U32.add(f,1)},em(XAluRI{1,1,1},em(XAluRI{0,7,32},
        em(XAluRI{0,6,32},xo3(4n,0,em(XLabel{U32.add(f,1)},em(XJcc{4,U32.add(f,2)},em(XTestRR{1,1},
        em(XShift{9,1,2,False{}},em(XAluRI{5,2,3},em(XMovRR{2,1},gp(c,1,e,xl0(c,7,h,xac(True{},c,g),
        xl0(c,6,m,xac(True{},c,l),xlz(c,e,h,xac(False{},c,g),b,xlz(c,e,m,xac(False{},c,l),b,
        p))))))))))))))))))))))))))))
      XA{z,U32.add(f,4),Nil{}}
    case _: XA{p,f,Nil{}}
def xi2(+t:XP,+f:U32,+b:XB,+a:RaVec<String>,+u:RaVec<U32>,+v:Nat,+d:U32,+e:List<&2,IrBlock>,+c:Bool,
  +i:U32,+m:Bool,+o:Bool,+p:Bool,+w:U32,+x:U32,+y:U32,q:XH,r:XH,s:XH,z:List<&2,X64Inst>,h:XA)->XA:
  XA{j,k,_}=h
  +g=String.append("$v8a.",xai(a,d))
  xiz(t,f,g,b,a,u,v,e,c,i,m,o,p,z,xlx(U32.is_zero(f),t,b,g,k,xeu(b,y,s,65536,xeu(b,x,r,65536,xeu(b,
    w,q,65536,j)))))
def xi3(j:Bool,+e:XB,+f:RaVec<String>,+uc:RaVec<U32>,+m:Nat,+c:U32,+d:U32,+rm:RaVec<U32>,+b:List<&2,
  IrBlock>,s:XA)->XA:
  match j:
    case False{}: xjj(e,xan(e,f,uc,xqe(xj4(1,0,b,Nil{}),e,m,b),xel(b),b,0n,s))
    case True{}:
      XB{_,_,_,_,_,_,_,_,_,_,XI{_,_,_,_,+y,XL{+h0,+d0,+m0,s0},XL{+z,+d1,+x,s1},XL{+h2,+d2,+m2,s2},
        a2,_,_,+g,_,_,XG{_,_,_,_,+q,+a3,+k,+l,_},_}}=e
      XA{a0,l0,c0}=s
      +pn=Bool.pick(U32,U32.is_ne(q,0),U32.sub(q,1),0)
      +t=xbv(h0,m,g,y,c,d,l,k,pn,b)
      +u=xbv(z,m,g,y,c,d,l,k,pn,b)
      +v=xbv(h2,m,g,y,c,d,l,k,pn,b)
      +w=xfk(u)
      +o=Bool.pick(U32,Bool.and(Bool.not(w),Bool.and(Bool.and(U32.is_ne(z,0),U32.is_zero(h2)),
        Bool.and(U32.is_lt(d0,16),Bool.and(U32.is_lt(d1,16),U32.is_ge(x,16))))),x,0)
      +va=xhh(c,"",d,0,m,g,b)
      +p=xpx(va)
      xi2(va,p,e,f,uc,m,c,b,Bool.and(U32.is_ne(o,0),xat(c,rm,m,b,Nil{},0)),o,xfk(t),w,xfk(v),m0,x,
        m2,t,u,v,c0,xqo(Bool.pick(Xj,U32.is_zero(p),xpy(e,m,c,d,g,q,a3,k,l,b),xi0()),e,l0,opt_foldl(
        ~XL,~U32,~List<&2,X64Inst>,~(ls=>h=>a=>xdr(h,ls,a)),65536,a2,xdr(XL{h2,d2,m2,s2},65536,
        xdr(XL{z,d1,x,s1},65536,xdr(XL{h0,d0,m0,s0},65536,a0))))))
type XX is Data:
  XX{ok:Bool,scrut:U32,tag:U32,tgt:U32,nxt:U32,pre:List<&2,IrOp>}
def xka(+c:XB,+p:Nat,+q:RaVec<U32>,+d:U32,+j:U32,+k:U32,+m:U32,+a:U32,+l:U32,+r:U32,e:List<&2,
  IrOp>)->XX:
  +g=hd(c,RVEmpty{},r)
  +h=hd(c,RVEmpty{},l)
  +b=Bool.and(U32.is_ne(g,0),U32.is_zero(h))
  +s=Bool.and(Bool.and(U32.is_eq(m,d),Bool.and(U32.is_eq(fc(p,m,q),1),Bool.or(U32.is_zero(a),
    U32.is_eq(a,1)))),Bool.or(b,Bool.and(U32.is_ne(h,0),U32.is_zero(g))))
  +o=U32.is_zero(a)
  XX{s,Bool.pick(U32,b,l,r),U32.sub(Bool.pick(U32,b,g,h),1),Bool.pick(U32,o,j,k),Bool.pick(U32,o,k,
    j),e}
def xml(+b:XB,+j:Nat,+k:RaVec<U32>,+d:List<&2,IrOp>,e:List<&2,IrOp>,+c:U32,+f:U32,+g:U32)->XX:
  match e:
    case Con{ICmp{+i,h,l,r},a}: xbi(List<&2,IrOp>,XX,U32.is_eq(i,c),a,m=>xka(b,j,k,c,f,g,i,h,l,r,
      b5k_list_rev(IrOp,m)),_=>XX{U32.is_zero(hd(b,RVEmpty{},c)),c,0,g,f,d})
    case _: XX{U32.is_zero(hd(b,RVEmpty{},c)),c,0,g,f,d}
def xe8(+c:Nat,+e:RaVec<U32>,+l:U32,+r:U32,b:List<&2,IrOp>)->Bool:
  match b:
    case Nil{}: True{}
    case Con{IConst{+d,_},t}: Bool.pick(Bool,Bool.and(U32.is_eq(fc(c,d,e),1),Bool.or(U32.is_eq(d,l),
      U32.is_eq(d,r))),xe8(c,e,l,r,t),False{})
    case _: False{}
def xoa(b:Bool,+a:U32,g:XX)->XX:
  XX{c,+h,d,e,f,_}=g
  XX{Bool.and(b,Bool.and(c,U32.is_eq(h,a))),a,d,e,f,Nil{}}
def xob(+d:XB,+g:Nat,+h:RaVec<U32>,+a:U32,e:List<&2,IrOp>,+c:U32,+i:U32,+j:U32)->XX:
  match e:
    case Nil{}: XX{U32.is_eq(c,a),a,0,j,i,Nil{}}
    case Con{ICmp{k,f,+l,+r},b}: xoa(xe8(g,h,l,r,b),a,xka(d,g,h,c,i,j,k,f,l,r,Nil{}))
    case _: XX{False{},0,0,0,0,Nil{}}
def xo4(+b:XB,+e:Nat,+f:RaVec<U32>,+a:U32,g:Maybe<&2,IrBlock>)->XX:
  match g:
    case Some{IrBlock{_,d,TBr{c,h,i}}}: xob(b,e,f,a,b5k_list_rev(IrOp,d),c,h,i)
    case _: XX{False{},0,0,0,0,Nil{}}
def xhj(a:Maybe<&2,IrBlock>)->Bool:
  match a:
    case Some{IrBlock{_,Nil{},TJmp{_}}}: True{}
    case Some{IrBlock{_,Con{IConst{_,_},Nil{}},TJmp{_}}}: True{}
    case Some{IrBlock{_,Con{IFlt{_,_},Nil{}},TJmp{_}}}: True{}
    case _: False{}
type Xg is Data:
  Xg{arms:List<&2,IrSwitchArm>,def_blk:U32,n:U32,nt:Bool,skip:RaVec<Bool>}
type Xu is Data:
  Xu{st:Xg,cur:U32,cont:Bool}
def xkw(i:XX,+j:RaVec<Maybe<&2,IrBlock>>,+a:U32,k:Xg)->Xu:
  match i k:
    case XX{False{},_,_,_,_,_} Xg{f,_,g,b,c}: Xu{Xg{f,a,g,b,c},a,False{}}
    case XX{True{},_,h,+d,+e,_} Xg{f,_,g,b,c}: Xu{Xg{Con{IrArm{h,d},f},e,U32.add(g,1),Bool.or(b,
      Bool.not(xhj(ra_vec_get(Maybe<&2,IrBlock>,9n,None{},d,j)))),xbc(9n,a,c)},e,True{}}
def xhk(e:Nat,+f:XB,+o:Nat,+q:RaVec<U32>,+b:RaVec<U32>,+i:RaVec<Maybe<&2,IrBlock>>,+g:U32,+c:U32,
  j:Xu)->Xg:
  match e j:
    case 0n Xu{k,_,_}: k
    case _ Xu{k,_,False{}}: k
    case 1n+p Xu{Xg{h,_,n,r,+d},+a,True{}}: xbi(Xg,Xg,Bool.and(U32.is_ne(a,g),Bool.and(U32.is_eq(fc(
      9n,a,b),1),Bool.not(xbk(9n,a,d)))),Xg{h,a,n,r,d},m=>xhk(p,f,o,q,b,i,g,c,xkw(xo4(f,o,q,c,
      ra_vec_get(Maybe<&2,IrBlock>,9n,None{},a,i)),i,a,m)),m=>m)
type XS is Data:
  XS{rev:List<&2,IrBlock>,skip:RaVec<Bool>}
def xl1(+n:U32,+b:U32,+c:U32)->Bool: Bool.and(U32.is_ge(n,5),Bool.and(U32.is_le(b,2147483647),
  Bool.and(U32.is_le(b,c),Bool.and(U32.is_le(U32.add(U32.sub(c,b),1),256),U32.is_ge(U32.mul(n,2),
  U32.add(U32.sub(c,b),1))))))
def xpz(+j:U32,+h:List<&2,IrOp>,+c:U32,+k:U32,+l:U32,+d:U32,f:List<&2,IrOp>,m:List<&2,IrBlock>,
  g:RaVec<Bool>,o:Xg)->XS:
  Xg{+b,a,+n,+p,e}=o
  xbi(List<&2,IrBlock>,XS,Bool.and(p,ra_un_pair(U32,U32,Bool,xeq(b,4294967295,0),r=>s=>xl1(n,r,s))),
    m,i=>XS{Con{IrBlock{j,f,TSwitch{d,b5k_list_rev(IrSwitchArm,b),a}},i},e},i=>XS{Con{IrBlock{j,h,
    TBr{c,k,l}},i},g})
def xo5(+j:XB,+t:Nat,+u:RaVec<U32>,+f:RaVec<U32>,+q:RaVec<Maybe<&2,IrBlock>>,+k:U32,+g:List<&2,
  IrOp>,+c:U32,+r:U32,+s:U32,l:List<&2,IrBlock>,+a:RaVec<Bool>,v:XX)->XS:
  XX{m,+b,h,+d,+e,i}=v
  xbi(List<&2,IrBlock>,XS,m,l,p=>xpz(k,g,c,r,s,b,i,p,a,xhk(256n,j,t,u,f,q,k,b,Xu{Xg{Con{IrArm{h,d},
    Nil{}},e,1,Bool.not(xhj(ra_vec_get(Maybe<&2,IrBlock>,9n,None{},d,q))),a},e,True{}})),p=>XS{Con{
    IrBlock{k,g,TBr{c,r,s}},p},a})
def xp0(+h:XB,+k:Nat,+l:RaVec<U32>,+g:RaVec<U32>,+p:RaVec<Maybe<&2,IrBlock>>,+m:U32,i:List<&2,IrOp>,
  b:IrTerm,o:List<&2,IrBlock>,d:RaVec<Bool>)->XS:
  match b:
    case TBr{c,q,r}:
      +a=i
      +j=c
      +e=q
      +f=r
      xo5(h,k,l,g,p,m,a,j,e,f,o,d,xml(h,k,l,a,b5k_list_rev(IrOp,a),j,e,f))
    case _: XS{Con{IrBlock{m,i,b},o},d}
def xkb(+c:XB,+i:Nat,+j:RaVec<U32>,+a:RaVec<U32>,+k:RaVec<Maybe<&2,IrBlock>>,d:List<&2,IrBlock>,
  l:XS)->XS:
  match d l:
    case Nil{} _: l
    case Con{IrBlock{+m,f,e},t} XS{g,+b}: xkb(c,i,j,a,k,t,xbi(List<&2,IrBlock>,XS,xbk(9n,m,b),g,h=>
      XS{h,b},h=>xp0(c,i,j,a,k,m,f,e,h,b)))
def xhl(+b:RaVec<Bool>,c:List<&2,IrBlock>,d:List<&2,IrBlock>)->List<&2,IrBlock>:
  match c:
    case Nil{}: d
    case Con{IrBlock{+g,f,e},t}: xhl(b,t,xbi(List<&2,IrBlock>,List<&2,IrBlock>,xbk(9n,g,b),d,a=>a,
      a=>Con{IrBlock{g,f,e},a}))
def xo6(c:XS)->List<&2,IrBlock>:
  XS{b,a}=c
  xhl(a,b,Nil{})
def xkc(a:List<&2,IrBlock>,m:RaVec<Maybe<&2,IrBlock>>)->RaVec<Maybe<&2,IrBlock>>:
  match a:
    case Nil{}: m
    case Con{IrBlock{+c,b,d},t}: xkc(t,ra_vec_set(Maybe<&2,IrBlock>,9n,c,Some{IrBlock{c,b,d}},m))
def xkx(a:Bool,+d:XB,+e:Nat,+f:RaVec<U32>,c:List<&2,IrBlock>)->List<&2,IrBlock>:
  match a:
    case False{}: c
    case True{}:
      +b=c
      xo6(xkb(d,e,f,xel(b),xkc(b,RVEmpty{}),b,XS{Nil{},RVEmpty{}}))
def xcn(a:Bool,+e:XB,+b:RaVec<String>,+h:RaVec<U32>,+i:Nat,+c:U32,+f:U32,+j:RaVec<U32>,d:List<&2,
  IrBlock>,g:XA)->XA: xi3(a,e,b,h,i,c,f,j,xkx(xbh(e),e,i,h,xjl(d)),g)
def xmn(a:XB)->XB:
  XB{c,d,e,f,g,h,i,j,k,l,XI{m,o,p,q,r,s,t,u,b,v,w,x,y,z,hm,_}}=a
  XB{c,d,e,f,g,h,i,j,k,l,XI{m,o,p,q,r,s,t,u,b,v,w,x,y,z,hm,Xp{0,RVEmpty{}}}}
def xi4(+d:Bool,+m:XB,+e:RaVec<String>,+b:U32,+c:String,+a:U32,+i:U32,+s:RaVec<U32>,+t:Nat,
  +u:RaVec<U32>,+f:List<&2,IrBlock>,o:XA,+q:String,+r:String,v:XA,p:List<&2,X64Fn>)->List<&2,X64Fn>:
  XA{g,+l,j}=v
  h: X64Fn=X64Fn{r,False{},b5k_list_rev(X64Inst,xav(XA{g,l,xdi(c,a,i,l,em(XLabel{2147614718},j))}))}
  k=em(XLabel{2147614718},em(XRet{},em(XAddRsp{8},em(XCallSym{r},em(XSubRsp{8},xfg(U32.to_nat(a),0,
    i,2147614718,Nil{}))))))
  Con{X64Fn{String.append("$direct.",c),True{},b5k_list_rev(X64Inst,xdi(c,a,i,1,k))},Con{h,
    Con{X64Fn{q,False{},b5k_list_rev(X64Inst,xav(xcn(d,m,ra_vec_set(String,9n,b,q,e),s,t,b,a,u,f,
    o)))},p}}}
def xky(l:Bool,g:Bool,+b:Bool,+i:XB,+c:RaVec<String>,+a:U32,+e:String,+f:U32,+m:U32,+o:RaVec<U32>,
  +p:Nat,+q:RaVec<U32>,+d:List<&2,IrBlock>,j:XA,h:XA,k:List<&2,X64Fn>)->List<&2,X64Fn>:
  match l g:
    case False{} _: Con{X64Fn{String.append("$direct.",e),True{},b5k_list_rev(X64Inst,xav(xcn(b,i,c,
      o,p,a,f,q,d,j)))},k}
    case True{} False{}:
      +r=String.append("$bor.",e)
      Con{X64Fn{String.append("$direct.",e),True{},b5k_list_rev(X64Inst,xdi(e,f,m,1,Nil{}))},
        Con{X64Fn{r,False{},b5k_list_rev(X64Inst,xav(xcn(b,i,ra_vec_set(String,9n,a,r,c),o,p,a,f,q,
        d,j)))},k}}
    case True{} True{}:
      +s=String.append("$own.",e)
      xi4(b,i,c,a,e,f,m,o,p,q,d,j,String.append("$bor.",e),s,xcn(b,xmn(i),ra_vec_set(String,9n,a,s,
        c),o,p,a,f,q,d,h),k)
def xp1(a:IrOp,m:U32)->U32:
  match a:
    case IAlloca{_,w}: U32.max(m,w)
    case _: m
def xkd(+c:Nat,+a:U32,f:List<&2,U32>,+d:RaVec<U32>,+b:RaVec<U32>,+e:RaVec<Bool>)->List<&2,U32>:
  match f:
    case Nil{}: Nil{}
    case Con{+r,t}: xha(xlp(c,U32.to_nat(a),0,r,4294967295,d,b,e),r,xkd(c,a,t,d,b,e))
def xo7(i:XQ,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  XQ{+g,c,d,+h,e,f}=i
  vh(U32.is_ne(h,0),vh(U32.is_ne(g,0),b,a=>xd2(g,c,d,a)),a=>xd2(h,e,f,a))
def xo8(e:Bool,+c:XB,r:U32,s:XU,f:U32,+a:U32)->XA:
  match e:
    case False{}: XA{Nil{},2147483648,Nil{}}
    case True{}:
      XB{_,_,_,_,t,+p,+q,d,u,_,XI{b,_,_,_,_,i,j,k,l,_,_,_,_,_,XG{m,+g,o,+h,_,_,_,_,v},_}}=c
      xen(c,Con{i,Con{j,Con{k,l}}},XA{xo7(v,vx(U32.is_ne(h,0),XMovRI32{h,o},vx(U32.is_ne(g,0),
        XMovRI32{g,m},xcr(c,U32.to_nat(a),0,vx(U32.is_ge(a,5),XMovRR{7,9},vx(U32.is_ge(a,4),XMovRR{
        0,8},xis(b,r,s,f,a,u,d,t,U32.is_ne(p,0),U32.is_ne(q,0),p,q))))))),2147483648,Nil{}})
type XO is Data:
  XO{r:U32,ce:List<&2,U32>,cs:List<&2,U32>}
def xhm(a:Bool,b:Bool,+c:List<&2,U32>,+d:List<&2,U32>)->XO:
  +r=xj5(a,b,c,d)
  XO{r,xha(Bool.and(U32.is_ne(r,0),Bool.not(xg3(r))),r,c),xha(xg3(r),r,d)}
type XW is Data:
  XW{dp:U32,mk:U32,b:U32}
def xh0(+d:U32,+a:U32,+c:U32,+b:U32)->XW:
  +e=Bool.pick(U32,Bool.and(U32.is_ne(d,0),U32.is_zero(a)),U32.add(b,8),b)
  +f=Bool.pick(U32,Bool.and(U32.is_ne(d,0),U32.is_zero(c)),U32.add(e,8),e)
  XW{Bool.pick(U32,U32.is_ne(a,0),a,Bool.pick(U32,U32.is_ne(d,0),U32.sub(0,e),0)),Bool.pick(U32,
    U32.is_ne(c,0),c,Bool.pick(U32,U32.is_ne(d,0),U32.sub(0,f),0)),f}
def xgq(-R:Type,p:XO,k:U32->List<&2,U32>->List<&2,U32>->R)->R:
  XO{r,a,b}=p
  k(r,a,b)
def xoc(-R:Type,h:XW,k:U32->U32->U32->R)->R:
  XW{a,c,b}=h
  k(a,c,b)
type XAB is Data:
  XAB{hr0:U32,hr1:U32,lr0:U32,lr1:U32}
type X5 is Data:
  X5{hrs:XAB,ce:List<&2,U32>,cs:List<&2,U32>}
type Xv is Data:
  Xv{dp0:U32,dp1:U32,dp2:U32,mk0:U32,mk1:U32,mk2:U32,hrs:XAB,mr:U32,ce:List<&2,U32>,rm1:RaVec<U32>,
    sc1:U32}
def xqp(+e:U32,+f:U32,+g:U32,+h:U32,+i:U32,+j:U32,+s:U32,+k:U32,+c:Bool,+q:Nat,+r:U32,+a:RaVec<U32>,
  +l:U32,d:X5)->Xv:
  X5{m,o,p}=d
  xgq(Xv,xhm(Bool.and(c,Bool.and(U32.is_ne(k,0),U32.is_ge(fc(q,r,a),100))),c,o,p),+b=>t=>_=>Xv{e,f,
    g,h,i,j,m,s,t,Bool.pick(RaVec<U32>,U32.is_ne(b,0),y2(q,r,b,a),a),l})
def xqq(+h:U32,+i:U32,+j:U32,+k:U32,+um:Bool,+a:Bool,+l:U32,hm:XG,+b:Bool,+vd:Nat,+pn:U32,
  +e:RaVec<U32>,m:U32,p1:XO,p2:XO)->Xv:
  XG{+o,_,+p,_,+q,_,_,_,+c}=hm
  XO{r,_,_}=p1
  XO{s,+d,+f}=p2
  +t=Bool.pick(U32,Bool.and(um,a),xb8(d),l)
  xqp(h,i,j,k,r,s,t,q,b,vd,pn,e,m,xgq(X5,xhm(U32.is_ne(o,0),b,xha(Bool.and(a,U32.is_ne(t,0)),t,d),
    f),x=>y=>z=>xgq(X5,xhm(U32.is_ne(p,0),b,y,z),a0=>a1=>a2=>xgq(X5,xhm(U32.is_ne(xms(c),0),b,a1,
    a2),a3=>a4=>a5=>xgq(X5,xhm(U32.is_ne(xmt(c),0),b,a4,a5),a6=>a7=>a8=>X5{XAB{x,a0,a3,a6},a7,
    a8})))))
def xqr(+e:U32,+a0:U32,+a1:U32,+hm:XG,+um:Bool,+g:Bool,+a2:U32,+j:Bool,+q:Bool,+r:Nat,+o:U32,+p:U32,
  +k:U32,+z:RaVec<U32>,+sc:U32,+s:RaVec<U32>,+cm:RaVec<Bool>,+ao:RaVec<U32>,+a:List<&2,IrBlock>,
  p0:XO,p1:XO,p2:XO)->Xv:
  XG{_,_,_,_,+t,_,+a4,+a5,_}=hm
  XO{+u,_,_}=p0
  XO{+v,_,_}=p1
  XO{+w,+l,+m}=p2
  +pn=Bool.pick(U32,U32.is_ne(t,0),U32.sub(t,1),0)
  +b=Bool.and(Bool.and(q,U32.is_ne(e,0)),Bool.and(U32.is_le(b5k_list_len(IrBlock,a),160),xfk(xbv(e,
    r,s,ao,k,p,a5,a4,pn,a))))
  +c=xj5(Bool.and(U32.is_ne(e,0),Bool.not(b)),Bool.and(j,U32.is_ne(u,0)),l,m)
  +i=Bool.pick(U32,Bool.and(q,Bool.and(Bool.not(b),Bool.and(U32.is_ne(e,0),Bool.and(U32.is_lt(e,
    65536),U32.is_zero(c))))),fc(r,U32.sub(e,1),z),100)
  +d=Bool.and(zv(i),Bool.not(xlp(r,U32.to_nat(o),0,i,U32.sub(e,1),z,s,cm)))
  +f=Bool.pick(U32,d,i,c)
  xgq(Xv,xhm(U32.is_ne(a0,0),Bool.and(j,U32.is_ne(v,0)),xha(Bool.and(U32.is_ne(f,0),Bool.and(
    Bool.not(d),Bool.not(xg3(f)))),f,l),xha(xg3(f),f,m)),a9=>y=>aa=>xqq(u,v,w,f,um,g,a2,hm,j,r,pn,
    Bool.pick(RaVec<U32>,d,y2(r,U32.sub(e,1),U32.add(100,sc),z),z),Bool.pick(U32,d,U32.add(sc,1),
    sc),XO{a9,Nil{},Nil{}},xhm(U32.is_ne(a1,0),Bool.and(j,U32.is_ne(w,0)),y,aa)))
type Xs is Data:
  Xs{hax:List<&2,XL>,b:U32}
def xke(e:List<&2,XL>,+b:U32,a:List<&2,XL>)->Xs:
  match e:
    case Nil{}: Xs{a,b}
    case Con{XL{f,_,_,g},t}:
      +d=U32.add(U32.add(b,8),8)
      xke(t,d,Con{XL{f,U32.sub(0,U32.add(b,8)),U32.sub(0,d),g},a})
def xkf(f:List<&2,XL>,+b:Nat,+c:RaVec<Bool>,+d:RaVec<U32>,+a:List<&2,IrBlock>)->List<&2,XL>:
  match f:
    case Nil{}: Nil{}
    case Con{XL{+e,g,h,i},t}: Con{XL{e,g,h,Bool.or(i,low_if(Bool,False{},_=>False{},_=>xgk(b,c,d,e,
      a,Nil{})))},xkf(t,b,c,d,a)}
def xmo(+i:Bool,+af:RaVec<String>,a5:U32,bp:X64R2Scan,+f:U32,+b6:String,+d:U32,+av:U32,+a:List<&2,
  IrBlock>,+vd:Nat,+br:RaVec<U32>,+a9:RaVec<U32>,nf:Bool,+bs:Bool,+as:Bool,+ao:RaVec<U32>,hp:Xd,
  hm:XG,bt:Xp,uc:RaVec<U32>,b7:XK,+um:Bool,r1:Xv,a0:XW,a1:XW,a2:XW,ax:Xs,bv:List<&2,
  X64Fn>)->List<&2,X64Fn>:
  X64R2Scan{+b8,bw}=bp
  Xd{+a6,ag,+aa,ah,+ac,aj,_}=hp
  XG{+by,_,+c0,_,+c1,c2,+c3,+c4,c5}=hm
  Xp{+p,c6}=bt
  XK{hu,+cm}=b7
  Xv{_,_,_,_,_,_,ca,+mr,+ce,+al,+b9}=r1
  XAB{+ba,+bb,+bc,+bd}=ca
  XW{+u,+v,_}=a0
  XW{+w,+x,_}=a1
  XW{+y,+z,_}=a2
  Xs{be,+b1}=ax
  +am: XQ=xkl(c5,bc,bd)
  +a7=U32.and(p,255)
  +g=Bool.and(U32.is_ne(U32.and(p,65536),0),Bool.and(U32.is_le(d,5),U32.is_le(b5k_list_len(IrBlock,
    a),32)))
  +j=fc(8n,f,b8)
  +bf=fc(8n,f,bw)
  +k=b5k_u32_list_len(ce)
  +e=U32.mul(U32.add(k,1),8)
  +b3=Bool.pick(U32,U32.is_ne(bf,0),U32.add(b1,16),b1)
  +aw=low_if(U32,Bool.or(i,as),_=>opt_foldl0(~IrBlock,~U32,~(b=>m=>opt_un_blk(U32,b,_=>bk=>_=>
    opt_foldl0(~IrOp,~U32,~xp1,bk,m))),a,0),_=>0)
  +c=Bool.and(Bool.and(Bool.and(U32.is_le(d,5),U32.is_zero(b9)),Bool.and(Bool.not(um),Bool.and(
    U32.is_zero(a6),Bool.not(nf)))),Bool.not(xdh(XB{True{},al,vd,0,0,0,0,0,Nil{},0,xe9()},a)))
  +nu=low_if(RaVec<Bool>,Bool.and(i,Bool.or(as,um)),_=>xm9(vd,d,f,ao,xgh(vd,a,Nil{},RVEmpty{}),a,
    Nil{},TJmp{0},RVEmpty{}),_=>RVEmpty{})
  +q=Bool.or(ag,low_if(Bool,U32.is_zero(a6),_=>False{},_=>xgk(vd,nu,ao,a6,a,Nil{})))
  +r=Bool.or(ah,low_if(Bool,U32.is_zero(aa),_=>False{},_=>xgk(vd,nu,ao,aa,a,Nil{})))
  +s=Bool.or(aj,low_if(Bool,U32.is_zero(ac),_=>False{},_=>xgk(vd,nu,ao,ac,a,Nil{})))
  +at=xkf(be,vd,nu,ao,a)
  +b4: XB=XB{True{},al,vd,U32.add(b3,8),U32.sub(0,e),mr,Bool.pick(U32,Bool.and(um,Bool.not(
    U32.is_ne(mr,0))),U32.sub(0,Bool.pick(U32,Bool.and(um,Bool.not(U32.is_ne(mr,0))),U32.add(e,8),
    e)),0),U32.sub(x64_align16(U32.add(U32.add(b3,U32.add(U32.mul(xgf(a,U32.max(16,d)),8),Bool.pick(
    U32,U32.is_zero(aw),0,U32.add(256,x64_align16(U32.mul(aw,8)))))),U32.mul(b9,8))),U32.mul(k,8)),
    ce,a5,XI{c,hu,a9,nu,ao,XL{a6,u,v,q},XL{aa,w,x,r},XL{ac,y,z,s},at,False{},0,br,cm,X0{U32.or(
    U32.or(U32.or(Bool.pick(U32,c,0,xit(vd,U32.to_nat(av),0,al,0)),Bool.pick(U32,Bool.or(Bool.or(
    Bool.or(xg3(ba),xg3(bb)),Bool.or(xg3(bc),xg3(bd))),Bool.or(Bool.and(U32.is_ne(a6,0),Bool.or(xg3(
    u),xg3(v))),Bool.or(Bool.and(U32.is_ne(aa,0),Bool.or(xg3(w),xg3(x))),Bool.and(U32.is_ne(ac,0),
    Bool.or(xg3(y),xg3(z)))))),2,0)),Bool.pick(U32,Bool.and(c,Bool.and(U32.is_ge(xfh(a,0),5),
    Bool.and(U32.is_zero(j),U32.is_zero(a7)))),8,0)),Bool.pick(U32,i,0,16)),b8,f,j,bf,Bool.pick(U32,
    U32.is_ne(bf,0),U32.sub(0,U32.add(b1,8)),0),Bool.pick(U32,U32.is_ne(bf,0),U32.sub(0,b3),0)},
    XG{by,ba,c0,bb,c1,c2,c3,c4,am},Xp{a7,c6}}}
  +o=Bool.pick(U32,Bool.or(c,Bool.not(i)),0,xmj(d,a))
  +au=Bool.pick(U32,Bool.or(c,Bool.or(Bool.not(i),U32.is_ne(a7,0))),0,xna(d,a))
  +a4=Bool.pick(U32,Bool.or(c,Bool.not(g)),0,Bool.pick(U32,U32.is_ne(o,0),o,xna(d,a)))
  +ad=Bool.pick(XU,Bool.and(Bool.not(c),Bool.and(i,Bool.and(U32.is_zero(j),U32.is_zero(Bool.pick(
    U32,U32.is_ne(au,0),au,o))))),xlm(vd,d,a9,a),Xe{})
  cd=xo8(True{},b4,Bool.pick(U32,U32.is_ne(au,0),au,o),ad,0,d)
  ae=xo8(g,b4,a4,Bool.pick(XU,Bool.and(g,Bool.and(Bool.not(c),Bool.and(U32.is_zero(j),U32.is_zero(
    a4)))),ad,Xe{}),a7,d)
  xky(U32.is_ne(a7,0),g,Bool.and(Bool.and(bs,U32.is_ne(a6,0)),Bool.and(Bool.and(q,Bool.and(Bool.or(
    U32.is_zero(aa),r),Bool.and(Bool.or(U32.is_zero(ac),s),opt_alll(~XL,~U32,~(_=>h=>xho(Bool,h,_=>
    _=>sc=>sc)),0,at)))),U32.is_le(b5k_list_len(IrBlock,a),160))),b4,af,f,b6,d,a7,uc,vd,al,a,cd,ae,
    bv)
def xod(f:Bool,c:RaVec<String>,b:U32,m:X64R2Scan,d:U32,j:String,g:U32,h:U32,e:List<&2,IrBlock>,
  vd:Nat,o:RaVec<U32>,i:RaVec<U32>,nf:Bool,p:Bool,k:Bool,ao:RaVec<U32>,+hp:Xd,hm:XG,q:Xp,
  uc:RaVec<U32>,l:XK,+um:Bool,+r1:Xv,r:List<&2,X64Fn>)->List<&2,X64Fn>:
  Xd{+s,_,+t,_,+u,_,+hx}=hp
  Xv{v,w,x,y,z,a3,_,mr,ce,_,_}=r1
  +a=U32.mul(U32.add(b5k_u32_list_len(ce),1),8)
  +a0=xh0(s,v,y,Bool.pick(U32,Bool.and(um,U32.is_zero(mr)),U32.add(a,8),a))
  +a1=xoc(XW,a0,_=>_=>b1=>xh0(t,w,z,b1))
  +a2=xoc(XW,a1,_=>_=>b2=>xh0(u,x,a3,b2))
  xmo(f,c,b,m,d,j,g,h,e,vd,o,i,nf,p,k,ao,hp,hm,q,uc,l,um,r1,a0,a1,a2,xoc(Xs,a2,_=>_=>a4=>xke(hx,a4,
    Nil{})),r)
def xec(o:Bool,+i:RaVec<String>,e:U32,z:X64R2Scan,+c:U32,+s:String,+g:U32,+b:U32,+a:List<&2,
  IrBlock>,+x:RaVec<U32>,+t:Nat,+a0:List<&2,U32>,+sc:U32,+h:RaVec<U32>,p:RaVec<U32>,nf:Bool,+q:Bool,
  u:Bool,+ao:RaVec<U32>,+hp:Xd,+hm:XG,a2:Xp,uc:RaVec<U32>,+k:XK,a3:List<&2,X64Fn>)->List<&2,X64Fn>:
  Xd{+j,_,+v,_,+w,_,_}=hp
  XG{+al,_,+am,_,+an,_,+ap,+ar,+l}=hm
  XK{_,+y}=k
  +as=xmt(l)
  +um=xj4(0,0,a,Nil{})
  +m=xkd(t,b,a0,x,h,y)
  +r=Bool.pick(U32,Bool.and(um,Bool.not(Bool.and(q,U32.is_ne(j,0)))),xb8(m),0)
  +f=Bool.and(Bool.not(xj4(2,c,a,Nil{})),Bool.or(U32.is_ne(j,0),U32.is_ne(xms(l),0)))
  +p0=xhm(U32.is_ne(j,0),f,xha(U32.is_ne(r,0),r,m),xha(Bool.and(f,xlp(t,U32.to_nat(b),0,11,
    4294967295,x,h,y)),11,xha(Bool.and(f,xlp(t,U32.to_nat(b),0,10,4294967295,x,h,y)),10,Nil{})))
  +p1=xgq(XO,p0,_=>a8=>a9=>xhm(U32.is_ne(v,0),f,a8,a9))
  xod(o,i,e,z,c,s,g,b,a,t,h,p,nf,q,u,ao,hp,hm,a2,uc,k,um,xqr(j,v,w,hm,um,Bool.and(q,U32.is_ne(j,0)),
    r,f,q,t,b,g,c,x,sc,h,y,ao,a,p0,p1,xgq(XO,p1,_=>aa=>ab=>xhm(U32.is_ne(w,0),f,aa,ab))),a3)
def xo9(d:XC)->RaVec<U32>:
  XC{_,a,_,_,_,_}=d
  a
def xqi(-R:Type,h:XK,k:RaVec<Bool>->RaVec<Bool>->R)->R:
  XK{a,b}=h
  k(a,b)
def xkz(r:Bool,f:RaVec<String>,c:U32,a1:X64R2Scan,a2:Bool,ra:RegAllocRes,+i:U32,p:String,+a:U32,
  +d:U32,a3:Bool,v:Bool,+b:List<&2,IrBlock>,ds:XC,hs:XD,+j:XK,w:List<&2,X64Fn>)->List<&2,X64Fn>:
  match r a1 ra ds hs j:
    case False{} X64R2Scan{o,s} RegAllocRes{rm,+h,t,sc} XC{k,e,nf,l,+g,_} XD{ao,_,_,_,_} _:
      xec(False{},f,c,X64R2Scan{o,s},i,p,a,d,b,rm,h,t,sc,k,e,nf,l,g,ao,Xd{0,False{},0,False{},0,
      False{},Nil{}},XG{0,0,0,0,0,0,0,False{},XQ{0,0,Nil{},0,0,Nil{}}},Xp{0,RVEmpty{}},Bool.pick(
      RaVec<U32>,g,xhs(h,b,RVEmpty{}),RVEmpty{}),j,w)
    case True{} X64R2Scan{+o,s} RegAllocRes{rm,+h,t,sc} XC{+k,e,nf,+l,+g,hc} XD{ao,u,x,y,a8} XK{_,
      cm}:
      +uc=xhs(h,b,RVEmpty{})
      +q=u
      +z=x
      +a0=y
      +wr=a8
      hm: XG=low_if(XG,l,_=>xqh(XG,xnv(h,a,k,cm,uc,b),+c1=>tb=>eb=>xc9(h,k,b,Nil{},XG{0,0,0,0,c1,tb,
        eb,Bool.and(a2,U32.is_ne(c1,0)),XQ{0,0,Nil{},0,0,Nil{}}})),_=>XG{0,0,0,0,0,0,0,False{},XQ{0,
        0,Nil{},0,0,Nil{}}})
      xec(True{},f,c,X64R2Scan{o,s},i,p,a,d,b,rm,h,t,sc,k,e,nf,l,g,ao,xjg(h,a,Bool.pick(U32,l,1,2),
        q,z,a0,wr,xiq(h,U32.to_nat(a),0,Bool.pick(U32,l,1,2),q,z,a0,wr,0,0,False{},0,0,False{},0,0,
        False{})),hm,low_if(Xp,Bool.and(Bool.and(hc,Bool.and(Bool.and(Bool.not(a3),Bool.not(v)),
        Bool.and(U32.is_gt(a,0),Bool.and(U32.is_le(a,8),U32.is_zero(fc(8n,i,o)))))),xj4(3,i,b,
        Nil{})),_=>xku(h,d,i,b,xj8(h,a,b,Nil{},xj8(h,a,b,Nil{},XY{xhu(True{},h,U32.to_nat(a),0,
        RVEmpty{}),RVEmpty{}}))),_=>Xp{0,RVEmpty{}}),uc,j,w)
def xjn(+d:Bool,e:RaVec<String>,c:U32,m:X64R2Scan,o:Bool,+s:RegAllocRes,+h:U32,i:String,+a:U32,
  f:U32,p:Bool,j:Bool,+b:List<&2,IrBlock>,+t:XC,q:List<&2,X64Fn>)->List<&2,X64Fn>:
  RegAllocRes{_,+l,_,_}=s
  XC{r,g,_,_,k,_}=t
  xkz(d,e,c,m,o,s,h,i,a,f,p,j,b,t,low_if(XD,Bool.and(d,k),_=>xip(l,a,h,g,b,XD{xe3(3n,l,a,b,
    xhu(False{},l,U32.to_nat(a),0,RVEmpty{})),RVEmpty{},RVEmpty{},RVEmpty{},RVEmpty{}}),_=>
    XD{RVEmpty{},RVEmpty{},RVEmpty{},RVEmpty{},RVEmpty{}}),xns(l,r,b,XK{RVEmpty{},RVEmpty{}}),q)
def xjo(g:Bool,d:RaVec<String>,c:U32,l:X64R2Scan,m:Bool,+q:RegAllocRes,f:IrFn,o:List<&2,X64Fn>)->
  List<&2,X64Fn>:
  RegAllocRes{_,+r,_,_}=q
  IrFn{+h,j,+a,i,_,p,k,+b}=f
  +e=Bool.pick(List<&2,IrBlock>,U32.is_le(a,64),opt_self_tc_blks(h,a,b),b)
  xjn(g,d,c,l,m,q,h,j,a,i,p,k,e,xgg(r,a,h,e,XC{RVEmpty{},RVEmpty{},False{},False{},False{},False{
    }}),o)
def xdk(n:Nat,+a:U32,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match n:
    case 0n: b
    case 1n+p: xdk(p,U32.add(a,1),em(XLoad{xfb(a),7,U32.add(40,U32.mul(a,8))},b))
def xp4(b:Bool,+c:U32,d:String,e:List<&2,X64Inst>)->List<&2,X64Inst>:
  match b:
    case False{}: em(XCallSym{d},xdk(U32.to_nat(c),0,e))
    case True{}:
      +f=U32.is_eq(U32.and(U32.sub(c,5),1),1)
      em(XAddRsp{U32.mul(U32.add(U32.sub(c,5),Bool.to_u32(f)),8)},em(XCallSym{d},xdk(5n,0,
        xcw(U32.to_nat(U32.sub(c,5)),7,U32.sub(c,1),40,vx(f,XSubRsp{8},e)))))
def x64_make_seg_wrapper(f:IrFn)->X64Fn:
  match f:
    case IrFn{c,b,+a,_,_,_,_,_}:
      h=em(XRet{},em(XPop{5},em(XMovRR{4,5},em(XCallSym{"p111_rt_return"},em(XMovRI32{2,1},
        em(XMovRR{6,4},em(XLoad{7,5,U32.sub(0,8)},em(XStore{4,0,0},xp4(U32.is_gt(a,5),a,
        String.append("$direct.",b),em(XStore{5,U32.sub(0,8),7},em(XSubRsp{32},em(XMovRR{5,4},
        em(XPush{5},Nil{})))))))))))))
      X64Fn{x64_seg_sym(c),True{},b5k_list_rev(X64Inst,h)}
def x64_make_apply_stub()->X64Fn:
  j=em(XRet{},em(XPop{5},em(XMovRR{4,5},em(XLoad{0,7,40},em(XLoad{7,5,U32.sub(0,8)},em(XCallReg{0},
    em(XLoad{7,5,U32.sub(0,8)},em(XLoad{0,8,0},em(XAluRR{0,8,0},em(XLeaRip{8,"p111_segments"},
    em(XShift{8,0,3,False{}},em(XLoad{0,5,U32.sub(0,32)},em(XStore{7,16,0},em(XAluRI{0,0,8},
    em(XLoad{0,7,16},em(XStore{2,0,0},em(XLoad{0,5,U32.sub(0,24)},em(XLabel{2},em(XJmp{1},em(XAluRI{
    0,1,1},em(XAluRI{0,2,8},em(XAluRI{0,8,8},em(XStore{2,0,0},em(XLoad{0,8,0},em(XJcc{3,2},
    em(XCmpRR{1,9},em(XLabel{1},em(XMovRI32{1,0},em(XAluRI{0,2,40},em(XMovRR{2,7},em(XAluRR{0,8,1},
    em(XLoad{8,7,0},em(XShift{8,1,3,False{}},em(XShift{9,1,24,False{}},em(XShift{8,1,24,False{}},
    em(XLoad{1,5,U32.sub(0,16)},em(XAluRI{1,9,1},em(XAluRI{5,9,255},em(XLoad{9,8,0},em(XAluRR{0,8,
    0},em(XLeaRip{8,"p111_fid_arity"},em(XStore{5,U32.sub(0,32),0},em(XAluRI{5,0,65535},em(XShift{9,
    0,40,False{}},em(XMovRR{0,6},em(XStore{5,U32.sub(0,24),2},em(XStore{5,U32.sub(0,16),6},
    em(XStore{5,U32.sub(0,8),7},em(XSubRsp{48},em(XMovRR{5,4},em(XPush{5},
    Nil{})))))))))))))))))))))))))))))))))))))))))))))))))))
  X64Fn{"$b5k_apply",False{},b5k_list_rev(X64Inst,j)}
def x64_make_main_stub()->X64Fn:
  a=em(XRet{},em(XPop{5},em(XCallSym{"p111_rt_main"},em(XLeaRip{2,"p111_program"},em(XMovRR{5,4},
    em(XPush{5},Nil{}))))))
  X64Fn{"main",True{},b5k_list_rev(X64Inst,a)}
def xl2(+x:U32,b:List<&2,U32>,+a:U32)->U32:
  match b:
    case Nil{}: 0
    case Con{h,t}: Bool.pick(U32,U32.is_eq(x,h),U32.add(a,1),xl2(x,t,U32.add(a,1)))
type Xc is Data:
  Xc{c1:U32,pm:U32}
def xl3(+a:U32,+b:RaVec<U32>,+v:U32)->U32: Bool.pick(U32,U32.is_eq(fc(8n,v,b),2),0,Bool.pick(U32,
  Bool.and(U32.is_lt(v,a),U32.is_lt(v,31)),U32.shln(1,U32.to_nat(v)),2147483648))
def xi5(+g:U32,+h:RaVec<U32>,+v:U32,i:List<&2,IrOp>,j:Xc)->Xc:
  match i j:
    case Con{ICtor{d,+e,Con{a,Con{b,Nil{}}}},Nil{}} Xc{+c,k}:
      +m=U32.or(k,U32.or(xl3(g,h,a),xl3(g,h,b)))
      Xc{Bool.pick(U32,Bool.and(U32.is_lt(m,2147483648),Bool.and(U32.is_eq(d,v),Bool.or(U32.is_zero(
        c),U32.is_eq(c,U32.add(e,1))))),U32.add(e,1),4294967295),m}
    case Con{ICtor{d,+e,Con{_,Con{_,Con{_,Nil{}}}}},Nil{}} Xc{+c,_}:
      +f=U32.or(65536,U32.add(e,1))
      Xc{Bool.pick(U32,Bool.and(U32.is_eq(d,v),Bool.or(U32.is_zero(c),U32.is_eq(c,f))),f,
        4294967295),0}
    case Con{_,Nil{}} _: Xc{4294967295,0}
    case Con{_,t} _: xi5(g,h,v,t,j)
    case Nil{} _: Xc{4294967295,0}
def xdt(+d:U32,+e:RaVec<U32>,+a:U32,b:List<&2,IrBlock>,f:Xc)->Xc:
  match b f:
    case Nil{} _: f
    case Con{IrBlock{_,g,TRet{v}},t} _: xdt(d,e,a,t,xi5(d,e,v,g,f))
    case Con{IrBlock{_,_,TTailCall{c,_}},t} Xc{h,i}: xdt(d,e,a,t,Xc{Bool.pick(U32,U32.is_eq(c,a),h,
      4294967295),i})
    case Con{_,t} _: xdt(d,e,a,t,f)
def xev(+e:U32,+b:Bool,+f:RaVec<U32>,d:List<&2,U32>,+c:U32)->Bool:
  match d:
    case Nil{}: True{}
    case Con{+a,t}: Bool.and(Bool.or(U32.is_zero(U32.and(e,U32.shln(1,U32.to_nat(c)))),Bool.or(
      U32.is_eq(fc(8n,a,f),2),Bool.and(b,U32.is_eq(a,c)))),xev(e,b,f,t,U32.add(c,1)))
def xre(+c:U32,e:IrOp,+b:RaVec<U32>)->RaVec<U32>:
  match e:
    case ICtor{d,a,Nil{}}: xrm(8n,c,d,a,b)
    case o: ra_vec_set_all(U32,8n,4294967295,opt_op_dsts(o),b)
def xne(+e:U32,c:List<&2,IrBlock>,f:RaVec<U32>)->RaVec<U32>: opt_foldl(~IrBlock,~U32,~RaVec<U32>,
  ~(a=>b=>z=>opt_un_blk(RaVec<U32>,b,_=>d=>_=>opt_foldl(~IrOp,~U32,~RaVec<U32>,~(g=>h=>i=>xre(g,h,
  i)),a,d,z))),e,c,f)
def xdl(+a:U32,c:List<&2,IrOp>)->U32:
  match c:
    case Con{ICallDirect{d,b,_},Nil{}}: Bool.pick(U32,U32.is_eq(b,a),U32.add(d,1),0)
    case Con{_,t}: xdl(a,t)
    case Nil{}: 0
def xh1(+a:U32,c:List<&2,IrBlock>)->U32:
  match c:
    case Nil{}: 0
    case Con{IrBlock{_,e,TTailCall{d,b}},t}:
      +f=Bool.pick(U32,U32.is_eq(d,a),xdl(a,e),0)
      +g=Bool.pick(U32,U32.is_ne(f,0),xl2(U32.sub(f,1),b,0),0)
      Bool.pick(U32,U32.is_ne(g,0),g,xh1(a,t))
    case Con{_,t}: xh1(a,t)
def xba(+b:U32,+c:U32,+p:U32,+i:RaVec<U32>,+j:RaVec<U32>,a:List<&2,IrBlock>,m:List<&2,IrOp>)->Bool:
  match a m:
    case Nil{} Nil{}: True{}
    case Con{IrBlock{_,+f,TTailCall{_,+g}},t} Nil{}:
      +v=xaz(g,U32.to_nat(p))
      +e=fc(8n,v,j)
      Bool.and(Bool.and(Bool.not(xcp(p,g)),Bool.or(Bool.and(xjb(e),U32.is_ne(U32.sub(e,1),c)),
        Bool.and(U32.is_eq(xdl(b,f),U32.add(v,1)),U32.is_eq(fc(8n,v,i),1)))),xba(b,c,p,i,j,t,f))
    case Con{IrBlock{_,f,k},t} Nil{}: Bool.and(U32.is_zero(fc(8n,p,xa0(8n,opt_term_uses_list(k),
      RVEmpty{}))),xba(b,c,p,i,j,t,f))
    case _ Con{ITag{d,_},h}: Bool.and(U32.is_ne(d,p),xba(b,c,p,i,j,a,h))
    case _ Con{ITake{Con{u,Con{w,Nil{}}},_},h}: Bool.and(Bool.and(U32.is_ne(u,p),U32.is_ne(w,p)),
      xba(b,c,p,i,j,a,h))
    case _ Con{ISink{_},h}: xba(b,c,p,i,j,a,h)
    case _ Con{ITake{+q,s},h}: Bool.and(Bool.and(Bool.not(xcp(p,q)),U32.is_ne(s,p)),xba(b,c,p,i,j,a,
      h))
    case _ Con{IArrOp{+q,_,+l},h}: Bool.and(Bool.and(Bool.not(xcp(p,q)),Bool.not(xcp(p,l))),xba(b,c,
      p,i,j,a,h))
    case _ Con{+r,h}: Bool.and(Bool.and(U32.is_ne(opt_op_dst1(r),U32.add(p,1)),U32.is_zero(fc(8n,p,
      xa0(8n,opt_op_uses_list(r),RVEmpty{})))),xba(b,c,p,i,j,a,h))
type X1 is Data:
  X1{cand:RaVec<U32>,u2p:RaVec<U32>,pms:RaVec<U32>}
def xpa(+b:U32,+k:U32,+a:List<&2,IrBlock>,+d:RaVec<U32>,+g:RaVec<U32>,+h:RaVec<U32>,i:Xc)->X1:
  Xc{+f,l}=i
  +c=xjb(f)
  +j=Bool.pick(U32,Bool.and(c,Bool.and(U32.is_lt(f,65536),U32.is_le(k,32))),xh1(b,a),0)
  +e=low_if(U32,U32.is_ne(j,0),_=>Bool.pick(U32,xba(b,U32.sub(f,1),U32.sub(j,1),xhs(8n,a,RVEmpty{}),
    xne(k,a,RVEmpty{}),a,Nil{}),j,0),_=>0)
  X1{ra_vec_set_if(U32,8n,c,b,f,d),ra_vec_set_if(U32,8n,U32.is_ne(e,0),b,e,g),ra_vec_set_if(U32,8n,
    c,b,l,h)}
def xqj(e:List<&2,IrFn>,k:X1)->X1:
  match e k:
    case Nil{} _: k
    case Con{IrFn{+b,_,+f,_,g,h,c,+a},t} X1{+d,+i,+j}:
      l=xo9(xgg(8n,f,b,a,XC{RVEmpty{},RVEmpty{},False{},False{},False{},False{}}))
      xqj(t,xpa(b,f,a,d,i,j,low_if(Xc,Bool.and(Bool.and(Bool.not(g),Bool.not(h)),Bool.not(c)),_=>
        xdt(f,l,b,a,Xc{0,0}),_=>Xc{0,0})))
type Xk is Data:
  Xk{u2p:RaVec<U32>,ben:RaVec<Bool>,clo:RaVec<Bool>}
def xp5(+e:U32,+b:U32,f:RaVec<U32>,t:List<&2,IrOp>)->Bool:
  match t:
    case Con{ITake{Con{c,Con{d,Nil{}}},a},_}: Bool.and(Bool.and(Bool.and(U32.is_ne(e,0),U32.is_lt(e,
      65536)),U32.is_eq(b,a)),Bool.and(U32.is_ne(c,d),U32.is_eq(fc(8n,b,f),1)))
    case Con{ITake{Con{+c,Con{+d,Con{+g,Nil{}}}},a},_}: Bool.and(Bool.and(U32.is_ge(e,65536),
      U32.is_eq(b,a)),Bool.and(Bool.and(U32.is_ne(c,d),Bool.and(U32.is_ne(c,g),U32.is_ne(d,g))),
      U32.is_eq(fc(8n,b,f),1)))
    case _: False{}
def xbx(+a:U32,+c:RaVec<U32>,+d:RaVec<U32>,+m:RaVec<U32>,+o:RaVec<U32>,+p:RaVec<U32>,f:List<&2,
  IrBlock>,u:List<&2,IrOp>,s:Xk)->Xk:
  match f u s:
    case Nil{} Nil{} _: s
    case Con{IrBlock{_,i,TTailCall{+j,g}},t} Nil{} Xk{h,k,+l}:
      +r=fc(8n,j,d)
      xbx(a,c,d,m,o,p,t,i,Xk{h,k,ra_vec_set_if(Bool,8n,Bool.or(U32.is_ne(j,a),Bool.and(U32.is_ne(r,
        0),Bool.not(xev(r,True{},m,g,0)))),j,True{},l)})
    case Con{IrBlock{_,i,_},t} Nil{} _: xbx(a,c,d,m,o,p,t,i,s)
    case _ Con{ICallClosure{_,b,_},q} Xk{h,k,l}: xbx(a,c,d,m,o,p,f,q,Xk{h,k,xbc(8n,b,l)})
    case _ Con{ICallDirect{+w,+b,+g},+q} Xk{+h,+k,+l}:
      +x=fc(8n,b,c)
      +y=fc(8n,b,h)
      +r=fc(8n,b,d)
      +e=fc(8n,xaz(g,U32.to_nat(U32.sub(y,1))),p)
      xbx(a,c,d,m,o,p,f,q,Xk{ra_vec_set_if(U32,8n,Bool.and(U32.is_ne(y,0),Bool.not(Bool.and(xjb(e),
        U32.is_ne(U32.sub(e,1),U32.sub(x,1))))),b,0,h),ra_vec_set_if(Bool,8n,xp5(x,w,o,q),b,True{},
        k),ra_vec_set_if(Bool,8n,Bool.and(U32.is_ne(r,0),Bool.not(xev(r,U32.is_eq(b,a),m,g,0))),b,
        True{},l)})
    case _ Con{_,q} _: xbx(a,c,d,m,o,p,f,q,s)
def xpb(+b:RaVec<U32>,+c:RaVec<U32>,+d:RaVec<Bool>,+e:RaVec<Bool>,h:List<&2,IrFn>,j:X64R2Scan)->
  X64R2Scan:
  match h j:
    case Nil{} _: j
    case Con{IrFn{+a,_,_,_,_,_,_,_},t} X64R2Scan{+f,+g}:
      +k=fc(8n,a,b)
      +i=fc(8n,a,c)
      +l=Bool.and(Bool.and(U32.is_ne(k,0),Bool.not(xbk(8n,a,e))),Bool.or(xbk(8n,a,d),U32.is_ne(i,
        0)))
      xpb(b,c,d,e,t,X64R2Scan{Bool.pick(RaVec<U32>,l,y2(8n,a,k,f),f),Bool.pick(RaVec<U32>,Bool.and(
        l,U32.is_ne(i,0)),y2(8n,a,i,g),g)})
def xl4(a:RaVec<U32>,c:List<&2,IrFn>,f:Xk)->X64R2Scan:
  Xk{b,d,e}=f
  xpb(a,b,d,e,c,X64R2Scan{RVEmpty{},RVEmpty{}})
def xf4(+b:RaVec<U32>,+c:RaVec<U32>,e:List<&2,IrFn>,g:Xk)->Xk:
  match e:
    case Nil{}: g
    case Con{IrFn{+d,_,+h,_,_,_,_,+a},t}: xf4(b,c,t,xbx(d,b,c,xo9(xgg(8n,h,d,a,XC{RVEmpty{},RVEmpty{
      },False{},False{},False{},False{}})),xhs(8n,a,RVEmpty{}),xne(h,a,RVEmpty{}),a,Nil{},g))
def xl5(+b:List<&2,IrFn>,e:X1)->X64R2Scan:
  X1{+a,c,d}=e
  xl4(a,b,xf4(a,d,b,Xk{c,RVEmpty{},RVEmpty{}}))
def xca(+d:Nat,+b:RaVec<U32>,+p:U32,e:List<&2,IrOp>)->U32:
  match e:
    case Nil{}: 0
    case Con{IBin{+g,+c,a,h},f}: Bool.pick(U32,Bool.and(Bool.or(U32.is_eq(c,1),U32.is_eq(c,15)),
      Bool.and(Bool.and(U32.is_eq(a,p),U32.is_ne(g,p)),U32.is_eq(fc(d,h,b),2))),U32.add(g,1),xca(d,
      b,p,f))
    case Con{_,f}: xca(d,b,p,f)
def xgr(+e:Nat,+a:RaVec<U32>,+p:U32,+b:U32,c:List<&2,IrBlock>)->U32:
  match c:
    case Nil{}: 0
    case Con{IrBlock{f,d,_},t}: Bool.pick(U32,U32.is_eq(f,b),xca(e,a,p,d),xgr(e,a,p,b,t))
type Xi is Data:
  Xi{ok:Bool,dp2:U32,ntc:U32}
def xco(+b:U32,+j:U32,+p:U32,+h:U32,c:List<&2,IrBlock>,k:List<&2,IrOp>,l:Xi)->Xi:
  match c k l:
    case Nil{} Nil{} _: l
    case Con{IrBlock{_,a,TTailCall{i,+d}},t} Nil{} Xi{m,f,g}:
      +e=Bool.and(U32.is_eq(i,b),U32.is_eq(b5k_u32_list_len(d),j))
      xco(b,j,p,h,t,a,Xi{Bool.and(m,Bool.or(Bool.not(e),U32.is_eq(xaz(d,U32.to_nat(p)),h))),f,
        U32.add(g,Bool.to_u32(e))})
    case Con{IrBlock{_,a,_},t} Nil{} _: xco(b,j,p,h,t,a,l)
    case _ Con{+q,r} Xi{m,f,g}: xco(b,j,p,h,c,r,Xi{Bool.and(m,Bool.not(xcp(p,opt_op_dsts(q)))),
      U32.add(f,Bool.to_u32(xcp(h,opt_op_dsts(q)))),g})
def xhn(+p:U32,b:List<&2,U32>,+c:U32)->List<&2,U32>:
  match b:
    case Nil{}: Nil{}
    case Con{a,t}: Con{Bool.pick(U32,U32.is_eq(c,p),p,a),xhn(p,t,U32.add(c,1))}
def xb5(+c:U32,e:List<&2,IrOp>)->List<&2,IrOp>:
  match e:
    case Nil{}: Nil{}
    case Con{IBin{+d,+b,a,f},+t}: Bool.pick(List<&2,IrOp>,Bool.and(Bool.or(U32.is_eq(b,1),U32.is_eq(
      b,15)),U32.is_eq(d,c)),t,Con{IBin{d,b,a,f},xb5(c,t)})
    case Con{g,t}: Con{g,xb5(c,t)}
def xew(+e:U32,+b:U32,+p:U32,+i:U32,f:List<&2,IrBlock>)->List<&2,IrBlock>:
  match f:
    case Nil{}: Nil{}
    case Con{IrBlock{+g,+a,TTailCall{+c,+d}},t}: Con{IrBlock{g,Bool.pick(List<&2,IrOp>,U32.is_eq(g,
      b),xb5(i,a),a),TTailCall{c,Bool.pick(List<&2,U32>,U32.is_eq(c,e),xhn(p,d,0),d)}},xew(e,b,p,i,
      t)}
    case Con{IrBlock{+g,+a,h},t}: Con{IrBlock{g,Bool.pick(List<&2,IrOp>,U32.is_eq(g,b),xb5(i,a),a),
      h},xew(e,b,p,i,t)}
type X64RotFn is Data:
  X64RotFn{fn:IrFn,t0d:Bool}
def xqs(+d:U32,e:String,m:U32,c:U32,h:Bool,i:Bool,f:Bool,+a:List<&2,IrBlock>,o:Nat,q:RaVec<U32>,
  r:U32,p:U32,+l:U32,s:Xi)->X64RotFn:
  Xi{j,k,+g}=s
  +b=Bool.and(Bool.and(j,U32.is_eq(k,1)),Bool.and(U32.is_gt(g,0),U32.is_eq(fc(o,l,q),g)))
  X64RotFn{IrFn{d,e,m,c,h,i,f,Bool.pick(List<&2,IrBlock>,b,xew(d,r,p,l,a),a)},b}
def xq7(+g:U32,+d:String,+k:U32,+b:U32,+h:Bool,+i:Bool,+e:Bool,+a:List<&2,IrBlock>,+l:Nat,
  +m:RaVec<U32>,+o:RaVec<U32>,r:X6)->X64RotFn:
  X6{+c,+j,_}=r
  +p=U32.sub(c,1)
  +f=Bool.pick(U32,Bool.and(Bool.and(U32.is_ne(c,0),U32.is_lt(j,1024)),Bool.and(U32.is_eq(fc(l,p,o),
    2),U32.is_eq(fc(5n,j,xel(a)),1))),xgr(l,m,p,j,a),0)
  low_if(X64RotFn,U32.is_zero(f),_=>X64RotFn{IrFn{g,d,k,b,h,i,e,a},False{}},_=>xqs(g,d,k,b,h,i,e,a,
    l,o,j,p,U32.sub(f,1),xco(g,k,p,U32.sub(f,1),a,Nil{},Xi{True{},0,0})))
def xoe(+g:U32,+d:String,+j:U32,+b:U32,+h:Bool,+i:Bool,+e:Bool,+a:List<&2,IrBlock>,+f:Nat,
  +c:RaVec<U32>)->X64RotFn:
  +k=xhs(f,a,RVEmpty{})
  xq7(g,d,j,b,h,i,e,a,f,c,k,xqi(X6,xns(f,c,a,XK{RVEmpty{},RVEmpty{}}),_=>l=>xnv(f,j,c,l,k,a)))
def xqt(+e:U32,+b:String,+h:U32,+a:U32,+f:Bool,+g:Bool,+c:Bool,+d:List<&2,IrBlock>,+k:Nat,l:XC)->
  X64RotFn:
  XC{+i,_,_,j,_,_}=l
  low_if(X64RotFn,Bool.and(j,U32.is_le(h,64)),_=>xoe(e,b,h,a,f,g,c,d,k,i),_=>X64RotFn{IrFn{e,b,h,a,
    f,g,c,d},False{}})
def xk0(f:IrFn)->X64RotFn:
  IrFn{+d,e,+g,+b,i,j,h,+a}=f
  +c=Bool.pick(List<&2,IrBlock>,U32.is_le(g,64),opt_self_tc_blks(d,g,a),a)
  +k=ra_vd_of(U32.max(b,g))
  xqt(d,e,g,b,i,j,h,c,k,xgg(k,g,d,c,XC{RVEmpty{},RVEmpty{},False{},False{},False{},False{}}))
# L13-SIMD + L14-SIMD-2: Unified 8-Wide AVX1 Loop & Reduction Vectorizer
type Xq is Data:
  Xq{ok:Bool,vd:Nat,c31:RaVec<U32>,blks:List<&2,IrBlock>,sid:U32,sops:List<&2,IrOp>,pdec:U32,
    tf:List<&2,U32>}
type X9 is Data:
  X9{ok:Bool,fid:U32,name:String,arity:U32,nregs:U32,ops:List<&2,IrOp>,targs:List<&2,U32>}
type XAD is Data:
  XAD{ok:Bool,ops:List<&2,IrOp>,term:IrTerm}
def xro(+b:U32,a:List<&2,IrBlock>)->XAD: opt_fold_blks(~U32,~XAD,~(e=>f=>c=>g=>d=>Bool.pick(XAD,
  U32.is_eq(f,e),XAD{True{},c,g},d)),b,a,XAD{False{},Nil{},TFail{0}})
def xp6(b:XAD,j:Nat,f:RaVec<U32>,a:List<&2,IrBlock>,g:U32,h:U32,k:U32)->Xq:
  match b:
    case XAD{True{},c,TTailCall{d,Con{e,+i}}}: Xq{Bool.and(U32.is_eq(d,h),U32.is_eq(
      b5k_u32_list_len(i),U32.sub(k,1))),j,f,a,g,c,e,i}
    case _: Xq{False{},0n,RVEmpty{},a,0,Nil{},0,Nil{}}
def xqu(-R:Type,h:Xq,k:Bool->Nat->RaVec<U32>->List<&2,IrBlock>->U32->List<&2,IrOp>->U32->List<&2,
  U32>->R)->R:
  Xq{f,g,d,a,e,b,c,i}=h
  k(f,g,d,a,e,b,c,i)
def xpc(-R:Type,a:RegAllocRes,k:RaVec<U32>->Nat->U32->R)->R:
  RegAllocRes{b,c,_,d}=a
  k(b,c,d)
def xl6(+d:U32,+g:U32,+e:U32,+b:List<&2,IrBlock>)->Xq:
  +a=Bool.pick(List<&2,IrBlock>,U32.is_le(g,64),opt_self_tc_blks(d,g,b),b)
  +h=ra_vd_of(U32.max(e,g))
  xk7(Xq,xgg(h,g,d,a,XC{RVEmpty{},RVEmpty{},False{},False{},False{},False{}}),+f=>_=>_=>i=>_=>_=>
    low_if(Xq,i,_=>xqi(Xq,xns(h,f,a,XK{RVEmpty{},RVEmpty{}}),_=>l=>xqh(Xq,xnv(h,g,f,l,xhs(h,a,
    RVEmpty{}),a),c=>+j=>_=>low_if(Xq,U32.is_eq(c,1),_=>xp6(xro(j,a),h,f,a,j,d,g),_=>Xq{False{},0n,
    RVEmpty{},a,0,Nil{},0,Nil{}}))),_=>Xq{False{},0n,RVEmpty{},a,0,Nil{},0,Nil{}}))
def xkg(f:IrFn)->Xq:
  match f:
    case IrFn{+c,_,+d,+b,_,False{},False{},+a}: low_if(Xq,Bool.and(U32.is_ge(d,2),U32.is_le(d,32)),
      _=>xl6(c,d,b,a),_=>Xq{False{},0n,RVEmpty{},a,0,Nil{},0,Nil{}})
    case IrFn{_,_,_,_,_,_,_,a}: Xq{False{},0n,RVEmpty{},a,0,Nil{},0,Nil{}}
def xbp(+f:Nat,+b:RaVec<U32>,+a:U32,j:List<&2,IrOp>,+g:U32,+c:List<&2,IrOp>)->Bool&List<&2,IrOp>:
  match j:
    case Nil{}: (U32.is_ge(g,4),b5k_list_rev(IrOp,c))
    case Con{IConst{_,1},t}: xbp(f,b,a,t,g,c)
    case Con{IFlt{d,i},t}: xbp(f,b,a,t,U32.add(g,1),Con{IFlt{d,i},c})
    case Con{ICopy{d,+s},t}: Bool.pick(Bool&List<&2,IrOp>,Bool.or(U32.is_zero(s),U32.is_eq(s,a)),
      (False{},Nil{}),xbp(f,b,a,t,g,Con{ICopy{d,s},c}))
    case Con{IBin{+d,+e,0,r},t}: Bool.pick(Bool&List<&2,IrOp>,Bool.and(Bool.or(U32.is_eq(e,1),
      U32.is_eq(e,15)),Bool.and(U32.is_eq(d,a),U32.is_eq(fc(f,r,b),2))),xbp(f,b,a,t,g,c),(False{},
      Nil{}))
    case Con{IBin{d,+e,+l,+r},t}: Bool.pick(Bool&List<&2,IrOp>,Bool.and(Bool.and(U32.is_ge(e,10),
      U32.is_le(e,13)),Bool.and(Bool.and(U32.is_ne(l,0),U32.is_ne(r,0)),Bool.and(U32.is_ne(l,a),
      U32.is_ne(r,a)))),xbp(f,b,a,t,U32.add(g,1),Con{IBin{d,e,l,r},c}),(False{},Nil{}))
    case Con{IUn{d,+h,+s},t}: Bool.pick(Bool&List<&2,IrOp>,Bool.and(Bool.or(U32.is_eq(h,2),
      U32.is_eq(h,3)),Bool.and(U32.is_ne(s,0),U32.is_ne(s,a))),xbp(f,b,a,t,U32.add(g,1),Con{IUn{d,h,
      s},c}),(False{},Nil{}))
    case _: (False{},Nil{})
def xpd(f:IrFn)->X9:
  IrFn{+d,+b,+p,+a,j,k,e,g}=f
  xqu(X9,xkg(IrFn{d,b,p,a,j,k,e,g}),q=>r=>l=>_=>_=>h=>+c=>+m=>low_if(X9,q,_=>ra_un_pair(Bool,
    List<&2,IrOp>,X9,xbp(r,l,c,h,0,Nil{}),o=>i=>X9{Bool.and(Bool.and(Bool.not(xcp(0,m)),Bool.not(
    xcp(c,m))),o),d,b,p,a,i,m}),_=>X9{False{},0,"",0,0,Nil{},Nil{}}))
def xp7(a:U32)->U32: U32.add(32,U32.mul(U32.sub(a,100),32))
def xee(a:U32,b:U32)->U32: U32.add(256,U32.or(U32.shln(U32.and(a,15),4n),b))
def xpe(+a:U32,+b:U32)->U32: Bool.pick(U32,U32.is_ge(a,100),b,U32.sub(a,20))
def xqv(+a:U32,b:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>: vx(U32.is_ge(a,100),XXmmLoad{U32.add(32,
  b),4,xp7(a)},c)
def xrk(+b:U32,+c:U32,a:List<&2,X64Inst>)->List<&2,X64Inst>: vx(U32.is_ge(b,100),XXmmStore{4,xp7(b),
  U32.add(48,c)},a)
def xrg(d:Bool,e:Bool,+a:U32,+b:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>:
  match d e:
    case True{} True{}: em(XXmmLoad{U32.add(32,a),4,xp7(b)},c)
    case False{} True{}: em(XXmmStore{4,xp7(b),U32.add(48,a)},c)
    case True{} False{}: vx(U32.is_ne(U32.sub(b,20),a),XXmmRR{263,a,U32.sub(b,20)},c)
    case False{} False{}: vx(U32.is_ne(U32.sub(b,20),a),XXmmRR{263,U32.sub(b,20),a},c)
def xq8(e:Bool,f:Bool,+g:U32,+a:U32,+b:U32,+c:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>:
  match e f:
    case True{} True{}: em(XXmmStore{4,xp7(b),48},em(XXmmLoad{g,a,c},d))
    case True{} False{}: em(XXmmLoad{U32.add(g,U32.sub(b,20)),a,c},d)
    case False{} True{}: em(XXmmStore{a,c,48},em(XXmmLoad{32,4,xp7(b)},d))
    case False{} False{}: em(XXmmStore{a,c,U32.add(48,U32.sub(b,20))},d)
def xfq(+a:Bool,+d:RaVec<U32>,+e:Nat,n:Nat,+k:U32,+b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match n:
    case 0n: b
    case 1n+p:
      +c=fc(e,k,d)
      xfq(a,d,e,p,U32.add(k,1),Bool.pick(List<&2,X64Inst>,U32.is_zero(c),b,xq8(a,U32.is_ge(c,100),
        32,2,c,U32.mul(U32.sub(k,1),32),b)))
def xqw(c:RaVec<U32>,e:Nat,d:U32,f:U32->List<&2,X64Inst>)->List<&2,X64Inst>:
  +a=fc(e,d,c)
  +b=xpe(a,0)
  xrk(a,b,f(b))
def xh2(+c:RaVec<U32>,+e:Nat,m:IrOp,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match m:
    case IFlt{d,+g}: xqw(c,e,d,+x=>g0(U32.is_zero(g),b,a=>em(XXmmRR{xee(x,6),x,x},a),a=>em(XXmmLoad{
      U32.add(48,x),0,0},em(XExtReloc{1,"",g},em(XExtReloc{2,"",0},a)))))
    case ICopy{d,s}:
      +f=fc(e,s,c)
      xqw(c,e,d,h=>xrg(True{},U32.is_ge(f,100),h,f,b))
    case IBin{d,+i,l,r}:
      +j=fc(e,l,c)
      +k=fc(e,r,c)
      xqw(c,e,d,h=>em(XXmmRR{xee(xpe(j,0),U32.sub(i,10)),h,xpe(k,1)},xqv(k,1,xqv(j,0,b))))
    case IUn{d,3,s}:
      +f=fc(e,s,c)
      xqw(c,e,d,+x=>g0(U32.is_ge(f,100),b,a=>em(XXmmRR{260,x,x},em(XXmmLoad{U32.add(32,x),4,xp7(f)},
        a)),a=>em(XXmmRR{260,x,U32.sub(f,20)},a)))
    case IUn{d,40,s}:
      +f=fc(e,s,c)
      xqw(c,e,d,+x=>em(XXmmRR{260,x,x},em(XXmmRR{xee(xpe(f,0),5),x,1},em(XXmmRR{xee(1,6),1,1},xqv(f,
        0,b)))))
    case IUn{d,2,s}:
      +f=fc(e,s,c)
      xqw(c,e,d,h=>em(XXmmRR{xee(xpe(f,0),6),h,1},em(XXmmLoad{49,0,0},em(XExtReloc{1,"",2147483648},
        em(XExtReloc{2,"",0},xqv(f,0,b))))))
    case _: b
def xl7(+d:RaVec<U32>,+e:Nat,+a:U32,b:List<&2,U32>,+c:U32)->Bool:
  match b:
    case Nil{}: False{}
    case Con{r,t}:
      +f=fc(e,r,d)
      Bool.or(Bool.and(U32.is_ne(f,fc(e,c,d)),U32.is_eq(f,a)),xl7(d,e,a,t,U32.add(c,1)))
def xkh(+d:RaVec<U32>,+e:Nat,+a:List<&2,U32>,b:List<&2,U32>,+c:U32)->Bool:
  match b:
    case Nil{}: True{}
    case Con{r,t}:
      +f=fc(e,c,d)
      Bool.and(Bool.or(U32.is_eq(fc(e,r,d),f),Bool.not(xl7(d,e,f,a,1))),xkh(d,e,a,t,U32.add(c,1)))
def xki(+d:RaVec<U32>,+e:Nat,b:List<&2,U32>,+c:U32,+a:List<&2,X64Inst>)->List<&2,X64Inst>:
  match b:
    case Nil{}: a
    case Con{r,t}:
      +f=fc(e,r,d)
      +g=fc(e,c,d)
      +h=xpe(g,0)
      xki(d,e,t,U32.add(c,1),Bool.pick(List<&2,X64Inst>,U32.is_eq(f,g),a,xrk(g,h,xrg(True{},
        U32.is_ge(f,100),h,f,a))))
def xh3(+g:RaVec<U32>,+h:Nat,+b:U32,+a:Bool,e:List<&2,U32>,+c:U32,+d:List<&2,X64Inst>)->List<&2,
  X64Inst>:
  match e:
    case Nil{}: d
    case Con{r,t}:
      +i=fc(h,r,g)
      +j=fc(h,c,g)
      xh3(g,h,b,a,t,U32.add(c,1),Bool.pick(List<&2,X64Inst>,U32.is_eq(i,j),d,xq8(a,U32.is_ge(
        Bool.pick(U32,a,j,i),100),32,4,Bool.pick(U32,a,j,i),U32.add(b,U32.mul(c,32)),d)))
def xnf(+e:Bool,d:String,b:U32,c:List<&2,X64Inst>->List<&2,X64Inst>)->X64Fn:
  h=g0(e,c(em(XAluRI{5,4,4294967264},em(XSubRsp{b},g0(e,em(XMovRR{5,4},em(XPush{5},Nil{})),a=>
    em(XPush{11},em(XPush{10},em(XPush{9},em(XPush{8},a)))),a=>a)))),a=>em(XRet{},em(XPop{5},
    em(XPop{8},em(XPop{9},em(XPop{10},em(XPop{11},em(XSubRsp{32},em(XMovRR{4,5},a)))))))),a=>
    em(XRet{},em(XPop{5},em(XMovRR{4,5},a))))
  X64Fn{d,False{},b5k_list_rev(X64Inst,h)}
def xp8(+c:RaVec<U32>,+d:Nat,+h:Nat,+i:Bool,+b:U32,e:List<&2,IrOp>,+f:List<&2,U32>,j:List<&2,
  X64Inst>)->List<&2,X64Inst>: em(XXmmRR{14,0,0},em(XLabel{2},xfq(False{},c,d,h,1,em(XJcc{5,1},
  em(XAluRI{1,6,1},g0(i,opt_foldl2(~IrOp,~RaVec<U32>,~Nat,~List<&2,X64Inst>,~(r=>v=>l=>g=>xh2(r,v,l,
  g)),c,d,e,em(XLabel{1},xfq(True{},c,d,h,1,em(XJcc{4,2},em(XTestRR{6,6},j))))),a=>xki(c,d,f,1,a),
  a=>xh3(c,d,b,True{},f,1,xh3(c,d,b,False{},f,1,a))))))))
def xk1(+c:String,+f:U32,d:List<&2,IrOp>,+e:List<&2,U32>,+g:RaVec<U32>,+h:Nat,+j:U32)->X64Fn:
  +i=xkh(g,h,e,e,1)
  xnf(False{},String.append("$v8.",c),x64_align16(U32.add(U32.add(U32.add(32,U32.mul(j,32)),32),
    Bool.pick(U32,i,0,U32.mul(f,32)))),l=>xp8(g,h,U32.to_nat(U32.sub(f,1)),i,U32.add(32,U32.mul(j,
    32)),d,e,l))
def xof(e:X9)->X64Fn:
  X9{_,+c,+a,+f,b,+d,+g}=e
  xpc(X64Fn,b5k_regalloc_v4(IrFn{c,a,f,b,False{},False{},False{},Con{IrBlock{0,d,TTailCall{c,Con{0,
    g}}},Nil{}}}),h=>i=>j=>xk1(a,f,d,g,h,i,j))
type Xy is Data:
  Xy{vmap:RaVec<U32>,fn_map:RaVec<String>,acc:List<&2,X64Fn>}
def xpf(d:X9,g:Xy)->Xy:
  match d g:
    case X9{True{},+b,+a,+h,c,e,i} Xy{j,k,f}: Xy{y2(8n,b,h,j),ra_vec_set(String,9n,U32.add(65536,b),
      String.append("$v8.",a),k),Con{xof(X9{True{},b,a,h,c,e,i}),f}}
    case _ _: g
def xkj(b:List<&2,U32>,+c:U32,+m:U32)->U32:
  match b:
    case Nil{}: m
    case Con{a,t}: xkj(t,U32.add(c,1),Bool.pick(U32,U32.is_eq(a,c),U32.or(m,U32.shln(1,U32.to_nat(
      c))),m))
def xg0(+a:U32,+b:U32,+c:Nat,+d:RaVec<Bool>,+v:U32)->Bool: Bool.pick(Bool,U32.is_lt(v,a),Bool.or(
  U32.is_zero(v),U32.is_ne(U32.and(b,U32.shln(1,U32.to_nat(v))),0)),xbk(c,v,d))
type Xf is Data:
  Xf{ok:Bool,setup:List<&2,IrOp>,w:U32,cfid:U32,cnt:U32,fargs:List<&2,U32>,post:List<&2,IrOp>,
    defs:List<&2,U32>}
def xbb(+a:RaVec<U32>,+g:U32,+h:U32,+f:Nat,q:List<&2,IrOp>,+i:RaVec<Bool>,+c:List<&2,IrOp>,
  +e:List<&2,U32>)->Xf:
  match q:
    case Nil{}: Xf{False{},Nil{},0,0,0,Nil{},Nil{},Nil{}}
    case Con{ICallDirect{w,+k,Con{+m,+j}},o}:
      +p=fc(8n,k,a)
      Xf{Bool.and(Bool.and(U32.is_ne(p,0),U32.is_eq(b5k_u32_list_len(j),U32.sub(p,1))),Bool.and(
        U32.is_lt(m,g),U32.is_ne(U32.and(h,U32.shln(1,U32.to_nat(m))),0))),b5k_list_rev(IrOp,c),w,k,
        m,j,o,b5k_list_rev(U32,e)}
    case Con{IConst{+d,v},t}: xbb(a,g,h,f,t,xbc(f,d,i),Con{IConst{d,v},c},Con{d,e})
    case Con{IFlt{+d,b},t}: xbb(a,g,h,f,t,xbc(f,d,i),Con{IFlt{d,b},c},Con{d,e})
    case Con{ICopy{+d,+s},t}: Bool.pick(Xf,xg0(g,h,f,i,s),xbb(a,g,h,f,t,xbc(f,d,i),Con{ICopy{d,s},
      c},Con{d,e}),Xf{False{},Nil{},0,0,0,Nil{},Nil{},Nil{}})
    case Con{IBin{+d,u,+l,+r},t}: Bool.pick(Xf,Bool.and(xg0(g,h,f,i,l),xg0(g,h,f,i,r)),xbb(a,g,h,f,
      t,xbc(f,d,i),Con{IBin{d,u,l,r},c},Con{d,e}),Xf{False{},Nil{},0,0,0,Nil{},Nil{},Nil{}})
    case Con{IUn{+d,x,+s},t}: Bool.pick(Xf,xg0(g,h,f,i,s),xbb(a,g,h,f,t,xbc(f,d,i),Con{IUn{d,x,s},
      c},Con{d,e}),Xf{False{},Nil{},0,0,0,Nil{},Nil{},Nil{}})
    case Con{ICmp{+d,y,+l,+r},t}: Bool.pick(Xf,Bool.and(xg0(g,h,f,i,l),xg0(g,h,f,i,r)),xbb(a,g,h,f,
      t,xbc(f,d,i),Con{ICmp{d,y,l,r},c},Con{d,e}),Xf{False{},Nil{},0,0,0,Nil{},Nil{},Nil{}})
    case _: Xf{False{},Nil{},0,0,0,Nil{},Nil{},Nil{}}
def xog(+c:Nat,+e:RaVec<U32>,f:List<&2,U32>,+b:List<&2,U32>)->List<&2,U32>: b5k_list_rev(U32,
  opt_foldl2(~U32,~Nat,~RaVec<U32>,~List<&2,U32>,~(v=>p=>+d=>+a=>Bool.pick(List<&2,U32>,Bool.and(
  U32.is_ne(fc(v,d,p),0),Bool.not(xcp(d,a))),Con{d,a},a)),c,e,f,b))
def xgs(+a:Bool,+b:U32,+c:U32,d:List<&2,U32>,+k:U32)->List<&2,IrOp>:
  match d:
    case Nil{}: Nil{}
    case Con{+v,t}: Con{Bool.pick(IrOp,a,IStore{c,U32.add(b,U32.mul(k,8)),v},ILoad{v,c,U32.add(b,
      U32.mul(k,8))}),xgs(a,b,c,t,U32.add(k,1))}
def xg1(+c:Bool,d:List<&2,U32>,+b:U32,+e:U32)->List<&2,IrOp>:
  match d:
    case Nil{}: Nil{}
    case Con{+a,+t}: Bool.pick(List<&2,IrOp>,U32.is_eq(a,b),xg1(c,t,U32.add(b,1),e),Con{Bool.pick(
      IrOp,c,ICopy{b,e},ICopy{e,a}),xg1(c,t,U32.add(b,1),U32.add(e,1))})
def xpg(+a:U32,+b:U32,d:List<&2,IrBlock>)->List<&2,IrBlock>:
  match d:
    case Con{IrBlock{0,e,TBr{c,+f,+g}},t}: Con{IrBlock{0,e,TBr{c,Bool.pick(U32,U32.is_eq(f,a),b,f),
      Bool.pick(U32,U32.is_eq(g,a),b,g)}},t}
    case h: h
def xk2(sp:Xf,+p:U32,j:String,+ar:U32,+b:U32,a1:Bool,a2:Bool,k:Bool,+g:List<&2,IrBlock>,+a3:U32,
  +c:List<&2,U32>)->IrFn&Bool:
  match sp:
    case Xf{False{},_,_,_,_,_,_,_}: (IrFn{p,j,ar,b,a1,a2,k,g},False{})
    case Xf{True{},q,w,+l,a8,+h,+m,a4}:
      +vd=ra_vd_of(U32.max(b,ar))
      +r=xog(vd,xa0(vd,c,opt_foldl(~IrOp,~Nat,~RaVec<U32>,~(v1=>op=>u1=>xa0(v1,opt_op_uses_list(op),
        u1)),vd,m,RVEmpty{})),a4,Nil{})
      +kf=b5k_u32_list_len(h)
      +ml=b5k_u32_list_len(r)
      +d=U32.add(opt_blks_max_id(g,0),1)
      +v=b
      +o=opt_ww_seq(U32.to_nat(kf),U32.add(v,18))
      +i=U32.add(U32.add(v,18),kf)
      +e: List<&2,IrOp> =[IConst{U32.add(v,8),U32.mul(kf,32)},IBin{U32.add(v,9),14,U32.add(v,2),
        U32.add(v,8)},IConst{U32.add(v,10),3},IBin{U32.add(v,11),8,U32.add(v,3),U32.add(v,10)},
        IBin{U32.add(v,12),14,U32.add(v,9),U32.add(v,11)}]
      +f: List<&2,IrOp> =[IConst{U32.add(v,5),2},IBin{U32.add(v,6),8,U32.add(v,3),U32.add(v,5)},
        IBin{U32.add(v,7),14,U32.add(v,2),U32.add(v,6)}]
      +a: List<&2,IrOp> =[IConst{U32.add(v,13),1},IBin{U32.add(v,3),0,U32.add(v,3),U32.add(v,13)},
        ICmp{U32.add(v,14),2,U32.add(v,3),v}]
      y: IrBlock=IrBlock{U32.add(d,4),b5k_list_app(IrOp,Con{IBin{U32.add(v,4),1,0,U32.add(v,3)},f},
        b5k_list_app(IrOp,xgs(False{},65536,U32.add(v,7),o,0),b5k_list_app(IrOp,Bool.pick(List<&2,
        IrOp>,U32.is_zero(ml),Nil{},b5k_list_app(IrOp,e,xgs(False{},0,U32.add(v,12),r,0))),
        b5k_list_app(IrOp,[IConst{U32.add(v,16),0},ICallDirect{w,l,Con{U32.add(v,16),o}}],
        b5k_list_app(IrOp,opt_map_ops_rm(False{},RMZero{U32.add(v,4)},m),b5k_list_app(IrOp,
        xg1(False{},c,1,i),b5k_list_app(IrOp,xg1(True{},c,1,i),a))))))),TBr{U32.add(v,14),U32.add(d,
        4),U32.add(d,5)}}
      (IrFn{p,j,ar,U32.add(i,ar),a1,a2,k,b5k_list_app(IrBlock,xpg(a3,d,g),[IrBlock{d,[IConst{v,8},
        ICmp{U32.add(v,1),5,0,v}],TBr{U32.add(v,1),U32.add(d,1),a3}},IrBlock{U32.add(d,1),[IAlloca{
        U32.add(v,2),U32.add(U32.mul(kf,4),U32.mul(ml,8))},IConst{U32.add(v,3),0}],TJmp{U32.add(d,
        2)}},IrBlock{U32.add(d,2),b5k_list_app(IrOp,Con{IBin{U32.add(v,4),1,0,U32.add(v,3)},
        opt_map_ops_rm(False{},RMZero{U32.add(v,4)},q)},b5k_list_app(IrOp,f,b5k_list_app(IrOp,
        xgs(True{},65536,U32.add(v,7),h,0),b5k_list_app(IrOp,Bool.pick(List<&2,IrOp>,U32.is_zero(
        ml),Nil{},b5k_list_app(IrOp,e,xgs(True{},0,U32.add(v,12),r,0))),a)))),TBr{U32.add(v,14),
        U32.add(d,2),U32.add(d,3)}},IrBlock{U32.add(d,3),[ICallDirect{U32.add(v,15),U32.add(65536,
        l),[a8,U32.add(v,2)]},IConst{U32.add(v,3),0}],TJmp{U32.add(d,4)}},y,IrBlock{U32.add(d,5),
        [IBin{U32.add(v,17),1,0,v}],TTailCall{p,Con{U32.add(v,17),opt_ww_seq(U32.to_nat(U32.sub(ar,
        1)),1)}}}])},True{})
def xi6(+a:U32,+b:U32,+f:RaVec<U32>,+g:Nat,e:List<&2,U32>,+m:U32,+c:List<&2,X64Inst>)->List<&2,
  X64Inst>:
  match e:
    case Nil{}: c
    case Con{p,t}:
      +d=fc(g,p,f)
      xi6(a,b,f,g,t,U32.add(m,1),Bool.pick(List<&2,X64Inst>,U32.is_zero(d),c,xq8(True{},U32.is_ge(d,
        100),48,a,d,U32.add(b,U32.mul(m,4)),c)))
def xjp(e:RaVec<U32>,+f:U32,c:String,+k:U32,b:U32,g:Bool,i:Bool,d:Bool,h:Xq)->IrFn&Bool:
  match h:
    case Xq{True{},o,_,a,l,j,_,+m}: xk2(xbb(e,k,xkj(m,1,0),o,j,RVEmpty{},Nil{},Nil{}),f,c,k,b,g,i,d,
      a,l,m)
    case Xq{False{},_,_,a,_,_,_,_}: (IrFn{f,c,k,b,g,i,d,a},False{})
def xoh(d:RaVec<U32>,+f:IrFn)->IrFn&Bool:
  match f:
    case IrFn{+e,+b,+j,+a,+g,+h,+c,i}: xjp(d,e,b,j,a,g,h,c,xkg(IrFn{e,b,j,a,g,h,c,i}))
def x64_lower_one_o2(+c:Bool,+b:RaVec<String>,+a:U32,+d:X64R2Scan,h:X64RotFn,e:List<&2,X64Fn>)->
  List<&2,X64Fn>:
  X64RotFn{+f0,g}=h
  +f=low_if(IrFn,c,_=>opt_sink_fn(f0),_=>f0)
  Con{x64_make_seg_wrapper(f),xjo(c,b,a,d,g,b5k_regalloc(f),f,e)}
def xcf(+i:Bool,+d:Bool,+c:RaVec<U32>,+b:RaVec<String>,+a:U32,+e:X64R2Scan,j:List<&2,IrFn>,
  h:List<&2,X64Fn>)->List<&2,X64Fn>:
  match i d j:
    case _ _ Nil{}: h
    case False{} _ Con{+f,t}: xcf(False{},d,c,b,a,e,t,Con{x64_make_seg_wrapper(f),Con{x64_lower_fn(
      b,a,f),h}})
    case True{} False{} Con{f,t}: xcf(True{},False{},c,b,a,e,t,x64_lower_one_o2(False{},b,a,e,
      X64RotFn{f,False{}},h))
    case True{} True{} Con{f,t}: xcf(True{},True{},c,b,a,e,t,ra_un_pair(IrFn,Bool,List<&2,X64Fn>,
      xoh(c,f),+k=>g=>x64_lower_one_o2(True{},b,a,e,low_if(X64RotFn,g,_=>X64RotFn{k,False{}},_=>
      xk0(k)),h)))
# General AVX1 Stride-8 Array<F32> Outer-Vectorized Reduction Vectorizer ($v8m)
type XM is Data:
  XV{v:U32}
  XZ{p:U32}
  XAF{p:U32,c:U32}
  XAG{c:U32,p:U32}
  Xl{}
type Xh is Data:
  Xh{ok:Bool,fid:U32,ar:U32,kp:U32,jp:U32,ap:U32,abase_p:U32,ast:U32,bp:U32,bst:U32,has_al:Bool,
    al_p:U32,sum_p:U32,ret_fi:U32}
type V8M is Data:
  V8M{ok:Bool,fid:U32,sid:U32,ar_ip:U32,k_cnt:XM,k0:XM,obase:XM,abase:XM,ast_v:XM,bst_v:XM,
    flags:U32,p3:U32,zb_v:XM,al_v:XM,pa_v:XM}
def xb0()->Xh: Xh{False{},0,0,0,0,0,0,0,0,0,False{},0,0,0}
def xcb()->V8M: V8M{False{},0,0,0,Xl{},Xl{},Xl{},Xl{},Xl{},Xl{},0,0,Xl{},Xl{},Xl{}}
def xcc(v:XM)->Bool:
  match v:
    case Xl{}: False{}
    case _: True{}
def xph(+c:Nat,+a:RaVec<U32>,+b:U32,+v:U32,f:List<&2,IrOp>)->XM:
  match f:
    case Nil{}: Xl{}
    case Con{IBin{+d,0,+l,+r},t}:
      +e=fc(c,l,a)
      +g=fc(c,r,a)
      Bool.pick(XM,Bool.and(U32.is_eq(d,v),Bool.and(U32.is_gt(l,0),Bool.and(U32.is_lt(l,b),Bool.and(
        U32.is_ge(g,1),U32.is_le(g,65536))))),XAF{l,U32.sub(g,1)},Bool.pick(XM,Bool.and(U32.is_eq(d,
        v),Bool.and(U32.is_gt(r,0),Bool.and(U32.is_lt(r,b),Bool.and(U32.is_ge(e,1),U32.is_le(e,
        65536))))),XAF{r,U32.sub(e,1)},xph(c,a,b,v,t)))
    case Con{IBin{+d,1,+l,+r},t}:
      +e=fc(c,l,a)
      Bool.pick(XM,Bool.and(U32.is_eq(d,v),Bool.and(U32.is_ge(e,1),Bool.and(U32.is_le(e,65536),
        Bool.and(U32.is_gt(r,0),U32.is_lt(r,b))))),XAG{U32.sub(e,1),r},xph(c,a,b,v,t))
    case Con{ICopy{+d,+s},t}: Bool.pick(XM,Bool.and(U32.is_eq(d,v),Bool.and(U32.is_gt(s,0),
      U32.is_lt(s,b))),XZ{s},xph(c,a,b,v,t))
    case Con{_,t}: xph(c,a,b,v,t)
def xng(+d:Nat,+a:RaVec<U32>,+e:U32,+v:U32,b:List<&2,IrOp>)->XM:
  +c=fc(d,v,a)
  low_if(XM,Bool.and(U32.is_ge(c,1),U32.is_le(c,2147483647)),_=>XV{U32.sub(c,1)},_=>low_if(XM,
    Bool.and(U32.is_gt(v,0),U32.is_lt(v,e)),_=>XZ{v},_=>xph(d,a,e,v,b)))
type X2 is Data:
  X2{kind:U32,base_p:U32,st:U32}
def xrh(+d:Nat,+e:RaVec<U32>,+h:U32,+f:U32,+v:U32,+g:RaVec<U32>,+a:RaVec<U32>)->X2:
  +b=fc(d,v,a)
  +c=U32.and(U32.sub(b,1),1048575)
  Bool.pick(X2,U32.is_eq(v,f),X2{1,0,0},Bool.pick(X2,U32.is_ne(b,0),X2{Bool.pick(U32,U32.is_zero(c),
    1,2),U32.shrn(U32.sub(b,1),20n),c},X2{0,0,0}))
type Xa is Data:
  Xa{ok:Bool,shs:RaVec<U32>,adds:RaVec<U32>,amap:RaVec<U32>,alast:RaVec<U32>,ab2:U32,ast:U32,
    a_v:U32,bst:U32,b_v:U32,sc_v:U32,al_p:U32,pr_v:U32,sum_p:U32,sum_n:U32}
def xi7(+q:Nat,+e:Bool,+a1:U32,+x0:U32,+h:U32,r:X2,st:Xa)->Xa:
  X2{+s,+j,+l}=r
  Xa{_,t,m,+i,+c,+o,+f,+u,+p,+v,w,x,y,sp,sn}=st
  +b=Bool.and(U32.is_zero(u),Bool.and(U32.is_ne(h,0),U32.is_ne(s,0)))
  +d=Bool.and(Bool.not(b),Bool.and(U32.is_zero(v),Bool.and(U32.is_ne(h,0),Bool.and(U32.is_eq(s,2),
    U32.is_ne(j,0)))))
  +a=Bool.and(Bool.not(b),Bool.and(Bool.not(d),Bool.and(U32.is_zero(v),Bool.and(U32.is_ne(h,0),
    Bool.and(U32.is_eq(s,1),Bool.and(U32.is_ne(f,0),U32.is_ne(U32.shrn(U32.and(o,65535),8n),0)))))))
  +a0=Bool.pick(RaVec<U32>,e,y2(q,a1,U32.add(h,1),i),i)
  +a3=Bool.pick(RaVec<U32>,e,y2(q,h,a1,c),Bool.pick(RaVec<U32>,U32.is_zero(fc(q,h,c)),y2(q,h,h,c),
    c))
  +a4=Bool.pick(U32,Bool.or(b,a),U32.or(h,U32.shln(j,8n)),U32.and(o,65535))
  +a5=Bool.pick(U32,a,U32.or(U32.and(U32.and(o,65535),255),U32.shln(U32.sub(U32.shrn(U32.and(o,
    65535),8n),1),8n)),Bool.pick(U32,d,U32.or(h,U32.shln(U32.sub(j,1),8n)),U32.shrn(o,16n)))
  Xa{Bool.or(b,Bool.or(d,a)),t,m,a0,a3,U32.or(a4,U32.shln(a5,16n)),Bool.pick(U32,Bool.or(b,a),l,f),
    Bool.pick(U32,Bool.or(b,a),x0,u),Bool.pick(U32,a,f,Bool.pick(U32,d,l,p)),Bool.pick(U32,a,u,
    Bool.pick(U32,d,x0,v)),w,x,y,sp,sn}
def xl8(+p:Nat,+o:RaVec<U32>,+v:U32,+g:U32,+q:U32,+w:U32,+kn:U32,ax:List<&2,IrOp>,st:Xa)->Xa:
  match ax st:
    case Nil{} _: st
    case _ Xa{False{},_,_,_,_,_,_,_,_,_,_,_,_,_,_}: Xa{False{},RVEmpty{},RVEmpty{},RVEmpty{},
      RVEmpty{},0,0,0,0,0,0,0,0,0,0}
    case Con{IConst{_,_},t} _: xl8(p,o,v,g,q,w,kn,t,st)
    case Con{ICopy{+d,+s},t} Xa{ok,h,c,+b,e,y,j,av,k,bv,m,z,i,sp,sn}:
      +oa=pf(p,v,b,s)
      xl8(p,o,v,g,q,w,kn,t,Xa{ok,h,c,Bool.pick(RaVec<U32>,U32.is_ne(oa,0),y2(p,d,U32.add(oa,1),b),
        b),e,y,j,av,k,bv,m,z,i,sp,sn})
    case Con{IBin{+d,+f,+l,+r},t} Xa{_,+h,+c,b,e,y,j,+av,k,+bv,+m,+z,+i,+sp,+sn}:
      +cl=fc(p,l,o)
      +cr=fc(p,r,o)
      +a4=Bool.and(U32.is_eq(f,2),U32.is_eq(l,w))
      +a5=Bool.and(U32.is_eq(f,2),U32.is_eq(r,w))
      +a8=Bool.pick(U32,Bool.and(U32.is_eq(f,8),Bool.and(U32.is_eq(l,w),Bool.and(U32.is_ge(cr,2),
        U32.is_le(cr,16)))),U32.shln(1,U32.to_nat(U32.sub(cr,1))),Bool.pick(U32,Bool.and(a4,
        Bool.and(U32.is_ge(cr,2),U32.is_le(cr,65536))),U32.sub(cr,1),Bool.pick(U32,Bool.and(a5,
        Bool.and(U32.is_ge(cl,2),U32.is_le(cl,65536))),U32.sub(cl,1),Bool.pick(U32,Bool.and(a4,
        Bool.and(U32.is_gt(r,0),Bool.and(U32.is_lt(r,v),U32.is_ne(r,w)))),U32.add(65536,r),
        Bool.pick(U32,Bool.and(a5,Bool.and(U32.is_gt(l,0),Bool.and(U32.is_lt(l,v),U32.is_ne(l,w)))),
        U32.add(65536,l),0)))))
      +sl=fc(p,l,h)
      +sr=fc(p,r,h)
      +a0=Bool.pick(U32,Bool.and(U32.is_zero(f),Bool.and(U32.is_eq(l,w),Bool.and(U32.is_gt(r,0),
        Bool.and(U32.is_lt(r,v),U32.is_ne(r,w))))),U32.add(1,U32.shln(U32.add(r,1),20n)),Bool.pick(
        U32,Bool.and(U32.is_zero(f),Bool.and(U32.is_eq(r,w),Bool.and(U32.is_gt(l,0),Bool.and(
        U32.is_lt(l,v),U32.is_ne(l,w))))),U32.add(1,U32.shln(U32.add(l,1),20n)),Bool.pick(U32,
        Bool.and(U32.is_zero(f),Bool.and(U32.is_ne(sl,0),Bool.and(U32.is_gt(r,0),Bool.and(U32.is_lt(
        r,v),U32.is_ne(r,w))))),U32.add(1,U32.or(U32.shln(U32.add(r,1),20n),sl)),Bool.pick(U32,
        Bool.and(U32.is_zero(f),Bool.and(U32.is_ne(sr,0),Bool.and(U32.is_gt(l,0),Bool.and(U32.is_lt(
        l,v),U32.is_ne(l,w))))),U32.add(1,U32.or(U32.shln(U32.add(l,1),20n),sr)),0))))
      +a6=Bool.and(U32.is_eq(f,12),Bool.and(U32.is_ne(av,0),Bool.and(U32.is_zero(m),Bool.and(
        U32.is_eq(r,av),Bool.and(U32.is_gt(l,0),U32.is_lt(l,v))))))
      +a2=Bool.or(a6,Bool.and(U32.is_eq(f,12),Bool.and(U32.is_ne(av,0),Bool.and(U32.is_zero(m),
        Bool.and(U32.is_eq(l,av),Bool.and(U32.is_gt(r,0),U32.is_lt(r,v)))))))
      +a3=Bool.pick(U32,U32.is_ne(m,0),m,av)
      +ad=Bool.and(U32.is_eq(f,12),Bool.and(U32.is_ne(a3,0),Bool.and(U32.is_ne(bv,0),Bool.and(
        U32.is_zero(i),Bool.or(Bool.and(U32.is_eq(l,a3),U32.is_eq(r,bv)),Bool.and(U32.is_eq(l,bv),
        U32.is_eq(r,a3)))))))
      +x=Bool.and(U32.is_eq(f,10),Bool.and(U32.is_ne(i,0),Bool.and(U32.is_zero(sn),Bool.and(
        U32.is_eq(r,i),U32.is_ne(l,0)))))
      +u=Bool.or(x,Bool.and(U32.is_eq(f,10),Bool.and(U32.is_ne(i,0),Bool.and(U32.is_zero(sn),
        Bool.and(U32.is_eq(l,i),U32.is_ne(r,0))))))
      xl8(p,o,v,g,q,w,kn,t,Xa{Bool.or(Bool.and(U32.is_eq(l,g),Bool.and(Bool.or(U32.is_eq(f,1),
        U32.is_eq(f,15)),Bool.and(U32.is_eq(d,q),U32.is_eq(fc(p,r,o),2)))),Bool.or(Bool.and(
        U32.is_zero(f),U32.is_eq(d,kn)),Bool.or(U32.is_ne(a8,0),Bool.or(U32.is_ne(a0,0),Bool.or(a2,
        Bool.or(ad,u)))))),Bool.pick(RaVec<U32>,U32.is_ne(a8,0),y2(p,d,a8,h),h),Bool.pick(
        RaVec<U32>,U32.is_ne(a0,0),y2(p,d,a0,c),c),b,e,y,j,av,k,bv,Bool.pick(U32,a2,d,m),Bool.pick(
        U32,a2,Bool.pick(U32,a6,l,r),z),Bool.pick(U32,ad,d,i),Bool.pick(U32,u,Bool.pick(U32,x,l,r),
        sp),Bool.pick(U32,u,d,sn)})
    case Con{IArrOp{Con{+a1,Con{+x0,Nil{}}},72,Con{+a,Con{+iv,Nil{}}}},t} Xa{_,+h,+c,+b,e,y,j,av,k,
      bv,m,z,i,sp,sn}: xl8(p,o,v,g,q,w,kn,t,xi7(p,True{},a1,x0,pf(p,v,b,a),xrh(p,o,v,w,iv,h,c),
      Xa{True{},h,c,b,e,y,j,av,k,bv,m,z,i,sp,sn}))
    case Con{IArrOp{Con{+x0,Nil{}},78,Con{+a,Con{+iv,Nil{}}}},t} Xa{_,+h,+c,+b,e,y,j,av,k,bv,m,z,i,
      sp,sn}: xl8(p,o,v,g,q,w,kn,t,xi7(p,False{},0,x0,pf(p,v,b,a),xrh(p,o,v,w,iv,h,c),Xa{True{},h,c,
      b,e,y,j,av,k,bv,m,z,i,sp,sn}))
    case _ _: Xa{False{},RVEmpty{},RVEmpty{},RVEmpty{},RVEmpty{},0,0,0,0,0,0,0,0,0,0}
def xdu(+d:Nat,+b:RaVec<U32>,j:List<&2,U32>,+e:U32,+f:U32,+g:U32,+h:U32,+c:U32)->Bool:
  match j:
    case Nil{}: True{}
    case Con{+a,t}:
      +i=fc(d,c,b)
      Bool.and(Bool.pick(Bool,U32.is_eq(c,e),U32.is_eq(a,f),Bool.pick(Bool,U32.is_eq(c,g),U32.is_eq(
        a,h),Bool.pick(Bool,U32.is_ne(i,0),U32.is_eq(a,i),U32.is_eq(a,c)))),xdu(d,b,t,e,f,g,h,
        U32.add(c,1)))
def xoi(+e:U32,+f:U32,+b:U32,g:Maybe<&2,IrBlock>)->U32:
  match g:
    case Some{IrBlock{_,Nil{},TRet{r}}}: Bool.pick(U32,U32.is_eq(r,b),65536,0)
    case Some{IrBlock{_,Con{ICtor{+d,_,+a},Nil{}},TRet{r}}}:
      +c=xl2(b,a,0)
      Bool.pick(U32,Bool.and(U32.is_eq(d,r),U32.is_ne(c,0)),U32.or(c,U32.or(U32.shln(xl2(e,a,0),4n),
        U32.shln(xl2(f,a,0),8n))),0)
    case _: 0
def xl9(+i:U32,+p:U32,+w:Nat,+q:U32,+x:U32,+y:List<&2,U32>,+z:U32,+c:List<&2,IrBlock>,sc:Xa)->Xh:
  Xa{+r,_,_,_,+a,+d,+j,+av,+e,+bv,+k,+l,_,+h,+m}=sc
  +u=U32.and(U32.and(d,65535),255)
  +b=U32.shrn(U32.and(d,65535),8n)
  +v=U32.and(U32.shrn(d,16n),255)
  +f=U32.shrn(U32.shrn(d,16n),8n)
  +g=Bool.pick(U32,Bool.and(r,U32.is_ne(m,0)),xoi(u,v,h,xgo(c,z)),0)
  +o=Bool.and(r,Bool.and(U32.is_ne(av,0),Bool.and(U32.is_ne(bv,0),Bool.and(U32.is_ne(m,0),Bool.and(
    U32.is_ne(g,0),Bool.and(U32.is_lt(h,p),Bool.and(U32.is_ne(e,0),Bool.and(Bool.or(U32.is_zero(b),
    U32.is_ne(U32.sub(b,1),f)),xdu(w,a,y,q,x,h,m,1)))))))))
  Xh{o,i,p,q,f,u,b,j,v,e,U32.is_ne(k,0),l,h,g}
def xjq(+b:U32,+g:U32,+h:Nat,+c:RaVec<U32>,+m:U32,+d:List<&2,IrBlock>,o:Maybe<&2,IrBlock>)->Xh:
  match o:
    case Some{IrBlock{_,+a,TTailCall{+e,Con{+f,+k}}}}: low_if(Xh,Bool.and(U32.is_eq(e,b),U32.is_eq(
      b5k_u32_list_len(k),U32.sub(g,1))),_=>ra_un_pair(U32,U32,Xh,xce(h,c,g,a),+j=>+l=>low_if(Xh,
      U32.is_ne(j,0),_=>xl9(b,g,h,j,l,k,m,d,xl8(h,c,g,0,f,j,l,a,Xa{True{},RVEmpty{},RVEmpty{},
      RVEmpty{},RVEmpty{},0,0,0,0,0,0,0,0,0,0})),_=>xb0())),_=>xb0())
    case _: xb0()
def xed(+e:Nat,+a:RaVec<U32>,f:List<&2,IrOp>,+c:U32,+b:U32,+d:U32)->U32&U32:
  match f:
    case Nil{}: Bool.pick(U32&U32,U32.is_zero(c),(U32.add(b,1),d),(0,0))
    case Con{IConst{_,_},t}: xed(e,a,t,c,b,d)
    case Con{IFlt{_,_},t}: xed(e,a,t,c,b,d)
    case Con{ICmp{+g,0,0,+h},Nil{}}: Bool.pick(U32&U32,Bool.and(U32.is_eq(fc(e,h,a),1),U32.is_eq(g,
      c)),(U32.add(d,1),b),(0,0))
    case _: (0,0)
def xnh(+e:Nat,+b:RaVec<U32>,a:List<&2,IrBlock>)->U32&U32:
  match a:
    case Con{IrBlock{0,d,TBr{c,f,g}},_}: xed(e,b,d,c,f,g)
    case _: (0,0)
def xjr(+c:U32,+f:U32,+b:U32,+a:List<&2,IrBlock>)->Xh:
  +g=ra_vd_of(U32.max(b,f))
  xk7(Xh,xgg(g,f,c,a,XC{RVEmpty{},RVEmpty{},False{},False{},False{},False{}}),+d=>_=>_=>h=>e=>_=>
    low_if(Xh,Bool.and(h,e),_=>ra_un_pair(U32,U32,Xh,xnh(g,d,a),+j=>i=>low_if(Xh,U32.is_ne(j,0),_=>
    xjq(c,f,g,d,i,a,xgo(a,U32.sub(j,1))),_=>xb0())),_=>xb0()))
def xmp(f:IrFn)->Xh:
  match f:
    case IrFn{+c,_,+d,+a,_,False{},False{},+b}: low_if(Xh,Bool.and(U32.is_ge(d,5),U32.is_le(d,12)),
      _=>xjr(c,d,a,b),_=>xb0())
    case _: xb0()
def xqx(k:Xh,g:RaVec<Xh>)->RaVec<Xh>:
  match k:
    case Xh{True{},+a,h,i,j,l,b,c,m,d,o,e,p,f}: ra_vec_set(Xh,10n,a,Xh{True{},a,h,i,j,l,b,c,m,d,o,e,
      p,f},g)
    case _: g
type XF is Data:
  XF{ok:Bool,p4:U32,oidx:U32,o_v:U32,b_v:U32,call_r:U32,kfid:U32,kargs:List<&2,U32>,sum_v:U32,
    pa_v:U32,add_v:U32,st_v:U32,amap:RaVec<U32>,alast:RaVec<U32>}
def xoj(+c:U32,+d:U32,+a:List<&2,U32>,k:Xh,o:XF)->XF:
  Xh{g,_,h,_,_,_,_,_,_,_,_,_,_,i}=k
  XF{_,p,e,q,r,+s,_,_,t,j,l,m,f,b}=o
  +u=Bool.and(U32.is_zero(s),Bool.and(g,U32.is_eq(b5k_u32_list_len(a),h)))
  XF{u,p,e,q,r,U32.add(c,1),d,a,Bool.pick(U32,U32.is_eq(i,65536),c,t),j,l,m,f,b}
def xok(+f:Nat,+ar:U32,+j:List<&2,U32>,+l:U32,k:Xh,st:XF)->XF:
  Xh{m,_,_,_,_,o,_,_,p,_,_,_,_,+e}=k
  XF{_,p4,g,ov,bv,+cr,kf,+q,_,r,s,t,+a,+b}=st
  +u=U32.and(e,15)
  +v=U32.and(U32.shrn(e,4n),15)
  +w=U32.and(U32.shrn(e,8n),15)
  +ok=Bool.and(m,Bool.and(U32.is_eq(U32.add(l,1),cr),Bool.and(U32.is_ge(u,1),U32.is_le(u,8))))
  +x=xaz(j,U32.to_nat(U32.sub(u,1)))
  +c=pf(f,ar,a,xaz(q,U32.to_nat(o)))
  +d=pf(f,ar,a,xaz(q,U32.to_nat(p)))
  +da=Bool.pick(U32,U32.is_ne(v,0),xaz(j,U32.to_nat(U32.sub(v,1))),0)
  +db=Bool.pick(U32,U32.is_ne(w,0),xaz(j,U32.to_nat(U32.sub(w,1))),0)
  +ha=Bool.and(U32.is_ne(v,0),U32.is_ne(c,0))
  +hb=Bool.and(U32.is_ne(w,0),U32.is_ne(d,0))
  +h=Bool.pick(RaVec<U32>,ha,y2(f,da,U32.add(c,1),a),a)
  +y=Bool.pick(RaVec<U32>,hb,y2(f,db,U32.add(d,1),h),h)
  +i=Bool.pick(RaVec<U32>,ha,y2(f,c,da,b),b)
  +z=Bool.pick(RaVec<U32>,hb,y2(f,d,db,i),i)
  XF{ok,p4,g,ov,bv,cr,kf,q,x,r,s,t,y,z}
def xf5(+p:Nat,+i:RaVec<U32>,+q:U32,+km:RaVec<Xh>,+w:U32,+u:U32,+g:U32,b0:List<&2,IrOp>,st:XF)->XF:
  match b0 st:
    case Nil{} _: st
    case _ XF{False{},_,_,_,_,_,_,_,_,_,_,_,_,_}: XF{False{},0,0,0,0,0,0,Nil{},0,0,0,0,RVEmpty{},
      RVEmpty{}}
    case Con{IConst{_,_},t} _: xf5(p,i,q,km,w,u,g,t,st)
    case Con{IFlt{_,_},t} _: xf5(p,i,q,km,w,u,g,t,st)
    case Con{ICopy{+d,+s},t} XF{ok,z,b,x,bv,cr,kf,ka,v,f,h,k,+c,e}:
      +y=pf(p,q,c,s)
      xf5(p,i,q,km,w,u,g,t,XF{ok,z,b,x,bv,cr,kf,ka,v,f,h,k,Bool.pick(RaVec<U32>,U32.is_ne(y,0),y2(p,
        d,U32.add(y,1),c),c),e})
    case Con{IBin{+d,+j,+l,+r},t} XF{_,+z,+b,+x,+bv,+cr,+kf,+ka,+v,+f,+h,+k,c,e}:
      +a9=Bool.and(U32.is_zero(j),Bool.and(U32.is_eq(l,w),Bool.and(U32.is_gt(r,0),Bool.and(
        U32.is_lt(r,q),U32.is_ne(r,w)))))
      +a2=Bool.or(a9,Bool.and(U32.is_zero(j),Bool.and(U32.is_eq(r,w),Bool.and(U32.is_gt(l,0),
        Bool.and(U32.is_lt(l,q),U32.is_ne(l,w))))))
      +aa=Bool.and(U32.is_eq(j,12),Bool.and(U32.is_ne(x,0),Bool.and(U32.is_zero(bv),Bool.and(
        U32.is_eq(l,x),Bool.and(U32.is_gt(r,0),U32.is_lt(r,q))))))
      +ab=Bool.or(aa,Bool.and(U32.is_eq(j,12),Bool.and(U32.is_ne(x,0),Bool.and(U32.is_zero(bv),
        Bool.and(U32.is_eq(r,x),Bool.and(U32.is_gt(l,0),U32.is_lt(l,q)))))))
      +ac=Bool.and(U32.is_eq(j,12),Bool.and(U32.is_ne(v,0),Bool.and(U32.is_zero(f),Bool.and(
        U32.is_eq(r,v),Bool.and(U32.is_gt(l,0),U32.is_lt(l,q))))))
      +a3=Bool.or(ac,Bool.and(U32.is_eq(j,12),Bool.and(U32.is_ne(v,0),Bool.and(U32.is_zero(f),
        Bool.and(U32.is_eq(l,v),Bool.and(U32.is_gt(r,0),U32.is_lt(r,q)))))))
      +ad=Bool.pick(U32,U32.is_ne(bv,0),bv,x)
      +ae=Bool.pick(U32,U32.is_ne(f,0),f,v)
      +a4=Bool.and(U32.is_eq(j,10),Bool.and(U32.is_ne(ad,0),Bool.and(U32.is_ne(ae,0),Bool.and(
        U32.is_zero(h),Bool.or(Bool.and(U32.is_eq(l,ad),U32.is_eq(r,ae)),Bool.and(U32.is_eq(l,ae),
        U32.is_eq(r,ad)))))))
      xf5(p,i,q,km,w,u,g,t,XF{Bool.or(Bool.and(U32.is_zero(l),Bool.and(Bool.or(U32.is_eq(j,1),
        U32.is_eq(j,15)),Bool.and(U32.is_eq(d,g),U32.is_eq(fc(p,r,i),2)))),Bool.or(Bool.and(
        U32.is_zero(j),U32.is_eq(d,u)),Bool.or(a2,Bool.or(Bool.or(Bool.and(U32.is_zero(j),Bool.and(
        U32.is_lt(l,q),U32.is_ne(fc(p,r,i),0))),Bool.and(U32.is_eq(j,1),Bool.and(U32.is_ne(fc(p,l,
        i),0),U32.is_lt(r,q)))),Bool.or(ab,Bool.or(a3,a4)))))),U32.or(U32.or(Bool.pick(U32,a2,
        U32.add(Bool.pick(U32,a9,r,l),1),U32.and(z,255)),U32.or(U32.shln(U32.and(U32.shrn(z,8n),
        255),8n),U32.shln(Bool.pick(U32,ab,Bool.pick(U32,aa,r,l),U32.and(U32.shrn(z,16n),255)),
        16n))),U32.shln(Bool.pick(U32,a3,Bool.pick(U32,ac,l,r),U32.shrn(z,24n)),24n)),Bool.pick(U32,
        a2,d,b),x,Bool.pick(U32,ab,d,bv),cr,kf,ka,v,Bool.pick(U32,a3,d,f),Bool.pick(U32,a4,d,h),k,c,
        e})
    case Con{IArrOp{Con{+a1,Con{+x0,Nil{}}},72,Con{+a,Con{+iv,Nil{}}}},t} XF{_,+z,+b,+x,bv,cr,kf,ka,
      v,f,h,k,+c,+e}:
      +y=pf(p,q,c,a)
      xf5(p,i,q,km,w,u,g,t,XF{Bool.and(U32.is_zero(x),Bool.and(U32.is_ne(y,0),Bool.or(U32.is_eq(iv,
        w),Bool.and(U32.is_ne(b,0),U32.is_eq(iv,b))))),U32.or(U32.and(z,4294902015),U32.shln(y,8n)),
        b,x0,bv,cr,kf,ka,v,f,h,k,y2(p,a1,U32.add(y,1),c),y2(p,y,a1,e)})
    case Con{IArrOp{Con{+x0,Nil{}},78,Con{+a,Con{+iv,Nil{}}}},t} XF{_,+z,+b,+x,bv,cr,kf,ka,v,f,h,k,
      +c,e}:
      +y=pf(p,q,c,a)
      xf5(p,i,q,km,w,u,g,t,XF{Bool.and(U32.is_zero(x),Bool.and(U32.is_ne(y,0),Bool.or(U32.is_eq(iv,
        w),Bool.and(U32.is_ne(b,0),U32.is_eq(iv,b))))),U32.or(U32.and(z,4294902015),U32.shln(y,8n)),
        b,x0,bv,cr,kf,ka,v,f,h,k,c,e})
    case Con{ICallDirect{b4,+an,av},t} _: xf5(p,i,q,km,w,u,g,t,xoj(b4,an,av,ra_vec_get(Xh,10n,xb0(),
      an,km),st))
    case Con{ITake{ds,b5},t} XF{b6,z,b,x,bv,cr,+kf,ka,v,f,h,k,c,e}: xf5(p,i,q,km,w,u,g,t,xok(p,q,ds,
      b5,ra_vec_get(Xh,10n,xb0(),kf,km),XF{b6,z,b,x,bv,cr,kf,ka,v,f,h,k,c,e}))
    case Con{IArrOp{Con{+o1,Nil{}},+aw,Con{+o,Con{+iv,Con{+nv,Nil{}}}}},t} XF{_,+z,+b,x,bv,cr,kf,ka,
      +v,+f,+h,+k,+c,+e}:
      +op=U32.and(U32.shrn(z,8n),255)
      +y=pf(p,q,c,o)
      xf5(p,i,q,km,w,u,g,t,XF{Bool.and(Bool.or(U32.is_eq(aw,73),U32.is_eq(aw,79)),Bool.and(
        U32.is_zero(k),Bool.and(U32.is_ne(y,0),Bool.and(Bool.or(U32.is_zero(op),U32.is_eq(op,y)),
        Bool.and(Bool.or(U32.is_eq(iv,w),Bool.and(U32.is_ne(b,0),U32.is_eq(iv,b))),U32.is_eq(nv,
        Bool.pick(U32,U32.is_ne(h,0),h,Bool.pick(U32,U32.is_ne(f,0),f,v)))))))),U32.or(U32.and(z,
        4294902015),U32.shln(y,8n)),b,x,bv,cr,kf,ka,v,f,h,nv,y2(p,o1,U32.add(y,1),c),y2(p,y,o1,e)})
    case _ _: XF{False{},0,0,0,0,0,0,Nil{},0,0,0,0,RVEmpty{},RVEmpty{}}
def xma(+b:U32,+d:Nat,+c:RaVec<U32>,+e:U32,+f:List<&2,U32>,+a:List<&2,IrOp>)->XM: Bool.pick(XM,
  U32.is_zero(b),XV{1},Bool.pick(XM,U32.is_lt(b,65536),XV{b},xng(d,c,e,xaz(f,U32.to_nat(U32.sub(b,
  65536))),a)))
def xdv(+v:U32,b:List<&2,IrOp>)->Bool:
  match b:
    case Nil{}: False{}
    case Con{IFlt{+d,+a},t}: Bool.pick(Bool,U32.is_eq(d,v),U32.is_zero(a),xdv(v,t))
    case Con{_,t}: xdv(v,t)
def xmq(+ad:U32,+ae:U32,+o:U32,+s:Nat,+i:RaVec<U32>,+ip:U32,+ag:U32,+f:List<&2,IrOp>,+tf:List<&2,
  U32>,sc:XF,k:Xh)->V8M:
  XF{+ok,+p4,_,+ov,+bv,+cr,_,+p,_,+ah,+aj,+al,+t,+a0}=sc
  Xh{am,_,_,an,ao,ap,+u,+a4,as,+a5,+q,a6,at,_}=k
  +op=U32.and(U32.shrn(p4,8n),255)
  +v=xng(s,i,o,xaz(p,0n),f)
  +w=xng(s,i,o,xaz(p,U32.to_nat(an)),f)
  +x=pf(s,o,t,xaz(p,U32.to_nat(ap)))
  +y=pf(s,o,t,xaz(p,U32.to_nat(as)))
  +z=Bool.pick(XM,U32.is_zero(u),XV{0},xng(s,i,o,xaz(p,U32.to_nat(U32.sub(u,1))),f))
  +a8=Bool.pick(XM,U32.is_zero(U32.and(p4,255)),XV{0},XZ{U32.sub(U32.and(p4,255),1)})
  +j=xma(a4,s,i,o,p,f)
  +l=xma(a5,s,i,o,p,f)
  +e=xaz(p,U32.to_nat(at))
  +a=U32.is_ne(aj,0)
  +c=Bool.and(Bool.not(a),U32.is_ne(ov,0))
  +b=xdv(e,f)
  +a9=Bool.pick(XM,U32.is_ne(bv,0),XZ{U32.and(U32.shrn(p4,16n),255)},Bool.pick(XM,Bool.or(c,Bool.or(
    a,b)),XV{0},XZ{e}))
  +g=Bool.pick(U32,q,xaz(p,U32.to_nat(a6)),0)
  +aa=Bool.pick(XM,q,XZ{g},XV{0})
  +ab=Bool.pick(XM,U32.is_ne(ah,0),XZ{U32.shrn(p4,24n)},XV{0})
  +a3=U32.or(Bool.pick(U32,c,1,0),U32.or(Bool.pick(U32,U32.is_ne(bv,0),2,0),U32.or(Bool.pick(U32,q,
    4,0),U32.or(Bool.pick(U32,U32.is_ne(ah,0),8,0),Bool.pick(U32,a,16,0)))))
  +r=Bool.and(ok,Bool.and(am,Bool.and(U32.is_ne(cr,0),Bool.and(U32.is_ne(al,0),Bool.and(U32.is_eq(
    xaz(p,U32.to_nat(ao)),ip),Bool.and(U32.is_ne(op,0),Bool.and(U32.is_ne(x,0),Bool.and(U32.is_ne(y,
    0),Bool.and(xcc(v),Bool.and(xcc(w),Bool.and(xcc(z),Bool.and(xcc(j),Bool.and(xcc(l),Bool.and(
    Bool.pick(Bool,a,b,Bool.pick(Bool,c,U32.is_eq(e,Bool.pick(U32,U32.is_ne(bv,0),bv,ov)),Bool.or(b,
    Bool.and(U32.is_gt(e,0),U32.is_lt(e,o))))),Bool.and(Bool.or(Bool.not(q),Bool.and(U32.is_gt(g,0),
    U32.is_lt(g,o))),xdu(s,a0,tf,ip,ag,0,0,1))))))))))))))))
  V8M{r,ad,ae,U32.or(o,U32.shln(ip,8n)),v,w,a8,z,j,l,a3,U32.or(op,U32.or(U32.shln(x,8n),U32.shln(y,
    16n))),a9,aa,ab}
def xpi(+e:U32,+f:U32,+m:U32,+o:Nat,+g:RaVec<U32>,+p:RaVec<Xh>,+q:U32,+h:U32,+b:List<&2,IrOp>,
  +r:List<&2,U32>,s:XF)->V8M:
  XF{t,u,c,v,w,x,+l,y,z,i,j,k,d,a}=s
  xmq(e,f,m,o,g,q,h,b,r,XF{t,u,c,v,w,x,l,y,z,i,j,k,d,a},ra_vec_get(Xh,10n,xb0(),l,p))
def xay(+a:U32,b:List<&2,IrOp>)->U32:
  match b:
    case Nil{}: 0
    case Con{ICopy{+d,+s},t}: Bool.pick(U32,U32.is_eq(d,a),U32.add(s,1),xay(a,t))
    case Con{_,t}: xay(a,t)
def xf6(+i:Nat,+c:U32,+a:U32,+j:U32,+k:U32,+l:U32,+m:U32,+b:RaVec<U32>,f:List<&2,IrOp>,+o:Bool,
  +p:Bool,+q:Bool)->Bool:
  match f:
    case Nil{}: Bool.and(o,Bool.and(p,q))
    case Con{ICopy{+d,+s},t}:
      +r=Bool.and(U32.is_eq(d,c),U32.is_eq(s,a))
      +u=Bool.and(U32.is_eq(d,j),U32.is_eq(s,k))
      +g=Bool.and(U32.is_eq(d,l),U32.is_eq(s,m))
      +e=fc(i,d,b)
      Bool.and(Bool.or(r,Bool.or(u,Bool.or(g,Bool.and(U32.is_ne(e,0),U32.is_eq(e,fc(i,s,b)))))),
        xf6(i,c,a,j,k,l,m,b,t,Bool.or(o,r),Bool.or(p,u),Bool.or(q,g)))
    case _: False{}
def xmb(+ac:U32,+ad:U32,+ar:U32,+vd:Nat,+v:RaVec<U32>,+ip:U32,+af:U32,+a:List<&2,IrOp>,+tf:List<&2,
  U32>,+w:U32,+kp:U32,+sp:U32,+ap:U32,+x:U32,+j:U32,+bp:U32,+k:U32,+ag:U32,+ah:U32,+y:U32,+aj:U32,
  +l:U32,al:XF)->V8M:
  XF{+am,+p4,_,_,+an,_,_,_,_,+z,+a0,+a1,_,+ao}=al
  +a2=U32.and(U32.shrn(p4,8n),255)
  +q=xay(w,a)
  +r=xay(kp,a)
  +h=xay(sp,a)
  +s=Bool.pick(XM,U32.is_ne(q,0),xng(vd,v,ar,U32.sub(q,1),a),Xl{})
  +t=Bool.pick(XM,U32.is_ne(r,0),xng(vd,v,ar,U32.sub(r,1),a),Xl{})
  +b=U32.is_ne(a0,0)
  +d=Bool.and(Bool.not(b),U32.is_ne(y,0))
  +f=Bool.or(U32.is_ne(l,0),U32.is_ne(an,0))
  +e=U32.sub(h,1)
  +c=Bool.and(U32.is_ne(h,0),xdv(e,a))
  +a4=Bool.pick(XM,f,XZ{Bool.pick(U32,U32.is_ne(l,0),aj,U32.and(U32.shrn(p4,16n),255))},Bool.pick(
    XM,Bool.or(d,Bool.or(b,c)),XV{0},XZ{e}))
  +a5=Bool.pick(XM,U32.is_zero(U32.and(p4,255)),XV{0},XZ{U32.sub(U32.and(p4,255),1)})
  +a6=Bool.pick(XM,U32.is_zero(x),XV{0},XZ{U32.sub(x,1)})
  +a8=Bool.pick(XM,U32.is_ne(ag,0),XZ{ah},XV{0})
  +a9=Bool.pick(XM,U32.is_ne(z,0),XZ{U32.shrn(p4,24n)},XV{0})
  +u=U32.or(Bool.pick(U32,d,1,0),U32.or(Bool.pick(U32,f,2,0),U32.or(Bool.pick(U32,U32.is_ne(ag,0),4,
    0),U32.or(Bool.pick(U32,U32.is_ne(z,0),8,0),Bool.pick(U32,b,16,0)))))
  +o=Bool.and(am,Bool.and(U32.is_ne(a1,0),Bool.and(U32.is_ne(a2,0),Bool.and(U32.is_ne(ap,0),
    Bool.and(U32.is_ne(bp,0),Bool.and(xcc(s),Bool.and(xcc(t),Bool.and(Bool.and(U32.is_ne(h,0),
    Bool.pick(Bool,b,c,Bool.pick(Bool,d,U32.is_eq(e,Bool.pick(U32,U32.is_ne(l,0),l,y)),Bool.or(c,
    Bool.and(U32.is_gt(e,0),U32.is_lt(e,ar)))))),xdu(vd,ao,tf,ip,af,0,0,1)))))))))
  V8M{o,ac,ad,U32.or(ar,U32.shln(ip,8n)),s,t,a5,a6,Bool.pick(XM,U32.is_zero(j),XV{1},Bool.pick(XM,
    U32.is_lt(j,65536),XV{j},XZ{U32.sub(j,65536)})),Bool.pick(XM,U32.is_zero(k),XV{1},Bool.pick(XM,
    U32.is_lt(k,65536),XV{k},XZ{U32.sub(k,65536)})),u,U32.or(a2,U32.or(U32.shln(ap,8n),U32.shln(bp,
    16n))),a4,a8,a9}
def xmc(+i:U32,+j:U32,+v:U32,+w:Nat,+c:RaVec<U32>,+x:U32,+d:U32,+a:List<&2,IrOp>,+e:List<&2,IrOp>,
  +tf:List<&2,U32>,+f:U32,+kp:U32,+y:U32,+ap:U32,+k:U32,+l:U32,+bp:U32,+m:U32,+o:U32,+p:U32,
  q:XF)->V8M:
  XF{+r,+z,+b,+g,+h,_,_,_,_,_,_,_,+s,+t}=q
  xmb(i,j,v,w,c,x,d,a,tf,f,kp,y,ap,k,l,bp,m,o,p,g,U32.and(U32.shrn(z,16n),255),h,xf5(w,c,v,RVEmpty{
    },x,d,0,e,XF{r,z,b,g,h,0,0,Nil{},y,0,0,0,s,t}))
def xmd(g:Bool,+h:U32,+i:U32,+p:U32,+q:Nat,+b:RaVec<U32>,+r:U32,+c:U32,+d:U32,+a:List<&2,IrOp>,
  +e:List<&2,IrOp>,+s:List<&2,U32>,+f:U32,+t:U32,+u:U32,+v:U32,+j:U32,+k:U32,+w:U32,+l:U32,+m:U32,
  +o:U32)->V8M:
  match g:
    case False{}: xcb()
    case True{}: xmc(h,i,p,q,b,r,c,a,e,s,f,t,u,v,j,k,w,l,m,o,xf5(q,b,p,RVEmpty{},r,c,d,a,XF{True{},
      0,0,0,0,0,0,Nil{},0,0,0,0,RVEmpty{},RVEmpty{}}))
def xp9(+j:U32,+k:U32,+ar:U32,+w:Nat,+l:RaVec<U32>,+x:U32,+m:U32,+e:U32,+a:List<&2,IrOp>,+f:List<&2,
  IrOp>,+tf:List<&2,U32>,+b:U32,+c:U32,+y:U32,+kn:U32,+g:List<&2,IrOp>,o:Xa)->V8M:
  Xa{+p,_,_,+d,_,+h,+q,+av,+i,+bv,+r,+s,_,+z,+sn}=o
  xmd(Bool.and(p,Bool.and(U32.is_ne(av,0),Bool.and(U32.is_ne(bv,0),Bool.and(U32.is_ne(sn,0),
    Bool.and(U32.is_eq(U32.shrn(U32.shrn(h,16n),8n),x),Bool.and(U32.is_ne(i,0),xf6(w,b,c,y,kn,z,sn,
    d,g,False{},False{},False{}))))))),j,k,ar,w,l,x,m,e,a,f,tf,b,y,z,U32.and(U32.and(h,65535),255),
    U32.shrn(U32.and(h,65535),8n),q,U32.and(U32.shrn(h,16n),255),i,r,s)
def xpj(q:Bool,+i:U32,+j:U32,+k:U32,+l:Nat,+d:RaVec<U32>,+e:U32,+r:U32,+m:U32,+a:List<&2,IrOp>,
  +f:List<&2,IrOp>,+s:List<&2,U32>,+c:U32,+b:U32,+o:U32,+p:U32,+g:List<&2,IrOp>,+h:List<&2,
  IrOp>)->V8M:
  match q:
    case False{}: xcb()
    case True{}: xp9(i,j,k,l,d,r,m,e,a,f,s,c,b,o,p,h,xl8(l,d,k,c,b,o,p,g,Xa{True{},RVEmpty{},
      RVEmpty{},xlw(l,k,a,RVEmpty{}),RVEmpty{},0,0,0,0,0,0,0,0,0,0}))
def xg5(+k:U32,+l:U32,+p:U32,+j:Nat,+d:RaVec<U32>,+e:U32,+q:U32,+m:U32,+b:List<&2,IrOp>,+f:List<&2,
  IrOp>,+r:List<&2,U32>,+c:U32,+a:List<&2,IrOp>,+g:List<&2,IrOp>)->V8M:
  +i=xbe(j,d,c,a)
  ra_un_pair(U32,U32,V8M,xcm(j,d,xag(j,a,RVEmpty{}),a),+o=>+s=>xpj(Bool.and(U32.is_ne(i,0),Bool.and(
    U32.is_ne(o,0),U32.is_ne(o,c))),k,l,p,j,d,e,q,m,b,f,r,c,U32.sub(i,1),o,s,a,g))
def xi8(+d:U32,+m:U32,+t:U32,+v:Nat,+o:RaVec<U32>,+b:U32,+w:U32,+p:U32,+a:List<&2,IrOp>,+e:U32,
  +f:U32,q:Maybe<&2,IrBlock>,r:Maybe<&2,IrBlock>)->V8M:
  match q r:
    case Some{IrBlock{_,+g,TJmp{+j}}} Some{IrBlock{_,+h,TTailCall{+i,Con{+c,+u}}}}: low_if(V8M,
      Bool.and(U32.is_eq(j,e),Bool.and(U32.is_eq(i,d),Bool.and(U32.is_eq(c,b),U32.is_eq(
      b5k_u32_list_len(u),U32.sub(t,1))))),_=>ra_un_pair(List<&2,IrOp>,List<&2,IrOp>,V8M,
      xea(b5k_list_rev(IrOp,g),Nil{}),k=>l=>xg5(d,m,t,v,o,b,w,p,a,h,u,f,k,l)),_=>xcb())
    case _ _: xcb()
def xf7(+f:Nat,+b:RaVec<U32>,g:List<&2,IrOp>,+c:U32,+d:U32,+e:U32)->U32&U32&U32:
  match g:
    case Nil{}: (U32.add(c,1),d,e)
    case Con{IConst{_,0},t}: xf7(f,b,t,c,d,e)
    case Con{ICmp{+i,+a,+l,+r},Nil{}}:
      +h=U32.is_eq(fc(f,r,b),1)
      Bool.pick(U32&U32&U32,Bool.and(U32.is_eq(i,c),Bool.and(Bool.or(U32.is_zero(a),U32.is_eq(a,1)),
        Bool.or(h,U32.is_eq(fc(f,l,b),1)))),(U32.add(Bool.pick(U32,h,l,r),1),Bool.pick(U32,
        U32.is_zero(a),e,d),Bool.pick(U32,U32.is_zero(a),d,e)),(0,0,0))
    case _: (0,0,0)
def xgt(+j:U32,+k:U32,+p:U32,+o:Nat,+d:RaVec<U32>,+e:U32,+q:U32,+l:U32,+a:List<&2,IrOp>,+b:List<&2,
  IrBlock>,+f:U32,r:Maybe<&2,IrBlock>)->V8M:
  match r:
    case Some{IrBlock{_,m,TBr{c,s,t}}}: ra_un_pair(U32,U32&U32,V8M,xf7(o,d,m,c,s,t),+g=>u=>
      ra_un_pair(U32,U32,V8M,u,h=>i=>low_if(V8M,U32.is_ne(g,0),_=>xi8(j,k,p,o,d,e,q,l,a,f,U32.sub(g,
      1),xgo(b,h),xgo(b,i)),_=>xcb())))
    case _: xcb()
def xh4(+g:U32,+i:U32,+j:Nat,+b:RaVec<U32>,+q:RaVec<Xh>,+e:List<&2,IrBlock>,s:Maybe<&2,IrBlock>)->
  V8M:
  match s:
    case Some{IrBlock{+h,+c,TTailCall{+l,Con{+m,+r}}}}: low_if(V8M,Bool.and(U32.is_eq(l,g),
      U32.is_eq(b5k_u32_list_len(r),U32.sub(i,1))),_=>ra_un_pair(U32,U32,V8M,xce(j,b,i,c),+k=>+d=>
      low_if(V8M,U32.is_ne(k,0),_=>xpi(g,h,i,j,b,q,k,d,c,r,xf5(j,b,i,q,k,d,m,c,XF{True{},0,0,0,0,0,
      0,Nil{},0,0,0,0,RVEmpty{},RVEmpty{}})),_=>xcb())),_=>xcb())
    case Some{IrBlock{+h,+a,TJmp{+f}}}:
      +o=xbe(j,b,0,a)
      low_if(V8M,U32.is_ne(o,0),_=>ra_un_pair(U32,U32,V8M,xce(j,b,i,a),+k=>d=>low_if(V8M,U32.is_ne(
        k,0),_=>xgt(g,h,i,j,b,U32.sub(o,1),k,d,a,e,f,xgo(e,f)),_=>xcb())),_=>xcb())
    case _: xcb()
def xh5(+j:RaVec<Xh>,+c:U32,+f:U32,+b:U32,+a:List<&2,IrBlock>)->V8M:
  +g=ra_vd_of(U32.max(b,f))
  xk7(V8M,xgg(g,f,c,a,XC{RVEmpty{},RVEmpty{},False{},False{},False{},False{}}),+d=>_=>_=>h=>e=>_=>
    low_if(V8M,Bool.and(h,e),_=>ra_un_pair(U32,U32,V8M,xnh(g,d,a),+i=>_=>low_if(V8M,U32.is_ne(i,0),
    _=>xh4(c,f,g,d,j,a,xgo(a,U32.sub(i,1))),_=>xcb())),_=>xcb()))
def xk3(+e:RaVec<Xh>,f:IrFn)->V8M:
  match f:
    case IrFn{+c,_,+d,+a,_,False{},False{},+b}: low_if(V8M,Bool.and(U32.is_ge(d,5),U32.is_le(d,16)),
      _=>xh5(e,c,d,a,b),_=>xcb())
    case _: xcb()
def xal(+d:U32,+e:U32,+b:U32,+f:Bool,v:XM,a:List<&2,IrOp>)->List<&2,IrOp>:
  match v:
    case XV{+c}: Con{Bool.pick(IrOp,f,IFlt{b,c},IConst{b,c}),Con{IStore{d,e,b},a}}
    case XZ{p}: Con{IStore{d,e,p},a}
    case XAF{p,c}: Con{IConst{b,c},Con{IBin{U32.add(b,1),0,p,b},Con{IStore{d,e,U32.add(b,1)},a}}}
    case XAG{c,p}: Con{IConst{b,c},Con{IBin{U32.add(b,1),1,b,p},Con{IStore{d,e,U32.add(b,1)},a}}}
    case Xl{}: a
def xkk(n:Nat,+a:U32,+b:U32,+c:U32)->List<&2,U32>:
  match n:
    case 0n: Nil{}
    case 1n+p: Con{Bool.pick(U32,U32.is_eq(a,b),c,a),xkk(p,U32.add(a,1),b,c)}
def xqa(m:V8M,f:IrFn)->IrFn&Bool:
  match m f:
    case V8M{False{},_,_,_,_,_,_,_,_,_,_,_,_,_,_} _: (f,False{})
    case V8M{True{},+fi,+x,+ai,kc,k0,ob,ab,y,z,+fl,+p3,zb,al,pa} IrFn{_,nm,_,+nr,e,f,m,+b}:
      +ar=U32.and(ai,255)
      +ip=U32.shrn(ai,8n)
      +i=U32.add(opt_blks_max_id(b,0),1)
      +v=nr
      +a=U32.add(v,2)
      +c=U32.add(v,20)
      +n8=U32.add(v,21)
      +j1=U32.add(v,22)
      (IrFn{fi,nm,ar,U32.add(v,26),e,f,m,b5k_list_app(IrBlock,xpg(x,i,b),[IrBlock{i,[IConst{v,8},
        ICmp{U32.add(v,1),2,0,v}],TBr{U32.add(v,1),x,U32.add(i,1)}},IrBlock{U32.add(i,1),
        Con{IAlloca{a,16},Con{IStore{a,0,0},Con{IStore{a,1,ip},xal(a,2,U32.add(v,17),False{},kc,
        xal(a,3,U32.add(v,3),False{},k0,xal(a,4,U32.add(v,5),False{},ob,xal(a,5,U32.add(v,7),False{
        },ab,xal(a,6,U32.add(v,9),False{},y,xal(a,7,U32.add(v,24),False{},z,Con{IConst{U32.add(v,
        11),fl},Con{IStore{a,8,U32.add(v,11)},Con{IStore{a,9,U32.and(p3,255)},Con{IStore{a,10,
        U32.and(U32.shrn(p3,8n),255)},Con{IStore{a,11,U32.shrn(p3,16n)},xal(a,65560,U32.add(v,12),
        True{},zb,xal(a,65562,U32.add(v,13),True{},al,xal(a,65564,U32.add(v,14),True{},pa,
        [ICallDirect{U32.add(v,16),262143,[a]}])))}}}}}))))))}}},TBr{U32.add(v,16),U32.add(i,2),x}},
        IrBlock{U32.add(i,2),[IConst{U32.add(v,19),7},IBin{c,5,0,U32.add(v,19)},IBin{n8,1,0,c},
        IBin{j1,0,ip,n8}],TTailCall{fi,Con{c,xkk(U32.to_nat(U32.sub(ar,1)),1,ip,j1)}}}])},True{})
def xgu(+d:RaVec<Xh>,c:List<&2,IrFn>,a:List<&2,IrFn>,+b:Bool)->List<&2,IrFn>&Bool:
  match c:
    case Nil{}: (b5k_list_rev(IrFn,a),b)
    case Con{+f,t}: ra_un_pair(IrFn,Bool,List<&2,IrFn>&Bool,xqa(xk3(d,f),f),e=>h=>xgu(d,t,Con{e,a},
      Bool.or(b,h)))
def xgv(+f:U32,c:Bool,+b:U32,+d:U32,+e:U32,g:List<&2,X64Inst>)->List<&2,X64Inst>: em(XStore{4,d,0},
  em(XAluRR{0,0,15},em(XShift{8,0,3,False{}},g0(c,xef(0,em(XMovRR{0,6},em(XStore{4,e,0},em(XAluRI{1,
  0,1},em(XShift{8,0,0,True{}},em(XMovRI32{0,1},em(XAluRI{5,1,31},em(XShift{9,1,40,False{}},
  em(XMovRR{1,6},em(XJcc{5,90},em(XCmpRI{0,6},em(XAluRI{5,0,127},em(XShift{9,0,56,False{}},
  em(XMovRR{0,6},em(XLoad{6,14,f},g))))))))))))))),a=>em(XJcc{8,90},em(XTestRR{6,6},a)),a=>
  em(XLabel{b},em(XShift{9,0,24,False{}},em(XLoad{0,0,0},em(XAluRR{0,0,15},em(XShift{8,0,3,False{}},
  em(XJcc{9,b},em(XTestRR{6,6},a)))))))))))
def xq9(+a:U32,+b:U32,+c:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>: em(XXmmRR{xee(5,13),c,6},
  em(XXmmLoad{38,a,U32.add(b,32)},em(XXmmLoad{37,a,b},d)))
def xpk(+b:U32,+c:U32,+a:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>: em(XXmmRR{xee(a,0),a,5},
  em(XXmmRR{xee(4,2),5,5},xq9(b,c,5,d)))
def xni(+d:Bool,+b:Bool,+c:U32,e:List<&2,X64Inst>)->List<&2,X64Inst>: em(XJcc{5,c},em(XAluRI{1,1,1},
  em(XAluRR{0,7,10},em(XAluRR{0,6,9},g0(d,vx(b,XXmmRR{xee(13,2),4,4},em(XXmmLoad{52,6,0},em(XLabel{
  c},e))),a=>xpk(7,192,3,xpk(7,128,2,xpk(7,64,1,xpk(7,0,0,a)))),a=>xpk(7,0,0,a))))))
def xcd(+a:U32,b:List<&2,X64Inst>)->List<&2,X64Inst>: em(XAluRI{5,0,a},em(XMovRR{0,12},b))
def xnj(+a:Bool,+i:U32,b:List<&2,X64Inst>)->List<&2,X64Inst>: em(XXmmRR{xee(5,0),i,i},vx(a,XXmmRR{
  xee(12,2),5,5},xq9(3,U32.mul(i,64),5,b)))
def xi9(+c:U32,+i:U32,a:List<&2,X64Inst>)->List<&2,X64Inst>:
  match c:
    case 0: em(XXmmRR{xee(12,2),i,i},a)
    case 1: xq9(3,U32.mul(i,64),i,a)
    case 2: em(XXmmRR{xee(i,6),i,i},a)
    case 3: em(XXmmRR{xee(0,7),i,12},a)
    case 4: em(XXmmRR{xee(14,2),i,i},a)
    case 5: xnj(False{},i,a)
    case 6: xnj(True{},i,a)
    case _: em(XXmmStore{3,U32.add(U32.mul(i,64),32),54},em(XXmmRR{xee(i,11),6,15},em(XXmmStore{3,
      U32.mul(i,64),53},em(XXmmRR{xee(i,10),5,15},a))))
def xdc(+c:Bool,+b:U32,d:List<&2,X64Inst>)->List<&2,X64Inst>: g0(c,d,a=>xi9(b,3,xi9(b,2,xi9(b,1,
  xi9(b,0,a)))),a=>xi9(b,0,a))
def xpl(+a:Bool,+b:U32,e:List<&2,X64Inst>)->List<&2,X64Inst>:
  +c=Bool.pick(U32,a,256,64)
  em(XJcc{13,b},em(XCmpRI{8,Bool.pick(U32,a,32,8)},em(XAluRI{1,8,Bool.pick(U32,a,32,8)},em(XAluRI{0,
    13,c},em(XAluRI{0,3,c},xdc(a,7,em(XLabel{U32.add(b,8)},xdc(a,6,em(XLabel{U32.add(b,9)},em(XJmp{
    U32.add(b,8)},xdc(a,5,em(XJcc{5,U32.add(b,9)},xcd(2,em(XJcc{4,U32.add(b,8)},xcd(16,em(XLabel{
    U32.add(b,6)},xdc(a,4,em(XJcc{4,U32.add(b,6)},xcd(8,em(XLabel{U32.add(b,5)},xni(a,True{},
    U32.add(b,4),em(XJmp{U32.add(b,5)},xni(a,False{},U32.add(b,3),em(XJcc{5,U32.add(b,4)},xcd(4,
    em(XLoad{1,4,16},em(XMovRR{7,13},em(XMovRR{6,11},em(XLabel{U32.add(b,2)},xdc(a,0,em(XJcc{4,
    U32.add(b,2)},xcd(2,xdc(a,1,em(XLabel{U32.add(b,1)},em(XJmp{U32.add(b,2)},xdc(a,2,em(XLabel{
    U32.add(b,7)},em(XJmp{U32.add(b,2)},xdc(a,3,em(XJcc{5,U32.add(b,7)},xcd(16,em(XJcc{5,U32.add(b,
    1)},xcd(1,em(XLabel{b},e))))))))))))))))))))))))))))))))))))))))))))
def xk4()->X64Fn:
  d=em(XStore{4,72,0},em(XAluRR{0,0,2},em(XLoad{2,4,24},em(XShift{8,0,3,False{}},em(XMovRR{0,8},
    em(XJcc{7,90},em(XCmpRR{9,2},em(XLoad{2,4,32},em(XAluRI{1,9,1},em(XAluRR{0,9,0},em(XLoad{0,4,8},
    em(XMovRR{9,8},em(XAluRR{0,8,0},em(XLoad{0,14,8},em(XLoad{8,14,32},xgv(88,False{},2,56,64,
    xgv(80,False{},1,40,48,xgv(72,True{},0,24,32,em(XStore{4,16,0},em(XJcc{14,90},em(XTestRR{0,0},
    em(XLoad{0,14,16},em(XStore{4,8,0},em(XJcc{14,90},em(XTestRR{0,0},em(XAluRI{5,0,4294967288},
    em(XLoad{0,14,0},em(XMovRR{14,6},em(XLoad{15,7,0},em(XSubRsp{120},em(XPush{15},em(XPush{14},
    em(XPush{13},em(XPush{12},em(XPush{3},em(XMovRR{5,4},em(XPush{5},
    Nil{})))))))))))))))))))))))))))))))))))))
  e=em(XLabel{3},em(XJcc{3,90},em(XCmpRR{11,8},em(XJcc{2,3},em(XCmpRR{9,10},em(XJcc{5,3},em(XCmpRR{
    0,2},em(XLoad{2,4,40},em(XLoad{0,4,24},em(XStore{4,88,0},em(XShift{8,0,3,False{}},em(XMovRR{0,
    1},em(XStore{4,80,0},em(XAluRR{0,0,2},em(XLoad{2,4,40},em(XShift{8,0,3,False{}},em(XMovRR{0,10},
    em(XJcc{7,90},em(XCmpRR{11,2},em(XLoad{2,4,48},em(XAluRR{0,11,2},em(XMul{11,1},em(XAluRI{1,11,
    1},em(XAluRR{0,11,0},em(XLoad{0,4,16},em(XMovRR{11,0},em(XAluRR{0,10,2},em(XMul{10,1},em(XMovRR{
    10,0},em(XLoad{0,14,24},em(XLoad{2,14,40},em(XJcc{4,90},em(XTestRR{1,1},em(XLoad{1,14,48},
    d))))))))))))))))))))))))))))))))))
  i=xpl(False{},31,em(XJcc{12,50},em(XCmpRI{8,8},em(XLabel{30},xpl(True{},10,em(XJcc{12,30},
    em(XCmpRI{8,32},em(XLoad{10,4,104},em(XLoad{9,4,88},em(XLoad{13,4,96},em(XLoad{11,4,80},
    em(XLoad{3,4,72},em(XLoad{8,4,8},em(XLoad{12,14,64},em(XXmmRR{xee(15,6),15,15},em(XXmmLoad{62,
    14,112},em(XXmmLoad{61,14,104},em(XXmmLoad{60,14,96},em(XLabel{4},em(XJcc{3,90},em(XCmpRR{11,8},
    em(XJcc{2,4},em(XCmpRR{9,10},em(XJcc{5,4},em(XCmpRR{0,2},em(XLoad{2,4,56},em(XLoad{0,4,24},
    em(XStore{4,104,0},em(XShift{8,0,3,False{}},em(XMovRR{0,1},em(XStore{4,96,0},em(XAluRR{0,0,2},
    em(XLoad{2,4,56},em(XShift{8,0,3,False{}},em(XMovRR{0,10},em(XJcc{7,90},em(XCmpRR{11,2},
    em(XLoad{2,4,64},em(XAluRI{1,11,1},em(XAluRR{0,11,0},em(XLoad{0,4,8},em(XAluRR{0,11,2},em(XMul{
    11,1},em(XAluRI{1,11,1},em(XAluRR{0,11,0},em(XLoad{0,4,16},em(XMovRR{11,0},em(XAluRR{0,10,2},
    em(XMul{10,1},em(XMovRR{10,0},em(XLoad{0,14,24},em(XLoad{2,14,8},em(XJcc{4,90},em(XTestRR{1,1},
    em(XLoad{1,14,56},e)))))))))))))))))))))))))))))))))))))))))))))))))))))))
  j=em(XRet{},em(XPop{5},em(XPop{3},em(XPop{12},em(XPop{13},em(XPop{14},em(XPop{15},em(XAddRsp{120},
    em(XLabel{91},em(XAluRR{7,0,0},em(XLabel{90},em(XJmp{91},em(XMovRI32{0,1},em(XXmmRR{14,0,0},
    em(XLabel{50},i)))))))))))))))
  X64Fn{"$v8m_kern",False{},b5k_list_rev(X64Inst,j)}
def xjs(+h:RaVec<U32>,+d:RaVec<String>,+a:U32,+c:List<&2,X64Fn>,+b:List<&2,IrFn>,+e:Bool)->List<&2,
  X64Fn>: b5k_list_rev(X64Fn,xcf(True{},True{},h,Bool.pick(RaVec<String>,e,ra_vec_set(String,9n,
  262143,"$v8m_kern",d),d),a,low_if(X64R2Scan,True{},_=>xl5(b,xqj(b,X1{RVEmpty{},RVEmpty{},RVEmpty{
  }})),_=>X64R2Scan{RVEmpty{},RVEmpty{}}),b,Bool.pick(List<&2,X64Fn>,e,Con{xk4(),c},c)))
def xjt(e:List<&2,IrFn>,a:U32,i:Xy)->List<&2,X64Fn>:
  Xy{j,g,c}=i
  +b=e
  ra_un_pair(List<&2,IrFn>,Bool,List<&2,X64Fn>,xgu(opt_foldl0(~IrFn,~RaVec<Xh>,~(f=>m=>xqx(xmp(f),
    m)),b,RVEmpty{}),b,Nil{},False{}),d=>h=>xjs(j,g,a,c,d,h))
def xra(+k:U32)->U32: Bool.pick(U32,U32.is_zero(k),6,Bool.pick(U32,U32.is_eq(k,1),8,Bool.pick(U32,
  U32.is_eq(k,2),9,Bool.pick(U32,U32.is_eq(k,3),10,Bool.pick(U32,U32.is_eq(k,4),11,1)))))
def xgw(+a:Bool,c:List<&2,Xo>,+k:U32,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match c:
    case Nil{}: b
    case Con{_,t}: xgw(a,t,U32.add(k,1),em(Bool.pick(X64Inst,a,XLoad{xra(k),1,U32.add(32,U32.mul(k,
      8))},XAluRI{0,xra(k),64}),b))
def xja(+e:RaVec<U32>,+f:Nat,d:List<&2,Xo>,+k:U32,c:List<&2,X64Inst>)->List<&2,X64Inst>:
  match d:
    case Nil{}: c
    case Con{Xo{_,_,_,h},t}:
      +b=xra(k)
      +a=fc(f,h,e)
      +g=xpe(a,0)
      xja(e,f,t,U32.add(k,1),xrk(a,g,em(XXmmRR{xee(0,13),g,1},em(XXmmLoad{33,b,32},em(XXmmLoad{32,b,
        0},c)))))
def xgx(b:List<&2,Xo>,a:List<&2,IrOp>)->List<&2,IrOp>:
  match b:
    case Nil{}: a
    case Con{Xo{_,_,_,c},t}: Con{IFlt{c,0},xgx(t,a)}
def xgy(b:List<&2,U32>,a:List<&2,IrOp>)->List<&2,IrOp>:
  match b:
    case Nil{}: a
    case Con{c,t}: Con{IFlt{c,0},xgy(t,a)}
def xex(b:List<&2,IrOp>,a:List<&2,U32>)->List<&2,U32>:
  match b:
    case Nil{}: a
    case Con{IFlt{d,_},t}: xex(t,Con{d,a})
    case Con{_,t}: xex(t,a)
def xcx(+c:RaVec<U32>,+e:Nat,f:List<&2,IrOp>,a:List<&2,X64Inst>)->List<&2,X64Inst>:
  match f:
    case Nil{}: a
    case Con{IFlt{d,b},t}: xcx(c,e,t,xh2(c,e,IFlt{d,b},a))
    case Con{_,t}: xcx(c,e,t,a)
def xju(+c:RaVec<U32>,+d:Nat,e:IrOp,b:List<&2,X64Inst>)->List<&2,X64Inst>:
  match e:
    case IFlt{_,_}: b
    case a: xh2(c,d,a,b)
def xpm(+f:RaVec<U32>,+g:Nat,+d:List<&2,Xo>,+e:List<&2,U32>,+c:List<&2,IrOp>,+b:U32,j:List<&2,
  X64Inst>)->List<&2,X64Inst>:
  l=xja(f,g,d,0,em(XLabel{1},xcx(f,g,c,xgw(True{},d,0,xi6(1,0,f,g,e,0,j)))))
  +i=xpe(b,0)
  em(XXmmRR{14,0,0},em(XJcc{5,1},em(XAluRI{1,7,1},em(XAluRI{0,2,64},xgw(False{},d,0,em(XXmmStore{2,
    32,49},em(XXmmRR{xee(i,11),1,1},xqv(b,0,em(XXmmStore{2,0,48},em(XXmmRR{xee(i,10),0,1},em(XXmmRR{
    xee(1,6),1,1},xqv(b,0,opt_foldl2(~IrOp,~RaVec<U32>,~Nat,~List<&2,X64Inst>,~(r=>v=>m=>a=>xju(r,v,
    m,a)),f,g,c,l)))))))))))))
def xjv(+d:String,+g:List<&2,Xo>,+b:U32,+e:List<&2,U32>,+f:List<&2,IrOp>,+h:RaVec<U32>,+i:Nat,
  j:U32)->X64Fn: xnf(True{},String.append("$v8a.",String.append("$direct.",d)),x64_align16(U32.add(
  64,U32.mul(j,32))),k=>xpm(h,i,g,e,f,fc(i,b,h),k))
def xmr(i:XP)->X64Fn:
  XP{_,+g,+d,+j,f,_,_,_,+h,_,_,+b,+e,+c,_}=i
  +a=xex(c,e)
  xpc(X64Fn,b5k_regalloc_v4(IrFn{g,d,j,f,False{},False{},False{},Con{IrBlock{0,xgy(a,xgx(h,c)),
    TTailCall{g,Con{0,Con{b,a}}}},Nil{}}}),k=>l=>m=>xjv(d,h,b,e,c,k,l,m))
def xk5(+d:U32,+e:String,+f:U32,+a:U32,+b:List<&2,IrBlock>)->XP:
  +c=Bool.pick(List<&2,IrBlock>,U32.is_le(f,64),opt_self_tc_blks(d,f,b),b)
  +j=ra_vd_of(U32.max(a,f))
  xk7(XP,xgg(j,f,d,c,XC{RVEmpty{},RVEmpty{},False{},False{},False{},False{}}),h=>_=>_=>i=>g=>_=>
    low_if(XP,Bool.and(i,g),_=>xhh(d,e,f,a,j,h,c),_=>xcl()))
def xol(f:IrFn)->XP:
  match f:
    case IrFn{+d,+c,+e,+a,_,False{},False{},+b}: low_if(XP,Bool.and(U32.is_ge(e,4),U32.is_le(e,16)),
      _=>xk5(d,c,e,a,b),_=>xcl())
    case _: xcl()
def xom(m:XP,l:Xy)->Xy:
  match m l:
    case XP{True{},f,b,o,a,g,p,q,h,i,j,r,c,d,e} Xy{s,t,k}: Xy{s,t,Con{xmr(XP{True{},f,b,o,a,g,p,q,h,
      i,j,r,c,d,e}),k}}
    case _ _: l
def xjw(b:Bool,+c:List<&2,IrFn>,d:RaVec<String>,a:U32)->List<&2,X64Fn>:
  match b:
    case True{}: xjt(c,a,opt_foldl0(~IrFn,~Xy,~(+f=>s=>xom(xol(f),xpf(xpd(f),s))),c,Xy{RVEmpty{},d,
      Con{x64_make_apply_stub(),Con{x64_make_main_stub(),Nil{}}}}))
    case False{}: b5k_list_rev(X64Fn,xcf(True{},False{},RVEmpty{},d,a,X64R2Scan{RVEmpty{},RVEmpty{
      }},c,Con{x64_make_apply_stub(),Con{x64_make_main_stub(),Nil{}}}))
def xnk(c:Bool,d:IrProg)->List<&2,X64Fn>:
  match c d:
    case True{} IrProg{+b,_,a,_,_,_,_,_}: xjw(U32.is_le(b5k_list_len(IrFn,b),384),b,
      x64_build_fn_map_go(b,RVEmpty{}),x64_heap_off(a))
    case False{} IrProg{+b,_,a,_,_,_,_,_}: b5k_list_rev(X64Fn,xcf(False{},False{},RVEmpty{},
      x64_build_fn_map_go(b,RVEmpty{}),x64_heap_off(a),X64R2Scan{RVEmpty{},RVEmpty{}},b,
      Con{x64_make_apply_stub(),Con{x64_make_main_stub(),Nil{}}}))
def b5k_codegen(a:IrProg)->List<&2,X64Fn>: xnk(False{},a)
def b5k_codegen_o2(a:IrProg)->List<&2,X64Fn>: xnk(True{},a)
