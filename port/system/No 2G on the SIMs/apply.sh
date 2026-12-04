#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Guard the binder transaction numbers used by At30c's per-subscription fix.
set -Eeuo pipefail
framework="$HYOS_EXTRACT_HYPEROS/fs/system/system/framework/framework.jar"
sha256sum -c --status <<< "bfe477943ca7c58ea151897b2498f705ec4e9470ae727b6aa7d18305d342f5b8  $framework" || {
    printf 'Error: verify the ITelephony transaction numbers for this donor build.\n' >&2
    exit 1
}
