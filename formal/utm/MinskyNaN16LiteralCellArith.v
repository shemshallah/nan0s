(** * The arithmetic/back-edge half of one cell iteration *)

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
  MinskyNaN16LiteralReturn MinskyNaN16LiteralSelfTest
  MinskyNaN16LiteralCellCheck MinskyNaN16LiteralCellLoop
  MinskyNaN16LiteralCellStep.

Lemma dec22 : nth_error fixture_prog_full 22 = Some (pADD 3 3 13).
Proof. vm_compute. reflexivity. Qed.
Lemma dec23 : nth_error fixture_prog_full 23 = Some (pADD 4 4 13).
Proof. vm_compute. reflexivity. Qed.
Lemma dec24 : nth_error fixture_prog_full 24 = Some (pSUB 5 5 13).
Proof. vm_compute. reflexivity. Qed.
Lemma dec25 : nth_error fixture_prog_full 25 = Some (pJMP pNE 18).
Proof. vm_compute. reflexivity. Qed.

Lemma C4_regN_other :
  forall L i, i <> 1 -> i <> 2 ->
    lget_regN (lp_reg (C4 L)) i = lget_regN (lp_reg L) i.
Proof.
  intros L i H1 H2.
  unfold C4, C3, C2.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq (C1 L) 2 4 0 i) by lia.
  unfold C1.
  rewrite (lp_exec_ld_regN_neq L 1 3 0 i) by lia.
  reflexivity.
Qed.

Definition A1 (L : LPState) : LPState := lp_exec (C4 L) (pADD 3 3 13).
Definition A2 (L : LPState) : LPState := lp_exec (A1 L) (pADD 4 4 13).
Definition A3 (L : LPState) : LPState := lp_exec (A2 L) (pSUB 5 5 13).
Definition A4 (L : LPState) : LPState := lp_exec (A3 L) (pJMP pNE 18).

Print Assumptions C4_regN_other.
