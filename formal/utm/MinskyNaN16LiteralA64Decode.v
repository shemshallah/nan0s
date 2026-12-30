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

Definition a64_dec_imm7 (w : N) : N :=
  N.land (N.shiftr w 15) 0x7F%N.

Definition a64_dec_rt2 (w : N) : nat :=
  N.to_nat (N.land (N.shiftr w 10) 0x1F%N).

Definition a64_dec_imm9 (w : N) : N :=
  N.land (N.shiftr w 12) 0x1FF%N.

Definition a64_dec_csel_cond (w : N) : N :=
  N.land (N.shiftr w 12) 0xF%N.

Definition a64_dec_shift_op (w : N) : option A64ShiftOp :=
  match N.to_nat (N.land (N.shiftr w 22) 3%N) with
  | 0%nat => Some a64_shift_lsl
  | 1%nat => Some a64_shift_lsr
  | 2%nat => Some a64_shift_asr
  | _ => None
  end.

Definition a64_dec_n_bit (w : N) : bool :=
  N.eqb (N.land (N.shiftr w 21) 1%N) 1%N.

Definition a64_dec_shift_amount (w : N) : N :=
  N.land (N.shiftr w 10) 0x3F%N.

Definition a64_decode_logic_shift
    (is64 : bool) (op : A64LogicOp) (w : N) : option A64Instr :=
  match a64_dec_shift_op w with
  | Some sop =>
      Some (a64_logic_shift is64 op (a64_dec_n_bit w)
        (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w)
        sop (a64_dec_shift_amount w))
  | None => None
  end.

Definition a64_dec_lsb (w : N) : N :=
  N.land (N.shiftr w 16) 0x3F%N.

Definition a64_dec_width_minus1 (w : N) : N :=
  N.land (N.shiftr w 10) 0x3F%N.

Definition a64_decode_word (w0 : N) : option A64Instr :=
  let w := N.land w0 0xFFFFFFFF%N in
  if N.eqb (N.land w 0xFF800000%N) 0x52800000%N then
    Some (a64_movz_w (a64_dec_rd w) (a64_dec_imm16 w) (a64_dec_hw w))
  else if N.eqb (N.land w 0xFF800000%N) 0x72800000%N then
    Some (a64_movk_w (a64_dec_rd w) (a64_dec_imm16 w) (a64_dec_hw w))
  else if N.eqb (N.land w 0xFF800000%N) 0x12800000%N then
    Some (a64_movn_w (a64_dec_rd w) (a64_dec_imm16 w) (a64_dec_hw w))
  else if N.eqb (N.land w 0xFF800000%N) 0xD2800000%N then
    Some (a64_movz_x (a64_dec_rd w) (a64_dec_imm16 w) (a64_dec_hw w))
  else if N.eqb (N.land w 0xFF800000%N) 0xF2800000%N then
    Some (a64_movk_x (a64_dec_rd w) (a64_dec_imm16 w) (a64_dec_hw w))
  else if N.eqb (N.land w 0xFF800000%N) 0x92800000%N then
    Some (a64_movn_x (a64_dec_rd w) (a64_dec_imm16 w) (a64_dec_hw w))
  else if N.eqb (N.land w 0xFFE0FFE0%N) 0x2A0003E0%N then
    Some (a64_mov_w_reg (a64_dec_rd w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FFE0%N) 0xAA0003E0%N then
    Some (a64_mov_x_reg (a64_dec_rd w) (a64_dec_rm w))
  else if N.eqb (N.land w 0x9F000000%N) 0x10000000%N then
    Some (a64_adr (a64_dec_rd w) (a64_dec_adr_imm w))
  else if N.eqb (N.land w 0x9F000000%N) 0x90000000%N then
    Some (a64_adrp (a64_dec_rd w) (a64_dec_adr_imm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x1AC00800%N then
    Some (a64_udiv false (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x9AC00800%N then
    Some (a64_udiv true (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x1AC00C00%N then
    Some (a64_sdiv false (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x9AC00C00%N then
    Some (a64_sdiv true (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x1AC02000%N then
    Some (a64_shift_reg false a64_shift_lsl (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x1AC02400%N then
    Some (a64_shift_reg false a64_shift_lsr (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x1AC02800%N then
    Some (a64_shift_reg false a64_shift_asr (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x9AC02000%N then
    Some (a64_shift_reg true a64_shift_lsl (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x9AC02400%N then
    Some (a64_shift_reg true a64_shift_lsr (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x9AC02800%N then
    Some (a64_shift_reg true a64_shift_asr (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x1AC02C00%N then
    Some (a64_ror_reg false (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x9AC02C00%N then
    Some (a64_ror_reg true (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFFFFC00%N) 0x5AC00400%N then
    Some (a64_rev16 false (a64_dec_rd w) (a64_dec_rn w))
  else if N.eqb (N.land w 0xFFFFFC00%N) 0xDAC00400%N then
    Some (a64_rev16 true (a64_dec_rd w) (a64_dec_rn w))
  else if N.eqb (N.land w 0xFFFFFC00%N) 0x5AC00800%N then
    Some (a64_rev false (a64_dec_rd w) (a64_dec_rn w))
  else if N.eqb (N.land w 0xFFFFFC00%N) 0xDAC00800%N then
    Some (a64_rev true (a64_dec_rd w) (a64_dec_rn w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x13000000%N then
    if N.eqb (a64_dec_width_minus1 w) 31%N
    then Some (a64_shift_imm false a64_shift_asr (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_lsb w))
    else if N.leb (a64_dec_lsb w) (a64_dec_width_minus1 w)
    then Some (a64_sbfx false (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_lsb w)
      (N.add (N.sub (a64_dec_width_minus1 w) (a64_dec_lsb w)) 1%N))
    else None
  else if N.eqb (N.land w 0xFFC00000%N) 0x93400000%N then
    if N.eqb (a64_dec_width_minus1 w) 63%N
    then Some (a64_shift_imm true a64_shift_asr (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_lsb w))
    else if N.leb (a64_dec_lsb w) (a64_dec_width_minus1 w)
    then Some (a64_sbfx true (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_lsb w)
      (N.add (N.sub (a64_dec_width_minus1 w) (a64_dec_lsb w)) 1%N))
    else None
  else if N.eqb (N.land w 0xFFC00000%N) 0x53000000%N then
    if N.eqb (a64_dec_width_minus1 w) 31%N
    then Some (a64_shift_imm false a64_shift_lsr (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_lsb w))
    else if N.eqb (N.add (a64_dec_width_minus1 w) 1%N) (a64_dec_lsb w)
    then Some (a64_shift_imm false a64_shift_lsl (a64_dec_rd w)
      (a64_dec_rn w) (N.sub 32%N (a64_dec_lsb w)))
    else if N.leb (a64_dec_lsb w) (a64_dec_width_minus1 w)
    then Some (a64_ubfx false (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_lsb w)
      (N.add (N.sub (a64_dec_width_minus1 w) (a64_dec_lsb w)) 1%N))
    else None
  else if N.eqb (N.land w 0xFFC00000%N) 0xD3400000%N then
    if N.eqb (a64_dec_width_minus1 w) 63%N
    then Some (a64_shift_imm true a64_shift_lsr (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_lsb w))
    else if N.eqb (N.add (a64_dec_width_minus1 w) 1%N) (a64_dec_lsb w)
    then Some (a64_shift_imm true a64_shift_lsl (a64_dec_rd w)
      (a64_dec_rn w) (N.sub 64%N (a64_dec_lsb w)))
    else if N.leb (a64_dec_lsb w) (a64_dec_width_minus1 w)
    then Some (a64_ubfx true (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_lsb w)
      (N.add (N.sub (a64_dec_width_minus1 w) (a64_dec_lsb w)) 1%N))
    else None
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x78607800%N then
    Some (a64_ldrh_w_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x78207800%N then
    Some (a64_strh_w_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x38607800%N then
    Some (a64_ldrb_w_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x38207800%N then
    Some (a64_strb_w_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x38E07800%N then
    Some (a64_ldrsb_w_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x38A07800%N then
    Some (a64_ldrsb_x_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x78E07800%N then
    Some (a64_ldrsh_w_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x78A07800%N then
    Some (a64_ldrsh_x_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xB8A07800%N then
    Some (a64_ldrsw_x_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xB8607800%N then
    Some (a64_ldr_w_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xB8207800%N then
    Some (a64_str_w_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xF8607800%N then
    Some (a64_ldr_x_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xF8207800%N then
    Some (a64_str_x_idx (a64_dec_rd w) (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x2B000000%N then
    Some (a64_adds_reg false false (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x6B000000%N then
    Some (a64_adds_reg false true (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xAB000000%N then
    Some (a64_adds_reg true false (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xEB000000%N then
    Some (a64_adds_reg true true (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x1A000000%N then
    Some (a64_adc false false false (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x3A000000%N then
    Some (a64_adc false false true (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x5A000000%N then
    Some (a64_adc false true false (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x7A000000%N then
    Some (a64_adc false true true (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x9A000000%N then
    Some (a64_adc true false false (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xBA000000%N then
    Some (a64_adc true false true (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xDA000000%N then
    Some (a64_adc true true false (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xFA000000%N then
    Some (a64_adc true true true (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFF000000%N) 0x2B000000%N then
    match a64_dec_shift_op w with
    | Some sop => Some (a64_adds_shift false false (a64_dec_rd w)
        (a64_dec_rn w) (a64_dec_rm w) sop (a64_dec_shift_amount w))
    | None => None
    end
  else if N.eqb (N.land w 0xFF000000%N) 0x6B000000%N then
    match a64_dec_shift_op w with
    | Some sop => Some (a64_adds_shift false true (a64_dec_rd w)
        (a64_dec_rn w) (a64_dec_rm w) sop (a64_dec_shift_amount w))
    | None => None
    end
  else if N.eqb (N.land w 0xFF000000%N) 0xAB000000%N then
    match a64_dec_shift_op w with
    | Some sop => Some (a64_adds_shift true false (a64_dec_rd w)
        (a64_dec_rn w) (a64_dec_rm w) sop (a64_dec_shift_amount w))
    | None => None
    end
  else if N.eqb (N.land w 0xFF000000%N) 0xEB000000%N then
    match a64_dec_shift_op w with
    | Some sop => Some (a64_adds_shift true true (a64_dec_rd w)
        (a64_dec_rn w) (a64_dec_rm w) sop (a64_dec_shift_amount w))
    | None => None
    end
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x0A000000%N then
    Some (a64_logic_reg false a64_op_and (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x2A000000%N then
    Some (a64_logic_reg false a64_op_orr (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x4A000000%N then
    Some (a64_logic_reg false a64_op_eor (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x6A000000%N then
    Some (a64_logic_reg false a64_op_ands (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x8A000000%N then
    Some (a64_logic_reg true a64_op_and (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xAA000000%N then
    Some (a64_logic_reg true a64_op_orr (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xCA000000%N then
    Some (a64_logic_reg true a64_op_eor (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xEA000000%N then
    Some (a64_logic_reg true a64_op_ands (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE00C00%N) 0x1A800000%N then
    Some (a64_csel false false (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (a64_dec_csel_cond w))
  else if N.eqb (N.land w 0xFFE00C00%N) 0x1A800400%N then
    Some (a64_csel false true (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (a64_dec_csel_cond w))
  else if N.eqb (N.land w 0xFFE00C00%N) 0x9A800000%N then
    Some (a64_csel true false (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (a64_dec_csel_cond w))
  else if N.eqb (N.land w 0xFFE00C00%N) 0x9A800400%N then
    Some (a64_csel true true (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (a64_dec_csel_cond w))
  else if N.eqb (N.land w 0xFFE00C00%N) 0x5A800000%N then
    Some (a64_csinv false (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (a64_dec_csel_cond w))
  else if N.eqb (N.land w 0xFFE00C00%N) 0x5A800400%N then
    Some (a64_csneg false (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (a64_dec_csel_cond w))
  else if N.eqb (N.land w 0xFFE00C00%N) 0xDA800000%N then
    Some (a64_csinv true (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (a64_dec_csel_cond w))
  else if N.eqb (N.land w 0xFFE00C00%N) 0xDA800400%N then
    Some (a64_csneg true (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (a64_dec_csel_cond w))
  else if N.eqb (N.land w 0xFF000000%N) 0x0A000000%N then
    a64_decode_logic_shift false a64_op_and w
  else if N.eqb (N.land w 0xFF000000%N) 0x2A000000%N then
    a64_decode_logic_shift false a64_op_orr w
  else if N.eqb (N.land w 0xFF000000%N) 0x4A000000%N then
    a64_decode_logic_shift false a64_op_eor w
  else if N.eqb (N.land w 0xFF000000%N) 0x6A000000%N then
    a64_decode_logic_shift false a64_op_ands w
  else if N.eqb (N.land w 0xFF000000%N) 0x8A000000%N then
    a64_decode_logic_shift true a64_op_and w
  else if N.eqb (N.land w 0xFF000000%N) 0xAA000000%N then
    a64_decode_logic_shift true a64_op_orr w
  else if N.eqb (N.land w 0xFF000000%N) 0xCA000000%N then
    a64_decode_logic_shift true a64_op_eor w
  else if N.eqb (N.land w 0xFF000000%N) 0xEA000000%N then
    a64_decode_logic_shift true a64_op_ands w
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x0B000000%N then
    Some (a64_add_reg false false (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x4B000000%N then
    if N.eqb (N.land (N.shiftr w 5) 0x1F%N) 31%N
    then Some (a64_neg_reg false (a64_dec_rd w) (a64_dec_rm w))
    else Some (a64_add_reg false true (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0x8B000000%N then
    Some (a64_add_reg true false (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE0FC00%N) 0xCB000000%N then
    if N.eqb (N.land (N.shiftr w 5) 0x1F%N) 31%N
    then Some (a64_neg_reg true (a64_dec_rd w) (a64_dec_rm w))
    else Some (a64_add_reg true true (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
  else if N.eqb (N.land w 0xFFE08000%N) 0x1B000000%N then
    if N.eqb (N.land (N.shiftr w 10) 0x1F%N) 31%N
    then Some (a64_mul_reg false (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
    else Some (a64_madd false (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (N.to_nat (N.land (N.shiftr w 10) 0x1F%N)))
  else if N.eqb (N.land w 0xFFE08000%N) 0x9B000000%N then
    if N.eqb (N.land (N.shiftr w 10) 0x1F%N) 31%N
    then Some (a64_mul_reg true (a64_dec_rd w)
      (a64_dec_rn w) (a64_dec_rm w))
    else Some (a64_madd true (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (N.to_nat (N.land (N.shiftr w 10) 0x1F%N)))
  else if N.eqb (N.land w 0xFF000000%N) 0x0B000000%N then
    match a64_dec_shift_op w with
    | Some sop => Some (a64_add_shift false false (a64_dec_rd w)
        (a64_dec_rn w) (a64_dec_rm w) sop (a64_dec_shift_amount w))
    | None => None
    end
  else if N.eqb (N.land w 0xFF000000%N) 0x4B000000%N then
    match a64_dec_shift_op w with
    | Some sop => Some (a64_add_shift false true (a64_dec_rd w)
        (a64_dec_rn w) (a64_dec_rm w) sop (a64_dec_shift_amount w))
    | None => None
    end
  else if N.eqb (N.land w 0xFF000000%N) 0x8B000000%N then
    match a64_dec_shift_op w with
    | Some sop => Some (a64_add_shift true false (a64_dec_rd w)
        (a64_dec_rn w) (a64_dec_rm w) sop (a64_dec_shift_amount w))
    | None => None
    end
  else if N.eqb (N.land w 0xFF000000%N) 0xCB000000%N then
    match a64_dec_shift_op w with
    | Some sop => Some (a64_add_shift true true (a64_dec_rd w)
        (a64_dec_rn w) (a64_dec_rm w) sop (a64_dec_shift_amount w))
    | None => None
    end
  else if N.eqb (N.land w 0xFFE08000%N) 0x1B008000%N then
    Some (a64_msub false (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (N.to_nat (N.land (N.shiftr w 10) 0x1F%N)))
  else if N.eqb (N.land w 0xFFE08000%N) 0x9B008000%N then
    Some (a64_msub true (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_rm w) (N.to_nat (N.land (N.shiftr w 10) 0x1F%N)))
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
  else if N.eqb (N.land w 0xFFC00000%N) 0x39000000%N then
    Some (a64_strb_w (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x39400000%N then
    Some (a64_ldrb_w (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x79000000%N then
    Some (a64_strh_w (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x79400000%N then
    Some (a64_ldrh_w (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x39C00000%N then
    Some (a64_ldrsb_w (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x39800000%N then
    Some (a64_ldrsb_x (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x79C00000%N then
    Some (a64_ldrsh_w (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x79800000%N then
    Some (a64_ldrsh_x (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xB9800000%N then
    Some (a64_ldrsw_x (a64_dec_rd w) (a64_dec_rn w) (a64_dec_imm12 w))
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
  else if N.eqb (N.land w 0xFFC00C00%N) 0x38000400%N then
    Some (a64_strb_w_post (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x78400400%N then
    Some (a64_ldrh_w_post (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x78000400%N then
    Some (a64_strh_w_post (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x38400C00%N then
    Some (a64_ldrb_w_pre (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x38000C00%N then
    Some (a64_strb_w_pre (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x78400C00%N then
    Some (a64_ldrh_w_pre (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x78000C00%N then
    Some (a64_strh_w_pre (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xB8400C00%N then
    Some (a64_ldr_w_pre (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xB8000C00%N then
    Some (a64_str_w_pre (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xF8400C00%N then
    Some (a64_ldr_x_pre (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xF8000C00%N then
    Some (a64_str_x_pre (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x38400000%N then
    Some (a64_ldurb_w (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x38000000%N then
    Some (a64_sturb_w (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x78400000%N then
    Some (a64_ldurh_w (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0x78000000%N then
    Some (a64_sturh_w (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xB8400000%N then
    Some (a64_ldur_w (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xB8000000%N then
    Some (a64_stur_w (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xF8400000%N then
    Some (a64_ldur_x (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xF8000000%N then
    Some (a64_stur_x (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xB8400400%N then
    Some (a64_ldr_w_post (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xB8000400%N then
    Some (a64_str_w_post (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xF8400400%N then
    Some (a64_ldr_x_post (a64_dec_rd w) (a64_dec_rn w)
      (a64_dec_imm9 w))
  else if N.eqb (N.land w 0xFFC00C00%N) 0xF8000400%N then
    Some (a64_str_x_post (a64_dec_rd w) (a64_dec_rn w)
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
  else if N.eqb (N.land w 0xFFFFFFE0%N) 0xD53BE000%N then
    Some (a64_mrs_cntfrq (a64_dec_rd w))
  else if N.eqb (N.land w 0xFFFFFFE0%N) 0xD53BE040%N then
    Some (a64_mrs_cntvct (a64_dec_rd w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xA9000000%N then
    Some (a64_stp_x (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xA9400000%N then
    Some (a64_ldp_x (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x29000000%N then
    Some (a64_stp_w (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x29400000%N then
    Some (a64_ldp_w (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xA9800000%N then
    Some (a64_stp_x_pre (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xA9C00000%N then
    Some (a64_ldp_x_pre (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x29800000%N then
    Some (a64_stp_w_pre (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x29C00000%N then
    Some (a64_ldp_w_pre (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xA8800000%N then
    Some (a64_stp_x_post (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xA8C00000%N then
    Some (a64_ldp_x_post (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x28800000%N then
    Some (a64_stp_w_post (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x28C00000%N then
    Some (a64_ldp_w_post (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xA8000000%N then
    Some (a64_stnp_x (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0xA8400000%N then
    Some (a64_ldnp_x (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x28000000%N then
    Some (a64_stnp_w (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x28400000%N then
    Some (a64_ldnp_w (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb (N.land w 0xFFC00000%N) 0x69400000%N then
    Some (a64_ldpsw_x (a64_dec_rd w) (a64_dec_rt2 w) (a64_dec_rn w)
      (a64_dec_imm7 w))
  else if N.eqb w 0xD503201F%N then Some a64_nop
  else if N.eqb w 0xD503207F%N then Some a64_wfi
  else if N.eqb w 0xD65F03C0%N then Some a64_ret
  else None.

Lemma N_land_mask32_idem :
  forall w,
    N.land (N.land w 0xFFFFFFFF%N) 0xFFFFFFFF%N =
    N.land w 0xFFFFFFFF%N.
Proof.
  intro w.
  change (N.land (N.land w (N.ones 32)) (N.ones 32) =
          N.land w (N.ones 32)).
  rewrite !N.land_ones.
  rewrite N.mod_mod by (vm_compute; discriminate).
  reflexivity.
Qed.

Lemma a64_decode_word_mask32 :
  forall w,
    a64_decode_word (N.land w 0xFFFFFFFF%N) = a64_decode_word w.
Proof.
  intro w.
  unfold a64_decode_word.
  cbn zeta.
  rewrite N_land_mask32_idem.
  reflexivity.
Qed.

Example a64_decode_movz_smoke :
  a64_decode_word 0x52A12001%N =
  Some (a64_movz_w 1 0x900%N 1).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_movn_w_zero_smoke :
  a64_decode_word 0x12800000%N = Some (a64_movn_w 0 0%N 0).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_movn_x_smoke :
  a64_decode_word 0x92824681%N = Some (a64_movn_x 1 0x1234%N 0).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_movn_w_hw1_smoke :
  a64_decode_word 0x12A00022%N = Some (a64_movn_w 2 1%N 1).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_movn_x_hw3_smoke :
  a64_decode_word 0x92FFFFE3%N = Some (a64_movn_x 3 0xFFFF%N 3).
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

Example a64_decode_bl_smoke :
  a64_decode_word 0x94000002%N = Some (a64_bl 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_blr_smoke :
  a64_decode_word 0xD63F00A0%N = Some (a64_blr 5).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_b_neg_smoke :
  a64_decode_word 0x17FFFFFE%N = Some (a64_b 0x3FFFFFE%N).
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

Example a64_decode_ldr_w_idx_smoke :
  a64_decode_word 0xB86A7AAD%N =
  Some (a64_ldr_w_idx 13 21 10).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_str_w_idx_smoke :
  a64_decode_word 0xB8297ABF%N =
  Some (a64_str_w_idx 31 21 9).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldr_x_idx_smoke :
  a64_decode_word 0xF8637A61%N =
  Some (a64_ldr_x_idx 1 19 3).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_str_x_idx_smoke :
  a64_decode_word 0xF8237A61%N =
  Some (a64_str_x_idx 1 19 3).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_and_reg_smoke :
  a64_decode_word 0x0A170063%N =
  Some (a64_logic_reg false a64_op_and 3 3 23).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_orr_reg_smoke :
  a64_decode_word 0x2A030042%N =
  Some (a64_logic_reg false a64_op_orr 2 2 3).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_add_reg_smoke :
  a64_decode_word 0x0B0B01AD%N =
  Some (a64_add_reg false false 13 13 11).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_mul_x_reg_smoke :
  a64_decode_word 0x9B0E7DA2%N =
  Some (a64_mul_reg true 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_neg_w_reg_smoke :
  a64_decode_word 0x4B0003E0%N =
  Some (a64_neg_reg false 0 0).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ubfx_w_smoke :
  a64_decode_word 0x5300116E%N =
  Some (a64_ubfx false 14 11 0%N 5%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ubfx_x_smoke :
  a64_decode_word 0xD350BC21%N =
  Some (a64_ubfx true 1 1 16%N 32%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ubfx_lsb_smoke :
  a64_decode_word 0x53030C44%N =
  Some (a64_ubfx false 4 2 3%N 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_lsl_imm_w_smoke :
  a64_decode_word 0x531D7084%N =
  Some (a64_shift_imm false a64_shift_lsl 4 4 3%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_lsr_imm_w_smoke :
  a64_decode_word 0x53017C63%N =
  Some (a64_shift_imm false a64_shift_lsr 3 3 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_lsr_imm_x_smoke :
  a64_decode_word 0xD360FC42%N =
  Some (a64_shift_imm true a64_shift_lsr 2 2 32%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_asr_imm_x_smoke :
  a64_decode_word 0x9360FC42%N =
  Some (a64_shift_imm true a64_shift_asr 2 2 32%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_lsl_imm_x_48_smoke :
  a64_decode_word 0xD3503C51%N =
  Some (a64_shift_imm true a64_shift_lsl 17 2 48%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_adds_w_reg_smoke :
  a64_decode_word 0x2B0E01A2%N =
  Some (a64_adds_reg false false 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_subs_w_reg_smoke :
  a64_decode_word 0x6B0E01A2%N =
  Some (a64_adds_reg false true 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_cmp_w_reg_smoke :
  a64_decode_word 0x6B0E005F%N =
  Some (a64_adds_reg false true 31 2 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_subs_x_smoke :
  a64_decode_word 0xEB0E01A2%N =
  Some (a64_adds_reg true true 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_add_shift_x_smoke :
  a64_decode_word 0x8B080B4D%N =
  Some (a64_add_shift true false 13 26 8 a64_shift_lsl 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_add_shift_w_smoke :
  a64_decode_word 0x0B053CC6%N =
  Some (a64_add_shift false false 6 6 5 a64_shift_lsl 15%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sub_shift_w_smoke :
  a64_decode_word 0x4B0404A2%N =
  Some (a64_add_shift false true 2 5 4 a64_shift_lsl 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sxtb_w_smoke :
  a64_decode_word 0x13001C62%N = Some (a64_sbfx false 2 3 0%N 8%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sxtb_x_smoke :
  a64_decode_word 0x93401C62%N = Some (a64_sbfx true 2 3 0%N 8%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sxth_w_smoke :
  a64_decode_word 0x13003CA4%N = Some (a64_sbfx false 4 5 0%N 16%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sxth_x_smoke :
  a64_decode_word 0x93403CA4%N = Some (a64_sbfx true 4 5 0%N 16%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sxtw_x_smoke :
  a64_decode_word 0x93407CE6%N = Some (a64_sbfx true 6 7 0%N 32%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_uxtb_w_smoke :
  a64_decode_word 0x53001C62%N = Some (a64_ubfx false 2 3 0%N 8%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_uxth_w_smoke :
  a64_decode_word 0x53003CA4%N = Some (a64_ubfx false 4 5 0%N 16%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_cinc_w_smoke :
  a64_decode_word 0x1A831462%N =
  Some (a64_csel false true 2 3 3 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_cinv_w_smoke :
  a64_decode_word 0x5A8510A4%N =
  Some (a64_csinv false 4 5 5 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_cneg_x_smoke :
  a64_decode_word 0xDA8714E6%N =
  Some (a64_csneg true 6 7 7 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_adc_w_smoke :
  a64_decode_word 0x1A0E01A2%N =
  Some (a64_adc false false false 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_adcs_x_smoke :
  a64_decode_word 0xBA050083%N =
  Some (a64_adc true false true 3 4 5).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sbc_w_smoke :
  a64_decode_word 0x5A0800E6%N =
  Some (a64_adc false true false 6 7 8).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sbcs_x_smoke :
  a64_decode_word 0xFA0B0149%N =
  Some (a64_adc true true true 9 10 11).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_cmn_reg_smoke :
  a64_decode_word 0x2B03005F%N =
  Some (a64_adds_reg false false 31 2 3).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_cmn_shift_smoke :
  a64_decode_word 0xAB03045F%N =
  Some (a64_adds_shift true false 31 2 3 a64_shift_lsl 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_negs_w_smoke :
  a64_decode_word 0x6B0303E2%N =
  Some (a64_adds_reg false true 2 31 3).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_csetm_eq_smoke :
  a64_decode_word 0x5A9F13E3%N =
  Some (a64_csinv false 3 31 31 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_tst_reg_smoke :
  a64_decode_word 0x6A03005F%N =
  Some (a64_logic_reg false a64_op_ands 31 2 3).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_tst_shift_smoke :
  a64_decode_word 0x6A03045F%N =
  Some (a64_logic_shift false a64_op_ands false 31 2 3
    a64_shift_lsl 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_csinv_w_smoke :
  a64_decode_word 0x5A8600A2%N =
  Some (a64_csinv false 2 5 6 0%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_csneg_x_smoke :
  a64_decode_word 0xDA8B1549%N =
  Some (a64_csneg true 9 10 11 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_cset_eq_smoke :
  a64_decode_word 0x1A9F17E3%N =
  Some (a64_csel false true 3 31 31 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_csel_w_smoke :
  a64_decode_word 0x1A8610A2%N =
  Some (a64_csel false false 2 5 6 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_orr_shift_x_smoke :
  a64_decode_word 0xAA0D40E7%N =
  Some (a64_logic_shift true a64_op_orr false 7 7 13
    a64_shift_lsl 16%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_bic_w_smoke :
  a64_decode_word 0x0A250021%N =
  Some (a64_logic_shift false a64_op_and true 1 1 5
    a64_shift_lsl 0%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_mvn_w_smoke :
  a64_decode_word 0x2A3F03E2%N =
  Some (a64_logic_shift false a64_op_orr true 2 31 31
    a64_shift_lsl 0%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_orr_shift_w_smoke :
  a64_decode_word 0x2A0B41AD%N =
  Some (a64_logic_shift false a64_op_orr false 13 13 11
    a64_shift_lsl 16%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldr_x_post_smoke :
  a64_decode_word 0xF8408424%N =
  Some (a64_ldr_x_post 4 1 8%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_str_x_post_smoke :
  a64_decode_word 0xF8008444%N =
  Some (a64_str_x_post 4 2 8%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldr_w_post_smoke :
  a64_decode_word 0xB8404483%N =
  Some (a64_ldr_w_post 3 4 4%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_str_w_post_neg_smoke :
  a64_decode_word 0xB81FC483%N =
  Some (a64_str_w_post 3 4 0x1FC%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrb_w_smoke :
  a64_decode_word 0x39401483%N =
  Some (a64_ldrb_w 3 4 5%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_strb_w_smoke :
  a64_decode_word 0x3900030D%N =
  Some (a64_strb_w 13 24 0%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_strh_w_smoke :
  a64_decode_word 0x79000F0E%N =
  Some (a64_strh_w 14 24 3%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrh_w_idx_smoke :
  a64_decode_word 0x786D7B62%N =
  Some (a64_ldrh_w_idx 2 27 13).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_strh_w_idx_smoke :
  a64_decode_word 0x782D7B6E%N =
  Some (a64_strh_w_idx 14 27 13).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sbfx_w_smoke :
  a64_decode_word 0x13003D6E%N =
  Some (a64_sbfx false 14 11 0%N 16%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sbfx_x_smoke :
  a64_decode_word 0x93407DAD%N =
  Some (a64_sbfx true 13 13 0%N 32%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sbfx_lsb_smoke :
  a64_decode_word 0x13042C62%N =
  Some (a64_sbfx false 2 3 4%N 8%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_lsr_reg_smoke :
  a64_decode_word 0x1AC52683%N =
  Some (a64_shift_reg false a64_shift_lsr 3 20 5).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_asr_reg_smoke :
  a64_decode_word 0x1ACE29A2%N =
  Some (a64_shift_reg false a64_shift_asr 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_lsl_x_reg_smoke :
  a64_decode_word 0x9ACE21A2%N =
  Some (a64_shift_reg true a64_shift_lsl 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_rev16_w_smoke :
  a64_decode_word 0x5AC00442%N =
  Some (a64_rev16 false 2 2).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_rev_x_smoke :
  a64_decode_word 0xDAC00821%N =
  Some (a64_rev true 1 1).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_madd_w_smoke :
  a64_decode_word 0x1B071886%N =
  Some (a64_madd false 6 4 7 6).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_msub_w_smoke :
  a64_decode_word 0x1B0798A5%N =
  Some (a64_msub false 5 5 7 6).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_udiv_x_smoke :
  a64_decode_word 0x9ACE09AD%N =
  Some (a64_udiv true 13 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_udiv_w_smoke :
  a64_decode_word 0x1ACE09A3%N =
  Some (a64_udiv false 3 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sdiv_w_smoke :
  a64_decode_word 0x1ACE0DA2%N =
  Some (a64_sdiv false 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sdiv_x_smoke :
  a64_decode_word 0x9ACE0DAD%N =
  Some (a64_sdiv true 13 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_stnp_x_smoke :
  a64_decode_word 0xA8017BFD%N =
  Some (a64_stnp_x 29 30 31 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldnp_x_smoke :
  a64_decode_word 0xA8417BFD%N =
  Some (a64_ldnp_x 29 30 31 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_stnp_w_neg_smoke :
  a64_decode_word 0x283F8861%N =
  Some (a64_stnp_w 1 2 3 0x7F%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldnp_w_neg_smoke :
  a64_decode_word 0x287F8861%N =
  Some (a64_ldnp_w 1 2 3 0x7F%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldpsw_x_smoke :
  a64_decode_word 0x694114C4%N =
  Some (a64_ldpsw_x 4 5 6 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_stp_x_pre_smoke :
  a64_decode_word 0xA9BF7BFD%N =
  Some (a64_stp_x_pre 29 30 31 0x7E%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldp_x_pre_smoke :
  a64_decode_word 0xA9FF7BFD%N =
  Some (a64_ldp_x_pre 29 30 31 0x7E%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_stp_w_pre_neg_smoke :
  a64_decode_word 0x29BF8861%N =
  Some (a64_stp_w_pre 1 2 3 0x7F%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldp_w_pre_smoke :
  a64_decode_word 0x29C114C4%N =
  Some (a64_ldp_w_pre 4 5 6 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_stp_x_post_smoke :
  a64_decode_word 0xA8817BFD%N =
  Some (a64_stp_x_post 29 30 31 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldp_x_post_smoke :
  a64_decode_word 0xA8C17BFD%N =
  Some (a64_ldp_x_post 29 30 31 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_stp_w_post_neg_smoke :
  a64_decode_word 0x28BF8861%N =
  Some (a64_stp_w_post 1 2 3 0x7F%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldp_w_post_smoke :
  a64_decode_word 0x28C114C4%N =
  Some (a64_ldp_w_post 4 5 6 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_stp_x_smoke :
  a64_decode_word 0xA9017BFD%N = Some (a64_stp_x 29 30 31 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldp_x_smoke :
  a64_decode_word 0xA9417BFD%N = Some (a64_ldp_x 29 30 31 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_stp_w_neg_smoke :
  a64_decode_word 0x293F8861%N = Some (a64_stp_w 1 2 3 0x7F%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldp_w_smoke :
  a64_decode_word 0x294114C4%N = Some (a64_ldp_w 4 5 6 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldurb_w_smoke :
  a64_decode_word 0x384030C5%N = Some (a64_ldurb_w 5 6 3%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sturb_w_smoke :
  a64_decode_word 0x3800130D%N = Some (a64_sturb_w 13 24 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldurh_w_smoke :
  a64_decode_word 0x78402062%N = Some (a64_ldurh_w 2 3 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_sturh_w_smoke :
  a64_decode_word 0x78004107%N = Some (a64_sturh_w 7 8 4%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldur_w_smoke :
  a64_decode_word 0xB8404083%N = Some (a64_ldur_w 3 4 4%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_stur_w_neg_smoke :
  a64_decode_word 0xB81FC083%N = Some (a64_stur_w 3 4 0x1FC%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldur_x_smoke :
  a64_decode_word 0xF8408024%N = Some (a64_ldur_x 4 1 8%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_stur_x_smoke :
  a64_decode_word 0xF8008044%N = Some (a64_stur_x 4 2 8%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrb_w_pre_smoke :
  a64_decode_word 0x38403CC5%N = Some (a64_ldrb_w_pre 5 6 3%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_strb_w_pre_smoke :
  a64_decode_word 0x38001F0D%N = Some (a64_strb_w_pre 13 24 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrh_w_pre_smoke :
  a64_decode_word 0x78404C62%N = Some (a64_ldrh_w_pre 2 3 4%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_strh_w_pre_smoke :
  a64_decode_word 0x78002D07%N = Some (a64_strh_w_pre 7 8 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldr_w_pre_smoke :
  a64_decode_word 0xB8404C83%N = Some (a64_ldr_w_pre 3 4 4%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_str_w_pre_neg_smoke :
  a64_decode_word 0xB81FCC83%N = Some (a64_str_w_pre 3 4 0x1FC%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldr_x_pre_smoke :
  a64_decode_word 0xF8408C24%N = Some (a64_ldr_x_pre 4 1 8%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_str_x_pre_smoke :
  a64_decode_word 0xF8008C44%N = Some (a64_str_x_pre 4 2 8%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrsb_w_idx_smoke :
  a64_decode_word 0x38E47862%N = Some (a64_ldrsb_w_idx 2 3 4).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrsb_x_idx_smoke :
  a64_decode_word 0x38A57881%N = Some (a64_ldrsb_x_idx 1 4 5).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrsh_w_idx_smoke :
  a64_decode_word 0x78E778C5%N = Some (a64_ldrsh_w_idx 5 6 7).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrsh_x_idx_smoke :
  a64_decode_word 0x78A678A4%N = Some (a64_ldrsh_x_idx 4 5 6).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrsw_x_idx_smoke :
  a64_decode_word 0xB8A878E6%N = Some (a64_ldrsw_x_idx 6 7 8).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_adrp_pos_smoke :
  a64_decode_word 0xB0000004%N = Some (a64_adrp 4 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_adrp_neg_smoke :
  a64_decode_word 0xF0FFFFE2%N = Some (a64_adrp 2 0x1FFFFF%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_strb_w_post_smoke :
  a64_decode_word 0x3800170D%N =
  Some (a64_strb_w_post 13 24 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrh_w_post_smoke :
  a64_decode_word 0x785FE462%N =
  Some (a64_ldrh_w_post 2 3 0x1FE%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_strh_w_post_smoke :
  a64_decode_word 0x780044C5%N =
  Some (a64_strh_w_post 5 6 4%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrsb_w_smoke :
  a64_decode_word 0x39C01462%N = Some (a64_ldrsb_w 2 3 5%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrsb_x_smoke :
  a64_decode_word 0x39800481%N = Some (a64_ldrsb_x 1 4 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrsh_w_smoke :
  a64_decode_word 0x79C010C5%N = Some (a64_ldrsh_w 5 6 4%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrsh_x_smoke :
  a64_decode_word 0x79800CA4%N = Some (a64_ldrsh_x 4 5 3%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrsw_x_smoke :
  a64_decode_word 0xB98008E6%N = Some (a64_ldrsw_x 6 7 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_adds_shift_x_smoke :
  a64_decode_word 0xAB0E11A2%N =
  Some (a64_adds_shift true false 2 13 14 a64_shift_lsl 4%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_subs_shift_w_smoke :
  a64_decode_word 0x6B050883%N =
  Some (a64_adds_shift false true 3 4 5 a64_shift_lsl 2%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_cmp_shift_w_smoke :
  a64_decode_word 0x6B03045F%N =
  Some (a64_adds_shift false true 31 2 3 a64_shift_lsl 1%N).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ldrb_w_idx_smoke :
  a64_decode_word 0x38657883%N =
  Some (a64_ldrb_w_idx 3 4 5).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_strb_w_idx_smoke :
  a64_decode_word 0x38267B0D%N =
  Some (a64_strb_w_idx 13 24 6).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ror_w_smoke :
  a64_decode_word 0x1ACE2DA2%N =
  Some (a64_ror_reg false 2 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ror_x_smoke :
  a64_decode_word 0x9ACE2DAD%N =
  Some (a64_ror_reg true 13 13 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_mrs_cntfrq_smoke :
  a64_decode_word 0xD53BE00E%N = Some (a64_mrs_cntfrq 14).
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_mrs_cntvct_smoke :
  a64_decode_word 0xD53BE04D%N = Some (a64_mrs_cntvct 13).
Proof. vm_compute. reflexivity. Qed.

Local Ltac a64_bounded_roundtrip :=
  first [ reflexivity
        | exfalso; lia
        | match goal with
          | b : bool |- _ =>
              destruct b;
              [ a64_bounded_roundtrip | a64_bounded_roundtrip ]
          | n : nat |- _ =>
              destruct n;
              [ a64_bounded_roundtrip | a64_bounded_roundtrip ]
          end ].

Lemma a64_decode_encode_mov_w_reg :
  forall rd rm,
    (rd < 32)%nat ->
    (rm < 32)%nat ->
    a64_decode_word (a64_word (a64_mov_w_reg rd rm)) =
    Some (a64_mov_w_reg rd rm).
Proof.
  intros rd rm Hrd Hrm.
  a64_bounded_roundtrip.
Qed.

Lemma a64_decode_encode_mov_x_reg :
  forall rd rm,
    (rd < 32)%nat ->
    (rm < 32)%nat ->
    a64_decode_word (a64_word (a64_mov_x_reg rd rm)) =
    Some (a64_mov_x_reg rd rm).
Proof.
  intros rd rm Hrd Hrm.
  a64_bounded_roundtrip.
Qed.

Lemma a64_decode_encode_cmn_reg :
  forall is64 rn rm,
    (rn < 32)%nat ->
    (rm < 32)%nat ->
    a64_decode_word (a64_word (a64_cmn_reg is64 rn rm)) =
    Some (a64_adds_reg is64 false 31 rn rm).
Proof.
  intros is64 rn rm Hrn Hrm.
  a64_bounded_roundtrip.
Qed.

Lemma a64_decode_encode_negs :
  forall is64 rd rm,
    (rd < 32)%nat ->
    (rm < 32)%nat ->
    a64_decode_word (a64_word (a64_negs is64 rd rm)) =
    Some (a64_adds_reg is64 true rd 31 rm).
Proof.
  intros is64 rd rm Hrd Hrm.
  a64_bounded_roundtrip.
Qed.

Lemma a64_decode_encode_tst_reg :
  forall is64 rn rm,
    (rn < 32)%nat ->
    (rm < 32)%nat ->
    a64_decode_word (a64_word (a64_tst_reg is64 rn rm)) =
    Some (a64_logic_reg is64 a64_op_ands 31 rn rm).
Proof.
  intros is64 rn rm Hrn Hrm.
  a64_bounded_roundtrip.
Qed.

Lemma a64_decode_encode_rev16 :
  forall is64 rd rn,
    (rd < 32)%nat ->
    (rn < 32)%nat ->
    a64_decode_word (a64_word (a64_rev16 is64 rd rn)) =
    Some (a64_rev16 is64 rd rn).
Proof.
  intros is64 rd rn Hrd Hrn.
  a64_bounded_roundtrip.
Qed.

Lemma a64_decode_encode_rev :
  forall is64 rd rn,
    (rd < 32)%nat ->
    (rn < 32)%nat ->
    a64_decode_word (a64_word (a64_rev is64 rd rn)) =
    Some (a64_rev is64 rd rn).
Proof.
  intros is64 rd rn Hrd Hrn.
  a64_bounded_roundtrip.
Qed.

Lemma a64_decode_encode_neg_reg :
  forall is64 rd rm,
    (rd < 32)%nat ->
    (rm < 32)%nat ->
    a64_decode_word (a64_word (a64_neg_reg is64 rd rm)) =
    Some (a64_neg_reg is64 rd rm).
Proof.
  intros is64 rd rm Hrd Hrm.
  a64_bounded_roundtrip.
Qed.

Lemma a64_decode_encode_br :
  forall rn, (rn < 32)%nat ->
  a64_decode_word (a64_word (a64_br rn)) = Some (a64_br rn).
Proof.
  intros rn Hrn.
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  exfalso. lia.
Qed.
Lemma a64_decode_encode_mrs_cntfrq :
  forall rn, (rn < 32)%nat ->
  a64_decode_word (a64_word (a64_mrs_cntfrq rn)) =
  Some (a64_mrs_cntfrq rn).
Proof.
  intros rn Hrn.
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  exfalso. lia.
Qed.
Lemma a64_decode_encode_mrs_cntvct :
  forall rn, (rn < 32)%nat ->
  a64_decode_word (a64_word (a64_mrs_cntvct rn)) =
  Some (a64_mrs_cntvct rn).
Proof.
  intros rn Hrn.
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  destruct rn as [|rn]; [reflexivity|].
  exfalso. lia.
Qed.
Lemma a64_decode_encode_nop :
  a64_decode_word (a64_word a64_nop) = Some a64_nop.
Proof. reflexivity. Qed.

Lemma a64_decode_encode_wfi :
  a64_decode_word (a64_word a64_wfi) = Some a64_wfi.
Proof. reflexivity. Qed.

Lemma a64_decode_encode_ret :
  a64_decode_word (a64_word a64_ret) = Some a64_ret.
Proof. reflexivity. Qed.

Example a64_decode_wfi_smoke :
  a64_decode_word 0xD503207F%N = Some a64_wfi.
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_nop_smoke :
  a64_decode_word 0xD503201F%N = Some a64_nop.
Proof. vm_compute. reflexivity. Qed.

Example a64_decode_ret_smoke :
  a64_decode_word 0xD65F03C0%N = Some a64_ret.
Proof. vm_compute. reflexivity. Qed.

Print Assumptions a64_decode_stnp_x_smoke.
Print Assumptions a64_decode_ldnp_x_smoke.
Print Assumptions a64_decode_stnp_w_neg_smoke.
Print Assumptions a64_decode_ldnp_w_neg_smoke.
Print Assumptions a64_decode_ldpsw_x_smoke.
Print Assumptions a64_decode_stp_x_pre_smoke.
Print Assumptions a64_decode_ldp_x_pre_smoke.
Print Assumptions a64_decode_stp_w_pre_neg_smoke.
Print Assumptions a64_decode_ldp_w_pre_smoke.
Print Assumptions a64_decode_stp_x_post_smoke.
Print Assumptions a64_decode_ldp_x_post_smoke.
Print Assumptions a64_decode_stp_w_post_neg_smoke.
Print Assumptions a64_decode_ldp_w_post_smoke.
Print Assumptions a64_decode_stp_x_smoke.
Print Assumptions a64_decode_ldp_x_smoke.
Print Assumptions a64_decode_stp_w_neg_smoke.
Print Assumptions a64_decode_ldp_w_smoke.
Print Assumptions a64_decode_ldurb_w_smoke.
Print Assumptions a64_decode_sturb_w_smoke.
Print Assumptions a64_decode_ldurh_w_smoke.
Print Assumptions a64_decode_sturh_w_smoke.
Print Assumptions a64_decode_ldur_w_smoke.
Print Assumptions a64_decode_stur_w_neg_smoke.
Print Assumptions a64_decode_ldur_x_smoke.
Print Assumptions a64_decode_stur_x_smoke.
Print Assumptions a64_decode_ldrb_w_pre_smoke.
Print Assumptions a64_decode_strb_w_pre_smoke.
Print Assumptions a64_decode_ldrh_w_pre_smoke.
Print Assumptions a64_decode_strh_w_pre_smoke.
Print Assumptions a64_decode_ldr_w_pre_smoke.
Print Assumptions a64_decode_str_w_pre_neg_smoke.
Print Assumptions a64_decode_ldr_x_pre_smoke.
Print Assumptions a64_decode_str_x_pre_smoke.
Print Assumptions a64_decode_ldrsb_w_idx_smoke.
Print Assumptions a64_decode_ldrsb_x_idx_smoke.
Print Assumptions a64_decode_ldrsh_w_idx_smoke.
Print Assumptions a64_decode_ldrsh_x_idx_smoke.
Print Assumptions a64_decode_ldrsw_x_idx_smoke.
Print Assumptions a64_decode_adrp_pos_smoke.
Print Assumptions a64_decode_adrp_neg_smoke.
Print Assumptions a64_decode_strb_w_post_smoke.
Print Assumptions a64_decode_ldrh_w_post_smoke.
Print Assumptions a64_decode_strh_w_post_smoke.
Print Assumptions a64_decode_ldrsb_w_smoke.
Print Assumptions a64_decode_ldrsb_x_smoke.
Print Assumptions a64_decode_ldrsh_w_smoke.
Print Assumptions a64_decode_ldrsh_x_smoke.
Print Assumptions a64_decode_ldrsw_x_smoke.
Print Assumptions a64_decode_adds_shift_x_smoke.
Print Assumptions a64_decode_subs_shift_w_smoke.
Print Assumptions a64_decode_cmp_shift_w_smoke.
Print Assumptions a64_decode_ldrb_w_idx_smoke.
Print Assumptions a64_decode_strb_w_idx_smoke.
Print Assumptions a64_decode_ror_w_smoke.
Print Assumptions a64_decode_ror_x_smoke.
Print Assumptions a64_decode_mrs_cntfrq_smoke.
Print Assumptions a64_decode_mrs_cntvct_smoke.
Print Assumptions a64_decode_sdiv_w_smoke.
Print Assumptions a64_decode_sdiv_x_smoke.
Print Assumptions a64_decode_encode_cmn_reg.
Print Assumptions a64_decode_encode_negs.
Print Assumptions a64_decode_encode_tst_reg.
Print Assumptions a64_decode_encode_rev16.
Print Assumptions a64_decode_encode_rev.
Print Assumptions a64_decode_encode_neg_reg.
Print Assumptions a64_decode_encode_mov_w_reg.
Print Assumptions a64_decode_encode_mov_x_reg.
Print Assumptions a64_decode_encode_br.
Print Assumptions a64_decode_encode_mrs_cntfrq.
Print Assumptions a64_decode_encode_mrs_cntvct.
Print Assumptions a64_decode_encode_nop.
Print Assumptions a64_decode_encode_wfi.
Print Assumptions a64_decode_encode_ret.
Print Assumptions N_land_mask32_idem.
Print Assumptions a64_decode_word_mask32.
Print Assumptions a64_decode_wfi_smoke.
Print Assumptions a64_decode_movn_w_zero_smoke.
Print Assumptions a64_decode_movn_x_smoke.
Print Assumptions a64_decode_movn_w_hw1_smoke.
Print Assumptions a64_decode_movn_x_hw3_smoke.
Print Assumptions a64_decode_bl_smoke.
Print Assumptions a64_decode_blr_smoke.
Print Assumptions a64_decode_b_neg_smoke.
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
Print Assumptions a64_decode_and_reg_smoke.
Print Assumptions a64_decode_orr_reg_smoke.
Print Assumptions a64_decode_add_reg_smoke.
Print Assumptions a64_decode_mul_x_reg_smoke.
Print Assumptions a64_decode_neg_w_reg_smoke.
Print Assumptions a64_decode_ldr_w_idx_smoke.
Print Assumptions a64_decode_str_w_idx_smoke.
Print Assumptions a64_decode_ldr_x_idx_smoke.
Print Assumptions a64_decode_str_x_idx_smoke.
Print Assumptions a64_decode_ubfx_w_smoke.
Print Assumptions a64_decode_ubfx_x_smoke.
Print Assumptions a64_decode_ubfx_lsb_smoke.
Print Assumptions a64_decode_lsr_reg_smoke.
Print Assumptions a64_decode_asr_reg_smoke.
Print Assumptions a64_decode_lsl_x_reg_smoke.
Print Assumptions a64_decode_rev16_w_smoke.
Print Assumptions a64_decode_rev_x_smoke.
Print Assumptions a64_decode_madd_w_smoke.
Print Assumptions a64_decode_msub_w_smoke.
Print Assumptions a64_decode_udiv_x_smoke.
Print Assumptions a64_decode_udiv_w_smoke.
Print Assumptions a64_decode_sbfx_w_smoke.
Print Assumptions a64_decode_sbfx_x_smoke.
Print Assumptions a64_decode_sbfx_lsb_smoke.
Print Assumptions a64_decode_lsl_imm_w_smoke.
Print Assumptions a64_decode_lsr_imm_w_smoke.
Print Assumptions a64_decode_lsr_imm_x_smoke.
Print Assumptions a64_decode_asr_imm_x_smoke.
Print Assumptions a64_decode_lsl_imm_x_48_smoke.
Print Assumptions a64_decode_add_shift_x_smoke.
Print Assumptions a64_decode_add_shift_w_smoke.
Print Assumptions a64_decode_sub_shift_w_smoke.
Print Assumptions a64_decode_sxtb_w_smoke.
Print Assumptions a64_decode_sxtb_x_smoke.
Print Assumptions a64_decode_sxth_w_smoke.
Print Assumptions a64_decode_sxth_x_smoke.
Print Assumptions a64_decode_sxtw_x_smoke.
Print Assumptions a64_decode_uxtb_w_smoke.
Print Assumptions a64_decode_uxth_w_smoke.
Print Assumptions a64_decode_cinc_w_smoke.
Print Assumptions a64_decode_cinv_w_smoke.
Print Assumptions a64_decode_cneg_x_smoke.
Print Assumptions a64_decode_adc_w_smoke.
Print Assumptions a64_decode_adcs_x_smoke.
Print Assumptions a64_decode_sbc_w_smoke.
Print Assumptions a64_decode_sbcs_x_smoke.
Print Assumptions a64_decode_cmn_reg_smoke.
Print Assumptions a64_decode_cmn_shift_smoke.
Print Assumptions a64_decode_negs_w_smoke.
Print Assumptions a64_decode_csetm_eq_smoke.
Print Assumptions a64_decode_tst_reg_smoke.
Print Assumptions a64_decode_tst_shift_smoke.
Print Assumptions a64_decode_csinv_w_smoke.
Print Assumptions a64_decode_csneg_x_smoke.
Print Assumptions a64_decode_cset_eq_smoke.
Print Assumptions a64_decode_csel_w_smoke.
Print Assumptions a64_decode_orr_shift_x_smoke.
Print Assumptions a64_decode_bic_w_smoke.
Print Assumptions a64_decode_mvn_w_smoke.
Print Assumptions a64_decode_orr_shift_w_smoke.
Print Assumptions a64_decode_ldr_x_post_smoke.
Print Assumptions a64_decode_str_x_post_smoke.
Print Assumptions a64_decode_ldr_w_post_smoke.
Print Assumptions a64_decode_str_w_post_neg_smoke.
Print Assumptions a64_decode_ldrb_w_smoke.
Print Assumptions a64_decode_strb_w_smoke.
Print Assumptions a64_decode_strh_w_smoke.
Print Assumptions a64_decode_ldrh_w_idx_smoke.
Print Assumptions a64_decode_strh_w_idx_smoke.
Print Assumptions a64_decode_adds_w_reg_smoke.
Print Assumptions a64_decode_subs_w_reg_smoke.
Print Assumptions a64_decode_cmp_w_reg_smoke.
Print Assumptions a64_decode_subs_x_smoke.
