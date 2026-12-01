/* p2_qsort_inline_hoist.S — Wave 27 Causal Hand-ASM Probe #2
 * Target: external_c_train_w25/s3_embench_sglib_qsort ($direct.run_rounds, 3.47x O3 on Proven-26)
 *
 * Compiler mechanisms isolated (0 ABI change, unmodified 8-byte Array<U32> slots & runtime-agy.o):
 *   1. Single-Call-Site Recursive Loop Inlining: inline scan_l and scan_r into part_loop
 *      (eliminates 100% of CALL_PROLOGUE 10.3% callee-save push/pop + call/ret churn per swap).
 *   2. Cross-Loop Array Header LICM + Typed Array<U32> RC-Check Elision: decode arr/slo/shi
 *      bases once (eliminates 100% of ARRAY_GUARD_DECODE 21.2%: 6x 20-insn decodes per swap).
 *   3. Immediate Early-Exit on done Flag: break directly on scan/partition termination without
 *      bouncing through loop header for a wasted iteration.
 *
 * ABI:
 *   %rdi=ctx, %rsi=rem, %rdx=arr, %rcx=slo, %r8=shi, %r9=seed, 0x10(%rbp)=acc
 *   -> returns %rax=acc (U32).
 */
    .text
    .globl "$direct.run_rounds"
    .type "$direct.run_rounds", @function
    .align 16
"$direct.run_rounds":
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    pushq   %r14
    pushq   %r15
    subq    $24, %rsp               /* 6*8+8=56; +24=80 (16-aligned) */

    movq    (%rdi), %rax            /* heap base */

    /* Decode arr -> %r10 */
    movq    %rdx, %r10
    shlq    $24, %r10
    shrq    $24, %r10
    testq   %rdx, %rdx
    jns     1f
    movq    (%rax,%r10,8), %r10
    shrq    $24, %r10
1:
    leaq    (%rax,%r10,8), %r10

    /* Decode slo -> %r11 */
    movq    %rcx, %r11
    shlq    $24, %r11
    shrq    $24, %r11
    testq   %rcx, %rcx
    jns     2f
    movq    (%rax,%r11,8), %r11
    shrq    $24, %r11
2:
    leaq    (%rax,%r11,8), %r11

    /* Decode shi -> %r12 */
    movq    %r8, %r12
    shlq    $24, %r12
    shrq    $24, %r12
    testq   %r8, %r8
    jns     3f
    movq    (%rax,%r12,8), %r12
    shrq    $24, %r12
3:
    leaq    (%rax,%r12,8), %r12

    /* Persistent across rounds:
     *   %r10 = arr, %r11 = slo, %r12 = shi
     *   %r13d = seed, %r14d = acc
     *   0(%rsp) = rem
     */
    movl    %r9d, %r13d             /* seed */
    movl    0x10(%rbp), %r14d       /* acc */
    movq    %rsi, 0(%rsp)           /* rem */

    testq   %rsi, %rsi
    jz      .Ldone

    .align 16
.Lround_loop:
    /* 1. fill_arr(256n) */
    xorl    %eax, %eax
    .align 16
.Lfill_loop:
    imull   $1664525, %r13d, %r13d
    addl    $1013904223, %r13d
    movl    %r13d, %ecx
    andl    $65535, %ecx
    movq    %rcx, (%r10,%rax,8)
    incq    %rax
    cmpq    $256, %rax
    jb      .Lfill_loop

    /* 2. Iterative Quicksort with inlined scan_l/scan_r + hoisted arr/slo/shi */
    movq    $0, (%r11)              /* slo[0] = 0 */
    movq    $255, (%r12)            /* shi[0] = 255 */
    movl    $1, %ebx                /* sp = 1 */

    .align 16
.Lqs_loop:
    decl    %ebx                    /* sp-- */
    movl    (%r11,%rbx,8), %r8d     /* lo = slo[sp] */
    movl    (%r12,%rbx,8), %r9d     /* hi = shi[sp] */
    leal    (%r8d,%r9d,1), %eax
    shrl    $1, %eax                /* mid = (lo + hi) >> 1 */
    movl    (%r10,%rax,8), %r15d    /* piv = arr[mid] */

    movl    %r8d, %esi              /* i = lo */
    movl    %r9d, %edi              /* j = hi */

    .align 16
.Lpart_loop:
    /* Inlined scan_l: while arr[i] < piv: i++ */
    movl    (%r10,%rsi,8), %ecx
    cmpl    %r15d, %ecx
    jae     .Lscan_r
.Lscan_l_loop:
    incl    %esi
    movl    (%r10,%rsi,8), %ecx
    cmpl    %r15d, %ecx
    jb      .Lscan_l_loop

.Lscan_r:
    /* Inlined scan_r: while arr[j] > piv: j-- */
    movl    (%r10,%rdi,8), %edx
    cmpl    %r15d, %edx
    jbe     .Lpart_cmp
.Lscan_r_loop:
    decl    %edi
    movl    (%r10,%rdi,8), %edx
    cmpl    %r15d, %edx
    ja      .Lscan_r_loop

.Lpart_cmp:
    cmpl    %edi, %esi              /* i <= j? */
    ja      .Lpart_done
    /* Swap arr[i] (%ecx) and arr[j] (%edx) */
    movq    %rdx, (%r10,%rsi,8)
    movq    %rcx, (%r10,%rdi,8)
    incl    %esi                    /* i++ */
    decl    %edi                    /* j-- */
    cmpl    $256, %edi              /* if j didn't wrap (< 256), continue */
    jb      .Lpart_loop

.Lpart_done:
    /* Push left partition: (j < 256) && (lo < j) */
    cmpl    $256, %edi
    jae     .Lcheck_right
    cmpl    %edi, %r8d              /* lo < j? */
    jae     .Lcheck_right
    movq    %r8, (%r11,%rbx,8)
    movq    %rdi, (%r12,%rbx,8)
    incl    %ebx
.Lcheck_right:
    /* Push right partition: i < hi */
    cmpl    %r9d, %esi              /* i < hi? */
    jae     .Lqs_next
    movq    %rsi, (%r11,%rbx,8)
    movq    %r9, (%r12,%rbx,8)
    incl    %ebx
.Lqs_next:
    testl   %ebx, %ebx
    jnz     .Lqs_loop

    /* 3. chk_loop(16n, step 16) */
    xorl    %eax, %eax
    .align 16
.Lchk_loop:
    imull   $16777619, %r14d, %r14d
    xorl    (%r10,%rax,8), %r14d
    addq    $16, %rax
    cmpq    $256, %rax
    jb      .Lchk_loop

    decq    0(%rsp)
    jnz     .Lround_loop

.Ldone:
    movl    %r14d, %eax
    addq    $24, %rsp
    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    retq
    .size "$direct.run_rounds", .-"$direct.run_rounds"
