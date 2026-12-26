# Changelog

## 20261207-r2

Same GSI and security patch as `r1`. First version installed from the phone's own updater.

- Starting an update twice no longer damages the copy being installed. The fix is in `boot.img` and inside the system image.
- `brom.sh` and `fetch-tools.sh` now include a file that `spd_dump` needs; flashing failed without it.
- `socko.img` has not changed.

## 20261207-r1

First public release. PixelOS 17.0 GSI from 2026-12-07, security patch 2026-11-01.

- Every fix in the [README table](README.md#the-fixes).
- In-phone updates that keep your data, with automatic rollback if they fail.
- No ADB keys and no details of whoever built it.

`socko.img` has the same contents that were tested on the phone. `boot.img` adds update support. It boots on the phone with every fix active; installing an update has only been tested in an emulator.
