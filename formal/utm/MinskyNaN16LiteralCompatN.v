(** * N = 256 safety compatibility lemmas *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralPuts
  MinskyNaN16LiteralMemory MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralCompatExecN.

Lemma LPInstrSideN_256_iff :
  forall L ins, LPInstrSideN 256 L ins <-> LPInstrSide L ins.
Proof.
  intros L ins. unfold LPInstrSideN, LPInstrSide.
  unfold image_len_of, str_lo_of, tape_hi_of, tape_lo.
  destruct ins; cbn; tauto.
Qed.

Lemma lp_run_safeN_256_iff :
  forall fuel L prog,
    lp_run_safeN 256 fuel L prog <-> lp_run_safe fuel L prog.
Proof.
  induction fuel as [|fuel IH]; intros L prog.
  - cbn; tauto.
  - cbn [lp_run_safeN lp_run_safe].
    rewrite mem_getN_256.
    destruct (lp_halted L) eqn:E.
    + tauto.
    + destruct (decode_word_p (mem_get (lp_mem L) (lp_pc L))) as [ins|].
      * rewrite lp_execN_256.
        split.
        -- intros (Hn & Hs & Ht).
           rewrite lp_execN_256 in Ht.
           split.
           ++ exact Hn.
           ++ split.
              ** exact (proj1 (LPInstrSideN_256_iff L ins) Hs).
              ** exact (proj1 (IH (lp_exec L ins) prog) Ht).
        -- intros (Hn & Hs & Ht). split.
           ++ exact Hn.
           ++ split.
              ** exact (proj2 (LPInstrSideN_256_iff L ins) Hs).
              ** exact (proj2 (IH (lp_exec L ins) prog) Ht).
      * tauto.
Qed.

Print Assumptions lp_execN_256.
Print Assumptions lp_runN_256.
Print Assumptions lp_run_safeN_256_iff.
