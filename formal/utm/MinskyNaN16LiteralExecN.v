(** * Tape-size-parameterized executor

    [lp_execN tn] mirrors [lp_exec] with the two memory-touching sites
    (the [pLD] read and the [pST] write) over [mem_getN tn]/[mem_setN tn].
    Every other instruction branch is the one of [lp_exec], so the
    projections below are the [N] copies of the base executor lemmas
    needed by the invariant tower. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts.

Definition lp_execN (tn : nat) (L : LPState) (ins : InstrP) : LPState :=
  match ins with
  | pMOVI d imm =>
      {| lp_pc := S (lp_pc L);
         lp_reg := lset_word (lp_reg L) d (N.of_nat imm);
         lp_mem := lp_mem L; lp_k := lp_k L;
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pLD d a imm =>
      {| lp_pc := S (lp_pc L);
         lp_reg := lset_word (lp_reg L) d
                     (word_payload
                        (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) a + imm)));
         lp_mem := lp_mem L; lp_k := lp_k L;
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pST d a imm =>
      {| lp_pc := S (lp_pc L); lp_reg := lp_reg L;
         lp_mem := mem_setN tn (lp_mem L) (lget_reg (lp_reg L) a + imm)
                     (nan_mkwordN (lget_regN (lp_reg L) d) 10);
         lp_k := lp_k L; lp_halted := lp_halted L; lp_out := lp_out L |}
  | pCMP a b =>
      {| lp_pc := S (lp_pc L); lp_reg := lp_reg L; lp_mem := lp_mem L;
         lp_k := pack_k
                   (N.eqb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))
                   (N.ltb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b));
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pJMP p target =>
      {| lp_pc := if pred_passes (pred_nat p) (lp_k L)
                  then target else S (lp_pc L);
         lp_reg := lp_reg L; lp_mem := lp_mem L; lp_k := lp_k L;
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pSHL d a imm =>
      let v := shl32N (lget_regN (lp_reg L) a) (imm mod 32) in
      {| lp_pc := S (lp_pc L);
         lp_reg := lset_word (lp_reg L) d v;
         lp_mem := lp_mem L;
         lp_k := pack_k (N.eqb v 0%N) false;
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pSHR d a imm =>
      let v := shr32N (lget_regN (lp_reg L) a) (imm mod 32) in
      {| lp_pc := S (lp_pc L);
         lp_reg := lset_word (lp_reg L) d v;
         lp_mem := lp_mem L;
         lp_k := pack_k (N.eqb v 0%N) false;
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pADD d a b =>
      let s := N.add (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b) in
      let v := mod32N s in
      {| lp_pc := S (lp_pc L);
         lp_reg := lset_word (lp_reg L) d v;
         lp_mem := lp_mem L;
         lp_k := pack_k (N.eqb v 0%N) (N.leb two32 s);
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pSUB d a b =>
      let v := sub32N (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b) in
      {| lp_pc := S (lp_pc L);
         lp_reg := lset_word (lp_reg L) d v;
         lp_mem := lp_mem L;
         lp_k := pack_k (N.eqb v 0%N)
                   (N.ltb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b));
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pBOOL tbl d a b =>
      let res := bool_resN tbl (lget_regN (lp_reg L) a)
                               (lget_regN (lp_reg L) b) in
      {| lp_pc := S (lp_pc L);
         lp_reg := lset_word (lp_reg L) d res;
         lp_mem := lp_mem L;
         lp_k := pack_k (N.eqb res 0%N) false;
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pPUTC d =>
      {| lp_pc := S (lp_pc L); lp_reg := lp_reg L; lp_mem := lp_mem L;
         lp_k := lp_k L; lp_halted := lp_halted L;
         lp_out := append (lp_out L)
                     (String (Ascii.ascii_of_nat
                                (N.to_nat (N.land (lget_regN (lp_reg L) d) 255%N)))
                             EmptyString) |}
  | pCALL target =>
      {| lp_pc := target;
         lp_reg := lset_word (lp_reg L) 15 (N.of_nat (S (lp_pc L)));
         lp_mem := lp_mem L; lp_k := lp_k L;
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pRET =>
      {| lp_pc := lget_reg (lp_reg L) 15; lp_reg := lp_reg L;
         lp_mem := lp_mem L; lp_k := lp_k L;
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pRETP p =>
      {| lp_pc := if pred_passes (pred_nat p) (lp_k L)
                  then lget_reg (lp_reg L) 15 else S (lp_pc L);
         lp_reg := lp_reg L; lp_mem := lp_mem L; lp_k := lp_k L;
         lp_halted := lp_halted L; lp_out := lp_out L |}
  | pHALT =>
      {| lp_pc := lp_pc L; lp_reg := lp_reg L; lp_mem := lp_mem L;
         lp_k := lp_k L; lp_halted := true; lp_out := lp_out L |}
  end.

Definition lp_stepN (tn : nat) (L : LPState) : LPState :=
  match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
  | Some ins => lp_execN tn L ins
  | None => L
  end.

(** ** Register-file and frame projections *)

Lemma lp_execN_reg_length :
  forall tn L ins,
    List.length (lp_reg (lp_execN tn L ins)) = List.length (lp_reg L).
Proof.
  intros tn L ins. destruct ins; cbn; try reflexivity;
    apply lset_word_length.
Qed.

Lemma lp_execN_ld_pc :
  forall tn L d a imm, lp_pc (lp_execN tn L (pLD d a imm)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_execN_st_pc :
  forall tn L d a imm, lp_pc (lp_execN tn L (pST d a imm)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_execN_movi_pc :
  forall tn L d imm, lp_pc (lp_execN tn L (pMOVI d imm)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_execN_cmp_pc :
  forall tn L a b, lp_pc (lp_execN tn L (pCMP a b)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_execN_jmp_pc :
  forall tn L p t,
    lp_pc (lp_execN tn L (pJMP p t)) =
    (if pred_passes (pred_nat p) (lp_k L) then t else S (lp_pc L)).
Proof. reflexivity. Qed.

Lemma lp_execN_add_pc :
  forall tn L d a b, lp_pc (lp_execN tn L (pADD d a b)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_execN_ld_halted :
  forall tn L d a imm, lp_halted (lp_execN tn L (pLD d a imm)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_st_halted :
  forall tn L d a imm, lp_halted (lp_execN tn L (pST d a imm)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_movi_halted :
  forall tn L d imm, lp_halted (lp_execN tn L (pMOVI d imm)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_cmp_halted :
  forall tn L a b, lp_halted (lp_execN tn L (pCMP a b)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_jmp_halted :
  forall tn L p t, lp_halted (lp_execN tn L (pJMP p t)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_add_halted :
  forall tn L d a b, lp_halted (lp_execN tn L (pADD d a b)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_cmp_k :
  forall tn L a b,
    lp_k (lp_execN tn L (pCMP a b)) =
    pack_k
      (N.eqb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))
      (N.ltb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b)).
Proof. reflexivity. Qed.

Lemma lp_execN_jmp_k :
  forall tn L p t, lp_k (lp_execN tn L (pJMP p t)) = lp_k L.
Proof. reflexivity. Qed.

Lemma lp_execN_add_mem :
  forall tn L d a b, lp_mem (lp_execN tn L (pADD d a b)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_execN_cmp_regN :
  forall tn L a b i,
    lget_regN (lp_reg (lp_execN tn L (pCMP a b))) i = lget_regN (lp_reg L) i.
Proof. reflexivity. Qed.

Lemma lp_execN_jmp_regN :
  forall tn L p t i,
    lget_regN (lp_reg (lp_execN tn L (pJMP p t))) i = lget_regN (lp_reg L) i.
Proof. reflexivity. Qed.

(** ** Memory-touching projections *)

Lemma lp_execN_ld_regN_eq :
  forall tn L d a imm, d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_execN tn L (pLD d a imm))) d =
    word_payload
      (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) a + imm)).
Proof.
  intros tn L d a imm Hlen.
  change (lget_regN
    (lset_word (lp_reg L) d
      (word_payload
         (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) a + imm)))) d =
    word_payload
      (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) a + imm))).
  rewrite (lget_regN_lset_word_eq _ d _) by exact Hlen.
  reflexivity.
Qed.

Lemma lp_execN_ld_regN_neq :
  forall tn L d a imm i, i <> d ->
    lget_regN (lp_reg (lp_execN tn L (pLD d a imm))) i =
    lget_regN (lp_reg L) i.
Proof.
  intros tn L d a imm i Hneq.
  change (lget_regN (lset_word (lp_reg L) d
    (word_payload (mem_getN tn (lp_mem L)
      (lget_reg (lp_reg L) a + imm)))) i = lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq _ d _ i) by exact Hneq.
  reflexivity.
Qed.

Lemma lp_execN_movi_regN_eq :
  forall tn L d imm, d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_execN tn L (pMOVI d imm))) d = N.of_nat imm.
Proof.
  intros tn L d imm Hlen.
  change (lget_regN (lset_word (lp_reg L) d (N.of_nat imm)) d =
          N.of_nat imm).
  rewrite (lget_regN_lset_word_eq _ d _) by exact Hlen.
  reflexivity.
Qed.

Lemma lp_execN_movi_regN_neq :
  forall tn L d imm i, i <> d ->
    lget_regN (lp_reg (lp_execN tn L (pMOVI d imm))) i =
    lget_regN (lp_reg L) i.
Proof.
  intros tn L d imm i Hneq.
  change (lget_regN (lset_word (lp_reg L) d (N.of_nat imm)) i =
          lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq _ d _ i) by exact Hneq.
  reflexivity.
Qed.

Lemma lp_execN_add_regN_eq :
  forall tn L d a b, d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_execN tn L (pADD d a b))) d =
    mod32N (N.add (lget_regN (lp_reg L) a)
                  (lget_regN (lp_reg L) b)).
Proof.
  intros tn L d a b Hlen.
  change (lget_regN (lset_word (lp_reg L) d
    (mod32N (N.add (lget_regN (lp_reg L) a)
                   (lget_regN (lp_reg L) b)))) d =
    mod32N (N.add (lget_regN (lp_reg L) a)
                  (lget_regN (lp_reg L) b))).
  rewrite (lget_regN_lset_word_eq _ d _) by exact Hlen.
  reflexivity.
Qed.

Lemma lp_execN_add_regN_neq :
  forall tn L d a b i, i <> d ->
    lget_regN (lp_reg (lp_execN tn L (pADD d a b))) i =
    lget_regN (lp_reg L) i.
Proof.
  intros tn L d a b i Hneq.
  change (lget_regN (lset_word (lp_reg L) d
    (mod32N (N.add (lget_regN (lp_reg L) a)
                    (lget_regN (lp_reg L) b)))) i = lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq _ d _ i) by exact Hneq.
  reflexivity.
Qed.

Lemma lp_execN_st_regN :
  forall tn L d a imm i,
    lget_regN (lp_reg (lp_execN tn L (pST d a imm))) i =
    lget_regN (lp_reg L) i.
Proof. reflexivity. Qed.

Lemma lp_execN_st_mem :
  forall tn L d a imm,
    lp_mem (lp_execN tn L (pST d a imm)) =
    mem_setN tn (lp_mem L) (lget_reg (lp_reg L) a + imm)
      (nan_mkwordN (lget_regN (lp_reg L) d) 10).
Proof. reflexivity. Qed.

(** ** Memory-preservation lemmas *)

Lemma literal_lp_memN_pLD :
  forall tn L d a imm, lp_mem (lp_execN tn L (pLD d a imm)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma literal_lp_memN_pCMP :
  forall tn L a b, lp_mem (lp_execN tn L (pCMP a b)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma literal_lp_memN_pJMP :
  forall tn L p target, lp_mem (lp_execN tn L (pJMP p target)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma literal_lp_memN_pADD :
  forall tn L d a b, lp_mem (lp_execN tn L (pADD d a b)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma literal_lp_memN_pMOVI :
  forall tn L d imm, lp_mem (lp_execN tn L (pMOVI d imm)) = lp_mem L.
Proof. reflexivity. Qed.

Print Assumptions lp_execN_ld_regN_eq.
Print Assumptions lp_execN_movi_regN_eq.
Print Assumptions lp_execN_add_regN_eq.

Fixpoint lp_runN (tn : nat) (fuel : nat) (L : LPState) : LPState :=
  match fuel with
  | 0 => L
  | S f => if lp_halted L then L else lp_runN tn f (lp_stepN tn L)
  end.

Lemma lp_run_succN :
  forall tn n L, lp_halted L = false ->
    lp_runN tn (S n) L = lp_runN tn n (lp_stepN tn L).
Proof. intros. cbn [lp_runN]. rewrite H. reflexivity. Qed.

Lemma lp_execN_add_k :
  forall tn L d a b,
    lp_k (lp_execN tn L (pADD d a b)) =
    pack_k
      (N.eqb (mod32N (N.add (lget_regN (lp_reg L) a)
                            (lget_regN (lp_reg L) b))) 0%N)
      (N.leb two32 (N.add (lget_regN (lp_reg L) a)
                          (lget_regN (lp_reg L) b))).
Proof. reflexivity. Qed.

Lemma lp_execN_ld_out :
  forall tn L d a imm, lp_out (lp_execN tn L (pLD d a imm)) = lp_out L.
Proof. reflexivity. Qed.

Lemma lp_execN_cmp_out :
  forall tn L a b, lp_out (lp_execN tn L (pCMP a b)) = lp_out L.
Proof. reflexivity. Qed.

Lemma lp_execN_jmp_out :
  forall tn L p t, lp_out (lp_execN tn L (pJMP p t)) = lp_out L.
Proof. reflexivity. Qed.

Lemma lp_execN_add_out :
  forall tn L d a b, lp_out (lp_execN tn L (pADD d a b)) = lp_out L.
Proof. reflexivity. Qed.

Lemma lp_run_addN :
  forall tn a b L,
    lp_halted (lp_runN tn a L) = false ->
    lp_runN tn (a + b) L = lp_runN tn b (lp_runN tn a L).
Proof.
  induction a as [|a IH]; intros b L H.
  - cbn. reflexivity.
  - cbn [lp_runN] in *.
    destruct (lp_halted L) eqn:E.
    + rewrite E in H. discriminate.
    + replace (S a + b) with (S (a + b)) by lia.
      cbn [lp_runN]. rewrite E.
      apply IH. exact H.
Qed.

Lemma lp_execN_mem_wf :
  forall tn L ins,
    MemP_wfN tn (lp_mem L) ->
    MemP_wfN tn (lp_mem (lp_execN tn L ins)).
Proof.
  intros tn L ins Hwf. destruct ins; cbn; try exact Hwf;
    apply MemP_wfN_mem_setN; exact Hwf.
Qed.

Lemma lp_execN_sub_pc :
  forall tn L d a b, lp_pc (lp_execN tn L (pSUB d a b)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_execN_sub_halted :
  forall tn L d a b, lp_halted (lp_execN tn L (pSUB d a b)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_sub_mem :
  forall tn L d a b, lp_mem (lp_execN tn L (pSUB d a b)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_execN_sub_k :
  forall tn L d a b,
    lp_k (lp_execN tn L (pSUB d a b)) =
    pack_k
      (N.eqb (sub32N (lget_regN (lp_reg L) a)
                       (lget_regN (lp_reg L) b)) 0%N)
      (N.ltb (lget_regN (lp_reg L) a)
             (lget_regN (lp_reg L) b)).
Proof. reflexivity. Qed.

Lemma lp_execN_sub_regN_eq :
  forall tn L d a b, d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_execN tn L (pSUB d a b))) d =
    sub32N (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b).
Proof.
  intros tn L d a b Hlen.
  change (lget_regN (lset_word (lp_reg L) d
    (sub32N (lget_regN (lp_reg L) a)
            (lget_regN (lp_reg L) b))) d =
    sub32N (lget_regN (lp_reg L) a)
           (lget_regN (lp_reg L) b)).
  rewrite (lget_regN_lset_word_eq _ d _) by exact Hlen.
  reflexivity.
Qed.

Lemma lp_execN_sub_regN_neq :
  forall tn L d a b i, i <> d ->
    lget_regN (lp_reg (lp_execN tn L (pSUB d a b))) i =
    lget_regN (lp_reg L) i.
Proof.
  intros tn L d a b i Hneq.
  change (lget_regN (lset_word (lp_reg L) d
    (sub32N (lget_regN (lp_reg L) a)
            (lget_regN (lp_reg L) b))) i =
    lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq _ d _ i) by exact Hneq.
  reflexivity.
Qed.

Lemma lp_execN_ret_pc :
  forall tn L, lp_pc (lp_execN tn L pRET) = lget_reg (lp_reg L) 15.
Proof. reflexivity. Qed.

Lemma lp_execN_ret_halted :
  forall tn L, lp_halted (lp_execN tn L pRET) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_execN_ret_mem :
  forall tn L, lp_mem (lp_execN tn L pRET) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_execN_ret_regN :
  forall tn L i, lget_regN (lp_reg (lp_execN tn L pRET)) i = lget_regN (lp_reg L) i.
Proof. reflexivity. Qed.
