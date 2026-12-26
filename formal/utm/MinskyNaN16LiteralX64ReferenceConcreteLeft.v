(** * Concrete reference-augmented certificate for the p1l left-move source

    Extends the concrete reference-augmented results to the one-row
    left-move source [p1l_start], with the corrected embedded initial
    stack [7] and computed hardware/shadow/full checker bits. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX86RefIsaBlock
  MinskyNaN16LiteralX86RefIsaControl MinskyNaN16LiteralX86RefIsaHwrLp
  MinskyNaN16LiteralX86RefIsaCapstone
  MinskyNaN16LiteralX86RefIsaInitial
  MinskyNaN16LiteralX86RefIsaEmbedded
  MinskyNaN16LiteralX86RefIsaEmbeddedInitial
  MinskyNaN16LiteralX86RefIsaFullCheckFixture
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64FamilyBinaryHalt
  MinskyNaN16LiteralX64Universality MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceConcrete
  MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralUnifiedP1L
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Lemma p1l_hwr_lp_ok_check_bound :
  x64_hwr_lp_ok_check p1l_x64_tn fixture_prog_full x64_check_bound
    p1l_x64_loop0 [7] = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1l_ref_lp_shadow_check_bound :
  x64_ref_lp_shadow_check p1l_x64_tn fixture_prog_full x64_check_bound
    p1l_x64_loop0 [7] true true = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1l_x64_reference_halted_run :
  X64ReferenceHaltedRunN 1 p1l_rows p1l_start.
Proof.
  split; [exact p1l_x64_binary_halt|].
  assert (Hhalt0 : lic_halted p1l_start = false).
  { unfold p1l_start, p1l_start_R. reflexivity. }
  assert (Hbefore : forall i, i < p1l_native_m ->
      c_halted (run i (lic_native_init p1l_rows p1l_start
        p1l_native_m)) = false).
  { intros i Hi. exact (no_halt_before_cfg_sound p1l_native_m
      (lic_native_init p1l_rows p1l_start p1l_native_m)
      p1l_x64_no_halt_check i Hi). }
  destruct (embed_x86_binary_halt_pc_of_wanderN
    p1l_x64_tn p1l_rows p1l_start p1l_native_m p1l_native_m
    (x64_tn_bound_of_lt20 p1l_native_m p1l_native_m_lt20)
    (x64_lt32_of_lt20 p1l_native_m p1l_native_m_lt20)
    Hhalt0 p1l_native_halted Hbefore ltac:(pose proof p1l_native_m_ge2; lia)
    (Nat.le_refl p1l_native_m)
    ltac:(unfold p1l_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p1l_native_m p1l_x64_m_ge131))
    as [k0 [X0 (Hrun0 & Hsafe0 & Hhalt0X & _)]].
  assert (HL0 : lp_loop_initN p1l_x64_tn
      (embed_config (lic_native_init p1l_rows p1l_start p1l_native_m) 0)
      p1l_native_m (S p1l_native_m) p1l_native_m = p1l_x64_loop0).
  { unfold p1l_x64_loop0, x64_embedded_loop_init. reflexivity. }
  rewrite HL0 in Hrun0, Hsafe0.
  assert (Hsafe_bound :
      lp_run_safeN p1l_x64_tn x64_check_bound p1l_x64_loop0
        fixture_prog_full).
  { destruct (le_lt_dec x64_check_bound k0) as [Hle | Hgt].
    - eapply lp_run_safeN_prefix; [exact Hle|exact Hsafe0].
    - assert (Hbound_eq :
        x64_check_bound = k0 + (x64_check_bound - k0)) by lia.
      rewrite Hbound_eq.
      eapply lp_run_safeN_extend_halted; [exact Hsafe0|].
      rewrite Hrun0. exact Hhalt0X. }
  destruct (x64_run_extra_halted_check_sound p1l_x64_tn x64_check_bound
    p1l_x64_loop0 p1l_x64_check) as [HhaltBound HextraBound].
  assert (HchkExact :
      x64_run_extra_halted_check_exact p1l_x64_tn x64_check_bound
        p1l_x64_loop0 = true).
  { apply x64_run_extra_halted_check_exact_complete;
      [exact HhaltBound|exact HextraBound]. }
  assert (Hfull :
      x64_embedded_full_check p1l_x64_tn x64_check_bound
        p1l_x64_loop0 [7] true true = true).
  { apply (x64_embedded_full_check_of_components p1l_x64_tn
      x64_check_bound p1l_x64_loop0 [7] true true);
      [exact p1l_hwr_lp_ok_check_bound
      | exact p1l_ref_lp_shadow_check_bound
      | exact HchkExact]. }
  assert (HSm : S p1l_native_m < 2 ^ 32).
  { eapply Nat.le_lt_trans with (m := 2 ^ 20).
    - pose proof p1l_native_m_lt20 as Hlt. lia.
    - apply Nat.pow_lt_mono_r; lia. }
  assert (Hcert :
      X64RefHaltedCertificate p1l_x64_tn p1l_rows p1l_start
        p1l_native_m p1l_native_m x64_check_bound
        (lp_runN p1l_x64_tn x64_check_bound p1l_x64_loop0)).
  { unfold X64RefHaltedCertificate.
    apply (x64_ref_hwr_run_loop_halted_certificate
      p1l_x64_tn p1l_rows p1l_start p1l_native_m p1l_native_m
      x64_check_bound (lp_runN p1l_x64_tn x64_check_bound p1l_x64_loop0)
      HSm eq_refl Hsafe_bound HhaltBound HextraBound
      p1l_hwr_lp_ok_check_bound p1l_ref_lp_shadow_check_bound). }
  exists p1l_x64_tn, p1l_native_m, p1l_native_m, x64_check_bound,
    (lp_runN p1l_x64_tn x64_check_bound p1l_x64_loop0).
  split; [pose proof p1l_native_m_ge2; lia|].
  split; [apply Nat.le_refl|].
  split; [exact (x64_lt32_of_lt20 p1l_native_m p1l_native_m_lt20)|].
  split; [unfold p1l_x64_tn; lia|].
  split; [exact (x64_tn_ge264_of_ge131 p1l_native_m p1l_x64_m_ge131)|].
  split; [exact (x64_tn_bound_of_lt20 p1l_native_m p1l_native_m_lt20)|].
  split; [reflexivity|].
  split; [exact Hsafe_bound|].
  split; [exact HhaltBound|].
  split; [exact Hfull|exact Hcert].
Qed.

Print Assumptions p1l_hwr_lp_ok_check_bound.
Print Assumptions p1l_ref_lp_shadow_check_bound.
Print Assumptions p1l_x64_reference_halted_run.
