# Wave 26 Soundness Root-Cause Report: `s1_embench_aha_mont64` `-O2` Miscompilation

## Summary

- **Bug Class:** Wrong destination virtual register (`cond` instead of `cd`) in `x64_emit_ops_cmov` fallback paths (`selfhost/bend5k/x64.bend` lines **1303** and **1312**).
- **Affected File (unowned by Track 4 — patch provided below):** `selfhost/bend5k/x64.bend` (+0 LOC, 2-token fix).
- **Symptom:** Whenever an `-O2` basic block ends with one (`ICmp{+cd, ...}`) or two (`ICmp{+t1, ...}`, `ICmp{+cd, 0, ...}`) trailing comparisons immediately before a `cmov`-eligible branch diamond (`TBr{+cond, tb, eb}` followed by single-`ICopy` `tb`/`eb` blocks) where **`cd != cond`**, `x64_emit_ops_cmov` falls back to emitting `x64_emit_cmp_go(..., cond, ...)` instead of `x64_emit_cmp_go(..., cd, ...)`.
- **Double Corruption:**
  1. The comparison result intended for `cd` is written into **`cond`**, clobbering the branch condition register before `x64_emit_cmov_sel` tests it.
  2. The true destination **`cd`** is never written at all, so if `cd` is used as `vt` or `ve` of the `cmov` (or downstream), the `cmov` reads an uninitialized/stale register!
- **Why `s1_embench_aha_mont64` hit it:** In `modul64_loop`, calling `bool_or(U32.is_ne(t_sign, 0), u64_ge(nxhi, nxlo, zh, zl))` inlined `bool_not(u64_lt(...))` as a trailing `ICmp{cd=v_ge, cop=0, l=v_lt, r=0}` right before the inlined `bool_or` diamond `TBr{cond=v_t, tb, eb}` (with LICM-hoisted `1` making both arms single-`ICopy`). Because `cd` (`v_ge`) != `cond` (`v_t`), line 1303 wrote `v_ge` into `v_t` (`r14`) and left `v_ge` (`r15`) uninitialized. Inlining branchless `U32` comparisons avoided the trailing `ICmp` + `cmov` diamond with `cd != cond`.

---

## Exact Root Cause (`selfhost/bend5k/x64.bend`)

In `x64_emit_ops_cmov` (`selfhost/bend5k/x64.bend:1299-1335`):

1. **Line 1303 (single trailing `ICmp`):**
   - Pattern: `Con{ICmp{+cd, +cop, +l, +r}, Nil{}}`
   - Fast path fuses `ICmp` + `cmov` when `cop < 6 && cd == cond && uc[cd] == 1`.
   - Fallback (`else` branch) mistakenly passed **`cond`** instead of **`cd`** as the destination vreg to `x64_emit_cmp_go`.
2. **Line 1312 (double trailing `ICmp`, e.g., negated comparison `!(a < b)`):**
   - Pattern: `Con{ICmp{+t1, +cop1, +l1, +r1}, Con{ICmp{+cd, 0, +l2, +r2}, Nil{}}}`
   - Fast path fuses both `ICmp`s + `cmov` when `cop1 < 6 && l2 == t1 && cd == cond && uc[t1] == 1 && uc[cd] == 1 && r2 == 0`.
   - Fallback (`else` branch) mistakenly passed **`cond`** instead of **`cd`** as the destination vreg to the outer `x64_emit_cmp_go`.
3. Note: Line 1332 (4-op `abs` pattern) and `x64_emit_ops_fused` line 1122 (`TBr` fusion) already pass `cd` / `dst` correctly. All other `x64_emit_cmp_go` call sites in `x64.bend` were audited and verified clean.

### Exact Unified Diff (ready to apply to `selfhost/bend5k/x64.bend`)

```diff
diff --git a/selfhost/bend5k/x64.bend b/selfhost/bend5k/x64.bend
index ad9af78f..1b886515 100644
--- a/selfhost/bend5k/x64.bend
+++ b/selfhost/bend5k/x64.bend
@@ -1300,7 +1300,7 @@ def x64_emit_ops_cmov(+ctx: X64Ctx, +fn_map: RaVec<String>, +reuse: RaVec<Bool>,
   match ops step:
     case Nil{} X64Step{_, _, _, _, st}: x64_emit_cmov_sel(ctx, cond, dst, vt, ve, j1, nxt, st)
     case Con{_, t} X64Step{1n+p, cs, fcs, xm0, st}: x64_emit_ops_cmov(ctx, fn_map, reuse, t, X64Step{p, cs, fcs, xm0, st}, uc, cond, dst, vt, ve, j1, nxt)
-    case Con{ICmp{+cd, +cop, +l, +r}, Nil{}} X64Step{0n, +cs, _, _, X64Acc{+acc, +lbl, +cold}}: low_if(X64Acc, Bool.and(Bool.and(U32.is_lt(cop, 6), U32.is_eq(cd, cond)), U32.is_eq(ra_vec_get(U32, x64_ctx_vd(ctx), 0, cd, uc), 1)), _ => x64_cmov_cc_go(ctx, cs, cop, x64_cmp_cc(cop), l, r, dst, vt, ve, j1, nxt, acc, lbl, cold), _ => x64_emit_cmov_sel(ctx, cond, dst, vt, ve, j1, nxt, X64Acc{x64_emit_cmp_go(ctx, cs, U32.is_ge(cop, 6), cond, cop, l, r, acc), lbl, cold}))
+    case Con{ICmp{+cd, +cop, +l, +r}, Nil{}} X64Step{0n, +cs, _, _, X64Acc{+acc, +lbl, +cold}}: low_if(X64Acc, Bool.and(Bool.and(U32.is_lt(cop, 6), U32.is_eq(cd, cond)), U32.is_eq(ra_vec_get(U32, x64_ctx_vd(ctx), 0, cd, uc), 1)), _ => x64_cmov_cc_go(ctx, cs, cop, x64_cmp_cc(cop), l, r, dst, vt, ve, j1, nxt, acc, lbl, cold), _ => x64_emit_cmov_sel(ctx, cond, dst, vt, ve, j1, nxt, X64Acc{x64_emit_cmp_go(ctx, cs, U32.is_ge(cop, 6), cd, cop, l, r, acc), lbl, cold}))
     case Con{ICmp{+t1, +cop1, +l1, +r1}, Con{ICmp{+cd, 0, +l2, +r2}, Nil{}}} X64Step{0n, +cs, _, _, X64Acc{+acc, +lbl, +cold}}:
       +vd = x64_ctx_vd(ctx)
       low_if(X64Acc,
@@ -1309,7 +1309,7 @@ def x64_emit_ops_cmov(+ctx: X64Ctx, +fn_map: RaVec<String>, +reuse: RaVec<Bool>,
             U32.is_eq(x64_const_val(ctx, cs, r2), 1))),
         _ => x64_cmov_cc_go(ctx, cs, cop1, U32.xor(x64_cmp_cc(cop1), 1), l1, r1, dst, vt, ve, j1, nxt, acc, lbl, cold),
         _ => x64_emit_cmov_sel(ctx, cond, dst, vt, ve, j1, nxt,
-          X64Acc{x64_emit_cmp_go(ctx, x64_clr_const(vd, t1, cs), False{}, cond, 0, l2, r2, x64_emit_cmp_go(ctx, cs, U32.is_ge(cop1, 6), t1, cop1, l1, r1, acc)),
+          X64Acc{x64_emit_cmp_go(ctx, x64_clr_const(vd, t1, cs), False{}, cd, 0, l2, r2, x64_emit_cmp_go(ctx, cs, U32.is_ge(cop1, 6), t1, cop1, l1, r1, acc)),
             lbl, cold}))
     case Con{ICmp{+t1, 2, +lx, +rc},
       Con{IBin{+d1, 1, +l1, +r1}, Con{IBin{+d2, 1, +l2, +r2}, Con{ICmp{+cd, 0, +lc, +rz}, Nil{}}}}} X64Step{0n, +cs, _, _, X64Acc{+acc, +lbl, +cold}}:
```

---

## Disassembly Evidence (`modul64_loop` `-O2`, before fix)

```asm
   3b876: test   %r13,%r13            ; v_t = (t_sign != 0)
   3b879: mov    $0x0,%r14d
   3b87f: setne  %r14b                ; v_t stored in r14
   ...
   ; inlined u64_lt(nxhi, nxlo, zh, zl) -> r13 (with r15 only written in nxhi == zh branch)
   ...
   3b8b6: xor    %r14d,%r14d          ; BUG (line 1303): bool_not(v_lt) writes to cond (r14) instead of cd (r15)!
   3b8b9: test   %r13,%r13            ; clobbers v_t in r14 AND leaves v_ge (r15) uninitialized!
   3b8bc: sete   %r14b
   3b8c0: test   %r14,%r14            ; x64_emit_cmov_sel tests clobbered r14
   3b8c3: mov    %r15,%r13            ; reads stale/uninitialized r15
   3b8c6: cmovne %rsi,%r13            ; r13 = (r14 != 0) ? 1 : r15
```

---

## Minimal Reproducers (`<25` lines each) & Stress Matrix

All variants below were tested against upstream JS (`research/agy/locked_bun.sh`), unpatched `bend5k_o2` (`-O0` and `-O2`), and the locally patched 3-stage self-hosted `s2` (`-O0` and `-O2`) on CPU 3:

| Variant | Bug Path | Upstream JS | Unpatched `-O0` | Unpatched `-O2` | Patched `-O0` | Patched `-O2` |
|---|---|---:|---:|---:|---:|---:|
| `repro1` (`modul64_loop` + `u64_ge`/`bool_or`) | Line 1303 | `875080356` | `875080356` | **`3284185528` (FAIL)** | `875080356` | **`875080356` (PASS)** |
| `min3` (38-line `Nat` loop + `u64_ge`/`bool_or`) | Line 1303 | `201031020` | `201031020` | **`1766349324` (FAIL)** | `201031020` | **`201031020` (PASS)** |
| `tiny_1303_u32` (19-line single trailing `ICmp`) | Line 1303 | `4194083904` | `4194083904` | **`230517100` (FAIL)** | `4194083904` | **`4194083904` (PASS)** |
| `tiny_1312_u32` (23-line double trailing `ICmp`) | Line 1312 | `892318336` | `892318336` | **`2206843678` (FAIL)** | `892318336` | **`892318336` (PASS)** |
| `tiny_flt` (19-line `F32.is_lt` trailing `ICmp`) | Line 1303 (`F32`) | *(F32)* | `26388259` | **`40894384` (FAIL)** | `26388259` | **`26388259` (PASS)** |
| `stress_6live` (6 live `U32`s across `Bool` helper) | Control | `126434074` | `126434074` | `126434074` | `126434074` | `126434074` (PASS) |
| `stress_8live` (8 live `U32`s across `Bool` helpers) | Control | `0` | `0` | `0` | `0` | `0` (PASS) |
| `stress_nested_bool` (`bool_or`/`bool_and`/`bool_not`) | Line 1303/1312 | `2249704192` | `2249704192` | **`1805271748` (FAIL)** | `2249704192` | **`2249704192` (PASS)** |
| `stress_u32_f32` (`U32`+`F32` live across `Bool` helper) | Line 1312 (`F32`) | *(F32)* | `127` | **`131` (FAIL)** | `127` | **`127` (PASS)** |

---

## Verification of Patch on CPU 3

- **Upstream check-only (`locked_bun.sh --check-only`):** `ALL PROOFS CHECK` (10 modules, 1,189,985 bytes).
- **3-stage bit-identical `-O2` self-host (`s1 -> s2 -> s3`):**
  - `s1.o`: `3acbc96cfb1fcd201e7962a8ea29da69a7ddc3e0a5ef975dc791ae061327801f`
  - `s2.o`: `3acbc96cfb1fcd201e7962a8ea29da69a7ddc3e0a5ef975dc791ae061327801f`
  - `s3.o`: `3acbc96cfb1fcd201e7962a8ea29da69a7ddc3e0a5ef975dc791ae061327801f`
- **`law_gate.py`:** `22/22 PASS` (all strict contracts A–E, H–V + 13/13 Generality Matrix).
- **`reg_w22_sound.py` (with 4 new Wave-26 regression cases added):** `32/32 PASS` (29.31s).
- **`check_conformance.py`:** `58/58` (`agree_accept=21`, `agree_reject=37`, 0 disagreements).
- **`run_qual_b5k.py -O0`:** `64/64 PASS` (11.19s).
- **`run_qual_b5k.py -O2`:** `64/64 PASS` (143.40s).

## Integration Note

Per Track 4 file-ownership rules, `selfhost/bend5k/x64.bend` was reverted before commit (`git checkout -- selfhost/bend5k/x64.bend`) to avoid merge conflicts with Track 2. Apply the 2-token diff above to `selfhost/bend5k/x64.bend` during Wave 26 integration; the 4 new regression cases in `research/agy/bend5k/oracle_audit_w22/reg_w22_sound.py` will immediately verify the fix at `-O0` and `-O2`.
