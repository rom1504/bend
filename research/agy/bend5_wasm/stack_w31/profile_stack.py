#!/usr/bin/env python3
"""Profile and binary-search the V8 --stack-size floor of bend5_wasm.wasm.

Usage:
  python3 profile_stack.py [--wasm PATH] [--mode search|trace|analyze|all] [--stack-kb KB]
"""

from __future__ import annotations

import argparse
import base64
import gzip
import hashlib
import json
import os
import re
import subprocess
import sys
import time
from collections import Counter
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[4]
STANDALONE_HTML = REPO_ROOT / "selfhost/bend5_wasm/playground_standalone.html"
NODE = Path("/home/ai/.nvm/versions/node/v24.22.1/bin/node")
WORK_DIR = Path("/tmp/agy_w31_wstk")
CPU_PIN = "3"

PRESETS = [
    ("Hello World", "Hello from Bend5 WebAssembly! (len=29)"),
    ("Fibonacci", "fib(35) = 9227465"),
    ("Queens", "8-Queens solutions = 92"),
    ("N-Body", "N-Body (16 systems x 300 steps, SIMD128) ="),
    ("Mandelbrot", "#"),
]


def extract_from_standalone(work_dir: Path) -> tuple[Path, Path, str]:
    html = STANDALONE_HTML.read_text(encoding="utf-8")
    m_wasm = re.search(
        r'<script id="embedded-bend5-wasm">window\.EMBEDDED_BEND5_WASM_GZIP_B64\s*=\s*"([A-Za-z0-9+/=\s]+)";</script>',
        html,
    )
    m_src = re.search(
        r'<script id="embedded-bend5-sources">window\.EMBEDDED_BEND5_SOURCES_GZIP_B64\s*=\s*"([A-Za-z0-9+/=\s]+)";</script>',
        html,
    )
    if not m_wasm or not m_src:
        raise RuntimeError("Missing embedded wasm or sources in playground_standalone.html")
    core_tag = '<script id="bend5-runtime-core">'
    c_start = html.index(core_tag) + len(core_tag)
    c_end = html.index("</script>", c_start)
    core_js = html[c_start:c_end]

    work_dir.mkdir(parents=True, exist_ok=True)
    wasm_path = work_dir / "s1.wasm"
    src_path = work_dir / "sources.json"
    wasm_bytes = gzip.decompress(base64.b64decode(m_wasm.group(1)))
    src_bytes = gzip.decompress(base64.b64decode(m_src.group(1)))
    wasm_path.write_bytes(wasm_bytes)
    src_path.write_bytes(src_bytes)
    return wasm_path, src_path, core_js


def write_harness(work_dir: Path, core_js: str) -> Path:
    harness = work_dir / "stack_harness.mjs"
    harness.write_text(
        core_js
        + """
import { readFileSync } from "node:fs";

const wasmPath = process.argv[2];
const srcPath = process.argv[3];
const target = process.argv[4]; // "selfhost" | "presets" | preset name
const wantTrace = process.argv.includes("--trace");

Error.stackTraceLimit = 200;

const compBytes = new Uint8Array(readFileSync(wasmPath));
const compSources = JSON.parse(readFileSync(srcPath, "utf8"));
const compMod = await WebAssembly.compile(compBytes);

if (target === "selfhost") {
  // Run self-host directly (uncaught exception gives full stack trace when --trace)
  const sh = await runSelfHostInVfs(compMod, compBytes, compSources, "-O2");
  if (sh.ok && sh.valid && sh.bitIdentical) {
    console.log(JSON.stringify({
      ok: true,
      compileMs: sh.compileMs,
      size: sh.wasmBytes.length,
      sha256: sh.outputSha256,
      bitIdentical: sh.bitIdentical,
    }));
    process.exit(0);
  } else {
    console.log(JSON.stringify({
      ok: false,
      stderr: sh.stderr || "",
      stdout: sh.stdout || "",
      err: sh.error || "",
      inputSha256: sh.inputSha256 || "",
      outputSha256: sh.outputSha256 || "",
    }));
    process.exit(1);
  }
} else if (target === "selfhost_raw") {
  // Bypass try/catch in runSelfHostInVfs by running via runWasmInstance or catching Error.stack
  const vfsFiles = new Map();
  for (const [k, v] of Object.entries(compSources)) {
    vfsFiles.set("/" + k, new TextEncoder().encode(v));
  }
  const outPath = "/s2.wasm";
  const args = ["-O2", "--manifest", "/bend5_wasm.manifest", "-o", outPath];
  const host = createBendHost(vfsFiles, args);
  try {
    const inst = await WebAssembly.instantiate(compMod, host.imports);
    host.bind(inst);
    inst.exports.main();
    console.log("OK");
    process.exit(0);
  } catch (e) {
    if (e && e.name === "ExitSignal" && e.code === 0) {
      console.log("OK");
      process.exit(0);
    }
    console.error("EXCEPTION:", e && e.name, e && e.message);
    if (e && e.stack) console.error(e.stack);
    process.exit(1);
  }
} else {
  const names = target === "presets"
    ? ["Hello World", "Fibonacci", "Queens", "N-Body", "Mandelbrot"]
    : [target];
  let allOk = true;
  for (const name of names) {
    const src = BEND5_EXAMPLES[name];
    const res = await compileAndRunBend(compMod, src, "-O2", { useBaseCache: false });
    const ok = res.ok && res.valid;
    console.log(JSON.stringify({
      preset: name,
      ok,
      compileMs: res.compileMs,
      runMs: res.runMs,
      stderr: ok ? "" : (res.stderr || res.error || ""),
    }));
    if (!ok) allOk = false;
  }
  process.exit(allOk ? 0 : 1);
}
""",
        encoding="utf-8",
    )
    return harness


def run_node_stack(
    harness: Path,
    wasm_path: Path,
    src_path: Path,
    target: str,
    stack_kb: int,
    extra_args: list[str] | None = None,
) -> tuple[bool, str, str, float]:
    cmd = [
        "flock",
        "/tmp/agy_node_emit.lock",
        "timeout",
        "120",
        "taskset",
        "-c",
        CPU_PIN,
        str(NODE),
        "--max-old-space-size=1536",
        f"--stack-size={stack_kb}",
        str(harness),
        str(wasm_path),
        str(src_path),
        target,
    ]
    if extra_args:
        cmd.extend(extra_args)
    t0 = time.perf_counter()
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=135)
    dt = time.perf_counter() - t0
    return res.returncode == 0, res.stdout, res.stderr, dt


def binary_search_stack(
    harness: Path,
    wasm_path: Path,
    src_path: Path,
    target: str,
    lo_fail: int = 24,
    hi_pass: int = 2048,
) -> int:
    # Auto-scale hi_pass if needed
    while True:
        ok_hi, out_hi, err_hi, dt_hi = run_node_stack(harness, wasm_path, src_path, target, hi_pass)
        if ok_hi:
            print(f"  [bsearch {target}] {hi_pass:4d} KB -> PASS ({dt_hi:.2f}s)", flush=True)
            break
        print(f"  [bsearch {target}] {hi_pass:4d} KB -> FAIL ({dt_hi:.2f}s)", flush=True)
        if hi_pass >= 8192:
            print(f"  [bsearch {target}] FAILED even at {hi_pass} KB! err={err_hi[:300]}", flush=True)
            return -1
        lo_fail = hi_pass
        hi_pass *= 2

    # Probe standard checkpoints downward quickly
    checkpoints = [1024, 512, 256, 192, 128, 96, 64, 48, 32]
    hi = hi_pass
    lo = lo_fail
    for cp in checkpoints:
        if cp >= hi or cp <= lo:
            continue
        ok, _, _, dt = run_node_stack(harness, wasm_path, src_path, target, cp)
        print(f"  [bsearch {target}] {cp:4d} KB -> {'PASS' if ok else 'FAIL'} ({dt:.2f}s)", flush=True)
        if ok:
            hi = cp
        else:
            lo = cp
            break

    # Binary search between lo (fails) and hi (passes)
    while hi - lo > 4:
        mid = (lo + hi) // 2
        ok, _, _, dt = run_node_stack(harness, wasm_path, src_path, target, mid)
        print(f"  [bsearch {target}] {mid:4d} KB -> {'PASS' if ok else 'FAIL'} ({dt:.2f}s)", flush=True)
        if ok:
            hi = mid
        else:
            lo = mid
    return hi


def analyze_wasm(wasm_path: Path) -> list[dict]:
    data = wasm_path.read_bytes()

    def uleb(p: int) -> tuple[int, int]:
        v = s = 0
        while True:
            b = data[p]
            p += 1
            v |= (b & 0x7F) << s
            if not (b & 0x80):
                return v, p
            s += 7

    pos = 8
    types: list[tuple[int, int]] = []
    num_imports = 0
    func_type_idxs: list[int] = []
    code_bodies: list[bytes] = []

    while pos < len(data):
        sec_id = data[pos]
        pos += 1
        sec_len, pos = uleb(pos)
        end = pos + sec_len
        if sec_id == 1:
            cnt, p = uleb(pos)
            for _ in range(cnt):
                assert data[p] == 0x60
                p += 1
                np, p = uleb(p)
                p += np
                nr, p = uleb(p)
                p += nr
                types.append((np, nr))
        elif sec_id == 2:
            cnt, p = uleb(pos)
            for _ in range(cnt):
                ml, p = uleb(p)
                p += ml
                nl, p = uleb(p)
                p += nl
                kind = data[p]
                p += 1
                if kind == 0:
                    _, p = uleb(p)
                    num_imports += 1
                else:
                    raise RuntimeError(f"Unsupported import kind {kind}")
        elif sec_id == 3:
            cnt, p = uleb(pos)
            for _ in range(cnt):
                ti, p = uleb(p)
                func_type_idxs.append(ti)
        elif sec_id == 10:
            cnt, p = uleb(pos)
            for _ in range(cnt):
                blen, p = uleb(p)
                code_bodies.append(data[p : p + blen])
                p += blen
        pos = end

    funcs: list[dict] = []
    for i, body in enumerate(code_bodies):
        fidx = num_imports + i
        np, nr = types[func_type_idxs[i]]
        # parse locals
        p = 0
        def buleb(q: int) -> tuple[int, int]:
            v = s = 0
            while True:
                b = body[q]
                q += 1
                v |= (b & 0x7F) << s
                if not (b & 0x80):
                    return v, q
                s += 7
        ndecls, p = buleb(p)
        local_bytes = 0
        local_counts = Counter()
        val_sizes = {0x7F: 4, 0x7E: 8, 0x7D: 4, 0x7C: 8, 0x7B: 16}
        val_names = {0x7F: "i32", 0x7E: "i64", 0x7D: "f32", 0x7C: "f64", 0x7B: "v128"}
        for _ in range(ndecls):
            c, p = buleb(p)
            vt = body[p]
            p += 1
            local_counts[val_names.get(vt, hex(vt))] += c
            local_bytes += c * val_sizes.get(vt, 8)
        total_locals = sum(local_counts.values())
        funcs.append({
            "fidx": fidx,
            "params": np,
            "locals": total_locals,
            "local_counts": dict(local_counts),
            "local_bytes": local_bytes,
            "body_bytes": len(body),
        })
    return funcs


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--wasm", type=Path, default=None)
    ap.add_argument("--sources", type=Path, default=None)
    ap.add_argument("--mode", choices=["search", "trace", "analyze", "all"], default="all")
    ap.add_argument("--stack-kb", type=int, default=128)
    ap.add_argument("--target", default="selfhost")
    args = ap.parse_args()

    extracted_wasm, extracted_src, core_js = extract_from_standalone(WORK_DIR)
    wasm_path = args.wasm if args.wasm else extracted_wasm
    src_path = args.sources if args.sources else extracted_src
    harness = write_harness(WORK_DIR, core_js)

    print(f"[info] wasm={wasm_path} ({wasm_path.stat().st_size:,} B, sha256={hashlib.sha256(wasm_path.read_bytes()).hexdigest()[:16]})", flush=True)

    if args.mode in ("analyze", "all"):
        funcs = analyze_wasm(wasm_path)
        print(f"[analyze] total defined functions: {len(funcs)} (indices 16..{16 + len(funcs) - 1})", flush=True)
        by_locals = sorted(funcs, key=lambda x: x["local_bytes"], reverse=True)
        print("[analyze] Top 20 functions by local-frame bytes:", flush=True)
        for f in by_locals[:20]:
            print(f"  wasm-function[{f['fidx']:4d}] params={f['params']:2d} locals={f['locals']:4d} ({f['local_bytes']:5d} B) body={f['body_bytes']:6d} B  {f['local_counts']}", flush=True)

    if args.mode in ("search", "all"):
        print("\n[search] === Self-Host (s1.wasm -> s2.wasm) ===", flush=True)
        sh_floor = binary_search_stack(harness, wasm_path, src_path, "selfhost", lo_fail=24, hi_pass=1024)
        print(f"[result] Self-Host min --stack-size: {sh_floor} KB", flush=True)

        print("\n[search] === All 5 Presets (uncached) ===", flush=True)
        for name, _ in PRESETS:
            p_floor = binary_search_stack(harness, wasm_path, src_path, name, lo_fail=16, hi_pass=1024)
            print(f"[result] Preset [{name:11s}] min --stack-size: {p_floor} KB", flush=True)

    if args.mode == "trace":
        ok, out, err, dt = run_node_stack(harness, wasm_path, src_path, args.target, args.stack_kb, ["--trace"])
        print(f"[trace] target={args.target} stack={args.stack_kb}KB ok={ok} ({dt:.2f}s)", flush=True)
        if out:
            print("--- STDOUT ---\n" + out)
        if err:
            print("--- STDERR ---\n" + err)

    return 0


if __name__ == "__main__":
    sys.exit(main())
