(** * Master fixture architecture capstone

    Collects the final fixture certificate in one theorem: canonical VM
    projection, literal-image representation, dynamic byte-IP loop,
    coupled relocated hardware, combined full checker and component
    checkers, independent reference-ISA final relation/RIP/halting,
    full-state driver equality, output-device and byte-fetch trace. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralImage MinskyNaN16LiteralMemory
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge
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
  MinskyNaN16LiteralX86RefIsaDynamic
  MinskyNaN16LiteralX86RefIsaFullCheckFixture
  MinskyNaN16LiteralX86OutputDevice
  MinskyNaN16LiteralX86OutputDeviceFixture
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RelocFixtureRun MinskyNaN16LiteralX86FullRun
  MinskyNaN16LiteralX86IpConcrete
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64ArchitectureCapstone
  MinskyNaN16LiteralX64OutputCapstone
  MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralVMProjection
  MinskyNaN16LiteralArchitectureCapstone
  MinskyNaN16LiteralRun MinskyNaN16Action.

Open Scope nat_scope.

Theorem fixture_master_capstone :
  exists vm,
    Rlp literal_final vm /\
    vm_pc vm = 28 /\
    vm_halted vm = true /\
    vm_reg vm 1 = 4357 /\
    vm_mem vm action_state_addr = 2 /\
    vm_mem vm action_head_addr = 166 /\
    vm_mem vm action_halt_addr = 0 /\
    x64_embedded_full_check 256 21025 lp_reset [] true true = true /\
    x64_hwr_lp_ok_check 256 fixture_prog_full 21025 lp_reset [] = true /\
    x64_ref_lp_shadow_check 256 fixture_prog_full 21025 lp_reset
      [] true true = true /\
    X64RefRel (hwr_hw fixture_hwr_final)
      (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
        fixture_hwr_init fixture_hwr_init_ref) /\
    ri_rip (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
        fixture_hwr_init fixture_hwr_init_ref) =
      x64_block_offset fixture_prog_full 28 /\
    ri_halted (x64_ref_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
        fixture_hwr_init fixture_hwr_init_ref) = true /\
    hwr_full fixture_hwr_final =
      x64_driver_run 21025 fixture_prog_full
        (x64_full_state_of_lp 256 lp_reset) /\
    ips_full fixture_x64_ip_final = hwr_full fixture_hwr_final /\
    ips_full fixture_x64_ip_final =
      x64_driver_run 21025 fixture_prog_full
        (x64_full_state_of_lp 256 lp_reset) /\
    f_halted (ips_full fixture_x64_ip_final) = true /\
    f_pc (ips_full fixture_x64_ip_final) = 28 /\
    f_out (ips_full fixture_x64_ip_final) = pass_string /\
    hw_halted (hwr_hw fixture_hwr_final) = true /\
    hw_ip (hwr_hw fixture_hwr_final) =
      x64_block_offset fixture_prog_full 28 /\
    hwr_out fixture_hwr_final = pass_string /\
    dev_out fixture_out_dev_final = pass_string /\
    Z64FullRep 256 literal_final (ips_full fixture_x64_ip_final) /\
    x64_byte_run_trace 21025 fixture_prog_full
      (map x64_block_bytes fixture_prog_full)
      (x64_full_state_of_lp 256 lp_reset).
Proof.
  destruct fixture_architecture_capstone as
    [vm (Hrlp & HvmPc & HvmHalt & HvmReg1 & HvmState & HvmHead &
     HvmHaltCell & HfullEq & _HrelHwr & HdynHalt & HhwHalt &
     HdynPc & HdynOut & HhwrOut & _HdynIp & HhwIp & HrepDyn &
     HinitRel & HinitRip & HinitRsp & HinitHalt & HinitStack &
     HdevOut)].
  destruct fixture_embedded_full_check_checks as
    (HfullCheck & HhwrCheck & HshadowCheck).
  destruct fixture_ref_hwr_driver_agreement as
    (HrelRef & HfullDriver & HrefRip & HrefHalt & _HrefOut &
     _HhwHalt2 & _HhwIp2).
  destruct fixture_x64_driver_run_with_byte_fetch as
    (_HrepFetch & Htrace).
  exists vm.
  split; [exact Hrlp|].
  split; [exact HvmPc|].
  split; [exact HvmHalt|].
  split; [exact HvmReg1|].
  split; [exact HvmState|].
  split; [exact HvmHead|].
  split; [exact HvmHaltCell|].
  split; [exact HfullCheck|].
  split; [exact HhwrCheck|].
  split; [exact HshadowCheck|].
  split; [exact HrelRef|].
  split; [exact HrefRip|].
  split; [exact HrefHalt|].
  split; [exact HfullDriver|].
  split; [exact HfullEq|].
  split.
  { transitivity (hwr_full fixture_hwr_final).
    - exact HfullEq.
    - exact HfullDriver. }
  split; [exact HdynHalt|].
  split; [exact HdynPc|].
  split; [exact HdynOut|].
  split; [exact HhwHalt|].
  split; [exact HhwIp|].
  split; [exact HhwrOut|].
  split; [exact HdevOut|].
  split; [exact HrepDyn|exact Htrace].
Qed.

Print Assumptions fixture_master_capstone.
