#!/bin/bash
# Baja del proyecto original lo necesario para hablar con el modo BROM y compila spd_dump.
# No se incluyen en este repositorio porque son de sus autores y no tienen licencia declarada.
set -euo pipefail
. "$(dirname "$0")/comun.sh"
ocupa curl unzip git make sha256sum; B="$RAIZ/herramientas"; mkdir -p "$B"
curl -fL -o "$T/g20.zip" https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader/releases/download/1.72/ums512_Motorola_Moto_G20.zip
unzip -qo "$T/g20.zip" -d "$T/z"
for f in fdl1-dl.bin fdl2-dl.bin misc-wipe.bin; do
    r="$(find "$T/z" -name "$f" | head -1)"; [ -n "$r" ] || no "el paquete no trae $f"; cp "$r" "$B/$f"
done
(cd "$B" && sha256sum --quiet -c) <<'S' || no "los archivos bajados no son los que se probaron"
8b014ad156492415a94f29ef64269a5692436e5f8e8e576115c3ccd4bd284077  fdl1-dl.bin
ac64d0aef44010d33d731239574dc57b295ede85db18394b1c95354506c55380  fdl2-dl.bin
bd6b67e852d6072e6fb87040f2ac40216d5b661b7fa661e7024569ecf8ddb3a7  misc-wipe.bin
S
git clone -q --depth 1 https://github.com/TomKing062/spreadtrum_flash "$T/s"
make -C "$T/s" >/dev/null || no "no se pudo compilar spd_dump (hace falta libusb-1.0)"
cp "$T/s/spd_dump" "$B/"; echo "Listo: $B"
