# L31-WASM-STACK-MINIMIZE — V8 Call-Stack Floor Profiling & Minimization for `bend5_wasm.wasm`

## Executive Summary

We profiled, root-caused, and minimized the Node.js v24 / V8 `--stack-size` floor of `selfhost/bend5_wasm/` during full 23k-LOC self-compilation (`s1.wasm -> s2.wasm`, `-O2`) and all 5 uncached playground presets.

| Workload (Node.js v24.22.1 V8, CPU 3) | Baseline min `--stack-size` | Fixed min `--stack-size` | Improvement |
|---|---:|---:|---:|
| **Self-Host (`s1 -> s2`, 23k LOC, `-O2`)** | **508 KB** (504 KB fails) | **72 KB** (68 KB fails) | **7.06× lower (-85.8%)** |
| **N-Body (uncached, SIMD128)** | **664 KB** (660 KB fails) | **56 KB** (Node JS floor) | **11.86× lower (-91.6%)** |
| **Hello World (uncached)** | **260 KB** (256 KB fails) | **56 KB** (Node JS floor) | **4.64× lower (-78.5%)** |
| **Fibonacci (uncached)** | **260 KB** (256 KB fails) | **56 KB** (Node JS floor) | **4.64× lower (-78.5%)** |
| **Queens (uncached)** | **260 KB** (256 KB fails) | **56 KB** (Node JS floor) | **4.64× lower (-78.5%)** |
| **Mandelbrot (uncached)** | **260 KB** (256 KB fails) | **56 KB** (Node JS floor) | **4.64× lower (-78.5%)** |

> Note: On Node.js v24.22.1, `--stack-size=52` fails in `0.04s` inside Node's own ESM/JS bootstrap before Wasm executes, so **56 KB is the absolute Node.js v24 V8 floor**. All 5 presets now run at the 56 KB engine floor, and full 23k-LOC self-hosting passes bit-identically at **72 KB** — well inside the `<= 64–96 KiB` target and >7× below Chrome's 512 KiB WebWorker/mobile budget.

### Additional Verified Wins
- **Bit-identical self-hosting (`sha256(s1_fixed) == sha256(s2_fixed)`):** `e7788d44476e48e36ae354627cad3a8102674ee2d0308f1a0b236fc6a2fea4db` (PASS at `72 KB`, `80 KB`, `96 KB`, `128 KB`, `256 KB`, `512 KB`, `1024 KB`).
- **Binary size:** `2,440,306 B` -> **`2,399,037 B`** (**-41,269 B / -40.3 KiB** smaller because packed local indices fit in 1-byte LEB128).
- **V8 self-host compile speed:** `8.40s` (`512 KB` baseline) -> **`5.27s`** (`72 KB` fixed, **-37% faster** due to smaller Liftoff/TurboFan frames and bytecode).

---

## Root-Cause Analysis

### 1. Massive Wasm Local Frames (14.2 KiB/frame in Liftoff)
In baseline `selfhost/bend5_wasm/wasm.bend`, `wasm_assign_vlocs` assigned a **distinct, permanent Wasm local** to every SSA virtual register `v ∈ [arity, nr)`. In large pattern-matching walkers (`low_go`, `p_apply_k`, `b5k_chk_work`, `low_show_go`, `b5k_chk_eval_w`), V8 Liftoff allocated 4–8 bytes on the native call stack per declared local:

- At **500 KB** (Self-Host) and **650 KB** (N-Body), V8 overflowed after only **35–46 recursive frames** of `wasm-function[1021]` (`low_go`, **2,169 locals = 14,192 B/frame**: `46 × 14.2 KiB ≈ 653 KiB`).
- At **256 KB** and **128 KB** (Self-Host), V8 overflowed after **17–36 recursive frames** of `wasm-function[774]` (`b5k_chk_work`, **1,025 locals = 6,828 B/frame**: `36 × 6.8 KiB ≈ 245 KiB`).

### 2. Nested-Onion RPO Ordering of `TBr` Decision Trees
Applying linear-scan liveness local-slot packing alone reduced `b5k_chk_work` from 1,025 -> 67 locals and `p_apply_k` from 1,705 -> 132 locals, but left `low_go` at **344 locals (2,696 B/frame)** and N-Body at **136 KB**.

Inspecting `local.set` / `local.get` byte spans in `low_go` revealed a 300-deep **nested onion**:
- `loc 10`: `set @ 1688`, `last get @ 77944`
- `loc 50`: `set @ 3262`, `last get @ 75455`
- `loc 100`: `set @ 5281`, `last get @ 73235`
- `loc 250`: `set @ 19150`, `last get @ 45131`

Why? In `wasm_rpo_succs`, `case TBr{_, thn, els}: Con{thn, Con{els, Nil{}}}` pushed `thn` (the match arm body `arm_i`) onto the DFS stack before `els` (the next test `test_{i+1}`). In reverse post-order, this placed all `test_1 .. test_300` in the first 24 KB and all `arm_300 .. arm_1` in reverse order in the last 50 KB — causing every variable unpacked in `test_i` and used in `arm_i` to have an artificially huge linear interval spanning all 299 other arms!

**1-line fix:** Swapping to `Con{els, Con{thn, Nil{}}}` places each `arm_i` immediately after `test_i`, collapsing all 300 mutually-exclusive arms into disjoint intervals and shrinking `low_go` from **344 -> 42 locals (280 B/frame)** — a **50.7× reduction from baseline!**

### 3. Deep Non-Tail Recursion on Compiler-Scale Lists/Blocks
Once local-frame bloat was eliminated, binary-searching below 176 KB surfaced three exact non-tail-recursive bottlenecks over compiler-scale lists (`~1,500–3,000` elements):
1. `chk_map2` (`selfhost/bend5_wasm/check.bend`, `wasm-function[487]`): non-tail `Con{f(c1, c2, h), chk_map2(...)}` over ~3,000 Book definitions (adjacent `chk_map` was already tail-recursive via `chk_map_go` + `b5k_list_rev`).
2. `wasm_rpo_sw_succs` (`selfhost/bend5_wasm/wasm.bend`, `wasm-function[1862]`): non-tail `Con{tgt, wasm_rpo_sw_succs(t, acc)}` over ~1,500 `TSwitch` arms in `__b5k_apply`.
3. `wasm_emit_sf_blks` (`selfhost/bend5_wasm/wasm.bend`): self-recursive call nested inside a `w_if` closure over ~1,500 blocks in `__b5k_apply`.

---

## Top Functions by Local-Frame Size (Before vs. After)

| Function | Baseline Locals (Frame Bytes) | Fixed Locals (Frame Bytes) | Frame Reduction |
|---|---:|---:|---:|
| `low_go` (`lower.bend`) | 2,169 (`14,192 B`) | **42 (`280 B`)** | **50.7× (-98.0%)** |
| `p_apply_k` (`parse.bend`) | 1,705 (`11,008 B`) | **< 28 (`< 204 B`)** | **> 54× (-98.1%)** |
| `b5k_chk_work` (`check.bend`) | 1,025 (`6,828 B`) | **< 28 (`< 204 B`)** | **> 33× (-97.0%)** |
| `low_show_go` (`lower.bend`) | 736 (`4,816 B`) | **35 (`224 B`)** | **21.5× (-95.3%)** |
| `b5k_chk_eval_w` (`check.bend`) | 713 (`4,656 B`) | **40 (`292 B`)** | **15.9× (-93.7%)** |
| `low_intr_specs` (`lower.bend`, non-recursive init) | 466 (`3,256 B`) | **123 (`968 B`)** | **3.4× (-70.3%)** |

Every recursive function in the entire 3,036-function compiler now has a Wasm local frame of **`<= 292 B`**!

---

## Patch & Artifacts

- **Unified diff (ready for `git apply`):** [`v8_stack_floor.patch`](v8_stack_floor.patch) (`git apply --check` verified clean against current `selfhost/bend5_wasm/{check.bend,wasm.bend}`).
  - `selfhost/bend5_wasm/wasm.bend`:
    - Liveness-interval local-slot packer (`wasm_pack_vlocs` / `wasm_apply_vlocs`) with back-edge loop extension, multi-def / use-before-def pinning, `IKeep{v, v}` in-place RC exclusion, and 100% self-tail-recursive slot pool search (`wl_pool_find_go`).
    - `wasm_rpo_succs`: swap `TBr` successor order (`Con{els, Con{thn, Nil{}}}`) to eliminate nested-onion intervals.
    - Tail-recursive `wasm_rpo_sw_succs` (`wasm_rpo_sw_succs_rev` + `wasm_rev_u32_app`) and `wasm_emit_sf_blks` (`wasm_emit_sf_blks_go`).
  - `selfhost/bend5_wasm/check.bend`:
    - Tail-recursive `chk_map2` (`chk_map2_go` + `b5k_list_rev`).
- **Profiler & binary-search harness:** [`profile_stack.py`](profile_stack.py)
  - Supports `--mode analyze|search|trace|all`, `--wasm PATH`, `--sources PATH`, `--stack-kb KB`, `--target selfhost|presets|<name>`.
