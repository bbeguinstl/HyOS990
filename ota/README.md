# HyOS990 OTA for the Galaxy S20 5G Exynos

The SM-G981B (`x1sxxx`) uses the `x1s` build target. Its Updater reads `ota-x1s.json` from the
`x1s` prerelease in this repository. [Manifest URL](https://github.com/bbeguinstl/HyOS990-Unofficial/releases/download/x1s/ota-x1s.json)

Build the dynamic partition images from the corresponding port with the original x1s release
signing keys. Prepare the virtual A/B payload and manifest from those images. [Port sources](https://github.com/bbeguinstl/HyOS990-Unofficial/tree/port-x1s)

```sh
export HYOS_KEYS_DIR="$HOME/.hyos990-x1s-keys"
bash scripts/ota_payload.sh x1s
bash scripts/ota_publish.sh prepare --device x1s --changelog changelog.txt
```

Confirm that the installed SM-G981B build trusts the payload signature, applies the update,
boots into the updated slot, and completes the snapshot merge before publishing. The current
payload covers the dynamic partitions. Hold changes to boot, DTBO, and recovery until they
have a validated OTA path. [Publishing guide](../docs/ota-updater.md#publishing)
