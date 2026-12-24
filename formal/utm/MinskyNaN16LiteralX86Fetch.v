(** * Encoded-block byte fetch and decode certificate

    Connects the program-list driver to the assembled byte encoding.
    [x64_block_bytes ins] is the flat little-endian byte encoding of the
    x86 instruction block for [ins], and [x64_byte_run_trace] records at
    every non-halted driver step that the byte block fetched at the
    current guest PC decodes back to [x64_block ins] before the driver
    executes that instruction.  For any program whose instruction blocks
    are well-formed, all fetched bytes decode correctly; the concrete
    N = 256 fixture also has its full 21,025-step run certified together
    with this byte-fetch trace, and its assembled program bytes equal the
    concatenation of the per-instruction block bytes. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralPuts
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX86FullRun
  MinskyNaN16LiteralX64FullRun MinskyNaN16LiteralImage.

Open Scope nat_scope.

(** ** Block encoding and well-formedness *)

Definition x64_block_bytes (ins : InstrP) : list N :=
  x64_encode_program (x64_block ins).

Definition x64_block_wf (ins : InstrP) : Prop :=
  Forall x64_wf (x64_block ins).

Lemma x64_block_bytes_decode :
  forall ins,
    x64_block_wf ins ->
    x64_decode_program_fuel (List.length (x64_block ins))
      (x64_block_bytes ins) = Some (x64_block ins).
Proof.
  intros ins Hwf.
  unfold x64_block_bytes.
  apply x64_decode_program_fuel_encode. exact Hwf.
Qed.

Lemma list_concat_app :
  forall (A : Type) (l1 l2 : list (list A)),
    concat (l1 ++ l2) = concat l1 ++ concat l2.
Proof.
  intros A l1 l2. induction l1 as [|x xs IH].
  - reflexivity.
  - cbn [concat app]. rewrite IH, app_assoc. reflexivity.
Qed.

Lemma x64_encode_program_app :
  forall p q : list X64Instr,
    x64_encode_program (p ++ q) =
    x64_encode_program p ++ x64_encode_program q.
Proof.
  intros p q.
  unfold x64_encode_program.
  rewrite map_app, list_concat_app.
  reflexivity.
Qed.

Lemma x64_encode_program_concat :
  forall l : list (list X64Instr),
    x64_encode_program (concat l) =
    concat (map x64_encode_program l).
Proof.
  intros l. induction l as [|p ps IH].
  - reflexivity.
  - cbn [concat map]. rewrite x64_encode_program_app, IH. reflexivity.
Qed.

Lemma x64_program_flat_bytes :
  forall prog : list InstrP,
    x64_encode_program (x64_program prog) =
    concat (map x64_block_bytes prog).
Proof.
  intro prog.
  unfold x64_program, x64_block_bytes.
  rewrite x64_encode_program_concat, map_map.
  reflexivity.
Qed.

Lemma fixture_x64_prog_flat_bytes :
  fixture_x64 =
  concat (map x64_block_bytes fixture_prog_full).
Proof.
  unfold fixture_x64.
  apply x64_program_flat_bytes.
Qed.

(** ** Fast well-formedness checker for concrete blocks *)

Definition x64_wf_bool (i : X64Instr) : bool :=
  match i with
  | xi_mov_mi a v =>
      N.ltb a (2 ^ 32)%N && N.ltb v (2 ^ 32)%N
  | xi_mov_m_eax a => N.ltb a (2 ^ 32)%N
  | xi_mov_m_ecx a => N.ltb a (2 ^ 32)%N
  | xi_mov_eax_m a => N.ltb a (2 ^ 32)%N
  | xi_mov_ecx_m a => N.ltb a (2 ^ 32)%N
  | xi_mov_eax_idx a => N.ltb a (2 ^ 32)%N
  | xi_mov_idx_eax a => N.ltb a (2 ^ 32)%N
  | xi_add_ecx_imm v => N.ltb v (2 ^ 32)%N
  | xi_shl_eax v => N.ltb v 256%N
  | xi_shr_eax v => N.ltb v 256%N
  | xi_mov_eax_imm v => N.ltb v (2 ^ 32)%N
  | xi_mov_ecx_imm v => N.ltb v (2 ^ 32)%N
  | xi_jmp r => N.ltb r (2 ^ 32)%N
  | xi_jcc cc r => N.ltb r (2 ^ 32)%N
  | xi_call r => N.ltb r (2 ^ 32)%N
  | xi_add_eax_ecx => true
  | xi_sub_eax_ecx => true
  | xi_cmp_eax_ecx => true
  | xi_and_eax_ecx => true
  | xi_ret => true
  | xi_halt => true
  | xi_nop => true
  end.

Lemma x64_wf_bool_sound :
  forall i, x64_wf_bool i = true -> x64_wf i.
Proof.
  intros i H.
  destruct i;
    cbn [x64_wf_bool x64_wf] in *; try exact I;
    repeat rewrite andb_true_iff in *;
    repeat match goal with
    | H0 : _ /\ _ |- _ => destruct H0 as [? ?]
    | H0 : N.ltb _ _ = true |- _ => apply N.ltb_lt in H0
    end;
    first [ assumption | (repeat split; assumption) ].
Qed.

Definition x64_block_wf_bool (ins : InstrP) : bool :=
  forallb x64_wf_bool (x64_block ins).

Lemma x64_block_wf_bool_sound :
  forall ins,
    x64_block_wf_bool ins = true ->
    x64_block_wf ins.
Proof.
  intros ins H.
  unfold x64_block_wf.
  rewrite Forall_forall.
  intros i Hi.
  apply x64_wf_bool_sound.
  apply (forallb_forall_in X64Instr x64_wf_bool (x64_block ins) H i Hi).
Qed.

Lemma fixture_x64_blocks_wf_bool :
  forallb x64_block_wf_bool fixture_prog_full = true.
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_x64_prog_blocks_wf :
  Forall x64_block_wf fixture_prog_full.
Proof.
  rewrite Forall_forall.
  intros ins Hin.
  apply x64_block_wf_bool_sound.
  exact (forallb_forall_in InstrP x64_block_wf_bool fixture_prog_full
    fixture_x64_blocks_wf_bool ins Hin).
Qed.

(** ** Program-list fetch of encoded blocks *)

Lemma nth_error_map_eq :
  forall (A B : Type) (f : A -> B) (l : list A) (n : nat),
    nth_error (map f l) n = option_map f (nth_error l n).
Proof.
  intros A B f l n. revert n.
  induction l as [|x xs IH]; intros [|n]; cbn [map nth_error option_map].
  - reflexivity.
  - reflexivity.
  - reflexivity.
  - rewrite IH. reflexivity.
Qed.

Lemma x64_fetch_block_decode :
  forall prog pc ins,
    nth_error prog pc = Some ins ->
    x64_block_wf ins ->
    nth_error (map x64_block_bytes prog) pc =
      Some (x64_block_bytes ins) /\
    x64_decode_program_fuel (List.length (x64_block ins))
      (x64_block_bytes ins) = Some (x64_block ins).
Proof.
  intros prog pc ins Hnth Hwf.
  split.
  - rewrite nth_error_map_eq, Hnth. reflexivity.
  - apply x64_block_bytes_decode. exact Hwf.
Qed.

(** ** Byte-fetch trace along the driver *)

Fixpoint x64_byte_run_trace
    (fuel : nat) (prog : list InstrP) (blocks : list (list N))
    (s : X64FullState) : Prop :=
  match fuel with
  | O => True
  | S f =>
      if f_halted s then True
      else
        match nth_error prog (f_pc s) with
        | Some ins =>
            match nth_error blocks (f_pc s) with
            | Some bs =>
                x64_decode_program_fuel (List.length (x64_block ins)) bs =
                  Some (x64_block ins) /\
                x64_byte_run_trace f prog blocks
                  (x64_full_step_all ins s)
            | None => False
            end
        | None => True
        end
  end.

Theorem x64_byte_run_trace_of_prog :
  forall fuel prog s,
    Forall x64_block_wf prog ->
    x64_byte_run_trace fuel prog (map x64_block_bytes prog) s.
Proof.
  intros fuel.
  induction fuel as [|f IH]; intros prog s Hwf.
  - cbn [x64_byte_run_trace]. exact I.
  - cbn [x64_byte_run_trace].
    destruct (f_halted s) eqn:Eh.
    + exact I.
    + destruct (nth_error prog (f_pc s)) as [ins|] eqn:Hnth.
      2: exact I.
      rewrite nth_error_map_eq, Hnth. cbn [option_map].
      split.
      * apply x64_block_bytes_decode.
        pose proof Hwf as Hfall. rewrite Forall_forall in Hfall.
        apply Hfall. eapply nth_error_In. exact Hnth.
      * apply IH. exact Hwf.
Qed.

Theorem x64_driver_run_refines_with_byte_fetch :
  forall tn fuel L s prog,
    Z64FullRep tn L s ->
    LPReadyN tn L ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    Forall x64_block_wf prog ->
    Z64FullRep tn (lp_runN tn fuel L)
      (x64_driver_run fuel prog s) /\
    x64_byte_run_trace fuel prog (map x64_block_bytes prog) s.
Proof.
  intros tn fuel L s prog Hrep Hready Hsafe Hextra Hwf.
  split.
  - eapply x64_driver_run_refines; eassumption.
  - apply x64_byte_run_trace_of_prog. exact Hwf.
Qed.

Theorem fixture_x64_driver_run_with_byte_fetch :
  Z64FullRep 256 (lp_runN 256 21025 lp_reset)
    (x64_driver_run 21025 fixture_prog_full
      (x64_full_state_of_lp 256 lp_reset)) /\
  x64_byte_run_trace 21025 fixture_prog_full
    (map x64_block_bytes fixture_prog_full)
    (x64_full_state_of_lp 256 lp_reset).
Proof.
  split.
  - exact fixture_x64_driver_run_rep.
  - apply x64_byte_run_trace_of_prog.
    exact fixture_x64_prog_blocks_wf.
Qed.

Print Assumptions x64_block_bytes_decode.
Print Assumptions x64_program_flat_bytes.
Print Assumptions fixture_x64_prog_flat_bytes.
Print Assumptions x64_wf_bool_sound.
Print Assumptions x64_block_wf_bool_sound.
Print Assumptions fixture_x64_prog_blocks_wf.
Print Assumptions x64_fetch_block_decode.
Print Assumptions x64_byte_run_trace_of_prog.
Print Assumptions x64_driver_run_refines_with_byte_fetch.
Print Assumptions fixture_x64_driver_run_with_byte_fetch.
