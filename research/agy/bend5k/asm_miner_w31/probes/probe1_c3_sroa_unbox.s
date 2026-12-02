# Probe 1 (Cluster #1: C3_STACK_SPILLS_REG_PRESSURE — 51.6% log-slowdown share)
# Exemplar: gss_085_struct_vec3_helper_0 ($direct.loop_10)
# Baseline: 21.74x vs gcc-10 -O3 -march=native (230 insns, 18 spills, 19 tag shifts, 3x alloc/free per iter)
# Simulated General Pass: Struct SROA / Unboxing of Loop-Carried `Vec3` into 3 Scalar Regs
#
# ABI of `$direct.loop_10(ctx=%rdi, rem=%rsi, i=%rdx, r=%rcx, a=%r8, b=%r9, s=0x10(%rbp))`:
#   Returns (a=%rax, b=%rdx, s=%rcx) in registers.
#   Loop body:
#     for (rem iterations):
#       k = a[i] ^ b[i] ^ r
#       x' = x ^ k; y' = y + x; z' = (z * 3) ^ y
#       (x, y, z) = (x', y', z')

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
    movq    0x10(%rbp), %r11        # s (boxed Vec3)

    # Extract flat array pointer for a (%r8) -> %r10
    movq    %r8, %r10
    shlq    $24, %r10
    shrq    $24, %r10
    testq   %r8, %r8
    jns     .Lp1_a_flat
    movq    (%rax,%r10,8), %r10
    shrq    $24, %r10
.Lp1_a_flat:
    leaq    (%rax,%r10,8), %r10     # %r10 = a_ptr

    # Extract flat array pointer for b (%r9) -> %rbx
    movq    %r9, %rbx
    shlq    $24, %rbx
    shrq    $24, %rbx
    testq   %r9, %r9
    jns     .Lp1_b_flat
    movq    (%rax,%rbx,8), %rbx
    shrq    $24, %rbx
.Lp1_b_flat:
    leaq    (%rax,%rbx,8), %rbx     # %rbx = b_ptr

    # Unbox Vec3 s ONCE before the loop (SROA): node_ptr = heap + (s & 0xFFFFFFFFFF) * 8
    movq    %r11, %rdi
    shlq    $24, %rdi
    shrq    $24, %rdi
    leaq    (%rax,%rdi,8), %rdi     # %rdi = &s_node
    movl    (%rdi), %r12d           # x
    movl    8(%rdi), %r13d          # y
    movl    16(%rdi), %r14d         # z

    testq   %rsi, %rsi
    je      .Lp1_done

    # Pure register-resident hot loop: 0 spills, 0 heap alloc/free, 0 tag checks!
.p2align 4
.Lp1_hot:
    movl    (%r10,%rdx,8), %eax     # a[i]
    xorl    (%rbx,%rdx,8), %eax     # a[i] ^ b[i]
    xorl    %ecx, %eax              # k = a[i] ^ b[i] ^ r
    leal    (%r14d,%r14d,2), %r14d  # z * 3
    xorl    %r13d, %r14d            # z' = (z * 3) ^ y
    addl    %r12d, %r13d            # y' = y + x
    xorl    %eax, %r12d             # x' = x ^ k
    addq    $1, %rdx
    subq    $1, %rsi
    jne     .Lp1_hot

.Lp1_done:
    # Write unboxed fields back once at loop exit (in-place linear node update)
    movl    %r12d, (%rdi)
    movl    %r13d, 8(%rdi)
    movl    %r14d, 16(%rdi)

    movq    %r8, %rax               # return a
    movq    %r9, %rdx               # return b
    movq    %r11, %rcx              # return s

    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    retq
.size probe_patched_loop, .-probe_patched_loop
