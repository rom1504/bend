#!/usr/bin/env python3
"""CPU-3 Benchmark Suite for W3-WAT-BENCH-O2:
Benchmarks all 5 unmodified upstream bench/runtime/{nbody,mandelbrot,queens,editdist,tree-bitonic}/main.bend
on CPU 3 comparing:
  - bend_wat -O2 (selfhost/bend_wat/build/bend_wat.wasm in Node)
  - bend5k_o2 native (x86-64)
  - bend5_wasm -O2 (Wasm in Node)
  - gcc-10 -O2 (upstream main.c)
  - gcc-10 -O3 -march=native (upstream main.c)
with exact checksum verification and peak memory reporting.
"""
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
COMP_WASM = ROOT / "selfhost/bend_wat/build/bend_wat.wasm"
NODE = Path("/home/ai/.nvm/versions/node/v24.22.1/bin/node")
if not NODE.exists():
    NODE = Path("/home/ai/.nvm/versions/node/v22.22.2/bin/node")
BEND5K_O2 = Path("/home/ai/bend2_agy/selfhost/build/agy/bend5k/bend5k_o2")
RT_OBJ = Path("/home/ai/bend2_agy/selfhost/build/agy/unified/runtime-agy.o")
BEND5_WASM_MANIFEST = Path("/home/ai/bend2_agy/selfhost/bend5_wasm/bend5_wasm.manifest")
GCC = "/usr/bin/gcc-10"
CPU = "3"

BENCHES = [
    ("mandelbrot", "3101455856"),
    ("nbody", "3516450380"),
    ("queens", "2063750025"),
    ("editdist", "2229810577"),
    ("tree-bitonic", "3787129428"),
]

NODE_RUN_WASM = r"""
const fs = require("fs");
const wasmPath = process.argv[2];
const bytes = fs.readFileSync(wasmPath);
const valid = WebAssembly.validate(bytes);
let out = "";
let binst;
const imports = {
  env: {
    io_write: (p, l) => { out += Buffer.from(binst.exports.memory.buffer, p >>> 0, l >>> 0).toString(); },
    io_write_u32: (v) => { out += String(v >>> 0); },
    write: (p, l) => { out += Buffer.from(binst.exports.memory.buffer, p >>> 0, l >>> 0).toString(); },
    fd_write: (fd, iovs, iovs_len, nwritten) => {
      const dv = new DataView(binst.exports.memory.buffer);
      let tot = 0;
      for (let i = 0; i < iovs_len; i++) {
        const ptr = dv.getUint32(iovs + i * 8, true);
        const len = dv.getUint32(iovs + i * 8 + 4, true);
        out += Buffer.from(binst.exports.memory.buffer, ptr, len).toString();
        tot += len;
      }
      dv.setUint32(nwritten, tot, true);
      return 0;
    },
  },
  wasi_snapshot_preview1: {
    fd_write: (fd, iovs, iovs_len, nwritten) => {
      const dv = new DataView(binst.exports.memory.buffer);
      let tot = 0;
      for (let i = 0; i < iovs_len; i++) {
        const ptr = dv.getUint32(iovs + i * 8, true);
        const len = dv.getUint32(iovs + i * 8 + 4, true);
        out += Buffer.from(binst.exports.memory.buffer, ptr, len).toString();
        tot += len;
      }
      dv.setUint32(nwritten, tot, true);
      return 0;
    },
    proc_exit: (c) => { throw new Error("EXIT:" + c); },
  },
};
const bmod = new WebAssembly.Module(bytes);
binst = new WebAssembly.Instance(bmod, imports);
const t0 = performance.now();
try {
  if (binst.exports._start) binst.exports._start();
  else binst.exports.main();
} catch (e) {
  if (!String(e.message).startsWith("EXIT:0")) {
    console.log(JSON.stringify({ok: false, err: e.message, valid, ms: performance.now() - t0, mib: binst.exports.memory.buffer.byteLength / 1048576}));
    process.exit(0);
  }
}
const ms = performance.now() - t0;
const mib = binst.exports.memory.buffer.byteLength / 1048576;
console.log(JSON.stringify({ok: true, out: out.trim(), valid, ms, mib}));
"""

NODE_COMPILE_WAT = r"""
const fs = require("fs");
const [compPath, srcPath, outPath, optLvl] = process.argv.slice(2);
const mod = new WebAssembly.Module(fs.readFileSync(compPath));
const inst = new WebAssembly.Instance(mod);
const src = fs.readFileSync(srcPath);
const ptr = inst.exports.alloc_src(src.length);
new Uint8Array(inst.exports.memory.buffer).set(src, ptr);
const t0 = performance.now();
const len = inst.exports.compile(ptr, src.length, Number(optLvl));
const ms = performance.now() - t0;
if (len === 0) {
  const ep = inst.exports.err_ptr(), el = inst.exports.err_len();
  console.log(JSON.stringify({ok: false, err: Buffer.from(inst.exports.memory.buffer, ep, el).toString(), ms}));
  process.exit(0);
}
const bytes = new Uint8Array(inst.exports.memory.buffer, inst.exports.out_ptr(), len);
const valid = WebAssembly.validate(bytes);
fs.writeFileSync(outPath, bytes);
console.log(JSON.stringify({ok: true, bytes: len, valid, ms}));
"""


def run_pinned(cmd, timeout=180):
    t0 = time.perf_counter()
    r = subprocess.run(["taskset", "-c", CPU] + cmd, capture_output=True, text=True, timeout=timeout)
    ms = (time.perf_counter() - t0) * 1000.0
    return r, ms


def main():
    out_dir = Path(__file__).resolve().parent
    tmp = Path(tempfile.mkdtemp(prefix="w3_up5_"))
    run_js = tmp / "run_wasm.js"
    comp_js = tmp / "comp_wat.js"
    run_js.write_text(NODE_RUN_WASM)
    comp_js.write_text(NODE_COMPILE_WAT)

    # Build bend5_wasm once if possible
    bend5_wasm_bin = tmp / "bend5_wasm"
    has_bend5_wasm = False
    if BEND5K_O2.exists() and RT_OBJ.exists() and BEND5_WASM_MANIFEST.exists():
        b5w_obj = tmp / "bend5_wasm.o"
        r1 = subprocess.run(
            [str(BEND5K_O2), "-O2", "--manifest", str(BEND5_WASM_MANIFEST), str(b5w_obj)],
            capture_output=True, text=True, cwd="/home/ai/bend2_agy", timeout=180
        )
        if r1.returncode == 0 and b5w_obj.exists():
            r2 = subprocess.run(
                [GCC, "-no-pie", str(b5w_obj), str(RT_OBJ), "-pthread", "-lm", "-o", str(bend5_wasm_bin)],
                capture_output=True, text=True, timeout=60
            )
            has_bend5_wasm = (r2.returncode == 0 and bend5_wasm_bin.exists())
        if not has_bend5_wasm:
            print(f"[warn] bend5_wasm build failed: {r1.stderr[:200]}", file=sys.stderr)

    rows = []
    for name, want in BENCHES:
        bend_src = ROOT / f"bench/runtime/{name}/main.bend"
        c_src = ROOT / f"bench/runtime/{name}/main.c"
        row = {"name": name, "want": want}

        # 1. bend_wat -O2
        bw_wasm = tmp / f"bw_{name}.wasm"
        rc = subprocess.run([str(NODE), str(comp_js), str(COMP_WASM), str(bend_src), str(bw_wasm), "2"], capture_output=True, text=True)
        cinfo = json.loads(rc.stdout.strip())
        rr, _ = run_pinned([str(NODE), str(run_js), str(bw_wasm)])
        rinfo = json.loads(rr.stdout.strip())
        row["bend_wat_o2"] = {
            "ok": rinfo.get("ok") and rinfo.get("out") == want and cinfo.get("valid"),
            "got": rinfo.get("out", rinfo.get("err", "")),
            "compile_ms": round(cinfo.get("ms", 0), 2),
            "wasm_bytes": cinfo.get("bytes", 0),
            "valid": cinfo.get("valid", False),
            "run_ms": round(rinfo.get("ms", 0), 1),
            "peak_mib": round(rinfo.get("mib", 0), 1),
        }

        # 2. bend5k_o2 native
        b5_obj = tmp / f"b5k_{name}.o"
        b5_exe = tmp / f"b5k_{name}"
        r = subprocess.run(
            [str(BEND5K_O2), "-O2", str(bend_src), str(b5_obj)],
            capture_output=True, text=True, cwd="/home/ai/bend2_agy", timeout=120
        )
        if r.returncode == 0 and b5_obj.exists():
            rl = subprocess.run(
                [GCC, "-no-pie", str(b5_obj), str(RT_OBJ), "-pthread", "-lm", "-o", str(b5_exe)],
                capture_output=True, text=True, timeout=60
            )
            if rl.returncode == 0 and b5_exe.exists():
                rr, ms = run_pinned([str(b5_exe)])
                got = rr.stdout.strip()
                row["bend5k_o2"] = {"ok": rr.returncode == 0 and got == want, "got": got, "run_ms": round(ms, 1)}
            else:
                row["bend5k_o2"] = {"ok": False, "got": rl.stderr.strip()[:120], "run_ms": None}
        else:
            row["bend5k_o2"] = {"ok": False, "got": r.stderr.strip()[:120], "run_ms": None}

        # 3. bend5_wasm -O2
        if has_bend5_wasm:
            b5w_wasm = tmp / f"b5w_{name}.wasm"
            r = subprocess.run(
                [str(bend5_wasm_bin), "-O2", str(bend_src), "-o", str(b5w_wasm)],
                capture_output=True, text=True, cwd="/home/ai/bend2_agy", timeout=120
            )
            if r.returncode == 0 and b5w_wasm.exists():
                bun = Path("/home/ai/bend2_agy/selfhost/.assets/bin/bun")
                run_b5w = Path("/home/ai/bend2_agy/selfhost/bend5_wasm/run_wasm.mjs")
                rr, wall_ms = run_pinned([str(bun), "run", str(run_b5w), "--time", str(b5w_wasm)])
                exec_ms = wall_ms
                for line in rr.stderr.splitlines():
                    if line.startswith("[wasm] elapsed_ms="):
                        try:
                            exec_ms = float(line.split("=", 1)[1].split()[0])
                        except ValueError:
                            pass
                got = rr.stdout.strip()
                row["bend5_wasm_o2"] = {
                    "ok": rr.returncode == 0 and got == want,
                    "got": got,
                    "wasm_bytes": b5w_wasm.stat().st_size,
                    "run_ms": round(exec_ms, 1),
                }
            else:
                row["bend5_wasm_o2"] = {"ok": False, "got": r.stderr.strip()[:120], "run_ms": None}
        else:
            row["bend5_wasm_o2"] = {"ok": False, "got": "not built", "run_ms": None}

        # 4 & 5. gcc-10 -O2 and -O3 -march=native
        for tag, flags in [("gcc10_o2", ["-O2"]), ("gcc10_o3", ["-O3", "-march=native"])]:
            cexe = tmp / f"{tag}_{name}"
            extra = ["-D__attribute__(x)="] if name == "nbody" else []
            rc = subprocess.run([GCC] + flags + extra + [str(c_src), "-lm", "-lpthread", "-o", str(cexe)], capture_output=True, text=True)
            if rc.returncode == 0:
                rr, ms = run_pinned([str(cexe)])
                got = rr.stdout.strip()
                row[tag] = {"ok": rr.returncode == 0 and got == want, "got": got, "run_ms": round(ms, 1)}
            else:
                row[tag] = {"ok": False, "got": rc.stderr.strip()[:120], "run_ms": None}

        bw_ms = row["bend_wat_o2"]["run_ms"]
        row["ratios"] = {
            "vs_bend5k_o2": round(bw_ms / row["bend5k_o2"]["run_ms"], 2) if row["bend5k_o2"].get("run_ms") else None,
            "vs_bend5_wasm": round(bw_ms / row["bend5_wasm_o2"]["run_ms"], 2) if row["bend5_wasm_o2"].get("run_ms") else None,
            "vs_gcc10_o2": round(bw_ms / row["gcc10_o2"]["run_ms"], 2) if row["gcc10_o2"].get("run_ms") else None,
            "vs_gcc10_o3": round(bw_ms / row["gcc10_o3"]["run_ms"], 2) if row["gcc10_o3"].get("run_ms") else None,
        }
        rows.append(row)
        print(
            f"{name:12s} | bend_wat={bw_ms:7.1f}ms ({row['bend_wat_o2']['peak_mib']:5.1f}MiB, ok={row['bend_wat_o2']['ok']})"
            f" | b5k={row['bend5k_o2']['run_ms']}ms | b5w={row['bend5_wasm_o2']['run_ms']}ms"
            f" | gccO2={row['gcc10_o2']['run_ms']}ms | gccO3={row['gcc10_o3']['run_ms']}ms",
            flush=True,
        )

    out_json = out_dir / "upstream5_results.json"
    out_json.write_text(json.dumps({
        "compiler_bytes": COMP_WASM.stat().st_size,
        "cpu": int(CPU),
        "node": str(NODE),
        "rows": rows,
    }, indent=2))
    print(f"Saved -> {out_json}")


if __name__ == "__main__":
    main()
