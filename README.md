# OrangeFox Recovery for HyOS990

This branch contains OrangeFox Recovery for the Galaxy S20 5G Exynos (SM-G981B, `x1sxxx`).
Use it with the [matching HyOS990 port](https://github.com/bbeguinstl/HyOS990-Unofficial/tree/port-x1s).

HyOS990 uses OrangeFox Recovery (`fox_12.1`) for the Galaxy S20+ (`y2s` and `y2slte`),
[Galaxy S20 Ultra Exynos (`z3s`)](https://github.com/bbeguinstl/HyOS990-Unofficial/tree/orangefox-z3s)
and [Galaxy S20 LTE Exynos (`x1slte`)](https://github.com/bbeguinstl/HyOS990-Unofficial/tree/orangefox-x1slte).
The new targets build on the Galaxy S20+ recovery from the original [HyOS990](https://github.com/At30c/OrangeFox_y2s).
OrangeFox provides the F2FS project quota Android 17 needs on `/data`.

## What is different from a stock S20 recovery

- **Kernel:** the LineageOS 24.0 kernel (`android_kernel_samsung_universal9830`) built by HyOS990
  (`scripts/lineage_kernel.sh`), with quota, casefold (`CONFIG_UNICODE`), F2FS compression, EROFS,
  FunctionFS (adb/MTP) and the HyOS990 series. Each device tree uses its matching prebuilt set
  (`Image`, `dtb.img`, `dtbo.img`, `origin.txt`).
- **Format Data:** `emulated_storage.mk` sets `external_storage.projid.enabled` and
  `external_storage.casefold.enabled`, so `/data` is formatted with `project_quota,extra_attr`
  and casefold. Without the project quota, vold cannot set the project id of the app-specific
  directories (`Android/data/<package>`) and apps such as the Theme Manager fail with `EACCES`.
- **Partitions:** HyOS990 virtual A/B on `super`: the fstab uses the slot-a logical names
  (`system_a`, `system_ext_a`, `vendor_a`, `product_a`, `odm_a`, `mi_ext_a`, `system_dlkm_a`,
  `vendor_dlkm_a`), EROFS or ext4. `/data` uses the LineageOS FBE v2 + metadata encryption of HyOS990 on the LineageOS vendor base (since 29/11/2026); the recovery runs the TEEGRIS keymaster and a HIDL gatekeeper built from the LineageOS backend for it (`scripts/import_tee.sh`), so metadata, DE and the PIN-protected CE storage (`/sdcard`) open.
- **Brightness:** 0..486 (the LineageOS kernel has no x100 brightness scale).

## Building

### Galaxy S20+ 5G Exynos

Build the `y2s` kernel and extract the pinned y2s vendor in HyOS990. Stage the y2s tree and
repack the compatible HyOS990 ramdisk with the verified LineageOS y2s recovery header.

```sh
export HYOS990_DIR=/path/to/HyOS990
bash scripts/prepare_device.sh y2s PREPARED_Y2S_TREE
bash scripts/repack_ramdisk.sh y2s --base ORANGEFOX_CI.img --device-tree PREPARED_Y2S_TREE \
    --header-base LINEAGE_Y2S_RECOVERY.img --output OrangeFox_y2s_recovery.img
```

Use HyOS990's `scripts/package_orangefox.sh --device y2s` to make the Odin TAR.

### Galaxy S20 5G Exynos

For the SM-G981B (`x1sxxx`), build the `x1s` kernel and extract the pinned unified x1s
LineageOS vendor in HyOS990. Use `scripts/prepare_device.sh x1s` to stage the 5G tree.
Repack with `scripts/repack_ramdisk.sh x1s` using that tree and the verified LineageOS x1s
recovery header. Use HyOS990's `scripts/package_orangefox.sh --device x1s` to make the Odin TAR.

### Galaxy S20 LTE Exynos

Build the `x1slte` kernel in HyOS990 and extract the pinned unified `x1s` LineageOS vendor.
Stage the LTE device tree, including its own kernel and device trees and the `x1s` TEE files.

```sh
export HYOS990_DIR=/path/to/HyOS990
bash scripts/prepare_device.sh x1slte /path/to/fox_12.1/device/samsung/x1slte
bash scripts/repack_ramdisk.sh x1slte --base ORANGEFOX_CI.img --device-tree PREPARED_X1SLTE_TREE \
    --header-base LINEAGE_X1S_RECOVERY.img --output OrangeFox_x1slte_recovery.img
```

Package the image with HyOS990's `scripts/package_orangefox.sh --device x1slte`. Test recovery
boot, touch, ADB and encrypted storage on the SM-G980F.

### Galaxy S20 Ultra Exynos

The SM-G988B (`z3s`) recovery here is for [bbeguinstl's unofficial HyOS990 port](https://github.com/bbeguinstl/HyOS990-Unofficial/tree/port-z3s).

Build the HyOS990 z3s kernel and extract its pinned LineageOS vendor first. The staging script
uses the same Exynos 990 recovery configuration and substitutes the Ultra's device trees,
firmware and TEE components.

```sh
export HYOS990_DIR=/path/to/HyOS990
bash scripts/prepare_z3s.sh /path/to/fox_12.1/device/samsung/z3s
```

Apply the two HyOS990 recovery patches to the fox_12.1 source as in the workflow, then build
`adbd recoveryimage` after `lunch twrp_z3s-eng`. A compatible CI ramdisk can also be repacked with
the pinned z3s LineageOS recovery header.

```sh
bash scripts/repack_ramdisk.sh z3s --base ORANGEFOX_CI.img --device-tree PREPARED_Z3S_TREE \
    --header-base LINEAGE_Z3S_RECOVERY.img --output OrangeFox_z3s_recovery.img
```

Use HyOS990's `scripts/package_orangefox.sh` to create the Odin TAR. Test boot, touch,
ADB and encrypted storage on the SM-G988B.

### Galaxy S20+

The build runs on GitHub Actions (`.github/workflows/build.yml`, manual run or a `v*` tag): it syncs
OrangeFox with the official sync script (`./orangefox_sync.sh --branch 12.1`), copies the device tree
and builds `recoveryimage` for the `variant` input of the manual run (`y2slte` by default, `y2s`
or `both`; a tag builds both). ccache is kept between runs (actions/cache). The artifact (and the
release, for a tag) holds `OrangeFox_<variant>_recovery.img`, the OrangeFox ZIPs and `SHA256SUMS`.

Ramdisk-only changes (rc files, `recovery.fstab`, `vendor.prop`, files under `recovery/root`) can be
rebuilt locally in seconds from the newest CI image in `out/run-<id>/`, using HyOS990
`scripts/bootimg.sh` and avbroot (`../HyOS990`, or `HYOS990_DIR`):

```sh
scripts/repack_ramdisk.sh y2slte            # out/repack/y2slte-<UTC>/OrangeFox_y2slte_recovery.img
scripts/repack_ramdisk.sh y2slte --base IMAGE --output OUT.img
```

It refuses a base whose header (os_version, patch level) differs from `BoardConfig.mk`. Changes to
`BoardConfig.mk` flags or to the recovery sources still need the CI build.

Updating the TEEGRIS/keymaster blobs from the HyOS990 LineageOS vendor: `scripts/import_tee.sh`.

Updating the prebuilt kernel after a HyOS990 kernel build:

```sh
scripts/import_kernel.sh y2s      # from ../HyOS990/out/kernel/out-lineage/y2s
scripts/import_kernel.sh y2slte
```

Local build (same steps as the workflow):

```sh
git clone https://gitlab.com/OrangeFox/sync.git && cd sync
./orangefox_sync.sh --branch 12.1 --path ~/fox_12.1
cp -r device/samsung/y2s ~/fox_12.1/device/samsung/y2s
cd ~/fox_12.1 && export FOX_VARIANT=y2slte && source build/envsetup.sh
lunch twrp_y2s-eng && mka adbd recoveryimage
```

## Installing

Flash the image of your model to the `RECOVERY` partition (Heimdall/Odin, or `dd` from a root
shell). The bootloader must be unlocked and `vbmeta` must have verification disabled (HyOS990
already flashes it with flags 3).

## Credits and licenses

- Device tree base: [ExtremeXT/android_device_samsung_x1s_TWRP](https://github.com/ExtremeXT/android_device_samsung_x1s_TWRP)
  (branch `android-12.1`, commit `e71fec03e4eb`), Copyright (C) 2024 The Android Open Source Project
  and The TWRP Open Source Project, Apache-2.0. The recovery firmware blobs in
  `recovery/root/vendor/firmware` come from the same tree (Samsung).
- OrangeFox Recovery Project: <https://gitlab.com/OrangeFox>.
- Kernel: LineageOS (`android_kernel_samsung_universal9830`, GPL-2.0) with the HyOS990 series.
- This repository: Apache-2.0 (`LICENSE`).

## State

Not built or tested yet. See `AGENTS.md` for the record and the pending items.
