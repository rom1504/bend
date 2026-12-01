#!/usr/bin/env python3
"""Wave 27 Track 1: 520-Kernel Differential Fuzzer + Performance & ASM N-Gram Miner.

Runs on Proven-26 (`/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2`),
pinned to CPU 0 (`taskset -c 0`):
  1. Generates 520 deterministic (C, Bend) pairs in `/tmp/agy_c2bend_w27/corpus`.
  2. Compiles all 520 in parallel (4 workers) with:
       - gcc-10 -O2 -ffp-contract=off
       - gcc-10 -O3 -march=native -ffp-contract=off
       - bend5k_o2 -O0
       - bend5k_o2 -O2
  3. Differential soundness check: `C-O2 == C-O3 == Bend-O0 == Bend-O2` bit-for-bit.
     Any mismatch is saved as a minimal reproducer under `bugs/`.
  4. Spot-checks 20 random `.bend` files with `research/agy/locked_bun.sh --check-only`.
  5. Benchmarks all verified pairs sequentially on CPU 0 (1 warmup + 3 timed runs).
  6. Disassembles (`objdump -d`) hot loops of the top-100 slowest kernels (Bend-O2 vs C-O3),
     runs SIGPROF sampling on the top-25 slowest kernels, and ranks the Top-15 missing
     x86-64 codegen idioms / peepholes / loop passes.
"""
from __future__ import annotations

import argparse
import collections
import datetime
import json
import math
import os
import random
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
from gen_corpus import generate_all  # noqa: E402

COMPILER = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RUNTIME = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
LOCKED_BUN = REPO_ROOT / "research/agy/locked_bun.sh"
SIGPROF_SRC = REPO_ROOT / "research/agy/bend5k/asm_pareto_w25/sigprof_sampler.c"
SCRATCH_ROOT = Path("/tmp/agy_c2bend_w27")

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
        "gt_5x": sum(1 for r in ratios if r > 5.0),
        "gt_10x": sum(1 for r in ratios if r > 10.0),
    }


def run_cmd(cmd: list[str], cwd: Path | None = None, timeout_s: float = 60.0, env: dict[str, str] | None = None) -> tuple[bool, str, str]:
    try:
        p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=timeout_s, env=env)
    except subprocess.TimeoutExpired:
        return False, "", f"TIMEOUT after {timeout_s}s"
    if p.returncode != 0:
        err = (p.stderr or p.stdout or "").strip()
        return False, p.stdout.strip(), f"EXIT {p.returncode}: {err[:400]}"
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
        return False, p.stdout.strip(), ms, rss, f"EXIT {p.returncode}: {(p.stderr or p.stdout)[:250]}"
    return True, p.stdout.strip(), ms, rss, ""


def build_and_check_one(item: dict[str, Any], bin_dir: Path) -> dict[str, Any]:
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
    ok, _, err = run_cmd([str(COMPILER), "-O0", str(b_path), "-o", str(bo0_o)], cwd=REPO_ROOT)
    if not ok:
        rec["status"] = "BEND_O0_COMPILE_FAIL"
        rec["error"] = err
        return rec
    ok, _, err = run_cmd(["gcc-10", "-O2", str(bo0_o), str(RUNTIME), "-lm", "-lpthread", "-o", str(bo0)])
    if not ok:
        rec["status"] = "BEND_O0_LINK_FAIL"
        rec["error"] = err
        return rec
    ok, _, err = run_cmd([str(COMPILER), "-O2", str(b_path), "-o", str(bo2_o)], cwd=REPO_ROOT)
    if not ok:
        rec["status"] = "BEND_O2_COMPILE_FAIL"
        rec["error"] = err
        return rec
    ok, _, err = run_cmd(["gcc-10", "-O2", str(bo2_o), str(RUNTIME), "-lm", "-lpthread", "-o", str(bo2)])
    if not ok:
        rec["status"] = "BEND_O2_LINK_FAIL"
        rec["error"] = err
        return rec

    # Run all 4 for differential soundness check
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

    rec["_bins"] = {"co2": str(co2), "co3": str(co3), "bo2": str(bo2)}
    return rec


def benchmark_one(runner: Path, rec: dict[str, Any], cpu: str, runs: int) -> None:
    bins = rec["_bins"]
    rts = ["+RTS", "--threads", "1", "--gpu", "off", "-RTS"]

    def time_it(cmd: list[str]) -> tuple[float, int]:
        # 1 warmup + `runs` timed runs
        run_timed(runner, cmd, cpu)
        ts = []
        rss_max = 0
        for _ in range(runs):
            ok, _, ms, rss, _ = run_timed(runner, cmd, cpu)
            if ok:
                ts.append(ms)
                rss_max = max(rss_max, rss)
        return (round(statistics.median(ts), 3) if ts else 0.0), rss_max

    c2_ms, c2_rss = time_it([bins["co2"]])
    c3_ms, c3_rss = time_it([bins["co3"]])
    b2_ms, b2_rss = time_it([bins["bo2"], *rts])

    rec["c_o2_ms"] = c2_ms
    rec["c_o3_ms"] = c3_ms
    rec["bend_o2_ms"] = b2_ms
    rec["ratio_vs_c_o2"] = round(b2_ms / max(0.05, c2_ms), 4)
    rec["ratio_vs_c_o3"] = round(b2_ms / max(0.05, c3_ms), 4)
    rec["c_o3_rss_kb"] = c3_rss
    rec["bend_o2_rss_kb"] = b2_rss


# ---------------------------------------------------------------------------
# Automated Hot-Loop ASM N-Gram & Idiom Miner
# ---------------------------------------------------------------------------

FUNC_HDR_RE = re.compile(r"^([0-9a-f]+)\s+<([^>]+)>:")
INSN_RE = re.compile(r"^\s*([0-9a-f]+):\s+([a-z][a-z0-9]*)(?:\s+(.*))?$")
JMP_TGT_RE = re.compile(r"^([0-9a-f]+)\s+<")

SIMD_MNEMS = {
    "vaddps", "vsubps", "vmulps", "vdivps", "vfmadd", "vmovaps", "vmovups", "vmovdqu", "vmovdqa",
    "vpaddd", "vpsubd", "vpmulld", "vpxor", "vpand", "vpor", "vpslld", "vpsrld", "vpcmpgtd",
    "vpblendvb", "vblendvps", "vmaxps", "vminps", "vpmaxud", "vpminud", "vpshufd", "vpbroadcastd",
    "vbroadcastss", "vgatherdps", "vpgatherdd", "vmovss", "vaddss", "vmulss", "vsubss", "vdivss",
    "addps", "subps", "mulps", "divps", "movaps", "movups", "movdqu", "movdqa",
    "paddd", "psubd", "pmulld", "pxor", "pand", "por", "pslld", "psrld", "pcmpgtd", "pshufd",
    "maxps", "minps", "pmaxud", "pminud",
}
BIT_IDIOM_MNEMS = {"rol", "ror", "roll", "rorl", "bswap", "popcnt", "tzcnt", "lzcnt", "bsf", "bsr", "bextr", "andn", "shlx", "shrx", "rorx", "blsr", "blsi"}
CMOV_MNEMS = {"cmova", "cmovae", "cmovb", "cmovbe", "cmove", "cmovne", "cmovg", "cmovge", "cmovl", "cmovle", "cmovs", "cmovns", "cmovc", "cmovnc"}
COND_JMP = {"je", "jne", "ja", "jae", "jb", "jbe", "jg", "jge", "jl", "jle", "js", "jns", "jc", "jnc"}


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


def extract_hot_loop(insns: list[tuple[int, str, str]]) -> list[tuple[int, str, str]]:
    """Find the innermost backward-branch loop body in a function (or full function if none)."""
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
    if not loops:
        return insns[:80]
    # Pick innermost loop that has >= 4 instructions (avoid tiny spin/align loops)
    loops.sort(key=lambda lr: (lr[1] - lr[0]))
    for lo, hi in loops:
        if hi - lo >= 3:
            return insns[lo : hi + 1]
    lo, hi = loops[0]
    return insns[lo : hi + 1]


def classify_loop_insns(loop: list[tuple[int, str, str]]) -> dict[str, Any]:
    n = len(loop)
    mnems = [m for _, m, _ in loop]
    c = collections.Counter(mnems)
    simd_vec = sum(1 for _, m, o in loop if m in SIMD_MNEMS and ("%ymm" in o or "%xmm" in o) and not m.endswith("ss") and not m.endswith("sd"))
    simd_any = sum(1 for _, m, _ in loop if m in SIMD_MNEMS)
    bit_ops = sum(1 for _, m, _ in loop if m in BIT_IDIOM_MNEMS)
    cmovs = sum(1 for _, m, _ in loop if m in CMOV_MNEMS or m.startswith("cmov"))
    jccs = sum(1 for _, m, _ in loop if m in COND_JMP)
    calls = [o for _, m, o in loop if m in ("call", "callq")]
    spills = sum(1 for _, m, o in loop if "(%rbp)" in o or "(%rsp)" in o)
    movs = sum(1 for _, m, _ in loop if m in ("mov", "movl", "movq", "movss", "movsd", "movd"))
    leas = sum(1 for _, m, _ in loop if m == "lea")
    sib_mem_alu = sum(1 for _, m, o in loop if m not in ("mov", "movl", "movq", "lea", "movss", "vmovss", "vmovdqu", "vmovups") and ",4)" in o)
    divs = sum(1 for _, m, _ in loop if m in ("div", "divl", "idiv", "idivl"))
    imuls = sum(1 for _, m, _ in loop if m in ("imul", "imull", "mul", "mull"))
    bigrams = collections.Counter(f"{mnems[i]}->{mnems[i+1]}" for i in range(max(0, n - 1)))
    trigrams = collections.Counter(f"{mnems[i]}->{mnems[i+1]}->{mnems[i+2]}" for i in range(max(0, n - 2)))
    return {
        "n_insns": n,
        "simd_vec": simd_vec,
        "simd_any": simd_any,
        "bit_idiom": bit_ops,
        "cmov": cmovs,
        "cond_jmp": jccs,
        "n_calls": len(calls),
        "call_targets": calls[:6],
        "stack_spills": spills,
        "mov_count": movs,
        "lea_count": leas,
        "sib_mem_alu": sib_mem_alu,
        "div_count": divs,
        "imul_count": imuls,
        "top_mnems": c.most_common(6),
        "top_bigrams": bigrams.most_common(5),
        "top_trigrams": trigrams.most_common(3),
        "snippet": [f"{m:8s} {o}".strip() for _, m, o in loop[:28]],
    }


def analyze_binary_pair(rec: dict[str, Any]) -> dict[str, Any]:
    bins = rec["_bins"]
    c_funcs = parse_objdump(bins["co3"])
    b_funcs = parse_objdump(bins["bo2"])

    # C hot function: `kernel` if present, else `main`
    c_fn = "kernel" if "kernel" in c_funcs and len(c_funcs["kernel"]) > 4 else "main"
    c_loop = extract_hot_loop(c_funcs.get(c_fn, []))

    # Bend hot function: find innermost `loop_*` or `step_*` function
    b_candidates = [
        (name, insns) for name, insns in b_funcs.items()
        if any(tag in name for tag in ("loop_", "step_", "fn_kernel")) and "init_" not in name
    ]
    # Prefer the loop with highest numeric suffix (usually innermost loop in CPS emission) or largest loop body
    b_fn = ""
    b_loop: list[tuple[int, str, str]] = []
    if b_candidates:
        # Sort: prefer `loop_` with backward jump, else `step_`
        def score_bfn(kv: tuple[str, list[tuple[int, str, str]]]) -> tuple[int, int, int]:
            nm, ins = kv
            has_back = any(
                (m in COND_JMP or m == "jmp") and JMP_TGT_RE.match(o) and int(JMP_TGT_RE.match(o).group(1), 16) <= a
                for a, m, o in ins
            )
            is_loop = 1 if "loop_" in nm else 0
            # Innermost loop in our generator is emitted BEFORE outer loop (lower id) or check calls
            num_m = re.search(r"(\d+)$", nm)
            num = int(num_m.group(1)) if num_m else 9999
            return (1 if has_back else 0, is_loop, -num)

        b_candidates.sort(key=score_bfn, reverse=True)
        b_fn = b_candidates[0][0]
        b_loop = extract_hot_loop(b_candidates[0][1])

    c_stat = classify_loop_insns(c_loop)
    b_stat = classify_loop_insns(b_loop)

    # Also check all Bend kernel-related functions for total call/spill/div presence
    all_b_calls: list[str] = []
    all_b_insns = 0
    for nm, ins in b_candidates:
        all_b_insns += len(ins)
        for _, m, o in ins:
            if m in ("call", "callq"):
                all_b_calls.append(o)

    return {
        "c_hot_fn": c_fn,
        "b_hot_fn": b_fn,
        "c_loop": c_stat,
        "b_loop": b_stat,
        "loop_size_ratio": round(b_stat["n_insns"] / max(1, c_stat["n_insns"]), 3),
        "all_b_kernel_insns": all_b_insns,
        "all_b_calls": list(dict.fromkeys(all_b_calls))[:10],
    }


def run_sigprof_one(libsigprof: Path, bin_path: str, cpu: str, out_txt: Path) -> dict[str, Any]:
    env = dict(os.environ)
    env["LD_PRELOAD"] = str(libsigprof)
    env["SIGPROF_OUT"] = str(out_txt)
    env["SIGPROF_USEC"] = "50"
    rts = ["+RTS", "--threads", "1", "--gpu", "off", "-RTS"]
    # Run 5x to accumulate samples if fast; keep last or aggregate
    ok, _, _ = run_cmd(["taskset", "-c", cpu, bin_path, *rts], timeout_s=15.0, env=env)
    if not ok or not out_txt.exists():
        return {"ok": False}

    # Map PCs to symbols via nm -n
    ok_nm, nm_out, _ = run_cmd(["nm", "-n", bin_path], timeout_s=10.0)
    syms: list[tuple[int, str]] = []
    if ok_nm:
        for ln in nm_out.splitlines():
            parts = ln.split()
            if len(parts) >= 3 and parts[1] in ("T", "t"):
                try:
                    syms.append((int(parts[0], 16), parts[2]))
                except ValueError:
                    pass

    def resolve(pc: int) -> str:
        lo, hi = 0, len(syms) - 1
        best = "unknown"
        while lo <= hi:
            mid = (lo + hi) // 2
            if syms[mid][0] <= pc:
                best = syms[mid][1]
                lo = mid + 1
            else:
                hi = mid - 1
        return best

    total = 0
    by_sym: collections.Counter[str] = collections.Counter()
    for ln in out_txt.read_text().splitlines():
        if ln.startswith("#"):
            if ln.startswith("# total_samples "):
                total = int(ln.split()[2])
            continue
        parts = ln.split()
        if len(parts) == 2:
            pc = int(parts[0], 16)
            cnt = int(parts[1])
            by_sym[resolve(pc)] += cnt

    top = [(s, c, round(100.0 * c / max(1, sum(by_sym.values())), 1)) for s, c in by_sym.most_common(6)]
    return {"ok": True, "total_samples": total, "top_symbols": top}


# ---------------------------------------------------------------------------
# Top-15 Missing Idiom / Peephole / Pass Detector & Ranker
# ---------------------------------------------------------------------------

IDIOM_DEFS: list[tuple[str, str, str]] = [
    ("IDIOM_01_AUTO_VECTORIZATION_SIMD", "Auto-Vectorization (AVX2/SSE2 SIMD: vaddps/vpaddd/vpmulld/vpxor)",
     "gcc -O3 vectorizes 4-8 lanes per cycle with YMM/XMM SIMD; bend5k emits scalar loop."),
    ("IDIOM_02_CPS_ARRAY_GET_SET_CALL_OVERHEAD", "Non-Inlined Array.get / Array.set / CPS Continuation Calls in Hot Loop",
     "Linear Array.get/Array.set or CPS rd_k/step helpers remain `call`s or tree-dispatch overhead in hot loop."),
    ("IDIOM_03_STACK_FRAME_SPILLS_RBP", "Register Allocator Stack Spills to (%rbp)/(%rsp) in Hot Loop",
     "High live-register pressure or loop-state unpacking spills scalars to stack frame every iteration."),
    ("IDIOM_04_SW_U32_DIVMOD_VS_MAGIC_MUL", "Division/Modulo by Constant (Software U32.divmod vs Magic Multiply-High)",
     "gcc replaces `/ const` and `% const` with 1-2 `imul`/`mul` + shift; bend5k calls software `U32.div`/`U32.mod`."),
    ("IDIOM_05_ROTATE_ROL_ROR_RECOGNITION", "Bitwise Rotate (`(x<<k)|(x>>(32-k))` -> `rol`/`ror`)",
     "gcc folds shift-or pairs into single-cycle `rol`/`ror`; bend5k emits 2 shifts + mov + or."),
    ("IDIOM_06_CMOV_BRANCHLESS_SELECT", "Branchless Conditional Move (`cmov*` / `set*` vs Conditional Branches)",
     "gcc lowers ternary/min/max/clamp/short-if to branchless `cmov`; bend5k emits `je`/`jne` branches or helper calls."),
    ("IDIOM_07_SIB_ADDRESSING_AND_LEA", "x86 SIB Addressing Mode & LEA Strength Reduction (`lea`/`add (%r,%i,4)`)",
     "gcc folds `i*4 + base` and `i*3`/`i*5`/`i*9` into `lea` and memory-operand ALU; bend5k computes explicit shift+add+load."),
    ("IDIOM_08_LOOP_UNROLLING_AND_MULT_ACC", "Loop Unrolling & Multi-Accumulator ILP (2x/4x Unroll)",
     "gcc unrolls short loops 2x-8x to hide latency and amortize branch/counter overhead; bend5k runs 1x scalar."),
    ("IDIOM_09_BIT_INTRINSICS_BSWAP_POPCNT_CTZ", "Hardware Bit Intrinsics (`popcnt`/`tzcnt`/`lzcnt`/`bswap`)",
     "gcc recognizes SWAR popcnt, bswap32, ctz/clz idioms into 1-cycle hardware instructions; bend5k runs full bit/Nat loop."),
    ("IDIOM_10_STRUCT_RECORD_UNBOX_SROA", "Loop-Carried State / Multi-Return Struct Unboxing (SROA)",
     "Loop state records (`St_*`) or `PairU32` structs cause boxing/heap/stack-copy traffic instead of staying in scalar registers."),
    ("IDIOM_11_REDUNDANT_MOV_COALESCING", "Register Coalescing & Redundant `mov` Elimination",
     "Hot loop contains excessive register-to-register `mov` traffic (>=30% of loop insns) from SSA/phi/calling-convention copies."),
    ("IDIOM_12_LICM_LOOP_INVARIANT_HOIST", "Loop-Invariant Code Motion (LICM) & Constant Hoisting",
     "Loop-invariant arithmetic, array base pointers, or invariant loads remain inside inner loop body."),
    ("IDIOM_13_HELPER_INLINING_LEAF_PRED", "Leaf / Predicate / Nested Helper Function Inlining",
     "Small pure helpers (`h_leaf`, `h_pred`, `h_outer`, `tern_*`) are not inlined into the hot loop body."),
    ("IDIOM_14_F32_SCALAR_SSE_TUNING", "F32 Scalar SSE Codegen (Unboxed XMM, `maxss`/`minss`/`andps` fabsf)",
     "F32 loops suffer extra XMM<->GPR bitcast moves, boxed float traffic, or branchy min/max/abs vs SSE `minss`/`maxss`/`andps`."),
    ("IDIOM_15_INDIRECT_GATHER_BOUNDS_TREE", "Indirect Gather/Scatter Array Tree Traversal Overhead",
     "Indirect `a[idx[i]]` / `hist[b] += 1` pays full O(log N) persistent-array tree traversal per access vs flat `(%base,%idx,4)`."),
]


def detect_idioms_for_kernel(rec: dict[str, Any], asm: dict[str, Any] | None) -> list[str]:
    hits: list[str] = []
    subcat = rec["subcat"]
    dtype = rec["dtype"]
    meta = rec.get("meta", {})
    kid = rec["id"]

    if asm:
        cl = asm["c_loop"]
        bl = asm["b_loop"]
        b_calls = " ".join(asm.get("all_b_calls", []) + bl.get("call_targets", []))
        if cl["simd_vec"] >= 2 and bl["simd_vec"] == 0:
            hits.append("IDIOM_01_AUTO_VECTORIZATION_SIMD")
        if bl["n_calls"] >= 1 or "Array" in b_calls or "rd_k" in b_calls or "step_" in b_calls:
            hits.append("IDIOM_02_CPS_ARRAY_GET_SET_CALL_OVERHEAD")
        if bl["stack_spills"] >= 2 and bl["stack_spills"] > cl["stack_spills"]:
            hits.append("IDIOM_03_STACK_FRAME_SPILLS_RBP")
        if "div" in kid or "mod" in kid or "U32.div" in b_calls or "U32.mod" in b_calls or subcat == "div_mod":
            hits.append("IDIOM_04_SW_U32_DIVMOD_VS_MAGIC_MUL")
        if (cl["bit_idiom"] >= 1 and bl["bit_idiom"] == 0 and ("rol" in kid or "ror" in kid or subcat in ("rotate", "crypto_arx"))):
            hits.append("IDIOM_05_ROTATE_ROL_ROR_RECOGNITION")
        if (cl["cmov"] >= 1 and bl["cmov"] == 0) or subcat in ("conditional", "branchless") or meta.get("branch_mode") in ("tern_chain", "if_else", "if1"):
            hits.append("IDIOM_06_CMOV_BRANCHLESS_SELECT")
        if (cl["lea_count"] >= 2 or cl["sib_mem_alu"] >= 1) and (bl["lea_count"] < cl["lea_count"] or bl["sib_mem_alu"] == 0):
            hits.append("IDIOM_07_SIB_ADDRESSING_AND_LEA")
        if asm["loop_size_ratio"] > 1.8 and cl["n_insns"] <= 20 and bl["n_insns"] >= 12:
            hits.append("IDIOM_08_LOOP_UNROLLING_AND_MULT_ACC")
        if any(k in kid for k in ("popcnt", "ctz", "clz", "bswap", "bitrev", "parity")):
            hits.append("IDIOM_09_BIT_INTRINSICS_BSWAP_POPCNT_CTZ")
        if meta.get("helper_mode") == "struct_pair" or "struct_" in kid or meta.get("reg_pressure", 0) >= 6 or "St_" in b_calls:
            hits.append("IDIOM_10_STRUCT_RECORD_UNBOX_SROA")
        if bl["n_insns"] >= 8 and (bl["mov_count"] / max(1, bl["n_insns"])) >= 0.28:
            hits.append("IDIOM_11_REDUNDANT_MOV_COALESCING")
        if subcat == "licm_cse_sr" or "licm" in kid:
            hits.append("IDIOM_12_LICM_LOOP_INVARIANT_HOIST")
        if meta.get("helper_mode") in ("leaf_scalar", "bool_pred", "nested_helper") or "fn_h_" in b_calls or "tern_" in b_calls:
            hits.append("IDIOM_13_HELPER_INLINING_LEAF_PRED")
        if dtype in ("f32", "mixed"):
            hits.append("IDIOM_14_F32_SCALAR_SSE_TUNING")
        if subcat == "indirect" or meta.get("access_mode") == "gather":
            hits.append("IDIOM_15_INDIRECT_GATHER_BOUNDS_TREE")
    else:
        # Fallback static classification for kernels outside top-100 objdump
        if subcat in ("unit_stride", "reduction", "stencil_2d"):
            hits.append("IDIOM_01_AUTO_VECTORIZATION_SIMD")
        if subcat == "div_mod" or "div" in kid or "mod" in kid:
            hits.append("IDIOM_04_SW_U32_DIVMOD_VS_MAGIC_MUL")
        if subcat in ("rotate", "crypto_arx"):
            hits.append("IDIOM_05_ROTATE_ROL_ROR_RECOGNITION")
        if subcat in ("conditional", "branchless") or meta.get("branch_mode") in ("tern_chain", "if_else", "if1"):
            hits.append("IDIOM_06_CMOV_BRANCHLESS_SELECT")
        if any(k in kid for k in ("popcnt", "ctz", "clz", "bswap", "bitrev", "parity")):
            hits.append("IDIOM_09_BIT_INTRINSICS_BSWAP_POPCNT_CTZ")
        if meta.get("helper_mode") == "struct_pair" or meta.get("reg_pressure", 0) >= 6:
            hits.append("IDIOM_10_STRUCT_RECORD_UNBOX_SROA")
        if subcat == "licm_cse_sr":
            hits.append("IDIOM_12_LICM_LOOP_INVARIANT_HOIST")
        if meta.get("helper_mode") in ("leaf_scalar", "bool_pred", "nested_helper"):
            hits.append("IDIOM_13_HELPER_INLINING_LEAF_PRED")
        if dtype in ("f32", "mixed"):
            hits.append("IDIOM_14_F32_SCALAR_SSE_TUNING")
        if subcat == "indirect" or meta.get("access_mode") == "gather":
            hits.append("IDIOM_15_INDIRECT_GATHER_BOUNDS_TREE")
        if meta.get("n_arrays", 1) >= 1 and subcat not in ("bit_idiom", "rotate", "branchless", "div_mod", "bitfield"):
            hits.append("IDIOM_02_CPS_ARRAY_GET_SET_CALL_OVERHEAD")

    return hits


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cpu", default="0")
    ap.add_argument("--workers", type=int, default=4)
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--top-asm", type=int, default=100)
    ap.add_argument("--top-sigprof", type=int, default=25)
    ap.add_argument("--out-json", type=Path, default=HERE / "miner_w27_results.json")
    ap.add_argument("--out-md", type=Path, default=HERE / "REPORT.md")
    args = ap.parse_args()

    t_start = time.time()
    corpus_dir = SCRATCH_ROOT / "corpus"
    bin_dir = SCRATCH_ROOT / "bins"
    sig_dir = SCRATCH_ROOT / "sigprof"
    bin_dir.mkdir(parents=True, exist_ok=True)
    sig_dir.mkdir(parents=True, exist_ok=True)

    print("[1/6] Generating 520 deterministic (C, Bend) pairs...", flush=True)
    manifest = generate_all(corpus_dir)
    n_total = len(manifest)
    print(f"      Generated {n_total} pairs.", flush=True)

    # Compile rss_runner and libsigprof.so
    runner_c = SCRATCH_ROOT / "rss_runner.c"
    runner = SCRATCH_ROOT / "rss_runner"
    runner_c.write_text(RSS_RUNNER_C)
    ok, _, err = run_cmd(["gcc-10", "-O2", str(runner_c), "-o", str(runner)])
    if not ok:
        raise RuntimeError(f"Failed to build rss_runner: {err}")

    libsigprof = SCRATCH_ROOT / "libsigprof.so"
    has_sigprof = False
    if SIGPROF_SRC.exists():
        ok_sp, _, _ = run_cmd(["gcc-10", "-O2", "-shared", "-fPIC", str(SIGPROF_SRC), "-ldl", "-lrt", "-o", str(libsigprof)])
        has_sigprof = ok_sp

    # [2/6] Spot-check 20 random .bend files with locked_bun.sh
    print("[2/6] Spot-checking 20 random .bend files with locked_bun.sh...", flush=True)
    rng = random.Random(27)
    bun_sample = rng.sample(manifest, min(20, n_total))
    bun_results = []
    for m in bun_sample:
        ok_b, _, err_b = run_cmd([str(LOCKED_BUN), "--check-only", m["bend_path"]], cwd=REPO_ROOT)
        bun_results.append({"id": m["id"], "ok": ok_b, "error": err_b})
    bun_pass = sum(1 for r in bun_results if r["ok"])
    print(f"      locked_bun.sh spot-check: {bun_pass}/{len(bun_results)} PASS", flush=True)

    # [3/6] Parallel compile + differential soundness check
    print(f"[3/6] Compiling & differential-fuzzing {n_total} pairs ({args.workers} workers)...", flush=True)
    results: list[dict[str, Any]] = []
    with ThreadPoolExecutor(max_workers=args.workers) as ex:
        futs = {ex.submit(build_and_check_one, item, bin_dir): item for item in manifest}
        done = 0
        for fut in as_completed(futs):
            rec = fut.result()
            results.append(rec)
            done += 1
            if done % 100 == 0 or done == n_total:
                st_cnt = collections.Counter(r["status"] for r in results)
                print(f"      {done}/{n_total} checked: {dict(st_cnt)}", flush=True)
    results.sort(key=lambda r: r["id"])

    # Save any soundness bugs as minimal reproducers in bugs/
    bugs_dir = HERE / "bugs"
    bugs = [r for r in results if r["status"] != "PASS"]
    if bugs:
        bugs_dir.mkdir(parents=True, exist_ok=True)
        for b in bugs:
            kid = b["id"]
            bsub = bugs_dir / kid
            bsub.mkdir(parents=True, exist_ok=True)
            orig = next(m for m in manifest if m["id"] == kid)
            shutil.copy2(orig["c_path"], bsub / f"{kid}.c")
            shutil.copy2(orig["bend_path"], bsub / f"{kid}.bend")
            (bsub / "bug_info.json").write_text(json.dumps({k: v for k, v in b.items() if k != "_bins"}, indent=2))
        print(f"      SAVED {len(bugs)} bug reproducer(s) to {bugs_dir}!", flush=True)
    else:
        print("      ZERO soundness bugs across all 520 pairs (C-O2 == C-O3 == Bend-O0 == Bend-O2)!", flush=True)

    # [4/6] Sequential wall-time benchmark on CPU 0
    passed = [r for r in results if r["status"] == "PASS"]
    print(f"[4/6] Benchmarking {len(passed)} verified pairs sequentially on CPU {args.cpu} ({args.runs} timed runs)...", flush=True)
    t_bench0 = time.time()
    for idx, rec in enumerate(passed, 1):
        benchmark_one(runner, rec, args.cpu, args.runs)
        if idx % 100 == 0 or idx == len(passed):
            elapsed = time.time() - t_bench0
            print(f"      Timed {idx}/{len(passed)} ({elapsed:.1f}s elapsed)", flush=True)

    # [5/6] Automated Hot-Loop ASM N-Gram Diff (top-100 slowest) + SIGPROF (top-25 slowest)
    ranked_slow = sorted(passed, key=lambda r: r.get("ratio_vs_c_o3", 0.0), reverse=True)
    top_asm_recs = ranked_slow[: args.top_asm]
    print(f"[5/6] Disassembling hot loops for top-{len(top_asm_recs)} slowest kernels + SIGPROF on top-{args.top_sigprof}...", flush=True)

    asm_by_id: dict[str, dict[str, Any]] = {}
    bigram_c = collections.Counter()
    bigram_b = collections.Counter()
    mnem_c = collections.Counter()
    mnem_b = collections.Counter()

    for rec in top_asm_recs:
        asm = analyze_binary_pair(rec)
        asm_by_id[rec["id"]] = asm
        for k, v in asm["c_loop"]["top_bigrams"]:
            bigram_c[k] += v
        for k, v in asm["b_loop"]["top_bigrams"]:
            bigram_b[k] += v
        for k, v in asm["c_loop"]["top_mnems"]:
            mnem_c[k] += v
        for k, v in asm["b_loop"]["top_mnems"]:
            mnem_b[k] += v

    sigprof_by_id: dict[str, dict[str, Any]] = {}
    if has_sigprof:
        for rec in ranked_slow[: args.top_sigprof]:
            sp_out = sig_dir / f"{rec['id']}.sigprof"
            sigprof_by_id[rec["id"]] = run_sigprof_one(libsigprof, rec["_bins"]["bo2"], args.cpu, sp_out)

    # [6/6] Rank Top-15 Missing Idioms across entire corpus
    print("[6/6] Ranking Top-15 missing compiler idioms & writing results...", flush=True)
    idiom_hits: dict[str, list[dict[str, Any]]] = {iid: [] for iid, _, _ in IDIOM_DEFS}
    for rec in passed:
        hits = detect_idioms_for_kernel(rec, asm_by_id.get(rec["id"]))
        rec["idioms"] = hits
        for h in hits:
            idiom_hits[h].append(rec)

    ranked_idioms: list[dict[str, Any]] = []
    for iid, title, desc in IDIOM_DEFS:
        recs = idiom_hits[iid]
        ratios = [r["ratio_vs_c_o3"] for r in recs]
        gm = geomean(ratios) if ratios else 1.0
        med = round(statistics.median(ratios), 3) if ratios else 1.0
        # Impact score: frequency * log2(max(1.05, geomean)) -> prioritizes both broad frequency and severe slowdown
        impact = round(len(recs) * math.log2(max(1.01, gm or 1.01)), 2)
        exemplars = sorted(recs, key=lambda r: r["ratio_vs_c_o3"], reverse=True)[:5]
        ex_list = []
        for ex in exemplars:
            ex_d: dict[str, Any] = {
                "id": ex["id"],
                "ratio_vs_c_o3": ex["ratio_vs_c_o3"],
                "c_o3_ms": ex["c_o3_ms"],
                "bend_o2_ms": ex["bend_o2_ms"],
            }
            if ex["id"] in asm_by_id:
                ex_d["c_loop_insns"] = asm_by_id[ex["id"]]["c_loop"]["n_insns"]
                ex_d["b_loop_insns"] = asm_by_id[ex["id"]]["b_loop"]["n_insns"]
                ex_d["c_snippet"] = asm_by_id[ex["id"]]["c_loop"]["snippet"][:12]
                ex_d["b_snippet"] = asm_by_id[ex["id"]]["b_loop"]["snippet"][:12]
            ex_list.append(ex_d)
        ranked_idioms.append({
            "id": iid,
            "title": title,
            "description": desc,
            "freq": len(recs),
            "freq_pct": round(100.0 * len(recs) / max(1, len(passed)), 1),
            "geomean_ratio_vs_c_o3": gm,
            "median_ratio_vs_c_o3": med,
            "p90_ratio_vs_c_o3": percentile(ratios, 0.90),
            "impact_score": impact,
            "exemplars": ex_list,
        })
    ranked_idioms.sort(key=lambda d: d["impact_score"], reverse=True)

    # Aggregate statistics by family, subcat, dtype, and parametric dimensions
    all_r_o2 = [r["ratio_vs_c_o2"] for r in passed]
    all_r_o3 = [r["ratio_vs_c_o3"] for r in passed]

    by_family: dict[str, Any] = {}
    for fam in sorted({r["family"] for r in passed}):
        sub = [r for r in passed if r["family"] == fam]
        by_family[fam] = {
            "vs_c_o2": summarize_ratios([r["ratio_vs_c_o2"] for r in sub]),
            "vs_c_o3": summarize_ratios([r["ratio_vs_c_o3"] for r in sub]),
        }

    by_subcat: dict[str, Any] = {}
    for sc in sorted({r["subcat"] for r in passed if r["family"] != "C_parametric"}):
        sub = [r for r in passed if r["subcat"] == sc]
        by_subcat[sc] = summarize_ratios([r["ratio_vs_c_o3"] for r in sub])

    by_dtype: dict[str, Any] = {}
    for dt in sorted({r["dtype"] for r in passed}):
        sub = [r for r in passed if r["dtype"] == dt]
        by_dtype[dt] = summarize_ratios([r["ratio_vs_c_o3"] for r in sub])

    by_reg_pressure: dict[str, Any] = {}
    for rp in sorted({r["meta"]["reg_pressure"] for r in passed if "meta" in r}):
        sub = [r for r in passed if r.get("meta", {}).get("reg_pressure") == rp]
        by_reg_pressure[f"r{rp}"] = summarize_ratios([r["ratio_vs_c_o3"] for r in sub])

    by_branch_mode: dict[str, Any] = {}
    for bm in sorted({r["meta"]["branch_mode"] for r in passed if "meta" in r}):
        sub = [r for r in passed if r.get("meta", {}).get("branch_mode") == bm]
        by_branch_mode[bm] = summarize_ratios([r["ratio_vs_c_o3"] for r in sub])

    by_helper_mode: dict[str, Any] = {}
    for hm in sorted({r["meta"]["helper_mode"] for r in passed if "meta" in r}):
        sub = [r for r in passed if r.get("meta", {}).get("helper_mode") == hm]
        by_helper_mode[hm] = summarize_ratios([r["ratio_vs_c_o3"] for r in sub])

    by_access_mode: dict[str, Any] = {}
    for am in sorted({r["meta"]["access_mode"] for r in passed if "meta" in r}):
        sub = [r for r in passed if r.get("meta", {}).get("access_mode") == am]
        by_access_mode[am] = summarize_ratios([r["ratio_vs_c_o3"] for r in sub])

    # Strip internal _bins before saving JSON
    clean_kernels = []
    for r in results:
        cr = {k: v for k, v in r.items() if k != "_bins"}
        if r["id"] in asm_by_id:
            cr["asm_diff"] = {
                "c_hot_fn": asm_by_id[r["id"]]["c_hot_fn"],
                "b_hot_fn": asm_by_id[r["id"]]["b_hot_fn"],
                "c_loop_insns": asm_by_id[r["id"]]["c_loop"]["n_insns"],
                "b_loop_insns": asm_by_id[r["id"]]["b_loop"]["n_insns"],
                "loop_size_ratio": asm_by_id[r["id"]]["loop_size_ratio"],
                "c_simd_vec": asm_by_id[r["id"]]["c_loop"]["simd_vec"],
                "b_simd_vec": asm_by_id[r["id"]]["b_loop"]["simd_vec"],
                "c_spills": asm_by_id[r["id"]]["c_loop"]["stack_spills"],
                "b_spills": asm_by_id[r["id"]]["b_loop"]["stack_spills"],
                "b_calls": asm_by_id[r["id"]]["b_loop"]["n_calls"],
                "c_cmov": asm_by_id[r["id"]]["c_loop"]["cmov"],
                "b_cmov": asm_by_id[r["id"]]["b_loop"]["cmov"],
                "c_bit_idiom": asm_by_id[r["id"]]["c_loop"]["bit_idiom"],
                "b_bit_idiom": asm_by_id[r["id"]]["b_loop"]["bit_idiom"],
            }
        if r["id"] in sigprof_by_id:
            cr["sigprof"] = sigprof_by_id[r["id"]]
        clean_kernels.append(cr)

    status_counts = dict(collections.Counter(r["status"] for r in results))
    total_wall_s = round(time.time() - t_start, 1)

    payload = {
        "timestamp_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "compiler": str(COMPILER),
        "cpu_pin": args.cpu,
        "runs_per_binary": args.runs,
        "total_wall_seconds": total_wall_s,
        "corpus_size": n_total,
        "zero_unsafe_count": sum(1 for r in results if r["zero_unsafe"]),
        "locked_bun_spotcheck": {"passed": bun_pass, "total": len(bun_results), "details": bun_results},
        "soundness_status_counts": status_counts,
        "bugs": [{k: v for k, v in b.items() if k != "_bins"} for b in bugs],
        "overall": {
            "vs_c_o2": summarize_ratios(all_r_o2),
            "vs_c_o3": summarize_ratios(all_r_o3),
        },
        "by_family": by_family,
        "by_subcat_ab": by_subcat,
        "by_dtype": by_dtype,
        "parametric_sweeps": {
            "by_reg_pressure": by_reg_pressure,
            "by_branch_mode": by_branch_mode,
            "by_helper_mode": by_helper_mode,
            "by_access_mode": by_access_mode,
        },
        "asm_ngram_summary_top100": {
            "c_o3_top_mnems": mnem_c.most_common(15),
            "bend_o2_top_mnems": mnem_b.most_common(15),
            "c_o3_top_bigrams": bigram_c.most_common(15),
            "bend_o2_top_bigrams": bigram_b.most_common(15),
            "median_loop_size_ratio": round(statistics.median(a["loop_size_ratio"] for a in asm_by_id.values()), 3) if asm_by_id else None,
        },
        "top_15_missing_idioms": ranked_idioms,
        "top_25_slowest": [
            {
                "id": r["id"],
                "family": r["family"],
                "subcat": r["subcat"],
                "c_o2_ms": r["c_o2_ms"],
                "c_o3_ms": r["c_o3_ms"],
                "bend_o2_ms": r["bend_o2_ms"],
                "ratio_vs_c_o2": r["ratio_vs_c_o2"],
                "ratio_vs_c_o3": r["ratio_vs_c_o3"],
                "idioms": r.get("idioms", []),
                "sigprof": sigprof_by_id.get(r["id"], {}),
            }
            for r in ranked_slow[:25]
        ],
        "kernels": clean_kernels,
    }
    args.out_json.write_text(json.dumps(payload, indent=2))
    write_report_md(args.out_md, payload)
    print(f"DONE in {total_wall_s}s! Wrote {args.out_json} and {args.out_md}", flush=True)
    return 0


def write_report_md(path: Path, data: dict[str, Any]) -> None:
    ov2 = data["overall"]["vs_c_o2"]
    ov3 = data["overall"]["vs_c_o3"]
    sc = data["soundness_status_counts"]
    bun = data["locked_bun_spotcheck"]
    lines: list[str] = [
        "# Wave 27 Track 1: Deterministic `c2bend.py` 520-Kernel Differential Fuzzer & ASM N-Gram Miner Report",
        "",
        f"- **Timestamp (UTC):** `{data['timestamp_utc']}`",
        f"- **Compiler Under Test:** `{data['compiler']}` (Proven-26)",
        f"- **CPU Pin:** `taskset -c {data['cpu_pin']}` ({data['runs_per_binary']} timed runs after 1 warmup)",
        f"- **Corpus Size:** **{data['corpus_size']}** deterministic `(C, Bend)` kernel pairs (0 LLM tokens per program, **{data['zero_unsafe_count']}/{data['corpus_size']}** `0 @unsafe`)",
        f"- **Upstream Typechecker Spot-Check (`locked_bun.sh --check-only`):** **{bun['passed']}/{bun['total']} PASS**",
        f"- **Total Campaign Wall Time:** `{data['total_wall_seconds']}s`",
        "",
        "---",
        "",
        "## 1. Executive Summary & Soundness Fuzzing Results",
        "",
        "### Differential Soundness (`C-O2 == C-O3-native == Bend-O0 == Bend-O2`)",
        "",
        "| Status | Count | Notes |",
        "|---|---:|---|",
    ]
    for k, v in sorted(sc.items()):
        lines.append(f"| `{k}` | {v} | {'Bit-identical 4-way U32 checksum match' if k == 'PASS' else 'Saved minimal reproducer under `bugs/`'} |")

    if data["bugs"]:
        lines.append("")
        lines.append(f"> [!WARNING]\n> Discovered **{len(data['bugs'])}** soundness / compilation failure(s)! Minimal reproducers saved under `research/agy/bend5k/c2bend_miner_w27/bugs/`.")
        lines.append("")
        lines.append("| Kernel | Status | C-O2 | C-O3 | Bend-O0 | Bend-O2 | Error |")
        lines.append("|---|---|---|---|---|---|---|")
        for b in data["bugs"][:20]:
            ch = b.get("checksums", {})
            lines.append(
                f"| `{b['id']}` | `{b['status']}` | `{ch.get('c_o2','')}` | `{ch.get('c_o3','')}` | `{ch.get('b_o0','')}` | `{ch.get('b_o2','')}` | `{b.get('error','')[:80]}` |"
            )
    else:
        lines.append("")
        lines.append("> [!NOTE]\n> **520 / 520 PASS (0 soundness bugs)!** Every single kernel matched bit-for-bit across `gcc-10 -O2`, `gcc-10 -O3 -march=native`, `bend5k_o2 -O0`, and `bend5k_o2 -O2`.")

    lines.extend([
        "",
        "### Overall Performance Distribution (`Bend-O2` vs `gcc-10`)",
        "",
        "| Baseline | N | Geomean | Median | P75 | P90 | Min | Max | `<=1x` | `<=2x` | `<=3x` | `>5x` | `>10x` |",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|",
        f"| **vs `C -O2`** | {ov2['n']} | **{ov2['geomean']}x** | {ov2['median']}x | {ov2['p75']}x | {ov2['p90']}x | {ov2['min']}x | {ov2['max']}x | {ov2['le_1x']} | {ov2['le_2x']} | {ov2['le_3x']} | {ov2['gt_5x']} | {ov2['gt_10x']} |",
        f"| **vs `C -O3 -march=native`** | {ov3['n']} | **{ov3['geomean']}x** | {ov3['median']}x | {ov3['p75']}x | {ov3['p90']}x | {ov3['min']}x | {ov3['max']}x | {ov3['le_1x']} | {ov3['le_2x']} | {ov3['le_3x']} | {ov3['gt_5x']} | {ov3['gt_10x']} |",
        "",
        "---",
        "",
        "## 2. Breakdown by Corpus Family, Category & Stress Dimension",
        "",
        "### By Family (`Bend-O2 / C-O3-native`)",
        "",
        "| Family | N | Geomean vs C-O2 | Geomean vs C-O3 | Median vs C-O3 | P90 vs C-O3 | Max vs C-O3 | `<=2x` (vs O3) | `>5x` (vs O3) |",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|",
    ])
    for fam, d in data["by_family"].items():
        s2, s3 = d["vs_c_o2"], d["vs_c_o3"]
        lines.append(
            f"| `{fam}` | {s3['n']} | {s2['geomean']}x | **{s3['geomean']}x** | {s3['median']}x | {s3['p90']}x | {s3['max']}x | {s3['le_2x']} | {s3['gt_5x']} |"
        )

    lines.extend([
        "",
        "### By TSVC & Bit/Crypto Subcategory (`Bend-O2 / C-O3-native`)",
        "",
        "| Subcategory | N | Geomean | Median | P90 | Max |",
        "|---|---:|---:|---:|---:|---:|",
    ])
    for sc_k, s in sorted(data["by_subcat_ab"].items(), key=lambda kv: kv[1].get("geomean", 0) or 0, reverse=True):
        lines.append(f"| `{sc_k}` | {s['n']} | **{s['geomean']}x** | {s['median']}x | {s['p90']}x | {s['max']}x |")

    lines.extend([
        "",
        "### By Data Type & Parametric Sweep Dimensions (`Bend-O2 / C-O3-native`)",
        "",
        "| Dimension | Bucket | N | Geomean | Median | P90 |",
        "|---|---|---:|---:|---:|---:|",
    ])
    for dt, s in data["by_dtype"].items():
        lines.append(f"| `dtype` | `{dt}` | {s['n']} | **{s['geomean']}x** | {s['median']}x | {s['p90']}x |")
    for dim_name, dim_map in data["parametric_sweeps"].items():
        for bk, s in dim_map.items():
            lines.append(f"| `{dim_name}` | `{bk}` | {s['n']} | **{s['geomean']}x** | {s['median']}x | {s['p90']}x |")

    lines.extend([
        "",
        "---",
        "",
        "## 3. Top-15 Missing x86-64 Codegen Idioms / Peepholes / Passes (Ranked for Wave 28)",
        "",
        "Ranked by `Impact Score = freq * log2(geomean_ratio_vs_c_o3)` across all verified kernels, backed by automated `objdump -d` hot-loop n-gram diffing on the top-100 slowest kernels.",
        "",
        "| Rank | Idiom / Missing Pass | Freq (N / %) | Geomean (vs C-O3) | Median | P90 | Impact Score | Top Exemplar |",
        "|---:|---|---:|---:|---:|---:|---:|---|",
    ])
    for rank, idm in enumerate(data["top_15_missing_idioms"], 1):
        top_ex = idm["exemplars"][0]["id"] + f" ({idm['exemplars'][0]['ratio_vs_c_o3']}x)" if idm["exemplars"] else "-"
        lines.append(
            f"| **{rank}** | **{idm['title']}** | {idm['freq']} ({idm['freq_pct']}%) | **{idm['geomean_ratio_vs_c_o3']}x** | {idm['median_ratio_vs_c_o3']}x | {idm['p90_ratio_vs_c_o3']}x | **{idm['impact_score']}** | `{top_ex}` |"
        )

    # Side-by-side ASM snippets for the Top-8 idioms
    lines.extend([
        "",
        "### Side-by-Side Hot-Loop ASM Evidence (Top-8 Ranked Idioms)",
        "",
    ])
    for rank, idm in enumerate(data["top_15_missing_idioms"][:8], 1):
        lines.append(f"#### #{rank}: {idm['title']}")
        lines.append(f"- **Mechanism:** {idm['description']}")
        lines.append(f"- **Corpus impact:** {idm['freq']} kernels ({idm['freq_pct']}%), geomean **{idm['geomean_ratio_vs_c_o3']}x**, median **{idm['median_ratio_vs_c_o3']}x** vs `gcc -O3 -march=native`.")
        ex = next((e for e in idm["exemplars"] if "c_snippet" in e), None)
        if ex:
            lines.append(f"- **Exemplar:** `{ex['id']}` — `C-O3={ex['c_o3_ms']} ms` vs `Bend-O2={ex['bend_o2_ms']} ms` (**{ex['ratio_vs_c_o3']}x**; hot loop `{ex['c_loop_insns']}` vs `{ex['b_loop_insns']}` insns)")
            lines.append("```asm")
            lines.append("# gcc -O3 -march=native hot loop (first 10 insns):")
            for s in ex["c_snippet"][:10]:
                lines.append("  " + s)
            lines.append("# bend5k_o2 -O2 hot loop (first 10 insns):")
            for s in ex["b_snippet"][:10]:
                lines.append("  " + s)
            lines.append("```")
        lines.append("")

    # ASM N-Gram diff summary & Top-25 slowest with SIGPROF
    ng = data["asm_ngram_summary_top100"]
    lines.extend([
        "---",
        "",
        "## 4. Hot-Loop ASM N-Gram Diff (Top-100 Slowest) & `SIGPROF` Attribution (Top-25)",
        "",
        f"- **Median Hot-Loop Static Size Ratio (`Bend-O2 / C-O3`):** `{ng['median_loop_size_ratio']}x`",
        f"- **Top `gcc -O3` hot-loop mnemonics:** " + ", ".join(f"`{m}` ({c})" for m, c in ng["c_o3_top_mnems"][:10]),
        f"- **Top `bend5k -O2` hot-loop mnemonics:** " + ", ".join(f"`{m}` ({c})" for m, c in ng["bend_o2_top_mnems"][:10]),
        f"- **Top `gcc -O3` hot-loop 2-grams:** " + ", ".join(f"`{m}` ({c})" for m, c in ng["c_o3_top_bigrams"][:8]),
        f"- **Top `bend5k -O2` hot-loop 2-grams:** " + ", ".join(f"`{m}` ({c})" for m, c in ng["bend_o2_top_bigrams"][:8]),
        "",
        "### Top-25 Slowest Kernels (`Bend-O2` vs `C-O3-native`) + `SIGPROF` Hot Symbols",
        "",
        "| # | Kernel | Family | C-O2 (ms) | C-O3 (ms) | Bend-O2 (ms) | vs C-O3 | Top `SIGPROF` Symbol(s) |",
        "|---:|---|---|---:|---:|---:|---:|---|",
    ])
    for idx, r in enumerate(data["top_25_slowest"], 1):
        sp = r.get("sigprof", {})
        if sp.get("ok") and sp.get("top_symbols"):
            sp_str = ", ".join(f"`{s}` ({p}%)" for s, _, p in sp["top_symbols"][:2])
        else:
            sp_str = "-"
        lines.append(
            f"| {idx} | `{r['id']}` | `{r['family']}` | {r['c_o2_ms']} | {r['c_o3_ms']} | {r['bend_o2_ms']} | **{r['ratio_vs_c_o3']}x** | {sp_str} |"
        )

    path.write_text("\n".join(lines) + "\n")


if __name__ == "__main__":
    raise SystemExit(main())
