# Probe 5 (Cluster #5: C5_ARRAY_GUARD_AND_TAG_CHECKS — 1.8% log-slowdown share)
# Exemplar: cgd_057_matmul16_ikj ($direct.loop_11)
# Baseline: 3.54x vs gcc-10 -O3 -march=native (inner k-j loop has per-iter mask/base reloads & 7 spills)
# Simulated General Pass: Nested-Loop Array Guard & Base-Ptr Hoisting + Register-Resident Inner Loop
#
# ABI of `$direct.loop_11(ctx=%rdi, rem=%rsi, k=%rdx, irow=%rcx, a=%r8, b=%r9, c=0x10(%rbp))`:
#   For k = 0..15:
#     aik = a[irow + k]; kr = k << 4;
#     for j = 0..15: c[irow + j] += aik * b[kr + j];
#   Returns (a=%rax, b=%rdx, c=%rcx) in registers.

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

    movq    (%rdi), %rax            # heap base
    movq    0x10(%rbp), %r15        # c handle

    # Hoist all 3 array base pointers ONCE outside both k and j loops!
    movq    %r8, %r10
    shlq    $24, %r10
    shrq    $24, %r10
    testq   %r8, %r8
    jns     .Lp5_a
    movq    (%rax,%r10,8), %r10
    shrq    $24, %r10
.Lp5_a:
    leaq    (%rax,%r10,8), %r10     # a_ptr

    movq    %r9, %r11
    shlq    $24, %r11
    shrq    $24, %r11
    testq   %r9, %r9
    jns     .Lp5_b
    movq    (%rax,%r11,8), %r11
    shrq    $24, %r11
.Lp5_b:
    leaq    (%rax,%r11,8), %r11     # b_ptr

    movq    %r15, %rbx
    shlq    $24, %rbx
    shrq    $24, %rbx
    testq   %r15, %r15
    jns     .Lp5_c
    movq    (%rax,%rbx,8), %rbx
    shrq    $24, %rbx
.Lp5_c:
    leaq    (%rax,%rbx,8), %rbx     # c_ptr

    # Pre-offset a_ptr and c_ptr by irow (%rcx) ONCE!
    leaq    (%r10,%rcx,8), %r10     # &a[irow]
    leaq    (%rbx,%rcx,8), %rbx     # &c[irow]

    testq   %rsi, %rsi
    je      .Lp5_done

.p2align 4
.Lp5_kloop:
    movl    (%r10,%rdx,8), %r12d    # aik = a[irow + k]
    movq    %rdx, %r13
    shlq    $7, %r13                # (k << 4) * 8 bytes
    leaq    (%r11,%r13,1), %r13     # &b[k << 4]

    xorl    %edi, %edi              # j = 0
.p2align 4
.Lp5_jloop:
    movl    (%r13,%rdi,8), %eax     # b[kr + j]
    imull   %r12d, %eax             # aik * b[kr + j]
    addl    (%rbx,%rdi,8), %eax     # c[irow + j] + aik * b[kr + j]
    movq    %rax, (%rbx,%rdi,8)     # c[irow + j] = ...
    addq    $1, %rdi
    cmpq    $16, %rdi
    jne     .Lp5_jloop

    addq    $1, %rdx
    subq    $1, %rsi
    jne     .Lp5_kloop

.Lp5_done:
    movq    %r8,  %rax              # return a
    movq    %r9,  %rdx              # return b
    movq    %r15, %rcx              # return c

    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    retq
.size probe_patched_loop, .-probe_patched_loop
