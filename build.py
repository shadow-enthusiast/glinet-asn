#!/usr/bin/env python3
"""Build dist/glinet-asn_<version>_all.ipk and dist/glinet-asn-setup.sh.

opkg on GL.iNet accepts only signed sources. Every build makes its own key, signs
the index and forgets the private part, so there is no secret to keep.
"""
import base64
import gzip
import hashlib
import io
import os
import pathlib
import tarfile

from cryptography.hazmat.primitives import serialization as ser
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

VERSION = "1.0.0-1"
NAME = "glinet-asn"
DESC = ("ASN lists for VPN Policy. Open the tunnel, Specified Domain / IP List, Subscription URL and enter "
        "http://127.0.0.1:8095/asn/62041,32934,example.com with your own ASNs, domains and networks.")
here = pathlib.Path(__file__).resolve().parent
dist = here / "dist"


def targz(entries):
    buf = io.BytesIO()
    with gzip.GzipFile(fileobj=buf, mode="wb", mtime=0) as gz, \
            tarfile.open(fileobj=gz, mode="w", format=tarfile.GNU_FORMAT) as tar:
        for name, data, mode in entries:
            info = tarfile.TarInfo(name)
            info.mode = mode
            if data is None:
                info.type = tarfile.DIRTYPE
                tar.addfile(info)
            else:
                info.size = len(data)
                tar.addfile(info, io.BytesIO(data))
    return buf.getvalue()


def tree(root):
    yield "./", None, 0o755
    for p in sorted(root.rglob("*")):
        rel = "./" + p.relative_to(root).as_posix()
        yield (rel + "/", None, 0o755) if p.is_dir() else (rel, p.read_bytes(), 0o755)


files = here / "package/root"
size = sum(p.stat().st_size for p in files.rglob("*") if p.is_file())
control = (f"Package: {NAME}\nVersion: {VERSION}\nDepends: libc\nSection: net\nArchitecture: all\n"
           f"Maintainer: shadow-enthusiast <shadow-enthusiast@users.noreply.github.com>\n"
           f"Installed-Size: {size}\nDescription: {DESC}\n")
scripts = [(f"./{p.name}", p.read_bytes(), 0o755) for p in sorted((here / "package/control").iterdir())]
ipk = targz([("./debian-binary", b"2.0\n", 0o644),
             ("./data.tar.gz", targz(tree(files)), 0o644),
             ("./control.tar.gz", targz([("./", None, 0o755), ("./control", control.encode(), 0o644), *scripts]), 0o644)])

ipkname = f"{NAME}_{VERSION}_all.ipk"
head, desc = control.split("Description:")
index = (f"{head}Filename: {ipkname}\nSize: {len(ipk)}\nSHA256sum: {hashlib.sha256(ipk).hexdigest()}\n"
         f"Description:{desc}\n").encode()

# usign/signify format
key, keyid = Ed25519PrivateKey.generate(), os.urandom(8)
pub = key.public_key().public_bytes(ser.Encoding.Raw, ser.PublicFormat.Raw)


def signify(what, body):
    return f"untrusted comment: {what}\n{base64.b64encode(b'Ed' + keyid + body).decode()}\n".encode()


archive = targz([(ipkname, ipk, 0o644),
                 ("Packages.gz", gzip.compress(index, mtime=0), 0o644),
                 ("Packages.sig", signify(f"signed by key {keyid.hex()}", key.sign(index)), 0o644),
                 ("key.pub", signify(f"{NAME} {VERSION}", pub), 0o644),
                 ("keyid", keyid.hex().encode() + b"\n", 0o644)])
dist.mkdir(exist_ok=True)
(dist / ipkname).write_bytes(ipk)
(dist / f"{NAME}-setup.sh").write_bytes((here / "setup.sh").read_bytes() + archive)
print(ipkname, len(ipk), "bytes")
