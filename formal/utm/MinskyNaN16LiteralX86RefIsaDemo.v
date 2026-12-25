(** * Concrete reference-ISA runs for the used x64 subset

    These certificates instantiate the reference x86-64 subset model
    [MinskyNaN16LiteralX86RefIsa.v] on the small assembled programs of
    [MinskyNaN16LiteralX86ByteControl.v]:

    - unconditional byte jump;
    - conditional branch taken and fall-through;
    - byte-linear countdown loop;
    - immediate store/load through the hardware data memory;
    - a one-instruction RET on an empty stack, exercising the explicit
      halt-on-empty semantic choice.

    Each theorem records the run relation plus the final architectural
    RIP/RSP/halt/register (and memory) projection. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86RefIsaData
  MinskyNaN16LiteralX86RefIsa.

Open Scope nat_scope.

(** ** Unconditional byte jump *)

Lemma x64_ref_jump_ok_bool :
  x64_ref_run_ok_bool 3 hw_jump_bytes x64_ref_init = true.
Proof. vm_compute. reflexivity. Qed.

Theorem x64_ref_jump_run_spec :
  X64RefRel hw_jump_final (x64_ref_run 3 hw_jump_bytes x64_ref_init) /\
  ri_rip (x64_ref_run 3 hw_jump_bytes x64_ref_init) = 10 /\
  ri_rsp (x64_ref_run 3 hw_jump_bytes x64_ref_init) = 64 /\
  ri_halted (x64_ref_run 3 hw_jump_bytes x64_ref_init) = true /\
  N.land (ri_rax (x64_ref_run 3 hw_jump_bytes x64_ref_init))
    word_mask32 = 5%N.
Proof.
  split.
  { apply x64_ref_run_rel.
    - exact x64_ref_init_rel.
    - apply x64_ref_run_ok_bool_sound. exact x64_ref_jump_ok_bool. }
  vm_compute. repeat split; reflexivity.
Qed.

(** ** Conditional branch: taken *)

Lemma x64_ref_jcc_ne_ok_bool :
  x64_ref_run_ok_bool 5 hw_jcc_ne_bytes x64_ref_init = true.
Proof. vm_compute. reflexivity. Qed.

Theorem x64_ref_jcc_ne_run_spec :
  X64RefRel hw_jcc_ne_final
    (x64_ref_run 5 hw_jcc_ne_bytes x64_ref_init) /\
  ri_rip (x64_ref_run 5 hw_jcc_ne_bytes x64_ref_init) = 23 /\
  ri_halted (x64_ref_run 5 hw_jcc_ne_bytes x64_ref_init) = true /\
  N.land (ri_rax (x64_ref_run 5 hw_jcc_ne_bytes x64_ref_init))
    word_mask32 = 5%N /\
  N.land (ri_rcx (x64_ref_run 5 hw_jcc_ne_bytes x64_ref_init))
    word_mask32 = 3%N.
Proof.
  split.
  { apply x64_ref_run_rel.
    - exact x64_ref_init_rel.
    - apply x64_ref_run_ok_bool_sound. exact x64_ref_jcc_ne_ok_bool. }
  vm_compute. repeat split; reflexivity.
Qed.

(** ** Conditional branch: fall-through *)

Lemma x64_ref_jcc_eq_ok_bool :
  x64_ref_run_ok_bool 6 hw_jcc_eq_bytes x64_ref_init = true.
Proof. vm_compute. reflexivity. Qed.

Theorem x64_ref_jcc_eq_run_spec :
  X64RefRel hw_jcc_eq_final
    (x64_ref_run 6 hw_jcc_eq_bytes x64_ref_init) /\
  ri_rip (x64_ref_run 6 hw_jcc_eq_bytes x64_ref_init) = 23 /\
  ri_halted (x64_ref_run 6 hw_jcc_eq_bytes x64_ref_init) = true /\
  N.land (ri_rax (x64_ref_run 6 hw_jcc_eq_bytes x64_ref_init))
    word_mask32 = 0%N /\
  N.land (ri_rcx (x64_ref_run 6 hw_jcc_eq_bytes x64_ref_init))
    word_mask32 = 3%N.
Proof.
  split.
  { apply x64_ref_run_rel.
    - exact x64_ref_init_rel.
    - apply x64_ref_run_ok_bool_sound. exact x64_ref_jcc_eq_ok_bool. }
  vm_compute. repeat split; reflexivity.
Qed.

(** ** Byte-linear countdown loop *)

Lemma x64_ref_loop_ok_bool :
  x64_ref_run_ok_bool 9 hw_loop_bytes x64_ref_init = true.
Proof. vm_compute. reflexivity. Qed.

Theorem x64_ref_loop_run_spec :
  X64RefRel hw_loop_final (x64_ref_run 9 hw_loop_bytes x64_ref_init) /\
  ri_rip (x64_ref_run 9 hw_loop_bytes x64_ref_init) = 18 /\
  ri_halted (x64_ref_run 9 hw_loop_bytes x64_ref_init) = true /\
  N.land (ri_rax (x64_ref_run 9 hw_loop_bytes x64_ref_init))
    word_mask32 = 0%N /\
  N.land (ri_rcx (x64_ref_run 9 hw_loop_bytes x64_ref_init))
    word_mask32 = 1%N /\
  ri_zf (x64_ref_run 9 hw_loop_bytes x64_ref_init) = true.
Proof.
  split.
  { apply x64_ref_run_rel.
    - exact x64_ref_init_rel.
    - apply x64_ref_run_ok_bool_sound. exact x64_ref_loop_ok_bool. }
  vm_compute. repeat split; reflexivity.
Qed.

(** ** Immediate store/load through the data memory *)

Lemma x64_ref_mem_ok_bool :
  x64_ref_run_ok_bool 3 hw_mem_bytes x64_ref_init = true.
Proof. vm_compute. reflexivity. Qed.

Theorem x64_ref_mem_run_spec :
  X64RefRel hw_mem_final (x64_ref_run 3 hw_mem_bytes x64_ref_init) /\
  ri_rip (x64_ref_run 3 hw_mem_bytes x64_ref_init) = 18 /\
  ri_halted (x64_ref_run 3 hw_mem_bytes x64_ref_init) = true /\
  N.land (ri_rax (x64_ref_run 3 hw_mem_bytes x64_ref_init))
    word_mask32 = 7%N /\
  ri_mem (x64_ref_run 3 hw_mem_bytes x64_ref_init) (x64_slot 1) = 7%N.
Proof.
  split.
  { apply x64_ref_run_rel.
    - exact x64_ref_init_rel.
    - apply x64_ref_run_ok_bool_sound. exact x64_ref_mem_ok_bool. }
  vm_compute. repeat split; reflexivity.
Qed.

(** ** RET with an empty stack *)

Definition x64_ref_ret_empty_bytes : list N :=
  x64_encode_program [xi_ret].

Definition x64_hw_ret_empty_final : X64HwState :=
  x64_hw_run 1 x64_ref_ret_empty_bytes x64_hw_init.

Lemma x64_ref_ret_empty_ok_bool :
  x64_ref_run_ok_bool 1 x64_ref_ret_empty_bytes x64_ref_init = true.
Proof. vm_compute. reflexivity. Qed.

Theorem x64_ref_ret_empty_run_spec :
  X64RefRel x64_hw_ret_empty_final
    (x64_ref_run 1 x64_ref_ret_empty_bytes x64_ref_init) /\
  ri_rip (x64_ref_run 1 x64_ref_ret_empty_bytes x64_ref_init) = 0 /\
  ri_rsp (x64_ref_run 1 x64_ref_ret_empty_bytes x64_ref_init) = 64 /\
  ri_limit (x64_ref_run 1 x64_ref_ret_empty_bytes x64_ref_init) = 64 /\
  ri_halted (x64_ref_run 1 x64_ref_ret_empty_bytes x64_ref_init) = true.
Proof.
  split.
  { apply x64_ref_run_rel.
    - exact x64_ref_init_rel.
    - apply x64_ref_run_ok_bool_sound. exact x64_ref_ret_empty_ok_bool. }
  vm_compute. repeat split; reflexivity.
Qed.

Print Assumptions x64_ref_jump_ok_bool.
Print Assumptions x64_ref_jump_run_spec.
Print Assumptions x64_ref_jcc_ne_ok_bool.
Print Assumptions x64_ref_jcc_ne_run_spec.
Print Assumptions x64_ref_jcc_eq_ok_bool.
Print Assumptions x64_ref_jcc_eq_run_spec.
Print Assumptions x64_ref_loop_ok_bool.
Print Assumptions x64_ref_loop_run_spec.
Print Assumptions x64_ref_mem_ok_bool.
Print Assumptions x64_ref_mem_run_spec.
Print Assumptions x64_ref_ret_empty_ok_bool.
Print Assumptions x64_ref_ret_empty_run_spec.
