(** * A concrete instance of the NaN16 universality theorem

    The always-right source halts at its finite boundary.  Feeding that
    fact through [nan16_run_halting_equivalence] produces an actual
    halting NaN16 VM window, so the universality theorem is non-vacuous. *)

From Coq Require Import List Arith Bool Lia ZArith.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyTable MinskyTableData MinskyWideSource
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyNaN16VM
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyNaN16Window
  MinskyAddressRefinement MinskyNaN16StepSpec MinskyNaN16AddressStep
  MinskyNaN16Universality.

Lemma always_right_rows_nonempty : always_right_rows <> [].
Proof. discriminate. Qed.

Lemma always_right_state_length :
  length (lic_state lic_always_right_start) = 0%nat.
Proof. reflexivity. Qed.

Lemma always_right_ok : left_infinite_ok lic_always_right_start.
Proof.
  unfold left_infinite_ok. split.
  - cbn. lia.
  - intros z Hz. reflexivity.
Qed.

Lemma always_right_halts :
  left_infinite_eventually_halts always_right_rows lic_always_right_start.
Proof.
  exists 3%nat. exact left_infinite_always_right_halts_at_boundary.
Qed.

Theorem always_right_native_vm_halts :
  exists (K : nat) (t : nat) vm,
    (K >= t)%nat /\
    entry_ok vm fixture_table fixture_table_base fixture_tape_base /\
    nstate_window_rep fixture_table_base fixture_tape_base K
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start K) 0)
      (vm_to_nstate vm) /\
    nan16_vm_halted (vm_run t vm fixture_table fixture_table_base).
Proof.
  apply (proj1 (nan16_run_halting_equivalence 0%nat always_right_rows
    lic_always_right_start always_right_wellformed
    always_right_rows_nonempty always_right_state_length always_right_ok)).
  exact always_right_halts.
Qed.

Print Assumptions always_right_native_vm_halts.

(** ** Canonical constructor form

    The canonical theorem fixes the initial VM as
    [nan16_vm_of_addr K ...], so the witness only carries [K] and [t]. *)

Theorem always_right_canonical_vm_halts :
  exists (K t : nat),
    (K >= t)%nat /\
    nan16_vm_halted
      (vm_run t
        (nan16_vm_of_addr K
          (embed_config (lic_native_init always_right_rows
            lic_always_right_start K) 0))
        fixture_table fixture_table_base).
Proof.
  apply (proj1 (nan16_run_halting_equivalence_canonical 0%nat
    always_right_rows lic_always_right_start always_right_wellformed
    always_right_rows_nonempty always_right_state_length always_right_ok)).
  exact always_right_halts.
Qed.

Print Assumptions always_right_canonical_vm_halts.
