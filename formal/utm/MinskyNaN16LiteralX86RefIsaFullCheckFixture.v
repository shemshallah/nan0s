(** * Full-fixture instance of the combined reference checker

    Evaluates the combined checker [x64_embedded_full_check] on the
    complete 21,025-step fixture reset run by computation, recovers the
    underlying coupled-hardware and reference-shadow checkers through
    prefix restriction, and pairs the result with the fixture
    reference/hardware halted certificate. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX86RefIsaBlock
  MinskyNaN16LiteralX86RefIsaControl MinskyNaN16LiteralX86RefIsaHwrLp
  MinskyNaN16LiteralX86RefIsaCapstone
  MinskyNaN16LiteralX86RefIsaInitial
  MinskyNaN16LiteralX86RefIsaEmbedded
  MinskyNaN16LiteralX86RefIsaFixture
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RelocFixtureRun MinskyNaN16LiteralX86FullRun
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Universality
  MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralRun MinskyNaN16Action.

Open Scope nat_scope.

Lemma x64_embedded_full_check_of_components :
  forall tn fuel L stack zk ck,
    x64_hwr_lp_ok_check tn fixture_prog_full fuel L stack = true ->
    x64_ref_lp_shadow_check tn fixture_prog_full fuel L stack zk ck = true ->
    x64_run_extra_halted_check_exact tn fuel L = true ->
    x64_embedded_full_check tn fuel L stack zk ck = true.
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L stack zk ck Hhwr Hshadow Hextra.
  - cbn [x64_embedded_full_check x64_run_extra_halted_check_exact] in *.
    exact Hextra.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [x64_embedded_full_check]. rewrite Eh. reflexivity.
    + cbn [x64_hwr_lp_ok_check] in Hhwr. rewrite Eh in Hhwr.
      cbn iota in Hhwr.
      cbn [x64_ref_lp_shadow_check] in Hshadow. rewrite Eh in Hshadow.
      cbn zeta iota in Hshadow.
      cbn [x64_run_extra_halted_check_exact] in Hextra. rewrite Eh in Hextra.
      cbn iota in Hextra.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hhwr. discriminate Hhwr. }
      cbn iota in Hhwr, Hshadow, Hextra.
      apply andb_true_iff in Hhwr. destruct Hhwr as [HhwrIns HhwrTail].
      apply andb_true_iff in Hshadow.
      destruct Hshadow as [HshadowIns HshadowTail].
      apply andb_true_iff in Hextra.
      destruct Hextra as [HextraStep HextraTail].
      cbn [x64_embedded_full_check]. rewrite Eh, Hdec. cbn iota.
      apply andb_true_iff; split; [exact HextraStep|].
      apply andb_true_iff; split; [exact HhwrIns|].
      apply andb_true_iff; split; [exact HshadowIns|].
      apply IH with (L := lp_execN tn L ins)
        (stack := x64_hwr_lp_next_stack L ins stack)
        (zk := fst (x64_ref_next_known ins (zk, ck)))
        (ck := snd (x64_ref_next_known ins (zk, ck)));
        assumption.
Qed.

Lemma fixture_extra_exact_bool :
  x64_run_extra_halted_check_exact 256 21025 lp_reset = true.
Proof.
  apply x64_run_extra_halted_check_exact_complete.
  - rewrite lp_runN_256_reset_eq.
    exact (proj1 literal_full_run_pass).
  - exact fixture_x64_run_extra.
Qed.

Lemma fixture_embedded_full_check_true :
  x64_embedded_full_check 256 21025 lp_reset [] true true = true.
Proof.
  apply (x64_embedded_full_check_of_components
    256 21025 lp_reset [] true true).
  - exact fixture_hwr_lp_ok_check_true.
  - exact fixture_ref_lp_shadow_check_true.
  - exact fixture_extra_exact_bool.
Qed.

Theorem fixture_embedded_full_check_checks :
  x64_embedded_full_check 256 21025 lp_reset [] true true = true /\
  x64_hwr_lp_ok_check 256 fixture_prog_full 21025 lp_reset [] = true /\
  x64_ref_lp_shadow_check 256 fixture_prog_full 21025 lp_reset
    [] true true = true.
Proof.
  split; [exact fixture_embedded_full_check_true|].
  assert (Hhalt : lp_halted (lp_runN 256 21025 lp_reset) = true).
  { rewrite lp_runN_256_reset_eq.
    exact (proj1 literal_full_run_pass). }
  destruct (x64_embedded_full_check_prefix 256 21025 21025 lp_reset
    [] true true fixture_embedded_full_check_true Hhalt)
    as [Hhwr Hshadow].
  split; assumption.
Qed.

Theorem fixture_embedded_full_check_reference_certificate :
  x64_embedded_full_check 256 21025 lp_reset [] true true = true /\
  X64RefRel (hwr_hw fixture_hwr_final)
    (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) /\
  hwr_full fixture_hwr_final =
    x64_driver_run 21025 fixture_prog_full
      (x64_full_state_of_lp 256 lp_reset) /\
  ri_rip (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) =
    x64_block_offset fixture_prog_full 28 /\
  ri_halted (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init fixture_hwr_init_ref) = true /\
  hw_halted (hwr_hw fixture_hwr_final) = true /\
  hw_ip (hwr_hw fixture_hwr_final) =
    x64_block_offset fixture_prog_full 28 /\
  hwr_out fixture_hwr_final = pass_string.
Proof.
  destruct fixture_ref_hwr_driver_agreement as
    (Hrel & Hfull & Hrip & Hrhalt & Hout & HhwHalt & HhwIp).
  split; [exact fixture_embedded_full_check_true|].
  split; [exact Hrel|].
  split; [exact Hfull|].
  split; [exact Hrip|].
  split; [exact Hrhalt|].
  split; [exact HhwHalt|].
  split; [exact HhwIp|exact Hout].
Qed.

Print Assumptions x64_embedded_full_check_of_components.
Print Assumptions fixture_extra_exact_bool.
Print Assumptions fixture_embedded_full_check_true.
Print Assumptions fixture_embedded_full_check_checks.
Print Assumptions fixture_embedded_full_check_reference_certificate.
