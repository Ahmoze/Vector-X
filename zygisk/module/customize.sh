SKIPUNZIP=1

# =========================================================
# Utils functions to extract and verify installation package

TMPDIR_FOR_VERIFY="$TMPDIR/.vunzip"
mkdir "$TMPDIR_FOR_VERIFY"

abort_verify() {
  ui_print "*********************************************************"
  ui_print "! $1"
  ui_print "! This zip may be corrupted, please try downloading again"
  abort    "*********************************************************"
}

# Usage: extract <zip> <file> <target dir> [junk_paths: true|false]
extract() {
  local zip="$1"
  local file="$2"
  local dir="$3"
  local junk_paths="${4:-false}" # Defaults to false if not provided
  local opts="-o"
  local file_path hash_path file_basename

  file_basename=$(basename "$file")

  if [ "$junk_paths" = "true" ]; then
    opts="-oj"
    file_path="$dir/$file_basename"
    hash_path="${TMPDIR_FOR_VERIFY}/$file_basename.sha256"
  else
    file_path="$dir/$file"
    hash_path="${TMPDIR_FOR_VERIFY}/$file.sha256"
  fi

  # Extract the file and its hash
  unzip $opts "$zip" "$file" -d "$dir" >/dev/null 2>&1
  [ -f "$file_path" ] || abort_verify "Extracted $file does not exist"

  unzip $opts "$zip" "$file.sha256" -d "${TMPDIR_FOR_VERIFY}" >/dev/null 2>&1
  [ -f "$hash_path" ] || abort_verify "Hash file $file.sha256 does not exist"

  # Read the expected hash and verify it
  local expected_hash
  read -r expected_hash < "$hash_path"
  expected_hash="${expected_hash%% *}" # Strip anything after the actual hash string

  if ! echo "$expected_hash  $file_path" | sha256sum -c -s -; then
    abort_verify "Failed to verify $file"
  fi

  ui_print "- Verified $file"
}
# =========================================================

VERSION=$(grep_prop version "${TMPDIR}/module.prop")
ui_print "*********************************************************"
ui_print "*                                                       *"
ui_print "*               V E C T O R   P R O J E C T             *"
ui_print "*               ( The Ghost Protocol Edition )          *"
ui_print "*                                                       *"
ui_print "*********************************************************"
ui_print " "
ui_print "  [*] Initializing Vector-X (v${VERSION})"

# Disable existing LSPosed installation
LSPOSED_DIR="/data/adb/modules/zygisk_lsposed"
if [ -d "$LSPOSED_DIR" ]; then
    ui_print "*********************************************************"
    ui_print "LSPosed installation detected, disabling it for Vector"
    touch "$LSPOSED_DIR/disable"
    ui_print "*********************************************************"
fi

ui_print "  [*] Removing legacy traces (org.matrix.vector.manager)"
pm uninstall org.matrix.vector.manager >/dev/null 2>&1

# 1. Map architecture to standard ABI paths, eliminating duplicate logic
case "$ARCH" in
    arm|arm64)
        ABI32="armeabi-v7a"
        ABI64="arm64-v8a"
        ;;
    x86|x64)
        ABI32="x86"
        ABI64="x86_64"
        ;;
    *)
        abort "! Unsupported platform: $ARCH"
        ;;
esac
ui_print "  [*] Device Platform Detected: $ARCH ($ABI32 / $ABI64)"

ui_print "  [+] Extracting Core Zygisk Files..."
for file in module.prop action.sh post-fs-data.sh service.sh uninstall.sh sepolicy.rule framework/lspd.dex cli daemon.apk daemon manager.apk; do
    extract "$ZIPFILE" "$file" "$MODPATH"
done

ui_print "  [+] Extracting Native Bridge Libraries..."
mkdir -p "$MODPATH/zygisk"

# Extract 32-bit lib
extract "$ZIPFILE" "lib/$ABI32/libzygisk.so" "$MODPATH/zygisk" true
mv "$MODPATH/zygisk/libzygisk.so" "$MODPATH/zygisk/${ABI32}.so"

# Extract 64-bit lib if supported
if [ "$IS64BIT" = true ]; then
    extract "$ZIPFILE" "lib/$ABI64/libzygisk.so" "$MODPATH/zygisk" true
    mv "$MODPATH/zygisk/libzygisk.so" "$MODPATH/zygisk/${ABI64}.so"
fi

if [ "$API" -ge 29 ]; then
    ui_print "  [+] Extracting Android Runtime (dex2oat) binaries..."
    mkdir -p "$MODPATH/bin"

    # Extract 32-bit binaries
    extract "$ZIPFILE" "bin/$ABI32/dex2oat" "$MODPATH/bin" true
    extract "$ZIPFILE" "bin/$ABI32/liboat_hook.so" "$MODPATH/bin" true
    mv "$MODPATH/bin/dex2oat" "$MODPATH/bin/dex2oat32"
    mv "$MODPATH/bin/liboat_hook.so" "$MODPATH/bin/liboat_hook32.so"

    # Extract 64-bit binaries
    if [ "$IS64BIT" = true ]; then
        extract "$ZIPFILE" "bin/$ABI64/dex2oat" "$MODPATH/bin" true
        extract "$ZIPFILE" "bin/$ABI64/liboat_hook.so" "$MODPATH/bin" true
        mv "$MODPATH/bin/dex2oat" "$MODPATH/bin/dex2oat64"
        mv "$MODPATH/bin/liboat_hook.so" "$MODPATH/bin/liboat_hook64.so"
    fi

    ui_print "  [+] Deploying Anti-Detection Failsafes..."
    DEV_PATH=$(tr -dc 'a-z0-9' </dev/urandom | head -c 32)
    # Patch only if the file successfully exists
    [ -f "$MODPATH/daemon.apk" ] && sed -i "s/5291374ceda0aef7c5d86cd2a4f6a3ac/$DEV_PATH/g" "$MODPATH/daemon.apk"
    [ -f "$MODPATH/bin/dex2oat32" ] && sed -i "s/5291374ceda0aef7c5d86cd2a4f6a3ac/$DEV_PATH/" "$MODPATH/bin/dex2oat32"
    [ -f "$MODPATH/bin/dex2oat64" ] && sed -i "s/5291374ceda0aef7c5d86cd2a4f6a3ac/$DEV_PATH/" "$MODPATH/bin/dex2oat64"
else
    extract "$ZIPFILE" 'system.prop' "$MODPATH"
fi

ui_print "  [+] Configuring Strict File Permissions..."
set_perm_recursive "$MODPATH" 0 0 0755 0644
[ -d "$MODPATH/bin" ] && set_perm_recursive "$MODPATH/bin" 0 2000 0755 0755 u:object_r:xposed_file:s0

set_perm "$MODPATH/daemon" 0 0 0744
set_perm "$MODPATH/cli" 0 0 0744
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755

# Clear any prior Boot Guard bootloop/OTA bypass flag so flashing a fixed Vector-X update re-enables injection.
GUARD_DIR="/data/adb/lspd/.boot_guard"
if [ -d "$GUARD_DIR" ]; then
    ui_print "  [*] Clearing prior Boot Guard bypass state for fresh install/update..."
    rm -f "$GUARD_DIR/bypass" "$GUARD_DIR/bypass_reason" 2>/dev/null
    printf '%s\n' "0" > "$GUARD_DIR/boot_attempts" 2>/dev/null
    chmod 600 "$GUARD_DIR/boot_attempts" 2>/dev/null
fi
rm -f /data/adb/lspd/rescue_mode_active /data/adb/lspd/bootloop_counter 2>/dev/null

if [ "$(grep_prop ro.maple.enable)" = "1" ]; then
    ui_print "  [+] Applying System Property Tweaks (ro.maple.enable=0)"
    echo "ro.maple.enable=0" >>"$MODPATH/system.prop"
fi

ui_print "  [*] Purging old repository caches..."
rm -f /data/user*/0/org.matrix.vector.manager/files/repo.json
rm -f /data/user*/0/org.ahmoze.vector.manager/files/repo.json
rm -f /data/data/org.ahmoze.vector.manager/files/repo.json

if [ "$BOOTMODE" = true ]; then
    ui_print "  [+] Executing Automatic Manager Installation..."
    pm install -r -d "$MODPATH/manager.apk" >/dev/null 2>&1 || {
        pm uninstall org.ahmoze.vector.manager >/dev/null 2>&1
        pm install "$MODPATH/manager.apk" >/dev/null 2>&1
    }
fi

ui_print " "
ui_print "*********************************************************"
ui_print "*         System Successfully Patched & Secured         *"
ui_print "*               Please Reboot Your Device               *"
ui_print "*********************************************************"

