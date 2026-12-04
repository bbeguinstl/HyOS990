# Galaxy S20 5G Exynos port

The `x1s` build targets the SM-G981B (`x1sxxx`) with Xiaomi HyperOS `OS4.0.5.0.XPACNXM`.
It uses the pinned unified LineageOS `x1s` vendor, the `x1s.config` kernel fragment and the
five 5G board entries from the pinned LineageOS DTBO table.

```sh
export HYOS_KEYS_DIR="$HOME/.hyos990-x1s-keys"
bash scripts/release_keys.sh generate
./build.sh x1s --from download --to package --format zip
```

Check `SM-G981B` in Download Mode. Use the x1s OrangeFox TAR in Odin's AP slot and the full
ZIP in OrangeFox. On the first installation, Format Data erases internal storage. The kernel
boots directly and selects the Virtual A/B slot from `misc`.

Build the OrangeFox image with `scripts/prepare_device.sh x1s` and `scripts/repack_ramdisk.sh x1s`
in the recovery repository. Supply the verified unified x1s LineageOS recovery header and the
prepared x1s tree. Package it with `scripts/package_orangefox.sh --device x1s` in this repository.
