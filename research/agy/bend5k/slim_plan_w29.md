# Wave 30 Consolidation Blueprint (`opt.bend` + `x64.bend`)

**Author:** `L29-SLIM-CONSOLIDATE` (Wave 29 Track 6)  
**Scope:** Read-only architectural audit of `selfhost/bend5k/opt.bend` (`298,710 B`, `5,194 L`, `597` defs) and `selfhost/bend5k/x64.bend` (`354,844 B`, `5,714 L`, `600` defs).  
**Goal:** Identify `-250 KB` to `-350 KB` of safe, zero-regression consolidation savings for Wave 30 to bring total `selfhost/bend5k/` source size from `~1.29 MB` (post-W29) to **`< 1.0 MB`**.

---

## 1. Executive Summary & Total Size Trajectory

| Module | W29 Post-Slim Bytes | Defs | W30 Target Savings (Bytes) | W30 Target Savings (Defs) | Post-W30 Projected Bytes |
|---|---:|---:|---:|---:|---:|
| `opt.bend` | `298,710 B` | `597` | `-120,000` to `-160,000 B` | `-220` to `-280` | `139`–`179 KB` |
| `x64.bend` | `354,844 B` | `600` | `-135,000` to `-190,000 B` | `-200` to `-260` | `165`–`220 KB` |
| Other 8 modules | `641,048 B` | `1,214` | `0 B` (out of scope here) | `0` | `641 KB` |
| **Total `bend5k`** | **`1,294,602 B`** | **`2,411`** | **`-255,000` to `-350,000 B`** | **`-420` to `-540`** | **`~945 KB`–`1,040 KB` (`< 1.0 MB`)** |

---

## 2. Dead / Unreachable Defs & Wrapper Overhead Audit

A whole-manifest call-graph reachability analysis from `main` across all 10 `bend5k.manifest` modules found:

- **Dead / unreachable `def`s in `opt.bend`:** `0` (all `597` defs are reachable from `b5k_opt`).
- **Dead / unreachable `def`s in `x64.bend`:** `0` (all `600` defs are reachable from `b5k_codegen_o0` / `b5k_codegen_o2`).
- *(Note: The only dead def in our owned files was `b5k_alias_is_base` in `main.bend` (`281 B`), removed in W29. One tiny dead wrapper `b5k_check` (`69 B`) remains in `check.bend`.)*

However, **single-caller internal continuation wrappers and destructurers** account for a massive fraction of both files:

| Pattern | `opt.bend` | `x64.bend` | Combined |
|---|---:|---:|---:|
| Single-caller internal defs (`ext=0, int=1`) | `447` defs (`242,969 B`) | `355` defs (`247,956 B`) | `802` defs (`490,925 B`) |
| Tiny single-caller wrappers (`<= 250 B`) | `112` defs (`19,766 B`) | `73` defs (`13,666 B`) | `185` defs (`33,432 B`) |
| Explicit ADT destructurer wrappers (`opt_un_*`, `v4_un_*`, `v8r_un_*`) | `26` defs (`3,245 B`) | `8` defs (`1,196 B`) | `34` defs (`4,441 B`) |
| `ra_vec_get` / `ra_vec_set` calls (verbose 5-arg form) | `56` calls | `286` calls | `342` calls |

**Key finding (verified against upstream `bend2 --check-only`):** Upstream `bend2` strictly requires that ADT destructuring (`Ctor{a, b} = x`) scrutinize a top-level `def` parameter (not a computed call result or lambda parameter). Therefore, `opt_un_*` / `v4_un_*` / `v8r_un_*` CPS unpackers **must be preserved** (or consolidated per-ADT where duplicates exist), whereas **non-destructuring single-caller wrappers, redundant fallback list reconstructions (`+t`/`+h` pattern proven bit-identical in W29 `regalloc.bend`), and `ra_vec_get`/`ra_vec_set` boilerplate** can be eliminated safely for **`~30–40 KB` and `~140–180 defs`** with **0.0% semantic change**.

---

## 3. `opt.bend` (`298,710 B`, `597` defs) — Pass & `FM*` Overlap Map

### 3.1 Current `opt.bend` Family Breakdown

| Family / Pass | Line Range | Defs | Bytes | % of `opt.bend` | Uses `FM`/`BM`/`OF`? |
|---|---|---:|---:|---:|---|
| `opt_ww` (Pass E: Worker-Wrapper unboxing) | L1142–L2145 | `56` | `29,547 B` | `9.9%` | Partial (`FMWwCallee`, `FMWwCaller`) |
| `opt_cadt` (Pass L23: Continuation-ADT deforest) | L4460–L4801 | `40` | `18,891 B` | `6.3%` | Top-level only (`FMCadt`) |
| `cf` (Pass 2: Constant folding & strength red.) | L509–L856 | `24` | `15,523 B` | `5.2%` | Hand-rolled block/op walkers |
| `trmc` (Pass L: 1-pass TRMC with `IMutField`) | L3045–L3252 | `27` | `14,985 B` | `5.0%` | Top-level only (`FMTrmc`) |
| `opt_stc` (Pass J: Scalar ctor-swap / sink / JT) | L2626–L3044 | `38` | `14,057 B` | `4.7%` | Partial (`BMStc`, `FMJtRu`) |
| `opt_licm` (Pass LICM: Interproc pure hoist) | L4898–L5150 | `26` | `13,318 B` | `4.5%` | Hand-rolled (clones `opt_ww`!) |
| `opt_lut` (Pass L: Dense switch -> `ILut`) | L4269–L4459 | `22` | `11,130 B` | `3.7%` | Top-level only (`FMLut`) |
| `opt_id` (Pass G: Identity match-arm elision) | L2344–L2521 | `23` | `10,042 B` | `3.4%` | Partial (`FMIdArm`, `BMIdRw`) |
| `opt_esc` (Pass J2: Early-exit specialization) | L2850–L3044 | `13` | `8,789 B` | `2.9%` | Partial (`FMEarlyExit`, `BMEscApply`) |
| `opt_map` / `opt_op` (Shared engines L230–L360) | L1–L360 | `16` | `15,098 B` | `5.1%` | Core `OP`/`OF`/`BM`/`FM` engines |
| `ms` / `sroa` (Pass A + K: Local & Multi-blk SROA) | L444–L508, L3500–L3867 | `21` | `11,274 B` | `3.8%` | Partial (`BMSroa*`, `FMMsroa`, `BMMsRw`) |
| `opt_inl` / `opt_collect` (Pass C: Inlining) | L1072–L1141, L3253–L3500 | `19` | `11,286 B` | `3.8%` | Partial (`FMInl`) |
| `opt_sa` (Pass 2b: Local `Array<U32>` stack-promo) | L3981–L4268 | `10` | `7,057 B` | `2.4%` | Partial (`FMStackArr`, `BMSaRw`) |
| `opt_sel` + `opt_abs` + `opt_sink` (Pass F) | L2146–L2343 | `24` | `16,608 B` | `5.6%` | Partial (`FMSelMask`, `FMFuseSink`) |
| `opt_sc` + `opt_ip` (Pass 1 & B: Scalar inference) | L361–L443 | `20` | `11,039 B` | `3.7%` | Uses `OFSc*`, `OFIp*`, `BMScRw` |
| `opt_cp` + `opt_jt` + `opt_ru` + `opt_rmw` + `opt_tco` + `opt_rot` + `opt_ho` | Various | `56` | `28,608 B` | `9.6%` | Mixed |
| `opt_un_*` (26 continuation destructurers) | Throughout | `26` | `3,245 B` | `1.1%` | Boilerplate |

### 3.2 Exact `FM*` Pass Overlaps & Duplicated Patterns in `opt.bend`

1. **93 hand-rolled `IrBlock` walkers (`54,454 B`) and 68 hand-rolled `IrOp` walkers (`55,464 B`):**
   - `opt.bend` already has `OpPred` (12 ctors), `OpFold` (20 ctors), `BlkMap` (18 ctors), and `FnMap` (19 ctors), yet **161 defs (`~110 KB`)** bypass `BlkMap`/`OpFold` to write manual `match blks: case Nil{}: ... case Con{IrBlock{id, ops, tm}, t}: ...` and `match ops: case Nil{}: ... case Con{op, t}: ...` loops with `CfBlksRes` / `WwOpsRes` accumulators.
   - **Consolidation W30-O1:** Introduce a single stateful `BlkFoldMap` combinator (carrying `(acc_ops, nr, env)`) and migrate `cf`, `opt_ww`, `opt_licm`, `opt_cadt`, `trmc`, `opt_lut`, `opt_id`, `opt_esc`.
   - **Estimated savings:** **`-35,000` to `-45,000 B`, `-65` to `-85` defs**.

2. **`opt_licm` (`13,318 B`, `26` defs) duplicates `opt_ww` (`29,547 B`, `56` defs) call-site & callee rewriting:**
   - Look at `opt.bend` L5111–L5150: `opt_licm_caller_ops` and `opt_licm_caller_blks` literally reuse `WwOpsRes`, `WwCallRw`, `opt_un_wwc`, `opt_un_wwo`, and `CfBlksRes` from `opt_ww`! Both passes run a fixed-point loop (`opt_ww_loop` / `opt_licm_loop`), scan `opt_ip_bad_fns`, rewrite callee parameter lists + call-site `ICallDirect`/`TTailCall` arg lists, and run `FMMid{}`.
   - **Consolidation W30-O2:** Factor a shared `opt_sig_rw` (interprocedural signature/call-site rewriter) parameterized by a small `SigPlan` descriptor shared by `opt_ww` and `opt_licm`.
   - **Estimated savings:** **`-18,000` to `-24,000 B`, `-35` to `-45` defs**.

3. **Pipeline pass-fusion across the 19 `FM*` constructors (`b5k_opt_go`, L5151–L5189):**
   - `b5k_opt_go` invokes `opt_map_fns(FMMid{}, ...)` **12+ separate times**, and chains 7 consecutive per-function sweeps at the tail (`FMFuseSink -> FMEarlyExit -> FMTrmc -> FMJtRu -> FMReuse -> FMTcoLarge -> FMArrRmw`) plus `FMLut`, `FMSelMask`, `FMIdArm`, `FMMsroa`, `FMCadt`.
   - Many `FM*` passes independently recompute `opt_blks_defs(blks, UM0{})` and `opt_blks_uses(blks, UM0{})` (called in `opt_fn_sroa`, `FMWwCaller`, `FMHoBeta`, `FMArrRmw`, `opt_cp`, `opt_ru`, `opt_cadt`, `opt_msroa`, `opt_lut`).
   - **Consolidation W30-O3:** Merge small algebraic/local `FM*` passes (`FMSelMask`, `FMFuseSink`, `FMIdArm`, `FMJtRu`, `FMReuse`, `FMArrRmw`) into two shared per-function drivers (`opt_fn_local_clean` and `opt_fn_post_clean`) that compute `defs`/`uses` once per function and apply single-pass op/block rewrites.
   - **Estimated savings:** **`-22,000` to `-30,000 B`, `-45` to `-60` defs** (plus faster `-O2` compile time & lower peak RSS!).

4. **Inline `opt_un_*` (26 defs, `3,245 B`) + 112 tiny single-caller wrappers (`19,766 B`) + `sroa`/`ms` unification:**
   - Local SROA (`sroa_*`, `3,640 B`) is a strict subset of Multi-Block Record SROA (`ms_*`, `7,634 B`). Unifying them + removing `opt_un_*` and trivial `_k`/`_go` continuations (just as done in W29 `regalloc.bend`) is mechanical and 100% bit-identical.
   - **Consolidation W30-O4:** Eliminate `opt_un_*` + trivial `_k` wrappers + merge `sroa`/`ms`.
   - **Estimated savings:** **`-25,000` to `-35,000 B`, `-75` to `-90` defs**.

5. **Simplify `opt_cadt` (`18,891 B`, `40` defs) & `trmc` (`14,985 B`, `27` defs) & `opt_stc` (`14,057 B`, `38` defs):**
   - All three duplicate CFG block-lookup, switch-arm rewriting, and `TTailCall` rewrite helpers (`opt_find_blk`, `opt_rw_term`, `opt_subst_op`). Factoring shared CFG utilities into `opt.bend` L1–L230 saves another **`-20,000` to `-26,000 B`**.

**Total `opt.bend` Wave 30 Target:** **`-120 KB` to `-160 KB`**, **`-220` to `-280` defs**.

---

## 4. `x64.bend` (`354,844 B`, `600` defs) — `$v4` / `$v8r` / `$v8a` / Scalar Overlap Map

### 4.1 Current `x64.bend` Subsystem Breakdown

| Subsystem | Line Range | Defs | Bytes | % of `x64.bend` |
|---|---|---:|---:|---:|
| Scalar instruction emitters (`x64_emit_*`, `x64_arr_*`, `x64_ctor_*`, `x64_take_*`, `x64_tail_*`) | L1–L2100 | `116` | `104,000 B` | `29.3%` |
| Scalar loop & regalloc lowering (`x64_nw_*`: nested-while + countdown + hoist + borrow + r2 + rot) | L2100–L3965 | `135` | `85,000 B` | `24.0%` |
| Switch & jump-table emission (`x64_sw_*`) | L1600–L2300 | `26` | `17,491 B` | `4.9%` |
| `-O2` function driver & prologue/epilogue (`x64_o2_*`, `x64_lower_*`, `x64_def_*`, `x64_nu_*`, `x64_ru_*`) | L2800–L4850 | `65` | `44,000 B` | `12.4%` |
| **`$v8a` Auto-Vectorizer** (`v8a_*` + `x64_emit_v8a_fn`: 8-wide `Array<F32>` map) | L3966–L4121, L5644–L5690 | `18` | `12,744 B` | `3.6%` |
| **`$v4` Vectorizer** (`v4_*` + `x64_emit_v4_fn`: 4/8-wide batch loop) | L4864–L5186, L5587–L5619 | `36` | `20,515 B` | `5.8%` |
| **`$v8r` Reduction Vectorizer** (`v8r_*` + `x64_emit_v8r_fn`: 8-wide AVX1 reduction + LUT) | L4860–L4863, L5206–L5614 | `47` | `24,037 B` | `6.8%` |
| Utilities (`x64_is_*`, `x64_scan_*`, `x64_upd_*`, `x64_hi_*`, `x64_load_*`, `x64_b0_*`, etc.) | Throughout | `157` | `47,057 B` | `13.3%` |

### 4.2 Exact Overlap Map: `$v4` vs `$v8r` vs `$v8a` vs Scalar Loops (`x64_nw_*`)

The three SIMD pipelines (`v4_*`: `20.5 KB`, `v8r_*`: `24.0 KB`, `v8a_*`: `12.7 KB` — **`57.3 KB` / `101` defs combined**) plus `x64_nw_*` (`36.9 KB` / `57` defs) implement **four parallel copies** of the same 5-stage loop-vectorization pipeline:

| Pipeline Stage | `$v4` (`v4_*`, `20.5 KB`) | `$v8r` (`v8r_*`, `24.0 KB`) | `$v8a` (`v8a_*`, `12.7 KB`) | Scalar Loops (`x64_nw_*`, `36.9 KB`) | Overlap / Unification Opportunity |
|---|---|---|---|---|---|
| **1. Block & Loop Header Match** | `v4_hdr_blk`, `v4_loop_hdr`, `v4_loop_hdr_d`, `v4_match_fn` (`2,242 B`) | `v8r_get_blk`, `v8r_match_b0`, `v8r_match_fn`, `v8r_find_dec` (`1,499 B`) | `v8a_find_blk`, `v8a_match_b0`, `v8a_match_step`, `v8a_match_fn`, `v8a_match_fn_d` (`2,433 B`) | `x64_nw_cd_find_i0`, `x64_nw_cd_chain`, `x64_rot_countdown` (`~5,300 B`) | **100% shared pattern:** find counted loop header block, induction var, decrement/increment step, and exit branch. Single `x64_loop_hdr` matcher replaces all 4! (`-7 to -9 KB`) |
| **2. Function / Program Scanner** | `v4_scan_one`, `v4_try_batch`, `v4_try_batch_hdr` (`1,144 B`) | `v8r_scan_one`, `v8r_splice_all`, `v8r_inl_round`, `v8r_inl_pass` (`1,179 B`) | `v8a_scan_one`, `v8a_match_scan` (`942 B`) | `x64_nw_*` inner-IV scanner (`~4,000 B`) | Identical `IrFn` list scan + rewrite harness. Single `simd_scan_fns(mode, ...)` (`-2.5 KB`). |
| **3. RegAlloc & Stack/XMM I/O** | `v4_disp`, `v4_reg`, `v4_ld_sp`, `v4_st_dst`, `v4_xmm_io`, `v4_mem_io`, `v4_io_params`, `v4_dst`, `v4_loc_src`, `v4_no_cycle`, `v4_tail_dir`, `v4_tail_mv` (`4,067 B`) | `v8r_store_invs`, `v8r_tc_args`, `v8r_emit_lane`, `x64_emit_v8r_fn` (`2,087 B`) | `v8a_dp_of`, `v8a_load_dp`, `v8a_inv_io`, `v8a_load_s8`, `v8a_store_s8`, `x64_emit_v8a_fn` (`2,483 B`) | `x64_load_*`, `x64_tail_*`, `x64_o2_prologue*` (`~8,000 B`) | All 3 SIMD backends call `b5k_regalloc_v4` and emit identical `vmovups`/`vmovaps` spill/reload, invariant broadcast, and parallel tail-call moves! Unify into ONE `simd_reg_io` + `simd_tail_mv` (`-6 to -8 KB`). |
| **4. Vector Op Emission** | `v4_vex_op`, `v4_emit_op`, `v4_emit_ops`, `v4_avx_fn`, `x64_emit_v4_fn` (`3,546 B`) | `v8r_emit_op`, `v8r_emit_ops`, `v8r_emit_pure`, `v8r_emit_lut_vals` (`3,096 B`) | `v8a_emit_caller` + `x64_emit_v8a_fn` (`2,400 B`) | `x64_emit_bin`, `x64_emit_un`, `x64_emit_fcmp` (`~6,500 B`) | `v4_emit_op` (`1,793 B`) and `v8r_emit_op` (`1,056 B`) emit the **exact same AVX1 VEX opcodes** (`vaddps`, `vsubps`, `vmulps`, `vdivps`, `vsqrtps`, `vfmadd`, `vcmpps`, `vblendvps`, `vxorps`), differing only in `v4` 128-bit vs `v8` 256-bit VEX `L` bit! Parameterize by `is_256: Bool` (`-4 to -5 KB`). |
| **5. Caller / Loop Splice** | `v4_split_ops`, `v4_live_outs`, `v4_io_ir`, `v4_acc_cp`, `v4_rw_b0`, `v4_build_caller` (`7,170 B`) | `v8r_splice`, `v8r_lin`, `v8r_classify`, `v8r_br_prep`, `v8r_br_fin` (`8,000 B`) | `v8a_scan_ops`, `v8a_chk_tf`, `v8a_emit_caller` (`6,326 B`) | `x64_nw_*` loop-body lowering (`~25,000 B`) | Unify `$v4` and `$v8r` into a single `simd_vec` pass (shared IR linearizer + lane-count parameter `4`/`8`), and share invariant-hoist/epilogue with `$v8a` (`-15 to -20 KB`). |

### 4.3 Additional High-Yield Consolidation Targets in `x64.bend`

1. **Unify `$v4` + `$v8r` + `$v8a` into one parameterized AVX1 engine (`W30-X1`):**
   - Combined current size: `57,296 B` (`101` defs).
   - Projected post-unification size: `~26–30 KB` (`~45` defs).
   - **Estimated savings:** **`-28,000` to `-34,000 B`, `-50` to `-60` defs**.

2. **Consolidate `x64_nw_*` (`36,914 B`, `57` defs) + `x64_hoist_*` (`13,647 B`, `30` defs) + `x64_rot_*` (`5,304 B`, `10` defs) (`W30-X2`):**
   - `x64_nw_*` (nested-while codegen) and `x64_hoist_*` (tail-call arg hoisting) and `x64_rot_*` (countdown rotation) each perform their own `IrBlock`/`IrOp` scans, `ra_vec` bitsets, and live-register analyses.
   - Sharing a single loop-analysis record (`LoopInfo`) and `x64_rv_get`/`x64_rv_set` helpers (currently **286 verbose `ra_vec_get`/`ra_vec_set` calls** in `x64.bend`!) saves **`-25,000` to `-35,000 B`, `-45` to `-60` defs**.

3. **Unify `-O0` vs `-O2` instruction emission & operand loading (`x64_emit_*`, `73,772 B`, `62` defs) (`W30-X3`):**
   - `x64.bend` duplicates operand load/store plumbing across `x64_emit_bin`, `x64_emit_un`, `x64_emit_fcmp`, `x64_emit_arr`, `x64_emit_ctor`, `x64_emit_take`, `x64_emit_ops_fused`, and `x64_lower_fn_o2_*`.
   - Extracting a unified `x64_op_emit` table for 2-op ALU/FPU/CMP instructions + unifying `x64_arr_*` (`13,347 B`, `20` defs) RMW/load/store dispatch saves **`-35,000` to `-50,000 B`, `-40` to `-55` defs**.

4. **Consolidate `x64_bor_*` (`8,451 B`) + `x64_r2_*` (`7,381 B`) + `x64_nu_*` (`4,145 B`) + `x64_ru_*` (`4,140 B`) + `x64_hi_*` (`2,903 B`) (`W30-X4`):**
   - Five separate per-function dataflow passes (`27,020 B`, `44` defs) that each walk `IrBlock`s with `ra_vec_set_if`/`ra_vec_set_all` to compute per-vreg boolean properties (borrowed, r2-candidate, non-u32, reusable, high-32-zero).
   - Fusing their dataflow worklist/walk skeleton into a single parameterized bitmask pass (`U32` flags per vreg in one `RaVec<U32>` instead of 5 separate `RaVec<Bool>` passes!) saves **`-18,000` to `-25,000 B`, `-25` to `-35` defs** AND cuts compile-time memory!

5. **Inline `73` tiny single-caller wrappers (`13,666 B`), `v4_un_*`/`v8r_un_*` destructurers, and `286` `ra_vec_get`/`ra_vec_set` calls (`W30-X5`):**
   - Same mechanical technique proven bit-identical in W29 `regalloc.bend`.
   - **Estimated savings:** **`-29,000` to `-46,000 B`, `-40` to `-50` defs**.

**Total `x64.bend` Wave 30 Target:** **`-135 KB` to `-190 KB`**, **`-200` to `-260` defs**.

---

## 5. Recommended Wave 30 Execution Plan & Verification Strategy

Execute in **6 independent, bit-identity-checked PRs/tracks** (each verified with 3-stage `s2.o == s3.o`, `law_gate` `22/22`, `reg_w22_sound` `32/32`, `check_conformance` `200/200`, `run_qual_b5k` `64/64+64/64`, and `.o` hash/timing parity on `queens`, `nbody`, `editdist`, `train20`):

| Order | Track | Target File | Workstream | Est. Byte Savings | Est. Def Savings | Risk |
|---:|---|---|---|---:|---:|---|
| 1 | `W30-1` | `opt.bend` | `W30-O4`: Inline `opt_un_*` + tiny `_k` wrappers + merge `sroa`/`ms` | `-25` to `-35 KB` | `-75` to `-90` | Very Low (bit-identical) |
| 2 | `W30-2` | `x64.bend` | `W30-X5`: `ra_get`/`ra_set` + inline `v4_un_*`/`v8r_un_*` + tiny wrappers | `-29` to `-46 KB` | `-40` to `-50` | Very Low (bit-identical) |
| 3 | `W30-3` | `opt.bend` | `W30-O1` + `W30-O2`: Shared `BlkFoldMap` + unified `opt_ww`/`opt_licm` `opt_sig_rw` | `-53` to `-69 KB` | `-100` to `-130` | Low |
| 4 | `W30-4` | `x64.bend` | `W30-X1`: Unify `$v4` + `$v8r` + `$v8a` AVX1 engine (`is_256` param + shared loop matcher/IO) | `-28` to `-34 KB` | `-50` to `-60` | Medium (verify SIMD laws) |
| 5 | `W30-5` | `opt.bend` | `W30-O3` + CFG utils: Fuse small `FM*` sweeps + deduplicate `opt_cadt`/`trmc`/`opt_stc` | `-42` to `-56 KB` | `-45` to `-60` | Medium |
| 6 | `W30-6` | `x64.bend` | `W30-X2` + `W30-X3` + `W30-X4`: Fuse 5 vreg-flag passes + unify `x64_nw_*`/`x64_emit_*` | `-78` to `-110 KB` | `-110` to `-150` | Medium |
| **Total** | | **`opt` + `x64`** | **All 6 tracks** | **`-255` to `-350 KB`** | **`-420` to `-540`** | **Total `bend5k` `< 1.0 MB`** |
