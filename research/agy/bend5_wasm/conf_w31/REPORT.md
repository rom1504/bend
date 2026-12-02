# Wave 31 Full Upstream `tests/**` Conformance Audit for `selfhost/bend5_wasm/`

**Track:** `L31-WASM-CONFORMANCE-100` (`selfhost/agy`, CPU 2)  
**Compiler under test:** `selfhost/bend5_wasm/` (built natively from `selfhost/bend5_wasm/bend5_wasm.manifest` via `bend5k_o2`)  
**Wasm runtime / validator:** Bun `v1.4.3` (`WebAssembly.validate` + in-process batched host mirroring `selfhost/bend5_wasm/run_wasm.mjs`)  
**Corpus:** Exact Wave 27 runnable non-foreign printable closed-main upstream `tests/**` suite (**`730`** tests across `20` namespaces) + **`5`** x86-`runtime-agy.o`-fixed-ABI bonus tests (`735` total)  
**Artifacts:** [run_upstream_wasm_tests.py](file:///home/ai/bend2_agy/research/agy/bend5_wasm/conf_w31/run_upstream_wasm_tests.py), [results.json](file:///home/ai/bend2_agy/research/agy/bend5_wasm/conf_w31/results.json)

---

## 1. Executive Summary

| Metric | `bend5_wasm -O0` | `bend5_wasm -O2` | Native `bend5k_o2` (W27 `-O0` / `-O2`) |
|---|---:|---:|---:|
| **Compiled (no compile err/timeout)** | **`730 / 730` (`100.00%`)** | **`730 / 730` (`100.00%`)** | `729 / 730` / `729 / 730` |
| **`WebAssembly.validate` PASS** | **`730 / 730` (`100.00%`)** | **`730 / 730` (`100.00%`)** | N/A |
| **Execution PASS (bit-identical `#\|`)** | **`636 / 730` (`87.12%`)** | **`592 / 730` (`81.10%`)** | `720 / 730` (`98.63%`) / `716 / 730` (`98.08%`) |
| **Failures (`stdout_mismatch` / `runtime_trap` / `exec_timeout`)** | `94` (`75` / `17` / `2`) | `138` (`119` / `17` / `2`) | `10` / `14` |
| **`-O0 PASS` -> `-O2 FAIL` Divergences** | — | **`44`** (ALL 1 root cause!) | `4` |
| **`-O2 PASS` -> `-O0 FAIL` Divergences** | — | **`0`** | `0` |
| **Median Compile Latency (`--base-cache`)** | **`16.48 ms`** | **`148.80 ms`** | `182 ms` / `3,710 ms` |
| **Median Wasm Exec Latency (batched Bun)** | **`0.62 ms`** | **`0.68 ms`** | — |
| **Bonus x86-fixed-ABI (`5` tests)** | **`1 / 5`** (`reg/wide_record_stale.bend`) | **`1 / 5`** (`reg/wide_record_stale.bend`) | `0 / 5` (immutable `runtime-agy.o`) |

### Headline Findings
1. **100.00% Compilation & 100.00% `WebAssembly.validate`:** Every single one of the `730` runnable upstream tests compiled cleanly with zero compiler crashes/timeouts and passed `WebAssembly.validate` at **both `-O0` and `-O2`**!
2. **All `44` `-O0 PASS -> -O2 FAIL` divergences share ONE exact bug** in `selfhost/bend5_wasm/wasm.bend` (`wk_scan_use_op`, lines 989–1009): type-specialized local narrowing (`w_vkind`) narrows parameter `arg` of polymorphic `__b5k_apply` (`fid == 0`) to `i32` when `-O2` inlines a `U32` closure arm, truncating upper 32-bit tags/CIDs of non-`U32` values (causing `bend5_wasm runtime fail: 1` right after printing the correct output).
3. **Every single one of the `94` `-O0` failures is accounted for across just `7` surgical root causes** (`85` Wasm-backend/host fixes -> **`721 / 730` = `98.77%`** + `9` shared frontend/lower fixes -> **`730 / 730` = `100.00%`**).

---

## 2. Per-Namespace Breakdown (`730` Runnable Printable Tests)

| Namespace | Total | `-O0` Pass | `-O2` Pass | `-O0` Fail | `-O2` Fail |
|---|---:|---:|---:|---:|---:|
| `base` | 45 | 42 | 41 | 3 | 4 |
| `check` | 92 | 88 | 87 | 4 | 5 |
| `compile` | 140 | 127 | 95 | 13 | 45 |
| `comptime` | 29 | 28 | 26 | 1 | 3 |
| `cost` | 4 | 4 | 4 | 0 | 0 |
| `eval` | 18 | 16 | 13 | 2 | 5 |
| `flatten` | 11 | 11 | 8 | 0 | 3 |
| `grade` | 1 | 1 | 1 | 0 | 0 |
| `halt` | 9 | 9 | 9 | 0 | 0 |
| `import` | 23 | 23 | 23 | 0 | 0 |
| `page` | 2 | 2 | 2 | 0 | 0 |
| `parse` | 51 | 50 | 50 | 1 | 1 |
| `proof` | 53 | 28 | 28 | 25 | 25 |
| `reg` | 110 | 87 | 86 | 23 | 24 |
| `rfc` | 13 | 12 | 12 | 1 | 1 |
| `run` | 104 | 85 | 84 | 19 | 20 |
| `show` | 9 | 7 | 7 | 2 | 2 |
| `spec` | 2 | 2 | 2 | 0 | 0 |
| `stats` | 5 | 5 | 5 | 0 | 0 |
| `stuck` | 9 | 9 | 9 | 0 | 0 |
| **TOTAL** | **730** | **636 (`87.12%`)** | **592 (`81.10%`)** | **94** | **138** |

---

## 3. Complete Root-Cause Taxonomy (100% Accounted For)

### A. `-O2`-Only Divergences (`44` tests: `44 / 44` = ONE root cause)

- **Observed symptom (identical on all 44 tests):** Prints the **exact expected stdout**, then immediately aborts with `bend5_wasm runtime fail: 1` (`exit 1`).
- **Minimal reproducer:** `tests/compile/alias_def.bend` (`want='21'`, `-O0` -> `'21'`, `-O2` -> `'21\nbend5_wasm runtime fail: 1\nexit 1'`).
- **Exact root cause (`selfhost/bend5_wasm/wasm.bend:989-1009`):**
  - `wk_scan_use_op` infers local storage kinds (`1 = i32`, `2 = f32`, `3 = i64`) by scanning operand uses, but **omits** `ICtor` fields, `IReuse` fields, `ICallDirect` args, `IApply` arg, `IStore` val, `IMutField` val, `TRet` val, and `TTailCall` args.
  - At `-O2`, `opt.bend` inlines a `U32`-consuming closure (e.g. `x => U32.mul(x, 3)`) into one switch arm of `__b5k_apply(clo, arg)` (`fid = 0`). Because `arg` (`v = 1`) is used in `IBin{MUL}` in that arm and only passed to `ICtor`/`ICallDirect`/`TRet` in the remaining arms, `w_vkind` classifies `arg` as kind `1` (`i32`).
  - `wasm.bend` then emits `local.get 1; i32.wrap_i64; local.set tmp` at function entry of `__b5k_apply`, **truncating the upper 32 bits (tag + CID)** of every tagged value/continuation passed through `__b5k_apply`! When the IO trampoline next dispatches on the corrupted continuation, `__b5k_apply` hits its default `TFail{1}`.
- **All 44 affected fixtures:** `base/result_maybe.bend`, `check/closure_pipeline_cost.bend`, `compile/alias_def.bend`, `compile/bang_intrinsic_closure.bend`, `compile/bare_ref_value.bend`, `compile/boxed_ctor_reuse.bend`, `compile/closure_cps.bend`, `compile/closure_dynamic_apply.bend`, `compile/closure_linear_hof.bend`, `compile/closure_partial_app.bend`, `compile/closure_record_shared.bend`, `compile/closure_tainted_dispatch.bend`, `compile/dead_code_prune.bend`, `compile/dollar_name_sanitize.bend`, `compile/eta_closure_body.bend`, `compile/fork_closure_capture.bend`, `compile/fork_closure_stress.bend`, `compile/gpu_mark_closure.bend`, `compile/gpu_reach_apply.bend`, `compile/gpu_reach_closure_box.bend`, `compile/gpu_reach_closure_chain.bend`, `compile/gpu_reach_closure_far.bend`, `compile/gpu_reach_closure_indexed.bend`, `compile/gpu_reach_closure_instances.bend`, `compile/gpu_reach_closure_list.bend`, `compile/gpu_reach_closure_mutual.bend`, `compile/gpu_reach_closure_name_key.bend`, `compile/gpu_reach_closure_pair.bend`, `compile/gpu_reach_closure_typed.bend`, `compile/gpu_reach_closure_wrapped.bend`, `compile/gpu_reach_plain.bend`, `compile/let_headed_app.bend`, `compile/local_name_livelock.bend`, `compile/over_application.bend`, `comptime/op_ns.bend`, `comptime/tmpl.bend`, `eval/either_suite.bend`, `eval/maybe_ops.bend`, `eval/open_closure.bend`, `flatten/closure_inline.bend`, `flatten/redex_hideouts.bend`, `flatten/taint_hoist_capture.bend`, `reg/brw_closure_capture.bend`, `run/closures_hof.bend`.

---

### B. Shared `-O0` & `-O2` Failures (`94` tests = `85` Wasm-backend/host + `9` shared `check`/`lower`)

| # | Category | Count | Minimal Reproducer | Exact Root Cause |
|---:|---|---:|---|---|
| **B1** | **Array Tree Ops (`Single`/`Concat`) + CoW + Atomics + Array Show** | **`35`** | `compile/array_generic_cell.bend` (stack overflow), `compile/array_equality.bend` (`204` vs `104`), `rfc/drop_array_spine.bend` (timeout), `show/array_elements.bend` | `wasm_emit_arrop` (`wasm.bend:607-665`) does not implement `aop = 8` (`Single`), `9` (`Concat`), `208` (`is_Single`), `209` (`is_Concat`), `218` (`un_Single`), `219` (`un_Concat`) — all fall through to `0`, causing infinite recursion (`13` stack overflows + `2` timeouts) and wrong values (`18` + `compile/float_unboxed_ctor.bend` + `reg/share_tuple_global.bend`). Additionally, `aop = 73/74/79/80/81` mutate in place without checking `rc > 1` (missing CoW clone), `aop = 178..185` (`Array.atomic.*`) are unimplemented, and `run_wasm.mjs` lacks `Array` rendering in `showVal`. |
| **B2** | **Equality Proof `showVal` Syntax (`=={}` vs `{==}`)** | **`28`** | `proof/reflexivity_basic.bend` (`want='{==}'`, `got='=={}'`) | `run_wasm.mjs:191`: `if (kind === 5) return "=={}";` — must return `"{==}"`. |
| **B3** | **`F32.show` Precision, `F32.pow` Unit Base & `F32.read`** | **`11`** | `run/float_printing.bend` (`0.33333334` vs `0.333333`), `run/f32_pow_unit_base.bend` (`1` vs `NaN`), `run/f32_read_whitespace.bend` | (a) `run_wasm.mjs:65` uses `f.toPrecision(6)` instead of IEEE-754 `f32` shortest round-trip decimal (`7` tests incl. `reg/intr_chain_deep.bend`); (b) `run_wasm.mjs:289` uses JS `Math.pow` where `pow(1, NaN/inf)` is `NaN` instead of `1` (`1` test); (c) `run_wasm.mjs:299-305` trims whitespace and double-rounds `str -> f64 -> f32` (`3` tests). |
| **B4** | **`Nat.divmod(_, 0)` & 48-bit `Nat` Overflow Check** | **`5`** | `base/nat_divmod_zero.bend` (`6n` vs `5n`), `run/nat_overflow.bend` | (a) `wasm_body_rt_nat_divmod` (`wasm.bend:291`) sets `r = 0` when `b == 0` instead of `r = a` (`3` tests: `base/nat_divmod_zero.bend`, `base/nat_native_model.bend`, `run/nat_div_native.bend`); (b) `aop = 162/164/165` (`Nat.add`/`Nat.mul`/`Nat.double`) lack the `>= 2^48` overflow guard printing `bend: a Nat past the largest immediate 2^48-1` and `exit(1)` (`2` tests: `run/nat_overflow.bend`, `run/nat_overflow_wide.bend`). |
| **B5** | **Shift Count `>= 32` Masking (`IBin` `SHL`/`SHR`)** | **`3`** | `compile/uint_literal_suffix.bend` (`(5 - 7) >> 191n`: `1n` vs `2n`), `proof/shift_left_mask.bend`, `proof/shift_right_mask.bend` | `wasm_emit_ibin_u32` (`wasm.bend:501-502`) emits bare `i32.shl` / `i32.shr_u`, which in Wasm masks shift count mod 32 instead of returning `0` when `u64(rhs) >= 32`. |
| **B6** | **Invalid Unicode `Char` Codepoint & POSIX `ENOENT` String** | **`3`** | `show/char_any_code.bend`, `run/string_contains_lent.bend`, `base/read_bounds.bend` | (a) `run_wasm.mjs:81` calls `String.fromCodePoint(ch)` which throws `RangeError` for `ch > 0x10ffff` (`2` tests); (b) `run_wasm.mjs:333` returns Node's `e.message` (`ENOENT: no such file...`) instead of POSIX `strerror(ENOENT)` (`No such file or directory`) (`1` test). |
| **B7** | **Shared Frontend/Lower Gaps (also fail on native `bend5k_o2` W27)** | **`9`** | `compile/show_family_field.bend`, `eval/do_notation_nested.bend`, `reg/array_open_element.bend` | Identical to Wave 27 native `bend5k_o2`: `5` ADT Show descriptor gaps (`show_family_field`, `template_key_shape`, `monad_laws`, `const_shared_layout`, `show_array_layout_sum`), `2` `do`-notation lowering bugs (`do_notation_nested`, `do_notation_qualified`), `2` missing compile-time open-Array rejections (`array_open_element`, `array_open_element_family` — which currently hit the `Array` stack overflow at runtime in Wasm). |
| **TOTAL** | | **`94`** | | **`636 + 94 = 730` (100% accounted for)** |

---

## 4. Bonus: x86 Immutable `runtime-agy.o` Fixed-ABI Tests (`5` Tests)

| Fixture | Native `bend5k_o2` (W27) | `bend5_wasm -O0` | `bend5_wasm -O2` | Notes |
|---|---|---|---|---|
| `reg/wide_record_stale.bend` | FAIL (256 fields > `uint8_t`) | **PASS** | **PASS** | **Wasm already beats `runtime-agy.o`!** |
| `reg/wide_record_drop.bend` | FAIL (300 fields > `uint8_t`) | `stdout_mismatch` (`501/` vs `501/501`) | `stdout_mismatch` (`501/` vs `501/501`) | `rt_sink` / wide drop check |
| `rfc/drop_spine_wide.bend` | FAIL (300 fields > `uint8_t`) | `runtime_trap` (stack overflow) | `runtime_trap` (stack overflow) | Deep Wasm call stack |
| `run/array_nested_fork.bend` | FAIL (`rfc_seal` only seals `TAG_CTR`) | `runtime_trap` (stack overflow) | `runtime_trap` (stack overflow) | Fixed by **B1** (`Array` `Single`/`Concat` + CoW) |
| `check/large_arity.bend` | FAIL (`2000` params > `P111_REG_CAP=256`) | `validate_fail` | `validate_fail` | Hard WebAssembly spec limit: max `1,000` function params |

---

## 5. Concrete Minimal Fix Plan for Wave 32 (`100%` Wasm Conformance)

| Step | Target File | Minimal Change (~LoC) | Cumulative `-O0` | Cumulative `-O2` |
|---:|---|---|---:|---:|
| **0** | *(Baseline W31)* | — | `636 / 730` (`87.12%`) | `592 / 730` (`81.10%`) |
| **1** | `selfhost/bend5_wasm/wasm.bend` (`wk_scan_use_op`, L989–1019) | Mark escaping operands (`ICtor`, `IReuse`, `ICallDirect`, `IApply` arg, `IStore` val, `IMutField` val, `TRet`, `TTailCall`) as kind `3` (`i64`) and keep `fid == 0` (`__b5k_apply`) params as `i64` (~15 lines) | `636 / 730` (`87.12%`) | **`636 / 730` (`87.12%`, `0` divergences!)** |
| **2** | `selfhost/bend5_wasm/run_wasm.mjs` (L191) + `playground.html` | Change `if (kind === 5) return "=={}";` to `return "{==}";` (1 line) | `664 / 730` (`90.96%`) | `664 / 730` (`90.96%`) |
| **3** | `selfhost/bend5_wasm/wasm.bend` (`wasm_emit_arrop`, L607–665) + `run_wasm.mjs` | Implement `aop = 8, 9, 208, 209, 218, 219` (`Single`/`Concat` + match/split), CoW `rc > 1` clone guard on `73/74/79/80/81`, `Array.atomic.*` (`178..185`), and `Array` pretty-printer (~90 lines) | **`699 / 730` (`95.75%`)** | **`699 / 730` (`95.75%`)** |
| **4** | `selfhost/bend5_wasm/run_wasm.mjs` (L60–68, L289, L298–307) | Exact `f32` shortest-roundtrip `formatF32`, IEEE-754 `powf(1, NaN/inf)=1`, strict single-rounded `f32_read` (~40 lines) | `710 / 730` (`97.26%`) | `710 / 730` (`97.26%`) |
| **5** | `selfhost/bend5_wasm/wasm.bend` (L291, L646–654) | `rt_nat_divmod(a, 0) = (0, a)` (1 line) + `>= 2^48` overflow guard on `Nat.add/mul/double` (~20 lines) | `715 / 730` (`97.95%`) | `715 / 730` (`97.95%`) |
| **6** | `selfhost/bend5_wasm/wasm.bend` (L501–502) | Guard `IBin` `SHL`/`SHR` (`op = 8, 9`) for `u64(rhs) >= 32 -> 0` (~8 lines) | `718 / 730` (`98.36%`) | `718 / 730` (`98.36%`) |
| **7** | `selfhost/bend5_wasm/run_wasm.mjs` (L81, L333) | Safe `> 0x10ffff` codepoint handling + POSIX `strerror(ENOENT)` (~10 lines) | **`721 / 730` (`98.77%`)** | **`721 / 730` (`98.77%`)** |
| **8** | Shared `lower.bend` / `check.bend` (sync with `bend5k`) | Fix `5` ADT Show descriptors, `2` `do`-notation lowerings, `2` open-Array compile-time rejections | **`730 / 730` (`100.00%`)** | **`730 / 730` (`100.00%`)** |

**Bottom line:** ~185 lines of surgical fixes in `wasm.bend` + `run_wasm.mjs` take `bend5_wasm` from `636/730` (`-O0`) / `592/730` (`-O2`) to **`721 / 730` (`98.77%`) at BOTH `-O0` and `-O2` with ZERO `-O0/-O2` divergences** (surpassing Wave 27 native `bend5k_o2`!), and syncing the 9 shared frontend/lower fixes reaches **`730 / 730` (`100.00%`)**!
