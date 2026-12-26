#!/bin/bash
# build-ota.sh gsi.img[.xz] version [base_url]: prepares an update for the phone.
# Puts the fixes and the matching patched libbluetooth_jni.so into the GSI, compresses it and writes ota.json.
# REV=n (default 1) adds n seconds to the build date: the phone's updater only offers
# systems dated later than the installed one.
# It stops if the GSI does not suit this phone or if a patch no longer applies.
set -euo pipefail
. "$(dirname "$0")/common.sh"
need_tools debugfs e2fsck resize2fs python3 xz sha256sum
[ $# -ge 2 ] || die "usage: $0 gsi.img[.xz] version [base_url]"
need_files "$1"; V="$2"; URL="${3:-https://github.com/Alejandro-Estrada-1/moto-g20-pixelos/releases/download/$V}"
S="$T/system.img"
MAX=$((4 * 1024 * 1024 * 1024)) # phh-ota reserves exactly 4 GiB

say "Preparing the system"
case "$1" in *.xz) xz -T0 -dc "$1" > "$S" ;; *) cp --reflink=auto --sparse=always "$1" "$S" ;; esac
if [ "$(od -An -tx4 -N4 "$S" | tr -d ' ')" = ed26ff3a ]; then need_tools simg2img; simg2img "$S" "$T/r"; mv "$T/r" "$S"; fi
prop() { debugfs -R "cat /system/build.prop" "$S" 2>/dev/null | sed -n "s/^$1=//p" | head -1; }
DATE="$(prop ro.system.build.date.utc)"; SPL="$(prop ro.build.version.security_patch)"; ANDROID="$(prop ro.build.version.release)"
[ -n "$DATE" ] && [ -n "$SPL" ] || die "this does not look like an ext4 GSI"
[ "$ANDROID" = 17 ] || die "this is Android $ANDROID; the patches are for Android 17"
debugfs -R "stat /system/bin/phh-ota" "$S" 2>/dev/null | grep -q Inode: || die "the GSI has no phh-ota: it could not be updated afterwards"
debugfs -R "stat /system/system_ext/apex/com.android.vndk.v30.apex" "$S" 2>/dev/null | grep -q Inode: || die "the GSI has no VNDK 30, which the Android 11 vendor uses"

say "Bluetooth patch"
"$ROOT/scripts/extract-bluetooth.sh" "$S" "$T/bt"
python3 "$ROOT/patches/patch_bluetooth.py" "$T/bt" "$T/bt2"
# GSIs come with shared blocks and no free space: unshare the blocks and grow the image.
SIZE=$(($(stat -c %s "$S") + 160 * 1024 * 1024)); [ "$SIZE" -le "$MAX" ] || SIZE="$MAX"
truncate -s "$SIZE" "$S"
e2fsck -fy "$S" >/dev/null 2>&1 || [ $? -le 1 ] || die "the GSI has errors"
resize2fs "$S" >/dev/null 2>&1 || die "could not grow the image"
e2fsck -fy -E unshare_blocks "$S" >/dev/null 2>&1 || [ $? -le 1 ] || die "could not unshare the blocks"
debugfs -w -R "mkdir /system/etc/java-g20" "$S" >/dev/null 2>&1
debugfs -w -R 'ea_set /system/etc/java-g20 security.selinux "u:object_r:system_file:s0\000"' "$S" >/dev/null 2>&1
put "$S" "$T/bt2" /system/etc/java-g20/libbluetooth_jni.so u:object_r:system_lib_file:s0
sed "s#@OTA_URL@#$OTA_URL#; s#@SCRIPT@#/system/etc/java-g20/java-g20.sh#" "$ROOT/shim/java-g20.rc" > "$T/rc"
[ -z "${RC_EXTRA:-}" ] || cat "$RC_EXTRA" >> "$T/rc" # emulator tests only
put "$S" "$T/rc" /system/etc/init/phh-ota-java-g20.rc u:object_r:system_file:s0
put "$S" "$ROOT/shim/java-g20.sh" /system/etc/java-g20/java-g20.sh u:object_r:system_file:s0
DATE=$((DATE + ${REV:-1}))
debugfs -R "dump /system/build.prop $T/bp" "$S" 2>/dev/null
sed -i "s/^ro.system.build.date.utc=.*/ro.system.build.date.utc=$DATE/" "$T/bp"
LABEL="$(debugfs -R "ea_get /system/build.prop security.selinux" "$S" 2>/dev/null | sed -n 's/.*= "\(.*\)\\000"/\1/p')"
put "$S" "$T/bp" /system/build.prop "$LABEL" 0100600
[ "$(prop ro.system.build.date.utc)" = "$DATE" ] || die "could not change the date"
e2fsck -fn "$S" >/dev/null 2>&1 || die "the final image has errors"
[ "$(stat -c %s "$S")" -le "$MAX" ] || die "the image does not fit in 4 GiB"

[ -z "${IMG_ONLY:-}" ] || { mv "$S" "$OUTPUT/system.img"; exit 0; }

say "Compressing"
N="PixelOS_java-$V-system.img.xz"
xz -T0 -"${XZ_LEVEL:-6}" -c "$S" > "$OUTPUT/$N"
python3 - "$OUTPUT/ota.json" "$V" "$DATE" "$SPL" "$URL/$N" "$OUTPUT/$N" <<'P'
import hashlib, json, os, sys
out, v, date, spl, url, path = sys.argv[1:]
h = hashlib.sha256()
with open(path, "rb") as f:
    while b := f.read(1 << 20):
        h.update(b)
# "name" is ro.build.flavor without "-user": the phone's updater compares it.
json.dump({"version": f"PixelOS {v} ({spl} patch)", "date": date, "security_patch": spl,
           "variants": [{"name": n, "size": str(os.path.getsize(path)), "url": url, "sha256": h.hexdigest()}
                        for n in ("gsi", "pixelos_gsi", "generic_system")]}, open(out, "w"), indent=2)
P
cat "$OUTPUT/ota.json"; echo
