#!/usr/bin/env bun
// bend5_wasm/run_wasm.mjs — WebAssembly Validator & Host Runtime Runner for bend5_wasm
import { closeSync, fstatSync, openSync, readFileSync, readSync, writeSync } from "node:fs";

const argv = process.argv.slice(2);
let showTime = false;
let wasmPath = null;
const progArgs = [];
for (let i = 0; i < argv.length; i++) {
  if (argv[i] === "--time" && wasmPath === null) {
    showTime = true;
  } else if (argv[i] === "--") {
    for (let j = i + 1; j < argv.length; j++) progArgs.push(argv[j]);
    break;
  } else if (wasmPath === null) {
    wasmPath = argv[i];
  } else {
    progArgs.push(argv[i]);
  }
}

if (!wasmPath) {
  console.error("usage: bun run run_wasm.mjs [--time] <file.wasm> [-- args...]");
  process.exit(2);
}

const bytes = readFileSync(wasmPath);

if (!WebAssembly.validate(bytes)) {
  console.error(`WASM VALIDATION FAILED: ${wasmPath}`);
  process.exit(2);
}

class ExitSignal {
  constructor(code) {
    this.code = code;
  }
}

let memory = null;
let rtAlloc = null;
const f32Buf = new ArrayBuffer(4);
const f32View = new Float32Array(f32Buf);
const u32View = new Uint32Array(f32Buf);

function memU64() {
  return new BigUint64Array(memory.buffer);
}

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

function readBendCodePoints(val) {
  const u64 = memU64();
  const cps = [];
  let cur = val;
  for (let steps = 0; steps < 50_000_000; steps++) {
    const tag = Number((cur >> 56n) & 0x7fn);
    const cid = Number((cur >> 40n) & 0xffffn);
    if (tag === 1 && cid === 0) break; // SNil
    if (tag !== 2 || cid !== 1) break; // not SCon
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
    if (tag === 1 && cid === 4) break; // Nil
    if (tag !== 2 || cid !== 5) break; // not Con
    const ptr = Number(cur & 0xffffffffn);
    out.push(Number(u64[ptr] & 0xffn));
    cur = u64[ptr + 1];
  }
  return Uint8Array.from(out);
}

function allocBendString(str) {
  // SNil = (0x01 << 56) | (0 << 40)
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

const openFiles = new Map();
let nextFileId = 1;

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

function isListDesc(desc, idx) {
  if (desc[idx] !== 7 || desc[idx + 1] !== 1 || desc[idx + 2] !== 2) return false;
  return desc[idx + 4] === 4 && desc[idx + 5] === 0 && desc[idx + 7] === 5 && desc[idx + 8] === 2;
}

function isTupleDesc(desc, idx) {
  if (desc[idx] !== 7 || desc[idx + 1] !== 1 || desc[idx + 2] !== 1) return false;
  return desc[idx + 4] === 6 && desc[idx + 5] === 2;
}

function showVal(val, desc, names, idx) {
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
      for (let i = 0; i < len; i++) items.push(showVal(u64[ptr + i], desc, names, elemDesc));
    } else {
      let curVal = val;
      for (let steps = 0; steps < 10_000_000; steps++) {
        const c = Number((curVal >> 40n) & 0xffffn);
        if (c === 4) break;
        if (c !== 5) break;
        const p = Number(curVal & 0xffffffffn);
        items.push(showVal(u64[p], desc, names, elemDesc));
        curVal = u64[p + 1];
      }
    }
    return `[${items.join(", ")}]`;
  }
  if (kind === 7) {
    const u64 = memU64();
    // Pretty-print List<T> as [a, b, c]
    if (isListDesc(desc, idx)) {
      const elemDesc = desc[idx + 10];
      const items = [];
      let curVal = val;
      for (let steps = 0; steps < 10_000_000; steps++) {
        const c = Number((curVal >> 40n) & 0xffffn);
        if (c === 4) break; // Nil
        if (c !== 5) break;
        const p = Number(curVal & 0xffffffffn);
        items.push(showVal(u64[p], desc, names, elemDesc));
        curVal = u64[p + 1];
      }
      return `[${items.join(", ")}]`;
    }
    // Pretty-print right-nested Tuple as (a, b, c)
    if (isTupleDesc(desc, idx)) {
      const parts = [];
      let curVal = val;
      let curIdx = idx;
      while (isTupleDesc(desc, curIdx)) {
        const p = Number(curVal & 0xffffffffn);
        const fstDesc = desc[curIdx + 7];
        const sndDesc = desc[curIdx + 9];
        parts.push(showVal(u64[p], desc, names, fstDesc));
        curVal = u64[p + 1];
        curIdx = sndDesc;
      }
      parts.push(showVal(curVal, desc, names, curIdx));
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
          parts.push(showVal(fval, desc, names, fdesc));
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
  print_str(val) {
    process.stdout.write(readBendString(val) + "\n");
  },
  print_err(val) {
    process.stderr.write(readBendString(val) + "\n");
  },
  print_result(val, descPtr, descLen, namesPtr, namesLen) {
    const desc = new Uint32Array(memory.buffer, descPtr, descLen);
    const names = readNames(namesPtr, namesLen);
    process.stdout.write(showVal(val, desc, names, 0) + "\n");
  },
  fail(code) {
    if (code === 7) process.stderr.write("bend: a Nat past the largest immediate 2^48-1\n");
    else process.stderr.write(`bend5_wasm runtime fail: ${code}\n`);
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
  f32_show(a) {
    return allocBendString(formatF32(a));
  },
  f32_read(strVal) {
    const s = readBendString(strVal);
    if (!F32_READ_RE.test(s)) {
      return 0x0100080000000000n; // None{} (cid=8)
    }
    const v = f32Round(s.replace(/inf\w*/i, "Infinity"));
    const ptr = rtAlloc(1);
    memU64()[ptr] = BigInt(f32ToU32(v));
    return 0x0200090000000000n | BigInt(ptr >>> 0); // Some{v} (cid=9)
  },
  io_now() {
    return BigInt(Date.now());
  },
  io_args() {
    const all = [wasmPath, ...progArgs];
    let cur = 0x0100040000000000n; // Nil{} (cid=4)
    for (let i = all.length - 1; i >= 0; i--) {
      const sv = allocBendString(all[i]);
      const ptr = rtAlloc(2);
      const u64 = memU64();
      u64[ptr] = sv;
      u64[ptr + 1] = cur;
      cur = 0x0200050000000000n | BigInt(ptr >>> 0); // Con{s, cur} (cid=5)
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
      return allocTuple(fVal, allocDone(0x0100070000000000n)); // Unit{}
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
      return allocTuple(fVal, allocDone(0x0100070000000000n)); // Unit{}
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
    return 0x0100070000000000n; // Unit{}
  },
};

const t0 = performance.now();
const { instance } = await WebAssembly.instantiate(bytes, { env });
memory = instance.exports.memory;
rtAlloc = instance.exports.rt_alloc;

let exitCode = 0;
try {
  instance.exports.main();
} catch (e) {
  if (e instanceof ExitSignal) {
    exitCode = e.code;
  } else {
    throw e;
  }
}
const dt = performance.now() - t0;
if (showTime) {
  const peakMib = memory ? (memory.buffer.byteLength / (1024 * 1024)).toFixed(2) : "0.00";
  process.stderr.write(`[wasm] elapsed_ms=${dt.toFixed(3)} peak_mib=${peakMib}\n`);
}
process.exit(exitCode);
