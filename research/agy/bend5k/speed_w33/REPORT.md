# Wave 33 (`L33-SPEED-ORACLE`): 1,040-Kernel Soundness Audit & General Native Speedups

- **Baseline:** Proven-32 (`0e7e7349`)
- **Modified Compiler Files:** `selfhost/bend5k/opt.bend`, `selfhost/bend5k/regalloc.bend`, `selfhost/bend5k/x64.bend`
- **Manifest Budget:** `997,183 / 1,050,000 B` (`52,817 B` headroom; `0 @unsafe`, `0` code lines `> 100` ch, `0` `;`)
- **Strict Seal:** Zero inspection or execution of `external_c_oracle_w24`.

## 1. General Compiler Passes Landed (5 Passes)

1. **Single-Pass Interleaved Linear Scan (`regalloc.bend`, C3):**
   Unified call-crossing (`cr`) and non-call-crossing (`nc`) live intervals into a single start-sorted linear scan (reusing `RaIv`'s dead 6th `Bool` field as `is_cr`), so callee-saved registers (`rbx, r12..r15`) are immediately available to hot non-call-crossing intervals whenever free instead of being blocked by late cold call-crossing intervals (`-500` static spills across `train20`).
2. **Hint-First Leaf Coalescing (`regalloc.bend`, C7/Probe 3):**
   Updated `rbp` for `is_lf` intervals to check coalescing hints across `lf -> cr -> ce` (already-used) *before* falling back to an arbitrary free leaf register, eliminating redundant `mov` copies around `imul`/`add`/`sub`/`lea`.
3. **Late Pure Induction-Update Sinking (`opt.bend` + `x64.bend`, post-`$v8m`/`$v8a`, C3/C5/C7):**
   Added `opt_sink_fn` / `opt_sink_blks` (linear, zero-duplication `opt_sink_ins`, restricted to `TTailCall`/`TJmp` loop blocks and invoked in `x64_lower_one_o2` *after* `$v8m` and `$v8a` vectorizers) to sink late-used pure `IBin`/`IUn` updates to right before trailing `ICopy`s / `TTailCall`. Frees induction-update registers across loop bodies and enables in-place `add $1, %r8d` / `sub $1, %r14`.
4. **2D Parametric Bounds-Check Hoisting (`x64.bend`, `XE kind=4` / `XH case 8`, C5/Probe 5):**
   Extended affine range analysis (`xn0`, `xlq`, `xn3`, `xeu`) to 2-parameter affine expressions `((p1 + (hpn?rem-1:0) + cpre) << sh) + p2 + cmax`, hoisting all 2D matrix bounds checks out of inner loops (`syr2k` `-18.9%`, `matmul16_ikj` `-24.0%`, `ud` `-5.9%`, `lu` `-2.8%`, `mvt` `-7.2%`). Also restricted slow-path inline `xko` array-sink in `xri` to `xbl(b)` fast paths.
5. **General 4x Scalar Loop Unrolling (`regalloc.bend`, `rd_u4`, C7/Probe 3):**
   Added a general `X64Inst`-level 4x loop unroller in `rd8` for clean straight-line counted loops (`2..24` insns, `XAluRI{1, rc, 1}; XJcc{5, lid}`, no control flow or writes to `rc`), with exact remainder handling and fresh label IDs (`100000..130000`).

## 2. Verification Gates (ALL PASS)

| Gate | Result |
|---|---|
| `build_b5k.py --check-only` (upstream Bun) | **PASS** (`42.72s`, `ALL PROOFS CHECK`) |
| 3-Stage Self-Host (`s2.o == s3.o`) | **BIT-IDENTICAL PASS** (`7fcfde6798a7e791ee46939c0c6608b8ac729793a4452583ccb9b9dfda7460c2`) |
| Self-Compile Time & Peak RSS | Stage 2 `11.63s`, Stage 3 `10.26s`, Peak RSS **`213.6 MiB`** (`218,712 KiB <= 230 MiB`) |
| Qualification Catalog (`run_qual_b5k.py`) | **64 / 64 O0 PASS** + **64 / 64 O2 PASS** |
| Law Gate (`law_gate.py`) | **22 / 22 Contracts PASS** + **13 / 13 `[GEN-MATRIX]` PASS** |
| Wave 22 Soundness (`reg_w22_sound.py`) | **32 / 32 PASS** |
| Checker Conformance (`check_conformance.py --suite all`) | **200 / 200 PASS** (`52 agree_accept`, `148 agree_reject`) |
| 1,040-Kernel Audit (`asm_miner_w31`) — Proven-32 | **1,040 / 1,040 (100%) PASS**, `0 O2_MISCOMPILE` (`results_1k_proven32.json`) |
| 1,040-Kernel Audit (`asm_miner_w31`) — Wave 33 Stage-2 | **1,040 / 1,040 (100%) PASS**, `0 O2_MISCOMPILE` (`results_1k_wave33.json`) |
| Hygiene (`opt.bend`, `regalloc.bend`, `x64.bend`) | `0` code lines `>100` ch, `0` `;`, `0 @unsafe`, `997,183 / 1,050,000 B` |

## 3. Performance Results

### Probe 3 & Probe 5 Exemplars (CPU 3, Interleaved, 2 warmups + 6 timed runs)
- **Probe 3 (`tsvc_042_s313_dot_u32`):** `5.25ms -> 4.58ms` (**1.15x faster, `-12.8%`**, `chk=4030137232`)
- **Probe 5 (`cgd_057_matmul16_ikj`):** `8.06ms -> 6.12ms` (**1.32x faster, `-24.0%`**, `chk=1571726995`)

### 1,040-Kernel Pareto Cluster Geomeans (`Proven-32` -> `Wave 33 Stage-2`)
- `C3_STACK_SPILLS_REG_PRESSURE`: `3.07x -> 2.85x` (`-7.2%`)
- `C4_MISSING_SIMD_VECTORIZATION`: `3.20x -> 2.98x` (`-6.9%`)
- `C7_SCALAR_MOV_UNROLL_ILP`: `2.96x -> 2.76x` (`-6.8%`)
- `C5_ARRAY_GUARD_AND_TAG_CHECKS`: `3.55x -> 3.32x` (`-6.5%`)
- `C6_BRANCH_DISPATCH_AND_CMOV`: `N=5 (2.53x) -> N=0`

### `external_c_train_w25` (`N = 20`, CPU 3, 3 runs)
- **Same-day Proven-32 A/B (`proven32_ab_train20.json`):** `1.5418x O2` / `1.8024x O3-nat`
- **Wave 33 Stage-2 (`wave33_final_train20.json`):** **`1.5234x O2` / `1.7691x O3-nat`** (20/20 `chk OK`, `0 @unsafe`, median RSS `4,196 KiB`)
- **Interleaved A/B Geomean (`Wave 33 / Proven-32` across all 20 programs):** **`0.9697x` (`-3.03%`)**, led by `s3_polybench_syr2k` (`-18.9%`), `s2_polybench_mvt` (`-7.2%`), `s1_crypto_sha1` (`-6.8%`), `s3_embench_ud` (`-5.9%`), `s5_crypto_md5` (`-4.9%`), `s1_crypto_arcfour` (`-4.3%`), `s2_polybench_fdtd2d` (`-4.0%`), `s4_crypto_md2` (`-3.4%`), `s5_embench_depthconv` (`-3.2%`), `s2_polybench_lu` (`-2.8%`).
