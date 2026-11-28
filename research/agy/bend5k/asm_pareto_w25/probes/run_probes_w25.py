#!/usr/bin/env python3
"""Causal Hand-ASM Probe Runner for Wave 25 Top-4 Pareto Buckets (CPU 0, 5-run medians)."""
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
BEND5K = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RUNTIME = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
OUT_JSON = HERE / "probes_w25_results.json"
CPU_PIN = "0"
RUNS = 5

PROBES: list[dict[str, Any]] = [
    {
        "id": "probe_1_isel",
        "bucket": "ISEL_ADDR_BRANCH",
        "pareto_rank": 1,
        "target": "unseen_oracle_w19/u6_crc32_lut",
        "bend": "research/agy/bend5k/unseen_oracle_w19/u6_crc32_lut.bend",
        "c": "research/agy/bend5k/unseen_oracle_w19/u6_crc32_lut.c",
        "c_args": [],
        "symbol": "$direct.run_rounds",
        "asm": "p1_crc32_isel.S",
        "mechanism": "Hoist .rodata LUT base + scaled-index (%r10,%rdx,4) + 4x unroll (0 redundant lea/mov)",
    },
    {
        "id": "probe_2_spill",
        "bucket": "SPILL_TRAFFIC",
        "pareto_rank": 2,
        "target": "eval_split_w22/validation/v3_dsu_kruskal_union/std",
        "bend": "research/agy/bend5k/eval_split_w22/validation/v3_dsu_kruskal_union_std.bend",
        "c": "research/agy/bend5k/eval_split_w22/validation/v3_dsu_kruskal_union.c",
        "c_args": ["std"],
        "symbol": "$direct.run_edges",
        "asm": "p2_dsu_regalloc.S",
        "mechanism": "Register-resident 6-word DSU state + hoisted par/rnk bases (0 loop spills vs 53.1% SPILL_TRAFFIC)",
    },
    {
        "id": "probe_3_rt_rc",
        "bucket": "RT_ALLOC_RC",
        "pareto_rank": 3,
        "target": "eval_split_w23/validation/v1_fenwick_bit_range/std",
        "bend": "research/agy/bend5k/eval_split_w23/validation/v1_fenwick_bit_range_std.bend",
        "c": "research/agy/bend5k/eval_split_w23/validation/v1_fenwick_bit_range.c",
        "c_args": ["std"],
        "symbol": "$direct.run_ops",
        "asm": "p3_fenwick_norc.S",
        "mechanism": "Direct in-place BIT ops eliminating 100% of inner p113_rt_array_pair / p111_rt_op calls",
    },
    {
        "id": "probe_4_array_guard",
        "bucket": "ARRAY_GUARD_DECODE",
        "pareto_rank": 4,
        "target": "eval_split_w21/test_sealed/t1_csr_dijkstra_relax/std",
        "bend": "research/agy/bend5k/eval_split_w21/test_sealed/t1_csr_dijkstra_relax_std.bend",
        "c": "research/agy/bend5k/eval_split_w21/test_sealed/t1_csr_dijkstra_relax.c",
        "c_args": ["std"],
        "symbol": "$direct.sweep_vertices",
        "asm": "p4_dijkstra_guard.S",
        "mechanism": "Hoist all 5 CSR Array<U32> header decodes & bounds guards out of vertex/edge relaxation loops",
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
    out0 = run_cmd(pinned)
    raw = []
    for _ in range(RUNS):
        t0 = time.perf_counter()
        out = run_cmd(pinned)
        t1 = time.perf_counter()
        if out != out0:
            raise RuntimeError(f"Nondeterministic output: {out0} vs {out}")
        raw.append(round((t1 - t0) * 1000.0, 2))
    return out0, round(statistics.median(raw), 2), raw


def main() -> int:
    results = []
    with tempfile.TemporaryDirectory(prefix="w25_probes_") as td:
        tdir = Path(td)
        for p in PROBES:
            tag = p["id"]
            bend_src = REPO_ROOT / p["bend"]
            c_src = REPO_ROOT / p["c"]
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
            redirect_elf64_symbols(orig_o, redir_o, [p["symbol"]])
            run_cmd(["gcc-10", "-c", str(asm_src), "-o", str(probe_o)])
            run_cmd(["gcc-10", "-O2", str(redir_o), str(probe_o), str(RUNTIME), "-lm", "-lpthread", "-o", str(probe_bin)])
            run_cmd(["gcc-10", "-O2", "-ffp-contract=off", str(c_src), "-lm", "-o", str(co2_bin)])
            run_cmd(["gcc-10", "-O3", "-march=native", "-ffp-contract=off", str(c_src), "-lm", "-o", str(co3_bin)])

            rts = ["+RTS", "--threads", "1", "--gpu", "off", "-RTS"]
            ob, tb, rb = time_bin([str(base_bin)] + rts)
            op, tp, rp = time_bin([str(probe_bin)] + rts)
            o2, t2, r2 = time_bin([str(co2_bin)] + p["c_args"])
            o3, t3, r3 = time_bin([str(co3_bin)] + p["c_args"])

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
                "base_vs_c_o3": round(tb / t3, 3),
                "probe_vs_c_o3": round(tp / t3, 3),
                "probe_vs_c_o2": round(tp / t2, 3),
                "raw_base_ms": rb,
                "raw_probe_ms": rp,
                "raw_c_o2_ms": r2,
                "raw_c_o3_ms": r3,
            }
            results.append(rec)
            print(
                f"[#{p['pareto_rank']} {p['bucket']:18s}] {p['target']:44s} | chk={ob} (MATCH) | "
                f"base={tb:6.2f}ms ({rec['base_vs_c_o3']:4.2f}x O3) -> probe={tp:6.2f}ms ({rec['probe_vs_c_o3']:4.2f}x O3) | "
                f"speedup={rec['speedup_vs_base']:.2f}x",
                flush=True,
            )

    OUT_JSON.write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {OUT_JSON}", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
