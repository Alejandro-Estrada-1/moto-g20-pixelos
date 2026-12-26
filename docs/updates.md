# How updates work

The GSI ships TrebleDroid's mechanism, which does not use the A/B slots or touch `super`:

1. The Treble app reads [`ota/ota.json`](../ota/ota.json). The shim gives it the address in `ro.system.ota.json_url`.
2. If its date is later than the installed system's, `phh-ota` reserves 4 GiB in `/data/gsi/phh` and the app decompresses the download there.
3. `phh-ota switch-slot` records which copy to use in `/metadata/phh/img`.
4. On the next boot, the base system's `init` sees that note, mounts the copy as root and runs itself again from it.

The base system stays intact in `system_b`: that is where the phone returns if something fails.

## What this project adds

**The fixes travel inside each update.** The rules the shim mounts over the base system are lost in step 4: `init` moves mounts by comparing only the start of the name, takes `/system/...` for something inside `/sys` and skips it. That is why `build-ota.sh` stores the rules in the image, which also lets them improve without going back to BROM. A GSI that skips that script would boot without a display or camera.

**Bluetooth goes with each system.** The patched library must come from the same build. `build-ota.sh` takes it from the new GSI, finds the call through its symbols and stores it in `/system/etc/java-g20/`. If the system has no matching one, the original is used.

**Automatic rollback.** The shim counts in `/metadata/phh/attempts` the boots of an update that never finished starting:

| File in `/metadata/phh/` | Contents |
|---|---|
| `img` | copy about to boot, `a` or `b` |
| `ok` | last copy that finished booting |
| `attempts` | consecutive boots that did not finish |

After 3 attempts it returns to the copy in `ok` or, if there is none, to the base system. An update that has booted correctly once is not counted again.

**Starting an update twice is safe.** On its own, `phh-ota new-slot` deletes the copy it is about to replace even while it is being written, and the Treble app allows starting a second download. The phone then points to an incomplete copy and the first download keeps writing to space that `/data` considers free. `java-g20.rc` overrides both `phh-ota` services: a second start reuses the copy in progress, the running system is never the target, and `img` only changes once a copy is complete.

> [!WARNING]
> Images up to `20261207-r1` do not have this protection. Tap the update button once and stay on that screen until it finishes.

## What was tested

In QEMU, with the phone's kernel, ramdisk and partitions (in `vendor`, the key store, gatekeeper and slot control were replaced with software versions, and whatever depends on missing hardware was removed):

| Test | Result |
|---|---|
| `phh-ota` reserves 4 GiB in encrypted `/data` with this kernel | Passed |
| What was written matches the original image | Passed, sampled at the start and the end |
| Boots from the new copy with SELinux Enforcing | Passed, up to starting Zygote |
| GPU and Bluetooth fixes active inside the new system | Passed |
| Two installations at the same time leave one complete copy | Passed, sampled at five points |
| Preparing an update while running from another does not touch the running one | Passed |
| A confirmed update stays in use and is not counted again | Passed |
| One that fails to finish booting 3 times returns to the base system on its own | Passed, on the fourth boot |
| Removing it by hand does not touch the encryption keys | Passed, on a test copy of `metadata` |

The emulator has no display, so Android does not reach the home screen there. The boot confirmation was triggered by hand.

On the phone, updating from the base system to `20261207-r2`:

| Test | Result |
|---|---|
| The app finds the update, downloads it and writes the whole image | Passed, 7 minutes over Wi-Fi |
| Boots to the home screen from the new copy and confirms itself | Passed |
| Apps and data are still there, and every fix is active | Passed |

> [!NOTE]
> **Still to be tested on the phone:** the automatic rollback, starting an update twice with the fix installed, and updating from one copy to the next.

## Publishing an update

`.github/workflows/watch-gsi.yml` checks every day whether Doze-off has published a GSI. If so, it runs `build-ota.sh`, leaves a prerelease and opens an issue. Phones do not see it yet. To rebuild the same GSI with newer fixes, run it by hand with a `revision`.

Once tested, it is offered to everyone with the **Offer OTA** workflow (`offer-ota.yml`), which copies its `ota.json` to `ota/`.

`build-ota.sh` stops if the GSI is not Android 17, has no `phh-ota`, has no VNDK 30, does not fit in 4 GiB or if the Bluetooth patch no longer applies.

By hand: `./scripts/build-ota.sh GSI.img.xz 20270105-r1`
