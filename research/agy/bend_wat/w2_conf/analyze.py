#!/usr/bin/env python3
import collections
import json
import sys

path = sys.argv[1] if len(sys.argv) > 1 else "research/agy/bend_wat/w2_conf/baseline_o0.json"
d = json.load(open(path))
r730 = d["runnable_730"]["O0"]
print(f"PASS: {r730['pass']}/{r730['total']} ({r730['pass_pct']:.2f}%)  valid={r730['valid']}/{r730['compiled']}  compile_med={r730['compile_ms_median']}ms")
print("Status counts:", r730["status_counts"])
print("\nBy namespace:")
for ns, info in sorted(r730["by_namespace"].items(), key=lambda kv: -(kv[1].get("total",0) - kv[1].get("pass", kv[1].get("passed", 0)))):
    p = info.get("pass", info.get("passed", 0))
    print(f"  {ns:20s}: {p:3d}/{info.get('total',0):3d}")

errs = collections.Counter()
samples = collections.defaultdict(list)
for r in r730["failures"]:
    st = r["status"]
    det = (r.get("detail") or "").strip().splitlines()[0] if r.get("detail") else ""
    parts = det.split(":")
    if st == "compile_fail" and len(parts) >= 2:
        key = (st, ":".join(parts[:2]).strip())
    elif st == "runtime_trap":
        key = (st, det[:60])
    elif st == "stdout_mismatch":
        key = (st, det[:40])
    else:
        key = (st, det[:60])
    errs[key] += 1
    if len(samples[key]) < 3:
        samples[key].append((r["rel"], det[:110]))

print("\nTop 35 failure buckets:")
for (st, msg), cnt in errs.most_common(35):
    print(f"{cnt:4d}  {st:16s}  {msg}")
    for rel, det in samples[(st, msg)]:
        print(f"        {rel}: {det}")
