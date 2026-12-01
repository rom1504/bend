#!/usr/bin/env python3
"""Wave 29 Track 5 (L29-PARALLEL-PTHREADS) Multi-Core Scaling Benchmark Harness.

Compares 3-run medians (CPUs 4-7 for 1T/2T/4T, CPUs 0-7 for 8T):
  - gcc -O2 (1T)
  - gcc -O3 -march=native (1T)
  - bend5k_o2 (1T)
  - bend5k_par (1T, 2T, 4T, 8T)

Verifies 100% bit-identical stdout checksums across all configurations and
writes results to research/agy/bend5k/par_w29/par_w29_results.json.
"""
from __future__ import annotations

import argparse
import json
import os
import statistics
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
PAR_DIR = Path(__file__).resolve().parent
TMP_DIR = Path("/tmp/agy_par_w29_bench")

BEND5K_O2 = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RT_AGY = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
TRAIN_DIR = ROOT / "research/agy/bend5k/external_c_train_w25"
PB_INC = f"-I{TRAIN_DIR / 'vendor/PolyBenchC-4.2.1/utilities'}"

# --- Pure-scalar 4096x4096 Mandelbrot (100% parallel pass, exact fixed-point math) ---
PAR_MANDELBROT_BEND = """import Base

def b2u(b: Bool) -> U32:
  match b:
    case False{}: 0
    case True{}: 1

def sel.go(x: U32, y: U32, z: Bool) -> U32:
  match z:
    case True{}: x
    case False{}: y

def sel(t: U32, x: U32, y: U32) -> U32:
  sel.go(x, y, U32.is_zero(t))

def asr8(+v: U32) -> U32:
  U32.or(U32.shrn(v, 8n), sel(U32.shrn(v, 31n), 0, 4278190080))

def mit(n: Nat, +cr: U32, +ci: U32, +zr: U32, +zi: U32, esc: U32, it: U32) -> U32:
  match n:
    case 0n: it
    case 1n+p:
      +r2 = asr8(U32.mul(zr, zr))
      +i2 = asr8(U32.mul(zi, zi))
      +e2 = U32.or(esc, b2u(U32.is_gt(U32.add(r2, i2), 1024)))
      nzr = U32.add(U32.sub(r2, i2), cr)
      nzi = U32.add(asr8(U32.mul(2, U32.mul(zr, zi))), ci)
      sr = sel(e2, nzr, zr)
      si = sel(e2, nzi, zi)
      mit(p, cr, ci, sr, si, e2, U32.add(it, b2u(U32.is_zero(e2))))

def pix(+id: U32, tn: Nat) -> U32:
  cr = U32.sub(U32.div(U32.mul(U32.and(id, 4095), 768), 4096), 512)
  ci = U32.sub(U32.div(U32.mul(U32.shrn(id, 12n), 768), 4096), 384)
  +it = mit(tn, cr, ci, 0, 0, 0, 0)
  U32.add(U32.mul(it, U32.inc(U32.mul(id, 2654435761))), it)

def rcol(+d: Nat, +i: U32, +tn: Nat) -> U32:
  match d:
    case 0n: pix(i, tn)
    case 1n+p:
      a b = rcol(p, i, tn) rcol(p, U32.add(i, U32.shln(1, p)), tn)
      U32.add(a, b)

def main() -> IO(Unit):
  IO.print(U32.show(rcol!(24n, 0, 51n)))
"""

PAR_MANDELBROT_C = """#include <stdint.h>
#include <stdio.h>

static inline uint32_t asr8(uint32_t v) {
    return (v >> 8) | ((v >> 31) ? 4278190080u : 0u);
}

static uint32_t mit(uint32_t n, uint32_t cr, uint32_t ci) {
    uint32_t zr = 0, zi = 0, esc = 0, it = 0;
    for (uint32_t k = 0; k < n; ++k) {
        uint32_t r2 = asr8(zr * zr);
        uint32_t i2 = asr8(zi * zi);
        uint32_t e2 = esc | (((r2 + i2) > 1024u) ? 1u : 0u);
        uint32_t nzr = (r2 - i2) + cr;
        uint32_t nzi = asr8(2u * (zr * zi)) + ci;
        zr = (e2 == 0u) ? nzr : zr;
        zi = (e2 == 0u) ? nzi : zi;
        esc = e2;
        it += (e2 == 0u) ? 1u : 0u;
    }
    return it;
}

static uint32_t pix(uint32_t id, uint32_t tn) {
    uint32_t cr = (((id & 4095u) * 768u) / 4096u) - 512u;
    uint32_t ci = (((id >> 12) * 768u) / 4096u) - 384u;
    uint32_t it = mit(tn, cr, ci);
    return it * (id * 2654435761u + 1u) + it;
}

static uint32_t rcol(uint32_t d, uint32_t i, uint32_t tn) {
    if (d == 0) return pix(i, tn);
    uint32_t p = d - 1;
    uint32_t a = rcol(p, i, tn);
    uint32_t b = rcol(p, i + (1u << p), tn);
    return a + b;
}

int main(void) {
    printf("%u\\n", rcol(24u, 0u, 51u));
    return 0;
}
"""

# --- Disjoint-row 256x256 F32 GEMM (Array<F32>, 3 rounds, b5k_par_for) ---
PAR_GEMM_BEND = """import Base

type GemmSt is Type:
  GS{a: Array<F32>, b: Array<F32>, c: Array<F32>}

type DotSt is Type:
  DS{a: Array<F32>, b: Array<F32>, +sum: F32}

type ChkSt is Type:
  CK{c: Array<F32>, +acc: U32}

def fdiv(+n: U32, +d: U32) -> F32:
  F32.div(U32.to_f32(n), U32.to_f32(d))

def init_a_row(+rem: Nat, +i: U32, +j: U32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n: a
    case 1n+p:
      +v = fdiv(U32.and(U32.inc(U32.mul(i, j)), 63), 64)
      init_a_row(p, i, U32.inc(j), Array.set(F32, a, U32.add(U32.shln(i, 8n), j), v))

def init_a(+rem: Nat, +i: U32, a: Array<F32>) -> Array<F32>:
  match rem:
    case 0n: a
    case 1n+p: init_a(p, U32.inc(i), init_a_row(256n, i, 0, a))

def init_b_row(+rem: Nat, +i: U32, +j: U32, b: Array<F32>) -> Array<F32>:
  match rem:
    case 0n: b
    case 1n+p:
      +v = fdiv(U32.and(U32.mul(i, U32.add(j, 3)), 63), 64)
      init_b_row(p, i, U32.inc(j), Array.set(F32, b, U32.add(U32.shln(i, 8n), j), v))

def init_b(+rem: Nat, +i: U32, b: Array<F32>) -> Array<F32>:
  match rem:
    case 0n: b
    case 1n+p: init_b(p, U32.inc(i), init_b_row(256n, i, 0, b))

def gemm_k_s2(+aik: F32, +sum: F32, a: Array<F32>, r: Array<F32> & F32) -> DotSt:
  (b, +bkj) = r
  DS{a, b, F32.add(sum, F32.mul(aik, bkj))}

def gemm_k_s1(+k: U32, +j: U32, +sum: F32, r: Array<F32> & F32, b: Array<F32>) -> DotSt:
  (a, +aik) = r
  gemm_k_s2(aik, sum, a, Array.get(F32, b, U32.add(U32.shln(k, 8n), j)))

def gemm_k_loop(+rem: Nat, +ibase: U32, +j: U32, +k: U32, dt: DotSt) -> DotSt:
  match rem:
    case 0n: dt
    case 1n+p:
      DS{a, b, +sum} = dt
      gemm_k_loop(p, ibase, j, U32.inc(k), gemm_k_s1(k, j, sum, Array.get(F32, a, U32.add(ibase, k)), b))

def gemm_j_pack(+idx: U32, c: Array<F32>, dt: DotSt) -> GemmSt:
  DS{a, b, +sum} = dt
  GS{a, b, Array.set(F32, c, idx, sum)}

def gemm_j_loop(+rem: Nat, +ibase: U32, +j: U32, +z: F32, st: GemmSt) -> GemmSt:
  match rem:
    case 0n: st
    case 1n+p:
      GS{a, b, c} = st
      gemm_j_loop(p, ibase, U32.inc(j), z, gemm_j_pack(U32.add(ibase, j), c, gemm_k_loop(256n, ibase, j, 0, DS{a, b, z})))

def gemm_i_loop(+rem: Nat, +i: U32, +z: F32, st: GemmSt) -> GemmSt:
  match rem:
    case 0n: st
    case 1n+p:
      gemm_i_loop(p, U32.inc(i), z, gemm_j_loop(256n, U32.shln(i, 8n), 0, z, st))

def chk_step(+acc: U32, r: Array<F32> & F32) -> ChkSt:
  (c, +v) = r
  CK{c, U32.xor(U32.mul(acc, 16777619), F32.bits(v))}

def chk_loop(+rem: Nat, +i: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n: ck
    case 1n+p:
      CK{c, +acc} = ck
      chk_loop(p, U32.inc(i), chk_step(acc, Array.get(F32, c, U32.add(U32.shln(i, 8n), i))))

def run_fin(st: GemmSt, +acc: U32) -> U32:
  GS{a, b, c} = st
  CK{_, +res} = chk_loop(256n, 0, CK{c, acc})
  res

def run_rounds(+rem: Nat, +z: F32, st: GemmSt, +acc: U32) -> U32:
  match rem:
    case 0n: run_fin(st, acc)
    case 1n+p:
      GS{a, b, c} = gemm_i_loop(256n, 0, z, st)
      CK{c2, +acc2} = chk_loop(256n, 0, CK{c, acc})
      run_rounds(p, z, GS{a, b, c2}, acc2)

def main() -> U32:
  +z = U32.to_f32(0)
  a = init_a(256n, 0, Array.new(F32, 16n, z))
  b = init_b(256n, 0, Array.new(F32, 16n, z))
  c = Array.new(F32, 16n, z)
  run_rounds(16n, z, GS{a, b, c}, 2166136261)
"""

PAR_GEMM_C = """#include <stdint.h>
#include <stdio.h>
#include <string.h>

static float A[256 * 256];
static float B[256 * 256];
static float C[256 * 256];

static uint32_t f32_bits(float v) {
    uint32_t u;
    memcpy(&u, &v, 4);
    return u;
}

int main(void) {
    for (uint32_t i = 0; i < 256; ++i) {
        for (uint32_t j = 0; j < 256; ++j) {
            A[(i << 8) + j] = (float)(((i * j + 1u) & 63u)) / 64.0f;
            B[(i << 8) + j] = (float)(((i * (j + 3u)) & 63u)) / 64.0f;
            C[(i << 8) + j] = 0.0f;
        }
    }
    uint32_t acc = 2166136261u;
    for (int r = 0; r < 16; ++r) {
        for (uint32_t i = 0; i < 256; ++i) {
            uint32_t ib = i << 8;
            for (uint32_t j = 0; j < 256; ++j) {
                float sum = 0.0f;
                for (uint32_t k = 0; k < 256; ++k) {
                    sum += A[ib + k] * B[(k << 8) + j];
                }
                C[ib + j] = sum;
            }
        }
        for (uint32_t i = 0; i < 256; ++i) {
            acc = (acc * 16777619u) ^ f32_bits(C[(i << 8) + i]);
        }
    }
    for (uint32_t i = 0; i < 256; ++i) {
        acc = (acc * 16777619u) ^ f32_bits(C[(i << 8) + i]);
    }
    printf("%u\\n", acc);
    return 0;
}
"""


def run_timed(cmd: list[str], env: dict[str, str], runs: int) -> dict:
    walls = []
    users = []
    out_val = None
    for _ in range(runs):
        t0 = time.perf_counter()
        p = subprocess.Popen(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        _, status, ru = os.wait4(p.pid, 0)
        dt = time.perf_counter() - t0
        raw_out = p.stdout.read().strip()
        out = raw_out.split()[0] if raw_out else ""
        err = p.stderr.read().strip()
        rc = os.waitstatus_to_exitcode(status)
        if rc != 0:
            raise RuntimeError(f"Command {cmd} failed (rc={rc}): {err}")
        if out_val is None:
            out_val = out
        elif out != out_val:
            raise RuntimeError(f"Non-deterministic output for {cmd}: {out_val!r} vs {out!r}")
        walls.append(dt)
        users.append(ru.ru_utime)
    med_w = statistics.median(walls)
    med_u = statistics.median(users)
    return {
        "median_s": round(med_w, 4),
        "runs_s": [round(x, 4) for x in walls],
        "user_s": round(med_u, 4),
        "eff_cores": round(med_u / med_w, 2) if med_w > 0 else 0.0,
        "stdout": out_val,
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bend5k-par", type=Path, default=Path("/tmp/b5k_par_w29/bend5k_par"))
    ap.add_argument("--tmp-dir", type=Path, default=TMP_DIR)
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--out", type=Path, default=PAR_DIR / "par_w29_results.json")
    args = ap.parse_args()

    tmp_dir = args.tmp_dir
    tmp_dir.mkdir(parents=True, exist_ok=True)
    rt_par_o = tmp_dir / "runtime_par.o"
    subprocess.run(
        ["gcc", "-O2", "-Wall", "-Wextra", "-Werror", "-c", str(PAR_DIR / "runtime_par.c"), "-o", str(rt_par_o)],
        check=True,
    )

    pm_bend = tmp_dir / "par_mandelbrot_4k.bend"
    pm_c = tmp_dir / "par_mandelbrot_4k.c"
    pm_bend.write_text(PAR_MANDELBROT_BEND, encoding="utf-8")
    pm_c.write_text(PAR_MANDELBROT_C, encoding="utf-8")

    pg_bend = tmp_dir / "par_gemm_256.bend"
    pg_c = tmp_dir / "par_gemm_256.c"
    pg_bend.write_text(PAR_GEMM_BEND, encoding="utf-8")
    pg_c.write_text(PAR_GEMM_C, encoding="utf-8")

    benches = [
        {
            "name": "raytrace",
            "kind": "unmodified_upstream",
            "pattern": "b5k_par_fork2",
            "bend": ROOT / "bench/runtime/raytrace/main.bend",
            "c_srcs": [ROOT / "bench/runtime/raytrace/main.c"],
            "c_flags": ["-lm"],
        },
        {
            "name": "mandelbrot",
            "kind": "unmodified_upstream",
            "pattern": "b5k_par_fork2",
            "bend": ROOT / "bench/runtime/mandelbrot/main.bend",
            "c_srcs": [ROOT / "bench/runtime/mandelbrot/main.c"],
            "c_flags": ["-lm"],
        },
        {
            "name": "s2_polybench_2mm",
            "kind": "unmodified_train",
            "pattern": "b5k_par_for",
            "bend": TRAIN_DIR / "bend/s2_polybench_2mm.bend",
            "c_srcs": [
                TRAIN_DIR / "vendor/harnesses/h_s2_polybench_2mm.c",
                TRAIN_DIR / "vendor/PolyBenchC-4.2.1/utilities/polybench.c",
            ],
            "c_flags": [PB_INC, "-lm"],
        },
        {
            "name": "s3_polybench_syr2k",
            "kind": "unmodified_train",
            "pattern": "b5k_par_for",
            "bend": TRAIN_DIR / "bend/s3_polybench_syr2k.bend",
            "c_srcs": [
                TRAIN_DIR / "vendor/harnesses/h_s3_polybench_syr2k.c",
                TRAIN_DIR / "vendor/PolyBenchC-4.2.1/utilities/polybench.c",
            ],
            "c_flags": [PB_INC, "-lm"],
        },
        {
            "name": "par_mandelbrot_4k",
            "kind": "full_parallel_proof",
            "pattern": "b5k_par_fork2",
            "bend": pm_bend,
            "c_srcs": [pm_c],
            "c_flags": ["-lm"],
        },
        {
            "name": "par_gemm_256",
            "kind": "full_parallel_proof",
            "pattern": "b5k_par_for",
            "bend": pg_bend,
            "c_srcs": [pg_c],
            "c_flags": ["-lm"],
        },
    ]

    results = []
    for b in benches:
        name = b["name"]
        print(f"\n=== [{name}] ({b['kind']}, {b['pattern']}) ===", flush=True)
        c_o2 = tmp_dir / f"{name}_c_o2"
        c_o3 = tmp_dir / f"{name}_c_o3"
        b5k_o = tmp_dir / f"{name}_b5k.o"
        b5k_exe = tmp_dir / f"{name}_b5k"
        par_o = tmp_dir / f"{name}_par.o"
        par_exe = tmp_dir / f"{name}_par"

        subprocess.run(["gcc", "-O2"] + [str(s) for s in b["c_srcs"]] + b["c_flags"] + ["-o", str(c_o2)], check=True)
        subprocess.run(
            ["gcc", "-O3", "-march=native"] + [str(s) for s in b["c_srcs"]] + b["c_flags"] + ["-o", str(c_o3)],
            check=True,
        )
        subprocess.run([str(BEND5K_O2), "-O2", str(b["bend"]), "-o", str(b5k_o)], check=True)
        subprocess.run(["gcc", "-O2", "-no-pie", str(b5k_o), str(RT_AGY), "-pthread", "-lm", "-o", str(b5k_exe)], check=True)

        subprocess.run([str(args.bend5k_par), "-O2", str(b["bend"]), "-o", str(par_o)], check=True)
        nm_out = subprocess.check_output(["nm", str(par_o)], text=True)
        par_syms = sorted({l.split()[-1] for l in nm_out.splitlines() if "$par." in l or "pseq." in l or "b5k_par_" in l})
        subprocess.run(
            ["gcc", "-O2", "-no-pie", str(par_o), str(rt_par_o), str(RT_AGY), "-pthread", "-lm", "-o", str(par_exe)],
            check=True,
        )

        base_env = dict(os.environ)
        r_co2 = run_timed(["taskset", "-c", "4", str(c_o2)], base_env, args.runs)
        r_co3 = run_timed(["taskset", "-c", "4", str(c_o3)], base_env, args.runs)
        r_b5k = run_timed(["taskset", "-c", "4", str(b5k_exe)], base_env, args.runs)
        r_1t = run_timed(["taskset", "-c", "4", str(par_exe)], dict(base_env, BEND_THREADS="1"), args.runs)
        r_2t = run_timed(["taskset", "-c", "4-7", str(par_exe)], dict(base_env, BEND_THREADS="2"), args.runs)
        r_4t = run_timed(["taskset", "-c", "4-7", str(par_exe)], dict(base_env, BEND_THREADS="4"), args.runs)
        r_8t = run_timed(["taskset", "-c", "0-7", str(par_exe)], dict(base_env, BEND_THREADS="8"), args.runs)

        outs = {
            "gcc_o2": r_co2["stdout"],
            "gcc_o3": r_co3["stdout"],
            "bend5k_o2": r_b5k["stdout"],
            "par_1t": r_1t["stdout"],
            "par_2t": r_2t["stdout"],
            "par_4t": r_4t["stdout"],
            "par_8t": r_8t["stdout"],
        }
        bit_exact = len(set(outs.values())) == 1
        if not bit_exact:
            raise RuntimeError(f"Checksum mismatch in {name}: {outs}")

        sp_4t_vs_1t = round(r_1t["median_s"] / r_4t["median_s"], 2) if r_4t["median_s"] > 0 else 0.0
        sp_4t_vs_o3 = round(r_co3["median_s"] / r_4t["median_s"], 2) if r_4t["median_s"] > 0 else 0.0
        sp_8t_vs_o3 = round(r_co3["median_s"] / r_8t["median_s"], 2) if r_8t["median_s"] > 0 else 0.0

        row = {
            "name": name,
            "kind": b["kind"],
            "pattern": b["pattern"],
            "par_syms": par_syms,
            "checksum": r_co3["stdout"],
            "bit_identical": bit_exact,
            "gcc_o2": r_co2,
            "gcc_o3": r_co3,
            "bend5k_o2": r_b5k,
            "par_1t": r_1t,
            "par_2t": r_2t,
            "par_4t": r_4t,
            "par_8t": r_8t,
            "speedup_4t_vs_1t": sp_4t_vs_1t,
            "speedup_4t_vs_gcc_o3": sp_4t_vs_o3,
            "speedup_8t_vs_gcc_o3": sp_8t_vs_o3,
        }
        results.append(row)
        print(
            f"  gcc-O2={r_co2['median_s']:.3f}s gcc-O3={r_co3['median_s']:.3f}s "
            f"b5k={r_b5k['median_s']:.3f}s | par 1T={r_1t['median_s']:.3f}s "
            f"2T={r_2t['median_s']:.3f}s 4T={r_4t['median_s']:.3f}s ({sp_4t_vs_1t:.2f}x 1T, {sp_4t_vs_o3:.2f}x O3) "
            f"8T={r_8t['median_s']:.3f}s ({sp_8t_vs_o3:.2f}x O3) | ck={r_co3['stdout']} EXACT",
            flush=True,
        )

    payload = {
        "cpu": "Intel Xeon E3-1245 V2 @ 3.40GHz (4C/8T)",
        "runs_per_cfg": args.runs,
        "pin_1t_2t_4t": "CPUs 4-7 (4 physical cores)",
        "pin_8t": "CPUs 0-7 (4C/8T)",
        "results": results,
    }
    args.out.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
    print(f"\nWrote {args.out}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
