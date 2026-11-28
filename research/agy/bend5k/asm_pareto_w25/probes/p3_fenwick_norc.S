/* p3_fenwick_norc.S — Causal Hand-ASM Probe #3 (Bucket #3: RT_ALLOC_RC, 8.5% log-gap)
 * Target: eval_split_w23/validation/v1_fenwick_bit_range/std ($direct.run_ops, 35.1% RT_ALLOC_RC)
 *
 * Compiler property isolated:
 *   Eliminate ALL inner p113_rt_array_pair / p111_rt_op runtime calls & boxed return pairs
 *   by decoding the Fenwick BIT Array<U32> once at entry and operating directly on the flat array.
 *
 * ABI (0 ABI change, linked with unmodified Proven-24 .o + runtime-agy.o):
 *   %rdi=ctx, %rsi=rem (Nat=16384), %rdx=bit (Array<U32>), %rcx=acc, %r8=total, %r9=seed
 *   Returns boxed BS{bit, acc, total, seed} (cid=0x27, arity=4).
 */
    .text
    .globl "$direct.run_ops"
    .type "$direct.run_ops", @function
    .align 16
"$direct.run_ops":
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    pushq   %r14
    pushq   %r15
    subq    $56, %rsp               /* 6*8+8=56; +56=112 (16-aligned) */

    movq    %rdi, 32(%rsp)          /* ctx */
    movq    %rdx, 40(%rsp)          /* bit handle */

    /* Decode bit Array<U32> base pointer once -> %r10 */
    movq    (%rdi), %rax            /* heap */
    movq    %rdx, %r10
    shlq    $24, %r10
    shrq    $24, %r10
    testq   %rdx, %rdx
    jns     1f
    movq    (%rax,%r10,8), %r10
    shrq    $24, %r10
1:
    leaq    (%rax,%r10,8), %r10     /* %r10 = bit base */

    /* Register assignment:
     *   %rsi = rem, %r12d = acc, %r13d = total, %r14d = seed
     *   %r10 = bit_base
     */
    movl    %ecx, %r12d             /* acc */
    movl    %r8d, %r13d             /* total */
    movl    %r9d, %r14d             /* seed */

    testq   %rsi, %rsi
    jz      .Ldone

    .align 16
.Lop_loop:
    /* ns = prng(seed) */
    movl    %r14d, %eax
    shll    $13, %eax
    xorl    %eax, %r14d
    movl    %r14d, %eax
    shrl    $17, %eax
    xorl    %eax, %r14d
    movl    %r14d, %eax
    shll    $5, %eax
    xorl    %eax, %r14d             /* %r14d = ns */

    movl    %r14d, %edx
    andl    $4095, %edx
    addl    $1, %edx                /* %edx = idx = (ns & 4095) + 1 */

    movl    %r14d, %eax
    shrl    $12, %eax
    andl    $3, %eax                /* %eax = op */

    testl   %eax, %eax
    jz      .Lop0
    cmpl    $1, %eax
    je      .Lop1
    cmpl    $2, %eax
    je      .Lop2

    /* op == 3: binary-lifting lower_bound */
    movl    %r14d, %ecx
    shrl    $14, %ecx
    andl    $32767, %ecx
    addl    $1, %ecx                /* %ecx = tgt */
    xorl    %ebx, %ebx              /* pos = 0 */
    xorl    %r8d, %r8d              /* lb_acc = 0 */
    movl    $2048, %r9d             /* k = 2048 */
.Llb_loop:
    leal    (%rbx,%r9), %eax        /* nxt = pos + k */
    cmpl    $4096, %eax
    ja      .Llb_skip
    movl    (%r10,%rax,8), %edx
    addl    %r8d, %edx              /* cand = lb_acc + bit[nxt] */
    cmpl    %ecx, %edx
    jae     .Llb_skip
    movl    %eax, %ebx              /* pos = nxt */
    movl    %edx, %r8d              /* lb_acc = cand */
.Llb_skip:
    shrl    $1, %r9d
    jnz     .Llb_loop
    addl    $1, %ebx                /* pos + 1 */
    imull   $2246822519, %r12d, %r12d
    xorl    %ebx, %r12d
    jmp     .Lnext

.Lop0:
    /* point update: delta = ((ns >> 16) & 15) + 1 */
    movl    %r14d, %ecx
    shrl    $16, %ecx
    andl    $15, %ecx
    addl    $1, %ecx
    addl    %ecx, %r13d             /* total += delta */
    movl    %edx, %eax              /* i = idx */
.Ladd_loop:
    cmpl    $4096, %eax
    ja      .Lnext
    addl    %ecx, (%r10,%rax,8)     /* bit[i] += delta */
    movl    %eax, %r8d
    negl    %r8d
    andl    %eax, %r8d              /* lowbit(i) */
    addl    %r8d, %eax
    jmp     .Ladd_loop

.Lop1:
    /* prefix sum(idx) */
    xorl    %ecx, %ecx              /* s = 0 */
    movl    %edx, %eax              /* i = idx */
.Lsum1_loop:
    testl   %eax, %eax
    jz      .Lsum1_done
    addl    (%r10,%rax,8), %ecx
    movl    %eax, %r8d
    negl    %r8d
    andl    %eax, %r8d
    subl    %r8d, %eax
    jmp     .Lsum1_loop
.Lsum1_done:
    imull   $16777619, %r12d, %r12d
    xorl    %ecx, %r12d
    jmp     .Lnext

.Lop2:
    /* range sum [l..r] */
    movl    %edx, %ebx
    andl    $2047, %ebx
    addl    $1, %ebx                /* l = (idx & 2047) + 1 */
    movl    %r14d, %eax
    shrl    $16, %eax
    andl    $1023, %eax
    addl    %ebx, %eax              /* r0 = l + ((ns >> 16) & 1023) */
    movl    $4096, %r8d
    cmpl    %r8d, %eax
    cmoval  %r8d, %eax              /* r = min(r0, 4096) */

    xorl    %ecx, %ecx              /* sr = 0 */
.Lsr_loop:
    testl   %eax, %eax
    jz      .Lsr_done
    addl    (%r10,%rax,8), %ecx
    movl    %eax, %r8d
    negl    %r8d
    andl    %eax, %r8d
    subl    %r8d, %eax
    jmp     .Lsr_loop
.Lsr_done:
    leal    -1(%rbx), %eax          /* i = l - 1 */
    xorl    %edx, %edx              /* sl = 0 */
.Lsl_loop:
    testl   %eax, %eax
    jz      .Lsl_done
    addl    (%r10,%rax,8), %edx
    movl    %eax, %r8d
    negl    %r8d
    andl    %eax, %r8d
    subl    %r8d, %eax
    jmp     .Lsl_loop
.Lsl_done:
    subl    %edx, %ecx              /* sr - sl */
    imull   $2654435761, %r12d, %r12d
    xorl    %ecx, %r12d

.Lnext:
    subq    $1, %rsi
    jnz     .Lop_loop

.Ldone:
    movq    40(%rsp), %rax
    movq    %rax, 0(%rsp)           /* bit */
    movl    %r12d, %eax
    movq    %rax, 8(%rsp)           /* acc */
    movl    %r13d, %eax
    movq    %rax, 16(%rsp)          /* total */
    movl    %r14d, %eax
    movq    %rax, 24(%rsp)          /* seed */

    movq    32(%rsp), %rdi          /* ctx */
    movl    $0x27, %esi             /* cid BS */
    movq    %rsp, %rdx
    movl    $4, %ecx
    callq   p111_rt_ctor

    addq    $56, %rsp
    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    retq
    .size "$direct.run_ops", .-"$direct.run_ops"
