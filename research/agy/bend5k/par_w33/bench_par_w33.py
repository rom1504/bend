#!/usr/bin/env python3
"""Wave 33 (L33-PURE-BEND-PAR) Pure-Bend Zero-C Multi-Core Benchmark Harness.

Links --par benchmarks with 100% Pure-Bend rt_x64.bend (--zero-c) + ld_x64.bend
(zero C, zero libc, zero libpthread, verified via ldd + readelf -d) and compares
3-run medians against gcc-10 -O2 and gcc-10 -O3 -march=native.
"""
from __future__ import annotations

import json
import os
import statistics
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
OUT_DIR = Path(__file__).resolve().parent
TMP_DIR = Path("/tmp/agy_w33_par_bench")
CC = "/usr/bin/x86_64-linux-gnu-gcc-10"
LD = "ld"
B5K_PAR_O = Path("/tmp/agy_w33/bend5k_par.o")
RT_ZC_O = Path("/tmp/agy_w33/rt_x64_zeroc.o")
LD_X64_SRC = ROOT / "selfhost/bend5k/ld_x64.bend"
BEND5K_O2 = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")

# Reuse par_mandelbrot_4k source from par_w29/bench_par_w29.py
sys.path.insert(0, str(ROOT / "research/agy/bend5k/par_w29"))
from bench_par_w29 import PAR_MANDELBROT_BEND, PAR_MANDELBROT_C  # type: ignore


def run(cmd: list[str], env: dict[str, str] | None = None) -> subprocess.CompletedProcess[str]:
    r = subprocess.run(cmd, capture_output=True, text=True, env=env)
    if r.returncode != 0:
        raise RuntimeError(f"FAIL ({r.returncode}): {' '.join(cmd)}\n{r.stdout}\n{r.stderr}")
    return r


def verify_static(exe: Path) -> None:
    r = subprocess.run(["ldd", str(exe)], capture_output=True, text=True)
    txt = (r.stdout + r.stderr).lower()
    assert "not a dynamic executable" in txt or "statically linked" in txt, txt
    re = subprocess.run(["readelf", "-d", str(exe)], capture_output=True, text=True)
    assert "NEEDED" not in re.stdout, re.stdout


def bench_exe(exe: Path, args: list[str], cpus: str, runs: int = 3) -> tuple[float, list[float], str]:
    base_env = {k: v for k, v in os.environ.items() if k != "BEND_THREADS"}
    times: list[float] = []
    out = ""
    for _ in range(runs):
        t0 = time.perf_counter()
        r = run(["taskset", "-c", cpus, str(exe)] + args, env=base_env)
        dt = time.perf_counter() - t0
        times.append(round(dt, 4))
        out = r.stdout.strip()
    return round(statistics.median(times), 4), times, out


def main() -> int:
    TMP_DIR.mkdir(parents=True, exist_ok=True)

    # Build pure-Bend bend5k_par and ld_x64 (both zero-C!)
    ld_o = TMP_DIR / "ld_x64.o"
    ld_exe = TMP_DIR / "ld_x64"
    run([str(BEND5K_O2), "-O2", str(LD_X64_SRC), str(ld_o)])
    run([LD, "-static", str(ld_o), str(RT_ZC_O), "-o", str(ld_exe)])
    verify_static(ld_exe)

    b5k_par = TMP_DIR / "bend5k_par_zeroc"
    run([str(ld_exe), str(B5K_PAR_O), str(RT_ZC_O), "-o", str(b5k_par)])
    verify_static(b5k_par)

    mb_bend = TMP_DIR / "par_mandelbrot_4k.bend"
    mb_c = TMP_DIR / "par_mandelbrot_4k.c"
    mb_bend.write_text(PAR_MANDELBROT_BEND, encoding="utf-8")
    mb_c.write_text(PAR_MANDELBROT_C, encoding="utf-8")

    benches = [
        ("par_mandelbrot_4k", mb_bend, mb_c, 3),
        ("raytrace", ROOT / "bench/runtime/raytrace/main.bend", ROOT / "bench/runtime/raytrace/main.c", 1),
    ]

    results: dict[str, dict] = {}
    for name, bsrc, csrc, runs in benches:
        gcc_o2 = TMP_DIR / f"{name}_gcc_o2"
        gcc_o3 = TMP_DIR / f"{name}_gcc_o3"
        b5k_o = TMP_DIR / f"{name}_par.o"
        b5k_exe = TMP_DIR / f"{name}_par_zeroc"

        run([CC, "-O2", str(csrc), "-lm", "-o", str(gcc_o2)])
        run([CC, "-O3", "-march=native", str(csrc), "-lm", "-o", str(gcc_o3)])
        run([str(b5k_par), "-O2", "--par", str(bsrc), str(b5k_o)])
        run([str(ld_exe), str(b5k_o), str(RT_ZC_O), "-o", str(b5k_exe)])
        verify_static(b5k_exe)

        t_o2, raw_o2, out_o2 = bench_exe(gcc_o2, [], "4", runs=runs)
        t_o3, raw_o3, out_o3 = bench_exe(gcc_o3, [], "4", runs=runs)
        t_1t, raw_1t, out_1t = bench_exe(b5k_exe, ["--threads", "1"], "4", runs=runs)
        t_2t, raw_2t, out_2t = bench_exe(b5k_exe, ["--threads", "2"], "4,5", runs=runs)
        t_4t, raw_4t, out_4t = bench_exe(b5k_exe, ["--threads", "4"], "4,5,6,7", runs=runs)
        t_8t, raw_8t, out_8t = bench_exe(b5k_exe, ["--threads", "8"], "0-7", runs=runs)

        assert out_o2 == out_o3 == out_1t == out_2t == out_4t == out_8t, (
            f"Checksum mismatch on {name}: o2={out_o2} o3={out_o3} 1t={out_1t} 4t={out_4t}"
        )
        best_t = min(t_4t, t_8t)
        row = {
            "checksum": out_1t,
            "static_zero_c": True,
            "exe_bytes": b5k_exe.stat().st_size,
            "gcc_o2_s": t_o2,
            "gcc_o3_s": t_o3,
            "zeroc_1t_s": t_1t,
            "zeroc_2t_s": t_2t,
            "zeroc_4t_s": t_4t,
            "zeroc_8t_s": t_8t,
            "speedup_4t_vs_1t": round(t_1t / t_4t, 2),
            "speedup_4t_vs_gcc_o2": round(t_o2 / t_4t, 2),
            "speedup_4t_vs_gcc_o3": round(t_o3 / t_4t, 2),
            "speedup_best_vs_gcc_o3": round(t_o3 / best_t, 2),
            "raw": {"gcc_o2": raw_o2, "gcc_o3": raw_o3, "1t": raw_1t, "2t": raw_2t, "4t": raw_4t, "8t": raw_8t},
        }
        results[name] = row
        print(
            f"[{name}] gcc-O2={t_o2}s gcc-O3={t_o3}s | pure-Bend zero-C: "
            f"1T={t_1t}s 2T={t_2t}s 4T={t_4t}s 8T={t_8t}s | "
            f"4T/1T={row['speedup_4t_vs_1t']}x, 4T/O2={row['speedup_4t_vs_gcc_o2']}x, "
            f"best/O3={row['speedup_best_vs_gcc_o3']}x | chk={out_1t} EXACT"
        )

    out_json = OUT_DIR / "par_w33_results.json"
    out_json.write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {out_json}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
