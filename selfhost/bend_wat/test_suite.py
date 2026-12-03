#!/usr/bin/env python3
"""Conformance (730 upstream tests/**) & 5-Bench Comparison Harness for selfhost/bend_wat.

Usage:
  # Full 730-test upstream conformance at -O0 and -O2:
  python3 selfhost/bend_wat/test_suite.py --compiler selfhost/bend_wat/build/bend_wat.wasm --opt both

  # Single opt level:
  python3 selfhost/bend_wat/test_suite.py --compiler selfhost/bend_wat/build/bend_wat.wasm --opt O2

  # 5-bench comparison (CPU-pinned via taskset -c 3):
  python3 selfhost/bend_wat/test_suite.py --bench --compiler selfhost/bend_wat/build/bend_wat.wasm
"""
from __future__ import annotations

import argparse
import collections
import json
import math
import os
import re
import shutil
import signal
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]

DEFAULT_COMPILER = HERE / "build/bend_wat.wasm"
DEFAULT_W27_JSON = ROOT / "research/agy/bend5k/conf_refresh_w27/results_w27.json"
DEFAULT_BENCH5_REF = ROOT / "research/agy/bend5_wasm/w33/bench_5.json"
DEFAULT_TESTS_DIR = ROOT / "tests"
DEFAULT_BEND5K_O2 = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
DEFAULT_RT_OBJ = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
DEFAULT_BEND5_WASM_RUNNER = ROOT / "selfhost/bend5_wasm/run_wasm.mjs"
DEFAULT_GCC = Path("/usr/bin/x86_64-linux-gnu-gcc-10")
DEFAULT_NODE = Path("/home/ai/.nvm/versions/node/v24.22.1/bin/node")
DEFAULT_BUN = Path("/home/ai/bend2_agy/selfhost/.assets/bin/bun")

FIVE_BENCHMARKS = [
    ("nbody", ROOT / "bench/runtime/nbody/main.bend", ROOT / "bench/runtime/nbody/main.c", "3516450380"),
    ("mandelbrot", ROOT / "bench/runtime/mandelbrot/main.bend", ROOT / "bench/runtime/mandelbrot/main.c", "3101455856"),
    ("queens", ROOT / "bench/runtime/queens/main.bend", ROOT / "bench/runtime/queens/main.c", "2063750025"),
    ("editdist", ROOT / "bench/runtime/editdist/main.bend", ROOT / "bench/runtime/editdist/main.c", "2229810577"),
    ("tree-bitonic", ROOT / "bench/runtime/tree-bitonic/main.bend", ROOT / "bench/runtime/tree-bitonic/main.c", "3787129428"),
]

# In-process Node/Bun runner for bend_wat.wasm: compiles each Bend file using
# the frozen SPEC.md compiler ABI, validates with WebAssembly.validate, and
# executes with a unified host ABI (bend_wat minimal + bend5_wasm full env).
BATCH_RUNNER_JS = r"""#!/usr/bin/env node
import { closeSync, fstatSync, openSync, readFileSync, readSync, writeFileSync, writeSync } from "node:fs";
import { performance } from "node:perf_hooks";

const compilerPath = process.argv[2];
const manifestPath = process.argv[3];
const optLvl = Number(process.argv[4] ?? 0);
const preludePath = process.argv[5] || "";

if (!compilerPath || !manifestPath) {
  console.error("usage: node batch_runner.mjs <bend_wat.wasm> <manifest.json> <optLvl> [prelude.bend]");
  process.exit(2);
}

const compBytes = readFileSync(compilerPath);
if (!WebAssembly.validate(compBytes)) {
  console.error(`Invalid compiler wasm: ${compilerPath}`);
  process.exit(3);
}
const compMod = await WebAssembly.compile(compBytes);
const compInst = await WebAssembly.instantiate(compMod, {});
const compEx = compInst.exports;
const preludeBytes = preludePath ? readFileSync(preludePath) : new Uint8Array(0);
const items = JSON.parse(readFileSync(manifestPath, "utf8"));

class ExitSignal {
  constructor(code) { this.code = code; }
}

const f32Buf = new ArrayBuffer(4);
const f32View = new Float32Array(f32Buf);
const u32View = new Uint32Array(f32Buf);
const u32ToF32 = (bits) => { u32View[0] = bits >>> 0; return f32View[0]; };
const f32ToU32 = (val) => { f32View[0] = val; return u32View[0]; };

function f32Round(s) {
  const d = Number(s);
  if (Number.isNaN(d)) return NaN;
  const a = Math.abs(d);
  const f = Math.fround(a);
  const g = 2 * a - Math.min(f, 2 ** 128);
  if (g === f || Math.fround(g) !== g || g === Infinity) return Math.sign(d) * f;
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
  return desc[idx] === 7 && desc[idx + 1] === 1 && desc[idx + 2] === 2
    && desc[idx + 4] === 4 && desc[idx + 5] === 0 && desc[idx + 7] === 5 && desc[idx + 8] === 2;
}

function isTupleDesc(desc, idx) {
  return desc[idx] === 7 && desc[idx + 1] === 1 && desc[idx + 2] === 1
    && desc[idx + 4] === 6 && desc[idx + 5] === 2;
}

const dec = new TextDecoder("utf-8");

async function compileAndRunOne(item) {
  const { id, src_path, out_wasm_path } = item;
  let rawSrc;
  try {
    rawSrc = readFileSync(src_path);
  } catch (e) {
    return {
      id, compiled: false, valid: false, status: "io_error",
      compileMs: 0, execMs: 0, wasmBytes: 0, peakMib: 0,
      exitCode: -1, stdout: "", stderr: String(e), trap: String(e),
    };
  }

  let srcBytes = rawSrc;
  if (preludeBytes.length > 0) {
    srcBytes = new Uint8Array(preludeBytes.length + 1 + rawSrc.length);
    srcBytes.set(preludeBytes, 0);
    srcBytes[preludeBytes.length] = 10;
    srcBytes.set(rawSrc, preludeBytes.length + 1);
  }

  let progBytes = null;
  let compileMs = 0;
  try {
    const tc0 = performance.now();
    if (typeof compEx.reset === "function") compEx.reset();
    const srcPtr = compEx.alloc_src(srcBytes.length);
    new Uint8Array(compEx.memory.buffer, srcPtr, srcBytes.length).set(srcBytes);
    const outLen = compEx.compile(srcPtr, srcBytes.length, optLvl);
    compileMs = Number((performance.now() - tc0).toFixed(3));
    if (outLen <= 0) {
      let msg = "compile failed";
      if (typeof compEx.err_ptr === "function" && typeof compEx.err_len === "function") {
        const elen = compEx.err_len();
        const eptr = compEx.err_ptr();
        if (elen > 0) msg = dec.decode(new Uint8Array(compEx.memory.buffer, eptr, elen));
      }
      return {
        id, compiled: false, valid: false, status: "compile_fail",
        compileMs, execMs: 0, wasmBytes: 0, peakMib: 0,
        exitCode: 1, stdout: "", stderr: msg, trap: msg,
      };
    }
    const outPtr = compEx.out_ptr();
    progBytes = new Uint8Array(compEx.memory.buffer, outPtr, outLen).slice();
    if (out_wasm_path) writeFileSync(out_wasm_path, progBytes);
  } catch (e) {
    return {
      id, compiled: false, valid: false, status: "compile_trap",
      compileMs, execMs: 0, wasmBytes: 0, peakMib: 0,
      exitCode: -1, stdout: "", stderr: String(e && e.message ? e.message : e),
      trap: String(e && e.message ? e.message : e),
    };
  }

  if (!WebAssembly.validate(progBytes)) {
    let detail = "WebAssembly.validate returned false";
    try { new WebAssembly.Module(progBytes); } catch (e) { detail = String(e && e.message ? e.message : e); }
    return {
      id, compiled: true, valid: false, status: "validate_fail",
      compileMs, execMs: 0, wasmBytes: progBytes.length, peakMib: 0,
      exitCode: -1, stdout: "", stderr: detail, trap: detail,
    };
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
          if (c === 4 || c !== 5) break;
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
          if (c === 4 || c !== 5) break;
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
          parts.push(showVal(u64[p], desc, names, desc[curIdx + 7], depth + 1));
          curVal = u64[p + 1];
          curIdx = desc[curIdx + 9];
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
        const nameIdx = desc[cur], ctorCid = desc[cur + 1], arity = desc[cur + 2];
        cur += 3;
        if (ctorCid === cid) {
          const cname = names[nameIdx] ?? `Ctor${cid}`;
          if (arity === 0) return `${cname}{}`;
          const parts = [];
          for (let f = 0; f < arity; f++) {
            const fval = tag === 1 ? (val & 0xffffffffn) : u64[ptr + desc[cur + f * 2]];
            parts.push(showVal(fval, desc, names, desc[cur + f * 2 + 1], depth + 1));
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
    io_write(ptr, len) {
      stdoutParts.push(dec.decode(new Uint8Array(memory.buffer, ptr, len)));
    },
    io_write_u32(v) {
      stdoutParts.push(String(v >>> 0) + "\n");
    },
    print_str(val) { stdoutParts.push(readBendString(val) + "\n"); },
    print_err(val) { stderrParts.push(readBendString(val) + "\n"); },
    print_result(val, descPtr, descLen, namesPtr, namesLen) {
      const desc = new Uint32Array(memory.buffer, descPtr, descLen);
      const names = readNames(namesPtr, namesLen);
      stdoutParts.push(showVal(val, desc, names, 0) + "\n");
    },
    fail(code) {
      if (code === 7) stderrParts.push("bend: a Nat past the largest immediate 2^48-1\n");
      else stderrParts.push(`bend_wat runtime fail: ${code}\n`);
      throw new ExitSignal(1);
    },
    exit(code) { throw new ExitSignal(code); },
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
      const all = [src_path];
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
        const fid = nextFileId++;
        openFiles.set(fid, fd);
        return allocDone(BigInt(fid));
      } catch (e) {
        return allocFail(e.errno ? Math.abs(e.errno) : 1, posixErrMsg(e));
      }
    },
    file_read(fVal, nVal) {
      const fd = openFiles.get(Number(fVal & 0xffffffffn));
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
        return allocTuple(fVal, allocDone(allocBendString(buf.subarray(0, off).toString("utf8"))));
      } catch (e) {
        return allocTuple(fVal, allocFail(e.errno ? Math.abs(e.errno) : 1, e.message || String(e)));
      }
    },
    file_size(fVal) {
      const fd = openFiles.get(Number(fVal & 0xffffffffn));
      if (fd === undefined) return allocTuple(fVal, allocFail(9, "bad file handle"));
      try {
        return allocTuple(fVal, allocDone(BigInt(fstatSync(fd).size >>> 0)));
      } catch (e) {
        return allocTuple(fVal, allocFail(e.errno ? Math.abs(e.errno) : 1, e.message || String(e)));
      }
    },
    file_write(fVal, sVal) {
      const fd = openFiles.get(Number(fVal & 0xffffffffn));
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
      const fd = openFiles.get(Number(fVal & 0xffffffffn));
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
      const fid = Number(fVal & 0xffffffffn);
      const fd = openFiles.get(fid);
      if (fd !== undefined) {
        openFiles.delete(fid);
        try { closeSync(fd); } catch {}
      }
      return 0x0100070000000000n;
    },
  };

  let exitCode = 0;
  let trap = "";
  let status = "ok";
  let execMs = 0;
  try {
    const progMod = await WebAssembly.compile(progBytes);
    const hasPrintResult = WebAssembly.Module.imports(progMod).some((im) => im.name === "print_result");
    const t0 = performance.now();
    const instance = await WebAssembly.instantiate(progMod, { env });
    memory = instance.exports.memory;
    rtAlloc = instance.exports.rt_alloc || null;
    const ret = instance.exports.main();
    execMs = Number((performance.now() - t0).toFixed(3));
    if (stdoutParts.length === 0 && !hasPrintResult && typeof ret === "number") {
      stdoutParts.push(String(ret >>> 0) + "\n");
    }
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

  const peakMib = memory ? Number((memory.buffer.byteLength / (1024 * 1024)).toFixed(2)) : 0;
  return {
    id,
    compiled: true,
    valid: true,
    status,
    compileMs,
    execMs,
    wasmBytes: progBytes.length,
    peakMib,
    exitCode,
    stdout: stdoutParts.join(""),
    stderr: stderrParts.join(""),
    trap,
  };
}

for (const item of items) {
  const res = await compileAndRunOne(item);
  process.stdout.write(JSON.stringify(res) + "\n");
}
"""


def tidy(text: str) -> str:
    return re.sub(r"[ \t]+$", "", text, flags=re.M).strip()


def resolve_js_runtime(choice: str) -> tuple[str, list[str]]:
    if choice == "bun":
        bun = str(DEFAULT_BUN) if DEFAULT_BUN.exists() else (shutil.which("bun") or "")
        if not bun:
            raise RuntimeError("bun runtime requested but not found")
        return "bun", [bun, "run"]
    node = str(DEFAULT_NODE) if DEFAULT_NODE.exists() else (shutil.which("node") or "")
    if node:
        return "node", [node]
    bun = str(DEFAULT_BUN) if DEFAULT_BUN.exists() else (shutil.which("bun") or "")
    if bun:
        return "bun", [bun, "run"]
    raise RuntimeError("Neither Node v24 nor Bun was found")


def load_corpus(w27_json: Path, tests_dir: Path) -> tuple[list[dict], list[dict]]:
    """Load the exact 730 runnable printable tests + 5 x86 fixed-ABI tests from Wave 27."""
    d = json.loads(w27_json.read_text(encoding="utf-8"))
    lc = d["lane_c_closed_main_exec"]
    interp_rels = {r["rel"] if isinstance(r, dict) else r for r in lc["unsupported_interp_only"]}
    abi_rels = {r["rel"] if isinstance(r, dict) else r for r in lc["unsupported_fixed_abi"]}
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


def run_js_batch(
    runtime_cmd: list[str],
    runner_js: Path,
    compiler_wasm: Path,
    batch: list[dict],
    opt_lvl: int,
    prelude_path: str,
    work_dir: Path,
    cpu: int,
    batch_timeout: int,
    single_timeout: int,
) -> dict[str, dict]:
    """Run a batch of Bend files through bend_wat.wasm in one Node/Bun process.
    On timeout or crash, automatically isolates the offending test."""
    results: dict[str, dict] = {}
    if not batch:
        return results
    manifest = work_dir / f"batch_manifest_O{opt_lvl}.json"
    manifest.write_text(json.dumps(batch), encoding="utf-8")
    timeout = single_timeout if len(batch) == 1 else batch_timeout
    cmd = [
        "timeout", "-k", "1", str(timeout),
        "taskset", "-c", str(cpu),
        *runtime_cmd,
        str(runner_js),
        str(compiler_wasm),
        str(manifest),
        str(opt_lvl),
        prelude_path,
    ]
    env = dict(os.environ, BUN_JSC_maxPerThreadStackUsage="16777216")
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
        if rc in (124, 137):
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
                "compiled": False,
                "valid": False,
                "status": "exec_timeout",
                "compileMs": 0.0,
                "execMs": single_timeout * 1000.0,
                "wasmBytes": 0,
                "peakMib": 0.0,
                "exitCode": -999,
                "stdout": "",
                "stderr": f"timeout>{single_timeout}s",
                "trap": f"timeout>{single_timeout}s",
            }
        else:
            results[it["id"]] = {
                "id": it["id"],
                "compiled": False,
                "valid": False,
                "status": "runner_crash",
                "compileMs": 0.0,
                "execMs": 0.0,
                "wasmBytes": 0,
                "peakMib": 0.0,
                "exitCode": rc,
                "stdout": (stdout_txt or "")[:200],
                "stderr": (stderr_txt or "").strip()[:240],
                "trap": f"runner exit {rc}: {(stderr_txt or '').strip()[:160]}",
            }
        return results

    first = missing[0]
    rest = missing[1:]
    print(f"    [isolate] {first['id']} ({len(missing)} remaining, timed_out={timed_out})", flush=True)
    results.update(
        run_js_batch(runtime_cmd, runner_js, compiler_wasm, [first], opt_lvl, prelude_path, work_dir, cpu, batch_timeout, single_timeout)
    )
    if rest:
        results.update(
            run_js_batch(runtime_cmd, runner_js, compiler_wasm, rest, opt_lvl, prelude_path, work_dir, cpu, batch_timeout, single_timeout)
        )
    return results


def format_wasm_got(run_res: dict) -> str:
    merged = run_res.get("stdout", "")
    stderr = run_res.get("stderr", "")
    if stderr:
        if merged and not merged.endswith("\n"):
            merged += "\n"
        merged += stderr
    got = tidy(merged)
    if run_res.get("status") == "exec_timeout":
        return "timeout" if not got else f"{got}\ntimeout"
    rc = run_res.get("exitCode", 0)
    if rc != 0:
        tail = f"exit {rc}"
        return tail if not got else f"{got}\n{tail}"
    return got


_BASE_RESERVED_NS = {
    "Base", "Word", "String", "Array", "Nat", "List", "Map", "U32", "F32",
    "Bool", "Char", "Unit", "IO", "Result", "Maybe", "Pair", "Either",
    "Sigma", "Equal", "Empty", "Type", "Data", "Set", "Int",
}

_IMPORT_FILE_RE = re.compile(
    r"^\s*import\s+(\S+\.bend)(?:\s+as\s+([A-Za-z_][A-Za-z0-9_]*))?\s*(?:#.*)?$"
)

_TOKEN_RE = re.compile(
    r'"(?:\\.|[^"\\])*"'          # string literal
    r"|'(?:\\.|[^'\\])*'"         # char literal
    r"|#[^\n]*"                   # line comment
    r"|[A-Za-z_][A-Za-z0-9_.]*"   # identifier (possibly qualified)
    r"|\s+"                       # whitespace
    r"|."                         # single punct/other
)


def _tokenize_bend_line(line: str) -> list[str]:
    return _TOKEN_RE.findall(line)


def _scan_module_exports(src: str) -> tuple[set[str], set[str], set[str]]:
    """Return (defs_and_laws, types, ctors) declared at top level."""
    defs: set[str] = set()
    types: set[str] = set()
    ctors: set[str] = set()
    in_type = False
    for line in src.splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        indent = len(line) - len(line.lstrip(" "))
        if indent == 0:
            in_type = False
            m = re.match(r"^type\s+([A-Za-z_][A-Za-z0-9_.]*)", s)
            if m:
                types.add(m.group(1))
                in_type = True
                continue
            m = re.match(r"^(?:def|law)\s+([A-Za-z_][A-Za-z0-9_.]*)", s)
            if m:
                defs.add(m.group(1))
                continue
        elif in_type:
            m = re.match(r"^([A-Za-z_][A-Za-z0-9_.]*)\s*\{", s)
            if m:
                ctors.add(m.group(1))
    return defs, types, ctors


def _rewrite_line_tokens(
    line: str,
    aliases: dict[str, tuple[str, set[str]]],
    ns: str | None,
    own_defs: set[str],
    own_types: set[str],
    own_ctors: set[str],
    locals_set: set[str],
    is_decl_head: bool = False,
) -> str:
    """Rewrite alias references and (if ns is not None) module-local top-level refs."""
    toks = _tokenize_bend_line(line)
    n = len(toks)

    def next_non_ws(idx: int) -> str:
        j = idx + 1
        while j < n and toks[j].isspace():
            j += 1
        return toks[j] if j < n else ""

    def prev_non_ws(idx: int) -> str:
        j = idx - 1
        while j >= 0 and toks[j].isspace():
            j -= 1
        return toks[j] if j >= 0 else ""

    out: list[str] = []
    for i, tok in enumerate(toks):
        if not tok or tok[0] in ('"', "'", "#") or tok.isspace():
            out.append(tok)
            continue
        if not (tok[0].isalpha() or tok[0] == "_"):
            out.append(tok)
            continue
        # 1. Alias-qualified reference: Alias.Rest
        if "." in tok:
            head, rest = tok.split(".", 1)
            if head in aliases:
                target_ns, target_exports = aliases[head]
                if rest in target_exports or head not in _BASE_RESERVED_NS:
                    out.append(f"{target_ns}.{rest}")
                    continue
            # Also check if tok itself is a dotted own def/type/ctor
            if ns is not None and not is_decl_head and tok not in locals_set:
                nxt = next_non_ws(i)
                if tok in own_ctors and (nxt == "{" or nxt == ":" or prev_non_ws(i) == "case"):
                    out.append(f"{ns}.{tok}")
                    continue
                if tok in own_defs and nxt != "{" and not (nxt == ":" and prev_non_ws(i) in ("{", ";", "\\")):
                    out.append(f"{ns}.{tok}")
                    continue
                if tok in own_types:
                    out.append(f"{ns}.{tok}")
                    continue
            out.append(tok)
            continue
        # 2. Bare identifier inside an imported module
        if ns is not None and not is_decl_head and tok not in locals_set:
            nxt = next_non_ws(i)
            prv = prev_non_ws(i)
            # Constructor position: Name{ or case Name or \{Name: / ; Name:
            if tok in own_ctors and (nxt == "{" or prv == "case" or (nxt == ":" and prv in ("{", ";"))):
                out.append(f"{ns}.{tok}")
                continue
            # Do not rename a def if it is being used as a constructor (e.g. Done{b} or Done: b => ...)
            if tok in own_defs and nxt != "{" and not (nxt == ":" and prv in ("{", ";")) and prv != "case":
                # Also don't rename lambda binder `tok =>`
                if not (nxt == "=" and i + 2 < n and toks[i + 1] == "=" and toks[i + 2] == ">"):
                    # Check if followed by `=>` (tokens are `=`, `>`)
                    j = i + 1
                    while j < n and toks[j].isspace():
                        j += 1
                    is_lam_binder = (j + 1 < n and toks[j] == "=" and toks[j + 1] == ">")
                    if not is_lam_binder:
                        out.append(f"{ns}.{tok}")
                        continue
            if tok in own_types and nxt != "{":
                out.append(f"{ns}.{tok}")
                continue
        out.append(tok)
    return "".join(out)


def _extract_param_names(sig: str) -> set[str]:
    names: set[str] = set()
    m = re.search(r"\(([^)]*)\)", sig)
    if not m:
        return names
    for part in m.group(1).split(","):
        p = part.strip()
        if not p:
            continue
        if ":" in p:
            p = p.split(":", 1)[0].strip()
        p = p.lstrip("+-~@&")
        if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", p):
            names.add(p)
    return names


def _rewrite_module_source(
    src: str,
    aliases: dict[str, tuple[str, set[str]]],
    ns: str | None,
    own_defs: set[str],
    own_types: set[str],
    own_ctors: set[str],
) -> str:
    lines = src.splitlines()
    out_lines: list[str] = []
    in_type = False
    block_locals: set[str] = set()
    # Track indented scopes as list of (indent, set_of_names)
    scope_stack: list[tuple[int, set[str]]] = []

    def current_locals() -> set[str]:
        res = set(block_locals)
        for _, s in scope_stack:
            res |= s
        return res

    for line in lines:
        s = line.strip()
        if _IMPORT_FILE_RE.match(line):
            continue
        if ns is not None and re.match(r"^\s*import\s+Base\b", line):
            continue
        if not s or s.startswith("#"):
            out_lines.append(line)
            continue

        indent = len(line) - len(line.lstrip(" "))
        # Pop scopes deeper than current indent
        while scope_stack and scope_stack[-1][0] > indent:
            scope_stack.pop()

        if indent == 0:
            in_type = False
            block_locals = set()
            scope_stack = []
            if ns is not None:
                m = re.match(r"^(type\s+)([A-Za-z_][A-Za-z0-9_.]*)(.*)$", line)
                if m:
                    in_type = True
                    rest = _rewrite_line_tokens(m.group(3), aliases, ns, own_defs, own_types, own_ctors, set())
                    out_lines.append(f"{m.group(1)}{ns}.{m.group(2)}{rest}")
                    continue
                m = re.match(r"^(law\s+)([A-Za-z_][A-Za-z0-9_.]*)(.*)$", line)
                if m:
                    out_lines.append(f"{m.group(1)}{ns}.{m.group(2)}{m.group(3)}")
                    continue
                m = re.match(r"^(def\s+)([A-Za-z_][A-Za-z0-9_.]*)(.*)$", line)
                if m:
                    block_locals = _extract_param_names(m.group(3))
                    rest = _rewrite_line_tokens(m.group(3), aliases, ns, own_defs, own_types, own_ctors, block_locals)
                    out_lines.append(f"{m.group(1)}{ns}.{m.group(2)}{rest}")
                    continue
            out_lines.append(_rewrite_line_tokens(line, aliases, ns, own_defs, own_types, own_ctors, set()))
            continue

        if in_type and ns is not None:
            m = re.match(r"^(\s*)([A-Za-z_][A-Za-z0-9_.]*)(\s*\{.*)$", line)
            if m:
                rest = _rewrite_line_tokens(m.group(3), aliases, ns, own_defs, own_types, own_ctors, set())
                out_lines.append(f"{m.group(1)}{ns}.{m.group(2)}{rest}")
                continue
            out_lines.append(_rewrite_line_tokens(line, aliases, ns, own_defs, own_types, own_ctors, set()))
            continue

        # Inside def/law body:
        # Check for law `for` / `exs` binder
        m_for = re.match(r"^(\s*(?:for|exs)\s+[+-~@]*([A-Za-z_][A-Za-z0-9_]*)\s*:)(.*)$", line)
        if m_for:
            bname = m_for.group(2)
            rhs = _rewrite_line_tokens(m_for.group(3), aliases, ns, own_defs, own_types, own_ctors, current_locals())
            block_locals.add(bname)
            out_lines.append(m_for.group(1) + rhs)
            continue

        # Check for `case Ctor{a, +b}: rhs`
        m_case = re.match(r"^(\s*case\s+)([A-Za-z_][A-Za-z0-9_.]*)\s*\{([^}]*)\}\s*:(.*)$", line)
        if m_case:
            cname = m_case.group(2)
            if "." in cname:
                ch, cr = cname.split(".", 1)
                if ch in aliases:
                    cname = f"{aliases[ch][0]}.{cr}"
            elif ns is not None and cname in own_ctors:
                cname = f"{ns}.{cname}"
            pat_names: set[str] = set()
            for p in m_case.group(3).split(","):
                pn = p.strip().lstrip("+-~")
                if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", pn):
                    pat_names.add(pn)
            scope_stack.append((indent + 1, pat_names))
            rhs = _rewrite_line_tokens(m_case.group(4), aliases, ns, own_defs, own_types, own_ctors, current_locals() | pat_names)
            out_lines.append(f"{m_case.group(1)}{cname}{{{m_case.group(3)}}}:{rhs}")
            continue

        # Check for `let` binding: `[+]name = rhs` (not `==`, not `=>`)
        m_let = re.match(r"^(\s*[+-~]*([A-Za-z_][A-Za-z0-9_]*)\s*=)(?![=>])(.*)$", line)
        if m_let:
            bname = m_let.group(2)
            # Rewrite RHS BEFORE adding bname to locals!
            rhs = _rewrite_line_tokens(m_let.group(3), aliases, ns, own_defs, own_types, own_ctors, current_locals())
            scope_stack.append((indent, {bname}))
            out_lines.append(m_let.group(1) + rhs)
            continue

        # Check for inline lambda binders `(x => ...)` on this line
        lam_binders = set(re.findall(r"(?<![A-Za-z0-9_.])([A-Za-z_][A-Za-z0-9_]*)\s*=>", line))
        out_lines.append(
            _rewrite_line_tokens(line, aliases, ns, own_defs, own_types, own_ctors, current_locals() | lam_binders)
        )

    return "\n".join(out_lines) + "\n"


def bundle_bend_imports(entry_path: Path, work_dir: Path) -> Path:
    """If entry_path has cross-file `import <file>.bend [as <alias>]`, bundle into a single .bend file."""
    entry_src = entry_path.read_text(encoding="utf-8")
    has_file_import = any(_IMPORT_FILE_RE.match(l) for l in entry_src.splitlines())
    if not has_file_import:
        return entry_path

    used_ns: set[str] = set()
    loaded: dict[Path, tuple[str, set[str], str]] = {}  # resolved_path -> (ns, exports, rewritten_src)
    load_order: list[Path] = []

    def alloc_ns(p: Path) -> str:
        stem = p.stem
        if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", stem) and stem not in _BASE_RESERVED_NS and stem not in used_ns:
            used_ns.add(stem)
            return stem
        clean = re.sub(r"[^A-Za-z0-9_]", "_", stem)
        cand = f"_m{len(used_ns)}_{clean}"
        used_ns.add(cand)
        return cand

    def load_file(path: Path, is_entry: bool) -> tuple[str | None, set[str], str]:
        rp = path.resolve()
        if not is_entry and rp in loaded:
            ns, exps, _ = loaded[rp]
            return ns, exps, ""
        src = rp.read_text(encoding="utf-8")
        aliases: dict[str, tuple[str, set[str]]] = {}
        for line in src.splitlines():
            m = _IMPORT_FILE_RE.match(line)
            if not m:
                continue
            rel_imp = m.group(1)
            alias = m.group(2) or re.sub(r"[^A-Za-z0-9_]", "_", Path(rel_imp).stem)
            imp_path = (rp.parent / rel_imp).resolve()
            if not imp_path.exists():
                continue
            dep_ns, dep_exps, _ = load_file(imp_path, is_entry=False)
            assert dep_ns is not None
            aliases[alias] = (dep_ns, dep_exps)

        defs, types, ctors = _scan_module_exports(src)
        exports = defs | types | ctors
        if is_entry:
            rewritten = _rewrite_module_source(src, aliases, None, set(), set(), set())
            return None, exports, rewritten
        ns = alloc_ns(rp)
        rewritten = _rewrite_module_source(src, aliases, ns, defs, types, ctors)
        loaded[rp] = (ns, exports, rewritten)
        load_order.append(rp)
        return ns, exports, rewritten

    _, _, entry_rewritten = load_file(entry_path, is_entry=True)

    # Assemble: `import Base` first, then all imported modules in dependency order, then entry body
    entry_lines = entry_rewritten.splitlines()
    has_base = False
    entry_body_lines: list[str] = []
    for l in entry_lines:
        if re.match(r"^\s*import\s+Base\b", l):
            has_base = True
        else:
            entry_body_lines.append(l)

    parts: list[str] = []
    if has_base:
        parts.append("import Base\n")
    for rp in load_order:
        ns, _, mod_src = loaded[rp]
        parts.append(f"\n# --- bundled module {ns} ({rp.name}) ---\n")
        parts.append(mod_src)
    parts.append("\n# --- entry module ---\n")
    parts.append("\n".join(entry_body_lines) + "\n")

    out_dir = work_dir / "bundled"
    out_dir.mkdir(parents=True, exist_ok=True)
    safe_name = re.sub(r"[^A-Za-z0-9_.-]", "_", str(entry_path.relative_to(ROOT)))
    out_path = out_dir / safe_name
    out_path.write_text("".join(parts), encoding="utf-8")
    return out_path


def evaluate_conformance_opt(
    items: list[dict],
    opt_lvl: int,
    compiler_wasm: Path,
    runtime_cmd: list[str],
    runner_js: Path,
    prelude_path: str,
    work_dir: Path,
    cpu: int,
    batch_size: int,
    batch_timeout: int,
    single_timeout: int,
) -> dict[str, dict]:
    queue = [{"id": it["rel"], "src_path": str(bundle_bend_imports(it["path"], work_dir))} for it in items]
    raw_results: dict[str, dict] = {}
    t0 = time.perf_counter()
    for start in range(0, len(queue), batch_size):
        chunk = queue[start : start + batch_size]
        raw_results.update(
            run_js_batch(
                runtime_cmd, runner_js, compiler_wasm, chunk, opt_lvl, prelude_path,
                work_dir, cpu, batch_timeout, single_timeout,
            )
        )
        done_n = min(start + batch_size, len(queue))
        if done_n % (batch_size * 2) == 0 or done_n == len(queue):
            print(f"[bend_wat -O{opt_lvl}] Processed {done_n}/{len(queue)} in {time.perf_counter() - t0:.1f}s", flush=True)

    out: dict[str, dict] = {}
    for it in items:
        rel = it["rel"]
        want = it["want"]
        er = raw_results.get(rel)
        if er is None:
            out[rel] = {
                "status": "runner_missing",
                "valid": False,
                "compile_ms": 0.0,
                "exec_ms": 0.0,
                "wasm_bytes": 0,
                "peak_mib": 0.0,
                "detail": "missing from runner output",
            }
            continue
        st = er["status"]
        if not er["compiled"]:
            if st == "compile_fail":
                got_c = f"{er['stderr'].strip()}\nexit {er['exitCode']}" if er["stderr"].strip() else f"exit {er['exitCode']}"
                if tidy(got_c) == want:
                    out[rel] = {
                        "status": "pass",
                        "valid": True,
                        "compile_ms": er["compileMs"],
                        "exec_ms": 0.0,
                        "wasm_bytes": 0,
                        "peak_mib": 0.0,
                        "detail": "expected_compile_reject",
                    }
                    continue
            out[rel] = {
                "status": st,
                "valid": False,
                "compile_ms": er["compileMs"],
                "exec_ms": 0.0,
                "wasm_bytes": 0,
                "peak_mib": 0.0,
                "detail": (er.get("stderr") or er.get("trap") or "")[:240],
            }
            continue
        if not er["valid"]:
            out[rel] = {
                "status": "validate_fail",
                "valid": False,
                "compile_ms": er["compileMs"],
                "exec_ms": 0.0,
                "wasm_bytes": er["wasmBytes"],
                "peak_mib": 0.0,
                "detail": er.get("trap", "")[:240],
            }
            continue
        if st in ("exec_timeout", "trap", "runner_crash"):
            mapped = "runtime_trap" if st == "trap" else st
            out[rel] = {
                "status": mapped,
                "valid": True,
                "compile_ms": er["compileMs"],
                "exec_ms": er["execMs"],
                "wasm_bytes": er["wasmBytes"],
                "peak_mib": er["peakMib"],
                "detail": (er.get("trap") or er.get("stderr") or "")[:240],
            }
            continue
        got = format_wasm_got(er)
        if got == want:
            out[rel] = {
                "status": "pass",
                "valid": True,
                "compile_ms": er["compileMs"],
                "exec_ms": er["execMs"],
                "wasm_bytes": er["wasmBytes"],
                "peak_mib": er["peakMib"],
                "detail": "",
            }
        else:
            out[rel] = {
                "status": "stdout_mismatch",
                "valid": True,
                "compile_ms": er["compileMs"],
                "exec_ms": er["execMs"],
                "wasm_bytes": er["wasmBytes"],
                "peak_mib": er["peakMib"],
                "want": want[:200],
                "got": got[:200],
                "detail": f"want={want[:120]!r} got={got[:120]!r}",
            }
    return out


def summarize_opt(items: list[dict], res_map: dict[str, dict]) -> dict:
    counts = collections.Counter()
    ns_stats = collections.defaultdict(lambda: collections.Counter())
    compile_ms: list[float] = []
    exec_ms: list[float] = []
    wasm_sizes: list[int] = []
    compiled = 0
    valid = 0
    failures = []
    rows = []

    for it in items:
        rel = it["rel"]
        ns = it["ns"]
        r = res_map[rel]
        counts[r["status"]] += 1
        ns_stats[ns]["total"] += 1
        if r["status"] == "pass":
            ns_stats[ns]["pass"] += 1
        else:
            ns_stats[ns]["fail"] += 1
            failures.append({"rel": rel, "ns": ns, **r})
        if r["wasm_bytes"] > 0:
            compiled += 1
            wasm_sizes.append(r["wasm_bytes"])
        if r["compile_ms"] > 0:
            compile_ms.append(r["compile_ms"])
        if r["valid"]:
            valid += 1
            exec_ms.append(r["exec_ms"])
        rows.append({"rel": rel, "ns": ns, **r})

    compile_ms_sorted = sorted(compile_ms)
    p95_idx = min(len(compile_ms_sorted) - 1, int(len(compile_ms_sorted) * 0.95)) if compile_ms_sorted else 0
    return {
        "total": len(items),
        "pass": counts["pass"],
        "pass_pct": round(100.0 * counts["pass"] / max(1, len(items)), 2),
        "compiled": compiled,
        "valid": valid,
        "status_counts": dict(counts),
        "compile_ms_median": round(statistics.median(compile_ms), 3) if compile_ms else 0.0,
        "compile_ms_p95": round(compile_ms_sorted[p95_idx], 3) if compile_ms_sorted else 0.0,
        "exec_ms_median": round(statistics.median(exec_ms), 3) if exec_ms else 0.0,
        "wasm_bytes_median": int(statistics.median(wasm_sizes)) if wasm_sizes else 0,
        "by_namespace": {k: dict(v) for k, v in sorted(ns_stats.items())},
        "failures": failures,
        "rows": rows,
    }


def run_conformance(args: argparse.Namespace) -> int:
    if not args.compiler.exists():
        print(f"ERROR: compiler wasm not found: {args.compiler}", file=sys.stderr)
        print("Build it first with: python3 selfhost/bend_wat/build.py", file=sys.stderr)
        return 2

    opt_norm = args.opt.lstrip("-").lower()
    opt_levels = [0, 2] if opt_norm == "both" else ([0] if opt_norm == "o0" else [2])
    rt_name, rt_cmd = resolve_js_runtime(args.runtime)
    runnable, bonus_abi = load_corpus(args.w27_json, args.tests_dir)
    if args.filter:
        runnable = [x for x in runnable if args.filter in x["rel"]]
        bonus_abi = [x for x in bonus_abi if args.filter in x["rel"]]
    if args.limit > 0:
        runnable = runnable[: args.limit]
        bonus_abi = []
    all_items = runnable + bonus_abi

    comp_size = args.compiler.stat().st_size
    print(
        f"[bend_wat conformance] compiler={args.compiler} ({comp_size:,} B / {comp_size/1024:.1f} KiB) "
        f"runtime={rt_name} cpu={args.cpu} opts={[f'O{o}' for o in opt_levels]} "
        f"tests={len(runnable)} runnable + {len(bonus_abi)} bonus",
        flush=True,
    )

    work_dir = Path(tempfile.mkdtemp(prefix="bend_wat_conf_"))
    t0 = time.perf_counter()
    try:
        runner_js = work_dir / "batch_runner.mjs"
        runner_js.write_text(BATCH_RUNNER_JS, encoding="utf-8")
        prelude_str = str(args.prelude) if args.prelude else ""

        maps_by_opt: dict[str, dict[str, dict]] = {}
        runnable_sums: dict[str, dict] = {}
        bonus_sums: dict[str, dict] = {}
        for opt_lvl in opt_levels:
            key = f"O{opt_lvl}"
            res_map = evaluate_conformance_opt(
                all_items, opt_lvl, args.compiler, rt_cmd, runner_js, prelude_str,
                work_dir, args.cpu, args.batch_size, args.batch_timeout, args.single_timeout,
            )
            maps_by_opt[key] = res_map
            runnable_sums[key] = summarize_opt(runnable, res_map)
            bonus_sums[key] = summarize_opt(bonus_abi, res_map)

        divergences = []
        if "O0" in maps_by_opt and "O2" in maps_by_opt:
            for it in runnable:
                r0 = maps_by_opt["O0"][it["rel"]]
                r2 = maps_by_opt["O2"][it["rel"]]
                if r0["status"] != r2["status"]:
                    divergences.append({"rel": it["rel"], "ns": it["ns"], "O0": r0["status"], "O2": r2["status"]})

        total_s = round(time.perf_counter() - t0, 2)
        payload = {
            "meta": {
                "compiler": str(args.compiler),
                "compiler_bytes": comp_size,
                "runtime": rt_name,
                "cpu": args.cpu,
                "opt_levels": [f"O{o}" for o in opt_levels],
                "runnable_count": len(runnable),
                "bonus_count": len(bonus_abi),
                "total_elapsed_s": total_s,
            },
            "runnable_730": runnable_sums,
            "bonus_x86_abi_5": bonus_sums,
            "divergences": divergences,
        }
        out_path = args.json_out or (HERE / "build/conformance_results.json")
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(json.dumps(payload, indent=2), encoding="utf-8")

        print("\n================ BEND_WAT CONFORMANCE SUMMARY ================", flush=True)
        for key in runnable_sums:
            s = runnable_sums[key]
            print(
                f"  -{key} Runnable: {s['pass']}/{s['total']} ({s['pass_pct']:.2f}%)  "
                f"valid={s['valid']}/{s['compiled']}  "
                f"compile_med={s['compile_ms_median']:.2f}ms (p95={s['compile_ms_p95']:.2f}ms)  "
                f"exec_med={s['exec_ms_median']:.2f}ms  wasm_med={s['wasm_bytes_median']}B",
                flush=True,
            )
            print(f"      status_counts: {s['status_counts']}", flush=True)
        if "O0" in runnable_sums and "O2" in runnable_sums:
            print(f"  O0 vs O2 divergences: {len(divergences)}", flush=True)
        print(f"Elapsed: {total_s}s  ->  {out_path}", flush=True)

        all_pass = all(s["pass"] == s["total"] for s in runnable_sums.values())
        return 0 if all_pass else 1
    finally:
        shutil.rmtree(work_dir, ignore_errors=True)


def _geomean(vals: list[float]) -> float | None:
    pos = [v for v in vals if v is not None and v > 0]
    if not pos:
        return None
    return round(math.exp(sum(math.log(v) for v in pos) / len(pos)), 4)


def _ratio(num: float | None, den: float | None) -> float | None:
    if num is None or den is None or den <= 0:
        return None
    return round(num / den, 4)


def _run_c_bench(gcc: Path, c_src: Path, flags: list[str], cpu: int, work_dir: Path, tag: str, timeout: int, runs: int) -> dict:
    exe = work_dir / f"c_{tag}"
    t0 = time.perf_counter()
    rc = subprocess.run([str(gcc), *flags, str(c_src), "-lm", "-o", str(exe)], capture_output=True, text=True, timeout=60)
    if rc.returncode != 0:
        rc = subprocess.run([str(gcc), *flags, "-D__attribute__(x)=", str(c_src), "-lm", "-o", str(exe)], capture_output=True, text=True, timeout=60)
    comp_ms = round((time.perf_counter() - t0) * 1000.0, 2)
    if rc.returncode != 0 or not exe.exists():
        return {"ok": False, "compile_ms": comp_ms, "run_ms": None, "checksum": "", "err": rc.stderr.strip()[:160]}
    run_times = []
    checksum = ""
    for _ in range(runs):
        tr0 = time.perf_counter()
        rr = subprocess.run(["taskset", "-c", str(cpu), str(exe)], capture_output=True, text=True, timeout=timeout)
        run_times.append((time.perf_counter() - tr0) * 1000.0)
        if rr.returncode != 0:
            return {"ok": False, "compile_ms": comp_ms, "run_ms": None, "checksum": "", "err": f"rc={rr.returncode}"}
        checksum = tidy(rr.stdout)
    try:
        exe.unlink()
    except OSError:
        pass
    return {"ok": True, "compile_ms": comp_ms, "run_ms": round(statistics.median(run_times), 2), "checksum": checksum}


def _run_native_bend5k(bend5k: Path, rt_obj: Path, gcc: Path, bend_src: Path, cpu: int, work_dir: Path, name: str, timeout: int, runs: int) -> dict:
    if not bend5k.exists() or not rt_obj.exists():
        return {"ok": False, "compile_ms": None, "run_ms": None, "checksum": "", "err": "bend5k_o2 or runtime-agy.o not found"}
    obj = work_dir / f"nat_{name}.o"
    exe = work_dir / f"nat_{name}"
    t0 = time.perf_counter()
    r1 = subprocess.run(["taskset", "-c", str(cpu), str(bend5k), "-O2", str(bend_src), str(obj)], capture_output=True, text=True, timeout=120)
    if r1.returncode != 0 or not obj.exists():
        return {"ok": False, "compile_ms": None, "run_ms": None, "checksum": "", "err": r1.stderr.strip()[:160]}
    r2 = subprocess.run([str(gcc), "-no-pie", str(obj), str(rt_obj), "-pthread", "-lm", "-o", str(exe)], capture_output=True, text=True, timeout=60)
    comp_ms = round((time.perf_counter() - t0) * 1000.0, 2)
    if r2.returncode != 0 or not exe.exists():
        return {"ok": False, "compile_ms": comp_ms, "run_ms": None, "checksum": "", "err": r2.stderr.strip()[:160]}
    run_times = []
    checksum = ""
    for _ in range(runs):
        tr0 = time.perf_counter()
        rr = subprocess.run(["taskset", "-c", str(cpu), str(exe)], capture_output=True, text=True, timeout=timeout)
        run_times.append((time.perf_counter() - tr0) * 1000.0)
        if rr.returncode != 0:
            return {"ok": False, "compile_ms": comp_ms, "run_ms": None, "checksum": "", "err": f"rc={rr.returncode}"}
        checksum = tidy(rr.stdout)
    for p in (obj, exe):
        try:
            p.unlink()
        except OSError:
            pass
    return {"ok": True, "compile_ms": comp_ms, "run_ms": round(statistics.median(run_times), 2), "checksum": checksum}


def _run_bend5_wasm_live(bend5_wasm: Path, bend_src: Path, cpu: int, work_dir: Path, name: str, timeout: int, runs: int) -> dict:
    out_wasm = work_dir / f"b5w_{name}.wasm"
    t0 = time.perf_counter()
    rc = subprocess.run(["taskset", "-c", str(cpu), str(bend5_wasm), "-O2", str(bend_src), "-o", str(out_wasm)], capture_output=True, text=True, timeout=120)
    comp_ms = round((time.perf_counter() - t0) * 1000.0, 2)
    if rc.returncode != 0 or not out_wasm.exists():
        return {"ok": False, "compile_ms": comp_ms, "run_ms": None, "wasm_bytes": 0, "checksum": "", "err": rc.stderr.strip()[:160]}
    wasm_sz = out_wasm.stat().st_size
    bun = str(DEFAULT_BUN) if DEFAULT_BUN.exists() else (shutil.which("bun") or "")
    run_times = []
    checksum = ""
    env = dict(os.environ, BUN_JSC_maxPerThreadStackUsage="16777216")
    for _ in range(runs):
        tr0 = time.perf_counter()
        rr = subprocess.run(
            ["taskset", "-c", str(cpu), bun, "run", str(DEFAULT_BEND5_WASM_RUNNER), str(out_wasm)],
            capture_output=True, text=True, timeout=timeout, env=env,
        )
        run_times.append((time.perf_counter() - tr0) * 1000.0)
        if rr.returncode != 0:
            return {"ok": False, "compile_ms": comp_ms, "run_ms": None, "wasm_bytes": wasm_sz, "checksum": "", "err": rr.stderr.strip()[:160]}
        checksum = tidy(rr.stdout)
    try:
        out_wasm.unlink()
    except OSError:
        pass
    return {"ok": True, "compile_ms": comp_ms, "run_ms": round(statistics.median(run_times), 2), "wasm_bytes": wasm_sz, "checksum": checksum}


def _run_bend_wat_bench(
    runtime_cmd: list[str],
    runner_js: Path,
    compiler_wasm: Path,
    bend_src: Path,
    opt_lvl: int,
    prelude_str: str,
    cpu: int,
    work_dir: Path,
    name: str,
    timeout: int,
    runs: int,
) -> dict:
    run_times = []
    comp_times = []
    wasm_bytes = 0
    checksum = ""
    for i in range(runs):
        item = {"id": f"{name}_O{opt_lvl}_{i}", "src_path": str(bend_src)}
        res_map = run_js_batch(
            runtime_cmd, runner_js, compiler_wasm, [item], opt_lvl, prelude_str,
            work_dir, cpu, timeout, timeout,
        )
        r = res_map.get(item["id"])
        if not r or not r["compiled"] or not r["valid"] or r["status"] != "ok":
            err = (r.get("trap") or r.get("stderr") or r.get("status")) if r else "no result"
            return {
                "ok": False,
                "compile_ms": r["compileMs"] if r else None,
                "run_ms": None,
                "wasm_bytes": r["wasmBytes"] if r else 0,
                "checksum": "",
                "err": str(err)[:160],
            }
        comp_times.append(r["compileMs"])
        run_times.append(r["execMs"])
        wasm_bytes = r["wasmBytes"]
        checksum = tidy(r["stdout"])
    return {
        "ok": True,
        "compile_ms": round(statistics.median(comp_times), 2),
        "run_ms": round(statistics.median(run_times), 2),
        "wasm_bytes": wasm_bytes,
        "checksum": checksum,
    }


def run_benchmarks(args: argparse.Namespace) -> int:
    if not args.compiler.exists():
        print(f"ERROR: compiler wasm not found: {args.compiler}", file=sys.stderr)
        print("Build it first with: python3 selfhost/bend_wat/build.py", file=sys.stderr)
        return 2

    rt_name, rt_cmd = resolve_js_runtime(args.runtime)
    b5w_ref_map: dict[str, float] = {}
    if DEFAULT_BENCH5_REF.exists():
        try:
            ref_data = json.loads(DEFAULT_BENCH5_REF.read_text(encoding="utf-8"))
            for row in ref_data.get("rows", []):
                b5w_ref_map[row["name"]] = float(row["wasm_ms"])
        except Exception:
            pass

    selected = FIVE_BENCHMARKS
    if args.bench_filter:
        allow = {x.strip() for x in args.bench_filter.split(",") if x.strip()}
        selected = [b for b in FIVE_BENCHMARKS if b[0] in allow]

    comp_size = args.compiler.stat().st_size
    print(
        f"[bend_wat 5-bench] compiler={args.compiler} ({comp_size:,} B) "
        f"runtime={rt_name} cpu={args.cpu} runs={args.runs}",
        flush=True,
    )

    work_dir = Path(tempfile.mkdtemp(prefix="bend_wat_bench_"))
    try:
        runner_js = work_dir / "batch_runner.mjs"
        runner_js.write_text(BATCH_RUNNER_JS, encoding="utf-8")
        prelude_str = str(args.prelude) if args.prelude else ""

        rows = []
        for name, bend_src, c_src, expect_ck in selected:
            print(f"\n--- Benchmark: {name} (expect checksum={expect_ck}) ---", flush=True)
            bw_o0 = _run_bend_wat_bench(rt_cmd, runner_js, args.compiler, bend_src, 0, prelude_str, args.cpu, work_dir, name, args.bench_timeout, args.runs)
            bw_o2 = _run_bend_wat_bench(rt_cmd, runner_js, args.compiler, bend_src, 2, prelude_str, args.cpu, work_dir, name, args.bench_timeout, args.runs)
            nat = _run_native_bend5k(args.bend5k_o2, args.rt_obj, args.gcc, bend_src, args.cpu, work_dir, name, args.bench_timeout, args.runs)
            if args.bend5_wasm and args.bend5_wasm.exists():
                b5w = _run_bend5_wasm_live(args.bend5_wasm, bend_src, args.cpu, work_dir, name, args.bench_timeout, args.runs)
                b5w["source"] = "live"
            elif name in b5w_ref_map:
                b5w = {"ok": True, "compile_ms": None, "run_ms": b5w_ref_map[name], "wasm_bytes": None, "checksum": expect_ck, "source": "w33_ref"}
            else:
                b5w = {"ok": False, "compile_ms": None, "run_ms": None, "wasm_bytes": None, "checksum": "", "source": "none"}
            gcc_o2 = _run_c_bench(args.gcc, c_src, ["-O2"], args.cpu, work_dir, f"{name}_o2", args.bench_timeout, args.runs)
            gcc_o3 = _run_c_bench(args.gcc, c_src, ["-O3", "-march=native"], args.cpu, work_dir, f"{name}_o3", args.bench_timeout, args.runs)

            o2_ms = bw_o2["run_ms"]
            row = {
                "name": name,
                "expected_checksum": expect_ck,
                "bend_wat_o0": bw_o0,
                "bend_wat_o2": bw_o2,
                "bend5k_o2": nat,
                "bend5_wasm": b5w,
                "gcc_o2": gcc_o2,
                "gcc_o3_native": gcc_o3,
                "checksum_ok": {
                    "bend_wat_o0": bw_o0["ok"] and bw_o0["checksum"] == expect_ck,
                    "bend_wat_o2": bw_o2["ok"] and bw_o2["checksum"] == expect_ck,
                    "bend5k_o2": nat["ok"] and nat["checksum"] == expect_ck,
                    "gcc_o2": gcc_o2["ok"] and gcc_o2["checksum"] == expect_ck,
                    "gcc_o3_native": gcc_o3["ok"] and gcc_o3["checksum"] == expect_ck,
                },
                "ratios_o2": {
                    "vs_o0": _ratio(o2_ms, bw_o0["run_ms"]),
                    "vs_native": _ratio(o2_ms, nat["run_ms"]),
                    "vs_bend5_wasm": _ratio(o2_ms, b5w["run_ms"]),
                    "vs_gcc_o2": _ratio(o2_ms, gcc_o2["run_ms"]),
                    "vs_gcc_o3": _ratio(o2_ms, gcc_o3["run_ms"]),
                },
            }
            rows.append(row)

        geomean = {
            "vs_o0": _geomean([r["ratios_o2"]["vs_o0"] for r in rows]),
            "vs_native": _geomean([r["ratios_o2"]["vs_native"] for r in rows]),
            "vs_bend5_wasm": _geomean([r["ratios_o2"]["vs_bend5_wasm"] for r in rows]),
            "vs_gcc_o2": _geomean([r["ratios_o2"]["vs_gcc_o2"] for r in rows]),
            "vs_gcc_o3": _geomean([r["ratios_o2"]["vs_gcc_o3"] for r in rows]),
        }

        payload = {
            "meta": {
                "compiler": str(args.compiler),
                "compiler_bytes": comp_size,
                "runtime": rt_name,
                "cpu": args.cpu,
                "runs": args.runs,
            },
            "rows": rows,
            "geomean": geomean,
        }
        out_path = args.json_out or (HERE / "build/bench_results.json")
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(json.dumps(payload, indent=2), encoding="utf-8")

        def fmt_ms(v: float | None) -> str:
            return f"{v:9.2f}" if isinstance(v, (int, float)) else "      ERR"

        def fmt_r(v: float | None) -> str:
            return f"{v:6.3f}x" if isinstance(v, (int, float)) else "      -"

        print("\n================ BEND_WAT 5-BENCH COMPARISON (CPU %d) ================" % args.cpu, flush=True)
        print(
            f"{'Bench':<13} {'CkOK':<5} {'O0 ms':>9} {'O2 ms':>9} {'CompO2':>8} {'WasmB':>7} "
            f"{'Nat ms':>9} {'B5W ms':>9} {'GCC-O2':>9} {'GCC-O3':>9} "
            f"{'/Nat':>7} {'/B5W':>7} {'/GO2':>7} {'/GO3':>7}",
            flush=True,
        )
        print("-" * 124, flush=True)
        for r in rows:
            ck = "OK" if r["checksum_ok"]["bend_wat_o2"] else "FAIL"
            rt = r["ratios_o2"]
            c_o2 = f"{r['bend_wat_o2']['compile_ms']:6.1f}ms" if r["bend_wat_o2"]["compile_ms"] is not None else "     ERR"
            wb = f"{r['bend_wat_o2']['wasm_bytes']:7d}" if r["bend_wat_o2"]["wasm_bytes"] else "      0"
            print(
                f"{r['name']:<13} {ck:<5} "
                f"{fmt_ms(r['bend_wat_o0']['run_ms'])} {fmt_ms(r['bend_wat_o2']['run_ms'])} "
                f"{c_o2:>8} {wb:>7} "
                f"{fmt_ms(r['bend5k_o2']['run_ms'])} {fmt_ms(r['bend5_wasm']['run_ms'])} "
                f"{fmt_ms(r['gcc_o2']['run_ms'])} {fmt_ms(r['gcc_o3_native']['run_ms'])} "
                f"{fmt_r(rt['vs_native'])} {fmt_r(rt['vs_bend5_wasm'])} "
                f"{fmt_r(rt['vs_gcc_o2'])} {fmt_r(rt['vs_gcc_o3'])}",
                flush=True,
            )
        print("-" * 124, flush=True)
        print(
            f"{'Geomean':<13} {'':<5} {'':>9} {'':>9} {'':>8} {'':>7} "
            f"{'':>9} {'':>9} {'':>9} {'':>9} "
            f"{fmt_r(geomean['vs_native'])} {fmt_r(geomean['vs_bend5_wasm'])} "
            f"{fmt_r(geomean['vs_gcc_o2'])} {fmt_r(geomean['vs_gcc_o3'])}",
            flush=True,
        )
        print(f"Saved JSON -> {out_path}", flush=True)

        all_ok = all(r["checksum_ok"]["bend_wat_o2"] for r in rows)
        return 0 if all_ok else 1
    finally:
        shutil.rmtree(work_dir, ignore_errors=True)


def build_arg_parser() -> argparse.ArgumentParser:
    ap = argparse.ArgumentParser(
        description="Conformance (730 upstream tests/**) & 5-Bench Comparison Harness for selfhost/bend_wat."
    )
    ap.add_argument("--compiler", type=Path, default=DEFAULT_COMPILER, help="Path to bend_wat.wasm compiler binary")
    ap.add_argument("--opt", default="both", choices=["O0", "O2", "both", "-O0", "-O2"], help="Optimization level for conformance (default: both)")
    ap.add_argument("--bench", action="store_true", help="Run 5-benchmark comparison (nbody, mandelbrot, queens, editdist, tree-bitonic)")
    ap.add_argument("--all", action="store_true", help="Run both 730-test conformance and 5-benchmark comparison")
    ap.add_argument("--runtime", default="node", choices=["node", "bun"], help="Wasm host runtime (default: node v24)")
    ap.add_argument("--cpu", type=int, default=3, help="CPU core for taskset pinning (default: 3)")
    ap.add_argument("--prelude", type=Path, default=None, help="Optional Bend prelude file prepended to source")
    ap.add_argument("--w27-json", type=Path, default=DEFAULT_W27_JSON, help="Wave 27 corpus index JSON (exact 730-test list)")
    ap.add_argument("--tests-dir", type=Path, default=DEFAULT_TESTS_DIR, help="Upstream tests/ directory")
    ap.add_argument("--batch-size", type=int, default=64, help="Tests per JS runner batch (default: 64)")
    ap.add_argument("--batch-timeout", type=int, default=45, help="Batch execution timeout in seconds (default: 45)")
    ap.add_argument("--single-timeout", type=int, default=10, help="Single-test isolated timeout in seconds (default: 10)")
    ap.add_argument("--limit", type=int, default=0, help="Limit number of conformance tests (0 = all 730)")
    ap.add_argument("--filter", default="", help="Substring filter for conformance test relative paths")
    ap.add_argument("--bend5k-o2", type=Path, default=DEFAULT_BEND5K_O2, help="Native bend5k_o2 binary for 5-bench comparison")
    ap.add_argument("--rt-obj", type=Path, default=DEFAULT_RT_OBJ, help="Native runtime-agy.o for bend5k_o2 linking")
    ap.add_argument("--bend5-wasm", type=Path, default=None, help="Optional native bend5_wasm binary (default: uses w33 reference timings)")
    ap.add_argument("--gcc", type=Path, default=DEFAULT_GCC, help="gcc-10 binary for C twin benchmarks")
    ap.add_argument("--bench-timeout", type=int, default=180, help="Per-benchmark execution timeout in seconds (default: 180)")
    ap.add_argument("--bench-filter", default="", help="Comma-separated subset of 5 benchmarks (e.g. nbody,mandelbrot)")
    ap.add_argument("--runs", type=int, default=1, help="Number of timed runs per benchmark (median reported, default: 1)")
    ap.add_argument("--json-out", type=Path, default=None, help="Output JSON report path")
    return ap


def main() -> int:
    ap = build_arg_parser()
    args = ap.parse_args()
    if args.all:
        rc1 = run_conformance(args)
        rc2 = run_benchmarks(args)
        return 0 if (rc1 == 0 and rc2 == 0) else 1
    if args.bench:
        return run_benchmarks(args)
    return run_conformance(args)


if __name__ == "__main__":
    sys.exit(main())
