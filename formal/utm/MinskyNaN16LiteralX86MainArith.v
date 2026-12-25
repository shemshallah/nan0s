(** * Arithmetic update and generic 73-cell loop for the main self-test

    When the two compared cells agree, the loop increments the two
    pointers, decrements the counter, and branches back to pc 18 until
    the counter reaches zero (pc 26) or a comparison jumps to FAIL
    (pc 96).  This module proves the [N]-parameterized arithmetic
    iteration, the final iteration, and the complete generic loop
    theorem starting from [CellInvN tn Y 0 L]. *)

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
  MinskyNaN16LiteralX86MainPrefix MinskyNaN16LiteralX86MainCompare
  MinskyNaN16Action MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Definition A1N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (C4N tn L) (pADD 3 3 13).
Definition A2N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (A1N tn L) (pADD 4 4 13).
Definition A3N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (A2N tn L) (pSUB 5 5 13).
Definition A4N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (A3N tn L) (pJMP pNE 18).

Lemma C4N_mem :
  forall tn L, lp_mem (C4N tn L) = lp_mem L.
Proof.
  intros tn L.
  unfold C4N, C3N, C2N, C1N.
  rewrite literal_lp_memN_pJMP, literal_lp_memN_pCMP,
    literal_lp_memN_pLD, literal_lp_memN_pLD.
  reflexivity.
Qed.

Lemma A3N_regN_other_from_C4 :
  forall tn L i,
    i <> 3 -> i <> 4 -> i <> 5 ->
    lget_regN (lp_reg (A3N tn L)) i = lget_regN (lp_reg (C4N tn L)) i.
Proof.
  intros tn L i H3 H4 H5.
  unfold A3N.
  rewrite (lp_execN_sub_regN_neq tn (A2N tn L) 5 5 13 i) by exact H5.
  unfold A2N.
  rewrite (lp_execN_add_regN_neq tn (A1N tn L) 4 4 13 i) by exact H4.
  unfold A1N.
  rewrite (lp_execN_add_regN_neq tn (C4N tn L) 3 3 13 i) by exact H3.
  reflexivity.
Qed.

Lemma N_of_nat_pos_neq0N :
  forall n : nat, n <> 0 -> N.of_nat n <> 0%N.
Proof.
  intros n Hn E.
  apply Hn.
  apply (f_equal N.to_nat) in E.
  rewrite Nat2N.id in E. cbn in E. exact E.
Qed.

Lemma N_eqb_nat_zero_false_local :
  forall n, 0 < n -> N.eqb (N.of_nat n) 0%N = false.
Proof.
  intros n Hn.
  apply N_eqb_zero_false_of_neq.
  apply N_of_nat_pos_neq0N. lia.
Qed.

Lemma N_ltb_nat_one_false_local :
  forall n, 1 <= n -> N.ltb (N.of_nat n) 1%N = false.
Proof.
  intros n Hn.
  destruct n as [|m]; [lia|].
  rewrite Nat2N.inj_succ.
  apply N.ltb_ge.
  replace 1%N with (N.succ 0) by reflexivity.
  apply (proj1 (N.succ_le_mono 0 (N.of_nat m))).
  apply N.le_0_l.
Qed.

Lemma N_ltb_self_false :
  forall a : N, N.ltb a a = false.
Proof.
  intro a.
  destruct (N.ltb a a) eqn:E; [|reflexivity].
  apply N.ltb_lt in E. exfalso. exact (N.lt_irrefl _ E).
Qed.

Lemma pack_k_false_neq3 :
  forall z : bool, pack_k z false <> 3.
Proof.
  intros [] H; vm_compute in H; discriminate H.
Qed.

Lemma dec22N : nth_error fixture_prog_full 22 = Some (pADD 3 3 13).
Proof. vm_compute. reflexivity. Qed.
Lemma dec23N : nth_error fixture_prog_full 23 = Some (pADD 4 4 13).
Proof. vm_compute. reflexivity. Qed.
Lemma dec24N : nth_error fixture_prog_full 24 = Some (pSUB 5 5 13).
Proof. vm_compute. reflexivity. Qed.
Lemma dec25N : nth_error fixture_prog_full 25 = Some (pJMP pNE 18).
Proof. vm_compute. reflexivity. Qed.

Lemma sum4224_succ_lt_two32 :
  forall k, k < 73 -> 4224 + k + 1 < 2 ^ 32.
Proof.
  intros k Hk.
  apply Nat.lt_le_trans with (m := 2 ^ 13).
  - assert (Hk' : k + 1 <= 73) by lia.
    assert (Hle : 4224 + k + 1 <= 4224 + 73).
    { rewrite <- Nat.add_assoc. apply Nat.add_le_mono.
      - apply Nat.le_refl.
      - exact Hk'. }
    assert (Hground : 4224 + 73 < 2 ^ 13).
    { apply Nat.ltb_lt. vm_compute. reflexivity. }
    exact (Nat.le_lt_trans _ _ _ Hle Hground).
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma sum1576_succ_lt_two32 :
  forall k, k < 73 -> 1576 + k + 1 < 2 ^ 32.
Proof.
  intros k Hk.
  apply Nat.lt_le_trans with (m := 2 ^ 13).
  - assert (Hk' : k + 1 <= 73) by lia.
    assert (Hle : 1576 + k + 1 <= 1576 + 73).
    { rewrite <- Nat.add_assoc. apply Nat.add_le_mono.
      - apply Nat.le_refl.
      - exact Hk'. }
    assert (Hground : 1576 + 73 < 2 ^ 13).
    { apply Nat.ltb_lt. vm_compute. reflexivity. }
    exact (Nat.le_lt_trans _ _ _ Hle Hground).
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma counter_succ_lt_two32 :
  forall k, k < 73 -> 73 - k < 2 ^ 32.
Proof.
  intros k Hk.
  apply Nat.lt_le_trans with (m := 256).
  - lia.
  - apply Nat.lt_le_incl. exact two32_gt_256.
Qed.

Lemma cell_arith_baseN :
  forall tn Y k L,
    k < 73 ->
    CellInvN tn Y k L ->
    lp_pc (C4N tn L) = 22 ->
    lp_k (C4N tn L) = 2 ->
    MainInvN tn (C4N tn L) ->
    lp_runN tn 3 (C4N tn L) = A3N tn L /\
    lp_run_safeN tn 3 (C4N tn L) fixture_prog_full /\
    lp_pc (A3N tn L) = 25 /\
    lp_halted (A3N tn L) = false /\
    lp_mem (A3N tn L) = lp_mem Y /\
    CodeOKmN tn (lp_mem (A3N tn L)) /\
    MemP_wfN tn (lp_mem (A3N tn L)) /\
    List.length (lp_reg (A3N tn L)) = 16 /\
    lget_regN (lp_reg (A3N tn L)) 3 = N.of_nat (4224 + (k + 1)) /\
    lget_regN (lp_reg (A3N tn L)) 4 = N.of_nat (1576 + (k + 1)) /\
    lget_regN (lp_reg (A3N tn L)) 5 = N.of_nat (73 - (k + 1)) /\
    lget_regN (lp_reg (A3N tn L)) 0 = 0%N /\
    lget_regN (lp_reg (A3N tn L)) 13 = 1%N /\
    lp_k (A3N tn L) =
      pack_k (N.eqb (N.of_nat (73 - (k + 1))) 0%N)
             (N.ltb (N.of_nat (73 - k)) 1%N) /\
    MainInvN tn (A3N tn L).
Proof.
  intros tn Y k L Hk Hinv Hpc4 Hk4 Hminv4.
  assert (Hlen4 : List.length (lp_reg (C4N tn L)) = 16)
    by exact (minv_len Hminv4).
  assert (Hr3_4 : lget_regN (lp_reg (C4N tn L)) 3 =
      N.of_nat (4224 + k)).
  { rewrite (C4N_regN_other tn L 3) by lia. exact (cinv_r3 Hinv). }
  assert (Hr4_4 : lget_regN (lp_reg (C4N tn L)) 4 =
      N.of_nat (1576 + k)).
  { rewrite (C4N_regN_other tn L 4) by lia. exact (cinv_r4 Hinv). }
  assert (Hr5_4 : lget_regN (lp_reg (C4N tn L)) 5 =
      N.of_nat (73 - k)).
  { rewrite (C4N_regN_other tn L 5) by lia. exact (cinv_r5 Hinv). }
  assert (Hr13_4 : lget_regN (lp_reg (C4N tn L)) 13 = 1%N).
  { rewrite (C4N_regN_other tn L 13) by lia. exact (cinv_r13 Hinv). }
  assert (HmemC4 : lp_mem (C4N tn L) = lp_mem Y).
  { rewrite C4N_mem. exact (cinv_mem Hinv). }
  (* step 1: ADD 3,3,13 *)
  destruct (main_safe_stepN tn (C4N tn L) 22 (pADD 3 3 13) Hpc4 ltac:(lia)
    Hminv4 dec22N
    (LPInstrSideN_add_local tn (C4N tn L) 3 3 13 ltac:(lia) ltac:(lia)
      ltac:(lia) ltac:(lia) ltac:(rewrite Hr3_4, Hr13_4;
        change (N.to_nat (N.of_nat (4224 + k)) + N.to_nat 1%N < 2 ^ 32);
        rewrite Nat2N.id; change (4224 + k + 1 < 2 ^ 32);
        apply sum4224_succ_lt_two32; exact Hk)))
    as [Hrun1 Hsafe1].
  destruct (main_inv_ADD tn (C4N tn L) 3 3 13 ltac:(lia) ltac:(lia) Hminv4)
    as [Hmem1 Hminv1].
  assert (Hpc1 : lp_pc (A1N tn L) = 23).
  { unfold A1N. rewrite lp_execN_add_pc, Hpc4. reflexivity. }
  assert (Hr3_1 : lget_regN (lp_reg (A1N tn L)) 3 =
      N.of_nat (4224 + (k + 1))).
  { unfold A1N.
    rewrite (lp_execN_add_regN_eq tn (C4N tn L) 3 3 13)
      by (rewrite Hlen4; lia).
    rewrite Hr3_4, Hr13_4.
    rewrite (mod32N_succ_one (4224 + k)) by exact (sum4224_succ_lt_two32 k Hk).
    replace (4224 + k + 1) with (4224 + (k + 1)) by lia.
    reflexivity. }
  assert (Hr4_1 : lget_regN (lp_reg (A1N tn L)) 4 =
      N.of_nat (1576 + k)).
  { unfold A1N.
    rewrite (lp_execN_add_regN_neq tn (C4N tn L) 3 3 13 4) by lia.
    exact Hr4_4. }
  assert (Hr5_1 : lget_regN (lp_reg (A1N tn L)) 5 =
      N.of_nat (73 - k)).
  { unfold A1N.
    rewrite (lp_execN_add_regN_neq tn (C4N tn L) 3 3 13 5) by lia.
    exact Hr5_4. }
  assert (Hr13_1 : lget_regN (lp_reg (A1N tn L)) 13 = 1%N).
  { unfold A1N.
    rewrite (lp_execN_add_regN_neq tn (C4N tn L) 3 3 13 13) by lia.
    exact Hr13_4. }
  assert (Hlen1 : List.length (lp_reg (A1N tn L)) = 16)
    by exact (minv_len Hminv1).
  (* step 2: ADD 4,4,13 *)
  destruct (main_safe_stepN tn (A1N tn L) 23 (pADD 4 4 13) Hpc1 ltac:(lia)
    Hminv1 dec23N
    (LPInstrSideN_add_local tn (A1N tn L) 4 4 13 ltac:(lia) ltac:(lia)
      ltac:(lia) ltac:(lia) ltac:(rewrite Hr4_1, Hr13_1;
        change (N.to_nat (N.of_nat (1576 + k)) + N.to_nat 1%N < 2 ^ 32);
        rewrite Nat2N.id; change (1576 + k + 1 < 2 ^ 32);
        apply sum1576_succ_lt_two32; exact Hk)))
    as [Hrun2 Hsafe2].
  destruct (main_inv_ADD tn (A1N tn L) 4 4 13 ltac:(lia) ltac:(lia) Hminv1)
    as [Hmem2 Hminv2].
  assert (Hpc2 : lp_pc (A2N tn L) = 24).
  { unfold A2N. rewrite lp_execN_add_pc, Hpc1. reflexivity. }
  assert (Hr4_2 : lget_regN (lp_reg (A2N tn L)) 4 =
      N.of_nat (1576 + (k + 1))).
  { unfold A2N.
    rewrite (lp_execN_add_regN_eq tn (A1N tn L) 4 4 13)
      by (rewrite Hlen1; lia).
    rewrite Hr4_1, Hr13_1.
    rewrite (mod32N_succ_one (1576 + k)) by exact (sum1576_succ_lt_two32 k Hk).
    replace (1576 + k + 1) with (1576 + (k + 1)) by lia.
    reflexivity. }
  assert (Hr3_2 : lget_regN (lp_reg (A2N tn L)) 3 =
      N.of_nat (4224 + (k + 1))).
  { unfold A2N.
    rewrite (lp_execN_add_regN_neq tn (A1N tn L) 4 4 13 3) by lia.
    exact Hr3_1. }
  assert (Hr5_2 : lget_regN (lp_reg (A2N tn L)) 5 =
      N.of_nat (73 - k)).
  { unfold A2N.
    rewrite (lp_execN_add_regN_neq tn (A1N tn L) 4 4 13 5) by lia.
    exact Hr5_1. }
  assert (Hr13_2 : lget_regN (lp_reg (A2N tn L)) 13 = 1%N).
  { unfold A2N.
    rewrite (lp_execN_add_regN_neq tn (A1N tn L) 4 4 13 13) by lia.
    exact Hr13_1. }
  assert (Hlen2 : List.length (lp_reg (A2N tn L)) = 16)
    by exact (minv_len Hminv2).
  (* step 3: SUB 5,5,13 *)
  destruct (main_safe_stepN tn (A2N tn L) 24 (pSUB 5 5 13) Hpc2 ltac:(lia)
    Hminv2 dec24N
    (LPInstrSideN_sub_local tn (A2N tn L) 5 5 13 ltac:(lia) ltac:(lia)
      ltac:(lia) ltac:(lia)
      ltac:(rewrite Hr13_2, Hr5_2;
        change (N.to_nat 1%N <= N.to_nat (N.of_nat (73 - k)));
        rewrite Nat2N.id; change (1 <= 73 - k); lia)))
    as [Hrun3 Hsafe3].
  destruct (main_inv_SUB tn (A2N tn L) 5 5 13 ltac:(lia) ltac:(lia) Hminv2)
    as [Hmem3 Hminv3].
  assert (Hpc3 : lp_pc (A3N tn L) = 25).
  { unfold A3N. rewrite lp_execN_sub_pc, Hpc2. reflexivity. }
  assert (Hsubpred : sub32N (N.of_nat (73 - k)) 1%N =
      N.of_nat (73 - k - 1)).
  { apply sub32N_pred.
    - lia.
    - exact (counter_succ_lt_two32 k ltac:(lia)). }
  assert (Hr5_3 : lget_regN (lp_reg (A3N tn L)) 5 =
      N.of_nat (73 - (k + 1))).
  { unfold A3N.
    rewrite (lp_execN_sub_regN_eq tn (A2N tn L) 5 5 13)
      by (rewrite Hlen2; lia).
    rewrite Hr5_2, Hr13_2, Hsubpred.
    replace (73 - k - 1) with (73 - (k + 1)) by lia.
    reflexivity. }
  assert (HkA3 : lp_k (A3N tn L) =
      pack_k (N.eqb (N.of_nat (73 - (k + 1))) 0%N)
             (N.ltb (N.of_nat (73 - k)) 1%N)).
  { unfold A3N. rewrite lp_execN_sub_k.
    rewrite Hr5_2, Hr13_2, Hsubpred.
    replace (73 - k - 1) with (73 - (k + 1)) by lia.
    reflexivity. }
  assert (Hr3_3 : lget_regN (lp_reg (A3N tn L)) 3 =
      N.of_nat (4224 + (k + 1))).
  { unfold A3N.
    rewrite (lp_execN_sub_regN_neq tn (A2N tn L) 5 5 13 3) by lia.
    exact Hr3_2. }
  assert (Hr4_3 : lget_regN (lp_reg (A3N tn L)) 4 =
      N.of_nat (1576 + (k + 1))).
  { unfold A3N.
    rewrite (lp_execN_sub_regN_neq tn (A2N tn L) 5 5 13 4) by lia.
    exact Hr4_2. }
  assert (Hr0_3 : lget_regN (lp_reg (A3N tn L)) 0 = 0%N).
  { rewrite (A3N_regN_other_from_C4 tn L 0) by lia.
    rewrite (C4N_regN_other tn L 0) by lia.
    exact (cinv_r0 Hinv). }
  assert (Hr13_3 : lget_regN (lp_reg (A3N tn L)) 13 = 1%N).
  { rewrite (A3N_regN_other_from_C4 tn L 13) by lia.
    rewrite (C4N_regN_other tn L 13) by lia.
    exact (cinv_r13 Hinv). }
  assert (Hlen3 : List.length (lp_reg (A3N tn L)) = 16)
    by exact (minv_len Hminv3).
  assert (Hmem3Y : lp_mem (A3N tn L) = lp_mem Y).
  { unfold A3N. rewrite Hmem3. unfold A2N. rewrite Hmem2.
    unfold A1N. rewrite Hmem1. rewrite HmemC4. reflexivity. }
  assert (Hcode3 : CodeOKmN tn (lp_mem (A3N tn L))).
  { intros pc Hlt. rewrite Hmem3Y, <- (cinv_mem Hinv).
    exact (cinv_code Hinv pc Hlt). }
  assert (Hwf3 : MemP_wfN tn (lp_mem (A3N tn L))).
  { rewrite Hmem3Y, <- (cinv_mem Hinv). exact (cinv_wf Hinv). }
  assert (Hhalt3 : lp_halted (A3N tn L) = false).
  { exact (minv_halted Hminv3). }
  assert (Hrun12 : lp_runN tn 2 (C4N tn L) = A2N tn L).
  { change (lp_runN tn (1 + 1) (C4N tn L) = A2N tn L).
    exact (lp_runN_append_eq tn 1 1 (C4N tn L) (A1N tn L) (A2N tn L)
      Hrun1 (minv_halted Hminv1) Hrun2). }
  assert (HrunAll : lp_runN tn 3 (C4N tn L) = A3N tn L).
  { change (lp_runN tn (2 + 1) (C4N tn L) = A3N tn L).
    exact (lp_runN_append_eq tn 2 1 (C4N tn L) (A2N tn L) (A3N tn L)
      Hrun12 (minv_halted Hminv2) Hrun3). }
  assert (Hsafe12 : lp_run_safeN tn 2 (C4N tn L) fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 1 1 (C4N tn L) (A1N tn L)
      fixture_prog_full Hrun1 Hsafe1 Hsafe2). }
  assert (HsafeAll : lp_run_safeN tn 3 (C4N tn L) fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 2 1 (C4N tn L) (A2N tn L)
      fixture_prog_full Hrun12 Hsafe12 Hsafe3). }
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact Hpc3|].
  split; [exact Hhalt3|].
  split; [exact Hmem3Y|].
  split; [exact Hcode3|].
  split; [exact Hwf3|].
  split; [exact Hlen3|].
  split; [exact Hr3_3|].
  split; [exact Hr4_3|].
  split; [exact Hr5_3|].
  split; [exact Hr0_3|].
  split; [exact Hr13_3|].
  split; [exact HkA3|exact Hminv3].
Qed.

Lemma main_arith_iterN :
  forall tn Y k L,
    k < 72 ->
    CellInvN tn Y k L ->
    lp_pc (C4N tn L) = 22 ->
    lp_k (C4N tn L) = 2 ->
    MainInvN tn (C4N tn L) ->
    exists Z,
      lp_runN tn 4 (C4N tn L) = Z /\
      lp_run_safeN tn 4 (C4N tn L) fixture_prog_full /\
      CellInvN tn Y (k + 1) Z.
Proof.
  intros tn Y k L Hk72 Hinv Hpc4 Hk4 Hminv4.
  destruct (cell_arith_baseN tn Y k L ltac:(lia) Hinv Hpc4 Hk4 Hminv4)
    as (Hrun3 & Hsafe3 & Hpc3 & Hhalt3 & Hmem3 & Hcode3 & Hwf3 & Hlen3 &
        Hr3 & Hr4 & Hr5 & Hr0 & Hr13 & HkA3 & Hminv3).
  assert (Hltbf : N.ltb (N.of_nat (73 - k)) 1%N = false).
  { apply N_ltb_nat_one_false_local. lia. }
  assert (Heqbf : N.eqb (N.of_nat (73 - (k + 1))) 0%N = false).
  { apply N_eqb_nat_zero_false_local. lia. }
  assert (Hflag0 : lp_k (A3N tn L) = 0).
  { rewrite HkA3, Heqbf, Hltbf. vm_compute. reflexivity. }
  destruct (main_safe_stepN tn (A3N tn L) 25 (pJMP pNE 18) Hpc3 ltac:(lia)
    Hminv3 dec25N
    (LPInstrSideN_jmp tn (A3N tn L) pNE 18 ltac:(rewrite Hflag0; discriminate)))
    as [Hrun4 Hsafe4].
  assert (HpcA : lp_pc (A4N tn L) = 18).
  { unfold A4N. rewrite lp_execN_jmp_pc, Hflag0, Hpc3.
    replace (pred_nat pNE) with 3 by reflexivity.
    vm_compute. reflexivity. }
  assert (HhaltA : lp_halted (A4N tn L) = false).
  { unfold A4N. rewrite lp_execN_jmp_halted. exact Hhalt3. }
  assert (HmemA : lp_mem (A4N tn L) = lp_mem Y).
  { unfold A4N. rewrite literal_lp_memN_pJMP. exact Hmem3. }
  assert (HcodeA : CodeOKmN tn (lp_mem (A4N tn L))).
  { intros pc Hlt. rewrite HmemA, <- (cinv_mem Hinv).
    exact (cinv_code Hinv pc Hlt). }
  assert (HwfA : MemP_wfN tn (lp_mem (A4N tn L))).
  { rewrite HmemA, <- (cinv_mem Hinv). exact (cinv_wf Hinv). }
  assert (HlenA : List.length (lp_reg (A4N tn L)) = 16).
  { unfold A4N. rewrite lp_execN_reg_length. exact Hlen3. }
  assert (Hr3A : lget_regN (lp_reg (A4N tn L)) 3 =
      N.of_nat (4224 + (k + 1))).
  { unfold A4N. rewrite lp_execN_jmp_regN. exact Hr3. }
  assert (Hr4A : lget_regN (lp_reg (A4N tn L)) 4 =
      N.of_nat (1576 + (k + 1))).
  { unfold A4N. rewrite lp_execN_jmp_regN. exact Hr4. }
  assert (Hr5A : lget_regN (lp_reg (A4N tn L)) 5 =
      N.of_nat (73 - (k + 1))).
  { unfold A4N. rewrite lp_execN_jmp_regN. exact Hr5. }
  assert (Hr0A : lget_regN (lp_reg (A4N tn L)) 0 = 0%N).
  { unfold A4N. rewrite lp_execN_jmp_regN. exact Hr0. }
  assert (Hr13A : lget_regN (lp_reg (A4N tn L)) 13 = 1%N).
  { unfold A4N. rewrite lp_execN_jmp_regN. exact Hr13. }
  assert (HrunAll : lp_runN tn 4 (C4N tn L) = A4N tn L).
  { change (lp_runN tn (3 + 1) (C4N tn L) = A4N tn L).
    exact (lp_runN_append_eq tn 3 1 (C4N tn L) (A3N tn L) (A4N tn L)
      Hrun3 Hhalt3 Hrun4). }
  assert (HsafeAll : lp_run_safeN tn 4 (C4N tn L) fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 3 1 (C4N tn L) (A3N tn L)
      fixture_prog_full Hrun3 Hsafe3 Hsafe4). }
  exists (A4N tn L).
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  constructor.
  - exact HpcA.
  - exact HhaltA.
  - exact HmemA.
  - exact Hr3A.
  - exact Hr4A.
  - exact Hr5A.
  - exact Hr0A.
  - exact Hr13A.
  - exact HcodeA.
  - exact HwfA.
  - exact HlenA.
Qed.

Lemma main_arith_lastN :
  forall tn Y L,
    CellInvN tn Y 72 L ->
    lp_pc (C4N tn L) = 22 ->
    lp_k (C4N tn L) = 2 ->
    MainInvN tn (C4N tn L) ->
    exists Z,
      lp_runN tn 4 (C4N tn L) = Z /\
      lp_run_safeN tn 4 (C4N tn L) fixture_prog_full /\
      lp_pc Z = 26 /\
      lp_mem Z = lp_mem Y /\
      MainInvN tn Z.
Proof.
  intros tn Y L Hinv Hpc4 Hk4 Hminv4.
  destruct (cell_arith_baseN tn Y 72 L ltac:(lia) Hinv Hpc4 Hk4 Hminv4)
    as (Hrun3 & Hsafe3 & Hpc3 & Hhalt3 & Hmem3 & Hcode3 & Hwf3 & Hlen3 &
        Hr3 & Hr4 & Hr5 & Hr0 & Hr13 & HkA3 & Hminv3).
  assert (Hflag2 : lp_k (A3N tn L) = 2).
  { rewrite HkA3.
    replace (73 - (72 + 1)) with 0 by lia.
    replace (73 - 72) with 1 by lia.
    vm_compute. reflexivity. }
  destruct (main_safe_stepN tn (A3N tn L) 25 (pJMP pNE 18) Hpc3 ltac:(lia)
    Hminv3 dec25N
    (LPInstrSideN_jmp tn (A3N tn L) pNE 18 ltac:(rewrite Hflag2; discriminate)))
    as [Hrun4 Hsafe4].
  assert (HpcA : lp_pc (A4N tn L) = 26).
  { unfold A4N. rewrite lp_execN_jmp_pc, Hflag2, Hpc3.
    replace (pred_nat pNE) with 3 by reflexivity.
    vm_compute. reflexivity. }
  destruct (main_inv_JMP tn (A3N tn L) pNE 18 Hminv3) as [HmemA HminvA].
  assert (HmemAY : lp_mem (A4N tn L) = lp_mem Y).
  { unfold A4N. rewrite HmemA. exact Hmem3. }
  assert (HrunAll : lp_runN tn 4 (C4N tn L) = A4N tn L).
  { change (lp_runN tn (3 + 1) (C4N tn L) = A4N tn L).
    exact (lp_runN_append_eq tn 3 1 (C4N tn L) (A3N tn L) (A4N tn L)
      Hrun3 Hhalt3 Hrun4). }
  assert (HsafeAll : lp_run_safeN tn 4 (C4N tn L) fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 3 1 (C4N tn L) (A3N tn L)
      fixture_prog_full Hrun3 Hsafe3 Hsafe4). }
  exists (A4N tn L).
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact HpcA|].
  split; [exact HmemAY|exact HminvA].
Qed.

Lemma cell_loop_until72N :
  forall tn Y n k L,
    k + n = 72 ->
    CellInvN tn Y k L ->
    exists kf Z,
      lp_runN tn kf L = Z /\
      lp_run_safeN tn kf L fixture_prog_full /\
      ((lp_pc Z = 96 /\ lp_mem Z = lp_mem Y /\ MainInvN tn Z) \/
       CellInvN tn Y 72 Z).
Proof.
  intros tn Y n.
  induction n as [|n IH]; intros k L Hkn Hinv.
  - assert (Hk : k = 72) by lia. subst k.
    exists 0, L.
    split; [reflexivity|].
    split; [cbn; exact I|].
    right. exact Hinv.
  - assert (Hk72 : k < 72) by lia.
    destruct (main_compare_stepN tn Y k L ltac:(lia) Hinv)
      as (HrunC & HsafeC & HpcC & HkC & HmemC & HminvC &
          Hr1C & Hr2C & Hr3C & Hr4C & Hr5C).
    destruct (N.eqb (cell_p1 tn Y k) (cell_p2 tn Y k)) eqn:E.
    + assert (Heq : cell_p1 tn Y k = cell_p2 tn Y k).
      { apply N.eqb_eq. exact E. }
      assert (Hpc22 : lp_pc (C4N tn L) = 22).
      { rewrite HpcC. reflexivity. }
      assert (Hk2 : lp_k (C4N tn L) = 2).
      { rewrite HkC. rewrite <- Heq. rewrite N_ltb_self_false.
        reflexivity. }
      destruct (main_arith_iterN tn Y k L Hk72 Hinv Hpc22 Hk2 HminvC) as [A HrestA].
      destruct HrestA as (HrunA & HsafeA & HinvA).
      assert (Hrun8 : lp_runN tn 8 L = A).
      { change (lp_runN tn (4 + 4) L = A).
        exact (lp_runN_append_eq tn 4 4 L (C4N tn L) A
          HrunC (minv_halted HminvC) HrunA). }
      assert (Hsafe8 : lp_run_safeN tn 8 L fixture_prog_full).
      { exact (lp_run_safeN_append_eq tn 4 4 L (C4N tn L)
          fixture_prog_full HrunC HsafeC HsafeA). }
      assert (Hkn' : k + 1 + n = 72) by lia.
      destruct (IH (k + 1) A Hkn' HinvA) as [kf [Z [Hrun2 [Hsafe2 Hout]]]].
      exists (8 + kf), Z.
      split.
      * exact (lp_runN_append_eq tn 8 kf L A Z
          Hrun8 (minv_halted (cellinv_main_invN tn Y (k + 1) A HinvA)) Hrun2).
      * split.
        -- exact (lp_run_safeN_append_eq tn 8 kf L A fixture_prog_full
             Hrun8 Hsafe8 Hsafe2).
        -- exact Hout.
    + assert (Hpc96 : lp_pc (C4N tn L) = 96).
      { rewrite HpcC. reflexivity. }
      exists 4, (C4N tn L).
      split; [exact HrunC|].
      split; [exact HsafeC|].
      left. split; [exact Hpc96|].
      split; [exact HmemC|exact HminvC].
Qed.

Theorem main_cell_loop_pc7N :
  forall tn Y L,
    CellInvN tn Y 0 L ->
    exists kf Z,
      lp_runN tn kf L = Z /\
      lp_run_safeN tn kf L fixture_prog_full /\
      lp_mem Z = lp_mem Y /\
      MainInvN tn Z /\
      (lp_pc Z = 96 \/ lp_pc Z = 26).
Proof.
  intros tn Y L Hinv0.
  destruct (cell_loop_until72N tn Y 72 0 L ltac:(lia) Hinv0)
    as [k1 [Y1 [Hrun1 [Hsafe1 Hout]]]].
  destruct Hout as [Hleft | Hinv72].
  - destruct Hleft as (Hpc96 & HmemY1 & Hminv1).
    exists k1, Y1.
    split; [exact Hrun1|].
    split; [exact Hsafe1|].
    split; [exact HmemY1|].
    split; [exact Hminv1|].
    left. exact Hpc96.
  - destruct (main_compare_stepN tn Y 72 Y1 ltac:(lia) Hinv72)
      as (HrunC & HsafeC & HpcC & HkC & HmemC & HminvC &
          Hr1C & Hr2C & Hr3C & Hr4C & Hr5C).
    destruct (N.eqb (cell_p1 tn Y 72) (cell_p2 tn Y 72)) eqn:E.
    + assert (Heq : cell_p1 tn Y 72 = cell_p2 tn Y 72).
      { apply N.eqb_eq. exact E. }
      assert (Hpc22 : lp_pc (C4N tn Y1) = 22).
      { rewrite HpcC. reflexivity. }
      assert (Hk2 : lp_k (C4N tn Y1) = 2).
      { rewrite HkC. rewrite <- Heq. rewrite N_ltb_self_false.
        reflexivity. }
      destruct (main_arith_lastN tn Y Y1 Hinv72 Hpc22 Hk2 HminvC) as [Z HrestA].
      destruct HrestA as (HrunA & HsafeA & HpcZ & HmemZ & HminvZ).
      assert (Hrun8 : lp_runN tn 8 Y1 = Z).
      { change (lp_runN tn (4 + 4) Y1 = Z).
        exact (lp_runN_append_eq tn 4 4 Y1 (C4N tn Y1) Z
          HrunC (minv_halted HminvC) HrunA). }
      assert (Hsafe8 : lp_run_safeN tn 8 Y1 fixture_prog_full).
      { exact (lp_run_safeN_append_eq tn 4 4 Y1 (C4N tn Y1)
          fixture_prog_full HrunC HsafeC HsafeA). }
      exists (k1 + 8), Z.
      split.
      * exact (lp_runN_append_eq tn k1 8 L Y1 Z
          Hrun1 (minv_halted (cellinv_main_invN tn Y 72 Y1 Hinv72)) Hrun8).
      * split.
        -- exact (lp_run_safeN_append_eq tn k1 8 L Y1 fixture_prog_full
             Hrun1 Hsafe1 Hsafe8).
        -- split; [exact HmemZ|].
           split; [exact HminvZ|].
           right. exact HpcZ.
    + assert (Hpc96 : lp_pc (C4N tn Y1) = 96).
      { rewrite HpcC. reflexivity. }
      exists (k1 + 4), (C4N tn Y1).
      split.
      * exact (lp_runN_append_eq tn k1 4 L Y1 (C4N tn Y1)
          Hrun1 (minv_halted (cellinv_main_invN tn Y 72 Y1 Hinv72)) HrunC).
      * split.
        -- exact (lp_run_safeN_append_eq tn k1 4 L Y1 fixture_prog_full
             Hrun1 Hsafe1 HsafeC).
        -- split; [exact HmemC|].
           split; [exact HminvC|].
           left. exact Hpc96.
Qed.

Print Assumptions C4N_mem.
Print Assumptions A3N_regN_other_from_C4.
Print Assumptions N_of_nat_pos_neq0N.
Print Assumptions N_eqb_nat_zero_false_local.
Print Assumptions N_ltb_nat_one_false_local.
Print Assumptions N_ltb_self_false.
Print Assumptions pack_k_false_neq3.
Print Assumptions cell_arith_baseN.
Print Assumptions main_arith_iterN.
Print Assumptions main_arith_lastN.
Print Assumptions cell_loop_until72N.
Print Assumptions main_cell_loop_pc7N.

Print Assumptions dec22N.
Print Assumptions dec23N.
Print Assumptions dec24N.
Print Assumptions dec25N.
Print Assumptions sum4224_succ_lt_two32.
Print Assumptions sum1576_succ_lt_two32.
Print Assumptions counter_succ_lt_two32.
