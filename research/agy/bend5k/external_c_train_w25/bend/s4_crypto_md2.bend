import Base
# s4_crypto_md2: MD2 (RFC 1319) S-box state machine hash from B-Con/crypto-algorithms/md2.c
# BUF_LEN = 256, ROUNDS = 800, FNV-1a U32 checksum over 16-byte digests.

type Md2St is Type:
  M2{sbox: Array<U32>, buf: Array<U32>, state: Array<U32>, chk: Array<U32>, +acc: U32}

type TrSt is Type:
  TS{sbox: Array<U32>, state: Array<U32>, +t: U32}

type ChkUpd is Type:
  CU{sbox: Array<U32>, buf: Array<U32>, chk: Array<U32>, +t: U32}

type LoadSt is Type:
  LS{buf: Array<U32>, state: Array<U32>}

type FoldSt is Type:
  FS{state: Array<U32>, +acc: U32}

def init_s_0(s: Array<U32>) -> Array<U32>:
  s1 = Array.set(U32, s, 0, 41)
  s2 = Array.set(U32, s1, 1, 46)
  s3 = Array.set(U32, s2, 2, 67)
  s4 = Array.set(U32, s3, 3, 201)
  s5 = Array.set(U32, s4, 4, 162)
  s6 = Array.set(U32, s5, 5, 216)
  s7 = Array.set(U32, s6, 6, 124)
  s8 = Array.set(U32, s7, 7, 1)
  s9 = Array.set(U32, s8, 8, 61)
  s10 = Array.set(U32, s9, 9, 54)
  s11 = Array.set(U32, s10, 10, 84)
  s12 = Array.set(U32, s11, 11, 161)
  s13 = Array.set(U32, s12, 12, 236)
  s14 = Array.set(U32, s13, 13, 240)
  s15 = Array.set(U32, s14, 14, 6)
  s16 = Array.set(U32, s15, 15, 19)
  s17 = Array.set(U32, s16, 16, 98)
  s18 = Array.set(U32, s17, 17, 167)
  s19 = Array.set(U32, s18, 18, 5)
  s20 = Array.set(U32, s19, 19, 243)
  s21 = Array.set(U32, s20, 20, 192)
  s22 = Array.set(U32, s21, 21, 199)
  s23 = Array.set(U32, s22, 22, 115)
  s24 = Array.set(U32, s23, 23, 140)
  s25 = Array.set(U32, s24, 24, 152)
  s26 = Array.set(U32, s25, 25, 147)
  s27 = Array.set(U32, s26, 26, 43)
  s28 = Array.set(U32, s27, 27, 217)
  s29 = Array.set(U32, s28, 28, 188)
  s30 = Array.set(U32, s29, 29, 76)
  s31 = Array.set(U32, s30, 30, 130)
  s32 = Array.set(U32, s31, 31, 202)
  s33 = Array.set(U32, s32, 32, 30)
  s34 = Array.set(U32, s33, 33, 155)
  s35 = Array.set(U32, s34, 34, 87)
  s36 = Array.set(U32, s35, 35, 60)
  s37 = Array.set(U32, s36, 36, 253)
  s38 = Array.set(U32, s37, 37, 212)
  s39 = Array.set(U32, s38, 38, 224)
  s40 = Array.set(U32, s39, 39, 22)
  s41 = Array.set(U32, s40, 40, 103)
  s42 = Array.set(U32, s41, 41, 66)
  s43 = Array.set(U32, s42, 42, 111)
  s44 = Array.set(U32, s43, 43, 24)
  s45 = Array.set(U32, s44, 44, 138)
  s46 = Array.set(U32, s45, 45, 23)
  s47 = Array.set(U32, s46, 46, 229)
  s48 = Array.set(U32, s47, 47, 18)
  s49 = Array.set(U32, s48, 48, 190)
  s50 = Array.set(U32, s49, 49, 78)
  s51 = Array.set(U32, s50, 50, 196)
  s52 = Array.set(U32, s51, 51, 214)
  s53 = Array.set(U32, s52, 52, 218)
  s54 = Array.set(U32, s53, 53, 158)
  s55 = Array.set(U32, s54, 54, 222)
  s56 = Array.set(U32, s55, 55, 73)
  s57 = Array.set(U32, s56, 56, 160)
  s58 = Array.set(U32, s57, 57, 251)
  s59 = Array.set(U32, s58, 58, 245)
  s60 = Array.set(U32, s59, 59, 142)
  s61 = Array.set(U32, s60, 60, 187)
  s62 = Array.set(U32, s61, 61, 47)
  s63 = Array.set(U32, s62, 62, 238)
  s64 = Array.set(U32, s63, 63, 122)
  s64

def init_s_1(s: Array<U32>) -> Array<U32>:
  s1 = Array.set(U32, s, 64, 169)
  s2 = Array.set(U32, s1, 65, 104)
  s3 = Array.set(U32, s2, 66, 121)
  s4 = Array.set(U32, s3, 67, 145)
  s5 = Array.set(U32, s4, 68, 21)
  s6 = Array.set(U32, s5, 69, 178)
  s7 = Array.set(U32, s6, 70, 7)
  s8 = Array.set(U32, s7, 71, 63)
  s9 = Array.set(U32, s8, 72, 148)
  s10 = Array.set(U32, s9, 73, 194)
  s11 = Array.set(U32, s10, 74, 16)
  s12 = Array.set(U32, s11, 75, 137)
  s13 = Array.set(U32, s12, 76, 11)
  s14 = Array.set(U32, s13, 77, 34)
  s15 = Array.set(U32, s14, 78, 95)
  s16 = Array.set(U32, s15, 79, 33)
  s17 = Array.set(U32, s16, 80, 128)
  s18 = Array.set(U32, s17, 81, 127)
  s19 = Array.set(U32, s18, 82, 93)
  s20 = Array.set(U32, s19, 83, 154)
  s21 = Array.set(U32, s20, 84, 90)
  s22 = Array.set(U32, s21, 85, 144)
  s23 = Array.set(U32, s22, 86, 50)
  s24 = Array.set(U32, s23, 87, 39)
  s25 = Array.set(U32, s24, 88, 53)
  s26 = Array.set(U32, s25, 89, 62)
  s27 = Array.set(U32, s26, 90, 204)
  s28 = Array.set(U32, s27, 91, 231)
  s29 = Array.set(U32, s28, 92, 191)
  s30 = Array.set(U32, s29, 93, 247)
  s31 = Array.set(U32, s30, 94, 151)
  s32 = Array.set(U32, s31, 95, 3)
  s33 = Array.set(U32, s32, 96, 255)
  s34 = Array.set(U32, s33, 97, 25)
  s35 = Array.set(U32, s34, 98, 48)
  s36 = Array.set(U32, s35, 99, 179)
  s37 = Array.set(U32, s36, 100, 72)
  s38 = Array.set(U32, s37, 101, 165)
  s39 = Array.set(U32, s38, 102, 181)
  s40 = Array.set(U32, s39, 103, 209)
  s41 = Array.set(U32, s40, 104, 215)
  s42 = Array.set(U32, s41, 105, 94)
  s43 = Array.set(U32, s42, 106, 146)
  s44 = Array.set(U32, s43, 107, 42)
  s45 = Array.set(U32, s44, 108, 172)
  s46 = Array.set(U32, s45, 109, 86)
  s47 = Array.set(U32, s46, 110, 170)
  s48 = Array.set(U32, s47, 111, 198)
  s49 = Array.set(U32, s48, 112, 79)
  s50 = Array.set(U32, s49, 113, 184)
  s51 = Array.set(U32, s50, 114, 56)
  s52 = Array.set(U32, s51, 115, 210)
  s53 = Array.set(U32, s52, 116, 150)
  s54 = Array.set(U32, s53, 117, 164)
  s55 = Array.set(U32, s54, 118, 125)
  s56 = Array.set(U32, s55, 119, 182)
  s57 = Array.set(U32, s56, 120, 118)
  s58 = Array.set(U32, s57, 121, 252)
  s59 = Array.set(U32, s58, 122, 107)
  s60 = Array.set(U32, s59, 123, 226)
  s61 = Array.set(U32, s60, 124, 156)
  s62 = Array.set(U32, s61, 125, 116)
  s63 = Array.set(U32, s62, 126, 4)
  s64 = Array.set(U32, s63, 127, 241)
  s64

def init_s_2(s: Array<U32>) -> Array<U32>:
  s1 = Array.set(U32, s, 128, 69)
  s2 = Array.set(U32, s1, 129, 157)
  s3 = Array.set(U32, s2, 130, 112)
  s4 = Array.set(U32, s3, 131, 89)
  s5 = Array.set(U32, s4, 132, 100)
  s6 = Array.set(U32, s5, 133, 113)
  s7 = Array.set(U32, s6, 134, 135)
  s8 = Array.set(U32, s7, 135, 32)
  s9 = Array.set(U32, s8, 136, 134)
  s10 = Array.set(U32, s9, 137, 91)
  s11 = Array.set(U32, s10, 138, 207)
  s12 = Array.set(U32, s11, 139, 101)
  s13 = Array.set(U32, s12, 140, 230)
  s14 = Array.set(U32, s13, 141, 45)
  s15 = Array.set(U32, s14, 142, 168)
  s16 = Array.set(U32, s15, 143, 2)
  s17 = Array.set(U32, s16, 144, 27)
  s18 = Array.set(U32, s17, 145, 96)
  s19 = Array.set(U32, s18, 146, 37)
  s20 = Array.set(U32, s19, 147, 173)
  s21 = Array.set(U32, s20, 148, 174)
  s22 = Array.set(U32, s21, 149, 176)
  s23 = Array.set(U32, s22, 150, 185)
  s24 = Array.set(U32, s23, 151, 246)
  s25 = Array.set(U32, s24, 152, 28)
  s26 = Array.set(U32, s25, 153, 70)
  s27 = Array.set(U32, s26, 154, 97)
  s28 = Array.set(U32, s27, 155, 105)
  s29 = Array.set(U32, s28, 156, 52)
  s30 = Array.set(U32, s29, 157, 64)
  s31 = Array.set(U32, s30, 158, 126)
  s32 = Array.set(U32, s31, 159, 15)
  s33 = Array.set(U32, s32, 160, 85)
  s34 = Array.set(U32, s33, 161, 71)
  s35 = Array.set(U32, s34, 162, 163)
  s36 = Array.set(U32, s35, 163, 35)
  s37 = Array.set(U32, s36, 164, 221)
  s38 = Array.set(U32, s37, 165, 81)
  s39 = Array.set(U32, s38, 166, 175)
  s40 = Array.set(U32, s39, 167, 58)
  s41 = Array.set(U32, s40, 168, 195)
  s42 = Array.set(U32, s41, 169, 92)
  s43 = Array.set(U32, s42, 170, 249)
  s44 = Array.set(U32, s43, 171, 206)
  s45 = Array.set(U32, s44, 172, 186)
  s46 = Array.set(U32, s45, 173, 197)
  s47 = Array.set(U32, s46, 174, 234)
  s48 = Array.set(U32, s47, 175, 38)
  s49 = Array.set(U32, s48, 176, 44)
  s50 = Array.set(U32, s49, 177, 83)
  s51 = Array.set(U32, s50, 178, 13)
  s52 = Array.set(U32, s51, 179, 110)
  s53 = Array.set(U32, s52, 180, 133)
  s54 = Array.set(U32, s53, 181, 40)
  s55 = Array.set(U32, s54, 182, 132)
  s56 = Array.set(U32, s55, 183, 9)
  s57 = Array.set(U32, s56, 184, 211)
  s58 = Array.set(U32, s57, 185, 223)
  s59 = Array.set(U32, s58, 186, 205)
  s60 = Array.set(U32, s59, 187, 244)
  s61 = Array.set(U32, s60, 188, 65)
  s62 = Array.set(U32, s61, 189, 129)
  s63 = Array.set(U32, s62, 190, 77)
  s64 = Array.set(U32, s63, 191, 82)
  s64

def init_s_3(s: Array<U32>) -> Array<U32>:
  s1 = Array.set(U32, s, 192, 106)
  s2 = Array.set(U32, s1, 193, 220)
  s3 = Array.set(U32, s2, 194, 55)
  s4 = Array.set(U32, s3, 195, 200)
  s5 = Array.set(U32, s4, 196, 108)
  s6 = Array.set(U32, s5, 197, 193)
  s7 = Array.set(U32, s6, 198, 171)
  s8 = Array.set(U32, s7, 199, 250)
  s9 = Array.set(U32, s8, 200, 36)
  s10 = Array.set(U32, s9, 201, 225)
  s11 = Array.set(U32, s10, 202, 123)
  s12 = Array.set(U32, s11, 203, 8)
  s13 = Array.set(U32, s12, 204, 12)
  s14 = Array.set(U32, s13, 205, 189)
  s15 = Array.set(U32, s14, 206, 177)
  s16 = Array.set(U32, s15, 207, 74)
  s17 = Array.set(U32, s16, 208, 120)
  s18 = Array.set(U32, s17, 209, 136)
  s19 = Array.set(U32, s18, 210, 149)
  s20 = Array.set(U32, s19, 211, 139)
  s21 = Array.set(U32, s20, 212, 227)
  s22 = Array.set(U32, s21, 213, 99)
  s23 = Array.set(U32, s22, 214, 232)
  s24 = Array.set(U32, s23, 215, 109)
  s25 = Array.set(U32, s24, 216, 233)
  s26 = Array.set(U32, s25, 217, 203)
  s27 = Array.set(U32, s26, 218, 213)
  s28 = Array.set(U32, s27, 219, 254)
  s29 = Array.set(U32, s28, 220, 59)
  s30 = Array.set(U32, s29, 221, 0)
  s31 = Array.set(U32, s30, 222, 29)
  s32 = Array.set(U32, s31, 223, 57)
  s33 = Array.set(U32, s32, 224, 242)
  s34 = Array.set(U32, s33, 225, 239)
  s35 = Array.set(U32, s34, 226, 183)
  s36 = Array.set(U32, s35, 227, 14)
  s37 = Array.set(U32, s36, 228, 102)
  s38 = Array.set(U32, s37, 229, 88)
  s39 = Array.set(U32, s38, 230, 208)
  s40 = Array.set(U32, s39, 231, 228)
  s41 = Array.set(U32, s40, 232, 166)
  s42 = Array.set(U32, s41, 233, 119)
  s43 = Array.set(U32, s42, 234, 114)
  s44 = Array.set(U32, s43, 235, 248)
  s45 = Array.set(U32, s44, 236, 235)
  s46 = Array.set(U32, s45, 237, 117)
  s47 = Array.set(U32, s46, 238, 75)
  s48 = Array.set(U32, s47, 239, 10)
  s49 = Array.set(U32, s48, 240, 49)
  s50 = Array.set(U32, s49, 241, 68)
  s51 = Array.set(U32, s50, 242, 80)
  s52 = Array.set(U32, s51, 243, 180)
  s53 = Array.set(U32, s52, 244, 143)
  s54 = Array.set(U32, s53, 245, 237)
  s55 = Array.set(U32, s54, 246, 31)
  s56 = Array.set(U32, s55, 247, 26)
  s57 = Array.set(U32, s56, 248, 219)
  s58 = Array.set(U32, s57, 249, 153)
  s59 = Array.set(U32, s58, 250, 141)
  s60 = Array.set(U32, s59, 251, 51)
  s61 = Array.set(U32, s60, 252, 159)
  s62 = Array.set(U32, s61, 253, 17)
  s63 = Array.set(U32, s62, 254, 131)
  s64 = Array.set(U32, s63, 255, 20)
  s64

def init_s(s: Array<U32>) -> Array<U32>:
  init_s_3(init_s_2(init_s_1(init_s_0(s))))

def init_buf(+rem: Nat, +i: U32, buf: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      buf
    case 1n+p:
      init_buf(p, U32.inc(i), Array.set(U32, buf, i, U32.and(U32.add(U32.mul(i, 53), 17), 255)))

def zero_arr(+rem: Nat, +i: U32, a: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      a
    case 1n+p:
      zero_arr(p, U32.inc(i), Array.set(U32, a, i, 0))

def load_s2(+j: U32, +dj: U32, buf: Array<U32>, r: Array<U32> & U32) -> LoadSt:
  (state, +sj) = r
  s1 = Array.set(U32, state, U32.add(j, 16), dj)
  s2 = Array.set(U32, s1, U32.add(j, 32), U32.xor(dj, sj))
  LS{buf, s2}

def load_s1(+j: U32, r: Array<U32> & U32, state: Array<U32>) -> LoadSt:
  (buf, +dj) = r
  load_s2(j, dj, buf, Array.get(U32, state, j))

def load_blk(+rem: Nat, +j: U32, +off: U32, ls: LoadSt) -> LoadSt:
  match rem:
    case 0n:
      ls
    case 1n+p:
      LS{buf, state} = ls
      load_blk(p, U32.inc(j), off, load_s1(j, Array.get(U32, buf, U32.add(off, j)), state))

def load_const_s1(+j: U32, +v: U32, r: Array<U32> & U32) -> Array<U32>:
  (state, +sj) = r
  s1 = Array.set(U32, state, U32.add(j, 16), v)
  Array.set(U32, s1, U32.add(j, 32), U32.xor(v, sj))

def load_const(+rem: Nat, +j: U32, +v: U32, state: Array<U32>) -> Array<U32>:
  match rem:
    case 0n:
      state
    case 1n+p:
      load_const(p, U32.inc(j), v, load_const_s1(j, v, Array.get(U32, state, j)))

def tr_k_s2(+k: U32, +st_v: U32, sbox: Array<U32>, r: Array<U32> & U32) -> TrSt:
  (state, +sk) = r
  +nv = U32.xor(sk, st_v)
  TS{sbox, Array.set(U32, state, k, nv), nv}

def tr_k_s1(+k: U32, r: Array<U32> & U32, state: Array<U32>) -> TrSt:
  (sbox, +st_v) = r
  tr_k_s2(k, st_v, sbox, Array.get(U32, state, k))

def tr_k(+rem: Nat, +k: U32, ts: TrSt) -> TrSt:
  match rem:
    case 0n:
      ts
    case 1n+p:
      TS{sbox, state, +t} = ts
      tr_k(p, U32.inc(k), tr_k_s1(k, Array.get(U32, sbox, t), state))

def tr_j_bump(+j: U32, ts: TrSt) -> TrSt:
  TS{sbox, state, +t} = ts
  TS{sbox, state, U32.and(U32.add(t, j), 255)}

def tr_j(+rem: Nat, +j: U32, ts: TrSt) -> TrSt:
  match rem:
    case 0n:
      ts
    case 1n+p:
      tr_j(p, U32.inc(j), tr_j_bump(j, tr_k(48n, 0, ts)))

def cu_s3(+j: U32, +sv: U32, sbox: Array<U32>, buf: Array<U32>, r: Array<U32> & U32) -> ChkUpd:
  (chk, +cj) = r
  +nv = U32.xor(cj, sv)
  CU{sbox, buf, Array.set(U32, chk, j, nv), nv}

def cu_s2(+j: U32, r: Array<U32> & U32, buf: Array<U32>, chk: Array<U32>) -> ChkUpd:
  (sbox, +sv) = r
  cu_s3(j, sv, sbox, buf, Array.get(U32, chk, j))

def cu_s1(+j: U32, +t: U32, sbox: Array<U32>, r: Array<U32> & U32, chk: Array<U32>) -> ChkUpd:
  (buf, +dj) = r
  cu_s2(j, Array.get(U32, sbox, U32.xor(dj, t)), buf, chk)

def chk_upd_loop(+rem: Nat, +j: U32, +off: U32, cu: ChkUpd) -> ChkUpd:
  match rem:
    case 0n:
      cu
    case 1n+p:
      CU{sbox, buf, chk, +t} = cu
      chk_upd_loop(p, U32.inc(j), off, cu_s1(j, t, sbox, Array.get(U32, buf, U32.add(off, j)), chk))

def chk_upd_const_s2(+j: U32, +sv: U32, sbox: Array<U32>, buf: Array<U32>, r: Array<U32> & U32) -> ChkUpd:
  (chk, +cj) = r
  +nv = U32.xor(cj, sv)
  CU{sbox, buf, Array.set(U32, chk, j, nv), nv}

def chk_upd_const_s1(+j: U32, r: Array<U32> & U32, buf: Array<U32>, chk: Array<U32>) -> ChkUpd:
  (sbox, +sv) = r
  chk_upd_const_s2(j, sv, sbox, buf, Array.get(U32, chk, j))

def chk_upd_const(+rem: Nat, +j: U32, +v: U32, cu: ChkUpd) -> ChkUpd:
  match rem:
    case 0n:
      cu
    case 1n+p:
      CU{sbox, buf, chk, +t} = cu
      chk_upd_const(p, U32.inc(j), v, chk_upd_const_s1(j, Array.get(U32, sbox, U32.xor(v, t)), buf, chk))

def blk_fin(state: Array<U32>, +acc: U32, cu: ChkUpd) -> Md2St:
  CU{sbox, buf, chk, +t} = cu
  M2{sbox, buf, state, chk, acc}

def blk_after_c15(+off: U32, +acc: U32, sbox: Array<U32>, buf: Array<U32>, state: Array<U32>, r: Array<U32> & U32) -> Md2St:
  (chk, +c15) = r
  blk_fin(state, acc, chk_upd_loop(16n, 0, off, CU{sbox, buf, chk, c15}))

def blk_after_tr(+off: U32, +acc: U32, buf: Array<U32>, chk: Array<U32>, ts: TrSt) -> Md2St:
  TS{sbox, state, +t} = ts
  blk_after_c15(off, acc, sbox, buf, state, Array.get(U32, chk, 15))

def blk_after_load(+off: U32, +acc: U32, sbox: Array<U32>, chk: Array<U32>, ls: LoadSt) -> Md2St:
  LS{buf, state} = ls
  blk_after_tr(off, acc, buf, chk, tr_j(18n, 0, TS{sbox, state, 0}))

def hash_blocks(+rem: Nat, +off: U32, st: Md2St) -> Md2St:
  match rem:
    case 0n:
      st
    case 1n+p:
      M2{sbox, buf, state, chk, +acc} = st
      hash_blocks(p, U32.add(off, 16), blk_after_load(off, acc, sbox, chk, load_blk(16n, 0, off, LS{buf, state})))

def fold_step(+acc: U32, r: Array<U32> & U32) -> FoldSt:
  (state, +v) = r
  FS{state, U32.xor(U32.mul(acc, 16777619), v)}

def fold_loop(+rem: Nat, +k: U32, fs: FoldSt) -> FoldSt:
  match rem:
    case 0n:
      fs
    case 1n+p:
      FS{state, +acc} = fs
      fold_loop(p, U32.inc(k), fold_step(acc, Array.get(U32, state, k)))

def fin_pack(sbox: Array<U32>, buf: Array<U32>, chk: Array<U32>, fs: FoldSt) -> Md2St:
  FS{state, +acc} = fs
  M2{sbox, buf, state, chk, acc}

def fin_after_chk_tr(+acc: U32, buf: Array<U32>, chk: Array<U32>, ts: TrSt) -> Md2St:
  TS{sbox, state, +t} = ts
  fin_pack(sbox, buf, chk, fold_loop(16n, 0, FS{state, acc}))

def fin_after_chk_load(+acc: U32, sbox: Array<U32>, buf: Array<U32>, ls: LoadSt) -> Md2St:
  LS{chk, state} = ls
  fin_after_chk_tr(acc, buf, chk, tr_j(18n, 0, TS{sbox, state, 0}))

def fin_after_pad_cu(+acc: U32, state: Array<U32>, cu: ChkUpd) -> Md2St:
  CU{sbox, buf, chk, +t} = cu
  fin_after_chk_load(acc, sbox, buf, load_blk(16n, 0, 0, LS{chk, state}))

def fin_after_pad_c15(+acc: U32, sbox: Array<U32>, buf: Array<U32>, state: Array<U32>, r: Array<U32> & U32) -> Md2St:
  (chk, +c15) = r
  fin_after_pad_cu(acc, state, chk_upd_const(16n, 0, 16, CU{sbox, buf, chk, c15}))

def fin_after_pad_tr(+acc: U32, buf: Array<U32>, chk: Array<U32>, ts: TrSt) -> Md2St:
  TS{sbox, state, +t} = ts
  fin_after_pad_c15(acc, sbox, buf, state, Array.get(U32, chk, 15))

def rr_finalize(st: Md2St) -> Md2St:
  M2{sbox, buf, state, chk, +acc} = st
  state1 = load_const(16n, 0, 16, state)
  fin_after_pad_tr(acc, buf, chk, tr_j(18n, 0, TS{sbox, state1, 0}))

def run_rounds(+rem: Nat, +r: U32, st: Md2St) -> U32:
  match rem:
    case 0n:
      M2{sbox, buf, state, chk, +acc} = st
      acc
    case 1n+p:
      M2{sbox, buf, state, chk, +acc} = st
      buf1 = Array.set(U32, Array.set(U32, buf, 0, U32.and(r, 255)), 1, U32.and(U32.shrn(r, 8n), 255))
      state0 = zero_arr(48n, 0, state)
      chk0 = zero_arr(16n, 0, chk)
      run_rounds(p, U32.inc(r), rr_finalize(hash_blocks(16n, 0, M2{sbox, buf1, state0, chk0, acc})))

def main() -> U32:
  sbox = init_s(Array.new(U32, 8n, 0))
  buf = init_buf(256n, 0, Array.new(U32, 8n, 0))
  state = Array.new(U32, 6n, 0)
  chk = Array.new(U32, 4n, 0)
  run_rounds(800n, 0, M2{sbox, buf, state, chk, 2166136261})
