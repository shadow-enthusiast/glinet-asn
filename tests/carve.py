#!/usr/bin/env python3
"""carve.py FIRMWARE OUT: write the root filesystem (largest squashfs) of a GL.iNet image."""
import struct
import sys

data = open(sys.argv[1], "rb").read()
best = (0, 0)
pos = data.find(b"hsqs")
while pos >= 0:
    if struct.unpack_from("<HH", data, pos + 28) == (4, 0):
        best = max(best, (struct.unpack_from("<Q", data, pos + 40)[0], pos))
    pos = data.find(b"hsqs", pos + 4)
size, pos = best
if not size:
    sys.exit("no squashfs found")
fs = bytearray(data[pos:pos + size])
# The Mango 2 image sets the "compressor options" flag without having the block; Linux refuses that.
flags = struct.unpack_from("<H", fs, 24)[0]
struct.pack_into("<H", fs, 24, flags & ~0x400)
fs += b"\0" * (-len(fs) % 4096)
open(sys.argv[2], "wb").write(fs)
