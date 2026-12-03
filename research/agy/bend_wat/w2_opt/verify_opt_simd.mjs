#!/usr/bin/env node
// Comprehensive -O0 vs -O2 + SIMD128 verification suite for bend_wat (W2-WAT-OPT-SIMD).
import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), "../../../..");
const COMP_WASM = path.join(ROOT, "selfhost/bend_wat/build/bend_wat.wasm");
const WASM_VALIDATE = path.join(ROOT, "selfhost/.assets/bin/wasm-validate");
const WASM_OBJDUMP = path.join(ROOT, "selfhost/.assets/bin/wasm-objdump");

const compBytes = fs.readFileSync(COMP_WASM);
const { instance: comp } = await WebAssembly.instantiate(compBytes, {});
const ex = comp.exports;
const enc = new TextEncoder();
const dec = new TextDecoder();

function compileBend(src, optLvl) {
  const bytes = enc.encode(src);
  const ptr = ex.alloc_src(bytes.length);
  new Uint8Array(ex.memory.buffer, ptr, bytes.length).set(bytes);
  const t0 = performance.now();
  const outLen = ex.compile(ptr, bytes.length, optLvl);
  const compileMs = performance.now() - t0;
  if (outLen === 0) {
    const ep = ex.err_ptr(), el = ex.err_len();
    const err = dec.decode(new Uint8Array(ex.memory.buffer, ep, el));
    throw new Error(`compile(-O${optLvl}) failed: ${err}`);
  }
  const wasm = new Uint8Array(ex.memory.buffer, ex.out_ptr(), outLen).slice();
  return { wasm, compileMs };
}

function runWasm(name, wasm, { stackSize64 = false } = {}) {
  const tmp = `/tmp/bend_wat_w2_${name}.wasm`;
  fs.writeFileSync(tmp, wasm);
  execFileSync(WASM_VALIDATE, ["--enable-tail-call", tmp]);
  if (!WebAssembly.validate(wasm)) throw new Error(`${name}: WebAssembly.validate failed`);

  if (stackSize64) {
    const runner = `
      import fs from "node:fs";
      const bytes = fs.readFileSync(${JSON.stringify(tmp)});
      let out = "", mem = null;
      const dec = new TextDecoder();
      const { instance } = await WebAssembly.instantiate(bytes, {
        env: {
          io_write(p, l) { out += dec.decode(new Uint8Array(mem.buffer, p, l)); },
          io_write_u32(v) { out += String(v >>> 0) + "\\n"; },
        }
      });
      mem = instance.exports.memory;
      const t0 = performance.now();
      const ret = instance.exports.main() >>> 0;
      const ms = performance.now() - t0;
      console.log(JSON.stringify({ ret, out, ms }));
    `;
    const r = JSON.parse(execFileSync(process.execPath, ["--stack-size=64", "--input-type=module", "-e", runner], { encoding: "utf8" }).trim());
    return { ...r, tmp };
  }

  let out = "", mem = null;
  const mod = new WebAssembly.Module(wasm);
  const inst = new WebAssembly.Instance(mod, {
    env: {
      io_write(p, l) { out += dec.decode(new Uint8Array(mem.buffer, p, l)); },
      io_write_u32(v) { out += String(v >>> 0) + "\n"; },
    },
  });
  mem = inst.exports.memory;
  const t0 = performance.now();
  const ret = inst.exports.main() >>> 0;
  const ms = performance.now() - t0;
  return { ret, out, ms, tmp };
}

function objdump(tmp) {
  return execFileSync(WASM_OBJDUMP, ["-d", tmp], { encoding: "utf8" });
}

// --- Part 1: Run test_emit.mjs equivalent tests at BOTH -O0 and -O2 ---
console.log("=== Part 1: Core End-to-End Tests (-O0 vs -O2) ===");
const coreTests = [
  {
    name: "1_hello",
    src: `def main() -> IO(Unit):\n  IO.print("hello")\n`,
    expectOut: "hello\n",
  },
  {
    name: "2_fib30",
    src: `def fib(n: U32) -> U32:\n  if n <= 1:\n    n\n  else:\n    fib(n - 1) + fib(n - 2)\ndef main() -> IO(Unit):\n  IO.print(U32.show(fib(30)))\n`,
    expectOut: "832040\n",
  },
  {
    name: "3_tco_sum1m",
    src: `def sum(n: U32, acc: U32) -> U32:\n  if n == 0:\n    acc\n  else:\n    sum(n - 1, acc + n)\ndef main() -> U32:\n  sum(1000000, 0)\n`,
    expectRet: 1784293664,
    stackSize64: true,
    expectO2Instrs: ["loop i32", "br 1", "return_call 18"],
  },
  {
    name: "4_adt_list",
    src: `type Lst is Data:\n  LNil{}\n  LCon{h: U32, t: Lst}\ndef build(n: U32, acc: Lst) -> Lst:\n  if n == 0:\n    acc\n  else:\n    build(n - 1, LCon{n, acc})\ndef list_sum(xs: Lst, acc: U32) -> U32:\n  match xs:\n    case LNil{}:\n      acc\n    case LCon{h, t}:\n      list_sum(t, acc + h)\ndef main() -> U32:\n  list_sum(build(1000, LNil{}), 0)\n`,
    expectRet: 500500,
  },
  {
    name: "5_array_i32x4_simd",
    src: `def fill_u32(arr: Array<U32>, +i: U32, +n: U32) -> Array<U32>:\n  if i == n:\n    arr\n  else:\n    fill_u32(Array.set(arr, i, i + 1), i + 1, n)\ndef sum_u32(+arr: Array<U32>, +i: U32, +n: U32, acc: U32) -> U32:\n  if i == n:\n    acc\n  else:\n    sum_u32(arr, i + 1, n, acc + Array.get(arr, i))\ndef main() -> U32:\n  +ua = fill_u32(Array.alloc(10000, 0), 0, 10000)\n  sum_u32(ua, 0, Array.len(ua), 0)\n`,
    expectRet: 50005000,
    expectO2Instrs: ["v128.load", "v128.store", "i32x4.add", "i32x4.splat", "i32x4.extract_lane"],
  },
  {
    name: "6_closure_ho",
    src: `def make_adder(base: U32) -> U32 -> U32:\n  x => base + x\ndef apply_twice(+f: U32 -> U32, v: U32) -> U32:\n  f(f(v))\ndef main() -> U32:\n  add10 = make_adder(10)\n  apply_twice(add10, 22)\n`,
    expectRet: 42,
  },
  {
    name: "7_f32x4_saxpy_sqrt_dot",
    src: `
def init_x(a: Array<F32>, +i: U32, +n: U32) -> Array<F32>:
  if i == n:
    a
  else:
    init_x(Array.set(a, i, U32.to_f32(i + 1)), i + 1, n)

def saxpy(dst: Array<F32>, +x: Array<F32>, +y: Array<F32>, +alpha: F32, +i: U32, +n: U32) -> Array<F32>:
  if i == n:
    dst
  else:
    saxpy(Array.set(dst, i, F32.add(F32.mul(alpha, Array.get(x, i)), Array.get(y, i))), x, y, alpha, i + 1, n)

def map_sqrt(dst: Array<F32>, +x: Array<F32>, +i: U32, +n: U32) -> Array<F32>:
  if i == n:
    dst
  else:
    map_sqrt(Array.set(dst, i, F32.sqrt(Array.get(x, i))), x, i + 1, n)

def dot(+a: Array<F32>, +b: Array<F32>, +i: U32, +n: U32, acc: F32) -> F32:
  if i == n:
    acc
  else:
    dot(a, b, i + 1, n, F32.add(acc, F32.mul(Array.get(a, i), Array.get(b, i))))

def main() -> U32:
  +n = 1024
  +x = init_x(Array.alloc(n, 0.0), 0, n)
  y = init_x(Array.alloc(n, 0.0), 0, n)
  +z = saxpy(Array.alloc(n, 0.0), x, y, 2.0, 0, n)
  w = map_sqrt(Array.alloc(n, 0.0), z, 0, n)
  d = dot(x, z, 0, n, 0.0)
  F32.to_u32(F32.add(d, Array.get(w, 2)))
`,
    expectO2Instrs: ["v128.load", "v128.store", "f32x4.splat", "f32x4.mul", "f32x4.add", "f32x4.sqrt", "f32x4.extract_lane"],
  },
  {
    name: "8_fold_select_identities",
    src: `
def clamp(x: U32) -> U32:
  dead = 123 + 456
  c = 16
  y = (x * c) / 8
  +z = y + 0
  if z > 100:
    100
  else:
    z

def loop_clamp(+n: U32, acc: U32) -> U32:
  if n == 0:
    acc
  else:
    loop_clamp(n - 1, acc + clamp(n))

def main() -> U32:
  loop_clamp(100000, 0)
`,
    expectO2Instrs: ["select", "i32.shl", "i32.shr_u"],
  },
];

let passed = 0;
for (const t of coreTests) {
  const c0 = compileBend(t.src, 0);
  const c2 = compileBend(t.src, 2);
  const r0 = runWasm(t.name + "_o0", c0.wasm, { stackSize64: t.stackSize64 });
  const r2 = runWasm(t.name + "_o2", c2.wasm, { stackSize64: t.stackSize64 });

  if (t.expectOut !== undefined) {
    if (r0.out !== t.expectOut || r2.out !== t.expectOut) {
      throw new Error(`${t.name}: stdout mismatch O0=${JSON.stringify(r0.out)} O2=${JSON.stringify(r2.out)} expect=${JSON.stringify(t.expectOut)}`);
    }
  } else if (t.expectRet !== undefined) {
    if (r0.ret !== t.expectRet || r2.ret !== t.expectRet) {
      throw new Error(`${t.name}: ret mismatch O0=${r0.ret} O2=${r2.ret} expect=${t.expectRet}`);
    }
  } else {
    if (r0.ret !== r2.ret) {
      throw new Error(`${t.name}: O0 vs O2 mismatch! O0=${r0.ret} O2=${r2.ret}`);
    }
  }

  const dis = objdump(r2.tmp);
  if (t.expectO2Instrs) {
    for (const ins of t.expectO2Instrs) {
      if (!dis.includes(ins)) {
        console.error(dis);
        throw new Error(`${t.name}: expected -O2 wasm-objdump to contain "${ins}"`);
      }
    }
  }
  if (t.forbidO2Instrs) {
    for (const ins of t.forbidO2Instrs) {
      if (dis.includes(ins)) {
        console.error(dis);
        throw new Error(`${t.name}: expected -O2 wasm-objdump NOT to contain "${ins}"`);
      }
    }
  }

  console.log(`PASS [${t.name.padEnd(24)}] O0==O2 (${t.expectOut ? JSON.stringify(r2.out.trim()) : r2.ret})  O0=${c0.wasm.length}B/${r0.ms.toFixed(2)}ms  O2=${c2.wasm.length}B/${r2.ms.toFixed(2)}ms`);
  passed++;
}
console.log(`\nALL ${passed}/${coreTests.length} -O0/-O2/SIMD128 TESTS PASSED!`);
