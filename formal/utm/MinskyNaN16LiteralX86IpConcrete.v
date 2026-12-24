(** * Concrete dynamic byte-IP run of the assembled fixture

    Combines the dynamic byte-offset IP loop with the verified initial
    full state and the 21,025-step fixture run.  Running the flat
    assembled bytes [fixture_x64] through [x64_ip_dynamic_run] from
    [fixture_x64_ip_state0] yields a full state that is
    [Z64FullRep]-related to the literal final state, halts at pc 28 and
    carries the exact PASS output string. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX86FullRun
  MinskyNaN16LiteralX64FullRun MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpLoop MinskyNaN16LiteralX86IpStep
  MinskyNaN16LiteralX86IpAll MinskyNaN16LiteralX86IpProgram.

Open Scope nat_scope.

Definition fixture_x64_ip_state0 : X64IpState :=
  fixture_x64_ip_initial (x64_full_state_of_lp 256 lp_reset).

Definition fixture_x64_ip_final : X64IpState :=
  x64_ip_dynamic_run 21025 fixture_prog_full fixture_x64
    fixture_x64_ip_state0.

Lemma fixture_x64_ip_final_eq_driver :
  ips_full fixture_x64_ip_final =
  x64_driver_run 21025 fixture_prog_full
    (x64_full_state_of_lp 256 lp_reset).
Proof.
  unfold fixture_x64_ip_final, fixture_x64_ip_state0.
  apply fixture_x64_ip_dynamic_run_eq_driver.
Qed.

Theorem fixture_x64_ip_dynamic_run_rep :
  Z64FullRep 256 (lp_runN 256 21025 lp_reset)
    (ips_full fixture_x64_ip_final).
Proof.
  rewrite fixture_x64_ip_final_eq_driver.
  exact fixture_x64_driver_run_rep.
Qed.

Theorem fixture_x64_ip_dynamic_run_halted :
  f_halted (ips_full fixture_x64_ip_final) = true.
Proof.
  rewrite fixture_x64_ip_final_eq_driver.
  exact fixture_x64_driver_run_halted.
Qed.

Theorem fixture_x64_ip_dynamic_run_pc :
  f_pc (ips_full fixture_x64_ip_final) = 28.
Proof.
  rewrite fixture_x64_ip_final_eq_driver.
  exact fixture_x64_driver_run_pc.
Qed.

Theorem fixture_x64_ip_dynamic_run_out :
  f_out (ips_full fixture_x64_ip_final) = pass_string.
Proof.
  rewrite fixture_x64_ip_final_eq_driver.
  exact fixture_x64_driver_run_out.
Qed.

Theorem fixture_x64_ip_dynamic_run_final :
  Z64FullRep 256 (lp_runN 256 21025 lp_reset)
    (ips_full fixture_x64_ip_final) /\
  f_halted (ips_full fixture_x64_ip_final) = true /\
  f_pc (ips_full fixture_x64_ip_final) = 28 /\
  f_out (ips_full fixture_x64_ip_final) = pass_string.
Proof.
  exact (conj fixture_x64_ip_dynamic_run_rep
    (conj fixture_x64_ip_dynamic_run_halted
      (conj fixture_x64_ip_dynamic_run_pc
        fixture_x64_ip_dynamic_run_out))).
Qed.

Print Assumptions fixture_x64_ip_final_eq_driver.
Print Assumptions fixture_x64_ip_dynamic_run_rep.
Print Assumptions fixture_x64_ip_dynamic_run_halted.
Print Assumptions fixture_x64_ip_dynamic_run_pc.
Print Assumptions fixture_x64_ip_dynamic_run_out.
Print Assumptions fixture_x64_ip_dynamic_run_final.
