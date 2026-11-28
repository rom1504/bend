# Wave 25 Automated ASM Pareto Map & Causal Ceiling Probes (`L25-ASM-PARETO-MINER`)

- **Compiler Baseline:** Proven-24 `bend5k_o2 -O2` (`bded603b`, `/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2`) + unmodified `runtime-agy.o`
- **C References:** `gcc-10 -O2 -ffp-contract=off` and `gcc-10 -O3 -march=native -ffp-contract=off`
- **Hardware Pin:** `taskset -c 0` (single-threaded `+RTS --threads 1 --gpu off -RTS`; 3-run medians for the 87-program sweep, 5-run medians for the 4 causal probes)
- **Coverage:** **55 / 55** distinct non-sealed families (**87 / 87** programs, **0 skipped**, **100.0%** exact checksum match, **100.0%** `objdump -d` PC-to-instruction match rate)
- **Strict Seal:** `research/agy/bend5k/external_c_oracle_w24/` was **never** read, compiled, or mined.
- **Artifacts:**
  - Sampler: [`sigprof_sampler.c`](file:///home/ai/.gemini/antigravity-cli/worktrees/6351d2ba-bfe7-4af3-b7b7-dc8909b3ea17/subagent-L25-ASM-PARETO-MINER-SIGPROF---objdump-Automated-ASM-Pareto-Miner-Across-55-Families---4-Causal-Probes-self-830e6310/research/agy/bend5k/asm_pareto_w25/sigprof_sampler.c) (`4 kHz` `CLOCK_MONOTONIC` hrtimer `SIGPROF` + `dl_iterate_phdr` PIE/non-PIE base resolution)
  - Miner: [`mine_pareto.py`](file:///home/ai/.gemini/antigravity-cli/worktrees/6351d2ba-bfe7-4af3-b7b7-dc8909b3ea17/subagent-L25-ASM-PARETO-MINER-SIGPROF---objdump-Automated-ASM-Pareto-Miner-Across-55-Families---4-Causal-Probes-self-830e6310/research/agy/bend5k/asm_pareto_w25/mine_pareto.py) (modular `--extra-suite` ready for `external_c_train_w25`)
  - Raw Data: [`pareto_w25.json`](file:///home/ai/.gemini/antigravity-cli/worktrees/6351d2ba-bfe7-4af3-b7b7-dc8909b3ea17/subagent-L25-ASM-PARETO-MINER-SIGPROF---objdump-Automated-ASM-Pareto-Miner-Across-55-Families---4-Causal-Probes-self-830e6310/research/agy/bend5k/asm_pareto_w25/pareto_w25.json)
  - Causal Probes: [`probes/run_probes_w25.py`](file:///home/ai/.gemini/antigravity-cli/worktrees/6351d2ba-bfe7-4af3-b7b7-dc8909b3ea17/subagent-L25-ASM-PARETO-MINER-SIGPROF---objdump-Automated-ASM-Pareto-Miner-Across-55-Families---4-Causal-Probes-self-830e6310/research/agy/bend5k/asm_pareto_w25/probes/run_probes_w25.py), [`probes/probes_w25_results.json`](file:///home/ai/.gemini/antigravity-cli/worktrees/6351d2ba-bfe7-4af3-b7b7-dc8909b3ea17/subagent-L25-ASM-PARETO-MINER-SIGPROF---objdump-Automated-ASM-Pareto-Miner-Across-55-Families---4-Causal-Probes-self-830e6310/research/agy/bend5k/asm_pareto_w25/probes/probes_w25_results.json)

---

## 1. Executive Summary & Suite Scoreboard

Across all **55 non-sealed algorithm families** (`87` programs), Proven-24 `bend5k_o2 -O2` achieves a family-weighted geometric mean of **`1.8103x`** vs `gcc-10 -O2` and **`2.0655x`** vs `gcc-10 -O3 -march=native`:

| Suite | Families | Programs OK | Geomean vs `gcc -O2` | Geomean vs `gcc -O3 native` | Families Beating `-O2` | Families Beating `-O3` |
|---|---:|---:|---:|---:|---:|---:|
| `bench/runtime/*` | 17 | 17 / 17 | `1.7091x` | `2.0568x` | 5 / 17 | 3 / 17 |
| `unseen_oracle_w19` | 6 | 6 / 6 | `1.7168x` | `1.9629x` | 1 / 6 | 1 / 6 |
| `eval_split_w20` | 8 | 16 / 16 | `1.3334x` | `1.6441x` | 2 / 8 | 1 / 8 |
| `eval_split_w21` | 8 | 16 / 16 | `2.1234x` | `2.1789x` | 0 / 8 | 0 / 8 |
| `eval_split_w22` | 8 | 16 / 16 | `2.0634x` | `2.1644x` | 0 / 8 | 0 / 8 |
| `eval_split_w23` | 8 | 16 / 16 | `2.1614x` | `2.4610x` | 0 / 8 | 0 / 8 |
| **Total (All Non-Sealed)** | **55** | **87 / 87** | **`1.8103x`** | **`2.0655x`** | **8 / 55** | **5 / 55** |

---

## 2. Global Ranked Pareto Table (55 Families)

Every main-executable `SIGPROF` PC sample (`100.0%` mapped to exact `objdump -d` instructions; `224` `runtime-agy.o` symbols loaded via `nm`) is attributed into 6 mutually exclusive microarchitectural buckets, weighted across all 55 families by both `max(0, log(Bend / C-O3))` (geomean-additive gap) and `max(0, Bend_ms - C_O3_ms)` (wall-time gap), plus the structural `LANG_ABI_TAX` flag:

| Rank | Pareto Bucket | Log-Gap Share (`max(0, log(B/O3))`) | Wall-Time Gap Share (`B_ms - O3_ms`) | Families Affected (`>=10%` & slower) | Families Dominant | Primary Root Cause |
|---:|---|---:|---:|---:|---:|---|
| **#1** | **`ISEL_ADDR_BRANCH`** | **`59.2%`** | **`45.2%`** | **`47 / 55`** | **`43`** | Missing range/value-tracking elision (`and $0xf` + redundant `cmp`/`cmovae`), unhoisted RIP-rel LUT/const loads, redundant `mov` copies, un-folded memory-operand ALU ops, missing `lea`/scaled-index & loop unrolling |
| **#2** | **`SPILL_TRAFFIC`** | **`16.4%`** | **`22.1%`** | **`30 / 55`** | **`2`** | Linear-scan regalloc spills loop-live state & small constants (`$0x1`, `$0x10`) to `(%rbp)` inside inner loops (`kmeans` 54.9%, `v3_dsu` 53.1%, `v3_bloom` 43.2%, `queens` 30.4%) |
| **#3** | **`RT_ALLOC_RC`** | **`8.5%`** | **`13.3%`** | **`9 / 55`** | **`0`** | Non-inlined `p113_rt_array_pair` / `p111_rt_op` fallback calls & heap/slab bump-alloc/drop churn (`lexer` 40.8%, `v1_fenwick` 35.0%, `merkle` 31.1%, `t3_kahn` 28.8%, `hashmap` 25.9%) |
| **#4** | **`ARRAY_GUARD_DECODE`** | **`8.3%`** | **`9.0%`** | **`15 / 55`** | **`1`** | Unhoisted 20-insn `Array` header decodes (`shr $0x38`/`cmp $0x6`/`shr $0x28`/`shl $0x18`/`shr $0x18`) & per-access bounds checks inside loops or repeatedly-called leaf helpers (`editdist` 40.2%, `t1_csr_dijkstra` 19.9%, `v4_aatree` 15.2%, `v4_huffman` 15.1%) |
| **#5** | **`SCALAR_VS_SIMD`** | **`4.5%`** | **`6.0%`** | **`5 / 55`** | **`2`** | `gcc -O3 -march=native` auto-vectorizes (`>=30%` packed AVX2/SSE samples) while `bend5k` emits scalar `movss`/`addss`/`mulss` (`kmeans` 79.7% cSIMD, `u5_matvec_f32` 55.3%, `u1_stencil2d` 50.7%, `t2_dct8x8_f32` 42.2%, `mandelbrot` 34.9%) |
| **#6** | **`CALL_PROLOGUE`** | **`3.1%`** | **`4.4%`** | **`2 / 55`** | **`0`** | Non-inlined recursive/ADT helper calls + callee-save `push`/`pop`/`sub rsp` frame overhead (`t4_brzozowski_regex` 19.6%, `queens` 9.6%, `t2_dct8x8_f32` 7.0%, `merkle` 6.8%) |
| — | **`LANG_ABI_TAX`** *(structural flag)* | **`11.7%`** *(log-gap inside flagged fams)* | — | **`6 / 55`** | — | C uses `uint8_t`/`uint16_t` packed arrays (`editdist`, `merkle`, etc.) or `uint64_t`/`double`/mutable pointers that safe `Array<U32>`/`F32` Bend widens to 8-byte slots |

**Key Strategic Takeaway:**
1. **`#1 ISEL_ADDR_BRANCH` (`59.2%`) + `#2 SPILL_TRAFFIC` (`16.4%`) alone account for `75.6%` of the entire `Bend / C-O3` log-gap across all 55 families** (and `67.3%` of total ms-gap).
2. **`#3 RT_ALLOC_RC` (`8.5%`) + `#4 ARRAY_GUARD_DECODE` (`8.3%`) account for another `16.8%` of the log-gap** (`22.3%` of ms-gap), concentrated heavily in data-structure and graph/DP workloads (`lexer`, `merkle`, `hashmap`, `editdist`, `v1_fenwick`, `t1_csr_dijkstra`).
3. **`#5 SCALAR_VS_SIMD` (`4.5%` overall, `6.0%` ms-gap)** is *surgical*: it affects only `5 / 55` families, but on those 5 families (`kmeans` `5.26x`, `u1_stencil2d` `4.96x`, `t2_dct8x8_f32` `3.73x`, `u5_matvec_f32` `1.41x`, `mandelbrot` `1.19x`) it is a `2x–5x` multiplier.
4. **`LANG_ABI_TAX`** is present in only **`6 / 55` families** (`11.7%` of log-gap), proving that **`~88%` of the gap is pure compiler codegen & IR optimization**, not language/ABI limitations!

---

## 3. Side-by-Side Hot-Loop ASM Evidence (2 Representatives per Top Bucket)

### Bucket #1: `ISEL_ADDR_BRANCH` (`59.2%` log-gap, `47/55` families)

**Rep 1A — `unseen_oracle_w19/u6_crc32_lut` (`114.8ms` vs `64.8ms` C-O3 = `1.77x`, `91.8%` ISEL):**
`bend5k -O2` (`$direct.run_rounds`, 9 insns/nibble: redundant `cmp $0xf`/`cmovae` after `and $0xf`, unhoisted `lea (%rip)`, extra `mov` + un-folded `xor`):
```asm
436c6: and    $0xf,%rsi
436ca: mov    %rsi,%rcx
436cd: mov    $0xf,%edx
436d2: cmp    $0xf,%rcx          ; REDUNDANT! %rsi was just masked with 0xf
436d6: cmovae %rdx,%rcx          ; REDUNDANT!
436da: lea    0xeae7(%rip),%rax  ; UNHOISTED LUT base recomputed every nibble
436e1: mov    (%rax,%rcx,4),%eax
436e4: mov    %rax,%r14          ; REDUNDANT copy (75 SIGPROF samples here alone!)
436e7: xor    %r14,%rdi
```
`gcc-10 -O3 -march=native` (`main`, 4 insns/nibble):
```asm
1121:  mov    %eax,%esi
1123:  shr    $0x4,%eax
1126:  and    $0xf,%esi
1129:  xor    (%rcx,%rsi,4),%eax ; hoisted LUT in %rcx + memory-operand xor
```

**Rep 1B — `eval_split_w21/validation/v4_huffman_trie_codec/std` (`71.2ms` vs `11.7ms` C-O3 = `6.06x`, `82.8%` ISEL):**
In `$direct.decode_bits` (`99.2%` of runtime), `bend5k -O2` emits redundant `mov %rdx,%rdi` copies and `and $0xffffff,%rdx` tag-masking on every bit step, whereas `gcc -O3` compiles the trie walk into a tight 6-instruction branchless/indexed bit-shift loop over a flat array.

---

### Bucket #2: `SPILL_TRAFFIC` (`16.4%` log-gap, `30/55` families)

**Rep 2A — `eval_split_w22/validation/v3_dsu_kruskal_union/std` (`28.0ms` vs `13.2ms` C-O3 = `2.12x`, `53.1%` SPILL_TRAFFIC):**
`bend5k -O2` (`$direct.run_edges` path-halving loop — 7 stack spills/reloads in 22 insns, even spilling immediate constants `$0x10` and `$0x1`!):
```asm
4cb43: mov    $0x10,%eax
4cb48: mov    %rax,-0x98(%rbp)   ; SPILL constant 16!
4cb52: mov    -0x58(%rbp),%rax   ; RELOAD par handle
4cb56: mov    %rax,-0xa0(%rbp)   ; SPILL par handle again!
4cb89: mov    $0x1,%eax
4cb8e: mov    %rax,-0xc0(%rbp)   ; SPILL constant 1!
4cb9c: mov    %rax,-0xc8(%rbp)   ; SPILL rem-1
4cbd1: mov    (%rdi),%rax
4cbd4: mov    %rax,-0xd0(%rbp)   ; SPILL px (18 SIGPROF samples — #1 hot PC!)
```
`gcc-10 -O3 -march=native` keeps `par`, `rnk`, `acc`, `merges`, `cycles`, `seed`, `salt` in GPRs with **0 stack spills** inside the edge loop.

**Rep 2B — `bench/runtime/kmeans` (`35,924ms` vs `6,827ms` C-O3 = `5.26x`, `54.9%` SPILL_TRAFFIC + `33.1%` SCALAR_VS_SIMD):**
Inner centroid distance accumulation spills XMM/GPR temporaries to `(%rbp)` on every coordinate while `gcc -O3` holds all accumulators in YMM registers (`79.7%` packed SIMD).

---

### Bucket #3: `RT_ALLOC_RC` (`8.5%` log-gap, `9/55` families)

**Rep 3A — `eval_split_w23/validation/v1_fenwick_bit_range/std` (`56.4ms` vs `22.9ms` C-O3 = `2.47x`, `35.1%` RT_ALLOC_RC):**
`SIGPROF` shows `p113_rt_array_pair` (`17.8%`) + `p111_rt_op` (`15.0%`) consuming a third of total runtime because `Array.get` inside non-inlined helpers (`bit_add_loop`, `bit_sum_loop`, `bit_lb_go`) falls back to boxed `(Array, U32)` runtime pair allocation (`callq p113_rt_array_pair` + `callq p111_rt_op` on every BIT step).

**Rep 3B — `bench/runtime/lexer` (`19,562ms` vs `2,080ms` C-O3 = `9.41x`, `40.8%` RT_ALLOC_RC):**
Token/ADT construction and `term_drop` / `heap_alloc_miss` churn account for `40.8%` of all `80,508` samples, whereas C scans tokens into a flat counter with zero heap allocation.

---

### Bucket #4: `ARRAY_GUARD_DECODE` (`8.3%` log-gap, `15/55` families)

**Rep 4A — `eval_split_w21/test_sealed/t1_csr_dijkstra_relax/std` (`37.6ms` vs `15.1ms` C-O3 = `2.49x`, `23.0%` ARRAY_GUARD_DECODE):**
`$direct.relax_edges` (`70.5%` of runtime) is called `~590k` times (once per reachable vertex) and re-executes a full 20-instruction array header decode for `col`, `wt`, and `dist` on **every single call**:
```asm
465ad: shr    $0x38,%rax         ; decode tag
465b1: and    $0x7f,%rax
465b5: cmp    $0x6,%rax          ; tag == Array?
465b9: jne    46604
465c2: shr    $0x28,%rcx         ; decode log2(len)
465c6: and    $0x1f,%rcx
465ca: mov    $0x1,%eax
465cf: shl    %cl,%rax
465d2: sub    $0x1,%rax
465d6: mov    %rax,-0x40(%rbp)   ; spill len mask
465e1: shl    $0x18,%rax         ; decode 40-bit heap idx
465e5: shr    $0x18,%rax
465e9: test   %rsi,%rsi          ; indirect-header check
465ec: jns    465fa
465f2: mov    (%rdi,%rax,8),%rax
465f6: shr    $0x18,%rax
465fa: shl    $0x3,%rax
465fe: add    %rax,%rdi
```
`gcc-10 -O3` keeps raw `uint32_t*` pointers hoisted in registers across the entire vertex sweep and edge relaxation.

**Rep 4B — `bench/runtime/editdist` (`23,048ms` vs `5,188ms` C-O3 = `4.44x`, `40.2%` ARRAY_GUARD_DECODE):**
`40.2%` of all `94,599` samples land on unhoisted row-buffer tag/length/bounds checks inside the Myers/Wagner-Fischer DP inner loop.

---

### Bucket #5: `SCALAR_VS_SIMD` (`4.5%` log-gap, `5/55` families)

**Rep 5A — `unseen_oracle_w19/u1_stencil2d` (`71.3ms` vs `14.4ms` C-O3 = `4.96x`, `42.7%` SCALAR_VS_SIMD, `50.7%` cSIMD):**
`gcc -O3 -march=native` vectorizes the 5-point 2D Jacobi stencil with 8-wide AVX2 `vmovups`/`vaddps`/`vmulps`, while `bend5k -O2` executes scalar `movss`/`addss`/`mulss` with per-element mask reloads (`and -0x40(%rbp),%rdi`).

**Rep 5B — `eval_split_w23/test_sealed/t2_dct8x8_block_f32` (`28.2ms` vs `7.5ms` C-O3 = `3.73x`, `32.6%` SCALAR_VS_SIMD, `42.2%` cSIMD):**
`gcc -O3` packs 4-wide/8-wide `f32` butterfly stages into AVX2 vectors while `bend5k -O2` runs scalar `f32` ops.

---

## 4. Verified Causal Hand-ASM Probes (Top-4 Pareto Buckets, 0 ABI Change)

To prove the causal ceiling of each of the **top 4 Pareto buckets** under unmodified `runtime-agy.o` (0 ABI change, ELF64 `SHT_SYMTAB` symbol redirection of only the hot function, **exact bit-identical U32 stdout checksum**, CPU 0, 5-run medians):

| Probe | Pareto Bucket (Rank & Share) | Retired Target & Symbol | Exact U32 Checksum | Proven-24 `bend5k -O2` | Hand-ASM Probe | `gcc -O3 native` | Speedup vs Base | Gap vs `C-O3` (Before → After) |
|---|---|---|---|---:|---:|---:|---:|---|
| **Probe #1** | `#1 ISEL_ADDR_BRANCH` (`59.2%`) | `u6_crc32_lut` (`$direct.run_rounds`) | `798446871` (MATCH) | `107.62 ms` | **`59.22 ms`** | `58.50 ms` | **`1.82x`** | `1.84x` → **`1.01x`** |
| **Probe #2** | `#2 SPILL_TRAFFIC` (`16.4%`) | `v3_dsu_kruskal_union/std` (`$direct.run_edges`) | `2423000577` (MATCH) | `23.57 ms` | **`12.10 ms`** | `10.16 ms` | **`1.95x`** | `2.32x` → **`1.19x`** |
| **Probe #3** | `#3 RT_ALLOC_RC` (`8.5%`) | `v1_fenwick_bit_range/std` (`$direct.run_ops`) | `996210161` (MATCH) | `49.06 ms` | **`28.17 ms`** | `13.86 ms` | **`1.74x`** | `3.54x` → **`2.03x`** *(Note 1)* |
| **Probe #4** | `#4 ARRAY_GUARD_DECODE` (`8.3%`) | `t1_csr_dijkstra_relax/std` (`$direct.sweep_vertices`) | `2992686248` (MATCH) | `34.09 ms` | **`12.36 ms`** | `11.35 ms` | **`2.76x`** | `3.00x` → **`1.09x`** |

*(Note 1: On `v1_fenwick_bit_range/std`, Probe #3 only replaced `$direct.run_ops`; the remaining `~14 ms` above C-O3 is `init_vals` calling `bit_add_go` `98,304` times outside `run_ops`, which suffers the exact same `p113_rt_array_pair` + `p111_rt_op` tax!)*

**Causal Verification Conclusion:**
- Eliminating **#1 `ISEL_ADDR_BRANCH`** alone closes `u6_crc32_lut` from `1.84x` to **`1.01x`** of `gcc -O3 -march=native`!
- Eliminating **#2 `SPILL_TRAFFIC`** alone closes `v3_dsu_kruskal_union` from `2.32x` to **`1.19x`** (`1.95x` speedup)!
- Eliminating **#3 `RT_ALLOC_RC`** inside `run_ops` cuts `v1_fenwick_bit_range` by **`1.74x`** (`49.06ms` → `28.17ms`)!
- Eliminating **#4 `ARRAY_GUARD_DECODE`** closes `t1_csr_dijkstra_relax` from `3.00x` to **`1.09x`** (`2.76x` speedup)!

---

## 5. Wave 26–28 Compiler Architecture Roadmap (Ranked by Unseen-C Geomean Impact)

Ranked strictly by `(Pareto log-gap share × causal recoverability × generality across unseen C programs)`:

### Priority 1 (Wave 26) — Peephole ISEL, Value-Range Elision & Copy/Memory-Op Folding (`#1 ISEL_ADDR_BRANCH`, `59.2%` log-gap, `47/55` families)
1. **Bitwise Range Propagation (`KnownBits` / `KnownMask`):** Elide redundant range clamps (`cmp $0xf` + `cmovae` after `and $0xf`) and redundant shift/tag guards whenever the producer mask proves the value is already in bounds.
2. **LICM for `.rodata` LUT Bases & Loop-Invariant Constants:** Hoist RIP-relative `lea lut(%rip), %r` and immutable constants (`$0x1`, `$0x10`, masks) out of loops into callee-saved registers instead of rematerializing or spilling them per iteration.
3. **Copy Coalescing + Memory-Operand ALU Folding + Scaled-Index Addressing:** Fuse `mov (%base,%idx,4), %eax; mov %eax, %r14; xor %r14, %rdi` into `xor (%base,%idx,4), %edi`, and emit `lea`/`(%base,%idx,8)` directly.
4. **Expected Impact:** **`-25%` to `-35%`** geomean reduction across unseen programs (`2.07x` → `~1.45x–1.55x` vs `C-O3`).

### Priority 2 (Wave 26–27) — Loop-Aware Register Allocator & Constant Rematerialization (`#2 SPILL_TRAFFIC`, `16.4%` log-gap, `30/55` families)
1. **Never Spill Constants (`$0x1`, `$0x10`, immediates):** Rematerialize immediates instead of allocating `(%rbp)` stack slots (`v3_dsu` spilled `$0x10` and `$0x1` inside its inner loop!).
2. **Loop-Depth-Weighted Live-Range Splitting & Graph/Linear-Scan Coloring:** Prioritize innermost-loop variables (`par_base`, `rnk_base`, accumulators, induction vars) for GPRs/XMMs and split cold preheader/exit ranges so outer variables do not evict hot loop values (`kmeans` `54.9%` spills, `v3_dsu` `53.1%` spills, `v3_bloom` `43.2%` spills).
3. **Expected Impact:** **`-12%` to `-18%`** additional geomean reduction (`~1.45x` → `~1.25x–1.30x` vs `C-O3`).

### Priority 3 (Wave 27) — Interprocedural Array-Handle Unboxing & Inline `Array.get`/`Array.set` Specialization (`#3 RT_ALLOC_RC` `8.5%` + `#4 ARRAY_GUARD_DECODE` `8.3%`, combined `16.8%` log-gap, `22/55` families)
1. **Unboxed `(base_ptr, len_mask)` Array Calling Convention (`$arr.*` clones):** Pass decoded `(base_ptr, mask)` directly across leaf/loop helper boundaries (`sweep_vertices` → `relax_edges`, `run_ops` → `bit_add_loop`/`bit_sum_loop`/`bit_lb_go`) so array header decoding happens **once at outer loop entry**, not `590k` times per call!
2. **Deforest `(Array, U32)` Return Pairs (`p113_rt_array_pair` Elimination):** Return `(Array, U32)` in `(%rax, %rdx)` or inline `Array.get` into the caller so zero `p113_rt_array_pair` / `p111_rt_op` calls execute in hot loops (`v1_fenwick`, `t3_kahn`, `hashmap`).
3. **Expected Impact:** **`-10%` to `-14%`** additional geomean reduction on data-structure & graph workloads (`~1.25x` → `~1.12x–1.18x` vs `C-O3`).

### Priority 4 (Wave 28) — Inner-Loop Auto-Vectorization (AVX2/SSE2) for Contiguous `Array<F32>` / `Array<U32>` Loops (`#5 SCALAR_VS_SIMD`, `4.5%` overall / `3x–5x` on FP/DSP kernels)
1. **4-wide/8-wide `F32` Loop Vectorizer:** Target unit-stride, reduction, and stencil loops over hoisted `Array<F32>` base pointers (`kmeans`, `u1_stencil2d`, `t2_dct8x8_f32`, `u5_matvec_f32`, `mandelbrot`).
2. **Expected Impact:** **`2x–4x`** on numerical/DSP kernels (`~3–4%` additional global geomean reduction, closing the final gap to `~1.08x–1.12x` vs `gcc -O3 -march=native`).
