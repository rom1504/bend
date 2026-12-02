# L31-ZERO-C-NATIVE-RT: Direct Linux x86-64 `syscall` Zero-C / Zero-Libc Mode for `rt_x64.bend`

## Summary

Added a `--zero-c` mode to `selfhost/bend5k/rt_x64.bend` that emits `rt_x64_zeroc.o` (`28,434 B`), a **100% pure-Bend-emitted x86-64 static Linux runtime** with **0 lines of C, 0 libc, 0 libm, and 0 `crt1.o`**. Programs compiled by `bend5k` link directly via:

```bash
ld -static <prog.o> rt_x64_zeroc.o -o <prog>
```

producing standalone static Linux x86-64 ELF executables (`ldd` reports `not a dynamic executable`; `readelf -d` reports `There is no dynamic section in this file`, zero `NEEDED` libraries).

The default portable mode (`rt_x64_gen <out.o>` -> `rt_x64.o` + `rt_os_shim.c`) is completely preserved and bit-compatible.

## Architecture (`--zero-c` Mode)

- **CLI (`selfhost/bend5k/rt_x64.bend`):**
  - `rt_x64_gen [out.o]`: portable mode (`rt_x64.o`, `24,330 B`, links with `rt_os_shim.o`).
  - `rt_x64_gen --zero-c [out.o]`: zero-C static mode (`rt_x64_zeroc.o`, `28,434 B`, ONLY undefined symbol is `main`).
- **Assembler IR Addition:** Added `IRaw{n: U32, w: U32}` (`1..4` raw bytes) to `Inst` for `syscall` (`0x0f 0x05`) and baseline x86-64 x87 FPU instructions.
- **Emitted Zero-C Entry & Syscall Layer (`emit_zc_all`):**
  - `_start`: reads `argc = [rsp]` and `argv = rsp + 8` from the Linux kernel initial stack, aligns `rsp` to 16 bytes, calls `main(argc, argv)`, and exits via `SYS_exit_group (231)`.
  - `b5k_os_mmap`: `SYS_mmap (9)` with `PROT_READ|PROT_WRITE (3)` and `MAP_PRIVATE|MAP_ANONYMOUS|MAP_NORESERVE (0x4022)`.
  - `b5k_os_alloc` / `b5k_os_free`: page-backed `SYS_mmap (9)` with 16-byte size header + `SYS_munmap (11)` (16-byte aligned, zero leaks).
  - `b5k_os_write_fd`, `b5k_os_open`, `b5k_os_read_fd`, `b5k_os_fsize`, `b5k_os_close`: direct `SYS_write (1)`, `SYS_openat (257, AT_FDCWD=-100, mode=0644)`, `SYS_read (0)`, `SYS_fstat (5, st_size @ +48)`, `SYS_close (3)` with `EINTR (-4)` retry loops.
  - `b5k_os_now_ms`, `b5k_os_exit`, `b5k_os_fail`, `b5k_os_strerror`: `SYS_clock_gettime (228, CLOCK_MONOTONIC=1)`, `SYS_exit_group (231)`, stderr formatting, and static POSIX errno message table.
  - `b5k_os_f32_math`: all 19 transcendental and rounding ops (`exp`, `log`, `log2`, `log10`, `sin`, `cos`, `tan`, `asin`, `acos`, `atan`, `sinh`, `cosh`, `tanh`, `floor`, `ceil`, `trunc`, `pow`, `atan2`, `fmod`) implemented in 80-bit x87 FPU machine code.
  - `b5k_os_f32_fmt` / `b5k_os_f32_parse`: shortest round-trip `f32` decimal formatter and parser in x87 80-bit + integer machine code (no `snprintf`/`strtof`).

## Verification Results (CPU 1)

| Gate | Mode | Result | Details |
| :--- | :--- | :--- | :--- |
| Hygiene | Both | **PASS** | `rt_x64.bend`: 6,159 LOC, **0 `@unsafe`**, **0 lines `> 120` chars**; `rt_os_shim.c`: 195 LOC (`-Wall -Wextra -Werror`) |
| Upstream `bend2 --check-only` | Both | **PASS** | `ALL PROOFS CHECK` |
| Static ELF / Zero-Libc Check | Zero-C | **PASS** | `nm -u rt_x64_zeroc.o`: only `U main`; `ldd`: `not a dynamic executable`; `readelf -d`: no dynamic section |
| Zero-C Self-Bootstrap | Zero-C | **PASS** | `rt_x64_gen` linked via `ld -static` with `rt_x64_zeroc.o` emits bit-identical `rt_x64_zeroc.o` (`d2fcafb1743b21c2...`) |
| Phase182 Qualification `-O0` | Zero-C | **PASS** | **64/64** bit-identical stdout & exit code vs `runtime-agy.o` |
| Phase182 Qualification `-O2` | Zero-C | **PASS** | **64/64** bit-identical stdout & exit code vs `runtime-agy.o` |
| 3-Stage Self-Host (`bend5k`) | Zero-C | **PASS** | `s1.o == s2.o == s3.o` (`8baed0752138cf7a...`), static ELF = **8,274,480 B**, `s2=27.45s (207.1 MiB)`, `s3=26.77s (205.4 MiB)` (13.80s / 204.2 MiB uncontended) |
| Phase182 Qualification `-O0` | Portable | **PASS** | **64/64** bit-identical vs `runtime-agy.o` |
| Phase182 Qualification `-O2` | Portable | **PASS** | **64/64** bit-identical vs `runtime-agy.o` |
| 3-Stage Self-Host (`bend5k`) | Portable | **PASS** | `s1.o == s2.o == s3.o` (`8baed0752138cf7a...`), exe = **8,279,648 B**, `s2=13.03s (208.7 MiB)`, `s3=13.43s (206.7 MiB)` |

### 5-Benchmark Speed Comparison (CPU 1, median of 3 runs, Zero-C Static ELF vs `runtime-agy.o`)

| Benchmark | Checksum | Match | Static ELF Size | Zero-C Static (ms) | `runtime-agy.o` (ms) | Ratio |
| :--- | :--- | :---: | ---: | ---: | ---: | ---: |
| `queens` | `2063750025` | PASS | 329,944 B | 49,445.01 | 49,046.16 | `1.008x` |
| `nbody` | `3516450380` | PASS | 333,896 B | 7,414.03 | 5,286.00 | `1.403x` |
| `mandelbrot` | `3101455856` | PASS | 325,672 B | 6,528.10 | 6,723.13 | **`0.971x`** |
| `tree-bitonic` | `3787129428` | PASS | 346,312 B | 70,815.31 | 70,100.26 | `1.010x` |
| `editdist` | `2229810577` | PASS | 334,296 B | 12,020.54 | 12,154.41 | **`0.989x`** |
| **Geomean (5 benches)** | — | **5/5** | ~334 KB | — | — | **`1.065x`** |

*(Note: CPU 1 was shared with concurrent jobs during benchmark runs, increasing absolute wall times equally for both `zero-c` and `runtime-agy.o` since runs were interleaved; ratios reflect head-to-head parity.)*

## Files Touched

- `selfhost/bend5k/rt_x64.bend`
- `selfhost/bend5k/test_bend_rt.py`
- `research/agy/bend5k/zero_c_w31/REPORT.md`
