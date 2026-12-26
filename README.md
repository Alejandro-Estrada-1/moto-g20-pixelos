# PixelOS 17 para el Moto G20 (java)

PixelOS 17 (Android 17) funcionando en el **Motorola Moto G20** (`java`, XT2128-1, Unisoc T700), un teléfono que Motorola dejó en Android 11.

Es una imagen genérica (GSI) más dos piezas propias: un kernel 4.14 preparado para Android 17 y un arranque que corrige, sin modificar el sistema, lo que la GSI no hace bien en este teléfono.

> [!NOTE]
> *English: PixelOS 17 GSI for the Motorola Moto G20 (Unisoc T700), with an Android 17-ready 4.14 kernel, all the fixes needed to make the hardware work, and in-phone updates that keep your data. Documentation is in Spanish.*

| | |
|---|---|
| **Dispositivo** | Motorola Moto G20 (`java`), XT2128-1 |
| **Android** | 17 (parche de seguridad 2026-11-01) |
| **Kernel** | Linux 4.14.357-openela-java17 |
| **Sistema** | [PixelOS 17.0 GSI de Doze-off](https://github.com/Doze-off/PixelOS_GSI_treble), 2026-12-07 |
| **Firmware necesario** | Motorola Android 11 `RTAS31.68-66-3` (vendor, módem y bootloader) |
| **SELinux** | Enforcing |
| **Estado** | Beta, probado en un solo teléfono |

## Qué funciona

Todo lo de esta tabla se probó en el teléfono real entre el 25 y el 26 de diciembre de 2026.

| Función | Estado | Cómo se probó |
|---|:---:|---|
| Arranque con SELinux Enforcing | Funciona | uso diario |
| Cifrado y datos que se conservan al reiniciar | Funciona | varios reinicios |
| Pantalla táctil | Funciona | uso diario, incluso tras apagar y encender la pantalla |
| Wi-Fi | Funciona | uso diario |
| Datos móviles (LTE) | Funciona | SIM con saldo |
| Llamadas: audio, altavoz y sensor de proximidad | Funciona | llamada completa |
| SMS, enviar y recibir | Funciona | SIM con saldo |
| Cambiar la SIM sin reiniciar | Funciona | la reconoce en unos 6 s |
| Bluetooth, música (A2DP) | Funciona | 11 inicios y 9 pausas sin fallos, 139 s seguidos |
| Cámara trasera, frontal y flash | Funciona | fotos |
| Video 1080p con codificador de hardware | Funciona | 24 fps |
| Linterna | Funciona | |
| Huella | Funciona | |
| Rotación de pantalla | Funciona | |
| GPS | Funciona | al aire libre y sin Wi-Fi: primera posición en 44 s, precisión media de 4.3 m |
| Compartir internet por Wi-Fi | Funciona | con datos móviles, otro teléfono conectado |
| microSD | Funciona | 16 GB, lectura de unos 50 MB/s |
| Cargar con el teléfono apagado | Funciona | se enciende solo, ver abajo |
| Batería en reposo | Funciona | de 90 % a 80 % en unas 8 h con ahorro de energía |
| Actualizar desde el teléfono sin borrar datos | En prueba | solo en emulador, ver [Actualizaciones](#actualizaciones) |

> [!NOTE]
> **Sin probar:** audífonos con cable, llamadas por Bluetooth, segunda SIM, radio FM, apps de banco o con DRM, compartir internet por USB o Bluetooth.

## Detalles conocidos

- **Private Compute Services se cierra solo.** Desactívalo: `adb shell pm disable-user --user 0 com.google.android.as.oss`
- **La cámara "1.2x" se ve en blanco y negro.** Es el sensor de profundidad de fábrica, no un lente.
- **Al conectar el cargador con el teléfono apagado, se enciende.** Antes de arrancar muestra un 0 % falso unos segundos.
- **Wi-Fi y zona Wi-Fi no funcionan a la vez.** Es un límite del vendor de Motorola; usa datos móviles.
- **`adb reboot bootloader` vuelve a Android** en lugar de entrar al bootloader.

> [!WARNING]
> Mete la microSD con el teléfono apagado: insertarla encendido falló una vez. Expúlsala siempre desde Ajustes antes de sacarla, o puedes perder archivos.

## Descargas

Todo está en [Releases](../../releases). Ningún archivo pasa de 2 GiB, así que no hace falta SourceForge.

| Archivo | Para qué |
|---|---|
| `PixelOS_java-<versión>-instalador.zip` | `boot.img`, `socko.img`, scripts y sumas |
| `PixelOS_java-<versión>-system.img.xz` | el sistema; también es lo que baja el actualizador del teléfono |
| `boot.img`, `socko.img` | los mismos del zip, sueltos |
| `kernel-java17-fuente.bundle`, `modulos-java17-fuente.bundle`, `modulos-publicos-fuente.tar.xz` | código fuente del kernel y de sus módulos |
| `modulos-java17.tar.xz`, `Image.xz` | kernel y módulos compilados, para reconstruir |
| `SHA256SUMS` | sumas de todos los archivos |

## Instalación

> [!CAUTION]
> Desbloquear el bootloader e instalar **borran todo el teléfono**, y un error en modo BROM puede dejarlo inservible. Haz un respaldo antes. Lo haces bajo tu propio riesgo.

Necesitas Linux, un cable USB conectado directo a la computadora, más de 50 % de batería y el bootloader desbloqueado.

1. **Desbloquea el bootloader.** En este modelo la opción de Android suele salir en gris. Se logró con [CVE-2022-38694_unlock_bootloader](https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader) (`ums512_Motorola_Moto_G20`). Sigue sus instrucciones: no se incluye aquí.
2. **Comprueba la ranura activa:** `adb shell getprop ro.boot.slot_suffix`. Los scripts usan `b`; si la tuya es `a`, antepón `SLOT=a`.
3. **Baja las herramientas:** `./scripts/bajar-herramientas.sh`
4. **Pon tu firmware en `entrada/`** y crea `super.img` como indica [docs/construir.md](docs/construir.md).
5. **Instala:** `./scripts/brom.sh instalar`. Con el teléfono apagado y sin cable, mantén **Vol+ y Vol− juntos**, conecta el cable y suelta cuando aparezca el logo.
6. El primer arranque tarda varios minutos.

> [!CAUTION]
> No vuelvas a bloquear el bootloader con esto instalado: el teléfono puede dejar de arrancar.

> [!WARNING]
> No grabes desde `fastbootd` si quieres conservar tus datos: las 4 veces que se intentó terminó en `init_user0_failed`. En modo BROM los datos se conservaron siempre.

> [!NOTE]
> Los pasos se probaron por separado. El script `instalar` completo todavía no se ha corrido de principio a fin en un teléfono.

### Solo actualizar los arreglos

`./scripts/brom.sh parches` graba `boot` y `socko`, y conserva tus datos.

## Actualizaciones

Ajustes → **TrebleDroid Settings** → **Updater**. Esa opción aparece sola con el `boot.img` de este proyecto. El teléfono baja el sistema nuevo, lo guarda en `/data` y arranca desde ahí en el siguiente reinicio. No borra datos ni necesita computadora, y ocupa 4 GB.

- **Si la actualización no arranca**, al cuarto encendido el teléfono regresa solo al sistema anterior. Si se queda congelado, apágalo manteniendo el botón de encendido y vuelve a prenderlo.
- **Para quitarla a mano:** en el menú del Updater, o con `./scripts/brom.sh regresar-ota` si no enciende.
> [!IMPORTANT]
> El parche de seguridad depende de Doze-off, porque cada actualización sale de su GSI. La más nueva es del 7 de diciembre y todavía trae el parche de noviembre.
>
> Un proceso automático revisa a diario si hay otra, le aplica los arreglos y la deja como versión preliminar. Los teléfonos no la ven hasta que alguien la prueba. El parche del vendor se queda en 2023-03-01, el último de Motorola.

Cómo funciona y qué se comprobó: [docs/actualizaciones.md](docs/actualizaciones.md).

## Los arreglos

| Problema | Causa | Solución |
|---|---|---|
| No arrancaba, se reiniciaba en bucle | el controlador eMMC confundía "ocupado" con "listo" e ignoraba un tipo de error | [`patch_emmc_kernel.py`](patches/patch_emmc_kernel.py) |
| Sin módulos: ni pantalla, ni cámara, ni huella | la GSI no monta la partición `socko` | [`java-g20.rc`](shim/java-g20.rc) |
| El táctil moría al apagar la pantalla | el módulo no se reactivaba y buscaba su firmware por otra vía | [`patch_socko_v2.py`](patches/patch_socko_v2.py) |
| La cámara se congelaba al cerrarla | el módulo esperaba un buffer que ya se había usado | [`patch_socko_v2.py`](patches/patch_socko_v2.py) |
| Wi-Fi no encendía | el controlador va dentro del kernel, pero el vendor exige cargarlo como módulo | [`sprdwl_ng_stub.c`](patches/sprdwl_ng_stub.c) |
| Colores rosas y verdes en cámara y video | la GPU no reconocía el espacio de color | [`patch_mali_yuv.py`](patches/patch_mali_yuv.py) |
| Videos verticales sin reproducir | el decodificador estaba limitado a 1280×1280 | [`media_codecs_c2.xml`](patches/media_codecs_c2.xml) |
| Video grabado a 8 fps | la GSI desactivaba el codificador de hardware | [`java-g20.rc`](shim/java-g20.rc) |
| El audio se caía al conectar Bluetooth | el HAL llamaba a funciones que no existen | [`patch_audio6_nulls.py`](patches/patch_audio6_nulls.py) |
| La música Bluetooth se cortaba al pausar | el chip atrasa un paquete después de `Enhanced_Flush` | [`parche_bluetooth.py`](patches/parche_bluetooth.py) |
| El chip Bluetooth se reiniciaba | faltaban permisos para despertarlo | [`java-g20.rc`](shim/java-g20.rc) |
| Pedía reiniciar al cambiar la SIM | la GSI no sabe que el teléfono lo admite en caliente | [`java-g20.sh`](shim/java-g20.sh) |
| Bucle de reinicios al cargar apagado | el programa de carga cree que no hay cargador | [`java-g20.rc`](shim/java-g20.rc) |

La historia completa está en [docs/proceso.md](docs/proceso.md).

## Reconstruir

[docs/construir.md](docs/construir.md) explica cómo obtener las mismas imágenes desde tu propio firmware.

## Licencia

[GPL-2.0](LICENSE) para lo escrito aquí: shim, scripts, parches y documentación. El kernel y sus módulos también son GPL-2.0.

> [!IMPORTANT]
> La licencia no cubre lo ajeno. `boot.img` y `socko.img` contienen partes del firmware de Motorola, Unisoc y Arm, y la GSI incluye apps de Google; todo eso sigue siendo de sus dueños. Este proyecto no tiene relación con Motorola, Google ni PixelOS.

## Créditos

Este proyecto une y corrige el trabajo de otras personas. Sin ellas no existiría:

| Quién | Qué se usa |
|---|---|
| [Doze-off](https://github.com/Doze-off/PixelOS_GSI_treble) | la GSI de PixelOS 17, que es el sistema completo, y sus actualizaciones |
| [PixelOS](https://github.com/PixelOS-AOSP) | la ROM en la que se basa esa GSI |
| [TrebleDroid](https://github.com/TrebleDroid) y [phhusson](https://github.com/phhusson) | compatibilidad de las GSI, app Treble y el mecanismo de actualización `phh-ota` |
| [TomKing062](https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader) | desbloqueo del bootloader y `spd_dump` |
| [ilyakurdyukov](https://github.com/ilyakurdyukov/spreadtrum_flash) | versión original de `spreadtrum_flash`, de donde sale `spd_dump` |
| [playingNothin](https://github.com/playingNothin/motorola_java_kernel_module-sources) | código de los módulos de GPU y táctil, y [árbol del dispositivo](https://github.com/playingNothin/java_motorola_device) que sirvió de referencia |
| [Motorola](https://github.com/MotorolaMobilityLLC/kernel-sprd) | código del kernel y de los módulos del Moto G20 |
| [jonashofficial](https://github.com/jonashofficial/android_kernel_motorola_sm6150), [PhoenixKernel](https://github.com/PhoenixKernel/linux) y [OpenELA](https://github.com/openela/kernel-lts) | rama 4.14 actualizada con lo que pide Android 17 |
| [Xtended-Devices](https://github.com/Xtended-Devices/kernel_xiaomi_ginkgo) | commits del kernel 4.14 que se usaron como base |
| [Realme](https://github.com/realme-kernel-opensource/realme_C21Y-AndroidR-kernel-source), [Hadenix](https://github.com/Hadenix/android_kernel_realme_ums512) y [Kernel114514](https://github.com/Kernel114514/android_kernel_teclast_sharkl5Pro-modules) | código de equipos con el mismo chip, base de los módulos de cámara, flash, FM y VDSP |
| [luizpaulo2005](https://github.com/luizpaulo2005/pixelos-hanoip) | el port de PixelOS 17 al Moto G60, referencia para el kernel y modelo para este repositorio |

Si falta alguien en esta lista, abre un issue.
