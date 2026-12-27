(** * Concrete reference-augmented certificate for a width-three source

    Adds a reference-augmented certificate for the width-three
    repeated-right source [p3r_rows] at boundary [R = 0], exercising the
    independent reference/hardware stack and known-flag checkers on a
    state width of three. *)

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
  MinskyNaN16LiteralX64FamilyExtra
  MinskyNaN16LiteralX64Universality MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceConcrete
  MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralUnifiedP3R MinskyNaN16LiteralUnifiedP3RFam
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Lemma p3r_r0_hwr_lp_ok_check_bound :
  x64_hwr_lp_ok_check p3r_r0_tn fixture_prog_full p3r_r0_bound
    p3r_r0_loop0 [7] = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p3r_r0_ref_lp_shadow_check_bound :
  x64_ref_lp_shadow_check p3r_r0_tn fixture_prog_full p3r_r0_bound
    p3r_r0_loop0 [7] true true = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p3r_r0_x64_reference_halted_run :
  X64ReferenceHaltedRunN 3 p3r_rows (p3r_start_R 0).
Proof.
  split; [exact p3r_r0_x64_binary_halt|].
  assert (Hhalt0 : lic_halted (p3r_start_R 0) = false).
  { unfold p3r_start_R, p3r_shift_cfg. reflexivity. }
  assert (Hhaltm : c_halted (run p3r_r0_kw
      (lic_native_init p3r_rows (p3r_start_R 0) p3r_r0_kw)) = true).
  { apply (p3r_R_native_halted_of_clock 0 p3r_r0_kw eq_refl).
    pose proof p3r_r0_kw_ge131; lia. }
  assert (Hbefore : forall i, i < p3r_r0_kw ->
      c_halted (run i (lic_native_init p3r_rows
        (p3r_start_R 0) p3r_r0_kw)) = false).
  { intros i Hi. exact (no_halt_before_cfg_sound p3r_r0_kw
      (lic_native_init p3r_rows (p3r_start_R 0) p3r_r0_kw)
      p3r_r0_no_halt_check i Hi). }
  destruct (embed_x86_binary_halt_pc_of_wanderN
    p3r_r0_tn p3r_rows (p3r_start_R 0) p3r_r0_kw p3r_r0_kw
    (x64_tn_bound_of_lt20 p3r_r0_kw p3r_r0_kw_lt20)
    (x64_lt32_of_lt20 p3r_r0_kw p3r_r0_kw_lt20)
    Hhalt0 Hhaltm Hbefore ltac:(pose proof p3r_r0_kw_ge131; lia)
    (Nat.le_refl p3r_r0_kw)
    ltac:(unfold p3r_r0_tn; lia)
    (x64_tn_ge264_of_ge131 p3r_r0_kw p3r_r0_kw_ge131))
    as [k0 [X0 (Hrun0 & Hsafe0 & Hhalt0X & _)]].
  assert (HL0 : lp_loop_initN p3r_r0_tn
      (embed_config (lic_native_init p3r_rows
        (p3r_start_R 0) p3r_r0_kw) 0)
      p3r_r0_kw (S p3r_r0_kw) p3r_r0_kw = p3r_r0_loop0).
  { unfold p3r_r0_loop0, x64_embedded_loop_init. reflexivity. }
  rewrite HL0 in Hrun0, Hsafe0.
  assert (Hsafe_bound :
      lp_run_safeN p3r_r0_tn p3r_r0_bound p3r_r0_loop0
        fixture_prog_full).
  { destruct (le_lt_dec p3r_r0_bound k0) as [Hle | Hgt].
    - eapply lp_run_safeN_prefix; [exact Hle|exact Hsafe0].
    - assert (Hbound_eq :
        p3r_r0_bound = k0 + (p3r_r0_bound - k0)) by lia.
      rewrite Hbound_eq.
      eapply lp_run_safeN_extend_halted; [exact Hsafe0|].
      rewrite Hrun0. exact Hhalt0X. }
  destruct (x64_run_extra_halted_check_sound p3r_r0_tn
    p3r_r0_bound p3r_r0_loop0 p3r_r0_check)
    as [HhaltBound HextraBound].
  assert (HchkExact :
      x64_run_extra_halted_check_exact p3r_r0_tn p3r_r0_bound
        p3r_r0_loop0 = true).
  { apply x64_run_extra_halted_check_exact_complete;
      [exact HhaltBound|exact HextraBound]. }
  assert (Hfull :
      x64_embedded_full_check p3r_r0_tn p3r_r0_bound
        p3r_r0_loop0 [7] true true = true).
  { apply (x64_embedded_full_check_of_components p3r_r0_tn
      p3r_r0_bound p3r_r0_loop0 [7] true true);
      [exact p3r_r0_hwr_lp_ok_check_bound
      | exact p3r_r0_ref_lp_shadow_check_bound
      | exact HchkExact]. }
  assert (HSm : S p3r_r0_kw < 2 ^ 32).
  { eapply Nat.le_lt_trans with (m := 2 ^ 20).
    - pose proof p3r_r0_kw_lt20 as Hlt. lia.
    - apply Nat.pow_lt_mono_r; lia. }
  assert (Hcert :
      X64RefHaltedCertificate p3r_r0_tn p3r_rows (p3r_start_R 0)
        p3r_r0_kw p3r_r0_kw p3r_r0_bound
        (lp_runN p3r_r0_tn p3r_r0_bound p3r_r0_loop0)).
  { unfold X64RefHaltedCertificate.
    apply (x64_ref_hwr_run_loop_halted_certificate
      p3r_r0_tn p3r_rows (p3r_start_R 0) p3r_r0_kw p3r_r0_kw
      p3r_r0_bound (lp_runN p3r_r0_tn p3r_r0_bound p3r_r0_loop0)
      HSm eq_refl Hsafe_bound HhaltBound HextraBound
      p3r_r0_hwr_lp_ok_check_bound
      p3r_r0_ref_lp_shadow_check_bound). }
  exists p3r_r0_tn, p3r_r0_kw, p3r_r0_kw, p3r_r0_bound,
    (lp_runN p3r_r0_tn p3r_r0_bound p3r_r0_loop0).
  split; [pose proof p3r_r0_kw_ge131; lia|].
  split; [apply Nat.le_refl|].
  split; [exact (x64_lt32_of_lt20 p3r_r0_kw p3r_r0_kw_lt20)|].
  split; [unfold p3r_r0_tn; lia|].
  split; [exact (x64_tn_ge264_of_ge131 p3r_r0_kw p3r_r0_kw_ge131)|].
  split; [exact (x64_tn_bound_of_lt20 p3r_r0_kw p3r_r0_kw_lt20)|].
  split; [reflexivity|].
  split; [exact Hsafe_bound|].
  split; [exact HhaltBound|].
  split; [exact Hfull|exact Hcert].
Qed.

Print Assumptions p3r_r0_hwr_lp_ok_check_bound.
Print Assumptions p3r_r0_ref_lp_shadow_check_bound.
Print Assumptions p3r_r0_x64_reference_halted_run.
