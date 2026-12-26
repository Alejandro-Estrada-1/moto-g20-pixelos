# How it got here

Technical summary of the work done from 22 to 26 December 2026, including the dead ends worth avoiding.

## 1. Kernel

The Android 17 GSI needs eBPF and file system features that Motorola's 4.14 kernel does not have. Motorola's code was merged with a maintained `android-4.14` branch (OpenELA's 4.14.357, by way of the Moto G60 port) and the options in [`a17.fragment`](../kernel/a17.fragment) were enabled. The external modules (camera, touch, fingerprint, GPU, VDSP, FM) were built against that kernel and compared with the stock ones.

Before touching the phone, it was booted in QEMU with the original vendor and ramdisk, up to Zygote.

## 2. Unlocking

`ro.boot.journey.customer=1` keeps OEM unlocking greyed out forever. It was solved with CVE-2022-38694 in BROM mode. The original U-Boot and loader were restored afterwards.

BROM mode on this model, which was not documented: phone off and unplugged, **Vol+ and Vol− together**, plug in USB and release when the logo appears.

## 3. Installing

- `fastboot flash vbmeta_b` hangs this U-Boot. It is not needed: nothing is verified once unlocked.
- `fastboot flash system_b` hung as well. The whole `super` was written through BROM, at about 20 MB/s.
- `product` is removed because it does not fit alongside the GSI, which already brings its own.

## 4. Blank screen: `socko`

The modules live in the `socko` partition. The vendor mounts it on `/mnt/vendor/socko` with verification, and the GSI rejects that key. Without it there is no GPU and `surfaceflinger` restarts endlessly.

The system could not be modified without losing updates, so the **shim** was born: `/init` is replaced by a tiny program that loads a library into the stock `init`. That library intercepts the jump to the second stage and adds rules to one of the GSI's `.rc` files with a bind mount. Nothing is written to `system` or `vendor`.

## 5. The I/O loop

The system froze for minutes until the watchdog restarted it. Metadata encryption was suspected first; removing it only left the phone stuck on the logo. The cause was two bugs in the `sprd-sdhcr11` eMMC driver:

- `card_busy` looked at all 4 data lines instead of only DAT0.
- The error interrupt did not include `ACMD`, and a core waited 1.1 s each time.

Each fix is 4 bytes: [`patch_emmc_kernel.py`](../patches/patch_emmc_kernel.py).

## 6. Data that kept disappearing

- Erasing `metadata` without formatting it makes Android mount it in memory. The encryption key is lost on reboot and `init_user0_failed` appears. It has to be written already formatted as ext4; the emulator reproduces the same failure.
- Going through `fastbootd` and back to Android ended in that same error 4 out of 4 times. The exact cause was not found. It never happened through BROM.

## 7. Bluetooth

Three different faults had the same symptom, music cutting out:

1. The 6.0 audio HAL called null pointers when a speaker connected.
2. SELinux stopped `init` from granting access to `/proc/bluetooth/sleep/btwrite`, and the Marlin3 chip did not wake up. Running the change in the `phhsu_daemon` domain solves it.
3. Android sends `HCI Enhanced_Flush` 2 ms after each pause. From then on the chip delivers every packet one behind: the resume command does not go out, 15 s pass and it disconnects. It showed up in the HCI capture.

## 8. Finishing touches

- **8 fps video:** the GSI sets `debug.stagefright.c2inputsurface=-1`, which rules out the OMX encoders. With `0` it goes up to 24 fps at 1080p.
- **SIM:** the modem always detected hot swapping; the reboot prompt came from Android. An overlay of `config_hotswapCapable` fixes it.
- **Charging while off:** `/vendor/bin/charge` turned the phone off and the cable turned it on again. `reboot,charger` boots Android.

## Rules worth following

> [!CAUTION]
> 1. Always flash through BROM.
> 2. Do not touch the modem, `prodnv` or NV: the IMEI lives there.
> 3. Do not flash the full PAC from another phone.
> 4. Do not lock the bootloader again.
