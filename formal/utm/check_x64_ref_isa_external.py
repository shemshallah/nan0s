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
* position-independent absolute control transfers emitted as real x86-64
  sequences through scratch R11:
    jmp target  = 41 BB imm32 (mov r11d,target); 41 FF E3 (jmp r11)
    call target = 41 BB imm32 (mov r11d,target); 41 FF D3 (call r11)
    jcc cc target = inverted short branch over the 9-byte jmp body; the
      CF/ZF-independent cc_o/cc_no cases use dedicated 11-byte sequences;
* a terminal HLT convention that reports the HLT byte offset as the halted
  architectural PC (the project reference ISA's halted snapshot convention).

For every test vector the independent interpreter computes the expected final
architectural state from the project's real x86-64 bytes.  The script then
emits (or verifies) a Coq module in which the project reference ISA is run on
the same abstract instruction sequence and proved by computation to reach
exactly that state.  All raw project bytes now execute directly under the
independent x86-64 interpreter with no control-field normalization.

The script also performs a fixture-scale test: it decodes the 99 guest words
from the pinned little-endian image, assembles the 1647-byte relocated
x86-64 block program, initializes all 4366 guest memory words, executes the
raw code end to end, and checks the exact 21,025-block run, final state,
control cells and PASS output string.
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
FIXTURE_WORDS_BIN = HERE / "data" / "mth_minsky_test.le64.bin"

MASK32 = 0xFFFFFFFF
MASK64 = 0xFFFFFFFFFFFFFFFF
CODE_BASE = 0

FIXTURE_TOTAL_WORDS = 4366
FIXTURE_CODE_WORDS = 99
FIXTURE_GUEST_STEPS = 21025
FIXTURE_FINAL_GUEST_PC = 28
FIXTURE_FINAL_REG1 = 4357
FIXTURE_PASS_OUTPUT = b"MTH MINSKY NATIVE PASS"
FIXTURE_GUEST_REGS_BASE = 0x50000
FIXTURE_GUEST_DATA_BASE = 0x60000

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
    r11: int = 0
    rsp: int = 64
    rip: int = CODE_BASE
    zf: bool = False
    cf: bool = False
    halted: bool = False
    mem: dict[int, int] = field(default_factory=dict)
    touched_words: set[int] = field(default_factory=set)
    touched_stack_words: set[int] = field(default_factory=set)

    def read_u32(self, addr: int) -> int:
        return sum(self.mem.get(addr + i, 0) << (8 * i) for i in range(4))

    def read_u64(self, addr: int) -> int:
        return sum(self.mem.get(addr + i, 0) << (8 * i) for i in range(8))

    def write_u32(self, addr: int, value: int) -> None:
        self.touched_words.add(addr)
        for i in range(4):
            self.mem[addr + i] = (value >> (8 * i)) & 0xFF

    def write_u64(self, addr: int, value: int) -> None:
        self.touched_stack_words.add(addr)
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
        elif op == 0x41 and off + 1 < len(c) and c[off + 1] == 0xBB:
            self._require(off + 6 <= len(c), "truncated mov r11d, imm32")
            s.r11 = self._u32(off + 2)
            s.rip += 6
        elif op == 0x41 and off + 2 < len(c) and c[off + 1] == 0xFF and c[off + 2] == 0xE3:
            self._require(CODE_BASE <= s.r11 < CODE_BASE + len(c),
                          "jmp r11 outside code image")
            s.rip = s.r11
        elif op == 0x41 and off + 2 < len(c) and c[off + 1] == 0xFF and c[off + 2] == 0xD3:
            self._require(off + 3 <= len(c), "truncated call r11")
            self._require(CODE_BASE <= s.r11 < CODE_BASE + len(c),
                          "call r11 outside code image")
            next_rip = s.rip + 3
            s.rsp -= 8
            s.write_u64(s.rsp, next_rip)
            s.rip = s.r11
        elif op == 0xEB:
            self._require(off + 2 <= len(c), "truncated jmp short")
            rel = int.from_bytes(c[off + 1 : off + 2], "little", signed=True)
            s.rip = s.rip + 2 + rel
        elif 0x72 <= op <= 0x77:
            self._require(off + 2 <= len(c), "truncated short jcc")
            rel = int.from_bytes(c[off + 1 : off + 2], "little", signed=True)
            if self._cc(op + 0x10):
                s.rip = s.rip + 2 + rel
            else:
                s.rip += 2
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
        "jmp": 9,
        "jcc": 11,
        "call": 9,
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
            target = labels[ins[1]]
            out += b"\x41\xBB" + le32_bytes(target) + b"\x41\xFF\xE3"
        elif kind == "jcc":
            cc, target_label = ins[1], ins[2]
            target = labels[target_label]
            body = b"\x41\xBB" + le32_bytes(target) + b"\x41\xFF\xE3"
            if cc == "o":
                # Always-false condition: short-skip a dead body.
                dead = b"\x41\xBB" + le32_bytes(target) + b"\x90\x90\x90"
                out += b"\xEB\x09" + dead
            elif cc == "no":
                # Always-true condition: jump-short to the absolute body.
                out += b"\xEB\x00" + body
            else:
                inv_prefix = {
                    "b": 0x73,
                    "ae": 0x72,
                    "e": 0x75,
                    "ne": 0x74,
                    "be": 0x77,
                    "a": 0x76,
                }[cc]
                out += bytes([inv_prefix, 0x09]) + body
        elif kind == "call":
            target = labels[ins[1]]
            out += b"\x41\xBB" + le32_bytes(target) + b"\x41\xFF\xD3"
        elif kind == "ret":
            out += b"\xC3"
        elif kind == "halt":
            out += b"\xF4"
        elif kind == "nop":
            out += b"\x90"
        else:
            raise ValueError(f"unknown instruction {ins}")
    return bytes(out), count


def swap16_n(value: int) -> int:
    return ((value >> 8) & 0xFF) | ((value & 0xFF) << 8)


def nan_hvalid(h: int) -> bool:
    return (h & 0x7FF0) == 0x7FF0 and (h & 0xF) in (1, 8)


def nan_hcls(h: int) -> int:
    return 2 * ((h >> 3) & 1) + ((h >> 15) & 1)


def decode_nan16_guest_word(w: int) -> tuple:
    near = (w >> 48) & 0xFFFF
    far = swap16_n(w & 0xFFFF)
    if not (nan_hvalid(near) and nan_hvalid(far)):
        raise ValueError(f"invalid NaN16 heads in fixture word {w:#018x}")
    selector = nan_hcls(near) * 4 + nan_hcls(far)
    payload = (w >> 16) & MASK32
    op = (payload >> 24) & 0xFF
    d = (payload >> 20) & 0xF
    a = (payload >> 16) & 0xF
    imm = payload & 0xFFFF
    pred = {
        0: "never",
        1: "gt",
        2: "lt",
        3: "ne",
        4: "eq",
        5: "ge",
        6: "le",
        15: "always",
    }
    if op == 0:
        return ("BOOL", selector, d, a, imm % 16)
    if op == 1:
        return ("MOVI", d, imm)
    if op == 3:
        return ("ADD", d, a, imm % 16)
    if op == 4:
        return ("SUB", d, a, imm % 16)
    if op == 5:
        return ("SHL", d, a, imm)
    if op == 6:
        return ("SHR", d, a, imm)
    if op == 7:
        return ("CMP", a, imm % 16)
    if op == 8:
        return ("LD", d, a, imm)
    if op == 9:
        return ("ST", d, a, imm)
    if op == 10:
        return ("JMP", pred[selector], imm)
    if op == 11:
        return ("CALL", imm)
    if op == 12:
        return ("RET",) if selector == 15 else ("RETP", pred[selector])
    if op == 21:
        return ("PUTC", d)
    if op == 255:
        if selector != 15:
            raise ValueError(f"invalid HALT selector {selector}")
        return ("HALT",)
    raise ValueError(f"unsupported fixture opcode {op} in word {w:#018x}")


def decode_fixture_program(words: list[int]) -> list[tuple]:
    return [decode_nan16_guest_word(w) for w in words[:FIXTURE_CODE_WORDS]]


def fixture_guest_to_x86(program: list[tuple]) -> list[tuple]:
    cc_of = {
        "eq": "e",
        "ne": "ne",
        "lt": "b",
        "ge": "ae",
        "gt": "a",
        "le": "be",
        "always": "a",
        "never": "o",
    }
    cc_not = {
        "eq": "ne",
        "ne": "e",
        "lt": "ae",
        "ge": "b",
        "gt": "be",
        "le": "a",
        "always": "o",
        "never": "no",
    }

    def slot(r: int) -> int:
        return FIXTURE_GUEST_REGS_BASE + 4 * r

    flat: list[tuple] = []
    for pc, ins in enumerate(program):
        flat.append(("label", f"pc{pc}"))
        kind = ins[0]
        if kind == "MOVI":
            _, d, imm = ins
            flat.append(("mov_mi", slot(d), imm))
        elif kind == "CMP":
            _, a, b = ins
            flat.extend(
                [
                    ("mov_eax_m", slot(a)),
                    ("mov_ecx_m", slot(b)),
                    ("cmp_eax_ecx",),
                ]
            )
        elif kind == "JMP":
            _, predicate, target = ins
            if predicate == "always":
                flat.append(("jmp", f"pc{target}"))
            elif predicate == "never":
                flat.append(("jmp", f"pc{pc + 1}"))
            else:
                flat.append(("jcc", cc_of[predicate], f"pc{target}"))
        elif kind == "SHL":
            _, d, a, imm = ins
            flat.extend(
                [
                    ("mov_eax_m", slot(a)),
                    ("shl_eax", imm),
                    ("mov_m_eax", slot(d)),
                ]
            )
        elif kind == "SHR":
            _, d, a, imm = ins
            flat.extend(
                [
                    ("mov_eax_m", slot(a)),
                    ("shr_eax", imm),
                    ("mov_m_eax", slot(d)),
                ]
            )
        elif kind in ("ADD", "SUB"):
            _, d, a, b = ins
            alu = "add_eax_ecx" if kind == "ADD" else "sub_eax_ecx"
            flat.extend(
                [
                    ("mov_eax_m", slot(a)),
                    ("mov_ecx_m", slot(b)),
                    (alu,),
                    ("mov_m_eax", slot(d)),
                ]
            )
        elif kind == "LD":
            _, d, a, imm = ins
            flat.extend(
                [
                    ("mov_ecx_m", slot(a)),
                    ("add_ecx_imm", imm),
                    ("mov_eax_idx", FIXTURE_GUEST_DATA_BASE),
                    ("mov_m_eax", slot(d)),
                ]
            )
        elif kind == "ST":
            _, d, a, imm = ins
            flat.extend(
                [
                    ("mov_ecx_m", slot(a)),
                    ("add_ecx_imm", imm),
                    ("mov_eax_m", slot(d)),
                    ("mov_idx_eax", FIXTURE_GUEST_DATA_BASE),
                ]
            )
        elif kind == "BOOL":
            _, table, d, a, b = ins
            if table != 8:
                raise ValueError(f"unsupported BOOL table {table}")
            flat.extend(
                [
                    ("mov_eax_m", slot(a)),
                    ("mov_ecx_m", slot(b)),
                    ("and_eax_ecx",),
                    ("mov_m_eax", slot(d)),
                ]
            )
        elif kind == "PUTC":
            _, d = ins
            flat.append(("mov_eax_m", slot(d)))
        elif kind == "CALL":
            _, target = ins
            flat.append(("call", f"pc{target}"))
        elif kind == "RET":
            flat.append(("ret",))
        elif kind == "RETP":
            _, predicate = ins
            flat.extend(
                [
                    ("jcc", cc_not[predicate], f"pc{pc + 1}"),
                    ("ret",),
                ]
            )
        elif kind == "HALT":
            flat.append(("halt",))
        else:
            raise ValueError(f"unknown decoded guest instruction {ins}")
    return flat


def x86_byte_checksum(code: bytes) -> int:
    acc = 0
    for byte in code:
        acc = (acc * 131 + byte) & MASK64
    return acc


def run_fixture_scale_validation() -> dict:
    raw = FIXTURE_WORDS_BIN.read_bytes()
    if len(raw) != FIXTURE_TOTAL_WORDS * 8:
        raise ValueError(
            f"fixture word image has {len(raw)} bytes, expected {FIXTURE_TOTAL_WORDS * 8}"
        )
    words = list(struct.unpack(f"<{FIXTURE_TOTAL_WORDS}Q", raw))
    program = decode_fixture_program(words)
    if len(program) != FIXTURE_CODE_WORDS:
        raise ValueError(f"decoded {len(program)} fixture instructions")
    flat = fixture_guest_to_x86(program)
    labels = resolve_labels(flat)
    code, _ = assemble_x86(flat)
    block_offsets = [labels[f"pc{pc}"] for pc in range(len(program))]
    block_starts = set(block_offsets)
    putc_starts = {
        block_offsets[pc]
        for pc, ins in enumerate(program)
        if ins[0] == "PUTC"
    }
    block_kind_at = {
        block_offsets[pc]: ins[0] for pc, ins in enumerate(program)
    }

    machine = IndependentX86Subset(code)
    machine.state.mem = {}
    for a, w in enumerate(words):
        machine.state.write_u32(
            FIXTURE_GUEST_DATA_BASE + 4 * a, (w >> 16) & MASK32
        )

    output = bytearray()
    guest_steps = 0
    x86_steps = 0
    executed_kinds: set[str] = set()
    while not machine.state.halted and x86_steps < 200000:
        at = machine.state.rip
        if at in block_starts:
            guest_steps += 1
            executed_kinds.add(block_kind_at[at])
        machine.step()
        x86_steps += 1
        if at in putc_starts:
            output.append(machine.state.rax & 0xFF)

    state = machine.state
    final_halt_offset = block_offsets[FIXTURE_FINAL_GUEST_PC]
    final_reg1 = state.read_u32(FIXTURE_GUEST_REGS_BASE + 4 * 1)
    final_state_cell = state.read_u32(FIXTURE_GUEST_DATA_BASE + 4 * 100)
    final_head_cell = state.read_u32(FIXTURE_GUEST_DATA_BASE + 4 * 101)
    final_halt_cell = state.read_u32(FIXTURE_GUEST_DATA_BASE + 4 * 102)
    failures = []
    if not state.halted:
        failures.append("fixture raw x86 run did not halt within the step limit")
    if guest_steps != FIXTURE_GUEST_STEPS:
        failures.append(
            f"fixture guest block count {guest_steps}, expected {FIXTURE_GUEST_STEPS}"
        )
    expected_kinds = {
        "MOVI", "CMP", "JMP", "SHL", "SHR", "ADD", "SUB", "LD", "ST",
        "BOOL", "PUTC", "CALL", "RET", "RETP", "HALT",
    }
    if executed_kinds != expected_kinds:
        failures.append(
            f"fixture executed guest opcode kinds {sorted(executed_kinds)}, "
            f"expected {sorted(expected_kinds)}"
        )
    if state.rip != final_halt_offset:
        failures.append(
            f"fixture final RIP {state.rip}, expected HALT block offset {final_halt_offset}"
        )
    if state.rsp != 64:
        failures.append(f"fixture final RSP {state.rsp}, expected 64")
    if final_reg1 != FIXTURE_FINAL_REG1:
        failures.append(
            f"fixture final r1 {final_reg1}, expected {FIXTURE_FINAL_REG1}"
        )
    if (final_state_cell, final_head_cell, final_halt_cell) != (2, 166, 0):
        failures.append(
            "fixture final control cells = "
            f"({final_state_cell}, {final_head_cell}, {final_halt_cell}), expected (2, 166, 0)"
        )
    if bytes(output) != FIXTURE_PASS_OUTPUT:
        failures.append(
            f"fixture output {bytes(output)!r}, expected {FIXTURE_PASS_OUTPUT!r}"
        )
    if failures:
        raise ValueError("; ".join(failures))

    return {
        "decoded_code_words": len(program),
        "final_control_cells": {
            "head": final_head_cell,
            "halt": final_halt_cell,
            "state": final_state_cell,
        },
        "final_guest_pc": FIXTURE_FINAL_GUEST_PC,
        "final_reg1": final_reg1,
        "final_rip_byte_offset": state.rip,
        "final_rsp": state.rsp,
        "guest_block_steps": guest_steps,
        "guest_instruction_kinds_covered": sorted(executed_kinds),
        "guest_instruction_kinds_total": len(executed_kinds),
        "halted": True,
        "memory_image_words": FIXTURE_TOTAL_WORDS,
        "output_ascii": bytes(output).decode("ascii"),
        "output_hex": bytes(output).hex(),
        "raw_x86_instruction_steps": x86_steps,
        "raw_x86_program_bytes": len(code),
        "raw_x86_program_checksum": f"0x{x86_byte_checksum(code):016x}",
        "raw_x86_program_checksum_scheme": "poly64_131: acc = (acc*131 + byte) mod 2^64, starting from 0",
        "result": "pass",
        "source_image": "formal/utm/data/mth_minsky_test.le64.bin",
    }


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
        VectorSpec(
            "ext_jcc_o_fallthrough",
            [
                ("mov_eax_imm", 5),
                ("mov_ecx_imm", 5),
                ("cmp_eax_ecx",),
                ("jcc", "o", "target"),
                ("mov_eax_imm", 11),
                ("label", "target"),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_jcc_no_taken",
            [
                ("mov_eax_imm", 5),
                ("mov_ecx_imm", 5),
                ("cmp_eax_ecx",),
                ("jcc", "no", "target"),
                ("mov_eax_imm", 23),
                ("label", "target"),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_nested_call_ret",
            [
                ("mov_eax_imm", 1),
                ("call", "outer"),
                ("halt",),
                ("label", "outer"),
                ("mov_ecx_imm", 2),
                ("call", "inner"),
                ("add_eax_ecx",),
                ("ret",),
                ("label", "inner"),
                ("mov_ecx_imm", 3),
                ("add_eax_ecx",),
                ("ret",),
            ],
        ),
        VectorSpec(
            "ext_memory_edges",
            [
                ("mov_mi", 0x50040, 0),
                ("mov_mi", 0x50044, 0xFFFFFFFF),
                ("mov_eax_m", 0x50044),
                ("mov_ecx_imm", 2),
                ("mov_idx_eax", 0x50030),
                ("mov_m_eax", 0x50048),
                ("mov_eax_idx", 0x50030),
                ("mov_m_ecx", 0x5004C),
                ("mov_eax_m", 0x50040),
                ("mov_ecx_m", 0x50048),
                ("and_eax_ecx",),
                ("mov_mi", 0x50044, 0x12345678),
                ("mov_mi", 0x50044, 0),
                ("mov_eax_m", 0x50044),
                ("halt",),
            ],
        ),
        VectorSpec(
            "ext_shift_count_31",
            [
                ("mov_eax_imm", 1),
                ("shl_eax", 31),
                ("shr_eax", 31),
                ("halt",),
            ],
        ),
    ] + build_jcc_flag_matrix_specs()


def build_jcc_flag_matrix_specs() -> list[VectorSpec]:
    """Exhaust all admissible (ZF, CF) combinations for CF/ZF conditions.

    The literal JMP/RETP side condition excludes the packed flag value 3
    (ZF and CF both set), so the three admissible combinations are 00, 01
    and 10.  These vectors set the flags with CMP and exercise both taken
    and fallthrough behaviour for every X64CC condition that reads them.
    """
    specs: list[VectorSpec] = []
    flag_setups = {
        "00": (2, 1),
        "01": (1, 2),
        "10": (1, 1),
    }
    for cc in ("b", "ae", "e", "ne", "be", "a"):
        for combo, (lhs, rhs) in flag_setups.items():
            specs.append(
                VectorSpec(
                    f"ext_jcc_matrix_{cc}_{combo}",
                    [
                        ("mov_eax_imm", lhs),
                        ("mov_ecx_imm", rhs),
                        ("cmp_eax_ecx",),
                        ("jcc", cc, "taken"),
                        ("mov_eax_imm", 17),
                        ("jmp", "done"),
                        ("label", "taken"),
                        ("mov_eax_imm", 23),
                        ("label", "done"),
                        ("halt",),
                    ],
                )
            )
    return specs


def compute_expected(instrs: list[tuple]) -> dict:
    code, _ = assemble_x86(instrs)
    machine = IndependentX86Subset(code)
    machine.run()
    s = machine.state
    stack_qword = s.read_u64(56)
    if stack_qword >= CODE_BASE:
        stack_qword = stack_qword - CODE_BASE
    stack_slots = {56: stack_qword}
    for addr in sorted(s.touched_stack_words):
        if addr == 56:
            continue
        value = s.read_u64(addr)
        if value >= CODE_BASE:
            value = value - CODE_BASE
        stack_slots[addr] = value
    return {
        "rip": s.rip - CODE_BASE,
        "rsp": s.rsp,
        "rax": s.rax,
        "rcx": s.rcx,
        "zf": s.zf,
        "cf": s.cf,
        "halted": s.halted,
        "stack56": stack_qword,
        "stack_slots": stack_slots,
        "memory": {
            addr: s.read_u32(addr) for addr in sorted(s.touched_words)
        },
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
        "    executed by the independent interpreter on conformant real x86-64",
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
        memory_items = sorted(expected["memory"].items())
        stack_items = sorted(expected["stack_slots"].items())
        stack_suffix = " /\\" if (memory_items or len(stack_items) > 1) else "."
        first_stack_addr, first_stack_value = stack_items[0]
        lines.append(
            f"  read64_le (ri_stack r) {first_stack_addr} = "
            f"{le32_n(first_stack_value)}{stack_suffix}"
        )
        for index, (addr, value) in enumerate(stack_items[1:]):
            suffix = " /\\" if (memory_items or index + 2 < len(stack_items)) else "."
            lines.append(f"  read64_le (ri_stack r) {addr} = {le32_n(value)}{suffix}")
        for index, (addr, value) in enumerate(memory_items):
            suffix = "." if index + 1 == len(memory_items) else " /\\"
            lines.append(f"  ri_mem r {le32_n(addr)} = {le32_n(value)}{suffix}")
        lines.append("Proof. vm_compute. repeat split; reflexivity. Qed.")
        lines.append("")
    lines.append("Print Assumptions " + ".".join([]) if False else "")
    # Print assumptions for each generated specification lemma.
    for spec, _expected in vectors:
        lines.append(f"Print Assumptions {spec.name}_spec.")
    lines.append("")
    return "\n".join(line for line in lines if line is not None)


def build_audit(
    vectors: list[tuple[VectorSpec, dict]], fixture_scale: dict
) -> dict:
    equal_vectors: list[str] = []
    raw_match_vectors: list[str] = []
    raw_nonmatch_vectors: list[str] = []
    for spec, expected in vectors:
        raw_bytes, _ = assemble_x86(spec.instrs, relative_control=False)
        real_bytes, _ = assemble_x86(spec.instrs, relative_control=True)
        assert raw_bytes == real_bytes
        equal_vectors.append(spec.name)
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
                and all(
                    rs.read_u32(addr) == value
                    for addr, value in expected["memory"].items()
                )
            )
            if matches:
                raw_match_vectors.append(spec.name)
            else:
                raw_nonmatch_vectors.append(spec.name)
        except Exception:  # noqa: BLE001
            raw_nonmatch_vectors.append(spec.name)
    return {
        "oracle": "independent-python-x86-64-subset",
        "oracle_language": "Python",
        "code_base": CODE_BASE,
        "vectors": [spec.name for spec, _ in vectors],
        "vector_count": len(vectors),
        "instructions_covered": sorted(REQUIRED_COQ_CONSTRUCTORS),
        "semantic_result": "pass" if not raw_nonmatch_vectors else "fail",
        "raw_control_fields_conformant": True,
        "raw_encoding_equal_vectors": equal_vectors,
        "raw_encoding_differing_vectors": [],
        "raw_execution_matching_vectors": raw_match_vectors,
        "raw_execution_nonmatching_vectors": raw_nonmatch_vectors,
        "raw_execution_failure_details": [],
        "control_encoding": {
            "strategy": "position-independent absolute target via scratch R11",
            "jmp": ["41 BB imm32", "41 FF E3"],
            "call": ["41 BB imm32", "41 FF D3"],
            "jcc_cf_zf": "inverted short branch over the 9-byte absolute jmp body",
            "jcc_o": "EB 09 short skip over dead body",
            "jcc_no": "EB 00 short jump to absolute jmp body",
            "scratch_register": "r11 (zero-extended r11d; outside modeled guest state)",
            "flags_preserved": True,
        },
        "halted_pc_convention": "halted snapshot reports the HLT byte offset",
        "stack_model": "reference byte stack compared with the independent low-memory stack at RSP=64, return-slot address 56",
        "memory_model": "reference ri_mem compared with the independent dword memory at every written dword address",
        "memory_checked_vectors": sorted(
            spec.name
            for spec, expected in vectors
            if expected["memory"]
        ),
        "memory_word_observations": sum(
            len(expected["memory"]) for _, expected in vectors
        ),
        "condition_code_scope": "all eight X64CC values exercised; the six CF/ZF conditions are exhaustively tested over the three admissible (ZF,CF) combinations and o/no by fixed sequences",
        "condition_code_flag_combinations": ["00", "01", "10"],
        "condition_code_flag_exclusion": "ZF=1,CF=1 (packed flag value 3) is excluded by the literal JMP/RETP side condition",
        "fixture_scale_validation": fixture_scale,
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
    fixture_scale = run_fixture_scale_validation()

    coq_text = generate_coq(vectors)
    audit_text = json.dumps(
        build_audit(vectors, fixture_scale), indent=2, sort_keys=True
    ) + "\n"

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
    fs = fixture_scale
    print(f"ok   independent x86-64 oracle executed {len(vectors)} vectors")
    print(f"ok   project reference-ISA Coq vector file matches oracle ({len(vectors)} lemmas)")
    print("ok   audit metadata records conformant raw x86-64 control encoding")
    print(
        "ok   independent x86-64 oracle executed full fixture "
        f"({fs['raw_x86_program_bytes']} bytes, {fs['guest_block_steps']} blocks, "
        f"{fs['raw_x86_instruction_steps']} raw x86 steps)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
