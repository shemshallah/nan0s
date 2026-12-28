(** * Fetch/decode/execute loop for the seeded AArch64 subset

    Adds a 32-bit little-endian instruction fetch from byte memory, a
    PC-indexed decode/execute step, and concrete smoke runs over the
    first two instructions of the draft AArch64 stream. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralA64Asm
  MinskyNaN16LiteralA64Decode MinskyNaN16LiteralA64Exec.

Open Scope N_scope.

Definition a64_byte (mem : N -> N) (a : N) : N :=
  N.land (mem a) 0xFF%N.

Definition a64_fetch32 (mem : N -> N) (a : N) : N :=
  N.lor (a64_byte mem a)
    (N.lor (N.shiftl (a64_byte mem (N.add a 1%N)) 8)
       (N.lor (N.shiftl (a64_byte mem (N.add a 2%N)) 16)
              (N.shiftl (a64_byte mem (N.add a 3%N)) 24))).

Definition a64_fetch_instr (s : A64State) : option A64Instr :=
  a64_decode_word (a64_fetch32 (a64_mem s) (a64_pc s)).

Definition a64_is_control (i : A64Instr) : bool :=
  match i with
  | a64_br _ => true
  | a64_blr _ => true
  | a64_b _ => true
  | a64_bl _ => true
  | a64_ret => true
  | _ => false
  end.

Definition a64_step (s : A64State) : A64State :=
  match a64_fetch_instr s with
  | Some i =>
      let s' := a64_exec i s in
      if a64_is_control i
      then s'
      else a64_set_pc s' (N.add (a64_pc s) 4%N)
  | None => s
  end.

Definition a64_load_bytes (bs : list N) : N -> N :=
  fun a => nth (N.to_nat a) bs 0%N.

Definition a64_state_of_mem (mem : N -> N) : A64State :=
  {| a64_reg := fun _ => 0%N;
     a64_mem := mem;
     a64_pc := 0%N;
     a64_zf := false;
     a64_cf := false;
     a64_halted := false |}.

Definition a64_smoke_bytes : list N :=
  [0x01%N; 0x20%N; 0xA1%N; 0x52%N;
   0x02%N; 0x00%N; 0x80%N; 0x52%N].

Definition a64_smoke_state : A64State :=
  a64_state_of_mem (a64_load_bytes a64_smoke_bytes).

Definition a64_smoke_step1 : A64State := a64_step a64_smoke_state.
Definition a64_smoke_step2 : A64State := a64_step a64_smoke_step1.

Example a64_fetch_first_smoke :
  a64_fetch_instr a64_smoke_state =
  Some (a64_movz_w 1 0x900%N 1).
Proof. vm_compute. reflexivity. Qed.

Example a64_step1_smoke :
  a64_pc a64_smoke_step1 = 4%N /\
  a64_reg a64_smoke_step1 1 = 0x09000000%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step2_smoke :
  a64_pc a64_smoke_step2 = 8%N /\
  a64_reg a64_smoke_step2 1 = 0x09000000%N /\
  a64_reg a64_smoke_step2 2 = 0%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Print Assumptions a64_fetch_first_smoke.
Print Assumptions a64_step1_smoke.
Print Assumptions a64_step2_smoke.
