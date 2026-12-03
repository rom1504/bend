#!/usr/bin/env python3
"""Wave 33 L33-NATIVE-EXE verification suite for built-in `bend5k --exe` & `--link`."""
from __future__ import annotations
import hashlib
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path("/home/ai/bend2_agy")
WT = Path(__file__).resolve().parents[4]
B5K_DIR = WT / "selfhost/bend5k"
MANIFEST = B5K_DIR / "bend5k.manifest"
CATALOG = ROOT / "selfhost/tests/phase182/qualification-catalog.json"
LOCKED_NATIVE = ROOT / "research/agy/locked_native.sh"
BEND5K_O2 = ROOT / "selfhost/build/agy/bend5k/bend5k_o2"
RT_ZC_O = Path("/tmp/agy_b5k_zeroc_cache/rt_x64_zeroc.o")
LD_X64 = Path("/tmp/agy_b5k_zeroc_cache/ld_x64")
WORK = Path("/tmp/agy_w33_exe_verify")
OUT_JSON = Path(__file__).resolve().parent / "results.json"


def sha256(p: Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        for ch in iter(lambda: f.read(65536), b""):
            h.update(ch)
    return h.hexdigest()


def run_locked(cmd: list[str], vmem_kb: int = 2097152, timeout_s: int = 180) -> subprocess.CompletedProcess:
    env = os.environ.copy()
    env["AGY_NATIVE_VMEM_KB"] = str(vmem_kb)
    env["AGY_NATIVE_TIMEOUT"] = str(timeout_s)
    return subprocess.run(
        ["taskset", "-c", "2", "bash", str(LOCKED_NATIVE)] + cmd,
        capture_output=True,
        text=True,
        env=env,
    )


def check_static_0755(exe: Path) -> dict:
    mode = exe.stat().st_mode & 0o777
    assert mode == 0o755, f"{exe}: expected 0755, got {oct(mode)}"
    r_ldd = subprocess.run(["ldd", str(exe)], capture_output=True, text=True)
    comb = (r_ldd.stdout + r_ldd.stderr).lower()
    assert "not a dynamic executable" in comb or "statically linked" in comb, f"ldd failed: {comb}"
    return {"mode": oct(mode), "size": exe.stat().st_size, "ldd": (r_ldd.stdout + r_ldd.stderr).strip()}


def gate_hygiene() -> dict:
    modules = [
        ln.strip().split()[0]
        for ln in MANIFEST.read_text().splitlines()
        if ln.strip() and not ln.strip().startswith("#")
    ]
    total_bytes = sum((B5K_DIR / m).stat().st_size for m in modules)
    assert total_bytes < 1_050_000, f"Byte cap exceeded: {total_bytes}"
    details = {}
    for name in ("elf.bend", "main.bend"):
        p = B5K_DIR / name
        lines = p.read_text().splitlines()
        longs = [i + 1 for i, ln in enumerate(lines) if len(ln) > 100]
        unsafes = [i + 1 for i, ln in enumerate(lines) if "@unsafe" in ln]
        semis = []
        for i, ln in enumerate(lines):
            s = ln.lstrip()
            if s.startswith("#"):
                continue
            in_q = False
            esc = False
            for ch in s:
                if esc:
                    esc = False
                    continue
                if ch == "\\":
                    esc = True
                elif ch == '"':
                    in_q = not in_q
                elif ch == ";" and not in_q:
                    semis.append(i + 1)
                    break
        assert not longs, f"{name} lines >100: {longs[:5]}"
        assert not unsafes, f"{name} @unsafe: {unsafes[:5]}"
        assert not semis, f"{name} ;-packed code: {semis[:5]}"
        details[name] = {"loc": len(lines), "bytes": p.stat().st_size, "long": 0, "semi": 0, "unsafe": 0}
    res = {"total_bytes": total_bytes, "cap": 1_050_000, "delta_vs_p32": total_bytes - 989_422, "files": details}
    print(f"[GATE-HYGIENE] PASS: {total_bytes}/1050000 B (+{res['delta_vs_p32']} B vs P32), 0 >100ch, 0 ;, 0 @unsafe", flush=True)
    return res


def gate_selfhost() -> tuple[Path, dict]:
    if WORK.exists():
        shutil.rmtree(WORK)
    WORK.mkdir(parents=True, exist_ok=True)

    # Bootstrap s1_exe (zero-C static ELF64 with built-in --exe & --link)
    s1_o = WORK / "s1.o"
    s1_exe = WORK / "s1_exe"
    r = run_locked([str(BEND5K_O2), "-O2", "--manifest", str(MANIFEST), str(s1_o)], vmem_kb=16777216)
    assert r.returncode == 0 and s1_o.exists(), f"s1.o failed: {r.stdout}\n{r.stderr}"
    r = run_locked([str(LD_X64), str(s1_o), str(RT_ZC_O), "-o", str(s1_exe)], vmem_kb=2097152)
    assert r.returncode == 0 and s1_exe.exists(), f"s1_exe link failed: {r.stdout}\n{r.stderr}"

    # 3-stage --exe self-host (single-command, zero gcc/ld/ld_x64/chmod)
    s2_exe = WORK / "s2_exe"
    s3_exe = WORK / "s3_exe"
    t0 = time.perf_counter()
    r = run_locked([str(s1_exe), "-O2", "--manifest", "--exe", str(MANIFEST), "-o", str(s2_exe)], vmem_kb=16777216)
    dt_s2_exe = time.perf_counter() - t0
    assert r.returncode == 0 and s2_exe.exists(), f"s2_exe failed: {r.stdout}\n{r.stderr}"
    info_s2 = check_static_0755(s2_exe)

    t1 = time.perf_counter()
    r = run_locked([str(s2_exe), "-O2", "--manifest", "--exe", str(MANIFEST), "-o", str(s3_exe)], vmem_kb=16777216)
    dt_s3_exe = time.perf_counter() - t1
    assert r.returncode == 0 and s3_exe.exists(), f"s3_exe failed: {r.stdout}\n{r.stderr}"
    info_s3 = check_static_0755(s3_exe)

    h_s2_exe = sha256(s2_exe)
    h_s3_exe = sha256(s3_exe)
    assert h_s2_exe == h_s3_exe, f"s2_exe != s3_exe: {h_s2_exe} != {h_s3_exe}"

    # 3-stage normal .o mode self-host
    s2_o = WORK / "s2.o"
    s3_o = WORK / "s3.o"
    r = run_locked([str(s1_exe), "-O2", "--manifest", str(MANIFEST), str(s2_o)], vmem_kb=16777216)
    assert r.returncode == 0 and s2_o.exists(), f"s2.o failed: {r.stdout}\n{r.stderr}"
    r = run_locked([str(s2_exe), "-O2", "--manifest", str(MANIFEST), str(s3_o)], vmem_kb=16777216)
    assert r.returncode == 0 and s3_o.exists(), f"s3.o failed: {r.stdout}\n{r.stderr}"
    h_s2_o = sha256(s2_o)
    h_s3_o = sha256(s3_o)
    assert h_s2_o == h_s3_o, f"s2.o != s3.o: {h_s2_o} != {h_s3_o}"

    # Verify --link produces bit-identical binary to --exe
    s2_lnk = WORK / "s2_via_link"
    r = run_locked([str(s2_exe), "--link", str(s2_o), str(RT_ZC_O), "-o", str(s2_lnk)], vmem_kb=2097152)
    assert r.returncode == 0 and s2_lnk.exists(), f"s2_via_link failed: {r.stdout}\n{r.stderr}"
    check_static_0755(s2_lnk)
    h_s2_lnk = sha256(s2_lnk)
    assert h_s2_lnk == h_s2_exe, f"s2_via_link != s2_exe: {h_s2_lnk} != {h_s2_exe}"

    # Verify build_b5k.py --zero-c --compiler s2_exe uses single-command --exe cleanly
    hello_src = WORK / "hello.bend"
    hello_src.write_text('import Base\ndef main() -> IO(Unit): IO.print("hello from bend5k --exe!")\n')
    hello_exe = WORK / "hello_exe"
    r = run_locked([str(s2_exe), "-O2", "--exe", str(hello_src), "-o", str(hello_exe)], vmem_kb=2097152)
    assert r.returncode == 0 and hello_exe.exists(), f"hello_exe failed: {r.stdout}\n{r.stderr}"
    hello_info = check_static_0755(hello_exe)
    rh = subprocess.run([str(hello_exe)], capture_output=True, text=True)
    assert rh.returncode == 0 and rh.stdout.strip() == "hello from bend5k --exe!", f"hello run failed: {rh.stdout!r} {rh.stderr!r}"

    zc_exe = WORK / "hello_build_zc"
    rz = subprocess.run(
        ["python3", str(B5K_DIR / "build_b5k.py"), "--zero-c", "--opt", "O2", "--compiler", str(s2_exe), str(hello_src), "-o", str(zc_exe), "--run"],
        capture_output=True,
        text=True,
    )
    assert rz.returncode == 0 and "hello from bend5k --exe!" in rz.stdout, f"build_b5k --zero-c failed:\n{rz.stdout}\n{rz.stderr}"

    res = {
        "s2_exe_sha256": h_s2_exe,
        "s3_exe_sha256": h_s3_exe,
        "exe_fixed_point": True,
        "s2_exe_s": round(dt_s2_exe, 2),
        "s3_exe_s": round(dt_s3_exe, 2),
        "s2_exe_info": info_s2,
        "s3_exe_info": info_s3,
        "s2_o_sha256": h_s2_o,
        "s3_o_sha256": h_s3_o,
        "obj_fixed_point": True,
        "link_matches_exe": True,
        "hello_exe": hello_info,
        "build_b5k_zeroc_stdout": rz.stdout.strip(),
    }
    print(f"[GATE-SELFHOST] PASS: s2_exe==s3_exe==s2_via_link ({h_s2_exe[:16]}..., 0755, {info_s2['size']}B) & s2.o==s3.o ({h_s2_o[:16]}...)", flush=True)
    print(f"[GATE-HELLO]    PASS: {hello_exe} ({hello_info['mode']}, {hello_info['size']}B, {hello_info['ldd']})", flush=True)
    return s2_exe, res


def gate_qual_exe(b5k_exe: Path, opt: str) -> dict:
    cases = json.loads(CATALOG.read_text())["cases"]
    qdir = WORK / f"qual_{opt}"
    qdir.mkdir(parents=True, exist_ok=True)
    passed = 0
    fails = []
    t0 = time.perf_counter()
    for c in cases:
        cid = c["id"]
        src = ROOT / c["source"]["file"]
        exp = c["expect"]
        stage = exp["stage"]
        exe = qdir / (cid.replace("/", "__") + ".exe")
        exe.unlink(missing_ok=True)
        cmd = [str(b5k_exe)] + (["-O2"] if opt == "O2" else []) + ["--exe", str(src), "-o", str(exe)]
        rc = run_locked(cmd, vmem_kb=2097152, timeout_s=30)
        if stage in ("source-admission", "backend-admission"):
            if rc.returncode != 0 and not exe.exists():
                passed += 1
            else:
                fails.append({"id": cid, "err": f"expected reject rc={rc.returncode}"})
            exe.unlink(missing_ok=True)
            continue
        if rc.returncode != 0 or not exe.exists():
            fails.append({"id": cid, "err": f"compile rc={rc.returncode} {rc.stderr[:120]}"})
            continue
        mode = exe.stat().st_mode & 0o777
        if mode != 0o755:
            fails.append({"id": cid, "err": f"mode={oct(mode)} != 0755"})
            exe.unlink(missing_ok=True)
            continue
        rr = subprocess.run([str(exe)], capture_output=True, text=True, timeout=15)
        exe.unlink(missing_ok=True)
        if rr.returncode == exp.get("exitCode", 0) and rr.stdout == exp.get("stdout", ""):
            passed += 1
        else:
            fails.append({"id": cid, "err": f"rc={rr.returncode} got={rr.stdout[:60]!r} exp={exp.get('stdout', '')[:60]!r}"})
    dt = time.perf_counter() - t0
    print(f"[GATE-QUAL-{opt}] {passed}/{len(cases)} PASS ({dt:.2f}s via --exe, 0 gcc, 0 ld, 0 chmod)", flush=True)
    assert passed == len(cases), f"Qual {opt} fails: {fails[:5]}"
    return {"passed": passed, "total": len(cases), "seconds": round(dt, 2), "fails": fails}


def main() -> int:
    res = {}
    res["hygiene"] = gate_hygiene()
    s2_exe, res["selfhost"] = gate_selfhost()
    res["qual_O0_exe"] = gate_qual_exe(s2_exe, "O0")
    res["qual_O2_exe"] = gate_qual_exe(s2_exe, "O2")
    OUT_JSON.write_text(json.dumps(res, indent=2) + "\n")
    print(f"[ALL-W33-EXE-GATES] PASS -> {OUT_JSON}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
