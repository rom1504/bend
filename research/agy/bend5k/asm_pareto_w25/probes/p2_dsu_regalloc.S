/* p2_dsu_regalloc.S — Causal Hand-ASM Probe #2 (Bucket #2: SPILL_TRAFFIC, 16.4% log-gap)
 * Target: eval_split_w22/validation/v3_dsu_kruskal_union/std ($direct.run_edges, 95.9% runtime, 53.1% SPILL_TRAFFIC)
 *
 * Compiler property isolated:
 *   Keep all 6 DSU state values + hoisted par/rnk base pointers + rem/salt in GPRs
 *   (0 stack spills inside the hot loop vs Proven-24's 53.1% SPILL_TRAFFIC).
 *
 * ABI (0 ABI change, linked with unmodified Proven-24 .o + runtime-agy.o):
 *   %rdi=ctx, %rsi=rem, %rdx=salt, %rcx=par, %r8=rnk, %r9=acc
 *   0x10(%rbp)=merges, 0x18(%rbp)=cycles, 0x20(%rbp)=seed
 *   Returns boxed DS{par, rnk, acc, merges, cycles, seed} (cid=0x27, arity=6).
 */
    .text
    .globl "$direct.run_edges"
    .type "$direct.run_edges", @function
    .align 16
"$direct.run_edges":
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    pushq   %r14
    pushq   %r15
    subq    $88, %rsp               /* 6*8+8=56; +88=144 (16-aligned) */

    movq    %rdi, 48(%rsp)          /* ctx */
    movq    %rcx, 56(%rsp)          /* par handle */
    movq    %r8,  64(%rsp)          /* rnk handle */

    movq    (%rdi), %rax            /* heap */

    /* Decode par -> %r10, rnk -> %r11 */
    movq    %rcx, %r10
    shlq    $24, %r10
    shrq    $24, %r10
    testq   %rcx, %rcx
    jns     1f
    movq    (%rax,%r10,8), %r10
    shrq    $24, %r10
1:
    leaq    (%rax,%r10,8), %r10     /* %r10 = par base */

    movq    %r8, %r11
    shlq    $24, %r11
    shrq    $24, %r11
    testq   %r8, %r8
    jns     2f
    movq    (%rax,%r11,8), %r11
    shrq    $24, %r11
2:
    leaq    (%rax,%r11,8), %r11     /* %r11 = rnk base */

    /* Register assignment inside loop (0 spills!):
     *   %rsi = rem (Nat)
     *   %r12d = salt, %r13d = acc, %r14d = merges, %r15d = cycles, %ebx = seed
     *   %r10 = par_base, %r11 = rnk_base
     *   %r8d = salt * 3 (hoisted!)
     */
    movl    %edx, %r12d             /* salt */
    leal    (%r12d,%r12d,2), %r8d   /* salt * 3 */
    movl    %r9d, %r13d             /* acc */
    movl    0x10(%rbp), %r14d       /* merges */
    movl    0x18(%rbp), %r15d       /* cycles */
    movl    0x20(%rbp), %ebx        /* seed */

    testq   %rsi, %rsi
    jz      .Ldone

    .align 16
.Ledge_loop:
    /* ns = prng(seed) */
    movl    %ebx, %eax
    shll    $13, %eax
    xorl    %eax, %ebx
    movl    %ebx, %eax
    shrl    $17, %eax
    xorl    %eax, %ebx
    movl    %ebx, %eax
    shll    $5, %eax
    xorl    %eax, %ebx              /* %ebx = ns = new seed */

    /* u = (ns ^ salt) & 4095 */
    movl    %ebx, %eax
    xorl    %r12d, %eax
    andl    $4095, %eax

    /* dsu_find(u) with path halving */
.Lfind_u:
    movl    (%r10,%rax,8), %ecx     /* px = par[x] */
    cmpl    %eax, %ecx
    je      .Lfind_u_done
    movl    (%r10,%rcx,8), %edx     /* ppx = par[px] */
    movl    %edx, (%r10,%rax,8)     /* par[x] = ppx */
    movl    %edx, %eax
    jmp     .Lfind_u
.Lfind_u_done:
    movl    %eax, %r9d              /* %r9d = ru */

    /* v = ((ns >> 12) ^ (salt * 3)) & 4095 */
    movl    %ebx, %eax
    shrl    $12, %eax
    xorl    %r8d, %eax
    andl    $4095, %eax

    /* dsu_find(v) with path halving */
.Lfind_v:
    movl    (%r10,%rax,8), %ecx
    cmpl    %eax, %ecx
    je      .Lfind_v_done
    movl    (%r10,%rcx,8), %edx
    movl    %edx, (%r10,%rax,8)
    movl    %edx, %eax
    jmp     .Lfind_v
.Lfind_v_done:
    /* %eax = rv, %r9d = ru */
    cmpl    %eax, %r9d
    je      .Lsame_root

    /* Different roots: union by rank */
    imull   $2654435761, %r13d, %r13d
    xorl    %r9d, %r13d
    movl    %eax, %ecx
    shll    $12, %ecx
    xorl    %ecx, %r13d
    addl    $1, %r14d               /* merges++ */

    movl    (%r11,%r9,8), %ecx      /* rku */
    movl    (%r11,%rax,8), %edx     /* rkv */
    cmpl    %edx, %ecx
    jb      .Llt
    ja      .Lgt
    movl    %r9d, (%r10,%rax,8)     /* par[rv] = ru */
    addl    $1, %ecx
    movl    %ecx, (%r11,%r9,8)      /* rnk[ru] = rku + 1 */
    jmp     .Lnext
.Llt:
    movl    %eax, (%r10,%r9,8)      /* par[ru] = rv */
    jmp     .Lnext
.Lgt:
    movl    %r9d, (%r10,%rax,8)     /* par[rv] = ru */
    jmp     .Lnext

.Lsame_root:
    imull   $16777619, %r13d, %r13d
    xorl    %r9d, %r13d
    addl    $1, %r15d               /* cycles++ */

.Lnext:
    subq    $1, %rsi
    jnz     .Ledge_loop

.Ldone:
    movq    56(%rsp), %rax
    movq    %rax, 0(%rsp)           /* par */
    movq    64(%rsp), %rax
    movq    %rax, 8(%rsp)           /* rnk */
    movl    %r13d, %eax
    movq    %rax, 16(%rsp)          /* acc */
    movl    %r14d, %eax
    movq    %rax, 24(%rsp)          /* merges */
    movl    %r15d, %eax
    movq    %rax, 32(%rsp)          /* cycles */
    movl    %ebx, %eax
    movq    %rax, 40(%rsp)          /* seed */

    movq    48(%rsp), %rdi          /* ctx */
    movl    $0x27, %esi             /* cid DS */
    movq    %rsp, %rdx
    movl    $6, %ecx
    callq   p111_rt_ctor

    addq    $88, %rsp
    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    retq
    .size "$direct.run_edges", .-"$direct.run_edges"
