#!/usr/bin/env python3
"""Build and verify the self-contained single-file bend_wat browser playground HTML.

Embeds gzip(level=9) + base64-encoded `build/bend_wat.wasm` into `playground.html`
to produce `playground_standalone.html` (target: < 150 KB total, zero server/CORS,
DecompressionStream("gzip") + inline Blob Web Worker).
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
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEFAULT_WASM = HERE / "build/bend_wat.wasm"
DEFAULT_TEMPLATE = HERE / "playground.html"
DEFAULT_OUT = HERE / "playground_standalone.html"
WASM_SLOT_MARKER = "<!-- EMBEDDED_BEND_WAT_WASM_SLOT -->"
DEFAULT_NODE = Path("/home/ai/.nvm/versions/node/v24.22.1/bin/node")
SIZE_TARGET_BYTES = 150 * 1024  # 150 KiB target


def build_standalone_html(template_path: Path, wasm_path: Path, out_path: Path) -> dict[str, int | str]:
    if not template_path.exists():
        raise FileNotFoundError(f"Template not found: {template_path}")
    if not wasm_path.exists():
        raise FileNotFoundError(f"Compiler wasm not found: {wasm_path} (build with: python3 selfhost/bend_wat/build.py)")

    template = template_path.read_text(encoding="utf-8")
    if WASM_SLOT_MARKER not in template:
        raise RuntimeError(f"Template {template_path} is missing slot marker {WASM_SLOT_MARKER!r}")

    raw_bytes = wasm_path.read_bytes()
    if len(raw_bytes) < 8 or raw_bytes[:4] != b"\x00asm":
        raise RuntimeError(f"{wasm_path} does not start with WebAssembly magic header")

    sha256 = hashlib.sha256(raw_bytes).hexdigest()
    gz_bytes = gzip.compress(raw_bytes, compresslevel=9, mtime=0)
    b64_str = base64.b64encode(gz_bytes).decode("ascii")

    injected = f'<script id="embedded-bend-wat-wasm">window.EMBEDDED_BEND_WAT_WASM_GZIP_B64 = "{b64_str}";</script>'
    standalone = template.replace(WASM_SLOT_MARKER, injected, 1)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(standalone, encoding="utf-8")

    final_bytes = out_path.stat().st_size
    ratio = (len(gz_bytes) / len(raw_bytes)) * 100.0
    budget_ok = final_bytes <= SIZE_TARGET_BYTES
    print(f"[bundle] raw .wasm  : {len(raw_bytes):>10,} B ({len(raw_bytes)/1024:6.1f} KiB)  sha256={sha256}", flush=True)
    print(f"[bundle] wasm gz -9 : {len(gz_bytes):>10,} B ({len(gz_bytes)/1024:6.1f} KiB)  ({ratio:.1f}% of raw)", flush=True)
    print(
        f"[bundle] final HTML : {final_bytes:>10,} B ({final_bytes/1024:6.1f} KiB) -> {out_path}  "
        f"[{'OK <= 150 KiB' if budget_ok else 'WARN > 150 KiB'}]",
        flush=True,
    )
    return {
        "raw_bytes": len(raw_bytes),
        "gz_bytes": len(gz_bytes),
        "html_bytes": final_bytes,
        "sha256": sha256,
    }


def resolve_node() -> str:
    if DEFAULT_NODE.exists():
        return str(DEFAULT_NODE)
    found = shutil.which("node")
    if found:
        return found
    raise RuntimeError("Node v24 binary not found for --verify smoke test")


def verify_standalone_html(html_path: Path, opt_lvl: int = 2, cpu_pin: str = "3") -> bool:
    if not html_path.exists():
        print(f"FAIL  standalone HTML not found: {html_path}", file=sys.stderr)
        return False

    html = html_path.read_text(encoding="utf-8")
    m_wasm = re.search(
        r'<script id="embedded-bend-wat-wasm">window\.EMBEDDED_BEND_WAT_WASM_GZIP_B64\s*=\s*"([A-Za-z0-9+/=\s]+)";</script>',
        html,
    )
    if not m_wasm:
        print(f"FAIL  No embedded bend_wat.wasm payload found in {html_path}", file=sys.stderr)
        return False

    core_tag = '<script id="bend-wat-runtime-core">'
    if core_tag not in html:
        print(f"FAIL  Missing {core_tag} in {html_path}", file=sys.stderr)
        return False
    c_start = html.index(core_tag) + len(core_tag)
    c_end = html.index("</script>", c_start)
    core_js = html[c_start:c_end]

    work_dir = Path(tempfile.mkdtemp(prefix="bend_wat_pg_verify_"))
    try:
        b64_file = work_dir / "wasm.b64"
        b64_file.write_text(m_wasm.group(1), encoding="utf-8")

        harness = work_dir / "verify_playground.mjs"
        harness.write_text(
            core_js
            + f"""
import {{ readFileSync }} from "node:fs";

const wasmB64 = readFileSync({json.dumps(str(b64_file))}, "utf8");
const t0 = performance.now();
const compBytes = await decodeEmbeddedGzipBase64(wasmB64);
const decMs = performance.now() - t0;
const valid = WebAssembly.validate(compBytes);
const tc0 = performance.now();
const compMod = await WebAssembly.compile(compBytes);
const modMs = performance.now() - tc0;

console.log(`[verify] bend_wat.wasm = ${{compBytes.length}} B (${{(compBytes.length / 1024).toFixed(1)}} KiB), gunzip=${{decMs.toFixed(1)}}ms, compile=${{modMs.toFixed(1)}}ms, valid=${{valid}}`);
if (!valid) {{
  console.error("FAIL: WebAssembly.validate(bend_wat.wasm) returned false");
  process.exit(1);
}}

const checks = [
  ["Hello", "Hello from bend_wat! (len=20)", false],
  ["Fib", "fib(35) = 9227465", false],
  ["N-Body", "N-Body (16x300) =", false],
  ["Editdist", "Editdist (64x64) =", false],
  ["Queens", "8-Queens solutions = 92", false],
  ["Mandelbrot Canvas", "BEND_CANVAS 320 200", true],
  ["Raytrace Canvas", "BEND_CANVAS_RGB 240 160", true],
];

let pass = 0;
for (const [name, expectSub, needCanvas] of checks) {{
  const src = BEND_WAT_EXAMPLES[name];
  const res = await compileAndRunBendWat(compMod, src, {int(opt_lvl)});
  const cv = needCanvas ? parseBendCanvasOutput(res.stdout) : null;
  const canvasOk = !needCanvas || (cv && cv.width > 0 && cv.height > 0 && cv.rgba.length === cv.width * cv.height * 4 && cv.nonBlack > 5000);
  const ok = res.ok && res.valid && res.stdout.includes(expectSub) && canvasOk;
  const cvTag = needCanvas ? `  canvas=${{cv ? `${{cv.width}}x${{cv.height}}(${{cv.nonBlack}}px)` : "NONE"}}` : "";
  console.log(
    `${{ok ? "PASS" : "FAIL"}}  [${{name.padEnd(17)}}]  compile=${{res.compileMs.toFixed(2).padStart(6)}}ms  ` +
    `run=${{(res.runMs || 0).toFixed(2).padStart(6)}}ms  size=${{(res.wasmBytes ? res.wasmBytes.length : 0)}}B${{cvTag}}`
  );
  if (!ok) console.error(`  detail: stage=${{res.stage}} stderr=${{res.stderr}} stdout=${{res.stdout.slice(0, 120)}}`);
  else pass++;
}}
console.log(`[verify] Presets: ${{pass}}/${{checks.length}} PASS`);
process.exit(pass === checks.length ? 0 : 1);
""",
            encoding="utf-8",
        )

        node_bin = resolve_node()
        cmd = ["timeout", "120", "taskset", "-c", cpu_pin, node_bin, str(harness)]
        print(f"[verify] Running headless Node v24 smoke test ({node_bin})...", flush=True)
        res = subprocess.run(cmd, capture_output=True, text=True, env=os.environ.copy(), timeout=135)
        if res.stdout:
            print(res.stdout, end="", flush=True)
        if res.stderr:
            print(res.stderr, end="", file=sys.stderr, flush=True)
        return res.returncode == 0
    finally:
        shutil.rmtree(work_dir, ignore_errors=True)


def main() -> int:
    ap = argparse.ArgumentParser(
        description="Build and verify the self-contained single-file bend_wat browser playground HTML."
    )
    ap.add_argument("--wasm", type=Path, default=DEFAULT_WASM, help="Path to bend_wat.wasm (default: build/bend_wat.wasm)")
    ap.add_argument("--template", type=Path, default=DEFAULT_TEMPLATE, help="Path to playground.html template")
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT, help="Output standalone HTML path (default: playground_standalone.html)")
    ap.add_argument("--opt", type=int, default=2, choices=[0, 2], help="Optimization level for --verify presets (default: 2)")
    ap.add_argument("--cpu", default="3", help="CPU core for taskset pinning during --verify (default: 3)")
    ap.add_argument("--verify", action="store_true", help="Run headless Node v24 smoke test on the built standalone HTML")
    ap.add_argument("--verify-only", action="store_true", help="Skip building and only run --verify on --out")
    args = ap.parse_args()

    if not args.verify_only:
        build_standalone_html(args.template, args.wasm, args.out)

    if args.verify or args.verify_only:
        ok = verify_standalone_html(args.out, opt_lvl=args.opt, cpu_pin=args.cpu)
        return 0 if ok else 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
