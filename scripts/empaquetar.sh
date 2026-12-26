#!/bin/bash
# empaquetar.sh version: junta en salida/version/ todo lo que va en Releases, con sus sumas.
# Antes: construir-boot.sh, construir-socko.sh y construir-ota.sh. No publica nada.
set -euo pipefail
. "$(dirname "$0")/comun.sh"
ocupa zip xz tar sha256sum
V="${1:?uso: $0 version}"; D="$SALIDA/$V"; N="PixelOS_java-$V"
falta "$SALIDA/boot.img" "$SALIDA/socko.img" "$SALIDA/ota.json" "$SALIDA/$N-system.img.xz" \
    "$ENTRADA/kernel-java17-fuente.bundle" "$ENTRADA/modulos-java17-fuente.bundle" "$ENTRADA/modulos-publicos-fuente.tar.xz"
mkdir -p "$D"
ln -f "$SALIDA/$N-system.img.xz" "$D/"; cp "$SALIDA"/{boot.img,socko.img,ota.json} "$ENTRADA"/{kernel,modulos}-java17-fuente.bundle "$ENTRADA/modulos-publicos-fuente.tar.xz" "$D/"

di "Kernel y modulos compilados"
python3 "$RAIZ/patches/anonimizar_kernel.py" "$ENTRADA/Image" "$T/Image"
xz -T0 -9 -c "$T/Image" > "$D/Image.xz"
tar -C "$ENTRADA/modulos/" --owner=0 --group=0 --numeric-owner --sort=name -cJf "$D/modulos-java17.tar.xz" .

di "Zip"
Z="$T/$N"; mkdir -p "$Z/salida"
cp "$SALIDA"/{boot.img,socko.img} "$Z/salida/"; (cd "$Z/salida" && sha256sum boot.img socko.img > SHA256SUMS)
(cd "$RAIZ" && git ls-files -z README.md LICENSE CHANGELOG.md scripts shim patches kernel docs ota | xargs -0 cp --parents -t "$Z")
rm -f "$D/$N-instalador.zip"; (cd "$T" && zip -qr9 "$D/$N-instalador.zip" "$N")

di "Revision"
for f in "$D"/*; do [ "$(stat -c %s "$f")" -lt 2147483648 ] || no "$(basename "$f") pasa de 2 GiB, el limite de GitHub"; done
# La imagen del sistema es la GSI publica mas archivos de este repositorio: se revisa aparte lo demas.
mapfile -t L < <(find "$D" -type f ! -name '*-system.img.xz')
"$RAIZ/scripts/revisar-privacidad.py" "${L[@]}"
(cd "$D" && rm -f SHA256SUMS && sha256sum -- * > "$T/s" && mv "$T/s" SHA256SUMS && cat SHA256SUMS)
