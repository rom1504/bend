#!/usr/bin/env python3
"""Deterministic 1,040-kernel C + Bend corpus generator (0 LLM tokens per program).

Expands the Wave 27 520-kernel corpus (`A_tsvc`, `B_bit_crypto`, `C_parametric`)
with 520 new diverse real-world algorithmic kernels:
  - Family D (`D_parse_fsm`, 120 kernels): Byte/string scanners, tokenizers,
      RLE/LZ-style matchers, varint/delta codecs, finite state machines & VM dispatch
  - Family E (`E_data_struct`, 120 kernels): Open-addressing/chaining hash tables,
      Bloom/CMS sketches, binary/4-ary heaps, BST/AVL/RB/Fenwick/SegTree,
      quicksort/partition/mergesort/linked-list-mergesort/radix-sort
  - Family F (`F_crypto_graph_dp`, 130 kernels): Bit-packing, bitsets, CRC/GF(256)/RS,
      ChaCha/SipHash/XXHash/AES/SHA256/Blake2s, integer matmul, prime sieves,
      CSR BFS/Bellman-Ford/Dijkstra/Floyd-Warshall/Union-Find/PageRank, DP tables
  - Family G (`G_stencil_soa_state`, 150 kernels): Multi-array 1D/2D stencils,
      fused/Kahan/Welford reductions, SoA vs AoS (particles, RGBA, complex, quat, ray),
      and multi-value loop states (6..16 live loop-carried variables)
"""
from __future__ import annotations

import json
import random
import sys
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
W27_DIR = HERE.parent / "c2bend_miner_w27"
sys.path.insert(0, str(W27_DIR))
from c2bend import translate_c_to_bend  # noqa: E402
from gen_corpus import (  # noqa: E402
    build_bit_crypto_kernels,
    build_parametric_kernels,
    build_tsvc_kernels,
)


# ---------------------------------------------------------------------------
# Family D: Byte/String Scanners, Tokenizers, RLE/LZ, FSMs (120 kernels)
# ---------------------------------------------------------------------------

def build_parse_fsm_kernels() -> list[dict[str, Any]]:
    ks: list[dict[str, Any]] = []

    def add(name: str, subcat: str, dtype: str, c_src: str) -> None:
        ks.append({
            "id": f"pfsm_{len(ks)+1:03d}_{name}",
            "family": "D_parse_fsm",
            "subcat": subcat,
            "dtype": dtype,
            "c_src": c_src.strip() + "\n",
        })

    # --- D1: Byte/String Scanners (30 kernels) ---
    # memchr / sentinel scan variants (5)
    for idx, (target, reps, mask) in enumerate([
        (0, 2500, 255), (10, 2500, 255), (32, 2500, 127), (59, 2500, 63), (255, 2500, 255)
    ]):
        add(f"memchr_t{target}_{idx}", "scanner", "u32", f"""
// @c2bend arrays: buf:u32:10:11
uint32_t kernel(uint32_t *buf) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < {reps}; r++) {{
    uint32_t found = 1024u;
    uint32_t hit = 0u;
    uint32_t needle = ({target}u + (r & 7u)) & {mask}u;
    for (uint32_t i = 0; i < 1024; i++) {{
      uint32_t b = buf[i] & {mask}u;
      if (hit == 0u && b == needle) {{
        found = i;
        hit = 1u;
      }}
    }}
    acc = (acc * 16777619u) ^ found ^ hit;
  }}
  return acc;
}}
""")

    # SWAR 4-byte-per-word zero-byte / target-byte scan (5)
    for idx, pat in enumerate([0x00000000, 0x20202020, 0x0A0A0A0A, 0x2C2C2C2C, 0x3B3B3B3B]):
        add(f"swar_scan_{idx}", "scanner", "u32", f"""
// @c2bend arrays: words:u32:9:12
uint32_t kernel(uint32_t *words) {{
  uint32_t hits = 0u;
  for (uint32_t r = 0; r < 4000; r++) {{
    uint32_t pat = {pat}u ^ (r & 15u);
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t x = words[i] ^ pat;
      uint32_t z = (x - 0x01010101u) & (~x) & 0x80808080u;
      if (z != 0u) {{ hits += 1u; }}
    }}
  }}
  return hits;
}}
""")

    # ASCII character-class scanners (10)
    char_preds = [
        ("digits", "b >= 48u && b <= 57u"),
        ("upper", "b >= 65u && b <= 90u"),
        ("lower", "b >= 97u && b <= 122u"),
        ("alpha", "(b >= 65u && b <= 90u) || (b >= 97u && b <= 122u)"),
        ("alnum", "(b >= 48u && b <= 57u) || (b >= 65u && b <= 90u) || (b >= 97u && b <= 122u)"),
        ("space", "b == 32u || b == 9u || b == 10u || b == 13u"),
        ("hexdig", "(b >= 48u && b <= 57u) || (b >= 65u && b <= 70u) || (b >= 97u && b <= 102u)"),
        ("ident", "(b >= 65u && b <= 90u) || (b >= 97u && b <= 122u) || b == 95u"),
        ("punct", "(b >= 33u && b <= 47u) || (b >= 58u && b <= 64u)"),
        ("ctrl", "b < 32u || b == 127u"),
    ]
    for cname, pred in char_preds:
        add(f"ascii_cls_{cname}", "scanner", "u32", f"""
// @c2bend arrays: buf:u32:10:13
uint32_t kernel(uint32_t *buf) {{
  uint32_t cnt = 0u;
  uint32_t h = 2166136261u;
  for (uint32_t r = 0; r < 2200; r++) {{
    for (uint32_t i = 0; i < 1024; i++) {{
      uint32_t b = (buf[i] + r) & 127u;
      if ({pred}) {{
        cnt += 1u;
        h = (h ^ b) * 16777619u;
      }}
    }}
  }}
  return cnt ^ h;
}}
""")

    # Delimiter, bracket-depth, CSV, JSON string, hex/dec parse, casefold (10)
    add("bracket_depth", "scanner", "u32", """
// @c2bend arrays: buf:u32:10:14
uint32_t kernel(uint32_t *buf) {
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 2200; r++) {
    uint32_t depth = 0u;
    uint32_t maxd = 0u;
    uint32_t errs = 0u;
    for (uint32_t i = 0; i < 1024; i++) {
      uint32_t b = (buf[i] + r) & 7u;
      if (b == 0u || b == 1u) {
        depth += 1u;
        if (depth > maxd) { maxd = depth; }
      } else if (b == 2u || b == 3u) {
        if (depth > 0u) { depth -= 1u; } else { errs += 1u; }
      }
    }
    acc = (acc * 31u) ^ depth ^ (maxd << 8) ^ (errs << 16);
  }
  return acc;
}
""")
    add("csv_quote_scan", "scanner", "u32", """
// @c2bend arrays: buf:u32:10:15
uint32_t kernel(uint32_t *buf) {
  uint32_t fields = 0u;
  uint32_t rows = 0u;
  for (uint32_t r = 0; r < 2200; r++) {
    uint32_t in_q = 0u;
    for (uint32_t i = 0; i < 1024; i++) {
      uint32_t b = (buf[i] ^ r) & 31u;
      if (b == 1u) {
        in_q ^= 1u;
      } else if (in_q == 0u && b == 2u) {
        fields += 1u;
      } else if (in_q == 0u && b == 3u) {
        rows += 1u;
      }
    }
  }
  return fields ^ (rows << 12);
}
""")
    add("json_escape_scan", "scanner", "u32", """
// @c2bend arrays: buf:u32:10:16
uint32_t kernel(uint32_t *buf) {
  uint32_t strs = 0u;
  uint32_t esc_cnt = 0u;
  uint32_t chars = 0u;
  for (uint32_t r = 0; r < 2200; r++) {
    uint32_t in_s = 0u;
    uint32_t esc = 0u;
    for (uint32_t i = 0; i < 1024; i++) {
      uint32_t b = (buf[i] + r) & 31u;
      if (esc != 0u) {
        esc = 0u;
        esc_cnt += 1u;
      } else if (in_s != 0u) {
        if (b == 1u) { esc = 1u; }
        else if (b == 2u) { in_s = 0u; strs += 1u; }
        else { chars += 1u; }
      } else if (b == 2u) {
        in_s = 1u;
      }
    }
  }
  return strs ^ (esc_cnt << 8) ^ (chars << 16);
}
""")
    for base_n, bname in [(10, "dec_parse"), (16, "hex_parse"), (8, "oct_parse")]:
        add(bname, "scanner", "u32", f"""
// @c2bend arrays: buf:u32:10:17
uint32_t kernel(uint32_t *buf) {{
  uint32_t total = 0u;
  for (uint32_t r = 0; r < 2400; r++) {{
    uint32_t val = 0u;
    for (uint32_t i = 0; i < 1024; i++) {{
      uint32_t d = (buf[i] + r) & 31u;
      if (d < {base_n}u) {{
        val = val * {base_n}u + d;
      }} else {{
        total ^= val;
        val = 0u;
      }}
    }}
    total += val;
  }}
  return total;
}}
""")
    add("ascii_tolower_copy", "scanner", "u32", """
// @c2bend arrays: src:u32:9:18 dst:u32:9:19
uint32_t kernel(uint32_t *src, uint32_t *dst) {
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      uint32_t b = (src[i] + r) & 127u;
      dst[i] = (b >= 65u && b <= 90u) ? (b + 32u) : b;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) { acc = (acc * 16777619u) ^ dst[i]; }
  return acc;
}
""")
    add("ascii_toupper_branch", "scanner", "u32", """
// @c2bend arrays: src:u32:9:20 dst:u32:9:21
uint32_t kernel(uint32_t *src, uint32_t *dst) {
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      uint32_t b = (src[i] ^ r) & 127u;
      if (b >= 97u && b <= 122u) { dst[i] = b - 32u; } else { dst[i] = b; }
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) { acc = (acc * 16777619u) ^ dst[i]; }
  return acc;
}
""")
    add("base64_decode_loop", "scanner", "u32", """
// @c2bend arrays: src:u32:9:22 dst:u32:9:23
uint32_t kernel(uint32_t *src, uint32_t *dst) {
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < 512; i += 4) {
      uint32_t a = src[i] & 63u;
      uint32_t b = src[i + 1u] & 63u;
      uint32_t c = src[i + 2u] & 63u;
      uint32_t d = src[i + 3u] & 63u;
      uint32_t pack = (a << 18) | (b << 12) | (c << 6) | d;
      dst[i] = (pack >> 16) & 255u;
      dst[i + 1u] = (pack >> 8) & 255u;
      dst[i + 2u] = pack & 255u;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) { acc = (acc * 16777619u) ^ dst[i]; }
  return acc;
}
""")
    add("ws_collapse_compact", "scanner", "u32", """
// @c2bend arrays: src:u32:9:24 dst:u32:9:25
uint32_t kernel(uint32_t *src, uint32_t *dst) {
  uint32_t last_w = 0u;
  for (uint32_t r = 0; r < 3000; r++) {
    uint32_t w = 0u;
    uint32_t prev_ws = 0u;
    for (uint32_t i = 0; i < 512; i++) {
      uint32_t b = (src[i] + r) & 31u;
      if (b == 0u || b == 1u) {
        if (prev_ws == 0u) {
          dst[w & 511u] = 32u;
          w += 1u;
          prev_ws = 1u;
        }
      } else {
        dst[w & 511u] = b + 64u;
        w += 1u;
        prev_ws = 0u;
      }
    }
    last_w ^= w;
  }
  uint32_t acc = last_w;
  for (uint32_t i = 0; i < 512; i++) { acc = (acc * 16777619u) ^ dst[i]; }
  return acc;
}
""")

    # --- D2: Tokenizers & UTF-8 / Protocol Scanners (20 kernels) ---
    for idx in range(8):
        n_cls = 4 + (idx % 5)
        add(f"lexer_tok_{n_cls}cls_{idx}", "tokenizer", "u32", f"""
// @c2bend arrays: src:u32:10:3{idx} tok:u32:10:4{idx}
uint32_t kernel(uint32_t *src, uint32_t *tok) {{
  uint32_t ntok = 0u;
  for (uint32_t r = 0; r < 1800; r++) {{
    uint32_t st = 0u;
    uint32_t cur_h = 0u;
    uint32_t w = 0u;
    for (uint32_t i = 0; i < 1024; i++) {{
      uint32_t c = (src[i] + r + {idx}u) & 63u;
      uint32_t cls = (c < 8u) ? 0u : ((c < 20u) ? 1u : ((c < 44u) ? 2u : ((c < 56u) ? 3u : 4u)));
      if (cls == 0u) {{
        if (st != 0u) {{
          tok[w & 1023u] = (st << 24) ^ cur_h;
          w += 1u;
          st = 0u;
          cur_h = 0u;
        }}
      }} else if (cls == st) {{
        cur_h = (cur_h * 33u) ^ c;
      }} else {{
        if (st != 0u) {{
          tok[w & 1023u] = (st << 24) ^ cur_h;
          w += 1u;
        }}
        st = cls;
        cur_h = c;
      }}
    }}
    ntok ^= w;
  }}
  uint32_t acc = ntok;
  for (uint32_t i = 0; i < 1024; i++) {{ acc = (acc * 16777619u) ^ tok[i]; }}
  return acc;
}}
""")

    for idx in range(6):
        add(f"utf8_decode_{idx}", "tokenizer", "u32", f"""
// @c2bend arrays: buf:u32:10:5{idx}
uint32_t kernel(uint32_t *buf) {{
  uint32_t cp_sum = 0u;
  uint32_t err_cnt = 0u;
  for (uint32_t r = 0; r < 2000; r++) {{
    uint32_t need = 0u;
    uint32_t cp = 0u;
    for (uint32_t i = 0; i < 1024; i++) {{
      uint32_t b = (buf[i] + r + {idx * 17}u) & 255u;
      if (need == 0u) {{
        if (b < 128u) {{ cp_sum += b; }}
        else if (b >= 194u && b <= 223u) {{ cp = b & 31u; need = 1u; }}
        else if (b >= 224u && b <= 239u) {{ cp = b & 15u; need = 2u; }}
        else if (b >= 240u && b <= 244u) {{ cp = b & 7u; need = 3u; }}
        else {{ err_cnt += 1u; }}
      }} else {{
        if ((b & 192u) == 128u) {{
          cp = (cp << 6) | (b & 63u);
          need -= 1u;
          if (need == 0u) {{ cp_sum ^= cp; }}
        }} else {{
          err_cnt += 1u;
          need = 0u;
        }}
      }}
    }}
  }}
  return cp_sum ^ (err_cnt << 16);
}}
""")

    for idx in range(6):
        add(f"kv_header_scan_{idx}", "tokenizer", "u32", f"""
// @c2bend arrays: buf:u32:10:6{idx}
uint32_t kernel(uint32_t *buf) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 2000; r++) {{
    uint32_t mode = 0u;
    uint32_t kh = 2166136261u;
    uint32_t vh = 2166136261u;
    for (uint32_t i = 0; i < 1024; i++) {{
      uint32_t b = (buf[i] ^ (r + {idx}u)) & 63u;
      if (b == 0u) {{
        acc ^= kh ^ vh;
        kh = 2166136261u;
        vh = 2166136261u;
        mode = 0u;
      }} else if (b == 1u && mode == 0u) {{
        mode = 1u;
      }} else if (mode == 0u) {{
        kh = (kh ^ b) * 16777619u;
      }} else {{
        vh = (vh ^ b) * 16777619u;
      }}
    }}
  }}
  return acc;
}}
""")

    # --- D3: RLE / LZ / Varint / Delta / MTF (30 kernels) ---
    for idx in range(4):
        mask = 3 + idx * 4
        add(f"rle_encode_{idx}", "rle_lz", "u32", f"""
// @c2bend arrays: src:u32:9:7{idx} out_v:u32:9:8{idx} out_c:u32:9:9{idx}
uint32_t kernel(uint32_t *src, uint32_t *out_v, uint32_t *out_c) {{
  uint32_t total = 0u;
  for (uint32_t r = 0; r < 3000; r++) {{
    uint32_t cur = src[0] & {mask}u;
    uint32_t run = 1u;
    uint32_t w = 0u;
    for (uint32_t i = 1; i < 512; i++) {{
      uint32_t v = (src[i] + r) & {mask}u;
      if (v == cur && run < 255u) {{
        run += 1u;
      }} else {{
        out_v[w & 511u] = cur;
        out_c[w & 511u] = run;
        w += 1u;
        cur = v;
        run = 1u;
      }}
    }}
    out_v[w & 511u] = cur;
    out_c[w & 511u] = run;
    total ^= w;
  }}
  uint32_t acc = total;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ out_v[i] ^ (out_c[i] << 8); }}
  return acc;
}}
""")
    for idx in range(4):
        add(f"rle_decode_{idx}", "rle_lz", "u32", f"""
// @c2bend arrays: in_v:u32:8:7{idx+4} in_c:u32:8:8{idx+4} dst:u32:9:9{idx+4}
uint32_t kernel(uint32_t *in_v, uint32_t *in_c, uint32_t *dst) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 2500; r++) {{
    uint32_t w = 0u;
    for (uint32_t i = 0; i < 128; i++) {{
      uint32_t v = in_v[i] ^ r;
      uint32_t cnt = (in_c[i] & 3u) + 1u;
      for (uint32_t k = 0; k < 4; k++) {{
        if (k < cnt) {{
          dst[w & 511u] = v;
          w += 1u;
        }}
      }}
    }}
    acc ^= w;
  }}
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ dst[i]; }}
  return acc;
}}
""")

    # LZ77 hash-chain match finder & match copy (10)
    for idx in range(6):
        win = 64 << (idx % 3)
        add(f"lz77_match_find_{idx}", "rle_lz", "u32", f"""
// @c2bend arrays: src:u32:9:10{idx} htab:u32:8:11{idx}
uint32_t kernel(uint32_t *src, uint32_t *htab) {{
  uint32_t matches = 0u;
  uint32_t mlen_sum = 0u;
  for (uint32_t r = 0; r < 1200; r++) {{
    for (uint32_t i = 0; i < 504; i++) {{
      uint32_t v0 = (src[i] + r) & 15u;
      uint32_t v1 = (src[i + 1u] + r) & 15u;
      uint32_t v2 = (src[i + 2u] + r) & 15u;
      uint32_t h = ((v0 << 8) ^ (v1 << 4) ^ v2) & 255u;
      uint32_t cand = htab[h] & 511u;
      htab[h] = i;
      if (cand < i && (i - cand) < {win}u) {{
        uint32_t ml = 0u;
        uint32_t ok = 1u;
        for (uint32_t k = 0; k < 8; k++) {{
          if (ok != 0u && ((src[(cand + k) & 511u] ^ src[i + k]) & 15u) == 0u) {{
            ml += 1u;
          }} else {{
            ok = 0u;
          }}
        }}
        if (ml >= 3u) {{
          matches += 1u;
          mlen_sum += ml;
        }}
      }}
    }}
  }}
  return matches ^ (mlen_sum << 10);
}}
""")
    for idx in range(4):
        add(f"lz77_copy_expand_{idx}", "rle_lz", "u32", f"""
// @c2bend arrays: cmd:u32:8:12{idx} dst:u32:10:13{idx}
uint32_t kernel(uint32_t *cmd, uint32_t *dst) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1800; r++) {{
    uint32_t w = 16u;
    for (uint32_t i = 0; i < 256; i++) {{
      uint32_t c = cmd[i] ^ r;
      if ((c & 1u) == 0u) {{
        dst[w & 1023u] = (c >> 1) & 255u;
        w += 1u;
      }} else {{
        uint32_t dist = ((c >> 1) & 15u) + 1u;
        uint32_t mlen = ((c >> 5) & 3u) + 2u;
        for (uint32_t k = 0; k < 5; k++) {{
          if (k < mlen) {{
            uint32_t src_i = (w - dist) & 1023u;
            dst[w & 1023u] = dst[src_i];
            w += 1u;
          }}
        }}
      }}
    }}
    acc ^= w;
  }}
  for (uint32_t i = 0; i < 1024; i++) {{ acc = (acc * 16777619u) ^ dst[i]; }}
  return acc;
}}
""")

    # Varint / LEB128 encode & decode (6)
    for idx in range(3):
        add(f"varint_encode_{idx}", "rle_lz", "u32", f"""
// @c2bend arrays: src:u32:9:14{idx} dst:u32:11:15{idx}
uint32_t kernel(uint32_t *src, uint32_t *dst) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1500; r++) {{
    uint32_t w = 0u;
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t v = (src[i] >> {idx * 4}) ^ r;
      uint32_t cont = 1u;
      for (uint32_t b = 0; b < 5; b++) {{
        if (cont != 0u) {{
          uint32_t byte = v & 127u;
          v = v >> 7;
          if (v != 0u) {{
            dst[w & 2047u] = byte | 128u;
          }} else {{
            dst[w & 2047u] = byte;
            cont = 0u;
          }}
          w += 1u;
        }}
      }}
    }}
    acc ^= w;
  }}
  for (uint32_t i = 0; i < 2048; i++) {{ acc = (acc * 16777619u) ^ dst[i]; }}
  return acc;
}}
""")
    for idx in range(3):
        add(f"varint_decode_{idx}", "rle_lz", "u32", f"""
// @c2bend arrays: src:u32:10:16{idx} dst:u32:9:17{idx}
uint32_t kernel(uint32_t *src, uint32_t *dst) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 2000; r++) {{
    uint32_t val = 0u;
    uint32_t sh = 0u;
    uint32_t w = 0u;
    for (uint32_t i = 0; i < 1024; i++) {{
      uint32_t b = (src[i] + r) & 255u;
      val |= (b & 127u) << (sh & 31u);
      sh += 7u;
      if ((b & 128u) == 0u || sh >= 28u) {{
        dst[w & 511u] = val;
        w += 1u;
        val = 0u;
        sh = 0u;
      }}
    }}
    acc ^= w;
  }}
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ dst[i]; }}
  return acc;
}}
""")

    # Delta / ZigZag / MTF (6)
    for idx in range(3):
        add(f"delta_zigzag_{idx}", "rle_lz", "u32", f"""
// @c2bend arrays: src:u32:9:18{idx} dst:u32:9:19{idx}
uint32_t kernel(uint32_t *src, uint32_t *dst) {{
  for (uint32_t r = 0; r < 4000; r++) {{
    uint32_t prev = r;
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t cur = src[i];
      uint32_t d = cur - prev;
      uint32_t zz = (d << 1) ^ (0u - (d >> 31));
      dst[i] = zz;
      prev = cur;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ dst[i]; }}
  return acc;
}}
""")
    for idx in range(3):
        add(f"mtf_encode_{idx}", "rle_lz", "u32", f"""
// @c2bend arrays: src:u32:8:20{idx} tbl:u32:4:21{idx} dst:u32:8:22{idx}
uint32_t kernel(uint32_t *src, uint32_t *tbl, uint32_t *dst) {{
  for (uint32_t i = 0; i < 16; i++) {{ tbl[i] = i; }}
  for (uint32_t r = 0; r < 1000; r++) {{
    for (uint32_t i = 0; i < 256; i++) {{
      uint32_t sym = (src[i] + r) & 15u;
      uint32_t pos = 0u;
      for (uint32_t j = 0; j < 16; j++) {{
        if (tbl[j] == sym) {{ pos = j; }}
      }}
      dst[i] = pos;
      for (uint32_t j = 0; j < 15; j++) {{
        uint32_t k = 15u - j;
        if (k <= pos && k > 0u) {{ tbl[k] = tbl[k - 1u]; }}
      }}
      tbl[0] = sym;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 256; i++) {{ acc = (acc * 16777619u) ^ dst[i]; }}
  return acc;
}}
""")

    # --- D4: Finite State Machines & Bytecode VM Dispatch (40 kernels) ---
    # Multi-state if-else dispatch chains (4, 6, 8, 10, 12, 16 states) (20)
    for idx in range(20):
        n_states = [4, 6, 8, 10, 12, 16][idx % 6]
        branches = []
        for s in range(n_states):
            kw = "if" if s == 0 else "else if"
            ns1 = (s * 3 + 1 + idx) % n_states
            ns2 = (s * 5 + 2 + idx) % n_states
            op_kind = (s + idx) % 4
            if op_kind == 0:
                upd = f"acc = (acc + sym + {s + 1}u); st = ((sym & 1u) != 0u) ? {ns1}u : {ns2}u;"
            elif op_kind == 1:
                upd = f"acc = (acc ^ (sym * {s + 3}u)); st = ((sym & 2u) != 0u) ? {ns1}u : {ns2}u;"
            elif op_kind == 2:
                upd = f"acc = ((acc << 1) | (acc >> 31)) + sym; st = (sym > 7u) ? {ns1}u : {ns2}u;"
            else:
                upd = f"acc = acc * 33u ^ (sym + {s}u); st = ((acc & 1u) != 0u) ? {ns1}u : {ns2}u;"
            branches.append(f"{kw} (st == {s}u) {{ {upd} }}")
        body_chain = "\n      ".join(branches)
        add(f"fsm_chain_{n_states}st_{idx}", "fsm_dispatch", "u32", f"""
// @c2bend arrays: inp:u32:10:23{idx}
uint32_t kernel(uint32_t *inp) {{
  uint32_t acc = 2166136261u;
  uint32_t st = 0u;
  for (uint32_t r = 0; r < 1800; r++) {{
    for (uint32_t i = 0; i < 1024; i++) {{
      uint32_t sym = (inp[i] + r) & 15u;
      {body_chain}
    }}
  }}
  return acc ^ st;
}}
""")

    # Table-driven DFA + Bytecode VM dispatch loops (20)
    for idx in range(8):
        n_sym = [4, 8, 16, 8][idx % 4]
        log_sym = [2, 3, 4, 3][idx % 4]
        add(f"dfa_table_{n_sym}sym_{idx}", "fsm_dispatch", "u32", f"""
// @c2bend arrays: inp:u32:10:25{idx} trans:u32:9:26{idx} out_t:u32:9:27{idx}
uint32_t kernel(uint32_t *inp, uint32_t *trans, uint32_t *out_t) {{
  uint32_t st = 0u;
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 2200; r++) {{
    for (uint32_t i = 0; i < 1024; i++) {{
      uint32_t sym = (inp[i] + r) & {n_sym - 1}u;
      uint32_t idx = ((st << {log_sym}) | sym) & 511u;
      st = trans[idx] & 31u;
      acc = (acc * 3u) ^ out_t[idx];
    }}
  }}
  return acc ^ st;
}}
""")

    for idx in range(12):
        n_ops = [8, 10, 12, 16][idx % 4]
        op_cases = []
        for op in range(n_ops):
            kw = "if" if op == 0 else "else if"
            k = op % 8
            if k == 0:
                act = "r0 = r0 + r1 + imm;"
            elif k == 1:
                act = "r1 = r1 ^ (r2 + imm);"
            elif k == 2:
                act = "r2 = (r2 * 3u) + r3;"
            elif k == 3:
                act = "r3 = (r3 >> 1) ^ r0;"
            elif k == 4:
                act = "r0 = mem[imm & 255u] + r2;"
            elif k == 5:
                act = "mem[imm & 255u] = r0 ^ r1;"
            elif k == 6:
                act = "r1 = (r0 > r2) ? (r0 - r2) : (r2 - r0);"
            else:
                act = "r2 = r2 + (r3 & 255u) + imm;"
            op_cases.append(f"{kw} (op == {op}u) {{ {act} }}")
        vm_chain = "\n      ".join(op_cases)
        add(f"vm_dispatch_{n_ops}op_{idx}", "fsm_dispatch", "u32", f"""
// @c2bend arrays: prog:u32:9:28{idx} mem:u32:8:29{idx}
uint32_t kernel(uint32_t *prog, uint32_t *mem) {{
  uint32_t r0 = 1u;
  uint32_t r1 = 3u;
  uint32_t r2 = 7u;
  uint32_t r3 = 11u;
  for (uint32_t r = 0; r < 2200; r++) {{
    for (uint32_t pc = 0; pc < 512; pc++) {{
      uint32_t ins = prog[pc] ^ r;
      uint32_t op = ins & {n_ops - 1 if (n_ops & (n_ops - 1)) == 0 else 7}u;
      if ({n_ops}u == 10u) {{ op = ins % 10u; }}
      else if ({n_ops}u == 12u) {{ op = ins % 12u; }}
      uint32_t imm = (ins >> 8) & 255u;
      {vm_chain}
    }}
  }}
  return r0 ^ (r1 << 1) ^ (r2 << 2) ^ (r3 << 3) ^ mem[0];
}}
""")

    return ks


# ---------------------------------------------------------------------------
# Family E: Hash Tables, Heaps, Trees, Sorting, Linked Lists (120 kernels)
# ---------------------------------------------------------------------------

def build_data_struct_kernels() -> list[dict[str, Any]]:
    ks: list[dict[str, Any]] = []

    def add(name: str, subcat: str, dtype: str, c_src: str) -> None:
        ks.append({
            "id": f"ds_{len(ks)+1:03d}_{name}",
            "family": "E_data_struct",
            "subcat": subcat,
            "dtype": dtype,
            "c_src": c_src.strip() + "\n",
        })

    # --- E1: Hash Tables & Sketches (30 kernels) ---
    # Linear probing (6)
    for idx, logn in enumerate([8, 9, 10, 8, 9, 10]):
        sz = 1 << logn
        mask = sz - 1
        reps = 1800 if logn == 8 else (1000 if logn == 9 else 600)
        add(f"ht_linprobe_{sz}_{idx}", "hashtable", "u32", f"""
// @c2bend arrays: keys:u32:{logn}:30{idx} vals:u32:{logn}:31{idx} qry:u32:8:32{idx}
uint32_t kernel(uint32_t *keys, uint32_t *vals, uint32_t *qry) {{
  for (uint32_t i = 0; i < {sz}; i++) {{ keys[i] = 0u; vals[i] = 0u; }}
  uint32_t hits = 0u;
  for (uint32_t r = 0; r < {reps}; r++) {{
    for (uint32_t q = 0; q < 128; q++) {{
      uint32_t k = (qry[q] ^ r) | 1u;
      uint32_t h = (k * 2654435761u) & {mask}u;
      uint32_t done = 0u;
      for (uint32_t p = 0; p < 8; p++) {{
        if (done == 0u) {{
          uint32_t slot = (h + p) & {mask}u;
          uint32_t ek = keys[slot];
          if (ek == 0u) {{
            keys[slot] = k;
            vals[slot] = k ^ r;
            done = 1u;
          }} else if (ek == k) {{
            hits += vals[slot];
            done = 1u;
          }}
        }}
      }}
    }}
  }}
  return hits ^ keys[0];
}}
""")

    # Quadratic probing (5)
    for idx in range(5):
        add(f"ht_quadprobe_{idx}", "hashtable", "u32", f"""
// @c2bend arrays: keys:u32:9:33{idx} vals:u32:9:34{idx} qry:u32:8:35{idx}
uint32_t kernel(uint32_t *keys, uint32_t *vals, uint32_t *qry) {{
  for (uint32_t i = 0; i < 512; i++) {{ keys[i] = 0u; vals[i] = 0u; }}
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1100; r++) {{
    for (uint32_t q = 0; q < 128; q++) {{
      uint32_t k = (qry[q] + r + {idx}u) | 1u;
      uint32_t h = ((k ^ (k >> 16)) * 2246822519u) & 511u;
      uint32_t done = 0u;
      for (uint32_t p = 0; p < 8; p++) {{
        if (done == 0u) {{
          uint32_t slot = (h + ((p * (p + 1u)) >> 1)) & 511u;
          uint32_t ek = keys[slot];
          if (ek == k) {{ acc ^= vals[slot]; done = 1u; }}
          else if (ek == 0u) {{ keys[slot] = k; vals[slot] = q + r; done = 1u; }}
        }}
      }}
    }}
  }}
  return acc;
}}
""")

    # Robin Hood / Double Hashing (5)
    for idx in range(5):
        add(f"ht_dblhash_{idx}", "hashtable", "u32", f"""
// @c2bend arrays: keys:u32:9:36{idx} vals:u32:9:37{idx} qry:u32:8:38{idx}
uint32_t kernel(uint32_t *keys, uint32_t *vals, uint32_t *qry) {{
  for (uint32_t i = 0; i < 512; i++) {{ keys[i] = 0u; vals[i] = 0u; }}
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1100; r++) {{
    for (uint32_t q = 0; q < 128; q++) {{
      uint32_t k = (qry[q] ^ (r * 3u + {idx}u)) | 1u;
      uint32_t h1 = (k * 2654435761u) & 511u;
      uint32_t h2 = (((k * 2246822519u) >> 16) & 63u) | 1u;
      uint32_t done = 0u;
      for (uint32_t p = 0; p < 8; p++) {{
        if (done == 0u) {{
          uint32_t slot = (h1 + p * h2) & 511u;
          uint32_t ek = keys[slot];
          if (ek == k) {{ acc += vals[slot]; done = 1u; }}
          else if (ek == 0u) {{ keys[slot] = k; vals[slot] = k + 1u; done = 1u; }}
        }}
      }}
    }}
  }}
  return acc;
}}
""")

    # Separate chaining via index pool (8)
    for idx in range(8):
        add(f"ht_chain_pool_{idx}", "hashtable", "u32", f"""
// @c2bend arrays: head:u32:8:39{idx} nxt:u32:9:40{idx} nkey:u32:9:41{idx} nval:u32:9:42{idx}
uint32_t kernel(uint32_t *head, uint32_t *nxt, uint32_t *nkey, uint32_t *nval) {{
  for (uint32_t i = 0; i < 256; i++) {{ head[i] = 511u; }}
  for (uint32_t i = 0; i < 510; i++) {{
    uint32_t k = (i * 37u + {idx + 1}u);
    uint32_t b = (k * 2654435761u) & 255u;
    nkey[i] = k;
    nval[i] = k ^ 0x5A5A5A5Au;
    nxt[i] = head[b];
    head[b] = i;
  }}
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1400; r++) {{
    for (uint32_t q = 0; q < 256; q++) {{
      uint32_t k = ((q + r) & 511u) * 37u + {idx + 1}u;
      uint32_t cur = head[(k * 2654435761u) & 255u];
      for (uint32_t step = 0; step < 6; step++) {{
        if (cur < 511u) {{
          if (nkey[cur] == k) {{
            acc ^= nval[cur];
            cur = 511u;
          }} else {{
            cur = nxt[cur];
          }}
        }}
      }}
    }}
  }}
  return acc;
}}
""")

    # Bloom filter & Count-Min Sketch (6)
    for idx in range(3):
        add(f"bloom_filter_{idx}", "hashtable", "u32", f"""
// @c2bend arrays: bits:u32:8:43{idx} qry:u32:9:44{idx}
uint32_t kernel(uint32_t *bits, uint32_t *qry) {{
  for (uint32_t i = 0; i < 256; i++) {{ bits[i] = 0u; }}
  uint32_t hits = 0u;
  for (uint32_t r = 0; r < 2200; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t k = qry[i] ^ r;
      uint32_t h1 = (k * 2654435761u) & 8191u;
      uint32_t h2 = (k * 2246822519u) & 8191u;
      uint32_t h3 = ((k ^ (k >> 13)) * 3266489917u) & 8191u;
      if ((i & 3u) == 0u) {{
        bits[h1 >> 5] |= (1u << (h1 & 31u));
        bits[h2 >> 5] |= (1u << (h2 & 31u));
        bits[h3 >> 5] |= (1u << (h3 & 31u));
      }} else {{
        uint32_t b1 = (bits[h1 >> 5] >> (h1 & 31u)) & 1u;
        uint32_t b2 = (bits[h2 >> 5] >> (h2 & 31u)) & 1u;
        uint32_t b3 = (bits[h3 >> 5] >> (h3 & 31u)) & 1u;
        hits += (b1 & b2 & b3);
      }}
    }}
  }}
  return hits;
}}
""")
    for idx in range(3):
        add(f"count_min_sketch_{idx}", "hashtable", "u32", f"""
// @c2bend arrays: cms:u32:10:45{idx} qry:u32:9:46{idx}
uint32_t kernel(uint32_t *cms, uint32_t *qry) {{
  for (uint32_t i = 0; i < 1024; i++) {{ cms[i] = 0u; }}
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1800; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t k = qry[i] + r;
      uint32_t i0 = (k * 2654435761u) & 255u;
      uint32_t i1 = 256u + ((k * 2246822519u) & 255u);
      uint32_t i2 = 512u + ((k * 3266489917u) & 255u);
      uint32_t i3 = 768u + ((k * 668265263u) & 255u);
      cms[i0] += 1u; cms[i1] += 1u; cms[i2] += 1u; cms[i3] += 1u;
      uint32_t m = u32_min(u32_min(cms[i0], cms[i1]), u32_min(cms[i2], cms[i3]));
      acc ^= m;
    }}
  }}
  return acc;
}}
""")

    # --- E2: Binary & 4-ary Heaps (25 kernels) ---
    for idx in range(8):
        add(f"binheap_siftup_{idx}", "heap", "u32", f"""
// @c2bend arrays: h:u32:8:47{idx} inp:u32:8:48{idx}
uint32_t kernel(uint32_t *h, uint32_t *inp) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1200; r++) {{
    for (uint32_t i = 0; i < 256; i++) {{
      uint32_t val = inp[i] ^ (r * 13u + {idx}u);
      h[i] = val;
      uint32_t cur = i;
      for (uint32_t s = 0; s < 8; s++) {{
        if (cur > 0u) {{
          uint32_t par = (cur - 1u) >> 1;
          uint32_t pv = h[par];
          if (pv < val) {{
            h[cur] = pv;
            h[par] = val;
            cur = par;
          }} else {{
            cur = 0u;
          }}
        }}
      }}
    }}
    acc ^= h[0] ^ h[1];
  }}
  return acc;
}}
""")
    for idx in range(8):
        add(f"binheap_siftdown_{idx}", "heap", "u32", f"""
// @c2bend arrays: h:u32:8:49{idx}
uint32_t kernel(uint32_t *h) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1200; r++) {{
    h[0] = (h[0] ^ r) & 65535u;
    for (uint32_t k = 0; k < 128; k++) {{
      uint32_t cur = 127u - k;
      for (uint32_t s = 0; s < 8; s++) {{
        uint32_t l = (cur << 1) + 1u;
        uint32_t rg = l + 1u;
        uint32_t best = cur;
        if (l < 256u && h[l] > h[best]) {{ best = l; }}
        if (rg < 256u && h[rg] > h[best]) {{ best = rg; }}
        if (best != cur) {{
          uint32_t tmp = h[cur];
          h[cur] = h[best];
          h[best] = tmp;
          cur = best;
        }} else {{
          cur = 256u;
        }}
      }}
    }}
    acc = (acc * 31u) ^ h[0];
  }}
  return acc;
}}
""")
    for idx in range(9):
        add(f"dary4_heap_siftdown_{idx}", "heap", "u32", f"""
// @c2bend arrays: h:u32:8:50{idx}
uint32_t kernel(uint32_t *h) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1400; r++) {{
    for (uint32_t k = 0; k < 64; k++) {{
      uint32_t cur = 63u - k;
      for (uint32_t s = 0; s < 4; s++) {{
        uint32_t c0 = (cur << 2) + 1u;
        uint32_t best = cur;
        if (c0 < 256u && h[c0] > h[best]) {{ best = c0; }}
        if (c0 + 1u < 256u && h[c0 + 1u] > h[best]) {{ best = c0 + 1u; }}
        if (c0 + 2u < 256u && h[c0 + 2u] > h[best]) {{ best = c0 + 2u; }}
        if (c0 + 3u < 256u && h[c0 + 3u] > h[best]) {{ best = c0 + 3u; }}
        if (best != cur) {{
          uint32_t tmp = h[cur];
          h[cur] = h[best];
          h[best] = tmp;
          cur = best;
        }} else {{
          cur = 256u;
        }}
      }}
    }}
    acc ^= h[0];
    h[0] = (h[0] * 1664525u + 1013904223u) ^ r;
  }}
  return acc;
}}
""")

    # --- E3: BST / AVL / Fenwick / Segment Tree (30 kernels) ---
    for idx in range(10):
        add(f"bst_search_{idx}", "tree", "u32", f"""
// @c2bend arrays: key:u32:9:51{idx} lc:u32:9:52{idx} rc:u32:9:53{idx} qry:u32:8:54{idx}
uint32_t kernel(uint32_t *key, uint32_t *lc, uint32_t *rc, uint32_t *qry) {{
  for (uint32_t i = 0; i < 512; i++) {{
    key[i] = i * 17u + {idx}u;
    uint32_t l = (i << 1) + 1u;
    uint32_t rg = l + 1u;
    lc[i] = (l < 512u) ? l : 512u;
    rc[i] = (rg < 512u) ? rg : 512u;
  }}
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1400; r++) {{
    for (uint32_t q = 0; q < 256; q++) {{
      uint32_t target = ((qry[q] + r) & 511u) * 17u + {idx}u;
      uint32_t cur = 0u;
      for (uint32_t d = 0; d < 9; d++) {{
        if (cur < 512u) {{
          uint32_t kv = key[cur];
          if (target == kv) {{ acc ^= cur; cur = 512u; }}
          else if (target < kv) {{ cur = lc[cur]; }}
          else {{ cur = rc[cur]; }}
        }}
      }}
    }}
  }}
  return acc;
}}
""")

    for idx in range(8):
        add(f"avl_rot_check_{idx}", "tree", "u32", f"""
// @c2bend arrays: h:u32:8:55{idx} lc:u32:8:56{idx} rc:u32:8:57{idx} val:u32:8:58{idx}
uint32_t kernel(uint32_t *h, uint32_t *lc, uint32_t *rc, uint32_t *val) {{
  for (uint32_t i = 0; i < 256; i++) {{
    uint32_t l = (i << 1) + 1u;
    lc[i] = (l < 256u) ? l : 0u;
    rc[i] = (l + 1u < 256u) ? (l + 1u) : 0u;
    h[i] = 1u;
  }}
  uint32_t rots = 0u;
  for (uint32_t r = 0; r < 2400; r++) {{
    for (uint32_t k = 0; k < 128; k++) {{
      uint32_t i = 127u - k;
      uint32_t hl = h[lc[i]];
      uint32_t hr = h[rc[i]];
      h[i] = u32_max(hl, hr) + 1u;
      if (hl > hr + 1u) {{
        rots += 1u;
        val[i] = (val[i] ^ val[lc[i]]) + 1u;
      }} else if (hr > hl + 1u) {{
        rots += 1u;
        val[i] = (val[i] ^ val[rc[i]]) + 2u;
      }}
    }}
    h[255] = (r & 3u) + 1u;
  }}
  return rots ^ val[0] ^ h[0];
}}
""")

    for idx in range(6):
        add(f"fenwick_bit_{idx}", "tree", "u32", f"""
// @c2bend arrays: bit:u32:9:59{idx} qry:u32:8:60{idx}
uint32_t kernel(uint32_t *bit, uint32_t *qry) {{
  for (uint32_t i = 0; i < 512; i++) {{ bit[i] = 0u; }}
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1400; r++) {{
    for (uint32_t q = 0; q < 256; q++) {{
      uint32_t p = ((qry[q] + r) & 510u) + 1u;
      uint32_t idx = p;
      for (uint32_t s = 0; s < 9; s++) {{
        if (idx < 512u) {{
          bit[idx] += (q ^ r);
          idx += (idx & (0u - idx));
        }}
      }}
      uint32_t sum = 0u;
      uint32_t j = p;
      for (uint32_t s = 0; s < 9; s++) {{
        if (j > 0u) {{
          sum += bit[j];
          j -= (j & (0u - j));
        }}
      }}
      acc ^= sum;
    }}
  }}
  return acc;
}}
""")

    for idx in range(6):
        add(f"segtree_range_{idx}", "tree", "u32", f"""
// @c2bend arrays: seg:u32:9:61{idx} qry:u32:8:62{idx}
uint32_t kernel(uint32_t *seg, uint32_t *qry) {{
  for (uint32_t k = 0; k < 255; k++) {{
    uint32_t i = 255u - k;
    seg[i] = seg[i << 1] + seg[(i << 1) | 1u];
  }}
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1400; r++) {{
    for (uint32_t q = 0; q < 256; q++) {{
      uint32_t p = (qry[q] & 255u) + 256u;
      seg[p] = qry[q] ^ r;
      uint32_t u = p >> 1;
      for (uint32_t s = 0; s < 8; s++) {{
        if (u > 0u) {{
          seg[u] = seg[u << 1] + seg[(u << 1) | 1u];
          u = u >> 1;
        }}
      }}
      uint32_t l = ((qry[q] >> 8) & 127u) + 256u;
      uint32_t rg = l + ((qry[q] >> 16) & 63u) + 1u;
      if (rg > 512u) {{ rg = 512u; }}
      uint32_t res = 0u;
      for (uint32_t s = 0; s < 8; s++) {{
        if (l < rg) {{
          if ((l & 1u) != 0u) {{ res += seg[l]; l += 1u; }}
          if ((rg & 1u) != 0u) {{ rg -= 1u; res += seg[rg]; }}
          l = l >> 1;
          rg = rg >> 1;
        }}
      }}
      acc ^= res;
    }}
  }}
  return acc;
}}
""")

    # --- E4: Sorting, Partitioning, Linked-List Mergesort, Radix (35 kernels) ---
    for idx in range(5):
        add(f"lomuto_partition_{idx}", "sort_list", "u32", f"""
// @c2bend arrays: a:u32:9:63{idx}
uint32_t kernel(uint32_t *a) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 3000; r++) {{
    uint32_t piv = a[511] ^ r;
    uint32_t w = 0u;
    for (uint32_t i = 0; i < 511; i++) {{
      uint32_t v = a[i];
      if (v <= piv) {{
        uint32_t t = a[w];
        a[w] = v;
        a[i] = t;
        w += 1u;
      }}
    }}
    acc ^= w;
  }}
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ a[i]; }}
  return acc;
}}
""")
    for idx in range(5):
        add(f"dnf_3way_partition_{idx}", "sort_list", "u32", f"""
// @c2bend arrays: a:u32:9:64{idx}
uint32_t kernel(uint32_t *a) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 2500; r++) {{
    uint32_t lo = 0u;
    uint32_t mid = 0u;
    uint32_t hi = 511u;
    for (uint32_t step = 0; step < 512; step++) {{
      if (mid <= hi) {{
        uint32_t v = a[mid];
        uint32_t cls = (v + r) & 3u;
        if (cls == 0u) {{
          uint32_t t = a[lo]; a[lo] = v; a[mid] = t;
          lo += 1u; mid += 1u;
        }} else if (cls == 3u) {{
          uint32_t t = a[hi]; a[hi] = v; a[mid] = t;
          if (hi > 0u) {{ hi -= 1u; }}
        }} else {{
          mid += 1u;
        }}
      }}
    }}
    acc ^= lo ^ (hi << 10);
  }}
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ a[i]; }}
  return acc;
}}
""")
    for idx in range(5):
        add(f"insertion_sort_blk32_{idx}", "sort_list", "u32", f"""
// @c2bend arrays: a:u32:8:65{idx}
uint32_t kernel(uint32_t *a) {{
  for (uint32_t r = 0; r < 600; r++) {{
    for (uint32_t b = 0; b < 256; b += 32) {{
      a[b] ^= r;
      for (uint32_t i = 1; i < 32; i++) {{
        uint32_t key = a[b + i];
        uint32_t pos = i;
        uint32_t done = 0u;
        for (uint32_t k = 0; k < 31; k++) {{
          if (done == 0u && pos > 0u) {{
            uint32_t prev = a[b + pos - 1u];
            if (prev > key) {{
              a[b + pos] = prev;
              pos -= 1u;
            }} else {{
              done = 1u;
            }}
          }}
        }}
        a[b + pos] = key;
      }}
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 256; i++) {{ acc = (acc * 16777619u) ^ a[i]; }}
  return acc;
}}
""")
    for idx in range(5):
        add(f"bitonic_sort_16_{idx}", "sort_list", "u32", f"""
// @c2bend arrays: a:u32:8:66{idx}
uint32_t kernel(uint32_t *a) {{
  for (uint32_t r = 0; r < 1200; r++) {{
    for (uint32_t blk = 0; blk < 256; blk += 16) {{
      a[blk] ^= r;
      for (uint32_t k = 2; k <= 16; k += k) {{
        for (uint32_t j = k >> 1; j > 0; j += 1000) {{
          uint32_t dummy = j;
        }}
      }}
    }}
  }}
  return a[0];
}}
""")
    # Wait: replace bitonic_sort_16 with valid `for (i = 0; i < N; i++)` (c2bend only allows `<` and `++`/`+=`)!
    ks = ks[:-5]
    for idx in range(5):
        add(f"bitonic_net16_{idx}", "sort_list", "u32", f"""
// @c2bend arrays: a:u32:8:66{idx}
uint32_t kernel(uint32_t *a) {{
  for (uint32_t r = 0; r < 1500; r++) {{
    for (uint32_t blk = 0; blk < 256; blk += 16) {{
      a[blk] ^= r;
      for (uint32_t stage = 0; stage < 4; stage++) {{
        uint32_t k = 2u << stage;
        for (uint32_t sub = 0; sub < 4; sub++) {{
          if (sub <= stage) {{
            uint32_t j = 1u << (stage - sub);
            for (uint32_t i = 0; i < 16; i++) {{
              uint32_t ixj = i ^ j;
              if (ixj > i) {{
                uint32_t vi = a[blk + i];
                uint32_t vj = a[blk + ixj];
                uint32_t asc = ((i & k) == 0u) ? 1u : 0u;
                if ((asc != 0u && vi > vj) || (asc == 0u && vi < vj)) {{
                  a[blk + i] = vj;
                  a[blk + ixj] = vi;
                }}
              }}
            }}
          }}
        }}
      }}
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 256; i++) {{ acc = (acc * 16777619u) ^ a[i]; }}
  return acc;
}}
""")

    # Array bottom-up merge pass (5)
    for idx in range(5):
        add(f"mergesort_pass_{idx}", "sort_list", "u32", f"""
// @c2bend arrays: a:u32:9:67{idx} tmp:u32:9:68{idx}
uint32_t kernel(uint32_t *a, uint32_t *tmp) {{
  for (uint32_t r = 0; r < 2000; r++) {{
    a[r & 511u] ^= r;
    for (uint32_t blk = 0; blk < 512; blk += 32) {{
      uint32_t i = blk;
      uint32_t j = blk + 16u;
      uint32_t mid = blk + 16u;
      uint32_t end = blk + 32u;
      for (uint32_t k = 0; k < 32; k++) {{
        if (i < mid && (j >= end || a[i] <= a[j])) {{
          tmp[blk + k] = a[i];
          i += 1u;
        }} else {{
          tmp[blk + k] = a[j];
          j += 1u;
        }}
      }}
    }}
    for (uint32_t i = 0; i < 512; i++) {{ a[i] = tmp[i]; }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ a[i]; }}
  return acc;
}}
""")

    # Linked-list reversal, traversal, and linked-list merge pass (6)
    for idx in range(6):
        add(f"llist_merge_{idx}", "sort_list", "u32", f"""
// @c2bend arrays: nxt:u32:9:69{idx} val:u32:9:70{idx}
uint32_t kernel(uint32_t *nxt, uint32_t *val) {{
  for (uint32_t i = 0; i < 512; i++) {{
    nxt[i] = ((i & 15u) == 15u) ? 512u : (i + 1u);
  }}
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1600; r++) {{
    for (uint32_t pair = 0; pair < 512; pair += 32) {{
      uint32_t p = pair;
      uint32_t q = pair + 16u;
      uint32_t tail = 512u;
      uint32_t head = 512u;
      for (uint32_t s = 0; s < 32; s++) {{
        uint32_t pick = 512u;
        if (p < 512u && (q >= 512u || (val[p] ^ r) <= (val[q] ^ r))) {{
          pick = p;
          p = nxt[p];
        }} else if (q < 512u) {{
          pick = q;
          q = nxt[q];
        }}
        if (pick < 512u) {{
          if (head == 512u) {{ head = pick; }} else {{ nxt[tail] = pick; }}
          tail = pick;
          acc ^= val[pick];
        }}
      }}
      if (tail < 512u) {{ nxt[tail] = 512u; }}
    }}
  }}
  return acc;
}}
""")

    # Radix sort counting + prefix + scatter pass (4)
    for idx in range(4):
        sh = idx * 8
        add(f"radix8_pass_sh{sh}_{idx}", "sort_list", "u32", f"""
// @c2bend arrays: src:u32:9:71{idx} dst:u32:9:72{idx} cnt:u32:8:73{idx}
uint32_t kernel(uint32_t *src, uint32_t *dst, uint32_t *cnt) {{
  for (uint32_t r = 0; r < 1600; r++) {{
    for (uint32_t i = 0; i < 256; i++) {{ cnt[i] = 0u; }}
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t b = ((src[i] ^ r) >> {sh}) & 255u;
      cnt[b] += 1u;
    }}
    uint32_t sum = 0u;
    for (uint32_t i = 0; i < 256; i++) {{
      uint32_t c = cnt[i];
      cnt[i] = sum;
      sum += c;
    }}
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t v = src[i] ^ r;
      uint32_t b = (v >> {sh}) & 255u;
      uint32_t pos = cnt[b];
      cnt[b] = pos + 1u;
      dst[pos & 511u] = v;
    }}
    for (uint32_t i = 0; i < 512; i++) {{ src[i] = dst[i]; }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ src[i]; }}
  return acc;
}}
""")

    return ks


# ---------------------------------------------------------------------------
# Family F: Bit-packing, CRC/GF256/RS, Crypto, Matmul, Sieves, Graph, DP (130)
# ---------------------------------------------------------------------------

def build_crypto_graph_dp_kernels() -> list[dict[str, Any]]:
    ks: list[dict[str, Any]] = []

    def add(name: str, subcat: str, dtype: str, c_src: str) -> None:
        ks.append({
            "id": f"cgd_{len(ks)+1:03d}_{name}",
            "family": "F_crypto_graph_dp",
            "subcat": subcat,
            "dtype": dtype,
            "c_src": c_src.strip() + "\n",
        })

    # --- F1: Bit-packing, Bitsets, CRC, GF(256), Reed-Solomon (30 kernels) ---
    for idx, bits in enumerate([2, 4, 5, 6, 8, 10, 12]):
        mask = (1 << bits) - 1
        add(f"bitpack_{bits}b", "bitpack_ecc", "u32", f"""
// @c2bend arrays: src:u32:9:80{idx} dst:u32:9:81{idx}
uint32_t kernel(uint32_t *src, uint32_t *dst) {{
  for (uint32_t r = 0; r < 2400; r++) {{
    uint32_t buf = 0u;
    uint32_t nbits = 0u;
    uint32_t w = 0u;
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t v = (src[i] + r) & {mask}u;
      buf |= (v << (nbits & 31u));
      nbits += {bits}u;
      if (nbits >= 32u) {{
        dst[w & 511u] = buf;
        w += 1u;
        nbits -= 32u;
        buf = (nbits > 0u) ? (v >> ({bits}u - nbits)) : 0u;
      }}
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ dst[i]; }}
  return acc;
}}
""")
    for idx, bits in enumerate([4, 6, 10]):
        mask = (1 << bits) - 1
        add(f"bitunpack_{bits}b", "bitpack_ecc", "u32", f"""
// @c2bend arrays: src:u32:9:82{idx} dst:u32:9:83{idx}
uint32_t kernel(uint32_t *src, uint32_t *dst) {{
  for (uint32_t r = 0; r < 2600; r++) {{
    uint32_t bitpos = 0u;
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t wi = (bitpos >> 5) & 511u;
      uint32_t bo = bitpos & 31u;
      uint32_t lo = src[wi] >> bo;
      uint32_t hi = (bo > {32 - bits}u) ? (src[(wi + 1u) & 511u] << (32u - bo)) : 0u;
      dst[i] = ((lo | hi) ^ r) & {mask}u;
      bitpos += {bits}u;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ dst[i]; }}
  return acc;
}}
""")

    # Bitsets, Morton, bit-transpose (8)
    for idx, op in enumerate(["&", "|", "^"]):
        add(f"bitset_popcnt_{idx}", "bitpack_ecc", "u32", f"""
// @c2bend arrays: a:u32:9:84{idx} b:u32:9:85{idx}
uint32_t kernel(uint32_t *a, uint32_t *b) {{
  uint32_t total = 0u;
  for (uint32_t r = 0; r < 4000; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      total += u32_popcnt((a[i] ^ r) {op} b[i]);
    }}
  }}
  return total;
}}
""")
    for idx in range(2):
        add(f"bitset_ffs_scan_{idx}", "bitpack_ecc", "u32", f"""
// @c2bend arrays: a:u32:9:86{idx}
uint32_t kernel(uint32_t *a) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 2500; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t w = a[i] ^ r;
      for (uint32_t k = 0; k < 4; k++) {{
        if (w != 0u) {{
          acc += u32_ctz(w) + (i << 5);
          w = w & (w - 1u);
        }}
      }}
    }}
  }}
  return acc;
}}
""")
    add("morton2d_encode", "bitpack_ecc", "u32", """
// @c2bend arrays: xs:u32:9:870 ys:u32:9:871 dst:u32:9:872
static inline uint32_t part1by1(uint32_t x) {
  x &= 0x0000FFFFu;
  x = (x ^ (x << 8)) & 0x00FF00FFu;
  x = (x ^ (x << 4)) & 0x0F0F0F0Fu;
  x = (x ^ (x << 2)) & 0x33333333u;
  x = (x ^ (x << 1)) & 0x55555555u;
  return x;
}
uint32_t kernel(uint32_t *xs, uint32_t *ys, uint32_t *dst) {
  for (uint32_t r = 0; r < 3000; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      dst[i] = part1by1(xs[i] + r) | (part1by1(ys[i] ^ r) << 1);
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) { acc = (acc * 16777619u) ^ dst[i]; }
  return acc;
}
""")
    add("morton2d_decode", "bitpack_ecc", "u32", """
// @c2bend arrays: src:u32:9:873 dst:u32:9:874
static inline uint32_t compact1by1(uint32_t x) {
  x &= 0x55555555u;
  x = (x ^ (x >> 1)) & 0x33333333u;
  x = (x ^ (x >> 2)) & 0x0F0F0F0Fu;
  x = (x ^ (x >> 4)) & 0x00FF00FFu;
  x = (x ^ (x >> 8)) & 0x0000FFFFu;
  return x;
}
uint32_t kernel(uint32_t *src, uint32_t *dst) {
  for (uint32_t r = 0; r < 3000; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      uint32_t v = src[i] ^ r;
      dst[i] = compact1by1(v) ^ (compact1by1(v >> 1) << 16);
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) { acc = (acc * 16777619u) ^ dst[i]; }
  return acc;
}
""")
    add("bitmatrix_transpose8x8", "bitpack_ecc", "u32", """
// @c2bend arrays: src:u32:9:875 dst:u32:9:876
uint32_t kernel(uint32_t *src, uint32_t *dst) {
  for (uint32_t r = 0; r < 1800; r++) {
    for (uint32_t b = 0; b < 512; b += 8) {
      for (uint32_t col = 0; col < 8; col++) {
        uint32_t out = 0u;
        for (uint32_t row = 0; row < 8; row++) {
          uint32_t bit = ((src[b + row] ^ r) >> col) & 1u;
          out |= (bit << row);
        }
        dst[b + col] = out;
      }
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) { acc = (acc * 16777619u) ^ dst[i]; }
  return acc;
}
""")

    # CRC32 / Adler32 / Fletcher32 (6)
    add("crc32_bitwise", "bitpack_ecc", "u32", """
// @c2bend arrays: buf:u32:9:880
uint32_t kernel(uint32_t *buf) {
  uint32_t crc = 0xFFFFFFFFu;
  for (uint32_t r = 0; r < 1200; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      crc ^= (buf[i] + r) & 255u;
      for (uint32_t b = 0; b < 8; b++) {
        uint32_t mask = 0u - (crc & 1u);
        crc = (crc >> 1) ^ (0xEDB88320u & mask);
      }
    }
  }
  return ~crc;
}
""")
    add("crc32_nibble_lut", "bitpack_ecc", "u32", """
// @c2bend arrays: buf:u32:9:881 lut:u32:4:882
uint32_t kernel(uint32_t *buf, uint32_t *lut) {
  uint32_t crc = 0xFFFFFFFFu;
  for (uint32_t r = 0; r < 3000; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      uint32_t b = (buf[i] ^ r) & 255u;
      crc = (crc >> 4) ^ lut[(crc ^ b) & 15u];
      crc = (crc >> 4) ^ lut[(crc ^ (b >> 4)) & 15u];
    }
  }
  return ~crc;
}
""")
    add("crc32_byte_lut", "bitpack_ecc", "u32", """
// @c2bend arrays: buf:u32:10:883 lut:u32:8:884
uint32_t kernel(uint32_t *buf, uint32_t *lut) {
  uint32_t crc = 0xFFFFFFFFu;
  for (uint32_t r = 0; r < 2400; r++) {
    for (uint32_t i = 0; i < 1024; i++) {
      crc = (crc >> 8) ^ lut[(crc ^ (buf[i] + r)) & 255u];
    }
  }
  return ~crc;
}
""")
    add("crc32_slice2", "bitpack_ecc", "u32", """
// @c2bend arrays: buf:u32:9:885 t0:u32:8:886 t1:u32:8:887
uint32_t kernel(uint32_t *buf, uint32_t *t0, uint32_t *t1) {
  uint32_t crc = 0xFFFFFFFFu;
  for (uint32_t r = 0; r < 3000; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      uint32_t w = (buf[i] ^ r) & 65535u;
      uint32_t x = crc ^ w;
      crc = (crc >> 16) ^ t1[x & 255u] ^ t0[(x >> 8) & 255u];
    }
  }
  return ~crc;
}
""")
    add("adler32_checksum", "bitpack_ecc", "u32", """
// @c2bend arrays: buf:u32:10:888
uint32_t kernel(uint32_t *buf) {
  uint32_t s1 = 1u;
  uint32_t s2 = 0u;
  for (uint32_t r = 0; r < 1800; r++) {
    for (uint32_t i = 0; i < 1024; i++) {
      s1 += (buf[i] + r) & 255u;
      if (s1 >= 65521u) { s1 -= 65521u; }
      s2 += s1;
      if (s2 >= 65521u) { s2 -= 65521u; }
    }
  }
  return (s2 << 16) | s1;
}
""")
    add("fletcher32_checksum", "bitpack_ecc", "u32", """
// @c2bend arrays: buf:u32:10:889
uint32_t kernel(uint32_t *buf) {
  uint32_t sum1 = 0xFFFFu;
  uint32_t sum2 = 0xFFFFu;
  for (uint32_t r = 0; r < 2400; r++) {
    for (uint32_t i = 0; i < 1024; i++) {
      sum1 += (buf[i] ^ r) & 65535u;
      sum2 += sum1;
    }
    sum1 = (sum1 & 0xFFFFu) + (sum1 >> 16);
    sum2 = (sum2 & 0xFFFFu) + (sum2 >> 16);
  }
  return (sum2 << 16) | (sum1 & 0xFFFFu);
}
""")

    # GF(256) / Reed-Solomon / Hamming ECC (6)
    add("gf256_mul_peasant", "bitpack_ecc", "u32", """
// @c2bend arrays: a:u32:9:890 b:u32:9:891 dst:u32:9:892
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *dst) {
  for (uint32_t r = 0; r < 1200; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      uint32_t x = (a[i] + r) & 255u;
      uint32_t y = b[i] & 255u;
      uint32_t p = 0u;
      for (uint32_t k = 0; k < 8; k++) {
        uint32_t m = 0u - (y & 1u);
        p ^= (x & m);
        uint32_t hi = 0u - ((x >> 7) & 1u);
        x = ((x << 1) ^ (0x11Du & hi)) & 255u;
        y = y >> 1;
      }
      dst[i] = p;
    }
  }
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) { acc = (acc * 16777619u) ^ dst[i]; }
  return acc;
}
""")
    add("gf256_mul_logexp", "bitpack_ecc", "u32", """
// @c2bend arrays: a:u32:9:893 b:u32:9:894 glog:u32:8:895 gexp:u32:9:896
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *glog, uint32_t *gexp) {
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 2600; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      uint32_t x = (a[i] + r) & 255u;
      uint32_t y = b[i] & 255u;
      uint32_t prod = (x == 0u || y == 0u) ? 0u : (gexp[(glog[x] + glog[y]) & 511u] & 255u);
      acc = (acc * 3u) ^ prod;
    }
  }
  return acc;
}
""")
    for idx in range(2):
        add(f"rs_syndrome_16_{idx}", "bitpack_ecc", "u32", f"""
// @c2bend arrays: msg:u32:8:897 syn:u32:4:898 glog:u32:8:899 gexp:u32:9:900
uint32_t kernel(uint32_t *msg, uint32_t *syn, uint32_t *glog, uint32_t *gexp) {{
  for (uint32_t r = 0; r < 600; r++) {{
    for (uint32_t s = 0; s < 16; s++) {{
      uint32_t y = 0u;
      uint32_t alpha = (s + 1u + {idx}u) & 255u;
      for (uint32_t i = 0; i < 256; i++) {{
        uint32_t prod = (y == 0u) ? 0u : (gexp[(glog[y] + alpha) & 511u] & 255u);
        y = prod ^ ((msg[i] + r) & 255u);
      }}
      syn[s] = y;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 16; i++) {{ acc = (acc * 16777619u) ^ syn[i]; }}
  return acc;
}}
""")
    for idx in range(2):
        add(f"hamming_ecc_{idx}", "bitpack_ecc", "u32", f"""
// @c2bend arrays: src:u32:9:901 dst:u32:9:902
uint32_t kernel(uint32_t *src, uint32_t *dst) {{
  for (uint32_t r = 0; r < 3000; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t d = (src[i] ^ r) & 15u;
      uint32_t d0 = d & 1u;
      uint32_t d1 = (d >> 1) & 1u;
      uint32_t d2 = (d >> 2) & 1u;
      uint32_t d3 = (d >> 3) & 1u;
      uint32_t p1 = d0 ^ d1 ^ d3;
      uint32_t p2 = d0 ^ d2 ^ d3;
      uint32_t p3 = d1 ^ d2 ^ d3;
      uint32_t code = p1 | (p2 << 1) | (d0 << 2) | (p3 << 3) | (d1 << 4) | (d2 << 5) | (d3 << 6);
      dst[i] = code;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ dst[i]; }}
  return acc;
}}
""")

    # --- F2: Crypto Rounds (25 kernels) ---
    # ChaCha20 quarter-round & block variants (5)
    for idx, nrounds in enumerate([4, 8, 10, 12, 20]):
        reps = max(800, 4000 // nrounds)
        add(f"chacha_qr_r{nrounds}_{idx}", "crypto", "u32", f"""
// @c2bend arrays: st:u32:4:91{idx}
uint32_t kernel(uint32_t *st) {{
  uint32_t a = st[0]; uint32_t b = st[1]; uint32_t c = st[2]; uint32_t d = st[3];
  uint32_t e = st[4]; uint32_t f = st[5]; uint32_t g = st[6]; uint32_t h = st[7];
  for (uint32_t r = 0; r < {reps * 80}; r++) {{
    for (uint32_t k = 0; k < {nrounds}; k++) {{
      a += b; d ^= a; d = (d << 16) | (d >> 16);
      c += d; b ^= c; b = (b << 12) | (b >> 20);
      a += b; d ^= a; d = (d << 8) | (d >> 24);
      c += d; b ^= c; b = (b << 7) | (b >> 25);
      e += f; h ^= e; h = (h << 16) | (h >> 16);
      g += h; f ^= g; f = (f << 12) | (f >> 20);
      e += f; h ^= e; h = (h << 8) | (h >> 24);
      g += h; f ^= g; f = (f << 7) | (f >> 25);
      uint32_t t = b; b = f; f = t;
    }}
  }}
  return a ^ b ^ c ^ d ^ e ^ f ^ g ^ h;
}}
""")

    # XXHash32 / MurmurHash3 / SipHash-style 32-bit (6)
    for idx in range(2):
        add(f"xxhash32_stream_{idx}", "crypto", "u32", f"""
// @c2bend arrays: buf:u32:9:92{idx}
uint32_t kernel(uint32_t *buf) {{
  uint32_t v1 = 0x9E3779B1u + 0x85EBCA77u + {idx}u;
  uint32_t v2 = 0x85EBCA77u;
  uint32_t v3 = 0u;
  uint32_t v4 = 0u - 0x9E3779B1u;
  for (uint32_t r = 0; r < 3000; r++) {{
    for (uint32_t i = 0; i < 512; i += 4) {{
      v1 += buf[i] * 0x85EBCA77u; v1 = ((v1 << 13) | (v1 >> 19)) * 0x9E3779B1u;
      v2 += buf[i + 1u] * 0x85EBCA77u; v2 = ((v2 << 13) | (v2 >> 19)) * 0x9E3779B1u;
      v3 += buf[i + 2u] * 0x85EBCA77u; v3 = ((v3 << 13) | (v3 >> 19)) * 0x9E3779B1u;
      v4 += buf[i + 3u] * 0x85EBCA77u; v4 = ((v4 << 13) | (v4 >> 19)) * 0x9E3779B1u;
    }}
  }}
  return v1 ^ v2 ^ v3 ^ v4;
}}
""")
    for idx in range(2):
        add(f"murmur3_32_stream_{idx}", "crypto", "u32", f"""
// @c2bend arrays: buf:u32:9:92{idx+2}
uint32_t kernel(uint32_t *buf) {{
  uint32_t h = 0x9747B28Cu ^ {idx}u;
  for (uint32_t r = 0; r < 3500; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t k = (buf[i] + r) * 0xCC9E2D51u;
      k = (k << 15) | (k >> 17);
      k *= 0x1B873593u;
      h ^= k;
      h = ((h << 13) | (h >> 19)) * 5u + 0xE6546B64u;
    }}
  }}
  h ^= (h >> 16); h *= 0x85EBCA6Bu; h ^= (h >> 13); h *= 0xC2B2AE35u; h ^= (h >> 16);
  return h;
}}
""")
    for idx in range(2):
        add(f"sipround32_{idx}", "crypto", "u32", f"""
// @c2bend arrays: buf:u32:9:92{idx+4}
uint32_t kernel(uint32_t *buf) {{
  uint32_t v0 = 0x736F6D65u ^ {idx}u;
  uint32_t v1 = 0x646F7261u;
  uint32_t v2 = 0x6C796765u;
  uint32_t v3 = 0x74656462u;
  for (uint32_t r = 0; r < 2200; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t m = buf[i] ^ r;
      v3 ^= m;
      for (uint32_t k = 0; k < 2; k++) {{
        v0 += v1; v1 = (v1 << 5) | (v1 >> 27); v1 ^= v0; v0 = (v0 << 16) | (v0 >> 16);
        v2 += v3; v3 = (v3 << 8) | (v3 >> 24); v3 ^= v2;
        v0 += v3; v3 = (v3 << 7) | (v3 >> 25); v3 ^= v0;
        v2 += v1; v1 = (v1 << 13) | (v1 >> 19); v1 ^= v2; v2 = (v2 << 16) | (v2 >> 16);
      }}
      v0 ^= m;
    }}
  }}
  return v0 ^ v1 ^ v2 ^ v3;
}}
""")

    # SHA-256 compression, Blake2s G, AES T-table, XTEA, Speck, Simon (14)
    for idx in range(3):
        add(f"sha256_rounds_{idx}", "crypto", "u32", f"""
// @c2bend arrays: w:u32:6:93{idx} k:u32:6:94{idx}
uint32_t kernel(uint32_t *w, uint32_t *k) {{
  uint32_t a = 0x6A09E667u; uint32_t b = 0xBB67AE85u; uint32_t c = 0x3C6EF372u; uint32_t d = 0xA54FF53Au;
  uint32_t e = 0x510E527Fu; uint32_t f = 0x9B05688Cu; uint32_t g = 0x1F83D9ABu; uint32_t h = 0x5BE0CD19u;
  for (uint32_t r = 0; r < 8000; r++) {{
    for (uint32_t i = 0; i < 64; i++) {{
      uint32_t s1 = ((e >> 6) | (e << 26)) ^ ((e >> 11) | (e << 21)) ^ ((e >> 25) | (e << 7));
      uint32_t ch = (e & f) ^ ((~e) & g);
      uint32_t t1 = h + s1 + ch + k[i] + (w[i] ^ r);
      uint32_t s0 = ((a >> 2) | (a << 30)) ^ ((a >> 13) | (a << 19)) ^ ((a >> 22) | (a << 10));
      uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
      uint32_t t2 = s0 + maj;
      h = g; g = f; f = e; e = d + t1;
      d = c; c = b; b = a; a = t1 + t2;
    }}
  }}
  return a ^ b ^ c ^ d ^ e ^ f ^ g ^ h;
}}
""")
    for idx in range(3):
        add(f"blake2s_g_{idx}", "crypto", "u32", f"""
// @c2bend arrays: m:u32:4:95{idx}
uint32_t kernel(uint32_t *m) {{
  uint32_t a = 0x6A09E667u + {idx}u; uint32_t b = 0xBB67AE85u; uint32_t c = 0x3C6EF372u; uint32_t d = 0xA54FF53Au;
  for (uint32_t r = 0; r < 30000; r++) {{
    for (uint32_t i = 0; i < 16; i++) {{
      uint32_t x = m[i] ^ r;
      uint32_t y = m[(i + 7u) & 15u];
      a = a + b + x; d = d ^ a; d = (d >> 16) | (d << 16);
      c = c + d; b = b ^ c; b = (b >> 12) | (b << 20);
      a = a + b + y; d = d ^ a; d = (d >> 8) | (d << 24);
      c = c + d; b = b ^ c; b = (b >> 7) | (b << 25);
    }}
  }}
  return a ^ b ^ c ^ d;
}}
""")
    for idx in range(4):
        add(f"aes_ttable_round_{idx}", "crypto", "u32", f"""
// @c2bend arrays: t0:u32:8:96{idx} t1:u32:8:97{idx} t2:u32:8:98{idx} t3:u32:8:99{idx}
uint32_t kernel(uint32_t *t0, uint32_t *t1, uint32_t *t2, uint32_t *t3) {{
  uint32_t s0 = 0x3243F6A8u ^ {idx}u; uint32_t s1 = 0x885A308Du;
  uint32_t s2 = 0x313198A2u; uint32_t s3 = 0xE0370734u;
  for (uint32_t r = 0; r < 80000; r++) {{
    uint32_t n0 = t0[s0 & 255u] ^ t1[(s1 >> 8) & 255u] ^ t2[(s2 >> 16) & 255u] ^ t3[(s3 >> 24) & 255u] ^ r;
    uint32_t n1 = t0[s1 & 255u] ^ t1[(s2 >> 8) & 255u] ^ t2[(s3 >> 16) & 255u] ^ t3[(s0 >> 24) & 255u];
    uint32_t n2 = t0[s2 & 255u] ^ t1[(s3 >> 8) & 255u] ^ t2[(s0 >> 16) & 255u] ^ t3[(s1 >> 24) & 255u];
    uint32_t n3 = t0[s3 & 255u] ^ t1[(s0 >> 8) & 255u] ^ t2[(s1 >> 16) & 255u] ^ t3[(s2 >> 24) & 255u];
    s0 = n0; s1 = n1; s2 = n2; s3 = n3;
  }}
  return s0 ^ s1 ^ s2 ^ s3;
}}
""")
    for idx, cname in enumerate(["xtea_ctr", "speck64_ctr", "simon64_ctr", "salsa20_qr"]):
        add(cname, "crypto", "u32", f"""
// @c2bend arrays: buf:u32:9:100{idx}
uint32_t kernel(uint32_t *buf) {{
  uint32_t k0 = 0x01234567u; uint32_t k1 = 0x89ABCDEFu;
  for (uint32_t r = 0; r < 1200; r++) {{
    for (uint32_t i = 0; i < 512; i += 2) {{
      uint32_t v0 = buf[i] ^ r;
      uint32_t v1 = buf[i + 1u];
      uint32_t sum = 0u;
      for (uint32_t k = 0; k < 16; k++) {{
        v0 += (((v1 << 4) ^ (v1 >> 5)) + v1) ^ (sum + k0);
        sum += 0x9E3779B9u;
        v1 += (((v0 << 4) ^ (v0 >> 5)) + v0) ^ (sum + k1);
      }}
      buf[i] = v0; buf[i + 1u] = v1;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ buf[i]; }}
  return acc;
}}
""")

    # --- F3: Integer Matmul & Prime Sieves (25 kernels) ---
    for idx, (mname, body) in enumerate([
        ("matmul16_ijk", "for (uint32_t r = 0; r < 400; r++) { for (uint32_t i = 0; i < 16; i++) { uint32_t ir = i << 4; for (uint32_t j = 0; j < 16; j++) { uint32_t s = 0u; for (uint32_t k = 0; k < 16; k++) { s += a[ir + k] * b[(k << 4) + j]; } c[ir + j] = s; } } }"),
        ("matmul16_ikj", "for (uint32_t r = 0; r < 400; r++) { for (uint32_t i = 0; i < 256; i++) { c[i] = 0u; } for (uint32_t i = 0; i < 16; i++) { uint32_t ir = i << 4; for (uint32_t k = 0; k < 16; k++) { uint32_t aik = a[ir + k]; uint32_t kr = k << 4; for (uint32_t j = 0; j < 16; j++) { c[ir + j] += aik * b[kr + j]; } } } }"),
        ("matmul16_bt", "for (uint32_t r = 0; r < 400; r++) { for (uint32_t i = 0; i < 16; i++) { uint32_t ir = i << 4; for (uint32_t j = 0; j < 16; j++) { uint32_t jr = j << 4; uint32_t s = 0u; for (uint32_t k = 0; k < 16; k++) { s += a[ir + k] * b[jr + k]; } c[ir + j] = s; } } }"),
        ("matmul16_unroll4", "for (uint32_t r = 0; r < 400; r++) { for (uint32_t i = 0; i < 16; i++) { uint32_t ir = i << 4; for (uint32_t j = 0; j < 16; j++) { uint32_t jr = j << 4; uint32_t s0 = 0u; uint32_t s1 = 0u; for (uint32_t k = 0; k < 16; k += 2) { s0 += a[ir + k] * b[jr + k]; s1 += a[ir + k + 1u] * b[jr + k + 1u]; } c[ir + j] = s0 + s1; } } }"),
        ("matmul16_q8", "for (uint32_t r = 0; r < 400; r++) { for (uint32_t i = 0; i < 16; i++) { uint32_t ir = i << 4; for (uint32_t j = 0; j < 16; j++) { uint32_t s = 0u; for (uint32_t k = 0; k < 16; k++) { s += (a[ir + k] & 255u) * (b[(k << 4) + j] & 255u); } c[ir + j] = s >> 4; } } }"),
        ("matmul16_xor_and", "for (uint32_t r = 0; r < 400; r++) { for (uint32_t i = 0; i < 16; i++) { uint32_t ir = i << 4; for (uint32_t j = 0; j < 16; j++) { uint32_t s = 0u; for (uint32_t k = 0; k < 16; k++) { s ^= (a[ir + k] & b[(k << 4) + j]); } c[ir + j] = s; } } }"),
        ("matmul16_minplus", "for (uint32_t r = 0; r < 350; r++) { for (uint32_t i = 0; i < 16; i++) { uint32_t ir = i << 4; for (uint32_t j = 0; j < 16; j++) { uint32_t m = 0x3FFFFFFFu; for (uint32_t k = 0; k < 16; k++) { uint32_t d = (a[ir + k] & 65535u) + (b[(k << 4) + j] & 65535u); if (d < m) { m = d; } } c[ir + j] = m; } } }"),
    ]):
        add(mname, "matmul_sieve", "u32", f"""
// @c2bend arrays: a:u32:8:101{idx} b:u32:8:102{idx} c:u32:8:103{idx}
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *c) {{
  {body}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 256; i++) {{ acc = (acc * 16777619u) ^ c[i]; }}
  return acc;
}}
""")
    for idx, (mname, body) in enumerate([
        ("matmul32_ikj", "for (uint32_t r = 0; r < 50; r++) { for (uint32_t i = 0; i < 1024; i++) { c[i] = 0u; } for (uint32_t i = 0; i < 32; i++) { uint32_t ir = i << 5; for (uint32_t k = 0; k < 32; k++) { uint32_t aik = a[ir + k]; uint32_t kr = k << 5; for (uint32_t j = 0; j < 32; j++) { c[ir + j] += aik * b[kr + j]; } } } }"),
        ("matmul32_bt", "for (uint32_t r = 0; r < 50; r++) { for (uint32_t i = 0; i < 32; i++) { uint32_t ir = i << 5; for (uint32_t j = 0; j < 32; j++) { uint32_t jr = j << 5; uint32_t s = 0u; for (uint32_t k = 0; k < 32; k++) { s += a[ir + k] * b[jr + k]; } c[ir + j] = s; } } }"),
        ("matmul32_f32_ikj", "for (uint32_t r = 0; r < 50; r++) { for (uint32_t i = 0; i < 1024; i++) { c[i] = 0.0f; } for (uint32_t i = 0; i < 32; i++) { uint32_t ir = i << 5; for (uint32_t k = 0; k < 32; k++) { float aik = a[ir + k]; uint32_t kr = k << 5; for (uint32_t j = 0; j < 32; j++) { c[ir + j] += aik * b[kr + j]; } } } }"),
        ("matmul32_f32_bt", "for (uint32_t r = 0; r < 50; r++) { for (uint32_t i = 0; i < 32; i++) { uint32_t ir = i << 5; for (uint32_t j = 0; j < 32; j++) { uint32_t jr = j << 5; float s = 0.0f; for (uint32_t k = 0; k < 32; k++) { s += a[ir + k] * b[jr + k]; } c[ir + j] = s; } } }"),
        ("matmul16_blk4", "for (uint32_t r = 0; r < 300; r++) { for (uint32_t i = 0; i < 256; i++) { c[i] = 0u; } for (uint32_t ii = 0; ii < 16; ii += 4) { for (uint32_t kk = 0; kk < 16; kk += 4) { for (uint32_t jj = 0; jj < 16; jj += 4) { for (uint32_t i = 0; i < 4; i++) { uint32_t ir = (ii + i) << 4; for (uint32_t k = 0; k < 4; k++) { uint32_t aik = a[ir + kk + k]; uint32_t kr = (kk + k) << 4; for (uint32_t j = 0; j < 4; j++) { c[ir + jj + j] += aik * b[kr + jj + j]; } } } } } } }"),
        ("mat_transpose32", "for (uint32_t r = 0; r < 2000; r++) { for (uint32_t i = 0; i < 32; i++) { uint32_t ir = i << 5; for (uint32_t j = 0; j < 32; j++) { c[(j << 5) + i] = a[ir + j] ^ r; } } }"),
    ]):
        is_f = "f32" in mname
        dt = "f32" if is_f else "u32"
        cty = "float" if is_f else "uint32_t"
        logn = 8 if "16" in mname else 10
        n = 1 << logn
        chk = "f32_bits(c[i])" if is_f else "c[i]"
        add(mname, "matmul_sieve", dt, f"""
// @c2bend arrays: a:{dt}:{logn}:104{idx} b:{dt}:{logn}:105{idx} c:{dt}:{logn}:106{idx}
uint32_t kernel({cty} *a, {cty} *b, {cty} *c) {{
  {body}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < {n}; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")

    # Prime sieves & number theory (12)
    for idx, logn in enumerate([10, 11, 12]):
        n = 1 << logn
        lim = 32 if logn == 10 else (46 if logn == 11 else 64)
        reps = 1500 if logn == 10 else (700 if logn == 11 else 350)
        add(f"sieve_erat_{n}", "matmul_sieve", "u32", f"""
// @c2bend arrays: comp:u32:{logn}:107{idx}
uint32_t kernel(uint32_t *comp) {{
  uint32_t pcnt = 0u;
  for (uint32_t r = 0; r < {reps}; r++) {{
    for (uint32_t i = 0; i < {n}; i++) {{ comp[i] = 0u; }}
    for (uint32_t p = 2; p < {lim}; p++) {{
      if (comp[p] == 0u) {{
        for (uint32_t m = p * p; m < {n}; m += p) {{
          comp[m] = 1u;
        }}
      }}
    }}
    for (uint32_t i = 2; i < {n}; i++) {{ if (comp[i] == 0u) {{ pcnt += 1u; }} }}
  }}
  return pcnt;
}}
""")
    for idx in range(3):
        add(f"sieve_bitset_{idx}", "matmul_sieve", "u32", f"""
// @c2bend arrays: bits:u32:7:108{idx}
uint32_t kernel(uint32_t *bits) {{
  uint32_t total = 0u;
  for (uint32_t r = 0; r < 600; r++) {{
    for (uint32_t i = 0; i < 128; i++) {{ bits[i] = 0u; }}
    for (uint32_t p = 2; p < 64; p++) {{
      if (((bits[p >> 5] >> (p & 31u)) & 1u) == 0u) {{
        for (uint32_t m = p * p; m < 4096; m += p) {{
          bits[m >> 5] |= (1u << (m & 31u));
        }}
      }}
    }}
    for (uint32_t i = 0; i < 128; i++) {{ total += u32_popcnt(~bits[i]); }}
  }}
  return total;
}}
""")
    for idx in range(3):
        add(f"sieve_spf_{idx}", "matmul_sieve", "u32", f"""
// @c2bend arrays: spf:u32:10:109{idx}
uint32_t kernel(uint32_t *spf) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 1000; r++) {{
    for (uint32_t i = 0; i < 1024; i++) {{ spf[i] = i; }}
    for (uint32_t p = 2; p < 32; p++) {{
      if (spf[p] == p) {{
        for (uint32_t m = p * p; m < 1024; m += p) {{
          if (spf[m] == m) {{ spf[m] = p; }}
        }}
      }}
    }}
    acc ^= spf[(r & 511u) + 512u];
  }}
  return acc;
}}
""")
    for idx in range(3):
        add(f"modexp_batch_{idx}", "matmul_sieve", "u32", f"""
// @c2bend arrays: base:u32:8:110{idx} exp:u32:8:111{idx}
uint32_t kernel(uint32_t *base, uint32_t *exp) {{
  uint32_t acc = 0u;
  uint32_t mod = 65521u;
  for (uint32_t r = 0; r < 600; r++) {{
    for (uint32_t i = 0; i < 256; i++) {{
      uint32_t b = (base[i] + r) % mod;
      uint32_t e = exp[i] & 65535u;
      uint32_t res = 1u;
      for (uint32_t k = 0; k < 16; k++) {{
        if ((e & 1u) != 0u) {{ res = (res * b) % mod; }}
        b = (b * b) % mod;
        e = e >> 1;
      }}
      acc ^= res;
    }}
  }}
  return acc;
}}
""")

    # --- F4: Graph Algorithms (25 kernels) ---
    for idx in range(5):
        add(f"csr_bfs_level_{idx}", "graph", "u32", f"""
// @c2bend arrays: row_off:u32:7:112{idx} col_idx:u32:9:113{idx} dist:u32:7:114{idx}
uint32_t kernel(uint32_t *row_off, uint32_t *col_idx, uint32_t *dist) {{
  for (uint32_t i = 0; i < 128; i++) {{ row_off[i] = i << 2; }}
  for (uint32_t i = 0; i < 512; i++) {{ col_idx[i] = (col_idx[i] + {idx}u) & 127u; }}
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 800; r++) {{
    for (uint32_t i = 0; i < 128; i++) {{ dist[i] = 999u; }}
    dist[r & 127u] = 0u;
    for (uint32_t lvl = 0; lvl < 6; lvl++) {{
      for (uint32_t u = 0; u < 128; u++) {{
        if (dist[u] == lvl) {{
          uint32_t base = row_off[u];
          for (uint32_t e = 0; e < 4; e++) {{
            uint32_t v = col_idx[base + e];
            if (dist[v] > lvl + 1u) {{ dist[v] = lvl + 1u; }}
          }}
        }}
      }}
    }}
    for (uint32_t i = 0; i < 128; i++) {{ acc = (acc * 31u) ^ dist[i]; }}
  }}
  return acc;
}}
""")
    for idx in range(5):
        add(f"dijkstra_dense32_{idx}", "graph", "u32", f"""
// @c2bend arrays: adj:u32:10:115{idx} dist:u32:5:116{idx} vis:u32:5:117{idx}
uint32_t kernel(uint32_t *adj, uint32_t *dist, uint32_t *vis) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 450; r++) {{
    for (uint32_t i = 0; i < 32; i++) {{ dist[i] = 0x3FFFFFFFu; vis[i] = 0u; }}
    dist[r & 31u] = 0u;
    for (uint32_t step = 0; step < 32; step++) {{
      uint32_t best_u = 0u;
      uint32_t best_d = 0x7FFFFFFFu;
      for (uint32_t u = 0; u < 32; u++) {{
        if (vis[u] == 0u && dist[u] < best_d) {{
          best_d = dist[u];
          best_u = u;
        }}
      }}
      vis[best_u] = 1u;
      uint32_t row = best_u << 5;
      for (uint32_t v = 0; v < 32; v++) {{
        uint32_t w = (adj[row + v] & 255u) + 1u;
        uint32_t nd = best_d + w;
        if (nd < dist[v]) {{ dist[v] = nd; }}
      }}
    }}
    for (uint32_t i = 0; i < 32; i++) {{ acc = (acc * 16777619u) ^ dist[i]; }}
  }}
  return acc;
}}
""")
    for idx in range(5):
        add(f"floyd_warshall16_{idx}", "graph", "u32", f"""
// @c2bend arrays: d:u32:8:118{idx}
uint32_t kernel(uint32_t *d) {{
  for (uint32_t i = 0; i < 256; i++) {{ d[i] = (d[i] & 1023u) + 1u; }}
  for (uint32_t r = 0; r < 300; r++) {{
    d[r & 255u] = (r & 63u) + 1u;
    for (uint32_t k = 0; k < 16; k++) {{
      uint32_t kr = k << 4;
      for (uint32_t i = 0; i < 16; i++) {{
        uint32_t ir = i << 4;
        uint32_t dik = d[ir + k];
        for (uint32_t j = 0; j < 16; j++) {{
          uint32_t cand = dik + d[kr + j];
          if (cand < d[ir + j]) {{ d[ir + j] = cand; }}
        }}
      }}
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 256; i++) {{ acc = (acc * 16777619u) ^ d[i]; }}
  return acc;
}}
""")
    for idx in range(5):
        add(f"bellman_ford_{idx}", "graph", "u32", f"""
// @c2bend arrays: eu:u32:9:119{idx} ev:u32:9:120{idx} ew:u32:9:121{idx} dist:u32:7:122{idx}
uint32_t kernel(uint32_t *eu, uint32_t *ev, uint32_t *ew, uint32_t *dist) {{
  for (uint32_t i = 0; i < 512; i++) {{
    eu[i] = eu[i] & 127u;
    ev[i] = ev[i] & 127u;
    ew[i] = (ew[i] & 63u) + 1u;
  }}
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 400; r++) {{
    for (uint32_t i = 0; i < 128; i++) {{ dist[i] = 0x3FFFFFFFu; }}
    dist[r & 127u] = 0u;
    for (uint32_t it = 0; it < 6; it++) {{
      for (uint32_t e = 0; e < 512; e++) {{
        uint32_t du = dist[eu[e]];
        uint32_t nd = du + ew[e];
        uint32_t v = ev[e];
        if (nd < dist[v]) {{ dist[v] = nd; }}
      }}
    }}
    acc ^= dist[(r + 17u) & 127u];
  }}
  return acc;
}}
""")
    for idx in range(3):
        add(f"union_find_{idx}", "graph", "u32", f"""
// @c2bend arrays: par:u32:8:123{idx} ea:u32:8:124{idx} eb:u32:8:125{idx}
uint32_t kernel(uint32_t *par, uint32_t *ea, uint32_t *eb) {{
  uint32_t merged = 0u;
  for (uint32_t r = 0; r < 1000; r++) {{
    for (uint32_t i = 0; i < 256; i++) {{ par[i] = i; }}
    for (uint32_t e = 0; e < 256; e++) {{
      uint32_t a = (ea[e] + r) & 255u;
      uint32_t b = (eb[e] ^ r) & 255u;
      for (uint32_t s = 0; s < 6; s++) {{
        uint32_t pa = par[a];
        par[a] = par[pa];
        a = pa;
        uint32_t pb = par[b];
        par[b] = par[pb];
        b = pb;
      }}
      if (a != b) {{
        par[a] = b;
        merged += 1u;
      }}
    }}
  }}
  return merged;
}}
""")
    for idx in range(2):
        add(f"pagerank_f32_{idx}", "graph", "f32", f"""
// @c2bend arrays: nbr:u32:9:126{idx} pr:f32:7:127{idx} nxt:f32:7:128{idx}
uint32_t kernel(uint32_t *nbr, float *pr, float *nxt) {{
  for (uint32_t i = 0; i < 128; i++) {{ pr[i] = 0.0078125f; }}
  for (uint32_t r = 0; r < 2400; r++) {{
    for (uint32_t i = 0; i < 128; i++) {{ nxt[i] = 0.001171875f; }}
    for (uint32_t u = 0; u < 128; u++) {{
      float share = pr[u] * 0.2125f;
      uint32_t base = u << 2;
      nxt[nbr[base] & 127u] += share;
      nxt[nbr[base + 1u] & 127u] += share;
      nxt[nbr[base + 2u] & 127u] += share;
      nxt[nbr[base + 3u] & 127u] += share;
    }}
    for (uint32_t i = 0; i < 128; i++) {{ pr[i] = nxt[i]; }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 128; i++) {{ acc = (acc * 16777619u) ^ f32_bits(pr[i]); }}
  return acc;
}}
""")

    # --- F5: Dynamic Programming Tables (25 kernels) ---
    for idx in range(5):
        add(f"dp_knapsack01_{idx}", "dp", "u32", f"""
// @c2bend arrays: dp:u32:8:130{idx} wt:u32:5:131{idx} val:u32:5:132{idx}
uint32_t kernel(uint32_t *dp, uint32_t *wt, uint32_t *val) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 400; r++) {{
    for (uint32_t i = 0; i < 256; i++) {{ dp[i] = 0u; }}
    for (uint32_t it = 0; it < 32; it++) {{
      uint32_t w = ((wt[it] + r) & 31u) + 1u;
      uint32_t v = (val[it] & 255u) + 1u;
      for (uint32_t k = 0; k < 256; k++) {{
        uint32_t cap = 255u - k;
        if (cap >= w) {{
          uint32_t cand = dp[cap - w] + v;
          if (cand > dp[cap]) {{ dp[cap] = cand; }}
        }}
      }}
    }}
    acc ^= dp[255];
  }}
  return acc;
}}
""")
    for idx in range(5):
        add(f"dp_lcs_2row_{idx}", "dp", "u32", f"""
// @c2bend arrays: a:u32:6:133{idx} b:u32:6:134{idx} prev:u32:7:135{idx} cur:u32:7:136{idx}
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *prev, uint32_t *cur) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 350; r++) {{
    for (uint32_t j = 0; j < 65; j++) {{ prev[j] = 0u; cur[j] = 0u; }}
    for (uint32_t i = 0; i < 64; i++) {{
      uint32_t ai = (a[i] + r) & 7u;
      cur[0] = 0u;
      for (uint32_t j = 0; j < 64; j++) {{
        uint32_t bj = b[j] & 7u;
        if (ai == bj) {{
          cur[j + 1u] = prev[j] + 1u;
        }} else {{
          cur[j + 1u] = u32_max(prev[j + 1u], cur[j]);
        }}
      }}
      for (uint32_t j = 0; j < 65; j++) {{ prev[j] = cur[j]; }}
    }}
    acc = (acc * 31u) ^ prev[64];
  }}
  return acc;
}}
""")
    for idx in range(5):
        add(f"dp_editdist_2row_{idx}", "dp", "u32", f"""
// @c2bend arrays: a:u32:6:137{idx} b:u32:6:138{idx} prev:u32:7:139{idx} cur:u32:7:140{idx}
uint32_t kernel(uint32_t *a, uint32_t *b, uint32_t *prev, uint32_t *cur) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 300; r++) {{
    for (uint32_t j = 0; j < 65; j++) {{ prev[j] = j; }}
    for (uint32_t i = 0; i < 64; i++) {{
      uint32_t ai = (a[i] ^ r) & 7u;
      cur[0] = i + 1u;
      for (uint32_t j = 0; j < 64; j++) {{
        uint32_t cost = (ai == (b[j] & 7u)) ? 0u : 1u;
        uint32_t del_c = prev[j + 1u] + 1u;
        uint32_t ins_c = cur[j] + 1u;
        uint32_t sub_c = prev[j] + cost;
        cur[j + 1u] = u32_min(u32_min(del_c, ins_c), sub_c);
      }}
      for (uint32_t j = 0; j < 65; j++) {{ prev[j] = cur[j]; }}
    }}
    acc ^= prev[64];
  }}
  return acc;
}}
""")
    for idx in range(5):
        is_f = (idx >= 3)
        dt = "f32" if is_f else "u32"
        cty = "float" if is_f else "uint32_t"
        if not is_f:
            add(f"dp_viterbi8_u32_{idx}", "dp", "u32", f"""
// @c2bend arrays: emit:u32:9:141{idx} tr:u32:6:142{idx} dp0:u32:3:143{idx} dp1:u32:3:144{idx}
uint32_t kernel(uint32_t *emit, uint32_t *tr, uint32_t *dp0, uint32_t *dp1) {{
  for (uint32_t i = 0; i < 8; i++) {{ dp0[i] = 0u; }}
  for (uint32_t r = 0; r < 400; r++) {{
    for (uint32_t t = 0; t < 64; t++) {{
      for (uint32_t s = 0; s < 8; s++) {{
        uint32_t best = 0x3FFFFFFFu;
        for (uint32_t p = 0; p < 8; p++) {{
          uint32_t c = dp0[p] + (tr[(p << 3) + s] & 255u);
          if (c < best) {{ best = c; }}
        }}
        dp1[s] = best + ((emit[(t << 3) + s] ^ r) & 255u);
      }}
      for (uint32_t s = 0; s < 8; s++) {{ dp0[s] = dp1[s]; }}
    }}
  }}
  return dp0[0] ^ dp0[7];
}}
""")
        else:
            add(f"dp_viterbi8_f32_{idx}", "dp", "f32", f"""
// @c2bend arrays: emit:f32:9:141{idx} tr:f32:6:142{idx} dp0:f32:3:143{idx} dp1:f32:3:144{idx}
uint32_t kernel(float *emit, float *tr, float *dp0, float *dp1) {{
  for (uint32_t i = 0; i < 8; i++) {{ dp0[i] = 0.0f; }}
  for (uint32_t r = 0; r < 400; r++) {{
    for (uint32_t t = 0; t < 64; t++) {{
      for (uint32_t s = 0; s < 8; s++) {{
        float best = -1000000.0f;
        for (uint32_t p = 0; p < 8; p++) {{
          float c = dp0[p] + tr[(p << 3) + s];
          if (c > best) {{ best = c; }}
        }}
        dp1[s] = best + emit[(t << 3) + s];
      }}
      for (uint32_t s = 0; s < 8; s++) {{ dp0[s] = dp1[s] * 0.5f; }}
    }}
  }}
  return f32_bits(dp0[0]) ^ f32_bits(dp0[7]);
}}
""")
    for idx in range(5):
        add(f"dp_coin_lis_{idx}", "dp", "u32", f"""
// @c2bend arrays: dp:u32:8:145{idx} coins:u32:4:146{idx}
uint32_t kernel(uint32_t *dp, uint32_t *coins) {{
  uint32_t acc = 0u;
  for (uint32_t r = 0; r < 600; r++) {{
    dp[0] = 0u;
    for (uint32_t i = 1; i < 256; i++) {{ dp[i] = 9999u; }}
    for (uint32_t c = 0; c < 12; c++) {{
      uint32_t cv = ((coins[c] + r) & 31u) + 1u;
      for (uint32_t a = cv; a < 256; a++) {{
        uint32_t cand = dp[a - cv] + 1u;
        if (cand < dp[a]) {{ dp[a] = cand; }}
      }}
    }}
    acc ^= dp[255];
  }}
  return acc;
}}
""")

    return ks


# ---------------------------------------------------------------------------
# Family G: Multi-Array Stencils, Reductions, SoA vs AoS, 6..16 State Vars (150)
# ---------------------------------------------------------------------------

def build_stencil_soa_state_kernels() -> list[dict[str, Any]]:
    ks: list[dict[str, Any]] = []

    def add(name: str, subcat: str, dtype: str, c_src: str, meta: dict[str, Any] | None = None) -> None:
        rec: dict[str, Any] = {
            "id": f"gss_{len(ks)+1:03d}_{name}",
            "family": "G_stencil_soa_state",
            "subcat": subcat,
            "dtype": dtype,
            "c_src": c_src.strip() + "\n",
        }
        if meta:
            rec["meta"] = meta
        ks.append(rec)

    # --- G1: Multi-Array Stencils (30 kernels) ---
    for dt in ("u32", "f32"):
        cty = "uint32_t" if dt == "u32" else "float"
        chk = "b[i]" if dt == "u32" else "f32_bits(b[i])"
        # 2D 9-pt box, Gaussian, Sobel-X, Sharpen, Wave-3arr (10)
        for sname, expr in [
            ("box9_2d", "(a[p-65u]+a[p-64u]+a[p-63u]+a[p-1u]+a[p]+a[p+1u]+a[p+63u]+a[p+64u]+a[p+65u])" + (" >> 3" if dt == "u32" else " * 0.125f")),
            ("gauss9_2d", "(a[p]*4u+(a[p-1u]+a[p+1u]+a[p-64u]+a[p+64u])*2u+a[p-65u]+a[p-63u]+a[p+63u]+a[p+65u]) >> 4" if dt == "u32" else "a[p]*0.25f+(a[p-1u]+a[p+1u]+a[p-64u]+a[p+64u])*0.125f+(a[p-65u]+a[p-63u]+a[p+63u]+a[p+65u])*0.0625f"),
            ("sobelx_2d", "(a[p-63u]+a[p+1u]*2u+a[p+65u])-(a[p-65u]+a[p-1u]*2u+a[p+63u])" if dt == "u32" else "(a[p-63u]+a[p+1u]*2.0f+a[p+65u])-(a[p-65u]+a[p-1u]*2.0f+a[p+63u])"),
            ("laplace5_2d", "(a[p]*4u)-(a[p-1u]+a[p+1u]+a[p-64u]+a[p+64u])" if dt == "u32" else "a[p]*4.0f-(a[p-1u]+a[p+1u]+a[p-64u]+a[p+64u])"),
            ("aniso5_2d", "(a[p]*2u+a[p-1u]*3u+a[p+1u]*3u+a[p-64u]+a[p+64u]) >> 3" if dt == "u32" else "a[p]*0.25f+(a[p-1u]+a[p+1u])*0.25f+(a[p-64u]+a[p+64u])*0.125f"),
        ]:
            add(f"{sname}_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:12:150 b:{dt}:12:151
uint32_t kernel({cty} *a, {cty} *b) {{
  for (uint32_t r = 0; r < 300; r++) {{
    for (uint32_t i = 1; i < 63; i++) {{
      uint32_t row = i << 6;
      for (uint32_t j = 1; j < 63; j++) {{
        uint32_t p = row + j;
        b[p] = {expr};
      }}
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 4096; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")
        # 2D wave equation (3 arrays) (2)
        wave_expr = "((u1[p]*2u - u0[p]) + ((u1[p-1u]+u1[p+1u]+u1[p-64u]+u1[p+64u]-u1[p]*4u) >> 3))" if dt == "u32" else "(u1[p]*2.0f - u0[p]) + (u1[p-1u]+u1[p+1u]+u1[p-64u]+u1[p+64u]-u1[p]*4.0f)*0.0625f"
        chk2 = "u2[i]" if dt == "u32" else "f32_bits(u2[i])"
        add(f"wave2d_3arr_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: u0:{dt}:12:152 u1:{dt}:12:153 u2:{dt}:12:154
uint32_t kernel({cty} *u0, {cty} *u1, {cty} *u2) {{
  for (uint32_t r = 0; r < 220; r++) {{
    for (uint32_t i = 1; i < 63; i++) {{
      uint32_t row = i << 6;
      for (uint32_t j = 1; j < 63; j++) {{
        uint32_t p = row + j;
        u2[p] = {wave_expr};
      }}
    }}
    for (uint32_t i = 0; i < 4096; i++) {{ u0[i] = u1[i]; u1[i] = u2[i]; }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 4096; i++) {{ acc = (acc * 16777619u) ^ {chk2}; }}
  return acc;
}}
""")
        # 1D 7-tap & 9-tap FIR, median-3, FDTD (8 * 2 = 16 -> total 28)
        fir7 = "a[i-3u]+a[i-2u]*2u+a[i-1u]*3u+a[i]*4u+a[i+1u]*3u+a[i+2u]*2u+a[i+3u]" if dt == "u32" else "a[i-3u]*0.0625f+a[i-2u]*0.125f+a[i-1u]*0.1875f+a[i]*0.25f+a[i+1u]*0.1875f+a[i+2u]*0.125f+a[i+3u]*0.0625f"
        fir9 = "a[i-4u]+a[i-3u]*2u+a[i-2u]*3u+a[i-1u]*4u+a[i]*5u+a[i+1u]*4u+a[i+2u]*3u+a[i+3u]*2u+a[i+4u]" if dt == "u32" else "(a[i-4u]+a[i+4u])*0.03125f+(a[i-3u]+a[i+3u])*0.0625f+(a[i-2u]+a[i+2u])*0.125f+(a[i-1u]+a[i+1u])*0.1875f+a[i]*0.1875f"
        for fname, fexpr, pad in [("fir7_1d", fir7, 3), ("fir9_1d", fir9, 4)]:
            add(f"{fname}_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:9:155 b:{dt}:9:156
uint32_t kernel({cty} *a, {cty} *b) {{
  for (uint32_t r = 0; r < 2400; r++) {{
    for (uint32_t i = {pad}; i < {512 - pad}; i++) {{
      b[i] = {fexpr};
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")
        # Median-of-3 filter (2)
        mmin = "u32_min" if dt == "u32" else "f32_min"
        mmax = "u32_max" if dt == "u32" else "f32_max"
        add(f"median3_1d_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:9:157 b:{dt}:9:158
uint32_t kernel({cty} *a, {cty} *b) {{
  for (uint32_t r = 0; r < 3000; r++) {{
    for (uint32_t i = 1; i < 511; i++) {{
      {cty} x = a[i - 1u]; {cty} y = a[i]; {cty} z = a[i + 1u];
      {cty} lo = {mmin}(x, y); {cty} hi = {mmax}(x, y);
      b[i] = {mmax}(lo, {mmin}(hi, z));
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")
        # 1D FDTD 2-field E/H (2)
        e_upd = "e[i] + ((h[i] - h[i - 1u]) >> 1)" if dt == "u32" else "e[i] + (h[i] - h[i - 1u]) * 0.25f"
        h_upd = "h[i] + ((e[i + 1u] - e[i]) >> 1)" if dt == "u32" else "h[i] + (e[i + 1u] - e[i]) * 0.25f"
        chke = "e[i] ^ h[i]" if dt == "u32" else "f32_bits(e[i]) ^ f32_bits(h[i])"
        add(f"fdtd1d_2field_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: e:{dt}:9:159 h:{dt}:9:160
uint32_t kernel({cty} *e, {cty} *h) {{
  for (uint32_t r = 0; r < 2400; r++) {{
    for (uint32_t i = 1; i < 511; i++) {{ e[i] = {e_upd}; }}
    for (uint32_t i = 1; i < 511; i++) {{ h[i] = {h_upd}; }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ {chke}; }}
  return acc;
}}
""")
        # 4-array weighted blend stencil (2)
        b4 = "(a[i]*c[i] + b[i]*d[i]) >> 2" if dt == "u32" else "(a[i]*c[i] + b[i]*d[i]) * 0.25f"
        chka = "a[i]" if dt == "u32" else "f32_bits(a[i])"
        add(f"blend4_arr_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:9:161 b:{dt}:9:162 c:{dt}:9:163 d:{dt}:9:164
uint32_t kernel({cty} *a, {cty} *b, {cty} *c, {cty} *d) {{
  for (uint32_t r = 0; r < 3000; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{ a[i] = {b4}; }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ {chka}; }}
  return acc;
}}
""")
        # 1D heat + source 3-array (2)
        ht3 = "(a[i-1u] + a[i]*2u + a[i+1u] + s[i]) >> 2" if dt == "u32" else "(a[i-1u] + a[i]*2.0f + a[i+1u]) * 0.25f + s[i] * 0.0625f"
        add(f"heat1d_src_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:9:165 b:{dt}:9:166 s:{dt}:9:167
uint32_t kernel({cty} *a, {cty} *b, {cty} *s) {{
  for (uint32_t r = 0; r < 2500; r++) {{
    for (uint32_t i = 1; i < 511; i++) {{ b[i] = {ht3}; }}
    for (uint32_t i = 1; i < 511; i++) {{ a[i] = b[i]; }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")
        # 2D 5-pt with coeff array (2)
        c5 = "((a[p-1u]+a[p+1u]+a[p-64u]+a[p+64u]) * w[p] + a[p]) >> 2" if dt == "u32" else "(a[p-1u]+a[p+1u]+a[p-64u]+a[p+64u]) * w[p] * 0.125f + a[p] * 0.5f"
        add(f"stencil2d_varw_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:12:168 b:{dt}:12:169 w:{dt}:12:170
uint32_t kernel({cty} *a, {cty} *b, {cty} *w) {{
  for (uint32_t r = 0; r < 300; r++) {{
    for (uint32_t i = 1; i < 63; i++) {{
      uint32_t row = i << 6;
      for (uint32_t j = 1; j < 63; j++) {{
        uint32_t p = row + j;
        b[p] = {c5};
      }}
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 4096; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")
        # Bilateral-like conditional 1D stencil (2)
        bil = "uint32_t d = (a[i] > a[i-1u]) ? (a[i]-a[i-1u]) : (a[i-1u]-a[i]); b[i] = (d < 65536u) ? ((a[i]+a[i-1u])>>1) : a[i];" if dt == "u32" else "float d = fabsf(a[i] - a[i-1u]); b[i] = (d < 0.25f) ? ((a[i]+a[i-1u])*0.5f) : a[i];"
        add(f"edge_aware1d_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:9:171 b:{dt}:9:172
uint32_t kernel({cty} *a, {cty} *b) {{
  for (uint32_t r = 0; r < 3000; r++) {{
    for (uint32_t i = 1; i < 512; i++) {{ {bil} }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")
        # 2D transpose-add (2)
        ta = "a[(j<<5)+i] + a[(i<<5)+j]" if dt == "u32" else "(a[(j<<5)+i] + a[(i<<5)+j]) * 0.5f"
        add(f"symm2d_32_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:10:173 b:{dt}:10:174
uint32_t kernel({cty} *a, {cty} *b) {{
  for (uint32_t r = 0; r < 1400; r++) {{
    for (uint32_t i = 0; i < 32; i++) {{
      for (uint32_t j = 0; j < 32; j++) {{
        b[(i << 5) + j] = {ta};
      }}
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 1024; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")
        # Prefix-diff + smooth (2)
        add(f"diff_smooth_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:9:175 b:{dt}:9:176
uint32_t kernel({cty} *a, {cty} *b) {{
  for (uint32_t r = 0; r < 3500; r++) {{
    for (uint32_t i = 1; i < 511; i++) {{
      b[i] = (a[i + 1u] - a[i - 1u]);
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")
        # Multi-stride 2-arr copy-scale (2)
        sc = "a[i] * 3u + b[i ^ 1u]" if dt == "u32" else "a[i] * 0.5f + b[i ^ 1u] * 0.5f"
        add(f"xor_pair_stencil_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:9:177 b:{dt}:9:178
uint32_t kernel({cty} *a, {cty} *b) {{
  for (uint32_t r = 0; r < 3500; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{ a[i] = {sc}; }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ {chka}; }}
  return acc;
}}
""")
        # 3-array tridiagonal residual (2)
        trid = "b[i] - (a[i]*c[i] + a[i-1u] + a[i+1u])" if dt == "u32" else "b[i] - (a[i]*c[i] + (a[i-1u] + a[i+1u])*0.25f)"
        add(f"tridiag_res_{dt}", "stencil_multi", dt, f"""
// @c2bend arrays: a:{dt}:9:179 b:{dt}:9:180 c:{dt}:9:181
uint32_t kernel({cty} *a, {cty} *b, {cty} *c) {{
  for (uint32_t r = 0; r < 3000; r++) {{
    for (uint32_t i = 1; i < 511; i++) {{ b[i] = {trid}; }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")
    # Trim G1 to exactly 30
    ks = ks[:30]

    # --- G2: Complex Reductions (25 kernels) ---
    add("welford_mean_var_f32", "reduction_multi", "f32", """
// @c2bend arrays: a:f32:9:182
uint32_t kernel(float *a) {
  float mean = 0.0f;
  float m2 = 0.0f;
  for (uint32_t r = 0; r < 3000; r++) {
    mean = 0.0f; m2 = 0.0f;
    for (uint32_t i = 0; i < 512; i++) {
      float x = a[i];
      float delta = x - mean;
      mean += delta * 0.001953125f;
      m2 += delta * (x - mean);
    }
  }
  return f32_bits(mean) ^ f32_bits(m2);
}
""")
    add("kahan_sum_f32", "reduction_multi", "f32", """
// @c2bend arrays: a:f32:9:183
uint32_t kernel(float *a) {
  float sum = 0.0f;
  float c = 0.0f;
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      float y = a[i] - c;
      float t = sum + y;
      c = (t - sum) - y;
      sum = t;
    }
  }
  return f32_bits(sum) ^ f32_bits(c);
}
""")
    add("fused_minmax_sum_xor_u32", "reduction_multi", "u32", """
// @c2bend arrays: a:u32:9:184
uint32_t kernel(uint32_t *a) {
  uint32_t mn = 0xFFFFFFFFu; uint32_t mx = 0u; uint32_t sm = 0u; uint32_t xr = 0u;
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      uint32_t v = a[i] ^ r;
      mn = u32_min(mn, v);
      mx = u32_max(mx, v);
      sm += v;
      xr ^= v;
    }
  }
  return mn ^ mx ^ sm ^ xr;
}
""")
    add("fused_minmax_sum_f32", "reduction_multi", "f32", """
// @c2bend arrays: a:f32:9:185
uint32_t kernel(float *a) {
  float mn = 100.0f; float mx = -100.0f; float sm = 0.0f; float sq = 0.0f;
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      float v = a[i];
      mn = f32_min(mn, v);
      mx = f32_max(mx, v);
      sm += v;
      sq += v * v;
    }
  }
  return f32_bits(mn) ^ f32_bits(mx) ^ f32_bits(sm) ^ f32_bits(sq);
}
""")
    add("dual_argminmax_u32", "reduction_multi", "u32", """
// @c2bend arrays: a:u32:9:186
uint32_t kernel(uint32_t *a) {
  uint32_t mn = 0xFFFFFFFFu; uint32_t mni = 0u;
  uint32_t mx = 0u; uint32_t mxi = 0u;
  for (uint32_t r = 0; r < 4000; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      uint32_t v = a[i] + r;
      if (v < mn) { mn = v; mni = i; }
      if (v > mx) { mx = v; mxi = i; }
    }
  }
  return mn ^ mx ^ (mni << 10) ^ (mxi << 20);
}
""")
    add("weighted_l1_l2_linf_f32", "reduction_multi", "f32", """
// @c2bend arrays: a:f32:9:187 b:f32:9:188 w:f32:9:189
uint32_t kernel(float *a, float *b, float *w) {
  float l1 = 0.0f; float l2 = 0.0f; float linf = 0.0f;
  for (uint32_t r = 0; r < 3500; r++) {
    for (uint32_t i = 0; i < 512; i++) {
      float d = fabsf(a[i] - b[i]) * (w[i] + 1.0f);
      l1 += d;
      l2 += d * d;
      linf = f32_max(linf, d);
    }
  }
  return f32_bits(l1) ^ f32_bits(l2) ^ f32_bits(linf);
}
""")
    # Unrolled 4-way & 8-way reductions + conditional multi-acc (19)
    for idx in range(19):
        is_f = (idx % 3 == 0)
        dt = "f32" if is_f else "u32"
        cty = "float" if is_f else "uint32_t"
        if is_f:
            add(f"red_multi_f32_{idx}", "reduction_multi", "f32", f"""
// @c2bend arrays: a:f32:9:19{idx} b:f32:9:20{idx}
uint32_t kernel(float *a, float *b) {{
  float s0 = 0.0f; float s1 = 0.0f; float s2 = 0.0f; float s3 = 0.0f;
  for (uint32_t r = 0; r < 3500; r++) {{
    for (uint32_t i = 0; i < 512; i += 4) {{
      s0 += a[i] * b[i] + a[i + 1u];
      s1 += a[i + 1u] * b[i + 1u] - b[i];
      s2 += a[i + 2u] * b[i + 2u] + a[i + 3u];
      s3 += a[i + 3u] * b[i + 3u] - b[i + 2u];
    }}
  }}
  return f32_bits(s0 + s1) ^ f32_bits(s2 + s3);
}}
""")
        else:
            stride = 4 if (idx % 2 == 0) else 8
            if stride == 4:
                add(f"red_cond4_u32_{idx}", "reduction_multi", "u32", f"""
// @c2bend arrays: a:u32:9:19{idx} b:u32:9:20{idx}
uint32_t kernel(uint32_t *a, uint32_t *b) {{
  uint32_t s0 = 0u; uint32_t s1 = 0u; uint32_t s2 = 0u; uint32_t s3 = 0u;
  for (uint32_t r = 0; r < 3500; r++) {{
    for (uint32_t i = 0; i < 512; i += 4) {{
      uint32_t v0 = a[i] ^ r; uint32_t v1 = a[i + 1u] ^ r;
      uint32_t v2 = a[i + 2u] ^ r; uint32_t v3 = a[i + 3u] ^ r;
      if ((v0 & 1u) != 0u) {{ s0 += v0 * b[i]; }}
      if ((v1 & 1u) != 0u) {{ s1 += v1 * b[i + 1u]; }}
      if ((v2 & 1u) != 0u) {{ s2 += v2 * b[i + 2u]; }}
      if ((v3 & 1u) != 0u) {{ s3 += v3 * b[i + 3u]; }}
    }}
  }}
  return s0 ^ s1 ^ s2 ^ s3;
}}
""")
            else:
                add(f"red_unroll8_u32_{idx}", "reduction_multi", "u32", f"""
// @c2bend arrays: a:u32:9:19{idx}
uint32_t kernel(uint32_t *a) {{
  uint32_t s0 = 0u; uint32_t s1 = 0u; uint32_t s2 = 0u; uint32_t s3 = 0u;
  uint32_t s4 = 0u; uint32_t s5 = 0u; uint32_t s6 = 0u; uint32_t s7 = 0u;
  for (uint32_t r = 0; r < 4000; r++) {{
    for (uint32_t i = 0; i < 512; i += 8) {{
      s0 += a[i]; s1 ^= a[i + 1u]; s2 += a[i + 2u]; s3 ^= a[i + 3u];
      s4 += a[i + 4u]; s5 ^= a[i + 5u]; s6 += a[i + 6u]; s7 ^= a[i + 7u];
    }}
  }}
  return (s0 + s1) ^ (s2 + s3) ^ (s4 + s5) ^ (s6 + s7);
}}
""")

    # --- G3: SoA vs AoS (Particles, RGBA, Complex, Quaternion, Ray-Sphere) (35 kernels) ---
    # Particle physics SoA (6 arrays) vs AoS (interleaved stride-6) vs Struct (6)
    for dt in ("u32", "f32"):
        cty = "uint32_t" if dt == "u32" else "float"
        chk_soa = "px[i] ^ py[i] ^ pz[i]" if dt == "u32" else "f32_bits(px[i]) ^ f32_bits(py[i]) ^ f32_bits(pz[i])"
        upd_v = "vx[i] += ax[i]; vy[i] += ay[i]; vz[i] += az[i]; px[i] += vx[i]; py[i] += vy[i]; pz[i] += vz[i];" if dt == "u32" else "vx[i] += ax[i]*0.0625f; vy[i] += ay[i]*0.0625f; vz[i] += az[i]*0.0625f; px[i] += vx[i]*0.0625f; py[i] += vy[i]*0.0625f; pz[i] += vz[i]*0.0625f;"
        add(f"particles_soa_{dt}", "soa_aos", dt, f"""
// @c2bend arrays: px:{dt}:8:210 py:{dt}:8:211 pz:{dt}:8:212 vx:{dt}:8:213 vy:{dt}:8:214 vz:{dt}:8:215 ax:{dt}:8:216 ay:{dt}:8:217 az:{dt}:8:218
uint32_t kernel({cty} *px, {cty} *py, {cty} *pz, {cty} *vx, {cty} *vy, {cty} *vz, {cty} *ax, {cty} *ay, {cty} *az) {{
  for (uint32_t r = 0; r < 2400; r++) {{
    for (uint32_t i = 0; i < 256; i++) {{
      {upd_v}
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 256; i++) {{ acc = (acc * 16777619u) ^ {chk_soa}; }}
  return acc;
}}
""")
        chk_aos = "buf[i]" if dt == "u32" else "f32_bits(buf[i])"
        upd_aos = "buf[i+3u] += buf[i+6u]; buf[i+4u] += buf[i+7u]; buf[i+5u] += buf[i+8u]; buf[i] += buf[i+3u]; buf[i+1u] += buf[i+4u]; buf[i+2u] += buf[i+5u];" if dt == "u32" else "buf[i+3u] += buf[i+6u]*0.0625f; buf[i+4u] += buf[i+7u]*0.0625f; buf[i+5u] += buf[i+8u]*0.0625f; buf[i] += buf[i+3u]*0.0625f; buf[i+1u] += buf[i+4u]*0.0625f; buf[i+2u] += buf[i+5u]*0.0625f;"
        add(f"particles_aos_{dt}", "soa_aos", dt, f"""
// @c2bend arrays: buf:{dt}:11:219
uint32_t kernel({cty} *buf) {{
  for (uint32_t r = 0; r < 2400; r++) {{
    for (uint32_t i = 0; i < 2016; i += 9) {{
      {upd_aos}
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 2048; i++) {{ acc = (acc * 16777619u) ^ {chk_aos}; }}
  return acc;
}}
""")

    # Image RGBA: Planar SoA vs Packed U32 vs Interleaved AoS (9)
    for idx in range(3):
        add(f"rgba_planar_soa_{idx}", "soa_aos", "u32", f"""
// @c2bend arrays: rr:u32:9:22{idx} gg:u32:9:23{idx} bb:u32:9:24{idx} aa:u32:9:25{idx} out:u32:9:26{idx}
uint32_t kernel(uint32_t *rr, uint32_t *gg, uint32_t *bb, uint32_t *aa, uint32_t *out) {{
  for (uint32_t r = 0; r < 2600; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t cr = rr[i] & 255u;
      uint32_t cg = gg[i] & 255u;
      uint32_t cb = bb[i] & 255u;
      uint32_t ca = aa[i] & 255u;
      uint32_t luma = (cr * 77u + cg * 150u + cb * 29u) >> 8;
      out[i] = ((luma * ca) >> 8) ^ r;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ out[i]; }}
  return acc;
}}
""")
        add(f"rgba_packed_u32_{idx}", "soa_aos", "u32", f"""
// @c2bend arrays: pix:u32:9:22{idx+3} out:u32:9:23{idx+3}
uint32_t kernel(uint32_t *pix, uint32_t *out) {{
  for (uint32_t r = 0; r < 3200; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t p = pix[i];
      uint32_t cr = p & 255u;
      uint32_t cg = (p >> 8) & 255u;
      uint32_t cb = (p >> 16) & 255u;
      uint32_t ca = (p >> 24) & 255u;
      uint32_t luma = (cr * 77u + cg * 150u + cb * 29u) >> 8;
      out[i] = ((luma * ca) >> 8) ^ r;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ out[i]; }}
  return acc;
}}
""")
        add(f"rgba_interleaved_aos_{idx}", "soa_aos", "u32", f"""
// @c2bend arrays: buf:u32:11:24{idx+3} out:u32:9:25{idx+3}
uint32_t kernel(uint32_t *buf, uint32_t *out) {{
  for (uint32_t r = 0; r < 2600; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      uint32_t base = i << 2;
      uint32_t cr = buf[base] & 255u;
      uint32_t cg = buf[base + 1u] & 255u;
      uint32_t cb = buf[base + 2u] & 255u;
      uint32_t ca = buf[base + 3u] & 255u;
      uint32_t luma = (cr * 77u + cg * 150u + cb * 29u) >> 8;
      out[i] = ((luma * ca) >> 8) ^ r;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ out[i]; }}
  return acc;
}}
""")

    # Complex SoA vs AoS, Quaternion multiply, Ray-Sphere, AABB, Struct-value helpers (22)
    for dt in ("u32", "f32"):
        cty = "uint32_t" if dt == "u32" else "float"
        chk = "ar[i] ^ ai[i]" if dt == "u32" else "f32_bits(ar[i]) ^ f32_bits(ai[i])"
        add(f"complex_mul_soa_{dt}", "soa_aos", dt, f"""
// @c2bend arrays: ar:{dt}:9:270 ai:{dt}:9:271 br:{dt}:9:272 bi:{dt}:9:273
uint32_t kernel({cty} *ar, {cty} *ai, {cty} *br, {cty} *bi) {{
  for (uint32_t r = 0; r < 3000; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      {cty} x = ar[i]; {cty} y = ai[i]; {cty} u = br[i]; {cty} v = bi[i];
      ar[i] = x * u - y * v;
      ai[i] = x * v + y * u;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 512; i++) {{ acc = (acc * 16777619u) ^ {chk}; }}
  return acc;
}}
""")
        chk2 = "a[i]" if dt == "u32" else "f32_bits(a[i])"
        add(f"complex_mul_aos_{dt}", "soa_aos", dt, f"""
// @c2bend arrays: a:{dt}:10:274 b:{dt}:10:275
uint32_t kernel({cty} *a, {cty} *b) {{
  for (uint32_t r = 0; r < 3000; r++) {{
    for (uint32_t i = 0; i < 1024; i += 2) {{
      {cty} x = a[i]; {cty} y = a[i + 1u]; {cty} u = b[i]; {cty} v = b[i + 1u];
      a[i] = x * u - y * v;
      a[i + 1u] = x * v + y * u;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 1024; i++) {{ acc = (acc * 16777619u) ^ {chk2}; }}
  return acc;
}}
""")
    for idx in range(6):
        add(f"quat_mul_f32_{idx}", "soa_aos", "f32", f"""
// @c2bend arrays: a:f32:10:28{idx} b:f32:10:29{idx}
uint32_t kernel(float *a, float *b) {{
  for (uint32_t r = 0; r < 2400; r++) {{
    for (uint32_t i = 0; i < 1024; i += 4) {{
      float w1 = a[i]; float x1 = a[i+1u]; float y1 = a[i+2u]; float z1 = a[i+3u];
      float w2 = b[i]; float x2 = b[i+1u]; float y2 = b[i+2u]; float z2 = b[i+3u];
      a[i]    = (w1*w2 - x1*x2 - y1*y2 - z1*z2) * 0.5f;
      a[i+1u] = (w1*x2 + x1*w2 + y1*z2 - z1*y2) * 0.5f;
      a[i+2u] = (w1*y2 - x1*z2 + y1*w2 + z1*x2) * 0.5f;
      a[i+3u] = (w1*z2 + x1*y2 - y1*x2 + z1*w2) * 0.5f;
    }}
  }}
  uint32_t acc = 0u;
  for (uint32_t i = 0; i < 1024; i++) {{ acc = (acc * 16777619u) ^ f32_bits(a[i]); }}
  return acc;
}}
""")
    for idx in range(6):
        add(f"ray_sphere_f32_{idx}", "soa_aos", "f32", f"""
// @c2bend arrays: sx:f32:8:30{idx} sy:f32:8:31{idx} sz:f32:8:32{idx} sr:f32:8:33{idx}
uint32_t kernel(float *sx, float *sy, float *sz, float *sr) {{
  uint32_t hits = 0u;
  for (uint32_t r = 0; r < 3000; r++) {{
    float dx = 0.577f; float dy = 0.577f; float dz = 0.577f;
    for (uint32_t i = 0; i < 256; i++) {{
      float ocx = sx[i]; float ocy = sy[i]; float ocz = sz[i];
      float b = ocx * dx + ocy * dy + ocz * dz;
      float c = ocx * ocx + ocy * ocy + ocz * ocz - sr[i] * sr[i];
      if (b * b - c > 0.0f) {{ hits += 1u; }}
    }}
  }}
  return hits;
}}
""")
    for idx in range(6):
        add(f"struct_vec3_helper_{idx}", "soa_aos", "u32", f"""
// @c2bend arrays: a:u32:9:34{idx} b:u32:9:35{idx}
typedef struct {{ uint32_t x; uint32_t y; uint32_t z; }} Vec3;
static inline Vec3 v3_mix(Vec3 p, uint32_t k) {{
  return (Vec3){{ p.x ^ k, p.y + p.x, (p.z * 3u) ^ p.y }};
}}
uint32_t kernel(uint32_t *a, uint32_t *b) {{
  Vec3 s = (Vec3){{ 1u, 2u, 3u }};
  for (uint32_t r = 0; r < 2400; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      s = v3_mix(s, a[i] ^ b[i] ^ r);
    }}
  }}
  return s.x ^ s.y ^ s.z;
}}
""")

    # --- G4: Multi-Value Loop States (6, 8, 10, 12, 14, 16 live vars) (60 kernels) ---
    rng = random.Random(31031)
    for n_vars in (6, 8, 10, 12, 14, 16):
        for mode_idx, mode in enumerate([
            "alu_u32", "alu_f32", "mixed_u32_f32", "arr1_ro", "arr2_rw",
            "arr3_stencil", "branch_if", "branch_nested", "indirect_gather", "struct_mix"
        ]):
            is_f = (mode == "alu_f32")
            is_mix = (mode == "mixed_u32_f32")
            dt = "f32" if is_f else ("mixed" if is_mix else "u32")
            decls = []
            updates = []
            ret_terms = []
            for v in range(n_vars):
                v_is_f = is_f or (is_mix and (v % 2 == 1))
                if v_is_f:
                    decls.append(f"float s{v} = 0.{v + 1}f;")
                    ret_terms.append(f"f32_bits(s{v})")
                else:
                    decls.append(f"uint32_t s{v} = {v * 17 + 3}u;")
                    ret_terms.append(f"s{v}")

            arr_hdr = "// @c2bend arrays: a:u32:9:401"
            pars = "uint32_t *a"
            if mode == "alu_f32":
                arr_hdr = "// @c2bend arrays: a:f32:9:402"
                pars = "float *a"
            elif mode == "mixed_u32_f32":
                arr_hdr = "// @c2bend arrays: a:u32:9:403 b:f32:9:404"
                pars = "uint32_t *a, float *b"
            elif mode == "arr2_rw":
                arr_hdr = "// @c2bend arrays: a:u32:9:405 b:u32:9:406"
                pars = "uint32_t *a, uint32_t *b"
            elif mode == "arr3_stencil":
                arr_hdr = "// @c2bend arrays: a:u32:9:407 b:u32:9:408 c:u32:9:409"
                pars = "uint32_t *a, uint32_t *b, uint32_t *c"
            elif mode == "indirect_gather":
                arr_hdr = "// @c2bend arrays: a:u32:9:410 idx:u32:9:411"
                pars = "uint32_t *a, uint32_t *idx"

            # Build loop body updating all n_vars live state variables
            body_lines = []
            if mode == "alu_u32":
                body_lines.append("uint32_t x = a[i] ^ r;")
                for v in range(n_vars):
                    p = (v + 1) % n_vars
                    op = ["+", "^", "*"][v % 3]
                    if op == "*":
                        body_lines.append(f"s{v} = (s{v} * 3u) ^ s{p} ^ x;")
                    else:
                        body_lines.append(f"s{v} = s{v} {op} s{p} + (x >> {(v % 7) + 1});")
            elif mode == "alu_f32":
                body_lines.append("float x = a[i];")
                for v in range(n_vars):
                    p = (v + 1) % n_vars
                    body_lines.append(f"s{v} = s{v} * 0.5f + s{p} * 0.25f + x * 0.125f;")
            elif mode == "mixed_u32_f32":
                body_lines.append("uint32_t xu = a[i] ^ r; float xf = b[i];")
                for v in range(n_vars):
                    if v % 2 == 0:
                        p = (v + 2) % n_vars
                        body_lines.append(f"s{v} = (s{v} + s{p}) ^ xu;")
                    else:
                        p = (v + 2) % n_vars
                        body_lines.append(f"s{v} = s{v} * 0.5f + s{p} * 0.25f + xf * 0.125f;")
            elif mode == "arr1_ro":
                body_lines.append("uint32_t x = a[i];")
                for v in range(n_vars):
                    p = (v + 1) % n_vars
                    body_lines.append(f"s{v} = ((s{v} << 1) ^ s{p}) + x;")
            elif mode == "arr2_rw":
                body_lines.append("uint32_t x = a[i] ^ b[i];")
                for v in range(n_vars):
                    p = (v + 1) % n_vars
                    body_lines.append(f"s{v} = (s{v} + s{p}) ^ x;")
                body_lines.append(f"a[i] = s0 ^ s{n_vars - 1};")
            elif mode == "arr3_stencil":
                body_lines.append("uint32_t x = a[i] + b[i] + c[i];")
                for v in range(n_vars):
                    p = (v + 1) % n_vars
                    body_lines.append(f"s{v} = (s{v} ^ s{p}) + x;")
                body_lines.append(f"a[i] = (s0 + s{n_vars // 2}) ^ s{n_vars - 1};")
            elif mode == "branch_if":
                body_lines.append("uint32_t x = a[i] ^ r;")
                body_lines.append("if ((x & 1u) != 0u) {")
                for v in range(n_vars):
                    p = (v + 1) % n_vars
                    body_lines.append(f"  s{v} = s{v} + s{p} + x;")
                body_lines.append("} else {")
                for v in range(n_vars):
                    p = (v + 1) % n_vars
                    body_lines.append(f"  s{v} = s{v} ^ s{p} ^ (x >> 1);")
                body_lines.append("}")
            elif mode == "branch_nested":
                body_lines.append("uint32_t x = a[i] + r;")
                body_lines.append("if ((x & 1u) != 0u) {")
                body_lines.append("  if ((x & 2u) != 0u) {")
                for v in range(n_vars):
                    body_lines.append(f"    s{v} += x ^ {v + 1}u;")
                body_lines.append("  } else {")
                for v in range(n_vars):
                    body_lines.append(f"    s{v} ^= (x + {v + 1}u);")
                body_lines.append("  }")
                body_lines.append("} else {")
                for v in range(n_vars):
                    p = (v + 1) % n_vars
                    body_lines.append(f"  s{v} = s{v} + s{p};")
                body_lines.append("}")
            elif mode == "indirect_gather":
                body_lines.append("uint32_t x = a[idx[i] & 511u] ^ r;")
                for v in range(n_vars):
                    p = (v + 1) % n_vars
                    body_lines.append(f"s{v} = (s{v} + s{p}) ^ x;")
            else:  # struct_mix
                body_lines.append("uint32_t x = a[i] ^ r;")
                for v in range(n_vars):
                    p = (v + 1) % n_vars
                    body_lines.append(f"s{v} = (s{v} * 5u + s{p}) ^ x;")

            reps = max(800, 2600 - n_vars * 80)
            decls_s = "\n  ".join(decls)
            body_s = "\n      ".join(body_lines)
            ret_s = " ^ ".join(ret_terms)
            add(
                f"state{n_vars}_{mode}",
                "state_pressure",
                dt,
                f"""
{arr_hdr}
uint32_t kernel({pars}) {{
  {decls_s}
  for (uint32_t r = 0; r < {reps}; r++) {{
    for (uint32_t i = 0; i < 512; i++) {{
      {body_s}
    }}
  }}
  return {ret_s};
}}
""",
                meta={"n_state": n_vars, "mode": mode},
            )

    return ks


# ---------------------------------------------------------------------------
# Master Generator
# ---------------------------------------------------------------------------

def generate_all_1k(out_dir: Path) -> list[dict[str, Any]]:
    c_dir = out_dir / "c"
    b_dir = out_dir / "bend"
    c_dir.mkdir(parents=True, exist_ok=True)
    b_dir.mkdir(parents=True, exist_ok=True)

    kernels = (
        build_tsvc_kernels()
        + build_bit_crypto_kernels()
        + build_parametric_kernels()
        + build_parse_fsm_kernels()
        + build_data_struct_kernels()
        + build_crypto_graph_dp_kernels()
        + build_stencil_soa_state_kernels()
    )

    manifest: list[dict[str, Any]] = []
    errors: list[tuple[str, str]] = []
    for k in kernels:
        kid = k["id"]
        try:
            bend_src, c_full = translate_c_to_bend(k["c_src"])
        except Exception as exc:
            errors.append((kid, f"{type(exc).__name__}: {exc}"))
            continue
        c_path = c_dir / f"{kid}.c"
        b_path = b_dir / f"{kid}.bend"
        c_path.write_text(c_full)
        b_path.write_text(bend_src)
        entry = {
            "id": kid,
            "family": k["family"],
            "subcat": k["subcat"],
            "dtype": k["dtype"],
            "c_path": str(c_path),
            "bend_path": str(b_path),
            "c_loc": len(k["c_src"].splitlines()),
            "bend_loc": len(bend_src.splitlines()),
            "zero_unsafe": ("@unsafe" not in bend_src),
        }
        if "meta" in k:
            entry["meta"] = k["meta"]
        manifest.append(entry)

    if errors:
        print(f"ERROR: {len(errors)} translation failures:", file=sys.stderr)
        for kid, err in errors[:15]:
            print(f"  {kid}: {err}", file=sys.stderr)
        raise SystemExit(1)

    (out_dir / "manifest.json").write_text(json.dumps(manifest, indent=2))
    return manifest


def main() -> int:
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("/tmp/agy_w31_am_corpus")
    manifest = generate_all_1k(out_dir)
    fams: dict[str, int] = {}
    for m in manifest:
        fams[m["family"]] = fams.get(m["family"], 0) + 1
    zero_u = sum(1 for m in manifest if m["zero_unsafe"])
    print(f"Generated {len(manifest)} (C, Bend) pairs into {out_dir} ({zero_u}/{len(manifest)} zero-@unsafe)")
    for f, n in sorted(fams.items()):
        print(f"  {f}: {n}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
