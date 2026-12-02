# bend5k/elf.bend — Direct x86-64 Machine Code & ELF64 Relocatable Emitter
def eaa(w: U32,r: U32,x: U32,b: U32) -> U32:
  U32.or(U32.or(64,U32.shln(U32.and(w,1),3n)),U32.or(U32.shln(U32.and(U32.shrn(r,3n),1),2n),
    U32.or(U32.shln(U32.and(U32.shrn(x,3n),1),1n),U32.and(U32.shrn(b,3n),1))))
def eab(md: U32,reg: U32,rm: U32) -> U32:
  U32.or(U32.or(U32.shln(U32.and(md,3),6n),U32.shln(U32.and(reg,7),3n)),U32.and(rm,7))
def eac(a: U32,b: U32) -> Bool: Bool.or(U32.is_ge(a,8),U32.is_ge(b,8))
def ead(+op: U32) -> U32:
  Bool.pick(U32,U32.is_eq(op,0),1,
    Bool.pick(U32,U32.is_eq(op,1),41,Bool.pick(U32,U32.is_eq(op,5),33,Bool.pick(U32,U32.is_eq(op,6),9,49))))
def eae(+op: U32) -> U32:
  Bool.pick(U32,U32.is_eq(op,0),0,
    Bool.pick(U32,U32.is_eq(op,1),5,Bool.pick(U32,U32.is_eq(op,5),4,Bool.pick(U32,U32.is_eq(op,6),1,6))))
def eaf(v: U32) -> Bool: U32.is_lt(U32.add(v,128),256)
def eah(+base: U32,+disp: U32) -> U32:
  +md = Bool.pick(U32,Bool.and(U32.is_zero(disp),U32.is_ne(U32.and(base,7),5)),0,Bool.pick(U32,eaf(disp),1,2))
  U32.add(Bool.pick(U32,U32.is_eq(U32.and(base,7),4),1,0),
    Bool.pick(U32,U32.is_zero(md),0,Bool.pick(U32,U32.is_eq(md,1),1,4)))
def eai(+dst: U32,amt: U32) -> U32:
  U32.add(Bool.pick(U32,U32.is_ge(dst,8),1,0),Bool.pick(U32,U32.is_eq(amt,1),2,3))
def eak(+w: U32,+d: U32,+base: U32,+idx: U32) -> U32:
  +rx = Bool.or(U32.is_ne(w,0),Bool.or(U32.is_ge(d,8),Bool.or(U32.is_ge(idx,8),U32.is_ge(base,8))))
  U32.add(3,U32.add(Bool.to_u32(rx),Bool.to_u32(U32.is_eq(U32.and(base,7),5))))
def eal(inst: X64Inst) -> U32:
  match inst:
    case XMovRI32{dst,_}: Bool.pick(U32,U32.is_lt(dst,8),5,6)
    case XMovRI64{_,_,_}: 10
    case XLoad{_,base,disp}: U32.add(3,eah(base,disp))
    case XStore{base,disp,_}: U32.add(3,eah(base,disp))
    case XLeaRip{_,_}: 7
    case XAluRR{op,+dst,src}: Bool.pick(U32,Bool.and(U32.is_eq(op,7),Bool.and(U32.is_eq(dst,src),U32.is_lt(dst,8))),2,3)
    case XAluRI{_,_,imm}: Bool.pick(U32,eaf(imm),4,7)
    case XShift{10,dst,amt,False{}}: eai(dst,amt)
    case XShift{11,dst,amt,False{}}: eai(dst,amt)
    case XShift{_,_,amt,by_cl}: Bool.pick(U32,Bool.or(by_cl,U32.is_eq(amt,1)),3,4)
    case XMul{_,_}: 4
    case XCmpRI{_,imm}: Bool.pick(U32,eaf(imm),4,7)
    case XSetcc{_,dst}: Bool.pick(U32,U32.is_ge(dst,4),4,3)
    case XCmov{_,_,_}: 4
    case XPush{reg}: Bool.pick(U32,U32.is_lt(reg,8),1,2)
    case XPop{reg}: Bool.pick(U32,U32.is_lt(reg,8),1,2)
    case XSubRsp{imm}: Bool.pick(U32,eaf(imm),4,7)
    case XAddRsp{imm}: Bool.pick(U32,eaf(imm),4,7)
    case XLabel{_}: 0
    case XJmp{_}: 5
    case XJcc{_,_}: 6
    case XCallSym{_}: 5
    case XJmpSym{_}: 5
    case XCallReg{reg}: Bool.pick(U32,U32.is_lt(reg,8),2,3)
    case XRet{}: 1
    case XXmmRR{+op,dst,src}:
      +bo = U32.and(op,15)
      +vi = Bool.or(Bool.or(U32.is_eq(bo,8),U32.is_eq(bo,9)),Bool.or(U32.is_eq(bo,12),U32.is_eq(bo,13)))
      Bool.pick(U32,U32.is_ge(op,256),Bool.pick(U32,vi,6,5),Bool.pick(U32,U32.is_eq(op,14),3,
        U32.add(U32.add(3,Bool.pick(U32,U32.is_eq(op,13),1,0)),
          U32.add(Bool.pick(U32,U32.is_lt(op,5),1,0),Bool.pick(U32,eac(dst,src),1,0)))))
    case XXmmLoad{+dst,+base,disp}:
      U32.add(Bool.pick(U32,U32.is_ge(dst,32),5,
        U32.add(Bool.pick(U32,U32.is_ge(dst,16),3,4),Bool.pick(U32,eac(U32.and(dst,15),base),1,0))),eah(base,disp))
    case XXmmStore{+base,disp,+src}:
      U32.add(Bool.pick(U32,U32.is_ge(src,48),5,
        U32.add(Bool.pick(U32,Bool.and(U32.is_ge(src,16),U32.is_lt(src,32)),3,4),
        Bool.pick(U32,eac(U32.and(src,15),base),1,0))),eah(base,disp))
    case XCvt{op,dst,src}: Bool.pick(U32,Bool.or(U32.is_lt(op,2),eac(dst,src)),5,4)
    case XExtReloc{+k,_,+c}:
      Bool.pick(U32,U32.is_eq(k,2),7,Bool.pick(U32,U32.is_eq(k,3),3,Bool.pick(U32,U32.is_eq(k,4),
            (+code = c; +base_1 = U32.and(code,15); +idx = U32.and(U32.shrn(code,4n),
              15); +dst_1 = U32.and(U32.shrn(code,8n),
              15); +rx = Bool.or(U32.is_ge(dst_1,8),Bool.or(U32.is_ge(idx,8),U32.is_ge(base_1,8))); U32.add(3,
                U32.add(Bool.to_u32(rx),Bool.to_u32(U32.is_eq(U32.and(base_1,7),5))))),
                  Bool.pick(U32,U32.is_eq(k,5),23,0))))
    case _: 3
def eam(+id: U32) -> U32: Bool.pick(U32,U32.is_ge(id,2147483648),U32.add(U32.sub(id,2147483648),131072),id)
def ean(xs: List<&2,X64Inst>) -> Bool:
  match xs:
    case Con{h,_}: U32.is_zero(rb0(h))
    case Nil{}: True{}
def eao(+r: U32,inst: X64Inst) -> Bool:
  match inst:
    case XLoad{d,b,_}: Bool.and(U32.is_eq(d,r),U32.is_ne(b,r))
    case XMovRR{d,s}: Bool.and(U32.is_eq(d,r),U32.is_ne(s,r))
    case XMovRI32{d,_}: U32.is_eq(d,r)
    case XAluRR{7,d,s}: Bool.and(U32.is_eq(d,r),U32.is_eq(s,r))
    case _: False{}
def eap(ok: Bool,+idx: U32,xs: List<&2,X64Inst>) -> U32:
  match ok xs:
    case False{} _: 0
    case True{} Con{XAluRR{0,+d2,+s2},Con{XLoad{+d3,+b3,0},+t3}}:
      +nf = ean(t3)
      +same = Bool.and(U32.is_eq(d2,idx),U32.is_ne(s2,idx))
      Bool.pick(U32,Bool.and(same,Bool.and(Bool.and(U32.is_eq(d3,idx),U32.is_eq(b3,idx)),nf)),U32.add(16,s2),
        Bool.pick(U32,Bool.and(same,
          Bool.and(Bool.and(U32.is_ne(d3,idx),U32.is_eq(b3,idx)),Bool.and(nf,rb4(8n,idx,t3)))),
          U32.add(U32.add(80,s2),U32.shln(d3,8n)),Bool.pick(U32,same,U32.add(32,s2),
              Bool.pick(U32,Bool.and(Bool.and(U32.is_eq(s2,idx),U32.is_ne(d2,idx)),
              Bool.and(Bool.and(U32.is_eq(d3,idx),U32.is_ne(b3,idx)),nf)),U32.add(48,d2),0))))
    case True{} Con{XAluRR{0,+d2,+s2},Con{XXmmLoad{+d3,+b3,0},+t3}}:
      +same = Bool.and(U32.is_eq(d2,idx),U32.is_ne(s2,idx))
      Bool.pick(U32,Bool.and(same,Bool.and(Bool.and(U32.is_lt(d3,16),U32.is_eq(b3,idx)),
          Bool.and(ean(t3),rb4(8n,idx,t3)))),
        U32.add(U32.add(96,s2),U32.shln(d3,8n)),Bool.pick(U32,same,U32.add(32,s2),0))
    case True{} Con{XAluRR{0,+d2,+s2},Con{XXmmStore{+b3,0,+s3},+t3}}:
      +same = Bool.and(U32.is_eq(d2,idx),U32.is_ne(s2,idx))
      Bool.pick(U32,Bool.and(same,Bool.and(Bool.and(U32.is_lt(s3,16),U32.is_eq(b3,idx)),
          Bool.and(ean(t3),rb4(8n,idx,t3)))),
        U32.add(U32.add(112,s2),U32.shln(s3,8n)),Bool.pick(U32,same,U32.add(32,s2),0))
    case True{} Con{XAluRR{0,+d2,+s2},Con{XStore{+b3,0,+v3},Con{+nxt,t4}}}:
      Bool.pick(U32,Bool.and(Bool.and(U32.is_eq(d2,idx),U32.is_ne(s2,idx)),
          Bool.and(Bool.and(U32.is_eq(b3,idx),U32.is_ne(v3,idx)),
        Bool.and(eao(idx,nxt),ean(t4)))),U32.add(U32.add(64,s2),U32.shln(v3,8n)),
        Bool.pick(U32,Bool.and(U32.is_eq(d2,idx),U32.is_ne(s2,idx)),U32.add(32,s2),0))
    case True{} Con{XAluRR{0,+d2,+s2},Con{+nxt,+t3}}:
      Bool.pick(U32,Bool.and(Bool.and(U32.is_eq(d2,idx),U32.is_ne(s2,idx)),ean(Con{nxt,t3})),U32.add(32,s2),
        Bool.pick(U32,Bool.and(Bool.and(U32.is_eq(s2,idx),U32.is_ne(d2,idx)),
        Bool.and(eao(idx,nxt),ean(t3))),U32.add(48,d2),0))
    case True{} Con{XAluRR{0,+d2,+s2},Nil{}}: Bool.pick(U32,Bool.and(U32.is_eq(d2,idx),U32.is_ne(s2,idx)),
      U32.add(32,s2),0)
    case True{} _: 0
def eaq(xs: List<&2,X64Inst>,+reg: U32) -> Bool:
  match xs:
    case Con{XShift{8,r1,32,False{}},Con{XShift{9,r2,32,False{}},_}}: Bool.and(U32.is_eq(r1,reg),U32.is_eq(r2,reg))
    case _: False{}
def ear(xs: List<&2,X64Inst>,reg: U32) -> Bool:
  match xs:
    case Con{XShift{9,r2,32,False{}},t}: Bool.and(U32.is_eq(r2,reg),ean(t))
    case _: False{}
def eau(t: List<&2,X64Inst>) -> U32:
  match t:
    case Con{XAluRI{_,_,imm},_}: imm
    case _: 0
def eav(fuel: Nat,+r: U32,xs: List<&2,X64Inst>) -> Bool:
  match fuel xs:
    case 0n _: False{}
    case _ Nil{}: False{}
    case 1n+p Con{XLabel{_},t}: Bool.and(U32.is_zero(r),eav(p,0,t))
    case 1n+p Con{XJcc{_,_},t}: Bool.and(U32.is_zero(r),rb4(6n,0,t))
    case 1n+p Con{h,t}:
      +u = rby(r,h)
      Bool.pick(Bool,U32.is_eq(u,1),True{},Bool.pick(Bool,U32.is_eq(u,2),False{},eav(p,r,t)))
def eaw(+tmp: U32,+base: U32,+disp: U32,t: List<&2,X64Inst>) -> U32:
  match t:
    case Con{XAluRR{+op,+d,+s},+t2}:
      Bool.pick(U32,rb6(Bool.and(U32.is_eq(s,tmp),U32.is_ne(d,tmp)),12n,tmp,t2),U32.or(Bool.pick(U32,eaq(t2,d),2,1),
        U32.or(U32.shln(U32.add(ead(op),2),4n),U32.shln(d,12n))),0)
    case Con{XCmpRR{+a,+b},+t2}:
      +cr = Bool.and(U32.is_eq(b,tmp),U32.is_ne(a,tmp))
      Bool.pick(U32,rb6(Bool.or(cr,Bool.and(U32.is_eq(a,tmp),U32.is_ne(b,tmp))),12n,tmp,t2),
        U32.or(1,U32.or(U32.shln(Bool.pick(U32,cr,59,57),4n),U32.shln(Bool.pick(U32,cr,a,b),12n))),0)
    case Con{XAluRI{+op,+r2,_},
      Con{XShift{8,+m1,32,False{}},Con{XShift{9,+m2,32,False{}},Con{XStore{+b2,+d2,+r3},+t4}}}}:
      Bool.pick(U32,opt_if(Bool,Bool.and(Bool.and(Bool.and(U32.is_eq(r2,tmp),U32.is_eq(r3,tmp)),
            Bool.and(U32.is_eq(m1,tmp),U32.is_eq(m2,tmp))),Bool.and(Bool.and(U32.is_ne(tmp,base),U32.is_ne(base,5)),
              Bool.and(Bool.and(U32.is_eq(b2,base),U32.is_eq(d2,disp)),ean(t4)))),_=>eav(6n,tmp,t4),_=>False{}),
        U32.or(4,U32.shln(eae(op),4n)),0)
    case Con{XAluRI{+op,+r2,_},Con{XStore{+b2,+d2,+r3},+t3}}:
      Bool.pick(U32,rb6(Bool.and(Bool.and(U32.is_eq(r2,tmp),U32.is_eq(r3,tmp)),
        Bool.and(U32.is_ne(tmp,base),Bool.and(U32.is_eq(b2,base),U32.is_eq(d2,disp)))),12n,tmp,t3),
          U32.or(3,U32.shln(eae(op),4n)),0)
    case _: 0
def eax(sc: U32,+k: U32,ok_shl: Bool,ok_mov: Bool) -> Nat:
  Bool.pick(Nat,U32.is_ne(sc,0),Bool.pick(Nat,Bool.or(U32.is_eq(k,1),U32.is_ge(k,4)),2n,1n),
    Bool.pick(Nat,ok_shl,2n,Bool.pick(Nat,ok_mov,1n,0n)))
def eay(xs: List<&2,X64Inst>) -> List<&2,X64Inst>:
  match xs:
    case Con{_,Con{_,t}}: t
    case _: Nil{}
def eaz(+d: U32,+s: U32,t: List<&2,X64Inst>) -> U32:
  match t:
    case Con{XAluRR{0,+d2,+s2},+t2}:
      +m32 = eaq(t2,d)
      +after = Bool.pick(List<&2,X64Inst>,m32,eay(t2),t2)
      +ok = Bool.and(Bool.and(U32.is_eq(d,d2),U32.is_ne(s,d)),
        Bool.and(Bool.and(U32.is_ne(s2,4),U32.is_ne(s2,d)),ean(after)))
      Bool.pick(U32,ok,U32.or(Bool.pick(U32,m32,2,1),U32.shln(s2,4n)),0)
    case Con{XAluRI{+op,+d2,+imm},+t2}:
      +m32 = eaq(t2,d)
      +after = Bool.pick(List<&2,X64Inst>,m32,eay(t2),t2)
      +ok_op = Bool.or(U32.is_zero(op),Bool.and(U32.is_eq(op,1),U32.is_lt(imm,2147483648)))
      +ok = Bool.and(Bool.and(ok_op,Bool.and(U32.is_eq(d,d2),U32.is_ne(s,d))),ean(after))
      Bool.pick(U32,ok,Bool.pick(U32,m32,4,3),0)
    case _: 0
def ea0(t: List<&2,X64Inst>) -> U32:
  match t:
    case Con{XAluRI{op,_,+imm},_}: Bool.pick(U32,U32.is_zero(op),imm,U32.sub(0,imm))
    case _: 0
type LutArm is Data:
  LutArm{ok: Bool,is_xmm: Bool,val: U32,dst: U32,copy: U32,gtmp: U32,join: U32,rest: List<&2,X64Inst>}
type LutHit is Data:
  LutHit{ok: Bool,is_xmm: Bool,idx: U32,dst: U32,copy: U32,gtmp: U32,join: U32,def_lbl: U32,n: U32,
    vals: List<&2,U32>,rest: List<&2,X64Inst>}
def ea2(ok: Bool,is_xmm: Bool,val: U32,+dst: U32,gtmp: U32,tail: List<&2,X64Inst>) -> LutArm:
  match is_xmm tail:
    case False{} Con{XMovRR{c,d2},Con{XJmp{j},r}}: LutArm{Bool.and(ok,U32.is_eq(dst,d2)),False{},val,dst,c,gtmp,j,r}
    case True{} Con{XXmmRR{7,c,x2},Con{XJmp{j},r}}: LutArm{Bool.and(ok,U32.is_eq(dst,x2)),True{},val,dst,c,gtmp,j,r}
    case _ Con{XJmp{j},r}: LutArm{ok,is_xmm,val,dst,dst,gtmp,j,r}
    case _ _: LutArm{False{},False{},0,0,0,16,0,tail}
def ea3(xs: List<&2,X64Inst>) -> LutArm:
  match xs:
    case Con{XMovRI32{+g,v},Con{XCvt{2,+x,g1},r}}: ea2(U32.is_eq(g,g1),True{},v,x,g,r)
    case Con{XMovRI32{+d,v},r}: ea2(True{},False{},v,d,16,r)
    case Con{XAluRR{7,+d,d1},r}: ea2(U32.is_eq(d,d1),False{},0,d,16,r)
    case Con{XXmmRR{6,+x,x1},Con{XMovRI32{+g,+v},Con{XCvt{2,+x2,g1},Con{XXmmRR{1,x3,x2b},r}}}}:
      ea2(Bool.and(Bool.and(U32.is_eq(x,x1),U32.is_eq(g,g1)),
        Bool.and(U32.is_eq(x,x3),Bool.and(U32.is_eq(x2,x2b),U32.is_ne(x,x2)))),True{},
        Bool.pick(U32,U32.is_zero(v),0,U32.xor(v,2147483648)),x,g,r)
    case Con{XXmmRR{6,+x,x1},r}: ea2(U32.is_eq(x,x1),True{},0,x,16,r)
    case _: LutArm{False{},False{},0,0,0,16,0,xs}
type LutSt is Data:
  LutSt{done: Bool,is_xmm: Bool,idx: U32,dst: U32,copy: U32,gtmp: U32,join: U32,elbl: U32,k: U32,vals: List<&2,
    U32>,xs: List<&2,X64Inst>}
def ea4() -> LutHit: LutHit{False{},False{},0,0,0,16,0,0,0,Nil{},Nil{}}
def ea5_k(+lcnt: RaVec<U32>,+is_xmm: Bool,+idx: U32,+dst: U32,+copy: U32,+gtmp: U32,+join: U32,+elbl: U32,
  +k: U32,+vals: List<&2,U32>,+lid: U32,+r: U32,+kv: U32,+nlbl: U32,+body: List<&2,X64Inst>,arm: LutArm) -> LutSt:
  LutArm{aok,axmm,av,ad,ac,+ag,aj,arest} = arm
  ok = Bool.and(Bool.and(Bool.and(U32.is_eq(lid,elbl),rda(lid,lcnt)),Bool.and(U32.is_eq(r,idx),U32.is_eq(kv,k))),
    Bool.and(Bool.and(aok,U32.is_eq(Bool.to_u32(axmm),Bool.to_u32(is_xmm))),
      Bool.and(Bool.and(U32.is_eq(ad,dst),U32.is_eq(ac,copy)),
      Bool.and(U32.is_eq(aj,join),Bool.or(U32.is_eq(ag,16),Bool.or(U32.is_eq(gtmp,16),U32.is_eq(ag,gtmp)))))))
  Bool.pick(LutSt,ok,
    LutSt{False{},is_xmm,idx,dst,copy,Bool.pick(U32,U32.is_eq(gtmp,16),ag,gtmp),join,nlbl,U32.add(k,1),
      Con{av,vals},arest},LutSt{True{},is_xmm,idx,dst,copy,gtmp,join,elbl,k,vals,
      Con{XLabel{lid},Con{XCmpRI{r,kv},Con{XJcc{5,nlbl},body}}}})
def ea5(fuel: Nat,+lcnt: RaVec<U32>,st: LutSt) -> LutHit:
  match fuel st:
    case 1n+p LutSt{False{},is_xmm,idx,dst,copy,gtmp,join,elbl,k,vals,
      Con{XLabel{lid},Con{XCmpRI{r,kv},Con{XJcc{5,nlbl},+body}}}}:
      ea5(p,lcnt,ea5_k(lcnt,is_xmm,idx,dst,copy,gtmp,join,elbl,k,vals,lid,r,kv,nlbl,body,ea3(body)))
    case _ LutSt{_,+is_xmm,+idx,+dst,copy,+gtmp,join,+elbl,+k,vals_rev,Con{XLabel{+lid},t}}:
      LutHit{Bool.and(Bool.and(U32.is_ge(k,5),U32.is_eq(lid,elbl)),
        Bool.and(U32.is_ne(idx,4),Bool.pick(Bool,is_xmm,Bool.and(U32.is_zero(gtmp),U32.is_ne(idx,0)),
        Bool.and(U32.is_ne(dst,idx),U32.is_ne(dst,4))))),is_xmm,idx,dst,copy,gtmp,join,elbl,k,
        b5k_list_rev(U32,vals_rev),Con{XLabel{lid},t}}
    case _ _: ea4()
def ea6_k(lcnt: RaVec<U32>,idx: U32,nlbl: U32,arm: LutArm) -> LutHit:
  LutArm{aok,is_xmm,v0,dst,copy,gtmp,join,rest} = arm
  opt_if(LutHit,aok,_=>ea5(256n,lcnt,LutSt{False{},is_xmm,idx,dst,copy,gtmp,join,nlbl,1,Con{v0,Nil{}},rest}),_=>ea4())
def ea6(ok: Bool,+lcnt: RaVec<U32>,idx: U32,nlbl: U32,body: List<&2,X64Inst>) -> LutHit:
  match ok:
    case False{}: ea4()
    case True{}: ea6_k(lcnt,idx,nlbl,ea3(body))
def ea7(+is_xmm: Bool,+idx: U32,+dst: U32,+copy: U32,+gtmp: U32,n: U32) -> U32:
  +base = Bool.pick(U32,is_xmm,gtmp,dst)
  l_ld = U32.add(U32.add(Bool.pick(U32,is_xmm,5,3),
    Bool.to_u32(Bool.or(U32.is_ge(dst,8),Bool.or(U32.is_ge(idx,8),U32.is_ge(base,8))))),
    Bool.pick(U32,U32.is_eq(U32.and(base,7),5),1,0))
  U32.add(U32.add(Bool.pick(U32,eaf(n),4,7),18),U32.add(l_ld,
      Bool.pick(U32,U32.is_eq(copy,dst),0,Bool.pick(U32,is_xmm,U32.add(3,Bool.to_u32(eac(copy,dst))),3))))
type P1St is Data:
  P1St{xs: List<&2,X64Inst>,skip: Nat,off: U32,lbls: RaVec<U32>}
def ea8(do_lut: Bool,op: U32,d: U32,ok32: Bool,lcnt: RaVec<U32>,t: List<&2,X64Inst>) -> LutHit:
  match do_lut op ok32 t:
    case True{} 1 True{} Con{_,Con{_,Con{XJcc{5,nlbl},body}}}: ea6(True{},lcnt,d,nlbl,body)
    case True{} 1 False{} Con{XJcc{5,nlbl},body}: ea6(True{},lcnt,d,nlbl,body)
    case _ _ _ _: ea4()
def ea9(lh: LutHit,off_hit: U32,off_miss: U32,skip_miss: Nat,t: List<&2,X64Inst>,lbls: RaVec<U32>) -> P1St:
  match lh:
    case LutHit{True{},is_xmm,idx,dst,copy,gtmp,_,_,n,_,rest}:
      P1St{rest,0n,U32.add(off_hit,ea7(is_xmm,idx,dst,copy,gtmp,n)),lbls}
    case LutHit{False{},_,_,_,_,_,_,_,_,_,_}: P1St{t,skip_miss,off_miss,lbls}
def eba(fuel: Nat,+do_lut: Bool,+lcnt: RaVec<U32>,st: P1St) -> RaVec<U32>:
  match fuel st:
    case 0n P1St{_,_,_,lbls}: lbls
    case _ P1St{Nil{},_,_,lbls}: lbls
    case 1n+p P1St{Con{_,t},1n+sk,off,lbls}: eba(p,do_lut,lcnt,P1St{t,sk,off,lbls})
    case 1n+p P1St{Con{XLabel{id},t},_,+off,lbls}:
      eba(p,do_lut,lcnt,P1St{t,0n,off,ra_vec_set(U32,9n,eam(id),off,lbls)})
    case 1n+p P1St{Con{XExtReloc{5,_,+c},t},_,off,lbls}:
      eba(p,do_lut,lcnt,P1St{t,U32.to_nat(U32.shrn(c,8n)),U32.add(off,23),lbls})
    case 1n+p P1St{Con{XTestRR{+a,+b},Con{XJcc{5,+nlbl},+body}},_,+off,lbls}:
      eba(p,do_lut,lcnt,ea9(ea6(Bool.and(do_lut,U32.is_eq(a,b)),lcnt,a,nlbl,body),off,U32.add(off,3),0n,
        Con{XJcc{5,nlbl},body},lbls))
    case 1n+p P1St{Con{XCmpRI{+a,0},Con{XJcc{5,+nlbl},+body}},_,+off,lbls}:
      eba(p,do_lut,lcnt,ea9(ea6(do_lut,lcnt,a,nlbl,body),off,U32.add(off,eal(XCmpRI{a,0})),0n,
        Con{XJcc{5,nlbl},body},lbls))
    case 1n+p P1St{Con{XLoad{+d,+base,+disp},+t},_,off,lbls}:
      +lc = eaw(d,base,disp,t)
      +k = U32.and(lc,15)
      +ex = eah(base,disp)
      +li = Bool.pick(U32,eaf(eau(t)),1,4)
      eba(p,do_lut,lcnt,P1St{t,Bool.pick(Nat,U32.is_eq(k,2),3n,Bool.pick(Nat,U32.is_eq(k,3),2n,U32.to_nat(k))),
          U32.add(off,Bool.pick(U32,U32.is_eq(k,2),U32.add(U32.add(2,Bool.pick(U32,eac(U32.shrn(lc,12n),base),1,0)),ex),
                Bool.pick(U32,U32.is_eq(k,3),U32.add(U32.add(3,ex),li),Bool.pick(U32,U32.is_eq(k,4),
                  U32.add(U32.add(U32.add(2,Bool.pick(U32,U32.is_ge(base,8),1,0)),ex),li),U32.add(3,ex))))),lbls})
    case 1n+p P1St{Con{XAluRR{+op,+d,+s},+t},_,off,lbls}:
      +ok = eaq(t,d)
      eba(p,do_lut,lcnt,P1St{t,Bool.pick(Nat,ok,2n,0n),U32.add(off,Bool.pick(U32,ok,
        Bool.pick(U32,Bool.pick(Bool,Bool.and(U32.is_eq(op,7),U32.is_eq(d,s)),U32.is_ge(d,8),eac(d,s)),3,2),
        Bool.pick(U32,Bool.and(U32.is_eq(op,7),Bool.and(U32.is_eq(d,s),U32.is_lt(d,8))),2,3))),lbls})
    case 1n+p P1St{Con{XAluRI{+op,+d,+imm},+t},_,off,lbls}:
      +ok = eaq(t,d)
      +no = U32.add(off,Bool.pick(U32,ok,
          (+dst = d; U32.add(Bool.pick(U32,U32.is_ge(dst,8),1,0),Bool.pick(U32,eaf(imm),3,6))),
          Bool.pick(U32,eaf(imm),4,7)))
      eba(p,do_lut,lcnt,ea9(ea8(do_lut,op,d,ok,lcnt,t),no,no,Bool.pick(Nat,ok,2n,0n),t,lbls))
    case 1n+p P1St{Con{XMul{+d,+s},+t},_,off,lbls}:
      +ok = eaq(t,d)
      eba(p,do_lut,lcnt,P1St{t,Bool.pick(Nat,ok,2n,0n),U32.add(off,
            (+d_1 = d; +s_1 = s; +md = Bool.pick(U32,U32.is_eq(U32.and(d_1,7),5),1,0); Bool.pick(U32,U32.is_ge(s_1,17),
              Bool.pick(U32,ok,U32.add(3,U32.add(Bool.pick(U32,U32.is_ge(d_1,8),1,0),md)),U32.add(4,md)),
                Bool.pick(U32,ok,Bool.pick(U32,eac(d_1,s_1),4,3),4)))),lbls})
    case 1n+p P1St{Con{XMovRR{+d,+s},+t},_,off,lbls}:
      +mc = eaz(d,s,t)
      +k = U32.and(mc,15)
      eba(p,do_lut,lcnt,P1St{t,Bool.pick(Nat,U32.is_zero(k),0n,
        Bool.pick(Nat,Bool.or(U32.is_eq(k,2),U32.is_eq(k,4)),3n,1n)),U32.add(off,
            (+d_2 = d; +s_2 = s; +k_2 = U32.and(mc,15); +disp_1 = ea0(t); Bool.pick(U32,U32.is_zero(k_2),3,
              Bool.pick(U32,U32.is_le(k_2,2),eak(Bool.to_u32(U32.is_eq(k_2,1)),d_2,s_2,U32.shrn(mc,4n)),
                U32.add(U32.add(2,Bool.to_u32(Bool.or(U32.is_eq(k_2,3),eac(d_2,s_2)))),eah(s_2,disp_1)))))),lbls})
    case 1n+p P1St{Con{XShift{8,+d,+amt,False{}},+t},_,off,lbls}:
      +sc = eap(Bool.and(U32.is_eq(amt,3),U32.is_ne(d,4)),d,t)
      +ok_shl = Bool.and(U32.is_zero(sc),Bool.and(U32.is_lt(amt,32),eaq(t,d)))
      +ok_mov = Bool.and(U32.is_eq(amt,32),ear(t,d))
      eba(p,do_lut,lcnt,P1St{t,eax(sc,U32.and(U32.shrn(sc,4n),7),ok_shl,ok_mov),U32.add(off,
            Bool.pick(U32,U32.is_ne(sc,0),
              (+idx = d; +k_1 = U32.and(U32.shrn(sc,4n),7); +base_1 = U32.and(sc,15); +val = U32.shrn(sc,
                8n); Bool.pick(U32,U32.is_ge(k_1,6),U32.add(5,U32.add(
                  Bool.to_u32(Bool.or(U32.is_ge(val,8),Bool.or(U32.is_ge(idx,8),U32.is_ge(base_1,8)))),
                  Bool.to_u32(U32.is_eq(U32.and(base_1,7),5)))),
                  Bool.pick(U32,U32.is_eq(U32.and(base_1,7),5),5,4))),Bool.pick(U32,ok_shl,eai(d,amt),
                Bool.pick(U32,ok_mov,Bool.pick(U32,U32.is_ge(d,8),3,2),Bool.pick(U32,U32.is_eq(amt,1),3,4))))),lbls})
    case 1n+p P1St{Con{inst,t},_,off,lbls}:
      eba(p,do_lut,lcnt,P1St{t,0n,U32.add(off,eal(inst)),lbls})
type TextAcc is Data:
  TextAcc{buf: ByteBuf,rels: List<&2,ElfReloc>}
def ebb(r: List<&2,U32>,a: U32,b: U32) -> List<&2,U32>: Con{U32.and(b,255),Con{U32.and(a,255),r}}
def ebc(r: List<&2,U32>,a: U32,b: U32,c: U32) -> List<&2,U32>:
  Con{U32.and(c,255),Con{U32.and(b,255),Con{U32.and(a,255),r}}}
def ebd(r: List<&2,U32>,a: U32,b: U32,c: U32,d: U32) -> List<&2,U32>:
  Con{U32.and(d,255),Con{U32.and(c,255),Con{U32.and(b,255),Con{U32.and(a,255),r}}}}
def ebe(r: List<&2,U32>,+v: U32) -> List<&2,U32>:
  Con{U32.and(U32.shrn(v,24n),255),
    Con{U32.and(U32.shrn(v,16n),255),Con{U32.and(U32.shrn(v,8n),255),Con{U32.and(v,255),r}}}}
def ebf(cond: Bool,b: U32,r: List<&2,U32>) -> List<&2,U32>:
  match cond:
    case True{}: Con{b,r}
    case False{}: r
def ebg(md: U32,disp: U32,r: List<&2,U32>) -> List<&2,U32>:
  match md:
    case 0: r
    case 1: Con{U32.and(disp,255),r}
    case _: ebe(r,disp)
def ebh(reg: U32,+base: U32,+disp: U32,r: List<&2,U32>) -> List<&2,U32>:
  +md = Bool.pick(U32,Bool.and(U32.is_zero(disp),U32.is_ne(U32.and(base,7),5)),0,Bool.pick(U32,eaf(disp),1,2))
  ebg(md,disp,ebf(U32.is_eq(U32.and(base,7),4),36,Con{eab(md,reg,base),r}))
def ebi(+w: U32,opc: U32,+reg: U32,+base: U32,disp: U32,r: List<&2,U32>) -> List<&2,U32>:
  ebh(reg,base,disp,Con{U32.and(opc,255),ebf(Bool.or(U32.is_ne(w,0),eac(reg,base)),eaa(w,reg,0,base),r)})
def ebj(+w: U32,opc: U32,+reg: U32,+base: U32,+disp: U32,off: U32,r: List<&2,U32>) -> ByteBuf:
  ByteBuf{U32.add(off,U32.add(U32.add(2,Bool.to_u32(Bool.or(U32.is_ne(w,0),eac(reg,base)))),eah(base,disp))),
    ebi(w,opc,reg,base,disp,r)}
def ebj_k(+is_rmw: Bool,+i8: Bool,+imm: U32,b: ByteBuf) -> ByteBuf:
  ByteBuf{+o1,+r1} = b
  Bool.pick(ByteBuf,is_rmw,Bool.pick(ByteBuf,i8,ByteBuf{U32.add(o1,1),Con{U32.and(imm,255),r1}},
    ByteBuf{U32.add(o1,4),ebe(r1,imm)}),ByteBuf{o1,r1})
def ebk(mp: U32,pp: U32,vv: U32,+reg: U32,+rm: U32,r: List<&2,U32>) -> List<&2,U32>:
  ebc(r,196,U32.or(U32.or(64,mp),U32.or(U32.shln(U32.xor(U32.and(U32.shrn(reg,3n),1),1),7n),
      U32.shln(U32.xor(U32.and(U32.shrn(rm,3n),1),1),5n))),U32.or(U32.or(4,pp),U32.shln(U32.and(U32.sub(15,vv),15),3n)))
def ebl(mp: U32,pp: U32,opc: U32,+reg: U32,+base: U32,disp: U32,r: List<&2,U32>) -> List<&2,U32>:
  ebh(reg,base,disp,Con{U32.and(opc,255),ebk(mp,pp,0,reg,base,r)})
def ebn(+pfx: U32,opc: U32,+reg: U32,+base: U32,disp: U32,r: List<&2,U32>) -> List<&2,U32>:
  ebh(reg,base,disp,ebb(ebf(eac(reg,base),eaa(0,reg,0,base),ebf(U32.is_ne(pfx,0),pfx,r)),15,opc))
def ebo(+op: U32) -> U32:
  +o = Bool.pick(U32,Bool.and(U32.is_ge(op,8),U32.is_le(op,12)),U32.sub(op,8),op)
  Bool.pick(U32,U32.is_eq(o,0),88,
    Bool.pick(U32,U32.is_eq(o,1),92,Bool.pick(U32,U32.is_eq(o,2),89,Bool.pick(U32,U32.is_eq(o,3),94,
    Bool.pick(U32,U32.is_eq(o,4),81,Bool.pick(U32,U32.is_eq(o,5),46,
        Bool.pick(U32,U32.is_eq(o,6),87,Bool.pick(U32,U32.is_eq(o,13),198,40))))))))
def ebp(+op: U32,+dst: U32,+src: U32,+r: List<&2,U32>) -> List<&2,U32>:
  opt_if(List<&2,U32>,U32.is_ge(op,256),
    _=>(+bo = U32.and(op,15); +is_bl = U32.is_eq(bo,12); +is_cm = Bool.or(U32.is_eq(bo,8),U32.is_eq(bo,9));
      +is_sh = U32.is_eq(bo,13); +opc = Bool.pick(U32,is_bl,74,Bool.pick(U32,is_cm,194,Bool.pick(U32,U32.is_eq(bo,5),95,
          Bool.pick(U32,U32.is_eq(bo,10),20,Bool.pick(U32,U32.is_eq(bo,11),21,ebo(bo))))));
      ebf(Bool.or(is_bl,Bool.or(is_cm,is_sh)),
        Bool.pick(U32,is_bl,16,Bool.pick(U32,is_sh,136,Bool.pick(U32,U32.is_eq(bo,8),1,2))),
        ebb(ebk(Bool.pick(U32,is_bl,3,1),Bool.pick(U32,is_bl,1,0),U32.and(U32.shrn(op,4n),15),
          dst,src,r),opc,eab(3,dst,src)))),_=>Bool.pick(List<&2,U32>,U32.is_eq(op,14),ebc(r,197,248,119),
      ebf(U32.is_eq(op,13),0,ebc(ebf(eac(dst,src),eaa(0,dst,0,src),ebf(U32.is_lt(op,5),243,r)),15,
          ebo(op),eab(3,dst,src)))))
def ebq(is_one: Bool,sub: U32,dst: U32,amt: U32,r: List<&2,U32>) -> List<&2,U32>:
  match is_one:
    case True{}: ebb(r,209,eab(3,sub,dst))
    case False{}: ebc(r,193,eab(3,sub,dst),amt)
def ebr(by_cl: Bool,sub: U32,+dst: U32,+amt: U32,r: List<&2,U32>) -> List<&2,U32>:
  match by_cl:
    case True{}: ebc(r,eaa(1,0,0,dst),211,eab(3,sub,dst))
    case False{}: ebq(U32.is_eq(amt,1),sub,dst,amt,Con{eaa(1,0,0,dst),r})
def ebs(is_i8: Bool,sub: U32,dst: U32,imm: U32,r: List<&2,U32>) -> List<&2,U32>:
  match is_i8:
    case True{}: ebc(r,131,eab(3,sub,dst),imm)
    case False{}: ebe(ebb(r,129,eab(3,sub,dst)),imm)
def ebt(is_sib: Bool,+k: U32,+base: U32,+val: U32,ok_shl: Bool,ok_mov: Bool,+d: U32,+amt: U32,b: ByteBuf) -> ByteBuf:
  match is_sib ok_shl ok_mov b:
    case True{} _ _ ByteBuf{+off,+rev}:
      Bool.pick(ByteBuf,U32.is_ge(k,6),ByteBuf{U32.add(off,U32.add(5,U32.add(
        Bool.to_u32(Bool.or(U32.is_ge(val,8),Bool.or(U32.is_ge(d,8),U32.is_ge(base,8)))),
        Bool.to_u32(U32.is_eq(U32.and(base,7),5))))),
          (pfx = Bool.pick(U32,U32.is_eq(k,6),243,102); opc_1 = Bool.pick(U32,U32.is_eq(k,6),16,
            214); +md_1 = Bool.pick(U32,U32.is_eq(U32.and(base,7),5),1,0); +sib = U32.or(192,
              U32.or(U32.shln(U32.and(d,7),3n),U32.and(base,7))); +rx = Bool.or(U32.is_ge(val,8),
              Bool.or(U32.is_ge(d,8),U32.is_ge(base,8))); ebg(md_1,0,
                ebd(ebf(rx,eaa(0,val,d,base),Con{pfx,rev}),15,opc_1,eab(md_1,val,4),sib)))},
        ByteBuf{U32.add(off,Bool.pick(U32,U32.is_eq(U32.and(base,7),5),5,4)),
          (opc = Bool.pick(U32,Bool.or(U32.is_eq(k,1),U32.is_eq(k,5)),139,
            Bool.pick(U32,U32.is_eq(k,4),137,141)); +dst = Bool.pick(U32,U32.is_eq(k,3),base,
            Bool.pick(U32,Bool.or(U32.is_eq(k,4),U32.is_eq(k,5)),val,d)); +md = Bool.pick(U32,
              U32.is_eq(U32.and(base,7),5),1,0); ebg(md,0,ebd(rev,eaa(1,dst,d,base),opc,eab(md,dst,4),
                U32.or(192,U32.or(U32.shln(U32.and(d,7),3n),U32.and(base,7))))))})
    case False{} True{} _ ByteBuf{off,rev}:
      ByteBuf{U32.add(off,eai(d,amt)),ebq(U32.is_eq(amt,1),4,d,amt,ebf(U32.is_ge(d,8),eaa(0,0,0,d),rev))}
    case False{} False{} True{} ByteBuf{off,rev}:
      ByteBuf{U32.add(off,Bool.pick(U32,U32.is_ge(d,8),3,2)),ebb(ebf(U32.is_ge(d,8),eaa(0,d,0,d),rev),137,eab(3,d,d))}
    case False{} False{} False{} ByteBuf{off,rev}:
      ByteBuf{U32.add(off,Bool.pick(U32,U32.is_eq(amt,1),3,4)),ebr(False{},4,d,amt,rev)}
def ebu(inst: X64Inst,+rev: List<&2,U32>) -> List<&2,U32>:
  match inst:
    case XMovRR{+dst,+src}: ebc(rev,eaa(1,src,0,dst),137,eab(3,src,dst))
    case XMovRI32{+dst,imm}:
      ebe(Con{U32.and(U32.add(184,U32.and(dst,7)),255),ebf(U32.is_ge(dst,8),eaa(0,0,0,dst),rev)},imm)
    case XMovRI64{+dst,lo,hi}: ebe(ebe(ebb(rev,eaa(1,0,0,dst),U32.add(184,U32.and(dst,7))),lo),hi)
    case XStore{base,disp,src}: ebi(1,137,src,base,disp,rev)
    case XShift{10,+dst,+amt,False{}}:
      ebq(U32.is_eq(amt,1),7,dst,amt,ebf(U32.is_ge(dst,8),eaa(0,0,0,dst),rev))
    case XShift{11,+dst,+amt,False{}}:
      ebq(U32.is_eq(amt,1),0,dst,amt,ebf(U32.is_ge(dst,8),eaa(0,0,0,dst),rev))
    case XShift{op,dst,amt,by_cl}: ebr(by_cl,Bool.pick(U32,U32.is_eq(op,8),4,5),dst,amt,rev)
    case XDiv{+src,is_signed}: ebc(rev,eaa(1,0,0,src),247,eab(3,Bool.pick(U32,is_signed,7,6),src))
    case XCmpRR{+lhs,+rhs}: ebc(rev,eaa(1,rhs,0,lhs),57,eab(3,rhs,lhs))
    case XCmpRI{+lhs,+imm}: ebs(eaf(imm),7,lhs,imm,Con{eaa(1,0,0,lhs),rev})
    case XTestRR{+lhs,+rhs}: ebc(rev,eaa(1,rhs,0,lhs),133,eab(3,rhs,lhs))
    case XSetcc{cc,+dst}:
      ebc(ebf(U32.is_ge(dst,4),eaa(0,0,0,dst),rev),15,U32.add(144,U32.and(cc,15)),eab(3,0,dst))
    case XCmov{cc,+dst,+src}: ebd(rev,eaa(1,dst,0,src),15,U32.add(64,U32.and(cc,15)),eab(3,dst,src))
    case XPush{+reg}: Con{U32.and(U32.add(80,U32.and(reg,7)),255),ebf(U32.is_ge(reg,8),eaa(0,0,0,reg),rev)}
    case XPop{+reg}: Con{U32.and(U32.add(88,U32.and(reg,7)),255),ebf(U32.is_ge(reg,8),eaa(0,0,0,reg),rev)}
    case XSubRsp{+imm}: ebs(eaf(imm),5,4,imm,Con{eaa(1,0,0,4),rev})
    case XAddRsp{+imm}: ebs(eaf(imm),0,4,imm,Con{eaa(1,0,0,4),rev})
    case XCallReg{+reg}: ebb(ebf(U32.is_ge(reg,8),eaa(0,0,0,reg),rev),255,eab(3,2,reg))
    case XRet{}: Con{195,rev}
    case XXmmRR{op,dst,src}: ebp(op,dst,src,rev)
    case XXmmLoad{+dst,+base,+disp}:
      Bool.pick(List<&2,U32>,U32.is_ge(dst,32),
        ebl(Bool.pick(U32,U32.is_ge(dst,48),2,1),Bool.pick(U32,U32.is_ge(dst,48),1,0),
          Bool.pick(U32,U32.is_ge(dst,48),24,16),U32.and(dst,15),base,disp,rev),
        ebn(Bool.pick(U32,U32.is_ge(dst,16),0,243),16,U32.and(dst,15),base,disp,rev))
    case XXmmStore{+base,+disp,+src}:
      Bool.pick(List<&2,U32>,U32.is_ge(src,48),ebl(1,0,17,U32.and(src,15),base,disp,rev),
        ebn(Bool.pick(U32,U32.is_ge(src,32),243,Bool.pick(U32,U32.is_ge(src,16),0,102)),
          Bool.pick(U32,U32.is_ge(src,16),17,214),U32.and(src,15),base,disp,rev))
    case XCvt{op,dst,src}: (+op_1 = op; +dst_1 = dst; +src_1 = src; +is_m = U32.is_ge(op_1,2); +reg_1 = Bool.pick(U32,
        U32.is_eq(op_1,3),src_1,dst_1); +rm = Bool.pick(U32,U32.is_eq(op_1,3),dst_1,
          src_1); ebc(ebf(Bool.or(Bool.not(is_m),eac(reg_1,rm)),eaa(Bool.pick(U32,is_m,0,1),reg_1,0,rm),
            Con{Bool.pick(U32,is_m,102,243),rev}),15,Bool.pick(U32,U32.is_eq(op_1,0),42,
                Bool.pick(U32,U32.is_eq(op_1,1),44,Bool.pick(U32,U32.is_eq(op_1,2),110,126))),eab(3,reg_1,rm)))
    case XExtReloc{3,_,_}: ebc(rev,139,4,136)
    case XExtReloc{4,_,c}: (+code = c; +base_1 = U32.and(code,15); +idx = U32.and(U32.shrn(code,4n),
        15); +dst_2 = U32.and(U32.shrn(code,8n),
        15); +op_2 = U32.and(U32.shrn(code,12n),15); +md = Bool.pick(U32,U32.is_eq(U32.and(base_1,7),5),1,
          0); +sib = U32.or(128,
          U32.or(U32.shln(U32.and(idx,7),3n),U32.and(base_1,7))); +rx = Bool.or(U32.is_ge(dst_2,8),
            Bool.or(U32.is_ge(idx,8),U32.is_ge(base_1,8))); ebg(md,0,ebc(ebf(rx,eaa(0,dst_2,idx,base_1),rev),
                Bool.pick(U32,U32.is_zero(op_2),139,Bool.pick(U32,U32.is_eq(op_2,1),3,
                    Bool.pick(U32,U32.is_eq(op_2,2),43,
                      Bool.pick(U32,U32.is_eq(op_2,3),35,Bool.pick(U32,U32.is_eq(op_2,4),11,51))))),
                      eab(md,dst_2,4),sib)))
    case _: rev
def ebv(+inst: X64Inst,off: U32,rev: List<&2,U32>) -> ByteBuf:
  ByteBuf{U32.add(off,eal(inst)),ebu(inst,rev)}
type EmitSt is Data:
  EmitSt{xs: List<&2,X64Inst>,skip: Nat,buf: ByteBuf,rels: List<&2,ElfReloc>,luts: ByteBuf}
def ebw(lh: LutHit,+lbls: RaVec<U32>,miss_sk: Nat,miss_b: ByteBuf,t: List<&2,X64Inst>,b: ByteBuf,
  rels: List<&2,ElfReloc>,+luts: ByteBuf) -> EmitSt:
  match lh b:
    case LutHit{True{},+is_xmm,+idx,+dst,+copy,+gtmp,join,def_lbl,+n,vals,rest} ByteBuf{+off,rev}:
      +base = Bool.pick(U32,is_xmm,gtmp,dst)
      +i8 = eaf(n)
      +o2 = U32.add(off,Bool.pick(U32,i8,10,13))
      +o_end = U32.add(off,ea7(is_xmm,idx,dst,copy,gtmp,n))
      +r3 = ebe(ebc(ebe(ebb(ebs(i8,7,idx,n,Con{eaa(1,0,0,idx),rev}),15,131),
        U32.sub(ra_vec_get(U32,9n,0,eam(def_lbl),lbls),o2)),eaa(1,base,0,0),141,eab(0,base,5)),0)
      +md = Bool.pick(U32,U32.is_eq(U32.and(base,7),5),1,0)
      +sib = U32.or(128,U32.or(U32.shln(U32.and(idx,7),3n),U32.and(base,7)))
      +rx = Bool.or(U32.is_ge(dst,8),Bool.or(U32.is_ge(idx,8),U32.is_ge(base,8)))
      +r4 = ebg(md,0,Bool.pick(List<&2,U32>,is_xmm,ebd(ebf(rx,eaa(0,dst,idx,base),Con{243,r3}),15,16,eab(md,dst,4),sib),
        ebc(ebf(rx,eaa(0,dst,idx,base),r3),139,eab(md,dst,4),sib)))
      r5 = Bool.pick(List<&2,U32>,U32.is_eq(copy,dst),r4,Bool.pick(List<&2,U32>,is_xmm,ebp(7,copy,dst,r4),
          ebc(r4,eaa(1,dst,0,copy),137,eab(3,dst,copy))))
      EmitSt{rest,0n,ByteBuf{o_end,ebe(Con{233,r5},U32.sub(ra_vec_get(U32,9n,0,eam(join),lbls),o_end))},
        Con{ElfReloc{U32.add(o2,3),".rodata",2,U32.sub(bb_len(luts),4)},rels},
        opt_foldl0(~U32,~ByteBuf,~(x=>a=>bb_emit_u32(a,x)),vals,luts)}
    case LutHit{False{},_,_,_,_,_,_,_,_,_,_} _: EmitSt{t,miss_sk,miss_b,rels,luts}
def ebx(rem: Nat,+base_off: U32,+lbls: RaVec<U32>,xs: List<&2,X64Inst>,luts: ByteBuf) -> List<&2,X64Inst> & ByteBuf:
  match rem xs:
    case 0n _: (xs,luts)
    case 1n+p Con{XJcc{_,tgt},t}:
      ebx(p,base_off,lbls,t,bb_emit_u32(luts,U32.sub(ra_vec_get(U32,9n,0,eam(tgt),lbls),base_off)))
    case _ _: (xs,luts)
def eb_jt(+c: U32,+t: List<&2,X64Inst>,+off: U32,rev: List<&2,U32>,lbls: RaVec<U32>,rels: List<&2,ElfReloc>,
  +luts: ByteBuf) -> EmitSt:
  +idx = U32.and(c,255)
  +span = U32.shrn(c,8n)
  r1 = ebe(ebc(rev,72,141,13),0)
  r2 = ebd(r1,eaa(1,0,idx,1),99,4,U32.or(129,U32.shln(U32.and(idx,7),3n)))
  r3 = ebe(ebc(r2,72,141,13),0)
  r4 = ebb(ebc(r3,72,1,200),255,224)
  ra_un_pair(List<&2,X64Inst>,ByteBuf,EmitSt,ebx(U32.to_nat(span),U32.add(off,18),lbls,t,luts),
    rest=>luts1=>EmitSt{rest,0n,ByteBuf{U32.add(off,23),r4},
      Con{ElfReloc{U32.add(off,3),".rodata",2,U32.sub(bb_len(luts),4)},rels},luts1})
def eb_ld(+d: U32,+base: U32,+disp: U32,+t: List<&2,X64Inst>,off: U32,rev: List<&2,U32>,rels: List<&2,ElfReloc>,
  luts: ByteBuf) -> EmitSt:
  +lc = eaw(d,base,disp,t)
  +k = U32.and(lc,15)
  +opc = U32.and(U32.shrn(lc,4n),255)
  +rg = U32.shrn(lc,12n)
  +imm = eau(t)
  +i8 = eaf(imm)
  +is_rmw = U32.is_ge(k,3)
  b2 = ebj_k(is_rmw,i8,imm,ebj(Bool.to_u32(Bool.or(U32.is_zero(k),Bool.or(U32.is_eq(k,1),U32.is_eq(k,3)))),
    Bool.pick(U32,is_rmw,Bool.pick(U32,i8,131,129),Bool.pick(U32,U32.is_zero(k),139,opc)),
    Bool.pick(U32,is_rmw,opc,Bool.pick(U32,U32.is_zero(k),d,rg)),base,disp,off,rev))
  EmitSt{t,Bool.pick(Nat,U32.is_eq(k,2),3n,Bool.pick(Nat,U32.is_eq(k,3),2n,U32.to_nat(k))),b2,rels,luts}
def eb_mv(+d: U32,+s: U32,+t: List<&2,X64Inst>,+off: U32,+rev: List<&2,U32>,rels: List<&2,ElfReloc>,
  luts: ByteBuf) -> EmitSt:
  +mc = eaz(d,s,t)
  +k = U32.and(mc,15)
  b2 = Bool.pick(ByteBuf,U32.is_zero(k),ByteBuf{U32.add(off,3),ebc(rev,eaa(1,s,0,d),137,eab(3,s,d))},
    Bool.pick(ByteBuf,U32.is_le(k,2),(+w = Bool.to_u32(U32.is_eq(k,1)); +idx = U32.shrn(mc,4n);
        +md = Bool.pick(U32,U32.is_eq(U32.and(s,7),5),1,0); +sib = U32.or(U32.shln(U32.and(idx,7),3n),U32.and(s,7));
        +rx = Bool.or(U32.is_ne(w,0),Bool.or(U32.is_ge(d,8),Bool.or(U32.is_ge(idx,8),U32.is_ge(s,8))));
        ByteBuf{U32.add(off,eak(w,d,s,idx)),ebg(md,0,ebc(ebf(rx,eaa(w,d,idx,s),rev),141,eab(md,d,4),sib))}),
      ebj(Bool.to_u32(U32.is_eq(k,3)),141,d,s,ea0(t),off,rev)))
  EmitSt{t,Bool.pick(Nat,U32.is_zero(k),0n,Bool.pick(Nat,Bool.or(U32.is_eq(k,2),U32.is_eq(k,4)),3n,1n)),b2,rels,luts}
def eby(fuel: Nat,+do_lut: Bool,+lcnt: RaVec<U32>,+lbls: RaVec<U32>,st: EmitSt) -> ByteBuf & (List<&2,
  ElfReloc> & ByteBuf):
  match fuel st:
    case 0n EmitSt{_,_,b,rels,luts}: (b,(rels,luts))
    case _ EmitSt{Nil{},_,b,rels,luts}: (b,(rels,luts))
    case 1n+p EmitSt{Con{_,t},1n+sk,b,rels,luts}:
      eby(p,do_lut,lcnt,lbls,EmitSt{t,sk,b,rels,luts})
    case 1n+p EmitSt{Con{XExtReloc{1,_,v},t},_,b,rels,luts}:
      eby(p,do_lut,lcnt,lbls,EmitSt{t,0n,b,rels,bb_emit_u32(luts,v)})
    case 1n+p EmitSt{Con{XExtReloc{2,_,+reg},t},_,ByteBuf{+off,rev},rels,+luts}:
      eby(p,do_lut,lcnt,lbls,EmitSt{t,0n,ByteBuf{U32.add(off,7),ebe(ebc(rev,eaa(1,reg,0,0),141,eab(0,reg,5)),0)},
        Con{ElfReloc{U32.add(off,3),".rodata",2,U32.sub(bb_len(luts),4)},rels},luts})
    case 1n+p EmitSt{Con{XExtReloc{5,_,c},t},_,ByteBuf{off,rev},rels,luts}:
      eby(p,do_lut,lcnt,lbls,eb_jt(c,t,off,rev,lbls,rels,luts))
    case 1n+p EmitSt{Con{XTestRR{+a,+b0},Con{XJcc{5,+nlbl},+body}},_,ByteBuf{+off,+rev},+rels,+luts}:
      eby(p,do_lut,lcnt,lbls,opt_if(EmitSt,do_lut,_=>ebw(ea6(U32.is_eq(a,b0),lcnt,a,nlbl,body),lbls,0n,
            ebv(XTestRR{a,b0},off,rev),Con{XJcc{5,nlbl},body},ByteBuf{off,rev},rels,luts),
          _=>EmitSt{Con{XJcc{5,nlbl},body},0n,ebv(XTestRR{a,b0},off,rev),rels,luts}))
    case 1n+p EmitSt{Con{XCmpRI{+a,0},Con{XJcc{5,+nlbl},+body}},_,ByteBuf{+off,+rev},+rels,+luts}:
      eby(p,do_lut,lcnt,lbls,opt_if(EmitSt,do_lut,_=>ebw(ea6(True{},lcnt,a,nlbl,body),lbls,0n,
            ebv(XCmpRI{a,0},off,rev),Con{XJcc{5,nlbl},body},ByteBuf{off,rev},rels,luts),
          _=>EmitSt{Con{XJcc{5,nlbl},body},0n,ebv(XCmpRI{a,0},off,rev),rels,luts}))
    case 1n+p EmitSt{Con{XLoad{d,base,disp},t},_,ByteBuf{off,rev},rels,luts}:
      eby(p,do_lut,lcnt,lbls,eb_ld(d,base,disp,t,off,rev,rels,luts))
    case 1n+p EmitSt{Con{XAluRR{+op,+d,+s},+t},_,ByteBuf{+off,+rev},rels,luts}:
      +ok = eaq(t,d)
      +is_z = Bool.and(U32.is_eq(op,7),U32.is_eq(d,s))
      b2 = Bool.pick(ByteBuf,ok,ByteBuf{U32.add(off,
          Bool.pick(U32,Bool.pick(Bool,Bool.and(U32.is_eq(op,7),U32.is_eq(d,s)),U32.is_ge(d,8),eac(d,s)),3,2)),
          ebb(ebf(eac(d,s),eaa(0,s,0,d),rev),ead(op),eab(3,s,d))},
        ByteBuf{U32.add(off,Bool.pick(U32,Bool.and(is_z,U32.is_lt(d,8)),2,3)),Bool.pick(List<&2,U32>,is_z,
            ebb(ebf(U32.is_ge(d,8),eaa(0,d,0,d),rev),49,eab(3,d,d)),ebc(rev,eaa(1,s,0,d),ead(op),eab(3,s,d)))})
      eby(p,do_lut,lcnt,lbls,EmitSt{t,Bool.pick(Nat,ok,2n,0n),b2,rels,luts})
    case 1n+p EmitSt{Con{XAluRI{+op,+d,+imm},+t},_,ByteBuf{off,rev},+rels,+luts}:
      +ok = eaq(t,d)
      +rx = Bool.or(Bool.not(ok),U32.is_ge(d,8))
      +b1: ByteBuf = ByteBuf{U32.add(off,U32.add(Bool.to_u32(rx),Bool.pick(U32,eaf(imm),3,6))),
        ebs(eaf(imm),eae(op),d,imm,ebf(rx,eaa(Bool.pick(U32,ok,0,1),0,0,d),rev))}
      eby(p,do_lut,lcnt,lbls,low_if(EmitSt,do_lut,
          _=>ebw(ea8(True{},op,d,ok,lcnt,t),lbls,Bool.pick(Nat,ok,2n,0n),b1,t,b1,rels,luts),
          _=>EmitSt{t,Bool.pick(Nat,ok,2n,0n),b1,rels,luts}))
    case 1n+p EmitSt{Con{XMul{+d,+s},+t},_,ByteBuf{+off,+rev},rels,luts}:
      +ok = eaq(t,d)
      +md = Bool.pick(U32,U32.is_eq(U32.and(d,7),5),1,0)
      +rx1 = Bool.or(Bool.not(ok),U32.is_ge(d,8))
      +rx2 = Bool.or(Bool.not(ok),eac(d,s))
      b2 = Bool.pick(ByteBuf,U32.is_ge(s,17),ByteBuf{U32.add(off,U32.add(3,U32.add(Bool.to_u32(rx1),md))),ebg(md,0,
          ebc(ebf(rx1,eaa(Bool.pick(U32,ok,0,1),d,d,d),rev),141,eab(md,d,4),
          U32.or(U32.shln(U32.sub(s,16),6n),U32.or(U32.shln(U32.and(d,7),3n),U32.and(d,7)))))},
        ByteBuf{U32.add(off,Bool.pick(U32,rx2,4,3)),
          ebc(ebf(rx2,eaa(Bool.pick(U32,ok,0,1),d,0,s),rev),15,175,eab(3,d,s))})
      eby(p,do_lut,lcnt,lbls,EmitSt{t,Bool.pick(Nat,ok,2n,0n),b2,rels,luts})
    case 1n+p EmitSt{Con{XMovRR{d,s},t},_,ByteBuf{off,rev},rels,luts}:
      eby(p,do_lut,lcnt,lbls,eb_mv(d,s,t,off,rev,rels,luts))
    case 1n+p EmitSt{Con{XShift{8,+d,+amt,False{}},+t},_,b,rels,luts}:
      +sc = eap(Bool.and(U32.is_eq(amt,3),U32.is_ne(d,4)),d,t)
      +k = U32.and(U32.shrn(sc,4n),7)
      +ok_shl = Bool.and(U32.is_zero(sc),Bool.and(U32.is_lt(amt,32),eaq(t,d)))
      +ok_mov = Bool.and(U32.is_eq(amt,32),ear(t,d))
      eby(p,do_lut,lcnt,lbls,EmitSt{t,eax(sc,k,ok_shl,ok_mov),
          ebt(U32.is_ne(k,0),k,U32.and(sc,15),U32.shrn(sc,8n),ok_shl,ok_mov,d,amt,b),rels,luts})
    case 1n+p EmitSt{Con{XLeaRip{+dst,sym},t},_,ByteBuf{+off,rev},rels,luts}:
      eby(p,do_lut,lcnt,lbls,EmitSt{t,0n,ByteBuf{U32.add(off,7),ebe(ebc(rev,eaa(1,dst,0,0),141,eab(0,dst,5)),0)},
        Con{ElfReloc{U32.add(off,3),sym,2,U32.sub(0,4)},rels},luts})
    case 1n+p EmitSt{Con{XJmp{target},t},_,ByteBuf{off,rev},rels,luts}:
      +n_off = U32.add(off,5)
      eby(p,do_lut,lcnt,lbls,EmitSt{t,0n,
        ByteBuf{n_off,ebe(Con{233,rev},U32.sub(ra_vec_get(U32,9n,0,eam(target),lbls),n_off))},rels,luts})
    case 1n+p EmitSt{Con{XJcc{cc,target},t},_,ByteBuf{off,rev},rels,luts}:
      +n_off = U32.add(off,6)
      eby(p,do_lut,lcnt,lbls,EmitSt{t,0n,ByteBuf{n_off,ebe(ebb(rev,15,U32.add(128,U32.and(cc,15))),
        U32.sub(ra_vec_get(U32,9n,0,eam(target),lbls),n_off))},rels,luts})
    case 1n+p EmitSt{Con{XCallSym{sym},t},_,ByteBuf{+off,rev},rels,luts}:
      eby(p,do_lut,lcnt,lbls,EmitSt{t,0n,ByteBuf{U32.add(off,5),ebe(Con{232,rev},0)},
        Con{ElfReloc{U32.add(off,1),sym,4,U32.sub(0,4)},rels},luts})
    case 1n+p EmitSt{Con{XJmpSym{sym},t},_,ByteBuf{+off,rev},rels,luts}:
      eby(p,do_lut,lcnt,lbls,EmitSt{t,0n,ByteBuf{U32.add(off,5),ebe(Con{233,rev},0)},
        Con{ElfReloc{U32.add(off,1),sym,4,U32.sub(0,4)},rels},luts})
    case 1n+p EmitSt{Con{inst,t},_,ByteBuf{off,rev},rels,luts}:
      eby(p,do_lut,lcnt,lbls,EmitSt{t,0n,ebv(inst,off,rev),rels,luts})
type PBytes is Data:
  PBNil{}
  PB16{w0: U32,w1: U32,w2: U32,w3: U32,next: PBytes}
type PChunk is Data:
  PChunk{pad: U32,blks: PBytes,tail: List<&2,U32>}
type ElfSec is Data:
  ElfSec{buf: ByteBuf,pad: U32}
type ElfOut is Data:
  ElfOut{ehdr: ByteBuf,text_chunks: List<&2,PChunk>,text_pad: U32,secs: List<&2,ElfSec>}
def ebz(b0: U32,b1: U32,b2: U32,b3: U32) -> U32:
  U32.or(b0,U32.or(U32.shln(b1,8n),U32.or(U32.shln(b2,16n),U32.shln(b3,24n))))
def eb0(xs: List<&2,U32>,acc: PBytes) -> PBytes:
  match xs:
    case Con{b15,Con{b14,Con{b13,Con{b12,Con{b11,
      Con{b10,Con{b9,Con{b8,Con{b7,Con{b6,Con{b5,Con{b4,Con{b3,Con{b2,Con{b1,Con{b0,t}}}}}}}}}}}}}}}}:
      eb0(t,PB16{ebz(b0,b1,b2,b3),ebz(b4,b5,b6,b7),ebz(b8,b9,b10,b11),ebz(b12,b13,b14,b15),acc})
    case _: acc
def eb2(n: Nat,xs: List<&2,U32>,acc: List<&2,U32>) -> List<&2,U32> & List<&2,U32>:
  match n xs:
    case 0n _: (acc,xs)
    case _ Nil{}: (acc,Nil{})
    case 1n+p Con{h,t}: eb2(p,t,Con{h,acc})
def elf_prepend_zeros(n: Nat,tail: List<&2,U32>) -> List<&2,U32>:
  match n:
    case 0n: tail
    case 1n+p: elf_prepend_zeros(p,Con{0,tail})
def eb3(xs: PBytes,acc: PBytes) -> PBytes:
  match xs:
    case PBNil{}: acc
    case PB16{w0,w1,w2,w3,t}: eb3(t,PB16{w0,w1,w2,w3,acc})
def eb4(+w: U32,tl: List<&2,U32>) -> List<&2,U32>:
  Con{U32.and(w,255),
    Con{U32.and(U32.shrn(w,8n),255),Con{U32.and(U32.shrn(w,16n),255),Con{U32.and(U32.shrn(w,24n),255),tl}}}}
def eb5(xs: PBytes,acc: List<&2,U32>) -> List<&2,U32>:
  match xs:
    case PBNil{}: acc
    case PB16{w0,w1,w2,w3,t}: eb5(t,eb4(w0,eb4(w1,eb4(w2,eb4(w3,acc)))))
def elf_unpack_chunk(c: PChunk) -> List<&2,U32>:
  PChunk{pad,blks,tail} = c
  elf_prepend_zeros(U32.to_nat(pad),eb5(eb3(blks,PBNil{}),tail))
type ElfSym is Data:
  ElfSym{name: String,info: U32,shndx: U32,value: U32,size: U32}
type TextRes is Data:
  TextRes{off: U32,chunks: List<&2,PChunk>,rels: List<&2,ElfReloc>,lsyms: List<&2,ElfSym>,gsyms: List<&2,
    ElfSym>,luts: ByteBuf}
def eb6(+b: ByteBuf,+align: U32) -> ByteBuf:
  +rem = U32.mod(bb_len(b),align)
  bb_emit_zeros(b,Bool.pick(U32,U32.is_zero(rem),0,U32.sub(align,rem)))
def eb7(+n: U32) -> U32: (+rem = U32.and(n,15); Bool.pick(U32,U32.is_zero(rem),0,U32.sub(16,rem)))
def eb8(+name: String,+is_glob: Bool,+pad: U32,+start: U32,chunks: List<&2,PChunk>,+ls: List<&2,
  ElfSym>,+gs: List<&2,ElfSym>,ea: ByteBuf & (List<&2,ElfReloc> & ByteBuf)) -> TextRes:
  (ByteBuf{+end_off,fn_rev},(rels2,luts2)) = ea
  +fn_len = U32.sub(end_off,start)
  ra_un_pair(List<&2,U32>,List<&2,U32>,TextRes,eb2(U32.to_nat(U32.and(fn_len,15)),fn_rev,Nil{}),
    tail=>rest=>TextRes{end_off,Con{PChunk{pad,eb0(rest,PBNil{}),tail},chunks},rels2,
      Bool.pick(List<&2,ElfSym>,is_glob,ls,Con{ElfSym{name,2,1,start,fn_len},ls}),
      Bool.pick(List<&2,ElfSym>,is_glob,Con{ElfSym{name,18,1,start,fn_len},gs},gs),luts2})
def eb9(fuel: Nat,+is_st: Bool,+r: U32,+disp: U32,xs: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> List<&2,X64Inst>:
  match fuel xs:
    case 0n _: b5k_list_rev_go(X64Inst,acc,xs)
    case _ Nil{}: b5k_list_rev_go(X64Inst,acc,Nil{})
    case 1n+p Con{XStore{+b2,+d2,+r2},+t}:
      +is5 = U32.is_eq(b2,5)
      Bool.pick(List<&2,X64Inst>,Bool.and(is5,Bool.and(Bool.not(is_st),Bool.and(U32.is_eq(d2,disp),U32.is_eq(r2,r)))),
        b5k_list_rev_go(X64Inst,acc,t),Bool.pick(List<&2,X64Inst>,Bool.and(is5,U32.is_ne(d2,disp)),
          eb9(p,is_st,r,disp,t,Con{XStore{b2,d2,r2},acc}),b5k_list_rev_go(X64Inst,acc,Con{XStore{b2,d2,r2},t})))
    case 1n+p Con{XLoad{+r2,+b2,+d2},+t}:
      +hit = Bool.and(U32.is_eq(b2,5),U32.is_eq(d2,disp))
      Bool.pick(List<&2,X64Inst>,hit,Bool.pick(List<&2,X64Inst>,U32.is_eq(r2,r),b5k_list_rev_go(X64Inst,acc,t),
          Bool.pick(List<&2,X64Inst>,is_st,b5k_list_rev_go(X64Inst,acc,Con{XMovRR{r2,r},t}),
            b5k_list_rev_go(X64Inst,acc,Con{XLoad{r2,b2,d2},t}))),
        Bool.pick(List<&2,X64Inst>,Bool.and(U32.is_ne(r2,r),U32.is_ne(r2,5)),
          eb9(p,is_st,r,disp,t,Con{XLoad{r2,b2,d2},acc}),b5k_list_rev_go(X64Inst,acc,Con{XLoad{r2,b2,d2},t})))
    case 1n+p Con{+h,+t}:
      Bool.pick(List<&2,X64Inst>,rb9(h,5,disp,r),eb9(p,is_st,r,disp,t,Con{h,acc}),b5k_list_rev_go(X64Inst,acc,Con{h,t}))
def eca(fuel: Nat,+a: U32,+b: U32,xs: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> Bool & List<&2,
  X64Inst>:
  match fuel xs:
    case 0n _: (False{},Nil{})
    case _ Nil{}: (False{},Nil{})
    case 1n+p Con{XXmmRR{+op,+a2,+b2},+t}:
      +hit = Bool.and(Bool.and(U32.is_eq(op,7),Bool.and(U32.is_eq(a2,a),U32.is_eq(b2,b))),rb3(1,10n,0,b,t))
      +h: X64Inst = XXmmRR{op,a2,b2}
      Bool.pick(Bool & List<&2,X64Inst>,hit,(True{},b5k_list_rev_go(X64Inst,acc,t)),Bool.pick(Bool & List<&2,X64Inst>,
          Bool.and(U32.is_zero(rbz(a,h)),U32.is_zero(rbz(b,h))),eca(p,a,b,t,Con{h,acc}),(False{},Nil{})))
    case 1n+p Con{+h,+t}:
      Bool.pick(Bool & List<&2,X64Inst>,Bool.and(U32.is_zero(rbz(a,h)),U32.is_zero(rbz(b,h))),
        eca(p,a,b,t,Con{h,acc}),(False{},Nil{}))
def ecb(+b: U32,t: List<&2,X64Inst>) -> Bool: Bool.and(Bool.and(U32.is_ne(b,4),U32.is_ne(b,5)),rb4(10n,b,t))
type ElfPeepSt is Data:
  ElfPeepSt{xs: List<&2,X64Inst>,acc: List<&2,X64Inst>}
def ecc(+b: U32,+a: U32,t1: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> ElfPeepSt:
  match t1:
    case Con{XMovRR{+c,+b2},+t}:
      Bool.pick(ElfPeepSt,Bool.and(U32.is_eq(b2,b),ecb(b,t)),
        Bool.pick(ElfPeepSt,U32.is_eq(c,a),ElfPeepSt{t,acc},ElfPeepSt{Con{XMovRR{c,a},t},acc}),
        Bool.pick(ElfPeepSt,Bool.and(U32.is_eq(c,b),U32.is_ne(b2,b)),
          ElfPeepSt{Con{XMovRR{c,b2},t},acc},ElfPeepSt{Con{XMovRR{c,b2},t},Con{XMovRR{b,a},acc}}))
    case Con{XStore{+base,+disp,+s2},+t}:
      Bool.pick(ElfPeepSt,Bool.and(Bool.and(U32.is_eq(s2,b),U32.is_ne(b,base)),ecb(b,t)),
        ElfPeepSt{Con{XStore{base,disp,a},t},acc},ElfPeepSt{Con{XStore{base,disp,s2},t},Con{XMovRR{b,a},acc}})
    case Con{XAluRR{+op,+d2,+s2},+t}:
      Bool.pick(ElfPeepSt,Bool.and(Bool.and(U32.is_eq(s2,b),U32.is_ne(d2,b)),ecb(b,t)),
        ElfPeepSt{Con{XAluRR{op,d2,a},t},acc},ElfPeepSt{Con{XAluRR{op,d2,s2},t},Con{XMovRR{b,a},acc}})
    case Con{XCmpRR{+l2,+r2},+t}:
      Bool.pick(ElfPeepSt,Bool.and(Bool.or(U32.is_eq(l2,b),U32.is_eq(r2,b)),ecb(b,t)),
        ElfPeepSt{Con{XCmpRR{Bool.pick(U32,U32.is_eq(l2,b),a,l2),Bool.pick(U32,U32.is_eq(r2,b),a,r2)},t},acc},
        ElfPeepSt{Con{XCmpRR{l2,r2},t},Con{XMovRR{b,a},acc}})
    case _: ElfPeepSt{t1,Con{XMovRR{b,a},acc}}
def ecd(+r: U32,+base: U32,+disp: U32,+t1: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> ElfPeepSt:
  match t1:
    case Con{XMovRR{+c,+b2},+t}:
      Bool.pick(ElfPeepSt,Bool.and(U32.is_eq(b2,r),ecb(r,t)),ElfPeepSt{Con{XLoad{c,base,disp},t},acc},
        ElfPeepSt{Bool.pick(List<&2,X64Inst>,Bool.and(Bool.and(U32.is_eq(base,5),U32.is_ge(disp,2147483648)),
            Bool.and(U32.is_ne(r,4),U32.is_ne(r,5))),
          eb9(16n,False{},r,disp,Con{XMovRR{c,b2},t},Nil{}),Con{XMovRR{c,b2},t}),Con{XLoad{r,base,disp},acc}})
    case _:
      +ok = Bool.and(Bool.and(U32.is_eq(base,5),U32.is_ge(disp,2147483648)),
        Bool.and(Bool.and(U32.is_ne(r,4),U32.is_ne(r,5)),U32.is_zero(eaw(r,5,disp,t1))))
      ElfPeepSt{Bool.pick(List<&2,X64Inst>,ok,eb9(16n,False{},r,disp,t1,Nil{}),t1),Con{XLoad{r,base,disp},acc}}
def ece(+b: U32,+a: U32,t1: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> ElfPeepSt:
  match t1:
    case Con{XXmmStore{+base,+disp,+s2},+t}:
      +m_s = Bool.or(U32.is_eq(s2,b),U32.is_eq(s2,U32.add(b,32)))
      Bool.pick(ElfPeepSt,Bool.and(m_s,rb3(1,10n,0,b,t)),
        ElfPeepSt{Con{XXmmStore{base,disp,Bool.pick(U32,U32.is_ge(s2,32),U32.add(a,32),a)},t},acc},
        ElfPeepSt{Con{XXmmStore{base,disp,s2},t},Con{XXmmRR{7,b,a},acc}})
    case Con{XXmmRR{+op,+c,+s},+t}:
      +ok7 = Bool.and(Bool.and(U32.is_eq(op,7),U32.is_eq(s,b)),rb3(1,10n,0,b,t))
      +ok2 = Bool.and(Bool.and(U32.is_le(op,3),U32.is_eq(c,b)),Bool.and(U32.is_ne(s,a),U32.is_ne(s,b)))
      Bool.pick(ElfPeepSt,ok7,Bool.pick(ElfPeepSt,U32.is_eq(c,a),ElfPeepSt{t,acc},ElfPeepSt{Con{XXmmRR{7,c,a},t},acc}),
        Bool.pick(ElfPeepSt,ok2,ra_un_pair(Bool,List<&2,X64Inst>,ElfPeepSt,eca(4n,a,b,t,Nil{}),
            hit=>rest=>Bool.pick(ElfPeepSt,hit,ElfPeepSt{rest,Con{XXmmRR{op,a,s},acc}},
              ElfPeepSt{Con{XXmmRR{op,c,s},t},Con{XXmmRR{7,b,a},acc}})),
          ElfPeepSt{Con{XXmmRR{op,c,s},t},Con{XXmmRR{7,b,a},acc}}))
    case _: ElfPeepSt{t1,Con{XXmmRR{7,b,a},acc}}
def ecf(h: X64Inst,+t: List<&2,X64Inst>,+acc: List<&2,X64Inst>) -> ElfPeepSt:
  match h t:
    case XMovRR{+b,+a} _: Bool.pick(ElfPeepSt,U32.is_eq(b,a),ElfPeepSt{t,acc},ecc(b,a,t,acc))
    case XMovRI32{+b,+imm} Con{XMovRR{+c,+b2},+t2}:
      Bool.pick(ElfPeepSt,Bool.and(U32.is_eq(b2,b),ecb(b,t2)),
        ElfPeepSt{Con{XMovRI32{c,imm},t2},acc},ElfPeepSt{Con{XMovRR{c,b2},t2},Con{XMovRI32{b,imm},acc}})
    case XLoad{r,base,disp} _: ecd(r,base,disp,t,acc)
    case XStore{+base,+disp,+r} _:
      +ok = Bool.and(U32.is_eq(base,5),Bool.and(U32.is_ge(disp,2147483648),Bool.and(U32.is_ne(r,4),U32.is_ne(r,5))))
      ElfPeepSt{Bool.pick(List<&2,X64Inst>,ok,eb9(6n,True{},r,disp,t,Nil{}),t),Con{XStore{base,disp,r},acc}}
    case XXmmRR{+op,+b,+a} _:
      Bool.pick(ElfPeepSt,U32.is_eq(op,7),Bool.pick(ElfPeepSt,U32.is_eq(b,a),ElfPeepSt{t,acc},ece(b,a,t,acc)),
        ElfPeepSt{t,Con{XXmmRR{op,b,a},acc}})
    case XXmmLoad{+b,+base,+disp} Con{XXmmRR{+op,+c,+b2},+t2}:
      Bool.pick(ElfPeepSt,Bool.and(Bool.and(U32.is_eq(op,7),Bool.and(U32.is_lt(b,16),U32.is_eq(b2,b))),
          rb3(1,10n,0,b,t2)),ElfPeepSt{Con{XXmmLoad{c,base,disp},t2},acc},
        ElfPeepSt{Con{XXmmRR{op,c,b2},t2},Con{XXmmLoad{b,base,disp},acc}})
    case inst _: ElfPeepSt{t,Con{inst,acc}}
def ecg(fuel: Nat,st: ElfPeepSt) -> List<&2,X64Inst>:
  match fuel st:
    case 0n ElfPeepSt{xs,acc}: b5k_list_rev_go(X64Inst,acc,xs)
    case _ ElfPeepSt{Nil{},acc}: b5k_list_rev(X64Inst,acc)
    case 1n+p ElfPeepSt{Con{h,t},acc}: ecg(p,ecf(h,t,acc))
def ech(+do_lut: Bool,xfn: X64Fn,tr: TextRes) -> TextRes:
  X64Fn{name,is_glob,+insts0} = xfn
  TextRes{+off0,chunks0,rels0,ls,gs,luts0} = tr
  +insts = Bool.pick(List<&2,X64Inst>,do_lut,
    (+insts_1 = insts0; +n = b5k_list_len(X64Inst,insts_1); ecg(U32.to_nat(U32.add(n,16)),
      ElfPeepSt{insts_1,Nil{}})),insts0)
  +pad = eb7(off0)
  +start = U32.add(off0,pad)
  +n_insts = b5k_list_len(X64Inst,insts)
  +lcnt = opt_if(RaVec<U32>,Bool.and(do_lut,U32.is_ge(n_insts,25)),_=>rc9(insts,RVEmpty{}),_=>RVEmpty{})
  +fuel = U32.to_nat(n_insts)
  eb8(name,is_glob,pad,start,chunks0,ls,gs,eby(fuel,do_lut,lcnt,eba(fuel,do_lut,lcnt,P1St{insts,0n,start,RVEmpty{}}),
    EmitSt{insts,0n,ByteBuf{start,Nil{}},rels0,luts0}))
def eci(+do_lut: Bool,fns: List<&2,X64Fn>,tr: TextRes) -> TextRes:
  match fns tr:
    case Nil{} TextRes{off,chunks,rels,ls,gs,luts}:
      TextRes{off,b5k_list_rev(PChunk,chunks),b5k_list_rev(ElfReloc,rels),ls,gs,luts}
    case Con{xfn,t} _: eci(do_lut,t,ech(do_lut,xfn,tr))
def ecj(ctors: List<&2,IrCtor>,+nm: String) -> Bool:
  match ctors:
    case Nil{}: False{}
    case Con{IrCtor{_,cname,_,_},t}: Bool.or(b5k_str_eq(cname,nm),ecj(t,nm))
def eck(core: List<&2,IrCtor>,+existing: List<&2,IrCtor>,+nc: U32,+acc: List<&2,IrCtor>) -> List<&2,IrCtor>:
  match core:
    case Nil{}: b5k_list_app(IrCtor,existing,b5k_list_rev(IrCtor,acc))
    case Con{IrCtor{_,+nm,ar,hot},t}:
      +has = ecj(existing,nm)
      eck(t,existing,Bool.pick(U32,has,nc,U32.add(nc,1)),
        Bool.pick(List<&2,IrCtor>,has,acc,Con{IrCtor{nc,nm,ar,hot},acc}))
def ecl(fns: List<&2,IrFn>,b: ByteBuf,ma: U32) -> ByteBuf & U32:
  match fns:
    case Nil{}: (b,ma)
    case Con{IrFn{_,_,+ar,_,_,_,_,_},t}: ecl(t,bb_emit_u8(b,ar),U32.max(ma,ar))
def ecm(ctors: List<&2,IrCtor>,b: ByteBuf,nms: List<&2,String>) -> ByteBuf & List<&2,String>:
  match ctors:
    case Nil{}: (b,b5k_list_rev(String,nms))
    case Con{IrCtor{_,nm,ar,_},t}: ecm(t,bb_emit_u8(b,ar),Con{nm,nms})
def ecn(d: Nat,+k: U32,m: RaVec<U32>) -> Bool: U32.is_ne(U32.and(ra_vec_get(U32,d,0,U32.shrn(k,5n),m),
    U32.shln(1,U32.to_nat(U32.and(k,31)))),0)
def ecp(+d: Nat,ra: RaVec<U32> & Bool,+k: U32) -> RaVec<U32> & Bool:
  (+m,chg) = ra
  +miss = Bool.not(ecn(d,k,m))
  (opt_if(RaVec<U32>,miss,_=>ra_vec_set(U32,d,U32.shrn(k,5n),
    U32.or(ra_vec_get(U32,d,0,U32.shrn(k,5n),m),U32.shln(1,U32.to_nat(U32.and(k,31)))),m),_=>m),Bool.or(chg,miss))
def ecq(go: Bool,blks: List<&2,IrBlock>,ops: List<&2,IrOp>,ra: RaVec<U32> & Bool) -> RaVec<U32> & Bool:
  match go blks ops:
    case False{} _ _: ra
    case True{} Nil{} Nil{}: ra
    case True{} Con{IrBlock{_,ops1,TTailCall{cfid,_}},t} Nil{}:
      ecq(True{},t,ops1,ecp(4n,ra,cfid))
    case True{} Con{IrBlock{_,ops1,_},t} Nil{}: ecq(True{},t,ops1,ra)
    case True{} _ Con{ICallDirect{_,cfid,_},ot}: ecq(True{},blks,ot,ecp(4n,ra,cfid))
    case True{} _ Con{ICallClosure{_,cfid,_},ot}: ecq(True{},blks,ot,ecp(4n,ra,cfid))
    case True{} _ Con{IApply{_,_,_},ot}: ecq(True{},blks,ot,ecp(4n,ra,0))
    case True{} _ Con{_,ot}: ecq(True{},blks,ot,ra)
def ecr(fns: List<&2,IrFn>,ra: RaVec<U32> & Bool) -> RaVec<U32> & Bool:
  match fns:
    case Nil{}: ra
    case Con{IrFn{fid,_,_,_,_,_,_,blks},t}:
      (+m,+chg) = ra
      ecr(t,ecq(ecn(4n,fid,m),blks,Nil{},(m,chg)))
def ecs(fuel: Nat,+fns: List<&2,IrFn>,ra: RaVec<U32> & Bool) -> RaVec<U32>:
  match fuel ra:
    case 0n Tuple{m,_}: m
    case _ Tuple{m,False{}}: m
    case 1n+p Tuple{m,True{}}: ecs(p,fns,ecr(fns,(m,False{})))
type HotSt is Data:
  HotSt{hot_cid: RaVec<U32>,kept_param: RaVec<U32>,kept_ret: RaVec<U32>,chg: Bool}
type HotFnSt is Data:
  HotFnSt{kreg: RaVec<U32>,rchg: Bool,hs: HotSt}
def ect(+rd: Nat,cond: Bool,fst: HotFnSt,+r: U32) -> HotFnSt:
  HotFnSt{+kr,+rc,+hs} = fst
  opt_if(HotFnSt,cond,_=>ra_un_pair(RaVec<U32>,Bool,HotFnSt,ecp(rd,(kr,rc),r),kr1=>rc1=>HotFnSt{kr1,rc1,hs}),
    _=>HotFnSt{kr,rc,hs})
def ecu(+rd: Nat,cond: Bool,rs: List<&2,U32>,+fst: HotFnSt) -> HotFnSt:
  opt_if(HotFnSt,cond,_=>opt_foldl(~U32,~Nat,~HotFnSt,~(d=>r=>st=>ect(d,True{},st,r)),rd,rs,fst),_=>fst)
def ecv(+is_ret: Bool,cond: Bool,fst: HotFnSt,+k: U32) -> HotFnSt:
  match cond fst:
    case False{} _: fst
    case True{} HotFnSt{kr,rc,HotSt{+hc,kp,+kret,chg}}:
      ra_un_pair(RaVec<U32>,Bool,HotFnSt,ecp(4n,(Bool.pick(RaVec<U32>,is_ret,kret,hc),chg),k),v1=>chg1=>(+v1a = v1;
        HotFnSt{kr,rc,HotSt{Bool.pick(RaVec<U32>,is_ret,hc,v1a),kp,Bool.pick(RaVec<U32>,is_ret,v1a,kret),chg1}}))
def ecw(+rd: Nat,args: List<&2,U32>,mask: U32,fst: HotFnSt) -> HotFnSt:
  match args mask:
    case Nil{} _: fst
    case _ 0: fst
    case Con{a,t} +m: ecw(rd,t,U32.shr(m),ect(rd,U32.is_ne(U32.and(m,1),0),fst,a))
def ecx(rd: Nat,cfid: U32,args: List<&2,U32>,fst: HotFnSt) -> HotFnSt:
  HotFnSt{kr,rc,HotSt{hc,+kp,kret,chg}} = fst
  ecw(rd,args,ra_vec_get(U32,7n,0,cfid,kp),HotFnSt{kr,rc,HotSt{hc,kp,kret,chg}})
def ecy_k(+rd: Nat,+cid: U32,fields: List<&2,U32>,fst: HotFnSt) -> HotFnSt:
  HotFnSt{kr2,rc2,HotSt{+hc2,kp2,kret2,chg2}} = fst
  ecu(rd,ecn(4n,cid,hc2),fields,HotFnSt{kr2,rc2,HotSt{hc2,kp2,kret2,chg2}})
def ecy(+rd: Nat,dst: U32,+cid: U32,fields: List<&2,U32>,fst: HotFnSt) -> HotFnSt:
  HotFnSt{+kr,rc,hs} = fst
  ecy_k(rd,cid,fields,ecv(False{},ecn(rd,dst,kr),HotFnSt{kr,rc,hs},cid))
def ecz(+rd: Nat,aop: U32,args: List<&2,U32>,fst: HotFnSt) -> HotFnSt:
  match aop args:
    case 71 Con{_,Con{v,_}}: ect(rd,True{},fst,v)
    case 73 Con{_,Con{_,Con{v,_}}}: ect(rd,True{},fst,v)
    case 74 Con{_,Con{_,Con{v,_}}}: ect(rd,True{},fst,v)
    case 8 Con{v,_}: ect(rd,True{},fst,v)
    case 9 Con{l,Con{r,_}}: ect(rd,True{},ect(rd,True{},fst,l),r)
    case _ _: fst
def ec0(+rd: Nat,+fid: U32,blks: List<&2,IrBlock>,ops: List<&2,IrOp>,fst: HotFnSt) -> HotFnSt:
  match blks ops fst:
    case Nil{} Nil{} _: fst
    case Con{IrBlock{_,ops1,TRet{v}},t} Nil{} HotFnSt{kr,rc,HotSt{hc,kp,+kret,chg}}:
      ec0(rd,fid,t,b5k_list_rev(IrOp,ops1),ect(rd,ecn(4n,fid,kret),HotFnSt{kr,rc,HotSt{hc,kp,kret,chg}},v))
    case Con{IrBlock{_,ops1,TTailCall{+cfid,args}},t} Nil{} HotFnSt{kr,rc,HotSt{hc,kp,+kret,chg}}:
      ec0(rd,fid,t,b5k_list_rev(IrOp,ops1),ecx(rd,cfid,args,
        ecv(True{},ecn(4n,fid,kret),HotFnSt{kr,rc,HotSt{hc,kp,kret,chg}},cfid)))
    case Con{IrBlock{_,ops1,_},t} Nil{} _: ec0(rd,fid,t,b5k_list_rev(IrOp,ops1),fst)
    case _ Con{IKeep{_,src},ot} _: ec0(rd,fid,blks,ot,ect(rd,True{},fst,src))
    case _ Con{ICopy{dst,src},ot} HotFnSt{+kr,rc,hs}:
      ec0(rd,fid,blks,ot,ect(rd,ecn(rd,dst,kr),HotFnSt{kr,rc,hs},src))
    case _ Con{ICtor{dst,cid,fields},ot} _: ec0(rd,fid,blks,ot,ecy(rd,dst,cid,fields,fst))
    case _ Con{IReuse{dst,_,cid,fields},ot} _:
      ec0(rd,fid,blks,ot,ecy(rd,dst,cid,fields,fst))
    case _ Con{ITake{dsts,src},ot} HotFnSt{+kr,rc,hs}:
      ec0(rd,fid,blks,ot,ect(rd,
          (+kr_1 = kr; Bool.not(opt_alll2(~U32,~Nat,~RaVec<U32>,~(d=>k=>r=>Bool.not(ecn(d,r,k))),rd,kr_1,
            dsts))),HotFnSt{kr,rc,hs},src))
    case _ Con{ICallDirect{dst,+cfid,args},ot} HotFnSt{+kr,rc,hs}:
      ec0(rd,fid,blks,ot,ecx(rd,cfid,args,ecv(True{},ecn(rd,dst,kr),HotFnSt{kr,rc,hs},cfid)))
    case _ Con{ICallClosure{dst,+cfid,+caps},ot} HotFnSt{+kr,rc,hs}:
      ec0(rd,fid,blks,ot,ecx(rd,cfid,caps,ecu(rd,ecn(rd,dst,kr),caps,HotFnSt{kr,rc,hs})))
    case _ Con{IApply{dst,clo,arg},ot} HotFnSt{+kr,rc,hs}:
      ec0(rd,fid,blks,ot,ecx(rd,0,[clo,arg],ecv(True{},ecn(rd,dst,kr),HotFnSt{kr,rc,hs},0)))
    case _ Con{IArrOp{_,aop,args},ot} _: ec0(rd,fid,blks,ot,ecz(rd,aop,args,fst))
    case _ Con{_,ot} _: ec0(rd,fid,blks,ot,fst)
def ec1(fuel: Nat,+rd: Nat,+fid: U32,+blks: List<&2,IrBlock>,fst: HotFnSt) -> HotFnSt:
  match fuel fst:
    case 0n _: fst
    case _ HotFnSt{kr,False{},hs}: HotFnSt{kr,False{},hs}
    case 1n+p HotFnSt{kr,True{},hs}:
      ec1(p,rd,fid,blks,ec0(rd,fid,blks,Nil{},HotFnSt{kr,False{},hs}))
def ec2(cids: List<&2,U32>,hs: HotSt) -> HotSt:
  match cids hs:
    case Nil{} _: hs
    case Con{c,t} HotSt{hc,kp,kret,chg}:
      ra_un_pair(RaVec<U32>,Bool,HotSt,ecp(4n,(hc,chg),c),hc1=>chg1=>ec2(t,HotSt{hc1,kp,kret,chg1}))
def ec3_f(+rd: Nat,+f0: U32,+a0: U32,fst: HotFnSt) -> HotSt:
  HotFnSt{kr,_,HotSt{hc0,+kp0,kret0,chg0}} = fst
  +old = ra_vec_get(U32,7n,0,f0,kp0)
  +nw = U32.or(old,U32.and(ra_vec_get(U32,rd,0,0,kr),
    Bool.pick(U32,U32.is_ge(a0,32),4294967295,U32.sub(U32.shln(1,U32.to_nat(a0)),1))))
  +diff = U32.is_ne(nw,old)
  HotSt{hc0,ra_vec_set_if(U32,7n,diff,f0,nw,kp0),kret0,Bool.or(chg0,diff)}
def ec3_k(hs: HotSt) -> HotSt:
  HotSt{+hc1,+kp1,+kr1,+ch1} = hs
  Bool.pick(HotSt,U32.is_ne(U32.and(ra_vec_get(U32,7n,0,2,kp1),2),0),
    ec2([1,5,6,10,11],HotSt{hc1,kp1,kr1,ch1}),HotSt{hc1,kp1,kr1,ch1})
def ec3(fuel: Nat,+reach: RaVec<U32>,+fns1: List<&2,IrFn>,+fns2: List<&2,IrFn>,hs: HotSt) -> RaVec<U32>:
  match fuel hs:
    case 0n HotSt{hc,_,_,_}: hc
    case _ HotSt{hc,_,_,False{}}: hc
    case 1n+p HotSt{hc,kp,kret,True{}}:
      hs_1: HotSt = HotSt{hc,kp,kret,False{}}
      hs2 = ec3_k(opt_foldl(~IrFn,~RaVec<U32>,~HotSt,~(rc=>f=>+h=>opt_un_fn(HotSt,f,
          fid=>_=>ar=>nregs=>_=>_=>_=>blks=>(+f0 = fid; +a0 = ar; +nr = nregs;
            +rd = Bool.pick(Nat,U32.is_lt(nr,512),2n,Bool.pick(Nat,U32.is_lt(nr,2048),3n,5n));
            opt_if(HotSt,ecn(4n,f0,rc),
              _=>ec3_f(rd,f0,a0,ec1(16n,rd,f0,b5k_list_rev(IrBlock,blks),HotFnSt{RVEmpty{},True{},h})),
              _=>h)))),reach,fns1,hs_1))
      ec3(p,reach,fns2,fns1,hs2)
def ec4(+all_hot: Bool,ctors: List<&2,IrCtor>,+hot_map: RaVec<U32>,b: ByteBuf) -> ByteBuf:
  match ctors:
    case Nil{}: b
    case Con{IrCtor{cid,_,_,hot},t}:
      ec4(all_hot,t,hot_map,bb_emit_u8(b,Bool.to_u32(Bool.or(all_hot,Bool.or(hot,ecn(4n,cid,hot_map))))))
type RoSt is Data:
  RoSt{buf: ByteBuf,offs: List<&2,U32>}
def er_b(x: RoSt) -> ByteBuf:
  RoSt{a,_} = x
  a
def er_o(x: RoSt) -> List<&2,U32>:
  RoSt{_,b} = x
  b
def et_l(x: TextAcc) -> U32:
  TextAcc{b,_} = x
  bb_len(b)
def eu_ta(-R: Type,x: TextAcc,k: ByteBuf -> List<&2,ElfReloc> -> R) -> R:
  TextAcc{a,b} = x
  k(a,b)
def ec5(ss: List<&2,String>,+b: ByteBuf,offs: List<&2,U32>) -> RoSt:
  match ss:
    case Nil{}: RoSt{b,b5k_list_rev(U32,offs)}
    case Con{s,t}: ec5(t,bb_emit_cstr(b,s),Con{bb_len(b),offs})
def ec6(ta: TextAcc,use_ptr: Bool,sym: String,addend: U32) -> TextAcc:
  match ta use_ptr:
    case TextAcc{+b,rels} True{}: TextAcc{bb_emit_u64(b,0,0),Con{ElfReloc{bb_len(b),sym,1,addend},rels}}
    case TextAcc{b,rels} False{}: TextAcc{bb_emit_u64(b,0,0),rels}
def ec7(offs: List<&2,U32>,ta: TextAcc) -> TextAcc:
  opt_foldl0(~U32,~TextAcc,~(o=>a=>ec6(a,True{},".rodata",o)),offs,ta)
def ec8(xs: List<&2,U32>,ta: TextAcc) -> TextAcc:
  opt_foldl0(~U32,~TextAcc,~(x=>a=>eu_ta(TextAcc,a,b=>rels=>TextAcc{bb_emit_u64(b,x,0),rels})),xs,ta)
type RelaAcc is Data:
  RelaAcc{buf: ByteBuf,imap: RaVec<List<&2,StrEnt>>,next_idx: U32,undefs: List<&2,ElfSym>}
def ec9(rels: List<&2,ElfReloc>,ra: RelaAcc) -> RelaAcc:
  match rels ra:
    case Nil{} _: ra
    case Con{ElfReloc{roff,+sym,rtype,+addend},t} RelaAcc{ByteBuf{off,rev},+imap,+next_idx,+undefs}:
      +found = strmap_get(imap,sym)
      +is_new = U32.is_zero(found)
      sidx = Bool.pick(U32,is_new,next_idx,U32.sub(found,1))
      +b2: ByteBuf = ByteBuf{U32.add(off,24),ebe(ebe(ebe(ebe(ebe(ebe(rev,roff),0),rtype),sidx),
        addend),Bool.pick(U32,U32.is_ge(addend,2147483648),4294967295,0))}
      ra2 = low_if(RelaAcc,is_new,_=>RelaAcc{b2,strmap_set(imap,sym,U32.add(next_idx,1)),U32.add(next_idx,1),
          Con{ElfSym{sym,16,0,0,0},undefs}},_=>RelaAcc{b2,imap,next_idx,undefs})
      ec9(t,ra2)
type SymTabRes is Data:
  SymTabRes{symtab: ByteBuf,strtab: ByteBuf,imap: RaVec<List<&2,StrEnt>>,next_idx: U32}
def eda(syms: List<&2,ElfSym>,sr: SymTabRes) -> SymTabRes:
  match syms sr:
    case Nil{} _: sr
    case Con{ElfSym{SNil{},info,shndx,val,sz},t} SymTabRes{sb,strb,imap,idx}:
      eda(t,SymTabRes{bb_emit_u64(bb_emit_u64(bb_emit_u16(bb_emit_u8(bb_emit_u8(bb_emit_u32(sb,0),info),0),shndx),val,
        0),sz,0),strb,imap,U32.add(idx,1)})
    case Con{ElfSym{+nm,info,shndx,val,sz},t} SymTabRes{sb,+strb,imap,+idx}:
      eda(t,SymTabRes{bb_emit_u64(bb_emit_u64(bb_emit_u16(bb_emit_u8(bb_emit_u8(bb_emit_u32(sb,bb_len(strb)),info),0),
        shndx),val,0),sz,0),bb_emit_cstr(strb,nm),strmap_set(imap,nm,U32.add(idx,1)),U32.add(idx,1)})
def edb(b: ByteBuf,nm: U32,typ: U32,flg: U32,off: U32,sz: U32,lnk: U32,inf: U32,aln: U32,ent: U32) -> ByteBuf:
  bb_emit_u64(
    bb_emit_u64(bb_emit_u32(bb_emit_u32(bb_emit_u64(bb_emit_u64(bb_emit_u64(bb_emit_u64(bb_emit_u32(bb_emit_u32(b,nm),
    typ),flg,0),0,0),off,0),sz,0),lnk),inf),aln,0),ent,0)
def elf_prepend_bb(b: ByteBuf,tail: List<&2,U32>) -> List<&2,U32>:
  ByteBuf{_,rev} = b
  b5k_list_rev_go(U32,rev,tail)
def edc(+sz_text: U32,text_chunks: List<&2,PChunk>,+ro_buf: ByteBuf,+data_buf: ByteBuf,
  +rtxt_buf: ByteBuf,+rdat_buf: ByteBuf,first_glob: U32,sr: SymTabRes) -> ElfOut:
  SymTabRes{+symtab_buf,+strtab_buf,_,_} = sr
  +shstr_buf = bb_emit_cstr(
    bb_emit_cstr(bb_emit_cstr(bb_emit_cstr(bb_emit_cstr(bb_emit_cstr(bb_emit_cstr(bb_emit_cstr(bb_emit_u8(bb_new(),0),
    ".text"),".rela.text"),".rodata"),".data"),".rela.data"),".symtab"),".strtab"),".shstrtab")
  +sz_rtxt = bb_len(rtxt_buf)
  +sz_ro = bb_len(ro_buf)
  +sz_dat = bb_len(data_buf)
  +sz_rdat = bb_len(rdat_buf)
  +sz_sym = bb_len(symtab_buf)
  +sz_str = bb_len(strtab_buf)
  +sz_shst = bb_len(shstr_buf)
  +off_rtxt = x64_align16(U32.add(64,sz_text))
  +off_ro = x64_align16(U32.add(off_rtxt,sz_rtxt))
  +off_dat = x64_align16(U32.add(off_ro,sz_ro))
  +off_rdat = x64_align16(U32.add(off_dat,sz_dat))
  +off_sym = x64_align16(U32.add(off_rdat,sz_rdat))
  +off_str = U32.add(off_sym,sz_sym)
  +off_shst = U32.add(off_str,sz_str)
  +shoff = x64_align16(U32.add(off_shst,sz_shst))
  ehdr = bb_emit_u16(bb_emit_u16(bb_emit_u16(bb_emit_u16(bb_emit_u16(bb_emit_u16(bb_emit_u32(bb_emit_u64(bb_emit_u64(
    bb_emit_u64(bb_emit_u32(bb_emit_u16(bb_emit_u16(bb_emit_zeros(bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_emit_u8(
    bb_emit_u8(
    bb_emit_u8(bb_emit_u8(bb_emit_u8(bb_new(),127),69),76),70),2),1),1),0),8),1),62),1),0,0),0,0),
    shoff,0),0),64),0),0),64),9),8)
  h4 = edb(edb(edb(edb(bb_new(),0,0,0,0,0,0,0,0,0),1,1,6,64,
    sz_text,0,0,16,0),7,4,64,off_rtxt,sz_rtxt,6,1,8,24),18,1,2,off_ro,sz_ro,0,0,8,0)
  shdrs = edb(edb(edb(edb(edb(h4,26,1,3,off_dat,sz_dat,0,0,8,
    0),32,4,64,off_rdat,sz_rdat,6,4,8,24),43,2,0,off_sym,sz_sym,7,first_glob,8,24),51,3,0,off_str,
    sz_str,0,0,1,0),59,3,0,off_shst,sz_shst,0,0,1,0)
  ElfOut{ehdr,text_chunks,eb7(U32.add(64,sz_text)),
    [ElfSec{rtxt_buf,eb7(U32.add(off_rtxt,sz_rtxt))},ElfSec{ro_buf,eb7(U32.add(off_ro,sz_ro))},
    ElfSec{data_buf,eb7(U32.add(off_dat,sz_dat))},
    ElfSec{rdat_buf,eb7(U32.add(off_rdat,sz_rdat))},ElfSec{symtab_buf,0},ElfSec{strtab_buf,0},
    ElfSec{shstr_buf,eb7(U32.add(off_shst,sz_shst))},ElfSec{shdrs,0}]}
def edd_s2(sz_text: U32,text_chunks: List<&2,PChunk>,ro_buf: ByteBuf,data_buf: ByteBuf,rtxt_buf: ByteBuf,
  n_loc: U32,sb0: ByteBuf,strb0: ByteBuf,r2: RelaAcc) -> ElfOut:
  RelaAcc{rdat_buf,imap2,nidx2,und2} = r2
  edc(sz_text,text_chunks,ro_buf,data_buf,rtxt_buf,rdat_buf,n_loc,
    eda(b5k_list_rev(ElfSym,und2),SymTabRes{sb0,strb0,imap2,nidx2}))
def edd_s1(sz_text: U32,text_chunks: List<&2,PChunk>,ro_buf: ByteBuf,data_buf: ByteBuf,data_rels: List<&2,ElfReloc>,
  n_loc: U32,sb0: ByteBuf,strb0: ByteBuf,r1: RelaAcc) -> ElfOut:
  RelaAcc{rtxt_buf,imap1,nidx1,und1} = r1
  edd_s2(sz_text,text_chunks,ro_buf,data_buf,rtxt_buf,n_loc,sb0,strb0,
    ec9(data_rels,RelaAcc{bb_new(),imap1,nidx1,und1}))
def edd_s0(sz_text: U32,text_chunks: List<&2,PChunk>,ro_buf: ByteBuf,data_buf: ByteBuf,text_rels: List<&2,ElfReloc>,
  data_rels: List<&2,ElfReloc>,n_loc: U32,sr: SymTabRes) -> ElfOut:
  SymTabRes{sb0,strb0,imap0,nidx0} = sr
  edd_s1(sz_text,text_chunks,ro_buf,data_buf,data_rels,n_loc,sb0,strb0,
    ec9(text_rels,RelaAcc{bb_new(),imap0,nidx0,Nil{}}))
def edd(+n_segs: U32,seg_fids: List<&2,U32>,+statics: List<&2,U32>,+main_fid: U32,+main_pure: Bool,
  +effects: List<&2,String>,+show_names: List<&2,String>,+big: Bool,hot_map: RaVec<U32>,tres: TextRes,
  +ir_ctors: List<&2,IrCtor>,+show_desc_in: List<&2,U32>,p0: ByteBuf & U32) -> ElfOut:
  TextRes{sz_text,text_chunks,+text_rels,text_lsyms,text_gsyms,+luts} = tres
  (+ro1,max_ar) = p0
  +core_cs: List<&2,IrCtor> = [IrCtor{0,"SNil",0,False{}},IrCtor{1,"SCon",2,False{}},IrCtor{2,"WNil",0,False{}},
    IrCtor{3,"WCon",2,False{}},IrCtor{4,"Nil",0,False{}},IrCtor{5,"Con",2,False{}},
    IrCtor{6,"Tuple",2,False{}},IrCtor{7,"Unit",0,False{}},IrCtor{8,"None",0,False{}},
    IrCtor{9,"Some",1,False{}},IrCtor{10,"Fail",1,False{}},IrCtor{11,"Done",1,False{}},
    IrCtor{12,"Emit",1,False{}},IrCtor{13,"Halt",2,False{}},IrCtor{14,"True",0,False{}},
    IrCtor{15,"False",0,False{}},IrCtor{16,"LT",0,False{}},IrCtor{17,"EQ",0,False{}},
    IrCtor{18,"GT",0,False{}},IrCtor{19,"Chr",1,False{}},IrCtor{20,"Zero",0,False{}},
    IrCtor{21,"Succ",1,False{}},IrCtor{22,"Exit",1,False{}},IrCtor{23,"Pair",2,False{}},
    IrCtor{24,"Inl",1,False{}},IrCtor{25,"Inr",1,False{}}]
  +all_ctors = eck(core_cs,ir_ctors,b5k_list_len(IrCtor,ir_ctors),Nil{})
  +show_desc = Bool.pick(List<&2,U32>,Bool.and(main_pure,U32.is_zero(b5k_u32_list_len(show_desc_in))),
    Con{0,Nil{}},show_desc_in)
  +n_ctors = b5k_list_len(IrCtor,all_ctors)
  +n_stat = b5k_u32_list_len(statics)
  +n_show = b5k_u32_list_len(show_desc)
  +n_sname = b5k_list_len(String,show_names)
  +n_eff = b5k_list_len(String,effects)
  +ro2 = bb_emit_zeros(ro1,n_segs)
  +ro3 = bb_emit_zeros(ro2,n_segs)
  +rs1 = ra_un_pair(ByteBuf,List<&2,String>,RoSt,ecm(all_ctors,ro3,Nil{}),ro4=>c_names=>ec5(c_names,ro4,Nil{}))
  +ro6 = eb6(er_b(rs1),4)
  +rs2 = ec5(show_names,opt_foldl0(~U32,~ByteBuf,~(x_1=>a_2=>bb_emit_u32(a_2,x_1)),show_desc,ro6),Nil{})
  +rs3 = ec5(effects,er_b(rs2),Nil{})
  +ro10 = eb6(er_b(rs3),8)
  ro_buf = opt_foldl0(~U32,~ByteBuf,
    ~(+x=>a=>(+is_hi = U32.is_ge(x,2147483648); +is_nil = U32.is_eq(x,2147483648); bb_emit_u64(a,
      Bool.pick(U32,is_hi,Bool.pick(U32,is_nil,0,U32.add(51413504,U32.sub(x,2147483649))),x),
      Bool.pick(U32,is_hi,Bool.pick(U32,is_nil,16777216,33554688),0)))),statics,ro10)
  +da1 = eb6(ec4(big,all_ctors,hot_map,bb_new()),8)
  ta1: TextAcc = TextAcc{da1,Nil{}}
  +ta2 = opt_foldl0(~U32,~TextAcc,~(fid=>a_1=>ec6(a_1,True{},x64_seg_sym(fid),0)),seg_fids,ta1)
  +ta3 = ec7(er_o(rs1),ta2)
  +ta4 = ec7(er_o(rs2),ta3)
  +ta6 = eu_ta(TextAcc,ec7(er_o(rs3),ta4),b6=>r6=>TextAcc{eb6(b6,8),r6})
  q6 = ec6(ec6(ec6(ec6(ec6(ec6(ec6(
    ec6(ec8([11102,192,n_segs,n_ctors,main_fid,Bool.to_u32(main_pure),U32.max(2,max_ar),1,
      n_stat,n_show,n_sname,9],ta6),
    True{},"p111_segments",0),True{},"p111_fid_arity",0),True{},"p111_fid_flags",0),
    True{},"p111_fid_results",0),True{},"p111_cid_arity",0),True{},"p111_cid_hot",0),
    True{},"p111_cid_names",0),U32.is_gt(n_stat,0),"p111_static_image",0)
  q7 = ec6(ec8([n_eff],ec6(ec6(q6,U32.is_gt(n_show,0),"p111_show_desc",0),
    U32.is_gt(n_sname,0),".data",et_l(ta3))),U32.is_gt(n_eff,0),".data",et_l(ta4))
  +locals = b5k_list_app(ElfSym,
    [ElfSym{"",0,0,0,0},ElfSym{".text",3,1,0,0},ElfSym{".rodata",3,3,0,0},ElfSym{".data",3,4,0,0},
      ElfSym{"p111_fid_arity",1,3,bb_len(luts),n_segs},ElfSym{"p111_fid_flags",1,3,bb_len(ro1),n_segs},
      ElfSym{"p111_fid_results",1,3,bb_len(ro2),n_segs},ElfSym{"p111_cid_arity",1,3,bb_len(ro3),n_ctors},
      ElfSym{"p111_show_desc",1,3,bb_len(ro6),U32.mul(n_show,4)},
      ElfSym{"p111_static_image",1,3,bb_len(ro10),U32.mul(n_stat,8)},
      ElfSym{"p111_cid_hot",1,4,0,n_ctors},ElfSym{"p111_segments",1,4,bb_len(da1),U32.mul(n_segs,8)},
      ElfSym{"p111_cid_names",1,4,et_l(ta2),U32.mul(n_ctors,8)}],b5k_list_rev(ElfSym,text_lsyms))
  def_globs: List<&2,ElfSym> = Con{ElfSym{"p111_program",17,4,et_l(ta6),192},b5k_list_rev(ElfSym,text_gsyms)}
  eu_ta(ElfOut,q7,data_buf=>dr_rev=>edd_s0(sz_text,text_chunks,ro_buf,data_buf,text_rels,
    b5k_list_rev(ElfReloc,dr_rev),b5k_list_len(ElfSym,locals),
    eda(def_globs,eda(locals,SymTabRes{bb_new(),bb_emit_u8(bb_new(),0),RVEmpty{},0}))))
def ede(fns: List<&2,IrFn>,acc: List<&2,U32>) -> List<&2,U32>:
  match fns:
    case Nil{}: b5k_list_rev(U32,acc)
    case Con{IrFn{fid,_,_,_,_,_,_,_},t}: ede(t,Con{fid,acc})
type BigAcc is Data:
  BigAcc{tr: TextRes,ar_rev: List<&2,U32>,max_ar: U32,fids_rev: List<&2,U32>}
def edf(xfns: List<&2,X64Fn>,tr: TextRes) -> TextRes:
  match xfns:
    case Nil{}: tr
    case Con{xfn,t}: edf(t,ech(False{},rd8(True{},xfn),tr))
def edg(+is_o2: Bool,+fm0: RaVec<String>,+heap_off: U32,fns: List<&2,IrFn>,acc: BigAcc) -> BigAcc:
  match fns acc:
    case Nil{} BigAcc{TextRes{off,chunks,rels,ls,gs,luts},ar_rev,max_ar,fids_rev}:
      BigAcc{TextRes{off,b5k_list_rev(PChunk,chunks),b5k_list_rev(ElfReloc,rels),ls,gs,luts},
        b5k_list_rev(U32,ar_rev),max_ar,b5k_list_rev(U32,fids_rev)}
    case Con{IrFn{+fid,+nm,+ar,nregs,esc,eff,is_m,blks},t} BigAcc{+tr,ar_rev,max_ar,fids_rev}:
      +f: IrFn = IrFn{fid,nm,ar,nregs,esc,eff,is_m,blks}
      tr2 = low_if(TextRes,is_o2,_=>(f1 = opt_map_fn_step(FMTcoLarge{},opt_map_fn_step(FMLocal{False{},UM0{},UM0{}},f));
          edf(b5k_list_rev(X64Fn,
            x64_lower_one_o2(False{},fm0,heap_off,X64R2Scan{RVEmpty{},RVEmpty{}},X64RotFn{f1,False{}},Nil{})),tr)),
        _=>ech(False{},x64_make_seg_wrapper(IrFn{fid,nm,ar,0,False{},False{},False{},Nil{}}),
          ech(False{},x64_lower_fn(fm0,heap_off,f),tr)))
      edg(is_o2,fm0,heap_off,t,BigAcc{tr2,Con{ar,ar_rev},U32.max(max_ar,ar),Con{fid,fids_rev}})
def edg_fin(n_segs: U32,ir_ctors: List<&2,IrCtor>,statics: List<&2,U32>,main_fid: U32,main_pure: Bool,
  effects: List<&2,String>,show_desc: List<&2,U32>,show_names: List<&2,String>,ba: BigAcc) -> ElfOut:
  BigAcc{TextRes{off,chunks,rels,ls,gs,+luts},ar_fwd,max_ar,seg_fids} = ba
  edd(n_segs,seg_fids,statics,main_fid,main_pure,effects,show_names,True{},RVEmpty{},
    TextRes{off,chunks,rels,ls,gs,luts},ir_ctors,show_desc,
    (opt_foldl0(~U32,~ByteBuf,~(x=>a=>bb_emit_u8(a,x)),ar_fwd,luts),max_ar))
def edh(prog: IrProg,tres: TextRes) -> ElfOut:
  IrProg{+pfns,pctors,pstat,+pmfid,+pmpure,peff,pshd,pshn} = prog
  TextRes{off,chunks,rels,ls,gs,+luts} = tres
  +pn = b5k_list_len(IrFn,pfns)
  +big = U32.is_gt(pn,384)
  hot_map = opt_if(RaVec<U32>,big,_=>RVEmpty{},_=>(+rfns = b5k_list_rev(IrFn,pfns);
      +m0 = ra_vec_set(U32,4n,U32.shrn(pmfid,5n),U32.or(0,U32.shln(1,U32.to_nat(U32.and(pmfid,31)))),RVEmpty{});
      reach = ecs(64n,rfns,(Bool.pick(RaVec<U32>,pmpure,m0,ra_vec_set(U32,4n,0,U32.or(ra_vec_get(U32,4n,0,0,m0),6),m0)),
          True{})); ec3(32n,reach,rfns,pfns,HotSt{RVEmpty{},RVEmpty{},RVEmpty{},True{}})))
  edd(pn,ede(pfns,Nil{}),pstat,pmfid,pmpure,peff,pshn,big,hot_map,
    TextRes{off,chunks,rels,ls,gs,luts},pctors,pshd,ecl(pfns,luts,0))
def b5k_emit_elf_stream(+is_o2: Bool,prog: IrProg) -> ElfOut:
  IrProg{+ir_fns,+ir_ctors,+statics,+main_fid,+main_pure,+effects,+show_desc,+show_names} = prog
  +n_segs = b5k_list_len(IrFn,ir_fns)
  low_if(ElfOut,U32.is_gt(n_segs,384),_=>(tr0 = low_if(TextRes,is_o2,_=>ech(False{},rd8(True{},x64_make_apply_stub()),
          ech(False{},rd8(True{},x64_make_main_stub()),TextRes{0,Nil{},Nil{},Nil{},Nil{},bb_new()})),
        _=>ech(False{},x64_make_apply_stub(),
          ech(False{},x64_make_main_stub(),TextRes{0,Nil{},Nil{},Nil{},Nil{},bb_new()})));
      edg_fin(n_segs,ir_ctors,statics,main_fid,main_pure,effects,show_desc,show_names,
        edg(is_o2,x64_build_fn_map_go(ir_fns,RVEmpty{}),x64_heap_off(statics),ir_fns,BigAcc{tr0,Nil{},0,Nil{}}))),
    _=>(+p0: IrProg = IrProg{ir_fns,ir_ctors,statics,main_fid,main_pure,effects,show_desc,show_names};
      +p = low_if(IrProg,is_o2,_=>b5k_opt(p0),_=>p0);
      edh(p,eci(True{},low_if(List<&2,X64Fn>,is_o2,_=>(+xf = b5k_codegen_o2(p);
        opt_mapl(~X64Fn,~Bool,~X64Fn,~(fast=>f=>rd8(fast,f)),U32.is_gt(b5k_list_len(X64Fn,xf),768),xf)),
        _=>b5k_codegen(p)),TextRes{0,Nil{},Nil{},Nil{},Nil{},bb_new()}))))
