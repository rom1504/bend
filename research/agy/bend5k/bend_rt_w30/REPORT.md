# L30-BEND5K-BEND-RUNTIME — Pure-Bend Emitted x86-64 Runtime Report

**Track:** `L30-BEND5K-BEND-RUNTIME` (`selfhost/agy`, CPU 2)
**Date:** 2026-12-02
**Result:** **PASS across all gates** — drop-in replacement for `runtime-agy.o` with 96.1% less C code, 3.93x smaller combined `.o` footprint, **64/64 PASS** (`-O0` & `-O2`), **3-stage bit-identical self-hosting (`s1 == s2 == s3`)**, **self-bootstrapped `rt_x64.o` bit-identity**, and **1.007x geomean parity** on CPU-2 benchmarks.

---

## 1. Architecture & LOC / Size / Symbol Comparison

`selfhost/bend5k/rt_x64.bend` is a standalone, pure-Bend (`0 @unsafe`, `0` lines `> 120` chars) x86-64 assembler + ELF64 emitter. Compiled with `bend5k_o2 -O2`, it emits a standalone relocatable ELF64 object `rt_x64.o` implementing the entire Bend runtime ABI in native x86-64 machine code:

- **Heap & Allocator:** `mmap(MAP_NORESERVE)` 1.5 GiB virtual corpus (fits inside `ulimit -v 2097152`), static image copy at `STAT_OFF = 51413504`, 32 size-class free lists + cold overflow lists in `state->e.alc` — 100% ABI-compatible with `x64.bend`'s inline allocation and free fast paths.
- **Iterative RC (`p111_rt_keep` / `p111_rt_sink`):** Deutsch-Schorr-Waite pointer-reversal drop (`O(1)` auxiliary space), 1-word RC boxes `(real_loc << 24) | refcount`, static-threshold (`loc < HEAP_OFF`) bypass.
- **Constructors, Closures & Continuations:** `p111_rt_ctor` (with `P118_COLD_UNSEALED` `cid_hot` support), `p111_rt_take`, `p111_rt_tag`, `p111_rt_closure`, `p111_rt_return`, `p111_rt_fail`, `p118_rt_finish`, and `p111_rt_special_{ctor,test,take}`.
- **Primitives & Arrays:** All 86 `p111_rt_op` opcodes (`U32`, native SSE `F32` arithmetic/sqrt/abs/neg/comparisons/conversions, `Nat`, `Bool`, `Array` packed `TAG_BUF` & boxed `TAG_ARR` + `lock cmpxchg` atomics) and `p113_rt_array_pair`.
- **Result Formatting & IO Trampoline (`p111_rt_main`):** CLI `+RTS`/`-RTS`/`--RTS` filtering, dynamic core/effect CID binding by name, full `show_val`/`show_arr`/`show_chr` readback, and sequential IO trampoline (`IO.print`, `IO.print_err`, `IO.args`, `IO.args_bytes`, `IO.now`, `IO.exit`/`Exit`, `Halt`, `Emit`, `File.open`, `File.open_bytes`, `File.read`, `File.read_line`, `File.read_bytes`, `File.size`, `File.write`, `File.write_bytes`, `File.close`).

`selfhost/bend5k/rt_os_shim.c` (`195` LOC, `-O2 -Wall -Wextra -Werror` clean) contains **only** the 14 thin POSIX/libm wrappers (`b5k_os_mmap`, `b5k_os_alloc`, `b5k_os_free`, `b5k_os_write_fd`, `b5k_os_open`, `b5k_os_read_fd`, `b5k_os_fsize`, `b5k_os_close`, `b5k_os_now_ms`, `b5k_os_exit`, `b5k_os_fail`, `b5k_os_strerror`, `b5k_os_f32_math`, `b5k_os_f32_fmt`, `b5k_os_f32_parse`).

| Metric | Old C Runtime (`runtime-agy.o`) | New Pure-Bend Runtime (`rt_x64.o + rt_os_shim.o`) | Delta |
|---|---:|---:|---:|
| C source LOC | `4,990` (`qbe/runtime.c`) | **`195`** (`rt_os_shim.c`) | **-96.1% C LOC** |
| Pure-Bend source LOC | `0` | `5,355` (`rt_x64.bend`, `0 @unsafe`, `0 >120`) | pure Bend |
| Runtime `.o` size | `132,832 B` | `24,330 B` (`rt_x64.o`) + `9,488 B` (`rt_os_shim.o`) = **`33,818 B`** | **3.93x smaller** |
| `.text` size (`rt_x64.o`) | — | `16,910 B` (`0x420e`) | — |
| Exported `p111/p113/p118` symbols | 15 used by `bend5k` | **15/15** (`p111_rt_*`, `p113_rt_array_pair`, `p118_rt_finish`) | drop-in ABI |
| Undefined OS symbols | libc + pthread | 14 `b5k_os_*` shims (`-lm`, no `-pthread` needed) | minimal OS shim |

---

## 2. Verification Gates

| Gate | Command / Scope | Result |
|---|---|---|
| Static hygiene | `rt_x64.bend` (`0 @unsafe`, `0` lines `> 120`), `rt_os_shim.c` (`195` LOC, `-O2 -Wall -Wextra -Werror`) | **PASS** |
| Upstream `bend2` check | `locked_bun.sh --check-only selfhost/bend5k/rt_x64.bend` | **PASS** (`ALL PROOFS CHECK`, `0.53s`) |
| `bend5k_o2` compile + emit | `bend5k_o2 -O2 selfhost/bend5k/rt_x64.bend` -> `rt_x64_gen` -> `rt_x64.o` | **PASS** (`1.38s`) |
| Runtime self-bootstrap | `rt_x64_gen` linked ONLY with `rt_x64.o + rt_os_shim.o` emits `rt_x64_self.o` | **PASS** (exact SHA-256 `da6fa3e1bb152a0e103bbb04cf0efaf2f13524cf045bdc38253d5c3fbd2810f9`) |
| Phase182 Qualification (`-O0`) | 64 cases linked ONLY with `rt_x64.o + rt_os_shim.o` vs `runtime-agy.o` | **64/64 PASS** (bit-identical) |
| Phase182 Qualification (`-O2`) | 64 cases linked ONLY with `rt_x64.o + rt_os_shim.o` vs `runtime-agy.o` | **64/64 PASS** (bit-identical) |
| Full Self-Hosting (`s1->s2->s3`) | `bend5k` linked ONLY with `rt_x64.o + rt_os_shim.o` (CPU 2, `ulimit -v 2097152`) | **PASS** (`s1 == s2 == s3`) |

### Self-Hosting Fixed-Point Evidence
- `s2` (`s1` compiling `bend5k.manifest` on `rt_x64.o + rt_os_shim.o`): **`12.60s`**, peak RSS **`206.7 MiB`**
- `s3` (`s2` compiling `bend5k.manifest` on `rt_x64.o + rt_os_shim.o`): **`13.17s`**, peak RSS **`204.8 MiB`**
- `sha256(s1.o) = f85498deddc724b8e962ba3784ee648708dfcaa3167a228578be43d1cb9a0f64`
- `sha256(s2.o) = f85498deddc724b8e962ba3784ee648708dfcaa3167a228578be43d1cb9a0f64`
- `sha256(s3.o) = f85498deddc724b8e962ba3784ee648708dfcaa3167a228578be43d1cb9a0f64`

---

## 3. CPU-2 Benchmark Comparison (`-O2`, 3-run median)

Each benchmark was compiled once with `bend5k_o2 -O2`, then linked separately against `rt_x64.o + rt_os_shim.o` (NO `runtime-agy.o`) and against `runtime-agy.o`, and executed pinned to CPU 2 (`taskset -c 2`):

| Benchmark | Checksum | `rt_x64.o + rt_os_shim.o` (ms) | `runtime-agy.o` (ms) | Ratio (`new / ref`) | Status |
|---|---:|---:|---:|---:|---|
| `queens` | `2063750025` | `22,639.34` | `22,683.09` | **0.998x** | PASS |
| `nbody` | `3516450380` | `3,443.87` | `3,453.88` | **0.997x** | PASS |
| `mandelbrot` | `3101455856` | `3,038.98` | `3,021.72` | **1.006x** | PASS |
| `tree-bitonic` | `3787129428` | `33,986.03` | `32,793.45` | **1.036x** | PASS |
| `editdist` | `2229810577` | `9,632.54` | `9,662.52` | **0.997x** | PASS |
| **Geomean** | — | — | — | **1.007x** | **5/5 PASS** |

---

## 4. Owned Files
- `selfhost/bend5k/rt_x64.bend`
- `selfhost/bend5k/rt_os_shim.c`
- `selfhost/bend5k/test_bend_rt.py`
- `research/agy/bend5k/bend_rt_w30/REPORT.md`
