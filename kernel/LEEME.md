# Kernel java17

`4.14.357-openela-java17`: el kernel de Motorola `RTAS31.68-66-3` unido a una rama `android-4.14` actualizada.

| Archivo | Contenido |
|---|---|
| `config-java17` | configuración completa |
| `a17.fragment` | opciones que se agregaron a la de fábrica |
| `compilar-kernel.sh` | compila `Image` y los módulos internos |
| `compilar-modulos.sh` | compila los módulos externos |
| `orden-de-carga.txt` | módulos que van en `socko` |

## Obtener el código

En Releases hay dos paquetes de git. El del kernel solo trae lo propio, y necesita dos commits públicos:

```
git init kernel && cd kernel
git fetch --depth=1 https://github.com/jonashofficial/android_kernel_motorola_sm6150 fdbb2a3d84b78da8d309062fafaa6ab2e4e0579a
git fetch --depth=1 https://github.com/Xtended-Devices/kernel_xiaomi_ginkgo 57e7c47daa1cae8cb8c1450ad359027bac68fb9b
git fetch ../kernel-java17-fuente.bundle java-17:java-17
git checkout java-17
cd .. && git clone modulos-java17-fuente.bundle modulos
```

El paquete `modulos` trae los de cámara, flash, FM, VDSP y sensores, adaptados a partir de código de Motorola, Realme y Teclast. Los demás:

| Módulos | Código |
|---|---|
| `mali_gondul`, `oreo_ili9882n`, `focaltech_touch`, `NVT_Touch` | [playingNothin/motorola_java_kernel_module-sources](https://github.com/playingNothin/motorola_java_kernel_module-sources), commit `2ad5f53f` |
| `fpc_fp` | [`modulos/fpc_fp`](modulos/fpc_fp), escrito para este proyecto a partir del binario de fábrica |
| `chipone_fp` | [`modulos/chipone_fp`](modulos/chipone_fp), basado en el código de [Motorola](https://github.com/MotorolaMobilityLLC) |
| `ssd20xx_ts` | [`modulos/ssd20xx_ts`](modulos/ssd20xx_ts), basado en el del [Realme C21Y](https://github.com/realme-kernel-opensource/realme_C21Y-AndroidR-kernel-source) |

Los de la primera fila también están en Releases, en `modulos-publicos-fuente.tar.xz`.

Se compilan igual: `make -C kernel O=salida M=<carpeta del módulo> ... modules`, con las mismas variables que usa `compilar-modulos.sh`.

## Compilar

```
export CLANG=/ruta/clang-r383902b GCC=/ruta/aarch64-linux-android-4.9
./compilar-kernel.sh  kernel salida
./compilar-modulos.sh kernel salida modulos
```

> [!WARNING]
> Los scripts son la versión portable de los que se usaron. No se han vuelto a ejecutar desde que se adaptaron.

Las correcciones de eMMC, táctil y cámara se aplicaron como parches binarios sobre lo ya compilado; aún no están en el código. Los parches describen el cambio exacto.

El `Image` publicado tiene reemplazado el nombre del equipo donde se compiló ([`anonimizar_kernel.py`](../patches/anonimizar_kernel.py)).
