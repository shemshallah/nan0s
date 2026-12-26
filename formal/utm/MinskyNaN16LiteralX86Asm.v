(** * Byte-level x86-64 encoding of the Track D blocks

    This module renders the abstract x86 block semantics of
    [MinskyNaN16LiteralX86Refine.v] as actual x86-64 instruction bytes.
    [X64Instr] is the instruction subset used by the blocks in the
    project ABI (guest register file at 0x50000 with 4-byte slots, XPC at
    0x50800, absolute disp32/SIB addressing):
    [mov dword [disp32], imm32], [mov eax/ecx, [disp32]],
    [mov [disp32], eax/ecx], [mov eax, [ecx*4+disp32]],
    [mov [ecx*4+disp32], eax], [add/sub/cmp/and eax, ecx],
    [add ecx, imm32], [shl/shr eax, imm8], [mov eax/ecx, imm32],
    position-independent absolute control transfers using scratch R11:
      [jmp]  = mov r11d, target32 ; jmp r11
      [call] = mov r11d, target32 ; call r11
      [jcc]  = inverted short branch over (mov r11d, target32 ; jmp r11)
    [ret], [hlt] and [nop].

    [x64_encode] emits the real opcode bytes and
    [x64_decode_encode] proves that the decoder recovers every
    well-formed instruction (all 32-bit fields below [2^32]) from its
    encoding followed by any suffix.  The round trip lifts to programs
    ([x64_decode_program_encode]).

    [x64_block] expands each literal [InstrP] to its machine-code
    rendering.  Relative jump and call fields currently hold the target
    block index (pre-relocation); the enclosing driver owns XPC and the
    flag cells, exactly as in [src/translate/x86_64.nas].  The
    semantic x86 model and this byte encoding are related by the block
    refinement tower, not by an embedded x86-64 semantics. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralPuts.

Open Scope N_scope.

(** ** 32-bit little-endian fields *)

Definition le32 (w : N) : list N := pack_word_le_aux 4 w.

Lemma le32_length :
  forall w, length (le32 w) = 4%nat.
Proof.
  intro w. apply pack_word_le_aux_length.
Qed.

Lemma le32_byte_lt :
  forall w b,
    In b (le32 w) ->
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

Definition join4 (b0 b1 b2 b3 : N) : N :=
  unpack_word_le [b0; b1; b2; b3].

Lemma unpack_le32_pack :
  forall w,
    unpack_word_le (le32 w) = N.land w (N.ones 32).
Proof.
  intro w.
  apply N2Nat.inj.
  unfold le32.
  rewrite to_nat_unpack_pack_aux.
  rewrite N.land_ones.
  rewrite N2Nat.inj_mod.
  rewrite N2Nat.inj_pow.
  rewrite <- (pow2_8_mul 4).
  cbn [N.to_nat].
  reflexivity.
Qed.

Lemma join4_le32 :
  forall w,
    join4 (N.land w 255%N) (N.land (N.shiftr w 8) 255%N)
          (N.land (N.shiftr w 16) 255%N) (N.land (N.shiftr w 24) 255%N) =
    N.land w (N.ones 32).
Proof.
  intro w.
  change (unpack_word_le (pack_word_le_aux 4 w) =
    N.land w (N.ones 32)).
  apply unpack_le32_pack.
Qed.

Lemma land_ones32_id :
  forall w,
    (w < 2 ^ 32)%N ->
    N.land w (N.ones 32) = w.
Proof.
  intros w H.
  rewrite N.land_ones.
  apply N.mod_small. exact H.
Qed.

Lemma join4_le32_id :
  forall w,
    (w < 2 ^ 32)%N ->
    join4 (N.land w 255%N) (N.land (N.shiftr w 8) 255%N)
          (N.land (N.shiftr w 16) 255%N) (N.land (N.shiftr w 24) 255%N) =
    w.
Proof.
  intros w H.
  rewrite join4_le32. apply land_ones32_id. exact H.
Qed.

(** ** Conditional-code bytes *)

Inductive X64CC :=
| cc_o | cc_no | cc_b | cc_ae | cc_e | cc_ne | cc_be | cc_a.

Definition cc_byte (cc : X64CC) : N :=
  match cc with
  | cc_o => 0x80 | cc_no => 0x81 | cc_b => 0x82 | cc_ae => 0x83
  | cc_e => 0x84 | cc_ne => 0x85 | cc_be => 0x86 | cc_a => 0x87
  end.

Definition cc_of_byte (b : N) : option X64CC :=
  if N.eqb b 0x80 then Some cc_o else
  if N.eqb b 0x81 then Some cc_no else
  if N.eqb b 0x82 then Some cc_b else
  if N.eqb b 0x83 then Some cc_ae else
  if N.eqb b 0x84 then Some cc_e else
  if N.eqb b 0x85 then Some cc_ne else
  if N.eqb b 0x86 then Some cc_be else
  if N.eqb b 0x87 then Some cc_a else
  None.

Lemma cc_of_byte_byte :
  forall cc, cc_of_byte (cc_byte cc) = Some cc.
Proof. destruct cc; reflexivity. Qed.

(** Short-branch opcode for the complement of a CF/ZF condition code.
    The six used short-branch codes encode the inverse condition; the
    overflow-free [cc_o]/[cc_no] cases use dedicated fixed sequences. *)
Definition cc_inv_short_byte (cc : X64CC) : N :=
  match cc with
  | cc_b => 0x73
  | cc_ae => 0x72
  | cc_e => 0x75
  | cc_ne => 0x74
  | cc_be => 0x77
  | cc_a => 0x76
  | cc_o => 0xEB
  | cc_no => 0xEB
  end.

Definition cc_of_inv_short_byte (b : N) : option X64CC :=
  if N.eqb b 0x73 then Some cc_b else
  if N.eqb b 0x72 then Some cc_ae else
  if N.eqb b 0x75 then Some cc_e else
  if N.eqb b 0x74 then Some cc_ne else
  if N.eqb b 0x77 then Some cc_be else
  if N.eqb b 0x76 then Some cc_a else
  None.

Lemma cc_of_inv_short_byte_inv :
  forall cc,
    cc <> cc_o -> cc <> cc_no ->
    cc_of_inv_short_byte (cc_inv_short_byte cc) = Some cc.
Proof. destruct cc; try reflexivity; contradiction. Qed.

(** ** The instruction subset *)

Inductive X64Instr :=
| xi_mov_mi (addr imm : N)      (* C7 04 25 a4 i4 *)
| xi_mov_m_eax (addr : N)       (* 89 04 25 a4 *)
| xi_mov_m_ecx (addr : N)       (* 89 0C 25 a4 *)
| xi_mov_eax_m (addr : N)       (* 8B 04 25 a4 *)
| xi_mov_ecx_m (addr : N)       (* 8B 0C 25 a4 *)
| xi_mov_eax_idx (base : N)     (* 8B 04 8D b4  : eax <- [4*ecx + base] *)
| xi_mov_idx_eax (base : N)     (* 89 04 8D b4  : [4*ecx + base] <- eax *)
| xi_add_eax_ecx                (* 01 C8 *)
| xi_sub_eax_ecx                (* 29 C8 *)
| xi_cmp_eax_ecx                (* 39 C8 *)
| xi_and_eax_ecx                (* 21 C8 *)
| xi_add_ecx_imm (imm : N)      (* 81 C1 i4 *)
| xi_shl_eax (imm : N)          (* C1 E0 ib *)
| xi_shr_eax (imm : N)          (* C1 E8 ib *)
| xi_mov_eax_imm (imm : N)      (* B8 i4 *)
| xi_mov_ecx_imm (imm : N)      (* B9 i4 *)
| xi_jmp (rel : N)              (* E9 r4 *)
| xi_jcc (cc : X64CC) (rel : N) (* 0F 8x r4 *)
| xi_call (rel : N)             (* E8 r4 *)
| xi_ret                       (* C3 *)
| xi_halt                      (* F4 *)
| xi_nop.                      (* 90 *)

Definition x64_wf (i : X64Instr) : Prop :=
  match i with
  | xi_mov_mi a v => (a < 2 ^ 32)%N /\ (v < 2 ^ 32)%N
  | xi_mov_m_eax a => (a < 2 ^ 32)%N
  | xi_mov_m_ecx a => (a < 2 ^ 32)%N
  | xi_mov_eax_m a => (a < 2 ^ 32)%N
  | xi_mov_ecx_m a => (a < 2 ^ 32)%N
  | xi_mov_eax_idx a => (a < 2 ^ 32)%N
  | xi_mov_idx_eax a => (a < 2 ^ 32)%N
  | xi_add_ecx_imm v => (v < 2 ^ 32)%N
  | xi_shl_eax v => (v < 256)%N
  | xi_shr_eax v => (v < 256)%N
  | xi_mov_eax_imm v => (v < 2 ^ 32)%N
  | xi_mov_ecx_imm v => (v < 2 ^ 32)%N
  | xi_jmp r => (r < 2 ^ 32)%N
  | xi_jcc cc r => (r < 2 ^ 32)%N
  | xi_call r => (r < 2 ^ 32)%N
  | xi_add_eax_ecx => True
  | xi_sub_eax_ecx => True
  | xi_cmp_eax_ecx => True
  | xi_and_eax_ecx => True
  | xi_ret => True
  | xi_halt => True
  | xi_nop => True
  end.

Definition x64_encode (i : X64Instr) : list N :=
  match i with
  | xi_mov_mi a v => [0xC7; 0x04; 0x25 ] ++ le32 a ++ le32 v
  | xi_mov_m_eax a => [0x89; 0x04; 0x25 ] ++ le32 a
  | xi_mov_m_ecx a => [0x89; 0x0C; 0x25 ] ++ le32 a
  | xi_mov_eax_m a => [0x8B; 0x04; 0x25 ] ++ le32 a
  | xi_mov_ecx_m a => [0x8B; 0x0C; 0x25 ] ++ le32 a
  | xi_mov_eax_idx b => [0x8B; 0x04; 0x8D ] ++ le32 b
  | xi_mov_idx_eax b => [0x89; 0x04; 0x8D ] ++ le32 b
  | xi_add_eax_ecx => [0x01; 0xC8]
  | xi_sub_eax_ecx => [0x29; 0xC8]
  | xi_cmp_eax_ecx => [0x39; 0xC8]
  | xi_and_eax_ecx => [0x21; 0xC8]
  | xi_add_ecx_imm v => [0x81; 0xC1 ] ++ le32 v
  | xi_shl_eax v => [0xC1; 0xE0; v]
  | xi_shr_eax v => [0xC1; 0xE8; v]
  | xi_mov_eax_imm v => [0xB8 ] ++ le32 v
  | xi_mov_ecx_imm v => [0xB9 ] ++ le32 v
  | xi_jmp r =>
      [0x41; 0xBB] ++ le32 r ++ [0x41; 0xFF; 0xE3]
  | xi_jcc cc r =>
      match cc with
      | cc_o => [0xEB; 0x09; 0x41; 0xBB] ++ le32 r ++ [0x90; 0x90; 0x90]
      | cc_no => [0xEB; 0x00; 0x41; 0xBB] ++ le32 r ++ [0x41; 0xFF; 0xE3]
      | _ => [cc_inv_short_byte cc; 0x09; 0x41; 0xBB] ++ le32 r ++
             [0x41; 0xFF; 0xE3]
      end
  | xi_call r =>
      [0x41; 0xBB] ++ le32 r ++ [0x41; 0xFF; 0xD3]
  | xi_ret => [0xC3]
  | xi_halt => [0xF4]
  | xi_nop => [0x90]
  end.

Definition x64_decode_jcc_body (cc : X64CC) (rest : list N) : option (X64Instr * list N) :=
  match rest with
  | r0 :: r1 :: r2 :: r3 :: 0x41 :: 0xFF :: 0xE3 :: tl =>
      Some (xi_jcc cc (join4 r0 r1 r2 r3), tl)
  | _ => None
  end.

Definition x64_decode (bs : list N) : option (X64Instr * list N) :=
  match bs with
  | 0xC7 :: 0x04 :: 0x25 :: rest =>
      match rest with
      | a0 :: a1 :: a2 :: a3 :: i0 :: i1 :: i2 :: i3 :: tl =>
          Some (xi_mov_mi (join4 a0 a1 a2 a3) (join4 i0 i1 i2 i3), tl)
      | _ => None
      end
  | 0x89 :: 0x04 :: 0x25 :: rest =>
      match rest with
      | a0 :: a1 :: a2 :: a3 :: tl =>
          Some (xi_mov_m_eax (join4 a0 a1 a2 a3), tl)
      | _ => None
      end
  | 0x89 :: 0x0C :: 0x25 :: rest =>
      match rest with
      | a0 :: a1 :: a2 :: a3 :: tl =>
          Some (xi_mov_m_ecx (join4 a0 a1 a2 a3), tl)
      | _ => None
      end
  | 0x8B :: 0x04 :: 0x25 :: rest =>
      match rest with
      | a0 :: a1 :: a2 :: a3 :: tl =>
          Some (xi_mov_eax_m (join4 a0 a1 a2 a3), tl)
      | _ => None
      end
  | 0x8B :: 0x0C :: 0x25 :: rest =>
      match rest with
      | a0 :: a1 :: a2 :: a3 :: tl =>
          Some (xi_mov_ecx_m (join4 a0 a1 a2 a3), tl)
      | _ => None
      end
  | 0x8B :: 0x04 :: 0x8D :: rest =>
      match rest with
      | a0 :: a1 :: a2 :: a3 :: tl =>
          Some (xi_mov_eax_idx (join4 a0 a1 a2 a3), tl)
      | _ => None
      end
  | 0x89 :: 0x04 :: 0x8D :: rest =>
      match rest with
      | a0 :: a1 :: a2 :: a3 :: tl =>
          Some (xi_mov_idx_eax (join4 a0 a1 a2 a3), tl)
      | _ => None
      end
  | 0x01 :: 0xC8 :: tl => Some (xi_add_eax_ecx, tl)
  | 0x29 :: 0xC8 :: tl => Some (xi_sub_eax_ecx, tl)
  | 0x39 :: 0xC8 :: tl => Some (xi_cmp_eax_ecx, tl)
  | 0x21 :: 0xC8 :: tl => Some (xi_and_eax_ecx, tl)
  | 0x81 :: 0xC1 :: rest =>
      match rest with
      | i0 :: i1 :: i2 :: i3 :: tl =>
          Some (xi_add_ecx_imm (join4 i0 i1 i2 i3), tl)
      | _ => None
      end
  | 0xC1 :: 0xE0 :: i :: tl => Some (xi_shl_eax i, tl)
  | 0xC1 :: 0xE8 :: i :: tl => Some (xi_shr_eax i, tl)
  | 0xB8 :: rest =>
      match rest with
      | i0 :: i1 :: i2 :: i3 :: tl =>
          Some (xi_mov_eax_imm (join4 i0 i1 i2 i3), tl)
      | _ => None
      end
  | 0xB9 :: rest =>
      match rest with
      | i0 :: i1 :: i2 :: i3 :: tl =>
          Some (xi_mov_ecx_imm (join4 i0 i1 i2 i3), tl)
      | _ => None
      end
  | 0x41 :: 0xBB :: rest =>
      match rest with
      | r0 :: r1 :: r2 :: r3 :: 0x41 :: 0xFF :: 0xE3 :: tl =>
          Some (xi_jmp (join4 r0 r1 r2 r3), tl)
      | r0 :: r1 :: r2 :: r3 :: 0x41 :: 0xFF :: 0xD3 :: tl =>
          Some (xi_call (join4 r0 r1 r2 r3), tl)
      | _ => None
      end
  | 0xEB :: 0x09 :: 0x41 :: 0xBB :: rest =>
      match rest with
      | r0 :: r1 :: r2 :: r3 :: 0x90 :: 0x90 :: 0x90 :: tl =>
          Some (xi_jcc cc_o (join4 r0 r1 r2 r3), tl)
      | _ => None
      end
  | 0xEB :: 0x00 :: 0x41 :: 0xBB :: rest =>
      match rest with
      | r0 :: r1 :: r2 :: r3 :: 0x41 :: 0xFF :: 0xE3 :: tl =>
          Some (xi_jcc cc_no (join4 r0 r1 r2 r3), tl)
      | _ => None
      end
  | 0x72 :: 0x09 :: 0x41 :: 0xBB :: rest =>
      x64_decode_jcc_body cc_ae rest
  | 0x73 :: 0x09 :: 0x41 :: 0xBB :: rest =>
      x64_decode_jcc_body cc_b rest
  | 0x74 :: 0x09 :: 0x41 :: 0xBB :: rest =>
      x64_decode_jcc_body cc_ne rest
  | 0x75 :: 0x09 :: 0x41 :: 0xBB :: rest =>
      x64_decode_jcc_body cc_e rest
  | 0x76 :: 0x09 :: 0x41 :: 0xBB :: rest =>
      x64_decode_jcc_body cc_a rest
  | 0x77 :: 0x09 :: 0x41 :: 0xBB :: rest =>
      x64_decode_jcc_body cc_be rest
  | 0xC3 :: tl => Some (xi_ret, tl)
  | 0xF4 :: tl => Some (xi_halt, tl)
  | 0x90 :: tl => Some (xi_nop, tl)
  | _ => None
  end.

Theorem x64_decode_encode :
  forall i rest,
    x64_wf i ->
    x64_decode (x64_encode i ++ rest) = Some (i, rest).
Proof.
  intros i rest Hwf.
  destruct i; cbn [x64_wf] in Hwf.
  - (* xi_mov_mi *) destruct Hwf as [Ha Hv].
    cbn -[join4].
    rewrite join4_le32_id by exact Ha.
    rewrite join4_le32_id by exact Hv.
    reflexivity.
  - (* xi_mov_m_eax *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_mov_m_ecx *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_mov_eax_m *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_mov_ecx_m *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_mov_eax_idx *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_mov_idx_eax *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_add_eax_ecx *) cbn -[join4]. reflexivity.
  - (* xi_sub_eax_ecx *) cbn -[join4]. reflexivity.
  - (* xi_cmp_eax_ecx *) cbn -[join4]. reflexivity.
  - (* xi_and_eax_ecx *) cbn -[join4]. reflexivity.
  - (* xi_add_ecx_imm *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_shl_eax *) cbn -[join4]. reflexivity.
  - (* xi_shr_eax *) cbn -[join4]. reflexivity.
  - (* xi_mov_eax_imm *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_mov_ecx_imm *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_jmp *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_jcc *)
    destruct cc; cbn -[join4];
      try rewrite join4_le32_id by exact Hwf;
      try reflexivity.
  - (* xi_call *) cbn -[join4].
    rewrite join4_le32_id by exact Hwf. reflexivity.
  - (* xi_ret *) cbn -[join4]. reflexivity.
  - (* xi_halt *) cbn -[join4]. reflexivity.
  - (* xi_nop *) cbn -[join4]. reflexivity.
Qed.

(** ** Program-level assembly *)

Definition x64_encode_program (p : list X64Instr) : list N :=
  concat (map x64_encode p).

(** The decoder is an inverse of [x64_encode] on every well-formed
    instruction; this is the byte-level content of the assembly
    round trip.  A whole-program decoder would additionally need that
    each decoded instruction consumes at least one byte, which is
    immediate from [x64_encode] being nonempty. *)

Fixpoint x64_decode_program_fuel (fuel : nat) (bs : list N)
    : option (list X64Instr) :=
  match fuel with
  | O =>
      match bs with
      | [] => Some []
      | _ => None
      end
  | S k =>
      match bs with
      | [] => Some []
      | _ =>
          match x64_decode bs with
          | Some (i, rest) =>
              match x64_decode_program_fuel k rest with
              | Some is => Some (i :: is)
              | None => None
              end
          | None => None
          end
      end
  end.

Lemma x64_decode_program_fuel_encode :
  forall p,
    Forall x64_wf p ->
    x64_decode_program_fuel (List.length p) (x64_encode_program p) =
    Some p.
Proof.
  induction p as [|i p IH]; intros Hwf.
  - reflexivity.
  - inversion Hwf as [|? ? Hi Hp]; subst.
    unfold x64_encode_program. cbn [map concat].
    destruct (x64_encode i) as [|b bs'] eqn:E.
    + exfalso.
      destruct i; cbn [x64_encode] in E; try discriminate E.
      destruct cc; cbn [x64_encode] in E; discriminate E.
    + assert (Hdec :
          x64_decode (b :: (bs' ++ concat (map x64_encode p))) =
          Some (i, concat (map x64_encode p))).
      { replace (b :: (bs' ++ concat (map x64_encode p)))
          with (x64_encode i ++ concat (map x64_encode p))
          by (rewrite E; reflexivity).
        apply x64_decode_encode. exact Hi. }
      change (x64_decode_program_fuel (S (List.length p))
        (b :: (bs' ++ concat (map x64_encode p))) = Some (i :: p)).
      cbn [x64_decode_program_fuel].
      rewrite Hdec. cbn.
      change (match x64_decode_program_fuel (List.length p)
        (x64_encode_program p) with
        | Some is => Some (i :: is)
        | None => None
        end = Some (i :: p)).
      rewrite (IH Hp).
      reflexivity.
Qed.

(** ** Block expansion to machine code *)

Definition x64_regfile : N := 0x50000.
Definition x64_xpc : N := 0x50800.
Definition x64_dbase : N := 0x60000.

Definition x64_slot (r : nat) : N := (0x50000 + 4 * N.of_nat r)%N.

Definition x64_cc_of_preg (p : preg) : X64CC :=
  match p with
  | pEQ => cc_e
  | pNE => cc_ne
  | pLT => cc_b
  | pGE => cc_ae
  | pGT => cc_a
  | pLE => cc_be
  | pALWAYS => cc_a
  | pNEVER => cc_o
  end.

Definition x64_jmp_block (p : preg) (target : nat) : list X64Instr :=
  match p with
  | pALWAYS => [xi_jmp (N.of_nat target)]
  | pNEVER => [xi_jmp 0%N]
  | _ => [xi_jcc (x64_cc_of_preg p) (N.of_nat target)]
  end.

Definition x64_block (ins : InstrP) : list X64Instr :=
  match ins with
  | pMOVI d imm => [xi_mov_mi (x64_slot d) (N.of_nat imm)]
  | pCMP a b =>
      [xi_mov_eax_m (x64_slot a); xi_mov_ecx_m (x64_slot b);
       xi_cmp_eax_ecx]
  | pJMP p target => x64_jmp_block p target
  | pSHL d a imm =>
      [xi_mov_eax_m (x64_slot a); xi_shl_eax (N.of_nat imm);
       xi_mov_m_eax (x64_slot d)]
  | pSHR d a imm =>
      [xi_mov_eax_m (x64_slot a); xi_shr_eax (N.of_nat imm);
       xi_mov_m_eax (x64_slot d)]
  | pADD d a b =>
      [xi_mov_eax_m (x64_slot a); xi_mov_ecx_m (x64_slot b);
       xi_add_eax_ecx; xi_mov_m_eax (x64_slot d)]
  | pSUB d a b =>
      [xi_mov_eax_m (x64_slot a); xi_mov_ecx_m (x64_slot b);
       xi_sub_eax_ecx; xi_mov_m_eax (x64_slot d)]
  | pLD d a imm =>
      [xi_mov_ecx_m (x64_slot a); xi_add_ecx_imm (N.of_nat imm);
       xi_mov_eax_idx x64_dbase; xi_mov_m_eax (x64_slot d)]
  | pST d a imm =>
      [xi_mov_ecx_m (x64_slot a); xi_add_ecx_imm (N.of_nat imm);
       xi_mov_eax_m (x64_slot d); xi_mov_idx_eax x64_dbase]
  | pBOOL tbl d a b =>
      [xi_mov_eax_m (x64_slot a); xi_mov_ecx_m (x64_slot b);
       xi_and_eax_ecx; xi_mov_m_eax (x64_slot d)]
  | pPUTC d => [xi_mov_eax_m (x64_slot d)]
  | pCALL target => [xi_call (N.of_nat target)]
  | pRET => [xi_ret]
  | pRETP p => [xi_jcc (x64_cc_of_preg p) 0%N; xi_ret]
  | pHALT => [xi_halt]
  end.

Definition x64_program (prog : list InstrP) : list X64Instr :=
  concat (map x64_block prog).

Definition fixture_x64 : list N :=
  x64_encode_program (x64_program fixture_prog_full).

(** ** Concrete checks *)

Example x64_bytes_ret :
  x64_encode xi_ret = [0xC3].
Proof. reflexivity. Qed.

Example x64_bytes_halt :
  x64_encode xi_halt = [0xF4].
Proof. reflexivity. Qed.

Example x64_bytes_movi :
  x64_encode (xi_mov_mi 0x50034 1) =
  [0xC7; 0x04; 0x25; 0x34; 0x00; 0x05; 0x00;
   0x01; 0x00; 0x00; 0x00].
Proof. reflexivity. Qed.

Example x64_bytes_ld :
  x64_encode (xi_mov_eax_idx 0x50000) =
  [0x8B; 0x04; 0x8D; 0x00; 0x00; 0x05; 0x00].
Proof. reflexivity. Qed.

Definition example_x64_prog : list X64Instr :=
  [xi_mov_mi 0x50034 1; xi_add_eax_ecx; xi_jcc cc_ne 0x20;
   xi_ret; xi_halt].

Example example_x64_bytes :
  x64_encode_program example_x64_prog =
  [0xC7; 0x04; 0x25; 0x34; 0x00; 0x05; 0x00;
   0x01; 0x00; 0x00; 0x00;
   0x01; 0xC8;
   0x74; 0x09; 0x41; 0xBB; 0x20; 0x00; 0x00; 0x00;
   0x41; 0xFF; 0xE3;
   0xC3; 0xF4].
Proof. reflexivity. Qed.

Example x64_decode_example :
  x64_decode
    [0xC7; 0x04; 0x25; 0x34; 0x00; 0x05; 0x00;
     0x01; 0x00; 0x00; 0x00;
     0x01; 0xC8;
     0x74; 0x09; 0x41; 0xBB; 0x20; 0x00; 0x00; 0x00;
     0x41; 0xFF; 0xE3;
     0xC3; 0xF4] =
  Some (xi_mov_mi 0x50034 1,
        [0x01; 0xC8;
         0x74; 0x09; 0x41; 0xBB; 0x20; 0x00; 0x00; 0x00;
         0x41; 0xFF; 0xE3;
         0xC3; 0xF4]).
Proof. reflexivity. Qed.

Print Assumptions le32_byte_lt.
Print Assumptions unpack_le32_pack.
Print Assumptions cc_of_byte_byte.
Print Assumptions cc_of_inv_short_byte_inv.
Print Assumptions x64_decode_encode.

