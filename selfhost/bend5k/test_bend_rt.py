#!/usr/bin/env python3
"""End-to-end build, qualification, self-hosting, and benchmark harness
for the pure-Bend-emitted x86-64 runtime in BOTH modes:
  - Zero-C static mode: rt_x64_zeroc.o linked via `ld -static` (0 C, 0 libc, 0 libm)
  - Portable libc mode: rt_x64.o + rt_os_shim.o linked via gcc
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
import shutil
import statistics
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path("/home/ai/bend2_agy")
B5K_DIR = Path(__file__).resolve().parent
RT_BEND = B5K_DIR / "rt_x64.bend"
RT_SHIM = B5K_DIR / "rt_os_shim.c"
MANIFEST = B5K_DIR / "bend5k.manifest"
CATALOG = ROOT / "selfhost/tests/phase182/qualification-catalog.json"
LOCKED_BUN = ROOT / "research/agy/locked_bun.sh"
LOCKED_NATIVE = ROOT / "research/agy/locked_native.sh"
BEND5K_O2 = ROOT / "selfhost/build/agy/bend5k/bend5k_o2"
RT_AGY_OBJ = ROOT / "selfhost/build/agy/unified/runtime-agy.o"
CC = "/usr/bin/x86_64-linux-gnu-gcc-10"
LD = "ld"
CPU = "1"
WORK_DIR = Path("/tmp/agy_zc_work")
BENCHMARKS = ("queens", "nbody", "mandelbrot", "tree-bitonic", "editdist")


def sha256_file(p: Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def run_locked_native(cmd: list[str], vmem_kb: int = 16777216, timeout_s: int = 120) -> subprocess.CompletedProcess:
    env = os.environ.copy()
    env["AGY_NATIVE_VMEM_KB"] = str(vmem_kb)
    env["AGY_NATIVE_TIMEOUT"] = str(timeout_s)
    return subprocess.run(
        ["bash", str(LOCKED_NATIVE)] + cmd,
        capture_output=True,
        text=True,
        env=env,
    )


def link_target(obj: Path, rt_o: Path, shim_o: Path | None, exe: Path) -> subprocess.CompletedProcess:
    if shim_o is None:
        return subprocess.run(
            [LD, "-static", str(obj), str(rt_o), "-o", str(exe)],
            capture_output=True, text=True,
        )
    return subprocess.run(
        [CC, "-no-pie", str(obj), str(rt_o), str(shim_o), "-lm", "-o", str(exe)],
        capture_output=True, text=True,
    )


def verify_static_zero_libc(exe: Path) -> None:
    r_ldd = subprocess.run(["ldd", str(exe)], capture_output=True, text=True)
    combined = (r_ldd.stdout + r_ldd.stderr).lower()
    assert "not a dynamic executable" in combined or "statically linked" in combined, (
        f"ldd failed static check for {exe}: {r_ldd.stdout} {r_ldd.stderr}"
    )
    r_elf = subprocess.run(["readelf", "-d", str(exe)], capture_output=True, text=True)
    assert "NEEDED" not in r_elf.stdout, f"Found NEEDED in {exe}:\n{r_elf.stdout}"


def gate_hygiene() -> dict:
    bend_lines = RT_BEND.read_text(encoding="utf-8").splitlines()
    shim_lines = RT_SHIM.read_text(encoding="utf-8").splitlines()
    unsafe_cnt = sum(1 for ln in bend_lines if "@unsafe" in ln)
    long_lines = [i + 1 for i, ln in enumerate(bend_lines) if len(ln) > 120]
    assert unsafe_cnt == 0, f"Found {unsafe_cnt} @unsafe in rt_x64.bend"
    assert not long_lines, f"Lines > 120 chars in rt_x64.bend: {long_lines[:5]}"
    assert len(shim_lines) < 200, f"rt_os_shim.c has {len(shim_lines)} LOC (>= 200)"
    res = {
        "rt_x64_loc": len(bend_lines),
        "rt_x64_unsafe": unsafe_cnt,
        "rt_x64_long_lines": len(long_lines),
        "rt_os_shim_loc": len(shim_lines),
    }
    print(f"[HYGIENE] PASS: rt_x64.bend={len(bend_lines)} LOC (0 @unsafe, 0 >120), rt_os_shim.c={len(shim_lines)} LOC")
    return res


def gate_bend2_check() -> float:
    t0 = time.perf_counter()
    r = subprocess.run(
        ["bash", str(LOCKED_BUN), "--check-only", str(RT_BEND)],
        capture_output=True,
        text=True,
    )
    dt = time.perf_counter() - t0
    if r.returncode != 0 or "ALL PROOFS CHECK" not in r.stdout:
        raise RuntimeError(f"bend2 --check-only failed:\n{r.stdout}\n{r.stderr}")
    print(f"[BEND2 CHECK] PASS: ALL PROOFS CHECK ({dt:.2f}s)")
    return dt


def build_runtimes(work: Path) -> tuple[Path, Path, Path, dict]:
    work.mkdir(parents=True, exist_ok=True)
    shim_o = work / "rt_os_shim.o"
    r = subprocess.run(
        [CC, "-O2", "-Wall", "-Wextra", "-Werror", "-c", str(RT_SHIM), "-o", str(shim_o)],
        capture_output=True, text=True,
    )
    if r.returncode != 0:
        raise RuntimeError(f"rt_os_shim.c build failed:\n{r.stderr}")

    gen_o = work / "rt_x64_gen.o"
    gen_ref = work / "rt_x64_gen_ref"
    rt_port_o = work / "rt_x64.o"
    rt_zc_o = work / "rt_x64_zeroc.o"
    gen_zc = work / "rt_x64_gen_zc"
    rt_zc_boot_o = work / "rt_x64_zeroc_boot.o"

    t0 = time.perf_counter()
    rc = run_locked_native([str(BEND5K_O2), "-O2", str(RT_BEND), str(gen_o)])
    if rc.returncode != 0 or not gen_o.exists():
        raise RuntimeError(f"bend5k_o2 compile rt_x64.bend failed:\n{rc.stdout}\n{rc.stderr}")
    rl = subprocess.run(
        [CC, "-no-pie", str(gen_o), str(RT_AGY_OBJ), "-pthread", "-lm", "-o", str(gen_ref)],
        capture_output=True, text=True,
    )
    if rl.returncode != 0:
        raise RuntimeError(f"link rt_x64_gen_ref failed:\n{rl.stderr}")

    rg1 = run_locked_native([str(gen_ref), str(rt_port_o)])
    if rg1.returncode != 0 or not rt_port_o.exists():
        raise RuntimeError(f"rt_x64_gen portable run failed:\n{rg1.stdout}\n{rg1.stderr}")
    rg2 = run_locked_native([str(gen_ref), "--zero-c", str(rt_zc_o)])
    if rg2.returncode != 0 or not rt_zc_o.exists():
        raise RuntimeError(f"rt_x64_gen --zero-c run failed:\n{rg2.stdout}\n{rg2.stderr}")

    # Zero-C self-bootstrap: link rt_x64_gen ONLY with rt_x64_zeroc.o via `ld -static`
    rlz = link_target(gen_o, rt_zc_o, None, gen_zc)
    if rlz.returncode != 0:
        raise RuntimeError(f"ld -static rt_x64_gen_zc failed:\n{rlz.stderr}")
    verify_static_zero_libc(gen_zc)

    rgb = run_locked_native([str(gen_zc), "--zero-c", str(rt_zc_boot_o)], vmem_kb=2097152)
    if rgb.returncode != 0 or not rt_zc_boot_o.exists():
        raise RuntimeError(f"rt_x64_gen_zc self-bootstrap failed:\n{rgb.stdout}\n{rgb.stderr}")
    h_zc1, h_zc2 = sha256_file(rt_zc_o), sha256_file(rt_zc_boot_o)
    assert h_zc1 == h_zc2, f"Zero-C self-bootstrap mismatch: {h_zc1} != {h_zc2}"
    dt = time.perf_counter() - t0
    info = {
        "rt_x64_o_bytes": rt_port_o.stat().st_size,
        "rt_os_shim_o_bytes": shim_o.stat().st_size,
        "rt_x64_zeroc_o_bytes": rt_zc_o.stat().st_size,
        "rt_x64_gen_zc_bytes": gen_zc.stat().st_size,
        "rt_x64_zeroc_sha256": h_zc1,
        "zeroc_self_bootstrap": True,
        "build_s": round(dt, 2),
    }
    print(
        f"[BUILD RT] PASS: rt_x64.o={rt_port_o.stat().st_size} B, "
        f"rt_os_shim.o={shim_o.stat().st_size} B, "
        f"rt_x64_zeroc.o={rt_zc_o.stat().st_size} B, "
        f"self-bootstrap=BIT-IDENTICAL ({dt:.2f}s)"
    )
    print(f"  sha256(rt_x64_zeroc.o) = {h_zc1}")
    return rt_zc_o, rt_port_o, shim_o, info


def gate_qualification(tag: str, rt_o: Path, shim_o: Path | None, work: Path, opt: str) -> tuple[int, int, list[dict]]:
    cat = json.loads(CATALOG.read_text(encoding="utf-8"))
    cases = cat["cases"]
    passed = 0
    fails: list[dict] = []
    qdir = work / f"qual_{tag}_{opt}"
    qdir.mkdir(parents=True, exist_ok=True)
    checked_static = False
    for case in cases:
        cid = case["id"]
        src = ROOT / case["source"]["file"]
        expect = case["expect"]
        stage = expect["stage"]
        safe = cid.replace("/", "__")
        obj = qdir / f"{safe}.o"
        exe_new = qdir / f"{safe}_new"
        exe_ref = qdir / f"{safe}_ref"
        for p in (obj, exe_new, exe_ref):
            p.unlink(missing_ok=True)

        cmd = [str(BEND5K_O2)] + (["-O2"] if opt == "O2" else []) + [str(src), str(obj)]
        rcmp = run_locked_native(cmd, timeout_s=30)
        if stage in ("source-admission", "backend-admission"):
            if rcmp.returncode != 0 and not obj.exists():
                passed += 1
            else:
                fails.append({"id": cid, "err": f"expected reject, rc={rcmp.returncode}"})
            continue
        if rcmp.returncode != 0 or not obj.exists():
            fails.append({"id": cid, "err": f"compile fail: {(rcmp.stderr or rcmp.stdout)[:120]}"})
            continue

        rln = link_target(obj, rt_o, shim_o, exe_new)
        if rln.returncode != 0:
            fails.append({"id": cid, "err": f"link new fail: {rln.stderr[:160]}"})
            continue
        if shim_o is None and not checked_static:
            verify_static_zero_libc(exe_new)
            checked_static = True
        rlr = subprocess.run(
            [CC, "-no-pie", str(obj), str(RT_AGY_OBJ), "-pthread", "-lm", "-o", str(exe_ref)],
            capture_output=True, text=True,
        )
        if rlr.returncode != 0:
            fails.append({"id": cid, "err": f"link ref fail: {rlr.stderr[:160]}"})
            continue

        try:
            rn = subprocess.run(["taskset", "-c", CPU, str(exe_new)], capture_output=True, text=True, timeout=20)
            rr = subprocess.run(["taskset", "-c", CPU, str(exe_ref)], capture_output=True, text=True, timeout=20)
        except subprocess.TimeoutExpired:
            fails.append({"id": cid, "err": "exec timeout"})
            continue
        finally:
            for p in (obj, exe_new, exe_ref):
                p.unlink(missing_ok=True)

        exp_rc = expect.get("exitCode", 0)
        exp_out = expect.get("stdout", "")
        if rn.returncode == rr.returncode == exp_rc and rn.stdout == rr.stdout == exp_out:
            passed += 1
        else:
            fails.append({
                "id": cid,
                "err": f"rc new={rn.returncode} ref={rr.returncode} exp={exp_rc}; out new={rn.stdout!r:.80} ref={rr.stdout!r:.80}",
            })
    shutil.rmtree(qdir, ignore_errors=True)
    status = "PASS" if passed == len(cases) else "FAIL"
    print(f"[QUAL {tag} -{opt}] {status}: {passed}/{len(cases)}")
    for f in fails[:15]:
        print(f"  FAIL {f['id']}: {f['err']}")
    return passed, len(cases), fails


def run_timed_rss(cmd: list[str], vmem_kb: int = 2097152) -> tuple[float, int, subprocess.CompletedProcess]:
    t0 = time.perf_counter()
    env = os.environ.copy()
    env["AGY_NATIVE_VMEM_KB"] = str(vmem_kb)
    env["AGY_NATIVE_TIMEOUT"] = "120"
    p = subprocess.Popen(
        ["taskset", "-c", CPU, "bash", str(LOCKED_NATIVE)] + cmd,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, env=env,
    )
    _, status, rusage = os.wait4(p.pid, 0)
    dt = time.perf_counter() - t0
    out = p.stdout.read() if p.stdout else ""
    err = p.stderr.read() if p.stderr else ""
    rc = os.waitstatus_to_exitcode(status)
    p.returncode = rc
    return dt, int(rusage.ru_maxrss), subprocess.CompletedProcess(cmd, rc, out, err)


def gate_selfhost(tag: str, rt_o: Path, shim_o: Path | None, work: Path) -> dict:
    sdir = work / f"selfhost_{tag}"
    sdir.mkdir(parents=True, exist_ok=True)
    s1_o, s1_exe = sdir / "s1.o", sdir / "s1"
    s2_o, s2_exe = sdir / "s2.o", sdir / "s2"
    s3_o, s3_exe = sdir / "s3.o", sdir / "s3"

    r1 = run_locked_native([str(BEND5K_O2), "-O2", "--manifest", str(MANIFEST), str(s1_o)])
    if r1.returncode != 0 or not s1_o.exists():
        raise RuntimeError(f"s1 compile failed:\n{r1.stderr}")
    rl1 = link_target(s1_o, rt_o, shim_o, s1_exe)
    if rl1.returncode != 0:
        raise RuntimeError(f"s1 link failed:\n{rl1.stderr}")
    if shim_o is None:
        verify_static_zero_libc(s1_exe)

    dt2, rss2, r2 = run_timed_rss([str(s1_exe), "-O2", "--manifest", str(MANIFEST), str(s2_o)], vmem_kb=2097152)
    if r2.returncode != 0 or not s2_o.exists():
        raise RuntimeError(f"s2 self-host compile failed (rc={r2.returncode}):\n{r2.stderr}")
    rl2 = link_target(s2_o, rt_o, shim_o, s2_exe)
    if rl2.returncode != 0:
        raise RuntimeError(f"s2 link failed:\n{rl2.stderr}")
    if shim_o is None:
        verify_static_zero_libc(s2_exe)

    dt3, rss3, r3 = run_timed_rss([str(s2_exe), "-O2", "--manifest", str(MANIFEST), str(s3_o)], vmem_kb=2097152)
    if r3.returncode != 0 or not s3_o.exists():
        raise RuntimeError(f"s3 self-host compile failed (rc={r3.returncode}):\n{r3.stderr}")
    rl3 = link_target(s3_o, rt_o, shim_o, s3_exe)
    if rl3.returncode != 0:
        raise RuntimeError(f"s3 link failed:\n{rl3.stderr}")
    if shim_o is None:
        verify_static_zero_libc(s3_exe)

    h1, h2, h3 = sha256_file(s1_o), sha256_file(s2_o), sha256_file(s3_o)
    ok = (h2 == h3)
    s1_eq_s2 = (h1 == h2)
    res = {
        "mode": tag,
        "s1_o_sha256": h1, "s2_o_sha256": h2, "s3_o_sha256": h3,
        "s2_eq_s3": ok,
        "s1_eq_s2": s1_eq_s2,
        "s2_s": round(dt2, 3), "s2_rss_mib": round(rss2 / 1024.0, 1),
        "s3_s": round(dt3, 3), "s3_rss_mib": round(rss3 / 1024.0, 1),
        "obj_bytes": s2_o.stat().st_size,
        "exe_bytes": s2_exe.stat().st_size,
    }
    print(
        f"[SELF-HOST {tag}] {'PASS' if ok else 'FAIL'}: s2==s3={ok} (s1==s2={s1_eq_s2}), "
        f"exe={s2_exe.stat().st_size} B, s2={dt2:.2f}s ({rss2/1024:.1f} MiB), "
        f"s3={dt3:.2f}s ({rss3/1024:.1f} MiB)"
    )
    print(f"  sha256(s1.o) = {h1}")
    print(f"  sha256(s2.o) = {h2}")
    print(f"  sha256(s3.o) = {h3}")
    shutil.rmtree(sdir, ignore_errors=True)
    return res


def gate_benchmarks(tag: str, rt_o: Path, shim_o: Path | None, work: Path, runs: int = 3, benches: tuple[str, ...] = BENCHMARKS) -> list[dict]:
    bdir = work / f"bench_{tag}"
    bdir.mkdir(parents=True, exist_ok=True)
    results = []
    for name in benches:
        src = ROOT / "bench/runtime" / name / "main.bend"
        obj = bdir / f"{name}.o"
        exe_new = bdir / f"{name}_new"
        exe_ref = bdir / f"{name}_ref"
        rc = run_locked_native([str(BEND5K_O2), "-O2", str(src), str(obj)])
        if rc.returncode != 0 or not obj.exists():
            print(f"[BENCH {tag} {name}] COMPILE FAIL: {rc.stderr[:120]}")
            continue
        rln = link_target(obj, rt_o, shim_o, exe_new)
        if rln.returncode != 0:
            raise RuntimeError(f"bench link failed for {name}: {rln.stderr}")
        if shim_o is None:
            verify_static_zero_libc(exe_new)
        subprocess.run([CC, "-no-pie", str(obj), str(RT_AGY_OBJ), "-pthread", "-lm", "-o", str(exe_ref)], check=True)

        t_new, t_ref = [], []
        out_new = out_ref = ""
        for _ in range(runs):
            t0 = time.perf_counter()
            rn = subprocess.run(["taskset", "-c", CPU, str(exe_new)], capture_output=True, text=True, timeout=180)
            t_new.append((time.perf_counter() - t0) * 1000.0)
            out_new = rn.stdout.strip()
            t0 = time.perf_counter()
            rr = subprocess.run(["taskset", "-c", CPU, str(exe_ref)], capture_output=True, text=True, timeout=180)
            t_ref.append((time.perf_counter() - t0) * 1000.0)
            out_ref = rr.stdout.strip()
        m_new = statistics.median(t_new)
        m_ref = statistics.median(t_ref)
        ratio = m_new / m_ref if m_ref > 0 else 0.0
        ok = (out_new == out_ref)
        row = {
            "name": name, "match": ok, "checksum": out_new,
            "exe_bytes": exe_new.stat().st_size,
            "rt_ms": round(m_new, 2), "rt_agy_ms": round(m_ref, 2),
            "ratio": round(ratio, 3),
        }
        results.append(row)
        print(
            f"[BENCH {tag} {name:12s}] {'PASS' if ok else 'DIFF'} out={out_new} "
            f"({exe_new.stat().st_size} B) | {tag}={m_new:7.2f} ms vs rt_agy={m_ref:7.2f} ms ({ratio:.3f}x)"
        )
    shutil.rmtree(bdir, ignore_errors=True)
    return results


def main() -> int:
    sys.stdout.reconfigure(line_buffering=True)
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=("zero-c", "portable", "both"), default="both")
    ap.add_argument("--skip-check", action="store_true")
    ap.add_argument("--skip-qual", action="store_true")
    ap.add_argument("--skip-bench", action="store_true")
    ap.add_argument("--skip-selfhost", action="store_true")
    ap.add_argument("--only-qual", action="store_true")
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--benches", type=str, default="")
    ap.add_argument("--json-out", type=str, default="")
    args = ap.parse_args()

    summary: dict = {}
    try:
        summary["hygiene"] = gate_hygiene()
        if not args.skip_check:
            summary["bend2_check_s"] = round(gate_bend2_check(), 2)
        rt_zc_o, rt_port_o, shim_o, build_info = build_runtimes(WORK_DIR)
        summary["build"] = build_info

        modes: list[tuple[str, Path, Path | None]] = []
        if args.mode in ("zero-c", "both"):
            modes.append(("zero-c", rt_zc_o, None))
        if args.mode in ("portable", "both"):
            modes.append(("portable", rt_port_o, shim_o))

        for tag, rto, sho in modes:
            mres: dict = {}
            if not args.skip_qual:
                p0, n0, _ = gate_qualification(tag, rto, sho, WORK_DIR, "O0")
                p2, n2, _ = gate_qualification(tag, rto, sho, WORK_DIR, "O2")
                mres["qual_O0"] = f"{p0}/{n0}"
                mres["qual_O2"] = f"{p2}/{n2}"
                if p0 != n0 or p2 != n2:
                    return 1
            if not args.only_qual and not args.skip_selfhost:
                sh = gate_selfhost(tag, rto, sho, WORK_DIR)
                mres["selfhost"] = sh
                if not sh["s2_eq_s3"]:
                    return 1
            if not args.only_qual and not args.skip_bench:
                bsel = tuple(b.strip() for b in args.benches.split(",") if b.strip()) if args.benches else BENCHMARKS
                bs = gate_benchmarks(tag, rto, sho, WORK_DIR, runs=args.runs, benches=bsel)
                mres["benchmarks"] = bs
                if any(not b["match"] for b in bs):
                    return 1
            summary[tag] = mres

        if args.json_out:
            Path(args.json_out).write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
        return 0
    finally:
        shutil.rmtree(WORK_DIR, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
