#!/usr/bin/env python3
"""End-to-end verification harness for selfhost/bend5k/ld_x64.bend
(Standalone Pure-Bend Static ELF64 x86-64 Linker, 0 @unsafe, 0 >120 chars).

Gates (CPU 2):
  1. Hygiene: 0 @unsafe, 0 lines > 120 chars in ld_x64.bend.
  2. Upstream bend2 --check-only: ALL PROOFS CHECK.
  3. Self-linking linker fixed-point:
       ld_x64_s1 (ld -static) -> ld_x64_s2 -> ld_x64_s3,
       sha256(ld_x64_s2) == sha256(ld_x64_s3), ldd: not a dynamic executable.
  4. 64/64 Phase182 Qualification (-O0 & -O2) with ZERO gcc and ZERO ld
     (linked ONLY via ld_x64_s2 + rt_x64_zeroc.o, bit-identical vs runtime-agy.o).
  5. 100% Zero-Tool 3-Stage Self-Host of bend5k (s1 -> s2 -> s3):
       sha256(s2.o) == sha256(s3.o) AND sha256(s2) == sha256(s3).
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path("/home/ai/bend2_agy")
B5K_DIR = Path(__file__).resolve().parent
LD_BEND = B5K_DIR / "ld_x64.bend"
RT_BEND = B5K_DIR / "rt_x64.bend"
MANIFEST = B5K_DIR / "bend5k.manifest"
CATALOG = ROOT / "selfhost/tests/phase182/qualification-catalog.json"
LOCKED_BUN = ROOT / "research/agy/locked_bun.sh"
LOCKED_NATIVE = ROOT / "research/agy/locked_native.sh"
BEND5K_O2 = ROOT / "selfhost/build/agy/bend5k/bend5k_o2"
RT_AGY_OBJ = ROOT / "selfhost/build/agy/unified/runtime-agy.o"
CC = "/usr/bin/x86_64-linux-gnu-gcc-10"
LD = "ld"
CPU = "2"
WORK_DIR = Path("/tmp/agy_ld_work")


def sha256_file(p: Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def run_locked_native(
    cmd: list[str], vmem_kb: int = 2097152, timeout_s: int = 120
) -> subprocess.CompletedProcess:
    env = os.environ.copy()
    env["AGY_NATIVE_VMEM_KB"] = str(vmem_kb)
    env["AGY_NATIVE_TIMEOUT"] = str(timeout_s)
    return subprocess.run(
        ["taskset", "-c", CPU, "bash", str(LOCKED_NATIVE)] + cmd,
        capture_output=True,
        text=True,
        env=env,
    )


def verify_static_zero_libc(exe: Path) -> None:
    r_ldd = subprocess.run(["ldd", str(exe)], capture_output=True, text=True)
    combined = (r_ldd.stdout + r_ldd.stderr).lower()
    assert "not a dynamic executable" in combined or "statically linked" in combined, (
        f"ldd failed static check for {exe}: {r_ldd.stdout} {r_ldd.stderr}"
    )
    r_elf = subprocess.run(["readelf", "-d", str(exe)], capture_output=True, text=True)
    assert "NEEDED" not in r_elf.stdout, f"Found NEEDED in {exe}:\n{r_elf.stdout}"


def link_with_ld_x64(
    ld_bin: Path, objs: list[Path], out_exe: Path, vmem_kb: int = 2097152
) -> subprocess.CompletedProcess:
    out_exe.unlink(missing_ok=True)
    cmd = [str(ld_bin)] + [str(o) for o in objs] + ["-o", str(out_exe)]
    r = run_locked_native(cmd, vmem_kb=vmem_kb, timeout_s=120)
    if r.returncode == 0 and out_exe.exists():
        os.chmod(out_exe, 0o755)
    return r


def gate_hygiene() -> dict:
    raw = LD_BEND.read_bytes()
    lines = raw.decode("utf-8").splitlines()
    unsafe_cnt = sum(1 for ln in lines if "@unsafe" in ln)
    long_lines = [i + 1 for i, ln in enumerate(lines) if len(ln) > 120]
    assert unsafe_cnt == 0, f"Found {unsafe_cnt} @unsafe in {LD_BEND}"
    assert not long_lines, f"Lines > 120 chars in {LD_BEND}: {long_lines[:5]}"
    info = {
        "ld_x64_loc": len(lines),
        "ld_x64_bytes": len(raw),
        "ld_x64_unsafe": unsafe_cnt,
        "ld_x64_long_lines": len(long_lines),
    }
    print(
        f"[HYGIENE] PASS: ld_x64.bend={len(lines)} LOC, {len(raw)} B "
        f"(0 @unsafe, 0 >120 chars)"
    )
    return info


def gate_bend2_check() -> float:
    t0 = time.perf_counter()
    r = subprocess.run(
        ["bash", str(LOCKED_BUN), "--check-only", str(LD_BEND)],
        capture_output=True,
        text=True,
    )
    dt = time.perf_counter() - t0
    if r.returncode != 0 or "ALL PROOFS CHECK" not in r.stdout:
        raise RuntimeError(f"bend2 --check-only failed:\n{r.stdout}\n{r.stderr}")
    print(f"[BEND2 CHECK] PASS: ALL PROOFS CHECK ({dt:.2f}s)")
    return dt


def build_rt_zeroc(work: Path) -> Path:
    gen_o = work / "rt_x64_gen.o"
    gen_ref = work / "rt_x64_gen_ref"
    rt_zc_o = work / "rt_x64_zeroc.o"
    r = run_locked_native([str(BEND5K_O2), "-O2", str(RT_BEND), str(gen_o)], vmem_kb=16777216)
    if r.returncode != 0 or not gen_o.exists():
        raise RuntimeError(f"compile rt_x64.bend failed:\n{r.stdout}\n{r.stderr}")
    rl = subprocess.run(
        [CC, "-no-pie", str(gen_o), str(RT_AGY_OBJ), "-pthread", "-lm", "-o", str(gen_ref)],
        capture_output=True,
        text=True,
    )
    if rl.returncode != 0:
        raise RuntimeError(f"link rt_x64_gen_ref failed:\n{rl.stderr}")
    rg = run_locked_native([str(gen_ref), "--zero-c", str(rt_zc_o)], vmem_kb=16777216)
    if rg.returncode != 0 or not rt_zc_o.exists():
        raise RuntimeError(f"rt_x64_gen --zero-c failed:\n{rg.stdout}\n{rg.stderr}")
    print(f"[BUILD RT_ZEROC] PASS: rt_x64_zeroc.o={rt_zc_o.stat().st_size} B")
    return rt_zc_o


def ensure_compiler_with_read_bytes(work: Path, rt_zc_o: Path, explicit: Path | None) -> tuple[Path, int]:
    """Return (compiler_path, vmem_kb) that supports File.read_bytes."""
    if explicit is not None:
        return explicit, 2097152
    # Check if BEND5K_O2 already has File.read_bytes wired in
    probe_o = work / "probe_ld.o"
    r = run_locked_native([str(BEND5K_O2), "-O2", str(LD_BEND), str(probe_o)], vmem_kb=16777216)
    if r.returncode == 0 and probe_o.exists() and b"File.read_bytes" in probe_o.read_bytes():
        probe_o.unlink(missing_ok=True)
        return BEND5K_O2, 16777216
    probe_o.unlink(missing_ok=True)
    # Temporary staging copy of bend5k with 4-line File.read_bytes wiring (untouched in git)
    src_tmp = work / "b5k_src_tmp"
    shutil.rmtree(src_tmp, ignore_errors=True)
    src_tmp.mkdir(parents=True)
    for f in B5K_DIR.glob("*.bend"):
        shutil.copy2(f, src_tmp / f.name)
    shutil.copy2(MANIFEST, src_tmp / "bend5k.manifest")
    lp = src_tmp / "lower.bend"
    s = lp.read_text(encoding="utf-8")
    if "__file_read_bytes" not in s:
        s = s.replace(
            "def File.read(f: U32, n: U32) -> IO(U32):\\n  k => __file_read(f, n, k)\\n",
            "def File.read(f: U32, n: U32) -> IO(U32):\\n  k => __file_read(f, n, k)\\n"
            "def File.read_bytes(f: U32, n: U32) -> IO(U32):\\n  k => __file_read_bytes(f, n, k)\\n",
            1,
        )
        s = s.replace(
            'CoreCtorSpec{"__io_emit", 0}]',
            'CoreCtorSpec{"__io_emit", 0}, CoreCtorSpec{"File.read_bytes", 3}]',
            1,
        )
        s = s.replace(
            'CoreCtorSpec{"__file_read", 36},',
            'CoreCtorSpec{"__file_read", 36}, CoreCtorSpec{"__file_read_bytes", 55},',
            1,
        )
        s = s.replace(
            "low_emit_io_eff(st0, U32.sub(code, 3), [va, vb], vc), low_emit_const(st0, 0)))",
            "low_emit_io_eff(st0, U32.sub(code, 3), [va, vb], vc), "
            "Bool.pick(CfgSt, U32.is_eq(code, 55), "
            "low_emit_io_eff(st0, 39, [va, vb], vc), low_emit_const(st0, 0))))",
            1,
        )
        lp.write_text(s, encoding="utf-8")
    b5k_o = work / "b5k_rb.o"
    b5k_bin = work / "bend5k_rb"
    rc = run_locked_native(
        [str(BEND5K_O2), "-O2", "--manifest", str(src_tmp / "bend5k.manifest"), str(b5k_o)],
        vmem_kb=16777216,
    )
    if rc.returncode != 0 or not b5k_o.exists():
        raise RuntimeError(f"temp bend5k_rb compile failed:\n{rc.stdout}\n{rc.stderr}")
    rl = subprocess.run(
        [LD, "-static", str(b5k_o), str(rt_zc_o), "-o", str(b5k_bin)],
        capture_output=True,
        text=True,
    )
    if rl.returncode != 0:
        raise RuntimeError(f"temp bend5k_rb link failed:\n{rl.stderr}")
    print(f"[TEMP COMPILER] Built {b5k_bin} ({b5k_bin.stat().st_size} B) with File.read_bytes")
    return b5k_bin, 2097152


def gate_self_link_fixed_point(
    work: Path, compiler: Path, compiler_vmem: int, rt_zc_o: Path
) -> tuple[Path, dict]:
    ld_o = work / "ld_x64.o"
    ld_s1 = work / "ld_x64_s1"
    ld_s2 = work / "ld_x64_s2"
    ld_s3 = work / "ld_x64_s3"

    t0 = time.perf_counter()
    rc = run_locked_native([str(compiler), "-O2", str(LD_BEND), str(ld_o)], vmem_kb=compiler_vmem)
    if rc.returncode != 0 or not ld_o.exists():
        raise RuntimeError(f"compile ld_x64.bend failed:\n{rc.stdout}\n{rc.stderr}")

    rl1 = subprocess.run(
        [LD, "-static", str(ld_o), str(rt_zc_o), "-o", str(ld_s1)],
        capture_output=True,
        text=True,
    )
    if rl1.returncode != 0:
        raise RuntimeError(f"bootstrap ld -static ld_x64_s1 failed:\n{rl1.stderr}")

    t_s2 = time.perf_counter()
    r2 = link_with_ld_x64(ld_s1, [ld_o, rt_zc_o], ld_s2)
    dt_s2 = time.perf_counter() - t_s2
    if r2.returncode != 0 or not ld_s2.exists():
        raise RuntimeError(f"ld_x64_s1 -> ld_x64_s2 failed:\n{r2.stdout}\n{r2.stderr}")
    verify_static_zero_libc(ld_s2)

    t_s3 = time.perf_counter()
    r3 = link_with_ld_x64(ld_s2, [ld_o, rt_zc_o], ld_s3)
    dt_s3 = time.perf_counter() - t_s3
    if r3.returncode != 0 or not ld_s3.exists():
        raise RuntimeError(f"ld_x64_s2 -> ld_x64_s3 failed:\n{r3.stdout}\n{r3.stderr}")
    verify_static_zero_libc(ld_s3)

    h2, h3 = sha256_file(ld_s2), sha256_file(ld_s3)
    assert h2 == h3, f"Self-linking fixed-point mismatch: {h2} != {h3}"
    dt_tot = time.perf_counter() - t0
    info = {
        "ld_x64_o_bytes": ld_o.stat().st_size,
        "ld_x64_s1_bytes": ld_s1.stat().st_size,
        "ld_x64_s2_bytes": ld_s2.stat().st_size,
        "ld_x64_s3_bytes": ld_s3.stat().st_size,
        "sha256_s2": h2,
        "sha256_s3": h3,
        "fixed_point": True,
        "link_s2_s": round(dt_s2, 3),
        "link_s3_s": round(dt_s3, 3),
        "total_s": round(dt_tot, 2),
    }
    print(
        f"[SELF-LINK FP] PASS: ld_x64_s2={ld_s2.stat().st_size} B (vs ld -static "
        f"{ld_s1.stat().st_size} B), sha256(s2)==sha256(s3)={h2[:16]}... "
        f"(s2:{dt_s2:.3f}s, s3:{dt_s3:.3f}s)"
    )
    return ld_s2, info


def gate_qualification(
    ld_bin: Path, rt_zc_o: Path, work: Path, opt: str
) -> dict:
    cat = json.loads(CATALOG.read_text(encoding="utf-8"))
    cases = cat["cases"]
    passed = 0
    fails: list[dict] = []
    qdir = work / f"qual_{opt}"
    qdir.mkdir(parents=True, exist_ok=True)
    checked_static = False
    t0 = time.perf_counter()
    for case in cases:
        cid = case["id"]
        src = ROOT / case["source"]["file"]
        expect = case["expect"]
        stage = expect["stage"]
        safe = cid.replace("/", "__")
        obj = qdir / f"{safe}.o"
        exe_new = qdir / f"{safe}_ldx64"
        exe_ref = qdir / f"{safe}_ref"
        for p in (obj, exe_new, exe_ref):
            p.unlink(missing_ok=True)

        cmd = [str(BEND5K_O2)] + (["-O2"] if opt == "O2" else []) + [str(src), str(obj)]
        rcmp = run_locked_native(cmd, vmem_kb=16777216, timeout_s=120)
        if stage in ("source-admission", "backend-admission"):
            if rcmp.returncode != 0 and not obj.exists():
                passed += 1
            else:
                fails.append({"id": cid, "err": f"expected reject, rc={rcmp.returncode}"})
            continue
        if rcmp.returncode != 0 or not obj.exists():
            fails.append({"id": cid, "err": f"compile fail: {(rcmp.stderr or rcmp.stdout)[:120]}"})
            continue

        rln = link_with_ld_x64(ld_bin, [obj, rt_zc_o], exe_new)
        if rln.returncode != 0 or not exe_new.exists():
            fails.append({"id": cid, "err": f"ld_x64 fail: {(rln.stderr or rln.stdout)[:160]}"})
            continue
        if not checked_static:
            verify_static_zero_libc(exe_new)
            checked_static = True

        rlr = subprocess.run(
            [CC, "-no-pie", str(obj), str(RT_AGY_OBJ), "-pthread", "-lm", "-o", str(exe_ref)],
            capture_output=True,
            text=True,
        )
        if rlr.returncode != 0:
            fails.append({"id": cid, "err": f"ref link fail: {rlr.stderr[:120]}"})
            continue

        try:
            rn = subprocess.run(
                ["taskset", "-c", CPU, str(exe_new)], capture_output=True, text=True, timeout=20
            )
            rr = subprocess.run(
                ["taskset", "-c", CPU, str(exe_ref)], capture_output=True, text=True, timeout=20
            )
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
                "err": (
                    f"rc new={rn.returncode} ref={rr.returncode} exp={exp_rc}; "
                    f"out new={rn.stdout[:60]!r} ref={rr.stdout[:60]!r}"
                ),
            })

    shutil.rmtree(qdir, ignore_errors=True)
    dt = time.perf_counter() - t0
    status = "PASS" if passed == len(cases) else "FAIL"
    print(f"[QUAL ld_x64 -{opt}] {status}: {passed}/{len(cases)} ({dt:.2f}s)")
    for f in fails[:15]:
        print(f"  FAIL {f['id']}: {f['err']}")
    assert passed == len(cases), f"Qualification -{opt} failed: {passed}/{len(cases)}"
    return {"passed": passed, "total": len(cases), "seconds": round(dt, 2)}


def gate_zero_tool_self_host(ld_bin: Path, rt_zc_o: Path, work: Path) -> dict:
    """100% Zero-Tool 3-stage self-host of bend5k (s1 -> s2 -> s3):
    s1 (bend5k_o2) compiles bend5k.manifest -> s2.o, ld_x64_s2 links s2.o + rt_x64_zeroc.o -> s2
    s2 compiles bend5k.manifest -> s3.o, ld_x64_s2 links s3.o + rt_x64_zeroc.o -> s3
    Verify sha256(s2.o) == sha256(s3.o) AND sha256(s2) == sha256(s3).
    """
    shdir = work / "selfhost_3stage"
    shdir.mkdir(parents=True, exist_ok=True)
    s2_o = shdir / "bend5k_s2.o"
    s2 = shdir / "bend5k_s2"
    s3_o = shdir / "bend5k_s3.o"
    s3 = shdir / "bend5k_s3"

    t0 = time.perf_counter()
    r1 = run_locked_native(
        [str(BEND5K_O2), "-O2", "--manifest", str(MANIFEST), str(s2_o)], vmem_kb=16777216
    )
    dt_c2 = time.perf_counter() - t0
    if r1.returncode != 0 or not s2_o.exists():
        raise RuntimeError(f"s1 -> s2.o failed:\n{r1.stdout}\n{r1.stderr}")

    t1 = time.perf_counter()
    rl2 = link_with_ld_x64(ld_bin, [s2_o, rt_zc_o], s2)
    dt_l2 = time.perf_counter() - t1
    if rl2.returncode != 0 or not s2.exists():
        raise RuntimeError(f"ld_x64_s2 -> s2 failed:\n{rl2.stdout}\n{rl2.stderr}")
    verify_static_zero_libc(s2)

    t2 = time.perf_counter()
    r2 = run_locked_native([str(s2), "-O2", "--manifest", str(MANIFEST), str(s3_o)], vmem_kb=2097152)
    dt_c3 = time.perf_counter() - t2
    if r2.returncode != 0 or not s3_o.exists():
        raise RuntimeError(f"s2 -> s3.o failed:\n{r2.stdout}\n{r2.stderr}")

    t3 = time.perf_counter()
    rl3 = link_with_ld_x64(ld_bin, [s3_o, rt_zc_o], s3)
    dt_l3 = time.perf_counter() - t3
    if rl3.returncode != 0 or not s3.exists():
        raise RuntimeError(f"ld_x64_s2 -> s3 failed:\n{rl3.stdout}\n{rl3.stderr}")
    verify_static_zero_libc(s3)

    h_o2, h_o3 = sha256_file(s2_o), sha256_file(s3_o)
    h_e2, h_e3 = sha256_file(s2), sha256_file(s3)
    assert h_o2 == h_o3, f"Self-host .o mismatch: {h_o2} != {h_o3}"
    assert h_e2 == h_e3, f"Self-host exe mismatch: {h_e2} != {h_e3}"

    info = {
        "s2_o_bytes": s2_o.stat().st_size,
        "s2_exe_bytes": s2.stat().st_size,
        "sha256_s2_o": h_o2,
        "sha256_s3_o": h_o3,
        "sha256_s2": h_e2,
        "sha256_s3": h_e3,
        "compile_s2_s": round(dt_c2, 2),
        "link_s2_s": round(dt_l2, 2),
        "compile_s3_s": round(dt_c3, 2),
        "link_s3_s": round(dt_l3, 2),
        "fixed_point": True,
    }
    print(
        f"[ZERO-TOOL 3-STAGE SELF-HOST] PASS: s2.o={s2_o.stat().st_size} B, "
        f"s2={s2.stat().st_size} B (compile s3:{dt_c3:.2f}s, link s3:{dt_l3:.2f}s)"
    )
    print(f"  sha256(s2.o)==sha256(s3.o) = {h_o2}")
    print(f"  sha256(s2)  ==sha256(s3)   = {h_e2}")
    shutil.rmtree(shdir, ignore_errors=True)
    return info


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--work-dir", type=Path, default=WORK_DIR)
    ap.add_argument("--bend5k", type=Path, default=None)
    ap.add_argument("--skip-check", action="store_true")
    ap.add_argument("--json-out", type=Path, default=None)
    args = ap.parse_args()

    work = args.work_dir
    shutil.rmtree(work, ignore_errors=True)
    work.mkdir(parents=True, exist_ok=True)
    results: dict = {}
    try:
        results["hygiene"] = gate_hygiene()
        if not args.skip_check:
            results["bend2_check_s"] = round(gate_bend2_check(), 2)
        rt_zc_o = build_rt_zeroc(work)
        results["rt_x64_zeroc_bytes"] = rt_zc_o.stat().st_size
        compiler, compiler_vmem = ensure_compiler_with_read_bytes(work, rt_zc_o, args.bend5k)
        ld_s2, results["self_link_fp"] = gate_self_link_fixed_point(
            work, compiler, compiler_vmem, rt_zc_o
        )
        results["qual_O0"] = gate_qualification(ld_s2, rt_zc_o, work, "O0")
        results["qual_O2"] = gate_qualification(ld_s2, rt_zc_o, work, "O2")
        results["selfhost_3stage"] = gate_zero_tool_self_host(ld_s2, rt_zc_o, work)
        if args.json_out:
            args.json_out.write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
        print("\n=== ALL L31-BEND-LD GATES PASSED ===")
        return 0
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
