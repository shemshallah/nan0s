(** * The 73 self-test tape cells *)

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
  MinskyNaN16LiteralLoopHalt MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralSetup MinskyNaN16LiteralFixture
  MinskyNaN16LiteralReturn MinskyNaN16LiteralSelfTest.

Definition fixture_final_config : AddressConfig :=
  address_run 100 address_step_indexed initial_address_config.

Definition selftest_cells_ok (c : AddressConfig) : bool :=
  forallb (fun k =>
      N.eqb (N.of_nat (a_tape c (Z.of_nat k)))
        (word_payload (mem_get reset_mem (1576 + k))))
    (seq 0 73).

Lemma selftest_cells_ok_final :
  selftest_cells_ok fixture_final_config = true.
Proof. vm_compute. reflexivity. Qed.

Lemma selftest_cells_eq :
  forall k, k < 73 ->
    N.of_nat (a_tape fixture_final_config (Z.of_nat k)) =
    word_payload (mem_get reset_mem (1576 + k)).
Proof.
  intros k Hk.
  pose proof selftest_cells_ok_final as Hcells.
  unfold selftest_cells_ok in Hcells.
  pose proof (forallb_forall_in nat
    (fun k0 =>
      N.eqb (N.of_nat (a_tape fixture_final_config (Z.of_nat k0)))
        (word_payload (mem_get reset_mem (1576 + k0))))
    (seq 0 73) Hcells k
    ltac:(apply in_seq; lia)) as H.
  exact (proj1 (N.eqb_eq _ _) H).
Qed.

Print Assumptions selftest_cells_ok_final.
Print Assumptions selftest_cells_eq.
