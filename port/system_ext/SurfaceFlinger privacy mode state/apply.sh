#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# At30c's HyOS990 0.2.7 restores the AArch64 store in
# MiSurfaceFlingerImpl::setPrivacyMode so the mode is not logged every frame.
# Reproduce the single-instruction difference from the pinned release.
set -Eeuo pipefail
library="$HYOS_PARTITION_DIR/lib64/libmisurfaceflinger.so"
sha256sum -c --status <<< "0c217134a3c1b82b630bfce4fc9f2b7b20d8197f75baf65319db0f1a25461e97  $library"
printf '\x74\xba\x04\xb9' | dd of="$library" bs=1 seek=407248 conv=notrunc status=none
sha256sum -c --status <<< "7a6da16bc1be4b46057208aca449b677dc2695fe736f461702adcb6281ea7385  $library"
