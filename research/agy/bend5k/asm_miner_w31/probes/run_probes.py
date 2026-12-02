#!/usr/bin/env python3
"""Run and verify all 5 Causal Hand-ASM Ceiling Probes (CPU 3, bit-identical checksums)."""
from __future__ import annotations

import json
import statistics
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MINER_DIR = HERE.parent
REPO_ROOT = MINER_DIR.parents[3]
sys.path.insert(0, str(MINER_DIR))
from gen_corpus_1k import generate_all_1k  # noqa: E402

COMPILER = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RUNTIME = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
SCRATCH = Path("/tmp/agy_w31_am_probes_run")

RSS_RUNNER_C = r"""
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
int main(int argc, char **argv) {
  if (argc < 2) return 2;
  struct timespec t0, t1;
  clock_gettime(CLOCK_MONOTONIC, &t0);
  pid_t pid = vfork();
  if (pid == 0) { execvp(argv[1], &argv[1]); _exit(127); }
  int status = 0; struct rusage ru;
  if (wait4(pid, &status, 0, &ru) < 0) return 3;
  clock_gettime(CLOCK_MONOTONIC, &t1);
  double ms = (double)(t1.tv_sec - t0.tv_sec) * 1000.0 + (double)(t1.tv_nsec - t0.tv_nsec) * 1e-6;
  fprintf(stderr, "MS %.3f\n", ms);
  return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
}
"""

PROBES = [
    {
        "probe_id": "probe1_c3_sroa_unbox",
        "cluster": "C3_STACK_SPILLS_REG_PRESSURE",
        "kernel_id": "gss_085_struct_vec3_helper_0",
        "hot_fn": "$direct.loop_10",
        "asm_file": "probe1_c3_sroa_unbox.s",
        "pass_name": "Loop-Carried Struct SROA / Unboxing into Scalar Registers",
    },
    {
        "probe_id": "probe2_c4_avx_4arr",
        "cluster": "C4_MISSING_SIMD_VECTORIZATION",
        "kernel_id": "tsvc_012_vec_xor_shift_f32",
        "hot_fn": "$direct.loop_4",
        "asm_file": "probe2_c4_avx_4arr.s",
        "pass_name": "Generalized 4-Array AVX1/AVX2 F32 Vectorization + Constant Hoisting",
    },
    {
        "probe_id": "probe3_c7_coalesce_sib",
        "cluster": "C7_SCALAR_MOV_UNROLL_ILP",
        "kernel_id": "tsvc_042_s313_dot_u32",
        "hot_fn": "$direct.loop_5",
        "asm_file": "probe3_c7_coalesce_sib.s",
        "pass_name": "Register Coalescing + No-Op `rol $0` Elimination + 4x Multi-Accumulator ILP Unrolling",
    },
    {
        "probe_id": "probe4_c6_cmov_ifconv",
        "cluster": "C6_BRANCH_DISPATCH_AND_CMOV",
        "kernel_id": "gen_014_1d_u32",
        "hot_fn": "$direct.loop_6",
        "asm_file": "probe4_c6_cmov_ifconv.s",
        "pass_name": "If-Conversion (`cmov*` Branchless Lowering)",
    },
    {
        "probe_id": "probe5_c5_hoist_array_guards",
        "cluster": "C5_ARRAY_GUARD_AND_TAG_CHECKS",
        "kernel_id": "cgd_057_matmul16_ikj",
        "hot_fn": "$direct.loop_11",
        "asm_file": "probe5_c5_hoist_array_guards.s",
        "pass_name": "Nested-Loop Array Guard & Base-Ptr Hoisting + Register-Resident Inner Loop",
    },
]


def time_cmd(runner: Path, cmd: list[str], cpu: str = "3", warmups: int = 2, runs: int = 7) -> tuple[str, float]:
    out_chk = ""
    for _ in range(warmups):
        p = subprocess.run([str(runner), "taskset", "-c", cpu, *cmd], capture_output=True, text=True, check=True)
        out_chk = p.stdout.strip().split()[0]
    ts = []
    for _ in range(runs):
        p = subprocess.run([str(runner), "taskset", "-c", cpu, *cmd], capture_output=True, text=True, check=True)
        for ln in p.stderr.splitlines():
            if ln.startswith("MS "):
                ts.append(float(ln.split()[1]))
    return out_chk, round(statistics.median(ts), 3)


def patch_entry_jmp(exe_path: Path, target_sym: str, dest_sym: str) -> None:
    """Overwrite first 5 bytes of `target_sym` in ELF `exe_path` with `jmp dest_sym` (0xe9 rel32)."""
    import struct
    nm_out = subprocess.check_output(["nm", str(exe_path)], text=True)
    addrs: dict[str, int] = {}
    for ln in nm_out.splitlines():
        parts = ln.split()
        if len(parts) >= 3 and parts[2] in (target_sym, dest_sym):
            addrs[parts[2]] = int(parts[0], 16)
    if target_sym not in addrs or dest_sym not in addrs:
        raise RuntimeError(f"Missing symbols in {exe_path}: found {list(addrs.keys())}")
    v_tgt = addrs[target_sym]
    v_dst = addrs[dest_sym]

    # Locate .text VMA and file offset via readelf -SW
    sec_out = subprocess.check_output(["readelf", "-SW", str(exe_path)], text=True)
    text_vma = text_off = None
    for ln in sec_out.splitlines():
        if " .text " in ln:
            # [Nr] Name Type Address Off Size ...
            toks = ln.split()
            idx = toks.index(".text")
            text_vma = int(toks[idx + 2], 16)
            text_off = int(toks[idx + 3], 16)
            break
    if text_vma is None or text_off is None:
        raise RuntimeError(f"Could not find .text section in {exe_path}")

    file_off = text_off + (v_tgt - text_vma)
    rel32 = v_dst - (v_tgt + 5)
    jmp_bytes = b"\xe9" + struct.pack("<i", rel32)
    data = bytearray(exe_path.read_bytes())
    data[file_off : file_off + 5] = jmp_bytes
    exe_path.write_bytes(data)


def main() -> int:
    SCRATCH.mkdir(parents=True, exist_ok=True)
    corpus_dir = Path("/tmp/agy_w31_am_run/corpus")
    if not (corpus_dir / "manifest.json").exists():
        corpus_dir = SCRATCH / "corpus"
        generate_all_1k(corpus_dir)

    runner_c = SCRATCH / "runner.c"
    runner = SCRATCH / "runner"
    runner_c.write_text(RSS_RUNNER_C)
    subprocess.run(["gcc-10", "-O2", str(runner_c), "-o", str(runner)], check=True)

    rts = ["+RTS", "--threads", "1", "--gpu", "off", "-RTS"]
    results = []

    for pr in PROBES:
        pid = pr["probe_id"]
        kid = pr["kernel_id"]
        fn = pr["hot_fn"]
        asm_path = HERE / pr["asm_file"]

        c_src = corpus_dir / "c" / f"{kid}.c"
        b_src = corpus_dir / "bend" / f"{kid}.bend"
        co3 = SCRATCH / f"{pid}_co3"
        bo2_o = SCRATCH / f"{pid}_bo2.o"
        bo2_orig = SCRATCH / f"{pid}_orig"
        patch_o = SCRATCH / f"{pid}_patch.o"
        bo2_patched = SCRATCH / f"{pid}_patched"

        subprocess.run(["gcc-10", "-O3", "-march=native", "-ffp-contract=off", str(c_src), "-lm", "-o", str(co3)], check=True)
        subprocess.run([str(COMPILER), "-O2", str(b_src), "-o", str(bo2_o)], cwd=REPO_ROOT, check=True)
        subprocess.run(["gcc-10", "-O2", str(bo2_o), str(RUNTIME), "-lm", "-lpthread", "-o", str(bo2_orig)], check=True)

        # Link original bo2.o + patched .s and trampoline ONLY the single hot function entry
        subprocess.run(["gcc-10", "-c", str(asm_path), "-o", str(patch_o)], check=True)
        subprocess.run(["gcc-10", "-O2", str(bo2_o), str(patch_o), str(RUNTIME), "-lm", "-lpthread", "-o", str(bo2_patched)], check=True)
        patch_entry_jmp(bo2_patched, fn, "probe_patched_loop")

        chk_c3, ms_c3 = time_cmd(runner, [str(co3)])
        chk_orig, ms_orig = time_cmd(runner, [str(bo2_orig), *rts])
        chk_patch, ms_patch = time_cmd(runner, [str(bo2_patched), *rts])

        exact_match = (chk_c3 == chk_orig == chk_patch)
        ratio_before = round(ms_orig / max(0.05, ms_c3), 4)
        ratio_after = round(ms_patch / max(0.05, ms_c3), 4)
        speedup = round(ms_orig / max(0.05, ms_patch), 4)

        rec = {
            **pr,
            "checksum_c_o3": chk_c3,
            "checksum_bend_orig": chk_orig,
            "checksum_bend_patched": chk_patch,
            "bit_identical": exact_match,
            "c_o3_ms": ms_c3,
            "bend_orig_ms": ms_orig,
            "bend_patched_ms": ms_patch,
            "ratio_before_vs_o3": ratio_before,
            "ratio_after_vs_o3": ratio_after,
            "probe_speedup": speedup,
        }
        results.append(rec)
        status = "PASS (BIT-IDENTICAL)" if exact_match else "MISMATCH!"
        print(
            f"[{pid}] {status} | C-O3={ms_c3:.3f}ms | Bend {ms_orig:.3f}ms -> {ms_patch:.3f}ms | "
            f"ratio {ratio_before:.2f}x -> {ratio_after:.2f}x | speedup={speedup:.2f}x",
            flush=True,
        )
        if not exact_match:
            print(f"  ERROR: checksums c3={chk_c3} orig={chk_orig} patch={chk_patch}", file=sys.stderr)
            return 1

    (HERE / "probes_results.json").write_text(json.dumps(results, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
