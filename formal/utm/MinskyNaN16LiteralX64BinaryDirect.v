(** * Direct binary/reference certification without boolean checkers

    Since the address residual is discharged for every safe embedded run,
    the full byte-level witness can be constructed directly from the
    source halting facts and head bounds.  No explicit
    [x64_run_extra_halted_check] computation is needed. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX64RunProjection
  MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64AddressResidual
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceBinary
  MinskyNaN16LiteralX64Universality
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Theorem x64_binary_halt_of_native_head_bounds :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig) (Kw m tn : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + tn <= 2 ^ 32)%nat ->
    (Kw + m + 1 < tn)%nat ->
    (264 <= tn)%nat ->
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c Kw)) = false) ->
    X64BinaryHaltRunN p rows c.
Proof.
  intros p rows c Kw m tn Hwf Hne Hlen Hok Hhalt0
    Hmpos HmKw HKw32 Htn Hsum Hge Hhaltm Hbefore.
  set (L0 := x64_embedded_loop_init tn rows c Kw m).
  destruct (embed_x86_binary_halt_pc_of_wanderN tn rows c Kw m
    Htn HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum Hge)
    as [k [X (Hrun & Hsafe & Hhalt & Hrep & HhaltX &
              HcellX & HpcL & HpcX)]].
  assert (HrunL : lp_runN tn k L0 = X).
  { unfold L0. exact Hrun. }
  assert (HsafeL : lp_run_safeN tn k L0 fixture_prog_full).
  { unfold L0. exact Hsafe. }
  assert (HSm : S m < 2 ^ 32).
  { assert (H2m : 2 * m < tn) by lia.
    assert (Htn32 : tn <= 2 ^ 32) by lia.
    lia. }
  assert (Hready : LPReadyN tn L0).
  { unfold L0, x64_embedded_loop_init.
    apply LPReadyN_lp_loop_initN. exact HSm. }
  assert (Hklt : lp_k L0 < 4).
  { unfold L0, x64_embedded_loop_init, lp_loop_initN.
    cbn [lp_k]. lia. }
  assert (Hextrak : x64_run_extra tn k L0).
  { pose proof (x64_run_extra_residual_embedded tn rows c Kw m k
      Hready HsafeL) as HresAddr.
    exact (x64_run_extra_of_residual_embedded tn rows c Kw m k
      Hready HsafeL HresAddr). }
  destruct (x64_ip_dynamic_run_state_of_lp_projection tn k L0
    fixture_prog_full fixture_x64_prog_blocks_wf
    Hready Hklt HsafeL Hextrak)
    as (_ & HrepDyn & HhaltDyn & HpcDyn & HoutDyn & HipDyn & Htrace).
  rewrite HrunL in HrepDyn, HhaltDyn, HpcDyn, HoutDyn.
  change (Z64FullRep tn X
    (ips_full (x64_ip_fixture_run tn k L0))) in HrepDyn.
  change (f_halted (ips_full (x64_ip_fixture_run tn k L0)) =
    lp_halted X) in HhaltDyn.
  change (f_pc (ips_full (x64_ip_fixture_run tn k L0)) =
    lp_pc X) in HpcDyn.
  change (f_out (ips_full (x64_ip_fixture_run tn k L0)) =
    lp_out X) in HoutDyn.
  change (ips_ip (x64_ip_fixture_run tn k L0) =
    x64_block_offset fixture_prog_full
      (f_pc (ips_full (x64_ip_fixture_run tn k L0)))) in HipDyn.
  assert (HpcDyn' :
      f_pc (ips_full (x64_ip_fixture_run tn k L0)) = 98 \/
      f_pc (ips_full (x64_ip_fixture_run tn k L0)) = 28).
  { destruct HpcL as [H98 | H28].
    - left. rewrite HpcDyn. exact H98.
    - right. rewrite HpcDyn. exact H28. }
  assert (HhaltDyn' :
      f_halted (ips_full (x64_ip_fixture_run tn k L0)) = true).
  { rewrite HhaltDyn. exact Hhalt. }
  assert (Haddr : a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c Kw) 0)) = true).
  { exact (address_halted_of_native_halt m rows c Kw Hhaltm). }
  unfold X64BinaryHaltRunN.
  exists tn, Kw, m, k, X.
  split; [exact Hmpos|].
  split; [exact HmKw|].
  split; [exact HKw32|].
  split; [exact Hsum|].
  split; [exact Hge|].
  split; [exact Htn|].
  split; [exact HrunL|].
  split; [exact HsafeL|].
  split; [exact Hhalt|].
  split; [exact HpcL|].
  split; [exact Hrep|].
  split; [exact HhaltX|].
  split; [exact HcellX|].
  split; [exact HrepDyn|].
  split; [exact HhaltDyn'|].
  split; [exact HpcDyn'|].
  split; [exact HoutDyn|].
  split; [exact HipDyn|].
  split; [exact Htrace|].
  exact Haddr.
Qed.

Theorem x64_reference_halted_of_native_head_bounds :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig) (Kw m tn : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + tn <= 2 ^ 32)%nat ->
    (Kw + m + 1 < tn)%nat ->
    (264 <= tn)%nat ->
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c Kw)) = false) ->
    X64ReferenceHaltedRunN p rows c.
Proof.
  intros p rows c Kw m tn Hwf Hne Hlen Hok Hhalt0
    Hmpos HmKw HKw32 Htn Hsum Hge Hhaltm Hbefore.
  apply X64ReferenceHaltedRunN_of_binary_halt.
  exact (x64_binary_halt_of_native_head_bounds p rows c Kw m tn
    Hwf Hne Hlen Hok Hhalt0 Hmpos HmKw HKw32 Htn Hsum Hge
    Hhaltm Hbefore).
Qed.

Print Assumptions x64_binary_halt_of_native_head_bounds.
Print Assumptions x64_reference_halted_of_native_head_bounds.
