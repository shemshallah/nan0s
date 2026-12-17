(** * Bounded native representation of a literal loop frame

    A [LoopFrame] stores the control cells, the 256-cell tape window and
    the table.  We project it to an [NState] and prove the finite-window
    version of [nstate_window_rep].  This is the representation bridge
    consumed by the bounded-window universality lift. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralStaticSafety
  MinskyNaN16RunConcrete MinskyNaN16Run MinskyNaN16Prelude MinskyNaN16Action MinskyNaN16StepSpec
  MinskyAddressRefinement MinskyNaN16Window MinskyNaN16SourceArith MinskyNaN16ActionRun MinskyNaN16PreserveHead MinskyNaN16Words MinskyNaN16PreserveTable MinskyNaN16AddressStep
  MinskyNaN16LiteralValue MinskyTableData MinskyTable MinskyNaN16Lookup
  MinskyNaN16LiteralScan MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralScanGeneric MinskyNaN16LiteralBody
  MinskyNaN16LiteralTableLink MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralBodyStep
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralLoopSafe MinskyNaN16LiteralFixture MinskyNaN16LiteralSetup MinskyWideSource MinskyLeftInfinite MinskyLeftInfiniteLift MinskyLeftInfiniteClockRun MinskyLeftInfiniteEncoding MinskyLeftInfiniteEncode
  MinskySourceEncoding MinskyBookRawBuffer MinskyBookLocateRows MinskyMatchMacro MinskyConcreteEntry
  MinskyNaN16Universality.

Definition lp_nstate (L : LPState) (head : nat) : NState :=
  {| n_state := payload_word (mem_get (lp_mem L) action_state_addr);
     n_head := head;
     n_halt := payload_word (mem_get (lp_mem L) action_halt_addr);
     n_mem := fun a => payload_word (mem_get (lp_mem L) a) |}.

Definition nstate_window_rep_bounded
    (table_base base K W : nat) (c : AddressConfig) (ns : NState) : Prop :=
  n_state ns = a_state c /\
  n_head ns = Z.to_nat (a_head c + Z.of_nat K) /\
  (0 <= a_head c + Z.of_nat K)%Z /\
  n_head ns < W /\
  n_halt ns = (if a_halted c then 1 else 0) /\
  n_mem ns action_halt_addr = (if a_halted c then 1 else 0) /\
  (forall z : Z, (0 <= z + Z.of_nat K)%Z ->
     Z.to_nat (z + Z.of_nat K) < W ->
     n_mem ns (win_addr base K z) = a_tape c z) /\
  table_mem_at table_base nan16_rows (n_mem ns).

Theorem loopframe_nstate_rep_bounded :
  forall L c K m head W,
    (W <= 256)%nat ->
    head < W ->
    LoopFrame L c K m head ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K W
      c (lp_nstate L head).
Proof.
  intros L c K m head W HW HheadW Hfr.
  assert (HheadZ : (a_head c + Z.of_nat K)%Z = Z.of_nat head).
  { rewrite (lf_head_eq Hfr). lia. }
  assert (Hnstate : payload_word (mem_get (lp_mem L) action_state_addr) =
      a_state c).
  { unfold payload_word.
    change (N.to_nat (word_payload (mem_get (lp_mem L) 100)) = a_state c).
    rewrite (lf_p100 Hfr). rewrite Nat2N.id. reflexivity. }
  assert (Hnhead : head = Z.to_nat (a_head c + Z.of_nat K)).
  { rewrite HheadZ. symmetry. apply Nat2Z.id. }
  assert (Hpos : (0 <= a_head c + Z.of_nat K)%Z).
  { rewrite HheadZ. apply Zle_0_nat. }
  assert (Hbound : head < 256) by lia.
  assert (Hnhalt : payload_word (mem_get (lp_mem L) action_halt_addr) =
      (if a_halted c then 1 else 0)).
  { unfold payload_word.
    change (N.to_nat (word_payload (mem_get (lp_mem L) 102)) =
      (if a_halted c then 1 else 0)).
    rewrite (lf_p102 Hfr), (lf_ahalted Hfr). reflexivity. }
  assert (Hhaltcell : payload_word (mem_get (lp_mem L) action_halt_addr) =
      (if a_halted c then 1 else 0)) by exact Hnhalt.
  assert (Hwin : forall z : Z, (0 <= z + Z.of_nat K)%Z ->
      Z.to_nat (z + Z.of_nat K) < W ->
      (fun a => payload_word (mem_get (lp_mem L) a))
        (win_addr fixture_tape_base K z) = a_tape c z).
  { intros z Hz Hlt.
    unfold payload_word.
    change (N.to_nat (word_payload
      (mem_get (lp_mem L) (win_addr fixture_tape_base K z))) = a_tape c z).
    assert (Hi : Z.to_nat (z + Z.of_nat K) < 256) by lia.
    assert (Haddr : win_addr fixture_tape_base K z =
        tape_lo + Z.to_nat (z + Z.of_nat K)).
    { unfold win_addr, fixture_tape_base, tape_lo. reflexivity. }
    rewrite Haddr.
    rewrite (WindowTape_at (lp_mem L) c K
      (Z.to_nat (z + Z.of_nat K)) Hi (lf_window Hfr)).
    rewrite Nat2N.id.
    assert (HzK : (Z.of_nat (Z.to_nat (z + Z.of_nat K)) =
        z + Z.of_nat K)%Z) by (apply Z2Nat.id; exact Hz).
    rewrite HzK.
    replace (z + Z.of_nat K - Z.of_nat K)%Z with z by lia.
    reflexivity. }
  assert (Htable : table_mem_at fixture_table_base nan16_rows
      (fun a => payload_word (mem_get (lp_mem L) a))).
  { intros i f Hi Hf.
    unfold payload_word.
    change (N.to_nat (word_payload
      (mem_get (lp_mem L) (fixture_table_base + 8 * i + f))) =
      nth f (nth i nan16_rows []) 0).
    assert (Hi184 : i < 184).
    { rewrite <- nan16_rows_length. exact Hi. }
    assert (Hf8 : f < 8).
    { rewrite <- (nan16_rows_nth_len i Hi). exact Hf. }
    rewrite (lf_table Hfr i Hi184 f Hf8).
    rewrite Nat2N.id.
    rewrite (fixture_table_eq_nan16_rows).
    reflexivity. }
  unfold nstate_window_rep_bounded, lp_nstate. cbn.
  repeat split; assumption.
Qed.

Print Assumptions loopframe_nstate_rep_bounded.

(** ** Loop iterations produce a bounded native representation *)

Theorem body_iters_run_bounded_rep :
  forall L c K n head,
    S n < 2 ^ 32 ->
    LoopFrame L c K (S n) head ->
    ok_run n c K = true ->
    exists k X c' head',
      lp_run k L = X /\
      LoopFrame X c' K 1 head' /\
      c' = address_run n address_step_indexed c /\
      nstate_window_rep_bounded fixture_table_base fixture_tape_base K 256
        c' (lp_nstate X head') /\
      lp_run_safe k L fixture_prog_full.
Proof.
  intros L c K n head Hlt Hfr Hok.
  destruct (body_iters_run_safe n L c K head Hlt Hfr Hok)
    as [k [X [c' [head' [Hrun [Hfr' [Hc' Hsafe]]]]]]].
  exists k, X, c', head'. split; [exact Hrun|].
  split; [exact Hfr'|].
  split; [exact Hc'|].
  split.
  - apply (loopframe_nstate_rep_bounded X c' K 1 head' 256 ltac:(lia) (lf_head_bound Hfr') Hfr').
  - exact Hsafe.
Qed.

Print Assumptions body_iters_run_bounded_rep.

(** ** Initial loop frame for an arbitrary loaded window

    [lp_loop_init c K n head] is the Coq-level loop-entry state for a
    source configuration [c] placed in a [K]-shifted window: pc 32, the
    loop counter [n], tape window loaded from [c], and the control
    cells 100/101/102/103 holding state, head, halted=false and the
    return marker 7.  This is the literal counterpart of
    [nan16_vm_of_addr]: the initial state from which the safe loop
    iteration starts. *)

Definition lp_loop_init_mem (c : AddressConfig) (K head : nat) : MemP :=
  mem_set
    (mem_set
      (mem_set
        (mem_set (lp_mem (lp_load_window c K)) 100
          (nan_mkwordN (N.of_nat (a_state c)) 10))
        101 (nan_mkwordN (N.of_nat head) 10))
      102 (nan_mkwordN 0%N 10))
    103 (nan_mkwordN 7%N 10).

Definition lp_loop_init_regs (n : nat) : list N :=
  lset_word
    (lset_word
      (lset_word regs0 11 (N.of_nat n))
      13 1%N)
    15 (N.of_nat 32).

Definition lp_loop_init (c : AddressConfig) (K n head : nat) : LPState :=
  {| lp_pc := 32;
     lp_reg := lp_loop_init_regs n;
     lp_mem := lp_loop_init_mem c K head;
     lp_k := 0;
     lp_halted := false;
     lp_out := EmptyString |}.

Lemma lp_loop_init_mem_wf :
  forall c K head, MemP_wf (lp_loop_init_mem c K head).
Proof.
  intros c K head. unfold lp_loop_init_mem.
  apply MemP_wf_mem_set. apply MemP_wf_mem_set.
  apply MemP_wf_mem_set. apply MemP_wf_mem_set.
  apply (MemP_wf_lp_load_tape (window_tape c K)).
Qed.

Lemma load_window_code :
  forall c K, CodeOKm (lp_mem (lp_load_window c K)).
Proof.
  intros c K pc Hpc.
  rewrite (mem_get_lp_load_window_lt c K pc)
    by (unfold fixture_tape_base, fixture_table_base; lia).
  exact (CodeOKm_reset pc Hpc).
Qed.

Lemma load_window_table :
  forall c K i, i < 184 -> TableRowInv (lp_mem (lp_load_window c K)) i.
Proof.
  intros c K i Hi f Hf.
  rewrite (mem_get_lp_load_window_lt c K
    (fixture_table_base + 8 * i + f))
    by (unfold fixture_tape_base, fixture_table_base; lia).
  exact (reset_table_all i Hi f Hf).
Qed.

Lemma load_window_windowtape :
  forall c K,
    (forall z, a_tape c z < 8) ->
    WindowTape (lp_mem (lp_load_window c K)) c K.
Proof.
  intros c K Hlt8 i Hi.
  assert (Hb : win_mem c fixture_tape_base K (fixture_tape_base + i) < 2 ^ 32).
  { unfold win_mem.
    replace (fixture_tape_base + i - fixture_tape_base)%nat with i by lia.
    apply Nat.lt_trans with 8.
    - apply Hlt8.
    - apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  pose proof (lp_load_window_tape c K i Hi Hb) as Hcell.
  unfold payload_word in Hcell.
  unfold win_mem in Hcell.
  replace (fixture_tape_base + i - fixture_tape_base)%nat with i in Hcell by lia.
  change (word_payload
    (mem_get (lp_mem (lp_load_window c K)) (fixture_tape_base + i)) =
    N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)%Z)).
  rewrite <- (N2Nat.id (word_payload
    (mem_get (lp_mem (lp_load_window c K)) (fixture_tape_base + i)))).
  rewrite Hcell.
  reflexivity.
Qed.

Theorem lp_loop_init_loopframe :
  forall c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < 256 ->
    LoopFrame (lp_loop_init c K n head) c K n head.
Proof.
  intros c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc.
  set (m0 := lp_mem (lp_load_window c K)).
  assert (Hwf0 : MemP_wf m0)
    by (unfold m0; apply (MemP_wf_lp_load_tape (window_tape c K))).
  assert (Hwf1 : MemP_wf (mem_set m0 100 (nan_mkwordN (N.of_nat (a_state c)) 10)))
    by (apply MemP_wf_mem_set; exact Hwf0).
  assert (Hwf2 : MemP_wf (mem_set (mem_set m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
      (nan_mkwordN (N.of_nat head) 10)))
    by (apply MemP_wf_mem_set; exact Hwf1).
  assert (Hwf3 : MemP_wf (mem_set (mem_set (mem_set m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
      (nan_mkwordN (N.of_nat head) 10)) 102 (nan_mkwordN 0%N 10)))
    by (apply MemP_wf_mem_set; exact Hwf2).
  assert (Hwf4 : MemP_wf (lp_loop_init_mem c K head))
    by (unfold lp_loop_init_mem, m0; exact Hwf3).
  assert (Htable1 : forall i, i < 184 ->
      TableRowInv (mem_set m0 100 (nan_mkwordN (N.of_nat (a_state c)) 10)) i).
  { intros i Hi. apply (TableRowInv_mem_set_low m0 i 100
      (nan_mkwordN (N.of_nat (a_state c)) 10)).
    - unfold fixture_table_base. lia.
    - exact Hi.
    - exact Hwf0.
    - unfold m0. apply load_window_table. exact Hi. }
  assert (Htable2 : forall i, i < 184 ->
      TableRowInv (mem_set (mem_set m0 100
        (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
        (nan_mkwordN (N.of_nat head) 10)) i).
  { intros i Hi. apply (TableRowInv_mem_set_low _ i 101
      (nan_mkwordN (N.of_nat head) 10)).
    - unfold fixture_table_base. lia.
    - exact Hi.
    - exact Hwf1.
    - exact (Htable1 i Hi). }
  assert (Htable3 : forall i, i < 184 ->
      TableRowInv (mem_set (mem_set (mem_set m0 100
        (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
        (nan_mkwordN (N.of_nat head) 10)) 102 (nan_mkwordN 0%N 10)) i).
  { intros i Hi. apply (TableRowInv_mem_set_low _ i 102 (nan_mkwordN 0%N 10)).
    - unfold fixture_table_base. lia.
    - exact Hi.
    - exact Hwf2.
    - exact (Htable2 i Hi). }
  assert (Htable4 : forall i, i < 184 ->
      TableRowInv (lp_loop_init_mem c K head) i).
  { intros i Hi. unfold lp_loop_init_mem, m0.
    apply (TableRowInv_mem_set_low _ i 103 (nan_mkwordN 7%N 10)).
    - unfold fixture_table_base. lia.
    - exact Hi.
    - exact Hwf3.
    - exact (Htable3 i Hi). }
  assert (Hr100 : word_payload (mem_get (lp_loop_init_mem c K head) 100) =
      N.of_nat (a_state c)).
  { unfold lp_loop_init_mem. fold m0.
    rewrite (mem_get_mem_set_neq_all _ 103 (nan_mkwordN 7%N 10) 100 Hwf3)
      by lia.
    rewrite (mem_get_mem_set_neq_all _ 102 (nan_mkwordN 0%N 10) 100 Hwf2)
      by lia.
    rewrite (mem_get_mem_set_neq_all _ 101 (nan_mkwordN (N.of_nat head) 10)
      100 Hwf1) by lia.
    rewrite (mem_get_mem_set_eq m0 100 (nan_mkwordN (N.of_nat (a_state c)) 10)
      Hwf0 ltac:(lia)).
    apply nan_mkwordN_payload_small. apply nat_lt_two32_N. apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  assert (Hr101 : word_payload (mem_get (lp_loop_init_mem c K head) 101) =
      N.of_nat head).
  { unfold lp_loop_init_mem. fold m0.
    rewrite (mem_get_mem_set_neq_all _ 103 (nan_mkwordN 7%N 10) 101 Hwf3)
      by lia.
    rewrite (mem_get_mem_set_neq_all _ 102 (nan_mkwordN 0%N 10) 101 Hwf2)
      by lia.
    rewrite (mem_get_mem_set_eq _ 101 (nan_mkwordN (N.of_nat head) 10)
      Hwf1 ltac:(lia)).
    apply nan_mkwordN_payload_small. apply nat_lt_two32_N.
    apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  assert (Hr102 : word_payload (mem_get (lp_loop_init_mem c K head) 102) = 0%N).
  { unfold lp_loop_init_mem. fold m0.
    rewrite (mem_get_mem_set_neq_all _ 103 (nan_mkwordN 7%N 10) 102 Hwf3)
      by lia.
    rewrite (mem_get_mem_set_eq _ 102 (nan_mkwordN 0%N 10) Hwf2 ltac:(lia)).
    rewrite nan_mkwordN_payload. reflexivity. }
  assert (Hr103 : word_payload (mem_get (lp_loop_init_mem c K head) 103) =
      N.of_nat 7).
  { unfold lp_loop_init_mem. fold m0.
    rewrite (mem_get_mem_set_eq _ 103 (nan_mkwordN 7%N 10) Hwf3 ltac:(lia)).
    apply nan_mkwordN_payload_small. vm_compute. reflexivity. }
  assert (Hr99 : word_payload (mem_get (lp_loop_init_mem c K head) 99) =
      N.of_nat tape_lo).
  { unfold lp_loop_init_mem. fold m0.
    rewrite (mem_get_mem_set_neq_all _ 103 (nan_mkwordN 7%N 10) 99 Hwf3)
      by lia.
    rewrite (mem_get_mem_set_neq_all _ 102 (nan_mkwordN 0%N 10) 99 Hwf2)
      by lia.
    rewrite (mem_get_mem_set_neq_all _ 101 (nan_mkwordN (N.of_nat head) 10)
      99 Hwf1) by lia.
    rewrite (mem_get_mem_set_neq_all m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10) 99 Hwf0) by lia.
    unfold m0.
    pose proof (tape_base_payload c K) as Ht.
    unfold S0 in Ht. exact Ht. }
  assert (Hpad : forall i, i < 73 ->
      mem_get (lp_loop_init_mem c K head) (1576 + i) =
      mem_get reset_mem (1576 + i)).
  { intros i Hi. unfold lp_loop_init_mem. fold m0.
    rewrite (mem_get_mem_set_neq_all _ 103 (nan_mkwordN 7%N 10)
      (1576 + i) Hwf3) by lia.
    rewrite (mem_get_mem_set_neq_all _ 102 (nan_mkwordN 0%N 10)
      (1576 + i) Hwf2) by lia.
    rewrite (mem_get_mem_set_neq_all _ 101 (nan_mkwordN (N.of_nat head) 10)
      (1576 + i) Hwf1) by lia.
    rewrite (mem_get_mem_set_neq_all m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10) (1576 + i) Hwf0) by lia.
    unfold m0.
    rewrite (mem_get_lp_load_window_lt c K (1576 + i))
      by (unfold fixture_tape_base, fixture_table_base; lia).
    reflexivity. }
  assert (Hwin0 : WindowTape m0 c K)
    by (unfold m0; apply load_window_windowtape; exact Hlt8).
  assert (Hwin4 : WindowTape (lp_loop_init_mem c K head) c K).
  { unfold lp_loop_init_mem.
    apply (WindowTape_mem_set_below _ c K 103 (nan_mkwordN 7%N 10) Hwf3
      ltac:(unfold tape_lo; lia)).
    apply (WindowTape_mem_set_below _ c K 102 (nan_mkwordN 0%N 10) Hwf2
      ltac:(unfold tape_lo; lia)).
    apply (WindowTape_mem_set_below _ c K 101
      (nan_mkwordN (N.of_nat head) 10) Hwf1 ltac:(unfold tape_lo; lia)).
    apply (WindowTape_mem_set_below m0 c K 100
      (nan_mkwordN (N.of_nat (a_state c)) 10) Hwf0
      ltac:(unfold tape_lo; lia)).
    exact Hwin0. }
  assert (Hcode0 : CodeOKm m0) by (unfold m0; apply load_window_code).
  assert (Hcode1 : CodeOKm (mem_set m0 100 (nan_mkwordN (N.of_nat (a_state c)) 10))).
  { apply (CodeOKm_mem_set_data m0 100 _ ltac:(lia) ltac:(lia) Hwf0 Hcode0). }
  assert (Hcode2 : CodeOKm (mem_set (mem_set m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
      (nan_mkwordN (N.of_nat head) 10))).
  { apply (CodeOKm_mem_set_data _ 101 _ ltac:(lia) ltac:(lia) Hwf1 Hcode1). }
  assert (Hcode3 : CodeOKm (mem_set (mem_set (mem_set m0 100
      (nan_mkwordN (N.of_nat (a_state c)) 10)) 101
      (nan_mkwordN (N.of_nat head) 10)) 102 (nan_mkwordN 0%N 10))).
  { apply (CodeOKm_mem_set_data _ 102 _ ltac:(lia) ltac:(lia) Hwf2 Hcode2). }
  assert (Hcode4 : CodeOKm (lp_loop_init_mem c K head)).
  { unfold lp_loop_init_mem, m0.
    apply (CodeOKm_mem_set_data _ 103 _ ltac:(lia) ltac:(lia) Hwf3 Hcode3). }
  assert (Hlen0 : List.length regs0 = 16) by reflexivity.
  assert (HpcI : lp_pc (lp_loop_init c K n head) = 32) by reflexivity.
  assert (HhaltI : lp_halted (lp_loop_init c K n head) = false) by reflexivity.
  refine {| lf_pc := HpcI;
            lf_halted := HhaltI;
            lf_len := _;
            lf_code := Hcode4;
            lf_wf := Hwf4;
            lf_r11 := _;
            lf_r13 := _;
            lf_r0 := _;
            lf_r15 := _;
            lf_state := Hst;
            lf_ahalted := Hhalt;
            lf_head_eq := Hhead;
            lf_p100 := _;
            lf_p101 := _;
            lf_p99 := _;
            lf_p103 := _;
            lf_pad := _;
            lf_p102 := _;
            lf_window := Hwin4;
            lf_table := Htable4;
            lf_sym := Hlt8;
            lf_head_bound := ltac:(lia);
            lf_head_pos := Hpos;
            lf_head_succ := Hsucc |}.
  - unfold lp_loop_init, lp_loop_init_regs.
    repeat rewrite lset_word_length. exact Hlen0.
  - unfold lp_loop_init, lp_loop_init_regs. cbn [lp_reg].
    rewrite (lget_regN_lset_word_neq _ 15 (N.of_nat 32) 11 ltac:(lia)).
    rewrite (lget_regN_lset_word_neq _ 13 1%N 11 ltac:(lia)).
    rewrite (lget_regN_lset_word_eq regs0 11 (N.of_nat n)).
    + reflexivity.
    + rewrite Hlen0. lia.
  - unfold lp_loop_init, lp_loop_init_regs. cbn [lp_reg].
    rewrite (lget_regN_lset_word_neq _ 15 (N.of_nat 32) 13 ltac:(lia)).
    rewrite (lget_regN_lset_word_eq _ 13 1%N).
    + reflexivity.
    + unfold lp_loop_init, lp_loop_init_regs in *.
      rewrite lset_word_length. exact (ltac:(rewrite Hlen0; lia)).
  - unfold lp_loop_init, lp_loop_init_regs. cbn [lp_reg].
    rewrite (lget_regN_lset_word_neq _ 15 (N.of_nat 32) 0 ltac:(lia)).
    rewrite (lget_regN_lset_word_neq _ 13 1%N 0 ltac:(lia)).
    rewrite (lget_regN_lset_word_neq _ 11 (N.of_nat n) 0 ltac:(lia)).
    unfold lget_regN, regs0. cbn. reflexivity.
  - unfold lp_loop_init, lp_loop_init_regs. cbn [lp_reg].
    rewrite (lget_regN_lset_word_eq _ 15 (N.of_nat 32)).
    + reflexivity.
    + repeat rewrite lset_word_length. rewrite Hlen0. lia.
  - unfold lp_loop_init. cbn [lp_mem]. exact Hr100.
  - unfold lp_loop_init. cbn [lp_mem]. exact Hr101.
  - unfold lp_loop_init. cbn [lp_mem]. exact Hr99.
  - unfold lp_loop_init. cbn [lp_mem]. exact Hr103.
  - unfold lp_loop_init. cbn [lp_mem]. exact Hpad.
  - unfold lp_loop_init. cbn [lp_mem]. exact Hr102.
Qed.

Print Assumptions lp_loop_init_loopframe.

(** ** Running the literal loop from the initial frame *)

Theorem lp_loop_init_run_bounded_rep :
  forall c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < 256 ->
    S n < 2 ^ 32 ->
    ok_run n c K = true ->
    exists k X c' head',
      lp_run k (lp_loop_init c K (S n) head) = X /\
      LoopFrame X c' K 1 head' /\
      c' = address_run n address_step_indexed c /\
      nstate_window_rep_bounded fixture_table_base fixture_tape_base K 256
        c' (lp_nstate X head') /\
      lp_run_safe k (lp_loop_init c K (S n) head) fixture_prog_full.
Proof.
  intros c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc Hlt Hok.
  apply (body_iters_run_bounded_rep (lp_loop_init c K (S n) head) c K n head
    Hlt).
  - apply lp_loop_init_loopframe; assumption.
  - exact Hok.
Qed.

Print Assumptions lp_loop_init_run_bounded_rep.

(** ** Reading and scanning from a bounded representation *)

Lemma nstate_window_rep_bounded_read :
  forall table_base base K W c ns,
    nstate_window_rep_bounded table_base base K W c ns ->
    n_mem ns (base + n_head ns) = a_tape c (a_head c).
Proof.
  intros table_base base K W c ns Hrep.
  destruct Hrep as [Hs [Hh [Hpos [Hb [_ [_ [Hwin _]]]]]]].
  assert (Hb' : Z.to_nat (a_head c + Z.of_nat K) < W)
    by (rewrite <- Hh; exact Hb).
  rewrite Hh.
  replace (base + Z.to_nat (a_head c + Z.of_nat K))
    with (win_addr base K (a_head c)) by reflexivity.
  apply Hwin; assumption.
Qed.

Lemma bounded_rep_scan_agrees :
  forall table_base base K W c ns rows,
    nstate_window_rep_bounded table_base base K W c ns ->
    scan_index_from 0 (n_state ns) (n_mem ns (base + n_head ns)) rows =
    scan_index_from 0 (a_state c) (a_tape c (a_head c)) rows.
Proof.
  intros table_base base K W c ns rows Hrep.
  pose proof (nstate_window_rep_bounded_read
    table_base base K W c ns Hrep) as Hread.
  destruct Hrep as [Hs _].
  rewrite Hs, Hread. reflexivity.
Qed.

(** ** Full versus bounded representations *)

Lemma nstate_window_rep_bounded_of_full :
  forall table_base base K W c ns,
    nstate_window_rep table_base base K c ns ->
    n_head ns < W ->
    nstate_window_rep_bounded table_base base K W c ns.
Proof.
  intros table_base base K W c ns Hrep Hb.
  destruct Hrep as [Hs [Hh [Hpos [Hnh [Hhcell [Hwin Htab]]]]]].
  unfold nstate_window_rep_bounded.
  split; [exact Hs|]. split; [exact Hh|].
  split; [exact Hpos|]. split; [exact Hb|].
  split; [exact Hnh|]. split; [exact Hhcell|].
  split.
  - intros z Hz _. apply Hwin. exact Hz.
  - exact Htab.
Qed.

Lemma nstate_window_rep_of_bounded_coverage :
  forall table_base base K W c ns,
    nstate_window_rep_bounded table_base base K W c ns ->
    (forall z : Z, (0 <= z + Z.of_nat K)%Z ->
       Z.to_nat (z + Z.of_nat K) < W) ->
    nstate_window_rep table_base base K c ns.
Proof.
  intros table_base base K W c ns Hrep Hcov.
  destruct Hrep as [Hs [Hh [Hpos [_ [Hnh [Hhcell [Hwin Htab]]]]]]].
  unfold nstate_window_rep.
  split; [exact Hs|]. split; [exact Hh|].
  split; [exact Hpos|]. split; [exact Hnh|].
  split; [exact Hhcell|]. split.
  - intros z Hz. apply Hwin; [exact Hz|apply Hcov; exact Hz].
  - exact Htab.
Qed.

(** ** The halted native step preserves the bounded representation *)

Lemma nstep_halted_bounded_rep :
  forall table_base base K W c ns,
    nstate_window_rep_bounded table_base base K W c ns ->
    a_halted c = true ->
    nstate_window_rep_bounded table_base base K W c
      (nstep nan16_rows table_base base ns).
Proof.
  intros table_base base K W c ns Hrep Hhalt.
  assert (Hnh1 : n_halt ns = 1).
  { destruct Hrep as [_ [_ [_ [_ [Hnh _]]]]].
    rewrite Hnh, Hhalt. reflexivity. }
  assert (Hstep : nstep nan16_rows table_base base ns = ns).
  { unfold nstep. rewrite Hnh1. reflexivity. }
  rewrite Hstep. exact Hrep.
Qed.

Lemma address_step_halted_bounded :
  forall lookup c, a_halted c = true ->
    address_step_with lookup c = c.
Proof.
  intros lookup c Hhalt. unfold address_step_with. rewrite Hhalt. reflexivity.
Qed.

Print Assumptions nstate_window_rep_bounded_read.
Print Assumptions bounded_rep_scan_agrees.
Print Assumptions nstate_window_rep_bounded_of_full.
Print Assumptions nstate_window_rep_of_bounded_coverage.
Print Assumptions nstep_halted_bounded_rep.

Lemma address_step_indexed_none :
  forall c, a_halted c = false ->
    find_entry (a_state c) (a_tape c (a_head c)) = None ->
    address_step_indexed c = address_halt c.
Proof.
  intros c Hhalt Hfind.
  unfold address_step_indexed, address_step_with.
  rewrite Hhalt, Hfind. reflexivity.
Qed.

(** ** The active lookup-miss branch at the fixture layout *)

Theorem nstep_none_bounded_rep :
  forall K W c ns,
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K W c ns ->
    a_halted c = false ->
    scan_index_from 0 (a_state c) (a_tape c (a_head c)) nan16_rows = None ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K W
      (address_halt c)
      (nstep nan16_rows fixture_table_base fixture_tape_base ns).
Proof.
  intros K W c ns Hrep Hhalt HsrcNone.
  destruct Hrep as [Hs [Hh [Hpos [Hb [Hnh [Hhcell [Hwin Htab]]]]]]].
  assert (Hnh0 : n_halt ns = 0) by (rewrite Hnh, Hhalt; reflexivity).
  assert (HscanNs : scan_index_from 0 (n_state ns)
      (n_mem ns (fixture_tape_base + n_head ns)) nan16_rows = None).
  { rewrite (bounded_rep_scan_agrees fixture_table_base fixture_tape_base
      K W c ns nan16_rows
      (conj Hs (conj Hh (conj Hpos (conj Hb (conj Hnh
        (conj Hhcell (conj Hwin Htab)))))))).
    exact HsrcNone. }
  rewrite (nstep_active_none nan16_rows fixture_table_base fixture_tape_base
    ns Hnh0 HscanNs).
  unfold nstate_window_rep_bounded. cbn [n_state n_head n_halt n_mem].
  unfold address_halt. cbn [a_state a_head a_tape a_halted].
  split; [exact Hs|]. split; [exact Hh|].
  split; [exact Hpos|]. split; [exact Hb|].
  split; [reflexivity|].
  split.
  - rewrite set_mem_same. reflexivity.
  - split.
    + intros z Hz HW.
      rewrite (set_mem_neq (n_mem ns) action_halt_addr 1
        (win_addr fixture_tape_base K z)).
      * apply Hwin; assumption.
      * intro Heq.
        pose proof (win_addr_ge_base fixture_tape_base K z) as Hge.
        unfold fixture_tape_base, action_halt_addr in *. lia.
    + apply (table_mem_at_set_mem_outside fixture_table_base nan16_rows
        (n_mem ns) action_halt_addr 1 Htab).
      intros i f Hi Hf.
      apply (table_cell_outside_span fixture_table_base nan16_rows
        action_halt_addr i f nan16_rows_nth_len_le Hi Hf).
      left. unfold fixture_table_base, action_halt_addr. lia.
Qed.

Print Assumptions nstep_none_bounded_rep.

(** ** The active lookup-hit bounded native step at the fixture layout *)

Theorem nstep_hit_bounded_rep :
  forall K W c ns,
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K W c ns ->
    a_halted c = false ->
    (0 < a_head c + Z.of_nat K)%Z ->
    (exists j row, scan_index_from 0 (a_state c) (a_tape c (a_head c))
       nan16_rows = Some (j, row)) ->
    (forall e j,
       scan_index_from 0 (a_state c) (a_tape c (a_head c)) nan16_rows =
         Some (j, nan16_row e) ->
       Z.to_nat (a_head c + e_move e + Z.of_nat K) < W) ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K W
      (address_step_scanned c)
      (nstep nan16_rows fixture_table_base fixture_tape_base ns).
Proof.
  intros K W c ns Hrep Hhalt Hslack HscanEx HnewW.
  destruct HscanEx as [j [row HscanSrc]].
  destruct (scan_index_nan16_rows_some (a_state c) (a_tape c (a_head c))
    j row HscanSrc) as [e [Hlu Hrow]].
  subst row.
  destruct Hrep as [Hs [Hh [Hpos [Hb [Hnh [Hhcell [Hwin Htab]]]]]]].
  assert (Hnh0 : n_halt ns = 0) by (rewrite Hnh, Hhalt; reflexivity).
  assert (Hscan : scan_index_from 0 (n_state ns)
      (n_mem ns (fixture_tape_base + n_head ns)) nan16_rows =
    scan_index_from 0 (a_state c) (a_tape c (a_head c)) nan16_rows).
  { apply (bounded_rep_scan_agrees fixture_table_base fixture_tape_base
      K W c ns nan16_rows).
    unfold nstate_window_rep_bounded.
    split; [exact Hs|]. split; [exact Hh|].
    split; [exact Hpos|]. split; [exact Hb|].
    split; [exact Hnh|]. split; [exact Hhcell|].
    split; [exact Hwin|exact Htab]. }
  assert (Escan : scan_table (a_state c) (a_tape c (a_head c)) = Some e).
  { rewrite <- (nan16_lookup_agrees_all (a_state c) (a_tape c (a_head c))).
    exact Hlu. }
  unfold address_step_scanned, address_step_with.
  rewrite Hhalt, Escan. cbn beta iota zeta.
  assert (Hidx_n : scan_index_from 0 (n_state ns)
      (n_mem ns (fixture_tape_base + n_head ns)) nan16_rows =
    Some (j, nan16_row e)).
  { rewrite Hscan. exact HscanSrc. }
  rewrite (nstep_active_hit nan16_rows fixture_table_base fixture_tape_base
    ns j (nan16_row e) Hnh0 Hidx_n).
  replace (fixture_tape_base + n_head ns)
    with (win_addr fixture_tape_base K (a_head c))
    by (rewrite Hh; reflexivity).
  pose proof (win_addr_ge_base fixture_tape_base K (a_head c)) as Htape_ge.
  assert (Hdis_head : win_addr fixture_tape_base K (a_head c) <>
      action_head_addr).
  { unfold fixture_tape_base, action_head_addr in *. lia. }
  assert (Hdis_state : win_addr fixture_tape_base K (a_head c) <>
      action_state_addr).
  { unfold fixture_tape_base, action_state_addr in *. lia. }
  assert (Hdis_halt : win_addr fixture_tape_base K (a_head c) <>
      action_halt_addr).
  { unfold fixture_tape_base, action_halt_addr in *. lia. }
  destruct (nan16_lookup_some_move_range (a_state c)
    (a_tape c (a_head c)) e Hlu) as [Hlo Hhi].
  assert (Hhithead : n_head (hit_nstate fixture_table_base
      (win_addr fixture_tape_base K (a_head c)) (n_head ns)
      (n_mem ns) (nan16_row e)) =
      Z.to_nat (a_head c + e_move e + Z.of_nat K)).
  { transitivity (action_new_head (n_head ns)
      (nth 3 (nan16_row e) 1)).
    - apply hit_nstate_head.
    - rewrite Hh, nan16_row_move_one. symmetry.
      apply (action_new_head_win (a_head c) K
        (Z.to_nat (a_head c + Z.of_nat K)) (e_move e)).
      + exact Hslack.
      + exact Hlo.
      + exact Hhi.
      + reflexivity. }
  assert (HnewBound : Z.to_nat (a_head c + e_move e + Z.of_nat K) < W)
    by (apply (HnewW e j HscanSrc)).
  unfold nstate_window_rep_bounded.
  split.
  - transitivity (nth 4 (nan16_row e) 1).
    + apply hit_nstate_state_cell; assumption.
    + rewrite nan16_row_to_one. reflexivity.
  - split.
    + exact Hhithead.
    + split.
      * cbn. lia.
      * split.
        -- rewrite Hhithead. exact HnewBound.
        -- split.
           ++ transitivity
                (if Nat.eqb (nth 5 (nan16_row e) 1) 0
                 then n_mem ns action_halt_addr else 1).
              { apply hit_nstate_halt_cell; assumption. }
              rewrite nan16_row_halt_one.
              assert (Hhcell0 : n_mem ns action_halt_addr = 0)
                by (rewrite Hhcell, Hhalt; reflexivity).
              rewrite Hhcell0.
              destruct (e_halt e); cbn; reflexivity.
           ++ split.
              { rewrite hit_nstate_mem.
                rewrite (action_run_halt_cell fixture_table_base
                  (win_addr fixture_tape_base K (a_head c)) (n_head ns)
                  (n_mem ns) (nan16_row e)
                  Hdis_head Hdis_state Hdis_halt).
                rewrite nan16_row_halt_one.
                assert (Hhcell0 : n_mem ns action_halt_addr = 0)
                  by (rewrite Hhcell, Hhalt; reflexivity).
                rewrite Hhcell0.
                destruct (e_halt e); cbn; reflexivity. }
              split.
              { intros z Hz HW.
                rewrite hit_nstate_mem.
                destruct (Z.eqb z (a_head c)) eqn:Ez.
                - apply Z.eqb_eq in Ez. subst z.
                  rewrite (action_run_tape fixture_table_base
                    (win_addr fixture_tape_base K (a_head c)) (n_head ns)
                    (n_mem ns) (nan16_row e)
                    Hdis_head Hdis_state Hdis_halt).
                  rewrite nan16_row_write.
                  cbn.
                  symmetry. apply write_at_head.
                - apply Z.eqb_neq in Ez.
                  assert (Hne_addr :
                    win_addr fixture_tape_base K z <>
                    win_addr fixture_tape_base K (a_head c)).
                  { intro Heq.
                    assert (Hhn : (0 <= a_head c + Z.of_nat K)%Z) by lia.
                    exact (Ez (win_addr_inj fixture_tape_base K z
                      (a_head c) Hz Hhn Heq)). }
                  assert (Hne_head :
                    win_addr fixture_tape_base K z <> action_head_addr).
                  { intro Heq.
                    pose proof (win_addr_ge_base fixture_tape_base K z).
                    unfold fixture_tape_base, action_head_addr in *. lia. }
                  assert (Hne_state :
                    win_addr fixture_tape_base K z <> action_state_addr).
                  { intro Heq.
                    pose proof (win_addr_ge_base fixture_tape_base K z).
                    unfold fixture_tape_base, action_state_addr in *. lia. }
                  assert (Hne_halt :
                    win_addr fixture_tape_base K z <> action_halt_addr).
                  { intro Heq.
                    pose proof (win_addr_ge_base fixture_tape_base K z).
                    unfold fixture_tape_base, action_halt_addr in *. lia. }
                  rewrite (action_run_frame fixture_table_base
                    (win_addr fixture_tape_base K (a_head c)) (n_head ns)
                    (n_mem ns) (nan16_row e) (win_addr fixture_tape_base K z)
                    Hne_addr Hne_head Hne_state Hne_halt).
                  rewrite (Hwin z Hz HW).
                  cbn.
                  symmetry. apply write_at_frame. exact Ez. }
              { rewrite hit_nstate_mem.
                apply (table_mem_at_action_run fixture_table_base nan16_rows
                  (n_mem ns) fixture_table_base
                  (win_addr fixture_tape_base K (a_head c))
                  (n_head ns) (nan16_row e) Htab).
                - intros i f Hi Hf.
                  apply (table_cell_outside_span fixture_table_base nan16_rows
                    (win_addr fixture_tape_base K (a_head c)) i f
                    nan16_rows_nth_len_le Hi Hf).
                  right.
                  pose proof (win_addr_ge_base fixture_tape_base K
                    (a_head c)) as Hge.
                  rewrite nan16_rows_length.
                  unfold fixture_table_base, fixture_tape_base in *. lia.
                - intros i f Hi Hf.
                  apply (table_cell_outside_span fixture_table_base nan16_rows
                    action_head_addr i f nan16_rows_nth_len_le Hi Hf).
                  left. unfold fixture_table_base, action_head_addr. lia.
                - intros i f Hi Hf.
                  apply (table_cell_outside_span fixture_table_base nan16_rows
                    action_state_addr i f nan16_rows_nth_len_le Hi Hf).
                  left. unfold fixture_table_base, action_state_addr. lia.
                - intros i f Hi Hf.
                  apply (table_cell_outside_span fixture_table_base nan16_rows
                    action_halt_addr i f nan16_rows_nth_len_le Hi Hf).
                  left. unfold fixture_table_base, action_halt_addr. lia. }
Qed.

Print Assumptions nstep_hit_bounded_rep.

(** ** One bounded native step, indexed form *)

Theorem nstep_bounded_rep_indexed :
  forall K W c ns,
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K W c ns ->
    (0 < a_head c + Z.of_nat K)%Z ->
    (forall e j,
       scan_index_from 0 (a_state c) (a_tape c (a_head c)) nan16_rows =
         Some (j, nan16_row e) ->
       Z.to_nat (a_head c + e_move e + Z.of_nat K) < W) ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K W
      (address_step_indexed c)
      (nstep fixture_table fixture_table_base fixture_tape_base ns).
Proof.
  intros K W c ns Hrep Hslack HnewW.
  rewrite fixture_table_eq_nan16_rows.
  rewrite address_step_refines.
  destruct (a_halted c) eqn:Eh.
  - assert (Hsc : address_step_scanned c = c).
    { unfold address_step_scanned, address_step_with. rewrite Eh. reflexivity. }
    rewrite Hsc.
    exact (nstep_halted_bounded_rep fixture_table_base fixture_tape_base
      K W c ns Hrep Eh).
  - destruct (scan_index_from 0 (a_state c) (a_tape c (a_head c))
      nan16_rows) as [[j row]|] eqn:E.
    + apply (nstep_hit_bounded_rep K W c ns Hrep Eh Hslack).
      * exists j, row. exact E.
      * intros e' j' Hij. rewrite E in Hij. exact (HnewW e' j' Hij).
    + assert (Escan : scan_table (a_state c) (a_tape c (a_head c)) = None).
      { rewrite <- (nan16_lookup_agrees_all (a_state c)
          (a_tape c (a_head c))).
        apply scan_index_nan16_rows_none. exact E. }
      assert (Hsc : address_step_scanned c = address_halt c).
      { unfold address_step_scanned, address_step_with.
        rewrite Eh, Escan. reflexivity. }
      rewrite Hsc.
      exact (nstep_none_bounded_rep K W c ns Hrep Eh E).
Qed.

Print Assumptions nstep_bounded_rep_indexed.

(** ** Iterating the bounded step over a native run *)

Theorem bounded_addr_run_rep :
  forall t K W c ns,
    (forall i, i < t ->
      (0 < a_head (address_run i address_step_indexed c) +
           Z.of_nat K)%Z) ->
    (forall i, i < t -> forall e j,
       scan_index_from 0
         (a_state (address_run i address_step_indexed c))
         (a_tape (address_run i address_step_indexed c)
           (a_head (address_run i address_step_indexed c))) nan16_rows =
         Some (j, nan16_row e) ->
       Z.to_nat (a_head (address_run i address_step_indexed c) +
         e_move e + Z.of_nat K) < W) ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K W c ns ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K W
      (address_run t address_step_indexed c)
      (nrun t fixture_table fixture_table_base fixture_tape_base ns).
Proof.
  induction t as [|t IH]; intros K W c ns Hwin Hnew Hrep.
  - cbn [nrun address_run]. exact Hrep.
  - cbn [nrun]. cbn [address_run].
    destruct (a_halted c) eqn:Eh.
    + assert (Hnh : n_halt ns <> 0).
      { destruct Hrep as [_ [_ [_ [_ [Hnh _]]]]].
        rewrite Hnh, Eh. discriminate. }
      cbn [address_run].
      rewrite (nstep_halted fixture_table fixture_table_base
        fixture_tape_base ns Hnh).
      pose proof (IH K W c ns) as HIH.
      rewrite (address_run_halted t address_step_indexed c Eh) in HIH.
      apply HIH.
      * intros i Hi. assert (HSi : S i < S t) by lia.
        specialize (Hwin (S i) HSi).
        cbn [address_run] in Hwin. rewrite Eh in Hwin.
        rewrite (address_run_halted i address_step_indexed c Eh).
        exact Hwin.
      * intros i Hi e j Hij. assert (HSi : S i < S t) by lia.
        specialize (Hnew (S i) HSi e j).
        cbn [address_run] in Hnew. rewrite Eh in Hnew.
        rewrite (address_run_halted i address_step_indexed c Eh).
        rewrite (address_run_halted i address_step_indexed c Eh) in Hij.
        apply Hnew. exact Hij.
      * exact Hrep.
    + assert (Hguard : (0 < a_head c + Z.of_nat K)%Z).
      { assert (H0 : 0 < S t) by lia.
        pose proof (Hwin 0 H0) as Hg.
        cbn [address_run] in Hg. exact Hg. }
      assert (Hnew0 : forall e j,
          scan_index_from 0 (a_state c) (a_tape c (a_head c)) nan16_rows =
            Some (j, nan16_row e) ->
          Z.to_nat (a_head c + e_move e + Z.of_nat K) < W).
      { intros e j Hij. assert (H0 : 0 < S t) by lia.
        pose proof (Hnew 0 H0 e j) as Hn.
        cbn [address_run] in Hn. apply Hn. exact Hij. }
      pose proof (nstep_bounded_rep_indexed K W c ns Hrep Hguard Hnew0)
        as Hstep.
      apply (IH K W (address_step_indexed c)
        (nstep fixture_table fixture_table_base fixture_tape_base ns)).
      * intros i Hi. assert (HSi : S i < S t) by lia.
        specialize (Hwin (S i) HSi).
        cbn [address_run] in Hwin. rewrite Eh in Hwin. exact Hwin.
      * intros i Hi e j Hij. assert (HSi : S i < S t) by lia.
        specialize (Hnew (S i) HSi e j).
        cbn [address_run] in Hnew. rewrite Eh in Hnew. apply Hnew. exact Hij.
      * exact Hstep.
Qed.

Print Assumptions bounded_addr_run_rep.

(** ** Native run from the literal initial frame *)

Theorem lp_loop_init_native_run_rep :
  forall c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < 256 ->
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
         e_move e + Z.of_nat K) < 256) ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K 256
      (address_run n address_step_indexed c)
      (nrun n fixture_table fixture_table_base fixture_tape_base
        (lp_nstate (lp_loop_init c K (S n) head) head)).
Proof.
  intros c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc Hwin Hnew.
  apply (bounded_addr_run_rep n K 256 c
    (lp_nstate (lp_loop_init c K (S n) head) head) Hwin Hnew).
  apply (loopframe_nstate_rep_bounded (lp_loop_init c K (S n) head) c K
    (S n) head 256 ltac:(lia) ltac:(lia)).
  apply lp_loop_init_loopframe; assumption.
Qed.

Print Assumptions lp_loop_init_native_run_rep.

(** ** Head bounds along an [ok_run] certificate *)

Lemma ok_run_run_bounds :
  forall n c K head,
    a_state c < 23 ->
    (forall z, a_tape c z < 8) ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < 256 ->
    ok_run n c K = true ->
    forall i, i <= n ->
      0 < head_of (address_run i address_step_indexed c) K /\
      head_of (address_run i address_step_indexed c) K + 1 < 256 /\
      (i < n ->
        a_halted (address_run i address_step_indexed c) = false /\
        a_state (address_run i address_step_indexed c) < 23 /\
        (forall z, a_tape (address_run i address_step_indexed c) z < 8)).
Proof.
  induction n as [|n IH]; intros c K head Hst Hsym Hhalt Hhead Hpos Hsucc Hok i Hi.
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
    + destruct (ok_run_succ n c K Hok)
        as [e [Hfind [HhaltE [Hheadok Hok']]]].
      assert (Hin : In e minsky_entries).
      { eapply fixture_entry_in.
        - exact Hst.
        - apply Hsym.
        - exact Hfind. }
      assert (Hnewhead : head_of (address_step_with find_entry c) K =
          BodyNewHead (e_move e) head).
      { apply (head_of_step c K head e Hhalt Hfind Hhead Hin Hpos). }
      destruct (head_ok_true _ _ Hheadok) as [Hb0 Hb1].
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
      destruct (IH (address_step_with find_entry c) K
        (BodyNewHead (e_move e) head)
        HStateStep HSymStep HHaltStep HheadStep Hb0 Hb1 Hok' i' ltac:(lia))
        as [B1 [B2 B3]].
      split; [exact B1|]. split; [exact B2|].
      intros Hlt. apply B3. lia.
Qed.

Print Assumptions ok_run_run_bounds.

Lemma address_run_succ_step :
  forall i c,
    address_run (S i) address_step_indexed c =
    address_step_indexed (address_run i address_step_indexed c).
Proof.
  induction i as [|i IH]; intro c.
  - cbn [address_run]. destruct (a_halted c) eqn:E.
    + unfold address_step_indexed.
      rewrite (address_step_halted_bounded find_entry c E). reflexivity.
    + reflexivity.
  - destruct (a_halted c) eqn:E.
    + assert (Hlhs : address_run (S (S i)) address_step_indexed c = c)
        by (cbn [address_run]; rewrite E; reflexivity).
      assert (Hruni : address_run (S i) address_step_indexed c = c)
        by (cbn [address_run]; rewrite E; reflexivity).
      rewrite Hlhs, Hruni.
      unfold address_step_indexed.
      rewrite (address_step_halted_bounded find_entry c E). reflexivity.
    + assert (Hlhs : address_run (S (S i)) address_step_indexed c =
          address_run (S i) address_step_indexed (address_step_indexed c))
        by (cbn [address_run]; rewrite E; reflexivity).
      assert (Hrun : address_run (S i) address_step_indexed c =
          address_run i address_step_indexed (address_step_indexed c))
        by (cbn [address_run]; rewrite E; reflexivity).
      rewrite Hlhs, Hrun. apply IH.
Qed.

(** ** Discharging the bounded-run hypotheses from [ok_run] *)

Lemma ok_run_head_slack :
  forall n c K head,
    a_state c < 23 ->
    (forall z, a_tape c z < 8) ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < 256 ->
    ok_run n c K = true ->
    forall i, i < n ->
      (0 < a_head (address_run i address_step_indexed c) +
           Z.of_nat K)%Z.
Proof.
  intros n c K head Hst Hsym Hhalt Hhead Hpos Hsucc Hok i Hi.
  destruct (ok_run_run_bounds n c K head Hst Hsym Hhalt Hhead Hpos Hsucc
    Hok i ltac:(lia)) as [B1 _].
  unfold head_of in B1. lia.
Qed.

Lemma ok_run_new_head_bound :
  forall n c K head,
    a_state c < 23 ->
    (forall z, a_tape c z < 8) ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < 256 ->
    ok_run n c K = true ->
    forall i, i < n -> forall e j,
      scan_index_from 0
        (a_state (address_run i address_step_indexed c))
        (a_tape (address_run i address_step_indexed c)
          (a_head (address_run i address_step_indexed c))) nan16_rows =
        Some (j, nan16_row e) ->
      Z.to_nat (a_head (address_run i address_step_indexed c) +
        e_move e + Z.of_nat K) < 256.
Proof.
  intros n c K head Hst Hsym Hhalt Hhead Hpos Hsucc Hok i Hi e j Hscan.
  set (ci := address_run i address_step_indexed c).
  destruct (ok_run_run_bounds n c K head Hst Hsym Hhalt Hhead Hpos Hsucc
    Hok i ltac:(lia)) as [Bi1 [Bi2 Bi3]].
  destruct (Bi3 Hi) as [Hhalt_i [Hstate_i Hsym_i]].
  destruct (ok_run_run_bounds n c K head Hst Hsym Hhalt Hhead Hpos Hsucc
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

Print Assumptions ok_run_head_slack.
Print Assumptions ok_run_new_head_bound.

Theorem lp_loop_init_native_run_rep_ok :
  forall c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < 256 ->
    ok_run n c K = true ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K 256
      (address_run n address_step_indexed c)
      (nrun n fixture_table fixture_table_base fixture_tape_base
        (lp_nstate (lp_loop_init c K (S n) head) head)).
Proof.
  intros c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc Hok.
  apply (lp_loop_init_native_run_rep c K n head Hst Hhalt Hhead Hlt8
    Hpos Hsucc).
  - intros i Hi.
    exact (ok_run_head_slack n c K head Hst Hlt8 Hhalt Hhead Hpos Hsucc
      Hok i Hi).
  - intros i Hi e j Hij.
    exact (ok_run_new_head_bound n c K head Hst Hlt8 Hhalt Hhead Hpos
      Hsucc Hok i Hi e j Hij).
Qed.

Print Assumptions lp_loop_init_native_run_rep_ok.

(** ** The concrete fixture instance *)

Theorem initial_native_run100_rep :
  nstate_window_rep_bounded fixture_table_base fixture_tape_base 128 256
    (address_run 100 address_step_indexed initial_address_config)
    (nrun 100 fixture_table fixture_table_base fixture_tape_base
      (lp_nstate (lp_loop_init initial_address_config 128 101 166) 166)).
Proof.
  apply (lp_loop_init_native_run_rep_ok initial_address_config 128 100 166).
  - change (5 < 23)%nat. lia.
  - reflexivity.
  - exact initial_head_eq.
  - exact initial_tape_lt8.
  - lia.
  - lia.
  - exact ok_run_100_initial.
Qed.

Theorem initial_native_run100_fields :
  n_state (nrun 100 fixture_table fixture_table_base fixture_tape_base
      (lp_nstate (lp_loop_init initial_address_config 128 101 166) 166)) = 2 /\
  n_head (nrun 100 fixture_table fixture_table_base fixture_tape_base
      (lp_nstate (lp_loop_init initial_address_config 128 101 166) 166)) = 166 /\
  n_halt (nrun 100 fixture_table fixture_table_base fixture_tape_base
      (lp_nstate (lp_loop_init initial_address_config 128 101 166) 166)) = 0.
Proof.
  pose proof initial_native_run100_rep as Hrep.
  destruct Hrep as [Hs [Hh [_ [_ [Hnh _]]]]].
  rewrite initial_final_state in Hs.
  rewrite initial_final_head in Hh.
  rewrite initial_final_halted in Hnh.
  split; [exact Hs|]. split; [exact Hh|exact Hnh].
Qed.

Print Assumptions initial_native_run100_rep.
Print Assumptions initial_native_run100_fields.

(** ** Bounds for the embedded native configuration *)

Lemma source_bit_lt8 : forall b : bool, source_bit b < 8.
Proof. intro b. destruct b; unfold source_bit; lia. Qed.

Lemma cfg_ml_state : forall q L R, c_state (cfg_ml q L R) = q.
Proof. intros q L R. destruct L; reflexivity. Qed.

Lemma cfg_ml_halted : forall q L R, c_halted (cfg_ml q L R) = false.
Proof. intros q L R. destruct L; reflexivity. Qed.

Lemma cfg_ml_left_lt8 :
  forall q L R x,
    (forall y, In y L -> y < 8) ->
    (forall y, In y R -> y < 8) ->
    In x (t_left (c_tape (cfg_ml q L R))) -> x < 8.
Proof.
  intros q L R x HL HR Hx. destruct L as [|l0 L'].
  - cbn [cfg_ml entry_config c_tape t_left] in Hx. contradiction.
  - cbn [cfg_ml entry_config c_tape t_left] in Hx.
    simpl in Hx. apply HL. apply in_cons. exact Hx.
Qed.

Lemma cfg_ml_right_lt8 :
  forall q L R x,
    (forall y, In y L -> y < 8) ->
    (forall y, In y R -> y < 8) ->
    In x (t_right (c_tape (cfg_ml q L R))) -> x < 8.
Proof.
  intros q L R x HL HR Hx. destruct L as [|l0 L'].
  - cbn [cfg_ml entry_config c_tape t_right] in Hx.
    simpl in Hx. destruct Hx as [-> | Hx].
    + lia.
    + apply HR. exact Hx.
  - cbn [cfg_ml entry_config c_tape t_right] in Hx.
    simpl in Hx. destruct Hx as [-> | Hx].
    + apply HL. left. reflexivity.
    + apply HR. exact Hx.
Qed.

Lemma book_raw_desc_lt8 :
  forall rows x, In x (book_raw_desc rows) -> x < 8.
Proof.
  induction rows as [|r rest IH]; intros x Hx.
  - cbn [book_raw_desc] in Hx. contradiction.
  - cbn [book_raw_desc] in Hx.
    apply in_app_or in Hx. destruct Hx as [Hx | Hx].
    + unfold book_raw_row in Hx.
      apply in_app_or in Hx. destruct Hx as [Hx | Hx].
      * apply in_map_iff in Hx. destruct Hx as [b [Hb _]].
        rewrite <- Hb. apply source_bit_lt8.
      * apply in_app_or in Hx. destruct Hx as [Hx | Hx].
        -- apply in_map_iff in Hx. destruct Hx as [b [Hb _]].
           rewrite <- Hb. apply source_bit_lt8.
        -- simpl in Hx. destruct Hx as [Heq | []]. rewrite <- Heq. apply source_bit_lt8.
    + destruct rest as [|r2 rest'].
      * cbn in Hx. contradiction.
      * cbn in Hx. simpl in Hx.
        destruct Hx as [-> | Hx].
        -- lia.
        -- apply IH. exact Hx.
Qed.

Lemma raw_ptape_lt8 :
  forall c lo x, In x (raw_ptape c lo) -> x < 8.
Proof.
  intros c lo x Hx. unfold raw_ptape in Hx.
  apply in_map_iff in Hx. destruct Hx as [k [Hk _]].
  rewrite <- Hk. apply source_bit_lt8.
Qed.

Lemma raw_ptape_prefix_lt8 :
  forall c lo x, In x (raw_ptape_prefix c lo) -> x < 8.
Proof.
  intros c lo x Hx. unfold raw_ptape_prefix in Hx.
  destruct (rev (raw_ptape c lo)) as [|h rest] eqn:E.
  - cbn in Hx. contradiction.
  - cbn in Hx. apply in_rev in Hx.
    assert (Hin : In x (h :: rest)) by (apply in_cons; exact Hx).
    rewrite <- E in Hin. apply in_rev in Hin.
    exact (raw_ptape_lt8 c lo x Hin).
Qed.

Lemma nth_lt8_of_forall_elements :
  forall (l : list nat) (d n : nat),
    d < 8 ->
    (forall x, In x l -> x < 8) ->
    nth n l d < 8.
Proof.
  intros l. induction l as [|a l IH]; intros d n Hd H.
  - destruct n; cbn; exact Hd.
  - destruct n as [|n].
    + cbn. apply H. left. reflexivity.
    + cbn. apply IH.
      * exact Hd.
      * intros x Hx. apply H. right. exact Hx.
Qed.

Lemma lic_native_init_tape_lt8 :
  forall rows c0 Kw,
    lic_halted c0 = false ->
    forall z, a_tape (embed_config (lic_native_init rows c0 Kw) 0) z < 8.
Proof.
  intros rows c0 Kw Hhalt z.
  unfold embed_config. cbn [a_tape].
  assert (Hcfg : (forall y, In y
      (t_left (c_tape (lic_native_init rows c0 Kw))) -> y < 8) /\
      (forall y, In y (t_right (c_tape (lic_native_init rows c0 Kw))) ->
       y < 8)).
  { unfold lic_native_init. rewrite Hhalt.
    unfold lic_q5_encode, book_q5_raw.
    set (lc := lic_lift_cfg c0).
    set (lo := (lic_head c0 - Z.of_nat Kw - 2)%Z).
    set (L0 := app (rev (app (raw_buf lc)
      (app [5] (map source_bit (lic_state lc)))))
      (6 :: source_bit (raw_last lc lo) :: rev (raw_ptape_prefix lc lo))).
    set (R0 := match_mark (lic_tape lc (lic_head lc)) :: 4 ::
      app (book_raw_desc (lic_book_rows (lic_lift_rows rows))) [5]).
    assert (HL : forall y, In y L0 -> y < 8).
    { intros y Hy. unfold L0 in Hy.
      apply in_app_or in Hy. destruct Hy as [Hy | Hy].
      - apply in_rev in Hy.
        apply in_app_or in Hy. destruct Hy as [Hy | Hy].
        + unfold raw_buf in Hy. apply in_map_iff in Hy.
          destruct Hy as [k [Hk _]]. rewrite <- Hk. apply source_bit_lt8.
        + apply in_app_or in Hy. destruct Hy as [Hy | Hy].
          * simpl in Hy. destruct Hy as [Heq | []].
            rewrite <- Heq. lia.
          * apply in_map_iff in Hy. destruct Hy as [b [Hb _]].
            rewrite <- Hb. apply source_bit_lt8.
      - simpl in Hy. destruct Hy as [-> | [Hy | Hy]].
        + lia.
        + rewrite <- Hy. apply source_bit_lt8.
        + apply in_rev in Hy. exact (raw_ptape_prefix_lt8 lc lo y Hy). }
    assert (HR : forall y, In y R0 -> y < 8).
    { intros y Hy. unfold R0 in Hy.
      simpl in Hy. destruct Hy as [Heq | [Heq | Hy]].
      - rewrite <- Heq. destruct (lic_tape c0 (lic_head c0));
          unfold match_mark; lia.
      - rewrite <- Heq. lia.
      - apply in_app_or in Hy. destruct Hy as [Hy | Hy].
        + exact (book_raw_desc_lt8 _ y Hy).
        + simpl in Hy. destruct Hy as [Heq | []]. rewrite <- Heq. lia. }
    split.
    - intros y Hy. exact (cfg_ml_left_lt8 5 L0 R0 y HL HR Hy).
    - intros y Hy. exact (cfg_ml_right_lt8 5 L0 R0 y HL HR Hy). }
  unfold embed_tape.
  destruct ((0 <=? z)%Z) eqn:Ez.
  - apply (nth_lt8_of_forall_elements
      (t_right (c_tape (lic_native_init rows c0 Kw))) blank).
    + unfold blank. lia.
    + intros x Hx. destruct Hcfg as [_ Hr]. apply Hr. exact Hx.
  - apply (nth_lt8_of_forall_elements
      (t_left (c_tape (lic_native_init rows c0 Kw))) blank).
    + unfold blank. lia.
    + intros x Hx. destruct Hcfg as [Hl _]. apply Hl. exact Hx.
Qed.

Print Assumptions lic_native_init_tape_lt8.

Theorem lp_loop_init_native_run_rep_embed :
  forall rows c0 Kw n,
    lic_halted c0 = false ->
    0 < Kw -> Kw + 1 < 256 ->
    ok_run n (embed_config (lic_native_init rows c0 Kw) 0) Kw = true ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base Kw 256
      (address_run n address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0))
      (nrun n fixture_table fixture_table_base fixture_tape_base
        (lp_nstate
          (lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
            Kw (S n) Kw) Kw)).
Proof.
  intros rows c0 Kw n Hhalt Hpos Hsucc Hok.
  apply (lp_loop_init_native_run_rep_ok
    (embed_config (lic_native_init rows c0 Kw) 0) Kw n Kw).
  - unfold embed_config. cbn [a_state].
    unfold lic_native_init. rewrite Hhalt.
    unfold lic_q5_encode, book_q5_raw.
    rewrite cfg_ml_state. lia.
  - unfold embed_config. cbn [a_halted].
    unfold lic_native_init. rewrite Hhalt.
    unfold lic_q5_encode, book_q5_raw.
    apply cfg_ml_halted.
  - unfold embed_config. cbn [a_head]. lia.
  - exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt).
  - exact Hpos.
  - exact Hsucc.
  - exact Hok.
Qed.

Print Assumptions lp_loop_init_native_run_rep_embed.

(** ** The VM of a literal loop frame *)

Definition vm_of_lp_loop_init (c : AddressConfig) (K n head : nat) : VM :=
  {| vm_pc := 0;
     vm_reg := fun r => match r with
                       | 2 => head
                       | 13 => 1
                       | _ => 0
                       end;
     vm_mem := fun a => payload_word
       (mem_get (lp_mem (lp_loop_init c K n head)) a);
     vm_zf := false;
     vm_lf := false;
     vm_halted := false;
     vm_link := 0 |}.

Lemma vm_to_nstate_loop_init :
  forall c K n head,
    vm_to_nstate (vm_of_lp_loop_init c K n head) =
    lp_nstate (lp_loop_init c K n head) head.
Proof.
  intros c K n head.
  unfold vm_to_nstate, lp_nstate, vm_of_lp_loop_init.
  cbn [n_state n_head n_halt n_mem vm_mem vm_reg].
  reflexivity.
Qed.

Lemma vm_of_loop_init_entry_ok :
  forall c K n head,
    LoopFrame (lp_loop_init c K n head) c K n head ->
    entry_ok (vm_of_lp_loop_init c K n head)
      fixture_table fixture_table_base fixture_tape_base.
Proof.
  intros c K n head Hfr. unfold entry_ok, vm_of_lp_loop_init.
  cbn [vm_reg vm_mem]. cbv beta.
  split; [reflexivity|]. split.
  - unfold payload_word, action_head_addr.
    rewrite (lf_p101 Hfr). rewrite Nat2N.id. reflexivity.
  - split; [reflexivity|]. split; [reflexivity|]. split.
    + unfold payload_word, tape_base_addr.
      rewrite (lf_p99 Hfr). rewrite Nat2N.id.
      unfold fixture_tape_base, tape_lo. reflexivity.
    + intros i f Hi Hf.
      unfold payload_word.
      change (N.to_nat (word_payload
        (mem_get (lp_mem (lp_loop_init c K n head))
          (fixture_table_base + 8 * i + f))) =
        nth f (nth i fixture_table []) 0).
      assert (Hi184 : i < 184).
      { rewrite fixture_table_length in Hi. exact Hi. }
      assert (Hf8 : f < 8).
      { assert (Hlen8 : Datatypes.length (nth i fixture_table nil) = 8).
        { exact (@proj1 _ _
            (@Forall_nth (list nat) (fun r => Datatypes.length r = 8) fixture_table)
            fixture_table_rows8 i nil Hi). }
        lia. }
      rewrite (lf_table Hfr i Hi184 f Hf8).
      rewrite Nat2N.id. reflexivity.
Qed.

Print Assumptions vm_of_loop_init_entry_ok.

(** ** VM halting from a halted address run *)

Theorem vm_loop_init_halted :
  forall c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < 256 ->
    ok_run n c K = true ->
    a_halted (address_run n address_step_indexed c) = true ->
    nan16_vm_halted
      (vm_run n (vm_of_lp_loop_init c K n head)
        fixture_table fixture_table_base).
Proof.
  intros c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc Hok Hrunhalt.
  assert (Hframe : LoopFrame (lp_loop_init c K n head) c K n head).
  { apply (lp_loop_init_loopframe c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc). }
  assert (Hentry : entry_ok (vm_of_lp_loop_init c K n head)
      fixture_table fixture_table_base fixture_tape_base)
    by (apply vm_of_loop_init_entry_ok; exact Hframe).
  destruct (vm_run_refines_fixture n _ Hentry) as [_ Hrel].
  rewrite vm_to_nstate_loop_init in Hrel.
  destruct Hrel as [_ [_ [Hnhrel _]]].
  assert (HrepInit : nstate_window_rep_bounded fixture_table_base
      fixture_tape_base K 256 c
      (lp_nstate (lp_loop_init c K n head) head))
    by (apply (loopframe_nstate_rep_bounded _ _ _ n head 256 ltac:(lia) (lf_head_bound Hframe) Hframe)).
  assert (HrepB : nstate_window_rep_bounded fixture_table_base
      fixture_tape_base K 256 (address_run n address_step_indexed c)
      (nrun n fixture_table fixture_table_base fixture_tape_base
        (lp_nstate (lp_loop_init c K n head) head))).
  { apply (bounded_addr_run_rep n K 256 c
      (lp_nstate (lp_loop_init c K n head) head)).
    - intros i Hi.
      exact (ok_run_head_slack n c K head Hst Hlt8 Hhalt Hhead Hpos Hsucc
        Hok i Hi).
    - intros i Hi e j Hij.
      exact (ok_run_new_head_bound n c K head Hst Hlt8 Hhalt Hhead Hpos
        Hsucc Hok i Hi e j Hij).
    - exact HrepInit. }
  destruct HrepB as [_ [_ [_ [_ [HnhB _]]]]].
  rewrite Hrunhalt in HnhB.
  unfold nan16_vm_halted.
  change (n_halt (vm_to_nstate
    (vm_run n (vm_of_lp_loop_init c K n head)
      fixture_table fixture_table_base)) <> 0).
  rewrite Hnhrel. rewrite HnhB. discriminate.
Qed.

Print Assumptions vm_loop_init_halted.

Theorem vm_loop_init_halted_embed :
  forall rows c0 Kw n,
    lic_halted c0 = false ->
    0 < Kw -> Kw + 1 < 256 ->
    ok_run n (embed_config (lic_native_init rows c0 Kw) 0) Kw = true ->
    a_halted (address_run n address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true ->
    nan16_vm_halted
      (vm_run n
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw n Kw)
        fixture_table fixture_table_base).
Proof.
  intros rows c0 Kw n Hhalt Hpos Hsucc Hok Hrunhalt.
  apply (vm_loop_init_halted
    (embed_config (lic_native_init rows c0 Kw) 0) Kw n Kw).
  - unfold embed_config. cbn [a_state].
    unfold lic_native_init. rewrite Hhalt.
    unfold lic_q5_encode, book_q5_raw.
    rewrite cfg_ml_state. lia.
  - unfold embed_config. cbn [a_halted].
    unfold lic_native_init. rewrite Hhalt.
    unfold lic_q5_encode, book_q5_raw.
    apply cfg_ml_halted.
  - unfold embed_config. cbn [a_head]. lia.
  - exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt).
  - exact Hpos.
  - exact Hsucc.
  - exact Hok.
  - exact Hrunhalt.
Qed.

Print Assumptions vm_loop_init_halted_embed.

Lemma lp_loop_init_bounded_run_rep :
  forall c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < 256 ->
    ok_run n c K = true ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K 256
      (address_run n address_step_indexed c)
      (nrun n fixture_table fixture_table_base fixture_tape_base
        (lp_nstate (lp_loop_init c K n head) head)).
Proof.
  intros c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc Hok.
  assert (Hframe : LoopFrame (lp_loop_init c K n head) c K n head).
  { apply (lp_loop_init_loopframe c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc). }
  assert (HrepInit : nstate_window_rep_bounded fixture_table_base
      fixture_tape_base K 256 c
      (lp_nstate (lp_loop_init c K n head) head))
    by (apply (loopframe_nstate_rep_bounded _ _ _ n head 256 ltac:(lia) (lf_head_bound Hframe) Hframe)).
  apply (bounded_addr_run_rep n K 256 c
    (lp_nstate (lp_loop_init c K n head) head)).
  - intros i Hi.
    exact (ok_run_head_slack n c K head Hst Hlt8 Hhalt Hhead Hpos Hsucc
      Hok i Hi).
  - intros i Hi e j Hij.
    exact (ok_run_new_head_bound n c K head Hst Hlt8 Hhalt Hhead Hpos
      Hsucc Hok i Hi e j Hij).
  - exact HrepInit.
Qed.

Print Assumptions lp_loop_init_bounded_run_rep.

(** ** The converse: VM halting reflects to the address run *)

Theorem vm_loop_init_address_halted :
  forall c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < 256 ->
    ok_run n c K = true ->
    nan16_vm_halted
      (vm_run n (vm_of_lp_loop_init c K n head)
        fixture_table fixture_table_base) ->
    a_halted (address_run n address_step_indexed c) = true.
Proof.
  intros c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc Hok Hvm.
  assert (Hframe : LoopFrame (lp_loop_init c K n head) c K n head).
  { apply (lp_loop_init_loopframe c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc). }
  assert (Hentry : entry_ok (vm_of_lp_loop_init c K n head)
      fixture_table fixture_table_base fixture_tape_base)
    by (apply vm_of_loop_init_entry_ok; exact Hframe).
  destruct (vm_run_refines_fixture n _ Hentry) as [_ Hrel].
  rewrite vm_to_nstate_loop_init in Hrel.
  destruct Hrel as [_ [_ [Hnhrel _]]].
  assert (HrepB : nstate_window_rep_bounded fixture_table_base
      fixture_tape_base K 256 (address_run n address_step_indexed c)
      (nrun n fixture_table fixture_table_base fixture_tape_base
        (lp_nstate (lp_loop_init c K n head) head)))
    by (exact (lp_loop_init_bounded_run_rep c K n head Hst Hhalt Hhead
      Hlt8 Hpos Hsucc Hok)).
  destruct HrepB as [_ [_ [_ [_ [HnhB _]]]]].
  unfold nan16_vm_halted in Hvm.
  change (n_halt (vm_to_nstate
    (vm_run n (vm_of_lp_loop_init c K n head)
      fixture_table fixture_table_base)) <> 0) in Hvm.
  rewrite Hnhrel in Hvm. rewrite HnhB in Hvm.
  destruct (a_halted (address_run n address_step_indexed c)) eqn:E.
  - reflexivity.
  - exfalso. apply Hvm. reflexivity.
Qed.

Print Assumptions vm_loop_init_address_halted.

Theorem vm_loop_init_halted_iff :
  forall c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < 256 ->
    ok_run n c K = true ->
    (nan16_vm_halted
      (vm_run n (vm_of_lp_loop_init c K n head)
        fixture_table fixture_table_base) <->
     a_halted (address_run n address_step_indexed c) = true).
Proof.
  intros c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc Hok. split.
  - intro Hvm.
    exact (vm_loop_init_address_halted c K n head Hst Hhalt Hhead Hlt8
      Hpos Hsucc Hok Hvm).
  - intro Hrunhalt.
    exact (vm_loop_init_halted c K n head Hst Hhalt Hhead Hlt8
      Hpos Hsucc Hok Hrunhalt).
Qed.

Print Assumptions vm_loop_init_halted_iff.

Theorem vm_loop_init_halted_iff_embed :
  forall rows c0 Kw n,
    lic_halted c0 = false ->
    0 < Kw -> Kw + 1 < 256 ->
    ok_run n (embed_config (lic_native_init rows c0 Kw) 0) Kw = true ->
    (nan16_vm_halted
      (vm_run n
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw n Kw)
        fixture_table fixture_table_base) <->
     a_halted (address_run n address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true).
Proof.
  intros rows c0 Kw n Hhalt Hpos Hsucc Hok.
  apply (vm_loop_init_halted_iff
    (embed_config (lic_native_init rows c0 Kw) 0) Kw n Kw).
  - unfold embed_config. cbn [a_state].
    unfold lic_native_init. rewrite Hhalt.
    unfold lic_q5_encode, book_q5_raw.
    rewrite cfg_ml_state. lia.
  - unfold embed_config. cbn [a_halted].
    unfold lic_native_init. rewrite Hhalt.
    unfold lic_q5_encode, book_q5_raw.
    apply cfg_ml_halted.
  - unfold embed_config. cbn [a_head]. lia.
  - exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt).
  - exact Hpos.
  - exact Hsucc.
  - exact Hok.
Qed.

Print Assumptions vm_loop_init_halted_iff_embed.

(** ** [ok_run] certificates from Config runs *)

Lemma run1_address_step :
  forall c, address_run 1 address_step_indexed c =
            address_step_with find_entry c.
Proof.
  intro c. cbn [address_run].
  destruct (a_halted c) eqn:E;
    unfold address_step_indexed, address_step_with; rewrite E; reflexivity.
Qed.

Theorem ok_run_of_bisim_run :
  forall n cfg c Kw,
    config_bisim cfg c ->
    (forall i, i < n ->
      exists e, find_entry (c_state (run i cfg)) (read (c_tape (run i cfg))) =
                  Some e /\ e_halt e = false) ->
    (forall i, i <= n ->
      0 < head_of (address_run i address_step_indexed c) Kw /\
      head_of (address_run i address_step_indexed c) Kw + 1 < 256) ->
    ok_run n c Kw = true.
Proof.
  induction n as [|n IH]; intros cfg c Kw Hsim Hfinds Hbounds.
  - reflexivity.
  - destruct Hsim as [Hs [Hh Htape]].
    destruct (Hfinds 0 ltac:(lia)) as [e0 [Hf0 HhaltE]].
    cbn [run] in Hf0.
    assert (HfindEq : find_entry (a_state c) (a_tape c (a_head c)) =
        Some e0).
    { rewrite <- Hs.
      rewrite <- (tape_bisim_read (c_tape cfg) (a_head c) (a_tape c) Htape).
      exact Hf0. }
    assert (Hheadok : head_ok (address_step_with find_entry c) Kw = true).
    { unfold head_ok. apply andb_true_intro. split.
      - apply Nat.ltb_lt. rewrite <- run1_address_step.
        destruct (Hbounds 1 ltac:(lia)) as [B1 _]. exact B1.
      - apply Nat.ltb_lt. rewrite <- run1_address_step.
        destruct (Hbounds 1 ltac:(lia)) as [_ B2]. exact B2. }
    assert (Hoktail : ok_run n (address_step_with find_entry c) Kw = true).
    { apply (IH (step cfg) (address_step_with find_entry c) Kw).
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
    cbn [ok_run]. rewrite HfindEq, HhaltE. cbn.
    apply andb_true_intro. split; [exact Hheadok|exact Hoktail].
Qed.

Print Assumptions ok_run_of_bisim_run.

Corollary ok_run_of_embed_run :
  forall n cfg Kw,
    (forall i, i < n ->
      exists e, find_entry (c_state (run i cfg)) (read (c_tape (run i cfg))) =
                  Some e /\ e_halt e = false) ->
    (forall i, i <= n ->
      0 < head_of (address_run i address_step_indexed
          (embed_config cfg 0)) Kw /\
      head_of (address_run i address_step_indexed
          (embed_config cfg 0)) Kw + 1 < 256) ->
    ok_run n (embed_config cfg 0) Kw = true.
Proof.
  intros n cfg Kw Hfinds Hbounds.
  exact (ok_run_of_bisim_run n cfg (embed_config cfg 0) Kw
    (embed_config_bisim cfg 0) Hfinds Hbounds).
Qed.

Print Assumptions ok_run_of_embed_run.

(** ** Concrete embedded always-right certificates *)

Lemma always_right_ok_run_1 :
  ok_run 1 (embed_config
    (lic_native_init always_right_rows lic_always_right_start 128) 0) 128 = true.
Proof. vm_compute. reflexivity. Qed.

Print Assumptions always_right_ok_run_1.

Lemma always_right_ok_run_2 :
  ok_run 2 (embed_config
    (lic_native_init always_right_rows lic_always_right_start 128) 0) 128 = true.
Proof. vm_compute. reflexivity. Qed.

Lemma always_right_ok_run_3 :
  ok_run 3 (embed_config
    (lic_native_init always_right_rows lic_always_right_start 128) 0) 128 = true.
Proof. vm_compute. reflexivity. Qed.

Lemma always_right_ok_run_10 :
  ok_run 10 (embed_config
    (lic_native_init always_right_rows lic_always_right_start 128) 0) 128 = true.
Proof. vm_compute. reflexivity. Qed.

Print Assumptions always_right_ok_run_2.
Print Assumptions always_right_ok_run_3.
Print Assumptions always_right_ok_run_10.

Lemma always_right_ok_run_100 :
  ok_run 100 (embed_config
    (lic_native_init always_right_rows lic_always_right_start 128) 0) 128 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem always_right_native_run10_rep :
  nstate_window_rep_bounded fixture_table_base fixture_tape_base 128 256
    (address_run 10 address_step_indexed
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0))
    (nrun 10 fixture_table fixture_table_base fixture_tape_base
      (lp_nstate
        (lp_loop_init
          (embed_config (lic_native_init always_right_rows
            lic_always_right_start 128) 0) 128 11 128) 128)).
Proof.
  apply (lp_loop_init_native_run_rep_embed always_right_rows
    lic_always_right_start 128 10).
  - reflexivity.
  - lia.
  - lia.
  - exact always_right_ok_run_10.
Qed.

Print Assumptions always_right_ok_run_100.
Print Assumptions always_right_native_run10_rep.

Lemma always_right_ok_run_500 :
  ok_run 500 (embed_config
    (lic_native_init always_right_rows lic_always_right_start 128) 0) 128 = true.
Proof. vm_compute. reflexivity. Qed.

Print Assumptions always_right_ok_run_500.

(** ** VM halting at the halting step (direct bounds form) *)

Theorem vm_loop_init_halted_from_bounds :
  forall c K n head,
    a_state c < 23 ->
    a_halted c = false ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    (forall z, a_tape c z < 8) ->
    0 < head -> head + 1 < 256 ->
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
         e_move e + Z.of_nat K) < 256) ->
    a_halted (address_run n address_step_indexed c) = true ->
    nan16_vm_halted
      (vm_run n (vm_of_lp_loop_init c K n head)
        fixture_table fixture_table_base).
Proof.
  intros c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc Hwin Hnew Hrunhalt.
  assert (Hframe : LoopFrame (lp_loop_init c K n head) c K n head).
  { apply (lp_loop_init_loopframe c K n head Hst Hhalt Hhead Hlt8 Hpos Hsucc). }
  assert (Hentry : entry_ok (vm_of_lp_loop_init c K n head)
      fixture_table fixture_table_base fixture_tape_base)
    by (apply vm_of_loop_init_entry_ok; exact Hframe).
  destruct (vm_run_refines_fixture n _ Hentry) as [_ Hrel].
  rewrite vm_to_nstate_loop_init in Hrel.
  destruct Hrel as [_ [_ [Hnhrel _]]].
  assert (HrepInit : nstate_window_rep_bounded fixture_table_base
      fixture_tape_base K 256 c
      (lp_nstate (lp_loop_init c K n head) head))
    by (apply (loopframe_nstate_rep_bounded _ _ _ n head 256 ltac:(lia) (lf_head_bound Hframe) Hframe)).
  assert (HrepB : nstate_window_rep_bounded fixture_table_base
      fixture_tape_base K 256 (address_run n address_step_indexed c)
      (nrun n fixture_table fixture_table_base fixture_tape_base
        (lp_nstate (lp_loop_init c K n head) head))).
  { apply (bounded_addr_run_rep n K 256 c
      (lp_nstate (lp_loop_init c K n head) head) Hwin Hnew HrepInit). }
  destruct HrepB as [_ [_ [_ [_ [HnhB _]]]]].
  rewrite Hrunhalt in HnhB.
  unfold nan16_vm_halted.
  change (n_halt (vm_to_nstate
    (vm_run n (vm_of_lp_loop_init c K n head)
      fixture_table fixture_table_base)) <> 0).
  rewrite Hnhrel. rewrite HnhB. discriminate.
Qed.

Print Assumptions vm_loop_init_halted_from_bounds.

Theorem always_right_native_run500_rep :
  nstate_window_rep_bounded fixture_table_base fixture_tape_base 128 256
    (address_run 500 address_step_indexed
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0))
    (nrun 500 fixture_table fixture_table_base fixture_tape_base
      (lp_nstate
        (lp_loop_init
          (embed_config (lic_native_init always_right_rows
            lic_always_right_start 128) 0) 128 501 128) 128)).
Proof.
  apply (lp_loop_init_native_run_rep_embed always_right_rows
    lic_always_right_start 128 500).
  - reflexivity.
  - lia.
  - lia.
  - exact always_right_ok_run_500.
Qed.

Print Assumptions always_right_native_run500_rep.

Lemma always_right_halted_1000 :
  a_halted (address_run 1000 address_step_indexed
    (embed_config (lic_native_init always_right_rows
      lic_always_right_start 128) 0)) = true.
Proof. vm_compute. reflexivity. Qed.

Print Assumptions always_right_halted_1000.

Lemma always_right_ok_run_526 :
  ok_run 526 (embed_config
    (lic_native_init always_right_rows lic_always_right_start 128) 0) 128 = true.
Proof. vm_compute. reflexivity. Qed.

Lemma always_right_not_halted_526 :
  a_halted (address_run 526 address_step_indexed
    (embed_config (lic_native_init always_right_rows
      lic_always_right_start 128) 0)) = false.
Proof. vm_compute. reflexivity. Qed.

Lemma always_right_halted_527 :
  a_halted (address_run 527 address_step_indexed
    (embed_config (lic_native_init always_right_rows
      lic_always_right_start 128) 0)) = true.
Proof. vm_compute. reflexivity. Qed.

Theorem always_right_vm_halted_527 :
  nan16_vm_halted
    (vm_run 527
      (vm_of_lp_loop_init
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0) 128 527 128)
      fixture_table fixture_table_base).
Proof.
  set (cfg := lic_native_init always_right_rows lic_always_right_start 128).
  set (emb := embed_config cfg 0).
  assert (Hcfgstate : c_state cfg = 5).
  { unfold cfg, lic_native_init. cbn [lic_halted].
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  assert (Hcfghalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. cbn [lic_halted].
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hstate5 : a_state emb < 23).
  { unfold emb, embed_config. cbn [a_state]. rewrite Hcfgstate. lia. }
  assert (HhaltF : a_halted emb = false).
  { unfold emb, embed_config. cbn [a_halted]. exact Hcfghalt. }
  assert (HheadEq : a_head emb = (Z.of_nat 128 - Z.of_nat 128)%Z).
  { unfold emb, embed_config. cbn [a_head]. lia. }
  assert (Htape8 : forall z, a_tape emb z < 8).
  { unfold emb. exact (lic_native_init_tape_lt8 always_right_rows
      lic_always_right_start 128 eq_refl). }
  apply (vm_loop_init_halted_from_bounds emb 128 527 128
    Hstate5 HhaltF HheadEq Htape8 ltac:(lia) ltac:(lia)).
  - intros i Hi.
    destruct (ok_run_run_bounds 526 emb 128 128 Hstate5 Htape8 HhaltF
      HheadEq ltac:(lia) ltac:(lia) always_right_ok_run_526 i ltac:(lia))
      as [B1 _].
    unfold head_of in B1. lia.
  - intros i Hi e j Hij.
    destruct (Nat.eq_dec i 526) as [Hi526 | Hine].
    + subst i.
      set (ci := address_run 526 address_step_indexed emb).
      assert (Hhalt_i : a_halted ci = false) by exact always_right_not_halted_526.
      assert (Hstate_i : a_state ci < 23).
      { unfold ci. vm_compute. lia. }
      assert (Hsym_i : a_tape ci (a_head ci) < 8).
      { unfold ci. vm_compute. lia. }
      destruct (scan_index_nan16_rows_some (a_state ci)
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
        - exact Hsym_i.
        - exact Hfind'. }
      assert (HheadSucc : head_of (address_run 527 address_step_indexed emb)
          128 = Z.to_nat (a_head ci + e_move e' + Z.of_nat 128)).
      { assert (HstepHead : a_head (address_step_indexed ci) =
            (a_head ci + e_move e')%Z).
        { change (address_step_indexed ci) with
            (address_step_with find_entry ci).
          apply (address_step_head ci e' Hhalt_i Hfind'). }
        unfold head_of.
        rewrite (address_run_succ_step 526 emb).
        fold ci.
        rewrite HstepHead.
        reflexivity. }
      assert (Hfinal : head_of (address_run 527 address_step_indexed emb)
          128 + 1 < 256).
      { unfold emb. vm_compute. lia. }
      rewrite HheadSucc in Hfinal.
      destruct (ok_run_run_bounds 526 emb 128 128 Hstate5 Htape8 HhaltF
        HheadEq ltac:(lia) ltac:(lia) always_right_ok_run_526 526
        ltac:(lia)) as [Bi1 [Bi2 _]].
      assert (HmoveNat : Z.to_nat (e_move e + 1) =
          Z.to_nat (e_move e' + 1)).
      { assert (Hnth : nth 3 (nan16_row e) 0 = nth 3 (nan16_row e') 0)
          by (rewrite Hrow'; reflexivity).
        unfold nan16_row in Hnth.
        rewrite (row_field3 e), (row_field3 e') in Hnth.
        exact Hnth. }
      destruct (minsky_entry_move_cases e' Hin') as [Hm | [Hm | Hm]];
        rewrite Hm in *; unfold head_of in Bi1; lia.
    + exact (ok_run_new_head_bound 526 emb 128 128 Hstate5 Htape8 HhaltF
        HheadEq ltac:(lia) ltac:(lia) always_right_ok_run_526 i
        ltac:(lia) e j Hij).
  - exact always_right_halted_527.
Qed.

Print Assumptions always_right_vm_halted_527.

(** ** Head displacement along address runs *)

Lemma address_run_head_displacement :
  forall i c,
    a_state c < 23 ->
    (forall z, a_tape c z < 8) ->
    (a_head (address_run i address_step_indexed c) - a_head c <=
      Z.of_nat i)%Z /\
    (a_head c - a_head (address_run i address_step_indexed c) <=
      Z.of_nat i)%Z /\
    (a_halted (address_run i address_step_indexed c) = true \/
     (a_state (address_run i address_step_indexed c) < 23 /\
      (forall z, a_tape (address_run i address_step_indexed c) z < 8))).
Proof.
  induction i as [|i IH]; intros c Hst Hsym.
  - cbn [address_run]. split; [lia|]. split; [lia|].
    right. split; assumption.
  - destruct (a_halted c) eqn:Eh.
    + assert (Hrun : address_run (S i) address_step_indexed c = c).
      { cbn [address_run]. rewrite Eh. reflexivity. }
      rewrite Hrun. split; [lia|]. split; [lia|].
      left. exact Eh.
    + assert (Hrun : address_run (S i) address_step_indexed c =
          address_run i address_step_indexed (address_step_indexed c)).
      { cbn [address_run]. rewrite Eh. reflexivity. }
      rewrite Hrun.
      destruct (find_entry (a_state c) (a_tape c (a_head c))) as [e|] eqn:Ef.
      * assert (Hin : In e minsky_entries).
        { eapply fixture_entry_in.
          - exact Hst.
          - apply Hsym.
          - exact Ef. }
        assert (HstepHead : a_head (address_step_indexed c) =
            (a_head c + e_move e)%Z).
        { change (address_step_indexed c) with
            (address_step_with find_entry c).
          apply (address_step_head c e Eh Ef). }
        assert (HstepState : a_state (address_step_indexed c) < 23).
        { change (address_step_indexed c) with
            (address_step_with find_entry c).
          rewrite (address_step_state c e Eh Ef).
          apply minsky_entry_to_lt23. exact Hin. }
        assert (HstepSym : forall z,
            a_tape (address_step_indexed c) z < 8).
        { intro z.
          change (address_step_indexed c) with
            (address_step_with find_entry c).
          rewrite (address_step_tape c e Eh Ef).
          apply write_at_lt8.
          - apply minsky_entry_write_lt8. exact Hin.
          - exact Hsym. }
        destruct (IH (address_step_indexed c) HstepState HstepSym)
          as [D1 [D2 D3]].
        rewrite HstepHead in D1, D2.
        destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]].
        -- rewrite Hm in D1, D2.
           split; [lia | split; [lia | exact D3]].
        -- rewrite Hm in D1, D2.
           split; [lia | split; [lia | exact D3]].
        -- rewrite Hm in D1, D2.
           split; [lia | split; [lia | exact D3]].
      * assert (Hstep : address_step_indexed c = address_halt c).
        { unfold address_step_indexed, address_step_with.
          rewrite Eh, Ef. reflexivity. }
        rewrite Hstep.
        rewrite (address_run_halted i address_step_indexed (address_halt c)
          eq_refl).
        cbn [a_head address_halt].
        split; [lia|]. split; [lia|].
        left. reflexivity.
Qed.

Print Assumptions address_run_head_displacement.

Corollary ok_run_of_embed_displacement :
  forall n cfg Kw,
    c_state cfg < 23 ->
    (forall z, a_tape (embed_config cfg 0) z < 8) ->
    (forall i, i < n ->
      exists e, find_entry (c_state (run i cfg)) (read (c_tape (run i cfg))) =
                  Some e /\ e_halt e = false) ->
    (n < Kw)%nat -> (Kw + n + 1 < 256)%nat ->
    ok_run n (embed_config cfg 0) Kw = true.
Proof.
  intros n cfg Kw Hst Hsym Hfinds Hlt Hbound.
  apply (ok_run_of_embed_run n cfg Kw Hfinds).
  intros i Hi.
  destruct (address_run_head_displacement i (embed_config cfg 0)
    ltac:(unfold embed_config in *; cbn [a_state] in *; exact Hst)
    Hsym) as [D1 [D2 _]].
  assert (HaHeadEmbed : a_head (embed_config cfg 0) = 0%Z) by reflexivity.
  rewrite HaHeadEmbed in D1, D2.
  assert (Hlo : (0 < a_head (address_run i address_step_indexed
      (embed_config cfg 0)) + Z.of_nat Kw)%Z) by lia.
  assert (Hhi : (a_head (address_run i address_step_indexed
      (embed_config cfg 0)) + Z.of_nat Kw <= Z.of_nat (Kw + n))%Z) by lia.
  unfold head_of. split; lia.
Qed.

Print Assumptions ok_run_of_embed_displacement.

Corollary ok_run_of_embed_lic_displacement :
  forall rows c0 Kw n,
    lic_halted c0 = false ->
    (forall i, i < n ->
      exists e, find_entry
        (c_state (run i (lic_native_init rows c0 Kw)))
        (read (c_tape (run i (lic_native_init rows c0 Kw)))) =
                  Some e /\ e_halt e = false) ->
    (n < Kw)%nat -> (Kw + n + 1 < 256)%nat ->
    ok_run n (embed_config (lic_native_init rows c0 Kw) 0) Kw = true.
Proof.
  intros rows c0 Kw n Hhalt Hfinds Hlt Hbound.
  apply (ok_run_of_embed_displacement n
    (lic_native_init rows c0 Kw) Kw).
  - unfold lic_native_init. rewrite Hhalt.
    unfold lic_q5_encode, book_q5_raw.
    rewrite cfg_ml_state. lia.
  - exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt).
  - exact Hfinds.
  - exact Hlt.
  - exact Hbound.
Qed.

Print Assumptions ok_run_of_embed_lic_displacement.

(** ** Entry facts for Config runs from address bounds *)

Lemma config_find_of_address_bounds :
  forall n cfg,
    c_state cfg < 23 ->
    (forall z, a_tape (embed_config cfg 0) z < 8) ->
    (forall i, i <= n -> c_halted (run i cfg) = false) ->
    forall i, i < n ->
      exists e, find_entry (c_state (run i cfg))
                  (read (c_tape (run i cfg))) = Some e /\
                e_halt e = false.
Proof.
  intros n cfg Hst Hsym HnotHalt i Hi.
  pose proof (every_zipper_run_has_address_refinement i cfg 0) as Hbis.
  destruct Hbis as [Hs_i [Hh_i Htape_i]].
  assert (HnotHalt_i : a_halted (address_run i address_step_indexed
      (embed_config cfg 0)) = false).
  { rewrite <- Hh_i. apply HnotHalt. lia. }
  destruct (address_run_head_displacement i (embed_config cfg 0)
    Hst Hsym) as [_ [_ [Hdisj | [Hst_i Hsym_i]]]].
  - rewrite Hdisj in HnotHalt_i. discriminate.
  - assert (HfindEmb : exists e,
        find_entry (a_state (address_run i address_step_indexed
            (embed_config cfg 0)))
          (a_tape (address_run i address_step_indexed (embed_config cfg 0))
            (a_head (address_run i address_step_indexed
              (embed_config cfg 0)))) = Some e).
    { unfold find_entry.
      rewrite (proj2 (Nat.ltb_lt _ _) Hst_i).
      rewrite (proj2 (Nat.ltb_lt _ _) (Hsym_i _)).
      rewrite andb_true_r.
      destruct (nth_error minsky_entries
        (a_state (address_run i address_step_indexed (embed_config cfg 0)) * 8 +
         a_tape (address_run i address_step_indexed (embed_config cfg 0))
           (a_head (address_run i address_step_indexed
             (embed_config cfg 0))))) as [e|] eqn:EN.
      - exists e. reflexivity.
      - exfalso.
        apply nth_error_None in EN.
        rewrite minsky_entries_length in EN.
        unfold minsky_entry_count in EN.
        pose proof (Hsym_i (a_head (address_run i address_step_indexed
          (embed_config cfg 0)))) as HsymAt.
        nia. }
    destruct HfindEmb as [e0 HfindEmb].
    assert (HreadEq : read (c_tape (run i cfg)) =
        a_tape (address_run i address_step_indexed (embed_config cfg 0))
          (a_head (address_run i address_step_indexed
            (embed_config cfg 0)))).
    { exact (tape_bisim_read (c_tape (run i cfg))
        (a_head (address_run i address_step_indexed (embed_config cfg 0)))
        (a_tape (address_run i address_step_indexed (embed_config cfg 0)))
        Htape_i). }
    assert (HfindCfg : find_entry (c_state (run i cfg))
        (read (c_tape (run i cfg))) = Some e0).
    { rewrite Hs_i, HreadEq. exact HfindEmb. }
    exists e0. split; [exact HfindCfg|].
    pose proof (every_zipper_run_has_address_refinement (S i) cfg 0)
      as HbisS.
    destruct HbisS as [_ [Hh_S _]].
    assert (HnotHaltS : a_halted (address_run (S i) address_step_indexed
        (embed_config cfg 0)) = false).
    { rewrite <- Hh_S. apply HnotHalt. lia. }
    rewrite (address_run_succ_step i (embed_config cfg 0)) in HnotHaltS.
    change (address_step_indexed
      (address_run i address_step_indexed (embed_config cfg 0))) with
      (address_step_with find_entry
        (address_run i address_step_indexed (embed_config cfg 0))) in HnotHaltS.
    rewrite (address_step_halted _ e0 HnotHalt_i HfindEmb) in HnotHaltS.
    exact HnotHaltS.
Qed.

Print Assumptions config_find_of_address_bounds.

Corollary ok_run_of_embed_lic_displacement2 :
  forall rows c0 Kw n,
    lic_halted c0 = false ->
    (forall i, i <= n ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (n < Kw)%nat -> (Kw + n + 1 < 256)%nat ->
    ok_run n (embed_config (lic_native_init rows c0 Kw) 0) Kw = true.
Proof.
  intros rows c0 Kw n Hhalt HnotHalt Hlt Hbound.
  apply (ok_run_of_embed_displacement n
    (lic_native_init rows c0 Kw) Kw).
  - unfold lic_native_init. rewrite Hhalt.
    unfold lic_q5_encode, book_q5_raw.
    rewrite cfg_ml_state. lia.
  - exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt).
  - exact (config_find_of_address_bounds n
      (lic_native_init rows c0 Kw)
      ltac:(unfold lic_native_init; rewrite Hhalt;
        unfold lic_q5_encode, book_q5_raw; rewrite cfg_ml_state; lia)
      (lic_native_init_tape_lt8 rows c0 Kw Hhalt) HnotHalt).
  - exact Hlt.
  - exact Hbound.
Qed.

Print Assumptions ok_run_of_embed_lic_displacement2.

(** ** Non-halting before the halting step *)

Lemma config_run_halted_succ :
  forall i cfg,
    c_halted (run i cfg) = true -> c_halted (run (S i) cfg) = true.
Proof.
  induction i as [|i IH]; intros cfg H.
  - cbn [run] in *. rewrite H. exact H.
  - cbn [run] in *.
    destruct (c_halted cfg) eqn:E.
    + exact E.
    + apply IH. exact H.
Qed.

Lemma config_run_halted_add :
  forall d i cfg,
    c_halted (run i cfg) = true -> c_halted (run (i + d) cfg) = true.
Proof.
  induction d as [|d IH]; intros i cfg H.
  - rewrite Nat.add_0_r. exact H.
  - replace (i + S d) with (S (i + d)) by lia.
    apply config_run_halted_succ. apply IH. exact H.
Qed.

Lemma config_run_not_halted_before :
  forall n cfg i,
    c_halted (run n cfg) = false ->
    i <= n ->
    c_halted (run i cfg) = false.
Proof.
  intros n cfg i Hn Hi.
  destruct (c_halted (run i cfg)) eqn:E; [|reflexivity].
  exfalso.
  assert (Hadd : c_halted (run (i + (n - i)) cfg) = true)
    by (apply (config_run_halted_add (n - i) i cfg E)).
  replace (i + (n - i)) with n in Hadd by lia.
  rewrite Hn in Hadd. discriminate.
Qed.

Lemma bounded_exists_dec :
  forall (P : nat -> Prop),
    (forall i, {P i} + {~ P i}) ->
    forall t, (exists i, i <= t /\ P i) \/ (forall i, i <= t -> ~ P i).
Proof.
  intros P Hdec t. induction t as [|t IH].
  - destruct (Hdec 0) as [H0 | H0].
    + left. exists 0. split; [lia|exact H0].
    + right. intros i Hi. assert (Hi0 : i = 0) by lia. subst i. exact H0.
  - destruct IH as [[i [Hi HPi]] | Hnone].
    + left. exists i. split; [lia|exact HPi].
    + destruct (Hdec (S t)) as [HS | HS].
      * left. exists (S t). split; [lia|exact HS].
      * right. intros i Hi.
        destruct (Nat.eq_dec i (S t)) as [-> | Hne].
        -- exact HS.
        -- apply Hnone. lia.
Qed.

Lemma minimal_witness_aux :
  forall (P : nat -> Prop),
    (forall i, {P i} + {~ P i}) ->
    forall t s, s <= t -> P s ->
    exists m, m <= s /\ P m /\ (forall i, i < m -> ~ P i).
Proof.
  intros P Hdec t. induction t as [|t IH]; intros s Hs HPs.
  - assert (Hs0 : s = 0) by lia. subst s.
    exists 0. split; [lia|]. split; [exact HPs|]. intros i Hi. lia.
  - destruct (bounded_exists_dec P Hdec t) as [[i [Hi HPi]] | Hnone].
    + destruct (le_lt_dec s t) as [Hsle | Hsgt].
      * destruct (IH s Hsle HPs) as [m [Hmle [HPm Hmin]]].
        exists m. split; [exact Hmle|]. split; [exact HPm|exact Hmin].
      * destruct (IH i Hi HPi) as [m [Hmle [HPm Hmin]]].
        exists m. split; [lia|]. split; [exact HPm|exact Hmin].
    + assert (Hseq : s = S t).
      { destruct (le_lt_dec s t) as [Hle | Hgt].
        - exfalso. exact (Hnone s Hle HPs).
        - lia. }
      subst s.
      exists (S t). split; [lia|]. split; [exact HPs|].
      intros i Hi. apply Hnone. lia.
Qed.

Lemma minimal_witness :
  forall (P : nat -> Prop),
    (forall i, {P i} + {~ P i}) ->
    forall t, P t ->
    exists m, m <= t /\ P m /\ (forall i, i < m -> ~ P i).
Proof.
  intros P Hdec t Ht.
  exact (minimal_witness_aux P Hdec t t (le_n t) Ht).
Qed.

Print Assumptions minimal_witness.
Print Assumptions config_run_not_halted_before.

Corollary ok_run_of_embed_lic_not_halted :
  forall rows c0 Kw n,
    lic_halted c0 = false ->
    c_halted (run n (lic_native_init rows c0 Kw)) = false ->
    (n < Kw)%nat -> (Kw + n + 1 < 256)%nat ->
    ok_run n (embed_config (lic_native_init rows c0 Kw) 0) Kw = true.
Proof.
  intros rows c0 Kw n Hhalt HnotHaltN Hlt Hbound.
  apply (ok_run_of_embed_lic_displacement2 rows c0 Kw n Hhalt).
  - intros i Hi.
    exact (config_run_not_halted_before n _ i HnotHaltN Hi).
  - exact Hlt.
  - exact Hbound.
Qed.

Print Assumptions ok_run_of_embed_lic_not_halted.

Theorem embed_lic_exists_minimal_halted :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    left_infinite_eventually_halts rows c0 ->
    exists Kw m,
      (m <= Kw)%nat /\
      (1 <= m)%nat /\
      c_halted (run m (lic_native_init rows c0 Kw)) = true /\
      c_halted (run (m - 1) (lic_native_init rows c0 Kw)) = false /\
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt Hsrc.
  destruct (proj1 (lic_lifted_halting_equivalence p rows c0
    Hwf Hne Hlen Hok) Hsrc) as [K [t [HKt HhaltK]]].
  set (cfg := lic_native_init rows c0 K).
  assert (Hex : exists t, c_halted (run t cfg) = true).
  { exists t. exact HhaltK. }
  assert (Hdec : forall i, {c_halted (run i cfg) = true} +
                           {~ c_halted (run i cfg) = true}).
  { intro i. destruct (c_halted (run i cfg)) eqn:E.
    - left. reflexivity.
    - right. intro Hc. discriminate Hc. }
  destruct (minimal_witness (fun i => c_halted (run i cfg) = true)
    Hdec t HhaltK) as [m [Hmle [Hmhalt Hmmin]]].
  assert (HcfgNotHalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. rewrite Hhalt.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hmpos : (1 <= m)%nat).
  { destruct m as [|m'].
    - cbn [run] in Hmhalt. rewrite HcfgNotHalt in Hmhalt. discriminate.
    - lia. }
  exists K, m. split; [lia|]. split; [exact Hmpos|].
  split; [exact Hmhalt|]. split.
  - destruct (c_halted (run (m - 1) cfg)) eqn:E.
    + exfalso. apply (Hmmin (m - 1) ltac:(lia)). exact E.
    + exact E.
  - intros i Hi.
    destruct (c_halted (run i cfg)) eqn:E.
    + exfalso. apply (Hmmin i Hi). exact E.
    + exact E.
Qed.

Print Assumptions embed_lic_exists_minimal_halted.

(** ** VM halting for the embedded family at its minimal halting time *)

Theorem embed_vm_halted_of_minimal :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (m <= Kw)%nat -> (Kw + m < 256)%nat ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base).
Proof.
  intros rows c0 Kw m Hhalt0 Hhaltm Hbefore HmKw Hbound.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  assert (Hcfgstate : c_state cfg = 5).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  assert (Hcfghalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hmpos : (1 <= m)%nat).
  { destruct m as [|m'].
    - cbn [run] in Hhaltm. unfold cfg in Hcfghalt.
      rewrite Hcfghalt in Hhaltm. discriminate.
    - lia. }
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
    destruct (address_run_head_displacement i emb Hstate5 Htape8)
      as [_ [D2 _]].
    assert (HaHeadEmb : a_head emb = 0%Z) by reflexivity.
    rewrite HaHeadEmb in D2. lia. }
  assert (Hokm1 : ok_run (m - 1) emb Kw = true).
  { apply (ok_run_of_embed_lic_not_halted rows c0 Kw (m - 1) Hhalt0).
    - unfold cfg in Hbefore.
      assert (Hle : c_halted (run (m - 1) cfg) = false).
      { apply Hbefore. lia. }
      exact Hle.
    - lia.
    - lia. }
  assert (Hnewbound : forall i, i < m -> forall e j,
      scan_index_from 0
        (a_state (address_run i address_step_indexed emb))
        (a_tape (address_run i address_step_indexed emb)
          (a_head (address_run i address_step_indexed emb))) nan16_rows =
        Some (j, nan16_row e) ->
      Z.to_nat (a_head (address_run i address_step_indexed emb) +
        e_move e + Z.of_nat Kw) < 256).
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
            Z.of_nat Kw) < 256).
        { rewrite <- HheadSucc.
          destruct (address_run_head_displacement m emb Hstate5 Htape8)
            as [Dm1 [Dm2 _]].
          assert (HaHeadEmb : a_head emb = 0%Z) by reflexivity.
          rewrite HaHeadEmb in Dm1, Dm2.
          unfold head_of.
          assert (Hle : Z.to_nat (a_head (address_run m
              address_step_indexed emb) + Z.of_nat Kw) <= Kw + m).
          { rewrite <- (Nat2Z.id (Kw + m)).
            apply Z2Nat.inj_le; lia. }
          lia. }
        assert (Hpos_i : 0 < head_of ci Kw).
        { unfold ci. unfold head_of.
          destruct (address_run_head_displacement (m - 1) emb Hstate5 Htape8)
            as [_ [Dm2 _]].
          assert (HaHeadEmb : a_head emb = 0%Z) by reflexivity.
          rewrite HaHeadEmb in Dm2. lia. }
        assert (HmoveNat : Z.to_nat (e_move e + 1) =
            Z.to_nat (e_move e' + 1)).
        { assert (Hnth : nth 3 (nan16_row e) 0 = nth 3 (nan16_row e') 0)
            by (rewrite Hrow'; reflexivity).
          unfold nan16_row in Hnth.
          rewrite (row_field3 e), (row_field3 e') in Hnth.
          exact Hnth. }
        destruct (minsky_entry_move_cases e' Hin') as [Hm | [Hm | Hm]];
          unfold head_of in Hpos_i; lia.
    - exact (ok_run_new_head_bound (m - 1) emb Kw Kw Hstate5 Htape8 HhaltF
        HheadEq ltac:(lia) ltac:(lia) Hokm1 i ltac:(lia) e j Hij). }
  apply (vm_loop_init_halted_from_bounds emb Kw m Kw
    Hstate5 HhaltF HheadEq Htape8 ltac:(lia) ltac:(lia) Hslack Hnewbound).
  pose proof (every_zipper_run_has_address_refinement m cfg 0) as Hbis.
  destruct Hbis as [_ [Hh_m _]].
  unfold emb. rewrite <- Hh_m. exact Hhaltm.
Qed.

Print Assumptions embed_vm_halted_of_minimal.

(** ** Factored embed bounds *)

Lemma embed_head_slack :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    (m <= Kw)%nat ->
    forall i, i < m ->
      (0 < a_head (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) +
           Z.of_nat Kw)%Z.
Proof.
  intros rows c0 Kw m Hhalt0 HmKw.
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
    destruct (address_run_head_displacement i emb Hstate5 Htape8)
      as [_ [D2 _]].
    assert (HaHeadEmb : a_head emb = 0%Z) by reflexivity.
    rewrite HaHeadEmb in D2. lia. }
  exact Hslack.
Qed.

Print Assumptions embed_head_slack.

Lemma embed_new_head_bound :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m <= Kw)%nat -> (Kw + m < 256)%nat ->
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
        e_move e + Z.of_nat Kw) < 256.
Proof.
  intros rows c0 Kw m Hhalt0 Hbefore Hmpos HmKw Hbound.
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
  assert (Hokm1 : ok_run (m - 1) emb Kw = true).
  { apply (ok_run_of_embed_lic_not_halted rows c0 Kw (m - 1) Hhalt0).
    - unfold cfg in Hbefore.
      assert (Hle : c_halted (run (m - 1) cfg) = false).
      { apply Hbefore. lia. }
      exact Hle.
    - lia.
    - lia. }
  assert (Hnewbound : forall i, i < m -> forall e j,
      scan_index_from 0
        (a_state (address_run i address_step_indexed emb))
        (a_tape (address_run i address_step_indexed emb)
          (a_head (address_run i address_step_indexed emb))) nan16_rows =
        Some (j, nan16_row e) ->
      Z.to_nat (a_head (address_run i address_step_indexed emb) +
        e_move e + Z.of_nat Kw) < 256).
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
            Z.of_nat Kw) < 256).
        { rewrite <- HheadSucc.
          destruct (address_run_head_displacement m emb Hstate5 Htape8)
            as [Dm1 [Dm2 _]].
          assert (HaHeadEmb : a_head emb = 0%Z) by reflexivity.
          rewrite HaHeadEmb in Dm1, Dm2.
          unfold head_of.
          assert (Hle : Z.to_nat (a_head (address_run m
              address_step_indexed emb) + Z.of_nat Kw) <= Kw + m).
          { rewrite <- (Nat2Z.id (Kw + m)).
            apply Z2Nat.inj_le; lia. }
          lia. }
        assert (Hpos_i : 0 < head_of ci Kw).
        { unfold ci. unfold head_of.
          destruct (address_run_head_displacement (m - 1) emb Hstate5 Htape8)
            as [_ [Dm2 _]].
          assert (HaHeadEmb : a_head emb = 0%Z) by reflexivity.
          rewrite HaHeadEmb in Dm2. lia. }
        assert (HmoveNat : Z.to_nat (e_move e + 1) =
            Z.to_nat (e_move e' + 1)).
        { assert (Hnth : nth 3 (nan16_row e) 0 = nth 3 (nan16_row e') 0)
            by (rewrite Hrow'; reflexivity).
          unfold nan16_row in Hnth.
          rewrite (row_field3 e), (row_field3 e') in Hnth.
          exact Hnth. }
        destruct (minsky_entry_move_cases e' Hin') as [Hm | [Hm | Hm]];
          unfold head_of in Hpos_i; lia.
    - exact (ok_run_new_head_bound (m - 1) emb Kw Kw Hstate5 Htape8 HhaltF
        HheadEq ltac:(lia) ltac:(lia) Hokm1 i ltac:(lia) e j Hij). }
  exact Hnewbound.
Qed.

Print Assumptions embed_new_head_bound.

(** ** Literal VM halting coincides with canonical VM halting *)

Theorem vm_halted_lp_iff_canonical_embed :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m <= Kw)%nat -> (Kw + m < 256)%nat ->
    (nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) <->
     nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base)).
Proof.
  intros rows c0 Kw m Hhalt0 Hhaltm Hbefore Hmpos HmKw Hbound.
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
  assert (Hframe : LoopFrame (lp_loop_init emb Kw m Kw) emb Kw m Kw).
  { apply (lp_loop_init_loopframe emb Kw m Kw Hstate5 HhaltF HheadEq Htape8
      ltac:(lia) ltac:(lia)). }
  assert (HentryLp : entry_ok (vm_of_lp_loop_init emb Kw m Kw)
      fixture_table fixture_table_base fixture_tape_base)
    by (apply vm_of_loop_init_entry_ok; exact Hframe).
  assert (HentryCan : entry_ok (nan16_vm_of_addr Kw emb)
      fixture_table fixture_table_base fixture_tape_base)
    by (apply nan16_vm_of_addr_entry_ok).
  assert (HcellLp : vm_mem (vm_run m (vm_of_lp_loop_init emb Kw m Kw)
      fixture_table fixture_table_base) action_halt_addr =
    n_halt (nrun m fixture_table fixture_table_base fixture_tape_base
      (lp_nstate (lp_loop_init emb Kw m Kw) Kw))).
  { rewrite (nan16_vm_run_halt_cell m _ HentryLp).
    rewrite vm_to_nstate_loop_init. reflexivity. }
  assert (HcellCan : vm_mem (vm_run m (nan16_vm_of_addr Kw emb)
      fixture_table fixture_table_base) action_halt_addr =
    n_halt (nrun m fixture_table fixture_table_base fixture_tape_base
      (vm_to_nstate (nan16_vm_of_addr Kw emb)))).
  { apply (nan16_vm_run_halt_cell m _ HentryCan). }
  assert (HrepInit : nstate_window_rep_bounded fixture_table_base
      fixture_tape_base Kw 256 emb
      (lp_nstate (lp_loop_init emb Kw m Kw) Kw))
    by (apply (loopframe_nstate_rep_bounded _ _ _ m Kw 256 ltac:(lia) (lf_head_bound Hframe) Hframe)).
  assert (HrepB : nstate_window_rep_bounded fixture_table_base
      fixture_tape_base Kw 256 (address_run m address_step_indexed emb)
      (nrun m fixture_table fixture_table_base fixture_tape_base
        (lp_nstate (lp_loop_init emb Kw m Kw) Kw))).
  { apply (bounded_addr_run_rep m Kw 256 emb
      (lp_nstate (lp_loop_init emb Kw m Kw) Kw)).
    - exact (embed_head_slack rows c0 Kw m Hhalt0 HmKw).
    - exact (embed_new_head_bound rows c0 Kw m Hhalt0 Hbefore Hmpos
        HmKw Hbound).
    - exact HrepInit. }
  assert (HrepFull : nstate_window_rep fixture_table_base fixture_tape_base
      Kw emb (vm_to_nstate (nan16_vm_of_addr Kw emb))).
  { apply (nan16_vm_of_addr_window_rep Kw emb).
    unfold emb, embed_config. cbn [a_head]. lia. }
  assert (HrepRunFull : nstate_window_rep fixture_table_base
      fixture_tape_base Kw (address_run m address_step_indexed emb)
      (nrun m fixture_table fixture_table_base fixture_tape_base
        (vm_to_nstate (nan16_vm_of_addr Kw emb)))).
  { apply (nan16_addr_run_rep m Kw emb
      (vm_to_nstate (nan16_vm_of_addr Kw emb))).
    - exact (embed_head_slack rows c0 Kw m Hhalt0 HmKw).
    - exact HrepFull. }
  destruct HrepB as [_ [_ [_ [_ [HnhB _]]]]].
  destruct HrepRunFull as [_ [_ [_ [HnhF _]]]].
  unfold nan16_vm_halted.
  rewrite HcellLp, HcellCan, HnhB, HnhF. reflexivity.
Qed.

Print Assumptions vm_halted_lp_iff_canonical_embed.

(** ** Both VMs halt at a minimal embedded halting time *)

Theorem embed_lic_both_vms_halted_of_minimal :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m <= Kw)%nat -> (Kw + m < 256)%nat ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base).
Proof.
  intros rows c0 Kw m Hhalt0 Hhaltm Hbefore Hmpos HmKw Hbound.
  assert (Hlp : nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base))
    by (exact (embed_vm_halted_of_minimal rows c0 Kw m Hhalt0 Hhaltm
      Hbefore HmKw Hbound)).
  split; [exact Hlp|].
  exact (proj1 (vm_halted_lp_iff_canonical_embed rows c0 Kw m Hhalt0
    Hhaltm Hbefore Hmpos HmKw Hbound) Hlp).
Qed.

Print Assumptions embed_lic_both_vms_halted_of_minimal.

Theorem embed_lic_eventually_both_vms_halted :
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
      (Kw + m < 256)%nat) ->
    exists Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
            Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hsrc Hbound.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [HnotHaltm Hbefore]]]]]].
  exists Kw, m. split; [exact HmKw|].
  exact (embed_lic_both_vms_halted_of_minimal rows c0 Kw m Hhalt0 Hhaltm
    Hbefore Hmpos HmKw (Hbound Kw m HmKw Hhaltm Hbefore)).
Qed.

Print Assumptions embed_lic_eventually_both_vms_halted.

(** ** The canonical VM halts at 527 for the embedded always-right run *)

Theorem always_right_canonical_halted_527 :
  nan16_vm_halted
    (vm_run 527
      (nan16_vm_of_addr 128
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0))
      fixture_table fixture_table_base).
Proof.
  set (cfg := lic_native_init always_right_rows lic_always_right_start 128).
  set (emb := embed_config cfg 0).
  assert (Hcfgstate : c_state cfg = 5).
  { unfold cfg, lic_native_init. cbn [lic_halted].
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  assert (Hcfghalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. cbn [lic_halted].
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hstate5 : a_state emb < 23).
  { unfold emb, embed_config. cbn [a_state]. rewrite Hcfgstate. lia. }
  assert (HhaltF : a_halted emb = false).
  { unfold emb, embed_config. cbn [a_halted]. exact Hcfghalt. }
  assert (HheadEq : a_head emb = (Z.of_nat 128 - Z.of_nat 128)%Z).
  { unfold emb, embed_config. cbn [a_head]. lia. }
  assert (Htape8 : forall z, a_tape emb z < 8).
  { unfold emb, cfg.
    exact (lic_native_init_tape_lt8 always_right_rows
      lic_always_right_start 128 eq_refl). }
  assert (Hslack : forall i, i < 527 ->
      (0 < a_head (address_run i address_step_indexed emb) +
           Z.of_nat 128)%Z).
  { intros i Hi.
    destruct (ok_run_run_bounds 526 emb 128 128 Hstate5 Htape8 HhaltF
      HheadEq ltac:(lia) ltac:(lia) always_right_ok_run_526 i ltac:(lia))
      as [B1 _].
    unfold head_of in B1. lia. }
  assert (HrepFull0 : nstate_window_rep fixture_table_base fixture_tape_base
      128 emb (vm_to_nstate (nan16_vm_of_addr 128 emb))).
  { apply (nan16_vm_of_addr_window_rep 128 emb).
    unfold emb, embed_config. cbn [a_head]. lia. }
  assert (HrepFull : nstate_window_rep fixture_table_base fixture_tape_base
      128 (address_run 527 address_step_indexed emb)
      (nrun 527 fixture_table fixture_table_base fixture_tape_base
        (vm_to_nstate (nan16_vm_of_addr 128 emb)))).
  { apply (nan16_addr_run_rep 527 128 emb
      (vm_to_nstate (nan16_vm_of_addr 128 emb)) Hslack HrepFull0). }
  destruct HrepFull as [_ [_ [_ [HnhF _]]]].
  assert (Hrunhalt : a_halted (address_run 527 address_step_indexed emb) =
      true).
  { unfold emb, cfg. exact always_right_halted_527. }
  rewrite Hrunhalt in HnhF.
  assert (Hentry : entry_ok (nan16_vm_of_addr 128 emb)
      fixture_table fixture_table_base fixture_tape_base)
    by (apply nan16_vm_of_addr_entry_ok).
  pose proof (nan16_vm_run_halt_cell 527 _ Hentry) as Hcell.
  unfold nan16_vm_halted.
  rewrite Hcell, HnhF. discriminate.
Qed.

Print Assumptions always_right_canonical_halted_527.

Theorem always_right_both_vms_halted_527 :
  nan16_vm_halted
    (vm_run 527
      (vm_of_lp_loop_init
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0) 128 527 128)
      fixture_table fixture_table_base) /\
  nan16_vm_halted
    (vm_run 527
      (nan16_vm_of_addr 128
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0))
      fixture_table fixture_table_base).
Proof.
  split.
  - exact always_right_vm_halted_527.
  - exact always_right_canonical_halted_527.
Qed.

Print Assumptions always_right_both_vms_halted_527.

Lemma embed_new_head_bound2 :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (0 < Kw)%nat ->
    (forall i, i <= m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < 256) ->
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
        e_move e + Z.of_nat Kw) < 256.
Proof.
  intros rows c0 Kw m Hhalt0 Hbefore Hmpos HKwpos HheadBounds.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  assert (Hcfgstate : c_state cfg = 5).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  assert (Hcfghalt : c_halted cfg = false).
  { unfold cfg, lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (HKwbound : (Kw + 1 < 256)%nat).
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
  assert (Hokm1 : ok_run (m - 1) emb Kw = true).
  { apply (ok_run_of_embed_run (m - 1) cfg Kw).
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
        e_move e + Z.of_nat Kw) < 256).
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
            Z.of_nat Kw) + 1 < 256).
        { assert (Hfin2 : head_of (address_run m address_step_indexed emb)
              Kw + 1 < 256).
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
    - exact (ok_run_new_head_bound (m - 1) emb Kw Kw Hstate5 Htape8 HhaltF
        HheadEq ltac:(lia) ltac:(lia) Hokm1 i ltac:(lia) e j Hij). }
  exact Hnewbound.
Qed.

Print Assumptions embed_new_head_bound2.

Theorem embed_vm_halted_of_head_bounds :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (forall i, i <= m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < 256) ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base).
Proof.
  intros rows c0 Kw m Hhalt0 Hhaltm Hbefore Hmpos HheadBounds.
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
  assert (HKwbound : (Kw + 1 < 256)%nat).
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
        e_move e + Z.of_nat Kw) < 256).
  { exact (embed_new_head_bound2 rows c0 Kw m Hhalt0 Hbefore Hmpos HKwpos
      HheadBounds). }
  apply (vm_loop_init_halted_from_bounds emb Kw m Kw
    Hstate5 HhaltF HheadEq Htape8 ltac:(lia) ltac:(lia) Hslack Hnewbound).
  pose proof (every_zipper_run_has_address_refinement m cfg 0) as Hbis.
  destruct Hbis as [_ [Hh_m _]].
  unfold emb. rewrite <- Hh_m. exact Hhaltm.
Qed.

Print Assumptions embed_vm_halted_of_head_bounds.

(** ** Concrete head bounds for the embedded always-right run *)

Lemma always_right_head_bound_527 :
  0 < head_of (address_run 527 address_step_indexed
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0)) 128 /\
  head_of (address_run 527 address_step_indexed
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0)) 128 + 1 < 256.
Proof. vm_compute. split; lia. Qed.

Lemma always_right_cfg_halted_527 :
  c_halted (run 527 (lic_native_init always_right_rows
    lic_always_right_start 128)) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma always_right_cfg_not_halted_before :
  forall i, i < 527 ->
    c_halted (run i (lic_native_init always_right_rows
      lic_always_right_start 128)) = false.
Proof.
  intros i Hi.
  pose proof (every_zipper_run_has_address_refinement i
    (lic_native_init always_right_rows lic_always_right_start 128) 0)
    as Hbis.
  destruct Hbis as [_ [Hh_i _]].
  rewrite Hh_i.
  destruct (Nat.eq_dec i 526) as [Hi526 | HiNot].
  - subst i. exact always_right_not_halted_526.
  - destruct (ok_run_run_bounds 526
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0) 128 128
      ltac:(unfold embed_config; cbn [a_state];
        unfold lic_native_init; cbn [lic_halted];
        unfold lic_q5_encode, book_q5_raw;
        vm_compute; lia)
      (lic_native_init_tape_lt8 always_right_rows lic_always_right_start
        128 eq_refl)
      ltac:(unfold embed_config; cbn [a_halted];
        unfold lic_native_init; cbn [lic_halted];
        unfold lic_q5_encode, book_q5_raw; apply cfg_ml_halted)
      ltac:(unfold embed_config; cbn [a_head]; lia)
      ltac:(lia) ltac:(lia) always_right_ok_run_526 i ltac:(lia))
      as [_ [_ Hthird]].
    destruct (Hthird ltac:(lia)) as [Hh _]. exact Hh.
Qed.

Theorem always_right_vm_halted_527_v2 :
  nan16_vm_halted
    (vm_run 527
      (vm_of_lp_loop_init
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0) 128 527 128)
      fixture_table fixture_table_base).
Proof.
  apply (embed_vm_halted_of_head_bounds always_right_rows
    lic_always_right_start 128 527 eq_refl always_right_cfg_halted_527
    always_right_cfg_not_halted_before).
  - lia.
  - intros i Hi.
    destruct (Nat.eq_dec i 527) as [Hi527 | HiNot].
    + subst i. exact always_right_head_bound_527.
    + destruct (ok_run_run_bounds 526
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0) 128 128
        ltac:(unfold embed_config; cbn [a_state];
          unfold lic_native_init; cbn [lic_halted];
          unfold lic_q5_encode, book_q5_raw;
          vm_compute; lia)
        (lic_native_init_tape_lt8 always_right_rows lic_always_right_start
          128 eq_refl)
        ltac:(unfold embed_config; cbn [a_halted];
          unfold lic_native_init; cbn [lic_halted];
          unfold lic_q5_encode, book_q5_raw; apply cfg_ml_halted)
        ltac:(unfold embed_config; cbn [a_head]; lia)
        ltac:(lia) ltac:(lia) always_right_ok_run_526 i ltac:(lia))
        as [B1 [B2 _]].
      split; lia.
Qed.

Print Assumptions always_right_vm_halted_527_v2.

(** ** Both VMs halt under actual head-position bounds *)

Theorem embed_both_vms_halted_of_head_bounds :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (forall i, i <= m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < 256) ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros rows c0 Kw m Hhalt0 Hhaltm Hbefore Hmpos HheadBounds.
  set (cfg := lic_native_init rows c0 Kw).
  set (emb := embed_config cfg 0).
  assert (Hlp : nan16_vm_halted
      (vm_run m (vm_of_lp_loop_init emb Kw m Kw)
        fixture_table fixture_table_base)).
  { exact (embed_vm_halted_of_head_bounds rows c0 Kw m Hhalt0 Hhaltm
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

Print Assumptions embed_both_vms_halted_of_head_bounds.

(** ** Existence form under head-position bounds *)

Theorem embed_lic_eventually_both_vms_halted_headbounds :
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
      (forall i, i <= m ->
        0 < head_of (address_run i address_step_indexed
            (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
        head_of (address_run i address_step_indexed
            (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < 256)) ->
    exists Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
            Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hsrc Hbound.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [HnotHaltm Hbefore]]]]]].
  exists Kw, m. split; [exact HmKw|].
  exact (embed_both_vms_halted_of_head_bounds rows c0 Kw m Hhalt0 Hhaltm
    Hbefore Hmpos (Hbound Kw m HmKw Hhaltm Hbefore)).
Qed.

Print Assumptions embed_lic_eventually_both_vms_halted_headbounds.

(** ** Exact head displacement via left-list lengths *)

Fixpoint left_empty_count (i : nat) (cfg : Config) : nat :=
  match i with
  | 0%nat => 0%nat
  | S n =>
      if c_halted cfg then 0%nat
      else match find_entry (c_state cfg) (read (c_tape cfg)) with
           | Some e =>
               (if (Datatypes.length (t_left (c_tape cfg)) =? 0)%nat &&
                   (e_move e =? (-1))%Z then 1%nat else 0%nat) +
               left_empty_count n (step cfg)
           | None => left_empty_count n (step cfg)
           end
  end.

Lemma left_empty_count_halted :
  forall i cfg, c_halted cfg = true -> left_empty_count i cfg = 0%nat.
Proof.
  intros i cfg H. destruct i as [|i']; cbn [left_empty_count].
  - reflexivity.
  - rewrite H. reflexivity.
Qed.

Theorem embed_head_displacement_formula :
  forall i cfg c,
    config_bisim cfg c ->
    (a_head (address_run i address_step_indexed c) - a_head c =
     (Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) -
      Z.of_nat (Datatypes.length (t_left (c_tape cfg))) -
      Z.of_nat (left_empty_count i cfg))%Z)%Z.
Proof.
  induction i as [|i IH]; intros cfg c Hsim.
  - cbn [address_run run left_empty_count]. lia.
  - pose proof Hsim as Hsim0.
    destruct Hsim as [Hs [Hh Htape]].
    destruct (c_halted cfg) eqn:Ehcfg.
    + assert (Hhaltc : a_halted c = true) by (symmetry; exact Hh).
      assert (HrunC : run (S i) cfg = cfg).
      { cbn [run]. rewrite Ehcfg. reflexivity. }
      assert (HrunA : address_run (S i) address_step_indexed c = c).
      { cbn [address_run]. rewrite Hhaltc. reflexivity. }
      rewrite HrunC, HrunA.
      rewrite (left_empty_count_halted (S i) cfg Ehcfg). lia.
    + assert (Hhaltc : a_halted c = false).
      { destruct (a_halted c) eqn:Ehc.
        - congruence.
        - reflexivity. }
      assert (Hread : read (c_tape cfg) = a_tape c (a_head c)).
      { exact (tape_bisim_read (c_tape cfg) (a_head c) (a_tape c) Htape). }
      assert (HfindEq : find_entry (a_state c) (a_tape c (a_head c)) =
          find_entry (c_state cfg) (read (c_tape cfg))).
      { rewrite <- Hs, <- Hread. reflexivity. }
      assert (Hsim' : config_bisim (step cfg)
          (address_step_indexed c)).
      { exact (zipper_address_step_bisim cfg c Hsim0). }
      pose proof (IH (step cfg) (address_step_indexed c) Hsim') as HIH.
      assert (HrunC : run (S i) cfg = run i (step cfg)).
      { cbn [run]. rewrite Ehcfg. reflexivity. }
      assert (HrunA : address_run (S i) address_step_indexed c =
          address_run i address_step_indexed (address_step_indexed c)).
      { cbn [address_run]. rewrite Hhaltc. reflexivity. }
      rewrite HrunC, HrunA.
      destruct (find_entry (c_state cfg) (read (c_tape cfg)))
        as [e|] eqn:Ef.
      * assert (Hin : In e minsky_entries).
        { unfold find_entry in HfindEq.
          destruct (andb (Nat.ltb (a_state c) 23)
                      (Nat.ltb (a_tape c (a_head c)) 8)) eqn:Ec;
            try rewrite Ec in HfindEq;
            [eapply nth_error_In; exact HfindEq | discriminate HfindEq]. }
        assert (HstepHead : a_head (address_step_indexed c) =
            (a_head c + e_move e)%Z).
        { change (address_step_indexed c) with
            (address_step_with find_entry c).
          apply (address_step_head c e Hhaltc).
          exact HfindEq. }
        assert (HtapeStep : c_tape (step cfg) =
            move_tape (write (c_tape cfg) (e_write e)) (e_move e)).
        { unfold step. rewrite Ehcfg, Ef.
          destruct (e_halt e); reflexivity. }
        assert (Hcount : left_empty_count (S i) cfg =
            (if (Datatypes.length (t_left (c_tape cfg)) =? 0)%nat &&
                (e_move e =? (-1))%Z then 1%nat else 0%nat) +
            left_empty_count i (step cfg)).
        { cbn [left_empty_count]. rewrite Ehcfg, Ef. reflexivity. }
        rewrite Hcount.
        rewrite HstepHead in HIH.
        destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]].
        -- assert (HlenStep : Datatypes.length (t_left (c_tape (step cfg))) =
               (Datatypes.length (t_left (c_tape cfg)) - 1)%nat).
           { rewrite HtapeStep, Hm.
             unfold move_tape, move_left, write.
             destruct (t_left (c_tape cfg)) as [|x xs]; simpl; lia. }
           assert (Hind : (if (Datatypes.length (t_left (c_tape cfg)) =? 0)%nat &&
                (e_move e =? (-1))%Z then 1%nat else 0%nat) =
               (if (Datatypes.length (t_left (c_tape cfg)) =? 0)%nat
                then 1%nat else 0%nat)).
           { rewrite Hm.
             destruct (Datatypes.length (t_left (c_tape cfg)) =? 0)%nat;
               reflexivity. }
           rewrite Hind in *.
           destruct (Datatypes.length (t_left (c_tape cfg))) eqn:ELen;
             cbn [Nat.eqb]; lia.
        -- assert (HlenStep : Datatypes.length (t_left (c_tape (step cfg))) =
               Datatypes.length (t_left (c_tape cfg))).
           { rewrite HtapeStep, Hm.
             unfold move_tape, write. cbn [Z.eqb t_left]. reflexivity. }
           assert (Hind : (if (Datatypes.length (t_left (c_tape cfg)) =? 0)%nat &&
                (e_move e =? (-1))%Z then 1%nat else 0%nat) = 0%nat).
           { rewrite Hm.
             destruct (Datatypes.length (t_left (c_tape cfg)) =? 0)%nat;
               reflexivity. }
           rewrite Hind in *. lia.
        -- assert (HlenStep : Datatypes.length (t_left (c_tape (step cfg))) =
               (Datatypes.length (t_left (c_tape cfg)) + 1)%nat).
           { rewrite HtapeStep, Hm.
             unfold move_tape, move_right, write.
             destruct (t_right (c_tape cfg)) as [|y ys]; simpl; lia. }
           assert (Hind : (if (Datatypes.length (t_left (c_tape cfg)) =? 0)%nat &&
                (e_move e =? (-1))%Z then 1%nat else 0%nat) = 0%nat).
           { rewrite Hm.
             destruct (Datatypes.length (t_left (c_tape cfg)) =? 0)%nat;
               reflexivity. }
           rewrite Hind in *. lia.
      * assert (HstepC : address_step_indexed c = address_halt c).
        { unfold address_step_indexed, address_step_with.
          rewrite Hhaltc.
          rewrite HfindEq. reflexivity. }
        assert (HstepCfg : step cfg = halt cfg).
        { unfold step. rewrite Ehcfg, Ef. reflexivity. }
        rewrite HstepC in HIH.
        rewrite HstepCfg in HIH.
        assert (Hcount0 : left_empty_count i (step cfg) = 0%nat).
        { apply left_empty_count_halted. rewrite HstepCfg. reflexivity. }
        assert (Hcount : left_empty_count (S i) cfg = 0%nat).
        { cbn [left_empty_count]. rewrite Ehcfg, Ef.
          exact Hcount0. }
        rewrite Hcount in *.
        assert (HheadHalt : a_head (address_halt c) = a_head c)
          by reflexivity.
        assert (HlenHalt : t_left (c_tape (halt cfg)) = t_left (c_tape cfg))
          by reflexivity.
        rewrite HheadHalt in HIH. rewrite HlenHalt in HIH.
        rewrite HstepCfg in Hcount0.
        rewrite HstepC, HstepCfg. lia.
Qed.

Print Assumptions embed_head_displacement_formula.

Corollary embed_head_le_left_length :
  forall i cfg,
    (a_head (address_run i address_step_indexed
       (embed_config cfg 0)) <=
     Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))))%Z.
Proof.
  intros i cfg.
  pose proof (embed_head_displacement_formula i cfg
    (embed_config cfg 0) (embed_config_bisim cfg 0)) as Hf.
  assert (HaHeadEmb : a_head (embed_config cfg 0) = 0%Z) by reflexivity.
  rewrite HaHeadEmb in Hf. lia.
Qed.

Print Assumptions embed_head_le_left_length.

(** ** Head-position bounds from numeric displacement bounds *)

Lemma embed_head_bounds_of_numconds :
  forall cfg Kw m i,
    a_state (embed_config cfg 0) < 23 ->
    (forall z, a_tape (embed_config cfg 0) z < 8) ->
    (i <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < 256)%nat ->
    0 < head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw /\
    head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw + 1 < 256.
Proof.
  intros cfg Kw m i Hst Hsym Hi HmKw Hsum.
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

Print Assumptions embed_head_bounds_of_numconds.

Lemma lic_native_init_head_bounds_of_numconds :
  forall rows c0 Kw m i,
    lic_halted c0 = false ->
    (i <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < 256)%nat ->
    0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
    head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < 256.
Proof.
  intros rows c0 Kw m i Hhalt0 Hi HmKw Hsum.
  assert (Hcfgstate :
      c_state (lic_native_init rows c0 Kw) = 5).
  { unfold lic_native_init. rewrite Hhalt0.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_state. }
  apply (embed_head_bounds_of_numconds
    (lic_native_init rows c0 Kw) Kw m i).
  - unfold embed_config. cbn [a_state]. rewrite Hcfgstate. lia.
  - exact (lic_native_init_tape_lt8 rows c0 Kw Hhalt0).
  - exact Hi.
  - exact HmKw.
  - exact Hsum.
Qed.

Print Assumptions lic_native_init_head_bounds_of_numconds.

Theorem embed_both_vms_halted_of_numconds :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < 256)%nat ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros rows c0 Kw m Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum.
  exact (embed_both_vms_halted_of_head_bounds rows c0 Kw m Hhalt0 Hhaltm
    Hbefore Hmpos
    (fun i Hi => lic_native_init_head_bounds_of_numconds rows c0 Kw m i
      Hhalt0 Hi HmKw Hsum)).
Qed.

Print Assumptions embed_both_vms_halted_of_numconds.

Theorem embed_lic_eventually_both_vms_halted_numconds :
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
      (m < Kw)%nat /\ (Kw + m + 1 < 256)%nat) ->
    exists Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
            Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hsrc Hnum.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [_ Hbefore]]]]]].
  destruct (Hnum Kw m HmKw Hhaltm Hbefore) as [HmKw' Hsum].
  exists Kw, m. split; [exact HmKw|].
  exact (embed_both_vms_halted_of_numconds rows c0 Kw m Hhalt0 Hhaltm
    Hbefore Hmpos HmKw' Hsum).
Qed.

Print Assumptions embed_lic_eventually_both_vms_halted_numconds.

(** ** Head-position bounds from zipper left-length facts *)

Lemma embed_head_bounds_of_lenbounds :
  forall cfg Kw i,
    (Z.of_nat (Datatypes.length (t_left (c_tape cfg))) <
     Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) -
     Z.of_nat (left_empty_count i cfg) + Z.of_nat Kw)%Z ->
    (Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) -
     Z.of_nat (left_empty_count i cfg) + Z.of_nat Kw <=
     254 + Z.of_nat (Datatypes.length (t_left (c_tape cfg))))%Z ->
    0 < head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw /\
    head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw + 1 < 256.
Proof.
  intros cfg Kw i Hlo Hhi.
  pose proof (embed_head_displacement_formula i cfg
    (embed_config cfg 0) (embed_config_bisim cfg 0)) as Hf.
  assert (HaHeadEmb : a_head (embed_config cfg 0) = 0%Z) by reflexivity.
  rewrite HaHeadEmb in Hf.
  unfold head_of.
  pose proof (Z2Nat.id
    (a_head (address_run i address_step_indexed (embed_config cfg 0)) +
     Z.of_nat Kw) ltac:(lia)) as Hid.
  split; lia.
Qed.

Print Assumptions embed_head_bounds_of_lenbounds.

Theorem embed_both_vms_halted_of_lenbounds :
  forall rows c0 Kw m,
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
       254 + Z.of_nat (Datatypes.length
          (t_left (c_tape (lic_native_init rows c0 Kw)))))%Z) ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros rows c0 Kw m Hhalt0 Hhaltm Hbefore Hmpos Hlen.
  exact (embed_both_vms_halted_of_head_bounds rows c0 Kw m Hhalt0 Hhaltm
    Hbefore Hmpos
    (fun i Hi => embed_head_bounds_of_lenbounds
      (lic_native_init rows c0 Kw) Kw i
      (proj1 (Hlen i Hi)) (proj2 (Hlen i Hi)))).
Qed.

Print Assumptions embed_both_vms_halted_of_lenbounds.

Theorem embed_lic_eventually_both_vms_halted_lenbounds :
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
         254 + Z.of_nat (Datatypes.length
            (t_left (c_tape (lic_native_init rows c0 Kw)))))%Z)) ->
    exists Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
            Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hsrc Hbound.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [_ Hbefore]]]]]].
  exists Kw, m. split; [exact HmKw|].
  exact (embed_both_vms_halted_of_lenbounds rows c0 Kw m Hhalt0 Hhaltm
    Hbefore Hmpos (Hbound Kw m HmKw Hhaltm Hbefore)).
Qed.

Print Assumptions embed_lic_eventually_both_vms_halted_lenbounds.

(** ** Bound on left-empty moves *)

Lemma left_empty_count_le :
  forall i cfg, (left_empty_count i cfg <= i)%nat.
Proof.
  induction i as [|i IH]; intros cfg.
  - cbn [left_empty_count]. lia.
  - pose proof (IH (step cfg)) as HIH.
    cbn [left_empty_count].
    destruct (c_halted cfg) eqn:Eh.
    + change (0 <= S i)%nat. lia.
    + destruct (find_entry (c_state cfg) (read (c_tape cfg))) as [e|] eqn:Ef.
      * change ((if (Datatypes.length (t_left (c_tape cfg)) =? 0)%nat &&
                    (e_move e =? (-1))%Z then 1%nat else 0%nat) +
                left_empty_count i (step cfg) <= S i)%nat.
        destruct ((Datatypes.length (t_left (c_tape cfg)) =? 0)%nat &&
                    (e_move e =? (-1))%Z); lia.
      * change (left_empty_count i (step cfg) <= S i)%nat. lia.
Qed.

Print Assumptions left_empty_count_le.

(** ** Z form of head-position bounds *)

Lemma head_of_bounds_to_Z :
  forall c Kw,
    0 < head_of c Kw ->
    head_of c Kw + 1 < 256 ->
    (1 <= a_head c + Z.of_nat Kw)%Z /\
    (a_head c + Z.of_nat Kw <= 254)%Z.
Proof.
  intros c Kw H1 H2.
  assert (Hzpos : (0 < a_head c + Z.of_nat Kw)%Z).
  { destruct (Z.le_gt_cases (a_head c + Z.of_nat Kw) 0) as [Hz|Hz]; [|lia].
    exfalso. unfold head_of in H1.
    destruct ((a_head c + Z.of_nat Kw)%Z) as [|p|p] eqn:Ez.
    - cbn [Z.to_nat] in H1. lia.
    - lia.
    - cbn [Z.to_nat] in H1. lia. }
  unfold head_of in H1, H2.
  pose proof (Z2Nat.id (a_head c + Z.of_nat Kw) ltac:(lia)) as Hid.
  split; lia.
Qed.

Print Assumptions head_of_bounds_to_Z.

Lemma always_right_lenbounds_to_527 :
  forall i, (i <= 527)%nat ->
    (Z.of_nat (Datatypes.length
        (t_left (c_tape (lic_native_init always_right_rows
          lic_always_right_start 128)))) <
     Z.of_nat (Datatypes.length
        (t_left (c_tape (run i (lic_native_init always_right_rows
          lic_always_right_start 128))))) -
     Z.of_nat (left_empty_count i (lic_native_init always_right_rows
          lic_always_right_start 128)) + Z.of_nat 128)%Z /\
    (Z.of_nat (Datatypes.length
        (t_left (c_tape (run i (lic_native_init always_right_rows
          lic_always_right_start 128))))) -
     Z.of_nat (left_empty_count i (lic_native_init always_right_rows
          lic_always_right_start 128)) + Z.of_nat 128 <=
     254 + Z.of_nat (Datatypes.length
        (t_left (c_tape (lic_native_init always_right_rows
          lic_always_right_start 128)))))%Z.
Proof.
  intros i Hi.
  assert (Hb : 0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0)) 128 /\
      head_of (address_run i address_step_indexed
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0)) 128 + 1 < 256).
  { destruct (Nat.eq_dec i 527) as [Hi527 | HiNot].
    - subst i. exact always_right_head_bound_527.
    - destruct (ok_run_run_bounds 526
        (embed_config (lic_native_init always_right_rows
          lic_always_right_start 128) 0) 128 128
        ltac:(unfold embed_config; cbn [a_state];
          unfold lic_native_init; cbn [lic_halted];
          unfold lic_q5_encode, book_q5_raw;
          vm_compute; lia)
        (lic_native_init_tape_lt8 always_right_rows lic_always_right_start
          128 eq_refl)
        ltac:(unfold embed_config; cbn [a_halted];
          unfold lic_native_init; cbn [lic_halted];
          unfold lic_q5_encode, book_q5_raw; apply cfg_ml_halted)
        ltac:(unfold embed_config; cbn [a_head]; lia)
        ltac:(lia) ltac:(lia) always_right_ok_run_526 i ltac:(lia))
        as [B1 [B2 _]].
      split; lia. }
  destruct Hb as [Hb1 Hb2].
  destruct (head_of_bounds_to_Z
    (address_run i address_step_indexed
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0)) 128 Hb1 Hb2) as [Hz1 Hz2].
  pose proof (embed_head_displacement_formula i
    (lic_native_init always_right_rows lic_always_right_start 128)
    (embed_config (lic_native_init always_right_rows
      lic_always_right_start 128) 0)
    (embed_config_bisim _ _)) as Hf.
  assert (HaHeadEmb :
      a_head (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0) = 0%Z) by reflexivity.
  rewrite HaHeadEmb in Hf.
  split; lia.
Qed.

Print Assumptions always_right_lenbounds_to_527.

Theorem always_right_both_vms_halted_lenbounds :
  nan16_vm_halted
    (vm_run 527
      (vm_of_lp_loop_init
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
  exact (embed_both_vms_halted_of_lenbounds always_right_rows
    lic_always_right_start 128 527 eq_refl always_right_cfg_halted_527
    always_right_cfg_not_halted_before ltac:(lia)
    always_right_lenbounds_to_527).
Qed.

Print Assumptions always_right_both_vms_halted_lenbounds.

(** ** Unconditional head displacement bounds *)

Lemma address_step_indexed_head_le :
  forall c,
    (a_head (address_step_indexed c) <= a_head c + 1)%Z.
Proof.
  intro c. unfold address_step_indexed, address_step_with.
  destruct (a_halted c) eqn:Eh.
  - cbn. lia.
  - destruct (find_entry (a_state c) (a_tape c (a_head c)))
      as [e|] eqn:El.
    + destruct (find_entry_move_allowed _ _ _ El) as [-> | [-> | ->]];
        cbn; lia.
    + cbn. lia.
Qed.

Print Assumptions address_step_indexed_head_le.

Lemma address_run_head_le :
  forall fuel c,
    (a_head (address_run fuel address_step_indexed c) <=
     a_head c + Z.of_nat fuel)%Z.
Proof.
  induction fuel as [|n IH]; intro c.
  - cbn. lia.
  - cbn [address_run].
    destruct (a_halted c) eqn:Eh.
    + rewrite Nat2Z.inj_succ. lia.
    + pose proof (IH (address_step_indexed c)) as Hrec.
      pose proof (address_step_indexed_head_le c) as Hstep.
      rewrite Nat2Z.inj_succ. lia.
Qed.

Print Assumptions address_run_head_le.

Lemma embed_head_bounds_of_numconds_uncond :
  forall cfg Kw m i,
    (i <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < 256)%nat ->
    0 < head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw /\
    head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw + 1 < 256.
Proof.
  intros cfg Kw m i Hi HmKw Hsum.
  set (emb := embed_config cfg 0).
  pose proof (address_run_head_ge i emb) as D2.
  pose proof (address_run_head_le i emb) as D1.
  assert (HaHeadEmb : a_head emb = 0%Z) by reflexivity.
  unfold head_of.
  pose proof (Z2Nat.id
    (a_head (address_run i address_step_indexed emb) + Z.of_nat Kw)
    ltac:(lia)) as Hid.
  split; lia.
Qed.

Print Assumptions embed_head_bounds_of_numconds_uncond.

Lemma lic_native_init_head_bounds_of_numconds_uncond :
  forall rows c0 Kw m i,
    (i <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < 256)%nat ->
    0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw /\
    head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < 256.
Proof.
  intros rows c0 Kw m i Hi HmKw Hsum.
  exact (embed_head_bounds_of_numconds_uncond
    (lic_native_init rows c0 Kw) Kw m i Hi HmKw Hsum).
Qed.

Print Assumptions lic_native_init_head_bounds_of_numconds_uncond.

Theorem embed_both_vms_halted_of_numconds_uncond :
  forall rows c0 Kw m,
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m < Kw)%nat ->
    (Kw + m + 1 < 256)%nat ->
    nan16_vm_halted
      (vm_run m
        (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros rows c0 Kw m Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum.
  exact (embed_both_vms_halted_of_head_bounds rows c0 Kw m Hhalt0 Hhaltm
    Hbefore Hmpos
    (fun i Hi => lic_native_init_head_bounds_of_numconds_uncond rows c0 Kw m i
      Hi HmKw Hsum)).
Qed.

Print Assumptions embed_both_vms_halted_of_numconds_uncond.

Lemma left_len_sub_count_bounds :
  forall i cfg,
    (Z.of_nat (Datatypes.length (t_left (c_tape cfg))) - Z.of_nat i <=
     Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) -
     Z.of_nat (left_empty_count i cfg))%Z /\
    (Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) -
     Z.of_nat (left_empty_count i cfg) <=
     Z.of_nat (Datatypes.length (t_left (c_tape cfg))) + Z.of_nat i)%Z.
Proof.
  intros i cfg.
  pose proof (embed_head_displacement_formula i cfg
    (embed_config cfg 0) (embed_config_bisim cfg 0)) as Hf.
  assert (HaHeadEmb : a_head (embed_config cfg 0) = 0%Z) by reflexivity.
  rewrite HaHeadEmb in Hf.
  pose proof (address_run_head_ge i (embed_config cfg 0)) as D2.
  pose proof (address_run_head_le i (embed_config cfg 0)) as D1.
  rewrite HaHeadEmb in D1, D2.
  split; lia.
Qed.

Print Assumptions left_len_sub_count_bounds.

Lemma left_length_run_bounds :
  forall i cfg,
    (Z.of_nat (Datatypes.length (t_left (c_tape cfg))) - Z.of_nat i <=
     Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))))%Z /\
    (Z.of_nat (Datatypes.length (t_left (c_tape (run i cfg)))) <=
     Z.of_nat (Datatypes.length (t_left (c_tape cfg))) +
     2 * Z.of_nat i)%Z.
Proof.
  intros i cfg.
  destruct (left_len_sub_count_bounds i cfg) as [Hlo Hhi].
  pose proof (left_empty_count_le i cfg) as Hc.
  split; lia.
Qed.

Print Assumptions left_length_run_bounds.

Theorem embed_lic_eventually_both_vms_halted_numconds_uncond :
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
      (m < Kw)%nat /\ (Kw + m + 1 < 256)%nat) ->
    exists Kw m,
      (m <= Kw)%nat /\
      nan16_vm_halted
        (vm_run m
          (vm_of_lp_loop_init (embed_config (lic_native_init rows c0 Kw) 0)
            Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw (embed_config (lic_native_init rows c0 Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init rows c0 Kw) 0)) = true.
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hsrc Hnum.
  destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
    Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [_ Hbefore]]]]]].
  destruct (Hnum Kw m HmKw Hhaltm Hbefore) as [HmKw' Hsum].
  exists Kw, m. split; [exact HmKw|].
  exact (embed_both_vms_halted_of_numconds_uncond rows c0 Kw m Hhalt0 Hhaltm
    Hbefore Hmpos HmKw' Hsum).
Qed.

Print Assumptions embed_lic_eventually_both_vms_halted_numconds_uncond.

(** ** Left length of encodings *) 

Lemma cfg_ml_left_length :
  forall q L R,
    Datatypes.length (t_left (c_tape (cfg_ml q L R))) =
    (Datatypes.length L - 1)%nat.
Proof.
  intros q L R. unfold cfg_ml.
  destruct L as [|x xs];
    cbn [t_left c_tape entry_config Datatypes.length]; lia.
Qed.

Print Assumptions cfg_ml_left_length.

Lemma lic_q5_encode_left_length :
  forall lo c rows tail,
    Datatypes.length (t_left (c_tape (lic_q5_encode lo c rows tail))) =
    (Datatypes.length (raw_buf c) + Datatypes.length (lic_state c) +
     Datatypes.length (raw_ptape_prefix c lo) + 2)%nat.
Proof.
  intros lo c rows tail.
  unfold lic_q5_encode, book_q5_raw.
  rewrite cfg_ml_left_length.
  rewrite !app_length, !rev_length, !app_length, !map_length.
  cbn [Datatypes.length].
  rewrite rev_length.
  lia.
Qed.

Print Assumptions lic_q5_encode_left_length.

Lemma lic_q5_encode_left_length_Z :
  forall lo c rows tail,
    (lic_head c <= lic_R c)%Z ->
    (lo < lic_head c)%Z ->
    (Z.of_nat (Datatypes.length
        (t_left (c_tape (lic_q5_encode lo c rows tail)))) =
     Z.of_nat (Datatypes.length (lic_state c)) +
     (lic_R c - lic_head c) + (lic_head c - lo) + 1)%Z.
Proof.
  intros lo c rows tail Hle Hlo.
  rewrite lic_q5_encode_left_length.
  pose proof (raw_buf_length c Hle) as Hbuf.
  assert (Hpt : (Datatypes.length (raw_ptape_prefix c lo) + 1 =
                Z.to_nat (lic_head c - lo))%nat).
  { pose proof (raw_ptape_prefix_last c lo
      (raw_ptape_nonempty c lo Hlo)) as Hp.
    apply (f_equal (@Datatypes.length nat)) in Hp.
    rewrite app_length in Hp. cbn [Datatypes.length] in Hp.
    rewrite raw_ptape_length in Hp. exact Hp. }
  pose proof (Z2Nat.id (lic_R c - lic_head c) ltac:(lia)) as Hid1.
  pose proof (Z2Nat.id (lic_head c - lo) ltac:(lia)) as Hid2.
  lia.
Qed.

Print Assumptions lic_q5_encode_left_length_Z.

(** ** N-parameterized native state and bounded representation *)

Definition lp_nstateN (tn : nat) (L : LPState) (head : nat) : NState :=
  {| n_state := payload_word (mem_getN tn (lp_mem L) action_state_addr);
     n_head := head;
     n_halt := payload_word (mem_getN tn (lp_mem L) action_halt_addr);
     n_mem := fun a => payload_word (mem_getN tn (lp_mem L) a) |}.

Lemma lp_nstateN_256 :
  forall L head, lp_nstateN 256 L head = lp_nstate L head.
Proof.
  intros L head. unfold lp_nstateN, lp_nstate.
  rewrite !mem_getN_256. reflexivity.
Qed.

Definition nstate_window_rep_boundedN
    (tn table_base base K W : nat) (c : AddressConfig) (ns : NState) : Prop :=
  n_state ns = a_state c /\
  n_head ns = Z.to_nat (a_head c + Z.of_nat K) /\
  (0 <= a_head c + Z.of_nat K)%Z /\
  n_head ns < W /\
  n_halt ns = (if a_halted c then 1 else 0) /\
  n_mem ns action_halt_addr = (if a_halted c then 1 else 0) /\
  (forall z : Z, (0 <= z + Z.of_nat K)%Z ->
     Z.to_nat (z + Z.of_nat K) < W ->
     n_mem ns (win_addr base K z) = a_tape c z) /\
  table_mem_at table_base nan16_rows (n_mem ns).

Lemma nstate_window_rep_boundedN_256 :
  forall table_base base K W c ns,
    nstate_window_rep_boundedN 256 table_base base K W c ns <->
    nstate_window_rep_bounded table_base base K W c ns.
Proof.
  intros. unfold nstate_window_rep_boundedN,
    nstate_window_rep_bounded. tauto.
Qed.

Lemma nstate_window_rep_boundedN_read :
  forall tn table_base base K W c ns,
    nstate_window_rep_boundedN tn table_base base K W c ns ->
    n_mem ns (base + n_head ns) = a_tape c (a_head c).
Proof.
  intros tn table_base base K W c ns Hrep.
  destruct Hrep as [Hs [Hh [Hpos [Hb [_ [_ [Hwin _]]]]]]].
  assert (Hb' : Z.to_nat (a_head c + Z.of_nat K) < W)
    by (rewrite <- Hh; exact Hb).
  rewrite Hh.
  replace (base + Z.to_nat (a_head c + Z.of_nat K))
    with (win_addr base K (a_head c)) by reflexivity.
  apply Hwin; assumption.
Qed.

Print Assumptions lp_nstateN_256.
Print Assumptions nstate_window_rep_boundedN_256.
Print Assumptions nstate_window_rep_boundedN_read.

Lemma mem_getN_below :
  forall tn m a, a < tape_lo -> mem_getN tn m a = mem_get m a.
Proof.
  intros tn m a Ha. unfold mem_getN, mem_get.
  assert (E : (a <? tape_lo) = true) by (apply Nat.ltb_lt; exact Ha).
  rewrite E. reflexivity.
Qed.

Print Assumptions mem_getN_below.

Theorem loopframe_nstate_rep_boundedN :
  forall tn L c K m head W,
    (W <= tn)%nat ->
    head < W ->
    LoopFrame L c K m head ->
    WindowTapeWN tn (lp_mem L) c K W ->
    nstate_window_rep_boundedN tn fixture_table_base fixture_tape_base K W
      c (lp_nstateN tn L head).
Proof.
  intros tn L c K m head W HW HheadW Hfr HwinN.
  assert (HheadZ : (a_head c + Z.of_nat K)%Z = Z.of_nat head).
  { rewrite (lf_head_eq Hfr). lia. }
  assert (Hnstate :
      payload_word (mem_getN tn (lp_mem L) action_state_addr) = a_state c).
  { unfold payload_word.
    change (N.to_nat (word_payload (mem_getN tn (lp_mem L) 100)) =
      a_state c).
    rewrite mem_getN_below by (unfold tape_lo; lia).
    rewrite (lf_p100 Hfr). rewrite Nat2N.id. reflexivity. }
  assert (Hnhead : head = Z.to_nat (a_head c + Z.of_nat K)).
  { rewrite HheadZ. symmetry. apply Nat2Z.id. }
  assert (Hpos : (0 <= a_head c + Z.of_nat K)%Z).
  { rewrite HheadZ. apply Zle_0_nat. }
  assert (Hnhalt :
      payload_word (mem_getN tn (lp_mem L) action_halt_addr) =
      (if a_halted c then 1 else 0)).
  { unfold payload_word.
    change (N.to_nat (word_payload (mem_getN tn (lp_mem L) 102)) =
      (if a_halted c then 1 else 0)).
    rewrite mem_getN_below by (unfold tape_lo; lia).
    rewrite (lf_p102 Hfr), (lf_ahalted Hfr). reflexivity. }
  assert (Hwin : forall z : Z, (0 <= z + Z.of_nat K)%Z ->
      Z.to_nat (z + Z.of_nat K) < W ->
      (fun a => payload_word (mem_getN tn (lp_mem L) a))
        (win_addr fixture_tape_base K z) = a_tape c z).
  { intros z Hz Hlt.
    unfold payload_word.
    change (N.to_nat (word_payload
      (mem_getN tn (lp_mem L) (win_addr fixture_tape_base K z))) =
      a_tape c z).
    assert (Haddr : win_addr fixture_tape_base K z =
        tape_lo + Z.to_nat (z + Z.of_nat K)).
    { unfold win_addr, fixture_tape_base, tape_lo. reflexivity. }
    rewrite Haddr.
    rewrite (HwinN (Z.to_nat (z + Z.of_nat K)) Hlt).
    rewrite Nat2N.id.
    assert (HzK : (Z.of_nat (Z.to_nat (z + Z.of_nat K)) =
        z + Z.of_nat K)%Z) by (apply Z2Nat.id; exact Hz).
    rewrite HzK.
    replace (z + Z.of_nat K - Z.of_nat K)%Z with z by lia.
    reflexivity. }
  assert (Htable : table_mem_at fixture_table_base nan16_rows
      (fun a => payload_word (mem_getN tn (lp_mem L) a))).
  { intros i f Hi Hf.
    assert (Hi184 : i < 184).
    { rewrite <- nan16_rows_length. exact Hi. }
    assert (Hf8 : f < 8).
    { rewrite <- (nan16_rows_nth_len i Hi). exact Hf. }
    unfold payload_word.
    change (N.to_nat (word_payload
      (mem_getN tn (lp_mem L) (fixture_table_base + 8 * i + f))) =
      nth f (nth i nan16_rows []) 0).
    rewrite mem_getN_below by (unfold fixture_table_base, tape_lo; lia).
    rewrite (lf_table Hfr i Hi184 f Hf8).
    rewrite Nat2N.id.
    rewrite (fixture_table_eq_nan16_rows).
    reflexivity. }
  unfold nstate_window_rep_boundedN, lp_nstateN. cbn.
  repeat split; assumption.
Qed.

Print Assumptions loopframe_nstate_rep_boundedN.
