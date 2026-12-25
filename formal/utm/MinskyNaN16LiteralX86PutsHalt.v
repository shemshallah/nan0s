(** * Halting the writes subroutine on small payload words

    The main program's PASS/FAIL paths call the writes loop at pc 84
    with a string pointer.  For a tape-window word whose payload is below
    256, the loop returns within at most two byte iterations: either the
    low byte is zero (immediate return), or the payload is a positive
    value below 256, so the shift by 8 produces zero and the next byte
    test returns.  This module proves the corresponding safe literal
    runs for both cases, plus the three-instruction prefix to pc 87. *)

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
  MinskyNaN16LiteralX86MainExit
  MinskyNaN16Action MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Lemma lp_runN_append_eq :
  forall tn n m L M N,
    lp_runN tn n L = M ->
    lp_halted M = false ->
    lp_runN tn m M = N ->
    lp_runN tn (n + m) L = N.
Proof.
  intros tn n m L M N Hrun Hhalt Hrest.
  rewrite (lp_run_addN tn n m L).
  2: { rewrite Hrun. exact Hhalt. }
  rewrite Hrun, Hrest. reflexivity.
Qed.

Lemma bool_resN_8_local :
  forall a b : N, bool_resN 8 a b = N.land a b.
Proof. intros a b. unfold bool_resN. cbn. reflexivity. Qed.

Lemma land_255_eq_of_lt256 :
  forall v : N, (v < 256)%N -> N.land v 255%N = v.
Proof.
  intros v Hv.
  apply N2Nat.inj.
  rewrite N_land_255_to_nat.
  assert (Hn : N.to_nat v < 256).
  { pose proof (N_lt_to_nat_lt v 256%N Hv) as H.
    vm_compute in H. exact H. }
  rewrite Nat.mod_small by exact Hn.
  reflexivity.
Qed.

Lemma shr32N_lt256_zero :
  forall v : N, (v < 256)%N -> shr32N v 8 = 0%N.
Proof.
  intros v Hv.
  unfold shr32N.
  assert (Hsh : N.shiftr v (N.of_nat 8) = 0%N).
  { rewrite N.shiftr_div_pow2.
    assert (Hpow : (2 ^ N.of_nat 8)%N = 256%N).
    { vm_compute. reflexivity. }
    rewrite Hpow.
    apply N.div_small. exact Hv. }
  rewrite Hsh.
  vm_compute. reflexivity.
Qed.

Lemma pred_passes_ne_cmp :
  forall a b : N,
    pred_passes (pred_nat pNE)
      (pack_k (N.eqb a b) (N.ltb a b)) = negb (N.eqb a b).
Proof.
  intros a b.
  destruct (N.eqb a b) eqn:E.
  - destruct (N.ltb a b) eqn:F.
    + exfalso. apply N.eqb_eq in E. apply N.ltb_lt in F.
      rewrite E in F. exact (N.lt_irrefl _ F).
    + vm_compute. reflexivity.
  - destruct (N.ltb a b) eqn:F; vm_compute; reflexivity.
Qed.

Lemma pred_passes_eq_cmp :
  forall a b : N,
    pred_passes (pred_nat pEQ)
      (pack_k (N.eqb a b) (N.ltb a b)) = N.eqb a b.
Proof.
  intros a b.
  destruct (N.eqb a b) eqn:E.
  - destruct (N.ltb a b) eqn:F.
    + exfalso. apply N.eqb_eq in E. apply N.ltb_lt in F.
      rewrite E in F. exact (N.lt_irrefl _ F).
    + vm_compute. reflexivity.
  - destruct (N.ltb a b) eqn:F; vm_compute; reflexivity.
Qed.

Lemma pack_k_lt4_local :
  forall zf lf : bool, pack_k zf lf < 4.
Proof. intros [] []; cbn; lia. Qed.

Lemma pred_passes_always_lt4_local :
  forall k : nat, k < 4 ->
    pred_passes (pred_nat pALWAYS) k = true.
Proof.
  intros k Hk.
  destruct k as [|[|[|[|k]]]]; try reflexivity; lia.
Qed.

(** ** Projections for the remaining used instructions *)

Lemma lp_execN_bool_pc :
  forall tn L tbl d a b,
    lp_pc (lp_execN tn L (pBOOL tbl d a b)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_execN_bool_halted :
  forall tn L tbl d a b,
    lp_halted (lp_execN tn L (pBOOL tbl d a b)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_bool_mem :
  forall tn L tbl d a b,
    lp_mem (lp_execN tn L (pBOOL tbl d a b)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_execN_bool_k :
  forall tn L tbl d a b,
    lp_k (lp_execN tn L (pBOOL tbl d a b)) =
    pack_k
      (N.eqb (bool_resN tbl (lget_regN (lp_reg L) a)
                                (lget_regN (lp_reg L) b)) 0%N)
      false.
Proof. reflexivity. Qed.

Lemma lp_execN_bool_regN_eq :
  forall tn L tbl d a b,
    d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_execN tn L (pBOOL tbl d a b))) d =
    bool_resN tbl (lget_regN (lp_reg L) a)
                  (lget_regN (lp_reg L) b).
Proof.
  intros tn L tbl d a b Hd.
  unfold lp_execN.
  change (lget_regN (lset_word (lp_reg L) d
    (bool_resN tbl (lget_regN (lp_reg L) a)
                      (lget_regN (lp_reg L) b))) d =
    bool_resN tbl (lget_regN (lp_reg L) a)
                  (lget_regN (lp_reg L) b)).
  rewrite (lget_regN_lset_word_eq (lp_reg L) d) by exact Hd.
  reflexivity.
Qed.

Lemma lp_execN_bool_regN_neq :
  forall tn L tbl d a b i,
    i <> d ->
    lget_regN (lp_reg (lp_execN tn L (pBOOL tbl d a b))) i =
    lget_regN (lp_reg L) i.
Proof.
  intros tn L tbl d a b i Hne.
  unfold lp_execN.
  change (lget_regN (lset_word (lp_reg L) d
    (bool_resN tbl (lget_regN (lp_reg L) a)
                      (lget_regN (lp_reg L) b))) i =
    lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq (lp_reg L) d _ i Hne).
  reflexivity.
Qed.

Lemma lp_execN_shr_halted :
  forall tn L d a imm,
    lp_halted (lp_execN tn L (pSHR d a imm)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_shr_mem :
  forall tn L d a imm,
    lp_mem (lp_execN tn L (pSHR d a imm)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_execN_shr_k :
  forall tn L d a imm,
    lp_k (lp_execN tn L (pSHR d a imm)) =
    pack_k (N.eqb (shr32N (lget_regN (lp_reg L) a) (imm mod 32)) 0%N)
      false.
Proof. reflexivity. Qed.

Lemma lp_execN_shr_regN_eq :
  forall tn L d a imm,
    d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_execN tn L (pSHR d a imm))) d =
    shr32N (lget_regN (lp_reg L) a) (imm mod 32).
Proof.
  intros tn L d a imm Hd.
  unfold lp_execN.
  change (lget_regN (lset_word (lp_reg L) d
    (shr32N (lget_regN (lp_reg L) a) (imm mod 32))) d =
    shr32N (lget_regN (lp_reg L) a) (imm mod 32)).
  rewrite (lget_regN_lset_word_eq (lp_reg L) d) by exact Hd.
  reflexivity.
Qed.

Lemma lp_execN_shr_regN_neq :
  forall tn L d a imm i,
    i <> d ->
    lget_regN (lp_reg (lp_execN tn L (pSHR d a imm))) i =
    lget_regN (lp_reg L) i.
Proof.
  intros tn L d a imm i Hne.
  unfold lp_execN.
  change (lget_regN (lset_word (lp_reg L) d
    (shr32N (lget_regN (lp_reg L) a) (imm mod 32))) i =
    lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq (lp_reg L) d _ i Hne).
  reflexivity.
Qed.

Lemma lp_execN_putc_pc :
  forall tn L d,
    lp_pc (lp_execN tn L (pPUTC d)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_execN_putc_halted :
  forall tn L d,
    lp_halted (lp_execN tn L (pPUTC d)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_putc_mem :
  forall tn L d,
    lp_mem (lp_execN tn L (pPUTC d)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_execN_putc_regN :
  forall tn L d i,
    lget_regN (lp_reg (lp_execN tn L (pPUTC d))) i =
    lget_regN (lp_reg L) i.
Proof. reflexivity. Qed.

Lemma lp_execN_putc_k :
  forall tn L d,
    lp_k (lp_execN tn L (pPUTC d)) = lp_k L.
Proof. reflexivity. Qed.

Lemma lp_execN_retp_pc :
  forall tn L p,
    lp_pc (lp_execN tn L (pRETP p)) =
    (if pred_passes (pred_nat p) (lp_k L)
     then lget_reg (lp_reg L) 15 else S (lp_pc L)).
Proof. reflexivity. Qed.

Lemma lp_execN_retp_halted :
  forall tn L p,
    lp_halted (lp_execN tn L (pRETP p)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_retp_mem :
  forall tn L p,
    lp_mem (lp_execN tn L (pRETP p)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_execN_retp_regN :
  forall tn L p i,
    lget_regN (lp_reg (lp_execN tn L (pRETP p))) i =
    lget_regN (lp_reg L) i.
Proof. reflexivity. Qed.

Lemma lp_execN_retp_k :
  forall tn L p,
    lp_k (lp_execN tn L (pRETP p)) = lp_k L.
Proof. reflexivity. Qed.

Lemma lp_execN_halt_pc :
  forall tn L,
    lp_pc (lp_execN tn L pHALT) = lp_pc L.
Proof. reflexivity. Qed.

Lemma lp_execN_halt_halted :
  forall tn L,
    lp_halted (lp_execN tn L pHALT) = true.
Proof. reflexivity. Qed.

Lemma lp_execN_halt_mem :
  forall tn L,
    lp_mem (lp_execN tn L pHALT) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_execN_halt_regN :
  forall tn L i,
    lget_regN (lp_reg (lp_execN tn L pHALT)) i =
    lget_regN (lp_reg L) i.
Proof. reflexivity. Qed.

Lemma lp_execN_halt_k :
  forall tn L,
    lp_k (lp_execN tn L pHALT) = lp_k L.
Proof. reflexivity. Qed.

(** ** The fixed prefix pc 84 -> 87 *)

Definition puts_after_movi4N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn L (pMOVI 4 255).

Definition puts_after_ld2N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (puts_after_movi4N tn L) (pLD 2 1 0).

Definition puts_after_movi3N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (puts_after_ld2N tn L) (pMOVI 3 4).

Theorem puts_prefixN :
  forall tn L,
    lp_pc L = 84 ->
    lp_halted L = false ->
    List.length (lp_reg L) = 16 ->
    CodeOKmN tn (lp_mem L) ->
    MemP_wfN tn (lp_mem L) ->
    lget_regN (lp_reg L) 0 = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    lp_runN tn 3 L = puts_after_movi3N tn L /\
    lp_run_safeN tn 3 L fixture_prog_full /\
    lp_pc (puts_after_movi3N tn L) = 87 /\
    lp_halted (puts_after_movi3N tn L) = false /\
    lp_mem (puts_after_movi3N tn L) = lp_mem L /\
    List.length (lp_reg (puts_after_movi3N tn L)) = 16 /\
    CodeOKmN tn (lp_mem (puts_after_movi3N tn L)) /\
    MemP_wfN tn (lp_mem (puts_after_movi3N tn L)) /\
    lget_regN (lp_reg (puts_after_movi3N tn L)) 0 = 0%N /\
    lget_regN (lp_reg (puts_after_movi3N tn L)) 13 = 1%N /\
    lget_regN (lp_reg (puts_after_movi3N tn L)) 4 = 255%N /\
    lget_regN (lp_reg (puts_after_movi3N tn L)) 3 = N.of_nat 4 /\
    lget_regN (lp_reg (puts_after_movi3N tn L)) 2 =
      word_payload (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) 1)) /\
    lget_regN (lp_reg (puts_after_movi3N tn L)) 15 =
      lget_regN (lp_reg L) 15.
Proof.
  intros tn L Hpc Hhalt Hlen Hcode Hwf Hr0 Hr13.
  set (P1 := puts_after_movi4N tn L).
  set (P2 := puts_after_ld2N tn L).
  set (P3 := puts_after_movi3N tn L).
  assert (Hstep1 : lp_stepN tn L = P1).
  { unfold P1, puts_after_movi4N.
    exact (lp_step_decodeN tn L 84 (pMOVI 4 255)
      Hpc ltac:(lia) Hcode ltac:(vm_compute; reflexivity)). }
  assert (Hrun1 : lp_runN tn 1 L = P1).
  { rewrite (lp_runN_one tn L Hhalt). exact Hstep1. }
  assert (Hsafe1 : lp_run_safeN tn 1 L fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt.
    - rewrite Hpc. rewrite (Hcode 84 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc. vm_compute. reflexivity.
    - apply LPInstrSideN_movi; [lia|lia|].
      apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  assert (Hpc1 : lp_pc P1 = 85).
  { unfold P1, puts_after_movi4N. rewrite lp_execN_movi_pc, Hpc. reflexivity. }
  assert (Hhalt1 : lp_halted P1 = false).
  { unfold P1, puts_after_movi4N. rewrite lp_execN_movi_halted. exact Hhalt. }
  assert (Hmem1 : lp_mem P1 = lp_mem L).
  { unfold P1, puts_after_movi4N. apply literal_lp_memN_pMOVI. }
  assert (Hlen1 : List.length (lp_reg P1) = 16).
  { unfold P1, puts_after_movi4N. rewrite lp_execN_reg_length. exact Hlen. }
  assert (Hcode1 : CodeOKmN tn (lp_mem P1)).
  { intros pc Hlt. rewrite Hmem1. exact (Hcode pc Hlt). }
  assert (Hwf1 : MemP_wfN tn (lp_mem P1)).
  { rewrite Hmem1. exact Hwf. }
  assert (Hr0_1 : lget_regN (lp_reg P1) 0 = 0%N).
  { unfold P1, puts_after_movi4N.
    rewrite (lp_execN_movi_regN_neq tn L 4 255 0) by lia.
    exact Hr0. }
  assert (Hr13_1 : lget_regN (lp_reg P1) 13 = 1%N).
  { unfold P1, puts_after_movi4N.
    rewrite (lp_execN_movi_regN_neq tn L 4 255 13) by lia.
    exact Hr13. }
  assert (Hr4_1 : lget_regN (lp_reg P1) 4 = 255%N).
  { unfold P1, puts_after_movi4N.
    change (lget_regN (lp_reg (lp_execN tn L (pMOVI 4 255))) 4 = 255%N).
    rewrite (lp_execN_movi_regN_eq tn L 4 255) by (rewrite Hlen; lia).
    reflexivity. }
  assert (Hr15_1 : lget_regN (lp_reg P1) 15 = lget_regN (lp_reg L) 15).
  { unfold P1, puts_after_movi4N.
    rewrite (lp_execN_movi_regN_neq tn L 4 255 15) by lia.
    reflexivity. }

  assert (Hstep2 : lp_stepN tn P1 = P2).
  { unfold P2, puts_after_ld2N. fold P1.
    exact (lp_step_decodeN tn P1 85 (pLD 2 1 0)
      Hpc1 ltac:(lia) Hcode1 ltac:(vm_compute; reflexivity)). }
  assert (Hrun2 : lp_runN tn 1 P1 = P2).
  { rewrite (lp_runN_one tn P1 Hhalt1). exact Hstep2. }
  assert (Hsafe2 : lp_run_safeN tn 1 P1 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt1.
    - rewrite Hpc1. rewrite (Hcode1 85 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc1. vm_compute. reflexivity.
    - apply LPInstrSideN_ld; lia. }
  assert (Hpc2 : lp_pc P2 = 86).
  { unfold P2, puts_after_ld2N. fold P1. rewrite lp_execN_ld_pc, Hpc1. reflexivity. }
  assert (Hhalt2 : lp_halted P2 = false).
  { unfold P2, puts_after_ld2N. fold P1. rewrite lp_execN_ld_halted. exact Hhalt1. }
  assert (Hmem2 : lp_mem P2 = lp_mem L).
  { unfold P2, puts_after_ld2N. fold P1. rewrite literal_lp_memN_pLD.
    exact Hmem1. }
  assert (Hlen2 : List.length (lp_reg P2) = 16).
  { unfold P2, puts_after_ld2N. fold P1. rewrite lp_execN_reg_length.
    exact Hlen1. }
  assert (Hcode2 : CodeOKmN tn (lp_mem P2)).
  { intros pc Hlt. rewrite Hmem2. exact (Hcode pc Hlt). }
  assert (Hwf2 : MemP_wfN tn (lp_mem P2)).
  { rewrite Hmem2. exact Hwf. }
  assert (Hr0_2 : lget_regN (lp_reg P2) 0 = 0%N).
  { unfold P2, puts_after_ld2N. fold P1.
    rewrite (lp_execN_ld_regN_neq tn P1 2 1 0 0) by lia.
    exact Hr0_1. }
  assert (Hr13_2 : lget_regN (lp_reg P2) 13 = 1%N).
  { unfold P2, puts_after_ld2N. fold P1.
    rewrite (lp_execN_ld_regN_neq tn P1 2 1 0 13) by lia.
    exact Hr13_1. }
  assert (Hr4_2 : lget_regN (lp_reg P2) 4 = 255%N).
  { unfold P2, puts_after_ld2N. fold P1.
    rewrite (lp_execN_ld_regN_neq tn P1 2 1 0 4) by lia.
    exact Hr4_1. }
  assert (Hr1_1 : lget_reg (lp_reg P1) 1 = lget_reg (lp_reg L) 1).
  { unfold P1, puts_after_movi4N, lget_reg.
    rewrite (lp_execN_movi_regN_neq tn L 4 255 1) by lia.
    reflexivity. }
  assert (Hr2_2 : lget_regN (lp_reg P2) 2 =
      word_payload (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) 1))).
  { unfold P2, puts_after_ld2N. fold P1.
    rewrite (lp_execN_ld_regN_eq tn P1 2 1 0) by (rewrite Hlen1; lia).
    rewrite Hr1_1, Hmem1.
    replace (lget_reg (lp_reg L) 1 + 0) with (lget_reg (lp_reg L) 1)
      by lia.
    reflexivity. }
  assert (Hr15_2 : lget_regN (lp_reg P2) 15 = lget_regN (lp_reg L) 15).
  { unfold P2, puts_after_ld2N. fold P1.
    rewrite (lp_execN_ld_regN_neq tn P1 2 1 0 15) by lia.
    exact Hr15_1. }

  assert (Hstep3 : lp_stepN tn P2 = P3).
  { unfold P3, puts_after_movi3N. fold P2.
    exact (lp_step_decodeN tn P2 86 (pMOVI 3 4)
      Hpc2 ltac:(lia) Hcode2 ltac:(vm_compute; reflexivity)). }
  assert (Hrun3 : lp_runN tn 1 P2 = P3).
  { rewrite (lp_runN_one tn P2 Hhalt2). exact Hstep3. }
  assert (Hsafe3 : lp_run_safeN tn 1 P2 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt2.
    - rewrite Hpc2. rewrite (Hcode2 86 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc2. vm_compute. reflexivity.
    - apply LPInstrSideN_movi; [lia|lia|].
      apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  assert (Hpc3 : lp_pc P3 = 87).
  { unfold P3, puts_after_movi3N. fold P2. rewrite lp_execN_movi_pc, Hpc2. reflexivity. }
  assert (Hhalt3 : lp_halted P3 = false).
  { unfold P3, puts_after_movi3N. fold P2. rewrite lp_execN_movi_halted. exact Hhalt2. }
  assert (Hmem3 : lp_mem P3 = lp_mem L).
  { unfold P3, puts_after_movi3N. fold P2. rewrite literal_lp_memN_pMOVI.
    exact Hmem2. }
  assert (Hlen3 : List.length (lp_reg P3) = 16).
  { unfold P3, puts_after_movi3N. fold P2. rewrite lp_execN_reg_length.
    exact Hlen2. }
  assert (Hcode3 : CodeOKmN tn (lp_mem P3)).
  { intros pc Hlt. rewrite Hmem3. exact (Hcode pc Hlt). }
  assert (Hwf3 : MemP_wfN tn (lp_mem P3)).
  { rewrite Hmem3. exact Hwf. }
  assert (Hr0_3 : lget_regN (lp_reg P3) 0 = 0%N).
  { unfold P3, puts_after_movi3N. fold P2.
    rewrite (lp_execN_movi_regN_neq tn P2 3 4 0) by lia.
    exact Hr0_2. }
  assert (Hr13_3 : lget_regN (lp_reg P3) 13 = 1%N).
  { unfold P3, puts_after_movi3N. fold P2.
    rewrite (lp_execN_movi_regN_neq tn P2 3 4 13) by lia.
    exact Hr13_2. }
  assert (Hr4_3 : lget_regN (lp_reg P3) 4 = 255%N).
  { unfold P3, puts_after_movi3N. fold P2.
    rewrite (lp_execN_movi_regN_neq tn P2 3 4 4) by lia.
    exact Hr4_2. }
  assert (Hr3_3 : lget_regN (lp_reg P3) 3 = N.of_nat 4).
  { unfold P3, puts_after_movi3N. fold P2.
    apply (lp_execN_movi_regN_eq tn P2 3 4).
    rewrite Hlen2. lia. }
  assert (Hr2_3 : lget_regN (lp_reg P3) 2 =
      word_payload (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) 1))).
  { unfold P3, puts_after_movi3N. fold P2.
    rewrite (lp_execN_movi_regN_neq tn P2 3 4 2) by lia.
    exact Hr2_2. }
  assert (Hr15_3 : lget_regN (lp_reg P3) 15 = lget_regN (lp_reg L) 15).
  { unfold P3, puts_after_movi3N. fold P2.
    rewrite (lp_execN_movi_regN_neq tn P2 3 4 15) by lia.
    exact Hr15_2. }
  assert (Hrun12 : lp_runN tn 2 L = P2).
  { change (lp_runN tn (1 + 1) L = P2).
    apply (lp_runN_append_eq tn 1 1 L P1 P2 Hrun1 Hhalt1 Hrun2). }
  assert (HrunAll : lp_runN tn 3 L = P3).
  { change (lp_runN tn (2 + 1) L = P3).
    apply (lp_runN_append_eq tn 2 1 L P2 P3).
    - exact Hrun12.
    - exact Hhalt2.
    - exact Hrun3. }
  assert (Hsafe12 : lp_run_safeN tn (1 + 1) L fixture_prog_full).
  { eapply lp_run_safe_appendN with (a := 1) (b := 1).
    - exact Hsafe1.
    - rewrite Hrun1. exact Hsafe2. }
  assert (HsafeAll : lp_run_safeN tn 3 L fixture_prog_full).
  { change (lp_run_safeN tn (2 + 1) L fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 2) (b := 1).
    - exact Hsafe12.
    - rewrite Hrun12. exact Hsafe3. }
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact Hpc3|].
  split; [exact Hhalt3|].
  split; [exact Hmem3|].
  split; [exact Hlen3|].
  split; [exact Hcode3|].
  split; [exact Hwf3|].
  split; [exact Hr0_3|].
  split; [exact Hr13_3|].
  split; [exact Hr4_3|].
  split; [exact Hr3_3|].
  split; [exact Hr2_3|exact Hr15_3].
Qed.

Ltac split_and := repeat match goal with |- _ /\ _ => split end.

Lemma N_eqb_zero_false_of_neq :
  forall v : N, v <> 0%N -> N.eqb v 0%N = false.
Proof.
  intros v Hv. apply N.eqb_neq. exact Hv.
Qed.

Theorem puts_zero_returnN :
  forall tn L,
    lp_pc L = 87 ->
    lp_halted L = false ->
    List.length (lp_reg L) = 16 ->
    CodeOKmN tn (lp_mem L) ->
    MemP_wfN tn (lp_mem L) ->
    lget_regN (lp_reg L) 0 = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    lget_regN (lp_reg L) 2 = 0%N ->
    lget_regN (lp_reg L) 4 = 255%N ->
    exists Y,
      lp_runN tn 3 L = Y /\
      lp_run_safeN tn 3 L fixture_prog_full /\
      lp_pc Y = lget_reg (lp_reg L) 15 /\
      lp_halted Y = false /\
      lp_mem Y = lp_mem L /\
      List.length (lp_reg Y) = 16 /\
      CodeOKmN tn (lp_mem Y) /\
      MemP_wfN tn (lp_mem Y) /\
      lget_regN (lp_reg Y) 0 = 0%N /\
      lget_regN (lp_reg Y) 13 = 1%N /\
      lget_regN (lp_reg Y) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros tn L Hpc Hhalt Hlen Hcode Hwf Hr0 Hr13 Hr2 Hr4.
  set (B1 := lp_execN tn L (pBOOL 8 5 2 4)).
  set (B2 := lp_execN tn B1 (pCMP 5 0)).
  set (Y := lp_execN tn B2 (pRETP pEQ)).
  assert (Hstep1 : lp_stepN tn L = B1).
  { unfold B1.
    exact (lp_step_decodeN tn L 87 (pBOOL 8 5 2 4)
      Hpc ltac:(lia) Hcode ltac:(vm_compute; reflexivity)). }
  assert (Hrun1 : lp_runN tn 1 L = B1).
  { rewrite (lp_runN_one tn L Hhalt). exact Hstep1. }
  assert (Hsafe1 : lp_run_safeN tn 1 L fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt.
    - rewrite Hpc. rewrite (Hcode 87 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc. vm_compute. reflexivity.
    - unfold LPInstrSideN. split_and; try lia; try reflexivity; exact Hr4. }
  assert (Hpc1 : lp_pc B1 = 88).
  { unfold B1. rewrite lp_execN_bool_pc, Hpc. reflexivity. }
  assert (Hhalt1 : lp_halted B1 = false).
  { unfold B1. rewrite lp_execN_bool_halted. exact Hhalt. }
  assert (Hmem1 : lp_mem B1 = lp_mem L).
  { unfold B1. apply lp_execN_bool_mem. }
  assert (Hlen1 : List.length (lp_reg B1) = 16).
  { unfold B1. rewrite lp_execN_reg_length. exact Hlen. }
  assert (Hcode1 : CodeOKmN tn (lp_mem B1)).
  { intros pc Hlt. rewrite Hmem1. exact (Hcode pc Hlt). }
  assert (Hwf1 : MemP_wfN tn (lp_mem B1)).
  { rewrite Hmem1. exact Hwf. }
  assert (Hr0_1 : lget_regN (lp_reg B1) 0 = 0%N).
  { unfold B1.
    rewrite (lp_execN_bool_regN_neq tn L 8 5 2 4 0) by lia.
    exact Hr0. }
  assert (Hr13_1 : lget_regN (lp_reg B1) 13 = 1%N).
  { unfold B1.
    rewrite (lp_execN_bool_regN_neq tn L 8 5 2 4 13) by lia.
    exact Hr13. }
  assert (Hr5_1 : lget_regN (lp_reg B1) 5 = 0%N).
  { unfold B1.
    rewrite (lp_execN_bool_regN_eq tn L 8 5 2 4)
      by (rewrite Hlen; lia).
    rewrite Hr2, Hr4, bool_resN_8_local.
    vm_compute. reflexivity. }
  assert (Hk1 : lp_k B1 = 2).
  { unfold B1. rewrite lp_execN_bool_k.
    rewrite Hr2, Hr4, bool_resN_8_local.
    vm_compute. reflexivity. }
  assert (Hr15_1 : lget_regN (lp_reg B1) 15 = lget_regN (lp_reg L) 15).
  { unfold B1.
    rewrite (lp_execN_bool_regN_neq tn L 8 5 2 4 15) by lia.
    reflexivity. }

  assert (Hstep2 : lp_stepN tn B1 = B2).
  { unfold B2.
    exact (lp_step_decodeN tn B1 88 (pCMP 5 0)
      Hpc1 ltac:(lia) Hcode1 ltac:(vm_compute; reflexivity)). }
  assert (Hrun2 : lp_runN tn 1 B1 = B2).
  { rewrite (lp_runN_one tn B1 Hhalt1). exact Hstep2. }
  assert (Hsafe2 : lp_run_safeN tn 1 B1 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt1.
    - rewrite Hpc1. rewrite (Hcode1 88 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc1. vm_compute. reflexivity.
    - apply LPInstrSideN_cmp; lia. }
  assert (Hpc2 : lp_pc B2 = 89).
  { unfold B2. rewrite lp_execN_cmp_pc, Hpc1. reflexivity. }
  assert (Hhalt2 : lp_halted B2 = false).
  { unfold B2. rewrite lp_execN_cmp_halted. exact Hhalt1. }
  assert (Hmem2 : lp_mem B2 = lp_mem L).
  { unfold B2. rewrite literal_lp_memN_pCMP. exact Hmem1. }
  assert (Hlen2 : List.length (lp_reg B2) = 16).
  { unfold B2. rewrite lp_execN_reg_length. exact Hlen1. }
  assert (Hcode2 : CodeOKmN tn (lp_mem B2)).
  { intros pc Hlt. rewrite Hmem2. exact (Hcode pc Hlt). }
  assert (Hwf2 : MemP_wfN tn (lp_mem B2)).
  { rewrite Hmem2. exact Hwf. }
  assert (Hr0_2 : lget_regN (lp_reg B2) 0 = 0%N).
  { unfold B2. rewrite lp_execN_cmp_regN. exact Hr0_1. }
  assert (Hr13_2 : lget_regN (lp_reg B2) 13 = 1%N).
  { unfold B2. rewrite lp_execN_cmp_regN. exact Hr13_1. }
  assert (Hr15_2 : lget_regN (lp_reg B2) 15 = lget_regN (lp_reg L) 15).
  { unfold B2. rewrite lp_execN_cmp_regN. exact Hr15_1. }
  assert (Hk2 : lp_k B2 = 2).
  { unfold B2. rewrite lp_execN_cmp_k.
    rewrite Hr5_1, Hr0_1.
    vm_compute. reflexivity. }

  assert (Hpred2 : pred_passes (pred_nat pEQ) (lp_k B2) = true).
  { rewrite Hk2. vm_compute. reflexivity. }
  assert (Hstep3 : lp_stepN tn B2 = Y).
  { unfold Y.
    exact (lp_step_decodeN tn B2 89 (pRETP pEQ)
      Hpc2 ltac:(lia) Hcode2 ltac:(vm_compute; reflexivity)). }
  assert (Hrun3 : lp_runN tn 1 B2 = Y).
  { rewrite (lp_runN_one tn B2 Hhalt2). exact Hstep3. }
  assert (Hsafe3 : lp_run_safeN tn 1 B2 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt2.
    - rewrite Hpc2. rewrite (Hcode2 89 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc2. vm_compute. reflexivity.
    - change (lp_k B2 <> 3). rewrite Hk2. discriminate. }
  assert (Hpc3 : lp_pc Y = lget_reg (lp_reg L) 15).
  { unfold Y. rewrite lp_execN_retp_pc, Hpred2.
    change (lget_reg (lp_reg B2) 15 = lget_reg (lp_reg L) 15).
    unfold lget_reg. rewrite Hr15_2. reflexivity. }
  assert (Hhalt3 : lp_halted Y = false).
  { unfold Y. rewrite lp_execN_retp_halted. exact Hhalt2. }
  assert (Hmem3 : lp_mem Y = lp_mem L).
  { unfold Y. rewrite lp_execN_retp_mem. exact Hmem2. }
  assert (Hlen3 : List.length (lp_reg Y) = 16).
  { unfold Y. rewrite lp_execN_reg_length. exact Hlen2. }
  assert (Hcode3 : CodeOKmN tn (lp_mem Y)).
  { intros pc Hlt. rewrite Hmem3. exact (Hcode pc Hlt). }
  assert (Hwf3 : MemP_wfN tn (lp_mem Y)).
  { rewrite Hmem3. exact Hwf. }
  assert (Hr0_3 : lget_regN (lp_reg Y) 0 = 0%N).
  { unfold Y. rewrite lp_execN_retp_regN. exact Hr0_2. }
  assert (Hr13_3 : lget_regN (lp_reg Y) 13 = 1%N).
  { unfold Y. rewrite lp_execN_retp_regN. exact Hr13_2. }
  assert (Hr15_3 : lget_regN (lp_reg Y) 15 = lget_regN (lp_reg L) 15).
  { unfold Y. rewrite lp_execN_retp_regN. exact Hr15_2. }
  assert (Hrun12 : lp_runN tn 2 L = B2).
  { change (lp_runN tn (1 + 1) L = B2).
    apply (lp_runN_append_eq tn 1 1 L B1 B2 Hrun1 Hhalt1 Hrun2). }
  assert (HrunAll : lp_runN tn 3 L = Y).
  { change (lp_runN tn (2 + 1) L = Y).
    apply (lp_runN_append_eq tn 2 1 L B2 Y).
    - exact Hrun12.
    - exact Hhalt2.
    - exact Hrun3. }
  assert (Hsafe12 : lp_run_safeN tn (1 + 1) L fixture_prog_full).
  { eapply lp_run_safe_appendN with (a := 1) (b := 1).
    - exact Hsafe1.
    - rewrite Hrun1. exact Hsafe2. }
  assert (HsafeAll : lp_run_safeN tn 3 L fixture_prog_full).
  { change (lp_run_safeN tn (2 + 1) L fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 2) (b := 1).
    - exact Hsafe12.
    - rewrite Hrun12. exact Hsafe3. }
  exists Y.
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact Hpc3|].
  split; [exact Hhalt3|].
  split; [exact Hmem3|].
  split; [exact Hlen3|].
  split; [exact Hcode3|].
  split; [exact Hwf3|].
  split; [exact Hr0_3|].
  split; [exact Hr13_3|exact Hr15_3].
Qed.

Lemma lp_execN_shr_pc :
  forall tn L d a imm,
    lp_pc (lp_execN tn L (pSHR d a imm)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_run_safeN_append_eq :
  forall tn a b L M prog,
    lp_runN tn a L = M ->
    lp_run_safeN tn a L prog ->
    lp_run_safeN tn b M prog ->
    lp_run_safeN tn (a + b) L prog.
Proof.
  intros tn a b L M prog Hrun HsafeA HsafeB.
  eapply lp_run_safe_appendN with (a := a) (b := b).
  - exact HsafeA.
  - rewrite Hrun. exact HsafeB.
Qed.

Lemma CodeOKmN_mem_eq :
  forall tn m1 m2,
    m1 = m2 -> CodeOKmN tn m2 -> CodeOKmN tn m1.
Proof. intros tn m1 m2 H H2. subst m1. exact H2. Qed.

Lemma MemP_wfN_mem_eq :
  forall tn m1 m2,
    m1 = m2 -> MemP_wfN tn m2 -> MemP_wfN tn m1.
Proof. intros tn m1 m2 H H2. subst m1. exact H2. Qed.

Theorem puts_nonzero_to_zeroN :
  forall tn L v,
    lp_pc L = 87 ->
    lp_halted L = false ->
    List.length (lp_reg L) = 16 ->
    CodeOKmN tn (lp_mem L) ->
    MemP_wfN tn (lp_mem L) ->
    lget_regN (lp_reg L) 0 = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    lget_regN (lp_reg L) 2 = v ->
    v <> 0%N ->
    (v < 256)%N ->
    lget_regN (lp_reg L) 3 = 4%N ->
    lget_regN (lp_reg L) 4 = 255%N ->
    exists Y,
      lp_runN tn 7 L = Y /\
      lp_run_safeN tn 7 L fixture_prog_full /\
      lp_pc Y = 87 /\
      lp_halted Y = false /\
      lp_mem Y = lp_mem L /\
      List.length (lp_reg Y) = 16 /\
      CodeOKmN tn (lp_mem Y) /\
      MemP_wfN tn (lp_mem Y) /\
      lget_regN (lp_reg Y) 0 = 0%N /\
      lget_regN (lp_reg Y) 13 = 1%N /\
      lget_regN (lp_reg Y) 2 = 0%N /\
      lget_regN (lp_reg Y) 4 = 255%N /\
      lget_regN (lp_reg Y) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros tn L v Hpc Hhalt Hlen Hcode Hwf Hr0 Hr13 Hr2 Hvneq Hvlt Hr3 Hr4.
  set (S1 := lp_execN tn L (pBOOL 8 5 2 4)).
  set (S2 := lp_execN tn S1 (pCMP 5 0)).
  set (S3 := lp_execN tn S2 (pRETP pEQ)).
  set (S4 := lp_execN tn S3 (pPUTC 5)).
  set (S5 := lp_execN tn S4 (pSHR 2 2 8)).
  set (S6 := lp_execN tn S5 (pSUB 3 3 13)).
  set (S7 := lp_execN tn S6 (pJMP pNE 87)).
  (* Step 1: BOOL.8 r5,r2,r4 *)
  assert (Hstep1 : lp_stepN tn L = S1).
  { unfold S1.
    exact (lp_step_decodeN tn L 87 (pBOOL 8 5 2 4)
      Hpc ltac:(lia) Hcode ltac:(vm_compute; reflexivity)). }
  assert (Hrun1 : lp_runN tn 1 L = S1).
  { rewrite (lp_runN_one tn L Hhalt). exact Hstep1. }
  assert (Hsafe1 : lp_run_safeN tn 1 L fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt.
    - rewrite Hpc. rewrite (Hcode 87 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc. vm_compute. reflexivity.
    - unfold LPInstrSideN. split_and; try lia; try reflexivity; exact Hr4. }
  assert (Hpc1 : lp_pc S1 = 88).
  { unfold S1. rewrite lp_execN_bool_pc, Hpc. reflexivity. }
  assert (Hhalt1 : lp_halted S1 = false).
  { unfold S1. rewrite lp_execN_bool_halted. exact Hhalt. }
  assert (Hmem1 : lp_mem S1 = lp_mem L).
  { unfold S1. apply lp_execN_bool_mem. }
  assert (Hlen1 : List.length (lp_reg S1) = 16).
  { unfold S1. rewrite lp_execN_reg_length. exact Hlen. }
  assert (Hcode1 : CodeOKmN tn (lp_mem S1)).
  { intros pc Hlt. rewrite Hmem1. exact (Hcode pc Hlt). }
  assert (Hwf1 : MemP_wfN tn (lp_mem S1)).
  { rewrite Hmem1. exact Hwf. }
  assert (Hr0_1 : lget_regN (lp_reg S1) 0 = 0%N).
  { unfold S1.
    rewrite (lp_execN_bool_regN_neq tn L 8 5 2 4 0) by lia.
    exact Hr0. }
  assert (Hr13_1 : lget_regN (lp_reg S1) 13 = 1%N).
  { unfold S1.
    rewrite (lp_execN_bool_regN_neq tn L 8 5 2 4 13) by lia.
    exact Hr13. }
  assert (Hr2_1 : lget_regN (lp_reg S1) 2 = v).
  { unfold S1.
    rewrite (lp_execN_bool_regN_neq tn L 8 5 2 4 2) by lia.
    exact Hr2. }
  assert (Hr3_1 : lget_regN (lp_reg S1) 3 = 4%N).
  { unfold S1.
    rewrite (lp_execN_bool_regN_neq tn L 8 5 2 4 3) by lia.
    exact Hr3. }
  assert (Hr4_1 : lget_regN (lp_reg S1) 4 = 255%N).
  { unfold S1.
    rewrite (lp_execN_bool_regN_neq tn L 8 5 2 4 4) by lia.
    exact Hr4. }
  assert (Hr15_1 : lget_regN (lp_reg S1) 15 = lget_regN (lp_reg L) 15).
  { unfold S1.
    rewrite (lp_execN_bool_regN_neq tn L 8 5 2 4 15) by lia.
    reflexivity. }
  assert (Hr5_1 : lget_regN (lp_reg S1) 5 = v).
  { unfold S1.
    rewrite (lp_execN_bool_regN_eq tn L 8 5 2 4)
      by (rewrite Hlen; lia).
    rewrite Hr2, Hr4, bool_resN_8_local.
    apply land_255_eq_of_lt256. exact Hvlt. }
  (* Step 2: CMP r5,r0 *)
  assert (Hstep2 : lp_stepN tn S1 = S2).
  { unfold S2.
    exact (lp_step_decodeN tn S1 88 (pCMP 5 0)
      Hpc1 ltac:(lia) Hcode1 ltac:(vm_compute; reflexivity)). }
  assert (Hrun2 : lp_runN tn 1 S1 = S2).
  { rewrite (lp_runN_one tn S1 Hhalt1). exact Hstep2. }
  assert (Hsafe2 : lp_run_safeN tn 1 S1 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt1.
    - rewrite Hpc1. rewrite (Hcode1 88 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc1. vm_compute. reflexivity.
    - apply LPInstrSideN_cmp; lia. }
  assert (Hpc2 : lp_pc S2 = 89).
  { unfold S2. rewrite lp_execN_cmp_pc, Hpc1. reflexivity. }
  assert (Hhalt2 : lp_halted S2 = false).
  { unfold S2. rewrite lp_execN_cmp_halted. exact Hhalt1. }
  assert (Hmem2 : lp_mem S2 = lp_mem L).
  { unfold S2. rewrite literal_lp_memN_pCMP. exact Hmem1. }
  assert (Hlen2 : List.length (lp_reg S2) = 16).
  { unfold S2. rewrite lp_execN_reg_length. exact Hlen1. }
  assert (Hcode2 : CodeOKmN tn (lp_mem S2)).
  { intros pc Hlt. rewrite Hmem2. exact (Hcode pc Hlt). }
  assert (Hwf2 : MemP_wfN tn (lp_mem S2)).
  { rewrite Hmem2. exact Hwf. }
  assert (Hr0_2 : lget_regN (lp_reg S2) 0 = 0%N).
  { unfold S2. rewrite lp_execN_cmp_regN. exact Hr0_1. }
  assert (Hr13_2 : lget_regN (lp_reg S2) 13 = 1%N).
  { unfold S2. rewrite lp_execN_cmp_regN. exact Hr13_1. }
  assert (Hr2_2 : lget_regN (lp_reg S2) 2 = v).
  { unfold S2. rewrite lp_execN_cmp_regN. exact Hr2_1. }
  assert (Hr3_2 : lget_regN (lp_reg S2) 3 = 4%N).
  { unfold S2. rewrite lp_execN_cmp_regN. exact Hr3_1. }
  assert (Hr4_2 : lget_regN (lp_reg S2) 4 = 255%N).
  { unfold S2. rewrite lp_execN_cmp_regN. exact Hr4_1. }
  assert (Hr15_2 : lget_regN (lp_reg S2) 15 = lget_regN (lp_reg L) 15).
  { unfold S2. rewrite lp_execN_cmp_regN. exact Hr15_1. }
  assert (Hk2 : lp_k S2 = 0).
  { unfold S2. rewrite lp_execN_cmp_k.
    rewrite Hr5_1, Hr0_1.
    rewrite N_eqb_zero_false_of_neq by exact Hvneq.
    rewrite N_ltb_zero_false.
    vm_compute. reflexivity. }
  (* Step 3: RETP pEQ, falls through to pc 90 *)
  assert (Hpred3 : pred_passes (pred_nat pEQ) (lp_k S2) = false).
  { rewrite Hk2. vm_compute. reflexivity. }
  assert (Hstep3 : lp_stepN tn S2 = S3).
  { unfold S3.
    exact (lp_step_decodeN tn S2 89 (pRETP pEQ)
      Hpc2 ltac:(lia) Hcode2 ltac:(vm_compute; reflexivity)). }
  assert (Hrun3 : lp_runN tn 1 S2 = S3).
  { rewrite (lp_runN_one tn S2 Hhalt2). exact Hstep3. }
  assert (Hsafe3 : lp_run_safeN tn 1 S2 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt2.
    - rewrite Hpc2. rewrite (Hcode2 89 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc2. vm_compute. reflexivity.
    - change (lp_k S2 <> 3). rewrite Hk2. discriminate. }
  assert (Hpc3 : lp_pc S3 = 90).
  { unfold S3. rewrite lp_execN_retp_pc, Hpred3.
    change (S (lp_pc S2) = 90).
    rewrite Hpc2. reflexivity. }
  assert (Hhalt3 : lp_halted S3 = false).
  { unfold S3. rewrite lp_execN_retp_halted. exact Hhalt2. }
  assert (Hmem3 : lp_mem S3 = lp_mem L).
  { unfold S3. rewrite lp_execN_retp_mem. exact Hmem2. }
  assert (Hlen3 : List.length (lp_reg S3) = 16).
  { unfold S3. rewrite lp_execN_reg_length. exact Hlen2. }
  assert (Hcode3 : CodeOKmN tn (lp_mem S3)).
  { intros pc Hlt. rewrite Hmem3. exact (Hcode pc Hlt). }
  assert (Hwf3 : MemP_wfN tn (lp_mem S3)).
  { rewrite Hmem3. exact Hwf. }
  assert (Hr0_3 : lget_regN (lp_reg S3) 0 = 0%N).
  { unfold S3. rewrite lp_execN_retp_regN. exact Hr0_2. }
  assert (Hr13_3 : lget_regN (lp_reg S3) 13 = 1%N).
  { unfold S3. rewrite lp_execN_retp_regN. exact Hr13_2. }
  assert (Hr2_3 : lget_regN (lp_reg S3) 2 = v).
  { unfold S3. rewrite lp_execN_retp_regN. exact Hr2_2. }
  assert (Hr3_3 : lget_regN (lp_reg S3) 3 = 4%N).
  { unfold S3. rewrite lp_execN_retp_regN. exact Hr3_2. }
  assert (Hr4_3 : lget_regN (lp_reg S3) 4 = 255%N).
  { unfold S3. rewrite lp_execN_retp_regN. exact Hr4_2. }
  assert (Hr15_3 : lget_regN (lp_reg S3) 15 = lget_regN (lp_reg L) 15).
  { unfold S3. rewrite lp_execN_retp_regN. exact Hr15_2. }
  (* Step 4: PUTC r5 *)
  assert (Hstep4 : lp_stepN tn S3 = S4).
  { unfold S4.
    exact (lp_step_decodeN tn S3 90 (pPUTC 5)
      Hpc3 ltac:(lia) Hcode3 ltac:(vm_compute; reflexivity)). }
  assert (Hrun4 : lp_runN tn 1 S3 = S4).
  { rewrite (lp_runN_one tn S3 Hhalt3). exact Hstep4. }
  assert (Hsafe4 : lp_run_safeN tn 1 S3 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt3.
    - rewrite Hpc3. rewrite (Hcode3 90 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc3. vm_compute. reflexivity.
    - unfold LPInstrSideN. exact I. }
  assert (Hpc4 : lp_pc S4 = 91).
  { unfold S4. rewrite lp_execN_putc_pc, Hpc3. reflexivity. }
  assert (Hhalt4 : lp_halted S4 = false).
  { unfold S4. rewrite lp_execN_putc_halted. exact Hhalt3. }
  assert (Hmem4 : lp_mem S4 = lp_mem L).
  { unfold S4. rewrite lp_execN_putc_mem. exact Hmem3. }
  assert (Hlen4 : List.length (lp_reg S4) = 16).
  { unfold S4. rewrite lp_execN_reg_length. exact Hlen3. }
  assert (Hcode4 : CodeOKmN tn (lp_mem S4)).
  { intros pc Hlt. rewrite Hmem4. exact (Hcode pc Hlt). }
  assert (Hwf4 : MemP_wfN tn (lp_mem S4)).
  { rewrite Hmem4. exact Hwf. }
  assert (Hr0_4 : lget_regN (lp_reg S4) 0 = 0%N).
  { unfold S4. rewrite lp_execN_putc_regN. exact Hr0_3. }
  assert (Hr13_4 : lget_regN (lp_reg S4) 13 = 1%N).
  { unfold S4. rewrite lp_execN_putc_regN. exact Hr13_3. }
  assert (Hr2_4 : lget_regN (lp_reg S4) 2 = v).
  { unfold S4. rewrite lp_execN_putc_regN. exact Hr2_3. }
  assert (Hr3_4 : lget_regN (lp_reg S4) 3 = 4%N).
  { unfold S4. rewrite lp_execN_putc_regN. exact Hr3_3. }
  assert (Hr4_4 : lget_regN (lp_reg S4) 4 = 255%N).
  { unfold S4. rewrite lp_execN_putc_regN. exact Hr4_3. }
  assert (Hr15_4 : lget_regN (lp_reg S4) 15 = lget_regN (lp_reg L) 15).
  { unfold S4. rewrite lp_execN_putc_regN. exact Hr15_3. }
  (* Step 5: SHR r2,r2,8 *)
  assert (Hstep5 : lp_stepN tn S4 = S5).
  { unfold S5.
    exact (lp_step_decodeN tn S4 91 (pSHR 2 2 8)
      Hpc4 ltac:(lia) Hcode4 ltac:(vm_compute; reflexivity)). }
  assert (Hrun5 : lp_runN tn 1 S4 = S5).
  { rewrite (lp_runN_one tn S4 Hhalt4). exact Hstep5. }
  assert (Hsafe5 : lp_run_safeN tn 1 S4 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt4.
    - rewrite Hpc4. rewrite (Hcode4 91 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc4. vm_compute. reflexivity.
    - unfold LPInstrSideN. split_and; lia. }
  assert (Hpc5 : lp_pc S5 = 92).
  { unfold S5. rewrite lp_execN_shr_pc, Hpc4. reflexivity. }
  assert (Hhalt5 : lp_halted S5 = false).
  { unfold S5. rewrite lp_execN_shr_halted. exact Hhalt4. }
  assert (Hmem5 : lp_mem S5 = lp_mem L).
  { unfold S5. rewrite lp_execN_shr_mem. exact Hmem4. }
  assert (Hlen5 : List.length (lp_reg S5) = 16).
  { unfold S5. rewrite lp_execN_reg_length. exact Hlen4. }
  assert (Hcode5 : CodeOKmN tn (lp_mem S5)).
  { intros pc Hlt. rewrite Hmem5. exact (Hcode pc Hlt). }
  assert (Hwf5 : MemP_wfN tn (lp_mem S5)).
  { rewrite Hmem5. exact Hwf. }
  assert (Hr0_5 : lget_regN (lp_reg S5) 0 = 0%N).
  { unfold S5.
    rewrite (lp_execN_shr_regN_neq tn S4 2 2 8 0) by lia.
    exact Hr0_4. }
  assert (Hr13_5 : lget_regN (lp_reg S5) 13 = 1%N).
  { unfold S5.
    rewrite (lp_execN_shr_regN_neq tn S4 2 2 8 13) by lia.
    exact Hr13_4. }
  assert (Hr2_5 : lget_regN (lp_reg S5) 2 = 0%N).
  { unfold S5.
    rewrite (lp_execN_shr_regN_eq tn S4 2 2 8)
      by (rewrite Hlen4; lia).
    rewrite Hr2_4.
    change (shr32N v 8 = 0%N).
    apply shr32N_lt256_zero. exact Hvlt. }
  assert (Hr3_5 : lget_regN (lp_reg S5) 3 = 4%N).
  { unfold S5.
    rewrite (lp_execN_shr_regN_neq tn S4 2 2 8 3) by lia.
    exact Hr3_4. }
  assert (Hr4_5 : lget_regN (lp_reg S5) 4 = 255%N).
  { unfold S5.
    rewrite (lp_execN_shr_regN_neq tn S4 2 2 8 4) by lia.
    exact Hr4_4. }
  assert (Hr15_5 : lget_regN (lp_reg S5) 15 = lget_regN (lp_reg L) 15).
  { unfold S5.
    rewrite (lp_execN_shr_regN_neq tn S4 2 2 8 15) by lia.
    exact Hr15_4. }
  (* Step 6: SUB r3,r3,r13 *)
  assert (Hstep6 : lp_stepN tn S5 = S6).
  { unfold S6.
    exact (lp_step_decodeN tn S5 92 (pSUB 3 3 13)
      Hpc5 ltac:(lia) Hcode5 ltac:(vm_compute; reflexivity)). }
  assert (Hrun6 : lp_runN tn 1 S5 = S6).
  { rewrite (lp_runN_one tn S5 Hhalt5). exact Hstep6. }
  assert (Hsafe6 : lp_run_safeN tn 1 S5 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt5.
    - rewrite Hpc5. rewrite (Hcode5 92 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc5. vm_compute. reflexivity.
    - apply LPInstrSideN_sub_local; [lia|lia|lia|lia|].
      rewrite Hr13_5, Hr3_5. vm_compute. lia. }
  assert (Hpc6 : lp_pc S6 = 93).
  { unfold S6. rewrite lp_execN_sub_pc, Hpc5. reflexivity. }
  assert (Hhalt6 : lp_halted S6 = false).
  { unfold S6. rewrite lp_execN_sub_halted. exact Hhalt5. }
  assert (Hmem6 : lp_mem S6 = lp_mem L).
  { unfold S6. rewrite lp_execN_sub_mem. exact Hmem5. }
  assert (Hlen6 : List.length (lp_reg S6) = 16).
  { unfold S6. rewrite lp_execN_reg_length. exact Hlen5. }
  assert (Hcode6 : CodeOKmN tn (lp_mem S6)).
  { intros pc Hlt. rewrite Hmem6. exact (Hcode pc Hlt). }
  assert (Hwf6 : MemP_wfN tn (lp_mem S6)).
  { rewrite Hmem6. exact Hwf. }
  assert (Hr0_6 : lget_regN (lp_reg S6) 0 = 0%N).
  { unfold S6.
    rewrite (lp_execN_sub_regN_neq tn S5 3 3 13 0) by lia.
    exact Hr0_5. }
  assert (Hr13_6 : lget_regN (lp_reg S6) 13 = 1%N).
  { unfold S6.
    rewrite (lp_execN_sub_regN_neq tn S5 3 3 13 13) by lia.
    exact Hr13_5. }
  assert (Hr2_6 : lget_regN (lp_reg S6) 2 = 0%N).
  { unfold S6.
    rewrite (lp_execN_sub_regN_neq tn S5 3 3 13 2) by lia.
    exact Hr2_5. }
  assert (Hr4_6 : lget_regN (lp_reg S6) 4 = 255%N).
  { unfold S6.
    rewrite (lp_execN_sub_regN_neq tn S5 3 3 13 4) by lia.
    exact Hr4_5. }
  assert (Hr15_6 : lget_regN (lp_reg S6) 15 = lget_regN (lp_reg L) 15).
  { unfold S6.
    rewrite (lp_execN_sub_regN_neq tn S5 3 3 13 15) by lia.
    exact Hr15_5. }
  assert (Hk6 : lp_k S6 = 0).
  { unfold S6. rewrite lp_execN_sub_k.
    rewrite Hr3_5, Hr13_5.
    change (pack_k (N.eqb (sub32N 4%N 1%N) 0%N)
      (N.ltb 4%N 1%N) = 0).
    vm_compute. reflexivity. }
  (* Step 7: JMP NE 87 *)
  assert (Hpred7 : pred_passes (pred_nat pNE) (lp_k S6) = true).
  { rewrite Hk6. vm_compute. reflexivity. }
  assert (Hstep7 : lp_stepN tn S6 = S7).
  { unfold S7.
    exact (lp_step_decodeN tn S6 93 (pJMP pNE 87)
      Hpc6 ltac:(lia) Hcode6 ltac:(vm_compute; reflexivity)). }
  assert (Hrun7 : lp_runN tn 1 S6 = S7).
  { rewrite (lp_runN_one tn S6 Hhalt6). exact Hstep7. }
  assert (Hsafe7 : lp_run_safeN tn 1 S6 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt6.
    - rewrite Hpc6. rewrite (Hcode6 93 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite Hpc6. vm_compute. reflexivity.
    - apply LPInstrSideN_jmp. rewrite Hk6. discriminate. }
  assert (Hpc7 : lp_pc S7 = 87).
  { unfold S7. rewrite lp_execN_jmp_pc, Hpred7. reflexivity. }
  assert (Hhalt7 : lp_halted S7 = false).
  { unfold S7. rewrite lp_execN_jmp_halted. exact Hhalt6. }
  assert (Hmem7 : lp_mem S7 = lp_mem L).
  { unfold S7. rewrite literal_lp_memN_pJMP. exact Hmem6. }
  assert (Hlen7 : List.length (lp_reg S7) = 16).
  { unfold S7. rewrite lp_execN_reg_length. exact Hlen6. }
  assert (Hcode7 : CodeOKmN tn (lp_mem S7)).
  { intros pc Hlt. rewrite Hmem7. exact (Hcode pc Hlt). }
  assert (Hwf7 : MemP_wfN tn (lp_mem S7)).
  { rewrite Hmem7. exact Hwf. }
  assert (Hr0_7 : lget_regN (lp_reg S7) 0 = 0%N).
  { unfold S7. rewrite lp_execN_jmp_regN. exact Hr0_6. }
  assert (Hr13_7 : lget_regN (lp_reg S7) 13 = 1%N).
  { unfold S7. rewrite lp_execN_jmp_regN. exact Hr13_6. }
  assert (Hr2_7 : lget_regN (lp_reg S7) 2 = 0%N).
  { unfold S7. rewrite lp_execN_jmp_regN. exact Hr2_6. }
  assert (Hr4_7 : lget_regN (lp_reg S7) 4 = 255%N).
  { unfold S7. rewrite lp_execN_jmp_regN. exact Hr4_6. }
  assert (Hr15_7 : lget_regN (lp_reg S7) 15 = lget_regN (lp_reg L) 15).
  { unfold S7. rewrite lp_execN_jmp_regN. exact Hr15_6. }
  (* Compose the seven one-step runs *)
  assert (Hrun12 : lp_runN tn 2 L = S2).
  { change (lp_runN tn (1 + 1) L = S2).
    apply (lp_runN_append_eq tn 1 1 L S1 S2 Hrun1 Hhalt1 Hrun2). }
  assert (Hrun123 : lp_runN tn 3 L = S3).
  { change (lp_runN tn (2 + 1) L = S3).
    apply (lp_runN_append_eq tn 2 1 L S2 S3).
    - exact Hrun12. - exact Hhalt2. - exact Hrun3. }
  assert (Hrun1234 : lp_runN tn 4 L = S4).
  { change (lp_runN tn (3 + 1) L = S4).
    apply (lp_runN_append_eq tn 3 1 L S3 S4).
    - exact Hrun123. - exact Hhalt3. - exact Hrun4. }
  assert (Hrun12345 : lp_runN tn 5 L = S5).
  { change (lp_runN tn (4 + 1) L = S5).
    apply (lp_runN_append_eq tn 4 1 L S4 S5).
    - exact Hrun1234. - exact Hhalt4. - exact Hrun5. }
  assert (Hrun123456 : lp_runN tn 6 L = S6).
  { change (lp_runN tn (5 + 1) L = S6).
    apply (lp_runN_append_eq tn 5 1 L S5 S6).
    - exact Hrun12345. - exact Hhalt5. - exact Hrun6. }
  assert (HrunAll : lp_runN tn 7 L = S7).
  { change (lp_runN tn (6 + 1) L = S7).
    apply (lp_runN_append_eq tn 6 1 L S6 S7).
    - exact Hrun123456. - exact Hhalt6. - exact Hrun7. }
  assert (Hsafe12 : lp_run_safeN tn 2 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 1 1 L S1 fixture_prog_full
      Hrun1 Hsafe1 Hsafe2). }
  assert (Hsafe123 : lp_run_safeN tn 3 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 2 1 L S2 fixture_prog_full
      Hrun12 Hsafe12 Hsafe3). }
  assert (Hsafe1234 : lp_run_safeN tn 4 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 3 1 L S3 fixture_prog_full
      Hrun123 Hsafe123 Hsafe4). }
  assert (Hsafe12345 : lp_run_safeN tn 5 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 4 1 L S4 fixture_prog_full
      Hrun1234 Hsafe1234 Hsafe5). }
  assert (Hsafe123456 : lp_run_safeN tn 6 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 5 1 L S5 fixture_prog_full
      Hrun12345 Hsafe12345 Hsafe6). }
  assert (HsafeAll : lp_run_safeN tn 7 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 6 1 L S6 fixture_prog_full
      Hrun123456 Hsafe123456 Hsafe7). }
  exists S7.
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact Hpc7|].
  split; [exact Hhalt7|].
  split; [exact Hmem7|].
  split; [exact Hlen7|].
  split; [exact Hcode7|].
  split; [exact Hwf7|].
  split; [exact Hr0_7|].
  split; [exact Hr13_7|].
  split; [exact Hr2_7|].
  split; [exact Hr4_7|exact Hr15_7].
Qed.

Definition puts_payload (tn : nat) (L : LPState) : N :=
  word_payload (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) 1)).

Theorem puts_pc84_haltsN :
  forall tn L,
    lp_pc L = 84 ->
    lp_halted L = false ->
    List.length (lp_reg L) = 16 ->
    CodeOKmN tn (lp_mem L) ->
    MemP_wfN tn (lp_mem L) ->
    lget_regN (lp_reg L) 0 = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    (puts_payload tn L < 256)%N ->
    exists k Y,
      lp_runN tn k L = Y /\
      lp_run_safeN tn k L fixture_prog_full /\
      lp_pc Y = lget_reg (lp_reg L) 15 /\
      lp_halted Y = false /\
      lp_mem Y = lp_mem L /\
      List.length (lp_reg Y) = 16 /\
      CodeOKmN tn (lp_mem Y) /\
      MemP_wfN tn (lp_mem Y) /\
      lget_regN (lp_reg Y) 0 = 0%N /\
      lget_regN (lp_reg Y) 13 = 1%N /\
      lget_regN (lp_reg Y) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros tn L Hpc Hhalt Hlen Hcode Hwf Hr0 Hr13 Hsmall.
  set (P := puts_after_movi3N tn L).
  assert (Hpre :
    lp_runN tn 3 L = P /\
    lp_run_safeN tn 3 L fixture_prog_full /\
    lp_pc P = 87 /\
    lp_halted P = false /\
    lp_mem P = lp_mem L /\
    List.length (lp_reg P) = 16 /\
    CodeOKmN tn (lp_mem P) /\
    MemP_wfN tn (lp_mem P) /\
    lget_regN (lp_reg P) 0 = 0%N /\
    lget_regN (lp_reg P) 13 = 1%N /\
    lget_regN (lp_reg P) 4 = 255%N /\
    lget_regN (lp_reg P) 3 = N.of_nat 4 /\
    lget_regN (lp_reg P) 2 =
      word_payload (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) 1)) /\
    lget_regN (lp_reg P) 15 = lget_regN (lp_reg L) 15).
  { unfold P. exact (puts_prefixN tn L Hpc Hhalt Hlen Hcode Hwf
      Hr0 Hr13). }
  destruct Hpre as
    (Hrun3 & Hsafe3 & Hpc3 & Hhalt3 & Hmem3 & Hlen3 & Hcode3 & Hwf3 &
     Hr0_3 & Hr13_3 & Hr4_3 & Hr3_3 & Hr2_3 & Hr15_3).
  change (lget_regN (lp_reg P) 2 = puts_payload tn L) in Hr2_3.
  change (lget_regN (lp_reg P) 3 = 4%N) in Hr3_3.
  assert (HretP : lget_reg (lp_reg P) 15 = lget_reg (lp_reg L) 15).
  { unfold lget_reg. rewrite Hr15_3. reflexivity. }
  destruct (N.eqb (puts_payload tn L) 0%N) eqn:Ev.
  - (* zero low byte *)
    apply N.eqb_eq in Ev.
    rewrite Ev in Hr2_3.
    destruct (puts_zero_returnN tn P Hpc3 Hhalt3 Hlen3 Hcode3 Hwf3
      Hr0_3 Hr13_3 Hr2_3 Hr4_3) as [Y0 Hrest0].
    destruct Hrest0 as (Hrun0 & Hsafe0 & Hpc0 & Hhalt0 & Hmem0 & Hlen0 &
          Hcode0 & Hwf0 & Hr0_0 & Hr13_0 & Hr15_0).
    assert (Hrun6 : lp_runN tn 6 L = Y0).
    { change (lp_runN tn (3 + 3) L = Y0).
      exact (lp_runN_append_eq tn 3 3 L P Y0 Hrun3 Hhalt3 Hrun0). }
    assert (Hsafe6 : lp_run_safeN tn 6 L fixture_prog_full).
    { change (lp_run_safeN tn (3 + 3) L fixture_prog_full).
      exact (lp_run_safeN_append_eq tn 3 3 L P fixture_prog_full
        Hrun3 Hsafe3 Hsafe0). }
    assert (Hpc0' : lp_pc Y0 = lget_reg (lp_reg L) 15).
    { rewrite Hpc0, HretP. reflexivity. }
    assert (Hmem0' : lp_mem Y0 = lp_mem L).
    { rewrite Hmem0, Hmem3. reflexivity. }
    assert (Hr15Y : lget_regN (lp_reg Y0) 15 =
        lget_regN (lp_reg L) 15).
    { transitivity (lget_regN (lp_reg P) 15);
        [exact Hr15_0 | exact Hr15_3]. }
    exists 6, Y0.
    split; [exact Hrun6|].
    split; [exact Hsafe6|].
    split; [exact Hpc0'|].
    split; [exact Hhalt0|].
    split; [exact Hmem0'|].
    split; [exact Hlen0|].
    split; [exact Hcode0|].
    split; [exact Hwf0|].
    split; [exact Hr0_0|].
    split; [exact Hr13_0|exact Hr15Y].
  - (* nonzero small payload *)
    assert (Hvneq : puts_payload tn L <> 0%N).
    { intro E. rewrite E in Ev. vm_compute in Ev. discriminate Ev. }
    destruct (puts_nonzero_to_zeroN tn P (puts_payload tn L)
      Hpc3 Hhalt3 Hlen3 Hcode3 Hwf3 Hr0_3 Hr13_3 Hr2_3
      Hvneq Hsmall Hr3_3 Hr4_3) as [Y1 Hrest1].
    destruct Hrest1 as (Hrun7 & Hsafe7 & Hpc7 & Hhalt7 & Hmem7 & Hlen7 &
          Hcode7 & Hwf7 & Hr0_7 & Hr13_7 & Hr2_7 & Hr4_7 & Hr15_7).
    destruct (puts_zero_returnN tn Y1 Hpc7 Hhalt7 Hlen7 Hcode7 Hwf7
      Hr0_7 Hr13_7 Hr2_7 Hr4_7) as [Y2 Hrest2].
    destruct Hrest2 as (Hrun02 & Hsafe02 & Hpc02 & Hhalt02 & Hmem02 & Hlen02 &
          Hcode02 & Hwf02 & Hr0_02 & Hr13_02 & Hr15_02).
    assert (HrunPY2 : lp_runN tn 10 P = Y2).
    { change (lp_runN tn (7 + 3) P = Y2).
      exact (lp_runN_append_eq tn 7 3 P Y1 Y2 Hrun7 Hhalt7 Hrun02). }
    assert (Hrun13 : lp_runN tn 13 L = Y2).
    { change (lp_runN tn (3 + 10) L = Y2).
      exact (lp_runN_append_eq tn 3 10 L P Y2 Hrun3 Hhalt3 HrunPY2). }
    assert (HsafePY2 : lp_run_safeN tn 10 P fixture_prog_full).
    { change (lp_run_safeN tn (7 + 3) P fixture_prog_full).
      exact (lp_run_safeN_append_eq tn 7 3 P Y1 fixture_prog_full
        Hrun7 Hsafe7 Hsafe02). }
    assert (Hsafe13 : lp_run_safeN tn 13 L fixture_prog_full).
    { change (lp_run_safeN tn (3 + 10) L fixture_prog_full).
      exact (lp_run_safeN_append_eq tn 3 10 L P fixture_prog_full
        Hrun3 Hsafe3 HsafePY2). }
    assert (HretY1 : lget_reg (lp_reg Y1) 15 = lget_reg (lp_reg P) 15).
    { unfold lget_reg. rewrite Hr15_7. reflexivity. }
    assert (HretY2 : lget_reg (lp_reg Y2) 15 = lget_reg (lp_reg Y1) 15).
    { unfold lget_reg. rewrite Hr15_02. reflexivity. }
    assert (Hpc02' : lp_pc Y2 = lget_reg (lp_reg L) 15).
    { rewrite Hpc02, HretY1, HretP. reflexivity. }
    assert (Hmem02' : lp_mem Y2 = lp_mem L).
    { rewrite Hmem02, Hmem7, Hmem3. reflexivity. }
    assert (Hr15Y : lget_regN (lp_reg Y2) 15 =
        lget_regN (lp_reg L) 15).
    { transitivity (lget_regN (lp_reg Y1) 15);
        [exact Hr15_02|].
      transitivity (lget_regN (lp_reg P) 15);
        [exact Hr15_7 | exact Hr15_3]. }
    exists 13, Y2.
    split; [exact Hrun13|].
    split; [exact Hsafe13|].
    split; [exact Hpc02'|].
    split; [exact Hhalt02|].
    split; [exact Hmem02'|].
    split; [exact Hlen02|].
    split; [exact Hcode02|].
    split; [exact Hwf02|].
    split; [exact Hr0_02|].
    split; [exact Hr13_02|exact Hr15Y].
Qed.

Print Assumptions puts_pc84_haltsN.
Print Assumptions lp_execN_shr_pc.
Print Assumptions lp_run_safeN_append_eq.
Print Assumptions CodeOKmN_mem_eq.
Print Assumptions MemP_wfN_mem_eq.
Print Assumptions puts_nonzero_to_zeroN.
Print Assumptions N_eqb_zero_false_of_neq.
Print Assumptions puts_zero_returnN.
Print Assumptions lp_runN_append_eq.
Print Assumptions bool_resN_8_local.
Print Assumptions land_255_eq_of_lt256.
Print Assumptions shr32N_lt256_zero.
Print Assumptions pred_passes_ne_cmp.
Print Assumptions pred_passes_eq_cmp.
Print Assumptions pack_k_lt4_local.
Print Assumptions pred_passes_always_lt4_local.
Print Assumptions lp_execN_bool_pc.
Print Assumptions lp_execN_bool_halted.
Print Assumptions lp_execN_bool_mem.
Print Assumptions lp_execN_bool_k.
Print Assumptions lp_execN_bool_regN_eq.
Print Assumptions lp_execN_bool_regN_neq.
Print Assumptions lp_execN_shr_halted.
Print Assumptions lp_execN_shr_mem.
Print Assumptions lp_execN_shr_k.
Print Assumptions lp_execN_shr_regN_eq.
Print Assumptions lp_execN_shr_regN_neq.
Print Assumptions lp_execN_putc_pc.
Print Assumptions lp_execN_putc_halted.
Print Assumptions lp_execN_putc_mem.
Print Assumptions lp_execN_putc_regN.
Print Assumptions lp_execN_putc_k.
Print Assumptions lp_execN_retp_pc.
Print Assumptions lp_execN_retp_halted.
Print Assumptions lp_execN_retp_mem.
Print Assumptions lp_execN_retp_regN.
Print Assumptions lp_execN_retp_k.
Print Assumptions lp_execN_halt_pc.
Print Assumptions lp_execN_halt_halted.
Print Assumptions lp_execN_halt_mem.
Print Assumptions lp_execN_halt_regN.
Print Assumptions lp_execN_halt_k.
Print Assumptions puts_prefixN.
