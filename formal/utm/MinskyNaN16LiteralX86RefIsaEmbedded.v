(** * Reference-ISA agreement for arbitrary embedded loop runs

    Instantiates the generic LP-initialized agreement theorem at the
    embedded left-infinite-loop initial state used by the x86-64
    binary-HALT universality construction.  Thus every checked run of
    an embedded source configuration acquires a synchronized
    independent reference-ISA execution with final relation, RIP,
    halting flag and output agreement against the full-state driver. *)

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
  MinskyNaN16LiteralX86RefIsaEmbeddedInitial
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralRunSafeN.

Open Scope nat_scope.

Theorem x64_ref_hwr_run_loop_init_agreement :
  forall tn rows c Kw m fuel,
    (S m < 2 ^ 32)%nat ->
    lp_run_safeN tn fuel
      (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    x64_run_extra tn fuel
      (x64_embedded_loop_init tn rows c Kw m) ->
    x64_hwr_lp_ok_check tn fixture_prog_full fuel
      (x64_embedded_loop_init tn rows c Kw m) [7] = true ->
    x64_ref_lp_shadow_check tn fixture_prog_full fuel
      (x64_embedded_loop_init tn rows c Kw m) [7] true true = true ->
    X64RefRel
      (hwr_hw (x64_hwr_run fuel fixture_prog_full
        (x64_reloc_program_bytes fixture_prog_full)
        (x64_embedded_hwr_init tn
          (x64_embedded_loop_init tn rows c Kw m))))
      (x64_ref_hwr_run fuel fixture_prog_full
        (x64_reloc_program_bytes fixture_prog_full)
        (x64_embedded_hwr_init tn
          (x64_embedded_loop_init tn rows c Kw m))
        (x64_embedded_ref_init tn
          (x64_embedded_loop_init tn rows c Kw m))) /\
    hwr_full (x64_hwr_run fuel fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_embedded_hwr_init tn
        (x64_embedded_loop_init tn rows c Kw m))) =
      x64_driver_run fuel fixture_prog_full
        (x64_full_state_of_lp tn
          (x64_embedded_loop_init tn rows c Kw m)) /\
    ri_rip (x64_ref_hwr_run fuel fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_embedded_hwr_init tn
        (x64_embedded_loop_init tn rows c Kw m))
      (x64_embedded_ref_init tn
        (x64_embedded_loop_init tn rows c Kw m))) =
      x64_block_offset fixture_prog_full
        (f_pc (x64_driver_run fuel fixture_prog_full
          (x64_full_state_of_lp tn
            (x64_embedded_loop_init tn rows c Kw m)))) /\
    ri_halted (x64_ref_hwr_run fuel fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_embedded_hwr_init tn
        (x64_embedded_loop_init tn rows c Kw m))
      (x64_embedded_ref_init tn
        (x64_embedded_loop_init tn rows c Kw m))) =
      f_halted (x64_driver_run fuel fixture_prog_full
        (x64_full_state_of_lp tn
          (x64_embedded_loop_init tn rows c Kw m))) /\
    hwr_out (x64_hwr_run fuel fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_embedded_hwr_init tn
        (x64_embedded_loop_init tn rows c Kw m))) =
      f_out (x64_driver_run fuel fixture_prog_full
        (x64_full_state_of_lp tn
          (x64_embedded_loop_init tn rows c Kw m))).
Proof.
  intros tn rows c Kw m fuel HSm Hsafe Hextra Hcheck Hshadow.
  set (L0 := x64_embedded_loop_init tn rows c Kw m).
  assert (Hready : LPReadyN tn L0).
  { unfold L0, x64_embedded_loop_init.
    apply LPReadyN_lp_loop_initN. exact HSm. }
  assert (Hhalt : lp_halted L0 = false).
  { unfold L0, x64_embedded_loop_init, lp_loop_initN. reflexivity. }
  assert (Hout : lp_out L0 = EmptyString).
  { unfold L0, x64_embedded_loop_init, lp_loop_initN. reflexivity. }
  assert (Hk : lp_k L0 < 4).
  { unfold L0, x64_embedded_loop_init, lp_loop_initN. cbn [lp_k]. lia. }
  destruct (x64_embedded_ref_init_basic tn L0)
    as [Hlimit [Hzk [Hck [Hrsp Hstack]]]].
  pose proof
    (x64_ref_hwr_run_lp_agreement tn fuel fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_embedded_hwr_init tn L0)
      (x64_embedded_ref_init tn L0)
      L0 [7] true true
      eq_refl fixture_x64_prog_blocks_wf Hready
      (x64_embedded_hwr_init_Z64FullRep tn L0
        (lpr_len tn L0 Hready) (lpr_regs tn L0 Hready) Hk)
      (x64_embedded_hwr_init_rel tn L0 Hhalt Hout)
      (x64_embedded_ref_init_rel tn L0)
      Hlimit Hstack Hzk Hck Hsafe Hextra Hcheck Hshadow) as Hres.
  exact Hres.
Qed.


Theorem x64_ref_hwr_run_loop_halted_certificate :
  forall tn rows c Kw m k X,
    (S m < 2 ^ 32)%nat ->
    lp_runN tn k (x64_embedded_loop_init tn rows c Kw m) = X ->
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    lp_halted X = true ->
    x64_run_extra tn k (x64_embedded_loop_init tn rows c Kw m) ->
    x64_hwr_lp_ok_check tn fixture_prog_full k
      (x64_embedded_loop_init tn rows c Kw m) [7] = true ->
    x64_ref_lp_shadow_check tn fixture_prog_full k
      (x64_embedded_loop_init tn rows c Kw m) [7] true true = true ->
    X64RefRel
      (hwr_hw (x64_hwr_run k fixture_prog_full
        (x64_reloc_program_bytes fixture_prog_full)
        (x64_embedded_hwr_init tn
          (x64_embedded_loop_init tn rows c Kw m))))
      (x64_ref_hwr_run k fixture_prog_full
        (x64_reloc_program_bytes fixture_prog_full)
        (x64_embedded_hwr_init tn
          (x64_embedded_loop_init tn rows c Kw m))
        (x64_embedded_ref_init tn
          (x64_embedded_loop_init tn rows c Kw m))) /\
    hwr_full (x64_hwr_run k fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_embedded_hwr_init tn
        (x64_embedded_loop_init tn rows c Kw m))) =
      x64_driver_run k fixture_prog_full
        (x64_full_state_of_lp tn
          (x64_embedded_loop_init tn rows c Kw m)) /\
    ri_rip (x64_ref_hwr_run k fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_embedded_hwr_init tn
        (x64_embedded_loop_init tn rows c Kw m))
      (x64_embedded_ref_init tn
        (x64_embedded_loop_init tn rows c Kw m))) =
      x64_block_offset fixture_prog_full (lp_pc X) /\
    ri_halted (x64_ref_hwr_run k fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_embedded_hwr_init tn
        (x64_embedded_loop_init tn rows c Kw m))
      (x64_embedded_ref_init tn
        (x64_embedded_loop_init tn rows c Kw m))) = true /\
    f_halted (x64_driver_run k fixture_prog_full
      (x64_full_state_of_lp tn
        (x64_embedded_loop_init tn rows c Kw m))) = true /\
    hwr_out (x64_hwr_run k fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_embedded_hwr_init tn
        (x64_embedded_loop_init tn rows c Kw m))) = lp_out X.
Proof.
  intros tn rows c Kw m k X HSm Hrun Hsafe HhaltX Hextra Hcheck Hshadow.
  set (L0 := x64_embedded_loop_init tn rows c Kw m).
  change (lp_runN tn k L0 = X) in Hrun.
  change (lp_run_safeN tn k L0 fixture_prog_full) in Hsafe.
  change (x64_run_extra tn k L0) in Hextra.
  change (x64_hwr_lp_ok_check tn fixture_prog_full k L0 [7] = true)
    in Hcheck.
  change (x64_ref_lp_shadow_check tn fixture_prog_full k L0
    [7] true true = true) in Hshadow.
  assert (Hready : LPReadyN tn L0).
  { unfold L0, x64_embedded_loop_init.
    apply LPReadyN_lp_loop_initN. exact HSm. }
  pose proof Hready as HreadyKeep.
  destruct Hready as [Hwfmem Hwords Hlen Hregs].
  assert (Hk : lp_k L0 < 4).
  { unfold L0, x64_embedded_loop_init, lp_loop_initN. cbn [lp_k]. lia. }
  assert (HrepL : Z64FullRep tn L0 (x64_full_state_of_lp tn L0)).
  { apply Z64FullRep_state_of_lp; assumption. }
  pose proof
    (x64_driver_run_refines tn k L0 (x64_full_state_of_lp tn L0)
      fixture_prog_full HrepL HreadyKeep Hsafe Hextra) as Hdriver.
  rewrite Hrun in Hdriver.
  destruct Hdriver as [Hmem Hpc Hhalt DriverOut].
  pose proof
    (x64_ref_hwr_run_loop_init_agreement tn rows c Kw m k
      HSm Hsafe Hextra Hcheck Hshadow) as Hag.
  destruct Hag as [Hrel [Hfull [Hrip [Hrhalt HoutAg]]]].
  unfold L0 in *.
  split; [exact Hrel|].
  split; [exact Hfull|].
  split.
  { rewrite Hrip, Hpc. reflexivity. }
  split.
  { rewrite Hrhalt, Hhalt, HhaltX. reflexivity. }
  split.
  { rewrite Hhalt, HhaltX. reflexivity. }
  rewrite HoutAg, DriverOut. reflexivity.
Qed.

Print Assumptions x64_ref_hwr_run_loop_init_agreement.
Print Assumptions x64_ref_hwr_run_loop_halted_certificate.
