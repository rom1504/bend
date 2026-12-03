#!/usr/bin/env node
// Test harness for selfhost/bend_wat/lex.wat + parse.wat
// Assembles mem.wat + lex.wat + parse.wat with test exports into /tmp, validates,
// runs unit tests (literals, floats, escapes, AST), bench/runtime/*, and tests/**.
import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { performance } from "node:perf_hooks";

const DIR = path.dirname(new URL(import.meta.url).pathname);
const ROOT = path.resolve(DIR, "../..");
const WAT2WASM = path.join(ROOT, "selfhost/.assets/bin/wat2wasm");
const WASM_VALIDATE = path.join(ROOT, "selfhost/.assets/bin/wasm-validate");

const outWat = "/tmp/test_front_harness.wat";
const outWasm = "/tmp/test_front_harness.wasm";

const mods = ["mem.wat", "lex.wat", "parse.wat"];
let wat = "(module\n";
for (const m of mods) {
  wat += `\n  ;; === ${m} ===\n` + fs.readFileSync(path.join(DIR, m), "utf8") + "\n";
}
wat += `
  ;; Test-only exports
  (func (export "lex") (param $p i32) (param $n i32) (result i32)
    (call $lex (local.get $p) (local.get $n)))
  (func (export "parse") (result i32)
    (call $parse))
  (func (export "tok_cnt") (result i32)
    (global.get $tok_cnt))
  (func (export "ast_cnt") (result i32)
    (global.get $ast_cnt))
  (func (export "tok_base") (result i32)
    (global.get $TOK_BASE))
  (func (export "ast_base") (result i32)
    (global.get $AST_BASE))
  (func (export "sym_ptr") (param $s i32) (result i32)
    (call $sym_ptr (local.get $s)))
  (func (export "sym_len") (param $s i32) (result i32)
    (call $sym_len (local.get $s)))
)\n`;

fs.writeFileSync(outWat, wat);
execFileSync(WAT2WASM, ["--enable-tail-call", outWat, "-o", outWasm], { stdio: "inherit" });
execFileSync(WASM_VALIDATE, ["--enable-tail-call", outWasm], { stdio: "inherit" });

const wasmBytes = fs.readFileSync(outWasm);
const { instance } = await WebAssembly.instantiate(wasmBytes, {});
const ex = instance.exports;
const dec = new TextDecoder();
const enc = new TextEncoder();

function runSrc(src) {
  const bytes = typeof src === "string" ? enc.encode(src) : src;
  const ptr = ex.alloc_src(bytes.length);
  new Uint8Array(ex.memory.buffer, ptr, bytes.length).set(bytes);
  const lexOk = ex.lex(ptr, bytes.length);
  if (!lexOk) {
    const msg = dec.decode(new Uint8Array(ex.memory.buffer, ex.err_ptr(), ex.err_len()));
    return { lexOk: 0, parseOk: 0, head: 0, err: msg, tokCnt: ex.tok_cnt(), astCnt: ex.ast_cnt() };
  }
  const head = ex.parse();
  const errLen = ex.err_len();
  if (errLen > 0) {
    const msg = dec.decode(new Uint8Array(ex.memory.buffer, ex.err_ptr(), errLen));
    return { lexOk: 1, parseOk: 0, head, err: msg, tokCnt: ex.tok_cnt(), astCnt: ex.ast_cnt() };
  }
  return { lexOk: 1, parseOk: 1, head, err: "", tokCnt: ex.tok_cnt(), astCnt: ex.ast_cnt() };
}

function f32Bits(v) {
  const buf = new ArrayBuffer(4);
  new Float32Array(buf)[0] = v;
  return new Uint32Array(buf)[0];
}

// 1. Unit tests
console.log("=== Unit Tests ===");
{
  const src = `
def test_lits() -> U32:
  a = 0xdeadbeef
  b = 123n
  c = 3.14
  d = -1.5e-3
  e = 'a'
  f = '\\n'
  g = "hello\\n\\t\\\\\\""
  if a == 0:
    1
  else:
    2
`;
  const r = runSrc(src);
  if (!r.lexOk || !r.parseOk) {
    console.error("UNIT FAIL:", r.err);
    process.exit(1);
  }
  // Verify tokens contain exact F32 bits for 3.14 and 1.5e-3, U32 0xdeadbeef, Nat 123, Char 'a' & '\n'
  const dv = new DataView(ex.memory.buffer);
  const tb = ex.tok_base();
  const toks = [];
  for (let i = 0; i < r.tokCnt; i++) {
    toks.push({
      k: dv.getInt32(tb + i * 12, true),
      v: dv.getUint32(tb + i * 12 + 4, true),
      l: dv.getInt32(tb + i * 12 + 8, true),
    });
  }
  const hasHex = toks.some(t => t.k === 5 && t.v === 0xdeadbeef);
  const hasNat = toks.some(t => t.k === 6 && t.v === 123);
  const hasPi = toks.some(t => t.k === 7 && t.v === f32Bits(3.14));
  const hasExp = toks.some(t => t.k === 7 && t.v === f32Bits(1.5e-3));
  const hasChrA = toks.some(t => t.k === 8 && t.v === 97);
  const hasChrNL = toks.some(t => t.k === 8 && t.v === 10);
  const strTok = toks.find(t => t.k === 9);
  const strVal = strTok ? dec.decode(new Uint8Array(ex.memory.buffer, ex.sym_ptr(strTok.v), ex.sym_len(strTok.v))) : "";
  const okStr = strVal === 'hello\n\t\\"';
  if (!(hasHex && hasNat && hasPi && hasExp && hasChrA && hasChrNL && okStr)) {
    console.error("LITERAL CHECK FAIL:", { hasHex, hasNat, hasPi, hasExp, hasChrA, hasChrNL, okStr, strVal });
    process.exit(1);
  }
  console.log(`Unit literals/AST PASS (toks=${r.tokCnt}, ast=${r.astCnt}, head=${r.head})`);
}

// 2. Runtime benchmarks
console.log("\n=== bench/runtime/* ===");
const reqBenches = ["nbody", "mandelbrot", "editdist", "queens", "tree-bitonic"];
const allBenchDirs = fs.readdirSync(path.join(ROOT, "bench/runtime"))
  .filter(d => fs.existsSync(path.join(ROOT, "bench/runtime", d, "main.bend")))
  .sort();

let benchPass = 0;
for (const b of allBenchDirs) {
  const fp = path.join(ROOT, "bench/runtime", b, "main.bend");
  const bytes = fs.readFileSync(fp);
  const t0 = performance.now();
  const r = runSrc(bytes);
  const dt = performance.now() - t0;
  const tag = reqBenches.includes(b) ? "*" : " ";
  if (r.parseOk) {
    benchPass++;
    console.log(`  [${tag}] PASS ${b.padEnd(14)} ${dt.toFixed(2).padStart(6)} ms  toks=${String(r.tokCnt).padStart(5)}  ast=${String(r.astCnt).padStart(5)}`);
  } else {
    console.log(`  [${tag}] FAIL ${b.padEnd(14)} ${r.err}`);
  }
}
console.log(`Bench pass: ${benchPass}/${allBenchDirs.length}`);

// 3. All upstream tests/**
console.log("\n=== tests/** ===");
function walkBend(dir, out = []) {
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, ent.name);
    if (ent.isDirectory()) walkBend(p, out);
    else if (ent.name.endsWith(".bend")) out.push(p);
  }
  return out;
}

const testFiles = walkBend(path.join(ROOT, "tests")).sort();
let lexOkCnt = 0;
let parseOkCnt = 0;
let validSyntaxTotal = 0;
let validSyntaxPass = 0;
const failures = [];
const validFailures = [];
const tStart = performance.now();

for (const fp of testFiles) {
  const bytes = fs.readFileSync(fp);
  const txt = dec.decode(bytes);
  // Check if test expects a parse/syntax error (negative syntax test)
  const isNegSyntax = /^#\|- expected\s*:/m.test(txt) || /^#\|.*parse/im.test(txt) && /^#\|exit 1/m.test(txt);
  const r = runSrc(bytes);
  if (r.lexOk) lexOkCnt++;
  if (r.parseOk) parseOkCnt++;
  else failures.push({ rel: path.relative(ROOT, fp), lexOk: r.lexOk, err: r.err });
  if (!isNegSyntax) {
    validSyntaxTotal++;
    if (r.parseOk) validSyntaxPass++;
    else validFailures.push({ rel: path.relative(ROOT, fp), lexOk: r.lexOk, err: r.err });
  }
}

const totalMs = performance.now() - tStart;
const msPerFile = totalMs / testFiles.length;
console.log(`Total files        : ${testFiles.length}`);
console.log(`Lex pass (all)     : ${lexOkCnt}/${testFiles.length} (${(100 * lexOkCnt / testFiles.length).toFixed(2)}%)`);
console.log(`Parse pass (all)   : ${parseOkCnt}/${testFiles.length} (${(100 * parseOkCnt / testFiles.length).toFixed(2)}%)`);
console.log(`Parse pass (valid) : ${validSyntaxPass}/${validSyntaxTotal} (${(100 * validSyntaxPass / validSyntaxTotal).toFixed(2)}%)`);
console.log(`Total time         : ${totalMs.toFixed(1)} ms (${msPerFile.toFixed(3)} ms/file)`);

if (validFailures.length > 0) {
  console.log(`\nFirst 20 valid-syntax failures (of ${validFailures.length}):`);
  for (const f of validFailures.slice(0, 20)) {
    console.log(`  ${f.lexOk ? "PARSE" : "LEX  "} ${f.rel}: ${f.err}`);
  }
}
