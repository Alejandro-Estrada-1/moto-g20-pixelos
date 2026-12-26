#!/bin/bash
# construir-boot.sh [llave_adb.pub]: boot.img = kernel java17 corregido + ramdisk y dtb de Motorola + shim.
# Con una llave ADB hace una imagen PERSONAL (deja entrar a esa computadora): no la compartas.
set -euo pipefail
. "$(dirname "$0")/comun.sh"
ocupa clang ld.lld unpack_bootimg mkbootimg avbtool python3 openssl
ADB="${1:-}"; OUT="$SALIDA/boot.img"; [ -z "$ADB" ] || { falta "$ADB"; OUT="$SALIDA/boot-PERSONAL.img"; }
falta "$ENTRADA/boot-stock.img" "$ENTRADA/Image"; llave_avb

unpack_bootimg --boot_img "$ENTRADA/boot-stock.img" --out "$T/b" >/dev/null
python3 "$RAIZ/patches/patch_emmc_kernel.py" "$ENTRADA/Image" "$T/Image0"
python3 "$RAIZ/patches/anonimizar_kernel.py" "$T/Image0" "$T/Image"

python3 "$RAIZ/shim/generar.py" "$T/generado.h" "$OTA_URL" "$ADB"
CC=(clang --target=aarch64-linux-gnu -fuse-ld=lld -O2 -Wall -Werror -fno-stack-protector -ffreestanding -fno-builtin -nostdlib)
"${CC[@]}" -static -o "$T/init_wrap" "$RAIZ/shim/init_wrap.c"
# El enlazador guarda el nombre de salida: relativo, para que el resultado sea siempre identico.
(cd "$T" && "${CC[@]}" -fPIC -shared -I. -Wl,--version-script="$RAIZ/shim/libfixsocko.map" -o shim.so "$RAIZ/shim/libfixsocko.c")
externos="$(llvm-nm -u "$T/shim.so" | awk '$2 != "environ" {print $2}')"
[ -z "$externos" ] || no "el shim depende de simbolos externos: $externos"
python3 "$RAIZ/scripts/repack_ramdisk.py" "$T/b/ramdisk" "$T/init_wrap" "$T/shim.so" "$T/ramdisk"

mkbootimg --kernel "$T/Image" --ramdisk "$T/ramdisk" --dtb "$T/b/dtb" --header_version 2 --pagesize 2048 \
    --base 0 --kernel_offset 0x8000 --ramdisk_offset 0x5400000 --second_offset 0 --tags_offset 0x100 --dtb_offset 0x1f00000 \
    --os_version 11.0.0 --os_patch_level 2023-03 \
    --cmdline "console=ttyS1,115200n8 loglevel=7 ignore_loglevel buildvariant=user" -o "$OUT"
avbtool add_hash_footer --salt "$(printf java-g20 | sha256sum | cut -c1-64)" --image "$OUT" --partition_name boot --partition_size 67108864 \
    --algorithm SHA256_RSA4096 --key "$LLAVE" --rollback_index 1
sha256sum "$OUT"
