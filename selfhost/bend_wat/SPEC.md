# `bend_wat` Frozen ABI & Linear-Memory Specification (v1)

`selfhost/bend_wat/` is a standalone, hand-written **WebAssembly Text Format (`.wat`)** compiler
for Bend that compiles Bend source directly to `.wasm` binaries (zero Bend/C/Rust/JS compiler
source — only `.wat` assembled 1-to-1 via `selfhost/.assets/bin/wat2wasm --enable-tail-call`).

All modules concatenate inside a single `(module ...)` via `build.py`:
`mem.wat` -> `lex.wat` -> `parse.wat` -> `check.wat` -> `lower.wat` -> `opt.wat` -> `emit.wat` -> `main.wat`.

---

## 1. Exported Compiler ABI (`main.wat`)
- `(memory (export "memory") 256)` — 16 MiB initial linear memory (grows dynamically if needed).
- `(func (export "reset"))` — O(1) reset of all bump arenas for a fresh compile.
- `(func (export "alloc_src") (param $len i32) (result i32))` — returns `$SRC_BASE` (`0x00010000`).
- `(func (export "compile") (param $src_ptr i32) (param $src_len i32) (param $opt_lvl i32) (result i32))`
  - Returns output `.wasm` byte length (`> 0`) on success, or `0` on compile/check error.
  - `opt_lvl`: `0` = `-O0`, `2` = `-O2` (with SIMD128).
- `(func (export "out_ptr") (result i32))` — pointer to emitted `.wasm` bytes (`$OUT_BASE`).
- `(func (export "err_ptr") (result i32))` — pointer to UTF-8 error message (`$ERR_BASE`).
- `(func (export "err_len") (result i32))` — byte length of error message.

---

## 2. Linear-Memory Layout (Fixed Non-Overlapping Regions)
| Region | Base Addr | Size | Purpose |
|---|---:|---:|---|
| Scratch / Globals / Error | `0x0000_0000` | `64 KiB` | Error msg at `0x0000_1000` (max 4 KiB), scratch at `0x0000_2000` |
| `SRC` | `0x0001_0000` | `2 MiB` | Input UTF-8 Bend source (+ optional prelude prefix) |
| `STR_DATA` | `0x0021_0000` | `1 MiB` | Interned UTF-8 string bytes |
| `STR_TAB` | `0x0031_0000` | `512 KiB` | Symbol metadata: `sym_id * 12` -> `(ptr:i32, len:i32, hash:i32)` |
| `STR_HASH` | `0x0039_0000` | `256 KiB` | Open-addressed hash table (`65536` `i32` slots, `0` = empty, `sym_id + 1`) |
| `TOK` | `0x003D_0000` | `2 MiB` | Flat 12-byte tokens: `(kind:i32, val:i32, span:i32)` (`span = (line<<12)|col` or byte off) |
| `AST` | `0x005D_0000` | `4 MiB` | Flat 24-byte AST nodes: `(tag:i32, a:i32, b:i32, c:i32, d:i32, next:i32)` |
| `LIST` | `0x009D_0000` | `1 MiB` | Flat 8-byte cons/list cells `(head:i32, tail:i32)` (index `0` = Nil) |
| `IR` | `0x00AD_0000` | `2 MiB` | Flat 24-byte IR instructions & block/fn descriptors |
| `OUT` | `0x00CD_0000` | `3 MiB+` | Output `.wasm` binary buffer (can grow memory via `memory.grow`) |

---

## 3. Token Kinds (`TOK`, 12 bytes/token: `off + 0: kind`, `+4: val`, `+8: line`)
- `0` `TK_EOF`
- `1` `TK_NL` (newline), `2` `TK_INDENT`, `3` `TK_DEDENT`
- `4` `TK_IDENT` (`val = sym_id`), `5` `TK_U32` (`val = u32`), `6` `TK_NAT` (`val = u32`)
- `7` `TK_F32` (`val = f32 bits`), `8` `TK_CHAR` (`val = unicode codepoint`), `9` `TK_STR` (`val = sym_id`)
- Keywords (`10..39`):
  - `10` `def`, `11` `type`, `12` `match`, `13` `case`, `14` `if`, `15` `else`, `16` `do`
  - `17` `return`, `18` `let`, `19` `import`, `20` `as`, `21` `rewrite`, `22` `with`, `23` `fork`
  - `24` `try`, `25` `assert`, `26` `finally`, `27` `all`, `28` `any`, `29` `lambda`
  - `30` `Set`, `31` `Data`, `32` `Type`, `33` `Empty`, `34` `Unit`, `35` `U32`, `36` `F32`, `37` `Nat`, `38` `Char`, `39` `Array`
- Punctuation / Operators (`40..89`):
  - `40` `(`, `41` `)`, `42` `{`, `43` `}`, `44` `[`, `45` `]`
  - `46` `:`, `47` `,`, `48` `.`, `49` `=`, `50` `->`, `51` `=>`, `52` `<-`
  - `53` `+`, `54` `-`, `55` `*`, `56` `/`, `57` `%`, `58` `&`, `59` `|`, `60` `^`, `61` `~`, `62` `!`
  - `63` `==`, `64` `!=`, `65` `<`, `66` `<=`, `67` `>`, `68` `>=`, `69` `<<`, `70` `>>`
  - `71` `++`, `72` `&&`, `73` `||`, `74` `@`, `75` `;`, `76` `_`, `77` `?`, `78` `===`

---

## 4. AST Node Tags (`AST`, 24 bytes/node: `tag, a, b, c, d, next`)
Index `0` = null/none. Lists use `next` pointer (or `LIST` cells) — `0` terminates list.
- Top-level decls (linked via `next`):
  - `1` `D_DEF`: `a=name_sym`, `b=params_head`, `c=ret_ty`, `d=body_expr`
  - `2` `D_TYPE`: `a=name_sym`, `b=params_head`, `c=ctors_head`, `d=flags` (`bit0=is_data`, `bit1=is_unsafe`)
  - `3` `D_CTOR`: `a=name_sym`, `b=ctor_id`, `c=fields_head`, `d=type_sym`
  - `4` `D_PARAM`: `a=name_sym`, `b=ty_expr`, `c=flags` (`bit0=erased`, `bit1=dup(+)`, `bit2=lin(&)`), `d=0`
  - `5` `D_IMPORT`: `a=path_sym`, `b=alias_sym`, `c=0`, `d=0`
- Expressions:
  - `10` `E_VAR`: `a=sym`
  - `11` `E_U32`: `a=val`
  - `12` `E_NAT`: `a=val`
  - `13` `E_F32`: `a=f32_bits`
  - `14` `E_CHAR`: `a=codepoint`
  - `15` `E_STR`: `a=sym`
  - `16` `E_APP`: `a=fn_expr`, `b=args_head`
  - `17` `E_LAM`: `a=params_head`, `b=body_expr`
  - `18` `E_LET`: `a=pat`, `b=val_expr`, `c=body_expr`, `d=ty_expr`
  - `19` `E_MATCH`: `a=scruts_head`, `b=cases_head`
  - `20` `E_CASE`: `a=pats_head`, `b=body_expr`
  - `21` `E_CTOR`: `a=name_sym`, `b=fields_head`
  - `22` `E_IF`: `a=cond`, `b=then_e`, `c=else_e`
  - `23` `E_BIN`: `a=op_tok`, `b=lhs`, `c=rhs`
  - `24` `E_UN`: `a=op_tok`, `b=operand`
  - `25` `E_ANN`: `a=expr`, `b=ty`
  - `26` `E_ALL`: `a=param`, `b=body_ty`
  - `27` `E_EQ`: `a=lhs`, `b=rhs`
  - `28` `E_LIST`: `a=elems_head`
  - `29` `E_PAIR`: `a=fst`, `b=snd`
  - `30` `E_ARR_NEW`: `a=elems_head`
  - `31` `E_ARR_GET`: `a=arr`, `b=idx`
  - `32` `E_ARR_SET`: `a=arr`, `b=idx`, `c=val`
  - `33` `E_DO`: `a=stmts_head`, `b=monad_ty`
  - `34` `E_STMT`: `a=kind` (`0=expr,1=let,2=bind,3=ret`), `b=pat`, `c=val`
  - `35` `E_REWRITE`: `a=eq_expr`, `b=body`
  - `36` `E_HOLE`: `a=0`
  - `37` `E_UNSAFE`: `a=body`
- Patterns:
  - `50` `P_VAR`: `a=sym`, `b=flags` (`bit1=dup(+)`)
  - `51` `P_WILD`: `a=0`
  - `52` `P_U32`: `a=val`
  - `53` `P_NAT`: `a=val`, `b=succ_pat` (`0` = literal `n`, nonzero = `k+p`)
  - `54` `P_CTOR`: `a=name_sym`, `b=fields_head`
  - `55` `P_PAIR`: `a=fst`, `b=snd`
  - `56` `P_LIST`: `a=elems_head`
  - `57` `P_CHAR`: `a=codepoint`
  - `58` `P_STR`: `a=sym`

---

## 5. Emitted Program Wasm Host ABI (Compatible with `bend5_wasm` & Browser Playground)
Every `.wasm` emitted by `bend_wat` imports:
- `(import "env" "io_write" (func $io_write (param i32 i32)))` — write UTF-8 slice `(ptr, len)` to stdout.
- `(import "env" "io_write_u32" (func $io_write_u32 (param i32)))` — fast numeric print (optional helper).
And exports:
- `(memory (export "memory") 16)` (grows dynamically as needed)
- `(func (export "main") (result i32))` — runs `main` and returns exit code / value (`0` for `IO`).
