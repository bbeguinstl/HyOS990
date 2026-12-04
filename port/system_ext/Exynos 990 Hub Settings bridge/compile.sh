#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail
root=$(cd -- "$HYOS_MODULE_DIR/../../.." && pwd)
source "$root/scripts/dependencies.sh"
cache="$HYOS_OUT_DIR/downloads/exynos990-hub"
api="$cache/libxposed-api-102.0.0.aar"
mkdir -p "$cache"
if ! sha256sum --check --status <<< "$HYOS_HUB_LIBXPOSED_SHA256  $api" 2>/dev/null; then
    download=$(mktemp "$cache/.libxposed.XXXXXX")
    trap 'rm -f -- "$download"' EXIT
    curl -fLsS --retry 2 --max-time 90 "$HYOS_HUB_LIBXPOSED_URL" -o "$download"
    sha256sum --check --status <<< "$HYOS_HUB_LIBXPOSED_SHA256  $download"
    mv -- "$download" "$api"
fi

sdk="$HYOS_TOOLS_DIR/apk/hub-sdk"
work="$HYOS_BUILD_DIR/settings-bridge"
output="$HYOS_OUTPUT_DIR/system_ext/app/Exynos990HubSettingsBridge"
mkdir -p "$work/classes" "$work/dex" "$output"
unzip -p "$api" classes.jar > "$work/libxposed.jar"
javac -Xlint:-options --release 8 -cp "$sdk/android.jar:$work/libxposed.jar" -d "$work/classes" \
    "$HYOS_MODULE_DIR/java/io/hyos/exynoshub/bridge/SettingsBridge.java"
mapfile -d '' classes < <(find "$work/classes" -name '*.class' -print0)
java -cp "$sdk/r8.jar" com.android.tools.r8.D8 --min-api 35 --lib "$sdk/android.jar" \
    --classpath "$work/libxposed.jar" --output "$work/dex" "${classes[@]}"
unzip -p "$HYOS_TOOLS_DIR/apk/lib/apktool_$HYOS_APKTOOL_VERSION.jar" prebuilt/linux/aapt2 > "$work/aapt2"
chmod 0755 "$work/aapt2"
apk="$output/Exynos990HubSettingsBridge.apk"
"$work/aapt2" link -I "$sdk/android.jar" --manifest "$HYOS_MODULE_DIR/AndroidManifest.xml" \
    --version-code 1 --version-name 1.0 -o "$apk"
(cd "$work/dex" && zip -q -0 -X "$apk" classes.dex)
(cd "$HYOS_MODULE_DIR" && zip -q -X "$apk" META-INF/xposed/{java_init.list,scope.list,module.prop})
printf 'Compiled and scoped the native Settings bridge.\n'
