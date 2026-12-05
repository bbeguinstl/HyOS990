#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail
root=$(cd -- "$HYOS_MODULE_DIR/../../.." && pwd)
source "$root/scripts/dependencies.sh"
hyos_check_dependencies ota-updater check-deps
cache="$HYOS_OUT_DIR/downloads/exynos990-hub"
output="$HYOS_OUTPUT_DIR/system_ext"
runtime="$output/etc/hyos/customization"
work="$HYOS_BUILD_DIR/vector"
mkdir -p "$cache" "$runtime" "$work"

asset() (
    local url=$1 digest=$2 name=$3 path stage
    path="$cache/$name"
    if ! sha256sum --check --status <<< "$digest  $path" 2>/dev/null; then
        stage=$(mktemp "$cache/.asset.XXXXXX")
        trap 'rm -f -- "$stage"' EXIT
        curl -fsSL --proto '=https' --proto-redir '=https' --retry 2 --max-time 180 "$url" -o "$stage"
        sha256sum --check --status <<< "$digest  $stage"
        mv -f -- "$stage" "$path"
    fi
    printf '%s\n' "$path"
)

install_apk() {
    local source=$1 name=$2
    apksigner verify "$source"
    install -Dm644 -- "$source" "$output/app/$name/$name.apk"
}

install_apk "$(asset "$HYOS_HYPERCEILER_URL" "$HYOS_HYPERCEILER_SHA256" HyperCeiler.apk)" HyperCeiler
install_apk "$(asset "$HYOS_HYPERLIGHT_URL" "$HYOS_HYPERLIGHT_SHA256" HyperLight.apk)" HyperLight
install_apk "$(asset "$HYOS_FINGERPRINT_CATALOGUE_URL" "$HYOS_FINGERPRINT_CATALOGUE_SHA256" FingerprintCatalogue.apk)" FingerprintCatalogue
manager="${HYOS_KSUNEXT_MANAGER_APK:-$cache/KernelSU-Next-33554.apk}"
if ! sha256sum --check --status <<< "$HYOS_KSUNEXT_MANAGER_SHA256  $manager"; then
    printf 'Provide the pinned KernelSU Next 33554 APK at %s.\n' "$manager" >&2
    exit 1
fi
install_apk "$manager" KernelSU-Next
# Android does not extract compressed native libraries for apps preinstalled on a read-only partition.
native="$output/app/KernelSU-Next/lib/arm64"
mkdir -p "$native"
for library in libadbroot.so libandroidx.graphics.path.so libkernelsu.so libksud.so; do
    unzip -p "$manager" "lib/arm64-v8a/$library" > "$native/$library"
    chmod 0644 "$native/$library"
    readelf -h "$native/$library" | grep -q 'AArch64'
done
unzip -p "$manager" lib/arm64-v8a/libksud.so > "$runtime/ksud"
chmod 0755 "$runtime/ksud"
readelf -h "$runtime/ksud" | grep -q 'AArch64'

install -m 0644 "$(asset "$HYOS_NEOZYGISK_URL" "$HYOS_NEOZYGISK_SHA256" NeoZygisk.zip)" "$runtime/NeoZygisk.zip"
install -m 0644 "$(asset "$HYOS_META_OVERLAY_URL" "$HYOS_META_OVERLAY_SHA256" meta-overlayfs.zip)" "$runtime/meta-overlayfs.zip"
vector=$(asset "$HYOS_VECTOR_URL" "$HYOS_VECTOR_SHA256" Vector.zip)
install -m 0644 "$vector" "$runtime/Vector.zip"
# Use the installed daemon for both root entry points. The upstream debug path is for developer builds.
{
    printf '%s\n' '#!/system/bin/sh' 'dir="${0%/*}"' 'debug=false' 'java_options="-Djava.class.path=$dir/daemon.apk"'
    unzip -p "$vector" daemon | sed -n '/^# Apply debug options/,$p'
} > "$work/daemon"
cat > "$work/cli" <<'SH'
#!/system/bin/sh
dir="${0%/*}"
exec /system/bin/app_process "-Djava.class.path=$dir/daemon.apk" /system/bin \
    --nice-name=VectorCli org.matrix.vector.daemon.Cli "$@"
SH
chmod 0755 "$work/daemon" "$work/cli"
for file in daemon cli; do (cd "$work" && sha256sum "$file" | cut -d' ' -f1 > "$file.sha256"); done
(cd "$work" && zip -q -X "$runtime/Vector.zip" daemon daemon.sha256 cli cli.sha256)
unzip -tq "$runtime/Vector.zip" >&2
