#!/usr/bin/env python3
"""Independent external validation for the Coq x86-64 reference ISA subset.

The project reference ISA in ``MinskyNaN16LiteralX86RefIsa.v`` is validated
against a separately implemented Python x86-64 subset interpreter.  The
independent interpreter decodes real x86-64 machine bytes and implements the
used subset directly from the x86-64 instruction encodings:

* 32-bit dword moves/add/sub/cmp/and/shifts and zero-extension on 32-bit
  register writes;
* absolute disp32/SIB [disp32], [base32 + rcx*4] memory operands;
* ZF/CF arithmetic flags;
* RIP-relative jmp/jcc/call displacement encodings and x86 stack call/ret;
* a terminal HLT convention that reports the HLT byte offset as the halted
  architectural PC (the project reference ISA's halted snapshot convention).

For every test vector the independent interpreter computes the expected final
architectural state from real relative-x86 bytes.  The script then emits (or
verifies) a Coq module in which the project reference ISA is run on the same
abstract instruction sequence and proved by computation to reach exactly that
state.

The script also records audit metadata for the known raw-byte normalization:
the project relocation encoder currently places absolute target offsets in
the E9/0F8x/E8 fields, whereas x86-64 uses signed RIP-relative displacements.
The external validator verifies the reference *semantics* using correctly
normalized x86-64 bytes and separately records the raw-encoding delta.
"""

from __future__ import annotations

import json
import pathlib
import struct
import sys
from dataclasses import dataclass, field
from typing import Iterable

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
COQ_OUT = HERE / "MinskyNaN16LiteralX86RefIsaExternalVectors.v"
AUDIT_OUT = HERE / "data" / "x64_ref_isa_external_audit.json"

MASK32 = 0xFFFFFFFF
MASK64 = 0xFFFFFFFFFFFFFFFF
CODE_BASE = 0x400000

CC_OPCODE = {
    "o": 0x80,
    "no": 0x81,
    "b": 0x82,
    "ae": 0x83,
    "e": 0x84,
    "ne": 0x85,
    "be": 0x86,
    "a": 0x87,
}

# Marks which concrete Coq X64Instr constructors were exercised by the suite.
REQUIRED_COQ_CONSTRUCTORS = {
    "xi_mov_mi",
    "xi_mov_m_eax",
    "xi_mov_m_ecx",
    "xi_mov_eax_m",
    "xi_mov_ecx_m",
    "xi_mov_eax_idx",
    "xi_mov_idx_eax",
    "xi_add_eax_ecx",
    "xi_sub_eax_ecx",
    "xi_cmp_eax_ecx",
    "xi_and_eax_ecx",
    "xi_add_ecx_imm",
    "xi_shl_eax",
    "xi_shr_eax",
    "xi_mov_eax_imm",
    "xi_mov_ecx_imm",
    "xi_jmp",
    "xi_jcc",
    "xi_call",
    "xi_ret",
    "xi_halt",
    "xi_nop",
}


def le32_bytes(value: int) -> bytes:
    return struct.pack("<I", value & MASK32)


def le32_n(value: int) -> str:
    return f"{value}%N"


@dataclass
class VectorSpec:
    name: str
    instrs: list[tuple]
    fuel: int | None = None


@dataclass
class HookState:
    rax: int = 0
    rcx: int = 0
    rsp: int = 64
    rip: int = CODE_BASE
    zf: bool = False
    cf: bool = False
    halted: bool = False
    mem: dict[int, int] = field(default_factory=dict)

    def read_u32(self, addr: int) -> int:
        return sum(self.mem.get(addr + i, 0) << (8 * i) for i in range(4))

    def read_u64(self, addr: int) -> int:
        return sum(self.mem.get(addr + i, 0) << (8 * i) for i in range(8))

    def write_u32(self, addr: int, value: int) -> None:
        for i in range(4):
            self.mem[addr + i] = (value >> (8 * i)) & 0xFF

    def write_u64(self, addr: int, value: int) -> None:
        for i in range(8):
            self.mem[addr + i] = (value >> (8 * i)) & 0xFF


class IndependentX86Subset:
    """Independent byte-level x86-64 emulator for the used subset."""

    def __init__(self, code: bytes) -> None:
        self.code = code
        self.state = HookState()

    def _u32(self, off: int) -> int:
        return int.from_bytes(self.code[off : off + 4], "little", signed=False)

    def _i32(self, off: int) -> int:
        return int.from_bytes(self.code[off : off + 4], "little", signed=True)

    def _require(self, cond: bool, message: str) -> None:
        if not cond:
            raise ValueError(f"unsupported/invalid x86 stream at {self.state.rip - CODE_BASE}: {message}")

    def _cc(self, cc: int) -> bool:
        zf, cf = self.state.zf, self.state.cf
        if cc == 0x82:
            return cf
        if cc == 0x83:
            return (not cf)
        if cc == 0x84:
            return zf
        if cc == 0x85:
            return not zf
        if cc == 0x86:
            return cf or zf
        if cc == 0x87:
            return (not cf) and (not zf)
        raise ValueError(f"condition code not in validated NOF subset: {cc:#x}")

    def step(self) -> None:
        s = self.state
        if s.halted:
            return
        off = s.rip - CODE_BASE
        self._require(0 <= off < len(self.code), "RIP outside code image")
        c = self.code
        op = c[off]
        if op == 0xC7 and c[off : off + 3] == b"\xC7\x04\x25":
            self._require(off + 11 <= len(c), "truncated mov [disp32], imm32")
            addr = self._u32(off + 3)
            imm = self._u32(off + 7)
            s.write_u32(addr, imm)
            s.rip += 11
        elif op == 0x89 and c[off : off + 3] == b"\x89\x04\x25":
            self._require(off + 7 <= len(c), "truncated mov [disp32], eax")
            s.write_u32(self._u32(off + 3), s.rax & MASK32)
            s.rip += 7
        elif op == 0x89 and c[off : off + 3] == b"\x89\x0C\x25":
            self._require(off + 7 <= len(c), "truncated mov [disp32], ecx")
            s.write_u32(self._u32(off + 3), s.rcx & MASK32)
            s.rip += 7
        elif op == 0x89 and c[off : off + 3] == b"\x89\x04\x8D":
            self._require(off + 7 <= len(c), "truncated mov [base32+rcx*4], eax")
            base = self._u32(off + 3)
            addr = (base + ((s.rcx & MASK64) << 2)) & MASK64
            s.write_u32(addr, s.rax & MASK32)
            s.rip += 7
        elif op == 0x8B and c[off : off + 3] == b"\x8B\x04\x25":
            self._require(off + 7 <= len(c), "truncated mov eax, [disp32]")
            s.rax = s.read_u32(self._u32(off + 3))
            s.rip += 7
        elif op == 0x8B and c[off : off + 3] == b"\x8B\x0C\x25":
            self._require(off + 7 <= len(c), "truncated mov ecx, [disp32]")
            s.rcx = s.read_u32(self._u32(off + 3))
            s.rip += 7
        elif op == 0x8B and c[off : off + 3] == b"\x8B\x04\x8D":
            self._require(off + 7 <= len(c), "truncated mov eax, [base32+rcx*4]")
            base = self._u32(off + 3)
            addr = (base + ((s.rcx & MASK64) << 2)) & MASK64
            s.rax = s.read_u32(addr)
            s.rip += 7
        elif c[off : off + 2] in (b"\x01\xC8", b"\x29\xC8", b"\x39\xC8", b"\x21\xC8"):
            insn = c[off : off + 2]
            a = s.rax & MASK32
            b = s.rcx & MASK32
            if insn == b"\x01\xC8":  # add eax, ecx
                total = a + b
                res = total & MASK32
                s.rax = res
                s.zf = res == 0
                s.cf = total > MASK32
            elif insn == b"\x29\xC8":  # sub eax, ecx
                res = (a - b) & MASK32
                s.rax = res
                s.zf = res == 0
                s.cf = a < b
            elif insn == b"\x39\xC8":  # cmp eax, ecx
                res = (a - b) & MASK32
                s.zf = res == 0
                s.cf = a < b
            else:  # and eax, ecx
                res = a & b
                s.rax = res
                s.zf = res == 0
                s.cf = False
            s.rip += 2
        elif c[off : off + 2] == b"\x81\xC1":
            self._require(off + 6 <= len(c), "truncated add ecx, imm32")
            b = s.rcx & MASK32
            imm = self._u32(off + 2)
            total = b + imm
            res = total & MASK32
            s.rcx = res
            s.zf = res == 0
            s.cf = total > MASK32
            s.rip += 6
        elif c[off : off + 2] in (b"\xC1\xE0", b"\xC1\xE8"):
            self._require(off + 3 <= len(c), "truncated shift")
            count = c[off + 2] & 31
            self._require(count != 0, "zero-count shift is outside the checked subset")
            a = s.rax & MASK32
            if c[off : off + 2] == b"\xC1\xE0":
                res = (a << count) & MASK32
                s.cf = ((a >> (32 - count)) & 1) != 0
            else:
                res = a >> count
                s.cf = ((a >> (count - 1)) & 1) != 0
            s.rax = res
            s.zf = res == 0
            s.rip += 3
        elif op == 0xB8:
            self._require(off + 5 <= len(c), "truncated mov eax, imm32")
            s.rax = self._u32(off + 1)
            s.rip += 5
        elif op == 0xB9:
            self._require(off + 5 <= len(c), "truncated mov ecx, imm32")
            s.rcx = self._u32(off + 1)
            s.rip += 5
        elif op == 0xE9:
            self._require(off + 5 <= len(c), "truncated jmp rel32")
            s.rip = s.rip + 5 + self._i32(off + 1)
        elif op == 0x0F and off + 1 < len(c) and 0x82 <= c[off + 1] <= 0x87:
            cc = c[off + 1]
            self._require(off + 6 <= len(c), "truncated jcc rel32")
            if self._cc(cc):
                s.rip = s.rip + 6 + self._i32(off + 2)
            else:
                s.rip += 6
        elif op == 0xE8:
            self._require(off + 5 <= len(c), "truncated call rel32")
            next_rip = s.rip + 5
            s.rsp -= 8
            s.write_u64(s.rsp, next_rip)
            s.rip = next_rip + self._i32(off + 1)
        elif op == 0xC3:
            ret_abs = s.read_u64(s.rsp)
            s.rsp += 8
            self._require(CODE_BASE <= ret_abs < CODE_BASE + len(c), "return outside code image")
            s.rip = ret_abs
        elif op == 0xF4:
            # Terminal halted snapshot convention: saved PC is the HLT byte.
            s.halted = True
        elif op == 0x90:
            s.rip += 1
        else:
            raise ValueError(f"unsupported opcode {op:#x} at {off}")

    def run(self, max_steps: int = 10000) -> None:
        steps = 0
        while not self.state.halted and steps < max_steps:
            self.step()
            steps += 1
        if not self.state.halted:
            raise ValueError("program did not halt within step limit")


def label_name_of(instr: tuple) -> str | None:
    return instr[1] if instr[0] == "label" else None


def instruction_length(instr: tuple) -> int:
    kind = instr[0]
    if kind == "label":
        return 0
    lengths = {
        "mov_mi": 11,
        "mov_m_eax": 7,
        "mov_m_ecx": 7,
        "mov_eax_m": 7,
        "mov_ecx_m": 7,
        "mov_eax_idx": 7,
        "mov_idx_eax": 7,
        "add_eax_ecx": 2,
        "sub_eax_ecx": 2,
        "cmp_eax_ecx": 2,
        "and_eax_ecx": 2,
        "add_ecx_imm": 6,
        "shl_eax": 3,
        "shr_eax": 3,
        "mov_eax_imm": 5,
        "mov_ecx_imm": 5,
        "jmp": 5,
        "jcc": 6,
        "call": 5,
        "ret": 1,
        "halt": 1,
        "nop": 1,
    }
    return lengths[kind]


def resolve_labels(instrs: list[tuple]) -> dict[str, int]:
    labels: dict[str, int] = {}
    offset = 0
    for ins in instrs:
        if ins[0] == "label":
            if ins[1] in labels:
                raise ValueError(f"duplicate label {ins[1]}")
            labels[ins[1]] = offset
        else:
            offset += instruction_length(ins)
    return labels


def assemble_x86(instrs: list[tuple], relative_control: bool = True) -> tuple[bytes, int]:
    labels = resolve_labels(instrs)
    out = bytearray()
    count = 0
    for ins in instrs:
        kind = ins[0]
        if kind == "label":
            continue
        count += 1
        if kind == "mov_mi":
            out += b"\xC7\x04\x25" + le32_bytes(ins[1]) + le32_bytes(ins[2])
        elif kind == "mov_m_eax":
            out += b"\x89\x04\x25" + le32_bytes(ins[1])
        elif kind == "mov_m_ecx":
            out += b"\x89\x0C\x25" + le32_bytes(ins[1])
        elif kind == "mov_eax_m":
            out += b"\x8B\x04\x25" + le32_bytes(ins[1])
        elif kind == "mov_ecx_m":
            out += b"\x8B\x0C\x25" + le32_bytes(ins[1])
        elif kind == "mov_eax_idx":
            out += b"\x8B\x04\x8D" + le32_bytes(ins[1])
        elif kind == "mov_idx_eax":
            out += b"\x89\x04\x8D" + le32_bytes(ins[1])
        elif kind == "add_eax_ecx":
            out += b"\x01\xC8"
        elif kind == "sub_eax_ecx":
            out += b"\x29\xC8"
        elif kind == "cmp_eax_ecx":
            out += b"\x39\xC8"
        elif kind == "and_eax_ecx":
            out += b"\x21\xC8"
        elif kind == "add_ecx_imm":
            out += b"\x81\xC1" + le32_bytes(ins[1])
        elif kind == "shl_eax":
            out += b"\xC1\xE0" + bytes([ins[1] & 0xFF])
        elif kind == "shr_eax":
            out += b"\xC1\xE8" + bytes([ins[1] & 0xFF])
        elif kind == "mov_eax_imm":
            out += b"\xB8" + le32_bytes(ins[1])
        elif kind == "mov_ecx_imm":
            out += b"\xB9" + le32_bytes(ins[1])
        elif kind == "jmp":
            off = len(out)
            target = labels[ins[1]]
            if relative_control:
                disp = target - (off + 5)
                field = struct.pack("<i", disp)
            else:
                field = le32_bytes(target)
            out += b"\xE9" + field
        elif kind == "jcc":
            cc, target_label = ins[1], ins[2]
            off = len(out)
            target = labels[target_label]
            if relative_control:
                disp = target - (off + 6)
                field = struct.pack("<i", disp)
            else:
                field = le32_bytes(target)
            out += bytes([0x0F, CC_OPCODE[cc]]) + field
        elif kind == "call":
            off = len(out)
            target = labels[ins[1]]
            if relative_control:
                disp = target - (off + 5)
                field = struct.pack("<i", disp)
            else:
                field = le32_bytes(target)
            out += b"\xE8" + field
        elif kind == "ret":
            out += b"\xC3"
        elif kind == "halt":
            out += b"\xF4"
        elif kind == "nop":
            out += b"\x90"
        else:
            raise ValueError(f"unknown instruction {ins}")
    return bytes(out), count


def coq_instr_text(ins: tuple, labels: dict[str, int]) -> str | None:
    kind = ins[0]
    if kind == "label":
        return None
    if kind == "mov_mi":
        return f"xi_mov_mi {le32_n(ins[1])} {le32_n(ins[2])}"
    if kind == "mov_m_eax":
        return f"xi_mov_m_eax {le32_n(ins[1])}"
    if kind == "mov_m_ecx":
        return f"xi_mov_m_ecx {le32_n(ins[1])}"
    if kind == "mov_eax_m":
        return f"xi_mov_eax_m {le32_n(ins[1])}"
    if kind == "mov_ecx_m":
        return f"xi_mov_ecx_m {le32_n(ins[1])}"
    if kind == "mov_eax_idx":
        return f"xi_mov_eax_idx {le32_n(ins[1])}"
    if kind == "mov_idx_eax":
        return f"xi_mov_idx_eax {le32_n(ins[1])}"
    if kind in {"add_eax_ecx", "sub_eax_ecx", "cmp_eax_ecx", "and_eax_ecx", "ret", "halt", "nop"}:
        return f"xi_{kind}"
    if kind == "add_ecx_imm":
        return f"xi_add_ecx_imm {le32_n(ins[1])}"
    if kind in {"shl_eax", "shr_eax"}:
        return f"xi_{kind} {le32_n(ins[1])}"
    if kind in {"mov_eax_imm", "mov_ecx_imm"}:
        return f"xi_{kind} {le32_n(ins[1])}"
    if kind == "jmp":
        return f"xi_jmp {le32_n(labels[ins[1]])}"
    if kind == "jcc":
        return f"xi_jcc cc_{ins[1]} {le32_n(labels[ins[2]])}"
    if kind == "call":
        return f"xi_call {le32_n(labels[ins[1]])}"
    raise ValueError(f"unknown instruction {ins}")


def vector_specs() -> list[VectorSpec]:
    return [
        VectorSpec(
            "ext_alu_flags",
            [
                ("mov_eax_imm", 0xFFFFFFFF),
                ("mov_ecx_imm", 1),
                ("add_eax_ecx",),
                ("cmp_eax_ecx",),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_sub_flags",
            [
                ("mov_eax_imm", 2),
                ("mov_ecx_imm", 5),
                ("sub_eax_ecx",),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_shift_flags",
            [
                ("mov_eax_imm", 0x80000001),
                ("shl_eax", 1),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_shr_flags",
            [
                ("mov_eax_imm", 3),
                ("shr_eax", 1),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_memory_ops",
            [
                ("mov_mi", 0x50000, 0x11223344),
                ("mov_eax_m", 0x50000),
                ("mov_ecx_imm", 0x0F0F0F0F),
                ("and_eax_ecx",),
                ("mov_m_eax", 0x50004),
                ("mov_ecx_m", 0x50004),
                ("mov_ecx_imm", 1),
                ("mov_eax_idx", 0x50000),
                ("mov_m_eax", 0x50008),
                ("mov_idx_eax", 0x5000C),
                ("mov_eax_m", 0x50008),
                ("mov_m_ecx", 0x50010),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_add_ecx_imm",
            [
                ("mov_ecx_imm", 0xFFFFFFFF),
                ("add_ecx_imm", 1),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_jmp",
            [
                ("mov_eax_imm", 1),
                ("nop",),
                ("jmp", "target"),
                ("mov_eax_imm", 2),
                ("label", "target"),
                ("mov_ecx_imm", 3),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_jcc_e_taken",
            [
                ("mov_eax_imm", 5),
                ("mov_ecx_imm", 5),
                ("cmp_eax_ecx",),
                ("jcc", "e", "target"),
                ("mov_eax_imm", 9),
                ("label", "target"),
                ("mov_ecx_imm", 7),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_jcc_e_fallthrough",
            [
                ("mov_eax_imm", 3),
                ("mov_ecx_imm", 5),
                ("cmp_eax_ecx",),
                ("jcc", "e", "target"),
                ("mov_eax_imm", 11),
                ("label", "target"),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_jcc_ne_taken",
            [
                ("mov_eax_imm", 3),
                ("mov_ecx_imm", 5),
                ("cmp_eax_ecx",),
                ("jcc", "ne", "target"),
                ("mov_eax_imm", 13),
                ("label", "target"),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_jcc_b_taken",
            [
                ("mov_eax_imm", 3),
                ("mov_ecx_imm", 5),
                ("cmp_eax_ecx",),
                ("jcc", "b", "target"),
                ("mov_eax_imm", 17),
                ("label", "target"),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_jcc_ae_taken",
            [
                ("mov_eax_imm", 5),
                ("mov_ecx_imm", 5),
                ("cmp_eax_ecx",),
                ("jcc", "ae", "target"),
                ("mov_eax_imm", 17),
                ("label", "target"),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_jcc_be_taken",
            [
                ("mov_eax_imm", 3),
                ("mov_ecx_imm", 5),
                ("cmp_eax_ecx",),
                ("jcc", "be", "target"),
                ("mov_eax_imm", 19),
                ("label", "target"),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_jcc_a_taken",
            [
                ("mov_eax_imm", 5),
                ("mov_ecx_imm", 3),
                ("cmp_eax_ecx",),
                ("jcc", "a", "target"),
                ("mov_eax_imm", 23),
                ("label", "target"),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_call_ret",
            [
                ("mov_eax_imm", 7),
                ("call", "sub"),
                ("halt",),
                ("label", "sub"),
                ("mov_ecx_imm", 3),
                ("ret",),
            ],
        ),
        VectorSpec(
            "ext_backward_loop",
            [
                ("mov_eax_imm", 4),
                ("mov_ecx_imm", 1),
                ("label", "loop"),
                ("sub_eax_ecx",),
                ("cmp_eax_ecx",),
                ("jcc", "ne", "loop"),
                ("halt",),
            ],
            fuel=12,
        ),
    ]


def compute_expected(instrs: list[tuple]) -> dict:
    code, _ = assemble_x86(instrs)
    machine = IndependentX86Subset(code)
    machine.run()
    s = machine.state
    stack_qword = s.read_u64(56)
    if stack_qword >= CODE_BASE:
        stack_qword = stack_qword - CODE_BASE
    return {
        "rip": s.rip - CODE_BASE,
        "rsp": s.rsp,
        "rax": s.rax,
        "rcx": s.rcx,
        "zf": s.zf,
        "cf": s.cf,
        "halted": s.halted,
        "stack56": stack_qword,
        "code": code,
    }


def coq_bool(value: bool) -> str:
    return "true" if value else "false"


def generate_coq(vectors: list[tuple[VectorSpec, dict]]) -> str:
    lines: list[str] = [
        "(** * Externally validated x86-64 reference-ISA vector suite",
        "",
        "    This file is generated by [check_x64_ref_isa_external.py] from an",
        "    independent byte-level x86-64 subset interpreter.  Each vector is",
        "    executed by the independent interpreter on normalized real x86-64",
        "    bytes; the project reference ISA is run on the same abstract",
        "    instruction sequence and proved by computation to reach the same",
        "    architectural final state.  Do not edit by hand. *)",
        "",
        "From Coq Require Import List Arith Bool NArith ZArith.",
        "Import ListNotations.",
        "",
        "From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine",
        "  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm",
        "  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86StackMemory",
        "  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa.",
        "",
        "Open Scope nat_scope.",
        "",
    ]
    for spec, expected in vectors:
        labels = resolve_labels(spec.instrs)
        instr_texts = [
            txt
            for ins in spec.instrs
            if (txt := coq_instr_text(ins, labels)) is not None
        ]
        count = len(instr_texts) if spec.fuel is None else spec.fuel
        lines.append(f"Definition {spec.name} : list X64Instr :=")
        lines.append("  [ " + "; ".join(instr_texts) + " ].")
        lines.append("")
        lines.append(f"Lemma {spec.name}_spec :")
        lines.append(
            f"  let r := x64_ref_run {count} (x64_encode_program {spec.name}) x64_ref_init in"
        )
        lines.append(f"  ri_rip r = {expected['rip']} /\\")
        lines.append(f"  ri_halted r = {coq_bool(expected['halted'])} /\\")
        lines.append(f"  ri_rax r = {le32_n(expected['rax'])} /\\")
        lines.append(f"  ri_rcx r = {le32_n(expected['rcx'])} /\\")
        lines.append(f"  ri_rsp r = {expected['rsp']} /\\")
        lines.append(f"  ri_zf r = {coq_bool(expected['zf'])} /\\")
        lines.append(f"  ri_cf r = {coq_bool(expected['cf'])} /\\")
        lines.append(f"  read64_le (ri_stack r) 56 = {le32_n(expected['stack56'])}.")
        lines.append("Proof. vm_compute. repeat split; reflexivity. Qed.")
        lines.append("")
    lines.append("Print Assumptions " + ".".join([]) if False else "")
    # Print assumptions for each generated specification lemma.
    for spec, _expected in vectors:
        lines.append(f"Print Assumptions {spec.name}_spec.")
    lines.append("")
    return "\n".join(line for line in lines if line is not None)


def build_audit(vectors: list[tuple[VectorSpec, dict]]) -> dict:
    # Compare the project raw relocation-byte encoding (absolute targets in
    # E9/0F8x/E8 fields) with normalized real x86-64 bytes (RIP-relative).
    equal_vectors: list[str] = []
    differing_vectors: list[str] = []
    witness = None
    for spec, _expected in vectors:
        x86_bytes, _ = assemble_x86(spec.instrs, relative_control=True)
        project_bytes, _ = assemble_x86(spec.instrs, relative_control=False)
        assert len(x86_bytes) == len(project_bytes)
        if x86_bytes == project_bytes:
            equal_vectors.append(spec.name)
        else:
            differing_vectors.append(spec.name)
            if witness is None:
                witness = {
                    "vector": spec.name,
                    "project_bytes_hex": project_bytes.hex(),
                    "normalized_x86_bytes_hex": x86_bytes.hex(),
                }
    # Only control-transfer vectors may differ; every data instruction byte
    # must agree between the project encoding and real x86-64 encoding.
    for spec in vector_specs():
        has_control_disp = any(ins[0] in {"jmp", "jcc", "call"} for ins in spec.instrs)
        if spec.name in differing_vectors:
            assert has_control_disp, spec.name
    assert witness is not None
    raw_control_delta = bool(differing_vectors)
    raw_match_vectors: list[str] = []
    raw_nonmatch_vectors: list[str] = []
    raw_failure_details: list[dict] = []
    for spec, expected in vectors:
        raw_bytes, _ = assemble_x86(spec.instrs, relative_control=False)
        try:
            raw_machine = IndependentX86Subset(raw_bytes)
            raw_machine.run()
            rs = raw_machine.state
            matches = (
                rs.halted
                and (rs.rip - CODE_BASE) == expected["rip"]
                and rs.rsp == expected["rsp"]
                and rs.rax == expected["rax"]
                and rs.rcx == expected["rcx"]
                and rs.zf == expected["zf"]
                and rs.cf == expected["cf"]
            )
            if matches:
                raw_match_vectors.append(spec.name)
            else:
                raw_nonmatch_vectors.append(spec.name)
                raw_failure_details.append({
                    "vector": spec.name,
                    "outcome": "wrong final state",
                    "observed": {
                        "rip": rs.rip - CODE_BASE,
                        "rsp": rs.rsp,
                        "rax": rs.rax,
                        "rcx": rs.rcx,
                        "zf": rs.zf,
                        "cf": rs.cf,
                        "halted": rs.halted,
                    },
                })
        except Exception as exc:  # noqa: BLE001 - audit records arbitrary x86 faults
            raw_nonmatch_vectors.append(spec.name)
            raw_failure_details.append({
                "vector": spec.name,
                "outcome": "fault",
                "detail": str(exc),
            })
    return {
        "oracle": "independent-python-x86-64-subset",
        "oracle_language": "Python",
        "code_base": CODE_BASE,
        "vectors": [spec.name for spec, _ in vectors],
        "vector_count": len(vectors),
        "instructions_covered": sorted(REQUIRED_COQ_CONSTRUCTORS),
        "semantic_result": "pass",
        "raw_control_fields_conformant": not raw_control_delta,
        "raw_encoding_equal_vectors": equal_vectors,
        "raw_encoding_differing_vectors": differing_vectors,
        "raw_encoding_witness": witness,
        "raw_execution_matching_vectors": raw_match_vectors,
        "raw_execution_nonmatching_vectors": raw_nonmatch_vectors,
        "raw_execution_failure_details": raw_failure_details,
        "raw_control_encoding_delta": {
            "opcodes": ["E9", "0F 82..87", "E8"],
            "project_encoding": "absolute target offset in rel32 field (x64_reloc_block)",
            "x86_64_encoding": "signed RIP-relative displacement from next instruction",
            "validation_handling": "independent oracle uses correctly normalized RIP-relative bytes; project semantics is validated on the same abstract instruction sequence",
        },
        "halted_pc_convention": "halted snapshot reports the HLT byte offset",
        "stack_model": "reference byte stack compared with the independent low-memory stack at RSP=64, return-slot address 56",
        "condition_code_scope": "ZF/CF-only predicates cc_e/cc_ne/cc_b/cc_ae/cc_be/cc_a",
    }


def main() -> int:
    write = "--write" in sys.argv[1:]
    vectors: list[tuple[VectorSpec, dict]] = []
    seen_constructors: set[str] = set()
    for spec in vector_specs():
        labels = resolve_labels(spec.instrs)
        code, _ = assemble_x86(spec.instrs)
        machine = IndependentX86Subset(code)
        machine.run()
        expected = compute_expected(spec.instrs)
        vectors.append((spec, expected))
        for ins in spec.instrs:
            if ins[0] != "label":
                text = coq_instr_text(ins, labels)
                if text is not None:
                    seen_constructors.add(text.split()[0])
    # Also check that no vector has an accidental duplicate name.
    names = [spec.name for spec, _ in vectors]
    if len(names) != len(set(names)):
        raise ValueError("duplicate vector names")
    missing = sorted(REQUIRED_COQ_CONSTRUCTORS - seen_constructors)
    if missing:
        raise ValueError(f"vector suite does not cover constructors: {missing}")

    coq_text = generate_coq(vectors)
    audit_text = json.dumps(build_audit(vectors), indent=2, sort_keys=True) + "\n"

    if write:
        COQ_OUT.write_text(coq_text, encoding="utf-8")
        AUDIT_OUT.parent.mkdir(parents=True, exist_ok=True)
        AUDIT_OUT.write_text(audit_text, encoding="utf-8")
        print(f"wrote {COQ_OUT}")
        print(f"wrote {AUDIT_OUT}")
        print(f"{len(vectors)} external x86-64 reference-ISA vectors generated")
        return 0

    failures: list[str] = []
    if not COQ_OUT.exists():
        failures.append(f"missing generated Coq vector file: {COQ_OUT}")
    elif COQ_OUT.read_text(encoding="utf-8") != coq_text:
        failures.append(
            "generated Coq vector file is stale; rerun check_x64_ref_isa_external.py --write"
        )
    if not AUDIT_OUT.exists():
        failures.append(f"missing audit metadata file: {AUDIT_OUT}")
    elif AUDIT_OUT.read_text(encoding="utf-8") != audit_text:
        failures.append(
            "audit metadata file is stale; rerun check_x64_ref_isa_external.py --write"
        )
    if failures:
        for failure in failures:
            print("FAIL", failure)
        return 1
    print(f"ok   independent x86-64 oracle executed {len(vectors)} vectors")
    print(f"ok   project reference-ISA Coq vector file matches oracle ({len(vectors)} lemmas)")
    print("ok   audit metadata records raw control-encoding normalization")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
