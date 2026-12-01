# Wave 27 Track 1: Deterministic `c2bend.py` 520-Kernel Differential Fuzzer & ASM N-Gram Miner Report

- **Timestamp (UTC):** `2026-12-01T07:55:00.803680+00:00`
- **Compiler Under Test:** `/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2` (Proven-26)
- **CPU Pin:** `taskset -c 0` (3 timed runs after 1 warmup)
- **Corpus Size:** **520** deterministic `(C, Bend)` kernel pairs (0 LLM tokens per program, **520/520** `0 @unsafe`)
- **Upstream Typechecker Spot-Check (`locked_bun.sh --check-only`):** **20/20 PASS**
- **Total Campaign Wall Time:** `540.6s`

---

## 1. Executive Summary & Soundness Fuzzing Results

### Differential Soundness (`C-O2 == C-O3-native == Bend-O0 == Bend-O2`)

| Status | Count | Notes |
|---|---:|---|
| `PASS` | 520 | Bit-identical 4-way U32 checksum match |

> [!NOTE]
> **520 / 520 PASS (0 soundness bugs)!** Every single kernel matched bit-for-bit across `gcc-10 -O2`, `gcc-10 -O3 -march=native`, `bend5k_o2 -O0`, and `bend5k_o2 -O2`.

### Overall Performance Distribution (`Bend-O2` vs `gcc-10`)

| Baseline | N | Geomean | Median | P75 | P90 | Min | Max | `<=1x` | `<=2x` | `<=3x` | `>5x` | `>10x` |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| **vs `C -O2`** | 520 | **2.1175x** | 1.8228x | 3.4732x | 4.6346x | 0.818x | 8.4001x | 2 | 294 | 361 | 32 | 0 |
| **vs `C -O3 -march=native`** | 520 | **2.3232x** | 2.1192x | 3.8752x | 4.8589x | 0.6036x | 13.8884x | 3 | 245 | 322 | 45 | 3 |

---

## 2. Breakdown by Corpus Family, Category & Stress Dimension

### By Family (`Bend-O2 / C-O3-native`)

| Family | N | Geomean vs C-O2 | Geomean vs C-O3 | Median vs C-O3 | P90 vs C-O3 | Max vs C-O3 | `<=2x` (vs O3) | `>5x` (vs O3) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| `A_tsvc` | 120 | 1.8056x | **2.5872x** | 2.8445x | 4.9243x | 13.8884x | 41 | 11 |
| `B_bit_crypto` | 90 | 1.3247x | **1.3417x** | 1.2262x | 1.9164x | 3.0386x | 82 | 0 |
| `C_parametric` | 310 | 2.5808x | **2.6135x** | 2.8943x | 5.0382x | 7.4546x | 122 | 34 |

### By TSVC & Bit/Crypto Subcategory (`Bend-O2 / C-O3-native`)

| Subcategory | N | Geomean | Median | P90 | Max |
|---|---:|---:|---:|---:|---:|
| `licm_cse_sr` | 15 | **4.0912x** | 3.3587x | 10.7938x | 13.8884x |
| `stencil_2d` | 18 | **3.3764x** | 4.1739x | 5.2972x | 5.9196x |
| `fusion` | 2 | **3.3531x** | 3.3566x | 3.4781x | 3.5085x |
| `unit_stride` | 16 | **3.206x** | 3.2441x | 3.9428x | 4.3096x |
| `strided` | 12 | **2.4521x** | 2.9169x | 3.6955x | 6.8312x |
| `conditional` | 16 | **2.341x** | 2.1665x | 3.6525x | 4.2614x |
| `recurrence` | 12 | **2.0998x** | 2.0562x | 3.0284x | 3.2629x |
| `reduction` | 19 | **1.8305x** | 1.4571x | 3.0723x | 7.1571x |
| `indirect` | 10 | **1.6842x** | 1.707x | 2.1158x | 2.2738x |
| `branchless` | 12 | **1.5241x** | 1.4947x | 2.5081x | 2.5748x |
| `bit_idiom` | 14 | **1.5029x** | 1.488x | 2.1014x | 2.4796x |
| `crypto_arx` | 20 | **1.4037x** | 1.3079x | 1.8744x | 3.0386x |
| `bitfield` | 5 | **1.2593x** | 1.1778x | 1.4729x | 1.5609x |
| `rotate` | 16 | **1.2422x** | 1.1784x | 1.5122x | 1.9127x |
| `div_mod` | 23 | **1.205x** | 1.1735x | 1.3772x | 1.5358x |

### By Data Type & Parametric Sweep Dimensions (`Bend-O2 / C-O3-native`)

| Dimension | Bucket | N | Geomean | Median | P90 |
|---|---|---:|---:|---:|---:|
| `dtype` | `f32` | 135 | **2.256x** | 2.0329x | 5.0111x |
| `dtype` | `mixed` | 30 | **2.662x** | 2.6879x | 4.0523x |
| `dtype` | `u32` | 355 | **2.3225x** | 2.0982x | 4.8567x |
| `by_reg_pressure` | `r2` | 44 | **1.6735x** | 1.5042x | 2.8022x |
| `by_reg_pressure` | `r3` | 45 | **1.776x** | 1.6716x | 3.3094x |
| `by_reg_pressure` | `r4` | 45 | **1.8829x** | 1.8948x | 3.4269x |
| `by_reg_pressure` | `r6` | 44 | **1.9586x** | 1.8956x | 3.1524x |
| `by_reg_pressure` | `r8` | 44 | **4.2435x** | 4.4075x | 5.8422x |
| `by_reg_pressure` | `r10` | 44 | **4.3981x** | 4.4058x | 5.2048x |
| `by_reg_pressure` | `r12` | 44 | **4.1374x** | 4.2152x | 4.8569x |
| `by_branch_mode` | `if1` | 62 | **2.554x** | 3.0802x | 4.6468x |
| `by_branch_mode` | `if_else` | 62 | **2.5534x** | 2.954x | 4.6745x |
| `by_branch_mode` | `nested_if` | 62 | **2.5436x** | 2.6049x | 4.6778x |
| `by_branch_mode` | `none` | 62 | **2.8121x** | 3.2999x | 5.8435x |
| `by_branch_mode` | `tern_chain` | 62 | **2.6139x** | 2.7934x | 4.9782x |
| `by_helper_mode` | `bool_pred` | 61 | **2.4312x** | 2.0819x | 4.7905x |
| `by_helper_mode` | `leaf_scalar` | 65 | **2.3839x** | 2.0432x | 4.6895x |
| `by_helper_mode` | `nested_helper` | 60 | **2.1639x** | 1.8513x | 4.3359x |
| `by_helper_mode` | `none` | 64 | **2.4357x** | 2.1573x | 4.74x |
| `by_helper_mode` | `struct_pair` | 60 | **4.0461x** | 4.2174x | 5.8223x |
| `by_access_mode` | `affine` | 63 | **2.5982x** | 3.225x | 4.8378x |
| `by_access_mode` | `gather` | 63 | **2.7258x** | 3.3177x | 5.6493x |
| `by_access_mode` | `strided2` | 63 | **2.6828x** | 3.3334x | 4.783x |
| `by_access_mode` | `unit` | 62 | **2.4041x** | 1.9779x | 5.0301x |
| `by_access_mode` | `window` | 59 | **2.6694x** | 2.7511x | 5.0346x |

---

## 3. Top-15 Missing x86-64 Codegen Idioms / Peepholes / Passes (Ranked for Wave 28)

Ranked by `Impact Score = freq * log2(geomean_ratio_vs_c_o3)` across all verified kernels, backed by automated `objdump -d` hot-loop n-gram diffing on the top-100 slowest kernels.

| Rank | Idiom / Missing Pass | Freq (N / %) | Geomean (vs C-O3) | Median | P90 | Impact Score | Top Exemplar |
|---:|---|---:|---:|---:|---:|---:|---|
| **1** | **Non-Inlined Array.get / Array.set / CPS Continuation Calls in Hot Loop** | 404 (77.7%) | **2.4856x** | 2.582x | 4.9045x | **530.69** | `tsvc_111_f32_div_var (10.4154x)` |
| **2** | **Loop-Carried State / Multi-Return Struct Unboxing (SROA)** | 201 (38.7%) | **3.4972x** | 3.981x | 5.4728x | **363.05** | `gen_094_1d_u32 (7.4546x)` |
| **3** | **Branchless Conditional Move (`cmov*` / `set*` vs Conditional Branches)** | 214 (41.2%) | **2.4815x** | 2.554x | 4.6808x | **280.6** | `gen_094_1d_u32 (7.4546x)` |
| **4** | **Register Coalescing & Redundant `mov` Elimination** | 100 (19.2%) | **5.1294x** | 4.923x | 6.0047x | **235.88** | `tsvc_100_licm_div_u32 (13.8884x)` |
| **5** | **Leaf / Predicate / Nested Helper Function Inlining** | 186 (35.8%) | **2.3255x** | 2.015x | 4.5805x | **226.46** | `gen_305_1d_u32 (5.89x)` |
| **6** | **Register Allocator Stack Spills to (%rbp)/(%rsp) in Hot Loop** | 90 (17.3%) | **5.0935x** | 4.895x | 5.9563x | **211.38** | `tsvc_109_horner4_f32 (11.0461x)` |
| **7** | **F32 Scalar SSE Codegen (Unboxed XMM, `maxss`/`minss`/`andps` fabsf)** | 165 (31.7%) | **2.3249x** | 2.17x | 4.8939x | **200.83** | `tsvc_109_horner4_f32 (11.0461x)` |
| **8** | **Loop Unrolling & Multi-Accumulator ILP (2x/4x Unroll)** | 77 (14.8%) | **5.1874x** | 4.979x | 6.0305x | **182.88** | `tsvc_100_licm_div_u32 (13.8884x)` |
| **9** | **Indirect Gather/Scatter Array Tree Traversal Overhead** | 73 (14.0%) | **2.5518x** | 2.274x | 5.478x | **98.66** | `gen_094_1d_u32 (7.4546x)` |
| **10** | **Auto-Vectorization (AVX2/SSE2 SIMD: vaddps/vpaddd/vpmulld/vpxor)** | 42 (8.1%) | **2.2483x** | 2.622x | 3.5951x | **49.09** | `tsvc_087_conv1d_5tap_f32 (4.0803x)` |
| **11** | **x86 SIB Addressing Mode & LEA Strength Reduction (`lea`/`add (%r,%i,4)`)** | 19 (3.7%) | **5.0187x** | 4.872x | 5.8753x | **44.22** | `gen_165_1d_u32 (6.5445x)` |
| **12** | **Loop-Invariant Code Motion (LICM) & Constant Hoisting** | 15 (2.9%) | **4.0912x** | 3.359x | 10.7938x | **30.49** | `tsvc_100_licm_div_u32 (13.8884x)` |
| **13** | **Division/Modulo by Constant (Software U32.divmod vs Magic Multiply-High)** | 27 (5.2%) | **1.5651x** | 1.193x | 4.2241x | **17.45** | `tsvc_100_licm_div_u32 (13.8884x)` |
| **14** | **Bitwise Rotate (`(x<<k)|(x>>(32-k))` -> `rol`/`ror`)** | 36 (6.9%) | **1.3295x** | 1.228x | 1.808x | **14.79** | `bit_079_rc4_prga_256 (3.0386x)` |
| **15** | **Hardware Bit Intrinsics (`popcnt`/`tzcnt`/`lzcnt`/`bswap`)** | 8 (1.5%) | **1.6494x** | 1.66x | 2.0144x | **5.78** | `bit_003_ctz_builtin (2.1666x)` |

### Side-by-Side Hot-Loop ASM Evidence (Top-8 Ranked Idioms)

#### #1: Non-Inlined Array.get / Array.set / CPS Continuation Calls in Hot Loop
- **Mechanism:** Linear Array.get/Array.set or CPS rd_k/step helpers remain `call`s or tree-dispatch overhead in hot loop.
- **Corpus impact:** 404 kernels (77.7%), geomean **2.4856x**, median **2.582x** vs `gcc -O3 -march=native`.
- **Exemplar:** `tsvc_111_f32_div_var` — `C-O3=2.222 ms` vs `Bend-O2=23.143 ms` (**10.4154x**; hot loop `5` vs `92` insns)
```asm
# gcc -O3 -march=native hot loop (first 10 insns):
  imul     $0x1000193,%eax,%eax
  add      $0x4,%rcx
  xor      -0x4(%rcx),%eax
  cmp      %rcx,%rdx
  jne      1403 <kernel+0x93>
# bend5k_o2 -O2 hot loop (first 10 insns):
  lea      0x1(%r8),%r14d
  mov      %r8,%rdi
  test     %r11,%r11
  je       450bb <$direct.loop_4+0x32b>
  mov      -0x48(%rbp),%rax
  and      %rax,%rdi
  lea      (%r11,%rdi,8),%rdi
  movss    (%rdi),%xmm2
  mov      %r8,%rdi
  mov      -0x50(%rbp),%rdx
```

#### #2: Loop-Carried State / Multi-Return Struct Unboxing (SROA)
- **Mechanism:** Loop state records (`St_*`) or `PairU32` structs cause boxing/heap/stack-copy traffic instead of staying in scalar registers.
- **Corpus impact:** 201 kernels (38.7%), geomean **3.4972x**, median **3.981x** vs `gcc -O3 -march=native`.
- **Exemplar:** `gen_094_1d_u32` — `C-O3=3.313 ms` vs `Bend-O2=24.697 ms` (**7.4546x**; hot loop `5` vs `215` insns)
```asm
# gcc -O3 -march=native hot loop (first 10 insns):
  imul     $0x1000193,%eax,%eax
  add      $0x4,%r11
  xor      -0x4(%r11),%eax
  cmp      %r11,%rdx
  jne      13e1 <kernel+0x101>
# bend5k_o2 -O2 hot loop (first 10 insns):
  mov      %rax,%r15
  mov      %r15,%rdx
  mov      %rdx,%rcx
  shr      $0x38,%rcx
  cmp      $0x2,%rcx
  jne      466ed <$direct.loop_12+0x69d>
  shl      $0x18,%rdx
  shr      $0x18,%rdx
  mov      $0x3108280,%eax
  cmp      %rax,%rdx
```

#### #3: Branchless Conditional Move (`cmov*` / `set*` vs Conditional Branches)
- **Mechanism:** gcc lowers ternary/min/max/clamp/short-if to branchless `cmov`; bend5k emits `je`/`jne` branches or helper calls.
- **Corpus impact:** 214 kernels (41.2%), geomean **2.4815x**, median **2.554x** vs `gcc -O3 -march=native`.
- **Exemplar:** `gen_094_1d_u32` — `C-O3=3.313 ms` vs `Bend-O2=24.697 ms` (**7.4546x**; hot loop `5` vs `215` insns)
```asm
# gcc -O3 -march=native hot loop (first 10 insns):
  imul     $0x1000193,%eax,%eax
  add      $0x4,%r11
  xor      -0x4(%r11),%eax
  cmp      %r11,%rdx
  jne      13e1 <kernel+0x101>
# bend5k_o2 -O2 hot loop (first 10 insns):
  mov      %rax,%r15
  mov      %r15,%rdx
  mov      %rdx,%rcx
  shr      $0x38,%rcx
  cmp      $0x2,%rcx
  jne      466ed <$direct.loop_12+0x69d>
  shl      $0x18,%rdx
  shr      $0x18,%rdx
  mov      $0x3108280,%eax
  cmp      %rax,%rdx
```

#### #4: Register Coalescing & Redundant `mov` Elimination
- **Mechanism:** Hot loop contains excessive register-to-register `mov` traffic (>=30% of loop insns) from SSA/phi/calling-convention copies.
- **Corpus impact:** 100 kernels (19.2%), geomean **5.1294x**, median **4.923x** vs `gcc -O3 -march=native`.
- **Exemplar:** `tsvc_100_licm_div_u32` — `C-O3=1.353 ms` vs `Bend-O2=18.791 ms` (**13.8884x**; hot loop `5` vs `24` insns)
```asm
# gcc -O3 -march=native hot loop (first 10 insns):
  imul     $0x1000193,%eax,%eax
  add      $0x4,%rcx
  xor      -0x4(%rcx),%eax
  cmp      %rcx,%rdx
  jne      131e <kernel+0x8e>
# bend5k_o2 -O2 hot loop (first 10 insns):
  lea      0x1(%r8),%r14d
  mov      %rbx,%rsi
  and      $0xf,%rsi
  add      $0x3,%esi
  mov      $0xf4240,%edi
  mov      %rdi,%rax
  mov      %rsi,%rcx
  mov      %rax,%rdx
  xor      %eax,%eax
  test     %rcx,%rcx
```

#### #5: Leaf / Predicate / Nested Helper Function Inlining
- **Mechanism:** Small pure helpers (`h_leaf`, `h_pred`, `h_outer`, `tern_*`) are not inlined into the hot loop body.
- **Corpus impact:** 186 kernels (35.8%), geomean **2.3255x**, median **2.015x** vs `gcc -O3 -march=native`.
- **Exemplar:** `gen_305_1d_u32` — `C-O3=2.945 ms` vs `Bend-O2=17.346 ms` (**5.89x**; hot loop `5` vs `189` insns)
```asm
# gcc -O3 -march=native hot loop (first 10 insns):
  imul     $0x1000193,%eax,%eax
  add      $0x4,%rbp
  xor      -0x4(%rbp),%eax
  cmp      %rdx,%rbp
  jne      13a8 <kernel+0x118>
# bend5k_o2 -O2 hot loop (first 10 insns):
  lea      0x1(%r8),%eax
  mov      %rax,-0x40(%rbp)
  mov      -0x48(%rbp),%rsi
  mov      -0x30(%rbp),%rdi
  mov      %rsp,%rdx
  mov      $0xa,%ecx
  push     %r8
  push     %r9
  push     %r10
  push     %r11
```

#### #6: Register Allocator Stack Spills to (%rbp)/(%rsp) in Hot Loop
- **Mechanism:** High live-register pressure or loop-state unpacking spills scalars to stack frame every iteration.
- **Corpus impact:** 90 kernels (17.3%), geomean **5.0935x**, median **4.895x** vs `gcc -O3 -march=native`.
- **Exemplar:** `tsvc_109_horner4_f32` — `C-O3=1.605 ms` vs `Bend-O2=17.729 ms` (**11.0461x**; hot loop `5` vs `52` insns)
```asm
# gcc -O3 -march=native hot loop (first 10 insns):
  imul     $0x1000193,%eax,%eax
  add      $0x4,%rdx
  xor      -0x4(%rdx),%eax
  cmp      %rdx,%rcx
  jne      1372 <kernel+0xa2>
# bend5k_o2 -O2 hot loop (first 10 insns):
  movss    (%rsi),%xmm0
  movss    %xmm0,(%rsp)
  movss    0x8(%rsi),%xmm0
  movss    %xmm0,0x4(%rsp)
  movss    0x10(%rsi),%xmm0
  movss    %xmm0,0x8(%rsp)
  movss    0x18(%rsi),%xmm0
  movss    %xmm0,0xc(%rsp)
  movss    0x20(%rsi),%xmm0
  movss    %xmm0,0x10(%rsp)
```

#### #7: F32 Scalar SSE Codegen (Unboxed XMM, `maxss`/`minss`/`andps` fabsf)
- **Mechanism:** F32 loops suffer extra XMM<->GPR bitcast moves, boxed float traffic, or branchy min/max/abs vs SSE `minss`/`maxss`/`andps`.
- **Corpus impact:** 165 kernels (31.7%), geomean **2.3249x**, median **2.17x** vs `gcc -O3 -march=native`.
- **Exemplar:** `tsvc_109_horner4_f32` — `C-O3=1.605 ms` vs `Bend-O2=17.729 ms` (**11.0461x**; hot loop `5` vs `52` insns)
```asm
# gcc -O3 -march=native hot loop (first 10 insns):
  imul     $0x1000193,%eax,%eax
  add      $0x4,%rdx
  xor      -0x4(%rdx),%eax
  cmp      %rdx,%rcx
  jne      1372 <kernel+0xa2>
# bend5k_o2 -O2 hot loop (first 10 insns):
  movss    (%rsi),%xmm0
  movss    %xmm0,(%rsp)
  movss    0x8(%rsi),%xmm0
  movss    %xmm0,0x4(%rsp)
  movss    0x10(%rsi),%xmm0
  movss    %xmm0,0x8(%rsp)
  movss    0x18(%rsi),%xmm0
  movss    %xmm0,0xc(%rsp)
  movss    0x20(%rsi),%xmm0
  movss    %xmm0,0x10(%rsp)
```

#### #8: Loop Unrolling & Multi-Accumulator ILP (2x/4x Unroll)
- **Mechanism:** gcc unrolls short loops 2x-8x to hide latency and amortize branch/counter overhead; bend5k runs 1x scalar.
- **Corpus impact:** 77 kernels (14.8%), geomean **5.1874x**, median **4.979x** vs `gcc -O3 -march=native`.
- **Exemplar:** `tsvc_100_licm_div_u32` — `C-O3=1.353 ms` vs `Bend-O2=18.791 ms` (**13.8884x**; hot loop `5` vs `24` insns)
```asm
# gcc -O3 -march=native hot loop (first 10 insns):
  imul     $0x1000193,%eax,%eax
  add      $0x4,%rcx
  xor      -0x4(%rcx),%eax
  cmp      %rcx,%rdx
  jne      131e <kernel+0x8e>
# bend5k_o2 -O2 hot loop (first 10 insns):
  lea      0x1(%r8),%r14d
  mov      %rbx,%rsi
  and      $0xf,%rsi
  add      $0x3,%esi
  mov      $0xf4240,%edi
  mov      %rdi,%rax
  mov      %rsi,%rcx
  mov      %rax,%rdx
  xor      %eax,%eax
  test     %rcx,%rcx
```

---

## 4. Hot-Loop ASM N-Gram Diff (Top-100 Slowest) & `SIGPROF` Attribution (Top-25)

- **Median Hot-Loop Static Size Ratio (`Bend-O2 / C-O3`):** `35.2x`
- **Top `gcc -O3` hot-loop mnemonics:** `xor` (260), `add` (224), `lea` (159), `mov` (157), `vmulss` (157), `vaddss` (132), `shl` (103), `jne` (79), `cmp` (78), `imul` (76)
- **Top `bend5k -O2` hot-loop mnemonics:** `mov` (7602), `movss` (1737), `xor` (677), `lea` (617), `shl` (606), `add` (573), `mulss` (555), `movd` (523), `addss` (453), `pop` (440)
- **Top `gcc -O3` hot-loop 2-grams:** `lea->xor` (105), `xor->mov` (98), `mov->shl` (96), `shl->add` (92), `add->xor` (84), `add->lea` (82), `cmp->jne` (77), `imul->add` (76)
- **Top `bend5k -O2` hot-loop 2-grams:** `mov->mov` (4298), `movss->movss` (1535), `xor->mov` (608), `mov->xor` (454), `movd->mulss` (361), `mov->shl` (352), `lea->mov` (326), `mov->add` (314)

### Top-25 Slowest Kernels (`Bend-O2` vs `C-O3-native`) + `SIGPROF` Hot Symbols

| # | Kernel | Family | C-O2 (ms) | C-O3 (ms) | Bend-O2 (ms) | vs C-O3 | Top `SIGPROF` Symbol(s) |
|---:|---|---|---:|---:|---:|---:|---|
| 1 | `tsvc_100_licm_div_u32` | `A_tsvc` | 2.237 | 1.353 | 18.791 | **13.8884x** | `$direct.loop_4` (99.7%), `term_drop` (0.3%) |
| 2 | `tsvc_109_horner4_f32` | `A_tsvc` | 4.356 | 1.605 | 17.729 | **11.0461x** | `$v8a.$direct.loop_4` (99.4%), `p111_rt_main` (0.3%) |
| 3 | `tsvc_111_f32_div_var` | `A_tsvc` | 5.279 | 2.222 | 23.143 | **10.4154x** | `$direct.loop_4` (73.2%), `p111_rt_op` (26.8%) |
| 4 | `gen_094_1d_u32` | `C_parametric` | 3.284 | 3.313 | 24.697 | **7.4546x** | `$direct.loop_12` (64.1%), `p111_rt_ctor` (17.9%) |
| 5 | `tsvc_052_s3113_maxabs_f32` | `A_tsvc` | 3.765 | 3.743 | 26.789 | **7.1571x** | `$direct.loop_5` (57.3%), `p111_rt_op` (42.2%) |
| 6 | `tsvc_110_f32_div_const` | `A_tsvc` | 2.995 | 1.398 | 9.565 | **6.8419x** | `$direct.loop_4` (100.0%) |
| 7 | `tsvc_038_ind_mul2_plus1_u32` | `A_tsvc` | 3.612 | 1.99 | 13.594 | **6.8312x** | `$direct.loop_4` (99.6%), `$direct.loop_2` (0.4%) |
| 8 | `gen_165_1d_u32` | `C_parametric` | 3.356 | 3.401 | 22.258 | **6.5445x** | `$direct.loop_14` (68.3%), `p111_rt_ctor` (13.7%) |
| 9 | `gen_190_1d_u32` | `C_parametric` | 3.22 | 3.294 | 20.004 | **6.0729x** | `$direct.loop_9` (79.4%), `p111_rt_keep` (20.1%) |
| 10 | `gen_018_2d_tri_f32` | `C_parametric` | 3.934 | 3.769 | 22.716 | **6.0271x** | `$direct.loop_18` (68.6%), `p111_rt_ctor` (16.4%) |
| 11 | `gen_215_1d_u32` | `C_parametric` | 2.86 | 2.752 | 16.518 | **6.0022x** | `$direct.loop_16` (60.6%), `p111_rt_take` (17.7%) |
| 12 | `gen_040_1d_u32` | `C_parametric` | 2.675 | 2.687 | 15.991 | **5.9512x** | `$direct.loop_16` (55.9%), `p111_rt_take` (18.8%) |
| 13 | `tsvc_084_jacobi1d_f32` | `A_tsvc` | 10.315 | 2.946 | 17.439 | **5.9196x** | `$direct.loop_4` (62.8%), `$direct.loop_19` (36.5%) |
| 14 | `gen_305_1d_u32` | `C_parametric` | 3.032 | 2.945 | 17.346 | **5.89x** | `$direct.loop_12` (62.8%), `p111_rt_take` (18.8%) |
| 15 | `gen_235_1d_f32` | `C_parametric` | 3.768 | 3.637 | 21.256 | **5.8444x** | `$direct.loop_12` (52.5%), `p111_rt_ctor` (28.8%) |
| 16 | `gen_130_1d_u32` | `C_parametric` | 3.13 | 3.088 | 18.047 | **5.8442x** | `$direct.loop_12` (61.7%), `p111_rt_take` (19.4%) |
| 17 | `gen_270_1d_u32` | `C_parametric` | 3.179 | 3.131 | 18.277 | **5.8374x** | `$direct.loop_12` (57.2%), `p111_rt_take` (22.8%) |
| 18 | `gen_292_1d_f32` | `C_parametric` | 3.766 | 3.572 | 20.746 | **5.808x** | `$direct.loop_16` (64.0%), `p111_rt_ctor` (20.1%) |
| 19 | `gen_095_1d_u32` | `C_parametric` | 3.042 | 3.16 | 17.981 | **5.6902x** | `$direct.loop_12` (60.3%), `p111_rt_take` (23.0%) |
| 20 | `gen_214_1d_u32` | `C_parametric` | 3.339 | 3.218 | 18.278 | **5.6799x** | `$direct.loop_12` (57.1%), `p111_rt_ctor` (25.6%) |
| 21 | `gen_015_1d_u32` | `C_parametric` | 3.352 | 3.336 | 18.754 | **5.6217x** | `$direct.loop_9` (77.4%), `p111_rt_keep` (22.6%) |
| 22 | `gen_194_1d_u32` | `C_parametric` | 3.457 | 3.335 | 18.726 | **5.615x** | `$direct.loop_16` (70.8%), `p111_rt_take` (14.6%) |
| 23 | `gen_244_1d_u32` | `C_parametric` | 3.045 | 2.986 | 16.762 | **5.6135x** | `$direct.loop_18` (68.2%), `p111_rt_take` (14.8%) |
| 24 | `gen_240_1d_u32` | `C_parametric` | 3.31 | 3.21 | 17.983 | **5.6022x** | `$direct.loop_10` (82.9%), `p111_rt_keep` (16.8%) |
| 25 | `gen_242_1d_u32` | `C_parametric` | 4.445 | 4.492 | 24.848 | **5.5316x** | `$direct.loop_14` (67.6%), `p111_rt_take` (14.1%) |

---

## 5. Wave 28 Actionable Synthesis: 5 Smoking-Gun Findings

1. **The `r6 -> r8` Loop-State Unboxing Cliff (`1.96x -> 4.24x` geomean, 2.17x jump!):**
   Across the 310 parametric kernels, slowdown stays flat from `r2` (`1.67x`) through `r6` (`1.96x`), then jumps sharply at `r8` (`4.24x`), `r10` (`4.40x`), and `r12` (`4.14x`). `SIGPROF` confirms that `r8+` loops spend **15–29% of total CPU inside `p111_rt_ctor` / `p111_rt_take` / `p111_rt_keep`**, and `objdump` shows tag-dispatch (`shr $0x38; cmp $0x2`) every iteration. Raising the loop-state SROA/unboxing arity cap (currently ~8 fields) and passing spilled loop state in a flat stack frame instead of heap-allocated constructors will eliminate this entire 2.2x cliff!
2. **Multi-Return `Data` Struct Unboxing (`struct_pair`: `2.16x..2.43x -> 4.05x`):**
   Pure scalar helpers (`leaf_scalar` `2.38x`, `bool_pred` `2.43x`, `nested_helper` `2.16x`) match no-helper loops (`2.44x`), proving `bend5k_o2` inlines them effectively. In contrast, `struct_pair` multi-return helpers jump to **`4.05x` geomean** due to heap-boxing `HPair` via `p111_rt_ctor`/`p111_rt_take`. Inlining + SROA on small `Data` structs will recover ~1.7x on multi-return kernels.
3. **`F32.abs` (`fabsf`) Calls `p111_rt_op` Runtime Helper (27–42% of CPU!):**
   `SIGPROF` on `tsvc_052_s3113_maxabs_f32` (`7.16x`) and `tsvc_111_f32_div_var` (`10.42x`) shows **`p111_rt_op` consuming 42.2% and 26.8% of total CPU**, respectively. Lowering `F32.abs` inline to `andps`/`and $0x7fffffff` (1 cycle, zero call) eliminates a massive F32 bottleneck.
4. **Loop-Invariant Code Motion (LICM) for Inner-Loop Division & Arithmetic (`13.89x` peak):**
   `tsvc_100_licm_div_u32` (`13.89x`, `$direct.loop_4` 99.7% CPU) executes `1000000u / ((r & 15u) + 3u)` on every inner-loop iteration (`512x` redundant `div`s), while `gcc -O3` hoists it to the outer loop. Adding LICM for pure expressions over outer-loop parameters yields up to 13x on invariant-heavy loops.
5. **Hot-Loop Register Coalescing (`mov->mov` 4,298x, `movss->movss` 1,535x) & `$v8a` Stride-8 Gather Packing:**
   Across the top-100 slowest hot loops, `mov` accounts for 7,602 instructions (`mov->mov` is the #1 2-gram at 4,298 occurrences) and `movss->movss` is #2 (1,535 occurrences). In `$v8a` vectorized F32 loops like `tsvc_109_horner4_f32` (`11.05x`), stride-8 `Array<F32>` elements are unpacked scalar-by-scalar onto `(%rsp)` before SIMD. Coalescing redundant `mov`/`movd` copies and eliminating unnecessary stack-pack traffic in `$v8a` loops will substantially close the remaining F32/TSVC gap.

