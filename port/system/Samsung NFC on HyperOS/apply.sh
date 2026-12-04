#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# At30c's HyOS990 0.2.7 adds the HyperOS pangu Nfc_st app at /system/app and
# makes its startup probe see the actual Samsung NFC character device.
set -Eeuo pipefail
root=$(cd -- "$HYOS_MODULE_DIR/../../.." && pwd)
source "$root/scripts/dependencies.sh"
vendor="$HYOS_PORT_DIR/vendor"
app="$HYOS_EXTRACT_HYPEROS/fs/product/pangu/system/app/Nfc_st/Nfc_st.apk"
sha256sum -c --status <<EOF_HASH
3147ea8bd6e857bb90e16af87982db62ab0d6d62558c280c5feeafd73c65f56d  $app
90823eb5bb6093467190f6193e0b8751f77474845493942871ae6ff67d17c8ad  $vendor/bin/hw/android.hardware.nfc-service.sec
EOF_HASH
image=$(bash "$root/scripts/upstream_vendor_027.sh")
install -D -m 0644 -- "$app" "$HYOS_PARTITION_DIR/system/app/Nfc_st/Nfc_st.apk"
dump.erofs --cat --path=/etc/init/hyos_nfc.rc "$image" > "$vendor/etc/init/hyos_nfc.rc"
chmod 0644 "$vendor/etc/init/hyos_nfc.rc"
printf '%s\n' 'mi_nfc u:object_r:nfc_service:s0' >> "$vendor/etc/selinux/vendor_service_contexts"
