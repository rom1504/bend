#!/usr/bin/env python3
"""Assemble modular selfhost/bend_wat/*.wat into bend_wat.wasm and validate."""
import argparse
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
DIR = pathlib.Path(__file__).resolve().parent
WAT2WASM = ROOT / "selfhost/.assets/bin/wat2wasm"
WASM_VALIDATE = ROOT / "selfhost/.assets/bin/wasm-validate"

DEFAULT_ORDER = [
    "mem.wat",
    "lex.wat",
    "parse.wat",
    "check.wat",
    "lower.wat",
    "opt.wat",
    "emit.wat",
    "main.wat",
]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--modules", nargs="*", default=None, help="Explicit .wat modules to assemble")
    ap.add_argument("-o", "--out", default=str(DIR / "build/bend_wat.wasm"))
    args = ap.parse_args()

    mods = args.modules if args.modules else [m for m in DEFAULT_ORDER if (DIR / m).exists()]
    if not mods:
        print("No .wat modules found", file=sys.stderr)
        return 1

    out_wasm = pathlib.Path(args.out)
    out_wasm.parent.mkdir(parents=True, exist_ok=True)
    out_wat = out_wasm.with_suffix(".wat")

    parts = ["(module\n"]
    total_loc = 0
    for m in mods:
        p = DIR / m
        txt = p.read_text()
        total_loc += len(txt.splitlines())
        parts.append(f"\n  ;; === {m} ({len(txt.splitlines())} LOC) ===\n")
        parts.append(txt)
        parts.append("\n")
    parts.append(")\n")
    out_wat.write_text("".join(parts))

    r = subprocess.run(
        [str(WAT2WASM), "--enable-tail-call", str(out_wat), "-o", str(out_wasm)],
        capture_output=True,
        text=True,
    )
    if r.returncode != 0:
        print(r.stderr, file=sys.stderr)
        return r.returncode

    rv = subprocess.run(
        [str(WASM_VALIDATE), "--enable-tail-call", str(out_wasm)],
        capture_output=True,
        text=True,
    )
    if rv.returncode != 0:
        print(rv.stderr, file=sys.stderr)
        return rv.returncode

    sz = out_wasm.stat().st_size
    print(f"OK: {out_wasm} ({sz:,} B / {sz/1024:.1f} KiB) from {len(mods)} modules ({total_loc:,} WAT LOC)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
