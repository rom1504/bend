#!/usr/bin/env python3
"""CPU-3 Benchmark Suite for W2-WAT-OPT-SIMD:
Compares bend_wat -O0 vs bend_wat -O2 (+SIMD128) vs gcc-10 -O2 vs gcc-10 -O3 -march=native
with exact checksum verification (O0 == O2 == GCC-O2 == GCC-O3) and wasm-objdump SIMD128 audit.
"""
import json
import math
import os
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
COMP_WASM = ROOT / "selfhost/bend_wat/build/bend_wat.wasm"
NODE = Path("/home/ai/.nvm/versions/node/v24.22.1/bin/node")
WASM_VALIDATE = ROOT / "selfhost/.assets/bin/wasm-validate"
WASM_OBJDUMP = ROOT / "selfhost/.assets/bin/wasm-objdump"
GCC = "/usr/bin/gcc-10"
CPU = "3"
RUNS = 3

BENCHMARKS = [
    {
        "name": "mandelbrot_fp",
        "bend": """
def b2u(b: Bool) -> U32:
  if b: 1 else: 0

def sel(t: U32, x: U32, y: U32) -> U32:
  if t == 0: x else: y

def asr8(+v: U32) -> U32:
  U32.or(U32.shr(v, 8), sel(U32.shr(v, 31), 0, 4278190080))

def mit(+n: U32, +cr: U32, +ci: U32, +zr: U32, +zi: U32, esc: U32, it: U32) -> U32:
  if n == 0:
    it
  else:
    +r2 = asr8(U32.mul(zr, zr))
    +i2 = asr8(U32.mul(zi, zi))
    +e2 = U32.or(esc, b2u(U32.is_gt(U32.add(r2, i2), 1024)))
    nzr = U32.add(U32.sub(r2, i2), cr)
    nzi = U32.add(asr8(U32.mul(2, U32.mul(zr, zi))), ci)
    sr = sel(e2, nzr, zr)
    si = sel(e2, nzi, zi)
    mit(n - 1, cr, ci, sr, si, e2, U32.add(it, sel(e2, 1, 0)))

def pix(+id: U32) -> U32:
  cr = U32.sub(U32.div(U32.mul(U32.and(id, 511), 768), 512), 512)
  ci = U32.sub(U32.div(U32.mul(U32.shr(id, 9), 768), 512), 384)
  mit(51, cr, ci, 0, 0, 0, 0)

def run_grid(+i: U32, +n: U32, acc: U32) -> U32:
  if i == n:
    acc
  else:
    run_grid(i + 1, n, U32.add(U32.mul(acc, 31), pix(i)))

def main() -> U32:
  run_grid(0, 262144, 0)
""",
        "c": """
#include <stdint.h>
#include <stdio.h>
static inline uint32_t asr8(uint32_t v) { return (v >> 8) | ((v >> 31) ? 4278190080u : 0u); }
static uint32_t pix(uint32_t id) {
  uint32_t cr = (((id & 511u) * 768u) / 512u) - 512u;
  uint32_t ci = (((id >> 9) * 768u) / 512u) - 384u;
  uint32_t zr = 0, zi = 0, esc = 0, it = 0;
  for (uint32_t n = 51; n > 0; n--) {
    uint32_t r2 = asr8(zr * zr);
    uint32_t i2 = asr8(zi * zi);
    uint32_t e2 = esc | ((r2 + i2) > 1024u ? 1u : 0u);
    uint32_t nzr = (r2 - i2) + cr;
    uint32_t nzi = asr8(2u * (zr * zi)) + ci;
    zr = e2 ? zr : nzr;
    zi = e2 ? zi : nzi;
    esc = e2;
    it += e2 ? 0u : 1u;
  }
  return it;
}
int main(void) {
  uint32_t acc = 0;
  for (uint32_t i = 0; i < 262144u; i++) acc = acc * 31u + pix(i);
  printf("%u\\n", acc);
  return 0;
}
""",
    },
    {
        "name": "nbody_3b",
        "bend": """
def prng(+x: U32) -> U32:
  +b = U32.xor(x, U32.shl(x, 13))
  +d = U32.xor(b, U32.shr(b, 17))
  U32.xor(d, U32.shl(d, 5))

def fl(n: U32, d: U32) -> F32:
  F32.div(U32.to_f32(n), U32.to_f32(d))

def pair_acc(+pos: Array<F32>, +vel: Array<F32>, +i: U32, +j: U32) -> Array<F32>:
  +ax = F32.sub(Array.get(pos, j), Array.get(pos, i))
  +ay = F32.sub(Array.get(pos, j + 1), Array.get(pos, i + 1))
  +az = F32.sub(Array.get(pos, j + 2), Array.get(pos, i + 2))
  da = F32.add(F32.add(F32.mul(ax, ax), F32.add(F32.mul(ay, ay), F32.mul(az, az))), fl(5, 100))
  +ia = F32.div(1.0, F32.sqrt(da))
  +f = F32.mul(F32.mul(F32.mul(ia, ia), ia), fl(1, 1000))
  +fx = F32.mul(ax, f)
  +fy = F32.mul(ay, f)
  +fz = F32.mul(az, f)
  +v1 = Array.set(vel, i, F32.add(Array.get(vel, i), fx))
  +v2 = Array.set(v1, i + 1, F32.add(Array.get(v1, i + 1), fy))
  +v3 = Array.set(v2, i + 2, F32.add(Array.get(v2, i + 2), fz))
  +v4 = Array.set(v3, j, F32.sub(Array.get(v3, j), fx))
  +v5 = Array.set(v4, j + 1, F32.sub(Array.get(v4, j + 1), fy))
  Array.set(v5, j + 2, F32.sub(Array.get(v5, j + 2), fz))

def drift(+pos: Array<F32>, +vel: Array<F32>, +i: U32, +n: U32) -> Array<F32>:
  if i == n:
    pos
  else:
    drift(Array.set(pos, i, F32.add(Array.get(pos, i), F32.mul(Array.get(vel, i), fl(1, 1000)))), vel, i + 1, n)

def step(+s: U32, +pos: Array<F32>, vel: Array<F32>) -> U32:
  if s == 0:
    F32.to_u32(F32.mul(F32.add(F32.add(Array.get(pos, 0), Array.get(pos, 3)), F32.add(Array.get(pos, 6), 8.0)), 1000.0))
  else:
    +v1 = pair_acc(pos, vel, 0, 3)
    +v2 = pair_acc(pos, v1, 0, 6)
    +v3 = pair_acc(pos, v2, 3, 6)
    step(s - 1, drift(pos, v3, 0, 9), v3)

def init_pos(p: Array<F32>, +sd: U32, +i: U32) -> Array<F32>:
  if i == 9:
    p
  else:
    r = prng(U32.mul(U32.add(U32.mul(sd, 12), i + 1), 2654435761))
    v = F32.sub(F32.div(U32.to_f32(U32.and(r, 65535)), 32768.0), 1.0)
    init_pos(Array.set(p, i, v), sd, i + 1)

def sim(sd: U32, st: U32) -> U32:
  +pos = init_pos(Array.alloc(9, 0.0), sd, 0)
  vel = Array.alloc(9, 0.0)
  step(st, pos, vel)

def chunk(+j: U32, +st: U32, acc: U32) -> U32:
  if j == 0:
    acc
  else:
    +p = j - 1
    chunk(p, st, U32.add(acc, sim(p, st)))

def main() -> U32:
  chunk(512, 300, 0)
""",
        "c": """
#include <math.h>
#include <stdint.h>
#include <stdio.h>
static uint32_t prng(uint32_t x) { x ^= x << 13; x ^= x >> 17; return x ^ (x << 5); }
static void pair_acc(const float *pos, float *vel, int i, int j) {
  float ax = pos[j] - pos[i], ay = pos[j+1] - pos[i+1], az = pos[j+2] - pos[i+2];
  float da = ax*ax + (ay*ay + az*az) + (5.0f / 100.0f);
  float ia = 1.0f / sqrtf(da);
  float f = (ia * ia * ia) * (1.0f / 1000.0f);
  float fx = ax * f, fy = ay * f, fz = az * f;
  vel[i] += fx; vel[i+1] += fy; vel[i+2] += fz;
  vel[j] -= fx; vel[j+1] -= fy; vel[j+2] -= fz;
}
static uint32_t sim(uint32_t sd, uint32_t st) {
  float pos[9], vel[9] = {0};
  for (uint32_t i = 0; i < 9; i++) {
    uint32_t r = prng((sd * 12u + i + 1u) * 2654435761u);
    pos[i] = ((float)(r & 65535u) / 32768.0f) - 1.0f;
  }
  for (uint32_t s = 0; s < st; s++) {
    pair_acc(pos, vel, 0, 3);
    pair_acc(pos, vel, 0, 6);
    pair_acc(pos, vel, 3, 6);
    for (int i = 0; i < 9; i++) pos[i] += vel[i] * (1.0f / 1000.0f);
  }
  return (uint32_t)(((pos[0] + pos[3]) + (pos[6] + 8.0f)) * 1000.0f);
}
int main(void) {
  uint32_t acc = 0;
  for (uint32_t j = 512; j > 0; j--) acc += sim(j - 1, 300);
  printf("%u\\n", acc);
  return 0;
}
""",
    },
    {
        "name": "queens_12",
        "bend": """
def q_step(+row: U32, +mask: U32, +cols: U32, +d1: U32, +d2: U32, +avail: U32, acc: U32) -> U32:
  if avail == 0:
    acc
  else:
    +bit = U32.and(avail, U32.sub(0, avail))
    +nc = U32.or(cols, bit)
    +nd1 = U32.shl(U32.or(d1, bit), 1)
    +nd2 = U32.shr(U32.or(d2, bit), 1)
    nav = U32.and(mask, U32.xor(U32.or(nc, U32.or(nd1, nd2)), 4294967295))
    sub = queens_go(row - 1, mask, nc, nd1, nd2, nav, 0)
    q_step(row, mask, cols, d1, d2, U32.xor(avail, bit), acc + sub)

def queens_go(+row: U32, mask: U32, cols: U32, d1: U32, d2: U32, avail: U32, acc: U32) -> U32:
  if row == 0:
    1
  else:
    q_step(row, mask, cols, d1, d2, avail, acc)

def main() -> U32:
  queens_go(12, 4095, 0, 0, 0, 4095, 0)
""",
        "c": """
#include <stdint.h>
#include <stdio.h>
static uint32_t queens_go(uint32_t row, uint32_t mask, uint32_t cols, uint32_t d1, uint32_t d2, uint32_t avail) {
  if (row == 0) return 1;
  uint32_t acc = 0;
  while (avail) {
    uint32_t bit = avail & (0u - avail);
    uint32_t nc = cols | bit;
    uint32_t nd1 = (d1 | bit) << 1;
    uint32_t nd2 = (d2 | bit) >> 1;
    uint32_t nav = mask & ~(nc | nd1 | nd2);
    acc += queens_go(row - 1, mask, nc, nd1, nd2, nav);
    avail ^= bit;
  }
  return acc;
}
int main(void) {
  printf("%u\\n", queens_go(12, 4095, 0, 0, 0, 4095));
  return 0;
}
""",
    },
    {
        "name": "editdist_256",
        "bend": """
def prng(+x: U32) -> U32:
  +b = U32.xor(x, U32.shl(x, 13))
  +d = U32.xor(b, U32.shr(b, 17))
  U32.xor(d, U32.shl(d, 5))

def umin(+x: U32, +y: U32) -> U32:
  if x < y: x else: y

def cost_eq(a: U32, b: U32) -> U32:
  if a == b: 0 else: 1

def gen(+j: U32, +n: U32, +s: U32, x: Array<U32>) -> Array<U32>:
  if j == n:
    x
  else:
    +s2 = prng(s)
    gen(j + 1, n, s2, Array.set(x, j, U32.and(s2, 3)))

def init_row(x: Array<U32>, +i: U32, +n: U32) -> Array<U32>:
  if i == n:
    x
  else:
    init_row(Array.set(x, i, i), i + 1, n)

def dp_row(+j: U32, +n: U32, +ai: U32, +b: Array<U32>, +prev: Array<U32>, +cur: Array<U32>) -> Array<U32>:
  if j == n:
    cur
  else:
    c = cost_eq(ai, Array.get(b, j))
    v = umin(umin(Array.get(prev, j + 1) + 1, Array.get(cur, j) + 1), Array.get(prev, j) + c)
    dp_row(j + 1, n, ai, b, prev, Array.set(cur, j + 1, v))

def dp_go(+i: U32, +n: U32, +a: Array<U32>, +b: Array<U32>, +prev: Array<U32>, cur: Array<U32>) -> U32:
  if i == n:
    Array.get(prev, n)
  else:
    cur2 = dp_row(0, n, Array.get(a, i), b, prev, Array.set(cur, 0, i + 1))
    dp_go(i + 1, n, a, b, cur2, prev)

def pair_dist(idx: U32) -> U32:
  +s1 = prng(U32.mul(idx + 1, 2654435761))
  s2 = prng(U32.mul(s1, 1597334677))
  a = gen(0, 256, s1, Array.alloc(256, 0))
  b = gen(0, 256, s2, Array.alloc(256, 0))
  prev = init_row(Array.alloc(257, 0), 0, 257)
  cur = Array.alloc(257, 0)
  dp_go(0, 256, a, b, prev, cur)

def run_pairs(+k: U32, +n: U32, acc: U32) -> U32:
  if k == n:
    acc
  else:
    run_pairs(k + 1, n, U32.add(U32.mul(acc, 31), pair_dist(k)))

def main() -> U32:
  run_pairs(0, 64, 0)
""",
        "c": """
#include <stdint.h>
#include <stdio.h>
static uint32_t prng(uint32_t x) { x ^= x << 13; x ^= x >> 17; return x ^ (x << 5); }
static inline uint32_t umin(uint32_t a, uint32_t b) { return a < b ? a : b; }
static uint32_t pair_dist(uint32_t idx) {
  uint32_t s1 = prng((idx + 1u) * 2654435761u);
  uint32_t s2 = prng(s1 * 1597334677u);
  uint32_t a[256], b[256], r0[257], r1[257];
  for (uint32_t j = 0; j < 256; j++) { s1 = prng(s1); a[j] = s1 & 3u; }
  for (uint32_t j = 0; j < 256; j++) { s2 = prng(s2); b[j] = s2 & 3u; }
  for (uint32_t i = 0; i < 257; i++) r0[i] = i;
  uint32_t *prev = r0, *cur = r1;
  for (uint32_t i = 0; i < 256; i++) {
    cur[0] = i + 1;
    uint32_t ai = a[i];
    for (uint32_t j = 0; j < 256; j++) {
      uint32_t c = (ai == b[j]) ? 0u : 1u;
      cur[j + 1] = umin(umin(prev[j + 1] + 1u, cur[j] + 1u), prev[j] + c);
    }
    uint32_t *t = prev; prev = cur; cur = t;
  }
  return prev[256];
}
int main(void) {
  uint32_t acc = 0;
  for (uint32_t k = 0; k < 64; k++) acc = acc * 31u + pair_dist(k);
  printf("%u\\n", acc);
  return 0;
}
""",
    },
    {
        "name": "tree_adt_20",
        "bend": """
type Tree is Data:
  Leaf{v: U32}
  Node{l: Tree, r: Tree}

def build(+d: U32, +seed: U32) -> Tree:
  if d == 0:
    Leaf{seed}
  else:
    Node{build(d - 1, seed * 2 + 1), build(d - 1, seed * 2 + 2)}

def tsum(t: Tree) -> U32:
  match t:
    case Leaf{v}: v
    case Node{l, r}: tsum(l) + tsum(r)

def main() -> U32:
  tsum(build(20, 1))
""",
        "c": """
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
typedef struct Node { uint32_t tag; union { uint32_t v; struct { struct Node *l, *r; }; }; } Node;
static Node *pool; static size_t hp = 0;
static Node *build(uint32_t d, uint32_t seed) {
  Node *n = &pool[hp++];
  if (d == 0) { n->tag = 0; n->v = seed; return n; }
  n->tag = 1; n->l = build(d - 1, seed * 2u + 1u); n->r = build(d - 1, seed * 2u + 2u);
  return n;
}
static uint32_t tsum(Node *t) { return t->tag == 0 ? t->v : tsum(t->l) + tsum(t->r); }
int main(void) {
  pool = (Node *)malloc(sizeof(Node) * (1u << 21));
  printf("%u\\n", tsum(build(20, 1)));
  free(pool);
  return 0;
}
""",
    },
    {
        "name": "simd_f32x4_saxpy",
        "bend": """
def init_f(a: Array<F32>, +i: U32, +n: U32) -> Array<F32>:
  if i == n:
    a
  else:
    init_f(Array.set(a, i, U32.to_f32(U32.and(i, 255) + 1)), i + 1, n)

def saxpy(dst: Array<F32>, +x: Array<F32>, +y: Array<F32>, +alpha: F32, +i: U32, +n: U32) -> Array<F32>:
  if i == n:
    dst
  else:
    saxpy(Array.set(dst, i, F32.add(F32.mul(alpha, Array.get(x, i)), Array.get(y, i))), x, y, alpha, i + 1, n)

def rep(+k: U32, +dst: Array<F32>, +x: Array<F32>, +y: Array<F32>, +n: U32) -> Array<F32>:
  if k == 0:
    dst
  else:
    rep(k - 1, saxpy(dst, x, y, 1.5, 0, n), x, y, n)

def dot(+a: Array<F32>, +b: Array<F32>, +i: U32, +n: U32, acc: F32) -> F32:
  if i == n:
    acc
  else:
    dot(a, b, i + 1, n, F32.add(acc, F32.mul(Array.get(a, i), Array.get(b, i))))

def main() -> U32:
  +n = 65536
  +x = init_f(Array.alloc(n, 0.0), 0, n)
  +y = init_f(Array.alloc(n, 0.0), 0, n)
  +z = rep(200, Array.alloc(n, 0.0), x, y, n)
  F32.to_u32(dot(x, z, 0, n, 0.0))
""",
        "c": """
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
static __attribute__((noinline)) void saxpy(float * __restrict dst, const float * __restrict x, const float * __restrict y, float alpha, uint32_t n) {
  for (uint32_t i = 0; i < n; i++) dst[i] = alpha * x[i] + y[i];
}
int main(void) {
  uint32_t n = 65536;
  float *x = malloc(n * 4), *y = malloc(n * 4), *z = malloc(n * 4);
  for (uint32_t i = 0; i < n; i++) { x[i] = (float)((i & 255u) + 1u); y[i] = x[i]; }
  for (int k = 0; k < 200; k++) saxpy(z, x, y, 1.5f, n);
  float acc = 0.0f;
  for (uint32_t i = 0; i < n; i++) acc += x[i] * z[i];
  printf("%u\\n", (uint32_t)acc);
  return 0;
}
""",
    },
    {
        "name": "simd_i32x4_sum",
        "bend": """
def fill_u(arr: Array<U32>, +i: U32, +n: U32) -> Array<U32>:
  if i == n:
    arr
  else:
    fill_u(Array.set(arr, i, i + 1), i + 1, n)

def sum_u(+arr: Array<U32>, +i: U32, +n: U32, acc: U32) -> U32:
  if i == n:
    acc
  else:
    sum_u(arr, i + 1, n, acc + Array.get(arr, i))

def rep_sum(+k: U32, +arr: Array<U32>, +n: U32, acc: U32) -> U32:
  if k == 0:
    acc
  else:
    rep_sum(k - 1, arr, n, acc + sum_u(arr, 0, n, 0))

def main() -> U32:
  +n = 65536
  +a = fill_u(Array.alloc(n, 0), 0, n)
  rep_sum(400, a, n, 0)
""",
        "c": """
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
static __attribute__((noinline)) uint32_t sum_u(const uint32_t *a, uint32_t n) {
  uint32_t acc = 0;
  for (uint32_t i = 0; i < n; i++) acc += a[i];
  return acc;
}
int main(void) {
  uint32_t n = 65536;
  uint32_t *a = malloc(n * 4);
  for (uint32_t i = 0; i < n; i++) a[i] = i + 1u;
  uint32_t acc = 0;
  for (int k = 0; k < 400; k++) acc += sum_u(a, n);
  printf("%u\\n", acc);
  return 0;
}
""",
    },
]


def run_bend_wat(work_dir: Path, name: str, src: str, opt: int):
    src_file = work_dir / f"{name}.bend"
    wasm_file = work_dir / f"{name}_o{opt}.wasm"
    src_file.write_text(src)
    runner = f"""
import fs from "node:fs";
const compBytes = fs.readFileSync({json.dumps(str(COMP_WASM))});
const {{ instance: comp }} = await WebAssembly.instantiate(compBytes, {{}});
const ex = comp.exports;
const srcBytes = fs.readFileSync({json.dumps(str(src_file))});
const p = ex.alloc_src(srcBytes.length);
new Uint8Array(ex.memory.buffer, p, srcBytes.length).set(srcBytes);
const tc0 = performance.now();
const n = ex.compile(p, srcBytes.length, {opt});
const compMs = performance.now() - tc0;
if (n <= 0) {{
  const err = new TextDecoder().decode(new Uint8Array(ex.memory.buffer, ex.err_ptr(), ex.err_len()));
  throw new Error("compile failed: " + err);
}}
const wasm = new Uint8Array(ex.memory.buffer, ex.out_ptr(), n).slice();
fs.writeFileSync({json.dumps(str(wasm_file))}, wasm);
if (!WebAssembly.validate(wasm)) throw new Error("WebAssembly.validate failed");
const mod = new WebAssembly.Module(wasm);
const times = [];
let lastRet = 0;
for (let r = 0; r < {RUNS}; r++) {{
  const inst = new WebAssembly.Instance(mod, {{ env: {{ io_write() {{}}, io_write_u32() {{}} }} }});
  const t0 = performance.now();
  lastRet = inst.exports.main() >>> 0;
  times.push(performance.now() - t0);
}}
console.log(JSON.stringify({{ ret: lastRet, compMs, wasmLen: wasm.length, times }}));
"""
    r = subprocess.run(
        ["taskset", "-c", CPU, str(NODE), "--input-type=module", "-e", runner],
        capture_output=True, text=True, check=True,
    )
    subprocess.run([str(WASM_VALIDATE), "--enable-tail-call", str(wasm_file)], check=True)
    dis = subprocess.run([str(WASM_OBJDUMP), "-d", str(wasm_file)], capture_output=True, text=True, check=True).stdout
    simd_ops = sorted({op for op in ["v128.load", "v128.store", "f32x4.add", "f32x4.mul", "f32x4.splat", "i32x4.add", "i32x4.splat"] if op in dis})
    data = json.loads(r.stdout.strip())
    data["median_ms"] = statistics.median(data["times"])
    data["simd_ops"] = simd_ops
    return data


def run_gcc(work_dir: Path, name: str, c_src: str, flags: list[str], tag: str):
    c_file = work_dir / f"{name}.c"
    exe = work_dir / f"{name}_{tag}"
    c_file.write_text(c_src)
    subprocess.run([GCC, *flags, str(c_file), "-o", str(exe), "-lm"], check=True)
    times = []
    out = ""
    for _ in range(RUNS):
        t0 = time.perf_counter()
        r = subprocess.run(["taskset", "-c", CPU, str(exe)], capture_output=True, text=True, check=True)
        times.append((time.perf_counter() - t0) * 1000.0)
        out = r.stdout.strip()
    return {"ret": int(out), "median_ms": statistics.median(times), "times": times}


def main():
    with tempfile.TemporaryDirectory(prefix="bend_wat_w2_bench_") as td:
        wd = Path(td)
        rows = []
        print(f"CPU={CPU}, median of {RUNS} runs, bend_wat.wasm = {COMP_WASM.stat().st_size:,} B ({COMP_WASM.stat().st_size/1024:.1f} KiB)\n")
        hdr = f"{'Benchmark':<18} {'CkOK':<5} {'Checksum':>12} {'O0 ms':>9} {'O2 ms':>9} {'O0/O2':>7} {'GCC-O2':>9} {'GCC-O3':>9} {'O2/GO2':>7} {'SIMD128'}"
        print(hdr)
        print("-" * len(hdr))
        speedups = []
        for b in BENCHMARKS:
            r0 = run_bend_wat(wd, b["name"], b["bend"], 0)
            r2 = run_bend_wat(wd, b["name"], b["bend"], 2)
            g2 = run_gcc(wd, b["name"], b["c"], ["-O2"], "go2")
            g3 = run_gcc(wd, b["name"], b["c"], ["-O3", "-march=native"], "go3")
            ok = (r0["ret"] == r2["ret"] == g2["ret"] == g3["ret"])
            sp = r0["median_ms"] / r2["median_ms"] if r2["median_ms"] > 0 else 0.0
            ratio_g2 = r2["median_ms"] / g2["median_ms"] if g2["median_ms"] > 0 else 0.0
            speedups.append(sp)
            simd_str = ",".join(r2["simd_ops"]) if r2["simd_ops"] else "-"
            print(f"{b['name']:<18} {'PASS' if ok else 'FAIL':<5} {r2['ret']:>12} {r0['median_ms']:>9.2f} {r2['median_ms']:>9.2f} {sp:>6.2f}x {g2['median_ms']:>9.2f} {g3['median_ms']:>9.2f} {ratio_g2:>6.2f}x {simd_str}")
            rows.append({
                "name": b["name"], "ok": ok, "checksum": r2["ret"],
                "o0_ms": r0["median_ms"], "o2_ms": r2["median_ms"], "speedup_o2": sp,
                "gcc_o2_ms": g2["median_ms"], "gcc_o3_ms": g3["median_ms"],
                "o2_wasm_bytes": r2["wasmLen"], "simd_ops": r2["simd_ops"],
            })
        gm = math.exp(sum(math.log(s) for s in speedups) / len(speedups))
        print("-" * len(hdr))
        print(f"Geomean -O0 -> -O2 speedup: {gm:.2f}x")
        out_json = Path(__file__).parent / "bench_w2_results.json"
        out_json.write_text(json.dumps({"compiler_bytes": COMP_WASM.stat().st_size, "geomean_speedup_o2": gm, "rows": rows}, indent=2))
        print(f"Saved -> {out_json}")
        if not all(r["ok"] for r in rows):
            sys.exit(1)


if __name__ == "__main__":
    main()
