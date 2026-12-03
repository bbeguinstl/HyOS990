# Unofficial HyOS990 port for the Galaxy S20 Ultra Exynos

bbeguinstl maintains this port for the SM-G988B (`z3s`). The build uses the HyperOS China Fastboot donor
`OS4.0.5.0.XPACNXM` from the Xiaomi 17 Ultra and the pinned LineageOS 24.0 package for z3s.
Check the model in Download Mode before testing. Use the ROM ZIP in OrangeFox and the
OrangeFox TAR in Odin's AP slot. The first installation needs Format Data.

## Build

Use dedicated private signing keys for z3s and retain them for subsequent OTAs.

```sh
export HYOS_KEYS_DIR="$HOME/.hyos990-z3s-keys"
bash scripts/release_keys.sh generate
./build.sh z3s --from download --to package --hyperos-version OS4.0.5.0.XPACNXM --format zip
```

The Xiaomi eSIM LPA requires the global package of the Xiaomi 17 Ultra. Prepare it with
`scripts/lpa_global.sh prepare --package GLOBAL_FASTBOOT.tgz` or reuse the verified extracted
APK and permissions from the same global firmware. Run `scripts/audio_sources.sh prepare` to
fetch the pinned host sources for the boot control HAL and graphics build.

If the host cannot mount EROFS, build the project erofs-utils and use `HYOS_EROFS_OFFLINE=1`
for extraction. The project fsck exports owners, modes, SELinux contexts and capabilities
directly from the image.

The kernel uses the existing LineageOS `z3s.config`, the HyOS990 series, and the seven board
revision entries from the LineageOS universal9830 device tree. The full ZIP guards the SM-G988B
bootloader ID and packages the z3s boot image, DTBO, and vbmeta. It uses the kernel's misc-based
Virtual A/B slot selector. System update payloads cover the dynamic partitions in super.

### OrangeFox

Use the z3s device tree from `scripts/prepare_z3s.sh` in the OrangeFox repository. It stages the
kernel, device trees, and TEE components from the z3s build. Use `scripts/package_orangefox.sh`
with the resulting image. The TAR contains recovery, vbmeta with flags 3, and the CACHE
image with the boot-to-recovery command. See [OrangeFox](orangefox.md).

### OTA

The ROM built with the default configuration queries
`https://github.com/bbeguinstl/HyOS990-Unofficial/releases/download/z3s/ota-z3s.json`.
The channel branch is `ota-z3s`. Build and publish the first OTA after the initial ROM
boots on the SM-G988B. Use a prerelease for the z3s manifest and its parts. See [OTA](ota-updater.md).

### Device test

Confirm that OrangeFox boots, the touchscreen and ADB work, and the recovery can format
`/data`. Install the ZIP, boot into HyperOS, and check calls, mobile data, Wi-Fi, camera,
fingerprint, charging and 120 Hz. Set a PIN and confirm that OrangeFox opens encrypted
`/data` after a reboot. Install a later signed build through the Updater and verify that it
boots the other slot, finishes merging the snapshots, and keeps the existing data.
