# Galaxy S20 LTE Exynos port

The `x1slte` target is for the SM-G980F. It uses the Xiaomi 17 Ultra `OS4.0.5.0.XPACNXM`
donor and the [LineageOS 24.0 vendor shared by the LTE and 5G Galaxy S20](https://wiki.lineageos.org/devices/x1s/).
The pinned nightly is `lineage-24.0-20261120-nightly-x1s-signed`. Build the port with the LTE
kernel fragment and its two board revision entries from the pinned LineageOS tree.

## Build

```sh
export HYOS_KEYS_DIR="$HOME/.hyos990-x1slte-keys"
bash scripts/release_keys.sh generate
./build.sh x1slte --from download --to package --hyperos-version OS4.0.5.0.XPACNXM --format zip
```

Prepare the global Xiaomi eSIM app and the pinned host tools as described in [the z3s build guide](z3s.md#build).
Check `SM-G980F` in Download Mode before device testing. The installer uses the LTE bootloader model
guard. The fingerprint overlay starts from the LineageOS screen coordinates and sensor dimensions.
Confirm its alignment at WQHD+ and FHD+ on the phone.

The initial ZIP and Odin TAR were built and checked on the host. First recovery boot, first
HyperOS boot, display, fingerprint, radio and encrypted storage still require device testing.

## OrangeFox

Stage the device tree with `scripts/prepare_device.sh x1slte` in the OrangeFox source repository.
Use `scripts/repack_ramdisk.sh x1slte` with the compatible HyOS990 CI ramdisk, staged tree and
verified recovery image from the pinned `x1s` nightly as the header base.
Run `scripts/package_orangefox.sh --device x1slte RECOVERY_IMAGE OUTPUT_DIRECTORY` to produce the Odin TAR.

## OTA

The configured manifest is `https://github.com/bbeguinstl/HyOS990-Unofficial/releases/download/x1slte/ota-x1slte.json`.
Publish updates after validating the initial ROM and OrangeFox on the SM-G980F.
