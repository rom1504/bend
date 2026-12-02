# Probe 3 (Cluster #3: C7_SCALAR_MOV_UNROLL_ILP — 19.4% log-slowdown share)
# Exemplar: tsvc_042_s313_dot_u32 ($direct.loop_5)
# Baseline: 3.72x vs gcc-10 -O3 -march=native (15 insns/elem: 6 redundant movs, 2 no-op `rol $0`, 1x unroll)
# Simulated General Pass: Register Coalescing + No-Op `rol $0` Elimination + 4x Multi-Accumulator ILP Unrolling
#
# ABI of `$direct.loop_5(ctx=%rdi, rem=%rsi, i=%rdx, a=%rcx, b=%r8, s=%r9)`:
#   Loop body: s += a[i] * b[i]
#   Returns (a=%rax, b=%rdx, s=%rcx) in registers.

.text
.globl probe_patched_loop
.type probe_patched_loop, @function
probe_patched_loop:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13

    movq    (%rdi), %rax            # heap base

    # Extract flat array pointers: a (%rcx) -> %r10, b (%r8) -> %r11
    movq    %rcx, %r10
    shlq    $24, %r10
    shrq    $24, %r10
    testq   %rcx, %rcx
    jns     .Lp3_a
    movq    (%rax,%r10,8), %r10
    shrq    $24, %r10
.Lp3_a:
    leaq    (%rax,%r10,8), %r10     # a_ptr

    movq    %r8, %r11
    shlq    $24, %r11
    shrq    $24, %r11
    testq   %r8, %r8
    jns     .Lp3_b
    movq    (%rax,%r11,8), %r11
    shrq    $24, %r11
.Lp3_b:
    leaq    (%rax,%r11,8), %r11     # b_ptr

    movl    %r9d, %r9d              # s0 = s
    xorl    %ebx, %ebx              # s1 = 0
    xorl    %r12d, %r12d            # s2 = 0
    xorl    %r13d, %r13d            # s3 = 0

    cmpq    $4, %rsi
    jb      .Lp3_tail

    # 4x unrolled, coalesced, zero-rol-$0, memory-operand imull loop (4 independent accumulators!)
.p2align 4
.Lp3_u4:
    movl    (%r10,%rdx,8), %eax
    imull   (%r11,%rdx,8), %eax
    addl    %eax, %r9d

    movl    8(%r10,%rdx,8), %edi
    imull   8(%r11,%rdx,8), %edi
    addl    %edi, %ebx

    movl    16(%r10,%rdx,8), %eax
    imull   16(%r11,%rdx,8), %eax
    addl    %eax, %r12d

    movl    24(%r10,%rdx,8), %edi
    imull   24(%r11,%rdx,8), %edi
    addl    %edi, %r13d

    addq    $4, %rdx
    subq    $4, %rsi
    cmpq    $4, %rsi
    jae     .Lp3_u4

    addl    %ebx, %r9d
    addl    %r12d, %r13d
    addl    %r13d, %r9d

.Lp3_tail:
    testq   %rsi, %rsi
    je      .Lp3_done
.Lp3_scalar:
    movl    (%r10,%rdx,8), %eax
    imull   (%r11,%rdx,8), %eax
    addl    %eax, %r9d
    addq    $1, %rdx
    subq    $1, %rsi
    jne     .Lp3_scalar

.Lp3_done:
    movq    %rcx, %rax              # return a
    movq    %r8,  %rdx              # return b
    movl    %r9d, %ecx              # return s (zero-extended 32b)

    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    retq
.size probe_patched_loop, .-probe_patched_loop
