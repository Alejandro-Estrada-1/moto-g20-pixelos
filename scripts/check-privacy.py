#!/usr/bin/env python3
"""Looks for personal data in what is about to be published and fails if it finds any.

  check-privacy.py              checks the files git would upload
  check-privacy.py file...      checks those files, images included: it opens anything
                                compressed with gzip or xz (ramdisk, kernel headers) and
                                the objects inside git bundles

Your own patterns (serial number, IMEI, phone number...) go in .git/private-patterns, one
per line. That file is never uploaded.
"""
import lzma
import pathlib
import re
import struct
import subprocess
import sys
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
PATTERNS = [
    rb"QAAAA[A-Za-z0-9+/]{100}",          # ADB key
    rb"BEGIN [A-Z ]*PRIVATE KEY-----\n",  # private key
    rb"gh[pousr]_[A-Za-z0-9]{30}",        # GitHub token
]
private = ROOT / ".git/private-patterns"
if private.exists():
    PATTERNS += [x for x in private.read_bytes().split(b"\n") if x.strip()]
RE = re.compile(b"|".join(b"(?:" + p + b")" for p in PATTERNS))
LIMIT = 256 << 20


def bundle_objects(d):
    """Inflates every object of a git bundle (deltas keep their inserted text readable)."""
    i = d.index(b"\nPACK") + 1
    count = struct.unpack(">I", d[i + 8:i + 12])[0]
    i += 12
    for n in range(count):
        kind = d[i] >> 4 & 7
        while d[i] & 128:
            i += 1
        i += 1
        if kind == 7:  # delta against an object named by its hash
            i += 20
        elif kind == 6:  # delta against an earlier offset
            while d[i] & 128:
                i += 1
            i += 1
        z, out = zlib.decompressobj(), b""
        while not z.eof:
            if i >= len(d):
                raise ValueError("truncated git bundle")
            out += z.decompress(d[i:i + 65536])
            i += 65536
        i = min(i, len(d)) - len(z.unused_data)
        yield f" (git object {n})", out


def layers(d):
    yield "", d
    if d.startswith(b"# v") and b"git bundle\n" in d[:64]:
        yield from bundle_objects(d)
        return
    for m in re.finditer(rb"\x1f\x8b\x08|\xfd7zXZ\0", d):
        try:
            x = zlib.decompressobj(31) if d[m.start()] == 0x1F else lzma.LZMADecompressor()
            o = x.decompress(d[m.start():], LIMIT)
        except (zlib.error, lzma.LZMAError):
            continue
        if len(o) > 512:
            yield f" (compressed at {m.start():#x})", o


if len(sys.argv) > 1:
    files = [pathlib.Path(x) for x in sys.argv[1:]]
else:
    s = subprocess.run(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=ROOT, capture_output=True, check=True)
    files = [ROOT / x.decode() for x in s.stdout.split(b"\0") if x]
bad = 0
for f in files:
    if f.resolve() == pathlib.Path(__file__).resolve() or not f.is_file():
        continue
    for where, data in layers(f.read_bytes()):
        h = RE.findall(data)
        if h:
            bad = 1
            print(f"PERSONAL DATA in {f}{where}: {len(h)} match(es), e.g. {h[0][:8]!r}...")
print("Checked", len(files), "files:", "PERSONAL DATA FOUND" if bad else "no personal data")
sys.exit(bad)
