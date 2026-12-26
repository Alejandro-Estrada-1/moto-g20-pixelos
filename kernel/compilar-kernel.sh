#!/bin/bash
# compilar-kernel.sh fuente salida: compila la rama java-17 (ver kernel/LEEME.md).
# Se probo con clang r383902 y GCC 4.9 de AOSP; CLANG y GCC apuntan a esas carpetas.
set -euo pipefail
S="$(realpath "$1")"; mkdir -p "$2"; O="$(realpath "$2")"; A="$(cd "$(dirname "$0")" && pwd)"
: "${CLANG:?ruta de clang-r383902*}" "${GCC:?ruta de aarch64-linux-android-4.9}"
export PATH="$CLANG/bin:$GCC/bin:$PATH" LC_ALL=C KBUILD_BUILD_USER=java KBUILD_BUILD_HOST=java17
M=(make -C "$S" O="$O" ARCH=arm64 CC=clang LD=ld.lld HOSTCC=gcc CLANG_TRIPLE=aarch64-linux-gnu- CROSS_COMPILE=aarch64-linux-android- LOCALVERSION=-java17)
# config-java17 = configuracion de fabrica (RTAS31.68-66-3) + a17.fragment
cp "$A/config-java17" "$O/.config"
"${M[@]}" olddefconfig
"${M[@]}" -j"$(nproc)" Image modules
echo "OK $O/arch/arm64/boot/Image"
