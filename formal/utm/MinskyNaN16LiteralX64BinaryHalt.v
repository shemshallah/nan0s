(** * Byte-level x86-64 binary HALT from a native halting check

    Lifts the x86 block binary-HALT construction to the x86-64 dynamic
    byte-IP loop.  The extra address bounds needed by the byte-level
    refinement are discharged by a single boolean run checker
    [x64_run_extra_halted_check] which simultaneously proves that the
    literal run reaches a halted state and that every executed step
    satisfies [x64_step_extra]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralBridge MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralLoaderN MinskyNaN16LiteralImageN
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralLoopControlN
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralLoopFrame
  MinskyNaN16LiteralLoopFrameN MinskyNaN16LiteralLoopHalt
  MinskyNaN16LiteralLoopHaltN MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralLoopIterN MinskyNaN16LiteralLoopSafe
  MinskyNaN16LiteralLoopSafeN MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralLoopRepN MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralStaticSafety MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Initial MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX86LoopHalt MinskyNaN16LiteralX86MainExit
  MinskyNaN16LiteralX86PutsHalt MinskyNaN16LiteralX86MainHalt
  MinskyNaN16LiteralX86MainPrefix MinskyNaN16LiteralX86MainCompare
  MinskyNaN16LiteralX86MainArith MinskyNaN16LiteralX86MainTest
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX64RunProjection
  MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralWanderN
  MinskyNaN16LiteralUnifiedP1 MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1L MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1R3 MinskyNaN16LiteralUnifiedP1RF
  MinskyNaN16LiteralUnifiedP1W MinskyNaN16LiteralUnifiedP2
  MinskyNaN16LiteralUnifiedP2R MinskyNaN16LiteralUnifiedP2S
  MinskyNaN16LiteralUnifiedP3R
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

(** ** Combined extra-bound and halting checker *)

Definition x64_check_addr_bound : nat := 16384.

Lemma x64_check_addr_bound_lt_lim32 :
  x64_check_addr_bound < x64_lim32.
Proof.
  unfold x64_check_addr_bound. rewrite x64_lim32_eq.
  eapply Nat.lt_le_trans with (m := 2 ^ 15).
  - apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Definition x64_step_extra_check
    (L : LPState) (ins : InstrP) : bool :=
  match ins with
  | pLD _ a imm =>
      Nat.ltb (N.to_nat (lget_regN (lp_reg L) a) + imm)
        x64_check_addr_bound
  | pST _ a imm =>
      Nat.ltb (N.to_nat (lget_regN (lp_reg L) a) + imm)
        x64_check_addr_bound
  | pPUTC d => Nat.ltb d 16
  | _ => true
  end.

Lemma x64_step_extra_check_sound :
  forall tn L ins,
    x64_step_extra_check L ins = true ->
    x64_step_extra tn L ins.
Proof.
  intros tn L ins H.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x64_step_extra_check x64_step_extra] in *; try exact I.
  - apply Nat.ltb_lt in H.
    eapply Nat.lt_trans; [exact H | exact x64_check_addr_bound_lt_lim32].
  - apply Nat.ltb_lt in H.
    eapply Nat.lt_trans; [exact H | exact x64_check_addr_bound_lt_lim32].
  - apply Nat.ltb_lt in H. exact H.
Qed.

Fixpoint x64_run_extra_halted_check
    (tn : nat) (fuel : nat) (L : LPState) : bool :=
  match fuel with
  | O => lp_halted L
  | S f =>
      if lp_halted L then true
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | Some ins =>
            x64_step_extra_check L ins &&
            x64_run_extra_halted_check tn f (lp_execN tn L ins)
        | None => false
        end
  end.

Transparent lp_runN.

Lemma x64_run_extra_halted_check_sound :
  forall tn fuel L,
    x64_run_extra_halted_check tn fuel L = true ->
    lp_halted (lp_runN tn fuel L) = true /\
    x64_run_extra tn fuel L.
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L H.
  - cbn [x64_run_extra_halted_check] in H.
    cbn [lp_runN]. split; [exact H|exact I].
  - cbn [x64_run_extra_halted_check] in H.
    destruct (lp_halted L) eqn:Eh.
    + cbn [lp_runN]. rewrite Eh. split; [exact Eh|].
      cbn [x64_run_extra]. rewrite Eh. exact I.
    + destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { discriminate H. }
      apply andb_true_iff in H. destruct H as [Hstep Hrec].
      destruct (IH (lp_execN tn L ins) Hrec) as [HhaltTail HextraTail].
      split.
      * rewrite (lp_run_succN tn f L Eh).
        unfold lp_stepN. rewrite Hdec. exact HhaltTail.
      * cbn [x64_run_extra]. rewrite Eh, Hdec. cbn.
        split; [apply x64_step_extra_check_sound; exact Hstep |
                exact HextraTail].
Qed.

Opaque lp_runN.

(** ** Native-run non-halting prefix checker *)

Fixpoint no_halt_before_cfg (fuel : nat) (c : Config) : bool :=
  match fuel with
  | O => true
  | S f =>
      if c_halted c then false else no_halt_before_cfg f (step c)
  end.

Lemma no_halt_before_cfg_sound :
  forall n c,
    no_halt_before_cfg n c = true ->
    forall i, i < n -> c_halted (run i c) = false.
Proof.
  induction n as [|n IH]; intros c H i Hi.
  - lia.
  - cbn [no_halt_before_cfg] in H.
    destruct (c_halted c) eqn:Eh.
    + discriminate H.
    + destruct i as [|i'].
      * exact Eh.
      * cbn [run]. rewrite Eh.
        apply IH with (c := step c); [exact H | lia].
Qed.

Lemma x64_lt32_of_lt20 :
  forall n, n < 2 ^ 20 -> n < 2 ^ 32.
Proof.
  intros n H. eapply Nat.lt_le_trans; [exact H|].
  apply Nat.pow_le_mono_r; lia.
Qed.

Lemma x64_tn_bound_of_lt20 :
  forall m, m < 2 ^ 20 -> tape_lo + (2 * m + 2) <= 2 ^ 32.
Proof.
  intros m Hm.
  assert (Hle : 2 * m + 2 <= 2 ^ 20 + 2 ^ 20 + 2) by lia.
  pose proof tape_twice20_bound as Hbase.
  lia.
Qed.

Lemma x64_tn_ge264_of_ge131 :
  forall m, (131 <= m)%nat -> (264 <= 2 * m + 2)%nat.
Proof. intros m H. lia. Qed.

(** ** Loop-init state and byte-level binary-HALT predicate *)

Definition x64_embedded_loop_init
    (tn : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig)
    (Kw m : nat) : LPState :=
  lp_loop_initN tn (embed_config (lic_native_init rows c Kw) 0)
    Kw (S m) Kw.

Definition x64_ip_fixture_run
    (tn k : nat) (L : LPState) : X64IpState :=
  x64_ip_dynamic_run k fixture_prog_full
    (x64_program_bytes fixture_prog_full)
    (x64_ip_state_of_full fixture_prog_full
      (x64_full_state_of_lp tn L)).

Definition X64BinaryHaltRunN
    (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig) : Prop :=
  exists tn Kw m k X,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (Kw + m + 1 < tn)%nat /\
    (264 <= tn)%nat /\
    (tape_lo + tn <= 2 ^ 32)%nat /\
    lp_runN tn k (x64_embedded_loop_init tn rows c Kw m) = X /\
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full /\
    lp_halted X = true /\
    (lp_pc X = 98 \/ lp_pc X = 28) /\
    x86_repN tn X
      (x86_run_block k
        (x86_state_of_lp (x64_embedded_loop_init tn rows c Kw m))) /\
    x_halted
      (x86_run_block k
        (x86_state_of_lp (x64_embedded_loop_init tn rows c Kw m))) = true /\
    x86_halt_cell_nonzero
      (x86_run_block k
        (x86_state_of_lp (x64_embedded_loop_init tn rows c Kw m))) /\
    Z64FullRep tn X
      (ips_full (x64_ip_fixture_run tn k
        (x64_embedded_loop_init tn rows c Kw m))) /\
    f_halted
      (ips_full (x64_ip_fixture_run tn k
        (x64_embedded_loop_init tn rows c Kw m))) = true /\
    (f_pc
      (ips_full (x64_ip_fixture_run tn k
        (x64_embedded_loop_init tn rows c Kw m))) = 98 \/
     f_pc
      (ips_full (x64_ip_fixture_run tn k
        (x64_embedded_loop_init tn rows c Kw m))) = 28) /\
    f_out
      (ips_full (x64_ip_fixture_run tn k
        (x64_embedded_loop_init tn rows c Kw m))) =
      lp_out X /\
    ips_ip (x64_ip_fixture_run tn k
        (x64_embedded_loop_init tn rows c Kw m)) =
      x64_block_offset fixture_prog_full
        (f_pc (ips_full (x64_ip_fixture_run tn k
          (x64_embedded_loop_init tn rows c Kw m)))) /\
    x64_byte_run_trace k fixture_prog_full
      (map x64_block_bytes fixture_prog_full)
      (x64_full_state_of_lp tn
        (x64_embedded_loop_init tn rows c Kw m)) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c Kw) 0)) = true.

Theorem x64_binary_halt_of_native_check :
  forall (p : nat) (rows : list WideSourceRow)
         (c : LeftInfiniteConfig) (Kw m tn bound : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 32)%nat ->
    (tape_lo + tn <= 2 ^ 32)%nat ->
    (Kw + m + 1 < tn)%nat ->
    (264 <= tn)%nat ->
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c Kw)) = false) ->
    x64_run_extra_halted_check tn bound
      (x64_embedded_loop_init tn rows c Kw m) = true ->
    X64BinaryHaltRunN p rows c.
Proof.
  intros p rows c Kw m tn bound Hwf Hne Hlen Hok Hhalt0
    Hmpos HmKw HKw32 Htn Hsum Hge Hhaltm Hbefore Hchk.
  set (L0 := x64_embedded_loop_init tn rows c Kw m).
  destruct (embed_x86_binary_halt_pc_of_wanderN tn rows c Kw m
    Htn HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum Hge)
    as [k [X (Hrun & Hsafe & Hhalt & Hrep & HhaltX &
              HcellX & HpcL & HpcX)]].
  assert (HrunL : lp_runN tn k L0 = X).
  { unfold L0. exact Hrun. }
  assert (HsafeL : lp_run_safeN tn k L0 fixture_prog_full).
  { unfold L0. exact Hsafe. }
  assert (HSm : S m < 2 ^ 32).
  { assert (H2m : 2 * m < tn) by lia.
    assert (Htn32 : tn <= 2 ^ 32) by lia.
    lia. }
  assert (Hready : LPReadyN tn L0).
  { unfold L0, x64_embedded_loop_init.
    apply LPReadyN_lp_loop_initN. exact HSm. }
  assert (Hklt : lp_k L0 < 4).
  { unfold L0, x64_embedded_loop_init, lp_loop_initN.
    cbn [lp_k]. lia. }
  assert (HchkL : x64_run_extra_halted_check tn bound L0 = true).
  { unfold L0. exact Hchk. }
  destruct (x64_run_extra_halted_check_sound tn bound L0 HchkL)
    as [HhaltBound HextraBound].
  assert (Hhaltk : lp_halted (lp_runN tn k L0) = true).
  { rewrite HrunL. exact Hhalt. }
  assert (Hextrak : x64_run_extra tn k L0).
  { exact (x64_run_extra_halted_eq tn bound k L0
      HhaltBound HextraBound Hhaltk). }
  destruct (x64_ip_dynamic_run_state_of_lp_projection tn k L0
    fixture_prog_full fixture_x64_prog_blocks_wf
    Hready Hklt HsafeL Hextrak)
    as (_ & HrepDyn & HhaltDyn & HpcDyn & HoutDyn & HipDyn & Htrace).
  rewrite HrunL in HrepDyn, HhaltDyn, HpcDyn, HoutDyn.
  change (Z64FullRep tn X
    (ips_full (x64_ip_fixture_run tn k L0))) in HrepDyn.
  change (f_halted (ips_full (x64_ip_fixture_run tn k L0)) =
    lp_halted X) in HhaltDyn.
  change (f_pc (ips_full (x64_ip_fixture_run tn k L0)) =
    lp_pc X) in HpcDyn.
  change (f_out (ips_full (x64_ip_fixture_run tn k L0)) =
    lp_out X) in HoutDyn.
  change (ips_ip (x64_ip_fixture_run tn k L0) =
    x64_block_offset fixture_prog_full
      (f_pc (ips_full (x64_ip_fixture_run tn k L0)))) in HipDyn.
  assert (HpcDyn' :
      f_pc (ips_full (x64_ip_fixture_run tn k L0)) = 98 \/
      f_pc (ips_full (x64_ip_fixture_run tn k L0)) = 28).
  { destruct HpcL as [H98 | H28].
    - left. rewrite HpcDyn. exact H98.
    - right. rewrite HpcDyn. exact H28. }
  assert (HhaltDyn' :
      f_halted (ips_full (x64_ip_fixture_run tn k L0)) = true).
  { rewrite HhaltDyn. exact Hhalt. }
  assert (Haddr : a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c Kw) 0)) = true).
  { exact (address_halted_of_native_halt m rows c Kw Hhaltm). }
  unfold X64BinaryHaltRunN.
  exists tn, Kw, m, k, X.
  split; [exact Hmpos|].
  split; [exact HmKw|].
  split; [exact HKw32|].
  split; [exact Hsum|].
  split; [exact Hge|].
  split; [exact Htn|].
  split; [exact HrunL|].
  split; [exact HsafeL|].
  split; [exact Hhalt|].
  split; [exact HpcL|].
  split; [exact Hrep|].
  split; [exact HhaltX|].
  split; [exact HcellX|].
  split; [exact HrepDyn|].
  split; [exact HhaltDyn'|].
  split; [exact HpcDyn'|].
  split; [exact HoutDyn|].
  split; [exact HipDyn|].
  split; [exact Htrace|].
  exact Haddr.
Qed.

(** ** Concrete first source class at the x86-64 byte level *)

Definition p1_x64_tn : nat := 2 * p1_native_m + 2.

Definition p1_x64_loop0 : LPState :=
  x64_embedded_loop_init p1_x64_tn [p1_row] p1_start
    p1_native_m p1_native_m.

Definition p1_x64_bound : nat := 1000000.

Lemma p1_x64_m_ge131 : (131 <= p1_native_m)%nat.
Proof.
  unfold p1_native_m. apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1_x64_tn_bound : tape_lo + p1_x64_tn <= 2 ^ 32.
Proof.
  pose proof p1_native_m_lt20 as Hlt.
  assert (Hle : p1_x64_tn <= 2 ^ 20 + 2 ^ 20 + 2).
  { unfold p1_x64_tn. lia. }
  pose proof tape_twice20_bound as Hbase.
  lia.
Qed.

Lemma p1_x64_tn_ge264 : (264 <= p1_x64_tn)%nat.
Proof.
  pose proof p1_x64_m_ge131. unfold p1_x64_tn. lia.
Qed.

Lemma p1_x64_sum : (p1_native_m + p1_native_m + 1 < p1_x64_tn)%nat.
Proof. unfold p1_x64_tn. lia. Qed.

Lemma p1_x64_no_halt_check :
  no_halt_before_cfg p1_native_m
    (lic_native_init [p1_row] p1_start p1_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1_x64_no_halt_before :
  forall i, i < p1_native_m ->
    c_halted (run i (lic_native_init [p1_row] p1_start p1_native_m)) = false.
Proof.
  exact (no_halt_before_cfg_sound p1_native_m
    (lic_native_init [p1_row] p1_start p1_native_m)
    p1_x64_no_halt_check).
Qed.

Lemma p1_x64_check :
  x64_run_extra_halted_check p1_x64_tn p1_x64_bound
    p1_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1_x64_binary_halt :
  X64BinaryHaltRunN 1 [p1_row] p1_start.
Proof.
  apply (x64_binary_halt_of_native_check 1 [p1_row] p1_start
    p1_native_m p1_native_m p1_x64_tn p1_x64_bound
    p1_rows_wellformed p1_rows_nonempty p1_state_length
    p1_left_infinite_ok eq_refl p1_native_m_pos
    (Nat.le_refl p1_native_m) p1_native_m_lt
    p1_x64_tn_bound p1_x64_sum p1_x64_tn_ge264
    p1_native_halted p1_x64_no_halt_before).
  change (x64_run_extra_halted_check p1_x64_tn p1_x64_bound
    p1_x64_loop0 = true).
  exact p1_x64_check.
Qed.


Definition x64_check_bound : nat := 1000000.

Definition p1f_x64_tn : nat := 2 * p1f_native_m + 2.

Definition p1f_x64_loop0 : LPState :=
  x64_embedded_loop_init p1f_x64_tn p1r_rows p1f_start
    p1f_native_m p1f_native_m.

Lemma p1f_x64_m_ge131 : (131 <= p1f_native_m)%nat.
Proof.
  unfold p1f_native_m.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1f_x64_no_halt_check :
  no_halt_before_cfg p1f_native_m
    (lic_native_init p1r_rows p1f_start p1f_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1f_x64_check :
  x64_run_extra_halted_check p1f_x64_tn x64_check_bound
    p1f_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1f_x64_binary_halt :
  X64BinaryHaltRunN 1 p1r_rows p1f_start.
Proof.
  apply (x64_binary_halt_of_native_check 1 p1r_rows p1f_start
    p1f_native_m p1f_native_m p1f_x64_tn x64_check_bound
    p1r_rows_wellformed p1r_rows_nonempty p1f_state_length
    p1f_left_infinite_ok eq_refl ltac:(pose proof p1f_native_m_ge1; lia)
    (Nat.le_refl p1f_native_m)
    (x64_lt32_of_lt20 p1f_native_m p1f_native_m_lt)
    (x64_tn_bound_of_lt20 p1f_native_m p1f_native_m_lt)
    ltac:(unfold p1f_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p1f_native_m p1f_x64_m_ge131)
    p1f_native_halted
    (fun i Hi => no_halt_before_cfg_sound p1f_native_m
      (lic_native_init p1r_rows p1f_start p1f_native_m)
      p1f_x64_no_halt_check i Hi)).
  change (x64_run_extra_halted_check p1f_x64_tn x64_check_bound
    p1f_x64_loop0 = true).
  exact p1f_x64_check.
Qed.

Definition p1l_x64_tn : nat := 2 * p1l_native_m + 2.

Definition p1l_x64_loop0 : LPState :=
  x64_embedded_loop_init p1l_x64_tn p1l_rows p1l_start
    p1l_native_m p1l_native_m.

Lemma p1l_x64_m_ge131 : (131 <= p1l_native_m)%nat.
Proof.
  unfold p1l_native_m, p1l_R_clock, p1l_start_R.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1l_x64_no_halt_check :
  no_halt_before_cfg p1l_native_m
    (lic_native_init p1l_rows p1l_start p1l_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1l_x64_check :
  x64_run_extra_halted_check p1l_x64_tn x64_check_bound
    p1l_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1l_x64_binary_halt :
  X64BinaryHaltRunN 1 p1l_rows p1l_start.
Proof.
  apply (x64_binary_halt_of_native_check 1 p1l_rows p1l_start
    p1l_native_m p1l_native_m p1l_x64_tn x64_check_bound
    p1l_rows_wellformed p1l_rows_nonempty (p1l_R_state_length 0)
    (p1l_R_left_infinite_ok 0) eq_refl ltac:(pose proof p1l_native_m_ge2; lia)
    (Nat.le_refl p1l_native_m)
    (x64_lt32_of_lt20 p1l_native_m p1l_native_m_lt20)
    (x64_tn_bound_of_lt20 p1l_native_m p1l_native_m_lt20)
    ltac:(unfold p1l_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p1l_native_m p1l_x64_m_ge131)
    p1l_native_halted
    (fun i Hi => no_halt_before_cfg_sound p1l_native_m
      (lic_native_init p1l_rows p1l_start p1l_native_m)
      p1l_x64_no_halt_check i Hi)).
  change (x64_run_extra_halted_check p1l_x64_tn x64_check_bound
    p1l_x64_loop0 = true).
  exact p1l_x64_check.
Qed.

Definition p1r_x64_tn : nat := 2 * p1r_native_m + 2.

Definition p1r_x64_loop0 : LPState :=
  x64_embedded_loop_init p1r_x64_tn p1r_rows p1r_start
    p1r_native_m p1r_native_m.

Lemma p1r_x64_m_ge131 : (131 <= p1r_native_m)%nat.
Proof.
  unfold p1r_native_m.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r_x64_no_halt_check :
  no_halt_before_cfg p1r_native_m
    (lic_native_init p1r_rows p1r_start p1r_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1r_x64_check :
  x64_run_extra_halted_check p1r_x64_tn x64_check_bound
    p1r_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1r_x64_binary_halt :
  X64BinaryHaltRunN 1 p1r_rows p1r_start.
Proof.
  apply (x64_binary_halt_of_native_check 1 p1r_rows p1r_start
    p1r_native_m p1r_native_m p1r_x64_tn x64_check_bound
    p1r_rows_wellformed p1r_rows_nonempty p1r_state_length
    p1r_left_infinite_ok eq_refl ltac:(pose proof p1r_native_m_ge5; lia)
    (Nat.le_refl p1r_native_m)
    (x64_lt32_of_lt20 p1r_native_m p1r_native_m_lt20)
    (x64_tn_bound_of_lt20 p1r_native_m p1r_native_m_lt20)
    ltac:(unfold p1r_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p1r_native_m p1r_x64_m_ge131)
    p1r_native_halted
    (fun i Hi => no_halt_before_cfg_sound p1r_native_m
      (lic_native_init p1r_rows p1r_start p1r_native_m)
      p1r_x64_no_halt_check i Hi)).
  change (x64_run_extra_halted_check p1r_x64_tn x64_check_bound
    p1r_x64_loop0 = true).
  exact p1r_x64_check.
Qed.

Definition p1r3_x64_tn : nat := 2 * p1r3_native_m + 2.

Definition p1r3_x64_loop0 : LPState :=
  x64_embedded_loop_init p1r3_x64_tn p1r_rows p1r3_start
    p1r3_native_m p1r3_native_m.

Lemma p1r3_x64_m_ge131 : (131 <= p1r3_native_m)%nat.
Proof.
  unfold p1r3_native_m.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r3_x64_no_halt_check :
  no_halt_before_cfg p1r3_native_m
    (lic_native_init p1r_rows p1r3_start p1r3_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1r3_x64_check :
  x64_run_extra_halted_check p1r3_x64_tn x64_check_bound
    p1r3_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1r3_x64_binary_halt :
  X64BinaryHaltRunN 1 p1r_rows p1r3_start.
Proof.
  apply (x64_binary_halt_of_native_check 1 p1r_rows p1r3_start
    p1r3_native_m p1r3_native_m p1r3_x64_tn x64_check_bound
    p1r_rows_wellformed p1r_rows_nonempty p1r3_state_length
    p1r3_left_infinite_ok eq_refl ltac:(pose proof p1r3_native_m_ge5; lia)
    (Nat.le_refl p1r3_native_m)
    (x64_lt32_of_lt20 p1r3_native_m p1r3_native_m_lt20)
    (x64_tn_bound_of_lt20 p1r3_native_m p1r3_native_m_lt20)
    ltac:(unfold p1r3_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p1r3_native_m p1r3_x64_m_ge131)
    p1r3_native_halted
    (fun i Hi => no_halt_before_cfg_sound p1r3_native_m
      (lic_native_init p1r_rows p1r3_start p1r3_native_m)
      p1r3_x64_no_halt_check i Hi)).
  change (x64_run_extra_halted_check p1r3_x64_tn x64_check_bound
    p1r3_x64_loop0 = true).
  exact p1r3_x64_check.
Qed.

Definition p1rf_x64_tn : nat := 2 * p1rf_native_m + 2.

Definition p1rf_x64_loop0 : LPState :=
  x64_embedded_loop_init p1rf_x64_tn [p1_row] p1rf_start
    p1rf_native_m p1rf_native_m.

Lemma p1rf_x64_m_ge131 : (131 <= p1rf_native_m)%nat.
Proof.
  unfold p1rf_native_m, p1rf_R_clock, p1rf_start_R.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1rf_x64_no_halt_check :
  no_halt_before_cfg p1rf_native_m
    (lic_native_init [p1_row] p1rf_start p1rf_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1rf_x64_check :
  x64_run_extra_halted_check p1rf_x64_tn x64_check_bound
    p1rf_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1rf_x64_binary_halt :
  X64BinaryHaltRunN 1 [p1_row] p1rf_start.
Proof.
  apply (x64_binary_halt_of_native_check 1 [p1_row] p1rf_start
    p1rf_native_m p1rf_native_m p1rf_x64_tn x64_check_bound
    p1_rows_wellformed p1_rows_nonempty (p1rf_R_state_length 1)
    (p1rf_R_left_infinite_ok 1) eq_refl ltac:(pose proof p1rf_native_m_ge2; lia)
    (Nat.le_refl p1rf_native_m)
    (x64_lt32_of_lt20 p1rf_native_m p1rf_native_m_lt20)
    (x64_tn_bound_of_lt20 p1rf_native_m p1rf_native_m_lt20)
    ltac:(unfold p1rf_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p1rf_native_m p1rf_x64_m_ge131)
    p1rf_native_halted
    (fun i Hi => no_halt_before_cfg_sound p1rf_native_m
      (lic_native_init [p1_row] p1rf_start p1rf_native_m)
      p1rf_x64_no_halt_check i Hi)).
  change (x64_run_extra_halted_check p1rf_x64_tn x64_check_bound
    p1rf_x64_loop0 = true).
  exact p1rf_x64_check.
Qed.

Definition p1w_x64_tn : nat := 2 * p1w_native_m + 2.

Definition p1w_x64_loop0 : LPState :=
  x64_embedded_loop_init p1w_x64_tn p1w_rows p1w_start
    p1w_native_m p1w_native_m.

Lemma p1w_x64_m_ge131 : (131 <= p1w_native_m)%nat.
Proof.
  unfold p1w_native_m, p1w_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1w_x64_no_halt_check :
  no_halt_before_cfg p1w_native_m
    (lic_native_init p1w_rows p1w_start p1w_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1w_x64_check :
  x64_run_extra_halted_check p1w_x64_tn x64_check_bound
    p1w_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p1w_x64_binary_halt :
  X64BinaryHaltRunN 1 p1w_rows p1w_start.
Proof.
  apply (x64_binary_halt_of_native_check 1 p1w_rows p1w_start
    p1w_native_m p1w_native_m p1w_x64_tn x64_check_bound
    p1w_rows_wellformed p1w_rows_nonempty p1w_state_length
    p1w_left_infinite_ok eq_refl ltac:(pose proof p1w_native_m_ge3; lia)
    (Nat.le_refl p1w_native_m)
    (x64_lt32_of_lt20 p1w_native_m p1w_native_m_lt20)
    (x64_tn_bound_of_lt20 p1w_native_m p1w_native_m_lt20)
    ltac:(unfold p1w_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p1w_native_m p1w_x64_m_ge131)
    p1w_native_halted
    (fun i Hi => no_halt_before_cfg_sound p1w_native_m
      (lic_native_init p1w_rows p1w_start p1w_native_m)
      p1w_x64_no_halt_check i Hi)).
  change (x64_run_extra_halted_check p1w_x64_tn x64_check_bound
    p1w_x64_loop0 = true).
  exact p1w_x64_check.
Qed.

Definition p2_x64_tn : nat := 2 * p2_native_m + 2.

Definition p2_x64_loop0 : LPState :=
  x64_embedded_loop_init p2_x64_tn p2_rows p2_start
    p2_native_m p2_native_m.

Lemma p2_x64_m_ge131 : (131 <= p2_native_m)%nat.
Proof.
  unfold p2_native_m, p2_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p2_x64_no_halt_check :
  no_halt_before_cfg p2_native_m
    (lic_native_init p2_rows p2_start p2_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p2_x64_check :
  x64_run_extra_halted_check p2_x64_tn x64_check_bound
    p2_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p2_x64_binary_halt :
  X64BinaryHaltRunN 2 p2_rows p2_start.
Proof.
  apply (x64_binary_halt_of_native_check 2 p2_rows p2_start
    p2_native_m p2_native_m p2_x64_tn x64_check_bound
    p2_rows_wellformed p2_rows_nonempty p2_state_length
    p2_left_infinite_ok eq_refl ltac:(pose proof p2_native_m_pos; lia)
    (Nat.le_refl p2_native_m)
    (x64_lt32_of_lt20 p2_native_m p2_native_m_lt20)
    (x64_tn_bound_of_lt20 p2_native_m p2_native_m_lt20)
    ltac:(unfold p2_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p2_native_m p2_x64_m_ge131)
    p2_native_halted
    (fun i Hi => no_halt_before_cfg_sound p2_native_m
      (lic_native_init p2_rows p2_start p2_native_m)
      p2_x64_no_halt_check i Hi)).
  change (x64_run_extra_halted_check p2_x64_tn x64_check_bound
    p2_x64_loop0 = true).
  exact p2_x64_check.
Qed.

Definition p2r_x64_tn : nat := 2 * p2r_native_m + 2.

Definition p2r_x64_loop0 : LPState :=
  x64_embedded_loop_init p2r_x64_tn p2r_rows p2r_start
    p2r_native_m p2r_native_m.

Lemma p2r_x64_m_ge131 : (131 <= p2r_native_m)%nat.
Proof.
  unfold p2r_native_m, p2r_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p2r_x64_no_halt_check :
  no_halt_before_cfg p2r_native_m
    (lic_native_init p2r_rows p2r_start p2r_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p2r_x64_check :
  x64_run_extra_halted_check p2r_x64_tn x64_check_bound
    p2r_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p2r_x64_binary_halt :
  X64BinaryHaltRunN 2 p2r_rows p2r_start.
Proof.
  apply (x64_binary_halt_of_native_check 2 p2r_rows p2r_start
    p2r_native_m p2r_native_m p2r_x64_tn x64_check_bound
    p2r_rows_wellformed p2r_rows_nonempty p2r_state_length
    p2r_left_infinite_ok eq_refl ltac:(pose proof p2r_native_m_ge4; lia)
    (Nat.le_refl p2r_native_m)
    (x64_lt32_of_lt20 p2r_native_m p2r_native_m_lt20)
    (x64_tn_bound_of_lt20 p2r_native_m p2r_native_m_lt20)
    ltac:(unfold p2r_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p2r_native_m p2r_x64_m_ge131)
    p2r_native_halted
    (fun i Hi => no_halt_before_cfg_sound p2r_native_m
      (lic_native_init p2r_rows p2r_start p2r_native_m)
      p2r_x64_no_halt_check i Hi)).
  change (x64_run_extra_halted_check p2r_x64_tn x64_check_bound
    p2r_x64_loop0 = true).
  exact p2r_x64_check.
Qed.

Definition p2s_x64_tn : nat := 2 * p2s_native_m + 2.

Definition p2s_x64_loop0 : LPState :=
  x64_embedded_loop_init p2s_x64_tn p2_rows p2s_start
    p2s_native_m p2s_native_m.

Lemma p2s_x64_m_ge131 : (131 <= p2s_native_m)%nat.
Proof.
  unfold p2s_native_m, p2s_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p2s_x64_no_halt_check :
  no_halt_before_cfg p2s_native_m
    (lic_native_init p2_rows p2s_start p2s_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p2s_x64_check :
  x64_run_extra_halted_check p2s_x64_tn x64_check_bound
    p2s_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p2s_x64_binary_halt :
  X64BinaryHaltRunN 2 p2_rows p2s_start.
Proof.
  apply (x64_binary_halt_of_native_check 2 p2_rows p2s_start
    p2s_native_m p2s_native_m p2s_x64_tn x64_check_bound
    p2_rows_wellformed p2_rows_nonempty p2s_state_length
    p2s_left_infinite_ok eq_refl ltac:(pose proof p2s_native_m_ge2; lia)
    (Nat.le_refl p2s_native_m)
    (x64_lt32_of_lt20 p2s_native_m p2s_native_m_lt20)
    (x64_tn_bound_of_lt20 p2s_native_m p2s_native_m_lt20)
    ltac:(unfold p2s_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p2s_native_m p2s_x64_m_ge131)
    p2s_native_halted
    (fun i Hi => no_halt_before_cfg_sound p2s_native_m
      (lic_native_init p2_rows p2s_start p2s_native_m)
      p2s_x64_no_halt_check i Hi)).
  change (x64_run_extra_halted_check p2s_x64_tn x64_check_bound
    p2s_x64_loop0 = true).
  exact p2s_x64_check.
Qed.

Definition p3r_x64_tn : nat := 2 * p3r_native_m + 2.

Definition p3r_x64_loop0 : LPState :=
  x64_embedded_loop_init p3r_x64_tn p3r_rows p3r_start
    p3r_native_m p3r_native_m.

Lemma p3r_x64_m_ge131 : (131 <= p3r_native_m)%nat.
Proof.
  unfold p3r_native_m, p3r_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p3r_x64_no_halt_check :
  no_halt_before_cfg p3r_native_m
    (lic_native_init p3r_rows p3r_start p3r_native_m) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p3r_x64_check :
  x64_run_extra_halted_check p3r_x64_tn x64_check_bound
    p3r_x64_loop0 = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p3r_x64_binary_halt :
  X64BinaryHaltRunN 3 p3r_rows p3r_start.
Proof.
  apply (x64_binary_halt_of_native_check 3 p3r_rows p3r_start
    p3r_native_m p3r_native_m p3r_x64_tn x64_check_bound
    p3r_rows_wellformed p3r_rows_nonempty p3r_state_length
    p3r_left_infinite_ok eq_refl ltac:(pose proof p3r_native_m_ge3; lia)
    (Nat.le_refl p3r_native_m)
    (x64_lt32_of_lt20 p3r_native_m p3r_native_m_lt20)
    (x64_tn_bound_of_lt20 p3r_native_m p3r_native_m_lt20)
    ltac:(unfold p3r_x64_tn; lia)
    (x64_tn_ge264_of_ge131 p3r_native_m p3r_x64_m_ge131)
    p3r_native_halted
    (fun i Hi => no_halt_before_cfg_sound p3r_native_m
      (lic_native_init p3r_rows p3r_start p3r_native_m)
      p3r_x64_no_halt_check i Hi)).
  change (x64_run_extra_halted_check p3r_x64_tn x64_check_bound
    p3r_x64_loop0 = true).
  exact p3r_x64_check.
Qed.
Print Assumptions x64_check_addr_bound_lt_lim32.
Print Assumptions x64_step_extra_check_sound.
Print Assumptions x64_run_extra_halted_check_sound.
Print Assumptions no_halt_before_cfg_sound.
Print Assumptions x64_lt32_of_lt20.
Print Assumptions x64_tn_bound_of_lt20.
Print Assumptions x64_tn_ge264_of_ge131.
Print Assumptions x64_binary_halt_of_native_check.
Print Assumptions p1_x64_m_ge131.
Print Assumptions p1_x64_tn_bound.
Print Assumptions p1_x64_tn_ge264.
Print Assumptions p1_x64_sum.
Print Assumptions p1_x64_no_halt_check.
Print Assumptions p1_x64_no_halt_before.
Print Assumptions p1_x64_check.
Print Assumptions p1_x64_binary_halt.
Print Assumptions p1f_x64_m_ge131.
Print Assumptions p1f_x64_no_halt_check.
Print Assumptions p1f_x64_check.
Print Assumptions p1f_x64_binary_halt.
Print Assumptions p1l_x64_m_ge131.
Print Assumptions p1l_x64_no_halt_check.
Print Assumptions p1l_x64_check.
Print Assumptions p1l_x64_binary_halt.
Print Assumptions p1r_x64_m_ge131.
Print Assumptions p1r_x64_no_halt_check.
Print Assumptions p1r_x64_check.
Print Assumptions p1r_x64_binary_halt.
Print Assumptions p1r3_x64_m_ge131.
Print Assumptions p1r3_x64_no_halt_check.
Print Assumptions p1r3_x64_check.
Print Assumptions p1r3_x64_binary_halt.
Print Assumptions p1rf_x64_m_ge131.
Print Assumptions p1rf_x64_no_halt_check.
Print Assumptions p1rf_x64_check.
Print Assumptions p1rf_x64_binary_halt.
Print Assumptions p1w_x64_m_ge131.
Print Assumptions p1w_x64_no_halt_check.
Print Assumptions p1w_x64_check.
Print Assumptions p1w_x64_binary_halt.
Print Assumptions p2_x64_m_ge131.
Print Assumptions p2_x64_no_halt_check.
Print Assumptions p2_x64_check.
Print Assumptions p2_x64_binary_halt.
Print Assumptions p2r_x64_m_ge131.
Print Assumptions p2r_x64_no_halt_check.
Print Assumptions p2r_x64_check.
Print Assumptions p2r_x64_binary_halt.
Print Assumptions p2s_x64_m_ge131.
Print Assumptions p2s_x64_no_halt_check.
Print Assumptions p2s_x64_check.
Print Assumptions p2s_x64_binary_halt.
Print Assumptions p3r_x64_m_ge131.
Print Assumptions p3r_x64_no_halt_check.
Print Assumptions p3r_x64_check.
Print Assumptions p3r_x64_binary_halt.
