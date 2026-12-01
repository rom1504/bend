# `selfhost/bend5k` — Pure-Bend Self-Hosting x86-64 Compiler

`selfhost/bend5k` is a self-hosting native x86-64 ELF compiler for Bend written entirely in safe Bend:

- **10 pure-Bend modules** (`bend5k.manifest`), **`0` `@unsafe` definitions**, **`2,347` defs / `267` types** (`1.25 MB` total, under the `1.40 MB` cap).
- **`ALL PROOFS CHECK`** under upstream `bend2` with a **`0`-line diff in `bend2/`**.
- **3-stage bit-identical native self-hosting** via `--manifest` (`s1` -> `s2` -> `s3`, exact `s2.o == s3.o` SHA-256 match, no external assembler or Python bundler required for self-compilation).

---

## Architecture

Compilation runs as a pure functional pipeline across 10 modules in canonical manifest order (`selfhost/bend5k/bend5k.manifest`):

| Module | Role | Defs | Types | LOC | Bytes |
| :--- | :--- | ---: | ---: | ---: | ---: |
| [`core.bend`](core.bend) | Shared op/cmp codes, 4-way U32 bit-trie (`RaVec`), DJB2 string interner (`SymTab`), `ByteBuf`, IR types | 51 | 27 | 307 | 12,787 |
| [`lex.bend`](lex.bend) | Single-pass indentation-aware lexer | 50 | 6 | 422 | 20,022 |
| [`parse.bend`](parse.bend) | Continuation-stack layout-aware parser (`Tok` -> `Book`) | 104 | 8 | 1,156 | 59,121 |
| [`check.bend`](check.bend) | Fast 1-pass checker (scope, arity, affine linearity, head-types) | 359 | 27 | 3,231 | 166,939 |
| [`lower.bend`](lower.bend) | Embedded base/runtime prelude + direct-first ANF/CFG lowerer (`Book` -> `IrProg`) | 246 | 32 | 2,438 | 174,680 |
| [`opt.bend`](opt.bend) | SSA/CFG optimizer (inlining, worker/wrapper, scalarization, TRMC, LICM, KnownBits, DCE, CSE, constant folding) | 539 | 74 | 4,724 | 271,194 |
| [`regalloc.bend`](regalloc.bend) | Loop-depth weighted linear-scan register allocator + copy/tail coalescing | 170 | 19 | 1,488 | 95,693 |
| [`x64.bend`](x64.bend) | x86-64 instruction selection (SIB4/SIB8, 3-addr LEA, hoisted array ops, cmov, unboxed scalars/loops) | 570 | 52 | 5,411 | 337,044 |
| [`elf.bend`](elf.bend) | Direct x86-64 machine-code encoder & ELF64 relocatable object (`.o`) emitter | 172 | 18 | 1,342 | 83,488 |
| [`main.bend`](main.bend) | CLI driver (`-O0`, `-O2`, `--check-only`, `--manifest`), file I/O, manifest loader | 86 | 4 | 514 | 29,872 |
| **Total** | **10 modules (`0` `@unsafe`)** | **2,347** | **267** | **21,033** | **1,250,840** |

---

## Verified Proven-26 Metrics

### Self-Host Compile Time & Peak RSS (`selfhost/bend5k/bend5k.manifest`)

| Mode | Compile Time | Peak RSS | Notes |
| :--- | ---: | ---: | :--- |
| `--check-only` | ~2.6 s | **50.2 MiB** | 1-pass check of all 10 modules |
| `-O0` | ~3.5 s | **143.5 MiB** | Fast unoptimized native `.o` |
| `-O2` | **8.04 s** | **194.6 MiB** | Full optimizing native `.o` (`s2.o == s3.o`) |

### Soundness & Conformance Gates

- **Upstream `bend2` typecheck:** `ALL PROOFS CHECK` (`0` `@unsafe`, `0`-line diff in `bend2/`)
- **Conformance suite:** **`200 / 200`** PASS
- **Oracle Audit Group A:** **`185 / 185`** PASS
- **Soundness regression suite (`reg_w22_sound`):** **`32 / 32`** PASS
- **Qualification suite (`run_qual_b5k`):** **`64 / 64`** at `-O0` + **`64 / 64`** at `-O2`
- **Optimizer law & codegen-matrix gate (`law_gate`):** **`22 / 22`** strict PASS + **`13 / 13`** `[GEN-MATRIX]` GREEN

### Runtime Performance (vs GCC on x86-64)

- **7-family runtime benchmark suite:** **`0.91x`** of C `-O2` (geometric mean; faster than GCC `-O2`)
- **20 strictly sealed external C programs:** **`2.41x`** of C `-O2` / **`2.81x`** of C `-O3 -march=native` geometric mean (**`p50 = 2.11x`** vs C `-O2`)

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
  selfhost/build/agy/bend5k/bend5k_o2 -O2 --manifest selfhost/bend5k/bend5k.manifest /tmp/b5k_repro/s1.o && \
  gcc -no-pie /tmp/b5k_repro/s1.o selfhost/build/agy/unified/runtime-agy.o -pthread -lm -o /tmp/b5k_repro/s1 && \
  /tmp/b5k_repro/s1 -O2 --manifest selfhost/bend5k/bend5k.manifest /tmp/b5k_repro/s2.o && \
  gcc -no-pie /tmp/b5k_repro/s2.o selfhost/build/agy/unified/runtime-agy.o -pthread -lm -o /tmp/b5k_repro/s2 && \
  /tmp/b5k_repro/s2 -O2 --manifest selfhost/bend5k/bend5k.manifest /tmp/b5k_repro/s3.o && \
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
- **Codebase size:** At `~1.25 MB` (`2,347` defs across 10 modules), `selfhost/bend5k` is still larger than upstream `bend2/bend.ts + bend2/comp.ts`.
- **Typechecking & proofs:** `check.bend` implements a fast 1-pass front-end checker (scope, arity, affine usage, head-types) for rapid edit/compile cycles, not a full dependent-type elaborator or independent `BendTT` Lean kernel proof. Some negative dependent-type edge cases remain outside `check.bend` and still require upstream `bend2` / `bendtt.lean` for full soundness verification.
- **Embedded prelude:** `b5k_prelude_src()` in `lower.bend` currently embeds the base/runtime prelude as 15 concatenated string chunks so self-hosted compilation works standalone without external base-file resolution.
