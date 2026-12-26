#!/usr/bin/env python3
"""carve.py FIRMWARE OUT: write the root filesystem (largest squashfs) of a GL.iNet image."""
import struct
import sys

BLOCK = 0x20000


def ubi_volumes(data, pos):
    """Slate 7: the filesystem is split over the blocks of a UBI image."""
    volumes = {}
    while data[pos:pos + 4] == b"UBI#":
        vid_header, body = struct.unpack_from(">II", data, pos + 16)
        if data[pos + vid_header:pos + vid_header + 4] == b"UBI!":
            volume, number = struct.unpack_from(">II", data, pos + vid_header + 8)
            volumes.setdefault(volume, {})[number] = data[pos + body:pos + BLOCK]
        pos += BLOCK
    return [b"".join(v[n] for n in sorted(v)) for v in volumes.values()]


def squashfs(data):
    pos = data.find(b"hsqs")
    while pos >= 0:
        if data[pos + 28:pos + 32] == b"\4\0\0\0":  # version 4.0
            size = struct.unpack_from("<Q", data, pos + 40)[0]
            yield data[pos:pos + size]
        pos = data.find(b"hsqs", pos + 4)


image = open(sys.argv[1], "rb").read()
ubi = image.find(b"UBI#")
found = [fs for part in (ubi_volumes(image, ubi) if ubi >= 0 else [image]) for fs in squashfs(part)]
if not found:
    sys.exit("no squashfs found")
fs = bytearray(max(found, key=len))
# Mango 2 stores 12 bytes of compressor options; Linux expects 8 and refuses to mount. The defaults work.
flags = struct.unpack_from("<H", fs, 24)[0]
if flags & 0x400 and struct.unpack_from("<H", fs, 96)[0] != 0x8008:
    struct.pack_into("<H", fs, 24, flags & ~0x400)
fs += b"\0" * (-len(fs) % 4096)
open(sys.argv[2], "wb").write(fs)
