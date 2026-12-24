(** * Executing the encoded x86-64 blocks: register and flag fragment

    This module starts the semantic connection between the byte-level
    encoding ([MinskyNaN16LiteralX86Asm.v]) and the literal executor.
    [x64_exec_instr] gives an executable word-level semantics for each
    [X64Instr] in the subset (32-bit memory cells, two scratch registers
    eax/ecx, ZF/CF flags).  [Z64Rep] relates an [X64ExecState] to a
    literal register file and packed flag word: the sixteen guest
    register slots at [x64_slot r] hold the raw 32-bit guest registers,
    and the x86 flags pack to [lp_k].

    The theorems below prove that the encoded blocks for the
    register-only literal instructions ([MOVI], [CMP], [SHL], [SHR],
    [ADD], [SUB], [BOOL.8]) execute to exactly the [lp_execN] register
    file and packed flags.  Load/store and control-flow blocks are
    outside this first semantic fragment. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Refine.

Open Scope nat_scope.

(** ** Executable x86 subset state *)

Record X64ExecState := {
  z_mem : N -> N;
  z_eax : N;
  z_ecx : N;
  z_zf : bool;
  z_cf : bool
}.

Definition x64_put (m : N -> N) (a v : N) : N -> N :=
  fun x => if N.eqb x a then v else m x.

Lemma x64_put_eq :
  forall m a v, x64_put m a v a = v.
Proof.
  intros m a v. unfold x64_put.
  assert (H : N.eqb a a = true) by (apply N.eqb_eq; reflexivity).
  rewrite H. reflexivity.
Qed.

Lemma x64_put_neq :
  forall m a v x, x <> a -> x64_put m a v x = m x.
Proof.
  intros m a v x Hne. unfold x64_put.
  destruct (N.eqb x a) eqn:E.
  - exfalso. apply Hne. apply N.eqb_eq. exact E.
  - reflexivity.
Qed.

Lemma N_to_nat_4 : N.to_nat 4%N = 4%nat.
Proof. vm_compute. reflexivity. Qed.

Lemma x64_slot_inj :
  forall i j,
    x64_slot i = x64_slot j -> i = j.
Proof.
  intros i j H. unfold x64_slot in H.
  assert (Hn := f_equal N.to_nat H).
  rewrite N2Nat.inj_add, N2Nat.inj_mul in Hn.
  rewrite Nat2N.id, N_to_nat_4 in Hn.
  change (N.to_nat 0x50000 + 4 * i =
          N.to_nat 0x50000 + 4 * j) in Hn.
  lia.
Qed.

Lemma mod32N_of_lt32 :
  forall x,
    (x < 2 ^ 32)%N ->
    mod32N x = x.
Proof.
  intros x H. unfold mod32N, word_mask32.
  rewrite ones32.
  rewrite N.land_ones.
  apply N.mod_small. exact H.
Qed.

Definition x64_exec_instr
    (i : X64Instr) (s : X64ExecState) : X64ExecState :=
  match i with
  | xi_mov_mi a v =>
      {| z_mem := x64_put (z_mem s) a (mod32N v);
         z_eax := z_eax s; z_ecx := z_ecx s;
         z_zf := z_zf s; z_cf := z_cf s |}
  | xi_mov_m_eax a =>
      {| z_mem := x64_put (z_mem s) a (z_eax s);
         z_eax := z_eax s; z_ecx := z_ecx s;
         z_zf := z_zf s; z_cf := z_cf s |}
  | xi_mov_m_ecx a =>
      {| z_mem := x64_put (z_mem s) a (z_ecx s);
         z_eax := z_eax s; z_ecx := z_ecx s;
         z_zf := z_zf s; z_cf := z_cf s |}
  | xi_mov_eax_m a =>
      {| z_mem := z_mem s;
         z_eax := mod32N (z_mem s a); z_ecx := z_ecx s;
         z_zf := z_zf s; z_cf := z_cf s |}
  | xi_mov_ecx_m a =>
      {| z_mem := z_mem s;
         z_eax := z_eax s; z_ecx := mod32N (z_mem s a);
         z_zf := z_zf s; z_cf := z_cf s |}
  | xi_mov_eax_idx b =>
      {| z_mem := z_mem s;
         z_eax := mod32N (z_mem s (N.add b (N.shiftl (z_ecx s) 2)));
         z_ecx := z_ecx s;
         z_zf := z_zf s; z_cf := z_cf s |}
  | xi_mov_idx_eax b =>
      {| z_mem := x64_put (z_mem s)
           (N.add b (N.shiftl (z_ecx s) 2)) (z_eax s);
         z_eax := z_eax s; z_ecx := z_ecx s;
         z_zf := z_zf s; z_cf := z_cf s |}
  | xi_add_eax_ecx =>
      let s0 := N.add (z_eax s) (z_ecx s) in
      let v := mod32N s0 in
      {| z_mem := z_mem s;
         z_eax := v; z_ecx := z_ecx s;
         z_zf := N.eqb v 0%N; z_cf := N.leb two32 s0 |}
  | xi_sub_eax_ecx =>
      let v := sub32N (z_eax s) (z_ecx s) in
      {| z_mem := z_mem s;
         z_eax := v; z_ecx := z_ecx s;
         z_zf := N.eqb v 0%N;
         z_cf := N.ltb (z_eax s) (z_ecx s) |}
  | xi_cmp_eax_ecx =>
      {| z_mem := z_mem s;
         z_eax := z_eax s; z_ecx := z_ecx s;
         z_zf := N.eqb (z_eax s) (z_ecx s);
         z_cf := N.ltb (z_eax s) (z_ecx s) |}
  | xi_and_eax_ecx =>
      let v := N.land (z_eax s) (z_ecx s) in
      {| z_mem := z_mem s;
         z_eax := v; z_ecx := z_ecx s;
         z_zf := N.eqb v 0%N; z_cf := false |}
  | xi_add_ecx_imm v =>
      {| z_mem := z_mem s;
         z_eax := z_eax s;
         z_ecx := mod32N (N.add (z_ecx s) v);
         z_zf := z_zf s; z_cf := z_cf s |}
  | xi_shl_eax imm =>
      let v := shl32N (z_eax s) (N.to_nat imm mod 32) in
      {| z_mem := z_mem s;
         z_eax := v; z_ecx := z_ecx s;
         z_zf := N.eqb v 0%N; z_cf := false |}
  | xi_shr_eax imm =>
      let v := shr32N (z_eax s) (N.to_nat imm mod 32) in
      {| z_mem := z_mem s;
         z_eax := v; z_ecx := z_ecx s;
         z_zf := N.eqb v 0%N; z_cf := false |}
  | xi_mov_eax_imm v =>
      {| z_mem := z_mem s;
         z_eax := mod32N v; z_ecx := z_ecx s;
         z_zf := z_zf s; z_cf := z_cf s |}
  | xi_mov_ecx_imm v =>
      {| z_mem := z_mem s;
         z_eax := z_eax s; z_ecx := mod32N v;
         z_zf := z_zf s; z_cf := z_cf s |}
  | _ => s
  end.

Fixpoint x64_exec_list (is : list X64Instr) (s : X64ExecState)
    : X64ExecState :=
  match is with
  | [] => s
  | i :: rest => x64_exec_list rest (x64_exec_instr i s)
  end.

Definition x64_block_exec (ins : InstrP) (s : X64ExecState) : X64ExecState :=
  x64_exec_list (x64_block ins) s.

(** ** Representation relation *)

Record Z64Rep (reg : list N) (k : nat) (s : X64ExecState) : Prop := {
  z64_len : List.length reg = 16;
  z64_bound : forall r, r < 16 -> (lget_regN reg r < 2 ^ 32)%N;
  z64_slot : forall r, r < 16 ->
    z_mem s (x64_slot r) = lget_regN reg r;
  z64_flags : pack_k (z_zf s) (z_cf s) = k
}.

Lemma Z64Rep_keep :
  forall reg k s s' zf cf,
    Z64Rep reg k s ->
    z_mem s' = z_mem s ->
    z_zf s' = zf ->
    z_cf s' = cf ->
    Z64Rep reg (pack_k zf cf) s'.
Proof.
  intros reg k s s' zf cf Hrep Hmem Hzf Hcf.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  constructor.
  - exact Hlen.
  - exact Hbound.
  - intros r Hr. rewrite Hmem. apply Hslot. exact Hr.
  - rewrite Hzf, Hcf. reflexivity.
Qed.

Lemma Z64Rep_lset :
  forall reg k s s' d v zf cf,
    Z64Rep reg k s ->
    d < 16 ->
    (v < 2 ^ 32)%N ->
    z_mem s' = x64_put (z_mem s) (x64_slot d) v ->
    z_zf s' = zf ->
    z_cf s' = cf ->
    Z64Rep (lset_word reg d v) (pack_k zf cf) s'.
Proof.
  intros reg k s s' d v zf cf Hrep Hd Hv Hmem Hzf Hcf.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  constructor.
  - rewrite lset_word_length. exact Hlen.
  - intros r Hr.
    destruct (Nat.eq_dec r d) as [-> | Hne].
    + rewrite lget_regN_lset_word_eq; [exact Hv | rewrite Hlen; exact Hr].
    + rewrite (lget_regN_lset_word_neq reg d v r Hne).
      apply Hbound. exact Hr.
  - intros r Hr.
    destruct (Nat.eq_dec r d) as [-> | Hne].
    + rewrite lget_regN_lset_word_eq; [|rewrite Hlen; exact Hr].
      rewrite Hmem, x64_put_eq. reflexivity.
    + rewrite (lget_regN_lset_word_neq reg d v r Hne).
      rewrite Hmem.
      assert (Hs : x64_slot r <> x64_slot d).
      { intro Heq. apply Hne. apply x64_slot_inj. exact Heq. }
      rewrite (x64_put_neq (z_mem s) (x64_slot d) v (x64_slot r) Hs).
      apply Hslot. exact Hr.
  - rewrite Hzf, Hcf. reflexivity.
Qed.

Lemma x64_slot_load :
  forall reg k s r,
    Z64Rep reg k s ->
    r < 16 ->
    mod32N (z_mem s (x64_slot r)) = lget_regN reg r.
Proof.
  intros reg k s r Hrep Hr.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  rewrite (Hslot r Hr).
  apply mod32N_of_lt32. apply Hbound. exact Hr.
Qed.

Lemma bool_resN_8_local :
  forall a b, bool_resN 8 a b = N.land a b.
Proof. intros a b. unfold bool_resN. cbn. reflexivity. Qed.

(** ** Register-only literal blocks refine to their byte execution *)

Theorem x64_exec_MOVI :
  forall tn L s d imm,
    Z64Rep (lp_reg L) (lp_k L) s ->
    d < 16 ->
    imm < 2 ^ 32 ->
    Z64Rep (lp_reg (lp_execN tn L (pMOVI d imm)))
           (lp_k (lp_execN tn L (pMOVI d imm)))
           (x64_block_exec (pMOVI d imm) s).
Proof.
  intros tn L s d imm Hrep Hd Himm.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  assert (Hv : (N.of_nat imm < 2 ^ 32)%N)
    by (apply N_of_nat_lt_two32; exact Himm).
  assert (Hv32 : mod32N (N.of_nat imm) = N.of_nat imm)
    by (apply mod32N_of_lt32; exact Hv).
  assert (Hmem : z_mem (x64_block_exec (pMOVI d imm) s) =
      x64_put (z_mem s) (x64_slot d) (N.of_nat imm)).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite Hv32. reflexivity. }
  assert (Hzf : z_zf (x64_block_exec (pMOVI d imm) s) = z_zf s)
    by (cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf]; reflexivity).
  assert (Hcf : z_cf (x64_block_exec (pMOVI d imm) s) = z_cf s)
    by (cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf]; reflexivity).
  pose proof (Z64Rep_lset (lp_reg L) (lp_k L) s
    (x64_block_exec (pMOVI d imm) s) d (N.of_nat imm)
    (z_zf s) (z_cf s) HrepKeep Hd Hv Hmem Hzf Hcf) as Hres.
  change (Z64Rep (lset_word (lp_reg L) d (N.of_nat imm))
    (lp_k L) (x64_block_exec (pMOVI d imm) s)).
  rewrite <- Hk. exact Hres.
Qed.

Theorem x64_exec_CMP :
  forall tn L s a b,
    Z64Rep (lp_reg L) (lp_k L) s ->
    a < 16 -> b < 16 ->
    Z64Rep (lp_reg (lp_execN tn L (pCMP a b)))
           (lp_k (lp_execN tn L (pCMP a b)))
           (x64_block_exec (pCMP a b) s).
Proof.
  intros tn L s a b Hrep Ha Hb.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  assert (HA : mod32N (z_mem s (x64_slot a)) =
      lget_regN (lp_reg L) a).
  { rewrite (Hslot a Ha). apply mod32N_of_lt32. apply Hbound. exact Ha. }
  assert (HB : mod32N (z_mem s (x64_slot b)) =
      lget_regN (lp_reg L) b).
  { rewrite (Hslot b Hb). apply mod32N_of_lt32. apply Hbound. exact Hb. }
  assert (Hmem : z_mem (x64_block_exec (pCMP a b) s) = z_mem s)
    by (cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf]; reflexivity).
  assert (Hzf : z_zf (x64_block_exec (pCMP a b) s) =
      N.eqb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b)).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, HB. reflexivity. }
  assert (Hcf : z_cf (x64_block_exec (pCMP a b) s) =
      N.ltb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b)).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, HB. reflexivity. }
  change (Z64Rep (lp_reg L)
    (pack_k (N.eqb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))
            (N.ltb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b)))
    (x64_block_exec (pCMP a b) s)).
  apply (Z64Rep_keep (lp_reg L) (lp_k L) s
    (x64_block_exec (pCMP a b) s)
    (N.eqb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))
    (N.ltb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))
    HrepKeep Hmem Hzf Hcf).
Qed.

Theorem x64_exec_ADD :
  forall tn L s d a b,
    Z64Rep (lp_reg L) (lp_k L) s ->
    d < 16 -> a < 16 -> b < 16 ->
    Z64Rep (lp_reg (lp_execN tn L (pADD d a b)))
           (lp_k (lp_execN tn L (pADD d a b)))
           (x64_block_exec (pADD d a b) s).
Proof.
  intros tn L s d a b Hrep Hd Ha Hb.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  assert (HA : mod32N (z_mem s (x64_slot a)) =
      lget_regN (lp_reg L) a).
  { rewrite (Hslot a Ha). apply mod32N_of_lt32. apply Hbound. exact Ha. }
  assert (HB : mod32N (z_mem s (x64_slot b)) =
      lget_regN (lp_reg L) b).
  { rewrite (Hslot b Hb). apply mod32N_of_lt32. apply Hbound. exact Hb. }
  assert (Hvlt : (mod32N (N.add (lget_regN (lp_reg L) a)
      (lget_regN (lp_reg L) b)) < 2 ^ 32)%N).
  { apply mod32N_lt_two32. }
  assert (Hmem : z_mem (x64_block_exec (pADD d a b) s) =
      x64_put (z_mem s) (x64_slot d)
        (mod32N (N.add (lget_regN (lp_reg L) a)
                       (lget_regN (lp_reg L) b)))).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, HB. reflexivity. }
  assert (Hzf : z_zf (x64_block_exec (pADD d a b) s) =
      N.eqb (mod32N (N.add (lget_regN (lp_reg L) a)
                            (lget_regN (lp_reg L) b))) 0%N).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, HB. reflexivity. }
  assert (Hcf : z_cf (x64_block_exec (pADD d a b) s) =
      N.leb two32 (N.add (lget_regN (lp_reg L) a)
                         (lget_regN (lp_reg L) b))).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, HB. reflexivity. }
  change (Z64Rep
    (lset_word (lp_reg L) d
      (mod32N (N.add (lget_regN (lp_reg L) a)
                     (lget_regN (lp_reg L) b))))
    (pack_k
      (N.eqb (mod32N (N.add (lget_regN (lp_reg L) a)
                            (lget_regN (lp_reg L) b))) 0%N)
      (N.leb two32 (N.add (lget_regN (lp_reg L) a)
                          (lget_regN (lp_reg L) b))))
    (x64_block_exec (pADD d a b) s)).
  apply (Z64Rep_lset (lp_reg L) (lp_k L) s
    (x64_block_exec (pADD d a b) s) d
    (mod32N (N.add (lget_regN (lp_reg L) a)
                   (lget_regN (lp_reg L) b)))
    (N.eqb (mod32N (N.add (lget_regN (lp_reg L) a)
                          (lget_regN (lp_reg L) b))) 0%N)
    (N.leb two32 (N.add (lget_regN (lp_reg L) a)
                        (lget_regN (lp_reg L) b)))
    HrepKeep Hd Hvlt Hmem Hzf Hcf).
Qed.

Theorem x64_exec_SUB :
  forall tn L s d a b,
    Z64Rep (lp_reg L) (lp_k L) s ->
    d < 16 -> a < 16 -> b < 16 ->
    Z64Rep (lp_reg (lp_execN tn L (pSUB d a b)))
           (lp_k (lp_execN tn L (pSUB d a b)))
           (x64_block_exec (pSUB d a b) s).
Proof.
  intros tn L s d a b Hrep Hd Ha Hb.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  assert (HA : mod32N (z_mem s (x64_slot a)) =
      lget_regN (lp_reg L) a).
  { rewrite (Hslot a Ha). apply mod32N_of_lt32. apply Hbound. exact Ha. }
  assert (HB : mod32N (z_mem s (x64_slot b)) =
      lget_regN (lp_reg L) b).
  { rewrite (Hslot b Hb). apply mod32N_of_lt32. apply Hbound. exact Hb. }
  assert (Hvlt : (sub32N (lget_regN (lp_reg L) a)
                         (lget_regN (lp_reg L) b) < 2 ^ 32)%N)
    by apply sub32N_lt_two32.
  assert (Hmem : z_mem (x64_block_exec (pSUB d a b) s) =
      x64_put (z_mem s) (x64_slot d)
        (sub32N (lget_regN (lp_reg L) a)
                (lget_regN (lp_reg L) b))).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, HB. reflexivity. }
  assert (Hzf : z_zf (x64_block_exec (pSUB d a b) s) =
      N.eqb (sub32N (lget_regN (lp_reg L) a)
                    (lget_regN (lp_reg L) b)) 0%N).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, HB. reflexivity. }
  assert (Hcf : z_cf (x64_block_exec (pSUB d a b) s) =
      N.ltb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b)).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, HB. reflexivity. }
  change (Z64Rep
    (lset_word (lp_reg L) d
      (sub32N (lget_regN (lp_reg L) a)
              (lget_regN (lp_reg L) b)))
    (pack_k
      (N.eqb (sub32N (lget_regN (lp_reg L) a)
                     (lget_regN (lp_reg L) b)) 0%N)
      (N.ltb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b)))
    (x64_block_exec (pSUB d a b) s)).
  apply (Z64Rep_lset (lp_reg L) (lp_k L) s
    (x64_block_exec (pSUB d a b) s) d
    (sub32N (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))
    (N.eqb (sub32N (lget_regN (lp_reg L) a)
                   (lget_regN (lp_reg L) b)) 0%N)
    (N.ltb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))
    HrepKeep Hd Hvlt Hmem Hzf Hcf).
Qed.

Theorem x64_exec_SHL :
  forall tn L s d a imm,
    Z64Rep (lp_reg L) (lp_k L) s ->
    d < 16 -> a < 16 ->
    Z64Rep (lp_reg (lp_execN tn L (pSHL d a imm)))
           (lp_k (lp_execN tn L (pSHL d a imm)))
           (x64_block_exec (pSHL d a imm) s).
Proof.
  intros tn L s d a imm Hrep Hd Ha.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  assert (HA : mod32N (z_mem s (x64_slot a)) =
      lget_regN (lp_reg L) a).
  { rewrite (Hslot a Ha). apply mod32N_of_lt32. apply Hbound. exact Ha. }
  assert (Hini : N.to_nat (N.of_nat imm) = imm) by apply Nat2N.id.
  assert (Hvlt : (shl32N (lget_regN (lp_reg L) a) (imm mod 32) < 2 ^ 32)%N)
    by apply shl32N_lt_two32.
  assert (Hmem : z_mem (x64_block_exec (pSHL d a imm) s) =
      x64_put (z_mem s) (x64_slot d)
        (shl32N (lget_regN (lp_reg L) a) (imm mod 32))).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, Hini. reflexivity. }
  assert (Hzf : z_zf (x64_block_exec (pSHL d a imm) s) =
      N.eqb (shl32N (lget_regN (lp_reg L) a) (imm mod 32)) 0%N).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, Hini. reflexivity. }
  assert (Hcf : z_cf (x64_block_exec (pSHL d a imm) s) = false)
    by (cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf]; reflexivity).
  change (Z64Rep
    (lset_word (lp_reg L) d
      (shl32N (lget_regN (lp_reg L) a) (imm mod 32)))
    (pack_k
      (N.eqb (shl32N (lget_regN (lp_reg L) a) (imm mod 32)) 0%N) false)
    (x64_block_exec (pSHL d a imm) s)).
  apply (Z64Rep_lset (lp_reg L) (lp_k L) s
    (x64_block_exec (pSHL d a imm) s) d
    (shl32N (lget_regN (lp_reg L) a) (imm mod 32))
    (N.eqb (shl32N (lget_regN (lp_reg L) a) (imm mod 32)) 0%N) false
    HrepKeep Hd Hvlt Hmem Hzf Hcf).
Qed.

Theorem x64_exec_SHR :
  forall tn L s d a imm,
    Z64Rep (lp_reg L) (lp_k L) s ->
    d < 16 -> a < 16 ->
    Z64Rep (lp_reg (lp_execN tn L (pSHR d a imm)))
           (lp_k (lp_execN tn L (pSHR d a imm)))
           (x64_block_exec (pSHR d a imm) s).
Proof.
  intros tn L s d a imm Hrep Hd Ha.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  assert (HA : mod32N (z_mem s (x64_slot a)) =
      lget_regN (lp_reg L) a).
  { rewrite (Hslot a Ha). apply mod32N_of_lt32. apply Hbound. exact Ha. }
  assert (Hini : N.to_nat (N.of_nat imm) = imm) by apply Nat2N.id.
  assert (Hvlt : (shr32N (lget_regN (lp_reg L) a) (imm mod 32) < 2 ^ 32)%N)
    by apply shr32N_lt_two32.
  assert (Hmem : z_mem (x64_block_exec (pSHR d a imm) s) =
      x64_put (z_mem s) (x64_slot d)
        (shr32N (lget_regN (lp_reg L) a) (imm mod 32))).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, Hini. reflexivity. }
  assert (Hzf : z_zf (x64_block_exec (pSHR d a imm) s) =
      N.eqb (shr32N (lget_regN (lp_reg L) a) (imm mod 32)) 0%N).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, Hini. reflexivity. }
  assert (Hcf : z_cf (x64_block_exec (pSHR d a imm) s) = false)
    by (cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf]; reflexivity).
  change (Z64Rep
    (lset_word (lp_reg L) d
      (shr32N (lget_regN (lp_reg L) a) (imm mod 32)))
    (pack_k
      (N.eqb (shr32N (lget_regN (lp_reg L) a) (imm mod 32)) 0%N) false)
    (x64_block_exec (pSHR d a imm) s)).
  apply (Z64Rep_lset (lp_reg L) (lp_k L) s
    (x64_block_exec (pSHR d a imm) s) d
    (shr32N (lget_regN (lp_reg L) a) (imm mod 32))
    (N.eqb (shr32N (lget_regN (lp_reg L) a) (imm mod 32)) 0%N) false
    HrepKeep Hd Hvlt Hmem Hzf Hcf).
Qed.

Theorem x64_exec_BOOL8 :
  forall tn L s d a b,
    Z64Rep (lp_reg L) (lp_k L) s ->
    d < 16 -> a < 16 -> b < 16 ->
    Z64Rep (lp_reg (lp_execN tn L (pBOOL 8 d a b)))
           (lp_k (lp_execN tn L (pBOOL 8 d a b)))
           (x64_block_exec (pBOOL 8 d a b) s).
Proof.
  intros tn L s d a b Hrep Hd Ha Hb.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  assert (HA : mod32N (z_mem s (x64_slot a)) =
      lget_regN (lp_reg L) a).
  { rewrite (Hslot a Ha). apply mod32N_of_lt32. apply Hbound. exact Ha. }
  assert (HB : mod32N (z_mem s (x64_slot b)) =
      lget_regN (lp_reg L) b).
  { rewrite (Hslot b Hb). apply mod32N_of_lt32. apply Hbound. exact Hb. }
  assert (Hvlt : (N.land (lget_regN (lp_reg L) a)
                          (lget_regN (lp_reg L) b) < 2 ^ 32)%N).
  { eapply N.le_lt_trans.
    - apply N.land_le_r.
    - apply Hbound. exact Hb. }
  assert (Hmem : z_mem (x64_block_exec (pBOOL 8 d a b) s) =
      x64_put (z_mem s) (x64_slot d)
        (N.land (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, HB. reflexivity. }
  assert (Hzf : z_zf (x64_block_exec (pBOOL 8 d a b) s) =
      N.eqb (N.land (lget_regN (lp_reg L) a)
                    (lget_regN (lp_reg L) b)) 0%N).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA, HB. reflexivity. }
  assert (Hcf : z_cf (x64_block_exec (pBOOL 8 d a b) s) = false)
    by (cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr z_mem z_eax z_ecx z_zf z_cf]; reflexivity).
  change (Z64Rep
    (lset_word (lp_reg L) d (bool_resN 8
      (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b)))
    (pack_k
      (N.eqb (bool_resN 8 (lget_regN (lp_reg L) a)
                           (lget_regN (lp_reg L) b)) 0%N) false)
    (x64_block_exec (pBOOL 8 d a b) s)).
  rewrite bool_resN_8_local.
  apply (Z64Rep_lset (lp_reg L) (lp_k L) s
    (x64_block_exec (pBOOL 8 d a b) s) d
    (N.land (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))
    (N.eqb (N.land (lget_regN (lp_reg L) a)
                   (lget_regN (lp_reg L) b)) 0%N) false
    HrepKeep Hd Hvlt Hmem Hzf Hcf).
Qed.

Print Assumptions x64_exec_MOVI.
Print Assumptions x64_exec_CMP.
Print Assumptions x64_exec_ADD.
Print Assumptions x64_exec_SUB.
Print Assumptions x64_exec_SHL.
Print Assumptions x64_exec_SHR.
Print Assumptions x64_exec_BOOL8.
