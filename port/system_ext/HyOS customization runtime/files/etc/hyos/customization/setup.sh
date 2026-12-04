#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
set -eu
umask 077
assets=/system_ext/etc/hyos/customization
state=/data/adb/hyos-customization
ksud=/data/adb/ksud
modules=/data/adb/modules
updates=/data/adb/modules_update

status() { setprop sys.hyos.customization "$1"; }
fail() { printf '%s\n' "$*"; status failed; exit 1; }

[ "$(id -u)" -eq 0 ] || exit 1
case "$(getprop ro.hyos.device)" in
    y2s|y2slte|z3s|x1s|x1slte) ;;
    *) exit 0 ;;
esac
mkdir -p "$state"
exec > "$state/setup.log" 2>&1
boot=$(cat /proc/sys/kernel/random/boot_id)

if [ -f "$state/ready" ]; then
    if [ -x "$modules/zygisk_vector/cli" ] && [ ! -e "$modules/zygisk_vector/disable" ] &&
       [ -d "$modules/zygisksu" ] && [ ! -e "$modules/zygisksu/disable" ]; then
        status ready
    else
        status disabled
    fi
    exit 0
fi

if [ ! -f "$state/staged-boot" ]; then
    # Preserve an existing user-managed runtime and its configuration.
    for path in "$modules" "$updates"; do
        for id in zygisksu zygisk_vector zygisk_lsposed riru_lsposed zygisk_next zygisknext; do
            if [ -e "$path/$id" ]; then status existing_runtime; exit 0; fi
        done
    done
    if [ ! -x "$ksud" ]; then
        timeout 30 "$assets/ksud" install || fail 'KernelSU userspace installation failed.'
    fi
    [ -x "$ksud" ] || fail 'KernelSU userspace unavailable.'
    if [ ! -e /data/adb/metamodule ]; then
        timeout 60 "$ksud" module install "$assets/meta-overlayfs.zip" || fail 'Meta OverlayFS installation failed.'
    fi
    timeout 60 "$ksud" module install "$assets/NeoZygisk.zip" || fail 'NeoZygisk installation failed.'
    if ! timeout 60 "$ksud" module install "$assets/Vector.zip"; then
        "$ksud" module disable zygisksu || true
        fail 'Vector installation failed.'
    fi
    printf '%s\n' "$boot" > "$state/staged-boot.tmp"
    mv "$state/staged-boot.tmp" "$state/staged-boot"
    status reboot_required
    exit 0
fi

if [ "$(cat "$state/staged-boot")" = "$boot" ]; then status reboot_required; exit 0; fi
cli="$modules/zygisk_vector/cli"
[ -x "$cli" ] || fail 'Vector did not activate after restart.'
[ ! -e "$modules/zygisk_vector/disable" ] && [ ! -e "$modules/zygisksu/disable" ] || {
    status disabled
    exit 0
}
attempts=0
until timeout 8 "$cli" status; do
    attempts=$((attempts + 1))
    [ "$attempts" -lt 5 ] || fail 'Vector daemon did not respond.'
    sleep 2
done

ceiler=com.sevtinge.hyperceiler
light=com.kiminonawa.HyperLight
catalogue=com.custombeta.fingerprintcataloge
for package in "$ceiler" "$light" "$catalogue"; do
    pm path "$package" | grep -q '^package:' || fail "Missing customization package $package."
done
# Keep the initial hooks on separate application processes. Vector owns further scope edits.
timeout 10 "$cli" scope add "$ceiler" com.android.settings/0 || fail 'HyperCeiler scope setup failed.'
timeout 10 "$cli" scope add "$light" miui.systemui.plugin/0 || fail 'HyperLight scope setup failed.'
timeout 10 "$cli" scope add "$catalogue" com.android.systemui/0 || fail 'Fingerprint Catalogue scope setup failed.'
timeout 10 "$cli" modules enable "$ceiler" "$light" "$catalogue" || fail 'Vector could not enable the customization apps.'
bridge=io.hyos.exynoshub.settingsbridge
if pm path "$bridge" | grep -q '^package:'; then
    timeout 10 "$cli" scope add "$bridge" com.android.settings/0 || fail 'Hub Settings scope setup failed.'
    timeout 10 "$cli" modules enable "$bridge" || fail 'Vector could not enable the Hub Settings entry.'
fi
touch "$state/ready"
status ready
