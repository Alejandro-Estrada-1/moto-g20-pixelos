#!/usr/bin/env python3
"""Patch a gzipped newc cpio ramdisk in-place, preserving every original entry's
exact uid/gid/mode/mtime/ino while replacing 'init' with init_wrap and adding
'system/lib64/libfixsocko.so'."""
import gzip
import os
import sys

def align4(n):
    return (n + 3) & ~3

def make_entry(name_bytes, data, mode, ino, uid=0, gid=0, mtime=0, nlink=1):
    namesize = len(name_bytes) + 1  # includes trailing NUL
    filesize = len(data)
    hdr = (
        f"070701"
        f"{ino:08X}"
        f"{mode:08X}"
        f"{uid:08X}"
        f"{gid:08X}"
        f"{nlink:08X}"
        f"{mtime:08X}"
        f"{filesize:08X}"
        f"{0:08X}"
        f"{0:08X}"
        f"{0:08X}"
        f"{0:08X}"
        f"{namesize:08X}"
        f"{0:08X}"
    ).encode("ascii")
    out = bytearray()
    out += hdr
    out += name_bytes + b"\x00"
    while len(out) % 4:
        out.append(0)
    out += data
    while len(out) % 4:
        out.append(0)
    return bytes(out)

def main():
    orig_gz, init_bin, so_bin, out_gz = sys.argv[1:5]
    raw = gzip.decompress(open(orig_gz, "rb").read())
    init_data = open(init_bin, "rb").read()
    so_data = open(so_bin, "rb").read()

    out = bytearray()
    pos = 0
    max_ino = 1
    replaced_init = False
    while pos < len(raw):
        assert raw[pos:pos+6] == b"070701", f"Bad cpio magic at {pos}: {raw[pos:pos+6]!r}"
        ino = int(raw[pos+6:pos+14], 16)
        filesize = int(raw[pos+54:pos+62], 16)
        namesize = int(raw[pos+94:pos+102], 16)
        if ino > max_ino:
            max_ino = ino
        name_start = pos + 110
        name_bytes = raw[name_start:name_start + namesize - 1]
        data_start = align4(name_start + namesize)
        next_pos = align4(data_start + filesize)

        if name_bytes == b"TRAILER!!!":
            # Insert libfixsocko.so just before TRAILER!!!
            out += make_entry(b"system/lib64/libfixsocko.so", so_data, 0o100644, max_ino + 1)
            out += raw[pos:next_pos]
            break
        elif name_bytes == b"init":
            out += make_entry(b"init", init_data, 0o100755, ino)
            replaced_init = True
        else:
            out += raw[pos:next_pos]
        pos = next_pos

    assert replaced_init, "Did not find 'init' entry in original ramdisk!"
    # sin fecha ni nombre, para que el resultado sea identico en cada compilacion
    with open(out_gz, "wb") as g, gzip.GzipFile("", "wb", 6, g, mtime=0) as f:
        f.write(out)
    print(f"OK: orig={len(raw)} B -> new={len(out)} B, gz={os.path.getsize(out_gz)} B")

if __name__ == "__main__":
    main()
