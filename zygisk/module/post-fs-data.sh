#!/system/bin/sh
# Vector-X Persistent OTA & Bootloop-Safe Boot Guard (runs before Zygote)

MODDIR=$(cd "${0%/*}" && pwd)
cd "$MODDIR" || exit 1

# Ensure /data/adb is traversable for system_server (UID 1000).
# Magisk's fix_env resets /data/adb to 0700 during Install to Inactive Slot (OTA).
chmod 711 /data/adb 2>/dev/null

# Known maximum tested Android SDK API level (Android 17 = SDK 37).
MAX_SUPPORTED_SDK=37

BASE_DIR="/data/adb/lspd"
GUARD_DIR="$BASE_DIR/.boot_guard"
LOG_DIR="$BASE_DIR/log"
LOG_FILE="$LOG_DIR/boot_guard.log"

mkdir -p "$BASE_DIR" 2>/dev/null
chmod 771 "$BASE_DIR" 2>/dev/null
mkdir -p "$GUARD_DIR" 2>/dev/null
chmod 700 "$GUARD_DIR" 2>/dev/null
chown 0:0 "$GUARD_DIR" 2>/dev/null

read_state() {
    if [ -f "$GUARD_DIR/$1" ]; then
        tr -d '\r\n' < "$GUARD_DIR/$1" 2>/dev/null
    fi
}

write_state() {
    printf '%s\n' "$2" > "$GUARD_DIR/$1" 2>/dev/null
    chmod 600 "$GUARD_DIR/$1" 2>/dev/null
}

log_guard() {
    mkdir -p "$LOG_DIR" 2>/dev/null
    ts=$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null || printf 'boot')
    printf '[%s] [post-fs-data] %s\n' "$ts" "$1" >> "$LOG_FILE" 2>/dev/null
}

enable_bypass() {
    reason="$1"
    write_state "bypass_reason" "$reason"
    write_state "bypass" "1"
    log_guard "BYPASS ENABLED: reason=$reason sdk=$CURRENT_SDK attempts=$BOOT_ATTEMPTS fp=$CURRENT_FP"
}

clear_bypass() {
    rm -f "$GUARD_DIR/bypass" "$GUARD_DIR/bypass_reason" 2>/dev/null
}

CURRENT_FP=$(getprop ro.build.fingerprint 2>/dev/null | tr -d '\r\n')
CURRENT_SDK=$(getprop ro.build.version.sdk 2>/dev/null | tr -d '\r\n')
SAFE_MODE_PERSIST=$(getprop persist.sys.safemode 2>/dev/null | tr -d '\r\n')
SAFE_MODE_BOOT=$(getprop ro.boot.safe_mode 2>/dev/null | tr -d '\r\n')

VERIFIED_FP=$(read_state "verified_fingerprint")
VERIFIED_SDK=$(read_state "verified_sdk")
PREV_REASON=$(read_state "bypass_reason")
RAW_ATTEMPTS=$(read_state "boot_attempts")

case "$RAW_ATTEMPTS" in
    ''|*[!0-9]*) BOOT_ATTEMPTS=0 ;;
    *) BOOT_ATTEMPTS="$RAW_ATTEMPTS" ;;
esac
BOOT_ATTEMPTS=$((BOOT_ATTEMPTS + 1))
write_state "boot_attempts" "$BOOT_ATTEMPTS"

# Preserve latched recovery bypasses until cleared via action.sh or flashing an update.
if [ -f "$GUARD_DIR/bypass" ] && { [ "$PREV_REASON" = "ota_bootloop" ] || [ "$PREV_REASON" = "bootloop_protection" ]; }; then
    log_guard "Latched bypass active ($PREV_REASON); keeping Vector-X bypassed (attempts=$BOOT_ATTEMPTS)."
    exit 0
fi

# 1. Android Safe Mode -> transient bypass for this boot only.
if [ "$SAFE_MODE_PERSIST" = "1" ] || [ "$SAFE_MODE_BOOT" = "1" ]; then
    enable_bypass "android_safe_mode"
    exit 0
fi

# 2. Unsupported future Android SDK guard.
case "$CURRENT_SDK" in
    ''|*[!0-9]*) ;;
    *)
        if [ "$CURRENT_SDK" -gt "$MAX_SUPPORTED_SDK" ]; then
            enable_bypass "unsupported_sdk"
            exit 0
        fi
        ;;
esac

# 3. Major Android SDK upgrade -> one-shot first-boot bypass so dexopt & VAB merge finish cleanly.
if [ -n "$VERIFIED_SDK" ] && [ -n "$CURRENT_SDK" ] && [ "$CURRENT_SDK" != "$VERIFIED_SDK" ]; then
    enable_bypass "sdk_upgrade_first_boot"
    exit 0
fi

# 4. Minor OTA (same SDK, changed build fingerprint) -> allow 1st boot, 1-strike fast-fail on 2nd.
if [ -n "$VERIFIED_FP" ] && [ -n "$CURRENT_FP" ] && [ "$CURRENT_FP" != "$VERIFIED_FP" ]; then
    if [ "$BOOT_ATTEMPTS" -ge 2 ]; then
        enable_bypass "ota_bootloop"
        exit 0
    fi
    clear_bypass
    log_guard "Minor OTA detected (1st boot allowed, 1-strike guard armed): old_fp=$VERIFIED_FP new_fp=$CURRENT_FP"
    exit 0
fi

# 5. Normal boot (or initial unverified install) -> 2-strike bootloop guard (bypass on 3rd attempt).
if [ "$BOOT_ATTEMPTS" -ge 3 ]; then
    enable_bypass "bootloop_protection"
    exit 0
fi

clear_bypass
exit 0
