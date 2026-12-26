#!/bin/bash
# build-super.sh: super.img for a clean install = GSI + system_ext and vendor from your firmware.
# It has no product: the GSI already includes one and both would not fit.
set -euo pipefail
. "$(dirname "$0")/common.sh"
need_tools lpmake; SLOT="${SLOT:-b}"; OTHER=a; [ "$SLOT" = b ] || OTHER=b
G="${1:-$INPUT/system-gsi.img}"; X="$INPUT/system_ext-stock.img"; V="$INPUT/vendor-stock.img"
need_files "$G" "$X" "$V"; sz() { stat -Lc %s "$1"; }
[ $(($(sz "$G") + $(sz "$X") + $(sz "$V"))) -le 5448400896 ] || die "does not fit in super"
lpmake --metadata-size 65536 --super-name super --metadata-slots 3 --device super:5452595200 \
    --group group_unisoc_a:0 --group group_unisoc_b:0 \
    --partition "system_$SLOT:readonly:$(sz "$G"):group_unisoc_$SLOT" --image "system_$SLOT=$G" \
    --partition "system_ext_$SLOT:readonly:$(sz "$X"):group_unisoc_$SLOT" --image "system_ext_$SLOT=$X" \
    --partition "vendor_$SLOT:readonly:$(sz "$V"):group_unisoc_$SLOT" --image "vendor_$SLOT=$V" \
    --partition "system_$OTHER:readonly:0:group_unisoc_$OTHER" --partition "system_ext_$OTHER:readonly:0:group_unisoc_$OTHER" \
    --partition "vendor_$OTHER:readonly:0:group_unisoc_$OTHER" --partition "product_$OTHER:readonly:0:group_unisoc_$OTHER" \
    --output "$OUTPUT/super.img" 2>&1 | grep -v "Invalid sparse file format" || true
[ "$(sz "$OUTPUT/super.img")" = 5452595200 ] || die "super.img has the wrong size"
echo "OK $OUTPUT/super.img"
