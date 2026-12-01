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
| `wasm.bend` | Pure-Bend WebAssembly 1.0 MVP binary backend (`IrProg -> ByteBuf`, 730 LOC, `0 @unsafe`, `0` lines `> 120` chars) |
| `main.bend` | Standalone CLI driver (`-O0`, `-O2`, `--check-only`, `--manifest`, `-o <out.wasm>`) |
| `run_wasm.mjs` | Bun host runner: validates with `WebAssembly.validate`, instantiates `env` imports, runs `exports.main()`, prints stdout and optional `--time` |
| `test_wasm.py` | End-to-end Milestone 1 verification & benchmark harness (bit-identical against `bend5k_o2` native x86) |

### Wasm Codegen & Runtime Design

- **64-bit Tagged Value Representation (`i64`):** Preserves `bend5k`'s exact 64-bit tagged words (`0x00` scalar `U32`/`F32`/`Char`/`Bool`/`Nat`, `0x01` inline 0-ary constructors, `0x02` heap constructors, `0x04` IO closures, `0x06` `Array`), so `lower.bend` and `opt.bend` run unmodified.
- **Linear Memory & Bump Allocator:** Initial `16` pages (1 MiB, growable via `memory.grow`). Static string image (`statics`), `show_desc`, and `show_names` are emitted in a single active data segment starting at byte `4096` (word `512`). Global `$heap_ptr` starts at `max(65536, align64(data_end)) / 8` and is served by internal `$rt_alloc` (also exported as `rt_alloc` for host `f32_show` / `io_args`).
- **Structured Control Flow:** Every `IrFn`'s arbitrary CFG is lowered to a Wasm MVP block-dispatcher loop (`loop $disp (block $bN ... (block $b0 (br_table ...)))`) with `select` for `TBr`, inline comparisons for `TSwitch`, and **zero-stack-growth self tail-call optimization** via parallel operand-stack parameter reassignment (`TTailCall` to self).
- **Direct Wasm MVP Binary Encoder:** Emits `\0asm\x01\0\0\0` plus Type (1), Import (2), Function (3), Table (4), Memory (5), Global (6), Export (7), Element (9), Code (10), and Data (11) sections using exact unsigned/signed LEB128 encoding.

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

# 4. Run the full Milestone 1 test, benchmark, and Phase182 qualification suite
python3 selfhost/bend5_wasm/test_wasm.py --opt O2
```

## Milestone 1 Verification Results

Every `.wasm` binary is validated with `WebAssembly.validate(bytes)` and verified **bit-identical** against native `bend5k_o2` x86-64 output (pinned to CPU 0):

| Suite | Mode | Pass Rate | Notes |
|---|---|---|---|
| Milestone 1 Unit Tests (`u32`, `f32`, `nat`, `adt`, `closures`, `array_u32`, `array_f32`, `string_io`) | `-O0` & `-O2` | **8 / 8 (100%)** | Bit-identical vs `bend5k_o2` native |
| Real Benchmarks (`queens_small`, `nbody_small`, `editdist_small`, `nbody_full`) | `-O2` | **4 / 4 (100%)** | Exact checksums verified vs native |
| Phase182 Qualification Catalog (all 64 cases: 61 exec + 3 reject) | `-O0` & `-O2` | **64 / 64 (100%)** | `mandelbrot`, `editdist`, `raytrace`, `tree-bitonic`, `lexer`, `symreg`, `coverage-*` |

### Wasm vs Native Timing Comparison (`-O2`, CPU 0)

| Benchmark | Size / Checksum | `.wasm` Size | Wasm (Bun) | Native (`bend5k_o2`) | Ratio |
|---|---|---:|---:|---:|---:|
| `queens_small` | `(10n, 5, 625)` -> `774553824` | 49 KiB | 16.30 ms | 2.76 ms | 5.92x |
| `nbody_small` | `(7n, 300n)` -> `2215450620` | 50 KiB | 50.04 ms | 6.30 ms | 7.95x |
| `editdist_small` | `(2n)` -> `2065873279` | 44 KiB | 49.11 ms | 4.76 ms | 10.32x |
| `nbody_full` | `(17n, 300n)` -> `3516450380` | 50 KiB | 14,316.50 ms | 3,700.23 ms | **3.87x** |
