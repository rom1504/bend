#!/usr/bin/env python3
"""Automated SIGPROF + objdump ASM Pareto Miner Across All Non-Sealed Bend+C Suites (Wave 25).

Measures 3-run median wall time on CPU 0 (`taskset -c 0`) for:
  - Proven-24 `bend5k_o2 -O2` (+ `runtime-agy.o`, 1 thread, GPU off)
  - `gcc-10 -O2 -ffp-contract=off`
  - `gcc-10 -O3 -march=native -ffp-contract=off`

Runs zero-root `LD_PRELOAD=sigprof_sampler.so` (4 kHz hrtimer SIGPROF) + `objdump -d`
on BOTH `bend5k -O2` and `gcc-10 -O3 -march=native`, attributing hot-PC samples into
7 orthogonal buckets:
  1. RT_ALLOC_RC
  2. CALL_PROLOGUE
  3. SPILL_TRAFFIC
  4. ARRAY_GUARD_DECODE
  5. SCALAR_VS_SIMD
  6. ISEL_ADDR_BRANCH
  7. LANG_ABI_TAX (structural C-vs-Bend type/pointer tax flag)

STRICT SEAL: Never touches `external_c_oracle_w24`.
"""
from __future__ import annotations

import argparse
import concurrent.futures
import datetime
import json
import math
import os
import re
import statistics
import subprocess
import sys
import tempfile
import time
from collections import defaultdict
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parents[3]
BEND5K_DEFAULT = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RUNTIME_DEFAULT = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
SAMPLER_SO_DEFAULT = HERE / "sigprof_sampler.so"
OUT_JSON_DEFAULT = HERE / "pareto_w25.json"

SEALED_FORBIDDEN = "external_c_oracle_w24"

BUCKET_NAMES = [
    "RT_ALLOC_RC",
    "CALL_PROLOGUE",
    "SPILL_TRAFFIC",
    "ARRAY_GUARD_DECODE",
    "SCALAR_VS_SIMD",
    "ISEL_ADDR_BRANCH",
]

# Packed SIMD mnemonics (excluding scalar *ss / *sd ops)
PACKED_SIMD_RE = re.compile(
    r"^(?:v?(?:add|sub|mul|div|sqrt|min|max|fmadd\d*|fmsub\d*|fnmadd\d*|fnmsub\d*|"
    r"movup|movap|movnt|shuf|unpckl|unpckh|blend|cmp|and|andn|or|xor|rcp|rsqrt|dp|"
    r"hadd|hsub|addsub|broadcast|maskmov|gather|scatter|perm|insert|extract)(?:ps|pd|128|256)|"
    r"v?p(?:add|sub|mul|madd|avg|min|max|cmp|and|andn|or|xor|sll|srl|sra|shuf|unpck|"
    r"pack|mov|broadcast|blend|alignr|abs|sign|test|extr|insr|perm|gather|scatter|srlv|sllv|srav)[a-z0-9]*|"
    r"v?(?:movdqu|movdqa|lddqu|cvtdq2ps|cvtps2dq|cvttps2dq|cvtdq2pd|cvtpd2dq|cvtps2pd|cvtpd2ps|"
    r"vzeroupper|vperm2f128|vperm2i128|vinsertf128|vextractf128|vinserti128|vextracti128|"
    r"vpbroadcast[bwdq]|vbroadcastss|vbroadcastsd|vbroadcastf128))$",
    re.IGNORECASE,
)

PROLOGUE_EPILOGUE_MNEMS = {
    "push", "pushq", "pop", "popq", "ret", "retq", "leave", "leaveq", "endbr64",
}


def assert_not_sealed(path: Path) -> None:
    if SEALED_FORBIDDEN in str(path):
        raise RuntimeError(f"STRICT SEAL VIOLATION: refusing to touch {path}")


def discover_default_programs() -> list[dict[str, Any]]:
    programs: list[dict[str, Any]] = []

    # 1. bench/runtime/ (17 families)
    rt_dir = REPO_ROOT / "bench/runtime"
    for d in sorted(rt_dir.iterdir()):
        if not d.is_dir() or d.name.startswith("_"):
            continue
        bend_f = d / "main.bend"
        c_f = d / "main.c"
        if bend_f.exists() and c_f.exists():
            programs.append({
                "suite": "bench_runtime",
                "family": d.name,
                "config": "std",
                "id": f"bench_runtime/{d.name}",
                "bend_file": str(bend_f),
                "c_file": str(c_f),
                "c_args": [],
                "strip_musttail": True,
            })

    # 2. unseen_oracle_w19/ (6 families)
    u19_dir = REPO_ROOT / "research/agy/bend5k/unseen_oracle_w19"
    for c_f in sorted(u19_dir.glob("*.c")):
        fam = c_f.stem
        bend_f = u19_dir / f"{fam}.bend"
        if bend_f.exists():
            programs.append({
                "suite": "unseen_oracle_w19",
                "family": fam,
                "config": "std",
                "id": f"unseen_oracle_w19/{fam}",
                "bend_file": str(bend_f),
                "c_file": str(c_f),
                "c_args": [],
                "strip_musttail": False,
            })

    # 3. eval_split_w20..w23 (8 families x 2 configs = 16 each)
    for w in ("w20", "w21", "w22", "w23"):
        sdir = REPO_ROOT / f"research/agy/bend5k/eval_split_{w}"
        if not sdir.exists():
            continue
        for sub in ("validation", "test_sealed"):
            subdir = sdir / sub
            if not subdir.exists():
                continue
            for c_f in sorted(subdir.glob("*.c")):
                fam = c_f.stem
                for bend_f in sorted(subdir.glob(f"{fam}_*.bend")):
                    cfg = bend_f.stem[len(fam) + 1:]
                    programs.append({
                        "suite": f"eval_split_{w}",
                        "family": f"{w}_{fam}",
                        "config": cfg,
                        "id": f"eval_split_{w}/{sub}/{fam}/{cfg}",
                        "bend_file": str(bend_f),
                        "c_file": str(c_f),
                        "c_args": [cfg],
                        "strip_musttail": False,
                    })

    return programs


def discover_extra_suite(extra_dir: Path) -> list[dict[str, Any]]:
    assert_not_sealed(extra_dir)
    if not extra_dir.exists():
        raise FileNotFoundError(f"Extra suite not found: {extra_dir}")
    suite_name = extra_dir.name
    programs: list[dict[str, Any]] = []
    seen: set[str] = set()

    eval_py = extra_dir / "evaluate.py"
    vendor_dir = extra_dir / "vendor"
    if eval_py.exists() and vendor_dir.exists():
        import importlib.util
        mod_spec = importlib.util.spec_from_file_location(f"eval_{suite_name}", eval_py)
        assert mod_spec and mod_spec.loader
        mod = importlib.util.module_from_spec(mod_spec)
        mod_spec.loader.exec_module(mod)
        for item in getattr(mod, "PROGRAMS", []):
            name = item["name"]
            bend_f = extra_dir / "bend" / f"{name}.bend"
            c_srcs = [str(vendor_dir / s) for s in item["c_srcs"]]
            tax_src = vendor_dir / item["source"] if item.get("source") else Path(c_srcs[0])
            programs.append({
                "suite": suite_name,
                "family": f"{suite_name}_{name}",
                "config": "std",
                "id": f"{suite_name}/{name}",
                "bend_file": str(bend_f),
                "c_file": str(tax_src),
                "c_srcs": c_srcs,
                "c_flags": list(item.get("c_flags", [])),
                "c_args": [],
                "strip_musttail": False,
            })
        return programs

    for c_f in sorted(extra_dir.rglob("*.c")):
        assert_not_sealed(c_f)
        if c_f.name == "main.c" and (c_f.parent / "main.bend").exists():
            fam = c_f.parent.name
            pid = f"{suite_name}/{fam}"
            if pid not in seen:
                seen.add(pid)
                programs.append({
                    "suite": suite_name,
                    "family": f"{suite_name}_{fam}",
                    "config": "std",
                    "id": pid,
                    "bend_file": str(c_f.parent / "main.bend"),
                    "c_file": str(c_f),
                    "c_args": [],
                    "strip_musttail": True,
                })
            continue

        fam = c_f.stem
        exact_bend = c_f.with_suffix(".bend")
        if exact_bend.exists():
            pid = f"{suite_name}/{fam}"
            if pid not in seen:
                seen.add(pid)
                programs.append({
                    "suite": suite_name,
                    "family": f"{suite_name}_{fam}",
                    "config": "std",
                    "id": pid,
                    "bend_file": str(exact_bend),
                    "c_file": str(c_f),
                    "c_args": [],
                    "strip_musttail": False,
                })
        else:
            for bend_f in sorted(c_f.parent.glob(f"{fam}_*.bend")):
                cfg = bend_f.stem[len(fam) + 1:]
                pid = f"{suite_name}/{fam}/{cfg}"
                if pid not in seen:
                    seen.add(pid)
                    programs.append({
                        "suite": suite_name,
                        "family": f"{suite_name}_{fam}",
                        "config": cfg,
                        "id": pid,
                        "bend_file": str(bend_f),
                        "c_file": str(c_f),
                        "c_args": [cfg],
                        "strip_musttail": False,
                    })
    return programs


def detect_lang_abi_tax(c_path: Path) -> dict[str, Any]:
    """Detect C constructs that safe Bend (u32/f32/Arr) cannot directly express."""
    text = c_path.read_text(encoding="utf-8", errors="replace")
    # Strip single-line comments to reduce false positives
    code = re.sub(r"//.*", "", text)
    code = re.sub(r"/\*.*?\*/", "", code, flags=re.S)
    reasons: list[str] = []
    if re.search(r"\b(?:uint8_t|int8_t|unsigned\s+char)\s*\*|\b(?:uint8_t|int8_t|unsigned\s+char)\s+\w+\s*\[", code):
        reasons.append("byte_array_u8")
    if re.search(r"\b(?:uint16_t|int16_t)\s*\*|\b(?:uint16_t|int16_t)\s+\w+\s*\[", code):
        reasons.append("u16_array")
    if re.search(r"\bdouble\b", code):
        reasons.append("f64_double")
    if re.search(r"\b(?:uint64_t|int64_t)\b", code):
        reasons.append("i64_u64")
    if re.search(r"->\s*(?:next|prev|left|right|parent|child)\s*=", code):
        reasons.append("in_place_ptr_mutation")
    return {
        "has_tax": len(reasons) > 0,
        "reasons": reasons,
    }


def run_cmd(
    cmd: list[str],
    cwd: Path | None = None,
    timeout_s: float = 90.0,
    env: dict[str, str] | None = None,
) -> tuple[bool, str, str]:
    try:
        p = subprocess.run(
            cmd, cwd=cwd, capture_output=True, text=True, timeout=timeout_s, env=env
        )
    except subprocess.TimeoutExpired:
        return False, "", f"TIMEOUT after {timeout_s}s"
    if p.returncode != 0:
        err = (p.stderr or p.stdout or "").strip()
        return False, p.stdout.strip(), f"EXIT {p.returncode}: {err[:300]}"
    return True, p.stdout.strip(), ""


def compile_program(
    spec: dict[str, Any],
    idx: int,
    tdir: Path,
    compiler: Path,
    runtime: Path,
) -> dict[str, Any]:
    tag = f"p{idx:03d}_{re.sub(r'[^a-zA-Z0-9_]+', '_', spec['id'])}"
    bend_src = Path(spec["bend_file"])
    c_src = Path(spec["c_file"])
    assert_not_sealed(bend_src)
    assert_not_sealed(c_src)

    bend_obj = tdir / f"{tag}_bend.o"
    bend_bin = tdir / f"{tag}_bend"
    co2_bin = tdir / f"{tag}_co2"
    co3_bin = tdir / f"{tag}_co3"

    c_build_src = c_src
    if spec.get("strip_musttail"):
        src_txt = c_src.read_text(encoding="utf-8", errors="replace")
        if "musttail" in src_txt:
            c_build_src = tdir / f"{tag}_clean.c"
            c_build_src.write_text(
                src_txt.replace("__attribute__((musttail))", ""), encoding="utf-8"
            )

    ok_b, _, err_b = run_cmd(
        [str(compiler), "-O2", str(bend_src), "-o", str(bend_obj)],
        cwd=REPO_ROOT,
        timeout_s=90.0,
    )
    if not ok_b:
        return {"ok": False, "stage": "bend_compile", "error": err_b}

    ok_l, _, err_l = run_cmd(
        ["gcc-10", "-O2", str(bend_obj), str(runtime), "-lm", "-lpthread", "-o", str(bend_bin)],
        timeout_s=30.0,
    )
    if not ok_l:
        return {"ok": False, "stage": "bend_link", "error": err_l}

    c_sources = list(spec.get("c_srcs") or [str(c_build_src)])
    c_flags = list(spec.get("c_flags") or [])

    ok_c2, _, err_c2 = run_cmd(
        ["gcc-10", "-O2", "-ffp-contract=off", *c_flags, *c_sources, "-lm", "-o", str(co2_bin)],
        timeout_s=30.0,
    )
    if not ok_c2:
        return {"ok": False, "stage": "c_o2_compile", "error": err_c2}

    ok_c3, _, err_c3 = run_cmd(
        ["gcc-10", "-O3", "-march=native", "-ffp-contract=off", *c_flags, *c_sources, "-lm", "-o", str(co3_bin)],
        timeout_s=30.0,
    )
    if not ok_c3:
        return {"ok": False, "stage": "c_o3_compile", "error": err_c3}

    return {
        "ok": True,
        "tag": tag,
        "bend_bin": str(bend_bin),
        "co2_bin": str(co2_bin),
        "co3_bin": str(co3_bin),
    }


def time_binary(
    cmd: list[str],
    cpu_pin: str,
    runs: int,
    timeout_s: float = 120.0,
) -> tuple[bool, str, list[float], float | None, str]:
    full = (["taskset", "-c", cpu_pin] if cpu_pin else []) + cmd
    t0 = time.perf_counter()
    ok, out0, err = run_cmd(full, timeout_s=timeout_s)
    t1 = time.perf_counter()
    if not ok:
        return False, "", [], None, f"run0_failed: {err}"
    first_ms = (t1 - t0) * 1000.0

    times: list[float] = []
    if first_ms >= 1000.0:
        # Long benchmark: count first run as run 1 to avoid wasting 10-45s on redundant warmup
        times.append(round(first_ms, 2))
        rem = runs - 1
    else:
        # Fast benchmark: first run was warmup, now do `runs` timed runs
        rem = runs

    def norm_chk(s: str) -> str:
        toks = s.strip().split()
        if len(toks) == 2 and toks[0].isdigit():
            try:
                float(toks[1])
                return toks[0]
            except ValueError:
                pass
        return s.strip()

    chk0 = norm_chk(out0)
    for _ in range(rem):
        ta = time.perf_counter()
        ok, out, err = run_cmd(full, timeout_s=timeout_s)
        tb = time.perf_counter()
        if not ok:
            return False, chk0, times, None, f"run_failed: {err}"
        chk = norm_chk(out)
        if chk != chk0:
            return False, chk0, times, None, f"nondeterministic: {chk0!r} vs {chk!r}"
        times.append(round((tb - ta) * 1000.0, 2))

    return True, chk0, times, round(statistics.median(times), 2), ""


def parse_objdump(exe_path: str) -> tuple[dict[int, dict[str, Any]], dict[str, list[dict[str, Any]]]]:
    """Parse `objdump -d` into addr -> insn dict and fn -> ordered insn list."""
    out = subprocess.check_output(["objdump", "-d", exe_path], text=True)
    by_addr: dict[int, dict[str, Any]] = {}
    by_fn: dict[str, list[dict[str, Any]]] = defaultdict(list)
    cur_fn = "<unknown>"
    fn_re = re.compile(r"^[0-9a-f]+ <(.+)>:$")
    insn_re = re.compile(r"^\s*([0-9a-f]+):\s+([0-9a-f ]+?)\t(.+)$")

    for line in out.splitlines():
        m = fn_re.match(line)
        if m:
            cur_fn = m.group(1)
            continue
        m = insn_re.match(line)
        if not m:
            continue
        addr = int(m.group(1), 16)
        raw_text = m.group(3).strip()
        # Split mnemonic and operands (ignore # comments for mnem/ops)
        no_cmt = raw_text.split("#", 1)[0].strip()
        parts = no_cmt.split(None, 1)
        mnem = parts[0] if parts else ""
        ops = parts[1].strip() if len(parts) > 1 else ""
        # Handle prefixes like `lock`, `rep`, `repz`, `data16`
        prefix = ""
        if mnem in ("lock", "rep", "repz", "repne", "data16", "rex.W") and ops:
            prefix = mnem
            p2 = ops.split(None, 1)
            mnem = p2[0]
            ops = p2[1].strip() if len(p2) > 1 else ""

        rec = {
            "addr": addr,
            "fn": cur_fn,
            "idx": len(by_fn[cur_fn]),
            "prefix": prefix,
            "mnem": mnem,
            "ops": ops,
            "text": raw_text,
        }
        by_addr[addr] = rec
        by_fn[cur_fn].append(rec)

    return by_addr, by_fn


def run_sigprof(
    cmd: list[str],
    sampler_so: Path,
    cpu_pin: str,
    prof_path: Path,
    est_ms: float,
    min_samples: int = 180,
    max_repeats: int = 35,
    max_wall_s: float = 3.5,
) -> dict[str, Any]:
    """Run binary under LD_PRELOAD=sigprof_sampler.so, repeating fast binaries to accumulate samples."""
    full = (["taskset", "-c", cpu_pin] if cpu_pin else []) + cmd
    env = os.environ.copy()
    env["LD_PRELOAD"] = str(sampler_so)
    env["SIGPROF_OUT"] = str(prof_path)
    env["SIGPROF_USEC"] = "250"

    pc_counts: dict[int, int] = defaultdict(int)
    ext_counts: dict[str, int] = defaultdict(int)
    total_samples = 0
    main_samples = 0
    ext_samples = 0
    overflow_samples = 0
    repeats = 0
    t_start = time.perf_counter()

    while True:
        if prof_path.exists():
            prof_path.unlink()
        ok, _, err = run_cmd(full, timeout_s=120.0, env=env)
        repeats += 1
        if not ok:
            return {"ok": False, "error": f"sigprof run failed: {err}"}
        if prof_path.exists():
            for line in prof_path.read_text(encoding="utf-8", errors="replace").splitlines():
                if line.startswith("# total_samples "):
                    total_samples += int(line.split()[2])
                elif line.startswith("# main_samples "):
                    main_samples += int(line.split()[2])
                elif line.startswith("# ext_samples "):
                    ext_samples += int(line.split()[2])
                elif line.startswith("# overflow_samples "):
                    overflow_samples += int(line.split()[2])
                elif line.startswith("# ext "):
                    parts = line.split()
                    if len(parts) >= 4:
                        ext_counts[parts[2]] += int(parts[3])
                elif line.startswith("0x"):
                    parts = line.split()
                    pc_counts[int(parts[0], 16)] += int(parts[1])

        elapsed = time.perf_counter() - t_start
        if main_samples >= min_samples:
            break
        if repeats >= max_repeats:
            break
        if elapsed >= max_wall_s:
            break
        if est_ms >= 500.0 and repeats >= 1:
            break

    return {
        "ok": True,
        "repeats": repeats,
        "total_samples": total_samples,
        "main_samples": main_samples,
        "ext_samples": ext_samples,
        "overflow_samples": overflow_samples,
        "ext_breakdown": dict(ext_counts),
        "pc_counts": dict(pc_counts),
    }


def load_runtime_symbols(runtime_o: Path) -> set[str]:
    """Extract all defined text symbols from runtime-agy.o so RT_ALLOC_RC catches every helper."""
    syms: set[str] = {"malloc", "free", "calloc", "realloc", "mmap", "munmap"}
    try:
        out = subprocess.check_output(["nm", "--defined-only", str(runtime_o)], text=True)
        for line in out.splitlines():
            parts = line.split()
            if len(parts) >= 3 and parts[1] in ("T", "t", "W", "w"):
                syms.add(parts[2])
    except Exception:
        pass
    return syms


def mark_inline_patterns(
    by_fn: dict[str, list[dict[str, Any]]],
    rt_syms: set[str],
) -> tuple[set[int], set[int]]:
    """Identify (inline_rt_addrs, array_guard_addrs) in Bend functions."""
    rt_addrs: set[int] = set()
    guard_addrs: set[int] = set()
    for fn, insns in by_fn.items():
        if fn in rt_syms or fn.startswith("p111_rt"):
            continue
        n = len(insns)
        for i, ins in enumerate(insns):
            m = ins["mnem"]
            ops = ins["ops"]
            # Inline slab bump-alloc check: `cmp $0x7ff8, %r` / `$0x7ff0` / `$0x7fe8` + `ja`/`jae`
            if m in ("cmp", "cmpq") and re.search(r"\$0x7f[ef][0-9a-f],", ops):
                for j in range(max(0, i - 2), min(n, i + 4)):
                    rt_addrs.add(insns[j]["addr"])
                continue
            # Inline RC check / tag-based refcount ops (e.g., `lock xadd`, `lock add`, `lock sub`)
            if ins["prefix"] == "lock":
                rt_addrs.add(ins["addr"])
                continue
            # Call to runtime helper
            if m in ("call", "callq"):
                cm = re.search(r"<([^>]+)>", ops)
                if cm:
                    tgt = cm.group(1).split("@", 1)[0]
                    if tgt in rt_syms or tgt.startswith("p111_rt"):
                        rt_addrs.add(ins["addr"])
                continue

            # Pattern A: array tag decode `shr $0x38, %r` -> `and $0x7f` -> `cmp $0x6` -> `jne`
            if m in ("shr", "shrq") and "$0x38," in ops:
                for j in range(max(0, i - 1), min(n, i + 5)):
                    guard_addrs.add(insns[j]["addr"])
            # Pattern B: array log2-len decode `shr $0x28, %r` -> `and $0x1f` -> `shl %cl` -> `sub $0x1`
            elif m in ("shr", "shrq") and "$0x28," in ops:
                for j in range(max(0, i - 1), min(n, i + 6)):
                    guard_addrs.add(insns[j]["addr"])
            # Pattern C: 40-bit pointer / indirect-header decode:
            # `shl $0x18, %r` followed by `shr $0x18, %r` and `test`/`jns`
            elif m in ("shl", "shlq") and "$0x18," in ops:
                if i + 1 < n and insns[i + 1]["mnem"] in ("shr", "shrq") and "$0x18," in insns[i + 1]["ops"]:
                    for j in range(max(0, i - 1), min(n, i + 7)):
                        guard_addrs.add(insns[j]["addr"])
            # Pattern D: array bounds check `cmp %r/%mem, %r` (non-immediate) + `jae`/`ja`
            elif m in ("jae", "ja") and i > 0 and insns[i - 1]["mnem"] in ("cmp", "cmpq", "cmpl"):
                prev_ops = insns[i - 1]["ops"]
                if "$" not in prev_ops:
                    guard_addrs.add(insns[i - 1]["addr"])
                    guard_addrs.add(ins["addr"])
    return rt_addrs, guard_addrs


def classify_bend_insn(
    ins: dict[str, Any],
    rt_syms: set[str],
    inline_rt_addrs: set[int],
    guard_addrs: set[int],
) -> str:
    fn = ins["fn"]
    mnem = ins["mnem"]
    ops = ins["ops"]

    # 1. RT_ALLOC_RC
    if fn in rt_syms or fn.startswith("p111_rt") or fn.startswith("bend_rt"):
        return "RT_ALLOC_RC"
    if ins["addr"] in inline_rt_addrs:
        return "RT_ALLOC_RC"

    # 2. CALL_PROLOGUE
    if mnem in ("call", "callq"):
        return "CALL_PROLOGUE"
    if mnem in PROLOGUE_EPILOGUE_MNEMS:
        return "CALL_PROLOGUE"
    if mnem in ("sub", "subq", "add", "addq") and ops.endswith(",%rsp"):
        return "CALL_PROLOGUE"
    if mnem in ("mov", "movq") and ops in ("%rsp,%rbp", "%rbp,%rsp"):
        return "CALL_PROLOGUE"

    # 3. SPILL_TRAFFIC (stack-slot memory access via %rbp or %rsp)
    if "(%rbp)" in ops or "(%rsp)" in ops:
        return "SPILL_TRAFFIC"

    # 4. ARRAY_GUARD_DECODE
    if ins["addr"] in guard_addrs:
        return "ARRAY_GUARD_DECODE"

    # 5. Residual (SCALAR_VS_SIMD adjustment applied after comparing with C-O3)
    return "ISEL_ADDR_BRANCH"


def analyze_c_o3_profile(
    prof: dict[str, Any],
    by_addr: dict[int, dict[str, Any]],
) -> dict[str, Any]:
    matched = 0
    simd_samples = 0
    fn_counts: dict[str, int] = defaultdict(int)
    for pc, cnt in prof["pc_counts"].items():
        ins = by_addr.get(pc)
        if not ins:
            continue
        matched += cnt
        fn_counts[ins["fn"]] += cnt
        if PACKED_SIMD_RE.match(ins["mnem"]):
            simd_samples += cnt

    total_main = prof["main_samples"]
    match_rate = (matched / total_main) if total_main > 0 else 0.0
    simd_frac = (simd_samples / matched) if matched > 0 else 0.0
    top_fns = sorted(fn_counts.items(), key=lambda x: -x[1])[:5]
    return {
        "main_samples": total_main,
        "ext_samples": prof["ext_samples"],
        "matched_samples": matched,
        "match_rate": round(match_rate, 4),
        "simd_samples": simd_samples,
        "simd_frac": round(simd_frac, 4),
        "top_fns": [{"fn": f, "samples": c, "pct": round(100.0 * c / matched, 1) if matched else 0.0} for f, c in top_fns],
    }


def analyze_bend_profile(
    prof: dict[str, Any],
    by_addr: dict[int, dict[str, Any]],
    by_fn: dict[str, list[dict[str, Any]]],
    c_o3_simd_frac: float,
    rt_syms: set[str],
) -> dict[str, Any]:
    inline_rt_addrs, guard_addrs = mark_inline_patterns(by_fn, rt_syms)
    buckets: dict[str, float] = {b: 0.0 for b in BUCKET_NAMES}
    fn_counts: dict[str, int] = defaultdict(int)
    matched = 0
    bend_simd_samples = 0

    for pc, cnt in prof["pc_counts"].items():
        ins = by_addr.get(pc)
        if not ins:
            continue
        matched += cnt
        fn_counts[ins["fn"]] += cnt
        if PACKED_SIMD_RE.match(ins["mnem"]):
            bend_simd_samples += cnt
        b = classify_bend_insn(ins, rt_syms, inline_rt_addrs, guard_addrs)
        buckets[b] += cnt

    # External libc/libm samples: attribute libc malloc/free to RT_ALLOC_RC? Keep main_samples clean
    # and report ext_samples separately.
    total_main = prof["main_samples"]
    match_rate = (matched / total_main) if total_main > 0 else 0.0
    bend_simd_frac = (bend_simd_samples / matched) if matched > 0 else 0.0

    # SCALAR_VS_SIMD attribution:
    # When gcc -O3 spends >= 30% of samples in packed SIMD and bend5k < 15% packed SIMD,
    # attribute `c_o3_simd_frac` of Bend's residual ISEL_ADDR_BRANCH share to SCALAR_VS_SIMD.
    simd_gap_flag = (c_o3_simd_frac >= 0.30) and (bend_simd_frac < 0.15)
    if simd_gap_flag and buckets["ISEL_ADDR_BRANCH"] > 0:
        move = buckets["ISEL_ADDR_BRANCH"] * min(1.0, c_o3_simd_frac)
        buckets["SCALAR_VS_SIMD"] += move
        buckets["ISEL_ADDR_BRANCH"] -= move

    bucket_fracs = {
        b: round((buckets[b] / matched), 4) if matched > 0 else 0.0
        for b in BUCKET_NAMES
    }
    top_fns = sorted(fn_counts.items(), key=lambda x: -x[1])[:6]

    # Top hot PCs for diagnostics
    top_pcs = []
    for pc, cnt in sorted(prof["pc_counts"].items(), key=lambda x: -x[1])[:10]:
        ins = by_addr.get(pc)
        if ins:
            top_pcs.append({
                "addr": hex(pc),
                "fn": ins["fn"],
                "samples": cnt,
                "insn": ins["text"],
                "bucket": classify_bend_insn(ins, rt_syms, inline_rt_addrs, guard_addrs),
            })

    return {
        "main_samples": total_main,
        "ext_samples": prof["ext_samples"],
        "ext_breakdown": prof["ext_breakdown"],
        "matched_samples": matched,
        "match_rate": round(match_rate, 4),
        "bend_simd_frac": round(bend_simd_frac, 4),
        "simd_gap_flag": simd_gap_flag,
        "bucket_samples": {b: round(buckets[b], 2) for b in BUCKET_NAMES},
        "bucket_fracs": bucket_fracs,
        "top_fns": [{"fn": f, "samples": c, "pct": round(100.0 * c / matched, 1) if matched else 0.0} for f, c in top_fns],
        "top_pcs": top_pcs,
    }


def aggregate_pareto(records: list[dict[str, Any]]) -> dict[str, Any]:
    ok_recs = [r for r in records if r.get("status") == "OK"]

    # Group by family so each family has equal weight (55 families)
    by_fam: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for r in ok_recs:
        by_fam[r["family"]].append(r)

    family_summaries: list[dict[str, Any]] = []
    total_log_gap = 0.0
    total_ms_gap = 0.0
    bucket_log_weight = {b: 0.0 for b in BUCKET_NAMES}
    bucket_ms_weight = {b: 0.0 for b in BUCKET_NAMES}
    bucket_fam_affected = {b: 0 for b in BUCKET_NAMES}
    bucket_fam_dominant = {b: 0 for b in BUCKET_NAMES}
    lang_tax_fams = 0
    lang_tax_log_gap = 0.0
    simd_gap_fams = 0

    for fam, cfgs in sorted(by_fam.items()):
        r_o3_vals = [c["ratio_vs_c_o3"] for c in cfgs if c["ratio_vs_c_o3"] > 0]
        r_o2_vals = [c["ratio_vs_c_o2"] for c in cfgs if c["ratio_vs_c_o2"] > 0]
        fam_r_o3 = math.exp(sum(math.log(v) for v in r_o3_vals) / len(r_o3_vals))
        fam_r_o2 = math.exp(sum(math.log(v) for v in r_o2_vals) / len(r_o2_vals))
        fam_bend_ms = statistics.mean(c["bend_ms"] for c in cfgs)
        fam_co3_ms = statistics.mean(c["c_o3_ms"] for c in cfgs)
        fam_co2_ms = statistics.mean(c["c_o2_ms"] for c in cfgs)

        log_gap = max(0.0, math.log(fam_r_o3))
        ms_gap = max(0.0, fam_bend_ms - fam_co3_ms)
        total_log_gap += log_gap
        total_ms_gap += ms_gap

        avg_fracs = {
            b: sum(c["bend_profile"]["bucket_fracs"][b] for c in cfgs) / len(cfgs)
            for b in BUCKET_NAMES
        }
        has_lang_tax = any(c["lang_abi_tax"]["has_tax"] for c in cfgs)
        lang_reasons = sorted({r for c in cfgs for r in c["lang_abi_tax"]["reasons"]})
        has_simd_gap = any(c["bend_profile"]["simd_gap_flag"] for c in cfgs)
        if has_lang_tax:
            lang_tax_fams += 1
            lang_tax_log_gap += log_gap
        if has_simd_gap:
            simd_gap_fams += 1

        dom_bucket = max(BUCKET_NAMES, key=lambda b: avg_fracs[b])
        if log_gap > 0.05:
            bucket_fam_dominant[dom_bucket] += 1

        for b in BUCKET_NAMES:
            bucket_log_weight[b] += log_gap * avg_fracs[b]
            bucket_ms_weight[b] += ms_gap * avg_fracs[b]
            if avg_fracs[b] >= 0.10 and log_gap > 0.05:
                bucket_fam_affected[b] += 1

        family_summaries.append({
            "family": fam,
            "suite": cfgs[0]["suite"],
            "configs": len(cfgs),
            "bend_ms": round(fam_bend_ms, 2),
            "c_o2_ms": round(fam_co2_ms, 2),
            "c_o3_ms": round(fam_co3_ms, 2),
            "ratio_vs_c_o2": round(fam_r_o2, 4),
            "ratio_vs_c_o3": round(fam_r_o3, 4),
            "log_gap": round(log_gap, 4),
            "ms_gap": round(ms_gap, 2),
            "dominant_bucket": dom_bucket,
            "bucket_fracs": {b: round(avg_fracs[b], 4) for b in BUCKET_NAMES},
            "c_o3_simd_frac": round(sum(c["c_o3_profile"]["simd_frac"] for c in cfgs) / len(cfgs), 4),
            "simd_gap_flag": has_simd_gap,
            "lang_abi_tax": {"has_tax": has_lang_tax, "reasons": lang_reasons},
        })

    n_fams = len(family_summaries)
    geomean_o2 = math.exp(sum(math.log(f["ratio_vs_c_o2"]) for f in family_summaries) / n_fams) if n_fams else 0.0
    geomean_o3 = math.exp(sum(math.log(f["ratio_vs_c_o3"]) for f in family_summaries) / n_fams) if n_fams else 0.0

    ranked_buckets = []
    for b in BUCKET_NAMES:
        log_pct = (100.0 * bucket_log_weight[b] / total_log_gap) if total_log_gap > 0 else 0.0
        ms_pct = (100.0 * bucket_ms_weight[b] / total_ms_gap) if total_ms_gap > 0 else 0.0
        ranked_buckets.append({
            "bucket": b,
            "log_gap_weight": round(bucket_log_weight[b], 4),
            "log_gap_share_pct": round(log_pct, 2),
            "ms_gap_weight": round(bucket_ms_weight[b], 2),
            "ms_gap_share_pct": round(ms_pct, 2),
            "families_affected_ge10pct": bucket_fam_affected[b],
            "families_dominant": bucket_fam_dominant[b],
        })
    ranked_buckets.sort(key=lambda x: -x["log_gap_weight"])

    # Suite-level geomeans
    by_suite: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for f in family_summaries:
        by_suite[f["suite"]].append(f)
    suite_summary = {}
    for s, fs in sorted(by_suite.items()):
        suite_summary[s] = {
            "families": len(fs),
            "geomean_vs_c_o2": round(math.exp(sum(math.log(x["ratio_vs_c_o2"]) for x in fs) / len(fs)), 4),
            "geomean_vs_c_o3": round(math.exp(sum(math.log(x["ratio_vs_c_o3"]) for x in fs) / len(fs)), 4),
            "beating_o2": sum(1 for x in fs if x["ratio_vs_c_o2"] < 1.0),
            "beating_o3": sum(1 for x in fs if x["ratio_vs_c_o3"] < 1.0),
        }

    return {
        "families_total": n_fams,
        "programs_ok": len(ok_recs),
        "programs_skipped": len(records) - len(ok_recs),
        "family_geomean_vs_c_o2": round(geomean_o2, 4),
        "family_geomean_vs_c_o3": round(geomean_o3, 4),
        "total_log_gap": round(total_log_gap, 4),
        "total_ms_gap": round(total_ms_gap, 2),
        "pareto_ranked_buckets": ranked_buckets,
        "lang_abi_tax_summary": {
            "families_with_tax": lang_tax_fams,
            "families_total": n_fams,
            "log_gap_in_taxed_families_pct": round(100.0 * lang_tax_log_gap / total_log_gap, 2) if total_log_gap > 0 else 0.0,
        },
        "simd_gap_families": simd_gap_fams,
        "suite_summary": suite_summary,
        "family_summaries": sorted(family_summaries, key=lambda x: -x["ratio_vs_c_o3"]),
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--bend5k", type=Path, default=BEND5K_DEFAULT)
    ap.add_argument("--runtime", type=Path, default=RUNTIME_DEFAULT)
    ap.add_argument("--sampler-so", type=Path, default=SAMPLER_SO_DEFAULT)
    ap.add_argument("--cpu-pin", default="0")
    ap.add_argument("--runs", type=int, default=3)
    ap.add_argument("--compile-jobs", type=int, default=4)
    ap.add_argument("--suites", nargs="*", default=None, help="Filter default suites by name")
    ap.add_argument("--extra-suite", action="append", default=[], help="Additional non-sealed suite dir(s)")
    ap.add_argument("--resume", type=Path, default=None, help="Resume from existing JSON, reusing OK entries")
    ap.add_argument("--work-dir", type=Path, default=None, help="Private temp build dir (avoid /tmp/agy_* collisions)")
    ap.add_argument("--out-json", type=Path, default=OUT_JSON_DEFAULT)
    args = ap.parse_args()

    if not args.sampler_so.exists():
        raise FileNotFoundError(f"Missing sampler shared lib: {args.sampler_so}")

    programs = discover_default_programs()
    if args.suites:
        allowed = set(args.suites)
        programs = [p for p in programs if p["suite"] in allowed]
    for ex in args.extra_suite:
        programs.extend(discover_extra_suite(Path(ex).resolve()))

    # Order fast suites first, long bench_runtime last so incremental progress is rapid
    programs.sort(key=lambda p: (1 if p["suite"] == "bench_runtime" else 0, p["id"]))

    cached_ok: dict[str, dict[str, Any]] = {}
    if args.resume and args.resume.exists():
        prev = json.loads(args.resume.read_text(encoding="utf-8"))
        for r in prev.get("programs", []):
            if r.get("status") == "OK":
                cached_ok[r["id"]] = r
        print(f"[mine_pareto] Resuming with {len(cached_ok)} already-OK programs from {args.resume}.", flush=True)

    rt_syms = load_runtime_symbols(args.runtime)
    print(f"[mine_pareto] Loaded {len(rt_syms)} runtime symbols from {args.runtime.name}.", flush=True)
    print(f"[mine_pareto] Discovered {len(programs)} programs across {len({p['family'] for p in programs})} families.", flush=True)

    records_by_id: dict[str, dict[str, Any]] = dict(cached_ok)
    todo_programs = [(i, p) for i, p in enumerate(programs) if p["id"] not in cached_ok]
    t_all = time.perf_counter()

    def write_checkpoint() -> dict[str, Any]:
        ordered = [records_by_id[p["id"]] for p in programs if p["id"] in records_by_id]
        summary = aggregate_pareto(ordered)
        payload = {
            "meta": {
                "generated_at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
                "compiler": str(args.bend5k),
                "runtime": str(args.runtime),
                "cpu_pin": args.cpu_pin,
                "runs": args.runs,
                "elapsed_s": round(time.perf_counter() - t_all, 1),
            },
            "summary": summary,
            "programs": ordered,
        }
        tmp_out = args.out_json.with_suffix(".json.tmp")
        tmp_out.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
        tmp_out.replace(args.out_json)
        return summary

    base_tmp = str(args.work_dir) if args.work_dir else None
    if args.work_dir:
        args.work_dir.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="pareto_w25_build_", dir=base_tmp) as td:
        tdir = Path(td)

        # Phase 1: Parallel compilation of remaining programs
        print(f"[mine_pareto] Compiling {len(todo_programs)} Bend+C pairs with {args.compile_jobs} workers in {tdir}...", flush=True)
        compiled: dict[int, dict[str, Any]] = {}
        with concurrent.futures.ThreadPoolExecutor(max_workers=args.compile_jobs) as pool:
            futs = {
                pool.submit(compile_program, spec, i, tdir, args.bend5k, args.runtime): i
                for i, spec in todo_programs
            }
            for fut in concurrent.futures.as_completed(futs):
                i = futs[fut]
                compiled[i] = fut.result()

        compile_ok = sum(1 for v in compiled.values() if v.get("ok"))
        print(f"[mine_pareto] Compiled {compile_ok}/{len(todo_programs)} pairs in {time.perf_counter() - t_all:.1f}s.", flush=True)

        # Phase 2: Sequential CPU-0 timing + SIGPROF + objdump analysis
        for done_idx, (i, spec) in enumerate(todo_programs, 1):
            pid = spec["id"]
            c_res = compiled[i]
            lang_tax = detect_lang_abi_tax(Path(spec["c_file"]))

            if not c_res.get("ok"):
                rec = {
                    **spec,
                    "status": "SKIPPED",
                    "skip_reason": f"{c_res.get('stage')}: {c_res.get('error')}",
                    "lang_abi_tax": lang_tax,
                }
                records_by_id[pid] = rec
                write_checkpoint()
                print(f"[{done_idx:02d}/{len(todo_programs)}] SKIP {pid}: {rec['skip_reason']}", flush=True)
                continue

            bend_cmd = [c_res["bend_bin"], "+RTS", "--threads", "1", "--gpu", "off", "-RTS"]
            co2_cmd = [c_res["co2_bin"]] + spec["c_args"]
            co3_cmd = [c_res["co3_bin"]] + spec["c_args"]

            ok_b, out_b, raw_b, med_b, err_b = time_binary(bend_cmd, args.cpu_pin, args.runs)
            ok_2, out_2, raw_2, med_2, err_2 = time_binary(co2_cmd, args.cpu_pin, args.runs)
            ok_3, out_3, raw_3, med_3, err_3 = time_binary(co3_cmd, args.cpu_pin, args.runs)

            if not (ok_b and ok_2 and ok_3):
                rec = {
                    **spec,
                    "status": "SKIPPED",
                    "skip_reason": f"runtime_err bend=({ok_b},{err_b}) c_o2=({ok_2},{err_2}) c_o3=({ok_3},{err_3})",
                    "lang_abi_tax": lang_tax,
                }
                records_by_id[pid] = rec
                write_checkpoint()
                print(f"[{done_idx:02d}/{len(todo_programs)}] SKIP {pid}: {rec['skip_reason']}", flush=True)
                continue

            if not (out_b == out_2 == out_3):
                rec = {
                    **spec,
                    "status": "SKIPPED",
                    "skip_reason": f"checksum_mismatch bend={out_b!r} c_o2={out_2!r} c_o3={out_3!r}",
                    "lang_abi_tax": lang_tax,
                }
                records_by_id[pid] = rec
                write_checkpoint()
                print(f"[{done_idx:02d}/{len(todo_programs)}] SKIP {pid}: {rec['skip_reason']}", flush=True)
                continue

            # SIGPROF + objdump on BOTH bend5k -O2 and gcc -O3 -march=native
            bend_prof_path = tdir / f"{c_res['tag']}_bend.prof"
            co3_prof_path = tdir / f"{c_res['tag']}_co3.prof"

            bend_prof_raw = run_sigprof(bend_cmd, args.sampler_so, args.cpu_pin, bend_prof_path, med_b or 0.0)
            co3_prof_raw = run_sigprof(co3_cmd, args.sampler_so, args.cpu_pin, co3_prof_path, med_3 or 0.0)

            if not (bend_prof_raw.get("ok") and co3_prof_raw.get("ok")):
                rec = {
                    **spec,
                    "status": "SKIPPED",
                    "skip_reason": f"sigprof_err bend={bend_prof_raw.get('error')} co3={co3_prof_raw.get('error')}",
                    "lang_abi_tax": lang_tax,
                }
                records_by_id[pid] = rec
                write_checkpoint()
                print(f"[{done_idx:02d}/{len(todo_programs)}] SKIP {pid}: {rec['skip_reason']}", flush=True)
                continue

            bend_addr, bend_fn = parse_objdump(c_res["bend_bin"])
            co3_addr, _ = parse_objdump(c_res["co3_bin"])

            c_o3_analysis = analyze_c_o3_profile(co3_prof_raw, co3_addr)
            bend_analysis = analyze_bend_profile(
                bend_prof_raw, bend_addr, bend_fn, c_o3_analysis["simd_frac"], rt_syms
            )

            r_o2 = round(med_b / med_2, 4) if (med_b and med_2 and med_2 > 0) else 0.0
            r_o3 = round(med_b / med_3, 4) if (med_b and med_3 and med_3 > 0) else 0.0

            rec = {
                **spec,
                "status": "OK",
                "checksum": out_b,
                "bend_ms": med_b,
                "c_o2_ms": med_2,
                "c_o3_ms": med_3,
                "raw_bend_ms": raw_b,
                "raw_c_o2_ms": raw_2,
                "raw_c_o3_ms": raw_3,
                "ratio_vs_c_o2": r_o2,
                "ratio_vs_c_o3": r_o3,
                "lang_abi_tax": lang_tax,
                "bend_profile": bend_analysis,
                "c_o3_profile": c_o3_analysis,
            }
            records_by_id[pid] = rec
            write_checkpoint()

            dom = max(BUCKET_NAMES, key=lambda b: bend_analysis["bucket_fracs"][b])
            dom_pct = 100.0 * bend_analysis["bucket_fracs"][dom]
            print(
                f"[{done_idx:02d}/{len(todo_programs)}] {pid:46s} | bend={med_b:8.2f}ms | O3={med_3:8.2f}ms ({r_o3:5.2f}x) | "
                f"samp={bend_analysis['matched_samples']:5d}({100*bend_analysis['match_rate']:5.1f}%) | "
                f"dom={dom}({dom_pct:4.1f}%) | cSIMD={100*c_o3_analysis['simd_frac']:4.1f}%",
                flush=True,
            )

    summary = write_checkpoint()
    print("\n=== PARETO SUMMARY (Family-Weighted, Ranked by Log-Gap Share) ===", flush=True)
    print(
        f"Families: {summary['families_total']} | Programs OK: {summary['programs_ok']} | "
        f"Skipped: {summary['programs_skipped']} | Geomean vs O2: {summary['family_geomean_vs_c_o2']:.4f}x | "
        f"Geomean vs O3: {summary['family_geomean_vs_c_o3']:.4f}x",
        flush=True,
    )
    for rank, b in enumerate(summary["pareto_ranked_buckets"], 1):
        print(
            f"  #{rank} {b['bucket']:20s} | log_gap={b['log_gap_share_pct']:5.1f}% | "
            f"ms_gap={b['ms_gap_share_pct']:5.1f}% | affected(>10%)={b['families_affected_ge10pct']:2d}/{summary['families_total']} | "
            f"dominant={b['families_dominant']:2d}",
            flush=True,
        )
    print(f"Wrote {args.out_json}", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
