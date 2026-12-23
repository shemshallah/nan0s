(** * Unified image-level N assembly

    [literal_vm_of_imageN] builds the literal VM from the parameterized
    image builder [image_of_tape] on the window tape, with the four
    loop-entry control cells overwritten.  It is definitionally the
    same VM as [vm_of_lp_loop_initN], and its memory agrees with
    [image_of_tape] at every address below [image_len_of tn] except
    the four control cells.

    [nan0s_unified_image_universality_head_boundsN] packages the
    literal image VM, canonical VM and address-machine halting
    conclusions under the [N]-head-bound hypothesis. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralImageN MinskyNaN16LiteralLoaderN
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralWanderN
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyNaN16LiteralLoopRep MinskyNaN16LiteralLoopRepN
  MinskyNaN16LiteralTapeWindow MinskyNaN16LiteralTapeFrame
  MinskyNaN16LiteralLoopIter MinskyNaN16LiteralLoopIterN
  MinskyNaN16LiteralLoopFrameN MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN
  MinskyAddressRefinement MinskyTable
  MinskyNaN16LiteralStepBridge
  MinskyNaN16Action MinskyNaN16Prelude MinskyNaN16StepSpec
  MinskyWideSource MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyBookRawBuffer MinskyLeftInfiniteClockRun.

Open Scope nat_scope.

Unset Implicit Arguments.

(** ** Image-builder loop-entry memory *)

Definition image_loop_memN
    (tn : nat) (c : AddressConfig) (K head : nat) : MemP :=
  mem_setN tn
    (mem_setN tn
      (mem_setN tn
        (mem_setN tn (mem_of_tape (window_tapeN tn c K)) 100
          (nan_mkwordN (N.of_nat (a_state c)) 10))
        101 (nan_mkwordN (N.of_nat head) 10))
      102 (nan_mkwordN 0%N 10))
    103 (nan_mkwordN 7%N 10).

Lemma image_loop_memN_eq :
  forall tn c K head,
    image_loop_memN tn c K head = lp_loop_init_memN tn c K head.
Proof.
  intros. unfold image_loop_memN, lp_loop_init_memN, loop_mem3, loop_mem2,
    loop_mem1, loop_mem0.
  rewrite lp_mem_lp_load_windowN.
  reflexivity.
Qed.

Definition literal_vm_of_imageN
    (tn : nat) (c : AddressConfig) (K n head : nat) : VM :=
  {| vm_pc := 0;
     vm_reg := fun r => match r with
                       | 2 => head
                       | 13 => 1
                       | _ => 0
                       end;
     vm_mem := fun a => payload_word
       (mem_getN tn (image_loop_memN tn c K head) a);
     vm_zf := false;
     vm_lf := false;
     vm_halted := false;
     vm_link := 0 |}.

Lemma literal_vm_of_imageN_eq :
  forall tn c K n head,
    literal_vm_of_imageN tn c K n head =
    vm_of_lp_loop_initN tn c K n head.
Proof.
  intros. unfold literal_vm_of_imageN, vm_of_lp_loop_initN, lp_loop_initN.
  cbn [vm_mem vm_reg lp_mem].
  rewrite image_loop_memN_eq.
  reflexivity.
Qed.

Lemma lp_loop_init_memN_read_image :
  forall tn c K head a,
    a < image_len_of tn ->
    a <> 100 -> a <> 101 -> a <> 102 -> a <> 103 ->
    mem_getN tn (lp_loop_init_memN tn c K head) a =
    nth a (image_of_tape (window_tapeN tn c K)) 0%N.
Proof.
  intros tn c K head a Ha H100 H101 H102 H103.
  unfold lp_loop_init_memN.
  rewrite (mem_getN_mem_setN_neq_all tn (loop_mem3 tn c K head) 103
    (nan_mkwordN 7%N 10) a (MemP_wfN_loop_mem3 tn c K head)
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia) H103).
  unfold loop_mem3.
  rewrite (mem_getN_mem_setN_neq_all tn (loop_mem2 tn c K head) 102
    (nan_mkwordN 0%N 10) a (MemP_wfN_loop_mem2 tn c K head)
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia) H102).
  unfold loop_mem2.
  rewrite (mem_getN_mem_setN_neq_all tn (loop_mem1 tn c K) 101
    (nan_mkwordN (N.of_nat head) 10) a (MemP_wfN_loop_mem1 tn c K)
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia) H101).
  unfold loop_mem1.
  rewrite (mem_getN_mem_setN_neq_all tn (loop_mem0 tn c K) 100
    (nan_mkwordN (N.of_nat (a_state c)) 10) a
    (MemP_wfN_loop_mem0 tn c K)
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia) H100).
  unfold loop_mem0.
  rewrite (lp_load_windowN_mem_get_image tn c K a Ha).
  reflexivity.
Qed.

Lemma image_loop_memN_read_image :
  forall tn c K head a,
    a < image_len_of tn ->
    a <> 100 -> a <> 101 -> a <> 102 -> a <> 103 ->
    mem_getN tn (image_loop_memN tn c K head) a =
    nth a (image_of_tape (window_tapeN tn c K)) 0%N.
Proof.
  intros tn c K head a Ha H100 H101 H102 H103.
  rewrite image_loop_memN_eq.
  apply (lp_loop_init_memN_read_image tn c K head a Ha H100 H101 H102 H103).
Qed.

Lemma lp_loop_initN_mem_read_image :
  forall tn c K n head a,
    a < image_len_of tn ->
    a <> 100 -> a <> 101 -> a <> 102 -> a <> 103 ->
    mem_getN tn (lp_mem (lp_loop_initN tn c K n head)) a =
    nth a (image_of_tape (window_tapeN tn c K)) 0%N.
Proof.
  intros tn c K n head a Ha H100 H101 H102 H103.
  unfold lp_loop_initN. cbn [lp_mem].
  apply (lp_loop_init_memN_read_image tn c K head a Ha H100 H101 H102 H103).
Qed.

Definition tape_cells_of (rows : list WideSourceRow) (c0 : LeftInfiniteConfig)
    (Kw tn : nat) : list N :=
  window_tapeN tn
    (embed_config (lic_native_init rows c0 Kw) 0) Kw.

Definition image_of_source (rows : list WideSourceRow) (c0 : LeftInfiniteConfig)
    (Kw tn : nat) : list N :=
  image_of_tape (tape_cells_of rows c0 Kw tn).

Lemma literal_vm_of_imageN_mem_read :
  forall tn c K n head a,
    a < image_len_of tn ->
    a <> 100 -> a <> 101 -> a <> 102 -> a <> 103 ->
    vm_mem (literal_vm_of_imageN tn c K n head) a =
    payload_word (nth a (image_of_tape (window_tapeN tn c K)) 0%N).
Proof.
  intros tn c K n head a Ha H100 H101 H102 H103.
  unfold literal_vm_of_imageN. cbn [vm_mem].
  change (payload_word
    (mem_getN tn (image_loop_memN tn c K head) a) =
    payload_word (nth a (image_of_tape (window_tapeN tn c K)) 0%N)).
  rewrite (image_loop_memN_read_image tn c K head a Ha H100 H101 H102 H103).
  reflexivity.
Qed.

Lemma literal_vm_of_imageN_mem_read_source :
  forall rows c0 Kw tn n head a,
    a < image_len_of tn ->
    a <> 100 -> a <> 101 -> a <> 102 -> a <> 103 ->
    vm_mem
      (literal_vm_of_imageN tn
        (embed_config (lic_native_init rows c0 Kw) 0) Kw n head) a =
    payload_word (nth a (image_of_source rows c0 Kw tn) 0%N).
Proof.
  intros rows c0 Kw tn n head a Ha H100 H101 H102 H103.
  unfold image_of_source, tape_cells_of.
  apply literal_vm_of_imageN_mem_read; assumption.
Qed.

Lemma literal_vm_of_imageN_mem_100 :
  forall tn c K n head,
    a_state c < 23 ->
    vm_mem (literal_vm_of_imageN tn c K n head) 100 = a_state c.
Proof.
  intros tn c K n head Hst.
  unfold literal_vm_of_imageN. cbn [vm_mem].
  change (payload_word
    (mem_getN tn (image_loop_memN tn c K head) 100) = a_state c).
  rewrite image_loop_memN_eq.
  change (N.to_nat (word_payload
    (mem_getN tn (lp_loop_init_memN tn c K head) 100)) = a_state c).
  rewrite (lp_loop_init_memN_payload100 tn c K head Hst).
  rewrite Nat2N.id. reflexivity.
Qed.

Lemma literal_vm_of_imageN_mem_101 :
  forall tn c K n head,
    head < 2 ^ 32 ->
    vm_mem (literal_vm_of_imageN tn c K n head) 101 = head.
Proof.
  intros tn c K n head Hhead32.
  unfold literal_vm_of_imageN. cbn [vm_mem].
  change (payload_word
    (mem_getN tn (image_loop_memN tn c K head) 101) = head).
  rewrite image_loop_memN_eq.
  change (N.to_nat (word_payload
    (mem_getN tn (lp_loop_init_memN tn c K head) 101)) = head).
  rewrite (lp_loop_init_memN_payload101 tn c K head Hhead32).
  rewrite Nat2N.id. reflexivity.
Qed.

Lemma literal_vm_of_imageN_mem_102 :
  forall tn c K n head,
    vm_mem (literal_vm_of_imageN tn c K n head) 102 = 0.
Proof.
  intros tn c K n head.
  unfold literal_vm_of_imageN. cbn [vm_mem].
  change (payload_word
    (mem_getN tn (image_loop_memN tn c K head) 102) = 0).
  rewrite image_loop_memN_eq.
  change (N.to_nat (word_payload
    (mem_getN tn (lp_loop_init_memN tn c K head) 102)) = 0).
  rewrite (lp_loop_init_memN_payload102 tn c K head).
  reflexivity.
Qed.

Lemma literal_vm_of_imageN_mem_103 :
  forall tn c K n head,
    vm_mem (literal_vm_of_imageN tn c K n head) 103 = 7.
Proof.
  intros tn c K n head.
  unfold literal_vm_of_imageN. cbn [vm_mem].
  change (payload_word
    (mem_getN tn (image_loop_memN tn c K head) 103) = 7).
  rewrite image_loop_memN_eq.
  change (N.to_nat (word_payload
    (mem_getN tn (lp_loop_init_memN tn c K head) 103)) = 7).
  rewrite (lp_loop_init_memN_payload103 tn c K head).
  rewrite Nat2N.id. reflexivity.
Qed.

(** ** Image-level universality under [N] head bounds *)

Theorem nan0s_unified_image_universality_head_boundsN :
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
          (literal_vm_of_imageN tn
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
  destruct (embed_lic_eventually_both_vms_halted_headboundsN p rows c0 tn
    Hwf Hne Hlen Hok Hhalt0 Hsrc Htn Hbound) as
    [Kw [m [HmKw [Hlp [Hcan Haddr]]]]].
  exists Kw, m. split; [exact HmKw|].
  split.
  - rewrite literal_vm_of_imageN_eq. exact Hlp.
  - split; [exact Hcan|exact Haddr].
Qed.

Theorem nan0s_unified_image_canonical_universalityN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (left_infinite_eventually_halts rows c0 <->
     exists Kw m,
       (m <= Kw)%nat /\
       nan16_vm_halted
         (vm_run m
           (nan16_vm_of_addr Kw
             (embed_config (lic_native_init rows c0 Kw) 0))
           fixture_table fixture_table_base) /\
       a_halted (address_run m address_step_indexed
         (embed_config (lic_native_init rows c0 Kw) 0)) = true).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0. split.
  - intros Hsrc.
    exact (embed_lic_eventually_canonical_halted_wander_uncondN p rows c0
      Hwf Hne Hlen Hok Hhalt0 Hsrc).
  - intros [Kw [m [HmKw [Hvm Hhaltaddr]]]].
    eapply nan16_vm_halt_to_source with (p:=p) (K:=Kw) (t:=m)
      (vm:=nan16_vm_of_addr Kw
        (embed_config (lic_native_init rows c0 Kw) 0)).
    + exact Hwf.
    + exact Hne.
    + exact Hlen.
    + exact Hok.
    + exact HmKw.
    + apply nan16_vm_of_addr_entry_ok.
    + apply nan16_vm_of_addr_window_rep.
      unfold embed_config. cbn [a_head]. lia.
    + exact Hvm.
Qed.

Theorem nan0s_unified_image_universality_wander_uncondN :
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
          (literal_vm_of_imageN tn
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
  destruct (embed_lic_eventually_both_vms_halted_wander_uncondN p rows c0
    Hwf Hne Hlen Hok Hhalt0 Hsrc Hbound32) as
    [tn [Kw [m [HmKw [Hlp [Hcan Haddr]]]]]].
  exists tn, Kw, m. split; [exact HmKw|].
  split.
  - rewrite literal_vm_of_imageN_eq. exact Hlp.
  - split; [exact Hcan|exact Haddr].
Qed.

Theorem nan0s_unified_image_universality_wander_iffN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (forall Kw m, (m <= Kw)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      Kw < 2 ^ 32) ->
    (left_infinite_eventually_halts rows c0 <->
     exists tn Kw m,
       (1 <= m)%nat /\
       (m <= Kw)%nat /\
       (Kw < 2 ^ 32)%nat /\
       (Kw + m + 1 < tn)%nat /\
       nan16_vm_halted
         (vm_run m
           (literal_vm_of_imageN tn
             (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
           fixture_table fixture_table_base) /\
       a_halted (address_run m address_step_indexed
         (embed_config (lic_native_init rows c0 Kw) 0)) = true).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hbound32. split.
  - intros Hsrc.
    destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
      Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [HnotHaltm Hbefore]]]]]].
    pose proof (Hbound32 Kw m HmKw Hhaltm Hbefore) as HKw32.
    exists (Kw + m + 2), Kw, m.
    split; [exact Hmpos|].
    split; [exact HmKw|].
    split; [exact HKw32|].
    split; [lia|].
    destruct (embed_both_vms_halted_of_wander_uncondN (Kw + m + 2)
      rows c0 Kw m HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw ltac:(lia))
      as [Hlp [Hcan Haddr]].
    split.
    + rewrite literal_vm_of_imageN_eq. exact Hlp.
    + exact Haddr.
  - intros [tn [Kw [m [Hmpos [HmKw [HKw32 [Hlt [Hvm Haddr]]]]]]]].
    assert (HcfgRun : c_halted (run m
        (lic_native_init rows c0 Kw)) = true).
    { destruct (every_zipper_run_has_address_refinement m
        (lic_native_init rows c0 Kw) 0) as [_ [Hh_m _]].
      rewrite Hh_m. exact Haddr. }
    apply (proj2 (lic_lifted_halting_equivalence p rows c0
      Hwf Hne Hlen Hok)).
    exists Kw, m. split; [exact HmKw|].
    unfold lic_native_init in HcfgRun. exact HcfgRun.
Qed.

Definition lic_small_window_halting (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig) : Prop :=
  exists Kw m,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    c_halted (run m (lic_native_init rows c0 Kw)) = true.

Lemma lic_small_window_halting_source :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    lic_small_window_halting rows c0 ->
    left_infinite_eventually_halts rows c0.
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0
    [Kw [m [Hmpos [HmKw [HKw32 Hhalt]]]]].
  apply (proj2 (lic_lifted_halting_equivalence p rows c0
    Hwf Hne Hlen Hok)).
  exists Kw, m. split; [exact HmKw|].
  unfold lic_native_init in Hhalt.
  rewrite Hhalt0 in Hhalt.
  rewrite Hhalt0.
  exact Hhalt.
Qed.

Theorem nan0s_unified_image_small_window_iffN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (lic_small_window_halting rows c0 <->
     exists tn Kw m,
       (1 <= m)%nat /\
       (m <= Kw)%nat /\
       (Kw < 2 ^ 32)%nat /\
       (Kw + m + 1 < tn)%nat /\
       nan16_vm_halted
         (vm_run m
           (literal_vm_of_imageN tn
             (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
           fixture_table fixture_table_base) /\
       a_halted (address_run m address_step_indexed
         (embed_config (lic_native_init rows c0 Kw) 0)) = true).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0. split.
  - intros [Kw [m [Hmpos [HmKw [HKw32 Hhaltm]]]]].
    set (cfg := lic_native_init rows c0 Kw).
    assert (HcfgNotHalt : c_halted cfg = false).
    { unfold cfg, lic_native_init. rewrite Hhalt0.
      unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
    assert (Hdec : forall i,
      {c_halted (run i cfg) = true} +
      {~ c_halted (run i cfg) = true}).
    { intro i. destruct (c_halted (run i cfg)) eqn:E.
      - left. reflexivity.
      - right. intro H. discriminate. }
    destruct (minimal_witness
      (fun i => c_halted (run i cfg) = true) Hdec m Hhaltm)
      as [m0 [Hm0lem [Hhaltm0 Hmin0]]].
    assert (Hm0pos : (1 <= m0)%nat).
    { destruct m0 as [|m0']; [|lia].
      cbn [run] in Hhaltm0. rewrite HcfgNotHalt in Hhaltm0.
      discriminate. }
    assert (Hbefore : forall i, i < m0 ->
      c_halted (run i cfg) = false).
    { intros i Hi.
      destruct (c_halted (run i cfg)) eqn:E; [|reflexivity].
      exfalso. exact (Hmin0 i Hi E). }
    assert (Hm0Kw : (m0 <= Kw)%nat) by lia.
    unfold cfg in Hhaltm0, Hbefore.
    destruct (embed_both_vms_halted_of_wander_uncondN (Kw + m0 + 2)
      rows c0 Kw m0 HKw32 Hhalt0 Hhaltm0 Hbefore Hm0pos Hm0Kw
      ltac:(lia)) as [Hlp [Hcan Haddr]].
    exists (Kw + m0 + 2), Kw, m0.
    split; [exact Hm0pos|].
    split; [exact Hm0Kw|].
    split; [exact HKw32|].
    split; [lia|].
    split.
    + rewrite literal_vm_of_imageN_eq. exact Hlp.
    + exact Haddr.
  - intros [tn [Kw [m [Hmpos [HmKw [HKw32 [Hlt [Hvm Haddr]]]]]]]].
    exists Kw, m. split; [exact Hmpos|].
    split; [exact HmKw|].
    split; [exact HKw32|].
    destruct (every_zipper_run_has_address_refinement m
      (lic_native_init rows c0 Kw) 0) as [_ [Hh_m _]].
    rewrite Hh_m. exact Haddr.
Qed.

Definition lic_head_window_halting (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig) : Prop :=
  exists tn Kw m,
    (1 <= m)%nat /\
    (Kw < 2 ^ 32)%nat /\
    c_halted (run m (lic_native_init rows c0 Kw)) = true /\
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) /\
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw) /\
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn).

Lemma lic_small_window_halting_head_window :
  forall rows c0,
    lic_halted c0 = false ->
    lic_small_window_halting rows c0 ->
    lic_head_window_halting rows c0.
Proof.
  intros rows c0 Hhalt0 [Kw [m [Hmpos [HmKw [HKw32 Hhaltm]]]]].
  set (cfg := lic_native_init rows c0 Kw).
  assert (HcfgNotHalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hdec : forall i,
    {c_halted (run i cfg) = true} +
    {~ c_halted (run i cfg) = true}).
  { intro i. destruct (c_halted (run i cfg)) eqn:E.
    - left. reflexivity.
    - right. intro H. discriminate. }
  destruct (minimal_witness (fun i => c_halted (run i cfg) = true)
    Hdec m Hhaltm) as [m0 [Hm0lem [Hhaltm0 Hmin0]]].
  assert (Hm0pos : (1 <= m0)%nat).
  { destruct m0 as [|m0']; [|lia].
    cbn [run] in Hhaltm0. rewrite HcfgNotHalt in Hhaltm0.
    discriminate. }
  assert (Hbefore : forall i, i < m0 ->
    c_halted (run i cfg) = false).
  { intros i Hi.
    destruct (c_halted (run i cfg)) eqn:E; [|reflexivity].
    exfalso. exact (Hmin0 i Hi E). }
  assert (Hm0Kw : (m0 <= Kw)%nat) by lia.
  unfold cfg in Hhaltm0, Hbefore.
  exists (Kw + m0 + 2), Kw, m0.
  split; [exact Hm0pos|].
  split; [exact HKw32|].
  split; [exact Hhaltm0|].
  split; [exact Hbefore|].
  split.
  - intros i Hi.
    exact (embed_head_lower_of_wanderN
      (lic_native_init rows c0 Kw) Kw m0 i Hi Hm0Kw).
  - intros i Hi.
    exact (embed_head_upper_of_wanderN
      (lic_native_init rows c0 Kw) Kw m0 (Kw + m0 + 2) i
      Hm0Kw Hi ltac:(lia)).
Qed.

Theorem nan0s_unified_image_universality_head_windowN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    lic_head_window_halting rows c0 ->
    exists tn Kw m,
      (1 <= m)%nat /\
      (Kw < 2 ^ 32)%nat /\
      nan16_vm_halted
        (vm_run m
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init rows c0 Kw) 0) Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw
            (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0
    [tn [Kw [m [Hmpos [HKw32 [Hhaltm [Hbefore [Hlower Hupper]]]]]]]].
  destruct (embed_both_vms_halted_of_head_boundsN_split tn rows c0 Kw m
    HKw32 Hhalt0 Hhaltm Hbefore Hmpos Hlower Hupper)
    as [Hlp [Hcan Haddr]].
  exists tn, Kw, m. split; [exact Hmpos|].
  split; [exact HKw32|].
  split; [|split].
  - rewrite literal_vm_of_imageN_eq. exact Hlp.
  - exact Hcan.
  - exact Haddr.
Qed.

Lemma always_right_infinite_ok :
  left_infinite_ok lic_always_right_start.
Proof.
  unfold left_infinite_ok, lic_always_right_start. cbn.
  split; [lia|]. intros z Hz. reflexivity.
Qed.

Lemma always_right_head_window_halting :
  lic_head_window_halting always_right_rows lic_always_right_start.
Proof.
  exists 512, 128, 527.
  split; [lia|].
  split.
  { apply Nat.lt_le_trans with (m := 2 ^ 8).
    - apply Nat.ltb_lt. vm_compute. reflexivity.
    - apply Nat.pow_le_mono_r; lia. }
  split; [exact always_right_cfg_halted_527|].
  split; [exact always_right_cfg_not_halted_before|].
  split.
  - intros i Hi. exact (proj1 (always_right_head_bounds_512 i ltac:(lia))).
  - intros i Hi. exact (proj2 (always_right_head_bounds_512 i Hi)).
Qed.

Corollary always_right_image_halting_from_head_window :
  exists tn Kw m,
    (1 <= m)%nat /\
    (Kw < 2 ^ 32)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init always_right_rows
            lic_always_right_start Kw) 0) Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw
          (embed_config (lic_native_init always_right_rows
            lic_always_right_start Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start Kw) 0)) = true.
Proof.
  apply nan0s_unified_image_universality_head_windowN with (p := 0).
  - exact always_right_wellformed.
  - discriminate.
  - reflexivity.
  - exact always_right_infinite_ok.
  - reflexivity.
  - exact always_right_head_window_halting.
Qed.

Lemma always_right_native_init_state :
  c_state (lic_native_init always_right_rows lic_always_right_start 128) = 5.
Proof.
  unfold lic_native_init. cbn [lic_halted].
  unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state.
Qed.

Lemma always_right_native_init_halted :
  c_halted (lic_native_init always_right_rows lic_always_right_start 128) = false.
Proof.
  unfold lic_native_init. cbn [lic_halted].
  unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted.
Qed.

Lemma always_right_ok_runN_512_526 :
  ok_runN 512 526
    (embed_config (lic_native_init always_right_rows
      lic_always_right_start 128) 0) 128 = true.
Proof.
  set (cfg := lic_native_init always_right_rows lic_always_right_start 128).
  assert (Hcfgstate : c_state cfg = 5).
  { unfold cfg, lic_native_init. cbn [lic_halted].
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  assert (Hcfghalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. cbn [lic_halted].
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  apply (ok_runN_of_embed_run 512 526 cfg 128).
  - intros i Hi.
    exact (config_find_of_address_bounds 526 cfg
      ltac:(rewrite Hcfgstate; lia)
      (lic_native_init_tape_lt8 always_right_rows lic_always_right_start
        128 eq_refl)
      ltac:(intros j Hj; unfold cfg;
        apply always_right_cfg_not_halted_before; lia)
      i Hi).
  - intros i Hi. exact (always_right_head_bounds_512 i ltac:(lia)).
Qed.

Theorem always_right_image_halting_512N :
  nan16_vm_halted
    (vm_run 527
      (literal_vm_of_imageN 512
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
  destruct always_right_both_vms_halted_512N as [Hlp [Hcan Haddr]].
  split; [|split].
  - rewrite literal_vm_of_imageN_eq. exact Hlp.
  - exact Hcan.
  - exact Haddr.
Qed.

Theorem always_right_lp_runN_512_rep :
  exists k X c' head',
    lp_runN 512 k
      (lp_loop_initN 512
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0) 128 527 128) = X /\
    LoopFrameN 512 X c' 128 1 head' /\
    c' = address_run 526 address_step_indexed
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0) /\
    nstate_window_rep_boundedN 512 fixture_table_base fixture_tape_base 128 512
      c' (lp_nstateN 512 X head') /\
    lp_run_safeN 512 k
      (lp_loop_initN 512
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0) 128 527 128) fixture_prog_full.
Proof.
  apply (lp_loop_init_run_bounded_repN 512
    (embed_config (lic_native_init always_right_rows
      lic_always_right_start 128) 0) 128 526 128).
  - unfold tape_lo. apply Nat.lt_le_incl.
    apply Nat.lt_le_trans with (m := 2 ^ 13);
      [apply Nat.ltb_lt; vm_compute; reflexivity |
       apply Nat.pow_le_mono_r; lia].
  - unfold embed_config. cbn [a_state].
    rewrite always_right_native_init_state. lia.
  - unfold embed_config. cbn [a_halted].
    exact always_right_native_init_halted.
  - unfold embed_config. cbn [a_head]. lia.
  - exact (lic_native_init_tape_lt8 always_right_rows lic_always_right_start
      128 eq_refl).
  - lia.
  - lia.
  - apply Nat.lt_le_trans with (m := 2 ^ 10);
      [apply Nat.ltb_lt; vm_compute; reflexivity |
       apply Nat.pow_le_mono_r; lia].
  - exact always_right_ok_runN_512_526.
Qed.

Theorem always_right_image_mem_512 :
  vm_mem
    (literal_vm_of_imageN 512
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0) 128 527 128) 100 = 5 /\
  vm_mem
    (literal_vm_of_imageN 512
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0) 128 527 128) 101 = 128 /\
  vm_mem
    (literal_vm_of_imageN 512
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0) 128 527 128) 102 = 0 /\
  vm_mem
    (literal_vm_of_imageN 512
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0) 128 527 128) 103 = 7 /\
  (forall a, a < image_len_of 512 ->
    a <> 100 -> a <> 101 -> a <> 102 -> a <> 103 ->
    vm_mem
      (literal_vm_of_imageN 512
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0) 128 527 128) a =
    payload_word (nth a
      (image_of_tape (window_tapeN 512
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0) 128)) 0%N)).
Proof.
  assert (Hst : a_state (embed_config (lic_native_init always_right_rows
      lic_always_right_start 128) 0) < 23).
  { unfold embed_config. cbn [a_state].
    rewrite always_right_native_init_state. lia. }
  assert (Hhead32 : 128 < 2 ^ 32).
  { apply Nat.lt_le_trans with 256; [lia|exact le_256_two32]. }
  split; [apply literal_vm_of_imageN_mem_100; exact Hst|].
  split; [apply literal_vm_of_imageN_mem_101; exact Hhead32|].
  split; [apply literal_vm_of_imageN_mem_102|].
  split; [apply literal_vm_of_imageN_mem_103|].
  intros a Ha H100 H101 H102 H103.
  apply literal_vm_of_imageN_mem_read; assumption.
Qed.

Print Assumptions image_loop_memN_eq.
Print Assumptions literal_vm_of_imageN_eq.
Print Assumptions literal_vm_of_imageN_mem_read_source.
Print Assumptions lp_loop_initN_mem_read_image.
Print Assumptions literal_vm_of_imageN_mem_read.
Print Assumptions literal_vm_of_imageN_mem_100.
Print Assumptions literal_vm_of_imageN_mem_101.
Print Assumptions literal_vm_of_imageN_mem_102.
Print Assumptions literal_vm_of_imageN_mem_103.
Print Assumptions nan0s_unified_image_canonical_universalityN.
Print Assumptions nan0s_unified_image_universality_head_boundsN.
Print Assumptions nan0s_unified_image_universality_wander_uncondN.
Print Assumptions nan0s_unified_image_universality_wander_iffN.
Print Assumptions lic_small_window_halting_source.
Print Assumptions nan0s_unified_image_small_window_iffN.
Print Assumptions lic_small_window_halting_head_window.
Print Assumptions nan0s_unified_image_universality_head_windowN.
Print Assumptions always_right_head_window_halting.
Print Assumptions always_right_image_halting_from_head_window.
Print Assumptions always_right_ok_runN_512_526.
Print Assumptions always_right_image_halting_512N.
Print Assumptions always_right_image_mem_512.
Print Assumptions always_right_lp_runN_512_rep.
