# Wave 27 Comprehensive Upstream `tests/**` Conformance & Soundness Audit (Proven-26)

**Compiler under test:** `/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2` (**Proven-26**, commit `5216a511`)  
**Runtime object:** `/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o`  
**Upstream oracle:** `research/agy/locked_bun.sh --check-only` (`bend2/main.ts` at upstream commit `6180be5b`)  
**CPU pin:** `taskset -c 3` · **Corpus:** all `1,872` top-level `tests/<ns>/*.bend` files across `24` namespaces  
**Artifacts:** [run_full_tests_w27.py](file:///home/ai/bend2_agy/research/agy/bend5k/conf_refresh_w27/run_full_tests_w27.py), [results_w27.json](file:///home/ai/bend2_agy/research/agy/bend5k/conf_refresh_w27/results_w27.json), [check_conformance_w27.json](file:///home/ai/bend2_agy/research/agy/bend5k/conf_refresh_w27/check_conformance_w27.json)

---

## 1. Executive Summary (Proven-26 vs Wave 20 / Wave 21 Baselines)

| Suite / Gate | Wave 20 (`Proven-20`) | Wave 21 (`L21`) | **Proven-26 (Wave 27 Refresh, CPU 3)** | Status / Delta |
|---|---:|---:|---:|---|
| **`check_conformance.py --suite all`** | `160 / 160` (`0` FA, `0` FR) | `200 / 200` (`0` FA, `0` FR) | **`200 / 200`** (`52` accept, `148` reject, `0` FA, `0` FR, `0` invalid `.o`, `5.78 ms` median)\* | **PASS** (0 regressions) |
| **`reg_w22_sound.py` (`-O0` + `-O2`)** | N/A | N/A | **`32 / 32` PASS** (`33.14s`) | **PASS** |
| **Lane A — Positive `tests/**` `--check-only` (non-foreign)** | `1,196 / 1,196` (`100.00%`, `0` FR) | `1,196 / 1,196` (`100.00%`, `0` FR) | **`1,212 / 1,213` (`99.92%`, `1` FR)** (`+106` foreign separated) | **1 FR** (`import/sugar_alias.bend`) |
| **Lane B — Negative `tests/**` `--check-only` (check-only fail)** | `510 / 550` (`92.73%`, `40` FA) | `550 / 550` (`100.00%`, `0` FA) | **`548 / 548` (`100.00%`, `0` FA)** (`+2` runtime-only `Error:` separated)\*\* | **0 FA** (100% sound on negative checks) |
| **Lane C — Closed-Main x86 `-O0` (runnable printable)** | `744 / 758` (`98.15%`) | `758 / 758` (`100.00%`) | **`720 / 730` (`98.63%`)** (`10` failures; `125` unsupported separated) | **10 `-O0` failures** (see §4) |
| **Lane C — Closed-Main x86 `-O2` (runnable printable)** | `744 / 758` (`98.15%`) | `758 / 758` (`100.00%`) | **`716 / 730` (`98.08%`)** (`14` failures = `10` `-O0` + **`4` `-O2`-only**) | **4 LIVE `-O2` MISCOMPILATIONS!** |
| **Lane C — `tests/{base,run,rfc}` (runnable, `-O0` & `-O2`)** | `162 / 163` (`99.39%`) | `163 / 163` (`100.00%`) | **`162 / 162` (`100.00%`)** on both `-O0` and `-O2` | **100.0% PASS** |

*\*Note on `check_conformance.py`: During the main 200-case run, 2 cases (`l19_neg_codex_goal_007`, `l19_neg_codex_goal_021`) hit the default 30s timeout on upstream `locked_bun.sh` while `bend5k_o2` rejected both in `<17 ms` with `o2_obj=False`. Re-running both cases against `locked_bun.sh --check-only` with a 90s timeout confirmed upstream `rc=1` (`SOME PROOFS FAIL`) on both -> **200 / 200 agreement**.*

*\*\*Note on Lane B: Out of `550` files whose `#|` lines start with `SOME PROOFS FAIL` or `Error:`, `2` (`reg/array_open_element.bend`, `reg/array_open_element_family.bend`) are compile/runtime-only `Error: an open Array element type` tests that BOTH upstream `locked_bun.sh --check-only` AND `bend5k_o2 --check-only` accept (`rc=0`). On all `548` true check-only negative tests, `bend5k_o2 --check-only` achieves **`548 / 548` (`100.00%`, `0` false accepts)**. Separately, on runnable `@unsafe` programs with `def main` (e.g., `run/array_atomic_fadd.bend`), upstream `--check-only` rejects `@unsafe` while upstream `gates/test.ts --checkup` and `bend5k_o2 --check-only` intentionally accept runnable `main` programs (rejecting `@unsafe` only in proof-only modules without `main`). Independent BendTT kernel proof (`--verdict`) remains explicitly distinct from `bend5k --check-only`.*

---

## 2. CRITICAL FINDING — 4 Live `-O0 PASS` vs `-O2 FAIL` Miscompilations

Every single one of the **4 runnable `-O0 PASS` -> `-O2 FAIL` divergences** fails at runtime with the **exact same error**: `bend: phase111: take arity mismatch` (`exit 1`)!

| # | Test Fixture | Expected (`#\|`) | `-O0` Result (`compile_ms` / `exec_ms`) | `-O2` Result (`compile_ms` / `exec_ms`) | Pattern / Suspect |
|---:|---|---|---|---|---|
| 1 | `check/mutual_type_def.bend` | `6` | **PASS** (`186.8 ms` / `8.1 ms`) | **FAIL**: `bend: phase111: take arity mismatch` (`exit 1`, `3828.7 ms`) | Dependent `Vec(n)` / `VCon{head, tail}` (`-p: Nat` erased param) |
| 2 | `compile/record_wide_boxed_params.bend` | `2944\n664\n...\n4825088` (10 lines) | **PASS** (`230.5 ms` / `23.6 ms`) | **FAIL**: prints 7 lines (`2944..15`), then `bend: phase111: take arity mismatch` (`exit 1`, `18023.2 ms`) | Wide boxed record parameters / WW arity |
| 3 | `proof/vec_safe_lookup.bend` | `30n` | **PASS** (`129.4 ms` / `3.6 ms`) | **FAIL**: `bend: phase111: take arity mismatch` (`exit 1`, `3961.2 ms`) | Dependent `Vec` constructor / erased param |
| 4 | `proof/vector_append.bend` | `(1n, 2n, 3n, Unit{})` | **PASS** (`126.7 ms` / `16.1 ms`) | **FAIL**: `bend: phase111: take arity mismatch` (`exit 1`, `3879.0 ms`) | Dependent `Vec` constructor / erased param |

*(A 5th `-O0 != -O2` row in `results_w27.json`, `show/nullary_adt_table.bend`, is an interpreter-only non-printable `main` type `Map<&2, U32>`: `-O0` hit `phase111: constructor arity mismatch` while `-O2` printed raw pointer `51413760`; it is excluded from runnable counts.)*

**Actionable diagnosis:** All 4 live `-O2` miscompilations trigger `phase111: take arity mismatch` (a closure/constructor take-arity mismatch between caller and callee/layout after `-O2` optimization, likely in WW / arity / STC inlining / constructor unboxing introduced in Waves 21–26). These 4 tests should be added to the permanent `-O2` regression gate immediately once fixed.

---

## 3. Lanes A & B — `--check-only` Breakdown (`1,872` Top-Level Tests)

- **Wall time:** `8.29s` total for all `1,872` files (`bend5k_o2 --check-only` median `4.6 ms`, mean `8.5 ms` across 2 workers on CPU 3).
- **Lane A (Positive non-foreign):** **`1,212 / 1,213` (`99.92%`)** — **1 false reject**:
  - `import/sugar_alias.bend`: `check: main: literal type mismatch (String)` (upstream `locked_bun.sh --check-only` accepts). Caused by `import ./sugar_alias_lib.bend as String` shadowing `String.append` during `"a" ++ "b"` typechecking in `check.bend`.
- **Lane B (Negative check-only soundness):** **`548 / 548` (`100.00%`)** — **0 false accepts**!
- **Explicitly Separated Unsupported / Non-Check Buckets (NOT counted as passes):**
  - `106` direct foreign-provider tests (`import "./...c"`, `import "./...js"`, or `foreign` declarations).
  - `2` compile/runtime-only `Error: an open Array element type` tests (`reg/array_open_element.bend`, `reg/array_open_element_family.bend`) accepted by both upstream `--check-only` and `bend5k_o2 --check-only` (tracked as failures in Lane C below).

### Per-Namespace `--check-only` Table

| Namespace | Pos Non-Foreign Pass / Total | Pos FR | Foreign (Sep.) | Neg True Reject / Total | Neg FA |
|---|---:|---:|---:|---:|---:|
| `base` | `45 / 45` | `0` | `0` | `4 / 4` | `0` |
| `check` | `125 / 125` | `0` | `0` | `168 / 168` | `0` |
| `compile` | `140 / 140` | `0` | `3` | `10 / 10` | `0` |
| `comptime` | `29 / 29` | `0` | `0` | `22 / 22` | `0` |
| `cost` | `4 / 4` | `0` | `0` | `1 / 1` | `0` |
| `eval` | `36 / 36` | `0` | `0` | `4 / 4` | `0` |
| `flatten` | `186 / 186` | `0` | `0` | `59 / 59` | `0` |
| `gfx` | `6 / 6` | `0` | `3` | `0 / 0` | `0` |
| `grade` | `2 / 2` | `0` | `0` | `15 / 15` | `0` |
| `halt` | `9 / 9` | `0` | `0` | `27 / 27` | `0` |
| `import` | `30 / 31` | **`1`** | `0` | `45 / 45` | `0` |
| `io` | `126 / 126` | `0` | `98` | `25 / 25` | `0` |
| `page` | `4 / 4` | `0` | `0` | `19 / 19` | `0` |
| `parse` | `87 / 87` | `0` | `0` | `86 / 86` | `0` |
| `printer` | `6 / 6` | `0` | `0` | `0 / 0` | `0` |
| `proof` | `87 / 87` | `0` | `0` | `35 / 35` | `0` |
| `reg` | `113 / 113`\* | `0` | `1` | `5 / 5` | `0` |
| `rfc` | `14 / 14` | `0` | `0` | `0 / 0` | `0` |
| `run` | `110 / 110`\*\* | `0` | `1` | `6 / 6` | `0` |
| `show` | `13 / 13` | `0` | `0` | `0 / 0` | `0` |
| `spec` | `2 / 2` | `0` | `0` | `13 / 13` | `0` |
| `state` | `8 / 8` | `0` | `0` | `8 / 8` | `0` |
| `stats` | `5 / 5` | `0` | `0` | `0 / 0` | `0` |
| `stuck` | `26 / 26` | `0` | `0` | `0 / 0` | `0` |
| **TOTAL** | **`1,212 / 1,213` (`99.92%`)** | **`1`** | **`106`** | **`548 / 548` (`100.00%`)** | **`0`** |

*\*`reg` includes the 2 runtime-only `Error:` tests accepted by upstream `--check-only` (`111` pure positive + `2` runtime-only `Error:`).*  
*\*\*`run` includes `run/array_atomic_fadd.bend` (`#|68\n#|2448.25`), a runnable `@unsafe` program with `def main` (accepted by `gates/test.ts --checkup` and `bend5k --check-only`).*

---

## 4. Lane C — Closed-Main x86 Execution (`-O0` and `-O2`)

Out of `1,872` top-level tests:
- **Excluded before Lane C (NOT counted as passes):** `550` negative check-fail tests, `106` direct foreign tests, `227` non-`main` / non-`Base` proof & library tests, and `134` `tests/io/` + `tests/gfx/` tests -> **`855` non-IO closed-main candidates** compiled & run at BOTH `-O0` and `-O2` (median compile: `182 ms` at `-O0`, `3,710 ms` at `-O2`).
- **Explicitly Separated Unsupported Lanes inside the 855 Candidates (NOT counted as passes):**
  - **`120` interpreter-only non-printable `main` types** (function / `Type` / `Quant` / `Eq` / matcher `main`, which upstream `gates/test.ts` checks & interprets only, never compiles to C/JS): `103` caught by `INTERP_ONLY_NON_PRINTABLE` / `phase111: main must be a closed ordinary segment` + `17` `tests/stuck/*.bend` function-typed `main` (`@x:Nat -> Nat`, etc.).
  - **`5` fixed immutable `runtime-agy.o` ABI limits:**
    1. `check/large_arity.bend` (`2000` params > `P111_REG_CAP = 256`)
    2. `reg/wide_record_drop.bend` (`Mk256`/`Mk300` > `uint8_t cid_arity` max 255)
    3. `reg/wide_record_stale.bend` (`MkS` 256 fields > `uint8_t cid_arity` max 255)
    4. `rfc/drop_spine_wide.bend` (`WSome` 300 fields > `uint8_t cid_arity` max 255)
    5. `run/array_nested_fork.bend` (`runtime-agy.o` `rfc_seal` only seals `TAG_CTR`, not `TAG_BLK`/`TAG_BUF`)
    *(Note: `reg/far_import.bend`, the 6th fixed-ABI item from L21, is already separated in the `106` foreign bucket.)*
- **Runnable Printable Closed-Main Tests:** **`730` total**:
  - **`-O0`:** **`720 / 730` (`98.63%`)** PASS (`10` failures)
  - **`-O2`:** **`716 / 730` (`98.08%`)** PASS (`14` failures = `10` `-O0` failures + `4` `-O2`-only miscompilations in §2)

### Categorized Table of All `10` Shared `-O0` & `-O2` Failures

| Category | Count | Fixtures | Observed Failure |
|---|---:|---|---|
| **ADT Show / Readback prints raw pointer** | `5` | `compile/show_family_field.bend`, `comptime/template_key_shape.bend`, `proof/monad_laws.bend`, `reg/const_shared_layout.bend`, `reg/show_array_layout_sum.bend` | Prints raw heap pointer (e.g. `51417856`) instead of constructor Show string (`Box{Inner{1, 2}}`, `MSome{Unit{}}`, `ChooseLeft{...}`, etc.) |
| **Missing compile-time open-Array rejection** | `2` | `reg/array_open_element.bend`, `reg/array_open_element_family.bend` | Expected `Error: an open Array element type` (`exit 1`); `bend5k_o2` compiles & prints `2` |
| **`do`-notation runtime arity mismatch** | `2` | `eval/do_notation_nested.bend`, `eval/do_notation_qualified.bend` | `bend: phase111: take arity mismatch` (`exit 1`) on both `-O0` and `-O2` |
| **Import alias `String` shadowing (`check.bend`)** | `1` | `import/sugar_alias.bend` | `check: main: literal type mismatch (String)` (same root cause as Lane A FR) |

### Per-Namespace Lane C Execution Table (Runnable Printable)

| Namespace | Runnable Total | `-O0` Pass | `-O2` Pass | `-O0` Fail | `-O2` Fail | Unsupported (Interp / Fixed-ABI) |
|---|---:|---:|---:|---:|---:|---:|
| `base` | `45` | `45` | `45` | `0` | `0` | `0 / 0` |
| `check` | `92` | `92` | `91` | `0` | **`1`** | `4 / 1` |
| `compile` | `140` | `139` | `138` | `1` | **`2`** | `0 / 0` |
| `comptime` | `29` | `28` | `28` | `1` | `1` | `0 / 0` |
| `cost` | `4` | `4` | `4` | `0` | `0` | `0 / 0` |
| `eval` | `18` | `16` | `16` | `2` | `2` | `17 / 0` |
| `flatten` | `11` | `11` | `11` | `0` | `0` | `46 / 0` |
| `grade` | `1` | `1` | `1` | `0` | `0` | `0 / 0` |
| `halt` | `9` | `9` | `9` | `0` | `0` | `0 / 0` |
| `import` | `23` | `22` | `22` | `1` | `1` | `0 / 0` |
| `page` | `2` | `2` | `2` | `0` | `0` | `0 / 0` |
| `parse` | `51` | `51` | `51` | `0` | `0` | `20 / 0` |
| `printer` | `0` | `0` | `0` | `0` | `0` | `6 / 0` |
| `proof` | `53` | `52` | `50` | `1` | **`3`** | `0 / 0` |
| `reg` | `110` | `106` | `106` | `4` | `4` | `1 / 2` |
| `rfc` | `13` | `13` | `13` | `0` | `0` | `0 / 1` |
| `run` | `104` | `104` | `104` | `0` | `0` | `4 / 1` |
| `show` | `9` | `9` | `9` | `0` | `0` | `2 / 0` |
| `spec` | `2` | `2` | `2` | `0` | `0` | `0 / 0` |
| `state` | `0` | `0` | `0` | `0` | `0` | `3 / 0` |
| `stats` | `5` | `5` | `5` | `0` | `0` | `0 / 0` |
| `stuck` | `9` | `9` | `9` | `0` | `0` | `17 / 0` |
| **TOTAL** | **`730`** | **`720` (`98.63%`)** | **`716` (`98.08%`)** | **`10`** | **`14`** | **`120 / 5`** |
