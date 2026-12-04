#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# HyperOS adds a second AKM for firmware-managed WPA3 upgrades. On the SM-G986B
# Broadcom firmware this switches a WPA2-only connection to SAE authentication
# before association. Disable the offload while retaining the normal framework
# selection of WPA2-PSK and WPA3-SAE.
set -Eeuo pipefail
root=$(cd -- "$HYOS_MODULE_DIR/../../.." && pwd)
source "$root/scripts/dependencies.sh"
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }
hyos_check_dependencies apex check-deps
avb="$root/scripts/avb.sh"
sign=${HYOS_SIGN_APK:-$root/scripts/sign_apk.sh}
work=$(mktemp -d "$HYOS_BUILD_DIR/wifi.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
image="$work/raw.img"
jar=/javalib/service-wifi.jar
source_apex="$HYOS_EXTRACT_HYPEROS/fs/system/system/apex/com.android.wifi.capex"
unzip -p "$source_apex" original_apex > "$work/wifi.apex"
unzip -p "$work/wifi.apex" apex_payload.img > "$work/payload.img"
avbroot avb unpack -q -i "$work/payload.img" --output-info "$work/payload.toml" --output-raw "$image"
debugfs -R "dump $jar $work/original.jar" "$image" >/dev/null
debugfs -R "ea_get -f $work/selinux $jar security.selinux" "$image" >/dev/null
test -s "$work/selinux"
metadata=$(debugfs -R "stat $jar" "$image")
read -r uid gid < <(awk '/^User:/ { print $2, $4 }' <<< "$metadata")
mode=$(sed -n 's/.*Mode: *\([0-7]*\).*/\1/p' <<< "$metadata")
[[ $uid =~ ^[0-9]+$ && $gid =~ ^[0-9]+$ && $mode =~ ^[0-7]+$ ]] || fail 'Unreadable jar metadata.'
apktool d -q -f -r -o "$work/classes" "$work/original.jar"
globals="$work/classes/smali/com/android/server/wifi/WifiGlobals.smali"
perl -0pi -e '
    my $edits = s{(\.method public isWpa3SaeUpgradeOffloadEnabled\(\)Z\n\s*\.locals 0\n)\s*\.line \d+\n\s*iget-boolean p0, p0, Lcom/android/server/wifi/WifiGlobals;->mIsWpa3SaeUpgradeOffloadEnabled:Z(\s*return p0\s*\.end method)}{${1}    const/4 p0, 0x0$2}s;
    die "Unexpected WifiGlobals getter ($edits matches)\n" unless $edits == 1;
' "$globals"
apktool b -q --copy-original -o "$work/patched.jar" "$work/classes"
before=$("$root/scripts/dex_info.sh" "$work/original.jar" --classes)
after=$("$root/scripts/dex_info.sh" "$work/patched.jar" --classes)
[[ $before == "$after" ]] || fail 'Wi-Fi framework class count changed.'
"$sign" align "$work/patched.jar"
read -r blocks free < <(dumpe2fs -h "$image" 2>/dev/null | awk -F: '/^Block count/ { total=$2 } /^Free blocks/ { print total, $2 }')
need=$(( ($(stat -c %s "$work/patched.jar") + 4095) / 4096 + 64 ))
if (( free < need )); then
    resize2fs -f "$image" "$((blocks + need))" >/dev/null
fi
printf '%s\n' "rm $jar" "write $work/patched.jar $jar" "set_inode_field $jar uid $uid" \
    "set_inode_field $jar gid $gid" "set_inode_field $jar mode $(printf 0%o $((8#100000 | 8#$mode)))" \
    "ea_set -f $work/selinux $jar security.selinux" > "$work/ext4.cmds"
debugfs -w -f "$work/ext4.cmds" "$image" >/dev/null
e2fsck -fn "$image" >/dev/null
debugfs -R "dump $jar $work/check.jar" "$image" >/dev/null
cmp -- "$work/patched.jar" "$work/check.jar"
debugfs -R "ea_get -f $work/check.selinux $jar security.selinux" "$image" >/dev/null
cmp -- "$work/selinux" "$work/check.selinux"
"$avb" sign "$image" '' "$work/payload.img"
key=$("$avb" pubkey)
avbroot avb verify -i "$image" -p "$key" --log-level error
mv -- "$image" "$work/apex_payload.img"
cp -- "$key" "$work/apex_pubkey"
zip -q -d "$work/wifi.apex" apex_payload.img apex_pubkey
(cd "$work" && zip -q -0 -X wifi.apex apex_payload.img apex_pubkey)
"$sign" sign "$work/wifi.apex"
dest="$HYOS_OUTPUT_DIR/system/system/apex"
mkdir -p -- "$dest"
cp -- "$work/wifi.apex" "$dest/com.android.wifi.apex"
