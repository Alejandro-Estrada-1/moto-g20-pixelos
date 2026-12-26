#!/bin/bash
# Downloads what is needed to talk to BROM mode from the original project and builds spd_dump.
# Not included in this repository: they belong to their authors and declare no license.
set -euo pipefail
. "$(dirname "$0")/common.sh"
need_tools curl unzip git make sha256sum; B="$ROOT/tools"; mkdir -p "$B"
curl -fL -o "$T/g20.zip" https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader/releases/download/1.72/ums512_Motorola_Moto_G20.zip
unzip -qo "$T/g20.zip" -d "$T/z"
for f in custom_exec_no_verify_3ee8.bin fdl1-dl.bin fdl2-dl.bin misc-wipe.bin; do
    r="$(find "$T/z" -name "$f" | head -1)"; [ -n "$r" ] || die "the package does not contain $f"; cp "$r" "$B/$f"
done
(cd "$B" && sha256sum --quiet -c) <<'S' || die "the downloaded files are not the tested ones"
3def40ed711d28233fd9c9a577558d2943fcda28638bb30307f0e6357f336ce1  custom_exec_no_verify_3ee8.bin
8b014ad156492415a94f29ef64269a5692436e5f8e8e576115c3ccd4bd284077  fdl1-dl.bin
ac64d0aef44010d33d731239574dc57b295ede85db18394b1c95354506c55380  fdl2-dl.bin
bd6b67e852d6072e6fb87040f2ac40216d5b661b7fa661e7024569ecf8ddb3a7  misc-wipe.bin
S
# The exact version that was tested on the phone; later ones changed how partitions are written.
git init -q "$T/s"
git -C "$T/s" fetch -q --depth 1 https://github.com/TomKing062/spreadtrum_flash f2fc779210d9e4b5ca1904c79a49cc5e114b58f3
git -C "$T/s" checkout -q FETCH_HEAD
make -C "$T/s" >/dev/null || die "could not build spd_dump (libusb-1.0 is required)"
cp "$T/s/spd_dump" "$B/"; echo "Done: $B"
