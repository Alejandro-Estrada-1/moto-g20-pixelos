#!/usr/bin/env python3
"""Aplica los 2 parches binarios de 4 bytes en kernel17/Image (4.14.357-openela-java17):
1. sprd_sdhc_card_busy (0x7a0824): tst w21, #0xf00000 -> tst w21, #0x100000
   Corrige la deteccion de busy en eMMC (solo DAT0=0, mientras DAT[3:1]=111).
2. sprd_sdhc_irq / irq_err_handle (0x79ec04): movk w20, #0x51<<16 -> #0x151<<16
   Anade SPRD_SDHC_BIT_INT_ERR_ACMD (0x01000000) para evitar spin-wait de 10M (1.1s) en CPU0.
"""
import hashlib
import sys

src = sys.argv[1]
dst = sys.argv[2]
data = bytearray(open(src, "rb").read())
assert len(data) == 23470096, f"Tamano inesperado: {len(data)}"

patches = [
    (0x7a0824, 0x720c0ebf, 0x720c02bf, "sprd_sdhc_card_busy DAT0 mask"),
    (0x79ec04, 0x72a00a34, 0x72a02a34, "sprd_sdhc_irq ERR_ACMD mask"),
]
for off, expected, patched, desc in patches:
    cur = int.from_bytes(data[off:off+4], "little")
    assert cur == expected, f"{desc} @{off:#x}: esperado {expected:#010x}, encontrado {cur:#010x}"
    data[off:off+4] = patched.to_bytes(4, "little")
    print(f"OK {desc} @{off:#x}: {expected:#010x} -> {patched:#010x}")

open(dst, "wb").write(data)
print("SHA256:", hashlib.sha256(data).hexdigest())
