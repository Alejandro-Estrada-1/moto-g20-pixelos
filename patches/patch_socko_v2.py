#!/usr/bin/env python3
"""Parchea oreo_ili9882n.ko y sprd_camera.ko dentro de una imagen socko ext4:
1. oreo_ili9882n.ko:
   a) ilitek_spi_probe (.text+0x262bc): fw_open = REQUEST_FIRMWARE (0) en vez de FILP_OPEN (1)
   b) ili_sleep_handler (.text+0x1560): case TP_RESUME salta a 0x12b4 (no sobreescribe tp_suspend=true)
   c) ili_sleep_handler (.text+0x1638): default salta a 0x1778 (no sobreescribe tp_suspend=true)
2. sprd_camera.ko:
   d) camcore_buffer_path_cfg (.text+0x14420..0x14454): restaura ch->alloc_start = 0 antes de
      wait_for_completion_interruptible(&ch->alloc_com) para PRE/VID (evita deadlock D-state en stream_off).
"""
import hashlib
import shutil
import struct
import sys

def patch_unique(buf, old_bytes, new_bytes, label):
    assert len(old_bytes) == len(new_bytes)
    pos = buf.find(old_bytes)
    assert pos >= 0, f"Patron no encontrado para {label}"
    assert buf.find(old_bytes, pos + 1) == -1, f"Multiples coincidencias para {label}"
    buf[pos:pos + len(new_bytes)] = new_bytes
    print(f"OK {label} @{pos:#x} ({len(new_bytes)} B)")
    return pos

src, dst = sys.argv[1], sys.argv[2]
shutil.copyfile(src, dst)
data = bytearray(open(dst, "rb").read())

# 1a. oreo_ili9882n.ko: ilitek_spi_probe fw_open = REQUEST_FIRMWARE
patch_unique(
    data,
    bytes.fromhex("09ed01b909a502b9090d093909c90a39"),
    bytes.fromhex("1fed01b909a502b9090d093909c90a39"),
    "oreo_ili9882n: fw_open=REQUEST_FIRMWARE",
)

# 1b. oreo_ili9882n.ko: ili_sleep_handler case TP_RESUME (0x1558..0x1564)
#   1550: cmp w20, #2 (71000a9f)
#   1554: b.ne 0x147c (54fff941)
#   1558: bl ili_resume_by_ddi (94000000)
#   155c: bl ili_irq_enable    (94000000)
#   1560: b 0x1768 (14000082) -> b 0x12b4 (17ffff55)
old_resume = struct.pack("<IIIII", 0x71000a9f, 0x54fff941, 0x94000000, 0x94000000, 0x14000082)
new_resume = struct.pack("<IIIII", 0x71000a9f, 0x54fff941, 0x94000000, 0x94000000, 0x17ffff55)
patch_unique(data, old_resume, new_resume, "oreo_ili9882n: ili_sleep_handler TP_RESUME -> b 0x12b4")

# 1c. oreo_ili9882n.ko: ili_sleep_handler default (0x1624..0x1638)
#   1624: mov w2, #0x20a (52804142)
#   1628: mov x1, x19    (aa1303e1)
#   162c: mov w3, w20    (2a1403e3)
#   1630: bl printk      (94000000)
#   1634: mov w19, #-22  (128002b3)
#   1638: b 0x176c (1400004d) -> b 0x1778 (14000050)
old_def = struct.pack("<IIIIII", 0x52804142, 0xaa1303e1, 0x2a1403e3, 0x94000000, 0x128002b3, 0x1400004d)
new_def = struct.pack("<IIIIII", 0x52804142, 0xaa1303e1, 0x2a1403e3, 0x94000000, 0x128002b3, 0x14000050)
patch_unique(data, old_def, new_def, "oreo_ili9882n: ili_sleep_handler default -> b 0x1778")

# 2. sprd_camera.ko: camcore_buffer_path_cfg (0x1441c..0x1445c)
#   Clear ch->alloc_start = 0 when PRE/VID consumes alloc_com (restores stock behavior lost in 1a5c835)
old_cam = struct.pack(
    "<16I",
    0x52804c08,  # 1441c: mov w8, #0x260
    0x9ba80028,  # 14420: umaddl x8, w1, w8, x0
    0xb9425908,  # 14424: ldr w8, [x8, #0x258]
    0x2a0103f4,  # 14428: mov w20, w1
    0xaa0003f3,  # 1442c: mov x19, x0
    0x34001b68,  # 14430: cbz w8, 0x1479c
    0xf9401a68,  # 14434: ldr x8, [x19, #0x30]
    0x2a1403f9,  # 14438: mov w25, w20
    0xf9423917,  # 1443c: ldr x23, [x8, #0x470]
    0x51000688,  # 14440: sub w8, w20, #1
    0x7100051f,  # 14444: cmp w8, #1
    0x54000468,  # 14448: b.hi 0x144d4
    0x52804c08,  # 1444c: mov w8, #0x260
    0x9b084f28,  # 14450: madd x8, x25, x8, x19
    0x91098100,  # 14454: add x0, x8, #0x260
    0x94000000,  # 14458: bl wait_for_completion_interruptible
)
new_cam = struct.pack(
    "<16I",
    0x52804c08,  # 1441c: mov w8, #0x260
    0x9ba80029,  # 14420: umaddl x9, w1, w8, x0
    0xb9425928,  # 14424: ldr w8, [x9, #0x258]
    0x2a0103f4,  # 14428: mov w20, w1
    0xaa0003f3,  # 1442c: mov x19, x0
    0x34001b68,  # 14430: cbz w8, 0x1479c
    0xf9401a68,  # 14434: ldr x8, [x19, #0x30]
    0x2a1403f9,  # 14438: mov w25, w20
    0xf9423917,  # 1443c: ldr x23, [x8, #0x470]
    0x51000688,  # 14440: sub w8, w20, #1
    0x7100051f,  # 14444: cmp w8, #1
    0x54000468,  # 14448: b.hi 0x144d4
    0xb902593f,  # 1444c: str wzr, [x9, #0x258]   (ch->alloc_start = 0)
    0x91098120,  # 14450: add x0, x9, #0x260      (&ch->alloc_com)
    0xd503201f,  # 14454: nop
    0x94000000,  # 14458: bl wait_for_completion_interruptible
)
patch_unique(data, old_cam, new_cam, "sprd_camera: camcore_buffer_path_cfg alloc_start=0")

open(dst, "wb").write(data)
print("SHA256 (pre-avb):", hashlib.sha256(data).hexdigest())
