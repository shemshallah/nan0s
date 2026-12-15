(** * The literal fixture prologue

    The first ten instructions of the fixture image initialize the
    control cells and enter the run100 subroutine:

      MOVI 13 1; MOVI 1 5; ST 1 0 100; MOVI 1 166; ST 1 0 101;
      ST 0 0 102; CALL 29; ST 15 0 103; MOVI 11 100; CALL 36.

    [P10] is the resulting pc-36 state.  This module proves its control
    fields, the exact four-cell memory update, and the reset table,
    code and tape-window facts used by the first body call. *)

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
  MinskyChartEncoding MinskyChartScan MinskyNaN16Universality
  MinskyNaN16LiteralScan MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralScanGeneric MinskyNaN16LiteralBody
  MinskyNaN16LiteralTableLink MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralBodyStep
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopStep
  MinskyNaN16LiteralLoopHalt MinskyNaN16LiteralLoopIter.

Definition P0 : LPState := lp_reset.
Definition P1 : LPState := lp_exec P0 (pMOVI 13 1).
Definition P2 : LPState := lp_exec P1 (pMOVI 1 5).
Definition P3 : LPState := lp_exec P2 (pST 1 0 100).
Definition P4 : LPState := lp_exec P3 (pMOVI 1 166).
Definition P5 : LPState := lp_exec P4 (pST 1 0 101).
Definition P6 : LPState := lp_exec P5 (pST 0 0 102).
Definition P7 : LPState := lp_exec P6 (pCALL 29).
Definition P8 : LPState := lp_exec P7 (pST 15 0 103).
Definition P9 : LPState := lp_exec P8 (pMOVI 11 100).
Definition P10 : LPState := lp_exec P9 (pCALL 36).

(** ** The reset image invariants *)

Lemma CodeOKm_reset : CodeOKm (lp_mem lp_reset).
Proof.
  intros pc Hpc.
  change (decode_word_p (mem_get reset_mem pc) =
    nth_error fixture_prog_full pc).
  rewrite (mem_get_reset pc) by lia.
  change (decode_word_p (literal_word_at pc) =
    nth_error fixture_prog_full pc).
  rewrite decode_full_pointwise by exact Hpc.
  symmetry. apply nth_error_nth'.
  destruct literal_full_code_decodes as (_ & _ & Hlen).
  rewrite Hlen. exact Hpc.
Qed.

Lemma reset_table_all :
  forall i, i < 184 -> TableRowInv (lp_mem lp_reset) i.
Proof.
  intros i Hi f Hf.
  change (word_payload
    (mem_get reset_mem (fixture_table_base + 8 * i + f)) =
    N.of_nat (nth f (nth i fixture_table []) 0)).
  assert (Hlt : fixture_table_base + 8 * i + f < 4366).
  { pose proof (fixture_table_below_tape i f
      ltac:(rewrite fixture_table_length; exact Hi) Hf) as H.
    unfold fixture_tape_base in H. lia. }
  rewrite (mem_get_reset _ Hlt).
  change (word_payload (literal_word_at (fixture_table_base + 8 * i + f)) =
    N.of_nat (nth f (nth i fixture_table []) 0)).
  apply N2Nat.inj.
  rewrite Nat2N.id.
  unfold payload_word.
  apply literal_table_payload_row.
  - rewrite fixture_table_length. exact Hi.
  - exact Hf.
Qed.

Definition window_ok_bool (m : MemP) (c : AddressConfig) (K : nat) : bool :=
  forallb (fun i =>
      N.eqb (word_payload (mem_get m (tape_lo + i)))
        (N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z)))
    (seq 0 256).

Lemma window_ok_bool_true :
  forall m c K,
    window_ok_bool m c K = true ->
    WindowTape m c K.
Proof.
  intros m c K H i Hi.
  unfold window_ok_bool in H.
  assert (Hin : In i (seq 0 256)) by (apply in_seq; lia).
  pose proof (forallb_forall_in nat
    (fun i0 =>
      N.eqb (word_payload (mem_get m (tape_lo + i0)))
        (N.of_nat (a_tape c (Z.of_nat i0 - Z.of_nat K)%Z)))
    (seq 0 256) H i Hin) as Hxi.
  apply N.eqb_eq in Hxi. exact Hxi.
Qed.

Lemma reset_window :
  WindowTape (lp_mem lp_reset) initial_address_config 128.
Proof.
  apply window_ok_bool_true. vm_compute. reflexivity.
Qed.

(** ** The four control-cell writes *)

Definition setup_mem : MemP :=
  mem_set
    (mem_set
      (mem_set
        (mem_set reset_mem 100 (nan_mkwordN 5%N 10))
        101 (nan_mkwordN 166%N 10))
      102 (nan_mkwordN 0%N 10))
    103 (nan_mkwordN 7%N 10).

Lemma lp_mem_setup : lp_mem P10 = setup_mem.
Proof. vm_compute. reflexivity. Qed.

Lemma MemP_wf_setup : MemP_wf setup_mem.
Proof.
  unfold setup_mem.
  apply MemP_wf_mem_set. apply MemP_wf_mem_set.
  apply MemP_wf_mem_set. apply MemP_wf_mem_set.
  apply MemP_wf_reset.
Qed.

Lemma CodeOKm_setup : CodeOKm setup_mem.
Proof.
  unfold setup_mem.
  eapply CodeOKm_mem_set_data.
  - lia.
  - lia.
  - apply MemP_wf_mem_set. apply MemP_wf_mem_set.
    apply MemP_wf_mem_set. apply MemP_wf_reset.
  - eapply CodeOKm_mem_set_data.
    + lia.
    + lia.
    + apply MemP_wf_mem_set. apply MemP_wf_mem_set.
      apply MemP_wf_reset.
    + eapply CodeOKm_mem_set_data.
      * lia.
      * lia.
      * apply MemP_wf_mem_set. apply MemP_wf_reset.
      * eapply CodeOKm_mem_set_data.
        -- lia.
        -- lia.
        -- apply MemP_wf_reset.
        -- apply CodeOKm_reset.
Qed.

Lemma TableRowInv_setup :
  forall i, i < 184 -> TableRowInv setup_mem i.
Proof.
  intros i Hi.
  unfold setup_mem.
  eapply TableRowInv_mem_set_low.
  - unfold fixture_table_base. lia.
  - exact Hi.
  - apply MemP_wf_mem_set. apply MemP_wf_mem_set.
    apply MemP_wf_mem_set. apply MemP_wf_reset.
  - eapply TableRowInv_mem_set_low.
    + unfold fixture_table_base. lia.
    + exact Hi.
    + apply MemP_wf_mem_set. apply MemP_wf_mem_set. apply MemP_wf_reset.
    + eapply TableRowInv_mem_set_low.
      * unfold fixture_table_base. lia.
      * exact Hi.
      * apply MemP_wf_mem_set. apply MemP_wf_reset.
      * eapply TableRowInv_mem_set_low.
        -- unfold fixture_table_base. lia.
        -- exact Hi.
        -- apply MemP_wf_reset.
        -- apply reset_table_all. exact Hi.
Qed.

Lemma WindowTape_setup :
  WindowTape setup_mem initial_address_config 128.
Proof.
  unfold setup_mem.
  eapply WindowTape_mem_set_below.
  - apply MemP_wf_mem_set. apply MemP_wf_mem_set.
    apply MemP_wf_mem_set. apply MemP_wf_reset.
  - unfold tape_lo. lia.
  - eapply WindowTape_mem_set_below.
    + apply MemP_wf_mem_set. apply MemP_wf_mem_set. apply MemP_wf_reset.
    + unfold tape_lo. lia.
    + eapply WindowTape_mem_set_below.
      * apply MemP_wf_mem_set. apply MemP_wf_reset.
      * unfold tape_lo. lia.
      * eapply WindowTape_mem_set_below.
        -- apply MemP_wf_reset.
        -- unfold tape_lo. lia.
        -- apply reset_window.
Qed.

(** ** The pc-36 state fields *)

Lemma setup_mem_pad :
  forall i, i < 73 ->
    mem_get setup_mem (1576 + i) = mem_get reset_mem (1576 + i).
Proof.
  intros i Hi. unfold setup_mem.
  set (m0 := reset_mem).
  set (m1 := mem_set m0 100 (nan_mkwordN 5%N 10)).
  set (m2 := mem_set m1 101 (nan_mkwordN 166%N 10)).
  set (m3 := mem_set m2 102 (nan_mkwordN 0%N 10)).
  change (mem_get (mem_set m3 103 (nan_mkwordN 7%N 10)) (1576 + i) =
          mem_get m0 (1576 + i)).
  assert (Hwf0 : MemP_wf m0) by (unfold m0; apply MemP_wf_reset).
  assert (Hwf1 : MemP_wf m1)
    by (unfold m1; apply MemP_wf_mem_set; exact Hwf0).
  assert (Hwf2 : MemP_wf m2)
    by (unfold m2; apply MemP_wf_mem_set; exact Hwf1).
  assert (Hwf3 : MemP_wf m3)
    by (unfold m3; apply MemP_wf_mem_set; exact Hwf2).
  assert (Hx : 1576 + i < 4366) by lia.
  rewrite (mem_get_mem_set_neq_all m3 103 (nan_mkwordN 7%N 10)
    (1576 + i) Hwf3 ltac:(lia) ltac:(lia)).
  unfold m3.
  rewrite (mem_get_mem_set_neq_all m2 102 (nan_mkwordN 0%N 10)
    (1576 + i) Hwf2 ltac:(lia) ltac:(lia)).
  unfold m2.
  rewrite (mem_get_mem_set_neq_all m1 101 (nan_mkwordN 166%N 10)
    (1576 + i) Hwf1 ltac:(lia) ltac:(lia)).
  unfold m1.
  rewrite (mem_get_mem_set_neq_all m0 100 (nan_mkwordN 5%N 10)
    (1576 + i) Hwf0 ltac:(lia) ltac:(lia)).
  reflexivity.
Qed.

Lemma P10_pc : lp_pc P10 = 36.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_halted : lp_halted P10 = false.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_len : List.length (lp_reg P10) = 16.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_r0 : lget_regN (lp_reg P10) 0 = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_r11 : lget_regN (lp_reg P10) 11 = N.of_nat 100.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_r13 : lget_regN (lp_reg P10) 13 = 1%N.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_r15 : lget_regN (lp_reg P10) 15 = N.of_nat 32.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_p100 :
  word_payload (mem_get (lp_mem P10) 100) = N.of_nat 5.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_p101 :
  word_payload (mem_get (lp_mem P10) 101) = N.of_nat 166.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_p99 :
  word_payload (mem_get (lp_mem P10) 99) = N.of_nat tape_lo.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_p103 :
  word_payload (mem_get (lp_mem P10) 103) = N.of_nat 7.
Proof. vm_compute. reflexivity. Qed.

Lemma P10_p102 :
  word_payload (mem_get (lp_mem P10) 102) = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma lp_run_setup : lp_run 10 lp_reset = P10.
Proof. vm_compute. reflexivity. Qed.

Print Assumptions reset_table_all.
Print Assumptions reset_window.
Print Assumptions lp_mem_setup.
Print Assumptions CodeOKm_setup.
Print Assumptions TableRowInv_setup.
Print Assumptions WindowTape_setup.
Print Assumptions P10_p100.
Print Assumptions lp_run_setup.
