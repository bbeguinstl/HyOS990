# HyOS990 OTA for the Galaxy S20 LTE Exynos

This branch is the release target for the SM-G980F (`x1slte`). The Updater reads the
`ota-x1slte.json` asset of the `x1slte` prerelease in `bbeguinstl/HyOS990-Unofficial`.
The initial recovery ZIP uses the repository's previous URL, which GitHub redirects.

Build from the [port-x1slte branch](https://github.com/bbeguinstl/HyOS990-Unofficial/tree/port-x1slte).
Use the original signing keys for this device and keep the recovery install ZIP available.
The OTA payload covers the Virtual A/B dynamic partitions. A kernel or recovery change
requires its corresponding flash package.

```sh
export HYOS_KEYS_DIR="$HOME/.hyos990-x1slte-keys"
scripts/ota_payload.sh x1slte
scripts/ota_publish.sh prepare --device x1slte --changelog changelog.txt
scripts/ota_publish.sh upload --device x1slte
```

The first upload creates a draft prerelease. Confirm that the SM-G980F can apply the payload,
boot into the updated slot and finish the snapshot merge before publishing it.

```sh
gh release edit x1slte -R bbeguinstl/HyOS990-Unofficial --draft=false --prerelease --latest=false
```
