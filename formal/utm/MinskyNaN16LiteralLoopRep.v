(** * Bounded native representation of a literal loop frame

    A [LoopFrame] stores the control cells, the 256-cell tape window and
    the table.  We project it to an [NState] and prove the finite-window
    version of [nstate_window_rep].  This is the representation bridge
    consumed by the bounded-window universality lift. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralLoader MinskyNaN16LiteralStaticSafety
  MinskyNaN16RunConcrete MinskyNaN16Run MinskyNaN16Action MinskyNaN16StepSpec
  MinskyAddressRefinement MinskyNaN16Window MinskyNaN16AddressStep
  MinskyNaN16LiteralValue MinskyTableData MinskyTable MinskyNaN16Lookup
  MinskyNaN16LiteralScan MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralScanGeneric MinskyNaN16LiteralBody
  MinskyNaN16LiteralTableLink MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralBodyStep
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralLoopSafe MinskyNaN16Universality.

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

Lemma payload_word_of_nat :
  forall n : nat,
    payload_word (nan_mkwordN (N.of_nat n) 10) = n.
Proof.
  intro n. unfold payload_word.
  rewrite (word_payload_nan_mkwordN (N.of_nat n) 10 ltac:(VM_compute; reflexivity)).
  rewrite Nat2N.id. reflexivity.
Qed.

Theorem loopframe_nstate_rep_bounded :
  forall L c K head,
    LoopFrame L c K 1 head ->
    nstate_window_rep_bounded fixture_table_base fixture_tape_base K 256
      c (lp_nstate L head).
Proof.
  intros L c K head Hfr.
  unfold nstate_window_rep_bounded, lp_nstate. cbn [n_state n_head n_halt n_mem].
  assert (HheadZ : a_head c + Z.of_nat K = Z.of_nat head).
  { rewrite (lf_head_eq Hfr). lia. }
  assert (Hstate : payload_word (mem_get (lp_mem L) action_state_addr) = a_state c).
  { unfold payload_word.
    change (N.to_nat (word_payload (mem_get (lp_mem L) 100)) = a_state c).
    rewrite (lf_p100 Hfr). rewrite Nat2N.id. reflexivity. }
  assert (Hhalt : payload_word (mem_get (lp_mem L) action_halt_addr) =
      (if a_halted c then 1 else 0)).
  { unfold payload_word.
    change (N.to_nat (word_payload (mem_get (lp_mem L) 102)) =
      (if a_halted c then 1 else 0)).
    rewrite (lf_p102 Hfr), (lf_ahalted Hfr). reflexivity. }
  split; [exact Hstate|].
  split.
  - rewrite HheadZ. apply Nat2Z.id.
  - split.
    + rewrite HheadZ. apply Zle_0_nat.
    + split.
      * rewrite HheadZ. rewrite Nat2Z.id. exact (lf_head_bound Hfr).
      * split; [exact Hhalt|].
        split.
        -- change (payload_word (mem_get (lp_mem L) action_halt_addr) =
             (if a_halted c then 1 else 0)).
           exact Hhalt.
        -- split.
           ++ intros z Hz Hlt.
              unfold payload_word.
              change (N.to_nat (word_payload
                (mem_get (lp_mem L) (win_addr fixture_tape_base K z))) =
                a_tape c z).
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
              rewrite HzK. lia.
           ++ intros i f Hi Hf.
              unfold payload_word.
              change (N.to_nat (word_payload
                (mem_get (lp_mem L) (fixture_table_base + 8 * i + f))) =
                nth f (nth i nan16_rows []) 0).
              assert (Hi184 : i < 184) by
                (rewrite <- nan16_rows_length; exact Hi).
              rewrite (lf_table Hfr i Hi184).
              rewrite Nat2N.id.
              rewrite (fixture_table_eq_nan16_rows). reflexivity.
Qed.

Print Assumptions loopframe_nstate_rep_bounded.
