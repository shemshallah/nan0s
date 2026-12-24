(** * Linear instruction-pointer fetch/decode loop for encoded blocks

    [x64_cursor_exec] consumes the flat encoded byte stream one x86
    instruction at a time: each step decodes the next instruction at the
    current byte cursor, executes it in [X64ExecState], and advances the
    instruction pointer [ip] by that instruction's encoded length.
    [x64_decode_cursor] records only the decoded instruction sequence.

    For every well-formed encoded instruction list (in particular every
    instruction block and the whole assembled fixture program), the
    linear loops recover the expected instruction sequence and state,
    and advance the instruction pointer by exactly the encoded byte
    length. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralPuts
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86Fetch.

Open Scope nat_scope.

(** ** Linear decode cursor *)

Fixpoint x64_decode_cursor (steps : nat) (bytes : list N)
    : option (list X64Instr * list N) :=
  match steps with
  | O => Some ([], bytes)
  | S k =>
      match x64_decode bytes with
      | Some (i, rest) =>
          match x64_decode_cursor k rest with
          | Some (is, rest') => Some (i :: is, rest')
          | None => None
          end
      | None => None
      end
  end.

Lemma x64_decode_cursor_encode :
  forall is rest,
    Forall x64_wf is ->
    x64_decode_cursor (List.length is) (x64_encode_program is ++ rest) =
    Some (is, rest).
Proof.
  induction is as [|i is IH]; intros rest Hwf.
  - reflexivity.
  - inversion Hwf as [|? ? Hi His]; subst.
    change (match x64_decode
        ((x64_encode i ++ x64_encode_program is) ++ rest) with
      | Some (i0, rest0) =>
          match x64_decode_cursor (List.length is) rest0 with
          | Some (is0, rest1) => Some (i0 :: is0, rest1)
          | None => None
          end
      | None => None
      end = Some (i :: is, rest)).
    rewrite <- app_assoc.
    rewrite (x64_decode_encode i (x64_encode_program is ++ rest) Hi).
    cbn.
    rewrite (IH rest His).
    reflexivity.
Qed.

(** ** Linear instruction-pointer execute loop *)

Fixpoint x64_cursor_exec (steps : nat) (bytes : list N) (ip : nat)
    (s : X64ExecState) : option (nat * X64ExecState) :=
  match steps with
  | O => Some (ip, s)
  | S k =>
      match x64_decode bytes with
      | Some (i, rest) =>
          x64_cursor_exec k rest
            (ip + List.length (x64_encode i)) (x64_exec_instr i s)
      | None => None
      end
  end.

Lemma x64_cursor_exec_encode :
  forall is rest ip s,
    Forall x64_wf is ->
    x64_cursor_exec (List.length is)
      (x64_encode_program is ++ rest) ip s =
    Some (ip + List.length (x64_encode_program is), x64_exec_list is s).
Proof.
  induction is as [|i is IH]; intros rest ip s Hwf.
  - cbn [List.length x64_encode_program map concat x64_cursor_exec
         x64_exec_list].
    rewrite Nat.add_0_r. reflexivity.
  - inversion Hwf as [|? ? Hi His]; subst.
    change (match x64_decode
        ((x64_encode i ++ x64_encode_program is) ++ rest) with
      | Some (i0, rest0) =>
          x64_cursor_exec (List.length is) rest0
            (ip + List.length (x64_encode i0)) (x64_exec_instr i0 s)
      | None => None
      end =
      Some (ip + List.length (x64_encode i ++ x64_encode_program is),
            x64_exec_list is (x64_exec_instr i s))).
    rewrite <- app_assoc.
    rewrite (x64_decode_encode i (x64_encode_program is ++ rest) Hi).
    cbn.
    rewrite (IH rest (ip + List.length (x64_encode i))
      (x64_exec_instr i s) His).
    rewrite List.length_app, <- Nat.add_assoc.
    reflexivity.
Qed.

(** ** Whole encoded blocks and flat programs *)

Theorem x64_ip_block_decode :
  forall ins rest,
    x64_block_wf ins ->
    x64_decode_cursor (List.length (x64_block ins))
      (x64_block_bytes ins ++ rest) =
    Some (x64_block ins, rest).
Proof.
  intros ins rest Hwf.
  unfold x64_block_bytes.
  apply x64_decode_cursor_encode. exact Hwf.
Qed.

Theorem x64_ip_block_exec :
  forall ins rest ip s,
    x64_block_wf ins ->
    x64_cursor_exec (List.length (x64_block ins))
      (x64_block_bytes ins ++ rest) ip s =
    Some (ip + List.length (x64_block_bytes ins), x64_block_exec ins s).
Proof.
  intros ins rest ip s Hwf.
  unfold x64_block_bytes, x64_block_exec.
  apply x64_cursor_exec_encode. exact Hwf.
Qed.

Lemma x64_program_wf_of_blocks :
  forall prog,
    Forall x64_block_wf prog ->
    Forall x64_wf (x64_program prog).
Proof.
  intros prog Hwf. unfold x64_program.
  induction Hwf as [|ins prog Hins Hprog IH].
  - cbn [map concat]. constructor.
  - cbn [map concat]. apply Forall_app. split; assumption.
Qed.

Theorem x64_ip_program_decode :
  forall prog rest,
    Forall x64_block_wf prog ->
    x64_decode_cursor (List.length (x64_program prog))
      (x64_encode_program (x64_program prog) ++ rest) =
    Some (x64_program prog, rest).
Proof.
  intros prog rest Hwf.
  apply x64_decode_cursor_encode.
  apply x64_program_wf_of_blocks. exact Hwf.
Qed.

Theorem x64_ip_program_exec :
  forall prog rest ip s,
    Forall x64_block_wf prog ->
    x64_cursor_exec (List.length (x64_program prog))
      (x64_encode_program (x64_program prog) ++ rest) ip s =
    Some (ip + List.length (x64_encode_program (x64_program prog)),
          x64_exec_list (x64_program prog) s).
Proof.
  intros prog rest ip s Hwf.
  apply x64_cursor_exec_encode.
  apply x64_program_wf_of_blocks. exact Hwf.
Qed.

(** ** Concrete assembled fixture program *)

Theorem fixture_x64_ip_program_decode :
  forall rest,
    x64_decode_cursor (List.length (x64_program fixture_prog_full))
      (fixture_x64 ++ rest) =
    Some (x64_program fixture_prog_full, rest).
Proof.
  intros rest. unfold fixture_x64.
  apply x64_ip_program_decode.
  exact fixture_x64_prog_blocks_wf.
Qed.

Theorem fixture_x64_ip_program_exec :
  forall rest ip s,
    x64_cursor_exec (List.length (x64_program fixture_prog_full))
      (fixture_x64 ++ rest) ip s =
    Some (ip + List.length fixture_x64,
          x64_exec_list (x64_program fixture_prog_full) s).
Proof.
  intros rest ip s. unfold fixture_x64.
  apply x64_ip_program_exec.
  exact fixture_x64_prog_blocks_wf.
Qed.

Print Assumptions x64_decode_cursor_encode.
Print Assumptions x64_cursor_exec_encode.
Print Assumptions x64_ip_block_decode.
Print Assumptions x64_ip_block_exec.
Print Assumptions x64_program_wf_of_blocks.
Print Assumptions x64_ip_program_decode.
Print Assumptions x64_ip_program_exec.
Print Assumptions fixture_x64_ip_program_decode.
Print Assumptions fixture_x64_ip_program_exec.
