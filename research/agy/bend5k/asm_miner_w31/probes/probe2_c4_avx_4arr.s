# Probe 2 (Cluster #2: C4_MISSING_SIMD_VECTORIZATION — 23.4% log-slowdown share)
# Exemplar: tsvc_012_vec_xor_shift_f32 ($direct.loop_4)
# Baseline: 5.64x vs gcc-10 -O3 -march=native (28 scalar insns, 3 spills, 3 const reloads/iter)
# Simulated General Pass: Generalized 4-Array AVX1/AVX2 F32 Vectorization + Constant Hoisting
#
# ABI of `$direct.loop_4(ctx=%rdi, rem=%rsi, i=%rdx, a=%rcx, b=%r8, c=%r9, d=0x10(%rbp))`:
#   Loop body: a[i] = b[i] * 0.5f - c[i] * 0.25f + d[i] * 0.125f
#   Returns boxed 4-field state tuple St(a, b, c, d) in %rax (tag 0x200270000000000).
#   (Bend stores F32 elements at 8-byte stride; we pack 4xF32 per vector iter via vmovupd+vshufps,
#    identical to Proven-30's `$v8a` vectorizer generalized to 4 arrays!)

.text
.globl probe_patched_loop
.type probe_patched_loop, @function
probe_patched_loop:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    pushq   %r14
    pushq   %r15

    movq    %rdi, %r15              # save ctx
    movq    (%rdi), %rax            # heap base
    movq    %rcx, %r12              # save a handle
    movq    %r8,  %r13              # save b handle
    movq    %r9,  %rbx              # save c handle
    movq    0x10(%rbp), %r14        # save d handle

    # Extract 4 flat array pointers: a->%r10, b->%r11, c->%rcx, d->%r8
    movq    %r12, %r10
    shlq    $24, %r10
    shrq    $24, %r10
    testq   %r12, %r12
    jns     .Lp2_a
    movq    (%rax,%r10,8), %r10
    shrq    $24, %r10
.Lp2_a:
    leaq    (%rax,%r10,8), %r10     # a_ptr

    movq    %r13, %r11
    shlq    $24, %r11
    shrq    $24, %r11
    testq   %r13, %r13
    jns     .Lp2_b
    movq    (%rax,%r11,8), %r11
    shrq    $24, %r11
.Lp2_b:
    leaq    (%rax,%r11,8), %r11     # b_ptr

    movq    %rbx, %rcx
    shlq    $24, %rcx
    shrq    $24, %rcx
    testq   %rbx, %rbx
    jns     .Lp2_c
    movq    (%rax,%rcx,8), %rcx
    shrq    $24, %rcx
.Lp2_c:
    leaq    (%rax,%rcx,8), %rcx     # c_ptr

    movq    %r14, %r8
    shlq    $24, %r8
    shrq    $24, %r8
    testq   %r14, %r14
    jns     .Lp2_d
    movq    (%rax,%r8,8), %r8
    shrq    $24, %r8
.Lp2_d:
    leaq    (%rax,%r8,8), %r8       # d_ptr

    # Hoist the 3 F32 constants into XMM vectors ONCE before loop!
    movl    $0x3f000000, %r9d       # 0.5f
    vmovd   %r9d, %xmm5
    vshufps $0x00, %xmm5, %xmm5, %xmm5
    movl    $0x3e800000, %r9d       # 0.25f
    vmovd   %r9d, %xmm6
    vshufps $0x00, %xmm6, %xmm6, %xmm6
    movl    $0x3e000000, %r9d       # 0.125f
    vmovd   %r9d, %xmm7
    vshufps $0x00, %xmm7, %xmm7, %xmm7

    cmpq    $4, %rsi
    jb      .Lp2_tail

    # 4-wide AVX1 F32 vectorized hot loop (4 elements / iteration, 0 spills, 0 const reloads)
.p2align 4
.Lp2_vec4:
    # Load 4 F32s from 8-byte strided b[i..i+3] -> xmm0
    vmovups (%r11,%rdx,8), %xmm0
    vmovups 16(%r11,%rdx,8), %xmm1
    vshufps $0x88, %xmm1, %xmm0, %xmm0
    # Load 4 F32s from c[i..i+3] -> xmm2
    vmovups (%rcx,%rdx,8), %xmm2
    vmovups 16(%rcx,%rdx,8), %xmm3
    vshufps $0x88, %xmm3, %xmm2, %xmm2
    # Load 4 F32s from d[i..i+3] -> xmm4
    vmovups (%r8,%rdx,8), %xmm4
    vmovups 16(%r8,%rdx,8), %xmm1
    vshufps $0x88, %xmm1, %xmm4, %xmm4

    # Vector compute: b*0.5f - c*0.25f + d*0.125f
    vmulps  %xmm5, %xmm0, %xmm0
    vmulps  %xmm6, %xmm2, %xmm2
    vsubps  %xmm2, %xmm0, %xmm0
    vmulps  %xmm7, %xmm4, %xmm4
    vaddps  %xmm4, %xmm0, %xmm0

    # Scatter-store 4 F32s into 8-byte strided a[i..i+3] (zero-extended high 32b)
    vpxor   %xmm1, %xmm1, %xmm1
    vunpcklps %xmm1, %xmm0, %xmm2
    vunpckhps %xmm1, %xmm0, %xmm3
    vmovups %xmm2, (%r10,%rdx,8)
    vmovups %xmm3, 16(%r10,%rdx,8)

    addq    $4, %rdx
    subq    $4, %rsi
    cmpq    $4, %rsi
    jae     .Lp2_vec4

.Lp2_tail:
    testq   %rsi, %rsi
    je      .Lp2_epilogue
.Lp2_scalar:
    vmovss  (%r11,%rdx,8), %xmm0
    vmulss  %xmm5, %xmm0, %xmm0
    vmovss  (%rcx,%rdx,8), %xmm2
    vmulss  %xmm6, %xmm2, %xmm2
    vsubss  %xmm2, %xmm0, %xmm0
    vmovss  (%r8,%rdx,8), %xmm4
    vmulss  %xmm7, %xmm4, %xmm4
    vaddss  %xmm4, %xmm0, %xmm0
    vmovd   %xmm0, %r9d
    movq    %r9, (%r10,%rdx,8)
    addq    $1, %rdx
    subq    $1, %rsi
    jne     .Lp2_scalar

.Lp2_epilogue:
    # Exact Bend freelist allocation of 4-field state tuple (a, b, c, d)
    movq    8(%r15), %rsi           # thread state
    movq    16(%rsi), %rdx          # freelist[4] head
    testq   %rdx, %rdx
    je      .Lp2_fallback
    leaq    (%rax,%rdx,8), %rdi
    movq    (%rdi), %rcx
    movq    %rcx, 16(%rsi)
    subq    $4, 0x110(%rsi)
    movq    %r12, (%rdi)
    movq    %r13, 8(%rdi)
    movq    %rbx, 16(%rdi)
    movq    %r14, 24(%rdi)
    movabsq $0x200270000000000, %rax
    orq     %rdx, %rax
    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    retq

.Lp2_fallback:
    # Call p111_rt_ctor(ctx, cid=0x27, args_ptr, arity=4)
    subq    $40, %rsp               # 5 pushes + rbp + ret + 40 = 16-byte aligned
    movq    %r12, (%rsp)
    movq    %r13, 8(%rsp)
    movq    %rbx, 16(%rsp)
    movq    %r14, 24(%rsp)
    movq    %r15, %rdi
    movl    $0x27, %esi
    movq    %rsp, %rdx
    movl    $4, %ecx
    call    p111_rt_ctor
    addq    $40, %rsp
    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    retq
.size probe_patched_loop, .-probe_patched_loop
