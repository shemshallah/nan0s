(** * Numeric Coq anchors for the external fixture-scale validation

    The independent Python x86-64 oracle executes the full fixture and
    records concrete byte sizes, block counts and final state values in
    [data/x64_ref_isa_external_audit.json].  This module proves the same
    numeric anchors directly in Coq, tying that external audit to the
    project definitions without requiring Coq to replay the full run in
    the kernel. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode LiteralImageData MinskyNaN16LiteralImage
  MinskyNaN16LiteralPuts MinskyNaN16LiteralRun MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86Output MinskyNaN16Action.

Open Scope nat_scope.

Definition x64_bytes_checksum_aux (acc : N) (bs : list N) : N :=
  fold_left
    (fun a b => N.land (N.add (N.mul a 131%N) b) (N.ones 64))
    bs acc.

Definition x64_bytes_checksum (bs : list N) : N :=
  x64_bytes_checksum_aux 0%N bs.

Lemma external_anchor_fixture_x64_checksum :
  x64_bytes_checksum (x64_reloc_program_bytes fixture_prog_full) =
  0x437F97D6A6588409%N.
Proof. vm_compute. reflexivity. Qed.

Lemma external_anchor_literal_words :
  List.length literal_image = 4366%nat.
Proof. exact literal_image_4366. Qed.

Lemma external_anchor_fixture_guest_words :
  List.length fixture_prog_full = 99%nat.
Proof. vm_compute. reflexivity. Qed.

Lemma external_anchor_fixture_x64_bytes :
  List.length fixture_x64 = 1647%nat.
Proof. vm_compute. reflexivity. Qed.

Lemma external_anchor_fixture_halt_offset :
  x64_block_offset fixture_prog_full 28 = 467.
Proof. vm_compute. reflexivity. Qed.

Lemma external_anchor_pass_length :
  List.length (lp_out_chars pass_string) = 22%nat.
Proof. vm_compute. reflexivity. Qed.

Theorem fixture_external_audit_anchors :
  List.length literal_image = 4366%nat /\
  List.length fixture_prog_full = 99%nat /\
  List.length fixture_x64 = 1647%nat /\
  x64_block_offset fixture_prog_full 28 = 467 /\
  x64_bytes_checksum (x64_reloc_program_bytes fixture_prog_full) =
    0x437F97D6A6588409%N /\
  List.length (lp_out_chars pass_string) = 22%nat /\
  lp_halted literal_final = true /\
  lp_pc literal_final = 28 /\
  lp_out literal_final = pass_string /\
  lget_reg (lp_reg literal_final) 1 = 4357 /\
  payload_word (mem_get (lp_mem literal_final) action_state_addr) = 2 /\
  payload_word (mem_get (lp_mem literal_final) action_head_addr) = 166 /\
  payload_word (mem_get (lp_mem literal_final) action_halt_addr) = 0.
Proof.
  destruct literal_full_run_pass as
    (Hhalt & Hpc & Hstate & Hhead & HhaltCell & Hout & Hr1 & _).
  split; [apply external_anchor_literal_words|].
  split; [apply external_anchor_fixture_guest_words|].
  split; [apply external_anchor_fixture_x64_bytes|].
  split; [apply external_anchor_fixture_halt_offset|].
  split; [apply external_anchor_fixture_x64_checksum|].
  split; [apply external_anchor_pass_length|].
  split; [exact Hhalt|].
  split; [exact Hpc|].
  split; [exact Hout|].
  split; [exact Hr1|].
  split; [exact Hstate|].
  split; [exact Hhead|exact HhaltCell].
Qed.

Print Assumptions external_anchor_literal_words.
Print Assumptions external_anchor_fixture_guest_words.
Print Assumptions external_anchor_fixture_x64_bytes.
Print Assumptions external_anchor_fixture_halt_offset.
Print Assumptions external_anchor_fixture_x64_checksum.
Print Assumptions external_anchor_pass_length.
Print Assumptions fixture_external_audit_anchors.
