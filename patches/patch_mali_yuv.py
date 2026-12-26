#!/usr/bin/env python3
"""Patch 64-bit Mali EGL library (libGLES_mali.so) so YUV buffers arriving with
HAL_DATASPACE_UNKNOWN (standard=0, range=0) default to BT.601 Full Range (JFIF,
0x10001) instead of 0 (which disables Mali's YUV->RGB conversion and renders raw
R=Y, G=U, B=V cyan/pink output).

Recognized Android dataspaces (BT.709, BT.601, BT.2020, LIMITED, FULL) and all
RGB buffers remain 100% untouched.
"""
import struct
import sys

# File offsets == virtual addresses (.text LOAD at 0x74f000 -> 0x74f000)
PATCHES = [
    # 0x77dbb8: skip "Unrecognised Android dataspace standard: %d" log spam
    (0x77dbb8, 0xD0FFC541, 0x14000006, "b 0x77dbd0"),
    # 0x77dbd0: mov w22, wzr -> mov w22, #1 (BT.601)
    (0x77dbd0, 0x2A1F03F6, 0x52800036, "mov w22, #0x1"),
    # 0x77dc10: default unknown range to FULL (0x10000) -> 0x10001 (BT.601 Full / JFIF)
    (0x77dc10, 0xD0FFC541, 0x321002D6, "orr w22, w22, #0x10000"),
    # 0x77dc14: skip "Unrecognised Android dataspace range: %d" log spam -> b 0x77dc2c
    (0x77dc14, 0x9120FC21, 0x14000006, "b 0x77dc2c"),
]


def main():
    if len(sys.argv) != 3:
        sys.exit(f"Usage: {sys.argv[0]} <stock_libGLES_mali.so> <out_libGLES_mali.so>")
    src, dst = sys.argv[1], sys.argv[2]
    data = bytearray(open(src, "rb").read())

    for off, expected, new_val, desc in PATCHES:
        cur = struct.unpack_from("<I", data, off)[0]
        if cur != expected:
            sys.exit(
                f"ERROR at 0x{off:x}: expected 0x{expected:08x}, got 0x{cur:08x} ({desc})"
            )
        struct.pack_into("<I", data, off, new_val)
        print(f"Patched 0x{off:x}: 0x{expected:08x} -> 0x{new_val:08x} ({desc})")

    with open(dst, "wb") as f:
        f.write(data)
    print(f"Wrote {dst} ({len(data)} bytes)")


if __name__ == "__main__":
    main()
