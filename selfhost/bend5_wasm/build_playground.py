#!/usr/bin/env python3
"""Build and verify the self-contained single-file Bend5 WebAssembly playground HTML.

Embeds gzip(level=9) + base64-encoded `bend5_wasm.wasm` (`s1.wasm`) directly into
`playground_standalone.html` so it opens on `file://` with zero server, zero CORS,
and Compile & Run immediately enabled.
"""

from __future__ import annotations

import argparse
import base64
import gzip
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parent.parent
MANIFEST = HERE / "bend5_wasm.manifest"
DEFAULT_TEMPLATE = HERE / "playground.html"
DEFAULT_OUT = HERE / "playground_standalone.html"
SLOT_MARKER = "<!-- EMBEDDED_BEND5_WASM_SLOT -->"

LOCKED_NATIVE = Path("/home/ai/bend2_agy/research/agy/locked_native.sh")
BEND5K_O2 = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RT_OBJ = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
BUN = Path("/home/ai/bend2_agy/selfhost/.assets/bin/bun")
CC = "/usr/bin/x86_64-linux-gnu-gcc-10"
CPU_PIN = "2"


def _run(cmd: list[str], *, env: dict[str, str] | None = None, timeout: int = 120) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, capture_output=True, text=True, env=env, timeout=timeout)


def build_s1_wasm(work_dir: Path, cpu_pin: str = CPU_PIN) -> Path:
    obj = work_dir / "bend5_wasm.o"
    exe = work_dir / "bend5_wasm"
    s1 = work_dir / "s1.wasm"
    native_env = dict(os.environ, AGY_NATIVE_VMEM_KB="33554432")

    t0 = time.perf_counter()
    r1 = _run(
        ["bash", str(LOCKED_NATIVE), "taskset", "-c", cpu_pin, str(BEND5K_O2), "-O2", "--manifest", str(MANIFEST), str(obj)],
        env=native_env,
        timeout=150,
    )
    if r1.returncode != 0 or not obj.exists():
        raise RuntimeError(f"bend5k_o2 compile failed (rc={r1.returncode}):\n{r1.stderr}\n{r1.stdout}")

    r2 = _run([CC, "-no-pie", str(obj), str(RT_OBJ), "-pthread", "-lm", "-o", str(exe)], timeout=60)
    if r2.returncode != 0 or not exe.exists():
        raise RuntimeError(f"gcc link failed (rc={r2.returncode}):\n{r2.stderr}")

    r3 = _run(
        ["bash", str(LOCKED_NATIVE), "taskset", "-c", cpu_pin, str(exe), "-O2", "--manifest", str(MANIFEST), "-o", str(s1)],
        env=native_env,
        timeout=150,
    )
    if r3.returncode != 0 or not s1.exists():
        raise RuntimeError(f"bend5_wasm s1.wasm emit failed (rc={r3.returncode}):\n{r3.stderr}\n{r3.stdout}")

    dt = time.perf_counter() - t0
    print(f"[build] s1.wasm built in {dt:.2f}s ({s1.stat().st_size:,} B)", flush=True)
    return s1


def build_standalone_html(template_path: Path, wasm_path: Path, out_path: Path) -> dict[str, int | str]:
    template = template_path.read_text(encoding="utf-8")
    if SLOT_MARKER not in template:
        raise RuntimeError(f"Template {template_path} is missing slot marker {SLOT_MARKER!r}")

    raw_bytes = wasm_path.read_bytes()
    if len(raw_bytes) < 8 or raw_bytes[:4] != b"\x00asm":
        raise RuntimeError(f"{wasm_path} does not start with WebAssembly magic header")

    sha256 = hashlib.sha256(raw_bytes).hexdigest()
    gz_bytes = gzip.compress(raw_bytes, compresslevel=9, mtime=0)
    b64_str = base64.b64encode(gz_bytes).decode("ascii")

    injected = f'<script id="embedded-bend5-wasm">window.EMBEDDED_BEND5_WASM_GZIP_B64 = "{b64_str}";</script>'
    standalone = template.replace(SLOT_MARKER, injected, 1)
    out_path.write_text(standalone, encoding="utf-8")
    final_bytes = out_path.stat().st_size

    ratio = (len(gz_bytes) / len(raw_bytes)) * 100.0
    print(f"[bundle] raw .wasm  : {len(raw_bytes):>10,} B ({len(raw_bytes)/1024:7.1f} KiB)  sha256={sha256}")
    print(f"[bundle] gzip -9    : {len(gz_bytes):>10,} B ({len(gz_bytes)/1024:7.1f} KiB)  ({ratio:.1f}% of raw)")
    print(f"[bundle] base64     : {len(b64_str):>10,} B ({len(b64_str)/1024:7.1f} KiB)")
    print(f"[bundle] final HTML : {final_bytes:>10,} B ({final_bytes/1024:7.1f} KiB / {final_bytes/(1024*1024):.2f} MiB) -> {out_path}")
    return {
        "raw_bytes": len(raw_bytes),
        "gz_bytes": len(gz_bytes),
        "b64_bytes": len(b64_str),
        "html_bytes": final_bytes,
        "sha256": sha256,
    }


def verify_standalone_html(html_path: Path, cpu_pin: str = CPU_PIN) -> bool:
    html = html_path.read_text(encoding="utf-8")

    # 1. Extract embedded gzip+base64 payload exactly as stored in standalone HTML
    m_js = re.search(
        r'<script id="embedded-bend5-wasm">window\.EMBEDDED_BEND5_WASM_GZIP_B64\s*=\s*"([A-Za-z0-9+/=\s]+)";</script>',
        html,
    )
    m_tag = re.search(
        r'<script id="embedded-bend5-wasm" type="application/gzip\+base64">([A-Za-z0-9+/=\s]+)</script>',
        html,
    )
    if m_js:
        embedded_b64 = m_js.group(1)
    elif m_tag:
        embedded_b64 = m_tag.group(1)
    else:
        print(f"FAIL  No embedded bend5_wasm payload found in {html_path}", file=sys.stderr)
        return False

    # 2. Extract the exact runtime core script from standalone HTML
    core_tag = '<script id="bend5-runtime-core">'
    if core_tag not in html:
        print(f"FAIL  Missing {core_tag} in {html_path}", file=sys.stderr)
        return False
    c_start = html.index(core_tag) + len(core_tag)
    c_end = html.index("</script>", c_start)
    core_js = html[c_start:c_end]

    work_dir = Path(tempfile.mkdtemp(prefix="agy_pg_verify_"))
    try:
        payload_file = work_dir / "payload.b64"
        payload_file.write_text(embedded_b64, encoding="utf-8")

        harness = work_dir / "verify_standalone.mjs"
        harness.write_text(
            core_js
            + f"""
import {{ readFileSync }} from "node:fs";

const b64 = readFileSync({json.dumps(str(payload_file))}, "utf8");
const t0 = performance.now();
const compBytes = await decodeEmbeddedGzipBase64(b64);
const decMs = performance.now() - t0;
const valid = WebAssembly.validate(compBytes);
console.log(`[verify] decompressed=${{compBytes.length}} B in ${{decMs.toFixed(1)}} ms  WebAssembly.validate=${{valid}}`);
if (!valid) {{
  console.error("FAIL: WebAssembly.validate(compBytes) returned false");
  process.exit(1);
}}

const checks = [
  ["Hello World", "Hello from Bend5 WebAssembly! (len=29)", false],
  ["Fibonacci", "fib(35) = 9227465", false],
  ["Queens", "8-Queens solutions = 92", false],
  ["N-Body", "N-Body (16 systems x 300 steps, SIMD128) =", true],
  ["Mandelbrot", "#", false],
];

let pass = 0;
for (const [name, expectSub, needSimd] of checks) {{
  const res = await compileAndRunBend(compBytes, BEND5_EXAMPLES[name], "-O2");
  const ok = res.ok && res.valid && res.stdout.includes(expectSub) && (!needSimd || res.simd128);
  const preview = JSON.stringify((res.stdout || res.stderr || "").trim().slice(0, 60));
  console.log(`${{ok ? "PASS" : "FAIL"}}  [${{name}}]  compile=${{res.compileMs.toFixed(1)}}ms  run=${{(res.runMs || 0).toFixed(2)}}ms  size=${{res.wasmBytes ? res.wasmBytes.length : 0}}B  simd=${{res.simd128}}  out=${{preview}}`);
  if (ok) pass++;
}}
console.log(`[verify] Presets: ${{pass}}/${{checks.length}} PASS`);
process.exit(pass === checks.length ? 0 : 1);
""",
            encoding="utf-8",
        )

        bun_env = dict(os.environ, BUN_JSC_maxPerThreadStackUsage="16777216")
        cmd = [
            "flock",
            "/tmp/agy_bun_build.lock",
            "timeout",
            "60",
            "taskset",
            "-c",
            cpu_pin,
            str(BUN),
            "run",
            str(harness),
        ]
        res = _run(cmd, env=bun_env, timeout=75)
        if res.stdout:
            print(res.stdout, end="", flush=True)
        if res.stderr:
            print(res.stderr, end="", file=sys.stderr, flush=True)
        return res.returncode == 0
    finally:
        shutil.rmtree(work_dir, ignore_errors=True)


def main() -> int:
    ap = argparse.ArgumentParser(description="Build self-contained Bend5 WebAssembly playground HTML.")
    ap.add_argument("--wasm", type=Path, default=None, help="Path to prebuilt bend5_wasm.wasm (default: build s1.wasm in /tmp)")
    ap.add_argument("--template", type=Path, default=DEFAULT_TEMPLATE, help="Path to playground.html template")
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT, help="Output standalone HTML path")
    ap.add_argument("--cpu", default=CPU_PIN, help="CPU core to pin via taskset (default: 2)")
    ap.add_argument("--verify", action="store_true", help="Verify standalone HTML end-to-end in Bun (DecompressionStream + 5 presets)")
    ap.add_argument("--verify-only", action="store_true", help="Skip building and only verify --out")
    args = ap.parse_args()

    if not args.verify_only:
        work_dir: Path | None = None
        try:
            if args.wasm is not None:
                wasm_path = args.wasm
            else:
                work_dir = Path(tempfile.mkdtemp(prefix="agy_pg_build_"))
                wasm_path = build_s1_wasm(work_dir, cpu_pin=args.cpu)
            build_standalone_html(args.template, wasm_path, args.out)
        finally:
            if work_dir is not None:
                shutil.rmtree(work_dir, ignore_errors=True)

    if args.verify or args.verify_only:
        ok = verify_standalone_html(args.out, cpu_pin=args.cpu)
        return 0 if ok else 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
