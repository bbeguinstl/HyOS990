# HyOS990 for the Galaxy S20+ 5G Exynos

The SM-G986B (`y2sxxx`) build uses `y2s` as its target. The donor is Xiaomi HyperOS
`OS4.0.5.0.XPACNXM`, and the vendor and boot headers come from the pinned `y2s` LineageOS
24.0 nightly of 21 November 2026. The kernel uses `y2s.config` and the eight board-revision
entries from the `y2s` DTBO table.

The initial build contains `HyOS990_y2s_20261203.zip` for OrangeFox and
`OrangeFox_y2s_recovery.tar` for Odin. Recovery boot, ROM boot and device features are
pending validation on an SM-G986B.

```sh
export HYOS_KEYS_DIR="$HOME/.hyos990-y2s-keys"
bash scripts/release_keys.sh generate
./build.sh y2s --from download --to package --hyperos-version OS4.0.5.0.XPACNXM --format zip
```

Check `SM-G986B` in Download Mode before device testing. The OrangeFox TAR goes in Odin's
AP slot, and the full ROM ZIP is installed in OrangeFox. The first installation requires
Format Data, which erases the internal storage.

The kernel boots directly and selects the Virtual A/B system slot from `misc`. The Updater uses
`https://github.com/bbeguinstl/HyOS990-Unofficial/releases/download/y2s/ota-y2s.json`.
The channel is empty. The first system OTA requires validation on this target.

For the recovery, stage the y2s device tree with `scripts/prepare_device.sh y2s` in the
OrangeFox tree and repack with the pinned y2s LineageOS recovery header. Package the
result with `scripts/package_orangefox.sh --device y2s` in HyOS990.
