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

Lemma A6_regN15_gen :
  forall L, lget_regN (lp_reg (A6 L)) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros. unfold A6, A5, A4, A3.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 0 15) by lia.
  rewrite (lp_exec_ld_regN_neq _ 9 7 3 15) by lia.
  unfold A2. rewrite lp_exec_st_regN.
  unfold A1. rewrite (lp_exec_ld_regN_neq _ 9 7 2 15) by lia.
  reflexivity.
Qed.

Lemma A6_regN0_gen :
  forall L, lget_regN (lp_reg (A6 L)) 0 = lget_regN (lp_reg L) 0.
Proof.
  intros. unfold A6, A5, A4, A3.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 0 0) by lia.
  rewrite (lp_exec_ld_regN_neq _ 9 7 3 0) by lia.
  unfold A2. rewrite lp_exec_st_regN.
  unfold A1. rewrite (lp_exec_ld_regN_neq _ 9 7 2 0) by lia.
  reflexivity.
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

Lemma A6_wf :
  forall L j head, ActionInv L j head -> MemP_wf (lp_mem (A6 L)).
Proof.
  intros. rewrite A6_mem, A5_mem, A4_mem, A3_mem.
  apply (A2_wf L j head H).
Qed.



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

Lemma DL2_regN15_gen :
  forall L, lget_regN (lp_reg (DL2 L)) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros. unfold DL2, DL1.
  rewrite lp_exec_jmp_regN.
  rewrite (lp_exec_sub_regN_neq _ 2 2 13 15) by lia.
  apply A6_regN15_gen.
Qed.

Lemma DL2_regN0_gen :
  forall L, lget_regN (lp_reg (DL2 L)) 0 = lget_regN (lp_reg L) 0.
Proof.
  intros. unfold DL2, DL1.
  rewrite lp_exec_jmp_regN.
  rewrite (lp_exec_sub_regN_neq _ 2 2 13 0) by lia.
  apply A6_regN0_gen.
Qed.

Lemma DM_regN15_gen :
  forall L, lget_regN (lp_reg (DM L)) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros. unfold DM, DR3, DR2, DR1.
  rewrite lp_exec_jmp_regN, lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 2 15) by lia.
  apply A6_regN15_gen.
Qed.

Lemma DM_regN0_gen :
  forall L, lget_regN (lp_reg (DM L)) 0 = lget_regN (lp_reg L) 0.
Proof.
  intros. unfold DM, DR3, DR2, DR1.
  rewrite lp_exec_jmp_regN, lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 2 0) by lia.
  apply A6_regN0_gen.
Qed.

Lemma DR4_regN15_gen :
  forall L, lget_regN (lp_reg (DR4 L)) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros. unfold DR4.
  rewrite (lp_exec_add_regN_neq _ 2 2 13 15) by lia.
  unfold DR3, DR2, DR1.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 2 15) by lia.
  apply A6_regN15_gen.
Qed.

Lemma DR4_regN0_gen :
  forall L, lget_regN (lp_reg (DR4 L)) 0 = lget_regN (lp_reg L) 0.
Proof.
  intros. unfold DR4.
  rewrite (lp_exec_add_regN_neq _ 2 2 13 0) by lia.
  unfold DR3, DR2, DR1.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 2 0) by lia.
  apply A6_regN0_gen.
Qed.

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

Lemma reg2_of_N :
  forall X nh, lget_regN (lp_reg X) 2 = N.of_nat nh ->
    lget_reg (lp_reg X) 2 = nh.
Proof. intros. unfold lget_reg. rewrite H. rewrite Nat2N.id. reflexivity. Qed.

Lemma reg15_of_N :
  forall X n, lget_regN (lp_reg X) 15 = N.of_nat n ->
    lget_reg (lp_reg X) 15 = n.
Proof. intros. unfold lget_reg. rewrite H. rewrite Nat2N.id. reflexivity. Qed.

Lemma lp_exec_ret_pc :
  forall L, lp_pc (lp_exec L pRET) = lget_reg (lp_reg L) 15.
Proof. reflexivity. Qed.

Record WriteInv (X : LPState) (j nh : nat) : Prop := {
  wi_pc : lp_pc X = 70;
  wi_halted : lp_halted X = false;
  wi_len : List.length (lp_reg X) = 16;
  wi_wf : MemP_wf (lp_mem X);
  wi_code : CodeOKm (lp_mem X);
  wi_table : TableRowInv (lp_mem X) j;
  wi_reg2 : lget_regN (lp_reg X) 2 = N.of_nat nh;
  wi_reg7 : lget_regN (lp_reg X) 7 = N.of_nat (j * 8 + 104);
  wi_reg15 : lget_regN (lp_reg X) 15 = N.of_nat 32;
  wi_reg0 : lget_regN (lp_reg X) 0 = 0%N;
  wi_j : j < 184
}.

Definition W1 (X : LPState) : LPState := lp_exec X (pST 2 0 101).
Definition W2 (X : LPState) : LPState := lp_exec (W1 X) (pLD 9 7 4).
Definition W3 (X : LPState) : LPState := lp_exec (W2 X) (pST 9 0 100).
Definition W4 (X : LPState) : LPState := lp_exec (W3 X) (pLD 9 7 5).
Definition W5 (X : LPState) : LPState := lp_exec (W4 X) (pCMP 9 0).
Definition W6 (X : LPState) : LPState := lp_exec (W5 X) (pJMP pEQ 78).

Lemma W1_pc : forall X j nh, WriteInv X j nh -> lp_pc (W1 X) = 71.
Proof. intros. unfold W1. rewrite lp_exec_st_pc, (wi_pc X j nh H). reflexivity. Qed.

Lemma W1_halted : forall X j nh, WriteInv X j nh -> lp_halted (W1 X) = false.
Proof.
  intros. unfold W1. rewrite lp_exec_st_halted. exact (wi_halted X j nh H).
Qed.

Lemma W1_len : forall X j nh, WriteInv X j nh -> List.length (lp_reg (W1 X)) = 16.
Proof.
  intros. unfold W1. rewrite lp_exec_reg_length. exact (wi_len X j nh H).
Qed.

Lemma W1_wf : forall X j nh, WriteInv X j nh -> MemP_wf (lp_mem (W1 X)).
Proof.
  intros. unfold W1. apply lp_exec_mem_wf. exact (wi_wf X j nh H).
Qed.

Lemma W1_mem :
  forall X j nh, WriteInv X j nh ->
    lp_mem (W1 X) =
    mem_set (lp_mem X) 101 (nan_mkwordN (N.of_nat nh) 10).
Proof.
  intros. unfold W1. rewrite literal_lp_mem_pST.
  assert (Hzero : lget_reg (lp_reg X) 0 = 0)
    by (unfold lget_reg; rewrite (wi_reg0 X j nh H); reflexivity).
  rewrite Hzero. replace (0 + 101) with 101 by lia.
  rewrite (wi_reg2 X j nh H). reflexivity.
Qed.

Lemma W1_code : forall X j nh, WriteInv X j nh -> CodeOKm (lp_mem (W1 X)).
Proof.
  intros. rewrite (W1_mem X j nh H).
  apply CodeOKm_mem_set_data; [lia|lia|exact (wi_wf X j nh H)|exact (wi_code X j nh H)].
Qed.

Lemma W1_table : forall X j nh, WriteInv X j nh -> TableRowInv (lp_mem (W1 X)) j.
Proof.
  intros. rewrite (W1_mem X j nh H).
  apply TableRowInv_mem_set_low; [unfold fixture_table_base; lia|exact (wi_j X j nh H)|exact (wi_wf X j nh H)|exact (wi_table X j nh H)].
Qed.

Lemma W1_reg2 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W1 X)) 2 = N.of_nat nh.
Proof. intros. unfold W1. rewrite lp_exec_st_regN. exact (wi_reg2 X j nh H). Qed.

Lemma W1_reg7 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W1 X)) 7 = N.of_nat (j * 8 + 104).
Proof. intros. unfold W1. rewrite lp_exec_st_regN. exact (wi_reg7 X j nh H). Qed.

Lemma W1_reg15 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W1 X)) 15 = N.of_nat 32.
Proof. intros. unfold W1. rewrite lp_exec_st_regN. exact (wi_reg15 X j nh H). Qed.

Lemma W1_reg0 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W1 X)) 0 = 0%N.
Proof. intros. unfold W1. rewrite lp_exec_st_regN. exact (wi_reg0 X j nh H). Qed.

Lemma W2_pc : forall X j nh, WriteInv X j nh -> lp_pc (W2 X) = 72.
Proof. intros. unfold W2. rewrite lp_exec_ld_pc, (W1_pc X j nh H). reflexivity. Qed.

Lemma W2_halted : forall X j nh, WriteInv X j nh -> lp_halted (W2 X) = false.
Proof.
  intros. unfold W2. rewrite lp_exec_ld_halted. exact (W1_halted X j nh H).
Qed.

Lemma W2_len : forall X j nh, WriteInv X j nh -> List.length (lp_reg (W2 X)) = 16.
Proof. intros. unfold W2. rewrite lp_exec_reg_length. exact (W1_len X j nh H). Qed.

Lemma W2_mem : forall X, lp_mem (W2 X) = lp_mem (W1 X).
Proof. intros. unfold W2. apply literal_lp_mem_pLD. Qed.

Lemma W2_code : forall X j nh, WriteInv X j nh -> CodeOKm (lp_mem (W2 X)).
Proof. intros. rewrite W2_mem. exact (W1_code X j nh H). Qed.

Lemma W2_table : forall X j nh, WriteInv X j nh -> TableRowInv (lp_mem (W2 X)) j.
Proof. intros. rewrite W2_mem. exact (W1_table X j nh H). Qed.

Lemma W2_reg0 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W2 X)) 0 = 0%N.
Proof. intros. unfold W2. rewrite (lp_exec_ld_regN_neq _ 9 7 4 0) by lia. exact (W1_reg0 X j nh H). Qed.

Lemma W2_reg7 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W2 X)) 7 = N.of_nat (j * 8 + 104).
Proof. intros. unfold W2. rewrite (lp_exec_ld_regN_neq _ 9 7 4 7) by lia. exact (W1_reg7 X j nh H). Qed.

Lemma W2_regN9 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (W2 X)) 9 =
    N.of_nat (nth 4 (nth j fixture_table []) 0).
Proof.
  intros X j nh H. unfold W2.
  rewrite (lp_exec_ld_regN_eq (W1 X) 9 7 4)
    by (rewrite (W1_len X j nh H); lia).
  change (word_payload
    (mem_get (lp_mem (W1 X)) (lget_reg (lp_reg (W1 X)) 7 + 4)) =
    N.of_nat (nth 4 (nth j fixture_table []) 0)).
  rewrite (reg7_of_N (W1 X) j (W1_reg7 X j nh H)).
  replace (j * 8 + 104 + 4)
    with (fixture_table_base + 8 * j + 4) by (unfold fixture_table_base; lia).
  exact (W1_table X j nh H 4 ltac:(lia)).
Qed.

Lemma W3_pc : forall X j nh, WriteInv X j nh -> lp_pc (W3 X) = 73.
Proof. intros. unfold W3. rewrite lp_exec_st_pc, (W2_pc X j nh H). reflexivity. Qed.

Lemma W3_halted : forall X j nh, WriteInv X j nh -> lp_halted (W3 X) = false.
Proof. intros. unfold W3. rewrite lp_exec_st_halted. exact (W2_halted X j nh H). Qed.

Lemma W3_len : forall X j nh, WriteInv X j nh -> List.length (lp_reg (W3 X)) = 16.
Proof. intros. unfold W3. rewrite lp_exec_reg_length. exact (W2_len X j nh H). Qed.

Lemma W3_wf : forall X j nh, WriteInv X j nh -> MemP_wf (lp_mem (W3 X)).
Proof.
  intros. unfold W3. apply lp_exec_mem_wf. rewrite W2_mem.
  exact (W1_wf X j nh H).
Qed.

Lemma W3_mem :
  forall X j nh, WriteInv X j nh ->
    lp_mem (W3 X) =
    mem_set (lp_mem (W1 X)) 100
      (nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
Proof.
  intros. unfold W3. rewrite literal_lp_mem_pST, W2_mem.
  change (mem_set (lp_mem (W1 X))
    (lget_reg (lp_reg (W2 X)) 0 + 100)
    (nan_mkwordN (lget_regN (lp_reg (W2 X)) 9) 10) =
    mem_set (lp_mem (W1 X)) 100
      (nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10)).
  rewrite (W2_regN9 X j nh H).
  assert (Hzero : lget_reg (lp_reg (W2 X)) 0 = 0)
    by (unfold lget_reg; rewrite (W2_reg0 X j nh H); reflexivity).
  rewrite Hzero. replace (0 + 100) with 100 by lia. reflexivity.
Qed.

Lemma W3_code : forall X j nh, WriteInv X j nh -> CodeOKm (lp_mem (W3 X)).
Proof.
  intros. rewrite (W3_mem X j nh H).
  apply CodeOKm_mem_set_data; [lia|lia|exact (W1_wf X j nh H)|exact (W1_code X j nh H)].
Qed.

Lemma W3_table : forall X j nh, WriteInv X j nh -> TableRowInv (lp_mem (W3 X)) j.
Proof.
  intros. rewrite (W3_mem X j nh H).
  apply TableRowInv_mem_set_low; [unfold fixture_table_base; lia|exact (wi_j X j nh H)|exact (W1_wf X j nh H)|exact (W1_table X j nh H)].
Qed.

Lemma W3_reg0 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W3 X)) 0 = 0%N.
Proof. intros. unfold W3. rewrite lp_exec_st_regN. exact (W2_reg0 X j nh H). Qed.

Lemma W3_reg7 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W3 X)) 7 = N.of_nat (j * 8 + 104).
Proof. intros. unfold W3. rewrite lp_exec_st_regN. exact (W2_reg7 X j nh H). Qed.

Lemma W3_len' : forall X j nh, WriteInv X j nh -> List.length (lp_reg (W3 X)) = 16.
Proof. intros. exact (W3_len X j nh H). Qed.

Lemma W4_pc : forall X j nh, WriteInv X j nh -> lp_pc (W4 X) = 74.
Proof. intros. unfold W4. rewrite lp_exec_ld_pc, (W3_pc X j nh H). reflexivity. Qed.

Lemma W4_halted : forall X j nh, WriteInv X j nh -> lp_halted (W4 X) = false.
Proof. intros. unfold W4. rewrite lp_exec_ld_halted. exact (W3_halted X j nh H). Qed.

Lemma W4_len : forall X j nh, WriteInv X j nh -> List.length (lp_reg (W4 X)) = 16.
Proof. intros. unfold W4. rewrite lp_exec_reg_length. exact (W3_len X j nh H). Qed.

Lemma W4_mem : forall X, lp_mem (W4 X) = lp_mem (W3 X).
Proof. intros. unfold W4. apply literal_lp_mem_pLD. Qed.

Lemma W4_code : forall X j nh, WriteInv X j nh -> CodeOKm (lp_mem (W4 X)).
Proof. intros. rewrite W4_mem. exact (W3_code X j nh H). Qed.

Lemma W4_reg0 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W4 X)) 0 = 0%N.
Proof. intros. unfold W4. rewrite (lp_exec_ld_regN_neq _ 9 7 5 0) by lia. exact (W3_reg0 X j nh H). Qed.

Lemma W4_reg7 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W4 X)) 7 = N.of_nat (j * 8 + 104).
Proof. intros. unfold W4. rewrite (lp_exec_ld_regN_neq _ 9 7 5 7) by lia. exact (W3_reg7 X j nh H). Qed.

Lemma W4_regN9 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (W4 X)) 9 =
    N.of_nat (nth 5 (nth j fixture_table []) 0).
Proof.
  intros X j nh H. unfold W4.
  rewrite (lp_exec_ld_regN_eq (W3 X) 9 7 5)
    by (rewrite (W3_len X j nh H); lia).
  change (word_payload
    (mem_get (lp_mem (W3 X)) (lget_reg (lp_reg (W3 X)) 7 + 5)) =
    N.of_nat (nth 5 (nth j fixture_table []) 0)).
  rewrite (reg7_of_N (W3 X) j (W3_reg7 X j nh H)).
  replace (j * 8 + 104 + 5)
    with (fixture_table_base + 8 * j + 5) by (unfold fixture_table_base; lia).
  exact (W3_table X j nh H 5 ltac:(lia)).
Qed.

Lemma W5_pc : forall X j nh, WriteInv X j nh -> lp_pc (W5 X) = 75.
Proof. intros. unfold W5. rewrite lp_exec_cmp_pc, (W4_pc X j nh H). reflexivity. Qed.

Lemma W5_halted : forall X j nh, WriteInv X j nh -> lp_halted (W5 X) = false.
Proof. intros. unfold W5. rewrite lp_exec_cmp_halted. exact (W4_halted X j nh H). Qed.

Lemma W5_len : forall X j nh, WriteInv X j nh -> List.length (lp_reg (W5 X)) = 16.
Proof. intros. unfold W5. rewrite lp_exec_reg_length. exact (W4_len X j nh H). Qed.

Lemma W5_mem : forall X, lp_mem (W5 X) = lp_mem (W3 X).
Proof. intros. unfold W5. rewrite literal_lp_mem_pCMP, W4_mem. reflexivity. Qed.

Lemma W5_code : forall X j nh, WriteInv X j nh -> CodeOKm (lp_mem (W5 X)).
Proof. intros. rewrite W5_mem. exact (W3_code X j nh H). Qed.

Lemma W5_k :
  forall X j nh, WriteInv X j nh ->
    lp_k (W5 X) =
    pack_k
      (N.eqb (N.of_nat (nth 5 (nth j fixture_table []) 0)) 0%N)
      (N.ltb (N.of_nat (nth 5 (nth j fixture_table []) 0)) 0%N).
Proof.
  intros. unfold W5. rewrite lp_exec_cmp_k.
  rewrite (W4_regN9 X j nh H).
  rewrite (W4_reg0 X j nh H).
  reflexivity.
Qed.

Lemma W6_pc_halt0 :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 = 0 -> lp_pc (W6 X) = 78.
Proof.
  intros. unfold W6. rewrite lp_exec_jmp_pc, (W5_pc X j nh H), (W5_k X j nh H).
  rewrite H0. rewrite N_eqb_self. cbn. reflexivity.
Qed.

Lemma W6_pc_halt1 :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_pc (W6 X) = 76.
Proof.
  intros. unfold W6. rewrite lp_exec_jmp_pc, (W5_pc X j nh H), (W5_k X j nh H).
  assert (Heqb : N.eqb (N.of_nat (nth 5 (nth j fixture_table []) 0)) 0%N = false).
  { apply N.eqb_neq. intro E. apply H0.
    apply (f_equal N.to_nat) in E. repeat rewrite Nat2N.id in E. cbn in E. exact E. }
  rewrite Heqb. destruct (N.ltb (N.of_nat (nth 5 (nth j fixture_table []) 0)) 0%N);
    reflexivity.
Qed.

Lemma W6_halted : forall X j nh, WriteInv X j nh -> lp_halted (W6 X) = false.
Proof. intros. unfold W6. rewrite lp_exec_jmp_halted. exact (W5_halted X j nh H). Qed.

Lemma W6_len : forall X j nh, WriteInv X j nh -> List.length (lp_reg (W6 X)) = 16.
Proof. intros. unfold W6. rewrite lp_exec_reg_length. exact (W5_len X j nh H). Qed.

Lemma W6_mem : forall X, lp_mem (W6 X) = lp_mem (W3 X).
Proof. intros. unfold W6. rewrite literal_lp_mem_pJMP, W5_mem. reflexivity. Qed.

Lemma W6_code : forall X j nh, WriteInv X j nh -> CodeOKm (lp_mem (W6 X)).
Proof. intros. rewrite W6_mem. exact (W3_code X j nh H). Qed.

Lemma W6_reg0 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (W6 X)) 0 = 0%N.
Proof.
  intros. unfold W6, W5, W4. rewrite lp_exec_jmp_regN, lp_exec_cmp_regN,
    (lp_exec_ld_regN_neq _ 9 7 5 0) by lia.
  exact (W3_reg0 X j nh H).
Qed.

Lemma W6_reg15 : forall X j nh, WriteInv X j nh ->
  lget_regN (lp_reg (W6 X)) 15 = N.of_nat 32.
Proof.
  intros. unfold W6, W5, W4. rewrite lp_exec_jmp_regN, lp_exec_cmp_regN,
    (lp_exec_ld_regN_neq _ 9 7 5 15) by lia.
  unfold W3. rewrite lp_exec_st_regN.
  unfold W2. rewrite (lp_exec_ld_regN_neq _ 9 7 4 15) by lia.
  unfold W1. rewrite lp_exec_st_regN.
  exact (wi_reg15 X j nh H).
Qed.

Lemma W1_step : forall X j nh, WriteInv X j nh -> lp_step X = W1 X.
Proof.
  intros. unfold lp_step, W1.
  rewrite (wi_pc X j nh H), (wi_code X j nh H 70 ltac:(lia)).
  reflexivity.
Qed.

Lemma W2_step : forall X j nh, WriteInv X j nh -> lp_step (W1 X) = W2 X.
Proof.
  intros. unfold lp_step, W2.
  rewrite (W1_pc X j nh H), (W1_code X j nh H 71 ltac:(lia)).
  reflexivity.
Qed.

Lemma W3_step : forall X j nh, WriteInv X j nh -> lp_step (W2 X) = W3 X.
Proof.
  intros. unfold lp_step, W3.
  rewrite (W2_pc X j nh H), (W2_code X j nh H 72 ltac:(lia)).
  reflexivity.
Qed.

Lemma W4_step : forall X j nh, WriteInv X j nh -> lp_step (W3 X) = W4 X.
Proof.
  intros. unfold lp_step, W4.
  rewrite (W3_pc X j nh H), (W3_code X j nh H 73 ltac:(lia)).
  reflexivity.
Qed.

Lemma W5_step : forall X j nh, WriteInv X j nh -> lp_step (W4 X) = W5 X.
Proof.
  intros. unfold lp_step, W5.
  rewrite (W4_pc X j nh H), (W4_code X j nh H 74 ltac:(lia)).
  reflexivity.
Qed.

Lemma W6_step : forall X j nh, WriteInv X j nh -> lp_step (W5 X) = W6 X.
Proof.
  intros. unfold lp_step, W6.
  rewrite (W5_pc X j nh H), (W5_code X j nh H 75 ltac:(lia)).
  reflexivity.
Qed.

Lemma writeback_common_run :
  forall X j nh, WriteInv X j nh -> lp_run 6 X = W6 X.
Proof.
  intros X j nh H.
  rewrite (lp_run_succ 5 X (wi_halted X j nh H)).
  rewrite (W1_step X j nh H).
  rewrite (lp_run_succ 4 (W1 X) (W1_halted X j nh H)).
  rewrite (W2_step X j nh H).
  rewrite (lp_run_succ 3 (W2 X) (W2_halted X j nh H)).
  rewrite (W3_step X j nh H).
  rewrite (lp_run_succ 2 (W3 X) (W3_halted X j nh H)).
  rewrite (W4_step X j nh H).
  rewrite (lp_run_succ 1 (W4 X) (W4_halted X j nh H)).
  rewrite (W5_step X j nh H).
  rewrite (lp_run_succ 0 (W5 X) (W5_halted X j nh H)).
  rewrite (W6_step X j nh H).
  reflexivity.
Qed.

Definition W7 (X : LPState) : LPState := lp_exec (W6 X) pRET.

Lemma W7_pc : forall X j nh, WriteInv X j nh -> lp_pc (W7 X) = 32.
Proof.
  intros. unfold W7. rewrite lp_exec_ret_pc.
  apply (reg15_of_N (W6 X) 32 (W6_reg15 X j nh H)).
Qed.

Lemma W7_halted : forall X j nh, WriteInv X j nh -> lp_halted (W7 X) = false.
Proof.
  intros. unfold W7. rewrite lp_exec_ret_halted. exact (W6_halted X j nh H).
Qed.

Lemma W7_len : forall X j nh, WriteInv X j nh -> List.length (lp_reg (W7 X)) = 16.
Proof. intros. unfold W7. rewrite lp_exec_reg_length. exact (W6_len X j nh H). Qed.

Lemma W7_mem : forall X, lp_mem (W7 X) = lp_mem (W3 X).
Proof. intros. unfold W7. rewrite lp_exec_ret_mem, W6_mem. reflexivity. Qed.

Lemma W7_step :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 = 0 -> lp_step (W6 X) = W7 X.
Proof.
  intros X j nh H Hhalt. unfold lp_step, W7.
  rewrite (W6_pc_halt0 X j nh H Hhalt).
  rewrite (W6_code X j nh H 78 ltac:(lia)). reflexivity.
Qed.

Lemma writeback_halt0_run :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run 7 X = W7 X.
Proof.
  intros X j nh H Hhalt.
  change (lp_run (6 + 1) X = W7 X).
  rewrite (lp_run_add 6 1 X).
  2: { rewrite (writeback_common_run X j nh H). exact (W6_halted X j nh H). }
  rewrite (writeback_common_run X j nh H).
  rewrite (lp_run_succ 0 (W6 X) (W6_halted X j nh H)).
  apply (W7_step X j nh H Hhalt).
Qed.

Definition WH1 (X : LPState) : LPState := lp_exec (W6 X) (pMOVI 9 1).
Definition WH2 (X : LPState) : LPState := lp_exec (WH1 X) (pST 9 0 102).
Definition WH3 (X : LPState) : LPState := lp_exec (WH2 X) pRET.

Lemma WH1_pc :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_pc (WH1 X) = 77.
Proof.
  intros. unfold WH1. rewrite lp_exec_movi_pc.
  rewrite (W6_pc_halt1 X j nh H H0). reflexivity.
Qed.

Lemma WH1_halted :
  forall X j nh, WriteInv X j nh -> lp_halted (WH1 X) = false.
Proof.
  intros. unfold WH1. rewrite lp_exec_movi_halted. exact (W6_halted X j nh H).
Qed.

Lemma WH1_len :
  forall X j nh, WriteInv X j nh -> List.length (lp_reg (WH1 X)) = 16.
Proof. intros. unfold WH1. rewrite lp_exec_reg_length. exact (W6_len X j nh H). Qed.

Lemma WH1_mem : forall X, lp_mem (WH1 X) = lp_mem (W3 X).
Proof. intros. unfold WH1. rewrite literal_lp_mem_pMOVI, W6_mem. reflexivity. Qed.

Lemma WH1_code :
  forall X j nh, WriteInv X j nh -> CodeOKm (lp_mem (WH1 X)).
Proof. intros. rewrite WH1_mem. exact (W3_code X j nh H). Qed.

Lemma WH1_reg0 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (WH1 X)) 0 = 0%N.
Proof.
  intros. unfold WH1. rewrite (lp_exec_movi_regN_neq _ 9 1 0) by lia.
  exact (W6_reg0 X j nh H).
Qed.

Lemma WH1_reg15 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (WH1 X)) 15 = N.of_nat 32.
Proof.
  intros. unfold WH1. rewrite (lp_exec_movi_regN_neq _ 9 1 15) by lia.
  exact (W6_reg15 X j nh H).
Qed.

Lemma WH1_regN9 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (WH1 X)) 9 = 1%N.
Proof.
  intros. unfold WH1.
  rewrite (lp_exec_movi_regN_eq _ 9 1)
    by (rewrite (W6_len X j nh H); lia).
  reflexivity.
Qed.

Lemma WH2_pc :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_pc (WH2 X) = 78.
Proof.
  intros. unfold WH2. rewrite lp_exec_st_pc.
  rewrite (WH1_pc X j nh H H0). reflexivity.
Qed.

Lemma WH2_halted :
  forall X j nh, WriteInv X j nh -> lp_halted (WH2 X) = false.
Proof.
  intros. unfold WH2. rewrite lp_exec_st_halted. exact (WH1_halted X j nh H).
Qed.

Lemma WH2_len :
  forall X j nh, WriteInv X j nh -> List.length (lp_reg (WH2 X)) = 16.
Proof. intros. unfold WH2. rewrite lp_exec_reg_length. exact (WH1_len X j nh H). Qed.

Lemma WH2_wf :
  forall X j nh, WriteInv X j nh -> MemP_wf (lp_mem (WH2 X)).
Proof.
  intros. unfold WH2. apply lp_exec_mem_wf.
  rewrite WH1_mem. exact (W3_wf X j nh H).
Qed.

Lemma WH2_mem :
  forall X j nh, WriteInv X j nh ->
    lp_mem (WH2 X) =
    mem_set (lp_mem (W3 X)) 102 (nan_mkwordN 1%N 10).
Proof.
  intros. unfold WH2. rewrite literal_lp_mem_pST, WH1_mem.
  change (mem_set (lp_mem (W3 X))
    (lget_reg (lp_reg (WH1 X)) 0 + 102)
    (nan_mkwordN (lget_regN (lp_reg (WH1 X)) 9) 10) =
    mem_set (lp_mem (W3 X)) 102 (nan_mkwordN 1%N 10)).
  rewrite (WH1_regN9 X j nh H).
  assert (Hzero : lget_reg (lp_reg (WH1 X)) 0 = 0)
    by (unfold lget_reg; rewrite (WH1_reg0 X j nh H); reflexivity).
  rewrite Hzero. replace (0 + 102) with 102 by lia. reflexivity.
Qed.

Lemma WH2_code :
  forall X j nh, WriteInv X j nh -> CodeOKm (lp_mem (WH2 X)).
Proof.
  intros. rewrite (WH2_mem X j nh H).
  apply CodeOKm_mem_set_data; [lia|lia|exact (W3_wf X j nh H)|exact (W3_code X j nh H)].
Qed.

Lemma WH2_reg15 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (WH2 X)) 15 = N.of_nat 32.
Proof. intros. unfold WH2. rewrite lp_exec_st_regN. exact (WH1_reg15 X j nh H). Qed.

Lemma WH3_pc :
  forall X j nh, WriteInv X j nh -> lp_pc (WH3 X) = 32.
Proof.
  intros. unfold WH3. rewrite lp_exec_ret_pc.
  apply (reg15_of_N (WH2 X) 32 (WH2_reg15 X j nh H)).
Qed.

Lemma WH3_halted :
  forall X j nh, WriteInv X j nh -> lp_halted (WH3 X) = false.
Proof.
  intros. unfold WH3. rewrite lp_exec_ret_halted. exact (WH2_halted X j nh H).
Qed.

Lemma WH3_len :
  forall X j nh, WriteInv X j nh -> List.length (lp_reg (WH3 X)) = 16.
Proof. intros. unfold WH3. rewrite lp_exec_reg_length. exact (WH2_len X j nh H). Qed.

Lemma WH3_mem :
  forall X, lp_mem (WH3 X) = lp_mem (WH2 X).
Proof. intros. unfold WH3. apply lp_exec_ret_mem. Qed.

Lemma WH1_step :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_step (W6 X) = WH1 X.
Proof.
  intros X j nh H Hhalt. unfold lp_step, WH1.
  rewrite (W6_pc_halt1 X j nh H Hhalt).
  rewrite (W6_code X j nh H 76 ltac:(lia)). reflexivity.
Qed.

Lemma WH2_step :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_step (WH1 X) = WH2 X.
Proof.
  intros X j nh H Hhalt. unfold lp_step, WH2.
  rewrite (WH1_pc X j nh H Hhalt).
  rewrite (WH1_code X j nh H 77 ltac:(lia)). reflexivity.
Qed.

Lemma WH3_step :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_step (WH2 X) = WH3 X.
Proof.
  intros X j nh H Hhalt. unfold lp_step, WH3.
  rewrite (WH2_pc X j nh H Hhalt).
  rewrite (WH2_code X j nh H 78 ltac:(lia)). reflexivity.
Qed.

Lemma writeback_halt1_three :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run 3 (W6 X) = WH3 X.
Proof.
  intros X j nh H Hhalt.
  rewrite (lp_run_succ 2 (W6 X) (W6_halted X j nh H)).
  rewrite (WH1_step X j nh H Hhalt).
  rewrite (lp_run_succ 1 (WH1 X) (WH1_halted X j nh H)).
  rewrite (WH2_step X j nh H Hhalt).
  rewrite (lp_run_succ 0 (WH2 X) (WH2_halted X j nh H)).
  apply (WH3_step X j nh H Hhalt).
Qed.

Lemma writeback_halt1_run :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run 9 X = WH3 X.
Proof.
  intros X j nh H Hhalt.
  change (lp_run (6 + 3) X = WH3 X).
  rewrite (lp_run_add 6 3 X).
  2: { rewrite (writeback_common_run X j nh H). exact (W6_halted X j nh H). }
  rewrite (writeback_common_run X j nh H).
  apply (writeback_halt1_three X j nh H Hhalt).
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

Print Assumptions writeback_halt0_run.
Print Assumptions writeback_halt1_run.

Lemma A6_regN11_gen :
  forall L, lget_regN (lp_reg (A6 L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros. unfold A6, A5, A4, A3.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 0 11) by lia.
  rewrite (lp_exec_ld_regN_neq _ 9 7 3 11) by lia.
  unfold A2. rewrite lp_exec_st_regN.
  unfold A1. rewrite (lp_exec_ld_regN_neq _ 9 7 2 11) by lia.
  reflexivity.
Qed.

Lemma A6_regN13_gen :
  forall L, lget_regN (lp_reg (A6 L)) 13 = lget_regN (lp_reg L) 13.
Proof.
  intros. unfold A6, A5, A4, A3.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 0 13) by lia.
  rewrite (lp_exec_ld_regN_neq _ 9 7 3 13) by lia.
  unfold A2. rewrite lp_exec_st_regN.
  unfold A1. rewrite (lp_exec_ld_regN_neq _ 9 7 2 13) by lia.
  reflexivity.
Qed.

Lemma DL2_regN11_gen :
  forall L, lget_regN (lp_reg (DL2 L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros. unfold DL2, DL1.
  rewrite lp_exec_jmp_regN.
  rewrite (lp_exec_sub_regN_neq _ 2 2 13 11) by lia.
  apply A6_regN11_gen.
Qed.

Lemma DL2_regN13_gen :
  forall L, lget_regN (lp_reg (DL2 L)) 13 = lget_regN (lp_reg L) 13.
Proof.
  intros. unfold DL2, DL1.
  rewrite lp_exec_jmp_regN.
  rewrite (lp_exec_sub_regN_neq _ 2 2 13 13) by lia.
  apply A6_regN13_gen.
Qed.

Lemma DM_regN11_gen :
  forall L, lget_regN (lp_reg (DM L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros. unfold DM, DR3, DR2, DR1.
  rewrite lp_exec_jmp_regN, lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 2 11) by lia.
  apply A6_regN11_gen.
Qed.

Lemma DM_regN13_gen :
  forall L, lget_regN (lp_reg (DM L)) 13 = lget_regN (lp_reg L) 13.
Proof.
  intros. unfold DM, DR3, DR2, DR1.
  rewrite lp_exec_jmp_regN, lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 2 13) by lia.
  apply A6_regN13_gen.
Qed.

Lemma DR4_regN11_gen :
  forall L, lget_regN (lp_reg (DR4 L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros. unfold DR4.
  rewrite (lp_exec_add_regN_neq _ 2 2 13 11) by lia.
  unfold DR3, DR2, DR1.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 2 11) by lia.
  apply A6_regN11_gen.
Qed.

Lemma DR4_regN13_gen :
  forall L, lget_regN (lp_reg (DR4 L)) 13 = lget_regN (lp_reg L) 13.
Proof.
  intros. unfold DR4.
  rewrite (lp_exec_add_regN_neq _ 2 2 13 13) by lia.
  unfold DR3, DR2, DR1.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_movi_regN_neq _ 10 2 13) by lia.
  apply A6_regN13_gen.
Qed.

Lemma W7_code : forall X j nh, WriteInv X j nh -> CodeOKm (lp_mem (W7 X)).
Proof.
  intros. rewrite (W7_mem X), <- (W6_mem X).
  exact (W6_code X j nh H).
Qed.

Lemma W7_regN11 :
  forall X, lget_regN (lp_reg (W7 X)) 11 = lget_regN (lp_reg X) 11.
Proof.
  intros. unfold W7, W6, W5, W4, W3, W2, W1.
  rewrite lp_exec_ret_regN, lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 5 11) by lia.
  rewrite lp_exec_st_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 4 11) by lia.
  rewrite lp_exec_st_regN.
  reflexivity.
Qed.

Lemma W7_regN13 :
  forall X, lget_regN (lp_reg (W7 X)) 13 = lget_regN (lp_reg X) 13.
Proof.
  intros. unfold W7, W6, W5, W4, W3, W2, W1.
  rewrite lp_exec_ret_regN, lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 5 13) by lia.
  rewrite lp_exec_st_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 4 13) by lia.
  rewrite lp_exec_st_regN.
  reflexivity.
Qed.

Lemma WH3_code : forall X j nh, WriteInv X j nh -> CodeOKm (lp_mem (WH3 X)).
Proof.
  intros. rewrite (WH3_mem X). exact (WH2_code X j nh H).
Qed.

Lemma WH3_regN11 :
  forall X, lget_regN (lp_reg (WH3 X)) 11 = lget_regN (lp_reg X) 11.
Proof.
  intros. unfold WH3, WH2, WH1, W6, W5, W4, W3, W2, W1.
  rewrite lp_exec_ret_regN, lp_exec_st_regN.
  rewrite (lp_exec_movi_regN_neq _ 9 1 11) by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 5 11) by lia.
  rewrite lp_exec_st_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 4 11) by lia.
  rewrite lp_exec_st_regN.
  reflexivity.
Qed.

Lemma WH3_regN13 :
  forall X, lget_regN (lp_reg (WH3 X)) 13 = lget_regN (lp_reg X) 13.
Proof.
  intros. unfold WH3, WH2, WH1, W6, W5, W4, W3, W2, W1.
  rewrite lp_exec_ret_regN, lp_exec_st_regN.
  rewrite (lp_exec_movi_regN_neq _ 9 1 13) by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 5 13) by lia.
  rewrite lp_exec_st_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 4 13) by lia.
  rewrite lp_exec_st_regN.
  reflexivity.
Qed.

Lemma DL2_mem_full :
  forall L j head, ActionInv L j head ->
    lp_mem (DL2 L) =
    mem_set (lp_mem L) (tape_lo + head)
      (nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
Proof.
  intros. rewrite DL2_mem, A6_mem, A5_mem, A4_mem, A3_mem,
    (A2_mem L j head H).
  rewrite (A1_regN9 L j head H). reflexivity.
Qed.

Lemma DM_mem_full :
  forall L j head, ActionInv L j head ->
    lp_mem (DM L) =
    mem_set (lp_mem L) (tape_lo + head)
      (nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
Proof.
  intros. rewrite DM_mem, A6_mem, A5_mem, A4_mem, A3_mem,
    (A2_mem L j head H).
  rewrite (A1_regN9 L j head H). reflexivity.
Qed.

Lemma DR4_mem_full :
  forall L j head, ActionInv L j head ->
    lp_mem (DR4 L) =
    mem_set (lp_mem L) (tape_lo + head)
      (nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
Proof.
  intros. rewrite DR4_mem, A6_mem, A5_mem, A4_mem, A3_mem,
    (A2_mem L j head H).
  rewrite (A1_regN9 L j head H). reflexivity.
Qed.

Lemma W7_mem_full :
  forall X j nh, WriteInv X j nh ->
    lp_mem (W7 X) =
    mem_set
      (mem_set (lp_mem X) 101 (nan_mkwordN (N.of_nat nh) 10))
      100 (nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
Proof.
  intros. rewrite (W7_mem X), (W3_mem X j nh H), (W1_mem X j nh H).
  reflexivity.
Qed.

Lemma WH3_mem_full :
  forall X j nh, WriteInv X j nh ->
    lp_mem (WH3 X) =
    mem_set
      (mem_set
        (mem_set (lp_mem X) 101 (nan_mkwordN (N.of_nat nh) 10))
        100 (nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10))
      102 (nan_mkwordN 1%N 10).
Proof.
  intros. rewrite (WH3_mem X), (WH2_mem X j nh H),
    (W3_mem X j nh H), (W1_mem X j nh H).
  reflexivity.
Qed.

(** ** Safety of the action prelude and writeback

    Mirror the run certificates above at the [lp_run_safe] level.  The
    per-instruction side conditions are the usual 32-bit/register bounds
    and the packed-flag inequality [k <> 3]; no tape value is inspected. *)

Lemma N_ltb_zero_false : forall x : N, N.ltb x 0%N = false.
Proof.
  intro x. apply N.ltb_ge. apply N.le_0_l.
Qed.

Lemma pack_k_lf_false_neq3 : forall b, pack_k b false <> 3.
Proof. intros []; cbn; discriminate. Qed.

Lemma pack_k_eqb_ltb_neq3 :
  forall x y : N, pack_k (N.eqb x y) (N.ltb x y) <> 3.
Proof.
  intros x y.
  destruct (N.eqb x y) eqn:E1; destruct (N.ltb x y) eqn:E2;
    cbn; try discriminate.
  exfalso. apply N.eqb_eq in E1. apply N.ltb_lt in E2.
  rewrite E1 in E2. exact (N.lt_irrefl _ E2).
Qed.

Lemma N_ltb_nat_one_false_local :
  forall n, 1 <= n -> N.ltb (N.of_nat n) 1%N = false.
Proof.
  intros n Hn.
  destruct n as [|m]; [lia|].
  rewrite Nat2N.inj_succ.
  apply N.ltb_ge.
  replace 1%N with (N.succ 0) by reflexivity.
  apply (proj1 (N.succ_le_mono 0 (N.of_nat m))).
  apply N.le_0_l.
Qed.


Lemma lp_run_one_step_eq :
  forall L, lp_halted L = false -> lp_run 1 L = lp_step L.
Proof.
  intros L H. rewrite (lp_run_succ 0 L H). reflexivity.
Qed.

Lemma action_prelude1_safe :
  forall L j head, ActionInv L j head ->
    lp_run_safe 1 L fixture_prog_full.
Proof.
  intros L j head H. eapply lp_run_safe_one_step.
  - apply (AI_halted L j head H).
  - rewrite (AI_pc L j head H).
    rewrite (AI_code L j head H 57 ltac:(lia)). reflexivity.
  - rewrite (AI_pc L j head H). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma A1_safe :
  forall L j head, ActionInv L j head ->
    lp_run_safe 1 (A1 L) fixture_prog_full.
Proof.
  intros L j head H. eapply lp_run_safe_one_step.
  - apply (A1_halted L j head H).
  - rewrite (A1_pc L j head H).
    rewrite (A1_code L j head H 58 ltac:(lia)). reflexivity.
  - rewrite (A1_pc L j head H). reflexivity.
  - apply LPInstrSide_st; [lia|lia|].
    rewrite (reg3_of_N (A1 L) head (A1_regN3 L j head H)).
    pose proof (AI_head L j head H). unfold tape_lo. lia.
Qed.

Lemma A2_safe :
  forall L j head, ActionInv L j head ->
    lp_run_safe 1 (A2 L) fixture_prog_full.
Proof.
  intros L j head H. eapply lp_run_safe_one_step.
  - apply (A2_halted L j head H).
  - rewrite (A2_pc L j head H).
    rewrite (A2_code L j head H 59 ltac:(lia)). reflexivity.
  - rewrite (A2_pc L j head H). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma A3_safe :
  forall L j head, ActionInv L j head ->
    lp_run_safe 1 (A3 L) fixture_prog_full.
Proof.
  intros L j head H. eapply lp_run_safe_one_step.
  - apply (A3_halted L j head H).
  - rewrite (A3_pc L j head H).
    rewrite (A3_code L j head H 60 ltac:(lia)). reflexivity.
  - rewrite (A3_pc L j head H). reflexivity.
  - apply LPInstrSide_movi; [lia|lia|].
    apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma A4_safe :
  forall L j head, ActionInv L j head ->
    lp_run_safe 1 (A4 L) fixture_prog_full.
Proof.
  intros L j head H. eapply lp_run_safe_one_step.
  - apply (A4_halted L j head H).
  - rewrite (A4_pc L j head H).
    rewrite (A4_code L j head H 61 ltac:(lia)). reflexivity.
  - rewrite (A4_pc L j head H). reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma A5_safe :
  forall L j head, ActionInv L j head ->
    lp_run_safe 1 (A5 L) fixture_prog_full.
Proof.
  intros L j head H. eapply lp_run_safe_one_step.
  - apply (A5_halted L j head H).
  - rewrite (A5_pc L j head H).
    rewrite (A5_code L j head H 62 ltac:(lia)). reflexivity.
  - rewrite (A5_pc L j head H). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (A5_k L j head H), N_ltb_zero_false.
    apply pack_k_lf_false_neq3.
Qed.

Lemma action_prelude_safe :
  forall L j head, ActionInv L j head ->
    lp_run_safe 6 L fixture_prog_full.
Proof.
  intros L j head H.
  change (lp_run_safe (1 + 5) L fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 5).
  - apply (action_prelude1_safe L j head H).
  - rewrite (lp_run_one_step_eq L (AI_halted L j head H)).
    rewrite (A1_step L j head H).
    change (lp_run_safe (1 + 4) (A1 L) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 4).
    + apply (A1_safe L j head H).
    + rewrite (lp_run_one_step_eq (A1 L) (A1_halted L j head H)).
      rewrite (A2_step L j head H).
      change (lp_run_safe (1 + 3) (A2 L) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 3).
      * apply (A2_safe L j head H).
      * rewrite (lp_run_one_step_eq (A2 L) (A2_halted L j head H)).
        rewrite (A3_step L j head H).
        change (lp_run_safe (1 + 2) (A3 L) fixture_prog_full).
        eapply lp_run_safe_append with (a := 1) (b := 2).
        -- apply (A3_safe L j head H).
        -- rewrite (lp_run_one_step_eq (A3 L) (A3_halted L j head H)).
           rewrite (A4_step L j head H).
           change (lp_run_safe (1 + 1) (A4 L) fixture_prog_full).
           eapply lp_run_safe_append with (a := 1) (b := 1).
           ++ apply (A4_safe L j head H).
           ++ rewrite (lp_run_one_step_eq (A4 L) (A4_halted L j head H)).
              rewrite (A5_step L j head H). exact (A5_safe L j head H).
Qed.

(** ** Move branches *)

Lemma DL1_safe :
  forall L j head, ActionInv L j head -> 0 < head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_run_safe 1 (DL1 L) fixture_prog_full.
Proof.
  intros L j head H Hpos Hmove. eapply lp_run_safe_one_step.
  - apply (DL1_halted L j head H).
  - rewrite (DL1_pc L j head H Hmove).
    rewrite (DL1_code L j head H 68 ltac:(lia)). reflexivity.
  - rewrite (DL1_pc L j head H Hmove). reflexivity.
  - apply LPInstrSide_jmp.
    unfold DL1. rewrite lp_exec_sub_k.
    rewrite (A6_regN2 L j head H), (A6_regN13 L j head H).
    assert (Hhead1 : 1 <= head) by lia.
    rewrite (N_ltb_nat_one_false_local head Hhead1).
    apply pack_k_lf_false_neq3.
Qed.

Lemma DL2_safe :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_run_safe 1 (DL2 L) fixture_prog_full.
Proof.
  intros L j head H Hmove. eapply lp_run_safe_one_step.
  - apply (DL2_halted L j head H).
  - rewrite (DL2_pc L j head H Hmove).
    rewrite (DL2_code L j head H 70 ltac:(lia)). reflexivity.
  - rewrite (DL2_pc L j head H Hmove). reflexivity.
  - apply LPInstrSide_st; [lia|lia|].
    unfold lget_reg.
    rewrite (DL2_regN0_gen L), (AI_reg0 L j head H). cbn. lia.
Qed.

Lemma A6_safe_move0 :
  forall L j head, ActionInv L j head -> 0 < head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_run_safe 1 (A6 L) fixture_prog_full.
Proof.
  intros L j head H Hpos Hmove. eapply lp_run_safe_one_step.
  - apply (A6_halted L j head H).
  - rewrite (A6_pc_move0 L j head H Hmove).
    rewrite (A6_code L j head H 67 ltac:(lia)). reflexivity.
  - rewrite (A6_pc_move0 L j head H Hmove). reflexivity.
  - apply LPInstrSide_sub_local; [lia|lia|lia|lia|].
    rewrite (A6_regN13 L j head H), (A6_regN2 L j head H).
    rewrite Nat2N.id. cbn. lia.
Qed.

Lemma A6_safe_move_ne0 :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safe 1 (A6 L) fixture_prog_full.
Proof.
  intros L j head H Hmove. eapply lp_run_safe_one_step.
  - apply (A6_halted L j head H).
  - rewrite (A6_pc_move_ne0 L j head H Hmove).
    rewrite (A6_code L j head H 63 ltac:(lia)). reflexivity.
  - rewrite (A6_pc_move_ne0 L j head H Hmove). reflexivity.
  - apply LPInstrSide_movi; [lia|lia|].
    apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma action_move0_safe :
  forall L j head, ActionInv L j head -> 0 < head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_run_safe 2 (A6 L) fixture_prog_full.
Proof.
  intros L j head H Hpos Hmove.
  change (lp_run_safe (1 + 1) (A6 L) fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 1).
  - apply (A6_safe_move0 L j head H Hpos Hmove).
  - rewrite (lp_run_one_step_eq (A6 L) (A6_halted L j head H)).
    rewrite (DL1_step L j head H Hmove).
    apply (DL1_safe L j head H Hpos Hmove).
Qed.

Lemma DR2_k_move1 :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_k (DR2 L) = 1.
Proof.
  intros L j head H Hmove.
  rewrite (DR2_k L j head H), Hmove. vm_compute. reflexivity.
Qed.

Lemma DR2_k_move2 :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_k (DR2 L) = 2.
Proof.
  intros L j head H Hmove.
  rewrite (DR2_k L j head H), Hmove. vm_compute. reflexivity.
Qed.

Lemma DR1_safe :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safe 1 (DR1 L) fixture_prog_full.
Proof.
  intros L j head H Hmove. eapply lp_run_safe_one_step.
  - apply (DR1_halted L j head H).
  - rewrite (DR1_pc L j head H Hmove).
    rewrite (DR1_code L j head H 64 ltac:(lia)). reflexivity.
  - rewrite (DR1_pc L j head H Hmove). reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma DR2_safe :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safe 1 (DR2 L) fixture_prog_full.
Proof.
  intros L j head H Hmove. eapply lp_run_safe_one_step.
  - apply (DR2_halted L j head H).
  - rewrite (DR2_pc L j head H Hmove).
    rewrite (DR2_code L j head H 65 ltac:(lia)). reflexivity.
  - rewrite (DR2_pc L j head H Hmove). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (DR2_k L j head H). apply pack_k_eqb_ltb_neq3.
Qed.

Lemma DR3_safe_move1 :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_run_safe 1 (DR3 L) fixture_prog_full.
Proof.
  intros L j head H Hmove. eapply lp_run_safe_one_step.
  - apply (DR3_halted L j head H).
  - rewrite (DR3_pc_move1 L j head H Hmove).
    rewrite (DR3_code L j head H 66 ltac:(lia)). reflexivity.
  - rewrite (DR3_pc_move1 L j head H Hmove). reflexivity.
  - apply LPInstrSide_jmp.
    unfold DR3. rewrite lp_exec_jmp_k.
    rewrite (DR2_k_move1 L j head H Hmove). discriminate.
Qed.

Lemma DR3_safe_move2 :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_run_safe 1 (DR3 L) fixture_prog_full.
Proof.
  intros L j head H Hmove. eapply lp_run_safe_one_step.
  - apply (DR3_halted L j head H).
  - rewrite (DR3_pc_move2 L j head H Hmove).
    rewrite (DR3_code L j head H 69 ltac:(lia)). reflexivity.
  - rewrite (DR3_pc_move2 L j head H Hmove). reflexivity.
  - apply LPInstrSide_add_local; [lia|lia|lia|lia|].
    rewrite (DR3_regN2 L j head H), (DR3_regN13 L j head H).
    change (N.to_nat (N.of_nat head) + 1 < 2 ^ 32).
    rewrite Nat2N.id.
    apply head_succ_lt_two32. apply (AI_head L j head H).
Qed.

Lemma DM_safe :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_run_safe 1 (DM L) fixture_prog_full.
Proof.
  intros L j head H Hmove. eapply lp_run_safe_one_step.
  - apply (DM_halted L j head H).
  - rewrite (DM_pc L j head H Hmove).
    rewrite (DM_code L j head H 70 ltac:(lia)). reflexivity.
  - rewrite (DM_pc L j head H Hmove). reflexivity.
  - apply LPInstrSide_st; [lia|lia|].
    unfold lget_reg.
    rewrite (DM_regN0_gen L), (AI_reg0 L j head H). cbn. lia.
Qed.

Lemma DR4_safe :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_run_safe 1 (DR4 L) fixture_prog_full.
Proof.
  intros L j head H Hmove. eapply lp_run_safe_one_step.
  - apply (DR4_halted L j head H).
  - rewrite (DR4_pc L j head H Hmove).
    rewrite (DR4_code L j head H 70 ltac:(lia)). reflexivity.
  - rewrite (DR4_pc L j head H Hmove). reflexivity.
  - apply LPInstrSide_st; [lia|lia|].
    unfold lget_reg.
    rewrite (DR4_regN0_gen L), (AI_reg0 L j head H). cbn. lia.
Qed.

Lemma action_move1_safe :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_run_safe 4 (A6 L) fixture_prog_full.
Proof.
  intros L j head H Hmove.
  assert (Hne : nth 3 (nth j fixture_table []) 0 <> 0) by lia.
  change (lp_run_safe (1 + 3) (A6 L) fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 3).
  - apply (A6_safe_move_ne0 L j head H Hne).
  - rewrite (lp_run_one_step_eq (A6 L) (A6_halted L j head H)).
    rewrite (DR1_step L j head H Hne).
    change (lp_run_safe (1 + 2) (DR1 L) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 2).
    + apply (DR1_safe L j head H Hne).
    + rewrite (lp_run_one_step_eq (DR1 L) (DR1_halted L j head H)).
      rewrite (DR2_step L j head H Hne).
      change (lp_run_safe (1 + 1) (DR2 L) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 1).
      * apply (DR2_safe L j head H Hne).
      * rewrite (lp_run_one_step_eq (DR2 L) (DR2_halted L j head H)).
        rewrite (DR3_step L j head H Hne).
        apply (DR3_safe_move1 L j head H Hmove).
Qed.

Lemma action_move2_safe :
  forall L j head, ActionInv L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_run_safe 4 (A6 L) fixture_prog_full.
Proof.
  intros L j head H Hmove.
  assert (Hne : nth 3 (nth j fixture_table []) 0 <> 0) by lia.
  change (lp_run_safe (1 + 3) (A6 L) fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 3).
  - apply (A6_safe_move_ne0 L j head H Hne).
  - rewrite (lp_run_one_step_eq (A6 L) (A6_halted L j head H)).
    rewrite (DR1_step L j head H Hne).
    change (lp_run_safe (1 + 2) (DR1 L) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 2).
    + apply (DR1_safe L j head H Hne).
    + rewrite (lp_run_one_step_eq (DR1 L) (DR1_halted L j head H)).
      rewrite (DR2_step L j head H Hne).
      change (lp_run_safe (1 + 1) (DR2 L) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 1).
      * apply (DR2_safe L j head H Hne).
      * rewrite (lp_run_one_step_eq (DR2 L) (DR2_halted L j head H)).
        rewrite (DR3_step L j head H Hne).
        apply (DR3_safe_move2 L j head H Hmove).
Qed.

(** ** Writeback *)

Lemma W1_safe :
  forall X j nh, WriteInv X j nh ->
    lp_run_safe 1 X fixture_prog_full.
Proof.
  intros X j nh H. eapply lp_run_safe_one_step.
  - apply (wi_halted X j nh H).
  - rewrite (wi_pc X j nh H).
    rewrite (wi_code X j nh H 70 ltac:(lia)). reflexivity.
  - rewrite (wi_pc X j nh H). reflexivity.
  - apply LPInstrSide_st; [lia|lia|].
    unfold lget_reg. rewrite (wi_reg0 X j nh H). cbn. lia.
Qed.

Lemma W2_safe :
  forall X j nh, WriteInv X j nh ->
    lp_run_safe 1 (W1 X) fixture_prog_full.
Proof.
  intros X j nh H. eapply lp_run_safe_one_step.
  - apply (W1_halted X j nh H).
  - rewrite (W1_pc X j nh H).
    rewrite (W1_code X j nh H 71 ltac:(lia)). reflexivity.
  - rewrite (W1_pc X j nh H). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma W3_safe :
  forall X j nh, WriteInv X j nh ->
    lp_run_safe 1 (W2 X) fixture_prog_full.
Proof.
  intros X j nh H. eapply lp_run_safe_one_step.
  - apply (W2_halted X j nh H).
  - rewrite (W2_pc X j nh H).
    rewrite (W2_code X j nh H 72 ltac:(lia)). reflexivity.
  - rewrite (W2_pc X j nh H). reflexivity.
  - apply LPInstrSide_st; [lia|lia|].
    unfold lget_reg. rewrite (W2_reg0 X j nh H). cbn. lia.
Qed.

Lemma W4_safe :
  forall X j nh, WriteInv X j nh ->
    lp_run_safe 1 (W3 X) fixture_prog_full.
Proof.
  intros X j nh H. eapply lp_run_safe_one_step.
  - apply (W3_halted X j nh H).
  - rewrite (W3_pc X j nh H).
    rewrite (W3_code X j nh H 73 ltac:(lia)). reflexivity.
  - rewrite (W3_pc X j nh H). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma W5_safe :
  forall X j nh, WriteInv X j nh ->
    lp_run_safe 1 (W4 X) fixture_prog_full.
Proof.
  intros X j nh H. eapply lp_run_safe_one_step.
  - apply (W4_halted X j nh H).
  - rewrite (W4_pc X j nh H).
    rewrite (W4_code X j nh H 74 ltac:(lia)). reflexivity.
  - rewrite (W4_pc X j nh H). reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma W5_jmp_safe :
  forall X j nh, WriteInv X j nh ->
    lp_run_safe 1 (W5 X) fixture_prog_full.
Proof.
  intros X j nh H. eapply lp_run_safe_one_step.
  - apply (W5_halted X j nh H).
  - rewrite (W5_pc X j nh H).
    rewrite (W5_code X j nh H 75 ltac:(lia)). reflexivity.
  - rewrite (W5_pc X j nh H). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (W5_k X j nh H), N_ltb_zero_false.
    apply pack_k_lf_false_neq3.
Qed.

Lemma writeback_common_safe :
  forall X j nh, WriteInv X j nh ->
    lp_run_safe 6 X fixture_prog_full.
Proof.
  intros X j nh H.
  change (lp_run_safe (1 + 5) X fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 5).
  - apply (W1_safe X j nh H).
  - rewrite (lp_run_one_step_eq X (wi_halted X j nh H)).
    rewrite (W1_step X j nh H).
    change (lp_run_safe (1 + 4) (W1 X) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 4).
    + apply (W2_safe X j nh H).
    + rewrite (lp_run_one_step_eq (W1 X) (W1_halted X j nh H)).
      rewrite (W2_step X j nh H).
      change (lp_run_safe (1 + 3) (W2 X) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 3).
      * apply (W3_safe X j nh H).
      * rewrite (lp_run_one_step_eq (W2 X) (W2_halted X j nh H)).
        rewrite (W3_step X j nh H).
        change (lp_run_safe (1 + 2) (W3 X) fixture_prog_full).
        eapply lp_run_safe_append with (a := 1) (b := 2).
        -- apply (W4_safe X j nh H).
        -- rewrite (lp_run_one_step_eq (W3 X) (W3_halted X j nh H)).
           rewrite (W4_step X j nh H).
           change (lp_run_safe (1 + 1) (W4 X) fixture_prog_full).
           eapply lp_run_safe_append with (a := 1) (b := 1).
           ++ apply (W5_safe X j nh H).
           ++ rewrite (lp_run_one_step_eq (W4 X) (W4_halted X j nh H)).
              rewrite (W5_step X j nh H). exact (W5_jmp_safe X j nh H).
Qed.

Lemma W6_safe_halt0 :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run_safe 1 (W6 X) fixture_prog_full.
Proof.
  intros X j nh H Hhalt. eapply lp_run_safe_one_step.
  - apply (W6_halted X j nh H).
  - rewrite (W6_pc_halt0 X j nh H Hhalt).
    rewrite (W6_code X j nh H 78 ltac:(lia)). reflexivity.
  - rewrite (W6_pc_halt0 X j nh H Hhalt). reflexivity.
  - change True. exact I.
Qed.

Lemma WH1_safe :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safe 1 (W6 X) fixture_prog_full.
Proof.
  intros X j nh H Hhalt. eapply lp_run_safe_one_step.
  - apply (W6_halted X j nh H).
  - rewrite (W6_pc_halt1 X j nh H Hhalt).
    rewrite (W6_code X j nh H 76 ltac:(lia)). reflexivity.
  - rewrite (W6_pc_halt1 X j nh H Hhalt). reflexivity.
  - apply LPInstrSide_movi; [lia|lia|].
    apply Nat.lt_trans with 256; [lia|exact two32_gt_256].
Qed.

Lemma WH2_safe :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safe 1 (WH1 X) fixture_prog_full.
Proof.
  intros X j nh H Hhalt. eapply lp_run_safe_one_step.
  - apply (WH1_halted X j nh H).
  - rewrite (WH1_pc X j nh H Hhalt).
    rewrite (WH1_code X j nh H 77 ltac:(lia)). reflexivity.
  - rewrite (WH1_pc X j nh H Hhalt). reflexivity.
  - apply LPInstrSide_st; [lia|lia|].
    unfold lget_reg. rewrite (WH1_reg0 X j nh H). cbn. lia.
Qed.

Lemma WH3_safe :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safe 1 (WH2 X) fixture_prog_full.
Proof.
  intros X j nh H Hhalt. eapply lp_run_safe_one_step.
  - apply (WH2_halted X j nh H).
  - rewrite (WH2_pc X j nh H Hhalt).
    rewrite (WH2_code X j nh H 78 ltac:(lia)). reflexivity.
  - rewrite (WH2_pc X j nh H Hhalt). reflexivity.
  - change True. exact I.
Qed.

Lemma writeback_halt0_safe :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run_safe 7 X fixture_prog_full.
Proof.
  intros X j nh H Hhalt.
  change (lp_run_safe (6 + 1) X fixture_prog_full).
  eapply lp_run_safe_append with (a := 6) (b := 1).
  - apply (writeback_common_safe X j nh H).
  - rewrite (writeback_common_run X j nh H).
    apply (W6_safe_halt0 X j nh H Hhalt).
Qed.

Lemma writeback_halt1_safe :
  forall X j nh, WriteInv X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safe 9 X fixture_prog_full.
Proof.
  intros X j nh H Hhalt.
  change (lp_run_safe (6 + 3) X fixture_prog_full).
  eapply lp_run_safe_append with (a := 6) (b := 3).
  - apply (writeback_common_safe X j nh H).
  - rewrite (writeback_common_run X j nh H).
    change (lp_run_safe (1 + 2) (W6 X) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 2).
    + apply (WH1_safe X j nh H Hhalt).
    + rewrite (lp_run_one_step_eq (W6 X) (W6_halted X j nh H)).
      rewrite (WH1_step X j nh H Hhalt).
      change (lp_run_safe (1 + 1) (WH1 X) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 1).
      * apply (WH2_safe X j nh H Hhalt).
      * rewrite (lp_run_one_step_eq (WH1 X) (WH1_halted X j nh H)).
        rewrite (WH2_step X j nh H Hhalt).
        apply (WH3_safe X j nh H Hhalt).
Qed.

Print Assumptions action_prelude_safe.
Print Assumptions action_move0_safe.
Print Assumptions action_move1_safe.
Print Assumptions action_move2_safe.
Print Assumptions writeback_halt0_safe.
Print Assumptions writeback_halt1_safe.

(** ** N-parameterized code and table invariants

    The code and table blocks live below [tape_lo], so their reads are
    the same in every tape size.  These are the invariant forms
    preserved by the N memory moves of the executor. *)

Definition CodeOKmN (tn : nat) (m : MemP) : Prop :=
  forall pc, pc < 99 ->
    decode_word_p (mem_getN tn m pc) = nth_error fixture_prog_full pc.

Definition TableRowInvN (tn : nat) (m : MemP) (j : nat) : Prop :=
  forall f, f < 8 ->
    word_payload (mem_getN tn m (fixture_table_base + 8 * j + f)) =
    N.of_nat (nth f (nth j fixture_table []) 0).

Lemma CodeOKmN_iff :
  forall tn m, CodeOKmN tn m <-> CodeOKm m.
Proof.
  intros tn m. unfold CodeOKmN, CodeOKm. split; intros H pc Hpc.
  - rewrite <- (mem_getN_below tn m pc ltac:(unfold tape_lo; lia)).
    apply H. exact Hpc.
  - rewrite (mem_getN_below tn m pc ltac:(unfold tape_lo; lia)).
    apply H. exact Hpc.
Qed.

Lemma TableRowInvN_iff :
  forall tn m j, j < 184 -> TableRowInvN tn m j <-> TableRowInv m j.
Proof.
  intros tn m j Hj. unfold TableRowInvN, TableRowInv. split;
    intros H f Hf.
  - rewrite <- (mem_getN_below tn m (fixture_table_base + 8 * j + f)
      ltac:(unfold fixture_table_base, tape_lo; lia)).
    apply H. exact Hf.
  - rewrite (mem_getN_below tn m (fixture_table_base + 8 * j + f)
      ltac:(unfold fixture_table_base, tape_lo; lia)).
    apply H. exact Hf.
Qed.

Lemma CodeOKmN_mem_setN_tape :
  forall tn m head v,
    MemP_wfN tn m -> head < tn -> CodeOKmN tn m ->
    CodeOKmN tn (mem_setN tn m (tape_lo + head) v).
Proof.
  intros tn m head v Hwf Hhead Hcode pc Hpc.
  rewrite (mem_getN_mem_setN_neq_all tn m (tape_lo + head) v pc Hwf
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia)
    ltac:(intro H; unfold tape_lo in *; lia)).
  apply Hcode. exact Hpc.
Qed.

Lemma TableRowInvN_mem_setN_tape :
  forall tn m j head v,
    MemP_wfN tn m -> j < 184 -> head < tn -> TableRowInvN tn m j ->
    TableRowInvN tn (mem_setN tn m (tape_lo + head) v) j.
Proof.
  intros tn m j head v Hwf Hj Hhead Htable f Hf.
  rewrite (mem_getN_mem_setN_neq_all tn m (tape_lo + head) v
    (fixture_table_base + 8 * j + f) Hwf
    ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia)
    ltac:(intro H; unfold fixture_table_base, tape_lo in *; lia)).
  apply Htable. exact Hf.
Qed.

Lemma CodeOKmN_mem_setN_data :
  forall tn m a v,
    99 <= a -> a < image_len_of tn -> MemP_wfN tn m -> CodeOKmN tn m ->
    CodeOKmN tn (mem_setN tn m a v).
Proof.
  intros tn m a v Hlo Hhi Hwf Hcode pc Hpc.
  rewrite (mem_getN_mem_setN_neq_all tn m a v pc Hwf Hhi
    ltac:(intro H; lia)).
  apply Hcode. exact Hpc.
Qed.

Lemma TableRowInvN_mem_setN_low :
  forall tn m j a v,
    a < fixture_table_base -> j < 184 -> MemP_wfN tn m ->
    TableRowInvN tn m j -> TableRowInvN tn (mem_setN tn m a v) j.
Proof.
  intros tn m j a v Ha Hj Hwf Htable f Hf.
  assert (Ha_img : a < image_len_of tn).
  { unfold fixture_table_base, image_len_of, str_lo_of, tape_hi_of,
      tape_lo in *. lia. }
  rewrite (mem_getN_mem_setN_neq_all tn m a v
    (fixture_table_base + 8 * j + f) Hwf Ha_img ltac:(intro H; lia)).
  apply Htable. exact Hf.
Qed.

Print Assumptions CodeOKmN_iff.
Print Assumptions TableRowInvN_iff.
Print Assumptions CodeOKmN_mem_setN_tape.
Print Assumptions TableRowInvN_mem_setN_tape.
Print Assumptions CodeOKmN_mem_setN_data.
Print Assumptions TableRowInvN_mem_setN_low.
