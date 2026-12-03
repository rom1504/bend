#!/usr/bin/env python3
"""Fast 200-case checker conformance test against expect_upstream (no bun needed)."""
from __future__ import annotations
import argparse
import json
import subprocess
import tempfile
import time
from pathlib import Path

ROOT = Path("/home/ai/bend2_agy")
CORPUS = ROOT / "research/agy/bend5k/check_conformance_corpus.json"
DEFAULT_BIN = Path("/tmp/agy_b5k_l33_front/s1")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bend5k", type=Path, default=DEFAULT_BIN)
    args = ap.parse_args()

    d = json.loads(CORPUS.read_text(encoding="utf-8"))
    all_cases = d.get("cases", []) + d.get("v2_parametric_cases", []) + d.get("v3_dependent_cases", [])
    t0 = time.perf_counter()
    passed = 0
    fails = []
    with tempfile.TemporaryDirectory(prefix="fast_conf_") as td:
        for i, c in enumerate(all_cases):
            if "code" in c:
                p = Path(td) / f"c{i}.bend"
                p.write_text(c["code"], encoding="utf-8")
            else:
                p = ROOT / c["file"]
            r = subprocess.run([str(args.bend5k), "--check-only", str(p)], capture_output=True, text=True, timeout=15)
            got = "accept" if r.returncode == 0 else "reject"
            exp = c["expect_upstream"]
            if got == exp:
                passed += 1
            else:
                fails.append((c["id"], exp, got, (r.stderr or r.stdout).strip()[:100]))
    dt = time.perf_counter() - t0
    print(f"fast_conf ({args.bend5k.name}): {passed}/{len(all_cases)} PASS in {dt:.2f}s")
    for f in fails[:20]:
        print("  FAIL:", f)
    return 0 if not fails else 1


if __name__ == "__main__":
    raise SystemExit(main())
