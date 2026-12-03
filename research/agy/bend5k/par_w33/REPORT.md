# Wave 33 (`L33-PURE-BEND-PAR`): Pure-Bend `SYS_clone`+`SYS_futex` `--par` & Deterministic `-j N` Parallel Self-Compile

## 1. Summary

We eliminated C from `--par` and added opt-in deterministic parallel self-compilation (`-j N` / `--jobs N`), **100% in pure Bend** with **zero C, zero `libc`, zero `libpthread`, and zero `@unsafe`**:

1. **Pure-Bend Multi-Core Thread Pool (`SYS_clone` + `SYS_futex`) in `selfhost/bend5k/rt_x64.bend`:**
   - Added `ICmpxchg64` (`lock cmpxchg`), `IXadd64` (`lock xadd`), and `IXchg32` (`xchg`) to `rt_x64.bend`'s x86-64 assembler.
   - Implemented the full cooperative fork-join (`b5k_par_fork2`) and dynamic parallel-for (`b5k_par_for`) thread pool directly in `--zero-c` mode using Linux x86-64 syscalls (`SYS_clone` = 56 with `CLONE_VM|FS|FILES|SIGHAND|THREAD` = `0x10f00`, `SYS_mmap` 1 MiB worker stacks, `SYS_futex` = 202 `FUTEX_WAIT_PRIVATE`/`FUTEX_WAKE_PRIVATE`, `SYS_exit_group` = 231).
   - Exports global `b5k_par_budget` (`STT_OBJECT` in `.bss+24576`), `b5k_par_init` (called from `_start` before `main`, parsing `BEND_THREADS=N`, `--threads N`, `--threads=N`, default `1` with `b5k_par_budget == 0`), `b5k_par_num_threads`, `b5k_par_set_threads`, `b5k_par_fork2`, `b5k_par_for`, and `b5k_pfor_worker`.
   - Cleaned all pre-existing hygiene issues in `rt_x64.bend`: `6,774 LOC`, `195,845 B`, **`0 @unsafe`, `0` lines `> 100` chars, `0` `;`-packed code lines**.
2. **Rebased `--par` (`opt_lvl == 3`-gated) Codegen Patch onto Proven-32 (`0e7e7349`):**
   - Produced clean [`bend5k_par_x64.patch`](bend5k_par_x64.patch) (`+541` lines, `0 @unsafe`, `0 >100` chars, `0` `;`-packed lines, passes `bend2 --check-only` `ALL PROOFS CHECK`).
   - Updated `selfhost/bend5k/test_par.py` to test both legacy `runtime_par.c` and **100% pure-Bend `--zero-c` + `ld_x64`** (verified static `not a dynamic executable`, zero `NEEDED`, bit-identical 1T/2T/4T).
3. **Opt-in Deterministic Parallel Backend Self-Compile (`-j N` / `--jobs N`, default `1`):**
   - Added pure-Bend `SYS_pipe` (22) + `SYS_fork` (57) + `SYS_wait4` (61) virtual IPC (`"__b5k_fork__"` in `rt_x64.bend --zero-c`) — zero changes to `bend2/bend.ts` or `bend2/base.bend`, graceful fallback to `-j 1` on legacy `runtime-agy.o`.
   - Produced clean [`bend5k_jobs_main.patch`](bend5k_jobs_main.patch) (`+397` lines, `0 @unsafe`, `0 >100` chars, `0` `;`-packed lines, passes `bend2 --check-only` `ALL PROOFS CHECK`).
   - Each worker compiles a deterministic slice `[start..end)` of lowered functions (`opt` + `regalloc` + `x64` + `peep` + `encode`) and streams bytes in exact index order `0..N-1`, with 16-byte inter-slice `.text` alignment padding and `.rodata` LUT relocation addend adjustment.

---

## 2. Verification Gates

| Gate | Command / Target | Result |
| :--- | :--- | :--- |
| **Hygiene (`rt_x64.bend`)** | `0 @unsafe`, `0 >100ch`, `0 semi` | **PASS** (`6774 LOC`, `195845 B`, `0 / 0 / 0`) |
| **Hygiene (`bend5k_par_x64.patch`)** | `0 @unsafe`, `0 >100ch`, `0 semi` | **PASS** (`+541` lines, `0 / 0 / 0`, applies cleanly to `0e7e7349`) |
| **Hygiene (`bend5k_jobs_main.patch`)** | `0 @unsafe`, `0 >100ch`, `0 semi` | **PASS** (`+397` lines, `0 / 0 / 0`, applies cleanly to `0e7e7349`) |
| **`bend2 --check-only` (`rt_x64.bend`)** | `locked_bun.sh --check-only rt_x64.bend` | **PASS** (`ALL PROOFS CHECK`, `0.68s`) |
| **`bend2 --check-only` (`--par` patch)** | `build_b5k.py --check-only` | **PASS** (`ALL PROOFS CHECK`, `47.44s`) |
| **`bend2 --check-only` (`-j N` patch)** | `build_b5k.py --check-only` | **PASS** (`ALL PROOFS CHECK`, `74.16s`) |
| **Zero-C Self-Link Fixed-Point** | `test_ld_x64.py` (`ld_x64_s2 == ld_x64_s3`) | **PASS** (`sha256=611908fcc4a77745...`, `324,064 B`) |
| **Zero-C Qualification `-O0` & `-O2`** | `test_ld_x64.py` (`rt_x64_zeroc.o` + `ld_x64`) | **PASS** (`64/64` O0 in `22.72s`, `64/64` O2 in `240.60s`) |
| **Zero-Tool 3-Stage Self-Host** | `test_ld_x64.py` (`s2.o == s3.o`, `s2 == s3`) | **PASS** (`sha256(s2.o)=bb64c599...`, `sha256(s2)=547b5b00...`) |
| **Pure-Bend `--par` Integration** | `selfhost/bend5k/test_par.py` (4/4) | **PASS** (C + Pure-Bend `--zero-c` + `ld_x64`, 0 libc/pthread) |
| **Deterministic `-j N` Self-Compile** | `sha256(-j 1) == sha256(-j 2) == sha256(-j 4)` | **PASS** (`8291f1d44539c4c9...`, `10,259,712 B` exact) |

---

## 3. Pure-Bend Zero-C `--par` Benchmark (`par_w33_results.json`)

All Pure-Bend `--par` executables were compiled by patched `bend5k_par` (`-O2 --par`) and linked with **`rt_x64_zeroc.o` + `ld_x64`** (`not a dynamic executable`, zero `libc`, zero `libpthread`).

| Benchmark | `gcc-10 -O2` | `gcc-10 -O3 -march=native` | Pure-Bend 1T | Pure-Bend 2T | Pure-Bend 4T | Pure-Bend 8T | 4T / 1T | Best / `gcc -O3` | Checksum |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | :--- |
| **`par_mandelbrot_4k`** | `3.181 s` | `2.946 s` | `5.281 s` | `4.725 s` | **`1.780 s`** | **`1.427 s`** | **2.97×** | **2.06×** (`1.79×` 4T vs `-O2`) | `1536903711` EXACT |
| **`raytrace`** | `18.959 s` | `11.809 s` | `93.477 s` | `73.227 s` | **`28.065 s`** | **`19.140 s`** | **3.33×** (4.88× 8T) | `0.62×` (`0.99×` 8T vs `-O2`) | `1924309504` EXACT |

---

## 4. Deterministic Parallel Self-Compile (`-j N`, `jobs_w33_results.json`)

3-run medians compiling `selfhost/bend5k/bend5k.manifest` (`-O2`) with static zero-C `bend5k_jobs` (`bend5k_jobs.o` + `rt_x64_zeroc.o`), pinned to CPUs 4–7:

| Jobs | Median Wall Time | Raw Runs | Peak RSS | Output `.o` Size | Speedup vs `-j 1` | Output SHA-256 |
| :--- | ---: | :--- | ---: | ---: | ---: | :--- |
| **`-j 1`** | `13.701 s` | `[13.702, 13.664, 13.701]` | `205.4 MiB` | `10,259,712 B` | `1.00×` | `8291f1d44539c4c949592c5e57d024abe60bc2cbaae65fa9ae5ec3f5102e95ab` |
| **`-j 2`** | `13.300 s` | `[13.739, 13.300, 13.139]` | `217.4 MiB` | `10,259,712 B` | `1.03×` | `8291f1d44539c4c949592c5e57d024abe60bc2cbaae65fa9ae5ec3f5102e95ab` |
| **`-j 4`** | **`10.695 s`** | `[11.583, 10.587, 10.695]` | `249.4 MiB` | `10,259,712 B` | **`1.28×`** | `8291f1d44539c4c949592c5e57d024abe60bc2cbaae65fa9ae5ec3f5102e95ab` |

*(Frontend parse/check/lower is sequential ~8.5 s; parallelizing the ~5.2 s backend stage across 4 CoW workers reduces wall time by ~3.0 s with only +44 MiB peak RSS and 100% bit-identical `.o` output.)*
