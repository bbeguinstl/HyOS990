#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Adapted from At30c's HyOS990 0.2.7. Use the per-subscription ENABLE_2G
# restriction so HyperOS can still update the separate user network-mode mask.
reason=3
mask=1015732
expected=000f7fb4
# Frozen for the checked OS4.0.5.0.XPACNXM ITelephony interface.
get=93
set=94
attempts=0
while [ "$attempts" -lt 36 ]; do
    for id in $(dumpsys isub | sed -nE 's/.*SubscriptionInfoInternal: id=([0-9]+) .*/\1/p' | sort -u); do
        case $(service call phone "$get" i32 "$id" i32 "$reason") in
            *"$expected"*) continue ;;
        esac
        service call phone "$set" i32 "$id" i32 "$reason" i64 "$mask" s16 com.android.shell >/dev/null 2>&1
        case $(service call phone "$get" i32 "$id" i32 "$reason") in
            *"$expected"*) log -t hyos_no2g "subscription $id: 2G disabled" ;;
        esac
    done
    attempts=$((attempts + 1))
    sleep 5
done
