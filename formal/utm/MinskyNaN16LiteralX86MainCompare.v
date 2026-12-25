(** * The generic cell-comparison half of the 73-cell self-test loop

    One iteration starts at pc 18 with [r3] and [r4] pointing at the
    current tape and reference cells and [r5] holding the remaining
    cell count.  The first four instructions load the two words, compare
    them, and either jump to FAIL (pc 96) when they differ or fall
    through to pc 22 when they agree.  This module certifies that
    4-instruction safe prefix for every [N] and both branch outcomes. *)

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
  MinskyNaN16LiteralX86MainPrefix
  MinskyNaN16Action MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Record CellInvN (tn : nat) (Y : LPState) (k : nat) (L : LPState) : Prop := {
  cinv_pc : lp_pc L = 18;
  cinv_halted : lp_halted L = false;
  cinv_mem : lp_mem L = lp_mem Y;
  cinv_r3 : lget_regN (lp_reg L) 3 = N.of_nat (4224 + k);
  cinv_r4 : lget_regN (lp_reg L) 4 = N.of_nat (1576 + k);
  cinv_r5 : lget_regN (lp_reg L) 5 = N.of_nat (73 - k);
  cinv_r0 : lget_regN (lp_reg L) 0 = 0%N;
  cinv_r13 : lget_regN (lp_reg L) 13 = 1%N;
  cinv_code : CodeOKmN tn (lp_mem L);
  cinv_wf : MemP_wfN tn (lp_mem L);
  cinv_len : List.length (lp_reg L) = 16
}.

Arguments cinv_pc {tn Y k L} _.
Arguments cinv_halted {tn Y k L} _.
Arguments cinv_mem {tn Y k L} _.
Arguments cinv_r3 {tn Y k L} _.
Arguments cinv_r4 {tn Y k L} _.
Arguments cinv_r5 {tn Y k L} _.
Arguments cinv_r0 {tn Y k L} _.
Arguments cinv_r13 {tn Y k L} _.
Arguments cinv_code {tn Y k L} _.
Arguments cinv_wf {tn Y k L} _.
Arguments cinv_len {tn Y k L} _.

Lemma cellinv_main_invN :
  forall tn Y k L,
    CellInvN tn Y k L -> MainInvN tn L.
Proof.
  intros tn Y k L H.
  destruct H as [Hpc Hh Hmem Hr3 Hr4 Hr5 Hr0 Hr13 Hcode Hwf Hlen].
  constructor.
  - exact Hh.
  - exact Hlen.
  - exact Hcode.
  - exact Hwf.
  - exact Hr0.
  - exact Hr13.
Qed.

Definition cell_p1 (tn : nat) (Y : LPState) (k : nat) : N :=
  word_payload (mem_getN tn (lp_mem Y) (4224 + k)).

Definition cell_p2 (tn : nat) (Y : LPState) (k : nat) : N :=
  word_payload (mem_getN tn (lp_mem Y) (1576 + k)).

Definition C1N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn L (pLD 1 3 0).
Definition C2N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (C1N tn L) (pLD 2 4 0).
Definition C3N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (C2N tn L) (pCMP 1 2).
Definition C4N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (C3N tn L) (pJMP pNE 96).

Lemma C4N_regN_other :
  forall tn L i, i <> 1 -> i <> 2 ->
    lget_regN (lp_reg (C4N tn L)) i = lget_regN (lp_reg L) i.
Proof.
  intros tn L i H1 H2.
  unfold C4N, C3N, C2N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_ld_regN_neq tn (C1N tn L) 2 4 0 i) by exact H2.
  unfold C1N.
  rewrite (lp_execN_ld_regN_neq tn L 1 3 0 i) by exact H1.
  reflexivity.
Qed.

Lemma dec18N : nth_error fixture_prog_full 18 = Some (pLD 1 3 0).
Proof. vm_compute. reflexivity. Qed.
Lemma dec19N : nth_error fixture_prog_full 19 = Some (pLD 2 4 0).
Proof. vm_compute. reflexivity. Qed.
Lemma dec20N : nth_error fixture_prog_full 20 = Some (pCMP 1 2).
Proof. vm_compute. reflexivity. Qed.
Lemma dec21N : nth_error fixture_prog_full 21 = Some (pJMP pNE 96).
Proof. vm_compute. reflexivity. Qed.

Theorem main_compare_stepN :
  forall tn Y k L,
    k < 73 ->
    CellInvN tn Y k L ->
    lp_runN tn 4 L = C4N tn L /\
    lp_run_safeN tn 4 L fixture_prog_full /\
    lp_pc (C4N tn L) =
      (if N.eqb (cell_p1 tn Y k) (cell_p2 tn Y k) then 22 else 96) /\
    lp_k (C4N tn L) =
      pack_k (N.eqb (cell_p1 tn Y k) (cell_p2 tn Y k))
             (N.ltb (cell_p1 tn Y k) (cell_p2 tn Y k)) /\
    lp_mem (C4N tn L) = lp_mem Y /\
    MainInvN tn (C4N tn L) /\
    lget_regN (lp_reg (C4N tn L)) 1 = cell_p1 tn Y k /\
    lget_regN (lp_reg (C4N tn L)) 2 = cell_p2 tn Y k /\
    lget_regN (lp_reg (C4N tn L)) 3 = N.of_nat (4224 + k) /\
    lget_regN (lp_reg (C4N tn L)) 4 = N.of_nat (1576 + k) /\
    lget_regN (lp_reg (C4N tn L)) 5 = N.of_nat (73 - k).
Proof.
  intros tn Y k L Hk Hinv.
  assert (Hlen : List.length (lp_reg L) = 16) by exact (cinv_len Hinv).
  assert (Hmain : MainInvN tn L) by exact (cellinv_main_invN tn Y k L Hinv).
  assert (Hr3_L : lget_reg (lp_reg L) 3 = 4224 + k).
  { unfold lget_reg. rewrite (cinv_r3 Hinv). apply Nat2N.id. }
  assert (Hr4_L : lget_reg (lp_reg L) 4 = 1576 + k).
  { unfold lget_reg. rewrite (cinv_r4 Hinv). apply Nat2N.id. }
  (* step 1: LD 1,3,0 *)
  destruct (main_safe_stepN tn L 18 (pLD 1 3 0) (cinv_pc Hinv) ltac:(lia)
    Hmain dec18N
    (LPInstrSideN_ld tn L 1 3 0 ltac:(lia) ltac:(lia)))
    as [Hrun1 Hsafe1].
  destruct (main_inv_LD tn L 1 3 0 ltac:(lia) ltac:(lia) Hmain)
    as [Hmem1 Hminv1].
  assert (Hpc1 : lp_pc (C1N tn L) = 19).
  { unfold C1N. rewrite lp_execN_ld_pc, (cinv_pc Hinv). reflexivity. }
  assert (Hr1_1 : lget_regN (lp_reg (C1N tn L)) 1 = cell_p1 tn Y k).
  { unfold C1N, cell_p1.
    rewrite (lp_execN_ld_regN_eq tn L 1 3 0) by (rewrite Hlen; lia).
    rewrite Hr3_L. replace (4224 + k + 0) with (4224 + k) by lia.
    rewrite <- (cinv_mem Hinv). reflexivity. }
  assert (Hr4_1N : lget_regN (lp_reg (C1N tn L)) 4 =
      N.of_nat (1576 + k)).
  { unfold C1N.
    rewrite (lp_execN_ld_regN_neq tn L 1 3 0 4) by lia.
    exact (cinv_r4 Hinv). }
  assert (Hr4_1 : lget_reg (lp_reg (C1N tn L)) 4 = 1576 + k).
  { unfold lget_reg. rewrite Hr4_1N. apply Nat2N.id. }
  (* step 2: LD 2,4,0 *)
  destruct (main_safe_stepN tn (C1N tn L) 19 (pLD 2 4 0) Hpc1 ltac:(lia)
    Hminv1 dec19N
    (LPInstrSideN_ld tn (C1N tn L) 2 4 0 ltac:(lia) ltac:(lia)))
    as [Hrun2 Hsafe2].
  destruct (main_inv_LD tn (C1N tn L) 2 4 0 ltac:(lia) ltac:(lia) Hminv1)
    as [Hmem2 Hminv2].
  assert (Hpc2 : lp_pc (C2N tn L) = 20).
  { unfold C2N. rewrite lp_execN_ld_pc, Hpc1. reflexivity. }
  assert (Hr2_2 : lget_regN (lp_reg (C2N tn L)) 2 = cell_p2 tn Y k).
  { unfold C2N, cell_p2.
    rewrite (lp_execN_ld_regN_eq tn (C1N tn L) 2 4 0)
      by (unfold C1N; rewrite lp_execN_reg_length; rewrite Hlen; lia).
    rewrite Hr4_1. replace (1576 + k + 0) with (1576 + k) by lia.
    unfold C1N. rewrite Hmem1, <- (cinv_mem Hinv). reflexivity. }
  assert (Hr1_2 : lget_regN (lp_reg (C2N tn L)) 1 = cell_p1 tn Y k).
  { unfold C2N.
    rewrite (lp_execN_ld_regN_neq tn (C1N tn L) 2 4 0 1) by lia.
    exact Hr1_1. }
  (* step 3: CMP 1,2 *)
  destruct (main_safe_stepN tn (C2N tn L) 20 (pCMP 1 2) Hpc2 ltac:(lia)
    Hminv2 dec20N (LPInstrSideN_cmp tn (C2N tn L) 1 2 ltac:(lia) ltac:(lia)))
    as [Hrun3 Hsafe3].
  destruct (main_inv_CMP tn (C2N tn L) 1 2 Hminv2) as [Hmem3 Hminv3].
  assert (Hpc3 : lp_pc (C3N tn L) = 21).
  { unfold C3N. rewrite lp_execN_cmp_pc, Hpc2. reflexivity. }
  assert (Hk3 : lp_k (C3N tn L) =
      pack_k (N.eqb (cell_p1 tn Y k) (cell_p2 tn Y k))
             (N.ltb (cell_p1 tn Y k) (cell_p2 tn Y k))).
  { unfold C3N. rewrite lp_execN_cmp_k.
    rewrite Hr1_2, Hr2_2. reflexivity. }
  (* step 4: JMP NE 96 *)
  destruct (main_safe_stepN tn (C3N tn L) 21 (pJMP pNE 96) Hpc3 ltac:(lia)
    Hminv3 dec21N
    (LPInstrSideN_jmp tn (C3N tn L) pNE 96
      ltac:(rewrite Hk3; apply pack_k_eqb_ltb_neq3)))
    as [Hrun4 Hsafe4].
  destruct (main_inv_JMP tn (C3N tn L) pNE 96 Hminv3)
    as [Hmem4 Hminv4].
  assert (Hpc4 : lp_pc (C4N tn L) =
      (if N.eqb (cell_p1 tn Y k) (cell_p2 tn Y k) then 22 else 96)).
  { unfold C4N. rewrite lp_execN_jmp_pc, Hk3, pred_passes_ne_cmp.
    destruct (N.eqb (cell_p1 tn Y k) (cell_p2 tn Y k));
      rewrite Hpc3; reflexivity. }
  assert (Hk4 : lp_k (C4N tn L) =
      pack_k (N.eqb (cell_p1 tn Y k) (cell_p2 tn Y k))
             (N.ltb (cell_p1 tn Y k) (cell_p2 tn Y k))).
  { unfold C4N. rewrite lp_execN_jmp_k. exact Hk3. }
  assert (HmemAll : lp_mem (C4N tn L) = lp_mem Y).
  { unfold C4N, C3N, C2N, C1N.
    rewrite literal_lp_memN_pJMP, literal_lp_memN_pCMP,
      literal_lp_memN_pLD, literal_lp_memN_pLD.
    exact (cinv_mem Hinv). }
  assert (Hr1_4 : lget_regN (lp_reg (C4N tn L)) 1 = cell_p1 tn Y k).
  { unfold C4N, C3N.
    rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
    exact Hr1_2. }
  assert (Hr2_4 : lget_regN (lp_reg (C4N tn L)) 2 = cell_p2 tn Y k).
  { unfold C4N, C3N.
    rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
    exact Hr2_2. }
  assert (Hr3_4 : lget_regN (lp_reg (C4N tn L)) 3 =
      N.of_nat (4224 + k)).
  { rewrite (C4N_regN_other tn L 3) by lia. exact (cinv_r3 Hinv). }
  assert (Hr4_4 : lget_regN (lp_reg (C4N tn L)) 4 =
      N.of_nat (1576 + k)).
  { rewrite (C4N_regN_other tn L 4) by lia. exact (cinv_r4 Hinv). }
  assert (Hr5_4 : lget_regN (lp_reg (C4N tn L)) 5 =
      N.of_nat (73 - k)).
  { rewrite (C4N_regN_other tn L 5) by lia. exact (cinv_r5 Hinv). }
  assert (Hrun12 : lp_runN tn 2 L = C2N tn L).
  { change (lp_runN tn (1 + 1) L = C2N tn L).
    exact (lp_runN_append_eq tn 1 1 L (C1N tn L) (C2N tn L)
      Hrun1 (minv_halted Hminv1) Hrun2). }
  assert (Hrun123 : lp_runN tn 3 L = C3N tn L).
  { change (lp_runN tn (2 + 1) L = C3N tn L).
    exact (lp_runN_append_eq tn 2 1 L (C2N tn L) (C3N tn L)
      Hrun12 (minv_halted Hminv2) Hrun3). }
  assert (HrunAll : lp_runN tn 4 L = C4N tn L).
  { change (lp_runN tn (3 + 1) L = C4N tn L).
    exact (lp_runN_append_eq tn 3 1 L (C3N tn L) (C4N tn L)
      Hrun123 (minv_halted Hminv3) Hrun4). }
  assert (Hsafe12 : lp_run_safeN tn 2 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 1 1 L (C1N tn L) fixture_prog_full
      Hrun1 Hsafe1 Hsafe2). }
  assert (Hsafe123 : lp_run_safeN tn 3 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 2 1 L (C2N tn L) fixture_prog_full
      Hrun12 Hsafe12 Hsafe3). }
  assert (HsafeAll : lp_run_safeN tn 4 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 3 1 L (C3N tn L) fixture_prog_full
      Hrun123 Hsafe123 Hsafe4). }
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact Hpc4|].
  split; [exact Hk4|].
  split; [exact HmemAll|].
  split; [exact Hminv4|].
  split; [exact Hr1_4|].
  split; [exact Hr2_4|].
  split; [exact Hr3_4|].
  split; [exact Hr4_4|exact Hr5_4].
Qed.

Print Assumptions cellinv_main_invN.
Print Assumptions C4N_regN_other.
Print Assumptions main_compare_stepN.

Print Assumptions dec18N.
Print Assumptions dec19N.
Print Assumptions dec20N.
Print Assumptions dec21N.
