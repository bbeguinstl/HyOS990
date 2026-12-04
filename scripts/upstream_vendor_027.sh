#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Extract the vendor partition of At30c's public HyOS990 0.2.7 full y2slte OTA.
# Its 128 vendor operations are contiguous REPLACE_XZ blocks. The byte range in
# the third asset concatenates those streams in destination order. Both hashes
# were checked against the release asset and the decoded OTA partition hash.
set -Eeuo pipefail
root=$(cd -- "${BASH_SOURCE[0]%/*}/.." && pwd)
source "$root/scripts/dependencies.sh"
directory="$HYOS_OUT_DIR/upstream/0.2.7"
image="$directory/vendor.img"
image_sha=ec9f2e089d8bca66d7316151a9e6d15e2fdcf1b27f8eb94860517cac3623830f
range_sha=54e7f64927e0a43cf99b936c48a50a1114642d45749f16dd8d61b360ad1efd16
if ! sha256sum -c --status <<< "$image_sha  $image" 2>/dev/null; then
    mkdir -p -- "$directory"
    work=$(mktemp -d "$directory/.vendor.XXXXXX")
    trap 'rm -rf -- "$work"' EXIT
    curl -fLsS --retry 2 --max-time 300 --max-filesize 158581816 -r 1520369141-1678950956 \
        https://github.com/At30c/HyOS990-OTA/releases/download/0.2.7/HyOS990_y2slte_0.2.7.zip.003 \
        -o "$work/range.xz"
    sha256sum -c --status <<< "$range_sha  $work/range.xz"
    xz -dc -- "$work/range.xz" > "$work/vendor.img"
    sha256sum -c --status <<< "$image_sha  $work/vendor.img"
    mv -f -- "$work/vendor.img" "$image"
fi
printf '%s\n' "$image"
