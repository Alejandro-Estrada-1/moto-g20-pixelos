#!/bin/bash
# construir-super.sh: super.img para una instalacion nueva = GSI + system_ext y vendor de tu firmware.
# No lleva product: la GSI ya lo trae y no cabrian los dos.
set -euo pipefail
. "$(dirname "$0")/comun.sh"
ocupa lpmake; SLOT="${SLOT:-b}"; OTRO=a; [ "$SLOT" = b ] || OTRO=b
G="${1:-$ENTRADA/system-gsi.img}"; X="$ENTRADA/system_ext-stock.img"; V="$ENTRADA/vendor-stock.img"
falta "$G" "$X" "$V"; sz() { stat -Lc %s "$1"; }
[ $(($(sz "$G") + $(sz "$X") + $(sz "$V"))) -le 5448400896 ] || no "no cabe en super"
lpmake --metadata-size 65536 --super-name super --metadata-slots 3 --device super:5452595200 \
    --group group_unisoc_a:0 --group group_unisoc_b:0 \
    --partition "system_$SLOT:readonly:$(sz "$G"):group_unisoc_$SLOT" --image "system_$SLOT=$G" \
    --partition "system_ext_$SLOT:readonly:$(sz "$X"):group_unisoc_$SLOT" --image "system_ext_$SLOT=$X" \
    --partition "vendor_$SLOT:readonly:$(sz "$V"):group_unisoc_$SLOT" --image "vendor_$SLOT=$V" \
    --partition "system_$OTRO:readonly:0:group_unisoc_$OTRO" --partition "system_ext_$OTRO:readonly:0:group_unisoc_$OTRO" \
    --partition "vendor_$OTRO:readonly:0:group_unisoc_$OTRO" --partition "product_$OTRO:readonly:0:group_unisoc_$OTRO" \
    --output "$SALIDA/super.img" 2>&1 | grep -v "Invalid sparse file format" || true
[ "$(sz "$SALIDA/super.img")" = 5452595200 ] || no "super.img quedo de otro tamano"
echo "OK $SALIDA/super.img"
