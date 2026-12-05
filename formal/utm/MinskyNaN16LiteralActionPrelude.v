(** * Generic literal action prelude

    The first six action instructions (pc 57..62) for an arbitrary
    table row and an arbitrary tape head.  The invariant carries the
    symbolic tape address [r3 = tape_lo + head], so the proof is not
    tied to the initial head 166 / address 4262 used by the state-5
    certificates.

    This module stops at the direction decision (pc 63 or 67).  It does
    not yet perform the head writeback or the halt-flag branch. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralStaticSafety MinskyNaN16RunConcrete
  MinskyAddressRefinement MinskyNaN16LiteralValue
  MinskyTableData MinskyTable MinskyNaN16Lookup MinskyNaN16Words
  MinskyChartEncoding MinskyNaN16Universality MinskyNaN16LiteralScan
  MinskyNaN16LiteralLoopControl.

Definition CodeOKm (m : MemP) : Prop :=
  forall pc, pc < 99 ->
    decode_word_p (mem_get m pc) = nth_error fixture_prog_full pc.

Definition TableRowInv (m : MemP) (j : nat) : Prop :=
  forall f, f < 8 ->
    word_payload (mem_get m (fixture_table_base + 8 * j + f)) =
    N.of_nat (nth f (nth j fixture_table []) 0).

Lemma CodeOKm_mem_set_tape :
  forall m head v,
    MemP_wf m -> head < 256 -> CodeOKm m ->
    CodeOKm (mem_set m (tape_lo + head) v).
Proof.
  intros m head v Hwf Hhead Hcode pc Hpc.
  rewrite (mem_get_mem_set_neq_all m (tape_lo + head) v pc Hwf).
  - apply Hcode. exact Hpc.
  - unfold tape_lo. lia.
  - unfold tape_lo. lia.
Qed.

Lemma TableRowInv_mem_set_tape :
  forall m j head v,
    MemP_wf m -> j < 184 -> head < 256 -> TableRowInv m j ->
    TableRowInv (mem_set m (tape_lo + head) v) j.
Proof.
  intros m j head v Hwf Hj Hhead Htable f Hf.
  rewrite (mem_get_mem_set_neq_all m (tape_lo + head) v
    (fixture_table_base + 8 * j + f) Hwf).
  - apply Htable. exact Hf.
  - unfold tape_lo. lia.
  - unfold tape_lo, fixture_table_base. lia.
Qed.

Lemma CodeOKm_mem_set_data :
  forall m a v,
    99 <= a -> a < 4366 -> MemP_wf m -> CodeOKm m ->
    CodeOKm (mem_set m a v).
Proof.
  intros m a v Hlo Hhi Hwf Hcode pc Hpc.
  rewrite (mem_get_mem_set_neq_all m a v pc Hwf Hhi).
  - apply Hcode. exact Hpc.
  - lia.
Qed.

Lemma TableRowInv_mem_set_low :
  forall m j a v,
    a < fixture_table_base -> j < 184 -> MemP_wf m ->
    TableRowInv m j -> TableRowInv (mem_set m a v) j.
Proof.
  intros m j a v Hlow Hj Hwf Htable f Hf.
  rewrite (mem_get_mem_set_neq_all m a v
    (fixture_table_base + 8 * j + f) Hwf).
  - apply Htable. exact Hf.
  - unfold fixture_table_base in *. lia.
  - unfold fixture_table_base in *. lia.
Qed.

Definition ActionInv (L : LPState) (j head : nat) : Prop :=
  lp_pc L = 57 /\
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  MemP_wf (lp_mem L) /\
  CodeOKm (lp_mem L) /\
  TableRowInv (lp_mem L) j /\
  lget_regN (lp_reg L) 7 = N.of_nat (j * 8 + 104) /\
  lget_regN (lp_reg L) 2 = N.of_nat head /\
  lget_regN (lp_reg L) 3 = N.of_nat (tape_lo + head) /\
  lget_regN (lp_reg L) 0 = 0%N /\
  lget_regN (lp_reg L) 13 = 1%N /\
  j < 184 /\
  head < 256.

Lemma AI_pc : forall L j head, ActionInv L j head -> lp_pc L = 57.
Proof. intros L j head H. exact (proj1 H). Qed.

Lemma AI_halted : forall L j head, ActionInv L j head -> lp_halted L = false.
Proof. intros L j head H. exact (proj1 (proj2 H)). Qed.

Lemma AI_len : forall L j head, ActionInv L j head -> List.length (lp_reg L) = 16.
Proof. intros L j head H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma AI_wf : forall L j head, ActionInv L j head -> MemP_wf (lp_mem L).
Proof. intros L j head H. exact (proj1 (proj2 (proj2 (proj2 H)))). Qed.

Lemma AI_code : forall L j head, ActionInv L j head -> CodeOKm (lp_mem L).
Proof. intros L j head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 H))))). Qed.

Lemma AI_table : forall L j head, ActionInv L j head -> TableRowInv (lp_mem L) j.
Proof.
  intros L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))).
Qed.

Lemma AI_reg7 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg L) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))).
Qed.

Lemma AI_reg2 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg L) 2 = N.of_nat head.
Proof.
  intros L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2
    (proj2 (proj2 H)))))))).
Qed.

Lemma AI_reg3 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg L) 3 = N.of_nat (tape_lo + head).
Proof.
  intros L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2
    (proj2 (proj2 (proj2 H))))))))).
Qed.

Lemma AI_reg0 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg L) 0 = 0%N.
Proof.
  intros L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2
    (proj2 (proj2 (proj2 (proj2 H)))))))))).
Qed.

Lemma AI_reg13 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg L) 13 = 1%N.
Proof. intros L j head H. unfold ActionInv in H. tauto. Qed.

Lemma AI_j : forall L j head, ActionInv L j head -> j < 184.
Proof. intros L j head H. unfold ActionInv in H. tauto. Qed.

Lemma AI_head : forall L j head, ActionInv L j head -> head < 256.
Proof. intros L j head H. unfold ActionInv in H. tauto. Qed.

Lemma two32_gt_256 : 256 < 2 ^ 32.
Proof.
  change (2 ^ 8 < 2 ^ 32).
  apply Nat.pow_lt_mono_r; lia.
Qed.

Lemma head_succ_lt_two32 :
  forall head, head < 256 -> head + 1 < 2 ^ 32.
Proof.
  intros head H.
  apply Nat.le_lt_trans with 256.
  - lia.
  - exact two32_gt_256.
Qed.

Lemma mod32N_succ_small :
  forall n, n + 1 < 2 ^ 32 ->
    mod32N (N.add (N.of_nat n) (N.of_nat 1)) = N.of_nat (n + 1).
Proof.
  intros n H.
  assert (Hs : (N.add (N.of_nat n) (N.of_nat 1) < two32)%N).
  { apply N_lt_two32_of_nat.
    rewrite N2Nat.inj_add, Nat2N.id, Nat2N.id.
    change (n + 1 < 2 ^ 32). exact H. }
  unfold mod32N.
  rewrite (N_land_mask_small _ Hs).
  apply N2Nat.inj.
  rewrite N2Nat.inj_add.
  rewrite Nat2N.id, Nat2N.id, Nat2N.id.
  reflexivity.
Qed.

Lemma mod32N_succ_one :
  forall n, n + 1 < 2 ^ 32 ->
    mod32N (N.add (N.of_nat n) 1%N) = N.of_nat (n + 1).
Proof.
  intros. replace 1%N with (N.of_nat 1) by reflexivity.
  apply mod32N_succ_small. exact H.
Qed.

Lemma reg7_of_N :
  forall L j, lget_regN (lp_reg L) 7 = N.of_nat (j * 8 + 104) ->
    lget_reg (lp_reg L) 7 = j * 8 + 104.
Proof.
  intros. unfold lget_reg. rewrite H. rewrite Nat2N.id. reflexivity.
Qed.

Lemma reg3_of_N :
  forall L head,
    lget_regN (lp_reg L) 3 = N.of_nat (tape_lo + head) ->
    lget_reg (lp_reg L) 3 = tape_lo + head.
Proof.
  intros. unfold lget_reg. rewrite H. rewrite Nat2N.id. reflexivity.
Qed.

Definition A1 (L : LPState) : LPState := lp_exec L (pLD 9 7 2).
Definition A2 (L : LPState) : LPState := lp_exec (A1 L) (pST 9 3 0).
Definition A3 (L : LPState) : LPState := lp_exec (A2 L) (pLD 9 7 3).
Definition A4 (L : LPState) : LPState := lp_exec (A3 L) (pMOVI 10 0).
Definition A5 (L : LPState) : LPState := lp_exec (A4 L) (pCMP 9 10).
Definition A6 (L : LPState) : LPState := lp_exec (A5 L) (pJMP pEQ 67).

Lemma A1_pc : forall L j head, ActionInv L j head -> lp_pc (A1 L) = 58.
Proof. intros. unfold A1. rewrite lp_exec_ld_pc, (AI_pc L j head H). reflexivity. Qed.

Lemma A1_halted : forall L j head, ActionInv L j head -> lp_halted (A1 L) = false.
Proof.
  intros. unfold A1. rewrite lp_exec_ld_halted. exact (AI_halted L j head H).
Qed.

Lemma A1_len : forall L j head, ActionInv L j head -> List.length (lp_reg (A1 L)) = 16.
Proof.
  intros. unfold A1. rewrite lp_exec_reg_length. exact (AI_len L j head H).
Qed.

Lemma A1_mem : forall L, lp_mem (A1 L) = lp_mem L.
Proof. intros. unfold A1. apply literal_lp_mem_pLD. Qed.

Lemma A1_code : forall L j head, ActionInv L j head -> CodeOKm (lp_mem (A1 L)).
Proof. intros. rewrite A1_mem. exact (AI_code L j head H). Qed.

Lemma A1_table : forall L j head, ActionInv L j head -> TableRowInv (lp_mem (A1 L)) j.
Proof. intros. rewrite A1_mem. exact (AI_table L j head H). Qed.

Lemma A1_regN7 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A1 L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold A1. rewrite (lp_exec_ld_regN_neq _ 9 7 2 7) by lia.
  exact (AI_reg7 L j head H).
Qed.

Lemma A1_regN2 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A1 L)) 2 = N.of_nat head.
Proof.
  intros. unfold A1. rewrite (lp_exec_ld_regN_neq _ 9 7 2 2) by lia.
  exact (AI_reg2 L j head H).
Qed.

Lemma A1_regN3 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A1 L)) 3 = N.of_nat (tape_lo + head).
Proof.
  intros. unfold A1. rewrite (lp_exec_ld_regN_neq _ 9 7 2 3) by lia.
  exact (AI_reg3 L j head H).
Qed.

Lemma A1_regN0 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A1 L)) 0 = 0%N.
Proof.
  intros. unfold A1. rewrite (lp_exec_ld_regN_neq _ 9 7 2 0) by lia.
  exact (AI_reg0 L j head H).
Qed.

Lemma A1_regN9 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A1 L)) 9 =
    N.of_nat (nth 2 (nth j fixture_table []) 0).
Proof.
  intros L j head H. unfold A1.
  rewrite (lp_exec_ld_regN_eq L 9 7 2)
    by (rewrite (AI_len L j head H); lia).
  rewrite (reg7_of_N L j (AI_reg7 L j head H)).
  replace (j * 8 + 104 + 2)
    with (fixture_table_base + 8 * j + 2) by (unfold fixture_table_base; lia).
  exact (AI_table L j head H 2 ltac:(lia)).
Qed.

Lemma A2_pc : forall L j head, ActionInv L j head -> lp_pc (A2 L) = 59.
Proof. intros. unfold A2. rewrite lp_exec_st_pc, (A1_pc L j head H). reflexivity. Qed.

Lemma A2_halted : forall L j head, ActionInv L j head -> lp_halted (A2 L) = false.
Proof.
  intros. unfold A2. rewrite lp_exec_st_halted. exact (A1_halted L j head H).
Qed.

Lemma A2_len : forall L j head, ActionInv L j head -> List.length (lp_reg (A2 L)) = 16.
Proof.
  intros. unfold A2. rewrite lp_exec_reg_length. exact (A1_len L j head H).
Qed.

Lemma A2_wf : forall L j head, ActionInv L j head -> MemP_wf (lp_mem (A2 L)).
Proof.
  intros. unfold A2. apply lp_exec_mem_wf. rewrite A1_mem.
  exact (AI_wf L j head H).
Qed.

Lemma A2_mem :
  forall L j head, ActionInv L j head ->
    lp_mem (A2 L) =
    mem_set (lp_mem L) (tape_lo + head)
      (nan_mkwordN (lget_regN (lp_reg (A1 L)) 9) 10).
Proof.
  intros. unfold A2. rewrite literal_lp_mem_pST, A1_mem.
  change (mem_set (lp_mem L)
    (lget_reg (lp_reg (A1 L)) 3 + 0)
    (nan_mkwordN (lget_regN (lp_reg (A1 L)) 9) 10) =
    mem_set (lp_mem L) (tape_lo + head)
      (nan_mkwordN (lget_regN (lp_reg (A1 L)) 9) 10)).
  rewrite (reg3_of_N (A1 L) head (A1_regN3 L j head H)).
  replace (tape_lo + head + 0) with (tape_lo + head) by lia.
  reflexivity.
Qed.

Lemma A2_code : forall L j head, ActionInv L j head -> CodeOKm (lp_mem (A2 L)).
Proof.
  intros. rewrite (A2_mem L j head H).
  apply CodeOKm_mem_set_tape.
  - exact (AI_wf L j head H).
  - exact (AI_head L j head H).
  - exact (A1_code L j head H).
Qed.

Lemma A2_table : forall L j head, ActionInv L j head -> TableRowInv (lp_mem (A2 L)) j.
Proof.
  intros. rewrite (A2_mem L j head H).
  apply TableRowInv_mem_set_tape.
  - exact (AI_wf L j head H).
  - exact (AI_j L j head H).
  - exact (AI_head L j head H).
  - exact (AI_table L j head H).
Qed.

Lemma A2_regN7 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A2 L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold A2. rewrite lp_exec_st_regN.
  exact (A1_regN7 L j head H).
Qed.

Lemma A2_regN2 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A2 L)) 2 = N.of_nat head.
Proof.
  intros. unfold A2. rewrite lp_exec_st_regN.
  exact (A1_regN2 L j head H).
Qed.

Lemma A2_regN3 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A2 L)) 3 = N.of_nat (tape_lo + head).
Proof.
  intros. unfold A2. rewrite lp_exec_st_regN.
  exact (A1_regN3 L j head H).
Qed.

Lemma A2_regN0 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A2 L)) 0 = 0%N.
Proof.
  intros. unfold A2. rewrite lp_exec_st_regN.
  exact (A1_regN0 L j head H).
Qed.

Lemma A3_pc : forall L j head, ActionInv L j head -> lp_pc (A3 L) = 60.
Proof. intros. unfold A3. rewrite lp_exec_ld_pc, (A2_pc L j head H). reflexivity. Qed.

Lemma A3_halted : forall L j head, ActionInv L j head -> lp_halted (A3 L) = false.
Proof.
  intros. unfold A3. rewrite lp_exec_ld_halted. exact (A2_halted L j head H).
Qed.

Lemma A3_len : forall L j head, ActionInv L j head -> List.length (lp_reg (A3 L)) = 16.
Proof.
  intros. unfold A3. rewrite lp_exec_reg_length. exact (A2_len L j head H).
Qed.

Lemma A3_mem : forall L, lp_mem (A3 L) = lp_mem (A2 L).
Proof. intros. unfold A3. apply literal_lp_mem_pLD. Qed.

Lemma A3_code : forall L j head, ActionInv L j head -> CodeOKm (lp_mem (A3 L)).
Proof. intros. rewrite A3_mem. exact (A2_code L j head H). Qed.

Lemma A3_table : forall L j head, ActionInv L j head -> TableRowInv (lp_mem (A3 L)) j.
Proof. intros. rewrite A3_mem. exact (A2_table L j head H). Qed.

Lemma A3_regN9 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A3 L)) 9 =
    N.of_nat (nth 3 (nth j fixture_table []) 0).
Proof.
  intros L j head H. unfold A3.
  rewrite (lp_exec_ld_regN_eq (A2 L) 9 7 3)
    by (rewrite (A2_len L j head H); lia).
  change (word_payload
    (mem_get (lp_mem (A2 L))
      (lget_reg (lp_reg (A2 L)) 7 + 3)) =
    N.of_nat (nth 3 (nth j fixture_table []) 0)).
  rewrite (reg7_of_N (A2 L) j (A2_regN7 L j head H)).
  replace (j * 8 + 104 + 3)
    with (fixture_table_base + 8 * j + 3) by (unfold fixture_table_base; lia).
  exact (A2_table L j head H 3 ltac:(lia)).
Qed.

Lemma A4_pc : forall L j head, ActionInv L j head -> lp_pc (A4 L) = 61.
Proof. intros. unfold A4. rewrite lp_exec_movi_pc, (A3_pc L j head H). reflexivity. Qed.

Lemma A4_halted : forall L j head, ActionInv L j head -> lp_halted (A4 L) = false.
Proof.
  intros. unfold A4. rewrite lp_exec_movi_halted. exact (A3_halted L j head H).
Qed.

Lemma A4_len : forall L j head, ActionInv L j head -> List.length (lp_reg (A4 L)) = 16.
Proof.
  intros. unfold A4. rewrite lp_exec_reg_length. exact (A3_len L j head H).
Qed.

Lemma A4_mem : forall L, lp_mem (A4 L) = lp_mem (A3 L).
Proof. intros. unfold A4. apply literal_lp_mem_pMOVI. Qed.

Lemma A4_code : forall L j head, ActionInv L j head -> CodeOKm (lp_mem (A4 L)).
Proof. intros. rewrite A4_mem. exact (A3_code L j head H). Qed.

Lemma A4_table : forall L j head, ActionInv L j head -> TableRowInv (lp_mem (A4 L)) j.
Proof. intros. rewrite A4_mem. exact (A3_table L j head H). Qed.

Lemma A4_regN9 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A4 L)) 9 =
    N.of_nat (nth 3 (nth j fixture_table []) 0).
Proof.
  intros. unfold A4. rewrite (lp_exec_movi_regN_neq _ 10 0 9) by lia.
  exact (A3_regN9 L j head H).
Qed.

Lemma A4_regN10 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A4 L)) 10 = 0%N.
Proof.
  intros. unfold A4.
  rewrite (lp_exec_movi_regN_eq _ 10 0)
    by (rewrite (A3_len L j head H); lia).
  reflexivity.
Qed.

Lemma A5_pc : forall L j head, ActionInv L j head -> lp_pc (A5 L) = 62.
Proof. intros. unfold A5. rewrite lp_exec_cmp_pc, (A4_pc L j head H). reflexivity. Qed.

Lemma A5_halted : forall L j head, ActionInv L j head -> lp_halted (A5 L) = false.
Proof.
  intros. unfold A5. rewrite lp_exec_cmp_halted. exact (A4_halted L j head H).
Qed.

Lemma A5_len : forall L j head, ActionInv L j head -> List.length (lp_reg (A5 L)) = 16.
Proof.
  intros. unfold A5. rewrite lp_exec_reg_length. exact (A4_len L j head H).
Qed.

Lemma A5_mem : forall L, lp_mem (A5 L) = lp_mem (A4 L).
Proof. intros. unfold A5. apply literal_lp_mem_pCMP. Qed.

Lemma A5_code : forall L j head, ActionInv L j head -> CodeOKm (lp_mem (A5 L)).
Proof. intros. rewrite A5_mem. exact (A4_code L j head H). Qed.

Lemma A5_table : forall L j head, ActionInv L j head -> TableRowInv (lp_mem (A5 L)) j.
Proof. intros. rewrite A5_mem. exact (A4_table L j head H). Qed.

Lemma A5_k :
  forall L j head, ActionInv L j head ->
    lp_k (A5 L) =
    pack_k
      (N.eqb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 0%N)
      (N.ltb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 0%N).
Proof.
  intros. unfold A5. rewrite lp_exec_cmp_k.
  rewrite (A4_regN9 L j head H), (A4_regN10 L j head H).
  reflexivity.
Qed.

Lemma A6_pc_move0 :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_pc (A6 L) = 67.
Proof.
  intros. unfold A6. rewrite lp_exec_jmp_pc, (A5_pc L j head H), (A5_k L j head H).
  rewrite H0, N_eqb_self, N_ltb_self. reflexivity.
Qed.

Lemma A6_pc_move_ne0 :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_pc (A6 L) = 63.
Proof.
  intros. unfold A6. rewrite lp_exec_jmp_pc, (A5_pc L j head H), (A5_k L j head H).
  assert (Heqb : N.eqb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 0%N = false).
  { apply N.eqb_neq. intro E. apply H0.
    apply (f_equal N.to_nat) in E.
    repeat rewrite Nat2N.id in E. cbn in E. exact E. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 0%N);
    reflexivity.
Qed.

Lemma A6_regN2 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A6 L)) 2 = N.of_nat head.
Proof.
  intros L j head H. unfold A6, A5, A4, A3.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 0 2) by lia.
  rewrite (lp_exec_ld_regN_neq _ 9 7 3 2) by lia.
  exact (A2_regN2 L j head H).
Qed.

Lemma A6_regN7 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A6 L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros L j head H. unfold A6, A5, A4, A3.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 0 7) by lia.
  rewrite (lp_exec_ld_regN_neq _ 9 7 3 7) by lia.
  exact (A2_regN7 L j head H).
Qed.

Lemma A6_regN13 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A6 L)) 13 = 1%N.
Proof.
  intros L j head H. unfold A6, A5, A4, A3.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 0 13) by lia.
  rewrite (lp_exec_ld_regN_neq _ 9 7 3 13) by lia.
  unfold A2. rewrite lp_exec_st_regN.
  unfold A1. rewrite (lp_exec_ld_regN_neq _ 9 7 2 13) by lia.
  exact (AI_reg13 L j head H).
Qed.

Lemma A6_regN9 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (A6 L)) 9 =
    N.of_nat (nth 3 (nth j fixture_table []) 0).
Proof.
  intros L j head H. unfold A6, A5, A4.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 0 9) by lia.
  exact (A3_regN9 L j head H).
Qed.

Lemma A6_halted : forall L j head, ActionInv L j head -> lp_halted (A6 L) = false.
Proof.
  intros. unfold A6. rewrite lp_exec_jmp_halted. exact (A5_halted L j head H).
Qed.

Lemma A6_len : forall L j head, ActionInv L j head -> List.length (lp_reg (A6 L)) = 16.
Proof.
  intros. unfold A6. rewrite lp_exec_reg_length. exact (A5_len L j head H).
Qed.

Lemma A6_mem : forall L, lp_mem (A6 L) = lp_mem (A5 L).
Proof. intros. unfold A6. apply literal_lp_mem_pJMP. Qed.

Lemma A6_code : forall L j head, ActionInv L j head -> CodeOKm (lp_mem (A6 L)).
Proof. intros. rewrite A6_mem. exact (A5_code L j head H). Qed.

Lemma A6_table : forall L j head, ActionInv L j head -> TableRowInv (lp_mem (A6 L)) j.
Proof. intros. rewrite A6_mem. exact (A5_table L j head H). Qed.

Definition DL1 (L : LPState) : LPState :=
  lp_exec (A6 L) (pSUB 2 2 13).
Definition DL2 (L : LPState) : LPState :=
  lp_exec (DL1 L) (pJMP pALWAYS 70).

Lemma DL1_pc :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_pc (DL1 L) = 68.
Proof.
  intros. unfold DL1. rewrite lp_exec_sub_pc.
  rewrite (A6_pc_move0 L j head H H0). reflexivity.
Qed.

Lemma DL1_halted :
  forall L j head, ActionInv L j head -> lp_halted (DL1 L) = false.
Proof.
  intros. unfold DL1. rewrite lp_exec_sub_halted. exact (A6_halted L j head H).
Qed.

Lemma DL1_len :
  forall L j head, ActionInv L j head -> List.length (lp_reg (DL1 L)) = 16.
Proof.
  intros. unfold DL1. rewrite lp_exec_reg_length. exact (A6_len L j head H).
Qed.

Lemma DL1_mem : forall L, lp_mem (DL1 L) = lp_mem (A6 L).
Proof. intros. unfold DL1. apply lp_exec_sub_mem. Qed.

Lemma DL1_code :
  forall L j head, ActionInv L j head -> CodeOKm (lp_mem (DL1 L)).
Proof. intros. rewrite DL1_mem. exact (A6_code L j head H). Qed.

Lemma DL1_table :
  forall L j head, ActionInv L j head -> TableRowInv (lp_mem (DL1 L)) j.
Proof. intros. rewrite DL1_mem. exact (A6_table L j head H). Qed.

Lemma DL1_k_lt4 :
  forall L j head, ActionInv L j head -> lp_k (DL1 L) < 4.
Proof.
  intros. unfold DL1. rewrite lp_exec_sub_k. apply pack_k_lt4.
Qed.

Lemma DL1_regN2 :
  forall L j head, ActionInv L j head -> 0 < head ->
    lget_regN (lp_reg (DL1 L)) 2 = N.of_nat (head - 1).
Proof.
  intros L j head H Hpos. unfold DL1.
  rewrite (lp_exec_sub_regN_eq (A6 L) 2 2 13)
    by (rewrite (A6_len L j head H); lia).
  rewrite (A6_regN2 L j head H).
  rewrite (A6_regN13 L j head H).
  replace (N.of_nat 1) with 1%N by reflexivity.
  rewrite (sub32N_pred head Hpos
    (Nat.lt_trans head 256 (2 ^ 32)
      (AI_head L j head H) two32_gt_256)).
  reflexivity.
Qed.

Lemma DL1_regN7 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DL1 L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DL1.
  rewrite (lp_exec_sub_regN_neq (A6 L) 2 2 13 7) by lia.
  exact (A6_regN7 L j head H).
Qed.

Lemma DL2_pc :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_pc (DL2 L) = 70.
Proof.
  intros. unfold DL2. rewrite lp_exec_jmp_pc.
  rewrite (DL1_pc L j head H H0).
  rewrite (pred_passes_pALWAYS_lt4 (lp_k (DL1 L))
    (DL1_k_lt4 L j head H)).
  reflexivity.
Qed.

Lemma DL2_halted :
  forall L j head, ActionInv L j head -> lp_halted (DL2 L) = false.
Proof.
  intros. unfold DL2. rewrite lp_exec_jmp_halted. exact (DL1_halted L j head H).
Qed.

Lemma DL2_len :
  forall L j head, ActionInv L j head -> List.length (lp_reg (DL2 L)) = 16.
Proof.
  intros. unfold DL2. rewrite lp_exec_reg_length. exact (DL1_len L j head H).
Qed.

Lemma DL2_mem : forall L, lp_mem (DL2 L) = lp_mem (A6 L).
Proof.
  intros. unfold DL2. rewrite literal_lp_mem_pJMP, DL1_mem. reflexivity.
Qed.

Lemma DL2_code :
  forall L j head, ActionInv L j head -> CodeOKm (lp_mem (DL2 L)).
Proof. intros. rewrite DL2_mem. exact (A6_code L j head H). Qed.

Lemma DL2_table :
  forall L j head, ActionInv L j head -> TableRowInv (lp_mem (DL2 L)) j.
Proof. intros. rewrite DL2_mem. exact (A6_table L j head H). Qed.

Lemma DL2_regN2 :
  forall L j head, ActionInv L j head -> 0 < head ->
    lget_regN (lp_reg (DL2 L)) 2 = N.of_nat (head - 1).
Proof.
  intros. unfold DL2. rewrite lp_exec_jmp_regN.
  exact (DL1_regN2 L j head H H0).
Qed.

Lemma DL2_regN7 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DL2 L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DL2. rewrite lp_exec_jmp_regN.
  exact (DL1_regN7 L j head H).
Qed.

Lemma DL1_step :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_step (A6 L) = DL1 L.
Proof.
  intros L j head H Hmove. unfold lp_step, DL1.
  rewrite (A6_pc_move0 L j head H Hmove).
  rewrite (A6_code L j head H 67 ltac:(lia)). reflexivity.
Qed.

Lemma DL2_step :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_step (DL1 L) = DL2 L.
Proof.
  intros L j head H Hmove. unfold lp_step, DL2.
  rewrite (DL1_pc L j head H Hmove).
  rewrite (DL1_code L j head H 68 ltac:(lia)). reflexivity.
Qed.

Lemma action_move0_run :
  forall L j head, ActionInv L j head -> 0 < head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_run 2 (A6 L) = DL2 L /\
    lp_pc (DL2 L) = 70 /\
    lp_halted (DL2 L) = false /\
    lget_regN (lp_reg (DL2 L)) 2 = N.of_nat (head - 1) /\
    lget_regN (lp_reg (DL2 L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros L j head H Hpos Hmove.
  assert (Hrun : lp_run 2 (A6 L) = DL2 L).
  { rewrite (lp_run_succ 1 (A6 L) (A6_halted L j head H)).
    rewrite (DL1_step L j head H Hmove).
    rewrite (lp_run_succ 0 (DL1 L) (DL1_halted L j head H)).
    apply (DL2_step L j head H Hmove). }
  split; [exact Hrun|].
  split; [apply (DL2_pc L j head H Hmove)|].
  split; [apply (DL2_halted L j head H)|].
  split; [apply (DL2_regN2 L j head H Hpos)|].
  apply (DL2_regN7 L j head H).
Qed.

Definition DR1 (L : LPState) : LPState :=
  lp_exec (A6 L) (pMOVI 10 2).
Definition DR2 (L : LPState) : LPState :=
  lp_exec (DR1 L) (pCMP 9 10).
Definition DR3 (L : LPState) : LPState :=
  lp_exec (DR2 L) (pJMP pEQ 69).
Definition DM (L : LPState) : LPState :=
  lp_exec (DR3 L) (pJMP pALWAYS 70).

Lemma DR1_pc :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_pc (DR1 L) = 64.
Proof.
  intros. unfold DR1. rewrite lp_exec_movi_pc.
  rewrite (A6_pc_move_ne0 L j head H H0). reflexivity.
Qed.

Lemma DR1_halted :
  forall L j head, ActionInv L j head -> lp_halted (DR1 L) = false.
Proof.
  intros. unfold DR1. rewrite lp_exec_movi_halted. exact (A6_halted L j head H).
Qed.

Lemma DR1_len :
  forall L j head, ActionInv L j head -> List.length (lp_reg (DR1 L)) = 16.
Proof.
  intros. unfold DR1. rewrite lp_exec_reg_length. exact (A6_len L j head H).
Qed.

Lemma DR1_mem : forall L, lp_mem (DR1 L) = lp_mem (A6 L).
Proof. intros. unfold DR1. apply literal_lp_mem_pMOVI. Qed.

Lemma DR1_code :
  forall L j head, ActionInv L j head -> CodeOKm (lp_mem (DR1 L)).
Proof. intros. rewrite DR1_mem. exact (A6_code L j head H). Qed.

Lemma DR1_table :
  forall L j head, ActionInv L j head -> TableRowInv (lp_mem (DR1 L)) j.
Proof. intros. rewrite DR1_mem. exact (A6_table L j head H). Qed.

Lemma DR1_regN2 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DR1 L)) 2 = N.of_nat head.
Proof.
  intros. unfold DR1.
  rewrite (lp_exec_movi_regN_neq _ 10 2 2) by lia.
  exact (A6_regN2 L j head H).
Qed.

Lemma DR1_regN7 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DR1 L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DR1.
  rewrite (lp_exec_movi_regN_neq _ 10 2 7) by lia.
  exact (A6_regN7 L j head H).
Qed.

Lemma DR1_regN9 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DR1 L)) 9 =
    N.of_nat (nth 3 (nth j fixture_table []) 0).
Proof.
  intros. unfold DR1.
  rewrite (lp_exec_movi_regN_neq _ 10 2 9) by lia.
  exact (A6_regN9 L j head H).
Qed.

Lemma DR1_regN10 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DR1 L)) 10 = 2%N.
Proof.
  intros. unfold DR1.
  rewrite (lp_exec_movi_regN_eq _ 10 2)
    by (rewrite (A6_len L j head H); lia).
  reflexivity.
Qed.

Lemma DR2_pc :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_pc (DR2 L) = 65.
Proof.
  intros. unfold DR2. rewrite lp_exec_cmp_pc.
  rewrite (DR1_pc L j head H H0). reflexivity.
Qed.

Lemma DR2_halted :
  forall L j head, ActionInv L j head -> lp_halted (DR2 L) = false.
Proof.
  intros. unfold DR2. rewrite lp_exec_cmp_halted. exact (DR1_halted L j head H).
Qed.

Lemma DR2_len :
  forall L j head, ActionInv L j head -> List.length (lp_reg (DR2 L)) = 16.
Proof.
  intros. unfold DR2. rewrite lp_exec_reg_length. exact (DR1_len L j head H).
Qed.

Lemma DR2_mem : forall L, lp_mem (DR2 L) = lp_mem (A6 L).
Proof.
  intros. unfold DR2. rewrite literal_lp_mem_pCMP, DR1_mem. reflexivity.
Qed.

Lemma DR2_code :
  forall L j head, ActionInv L j head -> CodeOKm (lp_mem (DR2 L)).
Proof. intros. rewrite DR2_mem. exact (A6_code L j head H). Qed.

Lemma DR2_table :
  forall L j head, ActionInv L j head -> TableRowInv (lp_mem (DR2 L)) j.
Proof. intros. rewrite DR2_mem. exact (A6_table L j head H). Qed.

Lemma DR2_k :
  forall L j head, ActionInv L j head ->
    lp_k (DR2 L) =
    pack_k
      (N.eqb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 2%N)
      (N.ltb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 2%N).
Proof.
  intros. unfold DR2. rewrite lp_exec_cmp_k.
  rewrite (DR1_regN9 L j head H), (DR1_regN10 L j head H).
  reflexivity.
Qed.

Lemma DR2_k_lt4 :
  forall L j head, ActionInv L j head -> lp_k (DR2 L) < 4.
Proof.
  intros. rewrite (DR2_k L j head H). apply pack_k_lt4.
Qed.

Lemma DR3_pc_move1 :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_pc (DR3 L) = 66.
Proof.
  intros. unfold DR3. rewrite lp_exec_jmp_pc.
  rewrite (DR2_pc L j head H ltac:(lia)).
  rewrite (DR2_k L j head H).
  rewrite H0. reflexivity.
Qed.

Lemma DR3_pc_move2 :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_pc (DR3 L) = 69.
Proof.
  intros. unfold DR3. rewrite lp_exec_jmp_pc.
  rewrite (DR2_pc L j head H ltac:(lia)).
  rewrite (DR2_k L j head H).
  rewrite H0. reflexivity.
Qed.

Lemma DR3_halted :
  forall L j head, ActionInv L j head -> lp_halted (DR3 L) = false.
Proof.
  intros. unfold DR3. rewrite lp_exec_jmp_halted. exact (DR2_halted L j head H).
Qed.

Lemma DR3_len :
  forall L j head, ActionInv L j head -> List.length (lp_reg (DR3 L)) = 16.
Proof.
  intros. unfold DR3. rewrite lp_exec_reg_length. exact (DR2_len L j head H).
Qed.

Lemma DR3_mem : forall L, lp_mem (DR3 L) = lp_mem (A6 L).
Proof.
  intros. unfold DR3. rewrite literal_lp_mem_pJMP, DR2_mem. reflexivity.
Qed.

Lemma DR3_code :
  forall L j head, ActionInv L j head -> CodeOKm (lp_mem (DR3 L)).
Proof. intros. rewrite DR3_mem. exact (A6_code L j head H). Qed.

Lemma DR3_table :
  forall L j head, ActionInv L j head -> TableRowInv (lp_mem (DR3 L)) j.
Proof. intros. rewrite DR3_mem. exact (A6_table L j head H). Qed.

Lemma DR3_regN2 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DR3 L)) 2 = N.of_nat head.
Proof.
  intros. unfold DR3. rewrite lp_exec_jmp_regN.
  unfold DR2. rewrite lp_exec_cmp_regN.
  exact (DR1_regN2 L j head H).
Qed.

Lemma DR3_regN7 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DR3 L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DR3. rewrite lp_exec_jmp_regN.
  unfold DR2. rewrite lp_exec_cmp_regN.
  exact (DR1_regN7 L j head H).
Qed.

Lemma DR3_regN13 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DR3 L)) 13 = 1%N.
Proof.
  intros. unfold DR3. rewrite lp_exec_jmp_regN.
  unfold DR2. rewrite lp_exec_cmp_regN.
  unfold DR1. rewrite (lp_exec_movi_regN_neq _ 10 2 13) by lia.
  exact (A6_regN13 L j head H).
Qed.

Lemma DM_pc :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_pc (DM L) = 70.
Proof.
  intros. unfold DM. rewrite lp_exec_jmp_pc.
  rewrite (DR3_pc_move1 L j head H H0).
  rewrite (pred_passes_pALWAYS_lt4 (lp_k (DR3 L))
    ltac:(unfold DR3; rewrite lp_exec_jmp_k; apply (DR2_k_lt4 L j head H))).
  reflexivity.
Qed.

Lemma DM_halted :
  forall L j head, ActionInv L j head -> lp_halted (DM L) = false.
Proof.
  intros. unfold DM. rewrite lp_exec_jmp_halted. exact (DR3_halted L j head H).
Qed.

Lemma DM_len :
  forall L j head, ActionInv L j head -> List.length (lp_reg (DM L)) = 16.
Proof.
  intros. unfold DM. rewrite lp_exec_reg_length. exact (DR3_len L j head H).
Qed.

Lemma DM_mem : forall L, lp_mem (DM L) = lp_mem (A6 L).
Proof.
  intros. unfold DM. rewrite literal_lp_mem_pJMP, DR3_mem. reflexivity.
Qed.

Lemma DM_code :
  forall L j head, ActionInv L j head -> CodeOKm (lp_mem (DM L)).
Proof. intros. rewrite DM_mem. exact (A6_code L j head H). Qed.

Lemma DM_table :
  forall L j head, ActionInv L j head -> TableRowInv (lp_mem (DM L)) j.
Proof. intros. rewrite DM_mem. exact (A6_table L j head H). Qed.

Lemma DM_regN2 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DM L)) 2 = N.of_nat head.
Proof.
  intros. unfold DM. rewrite lp_exec_jmp_regN.
  exact (DR3_regN2 L j head H).
Qed.

Lemma DM_regN7 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DM L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DM. rewrite lp_exec_jmp_regN.
  exact (DR3_regN7 L j head H).
Qed.

Lemma DR1_step :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_step (A6 L) = DR1 L.
Proof.
  intros L j head H Hmove. unfold lp_step, DR1.
  rewrite (A6_pc_move_ne0 L j head H Hmove).
  rewrite (A6_code L j head H 63 ltac:(lia)). reflexivity.
Qed.

Lemma DR2_step :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_step (DR1 L) = DR2 L.
Proof.
  intros L j head H Hmove. unfold lp_step, DR2.
  rewrite (DR1_pc L j head H Hmove).
  rewrite (DR1_code L j head H 64 ltac:(lia)). reflexivity.
Qed.

Lemma DR3_step :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_step (DR2 L) = DR3 L.
Proof.
  intros L j head H Hmove. unfold lp_step, DR3.
  rewrite (DR2_pc L j head H Hmove).
  rewrite (DR2_code L j head H 65 ltac:(lia)). reflexivity.
Qed.

Lemma DM_step :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_step (DR3 L) = DM L.
Proof.
  intros L j head H Hmove. unfold lp_step, DM.
  rewrite (DR3_pc_move1 L j head H Hmove).
  rewrite (DR3_code L j head H 66 ltac:(lia)). reflexivity.
Qed.

Lemma action_move1_run :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_run 4 (A6 L) = DM L /\
    lp_pc (DM L) = 70 /\
    lp_halted (DM L) = false /\
    lget_regN (lp_reg (DM L)) 2 = N.of_nat head /\
    lget_regN (lp_reg (DM L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros L j head H Hmove.
  assert (Hne : nth 3 (nth j fixture_table []) 0 <> 0) by lia.
  assert (Hrun : lp_run 4 (A6 L) = DM L).
  { rewrite (lp_run_succ 3 (A6 L) (A6_halted L j head H)).
    rewrite (DR1_step L j head H Hne).
    rewrite (lp_run_succ 2 (DR1 L) (DR1_halted L j head H)).
    rewrite (DR2_step L j head H Hne).
    rewrite (lp_run_succ 1 (DR2 L) (DR2_halted L j head H)).
    rewrite (DR3_step L j head H Hne).
    rewrite (lp_run_succ 0 (DR3 L) (DR3_halted L j head H)).
    apply (DM_step L j head H Hmove). }
  split; [exact Hrun|].
  split; [apply (DM_pc L j head H Hmove)|].
  split; [apply (DM_halted L j head H)|].
  split; [apply (DM_regN2 L j head H)|].
  apply (DM_regN7 L j head H).
Qed.

Definition DR4 (L : LPState) : LPState :=
  lp_exec (DR3 L) (pADD 2 2 13).

Lemma DR4_pc :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_pc (DR4 L) = 70.
Proof.
  intros. unfold DR4. rewrite lp_exec_add_pc.
  rewrite (DR3_pc_move2 L j head H H0). reflexivity.
Qed.

Lemma DR4_halted :
  forall L j head, ActionInv L j head -> lp_halted (DR4 L) = false.
Proof.
  intros. unfold DR4. rewrite lp_exec_add_halted. exact (DR3_halted L j head H).
Qed.

Lemma DR4_len :
  forall L j head, ActionInv L j head -> List.length (lp_reg (DR4 L)) = 16.
Proof.
  intros. unfold DR4. rewrite lp_exec_reg_length. exact (DR3_len L j head H).
Qed.

Lemma DR4_mem : forall L, lp_mem (DR4 L) = lp_mem (A6 L).
Proof.
  intros. unfold DR4. rewrite lp_exec_add_mem, DR3_mem. reflexivity.
Qed.

Lemma DR4_code :
  forall L j head, ActionInv L j head -> CodeOKm (lp_mem (DR4 L)).
Proof. intros. rewrite DR4_mem. exact (A6_code L j head H). Qed.

Lemma DR4_table :
  forall L j head, ActionInv L j head -> TableRowInv (lp_mem (DR4 L)) j.
Proof. intros. rewrite DR4_mem. exact (A6_table L j head H). Qed.

Lemma DR4_regN2 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DR4 L)) 2 = N.of_nat (head + 1).
Proof.
  intros L j head H. unfold DR4.
  rewrite (lp_exec_add_regN_eq (DR3 L) 2 2 13)
    by (rewrite (DR3_len L j head H); lia).
  rewrite (DR3_regN2 L j head H).
  rewrite (DR3_regN13 L j head H).
  replace (N.of_nat 1) with 1%N by reflexivity.
  rewrite (mod32N_succ_one head
    (head_succ_lt_two32 head (AI_head L j head H))).
  reflexivity.
Qed.

Lemma DR4_regN7 :
  forall L j head, ActionInv L j head ->
    lget_regN (lp_reg (DR4 L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DR4.
  rewrite (lp_exec_add_regN_neq (DR3 L) 2 2 13 7) by lia.
  exact (DR3_regN7 L j head H).
Qed.

Lemma DR4_step :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_step (DR3 L) = DR4 L.
Proof.
  intros L j head H Hmove. unfold lp_step, DR4.
  rewrite (DR3_pc_move2 L j head H Hmove).
  rewrite (DR3_code L j head H 69 ltac:(lia)). reflexivity.
Qed.

Lemma action_move2_run :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_run 4 (A6 L) = DR4 L /\
    lp_pc (DR4 L) = 70 /\
    lp_halted (DR4 L) = false /\
    lget_regN (lp_reg (DR4 L)) 2 = N.of_nat (head + 1) /\
    lget_regN (lp_reg (DR4 L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros L j head H Hmove.
  assert (Hne : nth 3 (nth j fixture_table []) 0 <> 0) by lia.
  assert (Hrun : lp_run 4 (A6 L) = DR4 L).
  { rewrite (lp_run_succ 3 (A6 L) (A6_halted L j head H)).
    rewrite (DR1_step L j head H Hne).
    rewrite (lp_run_succ 2 (DR1 L) (DR1_halted L j head H)).
    rewrite (DR2_step L j head H Hne).
    rewrite (lp_run_succ 1 (DR2 L) (DR2_halted L j head H)).
    rewrite (DR3_step L j head H Hne).
    rewrite (lp_run_succ 0 (DR3 L) (DR3_halted L j head H)).
    apply (DR4_step L j head H Hmove). }
  split; [exact Hrun|].
  split; [apply (DR4_pc L j head H Hmove)|].
  split; [apply (DR4_halted L j head H)|].
  split; [apply (DR4_regN2 L j head H)|].
  apply (DR4_regN7 L j head H).
Qed.

Lemma A1_step : forall L j head, ActionInv L j head -> lp_step L = A1 L.
Proof.
  intros L j head H. unfold lp_step, A1.
  rewrite (AI_pc L j head H).
  rewrite (AI_code L j head H 57 ltac:(lia)). reflexivity.
Qed.

Lemma A2_step : forall L j head, ActionInv L j head -> lp_step (A1 L) = A2 L.
Proof.
  intros L j head H. unfold lp_step, A2.
  rewrite (A1_pc L j head H).
  rewrite (A1_code L j head H 58 ltac:(lia)). reflexivity.
Qed.

Lemma A3_step : forall L j head, ActionInv L j head -> lp_step (A2 L) = A3 L.
Proof.
  intros L j head H. unfold lp_step, A3.
  rewrite (A2_pc L j head H).
  rewrite (A2_code L j head H 59 ltac:(lia)). reflexivity.
Qed.

Lemma A4_step : forall L j head, ActionInv L j head -> lp_step (A3 L) = A4 L.
Proof.
  intros L j head H. unfold lp_step, A4.
  rewrite (A3_pc L j head H).
  rewrite (A3_code L j head H 60 ltac:(lia)). reflexivity.
Qed.

Lemma A5_step : forall L j head, ActionInv L j head -> lp_step (A4 L) = A5 L.
Proof.
  intros L j head H. unfold lp_step, A5.
  rewrite (A4_pc L j head H).
  rewrite (A4_code L j head H 61 ltac:(lia)). reflexivity.
Qed.

Lemma A6_step : forall L j head, ActionInv L j head -> lp_step (A5 L) = A6 L.
Proof.
  intros L j head H. unfold lp_step, A6.
  rewrite (A5_pc L j head H).
  rewrite (A5_code L j head H 62 ltac:(lia)). reflexivity.
Qed.

Lemma action_prelude_run :
  forall L j head, ActionInv L j head -> lp_run 6 L = A6 L.
Proof.
  intros L j head H.
  rewrite (lp_run_succ 5 L (AI_halted L j head H)).
  rewrite (A1_step L j head H).
  rewrite (lp_run_succ 4 (A1 L) (A1_halted L j head H)).
  rewrite (A2_step L j head H).
  rewrite (lp_run_succ 3 (A2 L) (A2_halted L j head H)).
  rewrite (A3_step L j head H).
  rewrite (lp_run_succ 2 (A3 L) (A3_halted L j head H)).
  rewrite (A4_step L j head H).
  rewrite (lp_run_succ 1 (A4 L) (A4_halted L j head H)).
  rewrite (A5_step L j head H).
  rewrite (lp_run_succ 0 (A5 L) (A5_halted L j head H)).
  rewrite (A6_step L j head H).
  reflexivity.
Qed.

Print Assumptions action_prelude_run.

Print Assumptions action_move0_run.

Print Assumptions action_move1_run.

Print Assumptions action_move2_run.
