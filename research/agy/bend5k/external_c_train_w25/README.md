# External C Training/Mining Corpus (`external_c_train_w25`, N=20)

Wave 25 disjoint external C training/mining corpus expanding the `bend5k` ASM mining set from 55 to **75 algorithm families** with **20 unmodified real-world external C programs** across 5 strata (4 programs per stratum).

## Strict Disjointness
100% disjoint from:
- Sealed test set `research/agy/bend5k/external_c_oracle_w24/bend/` (0/20 overlap)
- `bench/runtime/` (0/17 overlap)
- `research/agy/bend5k/eval_split_w20..w23/` (0/32 overlap)

## Strata & Unmodified Upstream Sources
Exact commit SHAs and licenses are recorded in `vendor/SOURCES.json`. All upstream `.c`/`.h` + `LICENSE` files are kept unmodified under `vendor/`, wrapped only by minimal `vendor/harnesses/h_*.c` drivers that print `<u32_checksum> <elapsed_ms>`. All 20 Bend ports under `bend/` use **zero `@unsafe`**.

- **S1 — Bit / Integer / Crypto / Combinatorics (4):**
  - `s1_crypto_sha1` (`B-Con/crypto-algorithms/sha1.c`)
  - `s1_crypto_blowfish` (`B-Con/crypto-algorithms/blowfish.c`)
  - `s1_crypto_arcfour` (`B-Con/crypto-algorithms/arcfour.c`)
  - `s1_embench_aha_mont64` (`embench-iot/src/aha-mont64/mont64.c`)
- **S2 — Numeric / F32 / Linear Algebra / Stencils (4, PolyBench `-DDATA_TYPE_IS_FLOAT`):**
  - `s2_polybench_2mm` (`PolyBenchC-4.2.1/linear-algebra/kernels/2mm/2mm.c`)
  - `s2_polybench_mvt` (`PolyBenchC-4.2.1/linear-algebra/kernels/mvt/mvt.c`)
  - `s2_polybench_fdtd2d` (`PolyBenchC-4.2.1/stencils/fdtd-2d/fdtd-2d.c`)
  - `s2_polybench_lu` (`PolyBenchC-4.2.1/linear-algebra/solvers/lu/lu.c`)
- **S3 — Array / Sorting / Matrix (4):**
  - `s3_embench_ud` (`embench-iot/src/ud/libud.c`)
  - `s3_embench_sglib_qsort` (`embench-iot/src/sglib-combined/sglib.h`)
  - `s3_polybench_syr2k` (`PolyBenchC-4.2.1/linear-algebra/blas/syr2k/syr2k.c`)
  - `s3_polybench_trmm` (`PolyBenchC-4.2.1/linear-algebra/blas/trmm/trmm.c`)
- **S4 — Data Structures / State Machines (4):**
  - `s4_embench_sglib_heap` (`embench-iot/src/sglib-combined/sglib.h`)
  - `s4_embench_sglib_hash` (`embench-iot/src/sglib-combined/sglib.h`)
  - `s4_embench_sglib_queue` (`embench-iot/src/sglib-combined/sglib.h`)
  - `s4_crypto_md2` (`B-Con/crypto-algorithms/md2.c`)
- **S5 — Real Mini-Kernels / Codecs / Compression (4):**
  - `s5_lz4_block` (`lz4/lib/lz4.c`)
  - `s5_crypto_md5` (`B-Con/crypto-algorithms/md5.c`)
  - `s5_embench_depthconv` (`embench-iot/src/depthconv/depthconv.c`)
  - `s5_embench_qrduino_rs` (`embench-iot/src/qrduino/qrencode.c`)

## Running the Evaluator
```bash
python3 research/agy/bend5k/external_c_train_w25/evaluate.py --cpu 1 --runs 5
```
This checks `0 @unsafe`, runs `research/agy/locked_bun.sh --check-only` (20/20), verifies bit-identical `U32` checksums across `gcc-10 -O2 -ffp-contract=off`, `gcc-10 -O3 -march=native -ffp-contract=off`, and Proven-24 `bend5k_o2 -O2`, and writes `proven24_train20_results.json`.
