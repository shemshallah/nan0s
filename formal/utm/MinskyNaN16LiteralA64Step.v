(** * Fetch/decode/execute loop for the seeded AArch64 subset

    Adds a 32-bit little-endian instruction fetch from byte memory, a
    PC-indexed decode/execute step, and concrete smoke runs over the
    first two instructions of the draft AArch64 stream. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralA64Asm
  MinskyNaN16LiteralA64Decode MinskyNaN16LiteralA64Exec
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralDecode.

Open Scope N_scope.

Definition a64_byte (mem : N -> N) (a : N) : N :=
  N.land (mem a) 0xFF%N.

Definition a64_fetch32 (mem : N -> N) (a : N) : N :=
  unpack_word_le
    [a64_byte mem a;
     a64_byte mem (N.add a 1%N);
     a64_byte mem (N.add a 2%N);
     a64_byte mem (N.add a 3%N)].

Definition a64_fetch_instr (s : A64State) : option A64Instr :=
  a64_decode_word (a64_fetch32 (a64_mem s) (a64_pc s)).

Definition a64_is_control (i : A64Instr) : bool :=
  match i with
  | a64_br _ => true
  | a64_blr _ => true
  | a64_b _ => true
  | a64_bl _ => true
  | a64_cbz_w _ _ => true
  | a64_cbnz_w _ _ => true
  | a64_cbz_x _ _ => true
  | a64_cbnz_x _ _ => true
  | a64_b_cond _ _ => true
  | a64_wfi => true
  | a64_ret => true
  | _ => false
  end.

Definition a64_step (s : A64State) : A64State :=
  if a64_halted s
  then s
  else
    match a64_fetch_instr s with
    | Some i =>
        let s' := a64_exec i s in
        if a64_is_control i
        then s'
        else a64_set_pc s' (N.add (a64_pc s) 4%N)
    | None => s
    end.

Fixpoint a64_run (fuel : nat) (s : A64State) : A64State :=
  match fuel with
  | 0%nat => s
  | S k => a64_run k (a64_step s)
  end.

Definition a64_load_bytes (bs : list N) : N -> N :=
  fun a => nth (N.to_nat a) bs 0%N.

Definition a64_state_with_reg_pc
    (mem : N -> N) (r : nat) (v pc : N) : A64State :=
  {| a64_reg := fun i => if Nat.eqb i r then v else 0%N;
     a64_mem := mem;
     a64_pc := pc;
     a64_zf := false;
     a64_cf := false;
     a64_nf := false;
     a64_vf := false;
     a64_cntfrq := 0%N;
     a64_cntvct := 0%N;
     a64_halted := false;
     a64_out := [] |}.

Definition a64_state_of_mem (mem : N -> N) : A64State :=
  {| a64_reg := fun _ => 0%N;
     a64_mem := mem;
     a64_pc := 0%N;
     a64_zf := false;
     a64_cf := false;
     a64_nf := false;
     a64_vf := false;
     a64_cntfrq := 0%N;
     a64_cntvct := 0%N;
     a64_halted := false;
     a64_out := [] |}.

Lemma a64_load_bytes4_0 :
  forall a b c d,
    a64_load_bytes [a; b; c; d] 0%N = a.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes4_1 :
  forall a b c d,
    a64_load_bytes [a; b; c; d] 1%N = b.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes4_2 :
  forall a b c d,
    a64_load_bytes [a; b; c; d] 2%N = c.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes4_3 :
  forall a b c d,
    a64_load_bytes [a; b; c; d] 3%N = d.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_byte_le32_0 :
  forall w,
    a64_byte (a64_load_bytes (a64_le32 w)) 0%N = N.land w 255%N.
Proof.
  intro w.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux].
  rewrite a64_load_bytes4_0.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_1 :
  forall w,
    a64_byte (a64_load_bytes (a64_le32 w)) 1%N =
    N.land (N.shiftr w 8) 255%N.
Proof.
  intro w.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux].
  rewrite a64_load_bytes4_1.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_2 :
  forall w,
    a64_byte (a64_load_bytes (a64_le32 w)) 2%N =
    N.land (N.shiftr (N.shiftr w 8) 8) 255%N.
Proof.
  intro w.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux].
  rewrite a64_load_bytes4_2.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_3 :
  forall w,
    a64_byte (a64_load_bytes (a64_le32 w)) 3%N =
    N.land (N.shiftr (N.shiftr (N.shiftr w 8) 8) 8) 255%N.
Proof.
  intro w.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux].
  rewrite a64_load_bytes4_3.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma unpack_pack_word_le_32 :
  forall w,
    unpack_word_le (pack_word_le_aux 4 w) = N.land w 0xFFFFFFFF%N.
Proof.
  intro w.
  change (unpack_word_le (pack_word_le_aux 4 w) =
          N.land w (N.ones 32)).
  apply N2Nat.inj.
  rewrite to_nat_unpack_pack_aux.
  rewrite N.land_ones.
  rewrite N2Nat.inj_mod.
  rewrite N2Nat.inj_pow.
  rewrite <- pow2_8_mul.
  cbn [N.to_nat].
  reflexivity.
Qed.

Lemma a64_fetch32_le32 :
  forall w,
    a64_fetch32 (a64_load_bytes (a64_le32 w)) 0%N =
    N.land w 0xFFFFFFFF%N.
Proof.
  intro w.
  unfold a64_fetch32.
  cbn [N.add].
  rewrite a64_byte_le32_0.
  rewrite a64_byte_le32_1.
  rewrite a64_byte_le32_2.
  rewrite a64_byte_le32_3.
  change (unpack_word_le (pack_word_le_aux 4 w) = N.land w 0xFFFFFFFF%N).
  apply unpack_pack_word_le_32.
Qed.

Lemma a64_load_bytes4tail_0 :
  forall a b c d rest,
    a64_load_bytes (a :: b :: c :: d :: rest) 0%N = a.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes4tail_1 :
  forall a b c d rest,
    a64_load_bytes (a :: b :: c :: d :: rest) 1%N = b.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes4tail_2 :
  forall a b c d rest,
    a64_load_bytes (a :: b :: c :: d :: rest) 2%N = c.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes4tail_3 :
  forall a b c d rest,
    a64_load_bytes (a :: b :: c :: d :: rest) 3%N = d.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes8_4 :
  forall a b c d e f g h rest,
    a64_load_bytes (a :: b :: c :: d :: e :: f :: g :: h :: rest)
      4%N = e.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes8_5 :
  forall a b c d e f g h rest,
    a64_load_bytes (a :: b :: c :: d :: e :: f :: g :: h :: rest)
      5%N = f.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes8_6 :
  forall a b c d e f g h rest,
    a64_load_bytes (a :: b :: c :: d :: e :: f :: g :: h :: rest)
      6%N = g.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes8_7 :
  forall a b c d e f g h rest,
    a64_load_bytes (a :: b :: c :: d :: e :: f :: g :: h :: rest)
      7%N = h.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_byte_le32_append_0 :
  forall w rest,
    a64_byte (a64_load_bytes (a64_le32 w ++ rest)) 0%N =
    N.land w 255%N.
Proof.
  intros w rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes4tail_0.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_append_1 :
  forall w rest,
    a64_byte (a64_load_bytes (a64_le32 w ++ rest)) 1%N =
    N.land (N.shiftr w 8) 255%N.
Proof.
  intros w rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes4tail_1.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_append_2 :
  forall w rest,
    a64_byte (a64_load_bytes (a64_le32 w ++ rest)) 2%N =
    N.land (N.shiftr (N.shiftr w 8) 8) 255%N.
Proof.
  intros w rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes4tail_2.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_append_3 :
  forall w rest,
    a64_byte (a64_load_bytes (a64_le32 w ++ rest)) 3%N =
    N.land (N.shiftr (N.shiftr (N.shiftr w 8) 8) 8) 255%N.
Proof.
  intros w rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes4tail_3.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_second_0 :
  forall w1 w2 rest,
    a64_byte (a64_load_bytes
      (a64_le32 w1 ++ a64_le32 w2 ++ rest)) 4%N =
    N.land w2 255%N.
Proof.
  intros w1 w2 rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes8_4.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_second_1 :
  forall w1 w2 rest,
    a64_byte (a64_load_bytes
      (a64_le32 w1 ++ a64_le32 w2 ++ rest)) 5%N =
    N.land (N.shiftr w2 8) 255%N.
Proof.
  intros w1 w2 rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes8_5.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_second_2 :
  forall w1 w2 rest,
    a64_byte (a64_load_bytes
      (a64_le32 w1 ++ a64_le32 w2 ++ rest)) 6%N =
    N.land (N.shiftr (N.shiftr w2 8) 8) 255%N.
Proof.
  intros w1 w2 rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes8_6.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_second_3 :
  forall w1 w2 rest,
    a64_byte (a64_load_bytes
      (a64_le32 w1 ++ a64_le32 w2 ++ rest)) 7%N =
    N.land (N.shiftr (N.shiftr (N.shiftr w2 8) 8) 8) 255%N.
Proof.
  intros w1 w2 rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes8_7.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_fetch32_append_left :
  forall w rest,
    a64_fetch32 (a64_load_bytes (a64_le32 w ++ rest)) 0%N =
    N.land w 0xFFFFFFFF%N.
Proof.
  intros w rest.
  unfold a64_fetch32.
  cbn [N.add].
  rewrite a64_byte_le32_append_0.
  rewrite a64_byte_le32_append_1.
  rewrite a64_byte_le32_append_2.
  rewrite a64_byte_le32_append_3.
  change (unpack_word_le (pack_word_le_aux 4 w) =
          N.land w 0xFFFFFFFF%N).
  apply unpack_pack_word_le_32.
Qed.

Lemma a64_fetch32_append_second :
  forall w1 w2 rest,
    a64_fetch32
      (a64_load_bytes (a64_le32 w1 ++ a64_le32 w2 ++ rest)) 4%N =
    N.land w2 0xFFFFFFFF%N.
Proof.
  intros w1 w2 rest.
  unfold a64_fetch32.
  cbn [N.add].
  rewrite a64_byte_le32_second_0.
  rewrite a64_byte_le32_second_1.
  rewrite a64_byte_le32_second_2.
  rewrite a64_byte_le32_second_3.
  change (unpack_word_le (pack_word_le_aux 4 w2) =
          N.land w2 0xFFFFFFFF%N).
  apply unpack_pack_word_le_32.
Qed.

Lemma a64_fetch_instr_program2_zero :
  forall i j rest,
    a64_fetch_instr
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode i ++ a64_encode j ++ rest))
        0 0%N 0%N) =
    a64_decode_word (a64_word i).
Proof.
  intros i j rest.
  change (a64_decode_word
    (a64_fetch32
      (a64_load_bytes
        (a64_le32 (a64_word i) ++ a64_le32 (a64_word j) ++ rest))
      0%N) =
    a64_decode_word (a64_word i)).
  rewrite a64_fetch32_append_left.
  apply a64_decode_word_mask32.
Qed.

Lemma a64_fetch_instr_program2_four :
  forall i j rest,
    a64_fetch_instr
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode i ++ a64_encode j ++ rest))
        0 0%N 4%N) =
    a64_decode_word (a64_word j).
Proof.
  intros i j rest.
  change (a64_decode_word
    (a64_fetch32
      (a64_load_bytes
        (a64_le32 (a64_word i) ++ a64_le32 (a64_word j) ++ rest))
      4%N) =
    a64_decode_word (a64_word j)).
  rewrite a64_fetch32_append_second.
  apply a64_decode_word_mask32.
Qed.

Lemma a64_load_bytes12_8 :
  forall a b c d e f g h i j k l rest,
    a64_load_bytes
      (a :: b :: c :: d :: e :: f :: g :: h ::
       i :: j :: k :: l :: rest) 8%N = i.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes12_9 :
  forall a b c d e f g h i j k l rest,
    a64_load_bytes
      (a :: b :: c :: d :: e :: f :: g :: h ::
       i :: j :: k :: l :: rest) 9%N = j.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes12_10 :
  forall a b c d e f g h i j k l rest,
    a64_load_bytes
      (a :: b :: c :: d :: e :: f :: g :: h ::
       i :: j :: k :: l :: rest) 10%N = k.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_load_bytes12_11 :
  forall a b c d e f g h i j k l rest,
    a64_load_bytes
      (a :: b :: c :: d :: e :: f :: g :: h ::
       i :: j :: k :: l :: rest) 11%N = l.
Proof. intros. vm_compute. reflexivity. Qed.

Lemma a64_byte_le32_third_0 :
  forall w1 w2 w3 rest,
    a64_byte (a64_load_bytes
      (a64_le32 w1 ++ a64_le32 w2 ++ a64_le32 w3 ++ rest)) 8%N =
    N.land w3 255%N.
Proof.
  intros w1 w2 w3 rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes12_8.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_third_1 :
  forall w1 w2 w3 rest,
    a64_byte (a64_load_bytes
      (a64_le32 w1 ++ a64_le32 w2 ++ a64_le32 w3 ++ rest)) 9%N =
    N.land (N.shiftr w3 8) 255%N.
Proof.
  intros w1 w2 w3 rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes12_9.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_third_2 :
  forall w1 w2 w3 rest,
    a64_byte (a64_load_bytes
      (a64_le32 w1 ++ a64_le32 w2 ++ a64_le32 w3 ++ rest)) 10%N =
    N.land (N.shiftr (N.shiftr w3 8) 8) 255%N.
Proof.
  intros w1 w2 w3 rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes12_10.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_byte_le32_third_3 :
  forall w1 w2 w3 rest,
    a64_byte (a64_load_bytes
      (a64_le32 w1 ++ a64_le32 w2 ++ a64_le32 w3 ++ rest)) 11%N =
    N.land (N.shiftr (N.shiftr (N.shiftr w3 8) 8) 8) 255%N.
Proof.
  intros w1 w2 w3 rest.
  unfold a64_byte, a64_le32.
  cbn [pack_word_le_aux app].
  rewrite a64_load_bytes12_11.
  rewrite N_land_255_land_255.
  reflexivity.
Qed.

Lemma a64_fetch32_append_third :
  forall w1 w2 w3 rest,
    a64_fetch32
      (a64_load_bytes
        (a64_le32 w1 ++ a64_le32 w2 ++ a64_le32 w3 ++ rest)) 8%N =
    N.land w3 0xFFFFFFFF%N.
Proof.
  intros w1 w2 w3 rest.
  unfold a64_fetch32.
  cbn [N.add].
  rewrite a64_byte_le32_third_0.
  rewrite a64_byte_le32_third_1.
  rewrite a64_byte_le32_third_2.
  rewrite a64_byte_le32_third_3.
  change (unpack_word_le (pack_word_le_aux 4 w3) =
          N.land w3 0xFFFFFFFF%N).
  apply unpack_pack_word_le_32.
Qed.

Lemma a64_fetch_instr_program3_eight :
  forall i j k rest,
    a64_fetch_instr
      (a64_state_with_reg_pc
        (a64_load_bytes
          (a64_encode i ++ a64_encode j ++ a64_encode k ++ rest))
        0 0%N 8%N) =
    a64_decode_word (a64_word k).
Proof.
  intros i j k rest.
  change (a64_decode_word
    (a64_fetch32
      (a64_load_bytes
        (a64_le32 (a64_word i) ++ a64_le32 (a64_word j) ++
         a64_le32 (a64_word k) ++ rest))
      8%N) =
    a64_decode_word (a64_word k)).
  rewrite a64_fetch32_append_third.
  apply a64_decode_word_mask32.
Qed.

Lemma a64_fetch_instr_mem_pc0 :
  forall s i,
    a64_pc s = 0%N ->
    a64_mem s = a64_load_bytes (a64_encode i) ->
    a64_fetch_instr s = a64_decode_word (a64_word i).
Proof.
  intros s i Hpc Hmem.
  unfold a64_fetch_instr. rewrite Hpc, Hmem.
  change (a64_decode_word
    (a64_fetch32 (a64_load_bytes (a64_le32 (a64_word i))) 0%N) =
    a64_decode_word (a64_word i)).
  rewrite a64_fetch32_le32.
  apply a64_decode_word_mask32.
Qed.

Lemma a64_fetch_instr_mem_program2_zero :
  forall s i j rest,
    a64_pc s = 0%N ->
    a64_mem s = a64_load_bytes
      (a64_encode i ++ a64_encode j ++ rest) ->
    a64_fetch_instr s = a64_decode_word (a64_word i).
Proof.
  intros s i j rest Hpc Hmem.
  unfold a64_fetch_instr. rewrite Hpc, Hmem.
  change (a64_decode_word
    (a64_fetch32
      (a64_load_bytes
        (a64_le32 (a64_word i) ++ a64_le32 (a64_word j) ++ rest))
      0%N) =
    a64_decode_word (a64_word i)).
  rewrite a64_fetch32_append_left.
  apply a64_decode_word_mask32.
Qed.

Lemma a64_fetch_instr_mem_program2_four :
  forall s i j rest,
    a64_pc s = 4%N ->
    a64_mem s = a64_load_bytes
      (a64_encode i ++ a64_encode j ++ rest) ->
    a64_fetch_instr s = a64_decode_word (a64_word j).
Proof.
  intros s i j rest Hpc Hmem.
  unfold a64_fetch_instr. rewrite Hpc, Hmem.
  change (a64_decode_word
    (a64_fetch32
      (a64_load_bytes
        (a64_le32 (a64_word i) ++ a64_le32 (a64_word j) ++ rest))
      4%N) =
    a64_decode_word (a64_word j)).
  rewrite a64_fetch32_append_second.
  apply a64_decode_word_mask32.
Qed.

Lemma a64_fetch_instr_mem_program3_eight :
  forall s i j k rest,
    a64_pc s = 8%N ->
    a64_mem s = a64_load_bytes
      (a64_encode i ++ a64_encode j ++ a64_encode k ++ rest) ->
    a64_fetch_instr s = a64_decode_word (a64_word k).
Proof.
  intros s i j k rest Hpc Hmem.
  unfold a64_fetch_instr. rewrite Hpc, Hmem.
  change (a64_decode_word
    (a64_fetch32
      (a64_load_bytes
        (a64_le32 (a64_word i) ++ a64_le32 (a64_word j) ++
         a64_le32 (a64_word k) ++ rest))
      8%N) =
    a64_decode_word (a64_word k)).
  rewrite a64_fetch32_append_third.
  apply a64_decode_word_mask32.
Qed.

Lemma a64_fetch_instr_encoded :
  forall i,
    a64_fetch_instr
      (a64_state_of_mem (a64_load_bytes (a64_encode i))) =
    a64_decode_word (a64_word i).
Proof.
  intro i.
  change (a64_decode_word
    (a64_fetch32 (a64_load_bytes (a64_le32 (a64_word i))) 0%N) =
    a64_decode_word (a64_word i)).
  rewrite a64_fetch32_le32.
  apply a64_decode_word_mask32.
Qed.

Lemma a64_fetch_instr_encoded_some :
  forall i j,
    a64_decode_word (a64_word i) = Some j ->
    a64_fetch_instr
      (a64_state_of_mem (a64_load_bytes (a64_encode i))) = Some j.
Proof.
  intros i j H.
  rewrite a64_fetch_instr_encoded.
  exact H.
Qed.

Definition a64_smoke_bytes : list N :=
  [0x01%N; 0x20%N; 0xA1%N; 0x52%N;
   0x02%N; 0x00%N; 0x80%N; 0x52%N].

Definition a64_smoke_state : A64State :=
  a64_state_of_mem (a64_load_bytes a64_smoke_bytes).

Definition a64_smoke_step1 : A64State := a64_step a64_smoke_state.
Definition a64_smoke_step2 : A64State := a64_step a64_smoke_step1.

Example a64_fetch_first_smoke :
  a64_fetch_instr a64_smoke_state =
  Some (a64_movz_w 1 0x900%N 1).
Proof. vm_compute. reflexivity. Qed.

Example a64_step1_smoke :
  a64_pc a64_smoke_step1 = 4%N /\
  a64_reg a64_smoke_step1 1 = 0x09000000%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step2_smoke :
  a64_pc a64_smoke_step2 = 8%N /\
  a64_reg a64_smoke_step2 1 = 0x09000000%N /\
  a64_reg a64_smoke_step2 2 = 0%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_smoke8_bytes : list N :=
  [0x01%N; 0x20%N; 0xA1%N; 0x52%N;
   0x02%N; 0x00%N; 0x80%N; 0x52%N;
   0x22%N; 0x30%N; 0x00%N; 0xB9%N;
   0xE2%N; 0xFF%N; 0x80%N; 0x52%N;
   0x22%N; 0x44%N; 0x00%N; 0xB9%N;
   0x22%N; 0x60%N; 0x80%N; 0x52%N;
   0x22%N; 0x30%N; 0x00%N; 0xB9%N;
   0x45%N; 0x02%N; 0x80%N; 0x52%N].

Definition a64_smoke8_state : A64State :=
  a64_state_of_mem (a64_load_bytes a64_smoke8_bytes).

Definition a64_nop_state : A64State :=
  a64_state_with_reg_pc (a64_load_bytes (a64_encode a64_nop)) 0 0%N 0%N.

Definition a64_ret_state : A64State :=
  a64_state_with_reg_pc (a64_load_bytes (a64_encode a64_ret)) 30 0x100%N 0%N.

Definition a64_br_state : A64State :=
  a64_state_with_reg_pc
    (a64_load_bytes (a64_encode (a64_br 5))) 5 0x40%N 0%N.

Definition a64_b_state : A64State :=
  a64_state_with_reg_pc
    (a64_load_bytes (a64_encode (a64_b 2%N))) 0 0%N 0%N.

Example a64_run8_pc_smoke :
  a64_pc (a64_run 8%nat a64_smoke8_state) = 32%N.
Proof. vm_compute. reflexivity. Qed.

Example a64_run8_regs_smoke :
  a64_reg (a64_run 8%nat a64_smoke8_state) 1 = 0x09000000%N /\
  a64_reg (a64_run 8%nat a64_smoke8_state) 2 = 0x301%N /\
  a64_reg (a64_run 8%nat a64_smoke8_state) 5 = 0x12%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_run8_mem_smoke :
  a64_mem (a64_run 8%nat a64_smoke8_state) 0x09000030%N = 0x301%N /\
  a64_mem (a64_run 8%nat a64_smoke8_state) 0x09000044%N = 0x7FF%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_nop_smoke :
  a64_pc (a64_step a64_nop_state) = 4%N /\
  a64_reg (a64_step a64_nop_state) 0 = 0%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ret_smoke :
  a64_pc (a64_step a64_ret_state) = 0x100%N.
Proof. vm_compute. reflexivity. Qed.

Example a64_step_br_smoke :
  a64_pc (a64_step a64_br_state) = 0x40%N.
Proof. vm_compute. reflexivity. Qed.

Example a64_step_b_smoke :
  a64_pc (a64_step a64_b_state) = 8%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_step_nop_of_fetch :
  forall s,
    a64_halted s = false ->
    a64_fetch_instr s = Some a64_nop ->
    a64_step s = a64_set_pc s (N.add (a64_pc s) 4%N).
Proof.
  intros s Hh H. unfold a64_step. rewrite Hh. cbn zeta.
  rewrite H. cbn [a64_is_control a64_exec]. reflexivity.
Qed.

Lemma a64_step_ret_of_fetch :
  forall s,
    a64_halted s = false ->
    a64_fetch_instr s = Some a64_ret ->
    a64_step s = a64_set_pc s (a64_reg s 30).
Proof.
  intros s Hh H. unfold a64_step. rewrite Hh. cbn zeta.
  rewrite H. cbn [a64_is_control a64_exec]. reflexivity.
Qed.

Lemma a64_step_br_of_fetch :
  forall s rn,
    a64_halted s = false ->
    a64_fetch_instr s = Some (a64_br rn) ->
    a64_step s = a64_set_pc s (a64_reg s rn).
Proof.
  intros s rn Hh H. unfold a64_step. rewrite Hh. cbn zeta.
  rewrite H. cbn [a64_is_control a64_exec]. reflexivity.
Qed.

Lemma a64_step_of_fetch :
  forall s i,
    a64_halted s = false ->
    a64_fetch_instr s = Some i ->
    a64_step s =
      if a64_is_control i
      then a64_exec i s
      else a64_set_pc (a64_exec i s) (N.add (a64_pc s) 4%N).
Proof.
  intros s i Hh Hf.
  unfold a64_step. rewrite Hh. cbn zeta.
  rewrite Hf. reflexivity.
Qed.

Lemma a64_step_none_of_fetch :
  forall s,
    a64_halted s = false ->
    a64_fetch_instr s = None ->
    a64_step s = s.
Proof.
  intros s Hh Hf.
  unfold a64_step. rewrite Hh. cbn zeta.
  rewrite Hf. reflexivity.
Qed.

Lemma a64_step_encoded_some :
  forall i j,
    a64_decode_word (a64_word i) = Some j ->
    a64_step (a64_state_of_mem (a64_load_bytes (a64_encode i))) =
      if a64_is_control j
      then a64_exec j (a64_state_of_mem (a64_load_bytes (a64_encode i)))
      else a64_set_pc
        (a64_exec j (a64_state_of_mem (a64_load_bytes (a64_encode i))))
        4%N.
Proof.
  intros i j Hdec.
  exact (a64_step_of_fetch
    (a64_state_of_mem (a64_load_bytes (a64_encode i))) j eq_refl
    (a64_fetch_instr_encoded_some i j Hdec)).
Qed.

Lemma a64_step_encoded_control :
  forall i j,
    a64_decode_word (a64_word i) = Some j ->
    a64_is_control j = true ->
    a64_step (a64_state_of_mem (a64_load_bytes (a64_encode i))) =
      a64_exec j (a64_state_of_mem (a64_load_bytes (a64_encode i))).
Proof.
  intros i j Hdec Hctl.
  rewrite (a64_step_encoded_some i j Hdec).
  rewrite Hctl. reflexivity.
Qed.

Lemma a64_step_encoded_noncontrol :
  forall i j,
    a64_decode_word (a64_word i) = Some j ->
    a64_is_control j = false ->
    a64_step (a64_state_of_mem (a64_load_bytes (a64_encode i))) =
      a64_set_pc
        (a64_exec j (a64_state_of_mem (a64_load_bytes (a64_encode i))))
        4%N.
Proof.
  intros i j Hdec Hctl.
  rewrite (a64_step_encoded_some i j Hdec).
  rewrite Hctl. reflexivity.
Qed.

Lemma a64_step_program2_nop :
  forall j rest,
    a64_step
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode a64_nop ++ a64_encode j ++ rest))
        0 0%N 0%N) =
    a64_state_with_reg_pc
      (a64_load_bytes (a64_encode a64_nop ++ a64_encode j ++ rest))
      0 0%N 4%N.
Proof.
  intros j rest.
  set (s := a64_state_with_reg_pc
    (a64_load_bytes (a64_encode a64_nop ++ a64_encode j ++ rest))
    0 0%N 0%N).
  assert (Hfetch : a64_fetch_instr s = Some a64_nop).
  { unfold s. rewrite a64_fetch_instr_program2_zero.
    apply a64_decode_encode_nop. }
  rewrite (a64_step_of_fetch s a64_nop eq_refl Hfetch).
  cbn [a64_is_control a64_exec].
  unfold s. cbn. reflexivity.
Qed.

Lemma a64_step_program2_wfi_second :
  forall i rest,
    a64_step
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode i ++ a64_encode a64_wfi ++ rest))
        0 0%N 4%N) =
    a64_set_halted
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode i ++ a64_encode a64_wfi ++ rest))
        0 0%N 4%N) true.
Proof.
  intros i rest.
  set (s := a64_state_with_reg_pc
    (a64_load_bytes (a64_encode i ++ a64_encode a64_wfi ++ rest))
    0 0%N 4%N).
  assert (Hfetch : a64_fetch_instr s = Some a64_wfi).
  { unfold s. rewrite a64_fetch_instr_program2_four.
    apply a64_decode_encode_wfi. }
  rewrite (a64_step_of_fetch s a64_wfi eq_refl Hfetch).
  cbn [a64_is_control a64_exec].
  reflexivity.
Qed.

Lemma a64_run2_program_nop_wfi_smoke :
  forall rest,
    a64_halted
      (a64_run 2%nat
        (a64_state_with_reg_pc
          (a64_load_bytes
            (a64_encode a64_nop ++ a64_encode a64_wfi ++ rest))
          0 0%N 0%N)) = true /\
    a64_pc
      (a64_run 2%nat
        (a64_state_with_reg_pc
          (a64_load_bytes
            (a64_encode a64_nop ++ a64_encode a64_wfi ++ rest))
          0 0%N 0%N)) = 4%N.
Proof.
  intro rest.
  change (a64_halted
    (a64_step
      (a64_step
        (a64_state_with_reg_pc
          (a64_load_bytes
            (a64_encode a64_nop ++ a64_encode a64_wfi ++ rest))
          0 0%N 0%N))) = true /\
    a64_pc
      (a64_step
        (a64_step
          (a64_state_with_reg_pc
            (a64_load_bytes
              (a64_encode a64_nop ++ a64_encode a64_wfi ++ rest))
            0 0%N 0%N))) = 4%N).
  rewrite a64_step_program2_nop.
  rewrite a64_step_program2_wfi_second.
  split; reflexivity.
Qed.

Lemma a64_step_program3_nop_second :
  forall k rest,
    a64_step
      (a64_state_with_reg_pc
        (a64_load_bytes
          (a64_encode a64_nop ++ a64_encode a64_nop ++
           a64_encode k ++ rest))
        0 0%N 4%N) =
    a64_state_with_reg_pc
      (a64_load_bytes
        (a64_encode a64_nop ++ a64_encode a64_nop ++
         a64_encode k ++ rest))
      0 0%N 8%N.
Proof.
  intros k rest.
  set (s := a64_state_with_reg_pc
    (a64_load_bytes
      (a64_encode a64_nop ++ a64_encode a64_nop ++
       a64_encode k ++ rest))
    0 0%N 4%N).
  assert (Hfetch : a64_fetch_instr s = Some a64_nop).
  { unfold s.
    rewrite (a64_fetch_instr_program2_four a64_nop a64_nop
      (a64_encode k ++ rest)).
    apply a64_decode_encode_nop. }
  rewrite (a64_step_of_fetch s a64_nop eq_refl Hfetch).
  cbn [a64_is_control a64_exec].
  unfold s. cbn. reflexivity.
Qed.

Lemma a64_step_program3_wfi_third :
  forall i j rest,
    a64_step
      (a64_state_with_reg_pc
        (a64_load_bytes
          (a64_encode i ++ a64_encode j ++ a64_encode a64_wfi ++ rest))
        0 0%N 8%N) =
    a64_set_halted
      (a64_state_with_reg_pc
        (a64_load_bytes
          (a64_encode i ++ a64_encode j ++ a64_encode a64_wfi ++ rest))
        0 0%N 8%N) true.
Proof.
  intros i j rest.
  set (s := a64_state_with_reg_pc
    (a64_load_bytes
      (a64_encode i ++ a64_encode j ++ a64_encode a64_wfi ++ rest))
    0 0%N 8%N).
  assert (Hfetch : a64_fetch_instr s = Some a64_wfi).
  { unfold s. rewrite a64_fetch_instr_program3_eight.
    apply a64_decode_encode_wfi. }
  rewrite (a64_step_of_fetch s a64_wfi eq_refl Hfetch).
  cbn [a64_is_control a64_exec].
  reflexivity.
Qed.

Lemma a64_run3_program_nop_nop_wfi_smoke :
  forall rest,
    a64_halted
      (a64_run 3%nat
        (a64_state_with_reg_pc
          (a64_load_bytes
            (a64_encode a64_nop ++ a64_encode a64_nop ++
             a64_encode a64_wfi ++ rest))
          0 0%N 0%N)) = true /\
    a64_pc
      (a64_run 3%nat
        (a64_state_with_reg_pc
          (a64_load_bytes
            (a64_encode a64_nop ++ a64_encode a64_nop ++
             a64_encode a64_wfi ++ rest))
          0 0%N 0%N)) = 8%N.
Proof.
  intro rest.
  change (a64_halted
    (a64_step
      (a64_step
        (a64_step
          (a64_state_with_reg_pc
            (a64_load_bytes
              (a64_encode a64_nop ++ a64_encode a64_nop ++
               a64_encode a64_wfi ++ rest))
            0 0%N 0%N)))) = true /\
    a64_pc
      (a64_step
        (a64_step
          (a64_step
            (a64_state_with_reg_pc
              (a64_load_bytes
                (a64_encode a64_nop ++ a64_encode a64_nop ++
                 a64_encode a64_wfi ++ rest))
              0 0%N 0%N)))) = 8%N).
  rewrite (a64_step_program2_nop a64_nop
    (a64_encode a64_wfi ++ rest)).
  rewrite a64_step_program3_nop_second.
  rewrite a64_step_program3_wfi_third.
  split; reflexivity.
Qed.

Lemma a64_step_program2_nop_state :
  forall s j rest,
    a64_pc s = 0%N ->
    a64_mem s = a64_load_bytes
      (a64_encode a64_nop ++ a64_encode j ++ rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_pc s 4%N.
Proof.
  intros s j rest Hpc Hmem Hhalt.
  assert (Hfetch : a64_fetch_instr s = Some a64_nop).
  { rewrite (a64_fetch_instr_mem_program2_zero s a64_nop j rest Hpc Hmem).
    apply a64_decode_encode_nop. }
  rewrite (a64_step_of_fetch s a64_nop Hhalt Hfetch).
  cbn [a64_is_control a64_exec].
  rewrite Hpc. cbn. reflexivity.
Qed.

Lemma a64_step_program2_wfi_second_state :
  forall s i rest,
    a64_pc s = 4%N ->
    a64_mem s = a64_load_bytes
      (a64_encode i ++ a64_encode a64_wfi ++ rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_halted s true.
Proof.
  intros s i rest Hpc Hmem Hhalt.
  assert (Hfetch : a64_fetch_instr s = Some a64_wfi).
  { rewrite (a64_fetch_instr_mem_program2_four s i a64_wfi rest Hpc Hmem).
    apply a64_decode_encode_wfi. }
  rewrite (a64_step_of_fetch s a64_wfi Hhalt Hfetch).
  cbn [a64_is_control a64_exec].
  reflexivity.
Qed.

Lemma a64_run2_program_nop_wfi_any_state :
  forall s rest,
    a64_pc s = 0%N ->
    a64_mem s = a64_load_bytes
      (a64_encode a64_nop ++ a64_encode a64_wfi ++ rest) ->
    a64_halted s = false ->
    a64_halted (a64_run 2%nat s) = true /\
    a64_pc (a64_run 2%nat s) = 4%N.
Proof.
  intros s rest Hpc Hmem Hhalt.
  change (a64_halted (a64_step (a64_step s)) = true /\
          a64_pc (a64_step (a64_step s)) = 4%N).
  rewrite (a64_step_program2_nop_state s a64_wfi rest Hpc Hmem Hhalt).
  assert (Hmem' : a64_mem (a64_set_pc s 4%N) =
    a64_load_bytes
      (a64_encode a64_nop ++ a64_encode a64_wfi ++ rest)).
  { exact Hmem. }
  assert (Hhalt' : a64_halted (a64_set_pc s 4%N) = false).
  { exact Hhalt. }
  rewrite (a64_step_program2_wfi_second_state
    (a64_set_pc s 4%N) a64_nop rest eq_refl Hmem' Hhalt').
  split; reflexivity.
Qed.

Lemma a64_step_program3_nop_second_state :
  forall s k rest,
    a64_pc s = 4%N ->
    a64_mem s = a64_load_bytes
      (a64_encode a64_nop ++ a64_encode a64_nop ++
       a64_encode k ++ rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_pc s 8%N.
Proof.
  intros s k rest Hpc Hmem Hhalt.
  assert (Hfetch : a64_fetch_instr s = Some a64_nop).
  { rewrite (a64_fetch_instr_mem_program2_four s a64_nop a64_nop
      (a64_encode k ++ rest) Hpc Hmem).
    apply a64_decode_encode_nop. }
  rewrite (a64_step_of_fetch s a64_nop Hhalt Hfetch).
  cbn [a64_is_control a64_exec].
  rewrite Hpc. cbn. reflexivity.
Qed.

Lemma a64_step_program3_wfi_third_state :
  forall s i j rest,
    a64_pc s = 8%N ->
    a64_mem s = a64_load_bytes
      (a64_encode i ++ a64_encode j ++ a64_encode a64_wfi ++ rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_halted s true.
Proof.
  intros s i j rest Hpc Hmem Hhalt.
  assert (Hfetch : a64_fetch_instr s = Some a64_wfi).
  { rewrite (a64_fetch_instr_mem_program3_eight s i j a64_wfi rest
      Hpc Hmem).
    apply a64_decode_encode_wfi. }
  rewrite (a64_step_of_fetch s a64_wfi Hhalt Hfetch).
  cbn [a64_is_control a64_exec].
  reflexivity.
Qed.

Lemma a64_run3_program_nop_nop_wfi_any_state :
  forall s rest,
    a64_pc s = 0%N ->
    a64_mem s = a64_load_bytes
      (a64_encode a64_nop ++ a64_encode a64_nop ++
       a64_encode a64_wfi ++ rest) ->
    a64_halted s = false ->
    a64_halted (a64_run 3%nat s) = true /\
    a64_pc (a64_run 3%nat s) = 8%N.
Proof.
  intros s rest Hpc Hmem Hhalt.
  change (a64_halted (a64_step (a64_step (a64_step s))) = true /\
          a64_pc (a64_step (a64_step (a64_step s))) = 8%N).
  rewrite (a64_step_program2_nop_state s a64_nop
    (a64_encode a64_wfi ++ rest) Hpc Hmem Hhalt).
  set (s1 := a64_set_pc s 4%N).
  assert (Hpc1 : a64_pc s1 = 4%N) by reflexivity.
  assert (Hmem1 : a64_mem s1 = a64_load_bytes
    (a64_encode a64_nop ++ a64_encode a64_nop ++
     a64_encode a64_wfi ++ rest)).
  { exact Hmem. }
  assert (Hhalt1 : a64_halted s1 = false).
  { exact Hhalt. }
  change (a64_halted (a64_step (a64_step s1)) = true /\
          a64_pc (a64_step (a64_step s1)) = 8%N).
  rewrite (a64_step_program3_nop_second_state s1 a64_wfi rest
    Hpc1 Hmem1 Hhalt1).
  set (s2 := a64_set_pc s1 8%N).
  assert (Hpc2 : a64_pc s2 = 8%N) by reflexivity.
  assert (Hmem2 : a64_mem s2 = a64_load_bytes
    (a64_encode a64_nop ++ a64_encode a64_nop ++
     a64_encode a64_wfi ++ rest)).
  { exact Hmem1. }
  assert (Hhalt2 : a64_halted s2 = false).
  { exact Hhalt1. }
  change (a64_halted (a64_step s2) = true /\
          a64_pc (a64_step s2) = 8%N).
  rewrite (a64_step_program3_wfi_third_state s2 a64_nop a64_nop rest
    Hpc2 Hmem2 Hhalt2).
  split; reflexivity.
Qed.

Definition a64_branch_program_mem (rest : list N) : N -> N :=
  a64_load_bytes
    (a64_encode (a64_adr 0 8%N) ++ a64_encode (a64_br 0) ++
     a64_encode a64_wfi ++ rest).

Definition a64_branch_program_state (rest : list N) (pc : N) : A64State :=
  a64_state_with_reg_pc (a64_branch_program_mem rest) 0 0%N pc.

Lemma a64_decode_encode_adr_8 :
  a64_decode_word (a64_word (a64_adr 0 8%N)) =
  Some (a64_adr 0 8%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_encode_br0 :
  a64_decode_word (a64_word (a64_br 0)) = Some (a64_br 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_step_branch_program_adr :
  forall rest,
    a64_step (a64_branch_program_state rest 0%N) =
    a64_set_pc
      (a64_set_reg (a64_branch_program_state rest 0%N) 0 8%N) 4%N.
Proof.
  intro rest.
  set (s := a64_branch_program_state rest 0%N).
  assert (Hfetch : a64_fetch_instr s = Some (a64_adr 0 8%N)).
  { unfold s, a64_branch_program_state, a64_branch_program_mem.
    rewrite (a64_fetch_instr_mem_program2_zero
      (a64_state_with_reg_pc _ 0 0%N 0%N)
      (a64_adr 0 8%N) (a64_br 0)
      (a64_encode a64_wfi ++ rest) eq_refl eq_refl).
    apply a64_decode_encode_adr_8. }
  rewrite (a64_step_of_fetch s (a64_adr 0 8%N) eq_refl Hfetch).
  cbn [a64_is_control a64_exec].
  change (a64_set_pc (a64_set_reg s 0 (a64_adr_target 0%N 8%N))
            (N.add (a64_pc s) 4%N) =
          a64_set_pc (a64_set_reg s 0 8%N) 4%N).
  assert (Hadr : a64_adr_target 0%N 8%N = 8%N).
  { vm_compute. reflexivity. }
  rewrite Hadr.
  unfold s. cbn. reflexivity.
Qed.

Lemma a64_step_branch_program_br :
  forall rest,
    a64_step
      (a64_set_pc
        (a64_set_reg (a64_branch_program_state rest 0%N) 0 8%N) 4%N) =
    a64_set_pc
      (a64_set_reg (a64_branch_program_state rest 0%N) 0 8%N) 8%N.
Proof.
  intro rest.
  set (s0 := a64_branch_program_state rest 0%N).
  set (s := a64_set_pc (a64_set_reg s0 0 8%N) 4%N).
  assert (Hpc : a64_pc s = 4%N) by reflexivity.
  assert (Hmem : a64_mem s = a64_load_bytes
    (a64_encode (a64_adr 0 8%N) ++ a64_encode (a64_br 0) ++
     a64_encode a64_wfi ++ rest)).
  { change (a64_mem s = a64_branch_program_mem rest). reflexivity. }
  assert (Hhalt : a64_halted s = false) by reflexivity.
  assert (Hfetch : a64_fetch_instr s = Some (a64_br 0)).
  { rewrite (a64_fetch_instr_mem_program2_four s
      (a64_adr 0 8%N) (a64_br 0) (a64_encode a64_wfi ++ rest)
      Hpc Hmem).
    apply a64_decode_encode_br0. }
  rewrite (a64_step_of_fetch s (a64_br 0) Hhalt Hfetch).
  cbn [a64_is_control a64_exec].
  assert (Hreg : a64_reg s 0 = 8%N).
  { change (a64_reg (a64_set_reg s0 0 8%N) 0 = 8%N).
    apply a64_set_reg_same. }
  rewrite Hreg. cbn [Nat.eqb].
  unfold s. cbn. reflexivity.
Qed.

Lemma a64_step_branch_program_wfi :
  forall rest,
    a64_step
      (a64_set_pc
        (a64_set_reg (a64_branch_program_state rest 0%N) 0 8%N) 8%N) =
    a64_set_halted
      (a64_set_pc
        (a64_set_reg (a64_branch_program_state rest 0%N) 0 8%N) 8%N) true.
Proof.
  intro rest.
  set (s0 := a64_branch_program_state rest 0%N).
  set (s := a64_set_pc (a64_set_reg s0 0 8%N) 8%N).
  assert (Hpc : a64_pc s = 8%N) by reflexivity.
  assert (Hmem : a64_mem s = a64_load_bytes
    (a64_encode (a64_adr 0 8%N) ++ a64_encode (a64_br 0) ++
     a64_encode a64_wfi ++ rest)).
  { change (a64_mem s = a64_branch_program_mem rest). reflexivity. }
  assert (Hhalt : a64_halted s = false) by reflexivity.
  assert (Hfetch : a64_fetch_instr s = Some a64_wfi).
  { rewrite (a64_fetch_instr_mem_program3_eight s
      (a64_adr 0 8%N) (a64_br 0) a64_wfi rest Hpc Hmem).
    apply a64_decode_encode_wfi. }
  rewrite (a64_step_of_fetch s a64_wfi Hhalt Hfetch).
  cbn [a64_is_control a64_exec].
  reflexivity.
Qed.

Lemma a64_run3_branch_program_adr_br_wfi_smoke :
  forall rest,
    a64_halted
      (a64_run 3%nat (a64_branch_program_state rest 0%N)) = true /\
    a64_pc
      (a64_run 3%nat (a64_branch_program_state rest 0%N)) = 8%N /\
    a64_reg
      (a64_run 3%nat (a64_branch_program_state rest 0%N)) 0 = 8%N.
Proof.
  intro rest.
  change (a64_halted
    (a64_step (a64_step (a64_step
      (a64_branch_program_state rest 0%N)))) = true /\
    a64_pc
    (a64_step (a64_step (a64_step
      (a64_branch_program_state rest 0%N)))) = 8%N /\
    a64_reg
    (a64_step (a64_step (a64_step
      (a64_branch_program_state rest 0%N)))) 0 = 8%N).
  rewrite a64_step_branch_program_adr.
  rewrite a64_step_branch_program_br.
  rewrite a64_step_branch_program_wfi.
  repeat split; reflexivity.
Qed.

Lemma a64_fetch_encode_nop :
  a64_fetch_instr
    (a64_state_of_mem (a64_load_bytes (a64_encode a64_nop))) =
  Some a64_nop.
Proof.
  rewrite a64_fetch_instr_encoded.
  apply a64_decode_encode_nop.
Qed.

Lemma a64_fetch_encode_wfi :
  a64_fetch_instr
    (a64_state_of_mem (a64_load_bytes (a64_encode a64_wfi))) =
  Some a64_wfi.
Proof.
  rewrite a64_fetch_instr_encoded.
  apply a64_decode_encode_wfi.
Qed.

Lemma a64_fetch_encode_ret :
  a64_fetch_instr
    (a64_state_of_mem (a64_load_bytes (a64_encode a64_ret))) =
  Some a64_ret.
Proof.
  rewrite a64_fetch_instr_encoded.
  apply a64_decode_encode_ret.
Qed.

Lemma a64_step_encode_nop :
  a64_step
    (a64_state_of_mem (a64_load_bytes (a64_encode a64_nop))) =
  a64_set_pc
    (a64_state_of_mem (a64_load_bytes (a64_encode a64_nop))) 4%N.
Proof.
  rewrite (a64_step_encoded_noncontrol a64_nop a64_nop
    a64_decode_encode_nop eq_refl).
  rewrite a64_exec_nop. reflexivity.
Qed.

Lemma a64_step_encode_wfi :
  a64_step
    (a64_state_of_mem (a64_load_bytes (a64_encode a64_wfi))) =
  a64_set_halted
    (a64_state_of_mem (a64_load_bytes (a64_encode a64_wfi))) true.
Proof.
  rewrite (a64_step_encoded_control a64_wfi a64_wfi
    a64_decode_encode_wfi eq_refl).
  reflexivity.
Qed.

Lemma a64_run_one_encode_nop :
  a64_run 1%nat
    (a64_state_of_mem (a64_load_bytes (a64_encode a64_nop))) =
  a64_set_pc
    (a64_state_of_mem (a64_load_bytes (a64_encode a64_nop))) 4%N.
Proof.
  change (a64_step
    (a64_state_of_mem (a64_load_bytes (a64_encode a64_nop))) =
    a64_set_pc
      (a64_state_of_mem (a64_load_bytes (a64_encode a64_nop))) 4%N).
  apply a64_step_encode_nop.
Qed.

Lemma a64_run_zero :
  forall s, a64_run 0%nat s = s.
Proof. reflexivity. Qed.

Lemma a64_run_step :
  forall n s,
    a64_run (S n) s = a64_step (a64_run n s).
Proof.
  induction n as [|n IH]; intros s.
  - reflexivity.
  - change (a64_run (S n) (a64_step s) =
            a64_step (a64_run (S n) s)).
    rewrite (IH (a64_step s)).
    reflexivity.
Qed.

Lemma a64_step_comm_run :
  forall m s,
    a64_run m (a64_step s) = a64_step (a64_run m s).
Proof.
  intros m s. rewrite <- a64_run_step. reflexivity.
Qed.

Lemma a64_run_add :
  forall m n s,
    a64_run (m + n)%nat s = a64_run n (a64_run m s).
Proof.
  intros m n. induction n as [|n IH]; intros s.
  - rewrite Nat.add_0_r. reflexivity.
  - rewrite Nat.add_succ_r.
    change (a64_run (m + n) (a64_step s) =
            a64_run n (a64_step (a64_run m s))).
    rewrite (IH (a64_step s)).
    rewrite a64_step_comm_run.
    reflexivity.
Qed.

Lemma a64_step_halted :
  forall s,
    a64_halted s = true -> a64_step s = s.
Proof.
  intros s H. unfold a64_step. rewrite H. reflexivity.
Qed.

Lemma a64_run_halted :
  forall n s,
    a64_halted s = true -> a64_run n s = s.
Proof.
  induction n as [|n IH]; intros s H.
  - reflexivity.
  - change (a64_run n (a64_step s) = s).
    rewrite (a64_step_halted s H).
    apply IH. exact H.
Qed.

Lemma a64_run_halted_extend :
  forall n k s,
    a64_halted (a64_run n s) = true ->
    a64_run (n + k)%nat s = a64_run n s.
Proof.
  intros n k s H.
  rewrite a64_run_add.
  apply a64_run_halted. exact H.
Qed.

Lemma a64_run_encode_wfi_after_step :
  forall k,
    a64_run (S k)
      (a64_state_of_mem (a64_load_bytes (a64_encode a64_wfi))) =
    a64_set_halted
      (a64_state_of_mem (a64_load_bytes (a64_encode a64_wfi))) true.
Proof.
  intro k.
  change (a64_run k
    (a64_step
      (a64_state_of_mem (a64_load_bytes (a64_encode a64_wfi)))) =
    a64_set_halted
      (a64_state_of_mem (a64_load_bytes (a64_encode a64_wfi))) true).
  rewrite a64_step_encode_wfi.
  apply a64_run_halted. reflexivity.
Qed.

(** ** Arbitrary encoded-instruction programs *)

Fixpoint a64_program_bytes (is : list A64Instr) : list N :=
  match is with
  | nil => nil
  | i :: rest => a64_encode i ++ a64_program_bytes rest
  end.

Definition a64_program_mem (is : list A64Instr) (rest : list N) : N -> N :=
  a64_load_bytes (a64_program_bytes is ++ rest).

Lemma a64_program_bytes_length :
  forall is,
    length (a64_program_bytes is) = (4 * length is)%nat.
Proof.
  induction is as [|i rest IH].
  - reflexivity.
  - change (length (a64_encode i ++ a64_program_bytes rest) =
            (4 * S (length rest))%nat).
    rewrite length_app, a64_encode_length, IH.
    lia.
Qed.

Lemma a64_N_of_nat_add :
  forall m n,
    N.add (N.of_nat m) (N.of_nat n) = N.of_nat (m + n)%nat.
Proof.
  intros m n. apply N2Nat.inj.
  rewrite N2Nat.inj_add.
  rewrite !Nat2N.id.
  reflexivity.
Qed.

Lemma a64_N_of_nat_add0 :
  forall m, N.add (N.of_nat m) 0%N = N.of_nat (m + 0)%nat.
Proof.
  intro m. apply N2Nat.inj.
  rewrite N2Nat.inj_add.
  rewrite !Nat2N.id.
  cbn. reflexivity.
Qed.

Lemma a64_N_of_nat_add1 :
  forall m, N.add (N.of_nat m) 1%N = N.of_nat (m + 1)%nat.
Proof.
  intro m. apply N2Nat.inj.
  rewrite N2Nat.inj_add.
  rewrite !Nat2N.id.
  cbn. reflexivity.
Qed.

Lemma a64_N_of_nat_add2 :
  forall m, N.add (N.of_nat m) 2%N = N.of_nat (m + 2)%nat.
Proof.
  intro m. apply N2Nat.inj.
  rewrite N2Nat.inj_add.
  rewrite !Nat2N.id.
  cbn. reflexivity.
Qed.

Lemma a64_N_of_nat_add3 :
  forall m, N.add (N.of_nat m) 3%N = N.of_nat (m + 3)%nat.
Proof.
  intro m. apply N2Nat.inj.
  rewrite N2Nat.inj_add.
  rewrite !Nat2N.id.
  cbn. reflexivity.
Qed.

Lemma a64_byte_prefix_lt :
  forall l1 l rest j,
    (j < length l1)%nat ->
    a64_byte (a64_load_bytes (l1 ++ l)) (N.of_nat j) =
    a64_byte (a64_load_bytes (l1 ++ rest)) (N.of_nat j).
Proof.
  intros l1 l rest j Hj.
  unfold a64_byte, a64_load_bytes.
  rewrite !Nat2N.id.
  rewrite (flat_nth_app_lt l1 l j Hj).
  rewrite (flat_nth_app_lt l1 rest j Hj).
  reflexivity.
Qed.

Lemma a64_byte_drop_prefix :
  forall l rest n,
    length l = 4%nat ->
    a64_byte (a64_load_bytes (l ++ rest)) (N.of_nat (4 + n)%nat) =
    a64_byte (a64_load_bytes rest) (N.of_nat n).
Proof.
  intros l rest n Hlen.
  unfold a64_byte, a64_load_bytes.
  rewrite !Nat2N.id.
  assert (Hle : (length l <= 4 + n)%nat) by lia.
  rewrite (flat_nth_app_ge l rest (4 + n)%nat Hle).
  replace (4 + n - length l)%nat with n by lia.
  reflexivity.
Qed.

Lemma a64_byte_program_nth :
  forall k is rest j,
    (k < length is)%nat ->
    (j < 4)%nat ->
    a64_byte (a64_load_bytes (a64_program_bytes is ++ rest))
      (N.of_nat (4 * k + j)%nat) =
    a64_byte (a64_load_bytes
      (a64_encode (nth k is a64_nop) ++ rest)) (N.of_nat j).
Proof.
  induction k as [|k' IH]; intros is rest j Hk Hj.
  - destruct is as [|i is'].
    + simpl in Hk. lia.
    + cbn [Nat.mul Nat.add].
      cbn [a64_program_bytes nth].
      rewrite <- app_assoc.
      apply (a64_byte_prefix_lt (a64_encode i)
        (a64_program_bytes is' ++ rest) rest j).
      rewrite a64_encode_length. exact Hj.
  - destruct is as [|i is'].
    + simpl in Hk. lia.
    + cbn [a64_program_bytes nth].
      rewrite <- app_assoc.
      replace (4 * S k' + j)%nat with (4 + (4 * k' + j))%nat by lia.
      rewrite (a64_byte_drop_prefix (a64_encode i)
        (a64_program_bytes is' ++ rest) (4 * k' + j)%nat);
        [| rewrite a64_encode_length; reflexivity].
      apply IH.
      * simpl in Hk. lia.
      * exact Hj.
Qed.

Lemma a64_fetch32_program_nth :
  forall is rest k,
    (k < length is)%nat ->
    a64_fetch32 (a64_load_bytes (a64_program_bytes is ++ rest))
      (N.of_nat (4 * k)%nat) =
    N.land (a64_word (nth k is a64_nop)) 0xFFFFFFFF%N.
Proof.
  intros is rest k Hk.
  unfold a64_fetch32.
  rewrite <- (N.add_0_r (N.of_nat (4 * k)%nat)) at 1.
  rewrite a64_N_of_nat_add0 at 1.
  rewrite a64_N_of_nat_add1 at 1.
  rewrite a64_N_of_nat_add2 at 1.
  rewrite a64_N_of_nat_add3 at 1.
  assert (H0 : (0 < 4)%nat) by lia.
  assert (H1 : (1 < 4)%nat) by lia.
  assert (H2 : (2 < 4)%nat) by lia.
  assert (H3 : (3 < 4)%nat) by lia.
  rewrite (a64_byte_program_nth k is rest 0%nat Hk H0).
  rewrite (a64_byte_program_nth k is rest 1%nat Hk H1).
  rewrite (a64_byte_program_nth k is rest 2%nat Hk H2).
  rewrite (a64_byte_program_nth k is rest 3%nat Hk H3).
  unfold a64_encode.
  cbn [N.of_nat].
  rewrite a64_byte_le32_append_0.
  rewrite a64_byte_le32_append_1.
  rewrite a64_byte_le32_append_2.
  rewrite a64_byte_le32_append_3.
  change (unpack_word_le
    (pack_word_le_aux 4 (a64_word (nth k is a64_nop))) =
    N.land (a64_word (nth k is a64_nop)) 0xFFFFFFFF%N).
  apply unpack_pack_word_le_32.
Qed.

Lemma a64_fetch_instr_program_nth :
  forall is rest k s,
    (k < length is)%nat ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_mem s = a64_load_bytes (a64_program_bytes is ++ rest) ->
    a64_fetch_instr s =
      a64_decode_word (a64_word (nth k is a64_nop)).
Proof.
  intros is rest k s Hk Hpc Hmem.
  unfold a64_fetch_instr.
  rewrite Hpc, Hmem.
  rewrite a64_fetch32_program_nth by exact Hk.
  rewrite a64_decode_word_mask32.
  reflexivity.
Qed.

Lemma a64_step_program_nth :
  forall is rest k s i,
    (k < length is)%nat ->
    nth k is a64_nop = i ->
    a64_decode_word (a64_word i) = Some i ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_mem s = a64_load_bytes (a64_program_bytes is ++ rest) ->
    a64_halted s = false ->
    a64_step s =
      if a64_is_control i
      then a64_exec i s
      else a64_set_pc (a64_exec i s) (N.add (a64_pc s) 4%N).
Proof.
  intros is rest k s i Hk Hnth Hdec Hpc Hmem Hhalt.
  subst i.
  assert (Hfetch : a64_fetch_instr s = Some (nth k is a64_nop)).
  { rewrite (a64_fetch_instr_program_nth is rest k s Hk Hpc Hmem).
    exact Hdec. }
  rewrite (a64_step_of_fetch s (nth k is a64_nop) Hhalt Hfetch).
  reflexivity.
Qed.

Lemma a64_step_program_nth_control :
  forall is rest k s i,
    (k < length is)%nat ->
    nth k is a64_nop = i ->
    a64_decode_word (a64_word i) = Some i ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_mem s = a64_load_bytes (a64_program_bytes is ++ rest) ->
    a64_halted s = false ->
    a64_is_control i = true ->
    a64_step s = a64_exec i s.
Proof.
  intros is rest k s i Hk Hnth Hdec Hpc Hmem Hhalt Hctl.
  rewrite (a64_step_program_nth is rest k s i Hk Hnth Hdec Hpc Hmem Hhalt).
  rewrite Hctl. reflexivity.
Qed.

Lemma a64_step_program_nth_noncontrol :
  forall is rest k s i,
    (k < length is)%nat ->
    nth k is a64_nop = i ->
    a64_decode_word (a64_word i) = Some i ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_mem s = a64_load_bytes (a64_program_bytes is ++ rest) ->
    a64_halted s = false ->
    a64_is_control i = false ->
    a64_step s =
      a64_set_pc (a64_exec i s) (N.add (a64_pc s) 4%N).
Proof.
  intros is rest k s i Hk Hnth Hdec Hpc Hmem Hhalt Hctl.
  rewrite (a64_step_program_nth is rest k s i Hk Hnth Hdec Hpc Hmem Hhalt).
  rewrite Hctl. reflexivity.
Qed.

(** ** A symbolic four-instruction UART write program *)

Definition a64_uart_program : list A64Instr :=
  [a64_movz_w 1 0x900%N 1;
   a64_movz_w 0 0x4F%N 0;
   a64_str_w 0 1 0%N;
   a64_wfi].

Lemma a64_shift_imm16_0900_hw1 :
  a64_shift_imm16 0x900%N 1 a64_mask32 = 0x09000000%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_shift_imm16_004f_hw0 :
  a64_shift_imm16 0x4F%N 0 a64_mask32 = 0x4F%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_land_004f_mask32 :
  N.land 0x4F%N a64_mask32 = 0x4F%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_land_004f_ff :
  N.land 0x4F%N 0xFF%N = 0x4F%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_offset_addr_uart_zero :
  a64_offset_addr 0x09000000%N 0%N = 0x09000000%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_encode_movz_0900_hw1 :
  a64_decode_word (a64_word (a64_movz_w 1 0x900%N 1)) =
  Some (a64_movz_w 1 0x900%N 1).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_encode_movz_004f :
  a64_decode_word (a64_word (a64_movz_w 0 0x4F%N 0)) =
  Some (a64_movz_w 0 0x4F%N 0).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_encode_str_w_0_1_0 :
  a64_decode_word (a64_word (a64_str_w 0 1 0%N)) =
  Some (a64_str_w 0 1 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_neq_12_uart : 12%N <> 0x09000000%N.
Proof.
  intro H.
  assert (Htrue : N.eqb 12%N 0x09000000%N = true).
  { apply N.eqb_eq. exact H. }
  vm_compute in Htrue. discriminate.
Qed.

Lemma a64_neq_13_uart : 13%N <> 0x09000000%N.
Proof.
  intro H.
  assert (Htrue : N.eqb 13%N 0x09000000%N = true).
  { apply N.eqb_eq. exact H. }
  vm_compute in Htrue. discriminate.
Qed.

Lemma a64_neq_14_uart : 14%N <> 0x09000000%N.
Proof.
  intro H.
  assert (Htrue : N.eqb 14%N 0x09000000%N = true).
  { apply N.eqb_eq. exact H. }
  vm_compute in Htrue. discriminate.
Qed.

Lemma a64_neq_15_uart : 15%N <> 0x09000000%N.
Proof.
  intro H.
  assert (Htrue : N.eqb 15%N 0x09000000%N = true).
  { apply N.eqb_eq. exact H. }
  vm_compute in Htrue. discriminate.
Qed.

Lemma a64_fetch32_set_mem_uart_12 :
  forall s v,
    a64_fetch32 (a64_mem (a64_set_mem s 0x09000000%N v)) 12%N =
    a64_fetch32 (a64_mem s) 12%N.
Proof.
  intros s v.
  unfold a64_fetch32, a64_byte.
  assert (Ha1 : N.add 12%N 1%N = 13%N) by (vm_compute; reflexivity).
  assert (Ha2 : N.add 12%N 2%N = 14%N) by (vm_compute; reflexivity).
  assert (Ha3 : N.add 12%N 3%N = 15%N) by (vm_compute; reflexivity).
  rewrite Ha1, Ha2, Ha3.
  rewrite (a64_set_mem_other s 0x09000000%N v 12%N a64_neq_12_uart).
  rewrite (a64_set_mem_other s 0x09000000%N v 13%N a64_neq_13_uart).
  rewrite (a64_set_mem_other s 0x09000000%N v 14%N a64_neq_14_uart).
  rewrite (a64_set_mem_other s 0x09000000%N v 15%N a64_neq_15_uart).
  reflexivity.
Qed.

Lemma a64_run4_uart_program_any_state :
  forall s rest,
    a64_pc s = 0%N ->
    a64_mem s = a64_program_mem a64_uart_program rest ->
    a64_halted s = false ->
    a64_halted (a64_run 4%nat s) = true /\
    a64_pc (a64_run 4%nat s) = 12%N /\
    a64_out (a64_run 4%nat s) = a64_out s ++ [0x4F%N] /\
    a64_mem (a64_run 4%nat s) 0x09000000%N = 0x4F%N.
Proof.
  intros s rest Hpc Hmem Hhalt.
  set (s1 := a64_set_pc (a64_set_reg s 1 0x09000000%N) 4%N).
  set (s2 := a64_set_pc (a64_set_reg s1 0 0x4F%N) 8%N).
  set (s3 := a64_set_pc
    (a64_append_out (a64_set_mem s2 0x09000000%N 0x4F%N) 0x4F%N)
    12%N).
  set (s4 := a64_set_halted s3 true).
  assert (Hk0 : (0 < length a64_uart_program)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_uart_program)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_uart_program)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_uart_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hpc1 : a64_pc s1 = N.of_nat (4 * 1)%nat) by reflexivity.
  assert (Hpc2 : a64_pc s2 = N.of_nat (4 * 2)%nat) by reflexivity.
  assert (Hmem1 : a64_mem s1 = a64_program_mem a64_uart_program rest).
  { unfold s1. exact Hmem. }
  assert (Hmem2 : a64_mem s2 = a64_program_mem a64_uart_program rest).
  { unfold s2. exact Hmem1. }
  assert (Hhalt1 : a64_halted s1 = false).
  { unfold s1. exact Hhalt. }
  assert (Hhalt2 : a64_halted s2 = false).
  { unfold s2. exact Hhalt1. }
  assert (Hhalt3 : a64_halted s3 = false).
  { unfold s3. exact Hhalt2. }
  assert (Hstep1 : a64_step s = s1).
  { pose proof (a64_step_program_nth_noncontrol a64_uart_program rest
      0%nat s (a64_movz_w 1 0x900%N 1)
      Hk0 eq_refl a64_decode_encode_movz_0900_hw1
      Hpc0 Hmem Hhalt eq_refl) as Hraw.
    rewrite Hraw. unfold s1.
    cbn [a64_exec].
    rewrite a64_shift_imm16_0900_hw1.
    rewrite Hpc.
    cbn [N.add].
    reflexivity. }
  assert (Hstep2 : a64_step s1 = s2).
  { pose proof (a64_step_program_nth_noncontrol a64_uart_program rest
      1%nat s1 (a64_movz_w 0 0x4F%N 0)
      Hk1 eq_refl a64_decode_encode_movz_004f
      Hpc1 Hmem1 Hhalt1 eq_refl) as Hraw.
    rewrite Hraw. unfold s2.
    cbn [a64_exec].
    rewrite a64_shift_imm16_004f_hw0.
    rewrite Hpc1.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hreg1 : a64_reg s2 1 = 0x09000000%N).
  { unfold s2, s1.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hreg0 : a64_reg s2 0 = 0x4F%N).
  { unfold s2.
    cbn [a64_reg a64_set_pc a64_set_reg Nat.eqb].
    reflexivity. }
  assert (Hstep3 : a64_step s2 = s3).
  { pose proof (a64_step_program_nth_noncontrol a64_uart_program rest
      2%nat s2 (a64_str_w 0 1 0%N)
      Hk2 eq_refl a64_decode_encode_str_w_0_1_0
      Hpc2 Hmem2 Hhalt2 eq_refl) as Hraw.
    rewrite Hraw. unfold s3.
    unfold a64_exec.
    cbn zeta.
    rewrite Hreg1, Hreg0. cbn [Nat.eqb].
    rewrite a64_offset_addr_uart_zero.
    rewrite a64_land_004f_mask32.
    rewrite a64_land_004f_ff.
    assert (Huart : N.eqb 0x09000000%N 0x09000000%N = true).
    { apply N.eqb_eq. reflexivity. }
    rewrite Huart.
    rewrite Hpc2.
    cbn [Nat.mul N.of_nat N.add].
    reflexivity. }
  assert (Hfetch4 : a64_fetch_instr s3 = Some a64_wfi).
  { unfold a64_fetch_instr.
    change (a64_decode_word
      (a64_fetch32 (a64_mem (a64_set_mem s2 0x09000000%N 0x4F%N))
        12%N) = Some a64_wfi).
    rewrite a64_fetch32_set_mem_uart_12.
    replace 12%N with (N.of_nat (4 * 3)%nat) by reflexivity.
    rewrite Hmem2.
    unfold a64_program_mem.
    rewrite a64_fetch32_program_nth by exact Hk3.
    rewrite a64_decode_word_mask32.
    change (a64_decode_word (a64_word a64_wfi) = Some a64_wfi).
    apply a64_decode_encode_wfi. }
  assert (Hstep4 : a64_step s3 = s4).
  { unfold s4.
    rewrite (a64_step_of_fetch s3 a64_wfi Hhalt3 Hfetch4).
    cbn [a64_is_control a64_exec].
    reflexivity. }
  assert (Hrun4 : a64_run 4%nat s = s4).
  { change (a64_step (a64_step (a64_step (a64_step s))) = s4).
    rewrite Hstep1, Hstep2, Hstep3, Hstep4.
    reflexivity. }
  rewrite Hrun4.
  unfold s4.
  split.
  { reflexivity. }
  split.
  { unfold s3. reflexivity. }
  split.
  { unfold s3, s2, s1.
    cbn [a64_out a64_set_halted a64_set_pc a64_set_reg
      a64_append_out a64_set_mem].
    reflexivity. }
  { unfold s3, s2.
    change (a64_mem (a64_set_mem s2 0x09000000%N 0x4F%N)
      0x09000000%N = 0x4F%N).
    apply a64_set_mem_same. }
Qed.

(** ** Symbolic countdown loop *)

Lemma a64_to_nat_land_mask :
  forall x,
    N.to_nat (N.land x a64_mask32) = (N.to_nat x mod 2 ^ 32)%nat.
Proof.
  intro x.
  unfold a64_mask32.
  rewrite ones32.
  rewrite N.land_ones.
  rewrite N2Nat.inj_mod.
  rewrite N2Nat.inj_pow.
  reflexivity.
Qed.

Lemma a64_to_nat_two32 : N.to_nat a64_two32 = (2 ^ 32)%nat.
Proof.
  unfold a64_two32.
  change (N.to_nat (2 ^ 32)%N = (2 ^ 32)%nat).
  apply N_to_nat_two32.
Qed.

Lemma a64_to_nat_sub_w :
  forall x y,
    (x < 2 ^ 32)%N ->
    (N.to_nat y <= N.to_nat x)%nat ->
    N.to_nat (a64_sub_w x y) = (N.to_nat x - N.to_nat y)%nat.
Proof.
  intros x y Hx Hle.
  assert (Hxn : (N.to_nat x < 2 ^ 32)%nat).
  { rewrite <- a64_to_nat_two32. apply N_lt_to_nat_lt. exact Hx. }
  unfold a64_sub_w.
  rewrite a64_to_nat_land_mask.
  rewrite N2Nat.inj_add.
  rewrite N2Nat.inj_sub.
  rewrite a64_to_nat_two32.
  remember ((2 ^ 32)%nat) as M eqn:HM.
  assert (Hshape :
    (N.to_nat x + (M - N.to_nat y))%nat
    = (M + (N.to_nat x - N.to_nat y))%nat) by lia.
  rewrite Hshape.
  replace (M + (N.to_nat x - N.to_nat y))%nat
    with ((N.to_nat x - N.to_nat y) + 1 * M)%nat by lia.
  rewrite Nat.mod_add.
  apply Nat.mod_small. lia.
  all: lia.
Qed.

Lemma a64_sub_w_pred :
  forall n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_sub_w (N.of_nat n) 1%N = N.of_nat (n - 1)%nat.
Proof.
  intros n Hpos Hlt. apply N2Nat.inj.
  assert (Hle : (N.to_nat 1%N <= N.to_nat (N.of_nat n))%nat).
  { change (N.to_nat 1%N) with 1%nat. rewrite Nat2N.id. lia. }
  assert (Hsub := a64_to_nat_sub_w (N.of_nat n) 1%N
    (N_of_nat_lt_two32 n Hlt) Hle).
  rewrite Hsub.
  rewrite !Nat2N.id.
  change (N.to_nat 1%N) with 1%nat.
  lia.
Qed.

Lemma a64_N_land_mask32_small :
  forall x, (x < 2 ^ 32)%N -> N.land x a64_mask32 = x.
Proof.
  intros x Hx.
  unfold a64_mask32.
  rewrite ones32.
  rewrite N.land_ones.
  apply N.mod_small. exact Hx.
Qed.

Lemma a64_land_nat_counter :
  forall n,
    (n < 2 ^ 32)%nat ->
    N.land (N.of_nat n) a64_mask32 = N.of_nat n.
Proof.
  intros n Hn.
  apply a64_N_land_mask32_small.
  apply N_of_nat_lt_two32. exact Hn.
Qed.

Lemma a64_N_eqb_of_nat_pos :
  forall n, (0 < n)%nat -> N.eqb (N.of_nat n) 0%N = false.
Proof.
  intros n Hpos.
  apply N.eqb_neq. intro H.
  apply (f_equal N.to_nat) in H.
  rewrite Nat2N.id in H.
  cbn in H. lia.
Qed.

Definition a64_countdown_program : list A64Instr :=
  [a64_cbz_w 5 3%N;
   a64_sub_w_imm 5 5 1%N;
   a64_b 0x3FFFFFE%N;
   a64_wfi].

Definition a64_countdown_mem (rest : list N) : N -> N :=
  a64_program_mem a64_countdown_program rest.

Lemma a64_decode_countdown_cbz :
  a64_decode_word (a64_word (a64_cbz_w 5 3%N)) =
  Some (a64_cbz_w 5 3%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_countdown_sub :
  a64_decode_word (a64_word (a64_sub_w_imm 5 5 1%N)) =
  Some (a64_sub_w_imm 5 5 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_countdown_branch :
  a64_decode_word (a64_word (a64_b 0x3FFFFFE%N)) =
  Some (a64_b 0x3FFFFFE%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_countdown :
  a64_rel_target19 0%N 3%N = 12%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_countdown :
  a64_rel_target 8%N 0x3FFFFFE%N = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_step_countdown_cbz_taken :
  forall s rest,
    a64_pc s = 0%N ->
    a64_mem s = a64_countdown_mem rest ->
    a64_halted s = false ->
    a64_reg s 5 = 0%N ->
    a64_step s = a64_set_pc s 12%N.
Proof.
  intros s rest Hpc Hmem Hhalt Hreg.
  assert (Hk0 : (0 < length a64_countdown_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_countdown_program rest
    0%nat s (a64_cbz_w 5 3%N)
    Hk0 eq_refl a64_decode_countdown_cbz Hpc0 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  assert (Hmask0 : N.land 0%N a64_mask32 = 0%N) by (vm_compute; reflexivity).
  rewrite Hmask0.
  assert (Heq0 : N.eqb 0%N 0%N = true) by (apply N.eqb_eq; reflexivity).
  rewrite Heq0.
  rewrite a64_rel_target19_countdown.
  reflexivity.
Qed.

Lemma a64_step_countdown_cbz_not_taken :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_mem s = a64_countdown_mem rest ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s = a64_set_pc s 4%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hmem Hhalt Hreg.
  assert (Hk0 : (0 < length a64_countdown_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_countdown_program rest
    0%nat s (a64_cbz_w 5 3%N)
    Hk0 eq_refl a64_decode_countdown_cbz Hpc0 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  rewrite a64_land_nat_counter by exact Hlt.
  rewrite a64_N_eqb_of_nat_pos by exact Hpos.
  assert (Hadd : N.add 0%N 4%N = 4%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_countdown_sub :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 4%N ->
    a64_mem s = a64_countdown_mem rest ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s =
      a64_set_pc (a64_set_reg s 5 (N.of_nat (n - 1)%nat)) 8%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hmem Hhalt Hreg.
  assert (Hk1 : (1 < length a64_countdown_program)%nat) by (simpl; lia).
  assert (Hpc1 : a64_pc s = N.of_nat (4 * 1)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_noncontrol a64_countdown_program rest
    1%nat s (a64_sub_w_imm 5 5 1%N)
    Hk1 eq_refl a64_decode_countdown_sub Hpc1 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg. cbn [Nat.eqb].
  assert (Hland1 : N.land 1%N 0xFFF%N = 1%N) by (vm_compute; reflexivity).
  rewrite Hland1.
  rewrite a64_sub_w_pred by assumption.
  rewrite Hpc.
  assert (Hadd : N.add 4%N 4%N = 8%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_countdown_branch :
  forall s rest,
    a64_pc s = 8%N ->
    a64_mem s = a64_countdown_mem rest ->
    a64_halted s = false ->
    a64_step s = a64_set_pc s 0%N.
Proof.
  intros s rest Hpc Hmem Hhalt.
  assert (Hk2 : (2 < length a64_countdown_program)%nat) by (simpl; lia).
  assert (Hpc2 : a64_pc s = N.of_nat (4 * 2)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_countdown_program rest
    2%nat s (a64_b 0x3FFFFFE%N)
    Hk2 eq_refl a64_decode_countdown_branch Hpc2 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc.
  rewrite a64_rel_target_countdown.
  reflexivity.
Qed.

Lemma a64_step_countdown_wfi :
  forall s rest,
    a64_pc s = 12%N ->
    a64_mem s = a64_countdown_mem rest ->
    a64_halted s = false ->
    a64_step s = a64_set_halted s true.
Proof.
  intros s rest Hpc Hmem Hhalt.
  assert (Hk3 : (3 < length a64_countdown_program)%nat) by (simpl; lia).
  assert (Hpc3 : a64_pc s = N.of_nat (4 * 3)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_countdown_program rest
    3%nat s a64_wfi
    Hk3 eq_refl a64_decode_encode_wfi Hpc3 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  reflexivity.
Qed.

Lemma a64_run_countdown_program :
  forall k s rest,
    (k < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_mem s = a64_countdown_mem rest ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat k ->
    a64_halted (a64_run (3 * k + 2)%nat s) = true /\
    a64_pc (a64_run (3 * k + 2)%nat s) = 12%N /\
    a64_reg (a64_run (3 * k + 2)%nat s) 5 = 0%N /\
    a64_mem (a64_run (3 * k + 2)%nat s) = a64_mem s /\
    a64_out (a64_run (3 * k + 2)%nat s) = a64_out s.
Proof.
  induction k as [|k' IH]; intros s rest Hk Hpc Hmem Hhalt Hreg.
  - change (a64_halted (a64_step (a64_step s)) = true /\
            a64_pc (a64_step (a64_step s)) = 12%N /\
            a64_reg (a64_step (a64_step s)) 5 = 0%N /\
            a64_mem (a64_step (a64_step s)) = a64_mem s /\
            a64_out (a64_step (a64_step s)) = a64_out s).
    assert (Hreg0 : a64_reg s 5 = 0%N).
    { rewrite Hreg. reflexivity. }
    set (s1 := a64_set_pc s 12%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_countdown_cbz_taken s rest); assumption. }
    assert (Hpc1 : a64_pc s1 = 12%N) by reflexivity.
    assert (Hmem1 : a64_mem s1 = a64_countdown_mem rest).
    { unfold s1. exact Hmem. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hstep2 : a64_step s1 = a64_set_halted s1 true).
    { apply (a64_step_countdown_wfi s1 rest); assumption. }
    rewrite Hstep1, Hstep2.
    split.
    + reflexivity.
    + split.
      * reflexivity.
      * split.
        -- change (a64_reg s 5 = 0%N). exact Hreg0.
        -- split; reflexivity.
  - assert (Hpos : (0 < S k')%nat) by lia.
    set (s1 := a64_set_pc s 4%N).
    set (s2 := a64_set_pc (a64_set_reg s1 5 (N.of_nat k')) 8%N).
    set (s3 := a64_set_pc s2 0%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_countdown_cbz_not_taken s rest (S k')); try assumption; lia. }
    assert (Hreg1 : a64_reg s1 5 = N.of_nat (S k')).
    { unfold s1. exact Hreg. }
    assert (Hmem1 : a64_mem s1 = a64_countdown_mem rest).
    { unfold s1. exact Hmem. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hpc1 : a64_pc s1 = 4%N) by reflexivity.
    assert (Hstep2 : a64_step s1 =
      a64_set_pc (a64_set_reg s1 5 (N.of_nat (S k' - 1)%nat)) 8%N).
    { apply (a64_step_countdown_sub s1 rest (S k')); try assumption; try lia; reflexivity. }
    assert (Hsubk : (S k' - 1)%nat = k') by lia.
    rewrite Hsubk in Hstep2.
    assert (Hstep2' : a64_step s1 = s2).
    { unfold s2. exact Hstep2. }
    assert (Hreg2 : a64_reg s2 5 = N.of_nat k').
    { unfold s2. apply a64_set_reg_same. }
    assert (Hmem2 : a64_mem s2 = a64_countdown_mem rest).
    { unfold s2. exact Hmem1. }
    assert (Hhalt2 : a64_halted s2 = false).
    { unfold s2. exact Hhalt1. }
    assert (Hpc2 : a64_pc s2 = 8%N) by reflexivity.
    assert (Hstep3 : a64_step s2 = s3).
    { unfold s3. apply (a64_step_countdown_branch s2 rest); assumption. }
    assert (Hrun3 : a64_run 3%nat s = s3).
    { change (a64_step (a64_step (a64_step s)) = s3).
      rewrite Hstep1, Hstep2', Hstep3. reflexivity. }
    assert (Hreg3 : a64_reg s3 5 = N.of_nat k').
    { unfold s3. exact Hreg2. }
    assert (Hmem3 : a64_mem s3 = a64_countdown_mem rest).
    { unfold s3. exact Hmem2. }
    assert (Hhalt3 : a64_halted s3 = false).
    { unfold s3. exact Hhalt2. }
    assert (Hpc3 : a64_pc s3 = 0%N) by reflexivity.
    assert (Hk' : (k' < 2 ^ 32)%nat) by lia.
    replace (3 * S k' + 2)%nat with (3 + (3 * k' + 2))%nat by lia.
    rewrite a64_run_add.
    rewrite Hrun3.
    exact (IH s3 rest Hk' Hpc3 Hmem3 Hhalt3 Hreg3).
Qed.

(** ** Symbolic accumulator loop *)

Lemma a64_add_w_succ :
  forall m,
    (S m < 2 ^ 32)%nat ->
    a64_add_w (N.of_nat m) 1%N = N.of_nat (S m).
Proof.
  intros m Hm.
  unfold a64_add_w.
  rewrite a64_N_of_nat_add1.
  replace (m + 1)%nat with (S m) by lia.
  apply a64_land_nat_counter. exact Hm.
Qed.

Definition a64_sum_program : list A64Instr :=
  [a64_cbz_w 5 4%N;
   a64_add_w_imm 6 6 1%N;
   a64_sub_w_imm 5 5 1%N;
   a64_b 0x3FFFFFD%N;
   a64_wfi].

Definition a64_sum_mem (rest : list N) : N -> N :=
  a64_program_mem a64_sum_program rest.

Lemma a64_decode_sum_cbz :
  a64_decode_word (a64_word (a64_cbz_w 5 4%N)) =
  Some (a64_cbz_w 5 4%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_sum_add :
  a64_decode_word (a64_word (a64_add_w_imm 6 6 1%N)) =
  Some (a64_add_w_imm 6 6 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_sum_branch :
  a64_decode_word (a64_word (a64_b 0x3FFFFFD%N)) =
  Some (a64_b 0x3FFFFFD%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_sum :
  a64_rel_target19 0%N 4%N = 16%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_sum :
  a64_rel_target 12%N 0x3FFFFFD%N = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_step_sum_cbz_taken :
  forall s rest,
    a64_pc s = 0%N ->
    a64_mem s = a64_sum_mem rest ->
    a64_halted s = false ->
    a64_reg s 5 = 0%N ->
    a64_step s = a64_set_pc s 16%N.
Proof.
  intros s rest Hpc Hmem Hhalt Hreg.
  assert (Hk0 : (0 < length a64_sum_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_sum_program rest
    0%nat s (a64_cbz_w 5 4%N)
    Hk0 eq_refl a64_decode_sum_cbz Hpc0 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  assert (Hmask0 : N.land 0%N a64_mask32 = 0%N) by (vm_compute; reflexivity).
  rewrite Hmask0.
  assert (Heq0 : N.eqb 0%N 0%N = true) by (apply N.eqb_eq; reflexivity).
  rewrite Heq0.
  rewrite a64_rel_target19_sum.
  reflexivity.
Qed.

Lemma a64_step_sum_cbz_not_taken :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_mem s = a64_sum_mem rest ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s = a64_set_pc s 4%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hmem Hhalt Hreg.
  assert (Hk0 : (0 < length a64_sum_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_sum_program rest
    0%nat s (a64_cbz_w 5 4%N)
    Hk0 eq_refl a64_decode_sum_cbz Hpc0 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  rewrite a64_land_nat_counter by exact Hlt.
  rewrite a64_N_eqb_of_nat_pos by exact Hpos.
  assert (Hadd : N.add 0%N 4%N = 4%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_sum_add :
  forall s rest m,
    (S m < 2 ^ 32)%nat ->
    a64_pc s = 4%N ->
    a64_mem s = a64_sum_mem rest ->
    a64_halted s = false ->
    a64_reg s 6 = N.of_nat m ->
    a64_step s =
      a64_set_pc (a64_set_reg s 6 (N.of_nat (S m))) 8%N.
Proof.
  intros s rest m Hm Hpc Hmem Hhalt Hreg.
  assert (Hk1 : (1 < length a64_sum_program)%nat) by (simpl; lia).
  assert (Hpc1 : a64_pc s = N.of_nat (4 * 1)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_noncontrol a64_sum_program rest
    1%nat s (a64_add_w_imm 6 6 1%N)
    Hk1 eq_refl a64_decode_sum_add Hpc1 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg. cbn [Nat.eqb].
  assert (Hland1 : N.land 1%N 0xFFF%N = 1%N) by (vm_compute; reflexivity).
  rewrite Hland1.
  rewrite (a64_add_w_succ m Hm).
  rewrite Hpc.
  assert (Hadd : N.add 4%N 4%N = 8%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_sum_sub :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 8%N ->
    a64_mem s = a64_sum_mem rest ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s =
      a64_set_pc (a64_set_reg s 5 (N.of_nat (n - 1)%nat)) 12%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hmem Hhalt Hreg.
  assert (Hk2 : (2 < length a64_sum_program)%nat) by (simpl; lia).
  assert (Hpc2 : a64_pc s = N.of_nat (4 * 2)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_noncontrol a64_sum_program rest
    2%nat s (a64_sub_w_imm 5 5 1%N)
    Hk2 eq_refl a64_decode_countdown_sub Hpc2 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg. cbn [Nat.eqb].
  assert (Hland1 : N.land 1%N 0xFFF%N = 1%N) by (vm_compute; reflexivity).
  rewrite Hland1.
  rewrite a64_sub_w_pred by assumption.
  rewrite Hpc.
  assert (Hadd : N.add 8%N 4%N = 12%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_sum_branch :
  forall s rest,
    a64_pc s = 12%N ->
    a64_mem s = a64_sum_mem rest ->
    a64_halted s = false ->
    a64_step s = a64_set_pc s 0%N.
Proof.
  intros s rest Hpc Hmem Hhalt.
  assert (Hk3 : (3 < length a64_sum_program)%nat) by (simpl; lia).
  assert (Hpc3 : a64_pc s = N.of_nat (4 * 3)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_sum_program rest
    3%nat s (a64_b 0x3FFFFFD%N)
    Hk3 eq_refl a64_decode_sum_branch Hpc3 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc.
  rewrite a64_rel_target_sum.
  reflexivity.
Qed.

Lemma a64_step_sum_wfi :
  forall s rest,
    a64_pc s = 16%N ->
    a64_mem s = a64_sum_mem rest ->
    a64_halted s = false ->
    a64_step s = a64_set_halted s true.
Proof.
  intros s rest Hpc Hmem Hhalt.
  assert (Hk4 : (4 < length a64_sum_program)%nat) by (simpl; lia).
  assert (Hpc4 : a64_pc s = N.of_nat (4 * 4)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_sum_program rest
    4%nat s a64_wfi
    Hk4 eq_refl a64_decode_encode_wfi Hpc4 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  reflexivity.
Qed.

Lemma a64_run_sum_program :
  forall k m s rest,
    (m + k < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_mem s = a64_sum_mem rest ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat k ->
    a64_reg s 6 = N.of_nat m ->
    a64_halted (a64_run (4 * k + 2)%nat s) = true /\
    a64_pc (a64_run (4 * k + 2)%nat s) = 16%N /\
    a64_reg (a64_run (4 * k + 2)%nat s) 5 = 0%N /\
    a64_reg (a64_run (4 * k + 2)%nat s) 6 = N.of_nat (m + k) /\
    a64_mem (a64_run (4 * k + 2)%nat s) = a64_mem s /\
    a64_out (a64_run (4 * k + 2)%nat s) = a64_out s.
Proof.
  induction k as [|k' IH]; intros m s rest Hbound Hpc Hmem Hhalt Hreg5 Hreg6.
  - change (a64_halted (a64_step (a64_step s)) = true /\
            a64_pc (a64_step (a64_step s)) = 16%N /\
            a64_reg (a64_step (a64_step s)) 5 = 0%N /\
            a64_reg (a64_step (a64_step s)) 6 = N.of_nat (m + 0)%nat /\
            a64_mem (a64_step (a64_step s)) = a64_mem s /\
            a64_out (a64_step (a64_step s)) = a64_out s).
    assert (Hreg50 : a64_reg s 5 = 0%N).
    { rewrite Hreg5. reflexivity. }
    set (s1 := a64_set_pc s 16%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_sum_cbz_taken s rest); assumption. }
    assert (Hpc1 : a64_pc s1 = 16%N) by reflexivity.
    assert (Hmem1 : a64_mem s1 = a64_sum_mem rest).
    { unfold s1. exact Hmem. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hstep2 : a64_step s1 = a64_set_halted s1 true).
    { apply (a64_step_sum_wfi s1 rest); assumption. }
    rewrite Hstep1, Hstep2.
    split.
    + reflexivity.
    + split.
      * reflexivity.
      * split.
        -- change (a64_reg s 5 = 0%N). exact Hreg50.
        -- split.
           ++ change (a64_reg s 6 = N.of_nat (m + 0)%nat).
              replace (m + 0)%nat with m by lia.
              exact Hreg6.
           ++ split; reflexivity.
  - assert (Hpos : (0 < S k')%nat) by lia.
    assert (Hlt : (S k' < 2 ^ 32)%nat) by lia.
    set (s1 := a64_set_pc s 4%N).
    set (s2 := a64_set_pc (a64_set_reg s1 6 (N.of_nat (S m))) 8%N).
    set (s3 := a64_set_pc (a64_set_reg s2 5 (N.of_nat k')) 12%N).
    set (s4 := a64_set_pc s3 0%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_sum_cbz_not_taken s rest (S k'));
        try assumption; try lia. }
    assert (Hreg51 : a64_reg s1 5 = N.of_nat (S k')).
    { unfold s1. exact Hreg5. }
    assert (Hreg61 : a64_reg s1 6 = N.of_nat m).
    { unfold s1. exact Hreg6. }
    assert (Hmem1 : a64_mem s1 = a64_sum_mem rest).
    { unfold s1. exact Hmem. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hpc1 : a64_pc s1 = 4%N) by reflexivity.
    assert (HmS : (S m < 2 ^ 32)%nat) by lia.
    assert (Hstep2 : a64_step s1 = s2).
    { unfold s2. apply (a64_step_sum_add s1 rest m HmS);
        assumption. }
    assert (Hreg62 : a64_reg s2 6 = N.of_nat (S m)).
    { unfold s2. apply a64_set_reg_same. }
    assert (Hreg52 : a64_reg s2 5 = N.of_nat (S k')).
    { unfold s2. change (a64_reg (a64_set_reg s1 6 (N.of_nat (S m))) 5 =
        N.of_nat (S k')).
      rewrite (a64_set_reg_other s1 6 (N.of_nat (S m)) 5) by discriminate.
      exact Hreg51. }
    assert (Hmem2 : a64_mem s2 = a64_sum_mem rest).
    { unfold s2. exact Hmem1. }
    assert (Hhalt2 : a64_halted s2 = false).
    { unfold s2. exact Hhalt1. }
    assert (Hpc2 : a64_pc s2 = 8%N) by reflexivity.
    assert (Hstep3r : a64_step s2 =
      a64_set_pc (a64_set_reg s2 5 (N.of_nat (S k' - 1)%nat)) 12%N).
    { apply (a64_step_sum_sub s2 rest (S k')); try assumption; try lia. }
    assert (Hsubk : (S k' - 1)%nat = k') by lia.
    rewrite Hsubk in Hstep3r.
    assert (Hstep3 : a64_step s2 = s3).
    { unfold s3. exact Hstep3r. }
    assert (Hreg53 : a64_reg s3 5 = N.of_nat k').
    { unfold s3. change (a64_reg (a64_set_reg s2 5 (N.of_nat k')) 5 =
        N.of_nat k').
      apply a64_set_reg_same. }
    assert (Hreg63 : a64_reg s3 6 = N.of_nat (S m)).
    { unfold s3. change (a64_reg (a64_set_reg s2 5 (N.of_nat k')) 6 =
        N.of_nat (S m)).
      rewrite (a64_set_reg_other s2 5 (N.of_nat k') 6) by discriminate.
      exact Hreg62. }
    assert (Hmem3 : a64_mem s3 = a64_sum_mem rest).
    { unfold s3. exact Hmem2. }
    assert (Hhalt3 : a64_halted s3 = false).
    { unfold s3. exact Hhalt2. }
    assert (Hpc3 : a64_pc s3 = 12%N) by reflexivity.
    assert (Hstep4 : a64_step s3 = s4).
    { unfold s4. apply (a64_step_sum_branch s3 rest); assumption. }
    assert (Hrun4 : a64_run 4%nat s = s4).
    { change (a64_step (a64_step (a64_step (a64_step s))) = s4).
      rewrite Hstep1, Hstep2, Hstep3, Hstep4. reflexivity. }
    assert (Hreg54 : a64_reg s4 5 = N.of_nat k').
    { unfold s4. exact Hreg53. }
    assert (Hreg64 : a64_reg s4 6 = N.of_nat (S m)).
    { unfold s4. exact Hreg63. }
    assert (Hmem4 : a64_mem s4 = a64_sum_mem rest).
    { unfold s4. exact Hmem3. }
    assert (Hhalt4 : a64_halted s4 = false).
    { unfold s4. exact Hhalt3. }
    assert (Hpc4 : a64_pc s4 = 0%N) by reflexivity.
    assert (Hbound' : ((S m) + k' < 2 ^ 32)%nat) by lia.
    replace (4 * S k' + 2)%nat with (4 + (4 * k' + 2))%nat by lia.
    rewrite a64_run_add.
    rewrite Hrun4.
    replace (m + S k')%nat with ((S m) + k')%nat by lia.
    exact (IH (S m) s4 rest Hbound' Hpc4 Hmem4 Hhalt4 Hreg54 Hreg64).
Qed.

(** ** Symbolic UART output loop *)

Lemma a64_lt_neq_uart :
  forall x, (x < 0x09000000)%N -> x <> 0x09000000%N.
Proof.
  intros x Hlt Heq.
  rewrite Heq in Hlt.
  exact (N.lt_irrefl _ Hlt).
Qed.

Definition a64_uart_overwrite_ok
    (mem base : N -> N) : Prop :=
  forall a, a <> 0x09000000%N -> mem a = base a.

Lemma a64_fetch32_uart_overwrite_far :
  forall mem base x,
    a64_uart_overwrite_ok mem base ->
    (x < 0x09000000)%N ->
    (N.add x 1%N < 0x09000000)%N ->
    (N.add x 2%N < 0x09000000)%N ->
    (N.add x 3%N < 0x09000000)%N ->
    a64_fetch32 mem x = a64_fetch32 base x.
Proof.
  intros mem base x Hok H0 H1 H2 H3.
  unfold a64_fetch32, a64_byte.
  rewrite (Hok x (a64_lt_neq_uart x H0)).
  rewrite (Hok (N.add x 1%N) (a64_lt_neq_uart _ H1)).
  rewrite (Hok (N.add x 2%N) (a64_lt_neq_uart _ H2)).
  rewrite (Hok (N.add x 3%N) (a64_lt_neq_uart _ H3)).
  reflexivity.
Qed.

Lemma a64_land_small_byte :
  forall b, (b < 256)%N -> N.land b a64_mask32 = b.
Proof.
  intros b Hb.
  apply a64_N_land_mask32_small.
  eapply N.lt_trans; [exact Hb | vm_compute; reflexivity].
Qed.

Lemma a64_land_small_byte_ff :
  forall b, (b < 256)%N -> N.land b 0xFF%N = b.
Proof.
  intros b Hb.
  assert (Hff : 0xFF%N = N.ones 8) by (vm_compute; reflexivity).
  rewrite Hff, N.land_ones.
  apply N.mod_small.
  change (b < 256)%N. exact Hb.
Qed.

Lemma a64_uart_overwrite_ok_set_mem :
  forall s base v,
    a64_uart_overwrite_ok (a64_mem s) base ->
    a64_uart_overwrite_ok (a64_mem (a64_set_mem s 0x09000000%N v)) base.
Proof.
  intros s base v Hok x Hx.
  unfold a64_uart_overwrite_ok in *.
  rewrite (a64_set_mem_other s 0x09000000%N v x Hx).
  apply Hok. exact Hx.
Qed.

Definition a64_output_program : list A64Instr :=
  [a64_cbz_w 5 4%N;
   a64_str_w 6 1 0%N;
   a64_sub_w_imm 5 5 1%N;
   a64_b 0x3FFFFFD%N;
   a64_wfi].

Definition a64_output_mem (rest : list N) : N -> N :=
  a64_load_bytes (a64_program_bytes a64_output_program ++ rest).

Lemma a64_decode_output_str :
  a64_decode_word (a64_word (a64_str_w 6 1 0%N)) =
  Some (a64_str_w 6 1 0%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_fetch32_output_nth :
  forall mem rest k,
    (k < length a64_output_program)%nat ->
    a64_uart_overwrite_ok mem (a64_output_mem rest) ->
    a64_fetch32 mem (N.of_nat (4 * k)) =
    N.land (a64_word (nth k a64_output_program a64_nop)) 0xFFFFFFFF%N.
Proof.
  intros mem rest k Hk Hok.
  destruct k as [|[|[|[|[|k]]]]].
  - change (a64_fetch32 mem 0%N =
      N.land (a64_word (nth 0 a64_output_program a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 0%N =
      a64_fetch32 (a64_output_mem rest) 0%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    unfold a64_output_mem.
    replace 0%N with (N.of_nat (4 * 0)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth a64_output_program rest 0%nat
      ltac:(simpl; lia)).
    reflexivity.
  - change (a64_fetch32 mem 4%N =
      N.land (a64_word (nth 1 a64_output_program a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 4%N =
      a64_fetch32 (a64_output_mem rest) 4%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    unfold a64_output_mem.
    replace 4%N with (N.of_nat (4 * 1)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth a64_output_program rest 1%nat
      ltac:(simpl; lia)).
    reflexivity.
  - change (a64_fetch32 mem 8%N =
      N.land (a64_word (nth 2 a64_output_program a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 8%N =
      a64_fetch32 (a64_output_mem rest) 8%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    unfold a64_output_mem.
    replace 8%N with (N.of_nat (4 * 2)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth a64_output_program rest 2%nat
      ltac:(simpl; lia)).
    reflexivity.
  - change (a64_fetch32 mem 12%N =
      N.land (a64_word (nth 3 a64_output_program a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 12%N =
      a64_fetch32 (a64_output_mem rest) 12%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    unfold a64_output_mem.
    replace 12%N with (N.of_nat (4 * 3)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth a64_output_program rest 3%nat
      ltac:(simpl; lia)).
    reflexivity.
  - change (a64_fetch32 mem 16%N =
      N.land (a64_word (nth 4 a64_output_program a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 16%N =
      a64_fetch32 (a64_output_mem rest) 16%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    unfold a64_output_mem.
    replace 16%N with (N.of_nat (4 * 4)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth a64_output_program rest 4%nat
      ltac:(simpl; lia)).
    reflexivity.
  - simpl in Hk. lia.
Qed.

Lemma a64_fetch_instr_output_nth :
  forall s rest k i,
    (k < length a64_output_program)%nat ->
    nth k a64_output_program a64_nop = i ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_uart_overwrite_ok (a64_mem s) (a64_output_mem rest) ->
    a64_fetch_instr s = a64_decode_word (a64_word i).
Proof.
  intros s rest k i Hk Hnth Hpc Hok.
  subst i.
  unfold a64_fetch_instr.
  rewrite Hpc.
  rewrite (a64_fetch32_output_nth (a64_mem s) rest k Hk Hok).
  rewrite a64_decode_word_mask32.
  reflexivity.
Qed.

Lemma a64_step_output_cbz_taken :
  forall s rest,
    a64_pc s = 0%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_output_mem rest) ->
    a64_halted s = false ->
    a64_reg s 5 = 0%N ->
    a64_step s = a64_set_pc s 16%N.
Proof.
  intros s rest Hpc Hok Hhalt Hreg.
  assert (Hk0 : (0 < length a64_output_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_cbz_w 5 4%N)).
  { rewrite (a64_fetch_instr_output_nth s rest 0%nat
      (a64_cbz_w 5 4%N) Hk0 eq_refl Hpc0 Hok).
    apply a64_decode_sum_cbz. }
  rewrite (a64_step_of_fetch s (a64_cbz_w 5 4%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  assert (Hmask0 : N.land 0%N a64_mask32 = 0%N) by (vm_compute; reflexivity).
  rewrite Hmask0.
  assert (Heq0 : N.eqb 0%N 0%N = true) by (apply N.eqb_eq; reflexivity).
  rewrite Heq0.
  rewrite a64_rel_target19_sum.
  reflexivity.
Qed.

Lemma a64_step_output_cbz_not_taken :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_output_mem rest) ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s = a64_set_pc s 4%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hok Hhalt Hreg.
  assert (Hk0 : (0 < length a64_output_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_cbz_w 5 4%N)).
  { rewrite (a64_fetch_instr_output_nth s rest 0%nat
      (a64_cbz_w 5 4%N) Hk0 eq_refl Hpc0 Hok).
    apply a64_decode_sum_cbz. }
  rewrite (a64_step_of_fetch s (a64_cbz_w 5 4%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  rewrite a64_land_nat_counter by exact Hlt.
  rewrite a64_N_eqb_of_nat_pos by exact Hpos.
  assert (Hadd : N.add 0%N 4%N = 4%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_output_str :
  forall s rest b,
    (b < 256)%N ->
    a64_pc s = 4%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_output_mem rest) ->
    a64_halted s = false ->
    a64_reg s 1 = 0x09000000%N ->
    a64_reg s 6 = b ->
    a64_step s =
      a64_set_pc
        (a64_append_out (a64_set_mem s 0x09000000%N b) b) 8%N.
Proof.
  intros s rest b Hb Hpc Hok Hhalt Hreg1 Hreg6.
  assert (Hk1 : (1 < length a64_output_program)%nat) by (simpl; lia).
  assert (Hpc1 : a64_pc s = N.of_nat (4 * 1)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_str_w 6 1 0%N)).
  { rewrite (a64_fetch_instr_output_nth s rest 1%nat
      (a64_str_w 6 1 0%N) Hk1 eq_refl Hpc1 Hok).
    apply a64_decode_output_str. }
  rewrite (a64_step_of_fetch s (a64_str_w 6 1 0%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg1. cbn [Nat.eqb].
  rewrite a64_offset_addr_uart_zero.
  rewrite Hreg6. cbn [Nat.eqb].
  rewrite a64_land_small_byte by exact Hb.
  rewrite a64_land_small_byte_ff by exact Hb.
  assert (Huart : N.eqb 0x09000000%N 0x09000000%N = true).
  { apply N.eqb_eq. reflexivity. }
  rewrite Huart.
  rewrite Hpc.
  assert (Hadd : N.add 4%N 4%N = 8%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_output_sub :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 8%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_output_mem rest) ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s =
      a64_set_pc (a64_set_reg s 5 (N.of_nat (n - 1)%nat)) 12%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hok Hhalt Hreg.
  assert (Hk2 : (2 < length a64_output_program)%nat) by (simpl; lia).
  assert (Hpc2 : a64_pc s = N.of_nat (4 * 2)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_sub_w_imm 5 5 1%N)).
  { rewrite (a64_fetch_instr_output_nth s rest 2%nat
      (a64_sub_w_imm 5 5 1%N) Hk2 eq_refl Hpc2 Hok).
    apply a64_decode_countdown_sub. }
  rewrite (a64_step_of_fetch s (a64_sub_w_imm 5 5 1%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg. cbn [Nat.eqb].
  assert (Hland1 : N.land 1%N 0xFFF%N = 1%N) by (vm_compute; reflexivity).
  rewrite Hland1.
  rewrite a64_sub_w_pred by assumption.
  rewrite Hpc.
  assert (Hadd : N.add 8%N 4%N = 12%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_output_branch :
  forall s rest,
    a64_pc s = 12%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_output_mem rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_pc s 0%N.
Proof.
  intros s rest Hpc Hok Hhalt.
  assert (Hk3 : (3 < length a64_output_program)%nat) by (simpl; lia).
  assert (Hpc3 : a64_pc s = N.of_nat (4 * 3)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_b 0x3FFFFFD%N)).
  { rewrite (a64_fetch_instr_output_nth s rest 3%nat
      (a64_b 0x3FFFFFD%N) Hk3 eq_refl Hpc3 Hok).
    apply a64_decode_sum_branch. }
  rewrite (a64_step_of_fetch s (a64_b 0x3FFFFFD%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc.
  rewrite a64_rel_target_sum.
  reflexivity.
Qed.

Lemma a64_step_output_wfi :
  forall s rest,
    a64_pc s = 16%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_output_mem rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_halted s true.
Proof.
  intros s rest Hpc Hok Hhalt.
  assert (Hk4 : (4 < length a64_output_program)%nat) by (simpl; lia).
  assert (Hpc4 : a64_pc s = N.of_nat (4 * 4)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some a64_wfi).
  { rewrite (a64_fetch_instr_output_nth s rest 4%nat a64_wfi
      Hk4 eq_refl Hpc4 Hok).
    apply a64_decode_encode_wfi. }
  rewrite (a64_step_of_fetch s a64_wfi Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  reflexivity.
Qed.

Lemma a64_run_output_program :
  forall k b s rest,
    (k < 2 ^ 32)%nat ->
    (b < 256)%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_output_mem rest) ->
    a64_pc s = 0%N ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat k ->
    a64_reg s 1 = 0x09000000%N ->
    a64_reg s 6 = b ->
    a64_halted (a64_run (4 * k + 2)%nat s) = true /\
    a64_pc (a64_run (4 * k + 2)%nat s) = 16%N /\
    a64_reg (a64_run (4 * k + 2)%nat s) 5 = 0%N /\
    a64_reg (a64_run (4 * k + 2)%nat s) 6 = b /\
    a64_out (a64_run (4 * k + 2)%nat s) = a64_out s ++ repeat b k /\
    a64_uart_overwrite_ok
      (a64_mem (a64_run (4 * k + 2)%nat s)) (a64_output_mem rest).
Proof.
  induction k as [|k' IH]; intros b s rest Hk Hb Hok Hpc Hhalt Hreg5 Hreg1 Hreg6.
  - change (a64_halted (a64_step (a64_step s)) = true /\
            a64_pc (a64_step (a64_step s)) = 16%N /\
            a64_reg (a64_step (a64_step s)) 5 = 0%N /\
            a64_reg (a64_step (a64_step s)) 6 = b /\
            a64_out (a64_step (a64_step s)) = a64_out s ++ repeat b 0 /\
            a64_uart_overwrite_ok
              (a64_mem (a64_step (a64_step s))) (a64_output_mem rest)).
    assert (Hreg50 : a64_reg s 5 = 0%N).
    { rewrite Hreg5. reflexivity. }
    set (s1 := a64_set_pc s 16%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_output_cbz_taken s rest); assumption. }
    assert (Hpc1 : a64_pc s1 = 16%N) by reflexivity.
    assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1) (a64_output_mem rest)).
    { unfold s1. exact Hok. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hstep2 : a64_step s1 = a64_set_halted s1 true).
    { apply (a64_step_output_wfi s1 rest); assumption. }
    rewrite Hstep1, Hstep2.
    split.
    + reflexivity.
    + split.
      * reflexivity.
      * split.
        -- change (a64_reg s 5 = 0%N). exact Hreg50.
        -- split.
           ++ change (a64_reg s 6 = b). exact Hreg6.
           ++ split.
              ** change (a64_out s = a64_out s ++ repeat b 0).
                 change (a64_out s = a64_out s ++ (@nil N)).
                 rewrite app_nil_r. reflexivity.
              ** change (a64_uart_overwrite_ok (a64_mem s) (a64_output_mem rest)).
                 exact Hok.
  - assert (Hpos : (0 < S k')%nat) by lia.
    assert (Hlt : (S k' < 2 ^ 32)%nat) by lia.
    set (s1 := a64_set_pc s 4%N).
    set (s2 := a64_set_pc
      (a64_append_out (a64_set_mem s1 0x09000000%N b) b) 8%N).
    set (s3 := a64_set_pc (a64_set_reg s2 5 (N.of_nat k')) 12%N).
    set (s4 := a64_set_pc s3 0%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_output_cbz_not_taken s rest (S k'));
        try assumption; try lia. }
    assert (Hreg51 : a64_reg s1 5 = N.of_nat (S k')).
    { unfold s1. exact Hreg5. }
    assert (Hreg11 : a64_reg s1 1 = 0x09000000%N).
    { unfold s1. exact Hreg1. }
    assert (Hreg61 : a64_reg s1 6 = b).
    { unfold s1. exact Hreg6. }
    assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1) (a64_output_mem rest)).
    { unfold s1. exact Hok. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hpc1 : a64_pc s1 = 4%N) by reflexivity.
    assert (Hstep2 : a64_step s1 = s2).
    { unfold s2. apply (a64_step_output_str s1 rest b Hb);
        assumption. }
    assert (Hok2 : a64_uart_overwrite_ok (a64_mem s2) (a64_output_mem rest)).
    { unfold s2.
      change (a64_uart_overwrite_ok
        (a64_mem (a64_set_mem s1 0x09000000%N b)) (a64_output_mem rest)).
      apply a64_uart_overwrite_ok_set_mem. exact Hok1. }
    assert (Hreg52 : a64_reg s2 5 = N.of_nat (S k')).
    { unfold s2. exact Hreg51. }
    assert (Hreg12 : a64_reg s2 1 = 0x09000000%N).
    { unfold s2. exact Hreg11. }
    assert (Hreg62 : a64_reg s2 6 = b).
    { unfold s2. exact Hreg61. }
    assert (Hhalt2 : a64_halted s2 = false).
    { unfold s2. exact Hhalt1. }
    assert (Hpc2 : a64_pc s2 = 8%N) by reflexivity.
    assert (Hout2 : a64_out s2 = a64_out s ++ [b]).
    { unfold s2, s1.
      cbn [a64_out a64_set_pc a64_set_reg a64_set_mem a64_append_out].
      reflexivity. }
    assert (Hstep3r : a64_step s2 =
      a64_set_pc (a64_set_reg s2 5 (N.of_nat (S k' - 1)%nat)) 12%N).
    { apply (a64_step_output_sub s2 rest (S k')); try assumption; try lia. }
    assert (Hsubk : (S k' - 1)%nat = k') by lia.
    rewrite Hsubk in Hstep3r.
    assert (Hstep3 : a64_step s2 = s3).
    { unfold s3. exact Hstep3r. }
    assert (Hok3 : a64_uart_overwrite_ok (a64_mem s3) (a64_output_mem rest)).
    { unfold s3. exact Hok2. }
    assert (Hreg53 : a64_reg s3 5 = N.of_nat k').
    { unfold s3. change (a64_reg (a64_set_reg s2 5 (N.of_nat k')) 5 =
        N.of_nat k').
      apply a64_set_reg_same. }
    assert (Hreg13 : a64_reg s3 1 = 0x09000000%N).
    { unfold s3. change (a64_reg (a64_set_reg s2 5 (N.of_nat k')) 1 =
        0x09000000%N).
      rewrite (a64_set_reg_other s2 5 (N.of_nat k') 1) by discriminate.
      exact Hreg12. }
    assert (Hreg63 : a64_reg s3 6 = b).
    { unfold s3. change (a64_reg (a64_set_reg s2 5 (N.of_nat k')) 6 = b).
      rewrite (a64_set_reg_other s2 5 (N.of_nat k') 6) by discriminate.
      exact Hreg62. }
    assert (Hhalt3 : a64_halted s3 = false).
    { unfold s3. exact Hhalt2. }
    assert (Hpc3 : a64_pc s3 = 12%N) by reflexivity.
    assert (Hstep4 : a64_step s3 = s4).
    { unfold s4. apply (a64_step_output_branch s3 rest); assumption. }
    assert (Hrun4 : a64_run 4%nat s = s4).
    { change (a64_step (a64_step (a64_step (a64_step s))) = s4).
      rewrite Hstep1, Hstep2, Hstep3, Hstep4. reflexivity. }
    assert (Hok4 : a64_uart_overwrite_ok (a64_mem s4) (a64_output_mem rest)).
    { unfold s4. exact Hok3. }
    assert (Hreg54 : a64_reg s4 5 = N.of_nat k').
    { unfold s4. exact Hreg53. }
    assert (Hreg14 : a64_reg s4 1 = 0x09000000%N).
    { unfold s4. exact Hreg13. }
    assert (Hreg64 : a64_reg s4 6 = b).
    { unfold s4. exact Hreg63. }
    assert (Hhalt4 : a64_halted s4 = false).
    { unfold s4. exact Hhalt3. }
    assert (Hpc4 : a64_pc s4 = 0%N) by reflexivity.
    assert (Hout4 : a64_out s4 = a64_out s ++ [b]).
    { unfold s4, s3. exact Hout2. }
    assert (Hk' : (k' < 2 ^ 32)%nat) by lia.
    destruct (IH b s4 rest Hk' Hb Hok4 Hpc4 Hhalt4 Hreg54 Hreg14 Hreg64)
      as [Hh [Hpcr [Hr5 [Hr6 [Houtr Hokr]]]]].
    replace (4 * S k' + 2)%nat with (4 + (4 * k' + 2))%nat by lia.
    rewrite a64_run_add.
    rewrite Hrun4.
    split.
    + exact Hh.
    + split.
      * exact Hpcr.
      * split.
        -- exact Hr5.
        -- split.
           ++ exact Hr6.
           ++ split.
              ** rewrite Houtr, Hout4.
                 rewrite <- app_assoc.
                 reflexivity.
              ** exact Hokr.
Qed.

(** ** Symbolic counting UART output loop *)

Lemma a64_two32_gt_256 : (256 < 2 ^ 32)%nat.
Proof.
  change (2 ^ 8 < 2 ^ 32)%nat.
  apply Nat.pow_lt_mono_r; lia.
Qed.

Lemma a64_N_of_nat_lt_of_nat_lt :
  forall n m, (n < m)%nat -> (N.of_nat n < N.of_nat m)%N.
Proof.
  intros n m H.
  unfold N.lt.
  rewrite N2Nat.inj_compare.
  rewrite !Nat2N.id.
  apply PeanoNat.Nat.compare_lt_iff. exact H.
Qed.

Lemma a64_N_of_nat_lt_256 :
  forall m, (m < 256)%nat -> (N.of_nat m < 256)%N.
Proof.
  intros m Hm.
  change (N.of_nat m < N.of_nat 256)%N.
  apply a64_N_of_nat_lt_of_nat_lt. exact Hm.
Qed.

Lemma a64_fetch32_program_uart_overwrite :
  forall mem is rest k,
    (length is <= 7)%nat ->
    (k < length is)%nat ->
    a64_uart_overwrite_ok mem
      (a64_load_bytes (a64_program_bytes is ++ rest)) ->
    a64_fetch32 mem (N.of_nat (4 * k)) =
    N.land (a64_word (nth k is a64_nop)) 0xFFFFFFFF%N.
Proof.
  intros mem is rest k Hlen Hk Hok.
  destruct k as [|[|[|[|[|[|[|k]]]]]]].
  - change (a64_fetch32 mem 0%N =
      N.land (a64_word (nth 0 is a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 0%N =
      a64_fetch32 (a64_load_bytes (a64_program_bytes is ++ rest)) 0%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    replace 0%N with (N.of_nat (4 * 0)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth is rest 0%nat ltac:(exact Hk)).
    reflexivity.
  - change (a64_fetch32 mem 4%N =
      N.land (a64_word (nth 1 is a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 4%N =
      a64_fetch32 (a64_load_bytes (a64_program_bytes is ++ rest)) 4%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    replace 4%N with (N.of_nat (4 * 1)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth is rest 1%nat ltac:(exact Hk)).
    reflexivity.
  - change (a64_fetch32 mem 8%N =
      N.land (a64_word (nth 2 is a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 8%N =
      a64_fetch32 (a64_load_bytes (a64_program_bytes is ++ rest)) 8%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    replace 8%N with (N.of_nat (4 * 2)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth is rest 2%nat ltac:(exact Hk)).
    reflexivity.
  - change (a64_fetch32 mem 12%N =
      N.land (a64_word (nth 3 is a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 12%N =
      a64_fetch32 (a64_load_bytes (a64_program_bytes is ++ rest)) 12%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    replace 12%N with (N.of_nat (4 * 3)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth is rest 3%nat ltac:(exact Hk)).
    reflexivity.
  - change (a64_fetch32 mem 16%N =
      N.land (a64_word (nth 4 is a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 16%N =
      a64_fetch32 (a64_load_bytes (a64_program_bytes is ++ rest)) 16%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    replace 16%N with (N.of_nat (4 * 4)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth is rest 4%nat ltac:(exact Hk)).
    reflexivity.
  - change (a64_fetch32 mem 20%N =
      N.land (a64_word (nth 5 is a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 20%N =
      a64_fetch32 (a64_load_bytes (a64_program_bytes is ++ rest)) 20%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    replace 20%N with (N.of_nat (4 * 5)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth is rest 5%nat ltac:(exact Hk)).
    reflexivity.
  - change (a64_fetch32 mem 24%N =
      N.land (a64_word (nth 6 is a64_nop)) 0xFFFFFFFF%N).
    assert (Hfar : a64_fetch32 mem 24%N =
      a64_fetch32 (a64_load_bytes (a64_program_bytes is ++ rest)) 24%N).
    { apply a64_fetch32_uart_overwrite_far;
        [exact Hok
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity
        | vm_compute; reflexivity]. }
    rewrite Hfar.
    replace 24%N with (N.of_nat (4 * 6)%nat) by reflexivity.
    rewrite (a64_fetch32_program_nth is rest 6%nat ltac:(exact Hk)).
    reflexivity.
  - simpl in Hlen. lia.
Qed.

Lemma a64_fetch_instr_program_uart_nth :
  forall s is rest k i,
    (length is <= 7)%nat ->
    (k < length is)%nat ->
    nth k is a64_nop = i ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_uart_overwrite_ok (a64_mem s)
      (a64_load_bytes (a64_program_bytes is ++ rest)) ->
    a64_fetch_instr s = a64_decode_word (a64_word i).
Proof.
  intros s is rest k i Hlen Hk Hnth Hpc Hok.
  subst i.
  unfold a64_fetch_instr.
  rewrite Hpc.
  rewrite (a64_fetch32_program_uart_overwrite (a64_mem s) is rest k
    Hlen Hk Hok).
  rewrite a64_decode_word_mask32.
  reflexivity.
Qed.

Fixpoint a64_counting_output (m k : nat) : list N :=
  match k with
  | 0%nat => []
  | S k' => N.of_nat m :: a64_counting_output (S m) k'
  end.

Definition a64_count_program : list A64Instr :=
  [a64_cbz_w 5 5%N;
   a64_str_w 6 1 0%N;
   a64_add_w_imm 6 6 1%N;
   a64_sub_w_imm 5 5 1%N;
   a64_b 0x3FFFFFC%N;
   a64_wfi].

Definition a64_count_mem (rest : list N) : N -> N :=
  a64_load_bytes (a64_program_bytes a64_count_program ++ rest).

Lemma a64_decode_count_cbz :
  a64_decode_word (a64_word (a64_cbz_w 5 5%N)) =
  Some (a64_cbz_w 5 5%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_count_branch :
  a64_decode_word (a64_word (a64_b 0x3FFFFFC%N)) =
  Some (a64_b 0x3FFFFFC%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_count :
  a64_rel_target19 0%N 5%N = 20%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target_count :
  a64_rel_target 16%N 0x3FFFFFC%N = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_step_count_cbz_taken :
  forall s rest,
    a64_pc s = 0%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_count_mem rest) ->
    a64_halted s = false ->
    a64_reg s 5 = 0%N ->
    a64_step s = a64_set_pc s 20%N.
Proof.
  intros s rest Hpc Hok Hhalt Hreg.
  assert (Hlen : (length a64_count_program <= 7)%nat) by (simpl; lia).
  assert (Hk0 : (0 < length a64_count_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_cbz_w 5 5%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_count_program rest
      0%nat (a64_cbz_w 5 5%N) Hlen Hk0 eq_refl Hpc0 Hok).
    apply a64_decode_count_cbz. }
  rewrite (a64_step_of_fetch s (a64_cbz_w 5 5%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  assert (Hmask0 : N.land 0%N a64_mask32 = 0%N) by (vm_compute; reflexivity).
  rewrite Hmask0.
  assert (Heq0 : N.eqb 0%N 0%N = true) by (apply N.eqb_eq; reflexivity).
  rewrite Heq0.
  rewrite a64_rel_target19_count.
  reflexivity.
Qed.

Lemma a64_step_count_cbz_not_taken :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_count_mem rest) ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s = a64_set_pc s 4%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hok Hhalt Hreg.
  assert (Hlen : (length a64_count_program <= 7)%nat) by (simpl; lia).
  assert (Hk0 : (0 < length a64_count_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_cbz_w 5 5%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_count_program rest
      0%nat (a64_cbz_w 5 5%N) Hlen Hk0 eq_refl Hpc0 Hok).
    apply a64_decode_count_cbz. }
  rewrite (a64_step_of_fetch s (a64_cbz_w 5 5%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  rewrite a64_land_nat_counter by exact Hlt.
  rewrite a64_N_eqb_of_nat_pos by exact Hpos.
  assert (Hadd : N.add 0%N 4%N = 4%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_count_str :
  forall s rest b,
    (b < 256)%N ->
    a64_pc s = 4%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_count_mem rest) ->
    a64_halted s = false ->
    a64_reg s 1 = 0x09000000%N ->
    a64_reg s 6 = b ->
    a64_step s =
      a64_set_pc
        (a64_append_out (a64_set_mem s 0x09000000%N b) b) 8%N.
Proof.
  intros s rest b Hb Hpc Hok Hhalt Hreg1 Hreg6.
  assert (Hlen : (length a64_count_program <= 7)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_count_program)%nat) by (simpl; lia).
  assert (Hpc1 : a64_pc s = N.of_nat (4 * 1)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_str_w 6 1 0%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_count_program rest
      1%nat (a64_str_w 6 1 0%N) Hlen Hk1 eq_refl Hpc1 Hok).
    apply a64_decode_output_str. }
  rewrite (a64_step_of_fetch s (a64_str_w 6 1 0%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg1. cbn [Nat.eqb].
  rewrite a64_offset_addr_uart_zero.
  rewrite Hreg6. cbn [Nat.eqb].
  rewrite a64_land_small_byte by exact Hb.
  rewrite a64_land_small_byte_ff by exact Hb.
  assert (Huart : N.eqb 0x09000000%N 0x09000000%N = true).
  { apply N.eqb_eq. reflexivity. }
  rewrite Huart.
  rewrite Hpc.
  assert (Hadd : N.add 4%N 4%N = 8%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_count_add :
  forall s rest m,
    (S m < 2 ^ 32)%nat ->
    a64_pc s = 8%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_count_mem rest) ->
    a64_halted s = false ->
    a64_reg s 6 = N.of_nat m ->
    a64_step s =
      a64_set_pc (a64_set_reg s 6 (N.of_nat (S m))) 12%N.
Proof.
  intros s rest m Hm Hpc Hok Hhalt Hreg.
  assert (Hlen : (length a64_count_program <= 7)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_count_program)%nat) by (simpl; lia).
  assert (Hpc2 : a64_pc s = N.of_nat (4 * 2)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_add_w_imm 6 6 1%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_count_program rest
      2%nat (a64_add_w_imm 6 6 1%N) Hlen Hk2 eq_refl Hpc2 Hok).
    apply a64_decode_sum_add. }
  rewrite (a64_step_of_fetch s (a64_add_w_imm 6 6 1%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg. cbn [Nat.eqb].
  assert (Hland1 : N.land 1%N 0xFFF%N = 1%N) by (vm_compute; reflexivity).
  rewrite Hland1.
  rewrite (a64_add_w_succ m Hm).
  rewrite Hpc.
  assert (Hadd : N.add 8%N 4%N = 12%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_count_sub :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 12%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_count_mem rest) ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s =
      a64_set_pc (a64_set_reg s 5 (N.of_nat (n - 1)%nat)) 16%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hok Hhalt Hreg.
  assert (Hlen : (length a64_count_program <= 7)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_count_program)%nat) by (simpl; lia).
  assert (Hpc3 : a64_pc s = N.of_nat (4 * 3)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_sub_w_imm 5 5 1%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_count_program rest
      3%nat (a64_sub_w_imm 5 5 1%N) Hlen Hk3 eq_refl Hpc3 Hok).
    apply a64_decode_countdown_sub. }
  rewrite (a64_step_of_fetch s (a64_sub_w_imm 5 5 1%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg. cbn [Nat.eqb].
  assert (Hland1 : N.land 1%N 0xFFF%N = 1%N) by (vm_compute; reflexivity).
  rewrite Hland1.
  rewrite a64_sub_w_pred by assumption.
  rewrite Hpc.
  assert (Hadd : N.add 12%N 4%N = 16%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_count_branch :
  forall s rest,
    a64_pc s = 16%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_count_mem rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_pc s 0%N.
Proof.
  intros s rest Hpc Hok Hhalt.
  assert (Hlen : (length a64_count_program <= 7)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_count_program)%nat) by (simpl; lia).
  assert (Hpc4 : a64_pc s = N.of_nat (4 * 4)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_b 0x3FFFFFC%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_count_program rest
      4%nat (a64_b 0x3FFFFFC%N) Hlen Hk4 eq_refl Hpc4 Hok).
    apply a64_decode_count_branch. }
  rewrite (a64_step_of_fetch s (a64_b 0x3FFFFFC%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc.
  rewrite a64_rel_target_count.
  reflexivity.
Qed.

Lemma a64_step_count_wfi :
  forall s rest,
    a64_pc s = 20%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_count_mem rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_halted s true.
Proof.
  intros s rest Hpc Hok Hhalt.
  assert (Hlen : (length a64_count_program <= 7)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_count_program)%nat) by (simpl; lia).
  assert (Hpc5 : a64_pc s = N.of_nat (4 * 5)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some a64_wfi).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_count_program rest
      5%nat a64_wfi Hlen Hk5 eq_refl Hpc5 Hok).
    apply a64_decode_encode_wfi. }
  rewrite (a64_step_of_fetch s a64_wfi Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  reflexivity.
Qed.

Lemma a64_run_count_program :
  forall k m s rest,
    (m + k <= 256)%nat ->
    a64_uart_overwrite_ok (a64_mem s) (a64_count_mem rest) ->
    a64_pc s = 0%N ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat k ->
    a64_reg s 1 = 0x09000000%N ->
    a64_reg s 6 = N.of_nat m ->
    a64_halted (a64_run (5 * k + 2)%nat s) = true /\
    a64_pc (a64_run (5 * k + 2)%nat s) = 20%N /\
    a64_reg (a64_run (5 * k + 2)%nat s) 5 = 0%N /\
    a64_reg (a64_run (5 * k + 2)%nat s) 6 = N.of_nat (m + k) /\
    a64_out (a64_run (5 * k + 2)%nat s) =
      a64_out s ++ a64_counting_output m k /\
    a64_uart_overwrite_ok
      (a64_mem (a64_run (5 * k + 2)%nat s)) (a64_count_mem rest).
Proof.
  induction k as [|k' IH];
    intros m s rest Hbound Hok Hpc Hhalt Hreg5 Hreg1 Hreg6.
  - change (a64_halted (a64_step (a64_step s)) = true /\
            a64_pc (a64_step (a64_step s)) = 20%N /\
            a64_reg (a64_step (a64_step s)) 5 = 0%N /\
            a64_reg (a64_step (a64_step s)) 6 = N.of_nat (m + 0) /\
            a64_out (a64_step (a64_step s)) =
              a64_out s ++ a64_counting_output m 0 /\
            a64_uart_overwrite_ok
              (a64_mem (a64_step (a64_step s))) (a64_count_mem rest)).
    assert (Hreg50 : a64_reg s 5 = 0%N).
    { rewrite Hreg5. reflexivity. }
    set (s1 := a64_set_pc s 20%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_count_cbz_taken s rest); assumption. }
    assert (Hpc1 : a64_pc s1 = 20%N) by reflexivity.
    assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1) (a64_count_mem rest)).
    { unfold s1. exact Hok. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hstep2 : a64_step s1 = a64_set_halted s1 true).
    { apply (a64_step_count_wfi s1 rest); assumption. }
    rewrite Hstep1, Hstep2.
    split.
    + reflexivity.
    + split.
      * reflexivity.
      * split.
        -- change (a64_reg s 5 = 0%N). exact Hreg50.
        -- split.
           ++ change (a64_reg s 6 = N.of_nat (m + 0)).
              replace (m + 0)%nat with m by lia.
              exact Hreg6.
           ++ split.
              ** change (a64_out s = a64_out s ++ a64_counting_output m 0).
                 change (a64_out s = a64_out s ++ (@nil N)).
                 rewrite app_nil_r. reflexivity.
              ** change (a64_uart_overwrite_ok (a64_mem s) (a64_count_mem rest)).
                 exact Hok.
  - pose proof a64_two32_gt_256 as H256.
    assert (Hpos : (0 < S k')%nat) by lia.
    assert (Hm_lt256 : (m < 256)%nat) by lia.
    assert (Hlt : (S k' < 2 ^ 32)%nat) by lia.
    assert (HmS32 : (S m < 2 ^ 32)%nat) by lia.
    set (s1 := a64_set_pc s 4%N).
    set (s2 := a64_set_pc
      (a64_append_out (a64_set_mem s1 0x09000000%N (N.of_nat m))
        (N.of_nat m)) 8%N).
    set (s3 := a64_set_pc
      (a64_set_reg s2 6 (N.of_nat (S m))) 12%N).
    set (s4 := a64_set_pc
      (a64_set_reg s3 5 (N.of_nat k')) 16%N).
    set (s5 := a64_set_pc s4 0%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_count_cbz_not_taken s rest (S k'));
        try assumption; try lia. }
    assert (Hreg51 : a64_reg s1 5 = N.of_nat (S k')).
    { unfold s1. exact Hreg5. }
    assert (Hreg11 : a64_reg s1 1 = 0x09000000%N).
    { unfold s1. exact Hreg1. }
    assert (Hreg61 : a64_reg s1 6 = N.of_nat m).
    { unfold s1. exact Hreg6. }
    assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1) (a64_count_mem rest)).
    { unfold s1. exact Hok. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hpc1 : a64_pc s1 = 4%N) by reflexivity.
    assert (Hb_m : (N.of_nat m < 256)%N).
    { apply a64_N_of_nat_lt_256. exact Hm_lt256. }
    assert (Hstep2 : a64_step s1 = s2).
    { unfold s2. apply (a64_step_count_str s1 rest (N.of_nat m) Hb_m);
        try assumption; try reflexivity. }
    assert (Hok2 : a64_uart_overwrite_ok (a64_mem s2) (a64_count_mem rest)).
    { unfold s2.
      change (a64_uart_overwrite_ok
        (a64_mem (a64_set_mem s1 0x09000000%N (N.of_nat m)))
        (a64_count_mem rest)).
      apply a64_uart_overwrite_ok_set_mem. exact Hok1. }
    assert (Hreg52 : a64_reg s2 5 = N.of_nat (S k')).
    { unfold s2. exact Hreg51. }
    assert (Hreg12 : a64_reg s2 1 = 0x09000000%N).
    { unfold s2. exact Hreg11. }
    assert (Hreg62 : a64_reg s2 6 = N.of_nat m).
    { unfold s2. exact Hreg61. }
    assert (Hhalt2 : a64_halted s2 = false).
    { unfold s2. exact Hhalt1. }
    assert (Hpc2 : a64_pc s2 = 8%N) by reflexivity.
    assert (Hout2 : a64_out s2 = a64_out s ++ [N.of_nat m]).
    { unfold s2, s1.
      cbn [a64_out a64_set_pc a64_set_reg a64_set_mem a64_append_out].
      reflexivity. }
    assert (Hstep3 : a64_step s2 = s3).
    { unfold s3. apply (a64_step_count_add s2 rest m HmS32);
        assumption. }
    assert (Hok3 : a64_uart_overwrite_ok (a64_mem s3) (a64_count_mem rest)).
    { unfold s3. exact Hok2. }
    assert (Hreg53 : a64_reg s3 5 = N.of_nat (S k')).
    { unfold s3. change (a64_reg (a64_set_reg s2 6 (N.of_nat (S m))) 5 =
        N.of_nat (S k')).
      rewrite (a64_set_reg_other s2 6 (N.of_nat (S m)) 5) by discriminate.
      exact Hreg52. }
    assert (Hreg13 : a64_reg s3 1 = 0x09000000%N).
    { unfold s3. change (a64_reg (a64_set_reg s2 6 (N.of_nat (S m))) 1 =
        0x09000000%N).
      rewrite (a64_set_reg_other s2 6 (N.of_nat (S m)) 1) by discriminate.
      exact Hreg12. }
    assert (Hreg63 : a64_reg s3 6 = N.of_nat (S m)).
    { unfold s3. apply a64_set_reg_same. }
    assert (Hhalt3 : a64_halted s3 = false).
    { unfold s3. exact Hhalt2. }
    assert (Hpc3 : a64_pc s3 = 12%N) by reflexivity.
    assert (Hstep4r : a64_step s3 =
      a64_set_pc (a64_set_reg s3 5 (N.of_nat (S k' - 1)%nat)) 16%N).
    { apply (a64_step_count_sub s3 rest (S k')); try assumption; try lia. }
    assert (Hsubk : (S k' - 1)%nat = k') by lia.
    rewrite Hsubk in Hstep4r.
    assert (Hstep4 : a64_step s3 = s4).
    { unfold s4. exact Hstep4r. }
    assert (Hok4 : a64_uart_overwrite_ok (a64_mem s4) (a64_count_mem rest)).
    { unfold s4. exact Hok3. }
    assert (Hreg54 : a64_reg s4 5 = N.of_nat k').
    { unfold s4. change (a64_reg (a64_set_reg s3 5 (N.of_nat k')) 5 =
        N.of_nat k').
      apply a64_set_reg_same. }
    assert (Hreg14 : a64_reg s4 1 = 0x09000000%N).
    { unfold s4. change (a64_reg (a64_set_reg s3 5 (N.of_nat k')) 1 =
        0x09000000%N).
      rewrite (a64_set_reg_other s3 5 (N.of_nat k') 1) by discriminate.
      exact Hreg13. }
    assert (Hreg64 : a64_reg s4 6 = N.of_nat (S m)).
    { unfold s4. change (a64_reg (a64_set_reg s3 5 (N.of_nat k')) 6 =
        N.of_nat (S m)).
      rewrite (a64_set_reg_other s3 5 (N.of_nat k') 6) by discriminate.
      exact Hreg63. }
    assert (Hhalt4 : a64_halted s4 = false).
    { unfold s4. exact Hhalt3. }
    assert (Hpc4 : a64_pc s4 = 16%N) by reflexivity.
    assert (Hstep5 : a64_step s4 = s5).
    { unfold s5. apply (a64_step_count_branch s4 rest); assumption. }
    assert (Hrun5 : a64_run 5%nat s = s5).
    { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
      rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5. reflexivity. }
    assert (Hok5 : a64_uart_overwrite_ok (a64_mem s5) (a64_count_mem rest)).
    { unfold s5. exact Hok4. }
    assert (Hreg55 : a64_reg s5 5 = N.of_nat k').
    { unfold s5. exact Hreg54. }
    assert (Hreg15 : a64_reg s5 1 = 0x09000000%N).
    { unfold s5. exact Hreg14. }
    assert (Hreg65 : a64_reg s5 6 = N.of_nat (S m)).
    { unfold s5. exact Hreg64. }
    assert (Hhalt5 : a64_halted s5 = false).
    { unfold s5. exact Hhalt4. }
    assert (Hpc5 : a64_pc s5 = 0%N) by reflexivity.
    assert (Hout5 : a64_out s5 = a64_out s ++ [N.of_nat m]).
    { unfold s5, s4, s3. exact Hout2. }
    assert (Hbound' : (S m + k' <= 256)%nat) by lia.
    destruct (IH (S m) s5 rest Hbound' Hok5 Hpc5 Hhalt5
      Hreg55 Hreg15 Hreg65)
      as [Hh [Hpcr [Hr5 [Hr6 [Houtr Hokr]]]]].
    replace (5 * S k' + 2)%nat with (5 + (5 * k' + 2))%nat by lia.
    rewrite a64_run_add.
    rewrite Hrun5.
    split.
    + exact Hh.
    + split.
      * exact Hpcr.
      * split.
        -- exact Hr5.
        -- split.
           ++ rewrite Hr6.
              replace (S m + k')%nat with (m + S k')%nat by lia.
              reflexivity.
           ++ split.
              ** rewrite Houtr, Hout5.
                 rewrite <- app_assoc.
                 change (a64_out s ++
                   (N.of_nat m :: a64_counting_output (S m) k') =
                   a64_out s ++ a64_counting_output m (S k')).
                 reflexivity.
              ** exact Hokr.
Qed.

(** ** Symbolic memory-blob UART output loop *)

Lemma a64_N_to_nat_two64 :
  N.to_nat (2 ^ 64)%N = Nat.pow 2 64.
Proof.
  rewrite N2Nat.inj_pow.
  change (Nat.pow 2 64 = Nat.pow 2 64).
  reflexivity.
Qed.

Lemma a64_N_of_nat_lt_two64 :
  forall n,
    (n < 2 ^ 64)%nat -> (N.of_nat n < 2 ^ 64)%N.
Proof.
  intros n Hn.
  unfold N.lt.
  rewrite N2Nat.inj_compare.
  rewrite Nat2N.id.
  rewrite a64_N_to_nat_two64.
  apply PeanoNat.Nat.compare_lt_iff. exact Hn.
Qed.

Lemma a64_mask64_ones64 :
  0xFFFFFFFFFFFFFFFF%N = N.ones 64.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_N_land_mask64_small :
  forall x,
    (x < 2 ^ 64)%N -> N.land x a64_mask64 = x.
Proof.
  intros x Hx.
  unfold a64_mask64.
  rewrite a64_mask64_ones64.
  rewrite N.land_ones.
  apply N.mod_small. exact Hx.
Qed.

Lemma a64_add_signed9_one :
  forall n,
    (n + 1 < 2 ^ 64)%nat ->
    a64_add_signed9 (N.of_nat n) 1%N =
    N.of_nat (n + 1)%nat.
Proof.
  intros n Hn.
  unfold a64_add_signed9.
  assert (Hlt : N.ltb 1%N 0x100%N = true) by (vm_compute; reflexivity).
  rewrite Hlt.
  rewrite a64_N_of_nat_add1.
  apply a64_N_land_mask64_small.
  apply a64_N_of_nat_lt_two64. exact Hn.
Qed.

Lemma a64_load_bytes_append_nth :
  forall l1 l2 i,
    a64_load_bytes (l1 ++ l2) (N.of_nat (length l1 + i)) =
    nth i l2 0%N.
Proof.
  intros l1 l2 i.
  unfold a64_load_bytes.
  rewrite Nat2N.id.
  rewrite (flat_nth_app_ge l1 l2 (length l1 + i)).
  - replace (length l1 + i - length l1)%nat with i by lia.
    reflexivity.
  - lia.
Qed.

Fixpoint a64_blob_output (data : list N) (off k : nat) : list N :=
  match k with
  | 0%nat => []
  | S k' => nth off data 0%N :: a64_blob_output data (off + 1) k'
  end.

Definition a64_blob_program : list A64Instr :=
  [a64_cbz_w 5 5%N;
   a64_ldrb_w_post 6 2 1%N;
   a64_str_w 6 1 0%N;
   a64_sub_w_imm 5 5 1%N;
   a64_b 0x3FFFFFC%N;
   a64_wfi].

Definition a64_blob_mem (data : list N) : N -> N :=
  a64_load_bytes (a64_program_bytes a64_blob_program ++ data).

Lemma a64_blob_program_length :
  length (a64_program_bytes a64_blob_program) = 24%nat.
Proof.
  rewrite a64_program_bytes_length.
  simpl. reflexivity.
Qed.

Lemma a64_blob_mem_nth :
  forall data off,
    a64_blob_mem data (N.of_nat (24 + off)%nat) =
    nth off data 0%N.
Proof.
  intros data off.
  unfold a64_blob_mem.
  replace (24 + off)%nat with
    (length (a64_program_bytes a64_blob_program) + off)%nat.
  2: { rewrite a64_blob_program_length. reflexivity. }
  apply a64_load_bytes_append_nth.
Qed.

Lemma a64_decode_blob_ldrb :
  a64_decode_word (a64_word (a64_ldrb_w_post 6 2 1%N)) =
  Some (a64_ldrb_w_post 6 2 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_step_blob_cbz_taken :
  forall s data,
    a64_pc s = 0%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_blob_mem data) ->
    a64_halted s = false ->
    a64_reg s 5 = 0%N ->
    a64_step s = a64_set_pc s 20%N.
Proof.
  intros s data Hpc Hok Hhalt Hreg.
  assert (Hlen : (length a64_blob_program <= 7)%nat) by (simpl; lia).
  assert (Hk0 : (0 < length a64_blob_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_cbz_w 5 5%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_blob_program data
      0%nat (a64_cbz_w 5 5%N) Hlen Hk0 eq_refl Hpc0 Hok).
    apply a64_decode_count_cbz. }
  rewrite (a64_step_of_fetch s (a64_cbz_w 5 5%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  assert (Hmask0 : N.land 0%N a64_mask32 = 0%N) by (vm_compute; reflexivity).
  rewrite Hmask0.
  assert (Heq0 : N.eqb 0%N 0%N = true) by (apply N.eqb_eq; reflexivity).
  rewrite Heq0.
  rewrite a64_rel_target19_count.
  reflexivity.
Qed.

Lemma a64_step_blob_cbz_not_taken :
  forall s data n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_blob_mem data) ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s = a64_set_pc s 4%N.
Proof.
  intros s data n Hpos Hlt Hpc Hok Hhalt Hreg.
  assert (Hlen : (length a64_blob_program <= 7)%nat) by (simpl; lia).
  assert (Hk0 : (0 < length a64_blob_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_cbz_w 5 5%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_blob_program data
      0%nat (a64_cbz_w 5 5%N) Hlen Hk0 eq_refl Hpc0 Hok).
    apply a64_decode_count_cbz. }
  rewrite (a64_step_of_fetch s (a64_cbz_w 5 5%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  rewrite a64_land_nat_counter by exact Hlt.
  rewrite a64_N_eqb_of_nat_pos by exact Hpos.
  assert (Hadd : N.add 0%N 4%N = 4%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_blob_ldrb :
  forall s data off b,
    (b < 256)%N ->
    (24 + off + 1 < 2 ^ 64)%nat ->
    a64_pc s = 4%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_blob_mem data) ->
    a64_halted s = false ->
    a64_reg s 2 = N.of_nat (24 + off)%nat ->
    a64_mem s (N.of_nat (24 + off)%nat) = b ->
    a64_step s =
      a64_set_pc
        (a64_set_reg
          (a64_set_reg s 6 b)
          2 (N.of_nat (24 + off + 1)%nat))
        8%N.
Proof.
  intros s data off b Hb Hinc Hpc Hok Hhalt Hreg2 Hmemlookup.
  assert (Hlen : (length a64_blob_program <= 7)%nat) by (simpl; lia).
  assert (Hk1 : (1 < length a64_blob_program)%nat) by (simpl; lia).
  assert (Hpc1 : a64_pc s = N.of_nat (4 * 1)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s =
    Some (a64_ldrb_w_post 6 2 1%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_blob_program data
      1%nat (a64_ldrb_w_post 6 2 1%N) Hlen Hk1 eq_refl Hpc1 Hok).
    apply a64_decode_blob_ldrb. }
  rewrite (a64_step_of_fetch s (a64_ldrb_w_post 6 2 1%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg2. cbn [Nat.eqb].
  rewrite Hmemlookup.
  rewrite a64_land_small_byte_ff by exact Hb.
  rewrite (a64_add_signed9_one (24 + off)%nat Hinc).
  rewrite Hpc.
  assert (Hadd : N.add 4%N 4%N = 8%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_blob_str :
  forall s data b,
    (b < 256)%N ->
    a64_pc s = 8%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_blob_mem data) ->
    a64_halted s = false ->
    a64_reg s 1 = 0x09000000%N ->
    a64_reg s 6 = b ->
    a64_step s =
      a64_set_pc
        (a64_append_out (a64_set_mem s 0x09000000%N b) b) 12%N.
Proof.
  intros s data b Hb Hpc Hok Hhalt Hreg1 Hreg6.
  assert (Hlen : (length a64_blob_program <= 7)%nat) by (simpl; lia).
  assert (Hk2 : (2 < length a64_blob_program)%nat) by (simpl; lia).
  assert (Hpc2 : a64_pc s = N.of_nat (4 * 2)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_str_w 6 1 0%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_blob_program data
      2%nat (a64_str_w 6 1 0%N) Hlen Hk2 eq_refl Hpc2 Hok).
    apply a64_decode_output_str. }
  rewrite (a64_step_of_fetch s (a64_str_w 6 1 0%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg1. cbn [Nat.eqb].
  rewrite a64_offset_addr_uart_zero.
  rewrite Hreg6. cbn [Nat.eqb].
  rewrite a64_land_small_byte by exact Hb.
  rewrite a64_land_small_byte_ff by exact Hb.
  assert (Huart : N.eqb 0x09000000%N 0x09000000%N = true).
  { apply N.eqb_eq. reflexivity. }
  rewrite Huart.
  rewrite Hpc.
  assert (Hadd : N.add 8%N 4%N = 12%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_blob_sub :
  forall s data n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 12%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_blob_mem data) ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s =
      a64_set_pc (a64_set_reg s 5 (N.of_nat (n - 1)%nat)) 16%N.
Proof.
  intros s data n Hpos Hlt Hpc Hok Hhalt Hreg.
  assert (Hlen : (length a64_blob_program <= 7)%nat) by (simpl; lia).
  assert (Hk3 : (3 < length a64_blob_program)%nat) by (simpl; lia).
  assert (Hpc3 : a64_pc s = N.of_nat (4 * 3)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_sub_w_imm 5 5 1%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_blob_program data
      3%nat (a64_sub_w_imm 5 5 1%N) Hlen Hk3 eq_refl Hpc3 Hok).
    apply a64_decode_countdown_sub. }
  rewrite (a64_step_of_fetch s (a64_sub_w_imm 5 5 1%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg. cbn [Nat.eqb].
  assert (Hland1 : N.land 1%N 0xFFF%N = 1%N) by (vm_compute; reflexivity).
  rewrite Hland1.
  rewrite a64_sub_w_pred by assumption.
  rewrite Hpc.
  assert (Hadd : N.add 12%N 4%N = 16%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_blob_branch :
  forall s data,
    a64_pc s = 16%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_blob_mem data) ->
    a64_halted s = false ->
    a64_step s = a64_set_pc s 0%N.
Proof.
  intros s data Hpc Hok Hhalt.
  assert (Hlen : (length a64_blob_program <= 7)%nat) by (simpl; lia).
  assert (Hk4 : (4 < length a64_blob_program)%nat) by (simpl; lia).
  assert (Hpc4 : a64_pc s = N.of_nat (4 * 4)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_b 0x3FFFFFC%N)).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_blob_program data
      4%nat (a64_b 0x3FFFFFC%N) Hlen Hk4 eq_refl Hpc4 Hok).
    apply a64_decode_count_branch. }
  rewrite (a64_step_of_fetch s (a64_b 0x3FFFFFC%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc.
  rewrite a64_rel_target_count.
  reflexivity.
Qed.

Lemma a64_step_blob_wfi :
  forall s data,
    a64_pc s = 20%N ->
    a64_uart_overwrite_ok (a64_mem s) (a64_blob_mem data) ->
    a64_halted s = false ->
    a64_step s = a64_set_halted s true.
Proof.
  intros s data Hpc Hok Hhalt.
  assert (Hlen : (length a64_blob_program <= 7)%nat) by (simpl; lia).
  assert (Hk5 : (5 < length a64_blob_program)%nat) by (simpl; lia).
  assert (Hpc5 : a64_pc s = N.of_nat (4 * 5)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some a64_wfi).
  { rewrite (a64_fetch_instr_program_uart_nth s a64_blob_program data
      5%nat a64_wfi Hlen Hk5 eq_refl Hpc5 Hok).
    apply a64_decode_encode_wfi. }
  rewrite (a64_step_of_fetch s a64_wfi Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  reflexivity.
Qed.

Lemma a64_run_blob_program :
  forall k off data s,
    (k < 2 ^ 32)%nat ->
    (24 + off + k < 2 ^ 64)%nat ->
    (forall j, (j < off + k)%nat ->
      N.of_nat (24 + j) <> 0x09000000%N) ->
    (forall i, (nth i data 0%N < 256)%N) ->
    a64_uart_overwrite_ok (a64_mem s) (a64_blob_mem data) ->
    a64_pc s = 0%N ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat k ->
    a64_reg s 2 = N.of_nat (24 + off)%nat ->
    a64_reg s 1 = 0x09000000%N ->
    a64_halted (a64_run (5 * k + 2)%nat s) = true /\
    a64_pc (a64_run (5 * k + 2)%nat s) = 20%N /\
    a64_reg (a64_run (5 * k + 2)%nat s) 5 = 0%N /\
    a64_reg (a64_run (5 * k + 2)%nat s) 2 =
      N.of_nat (24 + off + k)%nat /\
    a64_out (a64_run (5 * k + 2)%nat s) =
      a64_out s ++ a64_blob_output data off k /\
    a64_uart_overwrite_ok
      (a64_mem (a64_run (5 * k + 2)%nat s)) (a64_blob_mem data).
Proof.
  induction k as [|k' IH];
    intros off data s Hk32 Hbound Hdisj Hbytes Hok Hpc Hhalt
      Hreg5 Hreg2 Hreg1.
  - change (a64_halted (a64_step (a64_step s)) = true /\
            a64_pc (a64_step (a64_step s)) = 20%N /\
            a64_reg (a64_step (a64_step s)) 5 = 0%N /\
            a64_reg (a64_step (a64_step s)) 2 =
              N.of_nat (24 + off + 0)%nat /\
            a64_out (a64_step (a64_step s)) =
              a64_out s ++ a64_blob_output data off 0 /\
            a64_uart_overwrite_ok
              (a64_mem (a64_step (a64_step s))) (a64_blob_mem data)).
    assert (Hreg50 : a64_reg s 5 = 0%N).
    { rewrite Hreg5. reflexivity. }
    set (s1 := a64_set_pc s 20%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_blob_cbz_taken s data); assumption. }
    assert (Hpc1 : a64_pc s1 = 20%N) by reflexivity.
    assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1) (a64_blob_mem data)).
    { unfold s1. exact Hok. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hstep2 : a64_step s1 = a64_set_halted s1 true).
    { apply (a64_step_blob_wfi s1 data); assumption. }
    rewrite Hstep1, Hstep2.
    split.
    + reflexivity.
    + split.
      * reflexivity.
      * split.
        -- change (a64_reg s 5 = 0%N). exact Hreg50.
        -- split.
           ++ change (a64_reg s 2 = N.of_nat (24 + off + 0)%nat).
              replace (24 + off + 0)%nat with (24 + off)%nat by lia.
              exact Hreg2.
           ++ split.
              ** change (a64_out s = a64_out s ++ a64_blob_output data off 0).
                 change (a64_out s = a64_out s ++ (@nil N)).
                 rewrite app_nil_r. reflexivity.
              ** change (a64_uart_overwrite_ok (a64_mem s) (a64_blob_mem data)).
                 exact Hok.
  - pose proof a64_two32_gt_256 as H256.
    assert (Hpos : (0 < S k')%nat) by lia.
    assert (Hlt : (S k' < 2 ^ 32)%nat) by lia.
    assert (Hinc : (24 + off + 1 < 2 ^ 64)%nat) by lia.
    assert (Haddr : N.of_nat (24 + off) <> 0x09000000%N).
    { apply (Hdisj off). lia. }
    assert (Hb : (nth off data 0%N < 256)%N) by apply Hbytes.
    set (nthb := nth off data 0%N).
    set (s1 := a64_set_pc s 4%N).
    set (s2 := a64_set_pc
      (a64_set_reg
        (a64_set_reg s1 6 nthb)
        2 (N.of_nat (24 + off + 1)%nat))
      8%N).
    set (s3 := a64_set_pc
      (a64_append_out (a64_set_mem s2 0x09000000%N nthb) nthb) 12%N).
    set (s4 := a64_set_pc
      (a64_set_reg s3 5 (N.of_nat k')) 16%N).
    set (s5 := a64_set_pc s4 0%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_blob_cbz_not_taken s data (S k'));
        try assumption; try lia. }
    assert (Hreg51 : a64_reg s1 5 = N.of_nat (S k')).
    { unfold s1. exact Hreg5. }
    assert (Hreg21 : a64_reg s1 2 = N.of_nat (24 + off)%nat).
    { unfold s1. exact Hreg2. }
    assert (Hreg11 : a64_reg s1 1 = 0x09000000%N).
    { unfold s1. exact Hreg1. }
    assert (Hok1 : a64_uart_overwrite_ok (a64_mem s1) (a64_blob_mem data)).
    { unfold s1. exact Hok. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hpc1 : a64_pc s1 = 4%N) by reflexivity.
    assert (Hlookup1 :
      a64_mem s1 (N.of_nat (24 + off)%nat) = nthb).
    { unfold nthb. rewrite (Hok1 (N.of_nat (24 + off)%nat) Haddr).
      apply a64_blob_mem_nth. }
    assert (Hstep2 : a64_step s1 = s2).
    { unfold s2. apply (a64_step_blob_ldrb s1 data off nthb Hb Hinc);
        try assumption; try reflexivity. }
    assert (Hok2 : a64_uart_overwrite_ok (a64_mem s2) (a64_blob_mem data)).
    { unfold s2. exact Hok1. }
    assert (Hreg52 : a64_reg s2 5 = N.of_nat (S k')).
    { unfold s2. change (a64_reg
        (a64_set_reg (a64_set_reg s1 6 nthb)
          2 (N.of_nat (24 + off + 1)%nat)) 5 = N.of_nat (S k')).
      rewrite (a64_set_reg_other _ 2 _ 5) by discriminate.
      rewrite (a64_set_reg_other s1 6 nthb 5) by discriminate.
      exact Hreg51. }
    assert (Hreg22 : a64_reg s2 2 = N.of_nat (24 + off + 1)%nat).
    { unfold s2. change (a64_reg
        (a64_set_reg (a64_set_reg s1 6 nthb)
          2 (N.of_nat (24 + off + 1)%nat)) 2 =
        N.of_nat (24 + off + 1)%nat).
      apply a64_set_reg_same. }
    assert (Hreg12 : a64_reg s2 1 = 0x09000000%N).
    { unfold s2. change (a64_reg
        (a64_set_reg (a64_set_reg s1 6 nthb)
          2 (N.of_nat (24 + off + 1)%nat)) 1 = 0x09000000%N).
      rewrite (a64_set_reg_other _ 2 _ 1) by discriminate.
      rewrite (a64_set_reg_other s1 6 nthb 1) by discriminate.
      exact Hreg11. }
    assert (Hreg62 : a64_reg s2 6 = nthb).
    { unfold s2. change (a64_reg
        (a64_set_reg (a64_set_reg s1 6 nthb)
          2 (N.of_nat (24 + off + 1)%nat)) 6 = nthb).
      rewrite (a64_set_reg_other _ 2 _ 6) by discriminate.
      apply a64_set_reg_same. }
    assert (Hhalt2 : a64_halted s2 = false).
    { unfold s2. exact Hhalt1. }
    assert (Hpc2 : a64_pc s2 = 8%N) by reflexivity.
    assert (Hout2 : a64_out s2 = a64_out s).
    { unfold s2, s1. reflexivity. }
    assert (Hstep3 : a64_step s2 = s3).
    { unfold s3. apply (a64_step_blob_str s2 data nthb Hb);
        try assumption; try reflexivity. }
    assert (Hok3 : a64_uart_overwrite_ok (a64_mem s3) (a64_blob_mem data)).
    { unfold s3.
      change (a64_uart_overwrite_ok
        (a64_mem (a64_set_mem s2 0x09000000%N nthb))
        (a64_blob_mem data)).
      apply a64_uart_overwrite_ok_set_mem. exact Hok2. }
    assert (Hreg53 : a64_reg s3 5 = N.of_nat (S k')).
    { unfold s3. exact Hreg52. }
    assert (Hreg23 : a64_reg s3 2 = N.of_nat (24 + off + 1)%nat).
    { unfold s3. exact Hreg22. }
    assert (Hreg13 : a64_reg s3 1 = 0x09000000%N).
    { unfold s3. exact Hreg12. }
    assert (Hhalt3 : a64_halted s3 = false).
    { unfold s3. exact Hhalt2. }
    assert (Hpc3 : a64_pc s3 = 12%N) by reflexivity.
    assert (Hout3 : a64_out s3 = a64_out s ++ [nthb]).
    { unfold s3.
      cbn [a64_out a64_set_pc a64_set_mem a64_append_out].
      rewrite Hout2. reflexivity. }
    assert (Hstep4r : a64_step s3 =
      a64_set_pc (a64_set_reg s3 5 (N.of_nat (S k' - 1)%nat)) 16%N).
    { apply (a64_step_blob_sub s3 data (S k')); try assumption; try lia. }
    assert (Hsubk : (S k' - 1)%nat = k') by lia.
    rewrite Hsubk in Hstep4r.
    assert (Hstep4 : a64_step s3 = s4).
    { unfold s4. exact Hstep4r. }
    assert (Hok4 : a64_uart_overwrite_ok (a64_mem s4) (a64_blob_mem data)).
    { unfold s4. exact Hok3. }
    assert (Hreg54 : a64_reg s4 5 = N.of_nat k').
    { unfold s4. change (a64_reg (a64_set_reg s3 5 (N.of_nat k')) 5 =
        N.of_nat k').
      apply a64_set_reg_same. }
    assert (Hreg24 : a64_reg s4 2 = N.of_nat (24 + off + 1)%nat).
    { unfold s4. change (a64_reg (a64_set_reg s3 5 (N.of_nat k')) 2 =
        N.of_nat (24 + off + 1)%nat).
      rewrite (a64_set_reg_other s3 5 (N.of_nat k') 2) by discriminate.
      exact Hreg23. }
    assert (Hreg14 : a64_reg s4 1 = 0x09000000%N).
    { unfold s4. change (a64_reg (a64_set_reg s3 5 (N.of_nat k')) 1 =
        0x09000000%N).
      rewrite (a64_set_reg_other s3 5 (N.of_nat k') 1) by discriminate.
      exact Hreg13. }
    assert (Hhalt4 : a64_halted s4 = false).
    { unfold s4. exact Hhalt3. }
    assert (Hpc4 : a64_pc s4 = 16%N) by reflexivity.
    assert (Hout4 : a64_out s4 = a64_out s ++ [nthb]).
    { unfold s4. exact Hout3. }
    assert (Hstep5 : a64_step s4 = s5).
    { unfold s5. apply (a64_step_blob_branch s4 data); assumption. }
    assert (Hrun5 : a64_run 5%nat s = s5).
    { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
      rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5. reflexivity. }
    assert (Hok5 : a64_uart_overwrite_ok (a64_mem s5) (a64_blob_mem data)).
    { unfold s5. exact Hok4. }
    assert (Hreg55 : a64_reg s5 5 = N.of_nat k').
    { unfold s5. exact Hreg54. }
    assert (Hreg25 : a64_reg s5 2 = N.of_nat (24 + off + 1)%nat).
    { unfold s5. exact Hreg24. }
    assert (Hreg25' : a64_reg s5 2 = N.of_nat (24 + (off + 1))%nat).
    { rewrite Hreg25.
      replace (24 + (off + 1))%nat with (24 + off + 1)%nat by lia.
      reflexivity. }
    assert (Hreg15 : a64_reg s5 1 = 0x09000000%N).
    { unfold s5. exact Hreg14. }
    assert (Hhalt5 : a64_halted s5 = false).
    { unfold s5. exact Hhalt4. }
    assert (Hpc5 : a64_pc s5 = 0%N) by reflexivity.
    assert (Hout5 : a64_out s5 = a64_out s ++ [nthb]).
    { unfold s5. exact Hout4. }
    assert (Hbound' : (24 + (off + 1) + k' < 2 ^ 64)%nat) by lia.
    assert (Hdisj' : forall j, (j < (off + 1) + k')%nat ->
      N.of_nat (24 + j) <> 0x09000000%N).
    { intros j Hj. apply Hdisj. lia. }
    assert (Hk'32 : (k' < 2 ^ 32)%nat) by lia.
    destruct (IH (off + 1)%nat data s5 Hk'32 Hbound' Hdisj' Hbytes
      Hok5 Hpc5 Hhalt5 Hreg55 Hreg25' Hreg15)
      as [Hh [Hpcr [Hr5 [Hr2 [Houtr Hokr]]]]].
    replace (5 * S k' + 2)%nat with (5 + (5 * k' + 2))%nat by lia.
    rewrite a64_run_add.
    rewrite Hrun5.
    split.
    + exact Hh.
    + split.
      * exact Hpcr.
      * split.
        -- exact Hr5.
        -- split.
           ++ rewrite Hr2.
              replace (24 + (off + 1) + k')%nat with
                (24 + off + S k')%nat by lia.
              reflexivity.
           ++ split.
              ** rewrite Houtr, Hout5.
                 rewrite <- app_assoc.
                 change (a64_out s ++
                   (nth off data 0%N ::
                    a64_blob_output data (off + 1) k') =
                   a64_out s ++ a64_blob_output data off (S k')).
                 reflexivity.
              ** exact Hokr.
Qed.

(** ** Symbolic SUBS/B.NE flag loop *)

Definition a64_flag_program : list A64Instr :=
  [a64_subs_w_imm 5 5 1%N;
   a64_b_cond 1%N 0x7FFFF%N;
   a64_wfi].

Definition a64_flag_mem (rest : list N) : N -> N :=
  a64_program_mem a64_flag_program rest.

Lemma a64_decode_flag_subs :
  a64_decode_word (a64_word (a64_subs_w_imm 5 5 1%N)) =
  Some (a64_subs_w_imm 5 5 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_decode_flag_bne :
  a64_decode_word (a64_word (a64_b_cond 1%N 0x7FFFF%N)) =
  Some (a64_b_cond 1%N 0x7FFFF%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_rel_target19_flag :
  a64_rel_target19 4%N 0x7FFFF%N = 0%N.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_cond_holds_one :
  forall s, a64_cond_holds 1%N s = negb (a64_zf s).
Proof. intro s. reflexivity. Qed.

Lemma a64_step_flag_subs :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_mem s = a64_flag_mem rest ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s =
      a64_set_pc
        (a64_set_nzcv
          (a64_set_reg s 5 (N.of_nat (n - 1)%nat))
          (N.eqb (N.of_nat (n - 1)%nat) 0%N)
          (N.leb 1%N (N.of_nat n))
          (a64_sign_bit false (N.of_nat (n - 1)%nat))
          (a64_overflow_sub false (N.of_nat n) 1%N
            (N.of_nat (n - 1)%nat)))
        4%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hmem Hhalt Hreg.
  assert (Hk0 : (0 < length a64_flag_program)%nat) by (simpl; lia).
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_noncontrol a64_flag_program rest
    0%nat s (a64_subs_w_imm 5 5 1%N)
    Hk0 eq_refl a64_decode_flag_subs Hpc0 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  cbn [Nat.eqb].
  rewrite Hreg. cbn [Nat.eqb].
  rewrite a64_land_nat_counter by exact Hlt.
  assert (Hland1 : N.land 1%N 0xFFF%N = 1%N) by (vm_compute; reflexivity).
  rewrite Hland1.
  rewrite (a64_sub_w_pred n Hpos Hlt).
  rewrite Hpc.
  assert (Hadd : N.add 0%N 4%N = 4%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_flag_bne_taken :
  forall s rest,
    a64_pc s = 4%N ->
    a64_mem s = a64_flag_mem rest ->
    a64_halted s = false ->
    a64_zf s = false ->
    a64_step s = a64_set_pc s 0%N.
Proof.
  intros s rest Hpc Hmem Hhalt Hzf.
  assert (Hk1 : (1 < length a64_flag_program)%nat) by (simpl; lia).
  assert (Hpc1 : a64_pc s = N.of_nat (4 * 1)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_flag_program rest
    1%nat s (a64_b_cond 1%N 0x7FFFF%N)
    Hk1 eq_refl a64_decode_flag_bne Hpc1 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc.
  rewrite a64_cond_holds_one.
  rewrite Hzf.
  cbn [negb].
  rewrite a64_rel_target19_flag.
  reflexivity.
Qed.

Lemma a64_step_flag_bne_not_taken :
  forall s rest,
    a64_pc s = 4%N ->
    a64_mem s = a64_flag_mem rest ->
    a64_halted s = false ->
    a64_zf s = true ->
    a64_step s = a64_set_pc s 8%N.
Proof.
  intros s rest Hpc Hmem Hhalt Hzf.
  assert (Hk1 : (1 < length a64_flag_program)%nat) by (simpl; lia).
  assert (Hpc1 : a64_pc s = N.of_nat (4 * 1)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_flag_program rest
    1%nat s (a64_b_cond 1%N 0x7FFFF%N)
    Hk1 eq_refl a64_decode_flag_bne Hpc1 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc.
  rewrite a64_cond_holds_one.
  rewrite Hzf.
  cbn [negb].
  assert (Hadd : N.add 4%N 4%N = 8%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_flag_wfi :
  forall s rest,
    a64_pc s = 8%N ->
    a64_mem s = a64_flag_mem rest ->
    a64_halted s = false ->
    a64_step s = a64_set_halted s true.
Proof.
  intros s rest Hpc Hmem Hhalt.
  assert (Hk2 : (2 < length a64_flag_program)%nat) by (simpl; lia).
  assert (Hpc2 : a64_pc s = N.of_nat (4 * 2)%nat).
  { rewrite Hpc. reflexivity. }
  pose proof (a64_step_program_nth_control a64_flag_program rest
    2%nat s a64_wfi
    Hk2 eq_refl a64_decode_encode_wfi Hpc2 Hmem Hhalt eq_refl) as Hraw.
  rewrite Hraw.
  unfold a64_exec.
  reflexivity.
Qed.

Lemma a64_step_flag_sub_one_zf :
  forall s,
    a64_zf (a64_set_pc
      (a64_set_nzcv
        (a64_set_reg s 5 (N.of_nat (1 - 1)%nat))
        (N.eqb (N.of_nat (1 - 1)%nat) 0%N)
        (N.leb 1%N (N.of_nat 1))
        (a64_sign_bit false (N.of_nat (1 - 1)%nat))
        (a64_overflow_sub false (N.of_nat 1) 1%N
          (N.of_nat (1 - 1)%nat)))
      4%N) = true.
Proof.
  intro s.
  change (N.eqb (N.of_nat (1 - 1)%nat) 0%N = true).
  replace (1 - 1)%nat with 0%nat by lia.
  reflexivity.
Qed.

Lemma a64_step_flag_sub_succ_zf :
  forall s m,
    (0 < S m)%nat ->
    a64_zf (a64_set_pc
      (a64_set_nzcv
        (a64_set_reg s 5 (N.of_nat (S (S m) - 1)%nat))
        (N.eqb (N.of_nat (S (S m) - 1)%nat) 0%N)
        (N.leb 1%N (N.of_nat (S (S m))))
        (a64_sign_bit false (N.of_nat (S (S m) - 1)%nat))
        (a64_overflow_sub false (N.of_nat (S (S m))) 1%N
          (N.of_nat (S (S m) - 1)%nat)))
      4%N) = false.
Proof.
  intros s m Hpos.
  change (N.eqb (N.of_nat (S (S m) - 1)%nat) 0%N = false).
  replace (S (S m) - 1)%nat with (S m) by lia.
  apply a64_N_eqb_of_nat_pos. exact Hpos.
Qed.

Lemma a64_run_flag_loop :
  forall n s rest,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_mem s = a64_flag_mem rest ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_halted (a64_run (2 * n + 1)%nat s) = true /\
    a64_pc (a64_run (2 * n + 1)%nat s) = 8%N /\
    a64_reg (a64_run (2 * n + 1)%nat s) 5 = 0%N /\
    a64_zf (a64_run (2 * n + 1)%nat s) = true /\
    a64_mem (a64_run (2 * n + 1)%nat s) = a64_mem s /\
    a64_out (a64_run (2 * n + 1)%nat s) = a64_out s.
Proof.
  induction n as [|n' IH]; intros s rest Hpos Hlt Hpc Hmem Hhalt Hreg.
  - lia.
  - destruct n' as [|n''].
    + change (a64_halted (a64_step (a64_step (a64_step s))) = true /\
              a64_pc (a64_step (a64_step (a64_step s))) = 8%N /\
              a64_reg (a64_step (a64_step (a64_step s))) 5 = 0%N /\
              a64_zf (a64_step (a64_step (a64_step s))) = true /\
              a64_mem (a64_step (a64_step (a64_step s))) = a64_mem s /\
              a64_out (a64_step (a64_step (a64_step s))) = a64_out s).
      set (s1 := a64_set_pc
        (a64_set_nzcv
          (a64_set_reg s 5 (N.of_nat (1 - 1)%nat))
          (N.eqb (N.of_nat (1 - 1)%nat) 0%N)
          (N.leb 1%N (N.of_nat 1))
          (a64_sign_bit false (N.of_nat (1 - 1)%nat))
          (a64_overflow_sub false (N.of_nat 1) 1%N
            (N.of_nat (1 - 1)%nat)))
        4%N).
      assert (Hstep1 : a64_step s = s1).
      { unfold s1. apply (a64_step_flag_subs s rest 1); try assumption; lia. }
      assert (Hzf1 : a64_zf s1 = true).
      { unfold s1. apply a64_step_flag_sub_one_zf. }
      assert (Hpc1 : a64_pc s1 = 4%N) by reflexivity.
      assert (Hmem1 : a64_mem s1 = a64_flag_mem rest).
      { unfold s1. exact Hmem. }
      assert (Hhalt1 : a64_halted s1 = false).
      { unfold s1. exact Hhalt. }
      assert (Hreg51 : a64_reg s1 5 = 0%N).
      { unfold s1.
        change (a64_reg (a64_set_reg s 5 (N.of_nat (1 - 1)%nat)) 5 = 0%N).
        rewrite a64_set_reg_same.
        replace (1 - 1)%nat with 0%nat by lia. reflexivity. }
      set (s2 := a64_set_pc s1 8%N).
      assert (Hstep2 : a64_step s1 = s2).
      { unfold s2. apply (a64_step_flag_bne_not_taken s1 rest);
          try assumption. }
      assert (Hpc2 : a64_pc s2 = 8%N) by reflexivity.
      assert (Hmem2 : a64_mem s2 = a64_flag_mem rest).
      { unfold s2. exact Hmem1. }
      assert (Hhalt2 : a64_halted s2 = false).
      { unfold s2. exact Hhalt1. }
      assert (Hzf2 : a64_zf s2 = true).
      { unfold s2. exact Hzf1. }
      assert (Hreg52 : a64_reg s2 5 = 0%N).
      { unfold s2. exact Hreg51. }
      assert (Hstep3 : a64_step s2 = a64_set_halted s2 true).
      { apply (a64_step_flag_wfi s2 rest); assumption. }
      rewrite Hstep1, Hstep2, Hstep3.
      split.
      * reflexivity.
      * split.
        -- reflexivity.
        -- split.
           ++ change (a64_reg s1 5 = 0%N). exact Hreg51.
           ++ split.
              ** change (a64_zf s1 = true). exact Hzf1.
              ** split; reflexivity.
    + assert (Hlt2 : (S (S n'') < 2 ^ 32)%nat) by exact Hlt.
      set (s1 := a64_set_pc
        (a64_set_nzcv
          (a64_set_reg s 5 (N.of_nat (S (S n'') - 1)%nat))
          (N.eqb (N.of_nat (S (S n'') - 1)%nat) 0%N)
          (N.leb 1%N (N.of_nat (S (S n''))))
          (a64_sign_bit false (N.of_nat (S (S n'') - 1)%nat))
          (a64_overflow_sub false (N.of_nat (S (S n''))) 1%N
            (N.of_nat (S (S n'') - 1)%nat)))
        4%N).
      assert (Hstep1 : a64_step s = s1).
      { unfold s1. apply (a64_step_flag_subs s rest (S (S n'')));
          try assumption; lia. }
      assert (Hzf1 : a64_zf s1 = false).
      { unfold s1. apply a64_step_flag_sub_succ_zf. lia. }
      assert (Hpc1 : a64_pc s1 = 4%N) by reflexivity.
      assert (Hmem1 : a64_mem s1 = a64_flag_mem rest).
      { unfold s1. exact Hmem. }
      assert (Hhalt1 : a64_halted s1 = false).
      { unfold s1. exact Hhalt. }
      assert (Hreg51 : a64_reg s1 5 = N.of_nat (S n'')).
      { unfold s1.
        change (a64_reg (a64_set_reg s 5 (N.of_nat (S (S n'') - 1)%nat)) 5 =
          N.of_nat (S n'')).
        rewrite a64_set_reg_same.
        replace (S (S n'') - 1)%nat with (S n'') by lia. reflexivity. }
      set (s2 := a64_set_pc s1 0%N).
      assert (Hstep2 : a64_step s1 = s2).
      { unfold s2. apply (a64_step_flag_bne_taken s1 rest);
          try assumption. }
      assert (Hrun2 : a64_run 2%nat s = s2).
      { change (a64_step (a64_step s) = s2).
        rewrite Hstep1, Hstep2. reflexivity. }
      assert (Hmem2 : a64_mem s2 = a64_flag_mem rest).
      { unfold s2. exact Hmem1. }
      assert (Hhalt2 : a64_halted s2 = false).
      { unfold s2. exact Hhalt1. }
      assert (Hpc2 : a64_pc s2 = 0%N) by reflexivity.
      assert (Hreg52 : a64_reg s2 5 = N.of_nat (S n'')).
      { unfold s2. exact Hreg51. }
      assert (Hpos' : (0 < S n'')%nat) by lia.
      assert (Hlt' : (S n'' < 2 ^ 32)%nat) by lia.
      destruct (IH s2 rest Hpos' Hlt' Hpc2 Hmem2 Hhalt2 Hreg52)
        as [Hh [Hpcr [Hr5 [Hzfr [Hmemr Houtr]]]]].
      replace (2 * S (S n'') + 1)%nat with
        (2 + (2 * S n'' + 1))%nat by lia.
      rewrite a64_run_add.
      rewrite Hrun2.
      split.
      * exact Hh.
      * split.
        -- exact Hpcr.
        -- split.
           ++ exact Hr5.
           ++ split.
              ** exact Hzfr.
              ** split.
                 --- transitivity (a64_mem s2).
                     { exact Hmemr. }
                     { unfold s2, s1. reflexivity. }
                 --- transitivity (a64_out s2).
                     { exact Houtr. }
                     { unfold s2, s1. reflexivity. }
Qed.

(** ** Concrete blob-loop output capstone *)

Definition a64_blob_demo_data : list N :=
  [0x4E%N; 0x61%N; 0x4E%N; 0x2F%N; 0x30%N; 0x53%N;
   0x20%N; 0x41%N; 0x36%N; 0x34%N; 0x20%N; 0x52%N;
   0x45%N; 0x41%N; 0x44%N; 0x59%N; 0x0D%N; 0x0A%N].

Lemma a64_blob_demo_output_eq :
  a64_blob_output a64_blob_demo_data 0 18 = a64_blob_demo_data.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_blob_demo_nth_lt256 :
  forall i, (nth i a64_blob_demo_data 0%N < 256)%N.
Proof.
  intro i.
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  rewrite nth_overflow by (simpl; lia).
  vm_compute. reflexivity.
Qed.

Definition a64_blob_demo_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_set_reg
        (a64_state_of_mem (a64_blob_mem a64_blob_demo_data))
        5 (N.of_nat 18))
      2 24%N)
    1 0x09000000%N.

Lemma a64_blob_demo_props :
  a64_pc a64_blob_demo_state = 0%N /\
  a64_halted a64_blob_demo_state = false /\
  a64_reg a64_blob_demo_state 5 = N.of_nat 18 /\
  a64_reg a64_blob_demo_state 2 = 24%N /\
  a64_reg a64_blob_demo_state 1 = 0x09000000%N /\
  a64_out a64_blob_demo_state = [] /\
  a64_uart_overwrite_ok
    (a64_mem a64_blob_demo_state) (a64_blob_mem a64_blob_demo_data).
Proof.
  split.
  { reflexivity. }
  split.
  { reflexivity. }
  split.
  { unfold a64_blob_demo_state.
    rewrite (a64_set_reg_other _ 1 _ 5) by discriminate.
    rewrite (a64_set_reg_other _ 2 _ 5) by discriminate.
    apply a64_set_reg_same. }
  split.
  { unfold a64_blob_demo_state.
    rewrite (a64_set_reg_other _ 1 _ 2) by discriminate.
    apply a64_set_reg_same. }
  split.
  { unfold a64_blob_demo_state. apply a64_set_reg_same. }
  split.
  { reflexivity. }
  unfold a64_uart_overwrite_ok.
  intros a Ha. reflexivity.
Qed.

Lemma a64_blob_demo_run :
  a64_halted (a64_run (5 * 18 + 2)%nat a64_blob_demo_state) = true /\
  a64_pc (a64_run (5 * 18 + 2)%nat a64_blob_demo_state) = 20%N /\
  a64_reg (a64_run (5 * 18 + 2)%nat a64_blob_demo_state) 5 = 0%N /\
  a64_reg (a64_run (5 * 18 + 2)%nat a64_blob_demo_state) 2 =
    N.of_nat 42%nat /\
  a64_out (a64_run (5 * 18 + 2)%nat a64_blob_demo_state) =
    a64_blob_demo_data /\
  a64_uart_overwrite_ok
    (a64_mem (a64_run (5 * 18 + 2)%nat a64_blob_demo_state))
    (a64_blob_mem a64_blob_demo_data).
Proof.
  destruct a64_blob_demo_props as
    [Hpc [Hhalt [Hreg5 [Hreg2 [Hreg1 [Hout0 Hok]]]]]].
  assert (Hk32 : (18 < 2 ^ 32)%nat).
  { pose proof a64_two32_gt_256 as H256. lia. }
  assert (Hbound : (24 + 0 + 18 < 2 ^ 64)%nat).
  { eapply Nat.lt_le_trans with (m := (2 ^ 6)%nat).
    - change (42 < 64)%nat. lia.
    - apply Nat.pow_le_mono_r; lia. }
  assert (Hdisj : forall j, (j < 0 + 18)%nat ->
    N.of_nat (24 + j) <> 0x09000000%N).
  { intros j Hj.
    apply a64_lt_neq_uart.
    eapply N.lt_trans with (m := N.of_nat 42).
    - apply a64_N_of_nat_lt_of_nat_lt. lia.
    - vm_compute. reflexivity. }
  destruct (a64_run_blob_program 18 0 a64_blob_demo_data
    a64_blob_demo_state Hk32 Hbound Hdisj
    a64_blob_demo_nth_lt256 Hok Hpc Hhalt Hreg5 Hreg2 Hreg1)
    as [Hh [Hpcr [Hr5 [Hr2 [Hout Hokr]]]]].
  split.
  { exact Hh. }
  split.
  { exact Hpcr. }
  split.
  { exact Hr5. }
  split.
  { rewrite Hr2.
    replace (24 + 0 + 18)%nat with 42%nat by lia.
    reflexivity. }
  split.
  { rewrite Hout, Hout0, a64_blob_demo_output_eq. reflexivity. }
  { exact Hokr. }
Qed.

(** ** Symbolic byte-fill loop *)

Definition a64_code_ok (mem base : N -> N) : Prop :=
  forall i, (i < 20)%nat -> mem (N.of_nat i) = base (N.of_nat i).

Lemma a64_fetch32_code_ok :
  forall mem base k,
    (k < 5)%nat ->
    a64_code_ok mem base ->
    a64_fetch32 mem (N.of_nat (4 * k)) =
    a64_fetch32 base (N.of_nat (4 * k)).
Proof.
  intros mem base k Hk Hok.
  unfold a64_code_ok in Hok.
  unfold a64_fetch32, a64_byte.
  rewrite (Hok (4 * k)%nat ltac:(lia)).
  rewrite a64_N_of_nat_add1.
  rewrite (Hok (4 * k + 1)%nat ltac:(lia)).
  rewrite a64_N_of_nat_add2.
  rewrite (Hok (4 * k + 2)%nat ltac:(lia)).
  rewrite a64_N_of_nat_add3.
  rewrite (Hok (4 * k + 3)%nat ltac:(lia)).
  reflexivity.
Qed.

Lemma a64_code_ok_set_fill_byte :
  forall s base b off,
    a64_code_ok (a64_mem s) base ->
    a64_code_ok
      (a64_mem (a64_set_mem s (N.of_nat (20 + off)%nat) b)) base.
Proof.
  intros s base b off Hok i Hi.
  unfold a64_code_ok in *.
  rewrite (a64_set_mem_other s (N.of_nat (20 + off)%nat) b (N.of_nat i)).
  - apply Hok. exact Hi.
  - intro Heq.
    assert (Hlt : (N.of_nat i < N.of_nat (20 + off))%N).
    { apply a64_N_of_nat_lt_of_nat_lt. lia. }
    rewrite Heq in Hlt. exact (N.lt_irrefl _ Hlt).
Qed.

Definition a64_fill_program : list A64Instr :=
  [a64_cbz_w 5 4%N;
   a64_strb_w_post 6 2 1%N;
   a64_sub_w_imm 5 5 1%N;
   a64_b 0x3FFFFFD%N;
   a64_wfi].

Definition a64_fill_base (rest : list N) : N -> N :=
  a64_load_bytes (a64_program_bytes a64_fill_program ++ rest).

Lemma a64_fetch_instr_fill_nth :
  forall s rest k i,
    (k < 5)%nat ->
    nth k a64_fill_program a64_nop = i ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_code_ok (a64_mem s) (a64_fill_base rest) ->
    a64_fetch_instr s = a64_decode_word (a64_word i).
Proof.
  intros s rest k i Hk Hnth Hpc Hok.
  subst i.
  unfold a64_fetch_instr.
  rewrite Hpc.
  rewrite (a64_fetch32_code_ok (a64_mem s) (a64_fill_base rest) k Hk Hok).
  unfold a64_fill_base.
  rewrite (a64_fetch32_program_nth a64_fill_program rest k
    ltac:(simpl; lia)).
  rewrite a64_decode_word_mask32.
  reflexivity.
Qed.

Lemma a64_decode_fill_strb :
  a64_decode_word (a64_word (a64_strb_w_post 6 2 1%N)) =
  Some (a64_strb_w_post 6 2 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_step_fill_cbz_taken :
  forall s rest,
    a64_pc s = 0%N ->
    a64_code_ok (a64_mem s) (a64_fill_base rest) ->
    a64_halted s = false ->
    a64_reg s 5 = 0%N ->
    a64_step s = a64_set_pc s 16%N.
Proof.
  intros s rest Hpc Hok Hhalt Hreg.
  assert (Hk0 : (0 < 5)%nat) by lia.
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_cbz_w 5 4%N)).
  { rewrite (a64_fetch_instr_fill_nth s rest 0%nat (a64_cbz_w 5 4%N)
      Hk0 eq_refl Hpc0 Hok).
    apply a64_decode_sum_cbz. }
  rewrite (a64_step_of_fetch s (a64_cbz_w 5 4%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  assert (Hmask0 : N.land 0%N a64_mask32 = 0%N) by (vm_compute; reflexivity).
  rewrite Hmask0.
  assert (Heq0 : N.eqb 0%N 0%N = true) by (apply N.eqb_eq; reflexivity).
  rewrite Heq0.
  rewrite a64_rel_target19_sum.
  reflexivity.
Qed.

Lemma a64_step_fill_cbz_not_taken :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_code_ok (a64_mem s) (a64_fill_base rest) ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s = a64_set_pc s 4%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hok Hhalt Hreg.
  assert (Hk0 : (0 < 5)%nat) by lia.
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_cbz_w 5 4%N)).
  { rewrite (a64_fetch_instr_fill_nth s rest 0%nat (a64_cbz_w 5 4%N)
      Hk0 eq_refl Hpc0 Hok).
    apply a64_decode_sum_cbz. }
  rewrite (a64_step_of_fetch s (a64_cbz_w 5 4%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  rewrite a64_land_nat_counter by exact Hlt.
  rewrite a64_N_eqb_of_nat_pos by exact Hpos.
  assert (Hadd : N.add 0%N 4%N = 4%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_fill_strb :
  forall s rest off b,
    (b < 256)%N ->
    (20 + off + 1 < 2 ^ 64)%nat ->
    a64_pc s = 4%N ->
    a64_code_ok (a64_mem s) (a64_fill_base rest) ->
    a64_halted s = false ->
    a64_reg s 2 = N.of_nat (20 + off)%nat ->
    a64_reg s 6 = b ->
    a64_step s =
      a64_set_pc
        (a64_set_reg
          (a64_set_mem s (N.of_nat (20 + off)%nat) b)
          2 (N.of_nat (20 + off + 1)%nat))
        8%N.
Proof.
  intros s rest off b Hb Hinc Hpc Hok Hhalt Hreg2 Hreg6.
  assert (Hk1 : (1 < 5)%nat) by lia.
  assert (Hpc1 : a64_pc s = N.of_nat (4 * 1)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s =
    Some (a64_strb_w_post 6 2 1%N)).
  { rewrite (a64_fetch_instr_fill_nth s rest 1%nat
      (a64_strb_w_post 6 2 1%N) Hk1 eq_refl Hpc1 Hok).
    apply a64_decode_fill_strb. }
  rewrite (a64_step_of_fetch s (a64_strb_w_post 6 2 1%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg2. cbn [Nat.eqb].
  rewrite Hreg6. cbn [Nat.eqb].
  rewrite a64_land_small_byte_ff by exact Hb.
  rewrite (a64_add_signed9_one (20 + off)%nat Hinc).
  rewrite Hpc.
  assert (Hadd : N.add 4%N 4%N = 8%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_fill_sub :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 8%N ->
    a64_code_ok (a64_mem s) (a64_fill_base rest) ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s =
      a64_set_pc (a64_set_reg s 5 (N.of_nat (n - 1)%nat)) 12%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hok Hhalt Hreg.
  assert (Hk2 : (2 < 5)%nat) by lia.
  assert (Hpc2 : a64_pc s = N.of_nat (4 * 2)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_sub_w_imm 5 5 1%N)).
  { rewrite (a64_fetch_instr_fill_nth s rest 2%nat
      (a64_sub_w_imm 5 5 1%N) Hk2 eq_refl Hpc2 Hok).
    apply a64_decode_countdown_sub. }
  rewrite (a64_step_of_fetch s (a64_sub_w_imm 5 5 1%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg. cbn [Nat.eqb].
  assert (Hland1 : N.land 1%N 0xFFF%N = 1%N) by (vm_compute; reflexivity).
  rewrite Hland1.
  rewrite a64_sub_w_pred by assumption.
  rewrite Hpc.
  assert (Hadd : N.add 8%N 4%N = 12%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_fill_branch :
  forall s rest,
    a64_pc s = 12%N ->
    a64_code_ok (a64_mem s) (a64_fill_base rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_pc s 0%N.
Proof.
  intros s rest Hpc Hok Hhalt.
  assert (Hk3 : (3 < 5)%nat) by lia.
  assert (Hpc3 : a64_pc s = N.of_nat (4 * 3)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_b 0x3FFFFFD%N)).
  { rewrite (a64_fetch_instr_fill_nth s rest 3%nat
      (a64_b 0x3FFFFFD%N) Hk3 eq_refl Hpc3 Hok).
    apply a64_decode_sum_branch. }
  rewrite (a64_step_of_fetch s (a64_b 0x3FFFFFD%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc.
  rewrite a64_rel_target_sum.
  reflexivity.
Qed.

Lemma a64_step_fill_wfi :
  forall s rest,
    a64_pc s = 16%N ->
    a64_code_ok (a64_mem s) (a64_fill_base rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_halted s true.
Proof.
  intros s rest Hpc Hok Hhalt.
  assert (Hk4 : (4 < 5)%nat) by lia.
  assert (Hpc4 : a64_pc s = N.of_nat (4 * 4)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some a64_wfi).
  { rewrite (a64_fetch_instr_fill_nth s rest 4%nat a64_wfi
      Hk4 eq_refl Hpc4 Hok).
    apply a64_decode_encode_wfi. }
  rewrite (a64_step_of_fetch s a64_wfi Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  reflexivity.
Qed.

Lemma a64_fill_neq_shift :
  forall off j,
    N.of_nat (20 + off) <> N.of_nat (20 + off + 1 + j).
Proof.
  intros off j Heq.
  assert (Hlt : (N.of_nat (20 + off) < N.of_nat (20 + off + 1 + j))%N).
  { apply a64_N_of_nat_lt_of_nat_lt. lia. }
  rewrite Heq in Hlt. exact (N.lt_irrefl _ Hlt).
Qed.

Lemma a64_run_fill_program :
  forall k off b s rest,
    (k < 2 ^ 32)%nat ->
    (b < 256)%N ->
    (20 + off + k < 2 ^ 64)%nat ->
    a64_code_ok (a64_mem s) (a64_fill_base rest) ->
    a64_pc s = 0%N ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat k ->
    a64_reg s 2 = N.of_nat (20 + off)%nat ->
    a64_reg s 6 = b ->
    a64_halted (a64_run (4 * k + 2)%nat s) = true /\
    a64_pc (a64_run (4 * k + 2)%nat s) = 16%N /\
    a64_reg (a64_run (4 * k + 2)%nat s) 5 = 0%N /\
    a64_reg (a64_run (4 * k + 2)%nat s) 2 =
      N.of_nat (20 + off + k)%nat /\
    a64_reg (a64_run (4 * k + 2)%nat s) 6 = b /\
    (forall j, (j < k)%nat ->
      a64_mem (a64_run (4 * k + 2)%nat s) (N.of_nat (20 + off + j)) = b) /\
    (forall a,
      (forall j, (j < k)%nat -> a <> N.of_nat (20 + off + j)) ->
      a64_mem (a64_run (4 * k + 2)%nat s) a = a64_mem s a) /\
    a64_code_ok (a64_mem (a64_run (4 * k + 2)%nat s)) (a64_fill_base rest).
Proof.
  induction k as [|k' IH];
    intros off b s rest Hk32 Hb Hbound Hok Hpc Hhalt Hreg5 Hreg2 Hreg6.
  - change (a64_halted (a64_step (a64_step s)) = true /\
            a64_pc (a64_step (a64_step s)) = 16%N /\
            a64_reg (a64_step (a64_step s)) 5 = 0%N /\
            a64_reg (a64_step (a64_step s)) 2 =
              N.of_nat (20 + off + 0)%nat /\
            a64_reg (a64_step (a64_step s)) 6 = b /\
            (forall j, (j < 0)%nat ->
              a64_mem (a64_step (a64_step s))
                (N.of_nat (20 + off + j)) = b) /\
            (forall a,
              (forall j, (j < 0)%nat ->
                a <> N.of_nat (20 + off + j)) ->
              a64_mem (a64_step (a64_step s)) a = a64_mem s a) /\
            a64_code_ok
              (a64_mem (a64_step (a64_step s))) (a64_fill_base rest)).
    assert (Hreg50 : a64_reg s 5 = 0%N).
    { rewrite Hreg5. reflexivity. }
    set (s1 := a64_set_pc s 16%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_fill_cbz_taken s rest); assumption. }
    assert (Hpc1 : a64_pc s1 = 16%N) by reflexivity.
    assert (Hok1 : a64_code_ok (a64_mem s1) (a64_fill_base rest)).
    { unfold s1. exact Hok. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hstep2 : a64_step s1 = a64_set_halted s1 true).
    { apply (a64_step_fill_wfi s1 rest); assumption. }
    rewrite Hstep1, Hstep2.
    split.
    + reflexivity.
    + split.
      * reflexivity.
      * split.
        -- change (a64_reg s 5 = 0%N). exact Hreg50.
        -- split.
           ++ change (a64_reg s 2 = N.of_nat (20 + off + 0)%nat).
              replace (20 + off + 0)%nat with (20 + off)%nat by lia.
              exact Hreg2.
           ++ split.
              ** change (a64_reg s 6 = b). exact Hreg6.
              ** split.
                 --- intros j Hj. lia.
                 --- split.
                     +++ intros a Ha.
                         change (a64_mem s a = a64_mem s a). reflexivity.
                     +++ change (a64_code_ok (a64_mem s) (a64_fill_base rest)).
                         exact Hok.
  - pose proof a64_two32_gt_256 as H256.
    assert (Hpos : (0 < S k')%nat) by lia.
    assert (Hlt : (S k' < 2 ^ 32)%nat) by lia.
    assert (Hinc : (20 + off + 1 < 2 ^ 64)%nat) by lia.
    set (s1 := a64_set_pc s 4%N).
    set (s2 := a64_set_pc
      (a64_set_reg
        (a64_set_mem s1 (N.of_nat (20 + off)%nat) b)
        2 (N.of_nat (20 + off + 1)%nat))
      8%N).
    set (s3 := a64_set_pc
      (a64_set_reg s2 5 (N.of_nat k')) 12%N).
    set (s4 := a64_set_pc s3 0%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_fill_cbz_not_taken s rest (S k'));
        try assumption; try lia. }
    assert (Hpc1 : a64_pc s1 = 4%N) by reflexivity.
    assert (Hok1 : a64_code_ok (a64_mem s1) (a64_fill_base rest)).
    { unfold s1. exact Hok. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hreg21 : a64_reg s1 2 = N.of_nat (20 + off)%nat).
    { unfold s1. exact Hreg2. }
    assert (Hreg61 : a64_reg s1 6 = b).
    { unfold s1. exact Hreg6. }
    assert (Hstep2 : a64_step s1 = s2).
    { unfold s2. apply (a64_step_fill_strb s1 rest off b Hb Hinc);
        try assumption; try reflexivity. }
    assert (Hok2 : a64_code_ok (a64_mem s2) (a64_fill_base rest)).
    { unfold s2.
      change (a64_code_ok
        (a64_mem (a64_set_mem s1 (N.of_nat (20 + off)%nat) b))
        (a64_fill_base rest)).
      apply a64_code_ok_set_fill_byte. exact Hok1. }
    assert (Hhalt2 : a64_halted s2 = false).
    { unfold s2. exact Hhalt1. }
    assert (Hreg52 : a64_reg s2 5 = N.of_nat (S k')).
    { unfold s2. change (a64_reg
        (a64_set_reg
          (a64_set_mem s1 (N.of_nat (20 + off)%nat) b)
          2 (N.of_nat (20 + off + 1)%nat)) 5 = N.of_nat (S k')).
      rewrite (a64_set_reg_other _ 2 _ 5) by discriminate.
      exact Hreg5. }
    assert (Hreg22 : a64_reg s2 2 = N.of_nat (20 + off + 1)%nat).
    { unfold s2. change (a64_reg
        (a64_set_reg
          (a64_set_mem s1 (N.of_nat (20 + off)%nat) b)
          2 (N.of_nat (20 + off + 1)%nat)) 2 =
        N.of_nat (20 + off + 1)%nat).
      apply a64_set_reg_same. }
    assert (Hreg62 : a64_reg s2 6 = b).
    { unfold s2. change (a64_reg
        (a64_set_reg
          (a64_set_mem s1 (N.of_nat (20 + off)%nat) b)
          2 (N.of_nat (20 + off + 1)%nat)) 6 = b).
      rewrite (a64_set_reg_other _ 2 _ 6) by discriminate.
      exact Hreg61. }
    assert (Hpc2 : a64_pc s2 = 8%N) by reflexivity.
    assert (Hstep3r : a64_step s2 =
      a64_set_pc (a64_set_reg s2 5 (N.of_nat (S k' - 1)%nat)) 12%N).
    { apply (a64_step_fill_sub s2 rest (S k')); try assumption; try lia. }
    assert (Hsubk : (S k' - 1)%nat = k') by lia.
    rewrite Hsubk in Hstep3r.
    assert (Hstep3 : a64_step s2 = s3).
    { unfold s3. exact Hstep3r. }
    assert (Hok3 : a64_code_ok (a64_mem s3) (a64_fill_base rest)).
    { unfold s3. exact Hok2. }
    assert (Hhalt3 : a64_halted s3 = false).
    { unfold s3. exact Hhalt2. }
    assert (Hreg53 : a64_reg s3 5 = N.of_nat k').
    { unfold s3. change (a64_reg (a64_set_reg s2 5 (N.of_nat k')) 5 =
        N.of_nat k').
      apply a64_set_reg_same. }
    assert (Hreg23 : a64_reg s3 2 = N.of_nat (20 + off + 1)%nat).
    { unfold s3. change (a64_reg (a64_set_reg s2 5 (N.of_nat k')) 2 =
        N.of_nat (20 + off + 1)%nat).
      rewrite (a64_set_reg_other s2 5 (N.of_nat k') 2) by discriminate.
      exact Hreg22. }
    assert (Hreg63 : a64_reg s3 6 = b).
    { unfold s3. change (a64_reg (a64_set_reg s2 5 (N.of_nat k')) 6 = b).
      rewrite (a64_set_reg_other s2 5 (N.of_nat k') 6) by discriminate.
      exact Hreg62. }
    assert (Hpc3 : a64_pc s3 = 12%N) by reflexivity.
    assert (Hstep4 : a64_step s3 = s4).
    { unfold s4. apply (a64_step_fill_branch s3 rest); assumption. }
    assert (Hrun4 : a64_run 4%nat s = s4).
    { change (a64_step (a64_step (a64_step (a64_step s))) = s4).
      rewrite Hstep1, Hstep2, Hstep3, Hstep4. reflexivity. }
    assert (Hok4 : a64_code_ok (a64_mem s4) (a64_fill_base rest)).
    { unfold s4. exact Hok3. }
    assert (Hpc4 : a64_pc s4 = 0%N) by reflexivity.
    assert (Hhalt4 : a64_halted s4 = false).
    { unfold s4. exact Hhalt3. }
    assert (Hreg54 : a64_reg s4 5 = N.of_nat k').
    { unfold s4. exact Hreg53. }
    assert (Hreg24 : a64_reg s4 2 = N.of_nat (20 + (off + 1))%nat).
    { unfold s4.
      change (a64_reg s3 2 = N.of_nat (20 + (off + 1))%nat).
      rewrite Hreg23. cbn [Nat.eqb].
      replace (20 + (off + 1))%nat with (20 + off + 1)%nat by lia.
      reflexivity. }
    assert (Hreg64 : a64_reg s4 6 = b).
    { unfold s4. exact Hreg63. }
    assert (Hbound' : (20 + (off + 1) + k' < 2 ^ 64)%nat) by lia.
    assert (Hk'32 : (k' < 2 ^ 32)%nat) by lia.
    destruct (IH (off + 1)%nat b s4 rest Hk'32 Hb Hbound' Hok4 Hpc4 Hhalt4
      Hreg54 Hreg24 Hreg64)
      as [Hh [Hpcr [Hr5 [Hr2 [Hr6 [Hrange [Houtside Hokr]]]]]]].
    replace (4 * S k' + 2)%nat with (4 + (4 * k' + 2))%nat by lia.
    rewrite a64_run_add.
    rewrite Hrun4.
    split.
    + exact Hh.
    + split.
      * exact Hpcr.
      * split.
        -- exact Hr5.
        -- split.
           ++ rewrite Hr2.
              replace (20 + (off + 1) + k')%nat with
                (20 + off + S k')%nat by lia.
              reflexivity.
           ++ split.
              ** exact Hr6.
              ** split.
                 --- intros j Hj.
                     destruct j as [|j'].
                     +++ (* first written byte survives later writes *)
                         replace (20 + off + 0)%nat with (20 + off)%nat by lia.
                         assert (Hnotlater : forall j0, (j0 < k')%nat ->
                           N.of_nat (20 + off) <>
                           N.of_nat (20 + (off + 1) + j0)).
                         { intros j0 Hj0 Heq.
                           assert (Heq' : N.of_nat (20 + off) =
                             N.of_nat (20 + off + 1 + j0)).
                           { replace (20 + off + 1 + j0)%nat with
                               (20 + (off + 1) + j0)%nat by lia.
                             exact Heq. }
                           exact (a64_fill_neq_shift off j0 Heq'). }
                         rewrite (Houtside (N.of_nat (20 + off)) Hnotlater).
                         unfold s4, s3, s2, s1.
                         cbn [a64_mem a64_set_pc a64_set_reg a64_set_mem].
                         apply a64_set_mem_same.
                     +++ (* later written bytes come from recursive call *)
                         assert (Heqidx : (20 + off + S j')%nat =
                           (20 + (off + 1) + j')%nat) by lia.
                         rewrite Heqidx.
                         apply Hrange. lia.
                 --- split.
                     { intros a Ha.
                     assert (Hnotfirst : a <> N.of_nat (20 + off)).
                     { intro Heq.
                       assert (Heq0 : a = N.of_nat (20 + off + 0)).
                       { replace (20 + off + 0)%nat with (20 + off)%nat by lia.
                         exact Heq. }
                       exact (Ha 0%nat ltac:(lia) Heq0). }
                     assert (Hnotlater : forall j0, (j0 < k')%nat ->
                       a <> N.of_nat (20 + (off + 1) + j0)).
                     { intros j0 Hj0 Heq.
                       assert (Hidx : N.of_nat (20 + (off + 1) + j0) =
                         N.of_nat (20 + off + S j0)).
                       { replace (20 + (off + 1) + j0)%nat with
                           (20 + off + S j0)%nat by lia. reflexivity. }
                       assert (HeqS : a = N.of_nat (20 + off + S j0)).
                       { rewrite <- Hidx. exact Heq. }
                       exact (Ha (S j0) ltac:(lia) HeqS). }
                     rewrite (Houtside a Hnotlater).
                     unfold s4, s3, s2, s1.
                     change (a64_mem
                       (a64_set_mem s (N.of_nat (20 + off)%nat) b) a =
                       a64_mem s a).
                     rewrite (a64_set_mem_other s
                       (N.of_nat (20 + off)%nat) b a Hnotfirst).
                     reflexivity. }
                     { exact Hokr. }
Qed.

(** ** Concrete byte-fill capstone *)

Definition a64_fill_demo_byte : N := 0x2A%N.

Definition a64_fill_demo_state (rest : list N) : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_set_reg
        (a64_state_of_mem (a64_fill_base rest))
        5 (N.of_nat 8))
      2 20%N)
    6 a64_fill_demo_byte.

Lemma a64_fill_demo_run :
  forall rest,
    let s := a64_fill_demo_state rest in
    a64_halted (a64_run (4 * 8 + 2)%nat s) = true /\
    a64_pc (a64_run (4 * 8 + 2)%nat s) = 16%N /\
    a64_reg (a64_run (4 * 8 + 2)%nat s) 5 = 0%N /\
    a64_reg (a64_run (4 * 8 + 2)%nat s) 2 = N.of_nat 28%nat /\
    a64_reg (a64_run (4 * 8 + 2)%nat s) 6 = 0x2A%N /\
    (forall j, (j < 8)%nat ->
      a64_mem (a64_run (4 * 8 + 2)%nat s) (N.of_nat (20 + j)) =
        0x2A%N) /\
    (forall a,
      (forall j, (j < 8)%nat -> a <> N.of_nat (20 + j)) ->
      a64_mem (a64_run (4 * 8 + 2)%nat s) a =
        a64_mem (a64_fill_demo_state rest) a).
Proof.
  intro rest.
  cbv zeta.
  set (s := a64_fill_demo_state rest).
  assert (Hk32 : (8 < 2 ^ 32)%nat).
  { pose proof a64_two32_gt_256 as H256. lia. }
  assert (Hb : (a64_fill_demo_byte < 256)%N) by (vm_compute; reflexivity).
  assert (Hbound : (20 + 0 + 8 < 2 ^ 64)%nat).
  { eapply Nat.lt_le_trans with (m := (2 ^ 6)%nat).
    - change (28 < 64)%nat. lia.
    - apply Nat.pow_le_mono_r; lia. }
  assert (Hok : a64_code_ok (a64_mem s) (a64_fill_base rest)).
  { unfold s, a64_fill_demo_state, a64_code_ok.
    intros i Hi. reflexivity. }
  assert (Hpc : a64_pc s = 0%N) by reflexivity.
  assert (Hhalt : a64_halted s = false) by reflexivity.
  assert (Hreg5 : a64_reg s 5 = N.of_nat 8).
  { unfold s, a64_fill_demo_state.
    rewrite (a64_set_reg_other _ 6 _ 5) by discriminate.
    rewrite (a64_set_reg_other _ 2 _ 5) by discriminate.
    apply a64_set_reg_same. }
  assert (Hreg2 : a64_reg s 2 = 20%N).
  { unfold s, a64_fill_demo_state.
    rewrite (a64_set_reg_other _ 6 _ 2) by discriminate.
    apply a64_set_reg_same. }
  assert (Hreg6 : a64_reg s 6 = a64_fill_demo_byte).
  { unfold s, a64_fill_demo_state. apply a64_set_reg_same. }
  destruct (a64_run_fill_program 8 0 a64_fill_demo_byte s rest
    Hk32 Hb Hbound Hok Hpc Hhalt Hreg5 Hreg2 Hreg6)
    as [Hh [Hpcr [Hr5 [Hr2 [Hr6 [Hrange [Houtside Hokf]]]]]]].
  split.
  { exact Hh. }
  split.
  { exact Hpcr. }
  split.
  { exact Hr5. }
  split.
  { rewrite Hr2. replace (20 + 0 + 8)%nat with 28%nat by lia.
    reflexivity. }
  split.
  { rewrite Hr6. reflexivity. }
  split.
  { intros j Hj.
    specialize (Hrange j Hj).
    replace (20 + 0 + j)%nat with (20 + j)%nat in Hrange by lia.
    exact Hrange. }
  { intros a Ha.
    apply Houtside.
    intros j Hj Heq.
    apply (Ha j Hj).
    replace (20 + 0 + j)%nat with (20 + j)%nat in Heq by lia.
    exact Heq. }
Qed.

(** ** Symbolic memory byte-copy loop *)

Definition a64_copy_program : list A64Instr :=
  [a64_cbz_w 5 5%N;
   a64_ldrb_w_post 6 2 1%N;
   a64_strb_w_post 6 3 1%N;
   a64_sub_w_imm 5 5 1%N;
   a64_b 0x3FFFFFC%N;
   a64_wfi].

Definition a64_copy_base (rest : list N) : N -> N :=
  a64_load_bytes (a64_program_bytes a64_copy_program ++ rest).

Definition a64_copy_code_ok (mem base : N -> N) : Prop :=
  forall i, (i < 24)%nat -> mem (N.of_nat i) = base (N.of_nat i).

Lemma a64_fetch32_copy_code_ok :
  forall mem base k,
    (k < 6)%nat ->
    a64_copy_code_ok mem base ->
    a64_fetch32 mem (N.of_nat (4 * k)) =
    a64_fetch32 base (N.of_nat (4 * k)).
Proof.
  intros mem base k Hk Hok.
  unfold a64_copy_code_ok in Hok.
  unfold a64_fetch32, a64_byte.
  rewrite (Hok (4 * k)%nat ltac:(lia)).
  rewrite a64_N_of_nat_add1.
  rewrite (Hok (4 * k + 1)%nat ltac:(lia)).
  rewrite a64_N_of_nat_add2.
  rewrite (Hok (4 * k + 2)%nat ltac:(lia)).
  rewrite a64_N_of_nat_add3.
  rewrite (Hok (4 * k + 3)%nat ltac:(lia)).
  reflexivity.
Qed.

Lemma a64_fetch_instr_copy_nth :
  forall s rest k i,
    (k < 6)%nat ->
    nth k a64_copy_program a64_nop = i ->
    a64_pc s = N.of_nat (4 * k)%nat ->
    a64_copy_code_ok (a64_mem s) (a64_copy_base rest) ->
    a64_fetch_instr s = a64_decode_word (a64_word i).
Proof.
  intros s rest k i Hk Hnth Hpc Hok.
  subst i.
  unfold a64_fetch_instr.
  rewrite Hpc.
  rewrite (a64_fetch32_copy_code_ok (a64_mem s) (a64_copy_base rest)
    k Hk Hok).
  unfold a64_copy_base.
  rewrite (a64_fetch32_program_nth a64_copy_program rest k
    ltac:(simpl; lia)).
  rewrite a64_decode_word_mask32.
  reflexivity.
Qed.

Lemma a64_copy_code_ok_set_byte :
  forall s base b dest_addr,
    a64_copy_code_ok (a64_mem s) base ->
    (24 <= dest_addr)%nat ->
    a64_copy_code_ok
      (a64_mem (a64_set_mem s (N.of_nat dest_addr) b)) base.
Proof.
  intros s base b dest_addr Hok Hdest i Hi.
  unfold a64_copy_code_ok in *.
  rewrite (a64_set_mem_other s (N.of_nat dest_addr) b (N.of_nat i)).
  - apply Hok. exact Hi.
  - intro Heq.
    assert (Hlt : (N.of_nat i < N.of_nat dest_addr)%N).
    { apply a64_N_of_nat_lt_of_nat_lt. lia. }
    rewrite Heq in Hlt. exact (N.lt_irrefl _ Hlt).
Qed.

Lemma a64_decode_copy_strb :
  a64_decode_word (a64_word (a64_strb_w_post 6 3 1%N)) =
  Some (a64_strb_w_post 6 3 1%N).
Proof. vm_compute. reflexivity. Qed.

Lemma a64_step_copy_cbz_taken :
  forall s rest,
    a64_pc s = 0%N ->
    a64_copy_code_ok (a64_mem s) (a64_copy_base rest) ->
    a64_halted s = false ->
    a64_reg s 5 = 0%N ->
    a64_step s = a64_set_pc s 20%N.
Proof.
  intros s rest Hpc Hok Hhalt Hreg.
  assert (Hk0 : (0 < 6)%nat) by lia.
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_cbz_w 5 5%N)).
  { rewrite (a64_fetch_instr_copy_nth s rest 0%nat (a64_cbz_w 5 5%N)
      Hk0 eq_refl Hpc0 Hok).
    apply a64_decode_count_cbz. }
  rewrite (a64_step_of_fetch s (a64_cbz_w 5 5%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  assert (Hmask0 : N.land 0%N a64_mask32 = 0%N) by (vm_compute; reflexivity).
  rewrite Hmask0.
  assert (Heq0 : N.eqb 0%N 0%N = true) by (apply N.eqb_eq; reflexivity).
  rewrite Heq0.
  rewrite a64_rel_target19_count.
  reflexivity.
Qed.

Lemma a64_step_copy_cbz_not_taken :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 0%N ->
    a64_copy_code_ok (a64_mem s) (a64_copy_base rest) ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s = a64_set_pc s 4%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hok Hhalt Hreg.
  assert (Hk0 : (0 < 6)%nat) by lia.
  assert (Hpc0 : a64_pc s = N.of_nat (4 * 0)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_cbz_w 5 5%N)).
  { rewrite (a64_fetch_instr_copy_nth s rest 0%nat (a64_cbz_w 5 5%N)
      Hk0 eq_refl Hpc0 Hok).
    apply a64_decode_count_cbz. }
  rewrite (a64_step_of_fetch s (a64_cbz_w 5 5%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc, Hreg. cbn [Nat.eqb].
  rewrite a64_land_nat_counter by exact Hlt.
  rewrite a64_N_eqb_of_nat_pos by exact Hpos.
  assert (Hadd : N.add 0%N 4%N = 4%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_copy_ldrb :
  forall s rest src_addr b,
    (b < 256)%N ->
    (src_addr + 1 < 2 ^ 64)%nat ->
    a64_pc s = 4%N ->
    a64_copy_code_ok (a64_mem s) (a64_copy_base rest) ->
    a64_halted s = false ->
    a64_reg s 2 = N.of_nat src_addr ->
    a64_mem s (N.of_nat src_addr) = b ->
    a64_step s =
      a64_set_pc
        (a64_set_reg (a64_set_reg s 6 b) 2 (N.of_nat (src_addr + 1)))
        8%N.
Proof.
  intros s rest src_addr b Hb Hinc Hpc Hok Hhalt Hreg2 Hmemlookup.
  assert (Hk1 : (1 < 6)%nat) by lia.
  assert (Hpc1 : a64_pc s = N.of_nat (4 * 1)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s =
    Some (a64_ldrb_w_post 6 2 1%N)).
  { rewrite (a64_fetch_instr_copy_nth s rest 1%nat
      (a64_ldrb_w_post 6 2 1%N) Hk1 eq_refl Hpc1 Hok).
    apply a64_decode_blob_ldrb. }
  rewrite (a64_step_of_fetch s (a64_ldrb_w_post 6 2 1%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg2, Hmemlookup. cbn [Nat.eqb].
  rewrite a64_land_small_byte_ff by exact Hb.
  rewrite (a64_add_signed9_one src_addr Hinc).
  rewrite Hpc.
  assert (Hadd : N.add 4%N 4%N = 8%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_copy_strb :
  forall s rest dest_addr b,
    (b < 256)%N ->
    (dest_addr + 1 < 2 ^ 64)%nat ->
    (24 <= dest_addr)%nat ->
    a64_pc s = 8%N ->
    a64_copy_code_ok (a64_mem s) (a64_copy_base rest) ->
    a64_halted s = false ->
    a64_reg s 3 = N.of_nat dest_addr ->
    a64_reg s 6 = b ->
    a64_step s =
      a64_set_pc
        (a64_set_reg
          (a64_set_mem s (N.of_nat dest_addr) b)
          3 (N.of_nat (dest_addr + 1)))
        12%N.
Proof.
  intros s rest dest_addr b Hb Hinc Hdest24 Hpc Hok Hhalt Hreg3 Hreg6.
  assert (Hk2 : (2 < 6)%nat) by lia.
  assert (Hpc2 : a64_pc s = N.of_nat (4 * 2)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s =
    Some (a64_strb_w_post 6 3 1%N)).
  { rewrite (a64_fetch_instr_copy_nth s rest 2%nat
      (a64_strb_w_post 6 3 1%N) Hk2 eq_refl Hpc2 Hok).
    apply a64_decode_copy_strb. }
  rewrite (a64_step_of_fetch s (a64_strb_w_post 6 3 1%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg3, Hreg6. cbn [Nat.eqb].
  rewrite a64_land_small_byte_ff by exact Hb.
  rewrite (a64_add_signed9_one dest_addr Hinc).
  rewrite Hpc.
  assert (Hadd : N.add 8%N 4%N = 12%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_copy_sub :
  forall s rest n,
    (0 < n)%nat -> (n < 2 ^ 32)%nat ->
    a64_pc s = 12%N ->
    a64_copy_code_ok (a64_mem s) (a64_copy_base rest) ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat n ->
    a64_step s =
      a64_set_pc (a64_set_reg s 5 (N.of_nat (n - 1)%nat)) 16%N.
Proof.
  intros s rest n Hpos Hlt Hpc Hok Hhalt Hreg.
  assert (Hk3 : (3 < 6)%nat) by lia.
  assert (Hpc3 : a64_pc s = N.of_nat (4 * 3)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_sub_w_imm 5 5 1%N)).
  { rewrite (a64_fetch_instr_copy_nth s rest 3%nat
      (a64_sub_w_imm 5 5 1%N) Hk3 eq_refl Hpc3 Hok).
    apply a64_decode_countdown_sub. }
  rewrite (a64_step_of_fetch s (a64_sub_w_imm 5 5 1%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hreg. cbn [Nat.eqb].
  assert (Hland1 : N.land 1%N 0xFFF%N = 1%N) by (vm_compute; reflexivity).
  rewrite Hland1.
  rewrite a64_sub_w_pred by assumption.
  rewrite Hpc.
  assert (Hadd : N.add 12%N 4%N = 16%N) by (vm_compute; reflexivity).
  rewrite Hadd.
  reflexivity.
Qed.

Lemma a64_step_copy_branch :
  forall s rest,
    a64_pc s = 16%N ->
    a64_copy_code_ok (a64_mem s) (a64_copy_base rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_pc s 0%N.
Proof.
  intros s rest Hpc Hok Hhalt.
  assert (Hk4 : (4 < 6)%nat) by lia.
  assert (Hpc4 : a64_pc s = N.of_nat (4 * 4)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some (a64_b 0x3FFFFFC%N)).
  { rewrite (a64_fetch_instr_copy_nth s rest 4%nat (a64_b 0x3FFFFFC%N)
      Hk4 eq_refl Hpc4 Hok).
    apply a64_decode_count_branch. }
  rewrite (a64_step_of_fetch s (a64_b 0x3FFFFFC%N) Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  cbn zeta.
  rewrite Hpc.
  rewrite a64_rel_target_count.
  reflexivity.
Qed.

Lemma a64_step_copy_wfi :
  forall s rest,
    a64_pc s = 20%N ->
    a64_copy_code_ok (a64_mem s) (a64_copy_base rest) ->
    a64_halted s = false ->
    a64_step s = a64_set_halted s true.
Proof.
  intros s rest Hpc Hok Hhalt.
  assert (Hk5 : (5 < 6)%nat) by lia.
  assert (Hpc5 : a64_pc s = N.of_nat (4 * 5)%nat).
  { rewrite Hpc. reflexivity. }
  assert (Hfetch : a64_fetch_instr s = Some a64_wfi).
  { rewrite (a64_fetch_instr_copy_nth s rest 5%nat a64_wfi
      Hk5 eq_refl Hpc5 Hok).
    apply a64_decode_encode_wfi. }
  rewrite (a64_step_of_fetch s a64_wfi Hhalt Hfetch).
  cbn [a64_is_control].
  unfold a64_exec.
  reflexivity.
Qed.

Lemma a64_copy_neq_shift :
  forall base j,
    N.of_nat base <> N.of_nat (base + 1 + j).
Proof.
  intros base j Heq.
  assert (Hlt : (N.of_nat base < N.of_nat (base + 1 + j))%N).
  { apply a64_N_of_nat_lt_of_nat_lt. lia. }
  rewrite Heq in Hlt. exact (N.lt_irrefl _ Hlt).
Qed.

Lemma a64_run_copy_program :
  forall k src_off dst_off data s rest,
    (k < 2 ^ 32)%nat ->
    (src_off + k <= length data)%nat ->
    (24 + length data + dst_off + k < 2 ^ 64)%nat ->
    (forall i, (nth i data 0%N < 256)%N) ->
    (forall j, (j < k)%nat ->
      a64_mem s (N.of_nat (24 + src_off + j)) =
        nth (src_off + j) data 0%N) ->
    a64_copy_code_ok (a64_mem s) (a64_copy_base rest) ->
    a64_pc s = 0%N ->
    a64_halted s = false ->
    a64_reg s 5 = N.of_nat k ->
    a64_reg s 2 = N.of_nat (24 + src_off)%nat ->
    a64_reg s 3 = N.of_nat (24 + length data + dst_off)%nat ->
    a64_halted (a64_run (5 * k + 2)%nat s) = true /\
    a64_pc (a64_run (5 * k + 2)%nat s) = 20%N /\
    a64_reg (a64_run (5 * k + 2)%nat s) 5 = 0%N /\
    a64_reg (a64_run (5 * k + 2)%nat s) 2 =
      N.of_nat (24 + src_off + k)%nat /\
    a64_reg (a64_run (5 * k + 2)%nat s) 3 =
      N.of_nat (24 + length data + dst_off + k)%nat /\
    (forall j, (j < k)%nat ->
      a64_mem (a64_run (5 * k + 2)%nat s)
        (N.of_nat (24 + length data + dst_off + j)) =
      nth (src_off + j) data 0%N) /\
    (forall a,
      (forall j, (j < k)%nat ->
        a <> N.of_nat (24 + length data + dst_off + j)) ->
      a64_mem (a64_run (5 * k + 2)%nat s) a = a64_mem s a) /\
    a64_copy_code_ok
      (a64_mem (a64_run (5 * k + 2)%nat s)) (a64_copy_base rest).
Proof.
  induction k as [|k' IH];
    intros src_off dst_off data s rest Hk32 Hlen Hbound Hbytes Hsrc Hok
      Hpc Hhalt Hreg5 Hreg2 Hreg3.
  - change (a64_halted (a64_step (a64_step s)) = true /\
            a64_pc (a64_step (a64_step s)) = 20%N /\
            a64_reg (a64_step (a64_step s)) 5 = 0%N /\
            a64_reg (a64_step (a64_step s)) 2 =
              N.of_nat (24 + src_off + 0)%nat /\
            a64_reg (a64_step (a64_step s)) 3 =
              N.of_nat (24 + length data + dst_off + 0)%nat /\
            (forall j, (j < 0)%nat ->
              a64_mem (a64_step (a64_step s))
                (N.of_nat (24 + length data + dst_off + j)) =
              nth (src_off + j) data 0%N) /\
            (forall a,
              (forall j, (j < 0)%nat ->
                a <> N.of_nat (24 + length data + dst_off + j)) ->
              a64_mem (a64_step (a64_step s)) a = a64_mem s a) /\
            a64_copy_code_ok
              (a64_mem (a64_step (a64_step s))) (a64_copy_base rest)).
    assert (Hreg50 : a64_reg s 5 = 0%N).
    { rewrite Hreg5. reflexivity. }
    set (s1 := a64_set_pc s 20%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_copy_cbz_taken s rest); assumption. }
    assert (Hpc1 : a64_pc s1 = 20%N) by reflexivity.
    assert (Hok1 : a64_copy_code_ok (a64_mem s1) (a64_copy_base rest)).
    { unfold s1. exact Hok. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hstep2 : a64_step s1 = a64_set_halted s1 true).
    { apply (a64_step_copy_wfi s1 rest); assumption. }
    rewrite Hstep1, Hstep2.
    split.
    + reflexivity.
    + split.
      * reflexivity.
      * split.
        -- change (a64_reg s 5 = 0%N). exact Hreg50.
        -- split.
           ++ change (a64_reg s 2 = N.of_nat (24 + src_off + 0)%nat).
              replace (24 + src_off + 0)%nat with (24 + src_off)%nat by lia.
              exact Hreg2.
           ++ split.
              ** change (a64_reg s 3 =
                  N.of_nat (24 + length data + dst_off + 0)%nat).
                 replace (24 + length data + dst_off + 0)%nat with
                   (24 + length data + dst_off)%nat by lia.
                 exact Hreg3.
              ** split.
                 --- intros j Hj. lia.
                 --- split.
                     +++ intros a Ha.
                         change (a64_mem s a = a64_mem s a). reflexivity.
                     +++ change (a64_copy_code_ok (a64_mem s)
                         (a64_copy_base rest)).
                         exact Hok.
  - pose proof a64_two32_gt_256 as H256.
    assert (Hpos : (0 < S k')%nat) by lia.
    assert (Hlt : (S k' < 2 ^ 32)%nat) by lia.
    assert (Hsrcinc : (24 + src_off + 1 < 2 ^ 64)%nat) by lia.
    assert (Hdstinc : (24 + length data + dst_off + 1 < 2 ^ 64)%nat) by lia.
    assert (Hbytes_src : (nth src_off data 0%N < 256)%N).
    { apply Hbytes. }
    assert (Hread : a64_mem s (N.of_nat (24 + src_off)) =
      nth src_off data 0%N).
    { specialize (Hsrc 0%nat ltac:(lia)).
      replace (24 + src_off + 0)%nat with (24 + src_off)%nat in Hsrc by lia.
      replace (src_off + 0)%nat with src_off in Hsrc by lia.
      exact Hsrc. }
    set (bsrc := nth src_off data 0%N).
    set (s1 := a64_set_pc s 4%N).
    set (s2 := a64_set_pc
      (a64_set_reg (a64_set_reg s1 6 bsrc) 2 (N.of_nat (24 + src_off + 1)))
      8%N).
    set (s3 := a64_set_pc
      (a64_set_reg
        (a64_set_mem s2 (N.of_nat (24 + length data + dst_off)) bsrc)
        3 (N.of_nat (24 + length data + dst_off + 1)))
      12%N).
    set (s4 := a64_set_pc (a64_set_reg s3 5 (N.of_nat k')) 16%N).
    set (s5 := a64_set_pc s4 0%N).
    assert (Hstep1 : a64_step s = s1).
    { unfold s1. apply (a64_step_copy_cbz_not_taken s rest (S k'));
        try assumption; try lia. }
    assert (Hpc1 : a64_pc s1 = 4%N) by reflexivity.
    assert (Hok1 : a64_copy_code_ok (a64_mem s1) (a64_copy_base rest)).
    { unfold s1. exact Hok. }
    assert (Hhalt1 : a64_halted s1 = false).
    { unfold s1. exact Hhalt. }
    assert (Hreg21 : a64_reg s1 2 = N.of_nat (24 + src_off)%nat).
    { unfold s1. exact Hreg2. }
    assert (Hread1 : a64_mem s1 (N.of_nat (24 + src_off)) = bsrc).
    { unfold s1. unfold bsrc. rewrite <- Hread. reflexivity. }
    assert (Hstep2 : a64_step s1 = s2).
    { unfold s2. apply (a64_step_copy_ldrb s1 rest (24 + src_off) bsrc);
        try assumption; try reflexivity. }
    assert (Hok2 : a64_copy_code_ok (a64_mem s2) (a64_copy_base rest)).
    { unfold s2. exact Hok1. }
    assert (Hhalt2 : a64_halted s2 = false).
    { unfold s2. exact Hhalt1. }
    assert (Hreg22 : a64_reg s2 2 = N.of_nat (24 + src_off + 1)%nat).
    { unfold s2. change (a64_reg
        (a64_set_reg (a64_set_reg s1 6 bsrc)
          2 (N.of_nat (24 + src_off + 1))) 2 =
        N.of_nat (24 + src_off + 1)%nat).
      apply a64_set_reg_same. }
    assert (Hreg32 : a64_reg s2 3 = N.of_nat (24 + length data + dst_off)%nat).
    { unfold s2. change (a64_reg
        (a64_set_reg (a64_set_reg s1 6 bsrc)
          2 (N.of_nat (24 + src_off + 1))) 3 =
        N.of_nat (24 + length data + dst_off)%nat).
      rewrite (a64_set_reg_other _ 2 _ 3) by discriminate.
      rewrite (a64_set_reg_other s1 6 bsrc 3) by discriminate.
      exact Hreg3. }
    assert (Hreg62 : a64_reg s2 6 = bsrc).
    { unfold s2. change (a64_reg
        (a64_set_reg (a64_set_reg s1 6 bsrc)
          2 (N.of_nat (24 + src_off + 1))) 6 = bsrc).
      rewrite (a64_set_reg_other _ 2 _ 6) by discriminate.
      apply a64_set_reg_same. }
    assert (Hpc2 : a64_pc s2 = 8%N) by reflexivity.
    assert (Hdest24 : (24 <= 24 + length data + dst_off)%nat) by lia.
    assert (Hstep3 : a64_step s2 = s3).
    { unfold s3. apply (a64_step_copy_strb s2 rest
        (24 + length data + dst_off) bsrc Hbytes_src Hdstinc Hdest24);
        try assumption; try reflexivity. }
    assert (Hok3 : a64_copy_code_ok (a64_mem s3) (a64_copy_base rest)).
    { unfold s3.
      change (a64_copy_code_ok
        (a64_mem (a64_set_mem s2
          (N.of_nat (24 + length data + dst_off)) bsrc))
        (a64_copy_base rest)).
      apply a64_copy_code_ok_set_byte; [exact Hok2 | exact Hdest24]. }
    assert (Hhalt3 : a64_halted s3 = false).
    { unfold s3. exact Hhalt2. }
    assert (Hreg53 : a64_reg s3 5 = N.of_nat (S k')).
    { unfold s3. change (a64_reg
        (a64_set_reg
          (a64_set_mem s2 (N.of_nat (24 + length data + dst_off)) bsrc)
          3 (N.of_nat (24 + length data + dst_off + 1))) 5 =
        N.of_nat (S k')).
      rewrite (a64_set_reg_other _ 3 _ 5) by discriminate.
      unfold s2. change (a64_reg
        (a64_set_reg (a64_set_reg s1 6 bsrc)
          2 (N.of_nat (24 + src_off + 1))) 5 = N.of_nat (S k')).
      rewrite (a64_set_reg_other _ 2 _ 5) by discriminate.
      rewrite (a64_set_reg_other s1 6 bsrc 5) by discriminate.
      unfold s1. exact Hreg5. }
    assert (Hreg23 : a64_reg s3 2 = N.of_nat (24 + src_off + 1)%nat).
    { unfold s3. change (a64_reg
        (a64_set_reg
          (a64_set_mem s2 (N.of_nat (24 + length data + dst_off)) bsrc)
          3 (N.of_nat (24 + length data + dst_off + 1))) 2 =
        N.of_nat (24 + src_off + 1)%nat).
      rewrite (a64_set_reg_other _ 3 _ 2) by discriminate.
      exact Hreg22. }
    assert (Hreg33 : a64_reg s3 3 =
      N.of_nat (24 + length data + dst_off + 1)%nat).
    { unfold s3. change (a64_reg
        (a64_set_reg
          (a64_set_mem s2 (N.of_nat (24 + length data + dst_off)) bsrc)
          3 (N.of_nat (24 + length data + dst_off + 1))) 3 =
        N.of_nat (24 + length data + dst_off + 1)%nat).
      apply a64_set_reg_same. }
    assert (Hpc3 : a64_pc s3 = 12%N) by reflexivity.
    assert (Hstep4r : a64_step s3 =
      a64_set_pc (a64_set_reg s3 5 (N.of_nat (S k' - 1)%nat)) 16%N).
    { apply (a64_step_copy_sub s3 rest (S k')); try assumption; try lia. }
    assert (Hsubk : (S k' - 1)%nat = k') by lia.
    rewrite Hsubk in Hstep4r.
    assert (Hstep4 : a64_step s3 = s4).
    { unfold s4. exact Hstep4r. }
    assert (Hok4 : a64_copy_code_ok (a64_mem s4) (a64_copy_base rest)).
    { unfold s4. exact Hok3. }
    assert (Hhalt4 : a64_halted s4 = false).
    { unfold s4. exact Hhalt3. }
    assert (Hreg54 : a64_reg s4 5 = N.of_nat k').
    { unfold s4. change (a64_reg (a64_set_reg s3 5 (N.of_nat k')) 5 =
        N.of_nat k').
      apply a64_set_reg_same. }
    assert (Hreg24 : a64_reg s4 2 = N.of_nat (24 + (src_off + 1))%nat).
    { unfold s4. change (a64_reg (a64_set_reg s3 5 (N.of_nat k')) 2 =
        N.of_nat (24 + (src_off + 1))%nat).
      rewrite (a64_set_reg_other s3 5 (N.of_nat k') 2) by discriminate.
      rewrite Hreg23. cbn [Nat.eqb].
      replace (24 + (src_off + 1))%nat with (24 + src_off + 1)%nat by lia.
      reflexivity. }
    assert (Hreg34 : a64_reg s4 3 =
      N.of_nat (24 + length data + (dst_off + 1))%nat).
    { unfold s4. change (a64_reg (a64_set_reg s3 5 (N.of_nat k')) 3 =
        N.of_nat (24 + length data + (dst_off + 1))%nat).
      rewrite (a64_set_reg_other s3 5 (N.of_nat k') 3) by discriminate.
      rewrite Hreg33. cbn [Nat.eqb].
      replace (24 + length data + (dst_off + 1))%nat with
        (24 + length data + dst_off + 1)%nat by lia.
      reflexivity. }
    assert (Hpc4 : a64_pc s4 = 16%N) by reflexivity.
    assert (Hstep5 : a64_step s4 = s5).
    { unfold s5. apply (a64_step_copy_branch s4 rest); assumption. }
    assert (Hrun5 : a64_run 5%nat s = s5).
    { change (a64_step (a64_step (a64_step (a64_step (a64_step s)))) = s5).
      rewrite Hstep1, Hstep2, Hstep3, Hstep4, Hstep5. reflexivity. }
    assert (Hok5 : a64_copy_code_ok (a64_mem s5) (a64_copy_base rest)).
    { unfold s5. exact Hok4. }
    assert (Hhalt5 : a64_halted s5 = false).
    { unfold s5. exact Hhalt4. }
    assert (Hpc5 : a64_pc s5 = 0%N) by reflexivity.
    assert (Hreg55 : a64_reg s5 5 = N.of_nat k').
    { unfold s5. exact Hreg54. }
    assert (Hreg25 : a64_reg s5 2 = N.of_nat (24 + (src_off + 1))%nat).
    { unfold s5. exact Hreg24. }
    assert (Hreg35 : a64_reg s5 3 =
      N.of_nat (24 + length data + (dst_off + 1))%nat).
    { unfold s5. exact Hreg34. }
    assert (Hsrc5 : forall j, (j < k')%nat ->
      a64_mem s5 (N.of_nat (24 + (src_off + 1) + j)) =
      nth ((src_off + 1) + j) data 0%N).
    { intros j Hj.
      assert (HltN : (N.of_nat (24 + (src_off + 1) + j) <
        N.of_nat (24 + length data + dst_off))%N).
      { apply a64_N_of_nat_lt_of_nat_lt. lia. }
      assert (Hne : N.of_nat (24 + (src_off + 1) + j) <>
        N.of_nat (24 + length data + dst_off)) by
        (intro Heq; rewrite Heq in HltN; exact (N.lt_irrefl _ HltN)).
      unfold s5, s4, s3, s2, s1.
      change (a64_mem
        (a64_set_mem s (N.of_nat (24 + length data + dst_off)) bsrc)
        (N.of_nat (24 + (src_off + 1) + j)) =
        nth ((src_off + 1) + j) data 0%N).
      rewrite (a64_set_mem_other s
        (N.of_nat (24 + length data + dst_off)) bsrc
        (N.of_nat (24 + (src_off + 1) + j)) Hne).
      specialize (Hsrc (S j) ltac:(lia)).
      replace (24 + src_off + S j)%nat with (24 + src_off + 1 + j)%nat
        in Hsrc by lia.
      replace (src_off + S j)%nat with (src_off + 1 + j)%nat in Hsrc by lia.
      replace (24 + (src_off + 1) + j)%nat with (24 + src_off + 1 + j)%nat
        by lia.
      exact Hsrc. }
    assert (Hlen' : ((src_off + 1) + k' <= length data)%nat) by lia.
    assert (Hbound' : (24 + length data + (dst_off + 1) + k' < 2 ^ 64)%nat)
      by lia.
    assert (Hk'32 : (k' < 2 ^ 32)%nat) by lia.
    destruct (IH (src_off + 1)%nat (dst_off + 1)%nat data s5 rest
      Hk'32 Hlen' Hbound' Hbytes Hsrc5 Hok5 Hpc5 Hhalt5 Hreg55 Hreg25 Hreg35)
      as [Hh [Hpcr [Hr5 [Hr2 [Hr3 [Hrange [Houtside Hokr]]]]]]].
    replace (5 * S k' + 2)%nat with (5 + (5 * k' + 2))%nat by lia.
    rewrite a64_run_add.
    rewrite Hrun5.
    split.
    + exact Hh.
    + split.
      * exact Hpcr.
      * split.
        -- exact Hr5.
        -- split.
           ++ rewrite Hr2.
              replace (24 + (src_off + 1) + k')%nat with
                (24 + src_off + S k')%nat by lia.
              reflexivity.
           ++ split.
              ** rewrite Hr3.
                 replace (24 + length data + (dst_off + 1) + k')%nat with
                   (24 + length data + dst_off + S k')%nat by lia.
                 reflexivity.
              ** split.
                 --- intros j Hj.
                     destruct j as [|j'].
                     +++ (* first byte at dst0 survives *)
                         replace (24 + length data + dst_off + 0)%nat with
                           (24 + length data + dst_off)%nat by lia.
                         assert (Hnotlater : forall j0, (j0 < k')%nat ->
                           N.of_nat (24 + length data + dst_off) <>
                           N.of_nat (24 + length data + (dst_off + 1) + j0)).
                         { intros j0 Hj0 Heq.
                           assert (Heq' : N.of_nat (24 + length data + dst_off) =
                             N.of_nat (24 + length data + dst_off + 1 + j0)).
                           { replace (24 + length data + dst_off + 1 + j0)%nat
                               with (24 + length data + (dst_off + 1) + j0)%nat
                               by lia.
                             exact Heq. }
                           exact (a64_copy_neq_shift
                             (24 + length data + dst_off) j0 Heq'). }
                         rewrite (Houtside
                           (N.of_nat (24 + length data + dst_off)) Hnotlater).
                         replace (src_off + 0)%nat with src_off by lia.
                         unfold s5, s4, s3, s2, s1.
                         change (a64_mem
                           (a64_set_mem s (N.of_nat (24 + length data + dst_off))
                             bsrc)
                           (N.of_nat (24 + length data + dst_off)) = bsrc).
                         apply a64_set_mem_same.
                     +++ (* later bytes from recursive call *)
                         replace (24 + length data + dst_off + S j')%nat with
                           (24 + length data + (dst_off + 1) + j')%nat by lia.
                         replace (src_off + S j')%nat with
                           ((src_off + 1) + j')%nat by lia.
                         apply Hrange. lia.
                 --- split.
                     { intros a Ha.
                     assert (Hnotfirst : a <> N.of_nat (24 + length data + dst_off)).
                     { intro Heq.
                       assert (Heq0 : a =
                         N.of_nat (24 + length data + dst_off + 0)).
                       { replace (24 + length data + dst_off + 0)%nat
                           with (24 + length data + dst_off)%nat by lia.
                         exact Heq. }
                       exact (Ha 0%nat ltac:(lia) Heq0). }
                     assert (Hnotlater : forall j0, (j0 < k')%nat ->
                       a <> N.of_nat (24 + length data + (dst_off + 1) + j0)).
                     { intros j0 Hj0 Heq.
                       assert (Hidx : N.of_nat (24 + length data + (dst_off + 1) + j0) =
                         N.of_nat (24 + length data + dst_off + S j0)).
                       { replace (24 + length data + dst_off + S j0)%nat
                           with (24 + length data + (dst_off + 1) + j0)%nat
                           by lia. reflexivity. }
                       assert (HeqS : a =
                         N.of_nat (24 + length data + dst_off + S j0)).
                       { rewrite <- Hidx. exact Heq. }
                       exact (Ha (S j0) ltac:(lia) HeqS). }
                     rewrite (Houtside a Hnotlater).
                     unfold s5, s4, s3, s2, s1.
                     change (a64_mem
                       (a64_set_mem s (N.of_nat (24 + length data + dst_off)) bsrc)
                       a = a64_mem s a).
                     rewrite (a64_set_mem_other s
                       (N.of_nat (24 + length data + dst_off)) bsrc a Hnotfirst).
                     reflexivity. }
                     { exact Hokr. }
Qed.

(** ** Concrete byte-copy capstone *)

Lemma a64_copy_program_length :
  length (a64_program_bytes a64_copy_program) = 24%nat.
Proof.
  rewrite a64_program_bytes_length.
  reflexivity.
Qed.

Lemma a64_copy_base_nth :
  forall data j,
    a64_copy_base data (N.of_nat (24 + j)%nat) = nth j data 0%N.
Proof.
  intros data j.
  unfold a64_copy_base.
  replace (24 + j)%nat with
    (length (a64_program_bytes a64_copy_program) + j)%nat.
  2: { rewrite a64_copy_program_length. reflexivity. }
  apply a64_load_bytes_append_nth.
Qed.

Definition a64_copy_demo_data : list N :=
  [0x11%N; 0x22%N; 0x33%N; 0x44%N;
   0x55%N; 0x66%N; 0x77%N; 0x88%N].

Definition a64_copy_demo_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_set_reg
        (a64_state_of_mem (a64_copy_base a64_copy_demo_data))
        5 (N.of_nat 4))
      2 (N.of_nat 24))
    3 (N.of_nat 32).

Lemma a64_copy_demo_nth_lt256 :
  forall i, (nth i a64_copy_demo_data 0%N < 256)%N.
Proof.
  intro i.
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  destruct i as [|i]; [vm_compute; reflexivity|].
  rewrite nth_overflow by (simpl; lia).
  vm_compute. reflexivity.
Qed.

Lemma a64_copy_demo_run :
  a64_halted (a64_run (5 * 4 + 2)%nat a64_copy_demo_state) = true /\
  a64_pc (a64_run (5 * 4 + 2)%nat a64_copy_demo_state) = 20%N /\
  a64_reg (a64_run (5 * 4 + 2)%nat a64_copy_demo_state) 5 = 0%N /\
  a64_reg (a64_run (5 * 4 + 2)%nat a64_copy_demo_state) 2 =
    N.of_nat 28%nat /\
  a64_reg (a64_run (5 * 4 + 2)%nat a64_copy_demo_state) 3 =
    N.of_nat 36%nat /\
  (forall j, (j < 4)%nat ->
    a64_mem (a64_run (5 * 4 + 2)%nat a64_copy_demo_state)
      (N.of_nat (32 + j)) = nth j a64_copy_demo_data 0%N) /\
  (forall a,
    (forall j, (j < 4)%nat -> a <> N.of_nat (32 + j)) ->
    a64_mem (a64_run (5 * 4 + 2)%nat a64_copy_demo_state) a =
      a64_mem a64_copy_demo_state a).
Proof.
  set (s := a64_copy_demo_state).
  assert (Hk32 : (4 < 2 ^ 32)%nat).
  { pose proof a64_two32_gt_256 as H256. lia. }
  assert (Hlen : (0 + 4 <= length a64_copy_demo_data)%nat).
  { change (0 + 4 <= 8)%nat. lia. }
  assert (Hbound : (24 + length a64_copy_demo_data + 0 + 4 < 2 ^ 64)%nat).
  { replace (length a64_copy_demo_data) with 8%nat by reflexivity.
    eapply Nat.lt_le_trans with (m := (2 ^ 6)%nat).
    - change (36 < 64)%nat. lia.
    - apply Nat.pow_le_mono_r; lia. }
  assert (Hsrc : forall j, (j < 4)%nat ->
    a64_mem s (N.of_nat (24 + 0 + j)) = nth (0 + j) a64_copy_demo_data 0%N).
  { intros j Hj.
    rewrite <- a64_copy_base_nth.
    unfold s, a64_copy_demo_state.
    replace (24 + 0 + j)%nat with (24 + j)%nat by lia.
    reflexivity. }
  assert (Hok : a64_copy_code_ok (a64_mem s)
    (a64_copy_base a64_copy_demo_data)).
  { unfold s, a64_copy_demo_state, a64_copy_code_ok.
    intros i Hi. reflexivity. }
  assert (Hpc : a64_pc s = 0%N) by reflexivity.
  assert (Hhalt : a64_halted s = false) by reflexivity.
  assert (Hreg5 : a64_reg s 5 = N.of_nat 4).
  { unfold s, a64_copy_demo_state.
    rewrite (a64_set_reg_other _ 3 _ 5) by discriminate.
    rewrite (a64_set_reg_other _ 2 _ 5) by discriminate.
    apply a64_set_reg_same. }
  assert (Hreg2 : a64_reg s 2 = N.of_nat (24 + 0)%nat).
  { unfold s, a64_copy_demo_state.
    rewrite (a64_set_reg_other _ 3 _ 2) by discriminate.
    change (a64_reg (a64_set_reg
      (a64_set_reg (a64_state_of_mem (a64_copy_base a64_copy_demo_data))
        5 (N.of_nat 4)) 2 (N.of_nat 24)) 2 = N.of_nat (24 + 0)%nat).
    rewrite a64_set_reg_same.
    reflexivity. }
  assert (Hreg3 : a64_reg s 3 =
    N.of_nat (24 + length a64_copy_demo_data + 0)%nat).
  { unfold s, a64_copy_demo_state.
    change (a64_reg (a64_set_reg
      (a64_set_reg
        (a64_set_reg (a64_state_of_mem (a64_copy_base a64_copy_demo_data))
          5 (N.of_nat 4)) 2 (N.of_nat 24)) 3 (N.of_nat 32)) 3 =
      N.of_nat (24 + length a64_copy_demo_data + 0)%nat).
    rewrite a64_set_reg_same.
    replace (length a64_copy_demo_data) with 8%nat by reflexivity.
    reflexivity. }
  destruct (a64_run_copy_program 4 0 0 a64_copy_demo_data s
    a64_copy_demo_data Hk32 Hlen Hbound
    a64_copy_demo_nth_lt256 Hsrc Hok Hpc Hhalt Hreg5 Hreg2 Hreg3)
    as [Hh [Hpcr [Hr5 [Hr2 [Hr3 [Hrange [Houtside Hokr]]]]]]].
  split.
  { exact Hh. }
  split.
  { exact Hpcr. }
  split.
  { exact Hr5. }
  split.
  { rewrite Hr2.
    replace (24 + 0 + 4)%nat with 28%nat by lia.
    reflexivity. }
  split.
  { rewrite Hr3.
    replace (24 + length a64_copy_demo_data + 0 + 4)%nat with 36%nat by
      (change (24 + 8 + 0 + 4 = 36)%nat; lia).
    reflexivity. }
  split.
  { intros j Hj.
    specialize (Hrange j Hj).
    replace (24 + length a64_copy_demo_data + 0 + j)%nat with
      (32 + j)%nat in Hrange by
      (change (24 + 8 + 0 + j = 32 + j)%nat; lia).
    replace (0 + j)%nat with j in Hrange by lia.
    exact Hrange. }
  { intros a Ha.
    apply Houtside.
    intros j Hj Heq.
    apply (Ha j Hj).
    replace (24 + length a64_copy_demo_data + 0 + j)%nat with
      (32 + j)%nat in Heq by
      (change (24 + 8 + 0 + j = 32 + j)%nat; lia).
    exact Heq. }
Qed.

Definition a64_ldr_x_imm_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldr_x 4 2 3%N)))
      2 0x100%N 0%N)
    0x118%N 0x1122334455667788%N.

Example a64_step_ldr_x_imm_smoke :
  a64_reg (a64_step a64_ldr_x_imm_state) 4 =
    0x1122334455667788%N /\
  a64_pc (a64_step a64_ldr_x_imm_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_str_x_imm_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_str_x 4 2 3%N)))
      2 0x100%N 0%N)
    4 0xDEADBEEFCAFEBABE%N.

Example a64_step_str_x_imm_smoke :
  a64_mem (a64_step a64_str_x_imm_state) 0x118%N =
    0xDEADBEEFCAFEBABE%N /\
  a64_mem (a64_step a64_str_x_imm_state) 0x10C%N = 0%N /\
  a64_pc (a64_step a64_str_x_imm_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_bcond_taken_state : A64State :=
  a64_set_flags
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_b_cond 0%N 2%N))) 0 0%N 0%N)
    true false.

Definition a64_bcond_not_taken_state : A64State :=
  a64_set_flags
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_b_cond 0%N 2%N))) 0 0%N 0%N)
    false false.

Definition a64_cbz_zero_state : A64State :=
  a64_state_with_reg_pc
    (a64_load_bytes (a64_encode (a64_cbz_w 1 2%N))) 1 0%N 0%N.

Definition a64_cbz_nonzero_state : A64State :=
  a64_state_with_reg_pc
    (a64_load_bytes (a64_encode (a64_cbz_w 1 2%N))) 1 5%N 0%N.

Definition a64_mov_x_state : A64State :=
  a64_state_with_reg_pc
    (a64_load_bytes (a64_encode (a64_mov_x_reg 2 19)))
    19 0xDEADBEEF%N 0%N.

Definition a64_add_lsl12_state : A64State :=
  a64_state_with_reg_pc
    (a64_load_bytes (a64_encode (a64_add_x_imm_lsl12 1 1 2%N)))
    1 0x1000%N 0%N.

Definition a64_ldr_w_idx_state : A64State :=
  a64_set_mem
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldr_w_idx 13 21 10)))
        21 0x2000%N 0%N)
      10 3%N)
    0x200C%N 0xDEADBEEF%N.

Definition a64_str_w_idx_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_str_w_idx 31 21 9)))
        21 0x2000%N 0%N)
      9 2%N)
    31 0x123456789ABCDEF0%N.

Definition a64_ldr_x_idx_state : A64State :=
  a64_set_mem
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldr_x_idx 1 19 3)))
        19 0x3000%N 0%N)
      3 3%N)
    0x3018%N 0x1122334455667788%N.

Definition a64_str_x_idx_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_str_x_idx 1 19 3)))
        19 0x3000%N 0%N)
      3 2%N)
    1 0xFEDCBA9876543210%N.

Example a64_step_ldr_w_idx_smoke :
  a64_reg (a64_step a64_ldr_w_idx_state) 13 = 0xDEADBEEF%N /\
  a64_pc (a64_step a64_ldr_w_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_str_w_idx_smoke :
  a64_mem (a64_step a64_str_w_idx_state) 0x2008%N = 0%N /\
  a64_pc (a64_step a64_str_w_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldr_x_idx_smoke :
  a64_reg (a64_step a64_ldr_x_idx_state) 1 = 0x1122334455667788%N /\
  a64_pc (a64_step a64_ldr_x_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_str_x_idx_smoke :
  a64_mem (a64_step a64_str_x_idx_state) 0x3010%N = 0xFEDCBA9876543210%N /\
  a64_pc (a64_step a64_str_x_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_ubfx_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ubfx false 14 11 0%N 5%N)))
      11 0x2A%N 0%N)
    14 0%N.

Definition a64_ubfx_x_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ubfx true 1 1 16%N 32%N)))
      1 0x1122334455667788%N 0%N)
    1 0x1122334455667788%N.

Example a64_step_ubfx_w_smoke :
  a64_reg (a64_step a64_ubfx_w_state) 14 = 10%N /\
  a64_pc (a64_step a64_ubfx_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ubfx_x_smoke :
  a64_reg (a64_step a64_ubfx_x_state) 1 = 0x33445566%N /\
  a64_pc (a64_step a64_ubfx_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_ubfx_lsb_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ubfx false 4 2 3%N 1%N)))
      0 0%N 0%N)
    2 0xA%N.

Example a64_step_ubfx_lsb_smoke :
  a64_reg (a64_step a64_ubfx_lsb_state) 4 = 1%N /\
  a64_pc (a64_step a64_ubfx_lsb_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_lsl_reg_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_shift_reg false a64_shift_lsl 2 13 14)))
        13 1%N 0%N)
      14 4%N)
    2 0%N.

Definition a64_lsr_reg_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_shift_reg false a64_shift_lsr 3 20 5)))
        20 0xFF00%N 0%N)
      5 4%N)
    3 0%N.

Definition a64_asr_x_reg_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_shift_reg true a64_shift_asr 2 13 14)))
        13 0x8000000000000000%N 0%N)
      14 60%N)
    2 0%N.

Definition a64_rev16_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_rev16 false 2 2)))
      2 0x12345678%N 0%N)
    2 0x12345678%N.

Definition a64_rev_x_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_rev true 1 1)))
      1 0x0123456789ABCDEF%N 0%N)
    1 0x0123456789ABCDEF%N.

Example a64_step_lsl_reg_smoke :
  a64_reg (a64_step a64_lsl_reg_state) 2 = 16%N /\
  a64_pc (a64_step a64_lsl_reg_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_lsr_reg_smoke :
  a64_reg (a64_step a64_lsr_reg_state) 3 = 0xFF0%N /\
  a64_pc (a64_step a64_lsr_reg_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_asr_x_reg_smoke :
  a64_reg (a64_step a64_asr_x_reg_state) 2 = 0xFFFFFFFFFFFFFFF8%N /\
  a64_pc (a64_step a64_asr_x_reg_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_rev16_smoke :
  a64_reg (a64_step a64_rev16_state) 2 = 0x34127856%N /\
  a64_pc (a64_step a64_rev16_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_rev_x_smoke :
  a64_reg (a64_step a64_rev_x_state) 1 = 0xEFCDAB8967452301%N /\
  a64_pc (a64_step a64_rev_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_madd_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_set_reg
        (a64_state_with_reg_pc
          (a64_load_bytes (a64_encode (a64_madd false 6 4 7 6)))
          4 3%N 0%N)
        7 5%N)
      6 10%N)
    6 10%N.

Definition a64_msub_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_set_reg
        (a64_state_with_reg_pc
          (a64_load_bytes (a64_encode (a64_msub false 5 5 7 6)))
          5 3%N 0%N)
        7 5%N)
      6 20%N)
    5 3%N.

Definition a64_udiv_w_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_udiv false 3 13 14)))
        13 100%N 0%N)
      14 7%N)
    3 0%N.

Definition a64_udiv_by_zero_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_udiv true 5 16 6)))
        16 1000%N 0%N)
      6 0%N)
    5 0%N.

Example a64_step_madd_smoke :
  a64_reg (a64_step a64_madd_state) 6 = 25%N /\
  a64_pc (a64_step a64_madd_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_msub_smoke :
  a64_reg (a64_step a64_msub_state) 5 = 5%N /\
  a64_pc (a64_step a64_msub_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_udiv_w_smoke :
  a64_reg (a64_step a64_udiv_w_state) 3 = 14%N /\
  a64_pc (a64_step a64_udiv_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_udiv_by_zero_smoke :
  a64_reg (a64_step a64_udiv_by_zero_state) 5 = 0%N /\
  a64_pc (a64_step a64_udiv_by_zero_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_sbfx_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_sbfx false 14 11 0%N 16%N)))
      11 0x8001%N 0%N)
    14 0%N.

Definition a64_sbfx_x_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_sbfx true 13 13 0%N 32%N)))
      13 0x80000001%N 0%N)
    13 0x80000001%N.

Definition a64_sbfx_lsb_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_sbfx false 2 3 4%N 8%N)))
      3 0xF80%N 0%N)
    2 0%N.

Example a64_step_sbfx_w_smoke :
  a64_reg (a64_step a64_sbfx_w_state) 14 = 0xFFFF8001%N /\
  a64_pc (a64_step a64_sbfx_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_sbfx_x_smoke :
  a64_reg (a64_step a64_sbfx_x_state) 13 = 0xFFFFFFFF80000001%N /\
  a64_pc (a64_step a64_sbfx_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_sbfx_lsb_smoke :
  a64_reg (a64_step a64_sbfx_lsb_state) 2 = 0xFFFFFFF8%N /\
  a64_pc (a64_step a64_sbfx_lsb_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_ldrb_w_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldrb_w 3 4 5%N)))
      4 0x1000%N 0%N)
    0x1005%N 0xAB%N.

Definition a64_strb_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_strb_w 3 4 5%N)))
      4 0x2000%N 0%N)
    3 0x1234%N.

Definition a64_ldrh_w_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldrh_w 2 4 3%N)))
      4 0x3000%N 0%N)
    0x3006%N 0xBEEF%N.

Definition a64_strh_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_strh_w 14 24 3%N)))
      24 0x6000%N 0%N)
    14 0x12345678%N.

Definition a64_ldrh_w_idx_state : A64State :=
  a64_set_mem
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldrh_w_idx 2 27 13)))
        27 0x5000%N 0%N)
      13 7%N)
    0x500E%N 0xCAFE%N.

Definition a64_strh_w_idx_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_strh_w_idx 14 27 13)))
        27 0x4000%N 0%N)
      13 5%N)
    14 0x12345678%N.

Example a64_step_ldrb_w_smoke :
  a64_reg (a64_step a64_ldrb_w_state) 3 = 0xAB%N /\
  a64_pc (a64_step a64_ldrb_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_strb_w_smoke :
  a64_mem (a64_step a64_strb_w_state) 0x2005%N = 0x34%N /\
  a64_pc (a64_step a64_strb_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldrh_w_smoke :
  a64_reg (a64_step a64_ldrh_w_state) 2 = 0xBEEF%N /\
  a64_pc (a64_step a64_ldrh_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_strh_w_smoke :
  a64_mem (a64_step a64_strh_w_state) 0x6006%N = 0x5678%N /\
  a64_pc (a64_step a64_strh_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldrh_w_idx_smoke :
  a64_reg (a64_step a64_ldrh_w_idx_state) 2 = 0xCAFE%N /\
  a64_pc (a64_step a64_ldrh_w_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_strh_w_idx_smoke :
  a64_mem (a64_step a64_strh_w_idx_state) 0x400A%N = 0x5678%N /\
  a64_pc (a64_step a64_strh_w_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_adds_w_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_adds_reg false false 2 13 14)))
        13 5%N 0%N)
      14 7%N)
    2 0%N.

Definition a64_subs_w_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_adds_reg false true 2 13 14)))
        13 5%N 0%N)
      14 7%N)
    2 0%N.

Definition a64_cmp_w_reg_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_adds_reg false true 31 2 14)))
        2 5%N 0%N)
      14 5%N)
    31 0%N.

Example a64_step_adds_w_smoke :
  a64_reg (a64_step a64_adds_w_state) 2 = 12%N /\
  a64_zf (a64_step a64_adds_w_state) = false /\
  a64_cf (a64_step a64_adds_w_state) = false /\
  a64_pc (a64_step a64_adds_w_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_subs_w_smoke :
  a64_reg (a64_step a64_subs_w_state) 2 = 0xFFFFFFFE%N /\
  a64_zf (a64_step a64_subs_w_state) = false /\
  a64_cf (a64_step a64_subs_w_state) = false /\
  a64_pc (a64_step a64_subs_w_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_cmp_w_reg_smoke :
  a64_reg (a64_step a64_cmp_w_reg_state) 2 = 5%N /\
  a64_zf (a64_step a64_cmp_w_reg_state) = true /\
  a64_cf (a64_step a64_cmp_w_reg_state) = true /\
  a64_pc (a64_step a64_cmp_w_reg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_lsl_imm_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode
        (a64_shift_imm false a64_shift_lsl 4 4 3%N)))
      4 0x20000001%N 0%N)
    4 0x20000001%N.

Definition a64_lsr_imm_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode
        (a64_shift_imm false a64_shift_lsr 3 3 1%N)))
      3 0xFFFFFFFF%N 0%N)
    3 0xFFFFFFFF%N.

Definition a64_lsr_imm_x_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode
        (a64_shift_imm true a64_shift_lsr 2 2 32%N)))
      2 0x1122334455667788%N 0%N)
    2 0x1122334455667788%N.

Definition a64_asr_imm_x_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode
        (a64_shift_imm true a64_shift_asr 2 2 32%N)))
      2 0x8000000011223344%N 0%N)
    2 0x8000000011223344%N.

Example a64_step_lsl_imm_w_smoke :
  a64_reg (a64_step a64_lsl_imm_w_state) 4 = 8%N /\
  a64_pc (a64_step a64_lsl_imm_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_lsr_imm_w_smoke :
  a64_reg (a64_step a64_lsr_imm_w_state) 3 = 0x7FFFFFFF%N /\
  a64_pc (a64_step a64_lsr_imm_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_lsr_imm_x_smoke :
  a64_reg (a64_step a64_lsr_imm_x_state) 2 = 0x11223344%N /\
  a64_pc (a64_step a64_lsr_imm_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_asr_imm_x_smoke :
  a64_reg (a64_step a64_asr_imm_x_state) 2 = 0xFFFFFFFF80000000%N /\
  a64_pc (a64_step a64_asr_imm_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_ldr_x_post_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldr_x_post 4 1 8%N)))
      1 0x7000%N 0%N)
    0x7000%N 0x1122334455667788%N.

Definition a64_str_x_post_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_str_x_post 4 2 8%N)))
      2 0x7100%N 0%N)
    4 0xDEADBEEFCAFEBABE%N.

Definition a64_ldr_w_post_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldr_w_post 3 4 4%N)))
      4 0x7200%N 0%N)
    0x7200%N 0x123456789ABCDEF0%N.

Definition a64_str_w_post_neg_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_str_w_post 3 4 0x1FC%N)))
      4 0x7300%N 0%N)
    3 0x89ABCDEF%N.

Example a64_step_ldr_x_post_smoke :
  a64_reg (a64_step a64_ldr_x_post_state) 4 = 0x1122334455667788%N /\
  a64_reg (a64_step a64_ldr_x_post_state) 1 = 0x7008%N /\
  a64_pc (a64_step a64_ldr_x_post_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_str_x_post_smoke :
  a64_mem (a64_step a64_str_x_post_state) 0x7100%N =
    0xDEADBEEFCAFEBABE%N /\
  a64_reg (a64_step a64_str_x_post_state) 2 = 0x7108%N /\
  a64_pc (a64_step a64_str_x_post_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_ldr_w_post_smoke :
  a64_reg (a64_step a64_ldr_w_post_state) 3 = 0x9ABCDEF0%N /\
  a64_reg (a64_step a64_ldr_w_post_state) 4 = 0x7204%N /\
  a64_pc (a64_step a64_ldr_w_post_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_str_w_post_neg_smoke :
  a64_mem (a64_step a64_str_w_post_neg_state) 0x7300%N = 0x89ABCDEF%N /\
  a64_reg (a64_step a64_str_w_post_neg_state) 4 = 0x72FC%N /\
  a64_pc (a64_step a64_str_w_post_neg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_orr_shift_x_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_logic_shift true a64_op_orr false 7 7 13
            a64_shift_lsl 16%N)))
        7 1%N 0%N)
      13 0xCAFE%N)
    7 1%N.

Definition a64_bic_w_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_logic_shift false a64_op_and true 1 1 5
            a64_shift_lsl 0%N)))
        1 0xFFFFFFFF%N 0%N)
      5 0xFFFF%N)
    1 0xFFFFFFFF%N.

Definition a64_mvn_w_state : A64State :=
  a64_state_with_reg_pc
    (a64_load_bytes (a64_encode
      (a64_logic_shift false a64_op_orr true 2 31 31
        a64_shift_lsl 0%N)))
    0 0%N 0%N.

Example a64_step_orr_shift_x_smoke :
  a64_reg (a64_step a64_orr_shift_x_state) 7 = 0xCAFE0001%N /\
  a64_pc (a64_step a64_orr_shift_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_bic_w_smoke :
  a64_reg (a64_step a64_bic_w_state) 1 = 0xFFFF0000%N /\
  a64_pc (a64_step a64_bic_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_mvn_w_smoke :
  a64_reg (a64_step a64_mvn_w_state) 2 = 0xFFFFFFFF%N /\
  a64_pc (a64_step a64_mvn_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_strb_uart_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_strb_w 13 24 0%N)))
      24 0x09000000%N 0%N)
    13 0x4E%N.

Example a64_step_strb_uart_smoke :
  a64_out (a64_step a64_strb_uart_state) = [0x4E%N] /\
  a64_mem (a64_step a64_strb_uart_state) 0x09000000%N = 0x4E%N /\
  a64_pc (a64_step a64_strb_uart_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_mvn_w_sp_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode
        (a64_logic_shift false a64_op_orr true 2 31 31
          a64_shift_lsl 0%N)))
      0 0%N 0%N)
    31 0x12345678%N.

Example a64_step_mvn_w_sp_smoke :
  a64_reg (a64_step a64_mvn_w_sp_state) 2 = 0xFFFFFFFF%N /\
  a64_reg (a64_step a64_mvn_w_sp_state) 31 = 0x12345678%N /\
  a64_pc (a64_step a64_mvn_w_sp_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_cset_eq_sp_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_cset false 3 0%N)))
        0 0%N 0%N)
      31 0x12345678%N)
    true false.

Example a64_step_cset_eq_sp_smoke :
  a64_reg (a64_step a64_cset_eq_sp_state) 3 = 1%N /\
  a64_reg (a64_step a64_cset_eq_sp_state) 31 = 0x12345678%N /\
  a64_pc (a64_step a64_cset_eq_sp_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_cset_eq_true_state : A64State :=
  a64_set_flags
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_cset false 3 0%N)))
      0 0%N 0%N)
    true false.

Definition a64_cset_eq_false_state : A64State :=
  a64_set_flags
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_cset false 3 0%N)))
      0 0%N 0%N)
    false false.

Definition a64_csel_true_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_set_reg
        (a64_state_with_reg_pc
          (a64_load_bytes (a64_encode
            (a64_csel false false 2 5 6 0%N)))
          0 0%N 0%N)
        5 0x11111111%N)
      6 0x22222222%N)
    true false.

Definition a64_csel_false_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_set_reg
        (a64_state_with_reg_pc
          (a64_load_bytes (a64_encode
            (a64_csel false false 2 5 6 0%N)))
          0 0%N 0%N)
        5 0x11111111%N)
      6 0x22222222%N)
    false false.

Example a64_step_cset_eq_true_smoke :
  a64_reg (a64_step a64_cset_eq_true_state) 3 = 1%N /\
  a64_pc (a64_step a64_cset_eq_true_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_cset_eq_false_smoke :
  a64_reg (a64_step a64_cset_eq_false_state) 3 = 0%N /\
  a64_pc (a64_step a64_cset_eq_false_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_csel_true_smoke :
  a64_reg (a64_step a64_csel_true_state) 2 = 0x11111111%N /\
  a64_pc (a64_step a64_csel_true_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_csel_false_smoke :
  a64_reg (a64_step a64_csel_false_state) 2 = 0x22222222%N /\
  a64_pc (a64_step a64_csel_false_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_add_shift_x_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_add_shift true false 13 26 8 a64_shift_lsl 2%N)))
        26 0x1000%N 0%N)
      8 3%N)
    13 0%N.

Definition a64_add_shift_w_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_add_shift false false 6 6 5 a64_shift_lsl 15%N)))
        6 0x1234%N 0%N)
      5 2%N)
    6 0x1234%N.

Definition a64_sub_shift_w_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_add_shift false true 2 5 4 a64_shift_lsl 1%N)))
        5 10%N 0%N)
      4 3%N)
    2 0%N.

Example a64_step_add_shift_x_smoke :
  a64_reg (a64_step a64_add_shift_x_state) 13 = 0x100C%N /\
  a64_pc (a64_step a64_add_shift_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_add_shift_w_smoke :
  a64_reg (a64_step a64_add_shift_w_state) 6 = 0x11234%N /\
  a64_pc (a64_step a64_add_shift_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_sub_shift_w_smoke :
  a64_reg (a64_step a64_sub_shift_w_state) 2 = 4%N /\
  a64_pc (a64_step a64_sub_shift_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_mrs_cntvct_state : A64State :=
  a64_set_counters
    (a64_state_of_mem (a64_load_bytes (a64_encode (a64_mrs_cntvct 13))))
    0x1800000%N 0x1122334455667788%N.

Example a64_step_mrs_cntvct_smoke :
  a64_reg (a64_step a64_mrs_cntvct_state) 13 = 0x1122334455667788%N /\
  a64_pc (a64_step a64_mrs_cntvct_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_mrs_cntfrq_state : A64State :=
  a64_set_counters
    (a64_state_of_mem (a64_load_bytes (a64_encode (a64_mrs_cntfrq 14))))
    0x1800000%N 0xABCDEF%N.

Example a64_step_mrs_cntfrq_smoke :
  a64_reg (a64_step a64_mrs_cntfrq_state) 14 = 0x1800000%N /\
  a64_pc (a64_step a64_mrs_cntfrq_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_wfi_state : A64State :=
  a64_state_of_mem (a64_load_bytes (a64_encode a64_wfi)).

Example a64_step_wfi_smoke :
  a64_halted (a64_step a64_wfi_state) = true /\
  a64_pc (a64_step a64_wfi_state) = 0%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_run_after_halted_smoke :
  a64_halted (a64_run 5%nat (a64_step a64_wfi_state)) = true /\
  a64_pc (a64_run 5%nat (a64_step a64_wfi_state)) = 0%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_sdiv_w_neg_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_sdiv false 2 13 14)))
        13 0xFFFFFF9C%N 0%N)
      14 7%N)
    2 0%N.

Definition a64_sdiv_w_div0_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_sdiv false 2 13 14)))
        13 100%N 0%N)
      14 0%N)
    2 0%N.

Definition a64_sdiv_x_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_sdiv true 13 13 14)))
        13 0xFFFFFFFFFFFFFF9C%N 0%N)
      14 0xFFFFFFFFFFFFFFF9%N)
    13 0xFFFFFFFFFFFFFF9C%N.

Definition a64_sdiv_w_overflow_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_sdiv false 2 13 14)))
        13 0x80000000%N 0%N)
      14 0xFFFFFFFF%N)
    2 0%N.

Example a64_step_sdiv_w_neg_smoke :
  a64_reg (a64_step a64_sdiv_w_neg_state) 2 = 0xFFFFFFF2%N /\
  a64_pc (a64_step a64_sdiv_w_neg_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_sdiv_w_div0_smoke :
  a64_reg (a64_step a64_sdiv_w_div0_state) 2 = 0%N /\
  a64_pc (a64_step a64_sdiv_w_div0_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_sdiv_x_smoke :
  a64_reg (a64_step a64_sdiv_x_state) 13 = 14%N /\
  a64_pc (a64_step a64_sdiv_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_sdiv_w_overflow_smoke :
  a64_reg (a64_step a64_sdiv_w_overflow_state) 2 = 0x80000000%N /\
  a64_pc (a64_step a64_sdiv_w_overflow_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_cmp_neg_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_subs_w_imm 31 2 3%N)))
      2 2%N 0%N)
    31 0%N.

Definition a64_cmp_overflow_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_subs_w_imm 31 2 3%N)))
      2 0x80000000%N 0%N)
    31 0%N.

Example a64_step_cmp_neg_nzcv_smoke :
  a64_zf (a64_step a64_cmp_neg_state) = false /\
  a64_cf (a64_step a64_cmp_neg_state) = false /\
  a64_nf (a64_step a64_cmp_neg_state) = true /\
  a64_vf (a64_step a64_cmp_neg_state) = false /\
  a64_reg (a64_step a64_cmp_neg_state) 2 = 2%N /\
  a64_pc (a64_step a64_cmp_neg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_cmp_overflow_nzcv_smoke :
  a64_zf (a64_step a64_cmp_overflow_state) = false /\
  a64_cf (a64_step a64_cmp_overflow_state) = true /\
  a64_nf (a64_step a64_cmp_overflow_state) = false /\
  a64_vf (a64_step a64_cmp_overflow_state) = true /\
  a64_pc (a64_step a64_cmp_overflow_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_bcond_lt_state : A64State :=
  a64_set_nzcv
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_b_cond 11%N 2%N)))
      0 0%N 0%N)
    false false true false.

Definition a64_bcond_ge_state : A64State :=
  a64_set_nzcv
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_b_cond 10%N 2%N)))
      0 0%N 0%N)
    false false true false.

Example a64_step_bcond_lt_smoke :
  a64_pc (a64_step a64_bcond_lt_state) = 8%N.
Proof. vm_compute. reflexivity. Qed.

Example a64_step_bcond_ge_not_taken_smoke :
  a64_pc (a64_step a64_bcond_ge_state) = 4%N.
Proof. vm_compute. reflexivity. Qed.

Definition a64_ror_w_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ror_reg false 2 13 14)))
        13 0x80000001%N 0%N)
      14 4%N)
    2 0%N.

Example a64_step_ror_w_smoke :
  a64_reg (a64_step a64_ror_w_state) 2 = 0x18000000%N /\
  a64_pc (a64_step a64_ror_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_ldrb_w_idx_state : A64State :=
  a64_set_mem
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldrb_w_idx 3 4 5)))
        4 0x8000%N 0%N)
      5 5%N)
    0x8005%N 0xAB%N.

Definition a64_strb_w_idx_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_strb_w_idx 13 24 6)))
        24 0x8100%N 0%N)
      6 3%N)
    13 0x1234%N.

Example a64_step_ldrb_w_idx_smoke :
  a64_reg (a64_step a64_ldrb_w_idx_state) 3 = 0xAB%N /\
  a64_pc (a64_step a64_ldrb_w_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_strb_w_idx_smoke :
  a64_mem (a64_step a64_strb_w_idx_state) 0x8103%N = 0x34%N /\
  a64_pc (a64_step a64_strb_w_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_adds_shift_x_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_adds_shift true false 2 13 14 a64_shift_lsl 4%N)))
        13 1%N 0%N)
      14 2%N)
    2 0%N.

Definition a64_subs_shift_w_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_adds_shift false true 3 4 5 a64_shift_lsl 2%N)))
        4 10%N 0%N)
      5 3%N)
    3 0%N.

Definition a64_cmp_shift_w_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_adds_shift false true 31 2 3 a64_shift_lsl 1%N)))
        2 5%N 0%N)
      3 2%N)
    31 0%N.

Example a64_step_adds_shift_x_smoke :
  a64_reg (a64_step a64_adds_shift_x_state) 2 = 33%N /\
  a64_zf (a64_step a64_adds_shift_x_state) = false /\
  a64_cf (a64_step a64_adds_shift_x_state) = false /\
  a64_pc (a64_step a64_adds_shift_x_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_subs_shift_w_smoke :
  a64_reg (a64_step a64_subs_shift_w_state) 3 = 0xFFFFFFFE%N /\
  a64_zf (a64_step a64_subs_shift_w_state) = false /\
  a64_cf (a64_step a64_subs_shift_w_state) = false /\
  a64_nf (a64_step a64_subs_shift_w_state) = true /\
  a64_pc (a64_step a64_subs_shift_w_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_cmp_shift_w_smoke :
  a64_reg (a64_step a64_cmp_shift_w_state) 2 = 5%N /\
  a64_zf (a64_step a64_cmp_shift_w_state) = false /\
  a64_cf (a64_step a64_cmp_shift_w_state) = true /\
  a64_pc (a64_step a64_cmp_shift_w_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_ldrsb_w_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldrsb_w 2 3 5%N)))
      3 0x7000%N 0%N)
    0x7005%N 0x80%N.

Definition a64_ldrsb_x_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldrsb_x 1 4 1%N)))
      4 0x7100%N 0%N)
    0x7101%N 0x80%N.

Definition a64_ldrsh_w_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldrsh_w 5 6 4%N)))
      6 0x7200%N 0%N)
    0x7208%N 0x8001%N.

Definition a64_ldrsh_x_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldrsh_x 4 5 3%N)))
      5 0x7300%N 0%N)
    0x7306%N 0x8001%N.

Definition a64_ldrsw_x_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldrsw_x 6 7 2%N)))
      7 0x7400%N 0%N)
    0x7408%N 0x80000001%N.

Example a64_step_ldrsb_w_smoke :
  a64_reg (a64_step a64_ldrsb_w_state) 2 = 0xFFFFFF80%N /\
  a64_pc (a64_step a64_ldrsb_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldrsb_x_smoke :
  a64_reg (a64_step a64_ldrsb_x_state) 1 = 0xFFFFFFFFFFFFFF80%N /\
  a64_pc (a64_step a64_ldrsb_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldrsh_w_smoke :
  a64_reg (a64_step a64_ldrsh_w_state) 5 = 0xFFFF8001%N /\
  a64_pc (a64_step a64_ldrsh_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldrsh_x_smoke :
  a64_reg (a64_step a64_ldrsh_x_state) 4 = 0xFFFFFFFFFFFF8001%N /\
  a64_pc (a64_step a64_ldrsh_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldrsw_x_smoke :
  a64_reg (a64_step a64_ldrsw_x_state) 6 = 0xFFFFFFFF80000001%N /\
  a64_pc (a64_step a64_ldrsw_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_strb_w_post_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_strb_w_post 13 24 1%N)))
      24 0x9000%N 0%N)
    13 0x1234%N.

Definition a64_ldrh_w_post_neg_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldrh_w_post 2 3 0x1FE%N)))
      3 0x9100%N 0%N)
    0x9100%N 0xCAFE%N.

Definition a64_strh_w_post_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_strh_w_post 5 6 4%N)))
      6 0x9200%N 0%N)
    5 0x12345678%N.

Example a64_step_strb_w_post_smoke :
  a64_mem (a64_step a64_strb_w_post_state) 0x9000%N = 0x34%N /\
  a64_reg (a64_step a64_strb_w_post_state) 24 = 0x9001%N /\
  a64_pc (a64_step a64_strb_w_post_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_ldrh_w_post_neg_smoke :
  a64_reg (a64_step a64_ldrh_w_post_neg_state) 2 = 0xCAFE%N /\
  a64_reg (a64_step a64_ldrh_w_post_neg_state) 3 = 0x90FE%N /\
  a64_pc (a64_step a64_ldrh_w_post_neg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_strh_w_post_smoke :
  a64_mem (a64_step a64_strh_w_post_state) 0x9200%N = 0x5678%N /\
  a64_reg (a64_step a64_strh_w_post_state) 6 = 0x9204%N /\
  a64_pc (a64_step a64_strh_w_post_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_ldrsb_w_idx_state : A64State :=
  a64_set_mem
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldrsb_w_idx 2 3 4)))
        3 0x7000%N 0%N)
      4 5%N)
    0x7005%N 0x80%N.

Definition a64_ldrsb_x_idx_state : A64State :=
  a64_set_mem
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldrsb_x_idx 1 4 5)))
        4 0x7100%N 0%N)
      5 2%N)
    0x7102%N 0x80%N.

Definition a64_ldrsh_w_idx_state : A64State :=
  a64_set_mem
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldrsh_w_idx 5 6 7)))
        6 0x7200%N 0%N)
      7 3%N)
    0x7206%N 0x8001%N.

Definition a64_ldrsh_x_idx_state : A64State :=
  a64_set_mem
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldrsh_x_idx 4 5 6)))
        5 0x7300%N 0%N)
      6 4%N)
    0x7308%N 0x8001%N.

Definition a64_ldrsw_x_idx_state : A64State :=
  a64_set_mem
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldrsw_x_idx 6 7 8)))
        7 0x7400%N 0%N)
      8 2%N)
    0x7408%N 0x80000001%N.

Example a64_step_ldrsb_w_idx_smoke :
  a64_reg (a64_step a64_ldrsb_w_idx_state) 2 = 0xFFFFFF80%N /\
  a64_pc (a64_step a64_ldrsb_w_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldrsb_x_idx_smoke :
  a64_reg (a64_step a64_ldrsb_x_idx_state) 1 = 0xFFFFFFFFFFFFFF80%N /\
  a64_pc (a64_step a64_ldrsb_x_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldrsh_w_idx_smoke :
  a64_reg (a64_step a64_ldrsh_w_idx_state) 5 = 0xFFFF8001%N /\
  a64_pc (a64_step a64_ldrsh_w_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldrsh_x_idx_smoke :
  a64_reg (a64_step a64_ldrsh_x_idx_state) 4 = 0xFFFFFFFFFFFF8001%N /\
  a64_pc (a64_step a64_ldrsh_x_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_ldrsw_x_idx_smoke :
  a64_reg (a64_step a64_ldrsw_x_idx_state) 6 = 0xFFFFFFFF80000001%N /\
  a64_pc (a64_step a64_ldrsw_x_idx_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_csinv_false_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_set_reg
        (a64_state_with_reg_pc
          (a64_load_bytes (a64_encode
            (a64_csinv false 2 5 6 0%N)))
          0 0%N 0%N)
        5 0x11111111%N)
      6 0x0000FFFF%N)
    false false.

Definition a64_csneg_false_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_set_reg
        (a64_state_with_reg_pc
          (a64_load_bytes (a64_encode
            (a64_csneg true 9 10 11 0%N)))
          0 0%N 0%N)
        10 0x1234%N)
      11 3%N)
    false false.

Example a64_step_csinv_false_smoke :
  a64_reg (a64_step a64_csinv_false_state) 2 = 0xFFFF0000%N /\
  a64_pc (a64_step a64_csinv_false_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_csneg_false_smoke :
  a64_reg (a64_step a64_csneg_false_state) 9 = 0xFFFFFFFFFFFFFFFD%N /\
  a64_pc (a64_step a64_csneg_false_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_ldr_x_pre_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldr_x_pre 4 1 8%N)))
      1 0x7000%N 0%N)
    0x7008%N 0x1122334455667788%N.

Definition a64_str_w_pre_neg_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_str_w_pre 3 4 0x1FC%N)))
      4 0x7100%N 0%N)
    3 0x89ABCDEF%N.

Definition a64_ldrb_w_pre_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldrb_w_pre 5 6 3%N)))
      6 0x7200%N 0%N)
    0x7203%N 0xAB%N.

Definition a64_strh_w_pre_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_strh_w_pre 7 8 2%N)))
      8 0x7300%N 0%N)
    7 0x12345678%N.

Example a64_step_ldr_x_pre_smoke :
  a64_reg (a64_step a64_ldr_x_pre_state) 4 = 0x1122334455667788%N /\
  a64_reg (a64_step a64_ldr_x_pre_state) 1 = 0x7008%N /\
  a64_pc (a64_step a64_ldr_x_pre_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_str_w_pre_neg_smoke :
  a64_mem (a64_step a64_str_w_pre_neg_state) 0x70FC%N = 0x89ABCDEF%N /\
  a64_reg (a64_step a64_str_w_pre_neg_state) 4 = 0x70FC%N /\
  a64_pc (a64_step a64_str_w_pre_neg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_ldrb_w_pre_smoke :
  a64_reg (a64_step a64_ldrb_w_pre_state) 5 = 0xAB%N /\
  a64_reg (a64_step a64_ldrb_w_pre_state) 6 = 0x7203%N /\
  a64_pc (a64_step a64_ldrb_w_pre_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_strh_w_pre_smoke :
  a64_mem (a64_step a64_strh_w_pre_state) 0x7302%N = 0x5678%N /\
  a64_reg (a64_step a64_strh_w_pre_state) 8 = 0x7302%N /\
  a64_pc (a64_step a64_strh_w_pre_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_ldur_x_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldur_x 4 1 8%N)))
      1 0x7000%N 0%N)
    0x7008%N 0x1122334455667788%N.

Definition a64_stur_w_neg_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_stur_w 3 4 0x1FC%N)))
      4 0x7100%N 0%N)
    3 0x89ABCDEF%N.

Definition a64_ldurb_w_state : A64State :=
  a64_set_mem
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_ldurb_w 5 6 3%N)))
      6 0x7200%N 0%N)
    0x7203%N 0xAB%N.

Definition a64_sturh_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_sturh_w 7 8 2%N)))
      8 0x7300%N 0%N)
    7 0x12345678%N.

Example a64_step_ldur_x_smoke :
  a64_reg (a64_step a64_ldur_x_state) 4 = 0x1122334455667788%N /\
  a64_reg (a64_step a64_ldur_x_state) 1 = 0x7000%N /\
  a64_pc (a64_step a64_ldur_x_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_stur_w_neg_smoke :
  a64_mem (a64_step a64_stur_w_neg_state) 0x70FC%N = 0x89ABCDEF%N /\
  a64_reg (a64_step a64_stur_w_neg_state) 4 = 0x7100%N /\
  a64_pc (a64_step a64_stur_w_neg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_ldurb_w_smoke :
  a64_reg (a64_step a64_ldurb_w_state) 5 = 0xAB%N /\
  a64_reg (a64_step a64_ldurb_w_state) 6 = 0x7200%N /\
  a64_pc (a64_step a64_ldurb_w_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_sturh_w_smoke :
  a64_mem (a64_step a64_sturh_w_state) 0x7302%N = 0x5678%N /\
  a64_reg (a64_step a64_sturh_w_state) 8 = 0x7300%N /\
  a64_pc (a64_step a64_sturh_w_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_tst_reg_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_tst_reg false 2 3)))
        2 5%N 0%N)
      3 3%N)
    2 5%N.

Definition a64_tst_shift_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode
          (a64_tst_shift false 2 3 a64_shift_lsl 1%N)))
        2 8%N 0%N)
      3 4%N)
    2 8%N.

Example a64_step_tst_reg_smoke :
  a64_reg (a64_step a64_tst_reg_state) 31 = 0%N /\
  a64_zf (a64_step a64_tst_reg_state) = false /\
  a64_cf (a64_step a64_tst_reg_state) = false /\
  a64_nf (a64_step a64_tst_reg_state) = false /\
  a64_vf (a64_step a64_tst_reg_state) = false /\
  a64_pc (a64_step a64_tst_reg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_tst_shift_smoke :
  a64_reg (a64_step a64_tst_shift_state) 31 = 0%N /\
  a64_zf (a64_step a64_tst_shift_state) = false /\
  a64_cf (a64_step a64_tst_shift_state) = false /\
  a64_nf (a64_step a64_tst_shift_state) = false /\
  a64_vf (a64_step a64_tst_shift_state) = false /\
  a64_pc (a64_step a64_tst_shift_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_cmn_reg_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_cmn_reg false 2 3)))
        2 2%N 0%N)
      3 3%N)
    2 2%N.

Definition a64_negs_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_negs false 2 3)))
      3 1%N 0%N)
    2 0%N.

Definition a64_csetm_eq_true_state : A64State :=
  a64_set_flags
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_csetm false 3 0%N)))
      0 0%N 0%N)
    true false.

Example a64_step_cmn_reg_smoke :
  a64_reg (a64_step a64_cmn_reg_state) 31 = 0%N /\
  a64_zf (a64_step a64_cmn_reg_state) = false /\
  a64_cf (a64_step a64_cmn_reg_state) = false /\
  a64_nf (a64_step a64_cmn_reg_state) = false /\
  a64_vf (a64_step a64_cmn_reg_state) = false /\
  a64_pc (a64_step a64_cmn_reg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_negs_w_smoke :
  a64_reg (a64_step a64_negs_w_state) 2 = 0xFFFFFFFF%N /\
  a64_reg (a64_step a64_negs_w_state) 31 = 0%N /\
  a64_zf (a64_step a64_negs_w_state) = false /\
  a64_cf (a64_step a64_negs_w_state) = false /\
  a64_nf (a64_step a64_negs_w_state) = true /\
  a64_pc (a64_step a64_negs_w_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_csetm_eq_true_smoke :
  a64_reg (a64_step a64_csetm_eq_true_state) 3 = 0xFFFFFFFF%N /\
  a64_pc (a64_step a64_csetm_eq_true_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_adc_w_carry_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_set_reg
        (a64_state_with_reg_pc
          (a64_load_bytes (a64_encode
            (a64_adc false false true 2 13 14)))
          0 0%N 0%N)
        13 0xFFFFFFFF%N)
      14 0%N)
    false true.

Definition a64_adcs_x_overflow_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_set_reg
        (a64_state_with_reg_pc
          (a64_load_bytes (a64_encode
            (a64_adc true false true 3 4 5)))
          0 0%N 0%N)
        4 0x7FFFFFFFFFFFFFFF%N)
      5 0%N)
    false true.

Definition a64_sbc_w_borrow_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_set_reg
        (a64_state_with_reg_pc
          (a64_load_bytes (a64_encode
            (a64_adc false true true 6 7 8)))
          0 0%N 0%N)
        7 0%N)
      8 0%N)
    false false.

Example a64_step_adc_w_carry_smoke :
  a64_reg (a64_step a64_adc_w_carry_state) 2 = 0%N /\
  a64_zf (a64_step a64_adc_w_carry_state) = true /\
  a64_cf (a64_step a64_adc_w_carry_state) = true /\
  a64_pc (a64_step a64_adc_w_carry_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_adcs_x_overflow_smoke :
  a64_reg (a64_step a64_adcs_x_overflow_state) 3 = 0x8000000000000000%N /\
  a64_zf (a64_step a64_adcs_x_overflow_state) = false /\
  a64_cf (a64_step a64_adcs_x_overflow_state) = false /\
  a64_nf (a64_step a64_adcs_x_overflow_state) = true /\
  a64_vf (a64_step a64_adcs_x_overflow_state) = true /\
  a64_pc (a64_step a64_adcs_x_overflow_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_sbc_w_borrow_smoke :
  a64_reg (a64_step a64_sbc_w_borrow_state) 6 = 0xFFFFFFFF%N /\
  a64_zf (a64_step a64_sbc_w_borrow_state) = false /\
  a64_cf (a64_step a64_sbc_w_borrow_state) = false /\
  a64_nf (a64_step a64_sbc_w_borrow_state) = true /\
  a64_pc (a64_step a64_sbc_w_borrow_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_cinc_w_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_cinc false 2 3 0%N)))
        3 5%N 0%N)
      2 0%N)
    true false.

Definition a64_cinv_w_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_cinv false 4 5 0%N)))
        5 0xFFFF%N 0%N)
      4 0%N)
    true false.

Definition a64_cneg_x_state : A64State :=
  a64_set_flags
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_cneg true 6 7 0%N)))
        7 5%N 0%N)
      6 0%N)
    true false.

Example a64_step_cinc_w_smoke :
  a64_reg (a64_step a64_cinc_w_state) 2 = 6%N /\
  a64_pc (a64_step a64_cinc_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_cinv_w_smoke :
  a64_reg (a64_step a64_cinv_w_state) 4 = 0xFFFF0000%N /\
  a64_pc (a64_step a64_cinv_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_cneg_x_smoke :
  a64_reg (a64_step a64_cneg_x_state) 6 = 0xFFFFFFFFFFFFFFFB%N /\
  a64_pc (a64_step a64_cneg_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_stp_x_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_stp_x 29 30 31 2%N)))
        31 0x7000%N 0%N)
      29 0x1122334455667788%N)
    30 0x99AABBCCDDEEFF00%N.

Definition a64_ldp_x_state : A64State :=
  a64_set_mem
    (a64_set_mem
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldp_x 29 30 31 2%N)))
        31 0x7000%N 0%N)
      0x7010%N 0x1122334455667788%N)
    0x7018%N 0x99AABBCCDDEEFF00%N.

Definition a64_stp_w_neg_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_stp_w 1 2 3 0x7F%N)))
        3 0x7100%N 0%N)
      1 0x11111111%N)
    2 0x22222222%N.

Definition a64_ldp_w_state : A64State :=
  a64_set_mem
    (a64_set_mem
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldp_w 4 5 6 2%N)))
        6 0x7200%N 0%N)
      0x7208%N 0xAAAAAAAA%N)
    0x720C%N 0xBBBBBBBB%N.

Example a64_step_stp_x_smoke :
  a64_mem (a64_step a64_stp_x_state) 0x7010%N = 0x1122334455667788%N /\
  a64_mem (a64_step a64_stp_x_state) 0x7018%N = 0x99AABBCCDDEEFF00%N /\
  a64_pc (a64_step a64_stp_x_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_ldp_x_smoke :
  a64_reg (a64_step a64_ldp_x_state) 29 = 0x1122334455667788%N /\
  a64_reg (a64_step a64_ldp_x_state) 30 = 0x99AABBCCDDEEFF00%N /\
  a64_pc (a64_step a64_ldp_x_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_stp_w_neg_smoke :
  a64_mem (a64_step a64_stp_w_neg_state) 0x70FC%N = 0x11111111%N /\
  a64_mem (a64_step a64_stp_w_neg_state) 0x7100%N = 0x22222222%N /\
  a64_pc (a64_step a64_stp_w_neg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_ldp_w_smoke :
  a64_reg (a64_step a64_ldp_w_state) 4 = 0xAAAAAAAA%N /\
  a64_reg (a64_step a64_ldp_w_state) 5 = 0xBBBBBBBB%N /\
  a64_pc (a64_step a64_ldp_w_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_sxtb_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_sxtb_w 2 3)))
      3 0x80%N 0%N)
    2 0%N.

Definition a64_sxth_x_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_sxth_x 4 5)))
      5 0x8001%N 0%N)
    4 0%N.

Definition a64_sxtw_x_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_sxtw_x 6 7)))
      7 0x80000001%N 0%N)
    6 0%N.

Definition a64_uxtb_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_uxtb_w 2 3)))
      3 0x1234%N 0%N)
    2 0%N.

Definition a64_uxth_w_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_uxth_w 4 5)))
      5 0x12345%N 0%N)
    4 0%N.

Example a64_step_sxtb_w_smoke :
  a64_reg (a64_step a64_sxtb_w_state) 2 = 0xFFFFFF80%N /\
  a64_pc (a64_step a64_sxtb_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_sxth_x_smoke :
  a64_reg (a64_step a64_sxth_x_state) 4 = 0xFFFFFFFFFFFF8001%N /\
  a64_pc (a64_step a64_sxth_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_sxtw_x_smoke :
  a64_reg (a64_step a64_sxtw_x_state) 6 = 0xFFFFFFFF80000001%N /\
  a64_pc (a64_step a64_sxtw_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_uxtb_w_smoke :
  a64_reg (a64_step a64_uxtb_w_state) 2 = 0x34%N /\
  a64_pc (a64_step a64_uxtb_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_uxth_w_smoke :
  a64_reg (a64_step a64_uxth_w_state) 4 = 0x2345%N /\
  a64_pc (a64_step a64_uxth_w_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_stp_x_pre_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_stp_x_pre 29 30 31 0x7E%N)))
        31 0x7000%N 0%N)
      29 0x1122334455667788%N)
    30 0x99AABBCCDDEEFF00%N.

Definition a64_ldp_x_post_state : A64State :=
  a64_set_mem
    (a64_set_mem
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldp_x_post 29 30 31 2%N)))
        31 0x7000%N 0%N)
      0x7000%N 0x1122334455667788%N)
    0x7008%N 0x99AABBCCDDEEFF00%N.

Definition a64_stp_w_pre_neg_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_stp_w_pre 1 2 3 0x7F%N)))
        3 0x7100%N 0%N)
      1 0x11111111%N)
    2 0x22222222%N.

Definition a64_ldp_w_post_state : A64State :=
  a64_set_mem
    (a64_set_mem
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldp_w_post 4 5 6 2%N)))
        6 0x7200%N 0%N)
      0x7200%N 0xAAAAAAAA%N)
    0x7204%N 0xBBBBBBBB%N.

Example a64_step_stp_x_pre_smoke :
  a64_mem (a64_step a64_stp_x_pre_state) 0x6FF0%N = 0x1122334455667788%N /\
  a64_mem (a64_step a64_stp_x_pre_state) 0x6FF8%N = 0x99AABBCCDDEEFF00%N /\
  a64_reg (a64_step a64_stp_x_pre_state) 31 = 0x6FF0%N /\
  a64_pc (a64_step a64_stp_x_pre_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_ldp_x_post_smoke :
  a64_reg (a64_step a64_ldp_x_post_state) 29 = 0x1122334455667788%N /\
  a64_reg (a64_step a64_ldp_x_post_state) 30 = 0x99AABBCCDDEEFF00%N /\
  a64_reg (a64_step a64_ldp_x_post_state) 31 = 0x7010%N /\
  a64_pc (a64_step a64_ldp_x_post_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_stp_w_pre_neg_smoke :
  a64_mem (a64_step a64_stp_w_pre_neg_state) 0x70FC%N = 0x11111111%N /\
  a64_mem (a64_step a64_stp_w_pre_neg_state) 0x7100%N = 0x22222222%N /\
  a64_reg (a64_step a64_stp_w_pre_neg_state) 3 = 0x70FC%N /\
  a64_pc (a64_step a64_stp_w_pre_neg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_ldp_w_post_smoke :
  a64_reg (a64_step a64_ldp_w_post_state) 4 = 0xAAAAAAAA%N /\
  a64_reg (a64_step a64_ldp_w_post_state) 5 = 0xBBBBBBBB%N /\
  a64_reg (a64_step a64_ldp_w_post_state) 6 = 0x7208%N /\
  a64_pc (a64_step a64_ldp_w_post_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_stnp_x_state : A64State :=
  a64_set_reg
    (a64_set_reg
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_stnp_x 29 30 31 2%N)))
        31 0x7000%N 0%N)
      29 0x1122334455667788%N)
    30 0x99AABBCCDDEEFF00%N.

Definition a64_ldnp_w_neg_state : A64State :=
  a64_set_mem
    (a64_set_mem
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldnp_w 4 5 6 0x7F%N)))
        6 0x7200%N 0%N)
      0x71FC%N 0xAAAAAAAA%N)
    0x7200%N 0xBBBBBBBB%N.

Definition a64_ldpsw_x_state : A64State :=
  a64_set_mem
    (a64_set_mem
      (a64_state_with_reg_pc
        (a64_load_bytes (a64_encode (a64_ldpsw_x 4 5 6 2%N)))
        6 0x7300%N 0%N)
      0x7308%N 0x80000001%N)
    0x730C%N 0x7FFFFFFF%N.

Example a64_step_stnp_x_smoke :
  a64_mem (a64_step a64_stnp_x_state) 0x7010%N = 0x1122334455667788%N /\
  a64_mem (a64_step a64_stnp_x_state) 0x7018%N = 0x99AABBCCDDEEFF00%N /\
  a64_reg (a64_step a64_stnp_x_state) 31 = 0x7000%N /\
  a64_pc (a64_step a64_stnp_x_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_ldnp_w_neg_smoke :
  a64_reg (a64_step a64_ldnp_w_neg_state) 4 = 0xAAAAAAAA%N /\
  a64_reg (a64_step a64_ldnp_w_neg_state) 5 = 0xBBBBBBBB%N /\
  a64_reg (a64_step a64_ldnp_w_neg_state) 6 = 0x7200%N /\
  a64_pc (a64_step a64_ldnp_w_neg_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_step_ldpsw_x_smoke :
  a64_reg (a64_step a64_ldpsw_x_state) 4 = 0xFFFFFFFF80000001%N /\
  a64_reg (a64_step a64_ldpsw_x_state) 5 = 0x7FFFFFFF%N /\
  a64_reg (a64_step a64_ldpsw_x_state) 6 = 0x7300%N /\
  a64_pc (a64_step a64_ldpsw_x_state) = 4%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_adrp_pos_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_adrp 4 1%N)))
      0 0%N 0%N)
    4 0%N.

Definition a64_adrp_neg_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_adrp 2 0x1FFFFF%N)))
      0 0%N 0%N)
    2 0%N.

Example a64_step_adrp_pos_smoke :
  a64_reg (a64_step a64_adrp_pos_state) 4 = 0x1000%N /\
  a64_pc (a64_step a64_adrp_pos_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_adrp_neg_smoke :
  a64_reg (a64_step a64_adrp_neg_state) 2 = 0xFFFFFFFFFFFFF000%N /\
  a64_pc (a64_step a64_adrp_neg_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_movn_w_zero_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_movn_w 0 0%N 0)))
      0 1%N 0%N)
    0 1%N.

Definition a64_movn_x_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_movn_x 1 0x1234%N 0)))
      1 0%N 0%N)
    1 0%N.

Definition a64_movn_w_hw1_state : A64State :=
  a64_set_reg
    (a64_state_with_reg_pc
      (a64_load_bytes (a64_encode (a64_movn_w 2 1%N 1)))
      2 0%N 0%N)
    2 0%N.

Example a64_step_movn_w_zero_smoke :
  a64_reg (a64_step a64_movn_w_zero_state) 0 = 0xFFFFFFFF%N /\
  a64_pc (a64_step a64_movn_w_zero_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_movn_x_smoke :
  a64_reg (a64_step a64_movn_x_state) 1 = 0xFFFFFFFFFFFFEDCB%N /\
  a64_pc (a64_step a64_movn_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_movn_w_hw1_smoke :
  a64_reg (a64_step a64_movn_w_hw1_state) 2 = 0xFFFEFFFF%N /\
  a64_pc (a64_step a64_movn_w_hw1_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Definition a64_bl_state : A64State :=
  a64_state_of_mem (a64_load_bytes (a64_encode (a64_bl 2%N))).

Definition a64_blr_state : A64State :=
  a64_state_with_reg_pc
    (a64_load_bytes (a64_encode (a64_blr 5)))
    5 0x40%N 0%N.

Definition a64_b_neg_state : A64State :=
  a64_state_of_mem
    (a64_load_bytes (a64_encode (a64_b 0x3FFFFFE%N))).

Example a64_step_bl_smoke :
  a64_reg (a64_step a64_bl_state) 30 = 4%N /\
  a64_pc (a64_step a64_bl_state) = 8%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_blr_smoke :
  a64_reg (a64_step a64_blr_state) 30 = 4%N /\
  a64_pc (a64_step a64_blr_state) = 0x40%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_b_neg_smoke :
  a64_pc (a64_step a64_b_neg_state) = 0xFFFFFFFFFFFFFFF8%N.
Proof. vm_compute. reflexivity. Qed.

Definition a64_loop_bytes : list N :=
  [0xA5%N; 0x04%N; 0x00%N; 0x71%N;
   0xE1%N; 0xFF%N; 0xFF%N; 0x54%N].

Definition a64_loop_state : A64State :=
  a64_state_with_reg_pc (a64_load_bytes a64_loop_bytes) 5 3%N 0%N.

Example a64_step_bcond_taken_smoke :
  a64_pc (a64_step a64_bcond_taken_state) = 8%N.
Proof. vm_compute. reflexivity. Qed.

Example a64_step_bcond_not_taken_smoke :
  a64_pc (a64_step a64_bcond_not_taken_state) = 4%N.
Proof. vm_compute. reflexivity. Qed.

Example a64_step_cbz_zero_smoke :
  a64_pc (a64_step a64_cbz_zero_state) = 8%N.
Proof. vm_compute. reflexivity. Qed.

Example a64_step_cbz_nonzero_smoke :
  a64_pc (a64_step a64_cbz_nonzero_state) = 4%N.
Proof. vm_compute. reflexivity. Qed.

Example a64_step_mov_x_smoke :
  a64_reg (a64_step a64_mov_x_state) 2 = 0xDEADBEEF%N /\
  a64_pc (a64_step a64_mov_x_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_step_add_lsl12_smoke :
  a64_reg (a64_step a64_add_lsl12_state) 1 = 0x3000%N /\
  a64_pc (a64_step a64_add_lsl12_state) = 4%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_loop_two_steps_smoke :
  a64_pc (a64_run 2%nat a64_loop_state) = 0%N /\
  a64_reg (a64_run 2%nat a64_loop_state) 5 = 2%N /\
  a64_zf (a64_run 2%nat a64_loop_state) = false.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_loop_six_steps_smoke :
  a64_pc (a64_run 6%nat a64_loop_state) = 8%N /\
  a64_reg (a64_run 6%nat a64_loop_state) 5 = 0%N /\
  a64_zf (a64_run 6%nat a64_loop_state) = true.
Proof. vm_compute. repeat split; reflexivity. Qed.

Definition a64_draft14_bytes : list N :=
  [0x01%N; 0x20%N; 0xA1%N; 0x52%N;
   0x02%N; 0x00%N; 0x80%N; 0x52%N;
   0x22%N; 0x30%N; 0x00%N; 0xB9%N;
   0xE2%N; 0xFF%N; 0x80%N; 0x52%N;
   0x22%N; 0x44%N; 0x00%N; 0xB9%N;
   0x22%N; 0x60%N; 0x80%N; 0x52%N;
   0x22%N; 0x30%N; 0x00%N; 0xB9%N;
   0x45%N; 0x02%N; 0x80%N; 0x52%N;
   0xC4%N; 0x00%N; 0x00%N; 0x10%N;
   0x83%N; 0x14%N; 0x40%N; 0x38%N;
   0x23%N; 0x00%N; 0x00%N; 0xB9%N;
   0xA5%N; 0x04%N; 0x00%N; 0x71%N;
   0xA1%N; 0xFF%N; 0xFF%N; 0x54%N;
   0x00%N; 0x00%N; 0x00%N; 0x14%N;
   0x4E%N; 0x61%N; 0x4E%N; 0x2F%N; 0x30%N; 0x53%N; 0x20%N;
   0x41%N; 0x36%N; 0x34%N; 0x20%N; 0x52%N; 0x45%N; 0x41%N;
   0x44%N; 0x59%N; 0x0D%N; 0x0A%N].

Definition a64_draft14_state : A64State :=
  a64_state_of_mem (a64_load_bytes a64_draft14_bytes).

Example a64_draft_adr_smoke :
  a64_reg (a64_run 9%nat a64_draft14_state) 4 = 0x38%N /\
  a64_pc (a64_run 9%nat a64_draft14_state) = 0x24%N.
Proof. vm_compute. split; reflexivity. Qed.

Example a64_draft_first_load_smoke :
  a64_reg (a64_run 10%nat a64_draft14_state) 3 = 0x4E%N /\
  a64_reg (a64_run 10%nat a64_draft14_state) 4 = 0x39%N /\
  a64_pc (a64_run 10%nat a64_draft14_state) = 0x28%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Example a64_draft_run81_out_smoke :
  a64_out (a64_run 81%nat a64_draft14_state) =
  [0x4E%N; 0x61%N; 0x4E%N; 0x2F%N; 0x30%N; 0x53%N; 0x20%N;
   0x41%N; 0x36%N; 0x34%N; 0x20%N; 0x52%N; 0x45%N; 0x41%N;
   0x44%N; 0x59%N; 0x0D%N; 0x0A%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_draft_run81_smoke :
  a64_pc (a64_run 81%nat a64_draft14_state) = 0x34%N /\
  a64_reg (a64_run 81%nat a64_draft14_state) 4 = 0x4A%N /\
  a64_reg (a64_run 81%nat a64_draft14_state) 5 = 0%N /\
  a64_zf (a64_run 81%nat a64_draft14_state) = true /\
  a64_mem (a64_run 81%nat a64_draft14_state) 0x09000000%N = 0x0A%N.
Proof. vm_compute. repeat split; reflexivity. Qed.

Print Assumptions a64_fetch_first_smoke.
Print Assumptions a64_step1_smoke.
Print Assumptions a64_step2_smoke.
Print Assumptions a64_run8_pc_smoke.
Print Assumptions a64_run8_regs_smoke.
Print Assumptions a64_run8_mem_smoke.
Print Assumptions a64_step_nop_smoke.
Print Assumptions a64_step_ret_smoke.
Print Assumptions a64_step_br_smoke.
Print Assumptions a64_step_b_smoke.
Print Assumptions a64_step_cmp_neg_nzcv_smoke.
Print Assumptions a64_step_cmp_overflow_nzcv_smoke.
Print Assumptions a64_step_bcond_lt_smoke.
Print Assumptions a64_step_bcond_ge_not_taken_smoke.
Print Assumptions a64_step_adds_shift_x_smoke.
Print Assumptions a64_step_subs_shift_w_smoke.
Print Assumptions a64_step_cmp_shift_w_smoke.
Print Assumptions a64_step_cinc_w_smoke.
Print Assumptions a64_step_cinv_w_smoke.
Print Assumptions a64_step_cneg_x_smoke.
Print Assumptions a64_step_adc_w_carry_smoke.
Print Assumptions a64_step_adcs_x_overflow_smoke.
Print Assumptions a64_step_sbc_w_borrow_smoke.
Print Assumptions a64_step_cmn_reg_smoke.
Print Assumptions a64_step_negs_w_smoke.
Print Assumptions a64_step_csetm_eq_true_smoke.
Print Assumptions a64_step_tst_reg_smoke.
Print Assumptions a64_step_tst_shift_smoke.
Print Assumptions a64_step_sxtb_w_smoke.
Print Assumptions a64_step_sxth_x_smoke.
Print Assumptions a64_step_sxtw_x_smoke.
Print Assumptions a64_step_uxtb_w_smoke.
Print Assumptions a64_step_uxth_w_smoke.
Print Assumptions a64_step_bl_smoke.
Print Assumptions a64_step_blr_smoke.
Print Assumptions a64_step_b_neg_smoke.
Print Assumptions a64_step_movn_w_zero_smoke.
Print Assumptions a64_step_movn_x_smoke.
Print Assumptions a64_step_movn_w_hw1_smoke.
Print Assumptions a64_step_adrp_pos_smoke.
Print Assumptions a64_step_adrp_neg_smoke.
Print Assumptions a64_step_stnp_x_smoke.
Print Assumptions a64_step_ldnp_w_neg_smoke.
Print Assumptions a64_step_ldpsw_x_smoke.
Print Assumptions a64_step_stp_x_pre_smoke.
Print Assumptions a64_step_ldp_x_post_smoke.
Print Assumptions a64_step_stp_w_pre_neg_smoke.
Print Assumptions a64_step_ldp_w_post_smoke.
Print Assumptions a64_step_stp_x_smoke.
Print Assumptions a64_step_ldp_x_smoke.
Print Assumptions a64_step_stp_w_neg_smoke.
Print Assumptions a64_step_ldp_w_smoke.
Print Assumptions a64_step_ldur_x_smoke.
Print Assumptions a64_step_stur_w_neg_smoke.
Print Assumptions a64_step_ldurb_w_smoke.
Print Assumptions a64_step_sturh_w_smoke.
Print Assumptions a64_step_ldr_x_pre_smoke.
Print Assumptions a64_step_str_w_pre_neg_smoke.
Print Assumptions a64_step_ldrb_w_pre_smoke.
Print Assumptions a64_step_strh_w_pre_smoke.
Print Assumptions a64_step_ldrsb_w_idx_smoke.
Print Assumptions a64_step_ldrsb_x_idx_smoke.
Print Assumptions a64_step_ldrsh_w_idx_smoke.
Print Assumptions a64_step_ldrsh_x_idx_smoke.
Print Assumptions a64_step_ldrsw_x_idx_smoke.
Print Assumptions a64_step_strb_w_post_smoke.
Print Assumptions a64_step_ldrh_w_post_neg_smoke.
Print Assumptions a64_step_strh_w_post_smoke.
Print Assumptions a64_step_ldrsb_w_smoke.
Print Assumptions a64_step_ldrsb_x_smoke.
Print Assumptions a64_step_ldrsh_w_smoke.
Print Assumptions a64_step_ldrsh_x_smoke.
Print Assumptions a64_step_ldrsw_x_smoke.
Print Assumptions a64_step_ldrb_w_idx_smoke.
Print Assumptions a64_step_strb_w_idx_smoke.
Print Assumptions a64_step_ror_w_smoke.
Print Assumptions a64_step_mrs_cntvct_smoke.
Print Assumptions a64_step_mrs_cntfrq_smoke.
Print Assumptions a64_step_sdiv_w_neg_smoke.
Print Assumptions a64_step_sdiv_w_div0_smoke.
Print Assumptions a64_step_sdiv_x_smoke.
Print Assumptions a64_step_sdiv_w_overflow_smoke.
Print Assumptions a64_step_wfi_smoke.
Print Assumptions a64_run_after_halted_smoke.
Print Assumptions a64_load_bytes4_0.
Print Assumptions a64_load_bytes4_1.
Print Assumptions a64_load_bytes4_2.
Print Assumptions a64_load_bytes4_3.
Print Assumptions a64_load_bytes12_8.
Print Assumptions a64_load_bytes12_9.
Print Assumptions a64_load_bytes12_10.
Print Assumptions a64_load_bytes12_11.
Print Assumptions a64_byte_le32_third_0.
Print Assumptions a64_byte_le32_third_1.
Print Assumptions a64_byte_le32_third_2.
Print Assumptions a64_byte_le32_third_3.
Print Assumptions a64_fetch32_append_third.
Print Assumptions a64_fetch_instr_program3_eight.
Print Assumptions a64_step_program3_nop_second.
Print Assumptions a64_step_program3_wfi_third.
Print Assumptions a64_run3_program_nop_nop_wfi_smoke.
Print Assumptions a64_load_bytes4tail_0.
Print Assumptions a64_load_bytes4tail_1.
Print Assumptions a64_load_bytes4tail_2.
Print Assumptions a64_load_bytes4tail_3.
Print Assumptions a64_load_bytes8_4.
Print Assumptions a64_load_bytes8_5.
Print Assumptions a64_load_bytes8_6.
Print Assumptions a64_load_bytes8_7.
Print Assumptions a64_byte_le32_append_0.
Print Assumptions a64_byte_le32_append_1.
Print Assumptions a64_byte_le32_append_2.
Print Assumptions a64_byte_le32_append_3.
Print Assumptions a64_byte_le32_second_0.
Print Assumptions a64_byte_le32_second_1.
Print Assumptions a64_byte_le32_second_2.
Print Assumptions a64_byte_le32_second_3.
Print Assumptions a64_fetch32_append_left.
Print Assumptions a64_fetch32_append_second.
Print Assumptions a64_step_program2_nop.
Print Assumptions a64_step_program2_wfi_second.
Print Assumptions a64_run2_program_nop_wfi_smoke.
Print Assumptions a64_decode_encode_adr_8.
Print Assumptions a64_decode_encode_br0.
Print Assumptions a64_step_branch_program_adr.
Print Assumptions a64_step_branch_program_br.
Print Assumptions a64_step_branch_program_wfi.
Print Assumptions a64_run3_branch_program_adr_br_wfi_smoke.
Print Assumptions a64_step_program3_nop_second_state.
Print Assumptions a64_step_program3_wfi_third_state.
Print Assumptions a64_run3_program_nop_nop_wfi_any_state.
Print Assumptions a64_fetch_instr_mem_pc0.
Print Assumptions a64_fetch_instr_mem_program2_zero.
Print Assumptions a64_fetch_instr_mem_program2_four.
Print Assumptions a64_fetch_instr_mem_program3_eight.
Print Assumptions a64_step_program2_nop_state.
Print Assumptions a64_step_program2_wfi_second_state.
Print Assumptions a64_run2_program_nop_wfi_any_state.
Print Assumptions a64_fetch_instr_program2_zero.
Print Assumptions a64_fetch_instr_program2_four.
Print Assumptions a64_byte_le32_0.
Print Assumptions a64_byte_le32_1.
Print Assumptions a64_byte_le32_2.
Print Assumptions a64_byte_le32_3.
Print Assumptions unpack_pack_word_le_32.
Print Assumptions a64_fetch32_le32.
Print Assumptions a64_fetch_instr_encoded.
Print Assumptions a64_fetch_instr_encoded_some.
Print Assumptions a64_fetch_encode_nop.
Print Assumptions a64_fetch_encode_wfi.
Print Assumptions a64_fetch_encode_ret.
Print Assumptions a64_step_encode_nop.
Print Assumptions a64_step_encode_wfi.
Print Assumptions a64_run_one_encode_nop.
Print Assumptions a64_run_encode_wfi_after_step.
Print Assumptions a64_step_of_fetch.
Print Assumptions a64_step_none_of_fetch.
Print Assumptions a64_step_encoded_some.
Print Assumptions a64_step_encoded_control.
Print Assumptions a64_step_encoded_noncontrol.
Print Assumptions a64_run_zero.
Print Assumptions a64_run_step.
Print Assumptions a64_step_comm_run.
Print Assumptions a64_run_add.
Print Assumptions a64_step_halted.
Print Assumptions a64_run_halted.
Print Assumptions a64_run_halted_extend.
Print Assumptions a64_step_nop_of_fetch.
Print Assumptions a64_step_ret_of_fetch.
Print Assumptions a64_step_br_of_fetch.
Print Assumptions a64_step_bcond_taken_smoke.
Print Assumptions a64_step_bcond_not_taken_smoke.
Print Assumptions a64_step_cbz_zero_smoke.
Print Assumptions a64_step_cbz_nonzero_smoke.
Print Assumptions a64_step_mov_x_smoke.
Print Assumptions a64_step_add_lsl12_smoke.
Print Assumptions a64_loop_two_steps_smoke.
Print Assumptions a64_loop_six_steps_smoke.
Print Assumptions a64_draft_adr_smoke.
Print Assumptions a64_draft_first_load_smoke.
Print Assumptions a64_draft_run81_smoke.
Print Assumptions a64_draft_run81_out_smoke.
Print Assumptions a64_step_ldr_w_idx_smoke.
Print Assumptions a64_step_str_w_idx_smoke.
Print Assumptions a64_step_ldr_x_idx_smoke.
Print Assumptions a64_step_str_x_idx_smoke.
Print Assumptions a64_step_ubfx_w_smoke.
Print Assumptions a64_step_ubfx_x_smoke.
Print Assumptions a64_step_ubfx_lsb_smoke.
Print Assumptions a64_step_lsl_reg_smoke.
Print Assumptions a64_step_lsr_reg_smoke.
Print Assumptions a64_step_asr_x_reg_smoke.
Print Assumptions a64_step_rev16_smoke.
Print Assumptions a64_step_rev_x_smoke.
Print Assumptions a64_step_madd_smoke.
Print Assumptions a64_step_msub_smoke.
Print Assumptions a64_step_udiv_w_smoke.
Print Assumptions a64_step_udiv_by_zero_smoke.
Print Assumptions a64_step_sbfx_w_smoke.
Print Assumptions a64_step_sbfx_x_smoke.
Print Assumptions a64_step_sbfx_lsb_smoke.
Print Assumptions a64_step_ldrb_w_smoke.
Print Assumptions a64_step_strb_w_smoke.
Print Assumptions a64_step_ldrh_w_smoke.
Print Assumptions a64_step_strh_w_smoke.
Print Assumptions a64_step_ldrh_w_idx_smoke.
Print Assumptions a64_step_strh_w_idx_smoke.
Print Assumptions a64_step_adds_w_smoke.
Print Assumptions a64_step_subs_w_smoke.
Print Assumptions a64_step_cmp_w_reg_smoke.
Print Assumptions a64_step_lsl_imm_w_smoke.
Print Assumptions a64_step_lsr_imm_w_smoke.
Print Assumptions a64_step_lsr_imm_x_smoke.
Print Assumptions a64_step_asr_imm_x_smoke.
Print Assumptions a64_step_ldr_x_post_smoke.
Print Assumptions a64_step_str_x_post_smoke.
Print Assumptions a64_step_ldr_w_post_smoke.
Print Assumptions a64_step_str_w_post_neg_smoke.
Print Assumptions a64_step_orr_shift_x_smoke.
Print Assumptions a64_step_bic_w_smoke.
Print Assumptions a64_step_mvn_w_smoke.
Print Assumptions a64_step_csinv_false_smoke.
Print Assumptions a64_step_csneg_false_smoke.
Print Assumptions a64_step_cset_eq_true_smoke.
Print Assumptions a64_step_cset_eq_false_smoke.
Print Assumptions a64_step_csel_true_smoke.
Print Assumptions a64_step_csel_false_smoke.
Print Assumptions a64_step_add_shift_x_smoke.
Print Assumptions a64_step_add_shift_w_smoke.
Print Assumptions a64_step_sub_shift_w_smoke.
Print Assumptions a64_program_bytes_length.
Print Assumptions a64_N_of_nat_add.
Print Assumptions a64_N_of_nat_add0.
Print Assumptions a64_N_of_nat_add1.
Print Assumptions a64_N_of_nat_add2.
Print Assumptions a64_N_of_nat_add3.
Print Assumptions a64_byte_prefix_lt.
Print Assumptions a64_byte_drop_prefix.
Print Assumptions a64_byte_program_nth.
Print Assumptions a64_fetch32_program_nth.
Print Assumptions a64_fetch_instr_program_nth.
Print Assumptions a64_step_program_nth.
Print Assumptions a64_step_program_nth_control.
Print Assumptions a64_step_program_nth_noncontrol.
Print Assumptions a64_shift_imm16_0900_hw1.
Print Assumptions a64_shift_imm16_004f_hw0.
Print Assumptions a64_land_004f_mask32.
Print Assumptions a64_land_004f_ff.
Print Assumptions a64_offset_addr_uart_zero.
Print Assumptions a64_decode_encode_movz_0900_hw1.
Print Assumptions a64_decode_encode_movz_004f.
Print Assumptions a64_decode_encode_str_w_0_1_0.
Print Assumptions a64_neq_12_uart.
Print Assumptions a64_neq_13_uart.
Print Assumptions a64_neq_14_uart.
Print Assumptions a64_neq_15_uart.
Print Assumptions a64_fetch32_set_mem_uart_12.
Print Assumptions a64_run4_uart_program_any_state.
Print Assumptions a64_to_nat_land_mask.
Print Assumptions a64_to_nat_two32.
Print Assumptions a64_to_nat_sub_w.
Print Assumptions a64_sub_w_pred.
Print Assumptions a64_N_land_mask32_small.
Print Assumptions a64_land_nat_counter.
Print Assumptions a64_N_eqb_of_nat_pos.
Print Assumptions a64_decode_countdown_cbz.
Print Assumptions a64_decode_countdown_sub.
Print Assumptions a64_decode_countdown_branch.
Print Assumptions a64_rel_target19_countdown.
Print Assumptions a64_rel_target_countdown.
Print Assumptions a64_step_countdown_cbz_taken.
Print Assumptions a64_step_countdown_cbz_not_taken.
Print Assumptions a64_step_countdown_sub.
Print Assumptions a64_step_countdown_branch.
Print Assumptions a64_step_countdown_wfi.
Print Assumptions a64_run_countdown_program.
Print Assumptions a64_add_w_succ.
Print Assumptions a64_decode_sum_cbz.
Print Assumptions a64_decode_sum_add.
Print Assumptions a64_decode_sum_branch.
Print Assumptions a64_rel_target19_sum.
Print Assumptions a64_rel_target_sum.
Print Assumptions a64_step_sum_cbz_taken.
Print Assumptions a64_step_sum_cbz_not_taken.
Print Assumptions a64_step_sum_add.
Print Assumptions a64_step_sum_sub.
Print Assumptions a64_step_sum_branch.
Print Assumptions a64_step_sum_wfi.
Print Assumptions a64_run_sum_program.
Print Assumptions a64_lt_neq_uart.
Print Assumptions a64_uart_overwrite_ok.
Print Assumptions a64_fetch32_uart_overwrite_far.
Print Assumptions a64_land_small_byte.
Print Assumptions a64_land_small_byte_ff.
Print Assumptions a64_uart_overwrite_ok_set_mem.
Print Assumptions a64_decode_output_str.
Print Assumptions a64_fetch32_output_nth.
Print Assumptions a64_fetch_instr_output_nth.
Print Assumptions a64_step_output_cbz_taken.
Print Assumptions a64_step_output_cbz_not_taken.
Print Assumptions a64_step_output_str.
Print Assumptions a64_step_output_sub.
Print Assumptions a64_step_output_branch.
Print Assumptions a64_step_output_wfi.
Print Assumptions a64_run_output_program.
Print Assumptions a64_two32_gt_256.
Print Assumptions a64_N_of_nat_lt_of_nat_lt.
Print Assumptions a64_N_of_nat_lt_256.
Print Assumptions a64_fetch32_program_uart_overwrite.
Print Assumptions a64_fetch_instr_program_uart_nth.
Print Assumptions a64_decode_count_cbz.
Print Assumptions a64_decode_count_branch.
Print Assumptions a64_rel_target19_count.
Print Assumptions a64_rel_target_count.
Print Assumptions a64_step_count_cbz_taken.
Print Assumptions a64_step_count_cbz_not_taken.
Print Assumptions a64_step_count_str.
Print Assumptions a64_step_count_add.
Print Assumptions a64_step_count_sub.
Print Assumptions a64_step_count_branch.
Print Assumptions a64_step_count_wfi.
Print Assumptions a64_run_count_program.
Print Assumptions a64_N_to_nat_two64.
Print Assumptions a64_N_of_nat_lt_two64.
Print Assumptions a64_mask64_ones64.
Print Assumptions a64_N_land_mask64_small.
Print Assumptions a64_add_signed9_one.
Print Assumptions a64_load_bytes_append_nth.
Print Assumptions a64_blob_program_length.
Print Assumptions a64_blob_mem_nth.
Print Assumptions a64_decode_blob_ldrb.
Print Assumptions a64_step_blob_cbz_taken.
Print Assumptions a64_step_blob_cbz_not_taken.
Print Assumptions a64_step_blob_ldrb.
Print Assumptions a64_step_blob_str.
Print Assumptions a64_step_blob_sub.
Print Assumptions a64_step_blob_branch.
Print Assumptions a64_step_blob_wfi.
Print Assumptions a64_run_blob_program.
Print Assumptions a64_decode_flag_subs.
Print Assumptions a64_decode_flag_bne.
Print Assumptions a64_rel_target19_flag.
Print Assumptions a64_cond_holds_one.
Print Assumptions a64_step_flag_subs.
Print Assumptions a64_step_flag_bne_taken.
Print Assumptions a64_step_flag_bne_not_taken.
Print Assumptions a64_step_flag_wfi.
Print Assumptions a64_step_flag_sub_one_zf.
Print Assumptions a64_step_flag_sub_succ_zf.
Print Assumptions a64_run_flag_loop.
Print Assumptions a64_blob_demo_output_eq.
Print Assumptions a64_blob_demo_nth_lt256.
Print Assumptions a64_blob_demo_props.
Print Assumptions a64_blob_demo_run.
Print Assumptions a64_fetch32_code_ok.
Print Assumptions a64_code_ok_set_fill_byte.
Print Assumptions a64_fetch_instr_fill_nth.
Print Assumptions a64_decode_fill_strb.
Print Assumptions a64_step_fill_cbz_taken.
Print Assumptions a64_step_fill_cbz_not_taken.
Print Assumptions a64_step_fill_strb.
Print Assumptions a64_step_fill_sub.
Print Assumptions a64_step_fill_branch.
Print Assumptions a64_step_fill_wfi.
Print Assumptions a64_run_fill_program.
Print Assumptions a64_fill_demo_run.
Print Assumptions a64_fetch32_copy_code_ok.
Print Assumptions a64_fetch_instr_copy_nth.
Print Assumptions a64_copy_code_ok_set_byte.
Print Assumptions a64_decode_copy_strb.
Print Assumptions a64_step_copy_cbz_taken.
Print Assumptions a64_step_copy_cbz_not_taken.
Print Assumptions a64_step_copy_ldrb.
Print Assumptions a64_step_copy_strb.
Print Assumptions a64_step_copy_sub.
Print Assumptions a64_step_copy_branch.
Print Assumptions a64_step_copy_wfi.
Print Assumptions a64_copy_neq_shift.
Print Assumptions a64_run_copy_program.
Print Assumptions a64_copy_base_nth.
Print Assumptions a64_copy_demo_nth_lt256.
Print Assumptions a64_copy_demo_run.
Print Assumptions a64_step_ldr_x_imm_smoke.
Print Assumptions a64_step_str_x_imm_smoke.
Print Assumptions a64_step_mvn_w_sp_smoke.
Print Assumptions a64_step_cset_eq_sp_smoke.
Print Assumptions a64_step_strb_uart_smoke.
