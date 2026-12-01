#!/usr/bin/env python3
"""Wave 27 Comprehensive Upstream `tests/**` Conformance & Soundness Audit for bend5k.

Runs all 3 conformance lanes pinned to a single CPU (default: CPU 3):
  - Lane A: Positive Typecheck (`tests/*/*.bend` positive files):
      `bend5k --check-only` vs `#|` expectations & upstream `locked_bun.sh --check-only`.
  - Lane B: Negative Soundness (`tests/*/*.bend` negative/error files):
      `bend5k --check-only` vs `#|` expectations & upstream `locked_bun.sh --check-only`.
  - Lane C: Closed-Main x86 Execution (`tests/*/*.bend` non-IO, non-foreign, main+Base):
      Compile with BOTH `-O0` and `-O2`, link against `runtime-agy.o`, execute,
      and compare output against `#|` expectations. Explicitly flags any
      `-O0 PASS` vs `-O2 FAIL` (or any `-O0 != -O2`) divergence.

Unsupported lanes (foreign providers, IO/gfx namespaces, GPU kernels, interpreter-only
non-printable `main` types, fixed immutable `runtime-agy.o` ABI limits) are ALWAYS
kept explicitly separated and NEVER counted as passes.
"""
from __future__ import annotations

import argparse
import collections
import concurrent.futures
import json
import os
import re
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
DEFAULT_BEND5K = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
DEFAULT_RUNTIME = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
LOCKED_BUN = Path("/home/ai/bend2_agy/research/agy/locked_bun.sh")

FAILS_RE = re.compile(r"^(SOME PROOFS FAIL|Error:)")
MAIN_RE = re.compile(r"^(def|law)\s+main(\(|:)", re.M)
BASE_RE = re.compile(
    r"^(?:[\t\r ]*(?:(?:#|import[\t ])[^\n]*)?\n)*[\t ]*import[\t ]+Base(?=[\t\r ]*(?:#|\n|$))"
)
FOREIGN_IMPORT_RE = re.compile(r'^\s*import\s+"[^"]+\.(c|js)"', re.M)
FOREIGN_DECL_RE = re.compile(r"^\s*foreign\s+", re.M)
GPU_RE = re.compile(r"!\(")

# Exact 31 upstream interpreter-only non-printable `main` types (gates/test.ts lines 13-14, 97-98)
INTERP_ONLY_NON_PRINTABLE: set[str] = {
    "check/let_dependent_type.bend",
    "check/let_unsafe_dependent_type.bend",
    "check/linear_binder_discard.bend",
    "eval/efq_arm_value.bend",
    "eval/eta_expand_print.bend",
    "eval/float_builtin_print.bend",
    "eval/forall_type_print.bend",
    "eval/hoas_binder_refresh.bend",
    "eval/io_effect_tree.bend",
    "eval/nat_literal_roundtrip.bend",
    "eval/neq_unfold.bend",
    "eval/partial_app_snf.bend",
    "eval/printer_fixpoint.bend",
    "eval/stuck_rewrite_print.bend",
    "eval/stuck_split_mint.bend",
    "eval/toplevel_ref_print.bend",
    "eval/underscore_print.bend",
    "eval/wildcard_chain_print.bend",
    "flatten/ctor_continuation.bend",
    "parse/fill_quant_block.bend",
    "parse/quant_zero_literal.bend",
    "reg/interp_arm_share.bend",
    "show/cons_chain_readback.bend",
    "show/nullary_adt_scalar.bend",
    "show/nullary_adt_table.bend",
    "state/eval_case_tree_000.bend",
    "state/eval_case_tree_001.bend",
    "state/eval_case_tree_002.bend",
    "state/eval_curried_tree.bend",
    "state/eval_refl_value.bend",
    "state/eval_split_apply.bend",
}

# Known fixed immutable runtime-agy.o ABI limits (see l21_exec_conformance_report.md)
FIXED_RUNTIME_ABI_LIMITS: dict[str, str] = {
    "reg/far_import.bend": "transitive foreign C provider F.far.make unavailable in fixed runtime",
    "check/large_arity.bend": "2000 params exceeds P111_REG_CAP=256 in runtime-agy.o",
    "reg/wide_record_drop.bend": "Mk256/Mk300 exceeds uint8_t cid_arity max 255 in runtime-agy.o",
    "reg/wide_record_stale.bend": "MkS (256 fields) exceeds uint8_t cid_arity max 255 in runtime-agy.o",
    "rfc/drop_spine_wide.bend": "WSome (300 fields) exceeds uint8_t cid_arity max 255 in runtime-agy.o",
    "run/array_nested_fork.bend": "runtime-agy.o rfc_seal only seals TAG_CTR, not TAG_BLK/TAG_BUF",
}


def tidy(text: str) -> str:
    return re.sub(r"[ \t]+$", "", text, flags=re.M).strip()


def run_cmd(cmd: list[str], timeout: int, cpu: int | None, merge_err: bool = False) -> dict:
    full = (["taskset", "-c", str(cpu)] + cmd) if cpu is not None else cmd
    t0 = time.perf_counter()
    try:
        r = subprocess.run(
            full,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT if merge_err else subprocess.PIPE,
            text=True,
            errors="replace",
            timeout=timeout,
        )
        ms = (time.perf_counter() - t0) * 1000.0
        out = r.stdout or ""
        err = "" if merge_err else (r.stderr or "")
        low = (out + "\n" + err).lower()
        crash = (
            r.returncode < 0
            or "memory fault" in low
            or "stack overflow" in low
            or "segmentation fault" in low
        )
        return {
            "rc": r.returncode,
            "stdout": out,
            "stderr": err,
            "ms": round(ms, 2),
            "timeout": False,
            "crash": crash,
        }
    except subprocess.TimeoutExpired as e:
        ms = (time.perf_counter() - t0) * 1000.0
        out = e.stdout.decode("utf-8", "replace") if isinstance(e.stdout, bytes) else (e.stdout or "")
        return {
            "rc": -999,
            "stdout": out,
            "stderr": f"timeout>{timeout}s",
            "ms": round(ms, 2),
            "timeout": True,
            "crash": False,
        }


def classify_bend5k_err(stderr: str) -> str:
    s = stderr.strip().lower()
    if s.startswith("compile: foreign provider"):
        return "foreign_policy"
    if s.startswith("check:"):
        return "check"
    if "lex" in s or "unterminated" in s:
        return "lex"
    if "parse" in s or "expected" in s or "unexpected" in s:
        return "parse"
    if "import" in s:
        return "import"
    return "other"


def discover_tests(tests_dir: Path) -> list[dict]:
    items = []
    for ns_dir in sorted(d for d in tests_dir.iterdir() if d.is_dir()):
        ns = ns_dir.name
        for f in sorted(ns_dir.glob("*.bend")):
            src = f.read_text(encoding="utf-8", errors="replace")
            want = tidy("\n".join(l[2:] for l in src.splitlines() if l.startswith("#|")))
            rel = f"{ns}/{f.name}"
            is_fail = bool(FAILS_RE.match(want))
            is_direct_foreign = bool(FOREIGN_IMPORT_RE.search(src) or FOREIGN_DECL_RE.search(src))
            has_main = bool(MAIN_RE.search(src))
            has_base = bool(BASE_RE.search(src))
            has_gpu = bool(GPU_RE.search(src))
            is_io_ns = ns in ("io", "gfx")
            items.append({
                "rel": rel,
                "ns": ns,
                "path": f,
                "want": want,
                "is_fail": is_fail,
                "want_starts_error": want.startswith("Error:"),
                "is_direct_foreign": is_direct_foreign,
                "has_main": has_main,
                "has_base": has_base,
                "has_gpu": has_gpu,
                "is_io_ns": is_io_ns,
                "is_interp_only": rel in INTERP_ONLY_NON_PRINTABLE,
                "fixed_abi_reason": FIXED_RUNTIME_ABI_LIMITS.get(rel, ""),
            })
    return items


def check_one_b5k(item: dict, bend5k: Path, cpu: int, timeout: int) -> dict:
    r = run_cmd([str(bend5k), "--check-only", str(item["path"])], timeout=timeout, cpu=cpu)
    status = "timeout" if r["timeout"] else ("crash" if r["crash"] else ("accept" if r["rc"] == 0 else "reject"))
    err_kind = classify_bend5k_err(r["stderr"]) if status == "reject" else ""
    return {
        "rel": item["rel"],
        "ns": item["ns"],
        "is_fail_expect": item["is_fail"],
        "want_starts_error": item["want_starts_error"],
        "is_direct_foreign": item["is_direct_foreign"],
        "b5k_status": status,
        "b5k_err_kind": err_kind,
        "b5k_ms": r["ms"],
        "b5k_stderr": r["stderr"].strip()[:240],
        "b5k_stdout": r["stdout"].strip()[:160],
    }


def format_exec_got(r: dict) -> str:
    got = tidy(r["stdout"])
    if r["timeout"]:
        tail = "timeout"
        return tail if got == "" else f"{got}\n{tail}"
    rc = r["rc"]
    if rc != 0:
        # Match gates/test.ts lines 202-205: SIGBUS(138)/SIGSEGV(139)/neg signals -> exit code
        if rc < 0:
            code = 128 + (-rc)
        else:
            code = rc
        if code in (138, 139):
            code = 1
        tail = "timeout" if code == 142 else f"exit {code}"
        return tail if got == "" else f"{got}\n{tail}"
    return got


def exec_one_opt(
    item: dict,
    opt: str,
    bend5k: Path,
    runtime: Path,
    tmp_dir: Path,
    cpu: int,
    compile_timeout: int,
    exec_timeout: int,
) -> dict:
    safe_tag = item["rel"].replace("/", "__").replace(".", "_") + "_" + opt.lstrip("-")
    obj = tmp_dir / f"{safe_tag}.o"
    exe = tmp_dir / f"{safe_tag}.bin"
    try:
        cr = run_cmd([str(bend5k), opt, str(item["path"]), str(obj)], timeout=compile_timeout, cpu=cpu)
        if cr["timeout"]:
            return {"status": "compile_timeout", "compile_ms": cr["ms"], "exec_ms": 0.0, "detail": cr["stderr"][:200]}
        if cr["crash"]:
            return {"status": "compile_crash", "compile_ms": cr["ms"], "exec_ms": 0.0, "detail": cr["stderr"][:200]}
        if cr["rc"] != 0:
            err = cr["stderr"].strip()
            low = err.lower()
            if "foreign provider" in low:
                st = "unsupported_foreign"
            elif "cannot be printed" in low or "main's type" in low:
                st = "unsupported_interp_only"
            else:
                st = "compile_fail"
            return {"status": st, "compile_ms": cr["ms"], "exec_ms": 0.0, "detail": err[:240]}

        lr = run_cmd(
            ["gcc", "-no-pie", str(obj), str(runtime), "-pthread", "-lm", "-o", str(exe)],
            timeout=compile_timeout,
            cpu=cpu,
        )
        if lr["rc"] != 0:
            return {"status": "link_fail", "compile_ms": cr["ms"], "exec_ms": 0.0, "detail": lr["stderr"].strip()[:240]}

        er = run_cmd([str(exe)], timeout=exec_timeout, cpu=cpu, merge_err=True)
        got = format_exec_got(er)
        want = item["want"]
        if got == want:
            return {"status": "pass", "compile_ms": cr["ms"], "exec_ms": er["ms"], "detail": ""}

        # Distinguish fixed runtime ABI errors and non-printable main types cleanly (never counted as pass)
        if "phase111: main must be a closed ordinary segment" in got:
            st = "unsupported_interp_only"
        elif "phase111: program entry or width mismatch" in got or "phase111: constructor arity mismatch" in got:
            st = "unsupported_fixed_abi"
        elif er["timeout"]:
            st = "exec_timeout"
        elif er["crash"]:
            st = "exec_crash"
        else:
            st = "exec_mismatch"
        return {
            "status": st,
            "compile_ms": cr["ms"],
            "exec_ms": er["ms"],
            "detail": f"want={want[:120]!r} got={got[:120]!r}",
        }
    finally:
        for p in (obj, exe):
            if p.exists():
                try:
                    p.unlink()
                except OSError:
                    pass


def exec_one_both(
    item: dict,
    bend5k: Path,
    runtime: Path,
    tmp_dir: Path,
    cpu: int,
    compile_timeout: int,
    exec_timeout: int,
) -> dict:
    r0 = exec_one_opt(item, "-O0", bend5k, runtime, tmp_dir, cpu, compile_timeout, exec_timeout)
    r2 = exec_one_opt(item, "-O2", bend5k, runtime, tmp_dir, cpu, compile_timeout, exec_timeout)
    return {
        "rel": item["rel"],
        "ns": item["ns"],
        "has_gpu": item["has_gpu"],
        "is_interp_only": item["is_interp_only"],
        "fixed_abi_reason": item["fixed_abi_reason"],
        "o0": r0,
        "o2": r2,
        "divergent": r0["status"] != r2["status"],
        "o0_pass_o2_fail": (r0["status"] == "pass" and r2["status"] != "pass"),
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Wave 27 full upstream tests/** conformance refresh")
    ap.add_argument("--bend5k", type=Path, default=DEFAULT_BEND5K)
    ap.add_argument("--runtime", type=Path, default=DEFAULT_RUNTIME)
    ap.add_argument("--tests-dir", type=Path, default=ROOT / "tests")
    ap.add_argument("--cpu", type=int, default=3)
    ap.add_argument("--workers", type=int, default=4)
    ap.add_argument("--check-timeout", type=int, default=30)
    ap.add_argument("--compile-timeout", type=int, default=30)
    ap.add_argument("--exec-timeout", type=int, default=5)
    ap.add_argument("--upstream-timeout", type=int, default=90)
    ap.add_argument("--json-out", type=Path, required=True)
    args = ap.parse_args()

    t_start = time.perf_counter()
    items = discover_tests(args.tests_dir)
    print(f"[W27] Discovered {len(items)} top-level tests across {len({i['ns'] for i in items})} namespaces.", flush=True)

    # =========================================================================
    # LANES A & B: --check-only across ALL 1,872 tests
    # =========================================================================
    t_ab = time.perf_counter()
    check_rows: list[dict] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futs = [pool.submit(check_one_b5k, it, args.bend5k, args.cpu, args.check_timeout) for it in items]
        for fut in concurrent.futures.as_completed(futs):
            check_rows.append(fut.result())
    check_rows.sort(key=lambda r: r["rel"])
    check_by_rel = {r["rel"]: r for r in check_rows}
    ab_b5k_s = round(time.perf_counter() - t_ab, 2)
    print(f"[W27] Lanes A+B bend5k --check-only completed in {ab_b5k_s}s.", flush=True)

    # Identify every case needing upstream locked_bun.sh --check-only verification:
    #   1. All non-foreign disagreements between bend5k --check-only and #| expectation
    #   2. All `Error:`-expecting files (to verify whether upstream rejects at --check-only)
    #   3. One deterministic spot-check per namespace (24 files)
    to_verify_up: set[str] = set()
    seen_ns: set[str] = set()
    for it in items:
        r = check_by_rel[it["rel"]]
        want_status = "reject" if it["is_fail"] else "accept"
        if r["b5k_status"] != want_status and not (it["is_direct_foreign"] and r["b5k_err_kind"] == "foreign_policy"):
            to_verify_up.add(it["rel"])
        if it["want_starts_error"]:
            to_verify_up.add(it["rel"])
        if it["ns"] not in seen_ns and not it["is_direct_foreign"]:
            seen_ns.add(it["ns"])
            to_verify_up.add(it["rel"])

    print(f"[W27] Verifying {len(to_verify_up)} cases against upstream locked_bun.sh --check-only...", flush=True)
    up_results: dict[str, dict] = {}
    items_by_rel = {it["rel"]: it for it in items}
    for rel in sorted(to_verify_up):
        it = items_by_rel[rel]
        ur = run_cmd(["bash", str(LOCKED_BUN), "--check-only", str(it["path"])], timeout=args.upstream_timeout, cpu=args.cpu)
        up_st = "timeout" if ur["timeout"] else ("crash" if ur["crash"] else ("accept" if ur["rc"] == 0 else "reject"))
        up_results[rel] = {
            "up_status": up_st,
            "up_ms": ur["ms"],
            "up_stderr": ur["stderr"].strip()[:200],
            "up_stdout": ur["stdout"].strip()[:160],
        }
        check_by_rel[rel]["upstream"] = up_results[rel]

    # Summarize Lanes A & B
    lane_a_pos_total = 0
    lane_a_pos_pass = 0
    lane_a_false_rejects: list[dict] = []
    lane_a_foreign_unsupported: list[dict] = []
    lane_b_neg_total = 0
    lane_b_true_reject = 0
    lane_b_false_accepts: list[dict] = []
    lane_b_runtime_error_not_check: list[dict] = []
    ns_check_stats = collections.defaultdict(lambda: collections.Counter())

    for it in items:
        rel = it["rel"]
        ns = it["ns"]
        r = check_by_rel[rel]
        up = r.get("upstream")
        # Ground truth for --check-only:
        # If we ran upstream locked_bun.sh --check-only, trust upstream's verdict!
        # Otherwise (agreement with #|), #| expectation is exact.
        if up is not None and up["up_status"] in ("accept", "reject"):
            truth = up["up_status"]
        else:
            truth = "reject" if it["is_fail"] else "accept"

        # Note runtime-only Error: files where upstream --check-only accepts
        if it["is_fail"] and truth == "accept":
            lane_b_runtime_error_not_check.append({"rel": rel, "b5k_status": r["b5k_status"], "up": up})

        if truth == "accept":
            if it["is_direct_foreign"] or r["b5k_err_kind"] == "foreign_policy":
                lane_a_foreign_unsupported.append(r)
                ns_check_stats[ns]["pos_foreign"] += 1
            else:
                lane_a_pos_total += 1
                ns_check_stats[ns]["pos_total"] += 1
                if r["b5k_status"] == "accept":
                    lane_a_pos_pass += 1
                    ns_check_stats[ns]["pos_pass"] += 1
                else:
                    lane_a_false_rejects.append(r)
                    ns_check_stats[ns]["pos_false_reject"] += 1
        else:
            lane_b_neg_total += 1
            ns_check_stats[ns]["neg_total"] += 1
            if r["b5k_status"] == "reject":
                lane_b_true_reject += 1
                ns_check_stats[ns]["neg_true_reject"] += 1
            else:
                lane_b_false_accepts.append(r)
                ns_check_stats[ns]["neg_false_accept"] += 1

    print(
        f"[W27] Lane A (Positive non-foreign): {lane_a_pos_pass}/{lane_a_pos_total} "
        f"(FR={len(lane_a_false_rejects)}, foreign_unsupported={len(lane_a_foreign_unsupported)})",
        flush=True,
    )
    print(
        f"[W27] Lane B (Negative soundness):   {lane_b_true_reject}/{lane_b_neg_total} "
        f"(FA={len(lane_b_false_accepts)}, runtime_err_not_check={len(lane_b_runtime_error_not_check)})",
        flush=True,
    )

    # =========================================================================
    # LANE C: Closed-Main x86 Execution at BOTH -O0 and -O2
    # =========================================================================
    t_c = time.perf_counter()
    lane_c_candidates: list[dict] = []
    lane_c_excluded = collections.Counter()
    for it in items:
        r = check_by_rel[it["rel"]]
        up = r.get("upstream")
        truth = up["up_status"] if (up and up["up_status"] in ("accept", "reject")) else ("reject" if it["is_fail"] else "accept")
        if truth == "reject":
            lane_c_excluded["negative_check_fail"] += 1
            continue
        if it["is_direct_foreign"]:
            lane_c_excluded["direct_foreign"] += 1
            continue
        if not it["has_main"]:
            lane_c_excluded["no_main_proof_or_lib"] += 1
            continue
        if not it["has_base"]:
            lane_c_excluded["no_base_interp_only"] += 1
            continue
        if it["is_io_ns"]:
            lane_c_excluded["io_or_gfx_namespace"] += 1
            continue
        lane_c_candidates.append(it)

    print(
        f"[W27] Lane C: running {len(lane_c_candidates)} non-IO closed-main candidates at -O0 and -O2 "
        f"({args.workers} workers, CPU {args.cpu})...",
        flush=True,
    )
    exec_rows: list[dict] = []
    with tempfile.TemporaryDirectory(prefix="b5k_w27_exec_") as td:
        tmp_dir = Path(td)
        with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
            futs = [
                pool.submit(
                    exec_one_both,
                    it,
                    args.bend5k,
                    args.runtime,
                    tmp_dir,
                    args.cpu,
                    args.compile_timeout,
                    args.exec_timeout,
                )
                for it in lane_c_candidates
            ]
            done = 0
            for fut in concurrent.futures.as_completed(futs):
                exec_rows.append(fut.result())
                done += 1
                if done % 50 == 0 or done == len(lane_c_candidates):
                    print(f"[W27] Lane C progress: {done}/{len(lane_c_candidates)}", flush=True)

    exec_rows.sort(key=lambda r: r["rel"])
    c_elapsed_s = round(time.perf_counter() - t_c, 2)

    # Categorize Lane C cleanly
    o0_counts = collections.Counter()
    o2_counts = collections.Counter()
    divergences: list[dict] = []
    o0_pass_o2_fail: list[dict] = []
    runnable_o0_pass = 0
    runnable_o2_pass = 0
    runnable_total = 0
    printable_total = 0
    unsupported_interp_rows: list[dict] = []
    unsupported_abi_rows: list[dict] = []
    unsupported_gpu_rows: list[dict] = []
    unsupported_foreign_rows: list[dict] = []
    real_failures_o0: list[dict] = []
    real_failures_o2: list[dict] = []
    ns_exec_stats = collections.defaultdict(lambda: collections.Counter())

    for r in exec_rows:
        o0_st = r["o0"]["status"]
        o2_st = r["o2"]["status"]
        o0_counts[o0_st] += 1
        o2_counts[o2_st] += 1
        if r["divergent"]:
            divergences.append(r)
        if r["o0_pass_o2_fail"]:
            o0_pass_o2_fail.append(r)

        # Classify into printable/runnable vs explicitly unsupported buckets
        if r["is_interp_only"] or (o0_st == "unsupported_interp_only" and o2_st == "unsupported_interp_only"):
            unsupported_interp_rows.append(r)
            ns_exec_stats[r["ns"]]["unsupported_interp_only"] += 1
            continue
        if r["has_gpu"] and o0_st != "pass" and o2_st != "pass":
            unsupported_gpu_rows.append(r)
            ns_exec_stats[r["ns"]]["unsupported_gpu"] += 1
            continue
        if o0_st == "unsupported_foreign" and o2_st == "unsupported_foreign":
            unsupported_foreign_rows.append(r)
            ns_exec_stats[r["ns"]]["unsupported_foreign"] += 1
            continue

        printable_total += 1
        if r["fixed_abi_reason"] or (o0_st == "unsupported_fixed_abi" and o2_st == "unsupported_fixed_abi"):
            unsupported_abi_rows.append(r)
            ns_exec_stats[r["ns"]]["unsupported_fixed_abi"] += 1
            continue

        runnable_total += 1
        ns_exec_stats[r["ns"]]["runnable_total"] += 1
        if o0_st == "pass":
            runnable_o0_pass += 1
            ns_exec_stats[r["ns"]]["o0_pass"] += 1
        else:
            real_failures_o0.append(r)
            ns_exec_stats[r["ns"]]["o0_fail"] += 1
        if o2_st == "pass":
            runnable_o2_pass += 1
            ns_exec_stats[r["ns"]]["o2_pass"] += 1
        else:
            real_failures_o2.append(r)
            ns_exec_stats[r["ns"]]["o2_fail"] += 1

    b5k_check_ms = [r["b5k_ms"] for r in check_rows if r["b5k_status"] in ("accept", "reject")]
    o0_comp_ms = [r["o0"]["compile_ms"] for r in exec_rows if r["o0"]["status"] == "pass"]
    o2_comp_ms = [r["o2"]["compile_ms"] for r in exec_rows if r["o2"]["status"] == "pass"]

    total_s = round(time.perf_counter() - t_start, 2)
    payload = {
        "meta": {
            "bend5k": str(args.bend5k),
            "runtime": str(args.runtime),
            "tests_dir": str(args.tests_dir),
            "cpu": args.cpu,
            "workers": args.workers,
            "total_top_level_tests": len(items),
            "elapsed_s": total_s,
            "lanes_ab_b5k_s": ab_b5k_s,
            "lane_c_s": c_elapsed_s,
        },
        "lane_a_positive_check": {
            "pass": lane_a_pos_pass,
            "total_non_foreign": lane_a_pos_total,
            "false_rejects_count": len(lane_a_false_rejects),
            "false_rejects": lane_a_false_rejects,
            "foreign_unsupported_count": len(lane_a_foreign_unsupported),
        },
        "lane_b_negative_soundness": {
            "true_reject": lane_b_true_reject,
            "total_negative": lane_b_neg_total,
            "false_accepts_count": len(lane_b_false_accepts),
            "false_accepts": lane_b_false_accepts,
            "runtime_error_not_check_count": len(lane_b_runtime_error_not_check),
            "runtime_error_not_check": lane_b_runtime_error_not_check,
        },
        "lanes_ab_by_namespace": {k: dict(v) for k, v in sorted(ns_check_stats.items())},
        "lanes_ab_latency_ms": {
            "median": round(statistics.median(b5k_check_ms), 2) if b5k_check_ms else 0.0,
            "mean": round(statistics.mean(b5k_check_ms), 2) if b5k_check_ms else 0.0,
        },
        "lane_c_closed_main_exec": {
            "candidates_total": len(lane_c_candidates),
            "excluded_counts": dict(lane_c_excluded),
            "printable_total": printable_total,
            "runnable_total": runnable_total,
            "runnable_o0_pass": runnable_o0_pass,
            "runnable_o2_pass": runnable_o2_pass,
            "o0_status_counts": dict(o0_counts),
            "o2_status_counts": dict(o2_counts),
            "divergences_count": len(divergences),
            "o0_pass_o2_fail_count": len(o0_pass_o2_fail),
            "divergences": divergences,
            "o0_pass_o2_fail": o0_pass_o2_fail,
            "real_failures_o0": real_failures_o0,
            "real_failures_o2": real_failures_o2,
            "unsupported_interp_only_count": len(unsupported_interp_rows),
            "unsupported_interp_only": [r["rel"] for r in unsupported_interp_rows],
            "unsupported_fixed_abi_count": len(unsupported_abi_rows),
            "unsupported_fixed_abi": [
                {"rel": r["rel"], "reason": r["fixed_abi_reason"] or r["o0"]["detail"]}
                for r in unsupported_abi_rows
            ],
            "unsupported_gpu_count": len(unsupported_gpu_rows),
            "unsupported_gpu": [r["rel"] for r in unsupported_gpu_rows],
            "unsupported_foreign_count": len(unsupported_foreign_rows),
            "unsupported_foreign": [r["rel"] for r in unsupported_foreign_rows],
            "by_namespace": {k: dict(v) for k, v in sorted(ns_exec_stats.items())},
            "compile_ms": {
                "o0_median": round(statistics.median(o0_comp_ms), 2) if o0_comp_ms else 0.0,
                "o2_median": round(statistics.median(o2_comp_ms), 2) if o2_comp_ms else 0.0,
            },
        },
        "upstream_spot_checks": up_results,
        "all_check_rows": check_rows,
        "all_exec_rows": exec_rows,
    }

    args.json_out.parent.mkdir(parents=True, exist_ok=True)
    args.json_out.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")

    print("\n=== WAVE 27 FULL UPSTREAM TESTS SUMMARY ===", flush=True)
    print(f"Lane A (Pos non-foreign): {lane_a_pos_pass}/{lane_a_pos_total} (FR={len(lane_a_false_rejects)}, foreign={len(lane_a_foreign_unsupported)})")
    print(f"Lane B (Neg soundness)  : {lane_b_true_reject}/{lane_b_neg_total} (FA={len(lane_b_false_accepts)})")
    print(f"Lane C (Runnable -O0)   : {runnable_o0_pass}/{runnable_total} (printable={printable_total})")
    print(f"Lane C (Runnable -O2)   : {runnable_o2_pass}/{runnable_total} (printable={printable_total})")
    print(f"Lane C (-O0 != -O2)     : {len(divergences)} total, {len(o0_pass_o2_fail)} O0-PASS/O2-FAIL")
    print(f"Lane C unsupported      : interp_only={len(unsupported_interp_rows)}, fixed_abi={len(unsupported_abi_rows)}, gpu={len(unsupported_gpu_rows)}, foreign={len(unsupported_foreign_rows)}")
    print(f"Elapsed                 : {total_s}s -> {args.json_out}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
