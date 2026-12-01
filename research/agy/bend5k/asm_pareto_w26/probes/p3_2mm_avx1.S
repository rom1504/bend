/* p3_2mm_avx1.S — Wave 27 Causal Hand-ASM Probe #3
 * Target: external_c_train_w25/s2_polybench_2mm ($direct.p1_j_loop + $direct.p2_j_loop, 3.59x O3 on Proven-26)
 *
 * Compiler mechanisms isolated (0 ABI change, unmodified 8-byte Array<F32> slots & runtime-agy.o):
 *   1. Loop Interchange (i-j-k -> i-k-j): contiguous unit-stride access over b[k][j] / c[k][j],
 *      preserving 100% bit-identical FP accumulation order over k=0..63 for every j=0..63.
 *   2. AVX1 8-Wide Vectorization on Stride-8 Array<F32> Slots: pack 8 F32 elements from 64 bytes
 *      via 2x vmovups + vshufps $0x88 -> [f0,f1,f4,f5 | f2,f3,f6,f7], accumulate 64-elem row in
 *      %ymm8..%ymm15 with vmulps/vaddps, unpack back to 8-byte slots via vunpcklps/vunpckhps
 *      with zero (0 cross-lane permutes!).
 *   3. Zero-Spill Hoisted Array Base Pointers + Bounds-Mask Elision (i,j,k < 64 => idx < 4096).
 *
 * ABIs:
 *   $direct.p1_j_loop(ctx=%rdi, rem=%rsi, ibase=%rdx, j=%rcx, alpha=%r8, z=%r9,
 *                     tmp=0x10(%rbp), a=0x18(%rbp), b=0x20(%rbp))
 *     -> returns (%rax=tmp, %rdx=a, %rcx=b)
 *   $direct.p2_j_loop(ctx=%rdi, rem=%rsi, ibase=%rdx, j=%rcx, beta=%r8, tmp=%r9,
 *                     c=0x10(%rbp), d=0x18(%rbp))
 *     -> returns (%rax=tmp, %rdx=c, %rcx=d)
 */
    .text

.macro DECODE_ARR heap_reg, handle_reg, out_reg, lbl
    movq    \handle_reg, \out_reg
    shlq    $24, \out_reg
    shrq    $24, \out_reg
    testq   \handle_reg, \handle_reg
    jns     \lbl\()f
    movq    (\heap_reg,\out_reg,8), \out_reg
    shrq    $24, \out_reg
\lbl:
    leaq    (\heap_reg,\out_reg,8), \out_reg
.endm

.macro BCAST_XMM0_TO_YMM0
    vshufps     $0, %xmm0, %xmm0, %xmm0
    vinsertf128 $1, %xmm0, %ymm0, %ymm0
.endm

.macro FMA_GROUP off, base_reg, acc_ymm
    vmovups \off(\base_reg), %ymm1
    vmovups (\off+32)(\base_reg), %ymm3
    vshufps $0x88, %ymm3, %ymm1, %ymm1
    vmulps  %ymm0, %ymm1, %ymm1
    vaddps  %ymm1, \acc_ymm, \acc_ymm
.endm

.macro STORE_GROUP off, dst_reg, src_ymm
    vunpcklps %ymm7, \src_ymm, %ymm1
    vunpckhps %ymm7, \src_ymm, %ymm2
    vmovups   %ymm1, \off(\dst_reg)
    vmovups   %ymm2, (\off+32)(\dst_reg)
.endm

.macro LOAD_MUL_GROUP off, src_reg, beta_ymm, dst_ymm
    vmovups \off(\src_reg), %ymm1
    vmovups (\off+32)(\src_reg), %ymm3
    vshufps $0x88, %ymm3, %ymm1, \dst_ymm
    vmulps  \beta_ymm, \dst_ymm, \dst_ymm
.endm

/* ==================== $direct.p1_j_loop ==================== */
    .globl "$direct.p1_j_loop"
    .type "$direct.p1_j_loop", @function
    .align 16
"$direct.p1_j_loop":
    pushq   %rbp
    movq    %rsp, %rbp

    movq    (%rdi), %rax            /* heap */
    movq    0x10(%rbp), %rcx        /* tmp handle */
    DECODE_ARR %rax, %rcx, %r10, 1  /* %r10 = tmp_base */
    movq    0x18(%rbp), %rcx        /* a handle */
    DECODE_ARR %rax, %rcx, %r11, 2  /* %r11 = a_base */
    movq    0x20(%rbp), %rcx        /* b handle */
    DECODE_ARR %rax, %rcx, %rsi, 3  /* %rsi = b_base */

    /* Row offsets: ibase * 8 */
    leaq    (%r10,%rdx,8), %r10     /* %r10 = &tmp[ibase] */
    leaq    (%r11,%rdx,8), %r11     /* %r11 = &a[ibase] */

    vmovd   %r8d, %xmm2             /* %xmm2 = alpha */
    vmovd   %r9d, %xmm0             /* %xmm0 = z (0.0f) */
    BCAST_XMM0_TO_YMM0
    vmovaps %ymm0, %ymm8
    vmovaps %ymm0, %ymm9
    vmovaps %ymm0, %ymm10
    vmovaps %ymm0, %ymm11
    vmovaps %ymm0, %ymm12
    vmovaps %ymm0, %ymm13
    vmovaps %ymm0, %ymm14
    vmovaps %ymm0, %ymm15

    xorl    %ecx, %ecx              /* k = 0 */
    .align 16
.Lp1_k_loop:
    vmulss  (%r11,%rcx,8), %xmm2, %xmm0   /* alpha * a[ibase + k] */
    BCAST_XMM0_TO_YMM0
    FMA_GROUP 0,   %rsi, %ymm8
    FMA_GROUP 64,  %rsi, %ymm9
    FMA_GROUP 128, %rsi, %ymm10
    FMA_GROUP 192, %rsi, %ymm11
    FMA_GROUP 256, %rsi, %ymm12
    FMA_GROUP 320, %rsi, %ymm13
    FMA_GROUP 384, %rsi, %ymm14
    FMA_GROUP 448, %rsi, %ymm15
    addq    $512, %rsi              /* next row of b (64 * 8 bytes) */
    incq    %rcx
    cmpq    $64, %rcx
    jb      .Lp1_k_loop

    /* Unpack & store 64 F32s to 8-byte Array<F32> slots in tmp[ibase..ibase+63] */
    vxorps  %ymm7, %ymm7, %ymm7
    STORE_GROUP 0,   %r10, %ymm8
    STORE_GROUP 64,  %r10, %ymm9
    STORE_GROUP 128, %r10, %ymm10
    STORE_GROUP 192, %r10, %ymm11
    STORE_GROUP 256, %r10, %ymm12
    STORE_GROUP 320, %r10, %ymm13
    STORE_GROUP 384, %r10, %ymm14
    STORE_GROUP 448, %r10, %ymm15

    vzeroupper
    movq    0x10(%rbp), %rax        /* return tmp */
    movq    0x18(%rbp), %rdx        /* return a */
    movq    0x20(%rbp), %rcx        /* return b */
    popq    %rbp
    retq
    .size "$direct.p1_j_loop", .-"$direct.p1_j_loop"

/* ==================== $direct.p2_j_loop ==================== */
    .globl "$direct.p2_j_loop"
    .type "$direct.p2_j_loop", @function
    .align 16
"$direct.p2_j_loop":
    pushq   %rbp
    movq    %rsp, %rbp

    movq    (%rdi), %rax            /* heap */
    DECODE_ARR %rax, %r9, %r11, 4   /* %r11 = tmp_base */
    movq    0x10(%rbp), %rcx        /* c handle */
    DECODE_ARR %rax, %rcx, %rsi, 5  /* %rsi = c_base */
    movq    0x18(%rbp), %rcx        /* d handle */
    DECODE_ARR %rax, %rcx, %r10, 6  /* %r10 = d_base */

    /* Row offsets: ibase * 8 */
    leaq    (%r10,%rdx,8), %r10     /* %r10 = &d[ibase] */
    leaq    (%r11,%rdx,8), %r11     /* %r11 = &tmp[ibase] */

    /* Initialize %ymm8..%ymm15 = d[ibase..ibase+63] * beta */
    vmovd   %r8d, %xmm0             /* %xmm0 = beta */
    BCAST_XMM0_TO_YMM0
    vmovaps %ymm0, %ymm4            /* %ymm4 = beta_vec */
    LOAD_MUL_GROUP 0,   %r10, %ymm4, %ymm8
    LOAD_MUL_GROUP 64,  %r10, %ymm4, %ymm9
    LOAD_MUL_GROUP 128, %r10, %ymm4, %ymm10
    LOAD_MUL_GROUP 192, %r10, %ymm4, %ymm11
    LOAD_MUL_GROUP 256, %r10, %ymm4, %ymm12
    LOAD_MUL_GROUP 320, %r10, %ymm4, %ymm13
    LOAD_MUL_GROUP 384, %r10, %ymm4, %ymm14
    LOAD_MUL_GROUP 448, %r10, %ymm4, %ymm15

    xorl    %ecx, %ecx              /* k = 0 */
    .align 16
.Lp2_k_loop:
    vmovss  (%r11,%rcx,8), %xmm0    /* tmp[ibase + k] */
    BCAST_XMM0_TO_YMM0
    FMA_GROUP 0,   %rsi, %ymm8
    FMA_GROUP 64,  %rsi, %ymm9
    FMA_GROUP 128, %rsi, %ymm10
    FMA_GROUP 192, %rsi, %ymm11
    FMA_GROUP 256, %rsi, %ymm12
    FMA_GROUP 320, %rsi, %ymm13
    FMA_GROUP 384, %rsi, %ymm14
    FMA_GROUP 448, %rsi, %ymm15
    addq    $512, %rsi              /* next row of c (64 * 8 bytes) */
    incq    %rcx
    cmpq    $64, %rcx
    jb      .Lp2_k_loop

    /* Unpack & store 64 F32s to 8-byte Array<F32> slots in d[ibase..ibase+63] */
    vxorps  %ymm7, %ymm7, %ymm7
    STORE_GROUP 0,   %r10, %ymm8
    STORE_GROUP 64,  %r10, %ymm9
    STORE_GROUP 128, %r10, %ymm10
    STORE_GROUP 192, %r10, %ymm11
    STORE_GROUP 256, %r10, %ymm12
    STORE_GROUP 320, %r10, %ymm13
    STORE_GROUP 384, %r10, %ymm14
    STORE_GROUP 448, %r10, %ymm15

    vzeroupper
    movq    %r9, %rax               /* return tmp */
    movq    0x10(%rbp), %rdx        /* return c */
    movq    0x18(%rbp), %rcx        /* return d */
    popq    %rbp
    retq
    .size "$direct.p2_j_loop", .-"$direct.p2_j_loop"
