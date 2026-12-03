;; ============================================================================
;; main.wat — Compiler Entry Point (lex -> parse -> check -> lower -> opt -> emit)
;; Part of selfhost/bend_wat (concatenated inside a single (module ...))
;; ============================================================================

  (func $compile (export "compile") (param $src_ptr i32) (param $src_len i32) (param $opt_lvl i32) (result i32)
    (local $decls i32)
    ;; 1. Lex
    (if (i32.eqz (call $lex (local.get $src_ptr) (local.get $src_len)))
      (then (return (i32.const 0))))
    (if (i32.ne (global.get $err_len) (i32.const 0))
      (then (return (i32.const 0))))

    ;; 2. Parse
    (local.set $decls (call $parse))
    (if (i32.or (i32.eqz (local.get $decls)) (i32.ne (global.get $err_len) (i32.const 0)))
      (then (return (i32.const 0))))

    ;; 3. Check
    (if (i32.eqz (call $check (local.get $decls)))
      (then (return (i32.const 0))))
    (if (i32.ne (global.get $err_len) (i32.const 0))
      (then (return (i32.const 0))))

    ;; 4. Lower AST -> flat IR
    (if (i32.eqz (call $lower (local.get $decls)))
      (then (return (i32.const 0))))
    (if (i32.ne (global.get $err_len) (i32.const 0))
      (then (return (i32.const 0))))

    ;; 5. Optional IR optimization (-O2)
    (if (i32.ge_u (local.get $opt_lvl) (i32.const 2))
      (then
        (if (i32.eqz (call $opt (local.get $opt_lvl)))
          (then (return (i32.const 0))))))

    ;; 6. Emit Wasm binary into $OUT_BASE
    (call $emit_wasm (local.get $opt_lvl))
  )
