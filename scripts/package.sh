#!/bin/bash
# package.sh version: collects everything that goes into Releases in output/version/, with checksums.
# Run build-boot.sh, build-socko.sh and build-ota.sh first. It does not publish anything.
set -euo pipefail
. "$(dirname "$0")/common.sh"
need_tools zip xz tar sha256sum
V="${1:?usage: $0 version}"; D="$OUTPUT/$V"; N="PixelOS_java-$V"
need_files "$OUTPUT/boot.img" "$OUTPUT/socko.img" "$OUTPUT/ota.json" "$OUTPUT/$N-system.img.xz" \
    "$INPUT/kernel-java17-source.bundle" "$INPUT/modules-java17-source.bundle" "$INPUT/public-modules-source.tar.xz"
mkdir -p "$D"
ln -f "$OUTPUT/$N-system.img.xz" "$D/"; cp "$OUTPUT"/{boot.img,socko.img,ota.json} "$INPUT"/{kernel,modules}-java17-source.bundle "$INPUT/public-modules-source.tar.xz" "$D/"

say "Built kernel and modules"
python3 "$ROOT/patches/anonymize_kernel.py" "$INPUT/Image" "$T/Image"
xz -T0 -9 -c "$T/Image" > "$D/Image.xz"
tar -C "$INPUT/modules/" --owner=0 --group=0 --numeric-owner --sort=name -cJf "$D/modules-java17.tar.xz" .

say "Zip"
Z="$T/$N"; mkdir -p "$Z/output"
cp "$OUTPUT"/{boot.img,socko.img} "$Z/output/"; (cd "$Z/output" && sha256sum boot.img socko.img > SHA256SUMS)
(cd "$ROOT" && git ls-files -z README.md LICENSE CHANGELOG.md scripts shim patches kernel docs ota | xargs -0 cp --parents -t "$Z")
rm -f "$D/$N-installer.zip"; (cd "$T" && zip -qr9 "$D/$N-installer.zip" "$N")

say "Checks"
for f in "$D"/*; do [ "$(stat -c %s "$f")" -lt 2147483648 ] || die "$(basename "$f") is over 2 GiB, the GitHub limit"; done
# The system image is the public GSI plus files from this repository: check everything else.
mapfile -t L < <(find "$D" -type f ! -name '*-system.img.xz')
"$ROOT/scripts/check-privacy.py" "${L[@]}"
(cd "$D" && rm -f SHA256SUMS && sha256sum -- * > "$T/s" && mv "$T/s" SHA256SUMS && cat SHA256SUMS)
