#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail
root=$(cd -- "$HYOS_MODULE_DIR/../../.." && pwd)
source "$root/scripts/dependencies.sh"
hyos_check_dependencies ota-updater check-deps
cache="$HYOS_OUT_DIR/downloads/exynos990-hub"
mkdir -p -- "$cache"
asset() (
    local name=$1 url=$2 digest=$3 temp
    if ! sha256sum --check --status <<< "$digest  $cache/$name" 2>/dev/null; then
        temp=$(mktemp "$cache/.gcam.XXXXXX")
        trap 'rm -f -- "$temp"' EXIT
        curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 --max-time 240 "$url" -o "$temp"
        sha256sum --check --status <<< "$digest  $temp"
        mv -f -- "$temp" "$cache/$name"
    fi
    printf '%s\n' "$cache/$name"
)
apk=$(asset GCam-BSG-8.1-GV2b-scan3d.apk \
    https://1-dontsharethislink.celsoazevedo.com/file/filesc/MGC_8.1.101_A9_GV2b_scan3d.apk \
    f00dca31c61eebacb6a3d386b977f0fd29d495f59afa6208f3babbdf94834e81)
base=https://www.celsoazevedo.com/files/android/p/f
case "$HYOS_DEVICE" in
    x1s|x1slte)
        profile=$(asset S20-S21-Flip3.xml "$base/2021/12/S20-S21-Flip3.xml" \
            7361f7ab82b88abf95d2c38883c453255d67a0064208ed6f129d6cb08665a810) ;;
    y2s|y2slte)
        profile=$(asset S20-Full-Config-BSG-PV1h.xml "$base/2023/01/S20-Full-Config-BSG-PV1h.xml" \
            5a6de5956c5a59616bf2fee5d87e16ccf23c8f34afb0ac8c5cf724d935c19e9a) ;;
    z3s)
        profile=$(asset S20UltraExynos-V1.xml "$base/2023/01/S20UltraExynos-V1.xml" \
            e52e51e5b60157238b6925132a0a5d639636c42a5bf661f09d4d71c6d942b19e) ;;
    *) exit 1 ;;
esac
apksigner verify "$apk"
dest="$HYOS_OUTPUT_DIR/product/app/GCam"
install -Dm644 -- "$apk" "$dest/GCam.apk"
install -Dm644 -- "$profile" "$HYOS_OUTPUT_DIR/product/etc/hyos/gcam_config.xml"
mkdir -p "$dest/lib/arm64"
mapfile -t libraries < <(zipinfo -1 "$apk" | sed -nE 's|^lib/arm64-v8a/(lib[A-Za-z0-9_.+-]+\.so)$|\1|p')
(("${#libraries[@]}" > 0))
for library in "${libraries[@]}"; do
    unzip -p "$apk" "lib/arm64-v8a/$library" > "$dest/lib/arm64/$library"
    chmod 0644 "$dest/lib/arm64/$library"
done
