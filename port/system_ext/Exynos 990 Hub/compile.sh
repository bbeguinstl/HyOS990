#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail
root=$(cd -- "$HYOS_MODULE_DIR/../../.." && pwd)
source "$root/scripts/dependencies.sh"
hyos_check_dependencies ota-updater check-deps
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

sdk="$HYOS_TOOLS_DIR/apk/hub-sdk/android.jar"
mkdir -p -- "${sdk%/*}"
if ! sha256sum --check --status <<< "$HYOS_HUB_ANDROID_JAR_SHA256  $sdk" 2>/dev/null; then
    stage=$(mktemp -d "${sdk%/*}/.sdk.XXXXXX")
    trap 'rm -rf -- "$stage"' EXIT
    curl -fsSL --retry 2 --max-time 240 "$HYOS_HUB_SDK_URL" -o "$stage/platform.zip"
    sha1sum --check --status <<< "$HYOS_HUB_SDK_SHA1  $stage/platform.zip"
    unzip -p "$stage/platform.zip" '*/android.jar' > "$stage/android.jar"
    sha256sum --check --status <<< "$HYOS_HUB_ANDROID_JAR_SHA256  $stage/android.jar"
    mv -f -- "$stage/android.jar" "$sdk"
fi
d8="${sdk%/*}/r8.jar"
if ! sha256sum --check --status <<< "$HYOS_HUB_D8_SHA256  $d8" 2>/dev/null; then
    tmp=$(mktemp "${d8}.XXXXXX")
    trap 'rm -f -- "$tmp"; if [[ -n ${stage:-} ]]; then rm -rf -- "$stage"; fi' EXIT
    curl -fsSL --retry 2 --max-time 240 "$HYOS_HUB_D8_URL" -o "$tmp"
    sha256sum --check --status <<< "$HYOS_HUB_D8_SHA256  $tmp"
    mv -f -- "$tmp" "$d8"
fi

work="$HYOS_BUILD_DIR/hub"
hub="$HYOS_OUTPUT_DIR/system_ext/priv-app/Exynos990Hub"
settings="$HYOS_OUTPUT_DIR/system_ext/priv-app/Settings"
mkdir -p "$work/classes" "$work/dex" "$work/settings-dex" "$hub" "$settings"
mapfile -d '' java_sources < <(find "$HYOS_MODULE_DIR/java" -name '*.java' -print0)
javac -Xlint:-options --release 8 -cp "$sdk" -d "$work/classes" "${java_sources[@]}" >&2
mapfile -d '' classes < <(find "$work/classes" -name '*.class' -print0)
java -cp "$d8" com.android.tools.r8.D8 --min-api 30 --lib "$sdk" --output "$work/dex" "${classes[@]}" >&2
aapt2="$work/aapt2"
unzip -p "$HYOS_TOOLS_DIR/apk/lib/apktool_$HYOS_APKTOOL_VERSION.jar" prebuilt/linux/aapt2 > "$aapt2"
chmod 0755 "$aapt2"
"$aapt2" compile --dir "$HYOS_MODULE_DIR/apk/res" -o "$work/hub-res.zip"
"$aapt2" link -I "$sdk" --manifest "$HYOS_MODULE_DIR/apk/AndroidManifest.xml" --version-code 2 --version-name 1.1 \
    -o "$hub/Exynos990Hub.apk" "$work/hub-res.zip"
(cd "$work/dex" && zip -q -0 -X "$hub/Exynos990Hub.apk" classes.dex)

# Preserve the original resource table and the DEX files outside Settings and My device.
source_apk="$HYOS_PARTITION_DIR/priv-app/Settings/Settings.apk"
digest=2ad1f138457c5f60b045cf41e18babc7e8bcc36c123526f7ddc6ca15b906d655
candidate="$HYOS_EXTRACT_HYPEROS/fs/system_ext/priv-app/Settings/Settings.apk"
sha256sum --check --status <<< "$digest  $candidate" || fail 'Unexpected HyperOS Settings donor.'
cmp -s <(unzip -p "$source_apk" classes2.dex) <(unzip -p "$candidate" classes2.dex) || fail 'Settings homepage DEX changed.'
unzip -p "$source_apk" classes2.dex > "$work/settings-dex/classes.dex"
(cd "$work/settings-dex" && zip -q -0 -X "$work/settings-original.jar" classes.dex)
apktool d -q -r -f -o "$work/settings-decoded" "$work/settings-original.jar" >&2
entry="$work/settings-decoded/smali/com/android/settings/MiuiSettings.smali"
perl -0pi -e '
    my $count = s{^(\.method public updateHeaderList\(Ljava/util/List;\)V\n    \.locals 14\n)}{$1\n    invoke-static {p1}, Lcom/android/settings/MiuiSettings;->hyosAddHubHeader(Ljava/util/List;)V\n}m;
    die "Unexpected Settings homepage method ($count matches)\n" unless $count == 1;
' "$entry"
printf '\n' >> "$entry"
cat "$HYOS_MODULE_DIR/settings-entry.smali" >> "$entry"
python3 "$HYOS_MODULE_DIR/patch-settings.py" icon "$work/settings-decoded/smali"
apktool b -q -o "$work/settings-patched.jar" "$work/settings-decoded" >&2
unzip -p "$work/settings-patched.jar" classes.dex > "$work/settings-dex/classes2.dex"
cmp -s <(unzip -p "$source_apk" classes3.dex) <(unzip -p "$candidate" classes3.dex) || fail 'My device DEX changed.'
unzip -p "$source_apk" classes3.dex > "$work/settings-dex/classes.dex"
(cd "$work/settings-dex" && zip -q -0 -X "$work/my-device-original.jar" classes.dex)
apktool d -q -r -f -o "$work/my-device-decoded" "$work/my-device-original.jar" >&2
python3 "$HYOS_MODULE_DIR/patch-settings.py" device "$work/my-device-decoded/smali"
apktool b -q -o "$work/my-device-patched.jar" "$work/my-device-decoded" >&2
unzip -p "$work/my-device-patched.jar" classes.dex > "$work/settings-dex/classes3.dex"
cp -- "$source_apk" "$settings/Settings.apk"
(cd "$work/settings-dex" && zip -q -X "$settings/Settings.apk" classes2.dex classes3.dex)
cmp -s <(unzip -p "$source_apk" resources.arsc) <(unzip -p "$settings/Settings.apk" resources.arsc) || fail 'Settings resources changed.'
printf 'Exynos 990 Hub and the native Settings entry built.\n' >&2
