#!/bin/bash
# construir-socko.sh: socko.img = modulos del kernel java17 + bibliotecas corregidas de tu propio firmware.
set -euo pipefail
. "$(dirname "$0")/comun.sh"
ocupa clang debugfs e2fsck mkfs.ext4 avbtool python3 openssl
falta "$ENTRADA/vendor-stock.img" "$ENTRADA/system-gsi.img"; llave_avb
[ -d "$ENTRADA/modulos" ] || no "falta $ENTRADA/modulos"
P="$RAIZ/patches"; I="$T/socko.img"

di "Imagen vacia y modulos"
truncate -s 77320192 "$I"
mkfs.ext4 -qF -b 4096 -m 0 -O '^has_journal,^resize_inode,^flex_bg,^64bit,^metadata_csum' "$I"
printf 'u:object_r:vendor_file:s0\0' > "$T/raiz"; debugfs -w -R "ea_set -f $T/raiz / security.selinux" "$I" 2>/dev/null
while read -r m; do
    falta "$ENTRADA/modulos/$m.ko"; meter "$I" "$ENTRADA/modulos/$m.ko" "/$m.ko" u:object_r:vendor_file:s0
done < "$RAIZ/kernel/orden-de-carga.txt"
# El Wi-Fi va dentro del kernel; el vendor igual pide este modulo y sin el no enciende.
clang --target=aarch64-linux-gnu -O2 -fno-stack-protector -fno-pic -mcmodel=large -ffreestanding -c "$P/sprdwl_ng_stub.c" -o "$T/w.ko"
meter "$I" "$T/w.ko" /sprdwl_ng.ko u:object_r:vendor_file:s0

di "Parches"
python3 "$P/patch_socko_v2.py" "$I" "$T/2.img"; mv "$T/2.img" "$I"
debugfs -R "dump /lib64/egl/libGLES_mali.so $T/mali" "$ENTRADA/vendor-stock.img" 2>/dev/null
python3 "$P/patch_mali_yuv.py" "$T/mali" "$T/mali2"
meter "$I" "$T/mali2" /libGLES_mali.so u:object_r:same_process_hal_file:s0
debugfs -R "dump /lib/hw/android.hardware.audio@6.0-impl.so $T/audio" "$ENTRADA/vendor-stock.img" 2>/dev/null
python3 "$P/patch_audio6_nulls.py" "$T/audio" "$T/audio2"
meter "$I" "$T/audio2" /android.hardware.audio@6.0-impl.so u:object_r:vendor_file:s0
meter "$I" "$P/media_codecs_c2.xml" /media_codecs_c2.xml u:object_r:vendor_configs_file:s0
"$RAIZ/scripts/sacar-bluetooth.sh" "$ENTRADA/system-gsi.img" "$T/bt"
python3 "$P/parche_bluetooth.py" "$T/bt" "$T/bt2"
meter "$I" "$T/bt2" /libbluetooth_jni.so u:object_r:system_lib_file:s0

e2fsck -fn "$I" >/dev/null || no "sistema de archivos con errores"
avbtool add_hashtree_footer --image "$I" --partition_size 78643200 --partition_name socko --hash_algorithm sha1 \
    --do_not_generate_fec --key "$LLAVE" --algorithm SHA256_RSA4096 --rollback_index 1
mv "$I" "$SALIDA/socko.img"; sha256sum "$SALIDA/socko.img"
