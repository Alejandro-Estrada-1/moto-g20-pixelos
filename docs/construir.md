# Reconstruir las imágenes

Hace falta Linux con `clang`, `lld`, `llvm`, `android-tools` o `mkbootimg` y `unpack_bootimg`, `avbtool`, `lpmake`, `e2fsprogs`, `xz`, `unzip`, `openssl` y Python 3.

## 1. Llenar `entrada/`

Esa carpeta nunca se sube. Los nombres deben ser exactos:

| Archivo | De dónde sale |
|---|---|
| `boot-stock.img` | `boot.img` del firmware `RTAS31.68-66-3` |
| `vendor-stock.img` | partición `vendor` del mismo firmware, en ext4 (no *sparse*) |
| `system_ext-stock.img` | partición `system_ext`, igual |
| `system-gsi.img` | GSI de Doze-off del 2026-12-07, descomprimida |
| `Image` | `Image.xz` de Releases, descomprimido, o el que compiles |
| `modulos/` | contenido de `modulos-java17.tar.xz`, o los que compiles |

Las particiones de un firmware *sparse* se convierten con `simg2img` y se separan con `lpunpack`.

SHA-256 de la GSI comprimida: `0cc780160506b009350428ea2d252e7e0001c282ce8ec9b249fd5918d8450bbc`

## 2. Construir

```
./scripts/construir-boot.sh     # salida/boot.img
./scripts/construir-socko.sh    # salida/socko.img
./scripts/construir-super.sh    # salida/super.img, solo para instalar desde cero
(cd salida && sha256sum *.img > SHA256SUMS)
```

> [!NOTE]
> Los parches binarios comprueban los bytes que van a cambiar y se detienen si no son los esperados. Con otro firmware fallarán a propósito.

La primera vez se crea `entrada/avb.pem` para firmar. Con el bootloader desbloqueado la firma no se verifica, así que los SHA-256 de tus imágenes no coincidirán con los publicados aunque el contenido sea el mismo.

## Imagen personal con ADB

`./scripts/construir-boot.sh ~/.android/adbkey.pub` crea `boot-PERSONAL.img`, que activa ADB en cada arranque y acepta tu computadora sin preguntar. Sirve cuando la pantalla no funciona.

> [!CAUTION]
> No la compartas: le daría a tu computadora acceso a cualquier teléfono que la use. Las imágenes publicadas no llevan ninguna llave.

## Kernel

Ver [kernel/LEEME.md](../kernel/LEEME.md).
