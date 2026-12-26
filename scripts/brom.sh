#!/bin/bash
# brom.sh parches                 graba boot y socko; conserva tus datos
# brom.sh instalar                graba ademas super y BORRA TODOS LOS DATOS
# brom.sh regresar-ota            quita la actualizacion instalada y vuelve al sistema base; conserva datos
#
# SLOT=b por omision. Comprueba el tuyo antes: adb shell getprop ro.boot.slot_suffix
# Nunca toca uboot, splloader, miscdata, modem ni NV/IMEI.
set -euo pipefail
. "$(dirname "$0")/comun.sh"
H="$RAIZ/herramientas"; SLOT="${SLOT:-b}"; IMG="${IMG:-$SALIDA}"; LOG="$SALIDA/brom.log"
[[ "$SLOT" = a || "$SLOT" = b ]] || no "SLOT debe ser a o b"
[ -x "$H/spd_dump" ] || no "corre antes scripts/bajar-herramientas.sh"
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/java-g20-brom.lock"; flock -n 9 || no "ya hay otra sesion BROM abierta"

suma() { (cd "$IMG" && grep -E " [ *]?$1\$" SHA256SUMS | sha256sum --quiet -c -) || no "$1 no coincide con SHA256SUMS"; }
dentro() { # abre una sesion BROM y ejecuta los comandos de spd_dump que recibe
    echo "Apaga el telefono y desconecta el cable. Mantén Vol+ y Vol- juntos, conecta el cable y suelta al ver el logo."
    local fin=$((SECONDS + 1500)) d
    while [ $SECONDS -lt $fin ]; do
        for d in /sys/bus/usb/devices/*; do
            if [ "$(cat "$d/idVendor" "$d/idProduct" "$d/bcdDevice" 2>/dev/null | tr -d '\n')" = 17824d000202 ]; then
                echo "BROM detectado."
                (cd "$T" && "$H/spd_dump" --wait 15 --verbose 0 exec_addr 0x3ee8 fdl "$H/fdl1-dl.bin" 0x5500 \
                    fdl "$H/fdl2-dl.bin" 0x9efffe00 exec "$@") > "$LOG" 2>&1 || true
                return 0
            fi
        done
        sleep 0.1
    done
    no "no aparecio el modo BROM en 25 minutos"
}
escrito() { for p in "$@"; do grep -q "Write Part Done: $p" "$LOG" || { tail -20 "$LOG"; no "no se confirmo la escritura de $p; NO reinicies y repite el comando"; }; echo "OK $p"; done; }

case "${1:-}" in
parches)
    falta "$IMG/boot.img" "$IMG/socko.img" "$IMG/SHA256SUMS"; suma boot.img; suma socko.img
    dentro w "boot_$SLOT" "$IMG/boot.img" w "socko_$SLOT" "$IMG/socko.img" reset
    escrito "boot_$SLOT" "socko_$SLOT" ;;
instalar)
    falta "$IMG/boot.img" "$IMG/socko.img" "$IMG/super.img" "$IMG/SHA256SUMS"; suma boot.img; suma socko.img
    read -rp "Esto BORRA TODOS LOS DATOS del telefono. Escribe BORRAR para seguir: " r; [ "$r" = BORRAR ] || no "cancelado"
    # metadata va formateada: si queda vacia, Android la monta en memoria y pierde las llaves de cifrado.
    truncate -s 16M "$T/metadata.img"; mkfs.ext4 -qF -b 4096 "$T/metadata.img"
    dentro w super "$IMG/super.img" w "boot_$SLOT" "$IMG/boot.img" w "socko_$SLOT" "$IMG/socko.img" \
        w metadata "$T/metadata.img" e userdata w misc "$H/misc-wipe.bin" reset
    escrito super "boot_$SLOT" "socko_$SLOT" metadata misc ;;
regresar-ota)
    dentro read_part metadata 0 0x1000000 "$T/metadata.img"
    [ -s "$T/metadata.img" ] || no "no se pudo leer metadata"
    cp "$T/metadata.img" "$SALIDA/metadata-respaldo-PERSONAL.img"
    e2fsck -fy "$T/metadata.img" >/dev/null 2>&1 || [ $? -le 1 ] || no "metadata trae errores; no se cambio nada"
    for f in img ok intentos; do debugfs -w -R "rm /phh/$f" "$T/metadata.img" >/dev/null 2>&1; done
    echo "Repite la maniobra para grabarla."
    dentro w metadata "$T/metadata.img" reset; escrito metadata ;;
*) sed -n '2,8p' "$0"; exit 1 ;;
esac
