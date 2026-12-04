#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Stage an Exynos 990 OrangeFox device tree from the common HyOS990 tree.
set -Eeuo pipefail
root=$(cd -- "${BASH_SOURCE[0]%/*}/.." && pwd)
hyos=$(cd -- "${HYOS990_DIR:-$root/../HyOS990}" && pwd)
source "$hyos/scripts/dependencies.sh"
source "$hyos/scripts/device.sh"
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }
[[ $# == 2 && ! -e $2 ]] || fail 'Usage: prepare_device.sh z3s|x1slte|y2s|y2slte NEW_DEVICE_DIRECTORY'
device=$1 dest=$2
case $device in z3s|x1slte|y2s|y2slte) ;; *) fail 'Use z3s, x1slte, y2s or y2slte.' ;; esac
hyos_load_device "$device"
common="$root/device/samsung/y2s"
extraction="$HYOS_OUT_DIR/extract/lineage/$HYOS_DEV_VENDOR_CODENAME/$(hyos_catalog VENDOR_VERSION)"
vendor="$extraction/fs/vendor"
kernel="$HYOS_OUT_DIR/kernel/out-lineage/$device"
[[ -f $extraction/.stamps/extract.done ]] || fail "Extract the pinned vendor for $device in HyOS990 first."
[[ -s $kernel/origin.txt ]] && grep -qx "device=$device" "$kernel/origin.txt" ||
    fail "Build the $device kernel in HyOS990 first."
(cd "$kernel" && sha256sum -c --quiet SHA256SUMS)

mkdir -p -- "$(dirname -- "$dest")"
stage=$(mktemp -d "${dest}.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cp -a -- "$common"/{Android.mk,AndroidProducts.mk,BoardConfig.mk,device.mk,recovery,recovery.fstab,sepolicy,vendor.prop,vendorsetup.sh} "$stage/"
cp -- "$common/twrp_y2s.mk" "$stage/twrp_$device.mk"
sed -i "s/y2s/$device/g" "$stage"/{Android.mk,AndroidProducts.mk}
sed -i "s/^PRODUCT_MODEL :=.*/PRODUCT_MODEL := SM-$HYOS_DEV_MODEL/" "$stage/twrp_$device.mk"
sed -i "s/^HYOS_VARIANT :=.*/HYOS_VARIANT := $device/; s/^BOARD_KERNEL_PAGESIZE := 4096$/BOARD_KERNEL_PAGESIZE := 2048/" "$stage/BoardConfig.mk"
sed -i "s/export FOX_VARIANT=.*/export FOX_VARIANT=$device/" "$stage/vendorsetup.sh"
mkdir -p -- "$stage/prebuilt/$device"
cp -- "$kernel"/{Image,dtb.img,dtbo.img,origin.txt,SHA256SUMS} "$stage/prebuilt/$device/"

tee_dir="$stage/recovery/root/vendor"
gatekeeper=bin/hw/android.hardware.gatekeeper-service.teegris
source_manifest="$common/recovery/root/vendor/TEE-SHA256SUMS"
(cd "$tee_dir" && sha256sum -c --quiet "$source_manifest")
# The bundled HIDL bridge links against these vendor libraries. Check them before
# reusing it. The device-specific trusted applications come from the selected vendor.
for lib in libhidlbase.so libutils.so libcutils.so libbase.so libc++.so libgatekeeper.so libteecl.so; do
    cmp -s -- "$tee_dir/lib64/$lib" "$vendor/lib64/$lib" ||
        fail "Gatekeeper link input differs: $lib. Rebuild the HIDL service for $device."
done
mapfile -t tee_files < <(cut -c67- "$source_manifest")
for file in "${tee_files[@]}"; do
    [[ $file == "$gatekeeper" ]] || cp -L -- "$vendor/$file" "$tee_dir/$file"
done
for file in "$tee_dir"/firmware/*; do
    cp -L -- "$vendor/firmware/${file##*/}" "$file"
done
(cd "$tee_dir" && sha256sum -- "${tee_files[@]}") > "$tee_dir/TEE-SHA256SUMS"
{
    printf 'origin=HyOS990 %s vendor %s\n' "$device" "$(hyos_catalog VENDOR_VERSION)"
    sed -n '/^gatekeeper: /p' "$common/recovery/root/vendor/TEE-ORIGIN"
} > "$tee_dir/TEE-ORIGIN"
mv -T -- "$stage" "$dest"
trap - EXIT
printf '%s\n' "$dest"
