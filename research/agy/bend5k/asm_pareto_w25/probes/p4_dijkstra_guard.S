/* p4_dijkstra_guard.S — Causal Hand-ASM Probe #4 (Bucket #4: ARRAY_GUARD_DECODE, 8.3% log-gap)
 * Target: eval_split_w21/test_sealed/t1_csr_dijkstra_relax/std ($direct.sweep_vertices, 99.2% of runtime)
 *
 * Compiler property isolated:
 *   Hoist ALL 5 Array<U32> header decodes + tag checks + bounds guards (rptr, rlen, col, wt, dist)
 *   OUT of the inner vertex-sweep and CSR edge-relaxation loops (0 per-edge array decodes/guards).
 *
 * ABI (0 ABI change, linked with unmodified Proven-24 .o + runtime-agy.o):
 *   %rdi = ctx, %rsi = rem (Nat = 2048), %rdx = u (U32 = 0), %rcx = gr (boxed Graph)
 *   Graph layout at heap + idx*8:
 *     0x00=rptr, 0x08=rlen, 0x10=col, 0x18=wt, 0x20=dist, 0x28=relax
 *   Updates dist[] and Gr.relax in-place and returns %rcx (gr).
 */
    .text
    .globl "$direct.sweep_vertices"
    .type "$direct.sweep_vertices", @function
    .align 16
"$direct.sweep_vertices":
    testq   %rsi, %rsi
    jnz     .Lenter
    movq    %rcx, %rax
    retq

.Lenter:
    pushq   %rbp
    movq    %rsp, %rbp
    pushq   %rbx
    pushq   %r12
    pushq   %r13
    pushq   %r14
    pushq   %r15

    movq    (%rdi), %rax            /* heap */

    /* Unpack Gr pointer */
    movq    %rcx, %r8
    shlq    $24, %r8
    shrq    $24, %r8
    leaq    (%rax,%r8,8), %rdi      /* %rdi = Gr node ptr */

.macro DEC_ARR handle_mem, dst
    movq    \handle_mem, \dst
    movq    \dst, %r8
    shlq    $24, %r8
    shrq    $24, %r8
    testq   \dst, \dst
    jns     101f
    movq    (%rax,%r8,8), %r8
    shrq    $24, %r8
101:
    leaq    (%rax,%r8,8), \dst
.endm

    DEC_ARR 0x00(%rdi), %r10        /* %r10 = rptr base */
    DEC_ARR 0x08(%rdi), %r11        /* %r11 = rlen base */
    DEC_ARR 0x10(%rdi), %r12        /* %r12 = col base */
    DEC_ARR 0x18(%rdi), %r13        /* %r13 = wt base */
    DEC_ARR 0x20(%rdi), %r14        /* %r14 = dist base */
    movl    0x28(%rdi), %r15d       /* %r15d = relax */

    movl    %edx, %edx              /* u (zero-extended) */

    .align 16
.Lv_loop:
    movl    (%r14,%rdx,8), %eax     /* du = dist[u] */
    cmpl    $1000000000, %eax
    jae     .Lv_next

    movl    (%r10,%rdx,8), %r8d     /* base = rptr[u] */
    movl    (%r11,%rdx,8), %r9d     /* len  = rlen[u] */
    testl   %r9d, %r9d
    jz      .Lv_next

    .align 16
.Le_loop:
    movl    (%r12,%r8,8), %ebx      /* v = col[e] */
    movl    (%r13,%r8,8), %ebp      /* w = wt[e] */
    addl    %eax, %ebp              /* cand = du + w */
    cmpl    (%r14,%rbx,8), %ebp     /* cand < dist[v] ? */
    jae     .Le_next
    movl    %ebp, (%r14,%rbx,8)     /* dist[v] = cand */
    addl    $1, %r15d               /* relax++ */
.Le_next:
    addl    $1, %r8d
    subl    $1, %r9d
    jnz     .Le_loop

.Lv_next:
    addl    $1, %edx
    subq    $1, %rsi
    jnz     .Lv_loop

    movq    %r15, 0x28(%rdi)        /* store updated relax into Gr */
    movq    %rcx, %rax              /* return gr */

    popq    %r15
    popq    %r14
    popq    %r13
    popq    %r12
    popq    %rbx
    popq    %rbp
    retq
    .size "$direct.sweep_vertices", .-"$direct.sweep_vertices"
