(** * Concrete AArch64 word decoder for the seeded instruction subset

    [a64_decode_word] inverts the encoding of the A64 subset introduced
    in `MinskyNaN16LiteralA64Asm.v` at the word level.  Concrete decode
    examples are checked against the same instruction words used by the
    encoding smoke tests. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralA64Asm.

Open Scope N_scope.

Definition a64_dec_rd (w : N) : nat :=
  N.to_nat (N.land w 0x1F%N).

Definition a64_dec_rn (w : N) : nat :=
  N.to_nat (N.land (N.shiftr w 5) 0x1F%N).

Definition a64_dec_imm12 (w : N) : N :=
  N.land (N.shiftr w 10) 0xFFF%N.

Definition a64_dec_imm16 (w : N) : N :=
  N.land (N.shiftr w 5) 0xFFFF%N.

Definition a64_dec_hw (w : N) : nat :=
  N.to_nat (N.land (N.shiftr w 21) 3%N).

Definition a64_dec_imm26 (w : N) : N :=
  N.land w 0x3FFFFFF%N.

Definition a64_dec_imm19 (w : N) : N :=
  N.land (N.shiftr w 5) 0x7FFFF%N.

Definition a64_dec_rm (w : N) : nat :=
  N.to_nat (N.land (N.shiftr w 16) 0x1F%N).

Definition a64_dec_cond (w : N) : N :=
  N.land w 0xF%N.

Definition a64_dec_adr_imm (w : N) : N :=
  N.lor (N.shiftl (N.land (N.shiftr w 5) 0x7FFFF%N) 2)
        (N.land (N.shiftr w 29) 3%N).

Definition a64_dec_imm9 (w : N) : N :=
  N.land (N.shiftr w 12) 0x1FF%N.

Definition a64_decode_word (w : N) : option A64Instr :=
  if N.eqb (N.land w 0xFF800000%N) 0x52800000%N then
    Some (a64_movz_w (a64_dec_rd w) (a64_dec_imm16 w) (a64_dec_hw w))
  else if N.eqb (N.land w 0xFF800000%N) 0x72800000%N then
    Some (a64_movk_w (a64_dec_rd w) (a64_dec_imm16 w) (a64_dec_hw w))
  else if N.eqb (N.land w 0xFF800000%N) 0xD2800000%N then
    Some (a64_movz_x (a64_dec_rd w) (a64_dec_imm16 w) (a64_dec_hw w))
  else if N.eqb (N.land w 0xFF800000%N) 0xF2800000%N then
    Some (a64_movk_x (a64_dec_rd w) (a64_dec_imm16 w) (a64_dec_hw w))
  else if N.eqb (N.land w 0xFFE0FFE0%N) 0x2A0003E0%N then
    Some (a64_mov_w_reg (a64_dec_rd w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FFE0%N) 0xAA0003E0%N then
    Some (a64_mov_x_reg (a64_dec_rd w) (a64_dec_rm w))
  else if N.eqb (N.land w 0x9F000000%N) 0x10000000%N then
    Some (a64_adr (a64_dec_rd w) (a64_dec_adr_imm w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x11000000%N then
    Some (a64_add_w_imm (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x51000000%N then
    Some (a64_sub_w_imm (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x71000000%N then
    Some (a64_subs_w_imm (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x91000000%N then
    Some (a64_add_x_imm (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xD1000000%N then
    Some (a64_sub_x_imm (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xB9400000%N then
    Some (a64_ldr_w (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xB9000000%N then
    Some (a64_str_w (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xF9400000%N then
    Some (a64_ldr_x (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xF9000000%N then
    Some (a64_str_x (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x91400000%N then
    Some (a64_add_x_imm_lsl12 (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xD1400000%N then
    Some (a64_sub_x_imm_lsl12 (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x38400400%N then
    Some (a64_ldrb_w_post (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFF000000%N) 0x34000000%N then
    Some (a64_cbz_w (a64_dec_rd w) (a64_dec_imm19 w))
  else if N.eqb (N.land w 0xFF000000%N) 0x35000000%N then
    Some (a64_cbnz_w (a64_dec_rd w) (a64_dec_imm19 w))
  else if N.eqb (N.land w 0xFF000000%N) 0xB4000000%N then
    Some (a64_cbz_x (a64_dec_rd w) (a64_dec_imm19 w))
  else if N.eqb (N.land w 0xFF000000%N) 0xB5000000%N then
    Some (a64_cbnz_x (a64_dec_rd w) (a64_dec_imm19 w))
  else if N.eqb (N.land w 0xFFFFFC00%N) 0xD61F0000%N then
    Some (a64_br (a64_dec_rn w))
  else if N.eqb (N.land w 0xFFFFFC00%N) 0xD63F0000%N then
    Some (a64_blr (a64_dec_rn w))
  else if N.eqb (N.land w 0xFC000000%N) 0x14000000%N then
    Some (a64_b (a64_dec_imm26 w))
  else if N.eqb (N.land w 0xFC000000%N) 0x94000000%N then
    Some (a64_bl (a64_dec_imm26 w))
  else if N.eqb (N.land w 0xFF000010%N) 0x54000000%N then
    Some (a64_b_cond (a64_dec_cond w) (a64_dec_imm19 w))
  else if N.eqb w 0xD503201F%N then Some a64_nop
  else if N.eqb w 0xD65F03C0%N then Some a64_ret
  else None.

Example a64_decode_movz_smoke :
  a64_decode_word 0x52A12001%N =
  Some (a64_movz_w 1 0x900%N 1).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_movz_w2_smoke :
  a64_decode_word 0x52800002%N =
  Some (a64_movz_w 2 0%N 0).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_movz_7ff_smoke :
  a64_decode_word 0x5280FFE2%N =
  Some (a64_movz_w 2 0x7FF%N 0).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_movz_x_smoke :
  a64_decode_word 0xD2A12018%N =
  Some (a64_movz_x 24 0x900%N 1).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_str_w_smoke :
  a64_decode_word 0xB9003022%N =
  Some (a64_str_w 2 1 12%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_subs_w_smoke :
  a64_decode_word 0x710004A5%N =
  Some (a64_subs_w_imm 5 5 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_br_smoke :
  a64_decode_word 0xD61F03C0%N = Some (a64_br 30).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_b_smoke :
  a64_decode_word 0x14000000%N = Some (a64_b 0%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_b_cond_smoke :
  a64_decode_word 0x54FFFFA1%N =
  Some (a64_b_cond 1%N 0x7FFFD%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_mov_x_reg_smoke :
  a64_decode_word 0xAA1303E2%N = Some (a64_mov_x_reg 2 19).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_add_x_lsl12_smoke :
  a64_decode_word 0x91400821%N =
  Some (a64_add_x_imm_lsl12 1 1 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_adr_smoke :
  a64_decode_word 0x100000C4%N = Some (a64_adr 4 0x18%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrb_post_smoke :
  a64_decode_word 0x38401483%N = Some (a64_ldrb_w_post 3 4 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_nop_smoke :
  a64_decode_word 0xD503201F%N = Some a64_nop.
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ret_smoke :
  a64_decode_word 0xD65F03C0%N = Some a64_ret.
Proof. vm_compute. reflexivity. Qed.

Print Assumptions a64_decode_movz_smoke.
Print Assumptions a64_decode_str_w_smoke.
Print Assumptions a64_decode_subs_w_smoke.
Print Assumptions a64_decode_nop_smoke.
Print Assumptions a64_decode_ret_smoke.
Print Assumptions a64_decode_b_cond_smoke.
Print Assumptions a64_decode_mov_x_reg_smoke.
Print Assumptions a64_decode_add_x_lsl12_smoke.
Print Assumptions a64_decode_adr_smoke.
Print Assumptions a64_decode_ldrb_post_smoke.
