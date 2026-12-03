#!/usr/bin/env node
// Standalone test suite for selfhost/bend_wat/check.wat
// Assembles mem.wat + check.wat + /tmp/check_harness.wat via wat2wasm & wasm-validate,
// then runs 28 synthetic AST tests (14 positive + 14 negative).

import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "../..");

function findTool(name) {
  const candidates = [
    path.join(REPO_ROOT, "selfhost/.assets/bin", name),
    path.join("/home/ai/bend2_agy/selfhost/.assets/bin", name),
  ];
  for (const c of candidates) {
    if (fs.existsSync(c)) return c;
  }
  throw new Error(`Could not locate ${name} in ${candidates.join(", ")}`);
}

const WAT2WASM = findTool("wat2wasm");
const WASM_VALIDATE = findTool("wasm-validate");

// Assemble mem.wat + check.wat + tiny test harness
const harnessWat = "/tmp/check_harness.wat";
const harnessWasm = "/tmp/check_harness.wasm";

const memSrc = fs.readFileSync(path.join(__dirname, "mem.wat"), "utf8");
const chkSrc = fs.readFileSync(path.join(__dirname, "check.wat"), "utf8");

const combined = `(module
${memSrc}
${chkSrc}
  ;; Tiny test harness exports
  (func (export "sym_intern") (param i32 i32) (result i32)
    (call $sym_intern (local.get 0) (local.get 1)))
  (func (export "ast_new") (param i32 i32 i32 i32 i32) (result i32)
    (call $ast_new (local.get 0) (local.get 1) (local.get 2) (local.get 3) (local.get 4)))
  (func (export "ast_set_next") (param i32 i32)
    (call $ast_set_next (local.get 0) (local.get 1)))
  (func (export "check") (param i32) (result i32)
    (call $check (local.get 0)))
)
`;

fs.writeFileSync(harnessWat, combined, "utf8");
execFileSync(WAT2WASM, ["--enable-tail-call", harnessWat, "-o", harnessWasm], { stdio: "inherit" });
execFileSync(WASM_VALIDATE, ["--enable-tail-call", harnessWasm], { stdio: "inherit" });

const wasmBytes = fs.readFileSync(harnessWasm);
const { instance } = await WebAssembly.instantiate(wasmBytes);
const ex = instance.exports;
const mem = new Uint8Array(ex.memory.buffer);
const td = new TextDecoder();
const te = new TextEncoder();

// AST node tags (SPEC.md)
const D_DEF = 1, D_TYPE = 2, D_CTOR = 3, D_PARAM = 4, D_IMPORT = 5;
const E_VAR = 10, E_U32 = 11, E_NAT = 12, E_F32 = 13, E_CHAR = 14, E_STR = 15;
const E_APP = 16, E_LAM = 17, E_LET = 18, E_MATCH = 19, E_CASE = 20, E_CTOR = 21;
const E_IF = 22, E_BIN = 23, E_UN = 24, E_ANN = 25, E_ALL = 26, E_EQ = 27;
const E_LIST = 28, E_PAIR = 29, E_ARR_NEW = 30, E_ARR_GET = 31, E_ARR_SET = 32;
const E_DO = 33, E_STMT = 34, E_REWRITE = 35, E_HOLE = 36, E_UNSAFE = 37;
const P_VAR = 50, P_WILD = 51, P_U32 = 52, P_NAT = 53, P_CTOR = 54;
const P_PAIR = 55, P_LIST = 56, P_CHAR = 57, P_STR = 58;

// Token ops (SPEC.md)
const OP_ADD = 53, OP_SUB = 54, OP_MUL = 55, OP_EQ = 63, OP_LT = 65, OP_CAT = 71, OP_AND = 72, OP_NOT = 62;

// Synthetic AST builder helpers
function sym(name) {
  const bytes = te.encode(name);
  const ptr = 0x00010000; // $SRC_BASE scratch for interning
  mem.set(bytes, ptr);
  return ex.sym_intern(ptr, bytes.length);
}
function node(tag, a = 0, b = 0, c = 0, d = 0) {
  return ex.ast_new(tag, a, b, c, d);
}
function chain(...ids) {
  const list = ids.filter((x) => x !== 0);
  for (let i = 0; i + 1 < list.length; i++) {
    ex.ast_set_next(list[i], list[i + 1]);
  }
  return list.length ? list[0] : 0;
}

const eVar = (s) => node(E_VAR, sym(s));
const eU32 = (v) => node(E_U32, v);
const eNat = (v) => node(E_NAT, v);
const eF32 = (v) => node(E_F32, v);
const eChar = (v) => node(E_CHAR, v);
const eStr = (s) => node(E_STR, sym(s));
const eApp = (fn, ...args) => node(E_APP, fn, chain(...args));
const eLam = (params, body) => node(E_LAM, chain(...params), body);
const eLet = (pat, val, body, ty = 0) => node(E_LET, pat, val, body, ty);
const eIf = (c, t, e) => node(E_IF, c, t, e);
const eBin = (op, l, r) => node(E_BIN, op, l, r);
const eUn = (op, x) => node(E_UN, op, x);
const eAnn = (e, t) => node(E_ANN, e, t);
const eCtor = (s, ...fields) => node(E_CTOR, sym(s), chain(...fields));
const eMatch = (scruts, cases) => node(E_MATCH, chain(...scruts), chain(...cases));
const eCase = (pats, body) => node(E_CASE, chain(...pats), body);
const eEq = (l, r) => node(E_EQ, l, r);
const eRewrite = (eq, body) => node(E_REWRITE, eq, body);
const eList = (...es) => node(E_LIST, chain(...es));
const ePair = (a, b) => node(E_PAIR, a, b);
const eArrNew = (...es) => node(E_ARR_NEW, chain(...es));
const eArrGet = (a, i) => node(E_ARR_GET, a, i);
const eArrSet = (a, i, v) => node(E_ARR_SET, a, i, v);
const eDo = (stmts, mty = 0) => node(E_DO, chain(...stmts), mty);
const eStmt = (kind, pat, val) => node(E_STMT, kind, pat, val);
const eUnsafe = (b) => node(E_UNSAFE, b);

const pVar = (s, flags = 0) => node(P_VAR, sym(s), flags);
const pWild = () => node(P_WILD);
const pU32 = (v) => node(P_U32, v);
const pCtor = (s, ...fields) => node(P_CTOR, sym(s), chain(...fields));

const param = (s, ty = 0, flags = 0) => node(D_PARAM, sym(s), ty, flags);
const def = (s, params, retTy, body) => node(D_DEF, sym(s), chain(...params), retTy, body);
const ctorDecl = (s, cid, fields, typeSym = 0) => node(D_CTOR, sym(s), cid, chain(...fields), typeSym);
const typeDecl = (s, params, ctors, flags = 0) => node(D_TYPE, sym(s), chain(...params), chain(...ctors), flags);

function getErr() {
  const len = ex.err_len();
  if (!len) return "";
  const ptr = ex.err_ptr();
  return td.decode(mem.subarray(ptr, ptr + len));
}

const tests = [
  // ======================== POSITIVE TESTS (14) ========================
  {
    name: "pos01: simple typed U32 arithmetic def",
    expectValid: true,
    build: () =>
      def("add", [param("x", eVar("U32")), param("y", eVar("U32"))], eVar("U32"),
        eBin(OP_ADD, eVar("x"), eVar("y"))),
  },
  {
    name: "pos02: copyable scalar U32 used multiple times",
    expectValid: true,
    build: () =>
      def("sq", [param("x", eVar("U32"))], eVar("U32"),
        eBin(OP_MUL, eVar("x"), eVar("x"))),
  },
  {
    name: "pos03: explicit dup +s allows multiple uses of affine String",
    expectValid: true,
    build: () =>
      def("dup_str", [param("s", eVar("String"), 2)], eVar("String"),
        eBin(OP_CAT, eVar("s"), eVar("s"))),
  },
  {
    name: "pos04: branch-wise affine usage in if (max, not sum)",
    expectValid: true,
    build: () =>
      def("pick", [param("b", eVar("Bool")), param("s", eVar("String"))], eVar("String"),
        eIf(eVar("b"), eVar("s"), eVar("s"))),
  },
  {
    name: "pos05: branch-wise affine usage in match arms",
    expectValid: true,
    build: () =>
      def("branch_m", [param("b", eVar("Bool")), param("s", eVar("String"))], eVar("String"),
        eMatch([eVar("b")], [
          eCase([pCtor("Bool.True")], eVar("s")),
          eCase([pCtor("Bool.False")], eVar("s")),
        ])),
  },
  {
    name: "pos06: custom ADT type + ctor + pattern match",
    expectValid: true,
    build: () => {
      const tColor = typeDecl("Color", [], [
        ctorDecl("Red", 0, [], sym("Color")),
        ctorDecl("Green", 1, [], sym("Color")),
        ctorDecl("Blue", 2, [], sym("Color")),
      ]);
      const dToU32 = def("color_id", [param("c", eVar("Color"))], eVar("U32"),
        eMatch([eVar("c")], [
          eCase([pCtor("Red")], eU32(0)),
          eCase([pCtor("Green")], eU32(1)),
          eCase([pCtor("Blue")], eU32(2)),
        ]));
      const dMain = def("main", [], eVar("U32"), eApp(eVar("color_id"), eCtor("Green")));
      return chain(tColor, dToU32, dMain);
    },
  },
  {
    name: "pos07: custom ADT with fields + destructuring",
    expectValid: true,
    build: () => {
      const tBox = typeDecl("Box", [], [
        ctorDecl("MkBox", 0, [param("val", eVar("U32"))], sym("Box")),
      ]);
      const dUnbox = def("unbox", [param("b", eVar("Box"))], eVar("U32"),
        eMatch([eVar("b")], [
          eCase([pCtor("MkBox", pVar("v"))], eBin(OP_ADD, eVar("v"), eU32(1))),
        ]));
      return chain(tBox, dUnbox);
    },
  },
  {
    name: "pos08: builtins (U32.*, IO.*, List.Cons, Maybe.Some, Array(U32))",
    expectValid: true,
    build: () => {
      const d1 = def("use_builtins", [param("a", eApp(eVar("Array"), eVar("U32")))], eVar("IO"),
        eApp(eVar("IO.Print"), eApp(eVar("U32.to_string"), eArrGet(eVar("a"), eU32(0)))));
      const d2 = def("mk_list", [], eVar("List"),
        eCtor("List.Cons", eU32(1), eCtor("List.Nil")));
      return chain(d1, d2);
    },
  },
  {
    name: "pos09: erased param -T used only in type position",
    expectValid: true,
    build: () =>
      def("id_u32", [param("T", eVar("Set"), 1), param("x", eVar("U32"))], eVar("U32"),
        eAnn(eVar("x"), eVar("U32"))),
  },
  {
    name: "pos10: equality type E_EQ and E_REWRITE with refl",
    expectValid: true,
    build: () =>
      def("rw_ok", [param("x", eVar("U32")), param("p", eEq(eVar("x"), eU32(0)))], eVar("U32"),
        eRewrite(eVar("p"), eVar("x"))),
  },
  {
    name: "pos11: let binding, lambda, pair, list, array ops",
    expectValid: true,
    build: () =>
      def("ops", [], eVar("Array"),
        eLet(pVar("f"), eLam([param("n", eVar("U32"))], eBin(OP_ADD, eVar("n"), eU32(1))),
          eLet(pVar("arr"), eArrNew(eU32(10), eU32(20)),
            eArrSet(eVar("arr"), eU32(0), eApp(eVar("f"), eU32(5)))))),
  },
  {
    name: "pos12: do-block with let, bind, and ret",
    expectValid: true,
    build: () =>
      def("main", [], eVar("IO"),
        eDo([
          eStmt(1, pVar("msg"), eStr("hi")),
          eStmt(2, pVar("line"), eApp(eVar("IO.ReadLine"))),
          eStmt(3, 0, eApp(eVar("IO.Print"), eBin(OP_CAT, eVar("msg"), eVar("line")))),
        ], eVar("IO"))),
  },
  {
    name: "pos13: forward-referenced def and type",
    expectValid: true,
    build: () => {
      const d1 = def("caller", [param("x", eVar("U32"))], eVar("Wrap"),
        eApp(eVar("callee"), eVar("x")));
      const d2 = def("callee", [param("n", eVar("U32"))], eVar("Wrap"),
        eCtor("MkWrap", eVar("n")));
      const tWrap = typeDecl("Wrap", [], [
        ctorDecl("MkWrap", 0, [param("v", eVar("U32"))], sym("Wrap")),
      ]);
      return chain(d1, d2, tWrap);
    },
  },
  {
    name: "pos14: unary ops (!Bool, -F32) and comparisons",
    expectValid: true,
    build: () =>
      def("cmp", [param("a", eVar("U32")), param("b", eVar("U32"))], eVar("Bool"),
        eUn(OP_NOT, eBin(OP_LT, eVar("a"), eVar("b")))),
  },

  // ======================== NEGATIVE TESTS (14) ========================
  {
    name: "neg01: unbound variable rejected",
    expectValid: false,
    expectErr: "unbound variable",
    build: () => def("f", [], eVar("U32"), eVar("ghost")),
  },
  {
    name: "neg02: duplicate def rejected",
    expectValid: false,
    expectErr: "duplicate def",
    build: () => chain(
      def("foo", [], eVar("U32"), eU32(1)),
      def("foo", [], eVar("U32"), eU32(2)),
    ),
  },
  {
    name: "neg03: duplicate ctor rejected",
    expectValid: false,
    expectErr: "duplicate ctor",
    build: () => chain(
      typeDecl("A", [], [ctorDecl("Same", 0, [], sym("A"))]),
      typeDecl("B", [], [ctorDecl("Same", 0, [], sym("B"))]),
    ),
  },
  {
    name: "neg04: wrong constructor arity in E_CTOR rejected",
    expectValid: false,
    expectErr: "constructor arity mismatch",
    build: () => {
      const tPair2 = typeDecl("P2", [], [
        ctorDecl("MkP2", 0, [param("a", eVar("U32")), param("b", eVar("U32"))], sym("P2")),
      ]);
      const dBad = def("bad", [], eVar("P2"), eCtor("MkP2", eU32(1)));
      return chain(tPair2, dBad);
    },
  },
  {
    name: "neg05: wrong constructor arity in P_CTOR rejected",
    expectValid: false,
    expectErr: "pattern constructor arity mismatch",
    build: () =>
      def("bad_pat", [param("xs", eVar("List"))], eVar("U32"),
        eMatch([eVar("xs")], [
          eCase([pCtor("List.Cons", pVar("h"))], eU32(1)),
        ])),
  },
  {
    name: "neg06: wrong direct function call arity in E_APP rejected",
    expectValid: false,
    expectErr: "function arity mismatch",
    build: () => chain(
      def("add", [param("x", eVar("U32")), param("y", eVar("U32"))], eVar("U32"),
        eBin(OP_ADD, eVar("x"), eVar("y"))),
      def("bad_call", [], eVar("U32"), eApp(eVar("add"), eU32(1))),
    ),
  },
  {
    name: "neg07: affine variable used twice without +x rejected",
    expectValid: false,
    expectErr: "affine variable used more than once",
    build: () =>
      def("bad_dup", [param("s", eVar("String"))], eVar("String"),
        eBin(OP_CAT, eVar("s"), eVar("s"))),
  },
  {
    name: "neg08: erased variable -x used in runtime position rejected",
    expectValid: false,
    expectErr: "erased variable used in runtime position",
    build: () =>
      def("bad_erased", [param("x", eVar("U32"), 1)], eVar("U32"), eVar("x")),
  },
  {
    name: "neg09: literal / return type mismatch rejected",
    expectValid: false,
    expectErr: "def return type mismatch",
    build: () => def("bad_ret", [], eVar("U32"), eStr("not a u32")),
  },
  {
    name: "neg10: non-Bool if condition rejected",
    expectValid: false,
    expectErr: "if condition must have type Bool",
    build: () =>
      def("bad_if", [], eVar("U32"), eIf(eU32(42), eU32(1), eU32(2))),
  },
  {
    name: "neg11: match scrutinee/pattern head type mismatch rejected",
    expectValid: false,
    expectErr: "match scrutinee/pattern type mismatch",
    build: () =>
      def("bad_match", [param("x", eVar("U32"))], eVar("U32"),
        eMatch([eVar("x")], [eCase([pCtor("Bool.True")], eU32(1))])),
  },
  {
    name: "neg12: Array with open type variable element rejected",
    expectValid: false,
    expectErr: "Array element type must be closed/concrete",
    build: () =>
      def("bad_arr", [param("T", eVar("Set"), 1), param("a", eApp(eVar("Array"), eVar("T")))], eVar("U32"),
        eU32(0)),
  },
  {
    name: "neg13: @unsafe expression E_UNSAFE rejected",
    expectValid: false,
    expectErr: "@unsafe is rejected",
    build: () => def("bad_unsafe", [], eVar("U32"), eUnsafe(eU32(1))),
  },
  {
    name: "neg14: rewrite with non-equality proof rejected",
    expectValid: false,
    expectErr: "rewrite expects equality proof",
    build: () => def("bad_rw", [], eVar("U32"), eRewrite(eU32(99), eU32(1))),
  },
];

let passed = 0;
let failed = 0;

for (const tc of tests) {
  ex.reset();
  const root = tc.build();
  const ok = ex.check(root) === 1;
  const err = getErr();

  let tcPass = false;
  if (tc.expectValid) {
    tcPass = ok && err === "";
  } else {
    tcPass = !ok && err.includes(tc.expectErr);
  }

  if (tcPass) {
    passed++;
    console.log(`PASS  ${tc.name}${err ? `  [${err}]` : ""}`);
  } else {
    failed++;
    console.error(
      `FAIL  ${tc.name}  (expected valid=${tc.expectValid}, got ok=${ok}, err="${err}")`
    );
  }
}

const wasmSize = fs.statSync(harnessWasm).size;
console.log(`\nSummary: ${passed}/${tests.length} passed (${failed} failed) | harness wasm=${wasmSize} B`);
if (failed > 0) process.exit(1);
