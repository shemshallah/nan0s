(** * Full halted concrete x86 block run of the N = 256 fixture

    Closes the concrete loop-exit/puts tail at the x86 block level: from
    the reset state, the x86 block interpreter running [21025] steps
    reaches the halted state at pc 28 and emits exactly the PASS output
    string.  The proof instantiates the ready-safe refinement on the
    checked 21,025-step literal safety certificate and projects the
    published final-state facts through [x86_repN]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralMemory MinskyNaN16LiteralDecode
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Initial
  MinskyNaN16LiteralX86Output MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralWordBounds MinskyNaN16LiteralImage
  MinskyNaN16LiteralImageN LiteralImageData MinskyNaN16LiteralBridge
  MinskyNaN16LiteralRun MinskyNaN16LiteralCompatN
  MinskyNaN16LiteralCompatExecN MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralCapstoneN.

Open Scope nat_scope.

(** ** Readiness of the concrete reset state *)

Definition reset_tape : list N :=
  firstn 256 (skipn 4096 literal_image).

Lemma reset_tape_length : List.length reset_tape = 256.
Proof.
  unfold reset_tape.
  rewrite length_firstn, length_skipn, literal_image_4366.
  reflexivity.
Qed.

Lemma reset_tape_nth_lt64 :
  forall i, i < 256 ->
    (nth i reset_tape 0%N < 2 ^ 64)%N.
Proof.
  intros i Hi. unfold reset_tape.
  rewrite nth_firstn_lt by exact Hi.
  rewrite nth_skipn.
  apply literal_image_nth_lt64.
Qed.

Lemma MemP_words_lt64N_reset :
  MemP_words_lt64N 256 reset_mem.
Proof.
  rewrite <- mem_of_tape_reset.
  change (MemP_words_lt64N 256 (mem_of_tape reset_tape)).
  apply (MemP_words_lt64N_mem_of_tape_tn 256 reset_tape
    reset_tape_length).
  intros i Hi. apply reset_tape_nth_lt64.
  rewrite <- reset_tape_length. exact Hi.
Qed.

Lemma LPReadyN_lp_reset : LPReadyN 256 lp_reset.
Proof.
  constructor.
  - change (MemP_wfN 256 reset_mem).
    apply (proj2 (MemP_wfN_256 reset_mem)). apply MemP_wf_reset.
  - change (MemP_words_lt64N 256 reset_mem).
    exact MemP_words_lt64N_reset.
  - change (List.length regs0 = 16). reflexivity.
  - intros i Hi. change (lget_regN regs0 i < 2 ^ 32)%N.
    rewrite lget_regN_regs0.
    change (N.of_nat 0 < 2 ^ 32)%N.
    apply N_of_nat_lt_two32.
    pose proof one_lt_two32. lia.
Qed.

(** ** Safety certificate of the full 21,025-step literal run *)

Lemma fixture_safeN_reset :
  lp_run_safeN 256 21025 lp_reset fixture_prog_full.
Proof.
  apply (proj2 (lp_run_safeN_256_iff 21025 lp_reset fixture_prog_full)).
  apply lp_run_check_sound.
  unfold fixture_run_check.
  exact fixture_run_check_true.
Qed.

(** ** Full x86 block run refinement *)

Theorem fixture_x86_full_run_rep :
  x86_repN 256 (lp_runN 256 21025 lp_reset)
    (x86_run_block 21025 (x86_state_of_lp lp_reset)) /\
  LPReadyN 256 (lp_runN 256 21025 lp_reset).
Proof.
  assert (Hrep : x86_repN 256 lp_reset (x86_state_of_lp lp_reset)).
  { apply x86_repN_state_of_lp.
    - exact (lpr_len 256 lp_reset LPReadyN_lp_reset).
    - exact (lpr_regs 256 lp_reset LPReadyN_lp_reset).
    - change (0 < 4). lia.
    - exact (lpr_wf 256 lp_reset LPReadyN_lp_reset). }
  exact (x86_run_block_refines_of_ready_safeN 256 21025 lp_reset
    (x86_state_of_lp lp_reset) fixture_prog_full Hrep
    LPReadyN_lp_reset fixture_safeN_reset).
Qed.

Lemma lp_runN_256_reset_eq :
  lp_runN 256 21025 lp_reset = literal_final.
Proof.
  unfold literal_final. apply lp_runN_256.
Qed.

Opaque lp_runN x86_run_block x86_run_trace literal_final.

Theorem fixture_x86_full_run_halted :
  x_halted (x86_run_block 21025 (x86_state_of_lp lp_reset)) = true.
Proof.
  destruct fixture_x86_full_run_rep as [Hrep _].
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  rewrite Hhalt, lp_runN_256_reset_eq.
  destruct literal_full_run_pass as (Hh & _).
  exact Hh.
Qed.

Theorem fixture_x86_full_run_pc :
  x_pc (x86_run_block 21025 (x86_state_of_lp lp_reset)) = 28.
Proof.
  destruct fixture_x86_full_run_rep as [Hrep _].
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  rewrite Hpc, lp_runN_256_reset_eq.
  destruct literal_full_run_pass as (_ & HpcL & _).
  exact HpcL.
Qed.

Theorem fixture_x86_full_run_r1 :
  x_reg (x86_run_block 21025 (x86_state_of_lp lp_reset)) 1 = N.of_nat 4357.
Proof.
  destruct fixture_x86_full_run_rep as [Hrep _].
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  rewrite (Hreg 1 ltac:(lia)), lp_runN_256_reset_eq.
  destruct literal_full_run_pass as
    (_ & _ & _ & _ & _ & _ & Hr1 & _).
  apply N2Nat.inj.
  change (N.to_nat (lget_regN (lp_reg literal_final) 1) = 4357).
  exact Hr1.
Qed.

Theorem fixture_x86_full_run_trace :
  x86_run_trace 21025 (x86_state_of_lp lp_reset) =
  lp_out_chars pass_string.
Proof.
  assert (Hrep : x86_repN 256 lp_reset (x86_state_of_lp lp_reset)).
  { apply x86_repN_state_of_lp.
    - exact (lpr_len 256 lp_reset LPReadyN_lp_reset).
    - exact (lpr_regs 256 lp_reset LPReadyN_lp_reset).
    - change (0 < 4). lia.
    - exact (lpr_wf 256 lp_reset LPReadyN_lp_reset). }
  pose proof (x86_run_trace_refines_of_ready_safeN 256 21025 lp_reset
    (x86_state_of_lp lp_reset) fixture_prog_full Hrep
    LPReadyN_lp_reset fixture_safeN_reset) as Htrace.
  rewrite lp_runN_256_reset_eq in Htrace.
  destruct literal_full_run_pass as
    (_ & _ & _ & _ & _ & Hout & _).
  rewrite Hout in Htrace.
  change (lp_out_chars pass_string = x86_run_trace 21025
    (x86_state_of_lp lp_reset)) in Htrace.
  symmetry. exact Htrace.
Qed.

Theorem fixture_x86_full_run_final :
  x_halted (x86_run_block 21025 (x86_state_of_lp lp_reset)) = true /\
  x_pc (x86_run_block 21025 (x86_state_of_lp lp_reset)) = 28 /\
  x_reg (x86_run_block 21025 (x86_state_of_lp lp_reset)) 1 =
    N.of_nat 4357 /\
  x86_run_trace 21025 (x86_state_of_lp lp_reset) =
    lp_out_chars pass_string.
Proof.
  repeat split.
  - exact fixture_x86_full_run_halted.
  - exact fixture_x86_full_run_pc.
  - exact fixture_x86_full_run_r1.
  - exact fixture_x86_full_run_trace.
Qed.

Print Assumptions LPReadyN_lp_reset.
Print Assumptions fixture_safeN_reset.
Print Assumptions fixture_x86_full_run_rep.
Print Assumptions fixture_x86_full_run_halted.
Print Assumptions fixture_x86_full_run_pc.
Print Assumptions fixture_x86_full_run_r1.
Print Assumptions fixture_x86_full_run_trace.
Print Assumptions fixture_x86_full_run_final.
