#!/usr/bin/env python3
"""A virtual mouse for the headless compositor (wlr-virtual-pointer), alive until stdin closes.

Commands on stdin: ``at X Y`` (output coordinates), ``down``, ``up``.   usage: WIDTH HEIGHT
Speaks the few Wayland messages it needs directly, so no extra dependency is required.
"""

import os
import socket
import struct
import sys
import time

W, H = int(sys.argv[1]), int(sys.argv[2])
BTN_LEFT = 0x110
MANAGER = "zwlr_virtual_pointer_manager_v1"

s = socket.socket(socket.AF_UNIX)
s.connect(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))


def req(obj, op, body=b""):
    s.sendall(struct.pack("<II", obj, (8 + len(body)) << 16 | op) + body)


def string(t):
    b = t.encode() + b"\0"
    return struct.pack("<I", len(b)) + b + b"\0" * (-len(b) % 4)


def recv(n):
    b = b""
    while len(b) < n:
        b += s.recv(n - len(b)) or sys.exit("compositor closed the connection")
    return b


REGISTRY, SYNC, MGR, PTR = 2, 3, 4, 5
req(1, 1, struct.pack("<I", REGISTRY))  # wl_display.get_registry
req(1, 0, struct.pack("<I", SYNC))  # wl_display.sync
name = None
while True:
    obj, head = struct.unpack("<II", recv(8))
    body = recv((head >> 16) - 8)
    if obj == REGISTRY and head & 0xFFFF == 0:
        n, length = struct.unpack_from("<II", body)
        if body[8 : 8 + length - 1].decode() == MANAGER:
            name = n
    if obj == SYNC:
        break
if name is None:
    sys.exit("the compositor has no virtual pointer support")
req(REGISTRY, 0, struct.pack("<I", name) + string(MANAGER) + struct.pack("<II", 1, MGR))
req(MGR, 0, struct.pack("<II", 0, PTR))  # create_virtual_pointer(any seat)


def now():
    return int(time.monotonic() * 1000) & 0xFFFFFFFF


for line in sys.stdin:
    c = line.split()
    if c[0] == "at":
        req(PTR, 1, struct.pack("<IIIII", now(), int(c[1]), int(c[2]), W, H))
    else:
        req(PTR, 2, struct.pack("<III", now(), BTN_LEFT, int(c[0] == "down")))
    req(PTR, 4)  # frame
