#!/usr/bin/env python3
"""anonymize_kernel.py Image output: removes the user@host the kernel was built on.

It appears in linux_banner and again inside kheaders.tar.xz (CONFIG_IKHEADERS). No size
or offset changes: the tar is recompressed and padded with zeros, which the xz format
allows. Not needed if you build with your own KBUILD_BUILD_USER/HOST.
"""
import lzma
import re
import sys


def clean(b):
    # banner: "(user@host) ("
    b = re.sub(rb"(?<=\()([\w.-]+)(@)([\w.-]+)(?=\) \()", lambda m: (b"java@java17" + b"-" * 80)[:len(m.group(0))], b)
    for k in (b"LINUX_COMPILE_BY", b"LINUX_COMPILE_HOST"):
        b = re.sub(rb'(?<=#define ' + k + rb' ")[^"]*(?=")', lambda m: (b"java17" + b"-" * 80)[:len(m.group(0))], b)
    return b


d = open(sys.argv[1], "rb").read()
out = bytearray(clean(d))
i = d.find(b"\xfd7zXZ\0")
if i >= 0:
    x = lzma.LZMADecompressor()
    tar = x.decompress(d[i:])
    size = len(d) - len(x.unused_data) - i
    new = lzma.compress(clean(tar), check=lzma.CHECK_CRC32, preset=9 | lzma.PRESET_EXTREME)
    if len(new) > size:
        sys.exit(f"STOP: the compressed headers grew by {len(new) - size} bytes")
    out[i:i + size] = new + b"\0" * (size - len(new))
assert len(out) == len(d)
open(sys.argv[2], "wb").write(out)
print("OK: kernel without build host name")
