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
  { unfold P2, puts_after_ld2N.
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
  { unfold P2, puts_after_ld2N. rewrite lp_execN_ld_pc, Hpc1. reflexivity. }
  assert (Hhalt2 : lp_halted P2 = false).
  { unfold P2, puts_after_ld2N. rewrite lp_execN_ld_halted. exact Hhalt1. }
  assert (Hmem2 : lp_mem P2 = lp_mem L).
  { unfold P2, puts_after_ld2N. rewrite literal_lp_memN_pLD.
    exact Hmem1. }
  assert (Hlen2 : List.length (lp_reg P2) = 16).
  { unfold P2, puts_after_ld2N. rewrite lp_execN_reg_length.
    exact Hlen1. }
  assert (Hcode2 : CodeOKmN tn (lp_mem P2)).
  { intros pc Hlt. rewrite Hmem2. exact (Hcode pc Hlt). }
  assert (Hwf2 : MemP_wfN tn (lp_mem P2)).
  { rewrite Hmem2. exact Hwf. }
  assert (Hr0_2 : lget_regN (lp_reg P2) 0 = 0%N).
  { unfold P2, puts_after_ld2N.
    rewrite (lp_execN_ld_regN_neq tn P1 2 1 0 0) by lia.
    exact Hr0_1. }
  assert (Hr13_2 : lget_regN (lp_reg P2) 13 = 1%N).
  { unfold P2, puts_after_ld2N.
    rewrite (lp_execN_ld_regN_neq tn P1 2 1 0 13) by lia.
    exact Hr13_1. }
  assert (Hr4_2 : lget_regN (lp_reg P2) 4 = 255%N).
  { unfold P2, puts_after_ld2N.
    rewrite (lp_execN_ld_regN_neq tn P1 2 1 0 4) by lia.
    exact Hr4_1. }
  assert (Hr1_1 : lget_reg (lp_reg P1) 1 = lget_reg (lp_reg L) 1).
  { unfold P1, puts_after_movi4N, lget_reg.
    rewrite (lp_execN_movi_regN_neq tn L 4 255 1) by lia.
    reflexivity. }
  assert (Hr2_2 : lget_regN (lp_reg P2) 2 =
      word_payload (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) 1))).
  { unfold P2, puts_after_ld2N.
    rewrite (lp_execN_ld_regN_eq tn P1 2 1 0) by (rewrite Hlen1; lia).
    rewrite Hr1_1, Hmem1.
    replace (lget_reg (lp_reg L) 1 + 0) with (lget_reg (lp_reg L) 1)
      by lia.
    reflexivity. }
  assert (Hr15_2 : lget_regN (lp_reg P2) 15 = lget_regN (lp_reg L) 15).
  { unfold P2, puts_after_ld2N.
    rewrite (lp_execN_ld_regN_neq tn P1 2 1 0 15) by lia.
    exact Hr15_1. }

  assert (Hstep3 : lp_stepN tn P2 = P3).
  { unfold P3, puts_after_movi3N.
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
  { unfold P3, puts_after_movi3N. rewrite lp_execN_movi_pc, Hpc2. reflexivity. }
  assert (Hhalt3 : lp_halted P3 = false).
  { unfold P3, puts_after_movi3N. rewrite lp_execN_movi_halted. exact Hhalt2. }
  assert (Hmem3 : lp_mem P3 = lp_mem L).
  { unfold P3, puts_after_movi3N. rewrite literal_lp_memN_pMOVI.
    exact Hmem2. }
  assert (Hlen3 : List.length (lp_reg P3) = 16).
  { unfold P3, puts_after_movi3N. rewrite lp_execN_reg_length.
    exact Hlen2. }
  assert (Hcode3 : CodeOKmN tn (lp_mem P3)).
  { intros pc Hlt. rewrite Hmem3. exact (Hcode pc Hlt). }
  assert (Hwf3 : MemP_wfN tn (lp_mem P3)).
  { rewrite Hmem3. exact Hwf. }
  assert (Hr0_3 : lget_regN (lp_reg P3) 0 = 0%N).
  { unfold P3, puts_after_movi3N.
    rewrite (lp_execN_movi_regN_neq tn P2 3 4 0) by lia.
    exact Hr0_2. }
  assert (Hr13_3 : lget_regN (lp_reg P3) 13 = 1%N).
  { unfold P3, puts_after_movi3N.
    rewrite (lp_execN_movi_regN_neq tn P2 3 4 13) by lia.
    exact Hr13_2. }
  assert (Hr4_3 : lget_regN (lp_reg P3) 4 = 255%N).
  { unfold P3, puts_after_movi3N.
    rewrite (lp_execN_movi_regN_neq tn P2 3 4 4) by lia.
    exact Hr4_2. }
  assert (Hr3_3 : lget_regN (lp_reg P3) 3 = N.of_nat 4).
  { unfold P3, puts_after_movi3N.
    apply (lp_execN_movi_regN_eq tn P2 3 4).
    rewrite Hlen2. lia. }
  assert (Hr2_3 : lget_regN (lp_reg P3) 2 =
      word_payload (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) 1))).
  { unfold P3, puts_after_movi3N.
    rewrite (lp_execN_movi_regN_neq tn P2 3 4 2) by lia.
    exact Hr2_2. }
  assert (Hr15_3 : lget_regN (lp_reg P3) 15 = lget_regN (lp_reg L) 15).
  { unfold P3, puts_after_movi3N.
    rewrite (lp_execN_movi_regN_neq tn P2 3 4 15) by lia.
    exact Hr15_2. }
  assert (Hrun12 : lp_runN tn (1 + 1) L = P2).
  { apply (lp_runN_append_eq tn 1 1 L P1 P2 Hrun1 Hhalt1 Hrun2). }
  assert (HrunAll : lp_runN tn 3 L = P3).
  { change (lp_runN tn (2 + 1) L = P3).
    apply (lp_runN_append_eq tn 2 1 L P2 P3).
    - exact Hrun12.
    - rewrite Hrun12. exact Hhalt2.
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
  { unfold Y. rewrite lp_execN_retp_pc, Hpred2. cbn.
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
  assert (Hrun12 : lp_runN tn (1 + 1) L = B2).
  { apply (lp_runN_append_eq tn 1 1 L B1 B2 Hrun1 Hhalt1 Hrun2). }
  assert (HrunAll : lp_runN tn 3 L = Y).
  { change (lp_runN tn (2 + 1) L = Y).
    apply (lp_runN_append_eq tn 2 1 L B2 Y).
    - exact Hrun12.
    - rewrite Hrun12. exact Hhalt2.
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
