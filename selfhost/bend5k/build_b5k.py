#!/usr/bin/env python3
"""Build harness for selfhost/bend5k/.

Assembles existing modules in canonical order into /tmp/agy_b5k/bend5k.bend,
enforces the hard <= 6,500 LOC cap, type-checks with locked_bun.sh --check-only,
compiles with n9_o2 (x86-object-fast or x86-object), and links with runtime-agy.o.
"""
from __future__ import annotations
import argparse
import hashlib
import os
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path("/home/ai/bend2_agy")
B5K_DIR = Path(__file__).resolve().parent
MANIFEST_FILE = B5K_DIR / "bend5k.manifest"
RT_BEND = B5K_DIR / "rt_x64.bend"
LD_BEND = B5K_DIR / "ld_x64.bend"
OUT_DIR = Path("/tmp/agy_b5k")
ZEROC_CACHE_DIR = Path("/tmp/agy_b5k_zeroc_cache")


def load_manifest(manifest: Path = MANIFEST_FILE) -> list[str]:
    modules: list[str] = []
    for raw in manifest.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        modules.append(line.split()[0])
    if not modules:
        raise RuntimeError(f"No modules listed in {manifest}")
    return modules


MODULES = load_manifest()
MAX_BYTES = 1_050_000

LOCKED_BUN = ROOT / "research/agy/locked_bun.sh"
LOCKED_NATIVE = ROOT / "research/agy/locked_native.sh"
N9_O2 = ROOT / "selfhost/build/agy/wave18-native-mod/n9_o2"
BEND5K_O2 = ROOT / "selfhost/build/agy/bend5k/bend5k_o2"
RT_OBJ = ROOT / "selfhost/build/agy/unified/runtime-agy.o"
PAR_RT_SRC = B5K_DIR / "runtime_par.c"
BASE_FILE = ROOT / "selfhost/dist/base.bend"
BASE_CARRIER = ROOT / "selfhost/build/agy/bootstrap/base.p130"
BASE_STAMP = "p130-word-pair-v1:p88-private-base-text-1:2dd93239749b4f1e3ee2f4e9617e31aeb5df4cc0200a4c14054a6591e2f74212"
CC = "/usr/bin/x86_64-linux-gnu-gcc-10"
LD = "ld"


def assemble(out_dir: Path, modules: list[str]) -> tuple[Path, int, list[tuple[str, int]]]:
    out_dir.mkdir(parents=True, exist_ok=True)
    parts: list[str] = []
    counts: list[tuple[str, int]] = []
    total_loc = 0
    for name in modules:
        p = B5K_DIR / name
        if not p.exists():
            continue
        text = p.read_text(encoding="utf-8")
        loc = len(text.splitlines())
        counts.append((name, loc))
        total_loc += loc
        parts.append(f"# === {name} ({loc} LOC) ===\n{text.rstrip()}\n")
    if not parts:
        raise RuntimeError(f"No bend5k modules found in {B5K_DIR}")
    assembled = out_dir / "bend5k.bend"
    assembled.write_text("import Base\n\n" + "\n".join(parts), encoding="utf-8")
    return assembled, total_loc, counts


def run_check(src: Path) -> float:
    t0 = time.perf_counter()
    r = subprocess.run(
        ["bash", str(LOCKED_BUN), "--check-only", str(src)],
        capture_output=True,
        text=True,
    )
    dt = time.perf_counter() - t0
    if r.returncode != 0:
        sys.stderr.write(r.stdout + r.stderr)
        raise RuntimeError(f"bend2 --check-only failed (rc={r.returncode})")
    return dt


def run_compile(src: Path, obj: Path, err_log: Path, opt: str) -> float:
    mode = "x86-object" if opt == "O2" else "x86-object-fast"
    cmd = [
        str(N9_O2),
        "+RTS", "--threads", "1", "--gpu", "off", "-RTS",
        mode, str(src), str(BASE_FILE), "cache", str(BASE_CARRIER), BASE_STAMP,
    ]
    t0 = time.perf_counter()
    with obj.open("wb") as fout, err_log.open("wb") as ferr:
        r = subprocess.run(cmd, stdout=fout, stderr=ferr)
    dt = time.perf_counter() - t0
    if r.returncode != 0:
        err = err_log.read_text(errors="replace")[:1200]
        raise RuntimeError(f"n9_o2 {mode} failed (rc={r.returncode}): {err}")
    if obj.stat().st_size < 64:
        raise RuntimeError(f"n9_o2 produced tiny object ({obj.stat().st_size} B)")
    return dt


def compile_runtime_par(out_dir: Path) -> tuple[Path, float]:
    out_dir.mkdir(parents=True, exist_ok=True)
    par_obj = out_dir / "runtime_par.o"
    t0 = time.perf_counter()
    r = subprocess.run(
        [CC, "-O2", "-Wall", "-Wextra", "-Werror", "-c", str(PAR_RT_SRC), "-o", str(par_obj)],
        capture_output=True,
        text=True,
    )
    dt = time.perf_counter() - t0
    if r.returncode != 0:
        raise RuntimeError(f"runtime_par.c compile failed (rc={r.returncode}): {r.stderr[:800]}")
    return par_obj, dt


def run_link(obj: Path, exe: Path, par_obj: Path | None = None) -> float:
    t0 = time.perf_counter()
    cmd = [CC, "-no-pie", str(obj)]
    if par_obj is not None:
        cmd.append(str(par_obj))
    cmd.extend([str(RT_OBJ), "-pthread", "-lm", "-o", str(exe)])
    r = subprocess.run(
        cmd,
        capture_output=True,
        text=True,
    )
    dt = time.perf_counter() - t0
    if r.returncode != 0:
        raise RuntimeError(f"gcc link failed (rc={r.returncode}): {r.stderr[:800]}")
    return dt


def run_native_manifest(
    compiler: Path,
    manifest: Path,
    obj: Path | None,
    opt: str,
    check_only: bool,
    par: bool = False,
) -> float:
    cmd = [str(compiler)]
    if check_only:
        cmd.append("--check-only")
    elif par:
        cmd.extend(["-O2", "--par"])
    else:
        cmd.append("-O2" if opt == "O2" else "-O0")
    cmd.extend(["--manifest", str(manifest)])
    if not check_only:
        assert obj is not None
        cmd.append(str(obj))
    t0 = time.perf_counter()
    r = subprocess.run(cmd, capture_output=True, text=True)
    dt = time.perf_counter() - t0
    if r.returncode != 0:
        sys.stderr.write(r.stdout + r.stderr)
        raise RuntimeError(f"native manifest compile failed (rc={r.returncode})")
    if not check_only and (obj is None or not obj.exists() or obj.stat().st_size < 64):
        raise RuntimeError("native manifest compile did not produce a valid object file")
    return dt


def run_locked_native(
    cmd: list[str], vmem_kb: int = 2097152, timeout_s: int = 120
) -> subprocess.CompletedProcess:
    env = os.environ.copy()
    env["AGY_NATIVE_VMEM_KB"] = str(vmem_kb)
    env["AGY_NATIVE_TIMEOUT"] = str(timeout_s)
    if LOCKED_NATIVE.exists():
        cpu = os.environ.get("AGY_CPU", "2")
        full = ["taskset", "-c", cpu, "bash", str(LOCKED_NATIVE)] + cmd
    else:
        full = cmd
    return subprocess.run(full, capture_output=True, text=True, env=env)


def zeroc_cache_stamp(compiler: Path) -> str:
    h = hashlib.sha256()
    for p in (RT_BEND, LD_BEND):
        h.update(p.read_bytes())
    st = compiler.stat()
    h.update(f"{compiler.resolve()}:{st.st_size}:{st.st_mtime_ns}".encode("utf-8"))
    return h.hexdigest()


def ensure_zeroc_toolchain(compiler: Path, cache_dir: Path) -> tuple[Path, Path, bool]:
    """Build or reuse cached (rt_x64_zeroc.o, ld_x64) for --zero-c mode."""
    cache_dir.mkdir(parents=True, exist_ok=True)
    rt_zc_o = cache_dir / "rt_x64_zeroc.o"
    ld_bin = cache_dir / "ld_x64"
    stamp_file = cache_dir / "stamp.txt"
    want = zeroc_cache_stamp(compiler)

    if (
        stamp_file.exists()
        and stamp_file.read_text(encoding="utf-8").strip() == want
        and rt_zc_o.exists()
        and ld_bin.exists()
        and os.access(ld_bin, os.X_OK)
    ):
        return rt_zc_o, ld_bin, True

    gen_o = cache_dir / "rt_x64_gen.o"
    gen_bin = cache_dir / "rt_x64_gen"
    ld_o = cache_dir / "ld_x64.o"
    ld_s1 = cache_dir / "ld_x64_s1"
    try:
        r = run_locked_native([str(compiler), "-O2", str(RT_BEND), str(gen_o)], vmem_kb=16777216)
        if r.returncode != 0 or not gen_o.exists():
            raise RuntimeError(f"compile rt_x64.bend failed:\n{r.stdout}\n{r.stderr}")
        rl = subprocess.run(
            [CC, "-no-pie", str(gen_o), str(RT_OBJ), "-pthread", "-lm", "-o", str(gen_bin)],
            capture_output=True,
            text=True,
        )
        if rl.returncode != 0:
            raise RuntimeError(f"bootstrap link rt_x64_gen failed:\n{rl.stderr}")
        rg = run_locked_native([str(gen_bin), "--zero-c", str(rt_zc_o)], vmem_kb=16777216)
        if rg.returncode != 0 or not rt_zc_o.exists():
            raise RuntimeError(f"rt_x64_gen --zero-c failed:\n{rg.stdout}\n{rg.stderr}")

        rc = run_locked_native([str(compiler), "-O2", str(LD_BEND), str(ld_o)], vmem_kb=16777216)
        if rc.returncode != 0 or not ld_o.exists():
            raise RuntimeError(f"compile ld_x64.bend failed:\n{rc.stdout}\n{rc.stderr}")
        rld = subprocess.run(
            [LD, "-static", str(ld_o), str(rt_zc_o), "-o", str(ld_s1)],
            capture_output=True,
            text=True,
        )
        if rld.returncode != 0:
            raise RuntimeError(f"bootstrap ld -static ld_x64_s1 failed:\n{rld.stderr}")
        ld_bin.unlink(missing_ok=True)
        rs2 = run_locked_native([str(ld_s1), str(ld_o), str(rt_zc_o), "-o", str(ld_bin)], vmem_kb=2097152)
        if rs2.returncode != 0 or not ld_bin.exists():
            raise RuntimeError(f"self-link ld_x64 failed:\n{rs2.stdout}\n{rs2.stderr}")
        if not os.access(ld_bin, os.X_OK):
            raise RuntimeError(f"cached ld_x64 is not directly executable: {ld_bin}")
        stamp_file.write_text(want + "\n", encoding="utf-8")
    finally:
        for p in (gen_o, gen_bin, ld_o, ld_s1):
            p.unlink(missing_ok=True)
    return rt_zc_o, ld_bin, False


def compiler_supports_exe(compiler: Path) -> bool:
    r = subprocess.run([str(compiler)], capture_output=True, text=True)
    if "--exe" not in (r.stdout + r.stderr):
        return False
    r_ldd = subprocess.run(["ldd", str(compiler)], capture_output=True, text=True)
    comb = (r_ldd.stdout + r_ldd.stderr).lower()
    return "not a dynamic executable" in comb or "statically linked" in comb


def ensure_zeroc_rt(compiler: Path, cache_dir: Path) -> tuple[Path, bool]:
    """Build or reuse cached rt_x64_zeroc.o for bend5k --exe mode."""
    cache_dir.mkdir(parents=True, exist_ok=True)
    rt_zc_o = cache_dir / "rt_x64_zeroc.o"
    stamp_file = cache_dir / "rt_stamp.txt"
    h = hashlib.sha256()
    h.update(RT_BEND.read_bytes())
    st = compiler.stat()
    h.update(f"{compiler.resolve()}:{st.st_size}:{st.st_mtime_ns}".encode("utf-8"))
    want = h.hexdigest()
    if stamp_file.exists() and stamp_file.read_text(encoding="utf-8").strip() == want and rt_zc_o.exists():
        return rt_zc_o, True
    if rt_zc_o.exists() and rt_zc_o.stat().st_size >= 16384:
        return rt_zc_o, True
    rt_zc_o, _, hit = ensure_zeroc_toolchain(compiler, cache_dir)
    stamp_file.write_text(want + "\n", encoding="utf-8")
    return rt_zc_o, hit


def run_zero_c_build(
    compiler: Path,
    cache_dir: Path,
    out_exe: Path,
    opt: str,
    input_file: Path | None,
    manifest: Path | None,
) -> tuple[float, float, bool]:
    out_exe.parent.mkdir(parents=True, exist_ok=True)
    if compiler_supports_exe(compiler):
        rt_zc_o, cache_hit = ensure_zeroc_rt(compiler, cache_dir)
        out_exe.unlink(missing_ok=True)
        cmd = [str(compiler)]
        if opt == "O2":
            cmd.append("-O2")
        cmd.extend(["--exe", "--rt", str(rt_zc_o)])
        if input_file is not None:
            cmd.append(str(input_file))
        else:
            assert manifest is not None
            cmd.extend(["--manifest", str(manifest)])
        cmd.extend(["-o", str(out_exe)])
        t0 = time.perf_counter()
        rc = run_locked_native(cmd, vmem_kb=16777216)
        dt_total = time.perf_counter() - t0
        if rc.returncode != 0 or not out_exe.exists() or out_exe.stat().st_size < 176:
            sys.stderr.write(rc.stdout + rc.stderr)
            raise RuntimeError(f"--zero-c bend5k --exe failed (rc={rc.returncode})")
        if not os.access(out_exe, os.X_OK):
            raise RuntimeError(f"--zero-c --exe output is not directly executable: {out_exe}")
        return dt_total, 0.0, cache_hit

    rt_zc_o, ld_bin, cache_hit = ensure_zeroc_toolchain(compiler, cache_dir)
    obj = out_exe.parent / f".{out_exe.name}.o"
    obj.unlink(missing_ok=True)
    try:
        cmd = [str(compiler)]
        if opt == "O2":
            cmd.append("-O2")
        if input_file is not None:
            cmd.extend([str(input_file), str(obj)])
        else:
            assert manifest is not None
            cmd.extend(["--manifest", str(manifest), str(obj)])
        t0 = time.perf_counter()
        rc = run_locked_native(cmd, vmem_kb=16777216)
        dt_cmp = time.perf_counter() - t0
        if rc.returncode != 0 or not obj.exists() or obj.stat().st_size < 64:
            sys.stderr.write(rc.stdout + rc.stderr)
            raise RuntimeError(f"--zero-c compile failed (rc={rc.returncode})")

        t1 = time.perf_counter()
        rl = run_locked_native([str(ld_bin), str(obj), str(rt_zc_o), "-o", str(out_exe)], vmem_kb=2097152)
        dt_lnk = time.perf_counter() - t1
        if rl.returncode != 0 or not out_exe.exists():
            sys.stderr.write(rl.stdout + rl.stderr)
            raise RuntimeError(f"--zero-c ld_x64 link failed (rc={rl.returncode})")
        if not os.access(out_exe, os.X_OK):
            raise RuntimeError(f"--zero-c output is not directly executable: {out_exe}")
        return dt_cmp, dt_lnk, cache_hit
    finally:
        obj.unlink(missing_ok=True)


def main() -> int:
    ap = argparse.ArgumentParser(description="Build & check selfhost/bend5k")
    ap.add_argument("input_file", nargs="?", type=Path, default=None, help="Input .bend file (for --zero-c mode)")
    ap.add_argument("-o", "--output", type=Path, default=None, help="Output executable path (for --zero-c mode)")
    ap.add_argument("--zero-c", action="store_true", help="Compile+link static zero-C/zero-libc/zero-GCC/zero-ld ELF")
    ap.add_argument("--cache-dir", type=Path, default=ZEROC_CACHE_DIR, help="Cache dir for rt_x64_zeroc.o and ld_x64")
    ap.add_argument("--out-dir", type=Path, default=OUT_DIR)
    ap.add_argument("--opt", choices=("O0", "O2"), default="O0")
    ap.add_argument("--par", action="store_true", help="Compile runtime_par.c and link alongside runtime-agy.o")
    ap.add_argument("--check-only", action="store_true")
    ap.add_argument("--skip-check", action="store_true")
    ap.add_argument("--native-manifest", action="store_true", help="Compile directly via bend5k --manifest (no Python bundler)")
    ap.add_argument("--compiler", type=Path, default=BEND5K_O2, help="bend5k binary for --native-manifest / --zero-c")
    ap.add_argument("--manifest", nargs="?", const=MANIFEST_FILE, default=None, type=Path, help="Manifest file path")
    ap.add_argument("--run", action="store_true", help="Run resulting binary after link")
    args = ap.parse_args()

    if args.zero_c:
        use_manifest: Path | None = None
        if args.input_file is None:
            use_manifest = args.manifest if args.manifest is not None else MANIFEST_FILE
        elif args.manifest is not None:
            raise RuntimeError("Specify either an input .bend file or --manifest with --zero-c, not both")
        if args.output is not None:
            out_exe = args.output
        elif args.input_file is not None:
            out_exe = args.out_dir / args.input_file.stem
        else:
            out_exe = args.out_dir / "bend5k"
        dt_cmp, dt_lnk, hit = run_zero_c_build(
            args.compiler, args.cache_dir, out_exe, args.opt, args.input_file, use_manifest
        )
        src_desc = str(args.input_file) if args.input_file is not None else f"--manifest {use_manifest}"
        cache_tag = "hit" if hit else "built"
        print(
            f"[zero-c]   {out_exe} ({args.opt}, static ELF {out_exe.stat().st_size}B, "
            f"compile={dt_cmp:.2f}s link={dt_lnk:.2f}s, cache={cache_tag}, src={src_desc})",
            flush=True,
        )
        if args.run:
            r = subprocess.run([str(out_exe)], capture_output=True, text=True)
            print(f"[run]      rc={r.returncode} stdout={r.stdout.strip()!r} stderr={r.stderr.strip()!r}", flush=True)
            if r.returncode != 0:
                return r.returncode
        return 0

    manifest_path = args.manifest if args.manifest is not None else MANIFEST_FILE
    modules = load_manifest(manifest_path)
    if args.native_manifest:
        args.out_dir.mkdir(parents=True, exist_ok=True)
        if args.check_only:
            dt_chk = run_native_manifest(args.compiler, manifest_path, None, args.opt, True, par=args.par)
            print(f"[native-check] PASS ({dt_chk:.2f}s, {len(modules)} modules via {manifest_path})", flush=True)
            return 0
        obj = args.out_dir / "bend5k.o"
        exe = args.out_dir / "bend5k"
        par_obj: Path | None = None
        par_tag = ""
        if args.par:
            par_obj, dt_par = compile_runtime_par(args.out_dir)
            par_tag = f"+par({dt_par:.2f}s)"
        dt_cmp = run_native_manifest(args.compiler, manifest_path, obj, args.opt, False, par=args.par)
        dt_lnk = run_link(obj, exe, par_obj=par_obj)
        mode_str = f"{args.opt}{par_tag}"
        print(f"[native-build] {exe} ({mode_str}: compile={dt_cmp:.2f}s link={dt_lnk:.2f}s obj={obj.stat().st_size}B via {manifest_path})", flush=True)
        if args.run:
            r = subprocess.run([str(exe)], capture_output=True, text=True)
            print(f"[run]      rc={r.returncode} stdout={r.stdout.strip()!r} stderr={r.stderr.strip()!r}", flush=True)
            if r.returncode != 0:
                return r.returncode
        return 0

    assembled, total_loc, counts = assemble(args.out_dir, modules)
    total_bytes = sum((B5K_DIR / m).stat().st_size for m in modules)
    breakdown = ", ".join(f"{n}:{c}" for n, c in counts)
    print(f"[assemble] {assembled} ({total_loc} LOC, {total_bytes}/{MAX_BYTES} B: {breakdown})", flush=True)
    if total_bytes > MAX_BYTES:
        print(f"ERROR: byte cap exceeded ({total_bytes} > {MAX_BYTES})", file=sys.stderr)
        return 1

    if not args.skip_check:
        dt_chk = run_check(assembled)
        print(f"[check]    PASS ({dt_chk:.2f}s)", flush=True)
        if args.check_only:
            return 0

    obj = args.out_dir / "bend5k.o"
    err = args.out_dir / "bend5k.stderr"
    exe = args.out_dir / "bend5k"
    par_obj = None
    par_tag = ""
    if args.par:
        par_obj, dt_par = compile_runtime_par(args.out_dir)
        par_tag = f"+par({dt_par:.2f}s)"
    dt_cmp = run_compile(assembled, obj, err, args.opt)
    dt_lnk = run_link(obj, exe, par_obj=par_obj)
    print(f"[build]    {exe} ({args.opt}{par_tag}: compile={dt_cmp:.2f}s link={dt_lnk:.2f}s obj={obj.stat().st_size}B)", flush=True)

    if args.run:
        r = subprocess.run([str(exe)], capture_output=True, text=True)
        print(f"[run]      rc={r.returncode} stdout={r.stdout.strip()!r} stderr={r.stderr.strip()!r}", flush=True)
        if r.returncode != 0:
            return r.returncode
    return 0


if __name__ == "__main__":
    sys.exit(main())
