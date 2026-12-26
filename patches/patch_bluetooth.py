#!/usr/bin/env python3
"""Removes the call to bluetooth::shim::ACL_Flush from L2CA_FlushChannel in libbluetooth_jni.so.

After HCI Enhanced_Flush (0x0c5f) the Marlin3 controller holds back one ACL packet: AVDTP
START/SUSPEND do not go out until the next send, 15 s pass without a reply and A2DP audio
drops.

Symbols come from .gnu_debugdata, so this works on any build. Unless there is exactly one
call, it stops without writing anything.
"""
import lzma
import struct
import sys

FLUSH = b"_ZN9bluetooth4shim9ACL_FlushEt"
CHANNEL = b"_Z17L2CA_FlushChanneltt"
NOP = 0xD503201F


def sections(elf):
    assert elf[:5] == b"\x7fELF\x02", "not a 64-bit ELF"
    shoff, = struct.unpack_from("<Q", elf, 0x28)
    size, num, idx = struct.unpack_from("<HHH", elf, 0x3A)
    s = [struct.unpack_from("<IIQQQQIIQQ", elf, shoff + i * size) for i in range(num)]
    base = s[idx][4]
    return {elf[base + x[0]:elf.index(b"\0", base + x[0])].decode(): x for x in s}


def symbols(elf):
    sec = sections(elf)
    tab, strings = sec[".symtab"], sec[".strtab"]
    res = {}
    for off in range(tab[4], tab[4] + tab[5], 24):
        name, _, _, _, val, size = struct.unpack_from("<IBBHQQ", elf, off)
        start = strings[4] + name
        res[elf[start:elf.index(b"\0", start)]] = (val, size)
    return res


def main():
    if len(sys.argv) != 3:
        sys.exit(f"usage: {sys.argv[0]} original.so patched.so")
    d = bytearray(open(sys.argv[1], "rb").read())
    dbg = sections(d).get(".gnu_debugdata")
    if not dbg:
        sys.exit("STOP: the library has no .gnu_debugdata")
    sym = symbols(lzma.decompress(bytes(d[dbg[4]:dbg[4] + dbg[5]])))
    if FLUSH not in sym or CHANNEL not in sym:
        sys.exit("STOP: the expected Bluetooth symbols are missing")
    target, (start, size) = sym[FLUSH][0], sym[CHANNEL]

    # virtual address -> file offset
    phoff, = struct.unpack_from("<Q", d, 0x20)
    psize, pnum = struct.unpack_from("<HH", d, 0x36)
    delta = None
    for i in range(pnum):
        kind, _, off, va, _, fs = struct.unpack_from("<IIQQQQ", d, phoff + i * psize)
        if kind == 1 and va <= start < va + fs:
            delta = off - va
    if delta is None:
        sys.exit("STOP: the function is not in any segment")

    found = []
    for va in range(start, start + size, 4):
        w, = struct.unpack_from("<I", d, va + delta)
        if w >> 26 == 0x25:
            jump = w & 0x3FFFFFF
            jump -= (jump >> 25) << 26
            if va + jump * 4 == target:
                found.append(va + delta)
    if len(found) != 1:
        sys.exit(f"STOP: expected 1 call to ACL_Flush, found {len(found)}")
    struct.pack_into("<I", d, found[0], NOP)
    open(sys.argv[2], "wb").write(d)
    print(f"OK: call to ACL_Flush removed at {found[0]:#x}")


if __name__ == "__main__":
    main()
