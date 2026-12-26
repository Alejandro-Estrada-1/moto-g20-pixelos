#!/system/bin/sh
# Pasos que necesitan logica. Los llama java-g20.rc como root en phhsu_daemon.
GSI_BASE=1796660149 # compilacion para la que se hizo la libbluetooth_jni.so de socko
EST=/metadata/phh

case "$1" in
bluetooth)
    # La biblioteca tiene que ser de la misma compilacion que el sistema: cada OTA
    # trae la suya. Sin una que corresponda se deja la original.
    if [ -f /system/etc/java-g20/libbluetooth_jni.so ]; then
        src=/system/etc/java-g20/libbluetooth_jni.so
    elif [ "$(getprop ro.system.build.version.incremental)" = "$GSI_BASE" ]; then
        src=/mnt/vendor/socko/libbluetooth_jni.so
    else
        echo "java-g20: sin parche de Bluetooth para este sistema" > /dev/kmsg
        exit 0
    fi
    mount -o bind "$src" /apex/com.android.bt/lib64/libbluetooth_jni.so
    echo "java-g20: Bluetooth desde $src rc=$?" > /dev/kmsg
    ;;
arranque-ok)
    # PHH_OTA_SLOT la pone init solo si de verdad arranco desde una actualizacion.
    if [ -n "$PHH_OTA_SLOT" ]; then
        echo -n "$PHH_OTA_SLOT" > $EST/ok
    else
        rm -f $EST/ok
    fi
    rm -f $EST/intentos
    sync
    echo "java-g20: arranque confirmado, sistema=${PHH_OTA_SLOT:-base}" > /dev/kmsg
    ;;
sim)
    # Motorola marca config_hotswapCapable=true; la GSI trae false y pide reiniciar
    # al cambiar la SIM. La superposicion queda guardada en /data.
    cmd overlay list android | grep -q HotswapSim ||
        cmd overlay fabricate --target android --name HotswapSim android:bool/config_hotswapCapable 0x12 0xffffffff
    cmd overlay enable --user 0 com.android.shell:HotswapSim
    ;;
esac
