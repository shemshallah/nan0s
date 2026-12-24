(** * Relocated byte programs with byte-offset control targets

    [x64_reloc_block] re-encodes control-flow literal instructions with
    byte-offset targets (using [x64_block_offset]) while keeping all
    other blocks unchanged.  Conditional returns use the complemented
    predicate [x64_cc_not_of_preg], valid under the comparison flag
    invariant that zero and carry are not simultaneously set.  Every
    relocated block has the same encoded byte length as the original
    block, so flattening the relocated program preserves all block byte
    offsets and the total encoded program size. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocLayout
  MinskyNaN16LiteralX86ByteControl.

Open Scope nat_scope.

Definition x64_cc_not_of_preg (p : preg) : X64CC :=
  match p with
  | pEQ => cc_ne
  | pNE => cc_e
  | pLT => cc_ae
  | pGE => cc_b
  | pGT => cc_be
  | pLE => cc_a
  | pALWAYS => cc_o
  | pNEVER => cc_no
  end.

Lemma x64_cc_not_holds_of_preg :
  forall p zf cf,
    negb (andb zf cf) = true ->
    x64_cc_holds (x64_cc_not_of_preg p) zf cf =
    negb (MinskyNaN16LiteralX86.x86_pred_holds p zf cf).
Proof.
  intros p zf cf H.
  destruct p;
    cbn [x64_cc_not_of_preg x64_cc_holds
         MinskyNaN16LiteralX86.x86_pred_holds];
    destruct zf, cf; cbn in *; try discriminate; reflexivity.
Qed.

Definition x64_reloc_block
    (prog : list InstrP) (pc : nat) (ins : InstrP) : list X64Instr :=
  match ins with
  | pJMP p target =>
      match p with
      | pALWAYS =>
          [xi_jmp (N.of_nat (x64_block_offset prog target))]
      | pNEVER =>
          [xi_jmp (N.of_nat (x64_block_offset prog (S pc)))]
      | _ =>
          [xi_jcc (x64_cc_of_preg p)
             (N.of_nat (x64_block_offset prog target))]
      end
  | pCALL target =>
      [xi_call (N.of_nat (x64_block_offset prog target))]
  | pRETP p =>
      [xi_jcc (x64_cc_not_of_preg p)
         (N.of_nat (x64_block_offset prog (S pc)));
       xi_ret]
  | _ => x64_block ins
  end.

Lemma x64_reloc_block_bytes_length :
  forall prog pc ins,
    List.length (x64_encode_program (x64_reloc_block prog pc ins)) =
    List.length (x64_block_bytes ins).
Proof.
  intros prog pc ins.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    unfold x64_block_bytes;
    cbn [x64_reloc_block x64_block x64_jmp_block x64_encode_program
         map concat app x64_encode List.length];
    try (destruct p;
         cbn [x64_reloc_block x64_block x64_jmp_block x64_encode_program
              map concat app x64_encode x64_cc_of_preg x64_cc_not_of_preg
              List.length];
         repeat rewrite List.length_app; try rewrite !le32_length;
         reflexivity);
    try (repeat rewrite List.length_app; try rewrite !le32_length;
         reflexivity).
Qed.

Fixpoint x64_reloc_instrs_from
    (full prog : list InstrP) (pc : nat) : list X64Instr :=
  match prog with
  | [] => []
  | ins :: rest =>
      x64_reloc_block full pc ins ++
      x64_reloc_instrs_from full rest (S pc)
  end.

Definition x64_reloc_instrs (prog : list InstrP) : list X64Instr :=
  x64_reloc_instrs_from prog prog 0.

Definition x64_reloc_program (prog : list InstrP) : list X64Instr :=
  x64_reloc_instrs prog.

Definition x64_reloc_program_bytes (prog : list InstrP) : list N :=
  x64_encode_program (x64_reloc_program prog).

Lemma x64_reloc_flat_length_from :
  forall full prog pc,
    List.length
      (x64_encode_program (x64_reloc_instrs_from full prog pc)) =
    List.length (x64_encode_program (x64_program prog)).
Proof.
  intros full prog.
  induction prog as [|ins rest IH]; intros pc.
  - reflexivity.
  - change (List.length (x64_encode_program
        (x64_reloc_block full pc ins ++
         x64_reloc_instrs_from full rest (S pc))) =
      List.length (x64_encode_program
        (x64_block ins ++ x64_program rest))).
    rewrite !x64_encode_program_app, !List.length_app.
    rewrite (x64_reloc_block_bytes_length full pc ins), IH.
    reflexivity.
Qed.

Lemma x64_reloc_flat_length :
  forall prog pc,
    List.length (x64_encode_program (x64_reloc_instrs_from prog prog pc)) =
    List.length (x64_encode_program (x64_program prog)).
Proof.
  intros prog pc.
  apply x64_reloc_flat_length_from.
Qed.

Theorem x64_reloc_program_bytes_length :
  forall prog,
    List.length (x64_reloc_program_bytes prog) =
    List.length (x64_program_bytes prog).
Proof.
  intro prog.
  unfold x64_reloc_program_bytes, x64_reloc_program,
    x64_reloc_instrs, x64_program_bytes.
  apply x64_reloc_flat_length_from with (full := prog) (prog := prog).
Qed.

Print Assumptions x64_cc_not_holds_of_preg.
Print Assumptions x64_reloc_block_bytes_length.
Print Assumptions x64_reloc_flat_length.
Print Assumptions x64_reloc_program_bytes_length.
