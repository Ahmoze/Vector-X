#!/system/bin/sh
# Vector-X Service Launcher, Conditional SEPolicy Fallback & Stability Watchdog

MODDIR=$(cd "${0%/*}" && pwd)
cd "$MODDIR" || exit 1

# Ensure /data/adb is searchable for system user (UID 1000)
chmod 711 /data/adb 2>/dev/null

MAX_SUPPORTED_SDK=37
BASE_DIR="/data/adb/lspd"
GUARD_DIR="$BASE_DIR/.boot_guard"
LOG_DIR="$BASE_DIR/log"
LOG_FILE="$LOG_DIR/boot_guard.log"

log_guard() {
    mkdir -p "$LOG_DIR" 2>/dev/null
    ts=$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || printf 'service')
    printf '[%s] [service] %s\n' "$ts" "$1" >> "$LOG_FILE" 2>/dev/null
}

read_state() {
    if [ -f "$GUARD_DIR/$1" ]; then
        tr -d '\r\n' < "$GUARD_DIR/$1" 2>/dev/null
    fi
}

write_state() {
    mkdir -p "$GUARD_DIR" 2>/dev/null
    chmod 700 "$GUARD_DIR" 2>/dev/null
    printf '%s\n' "$2" > "$GUARD_DIR/$1" 2>/dev/null
    chmod 600 "$GUARD_DIR/$1" 2>/dev/null
}

# Check whether Vector-X sepolicy.rule was already loaded at pre-init by Magisk/KSU/APatch.
# Calling `magiskpolicy --live --apply` redundantly triggers a native SIGABRT tombstone on
# Magisk v31.1 + Android 17 (FORTIFY: fread: null FILE*).
sepolicy_preloaded() {
    magisk_path=$(magisk --path 2>/dev/null)
    for preinit_rule in \
        "/metadata/watchdog/magisk/sepolicy.rule" \
        "${magisk_path:+$magisk_path/.magisk/preinit/sepolicy.rule}"; do
        if [ -n "$preinit_rule" ] && [ -f "$preinit_rule" ]; then
            if grep -q "type xposed_file" "$preinit_rule" 2>/dev/null && \
               grep -q "type xposed_data" "$preinit_rule" 2>/dev/null; then
                return 0
            fi
        fi
    done

    # KernelSU and APatch apply enabled module sepolicy.rule files natively during pre-init.
    if [ -n "${KSU:-}" ] || [ -n "${APATCH:-}" ] || \
       [ -x "/data/adb/ksud" ] || [ -x "/data/adb/apd" ]; then
        if [ ! -x "/data/adb/magisk/magiskpolicy" ]; then
            return 0
        fi
    fi

    return 1
}

apply_sepolicy_if_needed() {
    [ -f "$MODDIR/sepolicy.rule" ] || return 0
    if sepolicy_preloaded; then
        return 0
    fi

    if [ -x "/data/adb/magisk/magiskpolicy" ]; then
        /data/adb/magisk/magiskpolicy --live --apply "$MODDIR/sepolicy.rule" >/dev/null 2>&1
    elif [ -x "/data/adb/ksu/bin/magiskpolicy" ]; then
        /data/adb/ksu/bin/magiskpolicy --live --apply "$MODDIR/sepolicy.rule" >/dev/null 2>&1
    elif [ -x "/data/adb/ap/bin/magiskpolicy" ]; then
        /data/adb/ap/bin/magiskpolicy --live --apply "$MODDIR/sepolicy.rule" >/dev/null 2>&1
    elif command -v magiskpolicy >/dev/null 2>&1 && [ "$(command -v magiskpolicy)" != "/product/bin/magiskpolicy" ]; then
        magiskpolicy --live --apply "$MODDIR/sepolicy.rule" >/dev/null 2>&1
    elif command -v supolicy >/dev/null 2>&1; then
        supolicy --live --apply "$MODDIR/sepolicy.rule" >/dev/null 2>&1
    fi
}

wait_for_stable_boot() {
    # Wait up to 600s for boot_completed (covers slow first-boot dexopt after major OTA).
    ticks=0
    while [ "$(getprop sys.boot_completed 2>/dev/null | tr -d '\r\n')" != "1" ]; do
        ticks=$((ticks + 1))
        [ "$ticks" -ge 300 ] && return 1
        sleep 2
    done

    ss_pid=$(pidof system_server 2>/dev/null | awk '{print $1}')
    [ -n "$ss_pid" ] || return 1

    sleep 25

    [ "$(getprop sys.boot_completed 2>/dev/null | tr -d '\r\n')" = "1" ] || return 1
    ss_pid_after=$(pidof system_server 2>/dev/null | awk '{print $1}')
    [ -n "$ss_pid_after" ] && [ "$ss_pid" = "$ss_pid_after" ]
}

wait_for_vab_merge() {
    if [ "$(getprop ro.virtual_ab.enabled 2>/dev/null | tr -d '\r\n')" != "true" ]; then
        return 0
    fi
    waited=0
    while [ "$waited" -lt 180 ]; do
        merging=$(getprop sys.update.merges_in_progress 2>/dev/null | tr -d '\r\n')
        if [ "$merging" != "1" ] && [ "$merging" != "true" ]; then
            break
        fi
        sleep 5
        waited=$((waited + 5))
    done
    return 0
}

# Respect Boot Guard bypass set by post-fs-data.sh before Zygote started.
if [ -f "$GUARD_DIR/bypass" ]; then
    REASON=$(read_state "bypass_reason")
    CUR_SDK=$(getprop ro.build.version.sdk 2>/dev/null | tr -d '\r\n')
    CUR_FP=$(getprop ro.build.fingerprint 2>/dev/null | tr -d '\r\n')
    ATTEMPTS=$(read_state "boot_attempts")
    log_guard "Skipping Vector-X daemon launch (bypass active: reason=${REASON:-unknown}, sdk=$CUR_SDK, attempts=${ATTEMPTS:-0}, fp=$CUR_FP)."

    # Only auto-clear the one-shot major SDK upgrade bypass after a clean boot + VAB merge.
    # Never auto-clear ota_bootloop or bootloop_protection; user must recover via action.sh or update.
    if [ "$REASON" = "sdk_upgrade_first_boot" ]; then
        (
            if wait_for_stable_boot; then
                wait_for_vab_merge
                sdk_now=$(getprop ro.build.version.sdk 2>/dev/null | tr -d '\r\n')
                fp_now=$(getprop ro.build.fingerprint 2>/dev/null | tr -d '\r\n')
                [ -n "$fp_now" ] && write_state "verified_fingerprint" "$fp_now"
                [ -n "$sdk_now" ] && write_state "verified_sdk" "$sdk_now"
                write_state "boot_attempts" "0"
                case "$sdk_now" in
                    ''|*[!0-9]*)
                        log_guard "SDK upgrade boot completed (non-numeric SDK '$sdk_now'); keeping bypass."
                        ;;
                    *)
                        if [ "$sdk_now" -le "$MAX_SUPPORTED_SDK" ]; then
                            rm -f "$GUARD_DIR/bypass" "$GUARD_DIR/bypass_reason" 2>/dev/null
                            log_guard "SDK upgrade first boot & VAB merge complete (sdk=$sdk_now). Cleared one-shot bypass for next reboot."
                        else
                            write_state "bypass_reason" "unsupported_sdk"
                            log_guard "SDK upgrade completed on unsupported sdk=$sdk_now (> $MAX_SUPPORTED_SDK); keeping bypass."
                        fi
                        ;;
                esac
            else
                log_guard "SDK upgrade watchdog timed out or system_server restarted; keeping bypass."
            fi
        ) </dev/null >/dev/null 2>&1 &
    fi
    exit 0
fi

apply_sepolicy_if_needed

# Start the daemon directly in the background within a private mount namespace
if [ -x "/data/adb/magisk/busybox" ]; then
    nohup /data/adb/magisk/busybox unshare --propagation slave -m "$MODDIR/daemon" "$@" </dev/null >/dev/null 2>&1 &
elif [ -x "/data/adb/ksu/bin/busybox" ]; then
    nohup /data/adb/ksu/bin/busybox unshare --propagation slave -m "$MODDIR/daemon" "$@" </dev/null >/dev/null 2>&1 &
elif [ -x "/data/adb/ap/bin/busybox" ]; then
    nohup /data/adb/ap/bin/busybox unshare --propagation slave -m "$MODDIR/daemon" "$@" </dev/null >/dev/null 2>&1 &
elif command -v busybox >/dev/null 2>&1; then
    nohup busybox unshare --propagation slave -m "$MODDIR/daemon" "$@" </dev/null >/dev/null 2>&1 &
else
    nohup unshare -m /system/bin/sh -c 'mount -o rslave none / 2>/dev/null; exec "$0" "$@"' "$MODDIR/daemon" "$@" </dev/null >/dev/null 2>&1 &
fi

# Lightweight stability watchdog: record verified build only after boot_completed + 25s stable system_server.
(
    if wait_for_stable_boot; then
        fp_now=$(getprop ro.build.fingerprint 2>/dev/null | tr -d '\r\n')
        sdk_now=$(getprop ro.build.version.sdk 2>/dev/null | tr -d '\r\n')
        [ -n "$fp_now" ] && write_state "verified_fingerprint" "$fp_now"
        [ -n "$sdk_now" ] && write_state "verified_sdk" "$sdk_now"
        write_state "boot_attempts" "0"
        if [ ! -f "$GUARD_DIR/bypass" ]; then
            rm -f "$GUARD_DIR/bypass_reason" 2>/dev/null
        fi
        log_guard "Healthy boot verified (sdk=$sdk_now, fp=$fp_now). Reset boot_attempts=0."
    else
        log_guard "Stability watchdog did not observe a stable system_server after boot_completed."
    fi
) </dev/null >/dev/null 2>&1 &
