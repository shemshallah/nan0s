(** * X86 halt-result refinement for the loop entry state

    This module lifts the source-halting run to the literal executor and
    the x86 block interpreter.  Starting from the loop entry state with
    counter [S m] (so the loop can execute [m - 1] non-halting source
    steps and then the final halting source step), the literal run reaches
    a [HaltedFrameN] whose cell 102 is nonzero, and the x86 block run
    reaches an [x86_repN]-related state whose flat-byte cell 102 is
    nonzero.  The x86 observable is the direct flat-byte word read at the
    halt cell, matching [nan16_vm_halted]'s halt-cell observable. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralBridge MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralLoaderN MinskyNaN16LiteralImageN
  MinskyNaN16LiteralStaticSafety MinskyNaN16LiteralValue
  MinskyNaN16LiteralScan MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralStepPreludeN MinskyNaN16LiteralScanGeneric
  MinskyNaN16LiteralScanGenericN MinskyNaN16LiteralBody
  MinskyNaN16LiteralBodyN MinskyNaN16LiteralTableLink
  MinskyNaN16LiteralTapeWindow MinskyNaN16LiteralTapeFrame
  MinskyNaN16LiteralBodyStep MinskyNaN16LiteralBodyStepN
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralLoopFrame
  MinskyNaN16LiteralLoopFrameN MinskyNaN16LiteralLoopHalt
  MinskyNaN16LiteralLoopHaltN MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralLoopIterN MinskyNaN16LiteralLoopStep
  MinskyNaN16LiteralLoopStepN MinskyNaN16LiteralLoopSafe
  MinskyNaN16LiteralLoopSafeN MinskyNaN16LiteralLoopControlN
  MinskyNaN16LiteralLoopRep MinskyNaN16LiteralLoopRepN
  MinskyNaN16LiteralBridgeN MinskyNaN16LiteralWanderN
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralStepSafeN MinskyNaN16LiteralActionSafeN
  MinskyNaN16LiteralScanSafeN MinskyNaN16LiteralBodySafe
  MinskyNaN16LiteralBodySafeN
  MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Initial
  MinskyNaN16LiteralX86Concrete MinskyNaN16RunConcrete
  MinskyNaN16Action MinskyNaN16Universality
  MinskyNaN16Lookup MinskyNaN16Words MinskyChartEncoding
  MinskyChartScan MinskyAddressRefinement MinskyWideSource
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyBookRawBuffer
  MinskyTable MinskyTableData.

Open Scope nat_scope.

(** ** Flat-byte halt-cell observable *)

Definition x86_word_at (st : X86State) (a : nat) : N :=
  read64_le (x_mem st) (8 * a).

Definition x86_halt_cell_nonzero (st : X86State) : Prop :=
  word_payload (x86_word_at st action_halt_addr) <> 0%N.

Lemma x86_repN_word_at :
  forall tn L st a,
    x86_repN tn L st ->
    MemP_words_lt64N tn (lp_mem L) ->
    x86_word_at st a = mem_getN tn (lp_mem L) a.
Proof.
  intros tn L st a Hrep Hwords.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  unfold x86_word_at.
  rewrite Hmem.
  rewrite (read64_le_flat_mem_getN_all tn (lp_mem L) a Hwf).
  change (word64 (mem_getN tn (lp_mem L) a) =
    mem_getN tn (lp_mem L) a).
  apply word64_of_lt64. apply Hwords.
Qed.

Lemma x86_repN_halt_cell :
  forall tn L st,
    x86_repN tn L st ->
    MemP_words_lt64N tn (lp_mem L) ->
    (x86_halt_cell_nonzero st <->
     word_payload (mem_getN tn (lp_mem L) action_halt_addr) <> 0%N).
Proof.
  intros tn L st Hrep Hwords.
  unfold x86_halt_cell_nonzero.
  rewrite (x86_repN_word_at tn L st action_halt_addr Hrep Hwords).
  tauto.
Qed.

Print Assumptions x86_repN_word_at.
Print Assumptions x86_repN_halt_cell.

(** ** Final halted body step *)

Theorem body_halt_step_run_safeN :
  forall tn L c K n head e,
    0 < n -> S n < 2 ^ 32 ->
    LoopFrameN tn L c K (S n) head ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    e_halt e = true ->
    BodyNewHead (e_move e) head < tn ->
    exists k X,
      lp_runN tn k L = X /\
      HaltedFrameN tn X (address_step_with find_entry c) K n
        (BodyNewHead (e_move e) head) /\
      lp_run_safeN tn k L fixture_prog_full /\
      WindowTapeWN tn (lp_mem X) (address_step_with find_entry c) K tn /\
      (forall z, a_tape (address_step_with find_entry c) z < 8) /\
      word_payload (mem_getN tn (lp_mem X) 103) = N.of_nat 7.
Proof.
  intros tn L c K n head e Hnpos Hnlt Hfr Hfind Ehalt Hnhbound.
  pose proof (lfn_ahalted Hfr) as Hah.
  pose proof (lfn_head_eq Hfr) as Hahd.
  pose proof (lfn_head_bound Hfr) as Hhead.
  pose proof (lfn_wf Hfr) as Hwf.
  pose proof (lfn_tape_bound Hfr) as Htn.
  assert (Hcounter : AtCounterN tn L (S n)).
  { unfold AtCounterN. split; [exact (lfn_pc Hfr)|].
    split; [exact (lfn_halted Hfr)|].
    split; [exact (lfn_len Hfr)|].
    split; [exact (lfn_code Hfr)|].
    split; [exact (lfn_r11 Hfr)| exact (lfn_r13 Hfr)]. }
  destruct (loop_sub_jmp_succN tn L n Hnpos Hnlt Hcounter)
    as [Hrun2 [HpcT [HhaltT [Hr11T HmemT]]]].
  assert (Hcall : AtCallTN tn (TestStateN tn L)).
  { unfold AtCallTN. split; [exact HpcT|].
    split; [exact HhaltT|].
    split.
    - unfold TestStateN. rewrite lp_execN_reg_length.
      unfold SubStateN. rewrite lp_execN_reg_length.
      exact (lfn_len Hfr).
    - apply (TestStateN_codeN tn L (S n) Hcounter). }
  assert (Hrun3 : lp_runN tn 3 L = CallStateN tn (TestStateN tn L)).
  { change (lp_runN tn (2 + 1) L = CallStateN tn (TestStateN tn L)).
    rewrite (lp_run_addN tn 2 1 L).
    2: { rewrite Hrun2. exact HhaltT. }
    rewrite Hrun2. apply (loop_call_runN tn (TestStateN tn L) Hcall). }
  assert (Hf102 : word_payload
      (mem_getN tn (lp_mem (CallStateN tn (TestStateN tn L))) 102) = 0%N).
  { rewrite CallStateN_mem, (TestStateN_mem tn L). exact (lfn_p102 Hfr). }
  assert (HwinX : WindowTapeWN tn
      (lp_mem (CallStateN tn (TestStateN tn L))) c K tn).
  { rewrite CallStateN_mem, (TestStateN_mem tn L).
    exact (lfn_window Hfr). }
  pose proof (lfn_code Hfr) as HcodeL.
  assert (Hsi : StepInvN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head).
  { unfold StepInvN. repeat match goal with |- _ /\ _ => split end.
    - apply CallStateN_pc.
    - apply CallStateN_halted. exact Hcall.
    - unfold CallStateN. rewrite lp_execN_reg_length.
      exact (AtCallTN_length tn (TestStateN tn L) Hcall).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact Hwf.
    - unfold CodeOKmN. intros pc Hpc.
      rewrite CallStateN_mem, (TestStateN_mem tn L).
      apply HcodeL. exact Hpc.
    - apply CallStateN_regN15. exact Hcall.
    - unfold CallStateN. rewrite (lp_execN_call_regN_neq tn _ 36 0) by lia.
      unfold TestStateN. rewrite lp_execN_jmp_regN.
      unfold SubStateN.
      rewrite (lp_execN_sub_regN_neq tn L 11 11 13 0) by lia.
      exact (lfn_r0 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (lfn_p100 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (lfn_p101 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (lfn_p99 Hfr).
    - exact Hhead. }
  assert (Hload : lget_regN
      (lp_reg (SP11N tn (CallStateN tn (TestStateN tn L)))) 4 =
      N.of_nat (a_tape c (a_head c))).
  { apply (SP11_symbolN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head c K Hsi HwinX Hahd Hf102 Htn). }
  assert (H13X : lget_regN
      (lp_reg (CallStateN tn (TestStateN tn L))) 13 = 1%N).
  { unfold CallStateN. rewrite (lp_execN_call_regN_neq tn _ 36 13) by lia.
    unfold TestStateN. rewrite lp_execN_jmp_regN.
    unfold SubStateN.
    rewrite (lp_execN_sub_regN_neq tn L 11 11 13 13) by lia.
    exact (lfn_r13 Hfr). }
  assert (HtableX : forall i, i < 184 ->
      TableRowInvN tn (lp_mem (CallStateN tn (TestStateN tn L))) i).
  { intros i Hi. rewrite CallStateN_mem, (TestStateN_mem tn L).
    apply (lfn_table Hfr). exact Hi. }
  assert (Hin : In e minsky_entries).
  { eapply fixture_entry_in.
    - exact (lfn_state Hfr).
    - apply (lfn_sym Hfr (a_head c)).
    - exact Hfind. }
  assert (Hnh : (N.of_nat (BodyNewHead (e_move e) head) < 2 ^ 32)%N).
  { apply (BodyNewHead_lt_two32_N tn e head Hin Hhead).
    unfold tape_lo in Htn; lia. }
  destruct (body_step_memory_fullN tn
    (CallStateN tn (TestStateN tn L)) c K head e
    Htn Hah Hfind Hsi (lfn_state Hfr) (lfn_sym Hfr (a_head c))
    HtableX Hload Hf102 H13X Hahd (lfn_head_pos Hfr)
    (lfn_head_succ Hfr) HwinX Hnh)
    as [k [X [Hrun [Hpost [Hmem [H100 [H101 [H102 [HwinX' Hsafe]]]]]]]]].
  destruct Hpost as
    [HpcX [HhaltX [HlenX [HcodeX [H11X [H13X' [Hr0X Hr15X]]]]]]].
  assert (Hwf' : MemP_wfN tn
      (lp_mem (CallStateN tn (TestStateN tn L)))).
  { rewrite CallStateN_mem, (TestStateN_mem tn L). exact Hwf. }
  assert (HrunAll : lp_runN tn (3 + k) L = X).
  { rewrite (lp_run_addN tn 3 k L).
    2: { rewrite Hrun3. apply (CallStateN_halted tn (TestStateN tn L) Hcall). }
    rewrite Hrun3. exact Hrun. }
  assert (Hsafe3 : lp_run_safeN tn (3 + k) L fixture_prog_full).
  { eapply lp_run_safe_appendN with (a := 3) (b := k).
    - apply (loop_control_safeN tn L n Hnpos Hnlt Hcounter).
    - rewrite Hrun3. exact Hsafe. }
  assert (HsymNew : forall z,
      a_tape (address_step_with find_entry c) z < 8).
  { intro z. rewrite (address_step_tape c e Hah Hfind).
    apply write_at_lt8.
    - apply minsky_entry_write_lt8. exact Hin.
    - exact (lfn_sym Hfr). }
  assert (Hp103 : word_payload (mem_getN tn (lp_mem X) 103) =
      N.of_nat 7).
  { rewrite Hmem.
    transitivity (word_payload (mem_getN tn
      (lp_mem (CallStateN tn (TestStateN tn L))) 103)).
    - apply (BodyMem_payload103N tn (CallStateN tn (TestStateN tn L))
        head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) Hwf' Hhead).
    - rewrite CallStateN_mem, (TestStateN_mem tn L).
      exact (lfn_p103 Hfr). }
  exists (3 + k), X. split; [exact HrunAll|]. split.
  - refine {| hfn_pc := HpcX;
              hfn_halted := HhaltX;
              hfn_len := HlenX;
              hfn_code := HcodeX;
              hfn_wf := _;
              hfn_r11 := _;
              hfn_r13 := _;
              hfn_r0 := Hr0X;
              hfn_r15 := Hr15X;
              hfn_head_eq := _;
              hfn_p100 := H100;
              hfn_p101 := H101;
              hfn_p99 := _;
              hfn_p102 := _;
              hfn_head_bound := Hnhbound |}.
    + rewrite Hmem. apply MemP_wf_BodyMemN. exact Hwf'.
    + rewrite H11X, (CallStateN_regN11 tn (TestStateN tn L)). exact Hr11T.
    + change (lget_regN (lp_reg X) 13 = 1%N). exact H13X'.
    + rewrite (address_step_head c e Hah Hfind), Hahd.
      symmetry. apply (BodyNewHead_Z e head K Hin (lfn_head_pos Hfr)).
    + rewrite Hmem.
      transitivity (word_payload (mem_getN tn
        (lp_mem (CallStateN tn (TestStateN tn L))) 99)).
      * apply (BodyMem_payload99N tn (CallStateN tn (TestStateN tn L))
          head (8 * a_state c + a_tape c (a_head c))
          (BodyNewHead (e_move e) head) (e_halt e) Hwf' Hhead).
      * rewrite CallStateN_mem, (TestStateN_mem tn L).
        exact (lfn_p99 Hfr).
    + rewrite H102.
      rewrite (address_step_halted c e Hah Hfind).
      rewrite Ehalt. cbn. discriminate.
  - split; [exact Hsafe3|].
    split; [exact HwinX'|].
    split; [exact HsymNew|exact Hp103].
Qed.

Print Assumptions body_halt_step_run_safeN.

(** ** Iterated non-halting prefix ending at counter two *)

Theorem body_iters_run_safeN_to2 :
  forall tn n L c K head,
    S (S n) < 2 ^ 32 ->
    LoopFrameN tn L c K (S (S n)) head ->
    ok_runN tn n c K = true ->
    exists k X c' head',
      lp_runN tn k L = X /\
      LoopFrameN tn X c' K 2 head' /\
      c' = address_run n address_step_indexed c /\
      lp_run_safeN tn k L fixture_prog_full.
Proof.
  induction n as [|n IH]; intros L c K head Hlt Hfr Hok.
  - exists 0, L, c, head. split; [reflexivity|].
    split; [exact Hfr|]. split; [reflexivity|]. cbn. exact I.
  - destruct (ok_runN_succ tn n c K Hok) as
      [e [Hfind [Hhalt [Hheadok Hok']]]].
    assert (Hin : In e minsky_entries).
    { eapply fixture_entry_in.
      - exact (lfn_state Hfr).
      - apply (lfn_sym Hfr (a_head c)).
      - exact Hfind. }
    assert (Hnew : head_of (address_step_with find_entry c) K =
        BodyNewHead (e_move e) head).
    { apply (head_of_step c K head e (lfn_ahalted Hfr) Hfind
        (lfn_head_eq Hfr) Hin (lfn_head_pos Hfr)). }
    assert (Hbounds : 0 < BodyNewHead (e_move e) head /\
        BodyNewHead (e_move e) head + 1 < tn).
    { pose proof (head_okN_true tn _ _ Hheadok) as [Hp Hs].
      rewrite Hnew in Hp, Hs. split; assumption. }
    destruct Hbounds as [Hnhpos Hnhsucc].
    assert (Hlt1 : S (S (S n)) < 2 ^ 32) by exact Hlt.
    destruct (body_iter_run_safeN tn L c K (S (S n)) head e
      ltac:(lia) Hlt1 Hfr Hfind Hhalt Hnhpos Hnhsucc)
      as [k1 [X1 [Hrun1 [Hfr1 Hsafe1]]]].
    assert (Hlt' : S (S n) < 2 ^ 32) by lia.
    destruct (IH X1 (address_step_with find_entry c) K
      (BodyNewHead (e_move e) head) Hlt' Hfr1 Hok')
      as [k2 [X2 [c2 [head2 [Hrun2 [Hfr2 [Hc2 Hsafe2]]]]]]].
    exists (k1 + k2), X2, c2, head2. split.
    + rewrite (lp_run_addN tn k1 k2 L).
      2: { rewrite Hrun1. exact (lfn_halted Hfr1). }
      rewrite Hrun1. exact Hrun2.
    + split; [exact Hfr2|]. split.
      * rewrite Hc2.
        rewrite (address_run_succ n c (lfn_ahalted Hfr)).
        reflexivity.
      * eapply lp_run_safe_appendN with (a := k1) (b := k2).
        -- exact Hsafe1.
        -- rewrite Hrun1. exact Hsafe2.
Qed.

Print Assumptions body_iters_run_safeN_to2.

(** ** Source halting to the x86 halt cell *)

Theorem embed_x86_halt_cell_of_head_boundsN :
  forall tn rows c0 Kw m,
    tape_lo + tn <= 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (S m < 2 ^ 32)%nat ->
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw) ->
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    exists k X,
      lp_runN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw) = X /\
      HaltedFrameN tn X
        (address_run m address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw 1
        (head_of (address_run m address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw) /\
      lp_run_safeN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw)
        fixture_prog_full /\
      WindowTapeWN tn (lp_mem X)
        (address_run m address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw tn /\
      (forall z, a_tape (address_run m address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) z < 8) /\
      word_payload (mem_getN tn (lp_mem X) 103) = N.of_nat 7 /\
      x86_repN tn X
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) /\
      x86_halt_cell_nonzero
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))).
Proof.
  intros tn rows c0 Kw m Htn Hhalt0 Hhaltm Hbefore Hmpos Hmlt Hlower Hupper.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  set (initL := lp_loop_initN tn emb Kw (S m) Kw).
  assert (Hcfgstate : c_state cfg = 5).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  assert (Hcfghalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hlower0 : 0 < head_of (address_run 0 address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) Kw).
  { exact (Hlower 0 ltac:(lia)). }
  assert (HKwpos : 0 < Kw).
  { unfold head_of in Hlower0. cbn [address_run] in Hlower0.
    assert (HaHeadEmb : a_head (embed_config
      (lic_native_init rows c0 Kw) 0) = 0%Z) by reflexivity.
    rewrite HaHeadEmb in Hlower0.
    replace (0 + Z.of_nat Kw)%Z with (Z.of_nat Kw) in Hlower0 by lia.
    rewrite Nat2Z.id in Hlower0. exact Hlower0. }
  assert (HKwbound : Kw + 1 < tn).
  { pose proof (Hupper 0 ltac:(lia)) as B2.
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
  assert (Hok : ok_runN tn (m - 1) emb Kw = true).
  { apply (ok_runN_of_embed_run tn (m - 1) cfg Kw).
    - exact (config_find_of_address_bounds (m - 1) cfg
        ltac:(rewrite Hcfgstate; lia)
        ltac:(unfold cfg; exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt0))
        ltac:(intros i Hi; apply Hbefore; lia)).
    - intros i Hi.
      split.
      + exact (Hlower i ltac:(lia)).
      + exact (Hupper i ltac:(lia)). }
  assert (Hfr0 : LoopFrameN tn initL emb Kw (S m) Kw).
  { unfold initL.
    apply (lp_loop_init_loopframeN tn emb Kw (S m) Kw
      Htn Hstate5 HhaltF HheadEq Htape8 HKwpos HKwbound). }
  destruct (body_iters_run_safeN_to2 tn (m - 1) initL emb Kw Kw
    ltac:(replace (S (S (m - 1))) with (S m) by lia; exact Hmlt)
    ltac:(replace (S (S (m - 1))) with (S m) by lia; exact Hfr0)
    Hok)
    as [k1 [X1 [c1 [head1 [Hrun1 [Hfr1 [Hc1 Hsafe1]]]]]]].
  set (cpre := address_run (m - 1) address_step_indexed emb).
  assert (Hc1' : c1 = cpre) by (unfold cpre; exact Hc1).
  rewrite Hc1' in Hfr1. clear Hc1' Hc1.
  assert (Hrunhalt : a_halted (address_run m address_step_indexed emb) = true).
  { pose proof (every_zipper_run_has_address_refinement m cfg 0) as Hbis.
    destruct Hbis as [_ [Hh_m _]].
    unfold emb. rewrite <- Hh_m. exact Hhaltm. }
  assert (Hhaltpre : a_halted cpre = false).
  { unfold cpre.
    pose proof (every_zipper_run_has_address_refinement (m - 1) cfg 0) as Hbis.
    destruct Hbis as [_ [Hh_pre _]].
    unfold emb. rewrite <- Hh_pre.
    apply Hbefore. lia. }
  destruct (address_run_head_displacement (m - 1) emb Hstate5 Htape8)
    as [_ [_ [Hdisj | HstSym]]].
  { change (a_halted cpre = true) in Hdisj.
    rewrite Hhaltpre in Hdisj. discriminate. }
  destruct HstSym as [Hstpre Hsympre].
  destruct (fixture_row_fields (a_state cpre) (a_tape cpre (a_head cpre))
    Hstpre (Hsympre (a_head cpre))) as [e [Hfind _]].
  assert (Hin : In e minsky_entries).
  { eapply fixture_entry_in.
    - exact Hstpre.
    - apply Hsympre.
    - exact Hfind. }
  assert (Hstepm : address_run m address_step_indexed emb =
      address_step_with find_entry cpre).
  { unfold cpre. replace m with (S (m - 1)) at 1 by lia.
    rewrite (address_run_succ_step (m - 1) emb). reflexivity. }
  assert (Ehalt : e_halt e = true).
  { rewrite Hstepm in Hrunhalt.
    rewrite (address_step_halted cpre e Hhaltpre Hfind) in Hrunhalt.
    exact Hrunhalt. }
  assert (Hhead1 : head_of cpre Kw = head1).
  { unfold head_of. rewrite (lfn_head_eq Hfr1).
    replace (Z.of_nat head1 - Z.of_nat Kw + Z.of_nat Kw)%Z
      with (Z.of_nat head1) by lia.
    apply Nat2Z.id. }
  assert (Hhead1pos : 0 < head1).
  { rewrite <- Hhead1. apply (Hlower (m - 1) ltac:(lia)). }
  assert (Hheadm : head_of (address_run m address_step_indexed emb) Kw =
      BodyNewHead (e_move e) head1).
  { rewrite Hstepm.
    apply (head_of_step cpre Kw head1 e Hhaltpre Hfind
      (lfn_head_eq Hfr1) Hin Hhead1pos). }
  assert (Hnhbound : BodyNewHead (e_move e) head1 < tn).
  { pose proof (Hupper m (le_n m)) as Hup.
    change (head_of (address_run m address_step_indexed emb) Kw + 1 < tn)
      in Hup.
    rewrite <- Hheadm. lia. }
  destruct (body_halt_step_run_safeN tn X1 cpre Kw 1 head1 e
    ltac:(lia)
    ltac:(apply Nat.lt_trans with 256; [lia|exact two32_gt_256])
    Hfr1 Hfind Ehalt Hnhbound)
    as [k2 [X2 [Hrun2 [HfrH [Hsafe2 [Hwin2 [Hsym2 Hp103]]]]]]].
  assert (HrunAll : lp_runN tn (k1 + k2) initL = X2).
  { rewrite (lp_run_addN tn k1 k2 initL).
    2: { rewrite Hrun1. exact (lfn_halted Hfr1). }
    rewrite Hrun1. exact Hrun2. }
  assert (HsafeAll : lp_run_safeN tn (k1 + k2) initL fixture_prog_full).
  { eapply lp_run_safe_appendN with (a := k1) (b := k2).
    - exact Hsafe1.
    - rewrite Hrun1. exact Hsafe2. }
  rewrite <- Hstepm in HfrH.
  rewrite <- Hheadm in HfrH.
  rewrite <- Hstepm in Hwin2.
  rewrite <- Hstepm in Hsym2.
  assert (Hready : LPReadyN tn initL).
  { unfold initL. apply (LPReadyN_lp_loop_initN tn emb Kw (S m) Kw Hmlt). }
  assert (Hrep0 : x86_repN tn initL (x86_state_of_lp initL)).
  { apply x86_repN_state_of_lp.
    - exact (lpr_len tn initL Hready).
    - exact (lpr_regs tn initL Hready).
    - unfold initL, lp_loop_initN. cbn [lp_k]. lia.
    - exact (lpr_wf tn initL Hready). }
  destruct (x86_run_block_refines_of_ready_safeN tn (k1 + k2)
    initL (x86_state_of_lp initL) fixture_prog_full Hrep0 Hready HsafeAll)
    as [HrepX HreadyX].
  rewrite HrunAll in HrepX.
  rewrite HrunAll in HreadyX.
  assert (Hcell : x86_halt_cell_nonzero
      (x86_run_block (k1 + k2) (x86_state_of_lp initL))).
  { unfold x86_halt_cell_nonzero.
    rewrite (x86_repN_word_at tn X2
      (x86_run_block (k1 + k2) (x86_state_of_lp initL))
      action_halt_addr HrepX (lpr_words tn X2 HreadyX)).
    change (word_payload (mem_getN tn (lp_mem X2) 102) <> 0%N).
    exact (hfn_p102 HfrH). }
  exists (k1 + k2), X2.
  split; [exact HrunAll|].
  split; [exact HfrH|].
  split; [exact HsafeAll|].
  split; [exact Hwin2|].
  split; [exact Hsym2|].
  split; [exact Hp103|].
  split; [exact HrepX|exact Hcell].
Qed.

Print Assumptions embed_x86_halt_cell_of_head_boundsN.

(** ** Wander-bounded form *)

Theorem embed_x86_halt_cell_of_wanderN :
  forall tn rows c0 Kw m,
    tape_lo + tn <= 2 ^ 32 ->
    Kw < 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    Kw + m + 1 < tn ->
    exists k X,
      lp_runN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw) = X /\
      HaltedFrameN tn X
        (address_run m address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw 1
        (head_of (address_run m address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw) /\
      lp_run_safeN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw)
        fixture_prog_full /\
      WindowTapeWN tn (lp_mem X)
        (address_run m address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw tn /\
      (forall z, a_tape (address_run m address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) z < 8) /\
      word_payload (mem_getN tn (lp_mem X) 103) = N.of_nat 7 /\
      x86_repN tn X
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) /\
      x86_halt_cell_nonzero
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))).
Proof.
  intros tn rows c0 Kw m Htn HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum.
  assert (Hmlt : S m < 2 ^ 32).
  { unfold tape_lo in Htn. lia. }
  apply (embed_x86_halt_cell_of_head_boundsN tn rows c0 Kw m
    Htn Hhalt0 Hhaltm Hbefore Hmpos Hmlt).
  - intros i Hi.
    exact (embed_head_lower_of_wanderN (lic_native_init rows c0 Kw)
      Kw m i Hi HmKw).
  - intros i Hi.
    exact (embed_head_upper_of_wanderN (lic_native_init rows c0 Kw)
      Kw m tn i HmKw Hi Hsum).
Qed.

Print Assumptions embed_x86_halt_cell_of_wanderN.
