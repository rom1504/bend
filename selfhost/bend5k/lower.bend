type LowerRes is Data:
  LowerRes{ok: Bool,err: String,prog: IrProg}
type U32Map is Data:
  UM0{}
  WA1{v: RaVec<U32>}
def um_set(m: U32Map,+k: U32,v: U32) -> U32Map:
  match m:
    case UM0{}: WA1{ra_vec_set(U32,8n,k,v,RVEmpty{})}
    case WA1{t}: WA1{ra_vec_set(U32,8n,k,v,t)}
def um_get(m: U32Map,+k: U32) -> U32:
  match m:
    case UM0{}: 0
    case WA1{t}: ra_vec_get(U32,8n,0,k,t)
def lbb(m: U32Map,k: U32) -> U32:
  +v = um_get(m,k);Bool.pick(U32,U32.is_zero(v),0,U32.sub(v,1))
def b5k_prelude_src() -> String:
  "def Bool.not(b: Bool) -> Bool:\n  if b: False{} else: True{}\ndef Bool.and(a: Bool, b: Bool) -> Bool:\n  if a: b else: False{}\ndef Bool.or(a: Bool, b: Bool) -> Bool:\n  if a: True{} else: b\ndef Bool.xor(a: Bool, b: Bool) -> Bool:\n  if a: Bool.not(b) else: b\ndef Bool.full_add(a: Bool, b: Bool, c: Bool) -> Bool & Bool:\n  if a: Tuple{Bool.not(Bool.xor(b, c)), Bool.or(b, c)} else: Tuple{Bool.xor(b, c), Bool.and(b, c)}\ndef Word.to_nat(n: Nat, w: Word) -> Nat:\n  if U32.is_ge(n, 32): w else: U32.and(w, U32.sub(U32.shln(1, n), 1))\ndef Word.add(n: Nat, a: Word, b: Word) -> Word:\n  Word.to_nat(n, U32.add(a, b))\ndef Word.add_comm(-n: Nat, -a: Word, -b: Word) -> U32:\n  0\ndef U32.add_comm(-a: U32, -b: U32) -> U32:\n  0\ndef Equal.sym(-T: Data, -a: U32, -b: U32, e: U32) -> U32:\n  e\ndef Equal.trans(-T: Data, -a: U32, -b: U32, -c: U32, e1: U32, e2: U32) -> U32:\n  e2\ndef Equal.cong(-A: Data, -B: Data, -f: U32, -a: U32, -b: U32, e: U32) -> U32:\n  e\ndef Bool.to_u32(b: Bool) -> U32:\n  if b: 1 else: 0\ndef Bool.pick(-T: Data, b: Bool, t: T, f: T) -> T:\n  if b: t else: f\ndef Char.to_u32(c: Char) -> U32:\n  c\ndef Char.from_u32(n: U32) -> Char:\n  n\ndef Char.show(c: Char) -> String:\n  SCon{c, SNil{}}\ndef Char.cmp(a: Char, b: Char) -> Cmp:\n  Tuple{Tuple{a, b}, if U32.is_lt(a, b): LT{} else: if U32.is_gt(a, b): GT{} else: EQ{}}\ndef Cmp.is_eq(c: Cmp) -> Bool:\n  match c:\n    case EQ{}: True{}\n    case _: False{}\ndef Maybe.default(-q: Data, -A: Data, m: Maybe<A>, d: A) -> A:\n  match m:\n    case None{}: d\n    case Some{v}: v\ndef List.append(-q: Data, -T: Data, a: List<T>, b: List<T>) -> List<T>:\n  match a:\n    case Nil{}: b\n    case Con{h, t}: Con{h, List.append(q, T, t, b)}\ndef String.is_empty(s: String) -> Bool:\n  match s:\n    case SNil{}: True{}\n    case SCon{_, _}: False{}\ndef String.length.go(s: String, acc: Nat) -> Nat:\n  match s:\n    case SNil{}: acc\n    case SCon{_, t}: String.length.go(t, U32.add(acc, 1))\ndef String.length(s: String) -> Nat:\n  String.length.go(s, 0)\n" ++
  "def String.starts_with(s: String, p: String) -> Bool:\n  match p s:\n    case SNil{} _: True{}\n    case SCon{_, _} SNil{}: False{}\n    case SCon{c1, t1} SCon{c2, t2}: if U32.is_eq(c1, c2): String.starts_with(t2, t1) else: False{}\ndef String.drop(s: String, n: Nat) -> String:\n  match n s:\n    case 0n _: s\n    case _ SNil{}: SNil{}\n    case 1n+p SCon{_, t}: String.drop(t, p)\ndef __b5k_str_append(a: String, b: String) -> String:\n  String.reverse.go(String.reverse(a), b)\ndef String.append(a: String, b: String) -> String:\n  __b5k_str_append(a, b)\ndef String.reverse.go(s: String, acc: String) -> String:\n  match s:\n    case SNil{}: acc\n    case SCon{h, t}: String.reverse.go(t, SCon{h, acc})\ndef String.reverse(s: String) -> String:\n  String.reverse.go(s, SNil{})\ndef String.order(a: String, b: String) -> Cmp:\n  match a b:\n    case SNil{} SNil{}: EQ{}\n    case SNil{} SCon{_, _}: LT{}\n    case SCon{_, _} SNil{}: GT{}\n    case SCon{x, t1} SCon{y, t2}:\n      if U32.is_lt(x, y): LT{} else: if U32.is_gt(x, y): GT{} else: String.order(t1, t2)\ndef String.cmp(a: String, b: String) -> (String & String) & Cmp:\n  Tuple{Tuple{a, b}, String.order(a, b)}\ndef String.eq(a: String, b: String) -> Bool:\n  match String.order(a, b):\n    case EQ{}: True{}\n    case _: False{}\ndef U32.show.go(n: U32, acc: String) -> String:\n  if U32.is_zero(n): acc else: U32.show.go(U32.div(n, 10), SCon{U32.add(48, U32.mod(n, 10)), acc})\ndef U32.show(n: U32) -> String:\n  if U32.is_zero(n): \"0\" else: U32.show.go(n, SNil{})\ndef U32.read.go(s: String, acc: U32) -> Maybe<U32>:\n  match s:\n    case SNil{}: Some{acc}\n    case SCon{c, t}:\n      d = U32.sub(c, 48)\n      n = U32.add(U32.mul(acc, 10), d)\n      if Bool.and(U32.is_lt(d, 10), U32.is_eq(U32.div(n, 10), acc)): U32.read.go(t, n) else: None{}\ndef U32.read(s: String) -> Maybe<U32>:\n  match s:\n    case SNil{}: None{}\n    case SCon{c, t}: U32.read.go(SCon{c, t}, 0)\ndef U32.max(a: U32, b: U32) -> U32:\n  if U32.is_gt(a, b): a else: b\ndef U32.min(a: U32, b: U32) -> U32:\n  if U32.is_lt(a, b): a else: b\n" ++
  "def U32.log2.go(k: Nat, n: U32, b: Nat) -> Nat:\n  match k:\n    case 0n: b\n    case 1n+p:\n      s = U32.shln(1, p)\n      t = if U32.is_ne(U32.shrn(n, s), 0): s else: 0\n      U32.log2.go(p, U32.shrn(n, t), U32.add(b, t))\ndef U32.log2(n: U32) -> Nat:\n  U32.log2.go(5n, n, 0)\ndef U32.cmp(a: U32, b: U32) -> Cmp:\n  if U32.is_lt(a, b): LT{} else: if U32.is_eq(a, b): EQ{} else: GT{}\ndef Nat.min(a: Nat, b: Nat) -> Nat:\n  if Nat.is_lt(a, b): a else: b\ndef Nat.max(a: Nat, b: Nat) -> Nat:\n  if Nat.is_lt(b, a): a else: b\ndef Nat.is_le(a: Nat, b: Nat) -> Bool:\n  Bool.not(Nat.is_lt(b, a))\ndef Nat.is_gt(a: Nat, b: Nat) -> Bool:\n  Nat.is_lt(b, a)\ndef Nat.is_ge(a: Nat, b: Nat) -> Bool:\n  Bool.not(Nat.is_lt(a, b))\ndef Nat.is_eq(a: Nat, b: Nat) -> Bool:\n  Cmp.is_eq(Nat.cmp(a, b))\ndef Nat.is_ne(a: Nat, b: Nat) -> Bool:\n  Bool.not(Cmp.is_eq(Nat.cmp(a, b)))\ndef Nat.show.go(n: Nat, acc: String) -> String:\n  if U32.is_zero(n): acc else:\n    (q, r) = Nat.divmod(n, 10)\n    Nat.show.go(q, SCon{U32.add(48, r), acc})\ndef Nat.show(n: Nat) -> String:\n  if U32.is_zero(n): \"0\" else: Nat.show.go(n, SNil{})\ndef Nat.read.trim(s: String) -> String:\n  match s:\n    case SCon{c, t}: if U32.is_eq(c, 48): Nat.read.trim(t) else: SCon{c, t}\n    case SNil{}: SNil{}\ndef Nat.read.go(s: String, acc: Nat) -> Maybe<Nat>:\n  match s:\n    case SNil{}: Some{acc}\n    case SCon{c, t}:\n      d = U32.sub(c, 48)\n      if U32.is_lt(d, 10): Nat.read.go(t, __nat_add(__nat_mul(acc, 10), d)) else: None{}\ndef Nat.read(s: String) -> Maybe<Nat>:\n  match s:\n    case SNil{}: None{}\n    case SCon{h, t}:\n      u = Nat.read.trim(SCon{h, t})\n      n = String.length(u)\n      if Bool.or(U32.is_lt(n, 15), Bool.and(U32.is_eq(n, 15), String.is_le(u, \"281474976710655\"))): Nat.read.go(u, 0) else: None{}\ndef IO.pure(-A: Data, x: A) -> IO(A):\n  k => k(x)\ndef IO.bind(-A: Data, -B: Data, m: IO(A), f: A -> IO(B)) -> IO(B):\n  k => m(x => f(x)(k))\ndef IO.print(s: String) -> IO(Unit):\n  k => __io_print(s, k)\ndef IO.print_err(s: String) -> IO(Unit):\n" ++
  "  k => __io_print_err(s, k)\ndef IO.exit(c: U32) -> IO(Unit):\n  k => Exit{c}\ndef __b5k_seal_args(xs: List<String>) -> List<String>:\n  match xs:\n    case Nil{}: Nil{}\n    case Con{s, t}: Con{String.reverse(String.reverse(s)), __b5k_seal_args(t)}\ndef IO.args() -> IO(List<String>):\n  IO.bind(List<String>, List<String>, k => __io_args(k), xs => IO.pure(List<String>, __b5k_seal_args(xs)))\ndef IO.now() -> IO(U32):\n  k => __io_now(k)\ndef File.open(p: String, m: String) -> IO(U32):\n  k => __file_open(p, m, k)\ndef File.read(f: U32, n: U32) -> IO(U32):\n  k => __file_read(f, n, k)\ndef File.read_bytes(f: U32, n: U32) -> IO(U32):\n  k => __file_read_bytes(f, n, k)\ndef File.size(f: U32) -> IO(U32):\n  k => __file_size(f, k)\ndef File.write(f: U32, s: String) -> IO(U32):\n  k => __file_write(f, s, k)\ndef File.write_bytes(f: U32, bs: List<U32>) -> IO(U32):\n  k => __file_write_bytes(f, bs, k)\ndef File.close(f: U32) -> IO(Unit):\n  k => __file_close(f, k)\ndef __arr_len(n: U32, v: U32) -> Array<U32>:\n  d = if U32.is_le(n, 1): 0 else: U32.log2(n)\n  Array.new(U32, d, v)\ndef Array.fork(-T: Data, +a: Array<T>) -> Array<T>:\n  Tuple{a, a}\ndef Array.join(-T: Data, a: Array<T>, b: Array<T>) -> Array<T>:\n  a\ndef __arr_toli_go(n: Nat, i: U32, a: Array<U32>, acc: List<U32>) -> List<U32>:\n  match n:\n    case 0n: acc\n    case 1n+p:\n      (a2, v) = Array.get(U32, a, i)\n      __arr_toli_go(p, U32.sub(i, 1), a2, Con{v, acc})\ndef Array.to_list(-T: Data, a: Array<T>) -> List<T>:\n  (a2, n) = Array.size(T, a)\n  __arr_toli_go(U32.to_nat(n), U32.sub(n, 1), a2, Nil{})\ndef Map.new(-q: Data, -V: Data) -> Map<V>:\n  MTip{}\ndef Map.set(-q: Data, -V: Data, m: Map<V>, k: String, v: V) -> Map<V>:\n  match m:\n    case MTip{}: MLeaf{k, v}\n    case MLeaf{k0, v0}:\n      match String.order(k, k0):\n        case LT{}: MNode{k, MLeaf{k, v}, MLeaf{k0, v0}}\n        case GT{}: MNode{k0, MLeaf{k0, v0}, MLeaf{k, v}}\n        case EQ{}: MLeaf{k, v}\n    case MNode{k0, l, r}:\n      match String.order(k, k0):\n        case GT{}: MNode{k0, l, Map.set(q, V, r, k, v)}\n        case _: MNode{k0, Map.set(q, V, l, k, v), r}\n" ++
  "def Map.get(-V: Data, d: V, m: Map<V>, k: String) -> Map<V>:\n  match m:\n    case MTip{}: Tuple{MTip{}, d}\n    case MLeaf{k0, v0}:\n      match String.order(k, k0):\n        case EQ{}: Tuple{MLeaf{k0, v0}, v0}\n        case _: Tuple{MLeaf{k0, v0}, d}\n    case MNode{k0, l, r}:\n      match String.order(k, k0):\n        case GT{}:\n          (r2, res) = Map.get(V, d, r, k)\n          Tuple{MNode{k0, l, r2}, res}\n        case _:\n          (l2, res) = Map.get(V, d, l, k)\n          Tuple{MNode{k0, l2, r}, res}\ndef Map.del(-q: Data, -V: Data, m: Map<V>, k: String) -> Map<V>:\n  match m:\n    case MTip{}: MTip{}\n    case MLeaf{k0, v0}:\n      match String.order(k, k0):\n        case EQ{}: MTip{}\n        case _: MLeaf{k0, v0}\n    case MNode{k0, l, r}:\n      match String.order(k, k0):\n        case GT{}:\n          r2 = Map.del(q, V, r, k)\n          match r2:\n            case MTip{}: l\n            case _: MNode{k0, l, r2}\n        case _:\n          l2 = Map.del(q, V, l, k)\n          match l2:\n            case MTip{}: r\n            case _: MNode{k0, l2, r}\ndef Map.to_list.go(m: Map<U32>, acc: List<U32>) -> List<U32>:\n  match m:\n    case MTip{}: acc\n    case MLeaf{k, v}: Con{Tuple{k, v}, acc}\n    case MNode{_, l, r}: Map.to_list.go(l, Map.to_list.go(r, acc))\ndef Map.to_list(-q: Data, -V: Data, m: Map<V>) -> List<V>:\n  Map.to_list.go(m, Nil{})\ndef Map.has(-q: Data, -V: Data, m: Map<V>, k: String) -> Map<V>:\n  match m:\n    case MTip{}: Tuple{MTip{}, False{}}\n    case MLeaf{k0, v0}:\n      match String.order(k, k0):\n        case EQ{}: Tuple{MLeaf{k0, v0}, True{}}\n        case _: Tuple{MLeaf{k0, v0}, False{}}\n    case MNode{k0, l, r}:\n      match String.order(k, k0):\n        case GT{}:\n          (r2, h) = Map.has(q, V, r, k)\n          Tuple{MNode{k0, l, r2}, h}\n        case _:\n          (l2, h) = Map.has(q, V, l, k)\n          Tuple{MNode{k0, l2, r}, h}\ndef Map.pop_r(k0: String, l: Map<U32>, r2: Map<U32>, o: Maybe<U32>) -> Map<U32>:\n  match r2:\n    case MTip{}: Tuple{l, o}\n" ++
  "    case _: Tuple{MNode{k0, l, r2}, o}\ndef Map.pop_l(k0: String, l2: Map<U32>, r: Map<U32>, o: Maybe<U32>) -> Map<U32>:\n  match l2:\n    case MTip{}: Tuple{r, o}\n    case _: Tuple{MNode{k0, l2, r}, o}\ndef Map.pop(-q: Data, -V: Data, m: Map<V>, k: String) -> Map<V>:\n  match m:\n    case MTip{}: Tuple{MTip{}, None{}}\n    case MLeaf{k0, v0}:\n      match String.order(k, k0):\n        case EQ{}: Tuple{MTip{}, Some{v0}}\n        case _: Tuple{MLeaf{k0, v0}, None{}}\n    case MNode{k0, l, r}:\n      match String.order(k, k0):\n        case GT{}:\n          (r2, o) = Map.pop(q, V, r, k)\n          Map.pop_r(k0, l, r2, o)\n        case _:\n          (l2, o) = Map.pop(q, V, l, k)\n          Map.pop_l(k0, l2, r, o)\ndef Map.from_list.go(xs: List<U32>, m: Map<U32>) -> Map<U32>:\n  match xs:\n    case Nil{}: m\n    case Con{kv, t}:\n      (k, v) = kv\n      Map.from_list.go(t, Map.set(0, 0, m, k, v))\ndef Map.from_list(-q: Data, -V: Data, xs: List<U32>) -> Map<V>:\n  Map.from_list.go(xs, MTip{})\ndef Map.union(-q: Data, -V: Data, a: Map<V>, b: Map<V>) -> Map<V>:\n  Map.from_list.go(Map.to_list(q, V, b), a)\ndef Map.keys.go(m: Map<U32>, acc: List<String>) -> List<String>:\n  match m:\n    case MTip{}: acc\n    case MLeaf{k, _}: Con{k, acc}\n    case MNode{_, l, r}: Map.keys.go(l, Map.keys.go(r, acc))\ndef Map.keys(-q: Data, -V: Data, m: Map<V>) -> List<String>:\n  Map.keys.go(m, Nil{})\ndef Map.values.go(m: Map<U32>, acc: List<U32>) -> List<U32>:\n  match m:\n    case MTip{}: acc\n    case MLeaf{_, v}: Con{v, acc}\n    case MNode{_, l, r}: Map.values.go(l, Map.values.go(r, acc))\ndef Map.values(-q: Data, -V: Data, m: Map<V>) -> List<V>:\n  Map.values.go(m, Nil{})\ndef Set.new() -> Map<Unit>:\n  MTip{}\ndef Set.add(s: Map<Unit>, k: String) -> Map<Unit>:\n  Map.set(0, 0, s, k, Unit{})\ndef Set.has(s: Map<Unit>, k: String) -> Map<Unit>:\n  Map.has(0, 0, s, k)\ndef Set.del(s: Map<Unit>, k: String) -> Map<Unit>:\n  Map.del(0, 0, s, k)\ndef Set.to_list(s: Map<Unit>) -> List<String>:\n  Map.keys(0, 0, s)\n" ++
  "def Set.size(s: Map<Unit>) -> Nat:\n  Map.size(0, 0, s)\ndef Set.from_list.go(xs: List<String>, s: Map<Unit>) -> Map<Unit>:\n  match xs:\n    case Nil{}: s\n    case Con{k, t}: Set.from_list.go(t, Set.add(s, k))\ndef Set.from_list(xs: List<String>) -> Map<Unit>:\n  Set.from_list.go(xs, MTip{})\ndef Bool.show(b: Bool) -> String:\n  if b: \"True\" else: \"False\"\ndef Cmp.is_lt(c: Cmp) -> Bool:\n  match c:\n    case LT{}: True{}\n    case _: False{}\ndef Cmp.is_gt(c: Cmp) -> Bool:\n  match c:\n    case GT{}: True{}\n    case _: False{}\ndef Cmp.is_le(c: Cmp) -> Bool:\n  match c:\n    case GT{}: False{}\n    case _: True{}\ndef Cmp.is_ge(c: Cmp) -> Bool:\n  match c:\n    case LT{}: False{}\n    case _: True{}\ndef Pair.fst(-A: Data, -B: Data, p: A & B) -> A:\n  (a, b) = p\n  a\ndef Pair.snd(-A: Data, -B: Data, p: A & B) -> B:\n  (a, b) = p\n  b\ndef Char.eq(a: Char, b: Char) -> Bool:\n  U32.is_eq(a, b)\ndef Char.is_eq(a: Char, b: Char) -> Bool:\n  U32.is_eq(a, b)\ndef Char.is_digit(c: Char) -> Bool:\n  Bool.and(U32.is_ge(c, 48), U32.is_le(c, 57))\ndef Char.is_upper(c: Char) -> Bool:\n  Bool.and(U32.is_ge(c, 65), U32.is_le(c, 90))\ndef Char.is_lower(c: Char) -> Bool:\n  Bool.and(U32.is_ge(c, 97), U32.is_le(c, 122))\ndef Char.is_alpha(c: Char) -> Bool:\n  Bool.or(Char.is_upper(c), Char.is_lower(c))\ndef Char.is_space(c: Char) -> Bool:\n  Bool.or(U32.is_eq(c, 32), Bool.or(U32.is_eq(c, 9), Bool.or(U32.is_eq(c, 10), U32.is_eq(c, 13))))\ndef Char.to_lower(c: Char) -> Char:\n  if Char.is_upper(c): U32.add(c, 32) else: c\ndef Char.to_upper(c: Char) -> Char:\n  if Char.is_lower(c): U32.sub(c, 32) else: c\ndef Maybe.pure(-q: Data, -A: Data, x: A) -> Maybe<A>:\n  Some{x}\ndef Maybe.some(-q: Data, -A: Data, x: A) -> Maybe<A>:\n  Some{x}\ndef Maybe.bind(-q1: Data, -q2: Data, -A: Data, -B: Data, m: Maybe<A>, f: A -> Maybe<B>) -> Maybe<B>:\n  match m:\n    case None{}: None{}\n    case Some{v}: f(v)\ndef __mb_pure(-A: Data, x: A) -> Maybe<A>:\n  Some{x}\ndef __mb_bind(-A: Data, -B: Data, m: Maybe<A>, f: A -> Maybe<B>) -> Maybe<B>:\n  match m:\n" ++
  "    case None{}: None{}\n    case Some{v}: f(v)\ndef Maybe.is_some(-q: Data, -A: Data, m: Maybe<A>) -> Bool:\n  match m:\n    case None{}: False{}\n    case Some{_}: True{}\ndef Maybe.is_none(-q: Data, -A: Data, m: Maybe<A>) -> Bool:\n  match m:\n    case None{}: True{}\n    case Some{_}: False{}\ndef Maybe.map(-q: Data, -A: Data, -B: Data, f: A -> B, m: Maybe<A>) -> Maybe<B>:\n  match m:\n    case None{}: None{}\n    case Some{v}: Some{f(v)}\ndef Maybe.or(-q: Data, -A: Data, m: Maybe<A>, n: Maybe<A>) -> Maybe<A>:\n  match m:\n    case None{}: n\n    case Some{v}: Some{v}\ndef Maybe.show(-q: Data, -A: Data, f: A -> String, m: Maybe<A>) -> String:\n  match m:\n    case None{}: \"None\"\n    case Some{v}: String.append(\"Some(\", String.append(f(v), \")\"))\ndef Result.pure(-q1: Data, -q2: Data, -E: Data, -A: Data, x: A) -> Result<E, A>:\n  Done{x}\ndef Result.bind(-q1: Data, -q2: Data, -E: Data, -A: Data, -B: Data, r: Result<E, A>, f: A -> Result<E, B>) -> Result<E, B>:\n  match r:\n    case Fail{e}: Fail{e}\n    case Done{v}: f(v)\ndef __res_pure(-A: Data, x: A) -> Result<U32, A>:\n  Done{x}\ndef __res_bind(-A: Data, -B: Data, r: Result<U32, A>, f: A -> Result<U32, B>) -> Result<U32, B>:\n  match r:\n    case Fail{e}: Fail{e}\n    case Done{v}: f(v)\ndef Result.default(-q1: Data, -q2: Data, -E: Data, -A: Data, r: Result<E, A>, d: A) -> A:\n  match r:\n    case Fail{_}: d\n    case Done{v}: v\ndef Result.is_done(-q1: Data, -q2: Data, -E: Data, -A: Data, r: Result<E, A>) -> Bool:\n  match r:\n    case Fail{_}: False{}\n    case Done{_}: True{}\ndef Result.is_fail(-q1: Data, -q2: Data, -E: Data, -A: Data, r: Result<E, A>) -> Bool:\n  match r:\n    case Fail{_}: True{}\n    case Done{_}: False{}\ndef Result.map(-q1: Data, -q2: Data, -E: Data, -A: Data, -B: Data, f: A -> B, r: Result<E, A>) -> Result<E, B>:\n  match r:\n    case Fail{e}: Fail{e}\n    case Done{v}: Done{f(v)}\ndef Result.or(-q1: Data, -q2: Data, -E: Data, -A: Data, r: Result<E, A>, b: Result<E, A>) -> Result<E, A>:\n  match r:\n    case Fail{_}: b\n" ++
  "    case Done{v}: Done{v}\ndef List.length.go(xs: List<U32>, acc: Nat) -> Nat:\n  match xs:\n    case Nil{}: acc\n    case Con{_, t}: List.length.go(t, U32.add(acc, 1))\ndef List.length(-q: Data, -A: Data, xs: List<A>) -> Nat:\n  List.length.go(xs, 0)\ndef List.concat(-q: Data, -A: Data, xss: List<List<A>>) -> List<A>:\n  match xss:\n    case Nil{}: Nil{}\n    case Con{h, t}: List.append(q, A, h, List.concat(q, A, t))\ndef List.reverse.go(xs: List<U32>, acc: List<U32>) -> List<U32>:\n  match xs:\n    case Nil{}: acc\n    case Con{h, t}: List.reverse.go(t, Con{h, acc})\ndef List.reverse(-q: Data, -A: Data, xs: List<A>) -> List<A>:\n  List.reverse.go(xs, Nil{})\ndef List.is_empty(-q: Data, -A: Data, xs: List<A>) -> Bool:\n  match xs:\n    case Nil{}: True{}\n    case Con{_, _}: False{}\ndef List.head(-q: Data, -A: Data, xs: List<A>) -> Maybe<A>:\n  match xs:\n    case Nil{}: None{}\n    case Con{h, _}: Some{h}\ndef List.tail(-q: Data, -A: Data, xs: List<A>) -> List<A>:\n  match xs:\n    case Nil{}: Nil{}\n    case Con{_, t}: t\ndef List.last.go(xs: List<U32>, last: U32) -> U32:\n  match xs:\n    case Nil{}: last\n    case Con{h, t}: List.last.go(t, h)\ndef List.last(-q: Data, -A: Data, xs: List<A>) -> Maybe<A>:\n  match xs:\n    case Nil{}: None{}\n    case Con{h, t}: Some{List.last.go(t, h)}\ndef List.get(-q: Data, -A: Data, xs: List<A>, n: Nat) -> Maybe<A>:\n  match xs n:\n    case Nil{} _: None{}\n    case Con{h, _} 0n: Some{h}\n    case Con{_, t} 1n+p: List.get(q, A, t, p)\ndef List.set(-q: Data, -A: Data, xs: List<A>, n: Nat, x: A) -> List<A>:\n  match xs n:\n    case Nil{} _: Nil{}\n    case Con{_, t} 0n: Con{x, t}\n    case Con{h, t} 1n+p: Con{h, List.set(q, A, t, p, x)}\ndef List.take(-q: Data, -A: Data, xs: List<A>, n: Nat) -> List<A>:\n  match xs n:\n    case _ 0n: Nil{}\n    case Nil{} _: Nil{}\n    case Con{h, t} 1n+p: Con{h, List.take(q, A, t, p)}\ndef List.drop(-q: Data, -A: Data, xs: List<A>, n: Nat) -> List<A>:\n  match xs n:\n    case _ 0n: xs\n    case Nil{} _: Nil{}\n" ++
  "    case Con{_, t} 1n+p: List.drop(q, A, t, p)\ndef List.zip(-q1: Data, -q2: Data, -A: Data, -B: Data, xs: List<A>, ys: List<B>) -> List<A & B>:\n  match xs ys:\n    case Con{x, xt} Con{y, yt}: Con{Tuple{x, y}, List.zip(q1, q2, A, B, xt, yt)}\n    case _ _: Nil{}\ndef List.range.go(n: Nat, acc: List<Nat>) -> List<Nat>:\n  match n:\n    case 0n: acc\n    case 1n+p: List.range.go(p, Con{p, acc})\ndef List.range(n: Nat) -> List<Nat>:\n  List.range.go(n, Nil{})\ndef List.replicate(-A: Data, n: Nat, x: A) -> List<A>:\n  match n:\n    case 0n: Nil{}\n    case 1n+p: Con{x, List.replicate(A, p, x)}\ndef List.map(-A: Data, -B: Data, f: A -> B, xs: List<A>) -> List<B>:\n  match xs:\n    case Nil{}: Nil{}\n    case Con{h, t}: Con{f(h), List.map(A, B, f, t)}\ndef List.filter(-A: Data, f: A -> Bool, xs: List<A>) -> List<A>:\n  match xs:\n    case Nil{}: Nil{}\n    case Con{h, t}: if f(h): Con{h, List.filter(A, f, t)} else: List.filter(A, f, t)\ndef List.foldl(-q: Data, -A: Data, -B: Data, f: B -> A -> B, xs: List<A>, acc: B) -> B:\n  match xs:\n    case Nil{}: acc\n    case Con{h, t}: List.foldl(q, A, B, f, t, f(acc)(h))\ndef List.foldr(-q: Data, -A: Data, -B: Data, f: A -> B -> B, xs: List<A>, acc: B) -> B:\n  match xs:\n    case Nil{}: acc\n    case Con{h, t}: f(h)(List.foldr(q, A, B, f, t, acc))\ndef List.any(-q: Data, -A: Data, f: A -> Bool, xs: List<A>) -> Bool:\n  match xs:\n    case Nil{}: False{}\n    case Con{h, t}: if f(h): True{} else: List.any(q, A, f, t)\ndef List.all(-q: Data, -A: Data, f: A -> Bool, xs: List<A>) -> Bool:\n  match xs:\n    case Nil{}: True{}\n    case Con{h, t}: if f(h): List.all(q, A, f, t) else: False{}\ndef List.find(-A: Data, f: A -> Bool, xs: List<A>) -> Maybe<A>:\n  match xs:\n    case Nil{}: None{}\n    case Con{h, t}: if f(h): Some{h} else: List.find(A, f, t)\ndef List.contains(-A: Data, eq: A -> A -> Bool, xs: List<A>, x: A) -> Bool:\n  match xs:\n    case Nil{}: False{}\n    case Con{h, t}: if eq(h)(x): True{} else: List.contains(A, eq, t, x)\n" ++
  "def List.merge(le: U32 -> U32 -> Bool, xs: List<U32>, ys: List<U32>) -> List<U32>:\n  match xs ys:\n    case Nil{} _: ys\n    case _ Nil{}: xs\n    case Con{x, xt} Con{y, yt}: if le(x)(y): Con{x, List.merge(le, xt, Con{y, yt})} else: Con{y, List.merge(le, Con{x, xt}, yt)}\ndef List.sort.pairs(le: U32 -> U32 -> Bool, xs: List<U32>) -> List<List<U32>>:\n  match xs:\n    case Nil{}: Nil{}\n    case Con{x, Nil{}}: Con{Con{x, Nil{}}, Nil{}}\n    case Con{x, Con{y, t}}: Con{if le(x)(y): Con{x, Con{y, Nil{}}} else: Con{y, Con{x, Nil{}}}, List.sort.pairs(le, t)}\ndef List.sort.pass(le: U32 -> U32 -> Bool, xss: List<List<U32>>) -> List<List<U32>>:\n  match xss:\n    case Nil{}: Nil{}\n    case Con{a, Nil{}}: Con{a, Nil{}}\n    case Con{a, Con{b, t}}: Con{List.merge(le, a, b), List.sort.pass(le, t)}\ndef List.sort.go(le: U32 -> U32 -> Bool, xss: List<List<U32>>) -> List<U32>:\n  match xss:\n    case Nil{}: Nil{}\n    case Con{a, Nil{}}: a\n    case _: List.sort.go(le, List.sort.pass(le, xss))\ndef List.sort(-A: Data, le: A -> A -> Bool, xs: List<A>) -> List<A>:\n  List.sort.go(le, List.sort.pairs(le, xs))\ndef List.for_each(-q: Data, -A: Data, f: A -> IO(Unit), xs: List<A>) -> IO(Unit):\n  match xs:\n    case Nil{}: IO.pure(Unit, Unit{})\n    case Con{h, t}: IO.bind(Unit, Unit, f(h), _ => List.for_each(q, A, f, t))\ndef List.show.go(f: U32 -> String, xs: List<U32>) -> String:\n  match xs:\n    case Nil{}: \"]\"\n    case Con{h, t}: String.append(\", \", String.append(f(h), List.show.go(f, t)))\ndef List.show(-q: Data, -A: Data, f: A -> String, xs: List<A>) -> String:\n  match xs:\n    case Nil{}: \"[]\"\n    case Con{h, t}: String.append(\"[\", String.append(f(h), List.show.go(f, t)))\ndef String.is_lt(a: String, b: String) -> Bool:\n  Cmp.is_lt(String.order(a, b))\ndef String.is_le(a: String, b: String) -> Bool:\n  Cmp.is_le(String.order(a, b))\ndef String.is_gt(a: String, b: String) -> Bool:\n  Cmp.is_gt(String.order(a, b))\ndef String.is_ge(a: String, b: String) -> Bool:\n  Cmp.is_ge(String.order(a, b))\n" ++
  "def String.ends_with(s: String, p: String) -> Bool:\n  String.starts_with(String.reverse(s), String.reverse(p))\ndef String.contains(s: String, p: String) -> Bool:\n  if String.starts_with(s, p): True{} else: match s:\n    case SNil{}: False{}\n    case SCon{_, t}: String.contains(t, p)\ndef String.take(s: String, n: Nat) -> String:\n  match s n:\n    case _ 0n: SNil{}\n    case SNil{} _: SNil{}\n    case SCon{h, t} 1n+p: SCon{h, String.take(t, p)}\ndef String.get(s: String, n: Nat) -> Maybe<Char>:\n  match s n:\n    case SNil{} _: None{}\n    case SCon{h, _} 0n: Some{h}\n    case SCon{_, t} 1n+p: String.get(t, p)\ndef String.to_list(s: String) -> List<Char>:\n  match s:\n    case SNil{}: Nil{}\n    case SCon{h, t}: Con{h, String.to_list(t)}\ndef String.from_list(cs: List<Char>) -> String:\n  match cs:\n    case Nil{}: SNil{}\n    case Con{h, t}: SCon{h, String.from_list(t)}\ndef String.concat(xs: List<String>) -> String:\n  match xs:\n    case Nil{}: SNil{}\n    case Con{h, t}: String.append(h, String.concat(t))\ndef String.join.go(xs: List<String>, h: String, sep: String) -> String:\n  match xs:\n    case Nil{}: h\n    case Con{x, t}: String.append(h, String.append(sep, String.join.go(t, x, sep)))\ndef String.join(xs: List<String>, sep: String) -> String:\n  match xs:\n    case Nil{}: SNil{}\n    case Con{h, t}: String.join.go(t, h, sep)\ndef String.split.push(c: Char, ps: List<String>) -> List<String>:\n  match ps:\n    case Nil{}: Con{SCon{c, SNil{}}, Nil{}}\n    case Con{h, t}: Con{SCon{c, h}, t}\ndef String.split(s: String, sep: Char) -> List<String>:\n  match s:\n    case SNil{}: Con{SNil{}, Nil{}}\n    case SCon{h, t}: if U32.is_eq(h, sep): Con{SNil{}, String.split(t, sep)} else: String.split.push(h, String.split(t, sep))\ndef String.lines(s: String) -> List<String>:\n  String.split(s, 10)\ndef String.repeat(s: String, n: Nat) -> String:\n  match n:\n    case 0n: SNil{}\n    case 1n+p: String.append(s, String.repeat(s, p))\ndef String.to_upper(s: String) -> String:\n  match s:\n    case SNil{}: SNil{}\n" ++
  "    case SCon{h, t}: SCon{Char.to_upper(h), String.to_upper(t)}\ndef String.to_lower(s: String) -> String:\n  match s:\n    case SNil{}: SNil{}\n    case SCon{h, t}: SCon{Char.to_lower(h), String.to_lower(t)}\ndef String.trim_start(s: String) -> String:\n  match s:\n    case SNil{}: SNil{}\n    case SCon{h, t}: if Char.is_space(h): String.trim_start(t) else: SCon{h, t}\ndef String.trim_end(s: String) -> String:\n  String.reverse(String.trim_start(String.reverse(s)))\ndef String.trim(s: String) -> String:\n  String.trim_end(String.trim_start(s))\ndef U32.MAX() -> U32:\n  4294967295\ndef U32.clamp(x: U32, lo: U32, hi: U32) -> U32:\n  U32.min(U32.max(x, lo), hi)\ndef U32.is_even(n: U32) -> Bool:\n  U32.is_zero(U32.and(n, 1))\ndef U32.pow(a: U32, n: Nat) -> U32:\n  match n:\n    case 0n: 1\n    case 1n+p: U32.mul(a, U32.pow(a, p))\ndef U32.popcount(n: U32) -> Nat:\n  a = U32.sub(n, U32.and(U32.shrn(n, 1n), 1431655765))\n  b = U32.add(U32.and(a, 858993459), U32.and(U32.shrn(a, 2n), 858993459))\n  c = U32.and(U32.add(b, U32.shrn(b, 4n)), 252645135)\n  U32.shrn(U32.mul(c, 16843009), 24n)\ndef U32.ctz(n: U32) -> Nat:\n  U32.popcount(U32.and(U32.not(n), U32.sub(n, 1)))\ndef Nat.div(a: Nat, b: Nat) -> Nat:\n  (q, r) = Nat.divmod(a, b)\n  q\ndef Nat.mod(a: Nat, b: Nat) -> Nat:\n  (q, r) = Nat.divmod(a, b)\n  r\ndef Nat.pow(a: Nat, n: Nat) -> Nat:\n  match n:\n    case 0n: 1\n    case 1n+p: __nat_mul(a, Nat.pow(a, p))\ndef F32.min(a: F32, b: F32) -> F32:\n  if F32.is_lt(a, b): a else: b\ndef F32.max(a: F32, b: F32) -> F32:\n  if F32.is_lt(a, b): b else: a\ndef F32.clamp(x: F32, lo: F32, hi: F32) -> F32:\n  F32.min(F32.max(x, lo), hi)\ndef F32.lerp(a: F32, b: F32, t: F32) -> F32:\n  if F32.is_eq(t, 0.0): a else: if F32.is_eq(t, 1.0): b else: F32.add(F32.mul(a, F32.sub(1.0, t)), F32.mul(b, t))\ndef F32.square(a: F32) -> F32:\n  F32.mul(a, a)\ndef F32.hypot(a: F32, b: F32) -> F32:\n  x = F32.abs(a)\n  y = F32.abs(b)\n  m = F32.max(x, y)\n  hi = F32.is_gt(m, F32.pow(2.0, 60.0))\n  lo = F32.is_lt(m, F32.pow(2.0, F32.neg(60.0)))\n" ++
  "  s = if hi: F32.pow(2.0, F32.neg(70.0)) else: if lo: F32.pow(2.0, 100.0) else: 1.0\n  u = if hi: F32.pow(2.0, 70.0) else: if lo: F32.pow(2.0, F32.neg(100.0)) else: 1.0\n  p = F32.mul(x, s)\n  q = F32.mul(y, s)\n  F32.mul(F32.sqrt(F32.add(F32.mul(p, p), F32.mul(q, q))), u)\ndef F32.round(a: F32) -> F32:\n  f = F32.floor(a)\n  r = F32.add(f, if F32.is_ge(F32.sub(a, f), 0.5): 1.0 else: 0.0)\n  if F32.is_eq(r, 0.0): F32.mul(a, 0.0) else: r\ndef F32.pi() -> F32:\n  F32.div(3141593.0, 1000000.0)\ndef F32.inf() -> F32:\n  F32.div(1.0, 0.0)\ndef F32.to_nat(a: F32) -> Nat:\n  p32 = F32.pow(2.0, 32.0)\n  p48 = F32.pow(2.0, 48.0)\n  if F32.is_gt(a, 0.0): if Bool.and(F32.is_ge(a, p32), F32.is_lt(a, p48)): __nat_add(__nat_mul(F32.to_u32(F32.div(a, p32)), __nat_mul(65536, 65536)), F32.to_u32(F32.mod(a, p32))) else: if F32.is_lt(a, p32): F32.to_u32(a) else: 0 else: 0\ndef Map.size(-q: Data, -V: Data, m: Map<V>) -> Nat:\n  match m:\n    case MTip{}: 0\n    case MLeaf{_, _}: 1\n    case MNode{_, l, r}: U32.add(Map.size(q, V, l), Map.size(q, V, r))\ndef Map.bit.u(x: U32, k: Nat) -> Bool:\n  U32.is_ne(U32.and(U32.shrn(x, k), 1), 0)\ndef Map.bit.go(s: String, ci: Nat, off: Nat) -> String & Bool:\n  match s:\n    case SNil{}: Tuple{SNil{}, False{}}\n    case SCon{c, t}: if Nat.is_eq(ci, 0): Tuple{SCon{c, t}, if Nat.is_eq(off, 0): True{} else: Map.bit.u(c, U32.sub(32, off))} else:\n      (t2, b) = Map.bit.go(t, Nat.sub(ci, 1), off)\n      Tuple{SCon{c, t2}, b}\ndef Map.bit(key: String, pos: Nat) -> String & Bool:\n  (ci, off) = Nat.divmod(pos, 33)\n  Map.bit.go(key, ci, off)\ndef Map.msb.u(n: Nat, x: U32) -> Nat:\n  match n:\n    case 0n: 0\n    case 1n+p: if U32.is_zero(x): 0 else: U32.add(1, Map.msb.u(p, U32.shr(x)))\ndef Array.set.fin(-T: Data, r: Array<T> & T) -> Array<T>:\n  (a, _) = r\n  a\ndef Array.map.go(n: Nat, i: U32, f: U32 -> U32, src: Array<U32>, dst: Array<U32>) -> Array<U32>:\n  match n:\n    case 0n: dst\n    case 1n+p:\n      (src2, v) = Array.get(U32, src, i)\n" ++
  "      Array.map.go(p, U32.add(i, 1), f, src2, Array.set(U32, dst, i, f(v)))\ndef Array.map(-T: Data, -U: Data, f: T -> U, a: Array<T>) -> Array<U>:\n  (a2, n) = Array.size(T, a)\n  (a3, v0) = Array.get(T, a2, 0)\n  d = if U32.is_le(n, 1): 0 else: U32.log2(n)\n  Array.map.go(U32.to_nat(n), 0, f, a3, Array.new(U, d, f(v0)))\ndef U32.hex.go(f: Nat, n: U32, acc: String) -> String:\n  match f:\n    case 0n: acc\n    case 1n+g: if U32.is_zero(n): acc else:\n      d = U32.and(n, 15)\n      U32.hex.go(g, U32.shrn(n, 4n), SCon{U32.add(U32.add(d, 48), U32.mul(Bool.to_u32(U32.is_gt(d, 9)), 39)), acc})\ndef U32.hex(a: U32) -> String:\n  U32.hex.go(8n, a, SNil{})\ndef Char.quote(q: U32, x: Char) -> String:\n  k = U32.add(U32.add(U32.add(U32.add(U32.mul(Bool.to_u32(U32.is_eq(x, 10)), 110), U32.mul(Bool.to_u32(U32.is_eq(x, 9)), 116)), U32.mul(Bool.to_u32(U32.is_eq(x, 13)), 114)), U32.mul(Bool.to_u32(U32.is_eq(x, 0)), 48)), U32.mul(Bool.to_u32(Bool.or(U32.is_eq(x, 92), U32.is_eq(x, q))), x))\n  raw = Bool.or(Bool.or(U32.is_lt(x, 32), U32.is_eq(x, 127)), Bool.or(Bool.and(U32.is_ge(x, 55296), U32.is_le(x, 57343)), U32.is_gt(x, 1114111)))\n  if U32.is_zero(k): if raw: SCon{92, SCon{117, SCon{123, String.append(U32.hex(x), SCon{125, SNil{}})}}} else: SCon{x, SNil{}} else: SCon{92, SCon{k, SNil{}}}\ndef String.quote.go(s: String, acc: String) -> String:\n  match s:\n    case SNil{}: String.reverse(SCon{34, acc})\n    case SCon{c, t}: String.quote.go(t, String.reverse.go(Char.quote(34, c), acc))\ndef String.quote(s: String) -> String:\n  String.quote.go(s, SCon{34, SNil{}})\ndef IO.die(-A: Data, code: U32, msg: String) -> IO(A):\n  IO.bind(Unit, Unit, IO.print_err(msg), _ => IO.exit(code))\ndef IO.write.strip(s: String) -> String:\n  match s:\n    case SNil{}: SNil{}\n    case SCon{c, SNil{}}: if U32.is_eq(c, 10): SNil{} else: SCon{c, SNil{}}\n    case SCon{c, t}: SCon{c, IO.write.strip(t)}\ndef IO.write(s: String) -> IO(Unit):\n  IO.print(IO.write.strip(s))\n"
def opt_foldl0(~A: Data,~S: Data,~f: A -> S -> S,b: List<&2,A>,+a: S) -> S:
  match b:
    case Nil{}: a
    case Con{+h,t}: opt_foldl0(~A,~S,~f,t,f(h,a))
def opt_foldl(~A: Data,~E: Data,~S: Data,~f: E -> A -> S -> S,+a: E,b: List<&2,A>,+c: S) -> S:
  chk_fold(~A,~S,~E,~f,a,b,c)
def opt_foldl2(~A: Data,~E1: Data,~E2: Data,~S: Data,~f: E1 -> E2 -> A -> S -> S,+a: E1,+b: E2,d: List<&2,A>,
  +c: S) -> S:
  match d:
    case Nil{}: c
    case Con{+h,t}: opt_foldl2(~A,~E1,~E2,~S,~f,a,b,t,f(a,b,h,c))
def opt_foldl3(~A: Data,~E1: Data,~E2: Data,~E3: Data,~S: Data,~f: E1 -> E2 -> E3 -> A -> S -> S,+a: E1,+b: E2,
  +c: E3,e: List<&2,A>,+d: S) -> S:
  match e:
    case Nil{}: d
    case Con{+h,t}: opt_foldl3(~A,~E1,~E2,~E3,~S,~f,a,b,c,t,f(a,b,c,h,d))
def opt_mapl0(~A: Data,~B: Data,~f: A -> B,a: List<&2,A>) -> List<&2,B>:
  match a:
    case Nil{}: Nil{}
    case Con{+h,t}: Con{f(h),opt_mapl0(~A,~B,~f,t)}
def opt_mapl(~A: Data,~E: Data,~B: Data,~f: E -> A -> B,+a: E,b: List<&2,A>) -> List<&2,B>:
  chk_map(~A,~B,~E,~f,a,b)
def opt_mapl2(~A: Data,~E1: Data,~E2: Data,~B: Data,~f: E1 -> E2 -> A -> B,+a: E1,+b: E2,c: List<&2,A>) -> List<&2,B>:
  chk_map2(~A,~B,~E1,~E2,~f,a,b,c)
def opt_alll(~A: Data,~E: Data,~f: E -> A -> Bool,+a: E,b: List<&2,A>) -> Bool: chk_all(~A,~E,~f,a,b)
def opt_alll2(~A: Data,~E1: Data,~E2: Data,~f: E1 -> E2 -> A -> Bool,+a: E1,+b: E2,c: List<&2,A>) -> Bool:
  match c:
    case Nil{}: True{}
    case Con{+h,t}: Bool.and(f(a,b,h),opt_alll2(~A,~E1,~E2,~f,a,b,t))
def opt_alll3(~A: Data,~E1: Data,~E2: Data,~E3: Data,~f: E1 -> E2 -> E3 -> A -> Bool,+a: E1,+b: E2,+c: E3,
  d: List<&2,A>) -> Bool:
  match d:
    case Nil{}: True{}
    case Con{+h,t}: Bool.and(f(a,b,c,h),opt_alll3(~A,~E1,~E2,~E3,~f,a,b,c,t))
type QA is Data:
  QA{name: String,arity: U32}
def lf0() -> List<&2,QA>:
  [QA{"SNil",0},QA{"SCon",2},QA{"WNil",0},QA{"WCon",2},QA{"Nil",0},QA{"Con",2},
    QA{"Tuple",2},QA{"Unit",0},QA{"None",0},QA{"Some",1},QA{"Fail",1},QA{"Done",1},
    QA{"Emit",2},QA{"Halt",1},QA{"True",0},QA{"LT",0},QA{"EQ",0},QA{"GT",0},
    QA{"False",0},QA{"Pair",2},QA{"Inl",1},QA{"Inr",1},QA{"ALeaf",1},QA{"ANode",2},
    QA{"MTip",0},QA{"MLeaf",2},QA{"MNode",3},QA{"Exit",1},QA{"IO.print",2},
    QA{"IO.print_err",2},QA{"IO.args",1},QA{"IO.now",1},QA{"File.open",3},QA{"File.read",3},
    QA{"File.size",2},QA{"File.write",3},QA{"File.write_bytes",3},QA{"File.close",2},
    QA{"__io_emit",0},QA{"File.read_bytes",3}]
def lb4(+a: SymTab,d: List<&2,QA>,+b: U32Map) -> U32Map:
  match d:
    case Nil{}: b
    case Con{QA{e,+c},t}:
      lb4(a,t,chk_maybe(U32,U32Map,symtab_lookup(a,e),b,s => um_set(b,s,c)))
def lfz() -> List<&2,QA>:
  [QA{"U32.add",1},QA{"U32.sub",2},QA{"U32.mul",3},QA{"U32.div",4},QA{"U32.mod",5},QA{"U32.and",6},QA{"Bool.and",
    6},QA{"U32.or",7},QA{"Bool.or",7},QA{"U32.xor",8},QA{"Bool.xor",8},QA{"U32.is_eq",11},QA{"U32.is_ne",
      12},QA{"U32.is_lt",13},QA{"U32.is_le",14},QA{"U32.is_gt",15},QA{"U32.is_ge",16},QA{"U32.min",
                17},QA{"U32.max",18},QA{"U32.inc",19},QA{"U32.dec",20},QA{"U32.is_zero",
    21},QA{"Bool.not",21},QA{"U32.shl",22},QA{"U32.shr",23},QA{"U32.shln",24},
   QA{"U32.shrn",25},QA{"U32.not",26},QA{"U32.from_nat",27},QA{"U32.to_nat",27},QA{"F32.bits",27},QA{"Bool.to_u32",
       27},QA{"Char.to_u32",27},QA{"Char.from_u32",27},QA{"__io_print",31},QA{"__io_print_err",
     32},QA{"__io_args",33},QA{"__io_now",34},QA{"__file_open",
       35},QA{"__file_read",36},QA{"__file_size",37},QA{"__file_write",38},QA{"__file_write_bytes",
     39},QA{"__file_close",54},QA{"__file_read_bytes",55},QA{"F32.add",40},QA{"F32.sub",41},QA{"F32.mul",42},
         QA{"F32.div",43},QA{"F32.is_eq",44},QA{"F32.is_ne",45},QA{"F32.is_lt",46},QA{"F32.is_le",
     47},QA{"F32.is_gt",48},QA{"F32.is_ge",49},QA{"F32.neg",50},QA{"F32.sqrt",51},QA{"U32.to_f32",52},QA{"F32.from_u32",
     52},QA{"F32.to_u32",53},QA{"Array.new",60},QA{"Array.get",61},QA{"Array.get_unchecked",
     61},QA{"Array.set",62},QA{"Array.set_unchecked",62},QA{"Array.swap",63},QA{"Array.size",64},QA{"Array.clone",
         65},QA{"U32.cmp",66},QA{"U32.log2",67},QA{"String.length",67},QA{"String.eq",67},QA{"String.is_empty",
         67},QA{"String.starts_with",67},QA{"Cmp.is_eq",67},
   QA{"F32.exp",137},QA{"F32.log",138},QA{"F32.log2",139},QA{"F32.log10",
     140},QA{"F32.sin",141},QA{"F32.cos",142},QA{"F32.tan",143},QA{"F32.asin",144},QA{"F32.acos",145},QA{"F32.atan",
           146},QA{"F32.sinh",147},QA{"F32.cosh",148},QA{"F32.tanh",149},QA{"F32.floor",
       150},QA{"F32.ceil",151},QA{"F32.trunc",152},QA{"F32.abs",153},QA{"F32.pow",154},QA{"F32.atan2",
           155},QA{"F32.mod",156},QA{"F32.show",160},QA{"F32.read",161},QA{"__nat_add",
             162},QA{"Nat.add",162},QA{"Nat.sub",163},QA{"__nat_mul",164},QA{"Nat.mul",164},QA{"Nat.double",
     165},QA{"Nat.cmp",166},QA{"Nat.is_lt",167},QA{"Nat.divmod",170},QA{"Array.atomic.add",177},QA{"Array.atomic.min",
       178},QA{"Array.atomic.max",179},QA{"Array.atomic.and",180},QA{"Array.atomic.or",181},QA{"Array.atomic.xor",182},
             QA{"Array.atomic.exch",183},QA{"Array.atomic.cas",184},QA{"Array.atomic.fadd",185},QA{"F32.from_nat",186}]
def leg() -> List<&2,QA>:
  [QA{"False",1},QA{"True",2},QA{"Zero",3},QA{"Succ",4},QA{"Chr",5},QA{"ALeaf",8},QA{"ANode",9},QA{"LT",10},
    QA{"EQ",11},QA{"GT",12},QA{"Pair",13},QA{"U32",14},QA{"Nat",15},QA{"F32",16},QA{"Char",17},QA{"Bool",18},
    QA{"WNil",19},QA{"WCon",20},QA{"Word",21}]
def lax(+a: U32Map,c: Expr) -> Bool:
  +b = chk_expr_sym1(c);Bool.and(U32.is_ne(b,0),U32.is_ge(um_get(a,U32.sub(b,1)),14))
def lci(+c: U32Map,e: Maybe<&2,Expr>) -> U32:
  match e:
    case None{}: 0
    case Some{EOp{5,a,b}}:
      U32.or(Bool.pick(U32,lax(c,a),2,0),Bool.pick(U32,lax(c,b),4,0))
    case Some{d}: Bool.to_u32(lax(c,d))
def lfh(+d: SymTab,+a: U32Map,j: Maybe<&2,Expr>) -> U32:
  match j:
    case Some{EApp{+f,Con{+h,Nil{}}}}:
      +i = chk_expr_sym1(f)
      b = Bool.and(U32.is_ne(i,0),
        Bool.and(b5k_str_eq(symtab_name(d,U32.sub(i,1)),"Array"),(+e = chk_expr_sym1(h);+g = Bool.pick(U32,
          U32.is_ne(e,0),um_get(a,U32.sub(e,1)),0);Bool.or(U32.is_eq(g,14),Bool.or(U32.is_eq(g,17),U32.is_eq(g,18))))))
      Bool.pick(U32,b,8,lci(a,Some{EApp{f,[h]}}))
    case c: lci(a,c)
def lcz(b: U32Map,a: Expr) -> U32:
  match a:
    case EVar{s}: Bool.to_u32(U32.is_ne(U32.and(um_get(b,s),8),0))
    case _: 0
def ldh(+c: Bool,+a: U32Map,g: List<&2,Param>,+d: U32,e: U32) -> U32:
  match g:
    case Nil{}: e
    case Con{Param{_,f,b,_},t}:
      ldh(c,a,t,U32.add(d,1),U32.or(e,Bool.pick(U32,Bool.and(Bool.pick(Bool,c,b,U32.is_eq(lci(a,f),1)),U32.is_lt(d,32)),
        U32.shln(1,U32.to_nat(d)),0)))
type QG is Data:
  QG{syms: SymTab,next_cid: U32,by_sym: U32Map,smask_by_sym: U32Map,single_by_sym: U32Map,
    arity_by_sym: U32Map,owner_by_sym: U32Map,ctors_rev: List<&2,IrCtor>}
def le7(-R: Type,a: SymRes,k: SymTab -> U32 -> R) -> R:
  SymRes{s,i} = a;k(s,i)
def lep(c: List<&2,QA>,i: QG) -> QG:
  match c i:
    case Nil{} _: i
    case Con{QA{+j,+n},t} QG{k,+d,b,e,+a,f,g,m}:
      le7(QG,symtab_intern(k,j),o => +h => (
        l = Bool.or(b5k_str_eq(j,"Tuple"),Bool.or(b5k_str_eq(j,"Pair"),b5k_str_eq(j,"Unit")));
        lep(t,QG{o,U32.add(d,1),um_set(b,h,U32.add(d,1)),e,
          Bool.pick(U32Map,l,um_set(a,h,1),a),um_set(f,h,U32.add(n,1)),g,Con{IrCtor{d,j,n,False{}},m}})))
def ldg(+f: U32Map,+g: U32,+m: Bool,r: List<&2,CtorDef>,p: QG) -> QG:
  match r p:
    case Nil{} a: a
    case Con{CtorDef{+c,_,+d},t} QG{+h,+l,+b,+i,+e,+j,+k,+n}:
      s = ldh(False{},f,d,0,0)
      +o = b5k_list_len(Param,d)
      +q = Bool.pick(U32Map,m,um_set(e,c,1),e)
      ldg(f,g,m,t,Bool.pick(QG,U32.is_ne(um_get(b,c),0),QG{h,l,b,i,q,j,um_set(k,c,U32.add(g,1)),n},
          QG{h,U32.add(l,1),um_set(b,c,U32.add(l,1)),um_set(i,c,s),q,um_set(j,c,U32.add(o,1)),
            um_set(k,c,U32.add(g,1)),Con{IrCtor{l,symtab_name(h,c),o,False{}},n}}))
def ldc(+a: U32Map,d: List<&2,TypeDef>,c: QG) -> QG:
  match d:
    case Nil{}: c
    case Con{TypeDef{b,_,_,Con{e,Nil{}}},t}:
      ldc(a,t,ldg(a,b,True{},[e],c))
    case Con{TypeDef{b,_,_,f},t}: ldc(a,t,ldg(a,b,False{},f,c))
type QD is Data:
  QD{syms: SymTab,ctor_by_sym: U32Map,ctor_smask: U32Map,ctor_single: U32Map,ctor_arity: U32Map,
    ctor_owner: U32Map,fn_by_sym: U32Map,fn_arity: U32Map,fn_emask: U32Map,sym_intr: U32Map,sym_kind: U32Map,
    main_fid: U32,main_pure: Bool,sym_io_bind: U32,sym_io_pure: U32,sym_str_app: U32,sym_tmp: U32,sym_arr_len: U32}
def lbm(e: QD) -> SymTab:
  QD{s,_,_,_,_,_,_,_,_,_,_,_,_,_,_,_,_,_} = e;s
def lae(e: QD,+w: U32) -> U32Map:
  QD{_,a,b,c,d,f,g,h,em,i,j,_,_,_,_,_,_,_} = e
  Bool.pick(U32Map,U32.is_lt(w,5),Bool.pick(U32Map,U32.is_zero(w),a,Bool.pick(U32Map,U32.is_eq(w,1),c,
    Bool.pick(U32Map,U32.is_eq(w,2),g,Bool.pick(U32Map,U32.is_eq(w,3),h,em)))),Bool.pick(U32Map,U32.is_eq(w,5),i,
    Bool.pick(U32Map,U32.is_eq(w,6),j,Bool.pick(U32Map,U32.is_eq(w,8),d,Bool.pick(U32Map,U32.is_eq(w,9),f,b)))))
def lcp(e: QD,+w: U32) -> U32:
  QD{_,_,_,_,_,_,_,_,_,_,_,_,_,_,_,b,a,c} = e
  Bool.pick(U32,U32.is_zero(w),a,Bool.pick(U32,U32.is_eq(w,1),c,b))
def lat(d: Nat,+c: U32,e: List<&2,Pat>) -> Bool:
  match d e:
    case Zero{} _: False{}
    case Succ{_} Nil{}: False{}
    case Succ{p} Con{PVar{s,_},t}: Bool.or(U32.is_eq(c,s),lat(p,c,t))
    case Succ{+p} Con{PCtr{_,f},t}: Bool.or(lat(p,c,f),lat(p,c,t))
    case Succ{p} Con{PPair{a,b},t}: lat(p,c,Con{a,Con{b,t}})
    case Succ{+p} Con{PList{g},t}: Bool.or(lat(p,c,g),lat(p,c,t))
    case Succ{p} Con{_,t}: lat(p,c,t)
type Q4 is Data:
  WB{e: Expr}
  WI{es: List<&2,Expr>}
  WM{cs: List<&2,Case>}
  WD{ss: List<&2,Stmt>}
def ldd(e: Expr) -> List<&2,Expr>:
  match e:
    case EApp{f,c}: Con{f,c}
    case ECtr{_,g}: g
    case EAnn{v,_}: [v]
    case EArrNew{d}: d
    case EArrGet{a,i}: [a,i]
    case EArrSet{a,i,v}: [a,i,v]
    case EOp{_,a,b}: [a,b]
    case EUnOp{_,a}: [a]
    case EPair{a,b}: [a,b]
    case EList{d}: d
    case _: Nil{}
def lac(i: Nat,+a: U32,j: Q4) -> U32:
  match i j:
    case Zero{} _: 0
    case Succ{_} WI{Nil{}}: 0
    case Succ{+p} WI{Con{h,t}}: U32.add(lac(p,a,WB{h}),lac(p,a,WI{t}))
    case Succ{_} WM{Nil{}}: 0
    case Succ{+p} WM{Con{Case{k,b},t}}:
      U32.max(Bool.pick(U32,lat(64n,a,k),0,lac(p,a,WB{b})),lac(p,a,WM{t}))
    case Succ{_} WD{Nil{}}: 0
    case Succ{+p} WD{Con{StBind{d,v},t}}:
      U32.add(lac(p,a,WB{v}),Bool.pick(U32,lat(64n,a,Con{d,Nil{}}),0,Bool.to_u32(U32.is_ne(lac(p,a,WD{t}),0))))
    case Succ{+p} WD{Con{StLet{d,v},t}}:
      U32.add(lac(p,a,WB{v}),Bool.pick(U32,lat(64n,a,Con{d,Nil{}}),0,lac(p,a,WD{t})))
    case Succ{p} WD{Con{StExpr{v},Nil{}}}: lac(p,a,WB{v})
    case Succ{+p} WD{Con{StExpr{v},Con{l,t}}}:
      U32.add(lac(p,a,WB{v}),Bool.to_u32(U32.is_ne(lac(p,a,WD{Con{l,t}}),0)))
    case Succ{+p} WD{Con{StRet{v},t}}:
      U32.add(lac(p,a,WB{v}),lac(p,a,WD{t}))
    case Succ{_} WB{EVar{s}}: Bool.to_u32(U32.is_eq(a,s))
    case Succ{p} WB{ELam{Nil{},b}}: lac(p,a,WB{b})
    case Succ{p} WB{ELam{Con{m,n},b}}:
      Bool.pick(U32,chk_any(~Param,~U32,~(s => o => U32.is_eq(chk_pm_sym(o),s)),a,Con{m,n}),0,
        Bool.to_u32(U32.is_ne(lac(p,a,WB{b}),0)))
    case Succ{+p} WB{ELet{d,v,b}}:
      U32.add(lac(p,a,WB{v}),Bool.pick(U32,lat(64n,a,Con{d,Nil{}}),0,lac(p,a,WB{b})))
    case Succ{+p} WB{EMat{e,q}}:
      U32.add(lac(p,a,WI{e}),lac(p,a,WM{q}))
    case Succ{+p} WB{EIf{c,t,f}}:
      U32.add(lac(p,a,WB{c}),U32.max(lac(p,a,WB{t}),lac(p,a,WB{f})))
    case Succ{p} WB{EDo{r}}: lac(p,a,WD{r})
    case Succ{p} WB{g}: lac(p,a,WI{ldd(g)})
def lc5(+a: SymTab,e: Expr) -> Bool:
  match e:
    case EVar{s}: b5k_chk_is_universe(symtab_name(a,s))
    case EAll{_,b}: lc5(a,b)
    case _: False{}
def lbn(c: SymTab,a: Expr,p: Param) -> Bool:
  match p:
    case Param{_,_,False{},_}: False{}
    case Param{b,Some{e},True{},_}:
      Bool.or(lc5(c,e),U32.is_zero(lac(U32.to_nat(2048),b,WB{a})))
    case Param{b,None{},True{},_}: U32.is_zero(lac(U32.to_nat(2048),b,WB{a}))
def lcx(+a: SymTab,+b: Expr,f: List<&2,Param>,+c: U32,d: U32) -> U32:
  match f:
    case Nil{}: d
    case Con{p,t}:
      e = Bool.pick(U32,Bool.and(lbn(a,b,p),U32.is_lt(c,32)),U32.shln(1,U32.to_nat(c)),0)
      lcx(a,b,t,U32.add(c,1),U32.or(d,e))
type QN is Data:
  QN{next_fid: U32,by_sym: U32Map,arity: U32Map,emask: U32Map,main_fid: U32,main_sym: U32}
def lfc(+c: SymTab,o: List<&2,Def>,n: QN) -> QN:
  match o n:
    case Nil{} _: n
    case Con{Def{+k,+d,_,+i,_,_},t} QN{+g,h,l,m,e,f}:
      +j = b5k_str_eq(symtab_name(c,k),"main")
      lfc(c,t,QN{U32.add(g,1),um_set(h,k,U32.add(g,1)),
        um_set(l,g,U32.add(opt_foldl2(~Param,~SymTab,~Expr,~U32,~(s => b => p => a => U32.add(a,Bool.pick(U32,lbn(s,b,
          p),0,1))),c,i,d,0),1)),
        um_set(m,g,lcx(c,i,d,0,0)),Bool.pick(U32,j,g,e),Bool.pick(U32,j,k,f)})
def la8(d: Nat,e: List<&2,Pat>,c: U32Map) -> U32Map:
  match d e:
    case Zero{} _: c
    case Succ{_} Nil{}: c
    case Succ{p} Con{PVar{s,_},t}: la8(p,t,um_set(c,s,1))
    case Succ{+p} Con{PCtr{_,f},t}: la8(p,t,la8(p,f,c))
    case Succ{p} Con{PPair{a,b},t}: la8(p,Con{a,Con{b,t}},c)
    case Succ{+p} Con{PList{g},t}: la8(p,t,la8(p,g,c))
    case Succ{p} Con{_,t}: la8(p,t,c)
def la6(k: Nat,+a: U32Map,+d: U32Map,l: Q4,e: List<&2,U32>) -> List<&2,U32>:
  match k l:
    case Zero{} _: e
    case Succ{_} WI{Nil{}}: e
    case Succ{+p} WI{Con{h,t}}: la6(p,a,d,WI{t},la6(p,a,d,WB{h},e))
    case Succ{_} WM{Nil{}}: e
    case Succ{+p} WM{Con{Case{m,g},t}}:
      la6(p,a,d,WM{t},la6(p,a,la8(32n,m,d),WB{g},e))
    case Succ{_} WD{Nil{}}: e
    case Succ{+p} WD{Con{StBind{i,v},t}}:
      la6(p,a,la8(32n,[i],d),WD{t},la6(p,a,d,WB{v},e))
    case Succ{+p} WD{Con{StLet{i,v},t}}:
      la6(p,a,la8(32n,[i],d),WD{t},la6(p,a,d,WB{v},e))
    case Succ{+p} WD{Con{StExpr{v},t}}: la6(p,a,d,WD{t},la6(p,a,d,WB{v},e))
    case Succ{+p} WD{Con{StRet{v},t}}: la6(p,a,d,WD{t},la6(p,a,d,WB{v},e))
    case Succ{_} WB{EVar{+s}}:
      +n = e
      Bool.pick(List<&2,U32>,Bool.and(U32.is_ne(um_get(a,s),0),
        Bool.and(U32.is_zero(um_get(d,s)),Bool.not(b5k_chk_u32_mem(n,s)))),Con{s,n},n)
    case Succ{p} WB{ELam{m,g}}: la6(p,a,opt_foldl0(~Param,~U32Map,~(p => b => um_set(b,chk_pm_sym(p),1)),m,d),WB{g},e)
    case Succ{+p} WB{ELet{i,v,g}}:
      la6(p,a,la8(32n,[i],d),WB{g},la6(p,a,d,WB{v},e))
    case Succ{+p} WB{EMat{o,q}}: la6(p,a,d,WM{q},la6(p,a,d,WI{o},e))
    case Succ{p} WB{EIf{c,t,f}}: la6(p,a,d,WI{[c,t,f]},e)
    case Succ{p} WB{EDo{r}}: la6(p,a,d,WD{r},e)
    case Succ{p} WB{j}: la6(p,a,d,WI{ldd(j)},e)
type QO is Data:
  QO{cid: U32,fid: U32,ncaps: U32}
type QI is Data:
  QI{next_fid: U32,next_cid: U32,ctors_rev: List<&2,IrCtor>,fns_rev: List<&2,IrFn>,entries_rev: List<&2,
    QO>,next_stat: U32,stats_rev: List<&2,U32>,str_map: RaVec<List<&2,StrEnt>>}
type QB is Data:
  QB{cur_fid: U32,next_reg: U32,next_blk: U32,cur_blk: U32,cur_ops: List<&2,IrOp>,blocks: List<&2,IrBlock>,
    sealed: Bool,res: U32,rlist: List<&2,U32>,vmap: U32Map,nvm: U32Map,merged: Bool,bank: QI}
def lm(a: QB) -> U32:
  QB{_,_,_,_,_,_,_,r,_,_,_,_,_} = a;r
def laz(a: QB) -> List<&2,U32>:
  QB{_,_,_,_,_,_,_,_,b,_,_,_,_} = a;b
def laf(c: QB,a: Bool) -> U32Map:
  QB{_,_,_,_,_,_,_,_,_,d,b,_,_} = c;Bool.pick(U32Map,a,b,d)
def la7(b: QB,a: Bool) -> Bool:
  QB{_,_,_,_,_,_,s,_,_,_,_,m,_} = b;Bool.pick(Bool,a,m,s)
def lgo(a: QB) -> QI:
  QB{_,_,_,_,_,_,_,_,_,_,_,_,b} = a;b
def lay(d: QB,r: U32) -> QB:
  QB{f,e,g,h,b,a,s,_,i,j,c,k,l} = d
  QB{f,e,g,h,b,a,s,r,i,j,c,k,l}
def ldf(d: QB,e: List<&2,U32>) -> QB:
  QB{f,g,h,i,b,a,s,r,_,j,c,k,l} = d
  QB{f,g,h,i,b,a,s,r,e,j,c,k,l}
def lak(d: QB,e: U32Map,b: U32Map) -> QB:
  QB{f,g,h,i,c,a,s,r,j,_,_,k,l} = d
  QB{f,g,h,i,c,a,s,r,j,e,b,k,l}
def lce(d: QB,e: Bool) -> QB:
  QB{f,g,h,i,b,a,s,r,j,k,c,_,l} = d
  QB{f,g,h,i,b,a,s,r,j,k,c,e,l}
def lc3(d: QB,e: QI) -> QB:
  QB{f,g,h,i,b,a,s,r,j,k,c,l,_} = d
  QB{f,g,h,i,b,a,s,r,j,k,c,l,e}
def laa(h: QB,+a: Bool) -> QB:
  QB{f,+c,+d,i,e,b,s,_,j,k,g,l,m} = h
  QB{f,Bool.pick(U32,a,c,U32.add(c,1)),Bool.pick(U32,a,U32.add(d,1),d),i,e,b,s,Bool.pick(U32,a,d,c),j,k,g,l,m}
def lad(d: QB,e: IrOp) -> QB:
  match d:
    case QB{f,g,h,i,b,a,False{},r,j,k,c,l,m}:
      QB{f,g,h,i,Con{e,b},a,False{},r,j,k,c,l,m}
    case s: s
def lap(g: QB,a: IrTerm) -> QB:
  match g:
    case QB{f,h,i,+e,c,b,False{},r,j,k,d,l,m}:
      QB{f,h,i,e,Nil{},Con{IrBlock{e,b5k_list_rev(IrOp,c),a},b},True{},r,j,k,d,l,m}
    case s: s
def lan(d: QB,a: U32) -> QB:
  QB{f,e,g,_,_,b,_,r,h,i,c,j,k} = d
  QB{f,e,g,a,Nil{},b,False{},r,h,i,c,j,k}
def lfu(b: List<&2,IrBlock>,l: QB) -> QB:
  match l:
    case QB{f,d,e,g,a,Nil{},s,r,h,i,c,j,k}:
      QB{f,d,e,g,a,Nil{},s,r,h,i,c,j,k}
    case QB{f,d,e,g,a,Con{m,n},s,r,h,i,c,j,k}:
      QB{f,d,e,g,a,b5k_list_app(IrBlock,b,Con{m,n}),s,r,h,i,c,j,k}
def lbj(e: QB,d: Bool,b: U32,v: U32,a: U32,c: Bool) -> QB:
  match d:
    case True{}: lce(e,c)
    case False{}: lce(lap(lad(e,ICopy{b,v}),TJmp{a}),True{})
def lc0(+a: Bool,k: Nat,b: QB,+r: U32) -> QB:
  match k:
    case 0n: b
    case 1n+p: lc0(a,p,lad(b,Bool.pick(IrOp,a,IKeep{r,r},ISink{r})),r)
type QL is Data:
  WA5{sym: U32,reg: U32,max_u: U32}
def leq(c: List<&2,U32>,+d: U32Map,+b: U32Map,+e: List<&2,Case>) -> List<&2,QL>:
  match c:
    case Nil{}: Nil{}
    case Con{+s,t}:
      +a = leq(t,d,b,e)
      chk_if(List<&2,QL>,U32.is_eq(um_get(b,s),1),_ => a,_ => (+f = lac(U32.to_nat(2048),s,WM{e});
          Bool.pick(List<&2,QL>,U32.is_zero(f),a,Con{WA5{s,lbb(d,s),f},a})))
def ldy(+c: U32Map,+a: U32Map,f: List<&2,Case>) -> List<&2,QL>:
  match f:
    case Con{+d,Con{+e,+t}}:
      b = la6(U32.to_nat(2048),c,UM0{},WM{Con{d,Con{e,t}}},Nil{})
      leq(b,c,a,Con{d,Con{e,t}})
    case _: Nil{}
def lba(b: List<&2,QL>,+c: QB,+e: List<&2,Pat>,+a: Expr) -> QB:
  match b:
    case Nil{}: c
    case Con{WA5{+s,+r,+f},t}:
      +g = Bool.pick(U32,lat(64n,s,e),0,lac(U32.to_nat(2048),s,WB{a}))
      d = Bool.pick(QB,U32.is_lt(g,f),lc0(False{},U32.to_nat(U32.sub(f,g)),c,r),c)
      lba(t,d,e,a)
def lbw(+a: Bool,e: List<&2,U32>,+f: QB,+k: U32Map,+b: U32Map,+c: Expr,+d: Expr) -> QB:
  match e:
    case Nil{}: f
    case Con{+s,t}:
      g = chk_if(QB,U32.is_eq(um_get(b,s),1),_ => f,_ => (+h = lac(U32.to_nat(2048),s,WB{c});
          +i = lac(U32.to_nat(2048),s,WB{d});
          +j = Bool.pick(U32,a,U32.min(h,i),Bool.pick(U32,U32.is_lt(h,i),U32.sub(i,h),0));
          lc0(False{},U32.to_nat(j),f,lbb(k,s))))
      lbw(a,t,g,k,b,c,d)
def la0(a: U32Map,c: U32) -> U32:
  +b = um_get(a,c);Bool.pick(U32,U32.is_le(b,9),b,0)
def ldv(c: QB,a: Bool,+v: U32) -> QB:
  +b = laa(c,False{})
  lad(b,Bool.pick(IrOp,a,IStatic{lm(b),v},IConst{lm(b),v}))
def lai(a: QB,v: U32) -> QB: ldv(a,False{},v)
def lam(e: QB,a: Bool,+b: U32,+c: List<&2,U32>) -> QB:
  +d = laa(e,False{})
  lad(d,Bool.pick(IrOp,a,IArrOp{[lm(d)],b,c},ICtor{lm(d),b,c}))
def lar(b: QB,a: U32,c: List<&2,U32>) -> QB: lam(b,False{},a,c)
def laj(f: QB,a: Bool,+c: U32,+d: U32,+e: U32) -> QB:
  +b = laa(f,False{})
  lad(b,Bool.pick(IrOp,a,ICmp{lm(b),c,d,e},IBin{lm(b),c,d,e}))
def ldl(h: QB,e: U32,f: U32,i: U32,j: U32) -> QB:
  +c = laa(h,True{})
  +d = laa(c,True{})
  +a = laa(d,True{})
  +b = laa(a,False{})
  +g = laa(lan(lap(lad(lan(lap(b,TBr{e,lm(c),lm(d)}),lm(c)),IConst{lm(b),0}),TJmp{lm(a)}),lm(d)),False{})
  lay(lan(lap(lad(lad(g,IBin{lm(g),f,i,j}),ICopy{lm(b),lm(g)}),TJmp{lm(a)}),lm(a)),lm(b))
def lbt(d: QB,b: U32,c: List<&2,U32>,k: U32) -> QB:
  +a = laa(d,False{})
  lar(lad(a,ICallClosure{lm(a),2,[k]}),b,b5k_list_app(U32,c,[lm(a)]))
def lby(b: Bool,f: QB,+e: U32,g: U32) -> QB:
  +a = lam(f,True{},78,[e,g])
  chk_if(QB,b,_ => (+c = lai(a,0);+d = laj(c,False{},16,lm(a),lm(c));
      lar(d,6,[e,lm(d)])),_ => lar(a,6,[e,lm(a)]))
def lel(i: QB,+a: U32,m: List<&2,U32>) -> QB:
  match a m:
    case 63 Con{b,Con{d,Con{p,Nil{}}}}: (+f = laa(i,False{});+g = laa(f,False{});+k = laa(lad(g,IArrOp{[lm(f),lm(g)],
      74,[b,d,p]}),False{});lad(k,ICtor{lm(k),6,[lm(f),lm(g)]}))
    case 55 Con{b,Con{d,Con{p,Nil{}}}}: lbt(i,39,[b,d],p)
    case _ Con{+b,Con{+d,Con{+p,Nil{}}}}:
      +c = i
      Bool.pick(QB,Bool.or(U32.is_eq(a,62),U32.is_eq(a,68)),lam(c,True{},Bool.pick(U32,U32.is_eq(a,62),73,79),[b,d,p]),
        Bool.pick(QB,Bool.and(U32.is_ge(a,35),U32.is_le(a,39)),lbt(c,U32.sub(a,3),[b,d],p),lai(c,0)))
    case 30 Con{+b,Con{+d,Nil{}}}:
      +j = laa(i,False{})
      ldl(lad(j,ICmp{lm(j),B5K_CMP_LT(),b,d}),lm(j),B5K_OP_SUB(),b,d)
    case 54 Con{b,Con{d,Nil{}}}: lbt(i,37,[b],d)
    case 60 Con{b,Con{d,Nil{}}}: lam(i,True{},71,[b,d])
    case 61 Con{+b,Con{d,Nil{}}}: lby(False{},i,b,d)
    case 69 Con{+b,Con{d,Nil{}}}: lby(True{},i,b,d)
    case _ Con{+b,Con{+d,Nil{}}}:
      +c = i
      +h = U32.is_ge(a,40)
      +e = Bool.pick(Bool,h,U32.is_ge(a,44),U32.is_gt(a,10))
      n = Bool.pick(U32,h,Bool.pick(U32,e,38,30),Bool.pick(U32,e,11,1))
      chk_if(QB,Bool.or(U32.is_eq(a,17),U32.is_eq(a,18)),_ => (+q = laa(c,False{});
          +o = laa(lad(q,ICmp{lm(q),Bool.pick(U32,U32.is_eq(a,17),B5K_CMP_LT(),B5K_CMP_GT()),b,d}),True{});
          +t = laa(o,True{});+r = laa(t,True{});+s = laa(r,False{});
          u = lap(lad(lan(lap(s,TBr{lm(q),lm(o),lm(t)}),lm(o)),ICopy{lm(s),b}),TJmp{lm(r)});
          lay(lan(lap(lad(lan(u,lm(t)),ICopy{lm(s),d}),TJmp{lm(r)}),lm(r)),lm(s))),
        _ => chk_if(QB,Bool.or(U32.is_eq(a,24),U32.is_eq(a,25)),_ => (+q = lai(c,32);+o = laa(q,False{});
            ldl(lad(o,ICmp{lm(o),B5K_CMP_GE(),d,lm(q)}),lm(o),
              Bool.pick(U32,U32.is_eq(a,25),B5K_OP_SHR(),B5K_OP_SHL()),b,d)),
          _ => Bool.pick(QB,Bool.or(U32.is_eq(a,28),U32.is_eq(a,29)),
            laj(c,False{},Bool.pick(U32,U32.is_eq(a,28),B5K_OP_SHL(),B5K_OP_SHR()),b,d),
            Bool.pick(QB,Bool.or(U32.is_eq(a,31),Bool.or(U32.is_eq(a,32),U32.is_eq(a,37))),lbt(c,U32.sub(a,3),[b],d),
              laj(c,e,U32.sub(a,n),b,d)))))
    case 26 Con{b,Nil{}}: (+su = laa(i,False{});lad(su,IUn{lm(su),1,b}))
    case 27 Con{b,Nil{}}: lay(i,b)
    case _ Con{+b,Nil{}}:
      +c = i
      +l = U32.is_eq(a,21)
      +j = lai(c,Bool.pick(U32,l,0,1))
      v = Bool.pick(U32,U32.is_eq(a,19),B5K_OP_ADD(),Bool.pick(U32,U32.is_eq(a,20),B5K_OP_SUB(),
          Bool.pick(U32,U32.is_eq(a,22),B5K_OP_SHL(),Bool.pick(U32,U32.is_eq(a,23),B5K_OP_SHR(),B5K_CMP_EQ()))))
      Bool.pick(QB,Bool.or(U32.is_eq(a,33),U32.is_eq(a,34)),lbt(c,U32.sub(a,3),Nil{},b),
        Bool.pick(QB,Bool.or(U32.is_eq(a,64),U32.is_eq(a,65)),
          (+f = laa(c,False{});+g = laa(f,False{});+k = laa(lad(g,IArrOp{[lm(f),lm(g)],U32.add(a,11),[b]}),
            False{});lad(k,ICtor{lm(k),6,[lm(f),lm(g)]})),
          Bool.pick(QB,Bool.and(U32.is_ge(a,50),U32.is_le(a,53)),(+su = laa(c,False{});lad(su,IUn{lm(su),U32.sub(a,
            48),b})),
            laj(j,l,v,b,lm(j)))))
    case _ _: lai(i,0)
def low_if(-A: Data,c: Bool,t: U32 -> A,f: U32 -> A) -> A: chk_if(A,c,t,f)
def lbv(+d: QB,+b: U32,+a: List<&2,U32>) -> QB:
  match b a:
    case 153 Con{e,Nil{}}:
      +c = lai(d,2147483647);laj(c,False{},B5K_OP_AND(),e,lm(c))
    case _ _:
      Bool.pick(QB,U32.is_ge(b,100),lam(d,True{},b,a),lel(d,b,a))
def lbh(n: Nat,c: QB,a: List<&2,U32>) -> QB:
  match n:
    case 0n: ldf(c,b5k_list_rev(U32,a))
    case 1n+p: (+b = laa(c,False{});lbh(p,b,Con{lm(b),a}))
def lal(c: Nat,d: List<&2,Pat>) -> Bool:
  match c d:
    case 0n _: False{}
    case _ Nil{}: False{}
    case 1n+p Con{PWild{},t}: lal(p,t)
    case 1n+p Con{PVar{_,_},t}: lal(p,t)
    case 1n+p Con{PPair{a,b},t}: lal(p,Con{a,Con{b,t}})
    case 1n+_ Con{_,_}: True{}
def lav(g: QB,e: U32,r: U32,f: U32,a: U32) -> QB:
  +b = laa(g,False{})
  +c = laa(lad(b,IConst{lm(b),f}),False{})
  +d = laa(lad(c,ICmp{lm(c),e,r,lm(b)}),True{})
  lan(lap(d,TBr{lm(c),lm(d),a}),lm(d))
def lcg(+b: QB,a: Bool,+r: U32) -> QB:
  lay(Bool.pick(QB,a,lad(b,IKeep{r,r}),b),r)
def lbd(n: Nat,+a: U32,+b: U32) -> List<&2,U32>:
  match n:
    case 0n: Nil{}
    case 1n+p:
      c = Bool.to_u32(Bool.and(U32.is_lt(b,32),U32.is_ne(U32.and(U32.shrn(a,U32.to_nat(b)),1),0)))
      Con{c,lbd(p,a,U32.add(b,1))}
type QJ is Data:
  WC{st: QB,ps: List<&2,Pat>,regs: List<&2,U32>,scs: List<&2,U32>,trs: List<&2,U32>}
def lbo(e: QB,b: Bool,+r: U32,+a: U32) -> QB:
  +d = laa(e,True{})
  +c = lm(d)
  lan(lap(d,Bool.pick(IrTerm,b,TBr{r,c,a},TBr{r,a,c})),c)
def la5(e: Bool,c: QB,r: U32,f: U32,b: U32,d: U32) -> QB:
  match e f:
    case False{} _: c
    case True{} 0:
      +a = laa(c,False{})
      lav(lad(a,ITag{lm(a),r}),B5K_CMP_EQ(),lm(a),b,d)
    case True{} g: lav(c,B5K_CMP_EQ(),U32.sub(g,1),b,d)
def lcu(a: Bool,c: QB,+r: U32,b: U32) -> QB:
  match a b:
    case True{} _: c
    case False{} 0: lad(c,ISink{r})
    case False{} 1: c
    case False{} n: lc0(True{},U32.to_nat(U32.sub(n,1)),c,r)
type Q2 is Data:
  WAQ{k: U32}
  WAM{k: U32,inner: Pat}
def lff(e: Nat,+a: U32Map,+k: U32,p: Pat) -> Q2:
  match e p:
    case 0n b: WAM{k,b}
    case 1n+_ PNum{v}: WAQ{U32.add(k,v)}
    case 1n+_ PCtr{+c,Nil{}}:
      Bool.pick(Q2,U32.is_eq(la0(a,c),3),WAQ{k},WAM{k,PCtr{c,Nil{}}})
    case 1n+f PCtr{+c,Con{+d,Nil{}}}:
      Bool.pick(Q2,U32.is_eq(la0(a,c),4),lff(f,a,U32.add(k,1),d),WAM{k,PCtr{c,[d]}})
    case 1n+_ b: WAM{k,b}
def lez(p: Pat,a: Expr) -> Bool:
  match p:
    case PWild{}: True{}
    case PVar{s,_}: U32.is_zero(lac(U32.to_nat(2048),s,WB{a}))
    case _: False{}
def lfp(o: Q2,+l: QB,+m: List<&2,Pat>,+r: U32,+n: List<&2,U32>,+b: List<&2,U32>,
  +c: List<&2,U32>,f: Expr,+a: U32,d: Bool) -> QJ:
  match o:
    case WAQ{k}: WC{Bool.pick(QB,d,lav(l,B5K_CMP_EQ(),r,k,a),l),m,n,b,c}
    case WAM{+k,+g}:
      +e = l
      +h = Bool.pick(QB,d,Bool.pick(QB,U32.is_eq(k,1),lbo(e,True{},r,a),lav(e,B5K_CMP_GE(),r,k,a)),e)
      +i = lai(h,k);+j = laj(i,False{},15,r,lm(i))
      Bool.pick(QJ,lez(g,f),WC{h,m,n,b,c},WC{j,Con{g,m},Con{lm(j),n},Con{1,b},Con{0,c}})
def ldk(b: U32Map,a: Bool,e: List<&2,Pat>) -> Bool:
  match a e:
    case True{} Con{PCtr{+c,_},d}:
      +k = um_get(b,c)
      Bool.and(Bool.and(U32.is_ne(k,8),U32.is_ne(k,9)),lal(16n,Con{PCtr{c,Nil{}},d}))
    case True{} Con{+f,d}: lal(16n,Con{f,d})
    case _ _: False{}
def ld4(+e: U32,+l: QD,+m: QB,+n: U32,+g: List<&2,Pat>,+k: List<&2,Pat>,+r: U32,
  +t: List<&2,U32>,+o: U32,+b: List<&2,U32>,+p: U32,+c: List<&2,U32>,+d: U32,+a: Bool) -> QJ:
  low_if(QJ,ldk(lae(l,6),a,k),_ => WC{m,b5k_list_app(Pat,k,[PCtr{n,g}]),b5k_list_app(U32,t,[r]),
      b5k_list_app(U32,b,[o]),b5k_list_app(U32,c,[p])},_ => (+q = Bool.pick(U32,U32.is_eq(e,8),1,2);
      +h = lam(m,True{},U32.add(200,e),[r]);
      +s = Bool.pick(QB,a,lbo(h,True{},lm(h),d),m);
      +i = lcg(s,Bool.and(a,Bool.or(lal(16n,g),lal(16n,k))),r);
      +j = lbh(U32.to_nat(q),i,Nil{});
      +f = laz(j);
      WC{lad(j,IArrOp{f,U32.add(210,e),[lm(i)]}),b5k_list_app(Pat,g,k),b5k_list_app(U32,f,t),
        b5k_list_app(U32,lbd(U32.to_nat(q),0,0),b),b5k_list_app(U32,lbd(U32.to_nat(q),0,0),c)}))
def lfo(+d: U32,+f: QD,+h: QB,+i: U32,+w: List<&2,Pat>,+j: List<&2,Pat>,+r: U32,
  +k: List<&2,U32>,+p: U32,+a: List<&2,U32>,+o: U32,+b: List<&2,U32>,+t: Expr,+e: U32,+c: Bool) -> QJ:
  match d w:
    case 4 Con{q,Nil{}}:
      lfp(lff(U32.to_nat(1024),lae(f,6),1,q),h,j,r,k,a,b,t,e,c)
    case 4 _:
      +g = lai(Bool.pick(QB,c,lbo(h,True{},r,e),h),1)
      +l = laj(g,False{},15,r,lm(g))
      WC{l,b5k_list_app(Pat,w,j),Con{lm(l),k},Con{1,a},Con{0,b}}
    case 20 _:
      +s = lai(h,1)
      +g = laj(s,False{},B5K_OP_AND(),r,lm(s))
      +l = laj(g,False{},B5K_OP_SHR(),r,lm(s))
      WC{l,b5k_list_app(Pat,w,j),Con{lm(g),Con{lm(l),k}},Con{1,Con{1,a}},Con{0,Con{0,b}}}
    case 19 _: WC{h,j,k,a,b}
    case _ Nil{}:
      Bool.pick(QJ,Bool.or(U32.is_eq(d,1),Bool.or(U32.is_eq(d,2),U32.is_eq(d,3))),
        WC{Bool.pick(QB,c,lbo(h,U32.is_eq(d,2),r,e),h),j,k,a,b},
        Bool.pick(QJ,Bool.or(U32.is_eq(d,5),Bool.or(U32.is_eq(d,14),U32.is_eq(d,16))),
          WC{h,j,Con{r,k},Con{1,a},Con{0,b}},Bool.pick(QJ,Bool.or(U32.is_eq(d,8),U32.is_eq(d,9)),
            ld4(d,f,h,i,Nil{},j,r,k,p,a,o,b,e,c),WC{la5(Bool.and(c,U32.is_zero(um_get(lae(f,1),i))),h,r,o,
              lbb(lae(f,0),i),e),j,k,a,b})))
    case _ +m:
      low_if(QJ,Bool.or(U32.is_eq(d,1),Bool.or(U32.is_eq(d,2),U32.is_eq(d,3))),
        _ => WC{Bool.pick(QB,c,lbo(h,U32.is_eq(d,2),r,e),h),j,k,a,b},
      _ => low_if(QJ,Bool.or(U32.is_eq(d,5),Bool.or(U32.is_eq(d,14),U32.is_eq(d,16))),
        _ => WC{h,b5k_list_app(Pat,m,j),Con{r,k},Con{1,a},Con{0,b}},
      _ => low_if(QJ,Bool.or(U32.is_eq(d,8),U32.is_eq(d,9)),_ => ld4(d,f,h,i,m,j,r,k,p,a,o,b,e,c),
      _ => (+u = lbb(lae(f,0),i);
        +x = b5k_list_len(Pat,m);
        y = Bool.pick(U32,U32.is_eq(u,6),U32.shrn(p,1n),um_get(lae(f,7),i));
        +v = lcg(la5(Bool.and(c,U32.is_zero(um_get(lae(f,1),i))),h,r,o,u,e),
          Bool.and(c,Bool.or(lal(16n,m),lal(16n,j))),r);
        +g = lbh(U32.to_nat(x),v,Nil{});
        +n = laz(g);
        WC{lad(g,ITake{n,lm(v)}),b5k_list_app(Pat,m,j),b5k_list_app(U32,n,k),b5k_list_app(U32,lbd(U32.to_nat(x),y,0),a),
            b5k_list_app(U32,lbd(U32.to_nat(x),0,0),b)}))))
def lf3(g: QB,r: U32,h: List<&2,Pat>,i: List<&2,U32>,e: U32,f: U32,a: List<&2,U32>,b: List<&2,U32>) -> QJ:
  +c = laa(g,False{})
  +d = laa(c,False{})
  WC{lad(d,ITake{[lm(c),lm(d)],r}),h,Con{lm(c),Con{lm(d),i}},Con{e,Con{f,a}},Con{0,Con{0,b}}}
def lgi(+t: QD,+l: QB,w: Pat,+m: List<&2,Pat>,+r: U32,n: List<&2,U32>,+i: U32,
  e: List<&2,U32>,q: U32,f: List<&2,U32>,o: Expr,g: U32,+d: Bool) -> QJ:
  match w:
    case PWild{}:
      +k = l
      WC{Bool.pick(QB,Bool.or(d,U32.is_eq(i,1)),k,lad(k,ISink{r})),m,n,e,f}
    case PVar{+j,_}:
      +p = lac(U32.to_nat(2048),j,WB{o})
      +s = lcu(Bool.or(U32.is_eq(i,1),Bool.and(d,U32.is_zero(p))),l,r,p)
      WC{lak(s,um_set(laf(s,False{}),j,U32.add(r,1)),um_set(laf(s,True{}),j,i)),m,n,e,f}
    case PNum{v}: WC{Bool.pick(QB,d,lav(l,B5K_CMP_EQ(),r,v,g),l),m,n,e,f}
    case PChr{c}: WC{Bool.pick(QB,d,lav(l,B5K_CMP_EQ(),r,c,g),l),m,n,e,f}
    case PPair{+a,+b}:
      +k = lcg(l,Bool.and(d,Bool.or(lal(16n,[a,b]),lal(16n,m))),r)
      lf3(k,lm(k),Con{a,Con{b,m}},n,Bool.to_u32(U32.is_ne(U32.and(i,2),0)),Bool.to_u32(U32.is_ne(U32.and(i,4),0)),e,f)
    case PList{Nil{}}: WC{la5(d,l,r,q,4,g),m,n,e,f}
    case PList{Con{h,x}}:
      +u = lcg(la5(d,l,r,q,5,g),d,r)
      lf3(u,lm(u),Con{h,Con{PList{x},m}},n,0,0,e,f)
    case PCtr{+j,+y}:
      lfo(um_get(lae(t,6),j),t,l,j,y,m,r,n,i,e,q,f,o,g,d)
def lc9(b: List<&2,U32>,a: QB) -> QB:
  match b:
    case Nil{}: a
    case Con{r,t}: lc9(t,lad(a,ISink{r}))
def ldb(b: Bool,r: U32,a: List<&2,U32>) -> List<&2,U32>:
  match b:
    case True{}: Con{r,a}
    case False{}: a
def lfq(+g: QD,+c: Bool,l: Pat,+h: List<&2,Pat>) -> Bool:
  match c l:
    case False{} _: False{}
    case True{} PPair{a,b}: Bool.or(lal(16n,[a,b]),lal(16n,h))
    case True{} PList{Con{_,_}}: True{}
    case True{} PCtr{i,+j}:
      +k = um_get(lae(g,6),i)
      +e = Bool.or(U32.is_eq(k,8),U32.is_eq(k,9))
      +f = Bool.or(Bool.and(U32.is_ge(k,1),U32.is_le(k,5)),
        Bool.or(U32.is_eq(k,14),Bool.or(U32.is_eq(k,16),Bool.or(U32.is_eq(k,19),U32.is_eq(k,20)))))
      +d = Bool.or(lal(16n,j),lal(16n,h))
      Bool.pick(Bool,e,Bool.and(Bool.not(ldk(lae(g,6),True{},h)),d),
        Bool.and(Bool.not(f),Bool.and(U32.is_gt(b5k_list_len(Pat,j),0),d)))
    case True{} _: False{}
def lb5(n: Nat,d: List<&2,U32>,a: List<&2,U32>) -> List<&2,IrOp>:
  match n d a:
    case 0n _ _: Nil{}
    case 1n+p Con{r,b} Con{1,c}: lb5(p,b,c)
    case 1n+p Con{r,b} Con{_,c}: Con{ISink{r},lb5(p,b,c)}
    case _ _ _: Nil{}
type Q1 is Data:
  WN{step: QJ,fb: U32,cblks: List<&2,IrBlock>}
def lfg(g: List<&2,IrOp>,i: QB,j: List<&2,Pat>,c: List<&2,U32>,d: List<&2,U32>,
  e: List<&2,U32>,+a: U32,b: List<&2,IrBlock>) -> Q1:
  match g:
    case Nil{}: WN{WC{i,j,c,d,e},a,b}
    case Con{h,t}:
      +f = laa(i,True{})
      +k = lm(f)
      WN{WC{f,j,c,d,e},k,Con{IrBlock{k,Con{h,t},TJmp{a}},b}}
def lf9(b: Bool,g: QJ,e: U32,a: U32,c: List<&2,IrBlock>) -> Q1:
  match b g:
    case False{} s: WN{s,a,c}
    case True{} WC{k,l,+d,+h,i}:
      +f = U32.sub(b5k_u32_list_len(d),e)
      j = lb5(U32.to_nat(f),d,h)
      lfg(j,k,l,d,h,i,a,c)
def la1(v: Nat,+j: QD,fw: Q1,g: List<&2,U32>,+h: Expr,+a: Bool) -> QB:
  match v fw:
    case 1n+p WN{WC{n,Con{PWild{},s},Con{+r,t},Con{+i,b},Con{_,c}},u,d}:
      +f = U32.is_eq(i,1)
      k = lcu(Bool.or(a,f),n,r,0)
      e = ldb(Bool.and(a,Bool.not(f)),r,g)
      la1(p,j,WN{WC{k,s,t,b,c},u,d},e,h,a)
    case 1n+p WN{WC{n,Con{PVar{+o,_},s},Con{+r,t},Con{+i,b},Con{_,c}},u,d}:
      +m = lac(U32.to_nat(2048),o,WB{h})
      +f = U32.is_eq(i,1)
      +l = Bool.and(a,Bool.and(U32.is_zero(m),Bool.not(f)))
      +k = lcu(Bool.or(f,l),n,r,m)
      w = lak(k,um_set(laf(k,False{}),o,U32.add(r,1)),um_set(laf(k,True{}),o,i))
      e = ldb(l,r,g)
      la1(p,j,WN{WC{w,s,t,b,c},u,d},e,h,a)
    case 1n+p WN{WC{n,Con{+z,+s},Con{+r,+t},Con{i,b},Con{x,c}},+u,d}:
      +dk = lfq(j,a,z,s)
      e = ldb(dk,r,g)
      q = lgi(j,n,z,s,r,t,i,b,x,c,h,u,a)
      y = lf9(dk,q,b5k_u32_list_len(t),u,d)
      la1(p,j,y,e,h,a)
    case _ WN{WC{n,_,_,_,_},_,d}: lfu(d,lc9(g,n))
def lbu(d: Nat,f: QD,h: QB,i: List<&2,Pat>,+c: List<&2,U32>,g: List<&2,U32>,e: Expr,a: U32,b: Bool) -> QB:
  la1(d,f,WN{WC{h,i,c,g,lbd(U32.to_nat(b5k_u32_list_len(c)),0,0)},a,Nil{}},Nil{},e,b)
def lb8(a: List<&2,U32>,e: QB,b: U32) -> QB:
  match a:
    case Nil{}: lay(e,b)
    case Con{f,t}:
      +c = laa(e,False{})
      +d = lm(c)
      lb8(t,lad(c,ICallDirect{d,0,[b,f]}),d)
def lec(a: List<&2,U32>,c: QB) -> QB:
  match a:
    case Nil{}: lar(c,4,Nil{})
    case Con{h,t}: (+b = lec(t,c);lar(b,5,[h,lm(b)]))
def lde(s: String,d: QB) -> QB:
  match s:
    case SNil{}: lar(d,0,Nil{})
    case SCon{c,t}:
      +a = lde(t,d)
      +b = lai(a,Char.to_u32(c))
      lar(b,1,[lm(b),lm(a)])
def ld5(s: String,+a: U32,b: List<&2,U32>) -> U32 & List<&2,U32>:
  match s:
    case SNil{}: (a,b)
    case SCon{c,SNil{}}: (U32.add(a,2),Con{2147483648,Con{Char.to_u32(c),b}})
    case SCon{c,SCon{e,f}}:
      +d = U32.add(a,2)
      ld5(SCon{e,f},d,Con{U32.add(2147483649,d),Con{Char.to_u32(c),b}})
def ld8(-A: Data,-B: Data,-R: Type,p: A & B,k: A -> B -> R) -> R:
  (a,b) = p;k(a,b)
def lek(s: String) -> Bool:
  match s:
    case SNil{}: False{}
    case SCon{c,t}: Bool.or(U32.is_ge(Char.to_u32(c),2147483648),lek(t))
def lgn(a: QB) -> U32:
  QB{_,_,_,_,_,_,_,_,_,_,_,_,QI{_,b,_,_,_,_,_,_}} = a;b
def lgg(s: String,+b: QB) -> QB:
  match s:
    case SNil{}: lar(b,0,Nil{})
    case SCon{+c,+t}:
      QB{_,_,_,_,_,_,_,_,_,_,_,_,QI{+f,+g,+i,+j,+k,+a,+l,+e}} = b
      +d: String = SCon{c,t}
      low_if(QB,lek(d),_ => lde(d,b),_ => (+h = strmap_get(e,d);
          low_if(QB,U32.is_zero(h),_ => low_if(QB,U32.is_lt(a,524288),_ => ld8(U32,List<&2,U32>,QB,
                ld5(d,U32.add(a,1),Con{U32.add(2147483649,U32.add(a,1)),l}),m => n => ldv(lc3(b,
                  QI{f,g,i,j,k,m,n,strmap_set(e,d,U32.add(a,1))}),True{},a)),_ => lde(d,lc3(b,QI{f,g,i,j,k,a,l,e}))),
            _ => ldv(lc3(b,QI{f,g,i,j,k,a,l,e}),True{},U32.sub(h,1)))))
def ldm(d: List<&2,Expr>,+a: U32,+c: U32) -> List<&2,Expr>:
  match d:
    case Nil{}: Nil{}
    case Con{h,t}:
      +b = ldm(t,a,U32.add(c,1))
      Bool.pick(List<&2,Expr>,Bool.and(U32.is_lt(c,32),U32.is_ne(U32.and(U32.shrn(a,U32.to_nat(c)),1),0)),b,Con{h,b})
def lei(+g: QB,+d: U32,+c: List<&2,U32>,+a: Bool) -> QB:
  QB{f,_,_,_,_,_,_,_,_,_,_,_,_} = g
  +e = laa(g,False{})
  +b = lad(e,ICallDirect{lm(e),d,c})
  Bool.pick(QB,Bool.and(a,U32.is_eq(d,f)),lay(lap(g,TTailCall{d,c}),0),
    Bool.pick(QB,Bool.and(a,U32.is_le(b5k_u32_list_len(c),5)),lay(lap(b,TRet{lm(e)}),0),b))
def le2(+k: QD,s: QB,+j: U32,+l: U32) -> QB:
  QD{_,_,_,_,_,_,m,_,_,_,_,_,_,_,_,a,_,_} = k
  +i = lar(s,0,Nil{})
  +d = laa(i,False{})
  +e = laa(lad(d,ICmp{lm(d),B5K_CMP_EQ(),j,lm(i)}),True{})
  +f = laa(e,True{})
  +g = laa(f,True{})
  +h = laa(g,True{})
  +b = laa(h,True{})
  +c = laa(b,False{})
  +n = laa(lan(lap(lad(lan(lap(c,TBr{lm(d),lm(e),lm(f)}),lm(e)),ICopy{lm(c),l}),TJmp{lm(b)}),lm(f)),False{})
  +r = lai(lad(n,ITag{lm(n),j}),1)
  +o = laa(r,False{})
  +p = laa(lan(lap(lad(o,ICmp{lm(o),B5K_CMP_EQ(),lm(n),lm(r)}),TBr{lm(o),lm(g),lm(h)}),lm(g)),False{})
  +q = laa(lan(lap(lad(lad(p,ICallDirect{lm(p),lbb(m,a),[j,l]}),ICopy{lm(c),lm(p)}),TJmp{lm(b)}),lm(h)),False{})
  lay(lan(lap(lad(lad(q,IBin{lm(q),B5K_OP_ADD(),j,l}),ICopy{lm(c),lm(q)}),TJmp{lm(b)}),lm(b)),lm(c))
def lau(m: Nat,+c: QD,+i: U32Map,+d: U32Map,e: Expr) -> Bool:
  match m e:
    case 0n _: False{}
    case 1n+_ ENum{_}: True{}
    case 1n+_ EFlt{_}: True{}
    case 1n+_ EChr{_}: True{}
    case 1n+_ EVar{s}: U32.is_eq(um_get(d,s),1)
    case 1n+p EUnOp{n,a}: Bool.or(U32.is_zero(n),lau(p,c,i,d,a))
    case 1n++p EOp{+n,a,b}:
      Bool.or(U32.is_ne(n,0),Bool.or(lau(p,c,i,d,a),lau(p,c,i,d,b)))
    case 1n+p EAnn{v,o}: Bool.or(lax(lae(c,6),o),lau(p,c,i,d,v))
    case 1n+_ ECtr{q,_}:
      +k = la0(lae(c,6),q)
      Bool.and(U32.is_ge(k,1),U32.is_le(k,5))
    case 1n+_ EApp{f,+h}:
      +r = chk_expr_sym1(f);+s = U32.sub(r,1);+g = um_get(lae(c,5),s)
      j = Bool.or(Bool.and(U32.is_ge(g,1),U32.is_le(g,30)),Bool.or(Bool.and(U32.is_ge(g,40),U32.is_le(g,53)),
        Bool.or(U32.is_eq(g,67),Bool.or(Bool.and(U32.is_ge(g,137),U32.is_le(g,158)),
        Bool.or(U32.is_eq(g,186),Bool.or(Bool.and(U32.is_ge(g,162),U32.is_le(g,165)),U32.is_eq(g,167)))))))
      l = Bool.and(Bool.not(p_is_nil(Expr,h)),Bool.and(b5k_str_eq(symtab_name(lbm(c),s),"Bool.pick"),
          lax(lae(c,6),chk_hd(Expr,h,EUnit{}))))
      Bool.and(U32.is_ne(r,0),Bool.and(U32.is_zero(um_get(i,s)),Bool.or(j,l)))
    case 1n++p EIf{_,t,f}: Bool.and(lau(p,c,i,d,t),lau(p,c,i,d,f))
    case 1n+_ _: False{}
def lbr(d: Nat,+c: QD,e: Expr) -> Bool:
  match d e:
    case 0n _: False{}
    case 1n+_ ECtr{h,_}: (+k = um_get(lae(c,6),h);Bool.or(U32.is_eq(k,3),U32.is_eq(k,4)))
    case 1n+_ EApp{f,_}:
      +g = chk_expr_sym1(f)
      low_if(Bool,U32.is_zero(g),_ => False{},_ => (+j = symtab_name(lbm(c),U32.sub(g,1));
        Bool.or(b5k_str_eq(j,"U32.to_nat"),String.starts_with(j,"Nat."))))
    case 1n++p EOp{0,a,b}: Bool.or(lbr(p,c,a),lbr(p,c,b))
    case 1n+p EAnn{v,i}:
      +g = chk_expr_sym1(i)
      Bool.or(Bool.and(U32.is_ne(g,0),U32.is_eq(um_get(lae(c,6),U32.sub(g,1)),15)),lbr(p,c,v))
    case 1n+_ _: False{}
def lfx(c: Bool,b: Bool,d: Bool,i: QD,+e: QB,+f: U32,+g: U32,+h: U32) -> QB:
  match c b d:
    case True{} True{} True{}: lam(e,True{},162,[g,h])
    case True{} _ _: laj(e,False{},B5K_OP_ADD(),g,h)
    case False{} True{} _: le2(i,e,g,h)
    case False{} False{} _:
      +a = Bool.and(U32.is_ge(f,20),U32.is_le(f,25))
      Bool.pick(QB,U32.is_eq(f,162),lam(e,True{},162,[g,h]),Bool.pick(QB,U32.is_eq(f,156),lam(e,True{},156,[g,h]),
        laj(e,a,Bool.pick(U32,a,U32.sub(f,20),f),g,h)))
def lb3(+c: QD,+d: U32Map,+b: U32Map,e: Expr) -> U32:
  match e:
    case EVar{s}: um_get(b,s)
    case a: Bool.to_u32(lau(16n,c,d,b,a))
def lca(+a: QD,+c: U32Map,+b: U32Map,d: List<&2,Expr>) -> List<&2,U32>:
  match d:
    case Nil{}: Nil{}
    case Con{h,t}: Con{lb3(a,c,b,h),lca(a,c,b,t)}
def ldn(+a: U32Map,f: List<&2,U32>,g: QB,+c: U32,+b: Expr) -> QB:
  match f:
    case Nil{}: g
    case Con{+s,t}:
      ldn(a,t,(+e = um_get(a,s);+d = lcu(U32.is_eq(e,1),g,c,lac(U32.to_nat(2048),s,WB{b}));lak(d,um_set(laf(d,
        False{}),s,U32.add(c,1)),um_set(laf(d,True{}),s,e))),U32.add(c,1),b)
def lcr(+a: SymTab,+b: U32Map,l: List<&2,Param>,+j: QB,+f: U32,+c: Expr) -> QB:
  match l:
    case Nil{}: j
    case Con{Param{+e,+h,+m,k},t}:
      +d = lbn(a,c,Param{e,h,m,k})
      lcr(a,b,t,
        Bool.pick(QB,d,j,(+i = lfh(a,b,h);+g = lcu(U32.is_eq(i,1),j,f,lac(U32.to_nat(2048),e,WB{c}));lak(g,
          um_set(laf(g,False{}),e,U32.add(f,1)),um_set(laf(g,True{}),e,i)))),
        U32.add(f,Bool.pick(U32,d,0,1)),c)
def lev(c: List<&2,Param>,a: Expr) -> Expr:
  match c:
    case Nil{}: a
    case Con{p,b}: ELam{[p],lev(b,a)}
def lbk(+b: QD,g: List<&2,Stmt>) -> Expr:
  QD{_,_,_,_,_,_,_,_,_,_,_,_,_,a,c,_,+d,_} = b
  match g:
    case Nil{}: EUnit{}
    case Con{StRet{v},_}: EApp{EVar{c},[EUnit{},v]}
    case Con{StExpr{v},Nil{}}: v
    case Con{StExpr{v},t}:
      EApp{EVar{a},[EUnit{},EUnit{},v,ELam{[Param{d,None{},False{},False{}}],lbk(b,t)}]}
    case Con{StLet{e,v},t}: ELet{e,v,lbk(b,t)}
    case Con{StBind{PVar{s,f},v},t}:
      EApp{EVar{a},[EUnit{},EUnit{},v,ELam{[Param{s,None{},False{},f}],lbk(b,t)}]}
    case Con{StBind{e,v},t}:
      EApp{EVar{a},[EUnit{},EUnit{},v,ELam{[Param{d,None{},False{},False{}}],ELet{e,EVar{d},lbk(b,t)}}]}
def low_nth(-A: Data,b: Nat,a: A,c: List<&2,A>) -> A: chk_nth(A,b,c,a)
def lfr(+k: U32,+d: QD,+b: QB,+e: U32,+c: List<&2,U32>) -> QB:
  match k c:
    case 2 _: lai(b,1)
    case 4 Con{h,_}: (+a = lai(b,1);lam(a,True{},162,[h,lm(a)]))
    case 4 Nil{}: lai(b,1)
    case 13 _: lar(b,6,c)
    case 20 Con{i,Con{j,_}}:
      +a = lai(b,1)
      +f = laj(a,False{},B5K_OP_SHL(),j,lm(a))
      +g = laj(f,False{},B5K_OP_AND(),i,lm(a))
      laj(g,False{},B5K_OP_OR(),lm(f),lm(g))
    case _ Con{+h,_}:
      Bool.pick(QB,Bool.or(U32.is_eq(k,5),Bool.or(U32.is_eq(k,14),U32.is_eq(k,16))),lay(b,h),
        Bool.pick(QB,Bool.or(U32.is_eq(k,8),U32.is_eq(k,9)),lam(b,True{},k,c),Bool.pick(QB,
        Bool.or(U32.is_eq(k,1),Bool.or(U32.is_eq(k,3),Bool.or(U32.is_eq(k,19),U32.is_eq(k,20)))),
        lai(b,0),lar(b,lbb(lae(d,0),e),c))))
    case _ Nil{}:
      Bool.pick(QB,Bool.or(U32.is_eq(k,8),U32.is_eq(k,9)),lam(b,True{},k,Nil{}),Bool.pick(QB,Bool.or(U32.is_eq(k,1),
        Bool.or(U32.is_eq(k,3),Bool.or(U32.is_eq(k,5),
        Bool.or(U32.is_eq(k,14),Bool.or(U32.is_eq(k,16),Bool.or(U32.is_eq(k,19),U32.is_eq(k,20))))))),
        lai(b,0),lar(b,lbb(lae(d,0),e),Nil{})))
def lda(+a: QD,d: QB,+b: U32,c: List<&2,U32>) -> QB:
  lfr(um_get(lae(a,6),b),a,d,b,c)
type Q0 is Data:
  WAJ{e: Expr}
  WAP{a: Expr,i: Expr,sc: U32}
  WAI{aop: U32,args: List<&2,Expr>,sc1: U32}
  WAX{a: Expr,b: Expr}
def lf4(+b: U32Map,c: Bool,d: U32,e: Expr,f: List<&2,Expr>) -> Q0:
  match c d f:
    case True{} 61 Con{g,Con{a,Con{i,Nil{}}}}: WAP{a,i,Bool.to_u32(lax(b,g))}
    case True{} 63 Con{g,Con{a,Con{i,Con{v,Nil{}}}}}:
      WAI{74,[a,i,v],Bool.to_u32(lax(b,g))}
    case True{} 64 Con{_,Con{a,Nil{}}}: WAI{75,[a],1}
    case True{} 65 Con{_,Con{a,Nil{}}}: WAI{76,[a],0}
    case _ _ _: WAJ{e}
def lc4(+g: QD,+m: U32Map,j: U32Map,k: Expr) -> Q0:
  match k:
    case EArrGet{+a,i}: WAP{a,i,lcz(j,a)}
    case EPair{a,b}: WAX{a,b}
    case EApp{+f,+c}:
      +l = chk_expr_sym1(f)
      +h = U32.sub(l,1)
      lf4(lae(g,6),Bool.and(U32.is_ne(l,0),U32.is_zero(um_get(m,h))),
        (+d = um_get(lae(g,5),h);Bool.pick(U32,Bool.or(U32.is_le(d,65),U32.is_ge(d,100)),d,0)),EApp{f,c},c)
    case e: WAJ{e}
def lcv(+b: U32Map,a: Bool,p: Pat) -> U32:
  match p:
    case PWild{}: Bool.pick(U32,a,4,3)
    case PCtr{c,Nil{}}:
      +k = um_get(b,c)
      Bool.pick(U32,a,Bool.pick(U32,Bool.and(U32.is_ge(k,10),U32.is_le(k,12)),U32.sub(k,9),0),
        Bool.pick(U32,Bool.or(U32.is_eq(k,1),U32.is_eq(k,2)),k,0))
    case _: 0
def ldo(+a: U32Map,c: List<&2,Case>,b: Bool) -> Bool:
  match c:
    case Nil{}: b
    case Con{Case{Con{p,Nil{}},_},t}:
      Bool.and(U32.is_ne(lcv(a,True{},p),0),ldo(a,t,True{}))
    case _: False{}
type QX is Data:
  WAU{}
  WA4{a: Expr,b: Expr}
def lfd(+d: QD,+h: U32Map,c: Expr,i: List<&2,Case>) -> QX:
  match c:
    case EApp{f,Con{a,Con{b,Nil{}}}}:
      +g = chk_expr_sym1(f)
      +e = U32.sub(g,1)
      Bool.pick(QX,Bool.and(ldo(lae(d,6),i,False{}),Bool.and(U32.is_ne(g,0),
        Bool.and(U32.is_zero(um_get(h,e)),U32.is_eq(um_get(lae(d,5),e),66)))),WA4{a,b},WAU{})
    case _: WAU{}
def ldu(+a: U32Map,e: Expr) -> U32:
  match e:
    case ENum{0}: 1
    case ENum{1}: 2
    case ECtr{b,Nil{}}:
      +k = la0(a,b)
      Bool.pick(U32,Bool.or(U32.is_eq(k,1),U32.is_eq(k,2)),k,0)
    case _: 0
def le0(+a: U32Map,e: List<&2,Case>) -> U32:
  match e:
    case Con{Case{Con{f,Nil{}},g},Con{Case{Con{h,Nil{}},i},Nil{}}}:
      +b = lcv(a,False{},f)
      +d = lcv(a,False{},h)
      +c = ldu(a,g)
      +j = ldu(a,i)
      Bool.pick(U32,Bool.and(Bool.and(Bool.or(U32.is_eq(b,1),U32.is_eq(b,2)),
        Bool.or(U32.is_eq(d,U32.sub(3,b)),U32.is_eq(d,3))),
        Bool.and(Bool.or(U32.is_eq(c,1),U32.is_eq(c,2)),U32.is_eq(j,U32.sub(3,c)))),Bool.pick(U32,U32.is_eq(b,c),1,2),0)
    case _: 0
type QT is Data:
  WAY{}
  WAF{}
  W5{sym: U32,nf: U32}
def le4(a: QT,p: Pat) -> Bool:
  match a p:
    case WAF{} PPair{_,_}: True{}
    case W5{b,c} PCtr{d,e}: Bool.and(U32.is_eq(b,d),U32.is_eq(c,b5k_list_len(Pat,e)))
    case _ _: False{}
def lc6(d: Nat,e: List<&2,Pat>) -> List<&2,Pat>:
  match d e:
    case _ Nil{}: Nil{}
    case 1n+p Con{h,t}: Con{h,lc6(p,t)}
    case 0n Con{PPair{a,b},t}: Con{a,Con{b,t}}
    case 0n Con{PCtr{_,f},t}: b5k_list_app(Pat,f,t)
    case 0n Con{c,t}: Con{c,t}
def ld6(+b: U32,c: Case) -> Case:
  Case{d,a} = c;Case{lc6(U32.to_nat(b),d),a}
def lcc(b: Nat,c: List<&2,U32>,a: List<&2,U32>) -> List<&2,U32>:
  match b c:
    case _ Nil{}: Nil{}
    case 0n Con{_,t}: b5k_list_app(U32,a,t)
    case 1n+p Con{h,t}: Con{h,lcc(p,t,a)}
def lf6(+c: QD,p: Pat) -> QT:
  match p:
    case PPair{_,_}: WAF{}
    case PCtr{+b,+e}:
      +d = b5k_list_len(Pat,e)
      Bool.pick(QT,Bool.and((+a = um_get(lae(c,6),b);Bool.or(U32.is_zero(a),Bool.and(U32.is_ge(a,10),U32.is_le(a,
        13)))),U32.is_gt(d,0)),W5{b,d},WAY{})
    case _: WAY{}
type QS is Data:
  QS{grp: List<&2,Case>,tail: List<&2,Case>}
def leu(i: List<&2,Case>,j: Bool,d: Case,+b: QT,+e: U32,+a: List<&2,Case>) -> QS:
  match i j:
    case f False{}: QS{b5k_list_rev(Case,a),Con{d,f}}
    case Nil{} True{}: QS{b5k_list_rev(Case,a),Nil{}}
    case Con{Case{+g,+c},t} True{}:
      +h = le4(b,low_nth(Pat,U32.to_nat(e),PWild{},g))
      leu(t,h,Case{g,c},b,e,Bool.pick(List<&2,Case>,h,Con{Case{g,c},a},a))
def lfl(+b: U32,+a: U32,p: Pat) -> Bool:
  match p:
    case PCtr{c,_}: U32.is_ne(b,c)
    case PList{Nil{}}: U32.is_ne(a,4)
    case PList{Con{_,_}}: U32.is_ne(a,5)
    case _: False{}
def lcb(+a: U32,b: List<&2,Case>) -> Bool:
  match b:
    case Nil{}: False{}
    case Con{Case{c,_},Nil{}}: Bool.not(lal(16n,lc6(U32.to_nat(a),c)))
    case Con{_,t}: lcb(a,t)
type QW is Data:
  WU{}
  W9{col: U32,spec: QT,grp: List<&2,Case>,tail: List<&2,Case>}
def lfi(+h: QD,+a: U32,i: QT,m: QS) -> QW:
  match i m:
    case n QS{Con{e,Con{f,g}},Nil{}}: W9{a,n,Con{e,Con{f,g}},Nil{}}
    case W5{+b,+o} QS{Con{+e,Con{+f,+g}},Con{+k,+l}}:
      +d = U32.is_ne(um_get(lae(h,1),b),0)
      p = Bool.or(Bool.and(Bool.not(d),opt_alll3(~Case,~U32,~U32,~U32,~(s => c => q => j => lfl(s,c,low_nth(Pat,
        U32.to_nat(q),PWild{},chk_case_ps(j)))),b,lbb(lae(h,0),b),a,Con{k,l})),
        lcb(a,Con{e,Con{f,g}}))
      Bool.pick(QW,p,W9{a,W5{b,o},Con{e,Con{f,g}},Bool.pick(List<&2,Case>,d,Nil{},Con{k,l})},WU{})
    case WAF{} QS{Con{+e,Con{+f,+g}},Con{_,_}}:
      Bool.pick(QW,lcb(a,Con{e,Con{f,g}}),W9{a,WAF{},Con{e,Con{f,g}},Nil{}},WU{})
    case _ _: WU{}
def le9(i: List<&2,U32>,d: QW,+b: QD,+e: List<&2,Pat>,+h: List<&2,Case>,+a: U32) -> QW:
  match i d:
    case _ W9{c,f,g,j}: W9{c,f,g,j}
    case Nil{} WU{}: WU{}
    case Con{_,k} WU{}:
      +f = lf6(b,low_nth(Pat,U32.to_nat(a),PWild{},e))
      le9(k,lfi(b,a,f,leu(h,True{},Case{Nil{},EUnit{}},f,a,Nil{})),b,e,h,U32.add(a,1))
type QM is Data:
  QM{st: QB,vs: List<&2,U32>,scs: List<&2,U32>,trs: List<&2,U32>}
def lee(h: QB,+d: U32,i: U32,+b: U32,+g: List<&2,U32>,e: List<&2,U32>,f: List<&2,U32>) -> QM:
  +c = lbh(U32.to_nat(d),h,Nil{});+a = laz(c)
  QM{lad(c,ITake{a,low_nth(U32,U32.to_nat(b),0,g)}),lcc(U32.to_nat(b),g,a),lcc(U32.to_nat(b),e,lbd(U32.to_nat(d),i,0)),
    lcc(U32.to_nat(b),f,lbd(U32.to_nat(d),0,0))}
def ldr(+d: QD,g: QB,e: QT,+b: U32,h: List<&2,U32>,+a: List<&2,U32>,c: List<&2,U32>) -> QM:
  match e:
    case WAF{}: lee(g,2,U32.shrn(low_nth(U32,U32.to_nat(b),0,a),1n),b,h,a,c)
    case W5{+f,i}:
      lee(g,i,Bool.pick(U32,U32.is_eq(lbb(lae(d,0),f),6),U32.shrn(low_nth(U32,U32.to_nat(b),0,a),1n),
        um_get(lae(d,7),f)),b,h,a,c)
    case WAY{}: QM{g,h,a,c}
def le8(+b: QD,p: Pat) -> U32:
  match p:
    case PList{_}: 1
    case PCtr{+c,_}:
      Bool.to_u32(Bool.and((+a = um_get(lae(b,6),c);Bool.or(U32.is_zero(a),Bool.and(U32.is_ge(a,10),U32.is_le(a,
        13)))),U32.is_zero(um_get(lae(b,1),c))))
    case _: 0
def ldw(+b: QD,+c: U32,d: List<&2,Case>,+a: U32) -> U32:
  match d:
    case Nil{}: a
    case Con{_,Nil{}}: a
    case Con{Case{e,_},Con{f,g}}:
      ldw(b,c,Con{f,g},U32.add(a,le8(b,low_nth(Pat,U32.to_nat(c),PWild{},e))))
def lc8(j: List<&2,U32>,+b: QD,g: QB,+h: List<&2,Case>,+c: U32,+d: List<&2,U32>) -> QB:
  match j:
    case Nil{}: ldf(g,b5k_list_rev(U32,d))
    case Con{r,k}:
      +e = g
      +f = laa(e,False{})
      +i = lm(f)
      +a = U32.is_ge(ldw(b,c,h,0),2)
      lc8(k,b,Bool.pick(QB,a,lad(f,ITag{i,r}),e),h,U32.add(c,1),Con{Bool.pick(U32,a,U32.add(i,1),0),d})
def lb0(g: List<&2,Pat>,+c: QD) -> Bool:
  match g:
    case Nil{}: True{}
    case Con{PPair{a,b},t}: Bool.and(Bool.not(lal(16n,[a,b])),lb0(t,c))
    case Con{PList{Con{_,_}},_}: False{}
    case Con{PCtr{+e,+f},t}:
      +k = la0(lae(c,6),e)
      Bool.and(Bool.or(Bool.and(Bool.and(U32.is_ge(k,1),U32.is_le(k,3)),U32.is_zero(b5k_list_len(Pat,f))),
        Bool.and((+d = um_get(lae(c,6),e);Bool.or(U32.is_zero(d),Bool.and(U32.is_ge(d,10),U32.is_le(d,13)))),
          Bool.not(lal(16n,f)))),lb0(t,c))
    case Con{_,t}: lb0(t,c)
def lbc(m: List<&2,Pat>,+b: QD,h: QB,n: List<&2,U32>,j: List<&2,U32>,+d: U32) -> QB:
  match m n j:
    case Con{PNum{v},e} Con{r,f} Con{_,a}:
      lbc(e,b,lav(h,B5K_CMP_EQ(),r,v,d),f,a,d)
    case Con{PChr{c},e} Con{r,f} Con{_,a}:
      lbc(e,b,lav(h,B5K_CMP_EQ(),r,c,d),f,a,d)
    case Con{PList{Nil{}},e} Con{r,f} Con{l,a}:
      lbc(e,b,la5(True{},h,r,l,4,d),f,a,d)
    case Con{PCtr{+g,_},e} Con{+r,f} Con{l,a}:
      +i = h
      +k = la0(lae(b,6),g)
      lbc(e,b,Bool.pick(QB,Bool.and(U32.is_ge(k,1),U32.is_le(k,3)),lbo(i,U32.is_eq(k,2),r,d),
        la5(U32.is_zero(um_get(lae(b,1),g)),i,r,l,lbb(lae(b,0),g),d)),f,a,d)
    case Con{_,e} Con{_,f} Con{_,a}: lbc(e,b,h,f,a,d)
    case _ _ _: h
def lex(+a: QD,+g: QB,+d: List<&2,Pat>,+f: List<&2,U32>,+e: List<&2,U32>,+c: List<&2,U32>,+b: Expr,+h: U32) -> QB:
  low_if(QB,Bool.and(U32.is_ge(b5k_list_len(Pat,d),2),lb0(d,a)),
    _ => la1(64n,a,WN{WC{lbc(d,a,g,f,c,h),d,f,e,c},0,Nil{}},Nil{},b,False{}),
    _ => la1(64n,a,WN{WC{g,d,f,e,c},h,Nil{}},Nil{},b,True{}))
type QZ is Data:
  WA{e: Expr}
  WG{es: List<&2,Expr>,acc: List<&2,U32>}
  WR{base_vm: U32Map,base_nvm: U32Map,cs: List<&2,Case>,vscruts: List<&2,U32>,sc_scruts: List<&2,U32>,
    tregs: List<&2,U32>,res_reg: U32,merge_blk: U32,drops: List<&2,QL>}
  WQ{base_vm: U32Map,base_nvm: U32Map,cs: List<&2,Case>,vscruts: List<&2,U32>,sc_scruts: List<&2,U32>,
    tregs: List<&2,U32>,res_reg: U32,merge_blk: U32,pick: QW,drops: List<&2,QL>}
  WS{base_vm: U32Map,base_nvm: U32Map,gtr: QM,grp: List<&2,Case>,tail: List<&2,Case>,
    tail_blk: U32,orig_vs: List<&2,U32>,orig_scs: List<&2,U32>,orig_trs: List<&2,U32>,res_reg: U32,
    merge_blk: U32,drops: List<&2,QL>}
  WK{base_vm: U32Map,base_nvm: U32Map,cs: List<&2,Case>,va: U32,vb: U32,res_reg: U32,merge_blk: U32,drops: List<&2,QL>}
  W7{base_vm: U32Map,base_nvm: U32Map,cs: List<&2,Case>,vscruts: List<&2,U32>,sc_scruts: List<&2,U32>}
  WW{base_vm: U32Map,base_nvm: U32Map,s0: Expr,cs: List<&2,Case>,bkind: U32,cinfo: QX}
  WP{sym: U32,args: List<&2,Expr>,lv: U32,icode: U32,fv: U32}
  WAE{is_pick: Bool,sym: U32,args: List<&2,Expr>,c: Expr,t: Expr,f: Expr,fv: U32}
  WAL{sym: U32,args: List<&2,Expr>,fv: U32}
  WAB{sym: U32,a: Expr,icode: U32,is_bin: Bool}
  WAH{sym: U32,args: List<&2,Expr>,fid: U32,ar: U32,vargs: List<&2,U32>,is_sat: Bool,is_over: Bool}
  WAT{sym: U32,lv: U32,fv: U32}
  WL{pa: Pat,pb: Pat,ua: Q0,body: Expr}
  W8{pat: Pat,val: Expr,body: Expr}
def la2(e: Expr) -> Maybe<&2,U32>:
  match e:
    case EVar{s}: Some{s}
    case ERef{s}: Some{s}
    case EAnn{v,_}: la2(v)
    case EApp{f,_}: la2(f)
    case _: None{}
def la4(+a: SymTab,e: Expr) -> String:
  chk_maybe(U32,String,la2(e),"",s => symtab_name(a,s))
def lc7(+g: Nat,+c: U32,e: Expr) -> Expr:
  match g e:
    case 0n _: e
    case 1n+p EOp{+d,a,b}:
      h = Bool.pick(U32,U32.is_eq(c,1),Bool.pick(U32,U32.is_lt(d,4),U32.add(d,10),Bool.pick(U32,U32.is_eq(d,4),156,d)),
            Bool.pick(U32,U32.is_eq(c,2),Bool.pick(U32,U32.is_zero(d),162,d),Bool.pick(U32,U32.is_zero(d),19,d)))
      EOp{h,lc7(p,c,a),lc7(p,c,b)}
    case 1n+p EAnn{v,t}: EAnn{lc7(p,c,v),t}
    case 1n+_ f: f
def lbq(+g: Nat,+c: SymTab,+h: String,e: Expr) -> Expr:
  match g e:
    case 0n _: e
    case 1n+p EOp{+f,a,b}:
      +i = lbq(p,c,h,a)
      +j = lbq(p,c,h,b)
      +k = Bool.pick(String,U32.is_eq(f,22),".is_lt",Bool.pick(String,U32.is_eq(f,23),".is_le",
        Bool.pick(String,U32.is_eq(f,24),".is_gt",Bool.pick(String,U32.is_eq(f,25),".is_ge",""))))
      Bool.pick(Expr,String.is_empty(k),EOp{f,i,j},
        chk_maybe(U32,Expr,symtab_lookup(c,String.append(h,k)),EOp{f,i,j},s => EApp{EVar{s},[i,j]}))
    case 1n+p EAnn{v,t}: EAnn{lbq(p,c,h,v),t}
    case 1n+_ d: d
def lfb(n: Nat,a: List<&2,U32>) -> List<&2,U32>:
  match n a:
    case 0n _: Nil{}
    case _ Nil{}: Nil{}
    case 1n+p Con{h,t}: Con{h,lfb(p,t)}
def low_drop(-A: Data,n: Nat,a: List<&2,A>) -> List<&2,A>:
  match n a:
    case 0n _: a
    case _ Nil{}: Nil{}
    case 1n+p Con{_,t}: low_drop(A,p,t)
def le1(+d: U32,g: U32,e: QB) -> QI:
  match e:
    case QB{_,f,_,_,_,c,_,_,_,_,_,_,QI{+a,+b,h,i,j,k,l,m}}:
      QI{U32.add(a,1),U32.add(b,1),Con{IrCtor{b,String.append("__clo_",b5k_u32_to_str(a)),d,False{}},h},
        Con{IrFn{a,String.append("__lam_",b5k_u32_to_str(a)),g,f,True{},False{},False{},
        b5k_list_rev(IrBlock,c)},i},Con{QO{b,a,d},j},k,l,m}
def lbe(d: Nat,+c: SymTab,e: Expr) -> Bool:
  match d e:
    case 0n _: False{}
    case 1n+_ ENum{v}: U32.is_lt(v,32)
    case 1n+p EAnn{v,_}: lbe(p,c,v)
    case 1n+p EApp{f,Con{x,Nil{}}}:
      +g = chk_expr_sym1(f)
      +h = symtab_name(c,U32.sub(g,1))
      Bool.and(U32.is_ne(g,0),Bool.and(Bool.or(b5k_str_eq(h,"U32.to_nat"),b5k_str_eq(h,"U32.from_nat")),lbe(p,c,x)))
    case 1n++p EApp{f,Con{a,Con{b,Nil{}}}}:
      +g = chk_expr_sym1(f)
      Bool.and(U32.is_ne(g,0),Bool.and(b5k_str_eq(symtab_name(c,U32.sub(g,1)),"U32.and"),
        Bool.or(lbe(p,c,a),lbe(p,c,b))))
    case 1n++p EOp{5,a,b}: Bool.or(lbe(p,c,a),lbe(p,c,b))
    case 1n+_ _: False{}
def ld9(c: SymTab,+b: U32Map,+a: U32,d: List<&2,Expr>) -> U32:
  match d:
    case Con{_,Con{h,Nil{}}}:
      Bool.pick(U32,Bool.and(Bool.or(U32.is_eq(a,24),U32.is_eq(a,25)),lbe(16n,c,h)),U32.add(a,4),a)
    case Con{+g,_}:
      Bool.pick(U32,Bool.and(U32.is_eq(a,62),lax(b,g)),68,
        Bool.pick(U32,Bool.and(U32.is_eq(a,61),(+e = chk_expr_sym1(g);+f = Bool.pick(U32,U32.is_ne(e,0),um_get(b,
          U32.sub(e,1)),0);Bool.or(U32.is_eq(f,14),Bool.or(U32.is_eq(f,17),U32.is_eq(f,18))))),69,a))
    case _: a
def ldi(a: Nat,+n: U32,b: U32,c: Bool) -> U32:
  match a c:
    case 1n+p False{}: ldi(p,U32.shr(n),U32.add(b,1),U32.is_le(U32.shr(n),1))
    case _ _: b
def lb2(b: List<&2,Case>,a: Bool) -> Bool:
  match b:
    case Nil{}: a
    case Con{Case{Con{PWild{},Nil{}},EAnn{_,ERef{_}}},t}: lb2(t,True{})
    case Con{Case{Con{PWild{},Nil{}},_},t}: lb2(t,a)
    case _: False{}
def ld7(n: Nat,+a: U32,+i: U32,b: List<&2,Pat>,c: List<&2,Expr>) -> List<&2,Pat> & List<&2,Expr>:
  match n:
    case 0n: (b5k_list_rev(Pat,b),b5k_list_rev(Expr,c))
    case 1n+p:
      +s = U32.add(a,i)
      ld7(p,a,U32.add(i,1),Con{PVar{s,False{}},b},Con{EVar{s},c})
def le3(+f: QD,+l: U32,+d: U32,c: Case) -> Case:
  match c:
    case Case{Con{PWild{},Nil{}},EAnn{+b,ERef{+a}}}:
      +g = um_get(lae(f,8),a);+k = um_get(lae(f,6),a)
      +j = Bool.pick(U32,U32.is_zero(g),Bool.pick(U32,U32.is_eq(k,20),2,
        Bool.pick(U32,Bool.or(U32.is_eq(k,4),Bool.or(U32.is_eq(k,5),Bool.or(U32.is_eq(k,14),U32.is_eq(k,16)))),
        1,0)),U32.sub(g,1))
      ld8(List<&2,Pat>,List<&2,Expr>,Case,ld7(U32.to_nat(j),d,0,Nil{},Nil{}),
        h => i => Case{[PCtr{a,h}],Bool.pick(Expr,U32.is_zero(j),b,EApp{b,i})})
    case Case{Con{PWild{},Nil{}},b}: Case{[PWild{}],EApp{b,[EVar{l}]}}
    case e: e
def lcw(+b: QD,+d: U32,+a: U32,e: List<&2,Case>) -> List<&2,Case>:
  match e:
    case Nil{}: Nil{}
    case Con{c,t}: Con{le3(b,d,a,c),lcw(b,d,a,t)}
def lfv(b: Param,a: Expr) -> Bool:
  match b a:
    case Param{0,None{},False{},True{}} EMat{Con{EVar{0},Nil{}},c}: lb2(c,False{})
    case _ _: False{}
def lfs(+c: QD,+d: U32,+e: U32,b: Expr) -> Expr:
  match b:
    case EMat{Con{EVar{0},Nil{}},f}: EMat{[EVar{d}],lcw(c,d,e,f)}
    case a: a
def lco(+a: SymTab,+f: U32Map,e: Expr) -> String:
  match e:
    case EAnn{_,c}: la4(a,c)
    case ECtr{b,_}:
      +d = um_get(f,b)
      Bool.pick(String,U32.is_zero(d),"",symtab_name(a,U32.sub(d,1)))
    case _: ""
def la3(+a: SymTab,+b: U32Map,d: List<&2,Stmt>) -> String:
  match d:
    case Nil{}: ""
    case Con{StBind{_,v},t}:
      +c = lco(a,b,v)
      Bool.pick(String,String.is_empty(c),la3(a,b,t),c)
    case Con{StExpr{v},t}:
      +c = lco(a,b,v)
      Bool.pick(String,String.is_empty(c),la3(a,b,t),c)
    case Con{_,t}: la3(a,b,t)
def lbp(+e: String,h: QD) -> QD:
  QD{+a,j,k,l,m,n,o,p,em,q,r,s,t,+f,+g,u,i,v} = h
  +b = b5k_str_eq(e,"Result")
  +c = b5k_str_eq(e,"Maybe")
  +d = Bool.or(String.is_empty(e),b5k_str_eq(e,"IO"))
  +w = Bool.pick(U32,d,f,Maybe.default(&2,U32,symtab_lookup(a,String.append(e,".bind")),f))
  +x = Bool.pick(U32,d,g,Maybe.default(&2,U32,symtab_lookup(a,String.append(e,".pure")),g))
  QD{a,j,k,l,m,n,o,p,em,q,r,s,t,Bool.pick(U32,b,Maybe.default(&2,U32,symtab_lookup(a,"__res_bind"),f),
    Bool.pick(U32,c,Maybe.default(&2,U32,symtab_lookup(a,"__mb_bind"),f),w)),
    Bool.pick(U32,b,Maybe.default(&2,U32,symtab_lookup(a,"__res_pure"),g),
    Bool.pick(U32,c,Maybe.default(&2,U32,symtab_lookup(a,"__mb_pure"),g),x)),u,i,v}
def lab(cf: Nat,+e: QD,st: QB,cg: QZ,+g: Bool) -> QB:
  match cf cg:
    case Zero{} _: st
    case Succ{_} WG{Nil{},bt}: ldf(st,b5k_list_rev(U32,bt))
    case Succ{+p} WG{Con{h,t},bt}:
      +k = lab(p,e,st,WA{h},False{})
      lab(p,e,k,WG{t,Con{lm(k),bt}},False{})
    case Succ{_} WR{_,_,Nil{},_,_,_,_,_,_}: lap(st,TFail{1})
    case Succ{+p} WR{+j,+d,Con{Case{+ps,+o},ad},+y,+u,+a1,+q,+n,+w}:
      match ad:
        case Nil{}:
          +l = st
          a3 = la7(l,True{})
          k = la1(64n,e,WN{WC{lak(l,j,d),ps,y,u,a1},0,Nil{}},Nil{},o,False{})
          b2 = lba(w,k,ps,o)
          +r = lab(p,e,b2,WA{o},g)
          lbj(r,la7(r,False{}),q,lm(r),n,a3)
        case Con{+rh,+rt}:
          ch = le9(y,WU{},e,ps,Con{Case{ps,o},Con{rh,rt}},0)
          lab(p,e,st,WQ{j,d,Con{Case{ps,o},Con{rh,rt}},y,u,a1,q,n,ch,w},g)
    case Succ{+p} WQ{+j,+d,Con{Case{+ps,+o},ad},+y,+u,+a1,+q,+n,WU{},+w}:
      +l = st
      a3 = la7(l,True{})
      +a9 = laa(l,True{})
      +a5 = lm(a9)
      k = lex(e,lak(a9,j,d),ps,y,u,a1,o,a5)
      b2 = lba(w,k,ps,o)
      +r = lab(p,e,b2,WA{o},g)
      a2 = lan(lbj(r,la7(r,False{}),q,lm(r),n,a3),a5)
      lab(p,e,a2,WR{j,d,ad,y,u,a1,q,n,w},g)
    case Succ{p} WQ{j,d,_,+y,+u,+a1,q,n,W9{+al,ci,am,Nil{}},w}:
      +l = st
      bu = ldr(e,l,ci,al,y,u,a1)
      b3 = opt_mapl(~Case,~U32,~Case,~(cl => c => ld6(cl,c)),al,am)
      lab(p,e,l,WS{j,d,bu,b3,Nil{},0,y,u,a1,q,n,w},g)
    case Succ{p} WQ{j,d,_,+y,+u,+a1,q,n,W9{+al,W5{+x,+nf},am,Con{th,tt}},w}:
      +a9 = laa(st,True{})
      +a6 = lm(a9)
      +b4 = la5(True{},a9,low_nth(U32,U32.to_nat(al),0,y),low_nth(U32,U32.to_nat(al),0,a1),lbb(lae(e,0),x),a6)
      bu = ldr(e,b4,W5{x,nf},al,y,u,a1)
      b3 = opt_mapl(~Case,~U32,~Case,~(cl => c => ld6(cl,c)),al,am)
      lab(p,e,b4,WS{j,d,bu,b3,Con{th,tt},a6,y,u,a1,q,n,w},g)
    case Succ{_} WQ{_,_,_,_,_,_,_,_,_,_}: lap(st,TFail{1})
    case Succ{p} WS{j,d,QM{k,bv,b5,b6},am,Nil{},_,_,_,_,q,n,w}:
      lab(p,e,k,WR{j,d,am,bv,b5,b6,q,n,w},g)
    case Succ{+p} WS{+j,+d,QM{k,bv,b5,b6},am,Con{th,tt},a6,b7,aw,ax,+q,+n,+w}:
      ck = lab(p,e,k,WR{j,d,am,bv,b5,b6,q,n,w},g)
      lab(p,e,lan(ck,a6),WR{j,d,Con{th,tt},b7,aw,ax,q,n,w},g)
    case Succ{_} WK{_,_,Nil{},_,_,_,_,_}: lap(st,TFail{1})
    case Succ{+p} WK{+j,+d,Con{Case{Con{_,Nil{}},+o},Nil{}},_,_,+q,+n,w}:
      +l = st
      a3 = la7(l,True{})
      k = lba(w,lak(l,j,d),Nil{},o)
      +r = lab(p,e,k,WA{o},g)
      lbj(r,la7(r,False{}),q,lm(r),n,a3)
    case Succ{p} WK{j,d,Con{Case{Con{PWild{},Nil{}},o},Con{_,_}},va,vb,q,n,w}:
      lab(p,e,st,WK{j,d,[Case{[PWild{}],o}],va,vb,q,n,w},g)
    case Succ{+p} WK{+j,+d,Con{Case{Con{b8,Nil{}},+o},Con{rh,rt}},+va,+vb,+q,+n,+w}:
      +l = st
      a3 = la7(l,True{})
      +bm = lcv(lae(e,6),True{},b8)
      cr = Bool.pick(U32,U32.is_eq(bm,1),B5K_CMP_LT(),Bool.pick(U32,U32.is_eq(bm,2),B5K_CMP_EQ(),B5K_CMP_GT()))
      +b9 = laa(l,False{})
      +ba = laa(lad(b9,ICmp{lm(b9),cr,va,vb}),True{})
      +a9 = laa(ba,True{})
      +a5 = lm(a9)
      bw = lak(lan(lap(a9,TBr{lm(b9),lm(ba),a5}),lm(ba)),j,d)
      +r = lab(p,e,lba(w,bw,Nil{},o),WA{o},g)
      a2 = lan(lbj(r,la7(r,False{}),q,lm(r),n,a3),a5)
      lab(p,e,a2,WK{j,d,Con{rh,rt},va,vb,q,n,w},g)
    case Succ{+p} W7{+j,+d,+by,+ac,ae}:
      +bn = lc8(ac,e,st,by,0,Nil{})
      +r = laa(bn,False{})
      +a2 = laa(r,True{})
      w = ldy(j,d,by)
      +aa = lab(p,e,lce(a2,False{}),WR{j,d,by,ac,ae,laz(bn),lm(r),lm(a2),w},g)
      lay(lak(Bool.pick(QB,la7(aa,True{}),lan(aa,lm(a2)),aa),j,d),lm(r))
    case Succ{+p} WW{_,_,s0,_,1,_}: lab(p,e,st,WA{s0},g)
    case Succ{+p} WW{_,_,s0,_,2,_}:
      +k = lab(p,e,st,WA{s0},False{})
      lbv(k,21,[lm(k)])
    case Succ{+p} WW{+j,+d,_,+cs,_,WA4{ea,eb}}:
      +k = lab(p,e,st,WA{ea},False{})
      +r = lab(p,e,k,WA{eb},False{})
      +a2 = laa(r,False{})
      +aa = laa(a2,True{})
      w = ldy(j,d,cs)
      +af = lab(p,e,lce(aa,False{}),WK{j,d,cs,lm(k),lm(r),lm(a2),lm(aa),w},g)
      lay(lak(Bool.pick(QB,la7(af,True{}),lan(af,lm(aa)),af),j,d),lm(a2))
    case Succ{+p} WW{+j,+d,+s0,cs,_,WAU{}}:
      +k = lab(p,e,st,WG{[s0],Nil{}},False{})
      lab(p,e,k,W7{j,d,cs,laz(k),lca(e,j,d,[s0])},g)
    case Succ{_} WAH{_,_,b0,_,a7,True{},_}: lei(st,b0,a7,g)
    case Succ{_} WAH{_,_,b0,+ar,+a7,False{},True{}}:
      +k = lei(st,b0,lfb(U32.to_nat(ar),a7),False{})
      lb8(low_drop(U32,U32.to_nat(ar),a7),k,lm(k))
    case Succ{p} WAH{x,+z,_,_,_,False{},False{}}:
      +bb = U32.add(lcp(e,0),U32.add(b5k_list_len(Expr,z),2))
      lab(p,e,st,WA{ELam{[Param{bb,None{},False{},False{}}],EApp{EVar{x},b5k_list_app(Expr,z,[EVar{bb}])}}},False{})
    case Succ{p} WP{x,z,0,0,0}:
      +k = lab(p,e,st,WG{z,Nil{}},False{})
      lda(e,k,x,laz(k))
    case Succ{p} WP{+x,Con{+ty,Con{+c,Con{+t,Con{+f,Nil{}}}}},0,0,fv}:
      +c0 = b5k_str_eq(symtab_name(lbm(e),x),"Bool.pick")
      lab(p,e,st,WAE{c0,x,Con{ty,Con{c,Con{t,Con{f,Nil{}}}}},c,t,f,fv},g)
    case Succ{p} WAE{True{},_,_,c,+t,+f,_}:
      +l = st
      +j = laf(l,False{})
      +d = laf(l,True{})
      ag = la6(U32.to_nat(2048),j,UM0{},WI{[t,f]},Nil{})
      k = lbw(True{},ag,l,j,d,t,f)
      lab(p,e,k,WA{EIf{c,t,f}},g)
    case Succ{p} WAE{False{},x,z,_,_,_,fv}:
      lab(p,e,st,WAL{x,z,fv},g)
    case Succ{p} WP{x,z,0,0,fv}:
      lab(p,e,st,WAL{x,z,fv},g)
    case Succ{+p} WAL{+x,+z,fv}:
      +bo = U32.sub(fv,1)
      +cm = lbb(lae(e,3),bo)
      +ah = um_get(lae(e,2),lcp(e,2))
      +at = Bool.and(Bool.and(U32.is_ne(cm,2),U32.is_eq(b5k_list_len(Expr,z),2)),
        Bool.and(U32.is_ne(ah,0),b5k_str_eq(symtab_name(lbm(e),x),"String.append")))
      +b0 = Bool.pick(U32,at,U32.sub(ah,1),bo)
      +ar = Bool.pick(U32,at,2,cm)
      +k = lab(p,e,st,WG{ldm(z,um_get(lae(e,4),b0),0),Nil{}},False{})
      +a7 = laz(k)
      +bc = b5k_u32_list_len(a7)
      lab(p,e,k,WAH{x,z,b0,ar,a7,U32.is_eq(bc,ar),U32.is_gt(bc,ar)},g)
    case Succ{p} WP{x,Con{a,Nil{}},0,+a0,_}:
      bf = Bool.or(Bool.and(U32.is_ge(a0,1),U32.is_le(a0,18)),Bool.or(Bool.or(U32.is_eq(a0,24),U32.is_eq(a0,25)),
        Bool.or(Bool.and(U32.is_ge(a0,40),U32.is_le(a0,49)),
        Bool.or(Bool.or(U32.is_eq(a0,66),Bool.and(U32.is_ge(a0,154),U32.is_le(a0,156))),
        Bool.or(Bool.and(U32.is_ge(a0,162),U32.is_le(a0,164)),
        Bool.or(U32.is_eq(a0,166),Bool.or(U32.is_eq(a0,167),U32.is_eq(a0,170))))))))
      lab(p,e,st,WAB{x,a,a0,bf},False{})
    case Succ{p} WAB{x,a,_,True{}}:
      +bb = lcp(e,0)
      lab(p,e,st,WA{ELam{[Param{bb,None{},False{},False{}}],EApp{EVar{x},[a,EVar{bb}]}}},False{})
    case Succ{p} WAB{_,+a,a0,False{}}:
      +a4 = ld9(lbm(e),lae(e,6),a0,[a])
      +k = lab(p,e,st,WG{Bool.pick(List<&2,Expr>,Bool.and(U32.is_ge(a4,60),U32.is_lt(a4,100)),Nil{},[a]),Nil{}},False{})
      lbv(k,a4,laz(k))
    case Succ{p} WP{_,+z,0,+a0,_}:
      +a4 = ld9(lbm(e),lae(e,6),a0,z)
      +k = lab(p,e,st,WG{Bool.pick(List<&2,Expr>,Bool.and(U32.is_ge(a4,60),U32.is_lt(a4,100)),
        low_drop(Expr,1n,z),z),Nil{}},False{})
      lbv(k,a4,laz(k))
    case Succ{p} WP{_,z,lv,_,_}:
      +k = lab(p,e,st,WG{z,Nil{}},False{})
      lb8(laz(k),k,U32.sub(lv,1))
    case Succ{p} WAT{+x,0,0}:
      +an = um_get(lae(e,5),x)
      +ic = Bool.pick(U32,Bool.or(U32.is_le(an,65),U32.is_ge(an,100)),an,0)
      +t1 = lcp(e,0)
      +t2 = U32.add(t1,1)
      c1 = Bool.or(Bool.and(U32.is_ge(ic,19),U32.is_le(ic,23)),Bool.or(Bool.or(U32.is_eq(ic,26),U32.is_eq(ic,27)),
        Bool.or(Bool.and(U32.is_ge(ic,50),U32.is_le(ic,53)),Bool.or(Bool.and(U32.is_ge(ic,137),U32.is_le(ic,153)),
        Bool.or(U32.is_eq(ic,158),
        Bool.or(U32.is_eq(ic,160),Bool.or(U32.is_eq(ic,161),Bool.or(U32.is_eq(ic,165),U32.is_eq(ic,186)))))))))
      lab(p,e,st,Bool.pick(QZ,U32.is_zero(ic),WA{ECtr{x,Nil{}}},
        WA{Bool.pick(Expr,c1,ELam{[Param{t1,None{},False{},False{}}],EApp{EVar{x},[EVar{t1}]}},
        ELam{[Param{t1,None{},False{},False{}}],
        ELam{[Param{t2,None{},False{},False{}}],EApp{EVar{x},[EVar{t1},EVar{t2}]}}})}),False{})
    case Succ{p} WAT{+x,0,+cn}:
      +ar = lbb(lae(e,3),U32.sub(cn,1))
      +t1 = lcp(e,0)
      +t2 = U32.add(t1,1)
      lab(p,e,st,Bool.pick(QZ,U32.is_zero(ar),WA{EApp{EVar{x},Nil{}}},WA{Bool.pick(Expr,U32.is_eq(ar,2),
        ELam{[Param{t1,None{},False{},False{}}],
        ELam{[Param{t2,None{},False{},False{}}],EApp{EVar{x},[EVar{t1},EVar{t2}]}}},
        ELam{[Param{t1,None{},False{},False{}}],EApp{EVar{x},[EVar{t1}]}})}),False{})
    case Succ{_} WAT{_,lv,_}: lay(st,U32.sub(lv,1))
    case Succ{_} WA{ENum{v}}: lai(st,v)
    case Succ{_} WA{EFlt{co}}: (+k = laa(st,False{});lad(k,IFlt{lm(k),co}))
    case Succ{_} WA{EChr{c}}: lai(st,c)
    case Succ{_} WA{EUnit{}}: lar(st,7,Nil{})
    case Succ{_} WA{EStr{s}}: lgg(s,st)
    case Succ{p} WA{EVar{+x}}:
      +l = st
      lab(p,e,l,WAT{x,um_get(laf(l,False{}),x),um_get(lae(e,2),x)},g)
    case Succ{p} WA{ERef{x}}: lab(p,e,st,WA{EVar{x}},g)
    case Succ{+p} WA{EOp{+op,+a,+b}}:
      +l = st
      +bh = Bool.or(U32.is_eq(op,19),Bool.and(U32.is_zero(op),Bool.or(lau(16n,e,laf(l,False{}),laf(l,True{}),a),
        lau(16n,e,laf(l,False{}),laf(l,True{}),b))))
      +bi = Bool.and(U32.is_zero(op),Bool.or(lbr(8n,e,a),lbr(8n,e,b)))
      +k = lab(p,e,l,WA{a},False{})
      +r = lab(p,e,k,WA{b},False{})
      lfx(bh,U32.is_zero(op),bi,e,r,op,lm(k),lm(r))
    case Succ{p} WA{EUnOp{1,a}}: lab(p,e,st,WA{a},g)
    case Succ{p} WA{EUnOp{+op,a}}:
      +k = lab(p,e,st,WA{a},False{})
      (+su = laa(k,False{});lad(su,IUn{lm(su),Bool.pick(U32,U32.is_eq(op,9),1,op),lm(k)}))
    case Succ{+p} WL{pa,pb,WAP{a,i,sc},+o}:
      +l = st
      +k = lab(p,e,l,WA{a},False{})
      +r = lab(p,e,k,WA{i},False{})
      +a2 = lam(r,True{},78,[lm(k),lm(r)])
      lak(lab(p,e,lbu(64n,e,a2,[pa,pb],[lm(k),lm(a2)],[0,sc],o,0,False{}),WA{o},g),laf(l,False{}),laf(l,True{}))
    case Succ{+p} WL{pa,pb,WAI{ct,z,cv},+o}:
      +l = st
      +k = lab(p,e,l,WG{z,Nil{}},False{})
      +r = laa(k,False{})
      +a2 = laa(r,False{})
      lak(lab(p,e,lbu(64n,e,lad(a2,IArrOp{[lm(r),lm(a2)],ct,laz(k)}),[pa,pb],
        [lm(r),lm(a2)],[0,cv],o,0,False{}),WA{o},g),laf(l,False{}),laf(l,True{}))
    case Succ{+p} WL{pa,pb,WAX{+a,+b},+o}:
      +l = st
      sa = lb3(e,laf(l,False{}),laf(l,True{}),a)
      sb = lb3(e,laf(l,False{}),laf(l,True{}),b)
      +k = lab(p,e,l,WA{a},False{})
      +r = lab(p,e,k,WA{b},False{})
      lak(lab(p,e,lbu(64n,e,r,[pa,pb],[lm(k),lm(r)],[sa,sb],o,0,False{}),WA{o},g),laf(l,False{}),laf(l,True{}))
    case Succ{+p} WL{pa,pb,WAJ{a8},o}:
      lab(p,e,st,W8{PPair{pa,pb},a8,o},g)
    case Succ{+p} W8{c2,+a8,+o}:
      +l = st
      bk = lb3(e,laf(l,False{}),laf(l,True{}),a8)
      +k = lab(p,e,l,WA{a8},False{})
      lak(lab(p,e,lbu(64n,e,k,[c2],[lm(k)],[bk],o,0,False{}),WA{o},g),laf(l,False{}),laf(l,True{}))
    case Succ{+p} WA{ELet{PPair{pa,pb},a8,o}}:
      +l = st
      lab(p,e,l,WL{pa,pb,lc4(e,laf(l,False{}),laf(l,True{}),a8),o},g)
    case Succ{+p} WA{ELet{PCtr{+x,Con{+pa,Con{+pb,Nil{}}}},+a8,+o}}:
      +l = st
      lab(p,e,l,Bool.pick(QZ,U32.is_eq(um_get(lae(e,6),x),13),WL{pa,pb,lc4(e,laf(l,False{}),laf(l,True{}),a8),o},
        W8{PCtr{x,[pa,pb]},a8,o}),g)
    case Succ{+p} WA{ELet{c2,a8,o}}: lab(p,e,st,W8{c2,a8,o},g)
    case Succ{+p} WA{EIf{aj,ENum{1},ENum{0}}}: lab(p,e,st,WA{aj},g)
    case Succ{+p} WA{EIf{aj,ENum{0},ENum{1}}}:
      +k = lab(p,e,st,WA{aj},False{})
      lbv(k,21,[lm(k)])
    case Succ{+p} WA{EIf{aj,+t,+f}}:
      +l = st
      +j = laf(l,False{})
      +d = laf(l,True{})
      +ag = la6(U32.to_nat(2048),j,UM0{},WI{[t,f]},Nil{})
      +k = lab(p,e,l,WA{aj},False{})
      +r = laa(k,True{})
      +a2 = laa(r,True{})
      +aa = laa(a2,True{})
      +af = laa(aa,False{})
      c3 = lan(lap(af,TBr{lm(k),lm(r),lm(a2)}),lm(r))
      c4 = lbw(False{},ag,c3,j,d,t,f)
      +c5 = lab(p,e,c4,WA{t},g)
      +cp = lbj(c5,la7(c5,False{}),lm(af),lm(c5),lm(aa),False{})
      c6 = lak(lan(cp,lm(a2)),j,d)
      ca = lbw(False{},ag,c6,j,d,f,t)
      +cb = lab(p,e,ca,WA{f},g)
      +cc = lbj(cb,la7(cb,False{}),lm(af),lm(cb),lm(aa),la7(cp,True{}))
      lay(lak(Bool.pick(QB,la7(cc,True{}),lan(cc,lm(aa)),cc),j,d),lm(af))
    case Succ{p} WA{ECtr{x,fs}}:
      +k = lab(p,e,st,WG{fs,Nil{}},False{})
      lda(e,k,x,laz(k))
    case Succ{p} WA{EApp{ERef{x},z}}: lab(p,e,st,WA{EApp{EVar{x},z}},g)
    case Succ{p} WA{EApp{EVar{+x},z}}:
      +l = st
      lab(p,e,l,
        WP{x,z,um_get(laf(l,False{}),x),(+an = um_get(lae(e,5),x);Bool.pick(U32,Bool.or(U32.is_le(an,65),U32.is_ge(an,
          100)),an,0)),
        um_get(lae(e,2),x)},g)
    case Succ{+p} WA{EApp{cd,z}}:
      +k = lab(p,e,st,WA{cd},False{})
      +r = lab(p,e,k,WG{z,Nil{}},False{})
      lb8(laz(r),r,lm(k))
    case Succ{+p} WA{EMat{Con{a8,Nil{}},Con{Case{Con{PPair{pa,pb},Nil{}},o},Nil{}}}}:
      +l = st
      lab(p,e,l,WL{pa,pb,lc4(e,laf(l,False{}),laf(l,True{}),a8),o},g)
    case Succ{+p} WA{EMat{Con{+s0,Nil{}},+cs}}:
      +l = st
      +j = laf(l,False{})
      +d = laf(l,True{})
      lab(p,e,l,WW{j,d,s0,cs,le0(lae(e,6),cs),lfd(e,j,s0,cs)},g)
    case Succ{+p} WA{EMat{+au,+cs}}:
      +l = st
      +j = laf(l,False{})
      +d = laf(l,True{})
      u = lca(e,j,d,au)
      +k = lab(p,e,l,WG{au,Nil{}},False{})
      lab(p,e,k,W7{j,d,cs,laz(k),u},g)
    case Succ{p} WA{EAnn{EDo{+ss},ce}}:
      +th = la4(lbm(e),ce)
      +e1 = Bool.pick(QD,String.is_empty(th),(+bd = la3(lbm(e),lae(e,9),ss);Bool.pick(QD,String.is_empty(bd),e,lbp(bd,
        e))),lbp(th,e))
      lab(p,e1,st,WA{lbk(e1,ss)},g)
    case Succ{p} WA{EAnn{+v,ce}}:
      +bp = lbm(e)
      +th = la4(bp,ce)
      +br = b5k_str_eq(th,"F32")
      +bs = b5k_str_eq(th,"Nat")
      +av = Bool.or(br,Bool.or(b5k_str_eq(th,"U32"),bs))
      +v2 = Bool.pick(Expr,av,lc7(32n,Bool.pick(U32,br,1,Bool.pick(U32,bs,2,0)),v),v)
      lab(p,e,st,WA{Bool.pick(Expr,Bool.or(String.is_empty(th),av),v2,lbq(32n,bp,th,v2))},g)
    case Succ{p} WA{EList{es}}:
      +k = lab(p,e,st,WG{es,Nil{}},False{})
      lec(laz(k),k)
    case Succ{+p} WA{EPair{a,b}}:
      +k = lab(p,e,st,WA{a},False{})
      +r = lab(p,e,k,WA{b},False{})
      lar(r,6,[lm(k),lm(r)])
    case Succ{+p} WA{EArrNew{es}}:
      match es:
        case Con{v,Con{cw,Con{_,Nil{}}}}:
          +k = lab(p,e,st,WA{v},False{})
          +r = lab(p,e,k,WA{cw},False{})
          lam(r,True{},71,[lm(r),lm(k)])
        case Con{v,Con{ENum{+bl},Nil{}}}:
          +k = lab(p,e,st,WA{v},False{})
          +r = lai(k,ldi(32n,bl,0,U32.is_le(bl,1)))
          lam(r,True{},71,[lm(r),lm(k)])
        case Con{v,Con{bl,Nil{}}}: lab(p,e,st,WA{EApp{EVar{lcp(e,1)},[bl,v]}},g)
        case _: lai(st,0)
    case Succ{+p} WA{EArrGet{+a,i}}:
      +l = st
      +ao = U32.is_eq(lcz(laf(l,True{}),a),1)
      +k = lab(p,e,l,WA{a},False{})
      +r = lab(p,e,k,WA{i},False{})
      lby(ao,r,lm(k),lm(r))
    case Succ{+p} WA{EArrSet{+a,i,+v}}:
      +l = st
      +ao = Bool.or(lau(16n,e,laf(l,False{}),laf(l,True{}),v),U32.is_eq(lcz(laf(l,True{}),a),1))
      +k = lab(p,e,l,WA{a},False{})
      +r = lab(p,e,k,WA{i},False{})
      +a2 = lab(p,e,r,WA{v},False{})
      lam(a2,True{},Bool.pick(U32,ao,79,73),[lm(k),lm(r),lm(a2)])
    case Succ{p} WA{EDo{+ss}}:
      +bd = la3(lbm(e),lae(e,9),ss)
      +e2 = Bool.pick(QD,String.is_empty(bd),e,lbp(bd,e))
      lab(p,e2,st,WA{lbk(e2,ss)},g)
    case Succ{p} WA{ELam{ps,+o}}:
      match ps:
        case Nil{}: lab(p,e,st,WA{o},g)
        case Con{p0,Con{p1,ad}}: lab(p,e,st,WA{lev(Con{p0,Con{p1,ad}},o)},g)
        case Con{+p0,Nil{}}:
          +l = st
          +be = lfv(p0,o)
          +sc = U32.add(lcp(e,0),32)
          +p1 = Bool.pick(Param,be,Param{sc,None{},False{},True{}},p0)
          +b1 = Bool.pick(Expr,be,lfs(e,sc,U32.add(lcp(e,0),64),o),o)
          +ag = b5k_list_rev(U32,la6(U32.to_nat(2048),laf(l,False{}),um_set(UM0{},chk_pm_sym(p1),1),WB{b1},Nil{}))
          +ap = b5k_u32_list_len(ag)
          +ar = U32.add(ap,1)
          +ab = lab(p,e,lcr(lbm(e),lae(e,6),[p1],
            ldn(laf(l,True{}),ag,QB{4294967295,ar,1,0,Nil{},Nil{},False{},0,Nil{},UM0{},UM0{},False{},lgo(l)},0,b1),
              ap,b1),
            WA{b1},True{})
          +k = laa(lc3(l,le1(ap,ar,lap(ab,TRet{lm(ab)}))),False{})
          lad(k,ICtor{lm(k),lgn(ab),opt_mapl(~U32,~U32Map,~U32,~(m => s => lbb(m,s)),laf(l,False{}),ag)})
    case Succ{_} _: lai(st,0)
def ldq(e: List<&2,QO>,+c: U32,f: List<&2,IrSwitchArm>,g: List<&2,IrBlock>) -> List<&2,IrBlock> & List<&2,IrSwitchArm>:
  match e:
    case Nil{}: (b5k_list_rev(IrBlock,g),b5k_list_rev(IrSwitchArm,f))
    case Con{QO{i,+h,+d},t}:
      j = lbh(U32.to_nat(d),QB{0,2,1,0,Nil{},Nil{},False{},0,Nil{},UM0{},UM0{},False{},QI{0,0,Nil{},Nil{},Nil{},0,
        Nil{},RVEmpty{}}},
        Nil{})
      +a = U32.add(2,d)
      +b = laz(j)
      k = Bool.pick(List<&2,IrOp>,U32.is_zero(d),[ISink{0},ICallDirect{a,h,[1]}],
        [ITake{b,0},ICallDirect{a,h,b5k_list_app(U32,b,[1])}])
      ldq(t,U32.add(c,1),Con{IrArm{i,c},f},Con{IrBlock{c,k,TRet{a}},g})
def lfm(e: QO,a: U32) -> U32:
  QO{_,_,b} = e;U32.max(a,b)
def lft(+a: List<&2,QO>) -> IrFn:
  ld8(List<&2,IrBlock>,List<&2,IrSwitchArm>,IrFn,ldq(a,3,Nil{},Nil{}),b => c => IrFn{0,"__b5k_apply",2,
    U32.max(5,U32.add(4,opt_foldl0(~QO,~U32,~lfm,a,0))),True{},False{},False{},
    Con{IrBlock{0,[ITag{2,0}],TSwitch{2,Con{IrArm{38,1},c},2}},
    Con{IrBlock{1,[ISink{0},IConst{3,0},ICtor{4,12,[1,3]}],TRet{4}},Con{IrBlock{2,Nil{},TFail{1}},b}}}})
type QQ is Data:
  QQ{is_pure: Bool,desc: List<&2,U32>,names: List<&2,String>}
def lb1(b: List<&2,LawDef>,+a: U32) -> Maybe<&2,Expr>:
  match b:
    case Nil{}: None{}
    case Con{LawDef{s,_,ret},t}: Bool.pick(Maybe<&2,Expr>,U32.is_eq(s,a),Some{ret},lb1(t,a))
def lch(c: List<&2,Def>,+b: List<&2,LawDef>,+a: U32) -> Maybe<&2,Expr>:
  match c:
    case Nil{}: lb1(b,a)
    case Con{Def{s,_,Some{r},_,_,_},t}:
      Bool.pick(Maybe<&2,Expr>,U32.is_eq(s,a),Some{r},lch(t,b,a))
    case Con{Def{s,_,None{},_,_,_},t}:
      Bool.pick(Maybe<&2,Expr>,U32.is_eq(s,a),lb1(b,a),lch(t,b,a))
def ler(c: Nat,e: Expr,a: List<&2,Expr>) -> List<&2,Expr>:
  match c e:
    case 0n _: Con{e,a}
    case 1n+p EOp{5,l,r}: ler(p,l,Con{r,a})
    case 1n+_ b: Con{b,a}
def lew(a: List<&2,Expr>) -> Expr:
  match a:
    case Nil{}: EUnit{}
    case Con{h,Nil{}}: h
    case Con{h,t}: EOp{5,h,lew(t)}
def las(a: Nat,e: Expr) -> Expr: lew(ler(a,e,Nil{}))
def lbf(b: List<&2,Expr>,a: Expr) -> Expr:
  match b:
    case Nil{}: a
    case Con{h,Nil{}}: h
    case Con{_,t}: lbf(t,a)
def lbg(e: Expr) -> List<&2,Expr>:
  match e:
    case EApp{_,a}: a
    case _: Nil{}
def lcl(+a: String) -> U32:
  b = Bool.pick(U32,b5k_str_eq(a,"Cmp"),8,Bool.pick(U32,b5k_str_eq(a,"Pair"),9,Bool.pick(U32,b5k_str_eq(a,"Unit"),10,
    Bool.pick(U32,b5k_str_eq(a,"Equal"),11,Bool.pick(U32,b5k_str_eq(a,"Maybe"),12,
    Bool.pick(U32,b5k_str_eq(a,"Result"),13,Bool.pick(U32,b5k_str_eq(a,"Either"),14,
    Bool.pick(U32,b5k_str_eq(a,"Sigma"),15,Bool.pick(U32,b5k_str_eq(a,"Array"),16,0)))))))))
  Bool.pick(U32,b5k_str_eq(a,"IO"),1,Bool.pick(U32,b5k_str_eq(a,"F32"),2,Bool.pick(U32,b5k_str_eq(a,"Nat"),3,
    Bool.pick(U32,b5k_str_eq(a,"Char"),4,Bool.pick(U32,b5k_str_eq(a,"String"),5,
    Bool.pick(U32,b5k_str_eq(a,"Bool"),6,Bool.pick(U32,b5k_str_eq(a,"List"),7,b)))))))
type QC is Data:
  QC{words: List<&2,U32>,names: List<&2,String>,nnames: U32,seen: List<&2,QV>}
type QAA is Data:
  WJ{a: Expr,b: Expr}
  W3{xs: List<&2,Expr>,ys: List<&2,Expr>}
def lbi(+a: Nat,w: QAA) -> Bool:
  match a w:
    case 0n _: False{}
    case 1n+_ W3{Nil{},Nil{}}: True{}
    case 1n++p W3{Con{x,h},Con{y,i}}: Bool.and(lbi(p,WJ{x,y}),lbi(p,W3{h,i}))
    case 1n+_ W3{_,_}: False{}
    case 1n+_ WJ{EVar{b},EVar{c}}: U32.is_eq(b,c)
    case 1n+_ WJ{ERef{b},ERef{c}}: U32.is_eq(b,c)
    case 1n+_ WJ{ENum{f},ENum{g}}: U32.is_eq(f,g)
    case 1n++p WJ{EApp{j,d},EApp{k,e}}: Bool.and(lbi(p,WJ{j,k}),lbi(p,W3{d,e}))
    case 1n++p WJ{ECtr{b,d},ECtr{c,e}}: Bool.and(U32.is_eq(b,c),lbi(p,W3{d,e}))
    case 1n++p WJ{EOp{l,d,m},EOp{n,e,o}}:
      Bool.and(U32.is_eq(l,n),Bool.and(lbi(p,WJ{d,e}),lbi(p,WJ{m,o})))
    case 1n+p WJ{EAnn{f,_},q}: lbi(p,WJ{f,q})
    case 1n+p WJ{r,EAnn{g,_}}: lbi(p,WJ{r,g})
    case 1n+_ WJ{_,_}: False{}
type QV is Data:
  QV{ty: Expr,base: U32}
def ldj(c: List<&2,QV>,+a: Expr) -> Maybe<&2,U32>:
  match c:
    case Nil{}: None{}
    case Con{QV{s,b},t}:
      Bool.pick(Maybe<&2,U32>,lbi(U32.to_nat(128),WJ{s,a}),Some{b},ldj(t,a))
def lb7(c: List<&2,Expr>,b: Expr) -> Expr:
  match c:
    case Con{a,Con{_,Nil{}}}: a
    case Con{_,t}: lb7(t,b)
    case Nil{}: b
def lfy(e: Expr) -> Expr:
  match e:
    case ELam{_,b}: b
    case a: a
def ldz(d: List<&2,Param>,b: List<&2,Expr>,+c: U32) -> Maybe<&2,Expr>:
  match d b:
    case Con{Param{s,_,_,_},e} Con{a,f}:
      Bool.pick(Maybe<&2,Expr>,U32.is_eq(s,c),Some{a},ldz(e,f,c))
    case _ _: None{}
type Q5 is Data:
  WH{e: Expr}
  WY{es: List<&2,Expr>}
  W2{cs: List<&2,Case>}
def leh(e: Expr) -> List<&2,Case>:
  match e:
    case EMat{_,a}: a
    case _: Nil{}
def lao(+i: Nat,+d: List<&2,Param>,+c: List<&2,Expr>,w: Q5) -> Expr:
  match i w:
    case 0n WH{e}: e
    case 0n WY{j}: EList{j}
    case 0n W2{m}: EMat{Nil{},m}
    case 1n+_ WY{Nil{}}: EList{Nil{}}
    case 1n++p WY{Con{h,t}}:
      EList{Con{lao(p,d,c,WH{h}),b5k_chk_un_elist(lao(p,d,c,WY{t}))}}
    case 1n+_ W2{Nil{}}: EMat{Nil{},Nil{}}
    case 1n++p W2{Con{Case{n,k},t}}:
      EMat{Nil{},Con{Case{n,lao(p,d,c,WH{k})},leh(lao(p,d,c,W2{t}))}}
    case 1n+_ WH{EVar{+s}}: Maybe.default(&2,Expr,ldz(d,c,s),EVar{s})
    case 1n++p WH{EApp{f,j}}:
      EApp{lao(p,d,c,WH{f}),b5k_chk_un_elist(lao(p,d,c,WY{j}))}
    case 1n+p WH{ECtr{s,j}}: ECtr{s,b5k_chk_un_elist(lao(p,d,c,WY{j}))}
    case 1n++p WH{EOp{o,a,b}}: EOp{o,lao(p,d,c,WH{a}),lao(p,d,c,WH{b})}
    case 1n+p WH{ELam{q,b}}: ELam{q,lao(p,d,c,WH{b})}
    case 1n+p WH{EUnOp{o,a}}: EUnOp{o,lao(p,d,c,WH{a})}
    case 1n++p WH{EAnn{v,r}}: EAnn{lao(p,d,c,WH{v}),lao(p,d,c,WH{r})}
    case 1n++p WH{EMat{l,m}}:
      EMat{b5k_chk_un_elist(lao(p,d,c,WY{l})),leh(lao(p,d,c,W2{m}))}
    case 1n+_ WH{g}: g
def lcd(a: Nat,c: List<&2,Param>,b: List<&2,Expr>,e: Expr) -> Expr:
  lao(a,c,b,WH{e})
def ldt(b: List<&2,CtorDef>,a: U32) -> U32:
  match b:
    case Nil{}: a
    case Con{CtorDef{_,_,c},t}: ldt(t,U32.add(a,U32.add(3,U32.mul(2,b5k_list_len(Param,c)))))
def lc1(a: List<&2,U32>,c: QC) -> QC:
  QC{d,e,b,f} = c;QC{b5k_list_app(U32,a,d),e,b,f}
type Q6 is Data:
  WE{e: Expr,base: U32,names: List<&2,String>,nnames: U32,in_adt: Bool}
  WAV{code: U32,o: Expr,base: U32,names: List<&2,String>,nnames: U32,in_adt: Bool}
  WAO{b: Expr,nnames: U32,fst_idx: U32,sb: QC,in_adt: Bool}
  WAW{b: Expr,nnames: U32,c0: U32,c1: U32,idx_a: U32,sb: QC}
  WAA{mt: Maybe<&2,TypeDef>,o: Expr,base: U32,names: List<&2,String>,nnames: U32}
  WAG{cs: List<&2,CtorDef>,tps: List<&2,Param>,targs: List<&2,Expr>,sub_idx: U32,hdr_acc: List<&2,U32>,
    sub_acc: List<&2,U32>,names: List<&2,String>,nnames: U32}
  W4{fs: List<&2,Param>,j: U32,rest_cs: List<&2,CtorDef>,tps: List<&2,Param>,targs: List<&2,Expr>,
    sub_idx: U32,hdr_acc: List<&2,U32>,sub_acc: List<&2,U32>,names: List<&2,String>,nnames: U32}
  WAC{hit: Maybe<&2,U32>,ft: Expr,ft_rest: List<&2,Param>,j: U32,rest_cs: List<&2,CtorDef>,tps: List<&2,
    Param>,targs: List<&2,Expr>,sub_idx: U32,hdr_acc: List<&2,U32>,sub_acc: List<&2,U32>,names: List<&2,
    String>,nnames: U32}
  WAR{sb: QC,ft_rest: List<&2,Param>,j: U32,rest_cs: List<&2,CtorDef>,tps: List<&2,Param>,
    targs: List<&2,Expr>,sub_idx: U32,hdr_acc: List<&2,U32>,sub_acc: List<&2,U32>}
def lb9(e: List<&2,Def>,+a: U32) -> Maybe<&2,Def>:
  match e:
    case Nil{}: None{}
    case Con{Def{+s,f,ret,b,c,d},t}:
      Bool.pick(Maybe<&2,Def>,U32.is_eq(s,a),Some{Def{s,f,ret,b,c,d}},lb9(t,a))
def ld2(e: Expr) -> Expr:
  match e:
    case EUnOp{1,x}: x
    case a: a
type QY is Data:
  W0{}
  WO{pfs: List<&2,Pat>,efs: List<&2,Expr>,ps: List<&2,Param>,vs: List<&2,Expr>}
def lgf(+a: SymTab,h: Pat,e: Expr,b: List<&2,Pat>,c: List<&2,Expr>,d: List<&2,Param>,f: List<&2,Expr>) -> QY:
  match h e:
    case PWild{} _: WO{b,c,d,f}
    case PVar{s,_} k: WO{b,c,Con{Param{s,None{},False{},False{}},d},Con{k,f}}
    case PNum{n} ENum{m}: Bool.pick(QY,U32.is_eq(n,m),WO{b,c,d,f},W0{})
    case PCtr{g,Nil{}} ENum{0}:
      Bool.pick(QY,b5k_str_eq(symtab_name(a,g),"Zero"),WO{b,c,d,f},W0{})
    case PCtr{g,Con{l,Nil{}}} ENum{+m}:
      Bool.pick(QY,Bool.and(U32.is_gt(m,0),b5k_str_eq(symtab_name(a,g),"Succ")),
        WO{Con{l,b},Con{ENum{U32.sub(m,1)},c},d,f},W0{})
    case PCtr{g,i} ECtr{o,j}:
      Bool.pick(QY,U32.is_eq(g,o),WO{b5k_list_app(Pat,i,b),b5k_list_app(Expr,j,c),d,f},W0{})
    case PPair{p,q} EPair{r,t}: WO{Con{p,Con{q,b}},Con{r,Con{t,c}},d,f}
    case _ _: W0{}
type Q8 is Data:
  WAN{}
  WA3{ps: List<&2,Param>,vs: List<&2,Expr>}
def lf1(b: Nat,+a: SymTab,e: QY) -> Q8:
  match b e:
    case 0n _: WAN{}
    case _ W0{}: WAN{}
    case _ WO{Nil{},Nil{},c,d}: WA3{c,d}
    case 1n+p WO{Con{f,g},Con{h,i},c,d}: lf1(p,a,lgf(a,f,h,g,i,c,d))
    case _ _: WAN{}
type Q3 is Data:
  WF{e: Expr}
  WAD{es: List<&2,Expr>,acc: List<&2,Expr>,cs: List<&2,Case>,orig: Expr}
  W1{scrs: List<&2,Expr>,cs: List<&2,Case>,orig: Expr}
  W6{r: Q8,scrs: List<&2,Expr>,body: Expr,t: List<&2,Case>,orig: Expr}
  WX{md: Maybe<&2,Def>,args: List<&2,Expr>,orig: Expr}
def le6(f: Bool,d: List<&2,Param>,b: Expr,+a: List<&2,Expr>) -> Maybe<&2,Expr>:
  match f d b:
    case True{} _ _: Some{lcd(16n,d,opt_mapl0(~Expr,~Expr,~ld2,a),b)}
    case False{} Nil{} ELam{+e,c}:
      Bool.pick(Maybe<&2,Expr>,U32.is_eq(b5k_list_len(Param,e),b5k_list_len(Expr,a)),
        Some{lcd(16n,e,opt_mapl0(~Expr,~Expr,~ld2,a),c)},None{})
    case _ _ _: None{}
def laq(m: Nat,+c: SymTab,+i: List<&2,Def>,n: Q3) -> Expr:
  match m n:
    case 0n WF{w}: w
    case 0n WAD{_,_,_,b}: b
    case 0n W1{_,_,b}: b
    case 0n W6{_,_,_,_,b}: b
    case 0n WX{_,_,b}: b
    case 1n+p WF{EUnOp{1,a}}: laq(p,c,i,WF{a})
    case 1n+p WF{EAnn{v,_}}: laq(p,c,i,WF{v})
    case 1n+p WF{EMat{+e,+l}}: laq(p,c,i,WAD{e,Nil{},l,EMat{e,l}})
    case 1n+p WF{EVar{+s}}:
      laq(p,c,i,Bool.pick(Q3,U32.is_zero(lcl(symtab_name(c,s))),WX{lb9(i,s),Nil{},EVar{s}},WF{EVar{s}}))
    case 1n+p WF{EApp{EAnn{f,_},d}}: laq(p,c,i,WF{EApp{f,d}})
    case 1n+p WF{EApp{EVar{+s},+d}}:
      laq(p,c,i,Bool.pick(Q3,U32.is_zero(lcl(symtab_name(c,s))),WX{lb9(i,s),d,EApp{EVar{s},d}},WF{EApp{EVar{s},d}}))
    case _ WF{j}: j
    case 1n+p WAD{Nil{},k,l,b}: laq(p,c,i,W1{b5k_list_rev(Expr,k),l,b})
    case 1n++p WAD{Con{h,t},k,l,b}:
      laq(p,c,i,WAD{t,Con{laq(p,c,i,WF{h}),k},l,b})
    case _ W1{_,Nil{},b}: b
    case 1n+p W1{+e,Con{Case{o,g},t},b}:
      laq(p,c,i,W6{lf1(32n,c,WO{o,e,Nil{},Nil{}}),e,g,t,b})
    case 1n+p W6{WA3{r,u},_,g,_,_}:
      laq(p,c,i,WF{lcd(16n,r,u,g)})
    case 1n+p W6{WAN{},e,_,t,b}: laq(p,c,i,W1{e,t,b})
    case _ WX{None{},_,b}: b
    case 1n+p WX{Some{Def{_,+q,_,g,_,_}},+d,b}:
      laq(p,c,i,WF{Maybe.default(&2,Expr,le6(U32.is_eq(b5k_list_len(Param,q),b5k_list_len(Expr,d)),q,g,d),b)})
def lb6(a: Nat,b: SymTab,c: List<&2,Def>,e: Expr) -> Expr:
  laq(a,b,c,WF{e})
type Q7 is Data:
  WAS{e: Expr}
  WA0{cs: List<&2,Case>,acc: U32}
  WA2{s: U32,md: Maybe<&2,Def>}
def la9(g: Nat,+b: SymTab,+d: List<&2,Def>,+a: U32,t: Q7) -> U32:
  match g t:
    case 0n _: 0
    case 1n+_ WAS{EUnit{}}: 2
    case 1n+_ WAS{EEmpty{}}: 1
    case 1n+_ WAS{EVar{s}}:
      +i = symtab_name(b,s)
      Bool.pick(U32,b5k_str_eq(i,"Unit"),2,Bool.pick(U32,b5k_str_eq(i,"Empty"),1,0))
    case 1n+p WAS{EApp{EVar{+s},_}}:
      Bool.pick(U32,U32.is_eq(s,a),1,Bool.pick(U32,U32.is_eq(a,4294967295),la9(p,b,d,a,WA2{s,lb9(d,s)}),0))
    case 1n+p WA2{s,Some{Def{_,_,_,e,_,_}}}: la9(p,b,d,s,WAS{e})
    case _ WA2{_,None{}}: 0
    case 1n+p WAS{EMat{_,j}}: la9(p,b,d,a,WA0{j,0})
    case _ WAS{_}: 0
    case _ WA0{Nil{},f}: f
    case 1n++p WA0{Con{Case{_,e},h},+f}:
      +c = la9(p,b,d,a,WAS{e})
      Bool.pick(U32,U32.is_zero(c),0,la9(p,b,d,a,WA0{h,U32.max(f,c)}))
def ley(+b: SymTab,+a: List<&2,Def>,e: Expr) -> Bool:
  match e:
    case EApp{EVar{+s},_}: U32.is_eq(la9(16n,b,a,4294967295,WA2{s,lb9(a,s)}),2)
    case EMat{_,c}: U32.is_eq(la9(16n,b,a,4294967295,WA0{c,0}),2)
    case _: False{}
def lfw(a: SymTab,c: List<&2,CtorDef>) -> Bool:
  match c:
    case Con{CtorDef{b,_,_},Nil{}}: b5k_str_eq(symtab_name(a,b),"U32")
    case _: False{}
def lag(+a7: Nat,+h: SymTab,+g: List<&2,TypeDef>,+i: List<&2,Def>,+t: U32Map,+f: List<&2,QV>,a8: Q6) -> QC:
  match a7 a8:
    case 0n _: QC{[0],Nil{},0,f}
    case 1n+p WAO{b,d,+q,QC{+wa,na,a5,_},m}:
      +a1 = U32.add(q,b5k_u32_list_len(wa))
      lc1(b5k_list_app(U32,[7,1,1,d,6,2,0,q,1,a1],wa),lag(p,h,g,i,t,f,WE{lb6(64n,h,i,b),a1,na,a5,m}))
    case 1n+p WAW{b,+d,c0,c1,+w,QC{+wa,na,a5,_}}:
      +a2 = U32.add(w,b5k_u32_list_len(wa))
      lc1(b5k_list_app(U32,[7,1,2,d,c0,1,0,w,U32.add(d,1),c1,1,0,a2],wa),
        lag(p,h,g,i,t,f,WE{las(64n,b),a2,na,a5,True{}}))
    case 1n+_ WAA{None{},o,_,+e,+d}:
      Bool.pick(QC,ley(h,i,o),QC{[7,1,1,d,7,0],b5k_list_app(String,e,["Unit"]),U32.add(d,1),f},QC{[0],e,d,f})
    case 1n+p WAA{Some{TypeDef{_,x,_,+a0}},+o,+n,+e,+d}:
      +k = U32.add(n,U32.add(3,ldt(a0,0)))
      low_if(QC,lfw(h,a0),_ => QC{[0],e,d,f},_ => lag(p,h,g,i,t,Con{QV{o,n},f},
        WAG{a0,x,lbg(o),k,[7,1,b5k_list_len(CtorDef,a0)],Nil{},e,d}))
    case 1n+_ WAG{Nil{},_,_,_,y,z,e,d}:
      QC{b5k_list_app(U32,y,z),e,d,f}
    case 1n+p WAG{Con{CtorDef{+a4,_,+fs},r},x,l,k,y,z,e,+d}:
      a9 = b5k_list_app(U32,y,[d,lbb(t,a4),b5k_list_len(Param,fs)])
      lag(p,h,g,i,t,f,W4{fs,0,r,x,l,k,a9,z,b5k_list_app(String,e,[symtab_name(h,a4)]),U32.add(d,1)})
    case 1n+p W4{Nil{},_,r,x,l,k,y,z,e,d}:
      lag(p,h,g,i,t,f,WAG{r,x,l,k,y,z,e,d})
    case 1n+p W4{Con{Param{_,ab,_,_},u},j,r,+x,+l,k,y,z,e,d}:
      +ft = lb6(64n,h,i,lcd(16n,x,l,Maybe.default(&2,Expr,ab,ENum{0})))
      lag(p,h,g,i,t,f,WAC{ldj(f,ft),ft,u,j,r,x,l,k,y,z,e,d})
    case 1n+p WAC{Some{a6},_,u,+j,r,x,l,k,y,z,e,d}:
      lag(p,h,g,i,t,f,W4{u,U32.add(j,1),r,x,l,k,b5k_list_app(U32,y,[j,a6]),z,e,d})
    case 1n++p WAC{None{},ft,u,j,r,x,l,+k,y,z,e,d}:
      lag(p,h,g,i,t,f,WAR{lag(p,h,g,i,t,f,WE{las(64n,ft),k,e,d,True{}}),u,j,r,x,l,k,y,z})
    case 1n+p WAR{QC{+sw,sn,ac,ss},u,+j,r,x,l,+k,y,z}:
      lag(p,h,g,i,t,ss,W4{u,U32.add(j,1),r,x,l,U32.add(k,b5k_u32_list_len(sw)),
        b5k_list_app(U32,y,[j,k]),b5k_list_app(U32,z,sw),sn,ac})
    case 1n++p WAV{aa,+o,+n,+e,+d,+m}:
      match aa:
        case 2: QC{[1],e,d,f}
        case 3:
          +mt = chk_maybe(U32,Maybe<&2,TypeDef>,la2(o),None{},s => b5k_chk_find_tdef(h,g,True{},s,""))
          a3 = chk_maybe(TypeDef,Bool,mt,False{},td => Bool.not(chk_any(~CtorDef,~SymTab,
              ~(sy => c => b5k_str_eq(symtab_name(sy,chk_cd_sym(c)),"Zero")),h,chk_td_cs(td))))
          Bool.pick(QC,a3,lag(p,h,g,i,t,f,WAA{mt,o,n,e,d}),QC{[2],e,d,f})
        case 4: QC{[3,0],e,d,f}
        case 5: QC{[4],e,d,f}
        case 6:
          QC{[7,0,2,d,18,0,U32.add(d,1),14,0],b5k_list_app(String,e,["False","True"]),U32.add(d,2),f}
        case 7:
          lc1([7,1,2,d,4,0,U32.add(d,1),5,2,0,U32.add(n,13),1,n],lag(p,h,g,i,t,f,
            WE{las(64n,lbf(lbg(o),ENum{0})),U32.add(n,13),b5k_list_app(String,e,["Nil","Con"]),U32.add(d,2),True{}}))
        case 8:
          QC{[7,1,3,d,15,0,U32.add(d,1),16,0,U32.add(d,2),17,0],b5k_list_app(String,e,["LT","EQ","GT"]),U32.add(d,3),f}
        case 9:
          match o:
            case EApp{_,Con{a,Con{b,Nil{}}}}:
              +q = U32.add(n,10)
              lag(p,h,g,i,t,f,WAO{b,d,q,lag(p,h,g,i,t,f,WE{las(64n,a),q,b5k_list_app(String,e,["Tuple"]),U32.add(d,1),
                m}),m})
            case _: QC{[0],e,d,f}
        case 10: QC{[7,1,1,d,7,0],b5k_list_app(String,e,["Unit"]),U32.add(d,1),f}
        case 11: QC{[5],e,d,f}
        case 12:
          lc1([7,1,2,d,8,0,U32.add(d,1),9,1,0,U32.add(n,11)],lag(p,h,g,i,t,f,
            WE{las(64n,lbf(lbg(o),ENum{0})),U32.add(n,11),b5k_list_app(String,e,["None","Some"]),U32.add(d,2),True{}}))
        case 13:
          +w = U32.add(n,13)
          +l = lbg(o)
          lag(p,h,g,i,t,f,WAW{lbf(l,ENum{0}),d,10,11,w,lag(p,h,g,i,t,f,WE{las(64n,lb7(l,ENum{0})),w,
            b5k_list_app(String,e,["Fail","Done"]),U32.add(d,2),True{}})})
        case 14:
          +w = U32.add(n,13)
          +l = lbg(o)
          lag(p,h,g,i,t,f,WAW{lbf(l,ENum{0}),d,20,21,w,lag(p,h,g,i,t,f,WE{las(64n,lb7(l,ENum{0})),w,
            b5k_list_app(String,e,["Inl","Inr"]),U32.add(d,2),True{}})})
        case 15:
          +l = lbg(o)
          +q = U32.add(n,10)
          lag(p,h,g,i,t,f,WAO{lfy(lbf(l,ENum{0})),d,q,lag(p,h,g,i,t,f,WE{las(64n,lb7(l,ENum{0})),q,
            b5k_list_app(String,e,["Tuple"]),U32.add(d,1),m}),m})
        case 16:
          low_if(QC,m,_ => lc1([6,U32.add(n,3),0],lag(p,h,g,i,t,f,
            WE{las(64n,lbf(lbg(o),ENum{0})),U32.add(n,3),e,d,True{}})),_ => lag(p,h,g,i,t,f,WAV{7,o,n,e,d,False{}}))
        case _:
          lag(p,h,g,i,t,f,WAA{chk_maybe(U32,Maybe<&2,TypeDef>,la2(o),None{},
            s => b5k_chk_find_tdef(h,g,True{},s,"")),o,n,e,d})
    case 1n+_ WE{EEq{_,_},_,e,d,_}: QC{[5],e,d,f}
    case 1n+_ WE{EOp{20,_,_},_,e,d,_}: QC{[5],e,d,f}
    case 1n+p WE{EAnn{v,_},n,e,d,m}:
      lag(p,h,g,i,t,f,WE{v,n,e,d,m})
    case 1n++p WE{EOp{5,a,b},n,e,+d,+m}:
      +q = U32.add(n,10)
      lag(p,h,g,i,t,f,WAO{b,d,q,lag(p,h,g,i,t,f,WE{las(64n,lb6(64n,h,i,a)),q,
        b5k_list_app(String,e,["Tuple"]),U32.add(d,1),m}),m})
    case 1n+p WE{EAll{Param{0,_,_,_},_},_,e,d,_}: QC{[0],e,d,f}
    case 1n+p WE{EAll{Param{_,Some{a},_,_},b},n,e,d,m}:
      lag(p,h,g,i,t,f,WE{EOp{5,a,b},n,e,d,m})
    case 1n+p WE{+o,n,e,d,m}:
      lag(p,h,g,i,t,f,WAV{lcl(la4(h,o)),o,n,e,d,m})
def lfn(a: Bool,b: QC) -> QQ:
  QC{c,d,_,_} = b
  Bool.pick(QQ,a,QQ{False{},Nil{},Nil{}},QQ{True{},c,d})
def lga(+a: SymTab,c: List<&2,TypeDef>,+b: List<&2,Def>,f: U32Map,d: Maybe<&2,Expr>) -> QQ:
  match d:
    case None{}: QQ{True{},[0],Nil{}}
    case Some{e}:
      +g = lb6(64n,a,b,e)
      lfn(U32.is_eq(lcl(la4(a,g)),1),lag(U32.to_nat(2048),a,c,b,f,Nil{},WE{las(64n,g),0,Nil{},0,False{}}))
def lck(+f: Nat,+c: SymTab,e: Expr) -> Bool:
  match f e:
    case 0n _: False{}
    case 1n+p EOp{_,a,b}: Bool.or(lck(p,c,a),lck(p,c,b))
    case 1n+_ d: b5k_str_eq(la4(c,d),"Array")
def ld0(+g: Nat,+c: SymTab,+h: U32,+i: U32,+d: U32,+e: Expr,j: Expr) -> Expr:
  match g j:
    case 0n _: e
    case 1n+p EOp{_,+a,+b}:
      Bool.pick(Expr,Bool.or(lck(p,c,a),lck(p,c,b)),ELet{PPair{PVar{h,False{}},PVar{i,False{}}},e,
          EPair{ld0(p,c,h,i,d,EVar{h},a),ld0(p,c,h,i,d,EVar{i},b)}},e)
    case 1n+_ f: Bool.pick(Expr,b5k_str_eq(la4(c,f),"Array"),EApp{EVar{d},[EUnit{},e]},e)
def lef(k: List<&2,Def>,+a: U32,+b: SymTab,+h: U32,+i: U32,+d: U32,+e: Expr) -> List<&2,Def>:
  match k:
    case Nil{}: Nil{}
    case Con{Def{+s,+j,+ret,+c,+f,+g},t}:
      l = Bool.pick(Def,U32.is_eq(s,a),Def{s,j,ret,ld0(32n,b,h,i,d,c,las(64n,e)),f,g},Def{s,j,ret,c,f,g})
      Con{l,lef(t,a,b,h,i,d,e)}
type QR is Data:
  QR{fns_rev: List<&2,IrFn>,bank: QI}
def lgh(d: SymTab,+e: U32,a: U32,f: U32,h: U32,g: List<&2,IrFn>,i: QB) -> QR:
  QB{_,c,_,_,_,b,_,_,_,_,_,_,j} = i
  QR{Con{IrFn{e,symtab_name(d,f),h,c,False{},False{},U32.is_eq(e,a),b5k_list_rev(IrBlock,b)},g},j}
def lgp(+k: QD,n: List<&2,LawDef>,+i: U32,d: Def,w: QR) -> QR:
  QD{+f,_,_,_,_,_,_,_,_,_,l,+c,+e,_,_,_,_,_} = k
  Def{+o,+g,q,+h,_,_} = d
  QR{u,t} = w
  +v = opt_foldl2(~Param,~SymTab,~Expr,~U32,~(s => b => p => a => U32.add(a,Bool.pick(U32,lbn(s,b,p),0,1))),f,h,g,0)
  +j = lab(U32.to_nat(2048),chk_maybe(Expr,QD,Maybe.or(&2,Expr,q,lb1(n,o)),k,r => lbp(la4(f,r),k)),
    lcr(f,l,g,QB{i,v,1,0,Nil{},Nil{},False{},0,Nil{},UM0{},UM0{},False{},t},0,h),WA{h},Bool.or(U32.is_ne(i,c),e))
  +m = laa(j,False{})
  lgh(f,i,c,o,v,u,Bool.pick(QB,Bool.and(U32.is_eq(i,c),Bool.not(e)),
    lap(lad(m,ICallClosure{lm(m),1,[lm(j)]}),TRet{lm(m)}),lap(j,TRet{lm(j)})))
def lge(f: List<&2,Def>,+b: QD,+a: List<&2,LawDef>,+c: U32,e: QR) -> QR:
  match f:
    case Nil{}: e
    case Con{d,t}: lge(t,b,a,U32.add(c,1),lgp(b,a,c,d,e))
def ldx(+g: U32Map,h: List<&2,Def>) -> List<&2,Def>:
  match h:
    case Nil{}: Nil{}
    case Con{Def{+s,a,b,c,d,e},t}:
      +f = ldx(g,t)
      Bool.pick(List<&2,Def>,U32.is_ne(um_get(g,s),0),f,Con{Def{s,a,b,c,d,e},f})
def lgb(k: QR,e: List<&2,IrCtor>,g: U32,h: Bool,j: List<&2,U32>,i: List<&2,String>) -> LowerRes:
  QR{b,QI{_,_,a,c,d,_,f,_}} = k
  LowerRes{True{},"",IrProg{Con{lft(b5k_list_rev(QO,d)),Con{IrFn{1,"__b5k_io_run",2,4,True{},False{},False{},
      [IrBlock{0,[ISink{1},ICtor{2,38,Nil{}},ICallDirect{3,0,[0,2]}],TRet{3}}]},
      Con{IrFn{2,"__b5k_io_cont",2,3,True{},False{},False{},[IrBlock{0,[ICallDirect{2,0,[0,1]}],TRet{2}}]},
        b5k_list_app(IrFn,b5k_list_rev(IrFn,b),b5k_list_rev(IrFn,c))}}},
    b5k_list_app(IrCtor,b5k_list_rev(IrCtor,e),b5k_list_rev(IrCtor,a)),b5k_list_rev(U32,f),g,h,Nil{},j,i}}
def lgc(si: QQ,y: QG,z: QN,+q: SymTab,+e: U32,r: U32,
  +k: List<&2,Def>,v: List<&2,LawDef>,+w: Maybe<&2,Expr>) -> LowerRes:
  QQ{+a,t,s} = si
  QG{_,l,c,f,d,g,h,i} = y
  QN{m,j,n,o,+b,p} = z
  a0 = Maybe.default(&2,U32,symtab_lookup(q,"Array.to_list"),0)
  u = low_if(List<&2,Def>,a,_ => chk_maybe(Expr,List<&2,Def>,w,k,+x => Bool.pick(List<&2,Def>,lck(32n,q,x),
        lef(k,p,q,e,r,a0,x),k)),_ => k)
  lgb(lge(u,QD{q,c,f,d,g,h,j,n,o,lb4(q,lfz(),UM0{}),lb4(q,leg(),UM0{}),b,a,
    Maybe.default(&2,U32,symtab_lookup(q,"IO.bind"),0),Maybe.default(&2,U32,symtab_lookup(q,"IO.pure"),0),
    Maybe.default(&2,U32,symtab_lookup(q,"__b5k_str_append"),0),e,
    Maybe.default(&2,U32,symtab_lookup(q,"__arr_len"),0)},v,3,QR{Nil{},QI{m,l,Nil{},Nil{},Nil{},0,Nil{},RVEmpty{}}}),
    i,b,a,t,s)
def lf8(+j: QN,k: QG,+h: SymTab,a: U32Map,i: List<&2,TypeDef>,+c: List<&2,Def>,+f: List<&2,LawDef>) -> LowerRes:
  QN{_,_,_,_,_,b} = j
  +g = lch(c,f,b)
  le7(LowerRes,symtab_intern(h,"__b5k_tmp"),m => d => le7(LowerRes,symtab_intern(m,"__b5k_t2"),+l => e =>
      lgc(lga(l,i,c,a,g),k,j,l,d,e,c,f,g)))
def lf7(+e: QG,d: List<&2,TypeDef>,+c: List<&2,Def>,f: List<&2,LawDef>) -> LowerRes:
  QG{+b,_,a,_,_,_,_,_} = e
  lf8(lfc(b,c,QN{3,UM0{},UM0{},UM0{},3,0}),e,b,a,d,c,f)
def lf5(i: ParseRes,+b: List<&2,TypeDef>,+c: List<&2,Def>,g: List<&2,LawDef>) -> LowerRes:
  ParseRes{_,_,Book{_,f,_,+e}} = i
  h = b5k_list_app(Def,ldx(opt_foldl0(~Def,~U32Map,~(d => a => um_set(a,chk_def_sym(d),1)),c,UM0{}),f),c)
  lf7(ldc(lb4(e,leg(),UM0{}),b,lep(lf0(),QG{e,0,UM0{},UM0{},UM0{},UM0{},UM0{},Nil{}})),b,h,g)
def ld1(b: Nat,e: Expr,a: List<&2,Param>) -> List<&2,Param>:
  match b e:
    case 0n _: b5k_list_rev(Param,a)
    case 1n+p EAll{d,c}: ld1(p,c,Con{d,a})
    case _ _: b5k_list_rev(Param,a)
def ld3(a: List<&2,LawDef>,+b: U32) -> List<&2,Param>:
  match a:
    case Nil{}: Nil{}
    case Con{LawDef{s,c,ret},t}:
      Bool.pick(List<&2,Param>,U32.is_eq(s,b),b5k_list_app(Param,c,ld1(32n,ret,Nil{})),ld3(t,b))
def lcn(+a: SymTab,c: List<&2,Param>,+b: U32Map) -> U32Map:
  match c:
    case Nil{}: b
    case Con{Param{s,Some{d},_,_},t}:
      lcn(a,t,Bool.pick(U32Map,lc5(a,d),um_set(b,s,1),b))
    case Con{_,t}: lcn(a,t,b)
def lbs(+e: Nat,+c: SymTab,+d: U32Map,i: Expr) -> Bool:
  match e i:
    case 0n _: False{}
    case 1n+p EAnn{v,_}: lbs(p,c,d,v)
    case 1n++p EOp{5,a,b}: Bool.or(lbs(p,c,d,a),lbs(p,c,d,b))
    case 1n+_ EApp{f,Con{g,Nil{}}}:
      Bool.and(b5k_str_eq(la4(c,f),"Array"),chk_maybe(U32,Bool,la2(g),False{},h => U32.is_ne(um_get(d,h),0)))
    case _ _: False{}
def lbz(+a: SymTab,+b: U32Map,c: List<&2,Param>) -> Bool:
  match c:
    case Nil{}: False{}
    case Con{Param{_,Some{d},_,_},t}:
      Bool.or(lbs(16n,a,b,d),lbz(a,b,t))
    case Con{_,t}: lbz(a,b,t)
type Q9 is Data:
  WT{e: Expr}
  WAK{es: List<&2,Expr>}
  WV{ps: List<&2,Pat>}
  WAZ{cs: List<&2,Case>}
  WZ{ss: List<&2,Stmt>}
def lah(+l: Nat,+e: SymTab,+g: U32Map,+d: Bool,w: Q9) -> Bool:
  match l w:
    case 0n _: False{}
    case 1n+_ WAK{Nil{}}: False{}
    case 1n++p WAK{Con{h,t}}:
      Bool.or(lah(p,e,g,d,WT{h}),lah(p,e,g,d,WAK{t}))
    case 1n+_ WV{Nil{}}: False{}
    case 1n++p WV{Con{PCtr{s,q},t}}:
      +k = symtab_name(e,s)
      Bool.or(Bool.and(d,Bool.or(b5k_str_eq(k,"ALeaf"),b5k_str_eq(k,"ANode"))),
        Bool.or(lah(p,e,g,d,WV{q}),lah(p,e,g,d,WV{t})))
    case 1n+p WV{Con{PPair{a,b},t}}: lah(p,e,g,d,WV{Con{a,Con{b,t}}})
    case 1n+p WV{Con{_,t}}: lah(p,e,g,d,WV{t})
    case 1n+_ WAZ{Nil{}}: False{}
    case 1n++p WAZ{Con{Case{q,b},t}}:
      Bool.or(lah(p,e,g,d,WV{q}),Bool.or(lah(p,e,g,d,WT{b}),lah(p,e,g,d,WAZ{t})))
    case 1n+_ WZ{Nil{}}: False{}
    case 1n++p WZ{Con{StBind{m,v},t}}:
      Bool.or(lah(p,e,g,d,WV{[m]}),Bool.or(lah(p,e,g,d,WT{v}),lah(p,e,g,d,WZ{t})))
    case 1n++p WZ{Con{StLet{m,v},t}}:
      Bool.or(lah(p,e,g,d,WV{[m]}),Bool.or(lah(p,e,g,d,WT{v}),lah(p,e,g,d,WZ{t})))
    case 1n++p WZ{Con{StExpr{v},t}}:
      Bool.or(lah(p,e,g,d,WT{v}),lah(p,e,g,d,WZ{t}))
    case 1n++p WZ{Con{StRet{v},t}}:
      Bool.or(lah(p,e,g,d,WT{v}),lah(p,e,g,d,WZ{t}))
    case 1n+p WT{EApp{EVar{s},Con{+u,n}}}:
      +k = symtab_name(e,s)
      i = Bool.and(String.starts_with(k,"Array."),
        Bool.not(Bool.or(b5k_str_eq(k,"Array.fork"),b5k_str_eq(k,"Array.join"))))
      r = Bool.and(i,chk_maybe(U32,Bool,la2(u),False{},h => U32.is_ne(um_get(g,h),0)))
      Bool.or(r,lah(p,e,g,d,WAK{Con{u,n}}))
    case 1n++p WT{EMat{o,x}}:
      Bool.or(lah(p,e,g,d,WAK{o}),lah(p,e,g,d,WAZ{x}))
    case 1n++p WT{ELet{m,v,b}}:
      Bool.or(lah(p,e,g,d,WV{[m]}),Bool.or(lah(p,e,g,d,WT{v}),lah(p,e,g,d,WT{b})))
    case 1n+p WT{EIf{c,t,f}}: lah(p,e,g,d,WAK{[c,t,f]})
    case 1n+p WT{ELam{_,b}}: lah(p,e,g,d,WT{b})
    case 1n+p WT{EDo{y}}: lah(p,e,g,d,WZ{y})
    case 1n+p WT{j}: lah(p,e,g,d,WAK{ldd(j)})
def lcq(+a: SymTab,+b: List<&2,LawDef>,h: List<&2,Def>) -> Bool:
  match h:
    case Nil{}: False{}
    case Con{Def{e,f,_,d,_,_},t}:
      +g = b5k_list_app(Param,f,ld3(b,e))
      +c = lcn(a,g,UM0{})
      Bool.or(lah(U32.to_nat(256),a,c,lbz(a,c,g),WT{d}),lcq(a,b,t))
def b5k_lower_with_pre(f: Book,a: String) -> LowerRes:
  Book{+e,+b,+c,+d} = f
  low_if(LowerRes,lcq(d,c,b),_ => LowerRes{False{},"Error: an open Array element type",
      IrProg{Nil{},Nil{},Nil{},0,False{},Nil{},Nil{},Nil{}}},_ => lf5(b5k_parse(a,d),e,b,c))
def b5k_lower(a: Book) -> LowerRes: b5k_lower_with_pre(a,b5k_prelude_src())
type QE is Data:
  QE{id: U32,name: String,deps: List<&2,U32>,src: String}
type QK is Data:
  QK{cnt: U32,vec: RaVec<Maybe<&2,QE>>,ents: List<&2,QE>}
type QU is Data:
  QU{line: String,rest: String}
type QF is Data:
  QF{wl: List<&2,U32>,vis: U32Map}
type QP is Data:
  QP{s: String,id: U32,cur_nm: String,cur_rev: String,acc: List<&2,QE>}
type QH is Data:
  QH{s: String,id: U32,nm: String,deps: List<&2,U32>,has: Bool,cur_rev: String,cnt: U32,vec: RaVec<Maybe<&2,QE>>}
def lfk(a: Bool,e: QE) -> String:
  QE{_,c,_,b} = e;Bool.pick(String,a,b,c)
def lgd(e: QE) -> List<&2,U32>:
  QE{_,_,a,_} = e;a
def lgl(e: QE,m: RaVec<List<&2,StrEnt>>) -> RaVec<List<&2,StrEnt>>:
  QE{a,b,_,_} = e;strmap_set(m,b,U32.add(a,1))
def lcj(-R: Type,a: QU,k: String -> String -> R) -> R:
  QU{l,r} = a;k(l,r)
def lgm(-R: Type,a: QF,k: List<&2,U32> -> U32Map -> R) -> R:
  QF{w,v} = a;k(w,v)
def lgk(-R: Type,a: QK,k: U32 -> RaVec<Maybe<&2,QE>> -> List<&2,QE> -> R) -> R:
  QK{c,v,e} = a;k(c,v,e)
def pre_srev_app(s: String,a: String) -> String:
  match s:
    case SNil{}: a
    case SCon{c,t}: pre_srev_app(t,SCon{c,a})
def lbx(+d: U32,+b: Bool,s: String,+a: String) -> QU:
  match s:
    case SNil{}: QU{String.reverse(a),SNil{}}
    case SCon{Chr{+c},+t}:
      low_if(QU,U32.is_eq(c,d),_ => QU{String.reverse(Bool.pick(String,b,SCon{Chr{c},a},a)),t},
        _ => lbx(d,b,t,SCon{Chr{c},a}))
def ldp(s: String,a: String) -> String:
  match s:
    case SNil{}: String.reverse(a)
    case SCon{Chr{40},_}: String.reverse(a)
    case SCon{Chr{32},_}: String.reverse(a)
    case SCon{Chr{10},_}: String.reverse(a)
    case SCon{c,t}: ldp(t,SCon{c,a})
def lej(g: Nat,m: QP) -> List<&2,QE>:
  match g m:
    case 0n QP{_,f,+a,b,+d}:
      Bool.pick(List<&2,QE>,String.is_empty(a),b5k_list_rev(QE,d),
        b5k_list_rev(QE,Con{QE{f,a,Nil{},String.reverse(b)},d}))
    case _ QP{SNil{},f,+a,b,+d}:
      Bool.pick(List<&2,QE>,String.is_empty(a),b5k_list_rev(QE,d),
        b5k_list_rev(QE,Con{QE{f,a,Nil{},String.reverse(b)},d}))
    case 1n+p QP{n,+f,+a,+b,+d}:
      lcj(List<&2,QE>,lbx(10,True{},n,SNil{}),+k => h => (+c = String.starts_with(k,"def ");
        +e = Bool.and(c,Bool.not(String.is_empty(a)));
        i = Bool.pick(List<&2,QE>,e,Con{QE{f,a,Nil{},String.reverse(b)},d},d);
        l = Bool.pick(String,c,ldp(String.drop(k,4n),SNil{}),a);
        j = Bool.pick(String,c,pre_srev_app(k,SNil{}),pre_srev_app(k,b));
        lej(p,QP{h,Bool.pick(U32,e,U32.add(f,1),f),l,j,i})))
def lfj(+v: U32,+c: U32,+a: U32Map,+b: List<&2,U32>) -> QF:
  +d = Bool.and(U32.is_ne(v,0),Bool.and(U32.is_ne(U32.sub(v,1),c),U32.is_zero(um_get(a,U32.sub(v,1)))))
  QF{Bool.pick(List<&2,U32>,d,Con{U32.sub(v,1),b},b),Bool.pick(U32Map,d,um_set(a,U32.sub(v,1),1),a)}
def lcm(+a: RaVec<List<&2,StrEnt>>,+d: U32,s: String,+e: String,+f: QF) -> List<&2,U32>:
  match s f:
    case SNil{} QF{+c,b}:
      low_if(List<&2,U32>,String.is_empty(e),_ => b5k_list_rev(U32,c),
        _ => lgm(List<&2,U32>,lfj(strmap_get(a,String.reverse(e)),d,b,c),g => _ => b5k_list_rev(U32,g)))
    case SCon{Chr{+u},+t} QF{+c,+b}:
      h = Bool.or(Bool.and(U32.is_ge(u,65),U32.is_le(u,90)),Bool.and(U32.is_ge(u,97),U32.is_le(u,122)))
      i = Bool.or(Bool.and(U32.is_ge(u,48),U32.is_le(u,57)),Bool.or(U32.is_eq(u,95),U32.is_eq(u,46)))
      low_if(List<&2,U32>,Bool.or(h,i),_ => lcm(a,d,t,SCon{Chr{u},e},QF{c,b}),
        _ => low_if(List<&2,U32>,String.is_empty(e),_ => lcm(a,d,t,SNil{},QF{c,b}),
          _ => lcm(a,d,t,SNil{},lfj(strmap_get(a,String.reverse(e)),d,b,c))))
def les(+a: RaVec<List<&2,StrEnt>>,h: List<&2,QE>,+b: U32,+c: RaVec<Maybe<&2,QE>>,d: List<&2,QE>) -> QK:
  match h:
    case Nil{}: QK{b,c,b5k_list_rev(QE,d)}
    case Con{QE{+g,+i,_,+e},t}:
      +f: QE = QE{g,i,lcm(a,g,e,SNil{},QF{Nil{},UM0{}}),e}
      les(a,t,U32.max(b,U32.add(g,1)),ra_vec_set(Maybe<&2,QE>,5n,g,Some{f},c),Con{f,d})
def pre_build_tab() -> QK:
  +a = lej(U32.to_nat(2048),QP{b5k_prelude_src(),0,SNil{},SNil{},Nil{}})
  b = opt_foldl0(~QE,~RaVec<List<&2,StrEnt>>,~lgl,a,RVEmpty{})
  les(b,a,0,RVEmpty{},Nil{})
def lfa(c: List<&2,U32>,a: Bool,+b: String) -> String:
  match c:
    case Nil{}: b
    case Con{d,t}:
      lfa(t,False{},pre_srev_app(b5k_u32_to_str(d),Bool.pick(String,a,b,SCon{Chr{44},b})))
def le5(d: List<&2,QE>,a: String) -> String:
  match d:
    case Nil{}: String.reverse(a)
    case Con{QE{e,f,b,c},t}:
      g = pre_srev_app(b5k_u32_to_str(e),SCon{Chr{64},a})
      h = pre_srev_app(f,SCon{Chr{124},g})
      i = lfa(b,True{},SCon{Chr{124},h})
      le5(t,pre_srev_app(c,SCon{Chr{10},i}))
def pre_serialize_tab(b: QK) -> String:
  QK{_,_,a} = b;le5(a,pre_srev_app("B5K_BASE_CACHE_V1\n",SNil{}))
def leo(s: String,+a: U32) -> U32:
  match s:
    case SNil{}: a
    case SCon{Chr{+u},t}:
      low_if(U32,Bool.and(U32.is_ge(u,48),U32.is_le(u,57)),_ => leo(t,U32.add(U32.mul(a,10),U32.sub(u,48))),_ => a)
def lcf(s: String,+b: U32,+c: Bool,+a: List<&2,U32>) -> List<&2,U32>:
  match s:
    case SNil{}: b5k_list_rev(U32,Bool.pick(List<&2,U32>,c,Con{b,a},a))
    case SCon{Chr{44},t}: lcf(t,0,False{},Bool.pick(List<&2,U32>,c,Con{b,a},a))
    case SCon{Chr{+u},+t}:
      low_if(List<&2,U32>,Bool.and(U32.is_ge(u,48),U32.is_le(u,57)),
        _ => lcf(t,U32.add(U32.mul(b,10),U32.sub(u,48)),True{},a),_ => lcf(t,b,c,a))
def lcy(e: Bool,+f: U32,g: String,b: List<&2,U32>,a: String,+c: U32,d: RaVec<Maybe<&2,QE>>) -> QK:
  match e:
    case False{}: QK{c,d,Nil{}}
    case True{}:
      QK{U32.max(c,U32.add(f,1)),ra_vec_set(Maybe<&2,QE>,5n,f,Some{QE{f,g,b,String.reverse(a)}},d),Nil{}}
def lfe(i: Nat,q: QH) -> QK:
  match i q:
    case 0n QH{_,g,h,b,c,a,d,e}: lcy(c,g,h,b,a,d,e)
    case _ QH{SNil{},g,h,b,c,a,d,e}:
      lcy(c,g,h,b,a,d,e)
    case 1n+p QH{r,+g,+h,+b,+c,+a,+d,+e}:
      lcj(QK,lbx(10,True{},r,SNil{}),+m => +f => (n = low_if(QH,String.starts_with(m,"@"),
          _ => lgk(QH,lcy(c,g,h,b,a,d,e),j => k => _ => lcj(QH,lbx(124,False{},String.drop(m,1n),SNil{}),l => s =>
            lcj(QH,lbx(124,False{},s,SNil{}),o => t => QH{f,leo(l,0),o,lcf(t,0,False{},Nil{}),True{},SNil{},j,k}))),
          _ => QH{f,g,h,b,c,pre_srev_app(m,a),d,e});
        lfe(p,n)))
def pre_deserialize_tab(b: String) -> QK:
  lcj(QK,lbx(10,True{},b,SNil{}),_ => a => lfe(U32.to_nat(2048),QH{a,0,SNil{},Nil{},False{},SNil{},0,RVEmpty{}}))
def led(j: Nat,+i: U32,+k: U32,+l: RaVec<Maybe<&2,QE>>,+g: SymTab,+a: Bool,
  +b: Bool,+c: Bool,+d: Bool,+h: Bool,q: QF) -> QF:
  match j q:
    case 0n r: r
    case 1n+p QF{+wl,+e}:
      low_if(QF,U32.is_ge(i,k),_ => QF{wl,e},_ => (n = chk_maybe(QE,QF,ra_vec_get(Maybe<&2,QE>,5n,None{},i,l),QF{wl,e},
          o => (+f = lfk(False{},o);
            s = b5k_chk_str_match(False{},["IO.bind","IO.pure","__b5k_str_append","__arr_len"],f);
            t = Bool.and(a,String.eq(f,"Array.to_list"));
            u = Bool.and(d,Bool.or(String.eq(f,"__res_bind"),String.eq(f,"__res_pure")));
            v = Bool.and(h,Bool.or(String.eq(f,"__mb_bind"),String.eq(f,"__mb_pure")));
            w = Bool.and(b,b5k_chk_str_match(False{},["String.is_lt","String.is_le","String.is_gt","String.is_ge"],f));
            x = Bool.and(c,b5k_chk_str_match(False{},["Nat.is_lt","Nat.is_le","Nat.is_gt","Nat.is_ge"],f));
            +m = Bool.or(b5k_chk_is_some(U32,symtab_lookup(g,f)),
              Bool.or(s,Bool.or(t,Bool.or(u,Bool.or(v,Bool.or(w,x))))));
            QF{Bool.pick(List<&2,U32>,m,Con{i,wl},wl),Bool.pick(U32Map,m,um_set(e,i,1),e)}));
          led(p,U32.add(i,1),k,l,g,a,b,c,d,h,n)))
def lem(c: List<&2,U32>,+wl: List<&2,U32>,+b: U32Map) -> QF:
  match c:
    case Nil{}: QF{wl,b}
    case Con{+d,t}:
      +a = U32.is_zero(um_get(b,d))
      lem(t,Bool.pick(List<&2,U32>,a,Con{d,wl},wl),Bool.pick(U32Map,a,um_set(b,d,1),b))
def lgj(c: Nat,+d: RaVec<Maybe<&2,QE>>,g: QF) -> U32Map:
  match c g:
    case 0n QF{_,a}: a
    case _ QF{Nil{},a}: a
    case 1n+p QF{Con{h,+b},+a}:
      e = chk_maybe(QE,QF,ra_vec_get(Maybe<&2,QE>,5n,None{},h,d),QF{b,a},f => lem(lgd(f),b,a))
      lgj(p,d,e)
def lct(e: Nat,+i: U32,+b: U32,+c: RaVec<Maybe<&2,QE>>,+d: U32Map,+a: String) -> String:
  match e:
    case 0n: String.reverse(a)
    case 1n++p:
      low_if(String,U32.is_ge(i,b),_ => String.reverse(a),_ => low_if(String,U32.is_zero(um_get(d,i)),
          _ => lct(p,U32.add(i,1),b,c,d,a),_ => lct(p,U32.add(i,1),b,c,d,
            chk_maybe(QE,String,ra_vec_get(Maybe<&2,QE>,5n,None{},i,c),a,f => pre_srev_app(lfk(True{},f),a)))))
def pre_select_src(i: QK,+a: SymTab) -> String:
  QK{+g,+b,_} = i
  c = b5k_chk_is_some(U32,symtab_lookup(a,"Array"))
  d = b5k_chk_is_some(U32,symtab_lookup(a,"String"))
  e = b5k_chk_is_some(U32,symtab_lookup(a,"Nat"))
  f = b5k_chk_is_some(U32,symtab_lookup(a,"Result"))
  h = b5k_chk_is_some(U32,symtab_lookup(a,"Maybe"))
  j = lgj(U32.to_nat(1024),b,led(U32.to_nat(512),0,g,b,a,c,d,e,f,h,QF{Nil{},UM0{}}))
  lct(U32.to_nat(512),0,g,b,j,SNil{})
