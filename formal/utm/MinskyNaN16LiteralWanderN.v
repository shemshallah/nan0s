(** * Tape-size-parameterized head bounds and VM halting assembly

    [ok_runN_run_bounds] and its corollaries replay the [ok_run]
    head-bound certificates over [ok_runN tn].  [vm_loop_init_halted_from_boundsN]
    then proves the [N] literal VM halts at the final step of an
    address run, and [embed_both_vms_halted_of_head_boundsN] packages
    the literal VM, canonical VM and address-machine conclusions.
    The numeric and left-length discharge paths are parameterized by
    the tape size [tn]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralLoaderN MinskyNaN16LiteralImageN
  MinskyNaN16LiteralStaticSafety MinskyNaN16Run MinskyNaN16RunConcrete
  MinskyAddressRefinement MinskyNaN16LiteralValue
  MinskyTableData MinskyTable MinskyNaN16Lookup MinskyNaN16Words
  MinskyChartEncoding MinskyChartScan MinskyNaN16Universality
  MinskyNaN16LiteralScan MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralScanGeneric MinskyNaN16LiteralBody
  MinskyNaN16LiteralTableLink MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralBodyStep
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopStep
  MinskyNaN16LiteralLoopHalt MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralLoopIterN MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralLoopRepN MinskyNaN16LiteralLoopInitN
  MinskyNaN16Action MinskyNaN16Prelude MinskyNaN16StepSpec
  MinskyNaN16AddressStep MinskyLeftInfiniteEncode MinskyBookRawBuffer
  MinskyLeftInfinite MinskyWideSource.

Open Scope nat_scope.

Unset Implicit Arguments.

(** ** Base/N bounded representation conversion *)

Lemma nstate_window_rep_boundedN_base :
  forall tn table_base base K W c ns,
    nstate_window_rep_boundedN tn table_base base K W c ns <->
    nstate_window_rep_bounded table_base base K W c ns.
Proof.
  intros. unfold nstate_window_rep_boundedN,
    nstate_window_rep_bounded. tauto.
Qed.

(** ** Head bounds along an [ok_runN] certificate *)

Lemma ok_runN_run_bounds :
  forall n tn c K head,
    a_state c < 23 ->
    (forall z, a_tape c z < 8) ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < tn ->
    ok_runN tn n c K = true ->
    forall i, i <= n ->
      0 < head_of (address_run i address_step_indexed c) K /\
      head_of (address_run i address_step_indexed c) K + 1 < tn /\
      (i < n ->
        a_halted (address_run i address_step_indexed c) = false /\
        a_state (address_run i address_step_indexed c) < 23 /\
        (forall z, a_tape (address_run i address_step_indexed c) z < 8)).
Proof.
  induction n as [|n IH];
    intros tn c K head Hst Hsym Hhalt Hhead Hpos Hsucc Hok i Hi.
  - assert (Hi0 : i = 0) by lia. subst i.
    cbn [address_run].
    rewrite (head_of_eq c K head Hhead).
    split; [exact Hpos|]. split; [exact Hsucc|].
    intros Hlt. lia.
  - destruct i as [|i'].
    + cbn [address_run].
      rewrite (head_of_eq c K head Hhead).
      split; [exact Hpos|]. split; [exact Hsucc|].
      intros _. repeat split; assumption.
    + destruct (ok_runN_succ tn n c K Hok)
        as [e [Hfind [HhaltE [Hheadok Hok']]]].
      assert (Hin : In e minsky_entries).
      { eapply fixture_entry_in.
        - exact Hst.
        - apply Hsym.
        - exact Hfind. }
      assert (Hnewhead : head_of (address_step_with find_entry c) K =
          BodyNewHead (e_move e) head).
      { apply (head_of_step c K head e Hhalt Hfind Hhead Hin Hpos). }
      destruct (head_okN_true tn _ _ Hheadok) as [Hb0 Hb1].
      rewrite Hnewhead in Hb0, Hb1.
      assert (HheadStep : a_head (address_step_with find_entry c) =
          (Z.of_nat (BodyNewHead (e_move e) head) - Z.of_nat K)%Z).
      { rewrite (address_step_head c e Hhalt Hfind), Hhead.
        symmetry. apply (BodyNewHead_Z e head K Hin Hpos). }
      assert (HHaltStep : a_halted (address_step_with find_entry c) = false).
      { rewrite (address_step_halted c e Hhalt Hfind). exact HhaltE. }
      assert (HStateStep : a_state (address_step_with find_entry c) < 23).
      { rewrite (address_step_state c e Hhalt Hfind).
        apply minsky_entry_to_lt23. exact Hin. }
      assert (HSymStep : forall z,
          a_tape (address_step_with find_entry c) z < 8).
      { intro z. rewrite (address_step_tape c e Hhalt Hfind).
        apply write_at_lt8.
        - apply minsky_entry_write_lt8. exact Hin.
        - exact Hsym. }
      assert (HeqRun : address_run (S i') address_step_indexed c =
          address_run i' address_step_indexed
            (address_step_with find_entry c)).
      { rewrite (address_run_succ i' c Hhalt). reflexivity. }
      rewrite HeqRun.
      destruct (IH tn (address_step_with find_entry c) K
        (BodyNewHead (e_move e) head)
        HStateStep HSymStep HHaltStep HheadStep Hb0 Hb1 Hok' i' ltac:(lia))
        as [B1 [B2 B3]].
      split; [exact B1|]. split; [exact B2|].
      intros Hlt. apply B3. lia.
Qed.

Lemma ok_runN_head_slack :
  forall tn n c K head,
    a_state c < 23 ->
    (forall z, a_tape c z < 8) ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < tn ->
    ok_runN tn n c K = true ->
    forall i, i < n ->
      (0 < a_head (address_run i address_step_indexed c) +
           Z.of_nat K)%Z.
Proof.
  intros tn n c K head Hst Hsym Hhalt Hhead Hpos Hsucc Hok i Hi.
  destruct (ok_runN_run_bounds n tn c K head Hst Hsym Hhalt Hhead Hpos Hsucc
    Hok i ltac:(lia)) as [B1 _].
  unfold head_of in B1. lia.
Qed.

Lemma ok_runN_new_head_bound :
  forall tn n c K head,
    a_state c < 23 ->
    (forall z, a_tape c z < 8) ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < tn ->
    ok_runN tn n c K = true ->
    forall i, i < n -> forall e j,
      scan_index_from 0
        (a_state (address_run i address_step_indexed c))
        (a_tape (address_run i address_step_indexed c)
          (a_head (address_run i address_step_indexed c))) nan16_rows =
        Some (j, nan16_row e) ->
      Z.to_nat (a_head (address_run i address_step_indexed c) +
        e_move e + Z.of_nat K) < tn.
Proof.
  intros tn n c K head Hst Hsym Hhalt Hhead Hpos Hsucc Hok i Hi e j Hscan.
  set (ci := address_run i address_step_indexed c).
  destruct (ok_runN_run_bounds n tn c K head Hst Hsym Hhalt Hhead Hpos Hsucc
    Hok i ltac:(lia)) as [Bi1 [Bi2 Bi3]].
  destruct (Bi3 Hi) as [Hhalt_i [Hstate_i Hsym_i]].
  destruct (ok_runN_run_bounds n tn c K head Hst Hsym Hhalt Hhead Hpos Hsucc
    Hok (S i) ltac:(lia)) as [Bs1 [Bs2 _]].
  destruct (scan_index_nan16_rows_some (a_state ci) (a_tape ci (a_head ci))
    j (nan16_row e) Hscan) as [e' [Hlu Hrow']].
  assert (Hfind' : find_entry (a_state ci) (a_tape ci (a_head ci)) = Some e').
  { rewrite find_entry_scan_all.
    rewrite <- (nan16_lookup_agrees_all (a_state ci) (a_tape ci (a_head ci))).
    exact Hlu. }
  assert (Hin' : In e' minsky_entries).
  { eapply fixture_entry_in.
    - exact Hstate_i.
    - apply Hsym_i.
    - exact Hfind'. }
  assert (HheadSucc : head_of (address_run (S i) address_step_indexed c) K =
      Z.to_nat (a_head ci + e_move e' + Z.of_nat K)).
  { assert (HstepHead : a_head (address_step_indexed ci) =
        (a_head ci + e_move e')%Z).
    { change (address_step_indexed ci) with
        (address_step_with find_entry ci).
      apply (address_step_head ci e' Hhalt_i Hfind'). }
    unfold head_of.
    rewrite (address_run_succ_step i c).
    fold ci.
    rewrite HstepHead.
    reflexivity. }
  rewrite HheadSucc in Bs2.
  assert (HmoveNat : Z.to_nat (e_move e + 1) = Z.to_nat (e_move e' + 1)).
  { assert (Hnth : nth 3 (nan16_row e) 0 = nth 3 (nan16_row e') 0)
      by (rewrite Hrow'; reflexivity).
    unfold nan16_row in Hnth.
    rewrite (row_field3 e), (row_field3 e') in Hnth.
    exact Hnth. }
  destruct (minsky_entry_move_cases e' Hin') as [Hm | [Hm | Hm]];
    rewrite Hm in *; unfold head_of in Bs2, Bi1; lia.
Qed.

(** ** [ok_runN] from a zipper bisimulation run *)

Theorem ok_runN_of_bisim_run :
  forall n tn cfg c Kw,
    config_bisim cfg c ->
    (forall i, i < n ->
      exists e, find_entry (c_state (run i cfg)) (read (c_tape (run i cfg))) =
                  Some e /\ e_halt e = false) ->
    (forall i, i <= n ->
      0 < head_of (address_run i address_step_indexed c) Kw /\
      head_of (address_run i address_step_indexed c) Kw + 1 < tn) ->
    ok_runN tn n c Kw = true.
Proof.
  induction n as [|n IH];
    intros tn cfg c Kw Hsim Hfinds Hbounds.
  - reflexivity.
  - destruct Hsim as [Hs [Hh Htape]].
    destruct (Hfinds 0 ltac:(lia)) as [e0 [Hf0 HhaltE]].
    cbn [run] in Hf0.
    assert (HfindEq : find_entry (a_state c) (a_tape c (a_head c)) =
        Some e0).
    { rewrite <- Hs.
      rewrite <- (tape_bisim_read (c_tape cfg) (a_head c) (a_tape c) Htape).
      exact Hf0. }
    assert (Hheadok : head_okN tn (address_step_with find_entry c) Kw = true).
    { unfold head_okN. apply andb_true_intro. split.
      - apply Nat.ltb_lt. rewrite <- run1_address_step.
        destruct (Hbounds 1 ltac:(lia)) as [B1 _]. exact B1.
      - apply Nat.ltb_lt. rewrite <- run1_address_step.
        destruct (Hbounds 1 ltac:(lia)) as [_ B2]. exact B2. }
    assert (Hoktail : ok_runN tn n (address_step_with find_entry c) Kw = true).
    { apply (IH tn (step cfg) (address_step_with find_entry c) Kw).
      - exact (zipper_address_step_bisim cfg c
          (conj Hs (conj Hh Htape))).
      - intros i Hi.
        destruct (c_halted cfg) eqn:Ehcfg.
        + assert (Hstepcfg : step cfg = cfg).
          { unfold step. rewrite Ehcfg. reflexivity. }
          rewrite Hstepcfg.
          apply (Hfinds i ltac:(lia)).
        + assert (Hrunstep : run (S i) cfg = run i (step cfg)).
          { cbn [run]. rewrite Ehcfg. reflexivity. }
          rewrite <- Hrunstep.
          apply (Hfinds (S i) ltac:(lia)).
      - intros i Hi.
        destruct (a_halted c) eqn:Eh.
        + assert (Hstepc : address_step_with find_entry c = c).
          { unfold address_step_with. rewrite Eh. reflexivity. }
          rewrite Hstepc.
          destruct (Hbounds i ltac:(lia)) as [B1 B2]. auto.
        + assert (Hsr : address_run i address_step_indexed
              (address_step_with find_entry c) =
              address_run (S i) address_step_indexed c).
          { rewrite (address_run_succ i c Eh). reflexivity. }
          rewrite Hsr.
          destruct (Hbounds (S i) ltac:(lia)) as [B1 B2]. auto. }
    cbn [ok_runN]. rewrite HfindEq, HhaltE. cbn.
    apply andb_true_intro. split; [exact Hheadok|exact Hoktail].
Qed.

Corollary ok_runN_of_embed_run :
  forall tn n cfg Kw,
    (forall i, i < n ->
      exists e, find_entry (c_state (run i cfg)) (read (c_tape (run i cfg))) =
                  Some e /\ e_halt e = false) ->
    (forall i, i <= n ->
      0 < head_of (address_run i address_step_indexed
          (embed_config cfg 0)) Kw /\
      head_of (address_run i address_step_indexed
          (embed_config cfg 0)) Kw + 1 < tn) ->
    ok_runN tn n (embed_config cfg 0) Kw = true.
Proof.
  intros tn n cfg Kw Hfinds Hbounds.
  exact (ok_runN_of_bisim_run n tn cfg (embed_config cfg 0) Kw
    (embed_config_bisim cfg 0) Hfinds Hbounds).
Qed.

(** ** Literal VM halting at the final bounded step *)

Theorem vm_loop_init_halted_from_boundsN :
  forall tn c K n head,
    head < 2 ^ 32 ->
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < tn ->
    (forall i, i < n ->
      (0 < a_head (address_run i address_step_indexed c) +
           Z.of_nat K)%Z) ->
    (forall i, i < n -> forall e j,
       scan_index_from 0
         (a_state (address_run i address_step_indexed c))
         (a_tape (address_run i address_step_indexed c)
           (a_head (address_run i address_step_indexed c))) nan16_rows =
         Some (j, nan16_row e) ->
       Z.to_nat (a_head (address_run i address_step_indexed c) +
         e_move e + Z.of_nat K) < tn) ->
    a_halted (address_run n address_step_indexed c) = true ->
    nan16_vm_halted
      (vm_run n (vm_of_lp_loop_initN tn c K n head)
        fixture_table fixture_table_base).
Proof.
  intros tn c K n head Hhead32 Hst Hhalt Hhead Hlt8 Hpos Hsucc Hwin Hnew
    Hrunhalt.
  assert (Hentry : entry_ok (vm_of_lp_loop_initN tn c K n head)
      fixture_table fixture_table_base fixture_tape_base).
  { apply (vm_of_loop_init_entry_okN tn c K n head
      Hst Hhalt Hhead Hpos Hsucc Hhead32). }
  destruct (vm_run_refines_fixture n (vm_of_lp_loop_initN tn c K n head)
    Hentry) as [_ Hrel].
  rewrite vm_to_nstate_loop_initN in Hrel.
  destruct Hrel as [_ [_ [Hnhrel _]]].
  assert (HrepInitN : nstate_window_rep_boundedN tn fixture_table_base
      fixture_tape_base K tn c
      (lp_nstateN tn (lp_loop_initN tn c K n head) head)).
  { apply (lp_loop_init_repN tn c K n head
      Hst Hhalt Hhead Hlt8 Hpos Hsucc Hhead32). }
  assert (HrepInitB : nstate_window_rep_bounded fixture_table_base
      fixture_tape_base K tn c
      (lp_nstateN tn (lp_loop_initN tn c K n head) head)).
  { apply (proj1 (nstate_window_rep_boundedN_base tn fixture_table_base
      fixture_tape_base K tn c
      (lp_nstateN tn (lp_loop_initN tn c K n head) head))).
    exact HrepInitN. }
  assert (HrepB : nstate_window_rep_bounded fixture_table_base fixture_tape_base
      K tn (address_run n address_step_indexed c)
      (nrun n fixture_table fixture_table_base fixture_tape_base
        (lp_nstateN tn (lp_loop_initN tn c K n head) head))).
  { apply (bounded_addr_run_rep n K tn c
      (lp_nstateN tn (lp_loop_initN tn c K n head) head) Hwin Hnew HrepInitB). }
  destruct HrepB as [_ [_ [_ [_ [HnhB _]]]]].
  rewrite Hrunhalt in HnhB.
  unfold nan16_vm_halted.
  change (n_halt (vm_to_nstate
    (vm_run n (vm_of_lp_loop_initN tn c K n head)
      fixture_table fixture_table_base)) <> 0).
  rewrite Hnhrel. rewrite HnhB. discriminate.
Qed.

Lemma embed_new_head_bound2N :
  forall tn rows c0 Kw m,
    lic_halted c0 = false ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (0 < Kw)%nat ->
    (forall i, i <= m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    forall i, i < m -> forall e j,
      scan_index_from 0
        (a_state (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)))
        (a_tape (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0))
          (a_head (address_run i address_step_indexed
            (embed_config (lic_native_init rows c0 Kw) 0)))) nan16_rows =
        Some (j, nan16_row e) ->
      Z.to_nat (a_head (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) +
        e_move e + Z.of_nat Kw) < tn.
Proof.
  intros tn rows c0 Kw m Hhalt0 Hbefore Hmpos HKwpos HheadBounds.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  assert (Hcfgstate : c_state cfg = 5).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  assert (Hcfghalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (HKwbound : (Kw + 1 < tn)%nat).
  { destruct (HheadBounds 0 ltac:(lia)) as [_ B2].
    unfold head_of in B2. cbn [address_run] in B2.
    assert (HaHeadEmb : a_head (embed_config
        (lic_native_init rows c0 Kw) 0) = 0%Z) by reflexivity.
    rewrite HaHeadEmb in B2.
    replace (0 + Z.of_nat Kw)%Z with (Z.of_nat Kw) in B2 by lia.
    rewrite Nat2Z.id in B2. exact B2. }
  assert (Hstate5 : a_state emb < 23).
  { unfold emb, embed_config. cbn [a_state]. rewrite Hcfgstate. lia. }
  assert (HhaltF : a_halted emb = false).
  { unfold emb, embed_config. cbn [a_halted]. exact Hcfghalt. }
  assert (HheadEq : a_head emb = (Z.of_nat Kw - Z.of_nat Kw)%Z).
  { unfold emb, embed_config. cbn [a_head]. lia. }
  assert (Htape8 : forall z, a_tape emb z < 8).
  { unfold emb, cfg.
    exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt0). }
  assert (Hokm1 : ok_runN tn (m - 1) emb Kw = true).
  { apply (ok_runN_of_embed_run tn (m - 1) cfg Kw).
    - exact (config_find_of_address_bounds (m - 1) cfg
        ltac:(rewrite Hcfgstate; lia) Htape8
        ltac:(intros i Hi; apply Hbefore; lia)).
    - intros i Hi. destruct (HheadBounds i ltac:(lia)) as [B1 B2].
      split; [exact B1 | exact B2]. }
  assert (Hnewbound : forall i, i < m -> forall e j,
      scan_index_from 0
        (a_state (address_run i address_step_indexed emb))
        (a_tape (address_run i address_step_indexed emb)
          (a_head (address_run i address_step_indexed emb))) nan16_rows =
        Some (j, nan16_row e) ->
      Z.to_nat (a_head (address_run i address_step_indexed emb) +
        e_move e + Z.of_nat Kw) < tn).
  { intros i Hi e j Hij.
    destruct (Nat.eq_dec i (m - 1)) as [HiLast | HiNotLast].
    - subst i.
      set (ci := address_run (m - 1) address_step_indexed emb).
      assert (Hhalt_i : a_halted ci = false).
      { pose proof (every_zipper_run_has_address_refinement (m - 1) cfg 0)
          as Hbis.
        destruct Hbis as [_ [Hh_i _]].
        unfold ci, emb. rewrite <- Hh_i. unfold cfg in Hbefore.
        apply Hbefore. lia. }
      destruct (address_run_head_displacement (m - 1) emb Hstate5 Htape8)
        as [_ [_ [Hdisj | [Hstate_i Hsym_i]]]].
      + unfold ci in Hhalt_i. rewrite Hdisj in Hhalt_i. discriminate.
      + destruct (scan_index_nan16_rows_some (a_state ci)
          (a_tape ci (a_head ci)) j (nan16_row e) Hij)
          as [e' [Hlu Hrow']].
        assert (Hfind' : find_entry (a_state ci) (a_tape ci (a_head ci)) =
            Some e').
        { rewrite find_entry_scan_all.
          rewrite <- (nan16_lookup_agrees_all (a_state ci)
            (a_tape ci (a_head ci))).
          exact Hlu. }
        assert (Hin' : In e' minsky_entries).
        { eapply fixture_entry_in.
          - exact Hstate_i.
          - apply Hsym_i.
          - exact Hfind'. }
        assert (HheadSucc : head_of (address_run m address_step_indexed emb)
            Kw = Z.to_nat (a_head ci + e_move e' + Z.of_nat Kw)).
        { assert (HstepHead : a_head (address_step_indexed ci) =
              (a_head ci + e_move e')%Z).
          { change (address_step_indexed ci) with
              (address_step_with find_entry ci).
            apply (address_step_head ci e' Hhalt_i Hfind'). }
          assert (HmEq : m = S (m - 1)) by lia.
          unfold head_of.
          rewrite HmEq.
          rewrite (address_run_succ_step (m - 1) emb).
          fold ci.
          rewrite HstepHead.
          reflexivity. }
        assert (Hfinal : Z.to_nat (a_head ci + e_move e' +
            Z.of_nat Kw) + 1 < tn).
        { assert (Hfin2 : head_of (address_run m address_step_indexed emb)
              Kw + 1 < tn).
          { destruct (HheadBounds m (le_n m)) as [_ Hb]. exact Hb. }
          rewrite HheadSucc in Hfin2. exact Hfin2. }
        assert (Hpos_i : 0 < head_of ci Kw).
        { destruct (HheadBounds (m - 1) ltac:(lia)) as [B1 _]. exact B1. }
        assert (HmoveNat : Z.to_nat (e_move e + 1) =
            Z.to_nat (e_move e' + 1)).
        { assert (Hnth : nth 3 (nan16_row e) 0 = nth 3 (nan16_row e') 0)
            by (rewrite Hrow'; reflexivity).
          unfold nan16_row in Hnth.
          rewrite (row_field3 e), (row_field3 e') in Hnth.
          exact Hnth. }
        destruct (minsky_entry_move_cases e' Hin') as [Hm | [Hm | Hm]];
          unfold head_of in Hpos_i; lia.
    - exact (ok_runN_new_head_bound tn (m - 1) emb Kw Kw Hstate5 Htape8
        HhaltF HheadEq ltac:(lia) ltac:(lia) Hokm1 i ltac:(lia) e j Hij). }
  exact Hnewbound.
Qed.

Theorem embed_vm_halted_of_head_boundsN :
  forall tn rows c0 Kw m,
    tape_lo + tn <= 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (forall i, i <= m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
        fixture_table fixture_table_base).
Proof.
  intros tn rows c0 Kw m Htn Hhalt0 Hhaltm Hbefore Hmpos HheadBounds.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  assert (Hcfgstate : c_state cfg = 5).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  assert (Hcfghalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hstate5 : a_state emb < 23).
  { unfold emb, embed_config. cbn [a_state]. rewrite Hcfgstate. lia. }
  assert (HhaltF : a_halted emb = false).
  { unfold emb, embed_config. cbn [a_halted]. exact Hcfghalt. }
  assert (HheadEq : a_head emb = (Z.of_nat Kw - Z.of_nat Kw)%Z).
  { unfold emb, embed_config. cbn [a_head]. lia. }
  assert (Htape8 : forall z, a_tape emb z < 8).
  { unfold emb, cfg.
    exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt0). }
  assert (Hslack : forall i, i < m ->
      (0 < a_head (address_run i address_step_indexed emb) +
           Z.of_nat Kw)%Z).
  { intros i Hi.
    destruct (HheadBounds i ltac:(lia)) as [B1 _].
    unfold head_of in B1. unfold emb, cfg. lia. }
  assert (HKwpos : (0 < Kw)%nat).
  { destruct (HheadBounds 0 ltac:(lia)) as [B1 _].
    unfold head_of in B1. cbn [address_run] in B1.
    assert (HaHeadEmb : a_head (embed_config
        (lic_native_init rows c0 Kw) 0) = 0%Z) by reflexivity.
    rewrite HaHeadEmb in B1.
    replace (0 + Z.of_nat Kw)%Z with (Z.of_nat Kw) in B1 by lia.
    rewrite Nat2Z.id in B1. exact B1. }
  assert (HKwbound : (Kw + 1 < tn)%nat).
  { destruct (HheadBounds 0 ltac:(lia)) as [_ B2].
    unfold head_of in B2. cbn [address_run] in B2.
    assert (HaHeadEmb : a_head (embed_config
        (lic_native_init rows c0 Kw) 0) = 0%Z) by reflexivity.
    rewrite HaHeadEmb in B2.
    replace (0 + Z.of_nat Kw)%Z with (Z.of_nat Kw) in B2 by lia.
    rewrite Nat2Z.id in B2. exact B2. }
  assert (Hnewbound : forall i, i < m -> forall e j,
      scan_index_from 0
        (a_state (address_run i address_step_indexed emb))
        (a_tape (address_run i address_step_indexed emb)
          (a_head (address_run i address_step_indexed emb))) nan16_rows =
        Some (j, nan16_row e) ->
      Z.to_nat (a_head (address_run i address_step_indexed emb) +
        e_move e + Z.of_nat Kw) < tn).
  { exact (embed_new_head_bound2N tn rows c0 Kw m Hhalt0 Hbefore Hmpos
      HKwpos HheadBounds). }
  assert (HKw32 : Kw < 2 ^ 32).
  { destruct (HheadBounds 0 ltac:(lia)) as [_ Hup].
    assert (Hhead0 : head_of (address_run 0 address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw = Kw).
    { unfold head_of. cbn [address_run].
      change (Z.to_nat (a_head (embed_config
        (lic_native_init rows c0 Kw) 0) + Z.of_nat Kw) = Kw).
      assert (HaHeadEmb : a_head (embed_config
        (lic_native_init rows c0 Kw) 0) = 0%Z) by reflexivity.
      rewrite HaHeadEmb.
      replace (0 + Z.of_nat Kw)%Z with (Z.of_nat Kw) by lia.
      apply Nat2Z.id. }
    rewrite Hhead0 in Hup.
    unfold tape_lo in Htn. lia. }
  apply (vm_loop_init_halted_from_boundsN tn emb Kw m Kw HKw32
    Hstate5 HhaltF HheadEq Htape8 ltac:(lia) ltac:(lia) Hslack Hnewbound).
  pose proof (every_zipper_run_has_address_refinement m cfg 0) as Hbis.
  destruct Hbis as [_ [Hh_m _]].
  unfold emb. rewrite <- Hh_m. exact Hhaltm.
Qed.

Theorem embed_both_vms_halted_of_head_boundsN :
  forall tn rows c0 Kw m,
    tape_lo + tn <= 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (forall i, i <= m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros tn rows c0 Kw m Htn Hhalt0 Hhaltm Hbefore Hmpos HheadBounds.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  assert (Hlp : nan16_vm_halted
      (vm_run m (vm_of_lp_loop_initN tn emb Kw m Kw)
        fixture_table fixture_table_base)).
  { exact (embed_vm_halted_of_head_boundsN tn rows c0 Kw m Htn Hhalt0 Hhaltm
      Hbefore Hmpos HheadBounds). }
  assert (Hrunhalt : a_halted (address_run m address_step_indexed emb) =
      true).
  { pose proof (every_zipper_run_has_address_refinement m cfg 0) as Hbis.
    destruct Hbis as [_ [Hh_m _]].
    unfold emb. rewrite <- Hh_m. exact Hhaltm. }
  assert (HrepFull0 : nstate_window_rep fixture_table_base fixture_tape_base
      Kw emb (vm_to_nstate (nan16_vm_of_addr Kw emb))).
  { apply (nan16_vm_of_addr_window_rep Kw emb).
    unfold emb, embed_config. cbn [a_head]. lia. }
  assert (Hslack : forall i, i < m ->
      (0 < a_head (address_run i address_step_indexed emb) +
           Z.of_nat Kw)%Z).
  { intros i Hi.
    destruct (HheadBounds i ltac:(lia)) as [B1 _].
    unfold head_of in B1. unfold emb, cfg. lia. }
  assert (HrepFull : nstate_window_rep fixture_table_base fixture_tape_base
      Kw (address_run m address_step_indexed emb)
      (nrun m fixture_table fixture_table_base fixture_tape_base
        (vm_to_nstate (nan16_vm_of_addr Kw emb)))).
  { apply (nan16_addr_run_rep m Kw emb
      (vm_to_nstate (nan16_vm_of_addr Kw emb)) Hslack HrepFull0). }
  destruct HrepFull as [_ [_ [_ [HnhF _]]]].
  rewrite Hrunhalt in HnhF.
  assert (Hentry : entry_ok (nan16_vm_of_addr Kw emb)
      fixture_table fixture_table_base fixture_tape_base)
    by (apply nan16_vm_of_addr_entry_ok).
  pose proof (nan16_vm_run_halt_cell m _ Hentry) as Hcell.
  split; [exact Hlp|]. split.
  - unfold nan16_vm_halted. rewrite Hcell, HnhF. discriminate.
  - exact Hrunhalt.
Qed.

(** ** Numeric head-bound discharge at tape size [tn] *)

Lemma embed_head_bounds_of_numcondsN :
  forall cfg Kw m tn i,
    a_state (embed_config cfg 0) < 23 ->
    (forall z, a_tape (embed_config cfg 0) z < 8) ->
    (i <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < tn)%nat ->
    0 < head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw /\
    head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw + 1 < tn.
Proof.
  intros cfg Kw m tn i Hst Hsym Hi HmKw Hsum.
  set (emb := embed_config cfg 0).
  destruct (address_run_head_displacement i emb Hst Hsym)
    as [D1 [D2 _]].
  assert (HaHeadEmb : a_head emb = 0%Z) by reflexivity.
  unfold head_of.
  pose proof (Z2Nat.id
    (a_head (address_run i address_step_indexed emb) + Z.of_nat Kw)
    ltac:(lia)) as Hid.
  split; lia.
Qed.

Lemma lic_native_init_head_bounds_of_numcondsN :
  forall rows c0 Kw m tn i,
    lic_halted c0 = false ->
    (i <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < tn)%nat ->
    0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
    head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn.
Proof.
  intros rows c0 Kw m tn i Hhalt0 Hi HmKw Hsum.
  assert (Hcfgstate :
      c_state (lic_native_init rows c0 Kw) = 5).
  { unfold lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  apply (embed_head_bounds_of_numcondsN
    (lic_native_init rows c0 Kw) Kw m tn i).
  - unfold embed_config. cbn [a_state]. rewrite Hcfgstate. lia.
  - exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt0).
  - exact Hi.
  - exact HmKw.
  - exact Hsum.
Qed.

Theorem embed_both_vms_halted_of_numcondsN :
  forall tn rows c0 Kw m,
    tape_lo + tn <= 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < tn)%nat ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros tn rows c0 Kw m Htn Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum.
  exact (embed_both_vms_halted_of_head_boundsN tn rows c0 Kw m Htn Hhalt0
    Hhaltm Hbefore Hmpos
    (fun i Hi => lic_native_init_head_bounds_of_numcondsN rows c0 Kw m tn i
      Hhalt0 Hi HmKw Hsum)).
Qed.

Theorem embed_lic_eventually_both_vms_halted_numcondsN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig)
         (tn : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    left_infinite_eventually_halts rows c0 ->
    tape_lo + tn <= 2 ^ 32 ->
    (forall Kw m, (m <= Kw)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      (m < Kw)%nat /\ (Kw + m + 1 < tn)%nat) ->
    exists Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (vm_of_lp_loop_initN tn
            (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 tn Hwf Hne Hlen Hok Hhalt0 Hsrc Htn Hnum.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [_ Hbefore]]]]]].
  destruct (Hnum Kw m HmKw Hhaltm Hbefore) as [HmKw' Hsum].
  exists Kw, m. split; [exact HmKw|].
  exact (embed_both_vms_halted_of_numcondsN tn rows c0 Kw m Htn Hhalt0
    Hhaltm Hbefore Hmpos HmKw' Hsum).
Qed.

(** ** Left-length wander discharge at tape size [tn] *)

Lemma embed_head_bounds_of_lenboundsN :
  forall cfg Kw tn i,
    (2 <= tn)%nat ->
    (Z.of_nat (Datatypes.length (t_left (c_tape cfg))) <
     Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) -
     Z.of_nat (left_empty_count i cfg) + Z.of_nat Kw)%Z ->
    (Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) -
     Z.of_nat (left_empty_count i cfg) + Z.of_nat Kw <=
     Z.of_nat (tn - 2) +
       Z.of_nat (Datatypes.length (t_left (c_tape cfg))))%Z ->
    0 < head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw /\
    head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw + 1 < tn.
Proof.
  intros cfg Kw tn i Htn Hlo Hhi.
  pose proof (embed_head_displacement_formula i cfg
    (embed_config cfg 0) (embed_config_bisim cfg 0)) as Hf.
  assert (HaHeadEmb : a_head (embed_config cfg 0) = 0%Z) by reflexivity.
  rewrite HaHeadEmb in Hf.
  assert (HtnZ : (Z.of_nat (tn - 2) = Z.of_nat tn - 2)%Z) by lia.
  unfold head_of.
  pose proof (Z2Nat.id
    (a_head (address_run i address_step_indexed (embed_config cfg 0)) +
     Z.of_nat Kw) ltac:(lia)) as Hid.
  split; lia.
Qed.

Theorem embed_both_vms_halted_of_lenboundsN :
  forall tn rows c0 Kw m,
    tape_lo + tn <= 2 ^ 32 ->
    (2 <= tn)%nat ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (forall i, i <= m ->
      (Z.of_nat (Datatypes.length
          (t_left (c_tape (lic_native_init rows c0 Kw)))) <
       Z.of_nat (Datatypes.length
          (t_left (c_tape (run i (lic_native_init rows c0 Kw))))) -
       Z.of_nat (left_empty_count i (lic_native_init rows c0 Kw)) +
       Z.of_nat Kw)%Z /\
      (Z.of_nat (Datatypes.length
          (t_left (c_tape (run i (lic_native_init rows c0 Kw))))) -
       Z.of_nat (left_empty_count i (lic_native_init rows c0 Kw)) +
       Z.of_nat Kw <=
       Z.of_nat (tn - 2) + Z.of_nat (Datatypes.length
          (t_left (c_tape (lic_native_init rows c0 Kw)))))%Z) ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros tn rows c0 Kw m Htn Htn2 Hhalt0 Hhaltm Hbefore Hmpos Hlen.
  exact (embed_both_vms_halted_of_head_boundsN tn rows c0 Kw m Htn Hhalt0
    Hhaltm Hbefore Hmpos
    (fun i Hi => embed_head_bounds_of_lenboundsN
      (lic_native_init rows c0 Kw) Kw tn i Htn2
      (proj1 (Hlen i Hi)) (proj2 (Hlen i Hi)))).
Qed.

(** ** Unconditional left-length wander discharge *)

Lemma embed_head_bounds_of_wanderN :
  forall cfg Kw m tn i,
    (i <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < tn)%nat ->
    0 < head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw /\
    head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw + 1 < tn.
Proof.
  intros cfg Kw m tn i Hi HmKw Hsum.
  destruct (left_len_sub_count_bounds i cfg) as [Hlo Hhi].
  pose proof (embed_head_displacement_formula i cfg
    (embed_config cfg 0) (embed_config_bisim cfg 0)) as Hf.
  assert (HaHeadEmb : a_head (embed_config cfg 0) = 0%Z) by reflexivity.
  rewrite HaHeadEmb in Hf.
  assert (HheadZ : (a_head (address_run i address_step_indexed
      (embed_config cfg 0)) + Z.of_nat Kw =
      Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) -
      Z.of_nat (Datatypes.length (t_left (c_tape cfg))) -
      Z.of_nat (left_empty_count i cfg) + Z.of_nat Kw)%Z) by lia.
  assert (HiZ : (Z.of_nat i <= Z.of_nat m)%Z) by lia.
  assert (HmKwZ : (Z.of_nat m < Z.of_nat Kw)%Z) by lia.
  unfold head_of.
  pose proof (Z2Nat.id
    (a_head (address_run i address_step_indexed (embed_config cfg 0)) +
     Z.of_nat Kw) ltac:(lia)) as Hid.
  split; lia.
Qed.

Theorem embed_both_vms_halted_of_wanderN :
  forall tn rows c0 Kw m,
    tape_lo + tn <= 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < tn)%nat ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros tn rows c0 Kw m Htn Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum.
  exact (embed_both_vms_halted_of_head_boundsN tn rows c0 Kw m Htn Hhalt0
    Hhaltm Hbefore Hmpos
    (fun i Hi => embed_head_bounds_of_wanderN
      (lic_native_init rows c0 Kw) Kw m tn i Hi HmKw Hsum)).
Qed.

Theorem embed_lic_eventually_both_vms_halted_wanderN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig)
         (tn : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    left_infinite_eventually_halts rows c0 ->
    tape_lo + tn <= 2 ^ 32 ->
    (forall Kw m, (m <= Kw)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      (m < Kw)%nat /\ (Kw + m + 1 < tn)%nat) ->
    exists Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (vm_of_lp_loop_initN tn
            (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 tn Hwf Hne Hlen Hok Hhalt0 Hsrc Htn Hnum.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [_ Hbefore]]]]]].
  destruct (Hnum Kw m HmKw Hhaltm Hbefore) as [HmKw' Hsum].
  exists Kw, m. split; [exact HmKw|].
  exact (embed_both_vms_halted_of_wanderN tn rows c0 Kw m Htn Hhalt0
    Hhaltm Hbefore Hmpos HmKw' Hsum).
Qed.

Theorem embed_lic_eventually_both_vms_halted_headboundsN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig)
         (tn : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    left_infinite_eventually_halts rows c0 ->
    tape_lo + tn <= 2 ^ 32 ->
    (forall Kw m, (m <= Kw)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      (forall i, i <= m ->
        0 < head_of (address_run i address_step_indexed
            (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
        head_of (address_run i address_step_indexed
            (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn)) ->
    exists Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (vm_of_lp_loop_initN tn
            (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 tn Hwf Hne Hlen Hok Hhalt0 Hsrc Htn Hbound.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [HnotHaltm Hbefore]]]]]].
  exists Kw, m. split; [exact HmKw|].
  exact (embed_both_vms_halted_of_head_boundsN tn rows c0 Kw m Htn Hhalt0
    Hhaltm Hbefore Hmpos (Hbound Kw m HmKw Hhaltm Hbefore)).
Qed.

Theorem embed_lic_eventually_both_vms_halted_lenboundsN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig)
         (tn : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    left_infinite_eventually_halts rows c0 ->
    tape_lo + tn <= 2 ^ 32 ->
    (2 <= tn)%nat ->
    (forall Kw m, (m <= Kw)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i : nat, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      (forall i : nat, i <= m ->
        (Z.of_nat (Datatypes.length
            (t_left (c_tape (lic_native_init rows c0 Kw)))) <
         Z.of_nat (Datatypes.length
            (t_left (c_tape (run i (lic_native_init rows c0 Kw))))) -
         Z.of_nat (left_empty_count i (lic_native_init rows c0 Kw)) +
         Z.of_nat Kw)%Z /\
        (Z.of_nat (Datatypes.length
            (t_left (c_tape (run i (lic_native_init rows c0 Kw))))) -
         Z.of_nat (left_empty_count i (lic_native_init rows c0 Kw)) +
         Z.of_nat Kw <=
         Z.of_nat (tn - 2) + Z.of_nat (Datatypes.length
            (t_left (c_tape (lic_native_init rows c0 Kw)))))%Z)) ->
    exists Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (vm_of_lp_loop_initN tn
            (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 tn Hwf Hne Hlen Hok Hhalt0 Hsrc Htn Htn2 Hbound.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [HnotHaltm Hbefore]]]]]].
  exists Kw, m. split; [exact HmKw|].
  exact (embed_both_vms_halted_of_lenboundsN tn rows c0 Kw m Htn Htn2
    Hhalt0 Hhaltm Hbefore Hmpos (Hbound Kw m HmKw Hhaltm Hbefore)).
Qed.

Lemma embed_new_head_bound2N_split :
  forall tn rows c0 Kw m,
    lic_halted c0 = false ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (0 < Kw)%nat ->
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw) ->
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    forall i, i < m -> forall e j,
      scan_index_from 0
        (a_state (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)))
        (a_tape (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0))
          (a_head (address_run i address_step_indexed
            (embed_config (lic_native_init rows c0 Kw) 0)))) nan16_rows =
        Some (j, nan16_row e) ->
      Z.to_nat (a_head (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) +
        e_move e + Z.of_nat Kw) < tn.
Proof.
  intros tn rows c0 Kw m Hhalt0 Hbefore Hmpos HKwpos Hlower Hupper.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  assert (Hcfgstate : c_state cfg = 5).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  assert (Hcfghalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (HKwbound : (Kw + 1 < tn)%nat).
  { pose proof (Hupper 0 ltac:(lia)) as Hup.
    unfold head_of in Hup. cbn [address_run] in Hup.
    assert (HaHeadEmb : a_head (embed_config
        (lic_native_init rows c0 Kw) 0) = 0%Z) by reflexivity.
    rewrite HaHeadEmb in Hup.
    replace (0 + Z.of_nat Kw)%Z with (Z.of_nat Kw) in Hup by lia.
    rewrite Nat2Z.id in Hup. exact Hup. }
  assert (Hstate5 : a_state emb < 23).
  { unfold emb, embed_config. cbn [a_state]. rewrite Hcfgstate. lia. }
  assert (HhaltF : a_halted emb = false).
  { unfold emb, embed_config. cbn [a_halted]. exact Hcfghalt. }
  assert (HheadEq : a_head emb = (Z.of_nat Kw - Z.of_nat Kw)%Z).
  { unfold emb, embed_config. cbn [a_head]. lia. }
  assert (Htape8 : forall z, a_tape emb z < 8).
  { unfold emb, cfg.
    exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt0). }
  assert (Hokm1 : ok_runN tn (m - 1) emb Kw = true).
  { apply (ok_runN_of_embed_run tn (m - 1) cfg Kw).
    - exact (config_find_of_address_bounds (m - 1) cfg
        ltac:(rewrite Hcfgstate; lia) Htape8
        ltac:(intros i Hi; apply Hbefore; lia)).
    - intros i Hi. split.
      + apply Hlower. lia.
      + apply Hupper. lia. }
  assert (Hnewbound : forall i, i < m -> forall e j,
      scan_index_from 0
        (a_state (address_run i address_step_indexed emb))
        (a_tape (address_run i address_step_indexed emb)
          (a_head (address_run i address_step_indexed emb))) nan16_rows =
        Some (j, nan16_row e) ->
      Z.to_nat (a_head (address_run i address_step_indexed emb) +
        e_move e + Z.of_nat Kw) < tn).
  { intros i Hi e j Hij.
    destruct (Nat.eq_dec i (m - 1)) as [HiLast | HiNotLast].
    - subst i.
      set (ci := address_run (m - 1) address_step_indexed emb).
      assert (Hhalt_i : a_halted ci = false).
      { pose proof (every_zipper_run_has_address_refinement (m - 1) cfg 0)
          as Hbis.
        destruct Hbis as [_ [Hh_i _]].
        unfold ci, emb. rewrite <- Hh_i. unfold cfg in Hbefore.
        apply Hbefore. lia. }
      destruct (address_run_head_displacement (m - 1) emb Hstate5 Htape8)
        as [_ [_ [Hdisj | [Hstate_i Hsym_i]]]].
      + unfold ci in Hhalt_i. rewrite Hdisj in Hhalt_i. discriminate.
      + destruct (scan_index_nan16_rows_some (a_state ci)
          (a_tape ci (a_head ci)) j (nan16_row e) Hij)
          as [e' [Hlu Hrow']].
        assert (Hfind' : find_entry (a_state ci) (a_tape ci (a_head ci)) =
            Some e').
        { rewrite find_entry_scan_all.
          rewrite <- (nan16_lookup_agrees_all (a_state ci)
            (a_tape ci (a_head ci))).
          exact Hlu. }
        assert (Hin' : In e' minsky_entries).
        { eapply fixture_entry_in.
          - exact Hstate_i.
          - apply Hsym_i.
          - exact Hfind'. }
        assert (HheadSucc : head_of (address_run m address_step_indexed emb)
            Kw = Z.to_nat (a_head ci + e_move e' + Z.of_nat Kw)).
        { assert (HstepHead : a_head (address_step_indexed ci) =
              (a_head ci + e_move e')%Z).
          { change (address_step_indexed ci) with
              (address_step_with find_entry ci).
            apply (address_step_head ci e' Hhalt_i Hfind'). }
          assert (HmEq : m = S (m - 1)) by lia.
          unfold head_of.
          rewrite HmEq.
          rewrite (address_run_succ_step (m - 1) emb).
          fold ci.
          rewrite HstepHead.
          reflexivity. }
        assert (Hfinal : Z.to_nat (a_head ci + e_move e' +
            Z.of_nat Kw) + 1 < tn).
        { assert (Hfin2 : head_of (address_run m address_step_indexed emb)
              Kw + 1 < tn).
          { exact (Hupper m (le_n m)). }
          rewrite HheadSucc in Hfin2. exact Hfin2. }
        assert (Hpos_i : 0 < head_of ci Kw).
        { apply Hlower. lia. }
        assert (HmoveNat : Z.to_nat (e_move e + 1) =
            Z.to_nat (e_move e' + 1)).
        { assert (Hnth : nth 3 (nan16_row e) 0 = nth 3 (nan16_row e') 0)
            by (rewrite Hrow'; reflexivity).
          unfold nan16_row in Hnth.
          rewrite (row_field3 e), (row_field3 e') in Hnth.
          exact Hnth. }
        destruct (minsky_entry_move_cases e' Hin') as [Hm | [Hm | Hm]];
          unfold head_of in Hpos_i; lia.
    - exact (ok_runN_new_head_bound tn (m - 1) emb Kw Kw Hstate5 Htape8
        HhaltF HheadEq ltac:(lia) ltac:(lia) Hokm1 i ltac:(lia) e j Hij). }
  exact Hnewbound.
Qed.

Theorem embed_vm_halted_of_head_boundsN_split :
  forall tn rows c0 Kw m,
    Kw < 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw) ->
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
        fixture_table fixture_table_base).
Proof.
  intros tn rows c0 Kw m Hhead32 Hhalt0 Hhaltm Hbefore Hmpos Hlower Hupper.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  assert (Hcfgstate : c_state cfg = 5).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  assert (Hcfghalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hstate5 : a_state emb < 23).
  { unfold emb, embed_config. cbn [a_state]. rewrite Hcfgstate. lia. }
  assert (HhaltF : a_halted emb = false).
  { unfold emb, embed_config. cbn [a_halted]. exact Hcfghalt. }
  assert (HheadEq : a_head emb = (Z.of_nat Kw - Z.of_nat Kw)%Z).
  { unfold emb, embed_config. cbn [a_head]. lia. }
  assert (Htape8 : forall z, a_tape emb z < 8).
  { unfold emb, cfg.
    exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt0). }
  assert (Hslack : forall i, i < m ->
      (0 < a_head (address_run i address_step_indexed emb) +
           Z.of_nat Kw)%Z).
  { intros i Hi.
    pose proof (Hlower i Hi) as B1.
    unfold head_of in B1. unfold emb, cfg. lia. }
  assert (HKwpos : (0 < Kw)%nat).
  { pose proof (Hlower 0 ltac:(lia)) as B1.
    unfold head_of in B1. cbn [address_run] in B1.
    assert (HaHeadEmb : a_head (embed_config
        (lic_native_init rows c0 Kw) 0) = 0%Z) by reflexivity.
    rewrite HaHeadEmb in B1.
    replace (0 + Z.of_nat Kw)%Z with (Z.of_nat Kw) in B1 by lia.
    rewrite Nat2Z.id in B1. exact B1. }
  assert (HKwbound : (Kw + 1 < tn)%nat).
  { pose proof (Hupper 0 ltac:(lia)) as B2.
    unfold head_of in B2. cbn [address_run] in B2.
    assert (HaHeadEmb : a_head (embed_config
        (lic_native_init rows c0 Kw) 0) = 0%Z) by reflexivity.
    rewrite HaHeadEmb in B2.
    replace (0 + Z.of_nat Kw)%Z with (Z.of_nat Kw) in B2 by lia.
    rewrite Nat2Z.id in B2. exact B2. }
  assert (Hnewbound : forall i, i < m -> forall e j,
      scan_index_from 0
        (a_state (address_run i address_step_indexed emb))
        (a_tape (address_run i address_step_indexed emb)
          (a_head (address_run i address_step_indexed emb))) nan16_rows =
        Some (j, nan16_row e) ->
      Z.to_nat (a_head (address_run i address_step_indexed emb) +
        e_move e + Z.of_nat Kw) < tn).
  { exact (embed_new_head_bound2N_split tn rows c0 Kw m Hhalt0 Hbefore
      Hmpos HKwpos Hlower Hupper). }
  apply (vm_loop_init_halted_from_boundsN tn emb Kw m Kw Hhead32
    Hstate5 HhaltF HheadEq Htape8 HKwpos HKwbound Hslack Hnewbound).
  pose proof (every_zipper_run_has_address_refinement m cfg 0) as Hbis.
  destruct Hbis as [_ [Hh_m _]].
  unfold emb. rewrite <- Hh_m. exact Hhaltm.
Qed.

Theorem embed_both_vms_halted_of_head_boundsN_split :
  forall tn rows c0 Kw m,
    Kw < 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw) ->
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros tn rows c0 Kw m Hhead32 Hhalt0 Hhaltm Hbefore Hmpos Hlower Hupper.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  assert (Hlp : nan16_vm_halted
      (vm_run m (vm_of_lp_loop_initN tn emb Kw m Kw)
        fixture_table fixture_table_base)).
  { exact (embed_vm_halted_of_head_boundsN_split tn rows c0 Kw m Hhead32
      Hhalt0 Hhaltm Hbefore Hmpos Hlower Hupper). }
  assert (Hrunhalt : a_halted (address_run m address_step_indexed emb) =
      true).
  { pose proof (every_zipper_run_has_address_refinement m cfg 0) as Hbis.
    destruct Hbis as [_ [Hh_m _]].
    unfold emb. rewrite <- Hh_m. exact Hhaltm. }
  assert (HrepFull0 : nstate_window_rep fixture_table_base fixture_tape_base
      Kw emb (vm_to_nstate (nan16_vm_of_addr Kw emb))).
  { apply (nan16_vm_of_addr_window_rep Kw emb).
    unfold emb, embed_config. cbn [a_head]. lia. }
  assert (Hslack : forall i, i < m ->
      (0 < a_head (address_run i address_step_indexed emb) +
           Z.of_nat Kw)%Z).
  { intros i Hi.
    pose proof (Hlower i Hi) as B1.
    unfold head_of in B1. unfold emb, cfg. lia. }
  assert (HrepFull : nstate_window_rep fixture_table_base fixture_tape_base
      Kw (address_run m address_step_indexed emb)
      (nrun m fixture_table fixture_table_base fixture_tape_base
        (vm_to_nstate (nan16_vm_of_addr Kw emb)))).
  { apply (nan16_addr_run_rep m Kw emb
      (vm_to_nstate (nan16_vm_of_addr Kw emb)) Hslack HrepFull0). }
  destruct HrepFull as [_ [_ [_ [HnhF _]]]].
  rewrite Hrunhalt in HnhF.
  assert (Hentry : entry_ok (nan16_vm_of_addr Kw emb)
      fixture_table fixture_table_base fixture_tape_base)
    by (apply nan16_vm_of_addr_entry_ok).
  pose proof (nan16_vm_run_halt_cell m _ Hentry) as Hcell.
  split; [exact Hlp|]. split.
  - unfold nan16_vm_halted. rewrite Hcell, HnhF. discriminate.
  - exact Hrunhalt.
Qed.

Lemma embed_head_lower_of_wanderN :
  forall cfg Kw m i,
    (i < m)%nat -> (m <= Kw)%nat ->
    0 < head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw.
Proof.
  intros cfg Kw m i Him HmKw.
  destruct (left_len_sub_count_bounds i cfg) as [Hlo Hhi].
  pose proof (embed_head_displacement_formula i cfg
    (embed_config cfg 0) (embed_config_bisim cfg 0)) as Hf.
  assert (HaHeadEmb : a_head (embed_config cfg 0) = 0%Z) by reflexivity.
  rewrite HaHeadEmb in Hf.
  assert (HheadZ : (a_head (address_run i address_step_indexed
      (embed_config cfg 0)) + Z.of_nat Kw =
      Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) -
      Z.of_nat (Datatypes.length (t_left (c_tape cfg))) -
      Z.of_nat (left_empty_count i cfg) + Z.of_nat Kw)%Z) by lia.
  assert (HiZ : (Z.of_nat i < Z.of_nat m)%Z) by lia.
  assert (HmKwZ : (Z.of_nat m <= Z.of_nat Kw)%Z) by lia.
  unfold head_of.
  pose proof (Z2Nat.id
    (a_head (address_run i address_step_indexed (embed_config cfg 0)) +
     Z.of_nat Kw) ltac:(lia)) as Hid.
  lia.
Qed.

Lemma embed_head_upper_of_wanderN :
  forall cfg Kw m tn i,
    (m <= Kw)%nat -> (i <= m)%nat ->
    (Kw + m + 1 < tn)%nat ->
    head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw + 1 < tn.
Proof.
  intros cfg Kw m tn i HmKw Hi Hsum.
  destruct (left_len_sub_count_bounds i cfg) as [Hlo Hhi].
  pose proof (embed_head_displacement_formula i cfg
    (embed_config cfg 0) (embed_config_bisim cfg 0)) as Hf.
  assert (HaHeadEmb : a_head (embed_config cfg 0) = 0%Z) by reflexivity.
  rewrite HaHeadEmb in Hf.
  assert (HheadZ : (a_head (address_run i address_step_indexed
      (embed_config cfg 0)) + Z.of_nat Kw =
      Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) -
      Z.of_nat (Datatypes.length (t_left (c_tape cfg))) -
      Z.of_nat (left_empty_count i cfg) + Z.of_nat Kw)%Z) by lia.
  assert (HiZ : (Z.of_nat i <= Z.of_nat m)%Z) by lia.
  assert (HmKwZ : (Z.of_nat m <= Z.of_nat Kw)%Z) by lia.
  unfold head_of.
  pose proof (Z2Nat.id
    (a_head (address_run i address_step_indexed (embed_config cfg 0)) +
     Z.of_nat Kw) ltac:(lia)) as Hid.
  lia.
Qed.

Theorem embed_both_vms_halted_of_wander_uncondN :
  forall tn rows c0 Kw m,
    Kw < 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw + m + 1 < tn)%nat ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros tn rows c0 Kw m Hhead32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum.
  apply (embed_both_vms_halted_of_head_boundsN_split tn rows c0 Kw m
    Hhead32 Hhalt0 Hhaltm Hbefore Hmpos).
  - intros i Hi.
    exact (embed_head_lower_of_wanderN (lic_native_init rows c0 Kw) Kw m i
      Hi HmKw).
  - intros i Hi.
    exact (embed_head_upper_of_wanderN (lic_native_init rows c0 Kw) Kw m tn i
      HmKw Hi Hsum).
Qed.

Theorem embed_lic_eventually_both_vms_halted_wander_uncondN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    left_infinite_eventually_halts rows c0 ->
    (forall Kw m, (m <= Kw)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      Kw < 2 ^ 32) ->
    exists tn Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (vm_of_lp_loop_initN tn
            (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hsrc Hbound32.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [_ Hbefore]]]]]].
  exists (Kw + m + 2), Kw, m. split; [exact HmKw|].
  exact (embed_both_vms_halted_of_wander_uncondN (Kw + m + 2) rows c0 Kw m
    (Hbound32 Kw m HmKw Hhaltm Hbefore) Hhalt0 Hhaltm Hbefore Hmpos HmKw
    ltac:(lia)).
Qed.

Lemma always_right_head_bounds_512 :
  forall i, (i <= 527)%nat ->
    0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0)) 128 /\
    head_of (address_run i address_step_indexed
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0)) 128 + 1 < 512.
Proof.
  intros i Hi.
  destruct (Nat.eq_dec i 527) as [Hi527 | HiNot].
  - subst i. destruct always_right_head_bound_527 as [B1 B2].
    split; [exact B1|lia].
  - assert (Hilt : i < 527) by lia.
    destruct (ok_run_run_bounds 526
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0) 128 128
      ltac:(unfold embed_config; cbn [a_state];
        unfold lic_native_init; cbn [lic_halted];
        unfold lic_q5_encode, book_q5_raw; vm_compute; lia)
      (lic_native_init_tape_lt8 always_right_rows lic_always_right_start
        128 eq_refl)
      ltac:(unfold embed_config; cbn [a_halted];
        unfold lic_native_init; cbn [lic_halted];
        unfold lic_q5_encode, book_q5_raw; apply cfg_ml_halted)
      ltac:(unfold embed_config; cbn [a_head]; lia)
      ltac:(lia) ltac:(lia) always_right_ok_run_526 i ltac:(lia))
      as [B1 [B2 _]].
    split; [exact B1|lia].
Qed.

Theorem always_right_both_vms_halted_512N :
  nan16_vm_halted
    (vm_run 527
      (vm_of_lp_loop_initN 512
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0) 128 527 128)
      fixture_table fixture_table_base) /\
  nan16_vm_halted
    (vm_run 527
      (nan16_vm_of_addr 128
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0))
      fixture_table fixture_table_base) /\
  a_halted (address_run 527 address_step_indexed
    (embed_config (lic_native_init always_right_rows
      lic_always_right_start 128) 0)) = true.
Proof.
  apply (embed_both_vms_halted_of_head_boundsN 512 always_right_rows
    lic_always_right_start 128 527
    ltac:(unfold tape_lo; apply Nat.lt_le_incl;
      apply Nat.lt_le_trans with (m := 2 ^ 13);
      [apply Nat.ltb_lt; vm_compute; reflexivity |
       apply Nat.pow_le_mono_r; lia])
    eq_refl always_right_cfg_halted_527 always_right_cfg_not_halted_before
    ltac:(lia) always_right_head_bounds_512).
Qed.

Theorem embed_canonical_halted_of_wander_uncondN :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros rows c0 Kw m Hhalt0 Hhaltm Hbefore Hmpos HmKw.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  assert (Hrunhalt : a_halted (address_run m address_step_indexed emb) =
      true).
  { pose proof (every_zipper_run_has_address_refinement m cfg 0) as Hbis.
    destruct Hbis as [_ [Hh_m _]].
    unfold emb. rewrite <- Hh_m. exact Hhaltm. }
  assert (HrepFull0 : nstate_window_rep fixture_table_base fixture_tape_base
      Kw emb (vm_to_nstate (nan16_vm_of_addr Kw emb))).
  { apply (nan16_vm_of_addr_window_rep Kw emb).
    unfold emb, embed_config. cbn [a_head]. lia. }
  assert (Hslack : forall i, i < m ->
      (0 < a_head (address_run i address_step_indexed emb) +
           Z.of_nat Kw)%Z).
  { intros i Hi.
    pose proof (embed_head_lower_of_wanderN cfg Kw m i Hi HmKw) as B1.
    unfold head_of in B1. unfold cfg in B1. unfold emb, cfg. lia. }
  assert (HrepFull : nstate_window_rep fixture_table_base fixture_tape_base
      Kw (address_run m address_step_indexed emb)
      (nrun m fixture_table fixture_table_base fixture_tape_base
        (vm_to_nstate (nan16_vm_of_addr Kw emb)))).
  { apply (nan16_addr_run_rep m Kw emb
      (vm_to_nstate (nan16_vm_of_addr Kw emb)) Hslack HrepFull0). }
  destruct HrepFull as [_ [_ [_ [HnhF _]]]].
  rewrite Hrunhalt in HnhF.
  assert (Hentry : entry_ok (nan16_vm_of_addr Kw emb)
      fixture_table fixture_table_base fixture_tape_base)
    by (apply nan16_vm_of_addr_entry_ok).
  pose proof (nan16_vm_run_halt_cell m _ Hentry) as Hcell.
  split.
  - unfold nan16_vm_halted. rewrite Hcell, HnhF. discriminate.
  - exact Hrunhalt.
Qed.

Theorem embed_lic_eventually_canonical_halted_wander_uncondN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    left_infinite_eventually_halts rows c0 ->
    exists Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hsrc.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [_ Hbefore]]]]]].
  exists Kw, m. split; [exact HmKw|].
  exact (embed_canonical_halted_of_wander_uncondN rows c0 Kw m
    Hhalt0 Hhaltm Hbefore Hmpos HmKw).
Qed.

Print Assumptions embed_canonical_halted_of_wander_uncondN.
Print Assumptions embed_lic_eventually_canonical_halted_wander_uncondN.
Print Assumptions always_right_head_bounds_512.
Print Assumptions always_right_both_vms_halted_512N.
Print Assumptions ok_runN_run_bounds.
Print Assumptions ok_runN_new_head_bound.
Print Assumptions vm_loop_init_halted_from_boundsN.
Print Assumptions embed_both_vms_halted_of_head_boundsN.
Print Assumptions embed_both_vms_halted_of_numcondsN.
Print Assumptions embed_both_vms_halted_of_lenboundsN.
Print Assumptions embed_head_bounds_of_wanderN.
Print Assumptions embed_both_vms_halted_of_wanderN.
Print Assumptions embed_lic_eventually_both_vms_halted_wanderN.
Print Assumptions embed_lic_eventually_both_vms_halted_headboundsN.
Print Assumptions embed_lic_eventually_both_vms_halted_lenboundsN.
Print Assumptions embed_new_head_bound2N_split.
Print Assumptions embed_vm_halted_of_head_boundsN_split.
Print Assumptions embed_both_vms_halted_of_head_boundsN_split.
Print Assumptions embed_both_vms_halted_of_wander_uncondN.
Print Assumptions embed_lic_eventually_both_vms_halted_wander_uncondN.
