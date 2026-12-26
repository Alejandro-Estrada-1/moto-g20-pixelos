#!/bin/bash
# build-boot.sh [adb_key.pub]: boot.img = fixed java17 kernel + Motorola ramdisk and dtb + shim.
# With an ADB key it makes a PERSONAL image (it lets that computer in): do not share it.
set -euo pipefail
. "$(dirname "$0")/common.sh"
need_tools clang ld.lld unpack_bootimg mkbootimg avbtool python3 openssl
ADB="${1:-}"; OUT="$OUTPUT/boot.img"; [ -z "$ADB" ] || { need_files "$ADB"; OUT="$OUTPUT/boot-PERSONAL.img"; }
need_files "$INPUT/boot-stock.img" "$INPUT/Image"; avb_key

unpack_bootimg --boot_img "$INPUT/boot-stock.img" --out "$T/b" >/dev/null
python3 "$ROOT/patches/patch_emmc_kernel.py" "$INPUT/Image" "$T/Image0"
python3 "$ROOT/patches/anonymize_kernel.py" "$T/Image0" "$T/Image"

python3 "$ROOT/shim/generate.py" "$T/generated.h" "$OTA_URL" "$ADB"
CC=(clang --target=aarch64-linux-gnu -fuse-ld=lld -O2 -Wall -Werror -fno-stack-protector -ffreestanding -fno-builtin -nostdlib)
"${CC[@]}" -static -o "$T/init_wrap" "$ROOT/shim/init_wrap.c"
# The linker stores the output name: keep it relative so every build gives the same result.
(cd "$T" && "${CC[@]}" -fPIC -shared -I. -Wl,--version-script="$ROOT/shim/libfixsocko.map" -o shim.so "$ROOT/shim/libfixsocko.c")
externals="$(llvm-nm -u "$T/shim.so" | awk '$2 != "environ" {print $2}')"
[ -z "$externals" ] || die "the shim depends on external symbols: $externals"
python3 "$ROOT/scripts/repack_ramdisk.py" "$T/b/ramdisk" "$T/init_wrap" "$T/shim.so" "$T/ramdisk"

mkbootimg --kernel "$T/Image" --ramdisk "$T/ramdisk" --dtb "$T/b/dtb" --header_version 2 --pagesize 2048 \
    --base 0 --kernel_offset 0x8000 --ramdisk_offset 0x5400000 --second_offset 0 --tags_offset 0x100 --dtb_offset 0x1f00000 \
    --os_version 11.0.0 --os_patch_level 2023-03 \
    --cmdline "console=ttyS1,115200n8 loglevel=7 ignore_loglevel buildvariant=user" -o "$OUT"
avbtool add_hash_footer --salt "$(printf java-g20 | sha256sum | cut -c1-64)" --image "$OUT" --partition_name boot --partition_size 67108864 \
    --algorithm SHA256_RSA4096 --key "$KEY" --rollback_index 1
sha256sum "$OUT"
