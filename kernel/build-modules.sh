#!/bin/bash
# build-modules.sh kernel_source kernel_output modules_source: builds the external socko
# modules (camera, flash, sensors, VDSP, FM) against the kernel that is already built.
# The rest (GPU, touch and other fingerprint readers) live elsewhere: see README.md.
set -euo pipefail
KS="$(realpath "$1")"; KO="$(realpath "$2")"; W="$(realpath "$3")"
: "${CLANG:?path to clang-r383902*}" "${GCC:?path to aarch64-linux-android-4.9}"
export PATH="$CLANG/bin:$GCC/bin:$PATH" LC_ALL=C
export BSP_BOARD_CAMERA_MODULE_ISP_VERSION=isp2.6 BSP_BOARD_CAMERA_MODULE_CSI_VERSION=receiver_r3p0 BSP_BOARD_CAMERA_MODULE_ISP_ADAPT_VERSION=sharkl5pro BSP_BOARD_CAMERA_MODULE_CPP_VERSION=lite_r6p0 BSP_BOARD_CAMERA_MODULE_FD_VERSION=fd2.0 BSP_BOARD_CAMERA_MODULE_DVFS=sharkl5pro BSP_BOARD_CAMERA_MODULE_VDSP_DEVICE=Cadence BSP_BOARD_UNISOC_WCN_SOCKET=sdio
declare -A D=([sprd_flash_drv]=camera/flash/flash_drv [flash_ic_ocp8137]=camera/flash/ocp8137 [flash_ic_sc2703]=camera/flash/sc2703s [sprd_sensor]=camera/sensor [mmdvfs]=camera/mmdvfs [sprd_cpp]=camera/cpp [sprd_camera]=camera/core [sprd_fd]=camera/fd [sprd_vdsp]=vdsp [sprd_fm]=fm/driver [tcs3430]=input/misc/tcs3430 [stmvl53l0]=input/misc/vl53L0 [microarray_fp]=input/fingerprint/microarray [synaptics_dsx_td4310]=input/synaptics_dsx_td4310 [flash_ic_aw3641]=camera/flash/aw3641)
one() {
    local m="$1" d="${D[$1]}" x="" e
    case "$m" in flash_ic_*|sprd_fd|sprd_camera)
        for e in camera/flash/flash_drv camera/sensor camera/core; do
            [ "$e" != "$d" ] && [ -f "$W/$e/Module.symvers" ] && x="$x $W/$e/Module.symvers"
        done ;;
    esac
    make -C "$KS" O="$KO" M="$W/$d" ARCH=arm64 CC=clang LD=ld.lld HOSTCC=gcc CLANG_TRIPLE=aarch64-linux-gnu- \
        CROSS_COMPILE=aarch64-linux-android- LOCALVERSION=-java17 KBUILD_EXTRA_SYMBOLS="$x" modules
}
# Some Kbuild files pick up every *.c, so leftovers from an earlier run would be linked twice.
find "$W" \( -name "*.mod.c" -o -name "*.mod.o" \) -delete
# Order matters: the camera uses symbols from the flash and sensor modules.
for m in sprd_flash_drv sprd_sensor mmdvfs sprd_cpp sprd_vdsp sprd_fm tcs3430 stmvl53l0 microarray_fp \
    synaptics_dsx_td4310 flash_ic_ocp8137 flash_ic_sc2703 flash_ic_aw3641 sprd_camera sprd_fd; do one "$m"; done
