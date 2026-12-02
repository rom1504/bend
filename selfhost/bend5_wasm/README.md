# `selfhost/bend5_wasm` — Standalone Pure-Bend WebAssembly Compiler

`bend5_wasm` is a standalone, pure-Bend compiler (`0 @unsafe`, zero shared code with `selfhost/bend5k/`) that compiles Bend programs directly into spec-valid **WebAssembly + SIMD128 (`.wasm`)** binaries, self-hosts inside WebAssembly (`s1.wasm == s2.wasm == s3.wasm` bit-identical), and runs both under Bun and 100% in-browser via `playground.html`.

## Architecture

| Module | Role |
|---|---|
| `core.bend` | Core ADTs (`Tok`, `Expr`, `IrProg`, `IrFn`, `IrOp`, `IrTerm`), `RaVec`, `SymTab`, `ByteBuf` |
| `lex.bend` | Indentation-aware Bend lexer |
| `parse.bend` | Recursive-descent parser -> `Book` |
| `check.bend` | 1-pass scope, arity, affine, termination, and head-type checker |
| `lower.bend` | Direct-first ANF/CFG lowerer (`Book -> IrProg`) with defunctionalized closures (`__b5k_apply`) and `show_desc` metadata |
| `opt.bend` | Target-independent IR optimizer (`-O2`) |
| `wasm.bend` | Pure-Bend WebAssembly + SIMD128 (`v128`/`f32x4`) binary backend (`IrProg -> ByteBuf`, 2,684 LOC, `0 @unsafe`, `0` lines `> 120` chars) |
| `main.bend` | Standalone CLI driver (`-O0`, `-O2`, `--check-only`, `--manifest`, `--base-cache <path>`, `-o <out.wasm>`) |
| `run_wasm.mjs` | Bun/Node host runner: validates with `WebAssembly.validate`, instantiates `env` IO/File imports, runs `exports.main()`, prints stdout and optional `--time` (`elapsed_ms`, `peak_mib`) |
| `playground.html` | Zero-dependency browser playground: non-blocking inline-Blob **Web Worker** compiler (with graceful main-thread fallback & live elapsed timer), live HTML5 `<canvas>` renderer (`BEND_CANVAS` & PPM `P3` + `Mandelbrot Canvas` `320x200` color preset), `--base-cache` toggle & Cold/Warm badge, and 1-click in-browser Self-Host Compiler (`s1 == s2`, plus Stage 3 promotion) |
| `build_playground.py` | Reproducible bundler & verifier: gzip-compresses (`-9`) and embeds `bend5_wasm.wasm` + `bend5_wasm.manifest` + all 8 `*.bend` compiler sources into `playground_standalone.html` (`--verify` tests decompression, Base-cached 6 presets Cold/Warm including `Mandelbrot Canvas`, and bit-identical in-playground Self-Host in both default-stack Bun and Node V8) |
| `playground_standalone.html` | 100% self-contained single-file HTML playground (`896.1 KiB` / `0.88 MiB`): opens directly on `file://` in Chrome/Firefox/Safari with zero server, zero CORS, non-blocking Web Worker compiler, live HTML5 `<canvas>` graphics, fast `<0.5s` Base-cached warm compiles, and live in-browser Self-Host Compiler (`s1 == s2`) |
| `test_wasm.py` | End-to-end Milestone 1, 2 & 3 verification, self-hosting (`--selfhost`), full-size benchmarks (`--full-bench`), and playground virtual-FS (`--playground`) harness |

### Wasm Codegen, SIMD128 & Runtime Design (Milestones 2, 3 & 4)

- **64-bit Tagged Value Representation (`i64`):** Preserves `bend5k`'s exact 64-bit tagged words (`0x00` scalar `U32`/`F32`/`Char`/`Bool`/`Nat`, `0x01` inline 0-ary constructors, `0x02` heap constructors, `0x04` IO closures, `0x06` `Array`), so `lower.bend` and `opt.bend` run unmodified.
- **Linear Memory, RC & 8 Size-Class Free-List Reclamation:** Dynamic initial pages sized to fit the static string image (`4096..`), a 128 KiB iterative RC sink stack (`16,384 x i64`, O(1) stack on linked lists/strings), and a 64-bit word heap with 8 size-class free lists (`$fl0..$fl7` for `1, 2, 4, 8, 16, 64, 256, 512`-word objects — cutting `editdist` peak linear memory from `389 MiB` to `1.00 MiB`). Hot `ICtor` and `ITake` (`1..4` fields) inline the `$fl0..$fl2` fast path directly without a runtime function call.
- **Direct Structured Control Flow (RPO Stackifier), Branchless `select` & Tail Calls:** Reorders each `IrFn`'s CFG into Reverse Postorder (RPO) and lowers acyclic DAGs and single-header loops directly to nested Wasm `loop`/`block`/`br_if` instructions, converts 1-op `ICopy` if/else diamonds (such as `umin`/`umax`/`Bool.pick`) into branchless Wasm `select` (`0x1b`, compiling to x86 `cmov`), skips invariant self-tail-call parameter copies, and emits Wasm `return_call` (`0x12`) for zero-stack-growth sibling tail calls.
- **Unboxed `i32`/`f32` Wasm Locals & Hoisted Array Addressing:** Infers unboxed `i32` (`U32`/`Bool`, including `ROTL` `bop=16` scalar markers and RPO `ICopy` kind propagation) and `f32` (`F32`) Wasm locals, eliminates zero-shift `rotl(x, 0)` markers, emits stack-direct `f32.load`/`i32.load` for scalar array reads without RC checks, and hoists loop-invariant `Array` `(base_byte, len_mask)` pairs into `i32` locals at function entry.
- **Wasm SIMD128 (`0xFD` `v128` / `f32x4`) Auto-Vectorization (Milestone 3):**
  - **4-Wide SPMD `f32x4` Loop Vectorizer:** Automatically detects pure `F32` self-tail-call counting loops (e.g. `nbody`'s `loop3`), emits a 4-lane `v128` SIMD128 helper (`v128.load`, `v128.store`, `f32x4.splat`, `f32x4.add`, `f32x4.sub`, `f32x4.mul`, `f32x4.div`, `f32x4.sqrt`, `f32x4.neg`, `f32x4.abs`), and batches 4 lanes per call in counting-loop callers (`chunk`) with 100% bit-exact IEEE-754 results.
  - **Contiguous Stride-8 `Array<F32>` SIMD128 Vectorizer:** Automatically vectorizes elementwise `Array<F32>` map loops using two `v128.load`s + `i8x16.shuffle` (`[0..3, 8..11, 16..19, 24..27]`) to pack 4 stride-8 tagged words into `f32x4`, executes `f32x4.*` ops, and unpacks back via `i8x16.shuffle` + two `v128.store`s with safe remainder/wraparound scalar fallback.
- **Host File & IO Imports:** Full IO trampoline supporting `IO.print`, `IO.print_err`, `IO.args`, `IO.now`, `IO.exit`, `File.open`, `File.read`, `File.size`, `File.write`, `File.write_bytes`, and `File.close` so `bend5_wasm.wasm` runs standalone inside Bun or in-browser via virtual FS.

## Build, Run & Browser Playground

```bash
# 1. Compile bend5_wasm to a native binary using bend5k_o2
/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2 -O2 \
  --manifest selfhost/bend5_wasm/bend5_wasm.manifest /tmp/bend5_wasm.o
/usr/bin/x86_64-linux-gnu-gcc-10 -no-pie /tmp/bend5_wasm.o \
  /home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o -pthread -lm -o /tmp/bend5_wasm

# 2. Compile a Bend program to WebAssembly (.wasm)
/tmp/bend5_wasm -O2 program.bend -o /tmp/program.wasm

# 3. Validate and run in Bun
/home/ai/bend2_agy/selfhost/.assets/bin/bun run selfhost/bend5_wasm/run_wasm.mjs --time /tmp/program.wasm

# 4. Self-host bend5_wasm inside WebAssembly (s1.wasm -> s2.wasm == s3.wasm)
/tmp/bend5_wasm -O2 --manifest selfhost/bend5_wasm/bend5_wasm.manifest -o /tmp/s1.wasm
BUN_JSC_maxPerThreadStackUsage=16777216 /home/ai/bend2_agy/selfhost/.assets/bin/bun run \
  selfhost/bend5_wasm/run_wasm.mjs --time /tmp/s1.wasm -- \
  -O2 --manifest selfhost/bend5_wasm/bend5_wasm.manifest -o /tmp/s2.wasm
BUN_JSC_maxPerThreadStackUsage=16777216 /home/ai/bend2_agy/selfhost/.assets/bin/bun run \
  selfhost/bend5_wasm/run_wasm.mjs --time /tmp/s2.wasm -- \
  -O2 --manifest selfhost/bend5_wasm/bend5_wasm.manifest -o /tmp/s3.wasm
sha256sum /tmp/s1.wasm /tmp/s2.wasm /tmp/s3.wasm

# 5. Build & verify the 100% self-contained single-file HTML playground (opens directly on file://)
python3 selfhost/bend5_wasm/build_playground.py --verify
# Or serve the unbundled playground.html + bend5_wasm.wasm via HTTP:
cp /tmp/s1.wasm selfhost/bend5_wasm/bend5_wasm.wasm
python3 -m http.server 8080 --directory selfhost/bend5_wasm
# Open http://localhost:8080/playground.html (or open playground_standalone.html directly via file://)

# 6. Run the full Milestone 1 + 2 + 3 verification, self-hosting, benchmark & playground suite
python3 selfhost/bend5_wasm/test_wasm.py --opt O2 --full-bench --selfhost --playground
```

## Milestone 5 Verification Results

Every `.wasm` binary is validated with `WebAssembly.validate(bytes)` and verified **bit-identical** against native `bend5k_o2` x86-64 output (pinned to CPU 3):

| Suite | Mode | Pass Rate | Notes |
|---|---|---|---|
| Upstream `bend2 --check-only` on assembled `bend5_wasm` | — | **ALL PROOFS CHECK** | `0 @unsafe`, `0` lines `> 120` chars in `wasm.bend` (2,684 LOC) & `check.bend` |
| **Full Upstream `tests/**` Conformance Audit (730 runnable)** | `-O0` / `-O2` | **721 / 730 (98.77%)** | **0 `-O0`/`-O2` divergences** (44/44 fixed!), `730/730` `WebAssembly.validate` PASS, beats native `bend5k_o2` (`720/730` `-O0`, `716/730` `-O2`); + `2/5` bonus x86-fixed-ABI PASS |
| Milestone 1 Unit Tests (`u32`, `f32`, `nat`, `adt`, `closures`, `array_u32`, `array_f32`, `string_io`) | `-O2` | **8 / 8 (100%)** | Bit-identical vs `bend5k_o2` native |
| Milestone 1 Real Benchmarks (`queens_small`, `nbody_small`, `editdist_small`, `nbody_full`) | `-O2` | **4 / 4 (100%)** | Exact checksums verified vs native |
| Phase182 Qualification Catalog (all 64 cases: 61 exec + 3 reject) | `-O2` | **64 / 64 (100%)** | `mandelbrot`, `editdist`, `raytrace`, `tree-bitonic`, `lexer`, `symreg`, `coverage-*` |
| Full-Size 5-Benchmark Suite (`queens`, `nbody`, `editdist`, `mandelbrot`, `tree-bitonic`) | `-O2` | **5 / 5 (100%)** | **0.958x geomean vs native `bend5k_o2` (BEATS NATIVE!)** |
| **Ultra-Tight V8 Stack Self-Hosting (`s1 == s2 == s3`)** | `-O0` / `-O2` | **PASS (Bit-Identical)** | **64 KB exact Node V8 stack floor** (down from 508 KB = **7.9x reduction**!) via liveness-interval local-slot packing + tail-recursive walkers; `-34%` faster V8 self-compile (`4.75s`) |
| **Milestone 5 Standalone Playground (`build_playground.py --verify`)** | `-O2` | **6 / 6 + Self-Host PASS** | `896.1 KiB` (`0.88 MiB`, `-14%` smaller); both Bun (`5.36s`) & Node V8 (`4.75s`) |

### Milestone 5 Full-Size 5-Benchmark Suite vs Native `bend5k_o2` vs `gcc -O2` (CPU 3)

| Benchmark | Checksum | **M5 Wasm** | Native (`bend5k_o2`) | **M5 / `bend5k_o2`** | `gcc -O2` | **M5 / `gcc -O2`** |
|---|---|---:|---:|---:|---:|---:|
| `nbody` | `3516450380` | **2,979.91 ms** | 3,636.95 ms | **0.82x (faster!)** | 10,525.61 ms | **0.28x (3.53x faster!)** |
| `mandelbrot` | `3101455856` | **2,920.01 ms** | 3,419.73 ms | **0.85x (faster!)** | 3,487.89 ms | **0.84x (faster!)** |
| `queens` | `2063750025` | **20,345.21 ms** | 23,289.01 ms | **0.87x (faster!)** | 6,562.58 ms | 3.10x |
| `editdist` | `2229810577` | **8,701.85 ms** | 7,690.11 ms | **1.13x** | 5,381.65 ms | 1.62x |
| `tree-bitonic` | `3787129428` | **43,656.89 ms** | 37,523.22 ms | **1.16x** | 20,917.22 ms | 2.09x |
| **Geomean (5 full)** | **5 / 5 exact** | — | — | **0.958x (BEATS NATIVE!)** | — | **1.20x** |
