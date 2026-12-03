;; ============================================================================
;; lex.wat — Indentation-Aware Hand-Written WAT Lexer for Bend
;; Conforms to selfhost/bend_wat/SPEC.md & mem.wat
;; ============================================================================

  ;; Scratch memory addresses (within 0x00002000..0x0000FFFF)
  (global $LEX_INDENT_STK i32 (i32.const 0x00002000)) ;; 256 i32 slots (1 KiB)
  (global $LEX_STR_BUF    i32 (i32.const 0x00002400)) ;; 16 KiB unescape buffer
  (global $LEX_ERR_BUF    i32 (i32.const 0x00006400)) ;; 256 B error buffer

  ;; Emit a 12-byte token (kind, val, line) into $TOK_BASE
  (func $tok_emit (param $kind i32) (param $val i32) (param $line i32)
    (local $idx i32)
    (local $off i32)
    (local.set $idx (global.get $tok_cnt))
    ;; Guard against overflowing 2 MiB TOK region (max 174760 tokens)
    (if (i32.ge_u (local.get $idx) (i32.const 174760))
      (then (return)))
    (local.set $off (i32.add (global.get $TOK_BASE) (i32.mul (local.get $idx) (i32.const 12))))
    (i32.store offset=0 (local.get $off) (local.get $kind))
    (i32.store offset=4 (local.get $off) (local.get $val))
    (i32.store offset=8 (local.get $off) (local.get $line))
    (global.set $tok_cnt (i32.add (local.get $idx) (i32.const 1)))
  )

  ;; Write "lex error at line N" into $LEX_ERR_BUF and call $set_err
  (func $lex_err (param $line i32)
    (local $p i32)
    (local $n i32)
    (local $d i32)
    (local $start i32)
    (local $end i32)
    (local $tmp i32)
    (local.set $p (global.get $LEX_ERR_BUF))
    ;; "lex error line "
    (i32.store8 offset=0  (local.get $p) (i32.const 108)) ;; l
    (i32.store8 offset=1  (local.get $p) (i32.const 101)) ;; e
    (i32.store8 offset=2  (local.get $p) (i32.const 120)) ;; x
    (i32.store8 offset=3  (local.get $p) (i32.const 32))  ;; ' '
    (i32.store8 offset=4  (local.get $p) (i32.const 101)) ;; e
    (i32.store8 offset=5  (local.get $p) (i32.const 114)) ;; r
    (i32.store8 offset=6  (local.get $p) (i32.const 114)) ;; r
    (i32.store8 offset=7  (local.get $p) (i32.const 111)) ;; o
    (i32.store8 offset=8  (local.get $p) (i32.const 114)) ;; r
    (i32.store8 offset=9  (local.get $p) (i32.const 32))  ;; ' '
    (i32.store8 offset=10 (local.get $p) (i32.const 108)) ;; l
    (i32.store8 offset=11 (local.get $p) (i32.const 105)) ;; i
    (i32.store8 offset=12 (local.get $p) (i32.const 110)) ;; n
    (i32.store8 offset=13 (local.get $p) (i32.const 101)) ;; e
    (i32.store8 offset=14 (local.get $p) (i32.const 32))  ;; ' '
    (local.set $n (i32.const 15))
    (local.set $start (i32.const 15))
    (if (i32.eqz (local.get $line))
      (then
        (i32.store8 (i32.add (local.get $p) (local.get $n)) (i32.const 48))
        (local.set $n (i32.add (local.get $n) (i32.const 1)))
      )
      (else
        (block $done
          (loop $lp
            (br_if $done (i32.eqz (local.get $line)))
            (local.set $d (i32.rem_u (local.get $line) (i32.const 10)))
            (local.set $line (i32.div_u (local.get $line) (i32.const 10)))
            (i32.store8 (i32.add (local.get $p) (local.get $n)) (i32.add (local.get $d) (i32.const 48)))
            (local.set $n (i32.add (local.get $n) (i32.const 1)))
            (br $lp)
          )
        )
        ;; reverse digits [start, n)
        (local.set $end (i32.sub (local.get $n) (i32.const 1)))
        (block $rdone
          (loop $rlp
            (br_if $rdone (i32.ge_u (local.get $start) (local.get $end)))
            (local.set $tmp (i32.load8_u (i32.add (local.get $p) (local.get $start))))
            (i32.store8 (i32.add (local.get $p) (local.get $start))
              (i32.load8_u (i32.add (local.get $p) (local.get $end))))
            (i32.store8 (i32.add (local.get $p) (local.get $end)) (local.get $tmp))
            (local.set $start (i32.add (local.get $start) (i32.const 1)))
            (local.set $end (i32.sub (local.get $end) (i32.const 1)))
            (br $rlp)
          )
        )
      )
    )
    (call $set_err (local.get $p) (local.get $n))
  )

  ;; Character predicates
  (func $is_digit (param $c i32) (result i32)
    (i32.le_u (i32.sub (local.get $c) (i32.const 48)) (i32.const 9))
  )

  (func $is_ident_start (param $c i32) (result i32)
    (i32.or
      (i32.or
        (i32.le_u (i32.sub (local.get $c) (i32.const 97)) (i32.const 25)) ;; a-z
        (i32.le_u (i32.sub (local.get $c) (i32.const 65)) (i32.const 25))) ;; A-Z
      (i32.eq (local.get $c) (i32.const 95))) ;; _
  )

  (func $is_ident_cont (param $c i32) (result i32)
    (i32.or (call $is_ident_start (local.get $c)) (call $is_digit (local.get $c)))
  )

  (func $hex_val (param $c i32) (result i32)
    (if (i32.le_u (i32.sub (local.get $c) (i32.const 48)) (i32.const 9))
      (then (return (i32.sub (local.get $c) (i32.const 48)))))
    (if (i32.le_u (i32.sub (local.get $c) (i32.const 97)) (i32.const 5))
      (then (return (i32.sub (local.get $c) (i32.const 87)))))
    (if (i32.le_u (i32.sub (local.get $c) (i32.const 65)) (i32.const 5))
      (then (return (i32.sub (local.get $c) (i32.const 55)))))
    (i32.const -1)
  )

  ;; Helper: compare 2..7 bytes against a literal using inline byte checks
  (func $eq2 (param $p i32) (param $a i32) (param $b i32) (result i32)
    (i32.and
      (i32.eq (i32.load8_u offset=0 (local.get $p)) (local.get $a))
      (i32.eq (i32.load8_u offset=1 (local.get $p)) (local.get $b)))
  )

  (func $eq3 (param $p i32) (param $a i32) (param $b i32) (param $c i32) (result i32)
    (i32.and (call $eq2 (local.get $p) (local.get $a) (local.get $b))
      (i32.eq (i32.load8_u offset=2 (local.get $p)) (local.get $c)))
  )

  (func $eq4 (param $p i32) (param $a i32) (param $b i32) (param $c i32) (param $d i32) (result i32)
    (i32.and (call $eq3 (local.get $p) (local.get $a) (local.get $b) (local.get $c))
      (i32.eq (i32.load8_u offset=3 (local.get $p)) (local.get $d)))
  )

  ;; Keyword lookup for SPEC.md kinds 10..39 (returns 0 if not a keyword)
  (func $kw_lookup (param $p i32) (param $len i32) (result i32)
    (if (i32.eq (local.get $len) (i32.const 2))
      (then
        (if (call $eq2 (local.get $p) (i32.const 105) (i32.const 102)) (then (return (i32.const 14)))) ;; if
        (if (call $eq2 (local.get $p) (i32.const 100) (i32.const 111)) (then (return (i32.const 16)))) ;; do
        (if (call $eq2 (local.get $p) (i32.const 97)  (i32.const 115)) (then (return (i32.const 20)))) ;; as
        (return (i32.const 0))
      )
    )
    (if (i32.eq (local.get $len) (i32.const 3))
      (then
        (if (call $eq3 (local.get $p) (i32.const 100) (i32.const 101) (i32.const 102)) (then (return (i32.const 10)))) ;; def
        (if (call $eq3 (local.get $p) (i32.const 108) (i32.const 101) (i32.const 116)) (then (return (i32.const 18)))) ;; let
        (if (call $eq3 (local.get $p) (i32.const 116) (i32.const 114) (i32.const 121)) (then (return (i32.const 24)))) ;; try
        (if (call $eq3 (local.get $p) (i32.const 97)  (i32.const 108) (i32.const 108)) (then (return (i32.const 27)))) ;; all
        (if (call $eq3 (local.get $p) (i32.const 97)  (i32.const 110) (i32.const 121)) (then (return (i32.const 28)))) ;; any
        (if (call $eq3 (local.get $p) (i32.const 83)  (i32.const 101) (i32.const 116)) (then (return (i32.const 30)))) ;; Set
        (if (call $eq3 (local.get $p) (i32.const 85)  (i32.const 51)  (i32.const 50))  (then (return (i32.const 35)))) ;; U32
        (if (call $eq3 (local.get $p) (i32.const 70)  (i32.const 51)  (i32.const 50))  (then (return (i32.const 36)))) ;; F32
        (if (call $eq3 (local.get $p) (i32.const 78)  (i32.const 97)  (i32.const 116)) (then (return (i32.const 37)))) ;; Nat
        (return (i32.const 0))
      )
    )
    (if (i32.eq (local.get $len) (i32.const 4))
      (then
        (if (call $eq4 (local.get $p) (i32.const 116) (i32.const 121) (i32.const 112) (i32.const 101)) (then (return (i32.const 11)))) ;; type
        (if (call $eq4 (local.get $p) (i32.const 99)  (i32.const 97)  (i32.const 115) (i32.const 101)) (then (return (i32.const 13)))) ;; case
        (if (call $eq4 (local.get $p) (i32.const 101) (i32.const 108) (i32.const 115) (i32.const 101)) (then (return (i32.const 15)))) ;; else
        (if (call $eq4 (local.get $p) (i32.const 119) (i32.const 105) (i32.const 116) (i32.const 104)) (then (return (i32.const 22)))) ;; with
        (if (call $eq4 (local.get $p) (i32.const 102) (i32.const 111) (i32.const 114) (i32.const 107)) (then (return (i32.const 23)))) ;; fork
        (if (call $eq4 (local.get $p) (i32.const 68)  (i32.const 97)  (i32.const 116) (i32.const 97))  (then (return (i32.const 31)))) ;; Data
        (if (call $eq4 (local.get $p) (i32.const 84)  (i32.const 121) (i32.const 112) (i32.const 101)) (then (return (i32.const 32)))) ;; Type
        (if (call $eq4 (local.get $p) (i32.const 85)  (i32.const 110) (i32.const 105) (i32.const 116)) (then (return (i32.const 34)))) ;; Unit
        (if (call $eq4 (local.get $p) (i32.const 67)  (i32.const 104) (i32.const 97)  (i32.const 114)) (then (return (i32.const 38)))) ;; Char
        (return (i32.const 0))
      )
    )
    (if (i32.eq (local.get $len) (i32.const 5))
      (then
        (if (i32.and
              (call $eq4 (local.get $p) (i32.const 109) (i32.const 97) (i32.const 116) (i32.const 99))
              (i32.eq (i32.load8_u offset=4 (local.get $p)) (i32.const 104)))
          (then (return (i32.const 12)))) ;; match
        (if (i32.and
              (call $eq4 (local.get $p) (i32.const 69) (i32.const 109) (i32.const 112) (i32.const 116))
              (i32.eq (i32.load8_u offset=4 (local.get $p)) (i32.const 121)))
          (then (return (i32.const 33)))) ;; Empty
        (if (i32.and
              (call $eq4 (local.get $p) (i32.const 65) (i32.const 114) (i32.const 114) (i32.const 97))
              (i32.eq (i32.load8_u offset=4 (local.get $p)) (i32.const 121)))
          (then (return (i32.const 39)))) ;; Array
        (return (i32.const 0))
      )
    )
    (if (i32.eq (local.get $len) (i32.const 6))
      (then
        (if (i32.and
              (call $eq4 (local.get $p) (i32.const 114) (i32.const 101) (i32.const 116) (i32.const 117))
              (call $eq2 (i32.add (local.get $p) (i32.const 4)) (i32.const 114) (i32.const 110)))
          (then (return (i32.const 17)))) ;; return
        (if (i32.and
              (call $eq4 (local.get $p) (i32.const 105) (i32.const 109) (i32.const 112) (i32.const 111))
              (call $eq2 (i32.add (local.get $p) (i32.const 4)) (i32.const 114) (i32.const 116)))
          (then (return (i32.const 19)))) ;; import
        (if (i32.and
              (call $eq4 (local.get $p) (i32.const 97) (i32.const 115) (i32.const 115) (i32.const 101))
              (call $eq2 (i32.add (local.get $p) (i32.const 4)) (i32.const 114) (i32.const 116)))
          (then (return (i32.const 25)))) ;; assert
        (if (i32.and
              (call $eq4 (local.get $p) (i32.const 108) (i32.const 97) (i32.const 109) (i32.const 98))
              (call $eq2 (i32.add (local.get $p) (i32.const 4)) (i32.const 100) (i32.const 97)))
          (then (return (i32.const 29)))) ;; lambda
        (return (i32.const 0))
      )
    )
    (if (i32.eq (local.get $len) (i32.const 7))
      (then
        (if (i32.and
              (call $eq4 (local.get $p) (i32.const 114) (i32.const 101) (i32.const 119) (i32.const 114))
              (call $eq3 (i32.add (local.get $p) (i32.const 4)) (i32.const 105) (i32.const 116) (i32.const 101)))
          (then (return (i32.const 21)))) ;; rewrite
        (if (i32.and
              (call $eq4 (local.get $p) (i32.const 102) (i32.const 105) (i32.const 110) (i32.const 97))
              (call $eq3 (i32.add (local.get $p) (i32.const 4)) (i32.const 108) (i32.const 108) (i32.const 121)))
          (then (return (i32.const 26)))) ;; finally
      )
    )
    (i32.const 0)
  )

  ;; Parse decimal float slice [ptr, end) into IEEE-754 f32 bits using f64 intermediate
  (func $lex_parse_f32 (param $ptr i32) (param $end i32) (result i32)
    (local $p i32)
    (local $c i32)
    (local $mant i64)
    (local $sig i32)
    (local $exp10 i32)
    (local $in_frac i32)
    (local $exp_neg i32)
    (local $exp_val i32)
    (local $val f64)
    (local $scale f64)
    (local $k i32)
    (local.set $p (local.get $ptr))
    ;; Scan mantissa (integer + optional .fraction)
    (block $done_m
      (loop $lm
        (br_if $done_m (i32.ge_u (local.get $p) (local.get $end)))
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.eq (local.get $c) (i32.const 95)) ;; '_'
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (br $lm)
          )
        )
        (if (i32.eq (local.get $c) (i32.const 46)) ;; '.'
          (then
            (local.set $in_frac (i32.const 1))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (br $lm)
          )
        )
        (if (i32.or (i32.eq (local.get $c) (i32.const 101)) (i32.eq (local.get $c) (i32.const 69))) ;; e/E
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (br $done_m)
          )
        )
        (if (call $is_digit (local.get $c))
          (then
            (if (i32.lt_u (local.get $sig) (i32.const 17))
              (then
                (local.set $mant
                  (i64.add
                    (i64.mul (local.get $mant) (i64.const 10))
                    (i64.extend_i32_u (i32.sub (local.get $c) (i32.const 48)))))
                (if (i32.or (i32.gt_u (local.get $sig) (i32.const 0)) (i32.ne (local.get $c) (i32.const 48)))
                  (then (local.set $sig (i32.add (local.get $sig) (i32.const 1)))))
                (if (local.get $in_frac)
                  (then (local.set $exp10 (i32.sub (local.get $exp10) (i32.const 1)))))
              )
              (else
                (if (i32.eqz (local.get $in_frac))
                  (then (local.set $exp10 (i32.add (local.get $exp10) (i32.const 1)))))
              )
            )
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (br $lm)
          )
        )
        (br $done_m)
      )
    )
    ;; Optional exponent
    (if (i32.lt_u (local.get $p) (local.get $end))
      (then
        (local.set $c (i32.load8_u (local.get $p)))
        (if (i32.eq (local.get $c) (i32.const 45)) ;; '-'
          (then
            (local.set $exp_neg (i32.const 1))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
          )
          (else
            (if (i32.eq (local.get $c) (i32.const 43)) ;; '+'
              (then (local.set $p (i32.add (local.get $p) (i32.const 1)))))
          )
        )
        (block $done_e
          (loop $le
            (br_if $done_e (i32.ge_u (local.get $p) (local.get $end)))
            (local.set $c (i32.load8_u (local.get $p)))
            (br_if $done_e (i32.eqz (call $is_digit (local.get $c))))
            (if (i32.lt_s (local.get $exp_val) (i32.const 1000))
              (then
                (local.set $exp_val
                  (i32.add (i32.mul (local.get $exp_val) (i32.const 10))
                    (i32.sub (local.get $c) (i32.const 48))))))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (br $le)
          )
        )
        (if (local.get $exp_neg)
          (then (local.set $exp10 (i32.sub (local.get $exp10) (local.get $exp_val))))
          (else (local.set $exp10 (i32.add (local.get $exp10) (local.get $exp_val)))))
      )
    )
    ;; Convert mant * 10^exp10 via f64
    (local.set $val (f64.convert_i64_u (local.get $mant)))
    (if (i32.eqz (i64.eqz (local.get $mant)))
      (then
        (if (i32.gt_s (local.get $exp10) (i32.const 45))
          (then (return (i32.const 0x7f800000)))) ;; +inf
        (if (i32.lt_s (local.get $exp10) (i32.const -55))
          (then (return (i32.const 0)))) ;; 0.0
        (local.set $k (select (local.get $exp10) (i32.sub (i32.const 0) (local.get $exp10))
          (i32.ge_s (local.get $exp10) (i32.const 0))))
        (local.set $scale (f64.const 1.0))
        (block $done_p
          (loop $lp
            (br_if $done_p (i32.le_s (local.get $k) (i32.const 0)))
            (local.set $scale (f64.mul (local.get $scale) (f64.const 10.0)))
            (local.set $k (i32.sub (local.get $k) (i32.const 1)))
            (br $lp)
          )
        )
        (if (i32.ge_s (local.get $exp10) (i32.const 0))
          (then (local.set $val (f64.mul (local.get $val) (local.get $scale))))
          (else (local.set $val (f64.div (local.get $val) (local.get $scale)))))
      )
    )
    (i32.reinterpret_f32 (f32.demote_f64 (local.get $val)))
  )

  ;; Encode unicode codepoint into UTF-8 at dst; returns bytes written (1..4)
  (func $utf8_encode (param $dst i32) (param $cp i32) (result i32)
    (if (i32.lt_u (local.get $cp) (i32.const 0x80))
      (then
        (i32.store8 (local.get $dst) (local.get $cp))
        (return (i32.const 1))
      )
    )
    (if (i32.lt_u (local.get $cp) (i32.const 0x800))
      (then
        (i32.store8 offset=0 (local.get $dst)
          (i32.or (i32.const 0xc0) (i32.shr_u (local.get $cp) (i32.const 6))))
        (i32.store8 offset=1 (local.get $dst)
          (i32.or (i32.const 0x80) (i32.and (local.get $cp) (i32.const 0x3f))))
        (return (i32.const 2))
      )
    )
    (if (i32.lt_u (local.get $cp) (i32.const 0x10000))
      (then
        (i32.store8 offset=0 (local.get $dst)
          (i32.or (i32.const 0xe0) (i32.shr_u (local.get $cp) (i32.const 12))))
        (i32.store8 offset=1 (local.get $dst)
          (i32.or (i32.const 0x80) (i32.and (i32.shr_u (local.get $cp) (i32.const 6)) (i32.const 0x3f))))
        (i32.store8 offset=2 (local.get $dst)
          (i32.or (i32.const 0x80) (i32.and (local.get $cp) (i32.const 0x3f))))
        (return (i32.const 3))
      )
    )
    (i32.store8 offset=0 (local.get $dst)
      (i32.or (i32.const 0xf0) (i32.shr_u (local.get $cp) (i32.const 18))))
    (i32.store8 offset=1 (local.get $dst)
      (i32.or (i32.const 0x80) (i32.and (i32.shr_u (local.get $cp) (i32.const 12)) (i32.const 0x3f))))
    (i32.store8 offset=2 (local.get $dst)
      (i32.or (i32.const 0x80) (i32.and (i32.shr_u (local.get $cp) (i32.const 6)) (i32.const 0x3f))))
    (i32.store8 offset=3 (local.get $dst)
      (i32.or (i32.const 0x80) (i32.and (local.get $cp) (i32.const 0x3f))))
    (i32.const 4)
  )

  ;; Main lexer: lexes UTF-8 Bend source [src_ptr, src_ptr + src_len) into $TOK_BASE.
  ;; Sets $tok_cnt; returns 1 on success, 0 (with $set_err) on error.
  (func $lex (param $src_ptr i32) (param $src_len i32) (result i32)
    (local $p i32)
    (local $end i32)
    (local $line i32)
    (local $at_bol i32)
    (local $pdepth i32)
    (local $isp i32)        ;; indent stack top index (0..255)
    (local $col i32)
    (local $top i32)
    (local $last_k i32)     ;; kind of last emitted token (0 = none)
    (local $c i32)
    (local $c2 i32)
    (local $c3 i32)
    (local $start i32)
    (local $len i32)
    (local $val i32)
    (local $kw i32)
    (local $sid i32)
    (local $sb_pos i32)
    (local $hv i32)
    (local $is_flt i32)

    (global.set $tok_cnt (i32.const 0))
    (local.set $p (local.get $src_ptr))
    (local.set $end (i32.add (local.get $src_ptr) (local.get $src_len)))
    (local.set $line (i32.const 1))
    (local.set $at_bol (i32.const 1))
    (local.set $pdepth (i32.const 0))
    (local.set $isp (i32.const 0))
    (local.set $last_k (i32.const 0))
    (i32.store (global.get $LEX_INDENT_STK) (i32.const 0))

    (block $eof
      (loop $main
        (br_if $eof (i32.ge_u (local.get $p) (local.get $end)))

        ;; Beginning-of-line indentation handling (only when paren depth == 0)
        (if (i32.and (local.get $at_bol) (i32.eqz (local.get $pdepth)))
          (then
            (local.set $col (i32.const 0))
            (block $bol_done
              (loop $bol_ws
                (br_if $eof (i32.ge_u (local.get $p) (local.get $end)))
                (local.set $c (i32.load8_u (local.get $p)))
                (if (i32.eq (local.get $c) (i32.const 32)) ;; ' '
                  (then
                    (local.set $col (i32.add (local.get $col) (i32.const 1)))
                    (local.set $p (i32.add (local.get $p) (i32.const 1)))
                    (br $bol_ws)
                  )
                )
                (if (i32.eq (local.get $c) (i32.const 9)) ;; '\t'
                  (then
                    (local.set $col (i32.add (local.get $col) (i32.const 2)))
                    (local.set $p (i32.add (local.get $p) (i32.const 1)))
                    (br $bol_ws)
                  )
                )
                (if (i32.eq (local.get $c) (i32.const 13)) ;; '\r'
                  (then
                    (local.set $p (i32.add (local.get $p) (i32.const 1)))
                    (br $bol_ws)
                  )
                )
                ;; Blank line
                (if (i32.eq (local.get $c) (i32.const 10)) ;; '\n'
                  (then
                    (local.set $p (i32.add (local.get $p) (i32.const 1)))
                    (local.set $line (i32.add (local.get $line) (i32.const 1)))
                    (local.set $col (i32.const 0))
                    (br $bol_ws)
                  )
                )
                ;; Comment-only line
                (if (i32.eq (local.get $c) (i32.const 35)) ;; '#'
                  (then
                    (block $cmt_end
                      (loop $cmt_lp
                        (br_if $cmt_end (i32.ge_u (local.get $p) (local.get $end)))
                        (br_if $cmt_end (i32.eq (i32.load8_u (local.get $p)) (i32.const 10)))
                        (local.set $p (i32.add (local.get $p) (i32.const 1)))
                        (br $cmt_lp)
                      )
                    )
                    (br $bol_ws)
                  )
                )
                (br $bol_done)
              )
            )
            (local.set $at_bol (i32.const 0))
            (local.set $top
              (i32.load (i32.add (global.get $LEX_INDENT_STK) (i32.shl (local.get $isp) (i32.const 2)))))
            (if (i32.gt_u (local.get $col) (local.get $top))
              (then
                (if (i32.lt_u (local.get $isp) (i32.const 255))
                  (then
                    (local.set $isp (i32.add (local.get $isp) (i32.const 1)))
                    (i32.store
                      (i32.add (global.get $LEX_INDENT_STK) (i32.shl (local.get $isp) (i32.const 2)))
                      (local.get $col))
                  )
                )
                (call $tok_emit (i32.const 2) (i32.const 0) (local.get $line)) ;; TK_INDENT
                (local.set $last_k (i32.const 2))
              )
              (else
                (block $ded_done
                  (loop $ded_lp
                    (br_if $ded_done (i32.eqz (local.get $isp)))
                    (local.set $top
                      (i32.load (i32.add (global.get $LEX_INDENT_STK) (i32.shl (local.get $isp) (i32.const 2)))))
                    (br_if $ded_done (i32.le_u (local.get $top) (local.get $col)))
                    (local.set $isp (i32.sub (local.get $isp) (i32.const 1)))
                    (call $tok_emit (i32.const 3) (i32.const 0) (local.get $line)) ;; TK_DEDENT
                    (local.set $last_k (i32.const 3))
                    (br $ded_lp)
                  )
                )
              )
            )
          )
        )

        ;; Fetch current byte
        (local.set $c (i32.load8_u (local.get $p)))

        ;; Horizontal whitespace
        (if (i32.or (i32.eq (local.get $c) (i32.const 32))
              (i32.or (i32.eq (local.get $c) (i32.const 9))
                      (i32.eq (local.get $c) (i32.const 13))))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (br $main)
          )
        )

        ;; Comment '#'
        (if (i32.eq (local.get $c) (i32.const 35))
          (then
            (block $c_end
              (loop $c_lp
                (br_if $c_end (i32.ge_u (local.get $p) (local.get $end)))
                (br_if $c_end (i32.eq (i32.load8_u (local.get $p)) (i32.const 10)))
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (br $c_lp)
              )
            )
            (br $main)
          )
        )

        ;; Newline '\n'
        (if (i32.eq (local.get $c) (i32.const 10))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (if (i32.eqz (local.get $pdepth))
              (then
                (if (i32.and (i32.ne (local.get $last_k) (i32.const 0))
                      (i32.gt_u (local.get $last_k) (i32.const 3)))
                  (then
                    (call $tok_emit (i32.const 1) (i32.const 0) (local.get $line)) ;; TK_NL
                    (local.set $last_k (i32.const 1))
                  )
                )
                (local.set $at_bol (i32.const 1))
              )
            )
            (local.set $line (i32.add (local.get $line) (i32.const 1)))
            (br $main)
          )
        )

        ;; Identifier / Keyword / Underscore (supports dotted names like U32.add, V2.cs)
        (if (call $is_ident_start (local.get $c))
          (then
            (local.set $start (local.get $p))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (block $id_done
              (loop $id_lp
                (br_if $id_done (i32.ge_u (local.get $p) (local.get $end)))
                (local.set $c2 (i32.load8_u (local.get $p)))
                (if (call $is_ident_cont (local.get $c2))
                  (then
                    (local.set $p (i32.add (local.get $p) (i32.const 1)))
                    (br $id_lp)
                  )
                )
                ;; Allow '.' inside identifier if followed by ident_start
                (if (i32.and (i32.eq (local.get $c2) (i32.const 46))
                      (i32.lt_u (i32.add (local.get $p) (i32.const 1)) (local.get $end)))
                  (then
                    (if (call $is_ident_start (i32.load8_u (i32.add (local.get $p) (i32.const 1))))
                      (then
                        (local.set $p (i32.add (local.get $p) (i32.const 2)))
                        (br $id_lp)
                      )
                    )
                  )
                )
                (br $id_done)
              )
            )
            (local.set $len (i32.sub (local.get $p) (local.get $start)))
            ;; Standalone '_' -> TK_UNDERSCORE (76)
            (if (i32.and (i32.eq (local.get $len) (i32.const 1))
                  (i32.eq (local.get $c) (i32.const 95)))
              (then
                (call $tok_emit (i32.const 76) (i32.const 0) (local.get $line))
                (local.set $last_k (i32.const 76))
                (br $main)
              )
            )
            (local.set $sid (call $sym_intern (local.get $start) (local.get $len)))
            (local.set $kw (call $kw_lookup (local.get $start) (local.get $len)))
            (if (local.get $kw)
              (then
                ;; Store sym_id in val even for keywords (useful for contextual kw / type names)
                (call $tok_emit (local.get $kw) (local.get $sid) (local.get $line))
                (local.set $last_k (local.get $kw))
              )
              (else
                (call $tok_emit (i32.const 4) (local.get $sid) (local.get $line)) ;; TK_IDENT
                (local.set $last_k (i32.const 4))
              )
            )
            (br $main)
          )
        )

        ;; Number literal: U32 (dec or 0x hex), Nat (digits + 'n'), F32 (digits.digits[e+-d] or digits e+-d)
        (if (call $is_digit (local.get $c))
          (then
            (local.set $start (local.get $p))
            ;; Check 0x / 0X hex
            (if (i32.and (i32.eq (local.get $c) (i32.const 48))
                  (i32.lt_u (i32.add (local.get $p) (i32.const 1)) (local.get $end)))
              (then
                (local.set $c2 (i32.load8_u (i32.add (local.get $p) (i32.const 1))))
                (if (i32.or (i32.eq (local.get $c2) (i32.const 120)) (i32.eq (local.get $c2) (i32.const 88)))
                  (then
                    (local.set $p (i32.add (local.get $p) (i32.const 2)))
                    (local.set $val (i32.const 0))
                    (block $hx_done
                      (loop $hx_lp
                        (br_if $hx_done (i32.ge_u (local.get $p) (local.get $end)))
                        (local.set $c2 (i32.load8_u (local.get $p)))
                        (if (i32.eq (local.get $c2) (i32.const 95)) ;; '_'
                          (then
                            (local.set $p (i32.add (local.get $p) (i32.const 1)))
                            (br $hx_lp)
                          )
                        )
                        (local.set $hv (call $hex_val (local.get $c2)))
                        (br_if $hx_done (i32.lt_s (local.get $hv) (i32.const 0)))
                        (local.set $val (i32.add (i32.shl (local.get $val) (i32.const 4)) (local.get $hv)))
                        (local.set $p (i32.add (local.get $p) (i32.const 1)))
                        (br $hx_lp)
                      )
                    )
                    (call $tok_emit (i32.const 5) (local.get $val) (local.get $line)) ;; TK_U32
                    (local.set $last_k (i32.const 5))
                    (br $main)
                  )
                )
              )
            )
            ;; Decimal integer / nat / float
            (local.set $val (i32.const 0))
            (local.set $is_flt (i32.const 0))
            (block $num_done
              (loop $num_lp
                (br_if $num_done (i32.ge_u (local.get $p) (local.get $end)))
                (local.set $c2 (i32.load8_u (local.get $p)))
                (if (i32.eq (local.get $c2) (i32.const 95)) ;; '_'
                  (then
                    (local.set $p (i32.add (local.get $p) (i32.const 1)))
                    (br $num_lp)
                  )
                )
                (if (call $is_digit (local.get $c2))
                  (then
                    (local.set $val
                      (i32.add (i32.mul (local.get $val) (i32.const 10))
                        (i32.sub (local.get $c2) (i32.const 48))))
                    (local.set $p (i32.add (local.get $p) (i32.const 1)))
                    (br $num_lp)
                  )
                )
                (br $num_done)
              )
            )
            ;; Check for '.' followed by digit -> float
            (if (i32.lt_u (i32.add (local.get $p) (i32.const 1)) (local.get $end))
              (then
                (if (i32.and
                      (i32.eq (i32.load8_u (local.get $p)) (i32.const 46))
                      (call $is_digit (i32.load8_u (i32.add (local.get $p) (i32.const 1)))))
                  (then
                    (local.set $is_flt (i32.const 1))
                    (local.set $p (i32.add (local.get $p) (i32.const 2)))
                    (block $fr_done
                      (loop $fr_lp
                        (br_if $fr_done (i32.ge_u (local.get $p) (local.get $end)))
                        (local.set $c2 (i32.load8_u (local.get $p)))
                        (if (i32.or (call $is_digit (local.get $c2)) (i32.eq (local.get $c2) (i32.const 95)))
                          (then
                            (local.set $p (i32.add (local.get $p) (i32.const 1)))
                            (br $fr_lp)
                          )
                        )
                        (br $fr_done)
                      )
                    )
                  )
                )
              )
            )
            ;; Check for exponent e/E [+-]? digit
            (if (i32.lt_u (local.get $p) (local.get $end))
              (then
                (local.set $c2 (i32.load8_u (local.get $p)))
                (if (i32.or (i32.eq (local.get $c2) (i32.const 101)) (i32.eq (local.get $c2) (i32.const 69)))
                  (then
                    (if (i32.lt_u (i32.add (local.get $p) (i32.const 1)) (local.get $end))
                      (then
                        (local.set $c3 (i32.load8_u (i32.add (local.get $p) (i32.const 1))))
                        (if (i32.or (call $is_digit (local.get $c3))
                              (i32.and
                                (i32.or (i32.eq (local.get $c3) (i32.const 43)) (i32.eq (local.get $c3) (i32.const 45)))
                                (i32.and
                                  (i32.lt_u (i32.add (local.get $p) (i32.const 2)) (local.get $end))
                                  (call $is_digit (i32.load8_u (i32.add (local.get $p) (i32.const 2)))))))
                          (then
                            (local.set $is_flt (i32.const 1))
                            (local.set $p (i32.add (local.get $p) (i32.const 2)))
                            (block $ex_done
                              (loop $ex_lp
                                (br_if $ex_done (i32.ge_u (local.get $p) (local.get $end)))
                                (br_if $ex_done (i32.eqz (call $is_digit (i32.load8_u (local.get $p)))))
                                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                                (br $ex_lp)
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
            (if (local.get $is_flt)
              (then
                (local.set $val (call $lex_parse_f32 (local.get $start) (local.get $p)))
                (call $tok_emit (i32.const 7) (local.get $val) (local.get $line)) ;; TK_F32
                (local.set $last_k (i32.const 7))
                (br $main)
              )
            )
            ;; Check for 'n' suffix -> TK_NAT
            (if (i32.and (i32.lt_u (local.get $p) (local.get $end))
                  (i32.eq (i32.load8_u (local.get $p)) (i32.const 110)))
              (then
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (call $tok_emit (i32.const 6) (local.get $val) (local.get $line)) ;; TK_NAT
                (local.set $last_k (i32.const 6))
                (br $main)
              )
            )
            (call $tok_emit (i32.const 5) (local.get $val) (local.get $line)) ;; TK_U32
            (local.set $last_k (i32.const 5))
            (br $main)
          )
        )

        ;; String literal "..."
        (if (i32.eq (local.get $c) (i32.const 34))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (local.set $sb_pos (i32.const 0))
            (block $str_done
              (loop $str_lp
                (if (i32.ge_u (local.get $p) (local.get $end))
                  (then
                    (call $lex_err (local.get $line))
                    (return (i32.const 0))
                  )
                )
                (local.set $c2 (i32.load8_u (local.get $p)))
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (if (i32.eq (local.get $c2) (i32.const 34)) ;; closing '"'
                  (then (br $str_done)))
                (if (i32.eq (local.get $c2) (i32.const 10))
                  (then (local.set $line (i32.add (local.get $line) (i32.const 1)))))
                (if (i32.eq (local.get $c2) (i32.const 92)) ;; '\'
                  (then
                    (if (i32.ge_u (local.get $p) (local.get $end))
                      (then
                        (call $lex_err (local.get $line))
                        (return (i32.const 0))
                      )
                    )
                    (local.set $c3 (i32.load8_u (local.get $p)))
                    (local.set $p (i32.add (local.get $p) (i32.const 1)))
                    ;; \u{HEX}
                    (if (i32.and (i32.eq (local.get $c3) (i32.const 117))
                          (i32.and (i32.lt_u (local.get $p) (local.get $end))
                            (i32.eq (i32.load8_u (local.get $p)) (i32.const 123))))
                      (then
                        (local.set $p (i32.add (local.get $p) (i32.const 1)))
                        (local.set $val (i32.const 0))
                        (block $u_done
                          (loop $u_lp
                            (if (i32.ge_u (local.get $p) (local.get $end))
                              (then
                                (call $lex_err (local.get $line))
                                (return (i32.const 0))
                              )
                            )
                            (local.set $c2 (i32.load8_u (local.get $p)))
                            (local.set $p (i32.add (local.get $p) (i32.const 1)))
                            (br_if $u_done (i32.eq (local.get $c2) (i32.const 125))) ;; '}'
                            (local.set $hv (call $hex_val (local.get $c2)))
                            (if (i32.lt_s (local.get $hv) (i32.const 0))
                              (then
                                (call $lex_err (local.get $line))
                                (return (i32.const 0))
                              )
                            )
                            (local.set $val (i32.add (i32.shl (local.get $val) (i32.const 4)) (local.get $hv)))
                            (br $u_lp)
                          )
                        )
                        (if (i32.lt_u (local.get $sb_pos) (i32.const 16380))
                          (then
                            (local.set $sb_pos
                              (i32.add (local.get $sb_pos)
                                (call $utf8_encode (i32.add (global.get $LEX_STR_BUF) (local.get $sb_pos)) (local.get $val))))
                          )
                        )
                        (br $str_lp)
                      )
                    )
                    (local.set $c2
                      (select (i32.const 10)
                        (select (i32.const 9)
                          (select (i32.const 13)
                            (select (i32.const 0) (local.get $c3)
                              (i32.eq (local.get $c3) (i32.const 48))) ;; \0
                            (i32.eq (local.get $c3) (i32.const 114))) ;; \r
                          (i32.eq (local.get $c3) (i32.const 116))) ;; \t
                        (i32.eq (local.get $c3) (i32.const 110)))) ;; \n
                  )
                )
                (if (i32.lt_u (local.get $sb_pos) (i32.const 16384))
                  (then
                    (i32.store8 (i32.add (global.get $LEX_STR_BUF) (local.get $sb_pos)) (local.get $c2))
                    (local.set $sb_pos (i32.add (local.get $sb_pos) (i32.const 1)))
                  )
                )
                (br $str_lp)
              )
            )
            (local.set $sid (call $sym_intern (global.get $LEX_STR_BUF) (local.get $sb_pos)))
            (call $tok_emit (i32.const 9) (local.get $sid) (local.get $line)) ;; TK_STR
            (local.set $last_k (i32.const 9))
            (br $main)
          )
        )

        ;; Char literal '...'
        (if (i32.eq (local.get $c) (i32.const 39))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (if (i32.ge_u (local.get $p) (local.get $end))
              (then (call $lex_err (local.get $line)) (return (i32.const 0))))
            (local.set $c2 (i32.load8_u (local.get $p)))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (if (i32.eq (local.get $c2) (i32.const 92)) ;; '\'
              (then
                (if (i32.ge_u (local.get $p) (local.get $end))
                  (then (call $lex_err (local.get $line)) (return (i32.const 0))))
                (local.set $c3 (i32.load8_u (local.get $p)))
                (local.set $p (i32.add (local.get $p) (i32.const 1)))
                (if (i32.and (i32.eq (local.get $c3) (i32.const 117))
                      (i32.and (i32.lt_u (local.get $p) (local.get $end))
                        (i32.eq (i32.load8_u (local.get $p)) (i32.const 123))))
                  (then
                    (local.set $p (i32.add (local.get $p) (i32.const 1)))
                    (local.set $val (i32.const 0))
                    (block $cu_done
                      (loop $cu_lp
                        (if (i32.ge_u (local.get $p) (local.get $end))
                          (then (call $lex_err (local.get $line)) (return (i32.const 0))))
                        (local.set $c2 (i32.load8_u (local.get $p)))
                        (local.set $p (i32.add (local.get $p) (i32.const 1)))
                        (br_if $cu_done (i32.eq (local.get $c2) (i32.const 125)))
                        (local.set $hv (call $hex_val (local.get $c2)))
                        (if (i32.lt_s (local.get $hv) (i32.const 0))
                          (then (call $lex_err (local.get $line)) (return (i32.const 0))))
                        (local.set $val (i32.add (i32.shl (local.get $val) (i32.const 4)) (local.get $hv)))
                        (br $cu_lp)
                      )
                    )
                  )
                  (else
                    (local.set $val
                      (select (i32.const 10)
                        (select (i32.const 9)
                          (select (i32.const 13)
                            (select (i32.const 0) (local.get $c3)
                              (i32.eq (local.get $c3) (i32.const 48)))
                            (i32.eq (local.get $c3) (i32.const 114)))
                          (i32.eq (local.get $c3) (i32.const 116)))
                        (i32.eq (local.get $c3) (i32.const 110))))
                  )
                )
              )
              (else
                ;; Decode UTF-8 scalar value
                (if (i32.lt_u (local.get $c2) (i32.const 0x80))
                  (then (local.set $val (local.get $c2)))
                  (else
                    (if (i32.and (i32.eq (i32.and (local.get $c2) (i32.const 0xe0)) (i32.const 0xc0))
                          (i32.lt_u (local.get $p) (local.get $end)))
                      (then
                        (local.set $val
                          (i32.or
                            (i32.shl (i32.and (local.get $c2) (i32.const 0x1f)) (i32.const 6))
                            (i32.and (i32.load8_u (local.get $p)) (i32.const 0x3f))))
                        (local.set $p (i32.add (local.get $p) (i32.const 1)))
                      )
                      (else
                        (if (i32.and (i32.eq (i32.and (local.get $c2) (i32.const 0xf0)) (i32.const 0xe0))
                              (i32.lt_u (i32.add (local.get $p) (i32.const 1)) (local.get $end)))
                          (then
                            (local.set $val
                              (i32.or
                                (i32.shl (i32.and (local.get $c2) (i32.const 0x0f)) (i32.const 12))
                                (i32.or
                                  (i32.shl (i32.and (i32.load8_u (local.get $p)) (i32.const 0x3f)) (i32.const 6))
                                  (i32.and (i32.load8_u (i32.add (local.get $p) (i32.const 1))) (i32.const 0x3f)))))
                            (local.set $p (i32.add (local.get $p) (i32.const 2)))
                          )
                          (else
                            (if (i32.lt_u (i32.add (local.get $p) (i32.const 2)) (local.get $end))
                              (then
                                (local.set $val
                                  (i32.or
                                    (i32.shl (i32.and (local.get $c2) (i32.const 0x07)) (i32.const 18))
                                    (i32.or
                                      (i32.shl (i32.and (i32.load8_u (local.get $p)) (i32.const 0x3f)) (i32.const 12))
                                      (i32.or
                                        (i32.shl (i32.and (i32.load8_u (i32.add (local.get $p) (i32.const 1))) (i32.const 0x3f)) (i32.const 6))
                                        (i32.and (i32.load8_u (i32.add (local.get $p) (i32.const 2))) (i32.const 0x3f))))))
                                (local.set $p (i32.add (local.get $p) (i32.const 3)))
                              )
                              (else (local.set $val (local.get $c2)))
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
            ;; Expect closing '\''
            (if (i32.or (i32.ge_u (local.get $p) (local.get $end))
                  (i32.ne (i32.load8_u (local.get $p)) (i32.const 39)))
              (then (call $lex_err (local.get $line)) (return (i32.const 0))))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (call $tok_emit (i32.const 8) (local.get $val) (local.get $line)) ;; TK_CHAR
            (local.set $last_k (i32.const 8))
            (br $main)
          )
        )

        ;; Punctuation and Operators (40..78)
        (local.set $c2
          (if (result i32) (i32.lt_u (i32.add (local.get $p) (i32.const 1)) (local.get $end))
            (then (i32.load8_u (i32.add (local.get $p) (i32.const 1))))
            (else (i32.const 0))))
        (local.set $c3
          (if (result i32) (i32.lt_u (i32.add (local.get $p) (i32.const 2)) (local.get $end))
            (then (i32.load8_u (i32.add (local.get $p) (i32.const 2))))
            (else (i32.const 0))))

        ;; 3-char operator: '===' (78)
        (if (i32.and (i32.eq (local.get $c) (i32.const 61))
              (i32.and (i32.eq (local.get $c2) (i32.const 61)) (i32.eq (local.get $c3) (i32.const 61))))
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 3)))
            (call $tok_emit (i32.const 78) (i32.const 0) (local.get $line))
            (local.set $last_k (i32.const 78))
            (br $main)
          )
        )

        ;; 2-char operators
        (local.set $kw (i32.const 0))
        (if (i32.eq (local.get $c) (i32.const 45)) ;; '-'
          (then
            (if (i32.eq (local.get $c2) (i32.const 62)) (then (local.set $kw (i32.const 50)))) ;; ->
          )
        )
        (if (i32.eq (local.get $c) (i32.const 61)) ;; '='
          (then
            (if (i32.eq (local.get $c2) (i32.const 62)) (then (local.set $kw (i32.const 51)))) ;; =>
            (if (i32.eq (local.get $c2) (i32.const 61)) (then (local.set $kw (i32.const 63)))) ;; ==
          )
        )
        (if (i32.eq (local.get $c) (i32.const 60)) ;; '<'
          (then
            (if (i32.eq (local.get $c2) (i32.const 45)) (then (local.set $kw (i32.const 52)))) ;; <-
            (if (i32.eq (local.get $c2) (i32.const 61)) (then (local.set $kw (i32.const 66)))) ;; <=
            (if (i32.eq (local.get $c2) (i32.const 60)) (then (local.set $kw (i32.const 69)))) ;; <<
          )
        )
        (if (i32.eq (local.get $c) (i32.const 62)) ;; '>'
          (then
            (if (i32.eq (local.get $c2) (i32.const 61)) (then (local.set $kw (i32.const 68)))) ;; >=
            (if (i32.eq (local.get $c2) (i32.const 62)) (then (local.set $kw (i32.const 70)))) ;; >>
          )
        )
        (if (i32.eq (local.get $c) (i32.const 33)) ;; '!'
          (then
            (if (i32.eq (local.get $c2) (i32.const 61)) (then (local.set $kw (i32.const 64)))) ;; !=
          )
        )
        (if (i32.eq (local.get $c) (i32.const 43)) ;; '+'
          (then
            (if (i32.eq (local.get $c2) (i32.const 43)) (then (local.set $kw (i32.const 71)))) ;; ++
          )
        )
        (if (i32.eq (local.get $c) (i32.const 38)) ;; '&'
          (then
            (if (i32.eq (local.get $c2) (i32.const 38)) (then (local.set $kw (i32.const 72)))) ;; &&
          )
        )
        (if (i32.eq (local.get $c) (i32.const 124)) ;; '|'
          (then
            (if (i32.eq (local.get $c2) (i32.const 124)) (then (local.set $kw (i32.const 73)))) ;; ||
          )
        )
        (if (local.get $kw)
          (then
            (local.set $p (i32.add (local.get $p) (i32.const 2)))
            (call $tok_emit (local.get $kw) (i32.const 0) (local.get $line))
            (local.set $last_k (local.get $kw))
            (br $main)
          )
        )

        ;; Single-char punctuation / operators
        (local.set $p (i32.add (local.get $p) (i32.const 1)))
        (local.set $kw (i32.const 0))
        (if (i32.eq (local.get $c) (i32.const 40))  (then (local.set $kw (i32.const 40)) (local.set $pdepth (i32.add (local.get $pdepth) (i32.const 1))))) ;; (
        (if (i32.eq (local.get $c) (i32.const 41))  (then (local.set $kw (i32.const 41)) (if (local.get $pdepth) (then (local.set $pdepth (i32.sub (local.get $pdepth) (i32.const 1))))))) ;; )
        (if (i32.eq (local.get $c) (i32.const 123)) (then (local.set $kw (i32.const 42)) (local.set $pdepth (i32.add (local.get $pdepth) (i32.const 1))))) ;; {
        (if (i32.eq (local.get $c) (i32.const 125)) (then (local.set $kw (i32.const 43)) (if (local.get $pdepth) (then (local.set $pdepth (i32.sub (local.get $pdepth) (i32.const 1))))))) ;; }
        (if (i32.eq (local.get $c) (i32.const 91))  (then (local.set $kw (i32.const 44)) (local.set $pdepth (i32.add (local.get $pdepth) (i32.const 1))))) ;; [
        (if (i32.eq (local.get $c) (i32.const 93))  (then (local.set $kw (i32.const 45)) (if (local.get $pdepth) (then (local.set $pdepth (i32.sub (local.get $pdepth) (i32.const 1))))))) ;; ]
        (if (i32.eq (local.get $c) (i32.const 58))  (then (local.set $kw (i32.const 46)))) ;; :
        (if (i32.eq (local.get $c) (i32.const 44))  (then (local.set $kw (i32.const 47)))) ;; ,
        (if (i32.eq (local.get $c) (i32.const 46))  (then (local.set $kw (i32.const 48)))) ;; .
        (if (i32.eq (local.get $c) (i32.const 61))  (then (local.set $kw (i32.const 49)))) ;; =
        (if (i32.eq (local.get $c) (i32.const 43))  (then (local.set $kw (i32.const 53)))) ;; +
        (if (i32.eq (local.get $c) (i32.const 45))  (then (local.set $kw (i32.const 54)))) ;; -
        (if (i32.eq (local.get $c) (i32.const 42))  (then (local.set $kw (i32.const 55)))) ;; *
        (if (i32.eq (local.get $c) (i32.const 47))  (then (local.set $kw (i32.const 56)))) ;; /
        (if (i32.eq (local.get $c) (i32.const 37))  (then (local.set $kw (i32.const 57)))) ;; %
        (if (i32.eq (local.get $c) (i32.const 38))  (then (local.set $kw (i32.const 58)))) ;; &
        (if (i32.eq (local.get $c) (i32.const 124)) (then (local.set $kw (i32.const 59)))) ;; |
        (if (i32.eq (local.get $c) (i32.const 94))  (then (local.set $kw (i32.const 60)))) ;; ^
        (if (i32.eq (local.get $c) (i32.const 126)) (then (local.set $kw (i32.const 61)))) ;; ~
        (if (i32.eq (local.get $c) (i32.const 33))  (then (local.set $kw (i32.const 62)))) ;; !
        (if (i32.eq (local.get $c) (i32.const 60))  (then (local.set $kw (i32.const 65)))) ;; <
        (if (i32.eq (local.get $c) (i32.const 62))  (then (local.set $kw (i32.const 67)))) ;; >
        (if (i32.eq (local.get $c) (i32.const 64))  (then (local.set $kw (i32.const 74)))) ;; @
        (if (i32.eq (local.get $c) (i32.const 59))  (then (local.set $kw (i32.const 75)))) ;; ;
        (if (i32.eq (local.get $c) (i32.const 63))  (then (local.set $kw (i32.const 77)))) ;; ?
        (if (i32.eq (local.get $c) (i32.const 92))  (then (local.set $kw (i32.const 29)))) ;; \ -> TK_LAMBDA (for \{ ... })

        (if (local.get $kw)
          (then
            (call $tok_emit (local.get $kw) (i32.const 0) (local.get $line))
            (local.set $last_k (local.get $kw))
            (br $main)
          )
        )

        ;; Unknown character
        (call $lex_err (local.get $line))
        (return (i32.const 0))
      )
    )

    ;; Emit trailing NL if needed, then remaining DEDENTs, then EOF
    (if (i32.and (i32.ne (local.get $last_k) (i32.const 0))
          (i32.gt_u (local.get $last_k) (i32.const 3)))
      (then (call $tok_emit (i32.const 1) (i32.const 0) (local.get $line))))
    (block $eof_ded_done
      (loop $eof_ded_lp
        (br_if $eof_ded_done (i32.eqz (local.get $isp)))
        (local.set $isp (i32.sub (local.get $isp) (i32.const 1)))
        (call $tok_emit (i32.const 3) (i32.const 0) (local.get $line)) ;; TK_DEDENT
        (br $eof_ded_lp)
      )
    )
    (call $tok_emit (i32.const 0) (i32.const 0) (local.get $line)) ;; TK_EOF
    (i32.const 1)
  )
