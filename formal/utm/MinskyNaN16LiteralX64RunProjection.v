(** * x86-64 run projections and byte-IP invariants

    Completes the generic bridge from a safe literal run to the x86-64
    driver and dynamic byte-IP loop, and projects the full x86-64 final
    state of the concrete [N = 256] fixture.  The generic theorems expose
    the halted flag, guest PC, output string and byte IP alongside the
    [Z64FullRep] refinement; the byte-IP invariant identifies the dynamic
    loop's instruction pointer with the flat block offset of the current
    guest PC. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralPuts
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86IpConcrete
  MinskyNaN16LiteralX86FullRun MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralRun MinskyNaN16Action.

Open Scope nat_scope.

(** The [Opaque] declarations in [MinskyNaN16LiteralX86FullRun.v] are
    module-scoped, but restore transparency locally for the run
    induction below. *)
Transparent lp_runN.

(** ** Generic x86-64 initial byte-IP state *)

Definition x64_ip_state_of_full
    (prog : list InstrP) (s : X64FullState) : X64IpState :=
  {| ips_full := s;
     ips_ip := x64_block_offset prog (f_pc s) |}.

Lemma x64_ip_dynamic_run_ip_offset :
  forall fuel prog bytes st,
    ips_ip st = x64_block_offset prog (f_pc (ips_full st)) ->
    ips_ip (x64_ip_dynamic_run fuel prog bytes st) =
    x64_block_offset prog
      (f_pc (ips_full (x64_ip_dynamic_run fuel prog bytes st))).
Proof.
  induction fuel as [|f IH]; intros prog bytes st Hoff.
  - cbn [x64_ip_dynamic_run]. exact Hoff.
  - cbn [x64_ip_dynamic_run].
    destruct (f_halted (ips_full st)) eqn:Eh.
    + exact Hoff.
    + destruct (nth_error prog (f_pc (ips_full st))) as [ins|] eqn:Hnth.
      * destruct (x64_cursor_exec (List.length (x64_block ins))
            (skipn (ips_ip st) bytes) (ips_ip st)
            (f_exec (ips_full st))) as [[ip' e]|] eqn:Hcur.
        -- apply IH. cbn [x64_ip_advance]. reflexivity.
        -- exact Hoff.
      * exact Hoff.
Qed.

(** ** Generic driver projections *)

Theorem x64_driver_run_refines_with_projection :
  forall tn fuel L prog s,
    Z64FullRep tn L s ->
    LPReadyN tn L ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    Z64FullRep tn (lp_runN tn fuel L)
      (x64_driver_run fuel prog s) /\
    f_halted (x64_driver_run fuel prog s) =
      lp_halted (lp_runN tn fuel L) /\
    f_pc (x64_driver_run fuel prog s) =
      lp_pc (lp_runN tn fuel L) /\
    f_out (x64_driver_run fuel prog s) =
      lp_out (lp_runN tn fuel L).
Proof.
  intros tn fuel L prog s Hrep Hready Hsafe Hextra.
  pose proof (x64_driver_run_refines tn fuel L s prog
    Hrep Hready Hsafe Hextra) as Href.
  assert (Hkeep : Z64FullRep tn (lp_runN tn fuel L)
      (x64_driver_run fuel prog s)) by exact Href.
  destruct Href as [Hmem Hpc Hhalt Hout].
  split; [exact Hkeep|].
  split; [exact Hhalt|].
  split; [exact Hpc|exact Hout].
Qed.

Theorem x64_driver_run_state_of_lp_projection :
  forall tn fuel L prog,
    LPReadyN tn L ->
    lp_k L < 4 ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    Z64FullRep tn (lp_runN tn fuel L)
      (x64_driver_run fuel prog (x64_full_state_of_lp tn L)) /\
    f_halted (x64_driver_run fuel prog (x64_full_state_of_lp tn L)) =
      lp_halted (lp_runN tn fuel L) /\
    f_pc (x64_driver_run fuel prog (x64_full_state_of_lp tn L)) =
      lp_pc (lp_runN tn fuel L) /\
    f_out (x64_driver_run fuel prog (x64_full_state_of_lp tn L)) =
      lp_out (lp_runN tn fuel L).
Proof.
  intros tn fuel L prog Hready Hk Hsafe Hextra.
  apply x64_driver_run_refines_with_projection with (L := L) (s := x64_full_state_of_lp tn L);
    try assumption.
  apply Z64FullRep_state_of_lp_ready; assumption.
Qed.

(** ** Generic dynamic byte-IP projections *)

Theorem x64_ip_dynamic_run_refines_with_projection :
  forall tn fuel L prog s,
    Forall x64_block_wf prog ->
    Z64FullRep tn L s ->
    LPReadyN tn L ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    ips_full (x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
      (x64_ip_state_of_full prog s)) =
      x64_driver_run fuel prog s /\
    Z64FullRep tn (lp_runN tn fuel L)
      (ips_full (x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
        (x64_ip_state_of_full prog s))) /\
    f_halted (ips_full (x64_ip_dynamic_run fuel prog
      (x64_program_bytes prog) (x64_ip_state_of_full prog s))) =
      lp_halted (lp_runN tn fuel L) /\
    f_pc (ips_full (x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
      (x64_ip_state_of_full prog s))) =
      lp_pc (lp_runN tn fuel L) /\
    f_out (ips_full (x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
      (x64_ip_state_of_full prog s))) =
      lp_out (lp_runN tn fuel L) /\
    ips_ip (x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
      (x64_ip_state_of_full prog s)) =
      x64_block_offset prog
        (f_pc (ips_full (x64_ip_dynamic_run fuel prog
          (x64_program_bytes prog) (x64_ip_state_of_full prog s)))) /\
    x64_byte_run_trace fuel prog (map x64_block_bytes prog) s.
Proof.
  intros tn fuel L prog s Hwf Hrep Hready Hsafe Hextra.
  set (fin := x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
    (x64_ip_state_of_full prog s)).
  assert (Hfull : ips_full fin = x64_driver_run fuel prog s).
  { unfold fin, x64_ip_state_of_full.
    apply x64_ip_dynamic_run_eq_driver; [reflexivity | exact Hwf]. }
  pose proof (x64_driver_run_refines_with_projection tn fuel L prog s
    Hrep Hready Hsafe Hextra) as Hproj.
  rewrite <- Hfull in Hproj.
  destruct Hproj as [HrepDyn [HhaltDyn [HpcDyn HoutDyn]]].
  assert (Hoff : ips_ip fin =
      x64_block_offset prog (f_pc (ips_full fin))).
  { unfold fin. apply x64_ip_dynamic_run_ip_offset.
    unfold x64_ip_state_of_full. reflexivity. }
  split; [exact Hfull|].
  split; [exact HrepDyn|].
  split; [exact HhaltDyn|].
  split; [exact HpcDyn|].
  split; [exact HoutDyn|].
  split; [exact Hoff|].
  apply x64_byte_run_trace_of_prog. exact Hwf.
Qed.

Theorem x64_ip_dynamic_run_state_of_lp_projection :
  forall tn fuel L prog,
    Forall x64_block_wf prog ->
    LPReadyN tn L ->
    lp_k L < 4 ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    ips_full (x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
      (x64_ip_state_of_full prog (x64_full_state_of_lp tn L))) =
      x64_driver_run fuel prog (x64_full_state_of_lp tn L) /\
    Z64FullRep tn (lp_runN tn fuel L)
      (ips_full (x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
        (x64_ip_state_of_full prog (x64_full_state_of_lp tn L)))) /\
    f_halted (ips_full (x64_ip_dynamic_run fuel prog
      (x64_program_bytes prog)
      (x64_ip_state_of_full prog (x64_full_state_of_lp tn L)))) =
      lp_halted (lp_runN tn fuel L) /\
    f_pc (ips_full (x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
      (x64_ip_state_of_full prog (x64_full_state_of_lp tn L)))) =
      lp_pc (lp_runN tn fuel L) /\
    f_out (ips_full (x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
      (x64_ip_state_of_full prog (x64_full_state_of_lp tn L)))) =
      lp_out (lp_runN tn fuel L) /\
    ips_ip (x64_ip_dynamic_run fuel prog (x64_program_bytes prog)
      (x64_ip_state_of_full prog (x64_full_state_of_lp tn L))) =
      x64_block_offset prog
        (f_pc (ips_full (x64_ip_dynamic_run fuel prog
          (x64_program_bytes prog)
          (x64_ip_state_of_full prog (x64_full_state_of_lp tn L))))) /\
    x64_byte_run_trace fuel prog (map x64_block_bytes prog)
      (x64_full_state_of_lp tn L).
Proof.
  intros tn fuel L prog Hwf Hready Hk Hsafe Hextra.
  apply x64_ip_dynamic_run_refines_with_projection with (L := L)
    (s := x64_full_state_of_lp tn L); try assumption.
  apply Z64FullRep_state_of_lp_ready; assumption.
Qed.

(** ** Extra-bound checker under a halted run *)

Lemma x64_run_extra_halted_eq :
  forall tn a b L,
    lp_halted (lp_runN tn a L) = true ->
    x64_run_extra tn a L ->
    lp_halted (lp_runN tn b L) = true ->
    x64_run_extra tn b L.
Proof.
  intros tn a. revert tn.
  induction a as [|a IH]; intros tn b L Hha Hxa Hhb.
  - cbn [lp_runN] in Hha.
    destruct b as [|b'].
    + cbn [x64_run_extra]. exact I.
    + cbn [x64_run_extra]. rewrite Hha. exact I.
  - destruct (lp_halted L) eqn:Eh.
    + destruct b as [|b'].
      * cbn [x64_run_extra]. exact I.
      * cbn [x64_run_extra]. rewrite Eh. exact I.
    + destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      * cbn [x64_run_extra] in Hxa.
        rewrite Eh, Hdec in Hxa. cbn in Hxa.
        destruct Hxa as [Hstep Htail].
        cbn [lp_runN] in Hha. rewrite Eh in Hha.
        unfold lp_stepN in Hha. rewrite Hdec in Hha.
        destruct b as [|b'].
        -- cbn [lp_runN] in Hhb. rewrite Eh in Hhb. discriminate Hhb.
        -- cbn [lp_runN] in Hhb. rewrite Eh in Hhb.
           unfold lp_stepN in Hhb. rewrite Hdec in Hhb.
           cbn [x64_run_extra]. rewrite Eh, Hdec. cbn.
           split; [exact Hstep|].
           exact (IH tn b' (lp_execN tn L ins) Hha Htail Hhb).
      * exfalso.
        cbn [x64_run_extra] in Hxa.
        rewrite Eh, Hdec in Hxa. exact Hxa.
Qed.

Lemma x64_run_extra_of_check_halted :
  forall tn bound L k,
    x64_run_extra_check tn bound L = true ->
    lp_halted (lp_runN tn bound L) = true ->
    lp_halted (lp_runN tn k L) = true ->
    x64_run_extra tn k L.
Proof.
  intros tn bound L k Hcheck Hbound Hk.
  apply (x64_run_extra_halted_eq tn bound k L Hbound).
  - apply x64_run_extra_check_sound. exact Hcheck.
  - exact Hk.
Qed.

(** ** Concrete fixture projections *)

Theorem fixture_x64_ip_dynamic_run_ip :
  ips_ip fixture_x64_ip_final =
  x64_block_offset fixture_prog_full 28.
Proof.
  change (ips_ip (x64_ip_dynamic_run 21025 fixture_prog_full fixture_x64
    fixture_x64_ip_state0) = x64_block_offset fixture_prog_full 28).
  pose proof (x64_ip_dynamic_run_ip_offset 21025 fixture_prog_full
    fixture_x64 fixture_x64_ip_state0) as Hoff.
  assert (Hinit : ips_ip fixture_x64_ip_state0 =
      x64_block_offset fixture_prog_full
        (f_pc (ips_full fixture_x64_ip_state0))).
  { reflexivity. }
  specialize (Hoff Hinit).
  assert (Hpc : f_pc (ips_full (x64_ip_dynamic_run 21025
      fixture_prog_full fixture_x64 fixture_x64_ip_state0)) = 28).
  { exact fixture_x64_ip_dynamic_run_pc. }
  rewrite Hpc in Hoff.
  exact Hoff.
Qed.

Theorem fixture_x64_ip_dynamic_run_final_state :
  ips_full fixture_x64_ip_final =
    x64_driver_run 21025 fixture_prog_full
      (x64_full_state_of_lp 256 lp_reset) /\
  Z64FullRep 256 literal_final (ips_full fixture_x64_ip_final) /\
  f_halted (ips_full fixture_x64_ip_final) = true /\
  f_pc (ips_full fixture_x64_ip_final) = 28 /\
  f_out (ips_full fixture_x64_ip_final) = pass_string /\
  ips_ip fixture_x64_ip_final =
    x64_block_offset fixture_prog_full 28 /\
  z_mem (f_exec (ips_full fixture_x64_ip_final)) (x64_slot 1) =
    N.of_nat 4357 /\
  z_mem (f_exec (ips_full fixture_x64_ip_final))
    (x64_data_addr action_state_addr) = 2%N /\
  z_mem (f_exec (ips_full fixture_x64_ip_final))
    (x64_data_addr action_head_addr) = 166%N /\
  z_mem (f_exec (ips_full fixture_x64_ip_final))
    (x64_data_addr action_halt_addr) = 0%N.
Proof.
  destruct literal_full_run_pass as
    (HhaltL & HpcL & HstateL & HheadL & HhaltCellL & HoutL & Hr1L & HcodeL).
  pose proof fixture_x64_ip_dynamic_run_rep as Hrep.
  rewrite lp_runN_256_reset_eq in Hrep.
  assert (HrepBack : Z64FullRep 256 literal_final
      (ips_full fixture_x64_ip_final)) by exact Hrep.
  destruct Hrep as [Hmem HpcR HhaltR HoutR].
  destruct Hmem as [Hregs Hdata].
  destruct Hregs as [Hlen Hbound Hslot Hflags].
  assert (Hslot1 :
      z_mem (f_exec (ips_full fixture_x64_ip_final)) (x64_slot 1) =
      N.of_nat 4357).
  { assert (H1lt : 1 < 16) by lia.
    rewrite (Hslot 1 H1lt).
    apply N2Nat.inj.
    change (N.to_nat (lget_regN (lp_reg literal_final) 1) = 4357).
    exact Hr1L. }
  assert (HdataState :
      z_mem (f_exec (ips_full fixture_x64_ip_final))
        (x64_data_addr action_state_addr) = 2%N).
  { rewrite (Hdata action_state_addr).
    apply N2Nat.inj.
    change (payload_word
      (mem_getN 256 (lp_mem literal_final) action_state_addr) = 2).
    rewrite mem_getN_256.
    exact HstateL. }
  assert (HdataHead :
      z_mem (f_exec (ips_full fixture_x64_ip_final))
        (x64_data_addr action_head_addr) = 166%N).
  { rewrite (Hdata action_head_addr).
    apply N2Nat.inj.
    change (payload_word
      (mem_getN 256 (lp_mem literal_final) action_head_addr) = 166).
    rewrite mem_getN_256.
    exact HheadL. }
  assert (HdataHalt :
      z_mem (f_exec (ips_full fixture_x64_ip_final))
        (x64_data_addr action_halt_addr) = 0%N).
  { rewrite (Hdata action_halt_addr).
    apply N2Nat.inj.
    change (payload_word
      (mem_getN 256 (lp_mem literal_final) action_halt_addr) = 0).
    rewrite mem_getN_256.
    exact HhaltCellL. }
  split; [exact fixture_x64_ip_final_eq_driver|].
  split; [exact HrepBack|].
  split; [exact fixture_x64_ip_dynamic_run_halted|].
  split; [exact fixture_x64_ip_dynamic_run_pc|].
  split; [exact fixture_x64_ip_dynamic_run_out|].
  split; [exact fixture_x64_ip_dynamic_run_ip|].
  split; [exact Hslot1|].
  split; [exact HdataState|].
  split; [exact HdataHead|exact HdataHalt].
Qed.

Print Assumptions x64_ip_dynamic_run_ip_offset.
Print Assumptions x64_driver_run_refines_with_projection.
Print Assumptions x64_driver_run_state_of_lp_projection.
Print Assumptions x64_ip_dynamic_run_refines_with_projection.
Print Assumptions x64_ip_dynamic_run_state_of_lp_projection.
Print Assumptions x64_run_extra_halted_eq.
Print Assumptions x64_run_extra_of_check_halted.
Print Assumptions fixture_x64_ip_dynamic_run_ip.
Print Assumptions fixture_x64_ip_dynamic_run_final_state.
