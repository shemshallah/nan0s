#!/usr/bin/env python3
"""Helpers for the shared ncc gate driver and source-injection fast path.

Subcommands:
  extract-standard TEST.nas OUT.c   exit 0 and write source+NUL when TEST.nas
                                    has the standard ncc test outer layout
  driver-key                        SHA-256 of the shared driver include closure
  combine DRIVER.nan SRC.c OUT.nan [run|compile]
                                    inject SRC bytes into a copy of DRIVER words
                                    at word 96000 (C byte address 384000) with
                                    mode word at word 95999; print word count
  fast-assemble TEST.nas OUT.nan CACHE_DIR
                                    extract source, compute driver key and
                                    combine cached driver in one process;
                                    exit 3 when the driver cache entry is missing
"""
import hashlib
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DRIVER_NAS = ROOT / "src/tests/ncc_shared_driver.nas"
SOURCE_WORD = 96000
SOURCE_BYTE = SOURCE_WORD * 4
DATA_ZERO_WORD = "7FF8_00000000_F87F"
STR_RE = re.compile(r'^\s*\.str\s+"((?:[^"\\]|\\.)*)"\s*(?:;.*)?$')


def decode_c_string(body: str) -> bytes:
    out = bytearray()
    simple = {
        "n": 10, "r": 13, "t": 9, "b": 8, "f": 12, "v": 11, "a": 7,
        "\\": 92, '"': 34, "'": 39, "?": 63,
    }
    i = 0
    while i < len(body):
        c = body[i]
        if c != "\\":
            out.extend(c.encode("utf-8"))
            i += 1
            continue
        i += 1
        if i >= len(body):
            raise ValueError("trailing backslash in .str")
        e = body[i]
        i += 1
        if e in simple:
            out.append(simple[e])
        elif e == "x":
            j = i
            while i < len(body) and body[i] in "0123456789abcdefABCDEF":
                i += 1
            if i == j:
                raise ValueError("bad \\x escape")
            out.append(int(body[j:i], 16) & 0xFF)
        elif e in "01234567":
            j = i
            count = 1
            while i < len(body) and count < 3 and body[i] in "01234567":
                i += 1
                count += 1
            out.append(int(e + body[j:i], 8) & 0xFF)
        elif e in "uU":
            n = 4 if e == "u" else 8
            if i + n > len(body):
                raise ValueError("short unicode escape")
            out.extend(chr(int(body[i:i + n], 16)).encode("utf-8"))
            i += n
        elif e == "\n":
            continue
        else:
            raise ValueError(f"unsupported escape \\{e}")
    return bytes(out)


def extract_standard(test_path: pathlib.Path):
    try:
        text = test_path.read_text(encoding="utf-8")
    except Exception:
        return None
    lines = text.splitlines()
    if not any('.include "../lib/ncc.nas"' in line for line in lines):
        return None
    if not any("CALL @ncc_compile" in line for line in lines):
        return None
    mode = "run" if any("CALL @ncc_run" in line for line in lines) else "compile"
    start = None
    for i, line in enumerate(lines):
        if re.match(r"^c_src:\s*(?:;.*)?$", line):
            start = i
            break
    if start is None:
        return None
    parts = []
    seen = False
    for line in lines[start + 1:]:
        if not line.strip() or line.lstrip().startswith(";"):
            continue
        m = STR_RE.match(line)
        if not m:
            return None
        parts.append(m.group(1))
        seen = True
    if not seen:
        return None
    try:
        return b"".join(decode_c_string(part) for part in parts), mode
    except Exception:
        return None


def include_closure(path: pathlib.Path):
    seen = {}
    stack = [path.resolve()]
    inc_re = re.compile(rb'(?m)^\s*\.include\s+"([^"]+)"')
    while stack:
        p = stack.pop()
        if p in seen or not p.is_file():
            continue
        data = p.read_bytes()
        seen[p] = data
        for m in inc_re.finditer(data):
            rel = m.group(1).decode("utf-8", "replace")
            q = (p.parent / rel).resolve()
            if q not in seen:
                stack.append(q)
    return seen


def cmd_extract_standard(test: str, out: str) -> int:
    got = extract_standard(pathlib.Path(test))
    if got is None:
        return 1
    src, _mode = got
    pathlib.Path(out).write_bytes(src + b"\0")
    return 0


def driver_key() -> str:
    files = include_closure(DRIVER_NAS)
    for extra in (ROOT / "src/nan/nasm0_text_run.nan", ROOT / "tools/nasm0_nan.sh"):
        if extra.is_file():
            files[extra.resolve()] = extra.read_bytes()
    h = hashlib.sha256()
    for p in sorted(files, key=lambda q: str(q.relative_to(ROOT))):
        rel = str(p.relative_to(ROOT)).encode()
        data = files[p]
        h.update(len(rel).to_bytes(4, "little"))
        h.update(rel)
        h.update(len(data).to_bytes(8, "little"))
        h.update(data)
    return h.hexdigest()


def cmd_driver_key() -> int:
    print(driver_key())
    return 0


def combine_bytes(driver: pathlib.Path, data: bytes, out: str, mode: str = "run") -> int:
    driver_words = []
    with open(driver, "r", encoding="utf-8") as f:
        for line in f:
            t = line.strip()
            if not t or t.startswith(";"):
                continue
            driver_words.append(t)
    if len(driver_words) >= SOURCE_WORD:
        print(
            f"shared driver is {len(driver_words)} words; source/mode word address "
            f"{SOURCE_WORD} must move above it (update ncc_shared_driver.nas, "
            f"ncc_gate_tool.py and rebuild)",
            file=sys.stderr,
        )
        return -1
    words = driver_words + [DATA_ZERO_WORD] * (SOURCE_WORD - 1 - len(driver_words))
    mode_word = 0 if mode == "run" else 1
    words.append(f"7FF8_{mode_word:08X}_F87F")
    for i in range(0, len(data), 4):
        chunk = data[i:i + 4].ljust(4, b"\0")
        payload = int.from_bytes(chunk, "little")
        words.append(f"7FF8_{payload:08X}_F87F")
    total = SOURCE_WORD + (len(data) + 3) // 4
    with open(out, "w", encoding="utf-8") as f:
        f.write("; combined shared ncc driver + injected source\n")
        f.write("\n".join(words))
        f.write("\n")
    return total


def cmd_combine(driver: str, src: str, out: str, mode: str = "run") -> int:
    total = combine_bytes(pathlib.Path(driver), pathlib.Path(src).read_bytes(), out, mode)
    if total < 0:
        return 1
    print(total)
    return 0


def cmd_fast_assemble(test: str, out: str, cache_dir: str) -> int:
    got = extract_standard(pathlib.Path(test))
    if got is None:
        return 1
    src, mode = got
    driver = pathlib.Path(cache_dir) / (driver_key() + ".nan")
    if not driver.is_file() or driver.stat().st_size == 0:
        return 3
    total = combine_bytes(driver, src + b"\0", out, mode)
    if total < 0:
        return 4
    print(total)
    return 0


def main(argv):
    if len(argv) < 2:
        print(__doc__, file=sys.stderr)
        return 2
    cmd = argv[1]
    if cmd == "extract-standard" and len(argv) == 4:
        return cmd_extract_standard(argv[2], argv[3])
    if cmd == "driver-key" and len(argv) == 2:
        return cmd_driver_key()
    if cmd == "combine" and len(argv) in (5, 6):
        return cmd_combine(argv[2], argv[3], argv[4], argv[5] if len(argv) == 6 else "run")
    if cmd == "fast-assemble" and len(argv) == 5:
        return cmd_fast_assemble(argv[2], argv[3], argv[4])
    print(__doc__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
