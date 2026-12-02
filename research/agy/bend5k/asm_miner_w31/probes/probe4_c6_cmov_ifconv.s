# Probe 4 (Cluster #4: C6_BRANCH_DISPATCH_AND_CMOV — 2.6% log-slowdown share)
# Exemplar: gen_014_1d_u32 ($direct.loop_6)
# Baseline: 2.88x vs gcc-10 -O3 -march=native (49 insns, 3 jcc vs 1 jcc in C, 0 cmov)
# Simulated General Pass: If-Conversion (`cmov*` Branchless Lowering)
#
# ABI of `$direct.loop_6(ctx=%rdi, rem=%rsi, i=%rdx, a0=%rcx, a1=%r8, s0=%r9, s1=0x10(%rbp))`:
#   Loop body:
#     aidx = (i * 3 + 5) & 255
#     vin = a0[aidx] ^ a1[i]
#     s0 = (s0 + vin) ^ (s1 >> 10)
#     s1 = (s1 + (s0 << 1)) ^ (s0 + 10)
#     s0 = (s0 > s1) ? (s0 - s1) : (s1 - s0)
#     s1 = ((s0 & 1) != 0) ? (s1 + vin) : (s1 ^ vin)
#     a0[i] = s0
#   Returns boxed 4-field state tuple (a0, a1, s0, s1) in %rax (tag 0x200270000000000).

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

    movq    %rdi, %r12              # ctx
    movq    (%rdi), %rax            # heap base
    movq    %rcx, %r13              # a0 handle
    movq    %r8,  %r14              # a1 handle
    movl    %r9d, %r9d              # s0
    movl    0x10(%rbp), %ebx        # s1

    # Extract flat array pointers: a0 -> %r10, a1 -> %r11
    movq    %r13, %r10
    shlq    $24, %r10
    shrq    $24, %r10
    testq   %r13, %r13
    jns     .Lp4_a0
    movq    (%rax,%r10,8), %r10
    shrq    $24, %r10
.Lp4_a0:
    leaq    (%rax,%r10,8), %r10

    movq    %r14, %r11
    shlq    $24, %r11
    shrq    $24, %r11
    testq   %r14, %r14
    jns     .Lp4_a1
    movq    (%rax,%r11,8), %r11
    shrq    $24, %r11
.Lp4_a1:
    leaq    (%rax,%r11,8), %r11

    testq   %rsi, %rsi
    je      .Lp4_epilogue

    # Branchless cmov hot loop (1 backward branch only; 2 unpredictable branches -> cmovb + cmovne!)
.p2align 4
.Lp4_hot:
    leal    5(%rdx,%rdx,2), %ecx    # i*3 + 5
    andl    $255, %ecx              # aidx
    movl    (%r10,%rcx,8), %edi     # a0[aidx]
    xorl    (%r11,%rdx,8), %edi     # vin = a0[aidx] ^ a1[i]

    addl    %edi, %r9d              # s0 + vin
    movl    %ebx, %ecx
    shrl    $10, %ecx
    xorl    %ecx, %r9d              # s0 = (s0 + vin) ^ (s1 >> 10)

    leal    (%rbx,%r9,2), %ebx      # s1 + (s0 << 1)
    leal    10(%r9), %ecx           # s0 + 10
    xorl    %ecx, %ebx              # s1 = (s1 + (s0 << 1)) ^ (s0 + 10)

    # Branchless abs diff: s0 = (s0 > s1) ? (s0 - s1) : (s1 - s0)
    movl    %r9d, %ecx
    subl    %ebx, %ecx              # s0 - s1
    movl    %ebx, %r15d
    subl    %r9d, %r15d             # s1 - s0
    cmpl    %ebx, %r9d
    cmoval  %ecx, %r15d
    movl    %r15d, %r9d             # s0'

    # Branchless parity select: s1 = (s0 & 1) ? (s1 + vin) : (s1 ^ vin)
    leal    (%rbx,%rdi), %ecx       # s1 + vin
    xorl    %edi, %ebx              # s1 ^ vin
    testb   $1, %r9b
    cmovnel %ecx, %ebx              # s1'

    movq    %r9, (%r10,%rdx,8)      # a0[i] = s0
    addq    $1, %rdx
    subq    $1, %rsi
    jne     .Lp4_hot

.Lp4_epilogue:
    movq    8(%r12), %rsi
    movq    16(%rsi), %rdx
    testq   %rdx, %rdx
    je      .Lp4_fallback
    leaq    (%rax,%rdx,8), %rdi
    movq    (%rdi), %rcx
    movq    %rcx, 16(%rsi)
    subq    $4, 0x110(%rsi)
    movq    %r13, (%rdi)            # a0
    movq    %r14, 8(%rdi)           # a1
    movq    %r9,  16(%rdi)          # s0
    movq    %rbx, 24(%rdi)          # s1
    movabsq $0x200270000000000, %rax
    orq     %rdx, %rax
    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    retq

.Lp4_fallback:
    # Call p111_rt_ctor(ctx, cid=0x27, args_ptr, arity=4)
    subq    $40, %rsp               # 5 pushes + rbp + ret + 40 = 16-byte aligned
    movq    %r13, (%rsp)
    movq    %r14, 8(%rsp)
    movq    %r9,  16(%rsp)
    movq    %rbx, 24(%rsp)
    movq    %r12, %rdi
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
