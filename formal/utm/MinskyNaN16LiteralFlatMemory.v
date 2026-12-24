(** * Track D foundation: flat word memory and byte packing

    The literal executor stores memory as five contiguous blocks
    ([mp_low], [mp_data], [mp_pad], [mp_tape], [mp_str]).  An x86-64
    host sees one flat address space.  This module establishes the
    first Track D bridge:

    - [flat_wordsN] concatenates the five blocks in address order;
    - [flat_getN_mem_getN] proves that a flat lookup agrees with
      [mem_getN] at every in-image address;
    - [flat_wordsN_mem_setN] proves that [mem_setN] is exactly an
      in-place update of the flat word list;
    - [host_flat] packages a flat list as word-addressed host memory,
      with load/store agreement for [mem_getN]/[mem_setN];
    - [pack_word_le] / [unpack_word_le] fix the little-endian 64-bit
      byte packing and prove [unpack_word_le (pack_word_le w) =
      N.land w (N.ones 64)].
    - [read64_le] / [write64_le] operate on a flat byte list, and
      [X86State], [x86_load64] and [x86_store64] refine
      [mem_getN]/[mem_setN] under the aligned word-address convention.

    Arithmetic/branch x86 instruction semantics and the step-refinement
    compiler build on this file; no byte packing convention is left
    implicit. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralMemory MinskyNaN16LiteralDecode.

Open Scope nat_scope.

(** ** Flattening the five-block literal memory *)

Definition flat_wordsN (m : MemP) : list N :=
  ((((mp_low m ++ mp_data m) ++ mp_pad m) ++ mp_tape m) ++ mp_str m).

Definition flat_getN (m : MemP) (a : nat) : N :=
  nth a (flat_wordsN m) 0%N.

Lemma flat_nth_app_lt :
  forall (l1 l2 : list N) n,
    n < length l1 ->
    nth n (l1 ++ l2) 0%N = nth n l1 0%N.
Proof.
  intros l1. induction l1 as [|x xs IH]; intros l2 n Hn.
  - simpl in Hn. lia.
  - destruct n as [|n]; simpl in *.
    + reflexivity.
    + apply IH. lia.
Qed.

Lemma flat_nth_app_ge :
  forall (l1 l2 : list N) n,
    length l1 <= n ->
    nth n (l1 ++ l2) 0%N = nth (n - length l1) l2 0%N.
Proof.
  intros l1. induction l1 as [|x xs IH]; intros l2 n Hn.
  - simpl. replace (n - 0) with n by lia. reflexivity.
  - destruct n as [|n]; simpl in *.
    + lia.
    + apply IH. lia.
Qed.

Lemma flat_wordsN_length :
  forall tn m,
    MemP_wfN tn m ->
    length (flat_wordsN m) = image_len_of tn.
Proof.
  intros tn m (H1 & H2 & H3 & H4 & H5).
  unfold flat_wordsN, image_len_of, str_lo_of, tape_hi_of, tape_lo.
  repeat rewrite app_length.
  rewrite H1, H2, H3, H4, H5.
  lia.
Qed.

Lemma flat_getN_mem_getN :
  forall tn m a,
    MemP_wfN tn m ->
    a < image_len_of tn ->
    flat_getN m a = mem_getN tn m a.
Proof.
  intros tn m a Hwf Ha.
  destruct Hwf as (H1 & H2 & H3 & H4 & H5).
  unfold flat_getN, mem_getN, flat_wordsN.
  unfold image_len_of, str_lo_of, tape_hi_of,
    code_hi, data_lo, data_hi, pad_lo, pad_hi, tape_lo in *.
  destruct (a <? 4096) eqn:E1.
  - destruct (a <? 1576) eqn:E2.
    + destruct (a <? 99) eqn:E3.
      * apply Nat.ltb_lt in E3.
        repeat rewrite flat_nth_app_lt;
          try (rewrite ?app_length; lia).
      * apply Nat.ltb_ge in E3.
        apply Nat.ltb_lt in E2.
        rewrite (flat_nth_app_lt (((mp_low m ++ mp_data m) ++ mp_pad m)
          ++ mp_tape m) (mp_str m) a)
          by (rewrite ?app_length in *; lia).
        rewrite (flat_nth_app_lt ((mp_low m ++ mp_data m) ++ mp_pad m)
          (mp_tape m) a)
          by (rewrite ?app_length in *; lia).
        rewrite (flat_nth_app_lt (mp_low m ++ mp_data m) (mp_pad m) a)
          by (rewrite ?app_length in *; lia).
        rewrite (flat_nth_app_ge (mp_low m) (mp_data m) a) by lia.
        rewrite H1. try reflexivity.
    + apply Nat.ltb_ge in E2.
      apply Nat.ltb_lt in E1.
      rewrite (flat_nth_app_lt (((mp_low m ++ mp_data m) ++ mp_pad m)
        ++ mp_tape m) (mp_str m) a)
        by (rewrite ?app_length in *; lia).
      rewrite (flat_nth_app_lt ((mp_low m ++ mp_data m) ++ mp_pad m)
        (mp_tape m) a)
        by (rewrite ?app_length in *; lia).
      rewrite (flat_nth_app_ge (mp_low m ++ mp_data m) (mp_pad m) a)
        by (rewrite app_length in *; lia).
      rewrite !app_length, H1, H2. try reflexivity.
  - destruct (a <? 4096 + tn) eqn:E4.
    + apply Nat.ltb_lt in E4.
      apply Nat.ltb_ge in E1.
      rewrite (flat_nth_app_lt (((mp_low m ++ mp_data m) ++ mp_pad m)
        ++ mp_tape m) (mp_str m) a)
        by (rewrite ?app_length in *; lia).
      rewrite (flat_nth_app_ge ((mp_low m ++ mp_data m) ++ mp_pad m)
        (mp_tape m) a) by (rewrite ?app_length in *; lia).
      rewrite !app_length, H1, H2, H3.
      replace (a - (99 + 1477 + 2520)) with (a - 4096) by lia.
      reflexivity.
    + apply Nat.ltb_ge in E4.
      apply Nat.ltb_ge in E1.
      rewrite (flat_nth_app_ge (((mp_low m ++ mp_data m) ++ mp_pad m)
        ++ mp_tape m) (mp_str m) a)
        by (rewrite ?app_length in *; lia).
      rewrite !app_length, H1, H2, H3, H4.
      replace (a - ((99 + 1477 + 2520) + tn)) with (a - (4096 + tn)) by lia.
      reflexivity.
Qed.

(** ** Flat updates *)

Lemma lset_word_app_lt :
  forall (l1 l2 : list N) i v,
    i < length l1 ->
    lset_word (l1 ++ l2) i v = lset_word l1 i v ++ l2.
Proof.
  intros l1. induction l1 as [|x xs IH]; intros l2 i v Hi.
  - simpl in Hi. lia.
  - destruct i as [|i]; simpl in *.
    + reflexivity.
    + f_equal. apply IH. lia.
Qed.

Lemma lset_word_app_ge :
  forall (l1 l2 : list N) i v,
    length l1 <= i ->
    lset_word (l1 ++ l2) i v =
    l1 ++ lset_word l2 (i - length l1) v.
Proof.
  intros l1. induction l1 as [|x xs IH]; intros l2 i v Hi.
  - simpl. replace (i - 0) with i by lia. reflexivity.
  - destruct i as [|i]; simpl in *.
    + lia.
    + f_equal. apply IH. lia.
Qed.

Lemma lset_word_nested_code :
  forall A B C D E i v,
    i < length A ->
    lset_word ((((A ++ B) ++ C) ++ D) ++ E) i v =
    ((((lset_word A i v ++ B) ++ C) ++ D) ++ E).
Proof.
  intros A B C D E i v Hi.
  rewrite (lset_word_app_lt (((A ++ B) ++ C) ++ D) E i v)
    by (rewrite ?app_length in *; lia).
  rewrite (lset_word_app_lt ((A ++ B) ++ C) D i v)
    by (rewrite ?app_length in *; lia).
  rewrite (lset_word_app_lt (A ++ B) C i v)
    by (rewrite ?app_length in *; lia).
  rewrite (lset_word_app_lt A B i v) by exact Hi.
  reflexivity.
Qed.

Lemma lset_word_nested_data :
  forall A B C D E i v,
    length A <= i ->
    i < length (A ++ B) ->
    lset_word ((((A ++ B) ++ C) ++ D) ++ E) i v =
    ((((A ++ lset_word B (i - length A) v) ++ C) ++ D) ++ E).
Proof.
  intros A B C D E i v Hlo Hhi.
  rewrite (lset_word_app_lt (((A ++ B) ++ C) ++ D) E i v)
    by (rewrite ?app_length in *; lia).
  rewrite (lset_word_app_lt ((A ++ B) ++ C) D i v)
    by (rewrite ?app_length in *; lia).
  rewrite (lset_word_app_lt (A ++ B) C i v)
    by (rewrite ?app_length in *; lia).
  rewrite (lset_word_app_ge A B i v) by exact Hlo.
  reflexivity.
Qed.

Lemma lset_word_nested_pad :
  forall A B C D E i v,
    length (A ++ B) <= i ->
    i < length ((A ++ B) ++ C) ->
    lset_word ((((A ++ B) ++ C) ++ D) ++ E) i v =
    ((((A ++ B) ++ lset_word C (i - length (A ++ B)) v) ++ D) ++ E).
Proof.
  intros A B C D E i v Hlo Hhi.
  rewrite (lset_word_app_lt (((A ++ B) ++ C) ++ D) E i v)
    by (rewrite ?app_length in *; lia).
  rewrite (lset_word_app_lt ((A ++ B) ++ C) D i v)
    by (rewrite ?app_length in *; lia).
  rewrite (lset_word_app_ge (A ++ B) C i v) by exact Hlo.
  reflexivity.
Qed.

Lemma lset_word_nested_tape :
  forall A B C D E i v,
    length ((A ++ B) ++ C) <= i ->
    i < length (((A ++ B) ++ C) ++ D) ->
    lset_word ((((A ++ B) ++ C) ++ D) ++ E) i v =
    ((((A ++ B) ++ C) ++ lset_word D (i - length ((A ++ B) ++ C)) v) ++ E).
Proof.
  intros A B C D E i v Hlo Hhi.
  rewrite (lset_word_app_lt (((A ++ B) ++ C) ++ D) E i v)
    by (rewrite ?app_length in *; lia).
  rewrite (lset_word_app_ge ((A ++ B) ++ C) D i v) by exact Hlo.
  reflexivity.
Qed.

Lemma lset_word_nested_str :
  forall A B C D E i v,
    length (((A ++ B) ++ C) ++ D) <= i ->
    lset_word ((((A ++ B) ++ C) ++ D) ++ E) i v =
    ((((A ++ B) ++ C) ++ D) ++
     lset_word E (i - length (((A ++ B) ++ C) ++ D)) v).
Proof.
  intros A B C D E i v Hlo.
  apply lset_word_app_ge. exact Hlo.
Qed.

Lemma flat_wordsN_mem_setN :
  forall tn m a v,
    MemP_wfN tn m ->
    a < image_len_of tn ->
    flat_wordsN (mem_setN tn m a v) = lset_word (flat_wordsN m) a v.
Proof.
  intros tn m a v Hwf Ha.
  destruct Hwf as (H1 & H2 & H3 & H4 & H5).
  unfold flat_wordsN, mem_setN.
  unfold image_len_of, str_lo_of, tape_hi_of,
    code_hi, data_lo, data_hi, pad_lo, pad_hi, tape_lo in *.
  destruct (a <? 4096) eqn:E1.
  - destruct (a <? 1576) eqn:E2.
    + destruct (a <? 99) eqn:E3.
      * apply Nat.ltb_lt in E3.
        cbn [mp_low mp_data mp_pad mp_tape mp_str].
        symmetry. apply lset_word_nested_code. lia.
      * apply Nat.ltb_ge in E3.
        apply Nat.ltb_lt in E2.
        cbn [mp_low mp_data mp_pad mp_tape mp_str].
        rewrite <- H1.
        symmetry. apply lset_word_nested_data.
        -- lia.
        -- rewrite !app_length, H1, H2. lia.
    + apply Nat.ltb_ge in E2.
      apply Nat.ltb_lt in E1.
      cbn [mp_low mp_data mp_pad mp_tape mp_str].
      replace (a - 1576) with (a - length (mp_low m ++ mp_data m))
        by (rewrite app_length, H1, H2; reflexivity).
      symmetry. apply lset_word_nested_pad.
      -- rewrite !app_length, H1, H2. lia.
      -- rewrite !app_length, H1, H2, H3. lia.
  - destruct (a <? 4096 + tn) eqn:E4.
    + apply Nat.ltb_lt in E4.
      apply Nat.ltb_ge in E1.
      cbn [mp_low mp_data mp_pad mp_tape mp_str].
      replace (a - 4096) with (a - length ((mp_low m ++ mp_data m) ++ mp_pad m))
        by (rewrite !app_length, H1, H2, H3; reflexivity).
      symmetry. apply lset_word_nested_tape.
      -- rewrite !app_length, H1, H2, H3. lia.
      -- rewrite !app_length, H1, H2, H3, H4. lia.
    + apply Nat.ltb_ge in E4.
      apply Nat.ltb_ge in E1.
      cbn [mp_low mp_data mp_pad mp_tape mp_str].
      replace (a - (4096 + tn)) with
        (a - length (((mp_low m ++ mp_data m) ++ mp_pad m) ++ mp_tape m))
        by (rewrite !app_length, H1, H2, H3, H4; reflexivity).
      symmetry. apply lset_word_nested_str.
      rewrite !app_length, H1, H2, H3, H4. lia.
Qed.

(** ** Host word memory *)

Definition HostMem := nat -> N.

Definition host_flat (ws : list N) : HostMem :=
  fun a => nth a ws 0%N.

Definition host_load (mem : HostMem) (a : nat) : N := mem a.

Definition host_store (mem : HostMem) (a : nat) (v : N) : HostMem :=
  fun x => if Nat.eqb x a then v else mem x.

Lemma host_flat_lset :
  forall ws a v x,
    a < length ws ->
    host_flat (lset_word ws a v) x = host_store (host_flat ws) a v x.
Proof.
  intros ws a v x Ha.
  unfold host_flat, host_store.
  destruct (Nat.eqb x a) eqn:E.
  - apply Nat.eqb_eq in E. subst x.
    apply nth_lset_word_eq. exact Ha.
  - apply Nat.eqb_neq in E.
    apply nth_lset_word_neq. exact E.
Qed.

Lemma host_flat_mem_getN :
  forall tn m a,
    MemP_wfN tn m ->
    a < image_len_of tn ->
    host_load (host_flat (flat_wordsN m)) a = mem_getN tn m a.
Proof.
  intros tn m a Hwf Ha.
  unfold host_load, host_flat.
  apply flat_getN_mem_getN; assumption.
Qed.

Lemma host_flat_mem_setN :
  forall tn m a v x,
    MemP_wfN tn m ->
    a < image_len_of tn ->
    host_flat (flat_wordsN (mem_setN tn m a v)) x =
    host_store (host_flat (flat_wordsN m)) a v x.
Proof.
  intros tn m a v x Hwf Ha.
  rewrite flat_wordsN_mem_setN by assumption.
  apply host_flat_lset.
  rewrite (flat_wordsN_length tn m Hwf).
  exact Ha.
Qed.

(** ** Little-endian 64-bit word packing *)

Fixpoint pack_word_le_aux (n : nat) (w : N) : list N :=
  match n with
  | 0 => []
  | S k => N.land w 255%N :: pack_word_le_aux k (N.shiftr w 8)
  end.

Definition pack_word_le (w : N) : list N := pack_word_le_aux 8 w.

Fixpoint unpack_word_le (bs : list N) : N :=
  match bs with
  | [] => 0%N
  | b :: rest =>
      N.add (N.land b 255%N) (N.shiftl (unpack_word_le rest) 8)
  end.

Lemma pack_word_le_aux_length :
  forall n w,
    length (pack_word_le_aux n w) = n.
Proof.
  induction n as [|n IH]; intro w; simpl.
  - reflexivity.
  - rewrite IH. reflexivity.
Qed.

Lemma pack_word_le_length :
  forall w, length (pack_word_le w) = 8.
Proof.
  intro w. unfold pack_word_le. apply pack_word_le_aux_length.
Qed.

Lemma pack_word_le_byte_lt :
  forall w b,
    In b (pack_word_le w) ->
    (b < 256)%N.
Proof.
  intros w b Hin.
  assert (H : forall n x, In b (pack_word_le_aux n x) -> (b < 256)%N).
  { induction n as [|n IH]; intros x Hx; simpl in Hx.
    - contradiction.
    - destruct Hx as [Heq | Hrest].
      + subst b. eapply N.le_lt_trans.
        * apply N.land_le_r.
        * vm_compute. reflexivity.
      + apply (IH (N.shiftr x 8)). exact Hrest. }
  apply H with 8 w. exact Hin.
Qed.

Lemma N_land_255_to_nat :
  forall x,
    N.to_nat (N.land x 255%N) = N.to_nat x mod 256.
Proof.
  intro x.
  change (N.to_nat (N.land x (N.ones 8)) = N.to_nat x mod 2 ^ 8).
  rewrite N.land_ones.
  rewrite N2Nat.inj_mod.
  rewrite N2Nat.inj_pow.
  reflexivity.
Qed.

Lemma N_land_255_land_255 :
  forall w,
    N.land (N.land w 255%N) 255%N = N.land w 255%N.
Proof.
  intro w.
  change (N.land (N.land w (N.ones 8)) (N.ones 8) =
    N.land w (N.ones 8)).
  rewrite !N.land_ones.
  rewrite N.mod_mod by (vm_compute; discriminate).
  reflexivity.
Qed.

Lemma to_nat_shiftl_8 :
  forall x,
    N.to_nat (N.shiftl x 8) = N.to_nat x * 256.
Proof.
  intro x.
  rewrite N.shiftl_mul_pow2.
  rewrite N2Nat.inj_mul.
  rewrite N2Nat.inj_pow.
  change (N.to_nat x * 2 ^ 8 = N.to_nat x * 256).
  reflexivity.
Qed.

Lemma to_nat_shiftr_8 :
  forall x,
    N.to_nat (N.shiftr x 8) = N.to_nat x / 256.
Proof.
  intro x.
  rewrite N.shiftr_div_pow2.
  rewrite N2Nat.inj_div.
  rewrite N2Nat.inj_pow.
  change (N.to_nat x / 2 ^ 8 = N.to_nat x / 256).
  reflexivity.
Qed.

Lemma nat_mod_base256_decomp :
  forall w n,
    w mod 256 + (w / 256 mod 256 ^ n) * 256 =
    w mod (256 * 256 ^ n).
Proof.
  intros w n.
  set (M := 256 ^ n).
  assert (HMpos : 0 < M).
  { subst M.
    assert (Hnz : 256 ^ n <> 0) by (apply Nat.pow_nonzero; lia).
    lia. }
  set (q := w / 256).
  set (r := w mod 256).
  set (rem := q mod M).
  assert (Hq : w = 256 * q + r).
  { subst q r. apply Nat.div_mod. lia. }
  set (Q := q / M).
  assert (Hq2 : q = M * Q + rem).
  { subst Q rem. apply Nat.div_mod. lia. }
  change (r + rem * 256 = w mod (256 * M)).
  rewrite Hq.
  rewrite Hq2.
  replace (256 * (M * Q + rem) + r)
    with ((r + rem * 256) + Q * (256 * M)) by nia.
  rewrite (Nat.mod_add (r + rem * 256) Q (256 * M)) by lia.
  symmetry. apply Nat.mod_small.
  assert (Hr : r < 256) by (subst r; apply Nat.mod_upper_bound; lia).
  assert (Hqm : rem < M) by (subst rem; apply Nat.mod_upper_bound; lia).
  nia.
Qed.

Lemma pow2_8_mul :
  forall n,
    2 ^ (8 * n) = 256 ^ n.
Proof.
  intro n.
  change (2 ^ (8 * n) = (2 ^ 8) ^ n).
  first [rewrite Nat.pow_mul_r | rewrite <- Nat.pow_mul_r].
  reflexivity.
Qed.

Lemma to_nat_unpack_pack_aux :
  forall n w,
    N.to_nat (unpack_word_le (pack_word_le_aux n w)) =
    N.to_nat w mod 256 ^ n.
Proof.
  induction n as [|n IH]; intro w.
  - cbn. symmetry. exact (@Nat.mod_1_r (N.to_nat w)).
  - cbn [pack_word_le_aux unpack_word_le].
    rewrite N_land_255_land_255.
    rewrite N2Nat.inj_add.
    rewrite N_land_255_to_nat.
    rewrite to_nat_shiftl_8.
    rewrite IH.
    rewrite to_nat_shiftr_8.
    assert (Hpow : 256 ^ S n = 256 * 256 ^ n).
    { cbn [Nat.pow]. first [reflexivity | rewrite Nat.mul_comm; reflexivity]. }
    rewrite Hpow.
    apply nat_mod_base256_decomp.
Qed.

Lemma unpack_pack_word_le :
  forall w,
    unpack_word_le (pack_word_le w) = N.land w (N.ones 64).
Proof.
  intro w.
  apply N2Nat.inj.
  unfold pack_word_le.
  rewrite to_nat_unpack_pack_aux.
  rewrite N.land_ones.
  rewrite N2Nat.inj_mod.
  rewrite N2Nat.inj_pow.
  rewrite <- pow2_8_mul.
  cbn [N.to_nat].
  reflexivity.
Qed.

(** ** Flattened byte image *)

Definition flat_bytes (ws : list N) : list N :=
  concat (map pack_word_le ws).

Lemma flat_bytes_length :
  forall ws,
    length (flat_bytes ws) = 8 * length ws.
Proof.
  intro ws. unfold flat_bytes.
  induction ws as [|w rest IH].
  - reflexivity.
  - change (length (pack_word_le w ++ concat (map pack_word_le rest)) =
      8 * S (length rest)).
    rewrite app_length, pack_word_le_length, IH.
    simpl. lia.
Qed.

(** ** Byte-addressed host memory *)

Definition ByteMem := list N.

Definition byte_at (bs : ByteMem) (addr : nat) : N :=
  N.land (nth addr bs 0%N) 255%N.

Lemma skipn_app_ge :
  forall (l1 l2 : list N) n,
    length l1 <= n ->
    skipn n (l1 ++ l2) = skipn (n - length l1) l2.
Proof.
  intros l1. induction l1 as [|x xs IH]; intros l2 n Hn.
  - simpl. replace (n - 0) with n by lia. reflexivity.
  - destruct n as [|n]; simpl in *.
    + lia.
    + apply IH. lia.
Qed.

Lemma firstn_app_length :
  forall (l1 l2 : list N),
    firstn (length l1) (l1 ++ l2) = l1.
Proof.
  intros l1 l2. induction l1 as [|x xs IH]; simpl.
  - reflexivity.
  - rewrite IH. reflexivity.
Qed.

Lemma firstn_pack_word_le_app :
  forall w rest,
    firstn 8 (pack_word_le w ++ rest) = pack_word_le w.
Proof.
  intros w rest.
  rewrite <- (pack_word_le_length w) at 1.
  apply firstn_app_length.
Qed.

Lemma firstn_length_le_local :
  forall (l : list N) n,
    n <= length l ->
    length (firstn n l) = n.
Proof.
  induction l as [|x xs IH]; intros n Hn.
  - simpl in Hn. assert (n = 0) by lia. subst n. reflexivity.
  - destruct n as [|n]; simpl in *.
    + reflexivity.
    + rewrite IH; lia.
Qed.

Lemma firstn_skipn_flat_bytes :
  forall ws a,
    a < length ws ->
    firstn 8 (skipn (8 * a) (flat_bytes ws)) =
    pack_word_le (nth a ws 0%N).
Proof.
  intros ws. induction ws as [|w rest IH]; intros a Ha.
  - simpl in Ha; lia.
  - destruct a as [|a].
    + change (firstn 8 (pack_word_le w ++ flat_bytes rest) =
        pack_word_le w).
      apply firstn_pack_word_le_app.
    + replace (8 * S a) with (8 + 8 * a) by lia.
      change (firstn 8 (skipn (8 + 8 * a)
        (pack_word_le w ++ flat_bytes rest)) =
        pack_word_le (nth a rest 0%N)).
      rewrite (skipn_app_ge (pack_word_le w) (flat_bytes rest)
        (8 + 8 * a)) by (rewrite pack_word_le_length; lia).
      replace (8 + 8 * a - length (pack_word_le w)) with (8 * a)
        by (rewrite pack_word_le_length; lia).
      apply IH. simpl in Ha; lia.
Qed.

Definition read64_le (bs : ByteMem) (addr : nat) : N :=
  unpack_word_le (firstn 8 (skipn addr bs)).

Definition write64_le (bs : ByteMem) (addr : nat) (w : N) : ByteMem :=
  firstn addr bs ++ pack_word_le w ++ skipn (addr + 8) bs.

Lemma read64_le_flat_bytes :
  forall ws a,
    a < length ws ->
    read64_le (flat_bytes ws) (8 * a) =
    N.land (nth a ws 0%N) (N.ones 64).
Proof.
  intros ws a Ha.
  unfold read64_le.
  rewrite firstn_skipn_flat_bytes by exact Ha.
  apply unpack_pack_word_le.
Qed.

Lemma read64_le_write64_le :
  forall bs addr w,
    addr + 8 <= length bs ->
    read64_le (write64_le bs addr w) addr =
    N.land w (N.ones 64).
Proof.
  intros bs addr w Hle.
  unfold read64_le, write64_le.
  rewrite (skipn_app_ge (firstn addr bs)
    (pack_word_le w ++ skipn (addr + 8) bs) addr)
    by (rewrite firstn_length_le_local; lia).
  replace (addr - length (firstn addr bs)) with 0
    by (rewrite firstn_length_le_local; lia).
  change (unpack_word_le
    (firstn 8 (pack_word_le w ++ skipn (addr + 8) bs)) =
    N.land w (N.ones 64)).
  rewrite firstn_pack_word_le_app.
  apply unpack_pack_word_le.
Qed.

Definition word64 (v : N) : N := N.land v (N.ones 64).

Lemma firstn_app_ge :
  forall (l1 l2 : list N) n,
    length l1 <= n ->
    firstn n (l1 ++ l2) = l1 ++ firstn (n - length l1) l2.
Proof.
  intros l1. induction l1 as [|x xs IH]; intros l2 n Hn.
  - simpl. replace (n - 0) with n by lia. reflexivity.
  - destruct n as [|n]; simpl in *.
    + lia.
    + f_equal. apply IH. lia.
Qed.

Lemma write64_le_flat_bytes_lset :
  forall ws a v,
    a < length ws ->
    write64_le (flat_bytes ws) (8 * a) (word64 v) =
    flat_bytes (lset_word ws a (word64 v)).
Proof.
  intros ws. induction ws as [|w rest IH]; intros a v Ha.
  - simpl in Ha; lia.
  - destruct a as [|a].
    + change (write64_le (pack_word_le w ++ flat_bytes rest) (8 * 0)
        (word64 v) = pack_word_le (word64 v) ++ flat_bytes rest).
      unfold write64_le.
      change ([] ++ pack_word_le (word64 v) ++
        skipn 8 (pack_word_le w ++ flat_bytes rest) =
        pack_word_le (word64 v) ++ flat_bytes rest).
      rewrite (skipn_app_ge (pack_word_le w) (flat_bytes rest) 8)
        by (rewrite pack_word_le_length; lia).
      replace (8 - length (pack_word_le w)) with 0
        by (rewrite pack_word_le_length; reflexivity).
      reflexivity.
    + assert (Ha' : a < length rest) by (simpl in Ha; lia).
      replace (8 * S a) with (8 + 8 * a) by lia.
      change (write64_le (pack_word_le w ++ flat_bytes rest)
        (8 + 8 * a) (word64 v) =
        pack_word_le w ++ flat_bytes (lset_word rest a (word64 v))).
      unfold write64_le.
      rewrite (firstn_app_ge (pack_word_le w) (flat_bytes rest)
        (8 + 8 * a)) by (rewrite pack_word_le_length; lia).
      replace (8 + 8 * a - length (pack_word_le w)) with (8 * a)
        by (rewrite pack_word_le_length; lia).
      rewrite (skipn_app_ge (pack_word_le w) (flat_bytes rest)
        ((8 + 8 * a) + 8)) by (rewrite pack_word_le_length; lia).
      replace ((8 + 8 * a) + 8 - length (pack_word_le w))
        with (8 * a + 8) by (rewrite pack_word_le_length; lia).
      rewrite <- (IH a v Ha').
      unfold write64_le.
      rewrite <- app_assoc. reflexivity.
Qed.

Lemma word64_idem :
  forall v, word64 (word64 v) = word64 v.
Proof.
  intro v. unfold word64.
  rewrite !N.land_ones.
  rewrite N.mod_mod by (vm_compute; discriminate).
  reflexivity.
Qed.

(** ** Word-level x86 memory state *)

Record X86State := {
  x_pc : nat;
  x_reg : nat -> N;
  x_mem : ByteMem;
  x_zf : bool;
  x_cf : bool;
  x_sf : bool;
  x_halted : bool
}.

Definition x86_reg64 (st : X86State) (r : nat) : N :=
  word64 (x_reg st r).

Definition x86_addr (st : X86State) (base disp : nat) : nat :=
  N.to_nat (x86_reg64 st base) + disp.

Definition x86_load64
    (st : X86State) (d base disp : nat) : X86State :=
  let addr := x86_addr st base disp in
  {| x_pc := S (x_pc st);
     x_reg := fun i => if Nat.eqb i d
                       then word64 (read64_le (x_mem st) addr)
                       else x_reg st i;
     x_mem := x_mem st;
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Definition x86_store64
    (st : X86State) (base disp s : nat) : X86State :=
  let addr := x86_addr st base disp in
  {| x_pc := S (x_pc st);
     x_reg := x_reg st;
     x_mem := write64_le (x_mem st) addr (x86_reg64 st s);
     x_zf := x_zf st;
     x_cf := x_cf st;
     x_sf := x_sf st;
     x_halted := x_halted st |}.

Lemma x86_reg64_load64_eq :
  forall st d base disp,
    x86_reg64 (x86_load64 st d base disp) d =
    word64 (read64_le (x_mem st) (x86_addr st base disp)).
Proof.
  intros st d base disp.
  unfold x86_reg64, x86_load64. cbn [x_reg x_mem].
  rewrite Nat.eqb_refl.
  apply word64_idem.
Qed.

Lemma read64_le_flat_mem_getN :
  forall tn m a,
    MemP_wfN tn m ->
    a < image_len_of tn ->
    read64_le (flat_bytes (flat_wordsN m)) (8 * a) =
    N.land (mem_getN tn m a) (N.ones 64).
Proof.
  intros tn m a Hwf Ha.
  rewrite read64_le_flat_bytes.
  2: { rewrite (flat_wordsN_length tn m Hwf). exact Ha. }
  change (N.land (flat_getN m a) (N.ones 64) =
    N.land (mem_getN tn m a) (N.ones 64)).
  rewrite (flat_getN_mem_getN tn m a Hwf Ha).
  reflexivity.
Qed.

Lemma x86_load64_mem_getN :
  forall tn m st d base a,
    MemP_wfN tn m ->
    a < image_len_of tn ->
    x_mem st = flat_bytes (flat_wordsN m) ->
    x86_reg64 st base = N.of_nat (8 * a) ->
    x86_reg64 (x86_load64 st d base 0) d =
    N.land (mem_getN tn m a) (N.ones 64).
Proof.
  intros tn m st d base a Hwf Ha Hmem Hbase.
  rewrite x86_reg64_load64_eq.
  unfold x86_addr.
  rewrite Hbase, Nat2N.id, Nat.add_0_r.
  rewrite Hmem.
  change (word64 (read64_le (flat_bytes (flat_wordsN m)) (8 * a)) =
    word64 (mem_getN tn m a)).
  rewrite (read64_le_flat_mem_getN tn m a Hwf Ha).
  apply word64_idem.
Qed.

Lemma x86_store64_mem_flat_words :
  forall tn m st base s a,
    MemP_wfN tn m ->
    a < image_len_of tn ->
    x_mem st = flat_bytes (flat_wordsN m) ->
    x86_reg64 st base = N.of_nat (8 * a) ->
    x_mem (x86_store64 st base 0 s) =
    flat_bytes (flat_wordsN (mem_setN tn m a (x86_reg64 st s))).
Proof.
  intros tn m st base s a Hwf Ha Hmem Hbase.
  unfold x86_store64. cbn [x_mem].
  unfold x86_addr.
  rewrite Hbase, Nat2N.id, Nat.add_0_r.
  rewrite Hmem.
  change (write64_le (flat_bytes (flat_wordsN m)) (8 * a)
      (word64 (x_reg st s)) =
    flat_bytes (flat_wordsN (mem_setN tn m a (word64 (x_reg st s))))).
  rewrite (write64_le_flat_bytes_lset (flat_wordsN m) a (x_reg st s)).
  2: { rewrite (flat_wordsN_length tn m Hwf). exact Ha. }
  rewrite <- (flat_wordsN_mem_setN tn m a (word64 (x_reg st s)) Hwf Ha).
  reflexivity.
Qed.

Print Assumptions flat_getN_mem_getN.
Print Assumptions flat_wordsN_mem_setN.
Print Assumptions host_flat_mem_getN.
Print Assumptions host_flat_mem_setN.
Print Assumptions unpack_pack_word_le.
Print Assumptions flat_bytes_length.
Print Assumptions read64_le_flat_bytes.
Print Assumptions read64_le_write64_le.
Print Assumptions write64_le_flat_bytes_lset.
Print Assumptions x86_load64_mem_getN.
Print Assumptions read64_le_flat_mem_getN.
Print Assumptions x86_store64_mem_flat_words.
