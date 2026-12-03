# HyOS990 OTA for the Galaxy S20+ 5G Exynos

This branch is the release target for the SM-G986B (`y2sxxx`). Use `y2s` as the build target.
The Updater reads the [ota-y2s.json asset](https://github.com/bbeguinstl/HyOS990-Unofficial/releases/download/y2s/ota-y2s.json)
of the `y2s` prerelease in `bbeguinstl/HyOS990-Unofficial`. The channel is empty until an update
has passed testing on the SM-G986B.

Build from the [port-y2s branch](https://github.com/bbeguinstl/HyOS990-Unofficial/tree/port-y2s)
and use the signing keys from its initial ROM. Keep that recovery-install ZIP available.
The OTA payload covers the Virtual A/B dynamic partitions. Changes to boot, DTBO or recovery
require a separate installation package.

After the baseline ROM and OrangeFox have booted on an SM-G986B, prepare the payload from the
verified y2s images and upload to the draft channel.

```sh
export HYOS_KEYS_DIR="$HOME/.hyos990-y2s-keys"
scripts/ota_payload.sh y2s
scripts/ota_publish.sh prepare --device y2s --changelog changelog.txt
scripts/ota_publish.sh upload --device y2s
```

The first upload creates a draft prerelease. Confirm on an SM-G986B that the signed payload
installs, the updated slot boots and the snapshot merge completes before making the release public.

```sh
gh release edit y2s -R bbeguinstl/HyOS990-Unofficial --draft=false --prerelease --latest=false
```
