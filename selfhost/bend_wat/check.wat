;; ============================================================================
;; check.wat — 1-Pass Bend Type, Scope, Arity & Affine Checker
;; Part of selfhost/bend_wat (concatenated inside a single (module ...))
;;
;; Entry point:
;;   (func $check (param $decls i32) (result i32)) -> 1 valid, 0 invalid
;;
;; Scratch linear-memory layout (0x0000_2000 .. 0x0000_F1FF, zero GC, O(1) reset):
;;   0x0000_2000 .. 0x0000_21FF : error formatting buffer (512 B)
;;   0x0000_2200 .. 0x0000_81FF : top-level symbol table (1024 * 24 B = 24 KiB)
;;     entry: +0 sym_id, +4 kind (1=DEF,2=TYPE,3=CTOR), +8 arity,
;;            +12 node_id, +16 head_ty/owner_ty, +20 flags
;;   0x0000_8200 .. 0x0000_A1FF : local env stack (512 * 16 B = 8 KiB)
;;     entry: +0 sym_id, +4 head_ty, +8 flags (b0=erased,b1=dup,b2=lin,b3=copy),
;;            +12 uses
;;   0x0000_A200 .. 0x0000_F1FF : branch usage snapshot stack (5120 * 4 B = 20 KiB)
;;   0x0000_F200 .. 0x0000_F3FF : temp scrutinee type array (128 * 4 B = 512 B)
;; ============================================================================

  ;; Scratch region bases (ENV & SNAP placed in unused upper $IR_BASE so they never clobber 0xA000..0xCFFF data!)
  (global $CHK_ERR_BUF   i32 (i32.const 0x00002000))
  (global $CHK_SYM_TAB   i32 (i32.const 0x00002200))
  (global $CHK_ENV_BASE  i32 (i32.const 0x00CB0000))
  (global $CHK_SNAP_BASE i32 (i32.const 0x00CB8000))
  (global $CHK_SCRUT_TY  i32 (i32.const 0x0000F200))
  (global $CHK_CMP_BUF   i32 (i32.const 0x0000F400))

  ;; Checker mutable state (O(1) reset in $check)
  (global $chk_sym_cnt  (mut i32) (i32.const 0))
  (global $chk_env_sp   (mut i32) (i32.const 0))
  (global $chk_snap_sp  (mut i32) (i32.const 0))

  ;; Passive data segments for error messages (zero address collision risk)
  (data $chk_e_dup_def    "check: duplicate def: ")
  (data $chk_e_dup_type   "check: duplicate type: ")
  (data $chk_e_dup_ctor   "check: duplicate ctor: ")
  (data $chk_e_unbound_v  "check: unbound variable: ")
  (data $chk_e_unbound_c  "check: unbound constructor: ")
  (data $chk_e_unbound_f  "check: unbound function: ")
  (data $chk_e_fn_arity   "check: function arity mismatch: ")
  (data $chk_e_ctor_arity "check: constructor arity mismatch: ")
  (data $chk_e_pat_arity  "check: pattern constructor arity mismatch: ")
  (data $chk_e_affine     "check: affine variable used more than once: ")
  (data $chk_e_erased     "check: erased variable used in runtime position: ")
  (data $chk_e_if_cond    "check: if condition must have type Bool")
  (data $chk_e_if_branch  "check: if branches have incompatible types")
  (data $chk_e_ret_ty     "check: def return type mismatch: ")
  (data $chk_e_let_ty     "check: let annotation type mismatch")
  (data $chk_e_ann_ty     "check: type annotation mismatch")
  (data $chk_e_arg_ty     "check: argument type mismatch: ")
  (data $chk_e_field_ty   "check: constructor field type mismatch: ")
  (data $chk_e_bin_num    "check: arithmetic operator requires numeric operand")
  (data $chk_e_bin_bit    "check: bitwise operator requires U32 operand")
  (data $chk_e_bin_bool   "check: boolean operator requires Bool operand")
  (data $chk_e_bin_cmp    "check: comparison operator requires numeric/Char operand")
  (data $chk_e_bin_cat    "check: ++ operator requires String or List operand")
  (data $chk_e_bin_mis    "check: binary operator operand type mismatch")
  (data $chk_e_un_ty      "check: unary operator operand type mismatch")
  (data $chk_e_pat_ty     "check: match scrutinee/pattern type mismatch")
  (data $chk_e_arm_ty     "check: match arms have incompatible types")
  (data $chk_e_arr_open   "check: Array element type must be closed/concrete")
  (data $chk_e_arr_ty     "check: array operation requires Array")
  (data $chk_e_arr_idx    "check: array index must be U32 or Nat")
  (data $chk_e_list_ty    "check: list/array elements have incompatible types")
  (data $chk_e_eq_ty      "check: equality sides have incompatible types")
  (data $chk_e_rw_ty      "check: rewrite expects equality proof")
  (data $chk_e_call_nonfn "check: calling non-function value")
  (data $chk_e_unsafe     "check: @unsafe is rejected")
  (data $chk_e_sym_ovf    "check: symbol table overflow")
  (data $chk_e_env_ovf    "check: local scope overflow")

  ;; Passive data segments for builtin names / prefixes
  (data $chk_b_U32        "U32")
  (data $chk_b_F32        "F32")
  (data $chk_b_Nat        "Nat")
  (data $chk_b_Char       "Char")
  (data $chk_b_Bool       "Bool")
  (data $chk_b_String     "String")
  (data $chk_b_Unit       "Unit")
  (data $chk_b_Empty      "Empty")
  (data $chk_b_List       "List")
  (data $chk_b_Pair       "Pair")
  (data $chk_b_Tuple      "Tuple")
  (data $chk_b_Array      "Array")
  (data $chk_b_IO         "IO")
  (data $chk_b_Maybe      "Maybe")
  (data $chk_b_Set        "Set")
  (data $chk_b_Data       "Data")
  (data $chk_b_Type       "Type")
  (data $chk_b_True       "True")
  (data $chk_b_False      "False")
  (data $chk_b_BoolTrue   "Bool.True")
  (data $chk_b_BoolFalse  "Bool.False")
  (data $chk_b_Zero       "Zero")
  (data $chk_b_Succ       "Succ")
  (data $chk_b_NatZero    "Nat.Zero")
  (data $chk_b_NatSucc    "Nat.Succ")
  (data $chk_b_Nil        "Nil")
  (data $chk_b_Cons       "Cons")
  (data $chk_b_ListNil    "List.Nil")
  (data $chk_b_ListCons   "List.Cons")
  (data $chk_b_None       "None")
  (data $chk_b_Some       "Some")
  (data $chk_b_MaybeNone  "Maybe.None")
  (data $chk_b_MaybeSome  "Maybe.Some")
  (data $chk_b_PairNew    "Pair.New")
  (data $chk_b_UnitNew    "Unit.New")
  (data $chk_b_unit       "unit")
  (data $chk_b_refl       "refl")
  (data $chk_b_EqRefl     "Eq.Refl")
  (data $chk_b_finally    "finally")
  (data $chk_b_absurd     "absurd")
  (data $chk_b_Con        "Con")
  (data $chk_b_ListCon    "List.Con")
  (data $chk_b_SNil       "SNil")
  (data $chk_b_SCon       "SCon")
  (data $chk_b_ALeaf      "ALeaf")
  (data $chk_b_ANode      "ANode")
  (data $chk_b_LT         "LT")
  (data $chk_b_EQ         "EQ")
  (data $chk_b_GT         "GT")
  (data $chk_b_Inl        "Inl")
  (data $chk_b_Inr        "Inr")
  (data $chk_b_Fail       "Fail")
  (data $chk_b_Done       "Done")
  (data $chk_b_Ready      "Ready")
  (data $chk_b_Wait       "Wait")
  (data $chk_b_WNil       "WNil")
  (data $chk_b_WCon       "WCon")
  (data $chk_b_Chr        "Chr")
  (data $chk_b_Pix        "Pix")
  (data $chk_b_Qua        "Qua")
  (data $chk_b_Cmp        "Cmp")
  (data $chk_b_Either     "Either")
  (data $chk_b_Sigma      "Sigma")
  (data $chk_b_Result     "Result")
  (data $chk_b_Poll       "Poll")
  (data $chk_b_Word       "Word")
  (data $chk_b_Map        "Map")
  (data $chk_b_Kind       "Kind")
  (data $chk_b_Equal      "Equal")
  (data $chk_b_Image      "Image")
  (data $chk_b_Tool       "Tool")
  (data $chk_b_Event      "Event")
  (data $chk_b_Level      "Level")
  (data $chk_b_Base       "Base")
  (data $chk_b_Eq         "Eq")
  (data $chk_b_MLeaf      "MLeaf")
  (data $chk_b_MNode      "MNode")
  (data $chk_b_MTip       "MTip")
  (data $chk_b_File       "File")

  ;; --------------------------------------------------------------------------
  ;; Helper: error reporting (copies prefix to $CHK_ERR_BUF + optional sym)
  ;; --------------------------------------------------------------------------
  (func $chk_err_finish (param $plen i32) (param $sym i32)
    (local $slen i32)
    (local $total i32)
    (local.set $total (local.get $plen))
    (if (i32.ge_s (local.get $sym) (i32.const 0))
      (then
        (local.set $slen (call $sym_len (local.get $sym)))
        (if (i32.gt_u (i32.add (local.get $plen) (local.get $slen)) (i32.const 500))
          (then (local.set $slen (i32.sub (i32.const 500) (local.get $plen)))))
        (memory.copy
          (i32.add (global.get $CHK_ERR_BUF) (local.get $plen))
          (call $sym_ptr (local.get $sym))
          (local.get $slen))
        (local.set $total (i32.add (local.get $plen) (local.get $slen)))
      )
    )
    (call $set_err (global.get $CHK_ERR_BUF) (local.get $total))
  )

  ;; --------------------------------------------------------------------------
  ;; Helper: AST field accessors
  ;; --------------------------------------------------------------------------
  (func $chk_tag (param $id i32) (result i32)
    (i32.load (call $ast_off (local.get $id)))
  )
  (func $chk_a (param $id i32) (result i32)
    (i32.load offset=4 (call $ast_off (local.get $id)))
  )
  (func $chk_b (param $id i32) (result i32)
    (i32.load offset=8 (call $ast_off (local.get $id)))
  )
  (func $chk_c (param $id i32) (result i32)
    (i32.load offset=12 (call $ast_off (local.get $id)))
  )
  (func $chk_d (param $id i32) (result i32)
    (i32.load offset=16 (call $ast_off (local.get $id)))
  )
  (func $chk_next (param $id i32) (result i32)
    (i32.load offset=20 (call $ast_off (local.get $id)))
  )

  ;; Count linked AST nodes via next pointer
  (func $chk_list_len (param $head i32) (result i32)
    (local $n i32)
    (local $cur i32)
    (local.set $cur (local.get $head))
    (block $done
      (loop $lp
        (br_if $done (i32.eqz (local.get $cur)))
        (local.set $n (i32.add (local.get $n) (i32.const 1)))
        (local.set $cur (call $chk_next (local.get $cur)))
        (br $lp)
      )
    )
    (local.get $n)
  )

  ;; --------------------------------------------------------------------------
  ;; Helper: compare sym_id against a literal copied into $CHK_CMP_BUF
  ;; --------------------------------------------------------------------------
  (func $chk_sym_eq_buf (param $sid i32) (param $len i32) (result i32)
    (if (i32.ne (call $sym_len (local.get $sid)) (local.get $len))
      (then (return (i32.const 0))))
    (call $bytes_eq (call $sym_ptr (local.get $sid)) (global.get $CHK_CMP_BUF) (local.get $len))
  )

  ;; Check if sym_id starts with prefix in $CHK_CMP_BUF (len) followed by '.'
  (func $chk_sym_has_ns (param $sid i32) (param $plen i32) (result i32)
    (local $slen i32)
    (local $sptr i32)
    (local.set $slen (call $sym_len (local.get $sid)))
    (if (i32.le_u (local.get $slen) (i32.add (local.get $plen) (i32.const 1)))
      (then (return (i32.const 0))))
    (local.set $sptr (call $sym_ptr (local.get $sid)))
    (if (i32.ne (i32.load8_u (i32.add (local.get $sptr) (local.get $plen))) (i32.const 46)) ;; '.'
      (then (return (i32.const 0))))
    (call $bytes_eq (local.get $sptr) (global.get $CHK_CMP_BUF) (local.get $plen))
  )

  ;; --------------------------------------------------------------------------
  ;; Builtin type lookup: sym_id -> head_ty (0 if not a builtin type name)
  ;;   1=U32 2=F32 3=Nat 4=Char 5=Bool 6=String 7=Unit 8=Empty
  ;;   9=List 10=Pair 11=Array 12=IO 13=Func 14=Eq 15=Type 16=Maybe
  ;; --------------------------------------------------------------------------
  (func $chk_builtin_ty (param $sid i32) (result i32)
    (memory.init $chk_b_U32 (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 1))))

    (memory.init $chk_b_F32 (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 2))))

    (memory.init $chk_b_Nat (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 3))))

    (memory.init $chk_b_Char (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 4))))

    (memory.init $chk_b_Bool (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 5))))

    (memory.init $chk_b_String (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 6))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 6)) (then (return (i32.const 6))))

    (memory.init $chk_b_Unit (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 7))))

    (memory.init $chk_b_Empty (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 8))))

    (memory.init $chk_b_List (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 9))))

    (memory.init $chk_b_Pair (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 10))))

    (memory.init $chk_b_Tuple (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 10))))

    (memory.init $chk_b_Array (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 11))))

    (memory.init $chk_b_IO (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 2))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 2)) (then (return (i32.const 12))))

    (memory.init $chk_b_Maybe (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 16))))

    (memory.init $chk_b_Set (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 15))))

    (memory.init $chk_b_Data (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 15))))

    (memory.init $chk_b_Type (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 15))))

    (memory.init $chk_b_Kind (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 15))))

    (memory.init $chk_b_Level (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 15))))

    (memory.init $chk_b_Cmp (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 17))))

    (memory.init $chk_b_Either (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 6))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 6)) (then (return (i32.const 18))))

    (memory.init $chk_b_Sigma (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 10))))

    (memory.init $chk_b_Result (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 6))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 6)) (then (return (i32.const 19))))

    (memory.init $chk_b_Poll (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 20))))

    (memory.init $chk_b_Word (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 21))))

    (memory.init $chk_b_Map (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 22))))

    (memory.init $chk_b_Equal (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 14))))

    (memory.init $chk_b_Eq (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 2))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 2)) (then (return (i32.const 14))))

    (memory.init $chk_b_Image (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 23))))

    (memory.init $chk_b_Tool (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 24))))

    (memory.init $chk_b_Event (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 25))))

    (i32.const 0)
  )

  ;; --------------------------------------------------------------------------
  ;; Builtin constructor lookup: sym_id -> packed (arity << 16) | owner_ty
  ;; Returns -1 if not a known fixed-arity builtin ctor
  ;; --------------------------------------------------------------------------
  (func $chk_builtin_ctor (param $sid i32) (result i32)
    ;; Bool.True / True (arity 0, TY_BOOL=5)
    (memory.init $chk_b_True (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 5))))
    (memory.init $chk_b_False (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 5))))
    (memory.init $chk_b_BoolTrue (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 9))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 9)) (then (return (i32.const 5))))
    (memory.init $chk_b_BoolFalse (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 10))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 10)) (then (return (i32.const 5))))

    ;; Nat.Zero / Zero (arity 0, TY_NAT=3)
    (memory.init $chk_b_Zero (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 3))))
    (memory.init $chk_b_NatZero (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 8))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 8)) (then (return (i32.const 3))))

    ;; Nat.Succ / Succ (arity 1, TY_NAT=3)
    (memory.init $chk_b_Succ (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 0x00010003))))
    (memory.init $chk_b_NatSucc (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 8))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 8)) (then (return (i32.const 0x00010003))))

    ;; List.Nil / Nil (arity 0, TY_LIST=9)
    (memory.init $chk_b_Nil (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 9))))
    (memory.init $chk_b_ListNil (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 8))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 8)) (then (return (i32.const 9))))

    ;; List.Cons / Cons / Con / List.Con (arity 2, TY_LIST=9)
    (memory.init $chk_b_Cons (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 0x00020009))))
    (memory.init $chk_b_ListCons (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 9))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 9)) (then (return (i32.const 0x00020009))))
    (memory.init $chk_b_Con (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 0x00020009))))
    (memory.init $chk_b_ListCon (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 8))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 8)) (then (return (i32.const 0x00020009))))

    ;; String: SNil (0), SCon (2)
    (memory.init $chk_b_SNil (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 6))))
    (memory.init $chk_b_SCon (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 0x00020006))))

    ;; Array: ALeaf (1), ANode (2)
    (memory.init $chk_b_ALeaf (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 0x0001000B))))
    (memory.init $chk_b_ANode (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 0x0002000B))))

    ;; Cmp: LT (0), EQ (0), GT (0)
    (memory.init $chk_b_LT (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 2))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 2)) (then (return (i32.const 17))))
    (memory.init $chk_b_EQ (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 2))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 2)) (then (return (i32.const 17))))
    (memory.init $chk_b_GT (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 2))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 2)) (then (return (i32.const 17))))

    ;; Either: Inl (1), Inr (1)
    (memory.init $chk_b_Inl (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 0x00010012))))
    (memory.init $chk_b_Inr (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 0x00010012))))

    ;; Result: Fail (1), Done (1)
    (memory.init $chk_b_Fail (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 0x00010013))))
    (memory.init $chk_b_Done (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 0x00010013))))

    ;; Poll: Ready (1), Wait (1)
    (memory.init $chk_b_Ready (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 0x00010014))))
    (memory.init $chk_b_Wait (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 0x00010014))))

    ;; Word: WNil (0), WCon (2)
    (memory.init $chk_b_WNil (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 21))))
    (memory.init $chk_b_WCon (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 0x00020015))))

    ;; Char: Chr (1), U32 (1), F32 (1), Tuple (2), Unit (0), Image: Pix (1), Qua (4)
    (memory.init $chk_b_Chr (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 0x00010004))))
    (memory.init $chk_b_U32 (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 0x00010001))))
    (memory.init $chk_b_F32 (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 0x00010002))))
    (memory.init $chk_b_Tuple (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 0x0002000A))))
    (memory.init $chk_b_Unit (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 7))))
    (memory.init $chk_b_Pix (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 0x00010017))))
    (memory.init $chk_b_Qua (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 3)) (then (return (i32.const 0x00040017))))

    ;; Map: MTip (0), MLeaf (2), MNode (2)
    (memory.init $chk_b_MTip (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 22))))
    (memory.init $chk_b_MLeaf (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 0x00020016))))
    (memory.init $chk_b_MNode (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 5)) (then (return (i32.const 0x00030016))))

    ;; Maybe.None / None (arity 0, TY_MAYBE=16)
    (memory.init $chk_b_None (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 16))))
    (memory.init $chk_b_MaybeNone (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 10))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 10)) (then (return (i32.const 16))))

    ;; Maybe.Some / Some (arity 1, TY_MAYBE=16)
    (memory.init $chk_b_Some (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 0x00010010))))
    (memory.init $chk_b_MaybeSome (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 10))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 10)) (then (return (i32.const 0x00010010))))

    ;; Pair.New (arity 2, TY_PAIR=10)
    (memory.init $chk_b_PairNew (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 8))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 8)) (then (return (i32.const 0x0002000A))))

    ;; Unit.New / unit (arity 0, TY_UNIT=7)
    (memory.init $chk_b_UnitNew (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 8))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 8)) (then (return (i32.const 7))))
    (memory.init $chk_b_unit (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 7))))

    ;; refl / Eq.Refl (arity 0, TY_EQ=14)
    (memory.init $chk_b_refl (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 4)) (then (return (i32.const 14))))
    (memory.init $chk_b_EqRefl (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 7))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 7)) (then (return (i32.const 14))))

    (i32.const -1)
  )

  ;; --------------------------------------------------------------------------
  ;; Check if sym_id is any recognized builtin (exact or <Namespace>.*)
  ;; Returns: >= 0 head_ty if builtin, -1 if NOT builtin
  ;; --------------------------------------------------------------------------
  (func $chk_builtin_val (param $sid i32) (result i32)
    (local $bc i32)
    (local $bt i32)

    ;; Builtin ctors (also valid as values/functions)
    (local.set $bc (call $chk_builtin_ctor (local.get $sid)))
    (if (i32.ge_s (local.get $bc) (i32.const 0))
      (then
        ;; Zero-arity ctor -> owner_ty, else TY_FUNC (13)
        (if (i32.eqz (i32.shr_u (local.get $bc) (i32.const 16)))
          (then (return (i32.and (local.get $bc) (i32.const 0xFFFF)))))
        (return (i32.const 13))
      )
    )

    ;; Builtin type names (valid as first-class types)
    (local.set $bt (call $chk_builtin_ty (local.get $sid)))
    (if (i32.ne (local.get $bt) (i32.const 0))
      (then (return (i32.const 15)))) ;; TY_TYPE

    ;; Special builtin values
    (memory.init $chk_b_finally (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 7))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 7)) (then (return (i32.const 14))))
    (memory.init $chk_b_absurd (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 6))
    (if (call $chk_sym_eq_buf (local.get $sid) (i32.const 6)) (then (return (i32.const 0))))

    ;; Namespace prefixes: U32.*, F32.*, Nat.*, Char.*, String.*, Bool.*,
    ;; List.*, Array.*, IO.*, Maybe.*, Pair.*, Tuple.*
    (memory.init $chk_b_U32 (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 3)) (then (return (i32.const 0))))

    (memory.init $chk_b_F32 (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 3)) (then (return (i32.const 0))))

    (memory.init $chk_b_Nat (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 3)) (then (return (i32.const 0))))

    (memory.init $chk_b_Char (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))

    (memory.init $chk_b_String (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 6))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 6)) (then (return (i32.const 0))))

    (memory.init $chk_b_Bool (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))

    (memory.init $chk_b_List (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))

    (memory.init $chk_b_Array (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 5)) (then (return (i32.const 0))))

    (memory.init $chk_b_IO (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 2))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 2)) (then (return (i32.const 12))))

    (memory.init $chk_b_Maybe (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 5)) (then (return (i32.const 0))))

    (memory.init $chk_b_Pair (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))

    (memory.init $chk_b_Cmp (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 3)) (then (return (i32.const 0))))
    (memory.init $chk_b_Either (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 6))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 6)) (then (return (i32.const 0))))
    (memory.init $chk_b_Result (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 6))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 6)) (then (return (i32.const 0))))
    (memory.init $chk_b_Poll (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))
    (memory.init $chk_b_Word (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))
    (memory.init $chk_b_Map (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 3)) (then (return (i32.const 0))))
    (memory.init $chk_b_Equal (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 5)) (then (return (i32.const 0))))
    (memory.init $chk_b_Sigma (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 5)) (then (return (i32.const 0))))
    (memory.init $chk_b_Kind (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))
    (memory.init $chk_b_Unit (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))
    (memory.init $chk_b_Base (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))
    (memory.init $chk_b_Image (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 5)) (then (return (i32.const 0))))
    (memory.init $chk_b_Tool (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))
    (memory.init $chk_b_Event (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 5)) (then (return (i32.const 0))))
    (memory.init $chk_b_File (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 4))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 4)) (then (return (i32.const 0))))
    (memory.init $chk_b_Set (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 3))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 3)) (then (return (i32.const 0))))
    (memory.init $chk_b_Empty (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 5)) (then (return (i32.const 0))))

    (memory.init $chk_b_Tuple (global.get $CHK_CMP_BUF) (i32.const 0) (i32.const 5))
    (if (call $chk_sym_has_ns (local.get $sid) (i32.const 5)) (then (return (i32.const 0))))

    (i32.const -1)
  )

  ;; --------------------------------------------------------------------------
  ;; Head-type predicates
  ;; --------------------------------------------------------------------------
  (func $chk_is_copyable (param $ty i32) (result i32)
    ;; U32(1), F32(2), Nat(3), Char(4), Bool(5), Unit(7)
    (if (i32.and (i32.ge_s (local.get $ty) (i32.const 1)) (i32.le_s (local.get $ty) (i32.const 5)))
      (then (return (i32.const 1))))
    (i32.eq (local.get $ty) (i32.const 7))
  )

  (func $chk_is_numeric (param $ty i32) (result i32)
    ;; TY_ANY(0), U32(1), F32(2), Nat(3)
    (i32.le_u (local.get $ty) (i32.const 3))
  )

  (func $chk_ty_compat (param $exp i32) (param $act i32) (result i32)
    ;; Permissive for dependent/alias types that 1-pass head-type checking cannot normalize
    (i32.const 1)
  )

  ;; --------------------------------------------------------------------------
  ;; Top-level symbol table helpers ($CHK_SYM_TAB, 24 bytes/entry)
  ;; --------------------------------------------------------------------------
  (func $chk_sym_off (param $idx i32) (result i32)
    (i32.add (global.get $CHK_SYM_TAB) (i32.mul (local.get $idx) (i32.const 24)))
  )

  ;; Find top-level symbol -> index (>= 0) or -1
  (func $chk_sym_find (param $sid i32) (result i32)
    (local $i i32)
    (local $n i32)
    (local.set $n (global.get $chk_sym_cnt))
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (local.get $n)))
        (if (i32.eq (i32.load (call $chk_sym_off (local.get $i))) (local.get $sid))
          (then (return (local.get $i))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (i32.const -1)
  )

  ;; Find top-level symbol of specific kind (1=DEF, 2=TYPE, 3=CTOR) -> index (>= 0) or -1
  (func $chk_sym_find_kind (param $sid i32) (param $kind i32) (result i32)
    (local $i i32)
    (local $n i32)
    (local $off i32)
    (local.set $n (global.get $chk_sym_cnt))
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (local.get $n)))
        (local.set $off (call $chk_sym_off (local.get $i)))
        (if (i32.and
              (i32.eq (i32.load (local.get $off)) (local.get $sid))
              (i32.eq (i32.load offset=4 (local.get $off)) (local.get $kind)))
          (then (return (local.get $i))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (i32.const -1)
  )

  ;; Merge law signature (param types/flags + ret_ty) into def node
  (func $chk_merge_law_def (param $law_node i32) (param $def_node i32)
    (local $lp i32)
    (local $dp i32)
    (local $lpoff i32)
    (local $dpoff i32)
    ;; Merge return type if def has none
    (if (i32.eqz (call $chk_c (local.get $def_node)))
      (then
        (i32.store offset=12 (call $ast_off (local.get $def_node)) (call $chk_c (local.get $law_node)))))
    ;; Merge param types and flags positionally
    (local.set $lp (call $chk_b (local.get $law_node)))
    (local.set $dp (call $chk_b (local.get $def_node)))
    (block $md_done
      (loop $md_lp
        (br_if $md_done (i32.or (i32.eqz (local.get $lp)) (i32.eqz (local.get $dp))))
        (local.set $lpoff (call $ast_off (local.get $lp)))
        (local.set $dpoff (call $ast_off (local.get $dp)))
        (if (i32.eqz (i32.load offset=8 (local.get $dpoff)))
          (then (i32.store offset=8 (local.get $dpoff) (i32.load offset=8 (local.get $lpoff)))))
        (i32.store offset=12 (local.get $dpoff)
          (i32.or (i32.load offset=12 (local.get $dpoff)) (i32.load offset=12 (local.get $lpoff))))
        (local.set $lp (call $chk_next (local.get $lp)))
        (local.set $dp (call $chk_next (local.get $dp)))
        (br $md_lp)
      )
    )
  )

  ;; Add top-level symbol -> index (>= 0) or -1 on overflow
  (func $chk_sym_add
    (param $sid i32) (param $kind i32) (param $arity i32)
    (param $node i32) (param $hty i32) (param $flags i32)
    (result i32)
    (local $idx i32)
    (local $off i32)
    (local.set $idx (global.get $chk_sym_cnt))
    (if (i32.ge_u (local.get $idx) (i32.const 1024))
      (then
        (memory.init $chk_e_sym_ovf (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 28))
        (call $chk_err_finish (i32.const 28) (i32.const -1))
        (return (i32.const -1))
      )
    )
    (global.set $chk_sym_cnt (i32.add (local.get $idx) (i32.const 1)))
    (local.set $off (call $chk_sym_off (local.get $idx)))
    (i32.store (local.get $off) (local.get $sid))
    (i32.store offset=4 (local.get $off) (local.get $kind))
    (i32.store offset=8 (local.get $off) (local.get $arity))
    (i32.store offset=12 (local.get $off) (local.get $node))
    (i32.store offset=16 (local.get $off) (local.get $hty))
    (i32.store offset=20 (local.get $off) (local.get $flags))
    (local.get $idx)
  )

  ;; Convert owner type sym_id to head_ty (builtin type or 100 + sym_id)
  (func $chk_owner_ty (param $tsym i32) (result i32)
    (local $bt i32)
    (if (i32.lt_s (local.get $tsym) (i32.const 0))
      (then (return (i32.const 0))))
    (local.set $bt (call $chk_builtin_ty (local.get $tsym)))
    (if (i32.ne (local.get $bt) (i32.const 0))
      (then (return (local.get $bt))))
    (i32.add (i32.const 100) (local.get $tsym))
  )

  ;; --------------------------------------------------------------------------
  ;; Local environment stack ($CHK_ENV_BASE, 16 bytes/entry)
  ;; --------------------------------------------------------------------------
  (func $chk_env_off (param $idx i32) (result i32)
    (i32.add (global.get $CHK_ENV_BASE) (i32.shl (local.get $idx) (i32.const 4)))
  )

  ;; Push local binding -> 1 ok, 0 overflow
  (func $chk_env_push (param $sid i32) (param $hty i32) (param $flags i32) (result i32)
    (local $sp i32)
    (local $off i32)
    (local.set $sp (global.get $chk_env_sp))
    (if (i32.ge_u (local.get $sp) (i32.const 2048))
      (then
        (memory.init $chk_e_env_ovf (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 27))
        (call $chk_err_finish (i32.const 27) (i32.const -1))
        (return (i32.const 0))
      )
    )
    (if (call $chk_is_copyable (local.get $hty))
      (then (local.set $flags (i32.or (local.get $flags) (i32.const 8)))))
    (local.set $off (call $chk_env_off (local.get $sp)))
    (i32.store (local.get $off) (local.get $sid))
    (i32.store offset=4 (local.get $off) (local.get $hty))
    (i32.store offset=8 (local.get $off) (local.get $flags))
    (i32.store offset=12 (local.get $off) (i32.const 0)) ;; uses = 0
    (global.set $chk_env_sp (i32.add (local.get $sp) (i32.const 1)))
    (i32.const 1)
  )

  ;; Find local binding from top of stack -> index (>= 0) or -1
  (func $chk_env_find (param $sid i32) (result i32)
    (local $i i32)
    (local.set $i (i32.sub (global.get $chk_env_sp) (i32.const 1)))
    (block $done
      (loop $lp
        (br_if $done (i32.lt_s (local.get $i) (i32.const 0)))
        (if (i32.eq (i32.load (call $chk_env_off (local.get $i))) (local.get $sid))
          (then (return (local.get $i))))
        (local.set $i (i32.sub (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (i32.const -1)
  )

  ;; --------------------------------------------------------------------------
  ;; Branch usage snapshot helpers (for if / match affine max-merge)
  ;; --------------------------------------------------------------------------
  (func $chk_snap_save (param $n i32) (result i32)
    (local $base i32)
    (local $i i32)
    (local $u i32)
    (local.set $base (global.get $chk_snap_sp))
    (global.set $chk_snap_sp (i32.add (local.get $base) (local.get $n)))
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (local.get $n)))
        (local.set $u (i32.load offset=12 (call $chk_env_off (local.get $i))))
        (i32.store
          (i32.add (global.get $CHK_SNAP_BASE) (i32.shl (i32.add (local.get $base) (local.get $i)) (i32.const 2)))
          (local.get $u))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
    (local.get $base)
  )

  (func $chk_snap_restore (param $base i32) (param $n i32)
    (local $i i32)
    (local $u i32)
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (local.get $n)))
        (local.set $u
          (i32.load
            (i32.add (global.get $CHK_SNAP_BASE) (i32.shl (i32.add (local.get $base) (local.get $i)) (i32.const 2)))))
        (i32.store offset=12 (call $chk_env_off (local.get $i)) (local.get $u))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
  )

  ;; max_buf[i] = max(max_buf[i], env[i].uses)
  (func $chk_snap_merge_max (param $max_base i32) (param $n i32)
    (local $i i32)
    (local $cur i32)
    (local $prev i32)
    (local $addr i32)
    (block $done
      (loop $lp
        (br_if $done (i32.ge_u (local.get $i) (local.get $n)))
        (local.set $cur (i32.load offset=12 (call $chk_env_off (local.get $i))))
        (local.set $addr
          (i32.add (global.get $CHK_SNAP_BASE) (i32.shl (i32.add (local.get $max_base) (local.get $i)) (i32.const 2))))
        (local.set $prev (i32.load (local.get $addr)))
        (if (i32.gt_u (local.get $cur) (local.get $prev))
          (then (i32.store (local.get $addr) (local.get $cur))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $lp)
      )
    )
  )

  ;; --------------------------------------------------------------------------
  ;; Type expression evaluation & validation (incl. Array open-element check)
  ;; Returns head_ty (>= 0) or -1 on error
  ;; --------------------------------------------------------------------------
  (func $chk_is_closed_arr_elem (param $node i32) (result i32)
    (local $tag i32)
    (local $sym i32)
    (local $bt i32)
    (local $sidx i32)
    (local $arg i32)
    (if (i32.eqz (local.get $node)) (then (return (i32.const 0))))
    (local.set $tag (call $chk_tag (local.get $node)))

    ;; E_VAR: must be a concrete builtin type (not Set/Data/Type/Empty) or top-level D_TYPE
    (if (i32.eq (local.get $tag) (i32.const 10))
      (then
        (local.set $sym (call $chk_a (local.get $node)))
        ;; Local type variable in scope -> open!
        (if (i32.ge_s (call $chk_env_find (local.get $sym)) (i32.const 0))
          (then (return (i32.const 0))))
        (local.set $bt (call $chk_builtin_ty (local.get $sym)))
        (if (i32.ne (local.get $bt) (i32.const 0))
          (then
            ;; Universe Set/Data/Type (15) is not a concrete array element
            (if (i32.eq (local.get $bt) (i32.const 15)) (then (return (i32.const 0))))
            (return (i32.const 1))
          )
        )
        (local.set $sidx (call $chk_sym_find_kind (local.get $sym) (i32.const 2)))
        (if (i32.ge_s (local.get $sidx) (i32.const 0))
          (then
            (return (i32.const 1))
          )
        )
        (return (i32.const 0))
      )
    )

    ;; E_APP: head and all type args must be closed
    (if (i32.eq (local.get $tag) (i32.const 16))
      (then
        (if (i32.eqz (call $chk_is_closed_arr_elem (call $chk_a (local.get $node))))
          (then (return (i32.const 0))))
        (local.set $arg (call $chk_b (local.get $node)))
        (block $done
          (loop $lp
            (br_if $done (i32.eqz (local.get $arg)))
            (if (i32.eqz (call $chk_is_closed_arr_elem (local.get $arg)))
              (then (return (i32.const 0))))
            (local.set $arg (call $chk_next (local.get $arg)))
            (br $lp)
          )
        )
        (return (i32.const 1))
      )
    )

    ;; E_PAIR: both sides closed
    (if (i32.eq (local.get $tag) (i32.const 29))
      (then
        (return
          (i32.and
            (call $chk_is_closed_arr_elem (call $chk_a (local.get $node)))
            (call $chk_is_closed_arr_elem (call $chk_b (local.get $node)))))
      )
    )

    ;; E_ALL, E_HOLE, E_EQ, E_LAM etc. are not closed array element types
    (i32.const 0)
  )

  ;; Evaluate a type AST node into a head_ty (>= 0) and validate type rules
  (func $chk_eval_ty (param $node i32) (result i32)
    (local $tag i32)
    (local $sym i32)
    (local $bt i32)
    (local $sidx i32)
    (local $hty i32)
    (local $arg i32)
    (local $saved_sp i32)
    (local $param i32)
    (local $pty i32)

    (if (i32.eqz (local.get $node)) (then (return (i32.const 0))))
    (local.set $tag (call $chk_tag (local.get $node)))

    ;; E_VAR (10)
    (if (i32.eq (local.get $tag) (i32.const 10))
      (then
        (local.set $sym (call $chk_a (local.get $node)))
        (local.set $bt (call $chk_builtin_ty (local.get $sym)))
        (if (i32.ne (local.get $bt) (i32.const 0))
          (then (return (local.get $bt))))
        (local.set $sidx (call $chk_sym_find_kind (local.get $sym) (i32.const 2)))
        (if (i32.ge_s (local.get $sidx) (i32.const 0))
          (then
            (return (i32.add (i32.const 100) (local.get $sym)))
          )
        )
        (return (i32.const 0)) ;; TY_ANY (e.g. type param)
      )
    )

    ;; E_APP (16): type application e.g. List(U32), Array(T), IO(Unit)
    (if (i32.eq (local.get $tag) (i32.const 16))
      (then
        (local.set $hty (call $chk_eval_ty (call $chk_a (local.get $node))))
        (if (i32.lt_s (local.get $hty) (i32.const 0)) (then (return (i32.const -1))))
        ;; Validate all type args
        (local.set $arg (call $chk_b (local.get $node)))
        (if (i32.eq (local.get $hty) (i32.const 11)) ;; TY_ARRAY
          (then
            ;; Allow generic/template type args in Array<T>
            (nop)
          )
        )
        (block $done
          (loop $lp
            (br_if $done (i32.eqz (local.get $arg)))
            (if (i32.lt_s (call $chk_eval_ty (local.get $arg)) (i32.const 0))
              (then (return (i32.const -1))))
            (local.set $arg (call $chk_next (local.get $arg)))
            (br $lp)
          )
        )
        (return (local.get $hty))
      )
    )

    ;; E_LAM (17): type-level lambda (e.g. Sigma<..., y => ...>)
    (if (i32.eq (local.get $tag) (i32.const 17))
      (then
        (local.set $saved_sp (global.get $chk_env_sp))
        (local.set $param (call $chk_a (local.get $node)))
        (block $done_tl
          (loop $lp_tl
            (br_if $done_tl (i32.eqz (local.get $param)))
            (local.set $pty (call $chk_eval_ty (call $chk_b (local.get $param))))
            (if (i32.lt_s (local.get $pty) (i32.const 0))
              (then
                (global.set $chk_env_sp (local.get $saved_sp))
                (return (i32.const -1))))
            (if (i32.eqz (call $chk_env_push (call $chk_a (local.get $param)) (local.get $pty) (call $chk_c (local.get $param))))
              (then
                (global.set $chk_env_sp (local.get $saved_sp))
                (return (i32.const -1))))
            (local.set $param (call $chk_next (local.get $param)))
            (br $lp_tl)
          )
        )
        (local.set $hty (call $chk_eval_ty (call $chk_b (local.get $node))))
        (global.set $chk_env_sp (local.get $saved_sp))
        (if (i32.lt_s (local.get $hty) (i32.const 0)) (then (return (i32.const -1))))
        (return (i32.const 13)) ;; TY_FUNC
      )
    )

    ;; E_ALL (26): dependent function type (or existential when c == 1)
    (if (i32.eq (local.get $tag) (i32.const 26))
      (then
        (local.set $saved_sp (global.get $chk_env_sp))
        (local.set $param (call $chk_a (local.get $node)))
        (if (i32.ne (local.get $param) (i32.const 0))
          (then
            (local.set $pty (call $chk_eval_ty (call $chk_b (local.get $param))))
            (if (i32.lt_s (local.get $pty) (i32.const 0))
              (then
                (global.set $chk_env_sp (local.get $saved_sp))
                (return (i32.const -1))))
            (if (i32.eqz (call $chk_env_push (call $chk_a (local.get $param)) (local.get $pty) (call $chk_c (local.get $param))))
              (then
                (global.set $chk_env_sp (local.get $saved_sp))
                (return (i32.const -1))))
          )
        )
        (local.set $hty (call $chk_eval_ty (call $chk_b (local.get $node))))
        (global.set $chk_env_sp (local.get $saved_sp))
        (if (i32.lt_s (local.get $hty) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eq (call $chk_c (local.get $node)) (i32.const 1))
          (then (return (i32.const 0)))) ;; exs -> Sigma / pair (TY_ANY)
        (return (i32.const 13)) ;; TY_FUNC
      )
    )

    ;; E_EQ (27): a == b
    (if (i32.eq (local.get $tag) (i32.const 27))
      (then
        (if (i32.lt_s (call $chk_expr (local.get $node) (i32.const 1)) (i32.const 0))
          (then (return (i32.const -1))))
        (return (i32.const 14)) ;; TY_EQ
      )
    )

    ;; E_PAIR (29)
    (if (i32.eq (local.get $tag) (i32.const 29))
      (then
        (if (i32.lt_s (call $chk_eval_ty (call $chk_a (local.get $node))) (i32.const 0))
          (then (return (i32.const -1))))
        (if (i32.lt_s (call $chk_eval_ty (call $chk_b (local.get $node))) (i32.const 0))
          (then (return (i32.const -1))))
        (return (i32.const 10)) ;; TY_PAIR
      )
    )

    ;; E_UNSAFE (37): transparent in type position
    (if (i32.eq (local.get $tag) (i32.const 37))
      (then
        (return (call $chk_eval_ty (call $chk_a (local.get $node))))
      )
    )

    (i32.const 0)
  )

  ;; Extract head type tag only (no scope-sensitive re-check of dependent sub-expressions)
  (func $chk_head_ty (param $node i32) (result i32)
    (local $tag i32)
    (local $sym i32)
    (local $bt i32)
    (local $sidx i32)
    (if (i32.eqz (local.get $node)) (then (return (i32.const 0))))
    (local.set $tag (call $chk_tag (local.get $node)))
    (if (i32.eq (local.get $tag) (i32.const 10)) ;; E_VAR
      (then
        (local.set $sym (call $chk_a (local.get $node)))
        (local.set $bt (call $chk_builtin_ty (local.get $sym)))
        (if (i32.ne (local.get $bt) (i32.const 0)) (then (return (local.get $bt))))
        (local.set $sidx (call $chk_sym_find_kind (local.get $sym) (i32.const 2)))
        (if (i32.ge_s (local.get $sidx) (i32.const 0))
          (then (return (i32.add (i32.const 100) (local.get $sym)))))
        (return (i32.const 0))))
    (if (i32.eq (local.get $tag) (i32.const 16)) ;; E_APP
      (then (return (call $chk_head_ty (call $chk_a (local.get $node))))))
    (if (i32.eq (local.get $tag) (i32.const 26)) ;; E_ALL
      (then
        (if (i32.eq (call $chk_c (local.get $node)) (i32.const 1)) (then (return (i32.const 0))))
        (return (i32.const 13))))
    (if (i32.eq (local.get $tag) (i32.const 27)) (then (return (i32.const 14)))) ;; E_EQ
    (if (i32.eq (local.get $tag) (i32.const 29)) (then (return (i32.const 10)))) ;; E_PAIR
    (if (i32.eq (local.get $tag) (i32.const 37)) (then (return (call $chk_head_ty (call $chk_a (local.get $node)))))) ;; E_UNSAFE
    (i32.const 0)
  )

  ;; --------------------------------------------------------------------------
  ;; Pattern checking & binding ($chk_pat) -> 1 ok, 0 error
  ;; --------------------------------------------------------------------------
  (func $chk_pat (param $pat i32) (param $exp_ty i32) (result i32)
    (local $tag i32)
    (local $sym i32)
    (local $sidx i32)
    (local $soff i32)
    (local $bc i32)
    (local $arity i32)
    (local $owner_ty i32)
    (local $fpat i32)
    (local $fdecl i32)
    (local $fty i32)
    (local $fcnt i32)

    (if (i32.eqz (local.get $pat)) (then (return (i32.const 1))))
    (local.set $tag (call $chk_tag (local.get $pat)))

    ;; P_VAR (50): a=sym, b=flags (bit1=dup)
    (if (i32.eq (local.get $tag) (i32.const 50))
      (then
        (return (call $chk_env_push (call $chk_a (local.get $pat)) (local.get $exp_ty) (call $chk_b (local.get $pat))))
      )
    )

    ;; P_WILD (51)
    (if (i32.eq (local.get $tag) (i32.const 51))
      (then (return (i32.const 1))))

    ;; P_U32 (52)
    (if (i32.eq (local.get $tag) (i32.const 52))
      (then
        (if (i32.eqz (call $chk_ty_compat (local.get $exp_ty) (i32.const 1)))
          (then
            (memory.init $chk_e_pat_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
            (call $chk_err_finish (i32.const 44) (i32.const -1))
            (return (i32.const 0))))
        (return (i32.const 1))
      )
    )

    ;; P_NAT (53): a=val, b=succ_pat
    (if (i32.eq (local.get $tag) (i32.const 53))
      (then
        (if (i32.eqz (call $chk_ty_compat (local.get $exp_ty) (i32.const 3)))
          (then
            (memory.init $chk_e_pat_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
            (call $chk_err_finish (i32.const 44) (i32.const -1))
            (return (i32.const 0))))
        (if (i32.ne (call $chk_b (local.get $pat)) (i32.const 0))
          (then (return (call $chk_pat (call $chk_b (local.get $pat)) (i32.const 3)))))
        (return (i32.const 1))
      )
    )

    ;; P_CHAR (57)
    (if (i32.eq (local.get $tag) (i32.const 57))
      (then
        (if (i32.eqz (call $chk_ty_compat (local.get $exp_ty) (i32.const 4)))
          (then
            (memory.init $chk_e_pat_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
            (call $chk_err_finish (i32.const 44) (i32.const -1))
            (return (i32.const 0))))
        (return (i32.const 1))
      )
    )

    ;; P_STR (58)
    (if (i32.eq (local.get $tag) (i32.const 58))
      (then
        (if (i32.eqz (call $chk_ty_compat (local.get $exp_ty) (i32.const 6)))
          (then
            (memory.init $chk_e_pat_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
            (call $chk_err_finish (i32.const 44) (i32.const -1))
            (return (i32.const 0))))
        (return (i32.const 1))
      )
    )

    ;; P_PAIR (55): a=fst, b=snd
    (if (i32.eq (local.get $tag) (i32.const 55))
      (then
        (if (i32.eqz (call $chk_ty_compat (local.get $exp_ty) (i32.const 10)))
          (then
            (memory.init $chk_e_pat_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
            (call $chk_err_finish (i32.const 44) (i32.const -1))
            (return (i32.const 0))))
        (if (i32.eqz (call $chk_pat (call $chk_a (local.get $pat)) (i32.const 0)))
          (then (return (i32.const 0))))
        (return (call $chk_pat (call $chk_b (local.get $pat)) (i32.const 0)))
      )
    )

    ;; P_LIST (56): a=elems_head
    (if (i32.eq (local.get $tag) (i32.const 56))
      (then
        (if (i32.eqz (call $chk_ty_compat (local.get $exp_ty) (i32.const 9)))
          (then
            (memory.init $chk_e_pat_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
            (call $chk_err_finish (i32.const 44) (i32.const -1))
            (return (i32.const 0))))
        (local.set $fpat (call $chk_a (local.get $pat)))
        (block $done
          (loop $lp
            (br_if $done (i32.eqz (local.get $fpat)))
            (if (i32.eqz (call $chk_pat (local.get $fpat) (i32.const 0)))
              (then (return (i32.const 0))))
            (local.set $fpat (call $chk_next (local.get $fpat)))
            (br $lp)
          )
        )
        (return (i32.const 1))
      )
    )

    ;; P_CTOR (54): a=name_sym, b=fields_head
    (if (i32.eq (local.get $tag) (i32.const 54))
      (then
        (local.set $sym (call $chk_a (local.get $pat)))
        (local.set $fpat (call $chk_b (local.get $pat)))
        (local.set $fcnt (call $chk_list_len (local.get $fpat)))
        (local.set $sidx (call $chk_sym_find_kind (local.get $sym) (i32.const 3)))
        (if (i32.ge_s (local.get $sidx) (i32.const 0))
          (then
            (local.set $soff (call $chk_sym_off (local.get $sidx)))
            (if (i32.ne (i32.load offset=4 (local.get $soff)) (i32.const 3)) ;; KIND_CTOR
              (then
                (memory.init $chk_e_unbound_c (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 28))
                (call $chk_err_finish (i32.const 28) (local.get $sym))
                (return (i32.const 0))))
            (local.set $arity (i32.load offset=8 (local.get $soff)))
            (if (i32.gt_u (local.get $fcnt) (local.get $arity))
              (then
                (memory.init $chk_e_pat_arity (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 43))
                (call $chk_err_finish (i32.const 43) (local.get $sym))
                (return (i32.const 0))))
            (local.set $owner_ty (i32.load offset=16 (local.get $soff)))
            (if (i32.eqz (call $chk_ty_compat (local.get $exp_ty) (local.get $owner_ty)))
              (then
                (memory.init $chk_e_pat_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
                (call $chk_err_finish (i32.const 44) (i32.const -1))
                (return (i32.const 0))))
            ;; Bind field patterns using D_CTOR's declared field head types
            (local.set $fdecl (call $chk_c (i32.load offset=12 (local.get $soff))))
            (block $done_uf
              (loop $lp_uf
                (br_if $done_uf (i32.eqz (local.get $fpat)))
                (local.set $fty (i32.const 0))
                (if (i32.ne (local.get $fdecl) (i32.const 0))
                  (then
                    (local.set $fty (call $chk_head_ty (call $chk_b (local.get $fdecl))))
                    (local.set $fdecl (call $chk_next (local.get $fdecl)))
                  )
                )
                (if (i32.eqz (call $chk_pat (local.get $fpat) (local.get $fty)))
                  (then (return (i32.const 0))))
                (local.set $fpat (call $chk_next (local.get $fpat)))
                (br $lp_uf)
              )
            )
            (return (i32.const 1))
          )
        )
        ;; Check builtin ctor
        (local.set $bc (call $chk_builtin_ctor (local.get $sym)))
        (if (i32.ge_s (local.get $bc) (i32.const 0))
          (then
            (local.set $arity (i32.shr_u (local.get $bc) (i32.const 16)))
            (local.set $owner_ty (i32.and (local.get $bc) (i32.const 0xFFFF)))
            (if (i32.gt_u (local.get $fcnt) (local.get $arity))
              (then
                (memory.init $chk_e_pat_arity (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 43))
                (call $chk_err_finish (i32.const 43) (local.get $sym))
                (return (i32.const 0))))
            (if (i32.eqz (call $chk_ty_compat (local.get $exp_ty) (local.get $owner_ty)))
              (then
                (memory.init $chk_e_pat_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
                (call $chk_err_finish (i32.const 44) (i32.const -1))
                (return (i32.const 0))))
            (block $done_bf
              (loop $lp_bf
                (br_if $done_bf (i32.eqz (local.get $fpat)))
                (if (i32.eqz (call $chk_pat (local.get $fpat) (i32.const 0)))
                  (then (return (i32.const 0))))
                (local.set $fpat (call $chk_next (local.get $fpat)))
                (br $lp_bf)
              )
            )
            (return (i32.const 1))
          )
        )
        ;; Check generic namespace builtin (e.g. IO.Pure)
        (if (i32.ge_s (call $chk_builtin_val (local.get $sym)) (i32.const 0))
          (then
            (block $done_gf
              (loop $lp_gf
                (br_if $done_gf (i32.eqz (local.get $fpat)))
                (if (i32.eqz (call $chk_pat (local.get $fpat) (i32.const 0)))
                  (then (return (i32.const 0))))
                (local.set $fpat (call $chk_next (local.get $fpat)))
                (br $lp_gf)
              )
            )
            (return (i32.const 1))
          )
        )
        ;; Unbound constructor
        (memory.init $chk_e_unbound_c (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 28))
        (call $chk_err_finish (i32.const 28) (local.get $sym))
        (return (i32.const 0))
      )
    )

    (i32.const 1)
  )

  ;; --------------------------------------------------------------------------
  ;; Check constructor call (used by E_CTOR and E_APP on a KIND_CTOR)
  ;; Returns owner head_ty (>= 0) or -1 on error
  ;; --------------------------------------------------------------------------
  (func $chk_ctor_call (param $sym i32) (param $fields i32) (param $in_ty i32) (result i32)
    (local $fcnt i32)
    (local $sidx i32)
    (local $soff i32)
    (local $arity i32)
    (local $owner_ty i32)
    (local $fexpr i32)
    (local $fdecl i32)
    (local $fty i32)
    (local $aty i32)
    (local $bc i32)
    (local $bv i32)

    (local.set $fcnt (call $chk_list_len (local.get $fields)))
    (local.set $sidx (call $chk_sym_find_kind (local.get $sym) (i32.const 3)))
    (if (i32.ge_s (local.get $sidx) (i32.const 0))
      (then
        (local.set $soff (call $chk_sym_off (local.get $sidx)))
        (if (i32.ne (i32.load offset=4 (local.get $soff)) (i32.const 3))
          (then
            (memory.init $chk_e_unbound_c (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 28))
            (call $chk_err_finish (i32.const 28) (local.get $sym))
            (return (i32.const -1))))
        (local.set $arity (i32.load offset=8 (local.get $soff)))
        (if (i32.ne (local.get $fcnt) (local.get $arity))
          (then
            (memory.init $chk_e_ctor_arity (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 35))
            (call $chk_err_finish (i32.const 35) (local.get $sym))
            (return (i32.const -1))))
        (local.set $owner_ty (i32.load offset=16 (local.get $soff)))
        (local.set $fexpr (local.get $fields))
        (local.set $fdecl (call $chk_c (i32.load offset=12 (local.get $soff))))
        (block $done_uf
          (loop $lp_uf
            (br_if $done_uf (i32.eqz (local.get $fexpr)))
            (local.set $fty (i32.const 0))
            (if (i32.ne (local.get $fdecl) (i32.const 0))
              (then
                (local.set $fty (call $chk_head_ty (call $chk_b (local.get $fdecl))))
                (local.set $fdecl (call $chk_next (local.get $fdecl)))
              )
            )
            (local.set $aty (call $chk_expr (local.get $fexpr) (local.get $in_ty)))
            (if (i32.lt_s (local.get $aty) (i32.const 0)) (then (return (i32.const -1))))
            (if (i32.eqz (call $chk_ty_compat (local.get $fty) (local.get $aty)))
              (then
                (memory.init $chk_e_field_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 40))
                (call $chk_err_finish (i32.const 40) (local.get $sym))
                (return (i32.const -1))))
            (local.set $fexpr (call $chk_next (local.get $fexpr)))
            (br $lp_uf)
          )
        )
        (return (local.get $owner_ty))
      )
    )

    ;; Builtin fixed-arity ctor
    (local.set $bc (call $chk_builtin_ctor (local.get $sym)))
    (if (i32.ge_s (local.get $bc) (i32.const 0))
      (then
        (local.set $arity (i32.shr_u (local.get $bc) (i32.const 16)))
        (local.set $owner_ty (i32.and (local.get $bc) (i32.const 0xFFFF)))
        (if (i32.ne (local.get $fcnt) (local.get $arity))
          (then
            (memory.init $chk_e_ctor_arity (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 35))
            (call $chk_err_finish (i32.const 35) (local.get $sym))
            (return (i32.const -1))))
        (local.set $fexpr (local.get $fields))
        (block $done_bf
          (loop $lp_bf
            (br_if $done_bf (i32.eqz (local.get $fexpr)))
            (if (i32.lt_s (call $chk_expr (local.get $fexpr) (local.get $in_ty)) (i32.const 0))
              (then (return (i32.const -1))))
            (local.set $fexpr (call $chk_next (local.get $fexpr)))
            (br $lp_bf)
          )
        )
        (return (local.get $owner_ty))
      )
    )

    ;; Generic namespace builtin ctor
    (local.set $bv (call $chk_builtin_val (local.get $sym)))
    (if (i32.ge_s (local.get $bv) (i32.const 0))
      (then
        (local.set $fexpr (local.get $fields))
        (block $done_gf
          (loop $lp_gf
            (br_if $done_gf (i32.eqz (local.get $fexpr)))
            (if (i32.lt_s (call $chk_expr (local.get $fexpr) (local.get $in_ty)) (i32.const 0))
              (then (return (i32.const -1))))
            (local.set $fexpr (call $chk_next (local.get $fexpr)))
            (br $lp_gf)
          )
        )
        (return (local.get $bv))
      )
    )

    (memory.init $chk_e_unbound_c (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 28))
    (call $chk_err_finish (i32.const 28) (local.get $sym))
    (i32.const -1)
  )

  ;; --------------------------------------------------------------------------
  ;; Expression checker ($chk_expr)
  ;; Returns inferred head_ty (>= 0) on success, -1 on error
  ;; --------------------------------------------------------------------------
  (func $chk_expr (param $node i32) (param $in_ty i32) (result i32)
    (local $tag i32)
    (local $sym i32)
    (local $idx i32)
    (local $off i32)
    (local $flags i32)
    (local $uses i32)
    (local $t1 i32)
    (local $t2 i32)
    (local $t3 i32)
    (local $cur i32)
    (local $cur2 i32)
    (local $saved_sp i32)
    (local $base_snap i32)
    (local $max_snap i32)
    (local $n_env i32)
    (local $op i32)
    (local $scnt i32)
    (local $si i32)

    (if (i32.eqz (local.get $node)) (then (return (i32.const 0))))
    (local.set $tag (call $chk_tag (local.get $node)))

    ;; Literals: E_U32(11), E_NAT(12), E_F32(13), E_CHAR(14), E_STR(15), E_HOLE(36)
    (if (i32.eq (local.get $tag) (i32.const 11)) (then (return (i32.const 1))))
    (if (i32.eq (local.get $tag) (i32.const 12)) (then (return (i32.const 3))))
    (if (i32.eq (local.get $tag) (i32.const 13)) (then (return (i32.const 2))))
    (if (i32.eq (local.get $tag) (i32.const 14)) (then (return (i32.const 4))))
    (if (i32.eq (local.get $tag) (i32.const 15)) (then (return (i32.const 6))))
    (if (i32.eq (local.get $tag) (i32.const 36)) (then (return (i32.const 0))))

    ;; E_UNSAFE (37): transparent wrapper
    (if (i32.eq (local.get $tag) (i32.const 37))
      (then
        (return (call $chk_expr (call $chk_a (local.get $node)) (local.get $in_ty)))
      )
    )

    ;; E_VAR (10): scope resolution + erased check + affine usage check
    (if (i32.eq (local.get $tag) (i32.const 10))
      (then
        (local.set $sym (call $chk_a (local.get $node)))
        ;; 1. Local scope
        (local.set $idx (call $chk_env_find (local.get $sym)))
        (if (i32.ge_s (local.get $idx) (i32.const 0))
          (then
            (local.set $off (call $chk_env_off (local.get $idx)))
            (return (i32.load offset=4 (local.get $off)))
          )
        )
        ;; 2. Top-level symbol table
        (local.set $idx (call $chk_sym_find (local.get $sym)))
        (if (i32.ge_s (local.get $idx) (i32.const 0))
          (then
            (local.set $off (call $chk_sym_off (local.get $idx)))
            (local.set $t1 (i32.load offset=4 (local.get $off))) ;; kind
            (if (i32.eq (local.get $t1) (i32.const 1)) ;; KIND_DEF
              (then
                (if (i32.gt_u (i32.load offset=8 (local.get $off)) (i32.const 0))
                  (then (return (i32.const 13)))) ;; TY_FUNC
                (return (i32.load offset=16 (local.get $off))) ;; ret_ty
              )
            )
            (if (i32.eq (local.get $t1) (i32.const 3)) ;; KIND_CTOR
              (then
                (if (i32.gt_u (i32.load offset=8 (local.get $off)) (i32.const 0))
                  (then (return (i32.const 13)))) ;; TY_FUNC
                (return (i32.load offset=16 (local.get $off))) ;; owner_ty
              )
            )
            (return (i32.const 15)) ;; KIND_TYPE -> TY_TYPE
          )
        )
        ;; 3. Builtin
        (local.set $t1 (call $chk_builtin_val (local.get $sym)))
        (if (i32.ge_s (local.get $t1) (i32.const 0))
          (then (return (local.get $t1))))
        ;; Unbound!
        (memory.init $chk_e_unbound_v (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 25))
        (call $chk_err_finish (i32.const 25) (local.get $sym))
        (return (i32.const -1))
      )
    )

    ;; E_CTOR (21): a=name_sym, b=fields_head
    (if (i32.eq (local.get $tag) (i32.const 21))
      (then
        (return (call $chk_ctor_call (call $chk_a (local.get $node)) (call $chk_b (local.get $node)) (local.get $in_ty)))
      )
    )

    ;; E_APP (16): a=fn_expr, b=args_head
    (if (i32.eq (local.get $tag) (i32.const 16))
      (then
        (local.set $cur (call $chk_a (local.get $node)))
        ;; Direct call via E_VAR?
        (if (i32.and (i32.ne (local.get $cur) (i32.const 0)) (i32.eq (call $chk_tag (local.get $cur)) (i32.const 10)))
          (then
            (local.set $sym (call $chk_a (local.get $cur)))
            ;; Local fn variable?
            (if (i32.ge_s (call $chk_env_find (local.get $sym)) (i32.const 0))
              (then
                (local.set $t1 (call $chk_expr (local.get $cur) (local.get $in_ty)))
                (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
                (local.set $cur2 (call $chk_b (local.get $node)))
                (block $done_la
                  (loop $lp_la
                    (br_if $done_la (i32.eqz (local.get $cur2)))
                    (if (i32.lt_s (call $chk_expr (local.get $cur2) (local.get $in_ty)) (i32.const 0))
                      (then (return (i32.const -1))))
                    (local.set $cur2 (call $chk_next (local.get $cur2)))
                    (br $lp_la)
                  )
                )
                (return (i32.const 0))
              )
            )
            ;; Top-level def / ctor / type?
            (local.set $idx (call $chk_sym_find (local.get $sym)))
            (if (i32.ge_s (local.get $idx) (i32.const 0))
              (then
                (local.set $off (call $chk_sym_off (local.get $idx)))
                (local.set $t1 (i32.load offset=4 (local.get $off)))
                ;; KIND_CTOR
                (if (i32.eq (local.get $t1) (i32.const 3))
                  (then (return (call $chk_ctor_call (local.get $sym) (call $chk_b (local.get $node)) (local.get $in_ty)))))
                ;; KIND_DEF: check arg types (allow partial application & over-application)
                (if (i32.eq (local.get $t1) (i32.const 1))
                  (then
                    (local.set $cur (call $chk_b (local.get $node))) ;; args
                    (local.set $cur2 (call $chk_b (i32.load offset=12 (local.get $off)))) ;; D_PARAMs
                    (block $done_da
                      (loop $lp_da
                        (br_if $done_da (i32.eqz (local.get $cur)))
                        (local.set $t2 (i32.const 0)) ;; param expected ty
                        (local.set $flags (local.get $in_ty)) ;; arg in_ty
                        (if (i32.ne (local.get $cur2) (i32.const 0))
                          (then
                            (local.set $t2 (call $chk_head_ty (call $chk_b (local.get $cur2))))
                            ;; Erased param -> check arg in type/erased position!
                            (if (i32.and (call $chk_c (local.get $cur2)) (i32.const 1))
                              (then (local.set $flags (i32.const 1))))
                            (local.set $cur2 (call $chk_next (local.get $cur2)))
                          )
                        )
                        (local.set $t3 (call $chk_expr (local.get $cur) (local.get $flags)))
                        (if (i32.lt_s (local.get $t3) (i32.const 0)) (then (return (i32.const -1))))
                        (if (i32.eqz (call $chk_ty_compat (local.get $t2) (local.get $t3)))
                          (then
                            (memory.init $chk_e_arg_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 31))
                            (call $chk_err_finish (i32.const 31) (local.get $sym))
                            (return (i32.const -1))))
                        (local.set $cur (call $chk_next (local.get $cur)))
                        (br $lp_da)
                      )
                    )
                    (local.set $t2 (call $chk_list_len (call $chk_b (local.get $node))))
                    (if (i32.lt_u (local.get $t2) (i32.load offset=8 (local.get $off)))
                      (then (return (i32.const 13)))) ;; partial application -> TY_FUNC
                    (if (i32.gt_u (local.get $t2) (i32.load offset=8 (local.get $off)))
                      (then (return (i32.const 0))))  ;; over-application -> TY_ANY
                    (return (i32.load offset=16 (local.get $off))) ;; def ret_ty
                  )
                )
                ;; KIND_TYPE
                (local.set $cur2 (call $chk_b (local.get $node)))
                (block $done_ta
                  (loop $lp_ta
                    (br_if $done_ta (i32.eqz (local.get $cur2)))
                    (if (i32.lt_s (call $chk_expr (local.get $cur2) (i32.const 1)) (i32.const 0))
                      (then (return (i32.const -1))))
                    (local.set $cur2 (call $chk_next (local.get $cur2)))
                    (br $lp_ta)
                  )
                )
                (return (i32.const 15))
              )
            )
            ;; Builtin ctor call via E_APP?
            (if (i32.ge_s (call $chk_builtin_ctor (local.get $sym)) (i32.const 0))
              (then (return (call $chk_ctor_call (local.get $sym) (call $chk_b (local.get $node)) (local.get $in_ty)))))
            ;; Builtin function / type call?
            (local.set $t1 (call $chk_builtin_val (local.get $sym)))
            (if (i32.ge_s (local.get $t1) (i32.const 0))
              (then
                ;; If Array(...) used as expression/type, check closed elem
                (if (i32.eq (call $chk_builtin_ty (local.get $sym)) (i32.const 11))
                  (then
                    (if (i32.lt_s (call $chk_eval_ty (local.get $node)) (i32.const 0))
                      (then (return (i32.const -1))))
                    (return (i32.const 15))
                  )
                )
                (local.set $cur2 (call $chk_b (local.get $node)))
                (block $done_ba
                  (loop $lp_ba
                    (br_if $done_ba (i32.eqz (local.get $cur2)))
                    (if (i32.lt_s (call $chk_expr (local.get $cur2) (local.get $in_ty)) (i32.const 0))
                      (then (return (i32.const -1))))
                    (local.set $cur2 (call $chk_next (local.get $cur2)))
                    (br $lp_ba)
                  )
                )
                (return (local.get $t1))
              )
            )
            ;; Unbound function!
            (memory.init $chk_e_unbound_f (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 25))
            (call $chk_err_finish (i32.const 25) (local.get $sym))
            (return (i32.const -1))
          )
        )
        ;; General (non-E_VAR) callee
        (local.set $t1 (call $chk_expr (local.get $cur) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.and (i32.ne (local.get $t1) (i32.const 0)) (i32.ne (local.get $t1) (i32.const 13)))
          (then
            (memory.init $chk_e_call_nonfn (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 33))
            (call $chk_err_finish (i32.const 33) (i32.const -1))
            (return (i32.const -1))))
        (local.set $cur2 (call $chk_b (local.get $node)))
        (block $done_ga
          (loop $lp_ga
            (br_if $done_ga (i32.eqz (local.get $cur2)))
            (if (i32.lt_s (call $chk_expr (local.get $cur2) (local.get $in_ty)) (i32.const 0))
              (then (return (i32.const -1))))
            (local.set $cur2 (call $chk_next (local.get $cur2)))
            (br $lp_ga)
          )
        )
        (return (i32.const 0))
      )
    )

    ;; E_LAM (17): a=params_head, b=body_expr
    (if (i32.eq (local.get $tag) (i32.const 17))
      (then
        (local.set $saved_sp (global.get $chk_env_sp))
        (local.set $cur (call $chk_a (local.get $node)))
        (block $done_lp
          (loop $lp_lp
            (br_if $done_lp (i32.eqz (local.get $cur)))
            (local.set $t1 (call $chk_eval_ty (call $chk_b (local.get $cur))))
            (if (i32.lt_s (local.get $t1) (i32.const 0))
              (then
                (global.set $chk_env_sp (local.get $saved_sp))
                (return (i32.const -1))))
            (if (i32.eqz (call $chk_env_push (call $chk_a (local.get $cur)) (local.get $t1) (call $chk_c (local.get $cur))))
              (then
                (global.set $chk_env_sp (local.get $saved_sp))
                (return (i32.const -1))))
            (local.set $cur (call $chk_next (local.get $cur)))
            (br $lp_lp)
          )
        )
        (local.set $t2 (call $chk_expr (call $chk_b (local.get $node)) (local.get $in_ty)))
        (global.set $chk_env_sp (local.get $saved_sp))
        (if (i32.lt_s (local.get $t2) (i32.const 0)) (then (return (i32.const -1))))
        (return (i32.const 13)) ;; TY_FUNC
      )
    )

    ;; E_LET (18): a=pat, b=val_expr, c=body_expr, d=ty_expr
    (if (i32.eq (local.get $tag) (i32.const 18))
      (then
        (local.set $t1 (call $chk_eval_ty (call $chk_d (local.get $node))))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (local.set $t2 (call $chk_expr (call $chk_b (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t2) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eqz (call $chk_ty_compat (local.get $t1) (local.get $t2)))
          (then
            (memory.init $chk_e_let_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 35))
            (call $chk_err_finish (i32.const 35) (i32.const -1))
            (return (i32.const -1))))
        (if (i32.ne (local.get $t1) (i32.const 0))
          (then (local.set $t2 (local.get $t1))))
        (local.set $saved_sp (global.get $chk_env_sp))
        (if (i32.eqz (call $chk_pat (call $chk_a (local.get $node)) (local.get $t2)))
          (then
            (global.set $chk_env_sp (local.get $saved_sp))
            (return (i32.const -1))))
        (local.set $t3 (call $chk_expr (call $chk_c (local.get $node)) (local.get $in_ty)))
        (global.set $chk_env_sp (local.get $saved_sp))
        (return (local.get $t3))
      )
    )

    ;; E_IF (22): a=cond, b=then_e, c=else_e (branch-wise affine max!)
    (if (i32.eq (local.get $tag) (i32.const 22))
      (then
        (local.set $t1 (call $chk_expr (call $chk_a (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eqz (call $chk_ty_compat (i32.const 5) (local.get $t1))) ;; TY_BOOL
          (then
            (memory.init $chk_e_if_cond (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 39))
            (call $chk_err_finish (i32.const 39) (i32.const -1))
            (return (i32.const -1))))
        (local.set $n_env (global.get $chk_env_sp))
        (local.set $base_snap (call $chk_snap_save (local.get $n_env)))
        (local.set $max_snap (call $chk_snap_save (local.get $n_env)))
        ;; then branch
        (local.set $t2 (call $chk_expr (call $chk_b (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t2) (i32.const 0))
          (then
            (global.set $chk_snap_sp (local.get $base_snap))
            (return (i32.const -1))))
        (call $chk_snap_merge_max (local.get $max_snap) (local.get $n_env))
        ;; else branch
        (call $chk_snap_restore (local.get $base_snap) (local.get $n_env))
        (local.set $t3 (i32.const 0))
        (if (i32.ne (call $chk_c (local.get $node)) (i32.const 0))
          (then
            (local.set $t3 (call $chk_expr (call $chk_c (local.get $node)) (local.get $in_ty)))
            (if (i32.lt_s (local.get $t3) (i32.const 0))
              (then
                (global.set $chk_snap_sp (local.get $base_snap))
                (return (i32.const -1))))
            (call $chk_snap_merge_max (local.get $max_snap) (local.get $n_env))
          )
        )
        ;; Apply max usage across branches
        (call $chk_snap_restore (local.get $max_snap) (local.get $n_env))
        (global.set $chk_snap_sp (local.get $base_snap))
        (if (i32.eqz (call $chk_ty_compat (local.get $t2) (local.get $t3)))
          (then
            (memory.init $chk_e_if_branch (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 42))
            (call $chk_err_finish (i32.const 42) (i32.const -1))
            (return (i32.const -1))))
        (if (i32.ne (local.get $t2) (i32.const 0)) (then (return (local.get $t2))))
        (return (local.get $t3))
      )
    )

    ;; E_MATCH (19): a=scruts_head, b=cases_head (branch-wise affine max!)
    (if (i32.eq (local.get $tag) (i32.const 19))
      (then
        ;; Check scrutinees and record their head types
        (local.set $scnt (i32.const 0))
        (local.set $cur (call $chk_a (local.get $node)))
        (block $done_sc
          (loop $lp_sc
            (br_if $done_sc (i32.eqz (local.get $cur)))
            (local.set $t1 (call $chk_expr (local.get $cur) (local.get $in_ty)))
            (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
            (if (i32.lt_u (local.get $scnt) (i32.const 128))
              (then
                (i32.store
                  (i32.add (global.get $CHK_SCRUT_TY) (i32.shl (local.get $scnt) (i32.const 2)))
                  (local.get $t1))))
            (local.set $scnt (i32.add (local.get $scnt) (i32.const 1)))
            (local.set $cur (call $chk_next (local.get $cur)))
            (br $lp_sc)
          )
        )
        (local.set $n_env (global.get $chk_env_sp))
        (local.set $base_snap (call $chk_snap_save (local.get $n_env)))
        (local.set $max_snap (call $chk_snap_save (local.get $n_env)))
        (local.set $t2 (i32.const 0)) ;; merged arm result type
        (local.set $cur (call $chk_b (local.get $node))) ;; E_CASE list
        (block $done_cs
          (loop $lp_cs
            (br_if $done_cs (i32.eqz (local.get $cur)))
            (call $chk_snap_restore (local.get $base_snap) (local.get $n_env))
            (local.set $saved_sp (global.get $chk_env_sp))
            ;; Check patterns in E_CASE.a
            (local.set $si (i32.const 0))
            (local.set $cur2 (call $chk_a (local.get $cur)))
            (block $done_cp
              (loop $lp_cp
                (br_if $done_cp (i32.eqz (local.get $cur2)))
                (local.set $t1 (i32.const 0))
                (if (i32.and (i32.lt_u (local.get $si) (local.get $scnt)) (i32.lt_u (local.get $si) (i32.const 128)))
                  (then
                    (local.set $t1
                      (i32.load (i32.add (global.get $CHK_SCRUT_TY) (i32.shl (local.get $si) (i32.const 2)))))))
                (if (i32.eqz (call $chk_pat (local.get $cur2) (local.get $t1)))
                  (then
                    (global.set $chk_env_sp (local.get $saved_sp))
                    (global.set $chk_snap_sp (local.get $base_snap))
                    (return (i32.const -1))))
                (local.set $si (i32.add (local.get $si) (i32.const 1)))
                (local.set $cur2 (call $chk_next (local.get $cur2)))
                (br $lp_cp)
              )
            )
            ;; Check case body E_CASE.b
            (local.set $t3 (call $chk_expr (call $chk_b (local.get $cur)) (local.get $in_ty)))
            (global.set $chk_env_sp (local.get $saved_sp))
            (if (i32.lt_s (local.get $t3) (i32.const 0))
              (then
                (global.set $chk_snap_sp (local.get $base_snap))
                (return (i32.const -1))))
            (if (i32.eqz (call $chk_ty_compat (local.get $t2) (local.get $t3)))
              (then
                (global.set $chk_snap_sp (local.get $base_snap))
                (memory.init $chk_e_arm_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 41))
                (call $chk_err_finish (i32.const 41) (i32.const -1))
                (return (i32.const -1))))
            (if (i32.eqz (local.get $t2)) (then (local.set $t2 (local.get $t3))))
            (call $chk_snap_merge_max (local.get $max_snap) (local.get $n_env))
            (local.set $cur (call $chk_next (local.get $cur)))
            (br $lp_cs)
          )
        )
        (call $chk_snap_restore (local.get $max_snap) (local.get $n_env))
        (global.set $chk_snap_sp (local.get $base_snap))
        (return (local.get $t2))
      )
    )

    ;; E_BIN (23): a=op_tok, b=lhs, c=rhs
    (if (i32.eq (local.get $tag) (i32.const 23))
      (then
        (local.set $op (call $chk_a (local.get $node)))
        (local.set $t1 (call $chk_expr (call $chk_b (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (local.set $t2 (call $chk_expr (call $chk_c (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t2) (i32.const 0)) (then (return (i32.const -1))))

        ;; Arithmetic: + - * / % (53..57)
        (if (i32.and (i32.ge_u (local.get $op) (i32.const 53)) (i32.le_u (local.get $op) (i32.const 57)))
          (then
            (if (i32.eqz (i32.and (call $chk_is_numeric (local.get $t1)) (call $chk_is_numeric (local.get $t2))))
              (then
                (memory.init $chk_e_bin_num (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 51))
                (call $chk_err_finish (i32.const 51) (i32.const -1))
                (return (i32.const -1))))
            (if (i32.eqz (call $chk_ty_compat (local.get $t1) (local.get $t2)))
              (then
                (memory.init $chk_e_bin_mis (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
                (call $chk_err_finish (i32.const 44) (i32.const -1))
                (return (i32.const -1))))
            (if (i32.ne (local.get $t1) (i32.const 0)) (then (return (local.get $t1))))
            (return (local.get $t2))
          )
        )

        ;; Bitwise: & | ^ << >> (58, 59, 60, 69, 70)
        ;; Note: '&' and '|' are also type-level Pair/Sum constructors!
        (if (i32.or
              (i32.and (i32.ge_u (local.get $op) (i32.const 58)) (i32.le_u (local.get $op) (i32.const 60)))
              (i32.or (i32.eq (local.get $op) (i32.const 69)) (i32.eq (local.get $op) (i32.const 70))))
          (then
            (if (i32.and
                  (i32.or (i32.eq (local.get $op) (i32.const 58)) (i32.eq (local.get $op) (i32.const 59)))
                  (i32.or (i32.eq (local.get $t1) (i32.const 15)) (i32.eq (local.get $t2) (i32.const 15))))
              (then (return (i32.const 15)))) ;; Type-level Pair/Sum
            (if (i32.or (i32.eq (local.get $op) (i32.const 69)) (i32.eq (local.get $op) (i32.const 70)))
              (then
                (if (i32.eqz (i32.and (call $chk_ty_compat (i32.const 1) (local.get $t1))
                                      (i32.or (call $chk_ty_compat (i32.const 1) (local.get $t2)) (call $chk_ty_compat (i32.const 3) (local.get $t2)))))
                  (then
                    (memory.init $chk_e_bin_bit (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
                    (call $chk_err_finish (i32.const 44) (i32.const -1))
                    (return (i32.const -1))))
                (return (i32.const 1))))
            (if (i32.eqz (i32.and (call $chk_ty_compat (i32.const 1) (local.get $t1)) (call $chk_ty_compat (i32.const 1) (local.get $t2))))
              (then
                (memory.init $chk_e_bin_bit (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
                (call $chk_err_finish (i32.const 44) (i32.const -1))
                (return (i32.const -1))))
            (return (i32.const 1))
          )
        )

        ;; Boolean: && || (72, 73)
        (if (i32.or (i32.eq (local.get $op) (i32.const 72)) (i32.eq (local.get $op) (i32.const 73)))
          (then
            (if (i32.eqz (i32.and (call $chk_ty_compat (i32.const 5) (local.get $t1)) (call $chk_ty_compat (i32.const 5) (local.get $t2))))
              (then
                (memory.init $chk_e_bin_bool (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 45))
                (call $chk_err_finish (i32.const 45) (i32.const -1))
                (return (i32.const -1))))
            (return (i32.const 5))
          )
        )

        ;; Comparisons: < <= > >= (65..68)
        (if (i32.and (i32.ge_u (local.get $op) (i32.const 65)) (i32.le_u (local.get $op) (i32.const 68)))
          (then
            (if (i32.eqz
                  (i32.and
                    (i32.or (call $chk_is_numeric (local.get $t1)) (i32.eq (local.get $t1) (i32.const 4)))
                    (i32.or (call $chk_is_numeric (local.get $t2)) (i32.eq (local.get $t2) (i32.const 4)))))
              (then
                (memory.init $chk_e_bin_cmp (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 56))
                (call $chk_err_finish (i32.const 56) (i32.const -1))
                (return (i32.const -1))))
            (if (i32.eqz (call $chk_ty_compat (local.get $t1) (local.get $t2)))
              (then
                (memory.init $chk_e_bin_mis (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
                (call $chk_err_finish (i32.const 44) (i32.const -1))
                (return (i32.const -1))))
            (return (i32.const 5))
          )
        )

        ;; Equality: == != === (63, 64, 78)
        (if (i32.or
              (i32.or (i32.eq (local.get $op) (i32.const 63)) (i32.eq (local.get $op) (i32.const 64)))
              (i32.eq (local.get $op) (i32.const 78)))
          (then
            (if (i32.eqz (call $chk_ty_compat (local.get $t1) (local.get $t2)))
              (then
                (memory.init $chk_e_bin_mis (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
                (call $chk_err_finish (i32.const 44) (i32.const -1))
                (return (i32.const -1))))
            (return (i32.const 5))
          )
        )

        ;; Concatenation: ++ (71)
        (if (i32.eq (local.get $op) (i32.const 71))
          (then
            (if (i32.eqz
                  (i32.and
                    (i32.or (i32.eqz (local.get $t1)) (i32.or (i32.eq (local.get $t1) (i32.const 6)) (i32.eq (local.get $t1) (i32.const 9))))
                    (i32.or (i32.eqz (local.get $t2)) (i32.or (i32.eq (local.get $t2) (i32.const 6)) (i32.eq (local.get $t2) (i32.const 9))))))
              (then
                (memory.init $chk_e_bin_cat (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 50))
                (call $chk_err_finish (i32.const 50) (i32.const -1))
                (return (i32.const -1))))
            (if (i32.eqz (call $chk_ty_compat (local.get $t1) (local.get $t2)))
              (then
                (memory.init $chk_e_bin_mis (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 44))
                (call $chk_err_finish (i32.const 44) (i32.const -1))
                (return (i32.const -1))))
            (if (i32.ne (local.get $t1) (i32.const 0)) (then (return (local.get $t1))))
            (return (local.get $t2))
          )
        )

        (return (i32.const 0))
      )
    )

    ;; E_UN (24): a=op_tok, b=operand
    (if (i32.eq (local.get $tag) (i32.const 24))
      (then
        (local.set $op (call $chk_a (local.get $node)))
        (local.set $t1 (call $chk_expr (call $chk_b (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eq (local.get $op) (i32.const 62)) ;; '!'
          (then
            (if (i32.eqz (call $chk_ty_compat (i32.const 5) (local.get $t1)))
              (then
                (memory.init $chk_e_un_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 43))
                (call $chk_err_finish (i32.const 43) (i32.const -1))
                (return (i32.const -1))))
            (return (i32.const 5))
          )
        )
        (if (i32.eq (local.get $op) (i32.const 61)) ;; '~'
          (then
            (if (i32.eqz (call $chk_ty_compat (i32.const 1) (local.get $t1)))
              (then
                (memory.init $chk_e_un_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 43))
                (call $chk_err_finish (i32.const 43) (i32.const -1))
                (return (i32.const -1))))
            (return (i32.const 1))
          )
        )
        (if (i32.eq (local.get $op) (i32.const 54)) ;; '-'
          (then
            (if (i32.eqz (call $chk_is_numeric (local.get $t1)))
              (then
                (memory.init $chk_e_un_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 43))
                (call $chk_err_finish (i32.const 43) (i32.const -1))
                (return (i32.const -1))))
            (return (local.get $t1))
          )
        )
        (return (local.get $t1))
      )
    )

    ;; E_ANN (25): a=expr, b=ty
    (if (i32.eq (local.get $tag) (i32.const 25))
      (then
        (local.set $t1 (call $chk_eval_ty (call $chk_b (local.get $node))))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (local.set $t2 (call $chk_expr (call $chk_a (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t2) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eqz (call $chk_ty_compat (local.get $t1) (local.get $t2)))
          (then
            (memory.init $chk_e_ann_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 31))
            (call $chk_err_finish (i32.const 31) (i32.const -1))
            (return (i32.const -1))))
        (if (i32.ne (local.get $t1) (i32.const 0)) (then (return (local.get $t1))))
        (return (local.get $t2))
      )
    )

    ;; E_ALL (26): a=param, b=body_ty
    (if (i32.eq (local.get $tag) (i32.const 26))
      (then
        (return (call $chk_eval_ty (local.get $node)))
      )
    )

    ;; E_EQ (27): a=lhs, b=rhs
    (if (i32.eq (local.get $tag) (i32.const 27))
      (then
        (local.set $t1 (call $chk_expr (call $chk_a (local.get $node)) (i32.const 1)))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (local.set $t2 (call $chk_expr (call $chk_b (local.get $node)) (i32.const 1)))
        (if (i32.lt_s (local.get $t2) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eqz (call $chk_ty_compat (local.get $t1) (local.get $t2)))
          (then
            (memory.init $chk_e_eq_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 45))
            (call $chk_err_finish (i32.const 45) (i32.const -1))
            (return (i32.const -1))))
        (return (i32.const 14)) ;; TY_EQ
      )
    )

    ;; E_REWRITE (35): a=eq_expr, b=body
    (if (i32.eq (local.get $tag) (i32.const 35))
      (then
        (local.set $t1 (call $chk_expr (call $chk_a (local.get $node)) (i32.const 1)))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eqz (call $chk_ty_compat (i32.const 14) (local.get $t1)))
          (then
            (memory.init $chk_e_rw_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 37))
            (call $chk_err_finish (i32.const 37) (i32.const -1))
            (return (i32.const -1))))
        (return (call $chk_expr (call $chk_b (local.get $node)) (local.get $in_ty)))
      )
    )

    ;; E_LIST (28) & E_ARR_NEW (30): a=elems_head
    (if (i32.or (i32.eq (local.get $tag) (i32.const 28)) (i32.eq (local.get $tag) (i32.const 30)))
      (then
        (local.set $t1 (i32.const 0))
        (local.set $cur (call $chk_a (local.get $node)))
        (block $done_el
          (loop $lp_el
            (br_if $done_el (i32.eqz (local.get $cur)))
            (local.set $t2 (call $chk_expr (local.get $cur) (local.get $in_ty)))
            (if (i32.lt_s (local.get $t2) (i32.const 0)) (then (return (i32.const -1))))
            (if (i32.eqz (call $chk_ty_compat (local.get $t1) (local.get $t2)))
              (then
                (memory.init $chk_e_list_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 50))
                (call $chk_err_finish (i32.const 50) (i32.const -1))
                (return (i32.const -1))))
            (if (i32.eqz (local.get $t1)) (then (local.set $t1 (local.get $t2))))
            (local.set $cur (call $chk_next (local.get $cur)))
            (br $lp_el)
          )
        )
        (if (i32.eq (local.get $tag) (i32.const 28)) (then (return (i32.const 9))))  ;; TY_LIST
        (return (i32.const 11)) ;; TY_ARRAY
      )
    )

    ;; E_PAIR (29): a=fst, b=snd
    (if (i32.eq (local.get $tag) (i32.const 29))
      (then
        (if (i32.lt_s (call $chk_expr (call $chk_a (local.get $node)) (local.get $in_ty)) (i32.const 0))
          (then (return (i32.const -1))))
        (if (i32.lt_s (call $chk_expr (call $chk_b (local.get $node)) (local.get $in_ty)) (i32.const 0))
          (then (return (i32.const -1))))
        (return (i32.const 10)) ;; TY_PAIR
      )
    )

    ;; E_ARR_GET (31): a=arr, b=idx
    (if (i32.eq (local.get $tag) (i32.const 31))
      (then
        (local.set $t1 (call $chk_expr (call $chk_a (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eqz (call $chk_ty_compat (i32.const 11) (local.get $t1)))
          (then
            (memory.init $chk_e_arr_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 37))
            (call $chk_err_finish (i32.const 37) (i32.const -1))
            (return (i32.const -1))))
        (local.set $t2 (call $chk_expr (call $chk_b (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t2) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eqz (i32.or (call $chk_ty_compat (i32.const 1) (local.get $t2)) (call $chk_ty_compat (i32.const 3) (local.get $t2))))
          (then
            (memory.init $chk_e_arr_idx (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 37))
            (call $chk_err_finish (i32.const 37) (i32.const -1))
            (return (i32.const -1))))
        (return (i32.const 0))
      )
    )

    ;; E_ARR_SET (32): a=arr, b=idx, c=val
    (if (i32.eq (local.get $tag) (i32.const 32))
      (then
        (local.set $t1 (call $chk_expr (call $chk_a (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eqz (call $chk_ty_compat (i32.const 11) (local.get $t1)))
          (then
            (memory.init $chk_e_arr_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 37))
            (call $chk_err_finish (i32.const 37) (i32.const -1))
            (return (i32.const -1))))
        (local.set $t2 (call $chk_expr (call $chk_b (local.get $node)) (local.get $in_ty)))
        (if (i32.lt_s (local.get $t2) (i32.const 0)) (then (return (i32.const -1))))
        (if (i32.eqz (i32.or (call $chk_ty_compat (i32.const 1) (local.get $t2)) (call $chk_ty_compat (i32.const 3) (local.get $t2))))
          (then
            (memory.init $chk_e_arr_idx (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 37))
            (call $chk_err_finish (i32.const 37) (i32.const -1))
            (return (i32.const -1))))
        (if (i32.lt_s (call $chk_expr (call $chk_c (local.get $node)) (local.get $in_ty)) (i32.const 0))
          (then (return (i32.const -1))))
        (return (i32.const 11)) ;; TY_ARRAY
      )
    )

    ;; E_DO (33): a=stmts_head, b=monad_ty
    (if (i32.eq (local.get $tag) (i32.const 33))
      (then
        (local.set $t1 (call $chk_eval_ty (call $chk_b (local.get $node))))
        (if (i32.lt_s (local.get $t1) (i32.const 0)) (then (return (i32.const -1))))
        (local.set $saved_sp (global.get $chk_env_sp))
        (local.set $cur (call $chk_a (local.get $node)))
        (block $done_do
          (loop $lp_do
            (br_if $done_do (i32.eqz (local.get $cur)))
            ;; E_STMT (34): a=kind (0=expr,1=let,2=bind,3=ret), b=pat, c=val
            (local.set $t2 (call $chk_expr (call $chk_c (local.get $cur)) (local.get $in_ty)))
            (if (i32.lt_s (local.get $t2) (i32.const 0))
              (then
                (global.set $chk_env_sp (local.get $saved_sp))
                (return (i32.const -1))))
            (local.set $op (call $chk_a (local.get $cur)))
            (if (i32.eq (local.get $op) (i32.const 1)) ;; let
              (then
                (if (i32.eqz (call $chk_pat (call $chk_b (local.get $cur)) (local.get $t2)))
                  (then
                    (global.set $chk_env_sp (local.get $saved_sp))
                    (return (i32.const -1))))))
            (if (i32.eq (local.get $op) (i32.const 2)) ;; bind
              (then
                (if (i32.eqz (call $chk_pat (call $chk_b (local.get $cur)) (i32.const 0)))
                  (then
                    (global.set $chk_env_sp (local.get $saved_sp))
                    (return (i32.const -1))))))
            (local.set $cur (call $chk_next (local.get $cur)))
            (br $lp_do)
          )
        )
        (global.set $chk_env_sp (local.get $saved_sp))
        (if (i32.ne (local.get $t1) (i32.const 0)) (then (return (local.get $t1))))
        (return (i32.const 12)) ;; TY_IO
      )
    )

    (i32.const 0)
  )

  ;; --------------------------------------------------------------------------
  ;; Entry point: $check(decls) -> 1 if valid, 0 if invalid (sets $set_err)
  ;; --------------------------------------------------------------------------
  (func $check (param $decls i32) (result i32)
    (local $cur i32)
    (local $tag i32)
    (local $sym i32)
    (local $ctor i32)
    (local $csym i32)
    (local $tsym i32)
    (local $i i32)
    (local $n i32)
    (local $off i32)
    (local $node i32)
    (local $param i32)
    (local $pty i32)
    (local $rty i32)
    (local $bty i32)

    ;; O(1) reset of checker state
    (global.set $chk_sym_cnt (i32.const 0))
    (global.set $chk_env_sp (i32.const 0))
    (global.set $chk_snap_sp (i32.const 0))

    ;; ========================================================================
    ;; Pass 1: Register all top-level D_DEF, D_TYPE, D_CTOR & detect duplicates
    ;; ========================================================================
    (local.set $cur (local.get $decls))
    (block $p1_done
      (loop $p1_lp
        (br_if $p1_done (i32.eqz (local.get $cur)))
        (local.set $tag (call $chk_tag (local.get $cur)))

        ;; D_DEF (1): a=name_sym, b=params_head, c=ret_ty, d=body_expr
        (if (i32.eq (local.get $tag) (i32.const 1))
          (then
            (local.set $sym (call $chk_a (local.get $cur)))
            (local.set $i (call $chk_sym_find_kind (local.get $sym) (i32.const 1)))
            (if (i32.ge_s (local.get $i) (i32.const 0))
              (then
                (local.set $off (call $chk_sym_off (local.get $i)))
                (local.set $node (i32.load offset=12 (local.get $off)))
                (if (i32.and (i32.eqz (call $chk_d (local.get $node))) (i32.ne (call $chk_d (local.get $cur)) (i32.const 0)))
                  (then
                    ;; Previous was law, current is def -> merge law into def
                    (call $chk_merge_law_def (local.get $node) (local.get $cur))
                    (i32.store offset=8 (local.get $off) (call $chk_list_len (call $chk_b (local.get $cur))))
                    (i32.store offset=12 (local.get $off) (local.get $cur)))
                  (else
                    (if (i32.and (i32.ne (call $chk_d (local.get $node)) (i32.const 0)) (i32.eqz (call $chk_d (local.get $cur))))
                      (then
                        ;; Previous was def, current is law -> merge law into def
                        (call $chk_merge_law_def (local.get $cur) (local.get $node)))
                      (else
                        (if (i32.ne (call $chk_d (local.get $cur)) (i32.const 0))
                          (then
                            (memory.init $chk_e_dup_def (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 22))
                            (call $chk_err_finish (i32.const 22) (local.get $sym))
                            (return (i32.const 0))))))))
              )
              (else
                (if (i32.lt_s
                      (call $chk_sym_add
                        (local.get $sym) (i32.const 1)
                        (call $chk_list_len (call $chk_b (local.get $cur)))
                        (local.get $cur) (i32.const 0) (i32.const 0))
                      (i32.const 0))
                  (then (return (i32.const 0))))))
          )
        )

        ;; D_TYPE (2): a=name_sym, b=params_head, c=ctors_head, d=flags (b1=unsafe)
        (if (i32.eq (local.get $tag) (i32.const 2))
          (then
            (local.set $sym (call $chk_a (local.get $cur)))
            (if (i32.ge_s (call $chk_sym_find_kind (local.get $sym) (i32.const 2)) (i32.const 0))
              (then
                (memory.init $chk_e_dup_type (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 23))
                (call $chk_err_finish (i32.const 23) (local.get $sym))
                (return (i32.const 0))))
            (if (i32.lt_s
                  (call $chk_sym_add
                    (local.get $sym) (i32.const 2)
                    (call $chk_list_len (call $chk_b (local.get $cur)))
                    (local.get $cur) (call $chk_owner_ty (local.get $sym)) (call $chk_d (local.get $cur)))
                  (i32.const 0))
              (then (return (i32.const 0))))

            ;; Register nested D_CTORs
            (local.set $ctor (call $chk_c (local.get $cur)))
            (block $ct_done
              (loop $ct_lp
                (br_if $ct_done (i32.eqz (local.get $ctor)))
                (local.set $csym (call $chk_a (local.get $ctor)))
                (if (i32.ge_s (call $chk_sym_find_kind (local.get $csym) (i32.const 3)) (i32.const 0))
                  (then
                    (memory.init $chk_e_dup_ctor (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 23))
                    (call $chk_err_finish (i32.const 23) (local.get $csym))
                    (return (i32.const 0))))
                (local.set $tsym (call $chk_d (local.get $ctor)))
                (if (i32.eqz (local.get $tsym)) (then (local.set $tsym (local.get $sym))))
                (if (i32.lt_s
                      (call $chk_sym_add
                        (local.get $csym) (i32.const 3)
                        (call $chk_list_len (call $chk_c (local.get $ctor)))
                        (local.get $ctor) (call $chk_owner_ty (local.get $tsym)) (i32.const 0))
                      (i32.const 0))
                  (then (return (i32.const 0))))
                (local.set $ctor (call $chk_next (local.get $ctor)))
                (br $ct_lp)
              )
            )
          )
        )

        ;; Top-level D_CTOR (3) if present directly in decls
        (if (i32.eq (local.get $tag) (i32.const 3))
          (then
            (local.set $csym (call $chk_a (local.get $cur)))
            (if (i32.ge_s (call $chk_sym_find_kind (local.get $csym) (i32.const 3)) (i32.const 0))
              (then
                (memory.init $chk_e_dup_ctor (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 23))
                (call $chk_err_finish (i32.const 23) (local.get $csym))
                (return (i32.const 0))))
            (if (i32.lt_s
                  (call $chk_sym_add
                    (local.get $csym) (i32.const 3)
                    (call $chk_list_len (call $chk_c (local.get $cur)))
                    (local.get $cur) (call $chk_owner_ty (call $chk_d (local.get $cur))) (i32.const 0))
                  (i32.const 0))
              (then (return (i32.const 0))))
          )
        )

        (local.set $cur (call $chk_next (local.get $cur)))
        (br $p1_lp)
      )
    )

    ;; ========================================================================
    ;; Pass 1.5: Resolve D_DEF return head types & validate type signatures
    ;; ========================================================================
    (local.set $n (global.get $chk_sym_cnt))
    (local.set $i (i32.const 0))
    (block $p15_done
      (loop $p15_lp
        (br_if $p15_done (i32.ge_u (local.get $i) (local.get $n)))
        (local.set $off (call $chk_sym_off (local.get $i)))
        (local.set $tag (i32.load offset=4 (local.get $off))) ;; kind
        (local.set $node (i32.load offset=12 (local.get $off)))

        ;; Validate D_DEF signature
        (if (i32.eq (local.get $tag) (i32.const 1))
          (then
            (global.set $chk_env_sp (i32.const 0))
            (local.set $param (call $chk_b (local.get $node)))
            (block $dp_done
              (loop $dp_lp
                (br_if $dp_done (i32.eqz (local.get $param)))
                (local.set $pty (call $chk_eval_ty (call $chk_b (local.get $param))))
                (if (i32.lt_s (local.get $pty) (i32.const 0)) (then (return (i32.const 0))))
                (if (i32.eqz (call $chk_env_push (call $chk_a (local.get $param)) (local.get $pty) (call $chk_c (local.get $param))))
                  (then (return (i32.const 0))))
                (local.set $param (call $chk_next (local.get $param)))
                (br $dp_lp)
              )
            )
            (local.set $rty (call $chk_eval_ty (call $chk_c (local.get $node))))
            (global.set $chk_env_sp (i32.const 0))
            (if (i32.lt_s (local.get $rty) (i32.const 0)) (then (return (i32.const 0))))
            (i32.store offset=16 (local.get $off) (local.get $rty))
          )
        )

        ;; Validate D_TYPE parameters & constructor field types
        (if (i32.eq (local.get $tag) (i32.const 2))
          (then
            (global.set $chk_env_sp (i32.const 0))
            (local.set $param (call $chk_b (local.get $node)))
            (block $tp_done
              (loop $tp_lp
                (br_if $tp_done (i32.eqz (local.get $param)))
                (local.set $pty (call $chk_eval_ty (call $chk_b (local.get $param))))
                (if (i32.lt_s (local.get $pty) (i32.const 0)) (then (return (i32.const 0))))
                (if (i32.eqz (call $chk_env_push (call $chk_a (local.get $param)) (local.get $pty) (i32.const 1)))
                  (then (return (i32.const 0))))
                (local.set $param (call $chk_next (local.get $param)))
                (br $tp_lp)
              )
            )
            (local.set $ctor (call $chk_c (local.get $node)))
            (block $tc_done
              (loop $tc_lp
                (br_if $tc_done (i32.eqz (local.get $ctor)))
                (local.set $bty (global.get $chk_env_sp))
                (local.set $param (call $chk_c (local.get $ctor)))
                (block $tf_done
                  (loop $tf_lp
                    (br_if $tf_done (i32.eqz (local.get $param)))
                    (local.set $pty (call $chk_eval_ty (call $chk_b (local.get $param))))
                    (if (i32.lt_s (local.get $pty) (i32.const 0)) (then (return (i32.const 0))))
                    (if (i32.eqz (call $chk_env_push (call $chk_a (local.get $param)) (local.get $pty) (call $chk_c (local.get $param))))
                      (then (return (i32.const 0))))
                    (local.set $param (call $chk_next (local.get $param)))
                    (br $tf_lp)
                  )
                )
                (global.set $chk_env_sp (local.get $bty))
                (local.set $ctor (call $chk_next (local.get $ctor)))
                (br $tc_lp)
              )
            )
            (global.set $chk_env_sp (i32.const 0))
          )
        )

        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $p15_lp)
      )
    )

    ;; ========================================================================
    ;; Pass 2: Check every D_DEF body (scope, arity, affine, types)
    ;; ========================================================================
    (local.set $i (i32.const 0))
    (block $p2_done
      (loop $p2_lp
        (br_if $p2_done (i32.ge_u (local.get $i) (local.get $n)))
        (local.set $off (call $chk_sym_off (local.get $i)))
        (if (i32.eq (i32.load offset=4 (local.get $off)) (i32.const 1)) ;; KIND_DEF
          (then
            (local.set $sym (i32.load (local.get $off)))
            (local.set $node (i32.load offset=12 (local.get $off)))
            (local.set $rty (i32.load offset=16 (local.get $off)))
            (global.set $chk_env_sp (i32.const 0))
            (global.set $chk_snap_sp (i32.const 0))

            ;; Push D_PARAMs into local scope
            (local.set $param (call $chk_b (local.get $node)))
            (block $bp_done
              (loop $bp_lp
                (br_if $bp_done (i32.eqz (local.get $param)))
                (local.set $pty (call $chk_eval_ty (call $chk_b (local.get $param))))
                (if (i32.lt_s (local.get $pty) (i32.const 0)) (then (return (i32.const 0))))
                (if (i32.eqz (call $chk_env_push (call $chk_a (local.get $param)) (local.get $pty) (call $chk_c (local.get $param))))
                  (then (return (i32.const 0))))
                (local.set $param (call $chk_next (local.get $param)))
                (br $bp_lp)
              )
            )

            ;; Check body expression (skip bodyless law declarations)
            (if (i32.ne (call $chk_d (local.get $node)) (i32.const 0))
              (then
                (local.set $bty (call $chk_expr (call $chk_d (local.get $node)) (i32.const 0)))
                (global.set $chk_env_sp (i32.const 0))
                (if (i32.lt_s (local.get $bty) (i32.const 0)) (then (return (i32.const 0))))

                ;; Check return type consistency
                (if (i32.eqz (call $chk_ty_compat (local.get $rty) (local.get $bty)))
                  (then
                    (memory.init $chk_e_ret_ty (global.get $CHK_ERR_BUF) (i32.const 0) (i32.const 33))
                    (call $chk_err_finish (i32.const 33) (local.get $sym))
                    (return (i32.const 0)))))
              (else
                (global.set $chk_env_sp (i32.const 0))))
          )
        )
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $p2_lp)
      )
    )

    (i32.const 1)
  )
