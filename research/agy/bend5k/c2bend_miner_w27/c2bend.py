#!/usr/bin/env python3
"""Deterministic, zero-LLM C-subset -> safe Bend (0 @unsafe) translator.

Translates pure C kernels operating on `uint32_t` / `float` / `bool` scalars,
small value `typedef struct` records, and `uint32_t*` / `float*` arrays with
`for` loops, `if`/`else`, ternary `?:`, bitwise/arithmetic ops, and pure helper
functions into valid, upstream-typechecking Bend (`import Base`, `0 @unsafe`).

Also emits a standalone C harness with identical deterministic array
initialization and `U32` checksum output so `gcc-10 -O2`, `gcc-10 -O3 -march=native`,
`bend5k_o2 -O0`, and `bend5k_o2 -O2` can be differential-tested bit-for-bit.
"""
from __future__ import annotations

import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any


# ---------------------------------------------------------------------------
# Lexer
# ---------------------------------------------------------------------------

TOKEN_SPEC = [
    ("COMMENT_LINE", r"//[^\n]*"),
    ("COMMENT_BLK", r"/\*[\s\S]*?\*/"),
    ("PREPROC", r"#[^\n]*"),
    ("WS", r"[ \t\r\n]+"),
    ("FLOAT", r"\d+\.\d+(?:[eE][+-]?\d+)?[fF]?"),
    ("HEX", r"0[xX][0-9a-fA-F]+[uU]?"),
    ("INT", r"\d+[uU]?"),
    ("OP2", r"<<|>>|<=|>=|==|!=|&&|\|\||\+=|-=|\*=|/=|%=|\^=|&=|\|=|\+\+|--"),
    ("OP1", r"[+\-*/%&|^~!<>?:=.,;(){}\[\]]"),
    ("IDENT", r"[A-Za-z_][A-Za-z0-9_]*"),
]
TOKEN_RE = re.compile("|".join(f"(?P<{k}>{v})" for k, v in TOKEN_SPEC))

KEYWORDS = {
    "static", "inline", "const", "typedef", "struct", "for", "if", "else",
    "return", "void", "uint32_t", "float", "bool", "true", "false",
}


@dataclass
class Tok:
    kind: str
    val: str
    pos: int


def lex(src: str) -> tuple[list[Tok], dict[str, str], dict[str, Any]]:
    toks: list[Tok] = []
    defines: dict[str, str] = {}
    meta: dict[str, Any] = {}
    for m in TOKEN_RE.finditer(src):
        k = m.lastgroup
        v = m.group()
        if k == "WS" or k == "COMMENT_BLK":
            continue
        if k == "COMMENT_LINE":
            if "@c2bend" in v:
                body = v.split("@c2bend", 1)[1].strip()
                if body.startswith("arrays:"):
                    arrs = []
                    for item in body[len("arrays:"):].strip().split():
                        parts = item.split(":")
                        arrs.append((parts[0], parts[1], int(parts[2]), int(parts[3]) if len(parts) > 3 else 0))
                    meta["arrays"] = arrs
                elif body.startswith("init:"):
                    meta["init"] = body[len("init:"):].strip()
            continue
        if k == "PREPROC":
            dm = re.match(r"#\s*define\s+([A-Za-z_][A-Za-z0-9_]*)\s+(.+)", v)
            if dm:
                defines[dm.group(1)] = dm.group(2).strip()
            continue
        if k == "IDENT" and v in KEYWORDS:
            toks.append(Tok("KW", v, m.start()))
        elif k in ("OP1", "OP2"):
            toks.append(Tok(v, v, m.start()))
        else:
            toks.append(Tok(k, v, m.start()))
    toks.append(Tok("EOF", "", len(src)))
    return toks, defines, meta


# ---------------------------------------------------------------------------
# AST Nodes
# ---------------------------------------------------------------------------

@dataclass
class StructDef:
    name: str
    fields: list[tuple[str, str]]  # (type, name)


@dataclass
class FuncDef:
    name: str
    ret_type: str
    params: list[tuple[str, str]]  # (type, name)
    body: list[Any]


# Statements
@dataclass
class VarDecl:
    ty: str
    name: str
    init: Any


@dataclass
class Assign:
    target: Any  # Var(name) or Index(arr, idx)
    op: str      # "=", "+=", ...
    val: Any


@dataclass
class ForStmt:
    var: str
    start: Any
    end: Any
    step: Any
    body: list[Any]


@dataclass
class IfStmt:
    cond: Any
    then_body: list[Any]
    else_body: list[Any]


@dataclass
class ReturnStmt:
    val: Any


# Expressions
@dataclass
class IntLit:
    val: int


@dataclass
class FloatLit:
    val: float
    raw: str


@dataclass
class BoolLit:
    val: bool


@dataclass
class Var:
    name: str


@dataclass
class Index:
    arr: str
    idx: Any


@dataclass
class FieldAccess:
    obj: Any
    field: str


@dataclass
class StructLit:
    ty: str
    vals: list[Any]


@dataclass
class Unary:
    op: str
    expr: Any


@dataclass
class Cast:
    ty: str
    expr: Any


@dataclass
class Binary:
    op: str
    left: Any
    right: Any


@dataclass
class Ternary:
    cond: Any
    then_expr: Any
    else_expr: Any


@dataclass
class Call:
    name: str
    args: list[Any]


# ---------------------------------------------------------------------------
# Recursive-Descent Parser
# ---------------------------------------------------------------------------

class Parser:
    def __init__(self, toks: list[Tok], defines: dict[str, str]):
        self.toks = toks
        self.pos = 0
        self.defines = defines
        self.structs: dict[str, StructDef] = {}

    def peek(self, off: int = 0) -> Tok:
        return self.toks[min(self.pos + off, len(self.toks) - 1)]

    def eat(self, kind: str | None = None, val: str | None = None) -> Tok:
        t = self.peek()
        if kind is not None and t.kind != kind:
            raise SyntaxError(f"Expected kind {kind}, got {t} at {t.pos}")
        if val is not None and t.val != val:
            raise SyntaxError(f"Expected {val!r}, got {t} at {t.pos}")
        self.pos += 1
        return t

    def match(self, kind: str, val: str | None = None) -> bool:
        t = self.peek()
        if t.kind == kind and (val is None or t.val == val):
            self.pos += 1
            return True
        return False

    def parse_type(self) -> str:
        while self.peek().kind == "KW" and self.peek().val in ("const", "static", "inline"):
            self.pos += 1
        t = self.peek()
        if t.kind == "KW" and t.val in ("uint32_t", "float", "bool", "void"):
            base = self.eat().val
        elif t.kind == "IDENT" and t.val in self.structs:
            base = self.eat().val
        else:
            raise SyntaxError(f"Expected type, got {t} at {t.pos}")
        if self.match("*"):
            return base + "*"
        return base

    def is_type_start(self) -> bool:
        t = self.peek()
        if t.kind == "KW" and t.val in ("const", "uint32_t", "float", "bool", "void"):
            return True
        if t.kind == "IDENT" and t.val in self.structs:
            return True
        return False

    def parse_program(self) -> tuple[list[StructDef], list[FuncDef]]:
        structs: list[StructDef] = []
        funcs: list[FuncDef] = []
        while self.peek().kind != "EOF":
            if self.peek().kind == "KW" and self.peek().val == "typedef":
                sd = self.parse_typedef_struct()
                self.structs[sd.name] = sd
                structs.append(sd)
            else:
                funcs.append(self.parse_func())
        return structs, funcs

    def parse_typedef_struct(self) -> StructDef:
        self.eat("KW", "typedef")
        self.eat("KW", "struct")
        self.eat("{")
        fields: list[tuple[str, str]] = []
        while self.peek().kind != "}":
            ty = self.parse_type()
            name = self.eat("IDENT").val
            self.eat(";")
            fields.append((ty, name))
        self.eat("}")
        sname = self.eat("IDENT").val
        self.eat(";")
        return StructDef(sname, fields)

    def parse_func(self) -> FuncDef:
        ret_ty = self.parse_type()
        name = self.eat("IDENT").val
        self.eat("(")
        params: list[tuple[str, str]] = []
        if self.peek().kind != ")":
            if self.peek().kind == "KW" and self.peek().val == "void" and self.peek(1).kind == ")":
                self.eat("KW", "void")
            else:
                while True:
                    pty = self.parse_type()
                    pname = self.eat("IDENT").val
                    params.append((pty, pname))
                    if not self.match(","):
                        break
        self.eat(")")
        body = self.parse_block()
        return FuncDef(name, ret_ty, params, body)

    def parse_block(self) -> list[Any]:
        self.eat("{")
        stmts: list[Any] = []
        while self.peek().kind != "}":
            stmts.append(self.parse_stmt())
        self.eat("}")
        return stmts

    def parse_stmt(self) -> Any:
        t = self.peek()
        if t.kind == "KW" and t.val == "for":
            return self.parse_for()
        if t.kind == "KW" and t.val == "if":
            return self.parse_if()
        if t.kind == "KW" and t.val == "return":
            self.eat("KW", "return")
            val = self.parse_expr()
            self.eat(";")
            return ReturnStmt(val)
        if self.is_type_start():
            ty = self.parse_type()
            name = self.eat("IDENT").val
            self.eat("=")
            init = self.parse_expr()
            self.eat(";")
            return VarDecl(ty, name, init)
        # Assignment: ident = ... or ident[idx] = ...
        lhs = self.parse_postfix()
        op = self.eat().val
        if op not in ("=", "+=", "-=", "*=", "/=", "%=", "^=", "&=", "|="):
            raise SyntaxError(f"Expected assignment op, got {op!r}")
        rhs = self.parse_expr()
        self.eat(";")
        return Assign(lhs, op, rhs)

    def parse_for(self) -> ForStmt:
        self.eat("KW", "for")
        self.eat("(")
        if self.is_type_start():
            self.parse_type()
        var = self.eat("IDENT").val
        self.eat("=")
        start = self.parse_expr()
        self.eat(";")
        cond_var = self.eat("IDENT").val
        if cond_var != var:
            raise SyntaxError(f"for cond var {cond_var} != {var}")
        self.eat("<")
        end = self.parse_expr()
        self.eat(";")
        inc_var = self.eat("IDENT").val
        if inc_var != var:
            raise SyntaxError(f"for inc var {inc_var} != {var}")
        if self.match("++"):
            step: Any = IntLit(1)
        elif self.match("+="):
            step = self.parse_expr()
        else:
            raise SyntaxError(f"Unsupported for increment at {self.peek()}")
        self.eat(")")
        body = self.parse_block()
        return ForStmt(var, start, end, step, body)

    def parse_if(self) -> IfStmt:
        self.eat("KW", "if")
        self.eat("(")
        cond = self.parse_expr()
        self.eat(")")
        then_body = self.parse_block() if self.peek().kind == "{" else [self.parse_stmt()]
        else_body: list[Any] = []
        if self.match("KW", "else"):
            if self.peek().kind == "KW" and self.peek().val == "if":
                else_body = [self.parse_if()]
            elif self.peek().kind == "{":
                else_body = self.parse_block()
            else:
                else_body = [self.parse_stmt()]
        return IfStmt(cond, then_body, else_body)

    def parse_expr(self) -> Any:
        return self.parse_ternary()

    def parse_ternary(self) -> Any:
        c = self.parse_or()
        if self.match("?"):
            t = self.parse_expr()
            self.eat(":")
            f = self.parse_ternary()
            return Ternary(c, t, f)
        return c

    def parse_bin(self, next_fn, ops: tuple[str, ...]) -> Any:
        e = next_fn()
        while self.peek().kind in ops:
            op = self.eat().val
            r = next_fn()
            e = Binary(op, e, r)
        return e

    def parse_or(self) -> Any:
        return self.parse_bin(self.parse_and, ("||",))

    def parse_and(self) -> Any:
        return self.parse_bin(self.parse_bitor, ("&&",))

    def parse_bitor(self) -> Any:
        return self.parse_bin(self.parse_bitxor, ("|",))

    def parse_bitxor(self) -> Any:
        return self.parse_bin(self.parse_bitand, ("^",))

    def parse_bitand(self) -> Any:
        return self.parse_bin(self.parse_eq, ("&",))

    def parse_eq(self) -> Any:
        return self.parse_bin(self.parse_rel, ("==", "!="))

    def parse_rel(self) -> Any:
        return self.parse_bin(self.parse_shift, ("<", "<=", ">", ">="))

    def parse_shift(self) -> Any:
        return self.parse_bin(self.parse_add, ("<<", ">>"))

    def parse_add(self) -> Any:
        return self.parse_bin(self.parse_mul, ("+", "-"))

    def parse_mul(self) -> Any:
        return self.parse_bin(self.parse_unary, ("*", "/", "%"))

    def parse_unary(self) -> Any:
        t = self.peek()
        if t.kind in ("~", "!", "-"):
            op = self.eat().val
            return Unary(op, self.parse_unary())
        if t.kind == "(" and self.peek(1).kind == "KW" and self.peek(1).val in ("uint32_t", "float"):
            self.eat("(")
            ty = self.eat("KW").val
            self.eat(")")
            return Cast(ty, self.parse_unary())
        if t.kind == "(" and self.peek(1).kind == "IDENT" and self.peek(1).val in self.structs and self.peek(2).kind == ")" and self.peek(3).kind == "{":
            self.eat("(")
            ty = self.eat("IDENT").val
            self.eat(")")
            self.eat("{")
            vals = []
            while self.peek().kind != "}":
                vals.append(self.parse_expr())
                if not self.match(","):
                    break
            self.eat("}")
            return StructLit(ty, vals)
        return self.parse_postfix()

    def parse_postfix(self) -> Any:
        e = self.parse_primary()
        while True:
            if self.match("["):
                idx = self.parse_expr()
                self.eat("]")
                if not isinstance(e, Var):
                    raise SyntaxError("Only direct array var indexing supported")
                e = Index(e.name, idx)
            elif self.match("."):
                fld = self.eat("IDENT").val
                e = FieldAccess(e, fld)
            else:
                break
        return e

    def parse_primary(self) -> Any:
        t = self.peek()
        if t.kind == "INT":
            self.pos += 1
            return IntLit(int(t.val.rstrip("uU"), 10))
        if t.kind == "HEX":
            self.pos += 1
            return IntLit(int(t.val.rstrip("uU"), 16))
        if t.kind == "FLOAT":
            self.pos += 1
            raw = t.val.rstrip("fF")
            return FloatLit(float(raw), raw)
        if t.kind == "KW" and t.val in ("true", "false"):
            self.pos += 1
            return BoolLit(t.val == "true")
        if t.kind == "(":
            self.eat("(")
            e = self.parse_expr()
            self.eat(")")
            return e
        if t.kind == "IDENT":
            name = self.eat("IDENT").val
            if self.match("("):
                args = []
                if self.peek().kind != ")":
                    while True:
                        args.append(self.parse_expr())
                        if not self.match(","):
                            break
                self.eat(")")
                return Call(name, args)
            if name in self.defines:
                dv = self.defines[name].strip()
                if re.fullmatch(r"0[xX][0-9a-fA-F]+[uU]?", dv):
                    return IntLit(int(dv.rstrip("uU"), 16))
                if re.fullmatch(r"\d+[uU]?", dv):
                    return IntLit(int(dv.rstrip("uU"), 10))
                if re.fullmatch(r"\d+\.\d+[fF]?", dv):
                    raw = dv.rstrip("fF")
                    return FloatLit(float(raw), raw)
            return Var(name)
        raise SyntaxError(f"Unexpected token {t} at {t.pos}")


# ---------------------------------------------------------------------------
# Bend Code Generator (CPS / Linear Array Threading, 0 @unsafe)
# ---------------------------------------------------------------------------

def c_to_bend_type(ty: str) -> str:
    if ty == "uint32_t":
        return "U32"
    if ty == "float":
        return "F32"
    if ty == "bool":
        return "Bool"
    if ty == "uint32_t*":
        return "Array<U32>"
    if ty == "float*":
        return "Array<F32>"
    return ty  # struct name


def is_array_type(ty: str) -> bool:
    return ty.endswith("*")


def arr_elem_c_type(ty: str) -> str:
    return ty[:-1]


def param_decl(name: str, ty: str) -> str:
    bty = c_to_bend_type(ty)
    if is_array_type(ty):
        return f"{name}: {bty}"
    return f"+{name}: {bty}"


def collect_vars_expr(e: Any, out: set[str]) -> None:
    if isinstance(e, Var):
        out.add(e.name)
    elif isinstance(e, Index):
        out.add(e.arr)
        collect_vars_expr(e.idx, out)
    elif isinstance(e, FieldAccess):
        collect_vars_expr(e.obj, out)
    elif isinstance(e, StructLit):
        for v in e.vals:
            collect_vars_expr(v, out)
    elif isinstance(e, (Unary, Cast)):
        collect_vars_expr(e.expr, out)
    elif isinstance(e, Binary):
        collect_vars_expr(e.left, out)
        collect_vars_expr(e.right, out)
    elif isinstance(e, Ternary):
        collect_vars_expr(e.cond, out)
        collect_vars_expr(e.then_expr, out)
        collect_vars_expr(e.else_expr, out)
    elif isinstance(e, Call):
        for a in e.args:
            collect_vars_expr(a, out)


def collect_vars_stmts(stmts: list[Any], reads: set[str], writes: set[str]) -> None:
    for s in stmts:
        if isinstance(s, VarDecl):
            collect_vars_expr(s.init, reads)
            writes.add(s.name)
        elif isinstance(s, Assign):
            collect_vars_expr(s.val, reads)
            if isinstance(s.target, Var):
                if s.op != "=":
                    reads.add(s.target.name)
                writes.add(s.target.name)
            elif isinstance(s.target, Index):
                reads.add(s.target.arr)
                collect_vars_expr(s.target.idx, reads)
                writes.add(s.target.arr)
        elif isinstance(s, ForStmt):
            collect_vars_expr(s.start, reads)
            collect_vars_expr(s.end, reads)
            collect_vars_expr(s.step, reads)
            br: set[str] = set()
            bw: set[str] = set()
            collect_vars_stmts(s.body, br, bw)
            br.discard(s.var)
            bw.discard(s.var)
            reads |= br
            writes |= bw
        elif isinstance(s, IfStmt):
            collect_vars_expr(s.cond, reads)
            collect_vars_stmts(s.then_body, reads, writes)
            collect_vars_stmts(s.else_body, reads, writes)
        elif isinstance(s, ReturnStmt):
            collect_vars_expr(s.val, reads)


class BendEmitter:
    def __init__(self, structs: list[StructDef], funcs: list[FuncDef], meta: dict[str, Any]):
        self.structs = {s.name: s for s in structs}
        self.funcs = {f.name: f for f in funcs}
        self.func_order = funcs
        self.meta = meta
        self.type_defs: list[str] = []
        self.fn_defs: list[str] = []
        self.uid = 0
        self.st_cache: dict[tuple[tuple[str, str], ...], str] = {}

        for s in structs:
            flds = ", ".join(f"+{fn}: {c_to_bend_type(ft)}" for ft, fn in s.fields)
            self.type_defs.append(f"type {s.name} is Data:\n  {s.name}{{{flds}}}")

    def fresh(self, prefix: str) -> str:
        self.uid += 1
        return f"{prefix}_{self.uid}"

    def get_state_type(self, items: list[tuple[str, str]]) -> str:
        """items: list of (var_name, c_type) -> returns state type name."""
        sig = tuple((f"f{i}", ty) for i, (_, ty) in enumerate(items))
        if sig in self.st_cache:
            return self.st_cache[sig]
        tname = self.fresh("St")
        flds = ", ".join(
            f"f{i}: {c_to_bend_type(ty)}" if is_array_type(ty) else f"+f{i}: {c_to_bend_type(ty)}"
            for i, (_, ty) in enumerate(items)
        )
        self.type_defs.append(f"type {tname} is Type:\n  {tname}{{{flds}}}")
        self.st_cache[sig] = tname
        return tname

    def infer_type(self, e: Any, env: dict[str, tuple[str, str]]) -> str:
        if isinstance(e, IntLit):
            return "uint32_t"
        if isinstance(e, FloatLit):
            return "float"
        if isinstance(e, BoolLit):
            return "bool"
        if isinstance(e, Var):
            return env[e.name][0]
        if isinstance(e, Index):
            return arr_elem_c_type(env[e.arr][0])
        if isinstance(e, FieldAccess):
            sty = self.infer_type(e.obj, env)
            for ft, fn in self.structs[sty].fields:
                if fn == e.field:
                    return ft
            raise KeyError(f"No field {e.field} in {sty}")
        if isinstance(e, StructLit):
            return e.ty
        if isinstance(e, Cast):
            return e.ty
        if isinstance(e, Unary):
            if e.op == "!":
                return "bool"
            return self.infer_type(e.expr, env)
        if isinstance(e, Binary):
            if e.op in ("==", "!=", "<", "<=", ">", ">=", "&&", "||"):
                return "bool"
            return self.infer_type(e.left, env)
        if isinstance(e, Ternary):
            return self.infer_type(e.then_expr, env)
        if isinstance(e, Call):
            intr = {
                "f32_bits": "uint32_t",
                "u32_min": "uint32_t", "u32_max": "uint32_t",
                "u32_popcnt": "uint32_t", "u32_ctz": "uint32_t",
                "bool_to_u32": "uint32_t",
                "f32_min": "float", "f32_max": "float",
                "fabsf": "float", "sqrtf": "float",
            }
            if e.name in intr:
                return intr[e.name]
            return self.funcs[e.name].ret_type
        raise TypeError(f"Cannot infer type of {e}")

    def emit_expr(
        self,
        e: Any,
        env: dict[str, tuple[str, str]],
        lines: list[str],
        cont_ctx: list[Any],
    ) -> tuple[str, str, dict[str, tuple[str, str]]]:
        """Lower expression `e` that contains NO array reads (array reads are hoisted beforehand).
        Returns (bend_expr_str, c_type, env).
        """
        if isinstance(e, IntLit):
            return str(e.val & 0xFFFFFFFF), "uint32_t", env
        if isinstance(e, FloatLit):
            return e.raw, "float", env
        if isinstance(e, BoolLit):
            return ("True{}" if e.val else "False{}"), "bool", env
        if isinstance(e, Var):
            ty, bname = env[e.name]
            return bname, ty, env
        if isinstance(e, StructLit):
            args = []
            for v in e.vals:
                bs, _, env = self.emit_expr(v, env, lines, cont_ctx)
                args.append(bs)
            return f"{e.ty}{{{', '.join(args)}}}", e.ty, env
        if isinstance(e, FieldAccess):
            # Struct field access requires destructuring a parameter -> tiny accessor helper!
            obj_s, sty, env = self.emit_expr(e.obj, env, lines, cont_ctx)
            sd = self.structs[sty]
            acc_fn = self.fresh(f"get_{sty}_{e.field}")
            pat = ", ".join(f"+f_{fn}" for _, fn in sd.fields)
            ft = next(ft for ft, fn in sd.fields if fn == e.field)
            self.fn_defs.append(
                f"def {acc_fn}(s: {sty}) -> {c_to_bend_type(ft)}:\n"
                f"  {sty}{{{pat}}} = s\n"
                f"  f_{e.field}"
            )
            return f"{acc_fn}({obj_s})", ft, env
        if isinstance(e, Cast):
            bs, src_ty, env = self.emit_expr(e.expr, env, lines, cont_ctx)
            if e.ty == "float" and src_ty == "uint32_t":
                return f"U32.to_f32({bs})", "float", env
            if e.ty == "uint32_t" and src_ty == "float":
                return f"F32.to_u32({bs})", "uint32_t", env
            return bs, e.ty, env
        if isinstance(e, Unary):
            bs, ty, env = self.emit_expr(e.expr, env, lines, cont_ctx)
            if e.op == "~":
                return f"U32.not({bs})", "uint32_t", env
            if e.op == "!":
                return f"Bool.not({bs})", "bool", env
            if e.op == "-":
                if ty == "float":
                    return f"F32.neg({bs})", "float", env
                return f"U32.sub(0, {bs})", "uint32_t", env
            raise ValueError(f"Unsupported unary {e.op}")
        if isinstance(e, Binary):
            ls, lty, env = self.emit_expr(e.left, env, lines, cont_ctx)
            rs, rty, env = self.emit_expr(e.right, env, lines, cont_ctx)
            if e.op == "&&":
                return f"Bool.and({ls}, {rs})", "bool", env
            if e.op == "||":
                return f"Bool.or({ls}, {rs})", "bool", env
            if lty == "float":
                fmap = {
                    "+": ("F32.add", "float"), "-": ("F32.sub", "float"),
                    "*": ("F32.mul", "float"), "/": ("F32.div", "float"),
                    "==": ("F32.is_eq", "bool"), "!=": ("F32.is_ne", "bool"),
                    "<": ("F32.is_lt", "bool"), "<=": ("F32.is_le", "bool"),
                    ">": ("F32.is_gt", "bool"), ">=": ("F32.is_ge", "bool"),
                }
                fn, rt = fmap[e.op]
                return f"{fn}({ls}, {rs})", rt, env
            # uint32_t
            if e.op in ("<<", ">>"):
                fn = "U32.shln" if e.op == "<<" else "U32.shrn"
                if isinstance(e.right, IntLit):
                    return f"{fn}({ls}, {e.right.val & 31}n)", "uint32_t", env
                return f"{fn}({ls}, U32.to_nat(U32.and({rs}, 31)))", "uint32_t", env
            umap = {
                "+": ("U32.add", "uint32_t"), "-": ("U32.sub", "uint32_t"),
                "*": ("U32.mul", "uint32_t"), "/": ("U32.div", "uint32_t"),
                "%": ("U32.mod", "uint32_t"),
                "&": ("U32.and", "uint32_t"), "|": ("U32.or", "uint32_t"),
                "^": ("U32.xor", "uint32_t"),
                "==": ("U32.is_eq", "bool"), "!=": ("U32.is_ne", "bool"),
                "<": ("U32.is_lt", "bool"), "<=": ("U32.is_le", "bool"),
                ">": ("U32.is_gt", "bool"), ">=": ("U32.is_ge", "bool"),
            }
            fn, rt = umap[e.op]
            return f"{fn}({ls}, {rs})", rt, env
        if isinstance(e, Ternary):
            cs, _, env = self.emit_expr(e.cond, env, lines, cont_ctx)
            # Emit a small helper for `match c: case True{}: t case False{}: f`
            # Collect free vars in then_expr and else_expr
            fvs: set[str] = set()
            collect_vars_expr(e.then_expr, fvs)
            collect_vars_expr(e.else_expr, fvs)
            ordered = sorted(v for v in fvs if v in env)
            sub_env = {v: (env[v][0], f"p_{v}") for v in ordered}
            t_lines: list[str] = []
            f_lines: list[str] = []
            ts, tty, _ = self.emit_expr(e.then_expr, sub_env, t_lines, cont_ctx)
            fs, _, _ = self.emit_expr(e.else_expr, sub_env, f_lines, cont_ctx)
            hname = self.fresh("tern")
            pdecl = ", ".join([param_decl(f"p_{v}", env[v][0]) for v in ordered] + ["+c: Bool"])
            body = [
                f"def {hname}({pdecl}) -> {c_to_bend_type(tty)}:",
                "  match c:",
                "    case True{}:",
                *[f"      {ln}" for ln in t_lines],
                f"      {ts}",
                "    case False{}:",
                *[f"      {ln}" for ln in f_lines],
                f"      {fs}",
            ]
            self.fn_defs.append("\n".join(body))
            call_args = ", ".join([env[v][1] for v in ordered] + [cs])
            return f"{hname}({call_args})", tty, env
        if isinstance(e, Call):
            bargs = []
            for a in e.args:
                bs, _, env = self.emit_expr(a, env, lines, cont_ctx)
                bargs.append(bs)
            intr_map = {
                "f32_bits": ("F32.bits", "uint32_t"),
                "u32_min": ("U32.min", "uint32_t"),
                "u32_max": ("U32.max", "uint32_t"),
                "f32_min": ("F32.min", "float"),
                "f32_max": ("F32.max", "float"),
                "fabsf": ("F32.abs", "float"),
                "sqrtf": ("F32.sqrt", "float"),
                "bool_to_u32": ("Bool.to_u32", "uint32_t"),
            }
            if e.name == "u32_popcnt":
                return f"U32.from_nat(U32.popcount({bargs[0]}))", "uint32_t", env
            if e.name == "u32_ctz":
                return f"U32.from_nat(U32.ctz({bargs[0]}))", "uint32_t", env
            if e.name in intr_map:
                fn, rt = intr_map[e.name]
                return f"{fn}({', '.join(bargs)})", rt, env
            fdef = self.funcs[e.name]
            return f"fn_{e.name}({', '.join(bargs)})", fdef.ret_type, env
        raise TypeError(f"Unsupported expr {e}")

    def hoist_array_reads(self, e: Any, hoisted: list[tuple[str, str, Any]]) -> Any:
        """Replace every Index(arr, idx) in `e` with a fresh temp Var, recording (tmp_name, arr, idx_hoisted) in eval order."""
        if isinstance(e, Index):
            idx_h = self.hoist_array_reads(e.idx, hoisted)
            tname = self.fresh("rd")
            hoisted.append((tname, e.arr, idx_h))
            return Var(tname)
        if isinstance(e, FieldAccess):
            return FieldAccess(self.hoist_array_reads(e.obj, hoisted), e.field)
        if isinstance(e, StructLit):
            return StructLit(e.ty, [self.hoist_array_reads(v, hoisted) for v in e.vals])
        if isinstance(e, Unary):
            return Unary(e.op, self.hoist_array_reads(e.expr, hoisted))
        if isinstance(e, Cast):
            return Cast(e.ty, self.hoist_array_reads(e.expr, hoisted))
        if isinstance(e, Binary):
            return Binary(e.op, self.hoist_array_reads(e.left, hoisted), self.hoist_array_reads(e.right, hoisted))
        if isinstance(e, Ternary):
            return Ternary(
                self.hoist_array_reads(e.cond, hoisted),
                self.hoist_array_reads(e.then_expr, hoisted),
                self.hoist_array_reads(e.else_expr, hoisted),
            )
        if isinstance(e, Call):
            return Call(e.name, [self.hoist_array_reads(a, hoisted) for a in e.args])
        return e

    def compile_stmts(
        self,
        stmts: list[Any],
        env: dict[str, tuple[str, str]],
        ret_kind: tuple[str, Any],  # ("expr", c_ret_ty) or ("state", [(vname, c_ty), ...], st_tname)
    ) -> list[str]:
        """Compile a list of statements into Bend lines ending with a return expression of `ret_kind`."""
        lines: list[str] = []
        if not stmts:
            lines.append(self.emit_return_tail(env, ret_kind))
            return lines

        s = stmts[0]
        rest = stmts[1:]

        # Hoist any array reads in the current statement into CPS Array.get continuations
        hoisted: list[tuple[str, str, Any]] = []
        if isinstance(s, VarDecl):
            s2: Any = VarDecl(s.ty, s.name, self.hoist_array_reads(s.init, hoisted))
        elif isinstance(s, Assign):
            if isinstance(s.target, Index):
                if s.op != "=":
                    # RMW: a[idx] op= val -> desugar BEFORE hoisting reads!
                    t_idx = self.fresh("idx")
                    t_old = self.fresh("old")
                    bin_op = s.op[:-1]
                    elem_ty = arr_elem_c_type(env[s.target.arr][0])
                    syn = [
                        VarDecl("uint32_t", t_idx, s.target.idx),
                        VarDecl(elem_ty, t_old, Index(s.target.arr, Var(t_idx))),
                        Assign(Index(s.target.arr, Var(t_idx)), "=", Binary(bin_op, Var(t_old), s.val)),
                    ]
                    return self.compile_stmts(syn + rest, env, ret_kind)
                idx_h = self.hoist_array_reads(s.target.idx, hoisted)
                val_h = self.hoist_array_reads(s.val, hoisted)
                s2 = Assign(Index(s.target.arr, idx_h), "=", val_h)
            else:
                val_h = self.hoist_array_reads(s.val, hoisted)
                s2 = Assign(s.target, s.op, val_h)
        elif isinstance(s, ReturnStmt):
            s2 = ReturnStmt(self.hoist_array_reads(s.val, hoisted))
        elif isinstance(s, IfStmt):
            c_h = self.hoist_array_reads(s.cond, hoisted)
            s2 = IfStmt(c_h, s.then_body, s.else_body)
        elif isinstance(s, ForStmt):
            st_h = self.hoist_array_reads(s.start, hoisted)
            en_h = self.hoist_array_reads(s.end, hoisted)
            sp_h = self.hoist_array_reads(s.step, hoisted)
            s2 = ForStmt(s.var, st_h, en_h, sp_h, s.body)
        else:
            raise TypeError(f"Unsupported stmt {s}")

        if hoisted:
            return self.emit_hoisted_reads(hoisted, [s2] + rest, env, ret_kind)

        # Now `s2` has NO top-level array reads!
        if isinstance(s2, VarDecl):
            bs, ty, env = self.emit_expr(s2.init, env, lines, [])
            bname = self.fresh(f"v_{s2.name}")
            prefix = "" if is_array_type(ty) else "+"
            lines.append(f"{prefix}{bname}: {c_to_bend_type(ty)} = {bs}")
            env2 = dict(env)
            env2[s2.name] = (ty, bname)
            lines.extend(self.compile_stmts(rest, env2, ret_kind))
            return lines

        if isinstance(s2, Assign):
            if isinstance(s2.target, Var):
                rhs_expr = s2.val if s2.op == "=" else Binary(s2.op[:-1], Var(s2.target.name), s2.val)
                bs, ty, env = self.emit_expr(rhs_expr, env, lines, [])
                bname = self.fresh(f"v_{s2.target.name}")
                prefix = "" if is_array_type(ty) else "+"
                lines.append(f"{prefix}{bname}: {c_to_bend_type(ty)} = {bs}")
                env2 = dict(env)
                env2[s2.target.name] = (ty, bname)
                lines.extend(self.compile_stmts(rest, env2, ret_kind))
                return lines
            elif isinstance(s2.target, Index):
                arr_name = s2.target.arr
                arr_ty, arr_bname = env[arr_name]
                elem_bty = c_to_bend_type(arr_elem_c_type(arr_ty))
                idx_s, _, env = self.emit_expr(s2.target.idx, env, lines, [])
                val_s, _, env = self.emit_expr(s2.val, env, lines, [])
                new_arr = self.fresh(f"a_{arr_name}")
                lines.append(f"{new_arr}: {c_to_bend_type(arr_ty)} = Array.set({elem_bty}, {arr_bname}, {idx_s}, {val_s})")
                env2 = dict(env)
                env2[arr_name] = (arr_ty, new_arr)
                lines.extend(self.compile_stmts(rest, env2, ret_kind))
                return lines

        if isinstance(s2, ReturnStmt):
            bs, _, env = self.emit_expr(s2.val, env, lines, [])
            lines.append(bs)
            return lines

        if isinstance(s2, IfStmt):
            return self.compile_if(s2, rest, env, ret_kind)

        if isinstance(s2, ForStmt):
            return self.compile_for(s2, rest, env, ret_kind)

        raise TypeError(f"Unhandled stmt {s2}")

    def ret_bend_type(self, ret_kind: tuple[str, Any]) -> str:
        if ret_kind[0] == "expr":
            return c_to_bend_type(ret_kind[1])
        return ret_kind[2]

    def emit_return_tail(self, env: dict[str, tuple[str, str]], ret_kind: tuple[str, Any]) -> str:
        if ret_kind[0] == "state":
            items, st_tname = ret_kind[1], ret_kind[2]
            if st_tname == "__SINGLE__":
                return env[items[0][0]][1]
            args = ", ".join(env[v][1] for v, _ in items)
            return f"{st_tname}{{{args}}}"
        raise RuntimeError("Missing return statement in function")

    def live_vars_for_rest(self, rest: list[Any], env: dict[str, tuple[str, str]], ret_kind: tuple[str, Any]) -> list[str]:
        reads: set[str] = set()
        writes: set[str] = set()
        collect_vars_stmts(rest, reads, writes)
        if ret_kind[0] == "state":
            for v, _ in ret_kind[1]:
                reads.add(v)
        # Keep only vars currently in env (arrays always kept if live)
        return sorted(v for v in reads if v in env)

    def emit_hoisted_reads(
        self,
        hoisted: list[tuple[str, str, Any]],
        stmts_after: list[Any],
        env: dict[str, tuple[str, str]],
        ret_kind: tuple[str, Any],
    ) -> list[str]:
        """Pop the first hoisted read `(tname, arr, idx_expr)`, call Array.get, and continue in a CPS helper."""
        tname, arr, idx_expr = hoisted[0]
        rem_hoisted = hoisted[1:]
        arr_ty, arr_bname = env[arr]
        elem_ty = arr_elem_c_type(arr_ty)
        elem_bty = c_to_bend_type(elem_ty)

        lines: list[str] = []
        idx_s, _, env = self.emit_expr(idx_expr, env, lines, [])

        # Determine which vars from `env` are needed in `rem_hoisted` + `stmts_after` + `ret_kind`
        needed: set[str] = set()
        for _, ra, ridx in rem_hoisted:
            needed.add(ra)
            collect_vars_expr(ridx, needed)
        wr: set[str] = set()
        collect_vars_stmts(stmts_after, needed, wr)
        if ret_kind[0] == "state":
            for v, _ in ret_kind[1]:
                needed.add(v)
        # Exclude `arr` because `arr` comes back from the pair `r: Array<T> & T`!
        pass_vars = sorted(v for v in needed if v in env and v != arr)

        kname = self.fresh("rd_k")
        k_params = [param_decl(f"p_{v}", env[v][0]) for v in pass_vars]
        k_params.append(f"r: {c_to_bend_type(arr_ty)} & {elem_bty}")
        k_env = {v: (env[v][0], f"p_{v}") for v in pass_vars}
        new_arr_b = self.fresh(f"a_{arr}")
        k_env[arr] = (arr_ty, new_arr_b)
        k_env[tname] = (elem_ty, f"v_{tname}")

        if rem_hoisted:
            k_body = self.emit_hoisted_reads(rem_hoisted, stmts_after, k_env, ret_kind)
        else:
            k_body = self.compile_stmts(stmts_after, k_env, ret_kind)

        ret_bty = self.ret_bend_type(ret_kind)
        self.fn_defs.append(
            f"def {kname}({', '.join(k_params)}) -> {ret_bty}:\n"
            f"  ({new_arr_b}, +v_{tname}) = r\n"
            + "\n".join(f"  {ln}" for ln in k_body)
        )

        call_args = [env[v][1] for v in pass_vars] + [f"Array.get({elem_bty}, {arr_bname}, {idx_s})"]
        lines.append(f"{kname}({', '.join(call_args)})")
        return lines

    def compile_if(
        self,
        stmt: IfStmt,
        rest: list[Any],
        env: dict[str, tuple[str, str]],
        ret_kind: tuple[str, Any],
    ) -> list[str]:
        lines: list[str] = []
        cs, _, env = self.emit_expr(stmt.cond, env, lines, [])

        # If `rest` is empty, tail-call directly into `if_k` returning `ret_kind`!
        if not rest:
            needed: set[str] = set()
            wr: set[str] = set()
            collect_vars_stmts(stmt.then_body, needed, wr)
            collect_vars_stmts(stmt.else_body, needed, wr)
            if ret_kind[0] == "state":
                for v, _ in ret_kind[1]:
                    needed.add(v)
            pass_vars = sorted(v for v in needed if v in env)
            if_fn = self.fresh("if_tail")
            pdecl = ", ".join([param_decl(f"p_{v}", env[v][0]) for v in pass_vars] + ["+c: Bool"])
            sub_env = {v: (env[v][0], f"p_{v}") for v in pass_vars}
            t_body = self.compile_stmts(stmt.then_body, dict(sub_env), ret_kind)
            e_body = self.compile_stmts(stmt.else_body, dict(sub_env), ret_kind)
            ret_bty = self.ret_bend_type(ret_kind)
            self.fn_defs.append(
                f"def {if_fn}({pdecl}) -> {ret_bty}:\n"
                f"  match c:\n"
                f"    case True{{}}:\n" + "\n".join(f"      {ln}" for ln in t_body) + "\n"
                f"    case False{{}}:\n" + "\n".join(f"      {ln}" for ln in e_body)
            )
            call_args = ", ".join([env[v][1] for v in pass_vars] + [cs])
            lines.append(f"{if_fn}({call_args})")
            return lines

        # Non-tail `if`: find which existing vars in `env` are modified in either branch AND live in `rest`
        tr: set[str] = set()
        tw: set[str] = set()
        collect_vars_stmts(stmt.then_body, tr, tw)
        collect_vars_stmts(stmt.else_body, tr, tw)
        live_after = set(self.live_vars_for_rest(rest, env, ret_kind))
        # Any array used in either branch must be returned if live after (linear!)
        out_vars = sorted(v for v in env if (v in tw or (is_array_type(env[v][0]) and v in tr)) and v in live_after)
        if not out_vars:
            # Pure no-op if nothing live is modified
            return self.compile_stmts(rest, env, ret_kind)

        in_vars = sorted(v for v in (tr | set(out_vars)) if v in env)
        out_items = [(v, env[v][0]) for v in out_vars]
        if len(out_items) == 1:
            st_tname = "__SINGLE__"
            st_bty = c_to_bend_type(out_items[0][1])
        else:
            st_tname = self.get_state_type(out_items)
            st_bty = st_tname
        if_ret_kind = ("state", out_items, st_tname)

        if_fn = self.fresh("if_br")
        pdecl = ", ".join([param_decl(f"p_{v}", env[v][0]) for v in in_vars] + ["+c: Bool"])
        sub_env = {v: (env[v][0], f"p_{v}") for v in in_vars}
        t_body = self.compile_stmts(stmt.then_body, dict(sub_env), if_ret_kind)
        e_body = self.compile_stmts(stmt.else_body, dict(sub_env), if_ret_kind)
        self.fn_defs.append(
            f"def {if_fn}({pdecl}) -> {st_bty}:\n"
            f"  match c:\n"
            f"    case True{{}}:\n" + "\n".join(f"      {ln}" for ln in t_body) + "\n"
            f"    case False{{}}:\n" + "\n".join(f"      {ln}" for ln in e_body)
        )

        # Now continue with `rest`
        if len(out_items) == 1:
            ov, oty = out_items[0]
            bname = self.fresh(f"v_{ov}")
            prefix = "" if is_array_type(oty) else "+"
            call_args = ", ".join([env[v][1] for v in in_vars] + [cs])
            lines.append(f"{prefix}{bname}: {st_bty} = {if_fn}({call_args})")
            env2 = dict(env)
            env2[ov] = (oty, bname)
            lines.extend(self.compile_stmts(rest, env2, ret_kind))
            return lines

        # Multiple out_vars -> pass St to continuation to unpack on param
        pass_other = sorted(v for v in live_after if v in env and v not in set(out_vars))
        kname = self.fresh("after_if")
        k_params = [param_decl(f"p_{v}", env[v][0]) for v in pass_other] + [f"st: {st_tname}"]
        k_env = {v: (env[v][0], f"p_{v}") for v in pass_other}
        pat_parts = []
        for i, (ov, oty) in enumerate(out_items):
            bn = self.fresh(f"v_{ov}")
            pat_parts.append(bn if is_array_type(oty) else f"+{bn}")
            k_env[ov] = (oty, bn)
        k_body = self.compile_stmts(rest, k_env, ret_kind)
        ret_bty = self.ret_bend_type(ret_kind)
        self.fn_defs.append(
            f"def {kname}({', '.join(k_params)}) -> {ret_bty}:\n"
            f"  {st_tname}{{{', '.join(pat_parts)}}} = st\n"
            + "\n".join(f"  {ln}" for ln in k_body)
        )
        call_args = ", ".join([env[v][1] for v in in_vars] + [cs])
        k_args = ", ".join([env[v][1] for v in pass_other] + [f"{if_fn}({call_args})"])
        lines.append(f"{kname}({k_args})")
        return lines

    def compile_for(
        self,
        stmt: ForStmt,
        rest: list[Any],
        env: dict[str, tuple[str, str]],
        ret_kind: tuple[str, Any],
    ) -> list[str]:
        lines: list[str] = []
        start_s, _, env = self.emit_expr(stmt.start, env, lines, [])
        end_s, _, env = self.emit_expr(stmt.end, env, lines, [])
        step_s, _, env = self.emit_expr(stmt.step, env, lines, [])

        # Compute trip count as Nat
        if isinstance(stmt.start, IntLit) and isinstance(stmt.end, IntLit) and isinstance(stmt.step, IntLit):
            trips = max(0, (stmt.end.val - stmt.start.val + stmt.step.val - 1) // stmt.step.val)
            rem_s = f"{trips}n"
        elif isinstance(stmt.step, IntLit) and stmt.step.val == 1:
            # Guarded runtime trip count: if end > start then end - start else 0
            # (emit tiny helper for U32.is_gt(end, start))
            tc_fn = self.fresh("trips")
            self.fn_defs.append(
                f"def {tc_fn}(+s: U32, +e: U32, +c: Bool) -> Nat:\n"
                f"  match c:\n"
                f"    case True{{}}:\n"
                f"      U32.to_nat(U32.sub(e, s))\n"
                f"    case False{{}}:\n"
                f"      0n"
            )
            rem_s = f"{tc_fn}({start_s}, {end_s}, U32.is_gt({end_s}, {start_s}))"
        else:
            tc_fn = self.fresh("trips_step")
            self.fn_defs.append(
                f"def {tc_fn}(+s: U32, +e: U32, +st: U32, +c: Bool) -> Nat:\n"
                f"  match c:\n"
                f"    case True{{}}:\n"
                f"      U32.to_nat(U32.div(U32.add(U32.sub(e, s), U32.sub(st, 1)), st))\n"
                f"    case False{{}}:\n"
                f"      0n"
            )
            rem_s = f"{tc_fn}({start_s}, {end_s}, {step_s}, U32.is_gt({end_s}, {start_s}))"

        # Classify loop-carried state vs read-only scalar captures
        br: set[str] = set()
        bw: set[str] = set()
        collect_vars_stmts(stmt.body, br, bw)
        br.discard(stmt.var)
        bw.discard(stmt.var)

        # Arrays referenced in body are ALWAYS loop-carried (linear!), plus any written outer scalars
        state_vars = sorted(v for v in env if v in bw or (is_array_type(env[v][0]) and v in br))
        ro_vars = sorted(v for v in br if v in env and v not in set(state_vars) and not is_array_type(env[v][0]))

        state_items = [(v, env[v][0]) for v in state_vars]
        if len(state_items) == 1:
            st_tname = "__SINGLE__"
            st_bty = c_to_bend_type(state_items[0][1])
        else:
            st_tname = self.get_state_type(state_items)
            st_bty = st_tname

        loop_fn = self.fresh("loop")
        step_fn = self.fresh("step")

        # Emit step function: unpacks st, runs body, returns updated st
        step_params = [f"+i_{stmt.var}: U32"] + [param_decl(f"ro_{v}", env[v][0]) for v in ro_vars]
        if st_tname == "__SINGLE__":
            sv, sty = state_items[0]
            step_params.append(param_decl(f"st_{sv}", sty))
            step_env = {v: (env[v][0], f"ro_{v}") for v in ro_vars}
            step_env[stmt.var] = ("uint32_t", f"i_{stmt.var}")
            step_env[sv] = (sty, f"st_{sv}")
            step_body = self.compile_stmts(stmt.body, step_env, ("state", state_items, st_tname))
            self.fn_defs.append(
                f"def {step_fn}({', '.join(step_params)}) -> {st_bty}:\n"
                + "\n".join(f"  {ln}" for ln in step_body)
            )
        else:
            step_params.append(f"st: {st_tname}")
            step_env = {v: (env[v][0], f"ro_{v}") for v in ro_vars}
            step_env[stmt.var] = ("uint32_t", f"i_{stmt.var}")
            pat = []
            for sv, sty in state_items:
                bn = f"st_{sv}"
                pat.append(bn if is_array_type(sty) else f"+{bn}")
                step_env[sv] = (sty, bn)
            step_body = self.compile_stmts(stmt.body, step_env, ("state", state_items, st_tname))
            self.fn_defs.append(
                f"def {step_fn}({', '.join(step_params)}) -> {st_bty}:\n"
                f"  {st_tname}{{{', '.join(pat)}}} = st\n"
                + "\n".join(f"  {ln}" for ln in step_body)
            )

        # Emit tail-recursive loop function
        ro_decls = [param_decl(f"ro_{v}", env[v][0]) for v in ro_vars]
        ro_args = [f"ro_{v}" for v in ro_vars]
        st_param = param_decl("st", state_items[0][1]) if st_tname == "__SINGLE__" else f"st: {st_tname}"
        next_i = f"U32.inc(i)" if (isinstance(stmt.step, IntLit) and stmt.step.val == 1) else f"U32.add(i, {step_s})"
        # Note: if step_s references outer vars not in ro_vars, handle step as parameter if non-literal
        step_extra_decl = []
        step_extra_arg = []
        if not isinstance(stmt.step, IntLit):
            step_extra_decl = ["+step_v: U32"]
            step_extra_arg = ["step_v"]
            next_i = "U32.add(i, step_v)"

        loop_params = ["+rem: Nat", "+i: U32"] + step_extra_decl + ro_decls + [st_param]
        step_call = f"{step_fn}({', '.join(['i'] + ro_args + ['st'])})"
        rec_call = f"{loop_fn}({', '.join(['p', next_i] + step_extra_arg + ro_args + [step_call])})"
        self.fn_defs.append(
            f"def {loop_fn}({', '.join(loop_params)}) -> {st_bty}:\n"
            f"  match rem:\n"
            f"    case 0n:\n"
            f"      st\n"
            f"    case 1n+p:\n"
            f"      {rec_call}"
        )

        # Call loop_fn from current function
        init_st = env[state_items[0][0]][1] if st_tname == "__SINGLE__" else f"{st_tname}{{{', '.join(env[v][1] for v, _ in state_items)}}}"
        call_step_arg = [step_s] if not isinstance(stmt.step, IntLit) else []
        loop_call = f"{loop_fn}({', '.join([rem_s, start_s] + call_step_arg + [env[v][1] for v in ro_vars] + [init_st])})"

        if st_tname == "__SINGLE__":
            sv, sty = state_items[0]
            bn = self.fresh(f"v_{sv}")
            prefix = "" if is_array_type(sty) else "+"
            lines.append(f"{prefix}{bn}: {st_bty} = {loop_call}")
            env2 = dict(env)
            env2[sv] = (sty, bn)
            lines.extend(self.compile_stmts(rest, env2, ret_kind))
            return lines

        # Multiple state vars: unpack via continuation on parameter
        live_after = set(self.live_vars_for_rest(rest, env, ret_kind))
        pass_other = sorted(v for v in live_after if v in env and v not in set(state_vars))
        kname = self.fresh("after_loop")
        k_params = [param_decl(f"p_{v}", env[v][0]) for v in pass_other] + [f"st: {st_tname}"]
        k_env = {v: (env[v][0], f"p_{v}") for v in pass_other}
        pat_parts = []
        for sv, sty in state_items:
            bn = self.fresh(f"v_{sv}")
            pat_parts.append(bn if is_array_type(sty) else f"+{bn}")
            k_env[sv] = (sty, bn)
        k_body = self.compile_stmts(rest, k_env, ret_kind)
        ret_bty = self.ret_bend_type(ret_kind)
        self.fn_defs.append(
            f"def {kname}({', '.join(k_params)}) -> {ret_bty}:\n"
            f"  {st_tname}{{{', '.join(pat_parts)}}} = st\n"
            + "\n".join(f"  {ln}" for ln in k_body)
        )
        k_args = ", ".join([env[v][1] for v in pass_other] + [loop_call])
        lines.append(f"{kname}({k_args})")
        return lines

    def emit_all(self) -> str:
        for f in self.func_order:
            env = {pname: (pty, f"p_{pname}") for pty, pname in f.params}
            pdecl = ", ".join(param_decl(f"p_{pname}", pty) for pty, pname in f.params)
            body = self.compile_stmts(f.body, env, ("expr", f.ret_type))
            self.fn_defs.append(
                f"def fn_{f.name}({pdecl}) -> {c_to_bend_type(f.ret_type)}:\n"
                + "\n".join(f"  {ln}" for ln in body)
            )

        # Emit deterministic array init helpers + main()
        arrs = self.meta.get("arrays", [])
        need_init_u32 = any(et == "u32" for _, et, _, _ in arrs)
        need_init_f32 = any(et == "f32" for _, et, _, _ in arrs)
        init_defs: list[str] = []
        if need_init_u32:
            init_defs.append(
                "def init_u32(+rem: Nat, +i: U32, +seed: U32, a: Array<U32>) -> Array<U32>:\n"
                "  match rem:\n"
                "    case 0n:\n"
                "      a\n"
                "    case 1n+p:\n"
                "      +x0: U32 = U32.xor(U32.mul(U32.add(i, seed), 2654435761), U32.mul(seed, 2246822519))\n"
                "      +x1: U32 = U32.xor(x0, U32.shrn(x0, 16n))\n"
                "      init_u32(p, U32.inc(i), seed, Array.set(U32, a, i, x1))"
            )
        if need_init_f32:
            init_defs.append(
                "def init_f32(+rem: Nat, +i: U32, +seed: U32, a: Array<F32>) -> Array<F32>:\n"
                "  match rem:\n"
                "    case 0n:\n"
                "      a\n"
                "    case 1n+p:\n"
                "      +x0: U32 = U32.xor(U32.mul(U32.add(i, seed), 2654435761), U32.mul(seed, 2246822519))\n"
                "      +x1: U32 = U32.and(U32.xor(x0, U32.shrn(x0, 16n)), 1023)\n"
                "      +fv: F32 = F32.mul(F32.sub(U32.to_f32(x1), 512.0), 0.0009765625)\n"
                "      init_f32(p, U32.inc(i), seed, Array.set(F32, a, i, fv))"
            )

        main_lines = ["def main() -> U32:"]
        call_args = []
        for idx, (aname, et, logn, seed) in enumerate(arrs):
            n = 1 << logn
            if et == "u32":
                main_lines.append(
                    f"  a_{aname}: Array<U32> = init_u32({n}n, 0, {seed}, Array.new(U32, {logn}n, 0))"
                )
            else:
                main_lines.append(
                    f"  a_{aname}: Array<F32> = init_f32({n}n, 0, {seed}, Array.new(F32, {logn}n, 0.0))"
                )
            call_args.append(f"a_{aname}")
        main_lines.append(f"  fn_kernel({', '.join(call_args)})")

        parts = ["import Base"] + self.type_defs + init_defs + self.fn_defs + ["\n".join(main_lines)]
        return "\n\n".join(parts) + "\n"


def emit_c_harness(c_kernel_src: str, meta: dict[str, Any]) -> str:
    arrs = meta.get("arrays", [])
    hdr = """#include <stdint.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

static inline uint32_t f32_bits(float x) { uint32_t u; memcpy(&u, &x, 4); return u; }
static inline uint32_t u32_min(uint32_t a, uint32_t b) { return a < b ? a : b; }
static inline uint32_t u32_max(uint32_t a, uint32_t b) { return a > b ? a : b; }
static inline float f32_min(float a, float b) { return a < b ? a : b; }
static inline float f32_max(float a, float b) { return a > b ? a : b; }
static inline uint32_t u32_popcnt(uint32_t x) { return (uint32_t)__builtin_popcount(x); }
static inline uint32_t u32_ctz(uint32_t x) { return x == 0u ? 32u : (uint32_t)__builtin_ctz(x); }
static inline uint32_t bool_to_u32(bool b) { return b ? 1u : 0u; }

static void init_u32(uint32_t *a, uint32_t n, uint32_t seed) {
  for (uint32_t i = 0; i < n; i++) {
    uint32_t x0 = ((i + seed) * 2654435761u) ^ (seed * 2246822519u);
    a[i] = x0 ^ (x0 >> 16);
  }
}
static void init_f32(float *a, uint32_t n, uint32_t seed) {
  for (uint32_t i = 0; i < n; i++) {
    uint32_t x0 = ((i + seed) * 2654435761u) ^ (seed * 2246822519u);
    uint32_t x1 = (x0 ^ (x0 >> 16)) & 1023u;
    a[i] = ((float)x1 - 512.0f) * 0.0009765625f;
  }
}
"""
    main_lines = ["int main(void) {"]
    call_args = []
    for aname, et, logn, seed in arrs:
        n = 1 << logn
        cty = "uint32_t" if et == "u32" else "float"
        fn = "init_u32" if et == "u32" else "init_f32"
        main_lines.append(f"  {cty} *a_{aname} = ({cty} *)malloc({n}u * sizeof({cty}));")
        main_lines.append(f"  {fn}(a_{aname}, {n}u, {seed}u);")
        call_args.append(f"a_{aname}")
    main_lines.append(f"  uint32_t res = kernel({', '.join(call_args)});")
    main_lines.append('  printf("%u\\n", res);')
    for aname, _, _, _ in arrs:
        main_lines.append(f"  free(a_{aname});")
    main_lines.append("  return 0;\n}")
    return hdr + "\n" + c_kernel_src + "\n\n" + "\n".join(main_lines) + "\n"


def translate_c_to_bend(c_src: str) -> tuple[str, str]:
    toks, defines, meta = lex(c_src)
    parser = Parser(toks, defines)
    structs, funcs = parser.parse_program()
    emitter = BendEmitter(structs, funcs, meta)
    bend_src = emitter.emit_all()
    c_full = emit_c_harness(c_src, meta)
    return bend_src, c_full


def main() -> int:
    if len(sys.argv) < 3:
        print("usage: c2bend.py <in.c> <out.bend> [<out_harness.c>]", file=sys.stderr)
        return 2
    c_src = Path(sys.argv[1]).read_text()
    bend_src, c_full = translate_c_to_bend(c_src)
    Path(sys.argv[2]).write_text(bend_src)
    if len(sys.argv) >= 4:
        Path(sys.argv[3]).write_text(c_full)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
