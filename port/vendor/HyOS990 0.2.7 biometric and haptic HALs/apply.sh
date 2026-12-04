#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Import At30c's Apache-2.0 HyOS990 0.2.7 vendor services. Keep the original
# notices and use the calibrated haptic wave IDs only on matching firmware.
set -Eeuo pipefail
root=$(cd -- "$HYOS_MODULE_DIR/../../.." && pwd)
source "$root/scripts/dependencies.sh"
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }
image=$(bash "$root/scripts/upstream_vendor_027.sh")
vendor=$HYOS_PARTITION_DIR
policy="$vendor/etc/selinux/vendor_sepolicy.cil"
contexts="$vendor/etc/selinux/vendor_service_contexts"
version=$(tr -d '[:space:]' < "$vendor/etc/selinux/plat_sepolicy_vers.txt")
version=${version//./_}
hyos_bin=android.hardware.biometrics.fingerprint-service.samsung
vibrator=android.hardware.vibrator-service.samsung
build_props="$vendor/build.prop"

# The upstream service reads this area before enrollment and authentication.
# Keep the release's rectangle on the S20+ and use the target vendor's native
# sensor center and radius on the S20 and S20 Ultra.
case "$HYOS_DEVICE" in
    y2s|y2slte) fod_rect=566,2327,874,2636 ;;
    *)
        sensor=$(sed -n 's/^ro.vendor.fingerprint.sensor_location=//p' "$build_props")
        [[ $sensor =~ ^([1-9][0-9]*)\|([1-9][0-9]*)\|([1-9][0-9]*)$ ]] ||
            fail 'Missing or malformed LineageOS fingerprint sensor location.'
        x=${BASH_REMATCH[1]} y=${BASH_REMATCH[2]} radius=${BASH_REMATCH[3]}
        (( x - radius >= 0 && y - radius >= 0 && x + radius < 1440 && y + radius < 3200 )) ||
            fail 'Fingerprint sensor area is outside the native display.'
        fod_rect="$((x - radius)),$((y - radius)),$((x + radius)),$((y + radius))"
        ;;
esac
printf '\nro.vendor.fingerprint.tsp_fod_rect=%s\n' "$fod_rect" >> "$build_props"
printf '%s\n' 'ro.vendor.fingerprint.tsp_fod_rect u:object_r:vendor_fp_prop:s0 exact string' \
    >> "$vendor/etc/selinux/vendor_property_contexts"

install_source() {
    local path=$1 dest="$vendor/$1" mode=$2
    mkdir -p -- "${dest%/*}"
    dump.erofs --cat --path="/$path" "$image" > "$dest"
    [[ -s $dest ]] || fail "Missing $path in the upstream vendor image."
    chmod "$mode" "$dest"
}

sha256sum -c --status <<< "f7ef5122fbfd2383b5a103f84028c843b4804d61ccc86a82f9c21799cde59944  $vendor/bin/hw/$hyos_bin" ||
    fail 'The LineageOS fingerprint service differs from the compatible reference.'
install_source "bin/hw/$hyos_bin" 0755
for name in NOTICE ORIGIN.txt; do
    install_source "etc/hyos-fingerprint/$name" 0644
done
manifest="$vendor/etc/vintf/manifest/$hyos_bin.xml"
sed -i '/^<\/manifest>$/i\    <hal format="aidl">\n        <name>vendor.xiaomi.hardware.fingerprintextension</name>\n        <fqname>IXiaomiFingerprint/default</fqname>\n    </hal>' "$manifest"
grep -qF '<fqname>IXiaomiFingerprint/default</fqname>' "$manifest" || fail 'No fingerprint extension in device manifest.'
printf '%s\n' \
    'vendor.xiaomi.hardware.fingerprintextension.IXiaomiFingerprint/default u:object_r:hyos_fingerprint_ext_service:s0' >> "$contexts"
upstream_policy="$HYOS_BUILD_DIR/upstream_vendor_sepolicy.cil"
dump.erofs --cat --path=/etc/selinux/vendor_sepolicy.cil "$image" > "$upstream_policy"
grep -q '^; HYOS990-FPHAL-END$' "$upstream_policy" || fail 'Missing upstream fingerprint policy.'
sed -n '/^; HYOS990-FPHAL-BEGIN/,/^; HYOS990-FPHAL-END/p' "$upstream_policy" |
    sed "s/_202604\b/_$version/g" >> "$policy"
sed -n '/^(allow hal_fingerprint_default vendor_fp\(_info\)\?_prop \(.*\))/p' "$upstream_policy" >> "$policy"
# The HAL opens /sys/class/sec/tsp/cmd through the class symlink.
printf '%s\n' '(allow hal_fingerprint_default sysfs_sec_touchscreen (lnk_file (read getattr)))' >> "$policy"

if sha256sum -c --status <<< "d8db484aa923884eff7ca6d988ecfa7250a1493429465d0bec7a62c606d4f5b2  $vendor/firmware/cs40l20.bin"; then
    install_source "bin/hw/$vibrator" 0755
    install_source "etc/init/$vibrator.rc" 0644
    install_source etc/hyos_haptics.conf 0644
    for name in NOTICE ORIGIN.txt; do
        install_source "etc/hyos-vibrator/$name" 0644
    done
    sed -n '/^(genfscon sysfs "\/devices\/virtual\/timed_output\/vibrator\/\(cp_trigger_queue\|cp_trigger_duration\|num_waves\)"/p' \
        "$upstream_policy" >> "$policy"
else
    printf '%s\n' '- Preserved device vibrator service and wave table.'
fi
