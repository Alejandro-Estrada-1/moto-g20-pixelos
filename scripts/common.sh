# shellcheck shell=bash
# Included by the other scripts.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INPUT="${INPUT:-$ROOT/input}" # firmware, GSI and kernel: see docs/building.md
OUTPUT="${OUTPUT:-$ROOT/output}"
OTA_URL="${OTA_URL:-https://raw.githubusercontent.com/Alejandro-Estrada-1/moto-g20-pixelos/main/ota/ota.json}"
mkdir -p "$OUTPUT"
T="$(mktemp -d "${TMPDIR:-/var/tmp}/java-g20.XXXXXX")"
trap 'rm -rf "$T"' EXIT

die() { echo "STOP: $*" >&2; exit 1; }
say() { printf '\n== %s\n' "$*"; }
need_files() { for f in "$@"; do [ -f "$f" ] || die "missing $f (see docs/building.md)"; done; }
need_tools() { for p in "$@"; do command -v "$p" >/dev/null || die "missing program $p"; done; }

# With an unlocked bootloader the signature is not checked, but the image needs one.
# Everyone generates their own key; it is never uploaded.
avb_key() {
    KEY="${AVB_KEY:-$INPUT/avb.pem}"
    [ -f "$KEY" ] || (umask 077; openssl genrsa -out "$KEY" 4096 2>/dev/null)
}

# put image file target selinux_label [mode]
put() {
    debugfs -w -R "rm $3" "$1" >/dev/null 2>&1 || true
    debugfs -w -R "write $2 $3" "$1" >/dev/null 2>&1
    for k in "mode ${5:-0100644}" "uid 0" "gid 0"; do debugfs -w -R "set_inode_field $3 $k" "$1" >/dev/null 2>&1; done
    debugfs -w -R "ea_set $3 security.selinux \"$4\\000\"" "$1" >/dev/null 2>&1
    debugfs -R "dump $3 $T/readback" "$1" >/dev/null 2>&1
    cmp -s "$T/readback" "$2" || die "could not write $3"
    debugfs -R "ea_get $3 security.selinux" "$1" 2>/dev/null | grep -qF "$4" || die "wrong label on $3"
    rm -f "$T/readback"
}
