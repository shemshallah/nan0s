(** * Executing the encoded load/store blocks

    Extends [MinskyNaN16LiteralX86Exec.v] with the payload-memory view
    of the literal [MemP].  [Z64MemRep] adds, to the register/flag
    relation [Z64Rep], the requirement that the x86 word-memory cell at
    [x64_data_addr a] holds the payload of literal memory word [a].
    The indexed [LD] and [ST] blocks then refine [lp_execN] exactly:
    [LD] loads the 32-bit payload into guest register [d]; [ST] writes
    the low 32 bits of guest register [d] back to the payload memory,
    while the underlying literal [mem_setN] stores the corresponding
    NaN16 constructor word. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralStepBridgeN.

Open Scope nat_scope.

(** ** Payload-memory addresses *)

Definition x64_data_addr (a : nat) : N :=
  (0x60000 + 4 * N.of_nat a)%N.

Lemma x64_data_addr_formula :
  forall a,
    N.add x64_dbase (N.shiftl (N.of_nat a) 2) = x64_data_addr a.
Proof.
  intro a. unfold x64_dbase, x64_data_addr.
  rewrite N.shiftl_mul_pow2.
  cbn [N.pow].
  rewrite N.mul_comm.
  reflexivity.
Qed.

Lemma N_to_nat_64 : N.to_nat 64%N = 64%nat.
Proof. vm_compute. reflexivity. Qed.

Lemma x64_data_addr_inj :
  forall a b,
    x64_data_addr a = x64_data_addr b -> a = b.
Proof.
  intros a b H. unfold x64_data_addr in H.
  assert (Hn := f_equal N.to_nat H).
  rewrite N2Nat.inj_add, N2Nat.inj_mul in Hn.
  rewrite Nat2N.id, N_to_nat_4 in Hn.
  change (N.to_nat 0x60000 + 4 * a =
          N.to_nat 0x60000 + 4 * b) in Hn.
  lia.
Qed.

Lemma x64_base_gapN :
  (0x50000 + 64 < 0x60000)%N.
Proof. vm_compute. reflexivity. Qed.

Lemma x64_base_gap_nat :
  N.to_nat 0x50000 + 64 < N.to_nat 0x60000.
Proof.
  pose proof (proj1 (N2Nat.inj_lt
    (N.add 0x50000 64) 0x60000) x64_base_gapN) as H.
  rewrite N2Nat.inj_add, N_to_nat_64 in H.
  change (N.to_nat 0x50000 + 64 < N.to_nat 0x60000) in H.
  exact H.
Qed.

Lemma x64_slot_neq_data :
  forall d a,
    d < 16 -> x64_slot d <> x64_data_addr a.
Proof.
  intros d a Hd H.
  unfold x64_slot, x64_data_addr in H.
  assert (Hn := f_equal N.to_nat H).
  rewrite N2Nat.inj_add, N2Nat.inj_mul in Hn.
  rewrite Nat2N.id, N_to_nat_4 in Hn.
  change (N.to_nat 0x50000 + 4 * d =
          N.to_nat 0x60000 + 4 * a) in Hn.
  assert (Hd4 : 4 * d < 64) by lia.
  assert (Hlt : N.to_nat 0x50000 + 4 * d <
                N.to_nat 0x50000 + 64).
  { apply Nat.add_lt_mono_l. exact Hd4. }
  assert (Hlt2 : N.to_nat 0x50000 + 4 * d < N.to_nat 0x60000)
    by (eapply Nat.lt_trans; [exact Hlt|exact x64_base_gap_nat]).
  rewrite Hn in Hlt2.
  assert (Hle : N.to_nat 0x60000 <= N.to_nat 0x60000 + 4 * a).
  { replace (N.to_nat 0x60000 + 4 * a)
      with (4 * a + N.to_nat 0x60000) by apply Nat.add_comm.
    apply Nat.le_add_r. }
  exact (Nat.lt_irrefl (N.to_nat 0x60000)
    (Nat.lt_of_le_of_lt Hle Hlt2)).
Qed.

(** ** 32-bit address arithmetic *)

Lemma mod32N_eq_mod :
  forall v, mod32N v = (v mod 2 ^ 32)%N.
Proof.
  intro v. unfold mod32N, word_mask32.
  rewrite ones32, N.land_ones. reflexivity.
Qed.

Lemma mod32N_add_of_nat :
  forall A imm,
    N.to_nat A + imm < 2 ^ 32 ->
    mod32N (N.add A (N.of_nat imm)) =
    N.of_nat (N.to_nat A + imm).
Proof.
  intros A imm Haddr.
  assert (Hrew : mod32N (N.add A (N.of_nat imm)) =
      mod32N (N.add (N.of_nat (N.to_nat A)) (N.of_nat imm))).
  { rewrite (N2Nat.id A). reflexivity. }
  rewrite Hrew.
  apply mod32N_add_nat. exact Haddr.
Qed.

Lemma x64_data_addr_step :
  forall A imm,
    N.to_nat A + imm < 2 ^ 32 ->
    N.add x64_dbase
      (N.shiftl (mod32N (N.add A (N.of_nat imm))) 2) =
    x64_data_addr (N.to_nat A + imm).
Proof.
  intros A imm Haddr.
  rewrite (mod32N_add_of_nat A imm Haddr).
  apply x64_data_addr_formula.
Qed.

(** ** Representation relation with literal payload memory *)

Record Z64MemRep (tn : nat) (L : LPState) (s : X64ExecState) : Prop := {
  zm_regs : Z64Rep (lp_reg L) (lp_k L) s;
  zm_data : forall a,
    z_mem s (x64_data_addr a) =
    word_payload (mem_getN tn (lp_mem L) a)
}.

Lemma Z64Rep_lset_keep :
  forall reg k s s' d v,
    Z64Rep reg k s ->
    d < 16 ->
    (v < 2 ^ 32)%N ->
    z_mem s' = x64_put (z_mem s) (x64_slot d) v ->
    z_zf s' = z_zf s ->
    z_cf s' = z_cf s ->
    Z64Rep (lset_word reg d v) k s'.
Proof.
  intros reg k s s' d v Hrep Hd Hv Hmem Hzf Hcf.
  pose proof (Z64Rep_lset reg k s s' d v
    (z_zf s) (z_cf s) Hrep Hd Hv Hmem Hzf Hcf) as Hres.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  rewrite Hk in Hres. exact Hres.
Qed.

Lemma Z64Rep_update_other :
  forall reg k s s' a v,
    Z64Rep reg k s ->
    (forall r, r < 16 -> x64_slot r <> a) ->
    z_mem s' = x64_put (z_mem s) a v ->
    z_zf s' = z_zf s ->
    z_cf s' = z_cf s ->
    Z64Rep reg k s'.
Proof.
  intros reg k s s' a v Hrep Hneq Hmem Hzf Hcf.
  destruct Hrep as [Hlen Hbound Hslot Hk].
  constructor.
  - exact Hlen.
  - exact Hbound.
  - intros r Hr.
    rewrite Hmem.
    rewrite (x64_put_neq (z_mem s) a v (x64_slot r) (Hneq r Hr)).
    apply Hslot. exact Hr.
  - rewrite Hzf, Hcf. exact Hk.
Qed.

Lemma word_payload_nan_mkword_small :
  forall v,
    (v < 2 ^ 32)%N ->
    word_payload (nan_mkwordN v 10) = v.
Proof.
  intros v Hv.
  rewrite (nan_mkwordN_payload v 10).
  rewrite <- mod32N_eq_mod.
  apply mod32N_of_lt32. exact Hv.
Qed.

(** ** Load and store block refinements *)

Theorem x64_exec_LD :
  forall tn L s d a imm,
    Z64MemRep tn L s ->
    d < 16 ->
    a < 16 ->
    N.to_nat (lget_regN (lp_reg L) a) + imm < 2 ^ 32 ->
    Z64MemRep tn (lp_execN tn L (pLD d a imm))
      (x64_block_exec (pLD d a imm) s).
Proof.
  intros tn L s d a imm Hrep Hd Ha Haddr.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hzreg Hzdata].
  pose proof Hzreg as HzregKeep.
  destruct Hzreg as [Hlen Hbound Hslot Hk].
  assert (HA : mod32N (z_mem s (x64_slot a)) =
      lget_regN (lp_reg L) a).
  { rewrite (Hslot a Ha). apply mod32N_of_lt32. apply Hbound. exact Ha. }
  set (addr := N.to_nat (lget_regN (lp_reg L) a) + imm).
  assert (Haddr' : N.to_nat (lget_regN (lp_reg L) a) + imm < 2 ^ 32)
    by exact Haddr.
  assert (Hidx : N.add x64_dbase
      (N.shiftl (mod32N (N.add (mod32N (z_mem s (x64_slot a)))
                              (N.of_nat imm))) 2) =
      x64_data_addr addr).
  { unfold addr. rewrite HA. apply x64_data_addr_step. exact Haddr'. }
  assert (Hload : mod32N (z_mem s (N.add x64_dbase
      (N.shiftl (mod32N (N.add (mod32N (z_mem s (x64_slot a)))
                              (N.of_nat imm))) 2))) =
      word_payload (mem_getN tn (lp_mem L) addr)).
  { rewrite Hidx.
    rewrite (Hzdata addr).
    apply mod32N_of_lt32.
    apply word_payload_lt32N. }
  assert (Hmem : z_mem (x64_block_exec (pLD d a imm) s) =
      x64_put (z_mem s) (x64_slot d)
        (word_payload (mem_getN tn (lp_mem L) addr))).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
         z_mem z_eax z_ecx z_zf z_cf].
    rewrite Hload. reflexivity. }
  assert (Hzf : z_zf (x64_block_exec (pLD d a imm) s) = z_zf s)
    by (cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
             z_mem z_eax z_ecx z_zf z_cf]; reflexivity).
  assert (Hcf : z_cf (x64_block_exec (pLD d a imm) s) = z_cf s)
    by (cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
             z_mem z_eax z_ecx z_zf z_cf]; reflexivity).
  assert (HregNew : Z64Rep
      (lset_word (lp_reg L) d
        (word_payload (mem_getN tn (lp_mem L) addr)))
      (lp_k L) (x64_block_exec (pLD d a imm) s)).
  { apply (Z64Rep_lset_keep (lp_reg L) (lp_k L) s
      (x64_block_exec (pLD d a imm) s) d
      (word_payload (mem_getN tn (lp_mem L) addr))
      HzregKeep Hd (word_payload_lt32N _) Hmem Hzf Hcf). }
  constructor.
  - change (Z64Rep
      (lp_reg (lp_execN tn L (pLD d a imm)))
      (lp_k (lp_execN tn L (pLD d a imm)))
      (x64_block_exec (pLD d a imm) s)).
    exact HregNew.
  - intros a'.
    change (z_mem (x64_block_exec (pLD d a imm) s) (x64_data_addr a') =
      word_payload (mem_getN tn (lp_mem (lp_execN tn L (pLD d a imm))) a')).
    rewrite Hmem.
    rewrite (x64_put_neq (z_mem s) (x64_slot d)
      (word_payload (mem_getN tn (lp_mem L) addr)) (x64_data_addr a')).
    2: { intro Heq. apply (x64_slot_neq_data d a' Hd). symmetry. exact Heq. }
    change (z_mem s (x64_data_addr a') =
      word_payload (mem_getN tn (lp_mem L) a')).
    apply Hzdata.
Qed.

Theorem x64_exec_ST :
  forall tn L s d a imm,
    Z64MemRep tn L s ->
    MemP_wfN tn (lp_mem L) ->
    d < 16 ->
    a < 16 ->
    N.to_nat (lget_regN (lp_reg L) a) + imm < image_len_of tn ->
    N.to_nat (lget_regN (lp_reg L) a) + imm < 2 ^ 32 ->
    Z64MemRep tn (lp_execN tn L (pST d a imm))
      (x64_block_exec (pST d a imm) s).
Proof.
  intros tn L s d a imm Hrep Hwf Hd Ha Haddrlen Haddr32.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hzreg Hzdata].
  pose proof Hzreg as HzregKeep.
  destruct Hzreg as [Hlen Hbound Hslot Hk].
  assert (HA : mod32N (z_mem s (x64_slot a)) =
      lget_regN (lp_reg L) a).
  { rewrite (Hslot a Ha). apply mod32N_of_lt32. apply Hbound. exact Ha. }
  set (addr := N.to_nat (lget_regN (lp_reg L) a) + imm).
  assert (Haddr32' : N.to_nat (lget_regN (lp_reg L) a) + imm < 2 ^ 32)
    by exact Haddr32.
  assert (Haddrlen' : N.to_nat (lget_regN (lp_reg L) a) + imm < image_len_of tn)
    by exact Haddrlen.
  assert (Hidx : N.add x64_dbase
      (N.shiftl (mod32N (N.add (mod32N (z_mem s (x64_slot a)))
                              (N.of_nat imm))) 2) =
      x64_data_addr addr).
  { unfold addr. rewrite HA. apply x64_data_addr_step. exact Haddr32'. }
  assert (Hmem : z_mem (x64_block_exec (pST d a imm) s) =
      x64_put (z_mem s) (x64_data_addr addr)
        (lget_regN (lp_reg L) d)).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
         z_mem z_eax z_ecx z_zf z_cf].
    rewrite HA.
    rewrite Hidx.
    rewrite (Hslot d Hd).
    rewrite (mod32N_of_lt32 (lget_regN (lp_reg L) d) (Hbound d Hd)).
    reflexivity. }
  assert (Hzf : z_zf (x64_block_exec (pST d a imm) s) = z_zf s)
    by (cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
             z_mem z_eax z_ecx z_zf z_cf]; reflexivity).
  assert (Hcf : z_cf (x64_block_exec (pST d a imm) s) = z_cf s)
    by (cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
             z_mem z_eax z_ecx z_zf z_cf]; reflexivity).
  assert (HregNew : Z64Rep (lp_reg L) (lp_k L)
      (x64_block_exec (pST d a imm) s)).
  { apply (Z64Rep_update_other (lp_reg L) (lp_k L) s
      (x64_block_exec (pST d a imm) s) (x64_data_addr addr)
      (lget_regN (lp_reg L) d) HzregKeep).
    - intros r Hr. exact (x64_slot_neq_data r addr Hr).
    - exact Hmem.
    - exact Hzf.
    - exact Hcf. }
  constructor.
  - change (Z64Rep
      (lp_reg (lp_execN tn L (pST d a imm)))
      (lp_k (lp_execN tn L (pST d a imm)))
      (x64_block_exec (pST d a imm) s)).
    exact HregNew.
  - intros a'.
    change (z_mem (x64_block_exec (pST d a imm) s) (x64_data_addr a') =
      word_payload (mem_getN tn
        (lp_mem (lp_execN tn L (pST d a imm))) a')).
    change (z_mem (x64_block_exec (pST d a imm) s) (x64_data_addr a') =
      word_payload (mem_getN tn
        (mem_setN tn (lp_mem L) addr
          (nan_mkwordN (lget_regN (lp_reg L) d) 10)) a')).
    rewrite Hmem.
    destruct (Nat.eq_dec a' addr) as [-> | Hne].
    + rewrite x64_put_eq.
      rewrite (mem_getN_mem_setN_eq tn (lp_mem L) addr
        (nan_mkwordN (lget_regN (lp_reg L) d) 10) Hwf Haddrlen').
      rewrite word_payload_nan_mkword_small.
      * reflexivity.
      * apply Hbound. exact Hd.
    + rewrite (x64_put_neq (z_mem s) (x64_data_addr addr)
        (lget_regN (lp_reg L) d) (x64_data_addr a')).
      2: { intro Heq. apply Hne. apply x64_data_addr_inj. exact Heq. }
      rewrite (mem_getN_mem_setN_neq_all tn (lp_mem L) addr
        (nan_mkwordN (lget_regN (lp_reg L) d) 10) a' Hwf Haddrlen' Hne).
      apply Hzdata.
Qed.

Print Assumptions x64_data_addr_formula.
Print Assumptions mod32N_add_of_nat.
Print Assumptions x64_exec_LD.
Print Assumptions x64_exec_ST.
