(** * Reference-ISA-augmented x86-64 universality

    Joins the full reference-ISA halted certificate to the universality
    theorem [nan0s_unified_image_x64_binary_halt_iffN].  Instead of
    leaving the block-level binary-HALT equivalence and the embedded
    reference agreement as adjacent results, the new predicate
    [X64ReferenceHaltedRunN] packages both the byte-level binary-HALT
    witness and the synchronized independent reference/hardware
    halted certificate for the same embedded run family.

    The implication from source halting to the reference certificate is
    proved for every source that satisfies the same universal full-run
    checker contract as in the binary-HALT universality theorem. *) 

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
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX86RefIsaBlock
  MinskyNaN16LiteralX86RefIsaControl MinskyNaN16LiteralX86RefIsaHwrLp
  MinskyNaN16LiteralX86RefIsaCapstone
  MinskyNaN16LiteralX86RefIsaInitial
  MinskyNaN16LiteralX86RefIsaEmbedded
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64Universality
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralWanderN MinskyNaN16Universality MinskyTable
  MinskyLeftInfinite MinskyWideSource.

Open Scope nat_scope.

Definition X64RefHaltedCertificate
    (tn : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig)
    (Kw m k : nat) (X : LPState) : Prop :=
  X64RefRel
    (hwr_hw (x64_hwr_run k fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_hwr_init_of_lp fixture_prog_full tn
        (x64_embedded_loop_init tn rows c Kw m))))
    (x64_ref_hwr_run k fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_hwr_init_of_lp fixture_prog_full tn
        (x64_embedded_loop_init tn rows c Kw m))
      (x64_ref_init_of_lp fixture_prog_full tn
        (x64_embedded_loop_init tn rows c Kw m))) /\
  hwr_full (x64_hwr_run k fixture_prog_full
    (x64_reloc_program_bytes fixture_prog_full)
    (x64_hwr_init_of_lp fixture_prog_full tn
      (x64_embedded_loop_init tn rows c Kw m))) =
    x64_driver_run k fixture_prog_full
      (x64_full_state_of_lp tn
        (x64_embedded_loop_init tn rows c Kw m)) /\
  ri_rip (x64_ref_hwr_run k fixture_prog_full
    (x64_reloc_program_bytes fixture_prog_full)
    (x64_hwr_init_of_lp fixture_prog_full tn
      (x64_embedded_loop_init tn rows c Kw m))
    (x64_ref_init_of_lp fixture_prog_full tn
      (x64_embedded_loop_init tn rows c Kw m))) =
    x64_block_offset fixture_prog_full (lp_pc X) /\
  ri_halted (x64_ref_hwr_run k fixture_prog_full
    (x64_reloc_program_bytes fixture_prog_full)
    (x64_hwr_init_of_lp fixture_prog_full tn
      (x64_embedded_loop_init tn rows c Kw m))
    (x64_ref_init_of_lp fixture_prog_full tn
      (x64_embedded_loop_init tn rows c Kw m))) = true /\
  f_halted (x64_driver_run k fixture_prog_full
    (x64_full_state_of_lp tn
      (x64_embedded_loop_init tn rows c Kw m))) = true /\
  hwr_out (x64_hwr_run k fixture_prog_full
    (x64_reloc_program_bytes fixture_prog_full)
    (x64_hwr_init_of_lp fixture_prog_full tn
      (x64_embedded_loop_init tn rows c Kw m))) = lp_out X.

Definition X64ReferenceHaltedRunN
    (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig) : Prop :=
  X64BinaryHaltRunN p rows c /\
  exists tn Kw m k X,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (Kw + m + 1 < tn)%nat /\
    (264 <= tn)%nat /\
    (tape_lo + tn <= 2 ^ 32)%nat /\
    lp_runN tn k (x64_embedded_loop_init tn rows c Kw m) = X /\
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full /\
    lp_halted X = true /\
    x64_embedded_full_check tn k
      (x64_embedded_loop_init tn rows c Kw m) [] true true = true /\
    X64RefHaltedCertificate tn rows c Kw m k X.

Theorem nan0s_unified_image_x64_reference_halt_iffN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (forall Kw m, (m <= Kw)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      tape_lo + Kw + m + 2 <= 2 ^ 32) ->
    (forall tn Kw m k X,
      (1 <= m)%nat ->
      (m <= Kw)%nat ->
      (Kw < 2 ^ 32)%nat ->
      (Kw + m + 1 < tn)%nat ->
      (264 <= tn)%nat ->
      (tape_lo + tn <= 2 ^ 32)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      lp_runN tn k (x64_embedded_loop_init tn rows c0 Kw m) = X ->
      lp_run_safeN tn k (x64_embedded_loop_init tn rows c0 Kw m)
        fixture_prog_full ->
      lp_halted X = true ->
      x64_embedded_full_check tn k
        (x64_embedded_loop_init tn rows c0 Kw m) [] true true = true) ->
    (left_infinite_eventually_halts rows c0 <->
     X64ReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hbound Hfull.
  assert (Hextra :
    forall tn Kw m k X,
      (1 <= m)%nat ->
      (m <= Kw)%nat ->
      (Kw < 2 ^ 32)%nat ->
      (Kw + m + 1 < tn)%nat ->
      (264 <= tn)%nat ->
      (tape_lo + tn <= 2 ^ 32)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      lp_runN tn k (x64_embedded_loop_init tn rows c0 Kw m) = X ->
      lp_run_safeN tn k (x64_embedded_loop_init tn rows c0 Kw m)
        fixture_prog_full ->
      lp_halted X = true ->
      x64_run_extra tn k (x64_embedded_loop_init tn rows c0 Kw m)).
  { intros tn Kw m k X Hmpos HmKw HKw32 Hsum Hge Htn
      Hhaltm Hbefore Hrun Hsafe Hhalt.
    pose proof (Hfull tn Kw m k X Hmpos HmKw HKw32 Hsum Hge Htn
      Hhaltm Hbefore Hrun Hsafe Hhalt) as Hchk.
    pose proof (x64_embedded_full_check_old tn k
      (x64_embedded_loop_init tn rows c0 Kw m) [] true true Hchk)
      as Hold.
    destruct (x64_run_extra_halted_check_exact_sound tn k
      (x64_embedded_loop_init tn rows c0 Kw m) Hold)
      as [_ HextraK].
    exact HextraK. }
  pose proof
    (nan0s_unified_image_x64_binary_halt_iffN p rows c0
      Hwf Hne Hlen Hok Hhalt0 Hbound Hextra) as Hbiff.
  split.
  - intros Hsrc.
    pose proof (proj1 Hbiff Hsrc) as Hbinary.
    split; [exact Hbinary|].
    destruct (embed_lic_exists_minimal_halted p rows c0
      Hwf Hne Hlen Hok Hhalt0 Hsrc)
      as [Kw [m [HmKw [Hmpos [Hhaltm [HnotHaltm Hbefore]]]]]].
    pose proof (Hbound Kw m HmKw Hhaltm Hbefore) as Hsum32.
    assert (HKw32 : Kw < 2 ^ 32) by (unfold tape_lo in Hsum32; lia).
    assert (Hexist : exists tn, (Kw + m + 1 < tn)%nat /\
        (264 <= tn)%nat /\ tape_lo + tn <= 2 ^ 32).
    { destruct (le_lt_dec (Kw + m + 2) 512) as [Hsmall | Hbig].
      - exists 512. split; [lia|]. split;
          [apply Nat.ltb_lt; vm_compute; reflexivity |
           exact tape_lo_512_bound].
      - exists (Kw + m + 2). split; [lia|]. split; [lia | exact Hsum32]. }
    destruct Hexist as [tn [Hsum [Hge Htn]]].
    assert (HSm : S m < 2 ^ 32).
    { assert (H2m : 2 * m < tn) by lia.
      assert (Htn32 : tn <= 2 ^ 32) by lia.
      lia. }
    destruct (embed_x86_binary_halt_pc_of_wanderN tn rows c0 Kw m
      Htn HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum Hge)
      as [k [X (Hrun & Hsafe & Hhalt & _Hrep & _HhaltX &
                _HcellX & _HpcL & _HpcX)]].
    pose proof (Hfull tn Kw m k X Hmpos HmKw HKw32 Hsum Hge Htn
      Hhaltm Hbefore Hrun Hsafe Hhalt) as Hchk.
    exists tn, Kw, m, k, X.
    split; [exact Hmpos|].
    split; [exact HmKw|].
    split; [exact HKw32|].
    split; [exact Hsum|].
    split; [exact Hge|].
    split; [exact Htn|].
    split; [exact Hrun|].
    split; [exact Hsafe|].
    split; [exact Hhalt|].
    split; [exact Hchk|].
    exact (x64_embedded_full_check_reference_certificate
      tn rows c0 Kw m k k X HSm Hchk Hrun Hsafe Hhalt).
  - intros [Hbinary _]. exact (proj2 Hbiff Hbinary).
Qed.

Print Assumptions nan0s_unified_image_x64_reference_halt_iffN.
