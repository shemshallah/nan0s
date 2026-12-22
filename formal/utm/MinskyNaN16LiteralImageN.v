(** * Tape-size-parameterized literal image builder

    [image_of_tape tape] is the unified image with the fixed code,
    control/table data and string blocks of [literal_image], and the
    tape block replaced by [tape].  Its length is
    [image_len_of (length tape)], and the memory record [mem_of_tape]
    reads back exactly the image words below that length under
    [mem_getN (length tape)].

    The concrete 4366-word image is the [N = 256] instance:
    [image_of_tape (firstn 256 (skipn 4096 literal_image)) =
    literal_image] and [mem_of_tape] specializes to [reset_mem]. *)

From Coq Require Import List Arith Bool Lia NArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralMemory LiteralImageData.

Open Scope nat_scope.

(** ** The parameterized image *)

Definition image_prefix : list N := firstn 4096 literal_image.
Definition image_suffix : list N := skipn 4352 literal_image.

Definition image_of_tape (tape : list N) : list N :=
  image_prefix ++ tape ++ image_suffix.

Definition literal_image_of := image_of_tape.

Definition mem_of_tape (tape : list N) : MemP :=
  {| mp_low := firstn 99 literal_image;
     mp_data := firstn 1477 (skipn 99 literal_image);
     mp_pad := firstn 2520 (skipn 1576 literal_image);
     mp_tape := tape;
     mp_str := skipn 4352 literal_image |}.

Lemma image_prefix_eq :
  image_prefix = firstn 4096 literal_image.
Proof. reflexivity. Qed.

Lemma image_suffix_eq :
  image_suffix = skipn 4352 literal_image.
Proof. reflexivity. Qed.

Lemma image_of_tape_unfold :
  forall tape,
    image_of_tape tape = image_prefix ++ tape ++ image_suffix.
Proof. intro tape. reflexivity. Qed.

Lemma image_prefix_length : length image_prefix = 4096.
Proof.
  rewrite image_prefix_eq. rewrite length_firstn, literal_image_4366.
  cbn. lia.
Qed.

Lemma image_suffix_length : length image_suffix = 14.
Proof.
  rewrite image_suffix_eq. rewrite length_skipn, literal_image_4366.
  cbn. lia.
Qed.

Lemma image_of_tape_length :
  forall tape,
    length (image_of_tape tape) = image_len_of (length tape).
Proof.
  intro tape.
  rewrite image_of_tape_unfold.
  unfold image_len_of, str_lo_of, tape_hi_of, tape_lo.
  rewrite !length_app, image_prefix_length, image_suffix_length.
  lia.
Qed.

Lemma image_prefix_nth :
  forall a,
    a < 4096 ->
    nth a image_prefix 0%N = nth a literal_image 0%N.
Proof.
  intros a Ha.
  rewrite image_prefix_eq.
  rewrite nth_firstn_lt by exact Ha.
  reflexivity.
Qed.

Lemma image_suffix_nth :
  forall k,
    nth k image_suffix 0%N =
    nth k (skipn 4352 literal_image) 0%N.
Proof.
  intro k. rewrite image_suffix_eq. reflexivity.
Qed.

(** Keep the concrete prefix/suffix opaque so later proofs do not
    normalize [firstn 4096 literal_image] in the kernel. *)
Opaque image_prefix image_suffix image_of_tape.

(** ** Word lookup in the built image *)

Lemma nth_image_of_tape_below :
  forall tape a,
    a < 4096 ->
    nth a (image_of_tape tape) 0%N = nth a literal_image 0%N.
Proof.
  intros tape a Ha.
  rewrite image_of_tape_unfold.
  rewrite app_nth1.
  2: { rewrite image_prefix_length. exact Ha. }
  apply image_prefix_nth. exact Ha.
Qed.

Lemma nth_image_of_tape_tape :
  forall tape i,
    i < length tape ->
    nth (4096 + i) (image_of_tape tape) 0%N = nth i tape 0%N.
Proof.
  intros tape i Hi.
  rewrite image_of_tape_unfold.
  rewrite app_nth2.
  2: { rewrite image_prefix_length. lia. }
  replace (4096 + i - length image_prefix) with i
    by (rewrite image_prefix_length; lia).
  rewrite app_nth1 by exact Hi.
  reflexivity.
Qed.

Lemma nth_image_of_tape_suffix :
  forall tape k,
    nth (4096 + length tape + k) (image_of_tape tape) 0%N =
    nth k (skipn 4352 literal_image) 0%N.
Proof.
  intros tape k.
  rewrite image_of_tape_unfold.
  rewrite app_nth2.
  2: { rewrite image_prefix_length. lia. }
  replace (4096 + length tape + k - length image_prefix)
    with (length tape + k)
    by (rewrite image_prefix_length; lia).
  rewrite app_nth2.
  2: lia.
  replace (length tape + k - length tape) with k by lia.
  rewrite image_suffix_nth.
  reflexivity.
Qed.

(** ** Memory well-formedness and lookup *)

Lemma MemP_wfN_mem_of_tape :
  forall tape, MemP_wfN (length tape) (mem_of_tape tape).
Proof.
  intro tape. unfold MemP_wfN, mem_of_tape.
  cbn [mp_low mp_data mp_pad mp_tape mp_str].
  repeat split;
    rewrite ?length_firstn, ?length_skipn, ?literal_image_4366;
    cbn; lia.
Qed.

Lemma mem_getN_mem_of_tape :
  forall tape a,
    a < image_len_of (length tape) ->
    mem_getN (length tape) (mem_of_tape tape) a =
    nth a (image_of_tape tape) 0%N.
Proof.
  intros tape a Ha.
  unfold mem_getN, mem_of_tape, str_lo_of, tape_hi_of, tape_lo,
    data_hi, code_hi, data_lo, pad_lo, pad_hi.
  cbn [mp_low mp_data mp_pad mp_tape mp_str].
  destruct (a <? 4096) eqn:E1.
  - apply Nat.ltb_lt in E1.
    destruct (a <? 1576) eqn:E2.
    + destruct (a <? 99) eqn:E3.
      * apply Nat.ltb_lt in E3.
        rewrite nth_firstn_lt by exact E3.
        rewrite (nth_image_of_tape_below tape a E1).
        reflexivity.
      * apply Nat.ltb_lt in E2. apply Nat.ltb_ge in E3.
        rewrite nth_firstn_lt by lia.
        rewrite nth_skipn.
        rewrite (nth_image_of_tape_below tape a E1).
        replace (99 + (a - 99)) with a by lia.
        reflexivity.
    + apply Nat.ltb_ge in E2.
      rewrite nth_firstn_lt by lia.
      rewrite nth_skipn.
      rewrite (nth_image_of_tape_below tape a E1).
      replace (1576 + (a - 1576)) with a by lia.
      reflexivity.
  - apply Nat.ltb_ge in E1.
    destruct (a <? 4096 + length tape) eqn:E5.
    + apply Nat.ltb_lt in E5.
      assert (Hi : a - 4096 < length tape) by lia.
      rewrite <- (nth_image_of_tape_tape tape (a - 4096) Hi).
      replace (4096 + (a - 4096)) with a by lia.
      reflexivity.
    + apply Nat.ltb_ge in E5.
      rewrite <- (nth_image_of_tape_suffix tape
        (a - (4096 + length tape))).
      replace (4096 + length tape + (a - (4096 + length tape)))
        with a by lia.
      reflexivity.
Qed.

Lemma mem_getN_image_of_tape :
  forall tape a,
    a < image_len_of (length tape) ->
    mem_getN (length tape) (mem_of_tape tape) a =
    nth a (image_of_tape tape) 0%N.
Proof. exact mem_getN_mem_of_tape. Qed.

(** ** The concrete N = 256 instance *)

Lemma mem_of_tape_reset :
  mem_of_tape (firstn 256 (skipn 4096 literal_image)) = reset_mem.
Proof. reflexivity. Qed.

Lemma image_of_tape_256 :
  image_of_tape (firstn 256 (skipn 4096 literal_image)) = literal_image.
Proof.
  rewrite image_of_tape_unfold, image_prefix_eq, image_suffix_eq.
  transitivity (firstn 4096 literal_image ++ skipn 4096 literal_image).
  - apply (@app_inv_head N (firstn 4096 literal_image)).
    rewrite <- (firstn_skipn 256 (skipn 4096 literal_image)) at 2.
    apply (@app_inv_head N (firstn 256 (skipn 4096 literal_image))).
    symmetry.
    rewrite skipn_skipn.
    replace (256 + 4096) with 4352 by lia.
    reflexivity.
  - symmetry. apply firstn_skipn.
Qed.

Lemma mem_get_image_of_tape_256 :
  forall tape,
    length tape = 256 ->
    forall a,
      a < 4366 ->
      mem_get (mem_of_tape tape) a = nth a (image_of_tape tape) 0%N.
Proof.
  intros tape Hlen a Ha.
  rewrite <- mem_getN_256.
  replace 256 with (length tape) by lia.
  apply mem_getN_mem_of_tape.
  rewrite Hlen, image_len_of_256. exact Ha.
Qed.

Print Assumptions image_of_tape_length.
Print Assumptions MemP_wfN_mem_of_tape.
Print Assumptions mem_getN_mem_of_tape.
Print Assumptions image_of_tape_256.
Print Assumptions mem_get_image_of_tape_256.
