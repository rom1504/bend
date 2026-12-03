#!/usr/bin/env python3
"""Fast metrics, hygiene, build, and bit-identity harness for Wave 33 L33-SLIM-FAST-FRONT."""
from __future__ import annotations
import argparse
import hashlib
import os
import re
import resource
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path("/home/ai/bend2_agy")
WT = Path(__file__).resolve().parents[4]
B5K_DIR = WT / "selfhost/bend5k"
MANIFEST = B5K_DIR / "bend5k.manifest"
PROVEN32 = ROOT / "selfhost/build/agy/bend5k/bend5k_o2"
RT_OBJ = ROOT / "selfhost/build/agy/unified/runtime-agy.o"
LOCKED_NATIVE = ROOT / "research/agy/locked_native.sh"
CC = "/usr/bin/x86_64-linux-gnu-gcc-10"
WORK = Path("/tmp/agy_b5k_l33_front")

TARGETS = ["lower.bend", "check.bend", "parse.bend", "lex.bend", "core.bend"]
BASELINE = {
    "lower.bend": (2280, 137324, 300),
    "check.bend": (2320, 108116, 317),
    "parse.bend": (976, 48785, 87),
    "lex.bend": (312, 15353, 41),
    "core.bend": (287, 11382, 76),
}


def is_string_only_line(line: str) -> bool:
    s = line.strip()
    return s.startswith('"') and (s.endswith('"') or s.endswith('" ++'))


def check_hygiene() -> bool:
    tot_loc = tot_bytes = tot_defs = 0
    b_loc = b_bytes = b_defs = 0
    ok = True
    print(f"{'File':12s} {'LOC':>6s} {'dLOC':>7s} {'Bytes':>8s} {'dBytes':>8s} {'Defs':>5s} {'dDefs':>6s}  >100  ;  @unsafe")
    for name in TARGETS:
        text = (B5K_DIR / name).read_text(encoding="utf-8")
        lines = text.splitlines()
        loc = len(lines)
        nbytes = len(text.encode("utf-8"))
        ndefs = len(re.findall(r"^(?:def|type)\s+", text, re.M))
        gt100 = sum(1 for l in lines if len(l) > 100 and not is_string_only_line(l))
        # Semicolon check excluding string literals
        semis = 0
        for l in lines:
            if ";" in l and not is_string_only_line(l):
                stripped = re.sub(r'"(?:\\.|[^"\\])*"', '""', l)
                if ";" in stripped:
                    semis += 1
        unsafe = len(re.findall(r"^\s*@unsafe\b", text, re.M))
        bl, bb, bd = BASELINE[name]
        tot_loc += loc; tot_bytes += nbytes; tot_defs += ndefs
        b_loc += bl; b_bytes += bb; b_defs += bd
        if gt100 > 0 or semis > 0 or unsafe > 0:
            ok = False
        print(
            f"{name:12s} {loc:6d} {loc-bl:+7d} {nbytes:8d} {nbytes-bb:+8d} {ndefs:5d} {ndefs-bd:+6d}"
            f"  {gt100:4d} {semis:2d}  {unsafe:7d}"
        )
    print(
        f"{'TOTAL':12s} {tot_loc:6d} {tot_loc-b_loc:+7d} {tot_bytes:8d} {tot_bytes-b_bytes:+8d}"
        f" {tot_defs:5d} {tot_defs-b_defs:+6d}"
    )
    return ok


def run_timed(cmd: list[str], vmem_kb: int = 16777216, cpu: str | None = None) -> tuple[int, float, float, str, str]:
    env = os.environ.copy()
    env["AGY_NATIVE_VMEM_KB"] = str(vmem_kb)
    env["AGY_NATIVE_TIMEOUT"] = "180"
    py_runner = [
        sys.executable, "-c",
        "import subprocess, time, resource, sys\n"
        "t0 = time.perf_counter()\n"
        "p = subprocess.run(sys.argv[1:], capture_output=True, text=True)\n"
        "dt = time.perf_counter() - t0\n"
        "rss = resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss / 1024.0\n"
        "print(f'__METRIC__ {p.returncode} {dt:.4f} {rss:.2f}')\n"
        "if p.stdout: sys.stdout.write(p.stdout)\n"
        "if p.stderr: sys.stderr.write(p.stderr)\n",
        *cmd,
    ]
    full = (["taskset", "-c", cpu] if cpu else []) + ["bash", str(LOCKED_NATIVE)] + py_runner
    r = subprocess.run(full, capture_output=True, text=True, env=env)
    rc, dt, rss = r.returncode, 0.0, 0.0
    out_lines = []
    for line in r.stdout.splitlines():
        if line.startswith("__METRIC__ "):
            parts = line.split()
            rc, dt, rss = int(parts[1]), float(parts[2]), float(parts[3])
        else:
            out_lines.append(line)
    return rc, dt, rss, "\n".join(out_lines), r.stderr


def build_stage(compiler: Path, out_obj: Path, out_bin: Path, cpu: str | None = None) -> tuple[float, float]:
    WORK.mkdir(parents=True, exist_ok=True)
    rc, dt, rss, out, err = run_timed(
        [str(compiler), "-O2", "--manifest", str(MANIFEST), str(out_obj)], cpu=cpu
    )
    if rc != 0 or not out_obj.exists():
        raise RuntimeError(f"compile failed (rc={rc}):\n{out}\n{err}")
    rl = subprocess.run(
        [CC, "-no-pie", str(out_obj), str(RT_OBJ), "-o", str(out_bin), "-lm", "-lpthread"],
        capture_output=True, text=True,
    )
    if rl.returncode != 0:
        raise RuntimeError(f"link failed:\n{rl.stderr}")
    return dt, rss


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--hygiene-only", action="store_true")
    ap.add_argument("--three-stage", action="store_true")
    ap.add_argument("--cpu", default=None)
    args = ap.parse_args()

    hyg = check_hygiene()
    if args.hygiene_only:
        return 0 if hyg else 1

    print("\n--- Building s1 with Proven-32 ---")
    s1_o = WORK / "s1.o"
    s1 = WORK / "s1"
    dt1, rss1 = build_stage(PROVEN32, s1_o, s1, cpu=args.cpu)
    print(f"s1 build (Proven-32 -> s1): {dt1:.3f}s, {rss1:.1f} MiB")

    print("\n--- Measuring s1 --check-only --manifest ---")
    rc, dt_chk, rss_chk, out, err = run_timed(
        [str(s1), "--check-only", "--manifest", str(MANIFEST)], cpu=args.cpu
    )
    print(f"s1 --check-only: rc={rc} time={dt_chk:.3f}s rss={rss_chk:.1f} MiB | {out.strip()}")
    if rc != 0:
        print(err)
        return 1

    print("\n--- Building s2 with s1 (-O2 --manifest) ---")
    s2_o = WORK / "s2.o"
    s2 = WORK / "s2"
    dt2, rss2 = build_stage(s1, s2_o, s2, cpu=args.cpu)
    print(f"s2 build (s1 -> s2): {dt2:.3f}s, {rss2:.1f} MiB")

    if args.three_stage:
        print("\n--- Building s3 with s2 (-O2 --manifest) ---")
        s3_o = WORK / "s3.o"
        s3 = WORK / "s3"
        dt3, rss3 = build_stage(s2, s3_o, s3, cpu=args.cpu)
        h2 = hashlib.sha256(s2_o.read_bytes()).hexdigest()
        h3 = hashlib.sha256(s3_o.read_bytes()).hexdigest()
        print(f"s3 build (s2 -> s3): {dt3:.3f}s, {rss3:.1f} MiB")
        print(f"s2.o sha256: {h2}")
        print(f"s3.o sha256: {h3}")
        print(f"3-stage bit-identical: {'PASS' if h2 == h3 else 'FAIL'}")
        if h2 != h3:
            return 1
    return 0 if hyg else 1


if __name__ == "__main__":
    raise SystemExit(main())
