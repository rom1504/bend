#!/usr/bin/env python3
"""Deterministic 520-kernel C + Bend corpus generator (0 LLM tokens per program).

Generates 520 diverse C kernels and translates every kernel via `c2bend.py`:
  - Family A (120 kernels): TSVC-style canonical loop/vectorization/stencil/reduction suite
  - Family B ( 90 kernels): Hacker's Delight, bit-twiddling, branchless, div-const, crypto/ARX
  - Family C (310 kernels): Parametric deterministic stress sweep (loop depth, reg pressure 2..12,
                            branch density, 0..5 arrays, strides/gather, U32/F32, helper patterns)
"""
from __future__ import annotations

import json
import random
import sys
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from c2bend import translate_c_to_bend  # noqa: E402


# ---------------------------------------------------------------------------
# Family A: TSVC-Style Canonical Loop Suite (120 kernels)
# ---------------------------------------------------------------------------

def build_tsvc_kernels() -> list[dict[str, Any]]:
    ks: list[dict[str, Any]] = []

    def add(name: str, subcat: str, dtype: str, c_src: str) -> None:
        ks.append({
            "id": f"tsvc_{len(ks)+1:03d}_{name}",
            "family": "A_tsvc",
            "subcat": subcat,
            "dtype": dtype,
            "c_src": c_src.strip() + "\n",
        })

    # --- A1: Unit-stride vector arithmetic (U32 & F32) ---
    # s000: a[i] = b[i] + 1
    add("s000_u32", "unit_stride", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 6000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      a[i] = b[i] + r;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("s000_f32", "unit_stride", "f32", """
// @c2bend arrays: a:f32:9:1 b:f32:9:2
#define N 512
uint32_t kernel(float *a, float *b) {
  for (uint32_t r = 0; r < 6000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      a[i] = b[i] + 0.125f;
    }
  }
  uint32_t acc = 2166136261u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ f32_bits(a[i]); }
  return acc;
}
""")
    # Triad / AXPY / FMA-like variants (2..5 arrays)
    for k_idx, (op_name, expr_u, expr_f) in enumerate([
        ("axpy", "a[i] + b[i] * 3u", "a[i] + b[i] * 0.25f"),
        ("triad", "b[i] + c[i] * d[i]", "b[i] + c[i] * d[i]"),
        ("poly3", "((b[i] * 3u + c[i]) * 5u) ^ d[i]", "(b[i] * 0.5f + c[i]) * 0.5f + d[i]"),
        ("quad5", "(b[i] + c[i]) ^ (d[i] - e[i])", "(b[i] + c[i]) * 0.25f + (d[i] - e[i]) * 0.25f"),
        ("xor_shift", "(b[i] ^ (c[i] >> 3)) + (d[i] << 2)", "b[i] * 0.5f - c[i] * 0.25f + d[i] * 0.125f"),
        ("rmw_add", "a[i] + b[i] + c[i]", "a[i] * 0.5f + b[i] * 0.25f + c[i] * 0.25f"),
    ]):
        use_e = "e[" in expr_u
        use_d = "d[" in expr_u or use_e
        use_c = "c[" in expr_u or use_d
        arrs_u = ["a:u32:9:1", "b:u32:9:2"] + (["c:u32:9:3"] if use_c else []) + (["d:u32:9:4"] if use_d else []) + (["e:u32:9:5"] if use_e else [])
        pars_u = ["uint32_t *a", "uint32_t *b"] + (["uint32_t *c"] if use_c else []) + (["uint32_t *d"] if use_d else []) + (["uint32_t *e"] if use_e else [])
        add(f"vec_{op_name}_u32", "unit_stride", "u32", f"""
// @c2bend arrays: {' '.join(arrs_u)}
#define N 512
uint32_t kernel({', '.join(pars_u)}) {{
  for (uint32_t r = 0; r < 5000; r++) {{
    for (uint32_t i = 0; i < N; i++) {{
      a[i] = {expr_u};
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) {{ acc = (acc * 16777619u) ^ a[i]; }}
  return acc;
}}
""")
        arrs_f = [x.replace(":u32:", ":f32:") for x in arrs_u]
        pars_f = [x.replace("uint32_t", "float") for x in pars_u]
        add(f"vec_{op_name}_f32", "unit_stride", "f32", f"""
// @c2bend arrays: {' '.join(arrs_f)}
#define N 512
uint32_t kernel({', '.join(pars_f)}) {{
  for (uint32_t r = 0; r < 5000; r++) {{
    for (uint32_t i = 0; i < N; i++) {{
      a[i] = {expr_f};
    }}
  }}
  uint32_t acc = 2166136261u;
  for (uint32_t i = 0; i < N; i++) {{ acc = (acc * 16777619u) ^ f32_bits(a[i]); }}
  return acc;
}}
""")

    # s121, s131, s211, s241, s243, s251, s252, s254: recurrences & dependences
    add("s121_fwd_dep_u32", "recurrence", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 0; i < 511; i++) {
      a[i] = a[i + 1u] + b[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("s121_fwd_dep_f32", "recurrence", "f32", """
// @c2bend arrays: a:f32:9:1 b:f32:9:2
#define N 512
uint32_t kernel(float *a, float *b) {
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 0; i < 511; i++) {
      a[i] = a[i + 1u] * 0.5f + b[i] * 0.5f;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ f32_bits(a[i]); }
  return acc;
}
""")
    add("s111_rec_u32", "recurrence", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 6000; r++) {
    for (uint32_t i = 1; i < N; i += 2) {
      a[i] = a[i - 1u] + b[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("s112_rec_u32", "recurrence", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 1; i < N; i++) {
      a[i] = (a[i - 1u] * 3u) ^ b[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("s112_rec_f32", "recurrence", "f32", """
// @c2bend arrays: a:f32:9:1 b:f32:9:2
#define N 512
uint32_t kernel(float *a, float *b) {
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 1; i < N; i++) {
      a[i] = a[i - 1u] * 0.5f + b[i] * 0.5f;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ f32_bits(a[i]); }
  return acc;
}
""")
    add("s211_two_arr_u32", "recurrence", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2 c:u32:9:3 d:u32:9:4 e:u32:9:5
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *c, uint32_t *d, uint32_t *e) {
  for (uint32_t r = 0; r < 3000; r++) {
    for (uint32_t i = 1; i < 511; i++) {
      a[i] = b[i - 1u] + c[i] * d[i];
      b[i] = b[i + 1u] - e[i] * d[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i] ^ b[i]; }
  return acc;
}
""")
    add("s243_anti_dep_u32", "recurrence", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2 c:u32:9:3 d:u32:9:4 e:u32:9:5
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *c, uint32_t *d, uint32_t *e) {
  for (uint32_t r = 0; r < 3000; r++) {
    for (uint32_t i = 0; i < 511; i++) {
      a[i] = b[i] + c[i] * d[i];
      b[i] = a[i] + d[i] * e[i];
      a[i] = b[i] + a[i + 1u] * d[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i] ^ b[i]; }
  return acc;
}
""")
    add("s251_scalar_exp_u32", "recurrence", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2 c:u32:9:3 d:u32:9:4
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *c, uint32_t *d) {
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      uint32_t s = b[i] + c[i] * d[i];
      a[i] = s * s;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("s252_carried_s_u32", "recurrence", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2 c:u32:9:3
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *c) {
  for (uint32_t r = 0; r < 4000; r++) {
    uint32_t t = 0u;
    for (uint32_t i = 0; i < N; i++) {
      uint32_t s = b[i] * c[i];
      a[i] = s + t;
      t = s;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("s254_carry_last_u32", "recurrence", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 5000; r++) {
    uint32_t x = b[511];
    for (uint32_t i = 0; i < N; i++) {
      a[i] = (b[i] + x) >> 1;
      x = b[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("s255_carry2_f32", "recurrence", "f32", """
// @c2bend arrays: a:f32:9:1 b:f32:9:2
#define N 512
uint32_t kernel(float *a, float *b) {
  for (uint32_t r = 0; r < 5000; r++) {
    float x = b[511];
    float y = b[510];
    for (uint32_t i = 0; i < N; i++) {
      a[i] = (b[i] + x + y) * 0.25f;
      y = x;
      x = b[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ f32_bits(a[i]); }
  return acc;
}
""")
    add("s222_iir2_f32", "recurrence", "f32", """
// @c2bend arrays: a:f32:9:1 b:f32:9:2
#define N 512
uint32_t kernel(float *a, float *b) {
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 2; i < N; i++) {
      a[i] = b[i] * 0.5f + a[i - 1u] * 0.25f + a[i - 2u] * 0.125f;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ f32_bits(a[i]); }
  return acc;
}
""")

    # --- A2: Strided & Induction Variable Loops ---
    for stride in (2, 3, 4, 5, 7, 8):
        add(f"s171_stride{stride}_u32", "strided", "u32", f"""
// @c2bend arrays: a:u32:10:1 b:u32:10:2
#define N 1024
uint32_t kernel(uint32_t *a, uint32_t *b) {{
  for (uint32_t r = 0; r < {3000 * stride}; r++) {{
    for (uint32_t i = 0; i < N; i += {stride}) {{
      a[i] += b[i] ^ r;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) {{ acc = (acc * 16777619u) ^ a[i]; }}
  return acc;
}}
""")
    for stride in (2, 4, 8):
        add(f"s171_stride{stride}_f32", "strided", "f32", f"""
// @c2bend arrays: a:f32:10:1 b:f32:10:2
#define N 1024
uint32_t kernel(float *a, float *b) {{
  for (uint32_t r = 0; r < {3000 * stride}; r++) {{
    for (uint32_t i = 0; i < N; i += {stride}) {{
      a[i] = a[i] * 0.5f + b[i] * 0.5f;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) {{ acc = (acc * 16777619u) ^ f32_bits(a[i]); }}
  return acc;
}}
""")
    add("ind_reverse_u32", "strided", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      uint32_t j = 511u - i;
      a[j] = b[i] + (j * 7u);
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("ind_affine_wrap_u32", "strided", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      uint32_t idx = (i * 7u + 13u) & 511u;
      a[idx] += b[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("ind_mul2_plus1_u32", "strided", "u32", """
// @c2bend arrays: a:u32:10:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      a[i * 2u] += b[i];
      a[i * 2u + 1u] ^= b[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 1024; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")

    # --- A3: Reductions (U32 & F32) ---
    for rname, dtype, body in [
        ("s311_sum_u32", "u32", "uint32_t s = 0u; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { s += a[i]; } } return s;"),
        ("s311_sum_f32", "f32", "float s = 0.0f; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { s += a[i]; } } return f32_bits(s);"),
        ("s312_xor_u32", "u32", "uint32_t s = 2166136261u; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { s = (s ^ a[i]) * 16777619u; } } return s;"),
        ("s313_dot_u32", "u32", "uint32_t s = 0u; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { s += a[i] * b[i]; } } return s;"),
        ("s313_dot_f32", "f32", "float s = 0.0f; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { s += a[i] * b[i]; } } return f32_bits(s);"),
        ("s314_max_u32", "u32", "uint32_t m = 0u; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { uint32_t v = a[i] ^ r; if (v > m) { m = v; } } } return m;"),
        ("s314_max_f32", "f32", "float m = -100.0f; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { float v = a[i]; if (v > m) { m = v; } } } return f32_bits(m);"),
        ("s315_argmax_u32", "u32", "uint32_t m = 0u; uint32_t idx = 0u; for (uint32_t r = 0; r < 5000; r++) { for (uint32_t i = 0; i < 512; i++) { uint32_t v = a[i] + r; if (v > m) { m = v; idx = i; } } } return m ^ (idx << 16);"),
        ("s316_min_u32", "u32", "uint32_t m = 4294967295u; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { uint32_t v = a[i] ^ r; m = u32_min(m, v); } } return m;"),
        ("s316_min_f32", "f32", "float m = 100.0f; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { m = f32_min(m, a[i]); } } return f32_bits(m);"),
        ("s319_cond_sum_u32", "u32", "uint32_t s = 0u; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { uint32_t v = a[i]; if ((v & 3u) != 0u) { s += v; } } } return s;"),
        ("s319_cond_sum_f32", "f32", "float s = 0.0f; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { float v = a[i]; if (v > 0.0f) { s += v; } } } return f32_bits(s);"),
        ("s3112_scan_u32", "u32", "uint32_t s = 0u; for (uint32_t r = 0; r < 5000; r++) { for (uint32_t i = 0; i < 512; i++) { s += a[i]; b[i] = s; } } return s ^ b[511];"),
        ("s3113_maxabs_f32", "f32", "float m = 0.0f; for (uint32_t r = 0; r < 6000; r++) { for (uint32_t i = 0; i < 512; i++) { float v = fabsf(a[i]); if (v > m) { m = v; } } } return f32_bits(m);"),
        ("sad_u32", "u32", "uint32_t s = 0u; for (uint32_t r = 0; r < 5000; r++) { for (uint32_t i = 0; i < 512; i++) { uint32_t x = a[i]; uint32_t y = b[i]; s += (x > y) ? (x - y) : (y - x); } } return s;"),
        ("l2_dist_f32", "f32", "float s = 0.0f; for (uint32_t r = 0; r < 5000; r++) { for (uint32_t i = 0; i < 512; i++) { float d = a[i] - b[i]; s += d * d; } } return f32_bits(s);"),
        ("dot4_unroll_u32", "u32", "uint32_t s0 = 0u; uint32_t s1 = 0u; uint32_t s2 = 0u; uint32_t s3 = 0u; for (uint32_t r = 0; r < 5000; r++) { for (uint32_t i = 0; i < 512; i += 4) { s0 += a[i] * b[i]; s1 += a[i+1u] * b[i+1u]; s2 += a[i+2u] * b[i+2u]; s3 += a[i+3u] * b[i+3u]; } } return s0 ^ s1 ^ s2 ^ s3;"),
        ("dot4_unroll_f32", "f32", "float s0 = 0.0f; float s1 = 0.0f; float s2 = 0.0f; float s3 = 0.0f; for (uint32_t r = 0; r < 5000; r++) { for (uint32_t i = 0; i < 512; i += 4) { s0 += a[i] * b[i]; s1 += a[i+1u] * b[i+1u]; s2 += a[i+2u] * b[i+2u]; s3 += a[i+3u] * b[i+3u]; } } return f32_bits(s0 + s1 + s2 + s3);"),
    ]:
        use_b = "b[" in body
        cty = "uint32_t" if dtype == "u32" else "float"
        arrs = f"a:{dtype}:9:1" + (f" b:{dtype}:9:2" if use_b else "")
        pars = f"{cty} *a" + (f", {cty} *b" if use_b else "")
        add(rname, "reduction", dtype, f"// @c2bend arrays: {arrs}\nuint32_t kernel({pars}) {{\n  {body}\n}}")

    # --- A4: Conditionals / Control Flow / Cmov (s271..s2712 style) ---
    for cname, dtype, arrs, pars, loop_body in [
        ("s271_if_gt_u32", "u32", "a:u32:9:1 b:u32:9:2 c:u32:9:3", "uint32_t *a, uint32_t *b, uint32_t *c",
         "if (b[i] > 2147483648u) { a[i] += b[i] * c[i]; }"),
        ("s271_if_gt_f32", "f32", "a:f32:9:1 b:f32:9:2 c:f32:9:3", "float *a, float *b, float *c",
         "if (b[i] > 0.0f) { a[i] = a[i] * 0.5f + b[i] * c[i]; }"),
        ("s272_if_else_u32", "u32", "a:u32:9:1 b:u32:9:2 c:u32:9:3", "uint32_t *a, uint32_t *b, uint32_t *c",
         "if (c[i] >= 2147483648u) { a[i] += b[i] * 3u; } else { a[i] ^= b[i] >> 2; }"),
        ("s272_if_else_f32", "f32", "a:f32:9:1 b:f32:9:2 c:f32:9:3", "float *a, float *b, float *c",
         "if (c[i] >= 0.0f) { a[i] = b[i] * 0.5f + 0.125f; } else { a[i] = b[i] * 0.25f - 0.125f; }"),
        ("s273_dual_if_u32", "u32", "a:u32:9:1 b:u32:9:2 c:u32:9:3", "uint32_t *a, uint32_t *b, uint32_t *c",
         "uint32_t t = a[i] + c[i]; a[i] = t; if ((t & 1u) == 0u) { b[i] += t; } c[i] = t ^ b[i];"),
        ("s274_tern_u32", "u32", "a:u32:9:1 b:u32:9:2 c:u32:9:3", "uint32_t *a, uint32_t *b, uint32_t *c",
         "uint32_t v = b[i] + c[i]; a[i] = (v > a[i]) ? (v - a[i]) : (a[i] - v);"),
        ("s274_tern_f32", "f32", "a:f32:9:1 b:f32:9:2 c:f32:9:3", "float *a, float *b, float *c",
         "float v = b[i] + c[i]; a[i] = (v > 0.0f) ? (v * 0.5f) : (c[i] * 0.5f);"),
        ("s275_nested_if_u32", "u32", "a:u32:9:1 b:u32:9:2 c:u32:9:3", "uint32_t *a, uint32_t *b, uint32_t *c",
         "if ((b[i] & 1u) != 0u) { if ((c[i] & 2u) != 0u) { a[i] += b[i]; } else { a[i] -= c[i]; } } else { a[i] ^= b[i] + c[i]; }"),
        ("s276_idx_branch_u32", "u32", "a:u32:9:1 b:u32:9:2 c:u32:9:3", "uint32_t *a, uint32_t *b, uint32_t *c",
         "if ((i & 1u) == 0u) { a[i] += b[i] * c[i]; } else { a[i] += b[i] ^ c[i]; }"),
        ("s277_3way_if_u32", "u32", "a:u32:9:1 b:u32:9:2 c:u32:9:3", "uint32_t *a, uint32_t *b, uint32_t *c",
         "uint32_t k = b[i] & 3u; if (k == 0u) { a[i] += c[i]; } else if (k == 1u) { a[i] -= c[i]; } else { a[i] ^= c[i] * 3u; }"),
        ("s278_clamp_u32", "u32", "a:u32:9:1 b:u32:9:2", "uint32_t *a, uint32_t *b",
         "uint32_t x = a[i] + b[i]; uint32_t lo = 1000u; uint32_t hi = 1000000u; a[i] = (x < lo) ? lo : ((x > hi) ? hi : x);"),
        ("s278_clamp_f32", "f32", "a:f32:9:1 b:f32:9:2", "float *a, float *b",
         "float x = a[i] + b[i] * 0.25f; a[i] = (x < -0.5f) ? -0.5f : ((x > 0.5f) ? 0.5f : x);"),
        ("s279_dual_cond_u32", "u32", "a:u32:9:1 b:u32:9:2 c:u32:9:3", "uint32_t *a, uint32_t *b, uint32_t *c",
         "if (a[i] > b[i] && b[i] > c[i]) { a[i] = b[i] ^ c[i]; } else { a[i] = a[i] + 1u; }"),
        ("s2710_cmov_chain_u32", "u32", "a:u32:9:1 b:u32:9:2 c:u32:9:3", "uint32_t *a, uint32_t *b, uint32_t *c",
         "uint32_t x = a[i]; uint32_t y = b[i]; uint32_t z = c[i]; uint32_t t1 = (x > y) ? x : y; uint32_t t2 = (t1 < z) ? t1 : z; a[i] = t2 ^ (x >> 3);"),
        ("s2711_pred_mask_u32", "u32", "a:u32:9:1 b:u32:9:2 c:u32:9:3", "uint32_t *a, uint32_t *b, uint32_t *c",
         "uint32_t m = bool_to_u32(b[i] > c[i]); a[i] = a[i] + (b[i] & (0u - m));"),
        ("s2712_relu_f32", "f32", "a:f32:9:1 b:f32:9:2", "float *a, float *b",
         "float v = a[i] * 0.5f + b[i] * 0.5f; a[i] = (v > 0.0f) ? v : (v * 0.125f);"),
    ]:
        chk = "f32_bits(a[i])" if dtype == "f32" else "a[i]"
        add(cname, "conditional", dtype, f"""
// @c2bend arrays: {arrs}
#define N 512
uint32_t kernel({pars}) {{
  for (uint32_t r = 0; r < 4000; r++) {{
    for (uint32_t i = 0; i < N; i++) {{
      {loop_body}
    }}
  }}
  uint32_t acc = 2166136261u;
  for (uint32_t i = 0; i < N; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")

    # --- A5: Indirect Gather / Scatter / Histogram ---
    add("s4112_gather_u32", "indirect", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2 idx:u32:9:3
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *idx) {
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      a[i] += b[idx[i] & 511u] * 3u;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("s4112_gather_f32", "indirect", "f32", """
// @c2bend arrays: a:f32:9:1 b:f32:9:2 idx:u32:9:3
#define N 512
uint32_t kernel(float *a, float *b, uint32_t *idx) {
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      a[i] = a[i] * 0.5f + b[idx[i] & 511u] * 0.5f;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ f32_bits(a[i]); }
  return acc;
}
""")
    add("s4113_scatter_u32", "indirect", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2 idx:u32:9:3
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *idx) {
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      uint32_t k = idx[i] & 511u;
      a[k] += b[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("s4114_double_gather_u32", "indirect", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2 idx1:u32:9:3 idx2:u32:9:4
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *idx1, uint32_t *idx2) {
  for (uint32_t r = 0; r < 3500; r++) {
    for (uint32_t i = 0; i < N; i++) {
      uint32_t k = idx2[idx1[i] & 511u] & 511u;
      a[i] ^= b[k];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("s4115_gather_dot_u32", "indirect", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2 idx:u32:9:3
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *idx) {
  uint32_t sum = 0u;
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      sum += a[i] * b[idx[i] & 511u];
    }
  }
  return sum;
}
""")
    add("s4115_gather_dot_f32", "indirect", "f32", """
// @c2bend arrays: a:f32:9:1 b:f32:9:2 idx:u32:9:3
#define N 512
uint32_t kernel(float *a, float *b, uint32_t *idx) {
  float sum = 0.0f;
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      sum += a[i] * b[idx[i] & 511u];
    }
  }
  return f32_bits(sum);
}
""")
    add("hist256_u32", "indirect", "u32", """
// @c2bend arrays: data:u32:10:1 hist:u32:8:2
#define N 1024
uint32_t kernel(uint32_t *data, uint32_t *hist) {
  for (uint32_t r = 0; r < 2500; r++) {
    for (uint32_t i = 0; i < N; i++) {
      uint32_t b = (data[i] + r) & 255u;
      hist[b] += 1u;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 256; i++) { acc = (acc * 16777619u) ^ hist[i]; }
  return acc;
}
""")
    add("ptr_chase_u32", "indirect", "u32", """
// @c2bend arrays: nxt:u32:10:1 val:u32:10:2
uint32_t kernel(uint32_t *nxt, uint32_t *val) {
  uint32_t cur = 1u;
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 1500000; i++) {
    cur = nxt[cur] & 1023u;
    acc = (acc * 3u) ^ val[cur];
  }
  return acc ^ cur;
}
""")
    add("lut_subst_u32", "indirect", "u32", """
// @c2bend arrays: sbox:u32:8:1 buf:u32:9:2
#define N 512
uint32_t kernel(uint32_t *sbox, uint32_t *buf) {
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      uint32_t v = buf[i];
      uint32_t b0 = sbox[v & 255u] & 255u;
      uint32_t b1 = sbox[(v >> 8) & 255u] & 255u;
      buf[i] = (v << 16) ^ (b1 << 8) ^ b0;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ buf[i]; }
  return acc;
}
""")
    add("gather_scatter_swap", "indirect", "u32", """
// @c2bend arrays: a:u32:9:1 idx:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *idx) {
  for (uint32_t r = 0; r < 3000; r++) {
    for (uint32_t i = 0; i < N; i++) {
      uint32_t j = idx[i] & 511u;
      uint32_t ti = a[i];
      uint32_t tj = a[j];
      a[i] = tj + 1u;
      a[j] = ti ^ 3u;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")

    # --- A6: 1D/2D Stencils, Convolutions, Matrix/Triangular Loops ---
    add("jacobi1d_u32", "stencil_2d", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 1; i < 511; i++) {
      b[i] = (a[i - 1u] + a[i] + a[i + 1u]) >> 2;
    }
    for (uint32_t i = 1; i < 511; i++) {
      a[i] = b[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ a[i]; }
  return acc;
}
""")
    add("jacobi1d_f32", "stencil_2d", "f32", """
// @c2bend arrays: a:f32:9:1 b:f32:9:2
#define N 512
uint32_t kernel(float *a, float *b) {
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 1; i < 511; i++) {
      b[i] = (a[i - 1u] + a[i] + a[i + 1u]) * 0.25f;
    }
    for (uint32_t i = 1; i < 511; i++) {
      a[i] = b[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ f32_bits(a[i]); }
  return acc;
}
""")
    add("seidel1d_f32", "stencil_2d", "f32", """
// @c2bend arrays: a:f32:9:1
#define N 512
uint32_t kernel(float *a) {
  for (uint32_t r = 0; r < 5000; r++) {
    for (uint32_t i = 1; i < 511; i++) {
      a[i] = (a[i - 1u] + a[i] + a[i + 1u]) * 0.25f;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ f32_bits(a[i]); }
  return acc;
}
""")
    add("conv1d_5tap_u32", "stencil_2d", "u32", """
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 3000; r++) {
    for (uint32_t i = 2; i < 510; i++) {
      b[i] = a[i - 2u] + a[i - 1u] * 2u + a[i] * 4u + a[i + 1u] * 2u + a[i + 2u];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ b[i]; }
  return acc;
}
""")
    add("conv1d_5tap_f32", "stencil_2d", "f32", """
// @c2bend arrays: a:f32:9:1 b:f32:9:2
#define N 512
uint32_t kernel(float *a, float *b) {
  for (uint32_t r = 0; r < 3000; r++) {
    for (uint32_t i = 2; i < 510; i++) {
      b[i] = a[i - 2u] * 0.0625f + a[i - 1u] * 0.25f + a[i] * 0.375f + a[i + 1u] * 0.25f + a[i + 2u] * 0.0625f;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ f32_bits(b[i]); }
  return acc;
}
""")
    add("stencil2d_5pt_u32", "stencil_2d", "u32", """
// @c2bend arrays: a:u32:12:1 b:u32:12:2
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 400; r++) {
    for (uint32_t i = 1; i < 63; i++) {
      uint32_t row = i << 6;
      for (uint32_t j = 1; j < 63; j++) {
        uint32_t p = row + j;
        b[p] = (a[p] + a[p - 1u] + a[p + 1u] + a[p - 64u] + a[p + 64u]) >> 2;
      }
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 4096; i++) { acc = (acc * 16777619u) ^ b[i]; }
  return acc;
}
""")
    add("stencil2d_5pt_f32", "stencil_2d", "f32", """
// @c2bend arrays: a:f32:12:1 b:f32:12:2
uint32_t kernel(float *a, float *b) {
  for (uint32_t r = 0; r < 400; r++) {
    for (uint32_t i = 1; i < 63; i++) {
      uint32_t row = i << 6;
      for (uint32_t j = 1; j < 63; j++) {
        uint32_t p = row + j;
        b[p] = (a[p] + a[p - 1u] + a[p + 1u] + a[p - 64u] + a[p + 64u]) * 0.125f;
      }
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 4096; i++) { acc = (acc * 16777619u) ^ f32_bits(b[i]); }
  return acc;
}
""")
    add("matvec_row_u32", "stencil_2d", "u32", """
// @c2bend arrays: m:u32:12:1 x:u32:6:2 y:u32:6:3
uint32_t kernel(uint32_t *m, uint32_t *x, uint32_t *y) {
  for (uint32_t r = 0; r < 600; r++) {
    for (uint32_t i = 0; i < 64; i++) {
      uint32_t s = 0u;
      uint32_t row = i << 6;
      for (uint32_t j = 0; j < 64; j++) {
        s += m[row + j] * x[j];
      }
      y[i] = s;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 64; i++) { acc = (acc * 16777619u) ^ y[i]; }
  return acc;
}
""")
    add("matvec_row_f32", "stencil_2d", "f32", """
// @c2bend arrays: m:f32:12:1 x:f32:6:2 y:f32:6:3
uint32_t kernel(float *m, float *x, float *y) {
  for (uint32_t r = 0; r < 600; r++) {
    for (uint32_t i = 0; i < 64; i++) {
      float s = 0.0f;
      uint32_t row = i << 6;
      for (uint32_t j = 0; j < 64; j++) {
        s += m[row + j] * x[j];
      }
      y[i] = s;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 64; i++) { acc = (acc * 16777619u) ^ f32_bits(y[i]); }
  return acc;
}
""")
    add("matvec_col_f32", "stencil_2d", "f32", """
// @c2bend arrays: m:f32:12:1 x:f32:6:2 y:f32:6:3
uint32_t kernel(float *m, float *x, float *y) {
  for (uint32_t r = 0; r < 600; r++) {
    for (uint32_t i = 0; i < 64; i++) {
      float s = 0.0f;
      for (uint32_t j = 0; j < 64; j++) {
        s += m[(j << 6) + i] * x[j];
      }
      y[i] = s;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 64; i++) { acc = (acc * 16777619u) ^ f32_bits(y[i]); }
  return acc;
}
""")
    add("matmul_32x32_u32", "stencil_2d", "u32", """
// @c2bend arrays: a:u32:10:1 b:u32:10:2 c:u32:10:3
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *c) {
  for (uint32_t r = 0; r < 60; r++) {
    for (uint32_t i = 0; i < 32; i++) {
      uint32_t irow = i << 5;
      for (uint32_t j = 0; j < 32; j++) {
        uint32_t s = 0u;
        for (uint32_t k = 0; k < 32; k++) {
          s += a[irow + k] * b[(k << 5) + j];
        }
        c[irow + j] = s;
      }
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 1024; i++) { acc = (acc * 16777619u) ^ c[i]; }
  return acc;
}
""")
    add("matmul_32x32_f32", "stencil_2d", "f32", """
// @c2bend arrays: a:f32:10:1 b:f32:10:2 c:f32:10:3
uint32_t kernel(float *a, float *b, float *c) {
  for (uint32_t r = 0; r < 60; r++) {
    for (uint32_t i = 0; i < 32; i++) {
      uint32_t irow = i << 5;
      for (uint32_t j = 0; j < 32; j++) {
        float s = 0.0f;
        for (uint32_t k = 0; k < 32; k++) {
          s += a[irow + k] * b[(k << 5) + j];
        }
        c[irow + j] = s;
      }
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 1024; i++) { acc = (acc * 16777619u) ^ f32_bits(c[i]); }
  return acc;
}
""")
    add("transpose_64_u32", "stencil_2d", "u32", """
// @c2bend arrays: a:u32:12:1 b:u32:12:2
uint32_t kernel(uint32_t *a, uint32_t *b) {
  for (uint32_t r = 0; r < 500; r++) {
    for (uint32_t i = 0; i < 64; i++) {
      for (uint32_t j = 0; j < 64; j++) {
        b[(j << 6) + i] = a[(i << 6) + j] ^ r;
      }
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 4096; i++) { acc = (acc * 16777619u) ^ b[i]; }
  return acc;
}
""")
    add("tri_lower_u32", "stencil_2d", "u32", """
// @c2bend arrays: m:u32:12:1 x:u32:6:2 y:u32:6:3
uint32_t kernel(uint32_t *m, uint32_t *x, uint32_t *y) {
  for (uint32_t r = 0; r < 1000; r++) {
    for (uint32_t i = 0; i < 64; i++) {
      uint32_t s = 0u;
      uint32_t row = i << 6;
      for (uint32_t j = 0; j < i; j++) {
        s += m[row + j] * x[j];
      }
      y[i] = s + x[i];
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 64; i++) { acc = (acc * 16777619u) ^ y[i]; }
  return acc;
}
""")
    add("tri_upper_f32", "stencil_2d", "f32", """
// @c2bend arrays: m:f32:12:1 x:f32:6:2 y:f32:6:3
uint32_t kernel(float *m, float *x, float *y) {
  for (uint32_t r = 0; r < 1000; r++) {
    for (uint32_t i = 0; i < 64; i++) {
      float s = 0.0f;
      uint32_t row = i << 6;
      for (uint32_t j = i; j < 64; j++) {
        s += m[row + j] * x[j];
      }
      y[i] = s;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 64; i++) { acc = (acc * 16777619u) ^ f32_bits(y[i]); }
  return acc;
}
""")
    add("outer_prod_f32", "stencil_2d", "f32", """
// @c2bend arrays: a:f32:12:1 u:f32:6:2 v:f32:6:3
uint32_t kernel(float *a, float *u, float *v) {
  for (uint32_t r = 0; r < 500; r++) {
    for (uint32_t i = 0; i < 64; i++) {
      float ui = u[i];
      uint32_t row = i << 6;
      for (uint32_t j = 0; j < 64; j++) {
        a[row + j] = a[row + j] * 0.5f + ui * v[j];
      }
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 4096; i++) { acc = (acc * 16777619u) ^ f32_bits(a[i]); }
  return acc;
}
""")

    # --- A7: LICM, CSE, Strength Reduction, Loop Fusion/Fission (fill up to 120) ---
    licm_specs = [
        ("licm_mul_u32", "u32", "uint32_t k = (r * 2654435761u) ^ 12345u; a[i] = b[i] + k;"),
        ("licm_div_u32", "u32", "uint32_t d = (r & 15u) + 3u; uint32_t q = 1000000u / d; a[i] = b[i] ^ q;"),
        ("licm_load_u32", "u32", "a[i] = b[i] + c[r & 511u];"),
        ("licm_f32_mul", "f32", "float sc = ((float)(r & 63u)) * 0.015625f; a[i] = b[i] * sc + c[i];"),
        ("cse_arith_u32", "u32", "uint32_t t1 = (b[i] * 3u + c[i]) ^ 7u; uint32_t t2 = (b[i] * 3u + c[i]) + 11u; a[i] = t1 ^ t2;"),
        ("cse_idx_u32", "u32", "a[(i * 3u + 1u) & 511u] = b[(i * 3u + 1u) & 511u] + c[(i * 3u + 1u) & 511u];"),
        ("sr_mul3_u32", "u32", "a[i] = b[i] + i * 3u + i * 5u + i * 9u;"),
        ("sr_mul_const_u32", "u32", "a[i] = b[i] * 10u + c[i] * 12u;"),
        ("sr_div_pow2_u32", "u32", "a[i] = (b[i] / 8u) + (c[i] % 16u);"),
        ("horner4_u32", "u32", "uint32_t x = b[i]; a[i] = (((x * 3u + 5u) * x + 7u) * x + 11u) * x + 13u;"),
        ("horner4_f32", "f32", "float x = b[i]; a[i] = (((x * 0.25f + 0.5f) * x - 0.125f) * x + 0.25f) * x + 0.125f;"),
        ("f32_div_const", "f32", "a[i] = b[i] / 4.0f + c[i] / 8.0f;"),
        ("f32_div_var", "f32", "a[i] = b[i] / (fabsf(c[i]) + 1.0f);"),
        ("f32_sqrt_loop", "f32", "a[i] = sqrtf(fabsf(b[i]) + 0.25f);"),
        ("u32_to_f32_cvt", "f32", "a[i] = b[i] * 0.5f + ((float)(i & 63u)) * 0.015625f;"),
    ]
    for lname, dtype, stmt in licm_specs:
        cty = "uint32_t" if dtype == "u32" else "float"
        use_c = "c[" in stmt
        arrs = f"a:{dtype}:9:1 b:{dtype}:9:2" + (f" c:{dtype}:9:3" if use_c else "")
        pars = f"{cty} *a, {cty} *b" + (f", {cty} *c" if use_c else "")
        chk = "f32_bits(a[i])" if dtype == "f32" else "a[i]"
        add(lname, "licm_cse_sr", dtype, f"""
// @c2bend arrays: {arrs}
#define N 512
uint32_t kernel({pars}) {{
  for (uint32_t r = 0; r < 4000; r++) {{
    for (uint32_t i = 0; i < N; i++) {{
      {stmt}
    }}
  }}
  uint32_t acc = 2166136261u;
  for (uint32_t i = 0; i < N; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")

    # Fill remaining TSVC slots up to 120 with diverse multi-loop fusion / unroll / window / dual-output kernels
    rng = random.Random(27100)
    ops_u = ["+", "-", "^", "|", "&"]
    while len(ks) < 120:
        idx = len(ks) + 1
        kind = idx % 6
        op1 = rng.choice(ops_u)
        op2 = rng.choice(ops_u)
        c1 = rng.choice([3, 5, 7, 9, 13, 17, 31, 65537])
        sh = rng.choice([1, 2, 3, 5, 7, 11, 13])
        if kind == 0:
            # Multi-pass fused vs split 1D loop
            add(f"multipass_{idx}", "fusion", "u32", f"""
// @c2bend arrays: a:u32:9:1 b:u32:9:2 c:u32:9:3
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *c) {{
  for (uint32_t r = 0; r < 3000; r++) {{
    for (uint32_t i = 0; i < N; i++) {{ a[i] = (b[i] {op1} c[i]) + {c1}u; }}
    for (uint32_t i = 0; i < N; i++) {{ b[i] = (a[i] >> {sh}) {op2} c[i]; }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) {{ acc = (acc * 16777619u) ^ a[i] ^ b[i]; }}
  return acc;
}}
""")
        elif kind == 1:
            # Dual-accumulator reduction with branch
            add(f"dual_red_{idx}", "reduction", "u32", f"""
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {{
  uint32_t s0 = 1u;
  uint32_t s1 = 2u;
  for (uint32_t r = 0; r < 5000; r++) {{
    for (uint32_t i = 0; i < N; i++) {{
      uint32_t x = a[i];
      uint32_t y = b[i];
      if ((x & 1u) != 0u) {{ s0 = (s0 {op1} x) + (y >> {sh}); }} else {{ s1 = (s1 {op2} y) + (x >> {sh}); }}
    }}
  }}
  return s0 ^ s1;
}}
""")
        elif kind == 2:
            # F32 2-array update with clamp/mix
            add(f"f32_mix_{idx}", "unit_stride", "f32", f"""
// @c2bend arrays: a:f32:9:1 b:f32:9:2 c:f32:9:3
#define N 512
uint32_t kernel(float *a, float *b, float *c) {{
  for (uint32_t r = 0; r < 4000; r++) {{
    for (uint32_t i = 0; i < N; i++) {{
      float t = a[i] * 0.5f + b[i] * 0.25f;
      a[i] = (t > c[i]) ? (t - c[i] * 0.25f) : (t + c[i] * 0.25f);
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) {{ acc = (acc * 16777619u) ^ f32_bits(a[i]); }}
  return acc;
}}
""")
        elif kind == 3:
            # Sliding window 3-element U32
            add(f"win3_{idx}", "stencil_2d", "u32", f"""
// @c2bend arrays: a:u32:9:1 b:u32:9:2
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b) {{
  for (uint32_t r = 0; r < 4000; r++) {{
    for (uint32_t i = 1; i < 511; i++) {{
      b[i] = (a[i - 1u] {op1} (a[i] << {sh % 7 + 1})) {op2} a[i + 1u];
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) {{ acc = (acc * 16777619u) ^ b[i]; }}
  return acc;
}}
""")
        elif kind == 4:
            # Unrolled-by-2 loop
            add(f"unroll2_{idx}", "unit_stride", "u32", f"""
// @c2bend arrays: a:u32:9:1 b:u32:9:2 c:u32:9:3
#define N 512
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *c) {{
  for (uint32_t r = 0; r < 5000; r++) {{
    for (uint32_t i = 0; i < N; i += 2) {{
      a[i] = (b[i] * {c1}u) {op1} c[i];
      a[i + 1u] = (b[i + 1u] * {c1}u) {op2} c[i + 1u];
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) {{ acc = (acc * 16777619u) ^ a[i]; }}
  return acc;
}}
""")
        else:
            # 2D row-wise reduction
            add(f"row_red2d_{idx}", "stencil_2d", "u32", f"""
// @c2bend arrays: m:u32:12:1 out:u32:6:2
uint32_t kernel(uint32_t *m, uint32_t *out) {{
  for (uint32_t r = 0; r < 600; r++) {{
    for (uint32_t i = 0; i < 64; i++) {{
      uint32_t s = r;
      uint32_t row = i << 6;
      for (uint32_t j = 0; j < 64; j++) {{
        s = (s {op1} m[row + j]) + (j << {sh % 5 + 1});
      }}
      out[i] = s;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 64; i++) {{ acc = (acc * 16777619u) ^ out[i]; }}
  return acc;
}}
""")

    return ks


# ---------------------------------------------------------------------------
# Family B: Hacker's Delight / Bit-Twiddling & Crypto Kernels (90 kernels)
# ---------------------------------------------------------------------------

def build_bit_crypto_kernels() -> list[dict[str, Any]]:
    ks: list[dict[str, Any]] = []

    def add(name: str, subcat: str, c_src: str) -> None:
        ks.append({
            "id": f"bit_{len(ks)+1:03d}_{name}",
            "family": "B_bit_crypto",
            "subcat": subcat,
            "dtype": "u32",
            "c_src": c_src.strip() + "\n",
        })

    def wrap_scalar(name: str, subcat: str, helper: str, call: str, rounds: int = 1200000) -> None:
        add(name, subcat, f"""
{helper}
uint32_t kernel(void) {{
  uint32_t x = 0x12345678u;
  uint32_t acc = 2166136261u;
  for (uint32_t i = 0; i < {rounds}; i++) {{
    x = x * 1664525u + 1013904223u;
    uint32_t v = {call};
    acc = (acc * 16777619u) ^ v;
  }}
  return acc;
}}
""")

    # --- B1: Bit manipulation idioms (popcnt, ctz, clz, bswap, bitrev, rol/ror, parity) ---
    wrap_scalar("popcnt_swar", "bit_idiom", """
static uint32_t pop_swar(uint32_t x) {
  x = x - ((x >> 1) & 0x55555555u);
  x = (x & 0x33333333u) + ((x >> 2) & 0x33333333u);
  x = (x + (x >> 4)) & 0x0f0f0f0fu;
  return (x * 0x01010101u) >> 24;
}""", "pop_swar(x)", 1000000)

    wrap_scalar("popcnt_builtin", "bit_idiom", "", "u32_popcnt(x)", 1000000)
    wrap_scalar("ctz_builtin", "bit_idiom", "", "u32_ctz(x | 1u)", 1000000)

    wrap_scalar("clz_bisect", "bit_idiom", """
static uint32_t clz32(uint32_t x) {
  uint32_t n = 0u;
  if ((x & 0xffff0000u) == 0u) { n += 16u; x = x << 16; }
  if ((x & 0xff000000u) == 0u) { n += 8u; x = x << 8; }
  if ((x & 0xf0000000u) == 0u) { n += 4u; x = x << 4; }
  if ((x & 0xc0000000u) == 0u) { n += 2u; x = x << 2; }
  if ((x & 0x80000000u) == 0u) { n += 1u; }
  return n;
}""", "clz32(x | 1u)", 800000)

    wrap_scalar("ctz_bisect", "bit_idiom", """
static uint32_t ctz32(uint32_t x) {
  uint32_t n = 0u;
  if ((x & 0x0000ffffu) == 0u) { n += 16u; x = x >> 16; }
  if ((x & 0x000000ffu) == 0u) { n += 8u; x = x >> 8; }
  if ((x & 0x0000000fu) == 0u) { n += 4u; x = x >> 4; }
  if ((x & 0x00000003u) == 0u) { n += 2u; x = x >> 2; }
  if ((x & 0x00000001u) == 0u) { n += 1u; }
  return n;
}""", "ctz32(x | 0x80000000u)", 800000)

    wrap_scalar("bswap32", "bit_idiom", """
static uint32_t bswap32(uint32_t x) {
  return ((x & 0x000000ffu) << 24) | ((x & 0x0000ff00u) << 8) | ((x & 0x00ff0000u) >> 8) | ((x >> 24) & 0x000000ffu);
}""", "bswap32(x)", 1500000)

    wrap_scalar("bitrev32", "bit_idiom", """
static uint32_t bitrev32(uint32_t x) {
  x = ((x & 0x55555555u) << 1) | ((x >> 1) & 0x55555555u);
  x = ((x & 0x33333333u) << 2) | ((x >> 2) & 0x33333333u);
  x = ((x & 0x0f0f0f0fu) << 4) | ((x >> 4) & 0x0f0f0f0fu);
  x = ((x & 0x00ff00ffu) << 8) | ((x >> 8) & 0x00ff00ffu);
  return (x << 16) | (x >> 16);
}""", "bitrev32(x)", 1000000)

    for k in (1, 5, 7, 13, 16, 19, 25):
        wrap_scalar(f"rol_{k}", "rotate", "", f"((x << {k}) | (x >> {32 - k}))", 1800000)
        wrap_scalar(f"ror_{k}", "rotate", "", f"((x >> {k}) | (x << {32 - k}))", 1800000)

    wrap_scalar("rol_var", "rotate", """
static uint32_t rolv(uint32_t x, uint32_t s) {
  uint32_t k = s & 31u;
  return (x << k) | (x >> ((32u - k) & 31u));
}""", "rolv(x, i)", 1200000)

    wrap_scalar("ror_var", "rotate", """
static uint32_t rorv(uint32_t x, uint32_t s) {
  uint32_t k = s & 31u;
  return (x >> k) | (x << ((32u - k) & 31u));
}""", "rorv(x, i)", 1200000)

    wrap_scalar("parity32", "bit_idiom", """
static uint32_t parity(uint32_t x) {
  x ^= x >> 16;
  x ^= x >> 8;
  x ^= x >> 4;
  x ^= x >> 2;
  x ^= x >> 1;
  return x & 1u;
}""", "parity(x)", 1500000)

    wrap_scalar("next_pow2", "bit_idiom", """
static uint32_t next_p2(uint32_t x) {
  x = x - 1u;
  x |= x >> 1;
  x |= x >> 2;
  x |= x >> 4;
  x |= x >> 8;
  x |= x >> 16;
  return x + 1u;
}""", "next_p2(x)", 1500000)

    wrap_scalar("isolate_lsb", "bit_idiom", "", "x & (0u - x)", 1800000)
    wrap_scalar("clear_lsb", "bit_idiom", "", "x & (x - 1u)", 1800000)
    wrap_scalar("gray_encode", "bit_idiom", "", "x ^ (x >> 1)", 1800000)
    wrap_scalar("gray_decode", "bit_idiom", """
static uint32_t gdec(uint32_t x) {
  x ^= x >> 16; x ^= x >> 8; x ^= x >> 4; x ^= x >> 2; x ^= x >> 1;
  return x;
}""", "gdec(x)", 1500000)

    # --- B2: Branchless Arithmetic & Sorting Networks ---
    wrap_scalar("branchless_min_max", "branchless", "", "u32_min(x, acc) ^ u32_max(x, acc)", 1500000)
    wrap_scalar("branchless_abs_diff", "branchless", "", "(x > acc) ? (x - acc) : (acc - x)", 1500000)
    wrap_scalar("branchless_clamp", "branchless", """
static uint32_t clamp32(uint32_t x, uint32_t lo, uint32_t hi) {
  return (x < lo) ? lo : ((x > hi) ? hi : x);
}""", "clamp32(x, 10000u, 90000000u)", 1500000)

    wrap_scalar("avg_floor", "branchless", "", "(x & acc) + ((x ^ acc) >> 1)", 1800000)
    wrap_scalar("avg_ceil", "branchless", "", "(x | acc) - ((x ^ acc) >> 1)", 1800000)
    wrap_scalar("sat_add_u32", "branchless", """
static uint32_t sat_add(uint32_t a, uint32_t b) {
  uint32_t s = a + b;
  return (s < a) ? 0xffffffffu : s;
}""", "sat_add(x, acc)", 1500000)

    wrap_scalar("sat_sub_u32", "branchless", """
static uint32_t sat_sub(uint32_t a, uint32_t b) {
  return (a > b) ? (a - b) : 0u;
}""", "sat_sub(x, acc)", 1500000)

    wrap_scalar("median3", "branchless", """
static uint32_t med3(uint32_t a, uint32_t b, uint32_t c) {
  return u32_max(u32_min(a, b), u32_min(u32_max(a, b), c));
}""", "med3(x, acc, x ^ acc)", 1200000)

    wrap_scalar("sort4_net", "branchless", """
static uint32_t sort4_hash(uint32_t a, uint32_t b, uint32_t c, uint32_t d) {
  uint32_t t0 = u32_min(a, b); uint32_t t1 = u32_max(a, b);
  uint32_t t2 = u32_min(c, d); uint32_t t3 = u32_max(c, d);
  uint32_t s0 = u32_min(t0, t2); uint32_t s2 = u32_max(t0, t2);
  uint32_t s1 = u32_min(t1, t3); uint32_t s3 = u32_max(t1, t3);
  uint32_t m1 = u32_min(s1, s2); uint32_t m2 = u32_max(s1, s2);
  return (s0 * 3u) ^ (m1 * 5u) ^ (m2 * 7u) ^ s3;
}""", "sort4_hash(x, acc, x ^ 0x55555555u, acc + 17u)", 800000)

    wrap_scalar("cmov_chain_6", "branchless", """
static uint32_t cmov6(uint32_t x, uint32_t y) {
  uint32_t a = (x > y) ? (x - y) : (y - x);
  uint32_t b = ((a & 1u) != 0u) ? (a + 7u) : (a ^ 13u);
  uint32_t c = (b > 1000u) ? (b >> 2) : (b << 2);
  uint32_t d = ((c & 4u) != 0u) ? (c + x) : (c ^ y);
  uint32_t e = (d < a) ? (d + 3u) : (d - 3u);
  return ((e & 8u) != 0u) ? e : (e ^ 0x1234u);
}""", "cmov6(x, acc)", 1000000)

    # --- B3: Division / Modulo by Constant & Variable ---
    for d in (3, 5, 7, 10, 11, 13, 17, 100, 255):
        wrap_scalar(f"div_const_{d}", "div_mod", "", f"(x / {d}u)", 1000000)
        wrap_scalar(f"mod_const_{d}", "div_mod", "", f"(x % {d}u)", 1000000)
    wrap_scalar("div_var", "div_mod", "", "x / ((acc & 255u) + 3u)", 600000)
    wrap_scalar("mod_var", "div_mod", "", "x % ((acc & 255u) + 3u)", 600000)
    wrap_scalar("divmod_pair", "div_mod", """
static uint32_t dm(uint32_t x) {
  uint32_t q = x / 10u;
  uint32_t r = x % 10u;
  return (q << 4) ^ r;
}""", "dm(x)", 800000)

    # --- B4: Bitfield Extract / Deposit / Morton / Pack-Unpack ---
    wrap_scalar("bfx_const", "bitfield", "", "((x >> 7) & 0x3ffu) ^ ((x >> 19) & 0x7fu)", 1800000)
    wrap_scalar("bfx_var", "bitfield", "", "(x >> (i & 15u)) & 0xffu", 1200000)
    wrap_scalar("morton2d_enc", "bitfield", """
static uint32_t part1by1(uint32_t n) {
  n &= 0x0000ffffu;
  n = (n ^ (n << 8)) & 0x00ff00ffu;
  n = (n ^ (n << 4)) & 0x0f0f0f0fu;
  n = (n ^ (n << 2)) & 0x33333333u;
  n = (n ^ (n << 1)) & 0x55555555u;
  return n;
}""", "part1by1(x) | (part1by1(acc) << 1)", 800000)

    wrap_scalar("morton2d_dec", "bitfield", """
static uint32_t compact1by1(uint32_t n) {
  n &= 0x55555555u;
  n = (n ^ (n >> 1)) & 0x33333333u;
  n = (n ^ (n >> 2)) & 0x0f0f0f0fu;
  n = (n ^ (n >> 4)) & 0x00ff00ffu;
  n = (n ^ (n >> 8)) & 0x0000ffffu;
  return n;
}""", "compact1by1(x) ^ (compact1by1(x >> 1) << 16)", 800000)

    wrap_scalar("rgb565_pack_unpack", "bitfield", """
static uint32_t rgb_rt(uint32_t x) {
  uint32_t r = (x >> 16) & 255u;
  uint32_t g = (x >> 8) & 255u;
  uint32_t b = x & 255u;
  uint32_t p = ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3);
  uint32_t r2 = ((p >> 11) & 31u) << 3;
  uint32_t g2 = ((p >> 5) & 63u) << 2;
  uint32_t b2 = (p & 31u) << 3;
  return (r2 << 16) | (g2 << 8) | b2;
}""", "rgb_rt(x)", 1200000)

    # --- B5: Crypto / ARX / Hash / PRNG / CRC / LFSR ---
    wrap_scalar("xorshift32", "crypto_arx", """
static uint32_t xs32(uint32_t x) {
  x ^= x << 13;
  x ^= x >> 17;
  x ^= x << 5;
  return x;
}""", "xs32(x)", 1800000)

    wrap_scalar("murmur3_fmix32", "crypto_arx", """
static uint32_t fmix32(uint32_t h) {
  h ^= h >> 16;
  h *= 0x85ebca6bu;
  h ^= h >> 13;
  h *= 0xc2b2ae35u;
  h ^= h >> 16;
  return h;
}""", "fmix32(x)", 1500000)

    wrap_scalar("wang_hash", "crypto_arx", """
static uint32_t wang(uint32_t a) {
  a = (a ^ 61u) ^ (a >> 16);
  a = a + (a << 3);
  a = a ^ (a >> 4);
  a = a * 0x27d4eb2du;
  a = a ^ (a >> 15);
  return a;
}""", "wang(x)", 1500000)

    wrap_scalar("pcg_rxs_m_xs", "crypto_arx", """
static uint32_t pcg_out(uint32_t state) {
  uint32_t word = ((state >> ((state >> 28) + 4u)) ^ state) * 277803737u;
  return (word >> 22) ^ word;
}""", "pcg_out(x)", 1200000)

    wrap_scalar("lfsr_galois", "crypto_arx", """
static uint32_t lfsr_g(uint32_t x) {
  uint32_t lsb = x & 1u;
  return (x >> 1) ^ (0u - lsb & 0x80200003u);
}""", "lfsr_g(x)", 1800000)

    wrap_scalar("crc32_byte", "crypto_arx", """
static uint32_t crc_byte(uint32_t crc, uint32_t byte) {
  crc ^= (byte & 255u);
  for (uint32_t b = 0; b < 8; b++) {
    uint32_t mask = 0u - (crc & 1u);
    crc = (crc >> 1) ^ (0xedb88320u & mask);
  }
  return crc;
}""", "crc_byte(acc, x)", 300000)

    wrap_scalar("adler32_step", "crypto_arx", """
typedef struct { uint32_t s1; uint32_t s2; } Adl;
static Adl adl_step(uint32_t s1, uint32_t s2, uint32_t b) {
  uint32_t n1 = (s1 + (b & 255u)) % 65521u;
  uint32_t n2 = (s2 + n1) % 65521u;
  return (Adl){n1, n2};
}""", "adl_step(acc & 65535u, acc >> 16, x).s2", 600000)

    add("chacha_quarter_round", "crypto_arx", """
uint32_t kernel(void) {
  uint32_t a = 0x61707865u;
  uint32_t b = 0x3320646eu;
  uint32_t c = 0x79622d32u;
  uint32_t d = 0x6b206574u;
  for (uint32_t i = 0; i < 800000; i++) {
    a += b; d ^= a; d = (d << 16) | (d >> 16);
    c += d; b ^= c; b = (b << 12) | (b >> 20);
    a += b; d ^= a; d = (d << 8) | (d >> 24);
    c += d; b ^= c; b = (b << 7) | (b >> 25);
  }
  return a ^ b ^ c ^ d;
}
""")
    add("xtea_rounds", "crypto_arx", """
uint32_t kernel(void) {
  uint32_t v0 = 0x12345678u;
  uint32_t v1 = 0x9abcdef0u;
  uint32_t sum = 0u;
  uint32_t k0 = 0x01234567u;
  uint32_t k1 = 0x89abcdefu;
  for (uint32_t i = 0; i < 1000000; i++) {
    v0 += (((v1 << 4) ^ (v1 >> 5)) + v1) ^ (sum + k0);
    sum += 0x9e3779b9u;
    v1 += (((v0 << 4) ^ (v0 >> 5)) + v0) ^ (sum + k1);
  }
  return v0 ^ v1;
}
""")
    add("speck64_rounds", "crypto_arx", """
uint32_t kernel(void) {
  uint32_t x = 0x12345678u;
  uint32_t y = 0x9abcdef0u;
  uint32_t k = 0x0f0e0d0cu;
  for (uint32_t i = 0; i < 1200000; i++) {
    x = ((x >> 8) | (x << 24));
    x += y;
    x ^= k;
    y = ((y << 3) | (y >> 29));
    y ^= x;
    k = (k + i) ^ 0x9e3779b9u;
  }
  return x ^ y;
}
""")
    add("sha256_sigma_loop", "crypto_arx", """
static uint32_t ror32(uint32_t x, uint32_t n) { return (x >> n) | (x << (32u - n)); }
uint32_t kernel(void) {
  uint32_t a = 0x6a09e667u; uint32_t b = 0xbb67ae85u;
  uint32_t c = 0x3c6ef372u; uint32_t d = 0xa54ff53au;
  uint32_t e = 0x510e527fu; uint32_t f = 0x9b05688cu;
  uint32_t g = 0x1f83d9abu; uint32_t h = 0x5be0cd19u;
  for (uint32_t i = 0; i < 500000; i++) {
    uint32_t s1 = ((e >> 6) | (e << 26)) ^ ((e >> 11) | (e << 21)) ^ ((e >> 25) | (e << 7));
    uint32_t ch = (e & f) ^ ((~e) & g);
    uint32_t t1 = h + s1 + ch + 0x428a2f98u + i;
    uint32_t s0 = ((a >> 2) | (a << 30)) ^ ((a >> 13) | (a << 19)) ^ ((a >> 22) | (a << 10));
    uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
    uint32_t t2 = s0 + maj;
    h = g; g = f; f = e; e = d + t1;
    d = c; c = b; b = a; a = t1 + t2;
  }
  return a ^ b ^ c ^ d ^ e ^ f ^ g ^ h;
}
""")
    add("md5_round_chain", "crypto_arx", """
uint32_t kernel(void) {
  uint32_t a = 0x67452301u; uint32_t b = 0xefcdab89u;
  uint32_t c = 0x98badcfeu; uint32_t d = 0x10325476u;
  for (uint32_t i = 0; i < 800000; i++) {
    uint32_t f = (b & c) | ((~b) & d);
    uint32_t t = a + f + 0xd76aa478u + i;
    t = (t << 7) | (t >> 25);
    a = d; d = c; c = b; b = b + t;
  }
  return a ^ b ^ c ^ d;
}
""")
    add("aes_gf_xtime", "crypto_arx", """
uint32_t kernel(void) {
  uint32_t x = 0x57u;
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 1500000; i++) {
    uint32_t hi = (x >> 7) & 1u;
    x = ((x << 1) ^ (0x1bu & (0u - hi))) & 255u;
    acc = (acc * 31u) ^ x;
  }
  return acc;
}
""")
    add("rc4_prga_256", "crypto_arx", """
// @c2bend arrays: s:u32:8:1
uint32_t kernel(uint32_t *s) {
  uint32_t i = 0u;
  uint32_t j = 0u;
  uint32_t acc = 0u;
  for (uint32_t k = 0; k < 400000; k++) {
    i = (i + 1u) & 255u;
    uint32_t si = s[i] & 255u;
    j = (j + si) & 255u;
    uint32_t sj = s[j] & 255u;
    s[i] = sj;
    s[j] = si;
    uint32_t out = s[(si + sj) & 255u] & 255u;
    acc = (acc * 16777619u) ^ out;
  }
  return acc;
}
""")
    add("feistel_4r_arr", "crypto_arx", """
// @c2bend arrays: buf:u32:9:1
#define N 512
uint32_t kernel(uint32_t *buf) {
  for (uint32_t r = 0; r < 3000; r++) {
    for (uint32_t i = 0; i < N; i += 2) {
      uint32_t l = buf[i];
      uint32_t ri = buf[i + 1u];
      uint32_t f1 = ((ri << 5) ^ (ri >> 7)) + r;
      uint32_t nl = ri;
      uint32_t nr = l ^ f1;
      buf[i] = nl;
      buf[i + 1u] = nr;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < N; i++) { acc = (acc * 16777619u) ^ buf[i]; }
  return acc;
}
""")
    add("fnv1a_arr", "crypto_arx", """
// @c2bend arrays: buf:u32:10:1
uint32_t kernel(uint32_t *buf) {
  uint32_t h = 2166136261u;
  for (uint32_t r = 0; r < 2500; r++) {
    for (uint32_t i = 0; i < 1024; i++) {
      h = (h ^ buf[i]) * 16777619u;
    }
  }
  return h;
}
""")

    # Fill remaining Family B slots up to 90 with parametric bit/ARX/hash/branchless kernels
    rng = random.Random(27200)
    while len(ks) < 90:
        idx = len(ks) + 1
        mode = idx % 5
        r1 = rng.choice([3, 5, 7, 9, 11, 13, 15, 17, 19])
        r2 = rng.choice([2, 4, 6, 8, 10, 12, 14, 16, 23])
        c1 = rng.choice([0x9e3779b9, 0x85ebca6b, 0xc2b2ae35, 0x27d4eb2d, 0x45d9f3b, 0x165667b1])
        if mode == 0:
            # Multi-state ARX mixer (4..8 live regs)
            nreg = rng.choice([4, 6, 8])
            inits = "\n  ".join(f"uint32_t s{j} = {hex((j + 1) * 0x13579bdf)}u;" for j in range(nreg))
            steps = []
            for j in range(nreg):
                nxt = (j + 1) % nreg
                sh = ((r1 + j * 3) % 27) + 1
                steps.append(f"s{j} += s{nxt}; s{nxt} ^= s{j}; s{nxt} = (s{nxt} << {sh}) | (s{nxt} >> {32 - sh});")
            fin = " ^ ".join(f"s{j}" for j in range(nreg))
            add(f"arx{nreg}_{idx}", "crypto_arx", f"""
uint32_t kernel(void) {{
  {inits}
  for (uint32_t i = 0; i < {700000 // (nreg // 2)}; i++) {{
    {' '.join(steps)}
  }}
  return {fin};
}}
""")
        elif mode == 1:
            # Array bit-transform (bswap / popcnt / rotate over array)
            add(f"arr_bitxf_{idx}", "bit_idiom", f"""
// @c2bend arrays: a:u32:9:1
uint32_t kernel(uint32_t *a) {{
  for (uint32_t r = 0; r < 3500; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t x = a[i];
      x = ((x << {r1}) | (x >> {32 - r1})) ^ {hex(c1)}u;
      x = (x ^ (x >> {r2})) * 16777619u;
      a[i] = x;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc ^= a[i]; }}
  return acc;
}}
""")
        elif mode == 2:
            # Branchless bit-predicate + select chain
            wrap_scalar(f"bit_sel_{idx}", "branchless", f"""
static uint32_t bsel_{idx}(uint32_t x, uint32_t y) {{
  uint32_t a = ((x & {hex((1 << (r1 % 16)) - 1)}u) > (y & {hex((1 << (r1 % 16)) - 1)}u)) ? (x ^ {hex(c1)}u) : (y + {r2}u);
  uint32_t b = ((a >> {r2 % 15 + 1}) & 1u) != 0u ? (a + x) : (a ^ y);
  return b ^ (a >> {r1 % 15 + 1});
}}""", f"bsel_{idx}(x, acc)", 1200000)
        elif mode == 3:
            # Multi-return struct bit-mixer
            wrap_scalar(f"struct_mix_{idx}", "crypto_arx", f"""
typedef struct {{ uint32_t lo; uint32_t hi; }} MixP_{idx};
static MixP_{idx} smix_{idx}(uint32_t a, uint32_t b) {{
  uint32_t x = (a ^ (b >> {r1 % 15 + 1})) * {hex(c1)}u;
  uint32_t y = (b + (a << {r2 % 15 + 1})) ^ (x >> {r1 % 11 + 3});
  return (MixP_{idx}){{x, y}};
}}""", f"smix_{idx}(x, acc).lo ^ smix_{idx}(acc, x).hi", 700000)
        else:
            # Magic-const div/mod + bitfield mix
            dv = rng.choice([3, 5, 6, 7, 9, 10, 12, 15, 25, 37, 100])
            wrap_scalar(f"divbit_{dv}_{idx}", "div_mod", "", f"((x / {dv}u) ^ ((x % {dv}u) << {r1 % 15 + 1}))", 900000)

    return ks


# ---------------------------------------------------------------------------
# Family C: Parametric Deterministic C-Kernel Generator (310 kernels)
# ---------------------------------------------------------------------------

def build_parametric_kernels(count: int = 310) -> list[dict[str, Any]]:
    ks: list[dict[str, Any]] = []
    rng = random.Random(27300)

    for idx in range(1, count + 1):
        # Deterministic orthogonal sweep
        depth_roll = idx % 10
        if depth_roll < 6:
            loop_depth = "1d"
        elif depth_roll < 8:
            loop_depth = "2d_rect"
        elif depth_roll == 8:
            loop_depth = "2d_tri"
        else:
            loop_depth = "scalar_only"

        dtype_roll = (idx // 3) % 10
        if dtype_roll < 6:
            dtype = "u32"
        elif dtype_roll < 9:
            dtype = "f32"
        else:
            dtype = "mixed"

        reg_pressure = [2, 3, 4, 6, 8, 10, 12][idx % 7]
        branch_mode = ["none", "if1", "if_else", "nested_if", "tern_chain"][idx % 5]
        helper_mode = ["none", "leaf_scalar", "bool_pred", "struct_pair", "nested_helper"][(idx // 5) % 5]
        access_mode = ["unit", "strided2", "affine", "gather", "window"][(idx // 7) % 5]
        n_arrays = 0 if loop_depth == "scalar_only" else ((idx % 4) + 1)

        c_src = _emit_parametric_kernel(
            idx=idx,
            rng=rng,
            loop_depth=loop_depth,
            dtype=dtype,
            reg_pressure=reg_pressure,
            branch_mode=branch_mode,
            helper_mode=helper_mode,
            access_mode=access_mode,
            n_arrays=n_arrays,
        )
        subcat = f"{loop_depth}_{dtype}_r{reg_pressure}_{branch_mode}"
        ks.append({
            "id": f"gen_{idx:03d}_{loop_depth}_{dtype}",
            "family": "C_parametric",
            "subcat": subcat,
            "dtype": dtype,
            "meta": {
                "loop_depth": loop_depth,
                "reg_pressure": reg_pressure,
                "branch_mode": branch_mode,
                "helper_mode": helper_mode,
                "access_mode": access_mode,
                "n_arrays": n_arrays,
            },
            "c_src": c_src.strip() + "\n",
        })
    return ks


def _emit_parametric_kernel(
    idx: int,
    rng: random.Random,
    loop_depth: str,
    dtype: str,
    reg_pressure: int,
    branch_mode: str,
    helper_mode: str,
    access_mode: str,
    n_arrays: int,
) -> str:
    helpers: list[str] = []
    c1 = rng.choice([3, 5, 7, 11, 13, 17, 29, 31, 65537, 16777619])
    c2 = rng.choice([0x9e3779b9, 0x85ebca6b, 0x27d4eb2d, 0x45d9f3b, 0x1234567])
    sh1 = rng.randint(1, 13)
    sh2 = rng.randint(1, 15)
    f_c1 = rng.choice(["0.5f", "0.25f", "0.125f", "0.0625f", "0.375f"])
    f_c2 = rng.choice(["0.25f", "0.125f", "0.0625f", "0.5f"])

    # Helper declarations
    if helper_mode == "leaf_scalar":
        if dtype == "f32":
            helpers.append(f"static float h_leaf(float x, float y) {{ return x * {f_c1} + y * {f_c2}; }}")
        else:
            helpers.append(f"static uint32_t h_leaf(uint32_t x, uint32_t y) {{ return ((x * {c1}u) ^ (y >> {sh1})) + {sh2}u; }}")
    elif helper_mode == "bool_pred":
        if dtype == "f32":
            helpers.append("static bool h_pred(float x, float y) { return x > y; }")
        else:
            helpers.append(f"static bool h_pred(uint32_t x, uint32_t y) {{ return ((x ^ y) & 7u) < 4u; }}")
    elif helper_mode == "struct_pair":
        helpers.append(f"""typedef struct {{ uint32_t f0; uint32_t f1; }} HPair_{idx};
static HPair_{idx} h_pair(uint32_t a, uint32_t b) {{
  uint32_t u = (a + (b >> {sh1})) * {c1}u;
  uint32_t v = (b ^ (a << {sh2 % 11 + 1})) + {hex(c2)}u;
  return (HPair_{idx}){{u, v}};
}}""")
    elif helper_mode == "nested_helper":
        helpers.append(f"static uint32_t h_inner(uint32_t x) {{ return (x ^ (x >> {sh1})) * {c1}u; }}")
        helpers.append(f"static uint32_t h_outer(uint32_t x, uint32_t y) {{ return h_inner(x + y) ^ (y << {sh2 % 9 + 1}); }}")

    # Array definitions
    arr_decls: list[str] = []
    arr_params: list[str] = []
    arr_names: list[str] = []
    logn = 10 if loop_depth in ("2d_rect", "2d_tri") else 8
    N = 1 << logn
    mask = N - 1

    for a_i in range(n_arrays):
        an = f"a{a_i}"
        if dtype == "f32":
            et = "f32"
        elif dtype == "mixed":
            et = "f32" if (a_i % 2 == 1) else "u32"
        else:
            et = "u32"
        # Always ensure index array for gather is u32
        if access_mode == "gather" and a_i == n_arrays - 1 and n_arrays >= 2:
            et = "u32"
        arr_decls.append(f"{an}:{et}:{logn}:{a_i + 1 + (idx % 7)}")
        arr_params.append(f"{'float' if et == 'f32' else 'uint32_t'} *{an}")
        arr_names.append((an, et))

    meta_line = f"// @c2bend arrays: {' '.join(arr_decls)}" if arr_decls else ""
    sig = f"uint32_t kernel({', '.join(arr_params) if arr_params else 'void'})"

    # Live registers s0 .. s{reg_pressure-1}
    is_f = (dtype == "f32")
    reg_inits: list[str] = []
    for r_i in range(reg_pressure):
        if is_f:
            reg_inits.append(f"  float s{r_i} = {((r_i + 1) * 0.0625):.4f}f;")
        else:
            reg_inits.append(f"  uint32_t s{r_i} = {hex(((r_i + 1) * 2654435761 + idx) & 0xffffffff)}u;")

    # Build inner body statements operating on s0..s{reg_pressure-1} and arrays
    inner: list[str] = []

    # 1. Read from arrays into v_in
    idx_var = "p" if loop_depth in ("2d_rect", "2d_tri") else "i"
    if arr_names:
        a0_n, a0_t = arr_names[0]
        if access_mode == "gather" and len(arr_names) >= 2 and arr_names[-1][1] == "u32":
            g_arr = arr_names[-1][0]
            inner.append(f"uint32_t gidx = {g_arr}[{idx_var}] & {mask}u;")
            read_expr = f"{a0_n}[gidx]"
        elif access_mode == "affine":
            inner.append(f"uint32_t aidx = ({idx_var} * 3u + 5u) & {mask}u;")
            read_expr = f"{a0_n}[aidx]"
        elif access_mode == "window":
            if a0_t == "f32":
                read_expr = f"({a0_n}[{idx_var}] + {a0_n}[({idx_var} + 1u) & {mask}u]) * 0.5f"
            else:
                read_expr = f"({a0_n}[{idx_var}] ^ {a0_n}[({idx_var} + 1u) & {mask}u])"
        else:
            read_expr = f"{a0_n}[{idx_var}]"

        if is_f:
            if a0_t == "f32":
                inner.append(f"float vin = {read_expr};")
            else:
                inner.append(f"float vin = ((float)({read_expr} & 255u)) * 0.00390625f;")
        else:
            if a0_t == "u32":
                inner.append(f"uint32_t vin = {read_expr};")
            else:
                inner.append(f"uint32_t vin = f32_bits({read_expr});")
        # Read second array if available
        if len(arr_names) >= 2:
            a1_n, a1_t = arr_names[1]
            if is_f:
                if a1_t == "f32":
                    inner.append(f"vin = vin * 0.5f + {a1_n}[{idx_var}] * 0.5f;")
                else:
                    inner.append(f"vin = vin * 0.5f + ((float)({a1_n}[{idx_var}] & 255u)) * 0.001953125f;")
            else:
                if a1_t == "u32":
                    inner.append(f"vin = vin ^ {a1_n}[{idx_var}];")
                else:
                    inner.append(f"vin = vin ^ f32_bits({a1_n}[{idx_var}]);")
    else:
        if is_f:
            inner.append("float vin = ((float)(i & 255u)) * 0.00390625f;")
        else:
            inner.append(f"uint32_t vin = (i * {c1}u) ^ {hex(c2)}u;")

    # 2. Helper call
    if helper_mode == "leaf_scalar":
        inner.append("s0 = h_leaf(s0, vin);")
    elif helper_mode == "struct_pair":
        if is_f:
            inner.append(f"HPair_{idx} hp = h_pair(f32_bits(s0), f32_bits(vin));")
            inner.append("s0 = s0 * 0.5f + ((float)((hp.f0 ^ hp.f1) & 255u)) * 0.001953125f;")
        else:
            inner.append(f"HPair_{idx} hp = h_pair(s0, vin);")
            inner.append("s0 = hp.f0; s1 ^= hp.f1;")
    elif helper_mode == "nested_helper":
        if is_f:
            inner.append("uint32_t nh = h_outer(f32_bits(s0), f32_bits(vin));")
            inner.append("s0 = s0 * 0.5f + ((float)(nh & 255u)) * 0.001953125f;")
        else:
            inner.append("s0 = h_outer(s0, vin);")

    # 3. Update live registers (creating real register pressure!)
    for r_i in range(reg_pressure):
        prv = (r_i - 1) % reg_pressure
        nxt = (r_i + 1) % reg_pressure
        if is_f:
            if r_i % 3 == 0:
                inner.append(f"s{r_i} = s{r_i} * 0.5f + s{nxt} * 0.25f + vin * 0.125f;")
            elif r_i % 3 == 1:
                inner.append(f"s{r_i} = s{r_i} * 0.5f - s{prv} * 0.25f + {f_c2};")
            else:
                inner.append(f"s{r_i} = (s{r_i} + s{prv}) * 0.25f + vin * 0.25f;")
        else:
            op = ["+", "^", "-"][r_i % 3]
            sh = ((sh1 + r_i * 3) % 23) + 1
            if r_i == 0:
                inner.append(f"s0 = (s0 {op} vin) ^ (s{nxt} >> {sh});")
            else:
                inner.append(f"s{r_i} = (s{r_i} + (s{prv} << {sh % 13 + 1})) ^ (s{nxt} + {(r_i * 7 + 3)}u);")

    # 4. Branch / conditional pattern
    cond_expr = "h_pred(s0, s1)" if helper_mode == "bool_pred" else ("s0 > s1" if is_f else "((s0 ^ s1) & 3u) < 2u")
    if branch_mode == "if1":
        if is_f:
            inner.append(f"if ({cond_expr}) {{ s0 = s0 * 0.5f + vin * 0.25f; }}")
        else:
            inner.append(f"if ({cond_expr}) {{ s0 = (s0 * {c1}u) ^ vin; }}")
    elif branch_mode == "if_else":
        if is_f:
            inner.append(f"if ({cond_expr}) {{ s0 = s0 * 0.5f + s1 * 0.25f; }} else {{ s1 = s1 * 0.5f - s0 * 0.25f; }}")
        else:
            inner.append(f"if ({cond_expr}) {{ s0 += s1 ^ vin; }} else {{ s1 ^= s0 + {c1}u; }}")
    elif branch_mode == "nested_if":
        if is_f:
            inner.append(f"if ({cond_expr}) {{ if (vin > 0.0f) {{ s0 = s0 * 0.5f + vin; }} else {{ s0 = s0 * 0.5f - vin; }} }} else {{ s1 = s1 * 0.5f + vin * 0.25f; }}")
        else:
            inner.append(f"if ({cond_expr}) {{ if ((vin & 1u) != 0u) {{ s0 += vin; }} else {{ s0 ^= vin >> 2; }} }} else {{ s1 = (s1 + s0) ^ {c1}u; }}")
    elif branch_mode == "tern_chain":
        if is_f:
            inner.append("s0 = (s0 > s1) ? (s0 * 0.5f + 0.125f) : (s1 * 0.5f - 0.125f);")
            inner.append("s1 = (s1 > vin) ? (s1 * 0.5f) : (vin * 0.5f);")
        else:
            inner.append("s0 = (s0 > s1) ? (s0 - s1) : (s1 - s0);")
            inner.append("s1 = ((s0 & 1u) != 0u) ? (s1 + vin) : (s1 ^ vin);")

    # 5. Optional array write-back (RMW / store) on first array
    if arr_names and (idx % 3 != 0):
        a0_n, a0_t = arr_names[0]
        if a0_t == "f32":
            val_w = "s0" if is_f else "((float)(s0 & 255u)) * 0.00390625f"
        else:
            val_w = "f32_bits(s0)" if is_f else "s0"
        inner.append(f"{a0_n}[{idx_var}] = {val_w};")

    # Wrap in loop structure (calibrated so each kernel takes ~1-6 ms)
    body_lines: list[str] = []
    if loop_depth == "scalar_only":
        rounds = 600000 // max(1, reg_pressure // 2)
        body_lines.append(f"  for (uint32_t i = 0; i < {rounds}; i++) {{")
        body_lines.extend(f"    {ln}" for ln in inner)
        body_lines.append("  }")
    elif loop_depth == "1d":
        step = 2 if access_mode == "strided2" else 1
        rounds = (3000 * step) // max(1, reg_pressure // 3)
        inc = "i++" if step == 1 else f"i += {step}"
        body_lines.append(f"  for (uint32_t r = 0; r < {rounds}; r++) {{")
        body_lines.append(f"    for (uint32_t i = 0; i < {N}; {inc}) {{")
        body_lines.extend(f"      {ln}" for ln in inner)
        body_lines.append("    }")
        body_lines.append("  }")
    elif loop_depth == "2d_rect":
        rounds = 600 // max(1, reg_pressure // 3)
        body_lines.append(f"  for (uint32_t r = 0; r < {rounds}; r++) {{")
        body_lines.append("    for (uint32_t i = 0; i < 32; i++) {")
        body_lines.append("      uint32_t row = i << 5;")
        body_lines.append("      for (uint32_t j = 0; j < 32; j++) {")
        body_lines.append("        uint32_t p = row + j;")
        body_lines.extend(f"        {ln}" for ln in inner)
        body_lines.append("      }")
        body_lines.append("    }")
        body_lines.append("  }")
    else:  # 2d_tri
        rounds = 1100 // max(1, reg_pressure // 3)
        body_lines.append(f"  for (uint32_t r = 0; r < {rounds}; r++) {{")
        body_lines.append("    for (uint32_t i = 0; i < 32; i++) {")
        body_lines.append("      uint32_t row = i << 5;")
        body_lines.append("      for (uint32_t j = 0; j < i; j++) {")
        body_lines.append("        uint32_t p = row + j;")
        body_lines.extend(f"        {ln}" for ln in inner)
        body_lines.append("      }")
        body_lines.append("    }")
        body_lines.append("  }")

    # Final checksum across all live regs (+ first array if written)
    if is_f:
        ret_terms = [f"f32_bits(s{r_i})" for r_i in range(reg_pressure)]
    else:
        ret_terms = [f"s{r_i}" for r_i in range(reg_pressure)]
    ret_line = f"  uint32_t out = {' ^ '.join(ret_terms)};"
    extra_arr_chk = ""
    if arr_names and (idx % 3 != 0):
        a0_n, a0_t = arr_names[0]
        v_expr = f"f32_bits({a0_n}[i])" if a0_t == "f32" else f"{a0_n}[i]"
        extra_arr_chk = f"\n  for (uint32_t i = 0; i < {min(N, 64)}; i++) {{ out = (out * 16777619u) ^ {v_expr}; }}"

    parts = []
    if meta_line:
        parts.append(meta_line)
    parts.extend(helpers)
    parts.append(f"{sig} {{\n" + "\n".join(reg_inits) + "\n" + "\n".join(body_lines) + "\n" + ret_line + extra_arr_chk + "\n  return out;\n}")
    return "\n".join(parts)


def generate_all(out_dir: Path) -> list[dict[str, Any]]:
    out_dir.mkdir(parents=True, exist_ok=True)
    corpus = build_tsvc_kernels() + build_bit_crypto_kernels() + build_parametric_kernels(310)
    manifest: list[dict[str, Any]] = []
    for k in corpus:
        kid = k["id"]
        c_path = out_dir / f"{kid}.c"
        b_path = out_dir / f"{kid}.bend"
        bend_src, c_full = translate_c_to_bend(k["c_src"])
        c_path.write_text(c_full)
        b_path.write_text(bend_src)
        rec = {
            "id": kid,
            "family": k["family"],
            "subcat": k["subcat"],
            "dtype": k["dtype"],
            "c_path": str(c_path),
            "bend_path": str(b_path),
            "c_loc": k["c_src"].count("\n"),
            "bend_loc": bend_src.count("\n"),
            "zero_unsafe": "@unsafe" not in bend_src,
        }
        if "meta" in k:
            rec["meta"] = k["meta"]
        manifest.append(rec)
    (out_dir / "manifest.json").write_text(json.dumps(manifest, indent=2))
    return manifest


def main() -> int:
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("/tmp/agy_c2bend_w27/corpus")
    manifest = generate_all(out_dir)
    fams: dict[str, int] = {}
    for m in manifest:
        fams[m["family"]] = fams.get(m["family"], 0) + 1
    print(f"Generated {len(manifest)} (C, Bend) pairs in {out_dir}: {fams}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
