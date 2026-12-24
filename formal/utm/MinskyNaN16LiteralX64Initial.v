(** * Initial full byte-execution state from a literal state

    Constructs an [X64FullState] whose sparse x86 word memory holds the
    sixteen guest register slots and the payload view of [mem_getN].
    [Z64FullRep_state_of_lp] proves the full representation relation for
    any literal state with sixteen bounded registers and a valid two-bit
    flag word, without requiring any extra memory invariant.  Combined
    with the driver theorem, any safe literal run from such a state is
    refined by [x64_driver_run]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Initial
  MinskyNaN16LiteralX86Driver.

Open Scope nat_scope.

(** ** Address arithmetic *)

Lemma N_to_nat_x64_slot :
  forall r, N.to_nat (x64_slot r) = 0x50000 + 4 * r.
Proof.
  intro r. unfold x64_slot.
  rewrite N2Nat.inj_add, N2Nat.inj_mul, N_to_nat_4, Nat2N.id.
  reflexivity.
Qed.

Lemma N_to_nat_x64_data_addr :
  forall a, N.to_nat (x64_data_addr a) = 0x60000 + 4 * a.
Proof.
  intro a. unfold x64_data_addr.
  rewrite N2Nat.inj_add, N2Nat.inj_mul, N_to_nat_4, Nat2N.id.
  reflexivity.
Qed.

Lemma N_to_nat_50000 : N.to_nat 0x50000 = 0x50000.
Proof. vm_compute. reflexivity. Qed.

Lemma N_to_nat_60000 : N.to_nat 0x60000 = 0x60000.
Proof. vm_compute. reflexivity. Qed.

Lemma div4_mul :
  forall k, (4 * k) / 4 = k.
Proof.
  intro k.
  replace (4 * k) with (0 + k * 4) by lia.
  rewrite Nat.div_add by lia.
  reflexivity.
Qed.

(** ** Sparse memory lookup for the initial full state *)

Definition x64_mem_lookup (tn : nat) (L : LPState) (addr : N) : N :=
  if Nat.ltb (N.to_nat addr - 0x50000) 64 then
    lget_regN (lp_reg L) ((N.to_nat addr - 0x50000) / 4)
  else
    if Nat.leb 0x60000 (N.to_nat addr) then
      word_payload (mem_getN tn (lp_mem L)
        ((N.to_nat addr - 0x60000) / 4))
    else 0%N.

Lemma x64_mem_lookup_slot :
  forall tn L r,
    r < 16 ->
    x64_mem_lookup tn L (x64_slot r) = lget_regN (lp_reg L) r.
Proof.
  intros tn L r Hr.
  unfold x64_mem_lookup.
  rewrite N_to_nat_x64_slot.
  rewrite <- N_to_nat_50000.
  assert (Hsub : N.to_nat 0x50000 + 4 * r - N.to_nat 0x50000 = 4 * r).
  { rewrite Nat.add_comm. apply Nat.add_sub. }
  rewrite Hsub.
  assert (Hlt : Nat.ltb (4 * r) 64 = true).
  { apply Nat.ltb_lt. lia. }
  rewrite Hlt.
  rewrite div4_mul.
  reflexivity.
Qed.

Lemma x64_mem_lookup_data :
  forall tn L a,
    x64_mem_lookup tn L (x64_data_addr a) =
    word_payload (mem_getN tn (lp_mem L) a).
Proof.
  intros tn L a.
  unfold x64_mem_lookup.
  rewrite N_to_nat_x64_data_addr.
  rewrite <- N_to_nat_50000, <- N_to_nat_60000.
  destruct (Nat.ltb (N.to_nat 0x60000 + 4 * a - N.to_nat 0x50000) 64)
    eqn:E.
  { exfalso. apply Nat.ltb_lt in E.
    pose proof x64_base_gap_nat as Hg. lia. }
  assert (Hleb : Nat.leb (N.to_nat 0x60000)
      (N.to_nat 0x60000 + 4 * a) = true).
  { apply Nat.leb_le. lia. }
  rewrite Hleb.
  assert (Hsub : N.to_nat 0x60000 + 4 * a - N.to_nat 0x60000 = 4 * a).
  { rewrite Nat.add_comm. apply Nat.add_sub. }
  rewrite Hsub, div4_mul.
  reflexivity.
Qed.

(** ** Initial full state and representation relation *)

Definition x64_full_state_of_lp (tn : nat) (L : LPState) : X64FullState :=
  {| f_exec := {| z_mem := x64_mem_lookup tn L;
                  z_eax := 0%N;
                  z_ecx := 0%N;
                  z_zf := Nat.eqb ((lp_k L / 2) mod 2) 1;
                  z_cf := Nat.eqb (lp_k L mod 2) 1 |};
     f_pc := lp_pc L;
     f_halted := lp_halted L;
     f_out := lp_out L |}.

Theorem Z64FullRep_state_of_lp :
  forall tn L,
    List.length (lp_reg L) = 16 ->
    (forall i, i < 16 -> (lget_regN (lp_reg L) i < 2 ^ 32)%N) ->
    lp_k L < 4 ->
    Z64FullRep tn L (x64_full_state_of_lp tn L).
Proof.
  intros tn L Hlen Hbound Hk.
  constructor.
  - constructor.
    + constructor.
      * exact Hlen.
      * exact Hbound.
      * intros r Hr.
        unfold x64_full_state_of_lp. cbn [f_exec z_mem].
        apply x64_mem_lookup_slot. exact Hr.
      * unfold x64_full_state_of_lp. cbn [f_exec z_zf z_cf].
        apply pack_k_bits_of_lt4. exact Hk.
    + intros a.
      unfold x64_full_state_of_lp. cbn [f_exec z_mem].
      apply x64_mem_lookup_data.
  - reflexivity.
  - reflexivity.
  - reflexivity.
Qed.

Theorem Z64FullRep_state_of_lp_ready :
  forall tn L,
    LPReadyN tn L ->
    lp_k L < 4 ->
    Z64FullRep tn L (x64_full_state_of_lp tn L).
Proof.
  intros tn L Hready Hk.
  apply Z64FullRep_state_of_lp.
  - exact (lpr_len tn L Hready).
  - exact (lpr_regs tn L Hready).
  - exact Hk.
Qed.

Theorem x64_driver_run_refines_state_of_lp :
  forall tn fuel L prog,
    LPReadyN tn L ->
    lp_k L < 4 ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    Z64FullRep tn (lp_runN tn fuel L)
      (x64_driver_run fuel prog (x64_full_state_of_lp tn L)).
Proof.
  intros tn fuel L prog Hready Hk Hsafe Hextra.
  apply (x64_driver_run_refines tn fuel L
    (x64_full_state_of_lp tn L) prog).
  - apply Z64FullRep_state_of_lp_ready; assumption.
  - exact Hready.
  - exact Hsafe.
  - exact Hextra.
Qed.

Print Assumptions x64_mem_lookup_slot.
Print Assumptions x64_mem_lookup_data.
Print Assumptions Z64FullRep_state_of_lp.
Print Assumptions Z64FullRep_state_of_lp_ready.
Print Assumptions x64_driver_run_refines_state_of_lp.
