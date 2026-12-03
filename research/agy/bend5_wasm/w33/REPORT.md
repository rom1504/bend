# Wave 33: `selfhost/bend5_wasm` — 730/730 (100%) Conformance, `i32x4` SIMD128, Speed Push & Raytrace Playground

## Summary of Changes

1. **730/730 (100.0%) Upstream `tests/**` Conformance (`-O0` and `-O2`, 0 divergences)**
   - Ported the final 9 upstream frontend/lowering fixes into standalone `selfhost/bend5_wasm/lower.bend` (zero shared imports with `selfhost/bend5k/`):
     - `EAnn` peeling in `low_type_head_sym` and `low_unfold_go` (`EApp{EAnn{f, _}, args}`), plus `ECtr` equality and `128n` fuel in `low_eq_go` / `low_show_seen_get` (fixes 5 ADT Show descriptor tests).
     - `EAnn{EDo{+ss}, typ}` monad header dispatch via `low_ann_env` / `low_ann_expr` (fixes `do_notation_nested`, `do_notation_qualified`).
     - Tail-recursive worklist-based open-`Array` element-type rejection (`low_defs_has_open_arr` / `low_oa_loop`) wired into `b5k_lower_with_pre` (fixes `array_open_element`, `array_open_element_family` for both direct and `--base-cache` compiles).
2. **Wasm `i32x4` SIMD128 + Codegen Speed Push**
   - Generalized the contiguous stride-8 array SIMD128 pass (`V4ArrInfo` / `v4a_*`) in `selfhost/bend5_wasm/wasm.bend` to vectorize:
     - `Array<F32>` map loops (`f32x4`, existing)
     - `Array<U32>` map loops (`i32x4`: `add`, `sub`, `mul`, `and`, `or`, `xor`, constant `shl`/`shr_u < 32`, `neg`, `not`)
     - `Array<U32>` associative reduction loops (`V4ArrRed`: `add`, `mul`, `and`, `or`, `xor` via `i8x16.shuffle` swap64 + `i32x4.*` + `i32x4.extract_lane 0..1`)
     - Propagated `aorg` through `IKeep` in `wa_scan_op` so read-only `+a: Array<T>` loops get hoisted addressing and `i32x4` reduction vectorization.
   - Added constant-aware `IBin` and `ICmp` codegen (`wasm_cmap_*`): eliminates runtime `>= 32` shift guards for constant shifts `< 32` (`queens`, `editdist`, `tree-bitonic`), eliminates div/mod-by-zero guards for constant non-zero divisors, and emits `i32.eqz`/`i64.eqz` for zero comparisons.
   - Extended branchless `select` (`WasmSelArm`) to `IConst` arms (eliminating `b2u` branch mispredictions in `editdist`).
   - Added global 9 (`$heap_lim`) to avoid `memory.size` on every `rt_alloc`, single-`i64.store` header init + single `$fl` read + inline bump-pointer fast path for small functions (`n_blks <= 24`), and removed redundant `rc = 0` store in `wasm_emit_take_fast`.
   - Kept `TBr` RPO order `Con{thn, Con{els, Nil{}}}` intact for all small functions (`n_blks <= 16`, preserving `nbody` `f32x4` SIMD128 and `i32x4` SIMD128) while flipping large pattern-match walkers (`n_blks > 16`) to `Con{els, Con{thn, Nil{}}}` and making `b5k_chk_defs_go` / `chk_first_err` directly tail-recursive in `check.bend` so **64 KB V8 stack self-hosting** passes reliably (`81.00 MiB` peak).
3. **Browser Playground Upgrade (`playground.html`, `build_playground.py`, `playground_standalone.html`)**
   - Added `BEND_CANVAS_RGB` 18-bit true-color canvas protocol and the live **`Raytrace Canvas` (`240x160`)** preset (3 Phong-shaded spheres, hard shadows, checkerboard floor, twilight sky; runs inside the inline Blob Web Worker in ~42–66 ms).
   - Rebuilt `playground_standalone.html`: **`938,040 B` (`916.1 KiB` / `0.89 MiB`, `< 0.92 MiB` target)**.

## Verification Gates

| Gate | Result | Details |
|---|---|---|
| **1. Check-only & Hygiene** | **PASS** | `ALL PROOFS CHECK`, `0 @unsafe`, `0` code lines `> 120` chars, `0` shared `bend5k` imports |
| **2. 3-Stage Self-Host (`--stack-size=64`)** | **PASS** | `s1 == s2 == s3` bit-identical (`1ee11cb3b76fbd159cc837df8e6e96d4476de1d842159dcf33ae7dd636d22304`, `2,521,785 B`); Node V8 `64 KB` stack: `s1->s2` `6.07s`, `s2->s3` `5.83s`, `81.00 MiB` peak |
| **3. Upstream `tests/**` Conformance (730)** | **PASS** | **`730/730` (`100.0%`)** at `-O0` and `-O2` (2 contended-CPU `-O2` timeouts re-verified PASS in 11ms), `0` divergences, `728/728` emitted `.wasm` `WebAssembly.validate` PASS + `2/2` expected compile rejections |
| **4. 5-Bench Suite (CPU 3)** | **PASS** | Geomean **`0.712x` vs native `bend5k_o2`** (`< 0.90x`), **`1.239x` vs `gcc-10 -O2`**, **`1.309x` vs `gcc-10 -O3 -march=native`**; `5/5` exact checksums |
| **5. Standalone Playground** | **PASS** | `0.89 MiB` (`938,040 B`); `7/7` presets Cold==Warm PASS (incl. `Mandelbrot Canvas` `320x200` & `Raytrace Canvas` `240x160`), Base Cache `33.8 KiB`, in-playground Self-Host PASS in both Bun (`5.73s`) & Node V8 (`4.85s`) |

## 5-Benchmark Table (CPU 3)

| Benchmark | Checksum | Wasm (`-O2`) | Native (`bend5k_o2`) | Wasm / Native | `gcc-10 -O2` | Wasm / `gcc -O2` | `gcc-10 -O3 -march=native` | Wasm / `gcc -O3` |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| `nbody` | `3516450380` | 3,430.6 ms | 3,595.4 ms | **0.954x** | 11,197.9 ms | **0.306x** | 11,310.2 ms | **0.303x** |
| `mandelbrot` | `3101455856` | 3,004.3 ms | 11,467.5 ms | **0.262x** | 3,497.2 ms | **0.859x** | 2,771.6 ms | 1.084x |
| `queens` | `2063750025` | 21,262.8 ms | 23,519.3 ms | **0.904x** | 6,903.6 ms | 3.080x | 6,083.0 ms | 3.495x |
| `editdist` | `2229810577` | 9,875.4 ms | 14,833.6 ms | **0.666x** | 6,913.0 ms | 1.429x | 7,102.1 ms | 1.390x |
| `tree-bitonic` | `3787129428` | 50,321.1 ms | 41,512.3 ms | 1.212x | 19,947.8 ms | 2.523x | 20,857.1 ms | 2.413x |
| **Geomean (5)** | **5 / 5 exact** | — | — | **0.712x** | — | **1.239x** | — | **1.309x** |
