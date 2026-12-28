(** * Binary byte-level witnesses automatically carry the reference certificate

    With the dynamic inspector obligations discharged, every concrete
    [X64BinaryHaltRunN] witness lifts to a reference-augmented
    [X64ReferenceHaltedRunN] witness without any extra checker premise.
    This also gives an unconditional binary-halting form of the windowed
    universality theorem and lifts every existing concrete family witness. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64Bit32Audit
  MinskyNaN16LiteralX64ReferenceWindow
  MinskyNaN16LiteralX64Unconditional
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX64FamilyBinaryHalt
  MinskyNaN16LiteralX64FamilyBoundaries
  MinskyNaN16LiteralX64FamilyExtra
  MinskyNaN16LiteralX64FamilyMore
  MinskyNaN16LiteralX64FamilyWidth
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteLift MinskyLeftInfiniteSentinel
  MinskyLeftInfiniteClockRun MinskyBookRawBuffer MinskyWideSource
  MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Theorem X64ReferenceHaltedRunN_of_binary_halt :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    X64BinaryHaltRunN p rows c ->
    X64ReferenceHaltedRunN p rows c.
Proof.
  intros p rows c [tn [Kw [m [k [X H]]]]].
  destruct H as
    (Hmpos & HmKw & HKw32 & Hltn & Hge264 & Htn &
     Hrun & Hsafe & Hhalt & Hpc & Hrep & Hhx & Hcell & HrepIP &
     Hfhalt & Hfpc & Hout & Hip & Htrace & Haddr).
  assert (HSm : S m < 2 ^ 32).
  { unfold tape_lo in Htn. lia. }
  assert (Hready : LPReadyN tn
      (x64_embedded_loop_init tn rows c Kw m)).
  { unfold x64_embedded_loop_init.
    apply LPReadyN_lp_loop_initN. exact HSm. }
  assert (Hfull : x64_embedded_full_check tn k
      (x64_embedded_loop_init tn rows c Kw m) [7] true true = true).
  { exact (x64_embedded_full_check_unconditional tn rows c Kw m k X
      Hready Hrun Hsafe Hhalt). }
  assert (Hcert : X64RefHaltedCertificate tn rows c Kw m k X).
  { exact (x64_embedded_full_check_reference_certificate
      tn rows c Kw m k k X HSm Hfull Hrun Hsafe Hhalt). }
  split.
  - exists tn, Kw, m, k, X.
    refine (conj Hmpos (conj HmKw (conj HKw32 (conj Hltn
      (conj Hge264 (conj Htn (conj Hrun (conj Hsafe (conj Hhalt
      (conj Hpc (conj Hrep (conj Hhx (conj Hcell (conj HrepIP
      (conj Hfhalt (conj Hfpc (conj Hout (conj Hip
      (conj Htrace Haddr)))))))))))))))))).
  - exists tn, Kw, m, k, X.
    split; [exact Hmpos|].
    split; [exact HmKw|].
    split; [exact HKw32|].
    split; [exact Hltn|].
    split; [exact Hge264|].
    split; [exact Htn|].
    split; [exact Hrun|].
    split; [exact Hsafe|].
    split; [exact Hhalt|].
    split; [exact Hfull|exact Hcert].
Qed.

Theorem X64ReferenceHaltedRunN_iff_binary_halt :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    X64ReferenceHaltedRunN p rows c <->
    X64BinaryHaltRunN p rows c.
Proof.
  intros p rows c. split.
  - intro H. exact (proj1 H).
  - intro H. exact (X64ReferenceHaltedRunN_of_binary_halt p rows c H).
Qed.

Theorem nan0s_unified_image_x64_binary_halt_full_iffN :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (lic_x64_window_halting rows c0 <->
     X64BinaryHaltRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0.
  pose proof (nan0s_unified_image_x64_reference_full_iffN p rows c0
    Hwf Hne Hlen Hok Hhalt0) as Hiff.
  split.
  - intro Hwin. destruct (proj1 Hiff Hwin) as [Hbin _]. exact Hbin.
  - intro Hbin. apply (proj2 Hiff).
    exact (X64ReferenceHaltedRunN_of_binary_halt p rows c0 Hbin).
Qed.

(** ** Concrete binary witnesses lifted to reference certificates *)

Definition refbin_p1 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1_x64_binary_halt.
Definition refbin_p1f :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1f_x64_binary_halt.
Definition refbin_p1l :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1l_x64_binary_halt.
Definition refbin_p1r :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1r_x64_binary_halt.
Definition refbin_p1r3 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1r3_x64_binary_halt.
Definition refbin_p1rf :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1rf_x64_binary_halt.
Definition refbin_p1w :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1w_x64_binary_halt.
Definition refbin_p2 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p2_x64_binary_halt.
Definition refbin_p2r :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p2r_x64_binary_halt.
Definition refbin_p2s :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p2s_x64_binary_halt.
Definition refbin_p3r :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p3r_x64_binary_halt.

Definition refbin_p1f_r1 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1f_r1_x64_binary_halt.
Definition refbin_p1f_r2 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1f_r2_x64_binary_halt.
Definition refbin_p1f_r3 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1f_r3_x64_binary_halt.

Definition refbin_p1r_r2 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1r_r2_x64_binary_halt.
Definition refbin_p1r_r3 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1r_r3_x64_binary_halt.
Definition refbin_p1w_r2 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1w_r2_x64_binary_halt.
Definition refbin_p1w_r1 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1w_r1_x64_binary_halt.
Definition refbin_p2r_r1 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p2r_r1_x64_binary_halt.
Definition refbin_p3r_r0 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p3r_r0_x64_binary_halt.
Definition refbin_pwl2 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ pwl2_x64_binary_halt.
Definition refbin_pwr2r0 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ pwr2r0_x64_binary_halt.

Definition refbin_p1r_fam0 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1r_fam0_x64_binary_halt.
Definition refbin_p1r_r1 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1r_r1_x64_binary_halt.
Definition refbin_p1w_r0 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p1w_r0_x64_binary_halt.
Definition refbin_p2r_r0 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ p2r_r0_x64_binary_halt.

Definition refbin_pwl1 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ pwl1_x64_binary_halt.
Definition refbin_pwl3 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ pwl3_x64_binary_halt.
Definition refbin_pwr3r0 :=
  X64ReferenceHaltedRunN_of_binary_halt _ _ _ pwr3r0_x64_binary_halt.

Print Assumptions X64ReferenceHaltedRunN_of_binary_halt.
Print Assumptions X64ReferenceHaltedRunN_iff_binary_halt.
Print Assumptions nan0s_unified_image_x64_binary_halt_full_iffN.
