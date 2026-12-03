;; ============================================================================
;; parse.wat — Hand-Written WAT Recursive-Descent Parser for Bend
;; Conforms to selfhost/bend_wat/SPEC.md, mem.wat, and lex.wat
;; ============================================================================

  ;; Parser state globals
  (global $p_pos     (mut i32) (i32.const 0))
  (global $p_err     (mut i32) (i32.const 0))
  (global $p_in_lmat (mut i32) (i32.const 0))
  (global $p_fork_sp (mut i32) (i32.const 0))
  (global $PAR_ERR_BUF i32 (i32.const 0x00006500)) ;; 256 B error buffer
  (global $PAR_IMP_BUF i32 (i32.const 0x00006600)) ;; 512 B import path scratch
  (global $PAR_FORK_P  i32 (i32.const 0x00006800)) ;; 64 i32 slots for fork pats
  (global $PAR_FORK_E  i32 (i32.const 0x00006900)) ;; 64 i32 slots for fork exprs

  ;; Token accessors
  (func $tk_k_at (param $idx i32) (result i32)
    (if (i32.ge_u (local.get $idx) (global.get $tok_cnt))
      (then (return (i32.const 0))))
    (i32.load (i32.add (global.get $TOK_BASE) (i32.mul (local.get $idx) (i32.const 12))))
  )

  (func $tk_v_at (param $idx i32) (result i32)
    (if (i32.ge_u (local.get $idx) (global.get $tok_cnt))
      (then (return (i32.const 0))))
    (i32.load offset=4 (i32.add (global.get $TOK_BASE) (i32.mul (local.get $idx) (i32.const 12))))
  )

  (func $tk_l_at (param $idx i32) (result i32)
    (if (i32.ge_u (local.get $idx) (global.get $tok_cnt))
      (then (return (i32.const 0))))
    (i32.load offset=8 (i32.add (global.get $TOK_BASE) (i32.mul (local.get $idx) (i32.const 12))))
  )

  (func $tk_k (result i32) (call $tk_k_at (global.get $p_pos)))
  (func $tk_v (result i32) (call $tk_v_at (global.get $p_pos)))
  (func $tk_l (result i32) (call $tk_l_at (global.get $p_pos)))

  (func $tk_adv
    (if (i32.lt_u (global.get $p_pos) (global.get $tok_cnt))
      (then (global.set $p_pos (i32.add (global.get $p_pos) (i32.const 1)))))
  )

  (func $tk_eat (param $kind i32) (result i32)
    (if (i32.eq (call $tk_k) (local.get $kind))
      (then
        (call $tk_adv)
        (return (i32.const 1))
      )
    )
    (i32.const 0)
  )

  ;; Record parse error "parse error line N (tok K)"
  (func $parse_err
    (local $p i32)
    (local $n i32)
    (local $line i32)
    (local $d i32)
    (local $start i32)
    (local $end i32)
    (local $tmp i32)
    (if (global.get $p_err) (then (return)))
    (global.set $p_err (i32.const 1))
    (local.set $p (global.get $PAR_ERR_BUF))
    (local.set $line (call $tk_l))
    ;; "parse error line "
    (i32.store8 offset=0  (local.get $p) (i32.const 112)) ;; p
    (i32.store8 offset=1  (local.get $p) (i32.const 97))  ;; a
    (i32.store8 offset=2  (local.get $p) (i32.const 114)) ;; r
    (i32.store8 offset=3  (local.get $p) (i32.const 115)) ;; s
    (i32.store8 offset=4  (local.get $p) (i32.const 101)) ;; e
    (i32.store8 offset=5  (local.get $p) (i32.const 32))  ;; ' '
    (i32.store8 offset=6  (local.get $p) (i32.const 101)) ;; e
    (i32.store8 offset=7  (local.get $p) (i32.const 114)) ;; r
    (i32.store8 offset=8  (local.get $p) (i32.const 114)) ;; r
    (i32.store8 offset=9  (local.get $p) (i32.const 111)) ;; o
    (i32.store8 offset=10 (local.get $p) (i32.const 114)) ;; r
    (i32.store8 offset=11 (local.get $p) (i32.const 32))  ;; ' '
    (i32.store8 offset=12 (local.get $p) (i32.const 108)) ;; l
    (i32.store8 offset=13 (local.get $p) (i32.const 105)) ;; i
    (i32.store8 offset=14 (local.get $p) (i32.const 110)) ;; n
    (i32.store8 offset=15 (local.get $p) (i32.const 101)) ;; e
    (i32.store8 offset=16 (local.get $p) (i32.const 32))  ;; ' '
    (local.set $n (i32.const 17))
    (local.set $start (i32.const 17))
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

  (func $tk_expect (param $kind i32)
    (if (i32.eqz (call $tk_eat (local.get $kind)))
      (then (call $parse_err)))
  )

  (func $skip_nl
    (block $done
      (loop $lp
        (br_if $done (i32.ne (call $tk_k) (i32.const 1)))
        (call $tk_adv)
        (br $lp)
      )
    )
  )

  ;; Symbol string comparison helpers for contextual keywords
  (func $sym_is2 (param $sid i32) (param $a i32) (param $b i32) (result i32)
    (if (i32.ne (call $sym_len (local.get $sid)) (i32.const 2)) (then (return (i32.const 0))))
    (call $eq2 (call $sym_ptr (local.get $sid)) (local.get $a) (local.get $b))
  )

  (func $sym_is3 (param $sid i32) (param $a i32) (param $b i32) (param $c i32) (result i32)
    (if (i32.ne (call $sym_len (local.get $sid)) (i32.const 3)) (then (return (i32.const 0))))
    (call $eq3 (call $sym_ptr (local.get $sid)) (local.get $a) (local.get $b) (local.get $c))
  )

  (func $sym_is4 (param $sid i32) (param $a i32) (param $b i32) (param $c i32) (param $d i32) (result i32)
    (if (i32.ne (call $sym_len (local.get $sid)) (i32.const 4)) (then (return (i32.const 0))))
    (call $eq4 (call $sym_ptr (local.get $sid)) (local.get $a) (local.get $b) (local.get $c) (local.get $d))
  )

  (func $sym_is5 (param $sid i32) (param $a i32) (param $b i32) (param $c i32) (param $d i32) (param $e i32) (result i32)
    (local $p i32)
    (if (i32.ne (call $sym_len (local.get $sid)) (i32.const 5)) (then (return (i32.const 0))))
    (local.set $p (call $sym_ptr (local.get $sid)))
    (i32.and (call $eq4 (local.get $p) (local.get $a) (local.get $b) (local.get $c) (local.get $d))
      (i32.eq (i32.load8_u offset=4 (local.get $p)) (local.get $e)))
  )

  (func $sym_is6 (param $sid i32) (param $a i32) (param $b i32) (param $c i32) (param $d i32) (param $e i32) (param $f i32) (result i32)
    (local $p i32)
    (if (i32.ne (call $sym_len (local.get $sid)) (i32.const 6)) (then (return (i32.const 0))))
    (local.set $p (call $sym_ptr (local.get $sid)))
    (i32.and (call $eq4 (local.get $p) (local.get $a) (local.get $b) (local.get $c) (local.get $d))
      (call $eq2 (i32.add (local.get $p) (i32.const 4)) (local.get $e) (local.get $f)))
  )

  ;; True if token can act as a name/identifier (TK_IDENT or non-structural keyword)
  (func $is_ident_like (param $k i32) (result i32)
    (if (i32.eq (local.get $k) (i32.const 4)) (then (return (i32.const 1))))
    ;; Keywords 20..39 (as, rewrite, with, fork, try, assert, finally, all, any, lambda, Set..Array)
    (if (i32.and (i32.ge_u (local.get $k) (i32.const 20)) (i32.le_u (local.get $k) (i32.const 39)))
      (then (return (i32.const 1))))
    (i32.const 0)
  )

  ;; Even broader name check for param / field / def / ctor names (allows any keyword 10..39)
  (func $is_any_name (param $k i32) (result i32)
    (if (i32.eq (local.get $k) (i32.const 4)) (then (return (i32.const 1))))
    (i32.and (i32.ge_u (local.get $k) (i32.const 10)) (i32.le_u (local.get $k) (i32.const 39)))
  )

  ;; Check if current token is TK_IDENT matching "is"
  (func $cur_is_kw_is (result i32)
    (if (i32.ne (call $tk_k) (i32.const 4)) (then (return (i32.const 0))))
    (call $sym_is2 (call $tk_v) (i32.const 105) (i32.const 115))
  )

  ;; Check if current token is TK_IDENT matching "law"
  (func $cur_is_kw_law (result i32)
    (if (i32.ne (call $tk_k) (i32.const 4)) (then (return (i32.const 0))))
    (call $sym_is3 (call $tk_v) (i32.const 108) (i32.const 97) (i32.const 119))
  )

  ;; Check if current token is TK_IDENT matching "for"
  (func $cur_is_kw_for (result i32)
    (if (i32.ne (call $tk_k) (i32.const 4)) (then (return (i32.const 0))))
    (call $sym_is3 (call $tk_v) (i32.const 102) (i32.const 111) (i32.const 114))
  )

  ;; Check if current token is TK_IDENT matching "exs"
  (func $cur_is_kw_exs (result i32)
    (if (i32.ne (call $tk_k) (i32.const 4)) (then (return (i32.const 0))))
    (call $sym_is3 (call $tk_v) (i32.const 101) (i32.const 120) (i32.const 115))
  )

  ;; Check if current token is TK_IDENT matching "where"
  (func $cur_is_kw_where (result i32)
    (if (i32.ne (call $tk_k) (i32.const 4)) (then (return (i32.const 0))))
    (call $sym_is5 (call $tk_v) (i32.const 119) (i32.const 104) (i32.const 101) (i32.const 114) (i32.const 101))
  )

  ;; Check if current token is TK_IDENT matching "data", "enum", or "struct"
  (func $cur_is_type_alias (result i32)
    (local $sid i32)
    (if (i32.ne (call $tk_k) (i32.const 4)) (then (return (i32.const 0))))
    (local.set $sid (call $tk_v))
    (if (call $sym_is4 (local.get $sid) (i32.const 100) (i32.const 97) (i32.const 116) (i32.const 97))
      (then (return (i32.const 1)))) ;; data
    (if (call $sym_is4 (local.get $sid) (i32.const 101) (i32.const 110) (i32.const 117) (i32.const 109))
      (then (return (i32.const 1)))) ;; enum
    (if (call $sym_is6 (local.get $sid) (i32.const 115) (i32.const 116) (i32.const 114) (i32.const 117) (i32.const 99) (i32.const 116))
      (then (return (i32.const 1)))) ;; struct
    (i32.const 0)
  )

  ;; ==========================================================================
  ;; Lookahead helpers (bracket-balanced, O(lookahead), zero allocation)
  ;; ==========================================================================

  ;; Update bracket depth for (, [, { / ), ], }
  (func $brk_delta (param $k i32) (param $d i32) (result i32)
    (if (i32.or (i32.eq (local.get $k) (i32.const 40))
          (i32.or (i32.eq (local.get $k) (i32.const 42)) (i32.eq (local.get $k) (i32.const 44))))
      (then (return (i32.add (local.get $d) (i32.const 1)))))
    (if (i32.or (i32.eq (local.get $k) (i32.const 41))
          (i32.or (i32.eq (local.get $k) (i32.const 43)) (i32.eq (local.get $k) (i32.const 45))))
      (then
        (if (i32.gt_s (local.get $d) (i32.const 0))
          (then (return (i32.sub (local.get $d) (i32.const 1)))))
      )
    )
    (local.get $d)
  )

  ;; Check if target token (e.g. '=' 49 or '<-' 52) occurs at depth 0 on current line
  ;; before statement-terminating tokens.
  (func $has_top_tok (param $target i32) (result i32)
    (local $i i32)
    (local $k i32)
    (local $d i32)
    (local.set $i (global.get $p_pos))
    ;; Don't match if line starts with a block keyword
    (local.set $k (call $tk_k_at (local.get $i)))
    (if (i32.or (i32.eq (local.get $k) (i32.const 12)) ;; match
          (i32.or (i32.eq (local.get $k) (i32.const 14)) ;; if
            (i32.or (i32.eq (local.get $k) (i32.const 16)) ;; do
              (i32.or (i32.eq (local.get $k) (i32.const 17)) ;; return
                (i32.eq (local.get $k) (i32.const 18)))))) ;; let
      (then (return (i32.const 0))))
    (block $done
      (loop $lp
        (local.set $k (call $tk_k_at (local.get $i)))
        ;; Stop on EOF, NL, INDENT, DEDENT
        (br_if $done (i32.le_u (local.get $k) (i32.const 3)))
        (if (i32.eqz (local.get $d))
          (then
            (if (i32.eq (local.get $k) (local.get $target))
              (then (return (i32.const 1))))
            ;; Stop on ; => ) ] } (do NOT stop on -> because typed let `x : A -> B = v` contains ->)
            (if (i32.or (i32.eq (local.get $k) (i32.const 75)) ;; ;
                  (i32.or (i32.eq (local.get $k) (i32.const 51)) ;; =>
                    (i32.or (i32.eq (local.get $k) (i32.const 41)) ;; )
                      (i32.or (i32.eq (local.get $k) (i32.const 43)) ;; }
                        (i32.eq (local.get $k) (i32.const 45)))))) ;; ]
              (then (return (i32.const 0))))
            (if (i32.and (i32.eq (local.get $target) (i32.const 49))
                  (i32.eq (local.get $k) (i32.const 52)))
              (then (return (i32.const 0))))
            (if (i32.and (i32.eq (local.get $target) (i32.const 52))
                  (i32.eq (local.get $k) (i32.const 49)))
              (then (return (i32.const 0))))
          )
        )
        (local.set $d (call $brk_delta (local.get $k) (local.get $d)))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (i32.const 0)
  )

  ;; Check if current '(' starts a parenthesized lambda: (...) =>
  (func $is_paren_lam (result i32)
    (local $i i32)
    (local $k i32)
    (local $d i32)
    (if (i32.ne (call $tk_k) (i32.const 40)) (then (return (i32.const 0))))
    (local.set $i (i32.add (global.get $p_pos) (i32.const 1)))
    (local.set $d (i32.const 1))
    (block $done
      (loop $lp
        (local.set $k (call $tk_k_at (local.get $i)))
        (br_if $done (i32.eqz (local.get $k)))
        (if (i32.eq (local.get $k) (i32.const 40))
          (then (local.set $d (i32.add (local.get $d) (i32.const 1)))))
        (if (i32.eq (local.get $k) (i32.const 41))
          (then
            (local.set $d (i32.sub (local.get $d) (i32.const 1)))
            (if (i32.eqz (local.get $d))
              (then
                (return (i32.eq (call $tk_k_at (i32.add (local.get $i) (i32.const 1))) (i32.const 51))) ;; =>
              )
            )
          )
        )
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (i32.const 0)
  )

  ;; Valid follower after closing '>' of type args T<...>
  (func $is_targ_follower (param $k i32) (result i32)
    (if (i32.le_u (local.get $k) (i32.const 3)) (then (return (i32.const 1)))) ;; EOF/NL/IND/DED
    (if (i32.or (i32.eq (local.get $k) (i32.const 40)) ;; (
          (i32.or (i32.eq (local.get $k) (i32.const 41)) ;; )
            (i32.or (i32.eq (local.get $k) (i32.const 42)) ;; {
              (i32.or (i32.eq (local.get $k) (i32.const 43)) ;; }
                (i32.or (i32.eq (local.get $k) (i32.const 44)) ;; [
                  (i32.eq (local.get $k) (i32.const 45))))))) ;; ]
      (then (return (i32.const 1))))
    (if (i32.or (i32.eq (local.get $k) (i32.const 46)) ;; :
          (i32.or (i32.eq (local.get $k) (i32.const 47)) ;; ,
            (i32.or (i32.eq (local.get $k) (i32.const 49)) ;; =
              (i32.or (i32.eq (local.get $k) (i32.const 50)) ;; ->
                (i32.or (i32.eq (local.get $k) (i32.const 52)) ;; <-
                  (i32.eq (local.get $k) (i32.const 58))))))) ;; &
      (then (return (i32.const 1))))
    (if (i32.or (i32.eq (local.get $k) (i32.const 59)) ;; |
          (i32.or (i32.eq (local.get $k) (i32.const 67)) ;; >
            (i32.or (i32.eq (local.get $k) (i32.const 70)) ;; >>
              (i32.or (i32.eq (local.get $k) (i32.const 75)) ;; ;
                (i32.or (i32.eq (local.get $k) (i32.const 55)) ;; *
                  (i32.or (i32.eq (local.get $k) (i32.const 60)) ;; ^
                    (i32.or (i32.eq (local.get $k) (i32.const 63)) ;; ==
                      (i32.eq (local.get $k) (i32.const 64))))))))) ;; !=
      (then (return (i32.const 1))))
    (i32.const 0)
  )

  ;; Lookahead from current '<' (65): returns 1 if this is type args <...>, 0 if '<' operator
  (func $is_type_args (result i32)
    (local $i i32)
    (local $k i32)
    (local $ad i32) ;; angle depth
    (local $pd i32) ;; paren/bracket/brace depth
    (if (i32.ne (call $tk_k) (i32.const 65)) (then (return (i32.const 0))))
    ;; Check <> immediately (empty type args like IO<> or list cons a <> b)
    (if (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 67))
      (then
        ;; If followed by '[' (44), '(' (40), or '{' (42) -> list cons a <> [b] / a <> (b) / a <> {b}!
        (local.set $k (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 2))))
        (if (i32.or (i32.eq (local.get $k) (i32.const 44))
              (i32.or (i32.eq (local.get $k) (i32.const 40)) (i32.eq (local.get $k) (i32.const 42))))
          (then (return (i32.const 0))))
        ;; If followed by ':' or ',' or ')' or '->' or NL -> empty type args (e.g. do IO<>:)
        ;; If followed by an expression starter (ident/num/lit) -> list cons a <> b!
        (return (call $is_targ_follower (local.get $k)))
      )
    )
    ;; Check <&> (meet operator) -> NOT type args
    (if (i32.and
          (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 58))
          (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 2))) (i32.const 67)))
      (then (return (i32.const 0))))
    (local.set $i (i32.add (global.get $p_pos) (i32.const 1)))
    (local.set $ad (i32.const 1))
    (local.set $pd (i32.const 0))
    (block $done
      (loop $lp
        (local.set $k (call $tk_k_at (local.get $i)))
        (br_if $done (i32.eqz (local.get $k))) ;; EOF only; allow multiline <...>
        (if (i32.le_u (local.get $k) (i32.const 3))
          (then
            (local.set $i (i32.add (local.get $i) (i32.const 1)))
            (br $lp)
          )
        )
        (if (i32.eqz (local.get $pd))
          (then
            (if (i32.eq (local.get $k) (i32.const 75)) (then (return (i32.const 0)))) ;; ;
            (if (i32.eq (local.get $k) (i32.const 65)) ;; <
              (then (local.set $ad (i32.add (local.get $ad) (i32.const 1)))))
            (if (i32.eq (local.get $k) (i32.const 67)) ;; >
              (then
                (local.set $ad (i32.sub (local.get $ad) (i32.const 1)))
                (if (i32.eqz (local.get $ad))
                  (then (return (call $is_targ_follower (call $tk_k_at (i32.add (local.get $i) (i32.const 1)))))))
              )
            )
            (if (i32.eq (local.get $k) (i32.const 70)) ;; >>
              (then
                (if (i32.le_s (local.get $ad) (i32.const 2))
                  (then
                    (if (i32.eq (local.get $ad) (i32.const 2))
                      (then (return (call $is_targ_follower (call $tk_k_at (i32.add (local.get $i) (i32.const 1))))))
                      (else (return (i32.const 1))) ;; ad == 1, second '>' closes outer
                    )
                  )
                )
                (local.set $ad (i32.sub (local.get $ad) (i32.const 2)))
              )
            )
          )
        )
        (local.set $pd (call $brk_delta (local.get $k) (local.get $pd)))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (i32.const 0)
  )

  ;; Consume closing '>' of type args (splitting '>>' in-place into '>')
  (func $eat_gt
    (local $off i32)
    (if (i32.eq (call $tk_k) (i32.const 67)) ;; >
      (then
        (call $tk_adv)
        (return)
      )
    )
    (if (i32.eq (call $tk_k) (i32.const 70)) ;; >>
      (then
        (local.set $off (i32.add (global.get $TOK_BASE) (i32.mul (global.get $p_pos) (i32.const 12))))
        (i32.store (local.get $off) (i32.const 67)) ;; mutate to '>'
        (return)
      )
    )
    (call $parse_err)
  )

  ;; ==========================================================================
  ;; Patterns
  ;; ==========================================================================
  (func $p_pat (result i32)
    (local $lhs i32)
    (local $rhs i32)
    (local $con_sym i32)
    (local.set $lhs (call $p_pat_atom))
    ;; Optional infix '<>' list cons pattern
    (if (i32.and (i32.eq (call $tk_k) (i32.const 65))
          (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 67)))
      (then
        (call $tk_adv)
        (call $tk_adv)
        (local.set $rhs (call $p_pat))
        (call $ast_set_next (local.get $lhs) (local.get $rhs))
        ;; Intern "Con" in scratch
        (i32.store8 offset=0 (global.get $PAR_IMP_BUF) (i32.const 67))
        (i32.store8 offset=1 (global.get $PAR_IMP_BUF) (i32.const 111))
        (i32.store8 offset=2 (global.get $PAR_IMP_BUF) (i32.const 110))
        (local.set $con_sym (call $sym_intern (global.get $PAR_IMP_BUF) (i32.const 3)))
        (return (call $ast_new (i32.const 54) (local.get $con_sym) (local.get $lhs) (i32.const 0) (i32.const 0)))
      )
    )
    (local.get $lhs)
  )

  (func $p_pat_atom (result i32)
    (local $k i32)
    (local $v i32)
    (local $flags i32)
    (local $head i32)
    (local $tail i32)
    (local $sub i32)
    (local $node i32)
    (local.set $k (call $tk_k))
    (local.set $v (call $tk_v))

    ;; Wildcard '_' -> P_WILD (51)
    (if (i32.eq (local.get $k) (i32.const 76))
      (then
        (call $tk_adv)
        (return (call $ast_new (i32.const 51) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )
    ;; U32 literal -> P_U32 (52)
    (if (i32.eq (local.get $k) (i32.const 5))
      (then
        (call $tk_adv)
        (return (call $ast_new (i32.const 52) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )
    ;; Nat literal -> P_NAT (53), optional +sub_pat (1n+p) or ++sub_pat (1n++p = 1n + +p)
    (if (i32.eq (local.get $k) (i32.const 6))
      (then
        (call $tk_adv)
        (if (call $tk_eat (i32.const 53)) ;; '+'
          (then
            (local.set $sub (call $p_pat_atom))
            (return (call $ast_new (i32.const 53) (local.get $v) (local.get $sub) (i32.const 0) (i32.const 0)))
          )
        )
        (if (call $tk_eat (i32.const 71)) ;; '++' (succ '+' glued to dup '+')
          (then
            (local.set $sub (call $p_pat_atom))
            (if (i32.and (local.get $sub) (i32.eq (i32.load (call $ast_off (local.get $sub))) (i32.const 50)))
              (then
                (i32.store offset=8 (call $ast_off (local.get $sub))
                  (i32.or (i32.load offset=8 (call $ast_off (local.get $sub))) (i32.const 2)))))
            (return (call $ast_new (i32.const 53) (local.get $v) (local.get $sub) (i32.const 0) (i32.const 0)))
          )
        )
        (return (call $ast_new (i32.const 53) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )
    ;; F32 literal -> P_U32 (52) storing IEEE-754 bits
    (if (i32.eq (local.get $k) (i32.const 7))
      (then
        (call $tk_adv)
        (return (call $ast_new (i32.const 52) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )
    ;; Char literal -> P_CHAR (57)
    (if (i32.eq (local.get $k) (i32.const 8))
      (then
        (call $tk_adv)
        (return (call $ast_new (i32.const 57) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )
    ;; String literal -> P_STR (58)
    (if (i32.eq (local.get $k) (i32.const 9))
      (then
        (call $tk_adv)
        (return (call $ast_new (i32.const 58) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )
    ;; List pattern [...] -> P_LIST (56)
    (if (i32.eq (local.get $k) (i32.const 44))
      (then
        (call $tk_adv)
        (local.set $head (i32.const 0))
        (local.set $tail (i32.const 0))
        (block $ldone
          (loop $llp
            (br_if $ldone (i32.or (global.get $p_err) (i32.or (i32.eq (call $tk_k) (i32.const 45)) (i32.eqz (call $tk_k)))))
            (local.set $node (call $p_pat))
            (if (i32.eqz (local.get $head))
              (then (local.set $head (local.get $node)))
              (else (call $ast_set_next (local.get $tail) (local.get $node))))
            (local.set $tail (local.get $node))
            (br_if $ldone (i32.eqz (call $tk_eat (i32.const 47)))) ;; ','
            (br $llp)
          )
        )
        (call $tk_expect (i32.const 45)) ;; ']'
        (return (call $ast_new (i32.const 56) (local.get $head) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )
    ;; Tuple / grouped pattern (...) -> P_PAIR (55) or inner pat
    (if (i32.eq (local.get $k) (i32.const 40))
      (then
        (call $tk_adv)
        (if (call $tk_eat (i32.const 41))
          (then (return (call $ast_new (i32.const 55) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (local.set $head (call $p_pat))
        (if (call $tk_eat (i32.const 47)) ;; ','
          (then
            (local.set $sub (call $p_pat))
            (local.set $head (call $ast_new (i32.const 55) (local.get $head) (local.get $sub) (i32.const 0) (i32.const 0)))
            (block $tdone
              (loop $tlp
                (br_if $tdone (i32.eqz (call $tk_eat (i32.const 47))))
                (br_if $tdone (i32.eq (call $tk_k) (i32.const 41)))
                (local.set $sub (call $p_pat))
                (local.set $head (call $ast_new (i32.const 55) (local.get $head) (local.get $sub) (i32.const 0) (i32.const 0)))
                (br $tlp)
              )
            )
          )
        )
        (call $tk_expect (i32.const 41)) ;; ')'
        (return (local.get $head))
      )
    )
    ;; Reflexivity pattern {==}
    (if (i32.eq (local.get $k) (i32.const 42)) ;; '{'
      (then
        (call $tk_adv)
        (drop (call $tk_eat (i32.const 63))) ;; '=='
        (call $tk_expect (i32.const 43)) ;; '}'
        (return (call $ast_new (i32.const 51) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )
    ;; Prefix + / - / ~ on pattern variable (e.g. +x, -x, ~x, +_)
    (local.set $flags (i32.const 0))
    (if (i32.or (i32.eq (local.get $k) (i32.const 53)) (i32.eq (local.get $k) (i32.const 61))) ;; '+' or '~'
      (then (local.set $flags (i32.const 2)) (call $tk_adv))
      (else
        (if (i32.eq (local.get $k) (i32.const 54)) ;; '-'
          (then (local.set $flags (i32.const 1)) (call $tk_adv)))
      )
    )
    (local.set $k (call $tk_k))
    (local.set $v (call $tk_v))
    (if (i32.eq (local.get $k) (i32.const 76)) ;; '_'
      (then
        (call $tk_adv)
        (return (call $ast_new (i32.const 51) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )
    (if (call $is_any_name (local.get $k))
      (then
        (call $tk_adv)
        ;; Constructor pattern Name{p1, p2, ...} -> P_CTOR (54)
        (if (call $tk_eat (i32.const 42)) ;; '{'
          (then
            (local.set $head (i32.const 0))
            (local.set $tail (i32.const 0))
            (block $cdone
              (loop $clp
                (br_if $cdone (i32.or (global.get $p_err) (i32.or (i32.eq (call $tk_k) (i32.const 43)) (i32.eqz (call $tk_k)))))
                (local.set $node (call $p_pat))
                (if (i32.eqz (local.get $head))
                  (then (local.set $head (local.get $node)))
                  (else (call $ast_set_next (local.get $tail) (local.get $node))))
                (local.set $tail (local.get $node))
                (br_if $cdone (i32.eqz (call $tk_eat (i32.const 47)))) ;; ','
                (br $clp)
              )
            )
            (call $tk_expect (i32.const 43)) ;; '}'
            (return (call $ast_new (i32.const 54) (local.get $v) (local.get $head) (i32.const 0) (i32.const 0)))
          )
        )
        ;; Plain pattern variable -> P_VAR (50)
        (return (call $ast_new (i32.const 50) (local.get $v) (local.get $flags) (i32.const 0) (i32.const 0)))
      )
    )
    (call $parse_err)
    (i32.const 0)
  )

  ;; ==========================================================================
  ;; Parameters (D_PARAM = 4)
  ;; ==========================================================================
  (func $p_param (param $no_gt i32) (result i32)
    (local $flags i32)
    (local $k i32)
    (local $name i32)
    (local $ty i32)
    (local.set $flags (i32.const 0))
    ;; Prefix quantifiers: - (erased=1), + (dup=2), & (lin=4), ~ (template/erased=1)
    (block $qdone
      (loop $qlp
        (local.set $k (call $tk_k))
        (if (i32.eq (local.get $k) (i32.const 54)) ;; '-'
          (then (local.set $flags (i32.or (local.get $flags) (i32.const 1))) (call $tk_adv) (br $qlp)))
        (if (i32.eq (local.get $k) (i32.const 53)) ;; '+'
          (then (local.set $flags (i32.or (local.get $flags) (i32.const 2))) (call $tk_adv) (br $qlp)))
        (if (i32.eq (local.get $k) (i32.const 58)) ;; '&'
          (then (local.set $flags (i32.or (local.get $flags) (i32.const 4))) (call $tk_adv) (br $qlp)))
        (if (i32.eq (local.get $k) (i32.const 61)) ;; '~' (template param, runtime-usable & duplicable)
          (then (local.set $flags (i32.or (local.get $flags) (i32.const 2))) (call $tk_adv) (br $qlp)))
        (br $qdone)
      )
    )
    (local.set $k (call $tk_k))
    (local.set $name (i32.const 0))
    (if (i32.eq (local.get $k) (i32.const 76)) ;; '_'
      (then
        (call $tk_adv)
      )
      (else
        (if (call $is_any_name (local.get $k))
          (then
            (local.set $name (call $tk_v))
            (call $tk_adv)
          )
          (else
            (call $parse_err)
            (return (i32.const 0))
          )
        )
      )
    )
    (local.set $ty (i32.const 0))
    (if (call $tk_eat (i32.const 46)) ;; ':'
      (then (local.set $ty (call $p_expr (local.get $no_gt)))))
    (call $ast_new (i32.const 4) (local.get $name) (local.get $ty) (local.get $flags) (i32.const 0))
  )

  ;; Parse comma-separated parameter list until close_tok (41=')', 43='}', 67='>')
  ;; If $first_erased is 1, first param starts with implicit '-' (from '<-' split)
  (func $p_params_ex (param $close_tok i32) (param $first_erased i32) (result i32)
    (local $head i32)
    (local $tail i32)
    (local $node i32)
    (local $no_gt i32)
    (local $off i32)
    (local.set $no_gt (i32.eq (local.get $close_tok) (i32.const 67)))
    (local.set $head (i32.const 0))
    (local.set $tail (i32.const 0))
    (block $done
      (loop $lp
        (if (local.get $no_gt)
          (then
            (block $sl_done
              (loop $sl_lp
                (br_if $sl_done (i32.or (i32.eqz (call $tk_k)) (i32.gt_u (call $tk_k) (i32.const 3))))
                (call $tk_adv)
                (br $sl_lp)
              )
            )
          )
        )
        (br_if $done (global.get $p_err))
        (br_if $done (i32.eqz (call $tk_k)))
        (br_if $done (i32.eq (call $tk_k) (local.get $close_tok)))
        (br_if $done (i32.and (local.get $no_gt) (i32.eq (call $tk_k) (i32.const 70)))) ;; '>>'
        (local.set $node (call $p_param (local.get $no_gt)))
        (if (local.get $first_erased)
          (then
            (local.set $off (call $ast_off (local.get $node)))
            (i32.store offset=12 (local.get $off) (i32.or (i32.load offset=12 (local.get $off)) (i32.const 1)))
            (local.set $first_erased (i32.const 0))
          )
        )
        (if (i32.eqz (local.get $head))
          (then (local.set $head (local.get $node)))
          (else (call $ast_set_next (local.get $tail) (local.get $node))))
        (local.set $tail (local.get $node))
        (br_if $done (i32.eqz (call $tk_eat (i32.const 47)))) ;; ','
        (br $lp)
      )
    )
    (if (local.get $no_gt)
      (then
        (block $sl_done2
          (loop $sl_lp2
            (br_if $sl_done2 (i32.or (i32.eqz (call $tk_k)) (i32.gt_u (call $tk_k) (i32.const 3))))
            (call $tk_adv)
            (br $sl_lp2)
          )
        )
        (call $eat_gt)
      )
      (else (call $tk_expect (local.get $close_tok))))
    (local.get $head)
  )

  (func $p_params (param $close_tok i32) (result i32)
    (call $p_params_ex (local.get $close_tok) (i32.const 0))
  )

  ;; ==========================================================================
  ;; Expressions
  ;; ==========================================================================

  ;; Binary operator precedence (1..8, 0 = not a binary operator)
  (func $bin_prec (param $k i32) (param $no_gt i32) (result i32)
    (if (i32.eq (local.get $k) (i32.const 73)) (then (return (i32.const 1)))) ;; ||
    (if (i32.eq (local.get $k) (i32.const 72)) (then (return (i32.const 2)))) ;; &&
    (if (i32.or (i32.eq (local.get $k) (i32.const 59)) ;; |
          (i32.or (i32.eq (local.get $k) (i32.const 58)) ;; &
            (i32.eq (local.get $k) (i32.const 60)))) ;; ^
      (then (return (i32.const 3))))
    (if (i32.or (i32.eq (local.get $k) (i32.const 63)) ;; ==
          (i32.or (i32.eq (local.get $k) (i32.const 64)) ;; !=
            (i32.or (i32.eq (local.get $k) (i32.const 78)) ;; ===
              (i32.or (i32.eq (local.get $k) (i32.const 65)) ;; <
                (i32.eq (local.get $k) (i32.const 66)))))) ;; <=
      (then (return (i32.const 4))))
    (if (i32.and (i32.eqz (local.get $no_gt))
          (i32.or (i32.eq (local.get $k) (i32.const 67)) (i32.eq (local.get $k) (i32.const 68)))) ;; > >=
      (then (return (i32.const 4))))
    (if (i32.eq (local.get $k) (i32.const 71)) (then (return (i32.const 5)))) ;; ++
    (if (i32.eq (local.get $k) (i32.const 69)) (then (return (i32.const 6)))) ;; <<
    (if (i32.and (i32.eqz (local.get $no_gt)) (i32.eq (local.get $k) (i32.const 70))) ;; >>
      (then (return (i32.const 6))))
    (if (i32.or (i32.eq (local.get $k) (i32.const 53)) (i32.eq (local.get $k) (i32.const 54))) ;; + -
      (then (return (i32.const 7))))
    (if (i32.or (i32.eq (local.get $k) (i32.const 55)) ;; *
          (i32.or (i32.eq (local.get $k) (i32.const 56)) ;; /
            (i32.eq (local.get $k) (i32.const 57)))) ;; %
      (then (return (i32.const 8))))
    (i32.const 0)
  )

  ;; Full expression (lambdas, Pi/Exists, arrows, binary ops)
  (func $p_expr (param $no_gt i32) (result i32)
    (local $k i32)
    (local $k1 i32)
    (local $k2 i32)
    (local $pm i32)
    (local $body i32)
    (local $lhs i32)
    (local $rhs i32)
    (local $flags i32)
    (local $name i32)

    (if (global.get $p_err) (then (return (i32.const 0))))
    (local.set $k (call $tk_k))
    (local.set $k1 (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))))
    (local.set $k2 (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 2))))

    ;; Block expressions in expression position
    (if (i32.eq (local.get $k) (i32.const 12)) (then (return (call $p_match))))
    (if (i32.eq (local.get $k) (i32.const 14)) (then (return (call $p_if))))
    (if (i32.eq (local.get $k) (i32.const 16)) (then (return (call $p_do))))
    (if (i32.eq (local.get $k) (i32.const 18)) (then (return (call $p_let_stmt (i32.const 0)))))
    (if (i32.eq (local.get $k) (i32.const 21)) (then (return (call $p_rewrite (i32.const 0)))))
    (if (i32.eq (local.get $k) (i32.const 57)) (then (return (call $p_pct_rewrite (i32.const 0))))) ;; %

    ;; Lambda / lambda-match: '\' or 'lambda' (29)
    (if (i32.eq (local.get $k) (i32.const 29))
      (then
        (call $tk_adv)
        (if (i32.eq (call $tk_k) (i32.const 42)) ;; \{ ... }
          (then (return (call $p_lam_match))))
        ;; lambda x, y => body  OR  lambda x: body
        (local.set $pm (call $p_param (local.get $no_gt)))
        (if (i32.eqz (call $tk_eat (i32.const 51))) ;; '=>'
          (then (drop (call $tk_eat (i32.const 46))))) ;; ':'
        (local.set $body
          (if (result i32) (i32.or (local.get $no_gt) (global.get $p_in_lmat))
            (then (call $p_expr (local.get $no_gt)))
            (else (call $p_suite))))
        (return (call $ast_new (i32.const 17) (local.get $pm) (local.get $body) (i32.const 0) (i32.const 0)))
      )
    )

    ;; Single-param lambda: x => body  OR  _ => body
    (if (i32.and (i32.or (call $is_ident_like (local.get $k)) (i32.eq (local.get $k) (i32.const 76)))
          (i32.eq (local.get $k1) (i32.const 51))) ;; '=>'
      (then
        (local.set $name (select (i32.const 0) (call $tk_v) (i32.eq (local.get $k) (i32.const 76))))
        (call $tk_adv)
        (call $tk_adv)
        (local.set $pm (call $ast_new (i32.const 4) (local.get $name) (i32.const 0) (i32.const 0) (i32.const 0)))
        (local.set $body
          (if (result i32) (i32.or (local.get $no_gt) (global.get $p_in_lmat))
            (then (call $p_expr (local.get $no_gt)))
            (else (call $p_suite))))
        (return (call $ast_new (i32.const 17) (local.get $pm) (local.get $body) (i32.const 0) (i32.const 0)))
      )
    )

    ;; Quantified single-param lambda: +x => body, -x => body, ~x => body
    (if (i32.and
          (i32.or (i32.eq (local.get $k) (i32.const 53))
            (i32.or (i32.eq (local.get $k) (i32.const 54)) (i32.eq (local.get $k) (i32.const 61))))
          (i32.and (i32.or (call $is_ident_like (local.get $k1)) (i32.eq (local.get $k1) (i32.const 76)))
            (i32.eq (local.get $k2) (i32.const 51))))
      (then
        (local.set $flags (select (i32.const 2) (i32.const 1) (i32.eq (local.get $k) (i32.const 53))))
        (call $tk_adv)
        (local.set $name (select (i32.const 0) (call $tk_v) (i32.eq (local.get $k1) (i32.const 76))))
        (call $tk_adv)
        (call $tk_adv)
        (local.set $pm (call $ast_new (i32.const 4) (local.get $name) (i32.const 0) (local.get $flags) (i32.const 0)))
        (local.set $body
          (if (result i32) (i32.or (local.get $no_gt) (global.get $p_in_lmat))
            (then (call $p_expr (local.get $no_gt)))
            (else (call $p_suite))))
        (return (call $ast_new (i32.const 17) (local.get $pm) (local.get $body) (i32.const 0) (i32.const 0)))
      )
    )

    ;; Parenthesized lambda: (p1, p2) => body
    (if (call $is_paren_lam)
      (then
        (call $tk_adv) ;; '('
        (local.set $pm (call $p_params (i32.const 41))) ;; ')'
        (call $tk_expect (i32.const 51)) ;; '=>'
        (local.set $body
          (if (result i32) (i32.or (local.get $no_gt) (global.get $p_in_lmat))
            (then (call $p_expr (local.get $no_gt)))
            (else (call $p_suite))))
        (return (call $ast_new (i32.const 17) (local.get $pm) (local.get $body) (i32.const 0) (i32.const 0)))
      )
    )

    ;; Pi / Forall: '@ [quant] x : A -> B' or 'all [quant] x : A -> B'
    (if (i32.or (i32.eq (local.get $k) (i32.const 74)) ;; '@'
          (i32.and (i32.eq (local.get $k) (i32.const 27)) ;; 'all'
            (i32.or (i32.eq (local.get $k2) (i32.const 46))
              (i32.or (i32.eq (local.get $k1) (i32.const 53))
                (i32.or (i32.eq (local.get $k1) (i32.const 54)) (i32.eq (local.get $k1) (i32.const 61)))))))
      (then
        (call $tk_adv)
        (local.set $pm (call $p_pi_param (local.get $no_gt)))
        (call $tk_expect (i32.const 50)) ;; '->'
        (call $skip_nl)
        (local.set $body (call $p_expr (local.get $no_gt)))
        (return (call $ast_new (i32.const 26) (local.get $pm) (local.get $body) (i32.const 0) (i32.const 0)))
      )
    )

    ;; Dependent pair / Exists: '& x : A -> B'
    (if (i32.and (i32.eq (local.get $k) (i32.const 58)) ;; '&'
          (i32.and (i32.or (call $is_ident_like (local.get $k1)) (i32.eq (local.get $k1) (i32.const 76)))
            (i32.eq (local.get $k2) (i32.const 46)))) ;; ':'
      (then
        (call $tk_adv)
        (local.set $name (select (i32.const 0) (call $tk_v) (i32.eq (local.get $k1) (i32.const 76))))
        (call $tk_adv)
        (call $tk_adv) ;; ':'
        (local.set $lhs (call $p_bin (i32.const 1) (local.get $no_gt)))
        (local.set $pm (call $ast_new (i32.const 4) (local.get $name) (local.get $lhs) (i32.const 4) (i32.const 0)))
        (call $tk_expect (i32.const 50)) ;; '->'
        (call $skip_nl)
        (local.set $body (call $p_expr (local.get $no_gt)))
        (return (call $ast_new (i32.const 26) (local.get $pm) (local.get $body) (i32.const 0) (i32.const 0)))
      )
    )

    ;; Binary expression + optional right-associative arrow 'A -> B'
    (local.set $lhs (call $p_bin (i32.const 1) (local.get $no_gt)))
    (if (call $tk_eat (i32.const 50)) ;; '->'
      (then
        (call $skip_nl)
        (local.set $rhs (call $p_expr (local.get $no_gt)))
        (local.set $pm (call $ast_new (i32.const 4) (i32.const 0) (local.get $lhs) (i32.const 0) (i32.const 0)))
        (return (call $ast_new (i32.const 26) (local.get $pm) (local.get $rhs) (i32.const 0) (i32.const 0)))
      )
    )
    (local.get $lhs)
  )

  ;; Parse Pi binder domain (stops before '->')
  (func $p_pi_param (param $no_gt i32) (result i32)
    (local $flags i32)
    (local $k i32)
    (local $name i32)
    (local $ty i32)
    (local.set $flags (i32.const 0))
    (local.set $k (call $tk_k))
    (if (i32.eq (local.get $k) (i32.const 54)) (then (local.set $flags (i32.const 1)) (call $tk_adv)))
    (if (i32.eq (local.get $k) (i32.const 53)) (then (local.set $flags (i32.const 2)) (call $tk_adv)))
    (if (i32.eq (local.get $k) (i32.const 61)) (then (local.set $flags (i32.const 1)) (call $tk_adv)))
    (local.set $k (call $tk_k))
    (local.set $name (i32.const 0))
    (if (i32.eq (local.get $k) (i32.const 76))
      (then (call $tk_adv))
      (else
        (if (call $is_any_name (local.get $k))
          (then (local.set $name (call $tk_v)) (call $tk_adv))
          (else (call $parse_err) (return (i32.const 0))))
      )
    )
    (local.set $ty (i32.const 0))
    (if (call $tk_eat (i32.const 46)) ;; ':'
      (then (local.set $ty (call $p_bin (i32.const 1) (local.get $no_gt)))))
    (call $ast_new (i32.const 4) (local.get $name) (local.get $ty) (local.get $flags) (i32.const 0))
  )

  ;; Precedence-climbing binary expression parser
  (func $p_bin (param $min_p i32) (param $no_gt i32) (result i32)
    (local $lhs i32)
    (local $rhs i32)
    (local $k i32)
    (local $k1 i32)
    (local $k2 i32)
    (local $prec i32)
    (local $next_p i32)
    (local $op i32)
    (local $ind_cnt i32)

    (local.set $lhs (call $p_unary))
    (local.set $ind_cnt (i32.const 0))
    (block $done
      (loop $lp
        (br_if $done (global.get $p_err))
        ;; Allow multiline continuation for '&' (58) / '|' (59) / '++' (71) (with optional INDENT)
        (if (i32.eq (call $tk_k) (i32.const 1)) ;; TK_NL
          (then
            (local.set $k1 (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))))
            (if (i32.or (i32.eq (local.get $k1) (i32.const 58))
                  (i32.or (i32.eq (local.get $k1) (i32.const 59))
                    (i32.eq (local.get $k1) (i32.const 71))))
              (then (call $tk_adv))
              (else
                (if (i32.eq (local.get $k1) (i32.const 2)) ;; TK_INDENT
                  (then
                    (local.set $k2 (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 2))))
                    (if (i32.or (i32.eq (local.get $k2) (i32.const 58))
                          (i32.or (i32.eq (local.get $k2) (i32.const 59))
                            (i32.eq (local.get $k2) (i32.const 71))))
                      (then
                        (call $tk_adv) ;; NL
                        (call $tk_adv) ;; INDENT
                        (local.set $ind_cnt (i32.add (local.get $ind_cnt) (i32.const 1)))
                      )
                    )
                  )
                )
              )
            )
          )
        )
        (local.set $k (call $tk_k))
        (local.set $k1 (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))))
        (local.set $k2 (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 2))))

        ;; Special 3-token meet operator '<&>' (prec 3)
        (if (i32.and (i32.eq (local.get $k) (i32.const 65))
              (i32.and (i32.eq (local.get $k1) (i32.const 58))
                (i32.eq (local.get $k2) (i32.const 67))))
          (then
            (br_if $done (i32.lt_u (i32.const 3) (local.get $min_p)))
            (call $tk_adv) (call $tk_adv) (call $tk_adv)
            (local.set $rhs (call $p_bin (i32.const 4) (local.get $no_gt)))
            (local.set $lhs (call $ast_new (i32.const 23) (i32.const 58) (local.get $lhs) (local.get $rhs) (i32.const 0)))
            (br $lp)
          )
        )

        ;; Special 2-token list cons operator '<>' (prec 5, right-assoc) -> E_CTOR("Con", [lhs, rhs])
        (if (i32.and (i32.eq (local.get $k) (i32.const 65))
              (i32.eq (local.get $k1) (i32.const 67)))
          (then
            (br_if $done (i32.lt_u (i32.const 5) (local.get $min_p)))
            (call $tk_adv) (call $tk_adv)
            (local.set $rhs (call $p_bin (i32.const 5) (local.get $no_gt)))
            (call $ast_set_next (local.get $lhs) (local.get $rhs))
            (local.set $lhs (call $ast_new (i32.const 21) (call $sym_intern (i32.const 0xA028) (i32.const 3)) (local.get $lhs) (i32.const 0) (i32.const 0)))
            (br $lp)
          )
        )

        ;; Special 3-token bitwise ops '.&.', '.|.', '.^.' (prec 3)
        (if (i32.and (i32.eq (local.get $k) (i32.const 48))
              (i32.and (i32.eq (local.get $k2) (i32.const 48))
                (i32.or (i32.eq (local.get $k1) (i32.const 58))
                  (i32.or (i32.eq (local.get $k1) (i32.const 59))
                    (i32.eq (local.get $k1) (i32.const 60))))))
          (then
            (br_if $done (i32.lt_u (i32.const 3) (local.get $min_p)))
            (call $tk_adv) (call $tk_adv) (call $tk_adv)
            (local.set $rhs (call $p_bin (i32.const 4) (local.get $no_gt)))
            (local.set $lhs (call $ast_new (i32.const 23) (local.get $k1) (local.get $lhs) (local.get $rhs) (i32.const 0)))
            (br $lp)
          )
        )

        (local.set $prec (call $bin_prec (local.get $k) (local.get $no_gt)))
        (br_if $done (i32.lt_u (local.get $prec) (local.get $min_p)))
        (br_if $done (i32.eqz (local.get $prec)))

        (local.set $op (local.get $k))
        (call $tk_adv)
        ;; Right-associative for '&' (58), '|' (59), '++' (71)
        (local.set $next_p
          (select (local.get $prec) (i32.add (local.get $prec) (i32.const 1))
            (i32.or (i32.eq (local.get $op) (i32.const 58))
              (i32.or (i32.eq (local.get $op) (i32.const 59))
                (i32.eq (local.get $op) (i32.const 71))))))
        (local.set $rhs (call $p_bin (local.get $next_p) (local.get $no_gt)))
        (local.set $lhs (call $ast_new (i32.const 23) (local.get $op) (local.get $lhs) (local.get $rhs) (i32.const 0)))
        (br $lp)
      )
    )
    (block $id_done
      (loop $id_lp
        (br_if $id_done (i32.eqz (local.get $ind_cnt)))
        (call $skip_nl)
        (drop (call $tk_eat (i32.const 3))) ;; DEDENT
        (local.set $ind_cnt (i32.sub (local.get $ind_cnt) (i32.const 1)))
        (br $id_lp)
      )
    )
    (local.get $lhs)
  )

  ;; Unary prefix expressions
  (func $p_unary (result i32)
    (local $k i32)
    (local $v i32)
    (local $sub i32)
    (local.set $k (call $tk_k))
    ;; Quantifier literals &0, &1, &2 -> transparent U32 literal
    (if (i32.and (i32.eq (local.get $k) (i32.const 58))
          (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 5)))
      (then
        (call $tk_adv)
        (local.set $v (call $tk_v))
        (call $tk_adv)
        (return (call $ast_new (i32.const 11) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )
    ;; Template argument prefix '~' -> transparent wrapper
    (if (i32.eq (local.get $k) (i32.const 61)) ;; ~
      (then
        (call $tk_adv)
        (return (call $p_unary))
      )
    )
    ;; Unary '-', '!', '+'
    (if (i32.or (i32.eq (local.get $k) (i32.const 54)) ;; -
          (i32.or (i32.eq (local.get $k) (i32.const 62)) ;; !
            (i32.eq (local.get $k) (i32.const 53)))) ;; +
      (then
        (call $tk_adv)
        ;; Fold unary '-' directly on F32 literal (IEEE-754 sign bit flip)
        (if (i32.and (i32.eq (local.get $k) (i32.const 54)) (i32.eq (call $tk_k) (i32.const 7)))
          (then
            (local.set $v (i32.xor (call $tk_v) (i32.const 0x80000000)))
            (call $tk_adv)
            (return (call $ast_new (i32.const 13) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))
          )
        )
        (local.set $sub (call $p_unary))
        (return (call $ast_new (i32.const 24) (local.get $k) (local.get $sub) (i32.const 0) (i32.const 0)))
      )
    )
    (call $p_postfix)
  )

  ;; Postfix expressions: calls f(a, b), type args T<A, B>, ctors C{a, b}, index a[i] (<- v), .field
  (func $p_postfix (result i32)
    (local $e i32)
    (local $k i32)
    (local $head i32)
    (local $tail i32)
    (local $arg i32)
    (local $idx i32)
    (local $val i32)
    (local $name i32)

    (local.set $e (call $p_primary))
    (block $done
      (loop $lp
        (br_if $done (global.get $p_err))
        (local.set $k (call $tk_k))

        ;; Function call: f(a, b, ...) or strict/force call f!(a, b, ...)
        (if (i32.and (i32.eq (local.get $k) (i32.const 62)) ;; '!'
              (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 40)))
          (then
            (call $tk_adv) ;; '!'
            (call $tk_adv) ;; '('
            (local.set $head (call $p_expr_list (i32.const 41))) ;; ')'
            (local.set $e (call $ast_new (i32.const 16) (local.get $e) (local.get $head) (i32.const 0) (i32.const 0)))
            (br $lp)
          )
        )
        (if (i32.eq (local.get $k) (i32.const 40)) ;; '('
          (then
            (call $tk_adv)
            (local.set $head (call $p_expr_list (i32.const 41))) ;; ')'
            (local.set $e (call $ast_new (i32.const 16) (local.get $e) (local.get $head) (i32.const 0) (i32.const 0)))
            (br $lp)
          )
        )

        ;; Constructor literal: Name{f1, f2, ...} (only when $e is E_VAR or E_APP)
        (if (i32.and (i32.eq (local.get $k) (i32.const 42)) ;; '{'
              (i32.or (i32.eq (i32.load (call $ast_off (local.get $e))) (i32.const 10))
                      (i32.eq (i32.load (call $ast_off (local.get $e))) (i32.const 16))))
          (then
            (call $tk_adv)
            (local.set $head (call $p_expr_list (i32.const 43))) ;; '}'
            ;; If $e is E_VAR (tag 10), emit E_CTOR(name_sym, fields_head)
            (if (i32.eq (i32.load (call $ast_off (local.get $e))) (i32.const 10))
              (then
                (local.set $name (i32.load offset=4 (call $ast_off (local.get $e))))
                (local.set $e (call $ast_new (i32.const 21) (local.get $name) (local.get $head) (i32.const 0) (i32.const 0)))
              )
              (else
                (local.set $e (call $ast_new (i32.const 16) (local.get $e) (local.get $head) (i32.const 0) (i32.const 0)))
              )
            )
            (br $lp)
          )
        )

        ;; Type arguments: T<A, B, ...>
        (if (i32.and (i32.eq (local.get $k) (i32.const 65)) (call $is_type_args))
          (then
            (call $tk_adv) ;; '<'
            (local.set $head (call $p_expr_list (i32.const 67))) ;; '>'
            (local.set $e (call $ast_new (i32.const 16) (local.get $e) (local.get $head) (i32.const 0) (i32.const 0)))
            (br $lp)
          )
        )

        ;; Array index / update: arr[i]  or  arr[i] <- v
        (if (i32.eq (local.get $k) (i32.const 44)) ;; '['
          (then
            (call $tk_adv)
            (local.set $idx (call $p_expr (i32.const 0)))
            (call $tk_expect (i32.const 45)) ;; ']'
            (if (call $tk_eat (i32.const 52)) ;; '<-'
              (then
                (local.set $val (call $p_expr (i32.const 0)))
                (local.set $e (call $ast_new (i32.const 32) (local.get $e) (local.get $idx) (local.get $val) (i32.const 0)))
              )
              (else
                (local.set $e (call $ast_new (i32.const 31) (local.get $e) (local.get $idx) (i32.const 0) (i32.const 0)))
              )
            )
            (br $lp)
          )
        )

        ;; Member access after expression: (expr).field
        (if (i32.and (i32.eq (local.get $k) (i32.const 48))
              (call $is_any_name (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1)))))
          (then
            (call $tk_adv)
            (local.set $name (call $tk_v))
            (call $tk_adv)
            (local.set $arg (call $ast_new (i32.const 10) (local.get $name) (i32.const 0) (i32.const 0) (i32.const 0)))
            (local.set $e (call $ast_new (i32.const 16) (local.get $arg) (local.get $e) (i32.const 0) (i32.const 0)))
            (br $lp)
          )
        )

        (br $done)
      )
    )
    (local.get $e)
  )

  ;; Comma-separated expression list until close_tok (41=')', 43='}', 45=']', 67='>')
  (func $p_expr_list (param $close_tok i32) (result i32)
    (local $head i32)
    (local $tail i32)
    (local $node i32)
    (local $no_gt i32)
    (local.set $no_gt (i32.eq (local.get $close_tok) (i32.const 67)))
    (local.set $head (i32.const 0))
    (local.set $tail (i32.const 0))
    (block $done
      (loop $lp
        (if (local.get $no_gt)
          (then
            (block $sl_done
              (loop $sl_lp
                (br_if $sl_done (i32.or (i32.eqz (call $tk_k)) (i32.gt_u (call $tk_k) (i32.const 3))))
                (call $tk_adv)
                (br $sl_lp)
              )
            )
          )
        )
        (br_if $done (global.get $p_err))
        (br_if $done (i32.eqz (call $tk_k)))
        (br_if $done (i32.eq (call $tk_k) (local.get $close_tok)))
        (br_if $done (i32.and (local.get $no_gt) (i32.eq (call $tk_k) (i32.const 70)))) ;; '>>'
        (local.set $node (call $p_expr (local.get $no_gt)))
        ;; Allow optional inline type annotation inside arg/list if ':' follows? No, only in () / {}
        (if (i32.eqz (local.get $head))
          (then (local.set $head (local.get $node)))
          (else (call $ast_set_next (local.get $tail) (local.get $node))))
        (local.set $tail (local.get $node))
        (br_if $done (i32.eqz (call $tk_eat (i32.const 47)))) ;; ','
        (br $lp)
      )
    )
    (if (local.get $no_gt)
      (then
        (block $sl_done2
          (loop $sl_lp2
            (br_if $sl_done2 (i32.or (i32.eqz (call $tk_k)) (i32.gt_u (call $tk_k) (i32.const 3))))
            (call $tk_adv)
            (br $sl_lp2)
          )
        )
        (call $eat_gt)
      )
      (else (call $tk_expect (local.get $close_tok))))
    (local.get $head)
  )

  ;; Primary expressions
  (func $p_primary (result i32)
    (local $k i32)
    (local $v i32)
    (local $e i32)
    (local $e2 i32)
    (local $ty i32)
    (local $head i32)
    (local $tail i32)
    (local $node i32)

    (local.set $k (call $tk_k))
    (local.set $v (call $tk_v))

    ;; U32 literal -> E_U32 (11)
    (if (i32.eq (local.get $k) (i32.const 5))
      (then (call $tk_adv) (return (call $ast_new (i32.const 11) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))))
    ;; Nat literal -> E_NAT (12)
    (if (i32.eq (local.get $k) (i32.const 6))
      (then (call $tk_adv) (return (call $ast_new (i32.const 12) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))))
    ;; F32 literal -> E_F32 (13)
    (if (i32.eq (local.get $k) (i32.const 7))
      (then (call $tk_adv) (return (call $ast_new (i32.const 13) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))))
    ;; Char literal -> E_CHAR (14)
    (if (i32.eq (local.get $k) (i32.const 8))
      (then (call $tk_adv) (return (call $ast_new (i32.const 14) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))))
    ;; String literal -> E_STR (15)
    (if (i32.eq (local.get $k) (i32.const 9))
      (then (call $tk_adv) (return (call $ast_new (i32.const 15) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))))

    ;; Wildcard '_' -> E_HOLE (36)
    (if (i32.eq (local.get $k) (i32.const 76))
      (then (call $tk_adv) (return (call $ast_new (i32.const 36) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))

    ;; Hole '?' [name] -> E_HOLE (36)
    (if (i32.eq (local.get $k) (i32.const 77))
      (then
        (call $tk_adv)
        (local.set $v (i32.const 0))
        (if (call $is_any_name (call $tk_k))
          (then (local.set $v (call $tk_v)) (call $tk_adv)))
        (return (call $ast_new (i32.const 36) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )

    ;; Identifier or type/contextual keyword -> E_VAR (10)
    (if (call $is_ident_like (local.get $k))
      (then
        (call $tk_adv)
        (return (call $ast_new (i32.const 10) (local.get $v) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )

    ;; Parenthesized expr / block / annotation / tuple: (...)
    (if (i32.eq (local.get $k) (i32.const 40)) ;; '('
      (then
        (call $tk_adv)
        (if (call $tk_eat (i32.const 41)) ;; () -> E_PAIR(0, 0)
          (then (return (call $ast_new (i32.const 29) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (local.set $e (call $p_block (i32.const 0)))
        ;; Optional type annotation (e : T)
        (if (call $tk_eat (i32.const 46)) ;; ':'
          (then
            (local.set $ty (call $p_expr (i32.const 0)))
            (local.set $e (call $ast_new (i32.const 25) (local.get $e) (local.get $ty) (i32.const 0) (i32.const 0)))
          )
        )
        ;; Optional tuple (a, b, ...)
        (if (call $tk_eat (i32.const 47)) ;; ','
          (then
            (if (i32.ne (call $tk_k) (i32.const 41))
              (then
                (local.set $e2 (call $p_expr (i32.const 0)))
                (if (call $tk_eat (i32.const 46)) ;; ':'
                  (then
                    (local.set $ty (call $p_expr (i32.const 0)))
                    (local.set $e2 (call $ast_new (i32.const 25) (local.get $e2) (local.get $ty) (i32.const 0) (i32.const 0)))))
                (local.set $e (call $ast_new (i32.const 29) (local.get $e) (local.get $e2) (i32.const 0) (i32.const 0)))
                (block $tdone
                  (loop $tlp
                    (br_if $tdone (i32.eqz (call $tk_eat (i32.const 47))))
                    (br_if $tdone (i32.eq (call $tk_k) (i32.const 41)))
                    (local.set $e2 (call $p_expr (i32.const 0)))
                    (if (call $tk_eat (i32.const 46)) ;; ':'
                      (then
                        (local.set $ty (call $p_expr (i32.const 0)))
                        (local.set $e2 (call $ast_new (i32.const 25) (local.get $e2) (local.get $ty) (i32.const 0) (i32.const 0)))))
                    (local.set $e (call $ast_new (i32.const 29) (local.get $e) (local.get $e2) (i32.const 0) (i32.const 0)))
                    (br $tlp)
                  )
                )
              )
            )
          )
        )
        (call $tk_expect (i32.const 41)) ;; ')'
        (return (local.get $e))
      )
    )

    ;; Braces: {==}, {a == b : T}, {a != b : T}, {e : T}, {e}
    (if (i32.eq (local.get $k) (i32.const 42)) ;; '{'
      (then
        (call $tk_adv)
        ;; {==} -> E_EQ(0, 0) (refl)
        (if (call $tk_eat (i32.const 63)) ;; '=='
          (then
            (call $tk_expect (i32.const 43)) ;; '}'
            (return (call $ast_new (i32.const 27) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
          )
        )
        (local.set $e (call $p_expr (i32.const 0)))
        ;; Optional ': T'
        (if (call $tk_eat (i32.const 46)) ;; ':'
          (then
            (local.set $ty (call $p_expr (i32.const 0)))
            (call $tk_expect (i32.const 43)) ;; '}'
            ;; If $e is E_BIN('==', lhs, rhs), lift to E_EQ(lhs, rhs)
            (if (i32.and
                  (i32.eq (i32.load (call $ast_off (local.get $e))) (i32.const 23))
                  (i32.eq (i32.load offset=4 (call $ast_off (local.get $e))) (i32.const 63)))
              (then
                (return (call $ast_new (i32.const 27)
                  (i32.load offset=8 (call $ast_off (local.get $e)))
                  (i32.load offset=12 (call $ast_off (local.get $e)))
                  (local.get $ty) (i32.const 0)))
              )
            )
            (return (call $ast_new (i32.const 25) (local.get $e) (local.get $ty) (i32.const 0) (i32.const 0)))
          )
        )
        (call $tk_expect (i32.const 43)) ;; '}'
        (return (local.get $e))
      )
    )

    ;; Brackets: [], [a, b, c] (E_LIST=28), or array literal [a : T * N] / [a : T ^ D] (E_ARR_NEW=30)
    (if (i32.eq (local.get $k) (i32.const 44)) ;; '['
      (then
        (call $tk_adv)
        (if (call $tk_eat (i32.const 45)) ;; ']'
          (then (return (call $ast_new (i32.const 28) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (local.set $e (call $p_expr (i32.const 0)))
        ;; Check for array literal [val : Ty * Len] or [val : Ty ^ Depth]
        (if (call $tk_eat (i32.const 46)) ;; ':'
          (then
            (local.set $ty (call $p_postfix))
            (local.set $e2 (i32.const 0))
            (local.set $node (i32.const 0)) ;; mode: 0=list, 1=*len, 2=^depth
            (if (call $tk_eat (i32.const 55)) ;; '*'
              (then
                (local.set $e2 (call $p_expr (i32.const 0)))
                (local.set $node (i32.const 1)))
              (else
                (if (call $tk_eat (i32.const 60)) ;; '^'
                  (then
                    (local.set $e2 (call $p_expr (i32.const 0)))
                    (local.set $node (i32.const 2))))))
            (call $tk_expect (i32.const 45)) ;; ']'
            (return (call $ast_new (i32.const 30) (local.get $e) (local.get $ty) (local.get $e2) (local.get $node)))
          )
        )
        ;; List literal [e1, e2, ...] or annotated array [e1, e2, ... : Ty]
        (local.set $head (local.get $e))
        (local.set $tail (local.get $e))
        (block $ldone
          (loop $llp
            (br_if $ldone (i32.eqz (call $tk_eat (i32.const 47)))) ;; ','
            (br_if $ldone (i32.eq (call $tk_k) (i32.const 45))) ;; trailing comma
            (local.set $node (call $p_expr (i32.const 0)))
            (call $ast_set_next (local.get $tail) (local.get $node))
            (local.set $tail (local.get $node))
            (br $llp)
          )
        )
        (if (call $tk_eat (i32.const 46)) ;; ':' -> typed array literal [e1, e2 : T]
          (then
            (local.set $ty (call $p_postfix))
            (local.set $e2 (i32.const 0))
            (local.set $node (i32.const 0))
            (if (call $tk_eat (i32.const 55))
              (then (local.set $e2 (call $p_expr (i32.const 0))) (local.set $node (i32.const 1)))
              (else
                (if (call $tk_eat (i32.const 60))
                  (then (local.set $e2 (call $p_expr (i32.const 0))) (local.set $node (i32.const 2))))))
            (call $tk_expect (i32.const 45)) ;; ']'
            (return (call $ast_new (i32.const 30) (local.get $head) (local.get $ty) (local.get $e2) (local.get $node)))))
        (call $tk_expect (i32.const 45)) ;; ']'
        (return (call $ast_new (i32.const 28) (local.get $head) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
    )

    (call $parse_err)
    (i32.const 0)
  )

  ;; Lambda-match: \{ Ctor: body; ... } or \{} (efq)
  (func $p_lam_match (result i32)
    (local $head i32)
    (local $tail i32)
    (local $cname i32)
    (local $pat i32)
    (local $body i32)
    (local $cs i32)
    (local $extra_ind i32)
    (local $prev_lm i32)
    (local.set $prev_lm (global.get $p_in_lmat))
    (global.set $p_in_lmat (i32.const 1))
    (call $tk_expect (i32.const 42)) ;; '{'
    (local.set $head (i32.const 0))
    (local.set $tail (i32.const 0))
    (block $done
      (loop $lp
        (br_if $done (i32.or (global.get $p_err) (i32.or (i32.eq (call $tk_k) (i32.const 43)) (i32.eqz (call $tk_k)))))
        ;; Either 'Ctor: body' or fallback term (e.g. \{F8: T8{}; \{...}})
        (if (i32.and (call $is_any_name (call $tk_k))
              (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 46)))
          (then
            (local.set $cname (call $tk_v))
            (call $tk_adv)
            (call $tk_adv) ;; ':'
            (local.set $body (call $p_expr (i32.const 0)))
            (local.set $pat (call $ast_new (i32.const 54) (local.get $cname) (i32.const 0) (i32.const 0) (i32.const 0)))
            (local.set $cs (call $ast_new (i32.const 20) (local.get $pat) (local.get $body) (i32.const 0) (i32.const 0)))
          )
          (else
            ;; Fallback term in lambda-match: apply to scrutinee unless it's a constant literal/ctor value
            (local.set $body (call $p_expr (i32.const 0)))
            (if (i32.and
                  (i32.or (i32.lt_u (i32.load (call $ast_off (local.get $body))) (i32.const 11))
                          (i32.gt_u (i32.load (call $ast_off (local.get $body))) (i32.const 15)))
                  (i32.and (i32.ne (i32.load (call $ast_off (local.get $body))) (i32.const 21))
                    (i32.and (i32.ne (i32.load (call $ast_off (local.get $body))) (i32.const 28))
                             (i32.ne (i32.load (call $ast_off (local.get $body))) (i32.const 29)))))
              (then
                (local.set $cname (call $sym_intern (i32.const 0x0000A3C8) (i32.const 1)))
                (local.set $body (call $ast_new (i32.const 16) (local.get $body)
                  (call $ast_new (i32.const 10) (local.get $cname) (i32.const 0) (i32.const 0) (i32.const 0))
                  (i32.const 0) (i32.const 0)))
              )
            )
            (local.set $pat (call $ast_new (i32.const 51) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
            (local.set $cs (call $ast_new (i32.const 20) (local.get $pat) (local.get $body) (i32.const 0) (i32.const 0)))
          )
        )
        (if (i32.eqz (local.get $head))
          (then (local.set $head (local.get $cs)))
          (else (call $ast_set_next (local.get $tail) (local.get $cs))))
        (local.set $tail (local.get $cs))
        (drop (call $tk_eat (i32.const 75))) ;; optional ';'
        (br $lp)
      )
    )
    (call $tk_expect (i32.const 43)) ;; '}'
    (global.set $p_in_lmat (local.get $prev_lm))
    ;; Wrap as E_LAM(D_PARAM("__lm"), E_MATCH(E_VAR("__lm"), head))
    (local.set $cname (call $sym_intern (i32.const 0x0000A3C8) (i32.const 1))) ;; reuse unique synthetic sym
    (local.set $pat (call $ast_new (i32.const 4) (local.get $cname) (i32.const 0) (i32.const 0) (i32.const 0)))
    (local.set $body (call $ast_new (i32.const 19)
      (call $ast_new (i32.const 10) (local.get $cname) (i32.const 0) (i32.const 0) (i32.const 0))
      (local.get $head) (i32.const 0) (i32.const 0)))
    (call $ast_new (i32.const 17) (local.get $pat) (local.get $body) (i32.const 0) (i32.const 0))
  )

  ;; ==========================================================================
  ;; Control Flow & Blocks
  ;; ==========================================================================

  (func $p_suite (result i32)
    (local $e i32)
    (if (i32.eq (call $tk_k) (i32.const 1)) ;; TK_NL
      (then
        (call $skip_nl)
        (if (call $tk_eat (i32.const 2)) ;; TK_INDENT
          (then
            (local.set $e (call $p_block (i32.const 1)))
            (call $skip_nl)
            (drop (call $tk_eat (i32.const 3))) ;; TK_DEDENT
            (return (local.get $e))
          )
        )
        (return (call $p_block (i32.const 0)))
      )
    )
    (call $p_block (i32.const 0))
  )

  (func $p_block (param $indented i32) (result i32)
    (local $k i32)
    (local $pat i32)
    (local $ty i32)
    (local $val i32)
    (local $body i32)
    (local $e i32)
    (local $cnt i32)
    (local $i i32)
    (local $arr_node i32)
    (local $arr_sym i32)
    (local $fbase i32)

    (if (local.get $indented) (then (call $skip_nl)))
    (if (global.get $p_err) (then (return (i32.const 0))))
    (local.set $k (call $tk_k))

    ;; Statement keywords
    (if (i32.eq (local.get $k) (i32.const 12)) (then (return (call $p_match))))
    (if (i32.eq (local.get $k) (i32.const 14)) (then (return (call $p_if))))
    (if (i32.eq (local.get $k) (i32.const 16)) (then (return (call $p_do))))
    (if (i32.eq (local.get $k) (i32.const 18)) (then (return (call $p_let_stmt (local.get $indented)))))
    (if (i32.eq (local.get $k) (i32.const 21)) (then (return (call $p_rewrite (local.get $indented)))))
    (if (i32.eq (local.get $k) (i32.const 57)) (then (return (call $p_pct_rewrite (local.get $indented)))))

    ;; Local let / parallel fork binding: p1 [p2 ...] [: T] = e1 [e2 ...] (; | NL) body
    (if (call $has_top_tok (i32.const 49)) ;; '='
      (then
        (local.set $fbase (global.get $p_fork_sp))
        (local.set $cnt (i32.const 0))
        (block $pdone
          (loop $plp
            (br_if $pdone (global.get $p_err))
            (br_if $pdone (i32.eq (call $tk_k) (i32.const 49))) ;; '='
            (br_if $pdone (i32.eq (call $tk_k) (i32.const 46))) ;; ':'
            (br_if $pdone (i32.le_u (call $tk_k) (i32.const 3)))
            (local.set $pat (call $p_pat))
            (if (i32.lt_u (i32.add (local.get $fbase) (local.get $cnt)) (i32.const 64))
              (then
                (i32.store (i32.add (global.get $PAR_FORK_P) (i32.shl (i32.add (local.get $fbase) (local.get $cnt)) (i32.const 2))) (local.get $pat))
                (local.set $cnt (i32.add (local.get $cnt) (i32.const 1)))
              )
            )
            (br $plp)
          )
        )
        (global.set $p_fork_sp (i32.add (local.get $fbase) (local.get $cnt)))
        (local.set $ty (i32.const 0))
        (if (call $tk_eat (i32.const 46)) ;; ':'
          (then (local.set $ty (call $p_expr (i32.const 0)))))
        (call $tk_expect (i32.const 49)) ;; '='
        (if (i32.le_u (local.get $cnt) (i32.const 1))
          (then
            ;; Single let binding: pat [: ty] = val
            (local.set $pat (i32.load (i32.add (global.get $PAR_FORK_P) (i32.shl (local.get $fbase) (i32.const 2)))))
            (global.set $p_fork_sp (local.get $fbase))
            (local.set $val (call $p_expr (i32.const 0)))
            ;; Continuation?
            (if (call $tk_eat (i32.const 75)) ;; ';'
              (then
                (if (local.get $indented) (then (call $skip_nl)))
                (local.set $body (call $p_block (local.get $indented)))
                (return (call $ast_new (i32.const 18) (local.get $pat) (local.get $val) (local.get $body) (local.get $ty)))
              )
            )
            (if (i32.and (local.get $indented) (i32.eq (call $tk_k) (i32.const 1)))
              (then
                (call $skip_nl)
                (if (i32.and (i32.ne (call $tk_k) (i32.const 3)) (i32.ne (call $tk_k) (i32.const 0)))
                  (then
                    (local.set $body (call $p_block (i32.const 1)))
                    (return (call $ast_new (i32.const 18) (local.get $pat) (local.get $val) (local.get $body) (local.get $ty)))
                  )
                )
              )
            )
            ;; Inside (...) where NL/INDENT are suppressed: parse continuation expr if not closing delimiter
            (if (i32.eqz (local.get $indented))
              (then
                (local.set $k (call $tk_k))
                (if (i32.and (i32.gt_u (local.get $k) (i32.const 3))
                      (i32.and (i32.ne (local.get $k) (i32.const 41))
                        (i32.and (i32.ne (local.get $k) (i32.const 43))
                          (i32.and (i32.ne (local.get $k) (i32.const 45))
                            (i32.and (i32.ne (local.get $k) (i32.const 46))
                              (i32.ne (local.get $k) (i32.const 47)))))))
                  (then
                    (local.set $body (call $p_block (i32.const 0)))
                    (return (call $ast_new (i32.const 18) (local.get $pat) (local.get $val) (local.get $body) (local.get $ty)))
                  )
                )
              )
            )
            (return (call $ast_new (i32.const 18) (local.get $pat) (local.get $val) (i32.const 0) (local.get $ty)))
          )
          (else
            ;; Parallel fork binding: p0 p1 ... = e0 e1 ... (RHS may continue on indented lines)
            (local.set $i (i32.const 0))
            (local.set $arr_node (i32.const 0)) ;; tracks if we entered an indented continuation
            (block $edone
              (loop $elp
                (br_if $edone (i32.ge_u (local.get $i) (local.get $cnt)))
                (br_if $edone (global.get $p_err))
                (if (i32.eq (call $tk_k) (i32.const 1)) ;; NL between fork exprs
                  (then
                    (call $skip_nl)
                    (if (call $tk_eat (i32.const 2)) ;; INDENT
                      (then (local.set $arr_node (i32.add (local.get $arr_node) (i32.const 1)))))
                  )
                )
                (i32.store
                  (i32.add (global.get $PAR_FORK_E) (i32.shl (i32.add (local.get $fbase) (local.get $i)) (i32.const 2)))
                  (call $p_bin (i32.const 1) (i32.const 0)))
                (local.set $i (i32.add (local.get $i) (i32.const 1)))
                (br $elp)
              )
            )
            (local.set $arr_sym (local.get $arr_node)) ;; remember if we had indented continuation
            (block $fd_done
              (loop $fd_lp
                (br_if $fd_done (i32.eqz (local.get $arr_node)))
                (call $skip_nl)
                (drop (call $tk_eat (i32.const 3))) ;; DEDENT
                (local.set $arr_node (i32.sub (local.get $arr_node) (i32.const 1)))
                (br $fd_lp)
              )
            )
            ;; Build nested E_LET chain BEFORE recursing into $p_block, and release fork stack slots!
            (local.set $body (i32.const 0))
            (local.set $e (i32.const 0)) ;; innermost E_LET node to patch body onto
            (local.set $i (local.get $cnt))
            (block $fdone
              (loop $flp
                (br_if $fdone (i32.eqz (local.get $i)))
                (local.set $i (i32.sub (local.get $i) (i32.const 1)))
                (local.set $pat (i32.load (i32.add (global.get $PAR_FORK_P) (i32.shl (i32.add (local.get $fbase) (local.get $i)) (i32.const 2)))))
                (local.set $val (i32.load (i32.add (global.get $PAR_FORK_E) (i32.shl (i32.add (local.get $fbase) (local.get $i)) (i32.const 2)))))
                (local.set $body (call $ast_new (i32.const 18) (local.get $pat) (local.get $val) (local.get $body) (i32.const 0)))
                (if (i32.eqz (local.get $e)) (then (local.set $e (local.get $body))))
                (br $flp)
              )
            )
            (global.set $p_fork_sp (local.get $fbase))
            (local.set $val (i32.const 0)) ;; continuation body
            (if (call $tk_eat (i32.const 75)) ;; ';'
              (then
                (if (local.get $indented) (then (call $skip_nl)))
                (local.set $val (call $p_block (local.get $indented)))
              )
              (else
                (if (i32.and (local.get $indented)
                      (i32.or (i32.eq (call $tk_k) (i32.const 1)) (local.get $arr_sym)))
                  (then
                    (call $skip_nl)
                    (if (i32.and (i32.ne (call $tk_k) (i32.const 3)) (i32.ne (call $tk_k) (i32.const 0)))
                      (then (local.set $val (call $p_block (i32.const 1)))))
                  )
                )
              )
            )
            (if (local.get $e)
              (then (i32.store offset=12 (call $ast_off (local.get $e)) (local.get $val))))
            (return (local.get $body))
          )
        )
      )
    )

    ;; Plain expression (possibly followed by ';' or NL + next statement in block, e.g. arr[i] <- v\n body)
    (local.set $e (call $p_expr (i32.const 0)))
    (if (call $tk_eat (i32.const 75)) ;; ';'
      (then
        (if (local.get $indented) (then (call $skip_nl)))
        (local.set $body (call $p_block (local.get $indented)))
        (return (call $wrap_seq_stmt (local.get $e) (local.get $body)))
      )
    )
    (if (i32.and (local.get $indented) (i32.eq (call $tk_k) (i32.const 1)))
      (then
        (call $skip_nl)
        (if (i32.and (i32.ne (call $tk_k) (i32.const 3)) (i32.ne (call $tk_k) (i32.const 0)))
          (then
            (local.set $body (call $p_block (i32.const 1)))
            (return (call $wrap_seq_stmt (local.get $e) (local.get $body)))
          )
        )
      )
    )
    (local.get $e)
  )

  ;; Helper: wrap a statement expression followed by body (handles arr[i] <- v rebinding arr)
  (func $wrap_seq_stmt (param $e i32) (param $body i32) (result i32)
    (local $arr_node i32)
    (local $pat i32)
    ;; If $e is E_ARR_SET (32) whose target arr is E_VAR (10), rebind arr
    (if (i32.and (local.get $e) (i32.eq (i32.load (call $ast_off (local.get $e))) (i32.const 32)))
      (then
        (local.set $arr_node (i32.load offset=4 (call $ast_off (local.get $e))))
        (if (i32.and (local.get $arr_node) (i32.eq (i32.load (call $ast_off (local.get $arr_node))) (i32.const 10)))
          (then
            (local.set $pat (call $ast_new (i32.const 50)
              (i32.load offset=4 (call $ast_off (local.get $arr_node)))
              (i32.const 0) (i32.const 0) (i32.const 0)))
            (return (call $ast_new (i32.const 18) (local.get $pat) (local.get $e) (local.get $body) (i32.const 0)))
          )
        )
      )
    )
    (local.set $pat (call $ast_new (i32.const 51) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
    (call $ast_new (i32.const 18) (local.get $pat) (local.get $e) (local.get $body) (i32.const 0))
  )

  ;; Explicit 'let pat [: ty] = val (; | NL) body'
  (func $p_let_stmt (param $indented i32) (result i32)
    (local $pat i32)
    (local $ty i32)
    (local $val i32)
    (local $body i32)
    (call $tk_adv) ;; 'let'
    (local.set $pat (call $p_pat))
    (local.set $ty (i32.const 0))
    (if (call $tk_eat (i32.const 46)) ;; ':'
      (then (local.set $ty (call $p_expr (i32.const 0)))))
    (call $tk_expect (i32.const 49)) ;; '='
    (local.set $val (call $p_expr (i32.const 0)))
    (if (call $tk_eat (i32.const 75)) ;; ';'
      (then
        (if (local.get $indented) (then (call $skip_nl)))
        (local.set $body (call $p_block (local.get $indented)))
        (return (call $ast_new (i32.const 18) (local.get $pat) (local.get $val) (local.get $body) (local.get $ty)))
      )
    )
    (if (i32.and (local.get $indented) (i32.eq (call $tk_k) (i32.const 1)))
      (then
        (call $skip_nl)
        (if (i32.and (i32.ne (call $tk_k) (i32.const 3)) (i32.ne (call $tk_k) (i32.const 0)))
          (then
            (local.set $body (call $p_block (i32.const 1)))
            (return (call $ast_new (i32.const 18) (local.get $pat) (local.get $val) (local.get $body) (local.get $ty)))
          )
        )
      )
    )
    (call $ast_new (i32.const 18) (local.get $pat) (local.get $val) (i32.const 0) (local.get $ty))
  )

  ;; 'match s1 s2 ...: case p1 p2 ...: body'
  (func $p_match (result i32)
    (local $s_head i32)
    (local $s_tail i32)
    (local $c_head i32)
    (local $c_tail i32)
    (local $p_head i32)
    (local $p_tail i32)
    (local $node i32)
    (local $body i32)
    (local $cs i32)
    (local $extra_ind i32)

    (call $tk_adv) ;; 'match'
    (local.set $s_head (i32.const 0))
    (local.set $s_tail (i32.const 0))
    (block $sdone
      (loop $slp
        (br_if $sdone (global.get $p_err))
        (br_if $sdone (i32.eq (call $tk_k) (i32.const 46))) ;; ':'
        (br_if $sdone (i32.le_u (call $tk_k) (i32.const 3)))
        (local.set $node (call $p_bin (i32.const 1) (i32.const 0)))
        (if (i32.eqz (local.get $s_head))
          (then (local.set $s_head (local.get $node)))
          (else (call $ast_set_next (local.get $s_tail) (local.get $node))))
        (local.set $s_tail (local.get $node))
        (drop (call $tk_eat (i32.const 47))) ;; optional ',' between scrutinees
        (br $slp)
      )
    )
    (call $tk_expect (i32.const 46)) ;; ':'
    (local.set $c_head (i32.const 0))
    (local.set $c_tail (i32.const 0))

    (if (i32.eq (call $tk_k) (i32.const 1)) ;; TK_NL
      (then
        (call $skip_nl)
        (if (call $tk_eat (i32.const 2)) ;; TK_INDENT
          (then
            (local.set $extra_ind (i32.const 0))
            (block $cdone
              (loop $clp
                (call $skip_nl)
                (br_if $cdone (global.get $p_err))
                (if (call $tk_eat (i32.const 2)) ;; extra INDENT for misaligned case
                  (then
                    (local.set $extra_ind (i32.add (local.get $extra_ind) (i32.const 1)))
                    (br $clp)))
                (if (i32.eq (call $tk_k) (i32.const 3)) ;; TK_DEDENT
                  (then
                    (if (local.get $extra_ind)
                      (then
                        (call $tk_adv)
                        (local.set $extra_ind (i32.sub (local.get $extra_ind) (i32.const 1)))
                        (br $clp)))
                    (br $cdone)))
                (br_if $cdone (i32.eqz (call $tk_k))) ;; TK_EOF
                (call $tk_expect (i32.const 13)) ;; 'case'
                (local.set $p_head (i32.const 0))
                (local.set $p_tail (i32.const 0))
                (block $pdone
                  (loop $plp
                    (br_if $pdone (global.get $p_err))
                    (br_if $pdone (i32.eq (call $tk_k) (i32.const 46))) ;; ':'
                    (br_if $pdone (i32.le_u (call $tk_k) (i32.const 3)))
                    (local.set $node (call $p_pat))
                    (if (i32.eqz (local.get $p_head))
                      (then (local.set $p_head (local.get $node)))
                      (else (call $ast_set_next (local.get $p_tail) (local.get $node))))
                    (local.set $p_tail (local.get $node))
                    (drop (call $tk_eat (i32.const 47))) ;; optional ',' between case pats
                    (br $plp)
                  )
                )
                (call $tk_expect (i32.const 46)) ;; ':'
                ;; Handle body dedented relative to over-indented case (e.g. parse/elif_alignment)
                (if (i32.and (local.get $extra_ind) (i32.eq (call $tk_k) (i32.const 1)))
                  (then
                    (call $skip_nl)
                    (if (call $tk_eat (i32.const 3))
                      (then
                        (local.set $extra_ind (i32.sub (local.get $extra_ind) (i32.const 1)))
                        (local.set $body (call $p_block (i32.const 0))))
                      (else
                        (if (call $tk_eat (i32.const 2))
                          (then
                            (local.set $body (call $p_block (i32.const 1)))
                            (call $skip_nl)
                            (drop (call $tk_eat (i32.const 3))))
                          (else
                            (local.set $body (call $p_block (i32.const 0)))))))
                  )
                  (else
                    (local.set $body (call $p_suite))
                  )
                )
                (local.set $cs (call $ast_new (i32.const 20) (local.get $p_head) (local.get $body) (i32.const 0) (i32.const 0)))
                (if (i32.eqz (local.get $c_head))
                  (then (local.set $c_head (local.get $cs)))
                  (else (call $ast_set_next (local.get $c_tail) (local.get $cs))))
                (local.set $c_tail (local.get $cs))
                (br $clp)
              )
            )
            (drop (call $tk_eat (i32.const 3))) ;; TK_DEDENT
          )
        )
      )
      (else
        ;; Inline case
        (if (call $tk_eat (i32.const 13)) ;; 'case'
          (then
            (local.set $p_head (i32.const 0))
            (local.set $p_tail (i32.const 0))
            (block $ipdone
              (loop $iplp
                (br_if $ipdone (global.get $p_err))
                (br_if $ipdone (i32.eq (call $tk_k) (i32.const 46)))
                (br_if $ipdone (i32.le_u (call $tk_k) (i32.const 3)))
                (local.set $node (call $p_pat))
                (if (i32.eqz (local.get $p_head))
                  (then (local.set $p_head (local.get $node)))
                  (else (call $ast_set_next (local.get $p_tail) (local.get $node))))
                (local.set $p_tail (local.get $node))
                (br $iplp)
              )
            )
            (call $tk_expect (i32.const 46))
            (local.set $body (call $p_suite))
            (local.set $c_head (call $ast_new (i32.const 20) (local.get $p_head) (local.get $body) (i32.const 0) (i32.const 0)))
          )
        )
      )
    )
    (call $ast_new (i32.const 19) (local.get $s_head) (local.get $c_head) (i32.const 0) (i32.const 0))
  )

  ;; 'if cond: then_suite [else: else_suite]'
  (func $p_if (result i32)
    (local $cond i32)
    (local $thn i32)
    (local $els i32)
    (call $tk_adv) ;; 'if'
    (local.set $cond (call $p_expr (i32.const 0)))
    (call $tk_expect (i32.const 46)) ;; ':'
    (local.set $thn (call $p_suite))
    (local.set $els (i32.const 0))
    ;; Peek past NL for 'else'
    (if (i32.or (i32.eq (call $tk_k) (i32.const 15))
          (i32.and (i32.eq (call $tk_k) (i32.const 1))
            (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 15))))
      (then
        (call $skip_nl)
        (call $tk_adv) ;; 'else'
        (if (i32.eq (call $tk_k) (i32.const 14)) ;; 'else if'
          (then (local.set $els (call $p_if)))
          (else
            (call $tk_expect (i32.const 46)) ;; ':'
            (local.set $els (call $p_suite))
          )
        )
      )
    )
    (call $ast_new (i32.const 22) (local.get $cond) (local.get $thn) (local.get $els) (i32.const 0))
  )

  ;; 'do Monad[<args>]: stmts'
  (func $p_do (result i32)
    (local $monad i32)
    (local $head i32)
    (local $tail i32)
    (local $stmt i32)
    (local $had_ind i32)
    (local $extra_ind i32)
    (local $k i32)
    (call $tk_adv) ;; 'do'
    (local.set $monad (i32.const 0))
    (if (i32.ne (call $tk_k) (i32.const 46)) ;; optional monad type before ':'
      (then (local.set $monad (call $p_postfix))))
    (call $tk_expect (i32.const 46)) ;; ':'
    (local.set $head (i32.const 0))
    (local.set $tail (i32.const 0))
    (if (i32.eq (call $tk_k) (i32.const 1)) ;; TK_NL
      (then
        (call $skip_nl)
        (local.set $had_ind (call $tk_eat (i32.const 2))) ;; TK_INDENT (optional for same-indent do)
        (local.set $extra_ind (i32.const 0))
        (block $ddone
          (loop $dlp
            (call $skip_nl)
            (br_if $ddone (global.get $p_err))
            (if (call $tk_eat (i32.const 2)) ;; nested INDENT inside same-indent do
              (then
                (local.set $extra_ind (i32.add (local.get $extra_ind) (i32.const 1)))
                (br $dlp)))
            (if (i32.eq (call $tk_k) (i32.const 3)) ;; TK_DEDENT
              (then
                (if (local.get $extra_ind)
                  (then
                    (call $tk_adv)
                    (local.set $extra_ind (i32.sub (local.get $extra_ind) (i32.const 1)))
                    (br $dlp)))
                (br $ddone)))
            (br_if $ddone (i32.eqz (call $tk_k)))
            (local.set $stmt (call $p_do_stmt))
            (if (i32.eqz (local.get $head))
              (then (local.set $head (local.get $stmt)))
              (else (call $ast_set_next (local.get $tail) (local.get $stmt))))
            (local.set $tail (local.get $stmt))
            (drop (call $tk_eat (i32.const 75))) ;; optional ';'
            (br $dlp)
          )
        )
        (if (local.get $had_ind)
          (then (drop (call $tk_eat (i32.const 3))))) ;; TK_DEDENT
      )
      (else
        ;; Inline do statements separated by ';' or newline-suppressed inside (...)
        (block $idone
          (loop $ilp
            (br_if $idone (global.get $p_err))
            (br_if $idone (i32.le_u (call $tk_k) (i32.const 3)))
            (local.set $stmt (call $p_do_stmt))
            (if (i32.eqz (local.get $head))
              (then (local.set $head (local.get $stmt)))
              (else (call $ast_set_next (local.get $tail) (local.get $stmt))))
            (local.set $tail (local.get $stmt))
            (if (call $tk_eat (i32.const 75)) ;; ';'
              (then (br $ilp)))
            ;; If last statement was 'return' (kind 3), end inline do
            (br_if $idone (i32.eq (i32.load offset=4 (call $ast_off (local.get $stmt))) (i32.const 3)))
            ;; Otherwise, if inside (...) and next token can start another do statement, continue
            (local.set $k (call $tk_k))
            (br_if $idone (i32.le_u (local.get $k) (i32.const 3)))
            (br_if $idone (i32.or (i32.eq (local.get $k) (i32.const 41))
              (i32.or (i32.eq (local.get $k) (i32.const 43))
                (i32.or (i32.eq (local.get $k) (i32.const 45))
                  (i32.or (i32.eq (local.get $k) (i32.const 46))
                    (i32.eq (local.get $k) (i32.const 47)))))))
            (br $ilp)
          )
        )
      )
    )
    (call $ast_new (i32.const 33) (local.get $head) (local.get $monad) (i32.const 0) (i32.const 0))
  )

  ;; Single 'do' statement -> E_STMT (34): a=kind (0=expr,1=let,2=bind,3=ret), b=pat, c=val
  (func $p_do_stmt (result i32)
    (local $pat i32)
    (local $ty i32)
    (local $val i32)
    ;; return e
    (if (call $tk_eat (i32.const 17))
      (then
        (local.set $val (call $p_expr (i32.const 0)))
        (return (call $ast_new (i32.const 34) (i32.const 3) (i32.const 0) (local.get $val) (i32.const 0)))
      )
    )
    ;; bind: pat [: ty] <- val  OR  TypeExpr <- val (DoExec discarding typed result)
    (if (call $has_top_tok (i32.const 52)) ;; '<-'
      (then
        ;; Check if starts with simple binder (optional + / -) ident/wild followed by ':' or '<-'
        (if (i32.or
              (i32.and (i32.or (call $is_any_name (call $tk_k)) (i32.eq (call $tk_k) (i32.const 76)))
                (i32.or
                  (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 46))
                  (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 52))))
              (i32.and (i32.or (i32.eq (call $tk_k) (i32.const 53)) (i32.eq (call $tk_k) (i32.const 54)))
                (i32.or
                  (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 2))) (i32.const 46))
                  (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 2))) (i32.const 52)))))
          (then
            (local.set $pat (call $p_pat))
            (local.set $ty (i32.const 0))
            (if (call $tk_eat (i32.const 46)) (then (local.set $ty (call $p_expr (i32.const 0)))))
            (call $tk_expect (i32.const 52)) ;; '<-'
            (local.set $val (call $p_expr (i32.const 0)))
            (return (call $ast_new (i32.const 34) (i32.const 2) (local.get $pat) (local.get $val) (local.get $ty)))
          )
          (else
            ;; DoExec: TypeExpr <- val  (or complex pattern <- val)
            (local.set $ty (call $p_expr (i32.const 0)))
            (call $tk_expect (i32.const 52)) ;; '<-'
            (local.set $val (call $p_expr (i32.const 0)))
            (local.set $pat (call $ast_new (i32.const 51) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
            (return (call $ast_new (i32.const 34) (i32.const 2) (local.get $pat) (local.get $val) (local.get $ty)))
          )
        )
      )
    )
    ;; let: [let] pat [: ty] = val
    (if (call $has_top_tok (i32.const 49)) ;; '='
      (then
        (drop (call $tk_eat (i32.const 18)))
        (local.set $pat (call $p_pat))
        (local.set $ty (i32.const 0))
        (if (call $tk_eat (i32.const 46)) (then (local.set $ty (call $p_expr (i32.const 0)))))
        (call $tk_expect (i32.const 49)) ;; '='
        (local.set $val (call $p_expr (i32.const 0)))
        (return (call $ast_new (i32.const 34) (i32.const 1) (local.get $pat) (local.get $val) (local.get $ty)))
      )
    )
    ;; expr statement
    (local.set $val (call $p_expr (i32.const 0)))
    (call $ast_new (i32.const 34) (i32.const 0) (i32.const 0) (local.get $val) (i32.const 0))
  )

  ;; 'rewrite eq (; | NL) body' -> E_REWRITE (35)
  (func $p_rewrite (param $indented i32) (result i32)
    (local $eq i32)
    (local $body i32)
    (call $tk_adv) ;; 'rewrite'
    (local.set $eq (call $p_expr (i32.const 0)))
    (drop (call $tk_eat (i32.const 75))) ;; optional ';'
    (if (local.get $indented) (then (call $skip_nl)))
    (local.set $body (call $p_block (local.get $indented)))
    (call $ast_new (i32.const 35) (local.get $eq) (local.get $body) (i32.const 0) (i32.const 0))
  )

  ;; Bend2 rewrite: '% [name@] eq : mot (; | NL) body' -> E_REWRITE (35)
  (func $p_pct_rewrite (param $indented i32) (result i32)
    (local $eq i32)
    (local $mot i32)
    (local $body i32)
    (call $tk_adv) ;; '%'
    ;; Optional 'name@'
    (if (i32.and (call $is_any_name (call $tk_k))
          (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 74))) ;; '@'
      (then (call $tk_adv) (call $tk_adv)))
    (local.set $eq (call $p_expr (i32.const 0)))
    (local.set $mot (i32.const 0))
    (if (call $tk_eat (i32.const 46)) ;; ':'
      (then (local.set $mot (call $p_expr (i32.const 0)))))
    (drop (call $tk_eat (i32.const 75))) ;; optional ';'
    (if (local.get $indented) (then (call $skip_nl)))
    (local.set $body (call $p_block (local.get $indented)))
    (call $ast_new (i32.const 35) (local.get $eq) (local.get $body) (local.get $mot) (i32.const 0))
  )

  ;; ==========================================================================
  ;; Top-Level Declarations
  ;; ==========================================================================

  ;; Helper: append ASCII byte to $PAR_IMP_BUF
  (func $imp_push (param $pos i32) (param $b i32) (result i32)
    (if (i32.lt_u (local.get $pos) (i32.const 512))
      (then
        (i32.store8 (i32.add (global.get $PAR_IMP_BUF) (local.get $pos)) (local.get $b))
        (return (i32.add (local.get $pos) (i32.const 1)))
      )
    )
    (local.get $pos)
  )

  ;; 'import path [as Alias]' -> D_IMPORT (5)
  (func $p_import (result i32)
    (local $k i32)
    (local $v i32)
    (local $pos i32)
    (local $path_sym i32)
    (local $alias_sym i32)
    (local $sp i32)
    (local $sl i32)
    (call $tk_adv) ;; 'import'
    (local.set $pos (i32.const 0))
    (local.set $path_sym (i32.const 0))
    ;; Fast path: single ident followed by NL/EOF/as
    (if (i32.and (i32.or (call $is_any_name (call $tk_k)) (i32.eq (call $tk_k) (i32.const 9)))
          (i32.or (i32.le_u (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 3))
            (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 20))))
      (then
        (local.set $path_sym (call $tk_v))
        (call $tk_adv)
      )
      (else
        ;; Multi-token path (e.g. foo/bar.bend, 0x1234/foo.bend, pkg@1.0/foo.bend)
        (block $pdone
          (loop $plp
            (local.set $k (call $tk_k))
            (br_if $pdone (i32.le_u (local.get $k) (i32.const 3))) ;; EOF/NL/IND/DED
            (br_if $pdone (i32.eq (local.get $k) (i32.const 20))) ;; 'as'
            (if (i32.or (call $is_any_name (local.get $k)) (i32.eq (local.get $k) (i32.const 9)))
              (then
                (local.set $sp (call $sym_ptr (call $tk_v)))
                (local.set $sl (call $sym_len (call $tk_v)))
                (if (i32.le_u (i32.add (local.get $pos) (local.get $sl)) (i32.const 512))
                  (then
                    (memory.copy (i32.add (global.get $PAR_IMP_BUF) (local.get $pos)) (local.get $sp) (local.get $sl))
                    (local.set $pos (i32.add (local.get $pos) (local.get $sl)))
                  )
                )
              )
              (else
                (if (i32.eq (local.get $k) (i32.const 56)) (then (local.set $pos (call $imp_push (local.get $pos) (i32.const 47))))) ;; /
                (if (i32.eq (local.get $k) (i32.const 48)) (then (local.set $pos (call $imp_push (local.get $pos) (i32.const 46))))) ;; .
                (if (i32.eq (local.get $k) (i32.const 54)) (then (local.set $pos (call $imp_push (local.get $pos) (i32.const 45))))) ;; -
                (if (i32.eq (local.get $k) (i32.const 74)) (then (local.set $pos (call $imp_push (local.get $pos) (i32.const 64))))) ;; @
                (if (i32.eq (local.get $k) (i32.const 5))  (then (local.set $pos (call $imp_push (local.get $pos) (i32.const 48))))) ;; num placeholder
                (if (i32.eq (local.get $k) (i32.const 7))  (then (local.set $pos (call $imp_push (local.get $pos) (i32.const 48))))) ;; flt placeholder
              )
            )
            (call $tk_adv)
            (br $plp)
          )
        )
        (local.set $path_sym (call $sym_intern (global.get $PAR_IMP_BUF) (local.get $pos)))
      )
    )
    (local.set $alias_sym (i32.const 0))
    (if (call $tk_eat (i32.const 20)) ;; 'as'
      (then
        (if (call $is_any_name (call $tk_k))
          (then (local.set $alias_sym (call $tk_v)) (call $tk_adv))
          (else (call $parse_err)))
      )
    )
    (call $ast_new (i32.const 5) (local.get $path_sym) (local.get $alias_sym) (i32.const 0) (i32.const 0))
  )

  ;; 'type Name [<params>|(params)] [is Kind]: [case] Ctor{fields} ...' -> D_TYPE (2)
  (func $p_type (param $init_flags i32) (result i32)
    (local $name i32)
    (local $params i32)
    (local $flags i32)
    (local $c_head i32)
    (local $c_tail i32)
    (local $cid i32)
    (local $cname i32)
    (local $fields i32)
    (local $ctor i32)

    (call $tk_adv) ;; 'type'/'data'/'enum'/'struct'
    (local.set $flags (local.get $init_flags))
    (if (call $is_any_name (call $tk_k))
      (then (local.set $name (call $tk_v)) (call $tk_adv))
      (else (call $parse_err) (return (i32.const 0))))

    (local.set $params (i32.const 0))
    (if (call $tk_eat (i32.const 65)) ;; '<'
      (then (local.set $params (call $p_params_ex (i32.const 67) (i32.const 0))))
      (else
        (if (call $tk_eat (i32.const 52)) ;; '<-' (angle '<' + erased '-' glued)
          (then (local.set $params (call $p_params_ex (i32.const 67) (i32.const 1))))
          (else
            (if (call $tk_eat (i32.const 40)) ;; '('
              (then (local.set $params (call $p_params (i32.const 41)))))
          )
        )
      )
    )

    ;; Optional 'is Data' / 'is Type' / 'is Kind(...)'
    (if (call $cur_is_kw_is)
      (then
        (call $tk_adv)
        (if (call $tk_eat (i32.const 31)) ;; Data
          (then (local.set $flags (i32.or (local.get $flags) (i32.const 1))))
          (else (drop (call $p_expr (i32.const 0)))))
      )
    )

    (call $tk_expect (i32.const 46)) ;; ':'
    (local.set $c_head (i32.const 0))
    (local.set $c_tail (i32.const 0))
    (local.set $cid (i32.const 0))

    (if (i32.eq (call $tk_k) (i32.const 1)) ;; TK_NL
      (then
        (call $skip_nl)
        ;; Also allow ctors when INDENT was already consumed inside multiline type params <...>
        (if (i32.or (call $tk_eat (i32.const 2)) ;; TK_INDENT
              (i32.and (call $is_any_name (call $tk_k))
                (i32.or (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 42))
                        (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 40)))))
          (then
            (block $cdone
              (loop $clp
                (call $skip_nl)
                (br_if $cdone (global.get $p_err))
                (br_if $cdone (i32.eq (call $tk_k) (i32.const 3))) ;; TK_DEDENT
                (br_if $cdone (i32.eqz (call $tk_k)))
                (drop (call $tk_eat (i32.const 13))) ;; optional 'case'
                (if (call $is_any_name (call $tk_k))
                  (then (local.set $cname (call $tk_v)) (call $tk_adv))
                  (else (call $parse_err) (br $cdone)))
                (local.set $fields (i32.const 0))
                (if (call $tk_eat (i32.const 42)) ;; '{'
                  (then (local.set $fields (call $p_params (i32.const 43))))
                  (else
                    (if (call $tk_eat (i32.const 40)) ;; '('
                      (then (local.set $fields (call $p_params (i32.const 41)))))
                  )
                )
                (local.set $ctor (call $ast_new (i32.const 3) (local.get $cname) (local.get $cid) (local.get $fields) (local.get $name)))
                (local.set $cid (i32.add (local.get $cid) (i32.const 1)))
                (if (i32.eqz (local.get $c_head))
                  (then (local.set $c_head (local.get $ctor)))
                  (else (call $ast_set_next (local.get $c_tail) (local.get $ctor))))
                (local.set $c_tail (local.get $ctor))
                (br $clp)
              )
            )
            (drop (call $tk_eat (i32.const 3))) ;; TK_DEDENT
          )
        )
      )
      (else
        ;; Inline single constructor (if not EOF)
        (if (i32.and (i32.ne (call $tk_k) (i32.const 0)) (i32.ne (call $tk_k) (i32.const 3)))
          (then
            (drop (call $tk_eat (i32.const 13)))
            (if (call $is_any_name (call $tk_k))
              (then
                (local.set $cname (call $tk_v))
                (call $tk_adv)
                (local.set $fields (i32.const 0))
                (if (call $tk_eat (i32.const 42))
                  (then (local.set $fields (call $p_params (i32.const 43)))))
                (local.set $c_head (call $ast_new (i32.const 3) (local.get $cname) (i32.const 0) (local.get $fields) (local.get $name)))
              )
            )
          )
        )
      )
    )
    (call $ast_new (i32.const 2) (local.get $name) (local.get $params) (local.get $c_head) (local.get $flags))
  )

  ;; '[@unsafe] def Name[?](params) [-> RetTy]: body' -> D_DEF (1)
  (func $p_def (param $is_unsafe i32) (result i32)
    (local $name i32)
    (local $params i32)
    (local $ret_ty i32)
    (local $body i32)

    (call $tk_adv) ;; 'def'
    (if (call $is_any_name (call $tk_k))
      (then (local.set $name (call $tk_v)) (call $tk_adv))
      (else (call $parse_err) (return (i32.const 0))))
    ;; Optional '?' suffix (shorthand for @unsafe)
    (if (call $tk_eat (i32.const 77))
      (then (local.set $is_unsafe (i32.const 1))))
    (local.set $params (i32.const 0))
    (if (call $tk_eat (i32.const 40)) ;; '('
      (then (local.set $params (call $p_params (i32.const 41)))))
    (local.set $ret_ty (i32.const 0))
    ;; Allow multiline '->' on indented next line (e.g. def f()\n  -> Ret:)
    (if (i32.and (i32.eq (call $tk_k) (i32.const 1))
          (i32.and
            (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 2))
            (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 2))) (i32.const 50))))
      (then
        (call $tk_adv) ;; NL
        (call $tk_adv) ;; INDENT
        (call $tk_adv) ;; '->'
        (local.set $ret_ty (call $p_expr (i32.const 0)))
        (call $tk_expect (i32.const 46)) ;; ':'
        (call $skip_nl)
        ;; Body is at same indent level as '->' or further indented
        (local.set $body (call $p_block (i32.const 1)))
        (call $skip_nl)
        (drop (call $tk_eat (i32.const 3))) ;; DEDENT
        (if (local.get $is_unsafe)
          (then (local.set $body (call $ast_new (i32.const 37) (local.get $body) (i32.const 0) (i32.const 0) (i32.const 0)))))
        (return (call $ast_new (i32.const 1) (local.get $name) (local.get $params) (local.get $ret_ty) (local.get $body)))
      )
    )
    (if (call $tk_eat (i32.const 50)) ;; '->'
      (then
        (call $skip_nl)
        (if (call $tk_eat (i32.const 2)) ;; multiline return type indented
          (then
            (local.set $ret_ty (call $p_expr (i32.const 0)))
            (call $skip_nl)
            (drop (call $tk_eat (i32.const 3)))
          )
          (else
            (local.set $ret_ty (call $p_expr (i32.const 0)))
          )
        )
      )
    )
    (call $tk_expect (i32.const 46)) ;; ':'

    ;; Check for foreign FFI def body: NL INDENT import "..." ... DEDENT
    (if (i32.and (i32.eq (call $tk_k) (i32.const 1))
          (i32.and
            (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 1))) (i32.const 2))
            (i32.eq (call $tk_k_at (i32.add (global.get $p_pos) (i32.const 2))) (i32.const 19))))
      (then
        (call $tk_adv) ;; NL
        (call $tk_adv) ;; INDENT
        (block $fdone
          (loop $flp
            (call $skip_nl)
            (br_if $fdone (i32.eq (call $tk_k) (i32.const 3)))
            (br_if $fdone (i32.eqz (call $tk_k)))
            (drop (call $p_import))
            (br $flp)
          )
        )
        (drop (call $tk_eat (i32.const 3))) ;; DEDENT
        (local.set $body (call $ast_new (i32.const 36) (i32.const 0) (i32.const 0) (i32.const 0) (i32.const 0)))
      )
      (else
        (local.set $body (call $p_suite))
        ;; Clean up trailing DEDENT if multiline return type <...> consumed the INDENT
        (call $skip_nl)
        (drop (call $tk_eat (i32.const 3)))
      )
    )
    (if (local.get $is_unsafe)
      (then (local.set $body (call $ast_new (i32.const 37) (local.get $body) (i32.const 0) (i32.const 0) (i32.const 0)))))
    (call $ast_new (i32.const 1) (local.get $name) (local.get $params) (local.get $ret_ty) (local.get $body))
  )

  ;; 'law Name: [for/exs clauses] body' -> D_DEF (1)
  (func $p_law (result i32)
    (local $name i32)
    (local $p_head i32)
    (local $p_tail i32)
    (local $pm i32)
    (local $body i32)
    (local $exs_cnt i32)

    (call $tk_adv) ;; 'law'
    (if (call $is_any_name (call $tk_k))
      (then (local.set $name (call $tk_v)) (call $tk_adv))
      (else (call $parse_err) (return (i32.const 0))))
    (call $tk_expect (i32.const 46)) ;; ':'
    (local.set $p_head (i32.const 0))
    (local.set $p_tail (i32.const 0))
    (local.set $body (i32.const 0))
    (local.set $exs_cnt (i32.const 0))

    (if (i32.eq (call $tk_k) (i32.const 1)) ;; TK_NL
      (then
        (call $skip_nl)
        (if (call $tk_eat (i32.const 2)) ;; TK_INDENT
          (then
            (block $ldone
              (loop $llp
                (call $skip_nl)
                (br_if $ldone (global.get $p_err))
                (br_if $ldone (i32.eq (call $tk_k) (i32.const 3))) ;; DEDENT
                (br_if $ldone (i32.eqz (call $tk_k)))
                (if (call $cur_is_kw_for)
                  (then
                    (call $tk_adv)
                    (local.set $pm (call $p_param (i32.const 0)))
                    (if (i32.eqz (local.get $p_head))
                      (then (local.set $p_head (local.get $pm)))
                      (else (call $ast_set_next (local.get $p_tail) (local.get $pm))))
                    (local.set $p_tail (local.get $pm))
                    (if (call $cur_is_kw_where)
                      (then
                        (call $tk_adv)
                        (drop (call $p_expr (i32.const 0)))
                      )
                    )
                    (br $llp)
                  )
                )
                (if (call $cur_is_kw_exs)
                  (then
                    ;; Collect `exs y: T` clauses to wrap around the final claim as nested E_ALL
                    (call $tk_adv)
                    (local.set $pm (call $p_param (i32.const 0)))
                    (if (call $cur_is_kw_where)
                      (then
                        (call $tk_adv)
                        (drop (call $p_expr (i32.const 0)))))
                    (if (i32.lt_u (local.get $exs_cnt) (i32.const 64))
                      (then
                        (i32.store (i32.add (global.get $PAR_FORK_P) (i32.shl (local.get $exs_cnt) (i32.const 2))) (local.get $pm))
                        (local.set $exs_cnt (i32.add (local.get $exs_cnt) (i32.const 1)))))
                    (br $llp)))
                (local.set $body (call $p_block (i32.const 1)))
                (br $ldone)
              )
            )
            ;; Wrap collected `exs` params around $body from innermost to outermost
            (block $ex_done
              (loop $ex_lp
                (br_if $ex_done (i32.eqz (local.get $exs_cnt)))
                (local.set $exs_cnt (i32.sub (local.get $exs_cnt) (i32.const 1)))
                (local.set $pm (i32.load (i32.add (global.get $PAR_FORK_P) (i32.shl (local.get $exs_cnt) (i32.const 2)))))
                (local.set $body (call $ast_new (i32.const 26) (local.get $pm) (local.get $body) (i32.const 1) (i32.const 0)))
                (br $ex_lp)
              )
            )
            (call $skip_nl)
            (drop (call $tk_eat (i32.const 3))) ;; DEDENT
          )
        )
      )
      (else
        (local.set $body (call $p_expr (i32.const 0)))
      )
    )
    (call $ast_new (i32.const 1) (local.get $name) (local.get $p_head) (local.get $body) (i32.const 0))
  )

  ;; Main parser entry: parses $TOK_BASE[0..$tok_cnt) into AST pool.
  ;; Returns head decl_id of top-level linked list (or 0 with $set_err on error).
  (func $parse (result i32)
    (local $head i32)
    (local $tail i32)
    (local $decl i32)
    (local $k i32)

    (global.set $p_pos (i32.const 0))
    (global.set $p_err (i32.const 0))
    (global.set $p_in_lmat (i32.const 0))
    (global.set $p_fork_sp (i32.const 0))
    (local.set $head (i32.const 0))
    (local.set $tail (i32.const 0))

    (block $done
      (loop $lp
        (call $skip_nl)
        ;; Skip stray DEDENTs at top level
        (block $sd
          (loop $sl
            (br_if $sd (i32.ne (call $tk_k) (i32.const 3)))
            (call $tk_adv)
            (call $skip_nl)
            (br $sl)
          )
        )
        (local.set $k (call $tk_k))
        (br_if $done (i32.eqz (local.get $k))) ;; TK_EOF

        (local.set $decl (i32.const 0))
        (if (i32.eq (local.get $k) (i32.const 19)) ;; import
          (then (local.set $decl (call $p_import)))
          (else
            (if (i32.eq (local.get $k) (i32.const 11)) ;; type
              (then (local.set $decl (call $p_type (i32.const 0))))
              (else
                (if (i32.eq (local.get $k) (i32.const 10)) ;; def
                  (then (local.set $decl (call $p_def (i32.const 0))))
                  (else
                    (if (i32.eq (local.get $k) (i32.const 74)) ;; @unsafe def/type
                      (then
                        (call $tk_adv) ;; '@'
                        (if (call $is_any_name (call $tk_k)) (then (call $tk_adv))) ;; 'unsafe'
                        (call $skip_nl)
                        (if (i32.eq (call $tk_k) (i32.const 10))
                          (then (local.set $decl (call $p_def (i32.const 1))))
                          (else
                            (if (i32.eq (call $tk_k) (i32.const 11))
                              (then (local.set $decl (call $p_type (i32.const 2))))
                              (else (call $parse_err)))
                          )
                        )
                      )
                      (else
                        (if (call $cur_is_kw_law)
                          (then (local.set $decl (call $p_law)))
                          (else
                            (if (call $cur_is_type_alias)
                              (then (local.set $decl (call $p_type (i32.const 1))))
                              (else
                                (if (i32.eq (local.get $k) (i32.const 25)) ;; assert
                                  (then
                                    (call $tk_adv)
                                    (drop (call $p_expr (i32.const 0)))
                                  )
                                  (else
                                    (call $parse_err)
                                    (return (i32.const 0))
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
              )
            )
          )
        )

        (if (global.get $p_err) (then (return (i32.const 0))))
        (if (local.get $decl)
          (then
            (if (i32.eqz (local.get $head))
              (then (local.set $head (local.get $decl)))
              (else (call $ast_set_next (local.get $tail) (local.get $decl))))
            (local.set $tail (local.get $decl))
          )
        )
        (br $lp)
      )
    )
    (local.get $head)
  )
