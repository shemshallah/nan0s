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
  MinskyNaN16LiteralLoopIter
  MinskyAddressRefinement MinskyTable
  MinskyNaN16LiteralStepBridge
  MinskyNaN16Action MinskyNaN16Prelude MinskyNaN16StepSpec
  MinskyWideSource MinskyLeftInfinite.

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

Print Assumptions image_loop_memN_eq.
Print Assumptions literal_vm_of_imageN_eq.
Print Assumptions literal_vm_of_imageN_mem_read.
Print Assumptions nan0s_unified_image_universality_head_boundsN.
Print Assumptions nan0s_unified_image_universality_wander_uncondN.
