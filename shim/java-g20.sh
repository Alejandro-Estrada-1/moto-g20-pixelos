#!/system/bin/sh
# Steps that need logic. java-g20.rc runs them as root in phhsu_daemon.
GSI_BASE=1796660149 # build that the libbluetooth_jni.so stored in socko was made for
STATE=/metadata/phh
READY=/dev/.phh-ota-slot  # copy being prepared since the last boot, a or b
DONE=/dev/.phh-ota-done   # it was written completely at least once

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
new-slot)
    # The updater app can start the same update twice, and phh-ota would then delete
    # the copy that is still being written, or even the one Android is running from.
    [ "$PHH_OTA_SLOT" = a ] && next=b || next=a
    # Until the new copy is complete, the next boot must use the running system.
    if [ -n "$PHH_OTA_SLOT" ]; then echo -n "$PHH_OTA_SLOT" > $STATE/img; else rm -f $STATE/img; fi
    writing() { ls -l /proc/[0-9]*/fd 2>/dev/null | grep -q -- '-> /dev/phh-ota'; }
    if [ "$(cat $READY 2>/dev/null)" = $next ] && [ -b /dev/phh-ota ] &&
        [ -e /data/gsi/phh/system_otaphh_$next.img ] && { [ ! -e $DONE ] || writing; }; then
        rm -f $DONE
        echo "java-g20: update already in progress, reusing copy $next" > /dev/kmsg
        exit 0
    fi
    rm -f $READY $DONE /dev/phh-ota
    if /system/bin/phh-ota new-slot && [ -b /dev/phh-ota ]; then
        echo -n $next > $READY
        echo "java-g20: update copy $next ready" > /dev/kmsg
    else
        rm -f /dev/phh-ota # so that the app reports the error
        echo "java-g20: could not prepare update copy $next" > /dev/kmsg
        exit 1
    fi
    ;;
switch-slot)
    # phh-ota alternates on every call; always point to the copy that was written.
    next=$(cat $READY 2>/dev/null)
    [ -n "$next" ] || { echo "java-g20: no update copy to switch to" > /dev/kmsg; exit 1; }
    mkdir -p -m 700 $STATE
    echo -n "$next" > $STATE/img
    touch $DONE
    sync
    echo "java-g20: next boot uses copy $next" > /dev/kmsg
    ;;
sim)
    # Motorola sets config_hotswapCapable=true; the GSI ships false and asks for a
    # reboot when the SIM changes. The overlay is stored in /data.
    cmd overlay list android | grep -q HotswapSim ||
        cmd overlay fabricate --target android --name HotswapSim android:bool/config_hotswapCapable 0x12 0xffffffff
    cmd overlay enable --user 0 com.android.shell:HotswapSim
    ;;
esac
