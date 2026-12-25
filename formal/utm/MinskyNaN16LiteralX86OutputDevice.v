(** * Grounding the coupled PUTC hook in an output device semantics

    The coupled relocated driver appends an output byte on [pPUTC] by
    reading the low byte of the hardware result register.  This module
    defines an explicit output-device state with a byte write operation
    and a write counter, gives the device its own coupled run, and proves
    that the device output is exactly the coupled driver's output string.

    The pushed character is also compared with the existing x86 output
    trace semantics [x86_out_char] under [Z64FullRep].  For the
    N = 256 fixture the device output is proved to be [pass_string] and
    its character list equals [x86_run_trace 21025 (x86_state_of_lp
    lp_reset)], grounding the hook in both the device model and the
    published x86 output trace. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86Output
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86Initial
  MinskyNaN16LiteralX86FullRun MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixtureRun.

Open Scope nat_scope.
Open Scope list_scope.

(** ** Output-device state and write semantics *)

Record X64OutputDevice := {
  dev_out : string;
  dev_writes : nat
}.

Definition x64_output_device_init : X64OutputDevice :=
  {| dev_out := EmptyString;
     dev_writes := 0 |}.

Definition x64_device_write
    (dev : X64OutputDevice) (v : N) : X64OutputDevice :=
  {| dev_out := append (dev_out dev)
       (String (Ascii.ascii_of_nat
          (N.to_nat (N.land v 255%N))) EmptyString);
     dev_writes := S (dev_writes dev) |}.

(** ** Single-step hook/device correspondence *)

Definition x64_not_putc (ins : InstrP) : Prop :=
  match ins with
  | pPUTC _ => False
  | _ => True
  end.

Lemma x64_hwr_step_out_non_putc :
  forall prog bytes st ins,
    x64_not_putc ins ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    hwr_out (x64_hwr_step prog bytes st) = hwr_out st.
Proof.
  intros prog bytes st ins Hnp Eh Hnth.
  unfold x64_hwr_step. rewrite Eh, Hnth.
  destruct ins; cbn [x64_not_putc] in Hnp; try contradiction;
    cbn beta zeta; reflexivity.
Qed.

Lemma x64_hwr_step_out_putc :
  forall prog bytes st d,
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some (pPUTC d) ->
    hwr_out (x64_hwr_step prog bytes st) =
      append (hwr_out st)
        (String (Ascii.ascii_of_nat
          (N.to_nat (N.land
            (z_eax (hw_exec (hwr_hw (x64_hwr_step prog bytes st))))
            255%N))) EmptyString).
Proof.
  intros prog bytes st d Eh Hnth.
  pose proof (x64_hwr_step_eq_nonctl prog bytes st (pPUTC d)
    I Eh Hnth) as Hstep.
  rewrite Hstep. cbn [hwr_out hwr_hw]. reflexivity.
Qed.

Definition x64_device_apply
    (dev : X64OutputDevice) (ins : InstrP) (h : X64HwState)
    : X64OutputDevice :=
  match ins with
  | pPUTC _ => x64_device_write dev (z_eax (hw_exec h))
  | _ => dev
  end.

Lemma x64_device_apply_nonputc :
  forall prog bytes st dev ins,
    x64_not_putc ins ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    dev_out dev = hwr_out st ->
    dev_out (x64_device_apply dev ins
      (hwr_hw (x64_hwr_step prog bytes st))) =
    hwr_out (x64_hwr_step prog bytes st).
Proof.
  intros prog bytes st dev ins Hnp Eh Hnth Hout.
  destruct ins;
    cbn [x64_not_putc x64_device_apply] in *; try contradiction;
    unfold x64_hwr_step; rewrite Eh, Hnth; cbn beta zeta; exact Hout.
Qed.

Lemma x64_device_apply_matches_hwr_step :
  forall prog bytes st dev ins,
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    dev_out dev = hwr_out st ->
    dev_out (x64_device_apply dev ins
      (hwr_hw (x64_hwr_step prog bytes st))) =
    hwr_out (x64_hwr_step prog bytes st).
Proof.
  intros prog bytes st dev ins Eh Hnth Hout.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |].
  all: try solve [
    eapply x64_device_apply_nonputc;
    [ cbn [x64_not_putc]; exact I | exact Eh | exact Hnth | exact Hout ] ].
  (* pPUTC *)
  unfold x64_device_apply, x64_device_write.
  cbn [dev_out].
  rewrite Hout. symmetry.
  apply (x64_hwr_step_out_putc prog bytes st d); assumption.
Qed.

Definition x64_device_step
    (prog : list InstrP) (bytes : list N)
    (st : X64HwRunState) (dev : X64OutputDevice) : X64OutputDevice :=
  if f_halted (hwr_full st) then dev
  else
    match nth_error prog (f_pc (hwr_full st)) with
    | Some ins =>
        x64_device_apply dev ins
          (hwr_hw (x64_hwr_step prog bytes st))
    | None => dev
    end.

Lemma x64_device_step_out :
  forall prog bytes st dev,
    dev_out dev = hwr_out st ->
    dev_out (x64_device_step prog bytes st dev) =
      hwr_out (x64_hwr_step prog bytes st).
Proof.
  intros prog bytes st dev Hout.
  unfold x64_device_step.
  destruct (f_halted (hwr_full st)) eqn:Eh.
  - unfold x64_hwr_step. rewrite Eh. exact Hout.
  - destruct (nth_error prog (f_pc (hwr_full st))) as [ins|] eqn:Hnth.
    + apply x64_device_apply_matches_hwr_step; assumption.
    + unfold x64_hwr_step. rewrite Eh, Hnth. exact Hout.
Qed.

Fixpoint x64_device_run
    (fuel : nat) (prog : list InstrP) (bytes : list N)
    (st : X64HwRunState) (dev : X64OutputDevice) : X64OutputDevice :=
  match fuel with
  | O => dev
  | S f =>
      if f_halted (hwr_full st) then dev
      else
        match nth_error prog (f_pc (hwr_full st)) with
        | None => dev
        | Some _ =>
            x64_device_run f prog bytes
              (x64_hwr_step prog bytes st)
              (x64_device_step prog bytes st dev)
        end
  end.

Lemma x64_device_run_out_eq :
  forall fuel prog bytes st dev,
    dev_out dev = hwr_out st ->
    dev_out (x64_device_run fuel prog bytes st dev) =
      hwr_out (x64_hwr_run fuel prog bytes st).
Proof.
  induction fuel as [|f IH]; intros prog bytes st dev Hout.
  - cbn [x64_device_run x64_hwr_run]. exact Hout.
  - cbn [x64_device_run x64_hwr_run].
    destruct (f_halted (hwr_full st)) eqn:Eh.
    + exact Hout.
    + destruct (nth_error prog (f_pc (hwr_full st))) as [ins|] eqn:Hnth.
      * apply IH. apply x64_device_step_out. exact Hout.
      * exact Hout.
Qed.

(** ** Character-level agreement with the x86 output trace *)

Lemma x64_putc_hook_char_matches_x86 :
  forall tn L s d,
    Z64FullRep tn L s ->
    d < 16 ->
    Ascii.ascii_of_nat
      (N.to_nat (N.land
        (z_eax (x64_block_exec (pPUTC d) (f_exec s))) 255%N)) =
    x86_out_char (x86_state_of_lp L) d.
Proof.
  intros tn L s d Hrep Hd.
  destruct Hrep as [Hmem Hpc Hhalt Hout].
  destruct Hmem as [Hz Hdata].
  destruct Hz as [Hlen Hbound Hslot Hk].
  assert (Hload : z_eax (x64_block_exec (pPUTC d) (f_exec s)) =
      lget_regN (lp_reg L) d).
  { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr].
    rewrite (Hslot d Hd).
    apply mod32N_of_lt32. apply Hbound. exact Hd. }
  rewrite Hload.
  unfold x86_out_char, x86_reg64, x86_state_of_lp.
  cbn [x_reg].
  rewrite (word64_of_lt32 (lget_regN (lp_reg L) d) (Hbound d Hd)).
  reflexivity.
Qed.

(** ** Fixture device run grounds the PASS output *)

Definition fixture_out_dev_init : X64OutputDevice :=
  x64_output_device_init.

Definition fixture_out_dev_final : X64OutputDevice :=
  x64_device_run 21025 fixture_prog_full fixture_hwr_bytes
    fixture_hwr_init fixture_out_dev_init.

Lemma fixture_output_device_out :
  dev_out fixture_out_dev_final = pass_string.
Proof.
  unfold fixture_out_dev_final, fixture_out_dev_init,
    x64_output_device_init.
  rewrite (x64_device_run_out_eq 21025 fixture_prog_full
    fixture_hwr_bytes fixture_hwr_init
    {| dev_out := EmptyString; dev_writes := 0 |} eq_refl).
  pose proof fixture_hwr_run_final as Hfinal.
  destruct Hfinal as
    [_ [_ [_ [_ [Hout [_ _]]]]]].
  exact Hout.
Qed.

Theorem fixture_output_device_final :
  dev_out fixture_out_dev_final = pass_string /\
  lp_out_chars (dev_out fixture_out_dev_final) =
    x86_run_trace 21025 (x86_state_of_lp lp_reset).
Proof.
  split.
  - exact fixture_output_device_out.
  - rewrite fixture_output_device_out.
    symmetry. exact fixture_x86_full_run_trace.
Qed.

Print Assumptions x64_hwr_step_out_non_putc.
Print Assumptions x64_hwr_step_out_putc.
Print Assumptions x64_device_apply_matches_hwr_step.
Print Assumptions x64_device_step_out.
Print Assumptions x64_device_run_out_eq.
Print Assumptions x64_putc_hook_char_matches_x86.
Print Assumptions fixture_output_device_out.
Print Assumptions fixture_output_device_final.
