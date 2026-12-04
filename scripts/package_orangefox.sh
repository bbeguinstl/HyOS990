#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Package a HyOS990 OrangeFox build as an Odin AP archive.
set -Eeuo pipefail
root=$(cd -- "${BASH_SOURCE[0]%/*}/.." && pwd)
source "$root/scripts/dependencies.sh"
source "$root/scripts/device.sh"
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }
usage='Usage: scripts/package_orangefox.sh [--device z3s|x1slte|x1s|y2s|y2slte] RECOVERY_IMAGE OUTPUT_DIRECTORY'
device=z3s
if [[ ${1:-} == --device ]]; then
    [[ $# == 4 ]] || fail "$usage"
    device=$2
    shift 2
fi
[[ $# == 2 && -f $1 ]] || fail "$usage"
case $device in z3s|x1slte|x1s|y2s|y2slte) ;; *) fail "$usage" ;; esac
recovery=$(readlink -f -- "$1")
hyos_check_dependencies recovery-images build
hyos_check_dependencies avb
hyos_load_device "$device"
vendor="$HYOS_OUT_DIR/extract/lineage/$HYOS_DEV_VENDOR_CODENAME/$(hyos_catalog VENDOR_VERSION)/stock"
kernel="$HYOS_OUT_DIR/kernel/out-lineage/$device"
[[ -f $vendor/vbmeta.img && -f $vendor/boot.img ]] || fail "Extract the pinned LineageOS package for $device first."
[[ $(stat -c %s -- "$recovery") == 69009408 ]] || fail "Unexpected $device recovery partition size."
grep -qx "device=$device" "$kernel/origin.txt" || fail "Build the $device kernel first."
(cd "$kernel" && sha256sum -c --quiet SHA256SUMS)

mkdir -p -- "$2"
dest=$(readlink -f -- "$2")
work=$(mktemp -d "$dest/.orangefox.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
"$root/scripts/bootimg.sh" boot-unpack "$recovery" "$work/unpacked"
cmp -s -- "$kernel/Image" "$work/unpacked/kernel" &&
    cmp -s -- "$kernel/dtb.img" "$work/unpacked/dtb" &&
    cmp -s -- "$kernel/dtbo.img" "$work/unpacked/recovery_dtbo" ||
    fail "Recovery does not contain the $device kernel and device trees."
cmp -s <(od -An -tu4 -j44 -N4 "$recovery") <(od -An -tu4 -j44 -N4 "$vendor/boot.img") ||
    fail 'Recovery and ROM boot image have different OS version or patch level.'
cp -- "$recovery" "$work/recovery.img"
avbroot avb verify -i "$work/recovery.img"
"$root/scripts/patch_vbmeta.sh" "$vendor/vbmeta.img" "$work/vbmeta.img"

mkdir -p -- "$work/cache/recovery"
printf '%s\n' --data_resizing --delete_apn_changes > "$work/cache/recovery/command"
truncate -s 629145600 "$work/cache.raw.img"
mke2fs -q -t ext4 -b 4096 -I 256 -m 0 -L cache \
    -O none,has_journal,ext_attr,resize_inode,dir_index,filetype,extent,sparse_super,large_file,uninit_bg \
    -E lazy_itable_init=0,lazy_journal_init=0 -d "$work/cache" "$work/cache.raw.img"
img2simg "$work/cache.raw.img" "$work/cache.img"
name=OrangeFox_${device}_recovery.tar
tar --format=ustar --owner=0 --group=0 -C "$work" -cf "$work/$name" recovery.img vbmeta.img cache.img
(cd "$work" && sha256sum -- "$name" > "$name.sha256")
mv -- "$work/$name" "$work/$name.sha256" "$dest/"
printf '%s\n' "$dest/$name"
