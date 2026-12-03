#!/usr/bin/env python3
"""Build and verify the self-contained single-file Bend5 WebAssembly playground HTML.

Embeds:
1. gzip(level=9) + base64-encoded `bend5_wasm.wasm` (`s1.wasm`)
2. gzip(level=9) + base64-encoded JSON bundle of `bend5_wasm.manifest` + all `*.bend` compiler sources

so `playground_standalone.html` opens on `file://` with zero server, zero CORS,
fast Base-cached interactive compiles, and live 1-click in-browser self-hosting (`s1 == s2`).
"""

from __future__ import annotations

import argparse
import base64
import gzip
import hashlib
import json
import os
import re
import resource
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
WASM_SLOT_MARKER = "<!-- EMBEDDED_BEND5_WASM_SLOT -->"
SOURCES_SLOT_MARKER = "<!-- EMBEDDED_BEND5_SOURCES_SLOT -->"

LOCKED_NATIVE = Path("/home/ai/bend2_agy/research/agy/locked_native.sh")
BEND5K_O2 = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RT_OBJ = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
BUN = Path("/home/ai/bend2_agy/selfhost/.assets/bin/bun")
NODE = Path("/home/ai/.nvm/versions/node/v24.22.1/bin/node")
CC = "/usr/bin/x86_64-linux-gnu-gcc-10"
CPU_PIN = "3"


def _set_stack_limit() -> None:
    try:
        soft, hard = resource.getrlimit(resource.RLIMIT_STACK)
        want = 16 * 1024 * 1024
        if soft < want:
            target = want if hard == resource.RLIM_INFINITY else min(want, hard)
            resource.setrlimit(resource.RLIMIT_STACK, (target, hard))
    except (OSError, ValueError):
        pass


def _run(
    cmd: list[str],
    *,
    env: dict[str, str] | None = None,
    timeout: int = 120,
    stack_16m: bool = False,
) -> subprocess.CompletedProcess:
    return subprocess.run(
        cmd,
        capture_output=True,
        text=True,
        env=env,
        timeout=timeout,
        preexec_fn=_set_stack_limit if stack_16m else None,
    )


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


def load_compiler_sources_bundle() -> tuple[bytes, int]:
    manifest_text = MANIFEST.read_text(encoding="utf-8")
    mods = [l.strip() for l in manifest_text.splitlines() if l.strip() and not l.strip().startswith("#")]
    bundle: dict[str, str] = {"bend5_wasm.manifest": manifest_text}
    for m in mods:
        bundle[m] = (HERE / m).read_text(encoding="utf-8")
    raw_json = json.dumps(bundle, separators=(",", ":"), sort_keys=False).encode("utf-8")
    return raw_json, len(bundle)


def build_standalone_html(template_path: Path, wasm_path: Path, out_path: Path) -> dict[str, int | str]:
    template = template_path.read_text(encoding="utf-8")
    if WASM_SLOT_MARKER not in template:
        raise RuntimeError(f"Template {template_path} is missing slot marker {WASM_SLOT_MARKER!r}")
    if SOURCES_SLOT_MARKER not in template:
        raise RuntimeError(f"Template {template_path} is missing slot marker {SOURCES_SLOT_MARKER!r}")

    raw_bytes = wasm_path.read_bytes()
    if len(raw_bytes) < 8 or raw_bytes[:4] != b"\x00asm":
        raise RuntimeError(f"{wasm_path} does not start with WebAssembly magic header")

    sha256 = hashlib.sha256(raw_bytes).hexdigest()
    gz_bytes = gzip.compress(raw_bytes, compresslevel=9, mtime=0)
    b64_str = base64.b64encode(gz_bytes).decode("ascii")

    src_raw, src_count = load_compiler_sources_bundle()
    src_gz = gzip.compress(src_raw, compresslevel=9, mtime=0)
    src_b64 = base64.b64encode(src_gz).decode("ascii")

    injected_wasm = f'<script id="embedded-bend5-wasm">window.EMBEDDED_BEND5_WASM_GZIP_B64 = "{b64_str}";</script>'
    injected_src = (
        f'<script id="embedded-bend5-sources">window.EMBEDDED_BEND5_SOURCES_GZIP_B64 = "{src_b64}";</script>'
    )
    standalone = template.replace(WASM_SLOT_MARKER, injected_wasm, 1).replace(SOURCES_SLOT_MARKER, injected_src, 1)
    out_path.write_text(standalone, encoding="utf-8")
    final_bytes = out_path.stat().st_size

    ratio = (len(gz_bytes) / len(raw_bytes)) * 100.0
    src_ratio = (len(src_gz) / len(src_raw)) * 100.0
    print(f"[bundle] raw .wasm  : {len(raw_bytes):>10,} B ({len(raw_bytes)/1024:7.1f} KiB)  sha256={sha256}")
    print(f"[bundle] wasm gz -9 : {len(gz_bytes):>10,} B ({len(gz_bytes)/1024:7.1f} KiB)  ({ratio:.1f}% of raw)")
    print(f"[bundle] sources    : {len(src_raw):>10,} B ({src_count} files) -> gz -9 {len(src_gz):,} B ({src_ratio:.1f}%)")
    print(f"[bundle] final HTML : {final_bytes:>10,} B ({final_bytes/1024:7.1f} KiB / {final_bytes/(1024*1024):.2f} MiB) -> {out_path}")
    return {
        "raw_bytes": len(raw_bytes),
        "gz_bytes": len(gz_bytes),
        "src_raw_bytes": len(src_raw),
        "src_gz_bytes": len(src_gz),
        "html_bytes": final_bytes,
        "sha256": sha256,
    }


def verify_standalone_html(html_path: Path, cpu_pin: str = CPU_PIN) -> bool:
    html = html_path.read_text(encoding="utf-8")

    m_wasm = re.search(
        r'<script id="embedded-bend5-wasm">window\.EMBEDDED_BEND5_WASM_GZIP_B64\s*=\s*"([A-Za-z0-9+/=\s]+)";</script>',
        html,
    )
    if not m_wasm:
        print(f"FAIL  No embedded bend5_wasm payload found in {html_path}", file=sys.stderr)
        return False

    m_src = re.search(
        r'<script id="embedded-bend5-sources">window\.EMBEDDED_BEND5_SOURCES_GZIP_B64\s*=\s*"([A-Za-z0-9+/=\s]+)";</script>',
        html,
    )
    if not m_src:
        print(f"FAIL  No embedded bend5_wasm sources payload found in {html_path}", file=sys.stderr)
        return False

    core_tag = '<script id="bend5-runtime-core">'
    if core_tag not in html:
        print(f"FAIL  Missing {core_tag} in {html_path}", file=sys.stderr)
        return False
    c_start = html.index(core_tag) + len(core_tag)
    c_end = html.index("</script>", c_start)
    core_js = html[c_start:c_end]

    work_dir = Path(tempfile.mkdtemp(prefix="agy_pg2_verify_"))
    try:
        wasm_b64_file = work_dir / "wasm.b64"
        src_b64_file = work_dir / "sources.b64"
        wasm_b64_file.write_text(m_wasm.group(1), encoding="utf-8")
        src_b64_file.write_text(m_src.group(1), encoding="utf-8")

        harness = work_dir / "verify_standalone.mjs"
        harness.write_text(
            core_js
            + f"""
import {{ readFileSync }} from "node:fs";

const wasmB64 = readFileSync({json.dumps(str(wasm_b64_file))}, "utf8");
const srcB64 = readFileSync({json.dumps(str(src_b64_file))}, "utf8");

const t0 = performance.now();
const compBytes = await decodeEmbeddedGzipBase64(wasmB64);
const decWasmMs = performance.now() - t0;

const t1 = performance.now();
const compSources = await decodeEmbeddedSourcesGzipBase64(srcB64);
const decSrcMs = performance.now() - t1;

const valid = WebAssembly.validate(compBytes);
const tc0 = performance.now();
const compMod = await WebAssembly.compile(compBytes);
const compModMs = performance.now() - tc0;
console.log(`[verify] wasm=${{compBytes.length}} B (gunzip ${{decWasmMs.toFixed(1)}}ms, compile ${{compModMs.toFixed(1)}}ms, valid=${{valid}})`);
console.log(`[verify] sources=${{Object.keys(compSources).length}} files (gunzip ${{decSrcMs.toFixed(1)}}ms)`);
if (!valid) {{
  console.error("FAIL: WebAssembly.validate(compBytes) returned false");
  process.exit(1);
}}

// 1. Uncached vs Cold vs Warm Base Cache check on Hello World
const uncachedHello = await compileAndRunBend(compMod, BEND5_EXAMPLES["Hello World"], "-O2", {{ useBaseCache: false }});
console.log(`[verify] Hello World uncached: compile=${{uncachedHello.compileMs.toFixed(1)}}ms  size=${{uncachedHello.wasmBytes.length}}B`);

// 2. All 7 presets (including Mandelbrot Canvas & Raytrace Canvas): Cold vs Warm with Base Cache enabled
const checks = [
  ["Hello World", "Hello from Bend5 WebAssembly! (len=29)", false, false],
  ["Fibonacci", "fib(35) = 9227465", false, false],
  ["Queens", "8-Queens solutions = 92", false, false],
  ["N-Body", "N-Body (16 systems x 300 steps, SIMD128) =", true, false],
  ["Mandelbrot", "#", false, false],
  ["Mandelbrot Canvas", "BEND_CANVAS 320 200", false, true],
  ["Raytrace Canvas", "BEND_CANVAS_RGB 240 160", false, true],
];

let pass = 0;
let sharedCache = null;
for (const [name, expectSub, needSimd, needCanvas] of checks) {{
  const src = BEND5_EXAMPLES[name];
  const cold = await compileAndRunBend(compMod, src, "-O2", {{ useBaseCache: true, baseCacheBytes: null }});
  const warm = await compileAndRunBend(compMod, src, "-O2", {{ useBaseCache: true, baseCacheBytes: cold.baseCacheBytes }});
  sharedCache = cold.baseCacheBytes;
  const shaCold = cold.wasmBytes ? await sha256Hex(cold.wasmBytes) : "";
  const shaWarm = warm.wasmBytes ? await sha256Hex(warm.wasmBytes) : "";
  const bitMatch = shaCold.length === 64 && shaCold === shaWarm;
  const outMatch = cold.stdout === warm.stdout && (name !== "Hello World" || warm.stdout === uncachedHello.stdout);
  const cv = needCanvas ? parseBendCanvasOutput(warm.stdout) : null;
  const canvasOk = !needCanvas || (cv && cv.width > 0 && cv.height > 0 && cv.rgba.length === cv.width * cv.height * 4 && cv.nonBlack > 10000);
  const ok = cold.ok && warm.ok && warm.valid && warm.stdout.includes(expectSub)
    && (!needSimd || warm.simd128) && canvasOk && bitMatch && outMatch;
  const cvTag = needCanvas ? `  canvas=${{cv ? `${{cv.width}}x${{cv.height}}(${{cv.nonBlack}}px)` : "NONE"}}` : "";
  console.log(
    `${{ok ? "PASS" : "FAIL"}}  [${{name.padEnd(17)}}]  cold=${{cold.compileMs.toFixed(1).padStart(5)}}ms  ` +
    `warm=${{warm.compileMs.toFixed(1).padStart(5)}}ms  run=${{(warm.runMs || 0).toFixed(2).padStart(6)}}ms  ` +
    `size=${{(warm.wasmBytes ? warm.wasmBytes.length : 0)}}B  simd=${{warm.simd128}}  cold==warm=${{bitMatch}}  outMatch=${{outMatch}}${{cvTag}}`
  );
  if (ok) pass++;
}}
console.log(`[verify] Presets (Base Cache): ${{pass}}/${{checks.length}} PASS  (cache=${{sharedCache ? sharedCache.length : 0}} B)`);

// 3. In-Playground Self-Host Compiler (s1.wasm -> s2.wasm inside VFS, verify SHA-256(s1) == SHA-256(s2))
const sh = await runSelfHostInVfs(compMod, compBytes, compSources, "-O2");
const shOk = sh.ok && sh.valid && sh.bitIdentical;
console.log(
  `${{shOk ? "PASS" : "FAIL"}}  [Self-Host  ]  compile=${{(sh.compileMs / 1000).toFixed(2)}}s (${{sh.compileMs.toFixed(1)}}ms)  ` +
  `peak=${{sh.peakMib.toFixed(2)}}MiB  size=${{sh.wasmBytes ? sh.wasmBytes.length : 0}}B  ` +
  `s1==s2=${{sh.bitIdentical}}  sha256=${{sh.outputSha256}}`
);
if (!shOk) {{
  console.error("FAIL: Self-host failed:", sh.stderr || sh.stdout || `in=${{sh.inputSha256}} out=${{sh.outputSha256}}`);
}}
process.exit(pass === checks.length && shOk ? 0 : 1);
""",
            encoding="utf-8",
        )

        bun_env = {k: v for k, v in os.environ.items() if k != "BUN_JSC_maxPerThreadStackUsage"}
        bun_cmd = [
            "flock",
            "/tmp/agy_bun_build.lock",
            "timeout",
            "120",
            "taskset",
            "-c",
            cpu_pin,
            str(BUN),
            "run",
            str(harness),
        ]
        print("[verify] === Runtime 1/2: Bun (default stack) ===", flush=True)
        res_bun = _run(bun_cmd, env=bun_env, timeout=135, stack_16m=False)
        if res_bun.stdout:
            print(res_bun.stdout, end="", flush=True)
        if res_bun.stderr:
            print(res_bun.stderr, end="", file=sys.stderr, flush=True)
        if res_bun.returncode != 0:
            return False

        node_bin = str(NODE) if NODE.exists() else (shutil.which("node") or "")
        if not node_bin:
            print("FAIL  node binary not found for Chrome/V8 --stack-size=512 verification", file=sys.stderr)
            return False
        node_cmd = [
            "flock",
            "/tmp/agy_node_emit.lock",
            "timeout",
            "120",
            "taskset",
            "-c",
            cpu_pin,
            node_bin,
            "--max-old-space-size=1536",
            "--stack-size=512",
            str(harness),
        ]
        print("[verify] === Runtime 2/2: Node V8 (--stack-size=512, Chrome safety margin) ===", flush=True)
        res_node = _run(node_cmd, env=os.environ.copy(), timeout=135, stack_16m=False)
        if res_node.stdout:
            print(res_node.stdout, end="", flush=True)
        if res_node.stderr:
            print(res_node.stderr, end="", file=sys.stderr, flush=True)
        return res_node.returncode == 0
    finally:
        shutil.rmtree(work_dir, ignore_errors=True)


def main() -> int:
    ap = argparse.ArgumentParser(description="Build self-contained Bend5 WebAssembly playground HTML.")
    ap.add_argument("--wasm", type=Path, default=None, help="Path to prebuilt bend5_wasm.wasm (default: build s1.wasm in /tmp)")
    ap.add_argument("--template", type=Path, default=DEFAULT_TEMPLATE, help="Path to playground.html template")
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT, help="Output standalone HTML path")
    ap.add_argument("--cpu", default=CPU_PIN, help="CPU core to pin via taskset (default: 3)")
    ap.add_argument("--verify", action="store_true", help="Verify standalone HTML end-to-end in Bun (Base cache 5 presets + Self-Host)")
    ap.add_argument("--verify-only", action="store_true", help="Skip building and only verify --out")
    args = ap.parse_args()

    if not args.verify_only:
        work_dir: Path | None = None
        try:
            if args.wasm is not None:
                wasm_path = args.wasm
            else:
                work_dir = Path(tempfile.mkdtemp(prefix="agy_pg2_build_"))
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
