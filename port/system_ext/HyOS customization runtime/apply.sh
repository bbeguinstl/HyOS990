#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail
contexts="$HYOS_PARTITION_DIR/etc/selinux/system_ext_property_contexts"
test -f "$contexts"
printf '\nsys.hyos.customization u:object_r:system_prop:s0 exact string\n' >> "$contexts"
