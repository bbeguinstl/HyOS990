#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# From Kashi's HyperOS 4 Launcher Mod (Rust/Flutter) v1.4.
# Install only its APKs in the initial SM-G985F ROM using the port signing keys.
set -Eeuo pipefail
root=$(cd -- "$HYOS_MODULE_DIR/../../.." && pwd)
source "$root/scripts/dependencies.sh"
[[ $HYOS_DEVICE == y2slte ]]
cache="$HYOS_OUT_DIR/downloads/exynos990-hub"
archive="$cache/RustLauncher.zip"
mkdir -p "$cache" "$HYOS_BUILD_DIR"
if ! sha256sum --check --status <<< "$HYOS_RUST_LAUNCHER_SHA256  $archive" 2>/dev/null; then
    temp=$(mktemp "$cache/.launcher.XXXXXX")
    trap 'rm -f -- "$temp"' EXIT
    curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 --max-time 240 "$HYOS_RUST_LAUNCHER_URL" -o "$temp"
    sha256sum --check --status <<< "$HYOS_RUST_LAUNCHER_SHA256  $temp"
    mv -- "$temp" "$archive"
fi
test -s "$HYOS_KEYS_DIR/platform.pk8"
test -s "$HYOS_KEYS_DIR/platform.x509.pem"
launcher="$HYOS_OUTPUT_DIR/product/priv-app/MiuiHome/MiuiHome.apk"
companion="$HYOS_OUTPUT_DIR/product/app/HyperLauncherExt/HyperLauncherExt.apk"
mkdir -p -- "${launcher%/*}" "${companion%/*}"
unzip -p "$archive" files/MiuiHome.apk > "$launcher"
unzip -p "$archive" files/HyperLauncherExt.apk > "$companion"
unzip -tq "$launcher" >&2
apksigner verify "$companion"
"$HYOS_SIGN_APK" sign "$launcher"
apksigner verify "$launcher"
chmod 0644 "$launcher" "$companion"
