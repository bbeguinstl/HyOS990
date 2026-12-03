# HyOS990 OTA for the Galaxy S20 Ultra

This branch is the release target for the Galaxy S20 Ultra Exynos (SM-G988B, `z3s`).
It follows the split release asset layout from [At30c/HyOS990-OTA](https://github.com/At30c/HyOS990-OTA).
The Updater reads the `ota-z3s.json` asset of the [z3s prerelease](https://github.com/bbeguinstl/HyOS990-Unofficial/releases/tag/z3s).

Build the ROM and use the same z3s signing keys for the recovery install and every later update.
The Updater offers builds whose timestamp is greater than the installed build timestamp.
Incrementals require the exact base timestamp and a base retained for z3s. A full payload remains
available to older z3s builds. The assets are Virtual A/B updates. Initial installation uses the
recovery ZIP.

Use the builder checkout with z3s support to prepare a new version.

```sh
scripts/ota_payload.sh z3s
scripts/ota_publish.sh prepare --device z3s --changelog changelog.txt
scripts/ota_publish.sh upload --device z3s
```

The upload creates a draft prerelease for the first version and uploads its versioned parts before
the manifest. Publish the draft as a prerelease after testing.

```sh
gh release edit z3s -R bbeguinstl/HyOS990-Unofficial --draft=false --prerelease --latest=false
```

See the [builder OTA documentation](../docs/ota-updater.md) and the upstream
[Virtual A/B release](https://github.com/At30c/HyOS990-OTA/releases/tag/0.2.4) for the delivery format.
