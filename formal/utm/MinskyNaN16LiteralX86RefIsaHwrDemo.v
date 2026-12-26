(** * Boolean contract checker and concrete demo for the reference-coupled
    relocated hardware driver

    Adds a boolean checker for [x64_ref_hwr_ok], proves it sound, checks
    it on the concrete CALL/RETP/PUTC countdown demo, and derives the
    independent reference run's final RIP, halted flag and the expected
    hardware output. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86StackMemory
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocRunDemo
  MinskyNaN16LiteralX86RelocFixtureRun MinskyNaN16LiteralRun
  MinskyNaN16Action.

Open Scope nat_scope.

Fixpoint x64_ref_hwr_ok_bool
    (fuel : nat) (prog : list InstrP) (bytes : list N)
    (st : X64HwRunState) (r : X64RefState) : bool :=
  match fuel with
  | O => true
  | S f =>
      if f_halted (hwr_full st) then true
      else
        match nth_error prog (f_pc (hwr_full st)) with
        | None => true
        | Some ins =>
            x64_ref_run_ok_bool (x64_hwr_step_len st ins) bytes r &&
            x64_ref_hwr_ok_bool f prog bytes
              (x64_hwr_step prog bytes st)
              (x64_ref_hwr_after bytes st ins r)
        end
  end.

Lemma x64_ref_hwr_ok_bool_sound :
  forall fuel prog bytes st r,
    x64_ref_hwr_ok_bool fuel prog bytes st r = true ->
    x64_ref_hwr_ok fuel prog bytes st r.
Proof.
  induction fuel as [|f IH]; intros prog bytes st r H.
  - cbn [x64_ref_hwr_ok_bool x64_ref_hwr_ok]. exact I.
  - cbn [x64_ref_hwr_ok_bool x64_ref_hwr_ok] in *.
    destruct (f_halted (hwr_full st)) eqn:Eh.
    + exact I.
    + destruct (nth_error prog (f_pc (hwr_full st))) as [ins|] eqn:Hnth.
      * apply andb_true_iff in H. destruct H as [Hpre Hrec].
        split.
        -- apply x64_ref_run_ok_bool_sound. exact Hpre.
        -- apply IH. exact Hrec.
      * exact I.
Qed.

Lemma hwr_demo_ref_ok_bool :
  x64_ref_hwr_ok_bool 25 hwr_demo_prog hwr_demo_bytes
    hwr_demo_init x64_ref_init = true.
Proof. vm_compute. reflexivity. Qed.

Lemma hwr_demo_ref_ok :
  x64_ref_hwr_ok 25 hwr_demo_prog hwr_demo_bytes
    hwr_demo_init x64_ref_init.
Proof.
  apply x64_ref_hwr_ok_bool_sound. exact hwr_demo_ref_ok_bool.
Qed.

Theorem hwr_demo_ref_run_rel :
  X64RefRel (hwr_hw hwr_demo_final)
    (x64_ref_hwr_run 25 hwr_demo_prog hwr_demo_bytes
      hwr_demo_init x64_ref_init).
Proof.
  unfold hwr_demo_final.
  apply (x64_hwr_run_ref_rel 25 hwr_demo_prog hwr_demo_bytes
    hwr_demo_init x64_ref_init eq_refl hwr_demo_prog_wf).
  - cbn [hwr_demo_init]. exact x64_ref_init_rel.
  - exact hwr_demo_ref_ok.
Qed.

Theorem hwr_demo_ref_final_properties :
  X64RefRel (hwr_hw hwr_demo_final)
    (x64_ref_hwr_run 25 hwr_demo_prog hwr_demo_bytes
      hwr_demo_init x64_ref_init) /\
  ri_rip (x64_ref_hwr_run 25 hwr_demo_prog hwr_demo_bytes
      hwr_demo_init x64_ref_init) = x64_block_offset hwr_demo_prog 3 /\
  ri_halted (x64_ref_hwr_run 25 hwr_demo_prog hwr_demo_bytes
      hwr_demo_init x64_ref_init) = true /\
  hw_halted (hwr_hw hwr_demo_final) = true /\
  hwr_out hwr_demo_final = hwr_demo_expected_out.
Proof.
  pose proof hwr_demo_ref_run_rel as Href.
  pose proof hwr_demo_agreement as Hag.
  destruct Hag as (Hrel & _ & _ & _ & Hout & HhwHalt & HhwIp).
  destruct Href as [Hrip Hhalt _ _ _ _ _ _ _].
  split; [exact hwr_demo_ref_run_rel|].
  split.
  { rewrite Hrip. exact HhwIp. }
  split.
  { rewrite Hhalt. exact HhwHalt. }
  split; [exact HhwHalt|exact Hout].
Qed.

Print Assumptions x64_ref_hwr_ok_bool_sound.
Print Assumptions hwr_demo_ref_ok_bool.
Print Assumptions hwr_demo_ref_ok.
Print Assumptions hwr_demo_ref_run_rel.
Print Assumptions hwr_demo_ref_final_properties.
