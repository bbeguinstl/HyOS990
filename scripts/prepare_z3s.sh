#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Compatibility entry point for the Galaxy S20 Ultra.
set -Eeuo pipefail
root=$(cd -- "${BASH_SOURCE[0]%/*}" && pwd)
exec "$root/prepare_device.sh" z3s "$@"
