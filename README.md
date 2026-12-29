# PixelOS 17 for the Moto G20 (java)

PixelOS 17 (Android 17) running on the **Motorola Moto G20** (`java`, XT2128-1, Unisoc T700), a phone Motorola left on Android 11.

It is a generic system image (GSI) plus two pieces of our own: a 4.14 kernel made ready for Android 17, and a boot image that corrects, without modifying the system, what the GSI does not get right on this phone.

| | |
|---|---|
| **Device** | Motorola Moto G20 (`java`), XT2128-1 |
| **Android** | 17 (security patch 2026-11-01) |
| **Kernel** | Linux 4.14.357-openela-java17 ([full source](https://github.com/Alejandro-Estrada-1/android_kernel_motorola_java)) |
| **System** | [PixelOS 17.0 GSI by Doze-off](https://github.com/Doze-off/PixelOS_GSI_treble), 2026-12-07 |
| **Required firmware** | Motorola Android 11 `RTAS31.68-66-3` (vendor, modem and bootloader) |
| **SELinux** | Enforcing |
| **Status** | Beta, tested on a single phone |

## What works

Everything marked "Works" was tested on the real phone on 25 and 26 December 2026.

| Feature | Status | How it was tested |
|---|:---:|---|
| Boot with SELinux Enforcing | Works | daily use |
| Encryption, and data kept across reboots | Works | several reboots |
| Touchscreen | Works | daily use, including after turning the screen off and on |
| Wi-Fi | Works | daily use |
| Mobile data (LTE) | Works | SIM with credit |
| Calls: audio, speaker and proximity sensor | Works | full call |
| SMS, sending and receiving | Works | SIM with credit |
| Changing the SIM without rebooting | Works | detected in about 6 s |
| Bluetooth music (A2DP) | Works | 11 starts and 9 pauses without failures, 139 s in a row |
| Rear camera, front camera and flash | Works | photos |
| 1080p video with the hardware encoder | Works | 24 fps |
| Flashlight | Works | |
| Fingerprint reader | Works | |
| Screen rotation | Works | |
| GPS | Works | outdoors and without Wi-Fi: first fix in 44 s, 4.3 m average accuracy |
| Wi-Fi hotspot | Works | over mobile data, with another phone connected |
| microSD | Works | 16 GB, reading at about 50 MB/s |
| Charging while turned off | Works | the phone turns itself on, see below |
| Standby battery | Works | from 90% to 80% in about 8 h with battery saver |
| Updating from the phone without erasing data | Works | see [Updates](#updates) |

> [!NOTE]
> **Not tested:** wired headphones, calls over Bluetooth, second SIM, FM radio, banking or DRM apps, USB or Bluetooth tethering.

## Known quirks

- **Private Compute Services keeps closing.** Disable it: `adb shell pm disable-user --user 0 com.google.android.as.oss`
- **The "1.2x" camera is black and white.** It is the stock depth sensor, not a lens.
- **Plugging in the charger while the phone is off turns it on.** It shows a false 0% for a few seconds before booting.
- **Wi-Fi and hotspot do not work at the same time.** This is a limit of Motorola's vendor; use mobile data.
- **`adb reboot bootloader` returns to Android** instead of entering the bootloader.

> [!WARNING]
> Insert the microSD with the phone turned off: inserting it while on failed once. Always eject it from Settings before removing it, or you may lose files.

## Downloads

Everything is in [Releases](../../releases). No file is larger than 2 GiB, so SourceForge is not needed.

| File | Purpose |
|---|---|
| `PixelOS_java-<version>-installer.zip` | `boot.img`, `socko.img`, scripts and checksums |
| `PixelOS_java-<version>-system.img.xz` | the system; also what the phone's updater downloads |
| `boot.img`, `socko.img` | the same ones from the zip, on their own |
| `modules-java17-source.bundle`, `public-modules-source.tar.xz` | source code of the modules; the kernel is in [its own repository](https://github.com/Alejandro-Estrada-1/android_kernel_motorola_java) |
| `kernel-java17-source.bundle` | only this project's kernel commits, not the full source |
| `modules-java17.tar.xz`, `Image.xz` | built kernel and modules, for rebuilding |
| `SHA256SUMS` | checksums of every file |

## Installation

> [!CAUTION]
> Unlocking the bootloader and installing **erase the whole phone**, and a mistake in BROM mode can leave it unusable. Make a backup first. You do this at your own risk.

You need Linux, a USB cable plugged straight into the computer, more than 50% battery and an unlocked bootloader.

1. **Unlock the bootloader.** On this model the Android option is usually greyed out. It was done with [CVE-2022-38694_unlock_bootloader](https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader) (`ums512_Motorola_Moto_G20`). Follow its instructions: it is not included here.
2. **Check the active slot:** `adb shell getprop ro.boot.slot_suffix`. The scripts use `b`; if yours is `a`, prefix the commands with `SLOT=a`.
3. **Download the tools:** `./scripts/fetch-tools.sh`
   Then let your user talk to the phone in BROM mode:
   ```
   echo 'SUBSYSTEM=="usb", ATTR{idVendor}=="1782", ATTR{idProduct}=="4d00", MODE="0666"' | sudo tee /etc/udev/rules.d/99-sprd.rules
   sudo udevadm control --reload
   ```
4. **Put your firmware in `input/`** and create `super.img` as described in [docs/building.md](docs/building.md).
5. **Install:** `./scripts/brom.sh install`. With the phone off and unplugged, hold **Vol+ and Vol− together**, plug in the cable and release when the logo appears.
6. The first boot takes several minutes.

> [!CAUTION]
> Do not lock the bootloader again with this installed: the phone may stop booting.

> [!WARNING]
> Do not flash from `fastbootd` if you want to keep your data: all 4 attempts ended in `init_user0_failed`. Data was always kept when flashing in BROM mode.

> [!TIP]
> If a battery symbol or 0% shows up, the phone did not enter BROM mode: unplug it and try again, holding both buttons firmly for a few seconds before and after plugging it in. After a failed session, let Android boot completely before the next attempt, or the phone will stay in the old session.

> [!NOTE]
> `brom.sh patches` was tested on the phone. The full `install` command has not been run from start to finish yet.

### Updating only the fixes

`./scripts/brom.sh patches` flashes `boot` and `socko`, and keeps your data.

## Updates

Settings → **TrebleDroid Settings** → **Updater**. That option shows up on its own with this project's `boot.img`. The phone downloads the new system, stores it in `/data` and boots from there on the next restart. It does not erase data or need a computer, and it takes up 4 GB.

- **While it installs**, tap the update button once and stay on that screen, about 10 minutes. If you leave it, the app may close at the end.
- **If the update does not boot**, the phone returns to the previous system on its own the fourth time it is turned on. If it freezes, hold the power button to turn it off, then turn it on again.
- **To remove it by hand:** use the Updater menu, or `./scripts/brom.sh rollback-ota` if the phone does not start.

> [!IMPORTANT]
> The security patch depends on Doze-off, because every update is built from their GSI. The latest one is from 7 December and still carries the November patch.
>
> An automated job checks daily for a new one, applies the fixes and leaves it as a prerelease. Phones do not see it until someone has tested it. The vendor patch stays at 2023-03-01, the last one from Motorola.

How it works and what was checked: [docs/updates.md](docs/updates.md).

## The fixes

| Problem | Cause | Solution |
|---|---|---|
| Would not boot, kept restarting | the eMMC driver mistook "busy" for "ready" and ignored one type of error | [`patch_emmc_kernel.py`](patches/patch_emmc_kernel.py) |
| No modules: no display, camera or fingerprint reader | the GSI does not mount the `socko` partition | [`java-g20.rc`](shim/java-g20.rc) |
| Touch died when the screen turned off | the module did not wake up again and looked for its firmware the wrong way | [`patch_socko_v2.py`](patches/patch_socko_v2.py), [source](kernel/patches/oreo_ili9882n-resume.patch) |
| The camera froze when closed | the module waited for a buffer that had already been used | [`patch_socko_v2.py`](patches/patch_socko_v2.py), [source](kernel/patches/sprd_camera-alloc-start.patch) |
| Wi-Fi would not turn on | the driver is built into the kernel, but the vendor insists on loading it as a module | [`sprdwl_ng_stub.c`](patches/sprdwl_ng_stub.c) |
| Pink and green colours in camera and video | the GPU did not recognise the colour space | [`patch_mali_yuv.py`](patches/patch_mali_yuv.py) |
| Vertical videos would not play | the decoder was limited to 1280×1280 | [`media_codecs_c2.xml`](patches/media_codecs_c2.xml) |
| Video recorded at 8 fps | the GSI disabled the hardware encoder | [`java-g20.rc`](shim/java-g20.rc) |
| Audio crashed when connecting Bluetooth | the HAL called functions that do not exist | [`patch_audio6_nulls.py`](patches/patch_audio6_nulls.py) |
| Bluetooth music cut out after pausing | the chip holds back one packet after `Enhanced_Flush` | [`patch_bluetooth.py`](patches/patch_bluetooth.py) |
| The Bluetooth chip kept restarting | it lacked the permissions to be woken up | [`java-g20.rc`](shim/java-g20.rc) |
| Asked for a reboot when changing the SIM | the GSI does not know the phone supports hot swapping | [`java-g20.sh`](shim/java-g20.sh) |
| Reboot loop when charging while off | the charging program thinks there is no charger | [`java-g20.rc`](shim/java-g20.rc) |

The full story is in [docs/process.md](docs/process.md).

## Rebuilding

[docs/building.md](docs/building.md) explains how to get the same images from your own firmware.

## License

[GPL-2.0](LICENSE) for what was written here: shim, scripts, patches and documentation. The kernel and its modules are GPL-2.0 as well.

> [!IMPORTANT]
> The license does not cover third-party work. `boot.img` and `socko.img` contain parts of the Motorola, Unisoc and Arm firmware, and the GSI includes Google apps; all of that still belongs to its owners. This project is not affiliated with Motorola, Google or PixelOS.

## Credits

This project brings together and fixes other people's work. It would not exist without them:

| Who | What is used |
|---|---|
| [Doze-off](https://github.com/Doze-off/PixelOS_GSI_treble) | the PixelOS 17 GSI, which is the whole system, and its updates |
| [PixelOS](https://github.com/PixelOS-AOSP) | the ROM that GSI is based on |
| [TrebleDroid](https://github.com/TrebleDroid) and [phhusson](https://github.com/phhusson) | GSI compatibility, the Treble app and the `phh-ota` update mechanism |
| [TomKing062](https://github.com/TomKing062/CVE-2022-38694_unlock_bootloader) | bootloader unlock and `spd_dump` |
| [ilyakurdyukov](https://github.com/ilyakurdyukov/spreadtrum_flash) | original version of `spreadtrum_flash`, where `spd_dump` comes from |
| [playingNothin](https://github.com/playingNothin/motorola_java_kernel_module-sources) | source of the GPU and touch modules, and the [device tree](https://github.com/playingNothin/java_motorola_device) used as a reference |
| [Motorola](https://github.com/MotorolaMobilityLLC/kernel-sprd) | source of the Moto G20 kernel and modules |
| [jonashofficial](https://github.com/jonashofficial/android_kernel_motorola_sm6150), [PhoenixKernel](https://github.com/PhoenixKernel/linux) and [OpenELA](https://github.com/openela/kernel-lts) | up-to-date 4.14 branch with what Android 17 requires |
| [Xtended-Devices](https://github.com/Xtended-Devices/kernel_xiaomi_ginkgo) | 4.14 kernel commits used as a base |
| [Realme](https://github.com/realme-kernel-opensource/realme_C21Y-AndroidR-kernel-source), [Hadenix](https://github.com/Hadenix/android_kernel_realme_ums512) and [Kernel114514](https://github.com/Kernel114514/android_kernel_teclast_sharkl5Pro-modules) | source for devices with the same chip, base of the camera, flash, FM and VDSP modules |
| [luizpaulo2005](https://github.com/luizpaulo2005/pixelos-hanoip) | the PixelOS 17 port for the Moto G60, a reference for the kernel and the model for this repository |

If someone is missing from this list, please open an issue.
