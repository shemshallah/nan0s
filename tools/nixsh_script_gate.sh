#!/bin/sh
# nixsh_script_gate.sh - nixsh script mode on the native x86-64 NANIX Terminal.
#
# Builds the product image with tools/build_wasm64.sh, boots it on
# qemu-system-x86_64, types `source /test.nsh` into the Terminal and requires
# the exact script transcript (if/else, while, for, case, function).
# nanfs/test.nsh is seeded into the RAM filesystem at boot.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nixsh_script_gate.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
fail() { echo "nixsh_script: FAIL ($*)" >&2; exit 1; }

command -v qemu-system-x86_64 >/dev/null 2>&1 || { echo "nixsh_script: SKIP (no qemu-system-x86_64)"; exit 0; }
[ -f nanfs/test.nsh ] || fail "missing nanfs/test.nsh"

echo "== build native x64 image =="
sh tools/build_wasm64.sh "$T/disks" > "$T/build.out" 2>&1 || {
  tail -20 "$T/build.out" >&2; fail "image build"; }

python3 - "$T" <<'PY'
import os, socket, subprocess, sys, time

T = sys.argv[1]
ide = os.path.join(T, 'ide.img')
fl = os.path.join(T, 'floppy.img')
ser = os.path.join(T, 'ser.txt')
mon = os.path.join(T, 'mon.sock')
monfile = mon
term_rel = 'term.bin'
import shutil
shutil.copy(os.path.join(T, 'disks', 'system64.img'), ide)
shutil.copy(os.path.join(T, 'disks', 'boot64.img'), fl)

cmd = ['qemu-system-x86_64', '-m', '512', '-boot', 'order=a',
       '-drive', 'format=raw,if=floppy,file=' + fl,
       '-drive', 'format=raw,if=ide,file=' + ide,
       '-display', 'none', '-serial', 'file:' + ser,
       '-monitor', 'unix:' + mon + ',server,nowait', '-no-reboot']
p = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, cwd=T)
t0 = time.time()
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
for _ in range(300):
    try:
        s.connect(monfile); break
    except (FileNotFoundError, ConnectionRefusedError):
        time.sleep(0.1)

def moncmd(c, wait=0.3):
    s.sendall((c + '\n').encode()); time.sleep(wait)

def ser_text():
    try:
        return open(ser, 'rb').read().decode('latin1')
    except FileNotFoundError:
        return ''

try:
    ok = False
    while time.time() - t0 < 180:
        txt = ser_text()
        if 'GUI READY' in txt:
            ok = True; break
        if p.poll() is not None:
            break
        time.sleep(0.2)
    if not ok:
        raise SystemExit('nixsh_script: FAIL (no GUI READY; serial=%r)' % ser_text()[-120:])
    time.sleep(1.5)
    KEYMAP = {' ': 'spc', '/': 'slash', '.': 'dot'}
    moncmd('sendkey alt-tab', 0.6)
    for ch in 'source /test.nsh':
        moncmd('sendkey ' + KEYMAP.get(ch, ch.lower()), 0.45)
    moncmd('sendkey ret', 0.5)
    time.sleep(6)
    moncmd('pmemsave 0x400000 0x80000 ' + term_rel, 0.8)

    d = open(os.path.join(T, term_rel), 'rb').read()
    rows = []
    for r in range(64):
        chars = []
        for c in range(128):
            off = (r * 128 + c) * 8
            w = int.from_bytes(d[off:off+8], 'little')
            v = (w >> 16) & 0xffffffff
            chars.append(chr(v) if 32 <= v < 127 else ' ')
        line = ''.join(chars).rstrip()
        if line:
            rows.append(line)
    want = ['hello world', 'if-ok', 'loop 0', 'item aa', 'item bb',
            'case-ok', 'from-func', 'script-done', 'elif-two']
    forbidden = ['elif-one', 'elif-three', 'elif-else']
    i = 0
    for line in rows:
        if i < len(want) and line == want[i]:
            i += 1
    if i != len(want):
        raise SystemExit('nixsh_script: FAIL (missing %r)\n%s' % (want[i:], '\n'.join(rows)))
    bad = [w for w in forbidden if w in rows]
    if bad:
        raise SystemExit('nixsh_script: FAIL (unexpected %r)\n%s' % (bad, '\n'.join(rows)))
    print('nixsh_script: source/if/while/for/case/function transcript PASS')
finally:
    try:
        moncmd('quit', 0.2)
    except OSError:
        pass
    try:
        p.wait(timeout=8)
    except subprocess.TimeoutExpired:
        p.kill(); p.wait()
PY
