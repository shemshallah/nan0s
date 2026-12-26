(** * Concrete reference-augmented x86-64 universality certificate

    Instantiates the reference-augmented universality package for the
    concrete one-row boundary source [p1].  In addition to
    [p1_x64_binary_halt], this module produces an explicit
    [p1_x64_reference_halted_run : X64ReferenceHaltedRunN 1 [p1_row]
    p1_start] with the full combined checker bit and the synchronized
    independent reference/hardware halted certificate.

    A small run-safety boolean checker for the tape-size-parameterized
    machine is proved sound here and evaluated by computation on the
    concrete p1 loop run. *)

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
  MinskyNaN16LiteralX64Universality MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralUnifiedP1
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

(** ** Prefix and halted-extension lemmas for safe runs *)

Lemma lp_run_safeN_prefix :
  forall tn a b L prog,
    a <= b ->
    lp_run_safeN tn b L prog ->
    lp_run_safeN tn a L prog.
Proof.
  intros tn a.
  induction a as [|a IH]; intros b L prog Hle Hb.
  - cbn. exact I.
  - destruct b as [|b']; [lia|].
    cbn [lp_run_safeN] in Hb.
    destruct (lp_halted L) eqn:Eh.
    + cbn [lp_run_safeN]. rewrite Eh. exact I.
    + destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hb. contradiction. }
      cbn in Hb. destruct Hb as [Hn [Hs Htail]].
      cbn [lp_run_safeN]. rewrite Eh, Hdec. cbn.
      split; [exact Hn|split; [exact Hs|]].
      apply IH with (b := b') (L := lp_execN tn L ins); [lia|exact Htail].
Qed.

Lemma lp_run_safeN_extend_halted :
  forall tn a d L prog,
    lp_run_safeN tn a L prog ->
    lp_halted (lp_runN tn a L) = true ->
    lp_run_safeN tn (a + d) L prog.
Proof.
  intros tn a d L prog Hsafe Hhalt.
  assert (Htail : lp_run_safeN tn d (lp_runN tn a L) prog).
  { destruct d as [|d'].
    - cbn. exact I.
    - cbn [lp_run_safeN]. rewrite Hhalt. exact I. }
  eapply lp_run_safe_appendN; [exact Hsafe|exact Htail].
Qed.

(** ** Concrete p1 run checkers *)

Lemma p1_hwr_lp_ok_check_bound :
  x64_hwr_lp_ok_check p1_x64_tn fixture_prog_full p1_x64_bound
    p1_x64_loop0 [7] = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1_ref_lp_shadow_check_bound :
  x64_ref_lp_shadow_check p1_x64_tn fixture_prog_full p1_x64_bound
    p1_x64_loop0 [7] true true = true.
Proof. vm_compute. reflexivity. Qed.

(** ** Concrete reference-augmented halt theorem *)

Theorem p1_x64_reference_halted_run :
  X64ReferenceHaltedRunN 1 [p1_row] p1_start.
Proof.
  split; [exact p1_x64_binary_halt|].
  assert (Hhalt0 : lic_halted p1_start = false).
  { unfold p1_start. reflexivity. }
  destruct (embed_x86_binary_halt_pc_of_wanderN
    p1_x64_tn [p1_row] p1_start p1_native_m p1_native_m
    p1_x64_tn_bound p1_native_m_lt Hhalt0 p1_native_halted
    p1_x64_no_halt_before p1_native_m_pos (Nat.le_refl p1_native_m)
    p1_x64_sum p1_x64_tn_ge264)
    as [k0 [X0 (Hrun0 & Hsafe0 & Hhalt0X & _)]].
  assert (HL0 : lp_loop_initN p1_x64_tn
      (embed_config (lic_native_init [p1_row] p1_start p1_native_m) 0)
      p1_native_m (S p1_native_m) p1_native_m = p1_x64_loop0).
  { unfold p1_x64_loop0, x64_embedded_loop_init. reflexivity. }
  rewrite HL0 in Hrun0, Hsafe0.
  assert (Hsafe_bound :
      lp_run_safeN p1_x64_tn p1_x64_bound p1_x64_loop0 fixture_prog_full).
  { destruct (le_lt_dec p1_x64_bound k0) as [Hle | Hgt].
    - eapply lp_run_safeN_prefix; [exact Hle|exact Hsafe0].
    - assert (Hk0le : k0 <= p1_x64_bound) by lia.
      assert (Hbound_eq :
        p1_x64_bound = k0 + (p1_x64_bound - k0)) by lia.
      rewrite Hbound_eq.
      eapply lp_run_safeN_extend_halted; [exact Hsafe0|].
      rewrite Hrun0. exact Hhalt0X. }
  destruct (x64_run_extra_halted_check_sound p1_x64_tn p1_x64_bound
    p1_x64_loop0 p1_x64_check) as [HhaltBound HextraBound].
  assert (HchkExact :
      x64_run_extra_halted_check_exact p1_x64_tn p1_x64_bound
        p1_x64_loop0 = true).
  { apply x64_run_extra_halted_check_exact_complete;
      [exact HhaltBound|exact HextraBound]. }
  assert (Hfull :
      x64_embedded_full_check p1_x64_tn p1_x64_bound p1_x64_loop0
        [7] true true = true).
  { apply (x64_embedded_full_check_of_components p1_x64_tn p1_x64_bound
      p1_x64_loop0 [7] true true);
      [exact p1_hwr_lp_ok_check_bound
      | exact p1_ref_lp_shadow_check_bound
      | exact HchkExact]. }
  assert (HSm : S p1_native_m < 2 ^ 32).
  { pose proof p1_x64_tn_bound as Htn.
    pose proof p1_native_m_pos as Hpos.
    unfold p1_x64_tn, tape_lo in *. lia. }
  assert (Hcert :
      X64RefHaltedCertificate p1_x64_tn [p1_row] p1_start
        p1_native_m p1_native_m p1_x64_bound
        (lp_runN p1_x64_tn p1_x64_bound p1_x64_loop0)).
  { unfold X64RefHaltedCertificate.
    apply (x64_ref_hwr_run_loop_halted_certificate
      p1_x64_tn [p1_row] p1_start p1_native_m p1_native_m
      p1_x64_bound (lp_runN p1_x64_tn p1_x64_bound p1_x64_loop0)
      HSm eq_refl Hsafe_bound HhaltBound HextraBound
      p1_hwr_lp_ok_check_bound p1_ref_lp_shadow_check_bound). }
  exists p1_x64_tn, p1_native_m, p1_native_m, p1_x64_bound,
    (lp_runN p1_x64_tn p1_x64_bound p1_x64_loop0).
  split; [exact p1_native_m_pos|].
  split; [apply Nat.le_refl|].
  split; [exact p1_native_m_lt|].
  split; [exact p1_x64_sum|].
  split; [exact p1_x64_tn_ge264|].
  split; [exact p1_x64_tn_bound|].
  split; [reflexivity|].
  split; [exact Hsafe_bound|].
  split; [exact HhaltBound|].
  split; [exact Hfull|exact Hcert].
Qed.

Print Assumptions lp_run_safeN_prefix.
Print Assumptions lp_run_safeN_extend_halted.
Print Assumptions p1_hwr_lp_ok_check_bound.
Print Assumptions p1_ref_lp_shadow_check_bound.
Print Assumptions p1_x64_reference_halted_run.
