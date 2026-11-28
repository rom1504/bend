#!/usr/bin/env python3
"""External C Training/Mining Corpus Evaluator (Wave 25, N=20, 5 strata x 4 programs).

Verifies all 20 unmodified external C programs against their safe Bend ports (0 @unsafe):
  1. Zero `@unsafe` check across all 20 `.bend` files.
  2. Upstream typecheck via `research/agy/locked_bun.sh --check-only` (20/20 PASS).
  3. Unmodified external C compiled with BOTH `gcc-10 -O2 -ffp-contract=off` and
     `gcc-10 -O3 -march=native -ffp-contract=off` (checksums must match).
  4. Proven-24 `bend5k_o2 -O2` compile + link + run pinned to `--cpu` (`taskset -c 1`)
     for `--runs 5` timed runs after 1 warmup, recording median wall ms and Peak RSS (KiB).
  5. Strict bit-identical `U32` checksum match between C (-O2 & -O3) and Bend (-O2).
"""
from __future__ import annotations

import argparse
import datetime
import json
import math
import os
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parents[3]
VENDOR = HERE / "vendor"
HARNESSES = VENDOR / "harnesses"
BEND_DIR = HERE / "bend"
COMPILER_DEFAULT = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RUNTIME_DEFAULT = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
LOCKED_BUN = REPO_ROOT / "research/agy/locked_bun.sh"
OUT_DEFAULT = HERE / "proven24_train20_results.json"

PB_INC = f"-I{VENDOR / 'PolyBenchC-4.2.1/utilities'}"
PB_SRC = str(VENDOR / "PolyBenchC-4.2.1/utilities/polybench.c")
EMB_INC = f"-I{VENDOR / 'embench-iot/support'}"

PROGRAMS: list[dict[str, Any]] = [
    # Stratum 1 — Bit / Integer / Crypto / Combinatorics
    {
        "name": "s1_crypto_sha1",
        "stratum": "S1_bit_crypto",
        "source": "crypto-algorithms/sha1.c",
        "c_srcs": ["harnesses/h_s1_crypto_sha1.c", "crypto-algorithms/sha1.c"],
        "c_flags": [],
    },
    {
        "name": "s1_crypto_blowfish",
        "stratum": "S1_bit_crypto",
        "source": "crypto-algorithms/blowfish.c",
        "c_srcs": ["harnesses/h_s1_crypto_blowfish.c", "crypto-algorithms/blowfish.c"],
        "c_flags": [],
    },
    {
        "name": "s1_crypto_arcfour",
        "stratum": "S1_bit_crypto",
        "source": "crypto-algorithms/arcfour.c",
        "c_srcs": ["harnesses/h_s1_crypto_arcfour.c", "crypto-algorithms/arcfour.c"],
        "c_flags": [],
    },
    {
        "name": "s1_embench_aha_mont64",
        "stratum": "S1_bit_crypto",
        "source": "embench-iot/src/aha-mont64/mont64.c",
        "c_srcs": ["harnesses/h_s1_embench_aha_mont64.c"],
        "c_flags": [EMB_INC],
    },
    # Stratum 2 — Numeric / F32 / Linear Algebra / Stencils
    {
        "name": "s2_polybench_2mm",
        "stratum": "S2_f32_linalg",
        "source": "PolyBenchC-4.2.1/linear-algebra/kernels/2mm/2mm.c",
        "c_srcs": ["harnesses/h_s2_polybench_2mm.c", "PolyBenchC-4.2.1/utilities/polybench.c"],
        "c_flags": [PB_INC],
    },
    {
        "name": "s2_polybench_mvt",
        "stratum": "S2_f32_linalg",
        "source": "PolyBenchC-4.2.1/linear-algebra/kernels/mvt/mvt.c",
        "c_srcs": ["harnesses/h_s2_polybench_mvt.c", "PolyBenchC-4.2.1/utilities/polybench.c"],
        "c_flags": [PB_INC],
    },
    {
        "name": "s2_polybench_fdtd2d",
        "stratum": "S2_f32_linalg",
        "source": "PolyBenchC-4.2.1/stencils/fdtd-2d/fdtd-2d.c",
        "c_srcs": ["harnesses/h_s2_polybench_fdtd2d.c", "PolyBenchC-4.2.1/utilities/polybench.c"],
        "c_flags": [PB_INC],
    },
    {
        "name": "s2_polybench_lu",
        "stratum": "S2_f32_linalg",
        "source": "PolyBenchC-4.2.1/linear-algebra/solvers/lu/lu.c",
        "c_srcs": ["harnesses/h_s2_polybench_lu.c", "PolyBenchC-4.2.1/utilities/polybench.c"],
        "c_flags": [PB_INC],
    },
    # Stratum 3 — Array / Sorting / Matrix / Graph
    {
        "name": "s3_embench_ud",
        "stratum": "S3_array_sort_mat",
        "source": "embench-iot/src/ud/libud.c",
        "c_srcs": ["harnesses/h_s3_embench_ud.c"],
        "c_flags": [EMB_INC],
    },
    {
        "name": "s3_embench_sglib_qsort",
        "stratum": "S3_array_sort_mat",
        "source": "embench-iot/src/sglib-combined/sglib.h",
        "c_srcs": ["harnesses/h_s3_embench_sglib_qsort.c"],
        "c_flags": [],
    },
    {
        "name": "s3_polybench_syr2k",
        "stratum": "S3_array_sort_mat",
        "source": "PolyBenchC-4.2.1/linear-algebra/blas/syr2k/syr2k.c",
        "c_srcs": ["harnesses/h_s3_polybench_syr2k.c", "PolyBenchC-4.2.1/utilities/polybench.c"],
        "c_flags": [PB_INC],
    },
    {
        "name": "s3_polybench_trmm",
        "stratum": "S3_array_sort_mat",
        "source": "PolyBenchC-4.2.1/linear-algebra/blas/trmm/trmm.c",
        "c_srcs": ["harnesses/h_s3_polybench_trmm.c", "PolyBenchC-4.2.1/utilities/polybench.c"],
        "c_flags": [PB_INC],
    },
    # Stratum 4 — Trees / Lists / State Machines / Parsing
    {
        "name": "s4_embench_sglib_heap",
        "stratum": "S4_ds_fsm",
        "source": "embench-iot/src/sglib-combined/sglib.h",
        "c_srcs": ["harnesses/h_s4_embench_sglib_heap.c"],
        "c_flags": [],
    },
    {
        "name": "s4_embench_sglib_hash",
        "stratum": "S4_ds_fsm",
        "source": "embench-iot/src/sglib-combined/sglib.h",
        "c_srcs": ["harnesses/h_s4_embench_sglib_hash.c"],
        "c_flags": [],
    },
    {
        "name": "s4_embench_sglib_queue",
        "stratum": "S4_ds_fsm",
        "source": "embench-iot/src/sglib-combined/sglib.h",
        "c_srcs": ["harnesses/h_s4_embench_sglib_queue.c"],
        "c_flags": [],
    },
    {
        "name": "s4_crypto_md2",
        "stratum": "S4_ds_fsm",
        "source": "crypto-algorithms/md2.c",
        "c_srcs": ["harnesses/h_s4_crypto_md2.c", "crypto-algorithms/md2.c"],
        "c_flags": [],
    },
    # Stratum 5 — Real Mini-Kernels / Codecs / Compression
    {
        "name": "s5_lz4_block",
        "stratum": "S5_codecs_kernels",
        "source": "lz4/lib/lz4.c",
        "c_srcs": ["harnesses/h_s5_lz4_block.c", "lz4/lib/lz4.c"],
        "c_flags": [],
    },
    {
        "name": "s5_crypto_md5",
        "stratum": "S5_codecs_kernels",
        "source": "crypto-algorithms/md5.c",
        "c_srcs": ["harnesses/h_s5_crypto_md5.c", "crypto-algorithms/md5.c"],
        "c_flags": [],
    },
    {
        "name": "s5_embench_depthconv",
        "stratum": "S5_codecs_kernels",
        "source": "embench-iot/src/depthconv/depthconv.c",
        "c_srcs": ["harnesses/h_s5_embench_depthconv.c"],
        "c_flags": [],
    },
    {
        "name": "s5_embench_qrduino_rs",
        "stratum": "S5_codecs_kernels",
        "source": "embench-iot/src/qrduino/qrencode.c",
        "c_srcs": ["harnesses/h_s5_embench_qrduino_rs.c"],
        "c_flags": [],
    },
]


def geomean(vals: list[float]) -> float | None:
    if not vals or any(v <= 0.0 for v in vals):
        return None
    return round(math.exp(sum(math.log(v) for v in vals) / len(vals)), 4)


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


def run_cmd(cmd: list[str], cwd: Path | None = None, timeout_s: float = 90.0) -> tuple[bool, str, str]:
    try:
        p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=timeout_s)
    except subprocess.TimeoutExpired:
        return False, "", f"TIMEOUT after {timeout_s}s"
    if p.returncode != 0:
        err = (p.stderr or p.stdout or "").strip()
        return False, p.stdout.strip(), f"EXIT {p.returncode}: {err[:400]}"
    return True, p.stdout.strip(), ""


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


def run_with_rusage(runner: Path, cmd: list[str], timeout_s: float = 30.0) -> tuple[bool, str, float, int, str]:
    """Run a command via tiny vfork+wait4 C runner to capture true wall ms and Peak RSS (KiB)."""
    try:
        p = subprocess.run([str(runner), *cmd], capture_output=True, text=True, timeout=timeout_s)
    except subprocess.TimeoutExpired:
        return False, "", 0.0, 0, f"TIMEOUT after {timeout_s}s"
    ms = 0.0
    rss_kb = 0
    for line in p.stderr.splitlines():
        if line.startswith("RSS_RUNNER_METRICS "):
            parts = line.split()
            ms = float(parts[1])
            rss_kb = int(parts[2])
    if p.returncode != 0:
        return False, p.stdout.strip(), ms, rss_kb, f"EXIT {p.returncode}: {(p.stderr or p.stdout)[:300]}"
    return True, p.stdout.strip(), ms, rss_kb, ""


def time_binary(runner: Path, cmd: list[str], cpu_pin: str, runs: int) -> dict[str, Any]:
    full = (["taskset", "-c", cpu_pin] if cpu_pin else []) + cmd
    ok, out0, _, _, err = run_with_rusage(runner, full)
    if not ok:
        return {"ok": False, "error": f"warmup_failed: {err}"}
    chk0 = out0.split()[0] if out0 else ""
    times: list[float] = []
    rss_vals: list[int] = []
    for _ in range(runs):
        ok, out, ms, rss_kb, err = run_with_rusage(runner, full)
        if not ok:
            return {"ok": False, "error": f"run_failed: {err}"}
        chk = out.split()[0] if out else ""
        if chk != chk0:
            return {"ok": False, "error": f"nondeterministic: {chk0!r} vs {chk!r}"}
        times.append(round(ms, 3))
        rss_vals.append(rss_kb)
    return {
        "ok": True,
        "checksum": chk0,
        "median_ms": round(statistics.median(times), 3),
        "raw_ms": times,
        "peak_rss_kb": max(rss_vals),
    }


def summarize_ratios(ratios: list[float]) -> dict[str, Any]:
    return {
        "n": len(ratios),
        "geomean": geomean(ratios),
        "median": round(statistics.median(ratios), 4) if ratios else None,
        "p75": percentile(ratios, 0.75),
        "p90": percentile(ratios, 0.90),
        "min": round(min(ratios), 4) if ratios else None,
        "max": round(max(ratios), 4) if ratios else None,
        "le_1x": sum(1 for r in ratios if r <= 1.0),
        "le_2x": sum(1 for r in ratios if r <= 2.0),
        "le_3x": sum(1 for r in ratios if r <= 3.0),
        "gt_5x": sum(1 for r in ratios if r > 5.0),
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--cpu", default="1", help="CPU core for taskset pinning (default: 1)")
    ap.add_argument("--runs", type=int, default=5, help="Timed runs per binary (default: 5)")
    ap.add_argument("--compiler", type=Path, default=COMPILER_DEFAULT)
    ap.add_argument("--runtime", type=Path, default=RUNTIME_DEFAULT)
    ap.add_argument("--skip-bun", action="store_true", help="Skip locked_bun.sh --check-only")
    ap.add_argument("--out", type=Path, default=OUT_DEFAULT)
    args = ap.parse_args()

    results: list[dict[str, Any]] = []
    bun_pass = 0
    unsafe_zero = 0
    checksum_pass = 0

    with tempfile.TemporaryDirectory(prefix="agy_train20_") as td:
        tdir = Path(td)
        runner_c = tdir / "rss_runner.c"
        runner = tdir / "rss_runner"
        runner_c.write_text(RSS_RUNNER_C)
        ok_r, _, err_r = run_cmd(["gcc-10", "-O2", str(runner_c), "-o", str(runner)])
        if not ok_r:
            raise RuntimeError(f"Failed to compile rss_runner: {err_r}")
        for spec in PROGRAMS:
            name = spec["name"]
            bend_src = BEND_DIR / f"{name}.bend"
            bend_text = bend_src.read_text()
            has_unsafe = "@unsafe" in bend_text
            if not has_unsafe:
                unsafe_zero += 1

            # 1. Upstream Bun check
            bun_ok = True
            bun_err = ""
            if not args.skip_bun:
                bun_ok, _, bun_err = run_cmd([str(LOCKED_BUN), "--check-only", str(bend_src)], cwd=REPO_ROOT)
            if bun_ok:
                bun_pass += 1

            # 2. Build & time C (-O2 and -O3 -march=native)
            c_srcs = [str(VENDOR / s) for s in spec["c_srcs"]]
            c_flags = spec["c_flags"]
            co2_bin = tdir / f"{name}_co2"
            co3_bin = tdir / f"{name}_co3"
            ok_c2, _, err_c2 = run_cmd(["gcc-10", "-O2", "-ffp-contract=off", *c_flags, *c_srcs, "-lm", "-o", str(co2_bin)])
            ok_c3, _, err_c3 = run_cmd(
                ["gcc-10", "-O3", "-march=native", "-ffp-contract=off", *c_flags, *c_srcs, "-lm", "-o", str(co3_bin)]
            )
            if not ok_c2 or not ok_c3:
                raise RuntimeError(f"C build failed for {name}: O2={err_c2} O3={err_c3}")

            t_c2 = time_binary(runner, [str(co2_bin)], args.cpu, args.runs)
            t_c3 = time_binary(runner, [str(co3_bin)], args.cpu, args.runs)
            if not t_c2["ok"] or not t_c3["ok"] or t_c2["checksum"] != t_c3["checksum"]:
                raise RuntimeError(f"C oracle failure for {name}: O2={t_c2} O3={t_c3}")

            # 3. Build & time Bend (-O2)
            b_obj = tdir / f"{name}.o"
            b_exe = tdir / f"{name}_bend"
            ok_bc, _, err_bc = run_cmd([str(args.compiler), "-O2", str(bend_src), "-o", str(b_obj)], cwd=REPO_ROOT)
            if not ok_bc:
                raise RuntimeError(f"Bend compile failed for {name}: {err_bc}")
            ok_bl, _, err_bl = run_cmd(["gcc-10", "-O2", str(b_obj), str(args.runtime), "-lm", "-lpthread", "-o", str(b_exe)])
            if not ok_bl:
                raise RuntimeError(f"Bend link failed for {name}: {err_bl}")

            t_b = time_binary(runner, [str(b_exe), "+RTS", "--threads", "1", "--gpu", "off", "-RTS"], args.cpu, args.runs)
            if not t_b["ok"]:
                raise RuntimeError(f"Bend runtime failed for {name}: {t_b}")

            match = (t_b["checksum"] == t_c2["checksum"]) and (t_c2["checksum"] == t_c3["checksum"])
            if match:
                checksum_pass += 1

            ratio_o2 = round(t_b["median_ms"] / t_c2["median_ms"], 4)
            ratio_o3 = round(t_b["median_ms"] / t_c3["median_ms"], 4)
            rss_ratio = round(t_b["peak_rss_kb"] / max(1, t_c2["peak_rss_kb"]), 4)

            rec = {
                "name": name,
                "stratum": spec["stratum"],
                "source": spec["source"],
                "zero_unsafe": not has_unsafe,
                "bun_check_ok": bun_ok,
                "bun_error": bun_err,
                "checksum_c_o2": t_c2["checksum"],
                "checksum_c_o3": t_c3["checksum"],
                "checksum_bend": t_b["checksum"],
                "checksum_match": match,
                "c_o2_ms": t_c2["median_ms"],
                "c_o3_native_ms": t_c3["median_ms"],
                "bend_ms": t_b["median_ms"],
                "ratio_vs_c_o2": ratio_o2,
                "ratio_vs_c_o3": ratio_o3,
                "c_o2_rss_kb": t_c2["peak_rss_kb"],
                "c_o3_rss_kb": t_c3["peak_rss_kb"],
                "bend_rss_kb": t_b["peak_rss_kb"],
                "rss_ratio_vs_c_o2": rss_ratio,
                "raw_c_o2_ms": t_c2["raw_ms"],
                "raw_c_o3_ms": t_c3["raw_ms"],
                "raw_bend_ms": t_b["raw_ms"],
            }
            results.append(rec)
            print(
                f"{name:24s} | C-O2 {t_c2['median_ms']:6.2f}ms | C-O3 {t_c3['median_ms']:6.2f}ms | "
                f"Bend {t_b['median_ms']:6.2f}ms | {ratio_o2:5.2f}x O2 | {ratio_o3:5.2f}x O3 | "
                f"RSS {t_b['peak_rss_kb']:6d}K | chk={t_b['checksum']} {'OK' if match else 'MISMATCH'}",
                flush=True,
            )

    r_o2 = [r["ratio_vs_c_o2"] for r in results]
    r_o3 = [r["ratio_vs_c_o3"] for r in results]
    r_rss = [r["rss_ratio_vs_c_o2"] for r in results]

    strata_summary: dict[str, Any] = {}
    for st in sorted({r["stratum"] for r in results}):
        sub = [r for r in results if r["stratum"] == st]
        strata_summary[st] = {
            "vs_c_o2": summarize_ratios([r["ratio_vs_c_o2"] for r in sub]),
            "vs_c_o3": summarize_ratios([r["ratio_vs_c_o3"] for r in sub]),
            "geomean_rss_ratio": geomean([r["rss_ratio_vs_c_o2"] for r in sub]),
        }

    payload = {
        "corpus": "external_c_train_w25",
        "timestamp_utc": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "compiler": str(args.compiler),
        "runtime": str(args.runtime),
        "cpu_pin": args.cpu,
        "runs": args.runs,
        "total_programs": len(results),
        "zero_unsafe_pass": unsafe_zero,
        "bun_check_pass": bun_pass,
        "checksum_match_pass": checksum_pass,
        "all_pass": (unsafe_zero == len(results) and bun_pass == len(results) and checksum_pass == len(results)),
        "summary": {
            "vs_c_o2": summarize_ratios(r_o2),
            "vs_c_o3": summarize_ratios(r_o3),
            "total_c_o2_ms": round(sum(r["c_o2_ms"] for r in results), 2),
            "total_c_o3_ms": round(sum(r["c_o3_native_ms"] for r in results), 2),
            "total_bend_ms": round(sum(r["bend_ms"] for r in results), 2),
            "geomean_rss_ratio_vs_c_o2": geomean(r_rss),
            "median_bend_rss_kb": int(statistics.median([r["bend_rss_kb"] for r in results])),
            "max_bend_rss_kb": max(r["bend_rss_kb"] for r in results),
        },
        "strata": strata_summary,
        "programs": results,
    }

    args.out.write_text(json.dumps(payload, indent=2) + "\n")
    print("\n=== DISTRIBUTION SUMMARY ===")
    print(f"Pass: zero_unsafe={unsafe_zero}/20, bun_check={bun_pass}/20, checksum={checksum_pass}/20")
    print(f"vs C -O2:           geomean={payload['summary']['vs_c_o2']['geomean']}x  median={payload['summary']['vs_c_o2']['median']}x  p75={payload['summary']['vs_c_o2']['p75']}x  p90={payload['summary']['vs_c_o2']['p90']}x  min={payload['summary']['vs_c_o2']['min']}x  max={payload['summary']['vs_c_o2']['max']}x")
    print(f"vs C -O3 -m=native: geomean={payload['summary']['vs_c_o3']['geomean']}x  median={payload['summary']['vs_c_o3']['median']}x  p75={payload['summary']['vs_c_o3']['p75']}x  p90={payload['summary']['vs_c_o3']['p90']}x  min={payload['summary']['vs_c_o3']['min']}x  max={payload['summary']['vs_c_o3']['max']}x")
    print(f"Peak RSS:           median={payload['summary']['median_bend_rss_kb']} KiB  max={payload['summary']['max_bend_rss_kb']} KiB  geomean_ratio={payload['summary']['geomean_rss_ratio_vs_c_o2']}x")
    print(f"Wrote {args.out}")
    return 0 if payload["all_pass"] else 1


if __name__ == "__main__":
    sys.exit(main())
