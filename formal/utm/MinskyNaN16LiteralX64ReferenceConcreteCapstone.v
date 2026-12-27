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
  MinskyNaN16LiteralUnifiedP1 MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1FFam MinskyNaN16LiteralUnifiedP1L
  MinskyNaN16LiteralUnifiedP1R
  MinskyLeftInfinite MinskyWideSource MinskyBookRawBuffer
  MinskyLeftInfiniteEncode
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun.

Open Scope nat_scope.

Theorem concrete_reference_augmented_capstone :
  left_infinite_eventually_halts [p1_row] p1_start /\
  X64ReferenceHaltedRunN 1 [p1_row] p1_start /\
  left_infinite_eventually_halts p1r_rows (p1f_shift_start 1) /\
  X64ReferenceHaltedRunN 1 p1r_rows (p1f_shift_start 1) /\
  left_infinite_eventually_halts p1l_rows p1l_start /\
  X64ReferenceHaltedRunN 1 p1l_rows p1l_start.
Proof.
  refine (conj p1_source_halting
    (conj p1_x64_reference_halted_run
      (conj (p1f_R_eventually_halts 1)
        (conj p1f_r1_x64_reference_halted_run
          (conj (p1l_R_eventually_halts 0)
            p1l_x64_reference_halted_run))))).
Qed.

Print Assumptions concrete_reference_augmented_capstone.
