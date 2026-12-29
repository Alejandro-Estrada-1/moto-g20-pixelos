# java17 kernel

`4.14.357-openela-java17`: Motorola's `RTAS31.68-66-3` kernel merged with an up-to-date `android-4.14` branch.

| File | Contents |
|---|---|
| `config-java17` | full configuration |
| `a17.fragment` | options added to the stock configuration |
| `build-kernel.sh` | builds `Image` and the in-tree modules |
| `build-modules.sh` | builds the external modules |
| `load-order.txt` | modules that go into `socko` |
| `modules/` | source of three modules that are not in the bundle |
| `patches/` | touch and camera fixes for the module source |

## Getting the source

**The full kernel source is in [android_kernel_motorola_java](https://github.com/Alejandro-Estrada-1/android_kernel_motorola_java).** The modules are in Releases:

```
git clone --depth=1 -b java-17 https://github.com/Alejandro-Estrada-1/android_kernel_motorola_java kernel
git clone -b main modules-java17-source.bundle modules
```

`kernel-java17-source.bundle`, also in Releases, only carries this project's own commits with their original history. To use it, first fetch the two public commits it is based on:

```
git init kernel && cd kernel
git fetch --depth=1 https://github.com/jonashofficial/android_kernel_motorola_sm6150 fdbb2a3d84b78da8d309062fafaa6ab2e4e0579a
git fetch --depth=1 https://github.com/Xtended-Devices/kernel_xiaomi_ginkgo 57e7c47daa1cae8cb8c1450ad359027bac68fb9b
git fetch ../kernel-java17-source.bundle java-17:java-17
git checkout java-17
```

The `modules` bundle has the camera, flash, FM, VDSP and sensor modules, adapted from Motorola, Realme and Teclast code. The others:

| Modules | Source |
|---|---|
| `mali_gondul`, `oreo_ili9882n`, `focaltech_touch`, `NVT_Touch` | [playingNothin/motorola_java_kernel_module-sources](https://github.com/playingNothin/motorola_java_kernel_module-sources), commit `2ad5f53f` |
| `fpc_fp` | [`modules/fpc_fp`](modules/fpc_fp), written for this project from the stock binary |
| `chipone_fp` | [`modules/chipone_fp`](modules/chipone_fp), based on code from [Motorola](https://github.com/MotorolaMobilityLLC) |
| `ssd20xx_ts` | [`modules/ssd20xx_ts`](modules/ssd20xx_ts), based on code from the [Realme C21Y](https://github.com/realme-kernel-opensource/realme_C21Y-AndroidR-kernel-source) |

The ones in the first row are also in Releases, in `public-modules-source.tar.xz`.

They all build the same way: `make -C kernel O=out M=<module folder> ... modules`, with the same variables `build-modules.sh` uses.

## Building

```
export CLANG=/path/to/clang-r383902b GCC=/path/to/aarch64-linux-android-4.9
./build-kernel.sh  kernel out
./build-modules.sh kernel out modules
```

> [!WARNING]
> These scripts are a portable version of the ones that were used. They have not been run again since they were adapted.

The released `Image` has the eMMC fix applied as a binary patch. The kernel repository has the same fix in C; compiling that file gives the same checks, but the whole kernel has not been rebuilt from it yet. Do not run `patch_emmc_kernel.py` on a kernel built from there.

The released `sprd_camera.ko` and `oreo_ili9882n.ko` also have their fixes applied as binary patches ([`patch_socko_v2.py`](../patches/patch_socko_v2.py)). The same fixes in C are in [`patches/`](patches). Apply them before building:

```
patch -d modules -p1 < moto-g20-pixelos/kernel/patches/sprd_camera-alloc-start.patch
tar -xJf public-modules-source.tar.xz
patch -d playingNothin-2ad5f53f -p1 < moto-g20-pixelos/kernel/patches/oreo_ili9882n-resume.patch
```

> [!NOTE]
> Both modules compile with these patches (checked with a newer clang than the release) and only the intended functions change, but modules built this way have not been tested on the phone. `patch_socko_v2.py` looks for the exact bytes of the released modules, so `build-socko.sh` stops if you give it rebuilt ones: remove that step in that case.

The published `Image` has the name of the build computer replaced ([`anonymize_kernel.py`](../patches/anonymize_kernel.py)).
