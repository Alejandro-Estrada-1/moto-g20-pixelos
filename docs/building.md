# Rebuilding the images

You need Linux with `clang`, `lld`, `llvm`, `android-tools` or `mkbootimg` and `unpack_bootimg`, `avbtool`, `lpmake`, `e2fsprogs`, `xz`, `unzip`, `openssl` and Python 3.

## 1. Fill `input/`

This folder is never uploaded. The names must match exactly:

| File | Where it comes from |
|---|---|
| `boot-stock.img` | `boot.img` from firmware `RTAS31.68-66-3` |
| `vendor-stock.img` | `vendor` partition from the same firmware, as ext4 (not sparse) |
| `system_ext-stock.img` | `system_ext` partition, same as above |
| `system-gsi.img` | Doze-off GSI from 2026-12-07, decompressed |
| `Image` | `Image.xz` from Releases, decompressed, or your own build |
| `modules/` | contents of `modules-java17.tar.xz`, or your own build |

Partitions from a sparse firmware are converted with `simg2img` and split with `lpunpack`.

SHA-256 of the compressed GSI: `0cc780160506b009350428ea2d252e7e0001c282ce8ec9b249fd5918d8450bbc`

## 2. Build

```
./scripts/build-boot.sh     # output/boot.img
./scripts/build-socko.sh    # output/socko.img
./scripts/build-super.sh    # output/super.img, only for a clean install
(cd output && sha256sum *.img > SHA256SUMS)
```

> [!NOTE]
> The binary patches check the bytes they are about to change and stop if they are not the expected ones. With any other firmware they fail on purpose.

The first run creates `input/avb.pem` to sign the images. With an unlocked bootloader the signature is not checked, so the SHA-256 of your images will not match the published ones even if the contents are the same.

## Personal image with ADB

`./scripts/build-boot.sh ~/.android/adbkey.pub` creates `boot-PERSONAL.img`, which enables ADB on every boot and accepts your computer without asking. It is useful when the screen does not work.

> [!CAUTION]
> Do not share it: it would give your computer access to any phone that uses it. The published images carry no key.

## Kernel

See [kernel/README.md](../kernel/README.md).
