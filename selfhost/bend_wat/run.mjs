#!/usr/bin/env node
// Host runner for selfhost/bend_wat: compiles a .bend file with bend_wat.wasm,
// validates the emitted .wasm, and optionally runs it.
import fs from "node:fs";
import path from "node:path";
import { performance } from "node:perf_hooks";

const args = process.argv.slice(2);
let wasmPath = path.join(path.dirname(new URL(import.meta.url).pathname), "build/bend_wat.wasm");
let optLvl = 0;
let doRun = true;
let outPath = null;
let srcFile = null;

for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (a === "--compiler") wasmPath = args[++i];
  else if (a === "-O0") optLvl = 0;
  else if (a === "-O2") optLvl = 2;
  else if (a === "--no-run") doRun = false;
  else if (a === "-o") outPath = args[++i];
  else srcFile = a;
}

if (!srcFile) {
  console.error("Usage: run.mjs [--compiler bend_wat.wasm] [-O0|-O2] [--no-run] [-o out.wasm] <file.bend>");
  process.exit(2);
}

const compBytes = fs.readFileSync(wasmPath);
const { instance: comp } = await WebAssembly.instantiate(compBytes, {});
const ex = comp.exports;
const srcBytes = fs.readFileSync(srcFile);

const t0 = performance.now();
const srcPtr = ex.alloc_src(srcBytes.length);
new Uint8Array(ex.memory.buffer, srcPtr, srcBytes.length).set(srcBytes);
const outLen = ex.compile(srcPtr, srcBytes.length, optLvl);
const dtComp = performance.now() - t0;

if (outLen === 0) {
  const errLen = ex.err_len();
  const errPtr = ex.err_ptr();
  const msg = new TextDecoder().decode(new Uint8Array(ex.memory.buffer, errPtr, errLen));
  console.error(`COMPILE ERROR (${dtComp.toFixed(2)} ms): ${msg}`);
  process.exit(1);
}

const progBytes = new Uint8Array(ex.memory.buffer, ex.out_ptr(), outLen).slice();
if (outPath) fs.writeFileSync(outPath, progBytes);

if (!WebAssembly.validate(progBytes)) {
  console.error(`INVALID WASM (${progBytes.length} B)`);
  process.exit(1);
}

if (!doRun) {
  console.log(`OK: compiled ${progBytes.length} B in ${dtComp.toFixed(2)} ms (valid)`);
  process.exit(0);
}

let stdout = "";
let progMem = null;
const dec = new TextDecoder();
const imports = {
  env: {
    io_write(ptr, len) {
      stdout += dec.decode(new Uint8Array(progMem.buffer, ptr, len));
    },
    io_write_u32(v) {
      stdout += String(v >>> 0) + "\n";
    },
  },
};

const t1 = performance.now();
const { instance: prog } = await WebAssembly.instantiate(progBytes, imports);
progMem = prog.exports.memory;
const ret = prog.exports.main();
const dtRun = performance.now() - t1;

if (stdout.length > 0) process.stdout.write(stdout);
else console.log(String(ret >>> 0));
if (process.env.BEND_WAT_STATS) {
  console.error(`[bend_wat] compile=${dtComp.toFixed(2)}ms run=${dtRun.toFixed(2)}ms wasm=${progBytes.length}B`);
}
