#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Stage the OrangeFox tree for the Galaxy S20 Ultra from the common HyOS990 tree.
set -Eeuo pipefail
root=$(cd -- "${BASH_SOURCE[0]%/*}/.." && pwd)
hyos=$(cd -- "${HYOS990_DIR:-$root/../HyOS990}" && pwd)
source "$hyos/scripts/dependencies.sh"
source "$hyos/scripts/device.sh"
hyos_load_device z3s
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }
[[ $# == 1 && ! -e $1 ]] || fail 'Usage: prepare_z3s.sh NEW_DEVICE_DIRECTORY'
dest=$1
common="$root/device/samsung/y2s"
extraction="$HYOS_OUT_DIR/extract/lineage/$HYOS_DEV_VENDOR_CODENAME/$(hyos_catalog VENDOR_VERSION)"
vendor="$extraction/fs/vendor"
kernel="$HYOS_OUT_DIR/kernel/out-lineage/z3s"
[[ -f $extraction/.stamps/extract.done ]] || fail 'Extract the pinned z3s vendor in HyOS990 first.'
[[ -s $kernel/origin.txt ]] && grep -qx 'device=z3s' "$kernel/origin.txt" ||
    fail 'Build the z3s kernel in HyOS990 first.'
(cd "$kernel" && sha256sum -c --quiet SHA256SUMS)

mkdir -p -- "$(dirname -- "$dest")"
stage=$(mktemp -d "${dest}.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cp -a -- "$common"/{Android.mk,AndroidProducts.mk,BoardConfig.mk,device.mk,recovery,recovery.fstab,sepolicy,vendor.prop,vendorsetup.sh} "$stage/"
cp -- "$common/twrp_y2s.mk" "$stage/twrp_z3s.mk"
sed -i 's/y2s/z3s/g' "$stage"/{Android.mk,AndroidProducts.mk}
sed -i 's/^PRODUCT_MODEL :=.*/PRODUCT_MODEL := SM-G988B/' "$stage/twrp_z3s.mk"
sed -i 's/^HYOS_VARIANT :=.*/HYOS_VARIANT := z3s/; s/^BOARD_KERNEL_PAGESIZE := 4096$/BOARD_KERNEL_PAGESIZE := 2048/' "$stage/BoardConfig.mk"
sed -i 's/export FOX_VARIANT=.*/export FOX_VARIANT=z3s/' "$stage/vendorsetup.sh"
mkdir -p -- "$stage/prebuilt/z3s"
cp -- "$kernel"/{Image,dtb.img,dtbo.img,origin.txt,SHA256SUMS} "$stage/prebuilt/z3s/"

tee_dir="$stage/recovery/root/vendor"
gatekeeper=bin/hw/android.hardware.gatekeeper-service.teegris
source_manifest="$common/recovery/root/vendor/TEE-SHA256SUMS"
(cd "$tee_dir" && sha256sum -c --quiet "$source_manifest")
# The bundled HIDL bridge links against these vendor libraries. Check them before
# reusing it. The device-specific trusted applications come from the z3s vendor.
for lib in libhidlbase.so libutils.so libcutils.so libbase.so libc++.so libgatekeeper.so libteecl.so; do
    cmp -s -- "$tee_dir/lib64/$lib" "$vendor/lib64/$lib" ||
        fail "Gatekeeper link input differs: $lib. Rebuild the HIDL service for z3s."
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
    printf 'origin=HyOS990 z3s vendor %s\n' "$(hyos_catalog VENDOR_VERSION)"
    sed -n '/^gatekeeper: /p' "$common/recovery/root/vendor/TEE-ORIGIN"
} > "$tee_dir/TEE-ORIGIN"
mv -T -- "$stage" "$dest"
trap - EXIT
printf '%s\n' "$dest"
