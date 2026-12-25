From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.
From NaNLM Require Import MinskyTable MinskyWideSource MinskyLeftInfinite
  MinskyLeftInfiniteEncode MinskyLeftInfiniteSentinel
  MinskyLeftInfiniteClockRun MinskyLeftInfiniteUniversality
  MinskyNaN16Universality MinskyNaN16LiteralMachine
  MinskyNaN16LiteralUnifiedP1 MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16LiteralUnifiedP1L MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1R3 MinskyNaN16LiteralUnifiedP1RF
  MinskyNaN16LiteralUnifiedP1W MinskyNaN16LiteralUnifiedP2
  MinskyNaN16LiteralUnifiedP2R MinskyNaN16LiteralUnifiedP2S
  MinskyNaN16LiteralUnifiedP3R.

Open Scope nat_scope.

Fixpoint first_halt_cfg (fuel i : nat) (c : Config) : nat :=
  match fuel with
  | O => i
  | S f => if c_halted c then i else first_halt_cfg f (S i) (step c)
  end.

Eval vm_compute in (p1_native_m,
  first_halt_cfg (p1_native_m + 2) 0
    (lic_native_init [p1_row] p1_start p1_native_m)).
Eval vm_compute in (p1f_native_m,
  first_halt_cfg (p1f_native_m + 2) 0
    (lic_native_init p1r_rows p1f_start p1f_native_m)).
Eval vm_compute in (p1l_native_m,
  first_halt_cfg (p1l_native_m + 2) 0
    (lic_native_init p1l_rows p1l_start p1l_native_m)).
Eval vm_compute in (p1r_native_m,
  first_halt_cfg (p1r_native_m + 2) 0
    (lic_native_init p1r_rows p1r_start p1r_native_m)).
Eval vm_compute in (p1r3_native_m,
  first_halt_cfg (p1r3_native_m + 2) 0
    (lic_native_init p1r_rows p1r3_start p1r3_native_m)).
Eval vm_compute in (p1rf_native_m,
  first_halt_cfg (p1rf_native_m + 2) 0
    (lic_native_init [p1_row] p1rf_start p1rf_native_m)).
Eval vm_compute in (p1w_native_m,
  first_halt_cfg (p1w_native_m + 2) 0
    (lic_native_init p1w_rows p1w_start p1w_native_m)).
Eval vm_compute in (p2_native_m,
  first_halt_cfg (p2_native_m + 2) 0
    (lic_native_init p2_rows p2_start p2_native_m)).
Eval vm_compute in (p2r_native_m,
  first_halt_cfg (p2r_native_m + 2) 0
    (lic_native_init p2r_rows p2r_start p2r_native_m)).
Eval vm_compute in (p2s_native_m,
  first_halt_cfg (p2s_native_m + 2) 0
    (lic_native_init p2_rows p2s_start p2s_native_m)).
Eval vm_compute in (p3r_native_m,
  first_halt_cfg (p3r_native_m + 2) 0
    (lic_native_init p3r_rows p3r_start p3r_native_m)).
