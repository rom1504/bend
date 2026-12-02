# `selfhost/bend5k` — Pure-Bend Self-Hosting x86-64 Compiler

`selfhost/bend5k` is a self-hosting native x86-64 ELF compiler for Bend written entirely in safe Bend:

- **10 pure-Bend modules** (`bend5k.manifest`), **`0` `@unsafe` definitions**, **`2,305` defs / `278` types** (`1.28 MB` total, under the `1.32 MB` cap, `0` code lines `> 120` chars).
- **`ALL PROOFS CHECK`** under upstream `bend2` with a **`0`-line diff in `bend2/`**.
- **3-stage bit-identical native self-hosting** via `--manifest` (`s1` -> `s2` -> `s3`, exact `s2.o == s3.o` SHA-256 match, no external assembler or Python bundler required for self-compilation).
- **Standalone sibling WebAssembly compiler:** [`selfhost/bend5_wasm/`](../bend5_wasm/README.md) (Wasm + SIMD128 `f32x4`, bit-identical 3-stage Wasm self-hosting, `1.00 MiB` single-file browser [`playground_standalone.html`](../bend5_wasm/playground_standalone.html)).

---

## Architecture

Compilation runs as a pure functional pipeline across 10 modules in canonical manifest order (`selfhost/bend5k/bend5k.manifest`):

| Module | Role | Defs | Types | LOC | Bytes |
| :--- | :--- | ---: | ---: | ---: | ---: |
| [`core.bend`](core.bend) | Shared op/cmp codes, 4-way U32 bit-trie (`RaVec`), DJB2 string interner (`SymTab`), `ByteBuf`, IR types | 50 | 27 | 306 | 12,723 |
| [`lex.bend`](lex.bend) | Single-pass indentation-aware lexer | 47 | 6 | 393 | 19,539 |
| [`parse.bend`](parse.bend) | Continuation-stack layout-aware parser (`Tok` -> `Book`) | 104 | 8 | 1,156 | 59,121 |
| [`check.bend`](check.bend) | Fast 1-pass checker (scope, arity, affine linearity, head-types) | 359 | 27 | 3,229 | 166,911 |
| [`lower.bend`](lower.bend) | Embedded base/runtime prelude + direct-first ANF/CFG lowerer (`Book` -> `IrProg`), inline `F32.abs`, typed scalar `Array` RC elision | 261 | 33 | 2,586 | 183,033 |
| [`opt.bend`](opt.bend) | SSA/CFG optimizer (inlining, 16-field worker/wrapper & MSROA, loop early-exit, TRMC, interprocedural LICM, KnownBits, multi-arm FBIP, DCE, CSE) | 460 | 69 | 3,956 | 224,758 |
| [`regalloc.bend`](regalloc.bend) | Loop-depth weighted linear-scan register allocator + copy/tail coalescing + dead spill-reload elision | 165 | 19 | 1,423 | 89,161 |
| [`x64.bend`](x64.bend) | x86-64 instruction selection (SIB4/SIB8, 3-addr LEA, hoisted array ops, affine bounds elision, generalized AVX1 GEMM & 2D stencil vectorization, PIC jump tables, cmov) | 625 | 66 | 6,343 | 408,416 |
| [`elf.bend`](elf.bend) | Direct x86-64 machine-code encoder, machine peephole coalescer & ELF64 relocatable object (`.o`) emitter | 153 | 19 | 1,402 | 90,897 |
| [`main.bend`](main.bend) | CLI driver (`-O0`, `-O2`, `--par`, `--check-only`, `--manifest`), file I/O, manifest loader | 81 | 4 | 482 | 27,674 |
| **Total** | **10 modules (`0` `@unsafe`)** | **2,305** | **278** | **21,276** | **1,282,233** |

Additional opt-in runtime components in `selfhost/bend5k/`:
- **Pure-Bend-emitted x86-64 runtime:** [`rt_x64.bend`](rt_x64.bend) (`0 @unsafe`, `ALL PROOFS CHECK`) + [`rt_os_shim.c`](rt_os_shim.c) (`195` LOC C11 OS shim — `96.1%` C LOC reduction vs `runtime.c`, `3.93x` smaller `.o`, passes `64/64` O0+O2, 3-stage self-hosting, and `1.007x` speed parity vs `runtime-agy.o`).
- **Multi-core `pthreads` work-stealing runtime:** [`runtime_par.c`](runtime_par.c) (`388` LOC, `-Wall -Wextra -Werror` clean) + `--par` CLI flag (`test_par.py`).

---

## Verified Proven-30 Metrics

### Self-Host Compile Time & Peak RSS (`selfhost/bend5k/bend5k.manifest`)

| Mode | Compile Time | Peak RSS | Notes |
| :--- | ---: | ---: | :--- |
| `--check-only` | **2.93 s** | **52.1 MiB** | 1-pass check of all 10 modules |
| `-O2` | **9.34 s** | **215.4 MiB** | Full optimizing native `.o` (`s2.o == s3.o`) |
| Upstream `bend2 --check-only` | **44.9 s** | — | `ALL PROOFS CHECK` on full assembled compiler |

### Soundness & Conformance Gates

- **Upstream `bend2` typecheck:** `ALL PROOFS CHECK` (`0` `@unsafe`, `0`-line diff in `bend2/`)
- **Upstream `tests/**` `--check-only` & exec:** **`1,213 / 1,213` (`100.0%`)** positive non-foreign + **`548 / 548` (`100.0%`, `0` FA)** negative check-only + **`100%`** closed-main runnable `tests/**` at `-O0` & `-O2`
- **4-way differential C fuzzer (`c2bend_miner_w27`):** **`520 / 520` (`100.0%`)** bit-identical (`gcc -O2 == gcc -O3-nat == bend5k -O0 == bend5k -O2`)
- **Conformance suite:** **`200 / 200`** PASS (`0` invalid `.o`, `6.51 ms` median check)
- **Oracle Audit Group A:** **`185 / 185`** PASS (`22/22` metamorphic)
- **Soundness regression suite (`reg_w22_sound`):** **`32 / 32`** PASS
- **Qualification suite (`run_qual_b5k`):** **`64 / 64`** at `-O0` + **`64 / 64`** at `-O2`
- **Optimizer law & codegen-matrix gate (`law_gate`):** **`22 / 22`** strict PASS + **`13 / 13`** `[GEN-MATRIX]` GREEN

### Runtime Performance (vs GCC on x86-64)

- **7-family runtime benchmark suite:** **`0.91x`** of C `-O2` (geometric mean; faster than GCC `-O2`)
- **20 strictly sealed external C programs (`external_c_oracle_w24`):** **`2.17x`** of C `-O2` (**`p50 = 1.96x`**) / **`2.57x`** of C `-O3 -march=native` (**`p50 = 2.49x`**) — down from `2.86x` (P23) -> `2.59x` (P24) -> `2.41x` (P26) -> `2.20x` (P28) -> `2.17x` (P30) (`s2_polybench_gemm` `1.15x` O2 / `3.66x` O3, `s2_polybench_bicg` `1.00x` O2/O3, `s4_clbg_binary_trees` `1.07x` O2)
- **20 disjoint external C training programs (`external_c_train_w25`):** **`1.55x`** of C `-O2` (**`p50 = 1.58x`**) / **`1.90x`** of C `-O3 -march=native` (**`p50 = 1.67x`**) (`2mm` `0.41x` O2, `trmm` `0.65x` O2 & O3, `mvt` `0.76x` O2, `md5` `0.97x` O2, `arcfour` `0.99x` O2)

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
