#!/usr/bin/env python3
"""Boot one native x64 GUI image, wait for an S/P marker, screenshot, quit.

Usage: native_gui_boot.py <qemu> <img> <floppy> <serial> <ppm> <mon> <marker> <timeout>
Prints the seconds from QEMU start to the marker on stdout.
"""
import os
import socket
import subprocess
import sys
import time

qemu, img, floppy, ser, ppm, mon, marker, timeout = sys.argv[1:9]
timeout = float(timeout)
for p in (ser, ppm, mon):
    try:
        os.unlink(p)
    except FileNotFoundError:
        pass

cmd = [
    qemu, "-m", "512", "-boot", "order=a",
    "-drive", "format=raw,if=floppy,file=" + floppy,
    "-drive", "format=raw,if=ide,file=" + img,
    "-display", "none", "-serial", "file:" + ser,
    "-monitor", "unix:" + mon + ",server,nowait",
    "-no-reboot",
]
proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
start = time.time()
found = False
while time.time() - start < timeout:
    try:
        data = open(ser, "rb").read()
    except FileNotFoundError:
        data = b""
    i = data.find(b"N64 OK\n")
    if i >= 0 and marker.encode() in data[i + 6:i + 80]:
        found = True
        break
    if proc.poll() is not None:
        break
    time.sleep(0.25)

if not found:
    proc.kill()
    proc.wait()
    print("native_gui_boot: marker %s not found" % marker, file=sys.stderr)
    sys.exit(1)

elapsed = time.time() - start
# Let the desktop composite the Terminal after the marker.
time.sleep(2.0)
sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
for _ in range(20):
    try:
        sock.connect(mon)
        break
    except (FileNotFoundError, ConnectionRefusedError):
        time.sleep(0.1)
sock.sendall(("screendump %s\n" % ppm).encode())
time.sleep(1.0)
sock.sendall(b"quit\n")
sock.close()
try:
    proc.wait(timeout=10)
except subprocess.TimeoutExpired:
    proc.kill()
    proc.wait()
print("%.2f" % elapsed)
