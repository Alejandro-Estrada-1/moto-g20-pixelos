#!/system/bin/sh
# Steps that need logic. java-g20.rc runs them as root in phhsu_daemon.
GSI_BASE=1796660149 # build that the libbluetooth_jni.so stored in socko was made for
STATE=/metadata/phh

case "$1" in
bluetooth)
    # The library must come from the same build as the system, so every OTA carries
    # its own. Without a matching one, the original is left in place.
    if [ -f /system/etc/java-g20/libbluetooth_jni.so ]; then
        src=/system/etc/java-g20/libbluetooth_jni.so
    elif [ "$(getprop ro.system.build.version.incremental)" = "$GSI_BASE" ]; then
        src=/mnt/vendor/socko/libbluetooth_jni.so
    else
        echo "java-g20: no Bluetooth patch for this system" > /dev/kmsg
        exit 0
    fi
    mount -o bind "$src" /apex/com.android.bt/lib64/libbluetooth_jni.so
    echo "java-g20: Bluetooth from $src rc=$?" > /dev/kmsg
    ;;
boot-ok)
    # init only sets PHH_OTA_SLOT when it really booted from an update.
    if [ -n "$PHH_OTA_SLOT" ]; then
        echo -n "$PHH_OTA_SLOT" > $STATE/ok
    else
        rm -f $STATE/ok
    fi
    rm -f $STATE/attempts
    sync
    echo "java-g20: boot confirmed, system=${PHH_OTA_SLOT:-base}" > /dev/kmsg
    ;;
sim)
    # Motorola sets config_hotswapCapable=true; the GSI ships false and asks for a
    # reboot when the SIM changes. The overlay is stored in /data.
    cmd overlay list android | grep -q HotswapSim ||
        cmd overlay fabricate --target android --name HotswapSim android:bool/config_hotswapCapable 0x12 0xffffffff
    cmd overlay enable --user 0 com.android.shell:HotswapSim
    ;;
esac
