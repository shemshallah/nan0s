(** * Initial AArch64 instruction-encoding model for the A64 track

    This file starts the Coq side of the AArch64 backend.  It defines a
    minimal A64 instruction subset used by the native guest dispatcher
    ([MOVZ]/[MOVK], immediate [ADD]/[SUB]/[SUBS], unsigned-offset
    [LDR]/[STR], [NOP], [RET]), little-endian 32-bit instruction
    encoding, well-formedness conditions, and concrete byte-smoke
    checks against the existing `aarch64/draft/a64_smoke.hex` stream. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralPuts.

Open Scope N_scope.

Definition a64_le32 (w : N) : list N := pack_word_le_aux 4 w.

Lemma a64_le32_length :
  forall w, length (a64_le32 w) = 4%nat.
Proof.
  intro w. apply pack_word_le_aux_length.
Qed.

Lemma a64_le32_byte_lt :
  forall w b,
    In b (a64_le32 w) ->
    (b < 256)%N.
Proof.
  intros w b Hin.
  assert (H : forall n x, In b (pack_word_le_aux n x) -> (b < 256)%N).
  { induction n as [|n IH]; intros x Hx; simpl in Hx.
    - contradiction.
    - destruct Hx as [Heq | Hrest].
      + subst b. eapply N.le_lt_trans.
        * apply N.land_le_r.
        * vm_compute. reflexivity.
      + apply (IH (N.shiftr x 8)). exact Hrest. }
  apply H with (n := 4%nat) (x := w). exact Hin.
Qed.

Inductive A64LogicOp :=
| a64_op_and | a64_op_orr | a64_op_eor | a64_op_ands.

Inductive A64ShiftOp :=
| a64_shift_lsl | a64_shift_lsr | a64_shift_asr.

Inductive A64Instr :=
| a64_movz_w (rd : nat) (imm16 : N) (hw : nat)
| a64_movk_w (rd : nat) (imm16 : N) (hw : nat)
| a64_movn_w (rd : nat) (imm16 : N) (hw : nat)
| a64_add_w_imm (rd rn : nat) (imm12 : N)
| a64_sub_w_imm (rd rn : nat) (imm12 : N)
| a64_subs_w_imm (rd rn : nat) (imm12 : N)
| a64_add_x_imm (rd rn : nat) (imm12 : N)
| a64_sub_x_imm (rd rn : nat) (imm12 : N)
| a64_ldr_w (rt rn : nat) (imm12 : N)
| a64_str_w (rt rn : nat) (imm12 : N)
| a64_movz_x (rd : nat) (imm16 : N) (hw : nat)
| a64_movk_x (rd : nat) (imm16 : N) (hw : nat)
| a64_movn_x (rd : nat) (imm16 : N) (hw : nat)
| a64_ldr_x (rt rn : nat) (imm12 : N)
| a64_str_x (rt rn : nat) (imm12 : N)
| a64_br (rn : nat)
| a64_blr (rn : nat)
| a64_b (imm26 : N)
| a64_bl (imm26 : N)
| a64_add_x_imm_lsl12 (rd rn : nat) (imm12 : N)
| a64_sub_x_imm_lsl12 (rd rn : nat) (imm12 : N)
| a64_mov_w_reg (rd rm : nat)
| a64_mov_x_reg (rd rm : nat)
| a64_cbz_w (rt : nat) (imm19 : N)
| a64_cbnz_w (rt : nat) (imm19 : N)
| a64_cbz_x (rt : nat) (imm19 : N)
| a64_cbnz_x (rt : nat) (imm19 : N)
| a64_b_cond (cond : N) (imm19 : N)
| a64_adr (rd : nat) (imm21 : N)
| a64_adrp (rd : nat) (imm21 : N)
| a64_ldrb_w_post (rt rn : nat) (imm9 : N)
| a64_strb_w_post (rt rn : nat) (imm9 : N)
| a64_ldrh_w_post (rt rn : nat) (imm9 : N)
| a64_strh_w_post (rt rn : nat) (imm9 : N)
| a64_ldrb_w_pre (rt rn : nat) (imm9 : N)
| a64_strb_w_pre (rt rn : nat) (imm9 : N)
| a64_ldrh_w_pre (rt rn : nat) (imm9 : N)
| a64_strh_w_pre (rt rn : nat) (imm9 : N)
| a64_ldr_w_pre (rt rn : nat) (imm9 : N)
| a64_str_w_pre (rt rn : nat) (imm9 : N)
| a64_ldr_x_pre (rt rn : nat) (imm9 : N)
| a64_str_x_pre (rt rn : nat) (imm9 : N)
| a64_ldurb_w (rt rn : nat) (imm9 : N)
| a64_sturb_w (rt rn : nat) (imm9 : N)
| a64_ldurh_w (rt rn : nat) (imm9 : N)
| a64_sturh_w (rt rn : nat) (imm9 : N)
| a64_ldur_w (rt rn : nat) (imm9 : N)
| a64_stur_w (rt rn : nat) (imm9 : N)
| a64_ldur_x (rt rn : nat) (imm9 : N)
| a64_stur_x (rt rn : nat) (imm9 : N)
| a64_stp_x (rt1 rt2 rn : nat) (imm7 : N)
| a64_ldp_x (rt1 rt2 rn : nat) (imm7 : N)
| a64_stp_w (rt1 rt2 rn : nat) (imm7 : N)
| a64_ldp_w (rt1 rt2 rn : nat) (imm7 : N)
| a64_stp_x_pre (rt1 rt2 rn : nat) (imm7 : N)
| a64_ldp_x_pre (rt1 rt2 rn : nat) (imm7 : N)
| a64_stp_w_pre (rt1 rt2 rn : nat) (imm7 : N)
| a64_ldp_w_pre (rt1 rt2 rn : nat) (imm7 : N)
| a64_stp_x_post (rt1 rt2 rn : nat) (imm7 : N)
| a64_ldp_x_post (rt1 rt2 rn : nat) (imm7 : N)
| a64_stp_w_post (rt1 rt2 rn : nat) (imm7 : N)
| a64_ldp_w_post (rt1 rt2 rn : nat) (imm7 : N)
| a64_stnp_x (rt1 rt2 rn : nat) (imm7 : N)
| a64_ldnp_x (rt1 rt2 rn : nat) (imm7 : N)
| a64_stnp_w (rt1 rt2 rn : nat) (imm7 : N)
| a64_ldnp_w (rt1 rt2 rn : nat) (imm7 : N)
| a64_ldpsw_x (rt1 rt2 rn : nat) (imm7 : N)
| a64_ldr_w_post (rt rn : nat) (imm9 : N)
| a64_str_w_post (rt rn : nat) (imm9 : N)
| a64_ldr_x_post (rt rn : nat) (imm9 : N)
| a64_str_x_post (rt rn : nat) (imm9 : N)
| a64_ldrb_w (rt rn : nat) (imm12 : N)
| a64_strb_w (rt rn : nat) (imm12 : N)
| a64_ldrh_w (rt rn : nat) (imm12 : N)
| a64_strh_w (rt rn : nat) (imm12 : N)
| a64_ldrsb_w (rt rn : nat) (imm12 : N)
| a64_ldrsb_x (rt rn : nat) (imm12 : N)
| a64_ldrsh_w (rt rn : nat) (imm12 : N)
| a64_ldrsh_x (rt rn : nat) (imm12 : N)
| a64_ldrsw_x (rt rn : nat) (imm12 : N)
| a64_ldrh_w_idx (rt rn rm : nat)
| a64_strh_w_idx (rt rn rm : nat)
| a64_ldrb_w_idx (rt rn rm : nat)
| a64_strb_w_idx (rt rn rm : nat)
| a64_ldrsb_w_idx (rt rn rm : nat)
| a64_ldrsb_x_idx (rt rn rm : nat)
| a64_ldrsh_w_idx (rt rn rm : nat)
| a64_ldrsh_x_idx (rt rn rm : nat)
| a64_ldrsw_x_idx (rt rn rm : nat)
| a64_ldr_w_idx (rt rn rm : nat)
| a64_str_w_idx (rt rn rm : nat)
| a64_ldr_x_idx (rt rn rm : nat)
| a64_str_x_idx (rt rn rm : nat)
| a64_logic_reg (is64 : bool) (op : A64LogicOp) (rd rn rm : nat)
| a64_csel (is64 : bool) (inc : bool) (rd rn rm : nat) (cond : N)
| a64_csinv (is64 : bool) (rd rn rm : nat) (cond : N)
| a64_csneg (is64 : bool) (rd rn rm : nat) (cond : N)
| a64_logic_shift (is64 : bool) (op : A64LogicOp) (invert : bool)
    (rd rn rm : nat) (shift : A64ShiftOp) (amount : N)
| a64_add_reg (is64 is_sub : bool) (rd rn rm : nat)
| a64_add_shift (is64 is_sub : bool) (rd rn rm : nat)
    (shift : A64ShiftOp) (amount : N)
| a64_adds_reg (is64 is_sub : bool) (rd rn rm : nat)
| a64_adc (is64 is_sub setflags : bool) (rd rn rm : nat)
| a64_adds_shift (is64 is_sub : bool) (rd rn rm : nat)
    (shift : A64ShiftOp) (amount : N)
| a64_mul_reg (is64 : bool) (rd rn rm : nat)
| a64_madd (is64 : bool) (rd rn rm ra : nat)
| a64_msub (is64 : bool) (rd rn rm ra : nat)
| a64_udiv (is64 : bool) (rd rn rm : nat)
| a64_sdiv (is64 : bool) (rd rn rm : nat)
| a64_neg_reg (is64 : bool) (rd rm : nat)
| a64_ubfx (is64 : bool) (rd rn : nat) (lsb width : N)
| a64_sbfx (is64 : bool) (rd rn : nat) (lsb width : N)
| a64_shift_reg (is64 : bool) (op : A64ShiftOp) (rd rn rm : nat)
| a64_ror_reg (is64 : bool) (rd rn rm : nat)
| a64_shift_imm (is64 : bool) (op : A64ShiftOp) (rd rn : nat) (sh : N)
| a64_rev16 (is64 : bool) (rd rn : nat)
| a64_rev (is64 : bool) (rd rn : nat)
| a64_mrs_cntfrq (rt : nat)
| a64_mrs_cntvct (rt : nat)
| a64_nop
| a64_wfi
| a64_ret.

Definition a64_imm16_word
    (base : N) (rd : nat) (imm16 : N) (hw : nat) : N :=
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat hw) 3%N) 21)
       (N.lor (N.shiftl (N.land imm16 0xFFFF%N) 5)
              (N.land (N.of_nat rd) 0x1F%N))).

Definition a64_movz_w_word
    (rd : nat) (imm16 : N) (hw : nat) : N :=
  a64_imm16_word 0x52800000%N rd imm16 hw.

Definition a64_movk_w_word
    (rd : nat) (imm16 : N) (hw : nat) : N :=
  a64_imm16_word 0x72800000%N rd imm16 hw.

Definition a64_movz_x_word
    (rd : nat) (imm16 : N) (hw : nat) : N :=
  a64_imm16_word 0xD2800000%N rd imm16 hw.

Definition a64_movk_x_word
    (rd : nat) (imm16 : N) (hw : nat) : N :=
  a64_imm16_word 0xF2800000%N rd imm16 hw.

Definition a64_movn_w_word
    (rd : nat) (imm16 : N) (hw : nat) : N :=
  a64_imm16_word 0x12800000%N rd imm16 hw.

Definition a64_movn_x_word
    (rd : nat) (imm16 : N) (hw : nat) : N :=
  a64_imm16_word 0x92800000%N rd imm16 hw.

Definition a64_br_word (rn : nat) : N :=
  N.lor 0xD61F0000%N
    (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5).

Definition a64_blr_word (rn : nat) : N :=
  N.lor 0xD63F0000%N
    (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5).

Definition a64_b_word (imm26 : N) : N :=
  N.lor 0x14000000%N (N.land imm26 0x3FFFFFF%N).

Definition a64_bl_word (imm26 : N) : N :=
  N.lor 0x94000000%N (N.land imm26 0x3FFFFFF%N).

Definition a64_mov_reg_word (base : N) (rd rm : nat) : N :=
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
           (N.land (N.of_nat rd) 0x1F%N)).

Definition a64_cbz_word (base : N) (rt : nat) (imm19 : N) : N :=
  N.lor base
    (N.lor (N.shiftl (N.land imm19 0x7FFFF%N) 5)
           (N.land (N.of_nat rt) 0x1F%N)).

Definition a64_b_cond_word (cond imm19 : N) : N :=
  N.lor 0x54000000%N
    (N.lor (N.shiftl (N.land imm19 0x7FFFF%N) 5)
           (N.land cond 0xF%N)).

Definition a64_adr_word (rd : nat) (imm21 : N) : N :=
  N.lor 0x10000000%N
    (N.lor (N.shiftl (N.land (N.shiftr imm21 2) 0x7FFFF%N) 5)
       (N.lor (N.shiftl (N.land imm21 3%N) 29)
              (N.land (N.of_nat rd) 0x1F%N))).

Definition a64_adrp_word (rd : nat) (imm21 : N) : N :=
  N.lor 0x80000000%N (a64_adr_word rd imm21).

Definition a64_post_mem_word
    (base : N) (rt rn : nat) (imm9 : N) : N :=
  N.lor base
    (N.lor (N.shiftl (N.land imm9 0x1FF%N) 12)
       (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
              (N.land (N.of_nat rt) 0x1F%N))).

Definition a64_ldrb_w_post_word
    (rt rn : nat) (imm9 : N) : N :=
  N.lor 0x38400400%N
    (N.lor (N.shiftl (N.land imm9 0x1FF%N) 12)
       (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
              (N.land (N.of_nat rt) 0x1F%N))).

Definition a64_logic_base (is64 : bool) (op : A64LogicOp) : N :=
  match op with
  | a64_op_and => if is64 then 0x8A000000%N else 0x0A000000%N
  | a64_op_orr => if is64 then 0xAA000000%N else 0x2A000000%N
  | a64_op_eor => if is64 then 0xCA000000%N else 0x4A000000%N
  | a64_op_ands => if is64 then 0xEA000000%N else 0x6A000000%N
  end.

Definition a64_csel_word
    (is64 : bool) (inc : bool) (rd rn rm : nat) (cond : N) : N :=
  let base :=
    if inc
    then (if is64 then 0x9A800400%N else 0x1A800400%N)
    else (if is64 then 0x9A800000%N else 0x1A800000%N) in
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
      (N.lor (N.shiftl (N.land cond 0xF%N) 12)
        (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
               (N.land (N.of_nat rd) 0x1F%N)))).

Definition a64_cond_sel_word
    (base : N) (rd rn rm : nat) (cond : N) : N :=
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
      (N.lor (N.shiftl (N.land cond 0xF%N) 12)
        (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
               (N.land (N.of_nat rd) 0x1F%N)))).

Definition a64_csinv_word
    (is64 : bool) (rd rn rm : nat) (cond : N) : N :=
  a64_cond_sel_word
    (if is64 then 0xDA800000%N else 0x5A800000%N) rd rn rm cond.

Definition a64_csneg_word
    (is64 : bool) (rd rn rm : nat) (cond : N) : N :=
  a64_cond_sel_word
    (if is64 then 0xDA800400%N else 0x5A800400%N) rd rn rm cond.

Definition a64_sxtb_w (rd rn : nat) : A64Instr :=
  a64_sbfx false rd rn 0%N 8%N.

Definition a64_sxtb_x (rd rn : nat) : A64Instr :=
  a64_sbfx true rd rn 0%N 8%N.

Definition a64_sxth_w (rd rn : nat) : A64Instr :=
  a64_sbfx false rd rn 0%N 16%N.

Definition a64_sxth_x (rd rn : nat) : A64Instr :=
  a64_sbfx true rd rn 0%N 16%N.

Definition a64_sxtw_x (rd rn : nat) : A64Instr :=
  a64_sbfx true rd rn 0%N 32%N.

Definition a64_uxtb_w (rd rn : nat) : A64Instr :=
  a64_ubfx false rd rn 0%N 8%N.

Definition a64_uxth_w (rd rn : nat) : A64Instr :=
  a64_ubfx false rd rn 0%N 16%N.

Definition a64_tst_reg
    (is64 : bool) (rn rm : nat) : A64Instr :=
  a64_logic_reg is64 a64_op_ands 31 rn rm.

Definition a64_tst_shift
    (is64 : bool) (rn rm : nat) (shift : A64ShiftOp) (amount : N)
    : A64Instr :=
  a64_logic_shift is64 a64_op_ands false 31 rn rm shift amount.

Definition a64_cmn_reg
    (is64 : bool) (rn rm : nat) : A64Instr :=
  a64_adds_reg is64 false 31 rn rm.

Definition a64_cmn_shift
    (is64 : bool) (rn rm : nat) (shift : A64ShiftOp) (amount : N)
    : A64Instr :=
  a64_adds_shift is64 false 31 rn rm shift amount.

Definition a64_negs
    (is64 : bool) (rd rm : nat) : A64Instr :=
  a64_adds_reg is64 true rd 31 rm.

Definition a64_csetm
    (is64 : bool) (rd : nat) (cond : N) : A64Instr :=
  a64_csinv is64 rd 31 31 (N.lxor cond 1%N).

Definition a64_cinc
    (is64 : bool) (rd rn : nat) (cond : N) : A64Instr :=
  a64_csel is64 true rd rn rn (N.lxor cond 1%N).

Definition a64_cinv
    (is64 : bool) (rd rn : nat) (cond : N) : A64Instr :=
  a64_csinv is64 rd rn rn (N.lxor cond 1%N).

Definition a64_cneg
    (is64 : bool) (rd rn : nat) (cond : N) : A64Instr :=
  a64_csneg is64 rd rn rn (N.lxor cond 1%N).

Definition a64_cset (is64 : bool) (rd : nat) (cond : N) : A64Instr :=
  a64_csel is64 true rd 31 31 (N.lxor cond 1%N).

Definition a64_shift_encoding_bits (shift : A64ShiftOp) : N :=
  match shift with
  | a64_shift_lsl => 0%N
  | a64_shift_lsr => 0x00400000%N
  | a64_shift_asr => 0x00800000%N
  end.

Definition a64_logic_shift_word
    (is64 : bool) (op : A64LogicOp) (invert : bool)
    (rd rn rm : nat) (shift : A64ShiftOp) (amount : N) : N :=
  let inv := if invert then 0x00200000%N else 0%N in
  N.lor (a64_logic_base is64 op)
    (N.lor inv
      (N.lor (a64_shift_encoding_bits shift)
        (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
          (N.lor (N.shiftl (N.land amount 0x3F%N) 10)
            (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
                   (N.land (N.of_nat rd) 0x1F%N)))))).

Definition a64_idx_mem_word
    (base : N) (rt rn rm : nat) : N :=
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
       (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
              (N.land (N.of_nat rt) 0x1F%N))).

Definition a64_reg4_word
    (base : N) (rd rn rm : nat) : N :=
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
       (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
              (N.land (N.of_nat rd) 0x1F%N))).

Definition a64_add_reg_word
    (is64 is_sub : bool) (rd rn rm : nat) : N :=
  let base :=
    if is_sub
    then (if is64 then 0xCB000000%N else 0x4B000000%N)
    else (if is64 then 0x8B000000%N else 0x0B000000%N) in
  a64_reg4_word base rd rn rm.

Definition a64_add_shift_word
    (is64 is_sub : bool) (rd rn rm : nat)
    (shift : A64ShiftOp) (amount : N) : N :=
  let base :=
    if is_sub
    then (if is64 then 0xCB000000%N else 0x4B000000%N)
    else (if is64 then 0x8B000000%N else 0x0B000000%N) in
  N.lor base
    (N.lor (a64_shift_encoding_bits shift)
      (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
        (N.lor (N.shiftl (N.land amount 0x3F%N) 10)
          (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
                 (N.land (N.of_nat rd) 0x1F%N))))).

Definition a64_adds_reg_word
    (is64 is_sub : bool) (rd rn rm : nat) : N :=
  let base :=
    if is_sub
    then (if is64 then 0xEB000000%N else 0x6B000000%N)
    else (if is64 then 0xAB000000%N else 0x2B000000%N) in
  a64_reg4_word base rd rn rm.

Definition a64_adc_base
    (is64 is_sub setflags : bool) : N :=
  let base :=
    if is_sub
    then (if is64 then 0xDA000000%N else 0x5A000000%N)
    else (if is64 then 0x9A000000%N else 0x1A000000%N) in
  if setflags then N.lor base 0x20000000%N else base.

Definition a64_adc_word
    (is64 is_sub setflags : bool) (rd rn rm : nat) : N :=
  a64_reg4_word (a64_adc_base is64 is_sub setflags) rd rn rm.

Definition a64_adds_shift_word
    (is64 is_sub : bool) (rd rn rm : nat)
    (shift : A64ShiftOp) (amount : N) : N :=
  N.lor (a64_adds_reg_word is64 is_sub rd rn rm)
    (N.lor (a64_shift_encoding_bits shift)
           (N.shiftl (N.land amount 0x3F%N) 10)).

Definition a64_mul_word
    (is64 : bool) (rd rn rm : nat) : N :=
  let base := if is64 then 0x9B000000%N else 0x1B000000%N in
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
       (N.lor 0x7C00%N
          (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
                 (N.land (N.of_nat rd) 0x1F%N)))).

Definition a64_ubfx_word
    (is64 : bool) (rd rn : nat) (lsb width : N) : N :=
  let base := if is64 then 0xD3400000%N else 0x53000000%N in
  N.lor base
    (N.lor (N.shiftl (N.land lsb 0x3F%N) 16)
       (N.lor (N.shiftl
                 (N.land (N.sub (N.add lsb width) 1%N) 0x3F%N) 10)
          (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
                 (N.land (N.of_nat rd) 0x1F%N)))).

Definition a64_sbfx_word
    (is64 : bool) (rd rn : nat) (lsb width : N) : N :=
  let base := if is64 then 0x93400000%N else 0x13000000%N in
  N.lor base
    (N.lor (N.shiftl (N.land lsb 0x3F%N) 16)
       (N.lor (N.shiftl
                 (N.land (N.sub (N.add lsb width) 1%N) 0x3F%N) 10)
          (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
                 (N.land (N.of_nat rd) 0x1F%N)))).

Definition a64_shift_base
    (is64 : bool) (op : A64ShiftOp) : N :=
  let base :=
    match op with
    | a64_shift_lsl => 0x1AC02000%N
    | a64_shift_lsr => 0x1AC02400%N
    | a64_shift_asr => 0x1AC02800%N
    end in
  if is64 then N.lor 0x80000000%N base else base.

Definition a64_shift_word
    (is64 : bool) (op : A64ShiftOp) (rd rn rm : nat) : N :=
  a64_reg4_word (a64_shift_base is64 op) rd rn rm.

Definition a64_ror_reg_word
    (is64 : bool) (rd rn rm : nat) : N :=
  let base := if is64 then 0x9AC02C00%N else 0x1AC02C00%N in
  a64_reg4_word base rd rn rm.

Definition a64_shift_imm_word
    (is64 : bool) (op : A64ShiftOp) (rd rn : nat) (sh : N) : N :=
  let width := if is64 then 64%N else 32%N in
  let base :=
    match op with
    | a64_shift_lsl => if is64 then 0xD3400000%N else 0x53000000%N
    | a64_shift_lsr => if is64 then 0xD3400000%N else 0x53000000%N
    | a64_shift_asr => if is64 then 0x93400000%N else 0x13000000%N
    end in
  let immr :=
    match op with
    | a64_shift_lsl =>
        N.land (N.sub width sh) (N.sub width 1%N)
    | _ => N.land sh (N.sub width 1%N)
    end in
  let imms :=
    match op with
    | a64_shift_lsl => N.sub (N.sub width 1%N) sh
    | _ => N.sub width 1%N
    end in
  N.lor base
    (N.lor (N.shiftl (N.land immr 0x3F%N) 16)
      (N.lor (N.shiftl (N.land imms 0x3F%N) 10)
        (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
               (N.land (N.of_nat rd) 0x1F%N)))).

Definition a64_rev_word (base : N) (rd rn : nat) : N :=
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
           (N.land (N.of_nat rd) 0x1F%N)).

Definition a64_madd_word
    (is64 : bool) (rd rn rm ra : nat) : N :=
  let base := if is64 then 0x9B000000%N else 0x1B000000%N in
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
       (N.lor (N.shiftl (N.land (N.of_nat ra) 0x1F%N) 10)
          (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
                 (N.land (N.of_nat rd) 0x1F%N)))).

Definition a64_msub_word
    (is64 : bool) (rd rn rm ra : nat) : N :=
  let base := if is64 then 0x9B008000%N else 0x1B008000%N in
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
       (N.lor (N.shiftl (N.land (N.of_nat ra) 0x1F%N) 10)
          (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
                 (N.land (N.of_nat rd) 0x1F%N)))).

Definition a64_udiv_word
    (is64 : bool) (rd rn rm : nat) : N :=
  let base := if is64 then 0x9AC00800%N else 0x1AC00800%N in
  a64_reg4_word base rd rn rm.

Definition a64_sdiv_word
    (is64 : bool) (rd rn rm : nat) : N :=
  let base := if is64 then 0x9AC00C00%N else 0x1AC00C00%N in
  a64_reg4_word base rd rn rm.

Definition a64_neg_word (is64 : bool) (rd rm : nat) : N :=
  let base := if is64 then 0xCB000000%N else 0x4B000000%N in
  N.lor base
    (N.lor (N.shiftl (N.land (N.of_nat rm) 0x1F%N) 16)
       (N.lor 0x3E0%N (N.land (N.of_nat rd) 0x1F%N))).

Definition a64_pair_word
    (base : N) (rt1 rt2 rn : nat) (imm7 : N) : N :=
  N.lor base
    (N.lor (N.shiftl (N.land imm7 0x7F%N) 15)
      (N.lor (N.shiftl (N.land (N.of_nat rt2) 0x1F%N) 10)
        (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
               (N.land (N.of_nat rt1) 0x1F%N)))).

Definition a64_imm12_word
    (base : N) (rd rn : nat) (imm12 : N) : N :=
  N.lor base
    (N.lor (N.shiftl (N.land imm12 0xFFF%N) 10)
       (N.lor (N.shiftl (N.land (N.of_nat rn) 0x1F%N) 5)
              (N.land (N.of_nat rd) 0x1F%N))).

Definition a64_word (i : A64Instr) : N :=
  match i with
  | a64_movz_w rd imm16 hw => a64_movz_w_word rd imm16 hw
  | a64_movk_w rd imm16 hw => a64_movk_w_word rd imm16 hw
  | a64_movn_w rd imm16 hw => a64_movn_w_word rd imm16 hw
  | a64_add_w_imm rd rn imm12 =>
      a64_imm12_word 0x11000000%N rd rn imm12
  | a64_sub_w_imm rd rn imm12 =>
      a64_imm12_word 0x51000000%N rd rn imm12
  | a64_subs_w_imm rd rn imm12 =>
      a64_imm12_word 0x71000000%N rd rn imm12
  | a64_add_x_imm rd rn imm12 =>
      a64_imm12_word 0x91000000%N rd rn imm12
  | a64_sub_x_imm rd rn imm12 =>
      a64_imm12_word 0xD1000000%N rd rn imm12
  | a64_ldr_w rt rn imm12 =>
      a64_imm12_word 0xB9400000%N rt rn imm12
  | a64_str_w rt rn imm12 =>
      a64_imm12_word 0xB9000000%N rt rn imm12
  | a64_movz_x rd imm16 hw => a64_movz_x_word rd imm16 hw
  | a64_movk_x rd imm16 hw => a64_movk_x_word rd imm16 hw
  | a64_movn_x rd imm16 hw => a64_movn_x_word rd imm16 hw
  | a64_ldr_x rt rn imm12 =>
      a64_imm12_word 0xF9400000%N rt rn imm12
  | a64_str_x rt rn imm12 =>
      a64_imm12_word 0xF9000000%N rt rn imm12
  | a64_br rn => a64_br_word rn
  | a64_blr rn => a64_blr_word rn
  | a64_b imm26 => a64_b_word imm26
  | a64_bl imm26 => a64_bl_word imm26
  | a64_add_x_imm_lsl12 rd rn imm12 =>
      a64_imm12_word 0x91400000%N rd rn imm12
  | a64_sub_x_imm_lsl12 rd rn imm12 =>
      a64_imm12_word 0xD1400000%N rd rn imm12
  | a64_mov_w_reg rd rm => a64_mov_reg_word 0x2A0003E0%N rd rm
  | a64_mov_x_reg rd rm => a64_mov_reg_word 0xAA0003E0%N rd rm
  | a64_cbz_w rt imm19 => a64_cbz_word 0x34000000%N rt imm19
  | a64_cbnz_w rt imm19 => a64_cbz_word 0x35000000%N rt imm19
  | a64_cbz_x rt imm19 => a64_cbz_word 0xB4000000%N rt imm19
  | a64_cbnz_x rt imm19 => a64_cbz_word 0xB5000000%N rt imm19
  | a64_b_cond cond imm19 => a64_b_cond_word cond imm19
  | a64_adr rd imm21 => a64_adr_word rd imm21
  | a64_adrp rd imm21 => a64_adrp_word rd imm21
  | a64_ldrb_w_post rt rn imm9 => a64_ldrb_w_post_word rt rn imm9
  | a64_strb_w_post rt rn imm9 =>
      a64_post_mem_word 0x38000400%N rt rn imm9
  | a64_ldrh_w_post rt rn imm9 =>
      a64_post_mem_word 0x78400400%N rt rn imm9
  | a64_strh_w_post rt rn imm9 =>
      a64_post_mem_word 0x78000400%N rt rn imm9
  | a64_ldrb_w_pre rt rn imm9 =>
      a64_post_mem_word 0x38400C00%N rt rn imm9
  | a64_strb_w_pre rt rn imm9 =>
      a64_post_mem_word 0x38000C00%N rt rn imm9
  | a64_ldrh_w_pre rt rn imm9 =>
      a64_post_mem_word 0x78400C00%N rt rn imm9
  | a64_strh_w_pre rt rn imm9 =>
      a64_post_mem_word 0x78000C00%N rt rn imm9
  | a64_ldr_w_pre rt rn imm9 =>
      a64_post_mem_word 0xB8400C00%N rt rn imm9
  | a64_str_w_pre rt rn imm9 =>
      a64_post_mem_word 0xB8000C00%N rt rn imm9
  | a64_ldr_x_pre rt rn imm9 =>
      a64_post_mem_word 0xF8400C00%N rt rn imm9
  | a64_str_x_pre rt rn imm9 =>
      a64_post_mem_word 0xF8000C00%N rt rn imm9
  | a64_ldurb_w rt rn imm9 =>
      a64_post_mem_word 0x38400000%N rt rn imm9
  | a64_sturb_w rt rn imm9 =>
      a64_post_mem_word 0x38000000%N rt rn imm9
  | a64_ldurh_w rt rn imm9 =>
      a64_post_mem_word 0x78400000%N rt rn imm9
  | a64_sturh_w rt rn imm9 =>
      a64_post_mem_word 0x78000000%N rt rn imm9
  | a64_ldur_w rt rn imm9 =>
      a64_post_mem_word 0xB8400000%N rt rn imm9
  | a64_stur_w rt rn imm9 =>
      a64_post_mem_word 0xB8000000%N rt rn imm9
  | a64_ldur_x rt rn imm9 =>
      a64_post_mem_word 0xF8400000%N rt rn imm9
  | a64_stur_x rt rn imm9 =>
      a64_post_mem_word 0xF8000000%N rt rn imm9
  | a64_stp_x rt1 rt2 rn imm7 => a64_pair_word 0xA9000000%N rt1 rt2 rn imm7
  | a64_ldp_x rt1 rt2 rn imm7 => a64_pair_word 0xA9400000%N rt1 rt2 rn imm7
  | a64_stp_w rt1 rt2 rn imm7 => a64_pair_word 0x29000000%N rt1 rt2 rn imm7
  | a64_ldp_w rt1 rt2 rn imm7 => a64_pair_word 0x29400000%N rt1 rt2 rn imm7
  | a64_stp_x_pre rt1 rt2 rn imm7 => a64_pair_word 0xA9800000%N rt1 rt2 rn imm7
  | a64_ldp_x_pre rt1 rt2 rn imm7 => a64_pair_word 0xA9C00000%N rt1 rt2 rn imm7
  | a64_stp_w_pre rt1 rt2 rn imm7 => a64_pair_word 0x29800000%N rt1 rt2 rn imm7
  | a64_ldp_w_pre rt1 rt2 rn imm7 => a64_pair_word 0x29C00000%N rt1 rt2 rn imm7
  | a64_stp_x_post rt1 rt2 rn imm7 => a64_pair_word 0xA8800000%N rt1 rt2 rn imm7
  | a64_ldp_x_post rt1 rt2 rn imm7 => a64_pair_word 0xA8C00000%N rt1 rt2 rn imm7
  | a64_stp_w_post rt1 rt2 rn imm7 => a64_pair_word 0x28800000%N rt1 rt2 rn imm7
  | a64_ldp_w_post rt1 rt2 rn imm7 => a64_pair_word 0x28C00000%N rt1 rt2 rn imm7
  | a64_stnp_x rt1 rt2 rn imm7 => a64_pair_word 0xA8000000%N rt1 rt2 rn imm7
  | a64_ldnp_x rt1 rt2 rn imm7 => a64_pair_word 0xA8400000%N rt1 rt2 rn imm7
  | a64_stnp_w rt1 rt2 rn imm7 => a64_pair_word 0x28000000%N rt1 rt2 rn imm7
  | a64_ldnp_w rt1 rt2 rn imm7 => a64_pair_word 0x28400000%N rt1 rt2 rn imm7
  | a64_ldpsw_x rt1 rt2 rn imm7 => a64_pair_word 0x69400000%N rt1 rt2 rn imm7
  | a64_ldr_w_post rt rn imm9 =>
      a64_post_mem_word 0xB8400400%N rt rn imm9
  | a64_str_w_post rt rn imm9 =>
      a64_post_mem_word 0xB8000400%N rt rn imm9
  | a64_ldr_x_post rt rn imm9 =>
      a64_post_mem_word 0xF8400400%N rt rn imm9
  | a64_str_x_post rt rn imm9 =>
      a64_post_mem_word 0xF8000400%N rt rn imm9
  | a64_ldrb_w rt rn imm12 => a64_imm12_word 0x39400000%N rt rn imm12
  | a64_strb_w rt rn imm12 => a64_imm12_word 0x39000000%N rt rn imm12
  | a64_ldrh_w rt rn imm12 => a64_imm12_word 0x79400000%N rt rn imm12
  | a64_strh_w rt rn imm12 => a64_imm12_word 0x79000000%N rt rn imm12
  | a64_ldrsb_w rt rn imm12 => a64_imm12_word 0x39C00000%N rt rn imm12
  | a64_ldrsb_x rt rn imm12 => a64_imm12_word 0x39800000%N rt rn imm12
  | a64_ldrsh_w rt rn imm12 => a64_imm12_word 0x79C00000%N rt rn imm12
  | a64_ldrsh_x rt rn imm12 => a64_imm12_word 0x79800000%N rt rn imm12
  | a64_ldrsw_x rt rn imm12 => a64_imm12_word 0xB9800000%N rt rn imm12
  | a64_ldrh_w_idx rt rn rm => a64_idx_mem_word 0x78607800%N rt rn rm
  | a64_strh_w_idx rt rn rm => a64_idx_mem_word 0x78207800%N rt rn rm
  | a64_ldrb_w_idx rt rn rm => a64_idx_mem_word 0x38607800%N rt rn rm
  | a64_strb_w_idx rt rn rm => a64_idx_mem_word 0x38207800%N rt rn rm
  | a64_ldrsb_w_idx rt rn rm => a64_idx_mem_word 0x38E07800%N rt rn rm
  | a64_ldrsb_x_idx rt rn rm => a64_idx_mem_word 0x38A07800%N rt rn rm
  | a64_ldrsh_w_idx rt rn rm => a64_idx_mem_word 0x78E07800%N rt rn rm
  | a64_ldrsh_x_idx rt rn rm => a64_idx_mem_word 0x78A07800%N rt rn rm
  | a64_ldrsw_x_idx rt rn rm => a64_idx_mem_word 0xB8A07800%N rt rn rm
  | a64_ldr_w_idx rt rn rm => a64_idx_mem_word 0xB8607800%N rt rn rm
  | a64_str_w_idx rt rn rm => a64_idx_mem_word 0xB8207800%N rt rn rm
  | a64_ldr_x_idx rt rn rm => a64_idx_mem_word 0xF8607800%N rt rn rm
  | a64_str_x_idx rt rn rm => a64_idx_mem_word 0xF8207800%N rt rn rm
  | a64_logic_reg is64 op rd rn rm =>
      a64_reg4_word (a64_logic_base is64 op) rd rn rm
  | a64_csel is64 inc rd rn rm cond =>
      a64_csel_word is64 inc rd rn rm cond
  | a64_csinv is64 rd rn rm cond =>
      a64_csinv_word is64 rd rn rm cond
  | a64_csneg is64 rd rn rm cond =>
      a64_csneg_word is64 rd rn rm cond
  | a64_logic_shift is64 op invert rd rn rm shift amount =>
      a64_logic_shift_word is64 op invert rd rn rm shift amount
  | a64_add_reg is64 is_sub rd rn rm =>
      a64_add_reg_word is64 is_sub rd rn rm
  | a64_add_shift is64 is_sub rd rn rm shift amount =>
      a64_add_shift_word is64 is_sub rd rn rm shift amount
  | a64_adds_reg is64 is_sub rd rn rm =>
      a64_adds_reg_word is64 is_sub rd rn rm
  | a64_adc is64 is_sub setflags rd rn rm =>
      a64_adc_word is64 is_sub setflags rd rn rm
  | a64_adds_shift is64 is_sub rd rn rm shift amount =>
      a64_adds_shift_word is64 is_sub rd rn rm shift amount
  | a64_mul_reg is64 rd rn rm => a64_mul_word is64 rd rn rm
  | a64_madd is64 rd rn rm ra => a64_madd_word is64 rd rn rm ra
  | a64_msub is64 rd rn rm ra => a64_msub_word is64 rd rn rm ra
  | a64_udiv is64 rd rn rm => a64_udiv_word is64 rd rn rm
  | a64_sdiv is64 rd rn rm => a64_sdiv_word is64 rd rn rm
  | a64_neg_reg is64 rd rm => a64_neg_word is64 rd rm
  | a64_ubfx is64 rd rn lsb width =>
      a64_ubfx_word is64 rd rn lsb width
  | a64_sbfx is64 rd rn lsb width =>
      a64_sbfx_word is64 rd rn lsb width
  | a64_shift_reg is64 op rd rn rm =>
      a64_shift_word is64 op rd rn rm
  | a64_ror_reg is64 rd rn rm =>
      a64_ror_reg_word is64 rd rn rm
  | a64_shift_imm is64 op rd rn sh =>
      a64_shift_imm_word is64 op rd rn sh
  | a64_rev16 is64 rd rn =>
      a64_rev_word (if is64 then 0xDAC00400%N else 0x5AC00400%N) rd rn
  | a64_rev is64 rd rn =>
      a64_rev_word (if is64 then 0xDAC00800%N else 0x5AC00800%N) rd rn
  | a64_mrs_cntfrq rt =>
      N.lor 0xD53BE000%N (N.land (N.of_nat rt) 0x1F%N)
  | a64_mrs_cntvct rt =>
      N.lor 0xD53BE040%N (N.land (N.of_nat rt) 0x1F%N)
  | a64_nop => 0xD503201F%N
  | a64_wfi => 0xD503207F%N
  | a64_ret => 0xD65F03C0%N
  end.

Definition a64_encode (i : A64Instr) : list N :=
  a64_le32 (a64_word i).

Definition a64_instr_wf (i : A64Instr) : Prop :=
  match i with
  | a64_movz_w rd imm16 hw =>
      (rd < 32)%nat /\ (imm16 < 2 ^ 16)%N /\ (hw < 4)%nat
  | a64_movk_w rd imm16 hw =>
      (rd < 32)%nat /\ (imm16 < 2 ^ 16)%N /\ (hw < 4)%nat
  | a64_movn_w rd imm16 hw =>
      (rd < 32)%nat /\ (imm16 < 2 ^ 16)%N /\ (hw < 4)%nat
  | a64_add_w_imm rd rn imm12 =>
      (rd < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_sub_w_imm rd rn imm12 =>
      (rd < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_subs_w_imm rd rn imm12 =>
      (rd < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_add_x_imm rd rn imm12 =>
      (rd < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_sub_x_imm rd rn imm12 =>
      (rd < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_ldr_w rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_str_w rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_movz_x rd imm16 hw =>
      (rd < 32)%nat /\ (imm16 < 2 ^ 16)%N /\ (hw < 4)%nat
  | a64_movk_x rd imm16 hw =>
      (rd < 32)%nat /\ (imm16 < 2 ^ 16)%N /\ (hw < 4)%nat
  | a64_movn_x rd imm16 hw =>
      (rd < 32)%nat /\ (imm16 < 2 ^ 16)%N /\ (hw < 4)%nat
  | a64_ldr_x rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_str_x rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_br rn => (rn < 32)%nat
  | a64_blr rn => (rn < 32)%nat
  | a64_b imm26 => (imm26 < 2 ^ 26)%N
  | a64_bl imm26 => (imm26 < 2 ^ 26)%N
  | a64_add_x_imm_lsl12 rd rn imm12 =>
      (rd < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_sub_x_imm_lsl12 rd rn imm12 =>
      (rd < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_mov_w_reg rd rm => (rd < 32)%nat /\ (rm < 32)%nat
  | a64_mov_x_reg rd rm => (rd < 32)%nat /\ (rm < 32)%nat
  | a64_cbz_w rt imm19 =>
      (rt < 32)%nat /\ (imm19 < 2 ^ 19)%N
  | a64_cbnz_w rt imm19 =>
      (rt < 32)%nat /\ (imm19 < 2 ^ 19)%N
  | a64_cbz_x rt imm19 =>
      (rt < 32)%nat /\ (imm19 < 2 ^ 19)%N
  | a64_cbnz_x rt imm19 =>
      (rt < 32)%nat /\ (imm19 < 2 ^ 19)%N
  | a64_b_cond cond imm19 =>
      (cond < 16)%N /\ (imm19 < 2 ^ 19)%N
  | a64_adr rd imm21 => (rd < 32)%nat /\ (imm21 < 2 ^ 21)%N
  | a64_adrp rd imm21 => (rd < 32)%nat /\ (imm21 < 2 ^ 21)%N
  | a64_ldrb_w_post rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_strb_w_post rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldrh_w_post rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_strh_w_post rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldrb_w_pre rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_strb_w_pre rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldrh_w_pre rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_strh_w_pre rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldr_w_pre rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_str_w_pre rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldr_x_pre rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_str_x_pre rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldurb_w rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_sturb_w rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldurh_w rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_sturh_w rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldur_w rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_stur_w rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldur_x rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_stur_x rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_stp_x rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_ldp_x rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_stp_w rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_ldp_w rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_stp_x_pre rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_ldp_x_pre rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_stp_w_pre rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_ldp_w_pre rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_stp_x_post rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_ldp_x_post rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_stp_w_post rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_ldp_w_post rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_stnp_x rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_ldnp_x rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_stnp_w rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_ldnp_w rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_ldpsw_x rt1 rt2 rn imm7 =>
      (rt1 < 32)%nat /\ (rt2 < 32)%nat /\ (rn < 32)%nat /\
      (imm7 < 2 ^ 7)%N
  | a64_ldr_w_post rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_str_w_post rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldr_x_post rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_str_x_post rt rn imm9 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm9 < 2 ^ 9)%N
  | a64_ldrb_w rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_strb_w rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_ldrh_w rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_strh_w rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_ldrsb_w rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_ldrsb_x rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_ldrsh_w rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_ldrsh_x rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_ldrsw_x rt rn imm12 =>
      (rt < 32)%nat /\ (rn < 32)%nat /\ (imm12 < 2 ^ 12)%N
  | a64_ldrh_w_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_strh_w_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_ldrb_w_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_strb_w_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_ldrsb_w_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_ldrsb_x_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_ldrsh_w_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_ldrsh_x_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_ldrsw_x_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_ldr_w_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_str_w_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_ldr_x_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_str_x_idx rt rn rm =>
      (rt < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_logic_reg _is64 _op rd rn rm =>
      (rd < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_csel _is64 _inc rd rn rm cond =>
      (rd < 31)%nat /\ (rn < 32)%nat /\ (rm < 32)%nat /\ (cond < 16)%N
  | a64_csinv _is64 rd rn rm cond =>
      (rd < 31)%nat /\ (rn < 32)%nat /\ (rm < 32)%nat /\ (cond < 16)%N
  | a64_csneg _is64 rd rn rm cond =>
      (rd < 31)%nat /\ (rn < 32)%nat /\ (rm < 32)%nat /\ (cond < 16)%N
  | a64_logic_shift is64 _op _invert rd rn rm _shift amount =>
      (rd < 32)%nat /\ (rn < 32)%nat /\ (rm < 32)%nat /\
      (amount < (if is64 then 64 else 32))%N
  | a64_add_reg _is64 _is_sub rd rn rm =>
      (rd < 31)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_add_shift is64 _is_sub rd rn rm _shift amount =>
      (rd < 31)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat /\
      (amount < (if is64 then 64 else 32))%N
  | a64_adds_reg _is64 _is_sub rd rn rm =>
      (rd < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_adc _is64 _is_sub _setflags rd rn rm =>
      (rd < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_adds_shift is64 _is_sub rd rn rm _shift amount =>
      (rd < 32)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat /\
      (amount < (if is64 then 64 else 32))%N
  | a64_mul_reg _is64 rd rn rm =>
      (rd < 31)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_madd _is64 rd rn rm ra =>
      (rd < 31)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat /\ (ra < 31)%nat
  | a64_msub _is64 rd rn rm ra =>
      (rd < 31)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat /\ (ra < 31)%nat
  | a64_udiv _is64 rd rn rm =>
      (rd < 31)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_sdiv _is64 rd rn rm =>
      (rd < 31)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_neg_reg _is64 rd rm =>
      (rd < 31)%nat /\ (rm < 31)%nat
  | a64_ubfx is64 rd rn lsb width =>
      (rd < 31)%nat /\ (rn < 31)%nat /\
      (1 <= width)%N /\
      (N.add lsb width <= (if is64 then 64 else 32))%N
  | a64_sbfx is64 rd rn lsb width =>
      (rd < 31)%nat /\ (rn < 31)%nat /\
      (1 <= width)%N /\
      (N.add lsb width <= (if is64 then 64 else 32))%N
  | a64_shift_reg _is64 _op rd rn rm =>
      (rd < 31)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_ror_reg _is64 rd rn rm =>
      (rd < 31)%nat /\ (rn < 31)%nat /\ (rm < 31)%nat
  | a64_shift_imm is64 _op rd rn sh =>
      (rd < 31)%nat /\ (rn < 31)%nat /\
      (sh < (if is64 then 64 else 32))%N
  | a64_rev16 _is64 rd rn => (rd < 31)%nat /\ (rn < 31)%nat
  | a64_rev _is64 rd rn => (rd < 31)%nat /\ (rn < 31)%nat
  | a64_mrs_cntfrq rt => (rt < 32)%nat
  | a64_mrs_cntvct rt => (rt < 32)%nat
  | a64_nop => True
  | a64_wfi => True
  | a64_ret => True
  end.

Lemma a64_encode_length :
  forall i, length (a64_encode i) = 4%nat.
Proof.
  intro i. unfold a64_encode. apply a64_le32_length.
Qed.

Lemma a64_encode_byte_lt :
  forall i b,
    In b (a64_encode i) ->
    (b < 256)%N.
Proof.
  intros i b Hin. unfold a64_encode in Hin.
  exact (a64_le32_byte_lt (a64_word i) b Hin).
Qed.

Example a64_encode_movz_smoke :
  a64_encode (a64_movz_w 1 0x900%N 1) =
  [0x01%N; 0x20%N; 0xA1%N; 0x52%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_movn_w_zero_smoke :
  a64_encode (a64_movn_w 0 0%N 0) =
  [0x00%N; 0x00%N; 0x80%N; 0x12%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_movn_x_smoke :
  a64_encode (a64_movn_x 1 0x1234%N 0) =
  [0x81%N; 0x46%N; 0x82%N; 0x92%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_movn_w_hw1_smoke :
  a64_encode (a64_movn_w 2 1%N 1) =
  [0x22%N; 0x00%N; 0xA0%N; 0x12%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_movn_x_hw3_smoke :
  a64_encode (a64_movn_x 3 0xFFFF%N 3) =
  [0xE3%N; 0xFF%N; 0xFF%N; 0x92%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_movz_w2_smoke :
  a64_encode (a64_movz_w 2 0%N 0) =
  [0x02%N; 0x00%N; 0x80%N; 0x52%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_movz_7ff_smoke :
  a64_encode (a64_movz_w 2 0x7FF%N 0) =
  [0xE2%N; 0xFF%N; 0x80%N; 0x52%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_str_w_smoke :
  a64_encode (a64_str_w 2 1 12%N) =
  [0x22%N; 0x30%N; 0x00%N; 0xB9%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_subs_w_smoke :
  a64_encode (a64_subs_w_imm 5 5 1%N) =
  [0xA5%N; 0x04%N; 0x00%N; 0x71%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_movz_x_smoke :
  a64_encode (a64_movz_x 24 0x900%N 1) =
  [0x18%N; 0x20%N; 0xA1%N; 0xD2%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_br_smoke :
  a64_encode (a64_br 30) =
  [0xC0%N; 0x03%N; 0x1F%N; 0xD6%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_bl_smoke :
  a64_encode (a64_bl 2%N) =
  [0x02%N; 0x00%N; 0x00%N; 0x94%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_blr_smoke :
  a64_encode (a64_blr 5) =
  [0xA0%N; 0x00%N; 0x3F%N; 0xD6%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_b_neg_smoke :
  a64_encode (a64_b 0x3FFFFFE%N) =
  [0xFE%N; 0xFF%N; 0xFF%N; 0x17%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_b_smoke :
  a64_encode (a64_b 0%N) =
  [0x00%N; 0x00%N; 0x00%N; 0x14%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_b_cond_smoke :
  a64_encode (a64_b_cond 1%N 0x7FFFD%N) =
  [0xA1%N; 0xFF%N; 0xFF%N; 0x54%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_mov_x_reg_smoke :
  a64_encode (a64_mov_x_reg 2 19) =
  [0xE2%N; 0x03%N; 0x13%N; 0xAA%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_add_x_lsl12_smoke :
  a64_encode (a64_add_x_imm_lsl12 1 1 2%N) =
  [0x21%N; 0x08%N; 0x40%N; 0x91%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_adr_smoke :
  a64_encode (a64_adr 4 0x18%N) =
  [0xC4%N; 0x00%N; 0x00%N; 0x10%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrb_post_smoke :
  a64_encode (a64_ldrb_w_post 3 4 1%N) =
  [0x83%N; 0x14%N; 0x40%N; 0x38%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldr_w_idx_smoke :
  a64_encode (a64_ldr_w_idx 13 21 10) =
  [0xAD%N; 0x7A%N; 0x6A%N; 0xB8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_str_w_idx_smoke :
  a64_encode (a64_str_w_idx 31 21 9) =
  [0xBF%N; 0x7A%N; 0x29%N; 0xB8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldr_x_idx_smoke :
  a64_encode (a64_ldr_x_idx 1 19 3) =
  [0x61%N; 0x7A%N; 0x63%N; 0xF8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_str_x_idx_smoke :
  a64_encode (a64_str_x_idx 1 19 3) =
  [0x61%N; 0x7A%N; 0x23%N; 0xF8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_and_reg_smoke :
  a64_encode (a64_logic_reg false a64_op_and 3 3 23) =
  [0x63%N; 0x00%N; 0x17%N; 0x0A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_orr_reg_smoke :
  a64_encode (a64_logic_reg false a64_op_orr 2 2 3) =
  [0x42%N; 0x00%N; 0x03%N; 0x2A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_add_reg_smoke :
  a64_encode (a64_add_reg false false 13 13 11) =
  [0xAD%N; 0x01%N; 0x0B%N; 0x0B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_mul_x_reg_smoke :
  a64_encode (a64_mul_reg true 2 13 14) =
  [0xA2%N; 0x7D%N; 0x0E%N; 0x9B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_neg_w_reg_smoke :
  a64_encode (a64_neg_reg false 0 0) =
  [0xE0%N; 0x03%N; 0x00%N; 0x4B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ubfx_w_smoke :
  a64_encode (a64_ubfx false 14 11 0%N 5%N) =
  [0x6E%N; 0x11%N; 0x00%N; 0x53%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ubfx_x_smoke :
  a64_encode (a64_ubfx true 1 1 16%N 32%N) =
  [0x21%N; 0xBC%N; 0x50%N; 0xD3%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ubfx_lsb_smoke :
  a64_encode (a64_ubfx false 4 2 3%N 1%N) =
  [0x44%N; 0x0C%N; 0x03%N; 0x53%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sbfx_w_smoke :
  a64_encode (a64_sbfx false 14 11 0%N 16%N) =
  [0x6E%N; 0x3D%N; 0x00%N; 0x13%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sbfx_x_smoke :
  a64_encode (a64_sbfx true 13 13 0%N 32%N) =
  [0xAD%N; 0x7D%N; 0x40%N; 0x93%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sbfx_lsb_smoke :
  a64_encode (a64_sbfx false 2 3 4%N 8%N) =
  [0x62%N; 0x2C%N; 0x04%N; 0x13%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_lsl_imm_w_smoke :
  a64_encode (a64_shift_imm false a64_shift_lsl 4 4 3%N) =
  [0x84%N; 0x70%N; 0x1D%N; 0x53%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_lsr_imm_w_smoke :
  a64_encode (a64_shift_imm false a64_shift_lsr 3 3 1%N) =
  [0x63%N; 0x7C%N; 0x01%N; 0x53%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_lsr_imm_x_smoke :
  a64_encode (a64_shift_imm true a64_shift_lsr 2 2 32%N) =
  [0x42%N; 0xFC%N; 0x60%N; 0xD3%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_asr_imm_x_smoke :
  a64_encode (a64_shift_imm true a64_shift_asr 2 2 32%N) =
  [0x42%N; 0xFC%N; 0x60%N; 0x93%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_lsl_imm_x_48_smoke :
  a64_encode (a64_shift_imm true a64_shift_lsl 17 2 48%N) =
  [0x51%N; 0x3C%N; 0x50%N; 0xD3%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_adds_w_reg_smoke :
  a64_encode (a64_adds_reg false false 2 13 14) =
  [0xA2%N; 0x01%N; 0x0E%N; 0x2B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_subs_w_reg_smoke :
  a64_encode (a64_adds_reg false true 2 13 14) =
  [0xA2%N; 0x01%N; 0x0E%N; 0x6B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_cmp_w_reg_smoke :
  a64_encode (a64_adds_reg false true 31 2 14) =
  [0x5F%N; 0x00%N; 0x0E%N; 0x6B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_subs_x_smoke :
  a64_encode (a64_adds_reg true true 2 13 14) =
  [0xA2%N; 0x01%N; 0x0E%N; 0xEB%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_add_shift_x_smoke :
  a64_encode (a64_add_shift true false 13 26 8
    a64_shift_lsl 2%N) =
  [0x4D%N; 0x0B%N; 0x08%N; 0x8B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_add_shift_w_smoke :
  a64_encode (a64_add_shift false false 6 6 5
    a64_shift_lsl 15%N) =
  [0xC6%N; 0x3C%N; 0x05%N; 0x0B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sub_shift_w_smoke :
  a64_encode (a64_add_shift false true 2 5 4
    a64_shift_lsl 1%N) =
  [0xA2%N; 0x04%N; 0x04%N; 0x4B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sxtb_w_smoke :
  a64_encode (a64_sxtb_w 2 3) =
  [0x62%N; 0x1C%N; 0x00%N; 0x13%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sxtb_x_smoke :
  a64_encode (a64_sxtb_x 2 3) =
  [0x62%N; 0x1C%N; 0x40%N; 0x93%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sxth_w_smoke :
  a64_encode (a64_sxth_w 4 5) =
  [0xA4%N; 0x3C%N; 0x00%N; 0x13%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sxth_x_smoke :
  a64_encode (a64_sxth_x 4 5) =
  [0xA4%N; 0x3C%N; 0x40%N; 0x93%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sxtw_x_smoke :
  a64_encode (a64_sxtw_x 6 7) =
  [0xE6%N; 0x7C%N; 0x40%N; 0x93%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_uxtb_w_smoke :
  a64_encode (a64_uxtb_w 2 3) =
  [0x62%N; 0x1C%N; 0x00%N; 0x53%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_uxth_w_smoke :
  a64_encode (a64_uxth_w 4 5) =
  [0xA4%N; 0x3C%N; 0x00%N; 0x53%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_cinc_w_smoke :
  a64_encode (a64_cinc false 2 3 0%N) =
  [0x62%N; 0x14%N; 0x83%N; 0x1A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_cinv_w_smoke :
  a64_encode (a64_cinv false 4 5 0%N) =
  [0xA4%N; 0x10%N; 0x85%N; 0x5A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_cneg_x_smoke :
  a64_encode (a64_cneg true 6 7 0%N) =
  [0xE6%N; 0x14%N; 0x87%N; 0xDA%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_adc_w_smoke :
  a64_encode (a64_adc false false false 2 13 14) =
  [0xA2%N; 0x01%N; 0x0E%N; 0x1A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_adcs_x_smoke :
  a64_encode (a64_adc true false true 3 4 5) =
  [0x83%N; 0x00%N; 0x05%N; 0xBA%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sbc_w_smoke :
  a64_encode (a64_adc false true false 6 7 8) =
  [0xE6%N; 0x00%N; 0x08%N; 0x5A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sbcs_x_smoke :
  a64_encode (a64_adc true true true 9 10 11) =
  [0x49%N; 0x01%N; 0x0B%N; 0xFA%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_cmn_reg_smoke :
  a64_encode (a64_cmn_reg false 2 3) =
  [0x5F%N; 0x00%N; 0x03%N; 0x2B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_cmn_shift_smoke :
  a64_encode (a64_cmn_shift true 2 3 a64_shift_lsl 1%N) =
  [0x5F%N; 0x04%N; 0x03%N; 0xAB%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_negs_w_smoke :
  a64_encode (a64_negs false 2 3) =
  [0xE2%N; 0x03%N; 0x03%N; 0x6B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_csetm_eq_smoke :
  a64_encode (a64_csetm false 3 0%N) =
  [0xE3%N; 0x13%N; 0x9F%N; 0x5A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_tst_reg_smoke :
  a64_encode (a64_tst_reg false 2 3) =
  [0x5F%N; 0x00%N; 0x03%N; 0x6A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_tst_shift_smoke :
  a64_encode (a64_tst_shift false 2 3 a64_shift_lsl 1%N) =
  [0x5F%N; 0x04%N; 0x03%N; 0x6A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_csinv_w_smoke :
  a64_encode (a64_csinv false 2 5 6 0%N) =
  [0xA2%N; 0x00%N; 0x86%N; 0x5A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_csneg_x_smoke :
  a64_encode (a64_csneg true 9 10 11 1%N) =
  [0x49%N; 0x15%N; 0x8B%N; 0xDA%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_cset_eq_smoke :
  a64_encode (a64_cset false 3 0%N) =
  [0xE3%N; 0x17%N; 0x9F%N; 0x1A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_csel_w_smoke :
  a64_encode (a64_csel false false 2 5 6 1%N) =
  [0xA2%N; 0x10%N; 0x86%N; 0x1A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_orr_shift_x_smoke :
  a64_encode (a64_logic_shift true a64_op_orr false 7 7 13
    a64_shift_lsl 16%N) =
  [0xE7%N; 0x40%N; 0x0D%N; 0xAA%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_bic_w_smoke :
  a64_encode (a64_logic_shift false a64_op_and true 1 1 5
    a64_shift_lsl 0%N) =
  [0x21%N; 0x00%N; 0x25%N; 0x0A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_mvn_w_smoke :
  a64_encode (a64_logic_shift false a64_op_orr true 2 31 31
    a64_shift_lsl 0%N) =
  [0xE2%N; 0x03%N; 0x3F%N; 0x2A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_orr_shift_w_smoke :
  a64_encode (a64_logic_shift false a64_op_orr false 13 13 11
    a64_shift_lsl 16%N) =
  [0xAD%N; 0x41%N; 0x0B%N; 0x2A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldr_x_post_smoke :
  a64_encode (a64_ldr_x_post 4 1 8%N) =
  [0x24%N; 0x84%N; 0x40%N; 0xF8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_str_x_post_smoke :
  a64_encode (a64_str_x_post 4 2 8%N) =
  [0x44%N; 0x84%N; 0x00%N; 0xF8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldr_w_post_smoke :
  a64_encode (a64_ldr_w_post 3 4 4%N) =
  [0x83%N; 0x44%N; 0x40%N; 0xB8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_str_w_post_neg_smoke :
  a64_encode (a64_str_w_post 3 4 0x1FC%N) =
  [0x83%N; 0xC4%N; 0x1F%N; 0xB8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrb_w_smoke :
  a64_encode (a64_ldrb_w 3 4 5%N) =
  [0x83%N; 0x14%N; 0x40%N; 0x39%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_strb_w_smoke :
  a64_encode (a64_strb_w 13 24 0%N) =
  [0x0D%N; 0x03%N; 0x00%N; 0x39%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_strh_w_smoke :
  a64_encode (a64_strh_w 14 24 3%N) =
  [0x0E%N; 0x0F%N; 0x00%N; 0x79%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrh_w_idx_smoke :
  a64_encode (a64_ldrh_w_idx 2 27 13) =
  [0x62%N; 0x7B%N; 0x6D%N; 0x78%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_strh_w_idx_smoke :
  a64_encode (a64_strh_w_idx 14 27 13) =
  [0x6E%N; 0x7B%N; 0x2D%N; 0x78%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_lsr_reg_smoke :
  a64_encode (a64_shift_reg false a64_shift_lsr 3 20 5) =
  [0x83%N; 0x26%N; 0xC5%N; 0x1A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_asr_reg_smoke :
  a64_encode (a64_shift_reg false a64_shift_asr 2 13 14) =
  [0xA2%N; 0x29%N; 0xCE%N; 0x1A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_lsl_x_reg_smoke :
  a64_encode (a64_shift_reg true a64_shift_lsl 2 13 14) =
  [0xA2%N; 0x21%N; 0xCE%N; 0x9A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_rev16_w_smoke :
  a64_encode (a64_rev16 false 2 2) =
  [0x42%N; 0x04%N; 0xC0%N; 0x5A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_rev_x_smoke :
  a64_encode (a64_rev true 1 1) =
  [0x21%N; 0x08%N; 0xC0%N; 0xDA%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_madd_w_smoke :
  a64_encode (a64_madd false 6 4 7 6) =
  [0x86%N; 0x18%N; 0x07%N; 0x1B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_msub_w_smoke :
  a64_encode (a64_msub false 5 5 7 6) =
  [0xA5%N; 0x98%N; 0x07%N; 0x1B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_udiv_x_smoke :
  a64_encode (a64_udiv true 13 13 14) =
  [0xAD%N; 0x09%N; 0xCE%N; 0x9A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_udiv_w_smoke :
  a64_encode (a64_udiv false 3 13 14) =
  [0xA3%N; 0x09%N; 0xCE%N; 0x1A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sdiv_w_smoke :
  a64_encode (a64_sdiv false 2 13 14) =
  [0xA2%N; 0x0D%N; 0xCE%N; 0x1A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sdiv_x_smoke :
  a64_encode (a64_sdiv true 13 13 14) =
  [0xAD%N; 0x0D%N; 0xCE%N; 0x9A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_stnp_x_smoke :
  a64_encode (a64_stnp_x 29 30 31 2%N) =
  [0xFD%N; 0x7B%N; 0x01%N; 0xA8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldnp_x_smoke :
  a64_encode (a64_ldnp_x 29 30 31 2%N) =
  [0xFD%N; 0x7B%N; 0x41%N; 0xA8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_stnp_w_neg_smoke :
  a64_encode (a64_stnp_w 1 2 3 0x7F%N) =
  [0x61%N; 0x88%N; 0x3F%N; 0x28%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldnp_w_neg_smoke :
  a64_encode (a64_ldnp_w 1 2 3 0x7F%N) =
  [0x61%N; 0x88%N; 0x7F%N; 0x28%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldpsw_x_smoke :
  a64_encode (a64_ldpsw_x 4 5 6 2%N) =
  [0xC4%N; 0x14%N; 0x41%N; 0x69%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_stp_x_pre_smoke :
  a64_encode (a64_stp_x_pre 29 30 31 0x7E%N) =
  [0xFD%N; 0x7B%N; 0xBF%N; 0xA9%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldp_x_pre_smoke :
  a64_encode (a64_ldp_x_pre 29 30 31 0x7E%N) =
  [0xFD%N; 0x7B%N; 0xFF%N; 0xA9%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_stp_w_pre_neg_smoke :
  a64_encode (a64_stp_w_pre 1 2 3 0x7F%N) =
  [0x61%N; 0x88%N; 0xBF%N; 0x29%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldp_w_pre_smoke :
  a64_encode (a64_ldp_w_pre 4 5 6 2%N) =
  [0xC4%N; 0x14%N; 0xC1%N; 0x29%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_stp_x_post_smoke :
  a64_encode (a64_stp_x_post 29 30 31 2%N) =
  [0xFD%N; 0x7B%N; 0x81%N; 0xA8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldp_x_post_smoke :
  a64_encode (a64_ldp_x_post 29 30 31 2%N) =
  [0xFD%N; 0x7B%N; 0xC1%N; 0xA8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_stp_w_post_neg_smoke :
  a64_encode (a64_stp_w_post 1 2 3 0x7F%N) =
  [0x61%N; 0x88%N; 0xBF%N; 0x28%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldp_w_post_smoke :
  a64_encode (a64_ldp_w_post 4 5 6 2%N) =
  [0xC4%N; 0x14%N; 0xC1%N; 0x28%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_stp_x_smoke :
  a64_encode (a64_stp_x 29 30 31 2%N) =
  [0xFD%N; 0x7B%N; 0x01%N; 0xA9%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldp_x_smoke :
  a64_encode (a64_ldp_x 29 30 31 2%N) =
  [0xFD%N; 0x7B%N; 0x41%N; 0xA9%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_stp_w_neg_smoke :
  a64_encode (a64_stp_w 1 2 3 0x7F%N) =
  [0x61%N; 0x88%N; 0x3F%N; 0x29%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldp_w_smoke :
  a64_encode (a64_ldp_w 4 5 6 2%N) =
  [0xC4%N; 0x14%N; 0x41%N; 0x29%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldurb_w_smoke :
  a64_encode (a64_ldurb_w 5 6 3%N) =
  [0xC5%N; 0x30%N; 0x40%N; 0x38%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sturb_w_smoke :
  a64_encode (a64_sturb_w 13 24 1%N) =
  [0x0D%N; 0x13%N; 0x00%N; 0x38%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldurh_w_smoke :
  a64_encode (a64_ldurh_w 2 3 2%N) =
  [0x62%N; 0x20%N; 0x40%N; 0x78%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_sturh_w_smoke :
  a64_encode (a64_sturh_w 7 8 4%N) =
  [0x07%N; 0x41%N; 0x00%N; 0x78%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldur_w_smoke :
  a64_encode (a64_ldur_w 3 4 4%N) =
  [0x83%N; 0x40%N; 0x40%N; 0xB8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_stur_w_neg_smoke :
  a64_encode (a64_stur_w 3 4 0x1FC%N) =
  [0x83%N; 0xC0%N; 0x1F%N; 0xB8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldur_x_smoke :
  a64_encode (a64_ldur_x 4 1 8%N) =
  [0x24%N; 0x80%N; 0x40%N; 0xF8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_stur_x_smoke :
  a64_encode (a64_stur_x 4 2 8%N) =
  [0x44%N; 0x80%N; 0x00%N; 0xF8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrb_w_pre_smoke :
  a64_encode (a64_ldrb_w_pre 5 6 3%N) =
  [0xC5%N; 0x3C%N; 0x40%N; 0x38%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_strb_w_pre_smoke :
  a64_encode (a64_strb_w_pre 13 24 1%N) =
  [0x0D%N; 0x1F%N; 0x00%N; 0x38%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrh_w_pre_smoke :
  a64_encode (a64_ldrh_w_pre 2 3 4%N) =
  [0x62%N; 0x4C%N; 0x40%N; 0x78%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_strh_w_pre_smoke :
  a64_encode (a64_strh_w_pre 7 8 2%N) =
  [0x07%N; 0x2D%N; 0x00%N; 0x78%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldr_w_pre_smoke :
  a64_encode (a64_ldr_w_pre 3 4 4%N) =
  [0x83%N; 0x4C%N; 0x40%N; 0xB8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_str_w_pre_neg_smoke :
  a64_encode (a64_str_w_pre 3 4 0x1FC%N) =
  [0x83%N; 0xCC%N; 0x1F%N; 0xB8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldr_x_pre_smoke :
  a64_encode (a64_ldr_x_pre 4 1 8%N) =
  [0x24%N; 0x8C%N; 0x40%N; 0xF8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_str_x_pre_smoke :
  a64_encode (a64_str_x_pre 4 2 8%N) =
  [0x44%N; 0x8C%N; 0x00%N; 0xF8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrsb_w_idx_smoke :
  a64_encode (a64_ldrsb_w_idx 2 3 4) =
  [0x62%N; 0x78%N; 0xE4%N; 0x38%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrsb_x_idx_smoke :
  a64_encode (a64_ldrsb_x_idx 1 4 5) =
  [0x81%N; 0x78%N; 0xA5%N; 0x38%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrsh_w_idx_smoke :
  a64_encode (a64_ldrsh_w_idx 5 6 7) =
  [0xC5%N; 0x78%N; 0xE7%N; 0x78%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrsh_x_idx_smoke :
  a64_encode (a64_ldrsh_x_idx 4 5 6) =
  [0xA4%N; 0x78%N; 0xA6%N; 0x78%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrsw_x_idx_smoke :
  a64_encode (a64_ldrsw_x_idx 6 7 8) =
  [0xE6%N; 0x78%N; 0xA8%N; 0xB8%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_adrp_pos_smoke :
  a64_encode (a64_adrp 4 1%N) =
  [0x04%N; 0x00%N; 0x00%N; 0xB0%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_adrp_neg_smoke :
  a64_encode (a64_adrp 2 0x1FFFFF%N) =
  [0xE2%N; 0xFF%N; 0xFF%N; 0xF0%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_strb_w_post_smoke :
  a64_encode (a64_strb_w_post 13 24 1%N) =
  [0x0D%N; 0x17%N; 0x00%N; 0x38%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrh_w_post_smoke :
  a64_encode (a64_ldrh_w_post 2 3 0x1FE%N) =
  [0x62%N; 0xE4%N; 0x5F%N; 0x78%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_strh_w_post_smoke :
  a64_encode (a64_strh_w_post 5 6 4%N) =
  [0xC5%N; 0x44%N; 0x00%N; 0x78%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrsb_w_smoke :
  a64_encode (a64_ldrsb_w 2 3 5%N) =
  [0x62%N; 0x14%N; 0xC0%N; 0x39%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrsb_x_smoke :
  a64_encode (a64_ldrsb_x 1 4 1%N) =
  [0x81%N; 0x04%N; 0x80%N; 0x39%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrsh_w_smoke :
  a64_encode (a64_ldrsh_w 5 6 4%N) =
  [0xC5%N; 0x10%N; 0xC0%N; 0x79%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrsh_x_smoke :
  a64_encode (a64_ldrsh_x 4 5 3%N) =
  [0xA4%N; 0x0C%N; 0x80%N; 0x79%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrsw_x_smoke :
  a64_encode (a64_ldrsw_x 6 7 2%N) =
  [0xE6%N; 0x08%N; 0x80%N; 0xB9%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_adds_shift_x_smoke :
  a64_encode (a64_adds_shift true false 2 13 14
    a64_shift_lsl 4%N) =
  [0xA2%N; 0x11%N; 0x0E%N; 0xAB%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_subs_shift_w_smoke :
  a64_encode (a64_adds_shift false true 3 4 5
    a64_shift_lsl 2%N) =
  [0x83%N; 0x08%N; 0x05%N; 0x6B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_cmp_shift_w_smoke :
  a64_encode (a64_adds_shift false true 31 2 3
    a64_shift_lsl 1%N) =
  [0x5F%N; 0x04%N; 0x03%N; 0x6B%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ldrb_w_idx_smoke :
  a64_encode (a64_ldrb_w_idx 3 4 5) =
  [0x83%N; 0x78%N; 0x65%N; 0x38%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_strb_w_idx_smoke :
  a64_encode (a64_strb_w_idx 13 24 6) =
  [0x0D%N; 0x7B%N; 0x26%N; 0x38%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ror_w_smoke :
  a64_encode (a64_ror_reg false 2 13 14) =
  [0xA2%N; 0x2D%N; 0xCE%N; 0x1A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ror_x_smoke :
  a64_encode (a64_ror_reg true 13 13 14) =
  [0xAD%N; 0x2D%N; 0xCE%N; 0x9A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_mrs_cntfrq_smoke :
  a64_encode (a64_mrs_cntfrq 14) =
  [0x0E%N; 0xE0%N; 0x3B%N; 0xD5%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_mrs_cntvct_smoke :
  a64_encode (a64_mrs_cntvct 13) =
  [0x4D%N; 0xE0%N; 0x3B%N; 0xD5%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_wfi_smoke :
  a64_encode a64_wfi =
  [0x7F%N; 0x20%N; 0x03%N; 0xD5%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_nop_smoke :
  a64_encode a64_nop =
  [0x1F%N; 0x20%N; 0x03%N; 0xD5%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ret_smoke :
  a64_encode a64_ret =
  [0xC0%N; 0x03%N; 0x5F%N; 0xD6%N].
Proof. vm_compute. reflexivity. Qed.

Print Assumptions a64_le32_length.
Print Assumptions a64_le32_byte_lt.
Print Assumptions a64_encode_length.
Print Assumptions a64_encode_byte_lt.
Print Assumptions a64_encode_stnp_x_smoke.
Print Assumptions a64_encode_ldnp_x_smoke.
Print Assumptions a64_encode_stnp_w_neg_smoke.
Print Assumptions a64_encode_ldnp_w_neg_smoke.
Print Assumptions a64_encode_ldpsw_x_smoke.
Print Assumptions a64_encode_stp_x_pre_smoke.
Print Assumptions a64_encode_ldp_x_pre_smoke.
Print Assumptions a64_encode_stp_w_pre_neg_smoke.
Print Assumptions a64_encode_ldp_w_pre_smoke.
Print Assumptions a64_encode_stp_x_post_smoke.
Print Assumptions a64_encode_ldp_x_post_smoke.
Print Assumptions a64_encode_stp_w_post_neg_smoke.
Print Assumptions a64_encode_ldp_w_post_smoke.
Print Assumptions a64_encode_stp_x_smoke.
Print Assumptions a64_encode_ldp_x_smoke.
Print Assumptions a64_encode_stp_w_neg_smoke.
Print Assumptions a64_encode_ldp_w_smoke.
Print Assumptions a64_encode_ldurb_w_smoke.
Print Assumptions a64_encode_sturb_w_smoke.
Print Assumptions a64_encode_ldurh_w_smoke.
Print Assumptions a64_encode_sturh_w_smoke.
Print Assumptions a64_encode_ldur_w_smoke.
Print Assumptions a64_encode_stur_w_neg_smoke.
Print Assumptions a64_encode_ldur_x_smoke.
Print Assumptions a64_encode_stur_x_smoke.
Print Assumptions a64_encode_ldrb_w_pre_smoke.
Print Assumptions a64_encode_strb_w_pre_smoke.
Print Assumptions a64_encode_ldrh_w_pre_smoke.
Print Assumptions a64_encode_strh_w_pre_smoke.
Print Assumptions a64_encode_ldr_w_pre_smoke.
Print Assumptions a64_encode_str_w_pre_neg_smoke.
Print Assumptions a64_encode_ldr_x_pre_smoke.
Print Assumptions a64_encode_str_x_pre_smoke.
Print Assumptions a64_encode_ldrsb_w_idx_smoke.
Print Assumptions a64_encode_ldrsb_x_idx_smoke.
Print Assumptions a64_encode_ldrsh_w_idx_smoke.
Print Assumptions a64_encode_ldrsh_x_idx_smoke.
Print Assumptions a64_encode_ldrsw_x_idx_smoke.
Print Assumptions a64_encode_adrp_pos_smoke.
Print Assumptions a64_encode_adrp_neg_smoke.
Print Assumptions a64_encode_strb_w_post_smoke.
Print Assumptions a64_encode_ldrh_w_post_smoke.
Print Assumptions a64_encode_strh_w_post_smoke.
Print Assumptions a64_encode_ldrsb_w_smoke.
Print Assumptions a64_encode_ldrsb_x_smoke.
Print Assumptions a64_encode_ldrsh_w_smoke.
Print Assumptions a64_encode_ldrsh_x_smoke.
Print Assumptions a64_encode_ldrsw_x_smoke.
Print Assumptions a64_encode_adds_shift_x_smoke.
Print Assumptions a64_encode_subs_shift_w_smoke.
Print Assumptions a64_encode_cmp_shift_w_smoke.
Print Assumptions a64_encode_ldrb_w_idx_smoke.
Print Assumptions a64_encode_strb_w_idx_smoke.
Print Assumptions a64_encode_ror_w_smoke.
Print Assumptions a64_encode_ror_x_smoke.
Print Assumptions a64_encode_mrs_cntfrq_smoke.
Print Assumptions a64_encode_mrs_cntvct_smoke.
Print Assumptions a64_encode_sdiv_w_smoke.
Print Assumptions a64_encode_sdiv_x_smoke.
Print Assumptions a64_encode_wfi_smoke.
Print Assumptions a64_encode_movn_w_zero_smoke.
Print Assumptions a64_encode_movn_x_smoke.
Print Assumptions a64_encode_movn_w_hw1_smoke.
Print Assumptions a64_encode_movn_x_hw3_smoke.
Print Assumptions a64_encode_movz_smoke.
Print Assumptions a64_encode_str_w_smoke.
Print Assumptions a64_encode_subs_w_smoke.
Print Assumptions a64_encode_movz_x_smoke.
Print Assumptions a64_encode_br_smoke.
Print Assumptions a64_encode_bl_smoke.
Print Assumptions a64_encode_blr_smoke.
Print Assumptions a64_encode_b_neg_smoke.
Print Assumptions a64_encode_b_smoke.
Print Assumptions a64_encode_b_cond_smoke.
Print Assumptions a64_encode_mov_x_reg_smoke.
Print Assumptions a64_encode_add_x_lsl12_smoke.
Print Assumptions a64_encode_adr_smoke.
Print Assumptions a64_encode_ldrb_post_smoke.
Print Assumptions a64_encode_and_reg_smoke.
Print Assumptions a64_encode_orr_reg_smoke.
Print Assumptions a64_encode_add_reg_smoke.
Print Assumptions a64_encode_mul_x_reg_smoke.
Print Assumptions a64_encode_neg_w_reg_smoke.
Print Assumptions a64_encode_ldr_w_idx_smoke.
Print Assumptions a64_encode_str_w_idx_smoke.
Print Assumptions a64_encode_ldr_x_idx_smoke.
Print Assumptions a64_encode_str_x_idx_smoke.
Print Assumptions a64_encode_ubfx_w_smoke.
Print Assumptions a64_encode_ubfx_x_smoke.
Print Assumptions a64_encode_ubfx_lsb_smoke.
Print Assumptions a64_encode_lsr_reg_smoke.
Print Assumptions a64_encode_asr_reg_smoke.
Print Assumptions a64_encode_lsl_x_reg_smoke.
Print Assumptions a64_encode_rev16_w_smoke.
Print Assumptions a64_encode_rev_x_smoke.
Print Assumptions a64_encode_madd_w_smoke.
Print Assumptions a64_encode_msub_w_smoke.
Print Assumptions a64_encode_udiv_x_smoke.
Print Assumptions a64_encode_udiv_w_smoke.
Print Assumptions a64_encode_sbfx_w_smoke.
Print Assumptions a64_encode_sbfx_x_smoke.
Print Assumptions a64_encode_sbfx_lsb_smoke.
Print Assumptions a64_encode_ldrb_w_smoke.
Print Assumptions a64_encode_strb_w_smoke.
Print Assumptions a64_encode_strh_w_smoke.
Print Assumptions a64_encode_ldrh_w_idx_smoke.
Print Assumptions a64_encode_strh_w_idx_smoke.
Print Assumptions a64_encode_sbfx_lsb_smoke.
Print Assumptions a64_encode_lsl_imm_w_smoke.
Print Assumptions a64_encode_lsr_imm_w_smoke.
Print Assumptions a64_encode_lsr_imm_x_smoke.
Print Assumptions a64_encode_asr_imm_x_smoke.
Print Assumptions a64_encode_lsl_imm_x_48_smoke.
Print Assumptions a64_encode_add_shift_x_smoke.
Print Assumptions a64_encode_add_shift_w_smoke.
Print Assumptions a64_encode_sub_shift_w_smoke.
Print Assumptions a64_encode_sxtb_w_smoke.
Print Assumptions a64_encode_sxtb_x_smoke.
Print Assumptions a64_encode_sxth_w_smoke.
Print Assumptions a64_encode_sxth_x_smoke.
Print Assumptions a64_encode_sxtw_x_smoke.
Print Assumptions a64_encode_uxtb_w_smoke.
Print Assumptions a64_encode_uxth_w_smoke.
Print Assumptions a64_encode_cinc_w_smoke.
Print Assumptions a64_encode_cinv_w_smoke.
Print Assumptions a64_encode_cneg_x_smoke.
Print Assumptions a64_encode_adc_w_smoke.
Print Assumptions a64_encode_adcs_x_smoke.
Print Assumptions a64_encode_sbc_w_smoke.
Print Assumptions a64_encode_sbcs_x_smoke.
Print Assumptions a64_encode_cmn_reg_smoke.
Print Assumptions a64_encode_cmn_shift_smoke.
Print Assumptions a64_encode_negs_w_smoke.
Print Assumptions a64_encode_csetm_eq_smoke.
Print Assumptions a64_encode_tst_reg_smoke.
Print Assumptions a64_encode_tst_shift_smoke.
Print Assumptions a64_encode_csinv_w_smoke.
Print Assumptions a64_encode_csneg_x_smoke.
Print Assumptions a64_encode_cset_eq_smoke.
Print Assumptions a64_encode_csel_w_smoke.
Print Assumptions a64_encode_orr_shift_x_smoke.
Print Assumptions a64_encode_bic_w_smoke.
Print Assumptions a64_encode_mvn_w_smoke.
Print Assumptions a64_encode_orr_shift_w_smoke.
Print Assumptions a64_encode_ldr_x_post_smoke.
Print Assumptions a64_encode_str_x_post_smoke.
Print Assumptions a64_encode_ldr_w_post_smoke.
Print Assumptions a64_encode_str_w_post_neg_smoke.

Print Assumptions a64_encode_subs_w_reg_smoke.
Print Assumptions a64_encode_cmp_w_reg_smoke.
Print Assumptions a64_encode_subs_x_smoke.
