# Cómo se llegó hasta aquí

Resumen técnico del trabajo del 22 al 26 de diciembre de 2026, con los callejones sin salida que vale la pena no repetir.

## 1. Kernel

La GSI de Android 17 necesita funciones de eBPF y de sistema de archivos que el kernel 4.14 de Motorola no tiene. Se unió el código de Motorola con una rama `android-4.14` mantenida (4.14.357 de OpenELA, por el port del Moto G60) y se activaron las opciones de [`a17.fragment`](../kernel/a17.fragment). Los módulos externos (cámara, táctil, huella, GPU, VDSP, FM) se compilaron contra ese kernel y se compararon con los de fábrica.

Antes de tocar el teléfono se arrancó en QEMU con el vendor y el ramdisk originales, hasta Zygote.

## 2. Desbloqueo

`ro.boot.journey.customer=1` deja el desbloqueo OEM en gris para siempre. Se resolvió con CVE-2022-38694 en modo BROM. El U-Boot y el cargador originales se restauraron después.

El modo BROM de este modelo, que no estaba documentado: teléfono apagado y sin cable, **Vol+ y Vol− juntos**, conectar el USB y soltar al ver el logo.

## 3. Instalar

- `fastboot flash vbmeta_b` congela este U-Boot. No hace falta: desbloqueado no se verifica.
- `fastboot flash system_b` también se congeló. Se escribió `super` completo por BROM, a unos 20 MB/s.
- `product` se elimina porque no cabe junto con la GSI, que ya trae el suyo.

## 4. Pantalla sin imagen: `socko`

Los módulos están en la partición `socko`. El vendor la monta en `/mnt/vendor/socko` con verificación, y la GSI rechaza esa llave. Sin ella no hay GPU y `surfaceflinger` se reinicia sin parar.

No se podía cambiar el sistema sin perder las actualizaciones, así que nació el **shim**: `/init` se reemplaza por un programa mínimo que carga una biblioteca en el `init` de fábrica. Esa biblioteca intercepta el salto a la segunda etapa y agrega reglas a un `.rc` de la GSI con un montaje *bind*. No se escribe nada en `system` ni en `vendor`.

## 5. El bucle de E/S

El sistema se congelaba por minutos hasta que lo reiniciaba el watchdog. Primero se sospechó del cifrado de metadatos; quitarlo solo dejó el teléfono en el logo. La causa eran dos errores del controlador eMMC `sprd-sdhcr11`:

- `card_busy` miraba las 4 líneas de datos en vez de solo DAT0.
- La interrupción de error no incluía `ACMD`, y un núcleo esperaba 1.1 s cada vez.

Son 4 bytes cada uno: [`patch_emmc_kernel.py`](../patches/patch_emmc_kernel.py).

## 6. Datos que se perdían

- Borrar `metadata` sin formatearla hace que Android la monte en memoria. La llave de cifrado se pierde al reiniciar y aparece `init_user0_failed`. Hay que grabarla ya formateada en ext4; en el emulador se reproduce igual.
- Pasar por `fastbootd` y volver a Android terminó en ese mismo error 4 de 4 veces. No se encontró la causa exacta. Por BROM no ocurrió nunca.

## 7. Bluetooth

Tres fallos distintos daban el mismo síntoma, música que se corta:

1. El HAL de audio 6.0 llamaba punteros nulos al conectar una bocina.
2. SELinux impedía a `init` dar permiso sobre `/proc/bluetooth/sleep/btwrite`, y el chip Marlin3 no despertaba. Se resuelve ejecutando el cambio en el dominio `phhsu_daemon`.
3. Android manda `HCI Enhanced_Flush` 2 ms después de cada pausa. Desde entonces el chip entrega cada paquete con uno de atraso: la orden de reanudar no sale, pasan 15 s y se desconecta. Se vio en la captura HCI.

## 8. Detalles finales

- **Video a 8 fps:** la GSI fija `debug.stagefright.c2inputsurface=-1`, que descarta los codificadores OMX. Con `0` sube a 24 fps en 1080p.
- **SIM:** el módem siempre detectó el cambio en caliente; el aviso de reiniciar era de Android. Se corrige con una superposición de `config_hotswapCapable`.
- **Carga apagado:** `/vendor/bin/charge` apagaba el teléfono y el cable lo volvía a encender. `reboot,charger` arranca Android.

## Reglas que conviene respetar

> [!CAUTION]
> 1. Graba siempre por BROM.
> 2. No toques módem, `prodnv` ni NV: ahí vive el IMEI.
> 3. No grabes el PAC completo de otro teléfono.
> 4. No vuelvas a bloquear el bootloader.
