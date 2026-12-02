# bend5k/x64.bend — Direct x86-64 Codegen (-O0 Stack-Slot & -O2 RegAlloc, SysV AMD64 + P111 v11102)
# Regs: %rdi=state, %rsi/%rdx/%rcx/%r8/%r9=args0..4, %rax=ret; frame=[saved_callee|state|spills|128B scratch]
def x_gu(vd: Nat, k: U32, m: RaVec<U32>) -> U32: ra_vec_get(U32, vd, 0, k, m)
def x_gb(vd: Nat, k: U32, m: RaVec<Bool>) -> Bool: ra_vec_get(Bool, vd, False{}, k, m)
def x_su(vd: Nat, k: U32, v: U32, m: RaVec<U32>) -> RaVec<U32>: ra_vec_set(U32, vd, k, v, m)
def x_sb(vd: Nat, k: U32, m: RaVec<Bool>) -> RaVec<Bool>: ra_vec_set(Bool, vd, k, True{}, m)
def x_un_mb(-R: Type, mb: Maybe<&2, IrBlock>, kn: U32 -> R, ks: U32 -> List<&2, IrOp> -> IrTerm -> R) -> R:
  match mb:
    case None{}: kn(0)
    case Some{IrBlock{id, ops, tm}}: ks(id, ops, tm)
def em(i: X64Inst, a: List<&2, X64Inst>) -> List<&2, X64Inst>: Con{i, a}
def x_ifi(c: Bool, x: List<&2, X64Inst>, t: List<&2, X64Inst> -> List<&2, X64Inst>,
  f: List<&2, X64Inst> -> List<&2, X64Inst>) -> List<&2, X64Inst>:
  match c:
    case True{}: t(x)
    case False{}: f(x)
def x_sbi(c: Bool, vd: Nat, v: U32, m: RaVec<Bool>) -> RaVec<Bool>: ra_vec_set_if(Bool, vd, c, v, True{}, m)
def x_if1(-A: Data, -B: Data, c: Bool, x: A, t: A -> B, f: A -> B) -> B:
  match c:
    case True{}: t(x)
    case False{}: f(x)
def x_wh(c: Bool, x: List<&2, X64Inst>, f: List<&2, X64Inst> -> List<&2, X64Inst>) -> List<&2, X64Inst>:
  match c:
    case True{}: f(x)
    case False{}: x
type X64Ha is Data:
  X64Ha{ha: U32, dp: U32, mk: U32, sc: Bool}
type X64Bor is Data:
  X64Bor{bpm: U32, bm: RaVec<U32>}
type X64HLut is Data:
  X64HLut{r0: U32, dv0: U32, vs0: List<&2, U32>, r1: U32, dv1: U32, vs1: List<&2, U32>}
def x_hlut_r0(hl: X64HLut) -> U32:
  X64HLut{r0, _, _, _, _, _} = hl
  r0
def x_hlut_r1(hl: X64HLut) -> U32:
  X64HLut{_, _, _, r1, _, _} = hl
  r1
def x_hlut_set_regs(hl: X64HLut, lr0: U32, lr1: U32) -> X64HLut:
  X64HLut{_, dv0, vs0, _, dv1, vs1} = hl
  X64HLut{lr0, dv0, vs0, lr1, dv1, vs1}
type X64HMag is Data:
  X64HMag{m0: U32, r0: U32, m1: U32, r1: U32, t0c: U32, t0t: U32, t0e: U32, t0d: Bool, hl: X64HLut}
type X64R2 is Data:
  X64R2{csm: U32, map: RaVec<U32>, cur_fid: U32, cur_r2: U32, u2p: U32, u2o0: U32, u2o1: U32}
type X64R2Scan is Data:
  X64R2Scan{ret2: RaVec<U32>, u2p: RaVec<U32>}
type X64Meta is Data:
  X64Meta{is_leaf: Bool, hi_used: RaVec<Bool>, is_sc: RaVec<U32>, num_use: RaVec<Bool>, arr_org: RaVec<U32>, ha0: X64Ha,
    ha1: X64Ha, ha2: X64Ha, hax: List<&2, X64Ha>, no_chk: Bool, lbase: U32, cval: RaVec<U32>, cmat: RaVec<Bool>,
    r2: X64R2, hmag: X64HMag, bor: X64Bor}
def x_empty_meta() -> X64Meta:
  X64Meta{False{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, X64Ha{0, 0, 0, False{}}, X64Ha{0, 0, 0, False{}},
    X64Ha{0, 0, 0, False{}}, Nil{}, False{}, 0, RVEmpty{}, RVEmpty{}, X64R2{0, RVEmpty{}, 0, 0, 0, 0, 0},
      X64HMag{0, 0, 0, 0, 0, 0, 0, False{}, X64HLut{0, 0, Nil{}, 0, 0, Nil{}}},
    X64Bor{0, RVEmpty{}}}
type X64Ctx is Data:
  X64Ctx{is_o2: Bool, reg_map: RaVec<U32>, vd: Nat, spill_base: U32, state_disp: U32, mem_reg: U32, mem_disp: U32,
    frame: U32, used_callee: List<&2, U32>, heap_off: U32, meta: X64Meta}
def x_vd(ctx: X64Ctx) -> Nat:
  X64Ctx{_, _, vd, _, _, _, _, _, _, _, _} = ctx
  vd
def x_nm32(ctx: X64Ctx, dst: U32) -> Bool:
  match ctx:
    case X64Ctx{False{}, _, _, _, _, _, _, _, _, _, _}: True{}
    case X64Ctx{True{}, _, vd, _, _, _, _, _, _, _, X64Meta{_, hu, _, _, _, _, _, _, _, _, _, _, _, _, _, _}}:
      x_gb(vd, dst, hu)
def x_sc_tag(ctx: X64Ctx, v: U32) -> U32:
  match ctx:
    case X64Ctx{True{}, _, vd, _, _, _, _, _, _, _, X64Meta{_, _, sc, _, _, _, _, _, _, _, _, _, _, _, _, _}}:
      x_gu(vd, v, sc)
    case _: 0
def x_sc(ctx: X64Ctx, v: U32) -> Bool: (+s = x_sc_tag(ctx, v); Bool.and(U32.is_ge(s, 1), U32.is_le(s, 2)))
def x_is_num_use(ctx: X64Ctx, v: U32) -> Bool:
  match ctx:
    case X64Ctx{True{}, _, vd, _, _, _, _, _, _, _, X64Meta{_, _, _, nu, _, _, _, _, _, _, _, _, _, _, _, _}}:
      x_gb(vd, v, nu)
    case _: False{}
def x_hoist_find_ext(+org: U32, hs: List<&2, X64Ha>) -> X64Ha:
  match hs:
    case Nil{}: X64Ha{0, 0, 0, False{}}
    case Con{X64Ha{+h, dp, mk, sc}, t}:
      Bool.pick(X64Ha, Bool.and(U32.is_ne(h, 0), U32.is_eq(org, h)), X64Ha{h, dp, mk, sc}, x_hoist_find_ext(org, t))
def x_hoist_of(ctx: X64Ctx, a: U32) -> X64Ha:
  match ctx:
    case X64Ctx{True{}, _, vd, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, ao, X64Ha{+h0, dp0, mk0, sc0}, X64Ha{+h1, dp1, mk1, sc1}, X64Ha{+h2, dp2, mk2, sc2}, hax, _,
        _, _, _, _, _, _}}:
      +org = x_gu(vd, a, ao)
      r2 = Bool.pick(X64Ha, Bool.and(U32.is_ne(h2, 0), U32.is_eq(org, h2)), X64Ha{h2, dp2, mk2, sc2},
        x_hoist_find_ext(org, hax))
      Bool.pick(X64Ha, Bool.and(U32.is_ne(h0, 0), U32.is_eq(org, h0)), X64Ha{h0, dp0, mk0, sc0},
        Bool.pick(X64Ha, Bool.and(U32.is_ne(h1, 0), U32.is_eq(org, h1)), X64Ha{h1, dp1, mk1, sc1}, r2))
    case _: X64Ha{0, 0, 0, False{}}
def x_unha(-R: Type, h: X64Ha, k: U32 -> U32 -> Bool -> R) -> R:
  X64Ha{_, dp, mk, sc} = h
  k(dp, mk, sc)
def x_hoist_slot(is_dp: Bool, ctx: X64Ctx, a: U32) -> U32:
  x_unha(U32, x_hoist_of(ctx, a), dp => mk => _ => Bool.pick(U32, is_dp, dp, mk))
def x_no_dp_chk(ctx: X64Ctx) -> Bool:
  X64Ctx{o2, _, _, _, _, _, _, _, _, _, X64Meta{_, _, _, _, _, _, _, _, _, nc, _, _, _, _, _, _}} = ctx
  Bool.and(o2, nc)
def x_cv(+e: U32) -> Bool: Bool.and(U32.is_gt(e, 0), U32.is_lt(e, 4294967295))
def x_const_val(ctx: X64Ctx, consts: RaVec<U32>, +v: U32) -> U32:
  match ctx:
    case X64Ctx{True{}, _, +vd, _, _, _, _, _, _, _, X64Meta{_, _, _, _, _, _, _, _, _, _, _, cv, _, _, _, _}}:
      +lc = x_gu(vd, v, consts)
      +gc = x_gu(vd, v, cv)
      Bool.pick(U32, U32.is_ne(lc, 0), lc, Bool.pick(U32, x_cv(gc), gc, 0))
    case _: 0
def x_skip_const(ctx: X64Ctx, +v: U32) -> Bool:
  match ctx:
    case X64Ctx{True{}, _, +vd, _, _, _, _, _, _, _, X64Meta{_, _, _, _, _, _, _, _, _, _, _, cv, cm, _, _, _}}:
      Bool.and(x_cv(x_gu(vd, v, cv)), Bool.not(x_gb(vd, v, cm)))
    case _: False{}
def x_ctx_csm(ctx: X64Ctx) -> U32:
  X64Ctx{o2, _, _, _, _, _, _, _, _, _,
    X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{csm, _, _, _, _, _, _}, _, _}} = ctx
  Bool.pick(U32, o2, U32.and(csm, 15), 0)
def x_irt(ctx: X64Ctx) -> Bool:
  X64Ctx{o2, _, _, _, _, _, _, _, _, _,
    X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{csm, _, _, _, _, _, _}, _, _}} = ctx
  Bool.and(o2, U32.is_zero(U32.and(csm, 16)))
def x_is_inline_take(ctx: X64Ctx, +cnt: U32) -> Bool:
  X64Ctx{o2, _, _, _, _, _, _, _, _, _,
    X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{csm, _, fid, _, _, _, _}, _, _}} = ctx
  Bool.and(o2,
    Bool.or(Bool.and(U32.is_zero(U32.and(csm, 16)), U32.is_le(cnt, 8)), Bool.and(U32.is_ne(fid, 0), U32.is_le(cnt, 4))))
def x_r2_of(ctx: X64Ctx, +fid: U32) -> U32:
  match ctx:
    case X64Ctx{True{}, _, _, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{_, mp, _, _, _, _, _}, _, _}}:
      Bool.pick(U32, U32.is_lt(fid, 65536), x_gu(8n, fid, mp), 0)
    case _: 0
def x_magic_hreg(ctx: X64Ctx, +m: U32) -> U32:
  match ctx:
    case X64Ctx{True{}, _, _, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, _, X64HMag{m0, +r0, m1, +r1, _, _, _, _, _}, _}}:
      Bool.pick(U32, Bool.and(U32.is_ne(r0, 0), U32.is_eq(m, m0)), r0,
        Bool.pick(U32, Bool.and(U32.is_ne(r1, 0), U32.is_eq(m, m1)), r1, 0))
    case _: 0
def x_uleq(xs: List<&2, U32>, ys: List<&2, U32>) -> Bool:
  match xs ys:
    case Nil{} Nil{}: True{}
    case Con{a, at} Con{b, bt}: Bool.and(U32.is_eq(a, b), x_uleq(at, bt))
    case _ _: False{}
def x_hlut_reg(ctx: X64Ctx, +dv: U32, +vals: List<&2, U32>) -> U32:
  match ctx:
    case X64Ctx{True{}, _, _, _, _, _, _, _, _, _, X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, _,
      X64HMag{_, _, _, _, _, _, _, _, X64HLut{+r0, dv0, vs0, +r1, dv1, vs1}}, _}}:
      Bool.pick(U32, Bool.and(U32.is_ne(r0, 0), Bool.and(U32.is_eq(dv, dv0), x_uleq(vals, vs0))), r0,
        Bool.pick(U32, Bool.and(U32.is_ne(r1, 0), Bool.and(U32.is_eq(dv, dv1), x_uleq(vals, vs1))), r1, 0))
    case _: 0
def x_is_bor(ctx: X64Ctx, v: U32) -> Bool:
  match ctx:
    case X64Ctx{True{}, _, vd, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, X64Bor{+bpm, bm}}}:
      Bool.and(U32.is_ne(bpm, 0), U32.is_ne(U32.and(x_gu(vd, v, bm), bpm), 0))
    case _: False{}
def x_unth(xs: List<&2, U32>, n: Nat) -> U32: low_nth(U32, n, 4294967295, xs)
def x64_heap_off(statics: List<&2, U32>) -> U32: U32.add(51413504,
  U32.and(U32.add(b5k_u32_list_len(statics), 127), U32.sub(0, 128)))
def x_areg(+i: U32) -> U32: Bool.pick(U32, U32.is_eq(i, 0), 6,
  Bool.pick(U32, U32.is_eq(i, 1), 2, Bool.pick(U32, U32.is_eq(i, 2), 1, Bool.pick(U32, U32.is_eq(i, 3), 8, 9))))
def x_cmp_cc(+op: U32) -> U32:
  Bool.pick(U32, U32.is_eq(op, 0), 4,
    Bool.pick(U32, U32.is_eq(op, 1), 5,
      Bool.pick(U32, U32.is_eq(op, 2), 2, Bool.pick(U32, U32.is_eq(op, 3), 6, Bool.pick(U32, U32.is_eq(op, 4), 7, 3)))))
def x64_align16(n: U32) -> U32: U32.and(U32.add(n, 15), U32.sub(0, 16))
def x64_seg_sym(fid: U32) -> String: String.append("p111_seg_", b5k_u32_to_str(fid))
def x64_build_fn_map_go(fns: List<&2, IrFn>, m: RaVec<String>) -> RaVec<String>:
  opt_foldl0(~IrFn, ~RaVec<String>, ~(f => acc => opt_un_fn(RaVec<String>, f,
    fid => name => _ => _ => _ => _ => _ => _ => ra_vec_set(String, 9n, fid, String.append("$direct.", name), acc))),
      fns, m)
def x_lookup_fn_sym(fn_map: RaVec<String>, +fid: U32) -> String:
  ra_vec_get(String, 9n, String.append("$direct.", b5k_u32_to_str(fid)), fid, fn_map)
def x_eif(cond: Bool, inst: X64Inst, +acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  Bool.pick(List<&2, X64Inst>, cond, Con{inst, acc}, acc)
def x_loc(ctx: X64Ctx, v: U32) -> U32:
  match ctx:
    case X64Ctx{False{}, _, _, _, _, _, _, _, _, _, _}: U32.add(100, v)
    case X64Ctx{True{}, rm, vd, _, _, _, _, _, _, _, _}: x_gu(vd, v, rm)
def x_spill_disp(ctx: X64Ctx, loc: U32) -> U32:
  X64Ctx{_, _, _, sb, _, _, _, _, _, _, _} = ctx
  U32.sub(0, U32.add(sb, U32.mul(U32.sub(loc, 100), 8)))
def x_o2(ctx: X64Ctx) -> Bool:
  X64Ctx{o2, _, _, _, _, _, _, _, _, _, _} = ctx
  o2
def x_gpr(loc: U32) -> Bool: U32.is_lt(loc, 20)
def x_xmm(+loc: U32) -> Bool: Bool.and(U32.is_ge(loc, 20), U32.is_lt(loc, 100))
def x_gpro(+loc: U32, def_r: U32) -> U32: Bool.pick(U32, x_gpr(loc), loc, def_r)
def x_vgpr(ctx: X64Ctx, v: U32) -> U32: x_gpro(x_loc(ctx, v), 0)
def x_vreg_io(is_ld: Bool, is_sp: Bool, is_xm: Bool, same: Bool, ctx: X64Ctx, reg: U32, loc: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match is_ld is_sp is_xm same:
    case True{} True{} _ _: Con{XLoad{reg, 5, x_spill_disp(ctx, loc)}, acc}
    case False{} True{} _ _: Con{XStore{5, x_spill_disp(ctx, loc), reg}, acc}
    case True{} False{} True{} _: Con{XCvt{3, reg, U32.sub(loc, 20)}, acc}
    case False{} False{} True{} _: Con{XCvt{2, U32.sub(loc, 20), reg}, acc}
    case _ False{} False{} True{}: acc
    case True{} False{} False{} False{}: Con{XMovRR{reg, loc}, acc}
    case False{} False{} False{} False{}: Con{XMovRR{loc, reg}, acc}
def x_ldv(+ctx: X64Ctx, +reg: U32, v: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +loc = x_loc(ctx, v)
  x_vreg_io(True{}, U32.is_ge(loc, 100), x_xmm(loc), U32.is_eq(loc, reg), ctx, reg, loc, acc)
def x_stv(+ctx: X64Ctx, v: U32, +reg: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +loc = x_loc(ctx, v)
  x_vreg_io(False{}, U32.is_ge(loc, 100), x_xmm(loc), U32.is_eq(loc, reg), ctx, reg, loc, acc)
def x_xmm_io(+is_ld: Bool, is_sp: Bool, is_xm: Bool, ctx: X64Ctx, +xmm: U32, +loc: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match is_ld is_sp is_xm:
    case True{} True{} _: Con{XXmmLoad{xmm, 5, x_spill_disp(ctx, loc)}, acc}
    case False{} True{} _: Con{XXmmStore{5, x_spill_disp(ctx, loc), xmm}, acc}
    case _ False{} True{}:
      +xr = U32.sub(loc, 20)
      x_eif(U32.is_ne(xr, xmm), XXmmRR{7, Bool.pick(U32, is_ld, xmm, xr), Bool.pick(U32, is_ld, xr, xmm)}, acc)
    case True{} False{} False{}: Con{XCvt{2, xmm, loc}, acc}
    case False{} False{} False{}: Con{XCvt{3, loc, xmm}, acc}
def x_ldx(+ctx: X64Ctx, xmm: U32, v: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +loc = x_loc(ctx, v)
  x_xmm_io(True{}, U32.is_ge(loc, 100), x_xmm(loc), ctx, xmm, loc, acc)
def x_stx(+ctx: X64Ctx, v: U32, xmm: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +loc = x_loc(ctx, v)
  x_xmm_io(False{}, U32.is_ge(loc, 100), x_xmm(loc), ctx, xmm, loc, acc)
def x_emit_const(+ctx: X64Ctx, dst: U32, +val: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +loc = x_loc(ctx, dst)
  x_ifi(U32.is_ge(loc, 100), acc, a => Con{XStore{5, x_spill_disp(ctx, loc), 0}, Con{XMovRI32{0, val}, a}},
    a => x_ifi(x_xmm(loc), a, a1 => +xr = U32.sub(loc, 20);
      x_ifi(U32.is_zero(val), a1, a2 => Con{XXmmRR{6, xr, xr}, a2},
        a2 => Con{XCvt{2, xr, 0}, Con{XMovRI32{0, val}, a2}}), a1 => Con{XMovRI32{loc, val}, a1}))
def x_ecp(+ctx: X64Ctx, +dst: U32, +src: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +cv = x_const_val(ctx, RVEmpty{}, src)
  x_ifi(U32.is_eq(cv, 1), acc, a => x_emit_const(ctx, dst, 0, a), a => +dloc = x_loc(ctx, dst);
    +sloc = x_loc(ctx, src);
    x_wh(U32.is_ne(dloc, sloc), a, a0 => x_ifi(U32.is_ge(dloc, 100), a0, a1 => x_ifi(U32.is_ge(sloc, 100), a1,
          a2 => Con{XStore{5, x_spill_disp(ctx, dloc), 0}, Con{XLoad{0, 5, x_spill_disp(ctx, sloc)}, a2}},
          a2 => Con{Bool.pick(X64Inst, x_xmm(sloc), XXmmStore{5, x_spill_disp(ctx, dloc), U32.sub(sloc, 20)},
            XStore{5, x_spill_disp(ctx, dloc), sloc}), a2}),
        a1 => x_ifi(x_xmm(dloc), a1, a2 => x_ldx(ctx, U32.sub(dloc, 20), src, a2), a2 => x_ldv(ctx, dloc, src, a2)))))
def x_lds(ctx: X64Ctx, reg: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  X64Ctx{_, _, _, _, sd, _, _, _, _, _, _} = ctx
  Con{XLoad{reg, 5, sd}, acc}
def x_ldm(ctx: X64Ctx, +reg: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  X64Ctx{_, _, _, _, sd, +mr, +md, _, _, _, _} = ctx
  x_ifi(U32.is_ne(mr, 0), acc, a => Con{XMovRR{reg, mr}, a},
    a => x_ifi(U32.is_ne(md, 0), a, a1 => Con{XLoad{reg, 5, md}, a1},
    a1 => Con{XLoad{reg, reg, 0}, Con{XLoad{reg, 5, sd}, a1}}))
def x_scratch_io(+is_st: Bool, +ctx: X64Ctx, vs: List<&2, U32>, +idx: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match vs:
    case Nil{}: acc
    case Con{+v, t}:
      +off = U32.mul(idx, 8)
      +vloc = x_loc(ctx, v)
      +is_xm = x_xmm(vloc)
      x_scratch_io(is_st, ctx, t, U32.add(idx, 1), x_ifi(is_st, acc,
          a => x_ifi(is_xm, a, a0 => em(XXmmStore{4, off, U32.sub(vloc, 20)}, a0),
            a0 => em(XStore{4, off, 0}, x_ldv(ctx, 0, v, a0))),
          a => x_ifi(is_xm, a, a0 => em(XXmmLoad{U32.sub(vloc, 20), 4, off}, a0),
            a0 => x_stv(ctx, v, 0, em(XLoad{0, 4, off}, a0)))))
def x_save_params_go(+ctx: X64Ctx, n: Nat, +idx: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match n:
    case 0n: acc
    case 1n+p:
      +loc = x_loc(ctx, idx)
      +soff = U32.add(16, U32.mul(U32.sub(idx, 5), 8))
      a1 = x_ifi(U32.is_lt(idx, 5), acc, a => x_stv(ctx, idx, Bool.pick(U32, x_o2(ctx),
            Bool.pick(U32, U32.is_eq(idx, 0), 6,
              Bool.pick(U32, U32.is_eq(idx, 1), 2,
                Bool.pick(U32, U32.is_eq(idx, 2), 1, Bool.pick(U32, U32.is_eq(idx, 3), 0, 7)))),
              x_areg(idx)), a),
        a => x_ifi(x_xmm(loc), a, a0 => Con{XXmmLoad{U32.sub(loc, 20), 5, soff}, a0},
          a0 => x_stv(ctx, idx, 0, Con{XLoad{0, 5, soff}, a0})))
      x_save_params_go(ctx, p, U32.add(idx, 1), a1)
def x_load_reg_args(+ctx: X64Ctx, args: List<&2, U32>, +idx: U32, in_reg: Bool, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match args in_reg:
    case Nil{} _: acc
    case _ False{}: acc
    case Con{v, t} True{}:
      +nxt = U32.add(idx, 1)
      x_load_reg_args(ctx, t, nxt, U32.is_lt(nxt, 5), x_ldv(ctx, Bool.pick(U32, x_o2(ctx),
            Bool.pick(U32, U32.is_eq(idx, 0), 6,
              Bool.pick(U32, U32.is_eq(idx, 1), 2,
                Bool.pick(U32, U32.is_eq(idx, 2), 1, Bool.pick(U32, U32.is_eq(idx, 3), 0, 7)))),
              x_areg(idx)), v, acc))
def x_emit_call(+ctx: X64Ctx, +sym: String, +args: List<&2, U32>, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +nargs = b5k_u32_list_len(args)
  x_ifi(U32.is_gt(nargs, 5), acc, a => +extra_cnt = U32.sub(nargs, 5);
    +odd = U32.is_eq(U32.and(extra_cnt, 1), 1);
    a1 = opt_foldl(~U32, ~X64Ctx, ~List<&2, X64Inst>, ~(c => v => a_1 => Con{XPush{0}, x_ldv(c, 0, v, a_1)}),
      ctx, b5k_list_rev(U32, low_drop(U32, 5n, args)), x_eif(odd, XSubRsp{8}, a));
    a2 = x_wh(x_o2(ctx), x_load_reg_args(ctx, args, 0, True{}, a1),
      a_2 => x_eif(U32.is_ge(nargs, 5), XMovRR{9, 7}, x_eif(U32.is_ge(nargs, 4), XMovRR{8, 0}, a_2)));
    Con{XAddRsp{U32.mul(U32.add(extra_cnt, Bool.to_u32(odd)), 8)}, em(XCallSym{sym}, x_lds(ctx, 7, a2))},
      a => Con{XCallSym{sym}, x_lds(ctx, 7, x_wh(x_o2(ctx), x_load_reg_args(ctx, args, 0, True{}, a),
          a_2 => x_eif(U32.is_ge(nargs, 5), XMovRR{9, 7}, x_eif(U32.is_ge(nargs, 4), XMovRR{8, 0}, a_2))))})
def x_mask32(+reg: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  Con{XShift{9, reg, 32, False{}}, Con{XShift{8, reg, 32, False{}}, acc}}
def x_m40(+reg: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  Con{XShift{9, reg, 24, False{}}, Con{XShift{8, reg, 24, False{}}, acc}}
def x_m32(need: Bool, reg: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>: x_wh(need, acc, a => x_mask32(reg, a))
def x_bin_alu(m32: Bool, +op: U32, +lbl: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match op:
    case 2: x_m32(m32, 0, Con{XMul{0, 1}, acc})
    case 3:
      a2 = em(XJcc{4, lbl}, em(XTestRR{1, 1}, em(XMovRI32{0, 0}, em(XMovRR{2, 0}, acc))))
      em(XLabel{lbl}, em(XDiv{1, False{}}, em(XMovRI32{2, 0}, em(XMovRR{0, 2}, a2))))
    case 4:
      a1 = em(XJcc{4, lbl}, em(XTestRR{1, 1}, acc))
      x_mask32(0, em(XLabel{lbl}, em(XMovRR{0, 2}, em(XDiv{1, False{}}, em(XMovRI32{2, 0}, a1)))))
    case 8: x_m32(m32, 0, Con{XShift{8, 0, 0, True{}}, acc})
    case 9: Con{XShift{9, 0, 0, True{}}, acc}
    case _: x_m32(Bool.and(m32, U32.is_le(op, 1)), 0, Con{XAluRR{op, 0, 1}, acc})
def x_is_simple_alu(+op: U32) -> Bool: Bool.or(U32.is_le(op, 1), Bool.and(U32.is_ge(op, 5), U32.is_le(op, 7)))
def x_load_xmm_c(ctx: X64Ctx, +xmm: U32, +v: U32, xm0: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  x_ifi(U32.is_eq(xm0, U32.add(v, 1)), acc, a => x_eif(U32.is_ne(xmm, 0), XXmmRR{7, xmm, 0}, a),
    a => x_ldx(ctx, xmm, v, a))
def x_emit_fbin_go(dxm: Bool, skip_st: Bool, +ctx: X64Ctx, dst: U32, +op: U32, +lhs: U32, +rhs: U32, +dloc: U32,
  +lloc: U32, +rloc: U32, +xm0: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match dxm:
    case True{}:
      +fop = U32.sub(op, 10)
      +rxm = x_xmm(rloc)
      +dx = U32.sub(dloc, 20)
      x_ifi(U32.is_eq(lloc, rloc), acc, a => em(XXmmRR{fop, dx, dx}, x_load_xmm_c(ctx, dx, lhs, xm0, a)),
        a => x_ifi(U32.is_ne(dloc, rloc), a, a1 => +r0 = U32.is_eq(xm0, U32.add(rhs, 1));
          em(XXmmRR{fop, dx, Bool.pick(U32, rxm, U32.sub(rloc, 20), Bool.pick(U32, r0, 0, 1))},
            x_wh(Bool.not(Bool.or(rxm, r0)), x_load_xmm_c(ctx, dx, lhs, xm0, a1), a_1 => x_ldx(ctx, 1, rhs, a_1))),
              a1 => +lxm = x_xmm(lloc);
          x_ifi(Bool.or(U32.is_eq(op, 10), U32.is_eq(op, 12)), a1,
            a0 => em(XXmmRR{fop, dx, Bool.pick(U32, lxm, U32.sub(lloc, 20), 1)},
              x_wh(Bool.not(lxm), a0, a2 => x_load_xmm_c(ctx, 1, lhs, xm0, a2))),
            a0 => em(XXmmRR{7, dx, 0}, em(XXmmRR{fop, 0, dx}, x_load_xmm_c(ctx, 0, lhs, xm0, a0))))))
    case False{}:
      +fop = U32.sub(op, 10)
      +rxm = x_xmm(rloc)
      a1 = x_ifi(U32.is_eq(lloc, rloc), acc, a0 => em(XXmmRR{fop, 0, 0}, x_load_xmm_c(ctx, 0, lhs, xm0, a0)),
        a0 => em(XXmmRR{fop, 0, Bool.pick(U32, rxm, U32.sub(rloc, 20), 1)},
        x_load_xmm_c(ctx, 0, lhs, xm0, x_wh(Bool.not(rxm), a0, a_ => x_load_xmm_c(ctx, 1, rhs, xm0, a_)))))
      x_wh(Bool.not(skip_st), a1, a0 => x_stx(ctx, dst, 0, a0))
def x_ibin_reg_go(is_dir: Bool, is_comm_eq: Bool, +ctx: X64Ctx, +dst: U32, +op: U32, lhs: U32, rhs: U32, +dloc: U32,
  lloc: U32, +rloc: U32, lbl: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match is_dir is_comm_eq:
    case True{} _:
      +rg = x_gpr(rloc)
      +sr = Bool.pick(U32, rg, rloc, 1)
      a1 = x_wh(Bool.not(rg), x_ldv(ctx, dloc, lhs, acc), a_1 => x_ldv(ctx, 1, rhs, a_1))
      x_m32(Bool.and(x_nm32(ctx, dst), U32.is_le(op, 2)), dloc,
        em(Bool.pick(X64Inst, U32.is_eq(op, 2), XMul{dloc, sr}, XAluRR{op, dloc, sr}), a1))
    case False{} True{}: x_m32(Bool.and(x_nm32(ctx, dst), U32.is_zero(op)), dloc, em(XAluRR{op, dloc, lloc}, acc))
    case False{} False{}:
      +dir_r = Bool.and(x_o2(ctx), Bool.and(x_gpr(rloc), Bool.or(x_is_simple_alu(op), U32.is_eq(op, 2))))
      a1 = x_wh(Bool.not(dir_r), x_ldv(ctx, 0, lhs, acc), a_1 => x_ldv(ctx, 1, rhs, a_1))
      a2 = x_ifi(dir_r, a1, a => x_m32(Bool.and(x_nm32(ctx, dst), U32.is_le(op, 2)), 0,
          em(Bool.pick(X64Inst, U32.is_eq(op, 2), XMul{0, rloc}, XAluRR{op, 0, rloc}), a)),
        a => x_bin_alu(x_nm32(ctx, dst), op, lbl, a))
      x_stv(ctx, dst, 0, a2)
type X64Mag is Data:
  X64Mag{m: U32, s: U32, add1: Bool}
def x_magic_loop(n: Nat, +d: U32, +rem: U32, +q: U32) -> X64Mag:
  match n:
    case 0n: X64Mag{q, rem, False{}}
    case 1n+p:
      +r2 = U32.shln(rem, 1n)
      +ge = U32.is_ge(r2, d)
      x_magic_loop(p, d, Bool.pick(U32, ge, U32.sub(r2, d), r2),
        Bool.pick(U32, ge, U32.or(U32.shln(q, 1n), 1), U32.shln(q, 1n)))
def x_magic_fin(st: X64Mag, +d: U32, +k: U32) -> X64Mag:
  X64Mag{+q, +rem, _} = st
  +ok = U32.is_le(U32.sub(d, rem), U32.shln(1, U32.to_nat(k)))
  +ge = U32.is_ge(U32.shln(rem, 1n), d)
  ql = Bool.pick(U32, ge, U32.or(U32.shln(q, 1n), 1), U32.shln(q, 1n))
  Bool.pick(X64Mag, ok, X64Mag{U32.add(q, 1), U32.add(32, k), False{}}, X64Mag{U32.add(ql, 1), U32.add(k, 1), True{}})
def x_magic(+d: U32) -> X64Mag:
  +k = U32.from_nat(U32.log2(d))
  x_magic_fin(x_magic_loop(32n, d, U32.shln(1, U32.to_nat(k)), 0), d, k)
def x_is_pow2(+c: U32) -> Bool: Bool.and(U32.is_gt(c, 0), U32.is_zero(U32.and(c, U32.sub(c, 1))))
def x_is_mul_sr(+c: U32) -> Bool:
  Bool.or(U32.is_le(c, 1),
    Bool.or(x_is_pow2(c),
      Bool.or(U32.is_eq(c, 3), Bool.or(U32.is_eq(c, 5), Bool.or(U32.is_eq(c, 9), U32.is_eq(c, 10))))))
def x_emit_mul_sr(+ctx: X64Ctx, +dst: U32, +lhs: U32, +dloc: U32, +c: U32, +acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match c:
    case 0: x_emit_const(ctx, dst, 0, acc)
    case 1:
      +dreg = x_gpro(dloc, 0)
      x_stv(ctx, dst, dreg, x_m32(x_nm32(ctx, dst), dreg, x_ldv(ctx, dreg, lhs, acc)))
    case 10:
      +dreg = x_gpro(dloc, 0)
      x_stv(ctx, dst, dreg, x_m32(x_nm32(ctx, dst), dreg,
        em(XShift{8, dreg, 1, False{}}, em(XMul{dreg, 18}, x_ldv(ctx, dreg, lhs, acc)))))
    case _:
      +dreg = x_gpro(dloc, 0)
      +ls = Bool.pick(U32, U32.is_eq(c, 3), 17,
        Bool.pick(U32, U32.is_eq(c, 5), 18, Bool.pick(U32, U32.is_eq(c, 9), 19, 0)))
      x_stv(ctx, dst, dreg, x_m32(x_nm32(ctx, dst), dreg, em(Bool.pick(X64Inst, U32.is_ne(ls, 0), XMul{dreg, ls},
        XShift{8, dreg, U32.from_nat(U32.log2(c)), False{}}), x_ldv(ctx, dreg, lhs, acc))))
def x_emit_divmod_magic(is_mod: Bool, +ctx: X64Ctx, +dst: U32, +lhs: U32, +c: U32, mg: X64Mag, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  X64Mag{+m, s, +add1} = mg
  +mr = x_magic_hreg(ctx, m)
  mm = x_ifi(U32.is_ne(mr, 0), x_eif(add1, XMovRR{2, 0}, x_ldv(ctx, 0, lhs, acc)), a => em(XMul{0, mr}, a),
    a => em(XMul{0, 1}, em(XMovRI32{1, m}, a)))
  a1 = em(XShift{9, 0, s, False{}}, x_wh(add1, mm, a => em(XAluRR{0, 0, 2}, em(XShift{9, 0, 32, False{}}, a))))
  x_ifi(is_mod, a1, a => +dreg = x_gpro(x_loc(ctx, dst), 2);
    x_stv(ctx, dst, dreg, em(XAluRR{1, dreg, 0},
        x_ldv(ctx, dreg, lhs, (+acc_1 = a; +cm1 = U32.sub(c, 1); +ls = Bool.pick(U32, U32.is_eq(c, 3), 17,
            Bool.pick(U32, U32.is_eq(c, 5), 18, Bool.pick(U32, U32.is_eq(c, 9), 19, 0))); Bool.pick(List<&2, X64Inst>,
              Bool.and(U32.is_ne(0, 4),
              U32.is_ne(ls, 0)), em(XMul{0, ls}, acc_1),
              Bool.pick(List<&2, X64Inst>, Bool.and(U32.is_ge(c, 3), x_is_pow2(cm1)),
                em(XAluRR{0, 0, 1}, em(XShift{8, 0, U32.from_nat(U32.log2(cm1)), False{}}, em(XMovRR{1, 0}, acc_1))),
                  em(XMul{0, 1}, em(XMovRI32{1, c}, acc_1)))))))),
    a => x_stv(ctx, dst, 0, a))
def x_emit_bin_go(+ctx: X64Ctx, is_flt: Bool, skip_st: Bool, consts: RaVec<U32>, +fconsts: RaVec<U32>, xm0: U32,
  +dst: U32, +op: U32, +lhs: U32, +rhs: U32, lbl: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +dloc = x_loc(ctx, dst)
  +lloc = x_loc(ctx, lhs)
  +rloc = x_loc(ctx, rhs)
  x_ifi(is_flt, acc,
    a => +la = Bool.pick(U32, Bool.and(x_o2(ctx), U32.is_eq(op, 13)), x_gu(x_vd(ctx), lhs, fconsts), 0);
    +rb = Bool.pick(U32, U32.is_ne(la, 0), x_gu(x_vd(ctx), rhs, fconsts), 0);
    x_ifi(U32.is_ne(rb, 0), a, a2 => x_emit_const(ctx, dst, opt_fdiv_bits(U32.sub(la, 1), U32.sub(rb, 1)), a2),
      a2 => x_emit_fbin_go(x_xmm(dloc), skip_st, ctx, dst, op, lhs, rhs, dloc, lloc, rloc, xm0, a2)),
        a => +rc = x_const_val(ctx, consts, rhs);
    (+has_rc = U32.is_ne(rc, 0); +c = U32.sub(rc, 1); +imm_alu = Bool.and(has_rc,
      x_is_simple_alu(op)); +imm_sh = Bool.and(has_rc,
      Bool.and(U32.is_ge(op, 8), U32.is_lt(c, 64))); +is_dm = Bool.and(has_rc,
        Bool.or(U32.is_eq(op, 3), U32.is_eq(op, 4))); +dreg = x_gpro(dloc,
        0); x_ifi(Bool.or(imm_alu, imm_sh), a, a_1 => x_stv(ctx, dst, dreg,
            x_m32(Bool.and(x_nm32(ctx, dst), Bool.or(U32.is_le(op, 1), U32.is_eq(op, 8))), dreg,
              em(Bool.pick(X64Inst, imm_alu, XAluRI{op, dreg, c}, XShift{op, dreg, c, False{}}),
                x_ldv(ctx, dreg, lhs, a_1)))),
                  a_1 => x_ifi(Bool.and(has_rc, Bool.and(U32.is_eq(op, 2), x_is_mul_sr(c))), a_1,
                    a1 => x_emit_mul_sr(ctx, dst, lhs, dloc, c, a1), a1 => x_ifi(Bool.and(is_dm, x_is_pow2(c)), a1,
                        a2_1 => x_stv(ctx, dst, dreg,
                          em(Bool.pick(X64Inst, U32.is_eq(op, 3), XShift{9, dreg, U32.from_nat(U32.log2(c)), False{}},
                            XAluRI{5, dreg, U32.sub(c, 1)}), x_ldv(ctx, dreg, lhs, a2_1))),
                              a2_1 => x_ifi(Bool.and(is_dm, U32.is_ge(c, 3)), a2_1,
                                a3 => x_emit_divmod_magic(U32.is_eq(op, 4), ctx, dst, lhs, c, x_magic(c), a3),
                                  a3 => +dg_ok = Bool.and(x_o2(ctx), x_gpr(dloc)); +ne_dr = U32.is_ne(dloc,
                                    rloc); x_ibin_reg_go(Bool.and(Bool.and(dg_ok, ne_dr),
                                      Bool.or(x_is_simple_alu(op), U32.is_eq(op, 2))),
                                        Bool.and(Bool.and(dg_ok, Bool.and(x_gpr(rloc), Bool.not(ne_dr))),
                                          Bool.and(Bool.or(U32.is_zero(op),
                                            Bool.and(U32.is_ge(op, 5), U32.is_le(op, 7))), x_gpr(lloc))), ctx, dst,
                                            op, lhs, rhs, dloc, lloc, rloc, lbl, a3)))))))
def x_eun(+ctx: X64Ctx, consts: RaVec<U32>, +dst: U32, uop: U32, +src: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match uop:
    case 0:
      +dreg = x_vgpr(ctx, dst)
      x_stv(ctx, dst, dreg, x_m32(x_nm32(ctx, dst), dreg,
        em(XMovRR{dreg, 1}, em(XAluRR{1, 1, dreg}, em(XMovRI32{1, 0}, x_ldv(ctx, dreg, src, acc))))))
    case 1:
      +dreg = x_vgpr(ctx, dst)
      x_stv(ctx, dst, dreg, x_mask32(dreg, em(XAluRI{7, dreg, 4294967295}, x_ldv(ctx, dreg, src, acc))))
    case 2: x_stv(ctx, dst, 0, em(XAluRR{7, 0, 1}, em(XMovRI32{1, 2147483648}, x_ldv(ctx, 0, src, acc))))
    case 3:
      +dloc = x_loc(ctx, dst)
      +sloc = x_loc(ctx, src)
      +dir = Bool.and(x_xmm(dloc), x_xmm(sloc))
      x_wh(Bool.not(dir),
        em(XXmmRR{4, Bool.pick(U32, dir, U32.sub(dloc, 20), 0), Bool.pick(U32, dir, U32.sub(sloc, 20), 0)},
        x_wh(Bool.not(dir), acc, a_1 => x_ldx(ctx, 0, src, a_1))), a => x_stx(ctx, dst, 0, a))
    case 4:
      +rc = x_const_val(ctx, consts, src)
      +c = U32.sub(rc, 1)
      x_ifi(Bool.and(U32.is_ne(rc, 0), U32.is_le(c, 65535)), acc, a => x_emit_const(ctx, dst,
        Bool.pick(U32, U32.is_zero(c), 0, opt_fdiv_bits(c, 1)), a), a => +dloc = x_loc(ctx, dst);
        +sloc = x_loc(ctx, src);
        +dxm = x_xmm(dloc);
        +sgpr = x_gpr(sloc);
        x_wh(Bool.not(dxm), em(XCvt{0, Bool.pick(U32, dxm, U32.sub(dloc, 20), 0), Bool.pick(U32, sgpr, sloc, 0)},
            x_wh(Bool.not(sgpr), a, a_2 => x_ldv(ctx, 0, src, a_2))),
          a1 => x_stx(ctx, dst, 0, a1)))
    case _:
      +sloc = x_loc(ctx, src)
      +sxm = x_xmm(sloc)
      x_stv(ctx, dst, 0, em(XCmov{5, 0, 2}, em(XShift{9, 1, 32, False{}}, em(XMovRR{1, 0}, em(XMovRI32{2, 0},
                em(XCvt{1, 0, Bool.pick(U32, sxm, U32.sub(sloc, 20), 0)},
                  x_wh(Bool.not(sxm), acc, a_1 => x_ldx(ctx, 0, src, a_1))))))))
def x_emit_fcmp(+fop: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match fop:
    case 0: em(XAluRR{5, 0, 1}, em(XSetcc{11, 1}, em(XSetcc{4, 0}, em(XMovRI32{1, 0}, em(XMovRI32{0, 0}, acc)))))
    case 1: em(XAluRR{6, 0, 1}, em(XSetcc{10, 1}, em(XSetcc{5, 0}, em(XMovRI32{1, 0}, em(XMovRI32{0, 0}, acc)))))
    case _: em(XSetcc{Bool.pick(U32, Bool.or(U32.is_eq(fop, 2), U32.is_eq(fop, 4)), 7, 3), 0}, em(XMovRI32{0, 0}, acc))
def x_emit_cmp_flags_go(has_c: Bool, dir: Bool, +ctx: X64Ctx, +cop: U32, lhs: U32, rhs: U32, +lloc: U32, rloc: U32,
  +c: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match has_c dir:
    case True{} _:
      +lreg = x_gpro(lloc, 0)
      em(Bool.pick(X64Inst, Bool.and(U32.is_zero(c), U32.is_le(cop, 1)), XTestRR{lreg, lreg}, XCmpRI{lreg, c}),
        x_ldv(ctx, lreg, lhs, acc))
    case False{} True{}: em(XCmpRR{lloc, rloc}, acc)
    case False{} False{}: em(XCmpRR{0, 1}, x_ldv(ctx, 1, rhs, x_ldv(ctx, 0, lhs, acc)))
def x_emit_cmp_flags(+ctx: X64Ctx, consts: RaVec<U32>, +cop: U32, +lhs: U32, +rhs: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  +lloc = x_loc(ctx, lhs)
  +rloc = x_loc(ctx, rhs)
  +rc = x_const_val(ctx, consts, rhs)
  x_emit_cmp_flags_go(U32.is_ne(rc, 0), Bool.and(x_gpr(lloc), x_gpr(rloc)), ctx, cop, lhs, rhs, lloc, rloc,
    U32.sub(rc, 1), acc)
def x_emit_fcmp_ucomiss(+ctx: X64Ctx, +cop: U32, +lhs: U32, +rhs: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +lloc = x_loc(ctx, lhs)
  +rloc = x_loc(ctx, rhs)
  +fop = U32.sub(cop, 6)
  +swap = Bool.or(U32.is_eq(fop, 2), U32.is_eq(fop, 3))
  +lxm = x_xmm(lloc)
  +rxm = x_xmm(rloc)
  +lx = Bool.pick(U32, lxm, U32.sub(lloc, 20), 0)
  +rx = Bool.pick(U32, rxm, U32.sub(rloc, 20), 1)
  em(XXmmRR{5, Bool.pick(U32, swap, rx, lx), Bool.pick(U32, swap, lx, rx)},
    x_wh(Bool.not(rxm), x_wh(Bool.not(lxm), acc, a => x_ldx(ctx, 0, lhs, a)), a => x_ldx(ctx, 1, rhs, a)))
def x_emit_cmp_go(+ctx: X64Ctx, consts: RaVec<U32>, is_flt: Bool, +dst: U32, +cop: U32, +lhs: U32, +rhs: U32,
  acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  x_ifi(is_flt, acc, a => x_stv(ctx, dst, 0,
    x_emit_fcmp(U32.sub(cop, 6), x_emit_fcmp_ucomiss(ctx, cop, lhs, rhs, a))), a => +lloc = x_loc(ctx, lhs);
    +rloc = x_loc(ctx, rhs);
    +rc = x_const_val(ctx, consts, rhs);
    +has_c = U32.is_ne(rc, 0);
    +dir = Bool.and(x_o2(ctx), Bool.and(x_gpr(lloc), x_gpr(rloc)));
    +dreg = Bool.pick(U32, Bool.or(has_c, dir), x_vgpr(ctx, dst), 0);
    x_stv(ctx, dst, dreg, em(XSetcc{x_cmp_cc(cop), dreg},
        em(XMovRI32{dreg, 0}, x_emit_cmp_flags_go(has_c, dir, ctx, cop, lhs, rhs, lloc, rloc, U32.sub(rc, 1), a)))))
def x_cs(+r: U32) -> Bool: Bool.or(U32.is_eq(r, 10), U32.is_eq(r, 11))
def x_inval_ha(h: X64Ha, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  X64Ha{ha, +dp, mk, _} = h
  x_eif(Bool.and(U32.is_ne(ha, 0), Bool.or(x_cs(dp), x_cs(mk))), XAluRR{7, dp, dp}, acc)
def x_ivcs(ctx: X64Ctx, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match ctx:
    case X64Ctx{True{}, _, _, _, _, _, _, _, _, _, X64Meta{_, _, _, _, _, h0, h1, h2, _, False{}, _, _, _, _, _, _}}:
      x_inval_ha(h2, x_inval_ha(h1, x_inval_ha(h0, acc)))
    case _: acc
def x_push_pop_list(+is_push: Bool, regs: List<&2, U32>, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  opt_foldl(~U32, ~Bool, ~List<&2, X64Inst>,
    ~(ip => r0 => a => (+r = r0; Con{Bool.pick(X64Inst, ip, XPush{r}, XPop{r}), a})), is_push, regs, acc)
def x_xmm_save_loop(+is_push: Bool, n: Nat, +xr: U32, +off: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match n:
    case 0n: acc
    case 1n+p:
      x_xmm_save_loop(is_push, p, U32.add(xr, 1), U32.add(off, 4),
        Con{Bool.pick(X64Inst, is_push, XXmmStore{4, off, U32.add(32, xr)}, XXmmLoad{xr, 4, off}), acc})
def x_cs4_gpr(+is_push: Bool, gm: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match gm:
    case 0: acc
    case 1: x_push_pop_list(is_push, Bool.pick(List<&2, U32>, is_push, [8, 9], [9, 8]), acc)
    case 2: x_push_pop_list(is_push, Bool.pick(List<&2, U32>, is_push, [10, 11], [11, 10]), acc)
    case _: x_push_pop_list(is_push, Bool.pick(List<&2, U32>, is_push, [8, 9, 10, 11], [11, 10, 9, 8]), acc)
def x_cs4(+is_push: Bool, +csm: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +gm = U32.and(csm, 3)
  +hx = U32.is_ne(U32.and(csm, 4), 0)
  x_ifi(is_push, acc, a => x_wh(hx, x_cs4_gpr(True{}, gm, a),
    a0 => x_xmm_save_loop(True{}, 14n, 2, 0, em(XSubRsp{64}, a0))), a => x_cs4_gpr(False{}, gm,
    x_wh(hx, a, a0 => em(XAddRsp{64}, x_xmm_save_loop(False{}, 14n, 2, 0, a0)))))
def x_mip(+ctx: X64Ctx, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  X64Ctx{_, _, _, _, _, +mr, _, _, _, _, _} = ctx
  x_ifi(U32.is_ne(mr, 0), acc, a => em(XAluRR{0, 7, mr}, em(XShift{8, 7, 3, False{}}, em(XMovRR{7, 2}, a))),
    a => em(XAluRR{0, 7, 1}, em(XShift{8, 7, 3, False{}}, em(XMovRR{7, 2}, x_ldm(ctx, 1, a)))))
def x_chk_cid_hot(+reg: U32, +cid: U32, +lbl: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  a1 = em(XJcc{4, lbl}, em(XAluRI{5, reg, 8}, em(XLoad{reg, reg, 88}, em(XLeaRip{reg, "p111_program"}, acc))))
  em(XJcc{5, lbl}, em(XAluRI{5, reg, 255}, em(XLoad{reg, reg, cid}, em(XLeaRip{reg, "p111_cid_hot"}, a1))))
def x_fl_pop(+ctx: X64Ctx, +coff: U32, +loff: U32, step: U32, +lbl: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  a1 = em(XJcc{4, lbl}, em(XTestRR{2, 2}, em(XLoad{2, 6, coff}, em(XLoad{6, 7, 8}, x_lds(ctx, 7, acc)))))
  a4 = em(XStore{6, coff, 1}, em(XLoad{1, 7, 0}, x_mip(ctx, a1)))
  em(XStore{6, loff, 1}, em(XAluRI{1, 1, step}, em(XLoad{1, 6, loff}, a4)))
def x_seal_pack_val(+vreg: U32, mv0: Bool, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  a1 = em(XStore{6, 256, 1}, em(XAluRI{1, 1, 1}, em(XLoad{1, 6, 256}, em(XStore{6, 0, 1}, em(XLoad{1, 7, 0}, acc)))))
  a2 = x_eif(mv0, XMovRR{0, vreg}, em(XStore{7, 0, 1},
      em(XAluRI{6, 1, 1}, em(XShift{8, 1, 24, False{}}, em(XMovRR{1, vreg}, a1)))))
  em(XAluRR{6, 0, 1}, em(XMovRI64{1, 0, 2147483648},
      em(XAluRR{6, 0, 2}, em(XShift{8, 0, 40, False{}}, em(XShift{9, 0, 40, False{}}, a2)))))
def x_rtsc(+ctx: X64Ctx, is_pair: Bool, sym: String, code: U32, +args: List<&2, U32>, cnt: U32,
  acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +csm = x_ctx_csm(ctx)
  a1 = x_lds(ctx, 7, x_scratch_io(True{}, ctx, args, 0, acc))
  a2 = x_cs4(True{}, csm, em(XMovRI32{1, cnt}, em(XMovRR{2, 4}, em(XMovRI32{6, code}, a1))))
  a3 = x_wh(is_pair, a2, a => em(XMovRI32{9, 2}, em(XMovRR{8, 2}, a)))
  x_cs4(False{}, csm, em(XCallSym{sym}, a3))
def x_crt(+ctx: X64Ctx, sym: String, +l_call: U32, +l_done: U32, pre: List<&2, X64Inst> -> List<&2, X64Inst>,
  post: List<&2, X64Inst> -> List<&2, X64Inst>, cold: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +csm = x_ctx_csm(ctx)
  em(XJmp{l_done}, post(x_cs4(False{}, csm,
    em(XCallSym{sym}, x_cs4(True{}, csm, x_lds(ctx, 7, pre(em(XLabel{l_call}, cold))))))))
type X64Acc is Data:
  X64Acc{insts: List<&2, X64Inst>, next_lbl: U32, cold: List<&2, X64Inst>}
def x_ctor_store_raw(+ctx: X64Ctx, fields: List<&2, U32>, +idx: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match fields:
    case Nil{}: acc
    case Con{+f, t}:
      +floc = x_loc(ctx, f)
      +off = U32.mul(idx, 8)
      a1 = x_ifi(x_gpr(floc), acc, a => em(XStore{7, off, floc}, a), a => x_ifi(x_xmm(floc), a,
        a0 => em(XXmmStore{7, off, U32.sub(floc, 20)}, a0), a0 => em(XStore{7, off, 0}, x_ldv(ctx, 0, f, a0))))
      x_ctor_store_raw(ctx, t, U32.add(idx, 1), a1)
def x_ctor_store_fields(+ctx: X64Ctx, fields: List<&2, U32>, +idx: U32, st: X64Acc) -> X64Acc:
  match fields st:
    case Nil{} _: st
    case Con{+f, t} X64Acc{acc, +lbl, +cold}:
      +floc = x_loc(ctx, f)
      +off = U32.mul(idx, 8)
      x_ctor_store_fields(ctx, t, U32.add(idx, 1), x_if1(List<&2, X64Inst>, X64Acc, x_xmm(floc), acc,
          a => X64Acc{em(XXmmStore{7, off, U32.sub(floc, 20)}, a), lbl, cold}, a => a1 = em(XJcc{5, lbl},
          em(XCmpRI{1, 2}, em(XShift{9, 1, 56, False{}}, em(XMovRR{1, 0}, x_ldv(ctx, 0, f, a)))));
          a2 = em(XLoad{2, 6, 0}, em(XStore{4, 8, 7}, em(XStore{4, 0, 2}, a1)));
          a3 = em(XAluRR{0, 7, 1}, em(XShift{8, 7, 3, False{}}, em(XMovRR{7, 2}, x_ldm(ctx, 1, a2))));
          X64Acc{em(XStore{7, off, 0}, em(XLabel{lbl},
            em(XLoad{2, 4, 0}, em(XLoad{7, 4, 8}, x_seal_pack_val(0, False{}, a3))))), U32.add(lbl, 1), cold}))
def x_un_acc(-R: Type, st: X64Acc, k: List<&2, X64Inst> -> U32 -> List<&2, X64Inst> -> R) -> R:
  X64Acc{a, l, c} = st
  k(a, l, c)
def x_ctor_body(+is_r: Bool, all_sc: Bool, +ctx: X64Ctx, dst: U32, +cid: U32, +fields: List<&2, U32>, +cnt: U32,
  +coff: U32, +loff: U32, step: U32, +hi: U32, +lbl: U32, a5: List<&2, X64Inst>, cold: List<&2, X64Inst>) -> X64Acc:
  match all_sc:
    case True{}:
      +lbl_done = U32.add(lbl, 1)
      a6 = x_stv(ctx, dst, 0, em(XLabel{lbl_done},
        em(XAluRR{6, 0, 2}, em(XMovRI64{0, 0, hi}, x_ctor_store_raw(ctx, fields, 0, a5)))))
      X64Acc{a6, U32.add(lbl, 2), em(XJmp{lbl_done},
          x_ivcs(ctx, x_rtsc(ctx, False{}, "p111_rt_ctor", cid, fields, cnt, em(XLabel{lbl}, cold))))}
    case False{}:
      +lbl_done = U32.add(lbl, 1)
      +lbl_seal = U32.add(lbl, 2)
      +lbl_pack = U32.add(lbl, 3)
      +lbl_sok = U32.add(lbl, 4)
      a5d = em(XLabel{lbl_done}, em(XAluRR{6, 0, 2}, em(XMovRI64{0, 0, hi},
            em(XLabel{lbl_pack}, x_ctor_store_raw(ctx, fields, 0, x_chk_cid_hot(1, cid, lbl_seal, a5))))))
      cs0 = em(XJcc{7, lbl_sok}, em(XCmpRI{0, cnt}, em(XLoad{0, 6, 256}, x_wh(is_r, em(XLabel{lbl_seal}, cold),
            a => em(XLoad{6, 0, 8}, x_lds(ctx, 0, a))))))
      cs1 = em(XLabel{lbl_sok}, em(XJmp{lbl}, em(XStore{6, loff, 1}, em(XAluRI{0, 1, step},
              em(XLoad{1, 6, loff}, em(XStore{6, coff, 2},
                x_wh(is_r, cs0, a => em(XStore{7, 0, 1}, em(XLoad{1, 6, coff}, a)))))))))
      (sub = x_ctor_store_fields(ctx, fields, 0, X64Acc{cs1, U32.add(lbl, 5), Nil{}}); x_un_acc(X64Acc, sub,
        c6 => nl => _ => X64Acc{x_stv(ctx, dst, 0, a5d), nl, em(XJmp{lbl_done},
            x_ivcs(ctx, x_rtsc(ctx, False{}, "p111_rt_ctor", cid, fields, cnt,
                em(XLabel{lbl}, em(XJmp{lbl_pack}, c6)))))}))
def x_emit_ctor_o2(is_o2: Bool, is_z: Bool, is_sm: Bool, +ctx: X64Ctx, +dst: U32, +cid: U32, +fields: List<&2, U32>,
  +cnt: U32, +lbl: U32, acc: List<&2, X64Inst>, cold: List<&2, X64Inst>) -> X64Acc:
  match is_o2 is_z is_sm:
    case True{} True{} _:
      +dreg = x_vgpr(ctx, dst)
      X64Acc{x_stv(ctx, dst, dreg, em(XMovRI64{dreg, 0, U32.or(16777216, U32.shln(cid, 8n))}, acc)), lbl, cold}
    case True{} False{} True{}:
      +cls = Bool.pick(U32, U32.is_le(cnt, 1), 0,
        Bool.pick(U32, U32.is_eq(cnt, 2), 1, Bool.pick(U32, U32.is_le(cnt, 4), 2, 3)))
      +coff = U32.mul(cls, 8)
      +loff = U32.add(256, coff)
      +step = Bool.pick(U32, U32.is_zero(cls), 1,
        Bool.pick(U32, U32.is_eq(cls, 1), 2, Bool.pick(U32, U32.is_eq(cls, 2), 4, 8)))
      x_ctor_body(False{}, opt_alll(~U32, ~X64Ctx, ~(c => v => x_sc(c, v)), ctx, fields), ctx, dst, cid,
        fields, cnt, coff, loff, step,
        U32.or(33554432, U32.shln(cid, 8n)), lbl, x_fl_pop(ctx, coff, loff, step, lbl, acc), cold)
    case _ _ _: X64Acc{x_stv(ctx, dst, 0,
      x_ivcs(ctx, x_rtsc(ctx, False{}, "p111_rt_ctor", cid, fields, cnt, acc))), lbl, cold}
def x_emit_pak1(+ctx: X64Ctx, +dst: U32, +cid: U32, f0: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +dreg = x_vgpr(ctx, dst)
  x_stv(ctx, dst, dreg, em(XAluRR{6, dreg, 1},
    em(XMovRI64{1, 0, U32.or(16777216, U32.shln(cid, 8n))}, x_mask32(dreg, x_ldv(ctx, dreg, f0, acc)))))
def x_cold_join(hot: List<&2, X64Inst>, l_done: U32, sub: X64Acc) -> X64Acc:
  X64Acc{ch, nl, cc} = sub
  X64Acc{hot, nl, b5k_list_app(X64Inst, cc, em(XJmp{l_done}, ch))}
def x_emit_pak1_dyn(+ctx: X64Ctx, +dst: U32, +cid: U32, +f0: U32, +lbl: U32, acc: List<&2, X64Inst>, cold: List<&2,
  X64Inst>) -> X64Acc:
  +dreg = x_vgpr(ctx, dst)
  +l_done = U32.add(lbl, 1)
  a1 = em(XJcc{5, lbl}, em(XShift{9, 1, 32, False{}}, em(XMovRR{1, dreg}, x_ldv(ctx, dreg, f0, acc))))
  a2 = em(XLabel{l_done}, x_stv(ctx, dst, dreg,
    em(XAluRR{6, dreg, 1}, em(XMovRI64{1, 0, U32.or(16777216, U32.shln(cid, 8n))}, a1))))
  x_cold_join(a2, l_done, x_emit_ctor_o2(True{}, False{}, True{}, ctx, dst, cid, Con{f0, Nil{}}, 1, U32.add(lbl, 2),
    em(XLabel{lbl}, cold), Nil{}))
def x_ector(+ctx: X64Ctx, +dst: U32, +cid: U32, +fields: List<&2, U32>, +lbl: U32, acc: List<&2, X64Inst>,
  +cold: List<&2, X64Inst>) -> X64Acc:
  match fields:
    case Con{+f0, Nil{}}:
      x_if1(List<&2, X64Inst>, X64Acc, Bool.and(x_o2(ctx), U32.is_ge(cid, 39)), acc,
        a => x_if1(List<&2, X64Inst>, X64Acc, U32.is_eq(x_sc_tag(ctx, f0), 2), a,
          a1 => X64Acc{x_emit_pak1(ctx, dst, cid, f0, a1), lbl, cold},
          a1 => x_if1(List<&2, X64Inst>, X64Acc, x_irt(ctx), a1,
            a2 => x_emit_pak1_dyn(ctx, dst, cid, f0, lbl, a2, cold), a2 => X64Acc{x_stv(ctx, dst, 0,
              x_ivcs(ctx, x_rtsc(ctx, False{}, "p111_rt_ctor", cid, Con{f0, Nil{}}, 1, a2))), lbl, cold})),
        a => x_emit_ctor_o2(x_irt(ctx), False{}, True{}, ctx, dst, cid, Con{f0, Nil{}}, 1, lbl, a, cold))
    case Nil{}: x_emit_ctor_o2(x_o2(ctx), True{}, True{}, ctx, dst, cid, Nil{}, 0, lbl, acc, cold)
    case fs:
      +cnt = b5k_u32_list_len(fs)
      x_emit_ctor_o2(x_irt(ctx), False{}, U32.is_le(cnt, 8), ctx, dst, cid, fs, cnt, lbl, acc, cold)
def x_reuse_body(+all_sc: Bool, +ctx: X64Ctx, dst: U32, +cid: U32, +fs: List<&2, U32>, +cnt: U32, +lbl: U32,
  a: List<&2, X64Inst>, cold: List<&2, X64Inst>) -> X64Acc:
  +cls = Bool.pick(U32, U32.is_le(cnt, 1), 0,
    Bool.pick(U32, U32.is_eq(cnt, 2), 1, Bool.pick(U32, U32.is_le(cnt, 4), 2, 3)))
  +coff = U32.mul(cls, 8)
  x_ctor_body(True{}, all_sc, ctx, dst, cid, fs, cnt, coff, U32.add(256, coff),
    Bool.pick(U32, U32.is_zero(cls), 1, Bool.pick(U32, U32.is_eq(cls, 1), 2, Bool.pick(U32, U32.is_eq(cls, 2), 4, 8))),
    U32.or(33554432, U32.shln(cid, 8n)), lbl, x_mip(ctx, a), cold)
def x_emit_reuse_go(use_r: Bool, +ctx: X64Ctx, +dst: U32, +slot: U32, +cid: U32, +fields: List<&2, U32>, +cnt: U32,
  +lbl: U32, acc: List<&2, X64Inst>, +cold: List<&2, X64Inst>) -> X64Acc:
  match use_r fields:
    case False{} fs: x_ector(ctx, dst, cid, fs, lbl, acc, cold)
    case True{} Con{+f0, Nil{}}:
      x_if1(List<&2, X64Inst>, X64Acc, U32.is_ge(cid, 39), em(XTestRR{2, 2}, x_ldv(ctx, 2, slot, acc)),
        a => +l_done = U32.add(lbl, 1);
        +a1 = em(XJcc{5, lbl}, a);
        +pak = U32.is_eq(x_sc_tag(ctx, f0), 2);
        x_un_acc(X64Acc, x_if1(List<&2, X64Inst>, X64Acc, pak, a1,
            a_ => X64Acc{x_emit_pak1(ctx, dst, cid, f0, a_), U32.add(lbl, 2), cold},
            a_ => x_emit_pak1_dyn(ctx, dst, cid, f0, U32.add(lbl, 2), a_, cold)),
          ah => nl => ch => x_cold_join(em(XLabel{l_done}, ah), l_done,
            x_reuse_body(Bool.or(pak, opt_alll(~U32, ~X64Ctx, ~(c => v => x_sc(c, v)), ctx, Con{f0, Nil{}})),
              ctx, dst, cid, Con{f0, Nil{}}, 1, nl, em(XLabel{lbl}, ch), Nil{}))),
                a => x_reuse_body(opt_alll(~U32, ~X64Ctx, ~(c => v => x_sc(c, v)), ctx, Con{f0, Nil{}}), ctx,
                  dst, cid, Con{f0, Nil{}}, 1, lbl,
                em(XJcc{4, lbl}, a), cold))
    case True{} +fs:
      x_reuse_body(opt_alll(~U32, ~X64Ctx, ~(c => v => x_sc(c, v)), ctx, fs), ctx, dst, cid, fs, cnt, lbl,
        em(XJcc{4, lbl}, em(XTestRR{2, 2}, x_ldv(ctx, 2, slot, acc))), cold)
def x_take_load_fields(+ctx: X64Ctx, dsts: List<&2, U32>, +idx: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match dsts:
    case Nil{}: acc
    case Con{+d, t}:
      +dloc = x_loc(ctx, d)
      +off = U32.mul(idx, 8)
      a1 = x_ifi(x_gpr(dloc), acc, a => em(XLoad{dloc, 7, off}, a), a => x_stv(ctx, d, 0, em(XLoad{0, 7, off}, a)))
      x_take_load_fields(ctx, t, U32.add(idx, 1), a1)
def x_take_slow(+ctx: X64Ctx, dsts: List<&2, U32>, src: U32, cnt: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +csm = x_ctx_csm(ctx)
  a2 = x_cs4(True{}, csm, em(XMovRI32{1, cnt}, em(XMovRR{2, 4}, x_lds(ctx, 7, x_ldv(ctx, 6, src, acc)))))
  x_scratch_io(False{}, ctx, dsts, 0, x_cs4(False{}, csm, em(XCallSym{"p111_rt_take"}, a2)))
def x_take_sh_loop(+is_chk: Bool, n: Nat, +idx: U32, +lbl_slow: U32, +lbase: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match n:
    case 0n: acc
    case 1n+p:
      +lok = U32.add(lbase, idx)
      a0 = em(XLoad{0, 7, U32.mul(idx, 8)}, acc)
      a1 = x_ifi(is_chk, a0, a => em(XJcc{9, lbl_slow},
          em(XTestRR{0, 0}, em(XJcc{4, lok}, em(XShift{9, 2, 57, False{}}, em(XMovRR{2, 0}, a))))),
        a => em(XJcc{9, lok}, em(XTestRR{0, 0}, a)))
      a2 = em(XLoad{2, 0, 0}, em(XAluRR{0, 0, 6}, em(XShift{9, 0, 21, False{}}, em(XShift{8, 0, 24, False{}}, a1))))
      a3 = em(XLabel{lok}, x_ifi(is_chk, a2,
          a => em(XJcc{3, lbl_slow}, em(XCmpRI{2, 16777200}, em(XAluRI{5, 2, 16777215}, a))),
          a => em(XStore{0, 0, 2}, em(XAluRI{0, 2, 1}, a))))
      x_take_sh_loop(is_chk, p, U32.add(idx, 1), lbl_slow, lbase, a3)
def x_emit_take_heap(+is_r: Bool, +ctx: X64Ctx, +dsts: List<&2, U32>, +src: U32, +cnt: U32, +lbl: U32, acc: List<&2,
  X64Inst>, cold: List<&2, X64Inst>) -> X64Acc:
  X64Ctx{_, _, _, _, _, _, _, _, _, +ho, _} = ctx
  +cls = Bool.pick(U32, U32.is_le(cnt, 1), 0,
    Bool.pick(U32, U32.is_eq(cnt, 2), 1, Bool.pick(U32, U32.is_le(cnt, 4), 2, 3)))
  +coff = U32.mul(cls, 8)
  +loff = U32.add(256, coff)
  +lbl_done = U32.add(lbl, 1)
  +lbl_sh = U32.add(lbl, 2)
  +lbl_sh1 = U32.add(lbl, 3)
  +lbl_free = U32.add(lbl, 4)
  +lbl_st = U32.add(lbl, 5)
  a2 = em(XJcc{5, lbl_sh}, em(XCmpRI{1, 2}, em(XShift{9, 1, 56, False{}}, em(XMovRR{1, 2}, x_ldv(ctx, 2, src, acc)))))
  a3 = em(XJcc{2, lbl_st}, em(XCmpRR{2, 0}, em(XMovRI32{0, ho}, x_m40(2, a2))))
  a4 = x_wh(Bool.not(is_r), a3, a => em(XJcc{3, lbl},
    em(XCmpRI{1, 32760}, em(XLoad{1, 6, loff}, em(XLoad{6, 7, 8}, x_lds(ctx, 7, a))))))
  a6 = x_take_load_fields(ctx, dsts, 0, x_mip(ctx, em(XLabel{lbl_free}, a4)))
  a8 = em(XLabel{lbl_done}, x_ifi(is_r, a6, a => x_stv(ctx, src, 2, a), a => em(XStore{6, coff, 2}, em(XStore{7, 0, 1},
    em(XLoad{1, 6, coff}, em(XStore{6, loff, 1},
        em(XAluRI{0, 1,
          Bool.pick(U32, U32.is_zero(cls), 1,
            Bool.pick(U32, U32.is_eq(cls, 1), 2, Bool.pick(U32, U32.is_eq(cls, 2), 4, 8)))},
          em(XLoad{1, 6, loff}, a))))))))
  b0 = em(XJmp{lbl_done}, x_wh(is_r, x_take_load_fields(ctx, dsts, 0, x_mip(ctx, em(XLabel{lbl_st}, cold))),
      a_1 => x_stv(ctx, src, 0, em(XAluRR{7, 0, 0}, a_1))))
  b1 = em(XJcc{5, lbl}, em(XCmpRI{1, 130}, em(XLabel{lbl_sh}, b0)))
  b2 = em(XAluRR{0, 1, 7}, em(XShift{8, 1, 3, False{}}, em(XMovRR{1, 2}, x_ldm(ctx, 7, x_m40(2, b1)))))
  b3 = em(XJcc{2, lbl}, em(XJcc{4, lbl_sh1},
    em(XCmpRI{6, 1}, em(XAluRI{5, 6, 16777215}, em(XMovRR{6, 0}, em(XLoad{0, 1, 0}, b2))))))
  b4 = em(XAluRR{0, 7, 0}, em(XShift{8, 0, 3, False{}}, em(XShift{9, 0, 24, False{}}, em(XMovRR{6, 7}, b3))))
  b5 = x_take_sh_loop(True{}, U32.to_nat(cnt), 0, lbl, U32.add(lbl, 6), b4)
  b6 = x_take_sh_loop(False{}, U32.to_nat(cnt), 0, 0, U32.add(U32.add(lbl, 6), cnt),
    em(XStore{1, 0, 0}, em(XAluRI{1, 0, 1}, em(XLoad{0, 1, 0}, b5))))
  b7 = em(XJmp{lbl_done}, x_wh(is_r, x_take_load_fields(ctx, dsts, 0, b6),
      a_1 => x_stv(ctx, src, 0, em(XAluRR{7, 0, 0}, a_1))))
  c1 = em(XJcc{2, lbl}, em(XCmpRR{0, 2},
    em(XMovRI32{2, ho}, em(XStore{4, 0, 2}, em(XShift{9, 0, 24, False{}}, em(XLabel{lbl_sh1}, b7))))))
  c2 = em(XJcc{3, lbl}, em(XCmpRI{2, 32760}, em(XLoad{2, 6, loff}, em(XLoad{6, 7, 8}, x_lds(ctx, 7, c1)))))
  c3 = em(XJcc{3, lbl}, em(XCmpRI{2, 32760}, em(XLoad{2, 6, 256}, c2)))
  c4 = em(XStore{6, 0, 2}, em(XLoad{2, 4, 0}, em(XStore{1, 0, 2}, em(XLoad{2, 6, 0}, c3))))
  c5 = em(XJmp{lbl_free}, em(XMovRR{2, 0}, em(XStore{6, 256, 2}, em(XAluRI{0, 2, 1}, em(XLoad{2, 6, 256}, c4)))))
  c6 = em(XJmp{lbl_done}, x_wh(is_r, x_take_slow(ctx, dsts, src, cnt, em(XLabel{lbl}, c5)),
      a_1 => x_stv(ctx, src, 0, em(XAluRR{7, 0, 0}, a_1))))
  X64Acc{a8, U32.add(U32.add(lbl, 6), U32.mul(cnt, 2)), c6}
def x_bor_deref(+ctx: X64Ctx, +lbl: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  a1 = em(XJcc{9, lbl}, em(XTestRR{2, 2},
    em(XAluRR{0, 7, 1}, em(XShift{8, 7, 3, False{}}, x_ldm(ctx, 1, x_m40(7, em(XMovRR{7, 2}, acc)))))))
  em(XLabel{lbl}, em(XAluRR{0, 7, 1},
    em(XShift{8, 7, 3, False{}}, em(XShift{9, 7, 24, False{}}, em(XLoad{7, 7, 0}, a1)))))
def x_emit_take_go(+is_o2: Bool, +is_r: Bool, +ctx: X64Ctx, +dsts: List<&2, U32>, +src: U32, +lbl: U32, +acc: List<&2,
  X64Inst>, +cold: List<&2, X64Inst>) -> X64Acc:
  match dsts:
    case Nil{}:
      low_if(X64Acc, is_o2, _ => X64Acc{acc, lbl, cold}, _ => X64Acc{x_take_slow(ctx, Nil{}, src, 0, acc), lbl, cold})
    case Con{+d0, Nil{}}:
      +is_bor = x_is_bor(ctx, src)
      low_if(X64Acc, Bool.or(is_bor, x_is_inline_take(ctx, 1)), _ => +l_done = U32.add(lbl, 1);
        a1 = em(XJcc{5, lbl}, em(XCmpRI{1, 1},
          em(XShift{9, 1, 56, False{}}, em(XMovRR{1, 2}, x_ldv(ctx, 2, src, acc)))));
        +a2 = em(XLabel{l_done}, x_wh(Bool.and(Bool.not(is_bor), is_r), x_stv(ctx, d0, 2, x_m40(2, a1)),
            a => x_stv(ctx, src, 0, em(XAluRR{7, 0, 0}, a))));
        x_if1(List<&2, X64Inst>, X64Acc, is_bor, em(XLabel{lbl}, cold), c => X64Acc{a2, U32.add(lbl, 3),
            em(XJmp{l_done}, x_take_load_fields(ctx, Con{d0, Nil{}}, 0, x_bor_deref(ctx, U32.add(lbl, 2), c)))},
          c => x_cold_join(a2, l_done, x_emit_take_heap(is_r, ctx, Con{d0, Nil{}}, src, 1, U32.add(lbl, 2), c,
              Nil{}))), _ => X64Acc{x_take_slow(ctx, Con{d0, Nil{}}, src, 1, acc), lbl, cold})
    case ds:
      +cnt = b5k_u32_list_len(ds)
      +is_bor = Bool.and(x_is_bor(ctx, src), Bool.and(U32.is_gt(cnt, 0), U32.is_le(cnt, 8)))
      low_if(X64Acc, Bool.or(is_bor, x_is_inline_take(ctx, cnt)), _ => low_if(X64Acc, is_bor,
        _ => X64Acc{x_take_load_fields(ctx, ds, 0, x_bor_deref(ctx, lbl, x_ldv(ctx, 2, src, acc))),
        U32.add(lbl, 1), cold}, _ => x_emit_take_heap(is_r, ctx, ds, src, cnt, lbl, acc, cold)),
        _ => X64Acc{x_take_slow(ctx, ds, src, cnt, acc), lbl, cold})
def x_rcsg(+is_keep: Bool, +is_arr: Bool, +ctx: X64Ctx, +reg: U32, +l_done: U32, +l_call: U32, +l_uniq: U32,
  acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  a1 = em(XJcc{9, l_uniq}, em(XTestRR{reg, reg},
    em(XJcc{4, l_done}, em(XShift{9, 1, 57, False{}}, em(XMovRR{1, reg}, acc)))))
  a2 = em(XAluRR{0, 1, 7}, x_ldm(ctx, 7,
    em(XShift{9, 1, 21, False{}}, em(XShift{8, 1, 24, False{}}, em(XMovRR{1, reg}, a1)))))
  a3 = em(XJcc{Bool.pick(U32, is_keep, 3, 6), l_call}, em(XCmpRI{7, Bool.pick(U32, is_keep, 16777214, 1)},
      em(XAluRI{5, 7, 16777215}, em(XMovRR{7, 2}, em(XLoad{2, 1, 0}, a2)))))
  em(Bool.pick(X64Inst, is_arr, XJmp{l_done}, XLabel{l_done}),
    em(XStore{1, 0, 2}, em(XAluRI{Bool.pick(U32, is_keep, 0, 1), 2, 1}, a3)))
def x_rc_shared(is_keep: Bool, ctx: X64Ctx, reg: U32, l_done: U32, +l_call: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  x_rcsg(is_keep, False{}, ctx, reg, l_done, l_call, l_call, acc)
def x_rcsc(ctx: X64Ctx, reg: U32, l_done: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  X64Ctx{_, _, _, _, _, _, _, _, _, +ho, _} = ctx
  em(XJcc{2, l_done}, em(XCmpRR{1, 2}, em(XMovRI32{2, ho}, x_m40(1, em(XMovRR{1, reg}, acc)))))

def x_sink_arr_fast(+ctx: X64Ctx, +sloc: U32, +l_done: U32, +l_call: U32, +l_uniq: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  X64Ctx{_, _, _, _, _, _, _, _, _, +ho, _} = ctx
  a4 = x_rcsg(False{}, True{}, ctx, sloc, l_done, l_call, l_uniq, acc)
  u1 = x_wh(Bool.not(x_no_dp_chk(ctx)), em(XLabel{l_uniq}, a4), a => em(XJcc{5, l_call},
    em(XCmpRI{1, 6}, em(XShift{9, 1, 56, False{}}, em(XMovRR{1, sloc}, a)))))
  u2 = em(XJcc{7, l_call}, em(XCmpRI{1, 11},
    em(XAluRI{5, 1, 31}, em(XShift{9, 1, 40, False{}}, em(XMovRR{1, sloc}, u1)))))
  u3 = em(XJcc{2, l_done}, em(XCmpRR{2, 0}, em(XMovRI32{0, ho}, x_m40(2, em(XMovRR{2, sloc}, u2)))))
  u4 = em(XAluRR{0, 0, 7}, em(XShift{8, 0, 3, False{}}, em(XMovRR{0, 1}, em(XLoad{7, 7, 8}, x_lds(ctx, 7, u3)))))
  u5 = em(XJcc{5, l_call}, em(XTestRR{6, 6}, em(XLoad{6, 0, 256}, u4)))
  u6 = em(XStore{0, 0, 2}, em(XLoad{6, 0, 0}, u5))
  u7 = em(XStore{7, 0, 6}, em(XAluRR{0, 7, 2}, em(XShift{8, 2, 3, False{}}, x_ldm(ctx, 7, u6))))
  em(XLabel{l_done}, em(XStore{0, 256, 7}, em(XShift{8, 7, 0, True{}}, em(XMovRI32{7, 1}, u7))))
def x_ercr(is_k: Bool, in_rt: Bool, +ctx: X64Ctx, +dst: U32, +src: U32, +lbl: U32, acc: List<&2, X64Inst>,
  +cold: List<&2, X64Inst>) -> X64Acc:
  match is_k in_rt:
    case +ik False{}:
      +csm = x_ctx_csm(ctx)
      sym = Bool.pick(String, ik, "p111_rt_keep", "p111_rt_sink")
      a1 = x_cs4(False{}, csm, em(XCallSym{sym}, x_cs4(True{}, csm, x_lds(ctx, 7, x_ldv(ctx, 6, src, acc)))))
      X64Acc{x_wh(ik, a1, a => x_stv(ctx, dst, 0, a)), lbl, cold}
    case True{} True{}:
      +dloc = x_loc(ctx, dst)
      +sloc = x_loc(ctx, src)
      +both_g = Bool.and(x_gpr(dloc), x_gpr(sloc))
      +l_call = U32.add(lbl, 1)
      +reg = Bool.pick(U32, both_g, dloc, 0)
      a0 = x_ifi(both_g, acc, a => x_eif(U32.is_ne(dloc, sloc), XMovRR{dloc, sloc}, a), a => x_ldv(ctx, 0, src, a))
      a2 = x_wh(Bool.not(both_g), x_rc_shared(True{}, ctx, reg, lbl, l_call, a0), a => x_stv(ctx, dst, 0, a))
      X64Acc{a2, U32.add(lbl, 2), x_crt(ctx, "p111_rt_keep", l_call, lbl,
        a => em(XMovRR{6, reg}, x_rcsc(ctx, reg, lbl, a)), a => x_eif(both_g, XMovRR{dloc, 0}, a), cold)}
    case False{} True{}:
      +sloc = x_loc(ctx, src)
      +is_g = x_gpr(sloc)
      +l_call = U32.add(lbl, 1)
      x_if1(List<&2, X64Inst>, X64Acc, Bool.and(is_g, x_unha(Bool, x_hoist_of(ctx, src), _ => _ => sc => sc)), acc,
        a => X64Acc{x_sink_arr_fast(ctx, sloc, lbl, l_call, U32.add(lbl, 2), a), U32.add(lbl, 3),
          x_crt(ctx, "p111_rt_sink", l_call, lbl, c => em(XMovRR{6, sloc}, c), c => c, cold)},
        a => +reg = Bool.pick(U32, is_g, sloc, 6);
        X64Acc{x_rc_shared(False{}, ctx, reg, lbl, l_call, x_wh(Bool.not(is_g), a, a_1 => x_ldv(ctx, 6, src, a_1))),
          U32.add(lbl, 2), x_crt(ctx, "p111_rt_sink", l_call, lbl,
            c => x_eif(is_g, XMovRR{6, sloc}, x_rcsc(ctx, reg, lbl, c)), c => c, cold)})
def x_ercs(+is_k: Bool, is_o2: Bool, is_sc: Bool, +ctx: X64Ctx, +dst: U32, +src: U32, +lbl: U32,
  acc: List<&2, X64Inst>, +cold: List<&2, X64Inst>) -> X64Acc:
  match is_o2 is_sc:
    case False{} _:
      a0 = em(XCallSym{Bool.pick(String, is_k, "p111_rt_keep", "p111_rt_sink")}, x_lds(ctx, 7, x_ldv(ctx, 6, src, acc)))
      X64Acc{x_wh(is_k, a0, a => x_stv(ctx, dst, 0, a)), lbl, cold}
    case True{} True{}: X64Acc{x_wh(is_k, acc, a => x_ecp(ctx, dst, src, a)), lbl, cold}
    case True{} False{}: x_ercr(is_k, x_irt(ctx), ctx, dst, src, lbl, acc, cold)
def x_store_head(ctx: X64Ctx, dsts: List<&2, U32>, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match dsts:
    case Con{d, _}: x_stv(ctx, d, 0, acc)
    case Nil{}: acc
def x_arr_slow_pair(+ctx: X64Ctx, dsts: List<&2, U32>, aop: U32, +args: List<&2, U32>, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  x_scratch_io(False{}, ctx, dsts, 0, x_rtsc(ctx, True{}, "p113_rt_array_pair", aop, args, b5k_u32_list_len(args), acc))
def x_arr_slow_one(+ctx: X64Ctx, sym: String, dsts: List<&2, U32>, aop: U32, +args: List<&2, U32>, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  x_store_head(ctx, dsts, x_rtsc(ctx, False{}, sym, aop, args, b5k_u32_list_len(args), acc))
def x_arr_slow_get_val(+ctx: X64Ctx, +dv: U32, +args: List<&2, U32>, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +dloc = x_loc(ctx, dv)
  x_ifi(x_xmm(dloc), x_rtsc(ctx, True{}, "p113_rt_array_pair", 72, args, 2, acc),
    a => em(XXmmLoad{U32.sub(dloc, 20), 4, 8}, a), a => x_stv(ctx, dv, 0, em(XLoad{0, 4, 8}, a)))
def x_arr_spec(is_take: Bool, +ctx: X64Ctx, +dsts: List<&2, U32>, +kind: U32, args: List<&2, U32>, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match args:
    case Nil{}: acc
    case Con{v, _}:
      +csm = x_ctx_csm(ctx)
      a1 = em(XMovRI32{6, kind}, x_lds(ctx, 7, x_ldv(ctx, 2, v, acc)))
      x_ifi(is_take, a1, a => x_scratch_io(False{}, ctx, dsts, 0,
          x_cs4(False{}, csm, em(XCallSym{"p111_rt_special_take"},
              em(XMovRI32{8, Bool.pick(U32, U32.is_eq(kind, 8), 1, 2)}, x_cs4(True{}, csm, em(XMovRR{1, 4}, a)))))),
        a => x_store_head(ctx, dsts, x_cs4(False{}, csm, em(XCallSym{"p111_rt_special_test"}, x_cs4(True{}, csm, a)))))
def x_arr_slow(+ctx: X64Ctx, +aop: U32, +dsts: List<&2, U32>, +args: List<&2, U32>, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match aop dsts:
    case 78 Con{dv, _}: x_arr_slow_get_val(ctx, dv, args, acc)
    case 78 Nil{}: acc
    case _ _:
      x_ifi(Bool.and(U32.is_ge(aop, 7), U32.is_le(aop, 9)), acc,
        a => x_arr_slow_one(ctx, "p111_rt_special_ctor", dsts, aop, args, a),
        a => x_if1(List<&2, X64Inst>, List<&2, X64Inst>,
          Bool.or(U32.is_eq(aop, 71), Bool.or(U32.is_eq(aop, 73), U32.is_eq(aop, 79))), a,
          a1 => x_arr_slow_one(ctx, "p111_rt_op", dsts, Bool.pick(U32, U32.is_eq(aop, 79), 73, aop), args, a1),
          a1 => x_if1(List<&2, X64Inst>, List<&2, X64Inst>, Bool.or(Bool.and(U32.is_ge(aop, 208), U32.is_le(aop, 209)),
              Bool.and(U32.is_ge(aop, 218), U32.is_le(aop, 219))), a1,
            a2 => x_arr_spec(U32.is_ge(aop, 210), ctx, dsts, U32.mod(aop, 10), args, a2),
            a2 => x_ifi(Bool.and(U32.is_ge(aop, 100), U32.is_lt(aop, 200)), a2,
              a3 => x_arr_slow_one(ctx, "p111_rt_op", dsts, U32.sub(aop, 100), args, a3),
                a3 => x_arr_slow_pair(ctx, dsts, aop, args, a3)))))
def x_arr_sz_r0(acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  em(XShift{8, 0, 0, True{}}, em(XMovRI32{0, 1},
    em(XAluRI{5, 1, 31}, em(XShift{9, 1, 40, False{}}, em(XMovRR{1, 6}, acc)))))
def x_arr_unsh_ptr(ctx: X64Ctx, +l_unsh: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  a3 = em(XJcc{9, l_unsh}, em(XTestRR{6, 6}, x_m40(0, em(XMovRR{0, 6}, x_ldm(ctx, 7, acc)))))
  em(XLabel{l_unsh}, em(XShift{9, 0, 24, False{}},
    em(XLoad{0, 0, 0}, em(XAluRR{0, 0, 7}, em(XShift{8, 0, 3, False{}}, a3)))))
def x_opt_store_arr(+ctx: X64Ctx, +da: U32, a: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  x_wh(U32.is_ne(x_loc(ctx, da), x_loc(ctx, a)), acc, a1 => x_stv(ctx, da, 6, a1))
def x_arr_set_val(+is_sc: Bool, +ctx: X64Ctx, +v: U32, +l_slow: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +vloc = x_loc(ctx, v)
  +is_g = x_gpr(vloc)
  +vr = Bool.pick(U32, is_g, vloc, 0)
  x_ifi(Bool.and(is_sc, x_xmm(vloc)), acc, a => em(XXmmStore{7, 0, U32.sub(vloc, 20)}, a),
    a => em(XStore{7, 0, vr}, x_wh(Bool.not(is_sc), x_wh(Bool.not(is_g), a, a_1 => x_ldv(ctx, 0, v, a_1)),
        a0 => em(XJcc{4, l_slow}, em(XCmpRI{1, 2}, em(XShift{9, 1, 56, False{}}, em(XMovRR{1, vr}, a0)))))))
def x_hoist_store(+loc: U32, +src: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  em(Bool.pick(X64Inst, U32.is_lt(loc, 16), XMovRR{loc, src}, XStore{5, loc, src}), acc)
def x_arr_elem_ptr_sel(hoist: Bool, +ctx: X64Ctx, dp: U32, mk: U32, a: U32, +i: U32, +l_slow: U32, l_unsh: U32,
  acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  x_ifi(hoist, acc, a0 => (+dp_1 = dp; +mk_1 = mk; +dp_r = U32.is_lt(dp_1, 16); +dr = Bool.pick(U32, dp_r, dp_1,
      2); a1 = x_wh(Bool.not(x_no_dp_chk(ctx)), x_eif(Bool.not(dp_r), XLoad{2, 5, dp_1}, x_ldv(ctx, 7, i, a0)),
          a0_1 => em(XJcc{4, l_slow}, em(XTestRR{dr, dr}, a0_1))); a2 = x_ifi(U32.is_lt(mk_1, 16), a1,
            a_1 => em(XAluRR{5, 7, mk_1}, a_1), a_1 => x_wh(U32.is_ne(mk_1, 65535), a_1,
                a0_1 => em(XAluRR{5, 7, 0}, em(XLoad{0, 5, mk_1}, a0_1)))); em(XAluRR{0, 7, dr},
                  em(XShift{8, 7, 3, False{}}, a2))),
    a0 => (+lbl_unsh = l_unsh; a2m = em(XAluRR{5, 2, 0}, em(XAluRI{1, 0, 1},
        x_arr_sz_r0(em(XJcc{5, l_slow}, em(XCmpRI{0, 6}, em(XAluRI{5, 0, 127}, em(XShift{9, 0, 56, False{}},
                em(XMovRR{0, 6}, x_ldv(ctx, 2, i, x_ldv(ctx, 6, a, a0)))))))))); em(XAluRR{0, 7, 0},
            em(XShift{8, 0, 3, False{}}, em(XAluRR{0, 0, 2}, x_arr_unsh_ptr(ctx, lbl_unsh, a2m))))))
def x_opt_store_arr_sel(hoist: Bool, +ctx: X64Ctx, +da: U32, +a: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  x_ifi(hoist, acc, a0 => x_ecp(ctx, da, a, a0), a0 => x_opt_store_arr(ctx, da, a, a0))
def x_arr_cold_fin(fast: Bool, inval_ho: Bool, +ctx: X64Ctx, dp: U32, +lbl: U32, done_off: U32, lbl_inc: U32,
  hot: List<&2, X64Inst>, cold: List<&2, X64Inst>, slow_fn: List<&2, X64Inst> -> List<&2, X64Inst>) -> X64Acc:
  match fast:
    case True{}: X64Acc{hot, lbl, cold}
    case False{}:
      +l_done = U32.add(lbl, done_off)
      c0 = x_ivcs(ctx, x_wh(inval_ho, slow_fn(em(XLabel{lbl}, cold)),
        a => x_hoist_store(dp, 0, em(XAluRR{7, 0, 0}, a))))
      X64Acc{em(XLabel{l_done}, hot), U32.add(lbl, lbl_inc), em(XJmp{l_done}, c0)}
def x_arr_set_go(+skip_old: Bool, +ctx: X64Ctx, dst: U32, dsts: List<&2, U32>, args: List<&2, U32>, +a: U32, i: U32,
  +v: U32, +lbl: U32, acc: List<&2, X64Inst>, cold: List<&2, X64Inst>) -> X64Acc:
  +dp = x_hoist_slot(True{}, ctx, a)
  +ho = U32.is_ne(dp, 0)
  a1 = x_arr_elem_ptr_sel(ho, ctx, dp, x_hoist_slot(False{}, ctx, a), a, i, lbl, U32.add(lbl, 1), acc)
  a2 = x_wh(Bool.not(skip_old), a1, a0 => em(XJcc{5, lbl}, em(XShift{9, 0, 57, False{}}, em(XLoad{0, 7, 0}, a0))))
  a3 = x_opt_store_arr_sel(ho, ctx, dst, a, x_arr_set_val(Bool.or(skip_old, x_sc(ctx, v)), ctx, v, lbl, a2))
  x_arr_cold_fin(Bool.and(ho, Bool.and(skip_old, x_no_dp_chk(ctx))), ho, ctx, dp, lbl, 2, 3, a3, cold,
    c => x_arr_slow_one(ctx, "p111_rt_op", dsts, 73, args, c))
def x_fill_stores(+is_xmm: Bool, n: Nat, +off: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match n:
    case 0n: acc
    case 1n+p:
      x_fill_stores(is_xmm, p, U32.add(off, Bool.pick(U32, is_xmm, 16, 8)),
        Con{Bool.pick(X64Inst, is_xmm, XXmmStore{7, off, 16}, XStore{7, off, 0}), acc})
def x_arr_new_fill(is_z: Bool, c: U32, nw: U32, +l_loop: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match is_z c:
    case _ 0: x_fill_stores(False{}, 1n, 0, acc)
    case _ 1: x_fill_stores(False{}, 2n, 0, acc)
    case _ 2: x_fill_stores(False{}, 4n, 0, acc)
    case True{} 3: x_fill_stores(True{}, 4n, 0, em(XXmmRR{6, 0, 0}, acc))
    case True{} _:
      em(XJcc{5, l_loop}, em(XAluRI{1, 1, 1}, em(XAluRI{0, 7, 128}, x_fill_stores(True{}, 8n, 0,
        em(XLabel{l_loop}, em(XMovRI32{1, U32.shrn(nw, 4n)}, em(XXmmRR{6, 0, 0}, acc)))))))
    case False{} _:
      em(XJcc{5, l_loop}, em(XAluRI{1, 1, 1}, em(XAluRI{0, 7, 64},
        x_fill_stores(False{}, 8n, 0, em(XLabel{l_loop}, em(XMovRI32{1, U32.shrn(nw, 3n)}, acc))))))
def x_arr_get_go(+has_da: Bool, +ctx: X64Ctx, +da: U32, +dv: U32, +a: U32, +i: U32, +dsts: List<&2, U32>,
  +args: List<&2, U32>, +lbl: U32, acc: List<&2, X64Inst>, +cold: List<&2, X64Inst>) -> X64Acc:
  +dp = x_hoist_slot(True{}, ctx, a)
  +ho = U32.is_ne(dp, 0)
  +dl = x_loc(ctx, dv)
  +skip_ld = Bool.or(x_is_num_use(ctx, dv), Bool.or(x_sc(ctx, dv),
    x_unha(Bool, x_hoist_of(ctx, a), _ => _ => sc => sc)))
  +is_xm = Bool.and(x_xmm(dl), skip_ld)
  +dl_1 = x_loc(ctx, dv)
  +mk = x_hoist_slot(False{}, ctx, a)
  +dp_r = U32.is_lt(dp, 16)
  +no_slow = Bool.and(ho, Bool.and(skip_ld, x_no_dp_chk(ctx)))
  ok1 = Bool.and(x_gpr(dl_1),
    Bool.and(U32.is_ne(dl_1, 7),
      Bool.and(U32.is_ne(dl_1, 1), Bool.and(U32.is_ne(dl_1, 2), Bool.or(ho, U32.is_ne(dl_1, 6))))))
  ok2 = Bool.and(U32.is_ne(dl_1, x_loc(ctx, a)),
    Bool.and(U32.is_ne(dl_1, x_loc(ctx, i)), Bool.or(Bool.not(has_da), U32.is_ne(dl_1, x_loc(ctx, da)))))
  +fl_ok = Bool.and(no_slow, Bool.and(x_gpr(dl_1), Bool.and(U32.is_ne(dl_1, 0),
    Bool.and(U32.is_ne(dl_1, 2), Bool.and(U32.is_ne(dl_1, dp), Bool.and(U32.is_ne(dl_1, mk),
      Bool.or(Bool.not(has_da), Bool.and(U32.is_ne(dl_1, x_loc(ctx, a)), U32.is_ne(dl_1, x_loc(ctx, da))))))))))
  +dr = Bool.pick(U32, Bool.or(fl_ok, Bool.and(ok1, ok2)), dl_1, 0)
  +fast_base = Bool.and(no_slow, Bool.and(dp_r, U32.is_eq(mk, 65535)))
  a1 = x_ifi(is_xm, acc, a0 => +xr = U32.sub(dl, 20);
    x_ifi(fast_base, a0, a_ => em(XXmmLoad{xr, 7, 0},
        em(XAluRR{0, 7, dp}, em(XShift{8, 7, 3, False{}}, x_ldv(ctx, 7, i, a_)))),
      a_ => em(XXmmLoad{xr, 7, 0}, x_arr_elem_ptr_sel(ho, ctx, dp, mk, a, i, lbl, U32.add(lbl, 1), a_))),
        a0 => x_if1(List<&2, X64Inst>, List<&2, X64Inst>, fl_ok, a0,
        a_ => +am = x_ifi(U32.is_lt(mk, 16), x_ldv(ctx, dr, i, a_), a_1 => em(XAluRR{5, dr, mk}, a_1),
            a_1 => x_wh(U32.is_ne(mk, 65535), a_1, a_2 => em(XAluRR{5, dr, 0}, em(XLoad{0, 5, mk}, a_2))));
          em(XLoad{dr, dr, 0}, em(XAluRR{0, dr, Bool.pick(U32, dp_r, dp, 2)},
            em(XShift{8, dr, 3, False{}}, x_eif(Bool.not(dp_r), XLoad{2, 5, dp}, am)))),
        a_ => em(XLoad{dr, 7, 0}, x_arr_elem_ptr_sel(ho, ctx, dp, mk, a, i, lbl, U32.add(lbl, 1), a_))))
  a2 = x_wh(Bool.not(skip_ld), a1, a0 => x_rc_shared(True{}, ctx, dr, U32.add(lbl, 3), lbl, a0))
  a2b = x_wh(has_da, a2, a0 => x_opt_store_arr_sel(ho, ctx, da, a, a0))
  a3 = x_wh(Bool.not(is_xm), a2b, a0 => x_stv(ctx, dv, dr, a0))
  x_arr_cold_fin(Bool.and(ho, Bool.and(skip_ld, x_no_dp_chk(ctx))), False{}, ctx, 0, lbl, 2, 4, a3, cold,
    c => x_ifi(has_da, c, c0 => x_arr_slow_pair(ctx, dsts, 72, args, c0), c0 => x_arr_slow_get_val(ctx, dv, args, c0)))
def x_arr_rmw_ir_slow(+ctx: X64Ctx, da: U32, a: U32, +i: U32, cv: U32, +bop: U32, +rc: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  +csm = x_ctx_csm(ctx)
  s1 = em(XLoad{0, 4, 8}, x_arr_slow_pair(ctx, Nil{}, 72, [a, i], acc))
  s1b = x_ifi(U32.is_ne(rc, 0), s1, s => em(XAluRI{bop, 0, U32.sub(rc, 1)}, s),
    s => em(XAluRR{bop, 0, 1}, x_ldv(ctx, 1, cv, s)))
  s3 = x_lds(ctx, 7, em(XStore{4, 8, 1}, x_ldv(ctx, 1, i, em(XStore{4, 16, 0}, x_mask32(0, s1b)))))
  s4 = x_cs4(True{}, csm, em(XMovRI32{1, 3}, em(XMovRR{2, 4}, em(XMovRI32{6, 73}, s3))))
  x_stv(ctx, da, 0, x_cs4(False{}, csm, em(XCallSym{"p111_rt_op"}, s4)))
def x_arr_rmw_ir(+ctx: X64Ctx, +da: U32, +a: U32, +i: U32, +cv: U32, +bop: U32, +rc: U32, +dp: U32, +lbl: U32,
  acc: List<&2, X64Inst>, +cold: List<&2, X64Inst>) -> X64Acc:
  +ho = U32.is_ne(dp, 0)
  x_if1(List<&2, X64Inst>, X64Acc, U32.is_ne(rc, 0), acc, a0 => f1 = em(XLoad{0, 7, 0},
    x_arr_elem_ptr_sel(ho, ctx, dp, x_hoist_slot(False{}, ctx, a), a, i, lbl, U32.add(lbl, 1), a0));
    f2 = x_wh(Bool.not(ho), f1, a1 => em(XJcc{5, lbl}, em(XShift{9, 1, 57, False{}}, em(XMovRR{1, 0}, a1))));
    f3 = x_opt_store_arr_sel(ho, ctx, da, a, em(XStore{7, 0, 0}, x_mask32(0, em(XAluRI{bop, 0, U32.sub(rc, 1)}, f2))));
    x_arr_cold_fin(Bool.and(ho, x_no_dp_chk(ctx)), ho, ctx, dp, lbl, 2, 3, f3, cold,
      c => x_arr_rmw_ir_slow(ctx, da, a, i, cv, bop, rc, c)),
        a0 => X64Acc{x_arr_rmw_ir_slow(ctx, da, a, i, cv, bop, rc, a0), lbl, cold})
def x_sa_idx_ptr(+ctx: X64Ctx, +buf: U32, +i: U32, +c: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +bl = x_loc(ctx, buf)
  +mask = U32.sub(U32.shln(1, U32.to_nat(c)), 1)
  +a2 = em(XShift{8, 7, 3, False{}}, em(XAluRI{5, 7, mask}, x_ldv(ctx, 7, i, acc)))
  Bool.pick(List<&2, X64Inst>, x_gpr(bl), em(XAluRR{0, 7, bl}, a2), em(XAluRR{0, 7, 2}, x_ldv(ctx, 2, buf, a2)))
def x_sa_new(+ctx: X64Ctx, consts: RaVec<U32>, aop: U32, buf: U32, +vv: U32, +lbl: U32, acc: List<&2, X64Inst>,
  cold: List<&2, X64Inst>) -> X64Acc:
  +c = U32.sub(aop, 1000)
  +nw = U32.shln(1, U32.to_nat(c))
  +is_z = U32.is_eq(x_const_val(ctx, consts, vv), 1)
  +a1 = x_ldv(ctx, 7, buf, x_ldv(ctx, 0, vv, acc))
  +use_rtz = Bool.and(Bool.not(is_z), U32.is_ge(c, 3))
  a_rtz = em(XLabel{U32.add(lbl, 3)}, x_arr_new_fill(False{}, c, nw, U32.add(lbl, 2),
    em(XLabel{U32.add(lbl, 1)}, em(XJmp{U32.add(lbl, 3)},
    x_arr_new_fill(True{}, c, nw, lbl, em(XJcc{5, U32.add(lbl, 1)}, em(XTestRR{0, 0}, a1)))))))
  X64Acc{Bool.pick(List<&2, X64Inst>, use_rtz, a_rtz, x_arr_new_fill(is_z, c, nw, lbl, a1)), U32.add(lbl, 4), cold}
def x_emit_sa_arrop(+ctx: X64Ctx, +consts: RaVec<U32>, +aop: U32, dsts: List<&2, U32>, args: List<&2, U32>, +lbl: U32,
  +acc: List<&2, X64Inst>, +cold: List<&2, X64Inst>) -> X64Acc:
  match dsts args:
    case _ Con{buf, Con{+i, Con{+v, _}}}:
      low_if(X64Acc, U32.is_ge(aop, 1200), _ => +vl = x_loc(ctx, v);
        +a1 = x_sa_idx_ptr(ctx, buf, i, U32.sub(aop, 1200), acc);
        X64Acc{Bool.pick(List<&2, X64Inst>, x_gpr(vl), em(XStore{7, 0, vl}, a1),
        em(XStore{7, 0, 0}, x_ldv(ctx, 0, v, a1))), lbl, cold}, _ => X64Acc{acc, lbl, cold})
    case Con{+dv, _} Con{+buf, Con{+i, Nil{}}}:
      low_if(X64Acc, U32.is_ge(aop, 1100), _ => +dl = x_loc(ctx, dv);
        +dr = Bool.pick(U32, Bool.and(x_gpr(dl), U32.is_ne(dl, 7)), dl, 0);
        X64Acc{x_stv(ctx, dv, dr, em(XLoad{dr, 7, 0}, x_sa_idx_ptr(ctx, buf, i, U32.sub(aop, 1100), acc))), lbl, cold},
        _ => x_sa_new(ctx, consts, aop, buf, i, lbl, acc, cold))
    case Nil{} Con{buf, Con{vv, Nil{}}}:
      low_if(X64Acc, U32.is_lt(aop, 1100), _ => x_sa_new(ctx, consts, aop, buf, vv, lbl, acc, cold),
        _ => X64Acc{acc, lbl, cold})
    case _ _: X64Acc{acc, lbl, cold}
def x_earr(is_o2: Bool, +ctx: X64Ctx, +consts: RaVec<U32>, uc: RaVec<U32>, +aop: U32, +dsts: List<&2, U32>,
  +args: List<&2, U32>, +lbl: U32, +acc: List<&2, X64Inst>, +cold: List<&2, X64Inst>) -> X64Acc:
  match is_o2 aop dsts args:
    case False{} _ _ _: X64Acc{x_arr_slow(ctx, aop, dsts, args, acc), lbl, cold}
    case True{} 71 Con{+dst, _} Con{vd, Con{+vv, _}}:
      +dc = x_const_val(ctx, consts, vd)
      +c = U32.sub(dc, 1)
      low_if(X64Acc, Bool.and(U32.is_ne(dc, 0), U32.is_le(c, 12)),
        _ => +is_z = U32.is_eq(x_const_val(ctx, consts, vv), 1);
        +coff = U32.mul(c, 8);
        +nw = U32.shln(1, U32.to_nat(c));
        a1 = x_wh(Bool.not(Bool.or(is_z, x_sc(ctx, vv))), x_ldv(ctx, 0, vv, acc),
          a => em(XJcc{5, lbl}, em(XShift{9, 1, 57, False{}}, em(XMovRR{1, 0}, a))));
        a7 = x_stv(ctx, dst, 0, em(XAluRR{6, 0, 2}, em(XMovRI64{0, 0, U32.or(100663296, U32.shln(c, 8n))},
              x_arr_new_fill(is_z, c, nw, U32.add(lbl, 2), x_fl_pop(ctx, coff, U32.add(256, coff), nw, lbl, a1)))));
        x_arr_cold_fin(False{}, False{}, ctx, 0, lbl, 1, 3, a7, cold,
          cl => x_arr_slow_one(ctx, "p111_rt_op", dsts, 71, args, cl)),
            _ => X64Acc{x_arr_slow_one(ctx, "p111_rt_op", dsts, 71, args, acc), lbl, cold})
    case True{} 72 Con{da, Con{dv, _}} Con{a, Con{i, _}}:
      x_arr_get_go(True{}, ctx, da, dv, a, i, dsts, args, lbl, acc, cold)
    case True{} 73 Con{dst, _} Con{+a, Con{i, Con{+v, _}}}:
      x_arr_set_go(Bool.or(x_unha(Bool, x_hoist_of(ctx, a), _ => _ => sc => sc),
        Bool.or(U32.is_eq(x_sc_tag(ctx, v), 2), x_is_num_use(ctx, v))), ctx, dst, dsts, args, a, i, v, lbl, acc, cold)
    case True{} 79 Con{dst, _} Con{+a, Con{i, Con{+v, _}}}:
      x_arr_set_go(True{}, ctx, dst, dsts, args, a, i, v, lbl, acc, cold)
    case True{} 74 Con{da, Con{+dold, _}} Con{+a, Con{i, Con{+v, _}}}:
      +dead_old = U32.is_zero(x_gu(x_vd(ctx), dold, uc))
      +dp = x_hoist_slot(True{}, ctx, a)
      +ho = U32.is_ne(dp, 0)
      +vsc = Bool.or(x_sc(ctx, v), Bool.or(x_is_num_use(ctx, v), x_unha(Bool, x_hoist_of(ctx, a), _ => _ => sc => sc)))
      a1_1 = x_eif(Bool.not(dead_old), XLoad{2, 7, 0},
        x_arr_elem_ptr_sel(ho, ctx, dp, x_hoist_slot(False{}, ctx, a), a, i, lbl, U32.add(lbl, 1), acc))
      a2 = x_opt_store_arr_sel(ho, ctx, da, a, x_arr_set_val(vsc, ctx, v, lbl, a1_1))
      a2c = x_wh(Bool.not(dead_old), a2, a0 => x_stv(ctx, dold, 2, a0))
      x_arr_cold_fin(Bool.and(ho, Bool.and(vsc, x_no_dp_chk(ctx))), ho, ctx, dp, lbl, 2, 3, a2c, cold,
        c_1 => x_arr_slow_pair(ctx, dsts, 74, args, c_1))
    case True{} 75 Con{da, Con{dsz, _}} Con{+a, _}:
      X64Acc{x_stv(ctx, dsz, 0, x_opt_store_arr(ctx, da, a, x_arr_sz_r0(x_ldv(ctx, 6, a, acc)))), lbl, cold}
    case True{} 78 Con{dv, _} Con{a, Con{i, _}}: x_arr_get_go(False{}, ctx, 0, dv, a, i, dsts, args, lbl, acc, cold)
    case True{} 80 Con{da, _} Con{+a, Con{i, Con{+cv, _}}}:
      x_arr_rmw_ir(ctx, da, a, i, cv, 0, x_const_val(ctx, consts, cv), x_hoist_slot(True{}, ctx, a), lbl, acc, cold)
    case True{} 81 Con{da, _} Con{+a, Con{i, Con{+cv, _}}}:
      x_arr_rmw_ir(ctx, da, a, i, cv, 1, x_const_val(ctx, consts, cv), x_hoist_slot(True{}, ctx, a), lbl, acc, cold)
    case _ _ _ _:
      Bool.pick(X64Acc, U32.is_ge(aop, 1000), x_emit_sa_arrop(ctx, consts, aop, dsts, args, lbl, acc, cold),
        X64Acc{x_arr_slow(ctx, aop, dsts, args, acc), lbl, cold})
def x_clr_const(vd: Nat, v: U32, cs: RaVec<U32>) -> RaVec<U32>:
  match cs:
    case RVEmpty{}: RVEmpty{}
    case _: x_su(vd, v, 0, cs)
def x_clr_op(vd: Nat, op: IrOp, cs: RaVec<U32>) -> RaVec<U32>:
  match cs:
    case RVEmpty{}: RVEmpty{}
    case _: ra_vec_set_all(U32, vd, 0, opt_op_dsts(op), cs)
def x_set_const(ok: Bool, vd: Nat, dst: U32, val: U32, cs: RaVec<U32>) -> RaVec<U32>:
  match ok:
    case True{}: x_su(vd, dst, U32.add(val, 1), cs)
    case False{}: x_clr_const(vd, dst, cs)
def x_upd_consts(is_o2: Bool, vd: Nat, op: IrOp, cs: RaVec<U32>) -> RaVec<U32>:
  match is_o2 op:
    case False{} _: cs
    case True{} IConst{dst, +val}: x_set_const(U32.is_lt(val, 2147483647), vd, dst, val, cs)
    case True{} _: x_clr_op(vd, op, cs)
def x_upd_fconsts(is_o2: Bool, +ctx: X64Ctx, +vd: Nat, consts: RaVec<U32>, op: IrOp, fcs: RaVec<U32>) -> RaVec<U32>:
  match is_o2 op:
    case False{} _: fcs
    case True{} IUn{dst, 4, src}:
      +rc = x_const_val(ctx, consts, src)
      +c = U32.sub(rc, 1)
      x_set_const(Bool.and(U32.is_gt(rc, 1), U32.is_le(c, 65535)), vd, dst, c, fcs)
    case True{} _: x_clr_op(vd, op, fcs)
def x_ub_min(+a: U32, +b: U32) -> U32:
  Bool.pick(U32, U32.is_zero(a), b, Bool.pick(U32, U32.is_zero(b), a, U32.min(a, b)))
def x_upd_ub(is_o2: Bool, +ctx: X64Ctx, +vd: Nat, +consts: RaVec<U32>, op: IrOp, +ub: RaVec<U32>) -> RaVec<U32>:
  match is_o2 op:
    case False{} _: ub
    case True{} IConst{dst, +val}: x_set_const(U32.is_lt(val, 4294967295), vd, dst, val, ub)
    case True{} ICopy{+dst, src}:
      +u = x_gu(vd, src, ub)
      Bool.pick(RaVec<U32>, U32.is_ne(u, 0), x_su(vd, dst, u, ub), x_clr_const(vd, dst, ub))
    case True{} ICmp{dst, _, _, _}: x_su(vd, dst, 2, ub)
    case True{} IBin{+dst, 5, +l, +r}:
      +rc = x_const_val(ctx, consts, r)
      +lc = x_const_val(ctx, consts, l)
      +rb = Bool.pick(U32, Bool.and(U32.is_ne(rc, 0), U32.is_lt(U32.sub(rc, 1), 2147483648)), rc, 0)
      +lb = Bool.pick(U32, Bool.and(U32.is_ne(lc, 0), U32.is_lt(U32.sub(lc, 1), 2147483648)), lc, 0)
      +b = x_ub_min(x_ub_min(rb, lb), x_ub_min(x_gu(vd, l, ub), x_gu(vd, r, ub)))
      Bool.pick(RaVec<U32>, U32.is_ne(b, 0), x_su(vd, dst, b, ub), x_clr_const(vd, dst, ub))
    case True{} IBin{+dst, 4, _, r}:
      +rc = x_const_val(ctx, consts, r)
      Bool.pick(RaVec<U32>, U32.is_ge(rc, 2), x_su(vd, dst, U32.sub(rc, 1), ub), x_clr_const(vd, dst, ub))
    case True{} IBin{+dst, 9, l, r}:
      +rc = x_const_val(ctx, consts, r)
      +s = U32.sub(rc, 1)
      +ul = x_gu(vd, l, ub)
      +hi = Bool.pick(U32, U32.is_ne(ul, 0), U32.sub(ul, 1), 4294967295)
      Bool.pick(RaVec<U32>, Bool.and(U32.is_ge(rc, 2), U32.is_le(rc, 32)),
        x_su(vd, dst, U32.add(U32.shrn(hi, U32.to_nat(s)), 1), ub),
        x_clr_const(vd, dst, ub))
    case True{} IBin{+dst, 3, _, r}:
      +rc = x_const_val(ctx, consts, r)
      Bool.pick(RaVec<U32>, U32.is_ge(rc, 3), x_su(vd, dst, U32.add(U32.div(4294967295, U32.sub(rc, 1)), 1), ub),
        x_clr_const(vd, dst, ub))
    case True{} _: x_clr_op(vd, op, ub)
def x_upd_xm0(+ctx: X64Ctx, +fconsts: RaVec<U32>, op: IrOp) -> U32:
  match op:
    case IBin{+dst, +bop, lhs, rhs}:
      +la = Bool.pick(U32, Bool.and(x_o2(ctx), U32.is_eq(bop, 13)), x_gu(x_vd(ctx), lhs, fconsts), 0)
      +rb = Bool.pick(U32, U32.is_ne(la, 0), x_gu(x_vd(ctx), rhs, fconsts), 0)
      ok = Bool.and(Bool.and(Bool.and(U32.is_ge(bop, 10), U32.is_le(bop, 13)), Bool.not(x_xmm(x_loc(ctx, dst)))),
        U32.is_zero(rb))
      Bool.pick(U32, ok, U32.add(dst, 1), 0)
    case _: 0
def x_u2f_only_fdiv(n: Nat, +ctx: X64Ctx, +consts: RaVec<U32>, +fcs: RaVec<U32>, +dst: U32, rest: List<&2,
  IrOp>) -> Bool:
  match n rest:
    case 0n _: False{}
    case _ Nil{}: False{}
    case 1n+p Con{IConst{_, _}, t}: x_u2f_only_fdiv(p, ctx, consts, fcs, dst, t)
    case 1n+p Con{IUn{d2, 4, s2}, t}:
      +rc = x_const_val(ctx, consts, s2)
      +c = U32.sub(rc, 1)
      ok = Bool.and(U32.is_gt(rc, 1), U32.is_le(c, 65535))
      x_u2f_only_fdiv(p, ctx, consts, x_set_const(ok, x_vd(ctx), d2, c, fcs), dst, t)
    case _ Con{IBin{_, 13, +l, +r}, _}:
      +vd = x_vd(ctx)
      Bool.and(Bool.or(U32.is_eq(l, dst), U32.is_eq(r, dst)),
        Bool.and(U32.is_ne(x_gu(vd, l, fcs), 0), U32.is_ne(x_gu(vd, r, fcs), 0)))
    case _ _: False{}
def x_skip_fbin_st(+ctx: X64Ctx, +consts: RaVec<U32>, +fconsts: RaVec<U32>, +uc: RaVec<U32>, op: IrOp, rest: List<&2,
  IrOp>) -> Bool:
  match op rest:
    case IFlt{dst, _} _: Bool.and(x_o2(ctx), U32.is_zero(x_gu(x_vd(ctx), dst, uc)))
    case IUn{+dst, 4, src} _:
      +vd = x_vd(ctx)
      +u = x_gu(vd, dst, uc)
      +rc = x_const_val(ctx, consts, src)
      +c = U32.sub(rc, 1)
      f1 = Bool.and(U32.is_eq(u, 1), Bool.and(U32.is_gt(rc, 1), U32.is_le(c, 65535)))
      Bool.and(x_o2(ctx), Bool.or(U32.is_zero(u),
        Bool.and(f1, x_u2f_only_fdiv(4n, ctx, consts, x_su(vd, dst, U32.add(c, 1), fconsts), dst, rest))))
    case IBin{+dst, +bop, _, _} Con{IBin{_, +bop2, l, r}, _}:
      Bool.and(Bool.and(x_o2(ctx), Bool.and(U32.is_ge(bop, 10), U32.is_le(bop, 13))),
        Bool.and(U32.is_eq(x_gu(x_vd(ctx), dst, uc), 1),
        Bool.and(Bool.and(U32.is_ge(bop2, 10), U32.is_le(bop2, 13)), Bool.or(U32.is_eq(l, dst), U32.is_eq(r, dst)))))
    case _ _: False{}
def x_par2_go(is_ld: Bool, c1: Bool, c2: Bool, +ctx: X64Ctx, a: U32, b: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match is_ld c1 c2:
    case _ True{} True{}: em(XMovRR{0, 1}, em(XMovRR{2, 0}, em(XMovRR{1, 2}, acc)))
    case True{} True{} False{}: x_ldv(ctx, 0, a, x_ldv(ctx, 2, b, acc))
    case True{} False{} _: x_ldv(ctx, 2, b, x_ldv(ctx, 0, a, acc))
    case False{} True{} False{}: x_stv(ctx, a, 0, x_stv(ctx, b, 2, acc))
    case False{} False{} _: x_stv(ctx, b, 2, x_stv(ctx, a, 0, acc))
def x_u2_load(+ctx: X64Ctx, +d: U32, +off: U32, +acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +loc = x_loc(ctx, d)
  Bool.pick(List<&2, X64Inst>, x_gpr(loc), em(XLoad{loc, 5, off}, acc), x_stv(ctx, d, 0, em(XLoad{0, 5, off}, acc)))
def x_emit_take_u2(+ctx: X64Ctx, +is_r: Bool, +dsts: List<&2, U32>, +src: U32, +lbl: U32, +acc: List<&2, X64Inst>,
  +cold: List<&2, X64Inst>) -> X64Acc:
  match ctx dsts:
    case X64Ctx{True{}, _, _, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{_, _, _, _, +u2p, u2o0, u2o1}, _, _}} Con{d0,
      Con{d1, Nil{}}}:
      low_if(X64Acc, Bool.and(U32.is_ne(u2p, 0), U32.is_eq(U32.sub(u2p, 1), src)),
        u => X64Acc{x_u2_load(ctx, d1, u2o1, x_u2_load(ctx, d0, u2o0, acc)), lbl, cold},
        u => x_emit_take_go(True{}, is_r, ctx, dsts, src, lbl, acc, cold))
    case _ _: x_emit_take_go(x_o2(ctx), is_r, ctx, dsts, src, lbl, acc, cold)
def x_is_u2_src(ctx: X64Ctx, src: U32) -> Bool:
  match ctx:
    case X64Ctx{True{}, _, _, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{_, _, _, _, +u2p, _, _}, _, _}}:
      Bool.and(U32.is_ne(u2p, 0), U32.is_eq(U32.sub(u2p, 1), src))
    case _: False{}
def x_emit_lut_tbl(+reg: U32, +dv: U32, vals: List<&2, U32>, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  em(XExtReloc{1, "", dv}, opt_foldl0(~U32, ~List<&2, X64Inst>, ~(v => a => em(XExtReloc{1, "", v}, a)), vals,
      em(XExtReloc{2, "", reg}, acc)))
def x_lut_in_bounds(+ctx: X64Ctx, ub: RaVec<U32>, iv: U32, n: U32) -> Bool:
  +uv = x_gu(x_vd(ctx), iv, ub)
  Bool.and(U32.is_ne(uv, 0), U32.is_le(U32.sub(uv, 1), n))
def x_emit_lut_op(+ctx: X64Ctx, +in_b: Bool, +hreg: U32, +iv: U32, +dv: U32, +vals: List<&2, U32>, +n: U32,
  +dreg: U32, +sib_op: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +ivloc = x_loc(ctx, iv)
  +dir_i = Bool.and(in_b,
    Bool.and(x_gpr(ivloc), Bool.and(U32.is_ne(ivloc, 4), Bool.or(U32.is_ne(hreg, 0), U32.is_ne(ivloc, 0)))))
  +ireg = Bool.pick(U32, dir_i, ivloc, 1)
  +base = Bool.pick(U32, U32.is_ne(hreg, 0), hreg, 0)
  a0 = x_ifi(in_b, acc, a => x_wh(Bool.not(dir_i), a, a_1 => x_ldv(ctx, 1, iv, a_1)),
    a => em(XCmov{3, 1, 2}, em(XCmpRI{1, n}, em(XMovRI32{2, n}, x_ldv(ctx, 1, iv, a)))))
  a1 = x_wh(U32.is_zero(hreg), a0, a => x_emit_lut_tbl(0, dv, vals, a))
  em(XExtReloc{4, "", U32.or(base, U32.or(U32.shln(ireg, 4n), U32.or(U32.shln(dreg, 8n), U32.shln(sib_op, 12n))))}, a1)
def x_eop(+ctx: X64Ctx, fn_map: RaVec<String>, reuse: RaVec<Bool>, skip_st: Bool, consts: RaVec<U32>,
  fconsts: RaVec<U32>, ub: RaVec<U32>, xm0: U32, uc: RaVec<U32>, op: IrOp, acc: List<&2, X64Inst>, cold: List<&2,
  X64Inst>, +lbl: U32) -> X64Acc:
  match op:
    case IConst{+dst, val}:
      X64Acc{x_wh(Bool.not(x_skip_const(ctx, dst)), acc, a => x_emit_const(ctx, dst, val, a)), lbl, cold}
    case IFlt{dst, bits}: X64Acc{x_wh(Bool.not(skip_st), acc, a => x_emit_const(ctx, dst, bits, a)), lbl, cold}
    case ICopy{dst, src}: X64Acc{x_ecp(ctx, dst, src, acc), lbl, cold}
    case IBin{dst, 14, lhs, rhs}:
      X64Acc{x_stv(ctx, dst, 0, em(XAluRR{0, 0, 1}, x_ldv(ctx, 1, rhs, x_ldv(ctx, 0, lhs, acc)))), lbl, cold}
    case IBin{dst, 15, lhs, rhs}: X64Acc{(+dst_2 = dst; +lhs_1 = lhs; +rhs_1 = rhs; +dloc_1 = x_loc(ctx,
        dst_2); +rloc = x_loc(ctx, rhs_1); +dreg_1 = x_gpro(dloc_1, 0); +rc = x_const_val(ctx, consts,
          rhs_1); x_ifi(U32.is_ne(rc, 0), acc, a_3 => x_stv(ctx, dst_2, dreg_1,
              em(XAluRI{1, dreg_1, U32.sub(rc, 1)}, x_ldv(ctx, dreg_1, lhs_1, a_3))),
                a_3 => x_ifi(Bool.and(x_o2(ctx), Bool.and(x_gpr(dloc_1), U32.is_ne(dloc_1, rloc))), a_3,
                  a1_1 => +rg = x_gpr(rloc); em(XAluRR{1, dloc_1, Bool.pick(U32, rg, rloc, 1)},
                    x_wh(Bool.not(rg), x_ldv(ctx, dloc_1, lhs_1, a1_1), a_4 => x_ldv(ctx, 1, rhs_1, a_4))),
                      a1_1 => x_stv(ctx, dst_2, 0,
                        em(XAluRR{1, 0, 1}, x_ldv(ctx, 1, rhs_1, x_ldv(ctx, 0, lhs_1, a1_1))))))), lbl, cold}
    case IBin{dst, 16, lhs, rhs}: X64Acc{(+dst_3 = dst; +lhs_2 = lhs; +rhs_2 = rhs; +dloc_2 = x_loc(ctx,
        dst_3); +dreg_2 = x_gpro(dloc_2, 0); +rc_1 = x_const_val(ctx, consts, rhs_2); +amt = Bool.pick(U32,
          U32.is_ne(rc_1, 0), U32.sub(rc_1, 1), 0);
        x_ifi(U32.is_zero(amt), acc, a_ => x_ecp(ctx, dst_3, lhs_2, a_),
          a_ => x_stv(ctx, dst_3, dreg_2, em(XShift{11, dreg_2, amt, False{}}, x_ldv(ctx, dreg_2, lhs_2, a_))))),
        lbl, cold}
    case IBin{dst, +bop, lhs, rhs}:
      X64Acc{x_emit_bin_go(ctx, U32.is_ge(bop, 10), skip_st, consts, fconsts, xm0, dst, bop, lhs, rhs, lbl, acc),
        U32.add(lbl, 1), cold}
    case IUn{dst, uop, src}: X64Acc{x_wh(Bool.not(skip_st), acc, a => x_eun(ctx, consts, dst, uop, src, a)), lbl, cold}
    case ICmp{dst, +cop, lhs, rhs}:
      X64Acc{x_emit_cmp_go(ctx, consts, U32.is_ge(cop, 6), dst, cop, lhs, rhs, acc), lbl, cold}
    case ICallDirect{dst, +fid, args}:
      +r2 = x_r2_of(ctx, fid)
      a0 = x_emit_call(ctx, x_lookup_fn_sym(fn_map, fid), args, acc)
      a1 = x_wh(U32.is_ne(r2, 0), a0,
        a => x_ifi(U32.is_ge(r2, 65536), a, a3 => em(XCallSym{"p111_rt_ctor"}, em(XMovRI32{1, 3},
              em(XMovRR{2, 4}, em(XMovRI32{6, U32.sub(U32.and(r2, 65535), 1)}, x_lds(ctx, 7,
                em(XStore{4, 16, 1}, em(XStore{4, 8, 2}, em(XStore{4, 0, 0}, a3)))))))),
          a2 => em(XCallSym{"p111_rt_ctor"}, em(XMovRI32{1, 2}, em(XMovRR{2, 4}, em(XMovRI32{6, U32.sub(r2, 1)},
                x_lds(ctx, 7, em(XStore{4, 8, 2}, em(XStore{4, 0, 0}, em(XCvt{3, 2, 0}, a2))))))))))
      X64Acc{x_stv(ctx, dst, 0, a1), lbl, cold}
    case ICallClosure{dst, fid, +caps}:
      a2 = em(XMovRI32{1, b5k_u32_list_len(caps)}, em(XMovRR{2, 4},
        em(XMovRI32{6, fid}, x_lds(ctx, 7, x_scratch_io(True{}, ctx, caps, 0, acc)))))
      X64Acc{x_stv(ctx, dst, 0, em(XCallSym{"p111_rt_closure"}, a2)), lbl, cold}
    case IApply{dst, clo, arg}:
      X64Acc{x_stv(ctx, dst, 0, em(XCallSym{"$b5k_apply"},
        x_lds(ctx, 7, x_ldv(ctx, 2, arg, x_ldv(ctx, 6, clo, acc))))), lbl, cold}
    case ICtor{dst, cid, fields}: x_ector(ctx, dst, cid, fields, lbl, acc, cold)
    case ITake{dsts, +src}:
      x_emit_take_u2(ctx, Bool.and(x_o2(ctx), x_gb(x_vd(ctx), src, reuse)), dsts, src, lbl, acc, cold)
    case ITag{dst, src}: X64Acc{(is_o2 = x_o2(ctx); +dst_1 = dst; +src_1 = src; x_ifi(is_o2, acc,
        a_2 => +dreg = x_vgpr(ctx, dst_1); x_stv(ctx, dst_1, dreg,
          em(XAluRI{5, dreg, 65535}, em(XShift{9, dreg, 40, False{}}, x_ldv(ctx, dreg, src_1, a_2)))),
            a_2 => x_stv(ctx, dst_1, 0,
              em(XCallSym{"p111_rt_tag"}, x_lds(ctx, 7, x_ldv(ctx, 6, src_1, a_2)))))), lbl, cold}
    case IKeep{dst, +src}:
      x_ercs(True{}, x_o2(ctx), Bool.or(x_sc(ctx, src), x_is_bor(ctx, src)), ctx, dst, src, lbl, acc, cold)
    case ISink{+src}:
      x_ercs(False{}, x_o2(ctx),
        Bool.or(Bool.or(x_sc(ctx, src), x_is_u2_src(ctx, src)), x_is_bor(ctx, src)), ctx, 0, src, lbl, acc, cold)
    case IReuse{dst, slot, cid, fields}:
      +slot_1 = slot
      +fields_1 = fields
      +cnt = b5k_u32_list_len(fields_1)
      x_emit_reuse_go(Bool.and(Bool.and(x_irt(ctx), Bool.and(U32.is_gt(cnt, 0), U32.is_le(cnt, 8))),
        x_gb(x_vd(ctx), slot_1, reuse)), ctx, dst, slot_1, cid, fields_1, cnt, lbl, acc, cold)
    case IStatic{dst, idx}:
      X64Acc{x_stv(ctx, dst, 0, em(XLoad{0, 0, U32.mul(idx, 8)}, em(XLeaRip{0, "p111_static_image"}, acc))), lbl, cold}
    case IArrOp{dsts, aop, args}: x_earr(x_o2(ctx), ctx, consts, uc, aop, dsts, args, lbl, acc, cold)
    case IAlloca{+dst, +words}:
      X64Acc{x_ifi(U32.is_zero(words), acc, a => x_stv(ctx, dst, 4, a),
        a => x_stv(ctx, dst, 0, em(XAluRI{0, 0, 256}, em(XMovRR{0, 4}, a)))), lbl, cold}
    case ILoad{+dst, base, +off}:
      X64Acc{x_ifi(U32.is_ge(off, 65536), x_ldv(ctx, 0, base, acc),
        a => x_stx(ctx, dst, 0, em(XXmmLoad{0, 0, U32.mul(U32.sub(off, 65536), 4)}, a)),
        a => x_stv(ctx, dst, 0, em(XLoad{0, 0, U32.mul(off, 8)}, a))), lbl, cold}
    case IStore{+base, +off, +val}:
      X64Acc{x_ifi(U32.is_ge(off, 65536), acc, a => em(XXmmStore{0, U32.mul(U32.sub(off, 65536), 4), 32},
        x_ldv(ctx, 0, base, x_ldx(ctx, 0, val, a))),
        a => em(XStore{0, U32.mul(off, 8), 1}, x_ldv(ctx, 1, val, x_ldv(ctx, 0, base, a)))), lbl, cold}
    case IMutField{obj, idx, val}:
      +obj_1 = obj
      +cidx = idx
      +val_1 = val
      +cold_1 = cold
      +vloc = x_loc(ctx, val_1)
      +vg = Bool.and(x_gpr(vloc), Bool.and(U32.is_ne(vloc, 6), U32.is_ne(vloc, 7)))
      +vreg = Bool.pick(U32, vg, vloc, 0)
      +cid_1 = U32.shrn(cidx, 4n)
      +off_1 = U32.mul(U32.and(cidx, 15), 8)
      a0_1 = x_wh(Bool.not(vg), x_ldv(ctx, 2, obj_1, acc), a_4 => x_ldv(ctx, 0, val_1, a_4))
      x_if1(List<&2, X64Inst>, X64Acc, x_sc(ctx, val_1), a0_1,
        a_1 => X64Acc{em(XStore{7, off_1, vreg}, x_mip(ctx, x_m40(2, a_1))), lbl, cold_1},
          a_1 => +l_raw = U32.add(lbl, 1);
        +l_done = U32.add(lbl, 2);
        +l_call = U32.add(lbl, 3);
        a4 = em(XLabel{l_done}, em(XStore{7, off_1, vreg},
            x_mip(ctx, x_m40(2, em(XLabel{l_raw}, x_chk_cid_hot(6, cid_1, lbl, a_1))))));
        s1 = em(XJcc{4, l_call}, em(XTestRR{1, 1}, em(XLoad{1, 6, 0}, em(XLoad{6, 7, 8},
                x_lds(ctx, 7, em(XJcc{5, l_raw},
                    em(XCmpRI{1, 2}, em(XShift{9, 1, 56, False{}}, em(XMovRR{1, vreg}, em(XLabel{lbl}, cold_1))))))))));
        s5 = x_seal_pack_val(vreg, vg, x_mip(ctx, em(XMovRR{2, 1}, em(XStore{4, 0, 2}, s1))));
        s6 = em(XJmp{l_done}, em(XStore{7, off_1, 0}, x_mip(ctx, x_m40(2, em(XLoad{2, 4, 0}, s5)))));
        X64Acc{a4, U32.add(lbl, 4), x_crt(ctx, "p118_rt_finish", l_call, l_done,
            c => em(XMovRR{2, 6}, em(XMovRR{1, vreg}, em(XStore{7, off_1, 1}, em(XMovRI64{1, 4294967295, 4294967295},
                  x_mip(ctx, x_m40(2, em(XMovRR{6, 2}, c))))))),
            c => x_ivcs(ctx, c), s6)})
    case ILut{+dst, +iv, +dv, +vals}:
      +n = b5k_u32_list_len(vals)
      +in_b = Bool.and(x_o2(ctx), x_lut_in_bounds(ctx, ub, iv, n))
      +hreg = x_hlut_reg(ctx, dv, vals)
      +dloc = x_loc(ctx, dst)
      +dreg = Bool.pick(U32, Bool.and(x_o2(ctx), x_gpr(dloc)), dloc, 0)
      a1 = x_emit_lut_op(ctx, in_b, hreg, iv, dv, vals, n, dreg, 0, acc)
      X64Acc{x_stv(ctx, dst, dreg, a1), lbl, cold}
    case IFail{code}: X64Acc{em(XCallSym{"p111_rt_fail"}, em(XMovRI32{6, code}, x_lds(ctx, 7, acc))), lbl, cold}
def x_emit_switch_arms(+reg: U32, arms: List<&2, IrSwitchArm>, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  opt_foldl(~IrSwitchArm, ~U32, ~List<&2, X64Inst>, ~(r => a => ac => opt_un_arm(List<&2, X64Inst>, a,
    tag => target => em(XJcc{4, target}, em(XCmpRI{r, tag}, ac)))), reg, arms, acc)
def x_ins_arm(+t1: U32, +tgt1: U32, sorted: List<&2, IrSwitchArm>) -> List<&2, IrSwitchArm>:
  match sorted:
    case Nil{}: Con{IrArm{t1, tgt1}, Nil{}}
    case Con{IrArm{+t2, +tgt2}, +rest}:
      Bool.pick(List<&2, IrSwitchArm>, U32.is_le(t1, t2), Con{IrArm{t1, tgt1}, Con{IrArm{t2, tgt2}, rest}},
        Con{IrArm{t2, tgt2}, x_ins_arm(t1, tgt1, rest)})
type X64SwSplit is Data:
  X64SwSplit{lo: List<&2, IrSwitchArm>, mtag: U32, mtgt: U32, hi: List<&2, IrSwitchArm>}
def x_split_arms(n: Nat, arms: List<&2, IrSwitchArm>, rev_lo: List<&2, IrSwitchArm>) -> X64SwSplit:
  match n arms:
    case 0n Con{IrArm{mt, mg}, hi}: X64SwSplit{b5k_list_rev(IrSwitchArm, rev_lo), mt, mg, hi}
    case 1n+p Con{a, t}: x_split_arms(p, t, Con{a, rev_lo})
    case _ _: X64SwSplit{b5k_list_rev(IrSwitchArm, rev_lo), 0, 0, Nil{}}
type X64SwTask is Data:
  X64SwTask{has_lbl: Bool, lbl: U32, arms: List<&2, IrSwitchArm>, n: U32}
type X64SwStep is Data:
  X64SwStep{todo: List<&2, X64SwTask>, st: X64Acc}
def x_sw_bs_drain(+reg: U32, +db: U32, todo: List<&2, X64SwTask>, st: X64Acc) -> X64Acc:
  match todo st:
    case Nil{} _: st
    case Con{X64SwTask{hl, tl, arms, _}, rest} X64Acc{acc, lbl, cold}:
      x_sw_bs_drain(reg, db, rest,
        X64Acc{em(XJmp{db}, x_emit_switch_arms(reg, arms, x_eif(hl, XLabel{tl}, acc))), lbl, cold})
def x_sw_bs_step(sp: X64SwSplit, reg: U32, +mid: U32, n: U32, rest: List<&2, X64SwTask>, a0: List<&2, X64Inst>,
  +lbl: U32, cold: List<&2, X64Inst>) -> X64SwStep:
  X64SwSplit{lo, mtag, mtgt, hi} = sp
  X64SwStep{Con{X64SwTask{False{}, 0, lo, mid}, Con{X64SwTask{True{}, lbl, hi, U32.sub(U32.sub(n, mid), 1)}, rest}},
    X64Acc{em(XJcc{7, lbl}, em(XJcc{4, mtgt}, em(XCmpRI{reg, mtag}, a0))), U32.add(lbl, 1), cold}}
def x_sw_bs_work(fuel: Nat, +reg: U32, +db: U32, step: X64SwStep) -> X64Acc:
  match fuel step:
    case _ X64SwStep{Nil{}, st}: st
    case 0n X64SwStep{todo, st}: x_sw_bs_drain(reg, db, todo, st)
    case 1n+p X64SwStep{Con{X64SwTask{hl, tl, +arms, +n}, +rest}, X64Acc{acc, +lbl, +cold}}:
      +p1 = p
      +a0 = x_eif(hl, XLabel{tl}, acc)
      low_if(X64Acc, U32.is_le(n, 3), _ => x_sw_bs_work(p1, reg, db,
        X64SwStep{rest, X64Acc{em(XJmp{db}, x_emit_switch_arms(reg, arms, a0)), lbl, cold}}),
          _ => +mid = U32.shrn(n, 1n);
        x_sw_bs_work(p1, reg, db,
          x_sw_bs_step(x_split_arms(U32.to_nat(mid), arms, Nil{}), reg, mid, n, rest, a0, lbl, cold)))
def x_arms_minmax(arms: List<&2, IrSwitchArm>, +lo: U32, +hi: U32) -> U32 & U32:
  match arms:
    case Nil{}: (lo, hi)
    case Con{IrArm{+t, _}, rest}: x_arms_minmax(rest, U32.min(lo, t), U32.max(hi, t))
def x_drop_lt(+k: U32, sarms: List<&2, IrSwitchArm>) -> List<&2, IrSwitchArm>:
  match sarms:
    case Nil{}: Nil{}
    case Con{IrArm{+t, tgt}, +rest}:
      low_if(List<&2, IrSwitchArm>, U32.is_lt(t, k), _ => x_drop_lt(k, rest), _ => Con{IrArm{t, tgt}, rest})
def x_jtbl_one_k(eq: Bool, db: U32, t: U32, tgt: U32, rest: List<&2, IrSwitchArm>, acc: List<&2,
  X64Inst>) -> List<&2, IrSwitchArm> & List<&2, X64Inst>:
  match eq:
    case True{}: (rest, em(XJcc{15, tgt}, acc))
    case False{}: (Con{IrArm{t, tgt}, rest}, em(XJcc{15, db}, acc))
def x_jtbl_one(k: U32, db: U32, sarms: List<&2, IrSwitchArm>,
  acc: List<&2, X64Inst>) -> List<&2, IrSwitchArm> & List<&2, X64Inst>:
  match sarms:
    case Nil{}: (Nil{}, em(XJcc{15, db}, acc))
    case Con{IrArm{+t, tgt}, rest}: x_jtbl_one_k(U32.is_eq(t, k), db, t, tgt, rest, acc)
def x_jtbl_fill(rem: Nat, +k: U32, +db: U32, sarms: List<&2, IrSwitchArm>, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match rem:
    case 0n: acc
    case 1n+p:
      ra_un_pair(List<&2, IrSwitchArm>, List<&2, X64Inst>, List<&2, X64Inst>,
        x_jtbl_one(k, db, x_drop_lt(k, sarms), acc), s1 => a1 => x_jtbl_fill(p, U32.add(k, 1), db, s1, a1))
def x_emit_switch_sel(ok: Bool, +reg: U32, sarms: List<&2, IrSwitchArm>, +n: U32, +lo: U32, +span: U32, +db: U32,
  st: X64Acc) -> X64Acc:
  match ok st:
    case True{} X64Acc{acc, lbl,
      cold}: X64Acc{(+sarms_1 = sarms; +has_lo = U32.is_ne(lo, 0); +idx = Bool.pick(U32, has_lo, 0,
        reg); a0 = x_wh(has_lo, acc,
        a => em(XAluRI{1, 0, lo}, x_eif(U32.is_ne(reg, 0), XMovRR{0, reg}, a))); a1 = em(XExtReloc{5, "",
          U32.or(idx, U32.shln(span, 8n))}, em(XJcc{3, db}, em(XCmpRI{idx, span}, a0))); em(XExtReloc{6, "", 0},
            x_jtbl_fill(U32.to_nat(span), lo, db, sarms_1, a1))), lbl, cold}
    case False{} _:
      x_sw_bs_work(U32.to_nat(U32.mul(n, 2)), reg, db, X64SwStep{Con{X64SwTask{False{}, 0, sarms, n}, Nil{}}, st})
def x_emit_switch_bs(use_bs: Bool, +reg: U32, arms: List<&2, IrSwitchArm>, +n: U32, +db: U32, st: X64Acc) -> X64Acc:
  match use_bs st:
    case False{} X64Acc{acc, lbl, cold}: X64Acc{em(XJmp{db}, x_emit_switch_arms(reg, arms, acc)), lbl, cold}
    case True{} _:
      +sarms = opt_foldl0(~IrSwitchArm, ~List<&2, IrSwitchArm>,
        ~(a => ac => opt_un_arm(List<&2, IrSwitchArm>, a, t1 => tgt1 => x_ins_arm(t1, tgt1, ac))), arms, Nil{})
      ra_un_pair(U32, U32, X64Acc, x_arms_minmax(sarms, 4294967295, 0),
        lo => hi => (+lo_1 = lo; +hi_1 = hi; +span = U32.add(U32.sub(hi_1, lo_1), 1); +ok = Bool.and(U32.is_ne(reg, 4),
          Bool.and(U32.is_le(lo_1, 2147483647),
            Bool.and(U32.is_le(lo_1, hi_1),
              Bool.and(U32.is_le(span, 256), U32.is_ge(U32.mul(n, 2), span))))); x_emit_switch_sel(ok, reg, sarms, n,
              lo_1, span, db, st)))
def x_eep(+is_ret: Bool, ctx: X64Ctx, end: X64Inst, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match ctx:
    case X64Ctx{_, _, _, _, _, _, _, _, ce, _,
      X64Meta{True{}, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{csm, _, _, _, _, _, _}, _, _}}:
      x_ifi(Bool.and(is_ret, U32.is_ne(U32.and(csm, 8), 0)), acc,
        a => em(XJmp{2147614717}, a), a => em(end, x_push_pop_list(False{}, b5k_list_rev(U32, ce), a)))
    case X64Ctx{_, _, _, _, _, _, _, _, Nil{}, _, _}: em(end, em(XPop{5}, em(XMovRR{4, 5}, acc)))
    case X64Ctx{_, _, _, _, _, _, _, frame, ce, _, _}:
      em(end, em(XPop{5}, x_push_pop_list(False{}, b5k_list_rev(U32, ce), em(XAddRsp{frame}, acc))))
def x_in(x: U32, xs: List<&2, U32>) -> Bool: b5k_chk_u32_mem(xs, x)
def x_cif(add: Bool, x: U32, +xs: List<&2, U32>) -> List<&2, U32>: Bool.pick(List<&2, U32>, add, Con{x, xs}, xs)
def x_tail_src_locs(+p2: Bool, +ctx: X64Ctx, +srcs1: List<&2, U32>, args: List<&2, U32>, +idx: U32, acc: List<&2,
  U32>) -> List<&2, U32>:
  match args:
    case Nil{}: acc
    case Con{r, t}:
      +rloc = x_loc(ctx, r)
      +iloc = x_loc(ctx, idx)
      x_tail_src_locs(p2, ctx, srcs1, t, U32.add(idx, 1),
        x_cif(Bool.and(U32.is_ne(rloc, iloc), Bool.or(Bool.not(p2), x_in(iloc, srcs1))), rloc, acc))
def x_tail_direct(+ctx: X64Ctx, +p2: Bool, +srcs1: List<&2, U32>, +srcs2: List<&2, U32>, args: List<&2, U32>,
  +idx: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match args:
    case Nil{}: acc
    case Con{+r, t}:
      +rloc = x_loc(ctx, r)
      +iloc = x_loc(ctx, idx)
      ok = Bool.pick(Bool, p2, Bool.and(x_in(iloc, srcs1), Bool.not(x_in(iloc, srcs2))), Bool.not(x_in(iloc, srcs1)))
      x_tail_direct(ctx, p2, srcs1, srcs2, t, U32.add(idx, 1),
        x_wh(Bool.and(U32.is_ne(rloc, iloc), ok), acc, a => x_ecp(ctx, idx, r, a)))
def x_tail_scratch(+ctx: X64Ctx, +to_scr: Bool, +srcs1: List<&2, U32>, +srcs2: List<&2, U32>, args: List<&2, U32>,
  +idx: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match args:
    case Nil{}: acc
    case Con{+r, t}:
      +rloc = x_loc(ctx, r)
      +iloc = x_loc(ctx, idx)
      +loc = Bool.pick(U32, to_scr, rloc, iloc)
      +off = U32.mul(idx, 8)
      a1 = x_wh(Bool.and(U32.is_ne(rloc, iloc), Bool.and(x_in(iloc, srcs1), x_in(iloc, srcs2))), acc,
        a => x_ifi(to_scr, a, a0 => x_ifi(x_xmm(loc), a0,
            a_ => em(XXmmStore{4, off, U32.sub(loc, 20)}, a_), a_ => em(XStore{4, off, 0}, x_ldv(ctx, 0, r, a_))),
          a0 => x_ifi(x_xmm(loc), a0, a_ => em(XXmmLoad{U32.sub(loc, 20), 4, off}, a_),
            a_ => x_stv(ctx, idx, 0, em(XLoad{0, 4, off}, a_)))))
      x_tail_scratch(ctx, to_scr, srcs1, srcs2, t, U32.add(idx, 1), a1)
def x_emit_jcc_pair(+cc: U32, +tb: U32, +eb: U32, +nxt: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  x_ifi(U32.is_eq(tb, nxt), acc, a => em(XJcc{U32.xor(cc, 1), eb}, a),
    a => x_ifi(U32.is_eq(eb, nxt), a, a1 => em(XJcc{cc, tb}, a1),
    a1 => em(XJmp{eb}, em(XJcc{cc, tb}, a1))))
def x_emit_br_go(is_dec: Bool, +ctx: X64Ctx, +loc: U32, tb: U32, eb: U32, nxt: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  a1 = x_ifi(is_dec, acc, a => x_ifi(U32.is_ge(loc, 100), a, a0 => +d = x_spill_disp(ctx, loc);
      Con{XStore{5, d, 0}, Con{XAluRI{1, 0, 1}, Con{XLoad{0, 5, d}, a0}}}, a0 => em(XAluRI{1, loc, 1}, a0)),
    a => x_ifi(U32.is_ge(loc, 100), a, a0 => em(XTestRR{0, 0}, Con{XLoad{0, 5, x_spill_disp(ctx, loc)}, a0}),
      a0 => em(XTestRR{loc, loc}, a0)))
  x_emit_jcc_pair(5, tb, eb, nxt, a1)
def x_emit_tail_jmp(+ctx: X64Ctx, nxt: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match ctx:
    case X64Ctx{True{}, _, _, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, _, _, _, _, _, _, lbase, _, _, _, X64HMag{_, _, _, _, +t0c, t0t, t0e, t0d, _}, _}}:
      x_ifi(U32.is_ne(t0c, 0), acc, a => x_emit_br_go(t0d, ctx, x_loc(ctx, U32.sub(t0c, 1)), t0t, t0e, nxt, a),
        a => em(XJmp{lbase}, a))
    case _: em(XJmp{0}, acc)
type X64Swap2 is Data:
  X64Swap2{cnt: U32, d0: U32, s0: U32, d1: U32, s1: U32}
def x_tail_scan_swap2(+ctx: X64Ctx, +srcs1: List<&2, U32>, +srcs2: List<&2, U32>, args: List<&2, U32>, +idx: U32,
  st: X64Swap2) -> X64Swap2:
  match args st:
    case Nil{} _: st
    case Con{+r, t} X64Swap2{+cnt, +d0, +s0, +d1, +s1}:
      +rloc = x_loc(ctx, r)
      +iloc = x_loc(ctx, idx)
      +act = Bool.and(U32.is_ne(rloc, iloc), Bool.and(x_in(iloc, srcs1), x_in(iloc, srcs2)))
      +c0 = Bool.and(act, U32.is_zero(cnt))
      +c1 = Bool.and(act, U32.is_eq(cnt, 1))
      x_tail_scan_swap2(ctx, srcs1, srcs2, t, U32.add(idx, 1),
        X64Swap2{Bool.pick(U32, act, U32.add(cnt, 1), cnt), Bool.pick(U32, c0, iloc, d0), Bool.pick(U32, c0, rloc, s0),
          Bool.pick(U32, c1, iloc, d1),
          Bool.pick(U32, c1, rloc, s1)})
def x_tail_fin(+ctx: X64Ctx, +srcs1: List<&2, U32>, +srcs2: List<&2, U32>, +args: List<&2, U32>, nxt: U32,
  +a1: List<&2, X64Inst>, sw: X64Swap2) -> List<&2, X64Inst>:
  X64Swap2{cnt, +d0, +s0, +d1, +s1} = sw
  ok = Bool.and(U32.is_eq(cnt, 2),
    Bool.and(Bool.and(U32.is_eq(d0, s1), U32.is_eq(d1, s0)),
      Bool.and(Bool.and(x_gpr(d0), x_gpr(d1)), Bool.and(U32.is_ne(d0, 0), U32.is_ne(d1, 0)))))
  x_emit_tail_jmp(ctx, nxt,
    Bool.pick(List<&2, X64Inst>, ok, em(XMovRR{d1, 0}, em(XMovRR{d0, d1}, em(XMovRR{0, d0}, a1))),
    x_tail_scratch(ctx, False{}, srcs1, srcs2, args, 0, x_tail_scratch(ctx, True{}, srcs1, srcs2, args, 0, a1))))
def x_emit_term(+ctx: X64Ctx, +fn_map: RaVec<String>, term: IrTerm, nxt: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match term:
    case TJmp{target}: em(XJmp{target}, acc)
    case TBr{cond, then_blk, else_blk}: x_emit_br_go(False{}, ctx, x_loc(ctx, cond), then_blk, else_blk, nxt, acc)
    case TSwitch{_, _, db}: em(XJmp{db}, acc)
    case TRet{val}: x_eep(True{}, ctx, XRet{}, x_ldv(ctx, 0, val, acc))
    case TTailCall{+fid, +args}:
      x_ifi(U32.is_le(b5k_u32_list_len(args), 64), acc,
        a => +srcs1 = x_tail_src_locs(False{}, ctx, Nil{}, args, 0, Nil{});
        +srcs2 = x_tail_src_locs(True{}, ctx, srcs1, args, 0, Nil{});
        x_tail_fin(ctx, srcs1, srcs2, args, nxt,
          x_tail_direct(ctx, True{}, srcs1, srcs2, args, 0, x_tail_direct(ctx, False{}, srcs1, Nil{}, args, 0, a)),
          x_tail_scan_swap2(ctx, srcs1, srcs2, args, 0, X64Swap2{0, 0, 0, 0, 0})), a => x_eep(True{}, ctx, XRet{},
              x_emit_call(ctx, x_lookup_fn_sym(fn_map, fid), args, a)))
    case TFail{code}:
      x_eep(True{}, ctx, XRet{}, em(XCallSym{"p111_rt_fail"}, em(XMovRI32{6, code}, x_lds(ctx, 7, acc))))
def x_emit_term_acc(+ctx: X64Ctx, +fn_map: RaVec<String>, term: IrTerm, +nxt: U32, st: X64Acc) -> X64Acc:
  match term st:
    case TSwitch{scrut, +arms, def_blk} X64Acc{a1, lbl1, cold}:
      +loc = x_loc(ctx, scrut)
      +is_sp = U32.is_ge(loc, 100)
      +n = b5k_list_len(IrSwitchArm, arms)
      x_emit_switch_bs(Bool.and(x_o2(ctx), U32.is_ge(n, 5)), Bool.pick(U32, is_sp, 0, loc), arms, n, def_blk,
        X64Acc{x_wh(is_sp, a1, a => Con{XLoad{0, 5, x_spill_disp(ctx, loc)}, a}), lbl1, cold})
    case TRet{+val} X64Acc{a1, +lbl1, +cold}:
      +cv = x_const_val(ctx, RVEmpty{}, val)
      a_ld = x_ifi(U32.is_eq(cv, 1), a1, a => em(XAluRR{7, 0, 0}, a), a => x_ldv(ctx, 0, val, a))
      x_if1(List<&2, X64Inst>, X64Acc, Bool.and(x_is_bor(ctx, val), Bool.not(x_sc(ctx, val))), a_ld,
        a => X64Acc{x_eep(True{}, ctx, XRet{}, x_rc_shared(True{}, ctx, 0, lbl1, U32.add(lbl1, 1), a)),
          U32.add(lbl1, 2),
          em(XJmp{lbl1}, em(XCallSym{"p111_rt_keep"},
            x_lds(ctx, 7, em(XMovRR{6, 0}, em(XLabel{U32.add(lbl1, 1)}, cold)))))},
        a => X64Acc{x_eep(True{}, ctx, XRet{}, a), lbl1, cold})
    case _ X64Acc{a1, lbl1, cold}: X64Acc{x_emit_term(ctx, fn_map, term, nxt, a1), lbl1, cold}
type X64Step is Data:
  X64Step{skip: Nat, cs: RaVec<U32>, fcs: RaVec<U32>, ub: RaVec<U32>, xm0: U32, st: X64Acc}
def x_step_def(+ctx: X64Ctx, fn_map: RaVec<String>, reuse: RaVec<Bool>, +op1: IrOp, t1: List<&2, IrOp>,
  +consts: RaVec<U32>, +fconsts: RaVec<U32>, +ub: RaVec<U32>, xm0: U32, +uc: RaVec<U32>, acc: List<&2, X64Inst>,
  cold: List<&2, X64Inst>, lbl: U32) -> X64Step:
  +vd = x_vd(ctx)
  X64Step{0n, x_upd_consts(x_o2(ctx), vd, op1, consts), x_upd_fconsts(x_o2(ctx), ctx, vd, consts, op1, fconsts),
    x_upd_ub(x_o2(ctx), ctx, vd, consts, op1, ub), x_upd_xm0(ctx, fconsts, op1),
    x_eop(ctx, fn_map, reuse, x_skip_fbin_st(ctx, consts, fconsts, uc, op1, t1), consts, fconsts, ub, xm0, uc,
    op1, acc, cold, lbl)}
def x_eost(+ctx: X64Ctx, +fn_map: RaVec<String>, +reuse: RaVec<Bool>, +op1: IrOp, +t1: List<&2, IrOp>,
  +consts: RaVec<U32>, +fconsts: RaVec<U32>, +ub: RaVec<U32>, +xm0: U32, +uc: RaVec<U32>, +acc: List<&2, X64Inst>,
  +cold: List<&2, X64Inst>, +lbl: U32) -> X64Step:
  match op1 t1:
    case IConst{+d, +val} Con{ICopy{+cd, +cs}, _}:
      +vd = x_vd(ctx)
      opt_if(X64Step, Bool.and(x_o2(ctx), Bool.and(U32.is_eq(d, cs), U32.is_eq(x_gu(vd, d, uc), 1))),
        _ => X64Step{1n, x_upd_consts(True{}, vd, IConst{cd, val}, consts), x_clr_const(vd, cd, fconsts),
        x_upd_ub(True{}, ctx, vd, consts, IConst{cd, val}, ub), 0, X64Acc{x_emit_const(ctx, cd, val, acc), lbl, cold}},
        _ => x_step_def(ctx, fn_map, reuse, op1, t1, consts, fconsts, ub, xm0, uc, acc, cold, lbl))
    case ILut{+dst, +iv, +dv, +vals} Con{IBin{+d2, +bop, +l, +r}, _}:
      +vd = x_vd(ctx)
      +is_r = U32.is_eq(r, dst)
      +sib_op = Bool.pick(U32, U32.is_zero(bop), 1,
        Bool.pick(U32, Bool.and(U32.is_eq(bop, 1), is_r), 2,
          Bool.pick(U32, U32.is_eq(bop, 5), 3, Bool.pick(U32, U32.is_eq(bop, 6), 4,
              Bool.pick(U32, U32.is_eq(bop, 7), 5, 0)))))
      +other = Bool.pick(U32, is_r, l, r)
      +n = b5k_u32_list_len(vals)
      +in_b = Bool.and(x_o2(ctx), x_lut_in_bounds(ctx, ub, iv, n))
      +hreg = x_hlut_reg(ctx, dv, vals)
      +ivloc = x_loc(ctx, iv)
      +d2loc = x_loc(ctx, d2)
      +d2_ok = Bool.and(x_gpr(d2loc),
        Bool.and(U32.is_ne(d2loc, ivloc),
          Bool.and(U32.is_ne(d2loc, hreg), Bool.and(Bool.or(U32.is_ne(hreg, 0), U32.is_ne(d2loc, 0)),
              Bool.or(in_b, Bool.and(U32.is_ne(d2loc, 1), U32.is_ne(d2loc, 2)))))))
      +r0_ok = Bool.and(U32.is_ne(hreg, 0), Bool.and(in_b, U32.is_ne(ivloc, 0)))
      +r2_ok = Bool.and(U32.is_zero(hreg), Bool.and(in_b, U32.is_ne(ivloc, 2)))
      +dreg = Bool.pick(U32, d2_ok, d2loc, Bool.pick(U32, r0_ok, 0, 2))
      +can = Bool.and(Bool.and(x_o2(ctx), U32.is_ne(sib_op, 0)), Bool.and(Bool.or(is_r, U32.is_eq(l, dst)),
          Bool.and(Bool.and(U32.is_ne(other, dst), U32.is_eq(x_gu(vd, dst, uc), 1)),
            Bool.or(d2_ok, Bool.or(r0_ok, r2_ok)))))
      low_if(X64Step, can, _ => (a1 = x_stv(ctx, d2, dreg,
          x_emit_lut_op(ctx, in_b, hreg, iv, dv, vals, n, dreg, sib_op, x_ldv(ctx, dreg, other, acc)));
          X64Step{1n, x_clr_const(vd, d2, consts), x_clr_const(vd, d2, fconsts), x_clr_const(vd, d2, ub), 0,
            X64Acc{a1, lbl, cold}}),
        _ => x_step_def(ctx, fn_map, reuse, op1, t1, consts, fconsts, ub, xm0, uc, acc, cold, lbl))
    case ICallDirect{+dst, +cfid, +args} Con{ITake{Con{+d0, Con{+d1, Nil{}}}, tsrc}, _}:
      +vd = x_vd(ctx)
      +r2 = x_r2_of(ctx, cfid)
      low_if(X64Step, Bool.and(Bool.and(Bool.and(U32.is_ne(r2, 0), U32.is_lt(r2, 65536)), U32.is_eq(dst, tsrc)),
          Bool.and(Bool.and(U32.is_ne(d0, d1), U32.is_eq(x_gu(vd, dst, uc), 1)), Bool.not(x_gb(vd, dst, reuse)))),
        _ => X64Step{1n, x_clr_const(vd, d1, x_clr_const(vd, d0, consts)),
          x_clr_const(vd, d1, x_clr_const(vd, d0, fconsts)), x_clr_const(vd, d1, x_clr_const(vd, d0, ub)), 0,
          X64Acc{x_par2_go(False{}, U32.is_eq(x_loc(ctx, d0), 2), U32.is_zero(x_loc(ctx, d1)), ctx, d0, d1,
            em(XCvt{3, 2, 0}, x_emit_call(ctx, x_lookup_fn_sym(fn_map, cfid), args, acc))), lbl, cold}},
        _ => x_step_def(ctx, fn_map, reuse, op1, t1, consts, fconsts, ub, xm0, uc, acc, cold, lbl))
    case ICallDirect{+dst, +cfid, +args} Con{ITake{Con{+d0, Con{+d1, Con{+d2, Nil{}}}}, tsrc}, _}:
      +vd = x_vd(ctx)
      low_if(X64Step, Bool.and(Bool.and(U32.is_ge(x_r2_of(ctx, cfid), 65536), U32.is_eq(dst, tsrc)),
          Bool.and(Bool.and(Bool.and(U32.is_ne(d0, d1), Bool.and(U32.is_ne(d0, d2), U32.is_ne(d1, d2))),
            U32.is_eq(x_gu(vd, dst, uc), 1)),
            Bool.not(x_gb(vd, dst, reuse)))),
        _ => X64Step{1n, x_clr_const(vd, d2, x_clr_const(vd, d1, x_clr_const(vd, d0, consts))),
          x_clr_const(vd, d2, x_clr_const(vd, d1, x_clr_const(vd, d0, fconsts))),
          x_clr_const(vd, d2, x_clr_const(vd, d1, x_clr_const(vd, d0, ub))), 0, X64Acc{x_stv(ctx, d2, 1,
            x_stv(ctx, d1, 2, x_stv(ctx, d0, 0, x_emit_call(ctx, x_lookup_fn_sym(fn_map, cfid), args, acc)))),
            lbl, cold}},
        _ => x_step_def(ctx, fn_map, reuse, op1, t1, consts, fconsts, ub, xm0, uc, acc, cold, lbl))
    case IArrOp{Con{+t1_v, Nil{}}, 78, Con{+aa, Con{+ai, Nil{}}}} Con{IBin{+t3_v, 16, +bl, +br}, _}:
      +vd = x_vd(ctx)
      +ok = Bool.and(x_o2(ctx), Bool.and(U32.is_eq(t1_v, bl),
        Bool.and(U32.is_eq(x_gu(vd, t1_v, uc), 1), U32.is_eq(x_const_val(ctx, consts, br), 1))))
      low_if(X64Step, ok, _ => X64Step{1n, x_clr_const(vd, t3_v, x_clr_const(vd, t1_v, consts)),
          x_clr_const(vd, t3_v, x_clr_const(vd, t1_v, fconsts)), x_clr_const(vd, t3_v, x_clr_const(vd, t1_v, ub)), 0,
          x_arr_get_go(False{}, ctx, 0, t3_v, aa, ai, [t3_v], [aa, ai], lbl, acc, cold)},
        _ => x_step_def(ctx, fn_map, reuse, op1, t1, consts, fconsts, ub, xm0, uc, acc, cold, lbl))
    case IArrOp{Con{+t1_v, Nil{}}, 78, Con{+aa, Con{+ai, Nil{}}}} Con{IConst{+c0_v, 0}, Con{IBin{+t3_v, 16, +bl, +br},
      _}}:
      +vd = x_vd(ctx)
      +ok = Bool.and(x_o2(ctx), Bool.and(U32.is_eq(t1_v, bl),
        Bool.and(U32.is_eq(c0_v, br), Bool.and(U32.is_eq(x_gu(vd, t1_v, uc), 1), U32.is_eq(x_gu(vd, c0_v, uc), 1)))))
      low_if(X64Step, ok, _ => X64Step{2n, x_clr_const(vd, t3_v, x_clr_const(vd, t1_v, consts)),
          x_clr_const(vd, t3_v, x_clr_const(vd, t1_v, fconsts)), x_clr_const(vd, t3_v, x_clr_const(vd, t1_v, ub)), 0,
          x_arr_get_go(False{}, ctx, 0, t3_v, aa, ai, [t3_v], [aa, ai], lbl, acc, cold)},
        _ => x_step_def(ctx, fn_map, reuse, op1, t1, consts, fconsts, ub, xm0, uc, acc, cold, lbl))
    case _ _: x_step_def(ctx, fn_map, reuse, op1, t1, consts, fconsts, ub, xm0, uc, acc, cold, lbl)
def x_emit_ops_fused(+ctx: X64Ctx, +fn_map: RaVec<String>, +reuse: RaVec<Bool>, ops: List<&2, IrOp>, step: X64Step,
  +uc: RaVec<U32>, +term: IrTerm, +nxt: U32) -> X64Acc:
  match ctx ops step term:
    case _ Nil{} X64Step{_, _, _, _, _, st} _: x_emit_term_acc(ctx, fn_map, term, nxt, st)
    case _ Con{_, t} X64Step{1n+p, cs, fcs, ub, xm0, st} _:
      x_emit_ops_fused(ctx, fn_map, reuse, t, X64Step{p, cs, fcs, ub, xm0, st}, uc, term, nxt)
    case _ Con{IConst{+d, +val}, Nil{}} X64Step{0n, _, _, _, _, X64Acc{+acc, +lbl, +cold}} TRet{+rv}:
      opt_if(X64Acc, Bool.and(x_o2(ctx), U32.is_eq(d, rv)), _ => X64Acc{x_eep(True{}, ctx, XRet{},
          em(Bool.pick(X64Inst, U32.is_zero(val), XAluRR{7, 0, 0}, XMovRI32{0, val}), acc)), lbl, cold},
        _ => x_emit_term_acc(ctx, fn_map, TRet{rv}, nxt,
        x_eop(ctx, fn_map, reuse, False{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, 0, uc, IConst{d, val}, acc, cold, lbl)))
    case _ Con{ICmp{+dst, +cop, +lhs, +rhs}, Nil{}} X64Step{0n, +consts, _, _, _, X64Acc{+acc, +lbl, +cold}} TBr{+cond,
      +tb, +eb}:
      low_if(X64Acc, Bool.and(Bool.and(x_o2(ctx), Bool.or(U32.is_lt(cop, 6), U32.is_ge(cop, 8))),
          Bool.and(U32.is_eq(dst, cond), U32.is_eq(x_gu(x_vd(ctx), dst, uc), 1))),
        _ => (+is_flt = U32.is_ge(cop, 8);
          +fop = U32.sub(cop, 6);
          X64Acc{x_emit_jcc_pair(Bool.pick(U32, is_flt,
            Bool.pick(U32, Bool.or(U32.is_eq(fop, 2), U32.is_eq(fop, 4)), 7, 3), x_cmp_cc(cop)), tb, eb, nxt,
              x_ifi(is_flt, acc,
              a => x_emit_fcmp_ucomiss(ctx, cop, lhs, rhs, a), a => x_emit_cmp_flags(ctx, consts, cop, lhs, rhs, a))),
            lbl, cold}),
        _ => x_emit_term_acc(ctx, fn_map, TBr{cond, tb, eb}, nxt,
          X64Acc{x_emit_cmp_go(ctx, consts, U32.is_ge(cop, 6), dst, cop, lhs, rhs, acc), lbl, cold}))
    case X64Ctx{True{}, _, _, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{_, _, _, cur_r2, _, _, _}, _,
        _}} Con{ICtor{+dst, +cid, Con{+a, Con{+b, Nil{}}}}, Nil{}} X64Step{0n, +cs, +fcs, +ub, +xm0,
          X64Acc{+acc, +lbl, +cold}} TRet{+val}:
      low_if(X64Acc, Bool.and(U32.is_eq(cur_r2, U32.add(cid, 1)), U32.is_eq(dst, val)),
        _ => X64Acc{x_eep(True{}, ctx, XRet{},
          em(XCvt{2, 0, 2},
            x_par2_go(True{}, U32.is_zero(x_loc(ctx, b)), U32.is_eq(x_loc(ctx, a), 2), ctx, a, b, acc))), lbl, cold},
        _ => x_emit_term_acc(ctx, fn_map, TRet{val}, nxt,
          x_eop(ctx, fn_map, RVEmpty{}, False{}, cs, fcs, ub, xm0, RVEmpty{}, ICtor{dst, cid, Con{a, Con{b, Nil{}}}},
            acc, cold, lbl)))
    case X64Ctx{True{}, _, _, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{_, _, _, cur_r2, _, _, _}, _,
        _}} Con{ICtor{+dst, +cid, Con{+a, Con{+b, Con{+c, Nil{}}}}}, Nil{}} X64Step{0n, +cs, +fcs, +ub, +xm0,
          X64Acc{+acc, +lbl, +cold}} TRet{+val}:
      low_if(X64Acc, Bool.and(U32.is_eq(cur_r2, U32.or(65536, U32.add(cid, 1))), U32.is_eq(dst, val)),
        _ => X64Acc{x_eep(True{}, ctx, XRet{},
          x_ldv(ctx, 1, c, x_ldv(ctx, 2, b, x_ldv(ctx, 0, a, acc)))), lbl, cold},
        _ => x_emit_term_acc(ctx, fn_map, TRet{val}, nxt,
          x_eop(ctx, fn_map, RVEmpty{}, False{}, cs, fcs, ub, xm0, RVEmpty{},
            ICtor{dst, cid, Con{a, Con{b, Con{c, Nil{}}}}}, acc, cold, lbl)))
    case X64Ctx{True{}, _, _, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{_, _, +cur_fid, +cur_r2, +u2p, +u2o0, +u2o1}, _,
        _}} Con{ICallDirect{+dst, +cfid, +args}, Nil{}} X64Step{0n, +cs, +fcs, +ub, +xm0,
          X64Acc{+acc, +lbl, +cold}} TTailCall{+tfid, +targs}:
      low_if(X64Acc, Bool.and(Bool.and(U32.is_ne(u2p, 0), U32.is_eq(cfid, cur_fid)),
          Bool.and(U32.is_eq(tfid, cur_fid),
            Bool.and(U32.is_eq(x_unth(targs, U32.to_nat(U32.sub(u2p, 1))), dst),
              U32.is_eq(x_gu(x_vd(ctx), dst, uc), 1)))),
        _ => (a1 = em(XStore{5, u2o1, 2},
          em(XStore{5, u2o0, 0}, em(XCvt{3, 2, 0}, x_emit_call(ctx, x_lookup_fn_sym(fn_map, cfid), args, acc))));
          X64Acc{x_emit_term(ctx, fn_map, TTailCall{tfid, targs}, nxt, x_stv(ctx, dst, 0,
              em(XMovRI64{0, 0, U32.or(33554432, U32.shln(U32.sub(cur_r2, 1), 8n))}, a1))),
            lbl, cold}),
        _ => x_emit_term_acc(ctx, fn_map, TTailCall{tfid, targs}, nxt,
          x_eop(ctx, fn_map, RVEmpty{}, False{}, cs, fcs, ub, xm0, RVEmpty{}, ICallDirect{dst, cfid, args}, acc, cold,
            lbl)))
    case X64Ctx{_, _, _, _, _, _, _, _, _, _,
      X64Meta{_, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{_, _, _, cur_r2, _, _, _}, _,
        _}} Con{ICallDirect{+dst, +cfid, +args}, Nil{}} X64Step{0n, +cs, +fcs, +ub, +xm0,
          X64Acc{+acc, +lbl, +cold}} TRet{+val}:
      +nargs = b5k_u32_list_len(args)
      low_if(X64Acc, Bool.and(Bool.and(U32.is_eq(dst, val), U32.is_le(nargs, 5)),
          Bool.and(Bool.and(U32.is_zero(cur_r2), U32.is_zero(x_r2_of(ctx, cfid))), Bool.not(x_is_bor(ctx, val)))),
        _ => X64Acc{x_eep(False{}, ctx, XJmpSym{x_lookup_fn_sym(fn_map, cfid)}, x_lds(ctx, 7,
            x_wh(x_o2(ctx), x_load_reg_args(ctx, args, 0, True{}, acc),
              a_1 => x_eif(U32.is_ge(nargs, 5), XMovRR{9, 7}, x_eif(U32.is_ge(nargs, 4), XMovRR{8, 0}, a_1))))),
          lbl, cold},
        _ => x_emit_term_acc(ctx, fn_map, TRet{val}, nxt,
          x_eop(ctx, fn_map, RVEmpty{}, False{}, cs, fcs, ub, xm0, RVEmpty{}, ICallDirect{dst, cfid, args}, acc, cold,
            lbl)))
    case _ Con{op1, +t1} X64Step{0n, consts, fconsts, ub, xm0, X64Acc{acc, lbl, cold}} _:
      x_emit_ops_fused(ctx, fn_map, reuse, t1,
        x_eost(ctx, fn_map, reuse, op1, t1, consts, fconsts, ub, xm0, uc, acc, cold, lbl), uc, term, nxt)
def x_acc_insts(st: X64Acc) -> List<&2, X64Inst>:
  X64Acc{insts, _, cold} = st
  b5k_list_app(X64Inst, cold, insts)
def x_inc_uses(+vd: Nat, vs: List<&2, U32>, uc: RaVec<U32>) -> RaVec<U32>:
  opt_foldl(~U32, ~Nat, ~RaVec<U32>,
    ~(e => v => u => (+vd_1 = e; +v_1 = v; +uc_1 = u; x_su(vd_1, v_1, U32.add(x_gu(vd_1, v_1, uc_1), 1), uc_1))), vd,
      vs,
      uc)
def x_ublk(+vd: Nat, blks: List<&2, IrBlock>, uc: RaVec<U32>) -> RaVec<U32>:
  opt_foldl(~IrBlock, ~Nat, ~RaVec<U32>, ~(v => b => u => (+v0 = v;
    opt_un_blk(RaVec<U32>, b, _ => ops1 => term => opt_foldl(~IrOp, ~Nat, ~RaVec<U32>,
    ~(v1 => op => u1 => x_inc_uses(v1, opt_op_uses_list(op), u1)), v0, ops1,
    x_inc_uses(v0, opt_term_uses_list(term), u))))), vd, blks, uc)
def x_op_pred(+k: U32, +fid: U32, op: IrOp) -> Bool:
  match k op:
    case 0 ICtor{_, _, Con{_, _}}: True{}
    case 0 IReuse{_, _, _, Con{_, _}}: True{}
    case 0 ITake{Con{_, _}, _}: True{}
    case 0 IKeep{_, _}: True{}
    case 0 ISink{_}: True{}
    case 0 IMutField{_, _, _}: True{}
    case 0 IArrOp{_, +aop, _}: Bool.or(Bool.and(U32.is_ge(aop, 71), U32.is_le(aop, 74)),
      Bool.and(U32.is_ge(aop, 78), U32.is_le(aop, 79)))
    case 1 IReuse{_, _, _, _}: True{}
    case 2 ICallDirect{_, _, _}: True{}
    case 2 ICallClosure{_, _, _}: True{}
    case 2 IApply{_, _, _}: True{}
    case 3 ICallDirect{_, cfid, _}: U32.is_eq(cfid, fid)
    case 4 IArrOp{_, _, _}: True{}
    case _ _: False{}
def x_baw(+k: U32, +fid: U32, blks: List<&2, IrBlock>, ops: List<&2, IrOp>) -> Bool:
  match blks ops:
    case Nil{} Nil{}: False{}
    case Con{IrBlock{_, ops1, TTailCall{+tfid, _}}, t} Nil{}:
      Bool.or(Bool.pick(Bool, U32.is_eq(k, 2), U32.is_ne(tfid, fid), Bool.and(U32.is_eq(k, 3), U32.is_eq(tfid, fid))),
        x_baw(k, fid, t, ops1))
    case Con{IrBlock{_, ops1, _}, t} Nil{}: x_baw(k, fid, t, ops1)
    case _ Con{op, ot}: Bool.or(x_op_pred(k, fid, op), x_baw(k, fid, blks, ot))
def x_ru_is_pak1(+ctx: X64Ctx, +cid: U32, fs: List<&2, U32>) -> Bool:
  match fs:
    case Con{f0, Nil{}}: Bool.and(U32.is_ge(cid, 39), U32.is_eq(x_sc_tag(ctx, f0), 2))
    case _: False{}
def x_find_reuse_ops(+ctx: X64Ctx, +vd: Nat, +s: U32, +cls: U32, ops: List<&2, IrOp>, +st: U32) -> U32:
  match ops:
    case Nil{}: st
    case Con{IReuse{+d, +sl, +cid, +fs}, t}:
      +nf = b5k_u32_list_len(fs)
      +st1 = Bool.pick(U32, U32.is_eq(sl, s), Bool.pick(U32,
          Bool.and(Bool.and(U32.is_eq(st, 2), Bool.not(x_ru_is_pak1(ctx, cid, fs))),
            Bool.and(Bool.and(U32.is_ne(d, s), Bool.not(x_in(s, fs))),
              Bool.and(Bool.and(U32.is_gt(nf, 0), U32.is_le(nf, 8)),
                U32.is_eq(Bool.pick(U32, U32.is_le(nf, 1), 0,
                  Bool.pick(U32, U32.is_eq(nf, 2), 1, Bool.pick(U32, U32.is_le(nf, 4), 2, 3))),
                  cls)))),
          1, 0),
        Bool.pick(U32, Bool.and(U32.is_ne(d, s), Bool.not(x_in(s, fs))), st, 0))
      Bool.pick(U32, U32.is_zero(st1), 0, x_find_reuse_ops(ctx, vd, s, cls, t, st1))
    case Con{+op, t}:
      Bool.pick(U32,
        Bool.or(x_in(s, opt_op_dsts(op)), U32.is_ne(x_gu(vd, s, x_inc_uses(vd, opt_op_uses_list(op), RVEmpty{})), 0)),
          0,
        x_find_reuse_ops(ctx, vd, s, cls, t, st))
def x_ru_inc(+id: U32, +ps: RaVec<U32>) -> RaVec<U32>:
  Bool.pick(RaVec<U32>, U32.is_lt(id, 1024), x_su(5n, id, U32.add(x_gu(5n, id, ps), 1), ps), ps)
def x_ru_jmp(+ctx: X64Ctx, mb: Maybe<&2, IrBlock>, vd: Nat, s: U32) -> U32:
  match mb:
    case Some{IrBlock{_, ops, TJmp{tgt}}}: Bool.pick(U32, U32.is_eq(x_find_reuse_ops(ctx, vd, s, 99, ops, 2), 2),
      U32.add(tgt, 1), 0)
    case _: 0
def x_ru_both(a: List<&2, U32>, b: List<&2, U32>) -> List<&2, U32>:
  match a b:
    case Con{x, xt} Con{y, yt}: b5k_list_app(U32, Con{x, xt}, Con{y, yt})
    case _ _: Nil{}
def x_ruw(fuel: Nat, is_t: Bool, tu: Bool, +ctx: X64Ctx, +bmap: RaVec<Maybe<&2, IrBlock>>, +preds: RaVec<U32>,
  +vd: Nat, +s: U32, +cls: U32, +bid: U32, term: IrTerm, mb: Maybe<&2, IrBlock>) -> List<&2, U32>:
  match fuel is_t tu term mb:
    case 0n _ _ _ _: Nil{}
    case _ True{} True{} _ _: Nil{}
    case 1n+p True{} False{} TJmp{+tgt} _:
      Bool.pick(List<&2, U32>,
        Bool.and(U32.is_lt(tgt, 1024), Bool.and(U32.is_ne(tgt, bid), U32.is_eq(x_gu(5n, tgt, preds), 1))),
        x_ruw(p, False{}, False{}, ctx, bmap, preds, vd, s, cls, tgt, TJmp{0},
        ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, tgt, bmap)), Nil{})
    case 1n+p0 True{} False{} TBr{_, +tb, +fb} _:
      +p = p0
      +ok = Bool.and(Bool.and(U32.is_lt(tb, 1024), U32.is_lt(fb, 1024)), Bool.and(U32.is_ne(tb, fb),
          Bool.and(U32.is_eq(x_gu(5n, tb, preds), 1), U32.is_eq(x_gu(5n, fb, preds), 1))))
      +jt = Bool.pick(U32, ok, x_ru_jmp(ctx, ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, tb, bmap), vd, s), 0)
      +m = U32.sub(jt, 1)
      Bool.pick(List<&2, U32>, ok, Bool.pick(List<&2, U32>, Bool.and(U32.is_ne(jt, 0), Bool.and(U32.is_eq(jt,
              Bool.pick(U32, ok, x_ru_jmp(ctx, ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, fb, bmap), vd, s), 0)),
              Bool.and(U32.is_lt(m, 1024), Bool.and(U32.is_ne(m, bid), U32.is_eq(x_gu(5n, m, preds), 2))))),
          x_ruw(p, False{}, False{}, ctx, bmap, preds, vd, s, cls, m, TJmp{0},
            ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, m, bmap)),
          x_ru_both(x_ruw(p, False{}, False{}, ctx, bmap, preds, vd, s, cls, tb, TJmp{0},
            ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, tb, bmap)),
            x_ruw(p, False{}, False{}, ctx, bmap, preds, vd, s, cls, fb, TJmp{0},
              ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, fb, bmap)))),
        Nil{})
    case 1n+p False{} _ _ Some{IrBlock{_, ops, +t2}}:
      +st = x_find_reuse_ops(ctx, vd, s, cls, ops, 2)
      +tu2 = U32.is_ne(x_gu(vd, s, x_inc_uses(vd, opt_term_uses_list(t2), RVEmpty{})), 0)
      Bool.pick(List<&2, U32>, U32.is_eq(st, 1), Bool.pick(List<&2, U32>, tu2, Nil{}, Con{bid, Nil{}}),
        Bool.pick(List<&2, U32>, U32.is_eq(st, 2),
        x_ruw(p, True{}, tu2, ctx, bmap, preds, vd, s, cls, bid, t2, None{}), Nil{}))
    case _ _ _ _ _: Nil{}
def x_scan_reuse_walk(+ctx: X64Ctx, +bmap: RaVec<Maybe<&2, IrBlock>>, +preds: RaVec<U32>, +vd: Nat, blks: List<&2,
  IrBlock>, ops: List<&2, IrOp>, +bid: U32, +term: IrTerm, +seen: RaVec<Bool>,
  +brm: RaVec<RaVec<Bool>>) -> RaVec<RaVec<Bool>>:
  match blks ops:
    case Nil{} Nil{}: brm
    case Con{IrBlock{+id, ops1, term1}, t} Nil{}:
      x_scan_reuse_walk(ctx, bmap, preds, vd, t, Bool.pick(List<&2, IrOp>, U32.is_lt(id, 1024), ops1, Nil{}), id,
        term1, RVEmpty{}, brm)
    case _ Con{ITake{+ds, +s}, +t}:
      +nt = b5k_u32_list_len(ds)
      +cls = Bool.pick(U32, U32.is_le(nt, 1), 0,
        Bool.pick(U32, U32.is_eq(nt, 2), 1, Bool.pick(U32, U32.is_le(nt, 4), 2, 3)))
      +st = Bool.pick(U32,
        Bool.and(Bool.and(U32.is_gt(nt, 0), U32.is_le(nt, 8)),
          Bool.and(Bool.not(x_in(s, ds)), Bool.and(Bool.not(x_is_u2_src(ctx, s)),
              Bool.and(Bool.not(x_is_bor(ctx, s)), Bool.and(Bool.not(x_gb(vd, s, seen)),
                  Bool.not(x_gb(vd, s, ra_vec_get(RaVec<Bool>, 5n, RVEmpty{}, bid, brm)))))))),
        x_find_reuse_ops(ctx, vd, s, cls, t, 2), 0)
      +tu = U32.is_ne(x_gu(vd, s, x_inc_uses(vd, opt_term_uses_list(term), RVEmpty{})), 0)
      hits = Bool.pick(List<&2, U32>, U32.is_eq(st, 1), Bool.pick(List<&2, U32>, tu, Nil{}, Con{bid, Nil{}}),
        Bool.pick(List<&2, U32>, U32.is_eq(st, 2),
          x_ruw(24n, True{}, tu, ctx, bmap, preds, vd, s, cls, bid, term, None{}), Nil{}))
      x_scan_reuse_walk(ctx, bmap, preds, vd, blks, t, bid, term, x_sb(vd, s, seen),
        (+s_1 = s; bids = x_ru_both(Con{bid, Nil{}}, hits); opt_foldl2(~U32, ~Nat, ~U32, ~RaVec<RaVec<Bool>>,
          ~(v0 => s0 => b => m => (+vv = v0; +bid_1 = b; +m0 = m; ra_vec_set(RaVec<Bool>, 5n, bid_1,
            x_sb(vv, s0, ra_vec_get(RaVec<Bool>, 5n, RVEmpty{}, bid_1, m0)), m0))), vd, s_1, bids, brm)))
    case _ Con{IReuse{_, s, _, _}, t}:
      x_scan_reuse_walk(ctx, bmap, preds, vd, blks, t, bid, term, x_sb(vd, s, seen), brm)
    case _ Con{_, t}: x_scan_reuse_walk(ctx, bmap, preds, vd, blks, t, bid, term, seen, brm)
def x_blk_preds_go(blks: List<&2, IrBlock>, ps: RaVec<U32>) -> RaVec<U32>:
  match blks:
    case Nil{}: ps
    case Con{IrBlock{_, _, TJmp{tgt}}, t}: x_blk_preds_go(t, x_ru_inc(tgt, ps))
    case Con{IrBlock{_, _, TBr{_, tb, fb}}, t}: x_blk_preds_go(t, x_ru_inc(fb, x_ru_inc(tb, ps)))
    case Con{IrBlock{_, _, TSwitch{_, arms, db}}, t}: x_blk_preds_go(t, x_ru_inc(db,
        opt_foldl0(~IrSwitchArm, ~RaVec<U32>,
          ~(a => p => opt_un_arm(RaVec<U32>, a, _ => tgt_1 => x_ru_inc(tgt_1, p))), arms, ps)))
    case Con{_, t}: x_blk_preds_go(t, ps)
def x_ru_go(has: Bool, ctx: X64Ctx, vd: Nat, +blks: List<&2, IrBlock>) -> RaVec<RaVec<Bool>>:
  match has:
    case False{}: RVEmpty{}
    case True{}:
      x_scan_reuse_walk(ctx, opt_index_blks(blks, RVEmpty{}),
        x_blk_preds_go(blks, x_su(5n, 0, 2, RVEmpty{})), vd, blks, Nil{}, 0, TJmp{0}, RVEmpty{}, RVEmpty{})
def x_blk_preds(blks: List<&2, IrBlock>) -> RaVec<U32>:
  match blks:
    case Con{b0, Con{b1, Con{b2, t}}}: x_blk_preds_go(Con{b0, Con{b1, Con{b2, t}}}, x_su(5n, 0, 2, RVEmpty{}))
    case _: RVEmpty{}
def x_blk_head_id(blks: List<&2, IrBlock>) -> U32:
  match blks:
    case Nil{}: 4294967295
    case Con{IrBlock{id, _, _}, _}: id
def x_emit_cmov_cc(reuse_lr: Bool, +ctx: X64Ctx, cc: U32, +dst: U32, +vt: U32, +ve: U32, +j1: U32, +nxt: U32,
  acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match reuse_lr:
    case True{}: x_eif(U32.is_ne(j1, nxt), XJmp{j1}, x_stv(ctx, dst, 0, em(XCmov{cc, 0, 1}, acc)))
    case False{}:
      +vtloc = x_loc(ctx, vt)
      +dloc = x_loc(ctx, dst)
      +vtg = x_gpr(vtloc)
      +vtreg = Bool.pick(U32, vtg, vtloc, 1)
      +dreg = Bool.pick(U32, Bool.and(x_gpr(dloc), U32.is_ne(dloc, vtreg)), dloc, 0)
      x_eif(U32.is_ne(j1, nxt), XJmp{j1}, x_stv(ctx, dst, dreg,
        em(XCmov{cc, dreg, vtreg}, x_wh(Bool.not(vtg), x_ldv(ctx, dreg, ve, acc), a => x_ldv(ctx, 1, vt, a)))))
def x_emit_cmov_sel(+ctx: X64Ctx, +cond: U32, +dst: U32, +vt: U32, +ve: U32, +j1: U32, +nxt: U32, st: X64Acc) -> X64Acc:
  match st:
    case X64Acc{acc, lbl, cold}:
      +cloc = x_loc(ctx, cond)
      +cg = x_gpr(cloc)
      +creg = Bool.pick(U32, cg, cloc, 2)
      X64Acc{x_emit_cmov_cc(False{}, ctx, 5, dst, vt, ve, j1, nxt,
        em(XTestRR{creg, creg}, x_wh(Bool.not(cg), acc, a => x_ldv(ctx, 2, cond, a)))), lbl, cold}
def x_cmov_cc_go(+ctx: X64Ctx, +consts: RaVec<U32>, +cop: U32, cc: U32, +l: U32, +r: U32, +dst: U32, +vt: U32,
  +ve: U32, +j1: U32, +nxt: U32, acc: List<&2, X64Inst>, lbl: U32, cold: List<&2, X64Inst>) -> X64Acc:
  rlr = Bool.and(Bool.and(U32.is_zero(x_const_val(ctx, consts, r)),
    Bool.and(Bool.not(x_gpr(x_loc(ctx, l))), Bool.not(x_gpr(x_loc(ctx, r))))),
      Bool.and(U32.is_eq(ve, l), U32.is_eq(vt, r)))
  X64Acc{x_emit_cmov_cc(rlr, ctx, cc, dst, vt, ve, j1, nxt, x_emit_cmp_flags(ctx, consts, cop, l, r, acc)), lbl, cold}
def x_emit_ops_cmov(+ctx: X64Ctx, +fn_map: RaVec<String>, +reuse: RaVec<Bool>, ops: List<&2, IrOp>, step: X64Step,
  +uc: RaVec<U32>, +cond: U32, +dst: U32, +vt: U32, +ve: U32, +j1: U32, +nxt: U32) -> X64Acc:
  match ops step:
    case Nil{} X64Step{_, _, _, _, _, st}: x_emit_cmov_sel(ctx, cond, dst, vt, ve, j1, nxt, st)
    case Con{_, t} X64Step{1n+p, cs, fcs, ub, xm0, st}:
      x_emit_ops_cmov(ctx, fn_map, reuse, t, X64Step{p, cs, fcs, ub, xm0, st}, uc, cond, dst, vt, ve, j1, nxt)
    case Con{ICmp{+cd, +cop, +l, +r}, Nil{}} X64Step{0n, +cs, _, _, _, X64Acc{+acc, +lbl, +cold}}:
      low_if(X64Acc, Bool.and(Bool.and(U32.is_lt(cop, 6), U32.is_eq(cd, cond)), U32.is_eq(x_gu(x_vd(ctx), cd, uc), 1)),
        _ => x_cmov_cc_go(ctx, cs, cop, x_cmp_cc(cop), l, r, dst, vt, ve, j1, nxt, acc, lbl, cold),
        _ => x_emit_cmov_sel(ctx, cond, dst, vt, ve, j1, nxt,
        X64Acc{x_emit_cmp_go(ctx, cs, U32.is_ge(cop, 6), cd, cop, l, r, acc), lbl, cold}))
    case Con{ICmp{+t1, +cop1, +l1, +r1}, Con{ICmp{+cd, 0, +l2, +r2}, Nil{}}} X64Step{0n, +cs, _, _, _,
      X64Acc{+acc, +lbl, +cold}}:
      +vd = x_vd(ctx)
      low_if(X64Acc, Bool.and(Bool.and(U32.is_lt(cop1, 6), Bool.and(U32.is_eq(l2, t1), U32.is_eq(cd, cond))),
          Bool.and(Bool.and(U32.is_eq(x_gu(vd, t1, uc), 1), U32.is_eq(x_gu(vd, cd, uc), 1)),
            U32.is_eq(x_const_val(ctx, cs, r2), 1))),
        _ => x_cmov_cc_go(ctx, cs, cop1, U32.xor(x_cmp_cc(cop1), 1), l1, r1, dst, vt, ve, j1, nxt, acc, lbl, cold),
        _ => x_emit_cmov_sel(ctx, cond, dst, vt, ve, j1, nxt,
          X64Acc{x_emit_cmp_go(ctx, x_clr_const(vd, t1, cs), False{}, cd, 0, l2, r2,
            x_emit_cmp_go(ctx, cs, U32.is_ge(cop1, 6), t1, cop1, l1, r1, acc)), lbl, cold}))
    case Con{ICmp{+t1, 2, +lx, +rc},
      Con{IBin{+d1, 1, +l1, +r1}, Con{IBin{+d2, 1, +l2, +r2}, Con{ICmp{+cd, 0, +lc, +rz}, Nil{}}}}} X64Step{0n, +cs, _,
        _, _, X64Acc{+acc, +lbl, +cold}}:
      +vd = x_vd(ctx)
      +ok1 = Bool.and(Bool.and(Bool.and(U32.is_eq(l1, lx), U32.is_eq(r1, rc)),
        Bool.and(U32.is_eq(l2, rc), U32.is_eq(r2, lx))),
        Bool.and(Bool.and(U32.is_eq(lc, t1), U32.is_eq(cd, cond)), Bool.and(U32.is_eq(vt, d1), U32.is_eq(ve, d2))))
      low_if(X64Acc, Bool.and(Bool.not(x_no_dp_chk(ctx)), Bool.and(ok1,
          Bool.and(Bool.and(U32.is_eq(x_gu(vd, t1, uc), 1), U32.is_eq(x_gu(vd, cd, uc), 1)),
            Bool.and(U32.is_eq(x_gu(vd, d1, uc), 1),
              Bool.and(U32.is_eq(x_gu(vd, d2, uc), 1), U32.is_eq(x_const_val(ctx, cs, rz), 1)))))),
                _ => X64Acc{x_eif(U32.is_ne(j1, nxt),
              XJmp{j1}, x_stv(ctx, dst, 0, em(XCmov{2, 0, 2}, em(XAluRR{1, 0, 1},
                em(XAluRR{1, 2, 0}, em(XMovRR{2, 1}, x_ldv(ctx, 1, rc, x_ldv(ctx, 0, lx, acc)))))))),
              lbl, cold}, _ => +c1 = x_clr_const(vd, t1, cs);
        +c2 = x_clr_const(vd, d1, c1);
        a1 = x_emit_bin_go(ctx, False{}, False{}, c1, RVEmpty{}, 0, d1, 1, l1, r1, lbl,
          x_emit_cmp_go(ctx, cs, False{}, t1, 2, lx, rc, acc));
        x_emit_cmov_sel(ctx, cond, dst, vt, ve, j1, nxt,
          X64Acc{x_emit_cmp_go(ctx, x_clr_const(vd, d2, c2), False{}, cd, 0, lc, rz,
            x_emit_bin_go(ctx, False{}, False{}, c2, RVEmpty{}, 0, d2, 1, l2, r2, U32.add(lbl, 1), a1)),
            U32.add(lbl, 2), cold}))
    case Con{op1, +t1} X64Step{0n, consts, fconsts, ub, xm0, X64Acc{acc, lbl, cold}}:
      x_emit_ops_cmov(ctx, fn_map, reuse, t1,
        x_eost(ctx, fn_map, reuse, op1, t1, consts, fconsts, ub, xm0, uc, acc, cold, lbl), uc, cond, dst, vt,
        ve, j1, nxt)
def x_emit_one_blk(+ctx: X64Ctx, +fn_map: RaVec<String>, +uc: RaVec<U32>, +brm: RaVec<RaVec<Bool>>, +id: U32,
  ops: List<&2, IrOp>, term: IrTerm, nxt: U32, st: X64Acc) -> X64Acc:
  X64Acc{acc, lbl, cold} = st
  x_emit_ops_fused(ctx, fn_map,
    Bool.pick(RaVec<Bool>, U32.is_lt(id, 1024), ra_vec_get(RaVec<Bool>, 5n, RVEmpty{}, id, brm), RVEmpty{}),
    ops,
    X64Step{0n, RVEmpty{}, RVEmpty{}, RVEmpty{}, 0, X64Acc{em(XLabel{id}, acc), lbl, cold}}, uc, term, nxt)
def x_emit_blocks(+ctx: X64Ctx, +fn_map: RaVec<String>, +uc: RaVec<U32>, +brm: RaVec<RaVec<Bool>>, +preds: RaVec<U32>,
  blks: List<&2, IrBlock>, skip: Nat, st: X64Acc) -> X64Acc:
  match blks skip:
    case Nil{} _: st
    case Con{_, t} 1n+p: x_emit_blocks(ctx, fn_map, uc, brm, preds, t, p, st)
    case Con{IrBlock{id, ops, term}, Nil{}} 0n: x_emit_one_blk(ctx, fn_map, uc, brm, id, ops, term, 4294967295, st)
    case Con{IrBlock{+id0, +ops0, TBr{+cond, +tb, +eb}}, Con{IrBlock{+id1, Con{ICopy{+d1, +v1}, Nil{}}, TJmp{+j1}},
      Con{IrBlock{+id2, Con{ICopy{+d2, +v2}, Nil{}}, TJmp{+j2}}, +t3}}} 0n:
      X64Acc{+acc, +lbl, +cold} = st
      +o1 = Bool.and(U32.is_eq(id1, tb), U32.is_eq(id2, eb))
      +o2 = Bool.and(U32.is_eq(id1, eb), U32.is_eq(id2, tb))
      +ok = Bool.and(Bool.and(x_o2(ctx), Bool.and(U32.is_eq(d1, d2), Bool.and(U32.is_eq(j1, j2), U32.is_ne(tb, eb)))),
        Bool.and(Bool.or(o1, o2), Bool.and(Bool.and(U32.is_lt(id1, 1024), U32.is_lt(id2, 1024)),
        Bool.and(U32.is_eq(x_gu(5n, id1, preds), 1), U32.is_eq(x_gu(5n, id2, preds), 1)))))
      st1 = low_if(X64Acc, ok, _ => x_emit_ops_cmov(ctx, fn_map,
        Bool.pick(RaVec<Bool>, U32.is_lt(id0, 1024), ra_vec_get(RaVec<Bool>, 5n, RVEmpty{}, id0, brm), RVEmpty{}), ops0,
        X64Step{0n, RVEmpty{}, RVEmpty{}, RVEmpty{}, 0, X64Acc{em(XLabel{id0}, acc), lbl, cold}}, uc, cond, d1,
        Bool.pick(U32, o1, v1, v2), Bool.pick(U32, o1, v2, v1), j1, x_blk_head_id(t3)),
        _ => x_emit_one_blk(ctx, fn_map, uc, brm, id0, ops0, TBr{cond, tb, eb}, id1, X64Acc{acc, lbl, cold}))
      x_emit_blocks(ctx, fn_map, uc, brm, preds, Con{IrBlock{id1, Con{ICopy{d1, v1}, Nil{}}, TJmp{j1}},
        Con{IrBlock{id2, Con{ICopy{d2, v2}, Nil{}}, TJmp{j2}}, t3}}, Bool.pick(Nat, ok, 2n, 0n), st1)
    case Con{IrBlock{id, ops, term}, Con{IrBlock{+nid, nops, nterm}, t2}} 0n:
      x_emit_blocks(ctx, fn_map, uc, brm, preds, Con{IrBlock{nid, nops, nterm}, t2}, 0n,
        x_emit_one_blk(ctx, fn_map, uc, brm, id, ops, term, nid, st))
def x64_lower_fn(fn_map: RaVec<String>, heap_off: U32, f: IrFn) -> X64Fn:
  match f:
    case IrFn{_, name, +arity, +nregs, _, _, _, blocks}:
      scr = U32.add(16, U32.mul(U32.max(16, arity), 8))
      +frame = x64_align16(U32.add(scr, U32.mul(U32.max(nregs, arity), 8)))
      +ctx : X64Ctx = X64Ctx{False{}, RVEmpty{}, 0n, 16, U32.sub(0, 8), 0, 0, frame, Nil{}, heap_off, x_empty_meta()}
      a0 = em(XStore{5, U32.sub(0, 8), 7}, em(XSubRsp{frame}, em(XMovRR{5, 4}, em(XPush{5}, Nil{}))))
      a1 = x_save_params_go(ctx, U32.to_nat(arity), 0, a0)
      X64Fn{String.append("$direct.", name), True{}, b5k_list_rev(X64Inst,
        x_acc_insts(x_emit_blocks(ctx, fn_map, RVEmpty{}, RVEmpty{}, RVEmpty{}, blocks, 0n,
        X64Acc{a1, 2147483648, Nil{}})))}
def x_pick_free_callee(+ce: List<&2, U32>) -> U32:
  Bool.pick(U32, x_in(15, ce), Bool.pick(U32, x_in(14, ce),
    Bool.pick(U32, x_in(13, ce), Bool.pick(U32, x_in(12, ce), Bool.pick(U32, x_in(3, ce), 0, 3), 12), 13), 14), 15)
def x_init_mem(has_r: Bool, has_d: Bool, mr: U32, md: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match has_r has_d:
    case True{} _: em(XLoad{mr, 7, 0}, acc)
    case False{} True{}: em(XStore{5, md, 0}, em(XLoad{0, 7, 0}, acc))
    case False{} False{}: acc
type X64DefSt is Data:
  X64DefSt{c31: RaVec<U32>, sc: RaVec<U32>, nf: Bool, stc: Bool, harr: Bool, hc: Bool}
def x_un_ds(-R: Type, d: X64DefSt, k: RaVec<U32> -> RaVec<U32> -> Bool -> Bool -> Bool -> Bool -> R) -> R:
  X64DefSt{a, b, c, e, f, g} = d
  k(a, b, c, e, f, g)
def x_msc(+tag: U32, +vd: Nat, arity: U32, +v: U32, +m: RaVec<U32>) -> RaVec<U32>:
  +cur = x_gu(vd, v, m)
  ra_vec_set_if(U32, vd,
    Bool.and(U32.is_ge(v, arity), Bool.or(U32.is_zero(cur), Bool.and(U32.is_eq(tag, 1), U32.is_eq(cur, 2)))), v, tag, m)
def x_mc(+vd: Nat, arity: U32, +v: U32, val: U32, +m: RaVec<U32>) -> RaVec<U32>:
  ok = Bool.and(U32.is_ge(v, arity), U32.is_zero(x_gu(vd, v, m)))
  Bool.pick(RaVec<U32>, ok, x_su(vd, v, U32.add(val, 1), m), x_su(vd, v, 4294967295, m))
def x_m2(vd: Nat, v: U32, m: RaVec<U32>) -> RaVec<U32>: x_su(vd, v, 4294967295, m)
def x_def_pak(+vd: Nat, arity: U32, +d: U32, cid: U32, f0: U32, +sc: RaVec<U32>) -> RaVec<U32> & Bool:
  +is_pak = Bool.and(U32.is_ge(cid, 39), U32.is_eq(x_gu(vd, f0, sc), 2))
  (Bool.pick(RaVec<U32>, is_pak, x_msc(1, vd, arity, d, sc), x_m2(vd, d, sc)), is_pak)
def x_def_op(+vd: Nat, +arity: U32, op: IrOp, st: X64DefSt) -> X64DefSt:
  match op st:
    case IConst{+d, +val} X64DefSt{+c31, sc, nf, stc, ha, hc}:
      c1 = Bool.pick(RaVec<U32>, U32.is_lt(val, 2147483647), x_mc(vd, arity, d, val, c31), x_m2(vd, d, c31))
      X64DefSt{c1, x_msc(2, vd, arity, d, sc), nf, stc, ha, hc}
    case IFlt{+d, _} X64DefSt{c31, sc, nf, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_msc(2, vd, arity, d, sc), nf, stc, ha, hc}
    case IBin{+d, _, _, _} X64DefSt{c31, sc, nf, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_msc(2, vd, arity, d, sc), nf, stc, ha, hc}
    case IUn{+d, _, _} X64DefSt{c31, sc, nf, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_msc(2, vd, arity, d, sc), nf, stc, ha, hc}
    case ICmp{+d, _, _, _} X64DefSt{c31, sc, nf, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_msc(1, vd, arity, d, sc), nf, stc, ha, hc}
    case ITag{+d, _} X64DefSt{c31, sc, nf, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_msc(1, vd, arity, d, sc), nf, stc, ha, hc}
    case ICtor{+d, _, Nil{}} X64DefSt{c31, sc, nf, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_msc(1, vd, arity, d, sc), nf, stc, ha, hc}
    case ICtor{+d, cid, Con{f0, Nil{}}} X64DefSt{c31, sc, nf, stc, ha, hc}:
      ra_un_pair(RaVec<U32>, Bool, X64DefSt, x_def_pak(vd, arity, d, cid, f0, sc),
        sc1 => is_pak => X64DefSt{x_m2(vd, d, c31), sc1, Bool.or(nf, Bool.not(is_pak)), stc, ha, hc})
    case ICtor{+d, _, Con{_, _}} X64DefSt{c31, sc, _, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_m2(vd, d, sc), True{}, stc, ha, hc}
    case ICopy{+d, _} X64DefSt{c31, sc, nf, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_m2(vd, d, sc), nf, stc, ha, hc}
    case IStatic{+d, _} X64DefSt{c31, sc, nf, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_m2(vd, d, sc), nf, stc, ha, hc}
    case ILut{+d, _, _, _} X64DefSt{c31, sc, nf, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_msc(2, vd, arity, d, sc), nf, stc, ha, hc}
    case ILoad{+d, _, _} X64DefSt{c31, sc, nf, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_m2(vd, d, sc), nf, stc, ha, hc}
    case IStore{_, _, _} _: st
    case ITake{Nil{}, _} _: st
    case IArrOp{+ds, +aop, _} X64DefSt{c31, sc, _, stc, ha, hc}:
      +is_ha = Bool.or(Bool.and(U32.is_ge(aop, 72), U32.is_le(aop, 74)),
        Bool.and(U32.is_ge(aop, 78), U32.is_le(aop, 81)))
      +is_sa = U32.is_ge(aop, 1000)
      X64DefSt{ra_vec_set_all(U32, vd, 4294967295, ds, c31), ra_vec_set_all(U32, vd, 4294967295, ds, sc), True{}, stc,
        Bool.or(ha, is_ha), Bool.or(hc, Bool.not(Bool.or(is_ha, Bool.or(is_sa, U32.is_eq(aop, 75)))))}
    case IReuse{+d, _, cid, Con{f0, Nil{}}} X64DefSt{c31, sc, _, stc, ha, _}:
      ra_un_pair(RaVec<U32>, Bool, X64DefSt, x_def_pak(vd, arity, d, cid, f0, sc),
        sc1 => _ => X64DefSt{x_m2(vd, d, c31), sc1, True{}, stc, ha, True{}})
    case IAlloca{+d, _} X64DefSt{c31, sc, _, stc, ha, hc}:
      X64DefSt{x_m2(vd, d, c31), x_m2(vd, d, sc), True{}, stc, ha, hc}
    case o X64DefSt{c31, sc, _, stc, ha, _}:
      +ds = opt_op_dsts(o)
      X64DefSt{ra_vec_set_all(U32, vd, 4294967295, ds, c31), ra_vec_set_all(U32, vd, 4294967295, ds, sc), True{}, stc,
        ha, True{}}
def x_def_term(+fn_fid: U32, term: IrTerm, st: X64DefSt) -> X64DefSt:
  match term st:
    case TTailCall{fid, args} X64DefSt{c31, sc, nf, stc, ha, hc}:
      +is_st = Bool.and(U32.is_eq(fid, fn_fid), U32.is_le(b5k_u32_list_len(args), 64))
      X64DefSt{c31, sc, Bool.or(nf, Bool.not(is_st)), Bool.or(stc, is_st), ha, Bool.or(hc, Bool.not(is_st))}
    case TFail{_} X64DefSt{c31, sc, _, stc, ha, _}: X64DefSt{c31, sc, True{}, stc, ha, True{}}
    case _ _: st
def x_dblk(+vd: Nat, +arity: U32, +fn_fid: U32, blks: List<&2, IrBlock>, st: X64DefSt) -> X64DefSt:
  opt_foldl3(~IrBlock, ~Nat, ~U32, ~U32, ~X64DefSt, ~(v => ar => ff => b => s => opt_un_blk(X64DefSt, b,
    _ => ops1 => term => opt_foldl2(~IrOp, ~Nat, ~U32, ~X64DefSt, ~(v1 => a1 => op => s1 => x_def_op(v1, a1, op, s1)),
    v, ar, ops1, x_def_term(ff, term, s)))), vd, arity, fn_fid, blks, st)
type X64HiSt is Data:
  X64HiSt{hu: RaVec<Bool>, cm: RaVec<Bool>}
def x_hb(+vd: Nat, +v: U32, st: X64HiSt) -> X64HiSt:
  X64HiSt{hu, cm} = st
  X64HiSt{x_sb(vd, v, hu), x_sb(vd, v, cm)}
def x_hbs(+vd: Nat, +vs: List<&2, U32>, st: X64HiSt) -> X64HiSt:
  X64HiSt{hu, cm} = st
  X64HiSt{ra_vec_set_all(Bool, vd, True{}, vs, hu), ra_vec_set_all(Bool, vd, True{}, vs, cm)}
def x_hi_op(+vd: Nat, +cval: RaVec<U32>, op: IrOp, st: X64HiSt) -> X64HiSt:
  match op st:
    case IBin{_, +bop, +l, +r} X64HiSt{+hu, cm}:
      +rv = x_gu(vd, r, cval)
      +c = U32.sub(rv, 1)
      r_fold = Bool.or(Bool.or(x_is_simple_alu(bop), U32.is_eq(bop, 15)), Bool.and(x_cv(rv),
        Bool.or(Bool.and(Bool.or(U32.is_eq(bop, 8), Bool.or(U32.is_eq(bop, 9), U32.is_eq(bop, 16))), U32.is_lt(c, 64)),
          Bool.or(Bool.and(U32.is_eq(bop, 2), x_is_mul_sr(c)),
        Bool.and(Bool.or(U32.is_eq(bop, 3), U32.is_eq(bop, 4)), U32.is_ge(c, 2))))))
      hu1 = Bool.pick(RaVec<Bool>, Bool.or(U32.is_le(bop, 2), U32.is_eq(bop, 16)), hu,
        Bool.pick(RaVec<Bool>, U32.is_eq(bop, 8), x_sb(vd, r, hu),
        Bool.pick(RaVec<Bool>, U32.is_eq(bop, 5), x_sbi(Bool.not(x_cv(x_gu(vd, l, cval))), vd, r,
        x_sbi(Bool.not(x_cv(rv)), vd, l, hu)), x_sb(vd, r, x_sb(vd, l, hu)))))
      X64HiSt{hu1, x_sbi(Bool.not(r_fold), vd, r, x_sb(vd, l, cm))}
    case IUn{_, +uop, +s} X64HiSt{hu, cm}:
      +sv = x_gu(vd, s, cval)
      s_fold = Bool.and(U32.is_eq(uop, 4), Bool.and(x_cv(sv), U32.is_le(U32.sub(sv, 1), 65535)))
      X64HiSt{x_sbi(U32.is_ne(uop, 0), vd, s, hu), x_sbi(Bool.not(s_fold), vd, s, cm)}
    case ICmp{_, +cop, +l, +r} X64HiSt{hu, cm}:
      X64HiSt{x_sb(vd, r, x_sb(vd, l, hu)), x_sbi(U32.is_ge(cop, 6), vd, r, x_sb(vd, l, cm))}
    case IArrOp{_, +aop, Con{a, Con{i, Con{+cv, Nil{}}}}} X64HiSt{hu, cm}:
      is_rmw = Bool.and(Bool.or(U32.is_eq(aop, 80), U32.is_eq(aop, 81)), x_cv(x_gu(vd, cv, cval)))
      x_hb(vd, i, x_hb(vd, a, X64HiSt{x_sb(vd, cv, hu), x_sbi(Bool.not(is_rmw), vd, cv, cm)}))
    case o _: x_hbs(vd, opt_op_uses_list(o), st)
def x_hblk(+vd: Nat, +cval: RaVec<U32>, blks: List<&2, IrBlock>, st: X64HiSt) -> X64HiSt:
  opt_foldl2(~IrBlock, ~Nat, ~RaVec<U32>, ~X64HiSt, ~(v => cv => b => s => (+v0 = v;
    opt_un_blk(X64HiSt, b, _ => ops1 => term => opt_foldl2(~IrOp, ~Nat, ~RaVec<U32>, ~X64HiSt,
    ~(v1 => c1 => op => s1 => x_hi_op(v1, c1, op, s1)), v0, cv, ops1,
    x_hbs(v0, opt_term_uses_list(term), s))))), vd, cval, blks, st)
def x_nus(+vd: Nat, +arity: U32, ao: RaVec<U32>, +v: U32, nu: RaVec<Bool>) -> RaVec<Bool>:
  +nu1 = x_sb(vd, v, nu)
  +o = x_gu(vd, v, ao)
  x_sbi(Bool.and(U32.is_gt(o, 0), U32.is_le(o, arity)), vd, U32.sub(o, 1), nu1)
def x_nu_tc(+vd: Nat, args: List<&2, U32>, +idx: U32, +nu: RaVec<Bool>) -> RaVec<Bool>:
  match args:
    case Nil{}: nu
    case Con{a, t}: x_nu_tc(vd, t, U32.add(idx, 1), x_sbi(x_gb(vd, idx, nu), vd, a, nu))
def x_nubw(+vd: Nat, blks: List<&2, IrBlock>, ops: List<&2, IrOp>, bad: RaVec<Bool>) -> RaVec<Bool>:
  match blks ops:
    case Nil{} Nil{}: bad
    case Con{IrBlock{_, ops1, _}, t} Nil{}: x_nubw(vd, t, ops1, bad)
    case _ Con{ITag{_, s}, ot}: x_nubw(vd, blks, ot, x_sb(vd, s, bad))
    case _ Con{ITake{_, s}, ot}: x_nubw(vd, blks, ot, x_sb(vd, s, bad))
    case _ Con{ICallDirect{_, _, args}, ot}: x_nubw(vd, blks, ot, ra_vec_set_all(Bool, vd, True{}, args, bad))
    case _ Con{ICallClosure{_, _, caps}, ot}: x_nubw(vd, blks, ot, ra_vec_set_all(Bool, vd, True{}, caps, bad))
    case _ Con{IApply{_, c, a}, ot}: x_nubw(vd, blks, ot, x_sb(vd, a, x_sb(vd, c, bad)))
    case _ Con{_, ot}: x_nubw(vd, blks, ot, bad)
def x_nu_term(vd: Nat, arity: U32, fn_fid: U32, ao: RaVec<U32>, term: IrTerm, +nu: RaVec<Bool>) -> RaVec<Bool>:
  match term:
    case TBr{c, _, _}: x_nus(vd, arity, ao, c, nu)
    case TTailCall{fid, args}: Bool.pick(RaVec<Bool>, U32.is_eq(fid, fn_fid), x_nu_tc(vd, args, 0, nu), nu)
    case _: nu
def x_nuw(+vd: Nat, +arity: U32, +fn_fid: U32, +ao: RaVec<U32>, +bad: RaVec<Bool>, blks: List<&2, IrBlock>,
  ops: List<&2, IrOp>, term: IrTerm, +nu: RaVec<Bool>) -> RaVec<Bool>:
  match blks ops:
    case Nil{} Nil{}: x_nu_term(vd, arity, fn_fid, ao, term, nu)
    case Con{IrBlock{_, ops1, term1}, t} Nil{}:
      x_nuw(vd, arity, fn_fid, ao, bad, t, ops1, term1, x_nu_term(vd, arity, fn_fid, ao, term, nu))
    case _ Con{IBin{_, bop, +l, +r}, ot}:
      ok = Bool.or(U32.is_ne(bop, 0), Bool.not(Bool.or(x_gb(vd, l, bad), x_gb(vd, r, bad))))
      x_nuw(vd, arity, fn_fid, ao, bad, blks, ot, term,
        Bool.pick(RaVec<Bool>, ok, x_nus(vd, arity, ao, r, x_nus(vd, arity, ao, l, nu)), nu))
    case _ Con{IUn{_, _, s}, ot}: x_nuw(vd, arity, fn_fid, ao, bad, blks, ot, term, x_nus(vd, arity, ao, s, nu))
    case _ Con{ICmp{_, cop, l, r}, ot}:
      x_nuw(vd, arity, fn_fid, ao, bad, blks, ot, term,
        Bool.pick(RaVec<Bool>, U32.is_ge(cop, 1), x_nus(vd, arity, ao, r, x_nus(vd, arity, ao, l, nu)), nu))
    case _ Con{_, ot}: x_nuw(vd, arity, fn_fid, ao, bad, blks, ot, term, nu)
type X64HoistSt is Data:
  X64HoistSt{org: RaVec<U32>, used: RaVec<U32>, bad: RaVec<Bool>, sc_arr: RaVec<Bool>, wrap: RaVec<U32>}
def x_init_seq(+is_shl: Bool, +vd: Nat, n: Nat, +idx: U32, m: RaVec<U32>) -> RaVec<U32>:
  match n:
    case 0n: m
    case 1n+p:
      v = Bool.pick(U32, is_shl, U32.shln(1, U32.to_nat(idx)), U32.add(idx, 1))
      x_init_seq(is_shl, vd, p, U32.add(idx, 1), x_su(vd, idx, v, m))
def x_horg(vd: Nat, v: U32, st: X64HoistSt) -> U32:
  match st:
    case X64HoistSt{org, _, _, _, _}: x_gu(vd, v, org)
def x_hkl(+vd: Nat, +arity: U32, +d: U32, st: X64HoistSt) -> X64HoistSt:
  match st:
    case X64HoistSt{+org, used, +bad, sca, wr}:
      +is_p = U32.is_lt(d, arity)
      org1 = Bool.pick(RaVec<U32>, is_p, org, x_su(vd, d, 4294967295, org))
      bad1 = Bool.pick(RaVec<Bool>, is_p, x_sb(vd, d, bad), bad)
      X64HoistSt{org1, used, bad1, sca, wr}
def x_hoist_join(+cur: U32, +so: U32) -> U32: Bool.pick(U32, U32.is_zero(so), cur,
  Bool.pick(U32, Bool.or(U32.is_zero(cur), U32.is_eq(cur, so)), so, 4294967295))
def x_hpr(+vd: Nat, +arity: U32, +d: U32, +so: U32, st: X64HoistSt) -> X64HoistSt:
  match st:
    case X64HoistSt{+org, used, +bad, sca, wr}:
      +cur = x_gu(vd, d, org)
      +is_p = U32.is_lt(d, arity)
      p_bad = Bool.and(is_p, U32.is_ne(so, U32.add(d, 1)))
      bad1 = Bool.pick(RaVec<Bool>, p_bad, x_sb(vd, d, bad), bad)
      nv = x_hoist_join(cur, so)
      org1 = Bool.pick(RaVec<U32>, is_p, org, x_su(vd, d, nv, org))
      X64HoistSt{org1, used, bad1, sca, wr}
def x_hoist_wrap(+vd: Nat, +arity: U32, +d: U32, f0: U32, +st: X64HoistSt) -> X64HoistSt:
  +fo = x_horg(vd, f0, st)
  ok = Bool.and(U32.is_gt(fo, 65536), U32.is_le(fo, U32.add(65536, arity)))
  Bool.pick(X64HoistSt, ok, x_hpr(vd, arity, d, U32.sub(fo, 65536), st), x_hkl(vd, arity, d, st))
def x_hoist_mark_use(+vd: Nat, +arity: U32, a: U32, is_nsc: Bool, st: X64HoistSt) -> X64HoistSt:
  match st:
    case X64HoistSt{+org, +used, +bad, +sca, +wr}:
      +ao = x_gu(vd, a, org)
      +is_f0 = U32.is_ge(ao, 65536)
      +base = Bool.pick(U32, is_f0, U32.sub(ao, 65536), ao)
      +ok = Bool.and(U32.is_gt(base, 0), U32.is_le(base, arity))
      +pi = U32.sub(base, 1)
      +ww = Bool.pick(U32, is_f0, 2, 1)
      +cw = x_gu(vd, pi, wr)
      bad1 = Bool.pick(RaVec<Bool>, Bool.and(ok, Bool.and(U32.is_ne(cw, 0), U32.is_ne(cw, ww))), x_sb(vd, pi, bad), bad)
      wr1 = Bool.pick(RaVec<U32>, Bool.and(ok, U32.is_zero(cw)), x_su(vd, pi, ww, wr), wr)
      used1 = Bool.pick(RaVec<U32>, ok, x_su(vd, pi, U32.add(x_gu(vd, pi, used), 1), used), used)
      sca1 = Bool.pick(RaVec<Bool>, Bool.and(ok, is_nsc), x_sb(vd, pi, sca), sca)
      X64HoistSt{org, used1, bad1, sca1, wr1}
def x_hoist_arr_nsc(+vd: Nat, sc: RaVec<U32>, +aop: U32, args: List<&2, U32>) -> Bool:
  match args:
    case Con{_, Con{_, Con{v, _}}}:
      Bool.or(Bool.and(U32.is_ge(aop, 79), U32.is_le(aop, 81)),
        Bool.and(Bool.or(U32.is_eq(aop, 73), U32.is_eq(aop, 74)), U32.is_eq(x_gu(vd, v, sc), 2)))
    case _: False{}
def x_hoist_op(+vd: Nat, +arity: U32, sc: RaVec<U32>, op: IrOp, +st: X64HoistSt) -> X64HoistSt:
  match op:
    case ICopy{d, s}: x_hpr(vd, arity, d, x_horg(vd, s, st), st)
    case IArrOp{+dsts, +aop, +args}:
      match dsts args:
        case Con{+da, t} Con{+a, _}:
          is_u = Bool.or(Bool.and(U32.is_ge(aop, 72), U32.is_le(aop, 74)),
            Bool.and(U32.is_ge(aop, 78), U32.is_le(aop, 81)))
          is_p = Bool.or(Bool.and(U32.is_ge(aop, 72), U32.is_le(aop, 75)),
            Bool.and(U32.is_ge(aop, 79), U32.is_le(aop, 81)))
          +st1 = Bool.pick(X64HoistSt, is_u, x_hoist_mark_use(vd, arity, a, x_hoist_arr_nsc(vd, sc, aop, args), st), st)
          st2 = Bool.pick(X64HoistSt, is_p, x_hpr(vd, arity, da, x_horg(vd, a, st1), st1), x_hkl(vd, arity, da, st1))
          opt_foldl2(~U32, ~Nat, ~U32, ~X64HoistSt, ~(v0 => ar0 => d_1 => s_1 => x_hkl(v0, ar0, d_1, s_1)), vd,
            arity, t, st2)
        case _ _: opt_foldl2(~U32, ~Nat, ~U32, ~X64HoistSt,
          ~(v0 => ar0 => d_1 => s_1 => x_hkl(v0, ar0, d_1, s_1)), vd, arity, dsts, st)
    case ITake{Con{+d0, t}, s}:
      +so = x_horg(vd, s, st)
      ok = Bool.and(U32.is_gt(so, 0), U32.is_le(so, arity))
      st1 = Bool.pick(X64HoistSt, ok, x_hpr(vd, arity, d0, U32.or(so, 65536), st), x_hkl(vd, arity, d0, st))
      opt_foldl2(~U32, ~Nat, ~U32, ~X64HoistSt, ~(v0 => ar0 => d_1 => s_1 => x_hkl(v0, ar0, d_1, s_1)), vd,
        arity, t, st1)
    case ITake{Nil{}, _}: st
    case ICtor{d, _, Con{f0, _}}: x_hoist_wrap(vd, arity, d, f0, st)
    case IReuse{d, _, _, Con{f0, _}}: x_hoist_wrap(vd, arity, d, f0, st)
    case _:
      +d1 = opt_op_dst1(op)
      Bool.pick(X64HoistSt, U32.is_zero(d1), st, x_hkl(vd, arity, U32.sub(d1, 1), st))
def x_hoist_tc_args(+vd: Nat, args: List<&2, U32>, +idx: U32, +org: RaVec<U32>, +bad: RaVec<Bool>) -> RaVec<Bool>:
  match args:
    case Nil{}: bad
    case Con{a, t}:
      x_hoist_tc_args(vd, t, U32.add(idx, 1), org,
        ra_vec_set_if(Bool, vd, U32.is_ne(x_gu(vd, a, org), U32.add(idx, 1)), idx, True{}, bad))
def x_hoist_term(vd: Nat, fn_fid: U32, term: IrTerm, st: X64HoistSt) -> X64HoistSt:
  match term st:
    case TTailCall{fid, args} X64HoistSt{+org, used, +bad, sca, wr}:
      X64HoistSt{org, used, Bool.pick(RaVec<Bool>, U32.is_eq(fid, fn_fid), x_hoist_tc_args(vd, args, 0, org, bad), bad),
        sca, wr}
    case _ _: st
def x_hoist_walk(+vd: Nat, +arity: U32, +fn_fid: U32, +sc: RaVec<U32>, blks: List<&2, IrBlock>,
  st: X64HoistSt) -> X64HoistSt:
  match blks:
    case Nil{}: st
    case Con{IrBlock{_, ops1, term1}, t}:
      x_hoist_walk(vd, arity, fn_fid, sc, t, x_hoist_term(vd, fn_fid, term1,
        opt_foldl3(~IrOp, ~Nat, ~U32, ~RaVec<U32>, ~X64HoistSt,
        ~(v1 => a1 => sc1 => op => s1 => x_hoist_op(v1, a1, sc1, op, s1)), vd, arity, sc, ops1, st)))
type X64HPick is Data:
  X64HPick{h0: U32, h0_sc: Bool, h1: U32, h1_sc: Bool, h2: U32, h2_sc: Bool, hx: List<&2, X64Ha>}
def x_hoist_pick_ext(+vd: Nat, n: Nat, +idx: U32, +min_u: U32, +used: RaVec<U32>, +bad: RaVec<Bool>,
  +sca: RaVec<Bool>, +wr: RaVec<U32>, +h0: U32, +h1: U32, +h2: U32, rem: Nat, +acc: List<&2, X64Ha>) -> List<&2, X64Ha>:
  match n rem:
    case 0n _: acc
    case _ 0n: acc
    case 1n+p 1n+r:
      +p1 = p; +r1 = r
      +u = x_gu(vd, idx, used)
      +hid = Bool.pick(U32, U32.is_eq(x_gu(vd, idx, wr), 2), U32.or(U32.add(idx, 1), 65536), U32.add(idx, 1))
      +ok = Bool.and(U32.is_ge(u, min_u),
        Bool.and(Bool.not(x_gb(vd, idx, bad)),
          Bool.and(U32.is_ne(hid, h0), Bool.and(U32.is_ne(hid, h1), U32.is_ne(hid, h2)))))
      low_if(List<&2, X64Ha>, ok,
        _ => x_hoist_pick_ext(vd, p1, U32.add(idx, 1), min_u, used, bad, sca, wr, h0, h1, h2, r1,
        Con{X64Ha{hid, 0, 0, x_gb(vd, idx, sca)}, acc}),
        _ => x_hoist_pick_ext(vd, p1, U32.add(idx, 1), min_u, used, bad, sca, wr, h0, h1, h2, 1n+r1, acc))
def x_hoist_pick(+vd: Nat, n: Nat, +idx: U32, +min_u: U32, +used: RaVec<U32>, +bad: RaVec<Bool>, +sca: RaVec<Bool>,
  +wr: RaVec<U32>, +h0: U32, +u0: U32, +h0_sc: Bool, +h1: U32, +u1: U32, +h1_sc: Bool, +h2: U32, +u2: U32,
  +h2_sc: Bool) -> X64HPick:
  match n:
    case 0n: X64HPick{h0, h0_sc, h1, h1_sc, h2, h2_sc, Nil{}}
    case 1n+p:
      +u = x_gu(vd, idx, used)
      +ok = Bool.and(U32.is_ge(u, min_u), Bool.not(x_gb(vd, idx, bad)))
      +is_sc = x_gb(vd, idx, sca)
      +hid = Bool.pick(U32, U32.is_eq(x_gu(vd, idx, wr), 2), U32.or(U32.add(idx, 1), 65536), U32.add(idx, 1))
      +b0 = Bool.and(ok, U32.is_gt(u, u0))
      +b1 = Bool.and(ok, Bool.and(Bool.not(b0), U32.is_gt(u, u1)))
      +b2 = Bool.and(ok, Bool.and(Bool.not(b0), Bool.and(Bool.not(b1), U32.is_gt(u, u2))))
      x_hoist_pick(vd, p, U32.add(idx, 1), min_u, used, bad, sca, wr, Bool.pick(U32, b0, hid, h0),
        Bool.pick(U32, b0, u, u0),
        Bool.pick(Bool, b0, is_sc, h0_sc), Bool.pick(U32, b0, h0, Bool.pick(U32, b1, hid, h1)),
          Bool.pick(U32, b0, u0, Bool.pick(U32, b1, u, u1)),
        Bool.pick(Bool, b0, h0_sc, Bool.pick(Bool, b1, is_sc, h1_sc)),
          Bool.pick(U32, Bool.or(b0, b1), h1, Bool.pick(U32, b2, hid, h2)),
        Bool.pick(U32, Bool.or(b0, b1), u1, Bool.pick(U32, b2, u, u2)),
          Bool.pick(Bool, Bool.or(b0, b1), h1_sc, Bool.pick(Bool, b2, is_sc, h2_sc)))
def x_hoist_pick_fin(+vd: Nat, +arity: U32, +min_u: U32, +used: RaVec<U32>, +bad: RaVec<Bool>, +sca: RaVec<Bool>,
  +wr: RaVec<U32>, hp: X64HPick) -> X64HPick:
  X64HPick{+h0, h0_sc, +h1, h1_sc, +h2, h2_sc, _} = hp
  X64HPick{h0, h0_sc, h1, h1_sc, h2, h2_sc, Bool.pick(List<&2, X64Ha>, U32.is_ne(h2, 0),
    x_hoist_pick_ext(vd, U32.to_nat(arity), 0, min_u, used, bad, sca, wr, h0, h1, h2, 5n, Nil{}), Nil{})}
def x_hoist_org_set(+vd: Nat, +arity: U32, +d: U32, +so: U32, +org: RaVec<U32>) -> RaVec<U32>:
  nv = x_hoist_join(x_gu(vd, d, org), so)
  Bool.pick(RaVec<U32>, U32.is_lt(d, arity), org, x_su(vd, d, nv, org))
def x_hoist_org_kill(+vd: Nat, +arity: U32, +d: U32, +org: RaVec<U32>) -> RaVec<U32>:
  Bool.pick(RaVec<U32>, U32.is_lt(d, arity), org, x_su(vd, d, 4294967295, org))
def x_hoist_org_wrap(+vd: Nat, +arity: U32, +d: U32, f0: U32, +org: RaVec<U32>) -> RaVec<U32>:
  +fo = x_gu(vd, f0, org)
  ok = Bool.and(U32.is_gt(fo, 65536), U32.is_le(fo, U32.add(65536, arity)))
  Bool.pick(
    RaVec<U32>, ok, x_hoist_org_set(vd, arity, d, U32.sub(fo, 65536), org), x_hoist_org_kill(vd, arity, d, org),
  )
def x_hoist_org_op(+vd: Nat, +arity: U32, op: IrOp, +org: RaVec<U32>) -> RaVec<U32>:
  match op:
    case ICopy{d, s}: x_hoist_org_set(vd, arity, d, x_gu(vd, s, org), org)
    case IArrOp{+dsts, +aop, +args}:
      match dsts args:
        case Con{+da, t} Con{+a, _}:
          is_p = opt_stc_is_pass(aop)
          o1 = Bool.pick(
            RaVec<U32>, is_p,
            x_hoist_org_set(vd, arity, da, x_gu(vd, a, org), org), x_hoist_org_kill(vd, arity, da, org),
          )
          opt_foldl2(~U32, ~Nat, ~U32, ~RaVec<U32>, ~(v0 => ar0 => d_1 => o => x_hoist_org_kill(v0, ar0, d_1, o)), vd,
            arity, t, o1)
        case _ _: opt_foldl2(~U32, ~Nat, ~U32, ~RaVec<U32>,
          ~(v0 => ar0 => d_1 => o => x_hoist_org_kill(v0, ar0, d_1, o)), vd, arity, dsts, org)
    case ITake{Con{+d0, t}, s}:
      +so = x_gu(vd, s, org)
      ok = Bool.and(U32.is_gt(so, 0), U32.is_le(so, arity))
      o1 = Bool.pick(
        RaVec<U32>, ok, x_hoist_org_set(vd, arity, d0, U32.or(so, 65536), org), x_hoist_org_kill(vd, arity, d0, org),
      )
      opt_foldl2(~U32, ~Nat, ~U32, ~RaVec<U32>, ~(v0 => ar0 => d_1 => o => x_hoist_org_kill(v0, ar0, d_1, o)), vd,
        arity, t, o1)
    case ITake{Nil{}, _}: org
    case ICtor{+d, _, Con{f0, _}}: x_hoist_org_wrap(vd, arity, d, f0, org)
    case IReuse{+d, _, _, Con{f0, _}}: x_hoist_org_wrap(vd, arity, d, f0, org)
    case _:
      +d1 = opt_op_dst1(op)
      Bool.pick(RaVec<U32>, U32.is_zero(d1), org, x_hoist_org_kill(vd, arity, U32.sub(d1, 1), org))
def x_hoist_org_blks(+vd: Nat, +arity: U32, blks: List<&2, IrBlock>, org: RaVec<U32>) -> RaVec<U32>:
  match blks:
    case Nil{}: org
    case Con{IrBlock{_, ops1, _}, t}:
      o1 = opt_foldl2(~IrOp, ~Nat, ~U32, ~RaVec<U32>, ~(v => a => op => o => x_hoist_org_op(v, a, op, o)), vd, arity,
        ops1, org)
      x_hoist_org_blks(vd, arity, t, o1)
def x_hoist_org_pass(n: Nat, +vd: Nat, +arity: U32, +blks: List<&2, IrBlock>, org: RaVec<U32>) -> RaVec<U32>:
  match n:
    case 0n: org
    case 1n+p: x_hoist_org_pass(p, vd, arity, blks, x_hoist_org_blks(vd, arity, blks, org))
def x_init_hoist_one(+ctx: X64Ctx, +ha: U32, +dp: U32, mk: U32, st: X64Acc) -> X64Acc:
  X64Acc{acc, +lbl, +cold} = st
  x_if1(List<&2, X64Inst>, X64Acc, U32.is_zero(ha), acc, a => X64Acc{a, lbl, cold}, a => a0 = x_hoist_store(dp, 0,
    em(XAluRR{7, 0, 0}, x_ldv(ctx, 6, U32.sub(U32.and(ha, 65535), 1), a)));
    a1 = x_wh(U32.is_ge(ha, 65536), a0, a_ => em(XLoad{6, 7, 0}, em(XAluRR{0, 7, 0}, em(XShift{8, 0, 3, False{}},
            x_arr_unsh_ptr(ctx, U32.add(lbl, 2), em(XJcc{5, lbl},
                em(XCmpRI{0, 2}, em(XAluRI{5, 0, 127}, em(XShift{9, 0, 56, False{}}, em(XMovRR{0, 6}, a_))))))))));
    a3 = x_hoist_store(mk, 0, em(XAluRI{1, 0, 1}, x_arr_sz_r0(em(XJcc{5, lbl},
          em(XCmpRI{0, 6}, em(XAluRI{5, 0, 127}, em(XShift{9, 0, 56, False{}}, em(XMovRR{0, 6}, a1))))))));
    a7 = em(XLabel{lbl}, x_hoist_store(dp, 7,
        em(XAluRR{0, 7, 0}, em(XShift{8, 0, 3, False{}}, x_arr_unsh_ptr(ctx, U32.add(lbl, 1), a3)))));
    X64Acc{a7, U32.add(lbl, 3), cold})
def x_sw_pure_ops(ops: List<&2, IrOp>) -> Bool:
  match ops:
    case Nil{}: True{}
    case Con{IConst{_, _}, t}: x_sw_pure_ops(t)
    case Con{ICmp{_, _, _, _}, t}: x_sw_pure_ops(t)
    case Con{ITag{_, _}, t}: x_sw_pure_ops(t)
    case Con{ICopy{_, _}, t}: x_sw_pure_ops(t)
    case _: False{}
def x_sw_is_dead_z(mb: Maybe<&2, IrBlock>, +p: U32, +nzb: U32, +fid: U32) -> Bool:
  match mb:
    case Some{IrBlock{_, _, TFail{_}}}: True{}
    case Some{IrBlock{_, ops, TBr{c, _, _}}}: Bool.or(U32.is_eq(fid, nzb),
      Bool.and(U32.is_eq(c, p), x_sw_pure_ops(ops)))
    case _: U32.is_eq(fid, nzb)
def x_sw_chk_z(d2: Nat, mb: Maybe<&2, IrBlock>, +ar: U32, +p: U32, +nzb: U32, +rp0: U32, +bm: RaVec<Maybe<&2,
  IrBlock>>) -> U32:
  match d2 mb:
    case 1n+q Some{IrBlock{_, Nil{}, TRet{+rv}}}: Bool.pick(U32, U32.is_lt(rv, ar), U32.add(rv, 1), 0)
    case 1n+q Some{IrBlock{_, ops, TBr{_, +tb, +fb}}}:
      +rp1 = Bool.pick(U32, x_sw_pure_ops(ops),
        opt_esc_ret_param(ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, tb, bm), ar), 0)
      +fb_b = ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, fb, bm)
      Bool.pick(U32, Bool.and(U32.is_ne(rp1, 0),
        Bool.or(U32.is_eq(opt_esc_ret_param(fb_b, ar), rp1), U32.is_ne(x_sw_chk_z(q, fb_b, ar, p, nzb, rp1, bm), 0))),
          rp1, 0)
    case 0n Some{IrBlock{_, ops, TBr{_, +tb, +fb}}}:
      Bool.to_u32(Bool.and(x_sw_pure_ops(ops),
        Bool.and(U32.is_eq(opt_esc_ret_param(ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, tb, bm), ar), rp0),
        x_sw_is_dead_z(ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, fb, bm), p, nzb, fb))))
    case _ _: 0
def x_sw_find(+ar: U32, blks: List<&2, IrBlock>) -> U32:
  match blks:
    case Con{IrBlock{0, +ops0, TBr{+c0, +tb, +fb}}, rest}:
      +zp = opt_esc_b0_pn(c0, ar, ops0, UM0{})
      +p = Bool.pick(U32, U32.is_lt(c0, ar), c0, U32.sub(zp, 1))
      +eb = Bool.pick(U32, U32.is_lt(c0, ar), fb, tb)
      +nzb = Bool.pick(U32, U32.is_lt(c0, ar), tb, fb)
      +ok = Bool.and(U32.is_le(ar, 5),
        Bool.and(Bool.or(U32.is_lt(c0, ar), U32.is_ne(zp, 0)), Bool.and(U32.is_lt(eb, 1024), x_sw_pure_ops(ops0))))
      +bm = opt_index_blks(rest, RVEmpty{})
      +rp1 = Bool.pick(U32, ok, x_sw_chk_z(1n, ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, eb, bm), ar, p, nzb, 0, bm),
        0)
      Bool.pick(U32, U32.is_ne(rp1, 0), U32.or(U32.shln(rp1, 4n), U32.add(p, 1)), 0)
    case _: 0
def x_sw_is_pak_ret(mb: Maybe<&2, IrBlock>, +p: U32) -> Bool:
  match mb:
    case Some{IrBlock{_, Con{ITake{Con{+d0, Nil{}}, +s}, Nil{}}, TRet{+rv}}}: Bool.and(U32.is_eq(s, p),
      U32.is_eq(rv, d0))
    case Some{IrBlock{_, Con{ITake{Con{+d0, Nil{}}, +s}, Con{IKeep{+d1, +s1}, Nil{}}}, TRet{+rv}}}:
      Bool.and(U32.is_eq(s, p), Bool.and(U32.is_eq(s1, d0), U32.is_eq(rv, d1)))
    case Some{IrBlock{_, Con{ITake{Con{+d0, Nil{}}, +s}, Con{ICopy{+d1, +s1}, Nil{}}}, TRet{+rv}}}:
      Bool.and(U32.is_eq(s, p), Bool.and(U32.is_eq(s1, d0), U32.is_eq(rv, d1)))
    case _: False{}
def x_sw_tag_p(+ar: U32, +tr: U32, ops: List<&2, IrOp>) -> U32:
  match ops:
    case Nil{}: 0
    case Con{ITag{d, +p}, t}: Bool.pick(U32, Bool.and(U32.is_eq(d, tr), U32.is_lt(p, ar)), U32.add(p, 1),
      x_sw_tag_p(ar, tr, t))
    case Con{_, t}: x_sw_tag_p(ar, tr, t)
def x_sw_arms_pak(+p: U32, +bm: RaVec<Maybe<&2, IrBlock>>, arms: List<&2, IrSwitchArm>) -> U32:
  match arms:
    case Nil{}: 0
    case Con{IrArm{+cid, +tgt}, t}:
      +ok = Bool.and(U32.is_ge(cid, 39), Bool.and(U32.is_lt(cid, 65536),
        Bool.and(U32.is_lt(tgt, 1024), x_sw_is_pak_ret(ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, tgt, bm), p))))
      Bool.pick(U32, ok, cid, x_sw_arms_pak(p, bm, t))
def x_sw_br_pak(+ar: U32, +c0: U32, +tb: U32, +fb: U32, +bm: RaVec<Maybe<&2, IrBlock>>, ops: List<&2, IrOp>,
  +cm: U32Map, +tm: U32Map) -> U32:
  match ops:
    case Nil{}: 0
    case Con{IConst{d, v}, t}: x_sw_br_pak(ar, c0, tb, fb, bm, t, um_set(cm, d, U32.add(v, 1)), tm)
    case Con{ITag{d, +p}, t}:
      x_sw_br_pak(ar, c0, tb, fb, bm, t, cm, Bool.pick(U32Map, U32.is_lt(p, ar), um_set(tm, d, U32.add(p, 1)), tm))
    case Con{ICmp{d, +cop, +l, +r}, t}:
      +p1 = um_get(tm, l)
      +k1 = um_get(cm, r)
      +cid = U32.sub(k1, 1)
      +tgt = Bool.pick(U32, U32.is_zero(cop), tb, fb)
      +ok = Bool.and(U32.is_eq(d, c0), Bool.and(U32.is_le(cop, 1), Bool.and(U32.is_ne(p1, 0), Bool.and(U32.is_ne(k1, 0),
              Bool.and(U32.is_ge(cid, 39), Bool.and(U32.is_lt(cid, 65536), Bool.and(U32.is_lt(tgt, 1024),
                x_sw_is_pak_ret(ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, tgt, bm), U32.sub(p1, 1)))))))))
      Bool.pick(U32, ok, U32.or(16777216, U32.or(U32.shln(cid, 4n), p1)), x_sw_br_pak(ar, c0, tb, fb, bm, t, cm, tm))
    case Con{_, t}: x_sw_br_pak(ar, c0, tb, fb, bm, t, cm, tm)
def x_sw_find_pak(+ar: U32, blks: List<&2, IrBlock>) -> U32:
  match blks:
    case Con{IrBlock{0, +ops0, TSwitch{s, arms, _}}, rest}:
      +p1 = Bool.pick(U32, Bool.and(U32.is_le(ar, 5), x_sw_pure_ops(ops0)), x_sw_tag_p(ar, s, ops0), 0)
      +cid = Bool.pick(U32, U32.is_ne(p1, 0), x_sw_arms_pak(U32.sub(p1, 1), opt_index_blks(rest, RVEmpty{}), arms), 0)
      Bool.pick(U32, U32.is_ne(cid, 0), U32.or(16777216, U32.or(U32.shln(cid, 4n), p1)), 0)
    case Con{IrBlock{0, +ops0, TBr{c0, tb, fb}}, rest}:
      Bool.pick(U32, Bool.and(U32.is_le(ar, 5), x_sw_pure_ops(ops0)),
        x_sw_br_pak(ar, c0, tb, fb, opt_index_blks(rest, RVEmpty{}), ops0, UM0{}, UM0{}), 0)
    case _: 0
type X64SwLeaf is Data:
  SwLeafNo{}
  SwLeaf{p: U32, cid: U32, ops: List<&2, IrOp>, rv: U32}
def x_sw_leaf_is_sc(+vd: Nat, +is_sc: RaVec<U32>, v: U32) -> Bool:
  +s = x_gu(vd, v, is_sc)
  Bool.and(U32.is_ge(s, 1), U32.is_le(s, 2))
def x_sw_leaf_reg(+ar: U32, +dm: U32Map, +v: U32) -> Bool: Bool.or(U32.is_lt(v, ar), U32.is_eq(um_get(dm, v), 1))
def x_sw_leaf_val(+ar: U32, +dm: U32Map, +v: U32) -> Bool: Bool.or(U32.is_lt(v, ar), U32.is_ne(um_get(dm, v), 0))
def x_swlc(+vd: Nat, +ar: U32, +p: U32, +cid: U32, +is_sc: RaVec<U32>, ops: List<&2, IrOp>, +rv: U32,
  +dm: U32Map, +cm: U32Map, +nd: U32, +nops: U32) -> Bool:
  match ops:
    case Nil{}: Bool.and(U32.is_le(nops, 12), Bool.and(U32.is_le(nd, U32.sub(8, ar)), x_sw_leaf_val(ar, dm, rv)))
    case Con{ITake{Con{+d0, Nil{}}, +s}, t}:
      Bool.and(U32.is_eq(s, p),
        Bool.and(U32.is_ge(cid, 39), Bool.and(U32.is_ge(d0, ar), Bool.and(U32.is_zero(um_get(dm, d0)),
        x_swlc(vd, ar, p, cid, is_sc, t, rv, um_set(dm, d0, 1), cm, U32.add(nd, 1), U32.add(nops, 1))))))
    case Con{IConst{+d, +v}, t}:
      Bool.and(U32.is_lt(v, 2147483647), Bool.and(U32.is_ge(d, ar), Bool.and(U32.is_zero(um_get(dm, d)),
        x_swlc(vd, ar, p, cid, is_sc, t, rv, um_set(dm, d, 2), um_set(cm, d, U32.add(v, 1)), nd, U32.add(nops, 1)))))
    case Con{ICopy{+d, +s}, t}:
      Bool.and(U32.is_ge(d, ar), Bool.and(U32.is_zero(um_get(dm, d)), Bool.and(x_sw_leaf_val(ar, dm, s),
        x_swlc(vd, ar, p, cid, is_sc, t, rv, um_set(dm, d, Bool.pick(U32, x_sw_leaf_reg(ar, dm, s), 1, 2)),
        cm, nd, U32.add(nops, 1)))))
    case Con{IKeep{+d, +s}, t}:
      Bool.and(U32.is_ge(d, ar),
        Bool.and(U32.is_zero(um_get(dm, d)), Bool.and(x_sw_leaf_val(ar, dm, s), Bool.and(x_sw_leaf_is_sc(vd, is_sc, s),
        x_swlc(vd, ar, p, cid, is_sc, t, rv, um_set(dm, d, Bool.pick(U32, x_sw_leaf_reg(ar, dm, s), 1, 2)),
        cm, nd, U32.add(nops, 1))))))
    case Con{ISink{+s}, t}:
      Bool.and(x_sw_leaf_is_sc(vd, is_sc, s), x_swlc(vd, ar, p, cid, is_sc, t, rv, dm, cm, nd, U32.add(nops, 1)))
    case Con{IUn{+d, +uop, +s}, t}:
      Bool.and(U32.is_le(uop, 1),
        Bool.and(U32.is_ge(d, ar), Bool.and(U32.is_zero(um_get(dm, d)), Bool.and(x_sw_leaf_reg(ar, dm, s),
        x_swlc(vd, ar, p, cid, is_sc, t, rv, um_set(dm, d, 1), cm, U32.add(nd, 1), U32.add(nops, 1))))))
    case Con{IBin{+d, +bop, +l, +r}, t}:
      +is_sh = Bool.or(U32.is_eq(bop, 8), U32.is_eq(bop, 9))
      +op_ok = Bool.or(U32.is_le(bop, 2), Bool.or(Bool.and(U32.is_ge(bop, 5), U32.is_le(bop, 9)), U32.is_eq(bop, 15)))
      +rc = um_get(cm, r)
      +r_ok = Bool.pick(Bool, is_sh, Bool.and(U32.is_ne(rc, 0), U32.is_lt(U32.sub(rc, 1), 64)),
        x_sw_leaf_val(ar, dm, r))
      Bool.and(op_ok, Bool.and(U32.is_ge(d, ar), Bool.and(U32.is_zero(um_get(dm, d)), Bool.and(x_sw_leaf_reg(ar, dm, l),
              Bool.and(r_ok,
                x_swlc(vd, ar, p, cid, is_sc, t, rv, um_set(dm, d, 1), cm, U32.add(nd, 1), U32.add(nops, 1)))))))
    case _: False{}
def x_sw_try_blk(+vd: Nat, +ar: U32, +p: U32, +cid: U32, +is_sc: RaVec<U32>, mb: Maybe<&2, IrBlock>) -> X64SwLeaf:
  match mb:
    case Some{IrBlock{_, +lops, TRet{+rv}}}:
      Bool.pick(X64SwLeaf, x_swlc(vd, ar, p, cid, is_sc, lops, rv, UM0{}, UM0{}, 0, 0),
        SwLeaf{p, cid, lops, rv}, SwLeafNo{})
    case _: SwLeafNo{}
def x_sw_arms_leaf(+vd: Nat, +ar: U32, +p: U32, +is_sc: RaVec<U32>, +bm: RaVec<Maybe<&2, IrBlock>>, arms: List<&2,
  IrSwitchArm>, cur: X64SwLeaf) -> X64SwLeaf:
  match arms cur:
    case _ SwLeaf{p1, c1, o1, rv1}: SwLeaf{p1, c1, o1, rv1}
    case Nil{} SwLeafNo{}: SwLeafNo{}
    case Con{IrArm{+cid, +tgt}, t} SwLeafNo{}:
      x_sw_arms_leaf(vd, ar, p, is_sc, bm, t,
        Bool.pick(X64SwLeaf, Bool.and(U32.is_lt(cid, 65536), U32.is_lt(tgt, 1024)),
        x_sw_try_blk(vd, ar, p, cid, is_sc, ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, tgt, bm)), SwLeafNo{}))
def x_sw_br_leaf(+vd: Nat, +ar: U32, +c0: U32, +tb: U32, +fb: U32, +is_sc: RaVec<U32>, +bm: RaVec<Maybe<&2, IrBlock>>,
  ops: List<&2, IrOp>, +cm: U32Map, +tm: U32Map) -> X64SwLeaf:
  match ops:
    case Nil{}: SwLeafNo{}
    case Con{IConst{d, v}, t}: x_sw_br_leaf(vd, ar, c0, tb, fb, is_sc, bm, t, um_set(cm, d, U32.add(v, 1)), tm)
    case Con{ITag{d, +p}, t}:
      x_sw_br_leaf(vd, ar, c0, tb, fb, is_sc, bm, t, cm,
        Bool.pick(U32Map, U32.is_lt(p, ar), um_set(tm, d, U32.add(p, 1)), tm))
    case Con{ICmp{d, +cop, +l, +r}, t}:
      +p1 = um_get(tm, l)
      +k1 = um_get(cm, r)
      +cid = U32.sub(k1, 1)
      +tgt = Bool.pick(U32, U32.is_zero(cop), tb, fb)
      +ok = Bool.and(U32.is_eq(d, c0),
        Bool.and(U32.is_le(cop, 1),
          Bool.and(U32.is_ne(p1, 0),
            Bool.and(U32.is_ne(k1, 0), Bool.and(U32.is_lt(cid, 65536), U32.is_lt(tgt, 1024))))))
      Bool.pick(X64SwLeaf, ok,
        x_sw_try_blk(vd, ar, U32.sub(p1, 1), cid, is_sc, ra_vec_get(Maybe<&2, IrBlock>, 5n, None{}, tgt, bm)),
        x_sw_br_leaf(vd, ar, c0, tb, fb, is_sc, bm, t, cm, tm))
    case Con{_, t}: x_sw_br_leaf(vd, ar, c0, tb, fb, is_sc, bm, t, cm, tm)
def x_sw_find_leaf(+vd: Nat, +ar: U32, +is_sc: RaVec<U32>, blks: List<&2, IrBlock>) -> X64SwLeaf:
  match blks:
    case Con{IrBlock{0, +ops0, TSwitch{s, arms, _}}, rest}:
      +p1 = Bool.pick(U32, Bool.and(U32.is_le(ar, 5), x_sw_pure_ops(ops0)), x_sw_tag_p(ar, s, ops0), 0)
      Bool.pick(X64SwLeaf, U32.is_ne(p1, 0),
        x_sw_arms_leaf(vd, ar, U32.sub(p1, 1), is_sc, opt_index_blks(rest, RVEmpty{}), arms, SwLeafNo{}), SwLeafNo{})
    case Con{IrBlock{0, +ops0, TBr{c0, tb, fb}}, rest}:
      Bool.pick(X64SwLeaf, Bool.and(U32.is_le(ar, 5), x_sw_pure_ops(ops0)),
        x_sw_br_leaf(vd, ar, c0, tb, fb, is_sc, opt_index_blks(rest, RVEmpty{}), ops0, UM0{}, UM0{}), SwLeafNo{})
    case _: SwLeafNo{}
def x_sw_init_v2r(n: Nat, +i: U32, m: U32Map) -> U32Map:
  match n:
    case 0n: m
    case 1n+p: x_sw_init_v2r(p, U32.add(i, 1), um_set(m, i, U32.add(x_areg(i), 1)))
def x_sw_emit_ops(+preg: U32, ops: List<&2, IrOp>, +rv: U32, +v2r: U32Map, +cm: U32Map, free: List<&2, U32>,
  acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match ops free:
    case Nil{} _:
      +rc = um_get(cm, rv)
      em(XLabel{2147614719}, em(XRet{},
        x_ifi(U32.is_ne(rc, 0), acc, a => em(XMovRI32{0, U32.sub(rc, 1)}, a),
          a => em(XMovRR{0, U32.sub(um_get(v2r, rv), 1)}, a))))
    case Con{IConst{d, v}, t} fs: x_sw_emit_ops(preg, t, rv, v2r, um_set(cm, d, U32.add(v, 1)), fs, acc)
    case Con{ICopy{+d, +s}, t} fs:
      x_sw_emit_ops(preg, t, rv, um_set(v2r, d, um_get(v2r, s)), um_set(cm, d, um_get(cm, s)), fs, acc)
    case Con{IKeep{+d, +s}, t} fs:
      x_sw_emit_ops(preg, t, rv, um_set(v2r, d, um_get(v2r, s)), um_set(cm, d, um_get(cm, s)), fs, acc)
    case Con{ISink{_}, t} fs: x_sw_emit_ops(preg, t, rv, v2r, cm, fs, acc)
    case Con{ITake{Con{d0, Nil{}}, _}, t} Con{+rd, ft}:
      x_sw_emit_ops(preg, t, rv, um_set(v2r, d0, U32.add(rd, 1)), cm, ft, x_m40(rd, em(XMovRR{rd, preg}, acc)))
    case Con{IUn{d, +uop, s}, t} Con{+rd, ft}:
      +rl = U32.sub(um_get(v2r, s), 1)
      a1 = x_ifi(U32.is_zero(uop), acc, a => x_mask32(rd, em(XAluRR{1, rd, rl}, em(XMovRI32{rd, 0}, a))),
        a => x_mask32(rd, em(XAluRI{7, rd, 4294967295}, em(XMovRR{rd, rl}, a))))
      x_sw_emit_ops(preg, t, rv, um_set(v2r, d, U32.add(rd, 1)), cm, ft, a1)
    case Con{IBin{d, bop, l, +r}, t} Con{+rd, ft}:
      x_sw_emit_ops(preg, t, rv, um_set(v2r, d, U32.add(rd, 1)), cm, ft,
        (+bop_1 = bop; +rd_1 = rd; +rl_1 = U32.sub(um_get(v2r, l), 1); +rr = U32.sub(um_get(v2r, r),
          1); +rc_1 = um_get(cm,
          r); a0 = x_eif(U32.is_ne(rd_1, rl_1), XMovRR{rd_1, rl_1}, acc); x_ifi(U32.is_ne(rc_1, 0), a0,
            a_1 => (+c = U32.sub(rc_1, 1); x_ifi(U32.is_eq(bop_1, 2), a_1,
              a1_1 => em(XMul{rd_1, 0}, em(XMovRI32{0, c}, a1_1)),
              a1_1 => x_ifi(Bool.or(U32.is_eq(bop_1, 8), U32.is_eq(bop_1, 9)), a1_1,
                a2 => x_m32(U32.is_eq(bop_1, 8), rd_1, em(XShift{bop_1, rd_1, c, False{}}, a2)),
                  a2 => x_m32(U32.is_le(bop_1, 1), rd_1,
                    em(XAluRI{Bool.pick(U32, U32.is_eq(bop_1, 15), 1, bop_1), rd_1, c}, a2))))),
                      a_1 => x_ifi(U32.is_eq(bop_1, 2), a_1, a1_1 => em(XMul{rd_1, rr}, a1_1),
                        a1_1 => x_m32(U32.is_le(bop_1, 1), rd_1,
                          em(XAluRR{Bool.pick(U32, U32.is_eq(bop_1, 15), 1, bop_1), rd_1, rr}, a1_1))))))
    case _ _: acc
def x_sw_emit_leaf(+ar: U32, lf: X64SwLeaf, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match lf:
    case SwLeafNo{}: acc
    case SwLeaf{+p, +cid, ops, rv}:
      +preg = x_areg(p)
      a1 = em(XJcc{5, 2147614719},
        em(XCmpRI{0, U32.or(65536, cid)}, em(XShift{9, 0, 40, False{}}, em(XMovRR{0, preg}, acc))))
      x_sw_emit_ops(preg, ops, rv, x_sw_init_v2r(U32.to_nat(ar), 0, UM0{}), UM0{},
        b5k_list_app(U32, [10, 11, 7], low_drop(U32, U32.to_nat(ar), [6, 2, 1, 8, 9])), a1)
def x_sw_pre(+ar: U32, +sw: U32, lf: X64SwLeaf, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match sw:
    case 0: x_sw_emit_leaf(ar, lf, acc)
    case +code:
      +preg = x_areg(U32.sub(U32.and(code, 15), 1))
      x_ifi(U32.is_ne(U32.and(code, 16777216), 0), acc, a => a1 = em(XJcc{5, 2147614719},
        em(XCmpRI{0, U32.or(65536, U32.and(U32.shrn(code, 4n), 65535))},
          em(XShift{9, 0, 40, False{}}, em(XMovRR{0, preg}, a))));
        em(XLabel{2147614719}, em(XRet{}, x_m40(0, em(XMovRR{0, preg}, a1)))), a => em(XLabel{2147614719},
          em(XRet{}, em(XMovRR{0, x_areg(U32.sub(U32.shrn(code, 4n), 1))},
            em(XJcc{5, 2147614719}, em(XTestRR{preg, preg}, a))))))
def x_bor_sh_chk(n: Nat, +idx: U32, +bpm: U32, +l_bor: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match n:
    case 0n: acc
    case 1n+p:
      +r = x_areg(idx)
      x_bor_sh_chk(p, U32.add(idx, 1), bpm, l_bor, x_wh(U32.is_ne(U32.and(bpm, U32.shln(1, U32.to_nat(idx))), 0), acc,
        a => em(XJcc{8, l_bor}, em(XTestRR{r, r}, a))))
def x_o2_prologue_pre(is_leaf: Bool, +sw: U32, lf: X64SwLeaf, +bpre: U32, +ar: U32, ce: List<&2, U32>, frame: U32,
  sd: U32, has_mr: Bool, has_md: Bool, mr: U32, md: U32) -> List<&2, X64Inst>:
  match is_leaf:
    case True{}: x_push_pop_list(True{}, ce, Nil{})
    case False{}:
      a_pre = x_bor_sh_chk(U32.to_nat(ar), 0, bpre, 2147614718, x_sw_pre(ar, sw, lf, Nil{}))
      a0 = x_push_pop_list(True{}, ce, em(XMovRR{5, 4}, em(XPush{5}, a_pre)))
      x_init_mem(has_mr, has_md, mr, md, em(XStore{5, sd, 7}, em(XSubRsp{frame}, a0)))
def x_rm_cs_mask(+vd: Nat, n: Nat, +idx: U32, +rm: RaVec<U32>, +acc: U32) -> U32:
  match n:
    case 0n: acc
    case 1n+p:
      +r = x_gu(vd, idx, rm)
      x_rm_cs_mask(vd, p, U32.add(idx, 1), rm, U32.or(acc,
        U32.or(Bool.pick(U32, x_xmm(r), 4, 0), U32.or(Bool.pick(U32, Bool.or(U32.is_eq(r, 8), U32.is_eq(r, 9)), 1, 0),
        Bool.pick(U32, Bool.or(U32.is_eq(r, 10), U32.is_eq(r, 11)), 2, 0)))))
def x_count_rets(blks: List<&2, IrBlock>, +acc: U32) -> U32:
  match blks:
    case Nil{}: acc
    case Con{IrBlock{_, _, TRet{_}}, t}: x_count_rets(t, U32.add(acc, 1))
    case Con{_, t}: x_count_rets(t, acc)
def x_pick_hreg(+want: Bool, allow_cs: Bool, +ce: List<&2, U32>, +cs: List<&2, U32>) -> U32:
  +r = Bool.pick(U32, want, x_pick_free_callee(ce), 0)
  Bool.pick(U32, U32.is_ne(r, 0), r,
    Bool.pick(U32, Bool.and(want, allow_cs), Bool.pick(U32, x_in(10, cs), Bool.pick(U32, x_in(11, cs), 0, 11), 10), 0))
def x_blks_tail_scr(+ctx: X64Ctx, blks: List<&2, IrBlock>) -> Bool:
  match blks:
    case Nil{}: False{}
    case Con{IrBlock{_, _, TTailCall{_, +args}}, t}:
      +s1 = x_tail_src_locs(False{}, ctx, Nil{}, args, 0, Nil{})
      Bool.or(ra_is_nonempty(x_tail_src_locs(True{}, ctx, s1, args, 0, Nil{})), x_blks_tail_scr(ctx, t))
    case Con{_, t}: x_blks_tail_scr(ctx, t)
def x_nusw(+vd: Nat, +nu: RaVec<Bool>, +ao: RaVec<U32>, +ha: U32, blks: List<&2, IrBlock>, ops: List<&2, IrOp>) -> Bool:
  match blks ops:
    case Nil{} Nil{}: False{}
    case Con{IrBlock{_, ops1, _}, t} Nil{}: x_nusw(vd, nu, ao, ha, t, ops1)
    case _ Con{IArrOp{Con{_, Con{dv, _}}, 72, Con{a, _}}, ot}:
      Bool.or(Bool.and(U32.is_eq(x_gu(vd, a, ao), ha), x_gb(vd, dv, nu)), x_nusw(vd, nu, ao, ha, blks, ot))
    case _ Con{IArrOp{Con{dv, _}, 78, Con{a, _}}, ot}:
      Bool.or(Bool.and(U32.is_eq(x_gu(vd, a, ao), ha), x_gb(vd, dv, nu)), x_nusw(vd, nu, ao, ha, blks, ot))
    case _ Con{_, ot}: x_nusw(vd, nu, ao, ha, blks, ot)
def x_hlut_add(+dv: U32, +vals: List<&2, U32>, hl: X64HLut) -> X64HLut:
  X64HLut{+r0, +dv0, +vs0, +r1, +dv1, +vs1} = hl
  Bool.pick(X64HLut, U32.is_zero(r0), X64HLut{1, dv, vals, r1, dv1, vs1},
    Bool.pick(X64HLut, Bool.and(U32.is_zero(r1), Bool.not(Bool.and(U32.is_eq(dv, dv0), x_uleq(vals, vs0)))),
      X64HLut{r0, dv0, vs0, 1, dv, vals}, X64HLut{r0, dv0, vs0, r1, dv1, vs1}))
def x_hmag_add(mg: X64Mag, s: X64HMag) -> X64HMag:
  X64Mag{+m, _, _} = mg
  X64HMag{+m0, r0, +m1, r1, t0c, t0t, t0e, t0d, hl} = s
  X64HMag{Bool.pick(U32, U32.is_zero(m0), m, m0), r0,
    Bool.pick(U32, Bool.and(U32.is_ne(m0, 0), Bool.and(U32.is_ne(m0, m), U32.is_zero(m1))), m, m1), r1, t0c, t0t, t0e,
    t0d, hl}
def x_hmag_add_lut(dv: U32, vals: List<&2, U32>, s: X64HMag) -> X64HMag:
  X64HMag{m0, r0, m1, r1, t0c, t0t, t0e, t0d, hl} = s
  X64HMag{m0, r0, m1, r1, t0c, t0t, t0e, t0d, x_hlut_add(dv, vals, hl)}
def x_hmag_walk(+vd: Nat, +c31: RaVec<U32>, blks: List<&2, IrBlock>, ops: List<&2, IrOp>, st: X64HMag) -> X64HMag:
  match blks ops:
    case Nil{} Nil{}: st
    case Con{IrBlock{_, ops1, _}, t} Nil{}: x_hmag_walk(vd, c31, t, ops1, st)
    case _ Con{IBin{_, +bop, _, r}, ot}:
      +rv = x_gu(vd, r, c31)
      +c = U32.sub(rv, 1)
      ok = Bool.and(Bool.or(U32.is_eq(bop, 3), U32.is_eq(bop, 4)),
        Bool.and(x_cv(rv), Bool.and(U32.is_ge(c, 3), Bool.not(x_is_pow2(c)))))
      x_hmag_walk(vd, c31, blks, ot, x_if1(X64HMag, X64HMag, ok, st, s => x_hmag_add(x_magic(c), s), s => s))
    case _ Con{ILut{_, _, dv, vals}, ot}: x_hmag_walk(vd, c31, blks, ot, x_hmag_add_lut(dv, vals, st))
    case _ Con{_, ot}: x_hmag_walk(vd, c31, blks, ot, st)
def x_b0_skip_c(+vd: Nat, +c31: RaVec<U32>, +cm: RaVec<Bool>, ops: List<&2, IrOp>) -> List<&2, IrOp>:
  match ops:
    case Con{IConst{+d, v}, +t}:
      Bool.pick(List<&2, IrOp>, Bool.and(x_cv(x_gu(vd, d, c31)), Bool.not(x_gb(vd, d, cm))),
        x_b0_skip_c(vd, c31, cm, t), Con{IConst{d, v}, t})
    case xs: xs
type X64T0 is Data:
  X64T0{c: U32, tb: U32, eb: U32}
def x_b0_t0_cmp(ok: Bool, +cop: U32, p: U32, +tb: U32, +eb: U32) -> X64T0:
  +is_z = U32.is_zero(cop)
  X64T0{Bool.pick(U32, ok, U32.add(p, 1), 0), Bool.pick(U32, is_z, eb, tb), Bool.pick(U32, is_z, tb, eb)}
def x_b0_t0_ops(+vd: Nat, +arity: U32, +c31: RaVec<U32>, +uc: RaVec<U32>, ops: List<&2, IrOp>, +c: U32, +tb: U32,
  +eb: U32) -> X64T0:
  match ops:
    case Nil{}: X64T0{Bool.pick(U32, U32.is_lt(c, arity), U32.add(c, 1), 0), tb, eb}
    case Con{ICmp{+d, +cop, +p, +k}, Nil{}}:
      x_b0_t0_cmp(Bool.and(Bool.and(U32.is_le(cop, 1), Bool.and(U32.is_eq(d, c), U32.is_eq(x_gu(vd, d, uc), 1))),
        Bool.and(U32.is_lt(p, arity), U32.is_eq(x_gu(vd, k, c31), 1))), cop, p, tb, eb)
    case Con{IConst{+k, 0}, Con{ICmp{+d, +cop, +p, k2}, Nil{}}}:
      x_b0_t0_cmp(Bool.and(Bool.and(U32.is_le(cop, 1), Bool.and(U32.is_eq(k, k2), U32.is_eq(x_gu(vd, k, uc), 1))),
        Bool.and(Bool.and(U32.is_eq(d, c), U32.is_eq(x_gu(vd, d, uc), 1)), U32.is_lt(p, arity))), cop, p, tb, eb)
    case _: X64T0{0, 0, 0}
def x_b0_t0(+vd: Nat, arity: U32, +c31: RaVec<U32>, cm: RaVec<Bool>, uc: RaVec<U32>, blks: List<&2, IrBlock>) -> X64T0:
  match blks:
    case Con{IrBlock{0, ops, TBr{c, tb, eb}}, _}:
      x_b0_t0_ops(vd, arity, c31, uc, x_b0_skip_c(vd, c31, cm, ops), c, tb, eb)
    case _: X64T0{0, 0, 0}
def x_un_t0(-R: Type, t: X64T0, k: U32 -> U32 -> U32 -> R) -> R:
  X64T0{c, tb, eb} = t
  k(c, tb, eb)
type X64BorP is Data:
  X64BorP{bm: RaVec<U32>, own: RaVec<Bool>}
def x_bor_prop_ds(+vd: Nat, +ar: U32, +m: U32, +o: Bool, ds: List<&2, U32>, st: X64BorP) -> X64BorP:
  match ds st:
    case Nil{} _: st
    case Con{+d, t} X64BorP{+bm, +own}:
      x_bor_prop_ds(vd, ar, m, o, t, X64BorP{Bool.pick(RaVec<U32>, U32.is_zero(m), bm,
        x_su(vd, d, U32.or(x_gu(vd, d, bm), m), bm)),
          Bool.pick(RaVec<Bool>, Bool.or(o, U32.is_lt(d, ar)), x_sb(vd, d, own), own)})
def x_bpw(+vd: Nat, +ar: U32, blks: List<&2, IrBlock>, ops: List<&2, IrOp>, st: X64BorP) -> X64BorP:
  match blks ops st:
    case Nil{} Nil{} _: st
    case Con{IrBlock{_, ops1, _}, t} Nil{} _: x_bpw(vd, ar, t, ops1, st)
    case _ Con{ICopy{d, +s}, ot} X64BorP{+bm, +own}:
      x_bpw(vd, ar, blks, ot, x_bor_prop_ds(vd, ar, x_gu(vd, s, bm), x_gb(vd, s, own), Con{d, Nil{}}, X64BorP{bm, own}))
    case _ Con{IKeep{d, +s}, ot} X64BorP{+bm, +own}:
      x_bpw(vd, ar, blks, ot, x_bor_prop_ds(vd, ar, x_gu(vd, s, bm), x_gb(vd, s, own), Con{d, Nil{}}, X64BorP{bm, own}))
    case _ Con{ITake{ds, +s}, ot} X64BorP{+bm, +own}:
      x_bpw(vd, ar, blks, ot, x_bor_prop_ds(vd, ar, x_gu(vd, s, bm), x_gb(vd, s, own), ds, X64BorP{bm, own}))
    case _ Con{IArrOp{ds, _, _}, ot} X64BorP{bm, own}:
      x_bpw(vd, ar, blks, ot, x_bor_prop_ds(vd, ar, 0, True{}, ds, X64BorP{bm, own}))
    case _ Con{op, ot} X64BorP{bm, +own}:
      +d1 = opt_op_dst1(op)
      x_bpw(vd, ar, blks, ot, X64BorP{bm, ra_vec_set_if(Bool, vd, U32.is_ne(d1, 0), U32.sub(d1, 1), True{}, own)})
type X64BorC is Data:
  X64BorC{bad: U32, htk: U32, hr: U32, hk: U32}
def x_bor_mlist(+vd: Nat, +bm: RaVec<U32>, vs: List<&2, U32>) -> U32:
  opt_foldl2(~U32, ~Nat, ~RaVec<U32>, ~U32, ~(v0 => b0 => v => acc => U32.or(x_gu(v0, v, b0), acc)), vd, bm, vs, 0)
def x_bor_sargs(+vd: Nat, +bm: RaVec<U32>, args: List<&2, U32>, +idx: U32) -> U32:
  match args:
    case Nil{}: 0
    case Con{a, t}:
      +bit = U32.shln(1, U32.to_nat(idx))
      +m = x_gu(vd, a, bm)
      U32.or(Bool.pick(U32, U32.is_eq(m, bit), 0, U32.or(bit, m)), x_bor_sargs(vd, bm, t, U32.add(idx, 1)))
def x_bor_mix(+vd: Nat, n: Nat, +idx: U32, +bm: RaVec<U32>, +own: RaVec<Bool>, +bad: U32) -> U32:
  match n:
    case 0n: bad
    case 1n+p:
      +m = x_gu(vd, idx, bm)
      x_bor_mix(vd, p, U32.add(idx, 1), bm, own, U32.or(bad, Bool.pick(U32, Bool.and(U32.is_ne(m, 0),
        Bool.or(x_gb(vd, idx, own), U32.is_ne(U32.and(m, U32.sub(m, 1)), 0))), m, 0)))
def x_bcw(+vd: Nat, +fid: U32, +bm: RaVec<U32>, blks: List<&2, IrBlock>, ops: List<&2, IrOp>, st: X64BorC) -> X64BorC:
  match blks ops st:
    case Nil{} Nil{} _: st
    case Con{IrBlock{_, ops1, TTailCall{tfid, +args}}, t} Nil{} X64BorC{bad, htk, hr, hk}:
      x_bcw(vd, fid, bm, t, ops1, X64BorC{U32.or(bad,
        Bool.pick(U32, U32.is_eq(tfid, fid), x_bor_sargs(vd, bm, args, 0), x_bor_mlist(vd, bm, args))), htk, hr, hk})
    case Con{IrBlock{_, ops1, _}, t} Nil{} _: x_bcw(vd, fid, bm, t, ops1, st)
    case _ Con{ITake{ds, s}, ot} X64BorC{bad, htk, hr, hk}:
      +n = b5k_u32_list_len(ds)
      +m = x_gu(vd, s, bm)
      x_bcw(vd, fid, bm, blks, ot, X64BorC{U32.or(bad, Bool.pick(U32, U32.is_gt(n, 8), m, 0)),
        U32.or(htk, Bool.pick(U32, Bool.and(U32.is_gt(n, 0), U32.is_le(n, 8)), m, 0)), hr, hk})
    case _ Con{IKeep{_, s}, ot} X64BorC{bad, htk, hr, hk}:
      x_bcw(vd, fid, bm, blks, ot, X64BorC{bad, htk, hr, U32.or(hk, x_gu(vd, s, bm))})
    case _ Con{ICallDirect{_, cfid, +args}, ot} X64BorC{bad, htk, hr, hk}:
      x_bcw(vd, fid, bm, blks, ot, X64BorC{U32.or(bad,
        Bool.pick(U32, U32.is_eq(cfid, fid), x_bor_sargs(vd, bm, args, 0), x_bor_mlist(vd, bm, args))), htk, hr, hk})
    case _ Con{IReuse{_, sl, _, fs}, ot} X64BorC{bad, htk, hr, hk}:
      x_bcw(vd, fid, bm, blks, ot, X64BorC{U32.or(bad, x_bor_mlist(vd, bm, fs)), htk, U32.or(hr, x_gu(vd, sl, bm)), hk})
    case _ Con{ICopy{_, _}, ot} _: x_bcw(vd, fid, bm, blks, ot, st)
    case _ Con{IBin{_, _, _, _}, ot} _: x_bcw(vd, fid, bm, blks, ot, st)
    case _ Con{IUn{_, _, _}, ot} _: x_bcw(vd, fid, bm, blks, ot, st)
    case _ Con{ICmp{_, _, _, _}, ot} _: x_bcw(vd, fid, bm, blks, ot, st)
    case _ Con{ITag{_, _}, ot} _: x_bcw(vd, fid, bm, blks, ot, st)
    case _ Con{ISink{_}, ot} _: x_bcw(vd, fid, bm, blks, ot, st)
    case _ Con{ILut{_, _, _, _}, ot} _: x_bcw(vd, fid, bm, blks, ot, st)
    case _ Con{op, ot} X64BorC{bad, htk, hr, hk}:
      x_bcw(vd, fid, bm, blks, ot, X64BorC{U32.or(bad, x_bor_mlist(vd, bm, opt_op_uses_list(op))), htk, hr, hk})
def x_scan_bor_fin2(bm: RaVec<U32>, bc: X64BorC) -> X64Bor:
  X64BorC{bad, htk, hr, +hk} = bc
  +bpm0 = U32.and(htk, U32.xor(U32.or(bad, U32.and(hr, U32.xor(hk, 4294967295))), 4294967295))
  X64Bor{U32.or(bpm0, Bool.pick(U32, Bool.and(U32.is_ne(bpm0, 0), U32.is_zero(U32.and(bpm0, hk))), 65536, 0)), bm}
def x_scan_bor_fin1(+vd: Nat, nregs: U32, fid: U32, blks: List<&2, IrBlock>, bp: X64BorP) -> X64Bor:
  X64BorP{+bm, own} = bp
  x_scan_bor_fin2(bm,
    x_bcw(vd, fid, bm, blks, Nil{}, X64BorC{x_bor_mix(vd, U32.to_nat(nregs), 0, bm, own, 0), 0, 0, 0}))
def x_push_mem_extra(n: Nat, +base: U32, +idx: U32, +off_base: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match n:
    case 0n: acc
    case 1n+p:
      x_push_mem_extra(p, base, U32.sub(idx, 1), off_base,
        em(XPush{0}, em(XLoad{0, base, U32.add(off_base, U32.mul(idx, 8))}, acc)))
def x_bor_wrap_go(+wctx: X64Ctx, is_sv: Bool, n: Nat, +idx: U32, +bpm: U32, st: X64Acc) -> X64Acc:
  match is_sv n st:
    case True{} 0n _: st
    case False{} 0n X64Acc{a2, lbl, cold}:
      X64Acc{em(XRet{}, em(XPop{5}, em(XMovRR{4, 5}, em(XLoad{0, 5, U32.sub(0, 16)}, a2)))), lbl, cold}
    case True{} 1n+p X64Acc{+acc, lbl, cold}:
      a1 = x_wh(U32.is_ne(U32.and(bpm, U32.shln(1, U32.to_nat(idx))), 0), acc,
        a => +off = U32.sub(0, U32.add(24, U32.mul(idx, 8)));
        x_ifi(U32.is_lt(idx, 5), a, a_ => em(XStore{5, off, x_areg(idx)}, a_),
        a_ => em(XStore{5, off, 0}, em(XLoad{0, 5, U32.add(16, U32.mul(U32.sub(idx, 5), 8))}, a_))))
      x_bor_wrap_go(wctx, True{}, p, U32.add(idx, 1), bpm, X64Acc{a1, lbl, cold})
    case False{} 1n+p X64Acc{+acc, +lbl, +cold}:
      x_bor_wrap_go(wctx, False{}, p, U32.add(idx, 1), bpm,
        Bool.pick(X64Acc, U32.is_ne(U32.and(bpm, U32.shln(1, U32.to_nat(idx))), 0),
        X64Acc{x_rc_shared(False{}, wctx, 6, lbl, U32.add(lbl, 1),
        em(XLoad{6, 5, U32.sub(0, U32.add(24, U32.mul(idx, 8)))}, acc)), U32.add(lbl, 2),
          em(XJmp{lbl}, em(XCallSym{"p111_rt_sink"},
        em(XLoad{7, 5, U32.sub(0, 8)}, em(XLabel{U32.add(lbl, 1)}, cold))))}, X64Acc{acc, lbl, cold}))
def x_bor_wrap_body(+name: String, +ar: U32, +bpm: U32, +lbl0: U32, pre: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +wctx : X64Ctx = X64Ctx{True{}, RVEmpty{}, 0n, 16, U32.sub(0, 8), 0, 0, 96, Nil{}, 0, x_empty_meta()}
  a0 = em(XStore{5, U32.sub(0, 8), 7}, em(XSubRsp{96}, em(XMovRR{5, 4}, em(XPush{5}, pre))))
  +sym = String.append("$bor.", name)
  a_c = x_ifi(U32.is_gt(ar, 5), x_acc_insts(x_bor_wrap_go(wctx, True{}, U32.to_nat(ar), 0, bpm,
    X64Acc{a0, lbl0, Nil{}})), a => +ex = U32.sub(ar, 5);
    +odd = U32.is_eq(U32.and(ex, 1), 1);
    em(XAddRsp{U32.mul(U32.add(ex, Bool.to_u32(odd)), 8)}, em(XCallSym{sym},
        x_push_mem_extra(U32.to_nat(ex), 5, U32.sub(ex, 1), 16, x_eif(odd, XSubRsp{8}, a)))), a => em(XCallSym{sym}, a))
  x_acc_insts(x_bor_wrap_go(wctx, False{}, U32.to_nat(ar), 0, bpm,
    X64Acc{em(XStore{5, U32.sub(0, 16), 0}, a_c), lbl0, Nil{}}))
def x_init_hoist_list(+ctx: X64Ctx, hs: List<&2, X64Ha>, st: X64Acc) -> X64Acc:
  match hs:
    case Nil{}: st
    case Con{X64Ha{ha, dp, mk, _}, t}: x_init_hoist_list(ctx, t, x_init_hoist_one(ctx, ha, dp, mk, st))
def x_ver_chk_dp(h: X64Ha, +l_slow: U32, +acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  X64Ha{ha, +dp, _, _} = h
  Bool.pick(List<&2, X64Inst>, U32.is_zero(ha), acc, em(XJcc{4, l_slow},
    Bool.pick(List<&2, X64Inst>, U32.is_lt(dp, 16), em(XTestRR{dp, dp}, acc),
      em(XTestRR{0, 0}, em(XLoad{0, 5, dp}, acc)))))
def x_shift_term(+off: U32, term: IrTerm) -> IrTerm:
  match term:
    case TJmp{tgt}: TJmp{U32.add(tgt, off)}
    case TBr{c, tb, eb}: TBr{c, U32.add(tb, off), U32.add(eb, off)}
    case TSwitch{s, arms, db}: TSwitch{s, opt_shift_arms(off, arms), U32.add(db, off)}
    case _: term
def x_shift_blks(+off: U32, blks: List<&2, IrBlock>) -> List<&2, IrBlock>:
  opt_mapl(~IrBlock, ~U32, ~IrBlock, ~(e => b => (+o = e;
    opt_un_blk(IrBlock, b, id => ops => term => IrBlock{U32.add(id, o), ops, x_shift_term(o, term)}))), off, blks)
def x_rmoh(+vd: Nat, n: Nat, +idx: U32, +r: U32, +skip_v: U32, +rm: RaVec<U32>, +c31: RaVec<U32>,
  +cm: RaVec<Bool>) -> Bool:
  match n:
    case 0n: False{}
    case 1n+p:
      skip = Bool.or(U32.is_eq(idx, skip_v), Bool.and(x_cv(x_gu(vd, idx, c31)), Bool.not(x_gb(vd, idx, cm))))
      hit = Bool.and(Bool.not(skip), U32.is_eq(x_gu(vd, idx, rm), r))
      Bool.or(hit, x_rmoh(vd, p, U32.add(idx, 1), r, skip_v, rm, c31, cm))
def x_rdx_safe_op(op: IrOp) -> Bool:
  match op:
    case IConst{_, _}: True{}
    case IFlt{_, _}: True{}
    case ICopy{_, _}: True{}
    case IUn{_, _, _}: True{}
    case ICmp{_, _, _, _}: True{}
    case IBin{_, +bop, _, _}: Bool.and(U32.is_ne(bop, 3), U32.is_ne(bop, 4))
    case IArrOp{_, +aop, _}: Bool.or(U32.is_eq(aop, 72),
      Bool.or(U32.is_eq(aop, 73), Bool.and(U32.is_ge(aop, 78), U32.is_le(aop, 81))))
    case _: False{}
def x_rdx_safe_walk(+fn_fid: U32, +rm: RaVec<U32>, +vd: Nat, blks: List<&2, IrBlock>, ops: List<&2, IrOp>,
  +mode: U32) -> Bool:
  match blks ops:
    case Nil{} Nil{}: True{}
    case Con{IrBlock{_, ops1, TRet{_}}, t} Nil{}: x_rdx_safe_walk(fn_fid, rm, vd, t, ops1, 1)
    case Con{IrBlock{_, ops1, TTailCall{fid, _}}, t} Nil{}:
      Bool.and(U32.is_eq(fid, fn_fid), x_rdx_safe_walk(fn_fid, rm, vd, t, ops1, 0))
    case Con{IrBlock{_, ops1, TBr{c, _, _}}, t} Nil{}:
      Bool.and(x_gpr(x_gu(vd, c, rm)), x_rdx_safe_walk(fn_fid, rm, vd, t, ops1, 0))
    case Con{IrBlock{_, ops1, _}, t} Nil{}: x_rdx_safe_walk(fn_fid, rm, vd, t, ops1, 0)
    case _ Con{+op, ot}:
      +ok = Bool.pick(Bool, U32.is_eq(mode, 2), Bool.not(x_op_pred(4, 0, op)),
        Bool.or(x_rdx_safe_op(op), U32.is_eq(mode, 1)))
      +nm = Bool.pick(U32, Bool.and(U32.is_eq(mode, 1), Bool.not(x_rdx_safe_op(op))), 2, mode)
      Bool.and(ok, x_rdx_safe_walk(fn_fid, rm, vd, blks, ot, nm))
type X64Nw is Data:
  X64Nw{kind: U32, a: U32, b: U32, off: U32}
def x_nw_is_ha(+vd: Nat, +ao: RaVec<U32>, +ha: U32, +aop: U32, a: U32) -> Bool:
  Bool.and(U32.is_eq(x_gu(vd, a, ao), ha),
    Bool.or(Bool.and(U32.is_ge(aop, 72), U32.is_le(aop, 74)), Bool.and(U32.is_ge(aop, 78), U32.is_le(aop, 81))))
def x_nw_find_walk(+mode: U32, +vd: Nat, +c31: RaVec<U32>, +v: U32, +p: U32, blks: List<&2, IrBlock>, ops: List<&2,
  IrOp>) -> U32:
  match blks ops:
    case Nil{} Nil{}: 0
    case Con{IrBlock{_, ops1, _}, t} Nil{}: x_nw_find_walk(mode, vd, c31, v, p, t, ops1)
    case _ Con{IBin{+d, +bop, +l, +r}, ot}:
      +cr = x_gu(vd, r, c31)
      +cl = x_gu(vd, l, c31)
      +is_d = U32.is_eq(d, v)
      h1 = Bool.and(U32.is_zero(mode),
        Bool.and(U32.is_zero(bop),
          Bool.and(is_d, Bool.and(U32.is_eq(l, p), Bool.and(U32.is_ge(cr, 1), U32.is_le(cr, 17))))))
      h2 = Bool.and(U32.is_zero(mode),
        Bool.and(U32.is_zero(bop),
          Bool.and(is_d, Bool.and(U32.is_eq(r, p), Bool.and(U32.is_ge(cl, 1), U32.is_le(cl, 17))))))
      h3 = Bool.and(U32.is_ge(mode, 1),
        Bool.and(U32.is_eq(bop, 5),
          Bool.and(is_d, Bool.and(U32.is_ge(cr, 1), U32.is_le(cr, Bool.pick(U32, U32.is_eq(mode, 2), 4096, 65536))))))
      h4 = Bool.and(U32.is_ge(mode, 1),
        Bool.and(U32.is_eq(bop, 4),
          Bool.and(is_d, Bool.and(U32.is_ge(cr, 2), U32.is_le(cr, Bool.pick(U32, U32.is_eq(mode, 2), 1025, 65536))))))
      Bool.pick(U32, Bool.or(h1, h3), cr,
        Bool.pick(U32, h4, U32.sub(cr, 1), Bool.pick(U32, h2, cl, x_nw_find_walk(mode, vd, c31, v, p, blks, ot))))
    case _ Con{_, ot}: x_nw_find_walk(mode, vd, c31, v, p, blks, ot)
def x_nw_param_kind(+vd: Nat, +c31: RaVec<U32>, +fid: U32, +p: U32, +all_blks: List<&2, IrBlock>, blks: List<&2,
  IrBlock>, +k: U32) -> U32:
  match blks:
    case Nil{}: k
    case Con{IrBlock{_, _, TTailCall{tfid, args}}, t}:
      +a = x_unth(args, U32.to_nat(p))
      +ac = x_nw_find_walk(1, vd, c31, a, p, all_blks, Nil{})
      nk = Bool.pick(U32, U32.is_ne(tfid, fid), 99,
        Bool.pick(U32, U32.is_eq(a, p), Bool.pick(U32, U32.is_zero(k), 1, k),
          Bool.pick(U32, U32.is_eq(x_nw_find_walk(0, vd, c31, a, p, all_blks, Nil{}), 2),
            Bool.pick(U32, U32.is_le(k, 2), 2, 99),
            Bool.pick(U32, U32.is_ne(ac, 0),
              Bool.pick(U32, Bool.or(U32.is_le(k, 1), U32.is_eq(k, U32.add(100, ac))), U32.add(100, ac), 99), 99))))
      x_nw_param_kind(vd, c31, fid, p, all_blks, t, nk)
    case Con{_, t}: x_nw_param_kind(vd, c31, fid, p, all_blks, t, k)
def x_nw_min_cmp(ops: List<&2, IrOp>, +c: U32, +vt: U32, +ve: U32, +ar: U32) -> U32:
  match ops:
    case Nil{}: 0
    case Con{ICmp{+cd, +cop, +l, +r}, Nil{}}:
      ok1 = Bool.and(U32.is_eq(cd, c),
        Bool.and(Bool.or(U32.is_eq(cop, 2), U32.is_eq(cop, 3)),
          Bool.and(U32.is_eq(vt, l), Bool.and(U32.is_eq(ve, r), U32.is_lt(r, ar)))))
      ok2 = Bool.and(U32.is_eq(cd, c),
        Bool.and(Bool.or(U32.is_eq(cop, 4), U32.is_eq(cop, 5)),
          Bool.and(U32.is_eq(ve, l), Bool.and(U32.is_eq(vt, r), U32.is_lt(r, ar)))))
      Bool.pick(U32, Bool.or(ok1, ok2), U32.add(r, 1), 0)
    case Con{_, t}: x_nw_min_cmp(t, c, vt, ve, ar)
def x_nw_find_min_k1(blks: List<&2, IrBlock>, +m: U32, +ar: U32) -> U32:
  match blks:
    case Nil{}: 0
    case Con{IrBlock{_, ops0, TBr{c, +tb, +eb}}, Con{IrBlock{+i1, Con{ICopy{+d1, +v1}, Nil{}}, TJmp{+j1}},
        Con{IrBlock{+i2, Con{ICopy{+d2, +v2}, Nil{}}, TJmp{+j2}}, t}}}:
      +o1 = Bool.and(U32.is_eq(i1, tb), U32.is_eq(i2, eb))
      +hit = Bool.and(Bool.and(U32.is_eq(d1, m), U32.is_eq(d2, m)),
        Bool.and(U32.is_eq(j1, j2), Bool.or(o1, Bool.and(U32.is_eq(i1, eb), U32.is_eq(i2, tb)))))
      +k1 = Bool.pick(U32, hit, x_nw_min_cmp(ops0, c, Bool.pick(U32, o1, v1, v2), Bool.pick(U32, o1, v2, v1), ar), 0)
      Bool.pick(U32, U32.is_ne(k1, 0), k1, x_nw_find_min_k1(Con{IrBlock{i1, Con{ICopy{d1, v1}, Nil{}}, TJmp{j1}},
          Con{IrBlock{i2, Con{ICopy{d2, v2}, Nil{}}, TJmp{j2}}, t}}, m, ar))
    case Con{_, t}: x_nw_find_min_k1(t, m, ar)
def x_nw_chk_mono_walk(+vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>, +ha: U32, +t0e: U32, +pj: U32, +all_blks: List<&2,
  IrBlock>, blks: List<&2, IrBlock>, ops: List<&2, IrOp>, +is_e: Bool, +mo: U32) -> U32:
  match blks ops:
    case Nil{} Nil{}: mo
    case Con{IrBlock{id, ops1, _}, t} Nil{}:
      x_nw_chk_mono_walk(vd, c31, ao, ha, t0e, pj, all_blks, t, ops1, U32.is_eq(id, t0e), mo)
    case _ Con{IArrOp{_, aop, Con{a, Con{+i, _}}}, ot}:
      +hit = x_nw_is_ha(vd, ao, ha, aop, a)
      +lo = U32.and(mo, 65535)
      +r = Bool.pick(U32, hit, Bool.pick(U32, U32.is_eq(i, pj), 1, x_nw_find_walk(0, vd, c31, i, pj, all_blks, Nil{})),
        1)
      +m1 = Bool.pick(U32, Bool.or(U32.is_zero(lo), U32.is_zero(r)), 0, U32.max(lo, r))
      x_nw_chk_mono_walk(vd, c31, ao, ha, t0e, pj, all_blks, blks, ot, is_e, Bool.pick(U32, U32.is_zero(m1), 0,
          U32.or(m1, Bool.pick(U32, Bool.or(U32.is_ge(mo, 65536), Bool.and(is_e, hit)), 65536, 0))))
    case _ Con{_, ot}: x_nw_chk_mono_walk(vd, c31, ao, ha, t0e, pj, all_blks, blks, ot, is_e, mo)
def x_nw_find_add_min(+vd: Nat, +ar: U32, +all_blks: List<&2, IrBlock>, +idx: U32, ops: List<&2, IrOp>) -> U32:
  match ops:
    case Nil{}: 0
    case Con{IBin{+d, 0, +l, +r}, t}:
      +k1 = Bool.pick(U32, Bool.and(U32.is_eq(d, idx), U32.is_lt(l, ar)), x_nw_find_min_k1(all_blks, r, ar), 0)
      +k2 = Bool.pick(U32, Bool.and(U32.is_eq(d, idx), U32.is_lt(r, ar)), x_nw_find_min_k1(all_blks, l, ar), 0)
      Bool.pick(U32, U32.is_ne(k1, 0), U32.or(U32.shln(U32.add(l, 1), 16n), k1),
        Bool.pick(U32, U32.is_ne(k2, 0), U32.or(U32.shln(U32.add(r, 1), 16n), k2),
        x_nw_find_add_min(vd, ar, all_blks, idx, t)))
    case Con{_, t}: x_nw_find_add_min(vd, ar, all_blks, idx, t)
def x_nw_ha_step(+mode: U32, +vd: Nat, +c31: RaVec<U32>, +p1: U32, +p2: U32, +all_blks: List<&2, IrBlock>,
  +all_ops: List<&2, IrOp>, +i: U32, +acc: U32) -> U32:
  match mode:
    case 0:
      +ac = x_nw_find_walk(1, vd, c31, i, 0, Nil{}, all_ops)
      Bool.to_u32(Bool.and(U32.is_ne(acc, 0),
        Bool.or(U32.is_eq(i, p1), Bool.and(U32.is_ne(ac, 0), U32.is_le(U32.sub(ac, 1), p2)))))
    case 1:
      +r = x_nw_find_add_min(vd, p1, all_blks, i, all_ops)
      Bool.pick(U32, U32.is_zero(r), 4294967294,
        Bool.pick(U32, U32.is_zero(acc), r, Bool.pick(U32, U32.is_eq(acc, r), acc, 4294967294)))
    case _:
      +ac = x_nw_find_walk(2, vd, c31, i, 0, Nil{}, all_ops)
      Bool.pick(U32, Bool.or(U32.is_zero(ac), U32.is_eq(acc, 4294967294)), 4294967294, U32.max(acc, ac))
def x_nw_ha_walk(+mode: U32, +vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>, +ha: U32, +p1: U32, +p2: U32,
  +all_blks: List<&2, IrBlock>, blks: List<&2, IrBlock>, ops: List<&2, IrOp>, +all_ops: List<&2, IrOp>,
  +acc: U32) -> U32:
  match blks ops:
    case Nil{} Nil{}: acc
    case Con{IrBlock{_, +ops1, _}, t} Nil{}: x_nw_ha_walk(mode, vd, c31, ao, ha, p1, p2, all_blks, t, ops1, ops1, acc)
    case _ Con{IArrOp{_, aop, Con{a, Con{i, _}}}, ot}:
      x_nw_ha_walk(mode, vd, c31, ao, ha, p1, p2, all_blks, blks, ot, all_ops,
        Bool.pick(U32, x_nw_is_ha(vd, ao, ha, aop, a),
        x_nw_ha_step(mode, vd, c31, p1, p2, all_blks, all_ops, i, acc), acc))
    case _ Con{_, ot}: x_nw_ha_walk(mode, vd, c31, ao, ha, p1, p2, all_blks, blks, ot, all_ops, acc)
def x_nw_scan_params(n: Nat, +p: U32, +vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>, +ha: U32, +fid: U32, +t0d: Bool,
  +t0e: U32, +pn: U32, +blks: List<&2, IrBlock>) -> X64Nw:
  match n:
    case 0n: X64Nw{0, 0, 0, 0}
    case 1n+r:
      +pk = x_nw_param_kind(vd, c31, fid, p, blks, blks, 0)
      +mo = Bool.pick(U32, Bool.and(t0d, U32.is_eq(pk, 2)),
        x_nw_chk_mono_walk(vd, c31, ao, ha, t0e, p, blks, blks, Nil{}, False{}, 1), 0)
      +cm = Bool.pick(U32, U32.is_gt(pk, 100), U32.sub(pk, 101), 0)
      +k1 = Bool.pick(U32, U32.is_ge(mo, 65536), 1, 4)
      Bool.pick(X64Nw, U32.is_ne(mo, 0), X64Nw{k1, p, pn, U32.sub(U32.and(mo, 65535), 1)},
        Bool.pick(X64Nw, Bool.and(U32.is_gt(pk, 100),
          U32.is_ne(x_nw_ha_walk(0, vd, c31, ao, ha, p, cm, blks, blks, Nil{}, Nil{}, 1), 0)), X64Nw{2, p, cm, 0},
          x_nw_scan_params(r, U32.add(p, 1), vd, c31, ao, ha, fid, t0d, t0e, pn, blks)))
def x_nw_blk_uses_ha(+vd: Nat, +ao: RaVec<U32>, +ha: U32, ops: List<&2, IrOp>) -> Bool:
  match ops:
    case Nil{}: False{}
    case Con{IArrOp{_, aop, Con{a, _}}, t}: Bool.or(x_nw_is_ha(vd, ao, ha, aop, a), x_nw_blk_uses_ha(vd, ao, ha, t))
    case Con{_, t}: x_nw_blk_uses_ha(vd, ao, ha, t)
def x_nw_find_op(+is_cmp: Bool, +v: U32, +op: U32, ops: List<&2, IrOp>) -> U32:
  match is_cmp ops:
    case _ Nil{}: 0
    case False{} Con{IBin{d, ob, l, r}, t}:
      Bool.pick(U32, Bool.and(U32.is_eq(d, v), U32.is_eq(ob, op)), U32.or(U32.shln(U32.add(l, 1), 16n), U32.add(r, 1)),
        x_nw_find_op(False{}, v, op, t))
    case True{} Con{ICmp{d, oc, l, r}, t}:
      Bool.pick(U32, Bool.and(U32.is_eq(d, v), U32.is_eq(oc, op)), U32.or(U32.shln(U32.add(l, 1), 16n), U32.add(r, 1)),
        x_nw_find_op(True{}, v, op, t))
    case _ Con{_, t}: x_nw_find_op(is_cmp, v, op, t)
def x_nw_cd_find_i0(+vd: Nat, +c31: RaVec<U32>, +pn: U32, +all_ops: List<&2, IrOp>, ops: List<&2, IrOp>) -> X64Nw:
  match ops:
    case Nil{}: X64Nw{0, 0, 0, 0}
    case Con{IBin{+d, 1, +l, +r}, t}:
      +cl = x_gu(vd, l, c31)
      +c = U32.sub(cl, 1)
      +s1 = Bool.pick(U32, Bool.and(U32.is_ne(cl, 0), Bool.and(U32.is_ge(c, 64), U32.is_le(c, 65536))),
        (+sh = r; +s_e = x_nw_find_op(False{}, sh, 8, all_ops); +q1 = Bool.pick(U32, U32.is_ne(s_e, 0),
          U32.sub(U32.shrn(s_e, 16n), 1),
          sh); +shc = Bool.pick(U32, U32.is_ne(s_e, 0), x_gu(vd, U32.sub(U32.and(s_e, 65535), 1), c31),
            1); +s = U32.sub(shc,
            1); +a_e = x_nw_find_op(False{}, q1, 0, all_ops); +q = Bool.pick(U32, U32.is_ne(a_e, 0),
              U32.sub(U32.shrn(a_e, 16n), 1),
              q1); +a_c = Bool.pick(U32, U32.is_ne(a_e, 0), x_gu(vd, U32.sub(U32.and(a_e, 65535), 1), c31),
                0); +d_e = x_nw_find_op(False{},
                q, 1, all_ops); +p0 = U32.sub(U32.shrn(d_e, 16n), 1); +d_c = x_gu(vd, U32.sub(U32.and(d_e, 65535), 1),
                  c31); +ok_q = Bool.or(U32.is_eq(q1, pn),
                    Bool.and(U32.is_eq(a_c, 2),
                      Bool.and(U32.is_ne(d_e, 0),
                        Bool.and(U32.is_eq(p0, pn), U32.is_eq(d_c, 2))))); Bool.pick(U32, Bool.and(ok_q,
                      Bool.and(U32.is_ne(shc, 0), U32.is_le(s, 3))), U32.add(s, 1), 0)), 0)
      Bool.pick(X64Nw, U32.is_ne(s1, 0), X64Nw{6, d, c, U32.sub(s1, 1)}, x_nw_cd_find_i0(vd, c31, pn, all_ops, t))
    case Con{_, t}: x_nw_cd_find_i0(vd, c31, pn, all_ops, t)
def x_nw_cd_chain(fuel: Nat, +vd: Nat, +c31: RaVec<U32>, +i0: U32, +all_ops: List<&2, IrOp>, +v: U32, +off: U32) -> U32:
  match fuel:
    case 0n: 0
    case 1n+p:
      +e = x_nw_find_op(False{}, v, 0, all_ops)
      Bool.pick(U32, U32.is_eq(v, i0), U32.add(off, 1),
        low_if(U32, U32.is_ne(e, 0), _ => Bool.pick(U32, U32.is_eq(x_gu(vd, U32.sub(U32.and(e, 65535), 1), c31), 2),
        x_nw_cd_chain(p, vd, c31, i0, all_ops, U32.sub(U32.shrn(e, 16n), 1), U32.add(off, 1)), 0), _ => 0))
def x_nw_cd_clamp_ok(+is_add: Bool, +vd: Nat, +c31: RaVec<U32>, +c: U32, +all_ops: List<&2, IrOp>, +base: U32,
  +d: U32) -> Bool:
  +se = x_nw_find_op(False{}, d, 8, all_ops)
  +cv = Bool.pick(U32, U32.is_ne(se, 0), U32.sub(U32.shrn(se, 16n), 1), d)
  +lc = Bool.pick(U32, U32.is_ne(se, 0), x_gu(vd, U32.sub(U32.and(se, 65535), 1), c31), 1)
  +shl = U32.sub(lc, 1)
  +ce = x_nw_find_op(True{}, cv, Bool.pick(U32, is_add, 2, 4), all_ops)
  +src = U32.sub(U32.shrn(ce, 16n), 1)
  +limc = x_gu(vd, U32.sub(U32.and(ce, 65535), 1), c31)
  +lim = U32.sub(limc, 1)
  +is_z = U32.is_ne(se, 0)
  +xe = x_nw_find_op(False{}, src, Bool.pick(U32, is_z, 9, 5), all_ops)
  +xb = U32.sub(U32.shrn(xe, 16n), 1)
  +xrc = x_gu(vd, U32.sub(U32.and(xe, 65535), 1), c31)
  +xr = U32.sub(xrc, 1)
  +ok_lim = Bool.pick(Bool, is_add,
    Bool.pick(Bool, is_z, U32.is_eq(lim, U32.sub(U32.shrn(c, U32.to_nat(shl)), 1)), U32.is_eq(lim, xr)),
    U32.is_zero(lim))
  +ok_x = Bool.pick(Bool, is_z, U32.is_eq(xr, shl), Bool.and(U32.is_gt(xr, 0), U32.is_zero(U32.and(c, xr))))
  Bool.and(Bool.and(U32.is_ne(lc, 0),
    Bool.and(U32.is_ne(ce, 0), Bool.and(U32.is_ne(limc, 0), Bool.and(U32.is_ne(xe, 0), U32.is_ne(xrc, 0))))),
    Bool.and(U32.is_eq(xb, base), Bool.and(ok_lim, ok_x)))
def x_nw_cd_ops(+vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>, +ha: U32, +i0: U32, +c: U32, +step: U32,
  +all_ops: List<&2, IrOp>, ops: List<&2, IrOp>, +ok: Bool) -> Bool:
  match ops:
    case Nil{}: ok
    case Con{IArrOp{_, aop, Con{a, Con{+i, _}}}, t}:
      x_nw_cd_ops(vd, c31, ao, ha, i0, c, step, all_ops, t,
        Bool.and(ok, Bool.or(Bool.not(x_nw_is_ha(vd, ao, ha, aop, a)),
          (+idx = i; +ch = x_nw_cd_chain(8n, vd, c31, i0, all_ops, idx, 0); +is_ch = Bool.and(U32.is_ne(ch, 0),
            U32.is_lt(U32.sub(ch, 1), step)); +ae = x_nw_find_op(False{}, idx, 0, all_ops); +se = x_nw_find_op(False{},
              idx,
              1, all_ops); +ab = U32.sub(U32.shrn(ae, 16n), 1); +ad = U32.sub(U32.and(ae, 65535),
                1); +sb = U32.sub(U32.shrn(se, 16n),
                1); +sd = U32.sub(U32.and(se, 65535), 1); +ach = Bool.pick(U32, U32.is_ne(ae, 0),
                  x_nw_cd_chain(8n, vd, c31, i0, all_ops, ab, 0), 0); +sch = Bool.pick(U32, U32.is_ne(se, 0),
                    x_nw_cd_chain(8n, vd, c31, i0, all_ops, sb, 0),
                      0); +ok_a = Bool.and(Bool.and(U32.is_ne(ach, 0), U32.is_lt(U32.sub(ach, 1), step)),
                        x_nw_cd_clamp_ok(True{}, vd, c31, c, all_ops, ab,
                          ad)); +ok_s = Bool.and(Bool.and(U32.is_ne(sch, 0),
                          U32.is_lt(U32.sub(sch, 1), step)),
                            x_nw_cd_clamp_ok(False{}, vd, c31, c, all_ops, sb, sd)); Bool.or(is_ch,
                            Bool.or(ok_a, ok_s))))))
    case Con{_, t}: x_nw_cd_ops(vd, c31, ao, ha, i0, c, step, all_ops, t, ok)
def x_nw_cd_step(cand: X64Nw, +vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>, +ha: U32, +pn: U32, +ops: List<&2, IrOp>,
  has_h: Bool, cur: X64Nw) -> X64Nw:
  match cand cur:
    case _ X64Nw{99, _, _, _}: X64Nw{99, 0, 0, 0}
    case X64Nw{6, +i0, +c, +s} _:
      +ok = x_nw_cd_ops(vd, c31, ao, ha, i0, c, U32.shln(1, U32.to_nat(s)), ops, ops, True{})
      Bool.pick(X64Nw, ok, X64Nw{6, pn, c, s}, X64Nw{99, 0, 0, 0})
    case _ _: Bool.pick(X64Nw, has_h, X64Nw{99, 0, 0, 0}, cur)
def x_nw_cd_chk_blks(+vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>, +ha: U32, +pn: U32, blks: List<&2, IrBlock>,
  cur: X64Nw) -> X64Nw:
  match blks:
    case Nil{}: cur
    case Con{IrBlock{_, +ops, _}, t}:
      +has_h = x_nw_blk_uses_ha(vd, ao, ha, ops)
      cand = Bool.pick(X64Nw, has_h, x_nw_cd_find_i0(vd, c31, pn, ops, ops), X64Nw{0, 0, 0, 0})
      x_nw_cd_chk_blks(vd, c31, ao, ha, pn, t, x_nw_cd_step(cand, vd, c31, ao, ha, pn, ops, has_h, cur))
def x_nw_cd_fin(r: X64Nw) -> X64Nw:
  match r:
    case X64Nw{6, p, c, s}: X64Nw{6, p, c, s}
    case _: X64Nw{0, 0, 0, 0}
def x_nw_cd_dec_ok(+vd: Nat, +c31: RaVec<U32>, +fid: U32, +pn: U32, blks: List<&2, IrBlock>, seen: Bool) -> Bool:
  match blks:
    case Nil{}: seen
    case Con{IrBlock{_, +ops, TTailCall{tfid, args}}, t}:
      +is_s = U32.is_eq(tfid, fid)
      +q = x_unth(args, U32.to_nat(pn))
      +de = x_nw_find_op(False{}, q, 1, ops)
      +ok = Bool.and(U32.is_ne(de, 0),
        Bool.and(U32.is_eq(U32.sub(U32.shrn(de, 16n), 1), pn),
          U32.is_eq(x_gu(vd, U32.sub(U32.and(de, 65535), 1), c31), 2)))
      Bool.and(Bool.or(Bool.not(is_s), ok), x_nw_cd_dec_ok(vd, c31, fid, pn, t, Bool.or(seen, is_s)))
    case Con{_, t}: x_nw_cd_dec_ok(vd, c31, fid, pn, t, seen)
type X64Aff is Data:
  X64Aff{kind: U32, pb: U32, hpn: U32, sh: U32, cpre: U32, cmax: U32, cmin: U32}
def x_nw_no() -> X64Aff: X64Aff{0, 0, 0, 0, 0, 0, 0}
def x_nw_inc(+vd: Nat, +v: U32, +m: RaVec<U32>) -> RaVec<U32>: x_su(vd, v, U32.add(x_gu(vd, v, m), 1), m)
def x_nw_wcnt_op(+vd: Nat, op: IrOp, m: RaVec<U32>) -> RaVec<U32>:
  match op:
    case IConst{d, _}: x_nw_inc(vd, d, m)
    case IFlt{d, _}: x_nw_inc(vd, d, m)
    case ICopy{d, _}: x_nw_inc(vd, d, m)
    case IBin{d, _, _, _}: x_nw_inc(vd, d, m)
    case IUn{d, _, _}: x_nw_inc(vd, d, m)
    case ICmp{d, _, _, _}: x_nw_inc(vd, d, m)
    case ICallDirect{d, _, _}: x_nw_inc(vd, d, m)
    case ICallClosure{d, _, _}: x_nw_inc(vd, d, m)
    case IApply{d, _, _}: x_nw_inc(vd, d, m)
    case ICtor{d, _, _}: x_nw_inc(vd, d, m)
    case ITake{ds, _}: opt_foldl(~U32, ~Nat, ~RaVec<U32>, ~(v0 => x => m0 => x_nw_inc(v0, x, m0)), vd, ds, m)
    case ITag{d, _}: x_nw_inc(vd, d, m)
    case IKeep{d, _}: x_nw_inc(vd, d, m)
    case IReuse{d, _, _, _}: x_nw_inc(vd, d, m)
    case IStatic{d, _}: x_nw_inc(vd, d, m)
    case IArrOp{ds, _, _}: opt_foldl(~U32, ~Nat, ~RaVec<U32>, ~(v0 => x => m0 => x_nw_inc(v0, x, m0)), vd, ds, m)
    case IAlloca{d, _}: x_nw_inc(vd, d, m)
    case ILoad{d, _, _}: x_nw_inc(vd, d, m)
    case ILut{d, _, _, _}: x_nw_inc(vd, d, m)
    case _: m
def x_nw_wcnt_blks(+vd: Nat, blks: List<&2, IrBlock>, m: RaVec<U32>) -> RaVec<U32>:
  match blks:
    case Nil{}: m
    case Con{IrBlock{_, ops, _}, t}:
      x_nw_wcnt_blks(vd, t, opt_foldl(~IrOp, ~Nat, ~RaVec<U32>, ~(v => o => m0 => x_nw_wcnt_op(v, o, m0)), vd, ops, m))
def x_nw_fb(blks: List<&2, IrBlock>, +bid: U32) -> Maybe<&2, IrBlock>:
  match blks:
    case Nil{}: None{}
    case Con{IrBlock{+id, ops, term}, t}:
      Bool.pick(Maybe<&2, IrBlock>, U32.is_eq(id, bid), Some{IrBlock{id, ops, term}}, x_nw_fb(t, bid))
def x_nw_hdr_cmp(+vd: Nat, +c31: RaVec<U32>, +cond: U32, +want_op: U32, ops: List<&2, IrOp>) -> U32:
  match ops:
    case Nil{}: 0
    case Con{ICmp{d, op, l, r}, t}:
      +ok = Bool.and(U32.is_eq(d, cond), Bool.and(U32.is_eq(op, want_op), U32.is_eq(x_gu(vd, r, c31), 1)))
      Bool.pick(U32, ok, U32.add(l, 1), x_nw_hdr_cmp(vd, c31, cond, want_op, t))
    case Con{_, t}: x_nw_hdr_cmp(vd, c31, cond, want_op, t)
def x_nw_hdr_cnt(+vd: Nat, +c31: RaVec<U32>, +sid: U32, mb: Maybe<&2, IrBlock>) -> U32:
  match mb:
    case Some{IrBlock{_, +ops, TBr{+c, +tb, +fb}}}:
      Bool.pick(U32, U32.is_eq(fb, sid), x_nw_hdr_cmp(vd, c31, c, 0, ops), Bool.pick(U32, U32.is_eq(tb, sid),
          (+v = x_nw_hdr_cmp(vd, c31, c, 1, ops); Bool.pick(U32, U32.is_ne(v, 0), v, U32.add(c, 1))), 0))
    case _: 0
def x_nw_has_step(+vd: Nat, +c31: RaVec<U32>, +is_dec: Bool, +v: U32, +src: U32, ops: List<&2, IrOp>) -> Bool:
  match ops:
    case Nil{}: False{}
    case Con{IBin{d, +bop, +l, +r}, t}:
      +op_ok = Bool.pick(Bool, is_dec, Bool.or(U32.is_eq(bop, 1), U32.is_eq(bop, 15)), U32.is_zero(bop))
      +lr = Bool.and(U32.is_eq(l, v), U32.is_eq(x_gu(vd, r, c31), 2))
      +rl = Bool.and(Bool.not(is_dec), Bool.and(U32.is_eq(r, v), U32.is_eq(x_gu(vd, l, c31), 2)))
      Bool.or(Bool.and(U32.is_eq(d, src), Bool.and(op_ok, Bool.or(lr, rl))), x_nw_has_step(vd, c31, is_dec, v, src, t))
    case Con{_, t}: x_nw_has_step(vd, c31, is_dec, v, src, t)
def x_nw_find_init_ops(+vd: Nat, +c31: RaVec<U32>, +v: U32, ops: List<&2, IrOp>) -> U32:
  match ops:
    case Nil{}: 0
    case Con{IConst{d, +val}, t}:
      Bool.pick(U32, Bool.and(U32.is_eq(d, v), U32.is_le(val, 4096)), U32.add(val, 1),
        x_nw_find_init_ops(vd, c31, v, t))
    case Con{ICopy{d, s}, t}:
      +cv = x_gu(vd, s, c31)
      Bool.pick(U32, Bool.and(U32.is_eq(d, v), Bool.and(U32.is_ge(cv, 1), U32.is_le(cv, 4097))), cv,
        x_nw_find_init_ops(vd, c31, v, t))
    case Con{_, t}: x_nw_find_init_ops(vd, c31, v, t)
def x_nw_find_pre(+vd: Nat, +c31: RaVec<U32>, +r: U32, blks: List<&2, IrBlock>) -> U32 & List<&2, IrOp>:
  match blks:
    case Nil{}: (0, Nil{})
    case Con{IrBlock{_, +ops, _}, t}:
      +cv = x_nw_find_init_ops(vd, c31, r, ops)
      Bool.pick(U32 & List<&2, IrOp>, U32.is_ge(cv, 2), (U32.sub(cv, 1), ops), x_nw_find_pre(vd, c31, r, t))
def x_nw_step_has_dec(+vd: Nat, +c31: RaVec<U32>, +r: U32, +all_ops: List<&2, IrOp>, ops: List<&2, IrOp>) -> Bool:
  match ops:
    case Nil{}: False{}
    case Con{ICopy{d, s}, t}:
      Bool.or(Bool.and(U32.is_eq(d, r), x_nw_has_step(vd, c31, True{}, r, s, all_ops)),
        x_nw_step_has_dec(vd, c31, r, all_ops, t))
    case Con{_, t}: x_nw_step_has_dec(vd, c31, r, all_ops, t)
def x_nw_mark_ivs(+vd: Nat, +c31: RaVec<U32>, +wcnt: RaVec<U32>, +ar: U32, +cnt: U32, +pre_ops: List<&2, IrOp>,
  +all_ops: List<&2, IrOp>, ops: List<&2, IrOp>, +ivb: RaVec<U32>) -> RaVec<U32>:
  match ops:
    case Nil{}: ivb
    case Con{ICopy{+j, s}, t}:
      +ok1 = Bool.and(U32.is_ge(j, ar),
        Bool.and(U32.is_eq(x_gu(vd, j, wcnt), 2), x_nw_has_step(vd, c31, False{}, j, s, all_ops)))
      +j0_1 = Bool.pick(U32, ok1, x_nw_find_init_ops(vd, c31, j, pre_ops), 0)
      +jmax = Bool.pick(U32, U32.is_ne(j0_1, 0), U32.sub(U32.add(U32.sub(j0_1, 1), cnt), 1), 0)
      +ivb1 = Bool.pick(RaVec<U32>, Bool.and(U32.is_ne(j0_1, 0), U32.is_le(jmax, 65535)),
        x_su(vd, j, U32.or(U32.shln(jmax, 16n), j0_1), ivb), ivb)
      x_nw_mark_ivs(vd, c31, wcnt, ar, cnt, pre_ops, all_ops, t, ivb1)
    case Con{_, t}: x_nw_mark_ivs(vd, c31, wcnt, ar, cnt, pre_ops, all_ops, t, ivb)
def x_nw_inner_ivs(+vd: Nat, +c31: RaVec<U32>, +wcnt: RaVec<U32>, +ar: U32, +all_blks: List<&2, IrBlock>,
  blks: List<&2, IrBlock>, +ivb: RaVec<U32>) -> RaVec<U32>:
  match blks:
    case Nil{}: ivb
    case Con{IrBlock{+sid, +sops, TJmp{+hid}}, t}:
      +r1 = x_nw_hdr_cnt(vd, c31, sid, x_nw_fb(all_blks, hid))
      +r = U32.sub(r1, 1)
      +rok = Bool.and(U32.is_ne(r1, 0),
        Bool.and(U32.is_ge(r, ar),
          Bool.and(U32.is_eq(x_gu(vd, r, wcnt), 2), x_nw_step_has_dec(vd, c31, r, sops, sops))))
      +ivb1 = low_if(RaVec<U32>, rok,
        _ => ra_un_pair(U32, List<&2, IrOp>, RaVec<U32>, x_nw_find_pre(vd, c31, r, all_blks),
          +cnt => pre_ops => Bool.pick(RaVec<U32>, U32.is_ne(cnt, 0),
            x_nw_mark_ivs(vd, c31, wcnt, ar, cnt, pre_ops, sops, sops, ivb),
            ivb)),
        _ => ivb)
      x_nw_inner_ivs(vd, c31, wcnt, ar, all_blks, t, ivb1)
    case Con{_, t}: x_nw_inner_ivs(vd, c31, wcnt, ar, all_blks, t, ivb)
def x_nw_find_def(+v: U32, blks: List<&2, IrBlock>, ops: List<&2, IrOp>) -> Maybe<&2, IrOp>:
  match blks ops:
    case Nil{} Nil{}: None{}
    case Con{IrBlock{_, ops1, _}, t} Nil{}: x_nw_find_def(v, t, ops1)
    case _ Con{ICopy{+d, s}, ot}: Bool.pick(Maybe<&2, IrOp>, U32.is_eq(d, v), Some{ICopy{d, s}},
      x_nw_find_def(v, blks, ot))
    case _ Con{IBin{+d, op, l, r}, ot}:
      Bool.pick(Maybe<&2, IrOp>, U32.is_eq(d, v), Some{IBin{d, op, l, r}}, x_nw_find_def(v, blks, ot))
    case _ Con{_, ot}: x_nw_find_def(v, blks, ot)
def x_nw_aff_add(a: X64Aff, b: X64Aff) -> X64Aff:
  match a b:
    case X64Aff{1, _, _, _, _, +mx1, +mn1} X64Aff{1, _, _, _, _, +mx2, +mn2}:
      +mx = U32.add(mx1, mx2)
      Bool.pick(X64Aff, U32.is_le(mx, 65535), X64Aff{1, 0, 0, 0, 0, mx, U32.add(mn1, mn2)}, x_nw_no())
    case X64Aff{2, pb, hpn, sh, cpre, +mx1, +mn1} X64Aff{1, _, _, _, _, +mx2, +mn2}:
      +mx = U32.add(mx1, mx2)
      Bool.pick(X64Aff, U32.is_le(mx, 65535), X64Aff{2, pb, hpn, sh, cpre, mx, U32.add(mn1, mn2)}, x_nw_no())
    case X64Aff{1, _, _, _, _, +mx2, +mn2} X64Aff{2, pb, hpn, sh, cpre, +mx1, +mn1}:
      +mx = U32.add(mx1, mx2)
      Bool.pick(X64Aff, U32.is_le(mx, 65535), X64Aff{2, pb, hpn, sh, cpre, mx, U32.add(mn1, mn2)}, x_nw_no())
    case _ _: x_nw_no()
def x_nw_aff_sub(a: X64Aff, b: X64Aff) -> X64Aff:
  X64Aff{+k1, +pb, +hpn, +sh, +cpre, +mx1, +mn1} = a
  X64Aff{+k2, _, _, _, _, +mx2, +mn2} = b
  +eqc = Bool.and(U32.is_eq(k2, 1), U32.is_eq(mx2, mn2))
  Bool.pick(X64Aff, Bool.and(U32.is_eq(k1, 1), Bool.and(eqc, U32.is_ge(mn1, mx2))),
    X64Aff{1, 0, 0, 0, 0, U32.sub(mx1, mx2), U32.sub(mn1, mx2)},
    Bool.pick(X64Aff, Bool.and(U32.is_eq(k1, 2), Bool.and(eqc, U32.is_ge(mn1, mx2))),
      X64Aff{2, pb, hpn, sh, cpre, U32.sub(mx1, mx2), U32.sub(mn1, mx2)}, Bool.pick(X64Aff,
        Bool.and(U32.is_eq(k1, 2),
          Bool.and(eqc,
            Bool.and(U32.is_eq(mx2, 1),
              Bool.and(U32.is_eq(hpn, 1), Bool.and(U32.is_zero(sh), Bool.and(U32.is_zero(cpre), U32.is_zero(mx1))))))),
        X64Aff{2, pb, 2, 0, 0, 0, 0}, x_nw_no())))
def x_nw_aff_shl(a: X64Aff, +s: U32) -> X64Aff:
  match a:
    case X64Aff{1, _, _, _, _, +mx1, +mn1}:
      +mx = U32.shln(mx1, U32.to_nat(s))
      Bool.pick(X64Aff, Bool.and(U32.is_le(s, 12), U32.is_le(mx, 65535)),
        X64Aff{1, 0, 0, 0, 0, mx, U32.shln(mn1, U32.to_nat(s))}, x_nw_no())
    case X64Aff{2, pb, hpn, +sh, +cpre, +mx1, _}:
      +cp = U32.add(cpre, mx1)
      Bool.pick(X64Aff, Bool.and(U32.is_zero(sh), Bool.and(U32.is_le(s, 12), U32.is_le(cp, 15))),
        X64Aff{2, pb, hpn, s, cp, 0, 0}, x_nw_no())
    case _: x_nw_no()
def x_nw_ev(fuel: Nat, md: Maybe<&2, IrOp>, +vd: Nat, +c31: RaVec<U32>, +wcnt: RaVec<U32>, +ivb: RaVec<U32>,
  +fid: U32, +ar: U32, +t0d: Bool, +blks: List<&2, IrBlock>, +v: U32) -> X64Aff:
  match fuel md:
    case 0n _: x_nw_no()
    case 1n+p Some{ICopy{_, s}}: x_nw_ev(p, None{}, vd, c31, wcnt, ivb, fid, ar, t0d, blks, s)
    case 1n+p Some{IBin{_, 0, l, r}}:
      +p1 = p
      x_nw_aff_add(x_nw_ev(p1, None{}, vd, c31, wcnt, ivb, fid, ar, t0d, blks, l),
        x_nw_ev(p1, None{}, vd, c31, wcnt, ivb, fid, ar, t0d, blks, r))
    case 1n+p Some{IBin{_, 1, l, r}}:
      +p1 = p
      x_nw_aff_sub(x_nw_ev(p1, None{}, vd, c31, wcnt, ivb, fid, ar, t0d, blks, l),
        x_nw_ev(p1, None{}, vd, c31, wcnt, ivb, fid, ar, t0d, blks, r))
    case 1n+p Some{IBin{_, 8, l, r}}:
      +sc = x_gu(vd, r, c31)
      Bool.pick(X64Aff, Bool.and(U32.is_ge(sc, 2), U32.is_le(sc, 13)),
        x_nw_aff_shl(x_nw_ev(p, None{}, vd, c31, wcnt, ivb, fid, ar, t0d, blks, l), U32.sub(sc, 1)), x_nw_no())
    case 1n+p Some{IBin{_, 5, l, r}}:
      +cr = x_gu(vd, r, c31)
      +cl = x_gu(vd, l, c31)
      Bool.pick(X64Aff, Bool.and(U32.is_ge(cr, 1), U32.is_le(cr, 65536)), X64Aff{1, 0, 0, 0, 0, U32.sub(cr, 1), 0},
        Bool.pick(X64Aff, Bool.and(U32.is_ge(cl, 1), U32.is_le(cl, 65536)), X64Aff{1, 0, 0, 0, 0, U32.sub(cl, 1), 0},
          x_nw_no()))
    case 1n+p Some{_}: x_nw_no()
    case 1n+p None{}:
      +cv = x_gu(vd, v, c31)
      +iv = x_gu(vd, v, ivb)
      low_if(X64Aff, Bool.and(U32.is_ge(cv, 1), U32.is_le(cv, 65536)),
        _ => X64Aff{1, 0, 0, 0, 0, U32.sub(cv, 1), U32.sub(cv, 1)},
        _ => low_if(X64Aff, U32.is_ne(iv, 0),
          _ => X64Aff{1, 0, 0, 0, 0, U32.shrn(iv, 16n), U32.sub(U32.and(iv, 65535), 1)},
          _ => low_if(X64Aff, U32.is_lt(v, ar), _ => +pk = x_nw_param_kind(vd, c31, fid, v, blks, blks, 0);
              Bool.pick(X64Aff, U32.is_eq(pk, 1), X64Aff{2, v, 0, 0, 0, 0, 0},
                Bool.pick(X64Aff, Bool.and(t0d, U32.is_eq(pk, 2)), X64Aff{2, v, 1, 0, 0, 0, 0}, x_nw_no())),
            _ => low_if(X64Aff, U32.is_eq(x_gu(vd, v, wcnt), 1),
              _ => x_nw_ev(p, x_nw_find_def(v, blks, Nil{}), vd, c31, wcnt, ivb, fid, ar, t0d, blks, v),
              _ => x_nw_no()))))
def x_nw_aff_merge(a: X64Aff, b: X64Aff) -> X64Aff:
  match a b:
    case X64Aff{3, _, _, _, _, _, _} b1: b1
    case X64Aff{0, _, _, _, _, _, _} _: x_nw_no()
    case _ X64Aff{0, _, _, _, _, _, _}: x_nw_no()
    case X64Aff{1, _, _, _, _, +mx1, _} X64Aff{1, _, _, _, _, +mx2, _}: X64Aff{1, 0, 0, 0, 0, U32.max(mx1, mx2), 0}
    case X64Aff{2, +pb1, +h1, +sh1, +cp1, +mx1, _} X64Aff{2, pb2, +h2, +sh2, +cp2, +mx2, _}:
      Bool.pick(X64Aff, Bool.and(U32.is_eq(pb1, pb2), U32.is_eq(sh1, sh2)),
        X64Aff{2, pb1, U32.max(h1, h2), sh1, U32.max(cp1, cp2), U32.max(mx1, mx2), 0}, x_nw_no())
    case X64Aff{2, pb1, h1, sh1, cp1, +mx1, _} X64Aff{1, _, _, _, _, +mx2, _}:
      X64Aff{2, pb1, h1, sh1, cp1, U32.max(mx1, mx2), 0}
    case X64Aff{1, _, _, _, _, +mx2, _} X64Aff{2, pb1, h1, sh1, cp1, +mx1, _}:
      X64Aff{2, pb1, h1, sh1, cp1, U32.max(mx1, mx2), 0}
    case _ _: x_nw_no()
def x_nw_aff_walk(+vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>, +wcnt: RaVec<U32>, +ivb: RaVec<U32>, +ha: U32,
  +fid: U32, +ar: U32, +t0d: Bool, +all_blks: List<&2, IrBlock>, blks: List<&2, IrBlock>, ops: List<&2, IrOp>,
  +acc: X64Aff) -> X64Aff:
  match blks ops:
    case Nil{} Nil{}: acc
    case Con{IrBlock{_, ops1, _}, t} Nil{}:
      x_nw_aff_walk(vd, c31, ao, wcnt, ivb, ha, fid, ar, t0d, all_blks, t, ops1, acc)
    case _ Con{IArrOp{_, aop, Con{a, Con{i, _}}}, ot}:
      acc1 = Bool.pick(X64Aff, x_nw_is_ha(vd, ao, ha, aop, a),
        x_nw_aff_merge(acc, x_nw_ev(10n, None{}, vd, c31, wcnt, ivb, fid, ar, t0d, all_blks, i)), acc)
      x_nw_aff_walk(vd, c31, ao, wcnt, ivb, ha, fid, ar, t0d, all_blks, blks, ot, acc1)
    case _ Con{_, ot}: x_nw_aff_walk(vd, c31, ao, wcnt, ivb, ha, fid, ar, t0d, all_blks, blks, ot, acc)
def x_nw_aff_fin(+pn: U32, res: X64Aff) -> X64Nw:
  match res:
    case X64Aff{1, _, _, _, _, mx, _}: X64Nw{5, mx, 0, 0}
    case X64Aff{2, pb, hpn, sh, cpre, mx, _}:
      +code = U32.or(pb, U32.or(U32.shln(hpn, 8n), U32.or(U32.shln(sh, 16n), U32.shln(cpre, 24n))))
      X64Nw{7, code, pn, mx}
    case _: X64Nw{0, 0, 0, 0}
def x_nw_is_dec1(+vd: Nat, +c31: RaVec<U32>, +pn: U32, md: Maybe<&2, IrOp>) -> Bool:
  match md:
    case Some{IBin{_, +bop, l, r}}: Bool.and(Bool.or(U32.is_eq(bop, 1), U32.is_eq(bop, 15)),
      Bool.and(U32.is_eq(l, pn), U32.is_eq(x_gu(vd, r, c31), 2)))
    case _: False{}
def x_nw_dec0_ok(+vd: Nat, +c31: RaVec<U32>, +wcnt: RaVec<U32>, +fid: U32, +all_blks: List<&2, IrBlock>,
  blks: List<&2, IrBlock>, seen: Bool) -> Bool:
  match blks:
    case Nil{}: seen
    case Con{IrBlock{_, _, TTailCall{tfid, args}}, t}:
      +is_s = U32.is_eq(tfid, fid)
      +q = x_unth(args, 0n)
      +ok = Bool.and(U32.is_eq(x_gu(vd, q, wcnt), 1), x_nw_is_dec1(vd, c31, 0, x_nw_find_def(q, all_blks, Nil{})))
      Bool.and(Bool.or(Bool.not(is_s), ok), x_nw_dec0_ok(vd, c31, wcnt, fid, all_blks, t, Bool.or(seen, is_s)))
    case Con{_, t}: x_nw_dec0_ok(vd, c31, wcnt, fid, all_blks, t, seen)
def x_nw_b0_exit(+vd: Nat, +c31: RaVec<U32>, blks: List<&2, IrBlock>) -> U32:
  match blks:
    case Con{IrBlock{0, +ops, TBr{+c, +tb, +fb}}, _}:
      Bool.pick(U32, U32.is_zero(c), U32.add(fb, 1),
        Bool.pick(U32, U32.is_eq(x_nw_hdr_cmp(vd, c31, c, 0, ops), 1), U32.add(tb, 1),
          Bool.pick(U32, U32.is_eq(x_nw_hdr_cmp(vd, c31, c, 1, ops), 1), U32.add(fb, 1), 0)))
    case _: 0
def x_nw_or_aff(cd: X64Nw, +ha: U32, +vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>, +fid: U32, +ar: U32, +t0d: Bool,
  +t0e: U32, +pn: U32, +blks: List<&2, IrBlock>) -> X64Nw:
  match cd:
    case X64Nw{0, _, _, _}:
      low_if(X64Nw, U32.is_le(b5k_list_len(IrBlock, blks), 160), _ => +wcnt = x_nw_wcnt_blks(vd, blks, RVEmpty{});
          +ex0 = x_nw_b0_exit(vd, c31, blks);
          +cd0 = Bool.and(Bool.not(t0d),
            Bool.and(U32.is_ne(ex0, 0), x_nw_dec0_ok(vd, c31, wcnt, fid, blks, blks, False{})));
          +ex_id = Bool.pick(U32, t0d, t0e, U32.sub(ex0, 1));
          +has_cd = Bool.and(Bool.or(t0d, cd0), (mb = x_nw_fb(blks, ex_id); x_un_mb(Bool, mb, _ => False{},
              _ => ops => _ => Bool.not(x_nw_blk_uses_ha(vd, ao, ha, ops)))));
          +pn1 = Bool.pick(U32, t0d, pn, 0);
          +ivb = x_nw_inner_ivs(vd, c31, wcnt, ar, blks, blks, RVEmpty{});
          x_nw_aff_fin(pn1, x_nw_aff_walk(vd, c31, ao, wcnt, ivb, ha, fid, ar, has_cd, blks, blks, Nil{},
              X64Aff{3, 0, 0, 0, 0, 0, 0})),
        _ => X64Nw{0, 0, 0, 0})
    case nw: nw
def x64_nw_fb(nw: X64Nw, +ha: U32, +vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>, +fid: U32, +ar: U32, +t0d: Bool,
  +t0e: U32, +pn: U32, +blks: List<&2, IrBlock>) -> X64Nw:
  X64Nw{+k0, a0, b0, o0} = nw
  low_if(X64Nw, U32.is_ne(k0, 0), _ => X64Nw{k0, a0, b0, o0},
    _ => +pr = x_nw_ha_walk(1, vd, c31, ao, ha, ar, 0, blks, blks, Nil{}, Nil{}, 0);
    +row = U32.sub(U32.shrn(pr, 16n), 1);
    +k1 = U32.sub(U32.and(pr, 65535), 1);
    +ok = Bool.and(Bool.and(U32.is_ne(pr, 0), U32.is_lt(pr, 4294967294)),
      Bool.and(U32.is_eq(x_nw_param_kind(vd, c31, fid, row, blks, blks, 0), 1),
        U32.is_eq(x_nw_param_kind(vd, c31, fid, k1, blks, blks, 0), 1)));
    +bm = Bool.pick(U32, ok, 0, x_nw_ha_walk(2, vd, c31, ao, ha, 0, 0, blks, blks, Nil{}, Nil{}, 0));
    +bok = Bool.and(U32.is_ne(bm, 0), U32.is_lt(bm, 4294967294));
    Bool.pick(X64Nw, ok, X64Nw{3, row, k1, 0}, Bool.pick(X64Nw, bok, X64Nw{5, U32.sub(bm, 1), 0, 0},
        x_nw_or_aff(Bool.pick(X64Nw, x_nw_cd_dec_ok(vd, c31, fid, 0, blks, False{}),
          x_nw_cd_fin(x_nw_cd_chk_blks(vd, c31, ao, ha, 0, blks, X64Nw{0, 0, 0, 0})), X64Nw{0, 0, 0, 0}), ha, vd,
            c31, ao, fid, ar, t0d, t0e, pn, blks))))
def x_nw_analyze_one(+ha: U32, +vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>, +fid: U32, +ar: U32, +t0d: Bool,
  +t0e: U32, +pn: U32, +blks: List<&2, IrBlock>) -> X64Nw:
  match ha:
    case 0: X64Nw{0, 0, 0, 0}
    case _:
      x64_nw_fb(x_nw_scan_params(U32.to_nat(ar), 0, vd, c31, ao, ha, fid, t0d, t0e, pn, blks), ha, vd, c31, ao, fid,
        ar, t0d, t0e, pn, blks)
def x_nw_cmp_mk(+mk: U32, +l_slow: U32, +add1: Bool, +acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +a1 = Bool.pick(List<&2, X64Inst>, U32.is_lt(mk, 16),
    Bool.pick(List<&2, X64Inst>, add1, em(XCmpRR{0, 1}, em(XAluRI{0, 1, 1}, em(XMovRR{1, mk}, acc))),
    em(XCmpRR{0, mk}, acc)), em(XCmpRR{0, 1}, x_eif(add1, XAluRI{0, 1, 1}, em(XLoad{1, 5, mk}, acc))))
  em(XJcc{7, l_slow}, a1)
def x_nw_emit_chk(+ctx: X64Ctx, +mk: U32, nw: X64Nw, +l_slow: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match nw:
    case X64Nw{+k, +pj, +pn, +off}:
      match k:
        case 2:
          x_nw_cmp_mk(mk, l_slow, False{},
            em(XMovRI32{0, pn}, x_nw_cmp_mk(mk, l_slow, False{}, x_ldv(ctx, 0, pj, acc))))
        case 3: x_nw_cmp_mk(mk, l_slow, False{}, em(XAluRR{0, 0, 1}, x_ldv(ctx, 1, pn, x_ldv(ctx, 0, pj, acc))))
        case 5: x_nw_cmp_mk(mk, l_slow, False{}, em(XMovRI32{0, pj}, acc))
        case 6:
          x_nw_cmp_mk(mk, l_slow, False{}, em(XMovRI32{0, U32.sub(pn, 1)}, em(XJcc{7, l_slow}, em(XCmpRI{0, pn},
            x_eif(U32.is_ne(off, 0), XShift{8, 0, off, False{}}, x_ldv(ctx, 0, pj, acc))))))
        case 7:
          +pb = U32.and(pj, 255)
          +hpn = U32.and(U32.shrn(pj, 8n), 255)
          +sh = U32.and(U32.shrn(pj, 16n), 15)
          +cpre = U32.and(U32.shrn(pj, 24n), 15)
          a1 = x_ldv(ctx, 0, pb, acc)
          a2 = x_wh(U32.is_eq(hpn, 2), a1, a => em(XJcc{4, l_slow}, em(XTestRR{0, 0}, a)))
          a3 = x_wh(U32.is_ge(hpn, 1), a2, a => em(XAluRI{1, 0, 1},
              em(XAluRR{0, 0, 1}, em(XJcc{4, l_slow}, em(XTestRR{1, 1}, x_ldv(ctx, 1, pn, a))))))
          a4 = x_eif(U32.is_ne(cpre, 0), XAluRI{0, 0, cpre}, a3)
          a5 = x_eif(U32.is_ne(sh, 0), XShift{8, 0, sh, False{}}, a4)
          a6 = x_eif(U32.is_ne(off, 0), XAluRI{0, 0, off}, a5)
          x_nw_cmp_mk(mk, l_slow, False{}, a6)
        case 0: acc
        case _:
          x_nw_cmp_mk(mk, l_slow, U32.is_eq(k, 4), x_eif(U32.is_ne(off, 0), XAluRI{0, 0, off},
            em(XAluRR{0, 0, 1}, x_ldv(ctx, 1, pn, x_ldv(ctx, 0, pj, acc)))))
def x_ctx_ver(nc: Bool, +off: U32, +mk1_ov: U32, nw0: Bool, nw1: Bool, nw2: Bool, ctx: X64Ctx) -> X64Ctx:
  X64Ctx{o2, rm, vd, sb, sd, mr, md, fr, ce, ho,
    X64Meta{il, hu, sc, nu, ao, X64Ha{h0, d0, m0, s0}, X64Ha{h1, d1, m1, s1}, X64Ha{h2, d2, m2, s2}, hax, _, _, cv, cm,
    r2, X64HMag{hm0, hr0, hm1, hr1, +t0c, t0t, t0e, t0d, hl}, bor}} = ctx
  +sh = Bool.pick(U32, U32.is_ne(t0c, 0), off, 0)
  nm1 = Bool.pick(U32, nw1, 65535, Bool.pick(U32, U32.is_ne(mk1_ov, 0), mk1_ov, m1))
  X64Ctx{o2, rm, vd, sb, sd, mr, md, fr, ce, ho,
    X64Meta{il, hu, sc, nu, ao, X64Ha{h0, d0, Bool.pick(U32, nw0, 65535, m0), s0}, X64Ha{h1, d1, nm1, s1},
    X64Ha{h2, d2, Bool.pick(U32, nw2, 65535, m2), s2}, hax, nc, off, cv, cm, r2,
    X64HMag{hm0, hr0, hm1, hr1, t0c, U32.add(t0t, sh), U32.add(t0e, sh), t0d, hl}, bor}}
def x_nw_is_ok(nw: X64Nw) -> Bool:
  X64Nw{k, _, _, _} = nw
  U32.is_ne(k, 0)
def x_fin_shared_ret(ctx: X64Ctx, st: X64Acc) -> X64Acc:
  match ctx st:
    case X64Ctx{_, _, _, _, _, _, _, _, ce, _,
      X64Meta{True{}, _, _, _, _, _, _, _, _, _, _, _, _, X64R2{csm, _, _, _, _, _, _}, _, _}} X64Acc{insts, lbl, cold}:
      X64Acc{x_wh(U32.is_ne(U32.and(csm, 8), 0), insts,
        a => em(XRet{}, x_push_pop_list(False{}, b5k_list_rev(U32, ce), em(XLabel{2147614717}, a)))), lbl, cold}
    case _ _: st
# General Counted Array<F32> Map & 2D Stencil Auto-Vectorizer (8-wide AVX1)
type V8ALd is Data:
  V8ALd{ap: U32, bp: U32, off: U32, dv: U32}
type V8AIOp is Data:
  V8AIOp{d: U32, bop: U32, l: U32, lc: U32, r: U32, rc: U32}
type V8Arr is Data:
  V8Arr{ok: Bool, fid: U32, name: String, ar: U32, nregs: U32, hdr_id: U32, rem_v: U32, idx_p: U32, lds: List<&2,
    V8ALd>, out_pb: U32, out_off: U32, out_val: U32, invs: List<&2, U32>, fops: List<&2, IrOp>, iops: List<&2, V8AIOp>}
type V8AScan is Data:
  V8AScan{ok: Bool, aff: RaVec<U32>, amap: RaVec<U32>, alast: RaVec<U32>, lds: List<&2, V8ALd>, nld: U32, out_p: U32,
    out_bp: U32, out_off: U32, out_v: U32, nf: U32, fops: List<&2, IrOp>, inv_v: RaVec<Bool>, iops: List<&2, V8AIOp>}
def v8a_no() -> V8Arr: V8Arr{False{}, 0, "", 0, 0, 0, 0, 0, Nil{}, 0, 0, 0, Nil{}, Nil{}, Nil{}}
def va_pa(+bp: U32, +off: U32) -> U32: U32.add(1, U32.or(U32.shln(bp, 8n), U32.and(U32.add(off, 16), 31)))
def va_ao(+vd: Nat, +ip: U32, +aff: RaVec<U32>, +v: U32) -> U32:
  Bool.pick(U32, U32.is_eq(v, ip), va_pa(0, 0), x_gu(vd, v, aff))
def v8a_orig_arr(+vd: Nat, +ar: U32, +amap: RaVec<U32>, +v: U32) -> U32:
  +m = x_gu(vd, v, amap)
  Bool.pick(U32, U32.is_ne(m, 0), U32.sub(m, 1), Bool.pick(U32, Bool.and(U32.is_gt(v, 0), U32.is_lt(v, ar)), v, 0))
def v8a_find_ip(+vd: Nat, +c31: RaVec<U32>, +ar: U32, ops: List<&2, IrOp>) -> U32 & U32:
  match ops:
    case Nil{}: (0, 0)
    case Con{IBin{+d, 0, +l, +r}, t}:
      +lr = Bool.and(U32.is_gt(l, 0), Bool.and(U32.is_lt(l, ar), U32.is_eq(x_gu(vd, r, c31), 2)))
      +rl = Bool.and(U32.is_gt(r, 0), Bool.and(U32.is_lt(r, ar), U32.is_eq(x_gu(vd, l, c31), 2)))
      Bool.pick(U32 & U32, Bool.or(lr, rl), (Bool.pick(U32, lr, l, r), d), v8a_find_ip(vd, c31, ar, t))
    case Con{_, t}: v8a_find_ip(vd, c31, ar, t)
def v8a_is_ctl(+vd: Nat, +pdec: U32, +ip: U32, +in0: U32, +aff: RaVec<U32>, +alast: RaVec<U32>, +v: U32) -> Bool:
  Bool.or(U32.is_zero(v), Bool.or(U32.is_eq(v, pdec), Bool.or(U32.is_eq(v, ip), Bool.or(U32.is_eq(v, in0),
    Bool.or(U32.is_ne(x_gu(vd, v, aff), 0), U32.is_ne(x_gu(vd, v, alast), 0))))))
def v8a_is_inv(+vd: Nat, +c31: RaVec<U32>, +ar: U32, +defs: RaVec<Bool>, +is_in: Bool, +rem_v: U32, +ip: U32,
  +inv_v: RaVec<Bool>, +v: U32) -> Bool:
  +cv = x_gu(vd, v, c31)
  +nc = Bool.or(U32.is_zero(cv), U32.is_gt(cv, 2147483647))
  Bool.and(Bool.and(U32.is_ne(v, ip), U32.is_ne(v, rem_v)),
    Bool.or(x_gb(vd, v, inv_v), Bool.pick(Bool, is_in, Bool.and(nc, Bool.not(x_gb(vd, v, defs))),
      Bool.and(U32.is_gt(v, 0), U32.is_lt(v, ar)))))
def v8a_is_ivc(+vd: Nat, +c31: RaVec<U32>, +ar: U32, +defs: RaVec<Bool>, +is_in: Bool, +rem_v: U32, +ip: U32,
  +inv_v: RaVec<Bool>, +v: U32) -> Bool:
  +cv = x_gu(vd, v, c31)
  Bool.or(Bool.and(U32.is_ge(cv, 1), U32.is_le(cv, 2147483647)),
    v8a_is_inv(vd, c31, ar, defs, is_in, rem_v, ip, inv_v, v))
def va_sc(+vd: Nat, +c31: RaVec<U32>, +ar: U32, +defs: RaVec<Bool>, +is_in: Bool, +rem_v: U32, +pdec: U32,
  +ip: U32, +in0: U32, ops: List<&2, IrOp>, st: V8AScan) -> V8AScan:
  match ops st:
    case Nil{} _: st
    case _ V8AScan{False{}, _, _, _, _, _, _, _, _, _, _, _, _, _}: V8AScan{False{}, RVEmpty{}, RVEmpty{}, RVEmpty{},
      Nil{}, 0, 0, 0, 0, 0, 0, Nil{}, RVEmpty{}, Nil{}}
    case Con{IConst{_, _}, t} _: va_sc(vd, c31, ar, defs, is_in, rem_v, pdec, ip, in0, t, st)
    case Con{IBin{+d, +bop, +l, +r}, t} V8AScan{_, +aff, +amap, +alast, lds, nld, op, obp, oof, ov, +nf, +fops, +inv_v,
      +iops}:
      +is_dec = Bool.and(U32.is_eq(l, rem_v),
        Bool.and(Bool.or(U32.is_eq(bop, 1), U32.is_eq(bop, 15)),
          Bool.and(U32.is_eq(d, pdec), U32.is_eq(x_gu(vd, r, c31), 2))))
      +is_inc = Bool.and(U32.is_zero(bop), U32.is_eq(d, in0))
      +is_flt = Bool.and(U32.is_ge(bop, 10), U32.is_le(bop, 13))
      +pa = Bool.pick(U32, U32.is_zero(bop),
        (+aff_1 = aff; +inv_v_1 = inv_v; +l_1 = l; +r_1 = r; +al_1 = va_ao(vd, ip, aff_1,
          l_1); +ar0_1 = va_ao(vd, ip, aff_1, r_1); +cl_1 = x_gu(vd, l_1, c31); +cr_1 = x_gu(vd, r_1,
            c31); +inv_r_1 = v8a_is_inv(vd, c31, ar, defs, is_in, rem_v, ip, inv_v_1, r_1); +inv_l_1 = v8a_is_inv(vd,
              c31, ar, defs, is_in, rem_v, ip, inv_v_1, l_1); +p_lr = Bool.and(U32.is_eq(l_1, ip),
                inv_r_1); +p_rl = Bool.and(U32.is_eq(r_1, ip), inv_l_1); +c_lr = Bool.and(U32.is_ne(al_1, 0),
                  Bool.and(U32.is_ge(cr_1, 1), U32.is_le(cr_1, 16))); +c_rl = Bool.and(U32.is_ne(ar0_1, 0),
                    Bool.and(U32.is_ge(cl_1, 1), U32.is_le(cl_1, 16))); Bool.pick(U32, p_lr, va_pa(U32.add(r_1, 1), 0),
                      Bool.pick(U32, p_rl, va_pa(U32.add(l_1, 1), 0), Bool.pick(U32, c_lr,
                          va_pa(U32.shrn(U32.sub(al_1, 1), 8n),
                            U32.add(U32.sub(U32.and(U32.sub(al_1, 1), 31), 16), U32.sub(cr_1, 1))), Bool.pick(U32, c_rl,
                            va_pa(U32.shrn(U32.sub(ar0_1, 1), 8n),
                              U32.add(U32.sub(U32.and(U32.sub(ar0_1, 1), 31), 16), U32.sub(cl_1, 1))),
                              0))))), 0)
      +al = va_ao(vd, ip, aff, l)
      +ar0 = va_ao(vd, ip, aff, r)
      +cl = x_gu(vd, l, c31)
      +cr = x_gu(vd, r, c31)
      +ps = Bool.pick(U32, Bool.and(U32.is_eq(bop, 1),
        Bool.and(U32.is_ne(al, 0), Bool.and(U32.is_ge(cr, 1), U32.is_le(cr, 16)))),
        va_pa(U32.shrn(U32.sub(al, 1), 8n), U32.sub(U32.sub(U32.and(U32.sub(al, 1), 31), 16), U32.sub(cr, 1))), 0)
      +paff0 = Bool.pick(U32, U32.is_ne(pa, 0), pa, ps)
      +inv_l = v8a_is_inv(vd, c31, ar, defs, is_in, rem_v, ip, inv_v, l)
      +inv_r = v8a_is_inv(vd, c31, ar, defs, is_in, rem_v, ip, inv_v, r)
      +ai_lr = Bool.and(U32.is_zero(paff0),
        Bool.and(Bool.or(U32.is_zero(bop), U32.is_eq(bop, 1)),
          Bool.and(U32.is_ne(al, 0), Bool.and(U32.is_ne(U32.shrn(U32.sub(al, 1), 8n), 0), inv_r))))
      +ai_rl = Bool.and(U32.is_zero(paff0),
        Bool.and(U32.is_zero(bop),
          Bool.and(U32.is_ne(ar0, 0), Bool.and(U32.is_ne(U32.shrn(U32.sub(ar0, 1), 8n), 0), inv_l))))
      +is_ai = Bool.or(ai_lr, ai_rl)
      +ai_a = Bool.pick(U32, ai_lr, al, ar0)
      +ai_bp = U32.sub(U32.shrn(U32.sub(ai_a, 1), 8n), 1)
      +ai_iv = Bool.pick(U32, ai_lr, r, l)
      +paff = Bool.pick(U32, is_ai, va_pa(U32.add(d, 1), U32.sub(U32.and(U32.sub(ai_a, 1), 31), 16)), paff0)
      +is_iop_op = Bool.or(U32.is_le(bop, 2), U32.is_eq(bop, 8))
      +is_iinv = Bool.and(Bool.not(Bool.or(is_dec, Bool.or(is_inc, U32.is_ne(paff, 0)))),
        Bool.and(is_iop_op, Bool.and(U32.is_zero(al), Bool.and(U32.is_zero(ar0),
        Bool.and(v8a_is_ivc(vd, c31, ar, defs, is_in, rem_v, ip, inv_v, l),
          v8a_is_ivc(vd, c31, ar, defs, is_in, rem_v, ip, inv_v, r))))))
      +add_iop = Bool.or(is_ai, is_iinv)
      +niop = Bool.pick(V8AIOp, is_ai, V8AIOp{d, bop, ai_bp, 0, ai_iv, 0}, V8AIOp{d, bop, l, cl, r, cr})
      +fok = Bool.and(is_flt, Bool.and(Bool.not(v8a_is_ctl(vd, pdec, ip, in0, aff, alast, l)),
        Bool.not(v8a_is_ctl(vd, pdec, ip, in0, aff, alast, r))))
      va_sc(vd, c31, ar, defs, is_in, rem_v, pdec, ip, in0, t,
        V8AScan{Bool.or(is_dec, Bool.or(is_inc, Bool.or(U32.is_ne(paff, 0), Bool.or(is_iinv, fok)))),
          Bool.pick(RaVec<U32>, U32.is_ne(paff, 0), x_su(vd, d, paff, aff), aff), amap, alast, lds, nld, op, obp, oof,
            ov,
          Bool.pick(U32, fok, U32.add(nf, 1), nf), Bool.pick(List<&2, IrOp>, fok, Con{IBin{d, bop, l, r}, fops}, fops),
          Bool.pick(RaVec<Bool>, add_iop, x_sb(vd, d, inv_v), inv_v),
            Bool.pick(List<&2, V8AIOp>, add_iop, Con{niop, iops}, iops)})
    case Con{IArrOp{Con{+a1, Con{+x0, Nil{}}}, 72, Con{+a, Con{+iv, Nil{}}}}, t} V8AScan{_, +aff, +amap, +alast, lds,
      +nld, op, obp, oof, ov, nf, fops, inv_v, iops}:
      +ap = v8a_orig_arr(vd, ar, amap, a)
      +av = va_ao(vd, ip, aff, iv)
      +ok = Bool.and(U32.is_ne(ap, 0), Bool.and(U32.is_ne(av, 0), U32.is_lt(nld, 6)))
      va_sc(vd, c31, ar, defs, is_in, rem_v, pdec, ip, in0, t,
        V8AScan{ok, aff, x_su(vd, a1, U32.add(ap, 1), amap), x_su(vd, ap, a1, alast),
          Con{V8ALd{ap, U32.shrn(U32.sub(av, 1), 8n), U32.sub(U32.and(U32.sub(av, 1), 31), 16), x0}, lds},
            U32.add(nld, 1), op, obp, oof,
            ov, nf, fops, inv_v,
          iops})
    case Con{IArrOp{Con{+x0, Nil{}}, 78, Con{+a, Con{+iv, Nil{}}}}, t} V8AScan{_, +aff, +amap, +alast, lds, +nld, op,
      obp, oof, ov, nf, fops, inv_v, iops}:
      +ap = v8a_orig_arr(vd, ar, amap, a)
      +av = va_ao(vd, ip, aff, iv)
      +ok = Bool.and(U32.is_ne(ap, 0), Bool.and(U32.is_ne(av, 0), U32.is_lt(nld, 6)))
      va_sc(vd, c31, ar, defs, is_in, rem_v, pdec, ip, in0, t,
        V8AScan{ok, aff, amap, Bool.pick(RaVec<U32>, U32.is_zero(x_gu(vd, ap, alast)), x_su(vd, ap, ap, alast), alast),
          Con{V8ALd{ap, U32.shrn(U32.sub(av, 1), 8n), U32.sub(U32.and(U32.sub(av, 1), 31), 16), x0}, lds},
            U32.add(nld, 1), op, obp, oof,
            ov, nf, fops, inv_v,
          iops})
    case Con{IArrOp{Con{+o1, Nil{}}, +aop, Con{+o, Con{+iv, Con{+nv, Nil{}}}}}, t} V8AScan{_, +aff, +amap, +alast, lds,
      nld, +op0, _, _, _, nf, fops, inv_v, iops}:
      +op = v8a_orig_arr(vd, ar, amap, o)
      +av = va_ao(vd, ip, aff, iv)
      +ok = Bool.and(Bool.or(U32.is_eq(aop, 73), U32.is_eq(aop, 79)),
        Bool.and(U32.is_zero(op0), Bool.and(U32.is_ne(op, 0), U32.is_ne(av, 0))))
      va_sc(vd, c31, ar, defs, is_in, rem_v, pdec, ip, in0, t,
        V8AScan{ok, aff, x_su(vd, o1, U32.add(op, 1), amap), x_su(vd, op, o1, alast), lds, nld,
          op, U32.shrn(U32.sub(av, 1), 8n), U32.sub(U32.and(U32.sub(av, 1), 31), 16), nv, nf, fops, inv_v, iops})
    case Con{IFlt{d, b}, t} V8AScan{_, aff, amap, alast, lds, nld, op, obp, oof, ov, nf, fops, inv_v, iops}:
      va_sc(vd, c31, ar, defs, is_in, rem_v, pdec, ip, in0, t,
        V8AScan{True{}, aff, amap, alast, lds, nld, op, obp, oof, ov, U32.add(nf, 1), Con{IFlt{d, b}, fops}, inv_v,
          iops})
    case Con{ICopy{d, +s}, t} V8AScan{_, +aff, +amap, +alast, lds, nld, op, obp, oof, ov, nf, fops, inv_v, iops}:
      va_sc(vd, c31, ar, defs, is_in, rem_v, pdec, ip, in0, t,
        V8AScan{Bool.not(v8a_is_ctl(vd, pdec, ip, in0, aff, alast, s)), aff, amap, alast, lds, nld, op, obp, oof,
          ov, nf, Con{ICopy{d, s}, fops}, inv_v, iops})
    case Con{IUn{d, +uop, +s}, t} V8AScan{_, +aff, +amap, +alast, lds, nld, op, obp, oof, ov, nf, fops, inv_v, iops}:
      +ok = Bool.and(Bool.or(U32.is_eq(uop, 2), U32.is_eq(uop, 3)),
        Bool.not(v8a_is_ctl(vd, pdec, ip, in0, aff, alast, s)))
      va_sc(vd, c31, ar, defs, is_in, rem_v, pdec, ip, in0, t,
        V8AScan{ok, aff, amap, alast, lds, nld, op, obp, oof, ov, U32.add(nf, 1), Con{IUn{d, uop, s}, fops}, inv_v,
          iops})
    case _ _: V8AScan{False{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, Nil{}, 0, 0, 0, 0, 0, 0, Nil{}, RVEmpty{}, Nil{}}
def v8a_core_uses(+v: U32, ops: List<&2, IrOp>) -> Bool:
  match ops:
    case Nil{}: False{}
    case Con{IBin{_, _, l, r}, t}: Bool.or(Bool.or(U32.is_eq(l, v), U32.is_eq(r, v)), v8a_core_uses(v, t))
    case Con{IUn{_, _, s}, t}: Bool.or(U32.is_eq(s, v), v8a_core_uses(v, t))
    case Con{ICopy{_, s}, t}: Bool.or(U32.is_eq(s, v), v8a_core_uses(v, t))
    case Con{IArrOp{_, _, args}, t}: Bool.or(b5k_chk_u32_mem(args, v), v8a_core_uses(v, t))
    case Con{_, t}: v8a_core_uses(v, t)
def v8a_alias_ok(+op: U32, +obp: U32, +oof: U32, lds: List<&2, V8ALd>) -> Bool:
  match lds:
    case Nil{}: True{}
    case Con{V8ALd{ap, bp, off, _}, t}:
      Bool.and(Bool.or(U32.is_ne(ap, op), Bool.and(U32.is_eq(bp, obp), U32.is_eq(off, oof))),
        v8a_alias_ok(op, obp, oof, t))
def v8a_chk_tf(+vd: Nat, +alast: RaVec<U32>, +fops: List<&2, IrOp>, +ov: U32, tf: List<&2, U32>, +ip: U32, +in0: U32,
  +idx: U32, +invs: List<&2, U32>) -> Bool & List<&2, U32>:
  match tf:
    case Nil{}: (True{}, b5k_list_rev(U32, invs))
    case Con{+a, t}:
      +is_i = U32.is_eq(idx, ip)
      +al = x_gu(vd, idx, alast)
      +is_a = U32.is_ne(al, 0)
      +ok = Bool.pick(Bool, is_i, U32.is_eq(a, in0), Bool.pick(Bool, is_a, U32.is_eq(a, al), U32.is_eq(a, idx)))
      +use_f = Bool.and(Bool.not(Bool.or(is_i, is_a)), Bool.or(U32.is_eq(idx, ov), v8a_core_uses(idx, fops)))
      +invs1 = Bool.pick(List<&2, U32>, use_f, Con{idx, invs}, invs)
      Bool.pick(Bool & List<&2, U32>, ok, v8a_chk_tf(vd, alast, fops, ov, t, ip, in0, U32.add(idx, 1), invs1),
        (False{}, Nil{}))
def va_fb(blks: List<&2, IrBlock>, +bid: U32) -> Maybe<&2, IrBlock>:
  match blks:
    case Nil{}: None{}
    case Con{IrBlock{+id, ops, term}, t}:
      Bool.pick(Maybe<&2, IrBlock>, U32.is_eq(id, bid), Some{IrBlock{id, ops, term}}, va_fb(t, bid))
def v8a_match_scan(+fid: U32, +name: String, +ar: U32, +nregs: U32, +vd: Nat, +ip: U32, +in0: U32, +tf: List<&2, U32>,
  sc: V8AScan) -> V8Arr:
  V8AScan{+sok, _, _, +alast, +lds_r, +nld, +op, +obp, +oof, +ov, +nf, +fops_r, _, +iops_r} = sc
  +lds = b5k_list_rev(V8ALd, lds_r)
  +fops = b5k_list_rev(IrOp, fops_r)
  +iops = b5k_list_rev(V8AIOp, iops_r)
  +ok1 = Bool.and(sok, Bool.and(U32.is_ge(nf, 1), Bool.and(U32.is_ge(nld, 1), Bool.and(U32.is_ne(op, 0),
    Bool.and(U32.is_le(b5k_list_len(V8AIOp, iops), 16), v8a_alias_ok(op, obp, oof, lds))))))
  low_if(V8Arr, ok1, _ => ra_un_pair(Bool, List<&2, U32>, V8Arr, v8a_chk_tf(vd, alast, fops, ov, tf, ip, in0, 1, Nil{}),
    tok => +invs => V8Arr{Bool.and(tok, U32.is_le(b5k_u32_list_len(invs), 8)), fid, name, ar, nregs, 0, 0, ip, lds,
      U32.or(op, U32.shln(obp, 8n)), oof, ov, invs, fops, iops}), _ => v8a_no())
def v8a_match_step(+fid: U32, +name: String, +ar: U32, +nregs: U32, +vd: Nat, +c31: RaVec<U32>, mb: Maybe<&2,
  IrBlock>) -> V8Arr:
  match mb:
    case Some{IrBlock{_, +sops, TTailCall{+tfid, Con{+pdec, +tf}}}}:
      +ok0 = Bool.and(U32.is_eq(tfid, fid), U32.is_eq(b5k_u32_list_len(tf), U32.sub(ar, 1)))
      low_if(V8Arr, ok0, _ => ra_un_pair(U32, U32, V8Arr, v8a_find_ip(vd, c31, ar, sops),
          ip_ => in0_ => (+ip = ip_; +in0 = in0_;
            low_if(V8Arr, U32.is_ne(ip, 0), _ => v8a_match_scan(fid, name, ar, nregs, vd, ip, in0, tf,
                va_sc(vd, c31, ar, RVEmpty{}, False{}, 0, pdec, ip, in0, sops,
                  V8AScan{True{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, Nil{}, 0, 0, 0, 0, 0, 0, Nil{}, RVEmpty{}, Nil{}})),
              _ => v8a_no()))),
        _ => v8a_no())
    case _: v8a_no()
def v8a_match_b0(+fid: U32, +name: String, +ar: U32, +nregs: U32, +vd: Nat, +c31: RaVec<U32>, +blks: List<&2,
  IrBlock>) -> V8Arr:
  match blks:
    case Con{IrBlock{0, Nil{}, TBr{0, +tb, _}}, _}: v8a_match_step(fid, name, ar, nregs, vd, c31, va_fb(blks, tb))
    case Con{IrBlock{0, Con{IConst{+zr, 0}, Con{ICmp{+cr, 0, 0, +zr2}, Nil{}}}, TBr{+c, _, +fb}}, _}:
      Bool.pick(V8Arr, Bool.and(U32.is_eq(zr, zr2), U32.is_eq(cr, c)),
        v8a_match_step(fid, name, ar, nregs, vd, c31, va_fb(blks, fb)), v8a_no())
    case Con{IrBlock{0, Con{ICmp{+cr, 0, 0, +zr}, Nil{}}, TBr{+c, _, +fb}}, _}:
      Bool.pick(V8Arr, Bool.and(U32.is_eq(x_gu(vd, zr, c31), 1), U32.is_eq(cr, c)),
        v8a_match_step(fid, name, ar, nregs, vd, c31, va_fb(blks, fb)), v8a_no())
    case _: v8a_no()
def v8a_split_phis(rev: List<&2, IrOp>, phis: List<&2, IrOp>) -> List<&2, IrOp> & List<&2, IrOp>:
  match rev:
    case Con{ICopy{d, s}, t}: v8a_split_phis(t, Con{ICopy{d, s}, phis})
    case _: (b5k_list_rev(IrOp, rev), phis)
def v8a_core_defs(+vd: Nat, ops: List<&2, IrOp>, m: RaVec<Bool>) -> RaVec<Bool>:
  match ops:
    case Nil{}: m
    case Con{IConst{d, _}, t}: v8a_core_defs(vd, t, x_sb(vd, d, m))
    case Con{IFlt{d, _}, t}: v8a_core_defs(vd, t, x_sb(vd, d, m))
    case Con{IBin{d, _, _, _}, t}: v8a_core_defs(vd, t, x_sb(vd, d, m))
    case Con{IUn{d, _, _}, t}: v8a_core_defs(vd, t, x_sb(vd, d, m))
    case Con{ICopy{d, _}, t}: v8a_core_defs(vd, t, x_sb(vd, d, m))
    case Con{IArrOp{ds, _, _}, t}: v8a_core_defs(vd, t, ra_vec_set_all(Bool, vd, True{}, ds, m))
    case Con{_, t}: v8a_core_defs(vd, t, m)
def v8a_in_find_dec(+vd: Nat, +c31: RaVec<U32>, +rem_v: U32, ops: List<&2, IrOp>) -> U32:
  match ops:
    case Nil{}: 0
    case Con{IBin{d, +bop, +l, +r}, t}:
      Bool.pick(U32, Bool.and(U32.is_eq(l, rem_v),
        Bool.and(Bool.or(U32.is_eq(bop, 1), U32.is_eq(bop, 15)), U32.is_eq(x_gu(vd, r, c31), 2))), U32.add(d, 1),
          v8a_in_find_dec(vd, c31, rem_v, t))
    case Con{_, t}: v8a_in_find_dec(vd, c31, rem_v, t)
def v8a_in_find_ip(+vd: Nat, +c31: RaVec<U32>, +defs: RaVec<Bool>, ops: List<&2, IrOp>) -> U32 & U32:
  match ops:
    case Nil{}: (0, 0)
    case Con{IBin{+d, 0, +l, +r}, t}:
      +lr = Bool.and(Bool.not(x_gb(vd, l, defs)), U32.is_eq(x_gu(vd, r, c31), 2))
      +rl = Bool.and(Bool.not(x_gb(vd, r, defs)), U32.is_eq(x_gu(vd, l, c31), 2))
      Bool.pick(U32 & U32, Bool.or(lr, rl), (Bool.pick(U32, lr, l, r), d), v8a_in_find_ip(vd, c31, defs, t))
    case Con{_, t}: v8a_in_find_ip(vd, c31, defs, t)
def va_bao(+vd: Nat, +ar: U32, ops: List<&2, IrOp>, +ao: RaVec<U32>) -> RaVec<U32>:
  match ops:
    case Nil{}: ao
    case Con{ICopy{+d, +s}, t}:
      +os = v8a_orig_arr(vd, ar, ao, s)
      va_bao(vd, ar, t,
        Bool.pick(RaVec<U32>, Bool.and(U32.is_ne(os, 0), U32.is_ge(d, ar)), x_su(vd, d, U32.add(os, 1), ao), ao))
    case Con{IArrOp{Con{+d, _}, +op, Con{+a, _}}, t}:
      +oa = v8a_orig_arr(vd, ar, ao, a)
      +is_a = Bool.or(U32.is_eq(op, 72), Bool.or(U32.is_eq(op, 73), U32.is_eq(op, 79)))
      va_bao(vd, ar, t,
        Bool.pick(RaVec<U32>, Bool.and(is_a, Bool.and(U32.is_ne(oa, 0), U32.is_ge(d, ar))),
          x_su(vd, d, U32.add(oa, 1), ao), ao))
    case Con{_, t}: va_bao(vd, ar, t, ao)
def v8a_build_ao(+vd: Nat, +ar: U32, blks: List<&2, IrBlock>, ao: RaVec<U32>) -> RaVec<U32>:
  match blks:
    case Nil{}: ao
    case Con{IrBlock{_, ops, _}, t}: v8a_build_ao(vd, ar, t, va_bao(vd, ar, ops, ao))
type V8APhi is Data:
  V8APhi{ok: Bool, got_r: Bool, got_i: Bool, tmps: RaVec<U32>}
def v8a_chk_phis(+vd: Nat, +ar: U32, +rem_v: U32, +pdec: U32, +ip: U32, +in0: U32, +amap: RaVec<U32>,
  +core: List<&2, IrOp>, phis: List<&2, IrOp>, st: V8APhi) -> V8APhi:
  match phis st:
    case Nil{} _: st
    case _ V8APhi{False{}, _, _, _}: V8APhi{False{}, False{}, False{}, RVEmpty{}}
    case Con{ICopy{+d, +s}, t} V8APhi{_, +gr, +gi, +tmps}:
      +ts = x_gu(vd, s, tmps)
      +rs = Bool.pick(U32, U32.is_ne(ts, 0), U32.sub(ts, 1), s)
      +oa_r = v8a_orig_arr(vd, ar, amap, rs)
      +oa_d = v8a_orig_arr(vd, ar, amap, d)
      +is_r = Bool.and(U32.is_eq(d, rem_v), U32.is_eq(rs, pdec))
      +is_i = Bool.and(U32.is_eq(d, ip), U32.is_eq(rs, in0))
      +is_a = Bool.or(U32.is_eq(d, rs), Bool.and(U32.is_ne(oa_r, 0), U32.is_eq(oa_d, oa_r)))
      +is_tmp = Bool.and(Bool.not(is_r), Bool.and(Bool.not(is_i), Bool.not(is_a)))
      +tmp_ok = Bool.and(is_tmp, Bool.not(v8a_core_uses(d, core)))
      v8a_chk_phis(vd, ar, rem_v, pdec, ip, in0, amap, core, t,
        V8APhi{Bool.or(is_r, Bool.or(is_i, Bool.or(is_a, tmp_ok))),
          Bool.or(gr, is_r), Bool.or(gi, is_i), Bool.pick(RaVec<U32>, tmp_ok, x_su(vd, d, U32.add(rs, 1), tmps), tmps)})
    case _ _: V8APhi{False{}, False{}, False{}, RVEmpty{}}
def v8a_add_inv(+vd: Nat, +defs: RaVec<Bool>, +v: U32, +invs: List<&2, U32>) -> List<&2, U32>:
  Bool.pick(List<&2, U32>, Bool.and(Bool.not(x_gb(vd, v, defs)), Bool.not(b5k_chk_u32_mem(invs, v))), Con{v, invs},
    invs)
def v8a_in_invs(+vd: Nat, +defs: RaVec<Bool>, fops: List<&2, IrOp>, invs: List<&2, U32>) -> List<&2, U32>:
  match fops:
    case Nil{}: b5k_list_rev(U32, invs)
    case Con{IBin{_, _, l, r}, t}: v8a_in_invs(vd, defs, t, v8a_add_inv(vd, defs, r, v8a_add_inv(vd, defs, l, invs)))
    case Con{IUn{_, _, s}, t}: v8a_in_invs(vd, defs, t, v8a_add_inv(vd, defs, s, invs))
    case Con{ICopy{_, s}, t}: v8a_in_invs(vd, defs, t, v8a_add_inv(vd, defs, s, invs))
    case Con{_, t}: v8a_in_invs(vd, defs, t, invs)
def v8a_phi_ok(p: V8APhi) -> Bool:
  match p:
    case V8APhi{pok, gr, gi, _}: Bool.and(pok, Bool.and(gr, gi))
def v8a_in_fin(+fid: U32, +name: String, +ar: U32, +nregs: U32, +vd: Nat, +hid: U32, +rem_v: U32, +pdec: U32, +ip: U32,
  +in0: U32, +defs: RaVec<Bool>, +core: List<&2, IrOp>, +phis: List<&2, IrOp>, sc: V8AScan) -> V8Arr:
  V8AScan{+sok, _, +amap, _, +lds_r, +nld, +op, +obp, +oof, +ov, +nf, +fops_r, _, +iops_r} = sc
  +lds = b5k_list_rev(V8ALd, lds_r)
  +fops = b5k_list_rev(IrOp, fops_r)
  +iops = b5k_list_rev(V8AIOp, iops_r)
  +pok = v8a_phi_ok(v8a_chk_phis(vd, ar, rem_v, pdec, ip, in0, amap, core, phis,
    V8APhi{True{}, False{}, False{}, RVEmpty{}}))
  +invs = v8a_in_invs(vd, defs, fops, v8a_add_inv(vd, defs, ov, Nil{}))
  +ok = Bool.and(sok,
    Bool.and(pok,
      Bool.and(U32.is_ge(nf, 1),
        Bool.and(U32.is_ge(nld, 1), Bool.and(U32.is_ne(op, 0), Bool.and(U32.is_le(b5k_list_len(V8AIOp, iops), 16),
    Bool.and(v8a_alias_ok(op, obp, oof, lds), U32.is_le(b5k_u32_list_len(invs), 8))))))))
  V8Arr{ok, fid, name, ar, nregs, hid, rem_v, ip, lds, U32.or(op, U32.shln(obp, 8n)), oof, ov, invs, fops, iops}
def v8a_in_ok(va: V8Arr) -> Bool:
  match va:
    case V8Arr{True{}, _, _, _, _, _, _, _, _, _, _, _, _, _, _}: True{}
    case _: False{}
def v8a_match_inner_go(+fid: U32, +name: String, +ar: U32, +nregs: U32, +vd: Nat, +c31: RaVec<U32>, +ao: RaVec<U32>,
  +all_blks: List<&2, IrBlock>, blks: List<&2, IrBlock>) -> V8Arr:
  match blks:
    case Nil{}: v8a_no()
    case Con{IrBlock{+sid, +sops, TJmp{+hid}}, t}:
      +r1 = low_if(U32, U32.is_gt(hid, 0), _ => x_nw_hdr_cnt(vd, c31, sid, va_fb(all_blks, hid)), _ => 0)
      +r = low_if(V8Arr, U32.is_ne(r1, 0),
        _ => ra_un_pair(List<&2, IrOp>, List<&2, IrOp>, V8Arr, v8a_split_phis(b5k_list_rev(IrOp, sops), Nil{}),
          core => phis => (+hid_1 = hid; +rem_v = U32.sub(r1,
            1); +core_1 = core; +phis_1 = phis; +defs = v8a_core_defs(vd,
            core_1, RVEmpty{}); +pd1 = v8a_in_find_dec(vd, c31, rem_v, core_1); low_if(V8Arr, U32.is_ne(pd1, 0),
              _ => ra_un_pair(U32, U32, V8Arr, v8a_in_find_ip(vd, c31, defs, core_1),
                ip_ => in0_ => (+ip = ip_; +in0 = in0_; low_if(V8Arr, Bool.and(U32.is_ne(ip, 0), U32.is_ne(ip, rem_v)),
                  _ => v8a_in_fin(fid, name, ar, nregs, vd, hid_1, rem_v, U32.sub(pd1, 1), ip, in0, defs, core_1,
                    phis_1,
                    va_sc(vd, c31, ar, defs, True{}, rem_v, U32.sub(pd1, 1), ip, in0, core_1,
                      V8AScan{True{}, RVEmpty{}, ao, RVEmpty{}, Nil{}, 0, 0, 0, 0, 0, 0, Nil{}, RVEmpty{}, Nil{}})),
                        _ => v8a_no()))), _ => v8a_no()))),
        _ => v8a_no())
      low_if(V8Arr, v8a_in_ok(r), _ => r, _ => v8a_match_inner_go(fid, name, ar, nregs, vd, c31, ao, all_blks, t))
    case Con{_, t}: v8a_match_inner_go(fid, name, ar, nregs, vd, c31, ao, all_blks, t)
def v8a_match_any(+fid: U32, +name: String, +ar: U32, +nregs: U32, +vd: Nat, +c31: RaVec<U32>, +blks: List<&2,
  IrBlock>) -> V8Arr:
  +r0 = v8a_match_b0(fid, name, ar, nregs, vd, c31, blks)
  low_if(V8Arr, v8a_in_ok(r0), _ => r0, _ => v8a_match_inner_go(fid, name, ar, nregs, vd, c31,
      v8a_build_ao(vd, ar, blks, v8a_build_ao(vd, ar, blks, RVEmpty{})), blks, blks))
def v8a_ha_of(+p: U32, +h0: U32, +v0: U32, +h1: U32, +v1: U32, +h2: U32, +v2: U32) -> U32:
  +t = U32.add(p, 1)
  Bool.pick(U32, U32.is_eq(h0, t), v0, Bool.pick(U32, U32.is_eq(h1, t), v1, Bool.pick(U32, U32.is_eq(h2, t), v2, 0)))
def v8a_lds_hoisted(+h0: U32, +d0: U32, +m0: U32, +h1: U32, +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32,
  lds: List<&2, V8ALd>) -> Bool:
  match lds:
    case Nil{}: True{}
    case Con{V8ALd{+ap, _, _, _}, t}:
      Bool.and(Bool.and(U32.is_ne(v8a_ha_of(ap, h0, d0, h1, d1, h2, d2), 0),
        U32.is_ne(v8a_ha_of(ap, h0, m0, h1, m1, h2, m2), 0)), v8a_lds_hoisted(h0, d0, m0, h1, d1, m1, h2, d2, m2, t))
def v8a_inv_io(+is_ld: Bool, +ctx: X64Ctx, invs: List<&2, U32>, +m: U32, +acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match invs:
    case Nil{}: acc
    case Con{+p, t}:
      +off = U32.mul(m, 4)
      a1 = Bool.pick(List<&2, X64Inst>, is_ld, x_stx(ctx, p, 0, em(XXmmLoad{0, 4, off}, acc)),
        em(XXmmStore{4, off, 32}, x_ldx(ctx, 0, p, acc)))
      v8a_inv_io(is_ld, ctx, t, U32.add(m, 1), a1)
def v8a_ld_iv(+ctx: X64Ctx, +vd: Nat, +imap: RaVec<U32>, +reg: U32, +v: U32, +cv: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  +sl = x_gu(vd, v, imap)
  x_ifi(Bool.and(U32.is_ge(cv, 1), U32.is_le(cv, 2147483647)), acc, a => em(XMovRI32{reg, U32.sub(cv, 1)}, a),
    a => x_ifi(U32.is_ne(sl, 0), a, a1 => em(XLoad{reg, 4, U32.sub(sl, 1)}, a1), a1 => x_ldv(ctx, reg, v, a1)))
def v8a_emit_iops(+ctx: X64Ctx, +vd: Nat, iops: List<&2, V8AIOp>, +k: U32, +imap: RaVec<U32>, acc: List<&2,
  X64Inst>) -> RaVec<U32> & List<&2, X64Inst>:
  match iops:
    case Nil{}: (imap, acc)
    case Con{V8AIOp{+d, +bop, +l, +lc, +r, +rc}, t}:
      +slot = U32.add(112, U32.mul(k, 8))
      +rreg = Bool.pick(U32, U32.is_eq(bop, 8), 1, 2)
      a0 = v8a_ld_iv(ctx, vd, imap, rreg, r, rc, v8a_ld_iv(ctx, vd, imap, 0, l, lc, acc))
      +op_i = Bool.pick(X64Inst, U32.is_zero(bop), XAluRR{0, 0, 2},
        Bool.pick(X64Inst, U32.is_eq(bop, 1), XAluRR{1, 0, 2},
        Bool.pick(X64Inst, U32.is_eq(bop, 2), XMul{0, 2}, XShift{8, 0, 0, True{}})))
      v8a_emit_iops(ctx, vd, t, U32.add(k, 1), x_su(vd, d, U32.add(slot, 1), imap),
        em(XStore{4, slot, 0}, em(op_i, a0)))
def v8a_emit_stream(+ctx: X64Ctx, +vd: Nat, +imap: RaVec<U32>, +ip: U32, +dp: U32, +mp: U32, +bp: U32, +off: U32,
  +slot: U32, +l_fail: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  a0 = x_ldv(ctx, 0, ip, acc)
  a1 = x_wh(U32.is_ne(bp, 0), a0, a => em(XAluRR{0, 0, 2}, v8a_ld_iv(ctx, vd, imap, 2, U32.sub(bp, 1), 0, a)))
  a2 = x_eif(U32.is_ne(off, 0), XAluRI{0, 0, off}, a1)
  a3 = em(XStore{4, slot, 0}, em(XAluRR{0, 2, 1}, em(XMovRR{2, 0},
    em(XShift{9, 0, 32, False{}}, em(XShift{8, 0, 32, False{}}, a2)))))
  a4 = em(XJcc{7, l_fail},
    em(XCmpRR{2, 0}, em(Bool.pick(X64Inst, U32.is_lt(mp, 16), XMovRR{0, mp}, XLoad{0, 5, mp}), a3)))
  em(XStore{4, slot, 0}, em(XAluRR{0, 0, 2}, em(Bool.pick(X64Inst, U32.is_lt(dp, 16), XMovRR{2, dp}, XLoad{2, 5, dp}),
        em(XShift{8, 0, 3, False{}}, em(XLoad{0, 4, slot}, a4)))))
def v8a_emit_streams(+ctx: X64Ctx, +vd: Nat, +imap: RaVec<U32>, +ip: U32, +h0: U32, +d0: U32, +m0: U32, +h1: U32,
  +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32, +l_fail: U32, lds: List<&2, V8ALd>, +k: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match lds:
    case Nil{}: acc
    case Con{V8ALd{+ap, +bp, +off, _}, t}:
      v8a_emit_streams(ctx, vd, imap, ip, h0, d0, m0, h1, d1, m1, h2, d2, m2, l_fail, t, U32.add(k, 1),
        v8a_emit_stream(ctx, vd, imap, ip, v8a_ha_of(ap, h0, d0, h1, d1, h2, d2),
          v8a_ha_of(ap, h0, m0, h1, m1, h2, m2), bp, off, U32.add(32, U32.mul(k, 8)), l_fail, acc))
def v8a_emit_caller_io(+ctx: X64Ctx, +vd: Nat, +sym: String, +rem_v: U32, +ip: U32, +lds: List<&2, V8ALd>,
  +dp_out: U32, +mp_out: U32, +obp: U32, +oof: U32, +invs: List<&2, U32>, +frame: U32, +h0: U32, +d0: U32, +m0: U32,
  +h1: U32, +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32, +lbl: U32, p: RaVec<U32> & List<&2, X64Inst>) -> X64Acc:
  (+imap, a_io) = p
  +l_fail = lbl
  +l_done = U32.add(lbl, 1)
  a0 = em(XAluRI{1, 1, 1}, em(XAluRI{5, 1, 4294967288}, x_ldv(ctx, 1, rem_v, a_io)))
  a1 = v8a_emit_stream(ctx, vd, imap, ip, dp_out, mp_out, obp, oof, 80, l_fail,
    v8a_emit_streams(ctx, vd, imap, ip, h0, d0, m0, h1, d1, m1, h2, d2, m2, l_fail, lds, 0, a0))
  a2 = v8a_inv_io(False{}, ctx, invs, 0, a1)
  a3 = em(XCallSym{sym}, em(XMovRR{1, 4}, em(XLoad{2, 4, 80},
    em(XShift{9, 7, 3, False{}}, x_ldv(ctx, 7, rem_v, em(XStore{4, 96, 7}, em(XStore{4, 88, 6}, a2)))))))
  a4 = em(XAddRsp{frame}, v8a_inv_io(True{}, ctx, invs, 0, em(XLoad{7, 4, 96}, em(XLoad{6, 4, 88}, a3))))
  a5 = x_stv(ctx, ip, 1, em(XAluRR{0, 1, 0}, x_ldv(ctx, 1, ip, em(XAluRI{5, 0, 4294967288}, x_ldv(ctx, 0, rem_v, a4)))))
  a6 = em(XLabel{l_done}, em(XAddRsp{frame}, em(XLabel{l_fail}, em(XJmp{l_done},
    x_stv(ctx, rem_v, 0, em(XAluRI{5, 0, 7}, x_ldv(ctx, 0, rem_v, a5)))))))
  X64Acc{a6, U32.add(lbl, 2), Nil{}}
def v8a_emit_caller_go(can: Bool, +ctx: X64Ctx, +sym: String, +rem_v: U32, +ip: U32, +lds: List<&2, V8ALd>,
  +dp_out: U32, +mp_out: U32, +obp: U32, +oof: U32, +invs: List<&2, U32>, +iops: List<&2, V8AIOp>, +h0: U32, +d0: U32,
  +m0: U32, +h1: U32, +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32, +lbl: U32, acc: List<&2, X64Inst>) -> X64Acc:
  match can:
    case False{}: X64Acc{acc, lbl, Nil{}}
    case True{}:
      +vd = x_vd(ctx)
      +frame = Bool.pick(U32, U32.is_zero(b5k_list_len(V8AIOp, iops)), 112, 256)
      a_sub = em(XSubRsp{frame}, em(XJcc{4, U32.add(lbl, 1)},
        em(XTestRR{0, 0}, em(XShift{9, 0, 3, False{}}, x_ldv(ctx, 0, rem_v, acc)))))
      v8a_emit_caller_io(ctx, vd, sym, rem_v, ip, lds, dp_out, mp_out, obp, oof, invs, frame, h0, d0,
        m0, h1, d1, m1, h2, d2, m2, lbl, v8a_emit_iops(ctx, vd, iops, 0, RVEmpty{}, a_sub))
def v8a_emit_caller(va: V8Arr, +ctx: X64Ctx, +sym: String, +h0: U32, +d0: U32, +m0: U32, +h1: U32, +d1: U32, +m1: U32,
  +h2: U32, +d2: U32, +m2: U32, +lbl: U32, acc: List<&2, X64Inst>) -> X64Acc:
  match va:
    case V8Arr{True{}, _, _, _, _, _, +rem_v, +ip, +lds, +opb, +oof, _, +invs, _, +iops}:
      +op = U32.and(opb, 255)
      +obp = U32.shrn(opb, 8n)
      +dp_out = v8a_ha_of(op, h0, d0, h1, d1, h2, d2)
      +mp_out = v8a_ha_of(op, h0, m0, h1, m1, h2, m2)
      +can = Bool.and(Bool.and(U32.is_ne(dp_out, 0), U32.is_ne(mp_out, 0)),
        v8a_lds_hoisted(h0, d0, m0, h1, d1, m1, h2, d2, m2, lds))
      v8a_emit_caller_go(can, ctx, sym, rem_v, ip, lds, dp_out, mp_out, obp, oof, invs, iops, h0, d0, m0, h1, d1, m1,
        h2, d2, m2, lbl, acc)
    case _: X64Acc{acc, lbl, Nil{}}
def v8a_splice_lbl(+hid: U32, +hook_rev: List<&2, X64Inst>, insts: List<&2, X64Inst>, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match insts:
    case Nil{}: b5k_list_rev(X64Inst, acc)
    case Con{XLabel{+id}, +t}:
      x_ifi(U32.is_eq(id, hid), acc,
        a => b5k_list_rev_go(X64Inst, a, b5k_list_app(X64Inst, hook_rev, Con{XLabel{id}, t})),
        a => v8a_splice_lbl(hid, hook_rev, t, Con{XLabel{id}, a}))
    case Con{h, t}: v8a_splice_lbl(hid, hook_rev, t, Con{h, acc})
def v8a_hdr_of(va: V8Arr) -> U32:
  match va:
    case V8Arr{True{}, _, _, _, _, hid, _, _, _, _, _, _, _, _, _}: hid
    case _: 0
def v8a_emit_inner_fin(has_in: Bool, +va: V8Arr, +vhid: U32, +vsym: String, +ctx: X64Ctx, +fn_map: RaVec<String>,
  +uc: RaVec<U32>, +blocks: List<&2, IrBlock>, +use_rdx: Bool, +m1sp: U32, +h0: U32, +d0: U32, +m0: U32, +h1: U32,
  +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32, st1: X64Acc) -> X64Acc:
  match has_in st1:
    case False{} X64Acc{insts1, +lbl1, cold1}:
      X64Acc{insts1, lbl1,
        x_acc_insts(x_emit_blocks(x_ctx_ver(False{}, 65536, 0, False{}, False{}, False{}, ctx), fn_map,
        uc, RVEmpty{}, RVEmpty{}, x_shift_blks(65536, blocks), 0n, X64Acc{cold1, lbl1, Nil{}}))}
    case True{} X64Acc{insts1, +lbl1, cold1}:
      (st = v8a_emit_caller(va, ctx, vsym, h0, d0, m0, h1, d1, m1, h2, d2, m2, lbl1, Nil{}); x_un_acc(X64Acc, st,
        hk => lbl1a_p => _ => (+lbl1a = lbl1a_p; insts2 = v8a_splice_lbl(vhid,
          x_eif(use_rdx, XLoad{2, 5, m1sp}, hk), insts1, Nil{}); X64Acc{insts2, lbl1a,
            x_acc_insts(x_emit_blocks(x_ctx_ver(False{}, 65536, 0, False{}, False{}, False{}, ctx), fn_map, uc,
              RVEmpty{}, RVEmpty{}, x_shift_blks(65536, blocks), 0n, X64Acc{cold1, lbl1a, Nil{}}))})))
def v8a_emit_entry(is_top: Bool, va: V8Arr, +ctx: X64Ctx, +vsym: String, +h0: U32, +d0: U32, +m0: U32, +h1: U32,
  +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32, +l0: U32, a_nw: List<&2, X64Inst>) -> X64Acc:
  match is_top:
    case True{}: v8a_emit_caller(va, ctx, vsym, h0, d0, m0, h1, d1, m1, h2, d2, m2, l0, a_nw)
    case False{}: X64Acc{a_nw, l0, Nil{}}
def v8a_emit_ver_blks(+va: V8Arr, +vhid: U32, +vsym: String, +ctx: X64Ctx, +fn_map: RaVec<String>, +uc: RaVec<U32>,
  +vd: Nat, +blocks: List<&2, IrBlock>, +use_rdx: Bool, +m1sp: U32, +ok0: Bool, +ok1: Bool, +ok2: Bool, +h0: U32,
  +d0: U32, +m0: U32, +h1: U32, +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32, c0: List<&2, X64Inst>,
  st_v8: X64Acc) -> X64Acc:
  X64Acc{a_v8, l_v8, _} = st_v8
  a_chk = x_eif(use_rdx, XLoad{2, 5, m1sp}, a_v8)
  v8a_emit_inner_fin(U32.is_ne(vhid, 0), va, vhid, vsym, ctx, fn_map, uc, blocks, use_rdx, m1sp, h0, d0, m0, h1, d1,
    m1, h2, d2, m2, x_emit_blocks(x_ctx_ver(True{}, 0, Bool.pick(U32, use_rdx, 2, 0), ok0, ok1, ok2, ctx), fn_map, uc,
      x_ru_go(x_baw(1, 0, blocks, Nil{}), ctx, vd, blocks), x_blk_preds(blocks), blocks, 0n, X64Acc{a_chk, l_v8, c0}))
def x_filter_ret(+want: Bool, blks: List<&2, IrBlock>) -> List<&2, IrBlock>:
  match blks:
    case Nil{}: Nil{}
    case Con{IrBlock{id, ops, TRet{r}}, t}:
      x_if1(List<&2, IrBlock>, List<&2, IrBlock>, want, x_filter_ret(want, t),
        rs => Con{IrBlock{id, ops, TRet{r}}, rs}, rs => rs)
    case Con{b, t}:
      x_if1(List<&2, IrBlock>, List<&2, IrBlock>, want, x_filter_ret(want, t), rs => rs, rs => Con{b, rs})
def x_order_ret_last(blks: List<&2, IrBlock>) -> List<&2, IrBlock>:
  match blks:
    case Nil{}: Nil{}
    case Con{b0, +t}: Con{b0, b5k_list_app(IrBlock, x_filter_ret(False{}, t), x_filter_ret(True{}, t))}
type X64Bulk is Data:
  X64Bulk{kind: U32, rem_p: U32, exit_b: U32, dst_p: U32, di_p: U32, src_p: U32, si_p: U32, val_c: Bool, val_v: U32}
type X64BkSt is Data:
  X64BkSt{ok: Bool, cmh: RaVec<Bool>, cmv: RaVec<U32>, cp: RaVec<U32>, inc: RaVec<U32>, dec_v: U32, ldc: U32,
    ldv: U32, ldda: U32, lda: U32, ldi: U32, stc: U32, stda: U32, sta: U32, sti: U32, stv: U32}
def x_bk_no() -> X64Bulk: X64Bulk{0, 0, 0, 0, 0, 0, 0, False{}, 0}
def x_bk_res(+vd: Nat, cp: RaVec<U32>, +v: U32) -> U32:
  +r = x_gu(vd, v, cp)
  Bool.pick(U32, U32.is_ne(r, 0), U32.sub(r, 1), v)
type X64BkC is Data:
  X64BkC{ok: Bool, val: U32}
def x_bk_cval(+vd: Nat, cmh: RaVec<Bool>, cmv: RaVec<U32>, c31: RaVec<U32>, +v: U32) -> X64BkC:
  low_if(X64BkC, x_gb(vd, v, cmh), _ => X64BkC{True{}, x_gu(vd, v, cmv)}, _ => (+r = x_gu(vd, v, c31);
    Bool.pick(X64BkC, Bool.and(U32.is_ne(r, 0), U32.is_ne(r, 4294967295)),
      X64BkC{True{}, U32.sub(r, 1)}, X64BkC{False{}, 0})))
def x_bk_is_c_go(c: X64BkC, want: U32) -> Bool:
  X64BkC{ok, val} = c
  Bool.and(ok, U32.is_eq(val, want))
def x_bk_is_c(+vd: Nat, cmh: RaVec<Bool>, cmv: RaVec<U32>, c31: RaVec<U32>, +v: U32, want: U32) -> Bool:
  x_bk_is_c_go(x_bk_cval(vd, cmh, cmv, c31, v), want)
def x_bk_loc_ok(+loc: U32) -> Bool: Bool.or(U32.is_eq(loc, 3), U32.is_ge(loc, 8))
def x_bk_scan(+vd: Nat, +ar: U32, +rem_p: U32, +c31: RaVec<U32>, ops: List<&2, IrOp>, st: X64BkSt) -> X64BkSt:
  match ops st:
    case Nil{} s: s
    case _ X64BkSt{False{}, cmh, cmv, cp, inc, dv, lc, lv, ldd, la, li, sc, sd, sa, si, sv}:
      X64BkSt{False{}, cmh, cmv, cp, inc, dv, lc, lv, ldd, la, li, sc, sd, sa, si, sv}
    case Con{IConst{+d, +v}, t} X64BkSt{_, cmh, cmv, cp, inc, dv, lc, lv, ldd, la, li, sc, sd, sa, si, sv}:
      x_bk_scan(vd, ar, rem_p, c31, t, X64BkSt{True{}, x_sb(vd, d, cmh), x_su(vd, d, v, cmv), cp, inc, dv, lc, lv,
        ldd, la, li, sc, sd, sa, si, sv})
    case Con{ICopy{+d, +s}, t} X64BkSt{_, cmh, cmv, +cp, inc, dv, lc, lv, ldd, la, li, sc, sd, sa, si, sv}:
      x_bk_scan(vd, ar, rem_p, c31, t, X64BkSt{True{}, cmh, cmv, x_su(vd, d, U32.add(x_bk_res(vd, cp, s), 1), cp),
        inc, dv, lc, lv, ldd, la, li, sc, sd, sa, si, sv})
    case Con{ISink{_}, t} s: x_bk_scan(vd, ar, rem_p, c31, t, s)
    case Con{IKeep{+d, +s}, t} X64BkSt{_, cmh, cmv, +cp, inc, dv, lc, lv, ldd, la, li, sc, sd, sa, si, sv}:
      x_bk_scan(vd, ar, rem_p, c31, t, X64BkSt{True{}, cmh, cmv, x_su(vd, d, U32.add(x_bk_res(vd, cp, s), 1), cp),
        inc, dv, lc, lv, ldd, la, li, sc, sd, sa, si, sv})
    case Con{IBin{+d, +bop, +l, +r}, t} X64BkSt{_, +cmh, +cmv, +cp, +inc, +dv, lc, lv, ldd, la, li, sc, sd, sa, si, sv}:
      +lr = x_bk_res(vd, cp, l)
      +is_dec = Bool.and(Bool.or(U32.is_eq(bop, 1), U32.is_eq(bop, 15)),
        Bool.and(U32.is_eq(lr, rem_p), x_bk_is_c(vd, cmh, cmv, c31, r, 1)))
      +is_inc = Bool.and(U32.is_zero(bop), Bool.and(U32.is_lt(lr, ar), x_bk_is_c(vd, cmh, cmv, c31, r, 1)))
      +is_r0 = Bool.and(U32.is_eq(bop, 16), x_bk_is_c(vd, cmh, cmv, c31, r, 0))
      +ok = Bool.or(is_dec, Bool.or(is_inc, is_r0))
      x_bk_scan(vd, ar, rem_p, c31, t, X64BkSt{ok, cmh, cmv,
        Bool.pick(RaVec<U32>, is_r0, x_su(vd, d, U32.add(lr, 1), cp), cp),
        Bool.pick(RaVec<U32>, is_inc, x_su(vd, d, U32.add(lr, 1), inc), inc),
        Bool.pick(U32, is_dec, U32.add(d, 1), dv), lc, lv, ldd, la, li, sc, sd, sa, si, sv})
    case Con{IArrOp{Con{+dv0, Nil{}}, 78, Con{+a, Con{+i, Nil{}}}}, t} X64BkSt{_, cmh, cmv, +cp, inc, dv, +lc, _, _, _,
      _, sc, sd, sa, si, sv}:
      x_bk_scan(vd, ar, rem_p, c31, t, X64BkSt{U32.is_zero(lc), cmh, cmv, cp, inc, dv, 1, dv0, 0,
        x_bk_res(vd, cp, a), x_bk_res(vd, cp, i), sc, sd, sa, si, sv})
    case Con{IArrOp{Con{+da0, Con{+dv0, Nil{}}}, 72, Con{+a, Con{+i, Nil{}}}}, t} X64BkSt{_, cmh, cmv, +cp, inc, dv,
      +lc, _, _, _, _, sc, sd, sa, si, sv}:
      +ar0 = x_bk_res(vd, cp, a)
      x_bk_scan(vd, ar, rem_p, c31, t, X64BkSt{U32.is_zero(lc), cmh, cmv, x_su(vd, da0, U32.add(ar0, 1), cp), inc,
        dv, 1, dv0, U32.add(da0, 1), ar0, x_bk_res(vd, cp, i), sc, sd, sa, si, sv})
    case Con{IArrOp{Con{+da0, Nil{}}, +aop, Con{+a, Con{+i, Con{+v, Nil{}}}}}, t} X64BkSt{_, cmh, cmv, +cp, inc, dv,
      lc, lv, ldd, la, li, +sc, _, _, _, _}:
      +ok = Bool.and(U32.is_zero(sc), Bool.or(U32.is_eq(aop, 73), U32.is_eq(aop, 79)))
      x_bk_scan(vd, ar, rem_p, c31, t, X64BkSt{ok, cmh, cmv, cp, inc, dv, lc, lv, ldd, la, li, 1, da0,
        x_bk_res(vd, cp, a), x_bk_res(vd, cp, i), x_bk_res(vd, cp, v)})
    case _ X64BkSt{_, cmh, cmv, cp, inc, dv, lc, lv, ldd, la, li, sc, sd, sa, si, sv}:
      X64BkSt{False{}, cmh, cmv, cp, inc, dv, lc, lv, ldd, la, li, sc, sd, sa, si, sv}
def x_bk_args_ok(+vd: Nat, +cp: RaVec<U32>, +inc: RaVec<U32>, +t0d: Bool, +rem_p: U32, +dec_v: U32, +dst_p: U32,
  +stda: U32, +di_p: U32, +is_cp: Bool, +src_p: U32, +ldda: U32, +si_p: U32, args: List<&2, U32>, +k: U32) -> Bool:
  match args:
    case Nil{}: True{}
    case Con{+a0, t}:
      +a = x_bk_res(vd, cp, a0)
      +ok = Bool.pick(Bool, U32.is_eq(k, rem_p),
        Bool.pick(Bool, t0d, U32.is_eq(a, rem_p), U32.is_eq(U32.add(a, 1), dec_v)),
        Bool.pick(Bool, U32.is_eq(k, dst_p), U32.is_eq(a, stda),
        Bool.pick(Bool, Bool.or(U32.is_eq(k, di_p), Bool.and(is_cp, U32.is_eq(k, si_p))),
          U32.is_eq(x_gu(vd, a, inc), U32.add(k, 1)),
        Bool.pick(Bool, Bool.and(is_cp, U32.is_eq(k, src_p)),
          Bool.or(U32.is_eq(a, src_p), U32.is_eq(U32.add(a, 1), ldda)),
        U32.is_eq(a, k)))))
      Bool.and(ok, x_bk_args_ok(vd, cp, inc, t0d, rem_p, dec_v, dst_p, stda, di_p, is_cp, src_p, ldda, si_p, t,
        U32.add(k, 1)))
def x_bk_uses_ok(+ctx: X64Ctx, +ar: U32, +rem_p: U32, +di_p: U32, +is_cp: Bool, +si_p: U32,
  vs: List<&2, U32>) -> Bool:
  match vs:
    case Nil{}: True{}
    case Con{+v, t}:
      +ok = Bool.or(U32.is_ge(v, ar), Bool.and(U32.is_ne(v, rem_p),
        Bool.and(U32.is_ne(v, di_p), Bool.and(Bool.or(Bool.not(is_cp), U32.is_ne(v, si_p)),
          x_bk_loc_ok(x_loc(ctx, v))))))
      Bool.and(ok, x_bk_uses_ok(ctx, ar, rem_p, di_p, is_cp, si_p, t))
def x_bk_ops_ok(+ctx: X64Ctx, +ar: U32, +rem_p: U32, +di_p: U32, +is_cp: Bool, +si_p: U32,
  ops: List<&2, IrOp>) -> Bool:
  match ops:
    case Nil{}: True{}
    case Con{op, t}:
      Bool.and(x_bk_uses_ok(ctx, ar, rem_p, di_p, is_cp, si_p, opt_op_uses_list(op)),
        x_bk_ops_ok(ctx, ar, rem_p, di_p, is_cp, si_p, t))
def x_bk_exit_ok(+ctx: X64Ctx, +ar: U32, +rem_p: U32, +di_p: U32, +is_cp: Bool, +si_p: U32,
  mb: Maybe<&2, IrBlock>) -> Bool:
  match mb:
    case Some{IrBlock{_, ops, TRet{rv}}}:
      Bool.and(x_bk_uses_ok(ctx, ar, rem_p, di_p, is_cp, si_p, [rv]),
        x_bk_ops_ok(ctx, ar, rem_p, di_p, is_cp, si_p, ops))
    case _: False{}
def x_bk_c_ok(c: X64BkC) -> Bool:
  X64BkC{ok, _} = c
  ok
def x_bk_c_v(c: X64BkC) -> U32:
  X64BkC{_, v} = c
  v
def x_bk_match_fin(+ctx: X64Ctx, +vd: Nat, +ar: U32, +c31: RaVec<U32>, +t0d: Bool, +rem_p: U32, +eb: U32, +h0: U32,
  +d0: U32, +m0: U32, +h1: U32, +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32, blks: List<&2, IrBlock>,
  targs: List<&2, U32>, st: X64BkSt) -> X64Bulk:
  X64BkSt{+ok, +cmh, +cmv, +cp, +inc, +dv, +lc, +lv, +ldd, +la, +li, +sc, +sd, +sa, +si, +sv} = st
  +is_fill = Bool.and(ok, Bool.and(U32.is_zero(lc), U32.is_eq(sc, 1)))
  +is_cp = Bool.and(ok, Bool.and(U32.is_eq(lc, 1), Bool.and(U32.is_eq(sc, 1), U32.is_eq(sv, lv))))
  +dst_ok = Bool.and(U32.is_lt(sa, ar), Bool.and(U32.is_lt(si, ar),
    Bool.and(U32.is_ne(v8a_ha_of(sa, h0, d0, h1, d1, h2, d2), 0),
      U32.is_ne(v8a_ha_of(sa, h0, m0, h1, m1, h2, m2), 0))))
  +src_ok = Bool.or(Bool.not(is_cp), Bool.and(U32.is_lt(la, ar), Bool.and(U32.is_lt(li, ar),
    Bool.and(U32.is_ne(v8a_ha_of(la, h0, d0, h1, d1, h2, d2), 0),
      U32.is_ne(v8a_ha_of(la, h0, m0, h1, m1, h2, m2), 0)))))
  +vc_p = x_bk_cval(vd, cmh, cmv, c31, sv)
  +vc_ok = x_bk_c_ok(vc_p)
  +vc_v = x_bk_c_v(vc_p)
  +val_ok = Bool.or(is_cp, Bool.or(vc_ok,
    Bool.and(U32.is_lt(sv, ar), Bool.and(U32.is_ne(sv, rem_p),
      Bool.and(U32.is_ne(sv, si), Bool.and(U32.is_ne(sv, sa), x_bk_loc_ok(x_loc(ctx, sv))))))))
  +locs_ok = Bool.and(x_bk_loc_ok(x_loc(ctx, rem_p)), Bool.and(x_bk_loc_ok(x_loc(ctx, si)),
    Bool.and(x_bk_loc_ok(v8a_ha_of(sa, h0, d0, h1, d1, h2, d2)),
      Bool.and(x_bk_loc_ok(v8a_ha_of(sa, h0, m0, h1, m1, h2, m2)),
        Bool.or(Bool.not(is_cp), Bool.and(x_bk_loc_ok(x_loc(ctx, li)),
          Bool.and(x_bk_loc_ok(v8a_ha_of(la, h0, d0, h1, d1, h2, d2)),
            x_bk_loc_ok(v8a_ha_of(la, h0, m0, h1, m1, h2, m2)))))))))
  +a_ok = Bool.and(Bool.and(Bool.or(is_fill, is_cp), Bool.and(dst_ok, Bool.and(src_ok,
    Bool.and(val_ok, locs_ok)))),
    Bool.and(x_bk_args_ok(vd, cp, inc, t0d, rem_p, dv, sa, sd, si, is_cp, la, ldd, li, targs, 0),
      x_bk_exit_ok(ctx, ar, rem_p, si, is_cp, li, x_nw_fb(blks, eb))))
  Bool.pick(X64Bulk, a_ok, X64Bulk{Bool.pick(U32, is_cp, 2, 1), rem_p, eb, sa, si, la, li,
    vc_ok, Bool.pick(U32, vc_ok, vc_v, sv)}, x_bk_no())
def x_bk_match_body(+ctx: X64Ctx, +vd: Nat, +fn_fid: U32, +ar: U32, +c31: RaVec<U32>, +t0d: Bool, +rem_p: U32,
  +eb: U32, +h0: U32, +d0: U32, +m0: U32, +h1: U32, +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32,
  +blks: List<&2, IrBlock>, mb: Maybe<&2, IrBlock>) -> X64Bulk:
  match mb:
    case Some{IrBlock{_, ops_b, TTailCall{+tfid, +targs}}}:
      low_if(X64Bulk, Bool.and(U32.is_eq(tfid, fn_fid), U32.is_eq(b5k_u32_list_len(targs), ar)),
        _ => x_bk_match_fin(ctx, vd, ar, c31, t0d, rem_p, eb, h0, d0, m0, h1, d1, m1, h2, d2, m2, blks, targs,
          x_bk_scan(vd, ar, rem_p, c31, ops_b, X64BkSt{True{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, 0, 0, 0, 0,
            0, 0, 0, 0, 0, 0, 0})),
        _ => x_bk_no())
    case _: x_bk_no()
def x_bk_match(+ctx: X64Ctx, +vd: Nat, +fn_fid: U32, +ar: U32, +c31: RaVec<U32>, +t0c: U32, +t0t: U32, +t0e: U32,
  +t0d: Bool, +h0: U32, +d0: U32, +m0: U32, +h1: U32, +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32,
  +blks: List<&2, IrBlock>) -> X64Bulk:
  low_if(X64Bulk, Bool.and(U32.is_ne(t0c, 0), U32.is_le(b5k_list_len(IrBlock, blks), 4)),
    _ => x_bk_match_body(ctx, vd, fn_fid, ar, c31, t0d, U32.sub(t0c, 1), t0e, h0, d0, m0, h1, d1, m1, h2, d2, m2,
      blks, x_nw_fb(blks, t0t)),
    _ => x_bk_no())
def x_bk_bnd(+ctx: X64Ctx, +rem_p: U32, +idx_p: U32, +mk: U32, +l_fail: U32, acc: List<&2, X64Inst>) -> List<&2,
  X64Inst>:
  a0 = em(XAluRI{0, 2, 1}, em(Bool.pick(X64Inst, U32.is_lt(mk, 16), XMovRR{2, mk}, XLoad{2, 5, mk}), acc))
  a1 = em(XJcc{7, l_fail}, em(XCmpRR{1, 2}, x_ldv(ctx, 1, rem_p, a0)))
  em(XJcc{7, l_fail}, em(XCmpRR{0, 2}, em(XAluRR{0, 0, 1}, x_ldv(ctx, 0, idx_p, a1))))
def x_bk_ptr(+ctx: X64Ctx, +reg: U32, +idx_p: U32, +dp: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  a0 = em(XShift{8, reg, 3, False{}}, x_ldv(ctx, reg, idx_p, acc))
  x_ifi(U32.is_lt(dp, 16), a0, a => em(XAluRR{0, reg, dp}, a), a => em(XAluRR{0, reg, 0}, em(XLoad{0, 5, dp}, a)))
def x_bk_cp4(n: Nat, +off: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match n:
    case 0n: acc
    case 1n+p: x_bk_cp4(p, U32.add(off, 8), em(XStore{7, off, 0}, em(XLoad{0, 6, off}, acc)))
def x_bk_emit(bk: X64Bulk, +ctx: X64Ctx, +h0: U32, +d0: U32, +m0: U32, +h1: U32, +d1: U32, +m1: U32, +h2: U32,
  +d2: U32, +m2: U32, +lbl: U32, acc: List<&2, X64Inst>) -> X64Acc:
  match bk:
    case X64Bulk{1, +rem_p, +eb, +dp_p, +di_p, _, _, +val_c, +val_v}:
      +dp = v8a_ha_of(dp_p, h0, d0, h1, d1, h2, d2)
      +mk = v8a_ha_of(dp_p, h0, m0, h1, m1, h2, m2)
      +l_fail = lbl
      +l_l8 = U32.add(lbl, 1)
      +l_tchk = U32.add(lbl, 2)
      +l_tl = U32.add(lbl, 3)
      a0 = x_bk_ptr(ctx, 7, di_p, dp, x_bk_bnd(ctx, rem_p, di_p, mk, l_fail, acc))
      a1 = x_ifi(val_c, a0, a => em(Bool.pick(X64Inst, U32.is_zero(val_v), XAluRR{7, 0, 0}, XMovRI32{0, val_v}), a),
        a => x_ldv(ctx, 0, val_v, a))
      a2 = em(XJcc{4, l_tchk}, em(XTestRR{1, 1}, em(XShift{9, 1, 3, False{}},
        em(XAluRI{5, 2, 7}, em(XMovRR{2, 1}, x_ldv(ctx, 1, rem_p, a1))))))
      a3 = em(XJcc{5, l_l8}, em(XAluRI{1, 1, 1}, em(XAluRI{0, 7, 64},
        x_fill_stores(False{}, 8n, 0, em(XLabel{l_l8}, a2)))))
      a4 = em(XLabel{l_fail}, em(XJmp{eb}, em(XJcc{5, l_tl}, em(XAluRI{1, 2, 1}, em(XAluRI{0, 7, 8},
        em(XStore{7, 0, 0}, em(XLabel{l_tl}, em(XJcc{4, eb}, em(XTestRR{2, 2}, em(XLabel{l_tchk}, a3))))))))))
      X64Acc{a4, U32.add(lbl, 4), Nil{}}
    case X64Bulk{2, +rem_p, +eb, +dp_p, +di_p, +sp_p, +si_p, _, _}:
      +dp_d = v8a_ha_of(dp_p, h0, d0, h1, d1, h2, d2)
      +mk_d = v8a_ha_of(dp_p, h0, m0, h1, m1, h2, m2)
      +dp_s = v8a_ha_of(sp_p, h0, d0, h1, d1, h2, d2)
      +mk_s = v8a_ha_of(sp_p, h0, m0, h1, m1, h2, m2)
      +l_fail = lbl
      +l_l4 = U32.add(lbl, 1)
      +l_tchk = U32.add(lbl, 2)
      +l_tl = U32.add(lbl, 3)
      a0 = x_bk_ptr(ctx, 7, di_p, dp_d, x_bk_ptr(ctx, 6, si_p, dp_s,
        x_bk_bnd(ctx, rem_p, di_p, mk_d, l_fail, x_bk_bnd(ctx, rem_p, si_p, mk_s, l_fail, acc))))
      a1 = em(XJcc{4, l_tchk}, em(XTestRR{1, 1}, em(XShift{9, 1, 2, False{}},
        em(XAluRI{5, 2, 3}, em(XMovRR{2, 1}, x_ldv(ctx, 1, rem_p, a0))))))
      a2 = em(XJcc{5, l_l4}, em(XAluRI{1, 1, 1}, em(XAluRI{0, 7, 32}, em(XAluRI{0, 6, 32},
        x_bk_cp4(4n, 0, em(XLabel{l_l4}, a1))))))
      a3 = em(XLabel{l_fail}, em(XJmp{eb}, em(XJcc{5, l_tl}, em(XAluRI{1, 2, 1}, em(XAluRI{0, 7, 8},
        em(XAluRI{0, 6, 8}, em(XStore{7, 0, 0}, em(XLoad{0, 6, 0}, em(XLabel{l_tl},
          em(XJcc{4, eb}, em(XTestRR{2, 2}, em(XLabel{l_tchk}, a2))))))))))))
      X64Acc{a3, U32.add(lbl, 4), Nil{}}
    case _: X64Acc{acc, lbl, Nil{}}
def x_emit_fn_blks_bk(+va: V8Arr, +vhid: U32, +ctx: X64Ctx, +fn_map: RaVec<String>, +uc: RaVec<U32>, +vd: Nat,
  +fn_fid: U32, +blocks: List<&2, IrBlock>, +use_rdx: Bool, +m1sp: U32, +ok0: Bool, +ok1: Bool, +ok2: Bool, +h0: U32,
  +d0: U32, +m0: U32, +h1: U32, +d1: U32, +m1: U32, +h2: U32, +d2: U32, +m2: U32, nw0: X64Nw, nw1: X64Nw, nw2: X64Nw,
  c0: List<&2, X64Inst>, st_bk: X64Acc) -> X64Acc:
  X64Acc{a_bk, l_bk, _} = st_bk
  a_nw = x_nw_emit_chk(ctx, m2, nw2, 65536,
    x_nw_emit_chk(ctx, m1, nw1, 65536, x_nw_emit_chk(ctx, m0, nw0, 65536, a_bk)))
  +vsym = String.append("$v8a.", x_lookup_fn_sym(fn_map, fn_fid))
  v8a_emit_ver_blks(va, vhid, vsym, ctx, fn_map, uc, vd, blocks, use_rdx, m1sp, ok0, ok1, ok2, h0, d0, m0, h1,
    d1, m1, h2, d2, m2, c0,
      v8a_emit_entry(U32.is_zero(vhid), va, ctx, vsym, h0, d0, m0, h1, d1, m1, h2, d2, m2, l_bk, a_nw))
def x_emit_fn_blks_go(ver_ok: Bool, +ctx: X64Ctx, +fn_map: RaVec<String>, +uc: RaVec<U32>, +vd: Nat, +fn_fid: U32,
  +arity: U32, +rm: RaVec<U32>, +blocks: List<&2, IrBlock>, st0: X64Acc) -> X64Acc:
  match ver_ok:
    case False{}:
      x_fin_shared_ret(ctx, x_emit_blocks(ctx, fn_map, uc, x_ru_go(x_baw(1, 0, blocks, Nil{}), ctx, vd, blocks),
          x_blk_preds(blocks),
        blocks, 0n, st0))
    case True{}:
      X64Ctx{_, _, _, _, _, _, _, _, _, _,
        X64Meta{_, _, _, _, +ao, X64Ha{+h0, +d0, +m0, s0}, X64Ha{+h1, +d1, +m1, s1}, X64Ha{+h2, +d2, +m2, s2}, hax, _,
        _, +c31, _, _, X64HMag{_, _, _, _, +t0c, +t0t, +t0e, +t0d, _}, _}} = ctx
      X64Acc{a0, l0, c0} = st0
      +pn = Bool.pick(U32, U32.is_ne(t0c, 0), U32.sub(t0c, 1), 0)
      +nw0 = x_nw_analyze_one(h0, vd, c31, ao, fn_fid, arity, t0d, t0e, pn, blocks)
      +nw1 = x_nw_analyze_one(h1, vd, c31, ao, fn_fid, arity, t0d, t0e, pn, blocks)
      +nw2 = x_nw_analyze_one(h2, vd, c31, ao, fn_fid, arity, t0d, t0e, pn, blocks)
      +ok0 = x_nw_is_ok(nw0)
      +ok1 = x_nw_is_ok(nw1)
      +ok2 = x_nw_is_ok(nw2)
      +m1sp = Bool.pick(U32, Bool.and(Bool.not(ok1),
        Bool.and(Bool.and(U32.is_ne(h1, 0), U32.is_zero(h2)),
          Bool.and(U32.is_lt(d0, 16), Bool.and(U32.is_lt(d1, 16), U32.is_ge(m1, 16))))), m1, 0)
      +use_rdx = Bool.and(U32.is_ne(m1sp, 0), x_rdx_safe_walk(fn_fid, rm, vd, blocks, Nil{}, 0))
      a_pre = opt_foldl(~X64Ha, ~U32, ~List<&2, X64Inst>, ~(ls => h => a => x_ver_chk_dp(h, ls, a)), 65536, hax,
        x_ver_chk_dp(X64Ha{h2, d2, m2, s2}, 65536,
        x_ver_chk_dp(X64Ha{h1, d1, m1, s1}, 65536, x_ver_chk_dp(X64Ha{h0, d0, m0, s0}, 65536, a0))))
      +va = v8a_match_any(fn_fid, "", arity, 0, vd, c31, blocks)
      +vhid = v8a_hdr_of(va)
      +bk = Bool.pick(X64Bulk, U32.is_zero(vhid),
        x_bk_match(ctx, vd, fn_fid, arity, c31, t0c, t0t, t0e, t0d, h0, d0, m0, h1, d1, m1, h2, d2, m2, blocks),
        x_bk_no())
      x_emit_fn_blks_bk(va, vhid, ctx, fn_map, uc, vd, fn_fid, blocks, use_rdx, m1sp, ok0, ok1, ok2, h0, d0, m0, h1,
        d1, m1, h2, d2, m2, nw0, nw1, nw2, c0, x_bk_emit(bk, ctx, h0, d0, m0, h1, d1, m1, h2, d2, m2, l0, a_pre))
type X64SwBr is Data:
  X64SwBr{ok: Bool, scrut: U32, tag: U32, tgt: U32, nxt: U32, pre: List<&2, IrOp>}
def x_sw_cmp_br(+ctx: X64Ctx, +vd: Nat, +uc: RaVec<U32>, +cond: U32, +tb: U32, +eb: U32, +cd: U32, +cop: U32, +l: U32,
  +r: U32, pre: List<&2, IrOp>) -> X64SwBr:
  +ok0 = Bool.and(U32.is_eq(cd, cond),
    Bool.and(U32.is_eq(x_gu(vd, cd, uc), 1), Bool.or(U32.is_zero(cop), U32.is_eq(cop, 1))))
  +rc = x_const_val(ctx, RVEmpty{}, r)
  +lc = x_const_val(ctx, RVEmpty{}, l)
  +rok = Bool.and(U32.is_ne(rc, 0), U32.is_zero(lc))
  +lok = Bool.and(U32.is_ne(lc, 0), U32.is_zero(rc))
  +ok = Bool.and(ok0, Bool.or(rok, lok))
  +eq = U32.is_zero(cop)
  X64SwBr{ok, Bool.pick(U32, rok, l, r), U32.sub(Bool.pick(U32, rok, rc, lc), 1), Bool.pick(U32, eq, tb, eb),
    Bool.pick(U32, eq, eb, tb), pre}
def x_sw_head_rev(+ctx: X64Ctx, +vd: Nat, +uc: RaVec<U32>, +ops: List<&2, IrOp>, rev: List<&2, IrOp>, +c: U32,
  +tb: U32, +eb: U32) -> X64SwBr:
  match rev:
    case Con{ICmp{+cd, cop, l, r}, rev_pre}:
      x_if1(List<&2, IrOp>, X64SwBr, U32.is_eq(cd, c), rev_pre,
        rp => x_sw_cmp_br(ctx, vd, uc, c, tb, eb, cd, cop, l, r, b5k_list_rev(IrOp, rp)),
        _ => X64SwBr{U32.is_zero(x_const_val(ctx, RVEmpty{}, c)), c, 0, eb, tb, ops})
    case _: X64SwBr{U32.is_zero(x_const_val(ctx, RVEmpty{}, c)), c, 0, eb, tb, ops}
def x_sw_only_consts(ops: List<&2, IrOp>) -> Bool:
  match ops:
    case Nil{}: True{}
    case Con{IConst{_, _}, t}: x_sw_only_consts(t)
    case _: False{}
def x_sw_mid_fin(ok_c: Bool, +scrut: U32, br: X64SwBr) -> X64SwBr:
  X64SwBr{ok1, +s1, tag, tgt, nxt, _} = br
  X64SwBr{Bool.and(ok_c, Bool.and(ok1, U32.is_eq(s1, scrut))), scrut, tag, tgt, nxt, Nil{}}
def x_sw_mid_rev(+ctx: X64Ctx, +vd: Nat, +uc: RaVec<U32>, +scrut: U32, rev: List<&2, IrOp>, +c: U32, +tb: U32,
  +eb: U32) -> X64SwBr:
  match rev:
    case Nil{}: X64SwBr{U32.is_eq(c, scrut), scrut, 0, eb, tb, Nil{}}
    case Con{ICmp{cd, cop, l, r}, rev_pre}:
      x_sw_mid_fin(x_sw_only_consts(rev_pre), scrut, x_sw_cmp_br(ctx, vd, uc, c, tb, eb, cd, cop, l, r, Nil{}))
    case _: X64SwBr{False{}, 0, 0, 0, 0, Nil{}}
def x_sw_mid_br(+ctx: X64Ctx, +vd: Nat, +uc: RaVec<U32>, +scrut: U32, mb: Maybe<&2, IrBlock>) -> X64SwBr:
  match mb:
    case Some{IrBlock{_, ops, TBr{c, tb, eb}}}: x_sw_mid_rev(ctx, vd, uc, scrut, b5k_list_rev(IrOp, ops), c, tb, eb)
    case _: X64SwBr{False{}, 0, 0, 0, 0, Nil{}}
def x_sw_blk_triv(mb: Maybe<&2, IrBlock>) -> Bool:
  match mb:
    case Some{IrBlock{_, Nil{}, TJmp{_}}}: True{}
    case Some{IrBlock{_, Con{IConst{_, _}, Nil{}}, TJmp{_}}}: True{}
    case Some{IrBlock{_, Con{IFlt{_, _}, Nil{}}, TJmp{_}}}: True{}
    case _: False{}
type X64SwCh is Data:
  X64SwCh{arms: List<&2, IrSwitchArm>, def_blk: U32, n: U32, nt: Bool, skip: RaVec<Bool>}
type X64SwStp is Data:
  X64SwStp{st: X64SwCh, cur: U32, cont: Bool}
def x_sw_chain_step(br: X64SwBr, +bm: RaVec<Maybe<&2, IrBlock>>, +cur: U32, st: X64SwCh) -> X64SwStp:
  match br st:
    case X64SwBr{False{}, _, _, _, _, _} X64SwCh{a0, _, n0, nt0, sk0}:
      X64SwStp{X64SwCh{a0, cur, n0, nt0, sk0}, cur, False{}}
    case X64SwBr{True{}, _, tag, +tgt, +nxt, _} X64SwCh{a0, _, n0, nt0, sk0}:
      X64SwStp{X64SwCh{Con{IrArm{tag, tgt}, a0}, nxt, U32.add(n0, 1),
        Bool.or(nt0, Bool.not(x_sw_blk_triv(ra_vec_get(Maybe<&2, IrBlock>, 9n, None{}, tgt, bm)))),
        x_sb(9n, cur, sk0)}, nxt, True{}}
def x_sw_chain_go(fuel: Nat, +ctx: X64Ctx, +vd: Nat, +uc: RaVec<U32>, +preds: RaVec<U32>, +bm: RaVec<Maybe<&2,
  IrBlock>>, +hid: U32, +scrut: U32, res: X64SwStp) -> X64SwCh:
  match fuel res:
    case 0n X64SwStp{st, _, _}: st
    case _ X64SwStp{st, _, False{}}: st
    case 1n+p X64SwStp{X64SwCh{arms, _, n, nt, +skip}, +cur, True{}}:
      +can = Bool.and(U32.is_ne(cur, hid), Bool.and(U32.is_eq(x_gu(9n, cur, preds), 1), Bool.not(x_gb(9n, cur, skip))))
      x_if1(X64SwCh, X64SwCh, can, X64SwCh{arms, cur, n, nt, skip},
        s0 => x_sw_chain_go(p, ctx, vd, uc, preds, bm, hid, scrut,
          x_sw_chain_step(x_sw_mid_br(ctx, vd, uc, scrut, ra_vec_get(Maybe<&2, IrBlock>, 9n, None{}, cur, bm)),
            bm, cur, s0)),
        s0 => s0)
type X64FuseSt is Data:
  X64FuseSt{rev: List<&2, IrBlock>, skip: RaVec<Bool>}
def x_fuse_fin(+id: U32, +ops: List<&2, IrOp>, +c: U32, +tb: U32, +eb: U32, +scrut: U32, pre0: List<&2, IrOp>,
  rv: List<&2, IrBlock>, skip: RaVec<Bool>, ch: X64SwCh) -> X64FuseSt:
  X64SwCh{+arms, def_blk, +n, +nt, skip1} = ch
  x_if1(List<&2, IrBlock>, X64FuseSt, Bool.and(nt, ra_un_pair(U32, U32, Bool, x_arms_minmax(arms, 4294967295, 0),
        lo => hi => (+n_1 = n; +lo_1 = lo; +hi_1 = hi; +span = U32.add(U32.sub(hi_1, lo_1),
          1); Bool.and(U32.is_ge(n_1, 5),
          Bool.and(U32.is_le(lo_1, 2147483647),
            Bool.and(U32.is_le(lo_1, hi_1), Bool.and(U32.is_le(span, 256), U32.is_ge(U32.mul(n_1, 2), span)))))))), rv,
    r1 => X64FuseSt{Con{IrBlock{id, pre0, TSwitch{scrut, b5k_list_rev(IrSwitchArm, arms), def_blk}}, r1}, skip1},
    r1 => X64FuseSt{Con{IrBlock{id, ops, TBr{c, tb, eb}}, r1}, skip})
def x_fuse_head(+ctx: X64Ctx, +vd: Nat, +uc: RaVec<U32>, +preds: RaVec<U32>, +bm: RaVec<Maybe<&2, IrBlock>>, +id: U32,
  +ops: List<&2, IrOp>, +c: U32, +tb: U32, +eb: U32, rev: List<&2, IrBlock>, +skip: RaVec<Bool>,
  br: X64SwBr) -> X64FuseSt:
  X64SwBr{ok0, +scrut, tag0, +tgt0, +nxt0, pre0} = br
  x_if1(List<&2, IrBlock>, X64FuseSt, ok0, rev,
    rv => (+nt0 = Bool.not(x_sw_blk_triv(ra_vec_get(Maybe<&2, IrBlock>, 9n, None{}, tgt0, bm)));
      x_fuse_fin(id, ops, c, tb, eb, scrut, pre0, rv, skip, x_sw_chain_go(256n, ctx, vd, uc, preds, bm, id, scrut,
          X64SwStp{X64SwCh{Con{IrArm{tag0, tgt0}, Nil{}}, nxt0, 1, nt0, skip}, nxt0, True{}}))),
    rv => X64FuseSt{Con{IrBlock{id, ops, TBr{c, tb, eb}}, rv}, skip})
def x_fuse_blk(+ctx: X64Ctx, +vd: Nat, +uc: RaVec<U32>, +preds: RaVec<U32>, +bm: RaVec<Maybe<&2, IrBlock>>, +id: U32,
  ops: List<&2, IrOp>, term: IrTerm, rv: List<&2, IrBlock>, skip: RaVec<Bool>) -> X64FuseSt:
  match term:
    case TBr{c, tb, eb}:
      +ops_1 = ops
      +c_1 = c
      +tb_1 = tb
      +eb_1 = eb
      x_fuse_head(ctx, vd, uc, preds, bm, id, ops_1, c_1, tb_1, eb_1, rv, skip,
        x_sw_head_rev(ctx, vd, uc, ops_1, b5k_list_rev(IrOp, ops_1), c_1, tb_1, eb_1))
    case _: X64FuseSt{Con{IrBlock{id, ops, term}, rv}, skip}
def x_fuse_walk(+ctx: X64Ctx, +vd: Nat, +uc: RaVec<U32>, +preds: RaVec<U32>, +bm: RaVec<Maybe<&2, IrBlock>>,
  blks: List<&2, IrBlock>, st: X64FuseSt) -> X64FuseSt:
  match blks st:
    case Nil{} _: st
    case Con{IrBlock{+id, ops, term}, t} X64FuseSt{rev, +skip}:
      x_fuse_walk(ctx, vd, uc, preds, bm, t, x_if1(List<&2, IrBlock>, X64FuseSt, x_gb(9n, id, skip), rev,
          rv => X64FuseSt{rv, skip}, rv => x_fuse_blk(ctx, vd, uc, preds, bm, id, ops, term, rv, skip)))
def x_fuse_filter(+skip: RaVec<Bool>, blks: List<&2, IrBlock>, acc: List<&2, IrBlock>) -> List<&2, IrBlock>:
  match blks:
    case Nil{}: acc
    case Con{IrBlock{+id, ops, term}, t}:
      x_fuse_filter(skip, t, x_if1(List<&2, IrBlock>, List<&2, IrBlock>, x_gb(9n, id, skip), acc, a => a,
          a => Con{IrBlock{id, ops, term}, a}))
def x_fuse_done(st: X64FuseSt) -> List<&2, IrBlock>:
  X64FuseSt{rev, skip} = st
  x_fuse_filter(skip, rev, Nil{})
def x_fuse_switches(do_fuse: Bool, +ctx: X64Ctx, +vd: Nat, +uc: RaVec<U32>, blks: List<&2, IrBlock>) -> List<&2,
  IrBlock>:
  match do_fuse:
    case False{}: blks
    case True{}:
      +b = blks
      x_fuse_done(x_fuse_walk(ctx, vd, uc, x_blk_preds(b), opt_foldl0(~IrBlock, ~RaVec<Maybe<&2, IrBlock>>,
          ~(b => m => opt_un_blk(RaVec<Maybe<&2, IrBlock>>, b,
            id0 => os => tm => (+id = id0; ra_vec_set(Maybe<&2, IrBlock>, 9n, id, Some{IrBlock{id, os, tm}}, m)))), b,
              RVEmpty{}), b,
        X64FuseSt{Nil{}, RVEmpty{}}))
def x_emit_fn_blks(ver_ok: Bool, +ctx: X64Ctx, +fn_map: RaVec<String>, +uc: RaVec<U32>, +vd: Nat, +fn_fid: U32,
  +arity: U32, +rm: RaVec<U32>, blocks: List<&2, IrBlock>, st0: X64Acc) -> X64Acc:
  x_emit_fn_blks_go(ver_ok, ctx, fn_map, uc, vd, fn_fid, arity, rm,
    x_fuse_switches(x_o2(ctx), ctx, vd, uc, x_order_ret_last(blocks)), st0)
def x_ctx_clr_bor(ctx: X64Ctx) -> X64Ctx:
  X64Ctx{o2, rm, vd, sb, sd, mr, md, fr, ce, ho,
    X64Meta{il, hu, sc, nu, ao, h0, h1, h2, hax, nc, lb, cv, cm, r2, hm, _}} = ctx
  X64Ctx{o2, rm, vd, sb, sd, mr, md, fr, ce, ho,
    X64Meta{il, hu, sc, nu, ao, h0, h1, h2, hax, nc, lb, cv, cm, r2, hm, X64Bor{0, RVEmpty{}}}}
def x_lower_fn_o2_own(+ver_ok: Bool, +ctx: X64Ctx, +fn_map: RaVec<String>, +fn_fid: U32, +name: String, +arity: U32,
  +bpm: U32, +uc: RaVec<U32>, +vd: Nat, +rm: RaVec<U32>, +blocks: List<&2, IrBlock>, st0: X64Acc, +bn: String,
  +on: String, oa: X64Acc, acc: List<&2, X64Fn>) -> List<&2, X64Fn>:
  X64Acc{oinsts, +onl, ocold} = oa
  own_fn: X64Fn = X64Fn{on, False{}, b5k_list_rev(X64Inst,
    x_acc_insts(X64Acc{oinsts, onl, x_bor_wrap_body(name, arity, bpm, onl, em(XLabel{2147614718}, ocold))}))}
  a_own = em(XLabel{2147614718}, em(XRet{},
    em(XAddRsp{8}, em(XCallSym{on}, em(XSubRsp{8}, x_bor_sh_chk(U32.to_nat(arity), 0, bpm, 2147614718, Nil{}))))))
  Con{X64Fn{String.append("$direct.", name), True{},
    b5k_list_rev(X64Inst, x_bor_wrap_body(name, arity, bpm, 1, a_own))}, Con{own_fn,
    Con{X64Fn{bn, False{}, b5k_list_rev(X64Inst,
    x_acc_insts(x_emit_fn_blks(ver_ok, ctx, ra_vec_set(String, 9n, fn_fid, bn, fn_map), uc, vd, fn_fid, arity, rm,
    blocks, st0)))}, acc}}}
def x_lower_fn_o2_w(is_b: Bool, bor_own: Bool, +ver_ok: Bool, +ctx: X64Ctx, +fn_map: RaVec<String>, +fn_fid: U32,
  +name: String, +arity: U32, +bpm: U32, +uc: RaVec<U32>, +vd: Nat, +rm: RaVec<U32>, +blocks: List<&2, IrBlock>,
  st0: X64Acc, st0_own: X64Acc, acc: List<&2, X64Fn>) -> List<&2, X64Fn>:
  match is_b bor_own:
    case False{} _:
      Con{X64Fn{String.append("$direct.", name), True{}, b5k_list_rev(X64Inst,
        x_acc_insts(x_emit_fn_blks(ver_ok, ctx, fn_map, uc, vd, fn_fid, arity, rm, blocks, st0)))}, acc}
    case True{} False{}:
      +bn = String.append("$bor.", name)
      Con{X64Fn{String.append("$direct.", name), True{},
        b5k_list_rev(X64Inst, x_bor_wrap_body(name, arity, bpm, 1, Nil{}))},
        Con{X64Fn{bn, False{}, b5k_list_rev(X64Inst,
        x_acc_insts(x_emit_fn_blks(ver_ok, ctx, ra_vec_set(String, 9n, fn_fid, bn, fn_map), uc, vd, fn_fid, arity,
        rm, blocks, st0)))}, acc}}
    case True{} True{}:
      +bn = String.append("$bor.", name)
      +on = String.append("$own.", name)
      x_lower_fn_o2_own(ver_ok, ctx, fn_map, fn_fid, name, arity, bpm, uc, vd, rm, blocks, st0, bn, on,
        x_emit_fn_blks(ver_ok, x_ctx_clr_bor(ctx), ra_vec_set(String, 9n, fn_fid, on, fn_map), uc, vd, fn_fid,
        arity, rm, blocks, st0_own), acc)
def x_alloca_w(op: IrOp, m: U32) -> U32:
  match op:
    case IAlloca{_, w}: U32.max(m, w)
    case _: m
def x_filter_ce(+vd: Nat, +nregs: U32, ce: List<&2, U32>, +rm: RaVec<U32>, +c31: RaVec<U32>,
  +cm: RaVec<Bool>) -> List<&2, U32>:
  match ce:
    case Nil{}: Nil{}
    case Con{+r, t}:
      x_cif(x_rmoh(vd, U32.to_nat(nregs), 0, r, 4294967295, rm, c31, cm), r, x_filter_ce(vd, nregs, t, rm, c31, cm))
def x_init_hlut(hl: X64HLut, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  X64HLut{+r0, dv0, vs0, +r1, dv1, vs1} = hl
  a1 = x_wh(U32.is_ne(r0, 0), acc, a => x_emit_lut_tbl(r0, dv0, vs0, a))
  x_wh(U32.is_ne(r1, 0), a1, a => x_emit_lut_tbl(r1, dv1, vs1, a))
def x_o2_pro(cond: Bool, +ctx: X64Ctx, is_leaf: Bool, sw: U32, lf: X64SwLeaf, bpre: U32, +arity: U32, ce: List<&2,
  U32>, frame: U32, sd: U32, has_mr: Bool, has_md: Bool, mr: U32, md: U32, +hr0: U32, hm0: U32, +hr1: U32, hm1: U32,
  hl: X64HLut, h0: U32, d0: U32, m0: U32, h1: U32, d1: U32, m1: U32, h2: U32, d2: U32, m2: U32, hax: List<&2,
  X64Ha>) -> X64Acc:
  match cond:
    case False{}: X64Acc{Nil{}, 2147483648, Nil{}}
    case True{}:
      a3 = x_init_hlut(hl, x_eif(U32.is_ne(hr1, 0), XMovRI32{hr1, hm1},
          x_eif(U32.is_ne(hr0, 0), XMovRI32{hr0, hm0}, x_save_params_go(ctx, U32.to_nat(arity), 0,
              x_eif(U32.is_ge(arity, 5), XMovRR{7, 9}, x_eif(U32.is_ge(arity, 4), XMovRR{0, 8},
                x_o2_prologue_pre(is_leaf, sw, lf, bpre, arity, ce, frame, sd, has_mr, has_md, mr, md)))))))
      x_init_hoist_list(ctx, hax, x_init_hoist_one(ctx, h2, d2, m2,
          x_init_hoist_one(ctx, h1, d1, m1, x_init_hoist_one(ctx, h0, d0, m0, X64Acc{a3, 2147483648, Nil{}}))))
type X64RegPick is Data:
  X64RegPick{r: U32, ce: List<&2, U32>, cs: List<&2, U32>}
def x_ahr(want: Bool, acs: Bool, +ce: List<&2, U32>, +cs: List<&2, U32>) -> X64RegPick:
  +r = x_pick_hreg(want, acs, ce, cs)
  X64RegPick{r, x_cif(Bool.and(U32.is_ne(r, 0), Bool.not(x_cs(r))), r, ce), x_cif(x_cs(r), r, cs)}
type X64HaAlloc is Data:
  X64HaAlloc{dp: U32, mk: U32, b: U32}
def x_alloc_ha(+ha: U32, +dp_r: U32, +mk_r: U32, +b: U32) -> X64HaAlloc:
  +b1 = Bool.pick(U32, Bool.and(U32.is_ne(ha, 0), U32.is_zero(dp_r)), U32.add(b, 8), b)
  +b2 = Bool.pick(U32, Bool.and(U32.is_ne(ha, 0), U32.is_zero(mk_r)), U32.add(b1, 8), b1)
  X64HaAlloc{Bool.pick(U32, U32.is_ne(dp_r, 0), dp_r, Bool.pick(U32, U32.is_ne(ha, 0), U32.sub(0, b1), 0)),
    Bool.pick(U32, U32.is_ne(mk_r, 0), mk_r, Bool.pick(U32, U32.is_ne(ha, 0), U32.sub(0, b2), 0)), b2}
def x_unrp(-R: Type, p: X64RegPick, k: U32 -> List<&2, U32> -> List<&2, U32> -> R) -> R:
  X64RegPick{r, ce, cs} = p
  k(r, ce, cs)
def x_unhaa(-R: Type, h: X64HaAlloc, k: U32 -> U32 -> U32 -> R) -> R:
  X64HaAlloc{dp, mk, b} = h
  k(dp, mk, b)
type X64HRegs is Data:
  X64HRegs{hr0: U32, hr1: U32, lr0: U32, lr1: U32}
type X64HRes is Data:
  X64HRes{hrs: X64HRegs, ce: List<&2, U32>, cs: List<&2, U32>}
type X64O2R1 is Data:
  X64O2R1{dp0: U32, dp1: U32, dp2: U32, mk0: U32, mk1: U32, mk2: U32, hrs: X64HRegs, mr: U32, ce: List<&2, U32>,
    rm1: RaVec<U32>, sc1: U32}
def x_o2_r1_c(+dp0: U32, +dp1: U32, +dp2: U32, +mk0: U32, +mk1: U32, +mk2: U32, +mr: U32, +t0c: U32, +acs: Bool,
  +vd: Nat, +pn: U32, +rm1a: RaVec<U32>, +sc1: U32, hres: X64HRes) -> X64O2R1:
  X64HRes{hrs, ce9, cs8} = hres
  x_unrp(X64O2R1, x_ahr(Bool.and(acs, Bool.and(U32.is_ne(t0c, 0), U32.is_ge(x_gu(vd, pn, rm1a), 100))), acs, ce9, cs8),
    cr0 => ce => _ => (+cnt_r = cr0;
      X64O2R1{dp0, dp1, dp2, mk0, mk1, mk2, hrs, mr, ce,
        Bool.pick(RaVec<U32>, U32.is_ne(cnt_r, 0), x_su(vd, pn, cnt_r, rm1a), rm1a),
        sc1}))
def x_o2_r1_b(+dp0: U32, +dp1: U32, +dp2: U32, +mk0: U32, +um: Bool, +h_first: Bool, +mr0: U32, hm: X64HMag,
  +acs: Bool, +vd: Nat, +pn: U32, +rm1a: RaVec<U32>, sc1: U32, p1: X64RegPick, p2: X64RegPick) -> X64O2R1:
  X64HMag{+hm0, _, +hm1, _, +t0c, _, _, _, +hl_s} = hm
  X64RegPick{mk1, _, _} = p1
  X64RegPick{mk2, +ce5a, cs4b} = p2
  +mr = Bool.pick(U32, Bool.and(um, h_first), x_pick_free_callee(ce5a), mr0)
  +ce5 = x_cif(Bool.and(h_first, U32.is_ne(mr, 0)), mr, ce5a)
  x_o2_r1_c(dp0, dp1, dp2, mk0, mk1, mk2, mr, t0c, acs, vd, pn, rm1a, sc1,
    (+hm0_1 = hm0; +hm1_1 = hm1; +hl0 = x_hlut_r0(hl_s); +hl1 = x_hlut_r1(hl_s); +cs = cs4b; x_unrp(X64HRes,
      x_ahr(U32.is_ne(hm0_1, 0), acs, ce5, cs),
        hr0 => ce1 => cs1 => x_unrp(X64HRes, x_ahr(U32.is_ne(hm1_1, 0), acs, ce1, cs1),
          hr1 => ce2 => cs2 => x_unrp(X64HRes, x_ahr(U32.is_ne(hl0, 0), acs, ce2, cs2),
            lr0 => ce3 => cs3 => x_unrp(X64HRes, x_ahr(U32.is_ne(hl1, 0), acs, ce3, cs3),
              lr1 => ce4 => cs4 => X64HRes{X64HRegs{hr0, hr1, lr0, lr1}, ce4, cs4}))))))
def x_o2_r1_a(+ha0: U32, +ha1: U32, +ha2: U32, +hm: X64HMag, +um: Bool, +h_first: Bool, +mr0: U32, +acs: Bool,
  +stc: Bool, +vd: Nat, +nregs: U32, +arity: U32, +fn_fid: U32, +rm: RaVec<U32>, +sc: U32, +c31: RaVec<U32>,
  +cm: RaVec<Bool>, +ao: RaVec<U32>, +blocks: List<&2, IrBlock>, p0: X64RegPick, p1: X64RegPick,
  p2: X64RegPick) -> X64O2R1:
  X64HMag{_, _, _, _, +t0c, _, +t0e, +t0d, _} = hm
  X64RegPick{+dp0, _, _} = p0
  X64RegPick{+dp1, _, _} = p1
  X64RegPick{+dp2, +ce3b, +cs2b} = p2
  +pn = Bool.pick(U32, U32.is_ne(t0c, 0), U32.sub(t0c, 1), 0)
  +nw0_sp = Bool.and(Bool.and(stc, U32.is_ne(ha0, 0)), Bool.and(U32.is_le(b5k_list_len(IrBlock, blocks), 160),
    x_nw_is_ok(x_nw_analyze_one(ha0, vd, c31, ao, fn_fid, arity, t0d, t0e, pn, blocks))))
  +mk0_r0 = x_pick_hreg(Bool.and(U32.is_ne(ha0, 0), Bool.not(nw0_sp)), Bool.and(acs, U32.is_ne(dp0, 0)), ce3b, cs2b)
  +p0_v = U32.sub(ha0, 1)
  +p0_r = Bool.pick(U32, Bool.and(stc,
    Bool.and(Bool.not(nw0_sp), Bool.and(U32.is_ne(ha0, 0), Bool.and(U32.is_lt(ha0, 65536), U32.is_zero(mk0_r0))))),
      x_gu(vd, p0_v, rm), 100)
  +dem0 = Bool.and(x_gpr(p0_r), Bool.not(x_rmoh(vd, U32.to_nat(nregs), 0, p0_r, p0_v, rm, c31, cm)))
  +rm1a = Bool.pick(RaVec<U32>, dem0, x_su(vd, p0_v, U32.add(100, sc), rm), rm)
  +sc1 = Bool.pick(U32, dem0, U32.add(sc, 1), sc)
  +mk0 = Bool.pick(U32, dem0, p0_r, mk0_r0)
  +ce4 = x_cif(Bool.and(U32.is_ne(mk0, 0), Bool.and(Bool.not(dem0), Bool.not(x_cs(mk0)))), mk0, ce3b)
  +cs3 = x_cif(x_cs(mk0), mk0, cs2b)
  x_unrp(X64O2R1, x_ahr(U32.is_ne(ha1, 0), Bool.and(acs, U32.is_ne(dp1, 0)), ce4, cs3),
    mk1 => ce4b => cs4 => x_o2_r1_b(dp0, dp1, dp2, mk0, um, h_first, mr0, hm, acs, vd, pn, rm1a, sc1,
    X64RegPick{mk1, Nil{}, Nil{}}, x_ahr(U32.is_ne(ha2, 0), Bool.and(acs, U32.is_ne(dp2, 0)), ce4b, cs4)))
type X64HaxAlloc is Data:
  X64HaxAlloc{hax: List<&2, X64Ha>, b: U32}
def x_alloc_hax(hx: List<&2, X64Ha>, +b: U32, acc: List<&2, X64Ha>) -> X64HaxAlloc:
  match hx:
    case Nil{}: X64HaxAlloc{acc, b}
    case Con{X64Ha{ha, _, _, sc}, t}:
      +b1 = U32.add(b, 8)
      +b2 = U32.add(b1, 8)
      x_alloc_hax(t, b2, Con{X64Ha{ha, U32.sub(0, b1), U32.sub(0, b2), sc}, acc})
def x_nu_sc_hax(hs: List<&2, X64Ha>, +vd: Nat, +nu: RaVec<Bool>, +ao: RaVec<U32>, +blocks: List<&2,
  IrBlock>) -> List<&2, X64Ha>:
  match hs:
    case Nil{}: Nil{}
    case Con{X64Ha{+ha, dp, mk, sc}, t}:
      Con{X64Ha{ha, dp, mk,
        Bool.or(sc, low_if(Bool, False{}, _ => False{}, _ => x_nusw(vd, nu, ao, ha, blocks, Nil{})))},
          x_nu_sc_hax(t, vd, nu, ao, blocks)}
def x_o2_emit_fin(+small: Bool, +fn_map: RaVec<String>, heap_off: U32, r2s: X64R2Scan, +fn_fid: U32, +name: String,
  +arity: U32, +nregs: U32, +blocks: List<&2, IrBlock>, +vd: Nat, +c31: RaVec<U32>, +is_sc: RaVec<U32>, nf: Bool,
  +stc: Bool, +harr: Bool, +ao: RaVec<U32>, hp: X64HPick, hm: X64HMag, bor: X64Bor, uc: RaVec<U32>, hist: X64HiSt,
  +um: Bool, r1: X64O2R1, a0: X64HaAlloc, a1: X64HaAlloc, a2: X64HaAlloc, ax: X64HaxAlloc, acc: List<&2,
  X64Fn>) -> List<&2, X64Fn>:
  X64R2Scan{+r2m, u2m} = r2s
  X64HPick{+ha0, ha0_sc, +ha1, ha1_sc, +ha2, ha2_sc, _} = hp
  X64HMag{+hm0, _, +hm1, _, +t0c, t0t, +t0e, +t0d, hl0} = hm
  X64Bor{+bpm_raw, bbm} = bor
  X64HiSt{hu, +cm} = hist
  X64O2R1{_, _, _, _, _, _, hrs, +mr, +ce, +rm1, +sc1} = r1
  X64HRegs{+hr0, +hr1, +lr0, +lr1} = hrs
  X64HaAlloc{+ha0_dp, +ha0_mk, _} = a0
  X64HaAlloc{+ha1_dp, +ha1_mk, _} = a1
  X64HaAlloc{+ha2_dp, +ha2_mk, _} = a2
  X64HaxAlloc{hax0, +b2d} = ax
  +hl_fin: X64HLut = x_hlut_set_regs(hl0, lr0, lr1)
  +bpm = U32.and(bpm_raw, 255)
  +bor_own = Bool.and(U32.is_ne(U32.and(bpm_raw, 65536), 0),
    Bool.and(U32.is_le(arity, 5), U32.is_le(b5k_list_len(IrBlock, blocks), 32)))
  +cur_r2 = x_gu(8n, fn_fid, r2m)
  +u2p = x_gu(8n, fn_fid, u2m)
  +has_mr = U32.is_ne(mr, 0)
  +has_md = Bool.and(um, Bool.not(has_mr))
  +k = b5k_u32_list_len(ce)
  +state_off = U32.mul(U32.add(k, 1), 8)
  +sd = U32.sub(0, state_off)
  +b0 = Bool.pick(U32, has_md, U32.add(state_off, 8), state_off)
  +md = Bool.pick(U32, has_md, U32.sub(0, b0), 0)
  +has_u2 = U32.is_ne(u2p, 0)
  +b3 = Bool.pick(U32, has_u2, U32.add(b2d, 16), b2d)
  u2o0 = Bool.pick(U32, has_u2, U32.sub(0, U32.add(b2d, 8)), 0)
  u2o1 = Bool.pick(U32, has_u2, U32.sub(0, b3), 0)
  +sb = U32.add(b3, 8)
  +aw = low_if(U32, Bool.or(small, harr), _ => opt_foldl0(~IrBlock, ~U32,
      ~(b => m => opt_un_blk(U32, b, _ => ops1 => _ => opt_foldl0(~IrOp, ~U32, ~x_alloca_w, ops1, m))), blocks, 0),
        _ => 0)
  +ab = Bool.pick(U32, U32.is_zero(aw), 0, U32.add(256, x64_align16(U32.mul(aw, 8))))
  +frame = U32.sub(x64_align16(U32.add(U32.add(b3, U32.add(U32.mul(U32.max(16, arity), 8), ab)), U32.mul(sc1, 8))),
    U32.mul(k, 8))
  +is_leaf = Bool.and(Bool.and(Bool.and(U32.is_le(arity, 5), U32.is_zero(sc1)),
    Bool.and(Bool.not(um), Bool.and(U32.is_zero(ha0), Bool.not(nf)))),
    Bool.not(x_blks_tail_scr(X64Ctx{True{}, rm1, vd, 0, 0, 0, 0, 0, Nil{}, 0, x_empty_meta()}, blocks)))
  +nu = low_if(RaVec<Bool>, Bool.and(small, Bool.or(harr, um)),
    _ => x_nuw(vd, arity, fn_fid, ao, x_nubw(vd, blocks, Nil{}, RVEmpty{}), blocks, Nil{}, TJmp{0},
      RVEmpty{}), _ => RVEmpty{})
  +ha0_sc1 = Bool.or(ha0_sc, low_if(Bool, U32.is_zero(ha0), _ => False{}, _ => x_nusw(vd, nu, ao, ha0, blocks, Nil{})))
  +ha1_sc1 = Bool.or(ha1_sc, low_if(Bool, U32.is_zero(ha1), _ => False{}, _ => x_nusw(vd, nu, ao, ha1, blocks, Nil{})))
  +ha2_sc1 = Bool.or(ha2_sc, low_if(Bool, U32.is_zero(ha2), _ => False{}, _ => x_nusw(vd, nu, ao, ha2, blocks, Nil{})))
  +hax1 = x_nu_sc_hax(hax0, vd, nu, ao, blocks)
  +ver_ok = Bool.and(Bool.and(stc, U32.is_ne(ha0, 0)),
    Bool.and(Bool.and(ha0_sc1, Bool.and(Bool.or(U32.is_zero(ha1), ha1_sc1),
      Bool.and(Bool.or(U32.is_zero(ha2), ha2_sc1),
        opt_alll(~X64Ha, ~U32, ~(_ => h => x_unha(Bool, h, _ => _ => sc => sc)), 0, hax1)))),
    U32.is_le(b5k_list_len(IrBlock, blocks), 160)))
  h_cs = Bool.or(Bool.or(Bool.or(x_cs(hr0), x_cs(hr1)), Bool.or(x_cs(lr0), x_cs(lr1))),
    Bool.or(Bool.and(U32.is_ne(ha0, 0), Bool.or(x_cs(ha0_dp), x_cs(ha0_mk))),
      Bool.or(Bool.and(U32.is_ne(ha1, 0), Bool.or(x_cs(ha1_dp), x_cs(ha1_mk))),
    Bool.and(U32.is_ne(ha2, 0), Bool.or(x_cs(ha2_dp), x_cs(ha2_mk))))))
  +sh_ret = Bool.and(is_leaf,
    Bool.and(U32.is_ge(x_count_rets(blocks, 0), 5), Bool.and(U32.is_zero(cur_r2), U32.is_zero(bpm))))
  +csm0 = U32.or(U32.or(Bool.pick(U32, is_leaf, 0, x_rm_cs_mask(vd, U32.to_nat(nregs), 0, rm1, 0)),
    Bool.pick(U32, h_cs, 2, 0)),
    Bool.pick(U32, sh_ret, 8, 0))
  csm = U32.or(csm0, Bool.pick(U32, small, 0, 16))
  +ctx: X64Ctx = X64Ctx{True{}, rm1, vd, sb, sd, mr, md, frame, ce, heap_off,
    X64Meta{is_leaf, hu, is_sc, nu, ao, X64Ha{ha0, ha0_dp, ha0_mk, ha0_sc1}, X64Ha{ha1, ha1_dp, ha1_mk, ha1_sc1},
    X64Ha{ha2, ha2_dp, ha2_mk, ha2_sc1}, hax1, False{}, 0, c31, cm, X64R2{csm, r2m, fn_fid, cur_r2, u2p, u2o0, u2o1},
    X64HMag{hm0, hr0, hm1, hr1, t0c, t0t, t0e, t0d, hl_fin}, X64Bor{bpm, bbm}}}
  +sw_pak = Bool.pick(U32, Bool.or(is_leaf, Bool.not(small)), 0, x_sw_find_pak(arity, blocks))
  +sw_z = Bool.pick(U32, Bool.or(is_leaf, Bool.or(Bool.not(small), U32.is_ne(bpm, 0))), 0, x_sw_find(arity, blocks))
  +sw = Bool.pick(U32, U32.is_ne(sw_z, 0), sw_z, sw_pak)
  +sw_own = Bool.pick(U32, Bool.or(is_leaf, Bool.not(bor_own)), 0,
    Bool.pick(U32, U32.is_ne(sw_pak, 0), sw_pak, x_sw_find(arity, blocks)))
  +sw_lf = Bool.pick(X64SwLeaf,
    Bool.and(Bool.not(is_leaf), Bool.and(small, Bool.and(U32.is_zero(cur_r2), U32.is_zero(sw)))),
    x_sw_find_leaf(vd, arity, is_sc, blocks), SwLeafNo{})
  +sw_lf_own = Bool.pick(X64SwLeaf,
    Bool.and(bor_own, Bool.and(Bool.not(is_leaf), Bool.and(U32.is_zero(cur_r2), U32.is_zero(sw_own)))), sw_lf,
      SwLeafNo{})
  st0 = x_o2_pro(True{}, ctx, is_leaf, sw, sw_lf, 0, arity, ce, frame, sd, has_mr, has_md, mr, md, hr0, hm0, hr1, hm1,
    hl_fin, ha0, ha0_dp, ha0_mk, ha1, ha1_dp, ha1_mk, ha2, ha2_dp, ha2_mk, hax1)
  st0_own = x_o2_pro(bor_own, ctx, is_leaf, sw_own, sw_lf_own, bpm, arity, ce, frame, sd, has_mr, has_md, mr, md, hr0,
    hm0, hr1, hm1, hl_fin, ha0, ha0_dp, ha0_mk, ha1, ha1_dp, ha1_mk, ha2, ha2_dp, ha2_mk, hax1)
  x_lower_fn_o2_w(U32.is_ne(bpm, 0), bor_own, ver_ok, ctx, fn_map, fn_fid, name, arity, bpm, uc, vd, rm1, blocks, st0,
    st0_own, acc)
def x_o2_emit_s2(small: Bool, fn_map: RaVec<String>, heap_off: U32, r2s: X64R2Scan, fn_fid: U32, name: String,
  arity: U32, nregs: U32, blocks: List<&2, IrBlock>, vd: Nat, c31: RaVec<U32>, is_sc: RaVec<U32>, nf: Bool, stc: Bool,
  harr: Bool, ao: RaVec<U32>, +hp: X64HPick, hm: X64HMag, bor: X64Bor, uc: RaVec<U32>, hist: X64HiSt, +um: Bool,
  +r1: X64O2R1, acc: List<&2, X64Fn>) -> List<&2, X64Fn>:
  X64HPick{+ha0, _, +ha1, _, +ha2, _, +hx} = hp
  X64O2R1{dp0, dp1, dp2, mk0, mk1, mk2, _, mr, ce, _, _} = r1
  +state_off = U32.mul(U32.add(b5k_u32_list_len(ce), 1), 8)
  +a0 = x_alloc_ha(ha0, dp0, mk0, Bool.pick(U32, Bool.and(um, U32.is_zero(mr)), U32.add(state_off, 8), state_off))
  +a1 = x_unhaa(X64HaAlloc, a0, _ => _ => b1 => x_alloc_ha(ha1, dp1, mk1, b1))
  +a2 = x_unhaa(X64HaAlloc, a1, _ => _ => b2 => x_alloc_ha(ha2, dp2, mk2, b2))
  ax = x_unhaa(X64HaxAlloc, a2, _ => _ => b2d => x_alloc_hax(hx, b2d, Nil{}))
  x_o2_emit_fin(small, fn_map, heap_off, r2s, fn_fid, name, arity, nregs, blocks, vd, c31, is_sc, nf, stc, harr, ao,
    hp, hm, bor, uc, hist, um, r1, a0, a1, a2, ax, acc)
def x_lower_fn_o2_emit(small: Bool, +fn_map: RaVec<String>, heap_off: U32, r2s: X64R2Scan, +fn_fid: U32,
  +name: String, +arity: U32, +nregs: U32, +blocks: List<&2, IrBlock>, +rm: RaVec<U32>, +vd: Nat, +ce0: List<&2, U32>,
  +sc: U32, +c31: RaVec<U32>, is_sc: RaVec<U32>, nf: Bool, +stc: Bool, harr: Bool, +ao: RaVec<U32>, +hp: X64HPick,
  +hm: X64HMag, bor: X64Bor, uc: RaVec<U32>, +hist: X64HiSt, acc: List<&2, X64Fn>) -> List<&2, X64Fn>:
  X64HPick{+ha0, _, +ha1, _, +ha2, _, _} = hp
  X64HMag{+hm0, _, +hm1, _, +t0c, _, +t0e, +t0d, +hl_s} = hm
  X64HiSt{_, +cm} = hist
  +hl0 = x_hlut_r0(hl_s)
  +hl1 = x_hlut_r1(hl_s)
  +um = x_baw(0, 0, blocks, Nil{})
  +ce0f = x_filter_ce(vd, nregs, ce0, rm, c31, cm)
  +h_first = Bool.and(stc, U32.is_ne(ha0, 0))
  +mr0 = Bool.pick(U32, Bool.and(um, Bool.not(h_first)), x_pick_free_callee(ce0f), 0)
  +ce1 = x_cif(U32.is_ne(mr0, 0), mr0, ce0f)
  +acs = Bool.and(Bool.not(x_baw(2, fn_fid, blocks, Nil{})), Bool.or(U32.is_ne(ha0, 0), U32.is_ne(hl0, 0)))
  +cs0 = x_cif(Bool.and(acs, x_rmoh(vd, U32.to_nat(nregs), 0, 11, 4294967295, rm, c31, cm)), 11,
    x_cif(Bool.and(acs, x_rmoh(vd, U32.to_nat(nregs), 0, 10, 4294967295, rm, c31, cm)), 10, Nil{}))
  +p0 = x_ahr(U32.is_ne(ha0, 0), acs, ce1, cs0)
  +p1 = x_unrp(X64RegPick, p0, _ => ce2 => cs1 => x_ahr(U32.is_ne(ha1, 0), acs, ce2, cs1))
  p2 = x_unrp(X64RegPick, p1, _ => ce3 => cs2 => x_ahr(U32.is_ne(ha2, 0), acs, ce3, cs2))
  x_o2_emit_s2(small, fn_map, heap_off, r2s, fn_fid, name, arity, nregs, blocks, vd, c31, is_sc, nf, stc, harr, ao,
    hp, hm, bor, uc, hist, um,
    x_o2_r1_a(ha0, ha1, ha2, hm, um, h_first, mr0, acs, stc, vd, nregs, arity, fn_fid, rm, sc, c31, cm, ao, blocks,
    p0, p1, p2), acc)
def x_def_sc(d: X64DefSt) -> RaVec<U32>:
  X64DefSt{_, sc, _, _, _, _} = d
  sc
def x_un_hi(-R: Type, h: X64HiSt, k: RaVec<Bool> -> RaVec<Bool> -> R) -> R:
  X64HiSt{hu, cm} = h
  k(hu, cm)
def x_lower_fn_o2_d(small: Bool, fn_map: RaVec<String>, heap_off: U32, r2s: X64R2Scan, t0d: Bool, ra: RegAllocRes,
  +fid: U32, name: String, +arity: U32, +nregs: U32, eff: Bool, is_m: Bool, +blks: List<&2, IrBlock>, ds: X64DefSt,
  hs: X64HoistSt, +hist: X64HiSt, acc: List<&2, X64Fn>) -> List<&2, X64Fn>:
  match small r2s ra ds hs hist:
    case False{} X64R2Scan{r2m, u2m} RegAllocRes{rm, +vd, ce0, sc} X64DefSt{c31, is_sc, nf, stc, +harr,
      _} X64HoistSt{ao, _, _, _, _} _:
      x_lower_fn_o2_emit(False{}, fn_map, heap_off, X64R2Scan{r2m, u2m}, fid, name, arity, nregs, blks, rm, vd, ce0,
        sc, c31, is_sc, nf, stc, harr, ao, X64HPick{0, False{}, 0, False{}, 0, False{}, Nil{}},
        X64HMag{0, 0, 0, 0, 0, 0, 0, False{}, X64HLut{0, 0, Nil{}, 0, 0, Nil{}}}, X64Bor{0, RVEmpty{}},
        Bool.pick(RaVec<U32>, harr, x_ublk(vd, blks, RVEmpty{}), RVEmpty{}), hist, acc)
    case True{} X64R2Scan{+r2m, u2m} RegAllocRes{rm, +vd, ce0, sc} X64DefSt{+c31, is_sc, nf, +stc, +harr,
      hc} X64HoistSt{ao, hused, hbad, hsca, hwr} X64HiSt{_, cm}:
      +uc = x_ublk(vd, blks, RVEmpty{})
      +min_u = Bool.pick(U32, stc, 1, 2)
      +used = hused
      +bad = hbad
      +sca = hsca
      +wr = hwr
      hp = x_hoist_pick_fin(vd, arity, min_u, used, bad, sca, wr,
        x_hoist_pick(vd, U32.to_nat(arity), 0, min_u, used, bad, sca, wr, 0, 0, False{}, 0, 0, False{}, 0, 0, False{}))
      hm: X64HMag = low_if(X64HMag, stc,
        _ => x_un_t0(X64HMag, x_b0_t0(vd, arity, c31, cm, uc, blks),
          c => tb => eb => (+c1 = c; x_hmag_walk(vd, c31, blks, Nil{},
            X64HMag{0, 0, 0, 0, c1, tb, eb, Bool.and(t0d, U32.is_ne(c1, 0)), X64HLut{0, 0, Nil{}, 0, 0, Nil{}}}))),
              _ => X64HMag{0, 0, 0, 0, 0, 0, 0, False{}, X64HLut{0, 0, Nil{}, 0, 0, Nil{}}})
      bor = low_if(X64Bor, Bool.and(Bool.and(hc,
          Bool.and(Bool.and(Bool.not(eff), Bool.not(is_m)),
            Bool.and(U32.is_gt(arity, 0), Bool.and(U32.is_le(arity, 8), U32.is_zero(x_gu(8n, fid, r2m)))))),
              x_baw(3, fid, blks, Nil{})), _ => x_scan_bor_fin1(vd, nregs, fid, blks,
                  x_bpw(vd, arity, blks, Nil{}, x_bpw(vd, arity, blks, Nil{},
                      X64BorP{x_init_seq(True{}, vd, U32.to_nat(arity), 0, RVEmpty{}), RVEmpty{}}))),
                        _ => X64Bor{0, RVEmpty{}})
      x_lower_fn_o2_emit(True{}, fn_map, heap_off, X64R2Scan{r2m, u2m}, fid, name, arity, nregs, blks, rm, vd, ce0,
        sc, c31, is_sc, nf, stc, harr, ao, hp, hm, bor, uc, hist, acc)
def x_lower_fn_o2_s1(+small: Bool, fn_map: RaVec<String>, heap_off: U32, r2s: X64R2Scan, t0d: Bool, +ra: RegAllocRes,
  +fid: U32, name: String, +arity: U32, nregs: U32, eff: Bool, is_m: Bool, +blks: List<&2, IrBlock>, +ds: X64DefSt,
  acc: List<&2, X64Fn>) -> List<&2, X64Fn>:
  RegAllocRes{_, +vd, _, _} = ra
  X64DefSt{c31, is_sc, _, _, harr, _} = ds
  x_lower_fn_o2_d(small, fn_map, heap_off, r2s, t0d, ra, fid, name, arity, nregs, eff, is_m, blks, ds,
    (do_h = Bool.and(small, harr); +vd_1 = vd; low_if(X64HoistSt, do_h,
      _ => (org = x_hoist_org_pass(3n, vd_1, arity, blks,
        x_init_seq(False{}, vd_1, U32.to_nat(arity), 0, RVEmpty{})); x_hoist_walk(vd_1, arity, fid, is_sc, blks,
          X64HoistSt{org, RVEmpty{}, RVEmpty{}, RVEmpty{}, RVEmpty{}})),
            _ => X64HoistSt{RVEmpty{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, RVEmpty{}})),
    x_hblk(vd, c31, blks, X64HiSt{RVEmpty{}, RVEmpty{}}), acc)
def x_lower_fn_o2_go(small: Bool, fn_map: RaVec<String>, heap_off: U32, r2s: X64R2Scan, t0d: Bool, +ra: RegAllocRes,
  f: IrFn, acc: List<&2, X64Fn>) -> List<&2, X64Fn>:
  RegAllocRes{_, +vd, _, _} = ra
  IrFn{+fid, name, +arity, nregs, _, eff, is_m, +blocks} = f
  +blks = Bool.pick(List<&2, IrBlock>, U32.is_le(arity, 64), opt_self_tc_blks(fid, arity, blocks), blocks)
  x_lower_fn_o2_s1(small, fn_map, heap_off, r2s, t0d, ra, fid, name, arity, nregs, eff, is_m, blks,
    x_dblk(vd, arity, fid, blks, X64DefSt{RVEmpty{}, RVEmpty{}, False{}, False{}, False{}, False{}}), acc)
def x_seg_load_regs(n: Nat, +idx: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match n:
    case 0n: acc
    case 1n+p: x_seg_load_regs(p, U32.add(idx, 1), em(XLoad{x_areg(idx), 7, U32.add(40, U32.mul(idx, 8))}, acc))
def x_seg_call(has_extra: Bool, +arity: U32, sym: String, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match has_extra:
    case False{}: em(XCallSym{sym}, x_seg_load_regs(U32.to_nat(arity), 0, acc))
    case True{}:
      +extra_cnt = U32.sub(arity, 5)
      +odd = U32.is_eq(U32.and(extra_cnt, 1), 1)
      e1 = x_push_mem_extra(U32.to_nat(extra_cnt), 7, U32.sub(arity, 1), 40, x_eif(odd, XSubRsp{8}, acc))
      em(XAddRsp{U32.mul(U32.add(extra_cnt, Bool.to_u32(odd)), 8)}, em(XCallSym{sym}, x_seg_load_regs(5n, 0, e1)))
def x64_make_seg_wrapper(f: IrFn) -> X64Fn:
  match f:
    case IrFn{fid, name, +arity, _, _, _, _, _}:
      a0 = em(XStore{5, U32.sub(0, 8), 7}, em(XSubRsp{32}, em(XMovRR{5, 4}, em(XPush{5}, Nil{}))))
      a1 = x_seg_call(U32.is_gt(arity, 5), arity, String.append("$direct.", name), a0)
      a2 = em(XMovRI32{2, 1}, em(XMovRR{6, 4}, em(XLoad{7, 5, U32.sub(0, 8)}, em(XStore{4, 0, 0}, a1))))
      a3 = em(XRet{}, em(XPop{5}, em(XMovRR{4, 5}, em(XCallSym{"p111_rt_return"}, a2))))
      X64Fn{x64_seg_sym(fid), True{}, b5k_list_rev(X64Inst, a3)}
def x64_make_apply_stub() -> X64Fn:
  a0 = em(XStore{5, U32.sub(0, 24), 2}, em(XStore{5, U32.sub(0, 16), 6},
    em(XStore{5, U32.sub(0, 8), 7}, em(XSubRsp{48}, em(XMovRR{5, 4}, em(XPush{5}, Nil{}))))))
  a1 = em(XStore{5, U32.sub(0, 32), 0}, em(XAluRI{5, 0, 65535}, em(XShift{9, 0, 40, False{}}, em(XMovRR{0, 6}, a0))))
  a2 = em(XAluRI{1, 9, 1}, em(XAluRI{5, 9, 255},
    em(XLoad{9, 8, 0}, em(XAluRR{0, 8, 0}, em(XLeaRip{8, "p111_fid_arity"}, a1)))))
  a3 = em(XShift{8, 1, 3, False{}},
    em(XShift{9, 1, 24, False{}}, em(XShift{8, 1, 24, False{}}, em(XLoad{1, 5, U32.sub(0, 16)}, a2))))
  a4 = em(XMovRI32{1, 0}, em(XAluRI{0, 2, 40}, em(XMovRR{2, 7}, em(XAluRR{0, 8, 1}, em(XLoad{8, 7, 0}, a3)))))
  a5 = em(XJcc{3, 2}, em(XCmpRR{1, 9}, em(XLabel{1}, a4)))
  a6 = em(XLabel{2}, em(XJmp{1},
    em(XAluRI{0, 1, 1}, em(XAluRI{0, 2, 8}, em(XAluRI{0, 8, 8}, em(XStore{2, 0, 0}, em(XLoad{0, 8, 0}, a5)))))))
  a7 = em(XStore{7, 16, 0}, em(XAluRI{0, 0, 8},
    em(XLoad{0, 7, 16}, em(XStore{2, 0, 0}, em(XLoad{0, 5, U32.sub(0, 24)}, a6)))))
  a8 = em(XCallReg{0}, em(XLoad{7, 5, U32.sub(0, 8)}, em(XLoad{0, 8, 0}, em(XAluRR{0, 8, 0},
    em(XLeaRip{8, "p111_segments"}, em(XShift{8, 0, 3, False{}}, em(XLoad{0, 5, U32.sub(0, 32)}, a7)))))))
  a9 = em(XRet{}, em(XPop{5}, em(XMovRR{4, 5}, em(XLoad{0, 7, 40}, em(XLoad{7, 5, U32.sub(0, 8)}, a8)))))
  X64Fn{"$b5k_apply", False{}, b5k_list_rev(X64Inst, a9)}
def x64_make_main_stub() -> X64Fn:
  a0 = em(XRet{}, em(XPop{5},
    em(XCallSym{"p111_rt_main"}, em(XLeaRip{2, "p111_program"}, em(XMovRR{5, 4}, em(XPush{5}, Nil{}))))))
  X64Fn{"main", True{}, b5k_list_rev(X64Inst, a0)}
def x_uidx(+x: U32, xs: List<&2, U32>, +idx: U32) -> U32:
  match xs:
    case Nil{}: 0
    case Con{h, t}: Bool.pick(U32, U32.is_eq(x, h), U32.add(idx, 1), x_uidx(x, t, U32.add(idx, 1)))
type X64R2Fn is Data:
  X64R2Fn{c1: U32, pm: U32}
def x_r2_pmask(+ar: U32, +sc: RaVec<U32>, +v: U32) -> U32:
  Bool.pick(U32, U32.is_eq(x_gu(8n, v, sc), 2), 0,
    Bool.pick(U32, Bool.and(U32.is_lt(v, ar), U32.is_lt(v, 31)), U32.shln(1, U32.to_nat(v)), 2147483648))
def x_r2_ret_ops(+ar: U32, +sc: RaVec<U32>, +v: U32, ops: List<&2, IrOp>, st: X64R2Fn) -> X64R2Fn:
  match ops st:
    case Con{ICtor{d, +cid, Con{a, Con{b, Nil{}}}}, Nil{}} X64R2Fn{+cur, pm}:
      +m = U32.or(pm, U32.or(x_r2_pmask(ar, sc, a), x_r2_pmask(ar, sc, b)))
      X64R2Fn{Bool.pick(U32, Bool.and(U32.is_lt(m, 2147483648),
        Bool.and(U32.is_eq(d, v), Bool.or(U32.is_zero(cur), U32.is_eq(cur, U32.add(cid, 1))))), U32.add(cid, 1),
          4294967295), m}
    case Con{ICtor{d, +cid, Con{_, Con{_, Con{_, Nil{}}}}}, Nil{}} X64R2Fn{+cur, _}:
      +enc = U32.or(65536, U32.add(cid, 1))
      X64R2Fn{Bool.pick(U32, Bool.and(U32.is_eq(d, v), Bool.or(U32.is_zero(cur), U32.is_eq(cur, enc))), enc,
        4294967295), 0}
    case Con{_, Nil{}} _: X64R2Fn{4294967295, 0}
    case Con{_, t} _: x_r2_ret_ops(ar, sc, v, t, st)
    case Nil{} _: X64R2Fn{4294967295, 0}
def x_r2_fn_scan(+ar: U32, +sc: RaVec<U32>, +fid: U32, blks: List<&2, IrBlock>, st: X64R2Fn) -> X64R2Fn:
  match blks st:
    case Nil{} _: st
    case Con{IrBlock{_, ops, TRet{v}}, t} _: x_r2_fn_scan(ar, sc, fid, t, x_r2_ret_ops(ar, sc, v, ops, st))
    case Con{IrBlock{_, _, TTailCall{tfid, _}}, t} X64R2Fn{cur, pm}:
      x_r2_fn_scan(ar, sc, fid, t, X64R2Fn{Bool.pick(U32, U32.is_eq(tfid, fid), cur, 4294967295), pm})
    case Con{_, t} _: x_r2_fn_scan(ar, sc, fid, t, st)
def x_r2_args_u32(+pm: U32, +is_self: Bool, +sc: RaVec<U32>, args: List<&2, U32>, +idx: U32) -> Bool:
  match args:
    case Nil{}: True{}
    case Con{+a, t}:
      Bool.and(Bool.or(U32.is_zero(U32.and(pm, U32.shln(1, U32.to_nat(idx)))),
        Bool.or(U32.is_eq(x_gu(8n, a, sc), 2), Bool.and(is_self, U32.is_eq(a, idx)))),
        x_r2_args_u32(pm, is_self, sc, t, U32.add(idx, 1)))
def x_z0_op(+ar: U32, op: IrOp, +z0: RaVec<U32>) -> RaVec<U32>:
  match op:
    case ICtor{d, cid, Nil{}}: x_mc(8n, ar, d, cid, z0)
    case o: ra_vec_set_all(U32, 8n, 4294967295, opt_op_dsts(o), z0)
def x_z0_blks(+ar: U32, blks: List<&2, IrBlock>, z0: RaVec<U32>) -> RaVec<U32>:
  opt_foldl(~IrBlock, ~U32, ~RaVec<U32>, ~(a => b => z => opt_un_blk(RaVec<U32>, b,
    _ => ops1 => _ => opt_foldl(~IrOp, ~U32, ~RaVec<U32>, ~(a1 => op => z1 => x_z0_op(a1, op, z1)), a, ops1, z))), ar,
    blks, z0)
def x_u2p_last_call(+fid: U32, ops: List<&2, IrOp>) -> U32:
  match ops:
    case Con{ICallDirect{dst, cfid, _}, Nil{}}: Bool.pick(U32, U32.is_eq(cfid, fid), U32.add(dst, 1), 0)
    case Con{_, t}: x_u2p_last_call(fid, t)
    case Nil{}: 0
def x_u2p_find(+fid: U32, blks: List<&2, IrBlock>) -> U32:
  match blks:
    case Nil{}: 0
    case Con{IrBlock{_, ops, TTailCall{tfid, targs}}, t}:
      +d1 = Bool.pick(U32, U32.is_eq(tfid, fid), x_u2p_last_call(fid, ops), 0)
      +p1 = Bool.pick(U32, U32.is_ne(d1, 0), x_uidx(U32.sub(d1, 1), targs, 0), 0)
      Bool.pick(U32, U32.is_ne(p1, 0), p1, x_u2p_find(fid, t))
    case Con{_, t}: x_u2p_find(fid, t)
def x_u2p_walk(+fid: U32, +cid: U32, +p: U32, +uc: RaVec<U32>, +z0: RaVec<U32>, blks: List<&2, IrBlock>, ops: List<&2,
  IrOp>) -> Bool:
  match blks ops:
    case Nil{} Nil{}: True{}
    case Con{IrBlock{_, +ops1, TTailCall{_, +targs}}, t} Nil{}:
      +v = x_unth(targs, U32.to_nat(p))
      +e = x_gu(8n, v, z0)
      tok = Bool.and(Bool.not(x_in(p, targs)), Bool.or(Bool.and(x_cv(e), U32.is_ne(U32.sub(e, 1), cid)),
        Bool.and(U32.is_eq(x_u2p_last_call(fid, ops1), U32.add(v, 1)), U32.is_eq(x_gu(8n, v, uc), 1))))
      Bool.and(tok, x_u2p_walk(fid, cid, p, uc, z0, t, ops1))
    case Con{IrBlock{_, ops1, term}, t} Nil{}:
      Bool.and(U32.is_zero(x_gu(8n, p, x_inc_uses(8n, opt_term_uses_list(term), RVEmpty{}))),
        x_u2p_walk(fid, cid, p, uc, z0, t, ops1))
    case _ Con{ITag{d, _}, ot}: Bool.and(U32.is_ne(d, p), x_u2p_walk(fid, cid, p, uc, z0, blks, ot))
    case _ Con{ITake{Con{d0, Con{d1, Nil{}}}, _}, ot}:
      Bool.and(Bool.and(U32.is_ne(d0, p), U32.is_ne(d1, p)), x_u2p_walk(fid, cid, p, uc, z0, blks, ot))
    case _ Con{ISink{_}, ot}: x_u2p_walk(fid, cid, p, uc, z0, blks, ot)
    case _ Con{ITake{+ds, s}, ot}: Bool.and(Bool.and(Bool.not(x_in(p, ds)), U32.is_ne(s, p)),
      x_u2p_walk(fid, cid, p, uc, z0, blks, ot))
    case _ Con{IArrOp{+ds, _, +args}, ot}:
      Bool.and(Bool.and(Bool.not(x_in(p, ds)), Bool.not(x_in(p, args))), x_u2p_walk(fid, cid, p, uc, z0, blks, ot))
    case _ Con{+op, ot}:
      Bool.and(Bool.and(U32.is_ne(opt_op_dst1(op), U32.add(p, 1)),
        U32.is_zero(x_gu(8n, p, x_inc_uses(8n, opt_op_uses_list(op), RVEmpty{})))),
        x_u2p_walk(fid, cid, p, uc, z0, blks, ot))
type X64R2P1 is Data:
  X64R2P1{cand: RaVec<U32>, u2p: RaVec<U32>, pms: RaVec<U32>}
def x_r2_p1_fin(+fid: U32, +ar: U32, +blks: List<&2, IrBlock>, +cand: RaVec<U32>, +u2p: RaVec<U32>, +pms: RaVec<U32>,
  r2f: X64R2Fn) -> X64R2P1:
  X64R2Fn{+c1, pm} = r2f
  +good = x_cv(c1)
  +p1 = Bool.pick(U32, Bool.and(good, Bool.and(U32.is_lt(c1, 65536), U32.is_le(ar, 32))), x_u2p_find(fid, blks), 0)
  +u2v = low_if(U32, U32.is_ne(p1, 0), _ => Bool.pick(U32,
    x_u2p_walk(fid, U32.sub(c1, 1), U32.sub(p1, 1), x_ublk(8n, blks, RVEmpty{}),
    x_z0_blks(ar, blks, RVEmpty{}), blks, Nil{}), p1, 0), _ => 0)
  X64R2P1{ra_vec_set_if(U32, 8n, good, fid, c1, cand), ra_vec_set_if(U32, 8n, U32.is_ne(u2v, 0), fid, u2v, u2p),
    ra_vec_set_if(U32, 8n, good, fid, pm, pms)}
def x_r2_p1(fns: List<&2, IrFn>, st: X64R2P1) -> X64R2P1:
  match fns st:
    case Nil{} _: st
    case Con{IrFn{+fid, _, +ar, _, esc, eff, is_m, +blks}, t} X64R2P1{+cand, +u2p, +pms}:
      sc = x_def_sc(x_dblk(8n, ar, fid, blks, X64DefSt{RVEmpty{}, RVEmpty{}, False{}, False{}, False{}, False{}}))
      x_r2_p1(t,
        x_r2_p1_fin(fid, ar, blks, cand, u2p, pms,
          low_if(X64R2Fn, Bool.and(Bool.and(Bool.not(esc), Bool.not(eff)), Bool.not(is_m)),
        _ => x_r2_fn_scan(ar, sc, fid, blks, X64R2Fn{0, 0}), _ => X64R2Fn{0, 0})))
type X64R2P2 is Data:
  X64R2P2{u2p: RaVec<U32>, ben: RaVec<Bool>, clo: RaVec<Bool>}
def x_r2_is_tk(+c1: U32, +dst: U32, uc: RaVec<U32>, t: List<&2, IrOp>) -> Bool:
  match t:
    case Con{ITake{Con{d0, Con{d1, Nil{}}}, tsrc}, _}:
      Bool.and(Bool.and(Bool.and(U32.is_ne(c1, 0), U32.is_lt(c1, 65536)), U32.is_eq(dst, tsrc)),
        Bool.and(U32.is_ne(d0, d1), U32.is_eq(x_gu(8n, dst, uc), 1)))
    case Con{ITake{Con{+d0, Con{+d1, Con{+d2, Nil{}}}}, tsrc}, _}:
      Bool.and(Bool.and(U32.is_ge(c1, 65536), U32.is_eq(dst, tsrc)),
        Bool.and(Bool.and(U32.is_ne(d0, d1), Bool.and(U32.is_ne(d0, d2), U32.is_ne(d1, d2))),
        U32.is_eq(x_gu(8n, dst, uc), 1)))
    case _: False{}
def x_r2_p2_walk(+cur_fid: U32, +cand: RaVec<U32>, +pms: RaVec<U32>, +sc: RaVec<U32>, +uc: RaVec<U32>,
  +z0: RaVec<U32>, blks: List<&2, IrBlock>, ops: List<&2, IrOp>, st: X64R2P2) -> X64R2P2:
  match blks ops st:
    case Nil{} Nil{} _: st
    case Con{IrBlock{_, ops1, TTailCall{+tfid, args}}, t} Nil{} X64R2P2{u2p, ben, +clo}:
      +pm = x_gu(8n, tfid, pms)
      +bad = Bool.or(U32.is_ne(tfid, cur_fid),
        Bool.and(U32.is_ne(pm, 0), Bool.not(x_r2_args_u32(pm, True{}, sc, args, 0))))
      x_r2_p2_walk(cur_fid, cand, pms, sc, uc, z0, t, ops1,
        X64R2P2{u2p, ben, ra_vec_set_if(Bool, 8n, bad, tfid, True{}, clo)})
    case Con{IrBlock{_, ops1, _}, t} Nil{} _: x_r2_p2_walk(cur_fid, cand, pms, sc, uc, z0, t, ops1, st)
    case _ Con{ICallClosure{_, cfid, _}, ot} X64R2P2{u2p, ben, clo}:
      x_r2_p2_walk(cur_fid, cand, pms, sc, uc, z0, blks, ot, X64R2P2{u2p, ben, x_sb(8n, cfid, clo)})
    case _ Con{ICallDirect{+dst, +cfid, +args}, +ot} X64R2P2{+u2p, +ben, +clo}:
      +c1 = x_gu(8n, cfid, cand)
      +p1 = x_gu(8n, cfid, u2p)
      +pm = x_gu(8n, cfid, pms)
      +e = x_gu(8n, x_unth(args, U32.to_nat(U32.sub(p1, 1))), z0)
      x_r2_p2_walk(cur_fid, cand, pms, sc, uc, z0, blks, ot, X64R2P2{ra_vec_set_if(U32, 8n,
          Bool.and(U32.is_ne(p1, 0), Bool.not(Bool.and(x_cv(e), U32.is_ne(U32.sub(e, 1), U32.sub(c1, 1))))), cfid, 0,
            u2p),
          ra_vec_set_if(Bool, 8n, x_r2_is_tk(c1, dst, uc, ot), cfid, True{}, ben), ra_vec_set_if(Bool, 8n,
            Bool.and(U32.is_ne(pm, 0), Bool.not(x_r2_args_u32(pm, U32.is_eq(cfid, cur_fid), sc, args, 0))), cfid,
              True{}, clo)})
    case _ Con{_, ot} _: x_r2_p2_walk(cur_fid, cand, pms, sc, uc, z0, blks, ot, st)
def x_r2_fin(+cand: RaVec<U32>, +u2p: RaVec<U32>, +ben: RaVec<Bool>, +clo: RaVec<Bool>, fns: List<&2, IrFn>,
  st: X64R2Scan) -> X64R2Scan:
  match fns st:
    case Nil{} _: st
    case Con{IrFn{+fid, _, _, _, _, _, _, _}, t} X64R2Scan{+out, +u2o}:
      +c1 = x_gu(8n, fid, cand)
      +p1 = x_gu(8n, fid, u2p)
      +ok = Bool.and(Bool.and(U32.is_ne(c1, 0), Bool.not(x_gb(8n, fid, clo))),
        Bool.or(x_gb(8n, fid, ben), U32.is_ne(p1, 0)))
      x_r2_fin(cand, u2p, ben, clo, t, X64R2Scan{Bool.pick(RaVec<U32>, ok, x_su(8n, fid, c1, out), out),
          Bool.pick(RaVec<U32>, Bool.and(ok, U32.is_ne(p1, 0)), x_su(8n, fid, p1, u2o), u2o)})
def x_scan_ret2_p2(cand: RaVec<U32>, fns: List<&2, IrFn>, p2: X64R2P2) -> X64R2Scan:
  X64R2P2{u2p1, ben, clo} = p2
  x_r2_fin(cand, u2p1, ben, clo, fns, X64R2Scan{RVEmpty{}, RVEmpty{}})
def x_scan_ret2_p1(+fns: List<&2, IrFn>, p1: X64R2P1) -> X64R2Scan:
  X64R2P1{+cand, u2p0, pms} = p1
  x_scan_ret2_p2(cand, fns,
    (+cand_1 = cand; +pms_1 = pms; st: X64R2P2 = X64R2P2{u2p0, RVEmpty{}, RVEmpty{}}; opt_foldl2(~IrFn, ~RaVec<U32>,
      ~RaVec<U32>, ~X64R2P2, ~(ca => pm => f => s => opt_un_fn(X64R2P2, f,
          fid => _ => ar => _ => _ => _ => _ => blks => (+fi = fid; +a = ar; +bl = blks; x_r2_p2_walk(fi, ca, pm,
            x_def_sc(x_dblk(8n, a, fi, bl, X64DefSt{RVEmpty{}, RVEmpty{}, False{}, False{}, False{}, False{}})),
              x_ublk(8n, bl, RVEmpty{}), x_z0_blks(a, bl, RVEmpty{}), bl, Nil{}, s)))), cand_1, pms_1, fns, st)))
def x_rot_find_sub_ops(+vd: Nat, +c31: RaVec<U32>, +p: U32, ops: List<&2, IrOp>) -> U32:
  match ops:
    case Nil{}: 0
    case Con{IBin{+p2, +bop, a, k1}, ot}:
      Bool.pick(U32, Bool.and(Bool.or(U32.is_eq(bop, 1), U32.is_eq(bop, 15)),
        Bool.and(Bool.and(U32.is_eq(a, p), U32.is_ne(p2, p)), U32.is_eq(x_gu(vd, k1, c31), 2))), U32.add(p2, 1),
          x_rot_find_sub_ops(vd, c31, p, ot))
    case Con{_, ot}: x_rot_find_sub_ops(vd, c31, p, ot)
def x_rot_find_sub(+vd: Nat, +c31: RaVec<U32>, +p: U32, +bid: U32, blks: List<&2, IrBlock>) -> U32:
  match blks:
    case Nil{}: 0
    case Con{IrBlock{id, ops1, _}, t}:
      Bool.pick(U32, U32.is_eq(id, bid), x_rot_find_sub_ops(vd, c31, p, ops1), x_rot_find_sub(vd, c31, p, bid, t))
type X64RotChk is Data:
  X64RotChk{ok: Bool, dp2: U32, ntc: U32}
def x_rot_chk_walk(+fid: U32, +ar: U32, +p: U32, +p2: U32, blks: List<&2, IrBlock>, ops: List<&2, IrOp>,
  st: X64RotChk) -> X64RotChk:
  match blks ops st:
    case Nil{} Nil{} _: st
    case Con{IrBlock{_, ops1, TTailCall{tfid, +args}}, t} Nil{} X64RotChk{ok, dp2, ntc}:
      +is_s = Bool.and(U32.is_eq(tfid, fid), U32.is_eq(b5k_u32_list_len(args), ar))
      ok2 = Bool.and(ok, Bool.or(Bool.not(is_s), U32.is_eq(x_unth(args, U32.to_nat(p)), p2)))
      x_rot_chk_walk(fid, ar, p, p2, t, ops1, X64RotChk{ok2, dp2, U32.add(ntc, Bool.to_u32(is_s))})
    case Con{IrBlock{_, ops1, _}, t} Nil{} _: x_rot_chk_walk(fid, ar, p, p2, t, ops1, st)
    case _ Con{+op, ot} X64RotChk{ok, dp2, ntc}:
      x_rot_chk_walk(fid, ar, p, p2, blks, ot,
        X64RotChk{Bool.and(ok, Bool.not(x_in(p, opt_op_dsts(op)))),
          U32.add(dp2, Bool.to_u32(x_in(p2, opt_op_dsts(op)))), ntc})
def x_rot_rw_args(+p: U32, args: List<&2, U32>, +idx: U32) -> List<&2, U32>:
  match args:
    case Nil{}: Nil{}
    case Con{a, t}: Con{Bool.pick(U32, U32.is_eq(idx, p), p, a), x_rot_rw_args(p, t, U32.add(idx, 1))}
def x_rot_strip_ops(+p2: U32, ops: List<&2, IrOp>) -> List<&2, IrOp>:
  match ops:
    case Nil{}: Nil{}
    case Con{IBin{+d, +bop, a, k1}, +t}:
      Bool.pick(List<&2, IrOp>, Bool.and(Bool.or(U32.is_eq(bop, 1), U32.is_eq(bop, 15)), U32.is_eq(d, p2)), t,
        Con{IBin{d, bop, a, k1}, x_rot_strip_ops(p2, t)})
    case Con{op, t}: Con{op, x_rot_strip_ops(p2, t)}
def x_rot_rw_blks(+fid: U32, +bid: U32, +p: U32, +p2: U32, blks: List<&2, IrBlock>) -> List<&2, IrBlock>:
  match blks:
    case Nil{}: Nil{}
    case Con{IrBlock{+id, +ops, TTailCall{+tfid, +args}}, t}:
      Con{IrBlock{id, Bool.pick(List<&2, IrOp>, U32.is_eq(id, bid), x_rot_strip_ops(p2, ops), ops),
        TTailCall{tfid, Bool.pick(List<&2, U32>, U32.is_eq(tfid, fid), x_rot_rw_args(p, args, 0), args)}},
        x_rot_rw_blks(fid, bid, p, p2, t)}
    case Con{IrBlock{+id, +ops, term}, t}:
      Con{IrBlock{id, Bool.pick(List<&2, IrOp>, U32.is_eq(id, bid), x_rot_strip_ops(p2, ops), ops), term},
        x_rot_rw_blks(fid, bid, p, p2, t)}
type X64RotFn is Data:
  X64RotFn{fn: IrFn, t0d: Bool}
def x_rot_fin(+fid: U32, name: String, ar: U32, nregs: U32, esc: Bool, eff: Bool, is_m: Bool, +blks: List<&2,
  IrBlock>, vd: Nat, uc: RaVec<U32>, tb: U32, p: U32, +p2: U32, rc: X64RotChk) -> X64RotFn:
  X64RotChk{cok, dp2, +ntc} = rc
  +good = Bool.and(Bool.and(cok, U32.is_eq(dp2, 1)), Bool.and(U32.is_gt(ntc, 0), U32.is_eq(x_gu(vd, p2, uc), ntc)))
  X64RotFn{IrFn{fid, name, ar, nregs, esc, eff, is_m,
    Bool.pick(List<&2, IrBlock>, good, x_rot_rw_blks(fid, tb, p, p2, blks), blks)}, good}
def x_rot_t0(+fid: U32, +name: String, +ar: U32, +nregs: U32, +esc: Bool, +eff: Bool, +is_m: Bool, +blks: List<&2,
  IrBlock>, +vd: Nat, +c31: RaVec<U32>, +uc: RaVec<U32>, t0: X64T0) -> X64RotFn:
  X64T0{+c, +tb, _} = t0
  +p = U32.sub(c, 1)
  +ok = Bool.and(Bool.and(U32.is_ne(c, 0), U32.is_lt(tb, 1024)),
    Bool.and(U32.is_eq(x_gu(vd, p, uc), 2), U32.is_eq(x_gu(5n, tb, x_blk_preds(blks)), 1)))
  +p2_1 = Bool.pick(U32, ok, x_rot_find_sub(vd, c31, p, tb, blks), 0)
  low_if(X64RotFn, U32.is_zero(p2_1), _ => X64RotFn{IrFn{fid, name, ar, nregs, esc, eff, is_m, blks}, False{}},
    _ => (+p2 = U32.sub(p2_1, 1);
    x_rot_fin(fid, name, ar, nregs, esc, eff, is_m, blks, vd, uc, tb, p, p2,
    x_rot_chk_walk(fid, ar, p, p2, blks, Nil{}, X64RotChk{True{}, 0, 0}))))
def x_rot_def(+fid: U32, +name: String, +ar: U32, +nregs: U32, +esc: Bool, +eff: Bool, +is_m: Bool, +blks: List<&2,
  IrBlock>, +vd: Nat, ds: X64DefSt) -> X64RotFn:
  X64DefSt{+c31, _, _, stc, _, _} = ds
  low_if(X64RotFn, Bool.and(stc, U32.is_le(ar, 64)), _ => (+uc = x_ublk(vd, blks, RVEmpty{});
    x_rot_t0(fid, name, ar, nregs, esc, eff, is_m, blks, vd, c31, uc,
    x_un_hi(X64T0, x_hblk(vd, c31, blks, X64HiSt{RVEmpty{}, RVEmpty{}}),
    _ => cm => x_b0_t0(vd, ar, c31, cm, uc, blks)))),
    _ => X64RotFn{IrFn{fid, name, ar, nregs, esc, eff, is_m, blks}, False{}})
def x_rot_countdown(f: IrFn) -> X64RotFn:
  IrFn{+fid, name, +ar, +nregs, esc, eff, is_m, +blocks0} = f
  +blks = Bool.pick(List<&2, IrBlock>, U32.is_le(ar, 64), opt_self_tc_blks(fid, ar, blocks0), blocks0)
  +vd = ra_vd_of(U32.max(nregs, ar))
  x_rot_def(fid, name, ar, nregs, esc, eff, is_m, blks, vd,
    x_dblk(vd, ar, fid, blks, X64DefSt{RVEmpty{}, RVEmpty{}, False{}, False{}, False{}, False{}}))
# L13-SIMD + L14-SIMD-2: Unified 8-Wide AVX1 Loop & Reduction Vectorizer
type V4Hdr is Data:
  V4Hdr{ok: Bool, vd: Nat, c31: RaVec<U32>, blks: List<&2, IrBlock>, sid: U32, sops: List<&2, IrOp>, pdec: U32,
    tf: List<&2, U32>}
type V4Cal is Data:
  V4Cal{ok: Bool, fid: U32, name: String, arity: U32, nregs: U32, ops: List<&2, IrOp>, targs: List<&2, U32>}
type V8Blk is Data:
  V8Blk{ok: Bool, ops: List<&2, IrOp>, term: IrTerm}
def x_un_v8b(-R: Type, b: V8Blk, k: Bool -> List<&2, IrOp> -> IrTerm -> R) -> R:
  V8Blk{ok, ops, tm} = b
  k(ok, ops, tm)
def vr_gb(+bid: U32, blks: List<&2, IrBlock>) -> V8Blk:
  opt_fold_blks(~U32, ~V8Blk,
    ~(b0 => id => ops => tm => acc => Bool.pick(V8Blk, U32.is_eq(id, b0), V8Blk{True{}, ops, tm}, acc)), bid, blks,
    V8Blk{False{}, Nil{}, TFail{0}})
def v4_hdr_blk(b: V8Blk, vd: Nat, c31: RaVec<U32>, blks: List<&2, IrBlock>, sid: U32, fid: U32, ar: U32) -> V4Hdr:
  match b:
    case V8Blk{True{}, sops, TTailCall{tfid, Con{pdec, +tf}}}:
      V4Hdr{Bool.and(U32.is_eq(tfid, fid), U32.is_eq(b5k_u32_list_len(tf), U32.sub(ar, 1))), vd, c31, blks, sid, sops,
        pdec, tf}
    case _: V4Hdr{False{}, 0n, RVEmpty{}, blks, 0, Nil{}, 0, Nil{}}
def v4_un_hdr(-R: Type, h: V4Hdr, k: Bool -> Nat -> RaVec<U32> -> List<&2, IrBlock> -> U32 -> List<&2,
  IrOp> -> U32 -> List<&2, U32> -> R) -> R:
  V4Hdr{ok, vd, c31, blks, sid, sops, pdec, tf} = h
  k(ok, vd, c31, blks, sid, sops, pdec, tf)
def v4_un_ra(-R: Type, ra: RegAllocRes, k: RaVec<U32> -> Nat -> U32 -> R) -> R:
  RegAllocRes{rm, vd, _, sc} = ra
  k(rm, vd, sc)
def v4_loop_hdr(f: IrFn) -> V4Hdr:
  match f:
    case IrFn{+fid, _, +ar, +nregs, _, False{}, False{}, +blks0}:
      low_if(V4Hdr, Bool.and(U32.is_ge(ar, 2), U32.is_le(ar, 32)),
        _ => +blks = Bool.pick(List<&2, IrBlock>, U32.is_le(ar, 64), opt_self_tc_blks(fid, ar, blks0), blks0);
        +vd = ra_vd_of(U32.max(nregs, ar));
        (+fid_1 = fid; +ar_1 = ar; +blks_1 = blks; ds = x_dblk(vd, ar, fid, blks,
          X64DefSt{RVEmpty{}, RVEmpty{}, False{}, False{}, False{}, False{}}); x_un_ds(V4Hdr, ds,
            c31_p => _ => _ => stc => _ => _ => (+c31 = c31_p; low_if(V4Hdr, stc,
              _ => x_un_hi(V4Hdr, x_hblk(vd, c31, blks_1, X64HiSt{RVEmpty{}, RVEmpty{}}),
                _ => cm => x_un_t0(V4Hdr, x_b0_t0(vd, ar_1, c31, cm, x_ublk(vd, blks_1, RVEmpty{}), blks_1),
                  c => tb_ => _ => ( +tb = tb_; low_if(V4Hdr, U32.is_eq(c, 1),
                    _ => v4_hdr_blk(vr_gb(tb, blks_1), vd, c31, blks_1, tb, fid_1, ar_1),
                      _ => V4Hdr{False{}, 0n, RVEmpty{}, blks_1, 0, Nil{}, 0, Nil{}})))),
                        _ => V4Hdr{False{}, 0n, RVEmpty{}, blks_1, 0, Nil{}, 0, Nil{}})))),
        _ => V4Hdr{False{}, 0n, RVEmpty{}, blks0, 0, Nil{}, 0, Nil{}})
    case IrFn{_, _, _, _, _, _, _, blks0}: V4Hdr{False{}, 0n, RVEmpty{}, blks0, 0, Nil{}, 0, Nil{}}
def v4_chk_step(+vd: Nat, +c31: RaVec<U32>, +pdec: U32, ops: List<&2, IrOp>, +nf: U32, +acc: List<&2,
  IrOp>) -> Bool & List<&2, IrOp>:
  match ops:
    case Nil{}: (U32.is_ge(nf, 4), b5k_list_rev(IrOp, acc))
    case Con{IConst{_, 1}, t}: v4_chk_step(vd, c31, pdec, t, nf, acc)
    case Con{IFlt{d, bits}, t}: v4_chk_step(vd, c31, pdec, t, U32.add(nf, 1), Con{IFlt{d, bits}, acc})
    case Con{ICopy{d, +s}, t}:
      Bool.pick(Bool & List<&2, IrOp>, Bool.or(U32.is_zero(s), U32.is_eq(s, pdec)), (False{}, Nil{}),
        v4_chk_step(vd, c31, pdec, t, nf, Con{ICopy{d, s}, acc}))
    case Con{IBin{+d, +bop, 0, r}, t}:
      Bool.pick(Bool & List<&2, IrOp>, Bool.and(Bool.or(U32.is_eq(bop, 1), U32.is_eq(bop, 15)),
        Bool.and(U32.is_eq(d, pdec), U32.is_eq(x_gu(vd, r, c31), 2))), v4_chk_step(vd, c31, pdec, t, nf, acc),
          (False{}, Nil{}))
    case Con{IBin{d, +bop, +l, +r}, t}:
      Bool.pick(Bool & List<&2, IrOp>, Bool.and(Bool.and(U32.is_ge(bop, 10), U32.is_le(bop, 13)),
        Bool.and(Bool.and(U32.is_ne(l, 0), U32.is_ne(r, 0)), Bool.and(U32.is_ne(l, pdec), U32.is_ne(r, pdec)))),
        v4_chk_step(vd, c31, pdec, t, U32.add(nf, 1), Con{IBin{d, bop, l, r}, acc}), (False{}, Nil{}))
    case Con{IUn{d, +uop, +s}, t}:
      Bool.pick(Bool & List<&2, IrOp>,
        Bool.and(Bool.or(U32.is_eq(uop, 2), U32.is_eq(uop, 3)), Bool.and(U32.is_ne(s, 0), U32.is_ne(s, pdec))),
        v4_chk_step(vd, c31, pdec, t, U32.add(nf, 1), Con{IUn{d, uop, s}, acc}), (False{}, Nil{}))
    case _: (False{}, Nil{})
def v4_match_fn(f: IrFn) -> V4Cal:
  IrFn{+fid, +name, +ar, +nregs, esc, eff, is_m, blks} = f
  v4_un_hdr(V4Cal, v4_loop_hdr(IrFn{fid, name, ar, nregs, esc, eff, is_m, blks}),
    ok => vd => c31 => _ => _ => sops => pdec_ => tf_ => ( +pdec = pdec_; +tf = tf_;
    low_if(V4Cal, ok, _ => ra_un_pair(Bool, List<&2, IrOp>, V4Cal, v4_chk_step(vd, c31, pdec, sops, 0, Nil{}),
    ok1 => cops => V4Cal{Bool.and(Bool.and(Bool.not(x_in(0, tf)), Bool.not(x_in(pdec, tf))), ok1), fid,
    name, ar, nregs, cops, tf}), _ => V4Cal{False{}, 0, "", 0, 0, Nil{}, Nil{}})))
def v_dp(loc: U32) -> U32: U32.add(32, U32.mul(U32.sub(loc, 100), 32))
def v_vx(vv: U32, bo: U32) -> U32: U32.add(256, U32.or(U32.shln(U32.and(vv, 15), 4n), bo))
def v_rg(+loc: U32, +sp_r: U32) -> U32: Bool.pick(U32, U32.is_ge(loc, 100), sp_r, U32.sub(loc, 20))
def v_ld(+loc: U32, xmm: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  x_eif(U32.is_ge(loc, 100), XXmmLoad{U32.add(32, xmm), 4, v_dp(loc)}, acc)
def v_st(+dl: U32, +dx: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  x_eif(U32.is_ge(dl, 100), XXmmStore{4, v_dp(dl), U32.add(48, dx)}, acc)
def v_xio(is_ld: Bool, is_sp: Bool, +xmm: U32, +loc: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match is_ld is_sp:
    case True{} True{}: em(XXmmLoad{U32.add(32, xmm), 4, v_dp(loc)}, acc)
    case False{} True{}: em(XXmmStore{4, v_dp(loc), U32.add(48, xmm)}, acc)
    case True{} False{}: x_eif(U32.is_ne(U32.sub(loc, 20), xmm), XXmmRR{263, xmm, U32.sub(loc, 20)}, acc)
    case False{} False{}: x_eif(U32.is_ne(U32.sub(loc, 20), xmm), XXmmRR{263, U32.sub(loc, 20), xmm}, acc)
def v_mio(is_ld: Bool, is_sp: Bool, +lb: U32, +base: U32, +loc: U32, +off: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match is_ld is_sp:
    case True{} True{}: em(XXmmStore{4, v_dp(loc), 48}, em(XXmmLoad{lb, base, off}, acc))
    case True{} False{}: em(XXmmLoad{U32.add(lb, U32.sub(loc, 20)), base, off}, acc)
    case False{} True{}: em(XXmmStore{base, off, 48}, em(XXmmLoad{32, 4, v_dp(loc)}, acc))
    case False{} False{}: em(XXmmStore{base, off, U32.add(48, U32.sub(loc, 20))}, acc)
def v4_io_params(+is_ld: Bool, +rm: RaVec<U32>, +vd: Nat, n: Nat, +k: U32, +acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match n:
    case 0n: acc
    case 1n+p:
      +loc = x_gu(vd, k, rm)
      v4_io_params(is_ld, rm, vd, p, U32.add(k, 1), Bool.pick(List<&2, X64Inst>, U32.is_zero(loc), acc,
        v_mio(is_ld, U32.is_ge(loc, 100), 32, 2, loc, U32.mul(U32.sub(k, 1), 32), acc)))
def v_ds(rm: RaVec<U32>, vd: Nat, d: U32, f: U32 -> List<&2, X64Inst>) -> List<&2, X64Inst>:
  +dl = x_gu(vd, d, rm)
  +dx = v_rg(dl, 0)
  v_st(dl, dx, f(dx))
def v4_emit_op(+rm: RaVec<U32>, +vd: Nat, op: IrOp, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match op:
    case IFlt{d, +bits}:
      v_ds(rm, vd, d, dx => +x = dx;
        x_ifi(U32.is_zero(bits), acc, a => em(XXmmRR{v_vx(x, 6), x, x}, a),
        a => em(XXmmLoad{U32.add(48, x), 0, 0}, em(XExtReloc{1, "", bits}, em(XExtReloc{2, "", 0}, a)))))
    case ICopy{d, s}:
      +sl = x_gu(vd, s, rm)
      v_ds(rm, vd, d, dx => v_xio(True{}, U32.is_ge(sl, 100), dx, sl, acc))
    case IBin{d, +bop, l, r}:
      +ll = x_gu(vd, l, rm)
      +rl = x_gu(vd, r, rm)
      v_ds(rm, vd, d,
        dx => em(XXmmRR{v_vx(v_rg(ll, 0), U32.sub(bop, 10)), dx, v_rg(rl, 1)}, v_ld(rl, 1, v_ld(ll, 0, acc))))
    case IUn{d, 3, s}:
      +sl = x_gu(vd, s, rm)
      v_ds(rm, vd, d, dx => +x = dx;
        x_ifi(U32.is_ge(sl, 100), acc, a => em(XXmmRR{260, x, x}, em(XXmmLoad{U32.add(32, x), 4, v_dp(sl)}, a)),
        a => em(XXmmRR{260, x, U32.sub(sl, 20)}, a)))
    case IUn{d, 40, s}:
      +sl = x_gu(vd, s, rm)
      v_ds(rm, vd, d, dx => +x = dx;
        em(XXmmRR{260, x, x}, em(XXmmRR{v_vx(v_rg(sl, 0), 5), x, 1}, em(XXmmRR{v_vx(1, 6), 1, 1}, v_ld(sl, 0, acc)))))
    case IUn{d, 2, s}:
      +sl = x_gu(vd, s, rm)
      v_ds(rm, vd, d, dx => em(XXmmRR{v_vx(v_rg(sl, 0), 6), dx, 1},
        em(XXmmLoad{49, 0, 0}, em(XExtReloc{1, "", 2147483648}, em(XExtReloc{2, "", 0}, v_ld(sl, 0, acc))))))
    case _: acc
def v4_loc_src(+rm: RaVec<U32>, +vd: Nat, +loc: U32, args: List<&2, U32>, +idx: U32) -> Bool:
  match args:
    case Nil{}: False{}
    case Con{r, t}:
      +rl = x_gu(vd, r, rm)
      Bool.or(Bool.and(U32.is_ne(rl, x_gu(vd, idx, rm)), U32.is_eq(rl, loc)),
        v4_loc_src(rm, vd, loc, t, U32.add(idx, 1)))
def v4_no_cycle(+rm: RaVec<U32>, +vd: Nat, +all: List<&2, U32>, args: List<&2, U32>, +idx: U32) -> Bool:
  match args:
    case Nil{}: True{}
    case Con{r, t}:
      +il = x_gu(vd, idx, rm)
      Bool.and(Bool.or(U32.is_eq(x_gu(vd, r, rm), il), Bool.not(v4_loc_src(rm, vd, il, all, 1))),
        v4_no_cycle(rm, vd, all, t, U32.add(idx, 1)))
def v4_tail_dir(+rm: RaVec<U32>, +vd: Nat, args: List<&2, U32>, +idx: U32, +acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match args:
    case Nil{}: acc
    case Con{r, t}:
      +rl = x_gu(vd, r, rm)
      +il = x_gu(vd, idx, rm)
      +dx = v_rg(il, 0)
      v4_tail_dir(rm, vd, t, U32.add(idx, 1), Bool.pick(List<&2, X64Inst>, U32.is_eq(rl, il), acc,
        v_st(il, dx, v_xio(True{}, U32.is_ge(rl, 100), dx, rl, acc))))
def v4_tail_mv(+rm: RaVec<U32>, +vd: Nat, +sbase: U32, +is_ld: Bool, args: List<&2, U32>, +idx: U32, +acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match args:
    case Nil{}: acc
    case Con{r, t}:
      +rl = x_gu(vd, r, rm)
      +il = x_gu(vd, idx, rm)
      +loc = Bool.pick(U32, is_ld, il, rl)
      v4_tail_mv(rm, vd, sbase, is_ld, t, U32.add(idx, 1), Bool.pick(List<&2, X64Inst>, U32.is_eq(rl, il), acc,
        v_mio(is_ld, U32.is_ge(loc, 100), 32, 4, loc, U32.add(sbase, U32.mul(idx, 32)), acc)))
def v4_avx_fn(+sv: Bool, sym: String, frame: U32, body: List<&2, X64Inst> -> List<&2, X64Inst>) -> X64Fn:
  a0 = x_ifi(sv, em(XMovRR{5, 4}, em(XPush{5}, Nil{})),
    a => em(XPush{11}, em(XPush{10}, em(XPush{9}, em(XPush{8}, a)))), a => a)
  a1 = em(XAluRI{5, 4, 4294967264}, em(XSubRsp{frame}, a0))
  a2 = x_ifi(sv, body(a1), a => em(XRet{},
      em(XPop{5}, em(XPop{8}, em(XPop{9}, em(XPop{10}, em(XPop{11}, em(XSubRsp{32}, em(XMovRR{4, 5}, a)))))))),
    a => em(XRet{}, em(XPop{5}, em(XMovRR{4, 5}, a))))
  X64Fn{sym, False{}, b5k_list_rev(X64Inst, a2)}
def x_emit_v4_fn(cal: V4Cal) -> X64Fn:
  V4Cal{_, +fid, +name, +ar, nregs, +ops, +tf} = cal
  v4_un_ra(X64Fn, b5k_regalloc_v4(IrFn{fid, name, ar, nregs, False{}, False{}, False{},
    Con{IrBlock{0, ops, TTailCall{fid, Con{0, tf}}}, Nil{}}}), rm_ => vd_ => sc_ => (+rm = rm_;
      +vd = vd_;
      +sc = sc_;
      +nc = v4_no_cycle(rm, vd, tf, tf, 1);
      +sbase = U32.add(32, U32.mul(sc, 32));
      +frame = x64_align16(U32.add(U32.add(sbase, 32), Bool.pick(U32, nc, 0, U32.mul(ar, 32))));
      +np = U32.to_nat(U32.sub(ar, 1));
      v4_avx_fn(False{}, String.append("$v8.", name), frame,
        a0 => a2 = opt_foldl2(~IrOp, ~RaVec<U32>, ~Nat, ~List<&2, X64Inst>,
          ~(r => v => op => a_1 => v4_emit_op(r, v, op, a_1)), rm, vd, ops,
            em(XLabel{1}, v4_io_params(True{}, rm, vd, np, 1, em(XJcc{4, 2}, em(XTestRR{6, 6}, a0)))));
        a4 = x_ifi(nc, a2, a => v4_tail_dir(rm, vd, tf, 1, a),
          a => v4_tail_mv(rm, vd, sbase, True{}, tf, 1, v4_tail_mv(rm, vd, sbase, False{}, tf, 1, a)));
        em(XXmmRR{14, 0, 0}, em(XLabel{2},
          v4_io_params(False{}, rm, vd, np, 1, em(XJcc{5, 1}, em(XAluRI{1, 6, 1}, a4))))))))
type V4Scan is Data:
  V4Scan{vmap: RaVec<U32>, fn_map: RaVec<String>, acc: List<&2, X64Fn>}
def v4_scan_one(cal: V4Cal, st: V4Scan) -> V4Scan:
  match cal st:
    case V4Cal{True{}, +fid, +name, +ar, nregs, ops, tf} V4Scan{vm, fm, acc}:
      V4Scan{x_su(8n, fid, ar, vm), ra_vec_set(String, 9n, U32.add(65536, fid), String.append("$v8.", name), fm),
        Con{x_emit_v4_fn(V4Cal{True{}, fid, name, ar, nregs, ops, tf}), acc}}
    case _ _: st
def v4_inv_mask(targs: List<&2, U32>, +idx: U32, +m: U32) -> U32:
  match targs:
    case Nil{}: m
    case Con{a, t}: v4_inv_mask(t, U32.add(idx, 1),
      Bool.pick(U32, U32.is_eq(a, idx), U32.or(m, U32.shln(1, U32.to_nat(idx))), m))
def v4_v_ok(+ar: U32, +im: U32, +vd: Nat, +dm: RaVec<Bool>, +v: U32) -> Bool:
  Bool.pick(Bool, U32.is_lt(v, ar), Bool.or(U32.is_zero(v), U32.is_ne(U32.and(im, U32.shln(1, U32.to_nat(v))), 0)),
    x_gb(vd, v, dm))
type V4Split is Data:
  V4Split{ok: Bool, setup: List<&2, IrOp>, w: U32, cfid: U32, cnt: U32, fargs: List<&2, U32>, post: List<&2, IrOp>,
    defs: List<&2, U32>}
def v4_split_ops(+vmap: RaVec<U32>, +ar: U32, +im: U32, +vd: Nat, ops: List<&2, IrOp>, +dm: RaVec<Bool>, +srev: List<&2,
  IrOp>, +drev: List<&2, U32>) -> V4Split:
  match ops:
    case Nil{}: V4Split{False{}, Nil{}, 0, 0, 0, Nil{}, Nil{}, Nil{}}
    case Con{ICallDirect{w, +cfid, Con{+cnt, +fargs}}, rest}:
      +car = x_gu(8n, cfid, vmap)
      V4Split{Bool.and(Bool.and(U32.is_ne(car, 0), U32.is_eq(b5k_u32_list_len(fargs), U32.sub(car, 1))),
        Bool.and(U32.is_lt(cnt, ar), U32.is_ne(U32.and(im, U32.shln(1, U32.to_nat(cnt))), 0))),
        b5k_list_rev(IrOp, srev), w, cfid, cnt, fargs, rest, b5k_list_rev(U32, drev)}
    case Con{IConst{+d, v}, t}:
      v4_split_ops(vmap, ar, im, vd, t, x_sb(vd, d, dm), Con{IConst{d, v}, srev}, Con{d, drev})
    case Con{IFlt{+d, b}, t}: v4_split_ops(vmap, ar, im, vd, t, x_sb(vd, d, dm), Con{IFlt{d, b}, srev}, Con{d, drev})
    case Con{ICopy{+d, +s}, t}:
      Bool.pick(V4Split, v4_v_ok(ar, im, vd, dm, s),
        v4_split_ops(vmap, ar, im, vd, t, x_sb(vd, d, dm), Con{ICopy{d, s}, srev}, Con{d, drev}),
        V4Split{False{}, Nil{}, 0, 0, 0, Nil{}, Nil{}, Nil{}})
    case Con{IBin{+d, bop, +l, +r}, t}:
      Bool.pick(V4Split, Bool.and(v4_v_ok(ar, im, vd, dm, l), v4_v_ok(ar, im, vd, dm, r)),
        v4_split_ops(vmap, ar, im, vd, t, x_sb(vd, d, dm), Con{IBin{d, bop, l, r}, srev},
        Con{d, drev}), V4Split{False{}, Nil{}, 0, 0, 0, Nil{}, Nil{}, Nil{}})
    case Con{IUn{+d, uop, +s}, t}:
      Bool.pick(V4Split, v4_v_ok(ar, im, vd, dm, s),
        v4_split_ops(vmap, ar, im, vd, t, x_sb(vd, d, dm), Con{IUn{d, uop, s}, srev}, Con{d, drev}),
        V4Split{False{}, Nil{}, 0, 0, 0, Nil{}, Nil{}, Nil{}})
    case Con{ICmp{+d, cop, +l, +r}, t}:
      Bool.pick(V4Split, Bool.and(v4_v_ok(ar, im, vd, dm, l), v4_v_ok(ar, im, vd, dm, r)),
        v4_split_ops(vmap, ar, im, vd, t, x_sb(vd, d, dm), Con{ICmp{d, cop, l, r}, srev},
        Con{d, drev}), V4Split{False{}, Nil{}, 0, 0, 0, Nil{}, Nil{}, Nil{}})
    case _: V4Split{False{}, Nil{}, 0, 0, 0, Nil{}, Nil{}, Nil{}}
def v4_live_outs(+vd: Nat, +pu: RaVec<U32>, ds: List<&2, U32>, +acc: List<&2, U32>) -> List<&2, U32>:
  b5k_list_rev(U32, opt_foldl2(~U32, ~Nat, ~RaVec<U32>, ~List<&2, U32>, ~(v => p => +d => +a => Bool.pick(List<&2, U32>,
    Bool.and(U32.is_ne(x_gu(v, d, p), 0), Bool.not(x_in(d, a))), Con{d, a}, a)), vd, pu, ds, acc))
def v4_io_ir(+is_st: Bool, +boff: U32, +ptr: U32, xs: List<&2, U32>, +k: U32) -> List<&2, IrOp>:
  match xs:
    case Nil{}: Nil{}
    case Con{+v, t}:
      Con{Bool.pick(IrOp, is_st, IStore{ptr, U32.add(boff, U32.mul(k, 8)), v},
        ILoad{v, ptr, U32.add(boff, U32.mul(k, 8))}), v4_io_ir(is_st, boff, ptr, t, U32.add(k, 1))}
def v4_acc_cp(+ph2: Bool, targs: List<&2, U32>, +idx: U32, +nv: U32) -> List<&2, IrOp>:
  match targs:
    case Nil{}: Nil{}
    case Con{+a, +t}:
      Bool.pick(List<&2, IrOp>, U32.is_eq(a, idx), v4_acc_cp(ph2, t, U32.add(idx, 1), nv),
        Con{Bool.pick(IrOp, ph2, ICopy{idx, nv}, ICopy{nv, a}), v4_acc_cp(ph2, t, U32.add(idx, 1), U32.add(nv, 1))})
def v4_rw_b0(+sid: U32, +cid: U32, blks: List<&2, IrBlock>) -> List<&2, IrBlock>:
  match blks:
    case Con{IrBlock{0, ops, TBr{c, +tb, +eb}}, t}:
      Con{IrBlock{0, ops,
        TBr{c, Bool.pick(U32, U32.is_eq(tb, sid), cid, tb), Bool.pick(U32, U32.is_eq(eb, sid), cid, eb)}}, t}
    case bs: bs
def v4_build_caller(sp: V4Split, +fid: U32, name: String, +ar: U32, +nregs: U32, esc: Bool, eff: Bool, is_m: Bool,
  +blks: List<&2, IrBlock>, +sid: U32, +targs: List<&2, U32>) -> IrFn & Bool:
  match sp:
    case V4Split{False{}, _, _, _, _, _, _, _}: (IrFn{fid, name, ar, nregs, esc, eff, is_m, blks}, False{})
    case V4Split{True{}, setup, w, +cfid, cnt, +fargs, +post, defs}:
      +vd = ra_vd_of(U32.max(nregs, ar))
      +los = v4_live_outs(vd, x_inc_uses(vd, targs,
          opt_foldl(~IrOp, ~Nat, ~RaVec<U32>, ~(v1 => op => u1 => x_inc_uses(v1, opt_op_uses_list(op), u1)), vd, post,
          RVEmpty{})),
        defs, Nil{})
      +kf = b5k_u32_list_len(fargs)
      +ml = b5k_u32_list_len(los)
      +nb = U32.add(opt_blks_max_id(blks, 0), 1)
      +v = nregs
      +a_vs = opt_ww_seq(U32.to_nat(kf), U32.add(v, 18))
      +v_ac = U32.add(U32.add(v, 18), kf)
      +b8_ops: List<&2, IrOp> = [IConst{U32.add(v, 8), U32.mul(kf, 32)},
        IBin{U32.add(v, 9), 14, U32.add(v, 2), U32.add(v, 8)}, IConst{U32.add(v, 10), 3},
        IBin{U32.add(v, 11), 8, U32.add(v, 3), U32.add(v, 10)}, IBin{U32.add(v, 12), 14, U32.add(v, 9), U32.add(v, 11)}]
      +p4_ops: List<&2, IrOp> = [IConst{U32.add(v, 5), 2}, IBin{U32.add(v, 6), 8, U32.add(v, 3), U32.add(v, 5)},
        IBin{U32.add(v, 7), 14, U32.add(v, 2), U32.add(v, 6)}]
      +inc_ops: List<&2, IrOp> = [IConst{U32.add(v, 13), 1}, IBin{U32.add(v, 3), 0, U32.add(v, 3), U32.add(v, 13)},
        ICmp{U32.add(v, 14), 2, U32.add(v, 3), v}]
      b_chk: IrBlock = IrBlock{nb, [IConst{v, 8}, ICmp{U32.add(v, 1), 5, 0, v}],
        TBr{U32.add(v, 1), U32.add(nb, 1), sid}}
      b_ini: IrBlock = IrBlock{U32.add(nb, 1), [IAlloca{U32.add(v, 2), U32.add(U32.mul(kf, 4), U32.mul(ml, 8))},
        IConst{U32.add(v, 3), 0}],
        TJmp{U32.add(nb, 2)}}
      s_lo = Bool.pick(List<&2, IrOp>, U32.is_zero(ml), Nil{},
        b5k_list_app(IrOp, b8_ops, v4_io_ir(True{}, 0, U32.add(v, 12), los, 0)))
      b_set: IrBlock = IrBlock{U32.add(nb, 2), b5k_list_app(IrOp,
          Con{IBin{U32.add(v, 4), 1, 0, U32.add(v, 3)}, opt_map_ops_rm(False{}, RMZero{U32.add(v, 4)}, setup)},
          b5k_list_app(IrOp, p4_ops,
            b5k_list_app(IrOp, v4_io_ir(True{}, 65536, U32.add(v, 7), fargs, 0), b5k_list_app(IrOp, s_lo, inc_ops)))),
        TBr{U32.add(v, 14), U32.add(nb, 2), U32.add(nb, 3)}}
      b_cal: IrBlock = IrBlock{U32.add(nb, 3),
        [ICallDirect{U32.add(v, 15), U32.add(65536, cfid), [cnt, U32.add(v, 2)]}, IConst{U32.add(v, 3), 0}],
          TJmp{U32.add(nb, 4)}}
      e_lo = Bool.pick(List<&2, IrOp>, U32.is_zero(ml), Nil{},
        b5k_list_app(IrOp, b8_ops, v4_io_ir(False{}, 0, U32.add(v, 12), los, 0)))
      b_epi: IrBlock = IrBlock{U32.add(nb, 4), b5k_list_app(IrOp, Con{IBin{U32.add(v, 4), 1, 0, U32.add(v, 3)}, p4_ops},
          b5k_list_app(IrOp, v4_io_ir(False{}, 65536, U32.add(v, 7), a_vs, 0), b5k_list_app(IrOp, e_lo,
              b5k_list_app(IrOp, [IConst{U32.add(v, 16), 0}, ICallDirect{w, cfid, Con{U32.add(v, 16), a_vs}}],
                b5k_list_app(IrOp, opt_map_ops_rm(False{}, RMZero{U32.add(v, 4)}, post),
                  b5k_list_app(IrOp, v4_acc_cp(False{}, targs, 1, v_ac),
                b5k_list_app(IrOp, v4_acc_cp(True{}, targs, 1, v_ac), inc_ops))))))),
        TBr{U32.add(v, 14), U32.add(nb, 4), U32.add(nb, 5)}}
      b_don: IrBlock = IrBlock{U32.add(nb, 5), [IBin{U32.add(v, 17), 1, 0, v}],
        TTailCall{fid, Con{U32.add(v, 17), opt_ww_seq(U32.to_nat(U32.sub(ar, 1)), 1)}}}
      (IrFn{fid, name, ar, U32.add(v_ac, ar), esc, eff, is_m,
        b5k_list_app(IrBlock, v4_rw_b0(sid, nb, blks), [b_chk, b_ini, b_set, b_cal, b_epi, b_don])}, True{})
type V8Op is Data:
  V8Ir{op: IrOp}
  V8Lut{dst: U32, vs: List<&2, U32>}
  V8Sel{dst: U32, cop: U32, lhs: U32, rhs: U32, tval: U32, eval: U32}
type V8Cmp is Data:
  V8Cmp{v: U32, a: U32, b: U32}
type V8Arm is Data:
  V8Arm{ok: Bool, d: U32, j: U32, b: U32}
type V8Cls is Data:
  V8Cls{ok: Bool, pt: U32, pk: U32, bi: U32, invs: List<&2, U32>}
type V8LutHit is Data:
  V8LutHit{ok: Bool, dst: U32, join: U32, vs: List<&2, U32>}
type V8Lin is Data:
  V8Lin{ok: Bool, ops_rev: List<&2, V8Op>, targs: List<&2, U32>, cmp_d: U32, cmp_t: U32, cmp_bt: U32, nv: U32}
type V8Red is Data:
  V8Red{ok: Bool, fid: U32, name: String, ar: U32, nregs: U32, sid: U32, lt_p: U32, pt_p: U32, pk_p: U32, bt_p: U32,
    bi_p: U32, invs: List<&2, U32>, ops: List<&2, V8Op>, res_v: U32}
type V8Pure is Data:
  V8Pure{ok: Bool, ops: List<&2, V8Op>}
def v8r_no_red() -> V8Red: V8Red{False{}, 0, "", 0, 0, 0, 0, 0, 0, 0, 0, Nil{}, Nil{}, 0}
def v8r_cm_walk(+vd: Nat, blks: List<&2, IrBlock>, ops: List<&2, IrOp>, cm: RaVec<U32>) -> RaVec<U32>:
  match blks ops:
    case Nil{} Nil{}: cm
    case Con{IrBlock{_, ops1, _}, t} Nil{}: v8r_cm_walk(vd, t, ops1, cm)
    case _ Con{IConst{d, val}, ot}: v8r_cm_walk(vd, blks, ot, x_su(vd, d, U32.add(val, 1), cm))
    case _ Con{_, ot}: v8r_cm_walk(vd, blks, ot, cm)
def vr_co(+is_z: Bool, +vd: Nat, +cm: RaVec<U32>, ops: List<&2, IrOp>, +c: U32, +k: U32, +tb: U32, +eb: U32) -> V8Cmp:
  match ops:
    case Nil{}: V8Cmp{0, 0, 0}
    case Con{ICmp{d, +cop, +a, +b}, t}:
      +v1 = Bool.pick(U32, is_z,
        Bool.pick(U32, U32.is_eq(x_gu(vd, b, cm), 1), U32.add(a, 1),
          Bool.pick(U32, U32.is_eq(x_gu(vd, a, cm), 1), U32.add(b, 1), 0)),
        Bool.pick(U32, U32.is_eq(a, k), x_gu(vd, b, cm), Bool.pick(U32, U32.is_eq(b, k), x_gu(vd, a, cm), 0)))
      +is0 = U32.is_zero(cop)
      Bool.pick(V8Cmp, Bool.and(Bool.and(U32.is_eq(d, c), U32.is_le(cop, 1)), U32.is_ne(v1, 0)),
        V8Cmp{v1, Bool.pick(U32, is0, tb, eb), Bool.pick(U32, is0, eb, tb)}, vr_co(is_z, vd, cm, t, c, k, tb, eb))
    case Con{_, t}: vr_co(is_z, vd, cm, t, c, k, tb, eb)
def v8r_cmp_eq(vd: Nat, cm: RaVec<U32>, ops: List<&2, IrOp>, +c: U32, +k: U32, +tb: U32, +eb: U32) -> V8Cmp:
  Bool.pick(V8Cmp, U32.is_eq(c, k), V8Cmp{1, eb, tb}, vr_co(False{}, vd, cm, ops, c, k, tb, eb))
def v8r_cmp_z(vd: Nat, cm: RaVec<U32>, ar: U32, ops: List<&2, IrOp>, +c: U32, +tb: U32, +eb: U32) -> V8Cmp:
  Bool.pick(V8Cmp, U32.is_lt(c, ar), V8Cmp{U32.add(c, 1), eb, tb}, vr_co(True{}, vd, cm, ops, c, 0, tb, eb))
def v8r_fcmp(ops: List<&2, IrOp>, +c: U32) -> V8Cmp:
  match ops:
    case Nil{}: V8Cmp{0, 0, 0}
    case Con{ICmp{d, +cop, l, r}, t}:
      Bool.pick(V8Cmp, Bool.and(U32.is_eq(d, c), Bool.and(U32.is_ge(cop, 8), U32.is_le(cop, 11))), V8Cmp{cop, l, r},
        v8r_fcmp(t, c))
    case Con{_, t}: v8r_fcmp(t, c)
def v8r_last_flt_lt(ops: List<&2, IrOp>, cur: V8Cmp) -> V8Cmp:
  match ops:
    case Nil{}: cur
    case Con{ICmp{d, 8, l, r}, t}: v8r_last_flt_lt(t, V8Cmp{U32.add(d, 1), l, r})
    case Con{_, t}: v8r_last_flt_lt(t, cur)
def v8r_arm_flt(ops: List<&2, IrOp>, +fv: U32, +fb: U32, +dst: U32) -> V8Arm:
  match ops:
    case Nil{}: V8Arm{U32.is_ne(dst, 0), U32.sub(dst, 1), 0, fb}
    case Con{IFlt{+d, b}, t}: v8r_arm_flt(t, U32.add(d, 1), b, U32.add(d, 1))
    case Con{ICopy{d, s}, t}:
      Bool.pick(V8Arm, U32.is_eq(U32.add(s, 1), fv), v8r_arm_flt(t, fv, fb, U32.add(d, 1)), V8Arm{False{}, 0, 0, 0})
    case _: V8Arm{False{}, 0, 0, 0}
def vr_ua(-R: Type, a: V8Arm, k: Bool -> U32 -> U32 -> U32 -> R) -> R:
  V8Arm{ok, d, j, b} = a
  k(ok, d, j, b)
def vr_uc(-R: Type, c: V8Cmp, k: U32 -> U32 -> U32 -> R) -> R:
  V8Cmp{v, a, b} = c
  k(v, a, b)
def vr_up(-R: Type, p: V8Pure, k: Bool -> List<&2, V8Op> -> R) -> R:
  V8Pure{ok, ops} = p
  k(ok, ops)
def vr_ul(-R: Type, l: V8Lin, k: Bool -> List<&2, V8Op> -> List<&2, U32> -> U32 -> U32 -> U32 -> U32 -> R) -> R:
  V8Lin{ok, ops, ta, cd, ct, cbt, nv} = l
  k(ok, ops, ta, cd, ct, cbt, nv)
def v8r_last_dst(ops: List<&2, IrOp>, cur: U32) -> U32:
  match ops:
    case Nil{}: cur
    case Con{IFlt{d, _}, t}: v8r_last_dst(t, U32.add(d, 1))
    case Con{ICopy{d, _}, t}: v8r_last_dst(t, U32.add(d, 1))
    case Con{IBin{d, _, _, _}, t}: v8r_last_dst(t, U32.add(d, 1))
    case Con{IUn{d, _, _}, t}: v8r_last_dst(t, U32.add(d, 1))
    case Con{_, t}: v8r_last_dst(t, cur)
def v8r_blk_arm(is_flt: Bool, blk: V8Blk) -> V8Arm:
  match is_flt blk:
    case True{} V8Blk{True{}, ops, TJmp{j}}:
      vr_ua(V8Arm, v8r_arm_flt(ops, 0, 0, 0), ok => d => _ => b => V8Arm{ok, d, j, b})
    case False{} V8Blk{True{}, ops, TJmp{j}}: (+ld = v8r_last_dst(ops, 0); V8Arm{U32.is_ne(ld, 0), ld, j, 0})
    case _ _: V8Arm{False{}, 0, 0, 0}
def v8r_try_lut_go(n: Nat, ok: Bool, blk: V8Blk, +vd: Nat, +cm: RaVec<U32>, +blks: List<&2, IrBlock>, +k: U32,
  +idx: U32, +res: U32, +join: U32, acc: List<&2, U32>) -> V8LutHit:
  match n ok blk:
    case _ False{} _: V8LutHit{False{}, 0, 0, Nil{}}
    case 0n True{} b:
      vr_ua(V8LutHit, v8r_blk_arm(True{}, b),
        aok => ad => aj => _ => V8LutHit{Bool.and(aok, Bool.and(U32.is_eq(ad, res), U32.is_eq(aj, join))), res, join,
          b5k_list_rev(U32, acc)})
    case 1n+p True{} V8Blk{True{}, ops, TBr{c, tb, eb}}:
      vr_uc(V8LutHit, v8r_cmp_eq(vd, cm, ops, c, k, tb, eb),
        ev => ea => neb => vr_ua(V8LutHit, v8r_blk_arm(True{}, vr_gb(ea, blks)), aok => ad_ => aj_ => ab => (+ad = ad_;
            +aj = aj_;
            sok = Bool.and(Bool.and(U32.is_eq(ev, U32.add(idx, 1)), aok),
              Bool.or(U32.is_zero(idx), Bool.and(U32.is_eq(ad, res), U32.is_eq(aj, join))));
            v8r_try_lut_go(p, sok, vr_gb(neb, blks), vd, cm, blks, k, U32.add(idx, 1), ad, aj, Con{ab, acc}))))
    case _ _ _: V8LutHit{False{}, 0, 0, Nil{}}
def v8r_rw_dst(+dst_h: U32, +new_d: U32,
  +d: U32) -> U32: Bool.pick(U32, Bool.and(U32.is_ne(dst_h, 0), U32.is_eq(d, U32.sub(dst_h, 1))), new_d, d)
def v8r_emit_pure(+vd: Nat, +cm: RaVec<U32>, ops: List<&2, IrOp>, +in_br: Bool, +dst_h: U32, +new_d: U32, acc: List<&2,
  V8Op>) -> V8Pure:
  match ops:
    case Nil{}: V8Pure{True{}, acc}
    case Con{IConst{_, _}, t}: v8r_emit_pure(vd, cm, t, in_br, dst_h, new_d, acc)
    case Con{ICmp{_, _, _, _}, t}: v8r_emit_pure(vd, cm, t, in_br, dst_h, new_d, acc)
    case Con{IFlt{d, b}, t}:
      v8r_emit_pure(vd, cm, t, in_br, dst_h, new_d, Con{V8Ir{IFlt{v8r_rw_dst(dst_h, new_d, d), b}}, acc})
    case Con{ICopy{d, s}, t}:
      v8r_emit_pure(vd, cm, t, in_br, dst_h, new_d, Con{V8Ir{ICopy{v8r_rw_dst(dst_h, new_d, d), s}}, acc})
    case Con{IBin{_, 1, 0, r}, t}:
      Bool.pick(V8Pure, U32.is_eq(x_gu(vd, r, cm), 2), v8r_emit_pure(vd, cm, t, in_br, dst_h, new_d, acc),
        V8Pure{False{}, Nil{}})
    case Con{IBin{_, 15, 0, r}, t}:
      Bool.pick(V8Pure, U32.is_eq(x_gu(vd, r, cm), 2), v8r_emit_pure(vd, cm, t, in_br, dst_h, new_d, acc),
        V8Pure{False{}, Nil{}})
    case Con{IBin{d, +bop, l, r}, t}:
      Bool.pick(V8Pure, Bool.and(U32.is_ge(bop, 10), U32.is_le(bop, 13)),
        v8r_emit_pure(vd, cm, t, in_br, dst_h, new_d, Con{V8Ir{IBin{v8r_rw_dst(dst_h, new_d, d), bop, l, r}}, acc}),
        V8Pure{False{}, Nil{}})
    case Con{IUn{d, +uop, s}, t}:
      Bool.pick(V8Pure, Bool.or(U32.is_eq(uop, 2), U32.is_eq(uop, 3)), v8r_emit_pure(vd, cm, t, in_br, dst_h, new_d,
        Con{V8Ir{IUn{v8r_rw_dst(dst_h, new_d, d), Bool.pick(U32, Bool.and(in_br, U32.is_eq(uop, 3)), 40, uop), s}},
        acc}), V8Pure{False{}, Nil{}})
    case _: V8Pure{False{}, Nil{}}
def v8r_un_lut(-R: Type, h: V8LutHit, k: Bool -> U32 -> U32 -> List<&2, U32> -> R) -> R:
  V8LutHit{ok, d, j, vs} = h
  k(ok, d, j, vs)
type V8BrPrep is Data:
  V8BrPrep{lok: Bool, lhd: U32, lhj: U32, lhvs: List<&2, U32>, acc1: List<&2, V8Op>, sok: Bool, fcv: U32, fca: U32,
    fcb: U32, dh: U32, jn: U32}
def v8r_br_prep(pr: V8Pure, eq: V8Cmp, fc: V8Cmp, +ja1: V8Arm, ja2: V8Arm, vd: Nat, cm: RaVec<U32>, +blks: List<&2,
  IrBlock>, k: U32, bid: U32) -> V8BrPrep:
  V8Pure{+pok, acc1} = pr
  V8Cmp{eq_v, _, _} = eq
  V8Cmp{+fcv, fca, fcb} = fc
  V8Arm{ja1_ok, _, _, _} = ja1
  +is_lut = U32.is_eq(eq_v, 1)
  vr_ua(V8BrPrep, Bool.pick(V8Arm, ja1_ok, ja1, ja2), ja_ok => dh => jn => _ => v8r_un_lut(V8BrPrep,
    v8r_try_lut_go(8n, Bool.and(pok, is_lut), vr_gb(bid, blks), vd, cm, blks, k, 0, 0, 0, Nil{}),
    lok => lhd => lhj => lhvs => V8BrPrep{lok, lhd, lhj, lhvs, acc1,
    Bool.and(Bool.and(pok, Bool.not(is_lut)), Bool.and(U32.is_ne(fcv, 0), ja_ok)), fcv, fca, fcb, dh, jn}))
def v8r_br_fin(bp: V8BrPrep, r2: V8Lin, +stop: U32, +dst_h: U32, +new_d: U32, +nv: U32) -> V8Lin:
  V8BrPrep{+lok, lhd, lhj, lhvs, acc1, _, fcv, fca, fcb, dh, +jn} = bp
  V8Lin{r2_ok, r2_ops, _, _, _, _, r2_nv} = r2
  +sd = v8r_rw_dst(Bool.pick(U32, U32.is_eq(jn, stop), dst_h, 0), new_d, U32.sub(dh, 1))
  V8Lin{Bool.or(lok, r2_ok), Bool.pick(List<&2, V8Op>, lok, Con{V8Lut{lhd, lhvs}, acc1},
    Con{V8Sel{sd, fcv, fca, fcb, nv, U32.add(nv, 1)}, r2_ops}), Nil{}, Bool.pick(U32, lok, lhj, jn), 0, 0,
      Bool.pick(U32, lok, nv, r2_nv)}
def v8r_un_brp(-R: Type, bp: V8BrPrep, k: List<&2, V8Op> -> Bool -> U32 -> U32 -> R) -> R:
  V8BrPrep{_, _, _, _, acc1, sok, _, _, _, dh, jn} = bp
  k(acc1, sok, dh, jn)
def vr_ln(fuel: Nat, go: Bool, blk: V8Blk, +vd: Nat, +cm: RaVec<U32>, +fid: U32, +blks: List<&2, IrBlock>, +k: U32,
  +stop: U32, +dst_h: U32, +new_d: U32, +in_br: Bool, +bid: U32, +acc: List<&2, V8Op>, +nv: U32) -> V8Lin:
  match fuel go blk:
    case _ False{} _: V8Lin{False{}, Nil{}, Nil{}, 0, 0, 0, nv}
    case 0n _ _: V8Lin{False{}, Nil{}, Nil{}, 0, 0, 0, nv}
    case 1n+p True{} V8Blk{True{}, ops, TJmp{+tgt}}:
      vr_up(V8Lin, v8r_emit_pure(vd, cm, ops, in_br, Bool.pick(U32, U32.is_eq(tgt, stop), dst_h, 0), new_d, acc),
        pok => pops => Bool.pick(V8Lin, U32.is_eq(bid, stop), V8Lin{True{}, acc, Nil{}, 0, 0, 0, nv},
        vr_ln(p, pok, vr_gb(tgt, blks), vd, cm, fid, blks, k, stop, dst_h, new_d, in_br, tgt, pops, nv)))
    case 1n+p0 True{} V8Blk{True{}, +ops, TBr{+a0, +tb, +eb}}:
      +p = p0
      +bp = v8r_br_prep(v8r_emit_pure(vd, cm, ops, in_br, 0, 0, acc), v8r_cmp_eq(vd, cm, ops, a0, k, tb, eb),
        v8r_fcmp(ops, a0),
        v8r_blk_arm(False{}, vr_gb(tb, blks)), v8r_blk_arm(False{}, vr_gb(eb, blks)), vd, cm, blks, k, bid)
      r2 = v8r_un_brp(V8Lin, bp, acc1 => sok => dh_ => jn_ => (+dh = dh_;
          +jn = jn_;
          vr_ul(V8Lin,
            vr_ln(p, sok, vr_gb(tb, blks), vd, cm, fid, blks, k, jn, dh, nv, True{}, tb, acc1, U32.add(nv, 2)),
            r1_ok => r1_ops => _ => _ => _ => _ => r1_nv => vr_ln(p, r1_ok, vr_gb(eb, blks), vd, cm, fid, blks,
              k, jn, dh, U32.add(nv, 1), True{}, eb, r1_ops, r1_nv))))
      vr_ul(V8Lin, v8r_br_fin(bp, r2, stop, dst_h, new_d, nv),
        ok => n_acc => _ => n_bid_ => _ => _ => n_nv => (+n_bid = n_bid_;
          Bool.pick(V8Lin, U32.is_eq(bid, stop), V8Lin{True{}, acc, Nil{}, 0, 0, 0, nv},
            vr_ln(p, ok, vr_gb(n_bid, blks), vd, cm, fid, blks, k, stop, dst_h, new_d, in_br, n_bid, n_acc, n_nv))))
    case 1n+p True{} V8Blk{True{}, +ops, TTailCall{tfid, args}}:
      vr_up(V8Lin, v8r_emit_pure(vd, cm, ops, in_br, 0, 0, acc),
        pok => pops => vr_uc(V8Lin, v8r_last_flt_lt(ops, V8Cmp{0, 0, 0}), cd1_ => lta => ltb => ( +cd1 = cd1_;
        Bool.pick(V8Lin, U32.is_eq(bid, stop), V8Lin{True{}, acc, Nil{}, 0, 0, 0, nv},
        V8Lin{Bool.and(Bool.and(U32.is_eq(stop, 4294967295), U32.is_eq(tfid, fid)), Bool.and(pok, U32.is_ne(cd1, 0))),
        pops, args, U32.sub(cd1, 1), lta, ltb, nv}))))
    case 1n+p True{} _:
      Bool.pick(V8Lin, U32.is_eq(bid, stop), V8Lin{True{}, acc, Nil{}, 0, 0, 0, nv},
        V8Lin{False{}, Nil{}, Nil{}, 0, 0, 0, nv})
def v8r_classify(tf: List<&2, U32>, tt: List<&2, U32>, go: Bool, +lt_p: U32, +cmp_d: U32, +cmp_t: U32, +cmp_bt: U32,
  +k_reg: U32, +idx: U32, +pt: U32, +pk: U32, +bi: U32, +invs: List<&2, U32>) -> V8Cls:
  match tf tt go:
    case _ _ False{}: V8Cls{False{}, 0, 0, 0, Nil{}}
    case Nil{} Nil{} True{}: V8Cls{Bool.and(U32.is_ne(pt, 0), Bool.or(U32.is_zero(pk), U32.is_ne(bi, 0))), pt, pk, bi,
      b5k_list_rev(U32, invs)}
    case Con{+af, rf} Con{+at, rt} True{}:
      +is_lt = U32.is_eq(idx, lt_p)
      +is_pt = Bool.and(Bool.not(is_lt), U32.is_eq(af, cmp_t))
      +is_pk = Bool.and(Bool.not(Bool.or(is_lt, is_pt)), U32.is_eq(af, k_reg))
      +is_id = Bool.and(Bool.not(Bool.or(is_lt, Bool.or(is_pt, is_pk))), U32.is_eq(af, idx))
      +ok = Bool.or(Bool.and(is_lt, U32.is_eq(af, cmp_d)), Bool.or(is_pt, Bool.or(is_pk, is_id)))
      +is_inv = Bool.and(is_id, Bool.and(U32.is_ne(idx, cmp_bt), U32.is_eq(at, idx)))
      +is_bi = Bool.and(is_id, Bool.and(U32.is_ne(idx, cmp_bt), U32.is_ne(at, idx)))
      v8r_classify(rf, rt, ok, lt_p, cmp_d, cmp_t, cmp_bt, k_reg, U32.add(idx, 1), Bool.pick(U32, is_pt, idx, pt),
        Bool.pick(U32, is_pk, idx, pk), Bool.pick(U32, is_bi, idx, bi),
          Bool.pick(List<&2, U32>, is_inv, Con{idx, invs}, invs))
    case _ _ _: V8Cls{False{}, 0, 0, 0, Nil{}}
def v8r_match_cls(cls: V8Cls, fid: U32, name: String, +ar: U32, nv1: U32, sid: U32, lt_p: U32, +cbt: U32, cbt2: U32,
  k_reg: U32, ftargs: List<&2, U32>, fops: List<&2, V8Op>, ct: U32) -> V8Red:
  V8Cls{cok, +pt, pk, bi, invs} = cls
  V8Red{Bool.and(Bool.and(U32.is_eq(x_unth(ftargs, 0n), k_reg), U32.is_eq(cbt2, pt)),
    Bool.and(cok, Bool.and(U32.is_ge(cbt, 1), U32.is_lt(cbt, ar)))), fid, name, ar, nv1, sid, lt_p, pt, pk, cbt, bi,
    invs, b5k_list_rev(V8Op, fops), ct}
def v8r_match_lin(+vd: Nat, +cm: RaVec<U32>, +fid: U32, name: String, +ar: U32, nregs: U32, +blks: List<&2, IrBlock>,
  sid: U32, blk: V8Blk) -> V8Red:
  match blk:
    case V8Blk{True{}, +ops, TBr{c, tb, eb}}:
      +k1 = v8a_in_find_dec(vd, cm, 0, ops)
      +k_reg = U32.sub(k1, 1)
      vr_uc(V8Red, v8r_cmp_z(vd, cm, ar, ops, c, tb, eb), l1 => ca0 => cb => (+lt1 = l1; +ca = ca0;
        (+lt_p = U32.sub(lt1, 1); +cb_1 = cb; l1_1 = vr_ln(64n,
          Bool.and(U32.is_ne(k1, 0), Bool.and(U32.is_gt(lt1, 1), U32.is_lt(U32.sub(lt1, 1), ar))),
          vr_gb(ca, blks), vd, cm, fid, blks, k_reg, 4294967295, 0, 0, False{}, ca, Nil{}, nregs); vr_ul(V8Red, l1_1,
              ok1 => fops => ftargs_p => cd => ct => cbt => nv1_p => (+ftargs = ftargs_p; +nv1 = nv1_p; low_if(V8Red,
                Bool.and(ok1, U32.is_ne(b5k_u32_list_len(ftargs), 0)),
                  _ => (+ct_1 = ct; +cbt_1 = cbt; +ftargs_1 = ftargs; l2 = vr_ln(64n, True{}, vr_gb(cb_1, blks),
                    vd, cm, fid, blks, (blk = vr_gb(cb_1, blks); x_un_v8b(U32, blk,
                        ok_v => bops => _ => low_if(U32, ok_v,
                          _ => (+k2 = v8a_in_find_dec(vd, cm, 0, bops); Bool.pick(U32, U32.is_ne(k2, 0), U32.sub(k2, 1),
                            k_reg)),
                            _ => k_reg))), 4294967295, 0, 0, False{}, cb_1, Nil{}, nv1); vr_ul(V8Red, l2,
                              ok2 => _ => ttargs_p => _ => _ => cbt2 => _ => (+ttargs = ttargs_p; low_if(V8Red,
                                Bool.and(ok2, U32.is_ne(b5k_u32_list_len(ttargs), 0)),
                                  _ => v8r_match_cls(v8r_classify(low_drop(U32, 1n, ftargs_1),
                                    low_drop(U32, 1n, ttargs), True{}, lt_p, cd, ct_1, cbt_1, k_reg, 1, 0, 0, 0, Nil{}),
                                      fid, name, ar, nv1, sid, lt_p, cbt_1, cbt2, k_reg, ftargs_1, fops, ct_1),
                                        _ => v8r_no_red())))), _ => v8r_no_red()))))))
    case _: v8r_no_red()
def v8r_skip_z(blk: V8Blk, vd: Nat, cm: RaVec<U32>, ar: U32, bid: U32) -> U32:
  match blk:
    case V8Blk{True{}, ops, TBr{c, tb, eb}}:
      vr_uc(U32, v8r_cmp_z(vd, cm, ar, ops, c, tb, eb), zv => _ => zb => Bool.pick(U32, U32.is_eq(zv, 1), zb, bid))
    case _: bid
def v8r_match_b0(blk: V8Blk, +vd: Nat, +cm: RaVec<U32>, fid: U32, name: String, +ar: U32, nregs: U32, +blks: List<&2,
  IrBlock>) -> V8Red:
  match blk:
    case V8Blk{True{}, ops, TBr{c, tb, eb}}:
      vr_uc(V8Red, v8r_cmp_z(vd, cm, ar, ops, c, tb, eb), zv => _ => nzb_ => (+nzb = nzb_;
        low_if(V8Red, Bool.and(Bool.and(U32.is_ge(ar, 4), U32.is_le(ar, 20)), U32.is_eq(zv, 1)),
        _ => v8r_match_lin(vd, cm, fid, name, ar, nregs, blks, nzb,
        vr_gb(v8r_skip_z(vr_gb(nzb, blks), vd, cm, ar, nzb), blks)), _ => v8r_no_red())))
    case _: v8r_no_red()
def v8r_match_fn(f: IrFn) -> V8Red:
  match f:
    case IrFn{fid, name, +ar, +nregs, _, False{}, False{}, +blks}:
      +vd = ra_vd_of(U32.max(nregs, ar))
      v8r_match_b0(vr_gb(0, blks), vd, v8r_cm_walk(vd, blks, Nil{}, RVEmpty{}), fid, name, ar, nregs, blks)
    case _: v8r_no_red()
def v8r_dummy_ops(ops: List<&2, V8Op>) -> List<&2, IrOp>:
  match ops:
    case Nil{}: Nil{}
    case Con{V8Ir{IUn{d, 40, s}}, t}: Con{IUn{d, 3, s}, v8r_dummy_ops(t)}
    case Con{V8Ir{op}, t}: Con{op, v8r_dummy_ops(t)}
    case Con{V8Lut{d, _}, t}: Con{IFlt{d, 0}, v8r_dummy_ops(t)}
    case Con{V8Sel{+d, _, l, r, tv, ev}, t}: Con{IBin{d, 10, l, r}, Con{IBin{d, 10, tv, ev}, v8r_dummy_ops(t)}}
def v8_emit_invs(+base: U32, +off0: U32, +rm: RaVec<U32>, +vd: Nat, invs: List<&2, U32>, +m: U32, +acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  match invs:
    case Nil{}: acc
    case Con{p, t}:
      +loc = x_gu(vd, p, rm)
      v8_emit_invs(base, off0, rm, vd, t, U32.add(m, 1), Bool.pick(List<&2, X64Inst>, U32.is_zero(loc), acc,
        v_mio(True{}, U32.is_ge(loc, 100), 48, base, loc, U32.add(off0, U32.mul(m, 4)), acc)))
def vr_eo(+rm: RaVec<U32>, +vd: Nat, op: V8Op, +acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match op:
    case V8Ir{ir}: v4_emit_op(rm, vd, ir, acc)
    case V8Lut{d, vs}:
      v_ds(rm, vd, d, dx => em(XXmmLoad{U32.add(32, dx), 0, 0},
          opt_foldl0(~U32, ~List<&2, X64Inst>, ~(v => a => em(XExtReloc{1, "", v}, a)), vs,
            em(XExtReloc{2, "", 0}, acc))))
    case V8Sel{d, +cop, l, r, tv, ev}:
      +ll = x_gu(vd, l, rm)
      +rl = x_gu(vd, r, rm)
      +tl = x_gu(vd, tv, rm)
      +el = x_gu(vd, ev, rm)
      +lx = v_rg(ll, 0)
      +rx = v_rg(rl, 1)
      +sw = U32.is_ge(cop, 10)
      a_c = em(XXmmRR{v_vx(Bool.pick(U32, sw, rx, lx),
        Bool.pick(U32, Bool.or(U32.is_eq(cop, 8), U32.is_eq(cop, 10)), 8, 9)), 1,
        Bool.pick(U32, sw, lx, rx)}, v_ld(rl, 1, v_ld(ll, 0, acc)))
      v_ds(rm, vd, d, dx => +x = dx;
        +ex = v_rg(el, Bool.pick(U32, U32.is_ge(tl, 100), x, 0));
        em(XXmmRR{v_vx(ex, 12), x, v_rg(tl, 0)}, v_ld(tl, 0, v_ld(el, ex, a_c))))
def v8r_emit_lane(n: Nat, +has_idx: Bool, +k: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match n:
    case 0n: acc
    case 1n+p:
      +lbl = U32.add(k, 10)
      a1 = em(XJcc{6, lbl}, em(XXmmRR{5, 0, 1}, em(XXmmLoad{1, 4, U32.mul(k, 4)}, acc)))
      a2 = em(XLabel{lbl}, x_eif(has_idx, XMovRI32{0, k}, em(XXmmRR{7, 0, 1}, a1)))
      v8r_emit_lane(p, has_idx, U32.sub(k, 1), a2)
def x_emit_v8r_fn(red: V8Red) -> X64Fn:
  V8Red{_, fid, +name, ar, nregs, _, _, _, pk_p, _, _, +invs, +ops, +res_v} = red
  +has_idx = U32.is_ne(pk_p, 0)
  v4_un_ra(X64Fn, b5k_regalloc_v4(IrFn{fid, name, ar, nregs, False{}, False{}, False{},
    Con{IrBlock{0, v8r_dummy_ops(ops), TRet{res_v}}, Nil{}}}), rm_ => vd_ => sc => (+rm = rm_;
      +vd = vd_;
      v4_avx_fn(False{}, String.append("$v8r.", name), x64_align16(U32.add(64, U32.mul(sc, 32))),
        a0 => a1 = opt_foldl2(~V8Op, ~RaVec<U32>, ~Nat, ~List<&2, X64Inst>,
          ~(r => v => op => a => vr_eo(r, v, op, a)), rm, vd, ops, v8_emit_invs(6, 16, rm, vd, invs, 0, a0));
        +rl = x_gu(vd, res_v, rm);
        a2 = em(XXmmRR{14, 0, 0}, em(XXmmStore{4, 0, U32.add(48, v_rg(rl, 0))}, v_ld(rl, 0, a1)));
        a3 = x_eif(has_idx, XLoad{0, 6, 8}, em(XXmmLoad{0, 6, 0}, a2));
        x_eif(has_idx, XStore{6, 8, 0}, em(XXmmStore{6, 0, 32}, v8r_emit_lane(8n, has_idx, 7, a3))))))
def v8r_store_invs(+buf: U32, invs: List<&2, U32>, +m: U32) -> List<&2, IrOp>:
  match invs:
    case Nil{}: Nil{}
    case Con{p, t}: Con{IStore{buf, U32.add(65540, m), p}, v8r_store_invs(buf, t, U32.add(m, 1))}
def v8r_tc_args(n: Nat, +idx: U32, +lt_p: U32, +pt_p: U32, +pk_p: U32, +bt_p: U32, +bi_p: U32, +nbt: U32, +nbi: U32,
  +zv: U32) -> List<&2, U32>:
  match n:
    case 0n: Nil{}
    case 1n+p:
      a = Bool.pick(U32, U32.is_eq(idx, lt_p), zv,
        Bool.pick(U32, Bool.or(U32.is_eq(idx, bt_p), U32.is_eq(idx, pt_p)), nbt,
        Bool.pick(U32, Bool.and(U32.is_ne(pk_p, 0), Bool.or(U32.is_eq(idx, bi_p), U32.is_eq(idx, pk_p))), nbi, idx)))
      Con{a, v8r_tc_args(p, U32.add(idx, 1), lt_p, pt_p, pk_p, bt_p, bi_p, nbt, nbi, zv)}
def v8r_splice(red: V8Red, f: IrFn) -> IrFn & Bool:
  match red f:
    case V8Red{False{}, _, _, _, _, _, _, _, _, _, _, _, _, _} _: (f, False{})
    case V8Red{True{}, +fid, _, +ar, _, +sid, +lt_p, +pt_p, +pk_p, +bt_p, +bi_p, +invs, _, _} IrFn{_, name, _, +nregs,
      esc, eff, is_m, +blks}:
      +hi = U32.is_ne(pk_p, 0)
      +nb = U32.add(opt_blks_max_id(blks, 0), 1)
      +v = nregs
      +buf = U32.add(v, 2)
      +words = U32.add(2, U32.shrn(U32.add(b5k_u32_list_len(invs), 1), 1n))
      b_chk: IrBlock = IrBlock{nb, [IConst{v, 8}, ICmp{U32.add(v, 1), 0, 0, v}],
        TBr{U32.add(v, 1), U32.add(nb, 1), sid}}
      b_ini: IrBlock = IrBlock{U32.add(nb, 1),
        [IAlloca{buf, words}, IConst{U32.add(v, 3), 0}, ICmp{U32.add(v, 4), 0, lt_p, U32.add(v, 3)}],
        TBr{U32.add(v, 4), U32.add(nb, 2), U32.add(nb, 3)}}
      s0 = Bool.pick(List<&2, IrOp>, hi, [IStore{buf, 65536, bt_p}, IStore{buf, 1, bi_p}], [IStore{buf, 65536, bt_p}])
      s1 = Bool.pick(List<&2, IrOp>, hi, [IStore{buf, 65536, pt_p}, IStore{buf, 1, pk_p}], [IStore{buf, 65536, pt_p}])
      +nbt = U32.add(v, 6)
      +nbi = U32.add(v, 7)
      +zv = U32.add(v, 8)
      lds = Bool.pick(List<&2, IrOp>, hi, [ILoad{nbt, buf, 65536}, ILoad{nbi, buf, 1}, IConst{zv, 0}],
        [ILoad{nbt, buf, 65536}, IConst{zv, 0}])
      b_cal: IrBlock = IrBlock{U32.add(nb, 4), b5k_list_app(IrOp, v8r_store_invs(buf, invs, 0),
          Con{ICallDirect{U32.add(v, 5), U32.add(131072, fid), [buf]}, lds}),
        TTailCall{fid, Con{zv, v8r_tc_args(U32.to_nat(U32.sub(ar, 1)), 1, lt_p, pt_p, pk_p, bt_p, bi_p, nbt, nbi, zv)}}}
      (IrFn{fid, name, ar, U32.add(v, 9), esc, eff, is_m, b5k_list_app(IrBlock, v4_rw_b0(sid, nb, blks),
          [b_chk, b_ini, IrBlock{U32.add(nb, 2), s0, TJmp{U32.add(nb, 4)}},
            IrBlock{U32.add(nb, 3), s1, TJmp{U32.add(nb, 4)}}, b_cal])},
        True{})
def v8r_scan_one(red: V8Red, st: V4Scan) -> V4Scan:
  match red st:
    case V8Red{True{}, +fid, +name, ar, nregs, sid, lt_p, pt_p, pk_p, bt_p, bi_p, invs, ops, res_v} V4Scan{vm, fm, acc}:
      V4Scan{vm, ra_vec_set(String, 9n, U32.add(131072, fid), String.append("$v8r.", name), fm),
        Con{x_emit_v8r_fn(V8Red{True{}, fid, name, ar, nregs, sid, lt_p, pt_p, pk_p, bt_p, bi_p, invs, ops, res_v}),
        acc}}
    case _ _: st
def v4_try_batch_hdr(vmap: RaVec<U32>, +fid: U32, name: String, +ar: U32, nregs: U32, esc: Bool, eff: Bool, is_m: Bool,
  h: V4Hdr) -> IrFn & Bool:
  match h:
    case V4Hdr{True{}, vd, _, blks1, sid, sops, _, +tr}:
      v4_build_caller(v4_split_ops(vmap, ar, v4_inv_mask(tr, 1, 0), vd, sops, RVEmpty{}, Nil{}, Nil{}), fid, name, ar,
        nregs, esc, eff, is_m, blks1, sid, tr)
    case V4Hdr{False{}, _, _, blks1, _, _, _, _}: (IrFn{fid, name, ar, nregs, esc, eff, is_m, blks1}, False{})
type V8SpRes is Data:
  V8SpRes{fns: List<&2, IrFn>, bank: InlBank, any: Bool}
def v8r_sp_add(hit: Bool, f: IrFn, bank: InlBank, acc: List<&2, IrFn>, any: Bool) -> V8SpRes:
  match hit f bank:
    case True{} IrFn{+fid, nm, +ar, +nregs, esc, eff, is_m, +blks} InlBank{has, tr}:
      V8SpRes{Con{IrFn{fid, nm, ar, nregs, esc, eff, is_m, blks}, acc},
        opt_collect_put(U32.is_lt(fid, 2048), fid, ar, nregs, blks, has, tr), True{}}
    case False{} f1 b1: V8SpRes{Con{f1, acc}, b1, any}
def v8r_splice_all(fns: List<&2, IrFn>, st: V8SpRes) -> V8SpRes:
  match fns st:
    case Nil{} V8SpRes{acc, bank, any}: V8SpRes{b5k_list_rev(IrFn, acc), bank, any}
    case Con{+f, t} V8SpRes{acc, bank, any}:
      v8r_splice_all(t, ra_un_pair(IrFn, Bool, V8SpRes, v8r_splice(v8r_match_fn(f), f),
        f1 => hit => v8r_sp_add(hit, f1, bank, acc, any)))
def v8r_inl_pass(sp: V8SpRes) -> List<&2, IrFn>:
  match sp:
    case V8SpRes{fns, _, False{}}: fns
    case V8SpRes{fns, +bank, True{}}: opt_map_fns(FMMid{}, opt_map_fns(FMMsroa{},
        opt_map_fns(FMMid{}, opt_map_fns(FMInl{True{}, False{}, 6, bank}, opt_map_fns(FMMid{},
              opt_map_fns(FMMsroa{}, opt_map_fns(FMMid{}, opt_map_fns(FMInl{True{}, False{}, 6, bank}, fns))))))))
def v4_try_batch(vmap: RaVec<U32>, +f: IrFn) -> IrFn & Bool:
  match f:
    case IrFn{+fid, +name, +ar, +nregs, +esc, +eff, +is_m, blks}:
      v4_try_batch_hdr(vmap, fid, name, ar, nregs, esc, eff, is_m,
        v4_loop_hdr(IrFn{fid, name, ar, nregs, esc, eff, is_m, blks}))
def x64_lower_one_o2(small: Bool, +fn_map: RaVec<String>, +heap_off: U32, +r2s: X64R2Scan, rf: X64RotFn, acc: List<&2,
  X64Fn>) -> List<&2, X64Fn>:
  X64RotFn{+f2, t0d} = rf
  Con{x64_make_seg_wrapper(f2), x_lower_fn_o2_go(small, fn_map, heap_off, r2s, t0d, b5k_regalloc(f2), f2, acc)}
def x_lower_all(+is_o2: Bool, +small: Bool, +vmap: RaVec<U32>, +fn_map: RaVec<String>, +heap_off: U32,
  +r2s: X64R2Scan, fns: List<&2, IrFn>, acc: List<&2, X64Fn>) -> List<&2, X64Fn>:
  match is_o2 small fns:
    case _ _ Nil{}: acc
    case False{} _ Con{+f, t}:
      x_lower_all(False{}, small, vmap, fn_map, heap_off, r2s, t,
        Con{x64_make_seg_wrapper(f), Con{x64_lower_fn(fn_map, heap_off, f), acc}})
    case True{} False{} Con{f, t}:
      x_lower_all(True{}, False{}, vmap, fn_map, heap_off, r2s, t,
        x64_lower_one_o2(False{}, fn_map, heap_off, r2s, X64RotFn{f, False{}}, acc))
    case True{} True{} Con{f, t}:
      x_lower_all(True{}, True{}, vmap, fn_map, heap_off, r2s, t,
        ra_un_pair(IrFn, Bool, List<&2, X64Fn>, v4_try_batch(vmap, f), f1_ => batched => (+f1 = f1_;
        x64_lower_one_o2(True{}, fn_map, heap_off, r2s,
        low_if(X64RotFn, batched, _ => X64RotFn{f1, False{}}, _ => x_rot_countdown(f1)), acc))))
# General AVX1 Stride-8 Array<F32> Outer-Vectorized Reduction Vectorizer ($v8m)
type V8MVal is Data:
  V8MConst{v: U32}
  V8MParam{p: U32}
  V8MAddC{p: U32, c: U32}
  V8MCSub{c: U32, p: U32}
  V8MNone{}
type V8MK is Data:
  V8MK{ok: Bool, fid: U32, ar: U32, kp: U32, jp: U32, ap: U32, abase_p: U32, ast: U32, bp: U32, bst: U32,
    has_al: Bool, al_p: U32, sum_p: U32, ret_fi: U32}
type V8M is Data:
  V8M{ok: Bool, fid: U32, sid: U32, ar_ip: U32, k_cnt: V8MVal, k0: V8MVal, obase: V8MVal, abase: V8MVal,
    ast_v: V8MVal, bst_v: V8MVal, flags: U32, p3: U32, zb_v: V8MVal, al_v: V8MVal, pa_v: V8MVal}
def v8m_no_k() -> V8MK: V8MK{False{}, 0, 0, 0, 0, 0, 0, 0, 0, 0, False{}, 0, 0, 0}
def v8m_no() -> V8M:
  V8M{False{}, 0, 0, 0, V8MNone{}, V8MNone{}, V8MNone{}, V8MNone{}, V8MNone{}, V8MNone{}, 0, 0, V8MNone{}, V8MNone{},
    V8MNone{}}
def v8m_val_ok(v: V8MVal) -> Bool:
  match v:
    case V8MNone{}: False{}
    case _: True{}
def vm_vp(+vd: Nat, +c31: RaVec<U32>, +ar: U32, +v: U32, ops: List<&2, IrOp>) -> V8MVal:
  match ops:
    case Nil{}: V8MNone{}
    case Con{IBin{+d, 0, +l, +r}, t}:
      +cl = x_gu(vd, l, c31)
      +cr = x_gu(vd, r, c31)
      +lr = Bool.and(U32.is_eq(d, v),
        Bool.and(U32.is_gt(l, 0), Bool.and(U32.is_lt(l, ar), Bool.and(U32.is_ge(cr, 1), U32.is_le(cr, 65536)))))
      +rl = Bool.and(U32.is_eq(d, v),
        Bool.and(U32.is_gt(r, 0), Bool.and(U32.is_lt(r, ar), Bool.and(U32.is_ge(cl, 1), U32.is_le(cl, 65536)))))
      Bool.pick(V8MVal, lr, V8MAddC{l, U32.sub(cr, 1)},
        Bool.pick(V8MVal, rl, V8MAddC{r, U32.sub(cl, 1)}, vm_vp(vd, c31, ar, v, t)))
    case Con{IBin{+d, 1, +l, +r}, t}:
      +cl = x_gu(vd, l, c31)
      +ok = Bool.and(U32.is_eq(d, v),
        Bool.and(U32.is_ge(cl, 1), Bool.and(U32.is_le(cl, 65536), Bool.and(U32.is_gt(r, 0), U32.is_lt(r, ar)))))
      Bool.pick(V8MVal, ok, V8MCSub{U32.sub(cl, 1), r}, vm_vp(vd, c31, ar, v, t))
    case Con{ICopy{+d, +s}, t}:
      Bool.pick(V8MVal, Bool.and(U32.is_eq(d, v), Bool.and(U32.is_gt(s, 0), U32.is_lt(s, ar))), V8MParam{s},
        vm_vp(vd, c31, ar, v, t))
    case Con{_, t}: vm_vp(vd, c31, ar, v, t)
def vm_vo(+vd: Nat, +c31: RaVec<U32>, +ar: U32, +v: U32, ops: List<&2, IrOp>) -> V8MVal:
  +cv = x_gu(vd, v, c31)
  low_if(V8MVal, Bool.and(U32.is_ge(cv, 1), U32.is_le(cv, 2147483647)), _ => V8MConst{U32.sub(cv, 1)},
    _ => low_if(V8MVal, Bool.and(U32.is_gt(v, 0), U32.is_lt(v, ar)), _ => V8MParam{v}, _ => vm_vp(vd, c31, ar, v, ops)))
type V8MKIdx is Data:
  V8MKIdx{kind: U32, base_p: U32, st: U32}
def vm_ki(+vd: Nat, +c31: RaVec<U32>, +ar: U32, +kp: U32, +v: U32, +shs: RaVec<U32>, +adds: RaVec<U32>) -> V8MKIdx:
  +ad = x_gu(vd, v, adds)
  +st = U32.and(U32.sub(ad, 1), 1048575)
  Bool.pick(V8MKIdx, U32.is_eq(v, kp), V8MKIdx{1, 0, 0}, Bool.pick(V8MKIdx, U32.is_ne(ad, 0),
      V8MKIdx{Bool.pick(U32, U32.is_zero(st), 1, 2), U32.shrn(U32.sub(ad, 1), 20n), st}, V8MKIdx{0, 0, 0}))
type V8MKSc is Data:
  V8MKSc{ok: Bool, shs: RaVec<U32>, adds: RaVec<U32>, amap: RaVec<U32>, alast: RaVec<U32>, ab2: U32, ast: U32, a_v: U32,
    bst: U32, b_v: U32, sc_v: U32, al_p: U32, pr_v: U32, sum_p: U32, sum_n: U32}
def v8m_kscan_ld(+vd: Nat, +has_a1: Bool, +a1: U32, +x0: U32, +oa: U32, idx: V8MKIdx, st: V8MKSc) -> V8MKSc:
  V8MKIdx{+kk, +kbp, +kst} = idx
  V8MKSc{_, shs, adds, +amap, +alast, +ab2, +ast0, +av, +bst0, +bv, scv, alp, prv, sp, sn} = st
  +a2 = U32.and(ab2, 65535)
  +b2 = U32.shrn(ab2, 16n)
  +is_a = Bool.and(U32.is_zero(av), Bool.and(U32.is_ne(oa, 0), U32.is_ne(kk, 0)))
  +is_b = Bool.and(Bool.not(is_a),
    Bool.and(U32.is_zero(bv), Bool.and(U32.is_ne(oa, 0), Bool.and(U32.is_eq(kk, 2), U32.is_ne(kbp, 0)))))
  +a_abp = U32.shrn(a2, 8n)
  +is_sw = Bool.and(Bool.not(is_a),
    Bool.and(Bool.not(is_b), Bool.and(U32.is_zero(bv), Bool.and(U32.is_ne(oa, 0), Bool.and(U32.is_eq(kk, 1),
    Bool.and(U32.is_ne(ast0, 0), U32.is_ne(a_abp, 0)))))))
  +sw_b2 = U32.or(U32.and(a2, 255), U32.shln(U32.sub(a_abp, 1), 8n))
  +am1 = Bool.pick(RaVec<U32>, has_a1, x_su(vd, a1, U32.add(oa, 1), amap), amap)
  +al1 = Bool.pick(RaVec<U32>, has_a1, x_su(vd, oa, a1, alast),
    Bool.pick(RaVec<U32>, U32.is_zero(x_gu(vd, oa, alast)), x_su(vd, oa, oa, alast), alast))
  +na2 = Bool.pick(U32, Bool.or(is_a, is_sw), U32.or(oa, U32.shln(kbp, 8n)), a2)
  +nb2 = Bool.pick(U32, is_sw, sw_b2, Bool.pick(U32, is_b, U32.or(oa, U32.shln(U32.sub(kbp, 1), 8n)), b2))
  V8MKSc{Bool.or(is_a, Bool.or(is_b, is_sw)), shs, adds, am1, al1, U32.or(na2, U32.shln(nb2, 16n)),
    Bool.pick(U32, Bool.or(is_a, is_sw), kst, ast0), Bool.pick(U32, Bool.or(is_a, is_sw), x0, av),
    Bool.pick(U32, is_sw, ast0, Bool.pick(U32, is_b, kst, bst0)),
      Bool.pick(U32, is_sw, av, Bool.pick(U32, is_b, x0, bv)), scv, alp, prv, sp, sn}
def vm_ks(+vd: Nat, +c31: RaVec<U32>, +ar: U32, +rem_v: U32, +pdec: U32, +kp: U32, +kn: U32, ops: List<&2, IrOp>,
  st: V8MKSc) -> V8MKSc:
  match ops st:
    case Nil{} _: st
    case _ V8MKSc{False{}, _, _, _, _, _, _, _, _, _, _, _, _, _, _}: V8MKSc{False{}, RVEmpty{}, RVEmpty{}, RVEmpty{},
      RVEmpty{}, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}
    case Con{IConst{_, _}, t} _: vm_ks(vd, c31, ar, rem_v, pdec, kp, kn, t, st)
    case Con{ICopy{+d, +s}, t} V8MKSc{ok, shs, adds, +amap, alast, ab2, ast0, av, bst0, bv, scv, alp, prv, sp, sn}:
      +oa = v8a_orig_arr(vd, ar, amap, s)
      vm_ks(vd, c31, ar, rem_v, pdec, kp, kn, t,
        V8MKSc{ok, shs, adds, Bool.pick(RaVec<U32>, U32.is_ne(oa, 0), x_su(vd, d, U32.add(oa, 1), amap), amap),
          alast, ab2, ast0, av, bst0, bv, scv, alp, prv, sp, sn})
    case Con{IBin{+d, +bop, +l, +r}, t} V8MKSc{_, +shs, +adds, amap, alast, ab2, ast0, +av, bst0, +bv, +scv, +alp,
      +prv, +sp, +sn}:
      +is_dec = Bool.and(U32.is_eq(l, rem_v),
        Bool.and(Bool.or(U32.is_eq(bop, 1), U32.is_eq(bop, 15)),
          Bool.and(U32.is_eq(d, pdec), U32.is_eq(x_gu(vd, r, c31), 2))))
      +is_inc = Bool.and(U32.is_zero(bop), U32.is_eq(d, kn))
      +cl = x_gu(vd, l, c31)
      +cr = x_gu(vd, r, c31)
      +is_sh = Bool.and(U32.is_eq(bop, 8), Bool.and(U32.is_eq(l, kp), Bool.and(U32.is_ge(cr, 2), U32.is_le(cr, 16))))
      +mul_kr = Bool.and(U32.is_eq(bop, 2), U32.is_eq(l, kp))
      +mul_kl = Bool.and(U32.is_eq(bop, 2), U32.is_eq(r, kp))
      +mr_c = Bool.and(mul_kr, Bool.and(U32.is_ge(cr, 2), U32.is_le(cr, 65536)))
      +ml_c = Bool.and(mul_kl, Bool.and(U32.is_ge(cl, 2), U32.is_le(cl, 65536)))
      +mr_p = Bool.and(mul_kr, Bool.and(U32.is_gt(r, 0), Bool.and(U32.is_lt(r, ar), U32.is_ne(r, kp))))
      +ml_p = Bool.and(mul_kl, Bool.and(U32.is_gt(l, 0), Bool.and(U32.is_lt(l, ar), U32.is_ne(l, kp))))
      +st_v = Bool.pick(U32, is_sh, U32.shln(1, U32.to_nat(U32.sub(cr, 1))), Bool.pick(U32, mr_c, U32.sub(cr, 1),
        Bool.pick(U32, ml_c, U32.sub(cl, 1),
          Bool.pick(U32, mr_p, U32.add(65536, r), Bool.pick(U32, ml_p, U32.add(65536, l), 0)))))
      +sl = x_gu(vd, l, shs)
      +sr = x_gu(vd, r, shs)
      +is_ak_l = Bool.and(U32.is_zero(bop),
        Bool.and(U32.is_eq(l, kp), Bool.and(U32.is_gt(r, 0), Bool.and(U32.is_lt(r, ar), U32.is_ne(r, kp)))))
      +is_ak_r = Bool.and(U32.is_zero(bop),
        Bool.and(U32.is_eq(r, kp), Bool.and(U32.is_gt(l, 0), Bool.and(U32.is_lt(l, ar), U32.is_ne(l, kp)))))
      +is_sk_l = Bool.and(U32.is_zero(bop),
        Bool.and(U32.is_ne(sl, 0), Bool.and(U32.is_gt(r, 0), Bool.and(U32.is_lt(r, ar), U32.is_ne(r, kp)))))
      +is_sk_r = Bool.and(U32.is_zero(bop),
        Bool.and(U32.is_ne(sr, 0), Bool.and(U32.is_gt(l, 0), Bool.and(U32.is_lt(l, ar), U32.is_ne(l, kp)))))
      +add_v = Bool.pick(U32, is_ak_l, U32.add(1, U32.shln(U32.add(r, 1), 20n)),
        Bool.pick(U32, is_ak_r, U32.add(1, U32.shln(U32.add(l, 1), 20n)),
        Bool.pick(U32, is_sk_l, U32.add(1, U32.or(U32.shln(U32.add(r, 1), 20n), sl)),
          Bool.pick(U32, is_sk_r, U32.add(1, U32.or(U32.shln(U32.add(l, 1), 20n), sr)), 0))))
      +is_sc1 = Bool.and(U32.is_eq(bop, 12),
        Bool.and(U32.is_ne(av, 0),
          Bool.and(U32.is_zero(scv), Bool.and(U32.is_eq(r, av), Bool.and(U32.is_gt(l, 0), U32.is_lt(l, ar))))))
      +is_sc2 = Bool.and(U32.is_eq(bop, 12),
        Bool.and(U32.is_ne(av, 0),
          Bool.and(U32.is_zero(scv), Bool.and(U32.is_eq(l, av), Bool.and(U32.is_gt(r, 0), U32.is_lt(r, ar))))))
      +is_sc = Bool.or(is_sc1, is_sc2)
      +lhs_a = Bool.pick(U32, U32.is_ne(scv, 0), scv, av)
      +is_pr = Bool.and(U32.is_eq(bop, 12),
        Bool.and(U32.is_ne(lhs_a, 0), Bool.and(U32.is_ne(bv, 0), Bool.and(U32.is_zero(prv),
        Bool.or(Bool.and(U32.is_eq(l, lhs_a), U32.is_eq(r, bv)), Bool.and(U32.is_eq(l, bv), U32.is_eq(r, lhs_a)))))))
      +is_sum1 = Bool.and(U32.is_eq(bop, 10),
        Bool.and(U32.is_ne(prv, 0), Bool.and(U32.is_zero(sn), Bool.and(U32.is_eq(r, prv), U32.is_ne(l, 0)))))
      +is_sum2 = Bool.and(U32.is_eq(bop, 10),
        Bool.and(U32.is_ne(prv, 0), Bool.and(U32.is_zero(sn), Bool.and(U32.is_eq(l, prv), U32.is_ne(r, 0)))))
      +is_sum = Bool.or(is_sum1, is_sum2)
      +ok = Bool.or(is_dec,
        Bool.or(is_inc,
          Bool.or(U32.is_ne(st_v, 0), Bool.or(U32.is_ne(add_v, 0), Bool.or(is_sc, Bool.or(is_pr, is_sum))))))
      vm_ks(vd, c31, ar, rem_v, pdec, kp, kn, t, V8MKSc{ok,
          Bool.pick(RaVec<U32>, U32.is_ne(st_v, 0), x_su(vd, d, st_v, shs), shs),
            Bool.pick(RaVec<U32>, U32.is_ne(add_v, 0), x_su(vd, d, add_v, adds), adds),
          amap, alast, ab2, ast0, av, bst0, bv, Bool.pick(U32, is_sc, d, scv),
          Bool.pick(U32, is_sc, Bool.pick(U32, is_sc1, l, r), alp), Bool.pick(U32, is_pr, d, prv),
          Bool.pick(U32, is_sum, Bool.pick(U32, is_sum1, l, r), sp), Bool.pick(U32, is_sum, d, sn)})
    case Con{IArrOp{Con{+a1, Con{+x0, Nil{}}}, 72, Con{+a, Con{+iv, Nil{}}}}, t} V8MKSc{_, +shs, +adds, +amap, alast,
      ab2, ast0, av, bst0, bv, scv, alp, prv, sp, sn}:
      vm_ks(vd, c31, ar, rem_v, pdec, kp, kn, t,
        v8m_kscan_ld(vd, True{}, a1, x0, v8a_orig_arr(vd, ar, amap, a), vm_ki(vd, c31, ar, kp, iv, shs, adds),
          V8MKSc{True{}, shs, adds, amap, alast, ab2, ast0, av, bst0, bv, scv, alp, prv, sp, sn}))
    case Con{IArrOp{Con{+x0, Nil{}}, 78, Con{+a, Con{+iv, Nil{}}}}, t} V8MKSc{_, +shs, +adds, +amap, alast, ab2, ast0,
      av, bst0, bv, scv, alp, prv, sp, sn}:
      vm_ks(vd, c31, ar, rem_v, pdec, kp, kn, t,
        v8m_kscan_ld(vd, False{}, 0, x0, v8a_orig_arr(vd, ar, amap, a), vm_ki(vd, c31, ar, kp, iv, shs, adds),
          V8MKSc{True{}, shs, adds, amap, alast, ab2, ast0, av, bst0, bv, scv, alp, prv, sp, sn}))
    case _ _: V8MKSc{False{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0}
def v8m_k_chk_tf(+vd: Nat, +alast: RaVec<U32>, tf: List<&2, U32>, +kp: U32, +kn: U32, +sp: U32, +sn: U32,
  +idx: U32) -> Bool:
  match tf:
    case Nil{}: True{}
    case Con{+a, t}:
      +al = x_gu(vd, idx, alast)
      +ok = Bool.pick(Bool, U32.is_eq(idx, kp), U32.is_eq(a, kn),
        Bool.pick(Bool, U32.is_eq(idx, sp), U32.is_eq(a, sn),
          Bool.pick(Bool, U32.is_ne(al, 0), U32.is_eq(a, al), U32.is_eq(a, idx))))
      Bool.and(ok, v8m_k_chk_tf(vd, alast, t, kp, kn, sp, sn, U32.add(idx, 1)))
def v8m_k_ret_fi(+ap: U32, +bp: U32, +sp: U32, mb: Maybe<&2, IrBlock>) -> U32:
  match mb:
    case Some{IrBlock{_, Nil{}, TRet{r}}}: Bool.pick(U32, U32.is_eq(r, sp), 65536, 0)
    case Some{IrBlock{_, Con{ICtor{+d, _, +fs}, Nil{}}, TRet{r}}}:
      +sf = x_uidx(sp, fs, 0)
      +af = x_uidx(ap, fs, 0)
      +bf = x_uidx(bp, fs, 0)
      Bool.pick(U32, Bool.and(U32.is_eq(d, r), U32.is_ne(sf, 0)),
        U32.or(sf, U32.or(U32.shln(af, 4n), U32.shln(bf, 8n))), 0)
    case _: 0
def v8m_match_k_sc(+fid: U32, +ar: U32, +vd: Nat, +kp: U32, +kn: U32, +tf: List<&2, U32>, +eb: U32, +blks: List<&2,
  IrBlock>, sc: V8MKSc) -> V8MK:
  V8MKSc{+ok, _, _, _, +alast, +ab2, +ast, +av, +bst, +bv, +scv, +alp, _, +sp, +sn} = sc
  +a2 = U32.and(ab2, 65535)
  +b2 = U32.shrn(ab2, 16n)
  +ap = U32.and(a2, 255)
  +abp = U32.shrn(a2, 8n)
  +bp = U32.and(b2, 255)
  +bjp = U32.shrn(b2, 8n)
  +rfi = Bool.pick(U32, Bool.and(ok, U32.is_ne(sn, 0)), v8m_k_ret_fi(ap, bp, sp, va_fb(blks, eb)), 0)
  +ok1 = Bool.and(ok, Bool.and(U32.is_ne(av, 0), Bool.and(U32.is_ne(bv, 0), Bool.and(U32.is_ne(sn, 0),
    Bool.and(U32.is_ne(rfi, 0),
      Bool.and(U32.is_lt(sp, ar),
        Bool.and(U32.is_ne(bst, 0), Bool.and(Bool.or(U32.is_zero(abp), U32.is_ne(U32.sub(abp, 1), bjp)),
      v8m_k_chk_tf(vd, alast, tf, kp, kn, sp, sn, 1)))))))))
  V8MK{ok1, fid, ar, kp, bjp, ap, abp, ast, bp, bst, U32.is_ne(scv, 0), alp, sp, rfi}
def v8m_match_k_step(+fid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +eb: U32, +blks: List<&2, IrBlock>,
  mb: Maybe<&2, IrBlock>) -> V8MK:
  match mb:
    case Some{IrBlock{_, +sops, TTailCall{+tfid, Con{+pdec, +tf}}}}:
      +ok0 = Bool.and(U32.is_eq(tfid, fid), U32.is_eq(b5k_u32_list_len(tf), U32.sub(ar, 1)))
      low_if(V8MK, ok0, _ => ra_un_pair(U32, U32, V8MK, v8a_find_ip(vd, c31, ar, sops),
          kp_ => kn_ => (+kp = kp_; +kn = kn_;
            low_if(V8MK, U32.is_ne(kp, 0), _ => v8m_match_k_sc(fid, ar, vd, kp, kn, tf, eb, blks,
                vm_ks(vd, c31, ar, 0, pdec, kp, kn, sops,
                  V8MKSc{True{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, RVEmpty{}, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0})),
              _ => v8m_no_k()))),
        _ => v8m_no_k())
    case _: v8m_no_k()
def v8m_b0_step_eb(+vd: Nat, +c31: RaVec<U32>, ops: List<&2, IrOp>, +c: U32, +tb: U32, +eb: U32) -> U32 & U32:
  match ops:
    case Nil{}: Bool.pick(U32 & U32, U32.is_zero(c), (U32.add(tb, 1), eb), (0, 0))
    case Con{IConst{_, _}, t}: v8m_b0_step_eb(vd, c31, t, c, tb, eb)
    case Con{IFlt{_, _}, t}: v8m_b0_step_eb(vd, c31, t, c, tb, eb)
    case Con{ICmp{+cr, 0, 0, +zr}, Nil{}}:
      Bool.pick(U32 & U32, Bool.and(U32.is_eq(x_gu(vd, zr, c31), 1), U32.is_eq(cr, c)), (U32.add(eb, 1), tb), (0, 0))
    case _: (0, 0)
def v8m_b0_of(+vd: Nat, +c31: RaVec<U32>, blks: List<&2, IrBlock>) -> U32 & U32:
  match blks:
    case Con{IrBlock{0, ops, TBr{c, tb, eb}}, _}: v8m_b0_step_eb(vd, c31, ops, c, tb, eb)
    case _: (0, 0)
def v8m_match_kfn(f: IrFn) -> V8MK:
  match f:
    case IrFn{+fid, _, +ar, +nregs, _, False{}, False{}, +blks}:
      low_if(V8MK, Bool.and(U32.is_ge(ar, 5), U32.is_le(ar, 12)), _ => (+vd = ra_vd_of(U32.max(nregs, ar));
          (+fid_1 = fid; +ar_1 = ar; +vd_1 = vd; +blks_1 = blks; ds = x_dblk(vd, ar, fid, blks,
            X64DefSt{RVEmpty{}, RVEmpty{}, False{}, False{}, False{}, False{}}); x_un_ds(V8MK, ds,
              c31_p => _ => _ => stc => harr => _ => (+c31 = c31_p; low_if(V8MK, Bool.and(stc, harr),
                _ => ra_un_pair(U32, U32, V8MK, v8m_b0_of(vd_1, c31, blks_1),
                  s1_ => eb1 => (+s1 = s1_; low_if(V8MK, U32.is_ne(s1, 0),
                    _ => v8m_match_k_step(fid_1, ar_1, vd_1, c31, eb1, blks_1, va_fb(blks_1, U32.sub(s1, 1))),
                      _ => v8m_no_k()))), _ => v8m_no_k()))))),
        _ => v8m_no_k())
    case _: v8m_no_k()
def v8m_put_k(k: V8MK, km: RaVec<V8MK>) -> RaVec<V8MK>:
  match k:
    case V8MK{True{}, +fid, ar, kp, jp, ap, abp, ash, bp, bsh, ha, alp, sp, rfi}:
      ra_vec_set(V8MK, 10n, fid, V8MK{True{}, fid, ar, kp, jp, ap, abp, ash, bp, bsh, ha, alp, sp, rfi}, km)
    case _: km
type V8MOutSc is Data:
  V8MOutSc{ok: Bool, p4: U32, oidx: U32, o_v: U32, b_v: U32, call_r: U32, kfid: U32, kargs: List<&2, U32>, sum_v: U32,
    pa_v: U32, add_v: U32, st_v: U32, amap: RaVec<U32>, alast: RaVec<U32>}
def v8m_out_call(+dst: U32, +cfid: U32, +args: List<&2, U32>, k: V8MK, st: V8MOutSc) -> V8MOutSc:
  V8MK{kok, _, kar, _, _, _, _, _, _, _, _, _, _, rfi} = k
  V8MOutSc{_, p4, oidx, ov, bv, +cr, _, _, sv, pav, adv, stv, amap, alast} = st
  +ok = Bool.and(U32.is_zero(cr), Bool.and(kok, U32.is_eq(b5k_u32_list_len(args), kar)))
  V8MOutSc{ok, p4, oidx, ov, bv, U32.add(dst, 1), cfid, args, Bool.pick(U32, U32.is_eq(rfi, 65536), dst, sv), pav, adv,
    stv,
    amap, alast}
def v8m_out_take(+vd: Nat, +ar: U32, +ds: List<&2, U32>, +src: U32, k: V8MK, st: V8MOutSc) -> V8MOutSc:
  V8MK{kok, _, _, _, _, kap, _, _, kbp, _, _, _, _, +rfi} = k
  V8MOutSc{_, p4, oidx, ov, bv, +cr, kf, +ka, _, pav, adv, stv, +amap, +alast} = st
  +sf = U32.and(rfi, 15)
  +af = U32.and(U32.shrn(rfi, 4n), 15)
  +bf = U32.and(U32.shrn(rfi, 8n), 15)
  +ok = Bool.and(kok, Bool.and(U32.is_eq(U32.add(src, 1), cr), Bool.and(U32.is_ge(sf, 1), U32.is_le(sf, 8))))
  +sv1 = x_unth(ds, U32.to_nat(U32.sub(sf, 1)))
  +oa_a = v8a_orig_arr(vd, ar, amap, x_unth(ka, U32.to_nat(kap)))
  +oa_b = v8a_orig_arr(vd, ar, amap, x_unth(ka, U32.to_nat(kbp)))
  +da = Bool.pick(U32, U32.is_ne(af, 0), x_unth(ds, U32.to_nat(U32.sub(af, 1))), 0)
  +db = Bool.pick(U32, U32.is_ne(bf, 0), x_unth(ds, U32.to_nat(U32.sub(bf, 1))), 0)
  +ha = Bool.and(U32.is_ne(af, 0), U32.is_ne(oa_a, 0))
  +hb = Bool.and(U32.is_ne(bf, 0), U32.is_ne(oa_b, 0))
  +am1 = Bool.pick(RaVec<U32>, ha, x_su(vd, da, U32.add(oa_a, 1), amap), amap)
  +am2 = Bool.pick(RaVec<U32>, hb, x_su(vd, db, U32.add(oa_b, 1), am1), am1)
  +al1 = Bool.pick(RaVec<U32>, ha, x_su(vd, oa_a, da, alast), alast)
  +al2 = Bool.pick(RaVec<U32>, hb, x_su(vd, oa_b, db, al1), al1)
  V8MOutSc{ok, p4, oidx, ov, bv, cr, kf, ka, sv1, pav, adv, stv, am2, al2}
def vm_os(+vd: Nat, +c31: RaVec<U32>, +ar: U32, +km: RaVec<V8MK>, +ip: U32, +in0: U32, +pdec: U32,
  ops: List<&2, IrOp>, st: V8MOutSc) -> V8MOutSc:
  match ops st:
    case Nil{} _: st
    case _ V8MOutSc{False{}, _, _, _, _, _, _, _, _, _, _, _, _, _}: V8MOutSc{False{}, 0, 0, 0, 0, 0, 0, Nil{}, 0, 0, 0,
      0, RVEmpty{}, RVEmpty{}}
    case Con{IConst{_, _}, t} _: vm_os(vd, c31, ar, km, ip, in0, pdec, t, st)
    case Con{IFlt{_, _}, t} _: vm_os(vd, c31, ar, km, ip, in0, pdec, t, st)
    case Con{ICopy{+d, +s}, t} V8MOutSc{ok, p4, oidx, ov, bv, cr, kf, ka, sv, pav, adv, stv, +amap, alast}:
      +oa = v8a_orig_arr(vd, ar, amap, s)
      vm_os(vd, c31, ar, km, ip, in0, pdec, t, V8MOutSc{ok, p4, oidx, ov, bv, cr, kf, ka, sv, pav, adv, stv,
          Bool.pick(RaVec<U32>, U32.is_ne(oa, 0), x_su(vd, d, U32.add(oa, 1), amap), amap), alast})
    case Con{IBin{+d, +bop, +l, +r}, t} V8MOutSc{_, +p4, +oidx, +ov, +bv, +cr, +kf, +ka, +sv, +pav, +adv, +stv, amap,
      alast}:
      +obp = U32.and(p4, 255)
      +op = U32.and(U32.shrn(p4, 8n), 255)
      +bp = U32.and(U32.shrn(p4, 16n), 255)
      +pap = U32.shrn(p4, 24n)
      +is_dec = Bool.and(U32.is_zero(l),
        Bool.and(Bool.or(U32.is_eq(bop, 1), U32.is_eq(bop, 15)),
          Bool.and(U32.is_eq(d, pdec), U32.is_eq(x_gu(vd, r, c31), 2))))
      +is_inc = Bool.and(U32.is_zero(bop), U32.is_eq(d, in0))
      +ob_lr = Bool.and(U32.is_zero(bop),
        Bool.and(U32.is_eq(l, ip), Bool.and(U32.is_gt(r, 0), Bool.and(U32.is_lt(r, ar), U32.is_ne(r, ip)))))
      +ob_rl = Bool.and(U32.is_zero(bop),
        Bool.and(U32.is_eq(r, ip), Bool.and(U32.is_gt(l, 0), Bool.and(U32.is_lt(l, ar), U32.is_ne(l, ip)))))
      +is_ob = Bool.or(ob_lr, ob_rl)
      +is_kv = Bool.or(
        Bool.and(U32.is_zero(bop), Bool.and(U32.is_lt(l, ar), U32.is_ne(x_gu(vd, r, c31), 0))),
        Bool.and(U32.is_eq(bop, 1), Bool.and(U32.is_ne(x_gu(vd, l, c31), 0), U32.is_lt(r, ar))))
      +is_b1 = Bool.and(U32.is_eq(bop, 12),
        Bool.and(U32.is_ne(ov, 0),
          Bool.and(U32.is_zero(bv), Bool.and(U32.is_eq(l, ov), Bool.and(U32.is_gt(r, 0), U32.is_lt(r, ar))))))
      +is_b2 = Bool.and(U32.is_eq(bop, 12),
        Bool.and(U32.is_ne(ov, 0),
          Bool.and(U32.is_zero(bv), Bool.and(U32.is_eq(r, ov), Bool.and(U32.is_gt(l, 0), U32.is_lt(l, ar))))))
      +is_b = Bool.or(is_b1, is_b2)
      +is_p1 = Bool.and(U32.is_eq(bop, 12),
        Bool.and(U32.is_ne(sv, 0),
          Bool.and(U32.is_zero(pav), Bool.and(U32.is_eq(r, sv), Bool.and(U32.is_gt(l, 0), U32.is_lt(l, ar))))))
      +is_p2 = Bool.and(U32.is_eq(bop, 12),
        Bool.and(U32.is_ne(sv, 0),
          Bool.and(U32.is_zero(pav), Bool.and(U32.is_eq(l, sv), Bool.and(U32.is_gt(r, 0), U32.is_lt(r, ar))))))
      +is_pa = Bool.or(is_p1, is_p2)
      +lc_v = Bool.pick(U32, U32.is_ne(bv, 0), bv, ov)
      +rs_v = Bool.pick(U32, U32.is_ne(pav, 0), pav, sv)
      +is_add = Bool.and(U32.is_eq(bop, 10),
        Bool.and(U32.is_ne(lc_v, 0), Bool.and(U32.is_ne(rs_v, 0), Bool.and(U32.is_zero(adv),
        Bool.or(Bool.and(U32.is_eq(l, lc_v), U32.is_eq(r, rs_v)), Bool.and(U32.is_eq(l, rs_v), U32.is_eq(r, lc_v)))))))
      +ok = Bool.or(is_dec, Bool.or(is_inc, Bool.or(is_ob, Bool.or(is_kv, Bool.or(is_b, Bool.or(is_pa, is_add))))))
      +p4_1 = U32.or(U32.or(Bool.pick(U32, is_ob, U32.add(Bool.pick(U32, ob_lr, r, l), 1), obp),
        U32.or(U32.shln(op, 8n), U32.shln(Bool.pick(U32, is_b, Bool.pick(U32, is_b1, r, l), bp), 16n))),
          U32.shln(Bool.pick(U32, is_pa, Bool.pick(U32, is_p1, l, r), pap), 24n))
      vm_os(vd, c31, ar, km, ip, in0, pdec, t,
        V8MOutSc{ok, p4_1, Bool.pick(U32, is_ob, d, oidx), ov, Bool.pick(U32, is_b, d, bv), cr, kf, ka, sv,
          Bool.pick(U32, is_pa, d, pav), Bool.pick(U32, is_add, d, adv), stv, amap, alast})
    case Con{IArrOp{Con{+a1, Con{+x0, Nil{}}}, 72, Con{+a, Con{+iv, Nil{}}}}, t} V8MOutSc{_, +p4, +oidx, +ov, bv, cr,
      kf, ka, sv, pav, adv, stv, +amap, +alast}:
      +oa = v8a_orig_arr(vd, ar, amap, a)
      +iok = Bool.or(U32.is_eq(iv, ip), Bool.and(U32.is_ne(oidx, 0), U32.is_eq(iv, oidx)))
      +ok = Bool.and(U32.is_zero(ov), Bool.and(U32.is_ne(oa, 0), iok))
      +p4_1 = U32.or(U32.and(p4, 4294902015), U32.shln(oa, 8n))
      vm_os(vd, c31, ar, km, ip, in0, pdec, t, V8MOutSc{ok, p4_1, oidx, x0, bv, cr, kf, ka, sv, pav, adv, stv,
          x_su(vd, a1, U32.add(oa, 1), amap), x_su(vd, oa, a1, alast)})
    case Con{IArrOp{Con{+x0, Nil{}}, 78, Con{+a, Con{+iv, Nil{}}}}, t} V8MOutSc{_, +p4, +oidx, +ov, bv, cr, kf, ka, sv,
      pav, adv, stv, +amap, alast}:
      +oa = v8a_orig_arr(vd, ar, amap, a)
      +iok = Bool.or(U32.is_eq(iv, ip), Bool.and(U32.is_ne(oidx, 0), U32.is_eq(iv, oidx)))
      +ok = Bool.and(U32.is_zero(ov), Bool.and(U32.is_ne(oa, 0), iok))
      +p4_1 = U32.or(U32.and(p4, 4294902015), U32.shln(oa, 8n))
      vm_os(vd, c31, ar, km, ip, in0, pdec, t,
        V8MOutSc{ok, p4_1, oidx, x0, bv, cr, kf, ka, sv, pav, adv, stv, amap, alast})
    case Con{ICallDirect{dst, +cfid, args}, t} _:
      vm_os(vd, c31, ar, km, ip, in0, pdec, t,
        v8m_out_call(dst, cfid, args, ra_vec_get(V8MK, 10n, v8m_no_k(), cfid, km), st))
    case Con{ITake{ds, src}, t} V8MOutSc{ok0, p4, oidx, ov, bv, cr, +kf, ka, sv, pav, adv, stv, amap, alast}:
      vm_os(vd, c31, ar, km, ip, in0, pdec, t, v8m_out_take(vd, ar, ds, src, ra_vec_get(V8MK, 10n, v8m_no_k(), kf, km),
          V8MOutSc{ok0, p4, oidx, ov, bv, cr, kf, ka, sv, pav, adv, stv, amap, alast}))
    case Con{IArrOp{Con{+o1, Nil{}}, +aop, Con{+o, Con{+iv, Con{+nv, Nil{}}}}}, t} V8MOutSc{_, +p4, +oidx, ov, bv, cr,
      kf, ka, +sv, +pav, +adv, +stv, +amap, +alast}:
      +op = U32.and(U32.shrn(p4, 8n), 255)
      +oa = v8a_orig_arr(vd, ar, amap, o)
      +iok = Bool.or(U32.is_eq(iv, ip), Bool.and(U32.is_ne(oidx, 0), U32.is_eq(iv, oidx)))
      +want_v = Bool.pick(U32, U32.is_ne(adv, 0), adv, Bool.pick(U32, U32.is_ne(pav, 0), pav, sv))
      +vok = U32.is_eq(nv, want_v)
      +ok = Bool.and(Bool.or(U32.is_eq(aop, 73), U32.is_eq(aop, 79)),
        Bool.and(U32.is_zero(stv), Bool.and(U32.is_ne(oa, 0),
        Bool.and(Bool.or(U32.is_zero(op), U32.is_eq(op, oa)), Bool.and(iok, vok)))))
      +p4_1 = U32.or(U32.and(p4, 4294902015), U32.shln(oa, 8n))
      vm_os(vd, c31, ar, km, ip, in0, pdec, t, V8MOutSc{ok, p4_1, oidx, ov, bv, cr, kf, ka, sv, pav, adv, nv,
          x_su(vd, o1, U32.add(oa, 1), amap), x_su(vd, oa, o1, alast)})
    case _ _: V8MOutSc{False{}, 0, 0, 0, 0, 0, 0, Nil{}, 0, 0, 0, 0, RVEmpty{}, RVEmpty{}}
def v8m_st_val(+st: U32, +vd: Nat, +c31: RaVec<U32>, +ar: U32, +ka: List<&2, U32>, +sops: List<&2, IrOp>) -> V8MVal:
  Bool.pick(V8MVal, U32.is_zero(st), V8MConst{1}, Bool.pick(V8MVal, U32.is_lt(st, 65536), V8MConst{st},
      vm_vo(vd, c31, ar, x_unth(ka, U32.to_nat(U32.sub(st, 65536))), sops)))
def v8m_is_fzero(+v: U32, ops: List<&2, IrOp>) -> Bool:
  match ops:
    case Nil{}: False{}
    case Con{IFlt{+d, +bits}, t}: Bool.pick(Bool, U32.is_eq(d, v), U32.is_zero(bits), v8m_is_fzero(v, t))
    case Con{_, t}: v8m_is_fzero(v, t)
def v8m_out_fin_k(+fid: U32, +sid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +ip: U32, +in0: U32,
  +sops: List<&2, IrOp>, +tf: List<&2, U32>, sc: V8MOutSc, k: V8MK) -> V8M:
  V8MOutSc{+ok, +p4, _, +ov, +bv, +cr, _, +ka, _, +pav, +adv, +stv, +amap, +alast} = sc
  V8MK{kok, _, _, kkp, kjp, kap, +kabp, +kast, kbp, +kbst, +kha, kalp, ksp, _} = k
  +obp = U32.and(p4, 255)
  +op = U32.and(U32.shrn(p4, 8n), 255)
  +bp = U32.and(U32.shrn(p4, 16n), 255)
  +pap = U32.shrn(p4, 24n)
  +kc_v = vm_vo(vd, c31, ar, x_unth(ka, 0n), sops)
  +k0_v = vm_vo(vd, c31, ar, x_unth(ka, U32.to_nat(kkp)), sops)
  +j_arg = x_unth(ka, U32.to_nat(kjp))
  +ap_o = v8a_orig_arr(vd, ar, amap, x_unth(ka, U32.to_nat(kap)))
  +bp_o = v8a_orig_arr(vd, ar, amap, x_unth(ka, U32.to_nat(kbp)))
  +ab_v = Bool.pick(V8MVal, U32.is_zero(kabp), V8MConst{0},
    vm_vo(vd, c31, ar, x_unth(ka, U32.to_nat(U32.sub(kabp, 1))), sops))
  +ob_v = Bool.pick(V8MVal, U32.is_zero(obp), V8MConst{0}, V8MParam{U32.sub(obp, 1)})
  +ast_v = v8m_st_val(kast, vd, c31, ar, ka, sops)
  +bst_v = v8m_st_val(kbst, vd, c31, ar, ka, sops)
  +s_arg = x_unth(ka, U32.to_nat(ksp))
  +post_add = U32.is_ne(adv, 0)
  +init_out = Bool.and(Bool.not(post_add), U32.is_ne(ov, 0))
  +has_beta = U32.is_ne(bv, 0)
  +s_is_zero = v8m_is_fzero(s_arg, sops)
  +init_ok = Bool.pick(Bool, post_add, s_is_zero,
    Bool.pick(Bool, init_out, U32.is_eq(s_arg, Bool.pick(U32, has_beta, bv, ov)),
      Bool.or(s_is_zero, Bool.and(U32.is_gt(s_arg, 0), U32.is_lt(s_arg, ar)))))
  +zb_v = Bool.pick(V8MVal, has_beta, V8MParam{bp},
    Bool.pick(V8MVal, Bool.or(init_out, Bool.or(post_add, s_is_zero)), V8MConst{0}, V8MParam{s_arg}))
  +al_arg = Bool.pick(U32, kha, x_unth(ka, U32.to_nat(kalp)), 0)
  +al_ok = Bool.or(Bool.not(kha), Bool.and(U32.is_gt(al_arg, 0), U32.is_lt(al_arg, ar)))
  +al_v = Bool.pick(V8MVal, kha, V8MParam{al_arg}, V8MConst{0})
  +has_pa = U32.is_ne(pav, 0)
  +pa_v = Bool.pick(V8MVal, has_pa, V8MParam{pap}, V8MConst{0})
  +flags = U32.or(Bool.pick(U32, init_out, 1, 0), U32.or(Bool.pick(U32, has_beta, 2, 0),
    U32.or(Bool.pick(U32, kha, 4, 0), U32.or(Bool.pick(U32, has_pa, 8, 0), Bool.pick(U32, post_add, 16, 0)))))
  +all_ok = Bool.and(ok, Bool.and(kok, Bool.and(U32.is_ne(cr, 0), Bool.and(U32.is_ne(stv, 0),
    Bool.and(U32.is_eq(j_arg, ip), Bool.and(U32.is_ne(op, 0), Bool.and(U32.is_ne(ap_o, 0), Bool.and(U32.is_ne(bp_o, 0),
    Bool.and(v8m_val_ok(kc_v), Bool.and(v8m_val_ok(k0_v), Bool.and(v8m_val_ok(ab_v), Bool.and(v8m_val_ok(ast_v),
    Bool.and(v8m_val_ok(bst_v),
      Bool.and(init_ok, Bool.and(al_ok, v8m_k_chk_tf(vd, alast, tf, ip, in0, 0, 0, 1))))))))))))))))
  V8M{all_ok, fid, sid, U32.or(ar, U32.shln(ip, 8n)), kc_v, k0_v, ob_v, ab_v, ast_v, bst_v, flags,
    U32.or(op, U32.or(U32.shln(ap_o, 8n), U32.shln(bp_o, 16n))), zb_v, al_v, pa_v}
def v8m_out_fin(+fid: U32, +sid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +km: RaVec<V8MK>, +ip: U32, +in0: U32,
  +sops: List<&2, IrOp>, +tf: List<&2, U32>, sc: V8MOutSc) -> V8M:
  V8MOutSc{ok, p4, oidx, ov, bv, cr, +kf, ka, sv, pav, adv, stv, amap, alast} = sc
  v8m_out_fin_k(fid, sid, ar, vd, c31, ip, in0, sops, tf,
    V8MOutSc{ok, p4, oidx, ov, bv, cr, kf, ka, sv, pav, adv, stv, amap, alast},
      ra_vec_get(V8MK, 10n, v8m_no_k(), kf, km))
def v8m_find_copy_src(+dst: U32, ops: List<&2, IrOp>) -> U32:
  match ops:
    case Nil{}: 0
    case Con{ICopy{+d, +s}, t}: Bool.pick(U32, U32.is_eq(d, dst), U32.add(s, 1), v8m_find_copy_src(dst, t))
    case Con{_, t}: v8m_find_copy_src(dst, t)
def v8m_in_chk_phis(+vd: Nat, +krem: U32, +kpdec: U32, +kp: U32, +kn: U32, +sp: U32, +sn: U32, +amap: RaVec<U32>,
  phis: List<&2, IrOp>, +gr: Bool, +gk: Bool, +gs: Bool) -> Bool:
  match phis:
    case Nil{}: Bool.and(gr, Bool.and(gk, gs))
    case Con{ICopy{+d, +s}, t}:
      +ir = Bool.and(U32.is_eq(d, krem), U32.is_eq(s, kpdec))
      +ik = Bool.and(U32.is_eq(d, kp), U32.is_eq(s, kn))
      +is0 = Bool.and(U32.is_eq(d, sp), U32.is_eq(s, sn))
      +oa_d = x_gu(vd, d, amap)
      +oa_s = x_gu(vd, s, amap)
      +ia = Bool.and(U32.is_ne(oa_d, 0), U32.is_eq(oa_d, oa_s))
      Bool.and(Bool.or(ir, Bool.or(ik, Bool.or(is0, ia))),
        v8m_in_chk_phis(vd, krem, kpdec, kp, kn, sp, sn, amap, t, Bool.or(gr, ir), Bool.or(gk, ik), Bool.or(gs, is0)))
    case _: False{}
def v8m_in_fin_sc2(+fid: U32, +sid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +ip: U32, +in0: U32,
  +pre_ops: List<&2, IrOp>, +tf: List<&2, U32>, +krem: U32, +kp: U32, +sp: U32, +ap: U32, +abp: U32, +ast: U32,
  +bp: U32, +bst: U32, +scv: U32, +alp: U32, +ov1: U32, +bp1: U32, +bv1: U32, sc2: V8MOutSc) -> V8M:
  V8MOutSc{+ok2, +p4, _, _, +bv2, _, _, _, _, +pav2, +adv2, +stv2, _, +al2} = sc2
  +obp2 = U32.and(p4, 255)
  +op2 = U32.and(U32.shrn(p4, 8n), 255)
  +bp2 = U32.and(U32.shrn(p4, 16n), 255)
  +pap2 = U32.shrn(p4, 24n)
  +kc_s = v8m_find_copy_src(krem, pre_ops)
  +k0_s = v8m_find_copy_src(kp, pre_ops)
  +sp_s = v8m_find_copy_src(sp, pre_ops)
  +kc_v = Bool.pick(V8MVal, U32.is_ne(kc_s, 0), vm_vo(vd, c31, ar, U32.sub(kc_s, 1), pre_ops), V8MNone{})
  +k0_v = Bool.pick(V8MVal, U32.is_ne(k0_s, 0), vm_vo(vd, c31, ar, U32.sub(k0_s, 1), pre_ops), V8MNone{})
  +post_add = U32.is_ne(adv2, 0)
  +init_out = Bool.and(Bool.not(post_add), U32.is_ne(ov1, 0))
  +has_beta = Bool.or(U32.is_ne(bv1, 0), U32.is_ne(bv2, 0))
  +bp_use = Bool.pick(U32, U32.is_ne(bv1, 0), bp1, bp2)
  +s_src = U32.sub(sp_s, 1)
  +s_is_zero = Bool.and(U32.is_ne(sp_s, 0), v8m_is_fzero(s_src, pre_ops))
  +init_ok = Bool.and(U32.is_ne(sp_s, 0), Bool.pick(Bool, post_add, s_is_zero,
      Bool.pick(Bool, init_out, U32.is_eq(s_src, Bool.pick(U32, U32.is_ne(bv1, 0), bv1, ov1)),
        Bool.or(s_is_zero, Bool.and(U32.is_gt(s_src, 0), U32.is_lt(s_src, ar))))))
  +zb_v = Bool.pick(V8MVal, has_beta, V8MParam{bp_use},
    Bool.pick(V8MVal, Bool.or(init_out, Bool.or(post_add, s_is_zero)), V8MConst{0}, V8MParam{s_src}))
  +ob_v = Bool.pick(V8MVal, U32.is_zero(obp2), V8MConst{0}, V8MParam{U32.sub(obp2, 1)})
  +ab_v = Bool.pick(V8MVal, U32.is_zero(abp), V8MConst{0}, V8MParam{U32.sub(abp, 1)})
  +kha = U32.is_ne(scv, 0)
  +al_v = Bool.pick(V8MVal, kha, V8MParam{alp}, V8MConst{0})
  +has_pa = U32.is_ne(pav2, 0)
  +pa_v = Bool.pick(V8MVal, has_pa, V8MParam{pap2}, V8MConst{0})
  +flags = U32.or(Bool.pick(U32, init_out, 1, 0), U32.or(Bool.pick(U32, has_beta, 2, 0),
    U32.or(Bool.pick(U32, kha, 4, 0), U32.or(Bool.pick(U32, has_pa, 8, 0), Bool.pick(U32, post_add, 16, 0)))))
  +all_ok = Bool.and(ok2,
    Bool.and(U32.is_ne(stv2, 0),
      Bool.and(U32.is_ne(op2, 0), Bool.and(U32.is_ne(ap, 0), Bool.and(U32.is_ne(bp, 0), Bool.and(v8m_val_ok(kc_v),
    Bool.and(v8m_val_ok(k0_v), Bool.and(init_ok, v8m_k_chk_tf(vd, al2, tf, ip, in0, 0, 0, 1)))))))))
  V8M{all_ok, fid, sid, U32.or(ar, U32.shln(ip, 8n)), kc_v, k0_v, ob_v, ab_v,
    Bool.pick(V8MVal, U32.is_zero(ast), V8MConst{1},
      Bool.pick(V8MVal, U32.is_lt(ast, 65536), V8MConst{ast}, V8MParam{U32.sub(ast, 65536)})),
        Bool.pick(V8MVal, U32.is_zero(bst), V8MConst{1},
          Bool.pick(V8MVal, U32.is_lt(bst, 65536), V8MConst{bst}, V8MParam{U32.sub(bst, 65536)})),
    flags, U32.or(op2, U32.or(U32.shln(ap, 8n), U32.shln(bp, 16n))), zb_v, al_v, pa_v}
def v8m_in_fin_sc1(+fid: U32, +sid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +ip: U32, +in0: U32,
  +pre_ops: List<&2, IrOp>, +eops: List<&2, IrOp>, +tf: List<&2, U32>, +krem: U32, +kp: U32, +sp: U32, +ap: U32,
  +abp: U32, +ast: U32, +bp: U32, +bst: U32, +scv: U32, +alp: U32, sc1: V8MOutSc) -> V8M:
  V8MOutSc{+ok1, +p4, +oidx1, +ov1, +bv1, _, _, _, _, _, _, _, +am1, +al1} = sc1
  +bp1 = U32.and(U32.shrn(p4, 16n), 255)
  v8m_in_fin_sc2(fid, sid, ar, vd, c31, ip, in0, pre_ops, tf, krem, kp, sp, ap, abp, ast, bp, bst, scv, alp, ov1, bp1,
    bv1, vm_os(vd, c31, ar, RVEmpty{}, ip, in0, 0, eops,
      V8MOutSc{ok1, p4, oidx1, ov1, bv1, 0, 0, Nil{}, sp, 0, 0, 0, am1, al1}))
def v8m_in_fin_chk(pok: Bool, +fid: U32, +sid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +ip: U32, +in0: U32,
  +pdec: U32, +pre_ops: List<&2, IrOp>, +eops: List<&2, IrOp>, +tf: List<&2, U32>, +krem: U32, +kp: U32, +sp: U32,
  +ap: U32, +abp: U32, +ast: U32, +bp: U32, +bst: U32, +scv: U32, +alp: U32) -> V8M:
  match pok:
    case False{}: v8m_no()
    case True{}:
      v8m_in_fin_sc1(fid, sid, ar, vd, c31, ip, in0, pre_ops, eops, tf, krem, kp, sp, ap, abp, ast, bp, bst, scv, alp,
        vm_os(vd, c31, ar, RVEmpty{}, ip, in0, pdec, pre_ops,
          V8MOutSc{True{}, 0, 0, 0, 0, 0, 0, Nil{}, 0, 0, 0, 0, RVEmpty{}, RVEmpty{}}))
def v8m_in_fin(+fid: U32, +sid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +ip: U32, +in0: U32, +pdec: U32,
  +pre_ops: List<&2, IrOp>, +eops: List<&2, IrOp>, +tf: List<&2, U32>, +krem: U32, +kpdec: U32, +kp: U32, +kn: U32,
  +phis: List<&2, IrOp>, ksc: V8MKSc) -> V8M:
  V8MKSc{+kok, _, _, +kamap, _, +ab2, +ast, +av, +bst, +bv, +scv, +alp, _, +sp, +sn} = ksc
  +a2 = U32.and(ab2, 65535)
  +b2 = U32.shrn(ab2, 16n)
  +ap = U32.and(a2, 255)
  +abp = U32.shrn(a2, 8n)
  +bp = U32.and(b2, 255)
  +bjp = U32.shrn(b2, 8n)
  +pok = Bool.and(kok,
    Bool.and(U32.is_ne(av, 0),
      Bool.and(U32.is_ne(bv, 0), Bool.and(U32.is_ne(sn, 0), Bool.and(U32.is_eq(bjp, ip), Bool.and(U32.is_ne(bst, 0),
    v8m_in_chk_phis(vd, krem, kpdec, kp, kn, sp, sn, kamap, phis, False{}, False{}, False{})))))))
  v8m_in_fin_chk(pok, fid, sid, ar, vd, c31, ip, in0, pdec, pre_ops, eops, tf, krem, kp, sp, ap, abp, ast, bp, bst,
    scv, alp)
def v8m_in_k_go(ok: Bool, +fid: U32, +sid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +pdec: U32, +ip: U32, +in0: U32,
  +pre_ops: List<&2, IrOp>, +eops: List<&2, IrOp>, +tf: List<&2, U32>, +krem: U32, +kpdec: U32, +kp: U32, +kn: U32,
  +core: List<&2, IrOp>, +phis: List<&2, IrOp>) -> V8M:
  match ok:
    case False{}: v8m_no()
    case True{}:
      v8m_in_fin(fid, sid, ar, vd, c31, ip, in0, pdec, pre_ops, eops, tf, krem, kpdec, kp, kn, phis,
        vm_ks(vd, c31, ar, krem, kpdec, kp, kn, core,
          V8MKSc{True{}, RVEmpty{}, RVEmpty{}, va_bao(vd, ar, pre_ops, RVEmpty{}), RVEmpty{},
            0, 0, 0, 0, 0, 0, 0, 0, 0, 0}))
def v8m_match_in_k_mb(+fid: U32, +sid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +pdec: U32, +ip: U32, +in0: U32,
  +pre_ops: List<&2, IrOp>, +khid: U32, +krem: U32, mb1: Maybe<&2, IrBlock>, mb2: Maybe<&2, IrBlock>) -> V8M:
  match mb1 mb2:
    case Some{IrBlock{_, +kops, TJmp{+j}}} Some{IrBlock{_, +eops, TTailCall{+tfid, Con{+epdec, +tf}}}}:
      +ok0 = Bool.and(U32.is_eq(j, khid),
        Bool.and(U32.is_eq(tfid, fid),
          Bool.and(U32.is_eq(epdec, pdec), U32.is_eq(b5k_u32_list_len(tf), U32.sub(ar, 1)))))
      low_if(V8M, ok0,
        _ => ra_un_pair(List<&2, IrOp>, List<&2, IrOp>, V8M, v8a_split_phis(b5k_list_rev(IrOp, kops), Nil{}),
          core_ => phis_ => (+core = core_; +phis = phis_;
            +defs = v8a_core_defs(vd, core, RVEmpty{});
            +pd1 = v8a_in_find_dec(vd, c31, krem, core);
            ra_un_pair(U32, U32, V8M, v8a_in_find_ip(vd, c31, defs, core),
              kp_ => kn_ => (+kp = kp_; +kn = kn_;
                v8m_in_k_go(Bool.and(U32.is_ne(pd1, 0), Bool.and(U32.is_ne(kp, 0), U32.is_ne(kp, krem))),
                  fid, sid, ar, vd, c31, pdec, ip, in0, pre_ops, eops, tf, krem, U32.sub(pd1, 1), kp, kn, core,
                  phis))))),
        _ => v8m_no())
    case _ _: v8m_no()
def v8m_in_khdr_cmp(+vd: Nat, +c31: RaVec<U32>, ops: List<&2, IrOp>, +c: U32, +tb: U32, +eb: U32) -> U32 & U32 & U32:
  match ops:
    case Nil{}: (U32.add(c, 1), tb, eb)
    case Con{IConst{_, 0}, t}: v8m_in_khdr_cmp(vd, c31, t, c, tb, eb)
    case Con{ICmp{+cr, +cop, +l, +r}, Nil{}}:
      +rz = U32.is_eq(x_gu(vd, r, c31), 1)
      +lz = U32.is_eq(x_gu(vd, l, c31), 1)
      +ok = Bool.and(U32.is_eq(cr, c), Bool.and(Bool.or(U32.is_zero(cop), U32.is_eq(cop, 1)), Bool.or(rz, lz)))
      Bool.pick(U32 & U32 & U32, ok, (U32.add(Bool.pick(U32, rz, l, r), 1), Bool.pick(U32, U32.is_zero(cop), eb, tb),
          Bool.pick(U32, U32.is_zero(cop), tb, eb)), (0, 0, 0))
    case _: (0, 0, 0)
def v8m_match_in_khdr_mb(+fid: U32, +sid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +pdec: U32, +ip: U32, +in0: U32,
  +pre_ops: List<&2, IrOp>, +blks: List<&2, IrBlock>, +khid: U32, mb: Maybe<&2, IrBlock>) -> V8M:
  match mb:
    case Some{IrBlock{_, ops, TBr{c, tb, eb}}}:
      ra_un_pair(U32, U32 & U32, V8M, v8m_in_khdr_cmp(vd, c31, ops, c, tb, eb), kr1_ => p2 => (+kr1 = kr1_;
          ra_un_pair(U32, U32, V8M, p2, kbid => keid => low_if(V8M, U32.is_ne(kr1, 0),
              _ => v8m_match_in_k_mb(fid, sid, ar, vd, c31, pdec, ip, in0, pre_ops, khid, U32.sub(kr1, 1),
                va_fb(blks, kbid), va_fb(blks, keid)),
              _ => v8m_no()))))
    case _: v8m_no()
def v8m_match_out_step(+fid: U32, +ar: U32, +vd: Nat, +c31: RaVec<U32>, +km: RaVec<V8MK>, +blks: List<&2, IrBlock>,
  mb: Maybe<&2, IrBlock>) -> V8M:
  match mb:
    case Some{IrBlock{+sid, +sops, TTailCall{+tfid, Con{+pdec, +tf}}}}:
      +ok0 = Bool.and(U32.is_eq(tfid, fid), U32.is_eq(b5k_u32_list_len(tf), U32.sub(ar, 1)))
      low_if(V8M, ok0, _ => ra_un_pair(U32, U32, V8M, v8a_find_ip(vd, c31, ar, sops),
          ip_ => in0_ => (+ip = ip_; +in0 = in0_;
            low_if(V8M, U32.is_ne(ip, 0), _ => v8m_out_fin(fid, sid, ar, vd, c31, km, ip, in0, sops, tf,
                vm_os(vd, c31, ar, km, ip, in0, pdec, sops,
                  V8MOutSc{True{}, 0, 0, 0, 0, 0, 0, Nil{}, 0, 0, 0, 0, RVEmpty{}, RVEmpty{}})),
              _ => v8m_no()))),
        _ => v8m_no())
    case Some{IrBlock{+sid, +pre_ops, TJmp{+khid}}}:
      +pd1 = v8a_in_find_dec(vd, c31, 0, pre_ops)
      low_if(V8M, U32.is_ne(pd1, 0), _ => ra_un_pair(U32, U32, V8M, v8a_find_ip(vd, c31, ar, pre_ops),
          ip_ => in0 => (+ip = ip_;
            low_if(V8M, U32.is_ne(ip, 0),
              _ => v8m_match_in_khdr_mb(fid, sid, ar, vd, c31, U32.sub(pd1, 1), ip, in0, pre_ops, blks, khid,
                va_fb(blks, khid)),
              _ => v8m_no()))),
        _ => v8m_no())
    case _: v8m_no()
def v8m_match_outer(+km: RaVec<V8MK>, f: IrFn) -> V8M:
  match f:
    case IrFn{+fid, _, +ar, +nregs, _, False{}, False{}, +blks}:
      low_if(V8M, Bool.and(U32.is_ge(ar, 5), U32.is_le(ar, 16)), _ => (+vd = ra_vd_of(U32.max(nregs, ar));
          (+fid_1 = fid; +ar_1 = ar; +vd_1 = vd; +blks_1 = blks; ds = x_dblk(vd, ar, fid, blks,
            X64DefSt{RVEmpty{}, RVEmpty{}, False{}, False{}, False{}, False{}}); x_un_ds(V8M, ds,
              c31_p => _ => _ => stc => harr => _ => (+c31 = c31_p; low_if(V8M, Bool.and(stc, harr),
                _ => ra_un_pair(U32, U32, V8M, v8m_b0_of(vd_1, c31, blks_1),
                  s1_ => _ => (+s1 = s1_; low_if(V8M, U32.is_ne(s1, 0),
                    _ => v8m_match_out_step(fid_1, ar_1, vd_1, c31, km, blks_1, va_fb(blks_1, U32.sub(s1, 1))),
                      _ => v8m_no()))), _ => v8m_no()))))),
        _ => v8m_no())
    case _: v8m_no()
def v8m_emit_val(+buf: U32, +off: U32, +tv: U32, +is_flt: Bool, v: V8MVal, tail: List<&2, IrOp>) -> List<&2, IrOp>:
  match v:
    case V8MConst{+c}: Con{Bool.pick(IrOp, is_flt, IFlt{tv, c}, IConst{tv, c}), Con{IStore{buf, off, tv}, tail}}
    case V8MParam{p}: Con{IStore{buf, off, p}, tail}
    case V8MAddC{p, c}: Con{IConst{tv, c},
      Con{IBin{U32.add(tv, 1), 0, p, tv}, Con{IStore{buf, off, U32.add(tv, 1)}, tail}}}
    case V8MCSub{c, p}: Con{IConst{tv, c},
      Con{IBin{U32.add(tv, 1), 1, tv, p}, Con{IStore{buf, off, U32.add(tv, 1)}, tail}}}
    case V8MNone{}: tail
def v8m_tc_args(n: Nat, +idx: U32, +ip: U32, +j1: U32) -> List<&2, U32>:
  match n:
    case 0n: Nil{}
    case 1n+p: Con{Bool.pick(U32, U32.is_eq(idx, ip), j1, idx), v8m_tc_args(p, U32.add(idx, 1), ip, j1)}
def v8m_splice(m: V8M, f: IrFn) -> IrFn & Bool:
  match m f:
    case V8M{False{}, _, _, _, _, _, _, _, _, _, _, _, _, _, _} _: (f, False{})
    case V8M{True{}, +fi, +si, +ai, kc, k0, ob, ab, as0, bs0, +fl, +p3, zb, al, pa} IrFn{_, nm, _, +nr, e, f, m, +b}:
      +ar = U32.and(ai, 255)
      +ip = U32.shrn(ai, 8n)
      +op = U32.and(p3, 255)
      +ap = U32.and(U32.shrn(p3, 8n), 255)
      +bp = U32.shrn(p3, 16n)
      +nb = U32.add(opt_blks_max_id(b, 0), 1)
      +v = nr
      +buf = U32.add(v, 2)
      b_chk: IrBlock = IrBlock{nb, [IConst{v, 8}, ICmp{U32.add(v, 1), 2, 0, v}], TBr{U32.add(v, 1), si, U32.add(nb, 1)}}
      +s_pa = v8m_emit_val(buf, 65564, U32.add(v, 14), True{}, pa, [ICallDirect{U32.add(v, 16), 262143, [buf]}])
      +s_al = v8m_emit_val(buf, 65562, U32.add(v, 13), True{}, al, s_pa)
      +s_zb = v8m_emit_val(buf, 65560, U32.add(v, 12), True{}, zb, s_al)
      s_arr: List<&2, IrOp> = Con{IStore{buf, 9, op}, Con{IStore{buf, 10, ap}, Con{IStore{buf, 11, bp}, s_zb}}}
      s_fl: List<&2, IrOp> = Con{IConst{U32.add(v, 11), fl}, Con{IStore{buf, 8, U32.add(v, 11)}, s_arr}}
      +s_bs = v8m_emit_val(buf, 7, U32.add(v, 24), False{}, bs0, s_fl)
      +s_as = v8m_emit_val(buf, 6, U32.add(v, 9), False{}, as0, s_bs)
      +s_ab = v8m_emit_val(buf, 5, U32.add(v, 7), False{}, ab, s_as)
      +s_ob = v8m_emit_val(buf, 4, U32.add(v, 5), False{}, ob, s_ab)
      +s_k0 = v8m_emit_val(buf, 3, U32.add(v, 3), False{}, k0, s_ob)
      +s_kc = v8m_emit_val(buf, 2, U32.add(v, 17), False{}, kc, s_k0)
      b_vec: IrBlock = IrBlock{U32.add(nb, 1),
        Con{IAlloca{buf, 16}, Con{IStore{buf, 0, 0}, Con{IStore{buf, 1, ip}, s_kc}}},
        TBr{U32.add(v, 16), U32.add(nb, 2), si}}
      +m7 = U32.add(v, 19)
      +rem1 = U32.add(v, 20)
      +n8 = U32.add(v, 21)
      +j1 = U32.add(v, 22)
      b_ok: IrBlock = IrBlock{U32.add(nb, 2),
        [IConst{m7, 7}, IBin{rem1, 5, 0, m7}, IBin{n8, 1, 0, rem1}, IBin{j1, 0, ip, n8}],
        TTailCall{fi, Con{rem1, v8m_tc_args(U32.to_nat(U32.sub(ar, 1)), 1, ip, j1)}}}
      (IrFn{fi, nm, ar, U32.add(v, 26), e, f, m, b5k_list_app(IrBlock, v4_rw_b0(si, nb, b), [b_chk, b_vec, b_ok])},
        True{})
def v8m_splice_all(+km: RaVec<V8MK>, fns: List<&2, IrFn>, acc: List<&2, IrFn>, +hit: Bool) -> List<&2, IrFn> & Bool:
  match fns:
    case Nil{}: (b5k_list_rev(IrFn, acc), hit)
    case Con{+f, t}:
      ra_un_pair(IrFn, Bool, List<&2, IrFn> & Bool, v8m_splice(v8m_match_outer(km, f), f),
        f1 => h => v8m_splice_all(km, t, Con{f1, acc}, Bool.or(hit, h)))
def v8m_dec_arr(+off: U32, is_mut: Bool, +l_unsh: U32, +dp_off: U32, +mk_off: U32, acc: List<&2,
  X64Inst>) -> List<&2, X64Inst>:
  a0 = em(XJcc{5, 90}, em(XCmpRI{0, 6},
    em(XAluRI{5, 0, 127}, em(XShift{9, 0, 56, False{}}, em(XMovRR{0, 6}, em(XLoad{6, 14, off}, acc))))))
  a1 = em(XStore{4, mk_off, 0}, em(XAluRI{1, 0, 1}, em(XShift{8, 0, 0, True{}}, em(XMovRI32{0, 1},
    em(XAluRI{5, 1, 31}, em(XShift{9, 1, 40, False{}}, em(XMovRR{1, 6}, a0)))))))
  a2 = x_m40(0, em(XMovRR{0, 6}, a1))
  a3 = x_ifi(is_mut, a2, a => em(XJcc{8, 90}, em(XTestRR{6, 6}, a)),
    a => em(XLabel{l_unsh}, em(XShift{9, 0, 24, False{}}, em(XLoad{0, 0, 0}, em(XAluRR{0, 0, 15},
      em(XShift{8, 0, 3, False{}}, em(XJcc{9, l_unsh}, em(XTestRR{6, 6}, a))))))))
  em(XStore{4, dp_off, 0}, em(XAluRR{0, 0, 15}, em(XShift{8, 0, 3, False{}}, a3)))
def vm_l8(+base: U32, +disp: U32, +dst: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  em(XXmmRR{v_vx(5, 13), dst, 6}, em(XXmmLoad{38, base, U32.add(disp, 32)}, em(XXmmLoad{37, base, disp}, acc)))
def vm_f1(+base: U32, +disp: U32, +acc_y: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  em(XXmmRR{v_vx(acc_y, 0), acc_y, 5}, em(XXmmRR{v_vx(4, 2), 5, 5}, vm_l8(base, disp, 5, acc)))
def v8m_kloop(+is4: Bool, +has_al: Bool, +lbl: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  a0 = em(XXmmLoad{52, 6, 0}, em(XLabel{lbl}, acc))
  a1 = x_eif(has_al, XXmmRR{v_vx(13, 2), 4, 4}, a0)
  a2 = x_ifi(is4, a1, a => vm_f1(7, 192, 3, vm_f1(7, 128, 2, vm_f1(7, 64, 1, vm_f1(7, 0, 0, a)))),
    a => vm_f1(7, 0, 0, a))
  em(XJcc{5, lbl}, em(XAluRI{1, 1, 1}, em(XAluRR{0, 7, 10}, em(XAluRR{0, 6, 9}, a2))))
def v8m_tst_fl(+mask: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>: em(XAluRI{5, 0, mask}, em(XMovRR{0, 12}, acc))
def v8m_padd1(+has_b: Bool, +i: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  a0 = vm_l8(3, U32.mul(i, 64), 5, acc)
  a1 = x_eif(has_b, XXmmRR{v_vx(12, 2), 5, 5}, a0)
  em(XXmmRR{v_vx(5, 0), i, i}, a1)
def v8m_do1(+op: U32, +i: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match op:
    case 0: em(XXmmRR{v_vx(12, 2), i, i}, acc)
    case 1: vm_l8(3, U32.mul(i, 64), i, acc)
    case 2: em(XXmmRR{v_vx(i, 6), i, i}, acc)
    case 3: em(XXmmRR{v_vx(0, 7), i, 12}, acc)
    case 4: em(XXmmRR{v_vx(14, 2), i, i}, acc)
    case 5: v8m_padd1(False{}, i, acc)
    case 6: v8m_padd1(True{}, i, acc)
    case _:
      +disp = U32.mul(i, 64)
      em(XXmmStore{3, U32.add(disp, 32), 54}, em(XXmmRR{v_vx(i, 11), 6, 15},
        em(XXmmStore{3, disp, 53}, em(XXmmRR{v_vx(i, 10), 5, 15}, acc))))
def v8m_for4(+is4: Bool, +op: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  x_ifi(is4, acc, a => v8m_do1(op, 3, v8m_do1(op, 2, v8m_do1(op, 1, v8m_do1(op, 0, a)))), a => v8m_do1(op, 0, a))
def v8m_jblk(+is4: Bool, +lb: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  +step = Bool.pick(U32, is4, 32, 8)
  +bstep = Bool.pick(U32, is4, 256, 64)
  a0 = em(XLabel{U32.add(lb, 2)}, v8m_for4(is4, 0, em(XJcc{4, U32.add(lb, 2)}, v8m_tst_fl(2,
    v8m_for4(is4, 1, em(XLabel{U32.add(lb, 1)}, em(XJmp{U32.add(lb, 2)},
    v8m_for4(is4, 2,
      em(XLabel{U32.add(lb, 7)}, em(XJmp{U32.add(lb, 2)}, v8m_for4(is4, 3, em(XJcc{5, U32.add(lb, 7)}, v8m_tst_fl(16,
    em(XJcc{5, U32.add(lb, 1)}, v8m_tst_fl(1, em(XLabel{lb}, acc))))))))))))))))
  a1 = em(XLabel{U32.add(lb, 5)},
    v8m_kloop(is4, True{}, U32.add(lb, 4), em(XJmp{U32.add(lb, 5)}, v8m_kloop(is4, False{}, U32.add(lb, 3),
    em(XJcc{5, U32.add(lb, 4)}, v8m_tst_fl(4, em(XLoad{1, 4, 16}, em(XMovRR{7, 13}, em(XMovRR{6, 11}, a0)))))))))
  a2 = em(XLabel{U32.add(lb, 6)}, v8m_for4(is4, 4, em(XJcc{4, U32.add(lb, 6)}, v8m_tst_fl(8, a1))))
  a3 = em(XLabel{U32.add(lb, 8)}, v8m_for4(is4, 6, em(XLabel{U32.add(lb, 9)}, em(XJmp{U32.add(lb, 8)},
    v8m_for4(is4, 5, em(XJcc{5, U32.add(lb, 9)}, v8m_tst_fl(2, em(XJcc{4, U32.add(lb, 8)}, v8m_tst_fl(16, a2)))))))))
  em(XJcc{13, lb}, em(XCmpRI{8, step},
    em(XAluRI{1, 8, step}, em(XAluRI{0, 13, bstep}, em(XAluRI{0, 3, bstep}, v8m_for4(is4, 7, a3))))))
def x_emit_v8m_kern() -> X64Fn:
  a0 = em(XMovRR{14, 6}, em(XLoad{15, 7, 0}, em(XSubRsp{120}, em(XPush{15}, em(XPush{14},
    em(XPush{13}, em(XPush{12}, em(XPush{3}, em(XMovRR{5, 4}, em(XPush{5}, Nil{}))))))))))
  a1 = em(XStore{4, 16, 0}, em(XJcc{14, 90}, em(XTestRR{0, 0}, em(XLoad{0, 14, 16},
    em(XStore{4, 8, 0}, em(XJcc{14, 90}, em(XTestRR{0, 0}, em(XAluRI{5, 0, 4294967288}, em(XLoad{0, 14, 0}, a0)))))))))
  a2 = v8m_dec_arr(88, False{}, 2, 56, 64, v8m_dec_arr(80, False{}, 1, 40, 48, v8m_dec_arr(72, True{}, 0, 24, 32, a1)))
  a3 = em(XStore{4, 72, 0}, em(XAluRR{0, 0, 2}, em(XLoad{2, 4, 24}, em(XShift{8, 0, 3, False{}},
    em(XMovRR{0, 8}, em(XJcc{7, 90}, em(XCmpRR{9, 2}, em(XLoad{2, 4, 32},
    em(XAluRI{1, 9, 1}, em(XAluRR{0, 9, 0}, em(XLoad{0, 4, 8}, em(XMovRR{9, 8}, em(XAluRR{0, 8, 0}, em(XLoad{0, 14, 8},
    em(XLoad{8, 14, 32}, a2)))))))))))))))
  a4 = em(XLabel{3}, em(XJcc{3, 90}, em(XCmpRR{11, 8}, em(XJcc{2, 3}, em(XCmpRR{9, 10},
    em(XJcc{5, 3}, em(XCmpRR{0, 2}, em(XLoad{2, 4, 40}, em(XLoad{0, 4, 24},
    em(XStore{4, 88, 0}, em(XShift{8, 0, 3, False{}}, em(XMovRR{0, 1},
    em(XStore{4, 80, 0}, em(XAluRR{0, 0, 2}, em(XLoad{2, 4, 40}, em(XShift{8, 0, 3, False{}}, em(XMovRR{0, 10},
    em(XJcc{7, 90}, em(XCmpRR{11, 2}, em(XLoad{2, 4, 48}, em(XAluRR{0, 11, 2}, em(XMul{11, 1},
    em(XAluRI{1, 11, 1}, em(XAluRR{0, 11, 0}, em(XLoad{0, 4, 16}, em(XMovRR{11, 0}, em(XAluRR{0, 10, 2}, em(XMul{10, 1},
    em(XMovRR{10, 0}, em(XLoad{0, 14, 24}, em(XLoad{2, 14, 40},
    em(XJcc{4, 90}, em(XTestRR{1, 1}, em(XLoad{1, 14, 48}, a3))))))))))))))))))))))))))))))))))
  a5 = em(XLabel{4}, em(XJcc{3, 90}, em(XCmpRR{11, 8}, em(XJcc{2, 4}, em(XCmpRR{9, 10},
    em(XJcc{5, 4}, em(XCmpRR{0, 2}, em(XLoad{2, 4, 56}, em(XLoad{0, 4, 24},
    em(XStore{4, 104, 0}, em(XShift{8, 0, 3, False{}}, em(XMovRR{0, 1},
    em(XStore{4, 96, 0}, em(XAluRR{0, 0, 2}, em(XLoad{2, 4, 56}, em(XShift{8, 0, 3, False{}}, em(XMovRR{0, 10},
    em(XJcc{7, 90}, em(XCmpRR{11, 2}, em(XLoad{2, 4, 64}, em(XAluRI{1, 11, 1}, em(XAluRR{0, 11, 0}, em(XLoad{0, 4, 8},
    em(XAluRR{0, 11, 2}, em(XMul{11, 1}, em(XAluRI{1, 11, 1}, em(XAluRR{0, 11, 0}, em(XLoad{0, 4, 16},
    em(XMovRR{11, 0}, em(XAluRR{0, 10, 2}, em(XMul{10, 1}, em(XMovRR{10, 0}, em(XLoad{0, 14, 24}, em(XLoad{2, 14, 8},
    em(XJcc{4, 90}, em(XTestRR{1, 1}, em(XLoad{1, 14, 56}, a4)))))))))))))))))))))))))))))))))))))
  a6 = em(XLoad{10, 4, 104}, em(XLoad{9, 4, 88}, em(XLoad{13, 4, 96}, em(XLoad{11, 4, 80}, em(XLoad{3, 4, 72},
    em(XLoad{8, 4, 8}, em(XLoad{12, 14, 64}, em(XXmmRR{v_vx(15, 6), 15, 15},
    em(XXmmLoad{62, 14, 112}, em(XXmmLoad{61, 14, 104}, em(XXmmLoad{60, 14, 96}, a5)))))))))))
  a7 = v8m_jblk(True{}, 10, em(XJcc{12, 30}, em(XCmpRI{8, 32}, a6)))
  a8 = v8m_jblk(False{}, 31, em(XJcc{12, 50}, em(XCmpRI{8, 8}, em(XLabel{30}, a7))))
  a9 = em(XRet{}, em(XPop{5}, em(XPop{3}, em(XPop{12}, em(XPop{13},
    em(XPop{14}, em(XPop{15}, em(XAddRsp{120}, em(XLabel{91}, em(XAluRR{7, 0, 0}, em(XLabel{90},
    em(XJmp{91}, em(XMovRI32{0, 1}, em(XXmmRR{14, 0, 0}, em(XLabel{50}, a8)))))))))))))))
  X64Fn{"$v8m_kern", False{}, b5k_list_rev(X64Inst, a9)}
def x_codegen_o2_v8m(+vm: RaVec<U32>, +fm1: RaVec<String>, +heap_off: U32, +acc1: List<&2, X64Fn>,
  +fns2: List<&2, IrFn>, +hit: Bool) -> List<&2, X64Fn>:
  +fm2 = Bool.pick(RaVec<String>, hit, ra_vec_set(String, 9n, 262143, "$v8m_kern", fm1), fm1)
  +acc2 = Bool.pick(List<&2, X64Fn>, hit, Con{x_emit_v8m_kern(), acc1}, acc1)
  b5k_list_rev(X64Fn, x_lower_all(True{}, True{}, vm, fm2, heap_off,
      low_if(X64R2Scan, True{}, _ => x_scan_ret2_p1(fns2, x_r2_p1(fns2, X64R2P1{RVEmpty{}, RVEmpty{}, RVEmpty{}})),
        _ => X64R2Scan{RVEmpty{}, RVEmpty{}}), fns2, acc2))
def x_codegen_o2_fin(fns: List<&2, IrFn>, heap_off: U32, sc: V4Scan) -> List<&2, X64Fn>:
  V4Scan{vm, fm1, acc1} = sc
  +fns1 = v8r_inl_pass(v8r_splice_all(fns, V8SpRes{Nil{}, InlBank{UM0{}, RVEmpty{}}, False{}}))
  +km = opt_foldl0(~IrFn, ~RaVec<V8MK>, ~(f => m => v8m_put_k(v8m_match_kfn(f), m)), fns1, RVEmpty{})
  ra_un_pair(List<&2, IrFn>, Bool, List<&2, X64Fn>, v8m_splice_all(km, fns1, Nil{}, False{}),
    fns2 => hit => x_codegen_o2_v8m(vm, fm1, heap_off, acc1, fns2, hit))
def va_pr(+k: U32) -> U32:
  Bool.pick(U32, U32.is_zero(k), 6,
    Bool.pick(U32, U32.is_eq(k, 1), 8,
      Bool.pick(U32, U32.is_eq(k, 2), 9, Bool.pick(U32, U32.is_eq(k, 3), 10, Bool.pick(U32, U32.is_eq(k, 4), 11, 1)))))
def v8a_ptr_ops(+is_ld: Bool, lds: List<&2, V8ALd>, +k: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match lds:
    case Nil{}: acc
    case Con{_, t}:
      ins = Bool.pick(X64Inst, is_ld, XLoad{va_pr(k), 1, U32.add(32, U32.mul(k, 8))}, XAluRI{0, va_pr(k), 64})
      v8a_ptr_ops(is_ld, t, U32.add(k, 1), em(ins, acc))
def v8a_load_all(+rm: RaVec<U32>, +vd: Nat, lds: List<&2, V8ALd>, +k: U32, acc: List<&2, X64Inst>) -> List<&2, X64Inst>:
  match lds:
    case Nil{}: acc
    case Con{V8ALd{_, _, _, dv}, t}:
      v8a_load_all(rm, vd, t, U32.add(k, 1),
        (+preg = va_pr(k); +in_loc = x_gu(vd, dv, rm); +dx = v_rg(in_loc, 0); v_st(in_loc, dx,
          em(XXmmRR{v_vx(0, 13), dx, 1}, em(XXmmLoad{33, preg, 32}, em(XXmmLoad{32, preg, 0}, acc))))))
def v8a_dummy_defs(lds: List<&2, V8ALd>, fops: List<&2, IrOp>) -> List<&2, IrOp>:
  match lds:
    case Nil{}: fops
    case Con{V8ALd{_, _, _, dv}, t}: Con{IFlt{dv, 0}, v8a_dummy_defs(t, fops)}
def x_emit_v8a_fn(va: V8Arr) -> X64Fn:
  V8Arr{_, +fid, +name, +ar, nregs, _, _, _, +lds, _, _, +out_v, +invs, +fops, _} = va
  v4_un_ra(X64Fn, b5k_regalloc_v4(IrFn{fid, name, ar, nregs, False{}, False{}, False{},
      Con{IrBlock{0, v8a_dummy_defs(lds, fops), TTailCall{fid, Con{0, Con{out_v, invs}}}}, Nil{}}}),
    rm_ => vd_ => sc_ => (+rm = rm_;
      +vd = vd_;
      +sc = sc_;
      +frame = x64_align16(U32.add(64, U32.mul(sc, 32)));
      +out_loc = x_gu(vd, out_v, rm);
      v4_avx_fn(True{}, String.append("$v8a.", String.append("$direct.", name)), frame,
        a0 => a1 = v8a_ptr_ops(True{}, lds, 0, v8_emit_invs(1, 0, rm, vd, invs, 0, a0));
        a2 = v8a_load_all(rm, vd, lds, 0, em(XLabel{1}, a1));
        acc = opt_foldl2(~IrOp, ~RaVec<U32>, ~Nat, ~List<&2, X64Inst>,
          ~(r => v => op => a => v4_emit_op(r, v, op, a)), rm, vd, fops, a2);
        +ox = v_rg(out_loc, 0);
        a1_1 = em(XXmmStore{2, 0, 48}, em(XXmmRR{v_vx(ox, 10), 0, 1},
          em(XXmmRR{v_vx(1, 6), 1, 1}, v_ld(out_loc, 0, acc))));
        a3 = em(XXmmStore{2, 32, 49}, em(XXmmRR{v_vx(ox, 11), 1, 1}, v_ld(out_loc, 0, a1_1)));
        em(XXmmRR{14, 0, 0}, em(XJcc{5, 1},
          em(XAluRI{1, 7, 1}, em(XAluRI{0, 2, 64}, v8a_ptr_ops(False{}, lds, 0, a3))))))))
def v8a_match_fn(f: IrFn) -> V8Arr:
  match f:
    case IrFn{+fid, +name, +ar, +nregs, _, False{}, False{}, +blks0}:
      low_if(V8Arr, Bool.and(U32.is_ge(ar, 4), U32.is_le(ar, 16)),
        _ => +blks = Bool.pick(List<&2, IrBlock>, U32.is_le(ar, 64), opt_self_tc_blks(fid, ar, blks0), blks0);
        +vd = ra_vd_of(U32.max(nregs, ar));
        (+fid_1 = fid; +name_1 = name; +ar_1 = ar; +nregs_1 = nregs; +blks_1 = blks; ds = x_dblk(vd, ar, fid,
          blks, X64DefSt{RVEmpty{}, RVEmpty{}, False{}, False{}, False{}, False{}}); x_un_ds(V8Arr, ds,
            c31 => _ => _ => stc => harr => _ => low_if(V8Arr, Bool.and(stc, harr),
              _ => v8a_match_any(fid_1, name_1, ar_1, nregs_1, vd, c31, blks_1), _ => v8a_no()))),
        _ => v8a_no())
    case _: v8a_no()
def v8a_scan_one(va: V8Arr, st: V4Scan) -> V4Scan:
  match va st:
    case V8Arr{True{}, fid, name, ar, nregs, hid, rv, ip, lds, opb, oof, ov, invs, fops, iops} V4Scan{vm, fm, acc}:
      V4Scan{vm, fm,
        Con{x_emit_v8a_fn(V8Arr{True{}, fid, name, ar, nregs, hid, rv, ip, lds, opb, oof, ov, invs, fops, iops}), acc}}
    case _ _: st
def x_codegen_o2_sel(small: Bool, +fns: List<&2, IrFn>, fm0: RaVec<String>, heap_off: U32) -> List<&2, X64Fn>:
  match small:
    case True{}:
      x_codegen_o2_fin(fns, heap_off, opt_foldl0(~IrFn, ~V4Scan,
          ~(+f => s => v8a_scan_one(v8a_match_fn(f), v8r_scan_one(v8r_match_fn(f), v4_scan_one(v4_match_fn(f), s)))),
            fns, V4Scan{RVEmpty{}, fm0, Con{x64_make_apply_stub(), Con{x64_make_main_stub(), Nil{}}}}))
    case False{}:
      b5k_list_rev(X64Fn, x_lower_all(True{}, False{}, RVEmpty{}, fm0, heap_off, X64R2Scan{RVEmpty{}, RVEmpty{}}, fns,
        Con{x64_make_apply_stub(), Con{x64_make_main_stub(), Nil{}}}))
def x_codegen(is_o2: Bool, prog: IrProg) -> List<&2, X64Fn>:
  match is_o2 prog:
    case True{} IrProg{+fns, _, statics, _, _, _, _, _}:
      x_codegen_o2_sel(U32.is_le(b5k_list_len(IrFn, fns), 384), fns, x64_build_fn_map_go(fns, RVEmpty{}),
        x64_heap_off(statics))
    case False{} IrProg{+fns, _, statics, _, _, _, _, _}:
      +fm0 = x64_build_fn_map_go(fns, RVEmpty{})
      b5k_list_rev(X64Fn,
        x_lower_all(False{}, False{}, RVEmpty{}, fm0, x64_heap_off(statics), X64R2Scan{RVEmpty{}, RVEmpty{}}, fns,
        Con{x64_make_apply_stub(), Con{x64_make_main_stub(), Nil{}}}))
def b5k_codegen(prog: IrProg) -> List<&2, X64Fn>: x_codegen(False{}, prog)
def b5k_codegen_o2(prog: IrProg) -> List<&2, X64Fn>: x_codegen(True{}, prog)
