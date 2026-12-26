(** * Architecture capstone: checker-parametric universality and fixture

    Packages the x86-64 universality theorem with an explicit boolean
    checker premise, and assembles one concrete fixture capstone across
    the canonical VM, literal final state, dynamic byte-IP x86-64 loop,
    relocated coupled hardware driver, output device, and reference-ISA
    initial state. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralPuts MinskyNaN16LiteralMemory
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralBridge MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Initial MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86IpConcrete
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86HwBlock
  MinskyNaN16LiteralX86RelocLayout MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocStep MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture MinskyNaN16LiteralX86RelocFixtureRun
  MinskyNaN16LiteralX86Output MinskyNaN16LiteralX86OutputDevice
  MinskyNaN16LiteralX86OutputDeviceFixture
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge
  MinskyNaN16LiteralX86FullRun MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Universality
  MinskyNaN16LiteralX64ArchitectureCapstone
  MinskyNaN16LiteralVMProjection MinskyNaN16LiteralRun
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralWanderN
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Theorem nan0s_unified_image_x64_binary_halt_iffN_of_checker :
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
      exists bound,
        x64_run_extra_halted_check tn bound
          (x64_embedded_loop_init tn rows c0 Kw m) = true) ->
    (left_infinite_eventually_halts rows c0 <->
     X64BinaryHaltRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hbound Hcheck.
  apply (nan0s_unified_image_x64_binary_halt_iffN
    p rows c0 Hwf Hne Hlen Hok Hhalt0 Hbound).
  intros tn Kw m k X Hmpos HmKw HKw32 Hsum Hge Htn
    Hhaltm Hbefore Hrun Hsafe Hhalt.
  destruct (Hcheck tn Kw m k X Hmpos HmKw HKw32 Hsum Hge Htn
    Hhaltm Hbefore Hrun Hsafe Hhalt) as [bound Hchk].
  destruct (x64_run_extra_halted_check_sound tn bound
    (x64_embedded_loop_init tn rows c0 Kw m) Hchk)
    as [HhaltBound HextraBound].
  assert (Hhaltk : lp_halted (lp_runN tn k
      (x64_embedded_loop_init tn rows c0 Kw m)) = true).
  { rewrite Hrun. exact Hhalt. }
  exact (x64_run_extra_halted_eq tn bound k
    (x64_embedded_loop_init tn rows c0 Kw m)
    HhaltBound HextraBound Hhaltk).
Qed.

Theorem fixture_architecture_capstone :
  exists vm,
    Rlp literal_final vm /\
    vm_pc vm = 28 /\
    vm_halted vm = true /\
    vm_reg vm 1 = 4357 /\
    vm_mem vm action_state_addr = 2 /\
    vm_mem vm action_head_addr = 166 /\
    vm_mem vm action_halt_addr = 0 /\
    ips_full fixture_x64_ip_final = hwr_full fixture_hwr_final /\
    x64_hwr_rel fixture_prog_full fixture_hwr_final /\
    f_halted (ips_full fixture_x64_ip_final) = true /\
    hw_halted (hwr_hw fixture_hwr_final) = true /\
    f_pc (ips_full fixture_x64_ip_final) = 28 /\
    f_out (ips_full fixture_x64_ip_final) = pass_string /\
    hwr_out fixture_hwr_final = pass_string /\
    ips_ip fixture_x64_ip_final =
      x64_block_offset fixture_prog_full 28 /\
    hw_ip (hwr_hw fixture_hwr_final) =
      x64_block_offset fixture_prog_full 28 /\
    Z64FullRep 256 literal_final (ips_full fixture_x64_ip_final) /\
    X64RefRel fixture_hwr_init_hw fixture_hwr_init_ref /\
    ri_rip fixture_hwr_init_ref = 0 /\
    ri_rsp fixture_hwr_init_ref = 64 /\
    ri_halted fixture_hwr_init_ref = false /\
    ri_stack fixture_hwr_init_ref = repeat 0%N 64 /\
    dev_out fixture_out_dev_final = pass_string.
Proof.
  destruct fixture_vm_final_state as [vm Hvm].
  destruct Hvm as
    (Hrlp & HvmPc & HvmHalt & HvmReg1 & _ & HvmState & HvmHead &
     HvmHaltCell).
  destruct fixture_dynamic_hwr_agreement as
    (Hfull & Hrel & HdynIp & HhwrIp & HdynHalt & HhwrHalt & HdynPc &
     HdynOut & HhwrOut & HrepDyn).
  destruct fixture_hwr_init_ref_rel as
    (HinitRel & Hrip & Hrsp & HinitHalted & Hstack).
  pose proof fixture_output_device_out as HdevOut.
  exists vm.
  split; [exact Hrlp|].
  split; [exact HvmPc|].
  split; [exact HvmHalt|].
  split; [exact HvmReg1|].
  split; [exact HvmState|].
  split; [exact HvmHead|].
  split; [exact HvmHaltCell|].
  split; [exact Hfull|].
  split; [exact Hrel|].
  split; [exact HdynHalt|].
  split; [exact HhwrHalt|].
  split; [exact HdynPc|].
  split; [exact HdynOut|].
  split; [exact HhwrOut|].
  split; [exact HdynIp|].
  split; [exact HhwrIp|].
  split; [exact HrepDyn|].
  split; [exact HinitRel|].
  split; [exact Hrip|].
  split; [exact Hrsp|].
  split; [exact HinitHalted|].
  split; [exact Hstack|exact HdevOut].
Qed.

Print Assumptions nan0s_unified_image_x64_binary_halt_iffN_of_checker.
Print Assumptions fixture_architecture_capstone.
