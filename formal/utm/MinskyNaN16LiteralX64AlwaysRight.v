(** * Always-right source witness at the x86-64 dynamic byte-IP level

    Lifts the concrete always-right [N = 512] witness to the x86-64
    dynamic byte-IP loop, discharging the extra address bounds by the
    combined checker and exposing the final halted x86-64 state, PC
    disjunction, output equality, block-offset byte IP and byte-fetch
    trace. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralBridge MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralLoaderN MinskyNaN16LiteralImageN
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralLoopControlN
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralLoopFrame
  MinskyNaN16LiteralLoopFrameN MinskyNaN16LiteralLoopHalt
  MinskyNaN16LiteralLoopHaltN MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralLoopIterN MinskyNaN16LiteralLoopSafe
  MinskyNaN16LiteralLoopSafeN MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralLoopRepN MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralStaticSafety MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Initial MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX86LoopHalt MinskyNaN16LiteralX86MainExit
  MinskyNaN16LiteralX86PutsHalt MinskyNaN16LiteralX86MainHalt
  MinskyNaN16LiteralX86MainPrefix MinskyNaN16LiteralX86MainCompare
  MinskyNaN16LiteralX86MainArith MinskyNaN16LiteralX86MainTest
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX64RunProjection
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX86AlwaysRight
  MinskyNaN16LiteralX64FullRun MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralWanderN
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

(** Keep the large concrete run opaque during conversion. *)
Opaque lp_run lp_runN x64_driver_run x64_full_state_of_lp.

Definition always_right_x64_loop0 : LPState :=
  x64_embedded_loop_init 512 always_right_rows lic_always_right_start 128 527.

Definition always_right_x64_bound : nat := 1000000.

Lemma always_right_x64_check :
  x64_run_extra_halted_check 512 always_right_x64_bound
    always_right_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Lemma always_right_x64_mlt : S 527 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with (m := 2 ^ 10).
  - apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma always_right_x64_tape_bound : tape_lo + 512 <= 2 ^ 32.
Proof. exact tape_lo_512_bound. Qed.

Lemma always_right_x64_ready :
  LPReadyN 512 always_right_x64_loop0.
Proof.
  unfold always_right_x64_loop0, x64_embedded_loop_init.
  apply LPReadyN_lp_loop_initN. exact always_right_x64_mlt.
Qed.

Lemma always_right_x64_klt :
  lp_k always_right_x64_loop0 < 4.
Proof.
  unfold always_right_x64_loop0, x64_embedded_loop_init, lp_loop_initN.
  cbn [lp_k]. lia.
Qed.

Theorem always_right_x64_binary_halt_512 :
  exists k X,
    lp_runN 512 k always_right_x64_loop0 = X /\
    lp_run_safeN 512 k always_right_x64_loop0 fixture_prog_full /\
    lp_halted X = true /\
    (lp_pc X = 98 \/ lp_pc X = 28) /\
    x86_repN 512 X
      (x86_run_block k (x86_state_of_lp always_right_x64_loop0)) /\
    x_halted
      (x86_run_block k (x86_state_of_lp always_right_x64_loop0)) = true /\
    x86_halt_cell_nonzero
      (x86_run_block k (x86_state_of_lp always_right_x64_loop0)) /\
    Z64FullRep 512 X
      (ips_full (x64_ip_fixture_run 512 k always_right_x64_loop0)) /\
    f_halted
      (ips_full (x64_ip_fixture_run 512 k always_right_x64_loop0)) = true /\
    (f_pc (ips_full (x64_ip_fixture_run 512 k always_right_x64_loop0)) = 98 \/
     f_pc (ips_full (x64_ip_fixture_run 512 k always_right_x64_loop0)) = 28) /\
    f_out
      (ips_full (x64_ip_fixture_run 512 k always_right_x64_loop0)) =
      lp_out X /\
    ips_ip (x64_ip_fixture_run 512 k always_right_x64_loop0) =
      x64_block_offset fixture_prog_full
        (f_pc (ips_full
          (x64_ip_fixture_run 512 k always_right_x64_loop0))) /\
    x64_byte_run_trace k fixture_prog_full
      (map x64_block_bytes fixture_prog_full)
      (x64_full_state_of_lp 512 always_right_x64_loop0) /\
    a_halted (address_run 527 address_step_indexed
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0)) = true.
Proof.
  destruct (embed_x86_binary_halt_pc_of_head_boundsN 512
    always_right_rows lic_always_right_start 128 527
    always_right_x64_tape_bound eq_refl
    always_right_cfg_halted_527 always_right_cfg_not_halted_before
    ltac:(lia) always_right_x64_mlt
    ltac:(intros i Hi; destruct (always_right_head_bounds_512 i ltac:(lia))
      as [B1 _]; exact B1)
    ltac:(intros i Hi; destruct (always_right_head_bounds_512 i Hi)
      as [_ B2]; exact B2)
    ltac:(lia))
    as [k [X (Hrun & Hsafe & Hhalt & Hrep & HhaltX &
              HcellX & HpcL & HpcX)]].
  assert (HrunL : lp_runN 512 k always_right_x64_loop0 = X).
  { unfold always_right_x64_loop0, x64_embedded_loop_init. exact Hrun. }
  assert (HsafeL : lp_run_safeN 512 k always_right_x64_loop0
      fixture_prog_full).
  { unfold always_right_x64_loop0, x64_embedded_loop_init. exact Hsafe. }
  destruct (x64_run_extra_halted_check_sound 512
    always_right_x64_bound always_right_x64_loop0
    always_right_x64_check) as [HhaltBound HextraBound].
  assert (Hhaltk : lp_halted (lp_runN 512 k always_right_x64_loop0) = true).
  { rewrite HrunL. exact Hhalt. }
  assert (Hextrak : x64_run_extra 512 k always_right_x64_loop0).
  { exact (x64_run_extra_halted_eq 512 always_right_x64_bound k
      always_right_x64_loop0 HhaltBound HextraBound Hhaltk). }
  destruct (x64_ip_dynamic_run_state_of_lp_projection 512 k
    always_right_x64_loop0 fixture_prog_full
    fixture_x64_prog_blocks_wf always_right_x64_ready
    always_right_x64_klt HsafeL Hextrak)
    as (_ & HrepDyn & HhaltDyn & HpcDyn & HoutDyn & HipDyn & Htrace).
  rewrite HrunL in HrepDyn, HhaltDyn, HpcDyn, HoutDyn.
  change (Z64FullRep 512 X
    (ips_full (x64_ip_fixture_run 512 k always_right_x64_loop0)))
    in HrepDyn.
  change (f_halted (ips_full
      (x64_ip_fixture_run 512 k always_right_x64_loop0)) = lp_halted X)
    in HhaltDyn.
  change (f_pc (ips_full
      (x64_ip_fixture_run 512 k always_right_x64_loop0)) = lp_pc X)
    in HpcDyn.
  change (f_out (ips_full
      (x64_ip_fixture_run 512 k always_right_x64_loop0)) = lp_out X)
    in HoutDyn.
  change (ips_ip (x64_ip_fixture_run 512 k always_right_x64_loop0) =
    x64_block_offset fixture_prog_full
      (f_pc (ips_full
        (x64_ip_fixture_run 512 k always_right_x64_loop0)))) in HipDyn.
  assert (HhaltDyn' : f_halted (ips_full
      (x64_ip_fixture_run 512 k always_right_x64_loop0)) = true).
  { rewrite HhaltDyn. exact Hhalt. }
  assert (HpcDyn' :
      f_pc (ips_full
        (x64_ip_fixture_run 512 k always_right_x64_loop0)) = 98 \/
      f_pc (ips_full
        (x64_ip_fixture_run 512 k always_right_x64_loop0)) = 28).
  { destruct HpcL as [H98 | H28].
    - left. rewrite HpcDyn. exact H98.
    - right. rewrite HpcDyn. exact H28. }
  assert (Haddr : a_halted (address_run 527 address_step_indexed
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0)) = true).
  { exact (address_halted_of_native_halt 527 always_right_rows
      lic_always_right_start 128 always_right_cfg_halted_527). }
  exists k, X.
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

Print Assumptions always_right_x64_check.
Print Assumptions always_right_x64_mlt.
Print Assumptions always_right_x64_tape_bound.
Print Assumptions always_right_x64_ready.
Print Assumptions always_right_x64_klt.
Print Assumptions always_right_x64_binary_halt_512.
