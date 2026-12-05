#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -Eeuo pipefail
archive="${HYOS_BOOT_ANIMATION_ZIP:-$HYOS_OUT_DIR/downloads/exynos990-hub/Hyper-X-Life-V2-bootanimation.zip}"
sha256sum --check --status <<< "57166f7612314c89d8b8737648a54e7e76f28f2001c7133712e206471cd6586c  $archive"
unzip -tq "$archive" >&2
target="$HYOS_PARTITION_DIR/media/bootanimation.zip"
[[ -f "$target" ]] || { printf 'Donor product boot animation missing.\n' >&2; exit 1; }
install -m 0644 -- "$archive" "$target"
