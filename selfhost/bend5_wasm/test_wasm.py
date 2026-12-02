#!/usr/bin/env python3
"""Milestone 1 & Milestone 2 test, self-hosting & benchmark harness for selfhost/bend5_wasm."""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
BEND5K_O2 = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RT_OBJ = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
BUN = Path("/home/ai/bend2_agy/selfhost/.assets/bin/bun")
RUN_WASM = HERE / "run_wasm.mjs"
PLAYGROUND = HERE / "playground.html"
MANIFEST = HERE / "bend5_wasm.manifest"
CATALOG = Path("/home/ai/bend2_agy/selfhost/tests/phase182/qualification-catalog.json")
CC = "/usr/bin/x86_64-linux-gnu-gcc-10"
CPU_PIN = "0"

UNIT_TESTS = {
    "u32_arith": """import Base
def main() -> IO(Unit):
  +a = U32.add(100, 234)
  +b = U32.sub(a, 50)
  +c = U32.mul(b, 7)
  d = U32.div(c, 13)
  m = U32.mod(c, 13)
  z1 = U32.div(42, 0)
  z2 = U32.mod(42, 0)
  bw = U32.xor(U32.or(U32.and(65295, 4095), 4096), 240)
  sh = U32.add(U32.shln(3, 5n), U32.shrn(1024, 3n))
  nt = U32.and(U32.not(0), 255)
  s1 = U32.show(a) ++ " " ++ U32.show(b) ++ " " ++ U32.show(c) ++ " " ++ U32.show(d) ++ " " ++ U32.show(m)
  s2 = U32.show(z1) ++ " " ++ U32.show(z2) ++ " " ++ U32.show(bw) ++ " " ++ U32.show(sh) ++ " " ++ U32.show(nt)
  IO.print(s1 ++ " " ++ s2)
""",
    "f32_arith": """import Base
def main() -> IO(Unit):
  +x = F32.add(F32.from_u32(3), F32.div(1.0, 2.0))
  +y = F32.mul(x, 2.0)
  z = F32.sqrt(F32.add(F32.mul(3.0, 3.0), F32.mul(4.0, 4.0)))
  +w = F32.abs(F32.neg(7.25))
  fl = F32.to_u32(F32.floor(w))
  ce = F32.to_u32(F32.ceil(w))
  lt = Bool.to_u32(F32.is_lt(x, y))
  s1 = U32.show(F32.to_u32(y)) ++ " " ++ U32.show(F32.to_u32(z))
  s2 = U32.show(fl) ++ " " ++ U32.show(ce) ++ " " ++ U32.show(lt)
  IO.print(s1 ++ " " ++ s2)
""",
    "nat_rec": """import Base
def sum_go(n: Nat, acc: Nat) -> Nat:
  match n:
    case 0n: acc
    case 1n++p: sum_go(p, Nat.add(acc, 1n+p))
def show_dm(+s1: Nat, dm: Nat & Nat) -> IO(Unit):
  (+q, +r) = dm
  c = Cmp.is_eq(Nat.cmp(Nat.add(Nat.mul(q, 97n), r), s1))
  IO.print(Nat.show(s1) ++ " " ++ Nat.show(q) ++ " " ++ Nat.show(r) ++ " " ++ Bool.show(c))
def main() -> IO(Unit):
  +s1 = sum_go(U32.to_nat(10000), 0n)
  show_dm(s1, Nat.divmod(s1, 97n))
""",
    "adt_match": """import Base
type Tree is Data:
  Leaf{v: U32}
  Node{l: Tree, r: Tree}
def mk(d: Nat, +x: U32) -> Tree:
  match d:
    case 0n: Leaf{x}
    case 1n++p: Node{mk(p, U32.mul(x, 2)), mk(p, U32.add(U32.mul(x, 2), 1))}
def tsum(t: Tree) -> U32:
  match t:
    case Leaf{v}: v
    case Node{l, r}: U32.add(tsum(l), tsum(r))
def main() -> IO(Unit):
  s = tsum(mk(8n, 1))
  xs = List.sort(U32, +a => b => U32.is_le(a, b), [9, 3, 7, 1, 5, 2, 8, 4, 6])
  IO.print(U32.show(s) ++ " " ++ List.show(&2, U32, x => U32.show(x), xs))
""",
    "closures_hof": """import Base
def apply_u32(f: U32 -> U32, x: U32) -> U32:
  f(x)
def make_affine(+m: U32, +b: U32) -> U32 -> U32:
  x => U32.add(U32.mul(m, x), b)
def main() -> IO(Unit):
  r1 = apply_u32(make_affine(3, 5), apply_u32(make_affine(3, 5), 4))
  xs = List.map(U32, U32, +x => U32.add(U32.mul(x, x), 1), [1, 2, 3, 4, 5])
  r2 = List.foldl(&2, U32, U32, a => b => U32.add(a, b), xs, 0)
  IO.print(U32.show(r1) ++ " " ++ U32.show(r2))
""",
    "array_u32": """import Base
def unp(-A: Data, -B: Data, -R: Data, p: A & B, k: A -> B -> R) -> R:
  (a, b) = p
  k(a, b)
def fill(n: Nat, +i: U32, a: Array<U32>) -> Array<U32>:
  match n:
    case 0n: a
    case 1n+p: fill(p, U32.add(i, 1), Array.set(U32, a, i, U32.mul(i, i)))
def asum(n: Nat, +i: U32, a: Array<U32>, acc: U32) -> Array<U32> & U32:
  match n:
    case 0n: (a, acc)
    case 1n+p:
      unp(Array<U32>, U32, Array<U32> & U32, Array.get(U32, a, i),
        a2 => v => asum(p, U32.add(i, 1), a2, U32.add(acc, v)))
def fin4(sz: U32, old: U32, total: U32, r: Array<U32> & U32) -> IO(Unit):
  (_, v10) = r
  IO.print(U32.show(sz) ++ " " ++ U32.show(old) ++ " " ++ U32.show(v10) ++ " " ++ U32.show(total))
def fin3(sz: U32, old: U32, r: Array<U32> & U32) -> IO(Unit):
  (a4, total) = r
  fin4(sz, old, total, Array.get(U32, a4, 10))
def fin2(old: U32, r: Array<U32> & U32) -> IO(Unit):
  (a3, sz) = r
  fin3(sz, old, asum(64n, 0, a3, 0))
def fin1(r: Array<U32> & U32) -> IO(Unit):
  (a2, old) = r
  fin2(old, Array.size(U32, a2))
def main() -> IO(Unit):
  a1 = fill(64n, 0, Array.new(U32, 6n, 0))
  fin1(Array.swap(U32, a1, 10, 999))
""",
    "array_f32": """import Base
def unp(-A: Data, -B: Data, -R: Data, p: A & B, k: A -> B -> R) -> R:
  (a, b) = p
  k(a, b)
def fill_f(n: Nat, +i: U32, a: Array<F32>) -> Array<F32>:
  match n:
    case 0n: a
    case 1n+p: fill_f(p, U32.add(i, 1), Array.set(F32, a, i, F32.from_u32(U32.add(i, 1))))
def sum_f(n: Nat, +i: U32, a: Array<F32>, acc: F32) -> F32:
  match n:
    case 0n: acc
    case 1n+p:
      unp(Array<F32>, F32, F32, Array.get(F32, a, i),
        a2 => v => sum_f(p, U32.add(i, 1), a2, F32.add(acc, v)))
def main() -> IO(Unit):
  a0 = fill_f(16n, 0, Array.new(F32, 4n, 0.0))
  tot = sum_f(16n, 0, a0, 0.0)
  IO.print(U32.show(F32.to_u32(tot)))
""",
    "string_io": """import Base
def main() -> IO(Unit):
  +s = String.append("hello", " wasm")
  +r = String.reverse(s)
  eq = String.eq(String.reverse(r), s)
  n = String.length(s)
  IO.print(s ++ "|" ++ r ++ "|" ++ Bool.show(eq) ++ "|" ++ Nat.show(n))
""",
}

BENCHMARKS = [
    ("queens_small", REPO / "bench/runtime/queens/main.bend",
     ("IO.print(U32.show(run!(17n, size(), limit())))", "IO.print(U32.show(run!(10n, 5, 625)))")),
    ("nbody_small", REPO / "bench/runtime/nbody/main.bend",
     ("IO.print(U32.show(run!(sy(), st())))", "IO.print(U32.show(run!(7n, st())))")),
    ("editdist_small", REPO / "bench/runtime/editdist/main.bend",
     ("IO.print(U32.show(batch!(size.big(), 0)))", "IO.print(U32.show(batch!(size.small(), 0)))")),
    ("nbody_full", REPO / "bench/runtime/nbody/main.bend", None),
]

FULL_BENCHMARKS = [
    ("queens", REPO / "bench/runtime/queens/main.bend", REPO / "bench/runtime/queens/main.c"),
    ("nbody", REPO / "bench/runtime/nbody/main.bend", REPO / "bench/runtime/nbody/main.c"),
    ("editdist", REPO / "bench/runtime/editdist/main.bend", REPO / "bench/runtime/editdist/main.c"),
    ("mandelbrot", REPO / "bench/runtime/mandelbrot/main.bend", REPO / "bench/runtime/mandelbrot/main.c"),
    ("tree-bitonic", REPO / "bench/runtime/tree-bitonic/main.bend", REPO / "bench/runtime/tree-bitonic/main.c"),
]


def run_cmd(cmd, timeout=60, env=None):
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, env=env)


def run_c_bench(csrc: Path, work_dir: Path, name: str, timeout: int = 120):
    exe = work_dir / f"c_{name}.exe"
    rc = run_cmd([CC, "-O2", str(csrc), "-lm", "-o", str(exe)], timeout=30)
    if rc.returncode != 0:
        rc = run_cmd([CC, "-O2", "-D__attribute__(x)=", str(csrc), "-lm", "-o", str(exe)], timeout=30)
    if rc.returncode != 0:
        return None, None, f"gcc compile err: {rc.stderr.strip()[:100]}"
    t0 = time.perf_counter()
    rr = run_cmd(["taskset", "-c", CPU_PIN, str(exe)], timeout=timeout)
    ms = (time.perf_counter() - t0) * 1000.0
    if exe.exists():
        exe.unlink()
    return rr, ms, None


def run_selfhost(b5w: Path, work_dir: Path) -> bool:
    print("\n=== MILESTONE 2 TRUE SELF-HOSTING IN WASM (s1.wasm -> s2.wasm == s3.wasm) ===", flush=True)
    s1 = work_dir / "s1.wasm"
    s2 = work_dir / "s2.wasm"
    s3 = work_dir / "s3.wasm"
    t0 = time.perf_counter()
    r1 = run_cmd(["taskset", "-c", CPU_PIN, str(b5w), "-O2", "--manifest", str(MANIFEST), "-o", str(s1)], timeout=120)
    if r1.returncode != 0 or not s1.exists():
        print(f"FAIL  s1.wasm compile err: {r1.stderr.strip()[:160]}", flush=True)
        return False
    s1_ms = (time.perf_counter() - t0) * 1000.0
    env = dict(os.environ, BUN_JSC_maxPerThreadStackUsage="16777216")
    r2 = run_cmd(["taskset", "-c", CPU_PIN, str(BUN), "run", str(RUN_WASM), "--time", str(s1), "--",
                  "-O2", "--manifest", str(MANIFEST), "-o", str(s2)], timeout=180, env=env)
    if r2.returncode != 0 or not s2.exists():
        print(f"FAIL  s1->s2 err: {r2.stderr.strip()[:160]}", flush=True)
        return False
    r3 = run_cmd(["taskset", "-c", CPU_PIN, str(BUN), "run", str(RUN_WASM), "--time", str(s2), "--",
                  "-O2", "--manifest", str(MANIFEST), "-o", str(s3)], timeout=180, env=env)
    if r3.returncode != 0 or not s3.exists():
        print(f"FAIL  s2->s3 err: {r3.stderr.strip()[:160]}", flush=True)
        return False
    h1 = hashlib.sha256(s1.read_bytes()).hexdigest()
    h2 = hashlib.sha256(s2.read_bytes()).hexdigest()
    h3 = hashlib.sha256(s3.read_bytes()).hexdigest()
    ok = (h1 == h2 == h3)
    s2_info = next((ln for ln in r2.stderr.splitlines() if ln.startswith("[wasm]")), "")
    s3_info = next((ln for ln in r3.stderr.splitlines() if ln.startswith("[wasm]")), "")
    status = "PASS" if ok else "FAIL"
    print(f"{status}  s1={s1.stat().st_size//1024}K ({s1_ms:.1f}ms)  s1->s2 {s2_info}  s2->s3 {s3_info}", flush=True)
    print(f"      sha256(s1)={h1}\n      sha256(s2)={h2}\n      sha256(s3)={h3}", flush=True)
    return ok


def run_playground_smoke(b5w: Path, work_dir: Path) -> bool:
    print("\n=== MILESTONE 3 PLAYGROUND VIRTUAL-FS & STRIDE-8 SIMD128 SMOKE TEST ===", flush=True)
    # 1. Stride-8 Array<F32> SIMD128 test (v128.load + i8x16.shuffle + f32x4.* + v128.store)
    arr_src = work_dir / "arr_f32_simd.bend"
    arr_src.write_text("""import Base
def fill_f(n: Nat, +i: U32, a: Array<F32>) -> Array<F32>:
  match n:
    case 0n: a
    case 1n+p: fill_f(p, U32.add(i, 1), Array.set(F32, a, i, F32.from_u32(U32.add(i, 1))))
def map_elem(+i: U32, +k: F32, r: Array<F32> & F32) -> Array<F32>:
  (a2, v) = r
  Array.set(F32, a2, i, F32.add(F32.mul(F32.sqrt(v), k), 1.5))
def map_f(n: Nat, +i: U32, a: Array<F32>, +k: F32) -> Array<F32>:
  match n:
    case 0n: a
    case 1n+p: map_f(p, U32.add(i, 1), map_elem(i, k, Array.get(F32, a, i)), k)
def unp(-A: Data, -B: Data, -R: Data, p: A & B, k: A -> B -> R) -> R:
  (a, b) = p
  k(a, b)
def sum_f(n: Nat, +i: U32, a: Array<F32>, acc: F32) -> F32:
  match n:
    case 0n: acc
    case 1n+p:
      unp(Array<F32>, F32, F32, Array.get(F32, a, i),
        a2 => v => sum_f(p, U32.add(i, 1), a2, F32.add(acc, v)))
def main() -> IO(Unit):
  a0 = fill_f(256n, 0, Array.new(F32, 8n, 0.0))
  a1 = map_f(253n, 1, a0, 2.5)
  tot = sum_f(256n, 0, a1, 0.0)
  IO.print(U32.show(F32.to_u32(F32.mul(tot, 100.0))))
""", encoding="utf-8")
    arr_wasm = work_dir / "arr_f32_simd.wasm"
    rc = run_cmd(["taskset", "-c", CPU_PIN, str(b5w), "-O2", str(arr_src), "-o", str(arr_wasm)], timeout=30)
    if rc.returncode != 0 or not arr_wasm.exists():
        print(f"FAIL  arr_f32_simd compile err: {rc.stderr.strip()[:120]}", flush=True)
        return False
    wb = arr_wasm.read_bytes()
    shuf = sum(1 for i in range(len(wb) - 2) if wb[i] == 0xFD and wb[i + 1] == 0x0D)
    vld = sum(1 for i in range(len(wb) - 2) if wb[i] == 0xFD and wb[i + 1] == 0x00)
    vst = sum(1 for i in range(len(wb) - 2) if wb[i] == 0xFD and wb[i + 1] == 0x0B)
    rw = run_cmd(["taskset", "-c", CPU_PIN, str(BUN), "run", str(RUN_WASM), "--time", str(arr_wasm)], timeout=30)
    arr_ok = (rw.returncode == 0 and rw.stdout.strip() == "765523" and shuf >= 3 and vld >= 2 and vst >= 2)
    print(f"{'PASS' if arr_ok else 'FAIL'}  arr_f32_simd  out={rw.stdout.strip()!r}  shuf={shuf} vld={vld} vst={vst}", flush=True)

    # 2. Headless Bun virtual-FS smoke test executing playground.html's exact JS runtime
    compiler_wasm = work_dir / "s1.wasm"
    if not compiler_wasm.exists():
        r1 = run_cmd(["taskset", "-c", CPU_PIN, str(b5w), "-O2", "--manifest", str(MANIFEST), "-o", str(compiler_wasm)], timeout=120)
        if r1.returncode != 0 or not compiler_wasm.exists():
            print(f"FAIL  playground compiler build err: {r1.stderr.strip()[:120]}", flush=True)
            return False
    html = PLAYGROUND.read_text(encoding="utf-8")
    m_start = html.index('<script id="bend5-runtime-core">') + len('<script id="bend5-runtime-core">')
    m_end = html.index("</script>", m_start)
    core_js = html[m_start:m_end]
    harness = work_dir / "pg_smoke.mjs"
    harness.write_text(core_js + f"""
import {{ readFileSync }} from "node:fs";
const compBytes = new Uint8Array(readFileSync({json.dumps(str(compiler_wasm))}));
const checks = [
  ["Hello World", "Hello from Bend5 WebAssembly! (len=29)", false],
  ["Fibonacci", "fib(35) = 9227465", false],
  ["Queens", "8-Queens solutions = 92", false],
  ["N-Body", "N-Body (16 systems x 300 steps, SIMD128) =", true],
  ["Mandelbrot", "#", false],
];
let pass = 0;
for (const [name, expectSub, needSimd] of checks) {{
  const res = await compileAndRunBend(compBytes, BEND5_EXAMPLES[name], "-O2");
  const ok = res.ok && res.valid && res.stdout.includes(expectSub) && (!needSimd || res.simd128);
  console.log(`${{ok ? "PASS" : "FAIL"}}  playground[${{name}}]  compile=${{res.compileMs.toFixed(1)}}ms  run=${{(res.runMs||0).toFixed(2)}}ms  size=${{res.wasmBytes ? res.wasmBytes.length : 0}}B  simd=${{res.simd128}}  out=${{JSON.stringify((res.stdout||res.stderr).trim().slice(0, 60))}}`);
  if (ok) pass++;
}}
process.exit(pass === checks.length ? 0 : 1);
""", encoding="utf-8")
    env = dict(os.environ, BUN_JSC_maxPerThreadStackUsage="16777216")
    rp = run_cmd(["taskset", "-c", CPU_PIN, str(BUN), "run", str(harness)], timeout=180, env=env)
    for ln in rp.stdout.splitlines():
        print(ln, flush=True)
    if rp.returncode != 0 and rp.stderr.strip():
        print(f"FAIL  playground stderr: {rp.stderr.strip()[:200]}", flush=True)
    pg_ok = (rp.returncode == 0)
    print(f"Playground smoke summary: {'PASS' if pg_ok else 'FAIL'}", flush=True)
    return arr_ok and pg_ok


def build_compiler(work_dir: Path) -> Path:
    obj = work_dir / "bend5_wasm.o"
    exe = work_dir / "bend5_wasm"
    t0 = time.perf_counter()
    r1 = run_cmd(["taskset", "-c", CPU_PIN, str(BEND5K_O2), "-O2", "--manifest", str(MANIFEST), str(obj)], timeout=180)
    if r1.returncode != 0:
        raise RuntimeError(f"bend5_wasm compile failed:\n{r1.stderr}\n{r1.stdout}")
    r2 = run_cmd([CC, "-no-pie", str(obj), str(RT_OBJ), "-pthread", "-lm", "-o", str(exe)], timeout=60)
    if r2.returncode != 0:
        raise RuntimeError(f"bend5_wasm link failed:\n{r2.stderr}")
    dt = time.perf_counter() - t0
    print(f"[build] bend5_wasm built in {dt:.2f}s ({exe.stat().st_size // 1024} KiB)", flush=True)
    return exe


def run_native(src: Path, work_dir: Path, name: str, opt: str = "O2", timeout: int = 30):
    obj = work_dir / f"nat_{name}.o"
    exe = work_dir / f"nat_{name}.exe"
    cmd = ["taskset", "-c", CPU_PIN, str(BEND5K_O2)] + (["-O2"] if opt == "O2" else []) + [str(src), str(obj)]
    rc = run_cmd(cmd, timeout=timeout)
    if rc.returncode != 0:
        return None, None, f"native compile err: {rc.stderr.strip()[:100]}"
    rl = run_cmd([CC, "-no-pie", str(obj), str(RT_OBJ), "-pthread", "-lm", "-o", str(exe)], timeout=timeout)
    if rl.returncode != 0:
        return None, None, f"native link err: {rl.stderr.strip()[:100]}"
    t0 = time.perf_counter()
    rr = run_cmd(["taskset", "-c", CPU_PIN, str(exe)], timeout=timeout)
    ms = (time.perf_counter() - t0) * 1000.0
    for p in (obj, exe):
        if p.exists():
            p.unlink()
    return rr, ms, None


def run_wasm(b5w: Path, src: Path, work_dir: Path, name: str, opt: str = "O2", timeout: int = 30):
    wasm = work_dir / f"w_{name}.wasm"
    cmd = ["taskset", "-c", CPU_PIN, str(b5w)] + (["-O2"] if opt == "O2" else []) + [str(src), "-o", str(wasm)]
    rc = run_cmd(cmd, timeout=timeout)
    if rc.returncode != 0 or not wasm.exists():
        return None, None, 0, f"wasm compile err: {rc.stderr.strip()[:120]}"
    size = wasm.stat().st_size
    t0 = time.perf_counter()
    try:
        rr = run_cmd(["taskset", "-c", CPU_PIN, str(BUN), "run", str(RUN_WASM), "--time", str(wasm)], timeout=timeout)
    except subprocess.TimeoutExpired:
        if wasm.exists():
            wasm.unlink()
        return None, None, size, f"wasm exec timeout>{timeout}s"
    wall_ms = (time.perf_counter() - t0) * 1000.0
    exec_ms = wall_ms
    for line in rr.stderr.splitlines():
        if line.startswith("[wasm] elapsed_ms="):
            try:
                exec_ms = float(line.split("=", 1)[1].split()[0])
            except ValueError:
                pass
    if wasm.exists():
        wasm.unlink()
    return rr, exec_ms, size, None


def main() -> int:
    global CPU_PIN
    ap = argparse.ArgumentParser()
    ap.add_argument("--bend5-wasm", type=Path, default=None, help="Prebuilt bend5_wasm binary")
    ap.add_argument("--opt", choices=("O0", "O2"), default="O2")
    ap.add_argument("--cpu", default="0", help="CPU core to pin via taskset")
    ap.add_argument("--skip-unit", action="store_true")
    ap.add_argument("--skip-qual", action="store_true")
    ap.add_argument("--skip-bench", action="store_true")
    ap.add_argument("--full-bench", action="store_true", help="Run full-size 5-benchmark suite vs bend5k_o2 & gcc -O2")
    ap.add_argument("--selfhost", action="store_true", help="Verify s1.wasm -> s2.wasm == s3.wasm in Bun")
    ap.add_argument("--playground", action="store_true", help="Run Milestone 3 playground virtual-FS & stride-8 SIMD smoke test")
    args = ap.parse_args()
    CPU_PIN = args.cpu

    work_dir = Path(tempfile.mkdtemp(prefix="agy_b5w_test_"))
    try:
        b5w = args.bend5_wasm if args.bend5_wasm else build_compiler(work_dir)

        # 1. Unit tests
        unit_pass = 0
        if not args.skip_unit:
            print(f"\n=== MILESTONE 1 UNIT TESTS ({args.opt}, vs bend5k_o2 native) ===", flush=True)
            for name, code in UNIT_TESTS.items():
                src = work_dir / f"{name}.bend"
                src.write_text(code, encoding="utf-8")
                rn, n_ms, n_err = run_native(src, work_dir, name, args.opt)
                rw, w_ms, w_sz, w_err = run_wasm(b5w, src, work_dir, name, args.opt)
                ok = (
                    n_err is None
                    and w_err is None
                    and rn.returncode == rw.returncode
                    and rn.stdout == rw.stdout
                )
                if ok:
                    unit_pass += 1
                    print(f"PASS  {name:16s}  wasm={w_ms:6.2f}ms ({w_sz//1024:3d}K)  native={n_ms:6.2f}ms  out={rw.stdout.strip()!r}", flush=True)
                else:
                    detail = n_err or w_err or f"rc=({rw.returncode},{rn.returncode}) got={rw.stdout!r} exp={rn.stdout!r} err={rw.stderr!r}"
                    print(f"FAIL  {name:16s}  {detail}", flush=True)
            print(f"Unit summary: {unit_pass}/{len(UNIT_TESTS)} PASS", flush=True)

        # 2. Real benchmarks
        bench_pass = 0
        if not args.skip_bench:
            print(f"\n=== REAL BENCHMARKS ({args.opt}, bit-identical vs bend5k_o2 native) ===", flush=True)
            for name, orig_src, patch in BENCHMARKS:
                if patch is not None:
                    src = work_dir / f"bench_{name}.bend"
                    txt = orig_src.read_text(encoding="utf-8").replace(patch[0], patch[1], 1)
                    src.write_text(txt, encoding="utf-8")
                else:
                    src = orig_src
                rn, n_ms, n_err = run_native(src, work_dir, name, "O2", timeout=60)
                rw, w_ms, w_sz, w_err = run_wasm(b5w, src, work_dir, name, args.opt, timeout=120)
                ok = (
                    n_err is None
                    and w_err is None
                    and rn.returncode == rw.returncode
                    and rn.stdout == rw.stdout
                )
                if ok:
                    bench_pass += 1
                    ratio = w_ms / n_ms if n_ms > 0 else 0.0
                    print(f"PASS  {name:14s}  wasm={w_ms:8.2f}ms ({w_sz//1024:3d}K)  native={n_ms:7.2f}ms  ({ratio:5.2f}x)  out={rw.stdout.strip()!r}", flush=True)
                else:
                    detail = n_err or w_err or f"rc=({rw.returncode},{rn.returncode}) got={rw.stdout!r} exp={rn.stdout!r} err={rw.stderr!r}"
                    print(f"FAIL  {name:14s}  {detail}", flush=True)
            print(f"Bench summary: {bench_pass}/{len(BENCHMARKS)} PASS", flush=True)

        # 3. Qualification subset
        qual_pass = 0
        qual_total = 0
        if not args.skip_qual and CATALOG.exists():
            print(f"\n=== PHASE182 QUALIFICATION CATALOG ({args.opt}) ===", flush=True)
            data = json.loads(CATALOG.read_text(encoding="utf-8"))
            for c in data["cases"]:
                cid = c["id"]
                src = Path("/home/ai/bend2_agy") / c["source"]["file"]
                expect = c["expect"]
                stage = expect["stage"]
                safe = cid.replace("/", "__")
                # Skip file-IO host tests (Wasm sandbox has no host filesystem imports)
                if "file" in cid.lower():
                    continue
                qual_total += 1
                if stage in ("source-admission", "backend-admission"):
                    wasm = work_dir / f"q_{safe}.wasm"
                    rc = run_cmd(["taskset", "-c", CPU_PIN, str(b5w), str(src), "-o", str(wasm)], timeout=20)
                    ok = rc.returncode != 0 and not wasm.exists()
                    if wasm.exists():
                        wasm.unlink()
                    if ok:
                        qual_pass += 1
                        print(f"PASS[reject]  {cid}", flush=True)
                    else:
                        print(f"FAIL[reject]  {cid}  rc={rc.returncode}", flush=True)
                    continue
                rw, w_ms, w_sz, w_err = run_wasm(b5w, src, work_dir, f"q_{safe}", args.opt, timeout=30)
                exp_rc = expect.get("exitCode", 0)
                exp_out = expect.get("stdout", "")
                if w_err is None and rw.returncode == exp_rc and rw.stdout == exp_out:
                    qual_pass += 1
                    print(f"PASS[exec]    {cid:38s} {w_ms:6.2f}ms", flush=True)
                else:
                    detail = w_err or f"rc={rw.returncode}/{exp_rc} got={rw.stdout[:60]!r} exp={exp_out[:60]!r} err={rw.stderr[:80]!r}"
                    print(f"FAIL[exec]    {cid:38s} {detail}", flush=True)
            print(f"Qual summary: {qual_pass}/{qual_total} PASS", flush=True)

        # 4. Optional full-size 5-benchmark suite
        full_ok = True
        if args.full_bench:
            print(f"\n=== FULL-SIZE BENCHMARKS ({args.opt}, Wasm vs bend5k_o2 vs gcc -O2) ===", flush=True)
            full_pass = 0
            for name, src, csrc in FULL_BENCHMARKS:
                rn, n_ms, n_err = run_native(src, work_dir, f"full_{name}", "O2", timeout=120)
                rw, w_ms, w_sz, w_err = run_wasm(b5w, src, work_dir, f"full_{name}", args.opt, timeout=180)
                rc, c_ms, c_err = run_c_bench(csrc, work_dir, f"full_{name}", timeout=120)
                ok = n_err is None and w_err is None and rn.returncode == rw.returncode and rn.stdout == rw.stdout
                if ok:
                    full_pass += 1
                    r_nat = w_ms / n_ms if n_ms > 0 else 0.0
                    c_str = f"gcc_O2={c_ms:8.2f}ms ({w_ms/c_ms:5.2f}x)" if c_err is None and c_ms > 0 else "gcc=N/A"
                    print(f"PASS  {name:14s}  wasm={w_ms:8.2f}ms ({w_sz//1024:3d}K)  native={n_ms:8.2f}ms ({r_nat:5.2f}x)  {c_str}  out={rw.stdout.strip()!r}", flush=True)
                else:
                    detail = n_err or w_err or f"rc=({rw.returncode},{rn.returncode}) got={rw.stdout!r} exp={rn.stdout!r}"
                    print(f"FAIL  {name:14s}  {detail}", flush=True)
            print(f"Full-bench summary: {full_pass}/{len(FULL_BENCHMARKS)} PASS", flush=True)
            full_ok = (full_pass == len(FULL_BENCHMARKS))

        # 5. Optional true self-hosting verification
        sh_ok = True
        if args.selfhost:
            sh_ok = run_selfhost(b5w, work_dir)

        # 6. Optional Milestone 3 playground virtual-FS & stride-8 SIMD smoke test
        pg_ok = True
        if args.playground:
            pg_ok = run_playground_smoke(b5w, work_dir)

        all_ok = (
            (args.skip_unit or unit_pass == len(UNIT_TESTS))
            and (args.skip_bench or bench_pass == len(BENCHMARKS))
            and (args.skip_qual or qual_pass == qual_total)
            and full_ok
            and sh_ok
            and pg_ok
        )
        return 0 if all_ok else 1
    finally:
        shutil.rmtree(work_dir, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
