# bend5k/main.bend — Milestone 4 End-to-End Compiler Driver (-O0 / -O2 / --par)
# =====================================================================
# CLI: bend5k [-O0|-O2|--par|--opt O0|O2|--check-only|--manifest|--base-cache <p>]
#             <src|manifest> [<base>] <out.o>
type B5kIoRes<-A: Data> is Data:
  B5kErr{msg: String}
  B5kOk{val: A}
def b5k_clone(s: String) -> String: String.reverse(String.reverse(s))
def b5k_die(msg: String) -> IO(Unit): IO.bind(Unit,Unit,IO.print_err(msg),u => IO.exit(1))
def b5k_usage() -> IO(Unit):
  b5k_die("usage: bend5k [-O0|-O2|--par|--check-only|--manifest|--exe|--link|--rt <p>|" ++
    "--base-cache <p>|-o <out>] <src|manifest|objs...>")
def b5k_close_res(-A: Data,f: File,r: B5kIoRes<A>) -> IO(B5kIoRes<A>):
  IO.bind(Unit,B5kIoRes<A>,File.close(f),u => IO.pure(B5kIoRes<A>,r))
def b5k_close_got(-A: Data,tag: String,path: String,got: File & Result<&1,&1,U32 & String,
  A>) -> IO(B5kIoRes<A>):
  match got:
    case (f,Fail{(_,msg)}): b5k_close_res(A,f,B5kErr{tag ++ " failed: " ++ path ++ ": " ++ msg})
    case (f,Done{v}): b5k_close_res(A,f,B5kOk{v})
def b5k_opened(-A: Data,path: String,k: File -> IO(B5kIoRes<A>),res: Result<&1,&1,U32 & String,
  File>) -> IO(B5kIoRes<A>):
  match res:
    case Fail{(_,msg)}: IO.pure(B5kIoRes<A>,B5kErr{"open failed: " ++ path ++ ": " ++ msg})
    case Done{f}: k(f)
def b5k_read_sized(path: String,got: File & Result<&1,&1,U32 & String,
  U32>) -> IO(B5kIoRes<String>):
  match got:
    case (f,Fail{(_,msg)}): b5k_close_res(String,f,B5kErr{"stat failed: " ++ path ++ ": " ++ msg})
    case (f,Done{sz}): IO.bind(File & Result<&1,&1,U32 & String,String>,B5kIoRes<String>,
      File.read(f,U32.add(sz,1)), r => b5k_close_got(String,"read",path,r))
def b5k_read_file(+path: String) -> IO(B5kIoRes<String>):
  IO.bind(Result<&1,&1,U32 & String,File>,B5kIoRes<String>,File.open(path,"r"),r =>
    b5k_opened(String,path,f => IO.bind(File & Result<&1,&1,U32 & String,U32>, B5kIoRes<String>,
    File.size(f),r2 => b5k_read_sized(path,r2)),r))
def b5k_write_step(+path: String,got: File & Result<&1,&1,U32 & String,Unit>,
  k: File -> IO(B5kIoRes<Unit>)) -> IO(B5kIoRes<Unit>):
  match got:
    case (f,Fail{(_,msg)}): b5k_close_res(Unit,f,B5kErr{"write failed: " ++ path ++ ": " ++ msg})
    case (f,Done{_}): k(f)
def b5k_write_bs(+path: String,f: File,bs: List<&2,U32>,
  k: File -> IO(B5kIoRes<Unit>)) -> IO(B5kIoRes<Unit>): IO.bind(File & Result<&1,&1,U32 & String,
  Unit>,B5kIoRes<Unit>,File.write_bytes(f,bs),r => b5k_write_step(path,r,k))
def b5k_write_chunks(+path: String,chunks: List<&2,PChunk>,f: File,
  k: File -> IO(B5kIoRes<Unit>)) -> IO(B5kIoRes<Unit>):
  match chunks:
    case Nil{}: k(f)
    case Con{c,t}: b5k_write_bs(path,f,elf_unpack_chunk(c),f2 => b5k_write_chunks(path,t,f2,k))
def b5k_write_secs(+path: String,secs: List<&2,ElfSec>,f: File) -> IO(B5kIoRes<Unit>):
  match secs:
    case Nil{}: b5k_close_res(Unit,f,B5kOk{Unit{}})
    case Con{ElfSec{buf,pad},t}: b5k_write_bs(path,f,elf_prepend_bb(buf,
      elf_prepend_zeros(U32.to_nat(pad),Nil{})),f2 => b5k_write_secs(path,t,f2))
def b5k_write_pad_go(is_z: Bool,+path: String,pad: U32,secs: List<&2,ElfSec>,
  f: File) -> IO(B5kIoRes<Unit>):
  match is_z:
    case True{}: b5k_write_secs(path,secs,f)
    case False{}: b5k_write_bs(path,f,elf_prepend_zeros(U32.to_nat(pad),Nil{}),f2 =>
      b5k_write_secs(path,secs,f2))
def b5k_write_elf(+path: String,out: ElfOut) -> IO(B5kIoRes<Unit>):
  ElfOut{ehdr,_,chunks,+tpad,secs} = out
  IO.bind(Result<&1,&1,U32 & String,File>,B5kIoRes<Unit>,File.open(path,"w"),r =>
    b5k_opened(Unit,path,f => b5k_write_bs(path,f,bb_to_bytes(ehdr),f1 =>
    b5k_write_chunks(path,chunks,f1,f2 => b5k_write_pad_go(U32.is_zero(tpad),path,tpad,secs, f2))),
    r))
def b5k_read_bs_sized(path: String,got: File & Result<&1,&1,U32 & String,
  U32>) -> IO(B5kIoRes<List<&2,U32>>):
  match got:
    case (f,Fail{(_,msg)}):
      b5k_close_res(List<&2,U32>,f,B5kErr{"stat failed: " ++ path ++ ": " ++ msg})
    case (f,Done{sz}): IO.bind(File & Result<&1,&1,U32 & String,List<&2,U32>>,
      B5kIoRes<List<&2,U32>>,File.read_bytes(f,sz),r =>
      b5k_close_got(List<&2,U32>,"read",path,r))
def b5k_read_bytes(+path: String) -> IO(B5kIoRes<List<&2,U32>>):
  IO.bind(Result<&1,&1,U32 & String,File>,B5kIoRes<List<&2,U32>>,File.open(path,"r"),r =>
    b5k_opened(List<&2,U32>,path,f => IO.bind(File & Result<&1,&1,U32 & String,U32>,
    B5kIoRes<List<&2,U32>>,File.size(f),r2 => b5k_read_bs_sized(path,r2)),r))
def b5k_parse_obj_res(+path: String,r: B5kIoRes<List<&2,U32>>) -> B5kIoRes<LdObj>:
  match r:
    case B5kErr{msg}: B5kErr{msg}
    case B5kOk{bs}: ra_un_pair(String,LdObj,B5kIoRes<LdObj>,ld_parse_obj(path,bs),
      +err=>obj=>opt_if(B5kIoRes<LdObj>,String.is_empty(err),_ => B5kOk{obj},_ => B5kErr{err}))
def b5k_read_obj(+path: String) -> IO(B5kIoRes<LdObj>):
  IO.bind(B5kIoRes<List<&2,U32>>,B5kIoRes<LdObj>,b5k_read_bytes(path),r =>
    IO.pure(B5kIoRes<LdObj>,b5k_parse_obj_res(path,r)))
def b5k_res_bind(-A: Data,-B: Data,r: B5kIoRes<A>,k: A -> IO(B5kIoRes<B>)) -> IO(B5kIoRes<B>):
  match r:
    case B5kErr{msg}: IO.pure(B5kIoRes<B>,B5kErr{msg})
    case B5kOk{v}: k(v)
def b5k_read_objs(paths: List<&2,String>,acc: List<&2,LdObj>) -> IO(B5kIoRes<List<&2,LdObj>>):
  match paths:
    case Nil{}: IO.pure(B5kIoRes<List<&2,LdObj>>,B5kOk{b5k_list_rev(LdObj,acc)})
    case Con{p,t}: IO.bind(B5kIoRes<LdObj>,B5kIoRes<List<&2,LdObj>>,b5k_read_obj(p),r =>
      b5k_res_bind(LdObj,List<&2,LdObj>,r,obj => b5k_read_objs(t,Con{obj,acc})))
def b5k_slash(take: Bool,s: String,acc: String) -> String:
  match take s:
    case _ SNil{}: acc
    case False{} SCon{Chr{47},t}: SCon{Chr{47},t}
    case True{} SCon{Chr{47},_}: acc
    case False{} SCon{_,t}: b5k_slash(False{},t,acc)
    case True{} SCon{c,t}: b5k_slash(True{},t,SCon{c,acc})
def b5k_dir_of(path: String) -> String:
  String.reverse(b5k_slash(False{},String.reverse(path),SNil{}))
def b5k_read_rt_fb(r: B5kIoRes<LdObj>) -> IO(B5kIoRes<LdObj>):
  match r:
    case B5kOk{obj}: IO.pure(B5kIoRes<LdObj>,B5kOk{obj})
    case B5kErr{_}: b5k_read_obj("/tmp/agy_b5k_zeroc_cache/rt_x64_zeroc.o")
def b5k_read_rt_k(empty: Bool,argv0: String,rt_opt: String) -> IO(B5kIoRes<LdObj>):
  match empty:
    case False{}: b5k_read_obj(rt_opt)
    case True{}: IO.bind(B5kIoRes<LdObj>,B5kIoRes<LdObj>,
      b5k_read_obj(b5k_dir_of(argv0) ++ "rt_x64_zeroc.o"),r => b5k_read_rt_fb(r))
def b5k_read_rt(argv0: String,+rt_opt: String) -> IO(B5kIoRes<LdObj>):
  b5k_read_rt_k(String.is_empty(rt_opt),argv0,rt_opt)
def b5k_write_ld_bs(+path: String,f: File,bs: List<&2,U32>,
  k: File -> IO(B5kIoRes<Unit>)) -> IO(B5kIoRes<Unit>):
  match bs:
    case Nil{}: k(f)
    case Con{h,t}: b5k_write_bs(path,f,Con{h,t},k)
def b5k_write_ld_z_go(is_z: Bool,+path: String,f: File,n: U32,
  k: File -> IO(B5kIoRes<Unit>)) -> IO(B5kIoRes<Unit>):
  match is_z:
    case True{}: k(f)
    case False{}: b5k_write_bs(path,f,elf_prepend_zeros(U32.to_nat(n),Nil{}),k)
def b5k_write_ld_z(+path: String,f: File,+n: U32,k: File -> IO(B5kIoRes<Unit>)) ->
  IO(B5kIoRes<Unit>):
  b5k_write_ld_z_go(U32.is_zero(n),path,f,n,k)
def b5k_un_chunk(-R: Type,co: LdChunk,
  f: List<&2,U32> -> List<&2,U32> -> List<&2,LdPatch> -> U32 -> R) -> R:
  LdChunk{ch,rbs,rps,noff} = co
  f(ch,rbs,rps,noff)
def b5k_write_ld_chs(fuel: Nat,+path: String,f: File,bs: List<&2,U32>,+ps: List<&2,LdPatch>,
  +cur: U32,k: File -> IO(B5kIoRes<Unit>)) -> IO(B5kIoRes<Unit>):
  match fuel bs:
    case _ Nil{}: k(f)
    case 0n _: b5k_close_res(Unit,f,B5kErr{"bend5k: section exceeds chunk limit"})
    case 1n+p Con{h,t}:
      +lim = U32.add(cur,65536)
      b5k_un_chunk(IO(B5kIoRes<Unit>),ld_take_chunk(Con{h,t},ld_next_st(cur,lim,0,ps),ps,cur,lim,
        Nil{}),ch=>rbs=>rps=>noff=>b5k_write_ld_bs(path,f,ch,f2 =>
        b5k_write_ld_chs(p,path,f2,rbs,rps,noff,k)))
def b5k_if_f(ok: Bool,err: String,f: File,k: File -> IO(B5kIoRes<Unit>)) -> IO(B5kIoRes<Unit>):
  match ok:
    case False{}: b5k_close_res(Unit,f,B5kErr{err})
    case True{}: k(f)
def b5k_write_ld_secs(secs: List<&2,LdPlaced>,+path: String,f: File,+syms: RaVec<RaVec<LdSym>>,
  +vmap: RaVec<U32>,+gmap: RaVec<List<&2,StrEnt>>,
  k: File -> IO(B5kIoRes<Unit>)) -> IO(B5kIoRes<Unit>):
  match secs:
    case Nil{}: k(f)
    case Con{LdPlaced{+oidx,pad,va,sz,bs,rs},t}:
      osyms = ra_vec_get(RaVec<LdSym>,8n,RVEmpty{},oidx,syms)
      ra_un_pair(String,List<&2,LdPatch>,IO(B5kIoRes<Unit>),
        ld_resolve_relas(rs,oidx,va,osyms,vmap,gmap,Nil{}),+err=>ps=>
        b5k_if_f(String.is_empty(err),err,f,f0 => b5k_write_ld_z(path,f0,pad,f1 =>
        b5k_write_ld_chs(U32.to_nat(U32.add(U32.shrn(sz,16n),2)),path,f1,bs,
        ld_rsort_patches(ps),0,f2 => b5k_write_ld_secs(t,path,f2,syms,vmap,gmap,k)))))
def b5k_open_exec_k(+path: String,k: File -> IO(B5kIoRes<Unit>),
  r: Result<&1,&1,U32 & String,File>) -> IO(B5kIoRes<Unit>):
  match r:
    case Done{f}: k(f)
    case Fail{(22,_)}: IO.bind(Result<&1,&1,U32 & String,File>,B5kIoRes<Unit>,
      File.open(path,"w"),r2 => b5k_opened(Unit,path,k,r2))
    case Fail{(_,msg)}: IO.pure(B5kIoRes<Unit>,B5kErr{"open failed: " ++ path ++ ": " ++ msg})
def b5k_open_exec(+path: String,k: File -> IO(B5kIoRes<Unit>)) -> IO(B5kIoRes<Unit>):
  IO.bind(Result<&1,&1,U32 & String,File>,B5kIoRes<Unit>,File.open(path,"wx"),r =>
    b5k_open_exec_k(path,k,r))
def b5k_write_exec_k(ok: Bool,err: String,+path: String,hdr: List<&2,U32>,
  seg0: List<&2,LdPlaced>,gap: U32,seg1: List<&2,LdPlaced>,+syms: RaVec<RaVec<LdSym>>,
  +vmap: RaVec<U32>,+gmap: RaVec<List<&2,StrEnt>>) -> IO(B5kIoRes<Unit>):
  match ok:
    case False{}: IO.pure(B5kIoRes<Unit>,B5kErr{err})
    case True{}: b5k_open_exec(path,f => b5k_write_ld_bs(path,f,hdr,f1 =>
      b5k_write_ld_secs(seg0,path,f1,syms,vmap,gmap,f2 => b5k_write_ld_z(path,f2,gap,f3 =>
      b5k_write_ld_secs(seg1,path,f3,syms,vmap,gmap,f4 => b5k_close_res(Unit,f4,B5kOk{Unit{}}))))))
def b5k_write_exec_plan(+path: String,plan: LdPlan) -> IO(B5kIoRes<Unit>):
  LdPlan{+err,hdr,seg0,gap,seg1,syms,vmap,gmap} = plan
  b5k_write_exec_k(String.is_empty(err),err,path,hdr,seg0,gap,seg1,syms,vmap,gmap)
def b5k_write_str(+path: String,txt: String) -> IO(B5kIoRes<Unit>):
  IO.bind(Result<&1,&1,U32 & String,File>,B5kIoRes<Unit>,File.open(path,"w"),r =>
    b5k_opened(Unit,path,f => IO.bind(File & Result<&1,&1,U32 & String,Unit>,B5kIoRes<Unit>,
    File.write(f,txt),r1 => b5k_write_step(path,r1,f1 => b5k_close_res(Unit,f1,B5kOk{Unit{}}))),r))
type StemMap is Data:
  StemMap{al: String,st: String}
def b5k_rw_sname_one(stems: List<&2,StemMap>,+s: String) -> String:
  match stems:
    case Nil{}: s
    case Con{StemMap{+al,+st},t}: opt_if(String,String.starts_with(s,al),_ => st ++
      String.drop(s,String.length(al)),_ => b5k_rw_sname_one(t,s))
def b5k_compile_lower(opt_lvl: U32,stems: List<&2,StemMap>,lr: LowerRes) -> B5kIoRes<ElfOut>:
  match lr:
    case LowerRes{False{},err,_}: B5kErr{err}
    case LowerRes{True{},_,IrProg{fns,ctors,stats,mfid,mpure,effs,sdesc,snames}}:
      snames2 = opt_mapl(~String,~List<&2,StemMap>,~String, ~(st => s => b5k_rw_sname_one(st,s)),
        stems,snames)
      B5kOk{b5k_emit_elf_stream(U32.is_ge(opt_lvl,2),IrProg{fns,ctors,stats,mfid,mpure,effs, sdesc,
        snames2})}
def b5k_io_bind(-A: Data,res: B5kIoRes<A>,k: A -> IO(Unit)) -> IO(Unit):
  match res:
    case B5kErr{msg}: b5k_die(msg)
    case B5kOk{v}: k(v)
def b5k_if_io(cond: Bool,thn: Unit -> IO(Unit),els: Unit -> IO(Unit)) -> IO(Unit):
  match cond:
    case True{}: thn(Unit{})
    case False{}: els(Unit{})
type B5kCfg is Data:
  B5kCfg{opt_lvl: U32,chk: Bool,is_man: Bool,is_exe: Bool,out_path: String,bcache: String,
    rt_path: String,argv0: String}
def b5k_link_objs(+out_path: String,objs: List<&2,LdObj>) -> IO(Unit):
  IO.bind(B5kIoRes<Unit>,Unit,b5k_write_exec_plan(out_path,ld_make_plan(objs)),r =>
    b5k_io_bind(Unit,r,_ => IO.pure(Unit,Unit{})))
def b5k_run_res(cfg: B5kCfg,res: B5kIoRes<ElfOut>) -> IO(Unit):
  B5kCfg{_,chk,_,is_exe,+out_path,_,rt_path,argv0} = cfg
  b5k_io_bind(ElfOut,res,+out => b5k_if_io(chk,_ =>
    IO.print("CHECK OK (bend5k 1-pass: scope, arity, affine, head-types; " ++
    "no BendTT kernel proof)"),_ => b5k_if_io(is_exe,_ =>
    IO.bind(B5kIoRes<LdObj>,Unit,b5k_read_rt(argv0,rt_path),rr =>
    b5k_io_bind(LdObj,rr,rt_obj => b5k_link_objs(out_path,[elf_out_to_obj(out),rt_obj]))),_ =>
    IO.bind(B5kIoRes<Unit>,Unit,b5k_write_elf(out_path,out),r =>
    b5k_io_bind(Unit,r,_ => IO.pure(Unit,Unit{}))))))
# Local Relative Multi-File Import Loader (./ and ../)
type ImpReq is Data:
  ImpReq{dir: String,rel: String,alias: String}
type RemapTab is Data:
  RemapTab{syms: SymTab,rmap: RaVec<Maybe<&2,U32>>,crmap: RaVec<Maybe<&2,U32>>}
def b5k_stem_of(rel: String) -> String:
  +base = b5k_slash(True{},String.reverse(rel),SNil{})
  Bool.pick(String,String.ends_with(base,".bend"), String.reverse(String.drop(String.reverse(base),
    5n)),base)
def b5k_take_word(s: String,stop: Bool,prev: Char,+acc: String) -> StrScan:
  match s stop:
    case rest True{}: StrScan{String.reverse(acc),SCon{prev,rest},True{}}
    case SNil{} False{}: StrScan{String.reverse(acc),SNil{},True{}}
    case SCon{Chr{+u},t} False{}:
      +ws = lex_is_sp(u)
      b5k_take_word(t,ws,Chr{u},Bool.pick(String,ws,acc,SCon{Chr{u},acc}))
def b5k_skip_line(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{Chr{10},t}: t
    case SCon{_,t}: b5k_skip_line(t)
def b5k_scan_fst(r: StrScan) -> String:
  StrScan{a,_,_} = r
  a
def b5k_skip_sp(s: String) -> String:
  match s:
    case SCon{Chr{32},t}: b5k_skip_sp(t)
    case SCon{Chr{9},t}: b5k_skip_sp(t)
    case other: other
def b5k_imp_line(+dir: String,r1: StrScan,+acc: List<&2,ImpReq>) -> List<&2,ImpReq>:
  StrScan{+rel,+rest,_} = r1
  is_base = Bool.and(String.eq(rel,"Base"),Bool.not(String.starts_with(rest," as ")))
  alias = opt_if(String,String.starts_with(rest," as "),_ =>
    b5k_scan_fst(b5k_take_word(b5k_skip_sp(String.drop(rest,4n)),False{},Chr{0},SNil{})),_ =>
    b5k_stem_of(rel))
  opt_if(List<&2,ImpReq>,is_base,_ => acc,_ => Con{ImpReq{dir,rel,alias},acc})
def b5k_has_base_go(fuel: Nat,+s: String) -> Bool:
  match fuel s:
    case 0n _: False{}
    case _ SNil{}: False{}
    case 1n+p _:
      hit = Bool.and(String.starts_with(s,"import "),
        String.eq(b5k_scan_fst(b5k_take_word(b5k_skip_sp(String.drop(s,7n)),False{},Chr{0},
        SNil{})),"Base"))
      opt_if(Bool,hit,_ => True{},_ => b5k_has_base_go(p,b5k_skip_line(s)))
def b5k_scan_imp_go(fuel: Nat,+dir: String,+s: String,+acc: List<&2, ImpReq>) -> List<&2,ImpReq>:
  match fuel s:
    case 0n _: b5k_list_rev(ImpReq,acc)
    case _ SNil{}: b5k_list_rev(ImpReq,acc)
    case 1n+p _:
      b5k_scan_imp_go(p,dir,b5k_skip_line(s),opt_if(List<&2,ImpReq>,
        String.starts_with(s,"import "),_ => b5k_imp_line(dir,
        b5k_take_word(b5k_skip_sp(String.drop(s,7n)),False{},Chr{0},SNil{}),acc),_ => acc))
def b5k_rm_add_k(is_c: Bool,old: U32,rmap: RaVec<Maybe<&2,U32>>,crmap: RaVec<Maybe<&2,U32>>,
  sr: SymRes) -> RemapTab:
  match is_c sr:
    case True{} SymRes{syms2,nid}: RemapTab{syms2,rmap,ct_set(U32,crmap,old,nid)}
    case False{} SymRes{syms2,nid}: RemapTab{syms2,ct_set(U32,rmap,old,nid),crmap}
def b5k_rm_add(is_c: Bool,rt: RemapTab,+alias: String,+old: U32) -> RemapTab:
  RemapTab{+syms,rmap,crmap} = rt
  b5k_rm_add_k(is_c,old,rmap,crmap,symtab_intern(syms,alias ++ "." ++ symtab_name(syms,old)))
def b5k_law_sym(l: LawDef) -> U32:
  LawDef{s,_,_} = l
  s
def b5k_rm_fold(~A: Data,~get_s: A -> U32,+is_c: Bool,xs: List<&2,A>,+alias: String,
  rt: RemapTab) -> RemapTab:
  match xs:
    case Nil{}: rt
    case Con{h,t}: b5k_rm_fold(~A,~get_s,is_c,t,alias,b5k_rm_add(is_c,rt,alias,get_s(h)))
def b5k_rm_types(ts: List<&2,TypeDef>,+alias: String,rt: RemapTab) -> RemapTab:
  match ts:
    case Nil{}: rt
    case Con{TypeDef{tsym,_,_,cs},t}: b5k_rm_types(t,alias,
      b5k_rm_fold(~CtorDef,~chk_cd_sym,True{},cs,alias, b5k_rm_add(False{},rt,alias,tsym)))
def b5k_rm_sym(rmap: RaVec<Maybe<&2,U32>>,+s: U32) -> U32:
  Maybe.default(&2,U32,ct_get(U32,rmap,s),s)
def b5k_cons_plist(h: Pat,p: Pat) -> Pat:
  match p:
    case PList{t}: PList{Con{h,t}}
    case _: PList{Con{h,Nil{}}}
def b5k_un_plist(p: Pat) -> List<&2,Pat>:
  match p:
    case PList{ps}: ps
    case _: Nil{}
def b5k_rm_pat(+fuel: Nat,+rmap: RaVec<Maybe<&2,U32>>,p: Pat) -> Pat:
  match fuel p:
    case 0n x: x
    case 1n++f PPair{a,b}: PPair{b5k_rm_pat(f,rmap,a),b5k_rm_pat(f,rmap,b)}
    case 1n++f PCtr{s,fs}: PCtr{b5k_rm_sym(rmap,s),b5k_un_plist(b5k_rm_pat(f,rmap,PList{fs}))}
    case 1n++f PList{Con{h,t}}: b5k_cons_plist(b5k_rm_pat(f,rmap,h),b5k_rm_pat(f,rmap,PList{t}))
    case _ x: x
def b5k_pat_syms(+fuel: Nat,ps: List<&2,Pat>,acc: List<&2,U32>) -> List<&2,U32>:
  match fuel ps:
    case 0n _: acc
    case _ Nil{}: acc
    case 1n+f Con{PVar{s,_},t}: b5k_pat_syms(f,t,Con{s,acc})
    case 1n+f Con{PCtr{_,fs},t}: b5k_pat_syms(f,b5k_list_app(Pat,fs,t),acc)
    case 1n+f Con{PPair{a,b},t}: b5k_pat_syms(f,Con{a,Con{b,t}},acc)
    case 1n+f Con{PList{es},t}: b5k_pat_syms(f,b5k_list_app(Pat,es,t),acc)
    case 1n+f Con{_,t}: b5k_pat_syms(f,t,acc)
def b5k_pm_syms(ps: List<&2,Param>,acc: List<&2,U32>) -> List<&2,U32>:
  match ps:
    case Nil{}: acc
    case Con{Param{s,_,_,_},t}: Con{s,b5k_pm_syms(t,acc)}
def b5k_cons_list(h: Expr,e: Expr) -> Expr:
  match e:
    case EList{t}: EList{Con{h,t}}
    case _: EList{Con{h,Nil{}}}
def b5k_un_list(e: Expr) -> List<&2,Expr>:
  match e:
    case EList{es}: es
    case _: Nil{}
def b5k_cons_lam(p: Param,e: Expr) -> Expr:
  match e:
    case ELam{ps,b}: ELam{Con{p,ps},b}
    case b: ELam{Con{p,Nil{}},b}
def b5k_un_lam(e: Expr) -> List<&2,Param>:
  match e:
    case ELam{ps,_}: ps
    case _: Nil{}
def b5k_cons_mat(c: Case,e: Expr) -> Expr:
  match e:
    case EMat{sc,cs}: EMat{sc,Con{c,cs}}
    case _: EMat{Nil{},Con{c,Nil{}}}
def b5k_cons_do(s: Stmt,e: Expr) -> Expr:
  match e:
    case EDo{ss}: EDo{Con{s,ss}}
    case _: EDo{Con{s,Nil{}}}
def b5k_rm_e(+fuel: Nat,+rm: RaVec<Maybe<&2,U32>>,+cm: RaVec<Maybe<&2,U32>>,+bd: List<&2,U32>,
  e: Expr) -> Expr:
  match fuel e:
    case 0n x: x
    case 1n+_ EVar{+s}: EVar{u32_sel(b5k_chk_u32_mem(bd,s),s,b5k_rm_sym(rm,s))}
    case 1n+_ ERef{s}: ERef{b5k_rm_sym(cm,s)}
    case 1n++f EApp{fn,args}:
      EApp{b5k_rm_e(f,rm,cm,bd,fn),b5k_un_list(b5k_rm_e(f,rm,cm,bd,EList{args}))}
    case 1n++f ELam{Nil{},body}: ELam{Nil{},b5k_rm_e(f,rm,cm,bd,body)}
    case 1n++f ELam{Con{Param{+s,ty,er,dp},ps},body}:
      b5k_cons_lam(Param{s,opt_maybe(Expr,Maybe<&2,Expr>,ty,_ => None{},x =>
        Some{b5k_rm_e(f,rm,cm,bd,x)}),er,dp},b5k_rm_e(f,rm,cm,Con{s,bd},ELam{ps,body}))
    case 1n++f ELet{+pat,val,body}: ELet{b5k_rm_pat(64n,cm,pat),b5k_rm_e(f,rm,cm,bd,val),
      b5k_rm_e(f,rm,cm,b5k_pat_syms(32n,[pat],bd),body)}
    case 1n++f EMat{sc,Nil{}}: EMat{b5k_un_list(b5k_rm_e(f,rm,cm,bd,EList{sc})),Nil{}}
    case 1n++f EMat{sc,Con{Case{+pats,body},cs}}:
      b5k_cons_mat(Case{b5k_un_plist(b5k_rm_pat(64n,cm,PList{pats})),
        b5k_rm_e(f,rm,cm,b5k_pat_syms(32n,pats,bd),body)}, b5k_rm_e(f,rm,cm,bd,EMat{sc,cs}))
    case 1n++f ECtr{s,fs}: ECtr{b5k_rm_sym(cm,s),b5k_un_list(b5k_rm_e(f,rm,cm,bd,EList{fs}))}
    case 1n++f EAnn{v,ty}: EAnn{b5k_rm_e(f,rm,cm,bd,v),b5k_rm_e(f,rm,cm,bd,ty)}
    case 1n++f EAll{Param{+s,ty,er,dp},body}:
      EAll{Param{s,opt_maybe(Expr,Maybe<&2,Expr>,ty,_ => None{},x => Some{b5k_rm_e(f,rm,cm,bd,x)}),
        er,dp},b5k_rm_e(f,rm,cm,Con{s,bd},body)}
    case 1n++f EEq{a,b}: EEq{b5k_rm_e(f,rm,cm,bd,a),b5k_rm_e(f,rm,cm,bd,b)}
    case 1n++f EArrNew{es}: EArrNew{b5k_un_list(b5k_rm_e(f,rm,cm,bd,EList{es}))}
    case 1n++f EArrGet{a,i}: EArrGet{b5k_rm_e(f,rm,cm,bd,a),b5k_rm_e(f,rm,cm,bd,i)}
    case 1n++f EArrSet{a,i,v}:
      EArrSet{b5k_rm_e(f,rm,cm,bd,a),b5k_rm_e(f,rm,cm,bd,i),b5k_rm_e(f,rm,cm,bd,v)}
    case 1n++f EOp{op,a,b}: EOp{op,b5k_rm_e(f,rm,cm,bd,a),b5k_rm_e(f,rm,cm,bd,b)}
    case 1n++f EUnOp{op,a}: EUnOp{op,b5k_rm_e(f,rm,cm,bd,a)}
    case 1n++f EIf{c,t,el}:
      EIf{b5k_rm_e(f,rm,cm,bd,c),b5k_rm_e(f,rm,cm,bd,t),b5k_rm_e(f,rm,cm,bd,el)}
    case 1n++f EDo{Con{StBind{+p,v},ss}}: b5k_cons_do(StBind{b5k_rm_pat(64n,cm,p),
      b5k_rm_e(f,rm,cm,bd,v)}, b5k_rm_e(f,rm,cm,b5k_pat_syms(32n,[p],bd),EDo{ss}))
    case 1n++f EDo{Con{StLet{+p,v},ss}}: b5k_cons_do(StLet{b5k_rm_pat(64n,cm,p),
      b5k_rm_e(f,rm,cm,bd,v)}, b5k_rm_e(f,rm,cm,b5k_pat_syms(32n,[p],bd),EDo{ss}))
    case 1n++f EDo{Con{StExpr{v},ss}}:
      b5k_cons_do(StExpr{b5k_rm_e(f,rm,cm,bd,v)},b5k_rm_e(f,rm,cm,bd,EDo{ss}))
    case 1n++f EDo{Con{StRet{v},ss}}:
      b5k_cons_do(StRet{b5k_rm_e(f,rm,cm,bd,v)},b5k_rm_e(f,rm,cm,bd,EDo{ss}))
    case 1n++f EPair{a,b}: EPair{b5k_rm_e(f,rm,cm,bd,a),b5k_rm_e(f,rm,cm,bd,b)}
    case 1n++f EList{Con{h,t}}: b5k_cons_list(b5k_rm_e(f,rm,cm,bd,h),b5k_rm_e(f,rm,cm,bd,EList{t}))
    case 1n+_ x: x
def b5k_rm_ps(rmap: RaVec<Maybe<&2,U32>>,crmap: RaVec<Maybe<&2,U32>>,bnd: List<&2,U32>, ps: List<&2,
  Param>) -> List<&2,Param>: b5k_un_lam(b5k_rm_e(128n,rmap,crmap,bnd,ELam{ps,EHole{}}))
def b5k_rm_ctor_defs(+rmap: RaVec<Maybe<&2,U32>>,+crmap: RaVec<Maybe<&2,U32>>,+bnd: List<&2, U32>,
  cs: List<&2,CtorDef>) -> List<&2,CtorDef>:
  match cs:
    case Nil{}: Nil{}
    case Con{CtorDef{s,cid,fs},t}: Con{CtorDef{b5k_rm_sym(crmap,s),cid,
      b5k_rm_ps(rmap,crmap,bnd,fs)}, b5k_rm_ctor_defs(rmap,crmap,bnd,t)}
def b5k_rm_type_defs(+rm: RaVec<Maybe<&2,U32>>,+crm: RaVec<Maybe<&2,U32>>,ts: List<&2,
  TypeDef>) -> List<&2,TypeDef>:
  match ts:
    case Nil{}: Nil{}
    case Con{TypeDef{s,+ps,is_d,cs},t}: Con{TypeDef{b5k_rm_sym(rm,s),b5k_rm_ps(rm,crm,Nil{},ps),
      is_d, b5k_rm_ctor_defs(rm,crm,b5k_pm_syms(ps,Nil{}),cs)},b5k_rm_type_defs(rm,crm,t)}
def b5k_rm_def_list(+rm: RaVec<Maybe<&2,U32>>,+crm: RaVec<Maybe<&2,U32>>,ds: List<&2,
  Def>) -> List<&2,Def>:
  match ds:
    case Nil{}: Nil{}
    case Con{Def{s,+ps,ret,body,is_i,ip},t}:
      +bnd = b5k_pm_syms(ps,Nil{})
      Con{Def{b5k_rm_sym(rm,s),b5k_rm_ps(rm,crm,Nil{},ps),
        opt_maybe(Expr,Maybe<&2,Expr>,ret,_ => None{},x => Some{b5k_rm_e(128n,rm,crm,bnd,x)}),
        b5k_rm_e(U32.to_nat(512),rm,crm,bnd,body),is_i, ip},b5k_rm_def_list(rm,crm,t)}
def b5k_rm_law_list(+rm: RaVec<Maybe<&2,U32>>,+crm: RaVec<Maybe<&2,U32>>,ls: List<&2,
  LawDef>) -> List<&2,LawDef>:
  match ls:
    case Nil{}: Nil{}
    case Con{LawDef{s,+ps,ret},t}: Con{LawDef{b5k_rm_sym(rm,s),b5k_rm_ps(rm,crm,Nil{},ps),
      b5k_rm_e(128n,rm,crm,b5k_pm_syms(ps,Nil{}),ret)},b5k_rm_law_list(rm,crm,t)}
def b5k_merge_imp_k(its: List<&2,TypeDef>,ids: List<&2,Def>,ils: List<&2,LawDef>,mts: List<&2,
  TypeDef>,mds: List<&2,Def>,mls: List<&2,LawDef>,rt: RemapTab) -> Book:
  RemapTab{syms3,+rmap,+crmap} = rt
  Book{b5k_list_app(TypeDef,b5k_rm_type_defs(rmap,crmap,its),mts),
    b5k_list_app(Def,b5k_rm_def_list(rmap,crmap,ids),mds),
    b5k_list_app(LawDef,b5k_rm_law_list(rmap,crmap,ils),mls),syms3}
def b5k_merge_imp_book(+alias: String,imp_bk: Book,main_bk: Book) -> Book:
  Book{+its,+ids,+ils,syms2} = imp_bk
  Book{mts,mds,mls,_} = main_bk
  rt0 = b5k_rm_types(its,alias,RemapTab{syms2,RVEmpty{},RVEmpty{}})
  rt1 = b5k_rm_fold(~Def,~chk_def_sym,False{},ids,alias,rt0)
  b5k_merge_imp_k(its,ids,ils,mts,mds,mls,b5k_rm_fold(~LawDef,~b5k_law_sym,False{},ils, alias,rt1))
def b5k_parse_bind(pr: ParseRes,k: Book -> IO(Unit)) -> IO(Unit):
  match pr:
    case ParseRes{False{},err,_}: b5k_die(err)
    case ParseRes{True{},_,bk}: k(bk)
def b5k_book_syms(bk: Book) -> SymTab:
  Book{_,_,_,syms} = bk
  syms
def b5k_any_pre(~A: Data,~get_s: A -> U32,+syms: SymTab,xs: List<&2,A>,+pre: String) -> Bool:
  match xs:
    case Nil{}: False{}
    case Con{h,t}:
      Bool.or(String.starts_with(symtab_name(syms,get_s(h)),pre), b5k_any_pre(~A,~get_s,syms,t,pre))
def b5k_bk_has_prefix(bk: Book,+pre: String) -> Bool:
  Book{ts,ds,ls,+syms} = bk
  Bool.or(b5k_any_pre(~TypeDef,~chv,syms,ts,pre),Bool.or(b5k_any_pre(~Def,~chk_def_sym,syms, ds,
    pre),b5k_any_pre(~LawDef,~b5k_law_sym,syms,ls,pre)))
def b5k_imp_full(+dir: String,+rel: String) -> String:
  Bool.pick(String,String.starts_with(rel,"/"),rel,dir ++ rel)
def b5k_check_top_imps(+has_base: Bool,reqs: List<&2,ImpReq>,+seen_al: List<&2,String>,
  +bk: Book) -> String:
  match reqs:
    case Nil{}: ""
    case Con{ImpReq{_,+rel,+alias},rest}:
      bad_ext = Bool.not(String.ends_with(rel,".bend"))
      bad_dup = b5k_chk_str_match(False{},seen_al,alias)
      bad_col = b5k_bk_has_prefix(bk,alias ++ ".")
      Bool.pick(String,bad_ext,"import: expected a .bend file: " ++ rel,
        Bool.pick(String,bad_dup,"import: duplicate alias: " ++ alias,
        Bool.pick(String,bad_col,"import: declaration collides with alias: " ++ alias,
        b5k_check_top_imps(has_base,rest,Con{alias,seen_al},bk))))
def b5k_check_base_shadow_defs(+syms: SymTab,+no_nat: Bool,+no_u32: Bool,ds: List<&2,
  Def>) -> String:
  match ds:
    case Nil{}: ""
    case Con{Def{s,_,_,_,_,_},t}:
      +nm = symtab_name(syms,s)
      hit = Bool.or(Bool.and(no_u32,String.eq(nm,"U32")),
        Bool.and(no_nat,Bool.or(String.eq(nm,"Nat.add"),
        Bool.or(String.eq(nm,"Nat.sub"),String.eq(nm,"Nat.mul")))))
      opt_if(String,hit,_ => "check: duplicate declaration: " ++ nm,_ =>
        b5k_check_base_shadow_defs(syms,no_nat,no_u32,t))
def b5k_check_base_shadow(has_base: Bool,bk: Book) -> String:
  match has_base bk:
    case False{} _: ""
    case True{} Book{+ts,ds,_,+syms}: b5k_check_base_shadow_defs(syms,
      Bool.not(b5k_chk_has_tdef(syms,ts,"Nat")), Bool.not(b5k_chk_has_tdef(syms,ts,"U32")),ds)
def b5k_check_alias_shadow_defs(+msyms: SymTab,+syms: SymTab,+ts: List<&2,TypeDef>,ds: List<&2,
  Def>) -> String:
  match ds:
    case Nil{}: ""
    case Con{Def{s,_,_,_,_,_},t}:
      +nm = symtab_name(syms,s)
      bad = Bool.and(b5k_chk_is_some(U32,symtab_lookup(msyms,nm)),
        b5k_chk_is_reserved_def(syms,ts,nm))
      Bool.pick(String,bad,"import: alias shadows Base declaration: " ++ nm,
        b5k_check_alias_shadow_defs(msyms,syms,ts,t))
def b5k_check_alias_shadow(msyms: SymTab,bk: Book) -> String:
  Book{ts,ds,_,syms} = bk
  b5k_check_alias_shadow_defs(msyms,syms,ts,ds)
def b5k_rebuild_cache(+cfg: B5kCfg,+stems: List<&2,StemMap>,+book: Book) -> IO(Unit):
  B5kCfg{opt_lvl,_,_,_,_,bcache,_,_} = cfg
  +tab = pre_build_tab()
  IO.bind(B5kIoRes<Unit>,Unit,b5k_write_str(bcache,pre_serialize_tab(tab)),_ =>
    b5k_run_res(cfg,b5k_compile_lower(opt_lvl,stems,
    b5k_lower_with_pre(book,pre_select_src(tab,b5k_book_syms(book))))))
def b5k_run_cached(+cfg: B5kCfg,+stems: List<&2,StemMap>,+book: Book,
  res: B5kIoRes<String>) -> IO(Unit):
  match cfg res:
    case B5kCfg{opt_lvl,_,_,_,_,_,_,_} B5kOk{+ctxt}:
      b5k_if_io(String.starts_with(ctxt,"B5K_BASE_CACHE_V1\n"),_ =>
        b5k_run_res(cfg,b5k_compile_lower(opt_lvl,stems,
        b5k_lower_with_pre(book,pre_select_src(pre_deserialize_tab(b5k_clone(ctxt)),
        b5k_book_syms(book))))),_ => b5k_rebuild_cache(cfg,stems,book))
    case _ B5kErr{_}: b5k_rebuild_cache(cfg,stems,book)
def b5k_finish_book(+cfg: B5kCfg,+stems: List<&2,StemMap>,cr: CheckRes) -> IO(Unit):
  match cfg cr:
    case _ CheckRes{False{},err,_}: b5k_die(err)
    case B5kCfg{_,True{},_,_,_,_,_,_} CheckRes{True{},_,_}:
      b5k_run_res(cfg,B5kOk{ElfOut{bb_new(),0,Nil{},0,Nil{}}})
    case B5kCfg{opt_lvl,False{},_,_,_,+bcache,_,_} CheckRes{True{},_,+book}:
      b5k_if_io(String.is_empty(bcache),_ =>
        b5k_run_res(cfg,b5k_compile_lower(opt_lvl,stems,b5k_lower(book))),_ =>
        IO.bind(B5kIoRes<String>,Unit,b5k_read_file(bcache),r =>
        b5k_run_cached(cfg,stems,book,r)))
def b5k_load_imports(fuel: Nat,reqs: List<&2,ImpReq>,+seen: List<&2,String>,+stems: List<&2,
  StemMap>,+bk: Book,+has_base: Bool,+cfg: B5kCfg) -> IO(Unit):
  match fuel reqs:
    case 0n _: b5k_finish_book(cfg,stems,b5k_check_ex(has_base,bk))
    case _ Nil{}: b5k_finish_book(cfg,stems,b5k_check_ex(has_base,bk))
    case 1n++p Con{ImpReq{dir,+rel,+alias},+rest}:
      +full = b5k_imp_full(dir,rel)
      b5k_if_io(Bool.not(String.ends_with(rel,".bend")),_ =>
        b5k_die("import: expected a .bend file: " ++ rel),_ =>
        b5k_if_io(b5k_chk_str_match(False{},seen,alias),_ =>
        b5k_load_imports(p,rest,seen,stems,bk,has_base,cfg),_ =>
        IO.bind(B5kIoRes<String>,Unit,b5k_read_file(full),r =>
        b5k_io_bind(String,r,+src => b5k_parse_bind(b5k_parse(b5k_clone(src),b5k_book_syms(bk)),
        +imp_bk => b5k_if_io(String.is_empty(b5k_check_base_shadow(b5k_has_base_go(U32.to_nat(2048),
        src),imp_bk)),_ => b5k_if_io(String.is_empty(b5k_check_alias_shadow(b5k_book_syms(bk),
        b5k_merge_imp_book(alias,imp_bk,Book{Nil{},Nil{},Nil{},b5k_book_syms(imp_bk)}))),_ =>
        b5k_load_imports(p,b5k_list_app(ImpReq,b5k_scan_imp_go(U32.to_nat(2048),b5k_dir_of(full),
        b5k_clone(src),Nil{}),rest),Con{alias,seen},Con{StemMap{alias ++ ".",b5k_stem_of(rel) ++
        "."},stems},b5k_merge_imp_book(alias,imp_bk,bk),
        Bool.or(has_base,b5k_has_base_go(U32.to_nat(2048),src)),cfg),_ =>
        b5k_die("import: alias shadows Base declaration: " ++ alias)),_ =>
        b5k_die(b5k_check_base_shadow(b5k_has_base_go(U32.to_nat(2048),src),imp_bk))))))))
def b5k_run_src_k(cfg: B5kCfg,+reqs: List<&2,ImpReq>,+has_base: Bool,+bk: Book) -> IO(Unit):
  +berr = b5k_check_base_shadow(has_base,bk)
  +ierr = Bool.pick(String,String.is_empty(berr),b5k_check_top_imps(has_base,reqs,Nil{},bk),berr)
  b5k_if_io(String.is_empty(ierr),_ => b5k_load_imports(32n,reqs,Nil{},Nil{},bk,has_base,cfg),_ =>
    b5k_die(ierr))
def b5k_run_src(cfg: B5kCfg,src_path: String,+src2: String) -> IO(Unit):
  has_base = b5k_has_base_go(U32.to_nat(2048),src2)
  b5k_parse_bind(b5k_parse(src2,symtab_new()),bk => b5k_run_src_k(cfg,
    b5k_scan_imp_go(U32.to_nat(2048),b5k_dir_of(src_path),src2,Nil{}),has_base,bk))
# Native Multi-File Manifest Loader (0 Python bundler, O(N) reverse-fold concat)
def b5k_man_line(+dir: String,s: String,acc: List<&2,String>) -> List<&2,String>:
  match s:
    case SNil{}: acc
    case SCon{Chr{10},_}: acc
    case SCon{Chr{13},_}: acc
    case SCon{Chr{35},_}: acc
    case other: Con{b5k_imp_full(dir,b5k_scan_fst(b5k_take_word(other,False{},Chr{0},SNil{}))),acc}
def b5k_scan_man(fuel: Nat,+dir: String,+s: String,acc: List<&2,String>) -> List<&2,String>:
  match fuel s:
    case 0n _: acc
    case _ SNil{}: acc
    case 1n+p _: b5k_scan_man(p,dir,b5k_skip_line(s),b5k_man_line(dir,b5k_skip_sp(s),acc))
def b5k_load_man(cfg: B5kCfg,+man_path: String,paths: List<&2,String>,+acc: String) -> IO(Unit):
  match paths:
    case Nil{}:
      src = Bool.pick(String,b5k_has_base_go(64n,acc),acc,"import Base\n" ++ acc)
      b5k_run_src(cfg,man_path,src)
    case Con{p,rest}: IO.bind(B5kIoRes<String>,Unit,b5k_read_file(p),r =>
      b5k_io_bind(String,r,s => b5k_load_man(cfg,man_path,rest,
      pre_srev_app(String.reverse(s),SCon{Chr{10},acc}))))
def b5k_run_man_k(cfg: B5kCfg,+man_path: String,paths: List<&2,String>) -> IO(Unit):
  match paths:
    case Nil{}: b5k_die("manifest: no modules listed: " ++ man_path)
    case xs: b5k_load_man(cfg,man_path,xs,SNil{})
def b5k_run_driver_k(+cfg: B5kCfg,+src_path: String,+s: String) -> IO(Unit):
  match cfg:
    case B5kCfg{_,_,True{},_,_,_,_,_}: b5k_run_man_k(cfg,src_path,
      b5k_scan_man(U32.to_nat(256),b5k_dir_of(src_path),s,Nil{}))
    case B5kCfg{_,_,False{},_,_,_,_,_}: b5k_run_src(cfg,src_path,s)
def b5k_run_driver(cfg: B5kCfg,+src_path: String) -> IO(Unit):
  IO.bind(B5kIoRes<String>,Unit,b5k_read_file(src_path),r =>
    b5k_io_bind(String,r,src => b5k_run_driver_k(cfg,src_path,b5k_clone(src))))
type B5kCli is Data:
  B5kCli{opt_lvl: U32,chk: Bool,is_man: Bool,mode: U32,bcache: String,rt: String,out: String,
    pos: List<&2,String>}
def b5k_disp_link(out_empty: Bool,out: String,pos: List<&2,String>) -> IO(Unit):
  match out_empty pos:
    case False{} Con{h,t}:
      IO.bind(B5kIoRes<List<&2,LdObj>>,Unit,b5k_read_objs(Con{h,t},Nil{}),r =>
        b5k_io_bind(List<&2,LdObj>,r,objs => b5k_link_objs(out,objs)))
    case _ _: b5k_usage()
def b5k_disp_cmp(argv0: String,opt_lvl: U32,chk: Bool,is_man: Bool,is_exe: Bool,bcache: String,
  rt: String,out_empty: Bool,out: String,pos: List<&2,String>) -> IO(Unit):
  match chk out_empty pos:
    case True{} _ Con{a1,Nil{}}:
      b5k_run_driver(B5kCfg{opt_lvl,True{},is_man,False{},"",bcache,rt,argv0},a1)
    case False{} False{} Con{a1,Nil{}}:
      b5k_run_driver(B5kCfg{opt_lvl,False{},is_man,is_exe,out,bcache,rt,argv0},a1)
    case False{} False{} Con{a1,Con{_,Nil{}}}:
      b5k_run_driver(B5kCfg{opt_lvl,False{},is_man,is_exe,out,bcache,rt,argv0},a1)
    case False{} True{} Con{a1,Con{a2,Nil{}}}:
      b5k_run_driver(B5kCfg{opt_lvl,False{},is_man,is_exe,b5k_clone(a2),bcache,rt,argv0},a1)
    case False{} True{} Con{a1,Con{_,Con{a3,Nil{}}}}:
      b5k_run_driver(B5kCfg{opt_lvl,False{},is_man,is_exe,b5k_clone(a3),bcache,rt,argv0},a1)
    case _ _ _: b5k_usage()
def b5k_dispatch_k(argv0: String,opt_lvl: U32,chk: Bool,is_man: Bool,mode: U32,bcache: String,
  rt: String,out_empty: Bool,out: String,pos: List<&2,String>) -> IO(Unit):
  match mode:
    case 2: b5k_disp_link(out_empty,out,pos)
    case m: b5k_disp_cmp(argv0,opt_lvl,chk,is_man,U32.is_eq(m,1),bcache,rt,out_empty,out,pos)
def b5k_dispatch_cli(argv0: String,cli: B5kCli) -> IO(Unit):
  B5kCli{opt_lvl,chk,is_man,mode,bcache,rt,+out,pos_rev} = cli
  b5k_dispatch_k(argv0,opt_lvl,chk,is_man,mode,bcache,rt,String.is_empty(out),out,
    b5k_list_rev(String,pos_rev))
def b5k_flag_1(cli: B5kCli,+s: String) -> Maybe<&2,B5kCli>:
  B5kCli{+o,+c,+m,+md,+bc,+rt,+out,+pos} = cli
  +o2 = u32_sel(U32.is_eq(o,3),3,2)
  opt_if(Maybe<&2,B5kCli>,String.eq(s,"-O2"),_ => Some{B5kCli{o2,c,m,md,bc,rt,out,pos}},_ =>
    opt_if(Maybe<&2,B5kCli>,String.eq(s,"-O0"),_ => Some{B5kCli{0,c,m,md,bc,rt,out,pos}},_ =>
    opt_if(Maybe<&2,B5kCli>,String.eq(s,"--par"),_ => Some{B5kCli{3,c,m,md,bc,rt,out,pos}},_ =>
    opt_if(Maybe<&2,B5kCli>,String.eq(s,"--check-only"),_ =>
    Some{B5kCli{o,True{},m,md,bc,rt,out,pos}},_ =>
    opt_if(Maybe<&2,B5kCli>,String.eq(s,"--manifest"),_ =>
    Some{B5kCli{o,c,True{},md,bc,rt,out,pos}},_ =>
    opt_if(Maybe<&2,B5kCli>,String.eq(s,"--exe"),_ => Some{B5kCli{o,c,m,1,bc,rt,out,pos}},_ =>
    opt_if(Maybe<&2,B5kCli>,String.eq(s,"--link"),_ => Some{B5kCli{o,c,m,2,bc,rt,out,pos}},_ =>
    opt_if(Maybe<&2,B5kCli>,String.eq(s,"-static"),_ => Some{B5kCli{o,c,m,md,bc,rt,out,pos}},_ =>
    None{}))))))))
def b5k_flag_2(cli: B5kCli,+s: String,+v: String) -> Maybe<&2,B5kCli>:
  B5kCli{+o,+c,+m,+md,+bc,+rt,+out,+pos} = cli
  +o2 = u32_sel(U32.is_eq(o,3),3,2)
  opt_if(Maybe<&2,B5kCli>,String.eq(s,"--opt"),_ =>
    Some{B5kCli{u32_sel(String.eq(v,"O2"),o2,0),c,m,md,bc,rt,out,pos}},_ =>
    opt_if(Maybe<&2,B5kCli>,String.eq(s,"--base-cache"),_ => Some{B5kCli{o,c,m,md,v,rt,out,pos}},
    _ => opt_if(Maybe<&2,B5kCli>,String.eq(s,"--rt"),_ => Some{B5kCli{o,c,m,md,bc,v,out,pos}},
    _ => opt_if(Maybe<&2,B5kCli>,String.eq(s,"-o"),_ => Some{B5kCli{o,c,m,md,bc,rt,v,pos}},
    _ => None{}))))
def b5k_cli_pos(cli: B5kCli,s: String) -> B5kCli:
  B5kCli{o,c,m,md,bc,rt,out,pos} = cli
  B5kCli{o,c,m,md,bc,rt,out,Con{s,pos}}
def b5k_un_maybe(-A: Data,-R: Type,m: Maybe<&2,A>,on_n: Unit -> R,on_s: A -> R) -> R:
  match m:
    case None{}: on_n(Unit{})
    case Some{v}: on_s(v)
def b5k_parse_flags(fuel: Nat,+argv0: String,+cli: B5kCli,args: List<&2,String>) -> IO(Unit):
  match fuel args:
    case 0n _: b5k_usage()
    case _ Nil{}: b5k_dispatch_cli(argv0,cli)
    case 1n+_ Con{+s1,Nil{}}:
      b5k_dispatch_cli(argv0,Maybe.default(&2,B5kCli,b5k_flag_1(cli,s1),b5k_cli_pos(cli,s1)))
    case 1n++p Con{+s1,Con{+s2,+more}}:
      +tl: List<&2,String> = Con{s2,more}
      b5k_un_maybe(B5kCli,IO(Unit),b5k_flag_1(cli,s1),_ =>
        b5k_un_maybe(B5kCli,IO(Unit),b5k_flag_2(cli,s1,s2),_ =>
        b5k_parse_flags(p,argv0,b5k_cli_pos(cli,s1),tl),c2 =>
        b5k_parse_flags(p,argv0,c2,more)),c1 => b5k_parse_flags(p,argv0,c1,tl))
def b5k_clone_args(xs: List<String>) -> List<&2,String>:
  match xs:
    case Nil{}: Nil{}
    case Con{s,t}: Con{b5k_clone(s),b5k_clone_args(t)}
def b5k_main_args(argv: List<String>) -> IO(Unit):
  match argv:
    case Nil{}: b5k_usage()
    case Con{a0,rest}: b5k_parse_flags(64n,b5k_clone(a0),
      B5kCli{0,False{},False{},0,"","","",Nil{}},b5k_clone_args(rest))
def main() -> IO(Unit): IO.bind(List<String>,Unit,IO.args(),argv => b5k_main_args(argv))
