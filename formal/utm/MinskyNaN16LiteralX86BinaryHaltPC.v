(** * Final halted x86 PC projection for binary HALT

    Strengthens the binary-HALT witnesses with the final program counter:
    a completed run ends at pc 28 (PASS HALT) or pc 98 (FAIL HALT), both
    in the literal state and in the refined x86 block state. *)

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
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Initial MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX86LoopHalt MinskyNaN16LiteralX86MainExit
  MinskyNaN16LiteralX86PutsHalt MinskyNaN16LiteralX86MainHalt
  MinskyNaN16LiteralX86MainPrefix MinskyNaN16LiteralX86MainCompare
  MinskyNaN16LiteralX86MainArith MinskyNaN16LiteralX86MainTest
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralX86AlwaysRight
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralWanderN
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyBookRawBuffer
  MinskyLeftInfiniteClockRun MinskyWideSource
  MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Lemma x86_repN_x_pc :
  forall tn L st,
    x86_repN tn L st -> x_pc st = lp_pc L.
Proof.
  intros tn L st H. destruct H as [Hpc _]. exact Hpc.
Qed.

Lemma main_exit_paths_haltsN_pc :
  forall tn L,
    (lp_pc L = 96 \/ lp_pc L = 26) ->
    lp_halted L = false ->
    List.length (lp_reg L) = 16 ->
    CodeOKmN tn (lp_mem L) ->
    MemP_wfN tn (lp_mem L) ->
    lget_regN (lp_reg L) 0 = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    (payload_at tn L 4359 < 256)%N ->
    (payload_at tn L 4352 < 256)%N ->
    (payload_at tn L action_halt_addr <> 0%N) ->
    exists k Y,
      lp_runN tn k L = Y /\
      lp_run_safeN tn k L fixture_prog_full /\
      lp_halted Y = true /\
      lp_mem Y = lp_mem L /\
      (payload_at tn Y action_halt_addr <> 0%N) /\
      (lp_pc Y = 98 \/ lp_pc Y = 28).
Proof.
  intros tn L HpcCase Hhalt Hlen Hcode Hwf Hr0 Hr13 Hpay9 Hpay2 Hcell.
  destruct HpcCase as [Hpc96 | Hpc26].
  - destruct (mov1_call84_haltsN tn L 96 4359 Hpc96
      ltac:(left; split; reflexivity) Hhalt Hlen Hcode Hwf Hr0 Hr13
      Hpay9 Hcell) as [k [Y Hrest]].
    destruct Hrest as (Hrun & Hsafe & HhaltY & HpcY & HmemY & HcellY).
    exists k, Y.
    split; [exact Hrun|].
    split; [exact Hsafe|].
    split; [exact HhaltY|].
    split; [exact HmemY|].
    split; [exact HcellY|].
    left. exact HpcY.
  - destruct (mov1_call84_haltsN tn L 26 4352 Hpc26
      ltac:(right; split; reflexivity) Hhalt Hlen Hcode Hwf Hr0 Hr13
      Hpay2 Hcell) as [k [Y Hrest]].
    destruct Hrest as (Hrun & Hsafe & HhaltY & HpcY & HmemY & HcellY).
    exists k, Y.
    split; [exact Hrun|].
    split; [exact Hsafe|].
    split; [exact HhaltY|].
    split; [exact HmemY|].
    split; [exact HcellY|].
    right. exact HpcY.
Qed.

Theorem main_from_halted_frameN_pc :
  forall tn X c Kw head,
    HaltedFrameN tn X c Kw 1 head ->
    word_payload (mem_getN tn (lp_mem X) 103) = N.of_nat 7 ->
    WindowTapeWN tn (lp_mem X) c Kw tn ->
    (forall z, a_tape c z < 8) ->
    264 <= tn ->
    exists k Z,
      lp_runN tn k X = Z /\
      lp_run_safeN tn k X fixture_prog_full /\
      lp_halted Z = true /\
      lp_mem Z = lp_mem X /\
      word_payload (mem_getN tn (lp_mem Z) action_halt_addr) <> 0%N /\
      (lp_pc Z = 98 \/ lp_pc Z = 28).
Proof.
  intros tn X c Kw head Hfr Hp103 Hwin Hsym Hltn.
  destruct (haltedframe_exit_runN tn X c Kw head Hfr Hp103)
    as [Y [Hrun1 [Hsafe1 [HpcY [HhaltY [Hmem1 [Hlen1 [Hcode1 [Hwf1 [Hr0Y Hr13Y]]]]]]]]]].
  assert (HmainY : MainInvN tn Y).
  { constructor.
    - exact HhaltY.
    - exact Hlen1.
    - exact Hcode1.
    - exact Hwf1.
    - exact Hr0Y.
    - exact Hr13Y. }
  assert (HcellY :
      word_payload (mem_getN tn (lp_mem Y) action_halt_addr) <> 0%N).
  { rewrite Hmem1. exact (hfn_p102 Hfr). }
  destruct (main_pc7_to_exitN tn Y HpcY HmainY HcellY)
    as [k2 [Z [Hrun2 [Hsafe2 [HpcZ [Hmem2 [HmainZ HcellZ]]]]]]].
  assert (HmemZX : lp_mem Z = lp_mem X).
  { rewrite Hmem2, Hmem1. reflexivity. }
  assert (Hpay4359 : (payload_at tn Z 4359 < 256)%N).
  { unfold payload_at. rewrite HmemZX.
    change (word_payload (mem_getN tn (lp_mem X) (tape_lo + 263)) < 256)%N.
    rewrite (Hwin 263 ltac:(lia)).
    apply N_of_nat_lt256_of_lt8. exact (Hsym _). }
  assert (Hpay4352 : (payload_at tn Z 4352 < 256)%N).
  { unfold payload_at. rewrite HmemZX.
    change (word_payload (mem_getN tn (lp_mem X) (tape_lo + 256)) < 256)%N.
    rewrite (Hwin 256 ltac:(lia)).
    apply N_of_nat_lt256_of_lt8. exact (Hsym _). }
  assert (HcellZat : payload_at tn Z action_halt_addr <> 0%N).
  { unfold payload_at. exact HcellZ. }
  destruct (main_exit_paths_haltsN_pc tn Z HpcZ
    (minv_halted HmainZ) (minv_len HmainZ) (minv_code HmainZ)
    (minv_wf HmainZ) (minv_r0 HmainZ) (minv_r13 HmainZ)
    Hpay4359 Hpay4352 HcellZat)
    as [k3 [W [Hrun3 [Hsafe3 [HhaltW [Hmem3 [HcellW HpcW]]]]]]].
  assert (Hrun12 : lp_runN tn (4 + k2) X = Z).
  { exact (lp_runN_append_eq tn 4 k2 X Y Z Hrun1 (minv_halted HmainY) Hrun2). }
  assert (HrunAll : lp_runN tn (4 + k2 + k3) X = W).
  { exact (lp_runN_append_eq tn (4 + k2) k3 X Z W
      Hrun12 (minv_halted HmainZ) Hrun3). }
  assert (Hsafe12 : lp_run_safeN tn (4 + k2) X fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 4 k2 X Y fixture_prog_full
      Hrun1 Hsafe1 Hsafe2). }
  assert (HsafeAll : lp_run_safeN tn (4 + k2 + k3) X fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn (4 + k2) k3 X Z fixture_prog_full
      Hrun12 Hsafe12 Hsafe3). }
  assert (HmemWX : lp_mem W = lp_mem X).
  { rewrite Hmem3, HmemZX. reflexivity. }
  assert (HcellWX :
      word_payload (mem_getN tn (lp_mem W) action_halt_addr) <> 0%N).
  { unfold payload_at in *. exact HcellW. }
  exists (4 + k2 + k3), W.
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact HhaltW|].
  split; [exact HmemWX|].
  split; [exact HcellWX|exact HpcW].
Qed.

Theorem lp_loop_init_binary_haltN_pc :
  forall tn rows c0 Kw m k1 X1 c head,
    (S m < 2 ^ 32)%nat ->
    lp_runN tn k1
      (lp_loop_initN tn
        (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw) = X1 ->
    lp_run_safeN tn k1
      (lp_loop_initN tn
        (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw)
      fixture_prog_full ->
    HaltedFrameN tn X1 c Kw 1 head ->
    word_payload (mem_getN tn (lp_mem X1) 103) = N.of_nat 7 ->
    WindowTapeWN tn (lp_mem X1) c Kw tn ->
    (forall z, a_tape c z < 8) ->
    264 <= tn ->
    exists k X,
      lp_runN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw) = X /\
      lp_run_safeN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw)
        fixture_prog_full /\
      lp_halted X = true /\
      x86_repN tn X
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) /\
      x_halted
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) = true /\
      x86_halt_cell_nonzero
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) /\
      (lp_pc X = 98 \/ lp_pc X = 28) /\
      (x_pc
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) = 98 \/
       x_pc
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) = 28).
Proof.
  intros tn rows c0 Kw m k1 X1 c head Hmlt Hrun1 Hsafe1 Hfr Hp103 Hwin Hsym Hltn.
  destruct (main_from_halted_frameN_pc tn X1 c Kw head Hfr Hp103 Hwin Hsym Hltn)
    as [k2 [Z [Hrun2 [Hsafe2 [HhaltZ [HmemZ [HcellZ HpcZ]]]]]]].
  set (L0 := lp_loop_initN tn
    (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw).
  assert (HrunAll : lp_runN tn (k1 + k2) L0 = Z).
  { unfold L0.
    exact (lp_runN_append_eq tn k1 k2 L0 X1 Z Hrun1 (hfn_halted Hfr) Hrun2). }
  assert (HsafeAll : lp_run_safeN tn (k1 + k2) L0 fixture_prog_full).
  { unfold L0.
    exact (lp_run_safeN_append_eq tn k1 k2 L0 X1 fixture_prog_full
      Hrun1 Hsafe1 Hsafe2). }
  assert (Hready0 : LPReadyN tn L0).
  { unfold L0. apply LPReadyN_lp_loop_initN. exact Hmlt. }
  assert (Hrep0 : x86_repN tn L0 (x86_state_of_lp L0)).
  { apply x86_repN_state_of_lp.
    - exact (lpr_len tn L0 Hready0).
    - exact (lpr_regs tn L0 Hready0).
    - unfold L0, lp_loop_initN. cbn [lp_k]. lia.
    - exact (lpr_wf tn L0 Hready0). }
  destruct (x86_run_block_refines_of_ready_safeN tn (k1 + k2) L0
    (x86_state_of_lp L0) fixture_prog_full Hrep0 Hready0 HsafeAll)
    as [HrepZ HreadyZ].
  rewrite HrunAll in HrepZ, HreadyZ.
  assert (HhaltX : x_halted
      (x86_run_block (k1 + k2) (x86_state_of_lp L0)) = true).
  { rewrite (x86_run_block_halted_of_ready_safeN tn (k1 + k2) L0
      (x86_state_of_lp L0) fixture_prog_full Hrep0 Hready0 HsafeAll).
    rewrite HrunAll. exact HhaltZ. }
  assert (HcellX : x86_halt_cell_nonzero
      (x86_run_block (k1 + k2) (x86_state_of_lp L0))).
  { apply (proj2 (x86_repN_halt_cell tn Z
      (x86_run_block (k1 + k2) (x86_state_of_lp L0))
      HrepZ (lpr_words tn Z HreadyZ))).
    exact HcellZ. }
  assert (Hxpc : x_pc (x86_run_block (k1 + k2) (x86_state_of_lp L0)) =
      lp_pc Z).
  { exact (x86_repN_x_pc tn Z
      (x86_run_block (k1 + k2) (x86_state_of_lp L0)) HrepZ). }
  assert (HpcX : x_pc (x86_run_block (k1 + k2) (x86_state_of_lp L0)) = 98 \/
      x_pc (x86_run_block (k1 + k2) (x86_state_of_lp L0)) = 28).
  { rewrite Hxpc. exact HpcZ. }
  exists (k1 + k2), Z.
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact HhaltZ|].
  split; [exact HrepZ|].
  split; [exact HhaltX|].
  split; [exact HcellX|].
  split; [exact HpcZ|exact HpcX].
Qed.

Theorem embed_x86_binary_halt_pc_of_head_boundsN :
  forall tn rows c0 Kw m,
    tape_lo + tn <= 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (S m < 2 ^ 32)%nat ->
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw) ->
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
          (embed_config (lic_native_init rows c0 Kw) 0)) Kw + 1 < tn) ->
    264 <= tn ->
    exists k X,
      lp_runN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw) = X /\
      lp_run_safeN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw)
        fixture_prog_full /\
      lp_halted X = true /\
      x86_repN tn X
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) /\
      x_halted
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) = true /\
      x86_halt_cell_nonzero
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) /\
      (lp_pc X = 98 \/ lp_pc X = 28) /\
      (x_pc
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) = 98 \/
       x_pc
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) = 28).
Proof.
  intros tn rows c0 Kw m Htn Hhalt0 Hhaltm Hbefore Hmpos Hmlt Hlower Hupper Hltn.
  destruct (embed_x86_halt_cell_of_head_boundsN tn rows c0 Kw m
    Htn Hhalt0 Hhaltm Hbefore Hmpos Hmlt Hlower Hupper)
    as [k1 [X1 [Hrun1 [Hfr [Hsafe1 [Hwin [Hsym [Hp103 [Hrep1 Hcell1]]]]]]]]].
  destruct (lp_loop_init_binary_haltN_pc tn rows c0 Kw m k1 X1
    (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0))
    (head_of (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) Kw)
    Hmlt Hrun1 Hsafe1 Hfr Hp103 Hwin Hsym Hltn)
    as [k [X [Hrun [Hsafe [Hhalt [Hrep [HhaltX [HcellX [HpcL HpcX]]]]]]]]].
  exists k, X.
  split; [exact Hrun|].
  split; [exact Hsafe|].
  split; [exact Hhalt|].
  split; [exact Hrep|].
  split; [exact HhaltX|].
  split; [exact HcellX|].
  split; [exact HpcL|exact HpcX].
Qed.

Theorem embed_x86_binary_halt_pc_of_wanderN :
  forall tn rows c0 Kw m,
    tape_lo + tn <= 2 ^ 32 ->
    Kw < 2 ^ 32 ->
    lic_halted c0 = false ->
    c_halted (run m (lic_native_init rows c0 Kw)) = true ->
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    Kw + m + 1 < tn ->
    264 <= tn ->
    exists k X,
      lp_runN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw) = X /\
      lp_run_safeN tn k
        (lp_loop_initN tn
          (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw)
        fixture_prog_full /\
      lp_halted X = true /\
      x86_repN tn X
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) /\
      x_halted
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) = true /\
      x86_halt_cell_nonzero
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) /\
      (lp_pc X = 98 \/ lp_pc X = 28) /\
      (x_pc
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) = 98 \/
       x_pc
        (x86_run_block k
          (x86_state_of_lp
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0) Kw (S m) Kw))) = 28).
Proof.
  intros tn rows c0 Kw m Htn HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum Hltn.
  destruct (embed_x86_halt_cell_of_wanderN tn rows c0 Kw m
    Htn HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hsum)
    as [k1 [X1 [Hrun1 [Hfr [Hsafe1 [Hwin [Hsym [Hp103 [Hrep1 Hcell1]]]]]]]]].
  assert (Hmlt : S m < 2 ^ 32).
  { unfold tape_lo in Htn. lia. }
  destruct (lp_loop_init_binary_haltN_pc tn rows c0 Kw m k1 X1
    (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0))
    (head_of (address_run m address_step_indexed
      (embed_config (lic_native_init rows c0 Kw) 0)) Kw)
    Hmlt Hrun1 Hsafe1 Hfr Hp103 Hwin Hsym Hltn)
    as [k [X [Hrun [Hsafe [Hhalt [Hrep [HhaltX [HcellX [HpcL HpcX]]]]]]]]].
  exists k, X.
  split; [exact Hrun|].
  split; [exact Hsafe|].
  split; [exact Hhalt|].
  split; [exact Hrep|].
  split; [exact HhaltX|].
  split; [exact HcellX|].
  split; [exact HpcL|exact HpcX].
Qed.

Theorem nan0s_unified_image_x86_binary_halt_pc_iffN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (forall Kw m, (m <= Kw)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      tape_lo + Kw + m + 2 <= 2 ^ 32) ->
    (left_infinite_eventually_halts rows c0 <->
     exists tn Kw m k,
       (1 <= m)%nat /\
       (m <= Kw)%nat /\
       (Kw < 2 ^ 32)%nat /\
       (Kw + m + 1 < tn)%nat /\
       (264 <= tn)%nat /\
       (tape_lo + tn <= 2 ^ 32)%nat /\
       x86_repN tn
         (lp_runN tn k
           (lp_loop_initN tn
             (embed_config (lic_native_init rows c0 Kw) 0)
             Kw (S m) Kw))
         (x86_run_block k
           (x86_state_of_lp
             (lp_loop_initN tn
               (embed_config (lic_native_init rows c0 Kw) 0)
               Kw (S m) Kw))) /\
       x_halted
         (x86_run_block k
           (x86_state_of_lp
             (lp_loop_initN tn
               (embed_config (lic_native_init rows c0 Kw) 0)
               Kw (S m) Kw))) = true /\
       x86_halt_cell_nonzero
         (x86_run_block k
           (x86_state_of_lp
             (lp_loop_initN tn
               (embed_config (lic_native_init rows c0 Kw) 0)
               Kw (S m) Kw))) /\
       a_halted (address_run m address_step_indexed
         (embed_config (lic_native_init rows c0 Kw) 0)) = true /\
       (lp_pc
          (lp_runN tn k
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0)
              Kw (S m) Kw)) = 98 \/
        lp_pc
          (lp_runN tn k
            (lp_loop_initN tn
              (embed_config (lic_native_init rows c0 Kw) 0)
              Kw (S m) Kw)) = 28) /\
       (x_pc
          (x86_run_block k
            (x86_state_of_lp
              (lp_loop_initN tn
                (embed_config (lic_native_init rows c0 Kw) 0)
                Kw (S m) Kw))) = 98 \/
        x_pc
          (x86_run_block k
            (x86_state_of_lp
              (lp_loop_initN tn
                (embed_config (lic_native_init rows c0 Kw) 0)
                Kw (S m) Kw))) = 28)).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hbound.
  split.
  - intros Hsrc.
    destruct (embed_lic_exists_minimal_halted p rows c0 Hwf Hne Hlen Hok
      Hhalt0 Hsrc) as [Kw [m [HmKw [Hmpos [Hhaltm [HnotHaltm Hbefore]]]]]].
    pose proof (Hbound Kw m HmKw Hhaltm Hbefore) as Hsum32.
    assert (HKw32 : Kw < 2 ^ 32) by (unfold tape_lo in Hsum32; lia).
    assert (Hexist : exists tn, (Kw + m + 1 < tn)%nat /\
        (264 <= tn)%nat /\ tape_lo + tn <= 2 ^ 32).
    { destruct (le_lt_dec (Kw + m + 2) 264) as [Hsmall | Hbig].
      - exists 264. split; [lia|]. split;
          [exact (Nat.le_refl 264) |
           eapply Nat.le_trans; [|exact tape_lo_512_bound]; lia].
      - exists (Kw + m + 2). split; [lia|]. split; [lia|].
        change (tape_lo + (Kw + m + 2) <= 2 ^ 32). lia. }
    destruct Hexist as [tn [Hmun [Hltn Htape_le]]].
    destruct (embed_x86_binary_halt_pc_of_wanderN tn rows c0 Kw m
      Htape_le HKw32 Hhalt0 Hhaltm Hbefore Hmpos HmKw Hmun Hltn)
      as [k [X [Hrun [Hsafe [HhaltL [Hrep [HhaltX [HcellX [HpcL HpcX]]]]]]]]].
    exists tn, Kw, m, k.
    split; [exact Hmpos|].
    split; [exact HmKw|].
    split; [exact HKw32|].
    split; [exact Hmun|].
    split; [exact Hltn|].
    split; [exact Htape_le|].
    split; [rewrite Hrun; exact Hrep|].
    split; [exact HhaltX|].
    split; [exact HcellX|].
    split; [exact (address_halted_of_native_halt m rows c0 Kw Hhaltm)|].
    split; [rewrite Hrun; exact HpcL|exact HpcX].
  - intros [tn [Kw [m [k Hrest]]]].
    destruct Hrest as (_ & HmKw & _ & _ & _ & _ & _ & _ & _ & Haddr & _ & _).
    assert (HcfgRun : c_halted (run m
        (lic_native_init rows c0 Kw)) = true).
    { pose proof (every_zipper_run_has_address_refinement m
        (lic_native_init rows c0 Kw) 0) as Hbis.
      destruct Hbis as [_ [Hh_m _]].
      rewrite Hh_m. exact Haddr. }
    apply (proj2 (lic_lifted_halting_equivalence p rows c0
      Hwf Hne Hlen Hok)).
    exists Kw, m. split; [exact HmKw|].
    unfold lic_native_init in HcfgRun. exact HcfgRun.
Qed.

Theorem always_right_x86_binary_halt_pc_512N :
  exists k,
    x86_repN 512
      (lp_runN 512 k
        (lp_loop_initN 512 always_right_loop_cfg 128 528 128))
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN 512 always_right_loop_cfg 128 528 128))) /\
    x_halted
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN 512 always_right_loop_cfg 128 528 128))) = true /\
    x86_halt_cell_nonzero
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN 512 always_right_loop_cfg 128 528 128))) /\
    (x_pc
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN 512 always_right_loop_cfg 128 528 128))) = 98 \/
     x_pc
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN 512 always_right_loop_cfg 128 528 128))) = 28).
Proof.
  unfold always_right_loop_cfg.
  assert (Htn : tape_lo + 512 <= 2 ^ 32) by exact tape_lo_512_bound.
  assert (Hmlt : S 527 < 2 ^ 32).
  { apply Nat.lt_le_trans with (m := 2 ^ 10);
      [apply Nat.ltb_lt; vm_compute; reflexivity |
       apply Nat.pow_le_mono_r; lia]. }
  destruct (embed_x86_binary_halt_pc_of_head_boundsN 512 always_right_rows
    lic_always_right_start 128 527
    Htn eq_refl always_right_cfg_halted_527
    always_right_cfg_not_halted_before ltac:(lia) Hmlt
    ltac:(intros i Hi; destruct (always_right_head_bounds_512 i ltac:(lia)) as [B1 _]; exact B1)
    ltac:(intros i Hi; destruct (always_right_head_bounds_512 i Hi) as [_ B2]; exact B2)
    ltac:(lia))
    as [k [X [Hrun [Hsafe [HhaltL [Hrep [HhaltX [HcellX [HpcL HpcX]]]]]]]]].
  exists k.
  split; [rewrite Hrun; exact Hrep|].
  split; [exact HhaltX|].
  split; [exact HcellX|exact HpcX].
Qed.

Print Assumptions x86_repN_x_pc.
Print Assumptions main_exit_paths_haltsN_pc.
Print Assumptions main_from_halted_frameN_pc.
Print Assumptions lp_loop_init_binary_haltN_pc.
Print Assumptions embed_x86_binary_halt_pc_of_head_boundsN.
Print Assumptions embed_x86_binary_halt_pc_of_wanderN.
Print Assumptions nan0s_unified_image_x86_binary_halt_pc_iffN.
Print Assumptions always_right_x86_binary_halt_pc_512N.
