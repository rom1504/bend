import Base
# s5_embench_qrduino_rs: Reed-Solomon GF(256) ECC from Embench-IoT qrduino/qrencode.c
# DLEN = 64, ECLEN = 20, ROUNDS = 2500, FNV-1a U32 checksum over ECC bytes.

type GfTab is Type:
  GF{glog: Array<U32>, gexp: Array<U32>}

type GenSt is Type:
  GS{glog: Array<U32>, gexp: Array<U32>, gp: Array<U32>}

type RsSt is Type:
  RS{glog: Array<U32>, gexp: Array<U32>, gp: Array<U32>, data: Array<U32>, ecbuf: Array<U32>, +acc: U32}

type EcSt is Type:
  ES{glog: Array<U32>, gexp: Array<U32>, gp: Array<U32>, ecbuf: Array<U32>}

type ChkSt is Type:
  CK{ecbuf: Array<U32>, +acc: U32}

def modnn_step(+x: U32) -> U32:
  +x1 = U32.sub(x, 255)
  U32.add(U32.shrn(x1, 8n), U32.and(x1, 255))

def modnn_go(ge: Bool, +x: U32) -> U32:
  match ge:
    case True{}:
      modnn_step(x)
    case False{}:
      x

def modnn(+x: U32) -> U32:
  +x1 = modnn_go(U32.is_ge(x, 255), x)
  modnn_go(U32.is_ge(x1, 255), x1)

def gen_tables(+rem: Nat, +i: U32, +j: U32, gf: GfTab) -> GfTab:
  match rem:
    case 0n:
      gf
    case 1n+p:
      GF{glog, gexp} = gf
      glog1 = Array.set(U32, glog, j, i)
      gexp1 = Array.set(U32, gexp, i, j)
      +j1 = U32.shln(j, 1n)
      +j2 = Bool.pick(U32, U32.is_ne(U32.and(j1, 256), 0), U32.xor(j1, 285), j1)
      gen_tables(p, U32.inc(i), U32.and(j2, 255), GF{glog1, gexp1})

def poly_j_s4(+j: U32, +gjm1: U32, glog: Array<U32>, r: Array<U32> & U32, gp: Array<U32>) -> GenSt:
  (gexp, +ev) = r
  GS{glog, gexp, Array.set(U32, gp, j, U32.xor(gjm1, ev))}

def poly_j_s3(+j: U32, +i: U32, +gjm1: U32, r: Array<U32> & U32, gexp: Array<U32>, gp: Array<U32>) -> GenSt:
  (glog, +lv) = r
  poly_j_s4(j, gjm1, glog, Array.get(U32, gexp, modnn(U32.add(lv, i))), gp)

def poly_j_nz(nz: Bool, +j: U32, +i: U32, +gj: U32, +gjm1: U32, glog: Array<U32>, gexp: Array<U32>, gp: Array<U32>) -> GenSt:
  match nz:
    case True{}:
      poly_j_s3(j, i, gjm1, Array.get(U32, glog, gj), gexp, gp)
    case False{}:
      GS{glog, gexp, Array.set(U32, gp, j, gjm1)}

def poly_j_s2(+j: U32, +i: U32, +gj: U32, glog: Array<U32>, gexp: Array<U32>, r: Array<U32> & U32) -> GenSt:
  (gp, +gjm1) = r
  poly_j_nz(U32.is_ne(gj, 0), j, i, gj, gjm1, glog, gexp, gp)

def poly_j_s1(+j: U32, +i: U32, glog: Array<U32>, gexp: Array<U32>, r: Array<U32> & U32) -> GenSt:
  (gp, +gj) = r
  poly_j_s2(j, i, gj, glog, gexp, Array.get(U32, gp, U32.sub(j, 1)))

def poly_j(+rem: Nat, +j: U32, +i: U32, gs: GenSt) -> GenSt:
  match rem:
    case 0n:
      gs
    case 1n+p:
      GS{glog, gexp, gp} = gs
      poly_j(p, U32.sub(j, 1), i, poly_j_s1(j, i, glog, gexp, Array.get(U32, gp, j)))

def poly_i0_s3(glog: Array<U32>, r: Array<U32> & U32, gp: Array<U32>) -> GenSt:
  (gexp, +ev) = r
  GS{glog, gexp, Array.set(U32, gp, 0, ev)}

def poly_i0_s2(+i: U32, r: Array<U32> & U32, gexp: Array<U32>, gp: Array<U32>) -> GenSt:
  (glog, +lv) = r
  poly_i0_s3(glog, Array.get(U32, gexp, modnn(U32.add(lv, i))), gp)

def poly_i0_s1(+i: U32, glog: Array<U32>, gexp: Array<U32>, r: Array<U32> & U32) -> GenSt:
  (gp, +g0) = r
  poly_i0_s2(i, Array.get(U32, glog, g0), gexp, gp)

def poly_i_fin(+i: U32, gs: GenSt) -> GenSt:
  GS{glog, gexp, gp} = gs
  poly_i0_s1(i, glog, gexp, Array.get(U32, gp, 0))

def poly_i(+rem: Nat, +i: U32, gs: GenSt) -> GenSt:
  match rem:
    case 0n:
      gs
    case 1n+p:
      GS{glog, gexp, gp} = gs
      gp1 = Array.set(U32, gp, U32.inc(i), 1)
      poly_i(p, U32.inc(i), poly_i_fin(i, poly_j(U32.to_nat(i), i, i, GS{glog, gexp, gp1})))

def poly_log_s2(+i: U32, r: Array<U32> & U32, gexp: Array<U32>, gp: Array<U32>) -> GenSt:
  (glog, +lv) = r
  GS{glog, gexp, Array.set(U32, gp, i, lv)}

def poly_log_s1(+i: U32, glog: Array<U32>, gexp: Array<U32>, r: Array<U32> & U32) -> GenSt:
  (gp, +v) = r
  poly_log_s2(i, Array.get(U32, glog, v), gexp, gp)

def poly_to_log(+rem: Nat, +i: U32, gs: GenSt) -> GenSt:
  match rem:
    case 0n:
      gs
    case 1n+p:
      GS{glog, gexp, gp} = gs
      poly_to_log(p, U32.inc(i), poly_log_s1(i, glog, gexp, Array.get(U32, gp, i)))

def fill_data(+rem: Nat, +i: U32, +r: U32, data: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      data
    case 1n+p:
      +v = U32.and(U32.add(U32.add(U32.mul(i, 37), U32.mul(r, 13)), 5), 255)
      fill_data(p, U32.inc(i), r, Array.set(U32, data, i, v))

def zero_ec(+rem: Nat, +i: U32, ecbuf: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      ecbuf
    case 1n+p:
      zero_ec(p, U32.inc(i), Array.set(U32, ecbuf, i, 0))

def rs_nz_s3(+j: U32, +ej: U32, glog: Array<U32>, r: Array<U32> & U32, gp: Array<U32>, ecbuf: Array<U32>) -> EcSt:
  (gexp, +ev) = r
  ES{glog, gexp, gp, Array.set(U32, ecbuf, U32.sub(j, 1), U32.xor(ej, ev))}

def rs_nz_s2(+j: U32, +fb: U32, +ej: U32, glog: Array<U32>, gexp: Array<U32>, r: Array<U32> & U32, ecbuf: Array<U32>) -> EcSt:
  (gp, +gpv) = r
  rs_nz_s3(j, ej, glog, Array.get(U32, gexp, modnn(U32.add(fb, gpv))), gp, ecbuf)

def rs_nz_s1(+j: U32, +fb: U32, glog: Array<U32>, gexp: Array<U32>, gp: Array<U32>, r: Array<U32> & U32) -> EcSt:
  (ecbuf, +ej) = r
  rs_nz_s2(j, fb, ej, glog, gexp, Array.get(U32, gp, U32.sub(20, j)), ecbuf)

def rs_nz_j(+rem: Nat, +j: U32, +fb: U32, es: EcSt) -> EcSt:
  match rem:
    case 0n:
      es
    case 1n+p:
      ES{glog, gexp, gp, ecbuf} = es
      rs_nz_j(p, U32.inc(j), fb, rs_nz_s1(j, fb, glog, gexp, gp, Array.get(U32, ecbuf, j)))

def rs_shift_s1(+j: U32, r: Array<U32> & U32) -> Array<U32>:
  (ecbuf, +ej) = r
  Array.set(U32, ecbuf, U32.sub(j, 1), ej)

def rs_shift_j(+rem: Nat, +j: U32, ecbuf: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      ecbuf
    case 1n+p:
      rs_shift_j(p, U32.inc(j), rs_shift_s1(j, Array.get(U32, ecbuf, j)))

def rs_last_s2(glog: Array<U32>, r: Array<U32> & U32, gp: Array<U32>, ecbuf: Array<U32>) -> EcSt:
  (gexp, +ev) = r
  ES{glog, gexp, gp, Array.set(U32, ecbuf, 19, ev)}

def rs_last_s1(+fb: U32, glog: Array<U32>, gexp: Array<U32>, r: Array<U32> & U32, ecbuf: Array<U32>) -> EcSt:
  (gp, +g0) = r
  rs_last_s2(glog, Array.get(U32, gexp, modnn(U32.add(fb, g0))), gp, ecbuf)

def rs_after_nz(+fb: U32, es: EcSt) -> EcSt:
  ES{glog, gexp, gp, ecbuf} = es
  rs_last_s1(fb, glog, gexp, Array.get(U32, gp, 0), ecbuf)

def rs_branch(is_nz: Bool, +fb: U32, glog: Array<U32>, gexp: Array<U32>, gp: Array<U32>, ecbuf: Array<U32>) -> EcSt:
  match is_nz:
    case True{}:
      rs_after_nz(fb, rs_nz_j(19n, 1, fb, ES{glog, gexp, gp, ecbuf}))
    case False{}:
      ec1 = rs_shift_j(19n, 1, ecbuf)
      ES{glog, gexp, gp, Array.set(U32, ec1, 19, 0)}

def rs_i_s3(r: Array<U32> & U32, gexp: Array<U32>, gp: Array<U32>, ecbuf: Array<U32>) -> EcSt:
  (glog, +fb) = r
  rs_branch(U32.is_ne(fb, 255), fb, glog, gexp, gp, ecbuf)

def rs_i_s2(+di: U32, glog: Array<U32>, gexp: Array<U32>, gp: Array<U32>, r: Array<U32> & U32) -> EcSt:
  (ecbuf, +e0) = r
  rs_i_s3(Array.get(U32, glog, U32.xor(di, e0)), gexp, gp, ecbuf)

def rs_i_pack(data: Array<U32>, +acc: U32, es: EcSt) -> RsSt:
  ES{glog, gexp, gp, ecbuf} = es
  RS{glog, gexp, gp, data, ecbuf, acc}

def rs_i_s1(glog: Array<U32>, gexp: Array<U32>, gp: Array<U32>, r: Array<U32> & U32, ecbuf: Array<U32>, +acc: U32) -> RsSt:
  (data, +di) = r
  rs_i_pack(data, acc, rs_i_s2(di, glog, gexp, gp, Array.get(U32, ecbuf, 0)))

def appendrs_loop(+rem: Nat, +i: U32, st: RsSt) -> RsSt:
  match rem:
    case 0n:
      st
    case 1n+p:
      RS{glog, gexp, gp, data, ecbuf, +acc} = st
      appendrs_loop(p, U32.inc(i), rs_i_s1(glog, gexp, gp, Array.get(U32, data, i), ecbuf, acc))

def chk_step(+acc: U32, r: Array<U32> & U32) -> ChkSt:
  (ecbuf, +v) = r
  CK{ecbuf, U32.xor(U32.mul(acc, 16777619), v)}

def chk_loop(+rem: Nat, +j: U32, ck: ChkSt) -> ChkSt:
  match rem:
    case 0n:
      ck
    case 1n+p:
      CK{ecbuf, +acc} = ck
      chk_loop(p, U32.inc(j), chk_step(acc, Array.get(U32, ecbuf, j)))

def rr_fin(glog: Array<U32>, gexp: Array<U32>, gp: Array<U32>, data: Array<U32>, ck: ChkSt) -> RsSt:
  CK{ecbuf, +acc1} = ck
  RS{glog, gexp, gp, data, ecbuf, acc1}

def rr_after_rs(st: RsSt) -> RsSt:
  RS{glog, gexp, gp, data, ecbuf, +acc} = st
  rr_fin(glog, gexp, gp, data, chk_loop(20n, 0, CK{ecbuf, acc}))

def run_rounds(+rem: Nat, +r: U32, st: RsSt) -> U32:
  match rem:
    case 0n:
      RS{glog, gexp, gp, data, ecbuf, +acc} = st
      acc
    case 1n+p:
      RS{glog, gexp, gp, data, ecbuf, +acc} = st
      data1 = fill_data(64n, 0, r, data)
      ec0 = zero_ec(20n, 0, ecbuf)
      run_rounds(p, U32.inc(r), rr_after_rs(appendrs_loop(64n, 0, RS{glog, gexp, gp, data1, ec0, acc})))

def start_rs(gs: GenSt) -> U32:
  GS{glog, gexp, gp} = gs
  data = Array.new(U32, 6n, 0)
  ecbuf = Array.new(U32, 5n, 0)
  run_rounds(2500n, 0, RS{glog, gexp, gp, data, ecbuf, 2166136261})

def start_poly(gf: GfTab) -> U32:
  GF{glog, gexp} = gf
  gp0 = Array.set(U32, Array.new(U32, 5n, 0), 0, 1)
  start_rs(poly_to_log(21n, 0, poly_i(20n, 0, GS{glog, gexp, gp0})))

def main() -> U32:
  glog0 = Array.set(U32, Array.new(U32, 8n, 0), 0, 255)
  gexp0 = Array.set(U32, Array.new(U32, 8n, 0), 255, 0)
  start_poly(gen_tables(255n, 0, 1, GF{glog0, gexp0}))
