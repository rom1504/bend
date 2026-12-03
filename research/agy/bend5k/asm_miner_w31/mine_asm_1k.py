#!/usr/bin/env python3
"""Wave 31 Track: 1,040-Kernel 4-Way Differential Soundness + Automated ASM Diff Miner.

Runs on Proven-30 (`/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2`),
pinned to CPU 3 (`taskset -c 3`):
  1. Generates 1,040 deterministic `(C, Bend)` pairs via `gen_corpus_1k.py`.
  2. In checkpointed batches (default batch=80, max 2 compile workers, low RSS):
     - Compiles `gcc-10 -O2`, `gcc-10 -O3 -march=native`, `bend5k_o2 -O0`, `bend5k_o2 -O2`.
     - Verifies 4-way bit-identical U32 checksums (`C-O2 == C-O3 == Bend-O0 == Bend-O2`).
     - Flags any `-O0` vs `-O2` soundness bug immediately.
     - Benchmarks all passing kernels sequentially on CPU 3 (1 warmup + 3 timed runs).
     - Disassembles (`objdump -d`) hot loops of BOTH `bend5k -O2` and `gcc -O3-nat`
       for ALL 1,040 kernels and extracts structural assembly signatures.
     - Cleans batch temp binaries immediately to keep `/tmp/agy_w31_am*` tiny.
  3. Clusters all slow kernels (`> 2.0x` C-O3) by exact dominant assembly root cause
     and computes the Pareto breakdown across all 1,040 programs.
  4. Writes `results_1k.json`.
"""
from __future__ import annotations

import argparse
import collections
import datetime
import json
import math
import os
import re
import shutil
import statistics
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parents[3]
sys.path.insert(0, str(HERE))
from gen_corpus_1k import generate_all_1k  # noqa: E402

COMPILER = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RUNTIME = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
SCRATCH_ROOT = Path("/tmp/agy_w31_am_run")

RSS_RUNNER_C = r"""
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

int main(int argc, char **argv) {
  if (argc < 2) return 2;
  struct timespec t0, t1;
  clock_gettime(CLOCK_MONOTONIC, &t0);
  pid_t pid = vfork();
  if (pid == 0) {
    execvp(argv[1], &argv[1]);
    _exit(127);
  }
  int status = 0;
  struct rusage ru;
  if (wait4(pid, &status, 0, &ru) < 0) return 3;
  clock_gettime(CLOCK_MONOTONIC, &t1);
  double ms = (double)(t1.tv_sec - t0.tv_sec) * 1000.0 + (double)(t1.tv_nsec - t0.tv_nsec) * 1e-6;
  fprintf(stderr, "RSS_RUNNER_METRICS %.3f %ld\n", ms, (long)ru.ru_maxrss);
  if (WIFEXITED(status)) return WEXITSTATUS(status);
  return 1;
}
"""


def geomean(vals: list[float]) -> float | None:
    pos = [v for v in vals if v > 0.0]
    if not pos:
        return None
    return round(math.exp(sum(math.log(v) for v in pos) / len(pos)), 4)


def percentile(vals: list[float], p: float) -> float | None:
    if not vals:
        return None
    s = sorted(vals)
    idx = (len(s) - 1) * p
    lo = int(math.floor(idx))
    hi = int(math.ceil(idx))
    if lo == hi:
        return round(s[lo], 4)
    return round(s[lo] + (s[hi] - s[lo]) * (idx - lo), 4)


def summarize_ratios(ratios: list[float]) -> dict[str, Any]:
    if not ratios:
        return {"n": 0}
    return {
        "n": len(ratios),
        "geomean": geomean(ratios),
        "median": round(statistics.median(ratios), 4),
        "p75": percentile(ratios, 0.75),
        "p90": percentile(ratios, 0.90),
        "p95": percentile(ratios, 0.95),
        "min": round(min(ratios), 4),
        "max": round(max(ratios), 4),
        "le_1x": sum(1 for r in ratios if r <= 1.0),
        "le_2x": sum(1 for r in ratios if r <= 2.0),
        "le_3x": sum(1 for r in ratios if r <= 3.0),
        "gt_2x": sum(1 for r in ratios if r > 2.0),
        "gt_5x": sum(1 for r in ratios if r > 5.0),
        "gt_10x": sum(1 for r in ratios if r > 10.0),
    }


def run_cmd(cmd: list[str], cwd: Path | None = None, timeout_s: float = 25.0) -> tuple[bool, str, str]:
    try:
        p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=timeout_s)
    except subprocess.TimeoutExpired:
        return False, "", f"TIMEOUT after {timeout_s}s"
    if p.returncode != 0:
        err = (p.stderr or p.stdout or "").strip()
        return False, p.stdout.strip(), f"EXIT {p.returncode}: {err[:300]}"
    return True, p.stdout.strip(), ""


def run_timed(runner: Path, cmd: list[str], cpu: str, timeout_s: float = 20.0) -> tuple[bool, str, float, int, str]:
    full = [str(runner), "taskset", "-c", cpu, *cmd]
    try:
        p = subprocess.run(full, capture_output=True, text=True, timeout=timeout_s)
    except subprocess.TimeoutExpired:
        return False, "", 0.0, 0, f"TIMEOUT after {timeout_s}s"
    ms = 0.0
    rss = 0
    for ln in p.stderr.splitlines():
        if ln.startswith("RSS_RUNNER_METRICS "):
            parts = ln.split()
            ms = float(parts[1])
            rss = int(parts[2])
    if p.returncode != 0:
        return False, p.stdout.strip(), ms, rss, f"EXIT {p.returncode}: {(p.stderr or p.stdout)[:200]}"
    return True, p.stdout.strip(), ms, rss, ""


# ---------------------------------------------------------------------------
# Automated Hot-Loop objdump -d Miner
# ---------------------------------------------------------------------------

FUNC_HDR_RE = re.compile(r"^([0-9a-f]+)\s+<([^>]+)>:")
INSN_RE = re.compile(r"^\s*([0-9a-f]+):\s+([a-z][a-z0-9]*)(?:\s+(.*))?$")
JMP_TGT_RE = re.compile(r"^([0-9a-f]+)\s+<")

SIMD_PACKED_MNEMS = {
    "vaddps", "vsubps", "vmulps", "vdivps", "vfmadd132ps", "vfmadd213ps", "vfmadd231ps",
    "vfmsub132ps", "vfmsub213ps", "vfmsub231ps", "vfnmadd132ps", "vfnmadd213ps", "vfnmadd231ps",
    "vmovaps", "vmovups", "vmovdqu", "vmovdqa", "vmovdqa32", "vmovdqu32",
    "vpaddd", "vpsubd", "vpmulld", "vpxor", "vpand", "vpor", "vpslld", "vpsrld", "vpcmpgtd",
    "vpblendvb", "vblendvps", "vmaxps", "vminps", "vpmaxud", "vpminud", "vpshufd", "vpbroadcastd",
    "vbroadcastss", "vgatherdps", "vpgatherdd", "vpcmpeqd", "vpandn", "vperm2i128", "vextracti128",
    "addps", "subps", "mulps", "divps", "movaps", "movups", "movdqu", "movdqa",
    "paddd", "psubd", "pmulld", "pxor", "pand", "por", "pslld", "psrld", "pcmpgtd", "pshufd",
    "maxps", "minps", "pmaxud", "pminud", "pcmpeqd", "pandn", "blendvps", "pblendvb",
}
SCALAR_FP_MNEMS = {
    "addss", "subss", "mulss", "divss", "maxss", "minss", "sqrtss", "ucomiss", "comiss",
    "vaddss", "vsubss", "vmulss", "vdivss", "vmaxss", "vminss", "vsqrtss", "vucomiss",
    "vfmadd132ss", "vfmadd213ss", "vfmadd231ss", "movss", "vmovss",
}
COND_JMP = {"je", "jne", "ja", "jae", "jb", "jbe", "jg", "jge", "jl", "jle", "js", "jns", "jc", "jnc", "jp", "jnp"}
CMOV_MNEMS = {"cmova", "cmovae", "cmovb", "cmovbe", "cmove", "cmovne", "cmovg", "cmovge", "cmovl", "cmovle", "cmovs", "cmovns", "cmovc", "cmovnc"}
SETCC_MNEMS = {"seta", "setae", "setb", "setbe", "sete", "setne", "setg", "setge", "setl", "setle", "sets", "setns"}
SHIFT_MASK_MNEMS = {"shl", "shll", "shlq", "shr", "shrl", "shrq", "sar", "sarl", "sarq", "and", "andl", "andq", "or", "orl", "orq"}
MOV_MNEMS = {"mov", "movl", "movq", "movb", "movw", "movslq", "movzbl", "movzwl", "movss", "movsd", "movd", "vmovss", "vmovsd", "vmovd", "movaps", "vmovaps"}


def parse_objdump(bin_path: str) -> dict[str, list[tuple[int, str, str]]]:
    ok, out, _ = run_cmd(["objdump", "-d", "--no-show-raw-insn", bin_path], timeout_s=15.0)
    if not ok:
        return {}
    funcs: dict[str, list[tuple[int, str, str]]] = {}
    cur: str | None = None
    for ln in out.splitlines():
        mh = FUNC_HDR_RE.match(ln)
        if mh:
            cur = mh.group(2)
            funcs[cur] = []
            continue
        if cur is not None:
            mi = INSN_RE.match(ln)
            if mi:
                addr = int(mi.group(1), 16)
                mnem = mi.group(2)
                ops = (mi.group(3) or "").strip()
                funcs[cur].append((addr, mnem, ops))
    return funcs


def find_loops(insns: list[tuple[int, str, str]]) -> list[tuple[int, int]]:
    if not insns:
        return []
    addr_to_idx = {a: i for i, (a, _, _) in enumerate(insns)}
    loops: list[tuple[int, int]] = []
    for i, (a, mnem, ops) in enumerate(insns):
        if mnem in COND_JMP or mnem == "jmp":
            mt = JMP_TGT_RE.match(ops)
            if mt:
                tgt = int(mt.group(1), 16)
                if tgt in addr_to_idx and addr_to_idx[tgt] <= i:
                    loops.append((addr_to_idx[tgt], i))
    return loops


def is_fnv_checksum_loop(loop: list[tuple[int, str, str]]) -> bool:
    if len(loop) > 16:
        return False
    return any("0x1000193" in o for _, _, o in loop)


def is_zero_init_loop(loop: list[tuple[int, str, str]]) -> bool:
    if len(loop) > 10:
        return False
    mnems = {m for _, m, _ in loop}
    if "rep" in mnems or "stos" in mnems:
        return True
    has_alu = any(m in ("imul", "imull", "xor", "xorl", "shl", "shr", "vaddps", "vmulps", "vpaddd", "vpmulld", "addss", "mulss") for m in mnems)
    return (not has_alu) and len(loop) <= 6


def extract_compute_hot_loop(
    insns: list[tuple[int, str, str]],
    kernel_id: str = "",
    is_bend: bool = False,
) -> list[tuple[int, str, str]]:
    """Select the primary compute innermost loop, skipping FNV-1a checksum epilogues,
    tiny zero-init loops, and Bend's cold slow-path fallback loops (after first `retq`).
    """
    if not insns:
        return []
    loops = find_loops(insns)
    if not loops:
        return insns[:80]

    first_ret_idx = next((i for i, (_, m, _) in enumerate(insns) if m in ("ret", "retq")), len(insns))

    # Identify innermost loops (no other loop strictly contained inside them)
    innermost: list[tuple[int, int]] = []
    for lo, hi in loops:
        if hi - lo < 2:
            continue
        has_child = any((lo < lo2 and hi2 < hi and (hi2 - lo2) >= 2) for lo2, hi2 in loops)
        if not has_child:
            innermost.append((lo, hi))
    if not innermost:
        innermost = loops

    # Score candidates
    scored: list[tuple[tuple[int, ...], tuple[int, int]]] = []
    for lo, hi in innermost:
        body = insns[lo : hi + 1]
        is_chk = 1 if (is_fnv_checksum_loop(body) and "s312_xor" not in kernel_id) else 0
        is_zinit = 1 if is_zero_init_loop(body) else 0
        nesting = sum(1 for lo2, hi2 in loops if lo2 < lo and hi < hi2)
        if is_bend:
            # In bend5k_o2 loop-versioning, fast-path loop precedes first `retq`;
            # cold slow-path fallback loop sits after `retq` and calls `p111_rt_*`.
            is_fast_path = 1 if hi < first_ret_idx else 0
            has_rt_call = 1 if any(m in ("call", "callq") and "p111_rt_" in o for _, m, o in body) else 0
            scored.append(((is_fast_path, 1 - has_rt_call, 1 - is_chk, 1 - is_zinit, hi - lo), (lo, hi)))
        else:
            scored.append(((1 - is_chk, 1 if nesting > 0 else 0, 1 - is_zinit, hi - lo), (lo, hi)))
    scored.sort(key=lambda x: x[0], reverse=True)
    lo, hi = scored[0][1]
    return insns[lo : hi + 1]


def classify_loop_insns(loop: list[tuple[int, str, str]]) -> dict[str, Any]:
    n = max(1, len(loop))
    raw_n = len(loop)
    simd_vec = sum(
        1 for _, m, o in loop
        if (m in SIMD_PACKED_MNEMS or ("%ymm" in o))
        and not m.endswith("ss") and not m.endswith("sd")
    )
    scalar_fp = sum(1 for _, m, _ in loop if m in SCALAR_FP_MNEMS)
    calls = [o for _, m, o in loop if m in ("call", "callq")]
    rt_calls = sum(1 for o in calls if ("p111_rt_" in o or "bend_rt_" in o or "rt_" in o))
    non_rt_calls = len(calls) - rt_calls
    spills = sum(1 for _, m, o in loop if ("(%rbp)" in o or "(%rsp)" in o) and m not in ("lea",))
    jccs = sum(1 for _, m, _ in loop if m in COND_JMP)
    cmps = sum(1 for _, m, _ in loop if m in ("cmp", "cmpl", "cmpq", "test", "testl", "testq", "ucomiss", "vucomiss"))
    cmovs = sum(1 for _, m, _ in loop if m in CMOV_MNEMS or m.startswith("cmov") or m in SETCC_MNEMS)
    movs = sum(1 for _, m, _ in loop if m in MOV_MNEMS)
    shift_mask = sum(1 for _, m, _ in loop if m in SHIFT_MASK_MNEMS)
    tag_shifts = sum(
        1 for _, m, o in loop
        if m in ("shr", "shrq", "shl", "shlq") and ("$0x38" in o or "$0x18" in o or "$0x30" in o)
    )
    divs = sum(1 for _, m, _ in loop if m in ("div", "divl", "idiv", "idivl"))
    leas = sum(1 for _, m, _ in loop if m == "lea")

    # Detect array null/mask guard pattern inside loop: `test %r, %r` followed by `je`
    null_guards = 0
    for i in range(max(0, raw_n - 1)):
        m0, o0 = loop[i][1], loop[i][2]
        m1 = loop[i + 1][1]
        if m0 in ("test", "testq") and m1 == "je":
            parts = [p.strip() for p in o0.split(",")]
            if len(parts) == 2 and parts[0] == parts[1]:
                null_guards += 1

    return {
        "n_insns": raw_n,
        "rt_calls": rt_calls,
        "non_rt_calls": non_rt_calls,
        "n_calls": len(calls),
        "call_targets": calls[:6],
        "stack_spills": spills,
        "spill_density": round(spills / n, 4),
        "jcc_count": jccs,
        "cmp_count": cmps,
        "branch_density": round((jccs + cmps) / n, 4),
        "cmov_count": cmovs,
        "simd_vec": simd_vec,
        "scalar_fp": scalar_fp,
        "mov_count": movs,
        "mov_density": round(movs / n, 4),
        "shift_mask_count": shift_mask,
        "shift_mask_density": round(shift_mask / n, 4),
        "tag_shifts": tag_shifts,
        "null_guards": null_guards,
        "div_count": divs,
        "lea_count": leas,
        "snippet": [f"{m:8s} {o}".strip() for _, m, o in loop[:20]],
    }


def analyze_binary_pair(kid: str, co3_path: str, bo2_path: str) -> dict[str, Any]:
    c_funcs = parse_objdump(co3_path)
    b_funcs = parse_objdump(bo2_path)

    c_fn = "kernel" if ("kernel" in c_funcs and len(c_funcs["kernel"]) > 4) else "main"
    c_loop = extract_compute_hot_loop(c_funcs.get(c_fn, []), kid)

    # Bend hot function: prefer actual `loop_<N>` functions (NOT `after_loop_<N>`, NOT `init_`).
    loop_fn_re = re.compile(r"(?:^|\.)loop_\d+$")
    b_loop_fns = [
        (name, insns) for name, insns in b_funcs.items()
        if loop_fn_re.search(name)
        and "init_" not in name
        and not name.startswith("p111_rt_")
    ]
    b_candidates = b_loop_fns if b_loop_fns else [
        (name, insns) for name, insns in b_funcs.items()
        if any(tag in name for tag in ("loop_", "step_", "fn_kernel"))
        and "init_" not in name
        and "after_loop" not in name
        and not name.startswith("p111_rt_")
    ]

    # Detect which loop_<N> functions are called by another loop_<M> (i.e., nested inside an outer loop!)
    called_by_outer_loop: set[str] = set()
    for nm, ins in b_candidates:
        for _, m, o in ins:
            if m in ("call", "callq"):
                for tgt_nm, _ in b_candidates:
                    if tgt_nm != nm and f"<{tgt_nm}>" in o:
                        called_by_outer_loop.add(tgt_nm)

    b_fn = ""
    b_loop: list[tuple[int, str, str]] = []
    if b_candidates:
        best_score = (-1, -1, -1, -1, -1, -1)
        for nm, ins in b_candidates:
            lp = extract_compute_hot_loop(ins, kid, is_bend=True)
            if not lp:
                continue
            has_back = 1 if len(find_loops(ins)) > 0 else 0
            is_chk = 1 if (is_fnv_checksum_loop(lp) and "s312_xor" not in kid) else 0
            is_zinit = 1 if is_zero_init_loop(lp) else 0
            calls_inner_loop = 1 if any(
                m in ("call", "callq") and re.search(r"<[^>]*\.loop_\d+>", o) and f"<{nm}>" not in o
                for _, m, o in lp
            ) else 0
            is_nested = 1 if nm in called_by_outer_loop else 0
            # Priority: innermost (doesn't call another loop), non-checksum, nested inside outer loop,
            # has backward branch, non-zero-init, larger body
            sc = (1 - calls_inner_loop, 1 - is_chk, is_nested, has_back, 1 - is_zinit, len(lp))
            if sc > best_score:
                best_score = sc
                b_fn = nm
                b_loop = lp

    c_stat = classify_loop_insns(c_loop)
    b_stat = classify_loop_insns(b_loop)

    all_b_rt_calls = 0
    all_b_other_calls = 0
    all_b_insns = 0
    for nm, ins in b_candidates:
        all_b_insns += len(ins)
        for _, m, o in ins:
            if m in ("call", "callq"):
                if "p111_rt_" in o or "bend_rt_" in o:
                    all_b_rt_calls += 1
                else:
                    all_b_other_calls += 1

    return {
        "c_hot_fn": c_fn,
        "b_hot_fn": b_fn,
        "c_loop": c_stat,
        "b_loop": b_stat,
        "insns_ratio": round(b_stat["n_insns"] / max(1, c_stat["n_insns"]), 3),
        "all_b_kernel_insns": all_b_insns,
        "all_b_rt_calls": all_b_rt_calls,
        "all_b_other_calls": all_b_other_calls,
    }


def classify_root_cause(rec: dict[str, Any]) -> str:
    """Assign each slow kernel (> 2.0x O3) to its exact dominant assembly root cause."""
    asm = rec.get("asm") or {}
    bl = asm.get("b_loop") or {}
    cl = asm.get("c_loop") or {}
    b_n = max(1, bl.get("n_insns", 1))
    b_rt = bl.get("rt_calls", 0)
    b_calls = bl.get("n_calls", 0)
    b_spills = bl.get("stack_spills", 0)
    b_spill_d = bl.get("spill_density", 0.0)
    b_tag = bl.get("tag_shifts", 0)
    b_guards = bl.get("null_guards", 0)
    b_jcc = bl.get("jcc_count", 0)
    c_jcc = cl.get("jcc_count", 0)
    c_cmov = cl.get("cmov_count", 0)
    b_cmov = bl.get("cmov_count", 0)
    c_simd = cl.get("simd_vec", 0)
    b_simd = bl.get("simd_vec", 0)

    # 1. Runtime or non-inlined calls inside the hot loop (Array/RT/CPS/helper call overhead)
    if b_rt > 0:
        return "C1_RT_CALL_IN_HOT_LOOP"
    if b_calls > 0:
        return "C2_NON_INLINED_CALL_IN_LOOP"

    # 2. Heavy stack spilling / register pressure in hot loop (6..16 live vars, multi-array state)
    if b_spills >= 8 or (b_spills >= 4 and b_spill_d >= 0.14):
        return "C3_STACK_SPILLS_REG_PRESSURE"

    # 3. Missing SIMD auto-vectorization (C-O3 uses AVX2/SSE packed ops, Bend-O2 is scalar)
    if c_simd >= 2 and b_simd == 0:
        return "C4_MISSING_SIMD_VECTORIZATION"

    # 4. Per-iteration array null/mask guards & tag/unbox checks not hoisted (LICM / array-guard hoisting)
    if b_tag >= 2 or b_guards >= 2:
        return "C5_ARRAY_GUARD_AND_TAG_CHECKS"

    # 5. Conditional branch chains / missing cmov / jump-table dispatch
    if (b_jcc >= 4 and b_jcc > c_jcc + 1) or (c_cmov >= 2 and b_cmov == 0 and b_jcc >= 2):
        return "C6_BRANCH_DISPATCH_AND_CMOV"

    # 6. Scalar codegen density: redundant movs, missing LICM/CSE/unrolling/SIB
    return "C7_SCALAR_MOV_UNROLL_ILP"


# ---------------------------------------------------------------------------
# Compile, Soundness, Benchmark
# ---------------------------------------------------------------------------

def compile_and_check_one(item: dict[str, Any], bin_dir: Path) -> dict[str, Any]:
    kid = item["id"]
    c_path = Path(item["c_path"])
    b_path = Path(item["bend_path"])

    co2 = bin_dir / f"{kid}_co2"
    co3 = bin_dir / f"{kid}_co3"
    bo0_o = bin_dir / f"{kid}_bo0.o"
    bo0 = bin_dir / f"{kid}_bo0"
    bo2_o = bin_dir / f"{kid}_bo2.o"
    bo2 = bin_dir / f"{kid}_bo2"

    rec: dict[str, Any] = {
        "id": kid,
        "family": item["family"],
        "subcat": item["subcat"],
        "dtype": item["dtype"],
        "zero_unsafe": item["zero_unsafe"],
        "c_loc": item["c_loc"],
        "bend_loc": item["bend_loc"],
        "status": "OK",
        "error": "",
    }
    if "meta" in item:
        rec["meta"] = item["meta"]

    ok, _, err = run_cmd(["gcc-10", "-O2", "-ffp-contract=off", str(c_path), "-lm", "-o", str(co2)])
    if not ok:
        rec["status"] = "C_O2_COMPILE_FAIL"
        rec["error"] = err
        return rec
    ok, _, err = run_cmd(["gcc-10", "-O3", "-march=native", "-ffp-contract=off", str(c_path), "-lm", "-o", str(co3)])
    if not ok:
        rec["status"] = "C_O3_COMPILE_FAIL"
        rec["error"] = err
        return rec
    ok, _, err = run_cmd(["timeout", "20", str(COMPILER), "-O0", str(b_path), "-o", str(bo0_o)], cwd=REPO_ROOT, timeout_s=25.0)
    if not ok:
        rec["status"] = "BEND_O0_COMPILE_FAIL"
        rec["error"] = err
        return rec
    ok, _, err = run_cmd(["gcc-10", "-O2", str(bo0_o), str(RUNTIME), "-lm", "-lpthread", "-o", str(bo0)])
    if not ok:
        rec["status"] = "BEND_O0_LINK_FAIL"
        rec["error"] = err
        return rec
    ok, _, err = run_cmd(["timeout", "20", str(COMPILER), "-O2", str(b_path), "-o", str(bo2_o)], cwd=REPO_ROOT, timeout_s=25.0)
    if not ok:
        rec["status"] = "BEND_O2_COMPILE_FAIL"
        rec["error"] = err
        return rec
    ok, _, err = run_cmd(["gcc-10", "-O2", str(bo2_o), str(RUNTIME), "-lm", "-lpthread", "-o", str(bo2)])
    if not ok:
        rec["status"] = "BEND_O2_LINK_FAIL"
        rec["error"] = err
        return rec

    rts = ["+RTS", "--threads", "1", "--gpu", "off", "-RTS"]
    ok_c2, out_c2, err_c2 = run_cmd([str(co2)], timeout_s=15.0)
    ok_c3, out_c3, err_c3 = run_cmd([str(co3)], timeout_s=15.0)
    ok_b0, out_b0, err_b0 = run_cmd([str(bo0), *rts], timeout_s=30.0)
    ok_b2, out_b2, err_b2 = run_cmd([str(bo2), *rts], timeout_s=20.0)

    if not (ok_c2 and ok_c3 and ok_b0 and ok_b2):
        rec["status"] = "RUNTIME_FAIL"
        rec["error"] = f"c2={err_c2} c3={err_c3} b0={err_b0} b2={err_b2}"
        return rec

    chk_c2 = out_c2.split()[0] if out_c2 else ""
    chk_c3 = out_c3.split()[0] if out_c3 else ""
    chk_b0 = out_b0.split()[0] if out_b0 else ""
    chk_b2 = out_b2.split()[0] if out_b2 else ""
    rec["checksums"] = {"c_o2": chk_c2, "c_o3": chk_c3, "b_o0": chk_b0, "b_o2": chk_b2}

    if chk_c2 != chk_c3:
        rec["status"] = "C_O3_MISMATCH"
    elif chk_c2 == chk_b0 and chk_b0 != chk_b2:
        rec["status"] = "O2_MISCOMPILE"
    elif chk_c2 != chk_b0 and chk_b0 == chk_b2:
        rec["status"] = "O0_O2_BOTH_MISMATCH"
    elif chk_c2 != chk_b0 and chk_c2 != chk_b2:
        rec["status"] = "ALL_MISMATCH"
    elif chk_c2 != chk_b2:
        rec["status"] = "O2_MISMATCH"
    else:
        rec["status"] = "PASS"

    # Disassemble hot loops for ALL passing kernels right here
    if rec["status"] == "PASS":
        rec["asm"] = analyze_binary_pair(kid, str(co3), str(bo2))
        rec["_bins"] = {"co2": str(co2), "co3": str(co3), "bo2": str(bo2)}

    # Remove bo0 binaries immediately
    for p in (bo0_o, bo0, bo2_o):
        try:
            p.unlink(missing_ok=True)
        except OSError:
            pass
    return rec


def benchmark_one(runner: Path, rec: dict[str, Any], cpu: str, runs: int) -> None:
    bins = rec["_bins"]
    rts = ["+RTS", "--threads", "1", "--gpu", "off", "-RTS"]

    def time_it(cmd: list[str]) -> tuple[float, int]:
        run_timed(runner, cmd, cpu)
        ts = []
        rss_max = 0
        for _ in range(runs):
            ok, _, ms, rss, _ = run_timed(runner, cmd, cpu)
            if ok:
                ts.append(ms)
                rss_max = max(rss_max, rss)
        return (round(statistics.median(ts), 3) if ts else 0.0), rss_max

    c2_ms, _ = time_it([bins["co2"]])
    c3_ms, c3_rss = time_it([bins["co3"]])
    b2_ms, b2_rss = time_it([bins["bo2"], *rts])

    rec["c_o2_ms"] = c2_ms
    rec["c_o3_ms"] = c3_ms
    rec["bend_o2_ms"] = b2_ms
    rec["ratio_vs_c_o2"] = round(b2_ms / max(0.05, c2_ms), 4)
    rec["ratio_vs_c_o3"] = round(b2_ms / max(0.05, c3_ms), 4)
    rec["c_o3_rss_kb"] = c3_rss
    rec["bend_o2_rss_kb"] = b2_rss


def aggregate_results(records: list[dict[str, Any]], elapsed_s: float, cpu: str) -> dict[str, Any]:
    status_counts = collections.Counter(r["status"] for r in records)
    passed = [r for r in records if r["status"] == "PASS" and "ratio_vs_c_o3" in r]
    r_o2 = [r["ratio_vs_c_o2"] for r in passed]
    r_o3 = [r["ratio_vs_c_o3"] for r in passed]

    by_family: dict[str, Any] = {}
    for fam in sorted({r["family"] for r in passed}):
        sub = [r for r in passed if r["family"] == fam]
        by_family[fam] = {
            "n": len(sub),
            "vs_c_o2": summarize_ratios([r["ratio_vs_c_o2"] for r in sub]),
            "vs_c_o3": summarize_ratios([r["ratio_vs_c_o3"] for r in sub]),
        }

    by_subcat: dict[str, Any] = {}
    for sc in sorted({r["subcat"] for r in passed}):
        sub = [r for r in passed if r["subcat"] == sc]
        by_subcat[sc] = {
            "n": len(sub),
            "vs_c_o2": summarize_ratios([r["ratio_vs_c_o2"] for r in sub]),
            "vs_c_o3": summarize_ratios([r["ratio_vs_c_o3"] for r in sub]),
        }

    # State-pressure sweep breakdown (6..16 live vars)
    by_state_vars: dict[str, Any] = {}
    for nv in (6, 8, 10, 12, 14, 16):
        sub = [r for r in passed if (r.get("meta") or {}).get("n_state") == nv]
        if sub:
            by_state_vars[f"s{nv}"] = summarize_ratios([r["ratio_vs_c_o3"] for r in sub])

    # Pareto clustering on all slow kernels (> 2.0x C-O3)
    slow = [r for r in passed if r["ratio_vs_c_o3"] > 2.0]
    clusters: dict[str, list[dict[str, Any]]] = collections.defaultdict(list)
    for r in slow:
        cid = classify_root_cause(r)
        r["root_cause"] = cid
        clusters[cid].append(r)

    total_log_slowdown = sum(math.log2(r["ratio_vs_c_o3"]) for r in slow) or 1.0
    pareto: list[dict[str, Any]] = []
    for cid, items in clusters.items():
        ratios = [r["ratio_vs_c_o3"] for r in items]
        log_sum = sum(math.log2(x) for x in ratios)
        items_sorted = sorted(items, key=lambda x: x["ratio_vs_c_o3"], reverse=True)
        pareto.append({
            "cluster": cid,
            "count": len(items),
            "pct_of_slow": round(100.0 * len(items) / max(1, len(slow)), 2),
            "pct_of_all": round(100.0 * len(items) / max(1, len(passed)), 2),
            "log_slowdown_share_pct": round(100.0 * log_sum / total_log_slowdown, 2),
            "impact_score": round(log_sum, 2),
            "geomean_vs_o3": geomean(ratios),
            "median_vs_o3": round(statistics.median(ratios), 4),
            "p90_vs_o3": percentile(ratios, 0.90),
            "max_vs_o3": round(max(ratios), 4),
            "avg_b_insns": round(statistics.mean(r["asm"]["b_loop"]["n_insns"] for r in items), 1),
            "avg_c_insns": round(statistics.mean(r["asm"]["c_loop"]["n_insns"] for r in items), 1),
            "avg_b_spills": round(statistics.mean(r["asm"]["b_loop"]["stack_spills"] for r in items), 1),
            "avg_b_calls": round(statistics.mean(r["asm"]["b_loop"]["n_calls"] for r in items), 2),
            "avg_b_guards": round(statistics.mean(r["asm"]["b_loop"]["null_guards"] for r in items), 2),
            "top_exemplars": [
                {
                    "id": x["id"],
                    "family": x["family"],
                    "subcat": x["subcat"],
                    "c_o3_ms": x["c_o3_ms"],
                    "bend_o2_ms": x["bend_o2_ms"],
                    "ratio_vs_c_o3": x["ratio_vs_c_o3"],
                    "b_insns": x["asm"]["b_loop"]["n_insns"],
                    "c_insns": x["asm"]["c_loop"]["n_insns"],
                    "b_spills": x["asm"]["b_loop"]["stack_spills"],
                    "b_calls": x["asm"]["b_loop"]["n_calls"],
                    "b_rt_calls": x["asm"]["b_loop"]["rt_calls"],
                    "b_guards": x["asm"]["b_loop"]["null_guards"],
                    "b_tag_shifts": x["asm"]["b_loop"]["tag_shifts"],
                    "c_simd_vec": x["asm"]["c_loop"]["simd_vec"],
                    "b_jcc": x["asm"]["b_loop"]["jcc_count"],
                    "c_jcc": x["asm"]["c_loop"]["jcc_count"],
                    "b_hot_fn": x["asm"]["b_hot_fn"],
                }
                for x in items_sorted[:8]
            ],
        })
    pareto.sort(key=lambda x: x["impact_score"], reverse=True)

    # Strip large snippets from non-slow records to keep results_1k.json compact (~1-2 MB)
    compact_records = []
    for r in records:
        cr = {k: v for k, v in r.items() if k != "_bins"}
        if "asm" in cr and cr.get("ratio_vs_c_o3", 0.0) <= 2.0:
            asm_c = dict(cr["asm"])
            asm_c["c_loop"] = {k: v for k, v in asm_c["c_loop"].items() if k != "snippet"}
            asm_c["b_loop"] = {k: v for k, v in asm_c["b_loop"].items() if k != "snippet"}
            cr["asm"] = asm_c
        compact_records.append(cr)

    return {
        "timestamp_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "compiler": str(COMPILER),
        "cpu": cpu,
        "elapsed_s": round(elapsed_s, 1),
        "total_kernels": len(records),
        "status_counts": dict(status_counts),
        "soundness_bugs": [r for r in compact_records if r["status"] != "PASS"],
        "overall_vs_c_o2": summarize_ratios(r_o2),
        "overall_vs_c_o3": summarize_ratios(r_o3),
        "by_family": by_family,
        "by_subcat": by_subcat,
        "by_state_vars": by_state_vars,
        "slow_gt_2x_count": len(slow),
        "pareto_clusters": pareto,
        "top_30_slowest": [
            {
                "id": x["id"],
                "family": x["family"],
                "subcat": x["subcat"],
                "c_o2_ms": x["c_o2_ms"],
                "c_o3_ms": x["c_o3_ms"],
                "bend_o2_ms": x["bend_o2_ms"],
                "ratio_vs_c_o2": x["ratio_vs_c_o2"],
                "ratio_vs_c_o3": x["ratio_vs_c_o3"],
                "root_cause": x.get("root_cause", ""),
                "b_insns": x["asm"]["b_loop"]["n_insns"],
                "c_insns": x["asm"]["c_loop"]["n_insns"],
            }
            for x in sorted(passed, key=lambda r: r["ratio_vs_c_o3"], reverse=True)[:30]
        ],
        "records": compact_records,
    }


def main() -> int:
    global COMPILER, SCRATCH_ROOT
    ap = argparse.ArgumentParser()
    ap.add_argument("--cpu", default="3")
    ap.add_argument("--workers", type=int, default=2, help="Compile workers (keep <= 2 per RAM discipline)")
    ap.add_argument("--batch", type=int, default=60)
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--limit", type=int, default=0, help="Limit number of kernels (0 = all)")
    ap.add_argument("--resume", action="store_true", help="Resume from checkpoint jsonl")
    ap.add_argument("--compiler", default=str(COMPILER), help="Path to bend5k compiler binary")
    ap.add_argument("--scratch", default=str(SCRATCH_ROOT), help="Scratch directory")
    ap.add_argument("--out-json", default=str(HERE / "results_1k.json"))
    args = ap.parse_args()

    COMPILER = Path(args.compiler)
    SCRATCH_ROOT = Path(args.scratch)
    t_start = time.time()
    corpus_dir = SCRATCH_ROOT / "corpus"
    bin_dir = SCRATCH_ROOT / "bin"
    ckpt_path = SCRATCH_ROOT / "checkpoint.jsonl"
    SCRATCH_ROOT.mkdir(parents=True, exist_ok=True)
    bin_dir.mkdir(parents=True, exist_ok=True)

    # Compile tiny rss_runner
    runner_c = SCRATCH_ROOT / "rss_runner.c"
    runner = SCRATCH_ROOT / "rss_runner"
    runner_c.write_text(RSS_RUNNER_C)
    ok, _, err = run_cmd(["gcc-10", "-O2", str(runner_c), "-o", str(runner)])
    if not ok:
        raise RuntimeError(f"Failed to compile rss_runner: {err}")

    manifest = generate_all_1k(corpus_dir)
    if args.limit > 0:
        manifest = manifest[: args.limit]
    print(f"[mine_asm_1k] Corpus ready: {len(manifest)} kernels (workers={args.workers}, cpu={args.cpu}, runs={args.runs})", flush=True)

    done_map: dict[str, dict[str, Any]] = {}
    if args.resume and ckpt_path.exists():
        for ln in ckpt_path.read_text().splitlines():
            if ln.strip():
                r = json.loads(ln)
                done_map[r["id"]] = r
        print(f"[mine_asm_1k] Resumed {len(done_map)} completed kernels from checkpoint", flush=True)
    else:
        ckpt_path.unlink(missing_ok=True)

    pending = [m for m in manifest if m["id"] not in done_map]
    total = len(manifest)

    for b_start in range(0, len(pending), args.batch):
        batch = pending[b_start : b_start + args.batch]
        batch_recs: list[dict[str, Any]] = []

        if args.workers <= 1:
            for item in batch:
                batch_recs.append(compile_and_check_one(item, bin_dir))
        else:
            with ThreadPoolExecutor(max_workers=args.workers) as ex:
                futs = {ex.submit(compile_and_check_one, item, bin_dir): item for item in batch}
                for fut in as_completed(futs):
                    batch_recs.append(fut.result())

        # Preserve manifest order within batch & benchmark strictly sequentially on CPU 3
        order_idx = {item["id"]: i for i, item in enumerate(batch)}
        batch_recs.sort(key=lambda r: order_idx[r["id"]])

        with ckpt_path.open("a") as ck:
            for rec in batch_recs:
                if rec["status"] == "PASS":
                    benchmark_one(runner, rec, args.cpu, args.runs)
                    # Clean binaries for this kernel immediately
                    for bp in rec.get("_bins", {}).values():
                        try:
                            Path(bp).unlink(missing_ok=True)
                        except OSError:
                            pass
                    rec.pop("_bins", None)
                else:
                    print(f"  [SOUNDNESS/FAIL] {rec['id']}: {rec['status']} {rec.get('error', '')[:120]}", flush=True)
                done_map[rec["id"]] = rec
                ck.write(json.dumps(rec) + "\n")

        n_done = len(done_map)
        n_pass = sum(1 for r in done_map.values() if r["status"] == "PASS")
        n_fail = n_done - n_pass
        elapsed = time.time() - t_start
        rate = n_done / max(0.1, elapsed)
        eta = (total - n_done) / max(0.01, rate)
        print(
            f"[mine_asm_1k] {n_done}/{total} done (PASS={n_pass}, FAIL={n_fail}) "
            f"elapsed={elapsed:.1f}s rate={rate:.2f}/s eta={eta:.0f}s",
            flush=True,
        )

    # Assemble in manifest order
    all_records = [done_map[m["id"]] for m in manifest if m["id"] in done_map]
    summary = aggregate_results(all_records, time.time() - t_start, args.cpu)
    out_p = Path(args.out_json)
    out_p.write_text(json.dumps(summary, indent=2))
    print(f"[mine_asm_1k] Wrote {out_p} ({out_p.stat().st_size / 1024:.1f} KB)", flush=True)
    print(
        f"[mine_asm_1k] SUMMARY: PASS={summary['status_counts'].get('PASS', 0)}/{summary['total_kernels']} | "
        f"vs O2 geomean={summary['overall_vs_c_o2'].get('geomean')}x | "
        f"vs O3 geomean={summary['overall_vs_c_o3'].get('geomean')}x | "
        f"slow(>2x)={summary['slow_gt_2x_count']}",
        flush=True,
    )
    for cl in summary["pareto_clusters"]:
        print(
            f"  {cl['cluster']:32s} N={cl['count']:3d} ({cl['pct_of_slow']:5.1f}% slow) "
            f"log_share={cl['log_slowdown_share_pct']:5.1f}% geo={cl['geomean_vs_o3']:.2f}x",
            flush=True,
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
