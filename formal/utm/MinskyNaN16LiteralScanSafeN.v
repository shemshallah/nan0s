(** * Tape-size-parameterized scan search and move safety

    [lp_run_safeN] mirrors of the generic search/move safety lemmas in
    [MinskyNaN16LiteralScanGeneric], using the N stage identities from
    [MinskyNaN16LiteralScanGenericN] and the action/writeback safety
    tower from [MinskyNaN16LiteralActionSafeN]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralStaticSafety MinskyNaN16RunConcrete
  MinskyAddressRefinement MinskyNaN16LiteralValue
  MinskyTableData MinskyTable MinskyNaN16Lookup MinskyNaN16Words
  MinskyChartEncoding MinskyNaN16Universality MinskyNaN16LiteralScan
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralActionPreludeN MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralActionSafeN MinskyNaN16LiteralScanGeneric
  MinskyNaN16LiteralScanGenericN.

Lemma ScanG_safe_nine_mismatchN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_run_safeN tn 9 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 H Hne.
  change (lp_run_safeN tn (1 + 8) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 1) (b := 8).
  - apply (ScanG_safeN tn L st s j r7 r9 H).
  - rewrite (ScanG1_runN tn L st s j r7 r9 H).
    change (lp_run_safeN tn (1 + 7) (ScanG1 L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 7).
    + apply (ScanG1_safeN tn L st s j r7 r9 H).
    + rewrite (ScanG2_runN tn L st s j r7 r9 H).
      change (lp_run_safeN tn (1 + 6) (ScanG2 L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 1) (b := 6).
      * apply (ScanG2_safeN tn L st s j r7 r9 H).
      * rewrite (ScanG3_runN tn L st s j r7 r9 H).
        change (lp_run_safeN tn (1 + 5) (ScanG3 L st s j r7 r9) fixture_prog_full).
        eapply lp_run_safe_appendN with (a := 1) (b := 5).
        -- apply (ScanG3_safeN tn L st s j r7 r9 H).
        -- rewrite (ScanG4_runN tn L st s j r7 r9 H).
          change (lp_run_safeN tn (1 + 4) (ScanG4 L st s j r7 r9) fixture_prog_full).
          eapply lp_run_safe_appendN with (a := 1) (b := 4).
          ++ apply (ScanG4_safeN tn L st s j r7 r9 H).
          ++ rewrite (ScanG5_runN tn L st s j r7 r9 H).
            change (lp_run_safeN tn (1 + 3) (ScanG5N tn L st s j r7 r9)
              fixture_prog_full).
            eapply lp_run_safe_appendN with (a := 1) (b := 3).
            ** apply (ScanG5_safeN tn L st s j r7 r9 H).
            ** rewrite (ScanG6_runN tn L st s j r7 r9 H).
              change (lp_run_safeN tn (1 + 2) (ScanG6N tn L st s j r7 r9)
                fixture_prog_full).
              eapply lp_run_safe_appendN with (a := 1) (b := 2).
              --- apply (ScanG6_safeN tn L st s j r7 r9 H).
              --- rewrite (ScanG7_runN tn L st s j r7 r9 H Hne).
                change (lp_run_safeN tn (1 + 1) (ScanG7N tn L st s j r7 r9)
                  fixture_prog_full).
                eapply lp_run_safe_appendN with (a := 1) (b := 1).
                +++ apply (ScanG7_safeN tn L st s j r7 r9 H Hne).
                +++ rewrite (ScanG8_runN tn L st s j r7 r9 H Hne).
                  change (lp_run_safeN tn (1 + 0) (ScanG8N tn L st s j r7 r9)
                    fixture_prog_full).
                  eapply lp_run_safe_appendN with (a := 1) (b := 0).
                  *** apply (ScanG8_safeN tn L st s j r7 r9 H Hne).
                  *** cbn. exact I.
Qed.

Lemma SG1_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_run_safeN tn 1 (SG1N tn L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 H Hmatch. eapply lp_run_safe_one_stepN.
  - apply (SG1_haltedN tn L st s j r7 r9).
  - rewrite (SG1_pcN tn L st s j r7 r9 H Hmatch),
      (SG1_memN tn L st s j r7 r9).
    rewrite (SGIN_code tn L j H 55 ltac:(lia)). reflexivity.
  - rewrite (SG1_pcN tn L st s j r7 r9 H Hmatch). reflexivity.
  - apply LPInstrSideN_cmp; lia.
Qed.

Lemma SG2_k_neq3N :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_k (SG2N tn L st s j r7 r9) <> 3.
Proof.
  intros tn L st s j r7 r9 H Hmatch.
  rewrite (SG2_kN tn L st s j r7 r9 H Hmatch).
  destruct (N.eqb (N.of_nat (j mod 8)) (N.of_nat s)) eqn:E.
  - destruct (N.ltb (N.of_nat (j mod 8)) (N.of_nat s)) eqn:E2.
    + cbn. intro H3. apply N.eqb_eq in E. apply N.ltb_lt in E2.
      rewrite E in E2. exact (N.lt_irrefl _ E2).
    + cbn. intro H3. discriminate H3.
  - destruct (N.ltb (N.of_nat (j mod 8)) (N.of_nat s)) eqn:E2;
      cbn; intro H3; discriminate H3.
Qed.

Lemma SG2_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_run_safeN tn 1 (SG2N tn L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 H Hmatch. eapply lp_run_safe_one_stepN.
  - apply (SG2_haltedN tn L st s j r7 r9).
  - rewrite (SG2_pcN tn L st s j r7 r9 H Hmatch),
      (SG2_memN tn L st s j r7 r9).
    rewrite (SGIN_code tn L j H 56 ltac:(lia)). reflexivity.
  - rewrite (SG2_pcN tn L st s j r7 r9 H Hmatch). reflexivity.
  - apply LPInstrSideN_jmp. apply (SG2_k_neq3N tn L st s j r7 r9 H Hmatch).
Qed.

Lemma SG3_safe_missN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    j mod 8 <> s ->
    lp_run_safeN tn 1 (SG3N tn L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 H Hmatch Hne. eapply lp_run_safe_one_stepN.
  - apply (SG3_haltedN tn L st s j r7 r9).
  - rewrite (SG3_pc_neqN tn L st s j r7 r9 H Hmatch Hne),
      (SG3_memN tn L st s j r7 r9).
    rewrite (SGIN_code tn L j H 79 ltac:(lia)). reflexivity.
  - rewrite (SG3_pc_neqN tn L st s j r7 r9 H Hmatch Hne). reflexivity.
  - apply LPInstrSideN_add_local; [lia|lia|lia|lia|].
    rewrite (SG3_regN8N tn L st s j r7 r9 H).
    rewrite (SG3_regN13N tn L st s j r7 r9 H).
    rewrite Nat2N.id.
    change (j + 1 < 2 ^ 32).
    apply Nat.le_lt_trans with 256.
    + pose proof (SGIN_j tn L j H). lia.
    + exact two32_gt_256.
Qed.

Lemma SG4_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    j mod 8 <> s ->
    lp_run_safeN tn 1 (SG4N tn L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 H Hmatch Hne. eapply lp_run_safe_one_stepN.
  - apply (SG4_haltedN tn L st s j r7 r9).
  - rewrite (SG4_pcN tn L st s j r7 r9 H Hmatch Hne),
      (SG4_memN tn L st s j r7 r9).
    rewrite (SGIN_code tn L j H 80 ltac:(lia)). reflexivity.
  - rewrite (SG4_pcN tn L st s j r7 r9 H Hmatch Hne). reflexivity.
  - apply LPInstrSideN_jmp.
    rewrite (SG4_kN tn L st s j r7 r9 H). lia.
Qed.

Lemma SG4_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    j mod 8 <> s ->
    lp_runN tn 1 (SG3N tn L st s j r7 r9) = SG4N tn L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (SG3N tn L st s j r7 r9)
    (SG3_haltedN tn L st s j r7 r9)).
  apply (SG4_stepN tn L st s j r7 r9 H H0 H1).
Qed.

Lemma ScanG7_safe_hitN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_run_safeN tn 1 (ScanG7N tn L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 H Hmatch. eapply lp_run_safe_one_stepN.
  - apply (ScanG7_haltedN tn L st s j r7 r9).
  - rewrite (ScanG7_pc_eqN tn L st s j r7 r9 H Hmatch),
      (ScanG7_memN tn L st s j r7 r9).
    rewrite (SGIN_code tn L j H 54 ltac:(lia)). reflexivity.
  - rewrite (ScanG7_pc_eqN tn L st s j r7 r9 H Hmatch). reflexivity.
  - apply LPInstrSideN_ld; lia.
Qed.

Lemma SG_safe_twelve_mismatchN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    j mod 8 <> s ->
    lp_run_safeN tn 12 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 H Hmatch Hne.
  change (lp_run_safeN tn (1 + 11) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 1) (b := 11).
  - apply (ScanG_safeN tn L st s j r7 r9 H).
  - rewrite (ScanG1_runN tn L st s j r7 r9 H).
    change (lp_run_safeN tn (1 + 10) (ScanG1 L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 10).
    + apply (ScanG1_safeN tn L st s j r7 r9 H).
    + rewrite (ScanG2_runN tn L st s j r7 r9 H).
      change (lp_run_safeN tn (1 + 9) (ScanG2 L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 1) (b := 9).
      * apply (ScanG2_safeN tn L st s j r7 r9 H).
      * rewrite (ScanG3_runN tn L st s j r7 r9 H).
        change (lp_run_safeN tn (1 + 8) (ScanG3 L st s j r7 r9) fixture_prog_full).
        eapply lp_run_safe_appendN with (a := 1) (b := 8).
        -- apply (ScanG3_safeN tn L st s j r7 r9 H).
        -- rewrite (ScanG4_runN tn L st s j r7 r9 H).
          change (lp_run_safeN tn (1 + 7) (ScanG4 L st s j r7 r9)
            fixture_prog_full).
          eapply lp_run_safe_appendN with (a := 1) (b := 7).
          ++ apply (ScanG4_safeN tn L st s j r7 r9 H).
          ++ rewrite (ScanG5_runN tn L st s j r7 r9 H).
            change (lp_run_safeN tn (1 + 6) (ScanG5N tn L st s j r7 r9)
              fixture_prog_full).
            eapply lp_run_safe_appendN with (a := 1) (b := 6).
            ** apply (ScanG5_safeN tn L st s j r7 r9 H).
            ** rewrite (ScanG6_runN tn L st s j r7 r9 H).
              change (lp_run_safeN tn (1 + 5) (ScanG6N tn L st s j r7 r9)
                fixture_prog_full).
              eapply lp_run_safe_appendN with (a := 1) (b := 5).
              --- apply (ScanG6_safeN tn L st s j r7 r9 H).
              --- rewrite (ScanG7_run_anyN tn L st s j r7 r9 H).
                change (lp_run_safeN tn (1 + 4) (ScanG7N tn L st s j r7 r9)
                  fixture_prog_full).
                eapply lp_run_safe_appendN with (a := 1) (b := 4).
                +++ apply (ScanG7_safe_hitN tn L st s j r7 r9 H Hmatch).
                +++ rewrite (SG1_runN tn L st s j r7 r9 H Hmatch).
                  change (lp_run_safeN tn (1 + 3) (SG1N tn L st s j r7 r9)
                    fixture_prog_full).
                  eapply lp_run_safe_appendN with (a := 1) (b := 3).
                  *** apply (SG1_safeN tn L st s j r7 r9 H Hmatch).
                  *** rewrite (SG2_runN tn L st s j r7 r9 H Hmatch).
                    change (lp_run_safeN tn (1 + 2) (SG2N tn L st s j r7 r9)
                      fixture_prog_full).
                    eapply lp_run_safe_appendN with (a := 1) (b := 2).
                    ---- apply (SG2_safeN tn L st s j r7 r9 H Hmatch).
                    ---- rewrite (SG3_runN tn L st s j r7 r9 H Hmatch).
                      change (lp_run_safeN tn (1 + 1) (SG3N tn L st s j r7 r9)
                        fixture_prog_full).
                      eapply lp_run_safe_appendN with (a := 1) (b := 1).
                      ++++ apply (SG3_safe_missN tn L st s j r7 r9 H Hmatch Hne).
                      ++++ rewrite (SG4_runN tn L st s j r7 r9 H Hmatch Hne).
                        change (lp_run_safeN tn (1 + 0) (SG4N tn L st s j r7 r9)
                          fixture_prog_full).
                        eapply lp_run_safe_appendN with (a := 1) (b := 0).
                        **** apply (SG4_safeN tn L st s j r7 r9 H Hmatch Hne).
                        **** cbn. exact I.
Qed.

Lemma SG_safe_ten_hitN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_run_safeN tn 10 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 H Hmatch.
  change (lp_run_safeN tn (1 + 9) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 1) (b := 9).
  - apply (ScanG_safeN tn L st s j r7 r9 H).
  - rewrite (ScanG1_runN tn L st s j r7 r9 H).
    change (lp_run_safeN tn (1 + 8) (ScanG1 L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 8).
    + apply (ScanG1_safeN tn L st s j r7 r9 H).
    + rewrite (ScanG2_runN tn L st s j r7 r9 H).
      change (lp_run_safeN tn (1 + 7) (ScanG2 L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 1) (b := 7).
      * apply (ScanG2_safeN tn L st s j r7 r9 H).
      * rewrite (ScanG3_runN tn L st s j r7 r9 H).
        change (lp_run_safeN tn (1 + 6) (ScanG3 L st s j r7 r9) fixture_prog_full).
        eapply lp_run_safe_appendN with (a := 1) (b := 6).
        -- apply (ScanG3_safeN tn L st s j r7 r9 H).
        -- rewrite (ScanG4_runN tn L st s j r7 r9 H).
          change (lp_run_safeN tn (1 + 5) (ScanG4 L st s j r7 r9)
            fixture_prog_full).
          eapply lp_run_safe_appendN with (a := 1) (b := 5).
          ++ apply (ScanG4_safeN tn L st s j r7 r9 H).
          ++ rewrite (ScanG5_runN tn L st s j r7 r9 H).
            change (lp_run_safeN tn (1 + 4) (ScanG5N tn L st s j r7 r9)
              fixture_prog_full).
            eapply lp_run_safe_appendN with (a := 1) (b := 4).
            ** apply (ScanG5_safeN tn L st s j r7 r9 H).
            ** rewrite (ScanG6_runN tn L st s j r7 r9 H).
              change (lp_run_safeN tn (1 + 3) (ScanG6N tn L st s j r7 r9)
                fixture_prog_full).
              eapply lp_run_safe_appendN with (a := 1) (b := 3).
              --- apply (ScanG6_safeN tn L st s j r7 r9 H).
              --- rewrite (ScanG7_run_anyN tn L st s j r7 r9 H).
                change (lp_run_safeN tn (1 + 2) (ScanG7N tn L st s j r7 r9)
                  fixture_prog_full).
                eapply lp_run_safe_appendN with (a := 1) (b := 2).
                +++ apply (ScanG7_safe_hitN tn L st s j r7 r9 H Hmatch).
                +++ rewrite (SG1_runN tn L st s j r7 r9 H Hmatch).
                  change (lp_run_safeN tn (1 + 1) (SG1N tn L st s j r7 r9)
                    fixture_prog_full).
                  eapply lp_run_safe_appendN with (a := 1) (b := 1).
                  *** apply (SG1_safeN tn L st s j r7 r9 H Hmatch).
                  *** rewrite (SG2_runN tn L st s j r7 r9 H Hmatch).
                    change (lp_run_safeN tn (1 + 0) (SG2N tn L st s j r7 r9)
                      fixture_prog_full).
                    eapply lp_run_safe_appendN with (a := 1) (b := 0).
                    ---- apply (SG2_safeN tn L st s j r7 r9 H Hmatch).
                    ---- cbn. exact I.
Qed.

Lemma ScanG_skip_mismatch_safeN :
  forall tn n L st s j r7 r9,
    j + n < 184 ->
    (forall k, k < n -> (j + k) / 8 <> st) ->
    ScanGInvN tn L j ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    lp_run_safeN tn (9 * n) (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  induction n as [|n IH]; intros L st s j r7 r9 Hbound Hmis Hinv Hall.
  - cbn. exact I.
  - assert (Hne : j / 8 <> st).
    { pose proof (Hmis 0 ltac:(lia)) as H0.
      replace (j + 0) with j in H0 by lia. exact H0. }
    assert (Hj1 : j + 1 < 184) by lia.
    destruct (ScanG_cycle_run_mismatchN tn L st s j r7 r9 Hinv Hne Hj1)
      as [r7' [r9' Hrun]].
    assert (Hle : j + 1 + n < 184) by lia.
    assert (Hmis' : forall k, k < n -> ((j + 1) + k) / 8 <> st).
    { intros k Hk. replace ((j + 1) + k) with (j + (k + 1)) by lia.
      apply Hmis. lia. }
    assert (Hinv1 : ScanGInvN tn L (j + 1))
      by (apply (ScanGInv_of_allN tn L j (j + 1));
          [exact Hinv|exact Hall|lia]).
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    rewrite Hfuel.
    eapply lp_run_safe_appendN with (a := 9) (b := 9 * n).
    + apply (ScanG_safe_nine_mismatchN tn L st s j r7 r9 Hinv Hne).
    + rewrite Hrun. apply (IH L st s (j + 1) r7' r9' Hle Hmis' Hinv1 Hall).
Qed.

Lemma ScanG_search_from_safeN :
  forall tn d k L st r7 r9,
    st < 23 -> k + d < 8 ->
    ScanGInvN tn L (8 * st + k) ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    lp_run_safeN tn (12 * d)
      (ScanG L st (k + d) (8 * st + k) r7 r9) fixture_prog_full.
Proof.
  induction d as [|d IH]; intros k L st r7 r9 Hst Hkd Hinv Hall.
  - replace (k + 0) with k by lia.
    replace (12 * 0) with 0 by lia.
    cbn. exact I.
  - assert (Hk : k < 8) by lia.
    assert (Hne : (8 * st + k) mod 8 <> k + S d).
    { rewrite (mod8_add st k Hk). lia. }
    assert (Hj1 : 8 * st + k + 1 < 184) by lia.
    destruct (ScanG_cycle_run_symbol_mismatchN tn L st (k + S d)
      (8 * st + k) r7 r9 Hinv (div8_add st k Hk) Hne Hj1)
      as [r7' [r9' Hrun]].
    assert (Hinv1 : ScanGInvN tn L (8 * st + (k + 1))).
    { replace (8 * st + (k + 1)) with (8 * st + k + 1) by lia.
      apply (ScanGInv_of_allN tn L (8 * st + k) (8 * st + k + 1));
        [exact Hinv|exact Hall|lia]. }
    assert (Hfuel : 12 * S d = 12 + 12 * d) by lia.
    rewrite Hfuel.
    eapply lp_run_safe_appendN with (a := 12) (b := 12 * d).
    + apply (SG_safe_twelve_mismatchN tn L st (k + S d)
        (8 * st + k) r7 r9 Hinv (div8_add st k Hk) Hne).
    + rewrite Hrun.
      replace (k + S d) with (k + 1 + d) by lia.
      replace (8 * st + k + 1) with (8 * st + (k + 1)) by lia.
      apply (IH (k + 1) L st r7' r9' Hst ltac:(lia) Hinv1 Hall).
Qed.

Lemma ScanG_search_row_safeN :
  forall tn L st s r7 r9,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInvN tn L 0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    lp_run_safeN tn (9 * (8 * st) + 12 * s)
      (ScanG L st s 0 r7 r9) fixture_prog_full.
Proof.
  intros tn L st s r7 r9 Hst Hs Hj Hinv Hall.
  assert (Hskip : forall k, k < 8 * st -> (0 + k) / 8 <> st).
  { intros k Hk. apply div8_ne_of_lt. exact Hk. }
  assert (Hbound : 0 + 8 * st < 184) by lia.
  destruct (ScanG_skip_mismatch_runN tn (8 * st) L st s 0 r7 r9
    Hbound Hskip Hinv Hall) as [r7' [r9' Hskiprun]].
  assert (Hinv0 : ScanGInvN tn L (8 * st + 0)).
  { replace (8 * st + 0) with (0 + 8 * st) by lia.
    apply (ScanGInv_of_allN tn L 0 (0 + 8 * st));
      [exact Hinv|exact Hall|lia]. }
  eapply lp_run_safe_appendN with (a := 9 * (8 * st)) (b := 12 * s).
  - apply (ScanG_skip_mismatch_safeN tn (8 * st) L st s 0 r7 r9
      Hbound Hskip Hinv Hall).
  - rewrite Hskiprun.
    replace (0 + 8 * st) with (8 * st + 0) by lia.
    replace (0 + s) with s by lia.
    apply (ScanG_search_from_safeN tn s 0 L st r7' r9'
      Hst ltac:(lia) Hinv0 Hall).
Qed.

Lemma ScanG_search_safeN :
  forall tn L st s r7 r9,
    st < 23 -> s < 8 ->
    ScanGInvN tn L 0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    lp_run_safeN tn (9 * (8 * st) + 12 * s + 10)
      (ScanG L st s 0 r7 r9) fixture_prog_full.
Proof.
  intros tn L st s r7 r9 Hst Hs Hinv Hall.
  assert (Hj : 8 * st + s < 184) by lia.
  destruct (ScanG_search_row_runN tn L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hrun]].
  assert (Hinvj : ScanGInvN tn L (8 * st + s)).
  { apply (ScanGInv_of_allN tn L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  eapply lp_run_safe_appendN with
    (a := 9 * (8 * st) + 12 * s) (b := 10).
  - apply (ScanG_search_row_safeN tn L st s r7 r9 Hst Hs Hj Hinv Hall).
  - rewrite Hrun.
    apply (SG_safe_ten_hitN tn L st s (8 * st + s) r7' r9' Hinvj).
    apply (div8_add st s); exact Hs.
Qed.

(** ** Search plus action plus writeback *)

Lemma ScanG_move0_halt0_safeN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run_safeN tn 25 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove Hhalt.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInvN tn (DL2N tn (SG3N tn L st s j r7 r9))
      j (head - 1))
    by (apply (SG_WriteInv_move0N tn L st s j r7 r9 head H HF Htn
          Hmatch Hsym Hpos Hmove)).
  change (lp_run_safeN tn (18 + 7) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 18) (b := 7).
  - change (lp_run_safeN tn (10 + 8) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 10) (b := 8).
    + apply (SG_safe_ten_hitN tn L st s j r7 r9 H Hmatch).
    + rewrite (SG_run_tenN tn L st s j r7 r9 H Hmatch).
      change (lp_run_safeN tn (6 + 2) (SG3N tn L st s j r7 r9)
        fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 6) (b := 2).
      * apply (action_prelude_safeN tn (SG3N tn L st s j r7 r9) j head HA).
      * rewrite (action_prelude_runN tn (SG3N tn L st s j r7 r9) j head HA).
        apply (action_move0_safeN tn (SG3N tn L st s j r7 r9) j head
          HA Hpos Hmove).
  - rewrite (ScanG_move0_runN tn L st s j r7 r9 head H HF Htn
      Hmatch Hsym Hpos Hmove).
    apply (writeback_halt0_safeN tn (DL2N tn (SG3N tn L st s j r7 r9))
      j (head - 1) Hwrite Hhalt).
Qed.

Lemma ScanG_move0_halt1_safeN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safeN tn 27 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove Hhalt.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInvN tn (DL2N tn (SG3N tn L st s j r7 r9))
      j (head - 1))
    by (apply (SG_WriteInv_move0N tn L st s j r7 r9 head H HF Htn
          Hmatch Hsym Hpos Hmove)).
  change (lp_run_safeN tn (18 + 9) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 18) (b := 9).
  - change (lp_run_safeN tn (10 + 8) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 10) (b := 8).
    + apply (SG_safe_ten_hitN tn L st s j r7 r9 H Hmatch).
    + rewrite (SG_run_tenN tn L st s j r7 r9 H Hmatch).
      change (lp_run_safeN tn (6 + 2) (SG3N tn L st s j r7 r9)
        fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 6) (b := 2).
      * apply (action_prelude_safeN tn (SG3N tn L st s j r7 r9) j head HA).
      * rewrite (action_prelude_runN tn (SG3N tn L st s j r7 r9) j head HA).
        apply (action_move0_safeN tn (SG3N tn L st s j r7 r9) j head
          HA Hpos Hmove).
  - rewrite (ScanG_move0_runN tn L st s j r7 r9 head H HF Htn
      Hmatch Hsym Hpos Hmove).
    apply (writeback_halt1_safeN tn (DL2N tn (SG3N tn L st s j r7 r9))
      j (head - 1) Hwrite Hhalt).
Qed.

Lemma ScanG_move1_halt0_safeN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run_safeN tn 27 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInvN tn (DMN tn (SG3N tn L st s j r7 r9)) j head)
    by (apply (SG_WriteInv_move1N tn L st s j r7 r9 head H HF
          Hmatch Hsym Hmove)).
  change (lp_run_safeN tn (20 + 7) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 20) (b := 7).
  - change (lp_run_safeN tn (16 + 4) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 16) (b := 4).
    + change (lp_run_safeN tn (10 + 6) (ScanG L st s j r7 r9)
        fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 10) (b := 6).
      * apply (SG_safe_ten_hitN tn L st s j r7 r9 H Hmatch).
      * rewrite (SG_run_tenN tn L st s j r7 r9 H Hmatch).
        apply (action_prelude_safeN tn (SG3N tn L st s j r7 r9) j head HA).
    + rewrite (ScanG_action_prelude_runN tn L st s j r7 r9 head H HF
        Hmatch Hsym).
      apply (action_move1_safeN tn (SG3N tn L st s j r7 r9) j head
        HA Hmove).
  - rewrite (ScanG_move1_runN tn L st s j r7 r9 head H HF Hmatch Hsym Hmove).
    apply (writeback_halt0_safeN tn (DMN tn (SG3N tn L st s j r7 r9))
      j head Hwrite Hhalt).
Qed.

Lemma ScanG_move1_halt1_safeN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safeN tn 29 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInvN tn (DMN tn (SG3N tn L st s j r7 r9)) j head)
    by (apply (SG_WriteInv_move1N tn L st s j r7 r9 head H HF
          Hmatch Hsym Hmove)).
  change (lp_run_safeN tn (20 + 9) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 20) (b := 9).
  - change (lp_run_safeN tn (16 + 4) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 16) (b := 4).
    + change (lp_run_safeN tn (10 + 6) (ScanG L st s j r7 r9)
        fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 10) (b := 6).
      * apply (SG_safe_ten_hitN tn L st s j r7 r9 H Hmatch).
      * rewrite (SG_run_tenN tn L st s j r7 r9 H Hmatch).
        apply (action_prelude_safeN tn (SG3N tn L st s j r7 r9) j head HA).
    + rewrite (ScanG_action_prelude_runN tn L st s j r7 r9 head H HF
        Hmatch Hsym).
      apply (action_move1_safeN tn (SG3N tn L st s j r7 r9) j head
        HA Hmove).
  - rewrite (ScanG_move1_runN tn L st s j r7 r9 head H HF Hmatch Hsym Hmove).
    apply (writeback_halt1_safeN tn (DMN tn (SG3N tn L st s j r7 r9))
      j head Hwrite Hhalt).
Qed.

Lemma ScanG_move2_halt0_safeN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run_safeN tn 27 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove Hhalt.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInvN tn (DR4N tn (SG3N tn L st s j r7 r9))
      j (head + 1))
    by (apply (SG_WriteInv_move2N tn L st s j r7 r9 head H HF Htn
          Hmatch Hsym Hmove)).
  change (lp_run_safeN tn (20 + 7) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 20) (b := 7).
  - change (lp_run_safeN tn (16 + 4) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 16) (b := 4).
    + change (lp_run_safeN tn (10 + 6) (ScanG L st s j r7 r9)
        fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 10) (b := 6).
      * apply (SG_safe_ten_hitN tn L st s j r7 r9 H Hmatch).
      * rewrite (SG_run_tenN tn L st s j r7 r9 H Hmatch).
        apply (action_prelude_safeN tn (SG3N tn L st s j r7 r9) j head HA).
    + rewrite (ScanG_action_prelude_runN tn L st s j r7 r9 head H HF
        Hmatch Hsym).
      apply (action_move2_safeN tn (SG3N tn L st s j r7 r9) j head
        HA Htn Hmove).
  - rewrite (ScanG_move2_runN tn L st s j r7 r9 head H HF Htn
      Hmatch Hsym Hmove).
    apply (writeback_halt0_safeN tn (DR4N tn (SG3N tn L st s j r7 r9))
      j (head + 1) Hwrite Hhalt).
Qed.

Lemma ScanG_move2_halt1_safeN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safeN tn 29 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove Hhalt.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInvN tn (DR4N tn (SG3N tn L st s j r7 r9))
      j (head + 1))
    by (apply (SG_WriteInv_move2N tn L st s j r7 r9 head H HF Htn
          Hmatch Hsym Hmove)).
  change (lp_run_safeN tn (20 + 9) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_appendN with (a := 20) (b := 9).
  - change (lp_run_safeN tn (16 + 4) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 16) (b := 4).
    + change (lp_run_safeN tn (10 + 6) (ScanG L st s j r7 r9)
        fixture_prog_full).
      eapply lp_run_safe_appendN with (a := 10) (b := 6).
      * apply (SG_safe_ten_hitN tn L st s j r7 r9 H Hmatch).
      * rewrite (SG_run_tenN tn L st s j r7 r9 H Hmatch).
        apply (action_prelude_safeN tn (SG3N tn L st s j r7 r9) j head HA).
    + rewrite (ScanG_action_prelude_runN tn L st s j r7 r9 head H HF
        Hmatch Hsym).
      apply (action_move2_safeN tn (SG3N tn L st s j r7 r9) j head
        HA Htn Hmove).
  - rewrite (ScanG_move2_runN tn L st s j r7 r9 head H HF Htn
      Hmatch Hsym Hmove).
    apply (writeback_halt1_safeN tn (DR4N tn (SG3N tn L st s j r7 r9))
      j (head + 1) Hwrite Hhalt).
Qed.

Print Assumptions ScanG_safe_nine_mismatchN.
Print Assumptions ScanG_search_safeN.
Print Assumptions ScanG_move0_halt0_safeN.
Print Assumptions ScanG_move1_halt0_safeN.
Print Assumptions ScanG_move2_halt0_safeN.
