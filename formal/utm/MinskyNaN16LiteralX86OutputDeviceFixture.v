(** * Fixture output-device run and x86 trace grounding

    The concrete N = 256 fixture device run built on the generic
    output-device model is proved to emit [pass_string] and to have the
    same character list as the published x86 output trace
    [x86_run_trace]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Output MinskyNaN16LiteralX86FullRun
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixtureRun
  MinskyNaN16LiteralX86OutputDevice.

Open Scope nat_scope.
Open Scope list_scope.

(** ** Fixture device run grounds the PASS output *)

Definition fixture_out_dev_init : X64OutputDevice :=
  x64_output_device_init.

Definition fixture_out_dev_final : X64OutputDevice :=
  x64_device_run 21025 fixture_prog_full fixture_hwr_bytes
    fixture_hwr_init fixture_out_dev_init.

Lemma fixture_output_device_run_relation :
  dev_out fixture_out_dev_final =
    hwr_out (x64_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
      fixture_hwr_init).
Proof.
  unfold fixture_out_dev_final, fixture_out_dev_init,
    x64_output_device_init.
  apply x64_device_run_out_eq.
  reflexivity.
Qed.

Lemma fixture_hwr_run_out_explicit :
  hwr_out (x64_hwr_run 21025 fixture_prog_full fixture_hwr_bytes
    fixture_hwr_init) = pass_string.
Proof.
  pose proof fixture_hwr_run_final as Hfinal.
  destruct Hfinal as [_ [_ [_ [_ [Hout [_ _]]]]]].
  unfold fixture_hwr_final in Hout.
  exact Hout.
Qed.

Lemma fixture_output_device_out :
  dev_out fixture_out_dev_final = pass_string.
Proof.
  transitivity (hwr_out (x64_hwr_run 21025 fixture_prog_full
    fixture_hwr_bytes fixture_hwr_init)).
  - apply fixture_output_device_run_relation.
  - apply fixture_hwr_run_out_explicit.
Qed.

Theorem fixture_output_device_final :
  dev_out fixture_out_dev_final = pass_string /\
  lp_out_chars (dev_out fixture_out_dev_final) =
    x86_run_trace 21025 (x86_state_of_lp lp_reset).
Proof.
  split.
  - exact fixture_output_device_out.
  - rewrite fixture_output_device_out.
    symmetry. exact fixture_x86_full_run_trace.
Qed.

Print Assumptions x64_hwr_step_out_non_putc.
Print Assumptions x64_hwr_step_out_putc.
Print Assumptions x64_device_apply_matches_hwr_step.
Print Assumptions x64_device_step_out.
Print Assumptions x64_device_run_out_eq.
Print Assumptions x64_putc_hook_char_matches_x86.
Print Assumptions fixture_output_device_out.
Print Assumptions fixture_output_device_final.
