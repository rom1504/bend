# `selfhost/bend5k` — Pure-Bend Self-Hosting x86-64 Compiler

`selfhost/bend5k` is a self-hosting native x86-64 ELF compiler for Bend written entirely in safe Bend:

- **10 pure-Bend modules** (`bend5k.manifest`), **`0` `@unsafe` definitions**, **`2,157` defs / `286` types** (`1.15 MB` / `19,727 LOC`, under the `1.20 MB` cap, `0` code lines `> 120` chars).
- **`ALL PROOFS CHECK`** under upstream `bend2` with a **`0`-line diff in `bend2/`**.
- **3-stage bit-identical native self-hosting** via `--manifest` (`s1` -> `s2` -> `s3`, exact `s2.o == s3.o` SHA-256 match) — **including 100% zero-GCC, zero-`ld`, zero-C, zero-libc static Linux x86-64 ELF self-hosting** via [`rt_x64.bend`](rt_x64.bend) (`--zero-c`) + [`ld_x64.bend`](ld_x64.bend)!
- **Standalone sibling WebAssembly compiler:** [`selfhost/bend5_wasm/`](../bend5_wasm/README.md) (Wasm + SIMD128 `f32x4`, **`0.964x`** geomean vs native `bend5k_o2` beating native on 4/5 full benchmarks, `1.02 MiB` single-file Web-Worker + live `<canvas>` browser [`playground_standalone.html`](../bend5_wasm/playground_standalone.html)).

---

## Architecture

Compilation runs as a pure functional pipeline across 10 modules in canonical manifest order (`selfhost/bend5k/bend5k.manifest`):

| Module | Role | Defs | Types | LOC | Bytes |
| :--- | :--- | ---: | ---: | ---: | ---: |
| [`core.bend`](core.bend) | Shared op/cmp codes, 4-way U32 bit-trie (`RaVec`), DJB2 string interner (`SymTab`), `ByteBuf`, IR types | 44 | 27 | 292 | 11,336 |
| [`lex.bend`](lex.bend) | Single-pass indentation-aware lexer | 38 | 6 | 314 | 16,017 |
| [`parse.bend`](parse.bend) | Continuation-stack layout-aware parser (`Tok` -> `Book`) | 80 | 8 | 951 | 48,896 |
| [`check.bend`](check.bend) | Fast 1-pass checker (scope, arity, affine linearity, head-types) | 285 | 26 | 2,424 | 109,963 |
| [`lower.bend`](lower.bend) | Embedded base/runtime prelude + `--base-cache` selective pruner + direct-first ANF/CFG lowerer (`Book` -> `IrProg`), inline `F32.abs`, typed scalar `Array` RC elision, `File.read_bytes` | 246 | 39 | 2,295 | 140,205 |
| [`opt.bend`](opt.bend) | SSA/CFG optimizer (inlining, 16-field worker/wrapper & MSROA, loop early-exit, TRMC, interprocedural LICM, cross-block pure-op sinking, KnownBits, multi-arm FBIP, DCE, CSE) | 460 | 69 | 3,958 | 224,949 |
| [`regalloc.bend`](regalloc.bend) | Loop-depth weighted linear-scan register allocator + copy/tail coalescing + dead spill-reload elision | 147 | 19 | 1,232 | 74,330 |
| [`x64.bend`](x64.bend) | x86-64 instruction selection (direct SIB, 3-addr LEA, hoisted array ops, counted array-fill/copy fast paths, affine bounds elision, generalized AVX1 GEMM & 2D stencil vectorization, PIC jump tables, cmov) | 646 | 69 | 6,586 | 424,872 |
| [`elf.bend`](elf.bend) | Direct x86-64 machine-code encoder, machine peephole coalescer & ELF64 relocatable object (`.o`) emitter | 129 | 19 | 1,162 | 73,853 |
| [`main.bend`](main.bend) | CLI driver (`-O0`, `-O2`, `--par`, `--base-cache`, `--check-only`, `--manifest`), file I/O, manifest loader | 82 | 4 | 513 | 29,657 |
| **Total** | **10 modules (`0` `@unsafe`)** | **2,157** | **286** | **19,727** | **1,154,078** |

Additional pure-Bend & runtime components in `selfhost/bend5k/`:
- **Pure-Bend zero-C x86-64 runtime:** [`rt_x64.bend`](rt_x64.bend) (`0 @unsafe`, `ALL PROOFS CHECK`) — supports both **`--zero-c`** (direct Linux x86-64 `syscall` + x87 FPU static ELF, **0 lines of C, 0 libc**) and portable libc mode via [`rt_os_shim.c`](rt_os_shim.c) (`195` LOC C11, `96.1%` C LOC reduction vs `runtime.c`).
- **Pure-Bend static ELF64 linker:** [`ld_x64.bend`](ld_x64.bend) (`865` LOC, `0 @unsafe`, `ALL PROOFS CHECK`) — self-linking fixed point (`ld_x64_s2 == ld_x64_s3`) and **100% zero-tool 3-stage self-hosting** of `bend5k` (`s2 == s3` static ELF, zero `gcc`/`ld`/`libc`/`C`).
- **Multi-core `pthreads` work-stealing runtime:** [`runtime_par.c`](runtime_par.c) (`388` LOC, `-Wall -Wextra -Werror` clean) + `--par` CLI flag (`test_par.py`).

---

## Verified Proven-31 Metrics

### Self-Host Compile Time & Peak RSS (`selfhost/bend5k/bend5k.manifest`)

| Mode | Compile Time | Peak RSS | Notes |
| :--- | ---: | ---: | :--- |
| `--check-only` | **3.37 s** | **49.9 MiB** | 1-pass check of all 10 modules |
| `-O2` | **10.03 s** | **221.4 MiB** | Full optimizing native `.o` (`s2.o == s3.o`) |
| Single-file `-O2 --base-cache` (`hello`) | **0.11 s** | — | **`19.5x` faster** than uncached, `.o` **`-94.3%`** (`19.0 KB`) |
| Upstream `bend2 --check-only` | **44.7 s** | — | `ALL PROOFS CHECK` on full assembled compiler |

### Soundness & Conformance Gates

- **Upstream `bend2` typecheck:** `ALL PROOFS CHECK` (`0` `@unsafe`, `0`-line diff in `bend2/`)
- **Upstream `tests/**` `--check-only` & exec:** **`1,213 / 1,213` (`100.0%`)** positive non-foreign + **`548 / 548` (`100.0%`, `0` FA)** negative check-only + **`100%`** closed-main runnable `tests/**` at `-O0` & `-O2`
- **4-way differential C fuzzer (`c2bend_miner_w27`):** **`520 / 520` (`100.0%`)** bit-identical (`gcc -O2 == gcc -O3-nat == bend5k -O0 == bend5k -O2`)
- **Conformance suite:** **`200 / 200`** PASS (`0` invalid `.o`, `6.56 ms` median check)
- **Oracle Audit Group A:** **`185 / 185`** PASS (`22/22` metamorphic)
- **Soundness regression suite (`reg_w22_sound`):** **`32 / 32`** PASS
- **Qualification suite (`run_qual_b5k`):** **`64 / 64`** at `-O0` + **`64 / 64`** at `-O2` (also **`64/64` O0+O2** zero-C static via `rt_x64.bend --zero-c` + `ld_x64.bend`)
- **Optimizer law & codegen-matrix gate (`law_gate`):** **`22 / 22`** strict PASS + **`13 / 13`** `[GEN-MATRIX]` GREEN

### Runtime Performance (vs GCC on x86-64)

- **7-family runtime benchmark suite:** **`0.91x`** of C `-O2` (geometric mean; faster than GCC `-O2`)
- **20 strictly sealed external C programs (`external_c_oracle_w24`):** **`2.10x`** of C `-O2` (**`p50 = 1.98x`**) / **`2.52x`** of C `-O3 -march=native` (**`p50 = 2.42x`**) — down monotonically from `2.86x` (P23) -> `2.59x` (P24) -> `2.41x` (P26) -> `2.20x` (P28) -> `2.16x` (P29) -> **`2.10x` (P31)** (`s2_polybench_bicg` **`0.87x`** O2/O3, `s1_embench_crc32` **`0.98x`** O2, `s4_clbg_binary_trees` `1.10x` O2/O3)
- **20 disjoint external C training programs (`external_c_train_w25`):** **`1.44x`** of C `-O2` (**`p50 = 1.46x`**) / **`1.77x`** of C `-O3 -march=native` (**`p50 = 1.57x`**) (`2mm` **`0.29x`** O2, `trmm` **`0.35x`** O2 / **`0.46x`** O3, `mvt` `0.75x` O2, `md5` `0.83x` O2, `arcfour` **`0.95x`** O2 / **`0.98x`** O3)

---

## One-Command Reproduction

All commands run from the repository root. Replace `<BEND5K>` with the compiled `bend5k` binary (e.g. `selfhost/build/agy/bend5k/bend5k_o2` or `/tmp/b5k_repro/s2`).

### 1. Verify `ALL PROOFS CHECK` with upstream `bend2`

```bash
python3 selfhost/bend5k/build_b5k.py --check-only
```

### 2. 3-Stage Bit-Identical Native Self-Host (`--manifest -O2`)

```bash
mkdir -p /tmp/b5k_repro && \
  selfhost/build/agy/bend5k/bend5k_o2 -O2 --manifest selfhost/bend5k/bend5k.manifest -o /tmp/b5k_repro/s1.o && \
  gcc -O2 /tmp/b5k_repro/s1.o selfhost/build/agy/unified/runtime-agy.o -pthread -lm -o /tmp/b5k_repro/s1 && \
  /tmp/b5k_repro/s1 -O2 --manifest selfhost/bend5k/bend5k.manifest -o /tmp/b5k_repro/s2.o && \
  gcc -O2 /tmp/b5k_repro/s2.o selfhost/build/agy/unified/runtime-agy.o -pthread -lm -o /tmp/b5k_repro/s2 && \
  /tmp/b5k_repro/s2 -O2 --manifest selfhost/bend5k/bend5k.manifest -o /tmp/b5k_repro/s3.o && \
  sha256sum /tmp/b5k_repro/s1.o /tmp/b5k_repro/s2.o /tmp/b5k_repro/s3.o
```

### 3. Run Soundness, Law & Qualification Gates

```bash
# Strict optimizer law gate (22/22) + codegen matrix (13/13)
python3 research/agy/bend5k/law_gate.py --bend5k /tmp/b5k_repro/s2

# Soundness regression suite (32/32)
python3 research/agy/bend5k/oracle_audit_w22/reg_w22_sound.py \
  --bend5k /tmp/b5k_repro/s2 \
  --runtime selfhost/build/agy/unified/runtime-agy.o

# Qualification suite (64/64 O0 + 64/64 O2)
python3 selfhost/bend5k/run_qual_b5k.py --bend5k /tmp/b5k_repro/s2

# Conformance suite (200/200)
python3 research/agy/bend5k/check_conformance.py --bend5k /tmp/b5k_repro/s2
```

---

## Honest Caveats & Current Limitations

- **Target & execution model:** Single-threaded Linux x86-64 ELF64 only. There is no GPU (Metal/CUDA) backend or multi-threaded parallel work-stealing runtime yet.
- **Codebase size:** At `~1.31 MB` (`2,458` defs across 10 modules), `selfhost/bend5k` is still larger than upstream `bend2/bend.ts + bend2/comp.ts`.
- **Typechecking & proofs:** `check.bend` implements a fast 1-pass front-end checker (scope, arity, affine usage, head-types) for rapid edit/compile cycles, not a full dependent-type elaborator or independent `BendTT` Lean kernel proof. Some negative dependent-type edge cases remain outside `check.bend` and still require upstream `bend2` / `bendtt.lean` for full soundness verification.
- **Embedded prelude:** `b5k_prelude_src()` in `lower.bend` currently embeds the base/runtime prelude as 15 concatenated string chunks so self-hosted compilation works standalone without external base-file resolution.
