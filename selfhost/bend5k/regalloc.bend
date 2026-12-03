# bend5k/regalloc.bend — Linear-Scan Register Allocator & Typed X64 Peephole
type RegAllocRes is Data:
  RegAllocRes{reg_map: RaVec<U32>,vd: Nat,used_callee: List<&2,U32>,spill_count: U32}
type RaIv is Data:
  RaIv{vid: U32,start: U32,end: U32,uses: U32,luses: U32,seen: Bool}
type RaEdge is Data:
  RaEdge{lstart: U32,bend: U32,is_tail: Bool}
type RaScan is Data:
  RaScan{ivs: RaVec<RaIv>,bs: RaVec<U32>,cb: RaVec<U32>,nc: U32,rb: RaVec<U32>,nr: U32,
    edges: List<&2,RaEdge>,f32s: RaVec<Bool>,nf32s: RaVec<Bool>,hints: RaVec<U32>,cvals: RaVec<U32>,
    idx: U32}
def ra_un_pair(-A: Type,-B: Type,-R: Type,p: A & B,k: A -> B -> R) -> R:
  (a,b) = p
  k(a,b)
def r6(vd: Nat,idx: U32,t: RaVec<U32>) -> U32: ra_vec_get(U32,vd,0,idx,t)
def raa(vd: Nat,idx: U32,v: U32,t: RaVec<U32>) -> RaVec<U32>: ra_vec_set(U32,vd,idx,v,t)
def rab_k(+vd: Nat,+w_add: U32,+lw_add: U32,ivs: RaVec<RaIv>,+v: U32,+idx: U32,
  iv: RaIv) -> RaVec<RaIv>:
  RaIv{_,s,e,u,lu,seen} = iv
  iv2 = Bool.pick(RaIv,seen,RaIv{v,U32.min(s,idx),U32.max(e,idx),U32.min(U32.add(u,w_add),16000000),
    U32.min(U32.add(lu,lw_add),16000000),True{}},RaIv{v,idx,idx,U32.min(U32.max(w_add,1),16000000),
    U32.min(lw_add,16000000),True{}})
  ra_vec_set(RaIv,vd,v,iv2,ivs)
def rab(+vd: Nat,+bw: U32,+ivs: RaVec<RaIv>,+v: U32,+idx: U32,+dw: U32) -> RaVec<RaIv>:
  +w_add = U32.mul(dw,bw)
  +lw_add = u32_sel(U32.is_gt(bw,1),w_add,0)
  rab_k(vd,w_add,lw_add,ivs,v,idx,ra_vec_get(RaIv,vd,RaIv{v,idx,idx,0,0,False{}},v,ivs))
def ra_sn(iv: RaIv) -> Bool:
  RaIv{_,_,_,_,_,sn} = iv
  sn
def rac(vd: Nat,bw: U32,ivs: RaVec<RaIv>,v: U32,idx: U32) -> RaVec<RaIv>: rab(vd,bw,ivs,v,idx,1)
def rad(+vd: Nat,+bw: U32,ivs: RaVec<RaIv>,a: U32,b: U32,+idx: U32) -> RaVec<RaIv>:
  rab(vd,bw,rab(vd,bw,ivs,a,idx,1),b,idx,1)
def rae(+vd: Nat,bw: U32,+ivs: RaVec<RaIv>,+r: U32,idx: U32,+bop: U32,
  cvals: RaVec<U32>) -> RaVec<RaIv>:
  +cv = r6(vd,r,cvals)
  skip = Bool.or(Bool.and(Bool.or(U32.is_le(bop,1),Bool.or(U32.is_eq(bop,15),u32_in(bop,5,7))),
    u32_eq2(cv,1,2)),Bool.and(u32_eq3(bop,8,9,16),U32.is_eq(cv,1)))
  opt_if(RaVec<RaIv>,skip,_=>ivs,_=>rab(vd,bw,ivs,r,idx,2))
def ra_vec_set_if(-A: Data,d: Nat,cond: Bool,idx: U32,val: A,t: RaVec<A>) -> RaVec<A>:
  opt_rv_put(A,cond,d,idx,val,t)
def ra_vec_set_all(-A: Data,+vd: Nat,+val: A,vs: List<&2,U32>,t: RaVec<A>) -> RaVec<A>:
  match vs:
    case Nil{}: t
    case Con{v,r}: ra_vec_set_all(A,vd,val,r,ra_vec_set(A,vd,v,val,t))
def raf(+vd: Nat,+d: U32,+val: U32,+cvals: RaVec<U32>) -> RaVec<U32>:
  +cv = u32_sel(U32.is_ne(r6(vd,d,cvals),0),4,u32_sel(U32.is_lt(val,64),1,
    u32_sel(U32.is_lt(val,2147483647),2,3)))
  raa(vd,d,cv,cvals)
def rag(+vd: Nat,+bw: U32,vs: List<&2,U32>,ivs: RaVec<RaIv>,+idx: U32,+dw: U32) -> RaVec<RaIv>:
  match vs:
    case Nil{}: ivs
    case Con{v,t}: rag(vd,bw,t,rab(vd,bw,ivs,v,idx,dw),idx,dw)
def rah(+vd: Nat,+bw: U32,+same: Bool,+hs: RaVec<U32>,args: List<&2,U32>,+i: U32,ivs: RaVec<RaIv>,
  +idx: U32) -> RaVec<RaIv>:
  match args:
    case Nil{}: ivs
    case Con{+a,t}:
      +coal = Bool.and(same,U32.is_eq(a,i))
      rah(vd,bw,same,hs,t,U32.add(i,1),rab(vd,bw,ivs,a,idx,u32_sel(coal,0,2)),idx)
def rai(vd: Nat,+d: U32,+s: U32,hs: RaVec<U32>) -> RaVec<U32>:
  ra_vec_set_if(U32,vd,U32.is_ne(d,s),d,U32.add(s,1),hs)
def raj(+vd: Nat,+bw: U32,+aop: U32,is_a: Bool,+ds: List<&2,U32>,+args: List<&2,U32>,
  ivs: RaVec<RaIv>,+hs: RaVec<U32>,+idx: U32) -> RaVec<RaIv> & RaVec<U32>:
  match is_a ds args:
    case True{} Con{+da,dt} Con{+a,at}: (rag(vd,bw,dt,rab(vd,bw,
      rag(vd,bw,at,rab(vd,bw,ivs,a,idx,0),idx,2),da,idx,Bool.to_u32(U32.is_eq(aop,78))),idx,1),
      Bool.pick(RaVec<U32>,U32.is_eq(aop,78),hs,rai(vd,da,a,hs)))
    case True{} Nil{} Con{a,at}: (rag(vd,bw,at,rab(vd,bw,ivs,a,idx,0),idx,2),hs)
    case _ _ _: (rag(vd,bw,ds,rag(vd,bw,args,ivs,idx,1),idx,1),hs)
def rak(+vd: Nat,n: Nat,+v: U32,ivs: RaVec<RaIv>) -> RaVec<RaIv>:
  match n:
    case 0n: ivs
    case 1n+p: rak(vd,p,U32.add(v,1),rac(vd,1,ivs,v,0))
def ral(vd: Nat,cond: Bool,v: U32,m: RaVec<Bool>) -> RaVec<Bool>:
  ra_vec_set_if(Bool,vd,cond,v,True{},m)
def ram(+vd: Nat,+cond: Bool,a: U32,b: U32,m: RaVec<Bool>) -> RaVec<Bool>:
  ral(vd,cond,b,ral(vd,cond,a,m))
def ran(same_fn: Bool,+vd: Nat,args: List<&2,U32>,+i: U32,+hs: RaVec<U32>) -> RaVec<U32>:
  match same_fn args:
    case True{} Con{+a,t}:
      ran(True{},vd,t,U32.add(i,1),ra_vec_set_if(U32,vd,U32.is_ne(a,i),a,U32.add(i,1),hs))
    case _ _: hs
def rao(+cd: Nat,st: RaScan,+kind: U32,ivs: RaVec<RaIv>,es: List<&2,RaEdge>,f32s: RaVec<Bool>,
  nf32s: RaVec<Bool>,hs: RaVec<U32>,cvals: RaVec<U32>) -> RaScan:
  RaScan{_,bs,cb,+nc,rb,+nr,_,_,_,_,_,+idx} = st
  RaScan{ivs,bs,ra_vec_set_if(U32,cd,U32.is_ne(nc,0),idx,nc,cb),
    u32_sel(U32.is_eq(kind,2),U32.add(nc,1),nc),ra_vec_set_if(U32,cd,U32.is_ne(nr,0),idx,nr,rb),
    u32_sel(U32.is_ne(kind,0),U32.add(nr,1),nr),es,f32s,nf32s,hs,cvals,U32.add(idx,1)}
def rap(+cd: Nat,+st: RaScan,+kind: U32,ivs: RaVec<RaIv>,nf32s: RaVec<Bool>) -> RaScan:
  RaScan{_,_,_,_,_,_,es,f32s,_,hs,cvals,_} = st
  rao(cd,st,kind,ivs,es,f32s,nf32s,hs,cvals)
def ra_is_nonempty(xs: List<&2,U32>) -> Bool:
  match xs:
    case Nil{}: False{}
    case Con{_,_}: True{}
def raq(+vd: Nat,cd: Nat,+track_f: Bool,+bw: U32,+st: RaScan,op: IrOp) -> RaScan:
  RaScan{+ivs,_,_,_,_,_,es,+f32s,+nf32s,+hs,+cvals,+idx} = st
  match op:
    case IConst{+d,val}:
      rao(cd,st,0,rac(vd,bw,ivs,d,idx),es,f32s,ral(vd,track_f,d,nf32s),hs,raf(vd,d,val,cvals))
    case IFlt{+d,_}: rao(cd,st,0,rac(vd,bw,ivs,d,idx),es,ral(vd,track_f,d,f32s),nf32s,hs,
      raf(vd,d,2147483647,cvals))
    case ICopy{+d,+s}:
      +pv = r6(vd,d,cvals)
      hs2 = opt_if(RaVec<U32>,ra_sn(ra_vec_get(RaIv,vd,RaIv{d,0,0,0,0,False{}},d,ivs)),_=>
        ra_vec_set_if(U32,vd,Bool.and(U32.is_ne(d,s),U32.is_zero(r6(vd,s,hs))),s,U32.add(d,1),hs),
        _=>rai(vd,d,s,hs))
      rao(cd,st,0,rac(vd,bw,rab(vd,bw,ivs,s,idx,u32_sel(U32.is_eq(d,s),1,2)),d,idx),es,
        ral(vd,Bool.and(track_f,ra_vec_get(Bool,vd,False{},s,f32s)),d,f32s),
        ral(vd,Bool.and(track_f,ra_vec_get(Bool,vd,False{},s,nf32s)),d,nf32s),hs2,
        ra_vec_set_if(U32,vd,Bool.and(U32.is_ne(pv,0),U32.is_ne(pv,4)),d,4,cvals))
    case IBin{+d,+bop,+l,+r}:
      +isf = u32_in(bop,10,13)
      rao(cd,st,0,rac(vd,bw,rae(vd,bw,rab(vd,bw,ivs,l,idx,2),r,idx,bop,cvals),d,idx),es,
        ral(vd,Bool.and(track_f,isf),d,ram(vd,Bool.and(track_f,isf),l,r,f32s)),
        ral(vd,Bool.and(track_f,Bool.not(isf)),d,ram(vd,Bool.and(track_f,Bool.not(isf)),l,r,nf32s)),
        rai(vd,d,l,hs),cvals)
    case IUn{+d,+uop,+s}: rao(cd,st,0,rac(vd,bw,rab(vd,bw,ivs,s,idx,2),d,idx),es,
      ral(vd,Bool.and(track_f,Bool.or(U32.is_eq(uop,2),u32_eq2(uop,3,5))),s,
      ral(vd,Bool.and(track_f,u32_in(uop,2,4)),d,f32s)),
      ral(vd,Bool.and(track_f,Bool.or(U32.is_lt(uop,2),U32.is_eq(uop,4))),s,
      ral(vd,Bool.and(track_f,Bool.or(U32.is_lt(uop,2),U32.is_eq(uop,5))),d,nf32s)),rai(vd,d,s,hs),
      cvals)
    case ICmp{+d,+cop,+l,+r}:
      +isf = U32.is_ge(cop,6)
      rao(cd,st,0,rac(vd,bw,rae(vd,bw,rab(vd,bw,ivs,l,idx,2),r,idx,u32_sel(isf,99,0),cvals),d,idx),
        es,ram(vd,Bool.and(track_f,isf),l,r,f32s),ram(vd,Bool.and(track_f,Bool.not(isf)),l,r,
        ral(vd,track_f,d,nf32s)),hs,cvals)
    case ICallDirect{d,cfid,args}: rap(cd,st,u32_sel(U32.is_ge(cfid,131072),1,2),
      rac(vd,bw,rag(vd,bw,args,ivs,idx,1),d,idx),nf32s)
    case ICallClosure{+d,_,caps}:
      rap(cd,st,2,rac(vd,bw,rag(vd,bw,caps,ivs,idx,1),d,idx),ral(vd,track_f,d,nf32s))
    case IApply{+d,+clo,arg}:
      rap(cd,st,2,rad(vd,bw,rac(vd,bw,ivs,clo,idx),arg,d,idx),ram(vd,track_f,d,clo,nf32s))
    case ICtor{+d,_,+fs}: rap(cd,st,Bool.to_u32(ra_is_nonempty(fs)),
      rac(vd,bw,rag(vd,bw,fs,ivs,idx,1),d,idx),ral(vd,track_f,d,nf32s))
    case ITake{+ds,+s}: rap(cd,st,Bool.to_u32(ra_is_nonempty(ds)),
      rag(vd,bw,ds,rac(vd,bw,ivs,s,idx),idx,1),ral(vd,track_f,s,nf32s))
    case ITag{+d,+s}:
      rao(cd,st,0,rad(vd,bw,ivs,s,d,idx),es,f32s,ram(vd,track_f,d,s,nf32s),rai(vd,d,s,hs),cvals)
    case IKeep{d,s}: rap(cd,st,1,rad(vd,bw,ivs,s,d,idx),nf32s)
    case ISink{s}: rap(cd,st,1,rac(vd,bw,ivs,s,idx),nf32s)
    case IReuse{+d,+sl,_,+fs}: rap(cd,st,Bool.to_u32(ra_is_nonempty(fs)),
      rad(vd,bw,rag(vd,bw,fs,ivs,idx,1),sl,d,idx),ram(vd,track_f,d,sl,nf32s))
    case IStatic{+d,_}: rap(cd,st,0,rac(vd,bw,ivs,d,idx),ral(vd,track_f,d,nf32s))
    case IArrOp{ds,+aop,args}:
      is_a = Bool.or(u32_in(aop,72,75),u32_in(aop,78,79))
      ra_un_pair(RaVec<RaIv>,RaVec<U32>,RaScan,raj(vd,bw,aop,is_a,ds,args,ivs,hs,idx),ivs1=>hs1=>
        rao(cd,st,1,ivs1,es,f32s,nf32s,hs1,cvals))
    case IAlloca{+d,_}: rap(cd,st,0,rac(vd,bw,ivs,d,idx),ral(vd,track_f,d,nf32s))
    case ILoad{+d,+b,_}: rap(cd,st,0,rad(vd,bw,ivs,b,d,idx),ram(vd,track_f,d,b,nf32s))
    case IStore{+b,_,v}: rap(cd,st,0,rad(vd,bw,ivs,b,v,idx),ral(vd,track_f,b,nf32s))
    case IMutField{+o,_,v}: rap(cd,st,1,rad(vd,bw,ivs,o,v,idx),ral(vd,track_f,o,nf32s))
    case ILut{+d,+iv,_,_}: rap(cd,st,0,rad(vd,bw,ivs,iv,d,idx),ram(vd,track_f,d,iv,nf32s))
    case IFail{_}: rap(cd,st,2,ivs,nf32s)
def rar(+vd: Nat,+cd: Nat,+track_f: Bool,+bw: U32,ops: List<&2,IrOp>,st: RaScan) -> RaScan:
  match ops:
    case Nil{}: st
    case Con{op,t}: rar(vd,cd,track_f,bw,t,raq(vd,cd,track_f,bw,st,op))
def ras(bs: RaVec<U32>,tgt: U32,idx: U32,is_tail: Bool,+es: List<&2,RaEdge>) -> List<&2,RaEdge>:
  +s1 = r6(8n,tgt,bs)
  Bool.pick(List<&2,RaEdge>,U32.is_zero(s1),es,Con{RaEdge{U32.sub(s1,1),idx,is_tail},es})
def rat(+bs: RaVec<U32>,arms: List<&2,IrSwitchArm>,+idx: U32,es: List<&2,
  RaEdge>) -> List<&2,RaEdge>:
  match arms:
    case Nil{}: es
    case Con{IrArm{_,tgt},t}: rat(bs,t,idx,ras(bs,tgt,idx,False{},es))
def rau(+vd: Nat,cd: Nat,track_f: Bool,fn_fid: U32,+bw: U32,+st: RaScan,term: IrTerm) -> RaScan:
  RaScan{ivs,+bs,_,_,_,_,+es,f32s,nf32s,+hs,cvals,+idx} = st
  match term:
    case TJmp{tgt}: rao(cd,st,0,ivs,ras(bs,tgt,idx,False{},es),f32s,nf32s,hs,cvals)
    case TBr{+c,tb,eb}: rao(cd,st,0,rab(vd,bw,ivs,c,idx,2),
      ras(bs,eb,idx,False{},ras(bs,tb,idx,False{},es)),f32s,ral(vd,track_f,c,nf32s),hs,cvals)
    case TSwitch{+sc,arms,db}: rao(cd,st,0,rab(vd,bw,ivs,sc,idx,2),
      ras(bs,db,idx,False{},rat(bs,arms,idx,es)),f32s,ral(vd,track_f,sc,nf32s),hs,cvals)
    case TRet{v}: rap(cd,st,0,rac(vd,1,ivs,v,idx),nf32s)
    case TTailCall{fid,+args}:
      +same = U32.is_eq(fid,fn_fid)
      +hs1 = ran(same,vd,args,0,hs)
      +ivs1 = rah(vd,bw,same,hs1,args,0,ivs,idx)
      rao(cd,st,u32_sel(U32.is_gt(b5k_list_len(U32,args),32),2,0),ivs1,
        Bool.pick(List<&2,RaEdge>,same,ras(bs,0,idx,True{},es),es),f32s,nf32s,hs1,cvals)
    case TFail{_}: rap(cd,st,2,ivs,nf32s)
type RaLoopScan is Data:
  RaLoopScan{b_ord: RaVec<U32>,max_be: RaVec<U32>,hdrs: List<&2,U32>}
type RaLoopDiff is Data:
  RaLoopDiff{inc: RaVec<U32>,dec: RaVec<U32>,has_loop: Bool}
def rav_go(s1: U32,ord: U32,b_ord: RaVec<U32>,+max_be: RaVec<U32>,+hdrs: List<&2,
  U32>) -> RaLoopScan:
  match s1:
    case 0: RaLoopScan{b_ord,max_be,hdrs}
    case s:
      +ls = U32.sub(s,1)
      +prev = r6(8n,ls,max_be)
      +be1 = U32.add(ord,1)
      nmax = u32_sel(U32.is_gt(be1,prev),be1,prev)
      RaLoopScan{b_ord,raa(8n,ls,nmax,max_be),Bool.pick(List<&2,U32>,U32.is_zero(prev),Con{ls,hdrs},
        hdrs)}
def rav(+tgt: U32,ord: U32,st: RaLoopScan) -> RaLoopScan:
  RaLoopScan{+b_ord,max_be,hdrs} = st
  rav_go(r6(8n,tgt,b_ord),ord,b_ord,max_be,hdrs)
def ray(arms: List<&2,IrSwitchArm>,+ord: U32,st: RaLoopScan) -> RaLoopScan:
  match arms:
    case Nil{}: st
    case Con{IrArm{_,tgt},t}: ray(t,ord,rav(tgt,ord,st))
def ra1(hdrs: List<&2,U32>,+max_be: RaVec<U32>,+inc: RaVec<U32>,+dec: RaVec<U32>,
  any: Bool) -> RaLoopDiff:
  match hdrs:
    case Nil{}: RaLoopDiff{inc,dec,any}
    case Con{+ls,t}:
      +be_next = ra_vec_get(U32,8n,1,ls,max_be)
      +dec1 = raa(8n,be_next,U32.add(r6(8n,be_next,dec),1),dec)
      ra1(t,max_be,raa(8n,ls,U32.add(r6(8n,ls,inc),1),inc),dec1,True{})
def raz(+fn_fid: U32,blks: List<&2,IrBlock>,+ord: U32,st: RaLoopScan) -> RaLoopDiff:
  match blks st:
    case Nil{} RaLoopScan{_,max_be,hdrs}: ra1(hdrs,max_be,RVEmpty{},RVEmpty{},False{})
    case Con{IrBlock{bid,_,TJmp{tgt}},t} RaLoopScan{b_ord,max_be,hdrs}:
      raz(fn_fid,t,U32.add(ord,1),rav(tgt,ord,RaLoopScan{raa(8n,bid,U32.add(ord,1),b_ord),max_be,
        hdrs}))
    case Con{IrBlock{bid,_,TBr{_,tb,eb}},t} RaLoopScan{b_ord,max_be,hdrs}:
      raz(fn_fid,t,U32.add(ord,1),rav(eb,ord,rav(tb,ord,
        RaLoopScan{raa(8n,bid,U32.add(ord,1),b_ord),max_be,hdrs})))
    case Con{IrBlock{bid,_,TSwitch{_,arms,db}},t} RaLoopScan{b_ord,max_be,hdrs}:
      raz(fn_fid,t,U32.add(ord,1),rav(db,ord,ray(arms,ord,
        RaLoopScan{raa(8n,bid,U32.add(ord,1),b_ord),max_be,hdrs})))
    case Con{IrBlock{bid,_,TTailCall{fid,_}},t} RaLoopScan{b_ord,max_be,hdrs}:
      +st0: RaLoopScan = RaLoopScan{raa(8n,bid,U32.add(ord,1),b_ord),max_be,hdrs}
      raz(fn_fid,t,U32.add(ord,1),opt_if(RaLoopScan,U32.is_eq(fid,fn_fid),_=>rav(0,ord,st0),_=>st0))
    case Con{IrBlock{bid,_,_},t} RaLoopScan{b_ord,max_be,hdrs}:
      raz(fn_fid,t,U32.add(ord,1),RaLoopScan{raa(8n,bid,U32.add(ord,1),b_ord),max_be,hdrs})
def ra4(fn_fid: U32,+dep1: U32,term: IrTerm) -> U32:
  match term:
    case TRet{_}: 0
    case TFail{_}: 0
    case TTailCall{fid,_}: u32_sel(U32.is_eq(fid,fn_fid),U32.min(dep1,1),0)
    case _: dep1
def ra5(blks: List<&2,IrBlock>,+vd: Nat,+cd: Nat,+track_f: Bool,+fn_fid: U32,+ld: RaLoopDiff,
  +ord: U32,+dep: U32,st: RaScan) -> RaScan:
  match blks ld st:
    case Nil{} _ _: st
    case Con{IrBlock{bid,ops,+tm},t} RaLoopDiff{+li,+ld,+hl} RaScan{iv,bs,cb,nc,rb,nr,es,f3,nf,hs,
      cv,+ix}:
      +dep1 = opt_if(U32,hl,_=>U32.sub(U32.add(dep,r6(8n,ord,li)),r6(8n,ord,ld)),_=>0)
      +bw = U32.shln(1,U32.to_nat(U32.mul(U32.min(ra4(fn_fid,dep1,tm),4),4)))
      st0: RaScan = RaScan{iv,raa(8n,bid,U32.add(ix,1),bs),cb,nc,rb,nr,es,f3,nf,hs,cv,ix}
      st1 = rau(vd,cd,track_f,fn_fid,bw,rar(vd,cd,track_f,bw,ops,st0),tm)
      ra5(t,vd,cd,track_f,fn_fid,RaLoopDiff{li,ld,hl},U32.add(ord,1),dep1,st1)
def ra6(+arity: U32,es: List<&2,RaEdge>,iv: RaIv) -> RaIv:
  match es iv:
    case Nil{} _: iv
    case Con{RaEdge{+ls,be,is_tail},t} RaIv{+v,+s,+e,u,lu,seen}:
      ra6(arity,t,RaIv{v,s,u32_sel(Bool.and(Bool.not(Bool.and(is_tail,U32.is_lt(v,arity))),
        Bool.and(U32.is_le(s,ls),U32.is_ge(e,ls))),U32.max(e,be),e),u,lu,seen})
def ra7(+arity: U32,es: List<&2,RaEdge>,iv: RaIv) -> RaIv:
  match es:
    case Nil{}: iv
    case Con{e1,Nil{}}: ra6(arity,Con{e1,Nil{}},iv)
    case Con{+e1,Con{+e2,+t}}: ra6(arity,Con{e1,Con{e2,t}},ra6(arity,Con{e1,Con{e2,t}},iv))
type RaParts is Data:
  RaParts{cross: List<&2,RaIv>,xmm_nc: List<&2,RaIv>,gpr_nc: List<&2,RaIv>}
def ra8_k(+cd: Nat,+chk_rb: Bool,+is_f: Bool,+is_sc: Bool,+cb: RaVec<U32>,+rb: RaVec<U32>,
  +cr: List<&2,RaIv>,+xm: List<&2,RaIv>,+nc: List<&2,RaIv>,iv: RaIv) -> RaParts:
  RaIv{+v2,+s2,+e2,+u2,+lu2,_} = iv
  +s1 = U32.add(s2,1)
  +w2 = u32_sel(is_sc,U32.max(U32.shrn(u2,1n),1),u2)
  Bool.pick(RaParts,U32.is_gt(r6(cd,e2,cb),r6(cd,s1,cb)),
    RaParts{Con{RaIv{v2,s2,e2,w2,lu2,True{}},cr},xm,nc},
    Bool.pick(RaParts,Bool.and(is_f,Bool.or(Bool.not(chk_rb),
    Bool.not(U32.is_gt(r6(cd,e2,rb),r6(cd,s1,rb))))),
    RaParts{cr,Con{RaIv{v2,s2,e2,w2,lu2,False{}},xm},nc},
    RaParts{cr,xm,Con{RaIv{v2,s2,e2,w2,lu2,False{}},nc}}))
def ra8(+cd: Nat,+chk_rb: Bool,+arity: U32,iv: RaIv,+is_f: Bool,+cval: U32,+cb: RaVec<U32>,
  +rb: RaVec<U32>,+es: List<&2,RaEdge>,pts: RaParts) -> RaParts:
  match iv pts:
    case RaIv{_,_,_,_,_,False{}} _: pts
    case RaIv{v,+s,+e,u,lu,True{}} RaParts{+cr,+xm,+nc}:
      +is_sc = u32_eq2(cval,1,2)
      opt_if(RaParts,Bool.and(U32.is_eq(s,e),is_sc),_=>RaParts{cr,xm,nc},_=>
        ra8_k(cd,chk_rb,is_f,is_sc,cb,rb,cr,xm,nc,ra7(arity,es,RaIv{v,s,e,u,lu,True{}})))
def ra9(+vd: Nat,+cd: Nat,+chk_rb: Bool,+track_f: Bool,+arity: U32,n: Nat,+v: U32,+ivs: RaVec<RaIv>,
  +cvals: RaVec<U32>,+cb: RaVec<U32>,+rb: RaVec<U32>,+es: List<&2,RaEdge>,+f32s: RaVec<Bool>,
  +nf32s: RaVec<Bool>,pts: RaParts) -> RaParts:
  match n:
    case 0n: pts
    case 1n+p: ra9(vd,cd,chk_rb,track_f,arity,p,U32.add(v,1),ivs,cvals,cb,rb,es,f32s,nf32s,
      ra8(cd,chk_rb,arity,ra_vec_get(RaIv,vd,RaIv{v,0,0,0,0,False{}},v,ivs),
      Bool.and(track_f,Bool.and(ra_vec_get(Bool,vd,False{},v,f32s),
      Bool.not(ra_vec_get(Bool,vd,False{},v,nf32s)))),r6(vd,v,cvals),cb,rb,es,pts))
def rba(xs: List<&2,RaIv>) -> List<&2,RaIv>:
  match xs:
    case Nil{}: Nil{}
    case Con{x,Nil{}}: Con{x,Nil{}}
    case Con{x,Con{_,t}}: Con{x,rba(t)}
type RaMergeSt is Data:
  RaMergeSt{xs: List<&2,RaIv>,ys: List<&2,RaIv>,acc: List<&2,RaIv>}
def rbb(fuel: Nat,st: RaMergeSt) -> List<&2,RaIv>:
  match fuel st:
    case 0n RaMergeSt{xs,ys,acc}: b5k_list_rev_go(RaIv,acc,b5k_list_app(RaIv,xs,ys))
    case 1n+p RaMergeSt{Nil{},ys,acc}: b5k_list_rev_go(RaIv,acc,ys)
    case 1n+p RaMergeSt{xs,Nil{},acc}: b5k_list_rev_go(RaIv,acc,xs)
    case 1n+p RaMergeSt{Con{RaIv{+va,+sa,+ea,+ua,+lua,+sna},+xt},
      Con{RaIv{+vb,+sb,+eb,+ub,+lub,+snb},+yt},+acc}:
      +xa: RaIv = RaIv{va,sa,ea,ua,lua,sna}
      +yb: RaIv = RaIv{vb,sb,eb,ub,lub,snb}
      ge = Bool.or(U32.is_lt(sa,sb),Bool.and(U32.is_eq(sa,sb),U32.is_ge(ua,ub)))
      rbb(p,Bool.pick(RaMergeSt,ge,RaMergeSt{xt,Con{yb,yt},Con{xa,acc}},
        RaMergeSt{Con{xa,xt},yt,Con{yb,acc}}))
def rbc(+d: Nat,xs: List<&2,RaIv>) -> List<&2,RaIv>:
  match d xs:
    case 0n _: xs
    case _ Nil{}: Nil{}
    case _ Con{x,Nil{}}: Con{x,Nil{}}
    case 1n+p Con{x,Con{y,+t}}:
      +a = rbc(p,Con{x,rba(t)})
      +b = rbc(p,rba(Con{y,t}))
      rbb(U32.to_nat(U32.add(b5k_list_len(RaIv,a),b5k_list_len(RaIv,b))),RaMergeSt{a,b,Nil{}})
type RaSlot is Data:
  RaSlot{reg: U32,vid: U32,start: U32,last_end: U32,weight: U32,used: Bool}
type RaTry is Data:
  RaTry{ok: Bool,reg: U32,pool: List<&2,RaSlot>}
type RaMin is Data:
  RaMin{found: Bool,reg: U32,vid: U32,start: U32,weight: U32,last_end: U32}
type RaSpills is Data:
  RaSpills{cnt: U32,svid: RaVec<U32>,send: RaVec<U32>}
type RaAllocSt is Data:
  RaAllocSt{rmap: RaVec<U32>,callee: List<&2,RaSlot>,caller: List<&2,RaSlot>,leaf: List<&2,RaSlot>,
    spills: RaSpills}
def rbd(+mode: U32,pool: List<&2,RaSlot>,found: Bool,+reg: U32,+pref: U32,+src: U32,
  +only_used: Bool,+v: U32,+s: U32,+e: U32,+w: U32,acc: List<&2,RaSlot>) -> RaTry:
  match pool found:
    case rest True{}: RaTry{True{},reg,b5k_list_rev_go(RaSlot,acc,rest)}
    case Nil{} False{}: RaTry{False{},0,b5k_list_rev(RaSlot,acc)}
    case Con{RaSlot{+r,+ov,os,+le,ow,+u},t} False{}:
      +free = Bool.or(Bool.not(u),U32.is_lt(le,s))
      +hit = Bool.pick(Bool,U32.is_zero(mode),free,Bool.pick(Bool,U32.is_eq(mode,1),
        Bool.and(U32.is_eq(r,pref),Bool.or(Bool.and(u,Bool.and(U32.is_eq(ov,src),U32.is_le(le,s))),
        Bool.and(Bool.not(only_used),free))),U32.is_eq(r,pref)))
      rbd(mode,t,hit,r,pref,src,only_used,v,s,e,w,Con{Bool.pick(RaSlot,hit,RaSlot{r,v,s,e,w,True{}},
        RaSlot{r,ov,os,le,ow,u}),acc})
def rbe(pool: List<&2,RaSlot>,v: U32,s: U32,e: U32,w: U32) -> RaTry:
  rbd(0,pool,False{},0,0,0,False{},v,s,e,w,Nil{})
def rbf_k(tr: RaTry,fb: Bool,v: U32,s: U32,e: U32,w: U32) -> RaTry:
  RaTry{ok,r,+pl} = tr
  opt_if(RaTry,ok,_=>RaTry{True{},r,pl},_=>opt_if(RaTry,fb,_=>rbe(pl,v,s,e,w),_=>
    RaTry{False{},0,pl}))
def rbf(+vd: Nat,hints: RaVec<U32>,rmap: RaVec<U32>,+pool: List<&2,RaSlot>,+only_used: Bool,
  +fb: Bool,+v: U32,+s: U32,+e: U32,+w: U32) -> RaTry:
  +h = r6(vd,v,hints)
  +src = U32.sub(h,1)
  +p = u32_sel(U32.is_ne(h,0),r6(vd,src,rmap),0)
  opt_if(RaTry,Bool.and(U32.is_ne(p,0),U32.is_lt(p,100)),_=>
    rbf_k(rbd(1,pool,False{},0,p,src,only_used,v,s,e,w,Nil{}),fb,v,s,e,w),_=>
    opt_if(RaTry,fb,_=>rbe(pool,v,s,e,w),_=>RaTry{False{},0,pool}))
def rbg(pool: List<&2,RaSlot>,cur: RaMin) -> RaMin:
  match pool cur:
    case Nil{} _: cur
    case Con{RaSlot{r,vid,st,le,w,_},t} RaMin{False{},_,_,_,_,_}: rbg(t,RaMin{True{},r,vid,st,w,le})
    case Con{RaSlot{r,vid,st,+le,+w,_},t} RaMin{True{},cr,cv,cs,+cw,+cle}:
      better = Bool.or(U32.is_lt(w,cw),Bool.and(U32.is_eq(w,cw),U32.is_gt(le,cle)))
      rbg(t,Bool.pick(RaMin,better,RaMin{True{},r,vid,st,w,le},RaMin{True{},cr,cv,cs,cw,cle}))
type RaEvictRes is Data:
  RaEvictRes{rmap: RaVec<U32>,pool: List<&2,RaSlot>,spills: RaSpills}
def rbh(+vd: Nat,+v: U32,s: U32,+e: U32,hints: RaVec<U32>,+rm: RaVec<U32>,pl: List<&2,RaSlot>,
  sp: RaSpills) -> RaEvictRes:
  RaSpills{+c,+sv,+se} = sp
  +h = r6(vd,v,hints)
  +src = U32.sub(h,1)
  +p = u32_sel(U32.is_ne(h,0),r6(vd,src,rm),0)
  +sl = u32_sel(U32.is_ge(p,100),U32.sub(p,100),0)
  +ok = Bool.and(U32.is_ge(p,100),Bool.and(U32.is_eq(ra_vec_get(U32,vd,4294967295,sl,sv),src),
    U32.is_le(ra_vec_get(U32,vd,4294967295,sl,se),s)))
  +us = u32_sel(ok,sl,c)
  RaEvictRes{raa(vd,v,U32.add(100,us),rm),pl,RaSpills{u32_sel(ok,c,U32.add(c,1)),raa(vd,us,v,sv),
    raa(vd,us,e,se)}}
def rbi_k(+vd: Nat,+v: U32,+mr: U32,+mvid: U32,+c: U32,+mle: U32,rm: RaVec<U32>,sv: RaVec<U32>,
  se: RaVec<U32>,tr: RaTry) -> RaEvictRes:
  RaTry{_,_,pl2} = tr
  RaEvictRes{raa(vd,v,mr,raa(vd,mvid,U32.add(100,c),rm)),pl2,
    RaSpills{U32.add(c,1),raa(vd,c,mvid,sv),raa(vd,c,mle,se)}}
def rbi(+vd: Nat,mn: RaMin,+v: U32,+s: U32,+e: U32,+w: U32,+hints: RaVec<U32>,+rm: RaVec<U32>,
  +pl: List<&2,RaSlot>,sp: RaSpills) -> RaEvictRes:
  RaMin{found,+mr,+mvid,_,+mw,+mle} = mn
  RaSpills{+c,+sv,+se} = sp
  opt_if(RaEvictRes,Bool.and(found,Bool.or(U32.is_gt(w,mw),
    Bool.and(U32.is_eq(w,mw),U32.is_gt(mle,e)))),_=>rbi_k(vd,v,mr,mvid,c,mle,rm,sv,se,
    rbd(2,pl,False{},0,mr,0,False{},v,s,e,w,Nil{})),_=>rbh(vd,v,s,e,hints,rm,pl,RaSpills{c,sv,se}))
def rbj(+which: U32,ev: RaEvictRes,+ce: List<&2,RaSlot>,+cr: List<&2,RaSlot>,+lf: List<&2,
  RaSlot>) -> RaAllocSt:
  RaEvictRes{+rm,+p2,+sp} = ev
  Bool.pick(RaAllocSt,U32.is_zero(which),RaAllocSt{rm,p2,cr,lf,sp},
    Bool.pick(RaAllocSt,U32.is_eq(which,1),RaAllocSt{rm,ce,p2,lf,sp},RaAllocSt{rm,ce,cr,p2,sp}))
def rbk(a: RaMin,b: RaMin) -> Bool:
  match a b:
    case RaMin{+fa,_,_,_,+wa,+lea} RaMin{+fb,_,_,_,+wb,+leb}:
      Bool.and(fa,Bool.or(Bool.not(fb),Bool.or(U32.is_lt(wa,wb),
        Bool.and(U32.is_eq(wa,wb),U32.is_gt(lea,leb)))))
def rbl_k(+vd: Nat,+hints: RaVec<U32>,+v: U32,+s: U32,+e: U32,+w: U32,+rm: RaVec<U32>,+cr: List<&2,
  RaSlot>,+lf: List<&2,RaSlot>,+sp: RaSpills,tr: RaTry) -> RaAllocSt:
  RaTry{ok,r,+ce2} = tr
  opt_if(RaAllocSt,ok,_=>RaAllocSt{raa(vd,v,r,rm),ce2,cr,lf,sp},_=>
    rbj(0,rbi(vd,rbg(ce2,RaMin{False{},0,0,0,0,0}),v,s,e,w,hints,rm,ce2,sp),Nil{},cr,lf))
def rbm(pool: List<&2,RaSlot>) -> List<&2,U32>:
  match pool:
    case Nil{}: Nil{}
    case Con{RaSlot{_,_,_,_,_,False{}},t}: rbm(t)
    case Con{RaSlot{r,_,_,_,_,True{}},t}: Con{r,rbm(t)}
def rbn(rs: List<&2,U32>) -> List<&2,RaSlot>:
  opt_mapl0(~U32,~RaSlot,~(r=>RaSlot{r,0,0,0,0,False{}}),rs)
def rbo(arity: U32) -> List<&2,RaSlot>:
  Con{RaSlot{6,0,0,0,0,False{}},Con{Bool.pick(RaSlot,U32.is_lt(arity,5),RaSlot{7,0,0,0,0,False{}},
    RaSlot{7,4294967295,0,0,4294967295,True{}}),Nil{}}}
def rbp(step: Nat,is_lf: Bool,can_ce: Bool,+vd: Nat,+hints: RaVec<U32>,tr: RaTry,+v: U32,+s: U32,
  +e: U32,+w: U32,+rm: RaVec<U32>,ce: List<&2,RaSlot>,+cr: List<&2,RaSlot>,+lf: List<&2,RaSlot>,
  +sp: RaSpills) -> RaAllocSt:
  match step is_lf tr:
    case 5n True{} RaTry{True{},r,lf2}: RaAllocSt{raa(vd,v,r,rm),ce,cr,lf2,sp}
    case 5n True{} RaTry{False{},_,lf2}: rbp(4n,True{},can_ce,vd,hints,
      rbf(vd,hints,rm,cr,False{},False{},v,s,e,w),v,s,e,w,rm,ce,Nil{},lf2,sp)
    case 4n True{} RaTry{True{},r,cr2}: RaAllocSt{raa(vd,v,r,rm),ce,cr2,lf,sp}
    case 4n True{} RaTry{False{},_,cr2}: rbp(3n,True{},can_ce,vd,hints,
      rbf(vd,hints,rm,ce,True{},False{},v,s,e,w),v,s,e,w,rm,Nil{},cr2,lf,sp)
    case 3n True{} RaTry{True{},r,ce2}: RaAllocSt{raa(vd,v,r,rm),ce2,cr,lf,sp}
    case 3n True{} RaTry{False{},_,ce2}:
      rbp(2n,True{},can_ce,vd,hints,rbe(lf,v,s,e,w),v,s,e,w,rm,ce2,cr,Nil{},sp)
    case 2n True{} RaTry{True{},r,lf2}: RaAllocSt{raa(vd,v,r,rm),ce,cr,lf2,sp}
    case 2n True{} RaTry{False{},_,lf2}:
      rbp(1n,True{},can_ce,vd,hints,rbe(cr,v,s,e,w),v,s,e,w,rm,ce,Nil{},lf2,sp)
    case 3n False{} RaTry{False{},_,cr2}: rbp(2n,False{},can_ce,vd,hints,
      rbf(vd,hints,rm,ce,True{},False{},v,s,e,w),v,s,e,w,rm,Nil{},cr2,lf,sp)
    case 2n False{} RaTry{False{},_,ce2}:
      rbp(1n,False{},can_ce,vd,hints,rbe(cr,v,s,e,w),v,s,e,w,rm,ce2,Nil{},lf,sp)
    case 1n _ RaTry{False{},_,cr2}:
      rbp(0n,is_lf,can_ce,vd,hints,rbe(ce,v,s,e,w),v,s,e,w,rm,Nil{},cr2,lf,sp)
    case 0n _ RaTry{False{},_,+ce2}:
      +ml = opt_if(RaMin,is_lf,_=>rbg(lf,RaMin{False{},0,0,0,0,0}),_=>RaMin{False{},0,0,0,0,0})
      +mc = rbg(cr,RaMin{False{},0,0,0,0,0})
      +me = rbg(ce2,RaMin{False{},0,0,0,0,0})
      +pick_lf = rbk(ml,mc)
      opt_if(RaAllocSt,Bool.and(can_ce,rbk(me,Bool.pick(RaMin,pick_lf,ml,mc))),_=>
        rbj(0,rbi(vd,me,v,s,e,w,hints,rm,ce2,sp),Nil{},cr,lf),_=>
        opt_if(RaAllocSt,pick_lf,_=>rbj(2,rbi(vd,ml,v,s,e,w,hints,rm,lf,sp),ce2,cr,Nil{}),_=>
        rbj(1,rbi(vd,mc,v,s,e,w,hints,rm,cr,sp),ce2,Nil{},lf)))
    case 3n _ RaTry{True{},r,cr2}: RaAllocSt{raa(vd,v,r,rm),ce,cr2,lf,sp}
    case 1n _ RaTry{True{},r,cr2}: RaAllocSt{raa(vd,v,r,rm),ce,cr2,lf,sp}
    case _ _ RaTry{True{},r,ce2}: RaAllocSt{raa(vd,v,r,rm),ce2,cr,lf,sp}
    case _ _ _: RaAllocSt{rm,ce,cr,lf,sp}
def rbq(+no_lf: Bool,+vd: Nat,+cd: Nat,+hints: RaVec<U32>,+cb: RaVec<U32>,xs: List<&2,RaIv>,
  st: RaAllocSt) -> RaAllocSt:
  match xs st:
    case Nil{} _: st
    case Con{RaIv{+v,+s,+e,+w,_,True{}},t} RaAllocSt{+rm,ce,+cr,+lf,+sp}:
      rbq(no_lf,vd,cd,hints,cb,t,rbl_k(vd,hints,v,s,e,w,rm,cr,lf,sp,
        rbf(vd,hints,rm,ce,False{},True{},v,s,e,w)))
    case Con{RaIv{+v,+s,+e,+w,_,False{}},t} RaAllocSt{+rm,+ce,+cr,+lf,+sp}:
      is_lf = opt_if(Bool,no_lf,_=>False{},_=>Bool.and(U32.is_gt(s,0),
        Bool.and(U32.is_lt(U32.add(e,1),65536),U32.is_eq(r6(cd,U32.add(e,1),cb),r6(cd,s,cb)))))
      st1 = opt_if(RaAllocSt,is_lf,_=>rbp(5n,True{},True{},vd,hints,
        rbf(vd,hints,rm,lf,False{},False{},v,s,e,w),v,s,e,w,rm,ce,cr,Nil{},sp),_=>
        rbp(3n,False{},True{},vd,hints,rbf(vd,hints,rm,cr,False{},False{},v,s,e,w),v,s,e,w,rm,ce,
        Nil{},lf,sp))
      rbq(no_lf,vd,cd,hints,cb,t,st1)
type RaXmmSt is Data:
  RaXmmSt{rmap: RaVec<U32>,pool: List<&2,RaSlot>,over: List<&2,RaIv>}
def rbr_e(+vd: Nat,+v: U32,+mr: U32,+mvid: U32,+ms: U32,+mle: U32,+mw: U32,rm: RaVec<U32>,
  ov: List<&2,RaIv>,tr: RaTry) -> RaXmmSt:
  RaTry{_,_,xp3} = tr
  RaXmmSt{raa(vd,v,mr,raa(vd,mvid,0,rm)),xp3,Con{RaIv{mvid,ms,mle,mw,1,False{}},ov}}
def rbr_m(+vd: Nat,+v: U32,+s: U32,+e: U32,+w: U32,+rm: RaVec<U32>,+xp2: List<&2,RaSlot>,
  +ov: List<&2,RaIv>,mn: RaMin) -> RaXmmSt:
  RaMin{found,+mr,+mvid,ms,+mw,+mle} = mn
  do_ev = Bool.and(found,Bool.or(U32.is_gt(w,mw),Bool.and(U32.is_eq(w,mw),U32.is_gt(mle,e))))
  opt_if(RaXmmSt,do_ev,_=>rbr_e(vd,v,mr,mvid,ms,mle,mw,rm,ov,
    rbd(2,xp2,False{},0,mr,0,False{},v,s,e,w,Nil{})),_=>
    RaXmmSt{rm,xp2,Con{RaIv{v,s,e,w,1,False{}},ov}})
def rbr_k(+vd: Nat,+v: U32,+s: U32,+e: U32,+w: U32,+rm: RaVec<U32>,+ov: List<&2,RaIv>,
  tr: RaTry) -> RaXmmSt:
  RaTry{ok,r,+xp2} = tr
  opt_if(RaXmmSt,ok,_=>RaXmmSt{raa(vd,v,r,rm),xp2,ov},_=>
    rbr_m(vd,v,s,e,w,rm,xp2,ov,rbg(xp2,RaMin{False{},0,0,0,0,0})))
def rbr(+vd: Nat,+hints: RaVec<U32>,xs: List<&2,RaIv>,st: RaXmmSt) -> RaXmmSt:
  match xs st:
    case Nil{} _: st
    case Con{RaIv{+v,+s,+e,+w,_,_},t} RaXmmSt{+rm,xp,+ov}:
      rbr(vd,hints,t,rbr_k(vd,v,s,e,w,rm,ov,rbf(vd,hints,rm,xp,False{},True{},v,s,e,w)))
def ru_as(st: RaAllocSt,vd: Nat) -> RegAllocRes:
  RaAllocSt{rm,ce,_,_,RaSpills{sp,_,_}} = st
  RegAllocRes{rm,vd,rbm(ce),sp}
def rbs(+vd: Nat,+cd: Nat,+hints: RaVec<U32>,no_calls: Bool,+res_h: Bool,+arity: U32,
  +cb: RaVec<U32>,+rm0: RaVec<U32>,+cr: List<&2,RaIv>,+nc: List<&2,RaIv>) -> RegAllocRes:
  match no_calls:
    case True{}:
      st0: RaAllocSt = RaAllocSt{rm0,rbn([3,12,13,14,15]),
        b5k_list_app(RaSlot,rbn([8,9,10,11]),rbo(arity)),Nil{},RaSpills{0,RVEmpty{},RVEmpty{}}}
      ru_as(rbq(True{},vd,cd,hints,RVEmpty{},rbc(20n,nc),st0),vd)
    case False{}:
      cr0 = rbn(Bool.pick(List<&2,U32>,res_h,[8,9],[8,9,10,11]))
      st0: RaAllocSt = RaAllocSt{rm0,rbn([3,12,13,14,15]),cr0,rbo(arity),
        RaSpills{0,RVEmpty{},RVEmpty{}}}
      ru_as(rbq(False{},vd,cd,hints,cb,rbc(20n,b5k_list_app(RaIv,cr,nc)),st0),vd)
def rbt(blks: List<&2,IrBlock>,ops: List<&2,IrOp>,+acc: U32) -> U32:
  match blks ops:
    case Nil{} Nil{}: acc
    case Con{IrBlock{_,ops1,_},t} Nil{}: rbt(t,ops1,U32.add(acc,8))
    case _ Con{IFlt{_,_},ot}: rbt(blks,ot,U32.or(U32.add(acc,8),2))
    case _ Con{IBin{_,+bop,_,_},ot}:
      rbt(blks,ot,U32.or(U32.add(acc,8),u32_sel(u32_in(bop,10,13),2,0)))
    case _ Con{IUn{_,uop,_},ot}: rbt(blks,ot,U32.or(U32.add(acc,8),u32_sel(U32.is_ge(uop,2),2,0)))
    case _ Con{ICmp{_,cop,_,_},ot}:
      rbt(blks,ot,U32.or(U32.add(acc,8),u32_sel(U32.is_ge(cop,6),2,0)))
    case _ Con{IArrOp{_,_,_},ot}: rbt(blks,ot,U32.or(U32.add(acc,8),1))
    case _ Con{ICallDirect{_,cfid,_},ot}:
      rbt(blks,ot,U32.or(U32.add(acc,8),u32_sel(U32.is_ge(cfid,131072),4,0)))
    case _ Con{_,ot}: rbt(blks,ot,U32.add(acc,8))
def ra_vd_of(+tot: U32) -> Nat: Bool.pick(Nat,U32.is_le(tot,64),3n,
  Bool.pick(Nat,U32.is_le(tot,256),4n,Bool.pick(Nat,U32.is_le(tot,1024),5n,8n)))
def rbv(+vd: Nat,xs: List<&2,RaIv>,ev: RaEvictRes) -> RegAllocRes:
  match xs ev:
    case Nil{} RaEvictRes{rm,_,RaSpills{c,_,_}}: RegAllocRes{rm,vd,Nil{},c}
    case Con{RaIv{v,s,e,_,_,_},t} RaEvictRes{rm,_,sp}: rbv(vd,t,rbh(vd,v,s,e,RVEmpty{},rm,Nil{},sp))
def rbw(xs: List<&2,RaIv>,p0: List<&2,RaIv>,p1: List<&2,RaIv>) -> List<&2,RaIv> & List<&2,RaIv>:
  match xs:
    case Nil{}: (p0,p1)
    case Con{RaIv{v,0,e,u,lu,sn},t}: rbw(t,Con{RaIv{v,0,e,u,lu,sn},p0},p1)
    case Con{iv,t}: rbw(t,p0,Con{iv,p1})
def ra_xm_go(is_v4: Bool,+vd: Nat,+cd: Nat,+hints: RaVec<U32>,no_rt: Bool,res_h: Bool,
  arity: U32,rb1: RaVec<U32>,cr: List<&2,RaIv>,nc_l: List<&2,RaIv>,st: RaXmmSt) -> RegAllocRes:
  match is_v4 st:
    case False{} RaXmmSt{rm,_,ov}:
      rbs(vd,cd,hints,no_rt,res_h,arity,rb1,rm,cr,b5k_list_app(RaIv,nc_l,ov))
    case True{} RaXmmSt{rm1,_,ov1}:
      rbv(vd,rbc(20n,ov1),RaEvictRes{rm1,Nil{},RaSpills{0,RVEmpty{},RVEmpty{}}})
def ra_pt_go(is_v4: Bool,+vd: Nat,+cd: Nat,+hints: RaVec<U32>,+no_rt: Bool,+res_h: Bool,
  +arity: U32,+rb1: RaVec<U32>,pts: RaParts) -> RegAllocRes:
  match is_v4 pts:
    case False{} RaParts{+cr,+xm,+nc_l}: opt_if(RegAllocRes,U32.is_ne(b5k_list_len(RaIv,xm),0),_=>
      ra_xm_go(False{},vd,cd,hints,no_rt,res_h,arity,rb1,cr,nc_l,
      rbr(vd,hints,rbc(20n,xm),RaXmmSt{RVEmpty{},rbn([22,23,24,25,26,27,28,29,30,31,32,33,34,35]),
      Nil{}})),_=>rbs(vd,cd,hints,no_rt,res_h,arity,rb1,RVEmpty{},cr,nc_l))
    case True{} RaParts{_,xm,nc}:
      ra_un_pair(List<&2,RaIv>,List<&2,RaIv>,RegAllocRes,rbw(b5k_list_app(RaIv,xm,nc),Nil{},Nil{}),
        p0=>p1=>ra_xm_go(True{},vd,cd,hints,False{},False{},0,RVEmpty{},Nil{},Nil{},
        rbr(vd,hints,rbc(20n,p1),rbr(vd,hints,rbc(20n,p0),
        RaXmmSt{RVEmpty{},rbn([22,23,24,25,26,27,28,29,30,31,32,33,34,35]),Nil{}}))))
def ra_sc_go(is_v4: Bool,+vd: Nat,+cd: Nat,+info: U32,+hf: Bool,+arity: U32,+tot: U32,
  sc: RaScan) -> RegAllocRes:
  match is_v4 sc:
    case False{} RaScan{ivs,_,cb,+nc,rb,+nr,es,f32s,nf32s,+hints,cvals,+idx}:
      +no_rt = U32.is_zero(nr)
      +rb1 = ra_vec_set_if(U32,cd,Bool.not(no_rt),idx,nr,rb)
      +res_h = Bool.and(U32.is_zero(nc),U32.is_ne(U32.and(info,1),0))
      ra_pt_go(False{},vd,cd,hints,no_rt,res_h,arity,rb1,
        ra9(vd,cd,U32.is_ne(U32.and(info,4),0),hf,arity,U32.to_nat(tot),0,ivs,cvals,
        ra_vec_set_if(U32,cd,U32.is_ne(nc,0),idx,nc,cb),rb1,es,f32s,nf32s,
        RaParts{Nil{},Nil{},Nil{}}))
    case True{} RaScan{ivs,_,cb,_,rb,_,es,f32s,nf32s,+hints,cvals,_}:
      ra_pt_go(True{},vd,cd,hints,False{},False{},arity,RVEmpty{},
        ra9(vd,cd,True{},True{},arity,U32.to_nat(tot),0,ivs,cvals,cb,rb,es,f32s,nf32s,
        RaParts{Nil{},Nil{},Nil{}}))
def b5k_ra_run(+v4: Bool,fn: IrFn) -> RegAllocRes:
  IrFn{+fid,_,+arity,+nregs,_,_,_,+blocks} = fn
  +info = rbt(blocks,Nil{},16)
  +hf = Bool.or(v4,U32.is_ne(U32.and(info,2),0))
  +tot = U32.max(nregs,arity)
  +vd = ra_vd_of(tot)
  +nops = U32.add(U32.shrn(info,3n),2)
  +cd = Bool.pick(Nat,U32.is_le(nops,250),4n,Bool.pick(Nat,U32.is_le(nops,1000),5n,8n))
  ld = raz(fid,blocks,0,RaLoopScan{RVEmpty{},RVEmpty{},Nil{}})
  iv0 = rak(vd,U32.to_nat(u32_sel(v4,U32.sub(arity,1),arity)),Bool.to_u32(v4),RVEmpty{})
  sc0: RaScan = RaScan{iv0,RVEmpty{},RVEmpty{},0,RVEmpty{},0,Nil{},RVEmpty{},RVEmpty{},RVEmpty{},
    RVEmpty{},1}
  ra_sc_go(v4,vd,cd,u32_sel(v4,0,info),hf,arity,tot,ra5(blocks,vd,cd,hf,fid,ld,0,0,sc0))
def b5k_regalloc(fn: IrFn) -> RegAllocRes: b5k_ra_run(False{},fn)
def b5k_regalloc_v4(fn: IrFn) -> RegAllocRes: b5k_ra_run(True{},fn)
def rbx(+r: U32,a: U32,b: U32) -> U32: u32_sel(Bool.or(U32.is_eq(a,r),U32.is_eq(b,r)),2,0)
def rby(+r: U32,inst: X64Inst) -> U32:
  match inst:
    case XMovRI32{d,_}: Bool.to_u32(U32.is_eq(d,r))
    case XMovRI64{d,_,_}: Bool.to_u32(U32.is_eq(d,r))
    case XLeaRip{d,_}: Bool.to_u32(U32.is_eq(d,r))
    case XLoad{d,+b,_}: u32_sel(U32.is_eq(b,r),2,Bool.to_u32(U32.is_eq(d,r)))
    case XMovRR{d,+s}: u32_sel(U32.is_eq(s,r),2,Bool.to_u32(U32.is_eq(d,r)))
    case XAluRR{op,+d,+s}:
      u32_sel(Bool.and(U32.is_eq(op,7),Bool.and(U32.is_eq(d,r),U32.is_eq(s,r))),1,rbx(r,d,s))
    case XPop{d}: u32_sel(U32.is_eq(r,4),2,Bool.to_u32(U32.is_eq(d,r)))
    case XCvt{+op,d,s}: u32_sel(Bool.and(u32_eq2(op,1,3),U32.is_eq(d,r)),1,
      u32_sel(Bool.and(Bool.or(U32.is_zero(op),U32.is_eq(op,2)),U32.is_eq(s,r)),2,0))
    case XRet{}: u32_sel(Bool.or(u32_eq2(r,6,7),u32_in(r,8,11)),1,2)
    case XCallSym{_}: u32_sel(u32_eq2(r,10,11),1,2)
    case XCallReg{rg}: u32_sel(Bool.and(u32_eq2(r,10,11),U32.is_ne(rg,r)),1,2)
    case XStore{b,_,s}: rbx(r,b,s)
    case XAluRI{_,d,_}: u32_sel(U32.is_eq(d,r),2,0)
    case XShift{_,d,_,by_cl}: u32_sel(Bool.or(U32.is_eq(d,r),Bool.and(by_cl,U32.is_eq(r,1))),2,0)
    case XMul{d,s}: rbx(r,d,s)
    case XCmpRR{a,b}: rbx(r,a,b)
    case XCmpRI{a,_}: u32_sel(U32.is_eq(a,r),2,0)
    case XTestRR{a,b}: rbx(r,a,b)
    case XSetcc{_,_}: 0
    case XCmov{_,d,s}: rbx(r,d,s)
    case XPush{rg}: rbx(r,rg,4)
    case XSubRsp{_}: u32_sel(U32.is_eq(r,4),2,0)
    case XAddRsp{_}: u32_sel(U32.is_eq(r,4),2,0)
    case XXmmRR{_,_,_}: 0
    case XXmmLoad{_,b,_}: u32_sel(U32.is_eq(b,r),2,0)
    case XXmmStore{b,_,_}: u32_sel(U32.is_eq(b,r),2,0)
    case _: 2
def rbz(+x: U32,inst: X64Inst) -> U32:
  match inst:
    case XXmmRR{+op,+d,+s}:
      +v = U32.and(op,15)
      +rd = Bool.pick(Bool,U32.is_ge(op,256),Bool.or(U32.is_eq(s,x),
        Bool.and(Bool.and(U32.is_ne(v,4),U32.is_ne(v,7)),U32.is_eq(U32.and(U32.shrn(op,4n),15),x))),
        Bool.or(U32.is_eq(op,14),Bool.or(U32.is_eq(s,x),
        Bool.and(Bool.and(U32.is_ne(op,7),Bool.and(U32.is_ne(op,4),U32.is_ne(op,12))),
        U32.is_eq(d,x)))))
      +kl = Bool.and(U32.is_eq(d,x),Bool.and(Bool.not(rd),
        Bool.or(U32.is_ge(op,256),Bool.or(U32.is_eq(op,7),u32_eq2(op,4,12)))))
      u32_sel(kl,1,u32_sel(rd,2,0))
    case XXmmLoad{d,_,_}: Bool.to_u32(U32.is_eq(U32.and(d,15),x))
    case XXmmStore{_,_,s}: u32_sel(U32.is_eq(U32.and(s,15),x),2,0)
    case XCvt{+op,d,s}: u32_sel(Bool.and(Bool.or(U32.is_zero(op),U32.is_eq(op,2)),U32.is_eq(d,x)),1,
      u32_sel(Bool.and(u32_eq2(op,1,3),U32.is_eq(s,x)),2,0))
    case XDiv{_,_}: 2
    case XLabel{_}: 2
    case XJmp{_}: 2
    case XJcc{_,_}: 2
    case XCallSym{_}: 2
    case XCallReg{_}: 2
    case XRet{}: 2
    case XExtReloc{_,_,_}: 2
    case _: 0
def rb0(inst: X64Inst) -> U32:
  match inst:
    case XJcc{cc,_}: U32.add(cc,1)
    case XSetcc{cc,_}: U32.add(cc,1)
    case XCmov{cc,_,_}: U32.add(cc,1)
    case _: 0
def rb2(inst: X64Inst) -> U32:
  match inst:
    case XJcc{_,_}: 1
    case XSetcc{_,_}: 1
    case XCmov{_,_,_}: 1
    case XMovRR{_,_}: 0
    case XMovRI32{_,_}: 0
    case XMovRI64{_,_,_}: 0
    case XLoad{_,_,_}: 0
    case XStore{_,_,_}: 0
    case XLeaRip{_,_}: 0
    case XPush{_}: 0
    case XPop{_}: 0
    case XXmmLoad{_,_,_}: 0
    case XXmmStore{_,_,_}: 0
    case _: 2
def rb3(mode: U32,fuel: Nat,st: U32,+r: U32,xs: List<&2,X64Inst>) -> Bool:
  match mode fuel st xs:
    case _ _ 1 _: True{}
    case _ _ 2 _: False{}
    case _ 0n _ _: False{}
    case _ _ _ Nil{}: False{}
    case 0 1n+p _ Con{h,t}: rb3(0,p,rby(r,h),r,t)
    case 1 1n+p _ Con{h,t}: rb3(1,p,rbz(r,h),r,t)
    case m 1n+p _ Con{h,t}: rb3(m,p,rb2(h),r,t)
def rb4(fuel: Nat,r: U32,xs: List<&2,X64Inst>) -> Bool: rb3(0,fuel,0,r,xs)
def rb5(cond: Bool,+mode: U32,+fuel: Nat,r: U32,+t: List<&2,X64Inst>) -> Bool:
  opt_if(Bool,cond,_=>opt_if(Bool,U32.is_eq(mode,2),_=>Bool.not(rb3(2,fuel,0,0,t)),_=>
    rb3(mode,fuel,0,r,t)),_=>False{})
def rb6(cond: Bool,fuel: Nat,r: U32,t: List<&2,X64Inst>) -> Bool: rb5(cond,0,fuel,r,t)
def rb7(cond: Bool,fuel: Nat,t: List<&2,X64Inst>) -> Bool: rb5(cond,2,fuel,0,t)
def rb8(inst: X64Inst) -> U32:
  match inst:
    case XMovRR{d,_}: U32.add(d,1)
    case XMovRI32{d,_}: U32.add(d,1)
    case XLoad{d,_,_}: U32.add(d,1)
    case XMovRI64{d,_,_}: U32.add(d,1)
    case XLeaRip{d,_}: U32.add(d,1)
    case XAluRR{_,d,_}: U32.add(d,1)
    case XAluRI{_,d,_}: U32.add(d,1)
    case XShift{_,d,_,_}: U32.add(d,1)
    case XMul{d,_}: U32.add(d,1)
    case XSetcc{_,d}: U32.add(d,1)
    case XCmov{_,d,_}: U32.add(d,1)
    case _: 0
def rb9(inst: X64Inst,+b: U32,d: U32,+r: U32) -> Bool:
  match inst:
    case XStore{sb,sd,_}: Bool.and(Bool.and(U32.is_eq(b,5),U32.is_eq(sb,5)),U32.is_ne(sd,d))
    case XCmpRR{_,_}: True{}
    case XCmpRI{_,_}: True{}
    case XTestRR{_,_}: True{}
    case XXmmRR{_,_,_}: True{}
    case XXmmLoad{_,_,_}: True{}
    case h:
      +w = rb8(h)
      Bool.and(U32.is_ne(w,0),Bool.and(U32.is_ne(U32.sub(w,1),b),U32.is_ne(U32.sub(w,1),r)))
def rca(+op: U32,imm: U32) -> Bool:
  Bool.and(Bool.or(Bool.or(U32.is_zero(op),U32.is_eq(op,1)),u32_eq2(op,6,7)),U32.is_zero(imm))
def rcb(+d: U32,inst: X64Inst) -> Bool:
  match inst:
    case XTestRR{a,b}: Bool.and(U32.is_eq(a,d),U32.is_eq(b,d))
    case XCmpRI{a,imm}: Bool.and(U32.is_eq(a,d),U32.is_zero(imm))
    case _: False{}
def rcc(fuel: Nat,hit: Bool,+lbl: U32,+r: U32,xs: List<&2,X64Inst>) -> Bool:
  match fuel hit xs:
    case _ True{} _: rb4(12n,r,xs)
    case 0n False{} _: False{}
    case _ False{} Nil{}: False{}
    case 1n+p False{} Con{XLabel{id},t}: rcc(p,U32.is_eq(id,lbl),lbl,r,t)
    case 1n+p False{} Con{_,t}: rcc(p,False{},lbl,r,t)
def rcd(+d: U32,+lbl: U32,+rest: List<&2,X64Inst>) -> Bool:
  match rest:
    case Con{XJmp{_},_}: U32.is_zero(d)
    case Con{XLabel{_},t}: Bool.or(Bool.and(U32.is_zero(d),rb4(4n,0,rest)),
      Bool.and(rb4(8n,d,t),rcc(16n,False{},lbl,d,rest)))
    case xs: Bool.or(Bool.and(U32.is_zero(d),rb4(4n,0,xs)),
      Bool.and(rb4(8n,d,xs),rcc(16n,False{},lbl,d,xs)))
def rcf(+op: U32) -> Bool: Bool.or(U32.is_le(op,1),u32_in(op,5,7))
def rcg(mode: U32,xs: List<&2,X64Inst>) -> Bool:
  match mode xs:
    case 2 Con{h,_}: u32_in(rb0(h),5,8)
    case m Con{h,t}:
      +c1 = rb0(h)
      +cc = U32.sub(c1,1)
      rb7(Bool.and(U32.is_ne(c1,0),Bool.pick(Bool,U32.is_eq(m,1),
        Bool.or(u32_eq2(cc,4,5),u32_eq2(cc,8,9)),u32_eq2(cc,4,5))),3n,t)
    case _ _: False{}
def rch(ok: Bool,+inst: X64Inst,+d: U32,r2: U32,r3: U32,a: U32,b: U32,+t4: List<&2,X64Inst>,
  orig_t: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  cond = Bool.and(ok,Bool.and(Bool.and(Bool.and(U32.is_eq(r2,d),U32.is_eq(r3,d)),
    Bool.and(U32.is_eq(a,d),U32.is_eq(b,d))),rcg(0,t4)))
  Bool.pick(PeepSt,cond,PeepSt{t4,Con{XShift{9,d,32,False{}},
    Con{XShift{8,d,32,False{}},Con{inst,acc}}}},PeepSt{orig_t,Con{inst,acc}})
def rci(+r1: U32,+r0: U32,+rd: U32,+rs: U32,+m1: U32,+m2: U32,+r2: U32,+s: U32,ni: X64Inst,
  orig_t: List<&2,X64Inst>,+t5: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  Bool.pick(PeepSt,rb6(Bool.and(Bool.and(Bool.and(U32.is_eq(rd,r1),U32.is_eq(m1,r1)),
    Bool.and(U32.is_eq(m2,r1),U32.is_eq(s,r1))),Bool.and(U32.is_eq(r2,r0),
    Bool.and(U32.is_ne(r2,r1),U32.is_ne(r2,rs)))),8n,r1,t5),
    PeepSt{t5,Con{XShift{9,r2,32,False{}},Con{XShift{8,r2,32,False{}},Con{ni,acc}}}},
    PeepSt{orig_t,Con{XMovRR{r1,r0},acc}})
type PeepLbls is Data:
  PeepLbls{tbl: RaVec<U32>,any: Bool}
def rcj(+id: U32,+tgt: U32,+tb: RaVec<U32>,+an: Bool) -> PeepLbls:
  opt_if(PeepLbls,Bool.and(Bool.and(U32.is_lt(id,65536),U32.is_lt(tgt,65536)),U32.is_ne(id,tgt)),_=>
    PeepLbls{raa(8n,id,U32.add(tgt,2),tb),True{}},_=>PeepLbls{tb,an})
def rck(insts: List<&2,X64Inst>,st: PeepLbls,k: RaVec<U32> -> Bool -> List<&2,
  X64Inst>) -> List<&2,X64Inst>:
  match insts st:
    case Nil{} PeepLbls{tb,an}: k(tb,an)
    case Con{XLabel{+id},Con{XRet{},t}} PeepLbls{+tb,an}:
      rck(Con{XRet{},t},opt_if(PeepLbls,U32.is_lt(id,65536),_=>PeepLbls{raa(8n,id,1,tb),True{}},_=>
        PeepLbls{tb,an}),k)
    case Con{XLabel{id},Con{XJmp{+tgt},t}} PeepLbls{tb,an}:
      rck(Con{XJmp{tgt},t},rcj(id,tgt,tb,an),k)
    case Con{XLabel{id},Con{XLabel{+id2},t}} PeepLbls{tb,an}:
      rck(Con{XLabel{id2},t},rcj(id,id2,tb,an),k)
    case Con{_,t} _: rck(t,st,k)
def rcl(fuel: Nat,done: Bool,val: U32,+tgt: U32,+tbl: RaVec<U32>) -> U32:
  match fuel done:
    case _ True{}: val
    case 0n False{}: U32.add(tgt,2)
    case 1n+p False{}:
      +ent = u32_sel(U32.is_lt(tgt,65536),r6(8n,tgt,tbl),0)
      +is_z = U32.is_zero(ent)
      rcl(p,Bool.or(is_z,U32.is_eq(ent,1)),u32_sel(is_z,U32.add(tgt,2),1),U32.sub(ent,2),tbl)
def rcm(insts: List<&2,X64Inst>,+tbl: RaVec<U32>,acc: List<&2,X64Inst>) -> List<&2,X64Inst>:
  match insts:
    case Nil{}: b5k_list_rev(X64Inst,acc)
    case Con{XJmp{tgt},t}:
      +res = rcl(4n,False{},0,tgt,tbl)
      rcm(t,tbl,Con{Bool.pick(X64Inst,U32.is_eq(res,1),XRet{},XJmp{U32.sub(res,2)}),acc})
    case Con{XJcc{cc,+tgt},t}:
      +res = rcl(4n,False{},0,tgt,tbl)
      rcm(t,tbl,Con{XJcc{cc,u32_sel(U32.is_ge(res,2),U32.sub(res,2),tgt)},acc})
    case Con{h,t}: rcm(t,tbl,Con{h,acc})
type PeepSt is Data:
  PeepSt{xs: List<&2,X64Inst>,acc: List<&2,X64Inst>}
def rcn(dead: Bool,inst: X64Inst,rest: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  PeepSt{rest,Bool.pick(List<&2,X64Inst>,dead,acc,Con{inst,acc})}
def rco(dlim: Nat,+r1: U32,+imm: U32,+rest: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  opt_if(PeepSt,rb4(dlim,r1,rest),_=>PeepSt{rest,acc},_=>
    PeepSt{rest,Con{Bool.pick(X64Inst,rb7(U32.is_zero(imm),3n,rest),XAluRR{7,r1,r1},
    XMovRI32{r1,imm}),acc}})
def rcp(ok: Bool,ni: X64Inst,h: X64Inst,orig_t: List<&2,X64Inst>,t_ok: List<&2,X64Inst>,
  +acc: List<&2,X64Inst>) -> PeepSt:
  Bool.pick(PeepSt,ok,PeepSt{t_ok,Con{ni,acc}},PeepSt{orig_t,Con{h,acc}})
def rcq(cond: Bool,+r1: U32,r0: U32,ni: X64Inst,orig_t: List<&2,X64Inst>,+t2: List<&2,X64Inst>,
  acc: List<&2,X64Inst>) -> PeepSt: rcp(rb6(cond,8n,r1,t2),ni,XMovRR{r1,r0},orig_t,t2,acc)
def rcr(c0: Bool,+r1: U32,+r2: U32,+r0: U32,+n2: X64Inst,orig_t: List<&2,X64Inst>,+t3: List<&2,
  X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  Bool.pick(PeepSt,rb6(c0,8n,r1,t3),PeepSt{t3,Bool.pick(List<&2,X64Inst>,U32.is_eq(r2,r0),
    Con{n2,acc},Con{n2,Con{XMovRR{r2,r0},acc}})},PeepSt{orig_t,Con{XMovRR{r1,r0},acc}})
def rcs(+r1: U32,+r0: U32,+t1: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  match t1:
    case Con{XAluRI{op,rd,imm},Con{XMovRR{+r2,s},+t3}}:
      rcr(Bool.and(Bool.and(U32.is_eq(rd,r1),U32.is_eq(s,r1)),U32.is_ne(r2,r1)),r1,r2,r0,
        XAluRI{op,r2,imm},t1,t3,acc)
    case Con{XAluRR{op,rd,+rs},Con{XShift{8,m1,32,False{}},
      Con{XShift{9,m2,32,False{}},Con{XMovRR{+r2,s},+t5}}}}:
      rci(r1,r0,rd,rs,m1,m2,r2,s,XAluRR{op,r2,rs},t1,t5,acc)
    case Con{XMul{rd,+rs},Con{XShift{8,m1,32,False{}},Con{XShift{9,m2,32,False{}},
      Con{XMovRR{+r2,s},+t5}}}}: rci(r1,r0,rd,rs,m1,m2,r2,s,XMul{r2,rs},t1,t5,acc)
    case Con{XAluRR{op,rd,+rs},Con{XMovRR{+r2,s},+t3}}:
      rcr(Bool.and(Bool.and(U32.is_eq(rd,r1),U32.is_eq(s,r1)),
        Bool.and(U32.is_ne(r2,r1),U32.is_ne(r2,rs))),r1,r2,r0,XAluRR{op,r2,rs},t1,t3,acc)
    case Con{XShift{op,rd,amt,False{}},Con{XMovRR{+r2,s},+t3}}:
      rcr(Bool.and(Bool.and(U32.is_eq(rd,r1),U32.is_eq(s,r1)),U32.is_ne(r2,r1)),r1,r2,r0,
        XShift{op,r2,amt,False{}},t1,t3,acc)
    case Con{XStore{+b,d,s},+t2}:
      rcq(Bool.and(U32.is_eq(r1,s),U32.is_ne(r1,b)),r1,r0,XStore{b,d,r0},t1,t2,acc)
    case Con{XMovRR{+r2,+s},+t2}:
      +is_back = Bool.and(U32.is_eq(r2,r0),U32.is_eq(s,r1))
      ok = Bool.or(is_back,rb6(Bool.and(U32.is_eq(r1,s),U32.is_ne(r1,r2)),8n,r1,t2))
      rcp(ok,Bool.pick(X64Inst,is_back,XMovRR{r1,r0},XMovRR{r2,r0}),XMovRR{r1,r0},t1,t2,acc)
    case Con{XAluRR{op,+dst,s},+t2}:
      rcq(Bool.and(U32.is_eq(r1,s),U32.is_ne(r1,dst)),r1,r0,XAluRR{op,dst,r0},t1,t2,acc)
    case Con{XCmpRR{+a,+b},+t2}:
      +mb = Bool.and(U32.is_eq(r1,b),U32.is_ne(r1,a))
      rcq(Bool.or(mb,Bool.and(U32.is_eq(r1,a),U32.is_ne(r1,b))),r1,r0,
        Bool.pick(X64Inst,mb,XCmpRR{a,r0},XCmpRR{r0,b}),t1,t2,acc)
    case Con{XMul{+dst,s},+t2}:
      rcq(Bool.and(U32.is_eq(r1,s),U32.is_ne(r1,dst)),r1,r0,XMul{dst,r0},t1,t2,acc)
    case Con{XPush{s},+t2}: rcq(U32.is_eq(r1,s),r1,r0,XPush{r0},t1,t2,acc)
    case Con{XTestRR{a,b},+t2}:
      rcq(Bool.and(U32.is_eq(r1,a),U32.is_eq(r1,b)),r1,r0,XTestRR{r0,r0},t1,t2,acc)
    case Con{XCmpRI{a,imm},+t2}: rcq(U32.is_eq(r1,a),r1,r0,XCmpRI{r0,imm},t1,t2,acc)
    case Con{XLoad{d,b,disp},+t2}: rcq(U32.is_eq(r1,b),r1,r0,XLoad{d,r0,disp},t1,t2,acc)
    case Con{XCvt{+op,d,s},+t2}: rcq(Bool.and(Bool.or(U32.is_zero(op),U32.is_eq(op,2)),
      U32.is_eq(r1,s)),r1,r0,XCvt{op,d,r0},t1,t2,acc)
    case Con{XCmov{cc,+dst,s},+t2}:
      rcq(Bool.and(U32.is_eq(r1,s),U32.is_ne(r1,dst)),r1,r0,XCmov{cc,dst,r0},t1,t2,acc)
    case +rest: rcn(rb4(8n,r1,rest),XMovRR{r1,r0},rest,acc)
def rct(ok: Bool,same_r: Bool,mv: X64Inst,ld: X64Inst,+t2: List<&2,X64Inst>) -> List<&2,X64Inst>:
  Bool.pick(List<&2,X64Inst>,ok,Bool.pick(List<&2,X64Inst>,same_r,t2,Con{mv,t2}),Con{ld,t2})
def rcu(ok: Bool,+cmp: X64Inst,+cc: U32,jcc: U32,lbl: U32,rest_ok: List<&2,X64Inst>,
  rest_fail: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  Bool.pick(PeepSt,ok,PeepSt{rest_ok,Con{XJcc{u32_sel(U32.is_eq(jcc,4),U32.xor(cc,1),cc),lbl},
    Con{cmp,acc}}},PeepSt{rest_fail,Con{cmp,acc}})
def rcv(cmp: X64Inst,z1: U32,zi: U32,cc: U32,+d: U32,tst: X64Inst,+jcc: U32,+lbl: U32,
  orig_t: List<&2,X64Inst>,+t5: List<&2,X64Inst>,acc: List<&2,X64Inst>) -> PeepSt:
  rcu(Bool.and(Bool.and(U32.is_eq(z1,d),U32.is_zero(zi)),
    Bool.and(Bool.and(rcb(d,tst),u32_eq2(jcc,4,5)),rcd(d,lbl,t5))),cmp,cc,jcc,lbl,t5,orig_t,acc)
def rcw(extra: Bool,+cmp: X64Inst,z1: U32,zi: U32,cc: U32,+d: U32,orig_t: List<&2,X64Inst>,
  t3: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  Bool.pick(PeepSt,Bool.and(Bool.and(U32.is_eq(z1,d),U32.is_zero(zi)),extra),
    PeepSt{Con{XSetcc{cc,d},t3},Con{cmp,Con{XAluRR{7,d,d},acc}}},PeepSt{orig_t,Con{cmp,acc}})
def rcy(dlim: Nat,ok: Bool,new_inst: X64Inst,r1: U32,imm: U32,orig_t: List<&2,X64Inst>,t2: List<&2,
  X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  opt_if(PeepSt,ok,_=>PeepSt{t2,Con{new_inst,acc}},_=>rco(dlim,r1,imm,orig_t,acc))
def rcz(cond: Bool,x1: U32,o1: X64Inst,ni: X64Inst,orig_t: List<&2,X64Inst>,+t2: List<&2,X64Inst>,
  acc: List<&2,X64Inst>) -> PeepSt: rcp(rb5(cond,1,8n,x1,t2),ni,o1,orig_t,t2,acc)
def rc3(+x1: U32,+x0: U32,+t1: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  match t1:
    case Con{XXmmRR{op,+dst,s},+t2}: rcz(Bool.and(U32.is_eq(x1,s),U32.is_ne(x1,dst)),x1,
      XXmmRR{7,x1,x0},XXmmRR{op,dst,x0},t1,t2,acc)
    case Con{XXmmStore{b,d,+s},+t2}: rcz(U32.is_eq(x1,U32.and(s,15)),x1,XXmmRR{7,x1,x0},
      XXmmStore{b,d,U32.or(U32.and(s,48),x0)},t1,t2,acc)
    case Con{XCvt{+op,dst,s},+t2}:
      rcz(Bool.and(u32_eq2(op,1,3),U32.is_eq(x1,s)),x1,XXmmRR{7,x1,x0},XCvt{op,dst,x0},t1,t2,acc)
    case rest: PeepSt{rest,Con{XXmmRR{7,x1,x0},acc}}
def rc4(ok: Bool,s1: X64Inst,orig_t: List<&2,X64Inst>,keep: X64Inst,t3: List<&2,X64Inst>,
  +acc: List<&2,X64Inst>) -> PeepSt:
  Bool.pick(PeepSt,ok,PeepSt{Con{keep,t3},acc},PeepSt{orig_t,Con{s1,acc}})
def rc5(+d: U32) -> U32:
  +k = U32.shrn(U32.sub(0,d),3n)
  u32_sel(Bool.and(U32.is_ge(d,2147483648),Bool.and(U32.is_zero(U32.and(d,7)),
    Bool.and(U32.is_gt(k,0),U32.is_lt(k,512)))),k,0)
def rc8_rbp(is_rbp: Bool,d: U32,+cnt: RaVec<U32>) -> RaVec<U32>:
  match is_rbp:
    case False{}: cnt
    case True{}:
      +k_1 = rc5(d)
      ra_vec_set_if(U32,5n,U32.is_ne(k_1,0),k_1,U32.add(r6(5n,k_1,cnt),1),cnt)
def rc8(+is_rbp: Bool,insts: List<&2,X64Inst>,+cnt: RaVec<U32>) -> RaVec<U32>:
  match insts:
    case Nil{}: cnt
    case Con{XJmp{+tgt},t}: rc8(is_rbp,t,ra_vec_set_if(U32,8n,
      Bool.and(Bool.not(is_rbp),U32.is_lt(tgt,65536)),tgt,U32.add(r6(8n,tgt,cnt),1),cnt))
    case Con{XJcc{_,+tgt},t}: rc8(is_rbp,t,ra_vec_set_if(U32,8n,
      Bool.and(Bool.not(is_rbp),U32.is_lt(tgt,65536)),tgt,U32.add(r6(8n,tgt,cnt),1),cnt))
    case Con{XLoad{_,5,d},t}: rc8(is_rbp,t,rc8_rbp(is_rbp,d,cnt))
    case Con{XXmmLoad{_,5,d},t}: rc8(is_rbp,t,rc8_rbp(is_rbp,d,cnt))
    case Con{_,t}: rc8(is_rbp,t,cnt)
def rc9(insts: List<&2,X64Inst>,cnt: RaVec<U32>) -> RaVec<U32>: rc8(False{},insts,cnt)
def rda(+id: U32,lcnt: RaVec<U32>) -> Bool:
  Bool.and(U32.is_lt(id,65536),U32.is_eq(r6(8n,id,lcnt),1))
def rdb(+id: U32,lcnt: RaVec<U32>) -> Bool:
  Bool.and(U32.is_lt(id,65536),U32.is_zero(r6(8n,id,lcnt)))
def rdc(ok: Bool,cc: U32,l1: U32,orig_t: List<&2,X64Inst>,acc: List<&2,X64Inst>,
  hit: PeepSt) -> PeepSt: Bool.pick(PeepSt,ok,hit,PeepSt{orig_t,Con{XJcc{cc,l1},acc}})
def rdd(+cc: U32,l1: U32,l2b: U32,ins1: X64Inst,ins2: X64Inst,t6: List<&2,X64Inst>,orig_t: List<&2,
  X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  match ins1 ins2:
    case XMovRR{+d1,+s1} XMovRR{d2,+s2}:
      acc2 = Bool.pick(List<&2,X64Inst>,U32.is_eq(d1,s1),Con{XCmov{cc,d1,s2},acc},
        Bool.pick(List<&2,X64Inst>,U32.is_eq(d1,s2),Con{XCmov{U32.xor(cc,1),d1,s1},acc},
        Con{XCmov{cc,d1,s2},Con{XMovRR{d1,s1},acc}}))
      rdc(U32.is_eq(d1,d2),cc,l1,orig_t,acc,PeepSt{Con{XLabel{l2b},t6},acc2})
    case XLoad{+d1,+b1,disp} XMovRR{d2,+s2}:
      ok = Bool.and(U32.is_eq(d1,d2),Bool.and(U32.is_eq(b1,5),
        Bool.and(U32.is_ne(d1,5),U32.is_ne(d1,s2))))
      rdc(ok,cc,l1,orig_t,acc,PeepSt{Con{XLabel{l2b},t6},
        Con{XCmov{cc,d1,s2},Con{XLoad{d1,b1,disp},acc}}})
    case XMovRR{+d1,+s1} XLoad{+d2,+b2,disp}:
      ok = Bool.and(U32.is_eq(d1,d2),Bool.and(U32.is_eq(b2,5),
        Bool.and(U32.is_ne(d1,5),U32.is_ne(d1,s1))))
      rdc(ok,cc,l1,orig_t,acc,PeepSt{Con{XLabel{l2b},t6},
        Con{XCmov{U32.xor(cc,1),d1,s1},Con{XLoad{d2,b2,disp},acc}}})
    case XMovRI32{+d1,imm} XMovRR{d2,+s2}: rdc(Bool.and(U32.is_eq(d1,d2),U32.is_ne(d1,s2)),cc,l1,
      orig_t,acc,PeepSt{Con{XLabel{l2b},t6},Con{XCmov{cc,d1,s2},Con{XMovRI32{d1,imm},acc}}})
    case XMovRR{+d1,+s1} XMovRI32{+d2,imm}:
      rdc(Bool.and(U32.is_eq(d1,d2),U32.is_ne(d1,s1)),cc,l1,orig_t,acc,
        PeepSt{Con{XLabel{l2b},t6},Con{XCmov{U32.xor(cc,1),d1,s1},Con{XMovRI32{d2,imm},acc}}})
    case _ _: PeepSt{orig_t,Con{XJcc{cc,l1},acc}}
def rde(lcnt: RaVec<U32>,+cc: U32,+l1: U32,body: List<&2,X64Inst>,+orig_t: List<&2,X64Inst>,
  +acc: List<&2,X64Inst>) -> PeepSt:
  match body:
    case Con{ins1,Con{XJmp{l2},Con{XLabel{l1b},Con{ins2,Con{XLabel{+l2b},t6}}}}}:
      opt_if(PeepSt,Bool.and(Bool.and(U32.is_eq(l1,l1b),U32.is_eq(l2,l2b)),rda(l1,lcnt)),_=>
        rdd(cc,l1,l2b,ins1,ins2,t6,orig_t,acc),_=>PeepSt{orig_t,Con{XJcc{cc,l1},acc}})
    case Con{XMovRR{+d1,+s1},Con{XRet{},Con{XLabel{l1b},Con{XMovRR{d2,+s2},Con{XRet{},t6}}}}}:
      rdc(Bool.and(Bool.and(U32.is_eq(l1,l1b),U32.is_eq(d1,d2)),
        Bool.and(Bool.and(U32.is_ne(d1,s1),U32.is_ne(d1,s2)),rda(l1,lcnt))),cc,l1,orig_t,acc,
        PeepSt{t6,Con{XRet{},Con{XCmov{cc,d1,s2},Con{XMovRR{d1,s1},acc}}}})
    case Con{XMovRR{d,s},Con{XLabel{+l1b},t3}}: rdc(U32.is_eq(l1,l1b),cc,l1,orig_t,acc,
      PeepSt{Con{XLabel{l1b},t3},Con{XCmov{U32.xor(cc,1),d,s},acc}})
    case _: PeepSt{orig_t,Con{XJcc{cc,l1},acc}}
def rdf(use_cmov: Bool,+lcnt: RaVec<U32>,+cc: U32,+l1: U32,+t: List<&2,X64Inst>,+acc: List<&2,
  X64Inst>) -> PeepSt:
  match use_cmov t:
    case _ Con{XJmp{lbl2},Con{XLabel{+lbl3},t3}}: Bool.pick(PeepSt,U32.is_eq(l1,lbl3),
      PeepSt{Con{XLabel{lbl3},t3},Con{XJcc{U32.xor(cc,1),lbl2},acc}},PeepSt{t,Con{XJcc{cc,l1},acc}})
    case _ Con{XLabel{+lbl2},+t2}: opt_if(PeepSt,U32.is_eq(l1,lbl2),_=>PeepSt{t,acc},_=>
      opt_if(PeepSt,Bool.and(use_cmov,rdb(lbl2,lcnt)),_=>rde(lcnt,cc,l1,t2,t,acc),_=>
      PeepSt{t,Con{XJcc{cc,l1},acc}}))
    case True{} orig_t: rde(lcnt,cc,l1,orig_t,t,acc)
    case False{} orig_t: PeepSt{orig_t,Con{XJcc{cc,l1},acc}}
def rdg(+b1: U32,+d1: U32,+r1: U32,t: List<&2,X64Inst>,acc: List<&2,X64Inst>) -> PeepSt:
  match t:
    case Con{XMovRR{+md,+ms},Con{XLoad{+r2,+b2,+d2},+t3}}:
      PeepSt{Bool.pick(List<&2,X64Inst>,Bool.and(Bool.and(U32.is_eq(b1,5),
        Bool.and(U32.is_eq(b2,5),U32.is_eq(d1,d2))),Bool.and(U32.is_eq(md,r1),
        Bool.and(U32.is_ne(r2,r1),Bool.and(U32.is_ne(r2,ms),U32.is_ne(r2,5))))),
        Con{XMovRR{r2,r1},Con{XMovRR{md,ms},t3}},Con{XMovRR{md,ms},Con{XLoad{r2,b2,d2},t3}}),
        Con{XStore{b1,d1,r1},acc}}
    case Con{+m1,Con{XLoad{+r2,+b2,+d2},t2}}:
      PeepSt{Con{m1,rct(Bool.and(Bool.and(U32.is_eq(b1,b2),U32.is_eq(d1,d2)),rb9(m1,b1,d1,r1)),
        U32.is_eq(r1,r2),XMovRR{r2,r1},XLoad{r2,b2,d2},t2)},Con{XStore{b1,d1,r1},acc}}
    case Con{+m1,Con{+m2,Con{XLoad{+r2,+b2,+d2},t2}}}:
      PeepSt{Con{m1,Con{m2,rct(Bool.and(Bool.and(U32.is_eq(b1,b2),U32.is_eq(d1,d2)),
        Bool.and(rb9(m1,b1,d1,r1),rb9(m2,b1,d1,r1))),U32.is_eq(r1,r2),XMovRR{r2,r1},XLoad{r2,b2,d2},
        t2)}},Con{XStore{b1,d1,r1},acc}}
    case rest: PeepSt{rest,Con{XStore{b1,d1,r1},acc}}
def rdh(n: Nat,+d: U32,xs: List<&2,X64Inst>) -> Bool:
  match n xs:
    case 0n _: False{}
    case _ Nil{}: False{}
    case 1n+p Con{XCmpRI{r,1},_}: U32.is_eq(r,d)
    case 1n+p Con{_,t}: rdh(p,d,t)
def rdj(+d: U32,xs: List<&2,X64Inst>) -> Bool:
  match xs:
    case Con{XJcc{5,_},t}: rdh(6n,d,t)
    case _: False{}
def rdk(+b1: U32,+d1: U32,+r1: U32,+t: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  match t:
    case Con{XStore{b2,d2,_},_}: opt_if(PeepSt,Bool.and(U32.is_eq(b1,b2),U32.is_eq(d1,d2)),_=>
      PeepSt{t,acc},_=> rdg(b1,d1,r1,t,acc))
    case Con{XLoad{+r2,+b2,+d2},t2}: opt_if(PeepSt,Bool.and(U32.is_eq(b1,b2),U32.is_eq(d1,d2)),_=>
      PeepSt{rct(True{},U32.is_eq(r1,r2),XMovRR{r2,r1},XLoad{r2,b2,d2},t2),
      Con{XStore{b1,d1,r1},acc}},_=>rdg(b1,d1,r1,t,acc))
    case rest: rdg(b1,d1,r1,rest,acc)
def rdl(n1: X64Inst,o1: X64Inst,+x0: U32,+op: U32,xd: U32,+xs: U32,+x2: U32,s: U32,orig_t: List<&2,
  X64Inst>,+t3: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt: Bool.pick(PeepSt,
  rb5(Bool.and(Bool.and(Bool.and(Bool.or(U32.is_lt(op,4),u32_in(op,8,11)),U32.is_eq(xd,x0)),
  Bool.and(U32.is_eq(s,x0),U32.is_ne(x2,x0))),Bool.or(U32.is_eq(xs,x0),U32.is_ne(x2,xs))),1,8n,x0,
  t3),PeepSt{t3,Con{XXmmRR{op,x2,u32_sel(U32.is_eq(xs,x0),x2,xs)},Con{n1,acc}}},
  PeepSt{orig_t,Con{o1,acc}})
def rdm(+h: X64Inst,+t: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  match h t:
    case XCmpRR{_,_} Con{XMovRI32{z1,zi},Con{XSetcc{cc,d},Con{tst,Con{XJcc{jcc,lbl},t5}}}}:
      rcv(h,z1,zi,cc,d,tst,jcc,lbl,t,t5,acc)
    case XTestRR{_,_} Con{XMovRI32{z1,zi},Con{XSetcc{cc,d},Con{tst,Con{XJcc{jcc,lbl},t5}}}}:
      rcv(h,z1,zi,cc,d,tst,jcc,lbl,t,t5,acc)
    case XCmpRI{_,_} Con{XMovRI32{z1,zi},Con{XSetcc{cc,d},Con{tst,Con{XJcc{jcc,lbl},t5}}}}:
      rcv(h,z1,zi,cc,d,tst,jcc,lbl,t,t5,acc)
    case XCmpRR{_,_} Con{XSetcc{cc,+d},Con{tst,Con{XJcc{+jcc,+lbl},+t4}}}:
      rcu(Bool.and(Bool.and(rcb(d,tst),u32_eq2(jcc,4,5)),rcd(d,lbl,t4)),h,cc,jcc,lbl,t4,t,acc)
    case XCmpRR{a,b} Con{XMovRI32{z1,zi},Con{XSetcc{cc,+d},t3}}:
      rcw(Bool.and(U32.is_ne(d,a),U32.is_ne(d,b)),h,z1,zi,cc,d,t,t3,acc)
    case XCmpRI{a,_} Con{XMovRI32{z1,zi},Con{XSetcc{cc,+d},t3}}:
      rcw(U32.is_ne(d,a),h,z1,zi,cc,d,t,t3,acc)
    case XTestRR{a,b} Con{XMovRI32{z1,zi},Con{XSetcc{cc,+d},t3}}:
      rcw(Bool.and(U32.is_ne(d,a),U32.is_ne(d,b)),h,z1,zi,cc,d,t,t3,acc)
    case XCmpRI{+r,imm} Con{XJcc{cc,_},_}: PeepSt{t,Con{Bool.pick(X64Inst,
      Bool.and(U32.is_zero(imm),u32_eq2(cc,4,5)),XTestRR{r,r},h),acc}}
    case XCmpRI{+r,imm} Con{XSetcc{cc,_},_}: PeepSt{t,Con{Bool.pick(X64Inst,
      Bool.and(U32.is_zero(imm),u32_eq2(cc,4,5)),XTestRR{r,r},h),acc}}
    case inst rest: PeepSt{rest,Con{inst,acc}}
def rdn(dlim: Nat,+r1: U32,+imm: U32,+t: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  match t:
    case Con{XShift{8,r2,32,False{}},Con{XShift{9,r3,32,False{}},+t3}}:
      rcp(rb7(Bool.and(U32.is_eq(r1,r2),U32.is_eq(r1,r3)),3n,t3),XMovRI32{r1,imm},XMovRI32{r1,imm},
        t,t3,acc)
    case Con{XMovRR{+r2,s},+t2}: rcy(dlim,rb6(Bool.and(U32.is_eq(r1,s),U32.is_ne(r1,r2)),4n,r1,t2),
      XMovRI32{r2,imm},r1,imm,t,t2,acc)
    case Con{XAluRR{op,+dst,s},+t2}: rcy(dlim,rb6(Bool.and(Bool.and(U32.is_eq(r1,s),
      U32.is_ne(r1,dst)),U32.is_lt(imm,2147483648)),5n,r1,t2),XAluRI{op,dst,imm},r1,imm,t,t2,acc)
    case Con{XCmpRR{+a,b},+t2}: rcy(dlim,rb6(Bool.and(Bool.and(U32.is_zero(imm),
      Bool.and(U32.is_eq(r1,b),U32.is_ne(r1,a))),rcg(2,t2)),5n,r1,t2),XTestRR{a,a},r1,imm,t,t2,acc)
    case t1: rco(dlim,r1,imm,t1,acc)
def rdo(dlim: Nat,+h: X64Inst,+t: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  match h t:
    case XAluRI{5,+d,imm} Con{XShift{8,r2,32,False{}},Con{XShift{9,r3,32,False{}},+t3}}:
      rcp(rb7(Bool.and(Bool.and(U32.is_eq(d,r2),U32.is_eq(d,r3)),U32.is_lt(imm,2147483648)),3n,t3),
        h,h,t,t3,acc)
    case XAluRI{+op,+d,imm} Con{XShift{8,r2,32,False{}},
      Con{XShift{9,r3,32,False{}},Con{XTestRR{a,b},+t4}}}: rch(Bool.and(Bool.and(rcf(op),
      Bool.not(rca(op,imm))),Bool.or(U32.is_eq(op,1),Bool.not(rdj(d,t4)))),h,d,r2,r3,a,b,t4,t,acc)
    case XAluRI{+op,+d,imm} Con{XTestRR{a,b},+t2}:
      +za = rca(op,imm)
      Bool.pick(PeepSt,Bool.and(Bool.and(rcf(op),Bool.not(za)),
        Bool.and(Bool.and(U32.is_eq(a,d),U32.is_eq(b,d)),
        Bool.and(rcg(1,t2),Bool.or(U32.is_eq(op,1),Bool.not(rdj(d,t2)))))),PeepSt{t2,Con{h,acc}},
        rcn(rb7(za,3n,t),h,t,acc))
    case XAluRI{op,_,imm} t1: rcn(rb7(rca(op,imm),3n,t1),h,t1,acc)
    case XShift{9,+d,amt,False{}} Con{XShift{8,r2,32,False{}},Con{XShift{9,r3,32,False{}},+t3}}:
      rcp(rb7(Bool.and(Bool.and(U32.is_eq(d,r2),U32.is_eq(d,r3)),U32.is_ge(amt,32)),3n,t3),h,h,t,t3,
        acc)
    case XShift{8,+r1,32,False{}} Con{XShift{9,r2,32,False{}},Con{XAluRI{5,+r3,+imm},t3}}:
      rc4(Bool.and(Bool.and(U32.is_eq(r1,r2),U32.is_eq(r1,r3)),U32.is_lt(imm,2147483648)),h,t,
        XAluRI{5,r3,imm},t3,acc)
    case XShift{8,+r1,32,False{}} Con{XShift{9,r2,32,False{}},
      Con{XMovRI32{+mr,mi},Con{XAluRI{5,+r3,+imm},t4}}}: rc4(Bool.and(Bool.and(U32.is_eq(r1,r2),
      U32.is_eq(r1,r3)),Bool.and(U32.is_ne(mr,r1),U32.is_lt(imm,2147483648))),h,t,XMovRI32{mr,mi},
      Con{XAluRI{5,r3,imm},t4},acc)
    case XAluRR{7,+r1,r2} t1: rcn(rb7(rb6(U32.is_eq(r1,r2),dlim,r1,t1),3n,t1),h,t1,acc)
    case XAluRR{op,+d,_} Con{XShift{8,r2,32,False{}},Con{XShift{9,r3,32,False{}},
      Con{XTestRR{a,b},+t4}}}: rch(Bool.and(rcf(op),Bool.not(rdj(d,t4))),h,d,r2,r3,a,b,t4,t,acc)
    case XAluRR{op,+d,_} Con{XTestRR{a,b},+t2}:
      rcp(Bool.and(rcf(op),Bool.and(Bool.and(U32.is_eq(a,d),U32.is_eq(b,d)),
        Bool.and(rcg(1,t2),Bool.not(rdj(d,t2))))),h,h,t,t2,acc)
    case inst rest: PeepSt{rest,Con{inst,acc}}
def rdp(dlim: Nat,+h: X64Inst,+t: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  match h t:
    case XXmmRR{7,x0,xa} Con{XXmmRR{op,xd,xs},Con{XXmmRR{7,+x2,s},+t3}}:
      rdl(XXmmRR{7,x2,xa},h,x0,op,xd,xs,x2,s,t,t3,acc)
    case XXmmRR{7,+x1,+x0} t1:
      opt_if(PeepSt,U32.is_eq(x1,x0),_=>PeepSt{t1,acc},_=>rc3(x1,x0,t1,acc))
    case XXmmRR{+op,+x0,x1} Con{XXmmRR{7,+x2,s},+t2}: rcz(Bool.and(u32_eq2(op,4,12),
      Bool.and(U32.is_eq(x0,s),U32.is_ne(x0,x2))),x0,h,XXmmRR{op,x2,x1},t,t2,acc)
    case XXmmLoad{+x0,b,d} Con{XXmmRR{op,xd,xs},Con{XXmmRR{7,+x2,s},+t3}}:
      rdl(XXmmLoad{U32.or(U32.and(x0,16),x2),b,d},h,U32.and(x0,15),u32_sel(U32.is_lt(x0,32),op,99),
        xd,xs,x2,s,t,t3,acc)
    case XXmmLoad{+x1,+b1,+d1} Con{XXmmLoad{+x2,+b2,+d2},t2}:
      PeepSt{rct(Bool.and(Bool.and(U32.is_eq(b1,b2),U32.is_eq(d1,d2)),
        U32.is_eq(U32.shrn(x1,4n),U32.shrn(x2,4n))),U32.is_eq(U32.and(x1,15),U32.and(x2,15)),
        XXmmRR{u32_sel(U32.is_ge(x1,32),263,7),U32.and(x2,15),U32.and(x1,15)},XXmmLoad{x2,b2,d2},
        t2),Con{h,acc}}
    case XXmmLoad{+x0,b,d} Con{XXmmRR{7,+x2,s},+t2}: rcz(Bool.and(U32.is_lt(x0,32),
      Bool.and(U32.is_eq(U32.and(x0,15),s),U32.is_ne(U32.and(x0,15),x2))),U32.and(x0,15),h,
      XXmmLoad{U32.or(U32.and(x0,16),x2),b,d},t,t2,acc)
    case XCvt{+op,+x0,g} Con{XXmmRR{7,+x2,s},+t2}: rcz(Bool.and(Bool.or(U32.is_zero(op),
      U32.is_eq(op,2)),Bool.and(U32.is_eq(x0,s),U32.is_ne(x0,x2))),x0,h,XCvt{op,x2,g},t,t2,acc)
    case XCvt{2,x0,_} t1: rcn(rb3(1,dlim,0,x0,t1),h,t1,acc)
    case XXmmStore{+b1,+d1,+x1} Con{XXmmLoad{+x2,+b2,+d2},t2}:
      PeepSt{rct(Bool.and(Bool.and(U32.is_eq(b1,b2),U32.is_eq(d1,d2)),
        Bool.or(Bool.and(U32.is_lt(x1,32),U32.is_eq(U32.shrn(x1,4n),U32.shrn(x2,4n))),
        Bool.and(U32.is_ge(x1,48),Bool.and(U32.is_ge(x2,32),U32.is_lt(x2,48))))),
        U32.is_eq(U32.and(x1,15),U32.and(x2,15)),XXmmRR{u32_sel(U32.is_ge(x1,48),263,7),
        U32.and(x2,15),U32.and(x1,15)},XXmmLoad{x2,b2,d2},t2),Con{h,acc}}
    case inst rest: PeepSt{rest,Con{inst,acc}}
def rdq(fuel: Nat,+r1: U32,+d1: U32,+xs: List<&2,X64Inst>,+acc: List<&2,
  X64Inst>) -> List<&2,X64Inst>:
  match fuel xs:
    case 0n rest: b5k_list_rev_go(X64Inst,acc,rest)
    case _ Nil{}: b5k_list_rev(X64Inst,acc)
    case 1n+p Con{XStore{+sb,+sd,+sr},+t}:
      opt_if(List<&2,X64Inst>,Bool.and(U32.is_eq(sb,5),Bool.and(U32.is_eq(sd,d1),U32.is_eq(sr,r1))),
        _=>b5k_list_rev_go(X64Inst,acc,t),_=>opt_if(List<&2,X64Inst>,rb9(XStore{sb,sd,sr},5,d1,r1),
        _=>rdq(p,r1,d1,t,Con{XStore{sb,sd,sr},acc}),_=>b5k_list_rev_go(X64Inst,acc,xs)))
    case 1n+p Con{+h,+t}: opt_if(List<&2,X64Inst>,rb9(h,5,d1,r1),_=>rdq(p,r1,d1,t,Con{h,acc}),_=>
      b5k_list_rev_go(X64Inst,acc,xs))
def rdr(+r1: U32,+b1: U32,+d1: U32,+t2: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> PeepSt:
  match t2:
    case Con{XLoad{+r2,+b2,+d2},t3}:
      PeepSt{rct(Bool.and(Bool.and(U32.is_eq(b1,b2),U32.is_eq(d1,d2)),U32.is_ne(r1,b1)),
        U32.is_eq(r1,r2),XMovRR{r2,r1},XLoad{r2,b2,d2},t3),Con{XLoad{r1,b1,d1},acc}}
    case Con{XMovRR{+r2,s},+t3}: rcp(rb6(Bool.and(U32.is_eq(r1,s),U32.is_ne(r1,r2)),4n,r1,t3),
      XLoad{r2,b1,d1},XLoad{r1,b1,d1},t2,t3,acc)
    case Con{+m1,Con{XLoad{+r2,+b2,+d2},t3}}:
      PeepSt{Con{m1,rct(Bool.and(Bool.and(Bool.and(U32.is_eq(b1,b2),U32.is_eq(d1,d2)),
        U32.is_ne(r1,b1)),rb9(m1,b1,d1,r1)),U32.is_eq(r1,r2),XMovRR{r2,r1},XLoad{r2,b2,d2},t3)},
        Con{XLoad{r1,b1,d1},acc}}
    case rest: PeepSt{rest,Con{XLoad{r1,b1,d1},acc}}
def rdt(dlim: Nat,use_cmov: Bool,lcnt: RaVec<U32>,+h: X64Inst,+t: List<&2,X64Inst>,+acc: List<&2,
  X64Inst>) -> PeepSt:
  match h t:
    case XMovRR{+r1,+r0} t1: opt_if(PeepSt,U32.is_eq(r1,r0),_=>PeepSt{t1,acc},_=>rcs(r1,r0,t1,acc))
    case XXmmRR{_,_,_} t1: rdp(dlim,h,t1,acc)
    case XXmmLoad{_,_,_} t1: rdp(dlim,h,t1,acc)
    case XCvt{_,_,_} t1: rdp(dlim,h,t1,acc)
    case XXmmStore{_,_,_} t1: rdp(dlim,h,t1,acc)
    case XAluRI{_,_,_} t1: rdo(dlim,h,t1,acc)
    case XShift{_,_,_,_} t1: rdo(dlim,h,t1,acc)
    case XAluRR{_,_,_} t1: rdo(dlim,h,t1,acc)
    case XStore{b1,d1,r1} rest: rdk(b1,d1,r1,rest,acc)
    case XLoad{+r1,+b1,+d1} +rest: opt_if(PeepSt,Bool.and(U32.is_eq(b1,5),rb4(8n,r1,rest)),_=>
      PeepSt{rest,acc},_=> rdr(r1,b1,d1,opt_if(List<&2,X64Inst>,U32.is_eq(b1,5),_=>
      rdq(4n,r1,d1,rest,Nil{}),_=>rest),acc))
    case XJmp{lbl1} Con{XLabel{lbl2},_}: rcn(U32.is_eq(lbl1,lbl2),h,t,acc)
    case XLabel{id} rest: rcn(Bool.and(use_cmov,rdb(id,lcnt)),h,rest,acc)
    case XJcc{cc,l1} rest: rdf(use_cmov,lcnt,cc,l1,rest,acc)
    case XCmpRR{_,_} t1: rdm(h,t1,acc)
    case XTestRR{_,_} t1: rdm(h,t1,acc)
    case XCmpRI{_,_} t1: rdm(h,t1,acc)
    case XMovRI32{r1,imm} t1: rdn(dlim,r1,imm,t1,acc)
    case XMovRI64{r1,_,_} t1: rcn(rb4(dlim,r1,t1),h,t1,acc)
    case XAddRsp{a} Con{XAddRsp{b},+t2}: rcp(rb7(True{},3n,t2),XAddRsp{U32.add(a,b)},h,t,t2,acc)
    case XSubRsp{a} Con{XSubRsp{b},+t2}: rcp(rb7(True{},3n,t2),XSubRsp{U32.add(a,b)},h,t,t2,acc)
    case XAddRsp{a} t1: rcn(rb7(U32.is_zero(a),3n,t1),h,t1,acc)
    case XSubRsp{a} t1: rcn(rb7(U32.is_zero(a),3n,t1),h,t1,acc)
    case inst rest: PeepSt{rest,Con{inst,acc}}
def rdu(fuel: Nat,+d: U32,xs: List<&2,X64Inst>) -> Bool:
  match fuel xs:
    case 0n _: False{}
    case _ Nil{}: False{}
    case 1n+p Con{XStore{5,d2,_},t}: Bool.pick(Bool,U32.is_eq(d,d2),True{},rdu(p,d,t))
    case 1n+p Con{XLoad{_,5,d2},t}: Bool.pick(Bool,U32.is_eq(d,d2),False{},rdu(p,d,t))
    case 1n+p Con{XXmmLoad{_,5,d2},t}: Bool.pick(Bool,U32.is_eq(d,d2),False{},rdu(p,d,t))
    case 1n+p Con{XLabel{_},_}: False{}
    case 1n+p Con{XJmp{_},_}: False{}
    case 1n+p Con{XJcc{_,_},_}: False{}
    case 1n+p Con{XRet{},_}: False{}
    case 1n+p Con{_,t}: rdu(p,d,t)
type PeepCSt is Data:
  PeepCSt{cm: RaVec<U32>,slbl: U32,scm: RaVec<U32>,nf: Bool}
type PeepSSt is Data:
  PeepSSt{xs: List<&2,X64Inst>,cs: PeepCSt,acc: List<&2,X64Inst>}
def rdv(cm: RaVec<U32>,st: PeepCSt) -> PeepCSt:
  PeepCSt{_,sl,scm,_} = st
  PeepCSt{cm,sl,scm,False{}}
def rdw(lcnt: RaVec<U32>,inst: X64Inst,+st: PeepCSt) -> PeepCSt:
  match inst st:
    case XMovRI32{d,+imm} PeepCSt{cm,_,_,_}:
      rdv(raa(2n,d,u32_sel(U32.is_zero(imm),1,u32_sel(U32.is_ge(imm,2),imm,0)),cm),st)
    case XAluRR{7,+d,+s} PeepCSt{cm,_,_,_}: rdv(raa(2n,d,Bool.to_u32(U32.is_eq(d,s)),cm),st)
    case XMovRR{d,s} PeepCSt{+cm,_,_,_}: rdv(raa(2n,d,r6(2n,s,cm),cm),st)
    case XJcc{_,tgt} PeepCSt{+cm,_,_,_}: PeepCSt{cm,tgt,cm,False{}}
    case XJmp{_} PeepCSt{_,sl,scm,_}: PeepCSt{RVEmpty{},sl,scm,True{}}
    case XRet{} PeepCSt{_,sl,scm,_}: PeepCSt{RVEmpty{},sl,scm,True{}}
    case XLabel{+id} PeepCSt{_,sl,scm,nf}:
      PeepCSt{Bool.pick(RaVec<U32>,Bool.and(nf,Bool.and(U32.is_eq(id,sl),rda(id,lcnt))),scm,
        RVEmpty{}),4294967295,RVEmpty{},False{}}
    case XCallSym{_} _: rdv(RVEmpty{},st)
    case XCallReg{_} _: rdv(RVEmpty{},st)
    case XDiv{_,_} PeepCSt{cm,_,_,_}: rdv(raa(2n,2,0,raa(2n,0,0,cm)),st)
    case XPop{d} PeepCSt{cm,_,_,_}: rdv(raa(2n,d,0,cm),st)
    case XCvt{+op,d,_} PeepCSt{cm,_,_,_}: rdv(ra_vec_set_if(U32,2n,u32_eq2(op,1,3),d,0,cm),st)
    case h PeepCSt{+cm,_,_,_}:
      +w = rb8(h)
      rdv(ra_vec_set_if(U32,2n,U32.is_ne(w,0),U32.sub(w,1),0,cm),st)
def rdy(+k: U32,mask: U32,+d: U32,+s: U32,s2: U32,s3: U32,s4: U32,+tr: U32,tr2: U32,tr3: U32,
  zr: U32,cm: RaVec<U32>,+rest: List<&2,X64Inst>) -> Bool:
  +m = u32_sel(u32_in(k,1,31),U32.shln(4294967295,U32.to_nat(U32.sub(32,k))),0)
  +c1 = rb6(Bool.and(Bool.and(Bool.and(U32.is_eq(s,s2),Bool.and(U32.is_eq(s,s3),U32.is_eq(s,s4))),
    Bool.and(U32.is_eq(tr,tr2),U32.is_eq(tr,tr3))),Bool.and(Bool.and(U32.is_ne(m,0),
    U32.is_eq(mask,m)),Bool.and(U32.is_eq(r6(2n,zr,cm),1),
    Bool.and(U32.is_ne(d,s),U32.is_ne(tr,d))))),24n,s,rest)
  rb7(Bool.pick(Bool,U32.is_eq(tr,s),c1,rb6(c1,24n,tr,rest)),3n,rest)
def rd0(ok: Bool,lcnt: RaVec<U32>,+d: U32,+s: U32,+k: U32,+h0: X64Inst,rest_ok: List<&2,X64Inst>,
  rest_fail: List<&2,X64Inst>,+st: PeepCSt,cm_ok: RaVec<U32>,acc_ok: List<&2,X64Inst>,+acc: List<&2,
  X64Inst>) -> PeepSSt:
  PeepCSt{_,sl,scm,_} = st
  Bool.pick(PeepSSt,ok,PeepSSt{rest_ok,PeepCSt{cm_ok,sl,scm,False{}},
    Con{XShift{10,d,k,False{}},Con{XMovRR{d,s},acc_ok}}},
    PeepSSt{rest_fail,rdw(lcnt,h0,st),Con{h0,acc}})
def rd1(lcnt: RaVec<U32>,scnt: RaVec<U32>,+d: U32,+s: U32,+t: List<&2,X64Inst>,+st: PeepCSt,
  +acc: List<&2,X64Inst>) -> PeepSSt:
  match t st:
    case Con{XShift{9,d2,+k,False{}},Con{XShift{9,s2,31,False{}},
      Con{XMovRI32{+mr,+mask},Con{XTestRR{s3,s4},Con{XMovRR{tr,zr},
      Con{XCmov{5,tr2,mr2},Con{XAluRR{6,d3,tr3},+t8}}}}}}} PeepCSt{+cm,_,_,_}:
      rd0(Bool.and(Bool.and(Bool.and(U32.is_eq(d,d2),U32.is_eq(d,d3)),
        Bool.and(U32.is_eq(mr,mr2),Bool.and(U32.is_ne(mr,d),U32.is_ne(mr,s)))),
        rdy(k,mask,d,s,s2,s3,s4,tr,tr2,tr3,zr,cm,t8)),lcnt,d,s,k,XMovRR{d,s},t8,t,st,
        raa(2n,d,0,raa(2n,mr,mask,cm)),Con{XMovRI32{mr,mask},acc},acc)
    case Con{XShift{9,d2,+k,False{}},Con{XShift{9,s2,31,False{}},
      Con{XTestRR{s3,s4},Con{XMovRR{tr,zr},Con{XCmov{5,tr2,mr},
      Con{XAluRR{6,d3,tr3},+t7}}}}}} PeepCSt{+cm,_,_,_}: rd0(Bool.and(Bool.and(U32.is_eq(d,d2),
      U32.is_eq(d,d3)),rdy(k,r6(2n,mr,cm),d,s,s2,s3,s4,tr,tr2,tr3,zr,cm,t7)),lcnt,d,s,k,XMovRR{d,s},
      t7,t,st,raa(2n,d,0,cm),acc,acc)
    case Con{XShift{9,t0b,+k,False{}},Con{XStore{5,+dp,t0c},
      Con{XShift{9,s2,31,False{}},Con{XTestRR{s3,s4},Con{XMovRR{+tr,zr},
      Con{XCmov{5,tr2,mr},Con{XLoad{+d1,5,dp2},Con{XAluRR{6,d2,tr3},+t9}}}}}}}} PeepCSt{+cm,_,_,_}:
      +dk = rc5(dp)
      +c1 = Bool.and(Bool.and(Bool.and(U32.is_eq(d,t0b),U32.is_eq(d,t0c)),
        Bool.and(Bool.and(U32.is_eq(dp,dp2),Bool.and(U32.is_ne(dk,0),U32.is_eq(r6(5n,dk,scnt),1))),
        U32.is_eq(d1,d2))),rdy(k,r6(2n,mr,cm),d1,s,s2,s3,s4,tr,tr2,tr3,zr,cm,t9))
      rd0(Bool.pick(Bool,Bool.or(U32.is_eq(d,d1),Bool.or(U32.is_eq(d,s),U32.is_eq(d,tr))),c1,
        rb6(c1,24n,d,t9)),lcnt,d1,s,k,XMovRR{d,s},t9,t,st,raa(2n,d1,0,cm),acc,acc)
    case t1 _: PeepSSt{t1,rdw(lcnt,XMovRR{d,s},st),Con{XMovRR{d,s},acc}}
def rd2(lcnt: RaVec<U32>,scnt: RaVec<U32>,+h: X64Inst,+t: List<&2,X64Inst>,+st: PeepCSt,
  +acc: List<&2,X64Inst>) -> PeepSSt:
  match h t st:
    case XMovRI32{+r1,+imm} Con{XMul{+d,s},+t2} PeepCSt{+cm,sl,scm,_}:
      +sc = u32_sel(Bool.and(U32.is_eq(s,r1),Bool.and(U32.is_ne(d,r1),U32.is_ne(d,4))),
        u32_sel(U32.is_eq(imm,3),1,u32_sel(U32.is_eq(imm,5),2,u32_sel(U32.is_eq(imm,9),3,0))),0)
      Bool.pick(PeepSSt,rb6(rb7(U32.is_ne(sc,0),3n,t2),6n,r1,t2),
        PeepSSt{t2,PeepCSt{raa(2n,d,0,raa(2n,r1,0,cm)),sl,scm,False{}},
        Con{XMul{d,U32.add(16,sc)},acc}},PeepSSt{t,rdw(lcnt,h,st),Con{h,acc}})
    case XMul{+d,s} t1 PeepCSt{cm,_,_,_}:
      +cv = r6(2n,s,cm)
      +sc = u32_sel(U32.is_ne(d,4),u32_sel(U32.is_eq(cv,3),1,
        u32_sel(U32.is_eq(cv,5),2,u32_sel(U32.is_eq(cv,9),3,0))),0)
      PeepSSt{t1,rdw(lcnt,h,st),Con{Bool.pick(X64Inst,rb7(U32.is_ne(sc,0),3n,t1),
        XMul{d,U32.add(16,sc)},h),acc}}
    case XStore{5,+d,_} t1 _:
      +k = rc5(d)
      PeepSSt{t1,st,Bool.pick(List<&2,X64Inst>,Bool.or(Bool.and(U32.is_ne(k,0),
        U32.is_zero(r6(5n,k,scnt))),rdu(12n,d,t1)),acc,Con{h,acc})}
    case XMovRR{d,s} t1 _: rd1(lcnt,scnt,d,s,t1,st,acc)
    case h1 t1 _: PeepSSt{t1,rdw(lcnt,h1,st),Con{h1,acc}}
def rd3(+lcnt: RaVec<U32>,xs: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> List<&2,X64Inst>:
  match xs:
    case Nil{}: b5k_list_rev(X64Inst,acc)
    case Con{XLabel{+id},t}:
      rd3(lcnt,t,Bool.pick(List<&2,X64Inst>,rdb(id,lcnt),acc,Con{XLabel{id},acc}))
    case Con{h,t}: rd3(lcnt,t,Con{h,acc})
def rd4(+lcnt: RaVec<U32>,+scnt: RaVec<U32>,fuel: Nat,st: PeepSSt) -> List<&2,X64Inst>:
  match fuel st:
    case 0n PeepSSt{_,_,acc}: b5k_list_rev(X64Inst,acc)
    case 1n+p PeepSSt{Nil{},_,acc}: b5k_list_rev(X64Inst,acc)
    case 1n+p PeepSSt{Con{h,t},cs,acc}: rd4(lcnt,scnt,p,rd2(lcnt,scnt,h,t,cs,acc))
def rd5(+dlim: Nat,+use_cmov: Bool,+lcnt: RaVec<U32>,fuel: Nat,st: PeepSt) -> List<&2,X64Inst>:
  match fuel st:
    case 0n PeepSt{_,acc}: b5k_list_rev(X64Inst,acc)
    case 1n+p PeepSt{Nil{},acc}: b5k_list_rev(X64Inst,acc)
    case 1n+p PeepSt{Con{h,t},acc}: rd5(dlim,use_cmov,lcnt,p,rdt(dlim,use_cmov,lcnt,h,t,acc))
def rd6(dlim: Nat,use_cmov: Bool,lcnt: RaVec<U32>,+insts: List<&2,X64Inst>) -> List<&2,X64Inst>:
  rd5(dlim,use_cmov,lcnt,U32.to_nat(b5k_list_len(X64Inst,insts)),PeepSt{insts,Nil{}})
def rd7(xs: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> List<&2,X64Inst>:
  match xs:
    case Nil{}: b5k_list_rev(X64Inst,acc)
    case Con{XMovRR{+d,+s},t}:
      rd7(t,Bool.pick(List<&2,X64Inst>,U32.is_eq(d,s),acc,Con{XMovRR{d,s},acc}))
    case Con{XSubRsp{0},t}: rd7(t,acc)
    case Con{XAddRsp{0},t}: rd7(t,acc)
    case Con{XJmp{+l1},Con{XLabel{+l2},t}}:
      rd7(t,Con{XLabel{l2},Bool.pick(List<&2,X64Inst>,U32.is_eq(l1,l2),acc,Con{XJmp{l1},acc})})
    case Con{h,t}: rd7(t,Con{h,acc})
def rd_u4_ctrl(inst: X64Inst) -> Bool:
  match inst:
    case XLabel{_}: True{}
    case XJmp{_}: True{}
    case XJcc{_,_}: True{}
    case XCallSym{_}: True{}
    case XJmpSym{_}: True{}
    case XCallReg{_}: True{}
    case XRet{}: True{}
    case XPush{_}: True{}
    case XPop{_}: True{}
    case XSubRsp{_}: True{}
    case XAddRsp{_}: True{}
    case XDiv{_,_}: True{}
    case XExtReloc{_,_,_}: True{}
    case _: False{}
def rd_u4_ok(+rc: U32,inst: X64Inst) -> Bool:
  match inst:
    case XSetcc{_,d}: U32.is_ne(d,rc)
    case h: U32.is_zero(rby(rc,h))
def rd_u4_chk(+rc: U32,xs: List<&2,X64Inst>) -> Bool:
  match xs:
    case Nil{}: True{}
    case Con{h,t}: Bool.and(rd_u4_ok(rc,h),rd_u4_chk(rc,t))
type PeepU4 is Data:
  PeepU4{ok: Bool,rc: U32,body: List<&2,X64Inst>,rest: List<&2,X64Inst>}
def rd_u4_scan(+lid: U32,lim: Nat,+cnt: U32,xs: List<&2,X64Inst>,+rev: List<&2,X64Inst>) -> PeepU4:
  match lim xs:
    case 0n _: PeepU4{False{},0,Nil{},Nil{}}
    case _ Nil{}: PeepU4{False{},0,Nil{},Nil{}}
    case 1n+p Con{XAluRI{1,+rc,1},Con{XJcc{5,+tgt},+rest}}:
      +hit = Bool.and(U32.is_eq(tgt,lid),Bool.and(U32.is_ge(cnt,2),
        Bool.and(U32.is_ne(rc,4),Bool.and(U32.is_ne(rc,5),rd_u4_chk(rc,rev)))))
      opt_if(PeepU4,hit,_=>PeepU4{True{},rc,rev,rest},_=>
        rd_u4_scan(lid,p,U32.add(cnt,1),Con{XJcc{5,tgt},rest},Con{XAluRI{1,rc,1},rev}))
    case 1n+p Con{+h,t}:
      opt_if(PeepU4,rd_u4_ctrl(h),_=>PeepU4{False{},0,Nil{},Nil{}},_=>
        rd_u4_scan(lid,p,U32.add(cnt,1),t,Con{h,rev}))
def rd_u4_emit(+rc: U32,+lid: U32,+nl: U32,+rev: List<&2,X64Inst>,+acc: List<&2,
  X64Inst>) -> List<&2,X64Inst>:
  +lu = nl
  +lt = U32.add(nl,1)
  +ld = U32.add(nl,2)
  a0: List<&2,X64Inst> = Con{XLabel{lu},Con{XJcc{2,lt},Con{XCmpRI{rc,4},Con{XLabel{lid},acc}}}}
  a1 = b5k_list_app(X64Inst,rev,b5k_list_app(X64Inst,rev,
    b5k_list_app(X64Inst,rev,b5k_list_app(X64Inst,rev,a0))))
  a2: List<&2,X64Inst> = Con{XLabel{lt},Con{XJcc{4,ld},Con{XTestRR{rc,rc},Con{XJcc{3,lu},
    Con{XCmpRI{rc,4},Con{XAluRI{1,rc,4},a1}}}}}}
  Con{XLabel{ld},Con{XJcc{5,lt},Con{XAluRI{1,rc,1},b5k_list_app(X64Inst,rev,a2)}}}
def rd_u4_un(-R: Type,r: PeepU4,k: Bool -> U32 -> List<&2,X64Inst> -> List<&2,X64Inst> -> R) -> R:
  PeepU4{ok,rc,rev,rest} = r
  k(ok,rc,rev,rest)
def rd_u4(fuel: Nat,xs: List<&2,X64Inst>,+nl: U32,+acc: List<&2,X64Inst>) -> List<&2,X64Inst>:
  match fuel xs:
    case 0n rest: b5k_list_rev_go(X64Inst,acc,rest)
    case _ Nil{}: b5k_list_rev(X64Inst,acc)
    case 1n+p Con{XLabel{+lid},+t}:
      +p1 = p
      rd_u4_un(List<&2,X64Inst>,opt_if(PeepU4,U32.is_lt(nl,130000),
        _=>rd_u4_scan(lid,24n,0,t,Nil{}),_=>PeepU4{False{},0,Nil{},Nil{}}),
        ok=>rc=>rev=>rest=>opt_if(List<&2,X64Inst>,ok,
        _=>rd_u4(p1,rest,U32.add(nl,3),rd_u4_emit(rc,lid,nl,rev,acc)),
        _=>rd_u4(p1,t,nl,Con{XLabel{lid},acc})))
    case 1n+p Con{h,t}: rd_u4(p,t,nl,Con{h,acc})
def rd8(fast: Bool,f: X64Fn) -> X64Fn:
  match fast f:
    case True{} X64Fn{name,is_glob,insts}: X64Fn{name,is_glob,rd7(insts,Nil{})}
    case False{} X64Fn{name,is_glob,+insts}:
      +t = rck(insts,PeepLbls{RVEmpty{},False{}},tbl=>any=>
        opt_if(List<&2,X64Inst>,any,_=>rcm(insts,tbl,Nil{}),_=>insts))
      +lcnt = rc9(t,RVEmpty{})
      +p1 = opt_if(List<&2,X64Inst>,U32.is_gt(b5k_list_len(X64Inst,t),1000),_=>
        rd6(24n,True{},lcnt,t),_=>rd6(24n,True{},lcnt,rd6(24n,True{},lcnt,t)))
      +lc2 = rc9(p1,RVEmpty{})
      +xs = rd3(lc2,p1,Nil{})
      +xs2 = rd4(lc2,rc8(True{},xs,RVEmpty{}),U32.to_nat(b5k_list_len(X64Inst,xs)),
        PeepSSt{xs,PeepCSt{RVEmpty{},4294967295,RVEmpty{},False{}},Nil{}})
      X64Fn{name,is_glob,rd_u4(U32.to_nat(b5k_list_len(X64Inst,xs2)),xs2,100000,Nil{})}
