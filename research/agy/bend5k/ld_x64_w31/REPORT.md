# Wave 31 (`L31-BEND-LD`): Standalone Pure-Bend Static ELF64 x86-64 Linker (`ld_x64.bend`)

## Summary

Implemented `selfhost/bend5k/ld_x64.bend` (**865 LOC**, **35,362 bytes**, **`0 @unsafe`**, **`0` lines `> 120` chars**, **`ALL PROOFS CHECK`** under upstream `bend2 --check-only`), a standalone pure-Bend static ELF64 x86-64 linker (`CLI: ld_x64 <in1.o> [in2.o ...] -o <out_exe>`) that links relocatable ELF64 `.o` files (such as `<prog.o>` + `rt_x64_zeroc.o`) directly into a runnable static Linux x86-64 `ET_EXEC` binary.

Together with `bend5k` (pure-Bend compiler + x86-64 ELF64 `.o` emitter) and `rt_x64.bend --zero-c` (pure-Bend x86-64 runtime), this completes a **100% zero-external-tool Stage 2 -> Stage 3 self-hosting loop**: **zero `gcc`, zero `ld`, zero `as`, zero `libc`, zero `libm`, and zero C code**.

## Architecture (`selfhost/bend5k/ld_x64.bend`)

- **64-bit Two's-Complement Arithmetic (`U64{lo, hi}`):** Exact 64-bit addition/subtraction with carry/borrow for ELF64 addresses and signed `Elf64_Rela.r_addend` values (e.g., `-4`).
- **Single-Pass `.o` Parsing:** Validates `Elf64_Ehdr` (`ET_REL`, `EM_X86_64`), reads the section header table, sorts non-`SHT_NOBITS` sections by file offset, slices all section payloads in a single linear pass (immediately freeing raw file bytes), and packs `.strtab` into a depth-9 4-way bit-trie (`RaVec<U32>`, 4 bytes/word, up to 1 MiB) for $O(1)$ NUL-terminated symbol name lookup.
- **2-Segment `PT_LOAD` Layout (`VADDR = 0x400000`):**
  - **Segment 0 (`PF_R | PF_X`, `p_offset = 0`, `p_vaddr = 0x400000`, `p_align = 0x1000`):** 64-byte `Elf64_Ehdr` + 2x56-byte `Elf64_Phdr` (176 bytes) + merged `.text` (16-byte aligned) + merged `.rodata` (16-byte aligned).
  - **Segment 1 (`PF_R | PF_W`, page-aligned `seg1_fileoff = align_up(seg0_filesz, 4096)`, `p_vaddr = 0x400000 + seg1_fileoff`):** merged `.data` (8-byte aligned) + merged `.bss` (16-byte aligned; `p_memsz = data + bss`, `p_filesz = data`).
- **Symbol Resolution & Relocations:** Resolves `STB_LOCAL`, `STB_GLOBAL`, `STB_WEAK`, `STT_SECTION`, and `SHN_ABS` symbols via a 16,384-bucket DJB2 hash-trie (`StrMap`), sets `e_entry` to `_start`, and applies `R_X86_64_64` (1), `R_X86_64_PC32` (2), `R_X86_64_PLT32` (4), `R_X86_64_32` (10), and `R_X86_64_32S` (11).
- **$O(R)$ Radix Sort + Streaming 64 KiB Patch-Writer:** Sorts per-section relocation patches by offset using a 16-pass base-4 LSD radix sort (100% tail-recursive, structurally terminating) and streams patched output in 64 KiB chunks via `File.write_bytes`, linking the 10.33 MB `bend5k_s2.o` in **3.66–4.18 s** within `< 2 GiB` virtual memory.

## Operational Notes

- **Executable File Mode (`0644` -> `0755`):** `File.open(path, "w")` in `rt_x64.bend` (`b5k_os_open`, `openat` mode `420` = `0o644`) creates regular files without the execute bit, so callers (and `selfhost/bend5k/test_ld_x64.py`) apply `chmod +x` (`0o755`) on the output executable after `ld_x64` exits.
- **`File.read_bytes` Compiler Wiring:** `rt_x64_zeroc.o`, `runtime-agy.o`, `check.bend`, and `bend2/base.bend` all implement `File.read_bytes`, while the pre-Wave-31 `bend5k/lower.bend` lacked the 4-line intrinsic wiring (`__file_read_bytes` -> `CoreCtorSpec{"File.read_bytes", 3}`). Per strict file ownership, `lower.bend` was kept untouched in this branch (`L31-SLIM-FRONT-CACHE` owns `lower.bend`); `test_ld_x64.py` automatically probes `bend5k_o2` and, if `File.read_bytes` is not yet merged, stages a temporary compiler in `/tmp/agy_ld_work` to run all gates cleanly.

## Verification Results (CPU 2, `selfhost/bend5k/test_ld_x64.py`)

| Gate | Command / Scope | Result | Details |
| :--- | :--- | :--- | :--- |
| **Hygiene** | `ld_x64.bend` static check | **PASS** | 865 LOC, 35,362 B, `0 @unsafe`, `0` lines `> 120` chars |
| **Upstream Typecheck** | `locked_bun.sh --check-only ld_x64.bend` | **PASS** | `ALL PROOFS CHECK` (4.35 s) |
| **Self-Linking Fixed-Point** | `ld_x64_s1 -> ld_x64_s2 -> ld_x64_s3` | **PASS** | `ld_x64_s2` = 319,968 B (vs `ld -static` 360,472 B); `s2`: 0.161 s, `s3`: 0.158 s; `ldd`: `not a dynamic executable`; `readelf -d`: 0 `NEEDED` |
| **Phase182 Qual (`-O0`)** | 64 cases, `ld_x64_s2` + `rt_x64_zeroc.o` (0 `gcc`, 0 `ld`) | **PASS** | **64/64** bit-identical vs `runtime-agy.o` (15.12 s) |
| **Phase182 Qual (`-O2`)** | 64 cases, `ld_x64_s2` + `rt_x64_zeroc.o` (0 `gcc`, 0 `ld`) | **PASS** | **64/64** bit-identical vs `runtime-agy.o` (219.54 s) |
| **3-Stage Zero-Tool Self-Host** | `bend5k` `s1 -> s2 -> s3` via `ld_x64_s2` + `rt_x64_zeroc.o` | **PASS** | `s2.o` = 10,333,360 B, `s2` = 7,883,568 B; `compile s3` = 13.84 s, `link s3` = 4.18 s; `sha256(s2.o)==sha256(s3.o)` AND `sha256(s2)==sha256(s3)` |

### Fixed-Point SHA-256 Digests

- `sha256(ld_x64_s2) == sha256(ld_x64_s3)`: `343302893cc7e3122a8fc7ef52b6a5b8b136a43c6106f54618b00a87762ab087`
- `sha256(bend5k_s2.o) == sha256(bend5k_s3.o)`: `8baed0752138cf7a4048c4ee91e24a03062c8f34748044d01adf9d562d1b4825`
- `sha256(bend5k_s2) == sha256(bend5k_s3)`: `6f1f0d5fc22fa253c9db24a193513e40af0a91cccdeecdfb87dd4a6693e04431`
