#!/usr/bin/env node
// Standalone end-to-end test suite for bend_wat lowering + Wasm binary emitter.
// Assembles mem.wat + test stubs + lower.wat + opt.wat + emit.wat + main.wat,
// constructs synthetic ASTs per SPEC.md, validates every emitted .wasm with BOTH
// wasm-validate --enable-tail-call and WebAssembly.validate(), and runs all 6 tests.
import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";

const DIR = path.dirname(new URL(import.meta.url).pathname);
const ROOT = path.resolve(DIR, "../..");

function findAssetBin(name) {
  const local = path.join(ROOT, "selfhost/.assets/bin", name);
  if (fs.existsSync(local)) return local;
  try {
    const common = execFileSync("git", ["rev-parse", "--git-common-dir"], { cwd: ROOT, encoding: "utf8" }).trim();
    const shared = path.resolve(ROOT, common, "../selfhost/.assets/bin", name);
    if (fs.existsSync(shared)) return shared;
  } catch {}
  return name;
}

const WAT2WASM = findAssetBin("wat2wasm");
const WASM_VALIDATE = findAssetBin("wasm-validate");

// --- Build compiler with temporary /tmp/stubs.wat ---
const STUBS_WAT = `
  (global $stub_decls (mut i32) (i32.const 0))
  (func $set_stub_decls (export "set_stub_decls") (param $d i32)
    (global.set $stub_decls (local.get $d)))
  (func $lex (param $ptr i32) (param $len i32) (result i32) (i32.const 1))
  (func $parse (result i32) (global.get $stub_decls))
  (func $check (param $decls i32) (result i32) (i32.const 1))
  (func (export "sym_intern") (param $p i32) (param $l i32) (result i32)
    (call $sym_intern (local.get $p) (local.get $l)))
  (func (export "ast_new") (param $t i32) (param $a i32) (param $b i32) (param $c i32) (param $d i32) (result i32)
    (call $ast_new (local.get $t) (local.get $a) (local.get $b) (local.get $c) (local.get $d)))
  (func (export "ast_set_next") (param $id i32) (param $nxt i32)
    (call $ast_set_next (local.get $id) (local.get $nxt)))
`;

fs.writeFileSync("/tmp/stubs.wat", STUBS_WAT);
const combined = [
  "(module\n",
  fs.readFileSync(path.join(DIR, "mem.wat"), "utf8"),
  STUBS_WAT,
  fs.readFileSync(path.join(DIR, "lower.wat"), "utf8"),
  fs.readFileSync(path.join(DIR, "opt.wat"), "utf8"),
  fs.readFileSync(path.join(DIR, "emit.wat"), "utf8"),
  fs.readFileSync(path.join(DIR, "main.wat"), "utf8"),
  "\n)\n",
].join("\n");

fs.writeFileSync("/tmp/bend_wat_test_comp.wat", combined);
execFileSync(WAT2WASM, ["--enable-tail-call", "/tmp/bend_wat_test_comp.wat", "-o", "/tmp/bend_wat_test_comp.wasm"]);
execFileSync(WASM_VALIDATE, ["--enable-tail-call", "/tmp/bend_wat_test_comp.wasm"]);

const compBytes = fs.readFileSync("/tmp/bend_wat_test_comp.wasm");
const { instance: comp } = await WebAssembly.instantiate(compBytes, {});
const ex = comp.exports;
const enc = new TextEncoder();
const dec = new TextDecoder();

// --- AST Builder Helpers (SPEC.md Section 4) ---
let scratchOff = 0x00010000;
function resetBuilder() {
  ex.reset();
  scratchOff = 0x00010000;
}
function sym(s) {
  const b = enc.encode(s);
  new Uint8Array(ex.memory.buffer, scratchOff, b.length).set(b);
  const id = ex.sym_intern(scratchOff, b.length);
  scratchOff += b.length + 1;
  return id;
}
function ast(tag, a = 0, b = 0, c = 0, d = 0) {
  return ex.ast_new(tag, a, b, c, d);
}
function list(nodes) {
  for (let i = 0; i + 1 < nodes.length; i++) ex.ast_set_next(nodes[i], nodes[i + 1]);
  return nodes.length ? nodes[0] : 0;
}
function f32Bits(v) {
  const buf = new ArrayBuffer(4);
  new Float32Array(buf)[0] = v;
  return new Int32Array(buf)[0];
}

// Tags from SPEC.md
const D_DEF = 1, D_TYPE = 2, D_CTOR = 3, D_PARAM = 4;
const E_VAR = 10, E_U32 = 11, E_F32 = 13, E_STR = 15, E_APP = 16, E_LAM = 17, E_LET = 18;
const E_MATCH = 19, E_CASE = 20, E_CTOR = 21, E_IF = 22, E_BIN = 23, E_DO = 33, E_STMT = 34;
const P_VAR = 50, P_WILD = 51, P_CTOR = 54;
const OP_ADD = 53, OP_SUB = 54, OP_MUL = 55, OP_EQ = 63, OP_LT = 65, OP_LE = 66, OP_CAT = 71;

const Param = (n) => ast(D_PARAM, sym(n), 0, 0, 0);
const Var = (n) => ast(E_VAR, sym(n));
const U32 = (v) => ast(E_U32, v | 0);
const F32 = (v) => ast(E_F32, f32Bits(v));
const Str = (s) => ast(E_STR, sym(s));
const App = (fn, args) => ast(E_APP, typeof fn === "string" ? Var(fn) : fn, list(args));
const Bin = (op, l, r) => ast(E_BIN, op, l, r);
const If = (c, t, e) => ast(E_IF, c, t, e);
const Let = (n, v, body) => ast(E_LET, ast(P_VAR, sym(n)), v, body);
const Lam = (ps, body) => ast(E_LAM, list(ps.map(Param)), body);
const Def = (n, ps, body) => ast(D_DEF, sym(n), list(ps.map(Param)), 0, body);
const Ctor = (n, fs = []) => ast(E_CTOR, sym(n), list(fs));
const PCtor = (n, fs = []) => ast(P_CTOR, sym(n), list(fs));
const PVar = (n) => ast(P_VAR, sym(n));

function compileAndRun(name, buildDecls, { stackSize64 = false } = {}) {
  resetBuilder();
  const decls = buildDecls();
  ex.set_stub_decls(decls);
  const outLen = ex.compile(0x00010000, 0, 0);
  if (outLen === 0) throw new Error(`${name}: compile returned 0`);
  const wasm = new Uint8Array(ex.memory.buffer, ex.out_ptr(), outLen).slice();

  // 1. Validate with wasm-validate --enable-tail-call
  const tmpWasm = `/tmp/bend_wat_out_${name}.wasm`;
  fs.writeFileSync(tmpWasm, wasm);
  execFileSync(WASM_VALIDATE, ["--enable-tail-call", tmpWasm]);

  // 2. Validate with Node v24 WebAssembly.validate()
  if (!WebAssembly.validate(wasm)) {
    throw new Error(`${name}: WebAssembly.validate() returned false`);
  }

  // 3. Execute
  if (stackSize64) {
    const runner = `
      import fs from "node:fs";
      const bytes = fs.readFileSync(${JSON.stringify(tmpWasm)});
      let out = "", mem = null;
      const dec = new TextDecoder();
      const { instance } = await WebAssembly.instantiate(bytes, {
        env: {
          io_write(p, l) { out += dec.decode(new Uint8Array(mem.buffer, p, l)); },
          io_write_u32(v) { out += String(v >>> 0) + "\\n"; },
        }
      });
      mem = instance.exports.memory;
      const ret = instance.exports.main() >>> 0;
      console.log(JSON.stringify({ ret, out }));
    `;
    const res = execFileSync(process.execPath, ["--stack-size=64", "--input-type=module", "-e", runner], { encoding: "utf8" });
    return { wasmLen: wasm.length, ...JSON.parse(res.trim()) };
  }

  let out = "";
  let mem = null;
  const mod = new WebAssembly.Module(wasm);
  const inst = new WebAssembly.Instance(mod, {
    env: {
      io_write(p, l) { out += dec.decode(new Uint8Array(mem.buffer, p, l)); },
      io_write_u32(v) { out += String(v >>> 0) + "\n"; },
    },
  });
  mem = inst.exports.memory;
  const ret = inst.exports.main() >>> 0;
  return { wasmLen: wasm.length, ret, out };
}

// ============================================================================
// 6 End-to-End Emitted-Wasm Tests
// ============================================================================
const results = [];
function assertEq(name, actual, expected, info) {
  if (actual !== expected) {
    console.error(`FAIL [${name}]: expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
    process.exit(1);
  }
  console.log(`PASS [${name}]: ${info}`);
  results.push({ name, actual, expected, info });
}

// Test 1: hello — IO.print("hello")
{
  const r = compileAndRun("1_hello", () => list([
    Def("main", [], App("IO.print", [Str("hello")])),
  ]));
  assertEq("1_hello", r.out, "hello\n", `stdout=${JSON.stringify(r.out)} (${r.wasmLen} B)`);
}

// Test 2: fib(30) — recursion + U32 arithmetic + IO.print(U32.show(...))
{
  const r = compileAndRun("2_fib30", () => list([
    Def("fib", ["n"],
      If(Bin(OP_LE, Var("n"), U32(1)),
        Var("n"),
        Bin(OP_ADD,
          App("fib", [Bin(OP_SUB, Var("n"), U32(1))]),
          App("fib", [Bin(OP_SUB, Var("n"), U32(2))])))),
    Def("main", [], App("IO.print", [App("U32.show", [App("fib", [U32(30)])])])),
  ]));
  assertEq("2_fib30", r.out, "832040\n", `fib(30)=832040 (${r.wasmLen} B)`);
}

// Test 3: Tail-recursive sum(1000000, 0) at --stack-size=64 (verifies return_call 0x12!)
{
  const r = compileAndRun("3_tco_sum1m", () => list([
    Def("sum", ["n", "acc"],
      If(Bin(OP_EQ, Var("n"), U32(0)),
        Var("acc"),
        App("sum", [Bin(OP_SUB, Var("n"), U32(1)), Bin(OP_ADD, Var("acc"), Var("n"))]))),
    Def("main", [], App("sum", [U32(1000000), U32(0)])),
  ]), { stackSize64: true });
  // (1000000 * 1000001 / 2) mod 2^32 = 500000500000 % 4294967296 = 1784293664
  assertEq("3_tco_sum1m", r.ret, 1784293664, `sum(1000000)=${r.ret} at --stack-size=64 (${r.wasmLen} B)`);
}

// Test 4: ADT List build + sum (Nil{} / Con{h, t} + match + TCO)
{
  const r = compileAndRun("4_adt_list", () => list([
    ast(D_TYPE, sym("List"), 0, list([
      ast(D_CTOR, sym("Nil"), 0, 0, sym("List")),
      ast(D_CTOR, sym("Con"), 1, list([Param("h"), Param("t")]), sym("List")),
    ]), 1),
    Def("build", ["n", "acc"],
      If(Bin(OP_EQ, Var("n"), U32(0)),
        Var("acc"),
        App("build", [Bin(OP_SUB, Var("n"), U32(1)), Ctor("Con", [Var("n"), Var("acc")])]))),
    Def("list_sum", ["xs", "acc"],
      ast(E_MATCH, Var("xs"), list([
        ast(E_CASE, PCtor("Nil", []), Var("acc")),
        ast(E_CASE, PCtor("Con", [PVar("h"), PVar("t")]),
          App("list_sum", [Var("t"), Bin(OP_ADD, Var("acc"), Var("h"))])),
      ]))),
    Def("main", [], App("list_sum", [App("build", [U32(1000), Ctor("Nil", [])]), U32(0)])),
  ]));
  assertEq("4_adt_list", r.ret, 500500, `list_sum(1..1000)=${r.ret} (${r.wasmLen} B)`);
}

// Test 5: Array<F32> + Array<U32> allocate, write, read, loop
{
  const r = compileAndRun("5_array_f32", () => list([
    // fill_u32(arr, i, n): sets arr[i] = i + 1 for i < n
    Def("fill_u32", ["arr", "i", "n"],
      If(Bin(OP_EQ, Var("i"), Var("n")),
        Var("arr"),
        App("fill_u32", [
          App("Array.set", [Var("arr"), Var("i"), Bin(OP_ADD, Var("i"), U32(1))]),
          Bin(OP_ADD, Var("i"), U32(1)),
          Var("n"),
        ]))),
    Def("sum_u32", ["arr", "i", "n", "acc"],
      If(Bin(OP_EQ, Var("i"), Var("n")),
        Var("acc"),
        App("sum_u32", [
          Var("arr"),
          Bin(OP_ADD, Var("i"), U32(1)),
          Var("n"),
          Bin(OP_ADD, Var("acc"), App("Array.get", [Var("arr"), Var("i")])),
        ]))),
    Def("main", [],
      // Array<F32>: [3.0, 4.0] -> sqrt(a[0]*a[0] + a[1]*a[1]) = 5.0 -> 5
      Let("fa", App("Array.alloc", [U32(2), F32(0.0)]),
      Let("fa", App("Array.set", [Var("fa"), U32(0), F32(3.0)]),
      Let("fa", App("Array.set", [Var("fa"), U32(1), F32(4.0)]),
      Let("x", App("Array.get", [Var("fa"), U32(0)]),
      Let("y", App("Array.get", [Var("fa"), U32(1)]),
      Let("hyp", App("F32.to_u32", [App("F32.sqrt", [
        App("F32.add", [App("F32.mul", [Var("x"), Var("x")]), App("F32.mul", [Var("y"), Var("y")])])
      ])]),
      // Array<U32>: 1..10 -> sum = 55; total = hyp * 100 + sum = 555
      Let("ua", App("fill_u32", [App("Array.alloc", [U32(10), U32(0)]), U32(0), U32(10)]),
      Let("us", App("sum_u32", [Var("ua"), U32(0), App("Array.len", [Var("ua")]), U32(0)]),
        Bin(OP_ADD, Bin(OP_MUL, Var("hyp"), U32(100)), Var("us"))))))))))),
  ]));
  assertEq("5_array_f32", r.ret, 555, `hyp(3,4)*100 + sum(1..10) = ${r.ret} (${r.wasmLen} B)`);
}

// Test 6: Higher-order closure capture + call_indirect
{
  const r = compileAndRun("6_closure_ho", () => list([
    Def("make_adder", ["base"],
      Lam(["x"], Bin(OP_ADD, Var("base"), Var("x")))),
    Def("apply_twice", ["f", "v"],
      App(Var("f"), [App(Var("f"), [Var("v")])])),
    Def("main", [],
      Let("add10", App("make_adder", [U32(10)]),
        App("apply_twice", [Var("add10"), U32(22)]))),
  ]));
  assertEq("6_closure_ho", r.ret, 42, `apply_twice(make_adder(10), 22) = ${r.ret} (${r.wasmLen} B)`);
}

console.log(`\nALL ${results.length}/${results.length} EMITTED-WASM TESTS PASSED!`);
