(** * Verified finite abstract control automaton for the fixture program

    A finite abstract state records the current guest pc, the symbolic
    return stack, the link-register value, the two known-flag bits, and a
    coarse register-3 class (below 103 or at least 4096).  The generated
    state set is closed under every over-approximated program transition,
    and every state in it satisfies the residual hwr/shadow checks plus
    the local pc and r3-class side conditions needed by the later
    concrete simulation proof. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralImage MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX64BinaryHalt.

Open Scope nat_scope.

Record CtrlAbs := mkCtrlAbs {
  ca_pc : nat;
  ca_stack : list nat;
  ca_r15 : nat;
  ca_zk : bool;
  ca_ck : bool;
  ca_r3hi : bool
}.

Definition mkS := mkCtrlAbs.

Fixpoint list_nat_eqb (l1 l2 : list nat) : bool :=
  match l1, l2 with
  | [], [] => true
  | a :: xs, b :: ys => Nat.eqb a b && list_nat_eqb xs ys
  | _, _ => false
  end.

Definition bool_eqb (a b : bool) : bool :=
  if a then b else negb b.

Definition ctrl_eqb (s t : CtrlAbs) : bool :=
  Nat.eqb (ca_pc s) (ca_pc t) &&
  list_nat_eqb (ca_stack s) (ca_stack t) &&
  Nat.eqb (ca_r15 s) (ca_r15 t) &&
  bool_eqb (ca_zk s) (ca_zk t) &&
  bool_eqb (ca_ck s) (ca_ck t) &&
  bool_eqb (ca_r3hi s) (ca_r3hi t).

Lemma list_nat_eqb_refl :
  forall l, list_nat_eqb l l = true.
Proof.
  induction l as [|a xs IH]; cbn; [reflexivity|].
  rewrite Nat.eqb_refl, IH. reflexivity.
Qed.

Lemma list_nat_eqb_eq :
  forall l1 l2, list_nat_eqb l1 l2 = true -> l1 = l2.
Proof.
  intros l1. induction l1 as [|a xs IH]; intros [|b ys] H;
    cbn in H; try discriminate.
  - reflexivity.
  - apply andb_true_iff in H. destruct H as [Hab Hrest].
    apply Nat.eqb_eq in Hab. subst b.
    f_equal. apply IH. exact Hrest.
Qed.

Lemma bool_eqb_eq :
  forall a b, bool_eqb a b = true -> a = b.
Proof.
  intros [] []; cbn; intro H; try reflexivity; discriminate H.
Qed.

Lemma bool_eqb_refl :
  forall b, bool_eqb b b = true.
Proof. destruct b; reflexivity. Qed.

Lemma ctrl_eqb_refl :
  forall s, ctrl_eqb s s = true.
Proof.
  intro s. destruct s. unfold ctrl_eqb. cbn.
  repeat rewrite Nat.eqb_refl.
  rewrite !list_nat_eqb_refl, !bool_eqb_refl.
  reflexivity.
Qed.

Lemma ctrl_eqb_eq :
  forall s t, ctrl_eqb s t = true -> s = t.
Proof.
  intros s t H.
  destruct s as [p1 st1 r1 z1 c1 h1].
  destruct t as [p2 st2 r2 z2 c2 h2].
  unfold ctrl_eqb in H.
  change (Nat.eqb p1 p2 && list_nat_eqb st1 st2 &&
    Nat.eqb r1 r2 && bool_eqb z1 z2 && bool_eqb c1 c2 &&
    bool_eqb h1 h2 = true) in H.
  apply andb_true_iff in H. destruct H as [H5 Hr3].
  apply andb_true_iff in H5. destruct H5 as [H4 Hck].
  apply andb_true_iff in H4. destruct H4 as [H3 Hzk].
  apply andb_true_iff in H3. destruct H3 as [H2 Hr].
  apply andb_true_iff in H2. destruct H2 as [Hpc Hst].
  apply Nat.eqb_eq in Hpc. apply list_nat_eqb_eq in Hst.
  apply Nat.eqb_eq in Hr. apply bool_eqb_eq in Hzk.
  apply bool_eqb_eq in Hck. apply bool_eqb_eq in Hr3.
  subst. reflexivity.
Qed.

Definition ctrl_memb (s : CtrlAbs) (l : list CtrlAbs) : bool :=
  existsb (fun t => ctrl_eqb s t) l.

Lemma ctrl_memb_in :
  forall s l, ctrl_memb s l = true -> In s l.
Proof.
  intros s l H. unfold ctrl_memb in H.
  apply existsb_exists in H. destruct H as [t [Hin Heq]].
  apply ctrl_eqb_eq in Heq. subst. exact Hin.
Qed.

Lemma ctrl_memb_refl :
  forall s l, In s l -> ctrl_memb s l = true.
Proof.
  intros s l Hin. unfold ctrl_memb.
  apply existsb_exists. exists s. split; [exact Hin|apply ctrl_eqb_refl].
Qed.

Definition stack_head_eq_bool (st : list nat) (r15 : nat) : bool :=
  match st with
  | [] => false
  | top :: _ => Nat.eqb top r15
  end.

Definition abs_r15_next (s : CtrlAbs) (ins : InstrP) : nat :=
  match ins with
  | pCALL _ => S (ca_pc s)
  | pLD d _ _ => if Nat.eqb d 15 then 7 else ca_r15 s
  | _ => ca_r15 s
  end.

Definition abs_r3_next (s : CtrlAbs) (ins : InstrP) : bool :=
  match ins with
  | pMOVI d imm =>
      if Nat.eqb d 3 then Nat.leb 4096 imm else ca_r3hi s
  | pLD d _ _ =>
      if Nat.eqb d 3 then true else ca_r3hi s
  | _ => ca_r3hi s
  end.

Definition abs_ins_step (s : CtrlAbs) (ins : InstrP) : list CtrlAbs :=
  let pc := ca_pc s in
  let st := ca_stack s in
  let r15 := abs_r15_next s ins in
  let p := x64_ref_next_known ins (ca_zk s, ca_ck s) in
  let zk := fst p in
  let ck := snd p in
  let r3 := abs_r3_next s ins in
  match ins with
  | pHALT => []
  | pCALL target =>
      [mkCtrlAbs target (S pc :: st) r15 zk ck r3]
  | pRET =>
      match st with
      | top :: tail =>
          if Nat.eqb top (ca_r15 s)
          then [mkCtrlAbs (ca_r15 s) tail r15 zk ck r3]
          else []
      | [] => []
      end
  | pRETP p =>
      (match st with
       | top :: tail =>
           if Nat.eqb top (ca_r15 s)
           then [mkCtrlAbs (ca_r15 s) tail r15 zk ck r3]
           else []
       | [] => []
       end) ++
      [mkCtrlAbs (S pc) st r15 zk ck r3]
  | pJMP p target =>
      match p with
      | pALWAYS => [mkCtrlAbs target st r15 zk ck r3]
      | pNEVER => [mkCtrlAbs (S pc) st r15 zk ck r3]
      | _ =>
          [mkCtrlAbs target st r15 zk ck r3;
           mkCtrlAbs (S pc) st r15 zk ck r3]
      end
  | _ => [mkCtrlAbs (S pc) st r15 zk ck r3]
  end.

Definition abs_step (s : CtrlAbs) : list CtrlAbs :=
  match nth_error fixture_prog_full (ca_pc s) with
  | Some ins => abs_ins_step s ins
  | None => []
  end.

Definition abs_hwr_res_ok (s : CtrlAbs) : bool :=
  match nth_error fixture_prog_full (ca_pc s) with
  | Some ins =>
      match ins with
      | pRET => stack_head_eq_bool (ca_stack s) (ca_r15 s)
      | pRETP _ => stack_head_eq_bool (ca_stack s) (ca_r15 s)
      | _ => true
      end
  | None => false
  end.

Definition abs_shadow_res_ok (s : CtrlAbs) : bool :=
  match nth_error fixture_prog_full (ca_pc s) with
  | Some ins =>
      match ins with
      | pJMP p _ =>
          match p with
          | pALWAYS | pNEVER => true
          | _ => x64_ref_ready_pair (x64_cc_of_preg p)
                   (ca_zk s) (ca_ck s)
          end
      | pRETP p =>
          x64_ref_ready_pair (x64_cc_not_of_preg p)
            (ca_zk s) (ca_ck s)
      | pCALL _ => Nat.ltb (List.length (ca_stack s)) 8
      | _ => true
      end
  | None => false
  end.

Definition abs_local_ok (s : CtrlAbs) : bool :=
  abs_hwr_res_ok s &&
  abs_shadow_res_ok s &&
  negb (Nat.eqb (ca_pc s) 29) &&
  (if Nat.eqb (ca_pc s) 22 then ca_r3hi s else true) &&
  (if Nat.eqb (ca_pc s) 42 then ca_r3hi s else true) &&
  (if Nat.eqb (ca_pc s) 92 then negb (ca_r3hi s) else true) &&
  (if Nat.eqb (ca_pc s) 58 then ca_r3hi s else true).

Definition ctrl_states : list CtrlAbs := [
    mkS 7 [] 7 false false false;
    mkS 7 [] 7 false false true;
    mkS 8 [] 7 false false false;
    mkS 8 [] 7 false false true;
    mkS 9 [] 7 false false false;
    mkS 9 [] 7 false false true;
    mkS 10 [] 7 true true false;
    mkS 10 [] 7 true true true;
    mkS 11 [] 7 true true false;
    mkS 11 [] 7 true true true;
    mkS 12 [] 7 false false false;
    mkS 12 [] 7 false false true;
    mkS 13 [] 7 false false false;
    mkS 13 [] 7 false false true;
    mkS 14 [] 7 true true false;
    mkS 14 [] 7 true true true;
    mkS 15 [] 7 true true false;
    mkS 15 [] 7 true true true;
    mkS 16 [] 7 true true true;
    mkS 17 [] 7 true true true;
    mkS 18 [] 7 true true true;
    mkS 19 [] 7 false false true;
    mkS 20 [] 7 false false true;
    mkS 21 [] 7 true true true;
    mkS 22 [] 7 true true true;
    mkS 23 [] 7 true true true;
    mkS 24 [] 7 true true true;
    mkS 25 [] 7 true true true;
    mkS 26 [] 7 true true true;
    mkS 27 [] 7 true true true;
    mkS 28 [] 28 true true false;
    mkS 31 [7] 32 true true false;
    mkS 31 [7] 32 true true true;
    mkS 32 [7] 32 false false true;
    mkS 32 [7] 32 true true false;
    mkS 32 [7] 32 true true true;
    mkS 33 [7] 32 true true false;
    mkS 33 [7] 32 true true true;
    mkS 34 [7] 32 true true false;
    mkS 34 [7] 32 true true true;
    mkS 35 [7] 7 false false false;
    mkS 35 [7] 7 false false true;
    mkS 36 [32; 7] 32 true true false;
    mkS 36 [32; 7] 32 true true true;
    mkS 37 [32; 7] 32 false false false;
    mkS 37 [32; 7] 32 false false true;
    mkS 38 [32; 7] 32 true true false;
    mkS 38 [32; 7] 32 true true true;
    mkS 39 [32; 7] 32 true true false;
    mkS 39 [32; 7] 32 true true true;
    mkS 40 [32; 7] 32 false false false;
    mkS 40 [32; 7] 32 false false true;
    mkS 41 [32; 7] 32 false false false;
    mkS 41 [32; 7] 32 false false true;
    mkS 42 [32; 7] 32 false false true;
    mkS 43 [32; 7] 32 true true true;
    mkS 44 [32; 7] 32 false false true;
    mkS 45 [32; 7] 32 false false true;
    mkS 46 [32; 7] 32 false false true;
    mkS 47 [32; 7] 32 false false true;
    mkS 47 [32; 7] 32 true true true;
    mkS 48 [32; 7] 32 true true true;
    mkS 49 [32; 7] 32 true true true;
    mkS 50 [32; 7] 32 true false true;
    mkS 51 [32; 7] 32 true true true;
    mkS 52 [32; 7] 32 false false true;
    mkS 53 [32; 7] 32 true true true;
    mkS 54 [32; 7] 32 true true true;
    mkS 55 [32; 7] 32 false false true;
    mkS 56 [32; 7] 32 true true true;
    mkS 57 [32; 7] 32 true true true;
    mkS 58 [32; 7] 32 false false true;
    mkS 59 [32; 7] 32 false false true;
    mkS 60 [32; 7] 32 false false true;
    mkS 61 [32; 7] 32 false false true;
    mkS 62 [32; 7] 32 true true true;
    mkS 63 [32; 7] 32 true true true;
    mkS 64 [32; 7] 32 true true true;
    mkS 65 [32; 7] 32 true true true;
    mkS 66 [32; 7] 32 true true true;
    mkS 67 [32; 7] 32 true true true;
    mkS 68 [32; 7] 32 true true true;
    mkS 69 [32; 7] 32 true true true;
    mkS 70 [32; 7] 32 true true true;
    mkS 71 [32; 7] 32 false false true;
    mkS 72 [32; 7] 32 false false true;
    mkS 73 [32; 7] 32 false false true;
    mkS 74 [32; 7] 32 false false true;
    mkS 75 [32; 7] 32 true true true;
    mkS 76 [32; 7] 32 true true true;
    mkS 77 [32; 7] 32 true true true;
    mkS 78 [32; 7] 32 false false true;
    mkS 78 [32; 7] 32 true true false;
    mkS 78 [32; 7] 32 true true true;
    mkS 79 [32; 7] 32 true true true;
    mkS 80 [32; 7] 32 true true true;
    mkS 81 [32; 7] 32 true true true;
    mkS 82 [32; 7] 32 true true true;
    mkS 83 [32; 7] 32 false false true;
    mkS 84 [28] 28 true true true;
    mkS 84 [98] 98 true true false;
    mkS 84 [98] 98 true true true;
    mkS 85 [28] 28 true true false;
    mkS 85 [28] 28 true true true;
    mkS 85 [98] 98 true true false;
    mkS 85 [98] 98 true true true;
    mkS 86 [28] 28 false false false;
    mkS 86 [28] 28 false false true;
    mkS 86 [98] 98 false false false;
    mkS 86 [98] 98 false false true;
    mkS 87 [28] 28 false false false;
    mkS 87 [28] 28 true true false;
    mkS 87 [98] 98 false false false;
    mkS 87 [98] 98 true true false;
    mkS 88 [28] 28 true true false;
    mkS 88 [98] 98 true true false;
    mkS 89 [28] 28 true true false;
    mkS 89 [98] 98 true true false;
    mkS 90 [28] 28 true true false;
    mkS 90 [98] 98 true true false;
    mkS 91 [28] 28 true true false;
    mkS 91 [98] 98 true true false;
    mkS 92 [28] 28 true false false;
    mkS 92 [98] 98 true false false;
    mkS 93 [28] 28 true true false;
    mkS 93 [98] 98 true true false;
    mkS 94 [28] 28 true true false;
    mkS 94 [98] 98 true true false;
    mkS 95 [28] 28 true true false;
    mkS 95 [98] 98 true true false;
    mkS 96 [] 7 true true false;
    mkS 96 [] 7 true true true;
    mkS 97 [] 7 true true false;
    mkS 97 [] 7 true true true;
    mkS 98 [] 98 true true false
].

Definition ctrl_abs_ok (s : CtrlAbs) : bool :=
  ctrl_memb s ctrl_states.

Definition ctrl_table_ok : bool :=
  forallb (fun s =>
    abs_local_ok s &&
    forallb (fun s' => ctrl_memb s' ctrl_states) (abs_step s))
    ctrl_states.

Lemma ctrl_table_ok_true : ctrl_table_ok = true.
Proof. vm_compute. reflexivity. Qed.

Lemma ctrl_abs_ok_local :
  forall s, ctrl_abs_ok s = true -> abs_local_ok s = true.
Proof.
  intros s H.
  assert (Hin : In s ctrl_states) by (apply ctrl_memb_in; exact H).
  pose proof (forallb_forall_in CtrlAbs
    (fun s => abs_local_ok s &&
      forallb (fun s' => ctrl_memb s' ctrl_states) (abs_step s))
    ctrl_states ctrl_table_ok_true s Hin) as Ht.
  apply andb_true_iff in Ht. exact (proj1 Ht).
Qed.

Lemma ctrl_abs_ok_step :
  forall s s',
    ctrl_abs_ok s = true ->
    In s' (abs_step s) ->
    ctrl_abs_ok s' = true.
Proof.
  intros s s' Hok Hin.
  assert (HinS : In s ctrl_states) by (apply ctrl_memb_in; exact Hok).
  pose proof (forallb_forall_in CtrlAbs
    (fun s => abs_local_ok s &&
      forallb (fun s' => ctrl_memb s' ctrl_states) (abs_step s))
    ctrl_states ctrl_table_ok_true s HinS) as Ht.
  apply andb_true_iff in Ht. destruct Ht as [_ Hsucc].
  exact (forallb_forall_in CtrlAbs
    (fun s' => ctrl_memb s' ctrl_states) (abs_step s)
    Hsucc s' Hin).
Qed.

Lemma ctrl_abs_init_ok :
  ctrl_abs_ok (mkCtrlAbs 32 [7] 32 true true false) = true.
Proof. vm_compute. reflexivity. Qed.

Print Assumptions ctrl_table_ok_true.
Print Assumptions ctrl_abs_ok_local.
Print Assumptions ctrl_abs_ok_step.
Print Assumptions ctrl_abs_init_ok.
