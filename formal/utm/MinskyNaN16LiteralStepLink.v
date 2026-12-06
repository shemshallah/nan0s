(** * Unfolding the abstract table step at a matched entry *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyTableData MinskyTable
  MinskyNaN16LiteralBody MinskyNaN16LiteralTableLink.

Lemma step_halted :
  forall c, c_halted c = true -> step c = c.
Proof. intros. unfold step. rewrite H. reflexivity. Qed.

Lemma step_of_find_entry :
  forall c e,
    c_halted c = false ->
    find_entry (c_state c) (read (c_tape c)) = Some e ->
    step c =
      (let c' := {| c_state := e_to e;
                    c_tape := move_tape (write (c_tape c) (e_write e))
                                        (e_move e);
                    c_halted := false |} in
       if e_halt e then halt c' else c').
Proof.
  intros. unfold step. rewrite H, H0. reflexivity.
Qed.

Lemma run_succ_running :
  forall n c, c_halted c = false -> run (S n) c = run n (step c).
Proof. intros. cbn [run]. rewrite H. reflexivity. Qed.

Lemma run_succ_halted :
  forall n c, c_halted c = true -> run (S n) c = c.
Proof. intros. cbn [run]. rewrite H. reflexivity. Qed.
