#!/bin/bash
# construir-ota.sh gsi.img[.xz] version [url_base]: prepara una actualizacion para el telefono.
# Mete en la GSI los arreglos y su propia libbluetooth_jni.so corregida, la comprime y escribe ota.json.
# REV=n (1 por omision) suma n segundos a la fecha de compilacion: el actualizador del telefono
# solo ofrece sistemas con fecha mayor que la instalada.
# Se detiene si la GSI no sirve para este telefono o si algun parche ya no corresponde.
set -euo pipefail
. "$(dirname "$0")/comun.sh"
ocupa debugfs e2fsck resize2fs python3 xz sha256sum
[ $# -ge 2 ] || no "uso: $0 gsi.img[.xz] version [url_base]"
falta "$1"; V="$2"; URL="${3:-https://github.com/Alejandro-Estrada-1/moto-g20-pixelos/releases/download/$V}"
S="$T/system.img"
MAX=$((4 * 1024 * 1024 * 1024)) # phh-ota reserva exactamente 4 GiB

di "Preparando el sistema"
case "$1" in *.xz) xz -T0 -dc "$1" > "$S" ;; *) cp --reflink=auto --sparse=always "$1" "$S" ;; esac
if [ "$(od -An -tx4 -N4 "$S" | tr -d ' ')" = ed26ff3a ]; then ocupa simg2img; simg2img "$S" "$T/r"; mv "$T/r" "$S"; fi
prop() { debugfs -R "cat /system/build.prop" "$S" 2>/dev/null | sed -n "s/^$1=//p" | head -1; }
FECHA="$(prop ro.system.build.date.utc)"; PARCHE="$(prop ro.build.version.security_patch)"; ANDROID="$(prop ro.build.version.release)"
[ -n "$FECHA" ] && [ -n "$PARCHE" ] || no "no parece una GSI con ext4"
[ "$ANDROID" = 17 ] || no "es Android $ANDROID; los parches son para Android 17"
debugfs -R "stat /system/bin/phh-ota" "$S" 2>/dev/null | grep -q Inode: || no "la GSI no trae phh-ota: despues no podria actualizarse"
debugfs -R "stat /system/system_ext/apex/com.android.vndk.v30.apex" "$S" 2>/dev/null | grep -q Inode: || no "la GSI no trae VNDK 30, que usa el vendor de Android 11"

di "Parche de Bluetooth"
"$RAIZ/scripts/sacar-bluetooth.sh" "$S" "$T/bt"
python3 "$RAIZ/patches/parche_bluetooth.py" "$T/bt" "$T/bt2"
# Las GSI vienen con bloques compartidos y sin espacio: se separan y se agrandan.
TAM=$(($(stat -c %s "$S") + 160 * 1024 * 1024)); [ "$TAM" -le "$MAX" ] || TAM="$MAX"
truncate -s "$TAM" "$S"
e2fsck -fy "$S" >/dev/null 2>&1 || [ $? -le 1 ] || no "la GSI trae errores"
resize2fs "$S" >/dev/null 2>&1 || no "no se pudo agrandar la imagen"
e2fsck -fy -E unshare_blocks "$S" >/dev/null 2>&1 || [ $? -le 1 ] || no "no se pudieron separar los bloques"
debugfs -w -R "mkdir /system/etc/java-g20" "$S" >/dev/null 2>&1
debugfs -w -R 'ea_set /system/etc/java-g20 security.selinux "u:object_r:system_file:s0\000"' "$S" >/dev/null 2>&1
meter "$S" "$T/bt2" /system/etc/java-g20/libbluetooth_jni.so u:object_r:system_lib_file:s0
sed "s#@OTA_URL@#$OTA_URL#; s#@SCRIPT@#/system/etc/java-g20/java-g20.sh#" "$RAIZ/shim/java-g20.rc" > "$T/rc"
[ -z "${RC_EXTRA:-}" ] || cat "$RC_EXTRA" >> "$T/rc" # solo para pruebas en emulador
meter "$S" "$T/rc" /system/etc/init/phh-ota-java-g20.rc u:object_r:system_file:s0
meter "$S" "$RAIZ/shim/java-g20.sh" /system/etc/java-g20/java-g20.sh u:object_r:system_file:s0
FECHA=$((FECHA + ${REV:-1}))
debugfs -R "dump /system/build.prop $T/bp" "$S" 2>/dev/null
sed -i "s/^ro.system.build.date.utc=.*/ro.system.build.date.utc=$FECHA/" "$T/bp"
ETIQ="$(debugfs -R "ea_get /system/build.prop security.selinux" "$S" 2>/dev/null | sed -n 's/.*= "\(.*\)\\000"/\1/p')"
meter "$S" "$T/bp" /system/build.prop "$ETIQ" 0100600
[ "$(prop ro.system.build.date.utc)" = "$FECHA" ] || no "no se pudo cambiar la fecha"
e2fsck -fn "$S" >/dev/null 2>&1 || no "la imagen final trae errores"
[ "$(stat -c %s "$S")" -le "$MAX" ] || no "la imagen no cabe en 4 GiB"

[ -z "${SOLO_IMG:-}" ] || { mv "$S" "$SALIDA/system.img"; exit 0; }

di "Comprimiendo"
N="PixelOS_java-$V-system.img.xz"
xz -T0 -"${NIVEL_XZ:-6}" -c "$S" > "$SALIDA/$N"
python3 - "$SALIDA/ota.json" "$V" "$FECHA" "$PARCHE" "$URL/$N" "$SALIDA/$N" <<'P'
import hashlib, json, os, sys
sal, v, fecha, parche, url, arch = sys.argv[1:]
h = hashlib.sha256()
with open(arch, "rb") as f:
    while b := f.read(1 << 20):
        h.update(b)
# "name" es ro.build.flavor sin "-user": lo compara el actualizador del telefono.
json.dump({"version": f"PixelOS {v} (parche {parche})", "date": fecha, "security_patch": parche,
           "variants": [{"name": n, "size": str(os.path.getsize(arch)), "url": url, "sha256": h.hexdigest()}
                        for n in ("gsi", "pixelos_gsi", "generic_system")]}, open(sal, "w"), indent=2)
P
cat "$SALIDA/ota.json"; echo
