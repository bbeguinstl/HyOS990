# HyOS990 Unofficial 0.2.3

3 December 2026 · HyperOS 4.0.5.0 (`OS4.0.5.0.XPACNXM`)

## Changes

- Added the Galaxy S20 5G Exynos (`x1sxxx`, SM-G981B), with its own kernel configuration, device-tree overlays, and OrangeFox recovery.
- Disabled the firmware-managed SAE/PSK switch on the 5G targets so they use the negotiated WPA2 or WPA3 authentication mode. The x1slte package uses the original Wi-Fi module.
- Set the native resolution and density for the HyperOS wallpaper picker and lock-screen editor.
- Integrated the fingerprint HAL and Samsung NFC compatibility from upstream HyOS990 0.2.7. The fingerprint HAL configures the touchscreen reader area for each model before enrollment and authentication.
- Adapted the per-SIM 2G setting, the SurfaceFlinger privacy-mode fix, and the kernel updates for Perfetto and touchscreen sensitivity from upstream 0.2.7. The upstream haptic calibration is included on the y2sxxx, whose vibrator firmware matches it.
- Removed the optional Mi Shop, Xiaomi Youpin, and Duokan Reader preloads.

## Downloads

Install the full ROM ZIP from the matching OrangeFox recovery. The ROM uses direct kernel boot. Each folder contains the ROM ZIP and Odin recovery TAR for its models.

- **5G** — Galaxy S20 5G SM-G981B (`x1sxxx`), Galaxy S20+ 5G SM-G986B (`y2sxxx`), and Galaxy S20 Ultra SM-G988B (`z3s`). [GoFile](https://gofile.io/d/0GTLaRoM)
- **LTE** — Galaxy S20 LTE SM-G980F (`x1slte`). [GoFile](https://gofile.io/d/Tirw3BsI)

## Device testing

- The build host verified ZIP integrity, the eight partition checksums in each package, the device model checks, and each matching recovery TAR.
- The updated builds still need hands-on checks for Wi-Fi, the lock-screen editor, and fingerprint enrollment and unlock. The x1sxxx is a new target and needs its first boot test.
- The x1slte second physical SIM report is pending radio logs.

Device adaptations and packages by **bbeguinstl**. Original HyOS990 port and upstream fixes by **At30c**. [Upstream 0.2.7](https://github.com/At30c/HyOS990-OTA/releases/tag/0.2.7)
