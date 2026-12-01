# `selfhost/bend5_wasm` — Standalone Pure-Bend WebAssembly Compiler

`bend5_wasm` is a standalone, pure-Bend compiler (`0 @unsafe`, zero shared code with `selfhost/bend5k/`) that compiles Bend programs directly into spec-valid **WebAssembly MVP (`.wasm`)** binaries and runs them under Bun (`WebAssembly.validate` + `WebAssembly.instantiate`).

## Architecture

| Module | Role |
|---|---|
| `core.bend` | Core ADTs (`Tok`, `Expr`, `IrProg`, `IrFn`, `IrOp`, `IrTerm`), `RaVec`, `SymTab`, `ByteBuf` |
| `lex.bend` | Indentation-aware Bend lexer |
| `parse.bend` | Recursive-descent parser -> `Book` |
| `check.bend` | 1-pass scope, arity, affine, termination, and head-type checker |
| `lower.bend` | Direct-first ANF/CFG lowerer (`Book -> IrProg`) with defunctionalized closures (`__b5k_apply`) and `show_desc` metadata |
| `opt.bend` | Target-independent IR optimizer (`-O2`) |
| `wasm.bend` | Pure-Bend WebAssembly binary backend (`IrProg -> ByteBuf`, 1,483 LOC, `0 @unsafe`, `0` lines `> 120` chars) |
| `main.bend` | Standalone CLI driver (`-O0`, `-O2`, `--check-only`, `--manifest`, `-o <out.wasm>`) |
| `run_wasm.mjs` | Bun host runner: validates with `WebAssembly.validate`, instantiates `env` IO/File imports, runs `exports.main()`, prints stdout and optional `--time` (`elapsed_ms`, `peak_mib`) |
| `test_wasm.py` | End-to-end Milestone 1 & Milestone 2 verification, self-hosting (`--selfhost`), and benchmark (`--full-bench`) harness |

### Wasm Codegen & Runtime Design (Milestone 2)

- **64-bit Tagged Value Representation (`i64`):** Preserves `bend5k`'s exact 64-bit tagged words (`0x00` scalar `U32`/`F32`/`Char`/`Bool`/`Nat`, `0x01` inline 0-ary constructors, `0x02` heap constructors, `0x04` IO closures, `0x06` `Array`), so `lower.bend` and `opt.bend` run unmodified.
- **Linear Memory, RC & Size-Class Free-List Reclamation:** Dynamic initial pages sized to fit the static string image (`4096..`), a 128 KiB iterative RC sink stack (`16,384 x i64`, O(1) stack on linked lists/strings), and a 64-bit word heap with 5 size-class free lists (`$fl0..$fl4` for `1, 2, 4, 8, 16`-word objects). Hot `ICtor` and `ITake` (`1..4` fields) inline the `$fl0..$fl2` fast path directly without a runtime function call.
- **Direct Structured Control Flow (RPO Stackifier) & Tail Calls:** Reorders each `IrFn`'s CFG into Reverse Postorder (RPO) and lowers acyclic DAGs and single-header loops directly to nested Wasm `loop`/`block`/`br_if` instructions (eliminating `br_table` and `$pc` on hot loops), with automatic fallback to the `br_table` dispatcher for irreducible/multi-header CFGs. Mutual tail calls emit Wasm `return_call` (`0x12`) for zero-stack-growth sibling tail calls.
- **Unboxed `i32`/`f32` Wasm Locals & Hoisted Array Addressing:** Infers unboxed `i32` (`U32`/`Bool`) and `f32` (`F32`) Wasm locals (including unboxed parameter shadow locals across self-tail-call loops), emits direct `f32.load`/`i32.load` for scalar array reads, and hoists loop-invariant `Array` `(base_byte, len_mask)` pairs into `i32` locals at function entry.
- **Host File & IO Imports:** Full IO trampoline supporting `IO.print`, `IO.print_err`, `IO.args`, `IO.now`, `IO.exit`, `File.open`, `File.read`, `File.size`, `File.write`, `File.write_bytes`, and `File.close` so `bend5_wasm.wasm` runs standalone inside Bun.

## Build & Run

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

# 5. Run the full Milestone 1 + Milestone 2 test, self-hosting, and benchmark suite
python3 selfhost/bend5_wasm/test_wasm.py --opt O2 --selfhost --full-bench
```

## Milestone 2 Verification Results

Every `.wasm` binary is validated with `WebAssembly.validate(bytes)` and verified **bit-identical** against native `bend5k_o2` x86-64 output (pinned to CPU 0):

| Suite | Mode | Pass Rate | Notes |
|---|---|---|---|
| Milestone 1 Unit Tests (`u32`, `f32`, `nat`, `adt`, `closures`, `array_u32`, `array_f32`, `string_io`) | `-O0` & `-O2` | **8 / 8 (100%)** | Bit-identical vs `bend5k_o2` native |
| Milestone 1 Real Benchmarks (`queens_small`, `nbody_small`, `editdist_small`, `nbody_full`) | `-O2` | **4 / 4 (100%)** | Exact checksums verified vs native |
| Phase182 Qualification Catalog (all 64 cases: 61 exec + 3 reject) | `-O0` & `-O2` | **64 / 64 (100%)** | `mandelbrot`, `editdist`, `raytrace`, `tree-bitonic`, `lexer`, `symreg`, `coverage-*` |
| Full-Size 5-Benchmark Suite (`queens`, `nbody`, `editdist`, `mandelbrot`, `tree-bitonic`) | `-O2` | **5 / 5 (100%)** | Exact checksums vs `bend5k_o2` & `gcc -O2` |
| **True Self-Hosting in Wasm (`s1.wasm -> s2.wasm == s3.wasm`)** | `-O2` | **PASS (Bit-Identical)** | `sha256(s1) == sha256(s2) == sha256(s3)` |

### True Self-Hosting Fixed-Point Proof (`-O2`, CPU 0, Bun)

| Stage | Compiler | Target | Output Size | Elapsed Time | Peak Linear Memory | SHA-256 |
|---|---|---|---:|---:|---:|---|
| `s1.wasm` | Native `bend5_wasm` | `bend5_wasm.manifest` | 2,324 KiB | 3,179.1 ms | — | `38a0f286eafe5bb1bc68bca1e1fbbfd601b97efc963770bb5c86b067f8a17528` |
| `s2.wasm` | `s1.wasm` (Bun Wasm) | `bend5_wasm.manifest` | 2,324 KiB | **6,071.1 ms** | **77.00 MiB** | `38a0f286eafe5bb1bc68bca1e1fbbfd601b97efc963770bb5c86b067f8a17528` |
| `s3.wasm` | `s2.wasm` (Bun Wasm) | `bend5_wasm.manifest` | 2,324 KiB | **6,260.9 ms** | **77.00 MiB** | `38a0f286eafe5bb1bc68bca1e1fbbfd601b97efc963770bb5c86b067f8a17528` |

### Milestone 1 vs Milestone 2 Wasm Speedup (`-O2`, CPU 0)

| Benchmark | M1 Wasm (Bun) | M2 Wasm (Bun) | Speedup | Native (`bend5k_o2`) | M2 / Native |
|---|---:|---:|---:|---:|---:|
| `queens_small` | 16.30 ms | **15.10 ms** | 1.08x | 2.68 ms | 5.63x (startup-bound) |
| `nbody_small` | 50.04 ms | **48.17 ms** | 1.04x | 6.69 ms | 7.20x (startup-bound) |
| `editdist_small` | 49.11 ms | **38.59 ms** | **1.27x** | 4.33 ms | 8.91x (startup-bound) |
| `nbody_full` | 14,316.50 ms | **11,834.41 ms** | **1.21x** | 3,439.20 ms | 3.44x |
| `s1.wasm -> s2.wasm` | 19,098.66 ms (Stage 1) | **6,071.10 ms** | **3.15x** | 3,179.10 ms | **1.91x** |

### Full-Size 5-Benchmark Suite: Milestone 2 Wasm vs Native `bend5k_o2` vs `gcc -O2` (CPU 0)

| Benchmark | Checksum | M2 Wasm (Bun) | Native (`bend5k_o2`) | M2 / `bend5k_o2` | `gcc -O2` | M2 / `gcc -O2` |
|---|---|---:|---:|---:|---:|---:|
| `mandelbrot` | `3101455856` | **2,383.02 ms** | 3,066.70 ms | **0.78x (faster!)** | 3,298.51 ms | **0.72x (faster!)** |
| `queens` | `2063750025` | **22,481.23 ms** | 22,992.84 ms | **0.98x (faster!)** | 6,703.35 ms | 3.35x |
| `tree-bitonic` | `3787129428` | **39,642.29 ms** | 34,273.00 ms | **1.16x** | 19,539.00 ms | 2.03x |
| `editdist` | `2229810577` | **21,583.90 ms** | 9,568.54 ms | **2.26x** | 5,526.51 ms | 3.91x |
| `nbody` | `3516450380` | **11,660.72 ms** | 3,927.35 ms | **2.97x** | 10,592.77 ms | **1.10x** |
| **Geomean (5 full)** | **5 / 5 exact** | — | — | **1.44x** | — | **1.86x** |
