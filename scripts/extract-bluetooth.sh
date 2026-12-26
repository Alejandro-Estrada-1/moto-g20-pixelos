#!/bin/bash
# extract-bluetooth.sh system.img output.so: extracts libbluetooth_jni.so from the Bluetooth APEX.
set -euo pipefail
T2="$(mktemp -d "${TMPDIR:-/var/tmp}/bt.XXXXXX")"; trap 'rm -rf "$T2"' EXIT
debugfs -R "dump /system/apex/com.android.bt.apex $T2/a" "$1" 2>/dev/null
if unzip -l "$T2/a" | grep -q original_apex; then unzip -p "$T2/a" original_apex > "$T2/b"; mv "$T2/b" "$T2/a"; fi
unzip -p "$T2/a" apex_payload.img > "$T2/p"
case "$(dd if="$T2/p" bs=1 skip=1024 count=4 status=none | od -An -tx1 | tr -d ' \n')" in
e2e1f5e0) fsck.erofs --extract="$T2/x" --no-preserve "$T2/p" >/dev/null; cp "$T2/x/lib64/libbluetooth_jni.so" "$2" ;;
*) debugfs -R "dump /lib64/libbluetooth_jni.so $2" "$T2/p" 2>/dev/null ;;
esac
[ -s "$2" ] || { echo "STOP: could not extract libbluetooth_jni.so" >&2; exit 1; }
