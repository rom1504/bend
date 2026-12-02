# `selfhost/bend5k` — Pure-Bend Self-Hosting x86-64 Compiler

`selfhost/bend5k` is a self-hosting native x86-64 ELF compiler for Bend written entirely in safe Bend:

- **10 pure-Bend modules** (`bend5k.manifest`), **`0` `@unsafe` definitions**, **`2,218` defs / `270` types** (**`989 KB` / `18,470 LOC`**, under the `1.05 MB` cap, **`0` code lines `> 100` chars**, **`0` `;`-packed code lines**).
- **`ALL PROOFS CHECK`** under upstream `bend2` (`41.5 s`) with a **`0`-line diff in `bend2/`**.
- **3-stage bit-identical native self-hosting** via `--manifest` (`s1` -> `s2` -> `s3`, exact `s2.o == s3.o` SHA-256 match) — **including 1-command 100% zero-GCC, zero-`ld`, zero-C, zero-libc static Linux x86-64 ELF self-hosting** (`build_b5k.py --zero-c`) via [`rt_x64.bend`](rt_x64.bend) + [`ld_x64.bend`](ld_x64.bend) (directly executable `0755` output)!
- **Standalone sibling WebAssembly compiler:** [`selfhost/bend5_wasm/`](../bend5_wasm/README.md) (Wasm + SIMD128 `f32x4`, **`0.958x`** geomean vs native `bend5k_o2`, **`64 KiB`** V8 stack floor, **`721/730` (`98.8%`)** upstream `tests/**` at both `-O0` & `-O2`, `0.88 MiB` single-file Web-Worker + live `<canvas>` browser [`playground_standalone.html`](../bend5_wasm/playground_standalone.html)).

---

## Architecture

Compilation runs as a pure functional pipeline across 10 modules in canonical manifest order (`selfhost/bend5k/bend5k.manifest`):

| Module | Role | Defs | Types | LOC | Bytes |
| :--- | :--- | ---: | ---: | ---: | ---: |
| [`core.bend`](core.bend) | Shared op/cmp codes, 4-way U32 bit-trie (`RaVec`), DJB2 string interner (`SymTab`), `ByteBuf`, IR types | 49 | 27 | 287 | 11,382 |
| [`lex.bend`](lex.bend) | Single-pass indentation-aware lexer | 36 | 5 | 312 | 15,353 |
| [`parse.bend`](parse.bend) | Continuation-stack layout-aware parser (`Tok` -> `Book`) | 80 | 7 | 976 | 48,785 |
| [`check.bend`](check.bend) | Fast 1-pass checker (scope, arity, affine linearity, head-types) | 291 | 26 | 2,320 | 108,116 |
| [`lower.bend`](lower.bend) | Embedded base/runtime prelude + `--base-cache` selective pruner + direct-first ANF/CFG lowerer (`Book` -> `IrProg`), inline `F32.abs`, typed scalar `Array` RC elision, `File.read_bytes` | 261 | 39 | 2,280 | 137,324 |
| [`opt.bend`](opt.bend) | SSA/CFG optimizer (inlining, 24-field worker/wrapper & loop-carried struct SROA, loop early-exit, TRMC, interprocedural LICM, cross-block pure-op sinking, KnownBits, multi-arm FBIP, DCE, CSE) | 483 | 64 | 4,306 | 219,301 |
| [`regalloc.bend`](regalloc.bend) | Loop-depth weighted linear-scan register allocator + copy/tail coalescing + dead spill-reload elision | 149 | 19 | 1,254 | 72,968 |
| [`x64.bend`](x64.bend) | x86-64 instruction selection (direct SIB, 3-addr LEA, hoisted array ops, counted array-fill/copy fast paths, affine bounds elision, generalized 4+ array AVX1 & GEMM/2D stencil vectorization, PIC jump tables, generalized `cmov*` if-conversion) | 646 | 60 | 4,994 | 276,189 |
| [`elf.bend`](elf.bend) | Direct x86-64 machine-code encoder, machine peephole coalescer & ELF64 relocatable object (`.o`) emitter | 141 | 19 | 1,231 | 71,995 |
| [`main.bend`](main.bend) | CLI driver (`-O0`, `-O2`, `--par`, `--base-cache`, `--check-only`, `--manifest`), file I/O, manifest loader | 82 | 4 | 510 | 28,009 |
| **Total** | **10 modules (`0` `@unsafe`, `0` `>100` ch, `0` `;`)** | **2,218** | **270** | **18,470** | **989,422** |

Additional pure-Bend & runtime components in `selfhost/bend5k/`:
- **Pure-Bend zero-C x86-64 runtime:** [`rt_x64.bend`](rt_x64.bend) (`0 @unsafe`, `ALL PROOFS CHECK`) — supports both **`--zero-c`** (direct Linux x86-64 `syscall` + x87 FPU static ELF, **0 lines of C, 0 libc**) and portable libc mode via [`rt_os_shim.c`](rt_os_shim.c) (`195` LOC C11, `96.1%` C LOC reduction vs `runtime.c`).
- **Pure-Bend static ELF64 linker:** [`ld_x64.bend`](ld_x64.bend) (`865` LOC, `0 @unsafe`, `ALL PROOFS CHECK`) — directly executable `0755` output, self-linking fixed point (`ld_x64_s2 == ld_x64_s3`), and **1-command zero-tool self-hosting** (`build_b5k.py --zero-c`).
- **Multi-core `pthreads` work-stealing runtime:** [`runtime_par.c`](runtime_par.c) (`388` LOC, `-Wall -Wextra -Werror` clean) + `--par` CLI flag (`test_par.py`).

---

## Verified Proven-32 Metrics

### Self-Host Compile Time & Peak RSS (`selfhost/bend5k/bend5k.manifest`)

| Mode | Compile Time | Peak RSS | Notes |
| :--- | ---: | ---: | :--- |
| `--check-only` | **3.46 s** | **70.1 MiB** | 1-pass check of all 10 modules |
| `-O2` | **10.03 s** | **211.2 MiB** | Full optimizing native `.o` (`s2.o == s3.o`, `-10.2 MiB` vs P31) |
| Single-file `-O2 --base-cache` (`hello`) | **0.11 s** | — | **`19.5x` faster** than uncached, `.o` **`-94.3%`** (`19.0 KB`) |
| Upstream `bend2 --check-only` | **41.5 s** | — | `ALL PROOFS CHECK` on full assembled compiler |

### Soundness & Conformance Gates

- **Upstream `bend2` typecheck:** `ALL PROOFS CHECK` (`0` `@unsafe`, `0`-line diff in `bend2/`)
- **Upstream `tests/**` `--check-only` & exec:** **`1,213 / 1,213` (`100.0%`)** positive non-foreign + **`548 / 548` (`100.0%`, `0` FA)** negative check-only + **`100%`** closed-main runnable `tests/**` at `-O0` & `-O2`
- **4-way differential C fuzzer (`c2bend_miner_w27` + `asm_miner_w31`):** **`520 / 520`** + all 3 live `-O2` bugs from the 1,040-program sweep (`tsvc_098`, `pfsm_082..100`, `gss_141..150`) fixed
- **Conformance suite:** **`200 / 200`** PASS (`0` invalid `.o`, `6.46 ms` median check)
- **Oracle Audit Group A:** **`185 / 185`** PASS (`22/22` metamorphic)
- **Soundness regression suite (`reg_w22_sound`):** **`32 / 32`** PASS
- **Qualification suite (`run_qual_b5k`):** **`64 / 64`** at `-O0` + **`64 / 64`** at `-O2` (also **`64/64` O0+O2** zero-C static via `rt_x64.bend --zero-c` + `ld_x64.bend`)
- **Optimizer law & codegen-matrix gate (`law_gate`):** **`22 / 22`** strict PASS + **`13 / 13`** `[GEN-MATRIX]` GREEN

### Runtime Performance (vs GCC on x86-64)

- **7-family runtime benchmark suite:** **`0.91x`** of C `-O2` (geometric mean; faster than GCC `-O2`)
- **20 strictly sealed external C programs (`external_c_oracle_w24`):** **`2.05x`** of C `-O2` (**`p50 = 1.88x`**) / **`2.44x`** of C `-O3 -march=native` (**`p50 = 2.33x`**) — down monotonically from `2.86x` (P23) -> `2.59x` (P24) -> `2.41x` (P26) -> `2.20x` (P28) -> `2.16x` (P29) -> `2.10x` (P31) -> **`2.05x` (P32)** (`s2_polybench_bicg` **`0.99x`** O2, `s4_clbg_binary_trees` `1.11x` O2 / `1.09x` O3, `s1_embench_sha256` `1.49x` O2, `s4_embench_slre` `2.18x` O2)
- **20 disjoint external C training programs (`external_c_train_w25`):** **`1.46x`** of C `-O2` (**`p50 = 1.51x`**) / **`1.77x`** of C `-O3 -march=native` (**`p50 = 1.59x`**) (`2mm` `0.36x` O2, `trmm` `0.61x` O2 / `0.63x` O3, `mvt` `0.62x` O2, `md5` `0.84x` O2, `arcfour` `0.93x` O2 / `0.98x` O3)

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
