#!/usr/bin/env python3
"""Wave 31 Full Upstream `tests/**` Conformance Audit for `selfhost/bend5_wasm/`.

Audits the entire runnable non-foreign upstream `tests/**` suite (~730 printable
closed-main tests + 5 x86-runtime-fixed-ABI bonus tests) at BOTH `-O0` and `-O2`:
  1. Compiles sequentially on CPU 2 with `--base-cache` and `timeout 15` per test.
  2. Validates every emitted `.wasm` with `WebAssembly.validate`.
  3. Executes all valid `.wasm` modules in a batched Bun runner (in-process fresh
     WebAssembly instances per test, serialized under `/tmp/agy_bun_build.lock`),
     with automatic single-test isolation on timeout/crash.
  4. Compares stdout/exit code against `#|` expected lines and cross-references
     native `bend5k_o2` results from Wave 27 (`results_w27.json`).
"""
from __future__ import annotations

import argparse
import collections
import json
import os
import re
import signal
import statistics
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
DEFAULT_W27_JSON = ROOT / "research/agy/bend5k/conf_refresh_w27/results_w27.json"
DEFAULT_BEND5_WASM = Path("/tmp/agy_w31_wconf/bend5_wasm")
DEFAULT_WORK_DIR = Path("/tmp/agy_w31_wconf")
BUN_BIN = Path("/home/ai/bend2_agy/selfhost/.assets/bin/bun")
BUN_LOCK = "/tmp/agy_bun_build.lock"

BATCH_RUNNER_JS = r"""#!/usr/bin/env bun
import { closeSync, fstatSync, openSync, readFileSync, readSync, writeSync } from "node:fs";

const manifestPath = process.argv[2];
if (!manifestPath) {
  console.error("usage: bun run batch_run_wasm.mjs <manifest.json>");
  process.exit(2);
}

const items = JSON.parse(readFileSync(manifestPath, "utf8"));

class ExitSignal {
  constructor(code) {
    this.code = code;
  }
}

const f32Buf = new ArrayBuffer(4);
const f32View = new Float32Array(f32Buf);
const u32View = new Uint32Array(f32Buf);

function u32ToF32(bits) {
  u32View[0] = bits >>> 0;
  return f32View[0];
}

function f32ToU32(val) {
  f32View[0] = val;
  return u32View[0];
}

function f32Round(s) {
  const d = Number(s);
  if (Number.isNaN(d)) return NaN;
  const a = Math.abs(d);
  const f = Math.fround(a);
  const g = 2 * a - Math.min(f, 2 ** 128);
  if (g === f || Math.fround(g) !== g || g === Infinity) {
    return Math.sign(d) * f;
  }
  let k = 0;
  while ((a * 2 ** k) % 1 !== 0) k += 1;
  const m = /(\d*)\.?(\d*)(?:e([+-]?\d+))?$/i.exec(s);
  if (!m) return Math.sign(d) * f;
  const [, i, r, e] = m;
  const n = Number(e ?? 0) - r.length;
  const x = BigInt(i + r) * 2n ** BigInt(k) * 10n ** BigInt(Math.max(n, 0));
  const y = BigInt(a * 2 ** k) * 10n ** BigInt(Math.max(-n, 0));
  return Math.sign(d) * (x === y || (x > y) !== (g > f) ? f : g);
}

const F32_READ_RE = /^[\t\n\v\f\r ]*[+-]?((\d+(?:\.\d*)?|\.\d+)(e[+-]?\d+)?|inf(inity)?|nan)$/i;

function formatF32(f, forceDot = false) {
  if (Number.isNaN(f)) return "nan";
  if (!Number.isFinite(f)) return f < 0 ? "-inf" : "inf";
  if (Object.is(f, -0)) return forceDot ? "-0.0" : "-0";
  if (f === 0) return forceDot ? "0.0" : "0";
  let s = "nan";
  for (let p = 1; p <= 9 && f32Round(s) !== f; p += 1) {
    s = String(Number(f.toExponential(p - 1)));
  }
  s = s.replace("Infinity", "inf");
  if (forceDot && !s.includes(".") && !s.includes("e") && !s.includes("E")) s += ".0";
  return s;
}

const POSIX_ERR_MSG = {
  ENOENT: "No such file or directory",
  EACCES: "Permission denied",
  EEXIST: "File exists",
  EISDIR: "Is a directory",
  ENOTDIR: "Not a directory",
  EINVAL: "Invalid argument",
  EBADF: "Bad file descriptor",
  EPERM: "Operation not permitted",
  EMFILE: "Too many open files",
  ENOSPC: "No space left on device",
};

function posixErrMsg(e) {
  return (e && e.code && POSIX_ERR_MSG[e.code]) || (e && e.message) || String(e);
}

function escapeChar(cp, quote) {
  if (cp === 10) return "\\n";
  if (cp === 9) return "\\t";
  if (cp === 13) return "\\r";
  if (cp === 0) return "\\0";
  if (cp === 92 || cp === quote) return "\\" + String.fromCodePoint(cp);
  if (cp < 32 || cp === 127 || (cp >= 0xd800 && cp <= 0xdfff) || cp > 0x10ffff) {
    return `\\u{${cp.toString(16)}}`;
  }
  return String.fromCodePoint(cp);
}

function isListDesc(desc, idx) {
  if (desc[idx] !== 7 || desc[idx + 1] !== 1 || desc[idx + 2] !== 2) return false;
  return desc[idx + 4] === 4 && desc[idx + 5] === 0 && desc[idx + 7] === 5 && desc[idx + 8] === 2;
}

function isTupleDesc(desc, idx) {
  if (desc[idx] !== 7 || desc[idx + 1] !== 1 || desc[idx + 2] !== 1) return false;
  return desc[idx + 4] === 6 && desc[idx + 5] === 2;
}

async function runOne(item) {
  const { id, wasm_path } = item;
  let bytes;
  try {
    bytes = readFileSync(wasm_path);
  } catch (e) {
    return { id, valid: false, status: "io_error", exitCode: -1, stdout: "", stderr: String(e), trap: "", execMs: 0, peakMib: 0 };
  }

  if (!WebAssembly.validate(bytes)) {
    let detail = "WebAssembly.validate returned false";
    try {
      new WebAssembly.Module(bytes);
    } catch (e) {
      detail = String(e && e.message ? e.message : e);
    }
    return { id, valid: false, status: "validate_fail", exitCode: -1, stdout: "", stderr: detail, trap: detail, execMs: 0, peakMib: 0 };
  }

  let memory = null;
  let rtAlloc = null;
  const stdoutParts = [];
  const stderrParts = [];
  const openFiles = new Map();
  let nextFileId = 1;

  const memU64 = () => new BigUint64Array(memory.buffer);

  function readBendCodePoints(val) {
    const u64 = memU64();
    const cps = [];
    let cur = val;
    for (let steps = 0; steps < 50_000_000; steps++) {
      const tag = Number((cur >> 56n) & 0x7fn);
      const cid = Number((cur >> 40n) & 0xffffn);
      if (tag === 1 && cid === 0) break;
      if (tag !== 2 || cid !== 1) break;
      const ptr = Number(cur & 0xffffffffn);
      cps.push(Number(u64[ptr] & 0xffffffffn));
      cur = u64[ptr + 1];
    }
    return cps;
  }

  function readBendString(val) {
    const cps = readBendCodePoints(val);
    const chars = [];
    for (let i = 0; i < cps.length; i++) {
      const ch = cps[i];
      if ((ch >= 0xd800 && ch <= 0xdfff) || ch > 0x10ffff) chars.push("\uFFFD");
      else chars.push(String.fromCodePoint(ch));
    }
    return chars.join("");
  }

  function readByteList(val) {
    const u64 = memU64();
    const out = [];
    let cur = val;
    for (let steps = 0; steps < 50_000_000; steps++) {
      const tag = Number((cur >> 56n) & 0x7fn);
      const cid = Number((cur >> 40n) & 0xffffn);
      if (tag === 1 && cid === 4) break;
      if (tag !== 2 || cid !== 5) break;
      const ptr = Number(cur & 0xffffffffn);
      out.push(Number(u64[ptr] & 0xffn));
      cur = u64[ptr + 1];
    }
    return Uint8Array.from(out);
  }

  function allocBendString(str) {
    let cur = 0x0100000000000000n;
    const cps = Array.from(str, (c) => c.codePointAt(0));
    let u64 = memU64();
    for (let i = cps.length - 1; i >= 0; i--) {
      const ptr = rtAlloc(2);
      if (u64.buffer !== memory.buffer) u64 = memU64();
      u64[ptr] = BigInt(cps[i]);
      u64[ptr + 1] = cur;
      cur = 0x0200010000000000n | BigInt(ptr >>> 0);
    }
    return cur;
  }

  function allocTuple(a, b) {
    const ptr = rtAlloc(2);
    const u64 = memU64();
    u64[ptr] = a;
    u64[ptr + 1] = b;
    return 0x0200060000000000n | BigInt(ptr >>> 0);
  }

  function allocDone(v) {
    const ptr = rtAlloc(1);
    memU64()[ptr] = v;
    return 0x02000b0000000000n | BigInt(ptr >>> 0);
  }

  function allocFail(errno, msg) {
    const msgVal = allocBendString(String(msg));
    const tup = allocTuple(BigInt(errno >>> 0), msgVal);
    const ptr = rtAlloc(1);
    memU64()[ptr] = tup;
    return 0x02000a0000000000n | BigInt(ptr >>> 0);
  }

  function readNames(ptr, len) {
    const bytesView = new Uint8Array(memory.buffer, ptr, len);
    const dec = new TextDecoder("utf-8");
    const names = [];
    let start = 0;
    for (let i = 0; i < len; i++) {
      if (bytesView[i] === 0) {
        names.push(dec.decode(bytesView.subarray(start, i)));
        start = i + 1;
      }
    }
    return names;
  }

  function showVal(val, desc, names, idx, depth = 0) {
    if (depth > 2000) return "<depth-limit>";
    const kind = desc[idx];
    if (kind === 0) return String(val & 0xffffffffn);
    if (kind === 1) return formatF32(u32ToF32(Number(val & 0xffffffffn)), true);
    if (kind === 2) return `${val}n`;
    if (kind === 3) return `'${escapeChar(Number(val & 0xffffffffn), 39)}'`;
    if (kind === 4) {
      const cps = readBendCodePoints(val);
      let out = '"';
      for (let i = 0; i < cps.length; i++) out += escapeChar(cps[i], 34);
      return out + '"';
    }
    if (kind === 5) return "{==}";
    if (kind === 6) {
      const u64 = memU64();
      const elemDesc = desc[idx + 1];
      const tag = Number((val >> 56n) & 0x7fn);
      const items = [];
      if (tag === 6) {
        const d = Number((val >> 40n) & 31n);
        const len = 1 << d;
        const ptr = Number(val & 0xffffffffn);
        for (let i = 0; i < len; i++) items.push(showVal(u64[ptr + i], desc, names, elemDesc, depth + 1));
      } else {
        let curVal = val;
        for (let steps = 0; steps < 10_000_000; steps++) {
          const c = Number((curVal >> 40n) & 0xffffn);
          if (c === 4) break;
          if (c !== 5) break;
          const p = Number(curVal & 0xffffffffn);
          items.push(showVal(u64[p], desc, names, elemDesc, depth + 1));
          curVal = u64[p + 1];
        }
      }
      return `[${items.join(", ")}]`;
    }
    if (kind === 7) {
      const u64 = memU64();
      if (isListDesc(desc, idx)) {
        const elemDesc = desc[idx + 10];
        const items = [];
        let curVal = val;
        for (let steps = 0; steps < 10_000_000; steps++) {
          const c = Number((curVal >> 40n) & 0xffffn);
          if (c === 4) break;
          if (c !== 5) break;
          const p = Number(curVal & 0xffffffffn);
          items.push(showVal(u64[p], desc, names, elemDesc, depth + 1));
          curVal = u64[p + 1];
        }
        return `[${items.join(", ")}]`;
      }
      if (isTupleDesc(desc, idx)) {
        const parts = [];
        let curVal = val;
        let curIdx = idx;
        while (isTupleDesc(desc, curIdx)) {
          const p = Number(curVal & 0xffffffffn);
          const fstDesc = desc[curIdx + 7];
          const sndDesc = desc[curIdx + 9];
          parts.push(showVal(u64[p], desc, names, fstDesc, depth + 1));
          curVal = u64[p + 1];
          curIdx = sndDesc;
        }
        parts.push(showVal(curVal, desc, names, curIdx, depth + 1));
        return `(${parts.join(", ")})`;
      }
      const isTagged = desc[idx + 1];
      const nCtors = desc[idx + 2];
      let cur = idx + 3;
      const tag = Number((val >> 56n) & 0x7fn);
      const cid = isTagged === 0 ? (val === 0n ? 18 : 14) : Number((val >> 40n) & 0xffffn);
      const ptr = Number(val & 0xffffffffn);
      for (let c = 0; c < nCtors; c++) {
        const nameIdx = desc[cur];
        const ctorCid = desc[cur + 1];
        const arity = desc[cur + 2];
        cur += 3;
        if (ctorCid === cid) {
          const cname = names[nameIdx] ?? `Ctor${cid}`;
          if (arity === 0) return `${cname}{}`;
          const parts = [];
          for (let f = 0; f < arity; f++) {
            const fidx = desc[cur + f * 2];
            const fdesc = desc[cur + f * 2 + 1];
            const fval = tag === 1 ? (val & 0xffffffffn) : u64[ptr + fidx];
            parts.push(showVal(fval, desc, names, fdesc, depth + 1));
          }
          return `${cname}{${parts.join(", ")}}`;
        }
        cur += arity * 2;
      }
      return `<ctor:${cid}>`;
    }
    return String(val);
  }

  const env = {
    print_str(val) { stdoutParts.push(readBendString(val) + "\n"); },
    print_err(val) { stderrParts.push(readBendString(val) + "\n"); },
    print_result(val, descPtr, descLen, namesPtr, namesLen) {
      const desc = new Uint32Array(memory.buffer, descPtr, descLen);
      const names = readNames(namesPtr, namesLen);
      stdoutParts.push(showVal(val, desc, names, 0) + "\n");
    },
    fail(code) {
      if (code === 7) stderrParts.push("bend: a Nat past the largest immediate 2^48-1\n");
      else stderrParts.push(`bend5_wasm runtime fail: ${code}\n`);
      throw new ExitSignal(1);
    },
    exit(code) {
      throw new ExitSignal(code);
    },
    f32_op(op, a, b) {
      switch (op) {
        case 137: return Math.fround(Math.exp(a));
        case 138: return Math.fround(Math.log(a));
        case 139: return Math.fround(Math.log2(a));
        case 140: return Math.fround(Math.log10(a));
        case 141: return Math.fround(Math.sin(a));
        case 142: return Math.fround(Math.cos(a));
        case 143: return Math.fround(Math.tan(a));
        case 144: return Math.fround(Math.asin(a));
        case 145: return Math.fround(Math.acos(a));
        case 146: return Math.fround(Math.atan(a));
        case 147: return Math.fround(Math.sinh(a));
        case 148: return Math.fround(Math.cosh(a));
        case 149: return Math.fround(Math.tanh(a));
        case 154: return a === 1 || b === 0 || (a === -1 && !Number.isFinite(b) && !Number.isNaN(b)) ? 1 : Math.fround(Math.pow(a, b));
        case 155: return Math.fround(Math.atan2(a, b));
        case 156: return Math.fround(a % b);
        default: return 0;
      }
    },
    f32_show(a) { return allocBendString(formatF32(a)); },
    f32_read(strVal) {
      const s = readBendString(strVal);
      if (!F32_READ_RE.test(s)) return 0x0100080000000000n;
      const v = f32Round(s.replace(/inf\w*/i, "Infinity"));
      const ptr = rtAlloc(1);
      memU64()[ptr] = BigInt(f32ToU32(v));
      return 0x0200090000000000n | BigInt(ptr >>> 0);
    },
    io_now() { return BigInt(Date.now()); },
    io_args() {
      const all = [wasm_path];
      let cur = 0x0100040000000000n;
      for (let i = all.length - 1; i >= 0; i--) {
        const sv = allocBendString(all[i]);
        const ptr = rtAlloc(2);
        const u64 = memU64();
        u64[ptr] = sv;
        u64[ptr + 1] = cur;
        cur = 0x0200050000000000n | BigInt(ptr >>> 0);
      }
      return cur;
    },
    file_open(pathVal, modeVal) {
      const path = readBendString(pathVal);
      const mode = readBendString(modeVal);
      try {
        const fd = openSync(path, mode);
        const id = nextFileId++;
        openFiles.set(id, fd);
        return allocDone(BigInt(id));
      } catch (e) {
        return allocFail(e.errno ? Math.abs(e.errno) : 1, posixErrMsg(e));
      }
    },
    file_read(fVal, nVal) {
      const id = Number(fVal & 0xffffffffn);
      const fd = openFiles.get(id);
      if (fd === undefined) return allocTuple(fVal, allocFail(9, "bad file handle"));
      const n = Number(nVal & 0xffffffffn);
      try {
        const buf = Buffer.alloc(n);
        let off = 0;
        while (off < n) {
          const got = readSync(fd, buf, off, n - off, null);
          if (got <= 0) break;
          off += got;
        }
        const sv = allocBendString(buf.subarray(0, off).toString("utf8"));
        return allocTuple(fVal, allocDone(sv));
      } catch (e) {
        return allocTuple(fVal, allocFail(e.errno ? Math.abs(e.errno) : 1, e.message || String(e)));
      }
    },
    file_size(fVal) {
      const id = Number(fVal & 0xffffffffn);
      const fd = openFiles.get(id);
      if (fd === undefined) return allocTuple(fVal, allocFail(9, "bad file handle"));
      try {
        const st = fstatSync(fd);
        return allocTuple(fVal, allocDone(BigInt(st.size >>> 0)));
      } catch (e) {
        return allocTuple(fVal, allocFail(e.errno ? Math.abs(e.errno) : 1, e.message || String(e)));
      }
    },
    file_write(fVal, sVal) {
      const id = Number(fVal & 0xffffffffn);
      const fd = openFiles.get(id);
      if (fd === undefined) return allocTuple(fVal, allocFail(9, "bad file handle"));
      try {
        const data = Buffer.from(readBendString(sVal), "utf8");
        writeSync(fd, data, 0, data.length);
        return allocTuple(fVal, allocDone(0x0100070000000000n));
      } catch (e) {
        return allocTuple(fVal, allocFail(e.errno ? Math.abs(e.errno) : 1, e.message || String(e)));
      }
    },
    file_write_bytes(fVal, bsVal) {
      const id = Number(fVal & 0xffffffffn);
      const fd = openFiles.get(id);
      if (fd === undefined) return allocTuple(fVal, allocFail(9, "bad file handle"));
      try {
        const data = readByteList(bsVal);
        let off = 0;
        while (off < data.length) {
          const w = writeSync(fd, data, off, data.length - off);
          if (w <= 0) break;
          off += w;
        }
        return allocTuple(fVal, allocDone(0x0100070000000000n));
      } catch (e) {
        return allocTuple(fVal, allocFail(e.errno ? Math.abs(e.errno) : 1, e.message || String(e)));
      }
    },
    file_close(fVal) {
      const id = Number(fVal & 0xffffffffn);
      const fd = openFiles.get(id);
      if (fd !== undefined) {
        openFiles.delete(id);
        try { closeSync(fd); } catch {}
      }
      return 0x0100070000000000n;
    },
  };

  const t0 = performance.now();
  let exitCode = 0;
  let trap = "";
  let status = "ok";
  try {
    const { instance } = await WebAssembly.instantiate(bytes, { env });
    memory = instance.exports.memory;
    rtAlloc = instance.exports.rt_alloc;
    instance.exports.main();
  } catch (e) {
    if (e instanceof ExitSignal) {
      exitCode = e.code;
      if (exitCode !== 0) status = "exit_nonzero";
    } else {
      status = "trap";
      exitCode = -1;
      trap = String(e && e.message ? e.message : e);
    }
  } finally {
    for (const fd of openFiles.values()) {
      try { closeSync(fd); } catch {}
    }
    openFiles.clear();
  }
  const execMs = Number((performance.now() - t0).toFixed(3));
  const peakMib = memory ? Number((memory.buffer.byteLength / (1024 * 1024)).toFixed(2)) : 0;
  return {
    id,
    valid: true,
    status,
    exitCode,
    stdout: stdoutParts.join(""),
    stderr: stderrParts.join(""),
    trap,
    execMs,
    peakMib,
  };
}

for (const item of items) {
  const res = await runOne(item);
  process.stdout.write(JSON.stringify(res) + "\n");
}
"""


def tidy(text: str) -> str:
    return re.sub(r"[ \t]+$", "", text, flags=re.M).strip()


def load_corpus(w27_json: Path, tests_dir: Path) -> tuple[list[dict], list[dict]]:
    """Load the exact 730 runnable printable tests and 5 x86 fixed-ABI tests from Wave 27."""
    d = json.loads(w27_json.read_text(encoding="utf-8"))
    lc = d["lane_c_closed_main_exec"]
    interp_rels = {r["rel"] if isinstance(r, dict) else r for r in lc["unsupported_interp_only"]}
    abi_rels = {r["rel"] if isinstance(r, dict) else r for r in lc["unsupported_fixed_abi"]}
    # Wave 27 REPORT.md also explicitly separates the 17 stuck/*.bend function-typed main tests
    runnable: list[dict] = []
    bonus_abi: list[dict] = []
    for row in d["all_exec_rows"]:
        rel = row["rel"]
        ns = row["ns"]
        if rel in interp_rels or row.get("is_interp_only"):
            continue
        fpath = tests_dir / rel
        if not fpath.exists():
            continue
        src = fpath.read_text(encoding="utf-8", errors="replace")
        want = tidy("\n".join(ln[2:] for ln in src.splitlines() if ln.startswith("#|")))
        # Wave 27 REPORT.md separates the 17 stuck/*.bend function-typed main tests (want contains '=>')
        if ns == "stuck" and "=>" in want:
            continue
        entry = {
            "rel": rel,
            "ns": ns,
            "path": fpath,
            "want": want,
            "w27_o0_status": row["o0"]["status"],
            "w27_o2_status": row["o2"]["status"],
            "fixed_abi_reason": row.get("fixed_abi_reason", ""),
        }
        if rel in abi_rels:
            bonus_abi.append(entry)
        else:
            runnable.append(entry)
    runnable.sort(key=lambda x: x["rel"])
    bonus_abi.sort(key=lambda x: x["rel"])
    return runnable, bonus_abi


def compile_one(
    bend5_wasm: Path,
    src_path: Path,
    out_wasm: Path,
    base_cache: Path,
    opt: str,
    cpu: int,
    timeout: int,
) -> dict:
    cmd = [
        "taskset", "-c", str(cpu),
        str(bend5_wasm),
        opt,
        "--base-cache", str(base_cache),
        str(src_path),
        "-o", str(out_wasm),
    ]
    t0 = time.perf_counter()
    try:
        r = subprocess.run(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            errors="replace",
            timeout=timeout,
        )
        ms = round((time.perf_counter() - t0) * 1000.0, 2)
        if r.returncode == 0 and out_wasm.exists():
            return {
                "ok": True,
                "rc": 0,
                "compile_ms": ms,
                "wasm_bytes": out_wasm.stat().st_size,
                "stderr": r.stderr.strip()[:240],
                "timeout": False,
            }
        return {
            "ok": False,
            "rc": r.returncode,
            "compile_ms": ms,
            "wasm_bytes": 0,
            "stderr": (r.stderr.strip() or r.stdout.strip())[:240],
            "timeout": False,
        }
    except subprocess.TimeoutExpired:
        ms = round((time.perf_counter() - t0) * 1000.0, 2)
        return {
            "ok": False,
            "rc": -999,
            "compile_ms": ms,
            "wasm_bytes": 0,
            "stderr": f"compile timeout>{timeout}s",
            "timeout": True,
        }


def run_bun_batch(
    runner_js: Path,
    batch: list[dict],
    work_dir: Path,
    cpu: int,
    batch_timeout: int,
    single_timeout: int,
) -> dict[str, dict]:
    """Run a batch of compiled .wasm files in a single Bun process under flock.
    If the batch times out or crashes, recursively/individually isolate the offending test."""
    results: dict[str, dict] = {}
    if not batch:
        return results
    manifest = work_dir / "batch_manifest.json"
    manifest.write_text(json.dumps(batch), encoding="utf-8")
    env = dict(os.environ, BUN_JSC_maxPerThreadStackUsage="16777216")
    timeout = single_timeout if len(batch) == 1 else batch_timeout
    cmd = [
        "flock", BUN_LOCK,
        "timeout", "-k", "1", str(timeout),
        "taskset", "-c", str(cpu),
        str(BUN_BIN), "run", str(runner_js), str(manifest),
    ]
    proc = subprocess.Popen(
        cmd,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        errors="replace",
        env=env,
        start_new_session=True,
    )
    timed_out = False
    try:
        stdout_txt, stderr_txt = proc.communicate(timeout=timeout + 5)
        rc = proc.returncode
        if rc == 124 or rc == 137:
            timed_out = True
    except subprocess.TimeoutExpired:
        timed_out = True
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        stdout_txt, stderr_txt = proc.communicate()
        rc = -999

    for ln in (stdout_txt or "").splitlines():
        ln = ln.strip()
        if not ln:
            continue
        try:
            obj = json.loads(ln)
            results[obj["id"]] = obj
        except json.JSONDecodeError:
            pass

    missing = [it for it in batch if it["id"] not in results]
    if not missing:
        return results
    if len(batch) == 1:
        it = batch[0]
        if timed_out:
            results[it["id"]] = {
                "id": it["id"],
                "valid": True,
                "status": "exec_timeout",
                "exitCode": -999,
                "stdout": "",
                "stderr": f"exec timeout>{single_timeout}s",
                "trap": f"timeout>{single_timeout}s",
                "execMs": single_timeout * 1000.0,
                "peakMib": 0.0,
            }
        else:
            results[it["id"]] = {
                "id": it["id"],
                "valid": True,
                "status": "bun_crash",
                "exitCode": rc,
                "stdout": (stdout_txt or "")[:200],
                "stderr": (stderr_txt or "").strip()[:240],
                "trap": f"bun exit {rc}: {(stderr_txt or '').strip()[:160]}",
                "execMs": 0.0,
                "peakMib": 0.0,
            }
        return results
    # Isolate the first missing item (it timed out or crashed Bun), then continue the rest
    first = missing[0]
    rest = missing[1:]
    print(f"    [isolate] {first['id']} (batch had {len(missing)} remaining, timed_out={timed_out})", flush=True)
    results.update(run_bun_batch(runner_js, [first], work_dir, cpu, batch_timeout, single_timeout))
    if rest:
        results.update(run_bun_batch(runner_js, rest, work_dir, cpu, batch_timeout, single_timeout))
    return results


def format_wasm_got(run_res: dict) -> str:
    merged = run_res["stdout"]
    if run_res["stderr"]:
        if merged and not merged.endswith("\n"):
            merged += "\n"
        merged += run_res["stderr"]
    got = tidy(merged)
    if run_res["status"] == "exec_timeout":
        return "timeout" if not got else f"{got}\ntimeout"
    rc = run_res["exitCode"]
    if rc != 0:
        tail = f"exit {rc}"
        return tail if not got else f"{got}\n{tail}"
    return got


def evaluate_opt(
    items: list[dict],
    opt: str,
    bend5_wasm: Path,
    work_dir: Path,
    base_cache: Path,
    runner_js: Path,
    cpu: int,
    compile_timeout: int,
    batch_size: int,
    batch_timeout: int,
    single_timeout: int,
) -> dict[str, dict]:
    tag = opt.lstrip("-")
    wasm_dir = work_dir / f"wasm_{tag}"
    wasm_dir.mkdir(parents=True, exist_ok=True)

    compiled: dict[str, dict] = {}
    run_queue: list[dict] = []
    t_comp0 = time.perf_counter()
    for idx, it in enumerate(items, 1):
        safe = it["rel"].replace("/", "__").replace(".", "_")
        out_wasm = wasm_dir / f"{safe}.wasm"
        cr = compile_one(bend5_wasm, it["path"], out_wasm, base_cache, opt, cpu, compile_timeout)
        compiled[it["rel"]] = cr
        if cr["ok"]:
            run_queue.append({"id": it["rel"], "wasm_path": str(out_wasm)})
        if idx % 100 == 0 or idx == len(items):
            el = time.perf_counter() - t_comp0
            print(f"[W31 {opt}] Compiled {idx}/{len(items)} ({len(run_queue)} ok) in {el:.1f}s", flush=True)

    t_run0 = time.perf_counter()
    exec_results: dict[str, dict] = {}
    for start in range(0, len(run_queue), batch_size):
        chunk = run_queue[start : start + batch_size]
        exec_results.update(run_bun_batch(runner_js, chunk, work_dir, cpu, batch_timeout, single_timeout))
        done_n = min(start + batch_size, len(run_queue))
        if done_n % (batch_size * 3) == 0 or done_n == len(run_queue):
            print(f"[W31 {opt}] Executed {done_n}/{len(run_queue)} in {time.perf_counter() - t_run0:.1f}s", flush=True)
    el_run = time.perf_counter() - t_run0
    print(f"[W31 {opt}] Validated & executed {len(run_queue)} .wasm modules in {el_run:.1f}s", flush=True)

    # Clean .wasm files for this opt level right away to keep /tmp tiny
    for p in wasm_dir.glob("*.wasm"):
        try:
            p.unlink()
        except OSError:
            pass

    out: dict[str, dict] = {}
    for it in items:
        rel = it["rel"]
        cr = compiled[rel]
        if not cr["ok"]:
            if not cr["timeout"]:
                got_c = f"{cr['stderr']}\nexit {cr['rc']}" if cr["stderr"] else f"exit {cr['rc']}"
                if got_c == it["want"]:
                    out[rel] = {
                        "status": "pass",
                        "valid": True,
                        "compile_ms": cr["compile_ms"],
                        "exec_ms": 0.0,
                        "wasm_bytes": 0,
                        "peak_mib": 0.0,
                        "detail": "expected_compile_reject",
                    }
                    continue
            st = "compile_timeout" if cr["timeout"] else "compile_fail"
            out[rel] = {
                "status": st,
                "valid": False,
                "compile_ms": cr["compile_ms"],
                "exec_ms": 0.0,
                "wasm_bytes": 0,
                "peak_mib": 0.0,
                "detail": cr["stderr"],
            }
            continue
        er = exec_results.get(rel)
        if er is None:
            out[rel] = {
                "status": "runner_missing",
                "valid": False,
                "compile_ms": cr["compile_ms"],
                "exec_ms": 0.0,
                "wasm_bytes": cr["wasm_bytes"],
                "peak_mib": 0.0,
                "detail": "missing from bun runner output",
            }
            continue
        if not er["valid"]:
            out[rel] = {
                "status": "validate_fail",
                "valid": False,
                "compile_ms": cr["compile_ms"],
                "exec_ms": er["execMs"],
                "wasm_bytes": cr["wasm_bytes"],
                "peak_mib": er["peakMib"],
                "detail": er["trap"][:240],
            }
            continue
        if er["status"] == "exec_timeout":
            out[rel] = {
                "status": "exec_timeout",
                "valid": True,
                "compile_ms": cr["compile_ms"],
                "exec_ms": er["execMs"],
                "wasm_bytes": cr["wasm_bytes"],
                "peak_mib": er["peakMib"],
                "detail": er["stderr"][:240],
            }
            continue
        if er["status"] in ("trap", "bun_crash"):
            out[rel] = {
                "status": "runtime_trap" if er["status"] == "trap" else "bun_crash",
                "valid": True,
                "compile_ms": cr["compile_ms"],
                "exec_ms": er["execMs"],
                "wasm_bytes": cr["wasm_bytes"],
                "peak_mib": er["peakMib"],
                "detail": er["trap"][:240],
            }
            continue
        got = format_wasm_got(er)
        want = it["want"]
        if got == want:
            out[rel] = {
                "status": "pass",
                "valid": True,
                "compile_ms": cr["compile_ms"],
                "exec_ms": er["execMs"],
                "wasm_bytes": cr["wasm_bytes"],
                "peak_mib": er["peakMib"],
                "detail": "",
            }
        else:
            out[rel] = {
                "status": "stdout_mismatch",
                "valid": True,
                "compile_ms": cr["compile_ms"],
                "exec_ms": er["execMs"],
                "wasm_bytes": cr["wasm_bytes"],
                "peak_mib": er["peakMib"],
                "want": want[:200],
                "got": got[:200],
                "detail": f"want={want[:120]!r} got={got[:120]!r}",
            }
    return out


def summarize_group(items: list[dict], o0_map: dict[str, dict], o2_map: dict[str, dict]) -> dict:
    o0_counts = collections.Counter()
    o2_counts = collections.Counter()
    ns_stats = collections.defaultdict(lambda: collections.Counter())
    rows = []
    divergences = []
    o0_pass_o2_fail = []
    o2_pass_o0_fail = []
    o0_compile_ms = []
    o2_compile_ms = []
    o0_exec_ms = []
    o2_exec_ms = []
    o0_valid = 0
    o2_valid = 0
    o0_compiled = 0
    o2_compiled = 0

    for it in items:
        rel = it["rel"]
        ns = it["ns"]
        r0 = o0_map[rel]
        r2 = o2_map[rel]
        o0_counts[r0["status"]] += 1
        o2_counts[r2["status"]] += 1
        ns_stats[ns]["total"] += 1
        if r0["status"] == "pass":
            ns_stats[ns]["o0_pass"] += 1
        else:
            ns_stats[ns]["o0_fail"] += 1
        if r2["status"] == "pass":
            ns_stats[ns]["o2_pass"] += 1
        else:
            ns_stats[ns]["o2_fail"] += 1
        if r0["wasm_bytes"] > 0:
            o0_compiled += 1
            o0_compile_ms.append(r0["compile_ms"])
        if r2["wasm_bytes"] > 0:
            o2_compiled += 1
            o2_compile_ms.append(r2["compile_ms"])
        if r0["valid"]:
            o0_valid += 1
            o0_exec_ms.append(r0["exec_ms"])
        if r2["valid"]:
            o2_valid += 1
            o2_exec_ms.append(r2["exec_ms"])

        div = r0["status"] != r2["status"]
        row = {
            "rel": rel,
            "ns": ns,
            "w27_o0": it["w27_o0_status"],
            "w27_o2": it["w27_o2_status"],
            "o0": r0,
            "o2": r2,
            "divergent": div,
        }
        rows.append(row)
        if div:
            divergences.append(row)
        if r0["status"] == "pass" and r2["status"] != "pass":
            o0_pass_o2_fail.append(row)
        if r2["status"] == "pass" and r0["status"] != "pass":
            o2_pass_o0_fail.append(row)

    return {
        "total": len(items),
        "o0_pass": o0_counts["pass"],
        "o2_pass": o2_counts["pass"],
        "o0_compiled": o0_compiled,
        "o2_compiled": o2_compiled,
        "o0_valid": o0_valid,
        "o2_valid": o2_valid,
        "o0_status_counts": dict(o0_counts),
        "o2_status_counts": dict(o2_counts),
        "divergences_count": len(divergences),
        "o0_pass_o2_fail_count": len(o0_pass_o2_fail),
        "o2_pass_o0_fail_count": len(o2_pass_o0_fail),
        "o0_compile_ms_median": round(statistics.median(o0_compile_ms), 2) if o0_compile_ms else 0.0,
        "o2_compile_ms_median": round(statistics.median(o2_compile_ms), 2) if o2_compile_ms else 0.0,
        "o0_exec_ms_median": round(statistics.median(o0_exec_ms), 2) if o0_exec_ms else 0.0,
        "o2_exec_ms_median": round(statistics.median(o2_exec_ms), 2) if o2_exec_ms else 0.0,
        "by_namespace": {k: dict(v) for k, v in sorted(ns_stats.items())},
        "failures_o0": [r for r in rows if r["o0"]["status"] != "pass"],
        "failures_o2": [r for r in rows if r["o2"]["status"] != "pass"],
        "o0_pass_o2_fail": o0_pass_o2_fail,
        "o2_pass_o0_fail": o2_pass_o0_fail,
        "rows": rows,
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Wave 31 Full Upstream tests/** Wasm Conformance Audit")
    ap.add_argument("--bend5-wasm", type=Path, default=DEFAULT_BEND5_WASM)
    ap.add_argument("--w27-json", type=Path, default=DEFAULT_W27_JSON)
    ap.add_argument("--tests-dir", type=Path, default=ROOT / "tests")
    ap.add_argument("--work-dir", type=Path, default=DEFAULT_WORK_DIR)
    ap.add_argument("--cpu", type=int, default=2)
    ap.add_argument("--compile-timeout", type=int, default=15)
    ap.add_argument("--batch-size", type=int, default=64)
    ap.add_argument("--batch-timeout", type=int, default=40)
    ap.add_argument("--single-timeout", type=int, default=8)
    ap.add_argument("--limit", type=int, default=0, help="Optional limit for quick smoke test")
    ap.add_argument(
        "--json-out",
        type=Path,
        default=ROOT / "research/agy/bend5_wasm/conf_w31/results.json",
    )
    args = ap.parse_args()

    t0 = time.perf_counter()
    args.work_dir.mkdir(parents=True, exist_ok=True)
    runner_js = args.work_dir / "batch_run_wasm.mjs"
    runner_js.write_text(BATCH_RUNNER_JS, encoding="utf-8")
    base_cache = args.work_dir / "base.cache"

    runnable, bonus_abi = load_corpus(args.w27_json, args.tests_dir)
    if args.limit > 0:
        runnable = runnable[: args.limit]
        bonus_abi = []
    all_items = runnable + bonus_abi
    print(
        f"[W31] Loaded {len(runnable)} runnable printable tests + {len(bonus_abi)} x86-fixed-ABI bonus tests "
        f"= {len(all_items)} total (CPU {args.cpu}).",
        flush=True,
    )

    o0_map = evaluate_opt(
        all_items,
        "-O0",
        args.bend5_wasm,
        args.work_dir,
        base_cache,
        runner_js,
        args.cpu,
        args.compile_timeout,
        args.batch_size,
        args.batch_timeout,
        args.single_timeout,
    )
    o2_map = evaluate_opt(
        all_items,
        "-O2",
        args.bend5_wasm,
        args.work_dir,
        base_cache,
        runner_js,
        args.cpu,
        args.compile_timeout,
        args.batch_size,
        args.batch_timeout,
        args.single_timeout,
    )

    runnable_sum = summarize_group(runnable, o0_map, o2_map)
    bonus_sum = summarize_group(bonus_abi, o0_map, o2_map)
    total_s = round(time.perf_counter() - t0, 2)

    result = {
        "meta": {
            "bend5_wasm": str(args.bend5_wasm),
            "cpu": args.cpu,
            "compile_timeout_s": args.compile_timeout,
            "batch_size": args.batch_size,
            "total_elapsed_s": total_s,
            "runnable_count": len(runnable),
            "bonus_x86_abi_count": len(bonus_abi),
        },
        "runnable_730": runnable_sum,
        "bonus_x86_abi_5": bonus_sum,
    }
    args.json_out.parent.mkdir(parents=True, exist_ok=True)
    args.json_out.write_text(json.dumps(result, indent=2), encoding="utf-8")

    print("\n================ WAVE 31 WASM CONFORMANCE SUMMARY ================", flush=True)
    print(
        f"Runnable ({runnable_sum['total']}): "
        f"-O0 PASS {runnable_sum['o0_pass']}/{runnable_sum['total']} "
        f"({100.0 * runnable_sum['o0_pass'] / max(1, runnable_sum['total']):.2f}%)  |  "
        f"-O2 PASS {runnable_sum['o2_pass']}/{runnable_sum['total']} "
        f"({100.0 * runnable_sum['o2_pass'] / max(1, runnable_sum['total']):.2f}%)",
        flush=True,
    )
    print(f"  -O0 status counts: {runnable_sum['o0_status_counts']}", flush=True)
    print(f"  -O2 status counts: {runnable_sum['o2_status_counts']}", flush=True)
    print(
        f"  -O0 valid: {runnable_sum['o0_valid']}/{runnable_sum['o0_compiled']}  |  "
        f"-O2 valid: {runnable_sum['o2_valid']}/{runnable_sum['o2_compiled']}",
        flush=True,
    )
    print(
        f"  Divergences: {runnable_sum['divergences_count']} "
        f"(O0_pass/O2_fail={runnable_sum['o0_pass_o2_fail_count']}, "
        f"O2_pass/O0_fail={runnable_sum['o2_pass_o0_fail_count']})",
        flush=True,
    )
    if bonus_abi:
        print(
            f"Bonus x86-fixed-ABI ({bonus_sum['total']}): "
            f"-O0 PASS {bonus_sum['o0_pass']}/{bonus_sum['total']}  |  "
            f"-O2 PASS {bonus_sum['o2_pass']}/{bonus_sum['total']}",
            flush=True,
        )
    print(f"Total elapsed: {total_s}s  ->  {args.json_out}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
