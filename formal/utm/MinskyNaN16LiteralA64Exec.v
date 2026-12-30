(** * Initial executable AArch64 semantics for the seeded subset

    Defines an A64 state and the partial execution semantics for the
    encoding subset in [MinskyNaN16LiteralA64Asm.v]: 32/64-bit
    MOVZ/MOVK, immediate ADD/SUB/SUBS, unsigned-offset LDR/STR,
    register/relative branches, NOP and RET.  This is the first
    semantic layer for the AArch64 backend; the block-refinement tower
    against [lp_execN] comes later. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralA64Asm.

Open Scope N_scope.

Record A64State := {
  a64_reg : nat -> N;
  a64_mem : N -> N;
  a64_pc : N;
  a64_zf : bool;
  a64_cf : bool;
  a64_nf : bool;
  a64_vf : bool;
  a64_cntfrq : N;
  a64_cntvct : N;
  a64_halted : bool;
  a64_out : list N
}.

Definition a64_mask32 : N := 0xFFFFFFFF%N.
Definition a64_mask64 : N := 0xFFFFFFFFFFFFFFFF%N.
Definition a64_two32 : N := 0x100000000%N.
Definition a64_two64 : N := 0x10000000000000000%N.

Definition a64_set_reg (s : A64State) (r : nat) (v : N) : A64State :=
  {| a64_reg := fun i => if Nat.eqb i r then v else a64_reg s i;
     a64_mem := a64_mem s;
     a64_pc := a64_pc s;
     a64_zf := a64_zf s;
     a64_cf := a64_cf s;
     a64_nf := a64_nf s;
     a64_vf := a64_vf s;
     a64_cntfrq := a64_cntfrq s;
     a64_cntvct := a64_cntvct s;
     a64_halted := a64_halted s;
     a64_out := a64_out s |}.

Definition a64_read_zr (s : A64State) (r : nat) : N :=
  if Nat.eqb r 31 then 0%N else a64_reg s r.

Lemma a64_read_zr_31 : forall s, a64_read_zr s 31 = 0%N.
Proof. intro s. reflexivity. Qed.

Lemma a64_read_zr_other :
  forall s (r : nat), r <> 31%nat -> a64_read_zr s r = a64_reg s r.
Proof.
  intros s r Hne.
  unfold a64_read_zr.
  destruct (Nat.eqb r 31) eqn:E.
  - apply Nat.eqb_eq in E. contradiction.
  - reflexivity.
Qed.

Definition a64_set_mem (s : A64State) (a v : N) : A64State :=
  {| a64_reg := a64_reg s;
     a64_mem := fun x => if N.eqb x a then v else a64_mem s x;
     a64_pc := a64_pc s;
     a64_zf := a64_zf s;
     a64_cf := a64_cf s;
     a64_nf := a64_nf s;
     a64_vf := a64_vf s;
     a64_cntfrq := a64_cntfrq s;
     a64_cntvct := a64_cntvct s;
     a64_halted := a64_halted s;
     a64_out := a64_out s |}.

Definition a64_set_pc (s : A64State) (pc : N) : A64State :=
  {| a64_reg := a64_reg s;
     a64_mem := a64_mem s;
     a64_pc := pc;
     a64_zf := a64_zf s;
     a64_cf := a64_cf s;
     a64_nf := a64_nf s;
     a64_vf := a64_vf s;
     a64_cntfrq := a64_cntfrq s;
     a64_cntvct := a64_cntvct s;
     a64_halted := a64_halted s;
     a64_out := a64_out s |}.

Definition a64_set_nzcv
    (s : A64State) (zf cf nf vf : bool) : A64State :=
  {| a64_reg := a64_reg s;
     a64_mem := a64_mem s;
     a64_pc := a64_pc s;
     a64_zf := zf;
     a64_cf := cf;
     a64_nf := nf;
     a64_vf := vf;
     a64_cntfrq := a64_cntfrq s;
     a64_cntvct := a64_cntvct s;
     a64_halted := a64_halted s;
     a64_out := a64_out s |}.

Definition a64_set_flags (s : A64State) (zf cf : bool) : A64State :=
  a64_set_nzcv s zf cf false false.

Definition a64_set_counters
    (s : A64State) (frq vt : N) : A64State :=
  {| a64_reg := a64_reg s;
     a64_mem := a64_mem s;
     a64_pc := a64_pc s;
     a64_zf := a64_zf s;
     a64_cf := a64_cf s;
     a64_nf := a64_nf s;
     a64_vf := a64_vf s;
     a64_cntfrq := frq;
     a64_cntvct := vt;
     a64_halted := a64_halted s;
     a64_out := a64_out s |}.

Definition a64_set_halted (s : A64State) (h : bool) : A64State :=
  {| a64_reg := a64_reg s;
     a64_mem := a64_mem s;
     a64_pc := a64_pc s;
     a64_zf := a64_zf s;
     a64_cf := a64_cf s;
     a64_nf := a64_nf s;
     a64_vf := a64_vf s;
     a64_cntfrq := a64_cntfrq s;
     a64_cntvct := a64_cntvct s;
     a64_halted := h;
     a64_out := a64_out s |}.

Definition a64_append_out (s : A64State) (v : N) : A64State :=
  {| a64_reg := a64_reg s;
     a64_mem := a64_mem s;
     a64_pc := a64_pc s;
     a64_zf := a64_zf s;
     a64_cf := a64_cf s;
     a64_nf := a64_nf s;
     a64_vf := a64_vf s;
     a64_cntfrq := a64_cntfrq s;
     a64_cntvct := a64_cntvct s;
     a64_halted := a64_halted s;
     a64_out := a64_out s ++ [v] |}.

Definition a64_store_byte (s : A64State) (addr v : N) : A64State :=
  let s1 := a64_set_mem s addr v in
  if N.eqb addr 0x09000000%N then a64_append_out s1 v else s1.

Definition a64_shift_imm16 (imm16 : N) (hw : nat) (mask : N) : N :=
  N.land (N.shiftl (N.land imm16 0xFFFF%N) (N.of_nat (16 * hw))) mask.

Definition a64_insert_imm16 (old imm16 : N) (hw : nat) (mask : N) : N :=
  let sh := N.of_nat (16 * hw) in
  let part := N.shiftl (N.land imm16 0xFFFF%N) sh in
  let hole := N.shiftl 0xFFFF%N sh in
  let cleared := N.land old (N.lxor mask hole) in
  N.land (N.lor cleared part) mask.

Definition a64_add_w (a b : N) : N :=
  N.land (N.add a b) a64_mask32.

Definition a64_sub_w (a b : N) : N :=
  N.land (N.add a (N.sub a64_two32 b)) a64_mask32.

Definition a64_add_x (a b : N) : N :=
  N.land (N.add a b) a64_mask64.

Definition a64_sub_x (a b : N) : N :=
  N.land (N.add a (N.sub a64_two64 b)) a64_mask64.

Definition a64_offset_addr (base imm12 : N) : N :=
  N.add base (N.shiftl (N.land imm12 0xFFF%N) 2).

Definition a64_offset_addr_x (base imm12 : N) : N :=
  N.add base (N.shiftl (N.land imm12 0xFFF%N) 3).

Definition a64_offset_addr_byte (base imm12 : N) : N :=
  N.add base (N.land imm12 0xFFF%N).

Definition a64_offset_addr_half (base imm12 : N) : N :=
  N.add base (N.shiftl (N.land imm12 0xFFF%N) 1).

Definition a64_idx_addr_scaled
    (shift : N) (base idx : N) : N :=
  N.land (N.add base (N.shiftl idx shift)) a64_mask64.

Definition a64_idx_addr (is64 : bool) (base idx : N) : N :=
  a64_idx_addr_scaled (if is64 then 3%N else 2%N) base idx.

Definition a64_rel_target (pc imm26 : N) : N :=
  if N.ltb imm26 0x2000000%N
  then N.land (N.add pc (N.shiftl imm26 2)) a64_mask64
  else N.land
    (N.add (N.add pc (N.shiftl imm26 2))
       (N.sub a64_two64 0x10000000%N)) a64_mask64.

Definition a64_rel_target19 (pc imm19 : N) : N :=
  if N.ltb imm19 0x40000%N
  then N.land (N.add pc (N.shiftl imm19 2)) a64_mask64
  else N.land
    (N.add (N.add pc (N.shiftl imm19 2))
       (N.sub a64_two64 0x200000%N)) a64_mask64.

Definition a64_adr_target (pc imm21 : N) : N :=
  if N.ltb imm21 0x100000%N
  then N.land (N.add pc imm21) a64_mask64
  else N.land
    (N.add (N.add pc imm21)
       (N.sub a64_two64 0x200000%N)) a64_mask64.

Definition a64_adrp_target (pc imm21 : N) : N :=
  let page := N.land pc (N.lxor a64_mask64 0xFFF%N) in
  let off := N.shiftl (N.land imm21 0x1FFFFF%N) 12 in
  let raw :=
    if N.ltb imm21 0x100000%N
    then N.add page off
    else N.add (N.add page off)
           (N.sub a64_two64 0x200000000%N) in
  N.land raw a64_mask64.

Definition a64_add_signed9 (base imm9 : N) : N :=
  if N.ltb imm9 0x100%N
  then N.land (N.add base imm9) a64_mask64
  else N.land
    (N.add (N.add base imm9)
       (N.sub a64_two64 0x200%N)) a64_mask64.

Definition a64_width_mask (is64 : bool) : N :=
  if is64 then a64_mask64 else a64_mask32.

Definition a64_logic_eval (op : A64LogicOp) (a b : N) : N :=
  match op with
  | a64_op_and => N.land a b
  | a64_op_ands => N.land a b
  | a64_op_orr => N.lor a b
  | a64_op_eor => N.lxor a b
  end.

Definition a64_shift_amount (is64 : bool) (sh : N) : N :=
  N.land sh (if is64 then 63%N else 31%N).

Definition a64_shift_val
    (is64 : bool) (op : A64ShiftOp) (v sh : N) : N :=
  let mask := a64_width_mask is64 in
  let x := N.land v mask in
  let s := a64_shift_amount is64 sh in
  match op with
  | a64_shift_lsl => N.land (N.shiftl x s) mask
  | a64_shift_lsr => N.shiftr x s
  | a64_shift_asr =>
      let shiftmask := if is64 then 0xFFFFFFFFFFFFFFFF%N
                       else 0xFFFFFFFF%N in
      let highfill := N.land (N.sub shiftmask (N.shiftr shiftmask s))
                             shiftmask in
      let sign := N.land
        (N.shiftr x (if is64 then 63%N else 31%N)) 1%N in
      if N.eqb sign 1%N
      then N.lor (N.shiftr x s) highfill
      else N.shiftr x s
  end.

Definition a64_ror_val (is64 : bool) (v sh : N) : N :=
  let mask := a64_width_mask is64 in
  let bits := if is64 then 64%N else 32%N in
  let s := a64_shift_amount is64 sh in
  let x := N.land v mask in
  if N.eqb s 0%N
  then x
  else N.land (N.lor (N.shiftr x s)
                 (N.shiftl x (N.sub bits s))) mask.

Definition a64_add_signed7_scaled
    (scale base imm7 : N) : N :=
  let off := N.shiftl (N.land imm7 0x7F%N) scale in
  let bias := N.shiftl 0x80%N scale in
  if N.ltb imm7 0x40%N
  then N.land (N.add base off) a64_mask64
  else N.land (N.add (N.add base off)
                 (N.sub a64_two64 bias)) a64_mask64.

Definition a64_byte_at (v : N) (i : nat) : N :=
  N.land (N.shiftr v (N.of_nat (8 * i))) 0xFF%N.

Definition a64_rev16_w_val (v : N) : N :=
  let x := N.land v a64_mask32 in
  N.lor (a64_byte_at x 1)
    (N.lor (N.shiftl (a64_byte_at x 0) 8)
      (N.lor (N.shiftl (a64_byte_at x 3) 16)
             (N.shiftl (a64_byte_at x 2) 24))).

Definition a64_rev16_x_val (v : N) : N :=
  let x := N.land v a64_mask64 in
  N.lor (a64_byte_at x 1)
    (N.lor (N.shiftl (a64_byte_at x 0) 8)
      (N.lor (N.shiftl (a64_byte_at x 3) 16)
        (N.lor (N.shiftl (a64_byte_at x 2) 24)
          (N.lor (N.shiftl (a64_byte_at x 5) 32)
            (N.lor (N.shiftl (a64_byte_at x 4) 40)
              (N.lor (N.shiftl (a64_byte_at x 7) 48)
                     (N.shiftl (a64_byte_at x 6) 56))))))).

Definition a64_rev_w_val (v : N) : N :=
  let x := N.land v a64_mask32 in
  N.lor (a64_byte_at x 3)
    (N.lor (N.shiftl (a64_byte_at x 2) 8)
      (N.lor (N.shiftl (a64_byte_at x 1) 16)
             (N.shiftl (a64_byte_at x 0) 24))).

Definition a64_rev_x_val (v : N) : N :=
  let x := N.land v a64_mask64 in
  N.lor (a64_byte_at x 7)
    (N.lor (N.shiftl (a64_byte_at x 6) 8)
      (N.lor (N.shiftl (a64_byte_at x 5) 16)
        (N.lor (N.shiftl (a64_byte_at x 4) 24)
          (N.lor (N.shiftl (a64_byte_at x 3) 32)
            (N.lor (N.shiftl (a64_byte_at x 2) 40)
              (N.lor (N.shiftl (a64_byte_at x 1) 48)
                     (N.shiftl (a64_byte_at x 0) 56))))))).

Definition a64_madd_val
    (is64 : bool) (a b c : N) : N :=
  let mask := a64_width_mask is64 in
  let aa := N.land a mask in
  let bb := N.land b mask in
  let cc := N.land c mask in
  N.land (N.add (N.mul aa bb) cc) mask.

Definition a64_msub_val
    (is64 : bool) (a b c : N) : N :=
  let mask := a64_width_mask is64 in
  let aa := N.land a mask in
  let bb := N.land b mask in
  let cc := N.land c mask in
  let prod := N.land (N.mul aa bb) mask in
  if is64 then a64_sub_x cc prod else a64_sub_w cc prod.

Definition a64_udiv_val
    (is64 : bool) (a b : N) : N :=
  let mask := a64_width_mask is64 in
  let aa := N.land a mask in
  let bb := N.land b mask in
  if N.eqb bb 0%N
  then 0%N
  else N.land (N.div aa bb) mask.

Definition a64_sbfx_val
    (is64 : bool) (v lsb width : N) : N :=
  let mask := a64_width_mask is64 in
  let x := N.land v mask in
  let fieldmask := N.sub (N.shiftl 1%N width) 1%N in
  let extracted := N.land (N.shiftr x lsb) fieldmask in
  let sign := N.land
    (N.shiftr extracted (N.sub width 1%N)) 1%N in
  if N.eqb sign 1%N
  then N.land (N.lor extracted (N.sub mask fieldmask)) mask
  else extracted.

Definition a64_sext_to
    (dst_is64 : bool) (src_bits v : N) : N :=
  let mask := a64_width_mask dst_is64 in
  let fieldmask := N.sub (N.shiftl 1%N src_bits) 1%N in
  let x := N.land v fieldmask in
  if N.eqb (N.land (N.shiftr x (N.sub src_bits 1%N)) 1%N) 1%N
  then N.land (N.lor x (N.land (N.sub mask fieldmask) mask)) mask
  else x.

Definition a64_sdiv_val
    (is64 : bool) (a b : N) : N :=
  let bits := if is64 then 64%N else 32%N in
  let mask := a64_width_mask is64 in
  let two := N.shiftl 1%N bits in
  let x := N.land a mask in
  let y := N.land b mask in
  if N.eqb y 0%N
  then 0%N
  else
    let sx := N.eqb (N.land (N.shiftr x (N.sub bits 1%N)) 1%N) 1%N in
    let sy := N.eqb (N.land (N.shiftr y (N.sub bits 1%N)) 1%N) 1%N in
    let ax := if sx then N.sub two x else x in
    let ay := if sy then N.sub two y else y in
    let q := N.div ax ay in
    if Bool.eqb sx sy
    then N.land q mask
    else N.land (N.sub two q) mask.

Definition a64_ubfx_val
    (is64 : bool) (v lsb width : N) : N :=
  let mask := a64_width_mask is64 in
  let fieldmask := N.sub (N.shiftl 1%N width) 1%N in
  N.land (N.shiftr (N.land v mask) lsb) (N.land fieldmask mask).

Definition a64_csinv_val
    (is64 : bool) (a b : N) (take_a : bool) : N :=
  let mask := a64_width_mask is64 in
  let aa := N.land a mask in
  let bb := N.land b mask in
  if take_a then aa else N.lxor bb mask.

Definition a64_csneg_val
    (is64 : bool) (a b : N) (take_a : bool) : N :=
  let mask := a64_width_mask is64 in
  let aa := N.land a mask in
  let bb := N.land b mask in
  if take_a then aa
  else if is64 then a64_sub_x 0%N bb else a64_sub_w 0%N bb.

Definition a64_csel_val
    (is64 : bool) (inc : bool) (a b : N) (take_a : bool) : N :=
  let mask := a64_width_mask is64 in
  let aa := N.land a mask in
  let bb := N.land b mask in
  let bb' := if inc then N.land (N.add bb 1%N) mask else bb in
  if take_a then aa else bb'.

Definition a64_logic_shift_val
    (is64 : bool) (op : A64LogicOp) (invert : bool)
    (a b : N) (shift : A64ShiftOp) (amount : N) : N :=
  let mask := a64_width_mask is64 in
  let aa := N.land a mask in
  let bb := N.land (a64_shift_val is64 shift b amount) mask in
  let bb' := if invert then N.lxor bb mask else bb in
  a64_logic_eval op aa bb'.

Definition a64_signed_value (is64 : bool) (v : N) : Z :=
  let bits := if is64 then 64%N else 32%N in
  let mask := a64_width_mask is64 in
  let x := N.land v mask in
  let half := N.shiftl 1%N (N.sub bits 1%N) in
  if N.ltb x half
  then Z.of_N x
  else Z.sub (Z.of_N x) (Z.of_N (N.shiftl 1%N bits)).

Definition a64_adc_val
    (is64 is_sub : bool) (cf : bool) (a b : N) : N :=
  let mask := a64_width_mask is64 in
  let aa := N.land a mask in
  let bb0 := N.land b mask in
  let bb := if is_sub then N.lxor bb0 mask else bb0 in
  let c := if cf then 1%N else 0%N in
  N.land (N.add (N.add aa bb) c) mask.

Definition a64_adc_carry
    (is64 is_sub : bool) (cf : bool) (a b : N) : bool :=
  let mask := a64_width_mask is64 in
  let two := if is64 then a64_two64 else a64_two32 in
  let aa := N.land a mask in
  let bb0 := N.land b mask in
  let bb := if is_sub then N.lxor bb0 mask else bb0 in
  let c := if cf then 1%N else 0%N in
  N.leb two (N.add (N.add aa bb) c).

Definition a64_adc_overflow
    (is64 is_sub : bool) (cf : bool) (a b : N) : bool :=
  let mask := a64_width_mask is64 in
  let aa := N.land a mask in
  let bb0 := N.land b mask in
  let bb := if is_sub then N.lxor bb0 mask else bb0 in
  let c := if cf then 1%N else 0%N in
  let s := Z.add (Z.add (a64_signed_value is64 aa)
                         (a64_signed_value is64 bb))
                 (Z.of_N c) in
  let bound := Z.of_N (N.shiftl 1%N (if is64 then 63%N else 31%N)) in
  negb (andb (Z.leb (Z.opp bound) s) (Z.ltb s bound)).

Definition a64_add_or_sub_reg
    (is64 is_sub : bool) (a b : N) : N :=
  if is_sub
  then (if is64 then a64_sub_x a b else a64_sub_w a b)
  else (if is64 then a64_add_x a b else a64_add_w a b).

Definition a64_add_shift_val
    (is64 is_sub : bool) (a b : N)
    (shift : A64ShiftOp) (amount : N) : N :=
  let mask := a64_width_mask is64 in
  let aa := N.land a mask in
  let bb := N.land (a64_shift_val is64 shift b amount) mask in
  a64_add_or_sub_reg is64 is_sub aa bb.

Definition a64_bit_bool (v bit : N) : bool :=
  N.eqb (N.land (N.shiftr v bit) 1%N) 1%N.

Definition a64_sign_bit (is64 : bool) (v : N) : bool :=
  a64_bit_bool v (if is64 then 63%N else 31%N).

Definition a64_overflow_add
    (is64 : bool) (a b r : N) : bool :=
  let sa := a64_sign_bit is64 a in
  let sb := a64_sign_bit is64 b in
  let sr := a64_sign_bit is64 r in
  andb (Bool.eqb sa sb) (negb (Bool.eqb sa sr)).

Definition a64_overflow_sub
    (is64 : bool) (a b r : N) : bool :=
  let sa := a64_sign_bit is64 a in
  let sb := a64_sign_bit is64 b in
  let sr := a64_sign_bit is64 r in
  andb (negb (Bool.eqb sa sb)) (negb (Bool.eqb sa sr)).

Definition a64_cond_holds (cond : N) (s : A64State) : bool :=
  match N.to_nat cond with
  | 0%nat => a64_zf s
  | 1%nat => negb (a64_zf s)
  | 2%nat => a64_cf s
  | 3%nat => negb (a64_cf s)
  | 4%nat => a64_nf s
  | 5%nat => negb (a64_nf s)
  | 6%nat => a64_vf s
  | 7%nat => negb (a64_vf s)
  | 8%nat => andb (a64_cf s) (negb (a64_zf s))
  | 9%nat => orb (negb (a64_cf s)) (a64_zf s)
  | 10%nat => Bool.eqb (a64_nf s) (a64_vf s)
  | 11%nat => negb (Bool.eqb (a64_nf s) (a64_vf s))
  | 12%nat => andb (negb (a64_zf s))
                    (Bool.eqb (a64_nf s) (a64_vf s))
  | 13%nat => orb (a64_zf s)
                    (negb (Bool.eqb (a64_nf s) (a64_vf s)))
  | 14%nat => true
  | 15%nat => true
  | _ => false
  end.

Definition a64_exec (i : A64Instr) (s : A64State) : A64State :=
  match i with
  | a64_movz_w rd imm16 hw =>
      a64_set_reg s rd (a64_shift_imm16 imm16 hw a64_mask32)
  | a64_movk_w rd imm16 hw =>
      a64_set_reg s rd
        (a64_insert_imm16 (a64_reg s rd) imm16 hw a64_mask32)
  | a64_movn_w rd imm16 hw =>
      a64_set_reg s rd
        (N.lxor (a64_shift_imm16 imm16 hw a64_mask32) a64_mask32)
  | a64_add_w_imm rd rn imm12 =>
      a64_set_reg s rd
        (a64_add_w (a64_reg s rn) (N.land imm12 0xFFF%N))
  | a64_sub_w_imm rd rn imm12 =>
      a64_set_reg s rd
        (a64_sub_w (a64_reg s rn) (N.land imm12 0xFFF%N))
  | a64_subs_w_imm rd rn imm12 =>
      let a := N.land (a64_reg s rn) a64_mask32 in
      let b := N.land imm12 0xFFF%N in
      let v := a64_sub_w a b in
      let sres := if Nat.eqb rd 31 then s else a64_set_reg s rd v in
      a64_set_nzcv sres (N.eqb v 0%N) (N.leb b a)
        (a64_sign_bit false v) (a64_overflow_sub false a b v)
  | a64_add_x_imm rd rn imm12 =>
      a64_set_reg s rd
        (a64_add_x (a64_reg s rn) (N.land imm12 0xFFF%N))
  | a64_sub_x_imm rd rn imm12 =>
      a64_set_reg s rd
        (a64_sub_x (a64_reg s rn) (N.land imm12 0xFFF%N))
  | a64_ldr_w rt rn imm12 =>
      let addr := a64_offset_addr (a64_reg s rn) imm12 in
      a64_set_reg s rt (N.land (a64_mem s addr) a64_mask32)
  | a64_str_w rt rn imm12 =>
      let addr := a64_offset_addr (a64_reg s rn) imm12 in
      let v := N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask32 in
      let s1 := a64_set_mem s addr v in
      if N.eqb addr 0x09000000%N
      then a64_append_out s1 (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFF%N)
      else s1
  | a64_movz_x rd imm16 hw =>
      a64_set_reg s rd (a64_shift_imm16 imm16 hw a64_mask64)
  | a64_movk_x rd imm16 hw =>
      a64_set_reg s rd
        (a64_insert_imm16 (a64_reg s rd) imm16 hw a64_mask64)
  | a64_movn_x rd imm16 hw =>
      a64_set_reg s rd
        (N.lxor (a64_shift_imm16 imm16 hw a64_mask64) a64_mask64)
  | a64_ldr_x rt rn imm12 =>
      let addr := a64_offset_addr_x (a64_reg s rn) imm12 in
      a64_set_reg s rt (N.land (a64_mem s addr) a64_mask64)
  | a64_str_x rt rn imm12 =>
      let addr := a64_offset_addr_x (a64_reg s rn) imm12 in
      a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask64)
  | a64_br rn => a64_set_pc s (a64_reg s rn)
  | a64_blr rn =>
      a64_set_pc (a64_set_reg s 30 (N.add (a64_pc s) 4%N))
        (a64_reg s rn)
  | a64_b imm26 => a64_set_pc s (a64_rel_target (a64_pc s) imm26)
  | a64_bl imm26 =>
      a64_set_pc (a64_set_reg s 30 (N.add (a64_pc s) 4%N))
        (a64_rel_target (a64_pc s) imm26)
  | a64_add_x_imm_lsl12 rd rn imm12 =>
      a64_set_reg s rd
        (a64_add_x (a64_reg s rn)
           (N.shiftl (N.land imm12 0xFFF%N) 12))
  | a64_sub_x_imm_lsl12 rd rn imm12 =>
      a64_set_reg s rd
        (a64_sub_x (a64_reg s rn)
           (N.shiftl (N.land imm12 0xFFF%N) 12))
  | a64_mov_w_reg rd rm =>
      a64_set_reg s rd (N.land (a64_reg s rm) a64_mask32)
  | a64_mov_x_reg rd rm =>
      a64_set_reg s rd (N.land (a64_reg s rm) a64_mask64)
  | a64_cbz_w rt imm19 =>
      a64_set_pc s
        (if N.eqb (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask32) 0%N
         then a64_rel_target19 (a64_pc s) imm19
         else N.add (a64_pc s) 4%N)
  | a64_cbnz_w rt imm19 =>
      a64_set_pc s
        (if negb (N.eqb (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask32) 0%N)
         then a64_rel_target19 (a64_pc s) imm19
         else N.add (a64_pc s) 4%N)
  | a64_cbz_x rt imm19 =>
      a64_set_pc s
        (if N.eqb (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask64) 0%N
         then a64_rel_target19 (a64_pc s) imm19
         else N.add (a64_pc s) 4%N)
  | a64_cbnz_x rt imm19 =>
      a64_set_pc s
        (if negb (N.eqb (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask64) 0%N)
         then a64_rel_target19 (a64_pc s) imm19
         else N.add (a64_pc s) 4%N)
  | a64_b_cond cond imm19 =>
      a64_set_pc s
        (if a64_cond_holds cond s
         then a64_rel_target19 (a64_pc s) imm19
         else N.add (a64_pc s) 4%N)
  | a64_adr rd imm21 =>
      a64_set_reg s rd (a64_adr_target (a64_pc s) imm21)
  | a64_adrp rd imm21 =>
      a64_set_reg s rd (a64_adrp_target (a64_pc s) imm21)
  | a64_ldrb_w_post rt rn imm9 =>
      let addr := a64_reg s rn in
      let v := N.land (a64_mem s addr) 0xFF%N in
      let s1 := a64_set_reg s rt v in
      a64_set_reg s1 rn (a64_add_signed9 addr imm9)
  | a64_strb_w_post rt rn imm9 =>
      let addr := a64_reg s rn in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFF%N) in
      a64_set_reg s1 rn (a64_add_signed9 addr imm9)
  | a64_ldrh_w_post rt rn imm9 =>
      let addr := a64_reg s rn in
      let v := N.land (a64_mem s addr) 0xFFFF%N in
      let s1 := a64_set_reg s rt v in
      a64_set_reg s1 rn (a64_add_signed9 addr imm9)
  | a64_strh_w_post rt rn imm9 =>
      let addr := a64_reg s rn in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFFFF%N) in
      a64_set_reg s1 rn (a64_add_signed9 addr imm9)
  | a64_ldrb_w_pre rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      let v := N.land (a64_mem s addr) 0xFF%N in
      let s1 := a64_set_reg s rt v in
      a64_set_reg s1 rn addr
  | a64_strb_w_pre rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFF%N) in
      a64_set_reg s1 rn addr
  | a64_ldrh_w_pre rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      let v := N.land (a64_mem s addr) 0xFFFF%N in
      let s1 := a64_set_reg s rt v in
      a64_set_reg s1 rn addr
  | a64_strh_w_pre rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFFFF%N) in
      a64_set_reg s1 rn addr
  | a64_ldr_w_pre rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      let v := N.land (a64_mem s addr) a64_mask32 in
      let s1 := a64_set_reg s rt v in
      a64_set_reg s1 rn addr
  | a64_str_w_pre rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask32) in
      a64_set_reg s1 rn addr
  | a64_ldr_x_pre rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      let v := N.land (a64_mem s addr) a64_mask64 in
      let s1 := a64_set_reg s rt v in
      a64_set_reg s1 rn addr
  | a64_str_x_pre rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask64) in
      a64_set_reg s1 rn addr
  | a64_ldurb_w rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      a64_set_reg s rt (N.land (a64_mem s addr) 0xFF%N)
  | a64_sturb_w rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFF%N)
  | a64_ldurh_w rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      a64_set_reg s rt (N.land (a64_mem s addr) 0xFFFF%N)
  | a64_sturh_w rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFFFF%N)
  | a64_ldur_w rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      a64_set_reg s rt (N.land (a64_mem s addr) a64_mask32)
  | a64_stur_w rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask32)
  | a64_ldur_x rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      a64_set_reg s rt (N.land (a64_mem s addr) a64_mask64)
  | a64_stur_x rt rn imm9 =>
      let addr := a64_add_signed9 (a64_reg s rn) imm9 in
      a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask64)
  | a64_stp_x rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 3%N (a64_reg s rn) imm7 in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt1 31 then 0%N else a64_reg s rt1)) a64_mask64) in
      a64_set_mem s1 (N.add addr 8%N)
        (N.land ((if Nat.eqb rt2 31 then 0%N else a64_reg s rt2)) a64_mask64)
  | a64_ldp_x rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 3%N (a64_reg s rn) imm7 in
      let v1 := N.land (a64_mem s addr) a64_mask64 in
      let v2 := N.land (a64_mem s (N.add addr 8%N)) a64_mask64 in
      a64_set_reg (a64_set_reg s rt1 v1) rt2 v2
  | a64_stp_w rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 2%N (a64_reg s rn) imm7 in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt1 31 then 0%N else a64_reg s rt1)) a64_mask32) in
      a64_set_mem s1 (N.add addr 4%N)
        (N.land ((if Nat.eqb rt2 31 then 0%N else a64_reg s rt2)) a64_mask32)
  | a64_ldp_w rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 2%N (a64_reg s rn) imm7 in
      let v1 := N.land (a64_mem s addr) a64_mask32 in
      let v2 := N.land (a64_mem s (N.add addr 4%N)) a64_mask32 in
      a64_set_reg (a64_set_reg s rt1 v1) rt2 v2
  | a64_stp_x_pre rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 3%N (a64_reg s rn) imm7 in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt1 31 then 0%N else a64_reg s rt1)) a64_mask64) in
      let s2 := a64_set_mem s1 (N.add addr 8%N)
        (N.land ((if Nat.eqb rt2 31 then 0%N else a64_reg s rt2)) a64_mask64) in
      a64_set_reg s2 rn addr
  | a64_ldp_x_pre rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 3%N (a64_reg s rn) imm7 in
      let v1 := N.land (a64_mem s addr) a64_mask64 in
      let v2 := N.land (a64_mem s (N.add addr 8%N)) a64_mask64 in
      a64_set_reg (a64_set_reg (a64_set_reg s rt1 v1) rt2 v2) rn addr
  | a64_stp_w_pre rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 2%N (a64_reg s rn) imm7 in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt1 31 then 0%N else a64_reg s rt1)) a64_mask32) in
      let s2 := a64_set_mem s1 (N.add addr 4%N)
        (N.land ((if Nat.eqb rt2 31 then 0%N else a64_reg s rt2)) a64_mask32) in
      a64_set_reg s2 rn addr
  | a64_ldp_w_pre rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 2%N (a64_reg s rn) imm7 in
      let v1 := N.land (a64_mem s addr) a64_mask32 in
      let v2 := N.land (a64_mem s (N.add addr 4%N)) a64_mask32 in
      a64_set_reg (a64_set_reg (a64_set_reg s rt1 v1) rt2 v2) rn addr
  | a64_stp_x_post rt1 rt2 rn imm7 =>
      let addr := a64_reg s rn in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt1 31 then 0%N else a64_reg s rt1)) a64_mask64) in
      let s2 := a64_set_mem s1 (N.add addr 8%N)
        (N.land ((if Nat.eqb rt2 31 then 0%N else a64_reg s rt2)) a64_mask64) in
      a64_set_reg s2 rn (a64_add_signed7_scaled 3%N addr imm7)
  | a64_ldp_x_post rt1 rt2 rn imm7 =>
      let addr := a64_reg s rn in
      let v1 := N.land (a64_mem s addr) a64_mask64 in
      let v2 := N.land (a64_mem s (N.add addr 8%N)) a64_mask64 in
      let s1 := a64_set_reg (a64_set_reg s rt1 v1) rt2 v2 in
      a64_set_reg s1 rn (a64_add_signed7_scaled 3%N addr imm7)
  | a64_stp_w_post rt1 rt2 rn imm7 =>
      let addr := a64_reg s rn in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt1 31 then 0%N else a64_reg s rt1)) a64_mask32) in
      let s2 := a64_set_mem s1 (N.add addr 4%N)
        (N.land ((if Nat.eqb rt2 31 then 0%N else a64_reg s rt2)) a64_mask32) in
      a64_set_reg s2 rn (a64_add_signed7_scaled 2%N addr imm7)
  | a64_ldp_w_post rt1 rt2 rn imm7 =>
      let addr := a64_reg s rn in
      let v1 := N.land (a64_mem s addr) a64_mask32 in
      let v2 := N.land (a64_mem s (N.add addr 4%N)) a64_mask32 in
      let s1 := a64_set_reg (a64_set_reg s rt1 v1) rt2 v2 in
      a64_set_reg s1 rn (a64_add_signed7_scaled 2%N addr imm7)
  | a64_stnp_x rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 3%N (a64_reg s rn) imm7 in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt1 31 then 0%N else a64_reg s rt1)) a64_mask64) in
      a64_set_mem s1 (N.add addr 8%N)
        (N.land ((if Nat.eqb rt2 31 then 0%N else a64_reg s rt2)) a64_mask64)
  | a64_ldnp_x rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 3%N (a64_reg s rn) imm7 in
      let v1 := N.land (a64_mem s addr) a64_mask64 in
      let v2 := N.land (a64_mem s (N.add addr 8%N)) a64_mask64 in
      a64_set_reg (a64_set_reg s rt1 v1) rt2 v2
  | a64_stnp_w rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 2%N (a64_reg s rn) imm7 in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt1 31 then 0%N else a64_reg s rt1)) a64_mask32) in
      a64_set_mem s1 (N.add addr 4%N)
        (N.land ((if Nat.eqb rt2 31 then 0%N else a64_reg s rt2)) a64_mask32)
  | a64_ldnp_w rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 2%N (a64_reg s rn) imm7 in
      let v1 := N.land (a64_mem s addr) a64_mask32 in
      let v2 := N.land (a64_mem s (N.add addr 4%N)) a64_mask32 in
      a64_set_reg (a64_set_reg s rt1 v1) rt2 v2
  | a64_ldpsw_x rt1 rt2 rn imm7 =>
      let addr := a64_add_signed7_scaled 2%N (a64_reg s rn) imm7 in
      let v1 := a64_sext_to true 32%N (a64_mem s addr) in
      let v2 := a64_sext_to true 32%N (a64_mem s (N.add addr 4%N)) in
      a64_set_reg (a64_set_reg s rt1 v1) rt2 v2
  | a64_ldr_w_post rt rn imm9 =>
      let addr := a64_reg s rn in
      let v := N.land (a64_mem s addr) a64_mask32 in
      let s1 := a64_set_reg s rt v in
      a64_set_reg s1 rn (a64_add_signed9 addr imm9)
  | a64_str_w_post rt rn imm9 =>
      let addr := a64_reg s rn in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask32) in
      a64_set_reg s1 rn (a64_add_signed9 addr imm9)
  | a64_ldr_x_post rt rn imm9 =>
      let addr := a64_reg s rn in
      let v := N.land (a64_mem s addr) a64_mask64 in
      let s1 := a64_set_reg s rt v in
      a64_set_reg s1 rn (a64_add_signed9 addr imm9)
  | a64_str_x_post rt rn imm9 =>
      let addr := a64_reg s rn in
      let s1 := a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask64) in
      a64_set_reg s1 rn (a64_add_signed9 addr imm9)
  | a64_ldrb_w rt rn imm12 =>
      let addr := a64_offset_addr_byte (a64_reg s rn) imm12 in
      a64_set_reg s rt (N.land (a64_mem s addr) 0xFF%N)
  | a64_strb_w rt rn imm12 =>
      let addr := a64_offset_addr_byte (a64_reg s rn) imm12 in
      let v := N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFF%N in
      a64_store_byte s addr v
  | a64_ldrh_w rt rn imm12 =>
      let addr := a64_offset_addr_half (a64_reg s rn) imm12 in
      a64_set_reg s rt (N.land (a64_mem s addr) 0xFFFF%N)
  | a64_strh_w rt rn imm12 =>
      let addr := a64_offset_addr_half (a64_reg s rn) imm12 in
      a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFFFF%N)
  | a64_ldrsb_w rt rn imm12 =>
      let addr := a64_offset_addr_byte (a64_reg s rn) imm12 in
      a64_set_reg s rt (a64_sext_to false 8%N (a64_mem s addr))
  | a64_ldrsb_x rt rn imm12 =>
      let addr := a64_offset_addr_byte (a64_reg s rn) imm12 in
      a64_set_reg s rt (a64_sext_to true 8%N (a64_mem s addr))
  | a64_ldrsh_w rt rn imm12 =>
      let addr := a64_offset_addr_half (a64_reg s rn) imm12 in
      a64_set_reg s rt (a64_sext_to false 16%N (a64_mem s addr))
  | a64_ldrsh_x rt rn imm12 =>
      let addr := a64_offset_addr_half (a64_reg s rn) imm12 in
      a64_set_reg s rt (a64_sext_to true 16%N (a64_mem s addr))
  | a64_ldrsw_x rt rn imm12 =>
      let addr := a64_offset_addr (a64_reg s rn) imm12 in
      a64_set_reg s rt (a64_sext_to true 32%N (a64_mem s addr))
  | a64_ldrh_w_idx rt rn rm =>
      let addr := a64_idx_addr_scaled 1%N (a64_reg s rn) (a64_reg s rm) in
      a64_set_reg s rt (N.land (a64_mem s addr) 0xFFFF%N)
  | a64_strh_w_idx rt rn rm =>
      let addr := a64_idx_addr_scaled 1%N (a64_reg s rn) (a64_reg s rm) in
      a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFFFF%N)
  | a64_ldrb_w_idx rt rn rm =>
      let addr := a64_idx_addr_scaled 0%N (a64_reg s rn) (a64_reg s rm) in
      a64_set_reg s rt (N.land (a64_mem s addr) 0xFF%N)
  | a64_strb_w_idx rt rn rm =>
      let addr := a64_idx_addr_scaled 0%N (a64_reg s rn) (a64_reg s rm) in
      a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) 0xFF%N)
  | a64_ldrsb_w_idx rt rn rm =>
      let addr := a64_idx_addr_scaled 0%N (a64_reg s rn) (a64_reg s rm) in
      a64_set_reg s rt (a64_sext_to false 8%N (a64_mem s addr))
  | a64_ldrsb_x_idx rt rn rm =>
      let addr := a64_idx_addr_scaled 0%N (a64_reg s rn) (a64_reg s rm) in
      a64_set_reg s rt (a64_sext_to true 8%N (a64_mem s addr))
  | a64_ldrsh_w_idx rt rn rm =>
      let addr := a64_idx_addr_scaled 1%N (a64_reg s rn) (a64_reg s rm) in
      a64_set_reg s rt (a64_sext_to false 16%N (a64_mem s addr))
  | a64_ldrsh_x_idx rt rn rm =>
      let addr := a64_idx_addr_scaled 1%N (a64_reg s rn) (a64_reg s rm) in
      a64_set_reg s rt (a64_sext_to true 16%N (a64_mem s addr))
  | a64_ldrsw_x_idx rt rn rm =>
      let addr := a64_idx_addr_scaled 2%N (a64_reg s rn) (a64_reg s rm) in
      a64_set_reg s rt (a64_sext_to true 32%N (a64_mem s addr))
  | a64_ldr_w_idx rt rn rm =>
      let addr := a64_idx_addr false (a64_reg s rn) (a64_reg s rm) in
      a64_set_reg s rt (N.land (a64_mem s addr) a64_mask32)
  | a64_str_w_idx rt rn rm =>
      let addr := a64_idx_addr false (a64_reg s rn) (a64_reg s rm) in
      a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask32)
  | a64_ldr_x_idx rt rn rm =>
      let addr := a64_idx_addr true (a64_reg s rn) (a64_reg s rm) in
      a64_set_reg s rt (N.land (a64_mem s addr) a64_mask64)
  | a64_str_x_idx rt rn rm =>
      let addr := a64_idx_addr true (a64_reg s rn) (a64_reg s rm) in
      a64_set_mem s addr (N.land ((if Nat.eqb rt 31 then 0%N else a64_reg s rt)) a64_mask64)
  | a64_logic_reg is64 op rd rn rm =>
      let mask := a64_width_mask is64 in
      let a := N.land ((if Nat.eqb rn 31 then 0%N else a64_reg s rn)) mask in
      let b := N.land ((if Nat.eqb rm 31 then 0%N else a64_reg s rm)) mask in
      let v := a64_logic_eval op a b in
      let sres := if Nat.eqb rd 31 then s else a64_set_reg s rd v in
      match op with
      | a64_op_ands =>
          a64_set_nzcv sres (N.eqb v 0%N) false
            (a64_sign_bit is64 v) false
      | _ => sres
      end
  | a64_csel is64 inc rd rn rm cond =>
      a64_set_reg s rd
        (a64_csel_val is64 inc ((if Nat.eqb rn 31 then 0%N else a64_reg s rn)) ((if Nat.eqb rm 31 then 0%N else a64_reg s rm))
          (a64_cond_holds cond s))
  | a64_csinv is64 rd rn rm cond =>
      a64_set_reg s rd
        (a64_csinv_val is64 ((if Nat.eqb rn 31 then 0%N else a64_reg s rn)) ((if Nat.eqb rm 31 then 0%N else a64_reg s rm))
          (a64_cond_holds cond s))
  | a64_csneg is64 rd rn rm cond =>
      a64_set_reg s rd
        (a64_csneg_val is64 ((if Nat.eqb rn 31 then 0%N else a64_reg s rn)) ((if Nat.eqb rm 31 then 0%N else a64_reg s rm))
          (a64_cond_holds cond s))
  | a64_logic_shift is64 op invert rd rn rm shift amount =>
      let v := a64_logic_shift_val is64 op invert
        ((if Nat.eqb rn 31 then 0%N else a64_reg s rn)) ((if Nat.eqb rm 31 then 0%N else a64_reg s rm)) shift amount in
      let sres := if Nat.eqb rd 31 then s else a64_set_reg s rd v in
      match op with
      | a64_op_ands =>
          a64_set_nzcv sres (N.eqb v 0%N) false
            (a64_sign_bit is64 v) false
      | _ => sres
      end
  | a64_add_reg is64 is_sub rd rn rm =>
      let mask := a64_width_mask is64 in
      let a := N.land (a64_reg s rn) mask in
      let b := N.land (a64_reg s rm) mask in
      a64_set_reg s rd (a64_add_or_sub_reg is64 is_sub a b)
  | a64_add_shift is64 is_sub rd rn rm shift amount =>
      a64_set_reg s rd
        (a64_add_shift_val is64 is_sub (a64_reg s rn) (a64_reg s rm)
          shift amount)
  | a64_adc is64 is_sub setflags rd rn rm =>
      let r := a64_adc_val is64 is_sub (a64_cf s)
        (a64_reg s rn) (a64_reg s rm) in
      let sres := if Nat.eqb rd 31 then s else a64_set_reg s rd r in
      if setflags
      then
        let cf := a64_adc_carry is64 is_sub (a64_cf s)
          (a64_reg s rn) (a64_reg s rm) in
        let vf := a64_adc_overflow is64 is_sub (a64_cf s)
          (a64_reg s rn) (a64_reg s rm) in
        a64_set_nzcv sres (N.eqb r 0%N) cf (a64_sign_bit is64 r) vf
      else sres
  | a64_adds_reg is64 is_sub rd rn rm =>
      let mask := a64_width_mask is64 in
      let a := N.land (a64_reg s rn) mask in
      let b := N.land (a64_reg s rm) mask in
      let raw := N.add a b in
      let res := a64_add_or_sub_reg is64 is_sub a b in
      let carry :=
        if is_sub then N.leb b a
        else N.leb (if is64 then a64_two64 else a64_two32) raw in
      let sres := if Nat.eqb rd 31 then s else a64_set_reg s rd res in
      let nf := a64_sign_bit is64 res in
      let vf :=
        if is_sub then a64_overflow_sub is64 a b res
        else a64_overflow_add is64 a b res in
      a64_set_nzcv sres (N.eqb res 0%N) carry nf vf
  | a64_adds_shift is64 is_sub rd rn rm shift amount =>
      let mask := a64_width_mask is64 in
      let a := N.land (a64_reg s rn) mask in
      let b := N.land (a64_shift_val is64 shift (a64_reg s rm) amount) mask in
      let raw := N.add a b in
      let res := a64_add_or_sub_reg is64 is_sub a b in
      let carry :=
        if is_sub then N.leb b a
        else N.leb (if is64 then a64_two64 else a64_two32) raw in
      let sres := if Nat.eqb rd 31 then s else a64_set_reg s rd res in
      let nf := a64_sign_bit is64 res in
      let vf :=
        if is_sub then a64_overflow_sub is64 a b res
        else a64_overflow_add is64 a b res in
      a64_set_nzcv sres (N.eqb res 0%N) carry nf vf
  | a64_mul_reg is64 rd rn rm =>
      let mask := a64_width_mask is64 in
      let a := N.land (a64_reg s rn) mask in
      let b := N.land (a64_reg s rm) mask in
      a64_set_reg s rd (N.land (N.mul a b) mask)
  | a64_madd is64 rd rn rm ra =>
      a64_set_reg s rd
        (a64_madd_val is64 (a64_reg s rn) (a64_reg s rm) (a64_reg s ra))
  | a64_msub is64 rd rn rm ra =>
      a64_set_reg s rd
        (a64_msub_val is64 (a64_reg s rn) (a64_reg s rm) (a64_reg s ra))
  | a64_udiv is64 rd rn rm =>
      a64_set_reg s rd
        (a64_udiv_val is64 (a64_reg s rn) (a64_reg s rm))
  | a64_sdiv is64 rd rn rm =>
      a64_set_reg s rd
        (a64_sdiv_val is64 (a64_reg s rn) (a64_reg s rm))
  | a64_neg_reg is64 rd rm =>
      let mask := a64_width_mask is64 in
      let b := N.land (a64_reg s rm) mask in
      a64_set_reg s rd
        (if is64 then a64_sub_x 0%N b else a64_sub_w 0%N b)
  | a64_ubfx is64 rd rn lsb width =>
      a64_set_reg s rd (a64_ubfx_val is64 (a64_reg s rn) lsb width)
  | a64_sbfx is64 rd rn lsb width =>
      a64_set_reg s rd (a64_sbfx_val is64 (a64_reg s rn) lsb width)
  | a64_shift_reg is64 op rd rn rm =>
      a64_set_reg s rd
        (a64_shift_val is64 op (a64_reg s rn) (a64_reg s rm))
  | a64_ror_reg is64 rd rn rm =>
      a64_set_reg s rd
        (a64_ror_val is64 (a64_reg s rn) (a64_reg s rm))
  | a64_shift_imm is64 op rd rn sh =>
      a64_set_reg s rd
        (a64_shift_val is64 op (a64_reg s rn) sh)
  | a64_rev16 is64 rd rn =>
      a64_set_reg s rd
        (if is64 then a64_rev16_x_val (a64_reg s rn)
                  else a64_rev16_w_val (a64_reg s rn))
  | a64_rev is64 rd rn =>
      a64_set_reg s rd
        (if is64 then a64_rev_x_val (a64_reg s rn)
                  else a64_rev_w_val (a64_reg s rn))
  | a64_mrs_cntfrq rt => a64_set_reg s rt (a64_cntfrq s)
  | a64_mrs_cntvct rt => a64_set_reg s rt (a64_cntvct s)
  | a64_nop => s
  | a64_wfi => a64_set_halted s true
  | a64_ret => a64_set_pc s (a64_reg s 30)
  end.

Lemma a64_set_reg_same :
  forall s r v,
    a64_reg (a64_set_reg s r v) r = v.
Proof.
  intros s r v. unfold a64_set_reg. cbn.
  rewrite Nat.eqb_refl. reflexivity.
Qed.

Lemma a64_set_reg_other :
  forall s r v i,
    i <> r ->
    a64_reg (a64_set_reg s r v) i = a64_reg s i.
Proof.
  intros s r v i Hne. unfold a64_set_reg. cbn.
  destruct (Nat.eqb i r) eqn:E.
  - exfalso. apply Hne. apply Nat.eqb_eq. exact E.
  - reflexivity.
Qed.

Lemma a64_set_mem_same :
  forall s a v,
    a64_mem (a64_set_mem s a v) a = v.
Proof.
  intros s a v. unfold a64_set_mem. cbn.
  assert (H : N.eqb a a = true) by (apply N.eqb_eq; reflexivity).
  rewrite H. reflexivity.
Qed.

Lemma a64_set_mem_other :
  forall s a v x,
    x <> a ->
    a64_mem (a64_set_mem s a v) x = a64_mem s x.
Proof.
  intros s a v x Hne. unfold a64_set_mem. cbn.
  destruct (N.eqb x a) eqn:E.
  - exfalso. apply Hne. apply N.eqb_eq. exact E.
  - reflexivity.
Qed.

Lemma a64_exec_movz_w_reg :
  forall s rd imm16 hw,
    a64_reg (a64_exec (a64_movz_w rd imm16 hw) s) rd =
    a64_shift_imm16 imm16 hw a64_mask32.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_add_w_reg :
  forall s rd rn imm12,
    a64_reg (a64_exec (a64_add_w_imm rd rn imm12) s) rd =
    a64_add_w (a64_reg s rn) (N.land imm12 0xFFF%N).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldr_w_reg :
  forall s rt rn imm12,
    a64_reg (a64_exec (a64_ldr_w rt rn imm12) s) rt =
    N.land (a64_mem s (a64_offset_addr (a64_reg s rn) imm12))
      a64_mask32.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_append_out_mem :
  forall s v, a64_mem (a64_append_out s v) = a64_mem s.
Proof. intros. reflexivity. Qed.

Lemma a64_store_byte_mem_eq :
  forall s addr v,
    a64_mem (a64_store_byte s addr v) addr = v.
Proof.
  intros s addr v.
  unfold a64_store_byte.
  destruct (N.eqb addr 0x09000000%N) eqn:E.
  - rewrite a64_append_out_mem. apply a64_set_mem_same.
  - apply a64_set_mem_same.
Qed.

Lemma a64_store_byte_other :
  forall s addr v x,
    x <> addr ->
    a64_mem (a64_store_byte s addr v) x = a64_mem s x.
Proof.
  intros s addr v x Hne.
  unfold a64_store_byte.
  destruct (N.eqb addr 0x09000000%N) eqn:E.
  - rewrite a64_append_out_mem. apply a64_set_mem_other. exact Hne.
  - apply a64_set_mem_other. exact Hne.
Qed.

Lemma a64_exec_ldurb_w_reg :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldurb_w rt rn imm9) s) rt =
    N.land (a64_mem s (a64_add_signed9 (a64_reg s rn) imm9)) 0xFF%N.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_sturb_w_mem :
  forall s rt rn imm9,
    a64_mem (a64_exec (a64_sturb_w rt rn imm9) s)
      (a64_add_signed9 (a64_reg s rn) imm9) =
    N.land (a64_read_zr s rt) 0xFF%N.
Proof. intros. unfold a64_exec. apply a64_set_mem_same. Qed.

Lemma a64_exec_ldurh_w_reg :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldurh_w rt rn imm9) s) rt =
    N.land (a64_mem s (a64_add_signed9 (a64_reg s rn) imm9)) 0xFFFF%N.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_sturh_w_mem :
  forall s rt rn imm9,
    a64_mem (a64_exec (a64_sturh_w rt rn imm9) s)
      (a64_add_signed9 (a64_reg s rn) imm9) =
    N.land (a64_read_zr s rt) 0xFFFF%N.
Proof. intros. unfold a64_exec. apply a64_set_mem_same. Qed.

Lemma a64_exec_ldur_w_reg :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldur_w rt rn imm9) s) rt =
    N.land (a64_mem s (a64_add_signed9 (a64_reg s rn) imm9)) a64_mask32.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_stur_w_mem :
  forall s rt rn imm9,
    a64_mem (a64_exec (a64_stur_w rt rn imm9) s)
      (a64_add_signed9 (a64_reg s rn) imm9) =
    N.land (a64_read_zr s rt) a64_mask32.
Proof. intros. unfold a64_exec. apply a64_set_mem_same. Qed.

Lemma a64_exec_ldur_x_reg :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldur_x rt rn imm9) s) rt =
    N.land (a64_mem s (a64_add_signed9 (a64_reg s rn) imm9)) a64_mask64.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_stur_x_mem :
  forall s rt rn imm9,
    a64_mem (a64_exec (a64_stur_x rt rn imm9) s)
      (a64_add_signed9 (a64_reg s rn) imm9) =
    N.land (a64_read_zr s rt) a64_mask64.
Proof. intros. unfold a64_exec. apply a64_set_mem_same. Qed.

Lemma a64_exec_ldrb_w_pre_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldrb_w_pre rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_strb_w_pre_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_strb_w_pre rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_ldrh_w_pre_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldrh_w_pre rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_strh_w_pre_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_strh_w_pre rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_ldr_w_pre_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldr_w_pre rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_str_w_pre_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_str_w_pre rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_ldr_x_pre_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldr_x_pre rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_str_x_pre_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_str_x_pre rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_strb_w_post_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_strb_w_post rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrh_w_post_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldrh_w_post rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_strh_w_post_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_strh_w_post rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_adrp_reg :
  forall s rd imm21,
    a64_reg (a64_exec (a64_adrp rd imm21) s) rd =
    a64_adrp_target (a64_pc s) imm21.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_ldr_w_post_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldr_w_post rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_str_w_post_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_str_w_post rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldr_x_post_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_ldr_x_post rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_str_x_post_rn :
  forall s rt rn imm9,
    a64_reg (a64_exec (a64_str_x_post rt rn imm9) s) rn =
    a64_add_signed9 (a64_reg s rn) imm9.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrb_w_reg :
  forall s rt rn imm12,
    a64_reg (a64_exec (a64_ldrb_w rt rn imm12) s) rt =
    N.land (a64_mem s (a64_offset_addr_byte (a64_reg s rn) imm12))
      0xFF%N.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_strb_w_mem :
  forall s rt rn imm12,
    a64_mem (a64_exec (a64_strb_w rt rn imm12) s)
        (a64_offset_addr_byte (a64_reg s rn) imm12) =
    N.land (a64_read_zr s rt) 0xFF%N.
Proof.
  intros. unfold a64_exec. apply a64_store_byte_mem_eq.
Qed.

Lemma a64_exec_ldrh_w_reg :
  forall s rt rn imm12,
    a64_reg (a64_exec (a64_ldrh_w rt rn imm12) s) rt =
    N.land (a64_mem s (a64_offset_addr_half (a64_reg s rn) imm12))
      0xFFFF%N.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_strh_w_mem :
  forall s rt rn imm12,
    a64_mem (a64_exec (a64_strh_w rt rn imm12) s)
        (a64_offset_addr_half (a64_reg s rn) imm12) =
    N.land (a64_read_zr s rt) 0xFFFF%N.
Proof.
  intros. unfold a64_exec. apply a64_set_mem_same.
Qed.

Lemma a64_exec_ldrsb_w_reg :
  forall s rt rn imm12,
    a64_reg (a64_exec (a64_ldrsb_w rt rn imm12) s) rt =
    a64_sext_to false 8%N
      (a64_mem s (a64_offset_addr_byte (a64_reg s rn) imm12)).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrsb_x_reg :
  forall s rt rn imm12,
    a64_reg (a64_exec (a64_ldrsb_x rt rn imm12) s) rt =
    a64_sext_to true 8%N
      (a64_mem s (a64_offset_addr_byte (a64_reg s rn) imm12)).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrsh_w_reg :
  forall s rt rn imm12,
    a64_reg (a64_exec (a64_ldrsh_w rt rn imm12) s) rt =
    a64_sext_to false 16%N
      (a64_mem s (a64_offset_addr_half (a64_reg s rn) imm12)).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrsh_x_reg :
  forall s rt rn imm12,
    a64_reg (a64_exec (a64_ldrsh_x rt rn imm12) s) rt =
    a64_sext_to true 16%N
      (a64_mem s (a64_offset_addr_half (a64_reg s rn) imm12)).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrsw_x_reg :
  forall s rt rn imm12,
    a64_reg (a64_exec (a64_ldrsw_x rt rn imm12) s) rt =
    a64_sext_to true 32%N
      (a64_mem s (a64_offset_addr (a64_reg s rn) imm12)).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrh_w_idx_reg :
  forall s rt rn rm,
    a64_reg (a64_exec (a64_ldrh_w_idx rt rn rm) s) rt =
    N.land (a64_mem s
      (a64_idx_addr_scaled 1%N (a64_reg s rn) (a64_reg s rm)))
      0xFFFF%N.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_strh_w_idx_mem :
  forall s rt rn rm,
    a64_mem (a64_exec (a64_strh_w_idx rt rn rm) s)
        (a64_idx_addr_scaled 1%N (a64_reg s rn) (a64_reg s rm)) =
    N.land (a64_read_zr s rt) 0xFFFF%N.
Proof.
  intros. unfold a64_exec. apply a64_set_mem_same.
Qed.

Lemma a64_exec_ldrsb_w_idx_reg :
  forall s rt rn rm,
    a64_reg (a64_exec (a64_ldrsb_w_idx rt rn rm) s) rt =
    a64_sext_to false 8%N
      (a64_mem s
        (a64_idx_addr_scaled 0%N (a64_reg s rn) (a64_reg s rm))).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrsb_x_idx_reg :
  forall s rt rn rm,
    a64_reg (a64_exec (a64_ldrsb_x_idx rt rn rm) s) rt =
    a64_sext_to true 8%N
      (a64_mem s
        (a64_idx_addr_scaled 0%N (a64_reg s rn) (a64_reg s rm))).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrsh_w_idx_reg :
  forall s rt rn rm,
    a64_reg (a64_exec (a64_ldrsh_w_idx rt rn rm) s) rt =
    a64_sext_to false 16%N
      (a64_mem s
        (a64_idx_addr_scaled 1%N (a64_reg s rn) (a64_reg s rm))).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrsh_x_idx_reg :
  forall s rt rn rm,
    a64_reg (a64_exec (a64_ldrsh_x_idx rt rn rm) s) rt =
    a64_sext_to true 16%N
      (a64_mem s
        (a64_idx_addr_scaled 1%N (a64_reg s rn) (a64_reg s rm))).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrsw_x_idx_reg :
  forall s rt rn rm,
    a64_reg (a64_exec (a64_ldrsw_x_idx rt rn rm) s) rt =
    a64_sext_to true 32%N
      (a64_mem s
        (a64_idx_addr_scaled 2%N (a64_reg s rn) (a64_reg s rm))).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ldrb_w_idx_reg :
  forall s rt rn rm,
    a64_reg (a64_exec (a64_ldrb_w_idx rt rn rm) s) rt =
    N.land (a64_mem s
      (a64_idx_addr_scaled 0%N (a64_reg s rn) (a64_reg s rm)))
      0xFF%N.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_strb_w_idx_mem :
  forall s rt rn rm,
    a64_mem (a64_exec (a64_strb_w_idx rt rn rm) s)
        (a64_idx_addr_scaled 0%N (a64_reg s rn) (a64_reg s rm)) =
    N.land (a64_read_zr s rt) 0xFF%N.
Proof.
  intros. unfold a64_exec. apply a64_set_mem_same.
Qed.

Lemma a64_exec_ldr_w_idx_reg :
  forall s rt rn rm,
    a64_reg (a64_exec (a64_ldr_w_idx rt rn rm) s) rt =
    N.land (a64_mem s (a64_idx_addr false (a64_reg s rn) (a64_reg s rm)))
      a64_mask32.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_str_w_idx_mem :
  forall s rt rn rm,
    a64_mem (a64_exec (a64_str_w_idx rt rn rm) s)
        (a64_idx_addr false (a64_reg s rn) (a64_reg s rm)) =
    N.land (a64_read_zr s rt) a64_mask32.
Proof.
  intros. unfold a64_exec. apply a64_set_mem_same.
Qed.

Lemma a64_exec_ldr_x_idx_reg :
  forall s rt rn rm,
    a64_reg (a64_exec (a64_ldr_x_idx rt rn rm) s) rt =
    N.land (a64_mem s (a64_idx_addr true (a64_reg s rn) (a64_reg s rm)))
      a64_mask64.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_str_x_idx_mem :
  forall s rt rn rm,
    a64_mem (a64_exec (a64_str_x_idx rt rn rm) s)
        (a64_idx_addr true (a64_reg s rn) (a64_reg s rm)) =
    N.land (a64_read_zr s rt) a64_mask64.
Proof.
  intros. unfold a64_exec. apply a64_set_mem_same.
Qed.

Lemma a64_exec_ldr_x_reg :
  forall s rt rn imm12,
    a64_reg (a64_exec (a64_ldr_x rt rn imm12) s) rt =
    N.land
      (a64_mem s (a64_offset_addr_x (a64_reg s rn) imm12))
      a64_mask64.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_str_x_mem :
  forall s rt rn imm12,
    a64_mem (a64_exec (a64_str_x rt rn imm12) s)
      (a64_offset_addr_x (a64_reg s rn) imm12) =
    N.land (a64_read_zr s rt) a64_mask64.
Proof.
  intros. unfold a64_exec. apply a64_set_mem_same.
Qed.

Lemma a64_exec_str_w_mem :
  forall s rt rn imm12,
    a64_mem (a64_exec (a64_str_w rt rn imm12) s)
        (a64_offset_addr (a64_reg s rn) imm12) =
    N.land (a64_read_zr s rt) a64_mask32.
Proof.
  intros s rt rn imm12.
  unfold a64_exec. cbn zeta.
  destruct (N.eqb (a64_offset_addr (a64_reg s rn) imm12) 0x09000000%N).
  - rewrite a64_append_out_mem. apply a64_set_mem_same.
  - apply a64_set_mem_same.
Qed.

Lemma a64_exec_ubfx_reg :
  forall s is64 rd rn lsb width,
    a64_reg (a64_exec (a64_ubfx is64 rd rn lsb width) s) rd =
    a64_ubfx_val is64 (a64_reg s rn) lsb width.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_csinv_reg :
  forall s is64 rd rn rm cond,
    a64_reg (a64_exec (a64_csinv is64 rd rn rm cond) s) rd =
    a64_csinv_val is64 (a64_read_zr s rn) (a64_read_zr s rm)
      (a64_cond_holds cond s).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_csneg_reg :
  forall s is64 rd rn rm cond,
    a64_reg (a64_exec (a64_csneg is64 rd rn rm cond) s) rd =
    a64_csneg_val is64 (a64_read_zr s rn) (a64_read_zr s rm)
      (a64_cond_holds cond s).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_csel_reg :
  forall s is64 inc rd rn rm cond,
    a64_reg (a64_exec (a64_csel is64 inc rd rn rm cond) s) rd =
    a64_csel_val is64 inc (a64_read_zr s rn) (a64_read_zr s rm)
      (a64_cond_holds cond s).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_adc_reg :
  forall s is64 is_sub rd rn rm,
    (rd < 31)%nat ->
    a64_reg (a64_exec (a64_adc is64 is_sub false rd rn rm) s) rd =
    a64_adc_val is64 is_sub (a64_cf s) (a64_reg s rn) (a64_reg s rm).
Proof.
  intros s is64 is_sub rd rn rm Hlt.
  unfold a64_exec.
  assert (Hneq : Nat.eqb rd 31 = false).
  { apply Nat.eqb_neq. lia. }
  cbn zeta. rewrite Hneq. cbn zeta.
  unfold a64_set_reg. cbn. rewrite Nat.eqb_refl. reflexivity.
Qed.

Lemma a64_exec_adds_shift_reg :
  forall s is64 is_sub rd rn rm shift amount,
    (rd < 31)%nat ->
    a64_reg (a64_exec
      (a64_adds_shift is64 is_sub rd rn rm shift amount) s) rd =
    a64_add_or_sub_reg is64 is_sub
      (N.land (a64_reg s rn) (a64_width_mask is64))
      (N.land (a64_shift_val is64 shift (a64_reg s rm) amount)
        (a64_width_mask is64)).
Proof.
  intros s is64 is_sub rd rn rm shift amount Hlt.
  unfold a64_exec.
  assert (Hneq : Nat.eqb rd 31 = false).
  { apply Nat.eqb_neq. lia. }
  rewrite Hneq. cbn zeta.
  unfold a64_set_reg, a64_set_nzcv. cbn.
  rewrite Nat.eqb_refl. reflexivity.
Qed.

Lemma a64_exec_logic_shift_reg :
  forall s is64 op invert rd rn rm shift amount,
    (rd < 31)%nat ->
    a64_reg (a64_exec
      (a64_logic_shift is64 op invert rd rn rm shift amount) s) rd =
    a64_logic_shift_val is64 op invert
      (a64_read_zr s rn) (a64_read_zr s rm) shift amount.
Proof.
  intros s is64 op invert rd rn rm shift amount Hlt.
  unfold a64_exec.
  assert (Hneq : Nat.eqb rd 31 = false).
  { apply Nat.eqb_neq. lia. }
  destruct op; cbn zeta; rewrite Hneq; cbn zeta;
    unfold a64_set_reg, a64_set_nzcv; cbn;
    rewrite Nat.eqb_refl; reflexivity.
Qed.

Lemma a64_exec_add_shift_reg :
  forall s is64 is_sub rd rn rm shift amount,
    a64_reg (a64_exec
      (a64_add_shift is64 is_sub rd rn rm shift amount) s) rd =
    a64_add_shift_val is64 is_sub (a64_reg s rn) (a64_reg s rm)
      shift amount.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_adds_reg :
  forall s is64 is_sub rd rn rm,
    (rd < 31)%nat ->
    a64_reg (a64_exec (a64_adds_reg is64 is_sub rd rn rm) s) rd =
    a64_add_or_sub_reg is64 is_sub
      (N.land (a64_reg s rn) (a64_width_mask is64))
      (N.land (a64_reg s rm) (a64_width_mask is64)).
Proof.
  intros s is64 is_sub rd rn rm Hlt.
  unfold a64_exec.
  assert (Hneq : Nat.eqb rd 31 = false).
  { apply Nat.eqb_neq. lia. }
  rewrite Hneq. cbn zeta.
  unfold a64_set_reg, a64_set_nzcv. cbn.
  rewrite Nat.eqb_refl. reflexivity.
Qed.

Lemma a64_exec_madd_reg :
  forall s is64 rd rn rm ra,
    a64_reg (a64_exec (a64_madd is64 rd rn rm ra) s) rd =
    a64_madd_val is64 (a64_reg s rn) (a64_reg s rm) (a64_reg s ra).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_msub_reg :
  forall s is64 rd rn rm ra,
    a64_reg (a64_exec (a64_msub is64 rd rn rm ra) s) rd =
    a64_msub_val is64 (a64_reg s rn) (a64_reg s rm) (a64_reg s ra).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_udiv_reg :
  forall s is64 rd rn rm,
    a64_reg (a64_exec (a64_udiv is64 rd rn rm) s) rd =
    a64_udiv_val is64 (a64_reg s rn) (a64_reg s rm).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_sbfx_reg :
  forall s is64 rd rn lsb width,
    a64_reg (a64_exec (a64_sbfx is64 rd rn lsb width) s) rd =
    a64_sbfx_val is64 (a64_reg s rn) lsb width.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_sdiv_reg :
  forall s is64 rd rn rm,
    a64_reg (a64_exec (a64_sdiv is64 rd rn rm) s) rd =
    a64_sdiv_val is64 (a64_reg s rn) (a64_reg s rm).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_shift_reg :
  forall s is64 op rd rn rm,
    a64_reg (a64_exec (a64_shift_reg is64 op rd rn rm) s) rd =
    a64_shift_val is64 op (a64_reg s rn) (a64_reg s rm).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_ror_reg :
  forall s is64 rd rn rm,
    a64_reg (a64_exec (a64_ror_reg is64 rd rn rm) s) rd =
    a64_ror_val is64 (a64_reg s rn) (a64_reg s rm).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_shift_imm_reg :
  forall s is64 op rd rn sh,
    a64_reg (a64_exec (a64_shift_imm is64 op rd rn sh) s) rd =
    a64_shift_val is64 op (a64_reg s rn) sh.
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_rev16_reg :
  forall s is64 rd rn,
    a64_reg (a64_exec (a64_rev16 is64 rd rn) s) rd =
    if is64 then a64_rev16_x_val (a64_reg s rn)
            else a64_rev16_w_val (a64_reg s rn).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_rev_reg :
  forall s is64 rd rn,
    a64_reg (a64_exec (a64_rev is64 rd rn) s) rd =
    if is64 then a64_rev_x_val (a64_reg s rn)
            else a64_rev_w_val (a64_reg s rn).
Proof.
  intros. unfold a64_exec. apply a64_set_reg_same.
Qed.

Lemma a64_exec_mrs_cntfrq_reg :
  forall s rt,
    a64_reg (a64_exec (a64_mrs_cntfrq rt) s) rt = a64_cntfrq s.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_mrs_cntvct_reg :
  forall s rt,
    a64_reg (a64_exec (a64_mrs_cntvct rt) s) rt = a64_cntvct s.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_movn_w_reg :
  forall s rd imm16 hw,
    a64_reg (a64_exec (a64_movn_w rd imm16 hw) s) rd =
    N.lxor (a64_shift_imm16 imm16 hw a64_mask32) a64_mask32.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_movn_x_reg :
  forall s rd imm16 hw,
    a64_reg (a64_exec (a64_movn_x rd imm16 hw) s) rd =
    N.lxor (a64_shift_imm16 imm16 hw a64_mask64) a64_mask64.
Proof. intros. unfold a64_exec. apply a64_set_reg_same. Qed.

Lemma a64_exec_wfi_halted :
  forall s, a64_halted (a64_exec a64_wfi s) = true.
Proof. intro s. unfold a64_exec. reflexivity. Qed.

Lemma a64_exec_nop :
  forall s, a64_exec a64_nop s = s.
Proof. intro s. reflexivity. Qed.

Print Assumptions a64_set_reg_same.
Print Assumptions a64_set_reg_other.
Print Assumptions a64_set_mem_same.
Print Assumptions a64_append_out_mem.
Print Assumptions a64_exec_mrs_cntfrq_reg.
Print Assumptions a64_exec_mrs_cntvct_reg.
Print Assumptions a64_exec_movn_w_reg.
Print Assumptions a64_exec_movn_x_reg.
Print Assumptions a64_exec_wfi_halted.
Print Assumptions a64_store_byte_mem_eq.
Print Assumptions a64_store_byte_other.
Print Assumptions a64_read_zr_31.
Print Assumptions a64_read_zr_other.
Print Assumptions a64_exec_ldr_x_reg.
Print Assumptions a64_exec_str_x_mem.
Print Assumptions a64_exec_movz_w_reg.
Print Assumptions a64_exec_add_w_reg.
Print Assumptions a64_exec_ldr_w_reg.
Print Assumptions a64_exec_str_w_mem.
Print Assumptions a64_exec_ldrsb_w_idx_reg.
Print Assumptions a64_exec_ldrsb_x_idx_reg.
Print Assumptions a64_exec_ldrsh_w_idx_reg.
Print Assumptions a64_exec_ldrsh_x_idx_reg.
Print Assumptions a64_exec_ldrsw_x_idx_reg.
Print Assumptions a64_exec_ldrb_w_idx_reg.
Print Assumptions a64_exec_strb_w_idx_mem.
Print Assumptions a64_exec_ldr_w_idx_reg.
Print Assumptions a64_exec_str_w_idx_mem.
Print Assumptions a64_exec_ldr_x_idx_reg.
Print Assumptions a64_exec_str_x_idx_mem.
Print Assumptions a64_exec_ldrb_w_reg.
Print Assumptions a64_exec_ldurb_w_reg.
Print Assumptions a64_exec_sturb_w_mem.
Print Assumptions a64_exec_ldurh_w_reg.
Print Assumptions a64_exec_sturh_w_mem.
Print Assumptions a64_exec_ldur_w_reg.
Print Assumptions a64_exec_stur_w_mem.
Print Assumptions a64_exec_ldur_x_reg.
Print Assumptions a64_exec_stur_x_mem.
Print Assumptions a64_exec_ldrb_w_pre_rn.
Print Assumptions a64_exec_strb_w_pre_rn.
Print Assumptions a64_exec_ldrh_w_pre_rn.
Print Assumptions a64_exec_strh_w_pre_rn.
Print Assumptions a64_exec_ldr_w_pre_rn.
Print Assumptions a64_exec_str_w_pre_rn.
Print Assumptions a64_exec_ldr_x_pre_rn.
Print Assumptions a64_exec_str_x_pre_rn.
Print Assumptions a64_exec_strb_w_post_rn.
Print Assumptions a64_exec_ldrh_w_post_rn.
Print Assumptions a64_exec_strh_w_post_rn.
Print Assumptions a64_exec_adrp_reg.
Print Assumptions a64_exec_ldr_w_post_rn.
Print Assumptions a64_exec_csinv_reg.
Print Assumptions a64_exec_csneg_reg.
Print Assumptions a64_exec_csel_reg.
Print Assumptions a64_exec_add_shift_reg.
Print Assumptions a64_exec_adc_reg.
Print Assumptions a64_exec_adds_shift_reg.
Print Assumptions a64_exec_logic_shift_reg.
Print Assumptions a64_exec_str_w_post_rn.
Print Assumptions a64_exec_ldr_x_post_rn.
Print Assumptions a64_exec_str_x_post_rn.
Print Assumptions a64_exec_strb_w_mem.
Print Assumptions a64_exec_ldrh_w_reg.
Print Assumptions a64_exec_strh_w_mem.
Print Assumptions a64_exec_ldrsb_w_reg.
Print Assumptions a64_exec_ldrsb_x_reg.
Print Assumptions a64_exec_ldrsh_w_reg.
Print Assumptions a64_exec_ldrsh_x_reg.
Print Assumptions a64_exec_ldrsw_x_reg.
Print Assumptions a64_exec_ldrh_w_idx_reg.
Print Assumptions a64_exec_strh_w_idx_mem.
Print Assumptions a64_exec_adds_reg.
Print Assumptions a64_exec_ubfx_reg.
Print Assumptions a64_exec_shift_reg.
Print Assumptions a64_exec_rev16_reg.
Print Assumptions a64_exec_ror_reg.
Print Assumptions a64_exec_shift_imm_reg.
Print Assumptions a64_exec_rev_reg.
Print Assumptions a64_exec_madd_reg.
Print Assumptions a64_exec_msub_reg.
Print Assumptions a64_exec_udiv_reg.
Print Assumptions a64_exec_sdiv_reg.
Print Assumptions a64_exec_sbfx_reg.
