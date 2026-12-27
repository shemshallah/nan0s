(** * Concrete reference-augmented source capstone

    Packages the three concrete reference-augmented universality
    instances currently certified at the x86-64 byte level:
    immediate boundary [p1], shifted lookup failure [p1f, R=1] and
    the one-row left-move source [p1l].  Each comes with both source
    halting and its synchronized reference/hardware halted certificate. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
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
  MinskyNaN16LiteralX86RefIsaEmbeddedInitial
  MinskyNaN16LiteralX86RefIsaFullCheckFixture
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Universality MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceConcrete
  MinskyNaN16LiteralX64ReferenceConcreteLookup
  MinskyNaN16LiteralX64ReferenceConcreteLeft
  MinskyNaN16LiteralX64ReferenceConcreteWide
  MinskyNaN16LiteralX64ReferenceConcreteThree
  MinskyNaN16LiteralUnifiedP1 MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1FFam MinskyNaN16LiteralUnifiedP1L
  MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP2R MinskyNaN16LiteralUnifiedP2RFam
  MinskyNaN16LiteralUnifiedP3R MinskyNaN16LiteralUnifiedP3RFam
  MinskyLeftInfinite MinskyWideSource MinskyBookRawBuffer
  MinskyLeftInfiniteEncode
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyAddressRefinement MinskyTable MinskyTableData
  MinskyNaN16Universality.

Open Scope nat_scope.

(** ** Reverse projection and unconditional concrete equivalences *)

Theorem X64ReferenceHaltedRunN_source_halt :
  forall (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    X64ReferenceHaltedRunN p rows c ->
    left_infinite_eventually_halts rows c.
Proof.
  intros p rows c Hwf Hne Hlen Hok [Hbinary _].
  destruct (X64BinaryHaltRunN_addr p rows c Hbinary)
    as [Kw [m [HmKw Haddr]]].
  assert (HcfgRun : c_halted (run m
      (lic_native_init rows c Kw)) = true).
  { destruct (every_zipper_run_has_address_refinement m
      (lic_native_init rows c Kw) 0) as [_ [Hh _]].
    rewrite Hh. exact Haddr. }
  apply (proj2 (lic_lifted_halting_equivalence p rows c
    Hwf Hne Hlen Hok)).
  exists Kw, m. split; [exact HmKw|].
  unfold lic_native_init in HcfgRun. exact HcfgRun.
Qed.

Theorem X64ReferenceHaltedRunN_iff_of_witness :
  forall (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    X64ReferenceHaltedRunN p rows c ->
    (left_infinite_eventually_halts rows c <->
     X64ReferenceHaltedRunN p rows c).
Proof.
  intros p rows c Hwf Hne Hlen Hok Hwit.
  split; [intro; exact Hwit|].
  exact (X64ReferenceHaltedRunN_source_halt p rows c
    Hwf Hne Hlen Hok).
Qed.

Theorem p1_x64_reference_halt_iff :
  left_infinite_eventually_halts [p1_row] p1_start <->
  X64ReferenceHaltedRunN 1 [p1_row] p1_start.
Proof.
  exact (X64ReferenceHaltedRunN_iff_of_witness 1 [p1_row] p1_start
    p1_rows_wellformed p1_rows_nonempty p1_state_length
    p1_left_infinite_ok p1_x64_reference_halted_run).
Qed.

Theorem p1f_r1_x64_reference_halt_iff :
  left_infinite_eventually_halts p1r_rows (p1f_shift_start 1) <->
  X64ReferenceHaltedRunN 1 p1r_rows (p1f_shift_start 1).
Proof.
  exact (X64ReferenceHaltedRunN_iff_of_witness 1 p1r_rows
    (p1f_shift_start 1) p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length 1) (p1f_shift_left_infinite_ok 1)
    p1f_r1_x64_reference_halted_run).
Qed.

Theorem p1l_x64_reference_halt_iff :
  left_infinite_eventually_halts p1l_rows p1l_start <->
  X64ReferenceHaltedRunN 1 p1l_rows p1l_start.
Proof.
  exact (X64ReferenceHaltedRunN_iff_of_witness 1 p1l_rows p1l_start
    p1l_rows_wellformed p1l_rows_nonempty (p1l_R_state_length 0)
    (p1l_R_left_infinite_ok 0) p1l_x64_reference_halted_run).
Qed.

Theorem p2r_r1_x64_reference_halt_iff :
  left_infinite_eventually_halts p2r_rows (p2r_start_R 1) <->
  X64ReferenceHaltedRunN 2 p2r_rows (p2r_start_R 1).
Proof.
  exact (X64ReferenceHaltedRunN_iff_of_witness 2 p2r_rows
    (p2r_start_R 1) p2r_rows_wellformed p2r_rows_nonempty
    (p2r_start_R_state_length 1) (p2r_start_R_left_infinite_ok 1)
    p2r_r1_x64_reference_halted_run).
Qed.

Theorem p3r_r0_x64_reference_halt_iff :
  left_infinite_eventually_halts p3r_rows (p3r_start_R 0) <->
  X64ReferenceHaltedRunN 3 p3r_rows (p3r_start_R 0).
Proof.
  exact (X64ReferenceHaltedRunN_iff_of_witness 3 p3r_rows
    (p3r_start_R 0) p3r_rows_wellformed p3r_rows_nonempty
    (p3r_start_R_state_length 0) (p3r_start_R_left_infinite_ok 0)
    p3r_r0_x64_reference_halted_run).
Qed.

Theorem concrete_reference_augmented_capstone :
  left_infinite_eventually_halts [p1_row] p1_start /\
  X64ReferenceHaltedRunN 1 [p1_row] p1_start /\
  left_infinite_eventually_halts p1r_rows (p1f_shift_start 1) /\
  X64ReferenceHaltedRunN 1 p1r_rows (p1f_shift_start 1) /\
  left_infinite_eventually_halts p1l_rows p1l_start /\
  X64ReferenceHaltedRunN 1 p1l_rows p1l_start /\
  left_infinite_eventually_halts p2r_rows (p2r_start_R 1) /\
  X64ReferenceHaltedRunN 2 p2r_rows (p2r_start_R 1) /\
  left_infinite_eventually_halts p3r_rows (p3r_start_R 0) /\
  X64ReferenceHaltedRunN 3 p3r_rows (p3r_start_R 0).
Proof.
  refine (conj p1_source_halting
    (conj p1_x64_reference_halted_run
      (conj (p1f_R_eventually_halts 1)
        (conj p1f_r1_x64_reference_halted_run
          (conj (p1l_R_eventually_halts 0)
            (conj p1l_x64_reference_halted_run
              (conj (p2r_R_eventually_halts 1)
                (conj p2r_r1_x64_reference_halted_run
                  (conj (p3r_R_eventually_halts 0)
                    p3r_r0_x64_reference_halted_run)))))))))).
Qed.

Print Assumptions X64ReferenceHaltedRunN_source_halt.
Print Assumptions X64ReferenceHaltedRunN_iff_of_witness.
Print Assumptions p1_x64_reference_halt_iff.
Print Assumptions p1f_r1_x64_reference_halt_iff.
Print Assumptions p1l_x64_reference_halt_iff.
Print Assumptions p2r_r1_x64_reference_halt_iff.
Print Assumptions p3r_r0_x64_reference_halt_iff.
Print Assumptions concrete_reference_augmented_capstone.
