(** * Dynamic byte-addressed IP loop over the flat encoded program

    [x64_program_bytes prog] is the flat assembling of all instruction
    blocks.  [x64_block_offset prog pc] gives the byte offset of the
    block for guest instruction [pc], and [x64_flat_block_exec] proves
    that fetching at that byte offset decodes and executes the block's
    instructions through the linear IP cursor.

    [x64_ip_dynamic_run] carries an [X64FullState] together with a byte
    instruction pointer.  Each step fetches the block at the current
    byte IP, executes its instructions linearly, applies the isolated
    CALL return-address hook, and transfers control to the byte offset
    of the new guest PC.  The theorem
    [x64_ip_dynamic_run_eq_driver] shows that, whenever the flat bytes
    are the encoding of a well-formed program, its full-state projection
    is exactly [x64_driver_run]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll.

Open Scope nat_scope.

(** ** Flat program bytes and block offsets *)

Definition x64_program_bytes (prog : list InstrP) : list N :=
  x64_encode_program (x64_program prog).

Fixpoint x64_block_offset (prog : list InstrP) (pc : nat) : nat :=
  match pc with
  | O => 0
  | S k =>
      match prog with
      | [] => 0
      | ins :: rest =>
          List.length (x64_block_bytes ins) + x64_block_offset rest k
      end
  end.

Lemma skipn_app_length_exact :
  forall (A : Type) (l1 l2 : list A),
    skipn (List.length l1) (l1 ++ l2) = l2.
Proof.
  intros A l1. induction l1 as [|x xs IH]; intros l2.
  - reflexivity.
  - cbn [List.length app skipn]. apply IH.
Qed.

Lemma skipn_app_length_add :
  forall (A : Type) (l1 l2 : list A) (n : nat),
    skipn (List.length l1 + n) (l1 ++ l2) = skipn n l2.
Proof.
  intros A l1. induction l1 as [|x xs IH]; intros l2 n.
  - reflexivity.
  - cbn [List.length app skipn Nat.add]. apply IH.
Qed.

Lemma x64_flat_bytes_lookup :
  forall prog pc ins,
    nth_error prog pc = Some ins ->
    exists pre suffix,
      x64_program_bytes prog = pre ++ x64_block_bytes ins ++ suffix /\
      x64_block_offset prog pc = List.length pre.
Proof.
  intros prog.
  induction prog as [|a rest IH]; intros pc ins Hnth.
  - destruct pc; cbn [nth_error] in Hnth; discriminate Hnth.
  - destruct pc as [|k].
    + cbn [nth_error] in Hnth. injection Hnth as Heq. subst ins.
      exists [], (concat (map x64_block_bytes rest)). split.
      * unfold x64_program_bytes.
        rewrite x64_program_flat_bytes. cbn [map concat]. reflexivity.
      * cbn [x64_block_offset List.length]. reflexivity.
    + cbn [nth_error] in Hnth.
      destruct (IH k ins Hnth) as [pre [suffix [Hbytes Hoff]]].
      exists (x64_block_bytes a ++ pre), suffix. split.
      * unfold x64_program_bytes in *.
        rewrite x64_program_flat_bytes in *.
        cbn [map concat] in *.
        rewrite Hbytes.
        rewrite <- app_assoc. reflexivity.
      * cbn [x64_block_offset].
        rewrite Hoff, List.length_app. reflexivity.
Qed.

Lemma x64_flat_bytes_skipn :
  forall prog pc ins,
    nth_error prog pc = Some ins ->
    skipn (x64_block_offset prog pc) (x64_program_bytes prog) =
    x64_block_bytes ins ++
    skipn (x64_block_offset prog pc + List.length (x64_block_bytes ins))
      (x64_program_bytes prog).
Proof.
  intros prog pc ins Hnth.
  destruct (x64_flat_bytes_lookup prog pc ins Hnth)
    as [pre [suffix [Hbytes Hoff]]].
  rewrite Hbytes, Hoff.
  rewrite (skipn_app_length_exact N pre (x64_block_bytes ins ++ suffix)).
  rewrite app_assoc.
  assert (Hlen : List.length pre + List.length (x64_block_bytes ins) =
                 List.length (pre ++ x64_block_bytes ins)).
  { rewrite List.length_app. reflexivity. }
  rewrite Hlen.
  rewrite (skipn_app_length_exact N (pre ++ x64_block_bytes ins) suffix).
  reflexivity.
Qed.

Theorem x64_flat_block_decode :
  forall prog pc ins,
    Forall x64_block_wf prog ->
    nth_error prog pc = Some ins ->
    x64_decode_cursor (List.length (x64_block ins))
      (skipn (x64_block_offset prog pc) (x64_program_bytes prog)) =
    Some (x64_block ins,
      skipn (x64_block_offset prog pc + List.length (x64_block_bytes ins))
        (x64_program_bytes prog)).
Proof.
  intros prog pc ins Hwf Hnth.
  pose proof Hwf as Hfall. rewrite Forall_forall in Hfall.
  assert (HinsWf : x64_block_wf ins).
  { apply Hfall. eapply nth_error_In. exact Hnth. }
  rewrite (x64_flat_bytes_skipn prog pc ins Hnth).
  apply x64_ip_block_decode. exact HinsWf.
Qed.

Theorem x64_flat_block_exec :
  forall prog pc ins ip s,
    Forall x64_block_wf prog ->
    nth_error prog pc = Some ins ->
    x64_cursor_exec (List.length (x64_block ins))
      (skipn (x64_block_offset prog pc) (x64_program_bytes prog))
      ip (f_exec s) =
    Some (ip + List.length (x64_block_bytes ins),
          x64_block_exec ins (f_exec s)).
Proof.
  intros prog pc ins ip s Hwf Hnth.
  pose proof Hwf as Hfall. rewrite Forall_forall in Hfall.
  assert (HinsWf : x64_block_wf ins).
  { apply Hfall. eapply nth_error_In. exact Hnth. }
  rewrite (x64_flat_bytes_skipn prog pc ins Hnth).
  apply x64_ip_block_exec. exact HinsWf.
Qed.

(** ** Rebuilding the full state from the IP-loop result *)

Record X64IpState := {
  ips_full : X64FullState;
  ips_ip : nat
}.

Definition x64_rebuild_full_state (ins : InstrP) (sf : X64FullState)
    (e : X64ExecState) : X64FullState :=
  {| f_exec := x64_ip_block_exec_full ins sf e;
     f_pc := f_pc (x64_full_step_all ins sf);
     f_halted := f_halted (x64_full_step_all ins sf);
     f_out := f_out (x64_full_step_all ins sf) |}.

Lemma x64_rebuild_full_state_at_block :
  forall ins sf,
    x64_rebuild_full_state ins sf (x64_block_exec ins (f_exec sf)) =
    x64_full_step_all ins sf.
Proof.
  intros ins sf.
  unfold x64_rebuild_full_state.
  rewrite x64_full_step_f_exec_eq_ip_exec_all.
  destruct (x64_full_step_all ins sf) as [fe pc halt out].
  reflexivity.
Qed.

Definition x64_ip_advance
    (prog : list InstrP) (ins : InstrP) (sf : X64FullState)
    (e : X64ExecState) : X64IpState :=
  let nf := x64_rebuild_full_state ins sf e in
  {| ips_full := nf;
     ips_ip := x64_block_offset prog (f_pc nf) |}.

Lemma x64_ip_advance_at_block :
  forall prog ins sf,
    x64_ip_advance prog ins sf (x64_block_exec ins (f_exec sf)) =
    {| ips_full := x64_full_step_all ins sf;
       ips_ip := x64_block_offset prog (f_pc (x64_full_step_all ins sf)) |}.
Proof.
  intros prog ins sf.
  unfold x64_ip_advance.
  rewrite x64_rebuild_full_state_at_block.
  reflexivity.
Qed.

(** ** Dynamic byte-IP loop *)

Fixpoint x64_ip_dynamic_run
    (fuel : nat) (prog : list InstrP) (bytes : list N)
    (st : X64IpState) : X64IpState :=
  match fuel with
  | O => st
  | S f =>
      if f_halted (ips_full st) then st
      else
        match nth_error prog (f_pc (ips_full st)) with
        | None => st
        | Some ins =>
            match x64_cursor_exec (List.length (x64_block ins))
                    (skipn (ips_ip st) bytes) (ips_ip st)
                    (f_exec (ips_full st)) with
            | Some (_, e) =>
                x64_ip_dynamic_run f prog bytes
                  (x64_ip_advance prog ins (ips_full st) e)
            | None => st
            end
        end
  end.

Lemma x64_ip_dynamic_run_halted :
  forall f prog bytes st,
    f_halted (ips_full st) = true ->
    x64_ip_dynamic_run (S f) prog bytes st = st.
Proof.
  intros f prog bytes st Hh.
  cbn [x64_ip_dynamic_run]. rewrite Hh. reflexivity.
Qed.

Lemma x64_ip_dynamic_run_none :
  forall f prog bytes st,
    f_halted (ips_full st) = false ->
    nth_error prog (f_pc (ips_full st)) = None ->
    x64_ip_dynamic_run (S f) prog bytes st = st.
Proof.
  intros f prog bytes st Hh Hnone.
  cbn [x64_ip_dynamic_run]. rewrite Hh, Hnone. reflexivity.
Qed.

Lemma x64_ip_dynamic_run_step :
  forall f prog bytes st ins ip' e,
    f_halted (ips_full st) = false ->
    nth_error prog (f_pc (ips_full st)) = Some ins ->
    x64_cursor_exec (List.length (x64_block ins))
      (skipn (ips_ip st) bytes) (ips_ip st) (f_exec (ips_full st)) =
    Some (ip', e) ->
    x64_ip_dynamic_run (S f) prog bytes st =
    x64_ip_dynamic_run f prog bytes
      (x64_ip_advance prog ins (ips_full st) e).
Proof.
  intros f prog bytes st ins ip' e Hh Hnth Hcur.
  cbn [x64_ip_dynamic_run]. rewrite Hh, Hnth, Hcur. reflexivity.
Qed.

Theorem x64_ip_dynamic_run_eq_driver :
  forall fuel prog bytes s,
    bytes = x64_program_bytes prog ->
    Forall x64_block_wf prog ->
    ips_full (x64_ip_dynamic_run fuel prog bytes
      {| ips_full := s;
         ips_ip := x64_block_offset prog (f_pc s) |})
    = x64_driver_run fuel prog s.
Proof.
  intros fuel.
  induction fuel as [|f IH]; intros prog bytes s Hbytes Hwf.
  - cbn [x64_ip_dynamic_run x64_driver_run]. reflexivity.
  - subst bytes.
    destruct (f_halted s) eqn:Ehf.
    + rewrite (x64_ip_dynamic_run_halted f prog (x64_program_bytes prog)
        {| ips_full := s;
           ips_ip := x64_block_offset prog (f_pc s) |}).
      2: { cbn. exact Ehf. }
      cbn [x64_driver_run]. rewrite Ehf. reflexivity.
    + destruct (nth_error prog (f_pc s)) as [ins|] eqn:Hnth.
      * rewrite (x64_ip_dynamic_run_step f prog (x64_program_bytes prog)
          {| ips_full := s;
             ips_ip := x64_block_offset prog (f_pc s) |}
          ins
          (x64_block_offset prog (f_pc s) +
             List.length (x64_block_bytes ins))
          (x64_block_exec ins (f_exec s))).
        2: { cbn. exact Ehf. }
        2: { cbn. exact Hnth. }
        2: { cbn. apply x64_flat_block_exec with (prog := prog)
               (pc := f_pc s) (ins := ins); assumption. }
        rewrite x64_ip_advance_at_block.
        cbn [x64_driver_run]. rewrite Ehf, Hnth.
        apply IH; [reflexivity|exact Hwf].
      * rewrite (x64_ip_dynamic_run_none f prog (x64_program_bytes prog)
          {| ips_full := s;
             ips_ip := x64_block_offset prog (f_pc s) |}).
        2: { cbn. exact Ehf. }
        2: { cbn. exact Hnth. }
        cbn [x64_driver_run]. rewrite Ehf, Hnth. reflexivity.
Qed.

(** ** Concrete assembled fixture *)

Definition fixture_x64_ip_initial (s : X64FullState) : X64IpState :=
  {| ips_full := s;
     ips_ip := x64_block_offset fixture_prog_full (f_pc s) |}.

Theorem fixture_x64_ip_dynamic_run_eq_driver :
  forall fuel s,
    ips_full (x64_ip_dynamic_run fuel fixture_prog_full fixture_x64
      (fixture_x64_ip_initial s)) =
    x64_driver_run fuel fixture_prog_full s.
Proof.
  intros fuel s.
  apply x64_ip_dynamic_run_eq_driver.
  - reflexivity.
  - exact fixture_x64_prog_blocks_wf.
Qed.

Print Assumptions x64_flat_block_decode.
Print Assumptions x64_flat_block_exec.
Print Assumptions x64_rebuild_full_state_at_block.
Print Assumptions x64_ip_advance_at_block.
Print Assumptions x64_ip_dynamic_run_eq_driver.
Print Assumptions fixture_x64_ip_dynamic_run_eq_driver.
