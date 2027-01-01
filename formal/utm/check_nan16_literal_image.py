#!/usr/bin/env python3
"""Check the in-repo literal NaN16 image dumps for ISA-OBL-2.

The Coq file [MinskyNaN16LiteralImage.v] proves slice facts about
[LiteralImageData.literal_image].  This script anchors that Coq list to the
assembled text image and to the pinned assembler output.

Artifacts (all paths relative to the repository root):

  mth/tests/mth_minsky_test.nas
      pinned source, sha256
      173666f7635ffa3c942a6a251eb9c4874e686a45df0ca68c97ad50e9195d112e
  formal/utm/data/mth_minsky_test.nan
      exact assembler text output ("LC_ALL=C gawk -f nmk.awk -v CMD=emit"),
      4366 words, 141409 bytes, sha256
      f78ccb99eb0843b849a2560e0d27a09606c787a94366562a6a90b2c606c0bf77
  formal/utm/data/mth_minsky_test.words
      one lowercase 16-hex-digit word per line, 4366 lines, sha256
      43fbe83226221463b91d99862eba53cdb61a2fb7ba59d397abc755af4522a7d7
  formal/utm/data/mth_minsky_test.le64.bin
      assembled image as 4366 little-endian 64-bit words, 34928 bytes, sha256
      ab6088d26bb8bef5acce811c15c87f19200374d181ad9cd39b2a2f385a63ef76
  formal/utm/LiteralImageData.v
      generated Coq [N] list; must equal the .words file.

The script does not run Coq.  Use [coqc] on the two Coq files for that.

Exit codes: 0 all checks pass, 1 a check failed, 2 usage/IO error.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

NAS = ROOT / "mth/tests/mth_minsky_test.nas"
NAN = ROOT / "formal/utm/data/mth_minsky_test.nan"
WORDS = ROOT / "formal/utm/data/mth_minsky_test.words"
LE64_BIN = ROOT / "formal/utm/data/mth_minsky_test.le64.bin"
COQ = ROOT / "formal/utm/LiteralImageData.v"
COQ_BUILDER = ROOT / "formal/utm/MinskyNaN16LiteralImageN.v"
COQ_UNIFIED = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedN.v"
COQ_FLAT = ROOT / "formal/utm/MinskyNaN16LiteralFlatMemory.v"
COQ_X86 = ROOT / "formal/utm/MinskyNaN16LiteralX86.v"
COQ_X86_REFINE = ROOT / "formal/utm/MinskyNaN16LiteralX86Refine.v"
COQ_X86_OUTPUT = ROOT / "formal/utm/MinskyNaN16LiteralX86Output.v"
COQ_X86_SAFE = ROOT / "formal/utm/MinskyNaN16LiteralX86SafeBridge.v"
COQ_WORD_BOUNDS = ROOT / "formal/utm/MinskyNaN16LiteralWordBounds.v"
COQ_X86_INITIAL = ROOT / "formal/utm/MinskyNaN16LiteralX86Initial.v"
COQ_X86_INVARIANTS = ROOT / "formal/utm/MinskyNaN16LiteralX86Invariants.v"
COQ_X86_CONCRETE = ROOT / "formal/utm/MinskyNaN16LiteralX86Concrete.v"
COQ_X86_ALWAYS_RIGHT = ROOT / "formal/utm/MinskyNaN16LiteralX86AlwaysRight.v"
COQ_X86_LOOP_HALT = ROOT / "formal/utm/MinskyNaN16LiteralX86LoopHalt.v"
COQ_X86_UNIVERSALITY = ROOT / "formal/utm/MinskyNaN16LiteralX86Universality.v"
COQ_X86_MAIN_EXIT = ROOT / "formal/utm/MinskyNaN16LiteralX86MainExit.v"
COQ_X86_PUTS_HALT = ROOT / "formal/utm/MinskyNaN16LiteralX86PutsHalt.v"
COQ_X86_MAIN_HALT = ROOT / "formal/utm/MinskyNaN16LiteralX86MainHalt.v"
COQ_X86_MAIN_PREFIX = ROOT / "formal/utm/MinskyNaN16LiteralX86MainPrefix.v"
COQ_X86_MAIN_COMPARE = ROOT / "formal/utm/MinskyNaN16LiteralX86MainCompare.v"
COQ_X86_MAIN_ARITH = ROOT / "formal/utm/MinskyNaN16LiteralX86MainArith.v"
COQ_X86_MAIN_TEST = ROOT / "formal/utm/MinskyNaN16LiteralX86MainTest.v"
COQ_X86_BINARY_HALT = ROOT / "formal/utm/MinskyNaN16LiteralX86BinaryHalt.v"
COQ_X86_CONCRETE_BINARY_HALT = ROOT / "formal/utm/MinskyNaN16LiteralX86ConcreteBinaryHalt.v"
COQ_X86_FAMILY_BINARY_HALT = ROOT / "formal/utm/MinskyNaN16LiteralX86FamilyBinaryHalt.v"
COQ_X86_BINARY_HALT_PC = ROOT / "formal/utm/MinskyNaN16LiteralX86BinaryHaltPC.v"
COQ_X64_RUN_PROJECTION = ROOT / "formal/utm/MinskyNaN16LiteralX64RunProjection.v"
COQ_X64_BINARY_HALT = ROOT / "formal/utm/MinskyNaN16LiteralX64BinaryHalt.v"
COQ_X64_ALWAYS_RIGHT = ROOT / "formal/utm/MinskyNaN16LiteralX64AlwaysRight.v"
COQ_X64_FAMILY_BINARY_HALT = ROOT / "formal/utm/MinskyNaN16LiteralX64FamilyBinaryHalt.v"
COQ_X64_UNIVERSALITY = ROOT / "formal/utm/MinskyNaN16LiteralX64Universality.v"
COQ_X64_ARCHITECTURE_CAPSTONE = ROOT / "formal/utm/MinskyNaN16LiteralX64ArchitectureCapstone.v"
COQ_X64_FAMILY_MORE = ROOT / "formal/utm/MinskyNaN16LiteralX64FamilyMore.v"
COQ_X64_FAMILY_EXTRA = ROOT / "formal/utm/MinskyNaN16LiteralX64FamilyExtra.v"
COQ_X64_FAMILY_BOUNDARIES = ROOT / "formal/utm/MinskyNaN16LiteralX64FamilyBoundaries.v"
COQ_X64_OUTPUT_CAPSTONE = ROOT / "formal/utm/MinskyNaN16LiteralX64OutputCapstone.v"
COQ_X86_REFISA_BRIDGE = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaBridge.v"
COQ_X86_REFISA_HWR = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaHwr.v"
COQ_X86_REFISA_HWR_DEMO = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaHwrDemo.v"
COQ_X86_REFISA_SHADOW = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaShadow.v"
COQ_X86_REFISA_BLOCK = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaBlock.v"
COQ_X86_REFISA_CONTROL = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaControl.v"
COQ_X86_REFISA_HWRLP = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaHwrLp.v"
COQ_X86_REFISA_FIXTURE = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaFixture.v"
COQ_X86_REFISA_CAPSTONE = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaCapstone.v"
COQ_X86_REFISA_FULL_CHECK_FIXTURE = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaFullCheckFixture.v"
COQ_X64_REFERENCE_UNIVERSALITY_SPLIT = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceUniversalitySplit.v"
COQ_X64_REFERENCE_CONCRETE = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceConcrete.v"
COQ_X64_REFERENCE_CONCRETE_LOOKUP = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceConcreteLookup.v"
COQ_X64_REFERENCE_CONCRETE_LEFT = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceConcreteLeft.v"
COQ_X64_REFERENCE_CONCRETE_CAPSTONE = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceConcreteCapstone.v"
COQ_X64_REFERENCE_CONCRETE_WIDE = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceConcreteWide.v"
COQ_X64_REFERENCE_CONCRETE_THREE = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceConcreteThree.v"
COQ_X64_REFERENCE_CONCRETE_LOOKUP_TWO = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceConcreteLookupTwo.v"
COQ_X64_REFERENCE_WINDOW = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceWindow.v"
COQ_X64_RESIDUAL = ROOT / "formal/utm/MinskyNaN16LiteralX64Residual.v"
COQ_X64_CONTROL_RESIDUAL = ROOT / "formal/utm/MinskyNaN16LiteralX64ControlResidual.v"
COQ_X64_SHADOW_RESIDUAL = ROOT / "formal/utm/MinskyNaN16LiteralX64ShadowResidual.v"
COQ_X64_RESIDUAL_UNIVERSALITY = ROOT / "formal/utm/MinskyNaN16LiteralX64ResidualUniversality.v"
COQ_X64_RESIDUAL_CHECK = ROOT / "formal/utm/MinskyNaN16LiteralX64ResidualCheck.v"
COQ_X64_CONTROL_ABSTRACT = ROOT / "formal/utm/MinskyNaN16LiteralX64ControlAbstract.v"
COQ_X64_CONTROL_SHAPE = ROOT / "formal/utm/MinskyNaN16LiteralX64ControlShape.v"
COQ_X64_CONTROL_SIM_AUX = ROOT / "formal/utm/MinskyNaN16LiteralX64ControlSimAux.v"
COQ_X64_CONTROL_RESIDUAL_SOUND = ROOT / "formal/utm/MinskyNaN16LiteralX64ControlResidualSound.v"
COQ_X64_CONTROL_SIM_STEP_AUX = ROOT / "formal/utm/MinskyNaN16LiteralX64ControlSimStepAux.v"
COQ_X64_CONTROL_STEP_FIELDS = ROOT / "formal/utm/MinskyNaN16LiteralX64ControlStepFields.v"
COQ_X64_BIT32_AUDIT = ROOT / "formal/utm/MinskyNaN16LiteralX64Bit32Audit.v"
COQ_X64_BIT32_BRIDGE = ROOT / "formal/utm/MinskyNaN16LiteralX64Bit32Bridge.v"
COQ_X64_CONTROL_STEP = ROOT / "formal/utm/MinskyNaN16LiteralX64ControlStep.v"
COQ_X64_CONTROL_RUN = ROOT / "formal/utm/MinskyNaN16LiteralX64ControlRun.v"
COQ_X64_ADDRESS_RESIDUAL = ROOT / "formal/utm/MinskyNaN16LiteralX64AddressResidual.v"
COQ_X64_UNCONDITIONAL = ROOT / "formal/utm/MinskyNaN16LiteralX64Unconditional.v"
COQ_X64_REFERENCE_BINARY = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceBinary.v"
COQ_X64_HEAD_WINDOW = ROOT / "formal/utm/MinskyNaN16LiteralX64HeadWindow.v"
COQ_X64_BINARY_DIRECT = ROOT / "formal/utm/MinskyNaN16LiteralX64BinaryDirect.v"
COQ_X64_FAMILY_DIRECT = ROOT / "formal/utm/MinskyNaN16LiteralX64FamilyDirect.v"
COQ_X64_CLOCK_WINDOW = ROOT / "formal/utm/MinskyNaN16LiteralX64ClockWindow.v"
COQ_X64_ALWAYS_RIGHT_CLOCK = ROOT / "formal/utm/MinskyNaN16LiteralX64AlwaysRightClock.v"
COQ_X64_ALWAYS_RIGHT_CLOCK_IFF = ROOT / "formal/utm/MinskyNaN16LiteralX64AlwaysRightClockIff.v"
COQ_X64_CLOCK_FAMILY = ROOT / "formal/utm/MinskyNaN16LiteralX64ClockFamily.v"
COQ_X64_SOURCE_CLOCK = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceClock.v"
COQ_X64_SOURCE_CLOCK_FAMILY = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceClockFamily.v"
COQ_X64_SOURCE_CLOCK_LEFT = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceClockLeft.v"
COQ_X64_SOURCE_CLOCK_FAMILIES = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceClockFamilies.v"
COQ_X64_SOURCE_CLOCK_CONCRETE = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceClockConcrete.v"
COQ_X64_SOURCE_CLOCK_CONCRETE_IFF = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceClockConcreteIff.v"
COQ_X64_SOURCE_CLOCK_ALIASES = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceClockAliases.v"
COQ_X64_SOURCE_CLOCK_BASE = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceClockBase.v"
COQ_X64_SOURCE_BOUNDED = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceBounded.v"
COQ_X64_SOURCE_BOUNDED_P1F = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceBoundedP1F.v"
COQ_X64_SOURCE_BOUNDED_CONCRETE = ROOT / "formal/utm/MinskyNaN16LiteralX64SourceBoundedConcrete.v"
COQ_X86_SOURCE_CLOCK = ROOT / "formal/utm/MinskyNaN16LiteralX86SourceClock.v"
COQ_X86_SOURCE_CLOCK_CONCRETE = ROOT / "formal/utm/MinskyNaN16LiteralX86SourceClockConcrete.v"
COQ_A64_ASM = ROOT / "formal/utm/MinskyNaN16LiteralA64Asm.v"
COQ_A64_EXEC = ROOT / "formal/utm/MinskyNaN16LiteralA64Exec.v"
COQ_A64_DECODE = ROOT / "formal/utm/MinskyNaN16LiteralA64Decode.v"
COQ_A64_STEP = ROOT / "formal/utm/MinskyNaN16LiteralA64Step.v"
COQ_A64_HELPERS = ROOT / "formal/utm/MinskyNaN16LiteralA64Helpers.v"
COQ_A64_CLS = ROOT / "formal/utm/MinskyNaN16LiteralA64Cls.v"
COQ_A64_HEAD_CLASS = ROOT / "formal/utm/MinskyNaN16LiteralA64HeadClass.v"
COQ_A64_GUEST = ROOT / "formal/utm/MinskyNaN16LiteralA64Guest.v"
COQ_A64_HANDLERS = ROOT / "formal/utm/MinskyNaN16LiteralA64Handlers.v"
COQ_X86_SOURCE_CLOCK_IFF = ROOT / "formal/utm/MinskyNaN16LiteralX86SourceClockIff.v"
COQ_X86_COUNTER_NECESSITY = ROOT / "formal/utm/MinskyNaN16LiteralX86CounterNecessity.v"
COQ_X86_SOURCE_BOUNDED = ROOT / "formal/utm/MinskyNaN16LiteralX86SourceBounded2Pow20.v"
COQ_X64_COUNTER_NECESSITY = ROOT / "formal/utm/MinskyNaN16LiteralX64CounterNecessity.v"
COQ_X64_CLOCK_BOUNDED_REFLECTION = ROOT / "formal/utm/MinskyNaN16LiteralX64ClockBoundedReflection.v"
COQ_MASTER_CAPSTONE = ROOT / "formal/utm/MinskyNaN16LiteralMasterCapstone.v"
COQ_EXTERNAL_FIXTURE_ANCHORS = ROOT / "formal/utm/MinskyNaN16LiteralExternalFixtureAnchors.v"
COQ_X86_REFISA_DYNAMIC = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaDynamic.v"
COQ_X86_REFISA_EXTERNAL_VECTORS = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaExternalVectors.v"
COQ_X86_REFISA_CONDITION_AUDIT = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaConditionAudit.v"
X86_REFISA_EXTERNAL_CHECK = ROOT / "formal/utm/check_x64_ref_isa_external.py"
X86_REFISA_EXTERNAL_AUDIT = ROOT / "formal/utm/data/x64_ref_isa_external_audit.json"
COQ_X86_REFISA_INITIAL = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaInitial.v"
COQ_X86_REFISA_EMBEDDED = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaEmbedded.v"
COQ_X86_REFISA_EMBEDDED_INITIAL = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaEmbeddedInitial.v"
COQ_X64_FULL_REFERENCE_CHECK = ROOT / "formal/utm/MinskyNaN16LiteralX64FullReferenceCheck.v"
COQ_X64_REFERENCE_UNIVERSALITY = ROOT / "formal/utm/MinskyNaN16LiteralX64ReferenceUniversality.v"
COQ_LITERAL_VM_PROJECTION = ROOT / "formal/utm/MinskyNaN16LiteralVMProjection.v"
COQ_ARCHITECTURE_CAPSTONE = ROOT / "formal/utm/MinskyNaN16LiteralArchitectureCapstone.v"
COQ_X64_FAMILY_WRAPPERS = ROOT / "formal/utm/MinskyNaN16LiteralX64FamilyWrappers.v"
COQ_X64_FAMILY_WIDTH = ROOT / "formal/utm/MinskyNaN16LiteralX64FamilyWidth.v"
COQ_UNIFIED_P1 = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP1.v"
COQ_LEFT_CLASSES = ROOT / "formal/utm/MinskyLeftInfiniteClasses.v"
COQ_UNIFIED_P1R = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP1R.v"
COQ_UNIFIED_P1F = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP1F.v"
COQ_UNIFIED_P1R3 = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP1R3.v"
COQ_UNIFIED_P1RFAM = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP1RFam.v"
COQ_UNIFIED_P1FFAM = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP1FFam.v"
COQ_UNIFIED_P1L = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP1L.v"
COQ_UNIFIED_P1RF = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP1RF.v"
COQ_UNIFIED_P1W = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP1W.v"
COQ_UNIFIED_P1WFAM = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP1WFam.v"
COQ_UNIFIED_P2 = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP2.v"
COQ_UNIFIED_P2S = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP2S.v"
COQ_UNIFIED_P2R = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP2R.v"
COQ_UNIFIED_P2RFAM = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP2RFam.v"
COQ_UNIFIED_P3R = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP3R.v"
COQ_UNIFIED_P3RFAM = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedP3RFam.v"
COQ_UNIFIED_PWRIGHT = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedPWRight.v"
COQ_UNIFIED_PWLOOKUP = ROOT / "formal/utm/MinskyNaN16LiteralUnifiedPWLookup.v"
COQ_X86_ASM = ROOT / "formal/utm/MinskyNaN16LiteralX86Asm.v"
COQ_X86_EXEC = ROOT / "formal/utm/MinskyNaN16LiteralX86Exec.v"
COQ_X86_EXEC_MEM = ROOT / "formal/utm/MinskyNaN16LiteralX86ExecMem.v"
COQ_X86_EXEC_FULL = ROOT / "formal/utm/MinskyNaN16LiteralX86ExecFull.v"
COQ_X86_EXEC_CONTROL = ROOT / "formal/utm/MinskyNaN16LiteralX86ExecControl.v"
COQ_X86_DRIVER = ROOT / "formal/utm/MinskyNaN16LiteralX86Driver.v"
COQ_X86_FULLRUN = ROOT / "formal/utm/MinskyNaN16LiteralX86FullRun.v"
COQ_X64_INITIAL = ROOT / "formal/utm/MinskyNaN16LiteralX64Initial.v"
COQ_X64_FULLRUN = ROOT / "formal/utm/MinskyNaN16LiteralX64FullRun.v"
COQ_X86_FETCH = ROOT / "formal/utm/MinskyNaN16LiteralX86Fetch.v"
COQ_X86_IPLOOP = ROOT / "formal/utm/MinskyNaN16LiteralX86IpLoop.v"
COQ_X86_IPSTEP = ROOT / "formal/utm/MinskyNaN16LiteralX86IpStep.v"
COQ_X86_IPALL = ROOT / "formal/utm/MinskyNaN16LiteralX86IpAll.v"
COQ_X86_IPPROGRAM = ROOT / "formal/utm/MinskyNaN16LiteralX86IpProgram.v"
COQ_X86_IPCONCRETE = ROOT / "formal/utm/MinskyNaN16LiteralX86IpConcrete.v"
COQ_X86_BYTECTL = ROOT / "formal/utm/MinskyNaN16LiteralX86ByteControl.v"
COQ_X86_HWBLOCK = ROOT / "formal/utm/MinskyNaN16LiteralX86HwBlock.v"
COQ_X86_RELOCLAYOUT = ROOT / "formal/utm/MinskyNaN16LiteralX86RelocLayout.v"
COQ_X86_RELOCPROG = ROOT / "formal/utm/MinskyNaN16LiteralX86RelocProgram.v"
COQ_X86_RELOCSTEP = ROOT / "formal/utm/MinskyNaN16LiteralX86RelocStep.v"
COQ_X86_RELOCRUN = ROOT / "formal/utm/MinskyNaN16LiteralX86RelocRun.v"
COQ_X86_RELOCFIXTURE = ROOT / "formal/utm/MinskyNaN16LiteralX86RelocFixture.v"
COQ_X86_RELOCFIXTURERUN = ROOT / "formal/utm/MinskyNaN16LiteralX86RelocFixtureRun.v"
COQ_X86_STACKMEM = ROOT / "formal/utm/MinskyNaN16LiteralX86StackMemory.v"
COQ_X86_OUTPUTDEV = ROOT / "formal/utm/MinskyNaN16LiteralX86OutputDevice.v"
COQ_X86_OUTPUTDEVFIX = ROOT / "formal/utm/MinskyNaN16LiteralX86OutputDeviceFixture.v"
COQ_X86_HOOKGROUND = ROOT / "formal/utm/MinskyNaN16LiteralX86HookGrounding.v"
COQ_X86_STACKMEMRUN = ROOT / "formal/utm/MinskyNaN16LiteralX86StackMemoryRun.v"
COQ_X86_STACKSEM = ROOT / "formal/utm/MinskyNaN16LiteralX86StackSemantics.v"
COQ_X86_REFISADATA = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaData.v"
COQ_X86_REFISA = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsa.v"
COQ_X86_REFISADEMO = ROOT / "formal/utm/MinskyNaN16LiteralX86RefIsaDemo.v"
COQ_X86_RELOCRUNDEMO = ROOT / "formal/utm/MinskyNaN16LiteralX86RelocRunDemo.v"
COQ_X86_RELOCPROGDEMO = ROOT / "formal/utm/MinskyNaN16LiteralX86RelocProgramDemo.v"
COQ_X86_RELOCDEMO = ROOT / "formal/utm/MinskyNaN16LiteralX86RelocDemo.v"
COQ_X86_OUTPUTDEMO = ROOT / "formal/utm/MinskyNaN16LiteralX86OutputDemo.v"
COQ_X86_CALLDEMO = ROOT / "formal/utm/MinskyNaN16LiteralX86CallDemo.v"
COQ_X86_RETPDEMO = ROOT / "formal/utm/MinskyNaN16LiteralX86RetpDemo.v"
COQ_X86_MEMDEMO = ROOT / "formal/utm/MinskyNaN16LiteralX86MemDemo.v"

NAS_SHA256 = "173666f7635ffa3c942a6a251eb9c4874e686a45df0ca68c97ad50e9195d112e"
NAN_SHA256 = "f78ccb99eb0843b849a2560e0d27a09606c787a94366562a6a90b2c606c0bf77"
WORDS_SHA256 = "43fbe83226221463b91d99862eba53cdb61a2fb7ba59d397abc755af4522a7d7"
LITERAL_IMAGE_LE_SHA256 = "ab6088d26bb8bef5acce811c15c87f19200374d181ad9cd39b2a2f385a63ef76"
NAN_NMK_SHA256 = "587116bdffc7715d0dffd6846767dbda76a9d14b55085e9ed8ed08cbdfe1009b"
WORD_COUNT = 4366

LINE_RE = re.compile(
    r"^([0-9A-F]{4})_([0-9A-F]{8})_([0-9A-F]{4})\s+;\s+(\d+)\b"
)
COQ_WORD_RE = re.compile(r"^\s*0x([0-9A-Fa-f]{16})\s*;?\s*$")


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    return sha256_bytes(path.read_bytes())


def parse_nan(path: Path) -> list[str]:
    words: list[str] = []
    for lineno, line in enumerate(path.read_text().splitlines(), 1):
        match = LINE_RE.match(line)
        if not match:
            continue
        index = int(match.group(4))
        if index != len(words):
            raise ValueError(
                f"{path.name}:{lineno}: word index {index}, expected {len(words)}"
            )
        words.append((match.group(1) + match.group(2) + match.group(3)).lower())
    return words


def parse_words(path: Path) -> list[str]:
    words = [line.strip() for line in path.read_text().splitlines() if line.strip()]
    bad = [w for w in words if not re.fullmatch(r"[0-9a-f]{16}", w)]
    if bad:
        raise ValueError(f"{path.name}: malformed word line {bad[0]!r}")
    return words


def parse_coq_words(path: Path) -> list[str]:
    words: list[str] = []
    inside = False
    for line in path.read_text().splitlines():
        if line.startswith("Definition literal_image : list N := ["):
            inside = True
            continue
        if not inside:
            continue
        if line.strip() == "].":
            break
        match = COQ_WORD_RE.match(line)
        if match:
            words.append(match.group(1).lower())
    return words


def coq_source(words: list[str]) -> str:
    """Regenerate LiteralImageData.v from the word dump."""
    out = [
        "(** * Literal assembled image of [mth/tests/mth_minsky_test.nas]",
        "",
        "",
        "    GENERATED FILE.  Do not hand-edit.  Regenerate with",
        "    [python3 formal/utm/check_nan16_literal_image.py --regenerate-coq].",
        "",
        "    Source text: [formal/utm/data/mth_minsky_test.nan], the exact",
        "    [LC_ALL=C gawk -f third_party/nan0s/tools/nmk.awk -v CMD=emit]",
        "    output for the pinned fixture source",
        "    (sha256 173666f7635ffa3c942a6a251eb9c4874e686a45df0ca68c97ad50e9195d112e,",
        "    assembler sha256 587116bdffc7715d0dffd6846767dbda76a9d14b55085e9ed8ed08cbdfe1009b).",
        "",
        "    Assembled image pin (over the exact .nan text bytes):",
        "      f78ccb99eb0843b849a2560e0d27a09606c787a94366562a6a90b2c606c0bf77",
        "",
        "    Word dump pin (over [mth_minsky_test.words], one 16-hex-digit",
        "    word per line, 4366 lines):",
        "      43fbe83226221463b91d99862eba53cdb61a2fb7ba59d397abc755af4522a7d7",
        "",
        "    The [literal_image] list below is this word dump in Coq [N]",
        "    syntax.  [check_nan16_literal_image.py] checks the three",
        "    representations against each other. *)",
        "",
        "From Coq Require Import List Arith NArith.",
        "Import ListNotations.",
        "Open Scope N_scope.",
        "",
        "Definition literal_image_sha256 : N :=",
        "  0xF78CCB99EB0843B849A2560E0D27A09606C787A94366562A6A90B2C606C0BF77.",
        "",
        "Definition literal_words_sha256 : N :=",
        "  0x43FBE83226221463B91D99862EBA53CDB61A2FB7BA59D397ABC755AF4522A7D7.",
        "",
        "Definition literal_image : list N := [",
    ]
    for i, word in enumerate(words):
        out.append(f"  0x{word.upper()}{';' if i + 1 < len(words) else ''}")
    out.extend(
        [
            "].",
            "",
            "Lemma literal_image_length : length literal_image = 4366%nat.",
            "Proof. vm_compute. reflexivity. Qed.",
            "",
        ]
    )
    return "\n".join(out) + "\n"


class Checker:
    def __init__(self) -> None:
        self.failures: list[str] = []
        self.passed = 0

    def check(self, name: str, condition: bool, detail: str = "") -> None:
        if condition:
            self.passed += 1
            print(f"ok   {name}")
        else:
            self.failures.append(f"{name}: {detail}" if detail else name)
            print(f"FAIL {name}" + (f": {detail}" if detail else ""))

    def finish(self) -> int:
        print()
        if self.failures:
            print(f"{len(self.failures)} check(s) failed, {self.passed} passed")
            for failure in self.failures:
                print(f"  - {failure}")
            return 1
        print(f"all {self.passed} checks passed")
        return 0


def check_assembled(verbose: bool) -> int:
    """Re-run the pinned assembler from HEAD and compare the image."""
    checker = Checker()
    nas = NAS
    checker.check(
        "pinned .nas source hash",
        sha256_file(nas) == NAS_SHA256,
        f"got {sha256_file(nas)}",
    )
    try:
        assembler = subprocess.run(
            ["git", "show", "HEAD:third_party/nan0s/tools/nmk.awk"],
            cwd=ROOT,
            check=True,
            capture_output=True,
        ).stdout
    except (OSError, subprocess.CalledProcessError) as exc:
        print(f"cannot read pinned assembler from git: {exc}", file=sys.stderr)
        return 2
    checker.check(
        "pinned assembler hash",
        sha256_bytes(assembler) == NAN_NMK_SHA256,
        f"got {sha256_bytes(assembler)}",
    )
    with tempfile.TemporaryDirectory() as tmp:
        nmk = Path(tmp) / "nmk.awk"
        nmk.write_bytes(assembler)
        output = Path(tmp) / "minsky.nan"
        labels = Path(tmp) / "minsky.labels"
        result = subprocess.run(
            [
                "gawk",
                "-f",
                str(nmk),
                "-v",
                "CMD=emit",
                "-v",
                f"LABELS={labels}",
                str(nas),
            ],
            cwd=ROOT,
            check=False,
            capture_output=True,
            env={**os.environ, "LC_ALL": "C"},
        )
        if result.returncode != 0:
            print(result.stderr.decode(errors="replace"), file=sys.stderr)
        checker.check("assembler exit status", result.returncode == 0)
        if result.returncode == 0:
            output.write_bytes(result.stdout)
            text = output.read_bytes()
            checker.check(
                "assembled image hash",
                sha256_bytes(text) == NAN_SHA256,
                f"got {sha256_bytes(text)}",
            )
            checker.check(
                "assembled word count",
                len(parse_nan(output)) == WORD_COUNT,
                f"got {len(parse_nan(output))}",
            )
            checker.check(
                "byte-identical to in-repo .nan",
                text == NAN.read_bytes(),
            )
            if verbose and labels.exists():
                print("\nlabels:")
                print("\n".join(sorted(labels.read_text().splitlines(), key=lambda s: int(s.split()[1]))))
    return checker.finish()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--assemble",
        action="store_true",
        help="re-run the pinned assembler from git HEAD and compare the image",
    )
    parser.add_argument(
        "--regenerate-coq",
        action="store_true",
        help="rewrite LiteralImageData.v from the checked word dump",
    )
    parser.add_argument("--verbose", action="store_true")
    args = parser.parse_args()

    if args.assemble:
        return check_assembled(args.verbose)

    checker = Checker()
    try:
        nas_hash = sha256_file(NAS)
        nan_hash = sha256_file(NAN)
        words_hash = sha256_file(WORDS)
        nan_words = parse_nan(NAN)
        word_words = parse_words(WORDS)
        coq_words = parse_coq_words(COQ)
    except (OSError, ValueError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2

    checker.check("pinned .nas source hash", nas_hash == NAS_SHA256, f"got {nas_hash}")
    checker.check("assembled image hash", nan_hash == NAN_SHA256, f"got {nan_hash}")
    checker.check("word dump hash", words_hash == WORDS_SHA256, f"got {words_hash}")
    checker.check(
        "assembled word count",
        len(nan_words) == WORD_COUNT,
        f"got {len(nan_words)}",
    )
    checker.check(
        "word dump length",
        len(word_words) == WORD_COUNT,
        f"got {len(word_words)}",
    )
    checker.check(
        "word dump equals parsed .nan",
        word_words == nan_words,
        "first mismatch at "
        + str(next((i for i, (a, b) in enumerate(zip(word_words, nan_words)) if a != b), "length")),
    )
    checker.check(
        "Coq dump length",
        len(coq_words) == WORD_COUNT,
        f"got {len(coq_words)}",
    )
    checker.check(
        "Coq dump equals word dump",
        coq_words == word_words,
        "first mismatch at "
        + str(next((i for i, (a, b) in enumerate(zip(coq_words, word_words)) if a != b), "length")),
    )
    little_endian_image = b"".join(
        int(w, 16).to_bytes(8, "little") for w in word_words
    )
    checker.check(
        "little-endian byte image length",
        len(little_endian_image) == 8 * WORD_COUNT,
        f"got {len(little_endian_image)}",
    )
    checker.check(
        "little-endian byte image hash",
        sha256_bytes(little_endian_image) == LITERAL_IMAGE_LE_SHA256,
        "got " + sha256_bytes(little_endian_image),
    )
    try:
        le64_image = LE64_BIN.read_bytes()
    except OSError as exc:
        checker.check("assembled little-endian binary present", False, str(exc))
        le64_image = b""
    checker.check(
        "assembled little-endian binary length",
        len(le64_image) == 8 * WORD_COUNT,
        f"got {len(le64_image)}",
    )
    checker.check(
        "assembled little-endian binary hash",
        sha256_bytes(le64_image) == LITERAL_IMAGE_LE_SHA256,
        "got " + sha256_bytes(le64_image),
    )
    checker.check(
        "assembled little-endian binary equals word stream",
        le64_image == little_endian_image,
        "first mismatch at "
        + str(next(
            (i for i, (a, b) in enumerate(zip(le64_image, little_endian_image)) if a != b),
            "length",
        )),
    )
    checker.check(
        "assembled binary round-trips to word dump",
        len(le64_image) == 8 * WORD_COUNT
        and [
            int.from_bytes(le64_image[8 * i:8 * i + 8], "little")
            for i in range(WORD_COUNT)
        ] == [int(w, 16) for w in word_words],
    )
    if args.regenerate_coq:
        expected = coq_source(word_words)
        if COQ.read_text() == expected:
            print("LiteralImageData.v already up to date")
        else:
            COQ.write_text(expected)
            print("rewrote LiteralImageData.v from word dump")

    # Coq-side constants that the image file proves against.
    checker.check(
        "literal word 0",
        nan_words[0] == "fff801d00001f8ff",
        f"got {nan_words[0]}",
    )
    checker.check(
        "table base 104 is a data word",
        nan_words[104].endswith("f87f"),
        f"got {nan_words[104]}",
    )
    checker.check(
        "tape base cell 99 payload is 4096",
        int(nan_words[99][4:12], 16) == 4096,
        f"got {int(nan_words[99][4:12], 16)}",
    )

    # Parameterized image-builder gate: N=256 must reproduce the concrete
    # image byte-for-byte, and an N=512 synthetic tape must build the
    # shifted-layout image with the fixed code/data/pad/string blocks.
    prefix = word_words[:4096]
    tape256 = word_words[4096:4352]
    suffix = word_words[4352:]
    checker.check(
        "builder layout slices",
        len(prefix) == 4096 and len(tape256) == 256 and len(suffix) == 14,
        f"got {len(prefix)}/{len(tape256)}/{len(suffix)}",
    )
    built256 = prefix + tape256 + suffix
    checker.check(
        "builder N=256 reproduces literal_image",
        built256 == word_words,
        "first mismatch at "
        + str(next((i for i, (a, b) in enumerate(zip(built256, word_words)) if a != b), "length")),
    )
    tape512 = [f"{0x10000000 + i:016x}" for i in range(512)]
    built512 = prefix + tape512 + suffix
    builder512_sha256 = "ea2e71574f18f296101c983a8d628ed7a5b2edd558fdc03e9116724ce2f54fb9"
    checker.check(
        "builder N=512 length",
        len(built512) == 4622,
        f"got {len(built512)}",
    )
    checker.check(
        "builder N=512 blocks",
        built512[:4096] == prefix
        and built512[4096:4608] == tape512
        and built512[4608:] == suffix,
    )
    checker.check(
        "builder N=512 synthetic image hash",
        sha256_bytes("\n".join(built512).encode()) == builder512_sha256,
        "got " + sha256_bytes("\n".join(built512).encode()),
    )
    try:
        builder_text = COQ_BUILDER.read_text()
    except OSError as exc:
        checker.check("Coq N builder file present", False, str(exc))
        builder_text = ""
    checker.check(
        "Coq N builder declarations",
        all(
            marker in builder_text
            for marker in (
                "Definition image_of_tape",
                "Definition mem_of_tape",
                "Lemma image_of_tape_256",
                "Lemma MemP_wfN_mem_of_tape",
                "Lemma mem_getN_mem_of_tape",
                "Lemma mem_get_image_of_tape_256",
            )
        ),
    )
    try:
        unified_text = COQ_UNIFIED.read_text()
    except OSError as exc:
        checker.check("Coq unified N capstone file present", False, str(exc))
        unified_text = ""
    checker.check(
        "Coq unified N capstone declarations",
        all(
            marker in unified_text
            for marker in (
                "Definition literal_vm_of_imageN",
                "Theorem nan0s_unified_image_universality_head_boundsN",
                "Theorem nan0s_unified_image_universality_wander_uncondN",
                "Theorem nan0s_unified_image_universality_wander_iffN",
                "Definition lic_small_window_halting",
                "Lemma lic_small_window_halting_source",
                "Theorem nan0s_unified_image_small_window_iffN",
                "Definition lic_head_window_halting",
                "Lemma lic_small_window_halting_head_window",
                "Theorem nan0s_unified_image_universality_head_windowN",
                "Lemma always_right_head_window_halting",
                "Corollary always_right_image_halting_from_head_window",
                "Theorem always_right_image_halting_512N",
                "Theorem always_right_image_mem_512",
                "Theorem always_right_lp_runN_512_rep",
            )
        ),
    )
    try:
        flat_text = COQ_FLAT.read_text()
    except OSError as exc:
        checker.check("Coq flat-memory file present", False, str(exc))
        flat_text = ""
    checker.check(
        "Coq flat-memory declarations",
        all(
            marker in flat_text
            for marker in (
                "Definition flat_wordsN",
                "Lemma flat_getN_mem_getN",
                "Lemma flat_wordsN_mem_setN",
                "Definition host_flat",
                "Lemma host_flat_mem_setN",
                "Definition pack_word_le",
                "Lemma unpack_pack_word_le",
                "Definition flat_bytes",
                "Definition read64_le",
                "Lemma read64_le_flat_bytes",
                "Definition write64_le",
                "Lemma read64_le_write64_le",
                "Lemma write64_le_flat_bytes_lset",
                "Record X86State",
                "Definition x86_load64",
                "Definition x86_store64",
                "Lemma x86_load64_mem_getN",
                "Lemma x86_store64_mem_flat_words",
            )
        ),
    )
    try:
        x86_text = COQ_X86.read_text()
    except OSError as exc:
        checker.check("Coq x86 semantics file present", False, str(exc))
        x86_text = ""
    checker.check(
        "Coq x86 semantics declarations",
        all(
            marker in x86_text
            for marker in (
                "Definition x86_add32",
                "Definition x86_sub32",
                "Definition x86_cmp32",
                "Definition x86_shl32",
                "Definition x86_shr32",
                "Definition x86_jcc",
                "Definition x86_call",
                "Definition x86_retp",
                "Theorem x86_add32_matches_lp_add",
                "Theorem x86_sub32_matches_lp_sub",
                "Theorem x86_cmp32_matches_lp_cmp",
                "Theorem x86_jcc_matches_lp_jmp",
            )
        ),
    )
    try:
        x86_refine_text = COQ_X86_REFINE.read_text()
    except OSError as exc:
        checker.check("Coq x86 refinement file present", False, str(exc))
        x86_refine_text = ""
    checker.check(
        "Coq x86 refinement declarations",
        all(
            marker in x86_refine_text
            for marker in (
                "Record x86_repN",
                "Definition x86_exec_core",
                "Theorem x86_repN_MOVI",
                "Theorem x86_repN_CMP",
                "Theorem x86_repN_JMP",
                "Theorem x86_repN_ADD",
                "Theorem x86_repN_SUB",
                "Theorem x86_repN_SHL",
                "Theorem x86_repN_SHR",
                "Theorem x86_repN_CALL",
                "Theorem x86_repN_RET",
                "Theorem x86_repN_RETP",
                "Theorem x86_repN_HALT",
                "Definition x86_ld32",
                "Definition x86_st32",
                "Definition x86_bool32",
                "Definition x86_putc",
                "Theorem x86_repN_LD",
                "Theorem x86_repN_ST",
                "Theorem x86_repN_BOOL8",
                "Theorem x86_repN_PUTC",
                "Inductive x86_step_side",
                "Theorem x86_exec_core_refines",
                "Definition x86_step_block",
                "Fixpoint x86_run_block",
                "Fixpoint x86_run_side",
                "Theorem x86_run_block_refines",
                "Theorem x86_run_block_halted",
                "Theorem x86_run_block_halted_iff",
            )
        ),
    )
    try:
        x86_output_text = COQ_X86_OUTPUT.read_text()
    except OSError as exc:
        checker.check("Coq x86 output file present", False, str(exc))
        x86_output_text = ""
    checker.check(
        "Coq x86 output declarations",
        all(
            marker in x86_output_text
            for marker in (
                "Fixpoint lp_out_chars",
                "Definition x86_out_char",
                "Definition x86_ins_trace",
                "Fixpoint x86_run_trace",
                "Lemma lp_out_execN_chars",
                "Theorem x86_run_trace_refines",
                "Corollary x86_run_trace_from_empty",
            )
        ),
    )
    try:
        x86_safe_text = COQ_X86_SAFE.read_text()
    except OSError as exc:
        checker.check("Coq x86 safe-bridge file present", False, str(exc))
        x86_safe_text = ""
    checker.check(
        "Coq x86 safe-bridge declarations",
        all(
            marker in x86_safe_text
            for marker in (
                "Definition x86_step_extra",
                "Fixpoint x86_run_extra",
                "Lemma x86_step_side_of_LPInstrSideN",
                "Theorem lp_run_safeN_to_x86_run_side",
                "Theorem x86_run_block_refines_of_safeN",
                "Theorem x86_run_trace_refines_of_safeN",
                "Theorem x86_run_block_halted_iff_of_safeN",
            )
        ),
    )
    try:
        word_bounds_text = COQ_WORD_BOUNDS.read_text()
    except OSError as exc:
        checker.check("Coq word-bounds file present", False, str(exc))
        word_bounds_text = ""
    checker.check(
        "Coq NaN16 word-bounds declarations",
        all(
            marker in word_bounds_text
            for marker in (
                "Lemma nan_head_le_fff8",
                "Lemma nan_mkwordN_lt_two64",
                "Lemma nan_mkwordN_word64",
            )
        ),
    )
    try:
        x86_initial_text = COQ_X86_INITIAL.read_text()
    except OSError as exc:
        checker.check("Coq x86 initial-state file present", False, str(exc))
        x86_initial_text = ""
    checker.check(
        "Coq x86 initial-state declarations",
        all(
            marker in x86_initial_text
            for marker in (
                "Definition x86_state_of_lp",
                "Lemma pack_k_bits_of_lt4",
                "Lemma x86_repN_state_of_lp",
            )
        ),
    )
    try:
        x86_inv_text = COQ_X86_INVARIANTS.read_text()
    except OSError as exc:
        checker.check("Coq x86 invariants file present", False, str(exc))
        x86_inv_text = ""
    checker.check(
        "Coq x86 invariants declarations",
        all(
            marker in x86_inv_text
            for marker in (
                "Definition MemP_words_lt64N",
                "Definition LPRegsBoundedN",
                "Record LPReadyN",
                "Lemma MemP_words_lt64N_mem_setN",
                "Lemma MemP_words_lt64N_lp_execN",
                "Lemma LPRegsBoundedN_lp_execN",
                "Lemma LPReadyN_lp_run_safeN",
                "Definition x86_step_side_weak",
                "Fixpoint x86_run_side_weak",
                "Lemma read64_le_flat_mem_getN_all",
                "Theorem x86_repN_LD_any",
                "Theorem x86_exec_core_refines_weak",
                "Theorem x86_run_block_refines_weak",
                "Theorem x86_run_trace_refines_weak",
                "Theorem x86_run_trace_refines_of_ready_safeN",
                "Lemma lp_run_safeN_to_x86_run_side_weak",
                "Theorem x86_run_block_refines_of_ready_safeN",
                "Theorem x86_run_block_halted_of_ready_safeN",
                "Theorem x86_run_block_refines_of_lp_ready_safeN",
            )
        ),
    )
    try:
        x86_conc_text = COQ_X86_CONCRETE.read_text()
    except OSError as exc:
        checker.check("Coq x86 concrete-readiness file present", False, str(exc))
        x86_conc_text = ""
    checker.check(
        "Coq x86 concrete-readiness declarations",
        all(
            marker in x86_conc_text
            for marker in (
                "Lemma literal_image_nth_lt64",
                "Lemma image_of_tape_nth_lt64",
                "Lemma window_tapeN_nth_lt64",
                "Lemma MemP_words_lt64N_lp_load_windowN",
                "Lemma MemP_words_lt64N_lp_loop_init_memN",
                "Lemma loop_init_regsN_bounded",
                "Lemma LPReadyN_lp_loop_initN",
                "Theorem lp_loop_initN_x86_run_refines",
                "Theorem lp_loop_initN_x86_run_halted",
                "Corollary lp_loop_init_run_bounded_x86_repN",
            )
        ),
    )
    try:
        x86_ar_text = COQ_X86_ALWAYS_RIGHT.read_text()
    except OSError as exc:
        checker.check("Coq x86 always-right file present", False, str(exc))
        x86_ar_text = ""
    checker.check(
        "Coq x86 always-right declarations",
        all(
            marker in x86_ar_text
            for marker in (
                "Definition always_right_loop_cfg",
                "Theorem always_right_lp_runN_512_x86_rep",
                "Theorem always_right_x86_body_run_state",
                "Theorem always_right_x86_body_run_trace",
            )
        ),
    )
    try:
        p1_text = COQ_UNIFIED_P1.read_text()
    except OSError as exc:
        checker.check("Coq unified p1 boundary file present", False, str(exc))
        p1_text = ""
    checker.check(
        "Coq unified p1 boundary declarations",
        all(
            marker in p1_text
            for marker in (
                "Lemma p1_step_halted",
                "Definition p1_native_m",
                "Lemma p1_native_halted",
                "Theorem lic_small_window_halting_p1",
                "Theorem lic_head_window_halting_p1",
                "Theorem p1_image_halting",
                "Theorem p1_head_window_image_halting",
            )
        ),
    )
    try:
        classes_text = COQ_LEFT_CLASSES.read_text()
    except OSError as exc:
        checker.check("Coq left-infinite classes file present", False, str(exc))
        classes_text = ""
    checker.check(
        "Coq left-infinite classes declarations",
        all(
            marker in classes_text
            for marker in (
                "left_infinite_eventually_halts_now",
                "left_infinite_eventually_halts_lookup_none",
                "left_infinite_eventually_halts_boundary",
                "left_infinite_eventually_halts_running",
            )
        ),
    )
    try:
        p1r_text = COQ_UNIFIED_P1R.read_text()
    except OSError as exc:
        checker.check("Coq unified p1r running-hit file present", False, str(exc))
        p1r_text = ""
    checker.check(
        "Coq unified p1r running-hit declarations",
        all(
            marker in p1r_text
            for marker in (
                "Definition p1r_native_m",
                "Lemma p1r_step_halted",
                "Lemma p1r_native_halted",
                "Theorem lic_small_window_halting_p1r",
                "Theorem lic_head_window_halting_p1r",
                "Theorem p1r_image_halting",
                "Theorem p1r_head_window_image_halting",
            )
        ),
    )
    try:
        asm_text = COQ_X86_ASM.read_text()
    except OSError as exc:
        checker.check("Coq x86 byte-encoder file present", False, str(exc))
        asm_text = ""
    checker.check(
        "Coq x86 byte-encoder declarations",
        all(
            marker in asm_text
            for marker in (
                "Definition le32",
                "Definition join4",
                "Lemma join4_le32_id",
                "Inductive X64Instr",
                "Definition x64_wf",
                "Definition x64_encode",
                "Definition x64_decode",
                "Theorem x64_decode_encode",
                "Definition x64_encode_program",
                "Fixpoint x64_decode_program_fuel",
                "Lemma x64_decode_program_fuel_encode",
                "Definition x64_dbase",
                "Definition x64_block",
                "Definition fixture_x64",
                "Example example_x64_bytes",
            )
        ),
    )
    # Independent mirror of the encoder for the pinned example program
    # [xi_mov_mi 0x50034 1; xi_add_eax_ecx; xi_jcc cc_ne 0x20; xi_ret; xi_halt].
    def le32(w: int) -> list[int]:
        return [(w >> (8 * i)) & 0xFF for i in range(4)]

    expected_example = (
        [0xC7, 0x04, 0x25] + le32(0x50034) + le32(1)
        + [0x01, 0xC8]
        + [0x74, 0x09, 0x41, 0xBB] + le32(0x20) + [0x41, 0xFF, 0xE3]
        + [0xC3, 0xF4]
    )
    example_block = asm_text.split("Example example_x64_bytes :", 1)
    parsed_example: list[int] | None = None
    if len(example_block) == 2:
        body = example_block[1].split("Proof.", 1)[0]
        parsed_example = [
            int(tok, 16)
            for tok in re.findall(r"0x([0-9A-Fa-f]{2})", body)
        ]
    checker.check(
        "Coq example byte list parses",
        parsed_example is not None,
        "missing example_x64_bytes",
    )
    checker.check(
        "Coq example bytes equal the independent encoder mirror",
        parsed_example == expected_example,
        f"got {parsed_example}",
    )
    checker.check(
        "example byte stream hash",
        sha256_bytes(bytes(expected_example))
        == "4698a1c25917ed5323ef5e07375a3496df225abda7eb6da573d4c3ed6fa05fe2",
        "got " + sha256_bytes(bytes(expected_example)),
    )
    try:
        x64_exec_text = COQ_X86_EXEC.read_text()
    except OSError as exc:
        checker.check("Coq x86 execution-semantics file present", False, str(exc))
        x64_exec_text = ""
    checker.check(
        "Coq x86 execution-semantics declarations",
        all(
            marker in x64_exec_text
            for marker in (
                "Record X64ExecState",
                "Definition x64_exec_instr",
                "Fixpoint x64_exec_list",
                "Record Z64Rep",
                "Theorem x64_exec_MOVI",
                "Theorem x64_exec_CMP",
                "Theorem x64_exec_ADD",
                "Theorem x64_exec_SUB",
                "Theorem x64_exec_SHL",
                "Theorem x64_exec_SHR",
                "Theorem x64_exec_BOOL8",
            )
        ),
    )
    try:
        x64_mem_text = COQ_X86_EXEC_MEM.read_text()
    except OSError as exc:
        checker.check("Coq x86 memory-execution file present", False, str(exc))
        x64_mem_text = ""
    checker.check(
        "Coq x86 memory-execution declarations",
        all(
            marker in x64_mem_text
            for marker in (
                "Definition x64_data_addr",
                "Lemma x64_data_addr_formula",
                "Record Z64MemRep",
                "Lemma word_payload_nan_mkword_small",
                "Theorem x64_exec_LD",
                "Theorem x64_exec_ST",
            )
        ),
    )
    try:
        x64_full_text = COQ_X86_EXEC_FULL.read_text()
    except OSError as exc:
        checker.check("Coq x86 full-state execution file present", False, str(exc))
        x64_full_text = ""
    checker.check(
        "Coq x86 full-state execution declarations",
        all(
            marker in x64_full_text
            for marker in (
                "Definition x64_nonmem_ok",
                "Lemma x64_block_nonmem_frame",
                "Record X64FullState",
                "Record Z64FullRep",
                "Definition x64_full_step",
                "Lemma x64_full_step_refines",
            )
        ),
    )
    try:
        x64_ctl_text = COQ_X86_EXEC_CONTROL.read_text()
    except OSError as exc:
        checker.check("Coq x86 control-flow execution file present", False, str(exc))
        x64_ctl_text = ""
    checker.check(
        "Coq x86 control-flow execution declarations",
        all(
            marker in x64_ctl_text
            for marker in (
                "Lemma Z64MemRep_update_reg_gen",
                "Definition x64_full_step_all",
                "Definition x64_full_side_all",
                "Theorem x64_full_step_all_refines",
            )
        ),
    )
    try:
        x64_drv_text = COQ_X86_DRIVER.read_text()
    except OSError as exc:
        checker.check("Coq x86 driver file present", False, str(exc))
        x64_drv_text = ""
    checker.check(
        "Coq x86 driver declarations",
        all(
            marker in x64_drv_text
            for marker in (
                "Definition x64_step_extra",
                "Fixpoint x64_run_extra",
                "Lemma x64_full_side_of_LPInstrSideN",
                "Fixpoint x64_driver_run",
                "Theorem x64_driver_run_refines",
            )
        ),
    )
    try:
        x86_fr_text = COQ_X86_FULLRUN.read_text()
    except OSError as exc:
        checker.check("Coq x86 full-run file present", False, str(exc))
        x86_fr_text = ""
    checker.check(
        "Coq x86 full-run declarations",
        all(
            marker in x86_fr_text
            for marker in (
                "Lemma LPReadyN_lp_reset",
                "Lemma fixture_safeN_reset",
                "Theorem fixture_x86_full_run_rep",
                "Theorem fixture_x86_full_run_halted",
                "Theorem fixture_x86_full_run_pc",
                "Theorem fixture_x86_full_run_trace",
                "Theorem fixture_x86_full_run_final",
            )
        ),
    )
    try:
        x64_init_text = COQ_X64_INITIAL.read_text()
    except OSError as exc:
        checker.check("Coq x64 initial-state file present", False, str(exc))
        x64_init_text = ""
    checker.check(
        "Coq x64 initial-state declarations",
        all(
            marker in x64_init_text
            for marker in (
                "Definition x64_mem_lookup",
                "Lemma x64_mem_lookup_slot",
                "Lemma x64_mem_lookup_data",
                "Definition x64_full_state_of_lp",
                "Theorem Z64FullRep_state_of_lp",
                "Theorem Z64FullRep_state_of_lp_ready",
                "Theorem x64_driver_run_refines_state_of_lp",
            )
        ),
    )
    try:
        p1f_text = COQ_UNIFIED_P1F.read_text()
    except OSError as exc:
        checker.check("Coq p1f lookup-failure class file present", False, str(exc))
        p1f_text = ""
    checker.check(
        "Coq p1f lookup-failure class declarations",
        all(
            marker in p1f_text
            for marker in (
                "Definition p1f_start",
                "Lemma p1f_native_halted",
                "Theorem lic_small_window_halting_p1f",
                "Theorem lic_head_window_halting_p1f",
                "Theorem p1f_image_halting",
                "Theorem p1f_head_window_image_halting",
            )
        ),
    )
    try:
        x64_fr_text = COQ_X64_FULLRUN.read_text()
    except OSError as exc:
        checker.check("Coq x64 full-run file present", False, str(exc))
        x64_fr_text = ""
    checker.check(
        "Coq x64 full-run declarations",
        all(
            marker in x64_fr_text
            for marker in (
                "Fixpoint x64_run_extra_check",
                "Lemma x64_run_extra_check_sound",
                "Lemma fixture_x64_run_extra_check",
                "Theorem fixture_x64_driver_run_rep",
                "Theorem fixture_x64_driver_run_halted",
                "Theorem fixture_x64_driver_run_pc",
                "Theorem fixture_x64_driver_run_out",
                "Theorem fixture_x64_driver_run_final",
            )
        ),
    )
    try:
        x86_fetch_text = COQ_X86_FETCH.read_text()
    except OSError as exc:
        checker.check("Coq x86 byte-fetch file present", False, str(exc))
        x86_fetch_text = ""
    checker.check(
        "Coq x86 byte-fetch declarations",
        all(
            marker in x86_fetch_text
            for marker in (
                "Definition x64_block_bytes",
                "Lemma x64_block_bytes_decode",
                "Lemma x64_program_flat_bytes",
                "Definition x64_wf_bool",
                "Lemma fixture_x64_prog_blocks_wf",
                "Fixpoint x64_byte_run_trace",
                "Theorem x64_byte_run_trace_of_prog",
                "Theorem fixture_x64_driver_run_with_byte_fetch",
            )
        ),
    )
    try:
        p1r3_text = COQ_UNIFIED_P1R3.read_text()
    except OSError as exc:
        checker.check("Coq p1r3 boundary-distance class file present", False, str(exc))
        p1r3_text = ""
    checker.check(
        "Coq p1r3 boundary-distance class declarations",
        all(
            marker in p1r3_text
            for marker in (
                "Definition p1r3_start",
                "Lemma p1r3_native_halted",
                "Theorem lic_small_window_halting_p1r3",
                "Theorem lic_head_window_halting_p1r3",
                "Theorem p1r3_image_halting",
                "Theorem p1r3_head_window_image_halting",
            )
        ),
    )
    try:
        p1rfam_text = COQ_UNIFIED_P1RFAM.read_text()
    except OSError as exc:
        checker.check("Coq p1r boundary-family file present", False, str(exc))
        p1rfam_text = ""
    checker.check(
        "Coq p1r boundary-family declarations",
        all(
            marker in p1rfam_text
            for marker in (
                "Definition p1r_shift_cfg",
                "Definition p1r_cfg_rel",
                "Lemma p1r_rel_run_halted",
                "Theorem p1r_R_eventually_halts",
                "Theorem lic_small_window_halting_p1r_family",
                "Theorem lic_head_window_halting_p1r_family",
                "Theorem p1r_R_image_halting_of_clock",
                "Theorem p1r_R_head_window_image_halting_of_clock",
            )
        ),
    )
    try:
        x86_iploop_text = COQ_X86_IPLOOP.read_text()
    except OSError as exc:
        checker.check("Coq x86 IP-loop file present", False, str(exc))
        x86_iploop_text = ""
    checker.check(
        "Coq x86 IP-loop declarations",
        all(
            marker in x86_iploop_text
            for marker in (
                "Fixpoint x64_decode_cursor",
                "Lemma x64_decode_cursor_encode",
                "Fixpoint x64_cursor_exec",
                "Lemma x64_cursor_exec_encode",
                "Theorem x64_ip_block_exec",
                "Theorem x64_ip_program_exec",
                "Theorem fixture_x64_ip_program_exec",
            )
        ),
    )
    try:
        x86_ipstep_text = COQ_X86_IPSTEP.read_text()
    except OSError as exc:
        checker.check("Coq x86 IP-step file present", False, str(exc))
        x86_ipstep_text = ""
    checker.check(
        "Coq x86 IP-step declarations",
        all(
            marker in x86_ipstep_text
            for marker in (
                "Definition x64_no_call",
                "Lemma x64_full_step_f_exec_eq_block_exec",
                "Theorem x64_ip_full_step_exec",
                "Theorem fixture_x64_ip_full_step_exec",
            )
        ),
    )
    try:
        p1ffam_text = COQ_UNIFIED_P1FFAM.read_text()
    except OSError as exc:
        checker.check("Coq p1f boundary-family file present", False, str(exc))
        p1ffam_text = ""
    checker.check(
        "Coq p1f boundary-family declarations",
        all(
            marker in p1ffam_text
            for marker in (
                "Definition p1f_shift_start",
                "Lemma p1f_shift_step_halted",
                "Theorem p1f_R_eventually_halts",
                "Theorem lic_small_window_halting_p1f_family",
                "Theorem lic_head_window_halting_p1f_family",
            )
        ),
    )
    try:
        x86_ipall_text = COQ_X86_IPALL.read_text()
    except OSError as exc:
        checker.check("Coq x86 IP-all file present", False, str(exc))
        x86_ipall_text = ""
    checker.check(
        "Coq x86 IP-all declarations",
        all(
            marker in x86_ipall_text
            for marker in (
                "Definition x64_call_return_write",
                "Definition x64_ip_block_exec_full",
                "Lemma x64_full_step_f_exec_eq_ip_exec_all",
                "Theorem x64_ip_full_step_exec_all",
                "Theorem fixture_x64_ip_full_step_exec_all",
            )
        ),
    )
    try:
        x86_ipprog_text = COQ_X86_IPPROGRAM.read_text()
    except OSError as exc:
        checker.check("Coq x86 IP-program file present", False, str(exc))
        x86_ipprog_text = ""
    checker.check(
        "Coq x86 IP-program declarations",
        all(
            marker in x86_ipprog_text
            for marker in (
                "Definition x64_program_bytes",
                "Fixpoint x64_block_offset",
                "Lemma x64_flat_bytes_lookup",
                "Theorem x64_flat_block_exec",
                "Record X64IpState",
                "Fixpoint x64_ip_dynamic_run",
                "Theorem x64_ip_dynamic_run_eq_driver",
                "Theorem fixture_x64_ip_dynamic_run_eq_driver",
            )
        ),
    )
    try:
        x86_ipconc_text = COQ_X86_IPCONCRETE.read_text()
    except OSError as exc:
        checker.check("Coq x86 IP-concrete file present", False, str(exc))
        x86_ipconc_text = ""
    checker.check(
        "Coq x86 IP-concrete declarations",
        all(
            marker in x86_ipconc_text
            for marker in (
                "Definition fixture_x64_ip_state0",
                "Definition fixture_x64_ip_final",
                "Lemma fixture_x64_ip_final_eq_driver",
                "Theorem fixture_x64_ip_dynamic_run_rep",
                "Theorem fixture_x64_ip_dynamic_run_halted",
                "Theorem fixture_x64_ip_dynamic_run_pc",
                "Theorem fixture_x64_ip_dynamic_run_out",
                "Theorem fixture_x64_ip_dynamic_run_final",
            )
        ),
    )
    try:
        p1l_text = COQ_UNIFIED_P1L.read_text()
    except OSError as exc:
        checker.check("Coq p1l left-moving class file present", False, str(exc))
        p1l_text = ""
    checker.check(
        "Coq p1l left-moving class declarations",
        all(
            marker in p1l_text
            for marker in (
                "Definition p1l_row",
                "Definition p1l_start_R",
                "Lemma p1l_R_step_halted",
                "Theorem p1l_R_eventually_halts",
                "Theorem lic_small_window_halting_p1l",
                "Theorem lic_head_window_halting_p1l",
                "Theorem p1l_image_halting",
                "Theorem p1l_head_window_image_halting",
            )
        ),
    )
    try:
        x86_bytectl_text = COQ_X86_BYTECTL.read_text()
    except OSError as exc:
        checker.check("Coq x86 byte-control file present", False, str(exc))
        x86_bytectl_text = ""
    checker.check(
        "Coq x86 byte-control declarations",
        all(
            marker in x86_bytectl_text
            for marker in (
                "Definition x64_cc_holds",
                "Record X64HwState",
                "Definition x64_hw_step_instr",
                "Fixpoint x64_hw_run",
                "Lemma hw_jump_final_spec",
                "Lemma hw_call_final_spec",
                "Lemma hw_jcc_taken_spec",
                "Lemma hw_jcc_fallthrough_spec",
                "Lemma hw_loop_final_spec",
                "Lemma hw_mem_final_spec",
            )
        ),
    )
    try:
        p1rf_text = COQ_UNIFIED_P1RF.read_text()
    except OSError as exc:
        checker.check("Coq p1rf right-move lookup-failure file present", False, str(exc))
        p1rf_text = ""
    checker.check(
        "Coq p1rf right-move lookup-failure declarations",
        all(
            marker in p1rf_text
            for marker in (
                "Definition p1rf_start_R",
                "Lemma p1rf_R_step_halted",
                "Theorem p1rf_R_eventually_halts",
                "Theorem lic_small_window_halting_p1rf",
                "Theorem lic_head_window_halting_p1rf",
                "Theorem p1rf_image_halting",
                "Theorem p1rf_head_window_image_halting",
            )
        ),
    )
    try:
        p1w_text = COQ_UNIFIED_P1W.read_text()
    except OSError as exc:
        checker.check("Coq p1w write-true source class file present", False, str(exc))
        p1w_text = ""
    checker.check(
        "Coq p1w write-true source class declarations",
        all(
            marker in p1w_text
            for marker in (
                "Definition p1w_row",
                "Definition p1w_start",
                "Lemma p1w_step_halted",
                "Theorem p1w_source_halting",
                "Theorem lic_small_window_halting_p1w",
                "Theorem lic_head_window_halting_p1w",
                "Theorem p1w_image_halting",
                "Theorem p1w_head_window_image_halting",
            )
        ),
    )
    try:
        x86_reloc_text = COQ_X86_RELOCDEMO.read_text()
    except OSError as exc:
        checker.check("Coq x86 relocation-demo file present", False, str(exc))
        x86_reloc_text = ""
    checker.check(
        "Coq x86 relocation-demo declarations",
        all(
            marker in x86_reloc_text
            for marker in (
                "Definition hw_guest_prog",
                "Definition hw_guest_hw_prog",
                "Definition hw_guest_bytes",
                "Lemma hw_guest_driver_spec",
                "Lemma hw_guest_hw_spec",
                "Theorem hw_guest_agreement",
            )
        ),
    )
    try:
        x86_outdemo_text = COQ_X86_OUTPUTDEMO.read_text()
    except OSError as exc:
        checker.check("Coq x86 output-demo file present", False, str(exc))
        x86_outdemo_text = ""
    checker.check(
        "Coq x86 output-demo declarations",
        all(
            marker in x86_outdemo_text
            for marker in (
                "Record X64HwOutState",
                "Definition x64_hwo_step",
                "Fixpoint x64_hwo_run",
                "Lemma hw_putc_driver_spec",
                "Lemma hw_putc_hw_spec",
                "Theorem hw_putc_agreement",
            )
        ),
    )
    try:
        x86_calldemo_text = COQ_X86_CALLDEMO.read_text()
    except OSError as exc:
        checker.check("Coq x86 call-demo file present", False, str(exc))
        x86_calldemo_text = ""
    checker.check(
        "Coq x86 call-demo declarations",
        all(
            marker in x86_calldemo_text
            for marker in (
                "Definition hw_call_guest_prog",
                "Definition hw_call_hw_prog",
                "Definition hw_call_bytes",
                "Lemma hw_call_driver_spec",
                "Lemma hw_call_hw_spec",
                "Theorem hw_call_agreement",
            )
        ),
    )
    try:
        x86_retpdemo_text = COQ_X86_RETPDEMO.read_text()
    except OSError as exc:
        checker.check("Coq x86 RETP-demo file present", False, str(exc))
        x86_retpdemo_text = ""
    checker.check(
        "Coq x86 RETP-demo declarations",
        all(
            marker in x86_retpdemo_text
            for marker in (
                "Definition hw_retp_ft_guest_prog",
                "Definition hw_retp_tk_guest_prog",
                "Definition hw_retp_ft_hw_prog",
                "Lemma hw_retp_ft_driver_spec",
                "Theorem hw_retp_ft_agreement",
                "Theorem hw_retp_tk_agreement",
            )
        ),
    )
    try:
        x86_memdemo_text = COQ_X86_MEMDEMO.read_text()
    except OSError as exc:
        checker.check("Coq x86 memory-demo file present", False, str(exc))
        x86_memdemo_text = ""
    checker.check(
        "Coq x86 memory-demo declarations",
        all(
            marker in x86_memdemo_text
            for marker in (
                "Definition hw_mem_guest_prog",
                "Definition hw_mem_hw_prog",
                "Definition hw_mem_addr",
                "Lemma hw_mem_driver_spec",
                "Lemma hw_mem_hw_spec",
                "Theorem hw_mem_agreement",
            )
        ),
    )
    try:
        p2_text = COQ_UNIFIED_P2.read_text()
    except OSError as exc:
        checker.check("Coq p2 width-two source class file present", False, str(exc))
        p2_text = ""
    checker.check(
        "Coq p2 width-two source class declarations",
        all(
            marker in p2_text
            for marker in (
                "Definition p2_row",
                "Definition p2_start",
                "Lemma p2_step_halted",
                "Theorem p2_source_halting",
                "Theorem lic_small_window_halting_p2",
                "Theorem lic_head_window_halting_p2",
                "Theorem p2_image_halting",
                "Theorem p2_head_window_image_halting",
            )
        ),
    )
    try:
        p2s_text = COQ_UNIFIED_P2S.read_text()
    except OSError as exc:
        checker.check("Coq p2s width-two running-step source class file present", False, str(exc))
        p2s_text = ""
    checker.check(
        "Coq p2s width-two running-step source class declarations",
        all(
            marker in p2s_text
            for marker in (
                "Definition p2s_start",
                "Lemma p2s_step_halted",
                "Theorem p2s_source_halting",
                "Lemma p2s_native_halted",
                "Theorem lic_small_window_halting_p2s",
                "Theorem lic_head_window_halting_p2s",
                "Theorem p2s_image_halting",
                "Theorem p2s_head_window_image_halting",
            )
        ),
    )
    try:
        p2r_text = COQ_UNIFIED_P2R.read_text()
    except OSError as exc:
        checker.check("Coq p2r width-two repeated-right-boundary source class file present", False, str(exc))
        p2r_text = ""
    checker.check(
        "Coq p2r width-two repeated-right-boundary source class declarations",
        all(
            marker in p2r_text
            for marker in (
                "Definition p2r_row",
                "Definition p2r_start",
                "Lemma p2r_step_halted",
                "Theorem p2r_source_halting",
                "Lemma p2r_native_halted",
                "Theorem lic_small_window_halting_p2r",
                "Theorem lic_head_window_halting_p2r",
                "Theorem p2r_image_halting",
                "Theorem p2r_head_window_image_halting",
            )
        ),
    )
    try:
        p2rfam_text = COQ_UNIFIED_P2RFAM.read_text()
    except OSError as exc:
        checker.check("Coq p2r boundary-family file present", False, str(exc))
        p2rfam_text = ""
    checker.check(
        "Coq p2r boundary-family declarations",
        all(
            marker in p2rfam_text
            for marker in (
                "Definition p2r_start_R",
                "Theorem p2r_R_eventually_halts",
                "Lemma p2r_R_native_halted_of_clock",
                "Theorem lic_small_window_halting_p2r_family",
                "Theorem lic_head_window_halting_p2r_family",
                "Theorem p2r_R_image_halting_of_clock",
                "Theorem p2r_R_head_window_image_halting_of_clock",
            )
        ),
    )
    try:
        p3r_text = COQ_UNIFIED_P3R.read_text()
    except OSError as exc:
        checker.check("Coq p3r width-three repeated-right source class file present", False, str(exc))
        p3r_text = ""
    checker.check(
        "Coq p3r width-three repeated-right source class declarations",
        all(
            marker in p3r_text
            for marker in (
                "Definition p3r_row",
                "Definition p3r_start",
                "Lemma p3r_step_halted",
                "Theorem p3r_source_halting",
                "Lemma p3r_native_halted",
                "Theorem lic_small_window_halting_p3r",
                "Theorem lic_head_window_halting_p3r",
                "Theorem p3r_image_halting",
                "Theorem p3r_head_window_image_halting",
            )
        ),
    )
    try:
        p3rfam_text = COQ_UNIFIED_P3RFAM.read_text()
    except OSError as exc:
        checker.check("Coq p3r boundary-family file present", False, str(exc))
        p3rfam_text = ""
    checker.check(
        "Coq p3r boundary-family declarations",
        all(
            marker in p3rfam_text
            for marker in (
                "Definition p3r_start_R",
                "Theorem p3r_R_eventually_halts",
                "Lemma p3r_R_native_halted_of_clock",
                "Theorem lic_small_window_halting_p3r_family",
                "Theorem lic_head_window_halting_p3r_family",
                "Theorem p3r_R_image_halting_of_clock",
                "Theorem p3r_R_head_window_image_halting_of_clock",
            )
        ),
    )
    try:
        pwright_text = COQ_UNIFIED_PWRIGHT.read_text()
    except OSError as exc:
        checker.check("Coq arbitrary-width repeated-right family file present", False, str(exc))
        pwright_text = ""
    checker.check(
        "Coq arbitrary-width repeated-right family declarations",
        all(
            marker in pwright_text
            for marker in (
                "Definition pwr_row",
                "Definition pwr_start_R",
                "Lemma pwr_lookup_false",
                "Lemma pwr_rel_run_halted",
                "Theorem pwr_R_eventually_halts",
                "Lemma pwr_R_native_halted_of_clock",
                "Theorem lic_small_window_halting_pwr_family",
                "Theorem lic_head_window_halting_pwr_family",
                "Theorem pwr_R_image_halting_of_clock",
                "Theorem pwr_R_head_window_image_halting_of_clock",
            )
        ),
    )
    try:
        pwlookup_text = COQ_UNIFIED_PWLOOKUP.read_text()
    except OSError as exc:
        checker.check("Coq arbitrary-width lookup-halt family file present", False, str(exc))
        pwlookup_text = ""
    checker.check(
        "Coq arbitrary-width lookup-halt family declarations",
        all(
            marker in pwlookup_text
            for marker in (
                "Definition pwl_row",
                "Definition pwl_start",
                "Lemma pwl_step_halted",
                "Theorem pwl_source_halting",
                "Lemma pwl_rows_2_eq",
                "Lemma pwl_start_2_eq",
                "Lemma pwl_native_halted_of_clock",
                "Theorem lic_small_window_halting_pwl_family",
                "Theorem lic_head_window_halting_pwl_family",
                "Theorem pwl_image_halting_of_clock",
                "Theorem pwl_head_window_image_halting_of_clock",
            )
        ),
    )
    try:
        x86_hwblock_text = COQ_X86_HWBLOCK.read_text()
    except OSError as exc:
        checker.check("Coq x86 hardware-block file present", False, str(exc))
        x86_hwblock_text = ""
    checker.check(
        "Coq x86 hardware-block declarations",
        all(
            marker in x86_hwblock_text
            for marker in (
                "Definition x64_no_ctl_instr",
                "Lemma x64_hw_step_instr_no_ctl",
                "Lemma x64_hw_run_straight_encode",
                "Theorem x64_hw_block_exec_nonctl",
            )
        ),
    )
    try:
        p1wfam_text = COQ_UNIFIED_P1WFAM.read_text()
    except OSError as exc:
        checker.check("Coq p1w write-true family file present", False, str(exc))
        p1wfam_text = ""
    checker.check(
        "Coq p1w write-true family declarations",
        all(
            marker in p1wfam_text
            for marker in (
                "Definition p1w_shift_start",
                "Lemma p1w_rel_run_halted",
                "Theorem p1w_R_eventually_halts",
                "Theorem lic_small_window_halting_p1w_family",
                "Theorem lic_head_window_halting_p1w_family",
                "Theorem p1w_R_image_halting_of_clock",
                "Theorem p1w_R_head_window_image_halting_of_clock",
            )
        ),
    )
    try:
        x86_reloclay_text = COQ_X86_RELOCLAYOUT.read_text()
    except OSError as exc:
        checker.check("Coq x86 relocation-layout file present", False, str(exc))
        x86_reloclay_text = ""
    checker.check(
        "Coq x86 relocation-layout declarations",
        all(
            marker in x86_reloclay_text
            for marker in (
                "Lemma x64_block_offset_succ",
                "Lemma x64_hw_step_cons",
                "Lemma x64_hw_step_jmp_cons",
                "Lemma x64_hw_step_jcc_cons",
                "Lemma x64_hw_step_call_cons",
                "Lemma x64_hw_step_ret_cons",
                "Lemma x64_hw_step_halt_cons",
            )
        ),
    )
    try:
        x86_relocprog_text = COQ_X86_RELOCPROG.read_text()
    except OSError as exc:
        checker.check("Coq x86 relocation-program file present", False, str(exc))
        x86_relocprog_text = ""
    checker.check(
        "Coq x86 relocation-program declarations",
        all(
            marker in x86_relocprog_text
            for marker in (
                "Definition x64_cc_not_of_preg",
                "Lemma x64_cc_not_holds_of_preg",
                "Definition x64_reloc_block",
                "Lemma x64_reloc_block_bytes_length",
                "Definition x64_reloc_program_bytes",
                "Theorem x64_reloc_program_bytes_length",
            )
        ),
    )
    try:
        x86_relocstep_text = COQ_X86_RELOCSTEP.read_text()
    except OSError as exc:
        checker.check("Coq x86 relocation-step file present", False, str(exc))
        x86_relocstep_text = ""
    checker.check(
        "Coq x86 relocation-step declarations",
        all(
            marker in x86_relocstep_text
            for marker in (
                "Lemma x64_reloc_pjmp_cond",
                "Lemma x64_reloc_pjmp_step",
                "Lemma x64_reloc_nonctl_step",
                "Lemma x64_reloc_phalt_step",
                "Lemma x64_reloc_pcall_step",
                "Lemma x64_reloc_pret_step",
                "Lemma x64_hw_run_jcc_ret_fallthrough",
                "Lemma x64_reloc_pretp_ft_step",
                "Lemma x64_reloc_pretp_tk_step",
            )
        ),
    )
    try:
        x86_relocrun_text = COQ_X86_RELOCRUN.read_text()
    except OSError as exc:
        checker.check("Coq x86 relocation-run file present", False, str(exc))
        x86_relocrun_text = ""
    checker.check(
        "Coq x86 relocation-run declarations",
        all(
            marker in x86_relocrun_text
            for marker in (
                "Lemma x64_reloc_program_bytes_lookup",
                "Definition x64_hwr_step",
                "Fixpoint x64_hwr_run",
                "Fixpoint x64_hwr_ok",
                "Lemma x64_hwr_step_rel",
                "Lemma x64_hwr_run_full_eq_driver",
                "Lemma x64_hwr_run_rel",
                "Theorem x64_hwr_run_agreement",
                "Fixpoint x64_hwr_ok_bool",
                "Lemma x64_hwr_ok_bool_sound",
                "Theorem x64_hwr_run_agreement_bool",
            )
        ),
    )
    try:
        x86_relocfixture_text = COQ_X86_RELOCFIXTURE.read_text()
    except OSError as exc:
        checker.check("Coq x86 relocation-fixture file present", False, str(exc))
        x86_relocfixture_text = ""
    checker.check(
        "Coq x86 relocation-fixture declarations",
        all(
            marker in x86_relocfixture_text
            for marker in (
                "Definition x64_hwr_lp_ins_bool",
                "Fixpoint x64_hwr_lp_ok_check",
                "Lemma x64_hwr_lp_ins_bool_sound",
                "Lemma x64_hwr_step_stack",
                "Lemma x64_hwr_ok_bool_of_lp_check",
            )
        ),
    )
    try:
        x86_relocfixturerun_text = COQ_X86_RELOCFIXTURERUN.read_text()
    except OSError as exc:
        checker.check("Coq x86 relocation-fixture-run file present", False, str(exc))
        x86_relocfixturerun_text = ""
    checker.check(
        "Coq x86 relocation-fixture-run declarations",
        all(
            marker in x86_relocfixturerun_text
            for marker in (
                "Definition fixture_hwr_init",
                "Lemma fixture_hwr_lp_ok_check_true",
                "Lemma fixture_hwr_ok_bool",
                "Theorem fixture_hwr_run_final",
            )
        ),
    )
    try:
        x86_stackmem_text = COQ_X86_STACKMEM.read_text()
    except OSError as exc:
        checker.check("Coq x86 stack-memory grounding file present", False, str(exc))
        x86_stackmem_text = ""
    checker.check(
        "Coq x86 stack-memory grounding declarations",
        all(
            marker in x86_stackmem_text
            for marker in (
                "Definition x64_sx_step_instr",
                "Lemma x64_stack_mem_rep_push",
                "Lemma x64_stack_mem_rep_pop",
                "Lemma x64_sx_step_instr_rel",
                "Lemma x64_sx_example_spec",
            )
        ),
    )
    try:
        x86_outputdev_text = COQ_X86_OUTPUTDEV.read_text()
    except OSError as exc:
        checker.check("Coq x86 output-device grounding file present", False, str(exc))
        x86_outputdev_text = ""
    checker.check(
        "Coq x86 output-device grounding declarations",
        all(
            marker in x86_outputdev_text
            for marker in (
                "Record X64OutputDevice",
                "Definition x64_device_write",
                "Lemma x64_device_run_out_eq",
                "Lemma x64_putc_hook_char_matches_x86",
            )
        ),
    )
    try:
        x86_outputdevfix_text = COQ_X86_OUTPUTDEVFIX.read_text()
    except OSError as exc:
        checker.check("Coq x86 output-device fixture file present", False, str(exc))
        x86_outputdevfix_text = ""
    checker.check(
        "Coq x86 output-device fixture declarations",
        all(
            marker in x86_outputdevfix_text
            for marker in (
                "Definition fixture_out_dev_final",
                "Theorem fixture_output_device_final",
            )
        ),
    )
    try:
        x86_hookground_text = COQ_X86_HOOKGROUND.read_text()
    except OSError as exc:
        checker.check("Coq x86 hook-grounding file present", False, str(exc))
        x86_hookground_text = ""
    checker.check(
        "Coq x86 hook-grounding declarations",
        all(
            marker in x86_hookground_text
            for marker in (
                "Lemma x64_hwr_call_fix_slot15",
                "Theorem x64_call_hook_matches_stack_memory",
            )
        ),
    )
    try:
        x86_stackmemrun_text = COQ_X86_STACKMEMRUN.read_text()
    except OSError as exc:
        checker.check("Coq x86 stack-memory run file present", False, str(exc))
        x86_stackmemrun_text = ""
    checker.check(
        "Coq x86 stack-memory run declarations",
        all(
            marker in x86_stackmemrun_text
            for marker in (
                "Definition x64_sx_hw_step",
                "Lemma x64_sx_call_bound_bool_sound",
                "Lemma x64_sx_hw_run_rel",
                "Theorem x64_sx_hw_call_run_rel",
            )
        ),
    )
    try:
        x86_stacksem_text = COQ_X86_STACKSEM.read_text()
    except OSError as exc:
        checker.check("Coq x86 stack-semantics file present", False, str(exc))
        x86_stacksem_text = ""
    checker.check(
        "Coq x86 explicit stack semantic choices",
        all(
            marker in x86_stacksem_text
            for marker in (
                "Inductive X64EmptyReturnBehavior",
                "Definition x64_empty_return_choice",
                "Definition x64_stack_bounds_choice",
                "Lemma x64_ret_empty_choice_fields",
                "Lemma x64_sx_step_region_preserved",
                "Theorem x64_stack_semantic_choices",
            )
        ),
    )
    try:
        x86_refisadata_text = COQ_X86_REFISADATA.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA data file present", False, str(exc))
        x86_refisadata_text = ""
    checker.check(
        "Coq x86 reference-ISA data declarations",
        all(
            marker in x86_refisadata_text
            for marker in (
                "Record X64RefState",
                "Record X64RefRel",
                "Definition x64_ref_data_effect",
                "Theorem x64_ref_data_step_rel",
            )
        ),
    )
    try:
        x86_refisa_text = COQ_X86_REFISA.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA file present", False, str(exc))
        x86_refisa_text = ""
    checker.check(
        "Coq x86 reference-ISA control and run declarations",
        all(
            marker in x86_refisa_text
            for marker in (
                "Definition x64_ref_step_pre",
                "Definition x64_ref_step_instr",
                "Theorem x64_ref_step_instr_rel",
                "Theorem x64_ref_step_rel",
                "Theorem x64_ref_run_rel",
                "Lemma x64_ref_run_ok_bool_sound",
                "Lemma x64_ref_init_rel",
                "Lemma x64_ref_hw_call_ok_bool",
                "Theorem x64_ref_hw_call_run_rel",
            )
        ),
    )
    try:
        x86_refisademo_text = COQ_X86_REFISADEMO.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA demo file present", False, str(exc))
        x86_refisademo_text = ""
    checker.check(
        "Coq x86 reference-ISA demo declarations",
        all(
            marker in x86_refisademo_text
            for marker in (
                "Theorem x64_ref_jump_run_spec",
                "Theorem x64_ref_jcc_ne_run_spec",
                "Theorem x64_ref_jcc_eq_run_spec",
                "Theorem x64_ref_loop_run_spec",
                "Theorem x64_ref_mem_run_spec",
                "Theorem x64_ref_ret_empty_run_spec",
            )
        ),
    )
    try:
        x86_relocrundemo_text = COQ_X86_RELOCRUNDEMO.read_text()
    except OSError as exc:
        checker.check("Coq x86 relocation-run demo file present", False, str(exc))
        x86_relocrundemo_text = ""
    checker.check(
        "Coq x86 relocation-run demo declarations",
        all(
            marker in x86_relocrundemo_text
            for marker in (
                "Definition hwr_demo_prog",
                "Lemma hwr_demo_ok_bool",
                "Lemma hwr_demo_driver_spec",
                "Theorem hwr_demo_agreement",
            )
        ),
    )
    try:
        x86_loophalt_text = COQ_X86_LOOP_HALT.read_text()
    except OSError as exc:
        checker.check("Coq x86 loop-halt file present", False, str(exc))
        x86_loophalt_text = ""
    checker.check(
        "Coq x86 loop-halt declarations",
        all(
            marker in x86_loophalt_text
            for marker in (
                "Definition x86_word_at",
                "Definition x86_halt_cell_nonzero",
                "Lemma x86_repN_word_at",
                "Lemma x86_repN_halt_cell",
                "Theorem body_halt_step_run_safeN",
                "Theorem body_iters_run_safeN_to2",
                "Theorem embed_x86_halt_cell_of_head_boundsN",
                "Theorem embed_x86_halt_cell_of_wanderN",
            )
        ),
    )
    try:
        x86_universality_text = COQ_X86_UNIVERSALITY.read_text()
    except OSError as exc:
        checker.check("Coq x86 universality file present", False, str(exc))
        x86_universality_text = ""
    checker.check(
        "Coq x86 universality declarations",
        all(
            marker in x86_universality_text
            for marker in (
                "Theorem nan0s_unified_image_x86_halt_cell_iffN",
                "Theorem always_right_x86_halt_cell_512N",
            )
        ),
    )
    try:
        x86_main_exit_text = COQ_X86_MAIN_EXIT.read_text()
    except OSError as exc:
        checker.check("Coq x86 main-exit file present", False, str(exc))
        x86_main_exit_text = ""
    checker.check(
        "Coq x86 main-exit declarations",
        "Lemma haltedframe_exit_runN" in x86_main_exit_text
        and "Lemma lp_step_decodeN" in x86_main_exit_text,
    )
    try:
        x86_puts_halt_text = COQ_X86_PUTS_HALT.read_text()
    except OSError as exc:
        checker.check("Coq x86 puts-halt file present", False, str(exc))
        x86_puts_halt_text = ""
    checker.check(
        "Coq x86 puts-halt declarations",
        all(
            marker in x86_puts_halt_text
            for marker in (
                "Theorem puts_prefixN",
                "Theorem puts_zero_returnN",
                "Theorem puts_nonzero_to_zeroN",
                "Theorem puts_pc84_haltsN",
            )
        ),
    )
    try:
        x86_main_halt_text = COQ_X86_MAIN_HALT.read_text()
    except OSError as exc:
        checker.check("Coq x86 main-halt file present", False, str(exc))
        x86_main_halt_text = ""
    checker.check(
        "Coq x86 main-halt declarations",
        all(
            marker in x86_main_halt_text
            for marker in (
                "Lemma mov1_call84_haltsN",
                "Lemma main_exit_paths_haltsN",
            )
        ),
    )
    try:
        x86_main_prefix_text = COQ_X86_MAIN_PREFIX.read_text()
        x86_main_compare_text = COQ_X86_MAIN_COMPARE.read_text()
        x86_main_arith_text = COQ_X86_MAIN_ARITH.read_text()
        x86_main_test_text = COQ_X86_MAIN_TEST.read_text()
    except OSError as exc:
        checker.check("Coq x86 main self-test files present", False, str(exc))
        x86_main_prefix_text = x86_main_compare_text = ""
        x86_main_arith_text = x86_main_test_text = ""
    checker.check(
        "Coq x86 main self-test declarations",
        all(
            marker in x86_main_prefix_text + x86_main_compare_text
            for marker in (
                "Theorem selftest_state_checkN",
                "Theorem selftest_head_checkN",
                "Theorem selftest_loop_entryN",
                "Theorem main_prefix_pc7N",
                "Theorem main_compare_stepN",
            )
        )
        and all(
            marker in x86_main_arith_text + x86_main_test_text
            for marker in (
                "Lemma main_arith_iterN",
                "Lemma main_arith_lastN",
                "Theorem main_cell_loop_pc7N",
                "Theorem main_pc7_to_exitN",
            )
        ),
    )
    try:
        x86_binary_halt_text = COQ_X86_BINARY_HALT.read_text()
    except OSError as exc:
        checker.check("Coq x86 binary-halt file present", False, str(exc))
        x86_binary_halt_text = ""
    checker.check(
        "Coq x86 binary-halt declarations",
        all(
            marker in x86_binary_halt_text
            for marker in (
                "Theorem main_from_halted_frameN",
                "Theorem embed_x86_binary_halt_of_head_boundsN",
                "Theorem embed_x86_binary_halt_of_wanderN",
                "Theorem nan0s_unified_image_x86_binary_halt_iffN",
                "Theorem always_right_x86_binary_halt_512N",
                "x_halted",
            )
        ),
    )
    try:
        x86_concrete_binary_halt_text = COQ_X86_CONCRETE_BINARY_HALT.read_text()
    except OSError as exc:
        checker.check("Coq x86 concrete binary-halt file present", False, str(exc))
        x86_concrete_binary_halt_text = ""
    checker.check(
        "Coq x86 concrete binary-halt declarations",
        all(
            marker in x86_concrete_binary_halt_text
            for marker in (
                "Definition X86BinaryHaltRunN",
                "Theorem x86_binary_halt_of_native_halt_20N",
                "Theorem p1_x86_binary_halt",
                "Theorem p1f_x86_binary_halt",
                "Theorem p1l_x86_binary_halt",
                "Theorem p1r_x86_binary_halt",
                "Theorem p1r3_x86_binary_halt",
                "Theorem p1rf_x86_binary_halt",
                "Theorem p1w_x86_binary_halt",
                "Theorem p2_x86_binary_halt",
                "Theorem p2r_x86_binary_halt",
                "Theorem p2s_x86_binary_halt",
                "Theorem p3r_x86_binary_halt",
            )
        ),
    )
    try:
        x86_family_binary_halt_text = COQ_X86_FAMILY_BINARY_HALT.read_text()
    except OSError as exc:
        checker.check("Coq x86 family binary-halt file present", False, str(exc))
        x86_family_binary_halt_text = ""
    checker.check(
        "Coq x86 family binary-halt declarations",
        all(
            marker in x86_family_binary_halt_text
            for marker in (
                "Theorem x86_binary_halt_of_native_halt_32N",
                "Theorem p1f_R_x86_binary_halt",
                "Theorem p1r_R_x86_binary_halt",
                "Theorem p1w_R_x86_binary_halt",
                "Theorem p2r_R_x86_binary_halt",
                "Theorem p3r_R_x86_binary_halt",
                "Theorem pwr_R_x86_binary_halt",
                "Theorem pwl_x86_binary_halt",
            )
        ),
    )
    try:
        x86_binary_halt_pc_text = COQ_X86_BINARY_HALT_PC.read_text()
    except OSError as exc:
        checker.check("Coq x86 binary-halt PC file present", False, str(exc))
        x86_binary_halt_pc_text = ""
    checker.check(
        "Coq x86 binary-halt PC declarations",
        all(
            marker in x86_binary_halt_pc_text
            for marker in (
                "Lemma main_exit_paths_haltsN_pc",
                "Theorem main_from_halted_frameN_pc",
                "Theorem lp_loop_init_binary_haltN_pc",
                "Theorem embed_x86_binary_halt_pc_of_head_boundsN",
                "Theorem embed_x86_binary_halt_pc_of_wanderN",
                "Theorem nan0s_unified_image_x86_binary_halt_pc_iffN",
                "Theorem always_right_x86_binary_halt_pc_512N",
            )
        ),
    )
    try:
        x64_run_projection_text = COQ_X64_RUN_PROJECTION.read_text()
    except OSError as exc:
        checker.check("Coq x64 run-projection file present", False, str(exc))
        x64_run_projection_text = ""
    checker.check(
        "Coq x64 run-projection declarations",
        all(
            marker in x64_run_projection_text
            for marker in (
                "Definition x64_ip_state_of_full",
                "Lemma x64_ip_dynamic_run_ip_offset",
                "Theorem x64_driver_run_refines_with_projection",
                "Theorem x64_driver_run_state_of_lp_projection",
                "Theorem x64_ip_dynamic_run_refines_with_projection",
                "Theorem x64_ip_dynamic_run_state_of_lp_projection",
                "Lemma x64_run_extra_halted_eq",
                "Lemma x64_run_extra_of_check_halted",
                "Theorem fixture_x64_ip_dynamic_run_ip",
                "Theorem fixture_x64_ip_dynamic_run_final_state",
            )
        ),
    )
    try:
        x64_binary_halt_text = COQ_X64_BINARY_HALT.read_text()
    except OSError as exc:
        checker.check("Coq x64 binary-halt file present", False, str(exc))
        x64_binary_halt_text = ""
    checker.check(
        "Coq x64 binary-halt declarations",
        all(
            marker in x64_binary_halt_text
            for marker in (
                "Definition x64_check_addr_bound",
                "Lemma x64_step_extra_check_sound",
                "Lemma x64_run_extra_halted_check_sound",
                "Lemma no_halt_before_cfg_sound",
                "Definition x64_embedded_loop_init",
                "Definition x64_ip_fixture_run",
                "Definition X64BinaryHaltRunN",
                "Theorem x64_binary_halt_of_native_check",
                "Theorem p1_x64_binary_halt",
                "Theorem p1f_x64_binary_halt",
                "Theorem p1l_x64_binary_halt",
                "Theorem p1r_x64_binary_halt",
                "Theorem p1r3_x64_binary_halt",
                "Theorem p1rf_x64_binary_halt",
                "Theorem p1w_x64_binary_halt",
                "Theorem p2_x64_binary_halt",
                "Theorem p2r_x64_binary_halt",
                "Theorem p2s_x64_binary_halt",
                "Theorem p3r_x64_binary_halt",
            )
        ),
    )
    try:
        x64_always_right_text = COQ_X64_ALWAYS_RIGHT.read_text()
    except OSError as exc:
        checker.check("Coq x64 always-right file present", False, str(exc))
        x64_always_right_text = ""
    checker.check(
        "Coq x64 always-right declarations",
        all(
            marker in x64_always_right_text
            for marker in (
                "Definition always_right_x64_loop0",
                "Definition always_right_x64_bound",
                "Lemma always_right_x64_check",
                "Lemma always_right_x64_ready",
                "Theorem always_right_x64_binary_halt_512",
                "x64_ip_fixture_run",
            )
        ),
    )
    try:
        x64_family_binary_halt_text = COQ_X64_FAMILY_BINARY_HALT.read_text()
    except OSError as exc:
        checker.check("Coq x64 family binary-halt file present", False, str(exc))
        x64_family_binary_halt_text = ""
    checker.check(
        "Coq x64 family binary-halt declarations",
        all(
            marker in x64_family_binary_halt_text
            for marker in (
                "Lemma p1f_native_m_eq_clock",
                "Theorem p1f_R_x64_binary_halt_of_check",
                "Definition p1f_r1_x64_loop0",
                "Lemma p1f_r1_x64_no_halt_check",
                "Lemma p1f_r1_x64_check",
                "Theorem p1f_r1_x64_binary_halt",
                "Lemma p1f_r2_x64_check",
                "Theorem p1f_r2_x64_binary_halt",
                "Lemma p1f_r3_x64_check",
                "Theorem p1f_r3_x64_binary_halt",
                "x64_run_extra_halted_check",
            )
        ),
    )
    try:
        x64_universality_text = COQ_X64_UNIVERSALITY.read_text()
    except OSError as exc:
        checker.check("Coq x64 universality file present", False, str(exc))
        x64_universality_text = ""
    checker.check(
        "Coq x64 universality declarations",
        all(
            marker in x64_universality_text
            for marker in (
                "Definition x64_step_extra_check_exact",
                "Lemma x64_step_extra_check_exact_sound",
                "Lemma x64_step_extra_check_exact_complete",
                "Fixpoint x64_run_extra_halted_check_exact",
                "Lemma x64_run_extra_halted_check_exact_sound",
                "Lemma x64_run_extra_halted_check_exact_complete",
                "Theorem x64_binary_halt_of_exact_check",
                "Lemma X64BinaryHaltRunN_addr",
                "Theorem nan0s_unified_image_x64_binary_halt_iffN",
            )
        ),
    )
    try:
        x64_architecture_capstone_text = COQ_X64_ARCHITECTURE_CAPSTONE.read_text()
    except OSError as exc:
        checker.check("Coq x64 architecture capstone file present", False, str(exc))
        x64_architecture_capstone_text = ""
    checker.check(
        "Coq x64 architecture capstone declarations",
        all(
            marker in x64_architecture_capstone_text
            for marker in (
                "Theorem x64_dynamic_hwr_agreement",
                "Theorem fixture_dynamic_hwr_agreement",
                "x64_ip_dynamic_run_eq_driver",
                "x64_hwr_run_full_eq_driver",
                "x64_hwr_run_rel",
                "fixture_hwr_run_final",
            )
        ),
    )
    try:
        x64_family_more_text = COQ_X64_FAMILY_MORE.read_text()
    except OSError as exc:
        checker.check("Coq x64 family-more file present", False, str(exc))
        x64_family_more_text = ""
    checker.check(
        "Coq x64 p1r family boundary R=0 declarations",
        all(
            marker in x64_family_more_text
            for marker in (
                "Definition p1r_fam0_kw",
                "Definition p1r_fam0_loop0",
                "Lemma p1r_fam0_kw_lt20",
                "Lemma p1r_fam0_no_halt_check",
                "Lemma p1r_fam0_check",
                "Theorem p1r_fam0_x64_binary_halt",
                "Definition p1r_r1_kw",
                "Theorem p1r_r1_x64_binary_halt",
                "Definition p1w_r0_kw",
                "Theorem p1w_r0_x64_binary_halt",
                "Definition p2r_r0_kw",
                "Theorem p2r_r0_x64_binary_halt",
            )
        ),
    )
    try:
        x64_output_capstone_text = COQ_X64_OUTPUT_CAPSTONE.read_text()
    except OSError as exc:
        checker.check("Coq x64 output-capstone file present", False, str(exc))
        x64_output_capstone_text = ""
    checker.check(
        "Coq x64 output-layer capstone declarations",
        all(
            marker in x64_output_capstone_text
            for marker in (
                "Theorem fixture_output_layers_agree",
                "f_out (hwr_full fixture_hwr_final) = pass_string",
                "dev_out fixture_out_dev_final = pass_string",
                "x64_byte_run_trace 21025 fixture_prog_full",
                "fixture_x64_prog_flat_bytes",
            )
        ),
    )
    try:
        x86_refisa_bridge_text = COQ_X86_REFISA_BRIDGE.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA bridge file present", False, str(exc))
        x86_refisa_bridge_text = ""
    checker.check(
        "Coq x86 reference-ISA bridge declarations",
        all(
            marker in x86_refisa_bridge_text
            for marker in (
                "Definition x64_ref_state_of_hw",
                "Lemma x64_ref_state_of_hw_rel",
                "Theorem x64_ref_run_refines_hw_of_rel",
                "Definition fixture_hwr_init_ref",
                "Theorem fixture_hwr_init_ref_rel",
            )
        ),
    )
    try:
        literal_vm_projection_text = COQ_LITERAL_VM_PROJECTION.read_text()
    except OSError as exc:
        checker.check("Coq literal VM projection file present", False, str(exc))
        literal_vm_projection_text = ""
    checker.check(
        "Coq literal VM final projection declarations",
        all(
            marker in literal_vm_projection_text
            for marker in (
                "Lemma Rlp_literal_final_projections",
                "Theorem fixture_vm_final_state",
                "vm_pc vm = 28",
                "vm_reg vm 1 = 4357",
                "vm_mem vm action_state_addr = 2",
                "vm_mem vm action_head_addr = 166",
                "vm_mem vm action_halt_addr = 0",
            )
        ),
    )
    try:
        architecture_capstone_text = COQ_ARCHITECTURE_CAPSTONE.read_text()
    except OSError as exc:
        checker.check("Coq architecture capstone file present", False, str(exc))
        architecture_capstone_text = ""
    checker.check(
        "Coq architecture capstone declarations",
        all(
            marker in architecture_capstone_text
            for marker in (
                "Theorem nan0s_unified_image_x64_binary_halt_iffN_of_checker",
                "Theorem fixture_architecture_capstone",
                "x64_run_extra_halted_check",
                "x64_run_extra_halted_eq",
                "fixture_dynamic_hwr_agreement",
                "fixture_hwr_init_ref_rel",
                "dev_out fixture_out_dev_final = pass_string",
            )
        ),
    )
    try:
        x64_family_wrappers_text = COQ_X64_FAMILY_WRAPPERS.read_text()
    except OSError as exc:
        checker.check("Coq x64 family-wrapper file present", False, str(exc))
        x64_family_wrappers_text = ""
    checker.check(
        "Coq x64 family-wrapper declarations",
        all(
            marker in x64_family_wrappers_text
            for marker in (
                "Theorem p1r_R_x64_binary_halt_of_check",
                "Theorem p1w_R_x64_binary_halt_of_check",
                "Theorem p2r_R_x64_binary_halt_of_check",
                "Theorem p3r_R_x64_binary_halt_of_check",
                "Theorem pwr_R_x64_binary_halt_of_check",
                "Theorem pwl_x64_binary_halt_of_check",
            )
        ),
    )
    try:
        x64_family_width_text = COQ_X64_FAMILY_WIDTH.read_text()
    except OSError as exc:
        checker.check("Coq x64 family-width file present", False, str(exc))
        x64_family_width_text = ""
    checker.check(
        "Coq x64 width-family instance declarations",
        all(
            marker in x64_family_width_text
            for marker in (
                "Theorem pwl1_x64_binary_halt",
                "Theorem pwl3_x64_binary_halt",
                "Theorem pwr3r0_x64_binary_halt",
                "pwl_x64_binary_halt_of_check",
                "pwr_R_x64_binary_halt_of_check",
            )
        ),
    )
    try:
        x86_refisa_hwr_text = COQ_X86_REFISA_HWR.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA hardware-driver file present", False, str(exc))
        x86_refisa_hwr_text = ""
    checker.check(
        "Coq x86 reference-ISA hardware-driver declarations",
        all(
            marker in x86_refisa_hwr_text
            for marker in (
                "Definition x64_ref_call_fix",
                "Lemma x64_hwr_call_fix_hw_rel",
                "Definition x64_hwr_step_len",
                "Theorem x64_hwr_step_ref_rel",
                "Fixpoint x64_ref_hwr_run",
                "Theorem x64_hwr_run_ref_rel",
            )
        ),
    )
    try:
        x86_refisa_hwr_demo_text = COQ_X86_REFISA_HWR_DEMO.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA hardware-driver demo file present", False, str(exc))
        x86_refisa_hwr_demo_text = ""
    checker.check(
        "Coq x86 reference-ISA hardware-driver demo declarations",
        all(
            marker in x86_refisa_hwr_demo_text
            for marker in (
                "Fixpoint x64_ref_hwr_ok_bool",
                "Lemma x64_ref_hwr_ok_bool_sound",
                "Lemma hwr_demo_ref_ok_bool",
                "Theorem hwr_demo_ref_run_rel",
                "Theorem hwr_demo_ref_final_properties",
            )
        ),
    )
    try:
        x86_refisa_shadow_text = COQ_X86_REFISA_SHADOW.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA shadow file present", False, str(exc))
        x86_refisa_shadow_text = ""
    checker.check(
        "Coq x86 reference-ISA shadow declarations",
        all(
            marker in x86_refisa_shadow_text
            for marker in (
                "Definition x64_ref_known_next",
                "Definition x64_ref_lp_shadow_ins_bool",
                "Fixpoint x64_ref_lp_shadow_check",
                "Lemma x64_ref_run_straight_encode",
            )
        ),
    )
    try:
        x86_refisa_block_text = COQ_X86_REFISA_BLOCK.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA block file present", False, str(exc))
        x86_refisa_block_text = ""
    checker.check(
        "Coq x86 reference-ISA block declarations",
        all(
            marker in x86_refisa_block_text
            for marker in (
                "Definition x64_ref_ins_shift_ok",
                "Lemma x64_hwr_step_len_nonctl",
                "Lemma x64_ref_nonctl_block_prop",
            )
        ),
    )
    try:
        x86_refisa_control_text = COQ_X86_REFISA_CONTROL.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA control file present", False, str(exc))
        x86_refisa_control_text = ""
    checker.check(
        "Coq x86 reference-ISA control declarations",
        all(
            marker in x86_refisa_control_text
            for marker in (
                "Lemma x64_ref_pjmp_block_prop",
                "Lemma x64_ref_pcall_block_prop",
                "Lemma x64_ref_pretp_block_prop",
                "Theorem x64_ref_hwr_block_prop",
            )
        ),
    )
    try:
        x86_refisa_hwrlp_text = COQ_X86_REFISA_HWRLP.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA LP-soundness file present", False, str(exc))
        x86_refisa_hwrlp_text = ""
    checker.check(
        "Coq x86 reference-ISA LP-soundness declarations",
        all(
            marker in x86_refisa_hwrlp_text
            for marker in (
                "Lemma x64_ref_run_limit",
                "Lemma x64_ref_hwr_after_limit",
                "Theorem x64_ref_hwr_ok_of_lp_check",
            )
        ),
    )
    try:
        x86_refisa_fixture_text = COQ_X86_REFISA_FIXTURE.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA fixture file present", False, str(exc))
        x86_refisa_fixture_text = ""
    checker.check(
        "Coq x86 reference-ISA fixture declarations",
        all(
            marker in x86_refisa_fixture_text
            for marker in (
                "Lemma fixture_ref_lp_shadow_check_true",
                "Lemma fixture_ref_hwr_ok",
                "Theorem fixture_hwr_ref_run_rel",
                "Theorem fixture_ref_hwr_final_properties",
            )
        ),
    )
    try:
        x86_refisa_capstone_text = COQ_X86_REFISA_CAPSTONE.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA capstone file present", False, str(exc))
        x86_refisa_capstone_text = ""
    checker.check(
        "Coq x86 reference-ISA capstone declarations",
        all(
            marker in x86_refisa_capstone_text
            for marker in (
                "Theorem x64_ref_hwr_run_lp_agreement",
                "Theorem fixture_ref_hwr_driver_agreement",
                "Theorem fixture_reference_capstone",
            )
        ),
    )
    try:
        x86_refisa_initial_text = COQ_X86_REFISA_INITIAL.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA initial-state file present", False, str(exc))
        x86_refisa_initial_text = ""
    checker.check(
        "Coq x86 reference-ISA initial-state declarations",
        all(
            marker in x86_refisa_initial_text
            for marker in (
                "Definition x64_hwr_init_of_lp",
                "Definition x64_ref_init_of_lp",
                "Lemma x64_hwr_init_of_lp_rel",
                "Lemma x64_hwr_init_of_lp_ref_rel",
                "Theorem x64_ref_hwr_run_lp_init_agreement",
            )
        ),
    )
    try:
        x86_refisa_embedded_text = COQ_X86_REFISA_EMBEDDED.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA embedded-run file present", False, str(exc))
        x86_refisa_embedded_text = ""
    checker.check(
        "Coq x86 reference-ISA embedded-run declarations",
        all(
            marker in x86_refisa_embedded_text
            for marker in (
                "Theorem x64_ref_hwr_run_loop_init_agreement",
                "Theorem x64_ref_hwr_run_loop_halted_certificate",
            )
        ),
    )
    try:
        x64_full_reference_check_text = COQ_X64_FULL_REFERENCE_CHECK.read_text()
    except OSError as exc:
        checker.check("Coq x64 full reference checker file present", False, str(exc))
        x64_full_reference_check_text = ""
    checker.check(
        "Coq x64 full reference checker declarations",
        all(
            marker in x64_full_reference_check_text
            for marker in (
                "Fixpoint x64_embedded_full_check",
                "Lemma x64_embedded_full_check_old",
                "Lemma x64_embedded_full_check_prefix",
                "Theorem x64_embedded_full_check_reference_certificate",
            )
        ),
    )
    try:
        x64_reference_universality_text = COQ_X64_REFERENCE_UNIVERSALITY.read_text()
    except OSError as exc:
        checker.check("Coq x64 reference-ISA universality file present", False, str(exc))
        x64_reference_universality_text = ""
    checker.check(
        "Coq x64 reference-ISA universality declarations",
        all(
            marker in x64_reference_universality_text
            for marker in (
                "Definition X64RefHaltedCertificate",
                "Definition X64ReferenceHaltedRunN",
                "Theorem nan0s_unified_image_x64_reference_halt_iffN",
            )
        ),
    )
    external_oracle_ok = False
    external_oracle_detail = ""
    try:
        proc = subprocess.run(
            [sys.executable, str(X86_REFISA_EXTERNAL_CHECK)],
            cwd=ROOT,
            text=True,
            capture_output=True,
        )
        external_oracle_ok = proc.returncode == 0
        external_oracle_detail = (proc.stdout + proc.stderr).strip()
    except OSError as exc:
        external_oracle_detail = str(exc)
    checker.check(
        "Independent x86-64 reference-ISA oracle validates generated vectors",
        external_oracle_ok,
        external_oracle_detail,
    )
    try:
        x86_refisa_external_text = COQ_X86_REFISA_EXTERNAL_VECTORS.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA external-vector file present", False, str(exc))
        x86_refisa_external_text = ""
    checker.check(
        "Coq x86 reference-ISA external-vector declarations",
        (
            len(re.findall(
                r"^Definition ext_[A-Za-z0-9_]+ : list X64Instr",
                x86_refisa_external_text,
                re.MULTILINE,
            )) == 39
            and len(re.findall(
                r"^Lemma ext_[A-Za-z0-9_]+_spec :",
                x86_refisa_external_text,
                re.MULTILINE,
            )) == 39
            and "Lemma ext_call_ret_spec :" in x86_refisa_external_text
            and "Lemma ext_memory_ops_spec :" in x86_refisa_external_text
            and "Lemma ext_jcc_matrix_ae_00_spec :" in x86_refisa_external_text
            and "Lemma ext_jcc_matrix_a_10_spec :" in x86_refisa_external_text
            and "Lemma ext_nested_call_ret_spec :" in x86_refisa_external_text
            and "Lemma ext_memory_edges_spec :" in x86_refisa_external_text
            and "Lemma ext_shift_count_31_spec :" in x86_refisa_external_text
        ),
    )
    try:
        external_audit = json.loads(X86_REFISA_EXTERNAL_AUDIT.read_text())
    except (OSError, json.JSONDecodeError) as exc:
        checker.check("x86 reference-ISA external audit metadata present", False, str(exc))
        external_audit = {}
    checker.check(
        "x86 reference-ISA external audit metadata content",
        (
            external_audit.get("oracle") == "independent-python-x86-64-subset"
            and external_audit.get("vector_count") == 39
            and external_audit.get("semantic_result") == "pass"
            and external_audit.get("raw_control_fields_conformant") is True
            and len(external_audit.get("raw_encoding_equal_vectors", [])) == 39
            and external_audit.get("raw_encoding_differing_vectors") == []
            and len(external_audit.get("raw_execution_matching_vectors", [])) == 39
            and external_audit.get("raw_execution_nonmatching_vectors") == []
            and "control_encoding" in external_audit
        ),
    )
    checker.check(
        "x86 reference-ISA external memory and flag-matrix coverage",
        (
            external_audit.get("memory_checked_vectors")
            == ["ext_memory_edges", "ext_memory_ops"]
            and external_audit.get("memory_word_observations") == 9
            and external_audit.get("condition_code_flag_combinations")
            == ["00", "01", "10"]
            and "ZF=1,CF=1" in external_audit.get("condition_code_flag_exclusion", "")
        ),
    )
    fixture_scale_audit = external_audit.get("fixture_scale_validation", {})
    checker.check(
        "x86 reference-ISA external full-fixture validation",
        (
            fixture_scale_audit.get("result") == "pass"
            and fixture_scale_audit.get("source_image")
            == "formal/utm/data/mth_minsky_test.le64.bin"
            and fixture_scale_audit.get("memory_image_words") == 4366
            and fixture_scale_audit.get("decoded_code_words") == 99
            and fixture_scale_audit.get("raw_x86_program_bytes") == 1647
            and fixture_scale_audit.get("raw_x86_program_checksum")
            == "0x437f97d6a6588409"
            and "poly64_131"
            in fixture_scale_audit.get("raw_x86_program_checksum_scheme", "")
            and fixture_scale_audit.get("guest_block_steps") == 21025
            and fixture_scale_audit.get("guest_instruction_kinds_total") == 15
            and fixture_scale_audit.get("guest_instruction_kinds_covered")
            == [
                "ADD", "BOOL", "CALL", "CMP", "HALT", "JMP", "LD",
                "MOVI", "PUTC", "RET", "RETP", "SHL", "SHR", "ST", "SUB",
            ]
            and fixture_scale_audit.get("raw_x86_instruction_steps") == 62692
            and fixture_scale_audit.get("halted") is True
            and fixture_scale_audit.get("final_rip_byte_offset") == 467
            and fixture_scale_audit.get("final_guest_pc") == 28
            and fixture_scale_audit.get("final_rsp") == 64
            and fixture_scale_audit.get("final_reg1") == 4357
            and fixture_scale_audit.get("final_control_cells")
            == {"state": 2, "head": 166, "halt": 0}
            and fixture_scale_audit.get("output_ascii")
            == "MTH MINSKY NATIVE PASS"
            and fixture_scale_audit.get("output_hex")
            == "4d5448204d494e534b59204e41544956452050415353"
        ),
    )
    try:
        x86_refisa_dynamic_text = COQ_X86_REFISA_DYNAMIC.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA dynamic-loop file present", False, str(exc))
        x86_refisa_dynamic_text = ""
    checker.check(
        "Coq x86 reference-ISA dynamic-loop declarations",
        all(
            marker in x86_refisa_dynamic_text
            for marker in (
                "Theorem x64_ref_hwr_dynamic_agreement",
                "Theorem fixture_dynamic_reference_agreement",
            )
        ),
    )
    try:
        x86_refisa_full_check_fixture_text = COQ_X86_REFISA_FULL_CHECK_FIXTURE.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA full-checker fixture file present", False, str(exc))
        x86_refisa_full_check_fixture_text = ""
    checker.check(
        "Coq x86 reference-ISA full-checker fixture declarations",
        all(
            marker in x86_refisa_full_check_fixture_text
            for marker in (
                "Lemma x64_embedded_full_check_of_components",
                "Lemma fixture_embedded_full_check_true",
                "Theorem fixture_embedded_full_check_reference_certificate",
            )
        ),
    )
    try:
        x64_ref_univ_split_text = COQ_X64_REFERENCE_UNIVERSALITY_SPLIT.read_text()
    except OSError as exc:
        checker.check("Coq x64 split reference-universality file present", False, str(exc))
        x64_ref_univ_split_text = ""
    checker.check(
        "Coq x64 split reference-universality declarations",
        all(
            marker in x64_ref_univ_split_text
            for marker in (
                "Theorem x64_embedded_full_check_iff_components",
                "Theorem nan0s_unified_image_x64_reference_halt_iffN_split",
            )
        ),
    )
    try:
        master_capstone_text = COQ_MASTER_CAPSTONE.read_text()
    except OSError as exc:
        checker.check("Coq master fixture capstone file present", False, str(exc))
        master_capstone_text = ""
    checker.check(
        "Coq master fixture capstone declarations",
        "Theorem fixture_master_capstone" in master_capstone_text
        and "fixture_embedded_full_check_checks" in master_capstone_text
        and "x64_ref_hwr_run 21025" in master_capstone_text,
    )
    try:
        external_fixture_anchors_text = COQ_EXTERNAL_FIXTURE_ANCHORS.read_text()
    except OSError as exc:
        checker.check("Coq external fixture numeric anchors file present", False, str(exc))
        external_fixture_anchors_text = ""
    checker.check(
        "Coq external fixture numeric anchors declarations",
        all(
            marker in external_fixture_anchors_text
            for marker in (
                "Theorem fixture_external_audit_anchors",
                "List.length fixture_x64 = 1647%nat",
                "x64_block_offset fixture_prog_full 28 = 467",
                "external_anchor_fixture_x64_checksum",
                "0x437F97D6A6588409%N",
                "x64_reloc_program_bytes fixture_prog_full",
                "List.length (lp_out_chars pass_string) = 22%nat",
            )
        ),
    )
    try:
        x86_refisa_condition_audit_text = COQ_X86_REFISA_CONDITION_AUDIT.read_text()
    except OSError as exc:
        checker.check("Coq x86 reference-ISA condition audit file present", False, str(exc))
        x86_refisa_condition_audit_text = ""
    checker.check(
        "Coq x86 reference-ISA condition audit declarations",
        all(
            marker in x86_refisa_condition_audit_text
            for marker in (
                "Definition x64_std_x86_cc",
                "Lemma x64_ref_cc_holds_std_of_admissible",
                "Theorem x64_ref_cc_holds_matches_independent_x86",
                "Theorem x64_std_cc_holds_pjmp_of_preg",
                "Theorem x64_std_cc_holds_pretp_of_preg",
            )
        ),
    )
    try:
        x64_family_extra_text = COQ_X64_FAMILY_EXTRA.read_text()
    except OSError as exc:
        checker.check("Coq x64 extra family instances file present", False, str(exc))
        x64_family_extra_text = ""
    checker.check(
        "Coq x64 extra family instances declarations",
        all(
            marker in x64_family_extra_text
            for marker in (
                "Theorem p1w_r1_x64_binary_halt",
                "Theorem p2r_r1_x64_binary_halt",
                "Theorem p3r_r0_x64_binary_halt",
                "Theorem pwl2_x64_binary_halt",
                "Theorem pwr2r0_x64_binary_halt",
            )
        ),
    )
    try:
        x86_refisa_embedded_initial_text = COQ_X86_REFISA_EMBEDDED_INITIAL.read_text()
    except OSError as exc:
        checker.check("Coq x86 embedded initial-state file present", False, str(exc))
        x86_refisa_embedded_initial_text = ""
    checker.check(
        "Coq x86 embedded initial-state declarations",
        all(
            marker in x86_refisa_embedded_initial_text
            for marker in (
                "Definition x64_embedded_hwr_init",
                "Definition x64_embedded_ref_init",
                "Lemma x64_embedded_stack_rep",
                "Lemma x64_embedded_ref_init_rel",
            )
        ),
    )
    try:
        x64_reference_concrete_text = COQ_X64_REFERENCE_CONCRETE.read_text()
    except OSError as exc:
        checker.check("Coq x64 concrete reference-run file present", False, str(exc))
        x64_reference_concrete_text = ""
    checker.check(
        "Coq x64 concrete reference-run declarations",
        all(
            marker in x64_reference_concrete_text
            for marker in (
                "Lemma p1_hwr_lp_ok_check_bound",
                "Lemma p1_ref_lp_shadow_check_bound",
                "Theorem p1_x64_reference_halted_run",
            )
        ),
    )
    try:
        x64_family_boundaries_text = COQ_X64_FAMILY_BOUNDARIES.read_text()
    except OSError as exc:
        checker.check("Coq x64 boundary-family instances file present", False, str(exc))
        x64_family_boundaries_text = ""
    checker.check(
        "Coq x64 boundary-family instances declarations",
        all(
            marker in x64_family_boundaries_text
            for marker in (
                "Theorem p1r_r2_x64_binary_halt",
                "Theorem p1r_r3_x64_binary_halt",
                "Theorem p1w_r2_x64_binary_halt",
            )
        ),
    )
    try:
        x64_reference_concrete_lookup_text = COQ_X64_REFERENCE_CONCRETE_LOOKUP.read_text()
    except OSError as exc:
        checker.check("Coq x64 concrete lookup reference-run file present", False, str(exc))
        x64_reference_concrete_lookup_text = ""
    checker.check(
        "Coq x64 concrete lookup reference-run declarations",
        all(
            marker in x64_reference_concrete_lookup_text
            for marker in (
                "Lemma p1f_r1_hwr_lp_ok_check_bound",
                "Lemma p1f_r1_ref_lp_shadow_check_bound",
                "Theorem p1f_r1_x64_reference_halted_run",
            )
        ),
    )
    try:
        x64_reference_concrete_left_text = COQ_X64_REFERENCE_CONCRETE_LEFT.read_text()
    except OSError as exc:
        checker.check("Coq x64 concrete left-move reference-run file present", False, str(exc))
        x64_reference_concrete_left_text = ""
    checker.check(
        "Coq x64 concrete left-move reference-run declarations",
        all(
            marker in x64_reference_concrete_left_text
            for marker in (
                "Lemma p1l_hwr_lp_ok_check_bound",
                "Lemma p1l_ref_lp_shadow_check_bound",
                "Theorem p1l_x64_reference_halted_run",
            )
        ),
    )
    try:
        x64_reference_concrete_capstone_text = COQ_X64_REFERENCE_CONCRETE_CAPSTONE.read_text()
    except OSError as exc:
        checker.check("Coq x64 concrete reference capstone file present", False, str(exc))
        x64_reference_concrete_capstone_text = ""
    checker.check(
        "Coq x64 concrete reference capstone declarations",
        all(
            marker in x64_reference_concrete_capstone_text
            for marker in (
                "Theorem X64ReferenceHaltedRunN_source_halt",
                "Theorem X64ReferenceHaltedRunN_iff_of_witness",
                "Theorem p1_x64_reference_halt_iff",
                "Theorem p1f_r1_x64_reference_halt_iff",
                "Theorem p1l_x64_reference_halt_iff",
                "Theorem p2r_r1_x64_reference_halt_iff",
                "Theorem p3r_r0_x64_reference_halt_iff",
                "Theorem concrete_reference_augmented_capstone",
            )
        ),
    )
    try:
        x64_reference_concrete_wide_text = COQ_X64_REFERENCE_CONCRETE_WIDE.read_text()
    except OSError as exc:
        checker.check("Coq x64 width-two concrete reference file present", False, str(exc))
        x64_reference_concrete_wide_text = ""
    checker.check(
        "Coq x64 width-two concrete reference declarations",
        all(
            marker in x64_reference_concrete_wide_text
            for marker in (
                "Lemma p2r_r1_hwr_lp_ok_check_bound",
                "Lemma p2r_r1_ref_lp_shadow_check_bound",
                "Theorem p2r_r1_x64_reference_halted_run",
            )
        ),
    )
    try:
        x64_reference_window_text = COQ_X64_REFERENCE_WINDOW.read_text()
    except OSError as exc:
        checker.check("Coq x64 windowed reference-universality file present", False, str(exc))
        x64_reference_window_text = ""
    checker.check(
        "Coq x64 windowed reference-universality declarations",
        all(
            marker in x64_reference_window_text
            for marker in (
                "Definition lic_x64_window_halting",
                "Lemma lic_x64_window_halting_small_window",
                "Lemma lic_x64_window_halting_source",
                "Lemma X64ReferenceHaltedRunN_x64_window",
                "Theorem nan0s_unified_image_x64_reference_window_iffN",
                "Theorem nan0s_unified_image_x64_reference_window_iffN_split",
            )
        ),
    )
    try:
        x64_residual_text = COQ_X64_RESIDUAL.read_text()
    except OSError as exc:
        checker.check("Coq x64 residual address checker file present", False, str(exc))
        x64_residual_text = ""
    checker.check(
        "Coq x64 residual address checker declarations",
        all(
            marker in x64_residual_text
            for marker in (
                "Definition x64_fixture_mem_shape",
                "Lemma lp_runN_reg0_preserved_safe",
                "Lemma x64_embedded_loop_init_reg0",
                "Definition x64_step_extra_residual",
                "Lemma x64_step_extra_of_fixture_shape",
                "Theorem x64_run_extra_of_residual",
                "Theorem x64_run_extra_of_residual_embedded",
            )
        ),
    )
    try:
        x64_control_residual_text = COQ_X64_CONTROL_RESIDUAL.read_text()
    except OSError as exc:
        checker.check("Coq x64 control residual checker file present", False, str(exc))
        x64_control_residual_text = ""
    checker.check(
        "Coq x64 control residual checker declarations",
        all(
            marker in x64_control_residual_text
            for marker in (
                "Definition x64_hwr_lp_stack_residual",
                "Lemma x64_hwr_lp_ins_bool_of_fixture",
                "Fixpoint x64_hwr_lp_ok_check_residual",
                "Theorem x64_hwr_lp_ok_check_of_residual",
                "Theorem x64_hwr_lp_ok_check_embedded_of_residual",
            )
        ),
    )
    try:
        x64_shadow_residual_text = COQ_X64_SHADOW_RESIDUAL.read_text()
    except OSError as exc:
        checker.check("Coq x64 shadow residual checker file present", False, str(exc))
        x64_shadow_residual_text = ""
    checker.check(
        "Coq x64 shadow residual checker declarations",
        all(
            marker in x64_shadow_residual_text
            for marker in (
                "Definition x64_ref_lp_shadow_residual",
                "Lemma x64_ref_lp_shadow_ins_bool_of_fixture",
                "Fixpoint x64_ref_lp_shadow_check_residual",
                "Theorem x64_ref_lp_shadow_check_of_residual",
                "Theorem x64_ref_lp_shadow_check_embedded_of_residual",
            )
        ),
    )
    try:
        x64_residual_universality_text = COQ_X64_RESIDUAL_UNIVERSALITY.read_text()
    except OSError as exc:
        checker.check("Coq x64 residual universality file present", False, str(exc))
        x64_residual_universality_text = ""
    checker.check(
        "Coq x64 residual universality declarations",
        all(
            marker in x64_residual_universality_text
            for marker in (
                "Lemma LPReadyN_x64_embedded_loop_init_of_bounds",
                "Theorem nan0s_unified_image_x64_reference_residual_iffN",
            )
        ),
    )
    try:
        x64_residual_check_text = COQ_X64_RESIDUAL_CHECK.read_text()
    except OSError as exc:
        checker.check("Coq x64 residual full-check constructor file present", False, str(exc))
        x64_residual_check_text = ""
    checker.check(
        "Coq x64 residual full-check constructor declarations",
        "Theorem x64_embedded_full_check_of_residuals" in x64_residual_check_text,
    )
    try:
        x64_reference_concrete_three_text = COQ_X64_REFERENCE_CONCRETE_THREE.read_text()
    except OSError as exc:
        checker.check("Coq x64 width-three concrete reference file present", False, str(exc))
        x64_reference_concrete_three_text = ""
    checker.check(
        "Coq x64 width-three concrete reference declarations",
        all(
            marker in x64_reference_concrete_three_text
            for marker in (
                "Lemma p3r_r0_hwr_lp_ok_check_bound",
                "Lemma p3r_r0_ref_lp_shadow_check_bound",
                "Theorem p3r_r0_x64_reference_halted_run",
            )
        ),
    )
    try:
        x64_reference_concrete_lookup_two_text = COQ_X64_REFERENCE_CONCRETE_LOOKUP_TWO.read_text()
    except OSError as exc:
        checker.check("Coq x64 concrete R=2 lookup reference-run file present", False, str(exc))
        x64_reference_concrete_lookup_two_text = ""
    checker.check(
        "Coq x64 concrete R=2 lookup reference-run declarations",
        all(
            marker in x64_reference_concrete_lookup_two_text
            for marker in (
                "Lemma p1f_r2_hwr_lp_ok_check_bound",
                "Lemma p1f_r2_ref_lp_shadow_check_bound",
                "Theorem p1f_r2_x64_reference_halted_run",
            )
        ),
    )
    try:
        x64_control_abstract_text = COQ_X64_CONTROL_ABSTRACT.read_text()
    except OSError as exc:
        checker.check("Coq x64 control abstract automaton file present", False, str(exc))
        x64_control_abstract_text = ""
    checker.check(
        "Coq x64 control abstract automaton declarations",
        all(
            marker in x64_control_abstract_text
            for marker in (
                "Definition ctrl_states",
                "Lemma ctrl_table_ok_true",
                "Lemma ctrl_abs_ok_local",
                "Lemma ctrl_abs_ok_step",
                "Lemma ctrl_abs_init_ok",
            )
        ),
    )
    try:
        x64_control_shape_text = COQ_X64_CONTROL_SHAPE.read_text()
    except OSError as exc:
        checker.check("Coq x64 control shape audit file present", False, str(exc))
        x64_control_shape_text = ""
    checker.check(
        "Coq x64 control shape audit declarations",
        all(
            marker in x64_control_shape_text
            for marker in (
                "Lemma fixture_prog_full_ins_shape",
                "Lemma fixture_ins_shape_of_nth",
                "Lemma ins_shape_r15",
                "Lemma ins_shape_r3",
                "Lemma ins_shape_store",
            )
        ),
    )
    try:
        x64_control_sim_aux_text = COQ_X64_CONTROL_SIM_AUX.read_text()
    except OSError as exc:
        checker.check("Coq x64 control simulation auxiliary file present", False, str(exc))
        x64_control_sim_aux_text = ""
    checker.check(
        "Coq x64 control simulation auxiliary declarations",
        all(
            marker in x64_control_sim_aux_text
            for marker in (
                "Record CtrlInv",
                "Lemma abs_local_ok_parts",
                "Lemma x64_lp_k_pack_eq",
                "Lemma x86_pred_holds_lp_eq",
            )
        ),
    )
    try:
        x64_control_residual_sound_text = COQ_X64_CONTROL_RESIDUAL_SOUND.read_text()
    except OSError as exc:
        checker.check("Coq x64 control residual soundness file present", False, str(exc))
        x64_control_residual_sound_text = ""
    checker.check(
        "Coq x64 control residual soundness declarations",
        "Lemma ctrl_residual_sound" in x64_control_residual_sound_text,
    )
    try:
        x64_control_sim_step_aux_text = COQ_X64_CONTROL_SIM_STEP_AUX.read_text()
    except OSError as exc:
        checker.check("Coq x64 control simulation step auxiliary file present", False, str(exc))
        x64_control_sim_step_aux_text = ""
    checker.check(
        "Coq x64 control simulation step auxiliary declarations",
        all(
            marker in x64_control_sim_step_aux_text
            for marker in (
                "Lemma lget_lset_neq",
                "Definition r15_after",
                "Lemma r15_step_shape",
                "Definition r3_after",
                "Lemma r3_step_shape",
                "Lemma special_cells_step_shape",
            )
        ),
    )
    try:
        x64_bit32_audit_text = COQ_X64_BIT32_AUDIT.read_text()
    except OSError as exc:
        checker.check("Coq x64 32-bit audit file present", False, str(exc))
        x64_bit32_audit_text = ""
    checker.check(
        "Coq x64 32-bit audit declarations",
        "Definition X64Window32" in x64_bit32_audit_text,
    )
    checker.check(
        "Coq x64 32-bit audit window lemmas",
        "Lemma x64_window32_ready" in x64_bit32_audit_text
        and "Lemma x64_window32_triple" in x64_bit32_audit_text,
    )
    try:
        x64_bit32_bridge_text = COQ_X64_BIT32_BRIDGE.read_text()
    except OSError as exc:
        checker.check("Coq x64 32-bit bridge file present", False, str(exc))
        x64_bit32_bridge_text = ""
    checker.check(
        "Coq x64 32-bit bridge declarations",
        "Theorem lic_x64_window_halting_window32_iff"
        in x64_bit32_bridge_text
        and "Theorem nan0s_unified_image_x64_reference_window32_iffN"
        in x64_bit32_bridge_text,
    )
    try:
        x64_control_step_fields_text = COQ_X64_CONTROL_STEP_FIELDS.read_text()
    except OSError as exc:
        checker.check("Coq x64 control step-fields file present", False, str(exc))
        x64_control_step_fields_text = ""
    checker.check(
        "Coq x64 control step-fields declarations",
        "Lemma ctrl_step_state_fields" in x64_control_step_fields_text,
    )
    try:
        x64_control_step_text = COQ_X64_CONTROL_STEP.read_text()
    except OSError as exc:
        checker.check("Coq x64 control step-simulation file present", False, str(exc))
        x64_control_step_text = ""
    checker.check(
        "Coq x64 control step-simulation declarations",
        "Lemma ctrl_inv_next_of_member" in x64_control_step_text
        and "Theorem ctrl_step_sim" in x64_control_step_text,
    )
    try:
        x64_control_run_text = COQ_X64_CONTROL_RUN.read_text()
    except OSError as exc:
        checker.check("Coq x64 control-run induction file present", False, str(exc))
        x64_control_run_text = ""
    checker.check(
        "Coq x64 control-run induction declarations",
        "Lemma x64_embedded_loop_init_ctrl_inv" in x64_control_run_text
        and "Theorem x64_embedded_loop_residuals" in x64_control_run_text,
    )
    try:
        x64_address_residual_text = COQ_X64_ADDRESS_RESIDUAL.read_text()
    except OSError as exc:
        checker.check("Coq x64 address-residual file present", False, str(exc))
        x64_address_residual_text = ""
    checker.check(
        "Coq x64 address-residual declarations",
        "Lemma X64AddrInv_step" in x64_address_residual_text
        and "Theorem x64_run_extra_residual_embedded"
            in x64_address_residual_text,
    )
    try:
        x64_unconditional_text = COQ_X64_UNCONDITIONAL.read_text()
    except OSError as exc:
        checker.check("Coq x64 unconditional checker file present", False, str(exc))
        x64_unconditional_text = ""
    checker.check(
        "Coq x64 unconditional reference universality declarations",
        "Theorem x64_embedded_full_check_unconditional"
            in x64_unconditional_text
        and "Theorem nan0s_unified_image_x64_reference_full_iffN"
            in x64_unconditional_text,
    )
    try:
        x64_reference_binary_text = COQ_X64_REFERENCE_BINARY.read_text()
    except OSError as exc:
        checker.check("Coq x64 binary-to-reference lift file present", False, str(exc))
        x64_reference_binary_text = ""
    checker.check(
        "Coq x64 binary-to-reference lift declarations",
        all(
            marker in x64_reference_binary_text
            for marker in (
                "Theorem X64ReferenceHaltedRunN_of_binary_halt",
                "Theorem X64ReferenceHaltedRunN_iff_binary_halt",
                "Theorem nan0s_unified_image_x64_binary_halt_full_iffN",
                "Definition refbin_p1f_r2",
            )
        ),
    )
    try:
        x64_head_window_text = COQ_X64_HEAD_WINDOW.read_text()
    except OSError as exc:
        checker.check("Coq x64 head-window universality file present", False, str(exc))
        x64_head_window_text = ""
    checker.check(
        "Coq x64 head-window universality declarations",
        all(
            marker in x64_head_window_text
            for marker in (
                "Definition lic_x64_head_window_halting",
                "Definition X64HeadReferenceHaltedRunN",
                "Lemma lic_x64_window_to_head_window",
                "Theorem nan0s_unified_image_x64_head_window_reference_iffN",
            )
        ),
    )
    try:
        x64_binary_direct_text = COQ_X64_BINARY_DIRECT.read_text()
    except OSError as exc:
        checker.check("Coq x64 direct binary-witness file present", False, str(exc))
        x64_binary_direct_text = ""
    checker.check(
        "Coq x64 direct binary-witness declarations",
        all(
            marker in x64_binary_direct_text
            for marker in (
                "Theorem x64_binary_halt_of_native_head_bounds",
                "Theorem x64_reference_halted_of_native_head_bounds",
            )
        ),
    )
    try:
        x64_family_direct_text = COQ_X64_FAMILY_DIRECT.read_text()
    except OSError as exc:
        checker.check("Coq x64 direct family-wrapper file present", False, str(exc))
        x64_family_direct_text = ""
    checker.check(
        "Coq x64 direct family-wrapper declarations",
        all(
            marker in x64_family_direct_text
            for marker in (
                "Theorem p1f_R_x64_binary_halt_direct",
                "Theorem p1r_R_x64_binary_halt_direct",
                "Theorem pwr_R_x64_binary_halt_direct",
                "Theorem pwl_x64_binary_halt_direct",
                "Theorem p1f_R_x64_reference_halted_direct",
                "Theorem p1f_r2_x64_reference_halted_direct",
            )
        ),
    )
    try:
        x64_clock_window_text = COQ_X64_CLOCK_WINDOW.read_text()
    except OSError as exc:
        checker.check("Coq x64 clock-window universality file present", False, str(exc))
        x64_clock_window_text = ""
    checker.check(
        "Coq x64 clock-window universality declarations",
        all(
            marker in x64_clock_window_text
            for marker in (
                "Definition lic_x64_clock_window_halting",
                "Definition X64ClockReferenceHaltedRunN",
                "Lemma lic_x64_clock_window_halting_not_halted",
                "Lemma X64ClockReferenceHaltedRunN_not_halted",
                "Lemma x64_clock_window_Kw_lt",
                "Lemma lic_x64_head_window_to_clock_window",
                "Lemma X64ClockReferenceHaltedRunN_to_source_halt",
                "Theorem nan0s_unified_image_x64_clock_window_reference_iffN",
            )
        ),
    )
    try:
        x64_always_right_clock_text = COQ_X64_ALWAYS_RIGHT_CLOCK.read_text()
    except OSError as exc:
        checker.check("Coq x64 always-right clock file present", False, str(exc))
        x64_always_right_clock_text = ""
    checker.check(
        "Coq x64 always-right clock declarations",
        all(
            marker in x64_always_right_clock_text
            for marker in (
                "Theorem always_right_x64_reference_certificate",
                "Lemma always_right_clock_window_halting",
                "Theorem always_right_x64_clock_reference_halted",
            )
        ),
    )
    try:
        x64_clock_family_text = COQ_X64_CLOCK_FAMILY.read_text()
    except OSError as exc:
        checker.check("Coq x64 clock family file present", False, str(exc))
        x64_clock_family_text = ""
    checker.check(
        "Coq x64 clock family declarations",
        all(
            marker in x64_clock_family_text
            for marker in (
                "Theorem p1f_R_x64_clock_reference_halted_direct",
                "Theorem p1r_R_x64_clock_reference_halted_direct",
                "Theorem pwl_x64_clock_reference_halted_direct",
                "Theorem p1f_r2_x64_clock_reference_halted_direct",
            )
        ),
    )
    try:
        x64_source_clock_text = COQ_X64_SOURCE_CLOCK.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-clock file present", False, str(exc))
        x64_source_clock_text = ""
    checker.check(
        "Coq x64 source-clock declarations",
        all(
            marker in x64_source_clock_text
            for marker in (
                "Definition lic_source_forward_clock",
                "Definition lic_source_clock_window",
                "Theorem lic_x64_clock_window_of_source_clock_window",
                "Theorem nan0s_unified_image_x64_source_clock_reference",
                "Theorem nan0s_unified_image_x64_source_clock_window_complete",
                "Corollary nan0s_unified_image_x64_source_clock_window_bounded",
                "Theorem p1f_source_x64_clock_reference",
            )
        ),
    )
    try:
        x64_source_clock_family_text = COQ_X64_SOURCE_CLOCK_FAMILY.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-clock family file present", False, str(exc))
        x64_source_clock_family_text = ""
    checker.check(
        "Coq x64 source-clock family declarations",
        all(
            marker in x64_source_clock_family_text
            for marker in (
                "Lemma p1f_R_source_forward_clock_eq",
                "Lemma p1f_R_source_clock_bound",
                "Theorem p1f_R_source_x64_clock_reference",
                "Theorem p1f_R_source_x64_clock_reference_halt_iff",
            )
        ),
    )
    try:
        x64_source_clock_left_text = COQ_X64_SOURCE_CLOCK_LEFT.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-clock left file present", False, str(exc))
        x64_source_clock_left_text = ""
    checker.check(
        "Coq x64 source-clock left declarations",
        all(
            marker in x64_source_clock_left_text
            for marker in (
                "Lemma p1l_source_forward_clock_eq",
                "Lemma p1l_source_clock_bound",
                "Theorem p1l_source_x64_clock_reference",
                "Theorem p1l_source_x64_clock_reference_halt_iff",
            )
        ),
    )
    try:
        x64_source_clock_families_text = COQ_X64_SOURCE_CLOCK_FAMILIES.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-clock families file present", False, str(exc))
        x64_source_clock_families_text = ""
    checker.check(
        "Coq x64 source-clock families declarations",
        all(
            marker in x64_source_clock_families_text
            for marker in (
                "Theorem p1r_R_source_x64_clock_reference_bounded",
                "Theorem p1w_R_source_x64_clock_reference_bounded",
                "Theorem p2r_R_source_x64_clock_reference_bounded",
                "Theorem p3r_R_source_x64_clock_reference_bounded",
                "Theorem pwr_R_source_x64_clock_reference_bounded",
                "Theorem pwl_source_x64_clock_reference_bounded",
                "Theorem p1r_R_source_x64_clock_reference_halt_iff_of_bounds",
                "Theorem pwl_source_x64_clock_reference_halt_iff_of_bounds",
            )
        ),
    )
    try:
        x64_source_clock_concrete_text = COQ_X64_SOURCE_CLOCK_CONCRETE.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-clock concrete file present", False, str(exc))
        x64_source_clock_concrete_text = ""
    checker.check(
        "Coq x64 source-clock concrete declarations",
        all(
            marker in x64_source_clock_concrete_text
            for marker in (
                "Lemma source_clock_physical_of_lt20",
                "Theorem p1r_fam0_source_x64_clock_reference",
                "Theorem p1r_r2_source_x64_clock_reference",
                "Theorem p1w_r1_source_x64_clock_reference",
                "Theorem p2r_r1_source_x64_clock_reference",
                "Theorem p3r_r0_source_x64_clock_reference",
                "Theorem pwr2r0_source_x64_clock_reference",
                "Theorem pwl3_source_x64_clock_reference",
            )
        ),
    )
    try:
        x64_source_clock_concrete_iff_text = COQ_X64_SOURCE_CLOCK_CONCRETE_IFF.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-clock concrete-iff file present", False, str(exc))
        x64_source_clock_concrete_iff_text = ""
    checker.check(
        "Coq x64 source-clock concrete-iff declarations",
        all(
            marker in x64_source_clock_concrete_iff_text
            for marker in (
                "Theorem p1r_fam0_source_x64_clock_reference_iff",
                "Theorem p1r_r2_source_x64_clock_reference_iff",
                "Theorem p1w_r1_source_x64_clock_reference_iff",
                "Theorem p2r_r1_source_x64_clock_reference_iff",
                "Theorem p3r_r0_source_x64_clock_reference_iff",
                "Theorem pwr2r0_source_x64_clock_reference_iff",
                "Theorem pwl3_source_x64_clock_reference_iff",
            )
        ),
    )
    try:
        x64_source_clock_base_text = COQ_X64_SOURCE_CLOCK_BASE.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-clock base file present", False, str(exc))
        x64_source_clock_base_text = ""
    checker.check(
        "Coq x64 source-clock base declarations",
        all(
            marker in x64_source_clock_base_text
            for marker in (
                "Theorem p1_source_x64_clock_reference",
                "Theorem p1rf_source_x64_clock_reference",
                "Theorem p2_source_x64_clock_reference",
                "Theorem p2s_source_x64_clock_reference",
                "Theorem p2r_source_x64_clock_reference",
                "Theorem p3r_source_x64_clock_reference",
                "Theorem p2s_source_x64_clock_reference_iff",
            )
        ),
    )
    try:
        x64_always_right_clock_iff_text = COQ_X64_ALWAYS_RIGHT_CLOCK_IFF.read_text()
    except OSError as exc:
        checker.check("Coq x64 always-right clock-iff file present", False, str(exc))
        x64_always_right_clock_iff_text = ""
    checker.check(
        "Coq x64 always-right clock-iff declarations",
        "Theorem always_right_source_x64_clock_reference_iff"
        in x64_always_right_clock_iff_text,
    )
    try:
        x64_source_bounded_text = COQ_X64_SOURCE_BOUNDED.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-bounded file present", False, str(exc))
        x64_source_bounded_text = ""
    checker.check(
        "Coq x64 source-bounded declarations",
        all(
            marker in x64_source_bounded_text
            for marker in (
                "Definition lic_source_bounded_halting",
                "Lemma lic_source_bounded_halting_clock_window",
                "Theorem nan0s_unified_image_x64_source_bounded_halting_to_reference",
                "Theorem nan0s_unified_image_x64_source_bounded_halting_iff_of_witness",
                "Lemma lic_source_bounded_halting_of_halt_step",
                "Theorem nan0s_unified_image_x64_source_halt_step_to_reference",
                "Theorem nan0s_unified_image_x64_source_halt_step_iff",
                "Theorem nan0s_unified_image_x64_source_universality_under_budget",
                "Lemma lic_source_bounded_halting_mono",
                "Theorem nan0s_unified_image_x64_source_bounded_halting_iff_of_witness_mono",
                "Lemma tape_lo_2pow20_source_budget",
                "Theorem nan0s_unified_image_x64_source_halting_within_2pow20",
            )
        ),
    )
    try:
        x64_counter_necessity_text = COQ_X64_COUNTER_NECESSITY.read_text()
    except OSError as exc:
        checker.check("Coq x64 counter-necessity file present", False, str(exc))
        x64_counter_necessity_text = ""
    checker.check(
        "Coq x64 counter-necessity declarations",
        all(
            marker in x64_counter_necessity_text
            for marker in (
                "Lemma LPReadyN_lp_loop_initN_counter_lt32",
                "Theorem LPReadyN_x64_embedded_loop_init_Sm_lt32",
                "Theorem LPReadyN_lp_loop_initN_counter_iff",
                "Theorem LPReadyN_x64_embedded_loop_init_Sm_iff",
            )
        ),
    )
    try:
        x64_clock_bounded_reflection_text = COQ_X64_CLOCK_BOUNDED_REFLECTION.read_text()
    except OSError as exc:
        checker.check("Coq x64 bounded-reflection file present", False, str(exc))
        x64_clock_bounded_reflection_text = ""
    checker.check(
        "Coq x64 bounded-reflection declarations",
        "Theorem X64ClockReferenceHaltedRunN_to_source_halt_bounded"
        in x64_clock_bounded_reflection_text,
    )
    try:
        x64_source_clock_aliases_text = COQ_X64_SOURCE_CLOCK_ALIASES.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-clock aliases file present", False, str(exc))
        x64_source_clock_aliases_text = ""
    checker.check(
        "Coq x64 source-clock aliases declarations",
        all(
            marker in x64_source_clock_aliases_text
            for marker in (
                "Theorem p1f_start_source_x64_clock_reference_iff",
                "Theorem p1r_start_source_x64_clock_reference_iff",
                "Theorem p1w_start_source_x64_clock_reference_iff",
                "Theorem p1r3_start_source_x64_clock_reference_iff",
            )
        ),
    )
    try:
        x64_source_bounded_p1f_text = COQ_X64_SOURCE_BOUNDED_P1F.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-bounded p1f file present", False, str(exc))
        x64_source_bounded_p1f_text = ""
    checker.check(
        "Coq x64 source-bounded p1f declarations",
        all(
            marker in x64_source_bounded_p1f_text
            for marker in (
                "Lemma lic_source_bounded_halting_of_clock_window",
                "Lemma p1f_R_source_bounded_2pow20",
                "Theorem p1f_R_source_x64_clock_reference_iff_2pow20",
            )
        ),
    )
    try:
        x64_source_bounded_concrete_text = COQ_X64_SOURCE_BOUNDED_CONCRETE.read_text()
    except OSError as exc:
        checker.check("Coq x64 source-bounded concrete file present", False, str(exc))
        x64_source_bounded_concrete_text = ""
    checker.check(
        "Coq x64 source-bounded concrete declarations",
        all(
            marker in x64_source_bounded_concrete_text
            for marker in (
                "Lemma pow20_source_horizon_ge512",
                "Lemma p1_source_bounded_2pow20",
                "Lemma p1rf_source_bounded_2pow20",
                "Lemma p2_source_bounded_2pow20",
                "Lemma p2s_source_bounded_2pow20",
                "Lemma p2r_source_bounded_2pow20",
                "Lemma p3r_source_bounded_2pow20",
                "Lemma p1l_source_bounded_2pow20",
                "Lemma p1r3_source_bounded_2pow20",
            )
        ),
    )
    try:
        x86_source_clock_text = COQ_X86_SOURCE_CLOCK.read_text()
    except OSError as exc:
        checker.check("Coq x86 source-clock file present", False, str(exc))
        x86_source_clock_text = ""
    checker.check(
        "Coq x86 source-clock declarations",
        all(
            marker in x86_source_clock_text
            for marker in (
                "Definition X86ClockReferenceHaltedRunN",
                "Theorem X86ClockReferenceHaltedRunN_to_source_halt",
                "Theorem X86ClockReferenceHaltedRunN_of_source_clock_window",
                "Theorem nan0s_unified_image_x86_source_clock_reference",
                "Theorem nan0s_unified_image_x86_source_bounded_reference",
                "Theorem nan0s_unified_image_x86_source_bounded_reference_iff",
                "Theorem nan0s_unified_image_x86_source_halt_step_to_reference",
                "Theorem nan0s_unified_image_x86_source_halt_step_iff",
                "Theorem nan0s_unified_image_x86_source_universality_under_budget",
                "Theorem nan0s_unified_image_x86_source_bounded_reference_iff_mono",
            )
        ),
    )
    try:
        x86_source_clock_concrete_text = COQ_X86_SOURCE_CLOCK_CONCRETE.read_text()
    except OSError as exc:
        checker.check("Coq x86 source-clock concrete file present", False, str(exc))
        x86_source_clock_concrete_text = ""
    checker.check(
        "Coq x86 source-clock concrete declarations",
        all(
            marker in x86_source_clock_concrete_text
            for marker in (
                "Lemma x86_clock_reference_of_bounded_2pow20",
                "Theorem p1_x86_clock_reference_iff",
                "Theorem p1l_x86_clock_reference_iff",
                "Theorem p1f_R_x86_clock_reference_row_iff",
                "p1r_R_x86_clock_reference_bounded",
                "p1r_R_x86_clock_reference_bounded_iff",
                "p1w_R_x86_clock_reference_bounded",
                "p1w_R_x86_clock_reference_bounded_iff",
                "p2r_R_x86_clock_reference_bounded",
                "p2r_R_x86_clock_reference_bounded_iff",
                "p3r_R_x86_clock_reference_bounded",
                "p3r_R_x86_clock_reference_bounded_iff",
                "pwr_R_x86_clock_reference_bounded",
                "pwr_R_x86_clock_reference_bounded_iff",
                "pwl_x86_clock_reference_bounded",
                "pwl_x86_clock_reference_bounded_iff",
                "p1f_R_x86_clock_reference_bounded",
                "p1f_R_x86_clock_reference_bounded_iff",
            )
        ),
    )
    try:
        a64_asm_text = COQ_A64_ASM.read_text()
    except OSError as exc:
        checker.check("Coq A64 encoding file present", False, str(exc))
        a64_asm_text = ""
    checker.check(
        "Coq A64 encoding declarations",
        all(
            marker in a64_asm_text
            for marker in (
                "Definition a64_le32",
                "Inductive A64Instr",
                "Definition a64_encode",
                "Lemma a64_encode_length",
                "Example a64_encode_movz_smoke",
                "Example a64_encode_str_w_smoke",
                "Example a64_encode_subs_w_smoke",
                "Example a64_encode_b_cond_smoke",
                "Example a64_encode_mov_x_reg_smoke",
                "Example a64_encode_add_x_lsl12_smoke",
                "Example a64_encode_adr_smoke",
                "Example a64_encode_ldrb_post_smoke",
                "Example a64_encode_and_reg_smoke",
                "Example a64_encode_orr_reg_smoke",
                "Example a64_encode_add_reg_smoke",
                "Example a64_encode_mul_x_reg_smoke",
                "Example a64_encode_neg_w_reg_smoke",
                "Example a64_encode_ldr_w_idx_smoke",
                "Example a64_encode_str_w_idx_smoke",
                "Example a64_encode_ldr_x_idx_smoke",
                "Example a64_encode_str_x_idx_smoke",
                "Example a64_encode_ubfx_w_smoke",
                "Example a64_encode_ubfx_x_smoke",
                "Example a64_encode_ubfx_lsb_smoke",
                "Example a64_encode_lsr_reg_smoke",
                "Example a64_encode_asr_reg_smoke",
                "Example a64_encode_lsl_x_reg_smoke",
                "Example a64_encode_rev16_w_smoke",
                "Example a64_encode_rev_x_smoke",
                "Example a64_encode_madd_w_smoke",
                "Example a64_encode_msub_w_smoke",
                "Example a64_encode_udiv_x_smoke",
                "Example a64_encode_udiv_w_smoke",
                "Example a64_encode_sbfx_w_smoke",
                "Example a64_encode_sbfx_x_smoke",
                "Example a64_encode_sbfx_lsb_smoke",
                "Example a64_encode_lsl_imm_w_smoke",
                "Example a64_encode_lsr_imm_w_smoke",
                "Example a64_encode_lsr_imm_x_smoke",
                "Example a64_encode_asr_imm_x_smoke",
                "Example a64_encode_lsl_imm_x_48_smoke",
                "Example a64_encode_add_shift_x_smoke",
                "Example a64_encode_add_shift_w_smoke",
                "Example a64_encode_sub_shift_w_smoke",
                "Example a64_encode_sxtb_w_smoke",
                "Example a64_encode_sxtb_x_smoke",
                "Example a64_encode_sxth_w_smoke",
                "Example a64_encode_sxth_x_smoke",
                "Example a64_encode_sxtw_x_smoke",
                "Example a64_encode_uxtb_w_smoke",
                "Example a64_encode_uxth_w_smoke",
                "Example a64_encode_cinc_w_smoke",
                "Example a64_encode_cinv_w_smoke",
                "Example a64_encode_cneg_x_smoke",
                "Example a64_encode_adc_w_smoke",
                "Example a64_encode_adcs_x_smoke",
                "Example a64_encode_sbc_w_smoke",
                "Example a64_encode_sbcs_x_smoke",
                "Example a64_encode_cmn_reg_smoke",
                "Example a64_encode_cmn_shift_smoke",
                "Example a64_encode_negs_w_smoke",
                "Example a64_encode_csetm_eq_smoke",
                "Example a64_encode_tst_reg_smoke",
                "Example a64_encode_tst_shift_smoke",
                "Example a64_encode_csinv_w_smoke",
                "Example a64_encode_csneg_x_smoke",
                "Example a64_encode_cset_eq_smoke",
                "Example a64_encode_csel_w_smoke",
                "Example a64_encode_strb_w_post_smoke",
                "Example a64_encode_ldrh_w_post_smoke",
                "Example a64_encode_strh_w_post_smoke",
                "Example a64_encode_bl_smoke",
                "Example a64_encode_blr_smoke",
                "Example a64_encode_b_neg_smoke",
                "Example a64_encode_movn_w_zero_smoke",
                "Example a64_encode_movn_x_smoke",
                "Example a64_encode_movn_w_hw1_smoke",
                "Example a64_encode_movn_x_hw3_smoke",
                "Example a64_encode_adrp_pos_smoke",
                "Example a64_encode_adrp_neg_smoke",
                "Example a64_encode_stnp_x_smoke",
                "Example a64_encode_ldnp_x_smoke",
                "Example a64_encode_stnp_w_neg_smoke",
                "Example a64_encode_ldnp_w_neg_smoke",
                "Example a64_encode_ldpsw_x_smoke",
                "Example a64_encode_stp_x_pre_smoke",
                "Example a64_encode_ldp_x_pre_smoke",
                "Example a64_encode_stp_w_pre_neg_smoke",
                "Example a64_encode_ldp_w_pre_smoke",
                "Example a64_encode_stp_x_post_smoke",
                "Example a64_encode_ldp_x_post_smoke",
                "Example a64_encode_stp_w_post_neg_smoke",
                "Example a64_encode_ldp_w_post_smoke",
                "Example a64_encode_stp_x_smoke",
                "Example a64_encode_ldp_x_smoke",
                "Example a64_encode_stp_w_neg_smoke",
                "Example a64_encode_ldp_w_smoke",
                "Example a64_encode_ldurb_w_smoke",
                "Example a64_encode_sturb_w_smoke",
                "Example a64_encode_ldurh_w_smoke",
                "Example a64_encode_sturh_w_smoke",
                "Example a64_encode_ldur_w_smoke",
                "Example a64_encode_stur_w_neg_smoke",
                "Example a64_encode_ldur_x_smoke",
                "Example a64_encode_stur_x_smoke",
                "Example a64_encode_ldrb_w_pre_smoke",
                "Example a64_encode_strb_w_pre_smoke",
                "Example a64_encode_ldrh_w_pre_smoke",
                "Example a64_encode_strh_w_pre_smoke",
                "Example a64_encode_ldr_w_pre_smoke",
                "Example a64_encode_str_w_pre_neg_smoke",
                "Example a64_encode_ldr_x_pre_smoke",
                "Example a64_encode_str_x_pre_smoke",
                "Example a64_encode_ldrsb_w_idx_smoke",
                "Example a64_encode_ldrsb_x_idx_smoke",
                "Example a64_encode_ldrsh_w_idx_smoke",
                "Example a64_encode_ldrsh_x_idx_smoke",
                "Example a64_encode_ldrsw_x_idx_smoke",
                "Example a64_encode_ldrsb_w_smoke",
                "Example a64_encode_ldrsb_x_smoke",
                "Example a64_encode_ldrsh_w_smoke",
                "Example a64_encode_ldrsh_x_smoke",
                "Example a64_encode_ldrsw_x_smoke",
                "Example a64_encode_adds_shift_x_smoke",
                "Example a64_encode_subs_shift_w_smoke",
                "Example a64_encode_cmp_shift_w_smoke",
                "Example a64_encode_ldrb_w_idx_smoke",
                "Example a64_encode_strb_w_idx_smoke",
                "Example a64_encode_ror_w_smoke",
                "Example a64_encode_ror_x_smoke",
                "Example a64_encode_mrs_cntfrq_smoke",
                "Example a64_encode_mrs_cntvct_smoke",
                "Example a64_encode_sdiv_w_smoke",
                "Example a64_encode_sdiv_x_smoke",
                "Example a64_encode_wfi_smoke",
                "Example a64_encode_orr_shift_x_smoke",
                "Example a64_encode_bic_w_smoke",
                "Example a64_encode_mvn_w_smoke",
                "Example a64_encode_orr_shift_w_smoke",
                "Example a64_encode_ldr_x_post_smoke",
                "Example a64_encode_str_x_post_smoke",
                "Example a64_encode_ldr_w_post_smoke",
                "Example a64_encode_str_w_post_neg_smoke",
                "Example a64_encode_ldrb_w_smoke",
                "Example a64_encode_strb_w_smoke",
                "Example a64_encode_strh_w_smoke",
                "Example a64_encode_ldrh_w_idx_smoke",
                "Example a64_encode_strh_w_idx_smoke",
                "Example a64_encode_adds_w_reg_smoke",
                "Example a64_encode_subs_w_reg_smoke",
                "Example a64_encode_cmp_w_reg_smoke",
                "Example a64_encode_subs_x_smoke",
            )
        ),
    )
    try:
        a64_exec_text = COQ_A64_EXEC.read_text()
    except OSError as exc:
        checker.check("Coq A64 execution file present", False, str(exc))
        a64_exec_text = ""
    checker.check(
        "Coq A64 execution declarations",
        all(
            marker in a64_exec_text
            for marker in (
                "Record A64State",
                "Definition a64_offset_addr_x",
                "Definition a64_read_zr",
                "Definition a64_store_byte",
                "Lemma a64_store_byte_mem_eq",
                "Lemma a64_read_zr_31",
                "Definition a64_set_counters",
                "Definition a64_set_nzcv",
                "Definition a64_bit_bool",
                "Definition a64_sign_bit",
                "Definition a64_overflow_add",
                "Definition a64_overflow_sub",
                "Definition a64_set_halted",
                "Definition a64_append_out",
                "Definition a64_exec",
                "Lemma a64_set_reg_same",
                "Lemma a64_exec_wfi_halted",
                "Lemma a64_exec_mrs_cntfrq_reg",
                "Lemma a64_exec_mrs_cntvct_reg",
                "Lemma a64_exec_movn_w_reg",
                "Lemma a64_exec_movn_x_reg",
                "Lemma a64_exec_adrp_reg",
                "Lemma a64_exec_movz_w_reg",
                "Lemma a64_exec_add_w_reg",
                "Definition a64_rel_target19",
                "Definition a64_adr_target",
                "Definition a64_add_signed7_scaled",
                "Definition a64_adrp_target",
                "Definition a64_add_signed9",
                "Definition a64_offset_addr_byte",
                "Definition a64_offset_addr_half",
                "Definition a64_idx_addr_scaled",
                "Definition a64_idx_addr",
                "Definition a64_width_mask",
                "Definition a64_logic_eval",
                "Definition a64_add_shift_val",
                "Definition a64_csinv_val",
                "Definition a64_csneg_val",
                "Definition a64_csel_val",
                "Definition a64_logic_shift_val",
                "Definition a64_shift_amount",
                "Definition a64_ror_val",
                "Definition a64_shift_val",
                "Definition a64_rev16_w_val",
                "Definition a64_rev_x_val",
                "Definition a64_sext_to",
                "Definition a64_sdiv_val",
                "Definition a64_ubfx_val",
                "Definition a64_sbfx_val",
                "Definition a64_madd_val",
                "Definition a64_msub_val",
                "Definition a64_udiv_val",
                "Definition a64_cond_holds",
                "Lemma a64_exec_ldr_w_reg",
                "Lemma a64_exec_str_w_mem",
                "Lemma a64_exec_ldr_w_idx_reg",
                "Lemma a64_exec_str_w_idx_mem",
                "Lemma a64_exec_ldr_x_idx_reg",
                "Lemma a64_exec_str_x_idx_mem",
                "Lemma a64_exec_ldr_w_post_rn",
                "Lemma a64_exec_str_w_post_rn",
                "Lemma a64_exec_ldr_x_post_rn",
                "Lemma a64_exec_str_x_post_rn",
                "Lemma a64_exec_ldrb_w_reg",
                "Lemma a64_exec_strb_w_mem",
                "Lemma a64_exec_ldrh_w_reg",
                "Lemma a64_exec_strh_w_mem",
                "Lemma a64_exec_ldurb_w_reg",
                "Lemma a64_exec_sturb_w_mem",
                "Lemma a64_exec_ldurh_w_reg",
                "Lemma a64_exec_sturh_w_mem",
                "Lemma a64_exec_ldur_w_reg",
                "Lemma a64_exec_stur_w_mem",
                "Lemma a64_exec_ldur_x_reg",
                "Lemma a64_exec_stur_x_mem",
                "Lemma a64_exec_ldrb_w_pre_rn",
                "Lemma a64_exec_strb_w_pre_rn",
                "Lemma a64_exec_ldrh_w_pre_rn",
                "Lemma a64_exec_strh_w_pre_rn",
                "Lemma a64_exec_ldr_w_pre_rn",
                "Lemma a64_exec_str_w_pre_rn",
                "Lemma a64_exec_ldr_x_pre_rn",
                "Lemma a64_exec_str_x_pre_rn",
                "Lemma a64_exec_strb_w_post_rn",
                "Lemma a64_exec_ldrh_w_post_rn",
                "Lemma a64_exec_strh_w_post_rn",
                "Lemma a64_exec_ldrsb_w_idx_reg",
                "Lemma a64_exec_ldrsb_x_idx_reg",
                "Lemma a64_exec_ldrsh_w_idx_reg",
                "Lemma a64_exec_ldrsh_x_idx_reg",
                "Lemma a64_exec_ldrsw_x_idx_reg",
                "Lemma a64_exec_ldrsb_w_reg",
                "Lemma a64_exec_ldrsb_x_reg",
                "Lemma a64_exec_ldrsh_w_reg",
                "Lemma a64_exec_ldrsh_x_reg",
                "Lemma a64_exec_ldrsw_x_reg",
                "Lemma a64_exec_ldrh_w_idx_reg",
                "Lemma a64_exec_ldrb_w_idx_reg",
                "Lemma a64_exec_strb_w_idx_mem",
                "Lemma a64_exec_strh_w_idx_mem",
                "Lemma a64_exec_add_shift_reg",
                "Lemma a64_exec_csinv_reg",
                "Lemma a64_exec_csneg_reg",
                "Lemma a64_exec_csel_reg",
                "Lemma a64_exec_logic_shift_reg",
                "Definition a64_signed_value",
                "Definition a64_adc_val",
                "Definition a64_adc_carry",
                "Definition a64_adc_overflow",
                "Lemma a64_exec_adc_reg",
                "Lemma a64_exec_adds_shift_reg",
                "Lemma a64_exec_adds_reg",
                "Lemma a64_exec_ubfx_reg",
                "Lemma a64_exec_sdiv_reg",
                "Lemma a64_exec_sbfx_reg",
                "Lemma a64_exec_madd_reg",
                "Lemma a64_exec_msub_reg",
                "Lemma a64_exec_udiv_reg",
                "Lemma a64_exec_shift_reg",
                "Lemma a64_exec_ror_reg",
                "Lemma a64_exec_shift_imm_reg",
                "Lemma a64_exec_rev16_reg",
                "Lemma a64_exec_rev_reg",
            )
        ),
    )
    try:
        a64_decode_text = COQ_A64_DECODE.read_text()
    except OSError as exc:
        checker.check("Coq A64 decoder file present", False, str(exc))
        a64_decode_text = ""
    checker.check(
        "Coq A64 decoder declarations",
        all(
            marker in a64_decode_text
            for marker in (
                "Definition a64_decode_word",
                "Lemma N_land_mask32_idem",
                "Lemma a64_decode_word_mask32",
                "Lemma a64_decode_encode_cmn_reg",
                "Lemma a64_decode_encode_negs",
                "Lemma a64_decode_encode_tst_reg",
                "Lemma a64_decode_encode_rev16",
                "Lemma a64_decode_encode_rev",
                "Lemma a64_decode_encode_neg_reg",
                "Lemma a64_decode_encode_mov_w_reg",
                "Lemma a64_decode_encode_mov_x_reg",
                "Lemma a64_decode_encode_br",
                "Lemma a64_decode_encode_mrs_cntfrq",
                "Lemma a64_decode_encode_mrs_cntvct",
                "Lemma a64_decode_encode_nop",
                "Lemma a64_decode_encode_wfi",
                "Lemma a64_decode_encode_ret",
                "Example a64_decode_movz_smoke",
                "Example a64_decode_movz_x_smoke",
                "Example a64_decode_str_w_smoke",
                "Example a64_decode_subs_w_smoke",
                "Example a64_decode_strb_w_post_smoke",
                "Example a64_decode_ldrh_w_post_smoke",
                "Example a64_decode_strh_w_post_smoke",
                "Example a64_decode_bl_smoke",
                "Example a64_decode_blr_smoke",
                "Example a64_decode_b_neg_smoke",
                "Example a64_decode_movn_w_zero_smoke",
                "Example a64_decode_movn_x_smoke",
                "Example a64_decode_movn_w_hw1_smoke",
                "Example a64_decode_movn_x_hw3_smoke",
                "Example a64_decode_adrp_pos_smoke",
                "Example a64_decode_adrp_neg_smoke",
                "Example a64_decode_stnp_x_smoke",
                "Example a64_decode_ldnp_x_smoke",
                "Example a64_decode_stnp_w_neg_smoke",
                "Example a64_decode_ldnp_w_neg_smoke",
                "Example a64_decode_ldpsw_x_smoke",
                "Example a64_decode_stp_x_pre_smoke",
                "Example a64_decode_ldp_x_pre_smoke",
                "Example a64_decode_stp_w_pre_neg_smoke",
                "Example a64_decode_ldp_w_pre_smoke",
                "Example a64_decode_stp_x_post_smoke",
                "Example a64_decode_ldp_x_post_smoke",
                "Example a64_decode_stp_w_post_neg_smoke",
                "Example a64_decode_ldp_w_post_smoke",
                "Example a64_decode_stp_x_smoke",
                "Example a64_decode_ldp_x_smoke",
                "Example a64_decode_stp_w_neg_smoke",
                "Example a64_decode_ldp_w_smoke",
                "Example a64_decode_ldurb_w_smoke",
                "Example a64_decode_sturb_w_smoke",
                "Example a64_decode_ldurh_w_smoke",
                "Example a64_decode_sturh_w_smoke",
                "Example a64_decode_ldur_w_smoke",
                "Example a64_decode_stur_w_neg_smoke",
                "Example a64_decode_ldur_x_smoke",
                "Example a64_decode_stur_x_smoke",
                "Example a64_decode_ldrb_w_pre_smoke",
                "Example a64_decode_strb_w_pre_smoke",
                "Example a64_decode_ldrh_w_pre_smoke",
                "Example a64_decode_strh_w_pre_smoke",
                "Example a64_decode_ldr_w_pre_smoke",
                "Example a64_decode_str_w_pre_neg_smoke",
                "Example a64_decode_ldr_x_pre_smoke",
                "Example a64_decode_str_x_pre_smoke",
                "Example a64_decode_ldrsb_w_idx_smoke",
                "Example a64_decode_ldrsb_x_idx_smoke",
                "Example a64_decode_ldrsh_w_idx_smoke",
                "Example a64_decode_ldrsh_x_idx_smoke",
                "Example a64_decode_ldrsw_x_idx_smoke",
                "Example a64_decode_ldrsb_w_smoke",
                "Example a64_decode_ldrsb_x_smoke",
                "Example a64_decode_ldrsh_w_smoke",
                "Example a64_decode_ldrsh_x_smoke",
                "Example a64_decode_ldrsw_x_smoke",
                "Example a64_decode_adds_shift_x_smoke",
                "Example a64_decode_subs_shift_w_smoke",
                "Example a64_decode_cmp_shift_w_smoke",
                "Example a64_decode_ldrb_w_idx_smoke",
                "Example a64_decode_strb_w_idx_smoke",
                "Example a64_decode_ror_w_smoke",
                "Example a64_decode_ror_x_smoke",
                "Example a64_decode_mrs_cntfrq_smoke",
                "Example a64_decode_mrs_cntvct_smoke",
                "Example a64_decode_wfi_smoke",
                "Example a64_decode_sdiv_w_smoke",
                "Example a64_decode_sdiv_x_smoke",
                "Example a64_decode_ret_smoke",
                "Example a64_decode_b_cond_smoke",
                "Example a64_decode_mov_x_reg_smoke",
                "Example a64_decode_add_x_lsl12_smoke",
                "Example a64_decode_adr_smoke",
                "Example a64_decode_ldrb_post_smoke",
                "Example a64_decode_and_reg_smoke",
                "Example a64_decode_orr_reg_smoke",
                "Example a64_decode_add_reg_smoke",
                "Example a64_decode_mul_x_reg_smoke",
                "Example a64_decode_neg_w_reg_smoke",
                "Example a64_decode_ldr_w_idx_smoke",
                "Example a64_decode_str_w_idx_smoke",
                "Example a64_decode_ldr_x_idx_smoke",
                "Example a64_decode_str_x_idx_smoke",
                "Example a64_decode_ubfx_w_smoke",
                "Example a64_decode_ubfx_x_smoke",
                "Example a64_decode_ubfx_lsb_smoke",
                "Example a64_decode_lsr_reg_smoke",
                "Example a64_decode_asr_reg_smoke",
                "Example a64_decode_lsl_x_reg_smoke",
                "Example a64_decode_rev16_w_smoke",
                "Example a64_decode_rev_x_smoke",
                "Example a64_decode_madd_w_smoke",
                "Example a64_decode_msub_w_smoke",
                "Example a64_decode_udiv_x_smoke",
                "Example a64_decode_udiv_w_smoke",
                "Example a64_decode_sbfx_w_smoke",
                "Example a64_decode_sbfx_x_smoke",
                "Example a64_decode_sbfx_lsb_smoke",
                "Example a64_decode_lsl_imm_w_smoke",
                "Example a64_decode_lsr_imm_w_smoke",
                "Example a64_decode_lsr_imm_x_smoke",
                "Example a64_decode_asr_imm_x_smoke",
                "Example a64_decode_lsl_imm_x_48_smoke",
                "Example a64_decode_add_shift_x_smoke",
                "Example a64_decode_add_shift_w_smoke",
                "Example a64_decode_sub_shift_w_smoke",
                "Example a64_decode_sxtb_w_smoke",
                "Example a64_decode_sxtb_x_smoke",
                "Example a64_decode_sxth_w_smoke",
                "Example a64_decode_sxth_x_smoke",
                "Example a64_decode_sxtw_x_smoke",
                "Example a64_decode_uxtb_w_smoke",
                "Example a64_decode_uxth_w_smoke",
                "Example a64_decode_cinc_w_smoke",
                "Example a64_decode_cinv_w_smoke",
                "Example a64_decode_cneg_x_smoke",
                "Example a64_decode_adc_w_smoke",
                "Example a64_decode_adcs_x_smoke",
                "Example a64_decode_sbc_w_smoke",
                "Example a64_decode_sbcs_x_smoke",
                "Example a64_decode_cmn_reg_smoke",
                "Example a64_decode_cmn_shift_smoke",
                "Example a64_decode_negs_w_smoke",
                "Example a64_decode_csetm_eq_smoke",
                "Example a64_decode_tst_reg_smoke",
                "Example a64_decode_tst_shift_smoke",
                "Example a64_decode_csinv_w_smoke",
                "Example a64_decode_csneg_x_smoke",
                "Example a64_decode_cset_eq_smoke",
                "Example a64_decode_csel_w_smoke",
                "Example a64_decode_orr_shift_x_smoke",
                "Example a64_decode_bic_w_smoke",
                "Example a64_decode_mvn_w_smoke",
                "Example a64_decode_orr_shift_w_smoke",
                "Example a64_decode_ldr_x_post_smoke",
                "Example a64_decode_str_x_post_smoke",
                "Example a64_decode_ldr_w_post_smoke",
                "Example a64_decode_str_w_post_neg_smoke",
                "Example a64_decode_ldrb_w_smoke",
                "Example a64_decode_strb_w_smoke",
                "Example a64_decode_strh_w_smoke",
                "Example a64_decode_ldrh_w_idx_smoke",
                "Example a64_decode_strh_w_idx_smoke",
                "Example a64_decode_adds_w_reg_smoke",
                "Example a64_decode_subs_w_reg_smoke",
                "Example a64_decode_cmp_w_reg_smoke",
                "Example a64_decode_subs_x_smoke",
            )
        ),
    )
    try:
        x86_source_clock_iff_text = COQ_X86_SOURCE_CLOCK_IFF.read_text()
    except OSError as exc:
        checker.check("Coq x86 source-clock iff file present", False, str(exc))
        x86_source_clock_iff_text = ""
    checker.check(
        "Coq x86 source-clock iff declarations",
        "Theorem nan0s_unified_image_x86_source_clock_reference_iff"
        in x86_source_clock_iff_text,
    )
    try:
        a64_step_text = COQ_A64_STEP.read_text()
    except OSError as exc:
        checker.check("Coq A64 step-loop file present", False, str(exc))
        a64_step_text = ""
    checker.check(
        "Coq A64 step-loop declarations",
        all(
            marker in a64_step_text
            for marker in (
                "Definition a64_fetch32",
                "Lemma a64_load_bytes4tail_0",
                "Lemma a64_load_bytes4tail_1",
                "Lemma a64_load_bytes4tail_2",
                "Lemma a64_load_bytes4tail_3",
                "Lemma a64_load_bytes8_4",
                "Lemma a64_load_bytes8_5",
                "Lemma a64_load_bytes8_6",
                "Lemma a64_load_bytes8_7",
                "Lemma a64_load_bytes12_8",
                "Lemma a64_load_bytes12_9",
                "Lemma a64_load_bytes12_10",
                "Lemma a64_load_bytes12_11",
                "Lemma a64_byte_le32_append_0",
                "Lemma a64_byte_le32_append_1",
                "Lemma a64_byte_le32_append_2",
                "Lemma a64_byte_le32_append_3",
                "Lemma a64_byte_le32_second_0",
                "Lemma a64_byte_le32_second_1",
                "Lemma a64_byte_le32_second_2",
                "Lemma a64_byte_le32_second_3",
                "Lemma a64_byte_le32_third_0",
                "Lemma a64_byte_le32_third_1",
                "Lemma a64_byte_le32_third_2",
                "Lemma a64_byte_le32_third_3",
                "Lemma a64_fetch32_append_left",
                "Lemma a64_fetch32_append_second",
                "Lemma a64_fetch32_append_third",
                "Lemma a64_step_program2_nop",
                "Lemma a64_step_program2_nop_state",
                "Definition a64_branch_program_mem",
                "Definition a64_branch_program_state",
                "Lemma a64_decode_encode_adr_8",
                "Lemma a64_decode_encode_br0",
                "Lemma a64_step_branch_program_adr",
                "Lemma a64_step_branch_program_br",
                "Lemma a64_step_branch_program_wfi",
                "Lemma a64_run3_branch_program_adr_br_wfi_smoke",
                "Lemma a64_step_program3_nop_second_state",
                "Lemma a64_step_program3_wfi_third_state",
                "Lemma a64_run3_program_nop_nop_wfi_any_state",
                "Lemma a64_step_program2_wfi_second_state",
                "Lemma a64_run2_program_nop_wfi_any_state",
                "Lemma a64_step_program3_nop_second",
                "Lemma a64_step_program3_wfi_third",
                "Lemma a64_run3_program_nop_nop_wfi_smoke",
                "Lemma a64_step_program2_wfi_second",
                "Lemma a64_run2_program_nop_wfi_smoke",
                "Lemma a64_fetch_instr_program2_zero",
                "Lemma a64_fetch_instr_program2_four",
                "Lemma a64_fetch_instr_program3_eight",
                "Lemma a64_load_bytes4_0",
                "Lemma a64_load_bytes4_1",
                "Lemma a64_load_bytes4_2",
                "Lemma a64_load_bytes4_3",
                "Lemma a64_byte_le32_0",
                "Lemma a64_byte_le32_1",
                "Lemma a64_byte_le32_2",
                "Lemma a64_byte_le32_3",
                "Lemma unpack_pack_word_le_32",
                "Lemma a64_fetch32_le32",
                "Lemma a64_fetch_instr_mem_pc0",
                "Lemma a64_fetch_instr_mem_program2_zero",
                "Lemma a64_fetch_instr_mem_program2_four",
                "Lemma a64_fetch_instr_mem_program3_eight",
                "Lemma a64_fetch_instr_encoded",
                "Lemma a64_fetch_instr_encoded_some",
                "Definition a64_fetch_instr",
                "Definition a64_is_control",
                "Definition a64_step",
                "Example a64_fetch_first_smoke",
                "Example a64_step1_smoke",
                "Example a64_step2_smoke",
                "Example a64_run8_pc_smoke",
                "Example a64_run8_regs_smoke",
                "Example a64_run8_mem_smoke",
                "Example a64_step_strb_w_post_smoke",
                "Example a64_step_ldrh_w_post_neg_smoke",
                "Example a64_step_strh_w_post_smoke",
                "Example a64_step_cinc_w_smoke",
                "Example a64_step_cinv_w_smoke",
                "Example a64_step_cneg_x_smoke",
                "Example a64_step_adc_w_carry_smoke",
                "Example a64_step_adcs_x_overflow_smoke",
                "Example a64_step_sbc_w_borrow_smoke",
                "Example a64_step_cmn_reg_smoke",
                "Example a64_step_negs_w_smoke",
                "Example a64_step_csetm_eq_true_smoke",
                "Example a64_step_tst_reg_smoke",
                "Example a64_step_tst_shift_smoke",
                "Example a64_step_sxtb_w_smoke",
                "Example a64_step_sxth_x_smoke",
                "Example a64_step_sxtw_x_smoke",
                "Example a64_step_uxtb_w_smoke",
                "Example a64_step_uxth_w_smoke",
                "Example a64_step_bl_smoke",
                "Example a64_step_blr_smoke",
                "Example a64_step_b_neg_smoke",
                "Example a64_step_movn_w_zero_smoke",
                "Example a64_step_movn_x_smoke",
                "Example a64_step_movn_w_hw1_smoke",
                "Example a64_step_adrp_pos_smoke",
                "Example a64_step_adrp_neg_smoke",
                "Example a64_step_stnp_x_smoke",
                "Example a64_step_ldnp_w_neg_smoke",
                "Example a64_step_ldpsw_x_smoke",
                "Example a64_step_stp_x_pre_smoke",
                "Example a64_step_ldp_x_post_smoke",
                "Example a64_step_stp_w_pre_neg_smoke",
                "Example a64_step_ldp_w_post_smoke",
                "Example a64_step_stp_x_smoke",
                "Example a64_step_ldp_x_smoke",
                "Example a64_step_stp_w_neg_smoke",
                "Example a64_step_ldp_w_smoke",
                "Example a64_step_ldur_x_smoke",
                "Example a64_step_stur_w_neg_smoke",
                "Example a64_step_ldurb_w_smoke",
                "Example a64_step_sturh_w_smoke",
                "Example a64_step_ldr_x_pre_smoke",
                "Example a64_step_str_w_pre_neg_smoke",
                "Example a64_step_ldrb_w_pre_smoke",
                "Example a64_step_strh_w_pre_smoke",
                "Example a64_step_ldrsb_w_idx_smoke",
                "Example a64_step_ldrsb_x_idx_smoke",
                "Example a64_step_ldrsh_w_idx_smoke",
                "Example a64_step_ldrsh_x_idx_smoke",
                "Example a64_step_ldrsw_x_idx_smoke",
                "Example a64_step_ldrsb_w_smoke",
                "Example a64_step_ldrsb_x_smoke",
                "Example a64_step_ldrsh_w_smoke",
                "Example a64_step_ldrsh_x_smoke",
                "Example a64_step_ldrsw_x_smoke",
                "Example a64_step_adds_shift_x_smoke",
                "Example a64_step_subs_shift_w_smoke",
                "Example a64_step_cmp_shift_w_smoke",
                "Example a64_step_ldrb_w_idx_smoke",
                "Example a64_step_strb_w_idx_smoke",
                "Example a64_step_ror_w_smoke",
                "Example a64_step_mrs_cntvct_smoke",
                "Example a64_step_mrs_cntfrq_smoke",
                "Example a64_step_wfi_smoke",
                "Example a64_run_after_halted_smoke",
                "Example a64_step_cmp_neg_nzcv_smoke",
                "Example a64_step_cmp_overflow_nzcv_smoke",
                "Example a64_step_bcond_lt_smoke",
                "Example a64_step_bcond_ge_not_taken_smoke",
                "Example a64_step_sdiv_w_neg_smoke",
                "Example a64_step_sdiv_w_div0_smoke",
                "Example a64_step_sdiv_x_smoke",
                "Example a64_step_sdiv_w_overflow_smoke",
                "Example a64_step_nop_smoke",
                "Example a64_step_ret_smoke",
                "Example a64_step_br_smoke",
                "Example a64_step_bcond_taken_smoke",
                "Example a64_step_cbz_zero_smoke",
                "Example a64_step_mov_x_smoke",
                "Example a64_step_add_lsl12_smoke",
                "Example a64_loop_two_steps_smoke",
                "Example a64_loop_six_steps_smoke",
                "Example a64_draft_adr_smoke",
                "Example a64_draft_first_load_smoke",
                "Example a64_draft_run81_smoke",
                "Example a64_draft_run81_out_smoke",
                "Example a64_step_ldr_w_idx_smoke",
                "Example a64_step_str_w_idx_smoke",
                "Example a64_step_ldr_x_idx_smoke",
                "Example a64_step_str_x_idx_smoke",
                "Example a64_step_ubfx_w_smoke",
                "Example a64_step_ubfx_x_smoke",
                "Example a64_step_ubfx_lsb_smoke",
                "Example a64_step_lsl_reg_smoke",
                "Example a64_step_lsr_reg_smoke",
                "Example a64_step_asr_x_reg_smoke",
                "Example a64_step_rev16_smoke",
                "Example a64_step_rev_x_smoke",
                "Example a64_step_madd_smoke",
                "Example a64_step_msub_smoke",
                "Example a64_step_udiv_w_smoke",
                "Example a64_step_udiv_by_zero_smoke",
                "Example a64_step_sbfx_w_smoke",
                "Example a64_step_sbfx_x_smoke",
                "Example a64_step_sbfx_lsb_smoke",
                "Example a64_step_ldrb_w_smoke",
                "Example a64_step_strb_w_smoke",
                "Example a64_step_ldrh_w_smoke",
                "Example a64_step_strh_w_smoke",
                "Example a64_step_ldrh_w_idx_smoke",
                "Example a64_step_strh_w_idx_smoke",
                "Example a64_step_adds_w_smoke",
                "Example a64_step_subs_w_smoke",
                "Example a64_step_cmp_w_reg_smoke",
                "Example a64_step_lsl_imm_w_smoke",
                "Example a64_step_lsr_imm_w_smoke",
                "Example a64_step_lsr_imm_x_smoke",
                "Example a64_step_asr_imm_x_smoke",
                "Example a64_step_ldr_x_post_smoke",
                "Example a64_step_str_x_post_smoke",
                "Example a64_step_ldr_w_post_smoke",
                "Example a64_step_str_w_post_neg_smoke",
                "Example a64_step_add_shift_x_smoke",
                "Example a64_step_add_shift_w_smoke",
                "Example a64_step_sub_shift_w_smoke",
                "Example a64_step_csinv_false_smoke",
                "Example a64_step_csneg_false_smoke",
                "Example a64_step_cset_eq_true_smoke",
                "Example a64_step_cset_eq_false_smoke",
                "Example a64_step_csel_true_smoke",
                "Example a64_step_csel_false_smoke",
                "Example a64_step_orr_shift_x_smoke",
                "Example a64_step_bic_w_smoke",
                "Example a64_step_mvn_w_smoke",
                "Lemma a64_fetch_encode_nop",
                "Lemma a64_fetch_encode_wfi",
                "Lemma a64_fetch_encode_ret",
                "Lemma a64_step_encode_nop",
                "Lemma a64_step_encode_wfi",
                "Lemma a64_run_one_encode_nop",
                "Lemma a64_run_encode_wfi_after_step",
                "Fixpoint a64_program_bytes",
                "Definition a64_program_mem",
                "Lemma a64_program_bytes_length",
                "Lemma a64_N_of_nat_add0",
                "Lemma a64_N_of_nat_add1",
                "Lemma a64_N_of_nat_add2",
                "Lemma a64_N_of_nat_add3",
                "Lemma a64_byte_prefix_lt",
                "Lemma a64_byte_drop_prefix",
                "Lemma a64_byte_program_nth",
                "Lemma a64_fetch32_program_nth",
                "Lemma a64_fetch_instr_program_nth",
                "Lemma a64_step_program_nth",
                "Lemma a64_step_program_nth_control",
                "Lemma a64_step_program_nth_noncontrol",
                "Definition a64_uart_program",
                "Lemma a64_decode_encode_movz_0900_hw1",
                "Lemma a64_decode_encode_movz_004f",
                "Lemma a64_decode_encode_str_w_0_1_0",
                "Lemma a64_fetch32_set_mem_uart_12",
                "Lemma a64_run4_uart_program_any_state",
                "Lemma a64_sub_w_pred",
                "Definition a64_countdown_program",
                "Lemma a64_decode_countdown_cbz",
                "Lemma a64_decode_countdown_sub",
                "Lemma a64_decode_countdown_branch",
                "Lemma a64_step_countdown_cbz_taken",
                "Lemma a64_step_countdown_cbz_not_taken",
                "Lemma a64_step_countdown_sub",
                "Lemma a64_step_countdown_branch",
                "Lemma a64_step_countdown_wfi",
                "Lemma a64_run_countdown_program",
                "Lemma a64_add_w_succ",
                "Definition a64_sum_program",
                "Lemma a64_decode_sum_cbz",
                "Lemma a64_decode_sum_add",
                "Lemma a64_decode_sum_branch",
                "Lemma a64_step_sum_cbz_taken",
                "Lemma a64_step_sum_cbz_not_taken",
                "Lemma a64_step_sum_add",
                "Lemma a64_step_sum_sub",
                "Lemma a64_step_sum_branch",
                "Lemma a64_step_sum_wfi",
                "Lemma a64_run_sum_program",
                "Definition a64_uart_overwrite_ok",
                "Lemma a64_fetch32_uart_overwrite_far",
                "Definition a64_output_program",
                "Lemma a64_decode_output_str",
                "Lemma a64_fetch32_output_nth",
                "Lemma a64_fetch_instr_output_nth",
                "Lemma a64_step_output_cbz_taken",
                "Lemma a64_step_output_cbz_not_taken",
                "Lemma a64_step_output_str",
                "Lemma a64_step_output_sub",
                "Lemma a64_step_output_branch",
                "Lemma a64_step_output_wfi",
                "Lemma a64_run_output_program",
                "Lemma a64_fetch32_program_uart_overwrite",
                "Lemma a64_fetch_instr_program_uart_nth",
                "Fixpoint a64_counting_output",
                "Definition a64_count_program",
                "Lemma a64_decode_count_cbz",
                "Lemma a64_decode_count_branch",
                "Lemma a64_step_count_cbz_taken",
                "Lemma a64_step_count_cbz_not_taken",
                "Lemma a64_step_count_str",
                "Lemma a64_step_count_add",
                "Lemma a64_step_count_sub",
                "Lemma a64_step_count_branch",
                "Lemma a64_step_count_wfi",
                "Lemma a64_run_count_program",
                "Lemma a64_N_land_mask64_small",
                "Lemma a64_add_signed9_one",
                "Lemma a64_load_bytes_append_nth",
                "Fixpoint a64_blob_output",
                "Definition a64_blob_program",
                "Lemma a64_blob_mem_nth",
                "Lemma a64_decode_blob_ldrb",
                "Lemma a64_step_blob_cbz_taken",
                "Lemma a64_step_blob_cbz_not_taken",
                "Lemma a64_step_blob_ldrb",
                "Lemma a64_step_blob_str",
                "Lemma a64_step_blob_sub",
                "Lemma a64_step_blob_branch",
                "Lemma a64_step_blob_wfi",
                "Lemma a64_run_blob_program",
                "Definition a64_flag_program",
                "Lemma a64_decode_flag_subs",
                "Lemma a64_decode_flag_bne",
                "Lemma a64_step_flag_subs",
                "Lemma a64_step_flag_bne_taken",
                "Lemma a64_step_flag_bne_not_taken",
                "Lemma a64_step_flag_wfi",
                "Lemma a64_run_flag_loop",
                "Lemma a64_blob_demo_output_eq",
                "Lemma a64_blob_demo_run",
                "Definition a64_code_ok",
                "Lemma a64_fetch32_code_ok",
                "Definition a64_fill_program",
                "Lemma a64_fetch_instr_fill_nth",
                "Lemma a64_step_fill_cbz_taken",
                "Lemma a64_step_fill_cbz_not_taken",
                "Lemma a64_step_fill_strb",
                "Lemma a64_step_fill_sub",
                "Lemma a64_step_fill_branch",
                "Lemma a64_step_fill_wfi",
                "Lemma a64_run_fill_program",
                "Lemma a64_fill_demo_run",
                "Definition a64_copy_program",
                "Lemma a64_fetch32_copy_code_ok",
                "Lemma a64_fetch_instr_copy_nth",
                "Lemma a64_step_copy_cbz_taken",
                "Lemma a64_step_copy_cbz_not_taken",
                "Lemma a64_step_copy_ldrb",
                "Lemma a64_step_copy_strb",
                "Lemma a64_step_copy_sub",
                "Lemma a64_step_copy_branch",
                "Lemma a64_step_copy_wfi",
                "Lemma a64_run_copy_program",
                "Example a64_step_ldr_x_imm_smoke",
                "Example a64_step_str_x_imm_smoke",
                "Example a64_step_mvn_w_sp_smoke",
                "Example a64_step_cset_eq_sp_smoke",
                "Example a64_step_strb_uart_smoke",
                "Lemma a64_copy_base_nth",
                "Lemma a64_copy_demo_run",
                "Lemma a64_step_of_fetch",
                "Lemma a64_step_none_of_fetch",
                "Lemma a64_step_encoded_some",
                "Lemma a64_step_encoded_control",
                "Lemma a64_step_encoded_noncontrol",
                "Lemma a64_run_zero",
                "Lemma a64_run_step",
                "Lemma a64_step_comm_run",
                "Lemma a64_run_add",
                "Lemma a64_step_halted",
                "Lemma a64_run_halted",
                "Lemma a64_run_halted_extend",
                "Lemma a64_step_nop_of_fetch",
                "Lemma a64_step_ret_of_fetch",
                "Lemma a64_step_br_of_fetch",
            )
        ),
    )
    try:
        a64_helpers_text = COQ_A64_HELPERS.read_text()
    except OSError as exc:
        checker.check("Coq A64 helper file present", False, str(exc))
        a64_helpers_text = ""
    checker.check(
        "Coq A64 helper declarations",
        all(
            marker in a64_helpers_text
            for marker in (
                "Definition a64_mkhead_program",
                "Definition a64_mkhead_head",
                "Lemma a64_run_mkhead_program",
                "Lemma a64_decode_mkhead_madd",
            )
        ),
    )
    try:
        a64_cls_text = COQ_A64_CLS.read_text()
    except OSError as exc:
        checker.check("Coq A64 cls helper file present", False, str(exc))
        a64_cls_text = ""
    checker.check(
        "Coq A64 cls helper declarations",
        all(
            marker in a64_cls_text
            for marker in (
                "Definition a64_cls_program",
                "Definition a64_cls_expected",
                "Lemma a64_run_cls_program",
                "Lemma a64_decode_cls_bne",
            )
        ),
    )
    try:
        a64_head_class_text = COQ_A64_HEAD_CLASS.read_text()
    except OSError as exc:
        checker.check("Coq A64 head/class helper file present", False, str(exc))
        a64_head_class_text = ""
    checker.check(
        "Coq A64 head/class helper declarations",
        all(
            marker in a64_head_class_text
            for marker in (
                "Lemma N_lt4_cases",
                "Lemma a64_head_class_roundtrip",
                "Lemma a64_class_head_roundtrip",
            )
        ),
    )
    try:
        a64_guest_text = COQ_A64_GUEST.read_text()
    except OSError as exc:
        checker.check("Coq A64 guest-layout file present", False, str(exc))
        a64_guest_text = ""
    checker.check(
        "Coq A64 guest-layout declarations",
        all(
            marker in a64_guest_text
            for marker in (
                "Definition a64_guest_reg_addr",
                "Lemma a64_guest_reg_idx_addr",
                "Lemma a64_guest_ldr_w_idx_reg",
                "Lemma a64_guest_str_w_idx_mem",
                "Definition A64GuestRegsOk",
                "Lemma a64_guest_regs_ok_ldr_w_idx_value",
                "Lemma a64_guest_regs_ok_str_w_idx",
                "Definition a64_guest_cell_addr",
                "Definition A64GuestMemOk",
                "Lemma a64_guest_mem_ok_ldr_x_idx",
                "Lemma a64_guest_cell_addr_of_nat",
                "Lemma a64_guest_cell_addr_inj",
                "Lemma a64_guest_mem_ok_str_x_idx",
                "Definition A64GuestStateOk",
                "Lemma a64_guest_state_ok_ldr_w_guest_reg",
                "Lemma a64_guest_state_ok_ldr_x_cell",
                "Lemma a64_guest_state_ok_str_w_guest_reg",
            )
        ),
    )
    try:
        a64_handlers_text = COQ_A64_HANDLERS.read_text()
    except OSError as exc:
        checker.check("Coq A64 handlers file present", False, str(exc))
        a64_handlers_text = ""
    checker.check(
        "Coq A64 handlers declarations",
        all(
            marker in a64_handlers_text
            for marker in (
                "Definition a64_h_jmp_program",
                "Definition a64_guest_lp_set_pc",
                "Lemma a64_run_h_jmp_program",
                "Definition a64_h_movi_program",
                "Lemma a64_run_h_movi_program",
                "Lemma a64_guest_str_w_idx_fetch32_of_nat",
                "Lemma a64_guest_str_w_idx_fetch_program_nth",
                "Definition a64_h_movhi_program",
                "Lemma a64_run_h_movhi_program",
                "Definition a64_fin_z_program",
                "Lemma a64_run_fin_z_program",
                "Definition a64_fin_zl_program",
                "Lemma a64_run_fin_zl_program",
                "Definition a64_h_shift_program",
                "Lemma a64_run_h_shift_program",
                "Definition a64_h_addsub_program",
                "Lemma a64_run_h_addsub_program",
                "Definition a64_h_cmp_program",
                "Lemma a64_run_h_cmp_program",
                "Definition a64_h_ld_program",
                "Lemma a64_run_h_ld_program",
                "Lemma a64_guest_cell_addr_nat_neq_small",
                "Lemma a64_guest_str_x_idx_fetch32_of_nat",
                "Lemma a64_guest_mem_ok_str_x_idx",
                "Definition a64_h_tick_program",
                "Lemma a64_run_h_tick_program",
                "Definition a64_h_jmpf_program",
                "Lemma a64_run_h_jmpf_program",
                "Definition a64_h_cmps_program",
                "Lemma a64_run_h_cmps_program",
                "Lemma a64_h_st_word",
                "Definition a64_guest_lp_set_mem",
                "Lemma a64_guest_state_ok_str_x_idx_setN",
                "Definition a64_h_st_program",
                "Lemma a64_run_h_st_program",
                "Lemma a64_guest_state_ok_str_w_guest15",
                "Definition a64_h_ret_program",
                "Lemma a64_run_h_ret_program",
                "Definition a64_h_jmpr_program",
                "Lemma a64_run_h_jmpr_program",
                "Definition a64_h_call_program",
                "Lemma a64_run_h_call_program",
                "Definition a64_h_callr_program",
                "Lemma a64_run_h_callr_program",
                "Definition a64_h_addi_program",
                "Lemma a64_run_h_addi_program",
                "Definition a64_h_mul_program",
                "Lemma a64_run_h_mul_program",
                "Definition a64_h_mulhu_program",
                "Lemma a64_run_h_mulhu_program",
                "Definition a64_h_mulh_program",
                "Lemma a64_run_h_mulh_program",
                "Definition a64_h_bswapm_program",
                "Lemma a64_run_h_bswapm_program",
                "Definition a64_h_ldb_program",
                "Lemma a64_run_h_ldb_program",
                "Definition a64_h_divu_program",
                "Lemma a64_run_h_divu_nz",
                "Lemma a64_run_h_divu_z",
                "Definition a64_h_modu_program",
                "Lemma a64_run_h_modu_nz",
                "Lemma a64_run_h_modu_z",
                "Definition a64_h_dispq_program",
                "Lemma a64_run_h_dispq_program",
                "Definition a64_h_stb_result",
                "Definition a64_h_stb_program",
                "Lemma a64_run_h_stb_program",
                "Definition a64_h_putc_program",
                "Lemma a64_run_h_putc_program",
                "Definition a64_h_bool_result",
                "Definition a64_h_bool_program",
                "Lemma a64_run_h_bool_program",
                "Definition a64_h_vpeek_value",
                "Definition a64_h_vpeek_program",
                "Lemma a64_run_h_vpeek_in",
                "Lemma a64_run_h_vpeek_out",
                "Definition a64_h_keyq_program",
                "Lemma a64_run_h_keyq_busy",
                "Lemma a64_run_h_keyq_eq",
                "Lemma a64_run_h_keyq_neq",
                "Definition a64_h_key_program",
                "Lemma a64_run_h_key_eq",
                "Lemma a64_run_h_key_neq",
                "Definition a64_h_vpoke_program",
                "Lemma a64_run_h_vpoke_out",
                "Lemma a64_run_h_vpoke_eq",
                "Definition a64_h_dispset_program",
                "Lemma a64_run_h_dispset_high",
                "Lemma a64_run_h_dispset_not_sentinel",
                "Definition a64_h_bcopy_program",
                "Definition a64_h_bfill_program",
                "Lemma a64_run_h_bcopy_zero",
                "Lemma a64_run_h_bfill_zero",
                "Definition a64_h_stw_program",
                "Lemma a64_run_h_stw_mkhead",
                "Definition a64_h_stw_word",
                "Lemma a64_run_h_stw_to_call1",
                "Lemma a64_run_h_stw_after_call1",
                "Lemma a64_run_h_stw_tail",
                "Lemma a64_run_h_stw_program",
                "Definition a64_h_ldn_program",
                "Lemma a64_run_h_ldn_cls",
                "Lemma a64_run_h_ldn_to_call1",
                "Lemma a64_run_h_ldn_after_call1",
                "Lemma a64_run_h_ldn_post_success",
                "Lemma a64_run_h_ldn_bad_block",
                "Lemma a64_run_h_ldn_post_bad_high",
                "Lemma a64_run_h_ldn_post_bad_low",
                "Lemma a64_run_h_ldn_after_both_calls",
                "Lemma a64_run_h_ldn_success",
                "Lemma a64_run_h_ldn_bad_high",
                "Lemma a64_run_h_ldn_bad_low",
                "Lemma a64_fetch32_program_uart_nth_at",
                "Lemma a64_fetch_instr_program_uart_nth_at",
                "Lemma a64_step_program_uart_nth_noncontrol",
                "Lemma a64_step_program_uart_nth_control",
                "Definition a64_uart_c_program",
                "Lemma a64_run_uart_c_program",
                "Definition a64_esc_br_program",
                "Lemma a64_run_esc_br_to_call1",
                "Lemma a64_run_esc_br_between_calls",
                "Lemma a64_run_esc_br_after_call1",
                "Lemma a64_run_esc_br_second_call",
                "Lemma a64_run_esc_br_final_step",
                "Lemma a64_run_esc_br_program",
                "Lemma a64_run_esc_br_program_16",
                "Definition a64_vga2ansi_program",
                "Lemma a64_run_vga2ansi_program",
                "Definition a64_pdec_program",
                "Definition a64_pdec_tens",
                "Lemma a64_run_pdec_uart_call",
                "Lemma a64_run_pdec_prefix",
                "Lemma a64_run_pdec_suffix",
                "Lemma a64_run_pdec_final_step",
                "Lemma a64_run_pdec_call1_pre",
                "Lemma a64_run_pdec_program_zero",
                "Lemma a64_run_pdec_program_nonzero",
                "Lemma a64_pdec_tens_of_nat",
                "Lemma a64_pdec_ones_of_nat",
                "Lemma a64_pdec_digit_of_nat_small",
                "Definition a64_h_nop_program",
                "Lemma a64_run_h_nop_program",
            )
        ),
    )
    try:
        x86_counter_necessity_text = COQ_X86_COUNTER_NECESSITY.read_text()
    except OSError as exc:
        checker.check("Coq x86 counter-necessity file present", False, str(exc))
        x86_counter_necessity_text = ""
    checker.check(
        "Coq x86 counter-necessity declarations",
        all(
            marker in x86_counter_necessity_text
            for marker in (
                "Lemma x86_repN_lp_loop_initN_counter_lt32",
                "Corollary x86_repN_lp_loop_initN_Sm_lt32",
            )
        ),
    )
    try:
        x86_source_bounded_text = COQ_X86_SOURCE_BOUNDED.read_text()
    except OSError as exc:
        checker.check("Coq x86 source-bounded 2^20 file present", False, str(exc))
        x86_source_bounded_text = ""
    checker.check(
        "Coq x86 source-bounded 2^20 declarations",
        "Theorem nan0s_unified_image_x86_source_halting_within_2pow20"
        in x86_source_bounded_text,
    )
    try:
        x86_relocprogdemo_text = COQ_X86_RELOCPROGDEMO.read_text()
    except OSError as exc:
        checker.check("Coq x86 relocation-program demo file present", False, str(exc))
        x86_relocprogdemo_text = ""
    checker.check(
        "Coq x86 relocation-program demo declarations",
        all(
            marker in x86_relocprogdemo_text
            for marker in (
                "Definition hw_reloc_guest_prog",
                "Definition hw_reloc_bytes",
                "Theorem hw_reloc_agreement",
            )
        ),
    )
    forbidden = []
    for coq_path in sorted((ROOT / "formal/utm").glob("*.v")):
        for lineno, line in enumerate(coq_path.read_text().splitlines(), 1):
            if re.match(r"^\s*(Admitted|Axiom|Parameter)(?:\s|\.|$)", line):
                forbidden.append(f"{coq_path.name}:{lineno}")
    checker.check(
        "No Admitted/Axiom/Parameter declarations in formal/utm Coq files",
        not forbidden,
        f"found {len(forbidden)}: {', '.join(forbidden[:8])}",
    )
    return checker.finish()


if __name__ == "__main__":
    sys.exit(main())
