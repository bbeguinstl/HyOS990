# HyOS990 OTA for the Galaxy S20+ LTE Exynos

This branch is the release target for the SM-G985F (`y2slte`). Use `y2slte` as the build target.
The Updater reads the [ota-y2slte.json asset](https://github.com/bbeguinstl/HyOS990-Unofficial/releases/download/y2slte/ota-y2slte.json)
of the `y2slte` prerelease in `bbeguinstl/HyOS990-Unofficial`. The channel is empty until an update
has passed testing on the SM-G985F.

Build from the [port-y2slte branch](https://github.com/bbeguinstl/HyOS990-Unofficial/tree/port-y2slte)
and use the signing keys from its initial ROM. Keep that recovery-install ZIP available.
The OTA payload covers the Virtual A/B dynamic partitions. Changes to boot, DTBO or recovery
require a separate installation package.

After the baseline ROM and OrangeFox have booted on an SM-G985F, prepare the payload from the
verified y2slte images and upload to the draft channel.

```sh
export HYOS_KEYS_DIR="$HOME/.hyos990-y2slte-keys"
scripts/ota_payload.sh y2slte
scripts/ota_publish.sh prepare --device y2slte --changelog changelog.txt
scripts/ota_publish.sh upload --device y2slte
```

The first upload creates a draft prerelease. Confirm on an SM-G985F that the signed payload
installs, the updated slot boots and the snapshot merge completes before making the release public.

```sh
gh release edit y2slte -R bbeguinstl/HyOS990-Unofficial --draft=false --prerelease --latest=false
```
