#!/usr/bin/env python3
"""Integration & verification test for bend5k multi-core pthreads parallelism.

Verifies:
  1. selfhost/bend5k/runtime_par.c compiles cleanly with -Wall -Wextra -Werror.
  2. runtime_par.c unit checks: default 1T (budget=0), BEND_THREADS=4, --threads 4,
     nested b5k_par_fork2 and b5k_par_for bit-identical 1T vs 4T.
  3. Applying research/agy/bend5k/par_w29/bend5k_par.patch in an isolated temp copy:
     - Default `bend5k -O2` emits ZERO `b5k_par_*` symbols and links with runtime-agy.o alone.
     - `bend5k -O2 --par` emits `b5k_par_fork2` / `b5k_par_budget`, links with
       runtime_par.o + runtime-agy.o, and produces 100% bit-identical stdout
       across -O2, 1T, BEND_THREADS=4, and --threads 4.
"""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

B5K_DIR = Path(__file__).resolve().parent
REPO_ROOT = B5K_DIR.parents[1]
PAR_RT_SRC = B5K_DIR / "runtime_par.c"
RT_X64_SRC = B5K_DIR / "rt_x64.bend"
LD_X64_SRC = B5K_DIR / "ld_x64.bend"
PAR_PATCH = REPO_ROOT / "research/agy/bend5k/par_w33/bend5k_par_x64.patch"
DEFAULT_BEND5K = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
DEFAULT_RT_AGY = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
CC = "/usr/bin/x86_64-linux-gnu-gcc-10"
LD = "ld"

C_UNIT_HARNESS = r"""
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

typedef uint64_t (*b5k_par_fn)(void *arg);
typedef void (*b5k_par_for_fn)(void *ctx, uint64_t start, uint64_t end);

extern volatile uint64_t b5k_par_budget;
extern int b5k_par_num_threads(void);
extern void b5k_par_fork2(b5k_par_fn fn1, void *a1, b5k_par_fn fn2, void *a2,
                          uint64_t *r1, uint64_t *r2);
extern void b5k_par_for(b5k_par_for_fn fn, void *ctx, uint64_t n, uint64_t grain);

typedef struct { uint64_t lo, hi; } range_t;

static uint64_t sum_range(void *arg) {
    range_t *r = (range_t *)arg;
    uint64_t n = r->hi - r->lo;
    if (n <= 64) {
        uint64_t s = 0;
        for (uint64_t i = r->lo; i < r->hi; ++i) {
            s += (i * 2654435761ULL) ^ (i >> 3);
        }
        return s;
    }
    uint64_t mid = r->lo + (n >> 1);
    range_t a = { r->lo, mid };
    range_t b = { mid, r->hi };
    uint64_t r1 = 0, r2 = 0;
    b5k_par_fork2(sum_range, &a, sum_range, &b, &r1, &r2);
    return r1 + r2;
}

static void fill_slice(void *ctx, uint64_t start, uint64_t end) {
    uint64_t *arr = (uint64_t *)ctx;
    for (uint64_t i = start; i < end; ++i) {
        arr[i] = (i * 11400714819323198485ULL) ^ (i + 17ULL);
    }
}

int main(void) {
    int nt = b5k_par_num_threads();
    uint64_t bud = b5k_par_budget;
    range_t full = { 0, 16384 };
    uint64_t s = sum_range(&full);

    enum { N = 8192 };
    uint64_t *arr = (uint64_t *)calloc(N, sizeof(uint64_t));
    if (!arr) return 2;
    b5k_par_for(fill_slice, arr, N, 64);
    uint64_t xs = 0;
    for (uint64_t i = 0; i < N; ++i) {
        xs ^= arr[i] + i;
    }
    free(arr);

    printf("nt=%d budget_nz=%d fork2=%llu pfor=%llu\n",
           nt, bud > 0 ? 1 : 0, (unsigned long long)s, (unsigned long long)xs);
    return 0;
}
"""

PAR_TEST_BEND = """import Base

def mix(+x: U32) -> U32:
  U32.xor(U32.mul(x, 2654435761), U32.shrn(x, 7n))

def work(n: Nat, +x: U32, acc: U32) -> U32:
  match n:
    case 0n: acc
    case 1n+p: work(p, U32.inc(x), U32.add(acc, mix(x)))

def tree(+d: Nat, +i: U32) -> U32:
  match d:
    case 0n: work(256n, U32.mul(i, 256), 0)
    case 1n+p:
      a b = tree(p, i) tree(p, U32.add(i, U32.shln(1, p)))
      U32.add(a, b)

def main() -> IO(Unit):
  IO.print(U32.show(tree!(10n, 0)))
"""


def run_cmd(cmd: list[str], env: dict[str, str] | None = None, cwd: Path | None = None) -> subprocess.CompletedProcess[str]:
    r = subprocess.run(cmd, capture_output=True, text=True, env=env, cwd=cwd)
    if r.returncode != 0:
        raise RuntimeError(
            f"Command failed (rc={r.returncode}): {' '.join(cmd)}\n"
            f"stdout:\n{r.stdout[:1200]}\nstderr:\n{r.stderr[:1200]}"
        )
    return r


def test_runtime_c(tmp: Path) -> Path:
    par_obj = tmp / "runtime_par.o"
    run_cmd([CC, "-O2", "-Wall", "-Wextra", "-Werror", "-c", str(PAR_RT_SRC), "-o", str(par_obj)])
    print(f"[1/3] runtime_par.c compiled cleanly (-Wall -Wextra -Werror) -> {par_obj.stat().st_size}B")

    harness_c = tmp / "unit_par.c"
    harness_exe = tmp / "unit_par"
    harness_c.write_text(C_UNIT_HARNESS, encoding="utf-8")
    run_cmd([CC, "-O2", "-Wall", "-Wextra", "-Werror", str(harness_c), str(par_obj), "-pthread", "-o", str(harness_exe)])

    base_env = {k: v for k, v in os.environ.items() if k != "BEND_THREADS"}
    r_def = run_cmd([str(harness_exe)], env=base_env).stdout.strip()
    r_1t = run_cmd([str(harness_exe)], env={**base_env, "BEND_THREADS": "1"}).stdout.strip()
    r_4t = run_cmd([str(harness_exe)], env={**base_env, "BEND_THREADS": "4"}).stdout.strip()
    r_cli = run_cmd([str(harness_exe), "--threads", "4"], env=base_env).stdout.strip()
    r_cli_eq = run_cmd([str(harness_exe), "--threads=2"], env=base_env).stdout.strip()

    assert "nt=1 budget_nz=0 " in r_def, f"Expected default 1T budget=0, got: {r_def}"
    assert "nt=1 budget_nz=0 " in r_1t, f"Expected BEND_THREADS=1 budget=0, got: {r_1t}"
    assert "nt=4 budget_nz=1 " in r_4t, f"Expected BEND_THREADS=4 budget>0, got: {r_4t}"
    assert "nt=4 budget_nz=1 " in r_cli, f"Expected --threads 4 budget>0, got: {r_cli}"
    assert "nt=2 budget_nz=1 " in r_cli_eq, f"Expected --threads=2 budget>0, got: {r_cli_eq}"

    def checksums(line: str) -> str:
        return " ".join(line.split()[2:])

    cs_def = checksums(r_def)
    for label, out in [("BEND_THREADS=1", r_1t), ("BEND_THREADS=4", r_4t), ("--threads 4", r_cli), ("--threads=2", r_cli_eq)]:
        assert checksums(out) == cs_def, f"Checksum mismatch on {label}: {out} vs {r_def}"

    print(f"[2/3] runtime_par.c unit tests PASS (1T/2T/4T + --threads bit-identical: {cs_def})")
    return par_obj


def test_patched_compiler(tmp: Path, par_obj: Path, bend5k: Path, rt_agy: Path) -> None:
    work = tmp / "patched_repo"
    dst_b5k = work / "selfhost/bend5k"
    dst_b5k.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(B5K_DIR, dst_b5k)

    # Apply bend5k_par.patch if not already applied in source tree
    x64_txt = (dst_b5k / "x64.bend").read_text(encoding="utf-8")
    if "b5k_par_fork2" not in x64_txt:
        run_cmd(["patch", "-p1", "-i", str(PAR_PATCH)], cwd=work)

    # Build patched bend5k_par compiler via --manifest -O2
    comp_o = tmp / "bend5k_par.o"
    comp_exe = tmp / "bend5k_par"
    run_cmd([str(bend5k), "-O2", "--manifest", str(dst_b5k / "bend5k.manifest"), str(comp_o)])
    run_cmd([CC, "-no-pie", str(comp_o), str(rt_agy), "-pthread", "-lm", "-o", str(comp_exe)])

    prog_bend = tmp / "par_prog.bend"
    prog_bend.write_text(PAR_TEST_BEND, encoding="utf-8")

    # Mode A: default -O2 (MUST NOT reference any b5k_par_* symbol; links with runtime-agy.o alone)
    o2_obj = tmp / "prog_o2.o"
    o2_exe = tmp / "prog_o2"
    run_cmd([str(comp_exe), "-O2", str(prog_bend), str(o2_obj)])
    nm_o2 = run_cmd(["nm", "-u", str(o2_obj)]).stdout
    assert "b5k_par_" not in nm_o2, f"Default -O2 unexpectedly referenced b5k_par_*:\n{nm_o2}"
    run_cmd([CC, "-no-pie", str(o2_obj), str(rt_agy), "-pthread", "-lm", "-o", str(o2_exe)])

    # Mode B: -O2 --par (MUST emit b5k_par_fork2 + b5k_par_budget; links with runtime_par.o + runtime-agy.o)
    par_prog_o = tmp / "prog_par.o"
    par_prog_exe = tmp / "prog_par"
    run_cmd([str(comp_exe), "-O2", "--par", str(prog_bend), str(par_prog_o)])
    nm_par = run_cmd(["nm", "-u", str(par_prog_o)]).stdout
    assert "b5k_par_fork2" in nm_par and "b5k_par_budget" in nm_par, (
        f"-O2 --par did not emit expected b5k_par_* symbols:\n{nm_par}"
    )
    run_cmd([CC, "-no-pie", str(par_prog_o), str(par_obj), str(rt_agy), "-pthread", "-lm", "-o", str(par_prog_exe)])

    base_env = {k: v for k, v in os.environ.items() if k != "BEND_THREADS"}
    out_o2 = run_cmd([str(o2_exe)], env=base_env).stdout.strip()
    out_par_def = run_cmd([str(par_prog_exe)], env=base_env).stdout.strip()
    out_par_1t = run_cmd([str(par_prog_exe)], env={**base_env, "BEND_THREADS": "1"}).stdout.strip()
    out_par_4t = run_cmd([str(par_prog_exe)], env={**base_env, "BEND_THREADS": "4"}).stdout.strip()
    out_par_cli = run_cmd([str(par_prog_exe), "--threads", "4"], env=base_env).stdout.strip()

    for label, out in [
        ("par default(1T)", out_par_def),
        ("par BEND_THREADS=1", out_par_1t),
        ("par BEND_THREADS=4", out_par_4t),
        ("par --threads 4", out_par_cli),
    ]:
        assert out == out_o2, f"Output mismatch for {label}: got {out!r}, expected {out_o2!r}"

    print(f"[3/4] Patched bend5k -O2 vs -O2 --par (C runtime_par.c) PASS (0 par syms in -O2; 1T/4T bit-identical stdout={out_o2!r})")

    # Mode C: 100% Pure-Bend Zero-C (--zero-c rt_x64.bend + ld_x64.bend, zero libc, zero libpthread)
    rt_gen_o = tmp / "rt_x64_gen.o"
    rt_gen_exe = tmp / "rt_x64_gen"
    rt_zc_o = tmp / "rt_x64_zeroc.o"
    run_cmd([str(bend5k), "-O2", str(RT_X64_SRC), str(rt_gen_o)])
    run_cmd([CC, "-no-pie", str(rt_gen_o), str(rt_agy), "-pthread", "-lm", "-o", str(rt_gen_exe)])
    run_cmd([str(rt_gen_exe), "--zero-c", str(rt_zc_o)])

    ld_o = tmp / "ld_x64.o"
    ld_exe = tmp / "ld_x64"
    run_cmd([str(bend5k), "-O2", str(LD_X64_SRC), str(ld_o)])
    run_cmd([LD, "-static", str(ld_o), str(rt_zc_o), "-o", str(ld_exe)])

    zc_par_exe = tmp / "prog_par_zeroc"
    run_cmd([str(ld_exe), str(par_prog_o), str(rt_zc_o), "-o", str(zc_par_exe)])

    r_ldd = subprocess.run(["ldd", str(zc_par_exe)], capture_output=True, text=True)
    ldd_txt = (r_ldd.stdout + r_ldd.stderr).lower()
    assert "not a dynamic executable" in ldd_txt or "statically linked" in ldd_txt, (
        f"Expected static zero-libc binary, ldd said: {ldd_txt}"
    )
    r_elf = subprocess.run(["readelf", "-d", str(zc_par_exe)], capture_output=True, text=True)
    assert "NEEDED" not in r_elf.stdout, f"Unexpected NEEDED in zero-c --par binary:\n{r_elf.stdout}"

    zc_def = run_cmd([str(zc_par_exe)], env=base_env).stdout.strip()
    zc_1t = run_cmd([str(zc_par_exe)], env={**base_env, "BEND_THREADS": "1"}).stdout.strip()
    zc_4t = run_cmd([str(zc_par_exe)], env={**base_env, "BEND_THREADS": "4"}).stdout.strip()
    zc_cli = run_cmd([str(zc_par_exe), "--threads", "4"], env=base_env).stdout.strip()
    zc_cli_eq = run_cmd([str(zc_par_exe), "--threads=2"], env=base_env).stdout.strip()

    for label, out in [
        ("zero-c default(1T)", zc_def),
        ("zero-c BEND_THREADS=1", zc_1t),
        ("zero-c BEND_THREADS=4", zc_4t),
        ("zero-c --threads 4", zc_cli),
        ("zero-c --threads=2", zc_cli_eq),
    ]:
        assert out == out_o2, f"Zero-C output mismatch for {label}: got {out!r}, expected {out_o2!r}"

    print(
        f"[4/4] Pure-Bend --par --zero-c + ld_x64 PASS "
        f"(static 0-libc 0-libpthread; 1T/2T/4T bit-identical stdout={out_o2!r})"
    )


def main() -> int:
    ap = argparse.ArgumentParser(description="Verify bend5k runtime_par.c and --par codegen")
    ap.add_argument("--bend5k", type=Path, default=DEFAULT_BEND5K, help="Bootstrap bend5k binary")
    ap.add_argument("--runtime", type=Path, default=DEFAULT_RT_AGY, help="Path to runtime-agy.o")
    ap.add_argument("--runtime-only", action="store_true", help="Run only runtime_par.c compile + C unit tests")
    ap.add_argument("--keep-tmp", action="store_true", help="Do not delete temporary working directory")
    args = ap.parse_args()

    tmp = Path(tempfile.mkdtemp(prefix="agy_test_par_"))
    try:
        par_obj = test_runtime_c(tmp)
        if not args.runtime_only:
            test_patched_compiler(tmp, par_obj, args.bend5k, args.runtime)
        print("ALL PAR TESTS PASS")
        return 0
    finally:
        if not args.keep_tmp:
            shutil.rmtree(tmp, ignore_errors=True)
        else:
            print(f"[keep-tmp] {tmp}")


if __name__ == "__main__":
    sys.exit(main())
