#!/bin/bash
# brom.sh patches                 flashes boot and socko; keeps your data
# brom.sh install                 also flashes super and ERASES ALL DATA
# brom.sh rollback-ota            removes the installed update and returns to the base system; keeps data
#
# SLOT=b by default. Check yours first: adb shell getprop ro.boot.slot_suffix
# It never touches uboot, splloader, miscdata, the modem or NV/IMEI.
set -euo pipefail
. "$(dirname "$0")/common.sh"
H="$ROOT/tools"; SLOT="${SLOT:-b}"; IMG="${IMG:-$OUTPUT}"; LOG="$OUTPUT/brom.log"
[[ "$SLOT" = a || "$SLOT" = b ]] || die "SLOT must be a or b"
[ -x "$H/spd_dump" ] || die "run scripts/fetch-tools.sh first"
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/java-g20-brom.lock"; flock -n 9 || die "another BROM session is already open"

verify() { (cd "$IMG" && grep -E " [ *]?$1\$" SHA256SUMS | sha256sum --quiet -c -) || die "$1 does not match SHA256SUMS"; }
session() { # opens a BROM session and runs the given spd_dump commands
    echo "Turn the phone off and unplug the cable. Hold Vol+ and Vol- together, plug the cable in and release when the logo appears."
    local end=$((SECONDS + 1500)) d
    while [ $SECONDS -lt $end ]; do
        for d in /sys/bus/usb/devices/*; do
            if [ "$(cat "$d/idVendor" "$d/idProduct" "$d/bcdDevice" 2>/dev/null | tr -d '\n')" = 17824d000202 ]; then
                echo "BROM detected."
                (cd "$T" && "$H/spd_dump" --wait 15 --verbose 0 exec_addr 0x3ee8 fdl "$H/fdl1-dl.bin" 0x5500 \
                    fdl "$H/fdl2-dl.bin" 0x9efffe00 exec "$@") > "$LOG" 2>&1 || true
                return 0
            fi
        done
        sleep 0.1
    done
    die "BROM mode did not appear within 25 minutes"
}
written() { for p in "$@"; do grep -q "Write Part Done: $p" "$LOG" || { tail -20 "$LOG"; die "writing $p was not confirmed; do NOT reboot, run the command again"; }; echo "OK $p"; done; }

case "${1:-}" in
patches)
    need_files "$IMG/boot.img" "$IMG/socko.img" "$IMG/SHA256SUMS"; verify boot.img; verify socko.img
    session w "boot_$SLOT" "$IMG/boot.img" w "socko_$SLOT" "$IMG/socko.img" reset
    written "boot_$SLOT" "socko_$SLOT" ;;
install)
    need_files "$IMG/boot.img" "$IMG/socko.img" "$IMG/super.img" "$IMG/SHA256SUMS"; verify boot.img; verify socko.img
    read -rp "This ERASES ALL DATA on the phone. Type ERASE to continue: " r; [ "$r" = ERASE ] || die "cancelled"
    # metadata is written already formatted: if left empty, Android mounts it in memory and loses the encryption keys.
    truncate -s 16M "$T/metadata.img"; mkfs.ext4 -qF -b 4096 "$T/metadata.img"
    session w super "$IMG/super.img" w "boot_$SLOT" "$IMG/boot.img" w "socko_$SLOT" "$IMG/socko.img" \
        w metadata "$T/metadata.img" e userdata w misc "$H/misc-wipe.bin" reset
    written super "boot_$SLOT" "socko_$SLOT" metadata misc ;;
rollback-ota)
    session read_part metadata 0 0x1000000 "$T/metadata.img"
    [ -s "$T/metadata.img" ] || die "could not read metadata"
    cp "$T/metadata.img" "$OUTPUT/metadata-backup-PERSONAL.img"
    e2fsck -fy "$T/metadata.img" >/dev/null 2>&1 || [ $? -le 1 ] || die "metadata has errors; nothing was changed"
    for f in img ok attempts; do debugfs -w -R "rm /phh/$f" "$T/metadata.img" >/dev/null 2>&1; done
    echo "Enter BROM mode again to write it."
    session w metadata "$T/metadata.img" reset; written metadata ;;
*) sed -n '2,8p' "$0"; exit 1 ;;
esac
