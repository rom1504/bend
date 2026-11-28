/* p1_crc32_isel.S — Causal Hand-ASM Probe #1 (Bucket #1: ISEL_ADDR_BRANCH, 59.2% log-gap)
 * Target: unseen_oracle_w19/u6_crc32_lut ($direct.run_rounds, 99.8% of runtime, 91.8% ISEL_ADDR_BRANCH)
 *
 * Compiler property isolated:
 *   1. Hoist .rodata 16-entry nibble LUT base pointer into %r10 (eliminating per-nibble RIP-rel lea)
 *   2. Scaled-index addressing (%r10,%rax,4) + hoist buf base pointer into %r11
 *   3. 4x loop unrolling over 65536 U32 elements (0 redundant movs, 0 loop spills)
 *
 * ABI (0 ABI change, linked with unmodified Proven-24 .o + runtime-agy.o):
 *   %rdi = ctx, %rsi = rounds (Nat), %rdx = buf (Array<U32>), %rcx = crc (U32)
 *   Returns %rax = crc ^ 0xffffffff (U32)
 */
    .section .rodata
    .align 16
.Lcrc_lut:
    .long 0, 498536548, 997073096, 651767980
    .long 1994146192, 1802195444, 1303535960, 1342533948
    .long 3988292384, 4027552580, 3604390888, 3412177804
    .long 2607071920, 2261957332, 2685067896, 3183342108

    .text
    .globl "$direct.run_rounds"
    .type "$direct.run_rounds", @function
    .align 16
"$direct.run_rounds":
    movl    %ecx, %eax              /* crc */
    testq   %rsi, %rsi
    jz      .Ldone

    /* Decode buf Array<U32> base pointer once: heap = (%rdi) */
    movq    (%rdi), %r8             /* heap */
    movq    %rdx, %r11
    shlq    $24, %r11
    shrq    $24, %r11
    testq   %rdx, %rdx
    jns     1f
    movq    (%r8,%r11,8), %r11
    shrq    $24, %r11
1:
    leaq    (%r8,%r11,8), %r11      /* %r11 = buf base (u64 slots, low 32b = U32) */
    leaq    .Lcrc_lut(%rip), %r10   /* %r10 = .rodata LUT base */

    .align 16
.Lround_loop:
    movq    %r11, %r8               /* ptr = buf */
    leaq    524288(%r11), %r9       /* end = buf + 65536 * 8 */

    .align 16
.Lscan_loop:
    /* Element 0 */
    xorl    (%r8), %eax
    movl    %eax, %edx
    andl    $15, %edx
    shrl    $4, %eax
    xorl    (%r10,%rdx,4), %eax
    movl    %eax, %edx
    andl    $15, %edx
    shrl    $4, %eax
    xorl    (%r10,%rdx,4), %eax

    /* Element 1 */
    xorl    8(%r8), %eax
    movl    %eax, %edx
    andl    $15, %edx
    shrl    $4, %eax
    xorl    (%r10,%rdx,4), %eax
    movl    %eax, %edx
    andl    $15, %edx
    shrl    $4, %eax
    xorl    (%r10,%rdx,4), %eax

    /* Element 2 */
    xorl    16(%r8), %eax
    movl    %eax, %edx
    andl    $15, %edx
    shrl    $4, %eax
    xorl    (%r10,%rdx,4), %eax
    movl    %eax, %edx
    andl    $15, %edx
    shrl    $4, %eax
    xorl    (%r10,%rdx,4), %eax

    /* Element 3 */
    xorl    24(%r8), %eax
    movl    %eax, %edx
    andl    $15, %edx
    shrl    $4, %eax
    xorl    (%r10,%rdx,4), %eax
    movl    %eax, %edx
    andl    $15, %edx
    shrl    $4, %eax
    xorl    (%r10,%rdx,4), %eax

    addq    $32, %r8
    cmpq    %r9, %r8
    jb      .Lscan_loop

    subq    $1, %rsi
    jnz     .Lround_loop

.Ldone:
    xorl    $0xffffffff, %eax
    retq
    .size "$direct.run_rounds", .-"$direct.run_rounds"
