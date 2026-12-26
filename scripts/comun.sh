# shellcheck shell=bash
# Se incluye desde los demas scripts.
RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENTRADA="${ENTRADA:-$RAIZ/entrada}" # firmware, GSI y kernel: ver docs/construir.md
SALIDA="${SALIDA:-$RAIZ/salida}"
OTA_URL="${OTA_URL:-https://raw.githubusercontent.com/Alejandro-Estrada-1/moto-g20-pixelos/main/ota/ota.json}"
mkdir -p "$SALIDA"
T="$(mktemp -d "${TMPDIR:-/var/tmp}/java-g20.XXXXXX")"
trap 'rm -rf "$T"' EXIT

no() { echo "ALTO: $*" >&2; exit 1; }
di() { printf '\n== %s\n' "$*"; }
falta() { for f in "$@"; do [ -f "$f" ] || no "falta $f (ver docs/construir.md)"; done; }
ocupa() { for p in "$@"; do command -v "$p" >/dev/null || no "falta el programa $p"; done; }

# Con el bootloader desbloqueado la firma no se comprueba, pero la imagen necesita una.
# Cada quien genera la suya; nunca se sube.
llave_avb() {
    LLAVE="${LLAVE_AVB:-$ENTRADA/avb.pem}"
    [ -f "$LLAVE" ] || (umask 077; openssl genrsa -out "$LLAVE" 4096 2>/dev/null)
}

# meter imagen archivo destino etiqueta_selinux [modo]
meter() {
    debugfs -w -R "rm $3" "$1" >/dev/null 2>&1 || true
    debugfs -w -R "write $2 $3" "$1" >/dev/null 2>&1
    for k in "mode ${5:-0100644}" "uid 0" "gid 0"; do debugfs -w -R "set_inode_field $3 $k" "$1" >/dev/null 2>&1; done
    debugfs -w -R "ea_set $3 security.selinux \"$4\\000\"" "$1" >/dev/null 2>&1
    debugfs -R "dump $3 $T/leido" "$1" >/dev/null 2>&1
    cmp -s "$T/leido" "$2" || no "no se pudo escribir $3"
    debugfs -R "ea_get $3 security.selinux" "$1" 2>/dev/null | grep -qF "$4" || no "etiqueta incorrecta en $3"
    rm -f "$T/leido"
}
