#!/usr/bin/env python3
"""Causal Hand-ASM Probe Runner for Wave 27 Proven-26 Top Bottlenecks (CPU 1, 5-run medians)."""
from __future__ import annotations

import json
import statistics
import struct
import subprocess
import tempfile
import time
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parents[4]
PARETO_JSON = HERE.parent / "pareto_p26_train20.json"
BEND5K = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RUNTIME = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
OUT_JSON = HERE / "probes_w26_results.json"
CPU_PIN = "1"
RUNS = 5

PROBES: list[dict[str, Any]] = [
    {
        "id": "probe_1_hash_early_exit",
        "bottleneck_rank": 1,
        "target": "external_c_train_w25/s4_embench_sglib_hash",
        "symbols": ["$direct.run_rounds"],
        "asm": "p1_hash_early_exit.S",
        "mechanism": "Loop fixed-point early-exit (break on found/null vs 16-iter spin) + typed Array<U32> RC-check elision + 0-spill hoisted array bases",
    },
    {
        "id": "probe_2_qsort_inline_hoist",
        "bottleneck_rank": 4,
        "target": "external_c_train_w25/s3_embench_sglib_qsort",
        "symbols": ["$direct.run_rounds"],
        "asm": "p2_qsort_inline_hoist.S",
        "mechanism": "Single-call-site recursive loop inlining (scan_l/scan_r into part_loop) + cross-loop Array header LICM + typed RC elision + immediate early-exit",
    },
    {
        "id": "probe_3_2mm_avx1",
        "bottleneck_rank": 3,
        "target": "external_c_train_w25/s2_polybench_2mm",
        "symbols": ["$direct.p1_j_loop", "$direct.p2_j_loop"],
        "asm": "p3_2mm_avx1.S",
        "mechanism": "Loop interchange (i-j-k -> i-k-j) + AVX1 8-wide vmovups/vshufps/vmulps/vaddps directly on stride-8 Array<F32> slots + 0-spill bounds-mask elision",
    },
]


def redirect_elf64_symbols(src_obj: Path, dst_obj: Path, symbols: list[str]) -> None:
    data = bytearray(src_obj.read_bytes())
    assert data[:4] == b"\x7fELF" and data[4] == 2
    e_shoff = struct.unpack_from("<Q", data, 40)[0]
    e_shentsize, e_shnum, _ = struct.unpack_from("<HHH", data, 58)
    symtab = None
    for i in range(e_shnum):
        off = e_shoff + i * e_shentsize
        if struct.unpack_from("<I", data, off + 4)[0] == 2:
            sh_offset, sh_size, sh_link = struct.unpack_from("<QQI", data, off + 24)
            sh_entsize = struct.unpack_from("<Q", data, off + 56)[0]
            symtab = (sh_offset, sh_size, sh_link, sh_entsize)
            break
    assert symtab is not None
    sh_offset, sh_size, sh_link, sh_entsize = symtab
    str_hdr = e_shoff + sh_link * e_shentsize
    str_off, str_size = struct.unpack_from("<QQ", data, str_hdr + 24)
    strtab = bytes(data[str_off : str_off + str_size])
    tset = set(symbols)
    found = set()
    for i in range(sh_size // sh_entsize):
        s_off = sh_offset + i * sh_entsize
        st_name, st_info, _, _, _, _ = struct.unpack_from("<IBBHQQ", data, s_off)
        end = strtab.find(b"\x00", st_name)
        name = strtab[st_name:end].decode("utf-8", errors="replace")
        if name in tset:
            struct.pack_into("<IBBHQQ", data, s_off, st_name, (1 << 4) | (st_info & 0xF), 0, 0, 0, 0)
            found.add(name)
    if tset - found:
        raise RuntimeError(f"Missing symbols: {tset - found}")
    dst_obj.write_bytes(data)


def run_cmd(cmd: list[str], cwd: Path | None = None) -> str:
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, check=True)
    return p.stdout.strip()


def time_bin(cmd: list[str]) -> tuple[str, float, list[float]]:
    pinned = ["taskset", "-c", CPU_PIN] + cmd
    out0 = run_cmd(pinned).split()[0]
    raw = []
    for _ in range(RUNS):
        t0 = time.perf_counter()
        out = run_cmd(pinned).split()[0]
        t1 = time.perf_counter()
        if out != out0:
            raise RuntimeError(f"Nondeterministic output: {out0} vs {out}")
        raw.append(round((t1 - t0) * 1000.0, 2))
    return out0, round(statistics.median(raw), 2), raw


def main() -> int:
    pareto = json.loads(PARETO_JSON.read_text(encoding="utf-8"))
    by_id = {p["id"]: p for p in pareto["programs"]}

    results = []
    with tempfile.TemporaryDirectory(prefix="agy_w26_probes_") as td:
        tdir = Path(td)
        for p in PROBES:
            tag = p["id"]
            spec = by_id[p["target"]]
            bend_src = Path(spec["bend_file"])
            c_srcs = [str(Path(s)) for s in (spec["c_srcs"] or [spec["c_file"]])]
            c_flags = spec["c_flags"] or []
            c_args = spec["c_args"] or []
            asm_src = HERE / p["asm"]

            orig_o = tdir / f"{tag}_orig.o"
            redir_o = tdir / f"{tag}_redir.o"
            probe_o = tdir / f"{tag}_probe.o"
            base_bin = tdir / f"{tag}_base"
            probe_bin = tdir / f"{tag}_probe"
            co2_bin = tdir / f"{tag}_co2"
            co3_bin = tdir / f"{tag}_co3"

            run_cmd([str(BEND5K), "-O2", str(bend_src), "-o", str(orig_o)], cwd=REPO_ROOT)
            run_cmd(["gcc-10", "-O2", str(orig_o), str(RUNTIME), "-lm", "-lpthread", "-o", str(base_bin)])
            redirect_elf64_symbols(orig_o, redir_o, p["symbols"])
            run_cmd(["gcc-10", "-c", str(asm_src), "-o", str(probe_o)])
            run_cmd(["gcc-10", "-O2", str(redir_o), str(probe_o), str(RUNTIME), "-lm", "-lpthread", "-o", str(probe_bin)])
            run_cmd(["gcc-10", "-O2", "-ffp-contract=off"] + c_flags + c_srcs + ["-lm", "-o", str(co2_bin)])
            run_cmd(["gcc-10", "-O3", "-march=native", "-ffp-contract=off"] + c_flags + c_srcs + ["-lm", "-o", str(co3_bin)])

            rts = ["+RTS", "--threads", "1", "--gpu", "off", "-RTS"]
            ob, tb, rb = time_bin([str(base_bin)] + rts)
            op, tp, rp = time_bin([str(probe_bin)] + rts)
            o2, t2, r2 = time_bin([str(co2_bin)] + c_args)
            o3, t3, r3 = time_bin([str(co3_bin)] + c_args)

            if not (ob == op == o2 == o3):
                raise RuntimeError(f"CHECKSUM MISMATCH on {tag}: base={ob} probe={op} co2={o2} co3={o3}")

            rec = {
                **p,
                "checksum": ob,
                "base_ms": tb,
                "probe_ms": tp,
                "c_o2_ms": t2,
                "c_o3_ms": t3,
                "speedup_vs_base": round(tb / tp, 3),
                "base_vs_c_o2": round(tb / t2, 3),
                "probe_vs_c_o2": round(tp / t2, 3),
                "base_vs_c_o3": round(tb / t3, 3),
                "probe_vs_c_o3": round(tp / t3, 3),
                "raw_base_ms": rb,
                "raw_probe_ms": rp,
                "raw_c_o2_ms": r2,
                "raw_c_o3_ms": r3,
            }
            results.append(rec)
            print(
                f"[{tag:26s}] {p['target']:42s} | chk={ob} (MATCH) | "
                f"base={tb:6.2f}ms ({rec['base_vs_c_o3']:4.2f}x O3) -> probe={tp:6.2f}ms ({rec['probe_vs_c_o3']:4.2f}x O3, {rec['probe_vs_c_o2']:4.2f}x O2) | "
                f"speedup={rec['speedup_vs_base']:.2f}x",
                flush=True,
            )

    OUT_JSON.write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {OUT_JSON}", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
