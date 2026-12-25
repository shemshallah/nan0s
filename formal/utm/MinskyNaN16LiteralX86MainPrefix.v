(** * Generic execution of the main self-test checks before the cell loop

    At pc 7 the program checks the saved state and head cells (100 and
    101), then initializes the 73-cell comparison loop at pc 18.  This
    module isolates the [N]-parameterized safe literal runs for the
    pc 7..10 state check, pc 11..14 head check, and pc 15..17 loop-entry
    setup, together with the two possible FAIL jumps to pc 96. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralBridge MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralPuts
  MinskyNaN16LiteralLoader MinskyNaN16LiteralLoaderN
  MinskyNaN16LiteralImageN MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralLoopControlN MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopFrameN
  MinskyNaN16LiteralLoopHaltN MinskyNaN16LiteralLoopIterN
  MinskyNaN16LiteralLoopSafeN MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralStaticSafety MinskyNaN16Universality
  MinskyNaN16LiteralX86MainExit MinskyNaN16LiteralX86PutsHalt
  MinskyNaN16Action MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Record MainInvN (tn : nat) (L : LPState) : Prop := {
  minv_halted : lp_halted L = false;
  minv_len : List.length (lp_reg L) = 16;
  minv_code : CodeOKmN tn (lp_mem L);
  minv_wf : MemP_wfN tn (lp_mem L);
  minv_r0 : lget_regN (lp_reg L) 0 = 0%N;
  minv_r13 : lget_regN (lp_reg L) 13 = 1%N
}.

Arguments minv_halted {tn L} _.
Arguments minv_len {tn L} _.
Arguments minv_code {tn L} _.
Arguments minv_wf {tn L} _.
Arguments minv_r0 {tn L} _.
Arguments minv_r13 {tn L} _.

Definition main_payload (tn : nat) (L : LPState) (a : nat) : N :=
  word_payload (mem_getN tn (lp_mem L) a).

Lemma main_inv_LD :
  forall tn L d a imm,
    d <> 0 -> d <> 13 ->
    MainInvN tn L ->
    lp_mem (lp_execN tn L (pLD d a imm)) = lp_mem L /\
    MainInvN tn (lp_execN tn L (pLD d a imm)).
Proof.
  intros tn L d a imm Hd0 Hd13 H.
  destruct H as [Hh Hl Hc Hw H0 H13].
  split.
  - apply literal_lp_memN_pLD.
  - constructor.
    + rewrite lp_execN_ld_halted. exact Hh.
    + rewrite lp_execN_reg_length. exact Hl.
    + intros pc Hpc. rewrite literal_lp_memN_pLD. exact (Hc pc Hpc).
    + rewrite literal_lp_memN_pLD. exact Hw.
    + rewrite (lp_execN_ld_regN_neq tn L d a imm 0) by (intro H; apply Hd0; symmetry; exact H).
      exact H0.
    + rewrite (lp_execN_ld_regN_neq tn L d a imm 13) by (intro H; apply Hd13; symmetry; exact H).
      exact H13.
Qed.

Lemma main_inv_MOVI :
  forall tn L d imm,
    d <> 0 -> d <> 13 ->
    MainInvN tn L ->
    lp_mem (lp_execN tn L (pMOVI d imm)) = lp_mem L /\
    MainInvN tn (lp_execN tn L (pMOVI d imm)).
Proof.
  intros tn L d imm Hd0 Hd13 H.
  destruct H as [Hh Hl Hc Hw H0 H13].
  split.
  - apply literal_lp_memN_pMOVI.
  - constructor.
    + rewrite lp_execN_movi_halted. exact Hh.
    + rewrite lp_execN_reg_length. exact Hl.
    + intros pc Hpc. rewrite literal_lp_memN_pMOVI. exact (Hc pc Hpc).
    + rewrite literal_lp_memN_pMOVI. exact Hw.
    + rewrite (lp_execN_movi_regN_neq tn L d imm 0) by (intro H; apply Hd0; symmetry; exact H).
      exact H0.
    + rewrite (lp_execN_movi_regN_neq tn L d imm 13) by (intro H; apply Hd13; symmetry; exact H).
      exact H13.
Qed.

Lemma main_inv_CMP :
  forall tn L a b,
    MainInvN tn L ->
    lp_mem (lp_execN tn L (pCMP a b)) = lp_mem L /\
    MainInvN tn (lp_execN tn L (pCMP a b)).
Proof.
  intros tn L a b H.
  destruct H as [Hh Hl Hc Hw H0 H13].
  split.
  - apply literal_lp_memN_pCMP.
  - constructor.
    + rewrite lp_execN_cmp_halted. exact Hh.
    + rewrite lp_execN_reg_length. exact Hl.
    + intros pc Hpc. rewrite literal_lp_memN_pCMP. exact (Hc pc Hpc).
    + rewrite literal_lp_memN_pCMP. exact Hw.
    + rewrite lp_execN_cmp_regN. exact H0.
    + rewrite lp_execN_cmp_regN. exact H13.
Qed.

Lemma main_inv_JMP :
  forall tn L p t,
    MainInvN tn L ->
    lp_mem (lp_execN tn L (pJMP p t)) = lp_mem L /\
    MainInvN tn (lp_execN tn L (pJMP p t)).
Proof.
  intros tn L p t H.
  destruct H as [Hh Hl Hc Hw H0 H13].
  split.
  - apply literal_lp_memN_pJMP.
  - constructor.
    + rewrite lp_execN_jmp_halted. exact Hh.
    + rewrite lp_execN_reg_length. exact Hl.
    + intros pc Hpc. rewrite literal_lp_memN_pJMP. exact (Hc pc Hpc).
    + rewrite literal_lp_memN_pJMP. exact Hw.
    + rewrite lp_execN_jmp_regN. exact H0.
    + rewrite lp_execN_jmp_regN. exact H13.
Qed.

Lemma main_inv_ADD :
  forall tn L d a b,
    d <> 0 -> d <> 13 ->
    MainInvN tn L ->
    lp_mem (lp_execN tn L (pADD d a b)) = lp_mem L /\
    MainInvN tn (lp_execN tn L (pADD d a b)).
Proof.
  intros tn L d a b Hd0 Hd13 H.
  destruct H as [Hh Hl Hc Hw H0 H13].
  split.
  - apply lp_execN_add_mem.
  - constructor.
    + rewrite lp_execN_add_halted. exact Hh.
    + rewrite lp_execN_reg_length. exact Hl.
    + intros pc Hpc. rewrite lp_execN_add_mem. exact (Hc pc Hpc).
    + rewrite lp_execN_add_mem. exact Hw.
    + rewrite (lp_execN_add_regN_neq tn L d a b 0) by (intro H; apply Hd0; symmetry; exact H).
      exact H0.
    + rewrite (lp_execN_add_regN_neq tn L d a b 13) by (intro H; apply Hd13; symmetry; exact H).
      exact H13.
Qed.

Lemma main_inv_SUB :
  forall tn L d a b,
    d <> 0 -> d <> 13 ->
    MainInvN tn L ->
    lp_mem (lp_execN tn L (pSUB d a b)) = lp_mem L /\
    MainInvN tn (lp_execN tn L (pSUB d a b)).
Proof.
  intros tn L d a b Hd0 Hd13 H.
  destruct H as [Hh Hl Hc Hw H0 H13].
  split.
  - apply lp_execN_sub_mem.
  - constructor.
    + rewrite lp_execN_sub_halted. exact Hh.
    + rewrite lp_execN_reg_length. exact Hl.
    + intros pc Hpc. rewrite lp_execN_sub_mem. exact (Hc pc Hpc).
    + rewrite lp_execN_sub_mem. exact Hw.
    + rewrite (lp_execN_sub_regN_neq tn L d a b 0) by (intro H; apply Hd0; symmetry; exact H).
      exact H0.
    + rewrite (lp_execN_sub_regN_neq tn L d a b 13) by (intro H; apply Hd13; symmetry; exact H).
      exact H13.
Qed.

Lemma main_safe_stepN :
  forall tn L pc ins,
    lp_pc L = pc ->
    pc < 99 ->
    MainInvN tn L ->
    nth_error fixture_prog_full pc = Some ins ->
    LPInstrSideN tn L ins ->
    lp_runN tn 1 L = lp_execN tn L ins /\
    lp_run_safeN tn 1 L fixture_prog_full.
Proof.
  intros tn L pc ins Hpc Hlt Hinv Hnth Hside.
  destruct Hinv as [Hhalt Hlen Hcode Hwf H0 H13].
  split.
  - rewrite (lp_runN_one tn L Hhalt).
    exact (lp_step_decodeN tn L pc ins Hpc Hlt Hcode Hnth).
  - eapply lp_run_safe_one_stepN.
    + exact Hhalt.
    + rewrite Hpc. rewrite (Hcode pc Hlt). rewrite Hnth. reflexivity.
    + rewrite Hpc. exact Hnth.
    + exact Hside.
Qed.

Lemma pack_k_tf_neq3 : pack_k true false <> 3.
Proof. intro H. vm_compute in H. discriminate H. Qed.
Lemma pack_k_ft_neq3 : pack_k false true <> 3.
Proof. intro H. vm_compute in H. discriminate H. Qed.
Lemma pack_k_ff_neq3 : pack_k false false <> 3.
Proof. intro H. vm_compute in H. discriminate H. Qed.

Lemma pack_k_eqb_ltb_neq3 :
  forall a b : N,
    pack_k (N.eqb a b) (N.ltb a b) <> 3.
Proof.
  intros a b.
  destruct (N.eqb a b) eqn:E.
  - destruct (N.ltb a b) eqn:F.
    + exfalso. apply N.eqb_eq in E. apply N.ltb_lt in F.
      rewrite E in F. exact (N.lt_irrefl _ F).
    + exact pack_k_tf_neq3.
  - destruct (N.ltb a b) eqn:F.
    + exact pack_k_ft_neq3.
    + exact pack_k_ff_neq3.
Qed.

Lemma imm16_lt_two32 :
  forall n, n <= 16 -> n < 2 ^ 32.
Proof.
  intros n Hn.
  assert (H16 : 16 < 2 ^ 32).
  { apply Nat.lt_le_trans with (m := 2 ^ 5);
      [apply Nat.ltb_lt; vm_compute; reflexivity | apply Nat.pow_le_mono_r; lia]. }
  lia.
Qed.


Lemma imm_73_lt_two32 : 73 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with (m := 2 ^ 7).
  - apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma imm_4224_lt_two32 : 4224 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with (m := 2 ^ 13).
  - apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma imm_166_lt_two32 : 166 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with (m := 2 ^ 8).
  - apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma imm_1576_lt_two32 : 1576 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with (m := 2 ^ 11).
  - apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

(** ** Decode facts for the main self-test prefix *)

Lemma dec7N : nth_error fixture_prog_full 7 = Some (pLD 1 0 100).
Proof. vm_compute. reflexivity. Qed.
Lemma dec8N : nth_error fixture_prog_full 8 = Some (pMOVI 2 2).
Proof. vm_compute. reflexivity. Qed.
Lemma dec9N : nth_error fixture_prog_full 9 = Some (pCMP 1 2).
Proof. vm_compute. reflexivity. Qed.
Lemma dec10N : nth_error fixture_prog_full 10 = Some (pJMP pNE 96).
Proof. vm_compute. reflexivity. Qed.
Lemma dec11N : nth_error fixture_prog_full 11 = Some (pLD 1 0 101).
Proof. vm_compute. reflexivity. Qed.
Lemma dec12N : nth_error fixture_prog_full 12 = Some (pMOVI 2 166).
Proof. vm_compute. reflexivity. Qed.
Lemma dec13N : nth_error fixture_prog_full 13 = Some (pCMP 1 2).
Proof. vm_compute. reflexivity. Qed.
Lemma dec14N : nth_error fixture_prog_full 14 = Some (pJMP pNE 96).
Proof. vm_compute. reflexivity. Qed.
Lemma dec15N : nth_error fixture_prog_full 15 = Some (pMOVI 3 4224).
Proof. vm_compute. reflexivity. Qed.
Lemma dec16N : nth_error fixture_prog_full 16 = Some (pMOVI 4 1576).
Proof. vm_compute. reflexivity. Qed.
Lemma dec17N : nth_error fixture_prog_full 17 = Some (pMOVI 5 73).
Proof. vm_compute. reflexivity. Qed.

(** ** State check at pc 7 -> pc 11 or FAIL at 96 *)

Definition P1N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn L (pLD 1 0 100).
Definition P2N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (P1N tn L) (pMOVI 2 2).
Definition P3N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (P2N tn L) (pCMP 1 2).
Definition P4N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (P3N tn L) (pJMP pNE 96).

Theorem selftest_state_checkN :
  forall tn L,
    lp_pc L = 7 ->
    MainInvN tn L ->
    lp_runN tn 4 L = P4N tn L /\
    lp_run_safeN tn 4 L fixture_prog_full /\
    lp_pc (P4N tn L) =
      (if N.eqb (main_payload tn L 100) 2%N then 11 else 96) /\
    lp_mem (P4N tn L) = lp_mem L /\
    MainInvN tn (P4N tn L).
Proof.
  intros tn L Hpc Hinv.
  assert (Hlen : List.length (lp_reg L) = 16) by exact (minv_len Hinv).
  (* step 1 *)
  destruct (main_safe_stepN tn L 7 (pLD 1 0 100) Hpc ltac:(lia) Hinv dec7N
    (LPInstrSideN_ld tn L 1 0 100 ltac:(lia) ltac:(lia)))
    as [Hrun1 Hsafe1].
  destruct (main_inv_LD tn L 1 0 100 ltac:(lia) ltac:(lia) Hinv)
    as [Hmem1 Hinv1].
  assert (Hpc1 : lp_pc (P1N tn L) = 8).
  { unfold P1N. rewrite lp_execN_ld_pc, Hpc. reflexivity. }
  assert (Hr0_L : lget_reg (lp_reg L) 0 = 0).
  { unfold lget_reg. rewrite (minv_r0 Hinv). reflexivity. }
  assert (Hr1_1 : lget_regN (lp_reg (P1N tn L)) 1 =
      main_payload tn L 100).
  { unfold P1N, main_payload.
    rewrite (lp_execN_ld_regN_eq tn L 1 0 100)
      by (rewrite Hlen; lia).
    rewrite Hr0_L. replace (0 + 100) with 100 by lia.
    reflexivity. }
  (* step 2 *)
  destruct (main_safe_stepN tn (P1N tn L) 8 (pMOVI 2 2) Hpc1 ltac:(lia)
    Hinv1 dec8N
    (LPInstrSideN_movi tn (P1N tn L) 2 2 ltac:(lia) ltac:(lia)
      (imm16_lt_two32 2 ltac:(lia))))
    as [Hrun2 Hsafe2].
  destruct (main_inv_MOVI tn (P1N tn L) 2 2 ltac:(lia) ltac:(lia) Hinv1)
    as [Hmem2 Hinv2].
  assert (Hpc2 : lp_pc (P2N tn L) = 9).
  { unfold P2N. rewrite lp_execN_movi_pc, Hpc1. reflexivity. }
  assert (Hr1_2 : lget_regN (lp_reg (P2N tn L)) 1 =
      main_payload tn L 100).
  { unfold P2N.
    rewrite (lp_execN_movi_regN_neq tn (P1N tn L) 2 2 1) by lia.
    exact Hr1_1. }
  assert (Hr2_2 : lget_regN (lp_reg (P2N tn L)) 2 = 2%N).
  { unfold P2N.
    apply (lp_execN_movi_regN_eq tn (P1N tn L) 2 2).
    unfold P1N. rewrite lp_execN_reg_length. lia. }
  (* step 3 *)
  destruct (main_safe_stepN tn (P2N tn L) 9 (pCMP 1 2) Hpc2 ltac:(lia)
    Hinv2 dec9N (LPInstrSideN_cmp tn (P2N tn L) 1 2 ltac:(lia) ltac:(lia)))
    as [Hrun3 Hsafe3].
  destruct (main_inv_CMP tn (P2N tn L) 1 2 Hinv2) as [Hmem3 Hinv3].
  assert (Hpc3 : lp_pc (P3N tn L) = 10).
  { unfold P3N. rewrite lp_execN_cmp_pc, Hpc2. reflexivity. }
  assert (Hk3 : lp_k (P3N tn L) =
      pack_k (N.eqb (main_payload tn L 100) 2%N)
             (N.ltb (main_payload tn L 100) 2%N)).
  { unfold P3N. rewrite lp_execN_cmp_k.
    rewrite Hr1_2, Hr2_2. reflexivity. }
  (* step 4 *)
  destruct (main_safe_stepN tn (P3N tn L) 10 (pJMP pNE 96) Hpc3 ltac:(lia)
    Hinv3 dec10N
    (LPInstrSideN_jmp tn (P3N tn L) pNE 96 ltac:(rewrite Hk3; apply pack_k_eqb_ltb_neq3)))
    as [Hrun4 Hsafe4].
  destruct (main_inv_JMP tn (P3N tn L) pNE 96 Hinv3) as [Hmem4 Hinv4].
  assert (Hpc4 : lp_pc (P4N tn L) =
      (if N.eqb (main_payload tn L 100) 2%N then 11 else 96)).
  { unfold P4N. rewrite lp_execN_jmp_pc, Hk3, pred_passes_ne_cmp.
    destruct (N.eqb (main_payload tn L 100) 2%N);
      rewrite Hpc3; reflexivity. }
  assert (HmemAll : lp_mem (P4N tn L) = lp_mem L).
  { unfold P4N, P3N, P2N, P1N.
    rewrite literal_lp_memN_pJMP, literal_lp_memN_pCMP,
      literal_lp_memN_pMOVI, literal_lp_memN_pLD. reflexivity. }
  assert (Hrun12 : lp_runN tn 2 L = P2N tn L).
  { change (lp_runN tn (1 + 1) L = P2N tn L).
    exact (lp_runN_append_eq tn 1 1 L (P1N tn L) (P2N tn L)
      Hrun1 (minv_halted Hinv1) Hrun2). }
  assert (Hrun123 : lp_runN tn 3 L = P3N tn L).
  { change (lp_runN tn (2 + 1) L = P3N tn L).
    exact (lp_runN_append_eq tn 2 1 L (P2N tn L) (P3N tn L)
      Hrun12 (minv_halted Hinv2) Hrun3). }
  assert (HrunAll : lp_runN tn 4 L = P4N tn L).
  { change (lp_runN tn (3 + 1) L = P4N tn L).
    exact (lp_runN_append_eq tn 3 1 L (P3N tn L) (P4N tn L)
      Hrun123 (minv_halted Hinv3) Hrun4). }
  assert (Hsafe12 : lp_run_safeN tn 2 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 1 1 L (P1N tn L) fixture_prog_full
      Hrun1 Hsafe1 Hsafe2). }
  assert (Hsafe123 : lp_run_safeN tn 3 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 2 1 L (P2N tn L) fixture_prog_full
      Hrun12 Hsafe12 Hsafe3). }
  assert (HsafeAll : lp_run_safeN tn 4 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 3 1 L (P3N tn L) fixture_prog_full
      Hrun123 Hsafe123 Hsafe4). }
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact Hpc4|].
  split; [exact HmemAll|exact Hinv4].
Qed.

(** ** Head check at pc 11 -> pc 15 or FAIL at 96 *)

Definition U1N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn L (pLD 1 0 101).
Definition U2N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (U1N tn L) (pMOVI 2 166).
Definition U3N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (U2N tn L) (pCMP 1 2).
Definition U4N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (U3N tn L) (pJMP pNE 96).

Theorem selftest_head_checkN :
  forall tn L,
    lp_pc L = 11 ->
    MainInvN tn L ->
    lp_runN tn 4 L = U4N tn L /\
    lp_run_safeN tn 4 L fixture_prog_full /\
    lp_pc (U4N tn L) =
      (if N.eqb (main_payload tn L 101) 166%N then 15 else 96) /\
    lp_mem (U4N tn L) = lp_mem L /\
    MainInvN tn (U4N tn L).
Proof.
  intros tn L Hpc Hinv.
  assert (Hlen : List.length (lp_reg L) = 16) by exact (minv_len Hinv).
  destruct (main_safe_stepN tn L 11 (pLD 1 0 101) Hpc ltac:(lia) Hinv dec11N
    (LPInstrSideN_ld tn L 1 0 101 ltac:(lia) ltac:(lia)))
    as [Hrun1 Hsafe1].
  destruct (main_inv_LD tn L 1 0 101 ltac:(lia) ltac:(lia) Hinv)
    as [Hmem1 Hinv1].
  assert (Hpc1 : lp_pc (U1N tn L) = 12).
  { unfold U1N. rewrite lp_execN_ld_pc, Hpc. reflexivity. }
  assert (Hr0_L : lget_reg (lp_reg L) 0 = 0).
  { unfold lget_reg. rewrite (minv_r0 Hinv). reflexivity. }
  assert (Hr1_1 : lget_regN (lp_reg (U1N tn L)) 1 =
      main_payload tn L 101).
  { unfold U1N, main_payload.
    rewrite (lp_execN_ld_regN_eq tn L 1 0 101)
      by (rewrite Hlen; lia).
    rewrite Hr0_L. replace (0 + 101) with 101 by lia.
    reflexivity. }
  destruct (main_safe_stepN tn (U1N tn L) 12 (pMOVI 2 166) Hpc1 ltac:(lia)
    Hinv1 dec12N
    (LPInstrSideN_movi tn (U1N tn L) 2 166 ltac:(lia) ltac:(lia)
      (imm_166_lt_two32)))
    as [Hrun2 Hsafe2].
  destruct (main_inv_MOVI tn (U1N tn L) 2 166 ltac:(lia) ltac:(lia) Hinv1)
    as [Hmem2 Hinv2].
  assert (Hpc2 : lp_pc (U2N tn L) = 13).
  { unfold U2N. rewrite lp_execN_movi_pc, Hpc1. reflexivity. }
  assert (Hr1_2 : lget_regN (lp_reg (U2N tn L)) 1 =
      main_payload tn L 101).
  { unfold U2N.
    rewrite (lp_execN_movi_regN_neq tn (U1N tn L) 2 166 1) by lia.
    exact Hr1_1. }
  assert (Hr2_2 : lget_regN (lp_reg (U2N tn L)) 2 = 166%N).
  { unfold U2N.
    apply (lp_execN_movi_regN_eq tn (U1N tn L) 2 166).
    unfold U1N. rewrite lp_execN_reg_length. lia. }
  destruct (main_safe_stepN tn (U2N tn L) 13 (pCMP 1 2) Hpc2 ltac:(lia)
    Hinv2 dec13N (LPInstrSideN_cmp tn (U2N tn L) 1 2 ltac:(lia) ltac:(lia)))
    as [Hrun3 Hsafe3].
  destruct (main_inv_CMP tn (U2N tn L) 1 2 Hinv2) as [Hmem3 Hinv3].
  assert (Hpc3 : lp_pc (U3N tn L) = 14).
  { unfold U3N. rewrite lp_execN_cmp_pc, Hpc2. reflexivity. }
  assert (Hk3 : lp_k (U3N tn L) =
      pack_k (N.eqb (main_payload tn L 101) 166%N)
             (N.ltb (main_payload tn L 101) 166%N)).
  { unfold U3N. rewrite lp_execN_cmp_k.
    rewrite Hr1_2, Hr2_2. reflexivity. }
  destruct (main_safe_stepN tn (U3N tn L) 14 (pJMP pNE 96) Hpc3 ltac:(lia)
    Hinv3 dec14N
    (LPInstrSideN_jmp tn (U3N tn L) pNE 96 ltac:(rewrite Hk3; apply pack_k_eqb_ltb_neq3)))
    as [Hrun4 Hsafe4].
  destruct (main_inv_JMP tn (U3N tn L) pNE 96 Hinv3) as [Hmem4 Hinv4].
  assert (Hpc4 : lp_pc (U4N tn L) =
      (if N.eqb (main_payload tn L 101) 166%N then 15 else 96)).
  { unfold U4N. rewrite lp_execN_jmp_pc, Hk3, pred_passes_ne_cmp.
    destruct (N.eqb (main_payload tn L 101) 166%N);
      rewrite Hpc3; reflexivity. }
  assert (HmemAll : lp_mem (U4N tn L) = lp_mem L).
  { unfold U4N, U3N, U2N, U1N.
    rewrite literal_lp_memN_pJMP, literal_lp_memN_pCMP,
      literal_lp_memN_pMOVI, literal_lp_memN_pLD. reflexivity. }
  assert (Hrun12 : lp_runN tn 2 L = U2N tn L).
  { change (lp_runN tn (1 + 1) L = U2N tn L).
    exact (lp_runN_append_eq tn 1 1 L (U1N tn L) (U2N tn L)
      Hrun1 (minv_halted Hinv1) Hrun2). }
  assert (Hrun123 : lp_runN tn 3 L = U3N tn L).
  { change (lp_runN tn (2 + 1) L = U3N tn L).
    exact (lp_runN_append_eq tn 2 1 L (U2N tn L) (U3N tn L)
      Hrun12 (minv_halted Hinv2) Hrun3). }
  assert (HrunAll : lp_runN tn 4 L = U4N tn L).
  { change (lp_runN tn (3 + 1) L = U4N tn L).
    exact (lp_runN_append_eq tn 3 1 L (U3N tn L) (U4N tn L)
      Hrun123 (minv_halted Hinv3) Hrun4). }
  assert (Hsafe12 : lp_run_safeN tn 2 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 1 1 L (U1N tn L) fixture_prog_full
      Hrun1 Hsafe1 Hsafe2). }
  assert (Hsafe123 : lp_run_safeN tn 3 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 2 1 L (U2N tn L) fixture_prog_full
      Hrun12 Hsafe12 Hsafe3). }
  assert (HsafeAll : lp_run_safeN tn 4 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 3 1 L (U3N tn L) fixture_prog_full
      Hrun123 Hsafe123 Hsafe4). }
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact Hpc4|].
  split; [exact HmemAll|exact Hinv4].
Qed.

(** ** Loop setup at pc 15 -> pc 18 *)

Definition V1N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn L (pMOVI 3 4224).
Definition V2N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (V1N tn L) (pMOVI 4 1576).
Definition V3N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (V2N tn L) (pMOVI 5 73).

Theorem selftest_loop_entryN :
  forall tn L,
    lp_pc L = 15 ->
    MainInvN tn L ->
    lp_runN tn 3 L = V3N tn L /\
    lp_run_safeN tn 3 L fixture_prog_full /\
    lp_pc (V3N tn L) = 18 /\
    lget_regN (lp_reg (V3N tn L)) 3 = 4224%N /\
    lget_regN (lp_reg (V3N tn L)) 4 = 1576%N /\
    lget_regN (lp_reg (V3N tn L)) 5 = 73%N /\
    lp_mem (V3N tn L) = lp_mem L /\
    MainInvN tn (V3N tn L).
Proof.
  intros tn L Hpc Hinv.
  assert (Hlen : List.length (lp_reg L) = 16) by exact (minv_len Hinv).
  destruct (main_safe_stepN tn L 15 (pMOVI 3 4224) Hpc ltac:(lia)
    Hinv dec15N
    (LPInstrSideN_movi tn L 3 4224 ltac:(lia) ltac:(lia)
      imm_4224_lt_two32))
    as [Hrun1 Hsafe1].
  destruct (main_inv_MOVI tn L 3 4224 ltac:(lia) ltac:(lia) Hinv)
    as [Hmem1 Hinv1].
  assert (Hpc1 : lp_pc (V1N tn L) = 16).
  { unfold V1N. rewrite lp_execN_movi_pc, Hpc. reflexivity. }
  destruct (main_safe_stepN tn (V1N tn L) 16 (pMOVI 4 1576) Hpc1 ltac:(lia)
    Hinv1 dec16N
    (LPInstrSideN_movi tn (V1N tn L) 4 1576 ltac:(lia) ltac:(lia)
      imm_1576_lt_two32))
    as [Hrun2 Hsafe2].
  destruct (main_inv_MOVI tn (V1N tn L) 4 1576 ltac:(lia) ltac:(lia) Hinv1)
    as [Hmem2 Hinv2].
  assert (Hpc2 : lp_pc (V2N tn L) = 17).
  { unfold V2N. rewrite lp_execN_movi_pc, Hpc1. reflexivity. }
  destruct (main_safe_stepN tn (V2N tn L) 17 (pMOVI 5 73) Hpc2 ltac:(lia)
    Hinv2 dec17N
    (LPInstrSideN_movi tn (V2N tn L) 5 73 ltac:(lia) ltac:(lia)
      imm_73_lt_two32))
    as [Hrun3 Hsafe3].
  destruct (main_inv_MOVI tn (V2N tn L) 5 73 ltac:(lia) ltac:(lia) Hinv2)
    as [Hmem3 Hinv3].
  assert (Hpc3 : lp_pc (V3N tn L) = 18).
  { unfold V3N. rewrite lp_execN_movi_pc, Hpc2. reflexivity. }
  assert (Hr3 : lget_regN (lp_reg (V3N tn L)) 3 = 4224%N).
  { unfold V3N.
    rewrite (lp_execN_movi_regN_neq tn (V2N tn L) 5 73 3) by lia.
    unfold V2N.
    rewrite (lp_execN_movi_regN_neq tn (V1N tn L) 4 1576 3) by lia.
    unfold V1N.
    apply (lp_execN_movi_regN_eq tn L 3 4224).
    rewrite Hlen. lia. }
  assert (Hr4 : lget_regN (lp_reg (V3N tn L)) 4 = 1576%N).
  { unfold V3N.
    rewrite (lp_execN_movi_regN_neq tn (V2N tn L) 5 73 4) by lia.
    unfold V2N.
    apply (lp_execN_movi_regN_eq tn (V1N tn L) 4 1576).
    unfold V1N. rewrite lp_execN_reg_length. rewrite Hlen. lia. }
  assert (Hr5 : lget_regN (lp_reg (V3N tn L)) 5 = 73%N).
  { unfold V3N.
    apply (lp_execN_movi_regN_eq tn (V2N tn L) 5 73).
    unfold V2N, V1N. repeat rewrite lp_execN_reg_length. lia. }
  assert (HmemAll : lp_mem (V3N tn L) = lp_mem L).
  { unfold V3N, V2N, V1N.
    rewrite literal_lp_memN_pMOVI, literal_lp_memN_pMOVI,
      literal_lp_memN_pMOVI. reflexivity. }
  assert (Hrun12 : lp_runN tn 2 L = V2N tn L).
  { change (lp_runN tn (1 + 1) L = V2N tn L).
    exact (lp_runN_append_eq tn 1 1 L (V1N tn L) (V2N tn L)
      Hrun1 (minv_halted Hinv1) Hrun2). }
  assert (HrunAll : lp_runN tn 3 L = V3N tn L).
  { change (lp_runN tn (2 + 1) L = V3N tn L).
    exact (lp_runN_append_eq tn 2 1 L (V2N tn L) (V3N tn L)
      Hrun12 (minv_halted Hinv2) Hrun3). }
  assert (Hsafe12 : lp_run_safeN tn 2 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 1 1 L (V1N tn L) fixture_prog_full
      Hrun1 Hsafe1 Hsafe2). }
  assert (HsafeAll : lp_run_safeN tn 3 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 2 1 L (V2N tn L) fixture_prog_full
      Hrun12 Hsafe12 Hsafe3). }
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact Hpc3|].
  split; [exact Hr3|].
  split; [exact Hr4|].
  split; [exact Hr5|].
  split; [exact HmemAll|exact Hinv3].
Qed.

(** ** Combined prefix from pc 7 to loop entry or FAIL *)

Theorem main_prefix_pc7N :
  forall tn L,
    lp_pc L = 7 ->
    MainInvN tn L ->
    exists k Y,
      lp_runN tn k L = Y /\
      lp_run_safeN tn k L fixture_prog_full /\
      lp_mem Y = lp_mem L /\
      MainInvN tn Y /\
      ((lp_pc Y = 96) \/
       (lp_pc Y = 18 /\
        lget_regN (lp_reg Y) 3 = 4224%N /\
        lget_regN (lp_reg Y) 4 = 1576%N /\
        lget_regN (lp_reg Y) 5 = 73%N)).
Proof.
  intros tn L Hpc Hinv.
  destruct (selftest_state_checkN tn L Hpc Hinv)
    as (HrunP & HsafeP & HpcP & HmemP & HinvP).
  destruct (N.eqb (main_payload tn L 100) 2%N) eqn:E100.
  - assert (HpcP11 : lp_pc (P4N tn L) = 11).
    { rewrite HpcP, E100. reflexivity. }
    destruct (selftest_head_checkN tn (P4N tn L) HpcP11 HinvP)
      as (HrunU & HsafeU & HpcU & HmemU & HinvU).
    destruct (N.eqb (main_payload tn (P4N tn L) 101) 166%N) eqn:E101.
    + assert (HpcU15 : lp_pc (U4N tn (P4N tn L)) = 15).
      { rewrite HpcU, E101. reflexivity. }
      destruct (selftest_loop_entryN tn (U4N tn (P4N tn L)) HpcU15 HinvU)
        as (HrunV & HsafeV & HpcV & Hr3 & Hr4 & Hr5 & HmemV & HinvV).
      set (Y := V3N tn (U4N tn (P4N tn L))).
      assert (Hrun4 : lp_runN tn 4 L = P4N tn L) by exact HrunP.
      assert (Hrun8 : lp_runN tn 8 L = U4N tn (P4N tn L)).
      { change (lp_runN tn (4 + 4) L = U4N tn (P4N tn L)).
        exact (lp_runN_append_eq tn 4 4 L (P4N tn L)
          (U4N tn (P4N tn L)) HrunP (minv_halted HinvP) HrunU). }
      assert (Hrun11 : lp_runN tn 11 L = Y).
      { change (lp_runN tn (8 + 3) L = Y).
        exact (lp_runN_append_eq tn 8 3 L (U4N tn (P4N tn L)) Y
          Hrun8 (minv_halted HinvU) HrunV). }
      assert (Hsafe8 : lp_run_safeN tn 8 L fixture_prog_full).
      { exact (lp_run_safeN_append_eq tn 4 4 L (P4N tn L)
          fixture_prog_full HrunP HsafeP HsafeU). }
      assert (Hsafe11 : lp_run_safeN tn 11 L fixture_prog_full).
      { exact (lp_run_safeN_append_eq tn 8 3 L (U4N tn (P4N tn L))
          fixture_prog_full Hrun8 Hsafe8 HsafeV). }
      assert (HmemAll : lp_mem Y = lp_mem L).
      { unfold Y. rewrite HmemV, HmemU, HmemP. reflexivity. }
      exists 11, Y. split; [exact Hrun11|].
      split; [exact Hsafe11|].
      split; [exact HmemAll|].
      split; [exact HinvV|].
      right. split; [exact HpcV|].
      split; [exact Hr3|].
      split; [exact Hr4|exact Hr5].
    + assert (HpcU96 : lp_pc (U4N tn (P4N tn L)) = 96).
      { rewrite HpcU, E101. reflexivity. }
      set (Y := U4N tn (P4N tn L)).
      assert (Hrun8 : lp_runN tn 8 L = Y).
      { change (lp_runN tn (4 + 4) L = Y).
        exact (lp_runN_append_eq tn 4 4 L (P4N tn L) Y
          HrunP (minv_halted HinvP) HrunU). }
      assert (Hsafe8 : lp_run_safeN tn 8 L fixture_prog_full).
      { exact (lp_run_safeN_append_eq tn 4 4 L (P4N tn L)
          fixture_prog_full HrunP HsafeP HsafeU). }
      assert (HmemAll : lp_mem Y = lp_mem L).
      { unfold Y. rewrite HmemU, HmemP. reflexivity. }
      exists 8, Y. split; [exact Hrun8|].
      split; [exact Hsafe8|].
      split; [exact HmemAll|].
      split; [exact HinvU|].
      left. exact HpcU96.
  - assert (HpcP96 : lp_pc (P4N tn L) = 96).
    { rewrite HpcP, E100. reflexivity. }
    exists 4, (P4N tn L). split; [exact HrunP|].
    split; [exact HsafeP|].
    split; [exact HmemP|].
    split; [exact HinvP|].
    left. exact HpcP96.
Qed.

Print Assumptions main_inv_LD.
Print Assumptions main_inv_MOVI.
Print Assumptions main_inv_CMP.
Print Assumptions main_inv_JMP.
Print Assumptions main_inv_ADD.
Print Assumptions main_inv_SUB.
Print Assumptions main_safe_stepN.
Print Assumptions pack_k_tf_neq3.
Print Assumptions pack_k_ft_neq3.
Print Assumptions pack_k_ff_neq3.
Print Assumptions pack_k_eqb_ltb_neq3.
Print Assumptions imm16_lt_two32.
Print Assumptions imm_73_lt_two32.
Print Assumptions imm_4224_lt_two32.
Print Assumptions imm_166_lt_two32.
Print Assumptions imm_1576_lt_two32.
Print Assumptions selftest_state_checkN.
Print Assumptions selftest_head_checkN.
Print Assumptions selftest_loop_entryN.
Print Assumptions main_prefix_pc7N.

Print Assumptions dec7N.
Print Assumptions dec8N.
Print Assumptions dec9N.
Print Assumptions dec10N.
Print Assumptions dec11N.
Print Assumptions dec12N.
Print Assumptions dec13N.
Print Assumptions dec14N.
Print Assumptions dec15N.
Print Assumptions dec16N.
Print Assumptions dec17N.
