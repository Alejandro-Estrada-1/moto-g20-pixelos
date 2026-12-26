#!/usr/bin/env python3
"""Patch 32-bit Thumb-2 /vendor/lib/hw/android.hardware.audio@6.0-impl.so so
Device::{createOrUpdateAudioPatch,releaseAudioPatch,getAudioPort,setAudioPortConfig}
check for NULL audio_hw_device_t function pointers before calling `blx r?` and
cleanly return Result::NOT_SUPPORTED instead of crashing vendor.audio-hal with
SIGSEGV (pc=0x00000000) whenever a Bluetooth A2DP device connects on Android 17.

ELF .text LOAD: file_offset = vaddr - 0x1000.
"""
import struct
import sys

VADDR_TO_OFF = -0x1000

# (vaddr, expected_halfwords, new_halfwords, description)
PATCHES = [
    (
        0x156B6,
        [0x47B8, 0xB1E8, 0x4606, 0x4240, 0xF00C, 0xEE88],
        [0xB1D7, 0x47B8, 0xB1E0, 0x4606, 0xE00D, 0xBF00],
        "Device::createOrUpdateAudioPatch: cbz r7, 0x156ee (NOT_SUPPORTED)",
    ),
    (
        0x1576E,
        [0x4798, 0xB1D8, 0x4605, 0x4240, 0xF00C, 0xEE2C],
        [0xB1D3, 0x4798, 0xB1D0, 0x4605, 0xE00D, 0xBF00],
        "Device::releaseAudioPatch: cbz r3, 0x157a6 (NOT_SUPPORTED)",
    ),
    (
        0x15828,
        [0x4790, 0xB1D8, 0x4606, 0x4240, 0xF00C, 0xEDCE],
        [0xB1D2, 0x4790, 0xB1D0, 0x4606, 0xE00D, 0xBF00],
        "Device::getAudioPort: cbz r2, 0x15860 (NOT_SUPPORTED)",
    ),
    (
        0x159E2,
        [0x4790, 0x2600, 0xB338, 0x4605, 0x4240, 0xF00C, 0xECF0],
        [0xB1EA, 0x4790, 0x2600, 0xB330, 0x4605, 0xE00D, 0xBF00],
        "Device::setAudioPortConfig: cbz r2, 0x15a20 (NOT_SUPPORTED)",
    ),
]


def main():
    if len(sys.argv) != 3:
        sys.exit(f"Usage: {sys.argv[0]} <stock_audio6_impl.so> <out_audio6_impl.so>")
    src, dst = sys.argv[1], sys.argv[2]
    data = bytearray(open(src, "rb").read())

    for vaddr, exp, new, desc in PATCHES:
        off = vaddr + VADDR_TO_OFF
        cur = list(struct.unpack_from(f"<{len(exp)}H", data, off))
        if cur != exp:
            sys.exit(
                f"ERROR at vaddr 0x{vaddr:x} (off 0x{off:x}): expected {[hex(x) for x in exp]}, "
                f"got {[hex(x) for x in cur]} ({desc})"
            )
        struct.pack_into(f"<{len(new)}H", data, off, *new)
        print(f"Patched vaddr 0x{vaddr:x} (off 0x{off:x}): {desc}")

    with open(dst, "wb") as f:
        f.write(data)
    print(f"Wrote {dst} ({len(data)} bytes)")


if __name__ == "__main__":
    main()
