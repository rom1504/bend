/* p1_hash_early_exit.S — Wave 27 Causal Hand-ASM Probe #1
 * Target: external_c_train_w25/s4_embench_sglib_hash ($direct.run_rounds, 6.78x O3 on Proven-26)
 *
 * Compiler mechanisms isolated (0 ABI change, unmodified 8-byte Array<U32> slots & runtime-agy.o):
 *   1. Loop Fixed-Point / Idempotent-State Early-Exit: break out of find_chain immediately when
 *      found==True or cur==0xFFFFFFFF instead of spinning all 16 Nat iterations.
 *   2. Typed Array<U32> RC-Check Elision: omit dynamic shr $0x39 RC check on keys[cur]/next[cur].
 *   3. Hoisted Array Base Pointers + 0-Spill Register Allocation: decode buckets/keys/next once,
 *      zero loop spills, and skip next[cur] load on key match.
 *
 * ABI:
 *   %rdi=ctx, %rsi=rem, %rdx=r, %rcx=buckets, %r8=keys, %r9=next,
 *   0x10(%rbp)=seed, 0x18(%rbp)=acc -> returns %rax=acc (U32).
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

    /* Decode buckets -> %r10 */
    movq    %rcx, %r10
    shlq    $24, %r10
    shrq    $24, %r10
    testq   %rcx, %rcx
    jns     1f
    movq    (%rax,%r10,8), %r10
    shrq    $24, %r10
1:
    leaq    (%rax,%r10,8), %r10

    /* Decode keys -> %r11 */
    movq    %r8, %r11
    shlq    $24, %r11
    shrq    $24, %r11
    testq   %r8, %r8
    jns     2f
    movq    (%rax,%r11,8), %r11
    shrq    $24, %r11
2:
    leaq    (%rax,%r11,8), %r11

    /* Decode next -> %r12 */
    movq    %r9, %r12
    shlq    $24, %r12
    shrq    $24, %r12
    testq   %r9, %r9
    jns     3f
    movq    (%rax,%r12,8), %r12
    shrq    $24, %r12
3:
    leaq    (%rax,%r12,8), %r12

    /* Live across rounds:
     *   %r10 = buckets_base, %r11 = keys_base, %r12 = next_base
     *   %r13d = seed, %r14d = acc, %r15d = r
     *   0(%rsp) = rem
     */
    movl    0x10(%rbp), %r13d       /* seed */
    movl    0x18(%rbp), %r14d       /* acc */
    movl    %edx, %r15d             /* r */
    movq    %rsi, 0(%rsp)           /* rem */

    testq   %rsi, %rsi
    jz      .Ldone

    .align 16
.Lround_loop:
    /* 1. clear_buckets(64n, 0, buckets): fill 64 8-byte slots with 0xFFFFFFFF */
    xorl    %eax, %eax
    movq    $0xffffffff, %rcx
    .align 16
.Lclear_loop:
    movq    %rcx, (%r10,%rax,8)
    movq    %rcx, 8(%r10,%rax,8)
    movq    %rcx, 16(%r10,%rax,8)
    movq    %rcx, 24(%r10,%rax,8)
    addq    $4, %rax
    cmpq    $64, %rax
    jb      .Lclear_loop

    /* 2. insert_loop(256n): %ebx = used, %ebp_save -> use 8(%rsp) for rem_ins or %rsi */
    xorl    %ebx, %ebx              /* used = 0 */
    movl    $256, %esi              /* rem_ins = 256 */
    .align 16
.Lins_loop:
    imull   $1664525, %r13d, %r13d
    addl    $1013904223, %r13d      /* seed = s1 */
    movl    %r13d, %ecx
    andl    $1023, %ecx             /* key = s1 & 1023 */
    movl    %ecx, %r8d
    andl    $63, %r8d               /* bidx = key & 63 */
    movl    (%r10,%r8,8), %edx      /* head = buckets[bidx] */
    movl    %edx, %eax              /* cur = head */
    cmpl    $-1, %eax
    je      .Lins_do_insert
    movl    $16, %r9d               /* max 16 chain steps */
.Lins_find:
    cmpl    %ecx, (%r11,%rax,8)     /* keys[cur] == key? */
    je      .Lins_next              /* EARLY EXIT on found! */
    movl    (%r12,%rax,8), %eax     /* cur = next[cur] */
    cmpl    $-1, %eax
    je      .Lins_do_insert         /* EARLY EXIT on null! */
    decl    %r9d
    jnz     .Lins_find
.Lins_do_insert:
    movq    %rcx, (%r11,%rbx,8)     /* keys[used] = key */
    movq    %rdx, (%r12,%rbx,8)     /* next[used] = head */
    movq    %rbx, (%r10,%r8,8)      /* buckets[bidx] = used */
    incl    %ebx                    /* used++ */
.Lins_next:
    decl    %esi
    jnz     .Lins_loop

    /* 3. query_loop(256n): %esi = q (0..255), %edi = hits */
    xorl    %edi, %edi              /* hits = 0 */
    xorl    %esi, %esi              /* q = 0 */
    movl    %r15d, %ecx             /* key_raw = q*5 + r (starts at r) */
    .align 16
.Lqry_loop:
    movl    %ecx, %r8d
    andl    $1023, %r8d             /* key = (q*5 + r) & 1023 */
    movl    %r8d, %edx
    andl    $63, %edx               /* bidx = key & 63 */
    movl    (%r10,%rdx,8), %eax     /* cur = buckets[bidx] */
    cmpl    $-1, %eax
    je      .Lqry_next              /* EARLY EXIT on empty bucket! */
    movl    $16, %r9d
.Lqry_find:
    cmpl    %r8d, (%r11,%rax,8)     /* keys[cur] == key? */
    je      .Lqry_hit               /* EARLY EXIT on hit! */
    movl    (%r12,%rax,8), %eax     /* cur = next[cur] */
    cmpl    $-1, %eax
    je      .Lqry_next              /* EARLY EXIT on null! */
    decl    %r9d
    jnz     .Lqry_find
    jmp     .Lqry_next
.Lqry_hit:
    leal    1(%rdi,%r8,1), %edi     /* hits += key + 1 */
.Lqry_next:
    addl    $5, %ecx
    incl    %esi
    cmpl    $256, %esi
    jb      .Lqry_loop

    /* 4. acc = ((acc * 16777619) ^ used) ^ hits */
    imull   $16777619, %r14d, %r14d
    xorl    %ebx, %r14d
    xorl    %edi, %r14d
    incl    %r15d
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
