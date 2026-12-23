(** * General source-halting closure rules for the left-infinite machine

    These are the elementary rules by which [left_infinite_eventually_halts]
    is built: a config that is already halted halts now, a config whose
    lookup misses halts in one step, a config whose matching row is right
    blocked halts in one step, and a config that takes one running step
    into a halting config halts.  The concrete instances
    (`always_right` and the immediate-boundary `p1_start`) are
    applications of exactly these cases. *)

From Coq Require Import List Arith Bool Lia ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskyLeftInfinite.

Open Scope nat_scope.

Lemma left_infinite_eventually_halts_now :
  forall rows c,
    lic_halted c = true ->
    left_infinite_eventually_halts rows c.
Proof.
  intros rows c H. exists 0. exact H.
Qed.

Lemma left_infinite_eventually_halts_lookup_none :
  forall rows c,
    lic_halted c = false ->
    wide_source_lookup rows (lic_state c) (lic_tape c (lic_head c)) = None ->
    left_infinite_eventually_halts rows c.
Proof.
  intros rows c Hh Hl. exists 1. cbn [left_infinite_run].
  destruct (left_infinite_step_lookup_none_fields rows c Hh Hl)
    as (_ & _ & _ & _ & Hh').
  exact Hh'.
Qed.

Lemma left_infinite_eventually_halts_boundary :
  forall rows c row,
    lic_halted c = false ->
    wide_source_lookup rows (lic_state c) (lic_tape c (lic_head c)) =
      Some row ->
    left_infinite_right_blocked c row = true ->
    left_infinite_eventually_halts rows c.
Proof.
  intros rows c row Hh Hl Hb. exists 1. cbn [left_infinite_run].
  destruct (left_infinite_step_blocked_fields rows c row Hh Hl Hb)
    as (_ & _ & _ & _ & Hh').
  exact Hh'.
Qed.

Lemma left_infinite_eventually_halts_running :
  forall rows c row,
    lic_halted c = false ->
    wide_source_lookup rows (lic_state c) (lic_tape c (lic_head c)) =
      Some row ->
    left_infinite_right_blocked c row = false ->
    left_infinite_eventually_halts rows (left_infinite_step rows c) ->
    left_infinite_eventually_halts rows c.
Proof.
  intros rows c row Hh Hl Hb [n Hn]. exists (S n).
  cbn [left_infinite_run]. exact Hn.
Qed.

Print Assumptions left_infinite_eventually_halts_now.
Print Assumptions left_infinite_eventually_halts_lookup_none.
Print Assumptions left_infinite_eventually_halts_boundary.
Print Assumptions left_infinite_eventually_halts_running.
