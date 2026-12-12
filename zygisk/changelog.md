🚀 **What's New in v2.0.33** 🚀

## 🚀 Vector-X v2.0.33 (OTA & Bootloop-Safe Boot Guard, Companion Bypass, MediaTek/Binder Fixes & Repo Sync Edition)

This release introduces a **stealth, zero-latency OTA & Bootloop-Safe Boot Guard** (`post-fs-data.sh` + `service.sh` + Zygisk root companion), hardens native `system_server` injection against ART/symbol mismatches, eliminates the boot-time `magiskpolicy --live` `SIGABRT` crash on Magisk 31.1 + Android 17, fixes the MediaTek `AsyncDrawableCache` coroutine crash and `lspd` Binder buffer overflow (`-28`), removes the obsolete `CorePatch-N-1.0-A17.apk` override now superseded by official `Core Patch N 1.1`, and fixes the `Update Modules Repository` UTF-8 surrogate crash.

---

### 🌟 What's New & Fixed:

* **🛡️ Automatic OTA & Bootloop-Safe Boot Guard (Ghost Protocol Compliant):**
  * **Pre-Zygote State Machine (`post-fs-data.sh`)**: Maintains root-only (`0700`) state under `/data/adb/lspd/.boot_guard/` (`verified_fingerprint`, `verified_sdk`, `boot_attempts`, `bypass_reason`) and enforces `chmod 711 /data/adb` early after Magisk `Install to Inactive Slot`. Handles Android Safe Mode (`android_safe_mode`), future unsupported SDK guard (`unsupported_sdk`), one-shot major SDK upgrade defer (`sdk_upgrade_first_boot` until `boot_completed` + Virtual A/B merge finishes), 1-strike fast-fail recovery on minor OTAs (`ota_bootloop`), and 2-strike normal bootloop protection (`bootloop_protection`) without touching `$MODDIR/disable`.
  * **Zero-Latency Stealth Zygisk Companion Bypass (`module.cpp`)**: Added `REGISTER_ZYGISK_COMPANION` so `preServerSpecialize` and `preAppSpecialize` check `.boot_guard/bypass` in root daemon context (zero SELinux denials, zero `/dev` artifacts or properties) and abort cleanly in `<1 ms` with `DLCLOSE_MODULE_LIBRARY`.
  * **25s Stability Watchdog & Recovery (`service.sh`, `customize.sh`, `action.sh`, `VectorDaemon.kt`)**: Only records a healthy build after `sys.boot_completed=1` AND 25 seconds of stable `system_server` PID. Flashing a Vector-X update (`customize.sh`) or running Magisk/KSU/APatch Action (`action.sh`) cleanly clears latched bootloop bypasses.

* **🧩 Defensive Native Injection Guards (`module.cpp`, `ipc_bridge.cpp`, `context.cpp`):**
  * **Safe Hook Ordering & Unload Guards**: Validates `PreloadedDex`, `LoadDex`, `SetupEntryClass`, and `ElfSymbolCache::GetArt()` before mutating ART/JNI hooks so `SetAllowUnload(true)` is never invoked after hooks are installed.
  * **No Uncaught `std::out_of_range` / Null Deref**: Replaced unchecked `obfs_map.at(...)` lookups in both `SetupEntryClass` and `IPCBridge::HookBridge` with `.find(...)`, and null-guarded every `ElfSymbolCache::GetArt()` call.

* **🔧 Android 17 / HyperOS 4 / MediaTek Runtime & Shell Fixes:**
  * **Eliminated `magiskpolicy --live` `SIGABRT` Tombstone (`service.sh`, `action.sh`)**: Detects pre-init loaded SEPolicy rules (Magisk `/metadata/watchdog/magisk/sepolicy.rule`, preinit path, KernelSU/APatch) and only calls live `magiskpolicy`/`supolicy` as a fallback when rules are genuinely missing.
  * **Fixed MediaTek `AsyncDrawableCache` Daemon Coroutine Crash (`NotificationManager.kt`)**: Inflates `ic_notification.xml` directly via `Drawable.createFromXml(...)` (bypassing `ResourcesImpl.cacheDrawable` / MediaTek NPE when `ActivityThread.currentPackageName()` is `null`), caches the `Icon` once, adds safe system fallback icon, and wraps notification dispatch in `runCatching`.
  * **Fixed `lspd` Binder Buffer Full (`BR_FAILED_REPLY error: -28`) (`SystemExtensions.kt`)**: Replaced unbounded 8-core `parallelStream()` multi-component `IPackageManager.getPackageInfo` calls in `getInstalledPackagesFromAllUsers` with sequential short-circuit `hasAnyProcess()` probing (1 component flag at a time).
  * **POSIX Shell Hardening (`daemon`, `action.sh`)**: Fixed the missing space in `&& [` inside `zygisk/module/daemon` (line 46) and switched `action.sh` output to portable `printf`.

* **📦 Repository Sync & Core Patch N 1.1+ Cleanup:**
  * **Fixed `Update Modules Repository` UTF-8 Surrogate Crash (`update_modules.py`)**: Recursively strips unpaired UTF-16 surrogates (`\uD800`–`\uDFFF`) before UTF-8 JSON export, adds exponential-backoff HTTP retries, polite worker concurrency, atomic writes, and a minimum-module sanity guard.
  * **Removed Obsolete `CorePatch-N-1.0-A17.apk` Override**: Removed the temporary `1.0` asset injection and binary so official `Core Patch N 1.1+` (`2-1.1`) serves cleanly, while retaining `LEGACY_PACKAGE_SUCCESSORS` and updating `ModuleDatabase` safe first-activation defaults (keeping `use_previous_signatures = false` for HyperOS boot safety).

---

### 📦 Downloads:
* **`Vector-v2.0.33-Release.zip`**: Standard production release build (Optimized & Minified).
* **`Vector-v2.0.33-Debug.zip`**: Troubleshooting build with full debug symbols and verbose logging.

---

🚀 **What's New in v2.0.32** 🚀

## 🚀 Vector-X v2.0.32 (Daemon Stealth, Android 17 `XResources` & Manager/Zygisk Hardening Edition)

This release fixes critical runtime, stealth, and stability issues across the **Daemon**, **Zygisk loader**, **`XResources` (Android 17)**, and **Manager**, including restoring the persistent `/data/adb/lspd/lock` guard against R8 stripping, eliminating `tmpfs` mount leaks on `/data/resource-cache`, hardening Android 17 resource/layout hooks, fixing late-injection lifecycle & `sepolicy`, and resolving Direct Boot / repository / scope bugs in the Manager.

---

### 🌟 What's New & Fixed:

* **🛡️ Daemon Lock Persistence, Root Stealth & Lifecycle Hardening:**
  * **R8-Safe `/data/adb/lspd/lock` Persistence (`FileSystem`)**: Fixed `FileLock` and `FileChannel` being stripped by R8 as write-only fields, which left live `lspd` running without holding `/data/adb/lspd/lock`; channels are now retained via shutdown hooks and failed lock acquisition closes leaked FDs cleanly, while rescue-mode property reads now default to `false` instead of `true`.
  * **Eliminated `/data/resource-cache` `tmpfs` Mount Leak (`zygisk/module/daemon`)**: Replaced the `mount -t tmpfs` over `/data/resource-cache` with a clean recreated bind-mount of `$dir/.resource-cache`, eliminating detectable `anon_bdev` `tmpfs` mounts in `/proc/*/mountinfo`.
  * **Unified Late-Injection & Clean Reboot/Recovery Lifecycle (`VectorDaemon`, `SystemServerService`, `VectorService`)**: Replaced fragile `isLateInject` / `restartSystemServer()` logic with deterministic `startedAfterSystemServer` detection, duplicate-safe `ServiceRegistrationWatcher` (`IClientCallback`), strong `bridgeBinder` `DeathRecipient` retention, unconditional `ServiceManager.addService` + `sepolicy` `find` allowance, clean `softReboot()` / `forgetDeliberateBoot()`, non-negative `defaultUserId` guard, and passing `targetUser` correctly when deleting user module preferences.

* **🎨 Android 17 `XResources` Thread-Safety & Layout Hook Fixes:**
  * **Lock-Free Cache Visibility (`AtomicIntegerArray`)**: Replaced plain `byte[]` replacement caches (`sSystemReplacementsCache`, `mReplacementsCache`, `sReplacementsCacheMap`) with `AtomicIntegerArray` instances synchronized cleanly inside `synchronized (sReplacements)`.
  * **Resource Name Resolution & `getLayout()` Hardening**: Fixed swapped `getResourceTypeName`/`getResourceEntryName` arguments in `getResourceNames` / `getSystemResourceNames`, replaced unsafe `mTmpValue` reflection in `getLayout()` with a local `TypedValue`, added fallback `resNamesInner.get(null)` lookup + accurate `NotFoundException` formatting, and registered layout callbacks before publishing resource names in `hookLayoutInternal`.

* **⚙️ Zygisk JNI & Service Launch Hardening (`module.cpp`, `ipc_bridge.cpp`, `service.sh`):**
  * **Fixed `forkCommon` JNI Signature Mismatch**: Removed the spurious 6th `is_manager_app_` argument from both `FindAndCall("forkCommon", "(ZZLjava/lang/String;Ljava/lang/String;Landroid/os/IBinder;)V", ...)` calls in `module.cpp`.
  * **Automatic Late-Injection Detection & Mount Namespace Fallback**: Added `IPCBridge::IsSystemServerRunning` using `ServiceManager.checkService` for `postServerSpecialize`, removed the hardcoded `--system-server-max-retry=3` cap, and fixed the non-busybox `unshare -m` fallback in `service.sh` to enforce `mount -o rslave none /`.

* **📱 Manager Stability, Direct Boot & Repo Asset Preservation:**
  * **Preserved Custom Repo Assets (`RepoLoader`)**: Switched `onlineModules` to `ConcurrentHashMap`, preserved merged assets (including bundled `CorePatch-N-1.0-A17.apk`) during `mergeOnlineModule()`, and persisted merged updates to `repoFile`.
  * **Safe Scope Normalization (`ModuleUtil`)**: Ignored blank lines in `scope.list` / left missing scope lists `null`, guarded `app.metaData != null`, stopped mutating `OnlineModule.scope` lists in-place, and scoped legacy `android ↔ system` mapping strictly to legacy scopes.
  * **Download Receiver Lifecycle & Direct Boot Safety (`RepoItemFragment`, `App`)**: Added bounded tracking (`PENDING_DOWNLOAD_RECEIVERS`) + `DownloadManager.COLUMN_STATUS == STATUS_SUCCESSFUL` verification before launching APK installs, and added `UserManager.isUserUnlocked()` Direct Boot fallback + guarded `Settings.Global` access in `App.onCreate()`.
  * **Restored In-App Automatic Update, Rootless-Manager Daemon Flash, Boot-Completed Auto-Install Retry & Persistent Release Signing (`UpdateUtil`, `HomeFragment`, `ConfigManager`, `ManagerService`, `ConfigCache`, `InstallerVerifier`, `VectorService`)**: Eliminated the `zip_file` race and bogus 30-day forced expiration, added on-demand ZIP download progress + `update.json` OTA fallback and exact build-code comparison, added privileged `ILSPManagerService.installModuleAndReboot` Binder-based root module flashing and reboot (working even when Magisk is cloaked and Manager has no `su` grant, with stdin-piped `su` fallback), fixed `ConfigCache.autoInstallManager()` to wait for `sys.boot_completed=1` with `nsenter` root retry and retry triggers on boot/Manager launch instead of failing silently during early `PackageInstallerService` init, guarded early-boot package notification broadcasts before `bootCompleted`, exempted staged `/data/adb/modules_update/zygisk_vector/manager.apk` updates from pre-reboot daemon signature reverts, and configured persistent release signing in CI so `daemon`/`manager` certificates remain consistent across updates.

---

### 📦 Downloads:
* **`Vector-v2.0.32-Release.zip`**: Standard production release build (Optimized & Minified).
* **`Vector-v2.0.32-Debug.zip`**: Troubleshooting build with full debug symbols and verbose logging.

---

🚀 **What's New in v2.0.31** 🚀

## 🚀 Vector-X v2.0.31 (Core Patch N / libxposed API 101 Package Migration & Automatic Scope Transfer Edition)

This release resolves the **Legacy-to-Modern Package ID Migration & Version Reset issue** (most notably **Core Patch `com.coderstory.toolkit` `4.9` → Core Patch N `org.lsposed.corepatch` `1.0`**), restores **Automatic Recommended Scope Pre-Population (`system`)**, and adds **Seamless In-Place Successor Module Migration** in both the Manager and Daemon.

---

### 🌟 What's New & Fixed:

* **🔄 Legacy-to-Modern Successor Module Update Engine (`Core Patch N` & API 100/101 Migrations):**
  * **Cross-Package Update Detection (`LEGACY_PACKAGE_SUCCESSORS`)**: Modules that migrated their `applicationId` and reset their `versionCode` for the modern `libxposed API 100/101` architecture (including `com.coderstory.toolkit` → `org.lsposed.corepatch` **Core Patch N**, `com.seepd.toki` → `io.github.meiyongai.toki`, `cn.wankkoree.xposed.portrait2landscape` → `cn.wankkoree.xp.portrait2landscape`, and `cn.wankkoree.xposed.enablewebviewdebugging` → `cn.wankkoree.xp.webviewpp`) are now automatically detected as upgradable across the Overview (`HomeFragment`), Modules (`ModulesFragment`), and Repository (`RepoFragment`) tabs.
  * **Android 17 QPR2 & Min-SDK Hook Support for Core Patch N**: Included the latest official LSPosed-signed `CorePatch-N-1.0-A17.apk` build (`ddf87bb`) in the repository assets, featuring the redesigned `Core Patch N` UI, the `Bypass minimum SDK version check` toggle, and the Android 17 QPR2 `ApkSignatureVerifierHook` fix.
  * **Direct Successor Routing**: Tapping update banners, module update badges, or repository entries for legacy predecessor packages automatically opens and resolves to the modern successor module (`org.lsposed.corepatch`).

* **⚙️ Automatic Scope Migration, Default Preferences & Live `system_server` Sync:**
  * **Seamless Predecessor-to-Successor State Transfer**: Installing a modern successor module (`org.lsposed.corepatch`) while its legacy predecessor (`com.coderstory.toolkit`) is installed automatically transfers the enabled status and scope (`system`), disables the legacy module to prevent duplicate `system_server` hooks, and cleanly uninstalls the obsolete legacy package.
  * **Default Core Patch N Preferences on First Activation**: Because `Core Patch N` (`org.lsposed.corepatch`) defaults all `RemotePreferences("conf")` toggles to `false` when no database entries exist yet, `ModuleDatabase.enableModule` now automatically seeds the 9 standard Core Patch bypass toggles (`downgrade`, `bypass_min_sdk`, `bypass_verification`, `bypass_resource_arsc_restrictions`, `bypass_digest`, `bypass_exact_sig_match`, `allow_hidden_apis_for_system_apps`, `bypass_shared_user`, `bypass_block`) on initial activation if the `"conf"` group is empty.
  * **Live `RemotePreferences` Propagation to `system_server` (No Reboot Needed)**: Fixed `ConfigCache.getModulesForSystemServer()` and `ConfigCache.performCacheUpdate()` so `system`-scoped modules loaded during early `system_server` startup retain their `InjectedModuleService` instance in `ConfigCache.state.modules`. Toggling options in `Core Patch N` (`org.lsposed.corepatch`) now immediately updates `system_server` at runtime via `IRemotePreferenceCallback` without requiring a reboot, and `ApplicationService.registerHotReloadTarget` no longer throws `Unknown module` during early boot.
  * **Restored Recommended Scope Pre-Selection**: Fixed `ScopeAdapter.refresh()` and `ModuleUtil.setModuleEnabled()` so newly installed modules with `META-INF/xposed/scope.list` or `xposedscope` (such as `system` for `Core Patch N`) automatically pre-populate their recommended scope upon activation.

---

### 📦 Downloads:
* **`Vector-v2.0.31-Release.zip`**: Standard production release build (Optimized & Minified).
* **`Vector-v2.0.31-Debug.zip`**: Troubleshooting build with full debug symbols and verbose logging.

---

🚀 **What's New in v2.0.30** 🚀

## 🚀 Vector-X v2.0.30 (Real-Time Module Update Engine, One-Tap APK Installer & System Locale Edition)

This release completes the **Real-Time Module Update & Release Notes Engine**, adds **Automatic APK Package Installation upon Download Completion**, fixes **Background OTA Bandwidth Usage**, hardens **Daemon In-Memory DEX Cache Invalidations & Multi-User Broadcasts**, and brings **Full System Language Detection (`SYSTEM` / Default) & Complete Localization** across Serbian (`sr`), Croatian (`hr`), Bosnian (`bs`), and 18+ international languages.

---

### 🌟 What's New & Fixed:

* **⚡ Real-Time Module Updates & Release Notes Engine:**
  * **Direct Per-Module Live Refresh**: `RepoLoader` now queries `modules.lsposed.org/module/<pkg>.json` directly in parallel for your installed modules, bypassing the 12-hour repository snapshot delay and detecting newly published module updates immediately.
  * **Full Release Notes & Older Releases History**: Preserved full `descriptionHTML` release notes in both `scripts/update_modules.py` and on-demand `RepoItemFragment` detail fetches, and unlocked the **"Show older versions"** button across all repository modules.
  * **Automatic System Package Installer Launch**: Added `REQUEST_INSTALL_PACKAGES` permission and a `DownloadManager.ACTION_DOWNLOAD_COMPLETE` receiver in `RepoItemFragment` so downloading a module update automatically opens the Android Package Installer without requiring manual file manager navigation.
  * **Deep-Link & URI Hardening**: Added `lsposed://` scheme handling alongside `lspd://` in `MainActivity`, guarded missing ports on `module://` URIs, and added cold-start `reloadSingleModule` fallback in `AppListFragment`.

* **🌍 System Language (`Default`) Detection & Complete Multi-Language Translations:**
  * **Accurate Phone System Locale Tracking**: Fixed `App.getLocale("SYSTEM")` and `BaseActivity.attachBaseContext()` to dynamically read the phone's live system language from `Resources.getSystem().getConfiguration().getLocales()`, automatically normalizing Latin/Cyrillic script tags (`sr-Latn-RS` / `sr` / `bs` / `cnr`) so Android's `AssetManager` always matches `values-sr` and `values-bs` instead of falling back to English.
  * **Daemon Notification Localization**: Updated `FileSystem.resources` and `FakeContext.getResources()` in the system daemon to apply the phone's live `Configuration` and added `values-sr` and `values-bs` daemon notification translations.
  * **100% Translated New UI Strings**: Extracted all remaining hardcoded strings (`Install & Reboot`, `Clear Rescue Mode`, `Custom Repository URL`, `Download started`, theme selectors, etc.) and translated all new module update, badge, and settings strings across Serbian (`sr`), Croatian (`hr`), Bosnian (`bs`), and 18+ languages.

* **🛡️ Daemon, Concurrency & OTA Update Hardening:**
  * **Fixed Unnecessary 5.4 MB Background OTA Downloads**: Fixed `UpdateUtil.checkAssets()` so the release ZIP is only downloaded when `isRemoteNewer()` is `true`, and preserved cached `zip_file` preferences across app restarts.
  * **Daemon In-Place Module Update Cache Invalidation**: Fixed `ConfigCache.performCacheUpdate()` to verify `oldModule.versionCode == pkgInfo.longVersionCode` before reusing cached `SharedMemory` DEX buffers, and triggered `ConfigCache.requestCacheUpdate()` on `ACTION_PACKAGE_ADDED`.
  * **Thread-Safe `ModuleUtil` & Multi-User Broadcasts**: Migrated `installedModules` and `enabledModules` to `ConcurrentHashMap`, eliminated the empty-state flicker during `reloadInstalledModules()`, and extracted the real `userId` (`EXTRA_UID` / `EXTRA_USER_HANDLE`) on package broadcasts.

---

### 📦 Downloads:
* **`Vector-v2.0.30-Release.zip`**: Standard production release build (Optimized & Minified).
* **`Vector-v2.0.30-Debug.zip`**: Troubleshooting build with full debug symbols and verbose logging.

---

🚀 **What's New in v2.0.29** 🚀

## 🚀 Vector-X v2.0.29 (Repository Update Engine, Live Module Sync & Update Notification Edition)

This release resolves critical bugs in the **Module Repository Engine**, **Update Notification & Badge System**, and **Live Module List Synchronization**, ensuring that every installed module accurately detects new versions, surfaces update indicators across the entire Manager UI, and refreshes module lists immediately upon installation, update, or removal.

---

### 🌟 What's New & Fixed:

* **🔔 Module Update Detection & Notification Engine Fixed:**
  * **Complete `latestRelease` & Channel Metadata Population**: Rebuilt `scripts/update_modules.py` to synchronize full canonical module metadata (`latestRelease`, `latestBetaRelease`, `latestSnapshotRelease`, `latestReleaseTime`, `collaborators`, `scope`, and full `releases` history with `originalDownloadUrl`) directly from `modules.lsposed.org/module/<pkg>.json` with multi-threaded concurrency and GitHub API fallback.
  * **Automatic Release Fallback & Semantic Version Comparison**: Enhanced `RepoLoader.updateLatestVersion()` to automatically fall back to the newest channel release (`releases[0]`) when `latestRelease` is missing or outdated, and hardened `ModuleVersion.upgradable()` with null-safe `versionCode` + semantic `versionName` comparison.
  * **Overview (`HomeFragment`) Module Update Banner**: Added a live module updates card directly on the Overview tab whenever installed modules have updates available, displaying the exact `"old → new"` version diff and a one-tap shortcut to the Repository.
  * **Modules Tab Upgradable Counter & One-Tap Jump**: The Modules tab toolbar subtitle now displays `"X modules enabled · Y module(s) upgradable"`, and tapping the `"Update available: X.Y.Z"` hint on any installed module card navigates directly to that module's Repository page.

* **🔄 Real-Time Module List Synchronization (Daemon & Manager Broadcast Fix):**
  * **Fixed `App.java` Broadcast Extra Extraction Bug**: Resolved a critical bug in `App.java` where `org.ahmoze.vector.manager.NOTIFICATION` broadcasts read `"android.intent.extra.PACKAGES"` and `Intent.EXTRA_USER` from the outer wrapper intent instead of the inner `inIntent` populated by `VectorService.kt`. Previously, `packageName` was always `null`, causing `ModuleUtil.reloadSingleModule()` to never execute when modules were installed, updated, or removed.
  * **Direct Package Change Receiver & Live UI Listeners**: Added a direct `ACTION_PACKAGE_ADDED` / `REPLACED` / `CHANGED` / `FULLY_REMOVED` receiver in `App.java` and wired `onSingleModuleReloaded()` across `MainActivity`, `HomeFragment`, `ModulesFragment`, `RepoFragment`, and `RepoItemFragment` so badges, lists, and version statuses update instantaneously.
  * **Daemon `isXposedModule` State Preservation**: Fixed `VectorService.kt` where `ModuleDatabase.updateModuleApkPath()` overwrote `isXposedModule` to `false` when an updated module stayed at the same APK path.
  * **Standalone Manager Notification Routing**: Updated `ManagerService.openManager()` to launch the installed standalone `org.ahmoze.vector.manager` (`MainActivity`) when tapping system `"Module updated"` notifications.

* **📦 Repository Scraper & Asset Downloader Fixes:**
  * **Fixed `io.github.*` Repository URL Corruption**: Fixed a string replacement bug (`replace('.git', '')` → suffix strip `[:-4]`) in `scripts/update_modules.py` and `RepoItemFragment.java` that previously corrupted all 294 `io.github.*` repository names into `iohub.*` (fixing missing releases and broken README views).
  * **Permanent Asset Download URLs & Direct APK Installer**: Prioritized permanent GitHub `originalDownloadUrl` over expiring CDN links in `ReleaseAsset`, and configured `DownloadManager` requests with `application/vnd.android.package-archive` MIME type for one-tap APK installation from the notification shade.
  * **Eliminated `RepoLoader` Race Condition & Added Auto-Refresh**: Removed the `repoLoaded = false` reset during background refresh that caused momentary empty states, replaced dead backup repo URLs with `https://ahmoze.github.io/Vector-X/`, and added automatic 15-minute staleness refresh on Manager resume.

* **🛠️ Resilience & Recovery Polish:**
  * **Cloudflare DoH Fallback**: Added automatic fallback to system DNS (`SYSTEM.lookup`) in `CloudflareDNS` when DoH queries fail.
  * **Smart OTA Asset Selection**: Fixed `UpdateUtil` to select only the matching `-Release.zip` / `-Debug.zip` asset instead of downloading both.
  * **Action & Installer Script Alignment**: Updated `action.sh` to clear `/data/adb/lspd/` rescue mode and bootloop counters alongside APatch `magiskpolicy` support, and updated `customize.sh` to purge stale `org.ahmoze.vector.manager` `repo.json` caches on upgrade.

---

### 📦 Downloads:
* **`Vector-v2.0.29-Release.zip`**: Standard production release build (Optimized & Minified).
* **`Vector-v2.0.29-Debug.zip`**: Troubleshooting build with full debug symbols and verbose logging.

---

🚀 **What's New in v2.0.28** 🚀

## 🚀 Vector-X v2.0.28 (Android 17 / HyperOS 4 Module Injection & ClassLoader Shield Edition)

This release delivers critical architectural fixes for **Android 17** (Xiaomi HyperOS 4 / SDK 37), solving module injection failures in production applications (such as TikTok, Instagram, etc.), eliminating ART Hidden API restrictions on in-memory DEX loading, and introducing ClassLoader namespace shielding against R8 `-repackageclasses` collisions.

---

### 🌟 What's New & Fixed:

* **🛡️ Official `InMemoryDexClassLoader` Migration (Android 17 / SDK 37 Fix):**
  * Eliminated `java.lang.NoSuchMethodError: No direct method <init>([Ljava/nio/ByteBuffer;Ljava/lang/String;Ljava/lang/ClassLoader;)V in class Ldalvik/system/BaseDexClassLoader;` when injecting modules into release/non-debuggable target apps.
  * Replaced invocation of the blacklisted `BaseDexClassLoader` hidden constructor with the official, whitelisted public `dalvik.system.InMemoryDexClassLoader(dexBuffers, librarySearchPath, parent)` API.

* **⚡ Root-Package ClassLoader Isolation (`FilterClassLoader`):**
  * Resolved fatal runtime method lookup crashes (`NoSuchMethodError: No static method c(Ljava/lang/String;)Z in class Lc0;`) caused by R8/ProGuard `-repackageclasses` shadowing.
  * Implemented an isolating `FilterClassLoader` bridge that prevents parent delegation for classes residing in the default/root package (`name.indexOf('.') < 0`).
  * Guarantees that internal module classes (e.g. `c0`, `a`, `b`) are always resolved strictly from the module's own in-memory DEX rather than mistakenly intercepting Vector's internal framework classes.

* **🏷️ Version Tag Resolution Guard:**
  * Updated build script tag resolution to target `v2.0.*` series, preventing build artifacts from adopting legacy tag identifiers.

---

### 📦 Downloads:
* **`Vector-v2.0.28-Release.zip`**: Standard production release build (Optimized & Minified).
* **`Vector-v2.0.28-Debug.zip`**: Troubleshooting build with full debug symbols and verbose logging.

---

🚀 **What's New in v2.0.27** 🚀

## 🚀 Vector-X v2.0.27 (Android 17 & HyperOS 4 Full Support Edition)

This release delivers complete, rock-solid stability and compatibility for **Android 17** (Xiaomi HyperOS 4 / SDK 37), solves the ART dynamic linker absolute path restriction, eliminates OEM `magiskpolicy` crashes, introduces dual AIDL interface bridging, and enhances self-healing daemon management.

---

### 🌟 What's New & Fixed:

* **📱 Android 17 (SDK 37) & Xiaomi HyperOS 4 Full Support:**
  * **ART Linker Absolute Path Fix**: Android 17 ART linker strictly prohibits relative classpath paths (`./daemon.apk`), which previously caused an immediate boot-time fatal abort (`java.lang.UnsatisfiedLinkError: Expecting an absolute path of the library: ./daemon.apk!/lib/arm64-v8a/libdaemon.so`). The `daemon` startup script now dynamically resolves the full canonical absolute path (`/data/adb/modules/zygisk_vector/daemon.apk`).
  * **OEM `magiskpolicy` Crash Elimination**: Xiaomi HyperOS 4 ships with a broken OEM `/product/bin/magiskpolicy` stub that aborted with SIGABRT (`FORTIFY: fread: null FILE*`). Implemented a multi-tier fallback mechanism in `service.sh` and `action.sh` that prioritizes `/data/adb/magisk/magiskpolicy`, `/data/adb/ksu/bin/magiskpolicy`, and `/data/adb/ap/bin/magiskpolicy`, cleanly bypassing the faulty OEM binary.
  * **Dual AIDL `IServiceConnection` Interface**: Implemented both 3-parameter and 4-parameter (`session` token) `IServiceConnection.connected` method signatures in `ManagerService` and hidden API stubs, preventing `NoSuchMethodError` / `AbstractMethodError` across Android 8.1~16 and Android 17.
  * **Xiaomi XSpace Workaround Guard**: Scoped the legacy MIUI `SecurityAddActivity` dual-apps workaround to `Build.VERSION.SDK_INT < 36`, eliminating unhandled activity lookup exceptions on HyperOS 3 and HyperOS 4.

* **⚡ IPC Bridge & System Server Synchronization:**
  * Fixed Zygisk bridge injection failure and resulting `SecurityException: Binder invocation to an incorrect interface` by ensuring the hardware proxy (`serial`) service is registered by the daemon prior to `system_server` specialization.
  * Added resilient fallback paths for framework DEX preload (`framework/lspd.dex` and `/data/adb/modules/zygisk_vector/framework/lspd.dex`).

* **🛠️ Magisk / KernelSU / APatch Action Button Enhancements:**
  * Upgraded `action.sh` with a 5-second polling loop to reliably start and verify daemon state on demand.
  * Added automatic reset of rescue mode and bootloop counter flags upon user trigger.

---

### 📦 Downloads:
* **`Vector-v2.0.27-Release.zip`**: Standard production release build (Optimized & Minified).
* **`Vector-v2.0.27-Debug.zip`**: Troubleshooting build with full debug symbols and verbose logging.

---

🚀 **What's New in v2.0.26** 🚀

## 🚀 Vector-X v2.0.26 (Dex Optimizer, HyperOS 3 & ART Stability Edition)

This release delivers critical stability fixes for modern Android versions (Android 14 ~ 16 / Xiaomi HyperOS 3), resolves Dex Optimizer wrapper diagnostics, and ensures seamless lifecycle operation for both standalone and injected environments.

---

### 🌟 What's New & Fixed:

* **🛡️ Android 14+ / 16 ART Security & Boot Crash Fixes:**
  * Fixed a critical boot-time crash (`SIGABRT`) triggered by ART's internal `DexFile_setTrusted` on non-debuggable processes. Added proper API level guards (< API 34) and immediate JNI exception clears to prevent `AssertNoPendingException` aborts.
  * Resolved `NoSuchFieldError` on Android 16 (where `ApplicationInfo.overlayPaths` was deprecated/removed) by safeguarding all hidden `ApplicationInfo` field accesses across JNI and Java reflection bridges.

* **📱 HyperOS 3 / Android 16 Manager Launch Fix:**
  * Resolved a startup crash (`NullPointerException: Attempt to invoke virtual method 'int ApplicationInfo.getAdaptCutoutMode()'`) when launching Vector-X Manager on Xiaomi HyperOS 3.
  * Differentiated standalone/user-installed Manager initialization from parasitic host mode, preserving genuine system `ApplicationInfo` metadata while cleanly delivering the daemon service IPC binder.

* **⚡ Dex Optimizer Wrapper & APEX Bind-Mount Reliability:**
  * Aligned `Dex2OatServer` compatibility constants with `ILSPManagerService.aidl`, eliminating incorrect reporting of SEPolicy and mount errors (Dex Optimizer now properly reports **Supported**).
  * Native dex2oat mount engine dynamically resolves absolute module paths, preventing working directory path resolution failures.
  * Added resilient fallback paths for `resetprop` (`/data/adb/magisk/resetprop`, `/data/adb/ksu/bin/resetprop`, `/data/adb/ap/bin/resetprop`) and ensured proper child process lifecycle management.
  * Eliminated legacy false-positive SEPolicy unmount triggers on Android 14~16.

* **🔄 Smart Build-Aware Update Detection:**
  * Enhanced `UpdateUtil` to detect new releases using both semantic versioning and build numbers in parentheses (e.g. `(3150)`).
  * Seamlessly triggers update prompts across both Vector-X Manager and Magisk.

---

### 📦 Downloads:
* **`Vector-v2.0.26-Release.zip`**: Standard production release build (Optimized & Minified).
* **`Vector-v2.0.26-Debug.zip`**: Troubleshooting build with full debug symbols and verbose logging.

---


🚀 **What's New in v2.0.25** 🚀

## 🚀 Vector-X v2.0.25 (Android 16/17 Full Support)

This release brings complete, rock-solid stability and compatibility for **Android 16** (HyperOS 3, API 36) and expands compatibility through **Android 17**, alongside powerful new Magisk / KernelSU recovery and self-healing tools.

---

### 🌟 What's New & Fixed:

* **🛡️ Android 16 ART Crash & Bootloop Prevention:**
  * Fixed critical `SecurityException: Can't exempt class, process is not debuggable.` thrown by Android 16 ART on release builds when invoking `HiddenApiBypass`.
  * Added robust JNI exception checks and clears (`env->ExceptionCheck()` / `env->ExceptionClear()`) in `context.h` and `module.cpp`, permanently preventing unhandled Java exceptions from aborting Zygote with `SIGABRT`.

* **⚡ Interactive Magisk / KernelSU / APatch Action Tool:**
  * **Instant Launch:** Tap the *Action* button inside Magisk/KernelSU/APatch modules list to instantly launch Vector Manager.
  * **Self-Healing & SEPolicy Auto-Repair:** Automatically applies live SEPolicy rules (`magiskpolicy --live --apply`) directly to the running system.
  * **Smart Auto-Update:** Detects if Manager is uninstalled or outdated and automatically extracts, installs, or updates `manager.apk` with multi-user (`--user 0`) compatibility.
  * **Health-Check & Failsafe Reset:** Clears Rescue Mode flags and resets bootloop counters on demand while displaying live daemon status (`lspd`) in an interactive colored terminal.

* **⚙️ SEPolicy & Bootloop Recovery Stabilization:**
  * System-wide boot complete listener (`sys.boot_completed == 1`) now reliably resets the bootloop counter and clears rescue mode flags once Android finishes booting.
  * Injects live SEPolicy rules during `service.sh` initialization to guarantee immediate `dex2oat` execution permissions across all vendor ROMs.

* **📚 Documentation & Compatibility Polish:**
  * Updated documentation across `README.md` and `module.prop` for full Android 8.1 ~ 17 support, APatch integration, and unified naming.

---

### 📦 Downloads:
* **`Vector-v2.0.25-Release.zip`**: Standard production release build (Optimized & Minified).
* **`Vector-v2.0.25-Debug.zip`**: Troubleshooting build with full debug symbols and verbose logging.


---

🚀 **What's New in v2.0.24** 🚀

🚀 **Highlight: Universal Safe Late Injection for System Server (Magisk Zygisk & Zygisk Next)**

Vector-X `v2.0.24` introduces an architectural breakthrough: **Universal Safe Late Injection for `system_server`**. On modern Android 14, 15, and 16 (HyperOS 2 / HyperOS 3), early hooking of `ZygoteInit.handleSystemServerProcess` and `SystemServer.startBootstrapServices` under official Magisk Zygisk caused severe ART JIT code cache corruption (`SIGILL / ILL_ILLOPC`) and assertion aborts (`Expected invalid entry`) while parsing XMLs during boot.

In `v2.0.24`, `system_server` boots 100% naturally with zero invasive hooks during early initialization. Vector-X asynchronously detects when `ActivityManagerService` is published, seamlessly binding its ClassLoader and dispatching `onSystemServerLoaded` events to all modern and legacy Xposed modules—matching the exact rock-solid behavior previously only possible on Zygisk Next!

### 🛠️ Key Fixes in v2.0.24:
* **[Architectural Breakthrough] Asynchronous Safe Late Initialization:** Replaced invasive early `handleSystemServerProcess` and `startBootstrapServices` hooks in `system_server` with an asynchronous listener for the system `activity` service. `system_server` completes early bootstrap and XML parsing unhindered without any JIT code cache interference or SIGILL faults.
* **[Guarded App Interceptors] Application-Only Hook Scope:** Strictly scoped `LoadedApk` constructors, `createAppFactory`, `createOrUpdateClassLoaderLocked`, and `ActivityThread.attach` hooks to application processes (`!isSystem`), eliminating unintended hook overhead inside `system_server`.
* **[Universal Parity] Flawless Operation on Both Loaders:** Vector-X now behaves identically whether running on stock Magisk Zygisk or standalone Zygisk Next / NeoZygisk, providing instantaneous 5-second boots without risk of bootloops.


---

🚀 **What's New in v2.0.24** 🚀

🚀 **Highlight: Universal Safe Late Injection for System Server (Magisk Zygisk & Zygisk Next)**

Vector-X `v2.0.24` introduces an architectural breakthrough: **Universal Safe Late Injection for `system_server`**. On modern Android 14, 15, and 16 (HyperOS 2 / HyperOS 3), early hooking of `ZygoteInit.handleSystemServerProcess` and `SystemServer.startBootstrapServices` under official Magisk Zygisk caused severe ART JIT code cache corruption (`SIGILL / ILL_ILLOPC`) and assertion aborts (`Expected invalid entry`) while parsing XMLs during boot.

In `v2.0.24`, `system_server` boots 100% naturally with zero invasive hooks during early initialization. Vector-X asynchronously detects when `ActivityManagerService` is published, seamlessly binding its ClassLoader and dispatching `onSystemServerLoaded` events to all modern and legacy Xposed modules—matching the exact rock-solid behavior previously only possible on Zygisk Next!

### 🛠️ Key Fixes in v2.0.24:
* **[Architectural Breakthrough] Asynchronous Safe Late Initialization:** Replaced invasive early `handleSystemServerProcess` and `startBootstrapServices` hooks in `system_server` with an asynchronous listener for the system `activity` service. `system_server` completes early bootstrap and XML parsing unhindered without any JIT code cache interference or SIGILL faults.
* **[Guarded App Interceptors] Application-Only Hook Scope:** Strictly scoped `LoadedApk` constructors, `createAppFactory`, `createOrUpdateClassLoaderLocked`, and `ActivityThread.attach` hooks to application processes (`!isSystem`), eliminating unintended hook overhead inside `system_server`.
* **[Universal Parity] Flawless Operation on Both Loaders:** Vector-X now behaves identically whether running on stock Magisk Zygisk or standalone Zygisk Next / NeoZygisk, providing instantaneous 5-second boots without risk of bootloops.

---

🚀 **What's New in v2.0.22** 🚀


Vector-X `v2.0.22` resolves the longstanding bootloop conflict between Vector-X and **official Magisk Zygisk** on Android 14, 15, and 16 (HyperOS 2 / HyperOS 3), enabling 100% stable booting without requiring third-party Zygisk Next or NeoZygisk loaders!

### 🛠️ Key Fixes in v2.0.22:
* **[Critical Fix] Eliminated JIT Debug State Corruption (`JavaDebuggableGuard`):** Removed `JavaDebuggableGuard` calls that were inadvertently switching the ART runtime state to debuggable inside `system_server` during early Magisk injection. On Android 14+, changing debug state without pre-fork initialization triggered ART JIT `AddNativeDebugInfoForJit` / `InsertNewEntry` assertions (`entry->seqlock_ & 1 == 1u Expected invalid entry`).
* **[Hook Engine] Prioritized Direct Interpreter Bridge Resolution:** LSPlant now prioritizes direct `art_quick_to_interpreter_bridge` symbol resolution from `libart.so`, eliminating the problematic `GetOptimizedCodeFor` fallback and preventing debug state mutation.
* **[System Server Optimization] Skipped Redundant Boot Image Deopt in system_server:** `VectorStartup.init` now strictly guards `VectorDeopter.deoptBootMethods()`, executing application-level method deoptimizations only in application processes and leaving `system_server` boot methods untouched.
* **[Type Alignment] 32-bit `RuntimeDebugState` Enum Alignment:** Updated `RuntimeDebugState` in LSPlant runtime header to `uint32_t` to match ART's internal representation.


---

🚀 **What's New in v2.0.22** 🚀

🚀 **Highlight: Official Magisk Zygisk & Android 16 Boot Stability Fix**

Vector-X `v2.0.22` resolves the longstanding bootloop conflict between Vector-X and **official Magisk Zygisk** on Android 14, 15, and 16 (HyperOS 2 / HyperOS 3), enabling 100% stable booting without requiring third-party Zygisk Next or NeoZygisk loaders!

### 🛠️ Key Fixes in v2.0.22:
* **[Critical Fix] Eliminated JIT Debug State Corruption (`JavaDebuggableGuard`):** Removed `JavaDebuggableGuard` calls that were inadvertently switching the ART runtime state to debuggable inside `system_server` during early Magisk injection. On Android 14+, changing debug state without pre-fork initialization triggered ART JIT `AddNativeDebugInfoForJit` / `InsertNewEntry` assertions (`entry->seqlock_ & 1 == 1u Expected invalid entry`).
* **[Hook Engine] Prioritized Direct Interpreter Bridge Resolution:** LSPlant now prioritizes direct `art_quick_to_interpreter_bridge` symbol resolution from `libart.so`, eliminating the problematic `GetOptimizedCodeFor` fallback and preventing debug state mutation.
* **[System Server Optimization] Skipped Redundant Boot Image Deopt in system_server:** `VectorStartup.init` now strictly guards `VectorDeopter.deoptBootMethods()`, executing application-level method deoptimizations only in application processes and leaving `system_server` boot methods untouched.
* **[Type Alignment] 32-bit `RuntimeDebugState` Enum Alignment:** Updated `RuntimeDebugState` in LSPlant runtime header to `uint32_t` to match ART's internal representation.

---

🚀 **What's New in v2.0.21** 🚀

🚀 **Highlight: Android 16 ART Runtime Compatibility & Hook Engine Update**

Vector-X `v2.0.21` brings full native support for **Android 16 (Baklava)**, modern HyperOS 3, and resolves critical ART runtime crashes observed on high-performance flagship chipsets (MediaTek Dimensity 9300+ / Snapdragon 8 Gen 3/4).

In earlier Android 16 builds, ART introduced strict JIT debug assertions (`art::AddNativeDebugInfoForJit` / `Check failed: entry->seqlock_ Expected invalid entry`) triggered by register signature mismatches in JNI native registration. `v2.0.21` delivers a hardened, precision-aligned hooking engine that seamlessly operates across both legacy and the latest preview platforms.

---

### 🛠️ Changelog:
* **[Critical Fix] Android 16 ART Panic Resolved:** Corrected `ClassLinker::RegisterNative` and `ClassLinker::UnregisterNative` method signatures, fixing ARM64 argument register alignment (preventing invalid sequence lock assertions during JIT compilation).
* **[Runtime] Android 16 Generic JNI ID Support:** Added `EncodeGenericIdWithClass_` runtime symbol resolution for `art::jni_id_manager` on Android 16.
* **[Infrastructure] Mirrored Submodule Resilience:** Transferred external submodule dependencies (`libxposed/service` and `libxposed/api`) to dedicated resilient GitHub mirrors under Ahmoze, ensuring persistent CI/CD build integrity.
* **[Dual Distribution] Release & Debug Builds:** Providing both streamlined, high-performance `Vector-v2.0.21-Release.zip` and diagnostic `Vector-v2.0.21-Debug.zip` for developers.
* **[Under-the-Hood]** Bumped core updates and OTA definitions to `v2.0.21`.


---

🚀 **What's New in v2.0.21** 🚀

Description: 🚀 New Feature Highlight: Official Android 16 (API 36 / HyperOS 3) Compatibility!
Vector-X v2.0.21 brings native compatibility and system stability for Android 16 (Baklava / API 36) and HyperOS 3! Resolved the ART runtime debugger interface assertion crash (`AddNativeDebugInfoForJit` / `JitCodeCache::Commit`) by correcting native method hook signatures in LSPlant. Added support for Android 16's updated `JniIdManager::EncodeGenericIdWithClass`.

Changelog:
[Fix] Fixed ART crash on Android 16 (API 36) by correcting `ArtMethod::RegisterNative` and `UnregisterNative` hook signatures in LSPlant.
[Fix] Added support for Android 16/17 `EncodeGenericIdWithClass` in `JniIdManager`.
[Fix] Fixed `RepoFragment` auto-unboxing NullPointerException in `OnlineModule.java`.
[Enhancement] Full stability and hook execution confirmed on Android 16 (HyperOS 3 / Xiaomi 14T Pro).

---

🚀 **What's New in v2.0.20** 🚀

🚀 **Highlight: Seamless Daemon-Powered Module Uninstaller & Core Fixes**

Vector-X `v2.0.20` addresses critical system-level uninstallation behavior on modern Android operating systems (Android 11–16, MIUI, and HyperOS). 

In previous builds, triggering the uninstall action relied on standard Android OS package intents, which were frequently blocked or silently dropped by vendor security policies. In `v2.0.20`, module uninstallation now hooks directly into Vector's native root daemon IPC service (`ConfigManager.uninstallPackage`). When you confirm module removal, Vector silently and cleanly uninstalls the package with system-level privileges, updates the daemon database, and seamlessly routes you back to your module list!

---

### 🛠️ Changelog:
* **[Fix] Direct Daemon Uninstallation:** Replaced legacy Intent calls with Vector's native daemon service IPC for instant, silent package removal without system blocks.
* **[Fix] Silent Failure Resolved:** Fixed an issue on modern Android versions (Android 11-16 / MIUI / HyperOS) where confirming module deletion on the configuration screen would do nothing.
* **[Enhancement] Smooth Navigation Flow:** Upon successful uninstallation, the app automatically reloads module states and returns back to the main modules screen.
* **[Infrastructure] GitHub Pages & Repo Fix:** Resolved deployment timeout issues on the module repository by adding automatic `.nojekyll` configuration and a modern web landing page.
* **[Under-the-Hood]** Bumped core updates and OTA definitions to `v2.0.20`.

---

🚀 **What's New in v2.0.19** 🚀


Changelog:

[Feature] Added an inline "Uninstall module" action directly to the Module configuration screen for rapid removal.
[Enhancement] Fully localized the new uninstaller strings into 42 different languages natively within the app.
[Enhancement] Implemented a seamless double-confirmation flow utilizing Vector-X's signature BlurBehindDialogBuilder for a secure and premium user experience.
[Under-the-Hood] Vector-X automatically and gracefully cleans up the uninstalled module's scope and config from the daemon database upon successful system package removal.

---

🚀 **What's New in v2.0.18** 🚀

🚀 New Feature Highlight: Vector Rescue Mode (Bootloop Protection) Tired of a bad module crashing your system and causing a bootloop? Vector-X now features an intelligent Rescue Mode! During every system boot, the VectorDaemon independently tracks boot failures. If the Android system fails to boot successfully 3 times in a row, the Daemon will automatically enter Rescue Mode and strictly block all module injections. Your phone will boot up safely, allowing you to enter the Manager and disable the problematic module.

📊 New Feature Highlight: Live Logcat Studio Say goodbye to constantly swiping down to refresh logs! The Logs tab in the Manager has been completely revamped into a "Live Studio". Logs are now automatically fetched and refreshed in the background every 2.5 seconds. With smart auto-scrolling and enhanced Material 3 color coding for errors and warnings, debugging is smoother and more intuitive than ever.

Changelog:

[Feature] Introduced Vector Rescue Mode: A daemon-level failsafe that detects bootloops and prevents module injection after 3 consecutive failed boots.
[Feature] Introduced Live Logcat Studio: The Logs tab now features a battery-friendly background auto-refresh mechanism tied to the fragment's lifecycle.
[Enhancement] Added a red "Bootloop Rescue Mode" warning banner to the Home tab when the failsafe is active.
[Enhancement] Improved log parsing UI: Error logs (E) are now bolded and highlighted in intense red, while Warnings (W) are distinctly colored orange for better readability.
[Enhancement] Smart auto-scrolling in the Logs tab automatically snaps to the newest logs if you are reading at the bottom of the list.
[Under-the-Hood] Bumped GitHub Actions dependencies to resolve CI/CD conflicts and deprecated Node.js warnings.

---

🚀 **What's New in v2.0.17** 🚀

🚀 **New Feature Highlight: Smart Daemon Auto-Installer (Self-Healing)**
Tired of seeing "Not Installed" after a framework update? We've completely overhauled how the Vector-X Daemon handles the Manager application! 

The `VectorDaemon` (running with `system_server` privileges) now features an **autonomous Smart Auto-Installer**. Upon every system boot, the daemon verifies the installed Manager's `versionCode` against its own internal version. If the Manager is missing, outdated, or if the Magisk ZIP failed to install it properly (a common issue on Android 14+), the Daemon will **silently extract and install the correct Manager APK directly from the module** in the background. 

No more manual APK extractions, no more "Not Installed" errors due to AIDL mismatches, and a fully automated update experience!

### Changelog:
- **[Feature]** Introduced a robust, Daemon-level silent background APK installer for the Vector-X Manager.
- **[Enhancement]** The framework is now completely "Self-Healing": if `customize.sh` is blocked from installing the APK during a module flash, the Daemon will automatically fix it upon boot.
- **[Under-the-Hood]** Safely fetches and compares `longVersionCode` (with strict backward compatibility for older Android versions) to trigger isolated `pm install` executions via the native root shell.
- **[Under-the-Hood]** Refactored `ConfigCache.kt` state management to instantly refresh IPC scopes post-installation, activating the Manager immediately without requiring an additional reboot.


---

🚀 **What's New in v2.0.17** 🚀

🚀 **New Feature Highlight: Smart Daemon Auto-Installer (Self-Healing)**
Tired of seeing "Not Installed" after a framework update? We've completely overhauled how the Vector-X Daemon handles the Manager application! 

The `VectorDaemon` (running with `system_server` privileges) now features an **autonomous Smart Auto-Installer**. Upon every system boot, the daemon verifies the installed Manager's `versionCode` against its own internal version. If the Manager is missing, outdated, or if the Magisk ZIP failed to install it properly (a common issue on Android 14+), the Daemon will **silently extract and install the correct Manager APK directly from the module** in the background. 

No more manual APK extractions, no more "Not Installed" errors due to AIDL mismatches, and a fully automated update experience!

### Changelog:
- **[Feature]** Introduced a robust, Daemon-level silent background APK installer for the Vector-X Manager.
- **[Enhancement]** The framework is now completely "Self-Healing": if `customize.sh` is blocked from installing the APK during a module flash, the Daemon will automatically fix it upon boot.
- **[Under-the-Hood]** Safely fetches and compares `longVersionCode` (with strict backward compatibility for older Android versions) to trigger isolated `pm install` executions via the native root shell.
- **[Under-the-Hood]** Refactored `ConfigCache.kt` state management to instantly refresh IPC scopes post-installation, activating the Manager immediately without requiring an additional reboot.


---

🚀 **What's New in v2.0.16** 🚀

### ⚠️ Critical Hotfix (v2.0.16)
This release primarily addresses a fatal Zygisk crash introduced in the previous build that caused the framework to silently break and display as **"Not Installed"** in the Manager app. 

*   **[Critical Fix]** Resolved a native crash in `system_server` caused by an IPC transaction code mismatch when fetching the obfuscation map. Zygisk injection now initializes flawlessly.
*   **[Fix]** Fixed native build macros (`MANAGER_PACKAGE_NAME`) which broke IPC package resolution.
*   **[Fix]** Restored ABI backward compatibility in `Module.aidl` to prevent crashes for users using older Manager APKs.
*   **[Fix]** Fixed Gradle memory allocation for faster builds and added missing `InternalApi.java`.
*   **[CI/CD]** Added a GitHub Action to automatically sync Magisk OTA files upon creating a new release.

> **Update Note:** If you are updating from a previous version and your Manager app does not refresh automatically after reboot, please manually uninstall the old Vector-X Manager and install the new APK extracted from this ZIP file.

---

### 🔥 Hot Reload & ⚙️ API 102 Features
*(Included from the major API 102 update)*

Welcome to a major developer-focused update! This brings full compatibility with the highly anticipated libxposed API 102, introducing game-changing features for module creators:

*   🔥 **Module Hot Reload Support:** The wait is over. Modules targeting API 102 can now dynamically reload their injected code in real-time. No more forced reboots or app restarts after every minor code change—drastically speeding up your development and testing iteration cycle!
*   ⚙️ **libxposed API 102 Core Integration:** Vector's internal framework bridge has been completely upgraded to seamlessly support the new API 102 architecture.
*   ⚛️ **Atomic Hook Replacements:** Introducing the new `replaceHook` capability. Developers can now atomically swap out active hooks on the fly without worrying about race conditions or manual unhook/rehook procedures.
*   🆔 **Advanced Hook Identity Tracking:** Fully adopted the new `HookHandle` system. This brings robust hook identity tracking and the ability to safely transfer active hooks (`getOldHookHandles`) during a hot reload handoff, ensuring extreme stability when updating modules on the fly.

Dive into the new API and enjoy a significantly faster and more powerful module development workflow!


---

🚀 **What's New in v2.0.15** 🚀

🚀 Vector v2.0.15 Release

Welcome to a major developer-focused update! This release brings full compatibility with the highly anticipated libxposed API 102, introducing game-changing features for module creators like Hot Reloading and advanced hook management.

🌟 What's New

* 🔥 **Module Hot Reload Support**: The wait is over. Modules targeting API 102 can now dynamically reload their injected code in real-time. No more forced reboots or app restarts after every minor code change—drastically speeding up your development and testing iteration cycle!
* ⚙️ **libxposed API 102 Core Integration**: Vector's internal framework bridge has been completely upgraded to seamlessly support the new API 102 architecture.
* ⚛️ **Atomic Hook Replacements**: Introducing the new `replaceHook` capability. Developers can now atomically swap out active hooks on the fly without worrying about race conditions or manual unhook/rehook procedures.
* 🆔 **Advanced Hook Identity Tracking**: Fully adopted the new `HookHandle` system. This brings robust hook identity tracking and the ability to safely transfer active hooks (`getOldHookHandles`) during a hot reload handoff, ensuring extreme stability when updating modules on the fly.

Dive into the new API and enjoy a significantly faster and more powerful module development workflow!


---

🚀 **What's New in v2.0.14** 🚀

# 🚀 Vector v2.0.14 Release

Welcome to a highly refined update focusing on debugging quality-of-life improvements, intelligent navigation, and essential system cleanup. This release makes module development and troubleshooting a much more pleasant experience!

🌟 **What's New**

- 🎨 **Logs UI Overhaul:** Completely revamped the log viewer interface for vastly improved readability. Logs are now dynamically colorized using `Spannable` strings based on their severity level (Errors in Red, Warnings in Orange, and metadata timestamps in a subtle Gray). We also added vertical spacing to let the text "breathe", making forensic debugging easier than ever.
- 🧭 **Intelligent Release Redirects:** Enhanced the "Open in Browser" arrow button for repository modules. The app now parses GitHub URLs and attempts to dynamically route you directly to the module's specific `/releases/tag/` or `/releases` page, instead of blindly dumping you on the repository's root page. 
- 🗂️ **Proper Log Export Naming:** Replaced the legacy archive nomenclature. Exported ZIP files containing your logs will now correctly save as `Vector-X_YYYY-MM-DD.zip` instead of the old `LSPosed_` prefix.
- 🧹 **Defunct Feature Cleanup:** Completely stripped out the dead "Hide Launcher Icon" option from the settings, IPC, and AIDL interfaces. This legacy feature relied on older Android mechanisms that are no longer supported on modern OS versions, so it was removed to reduce clutter and prevent user confusion.

🔧 **Under the Hood**
- ⚙️ **Optimized Codebase:** Cleaned up unused AIDL endpoints (`setHiddenIcon`) and related bindings across the Manager and Daemon, making the codebase leaner and slightly more optimized.


---

🚀 **What's New in v2.0.12** 🚀

# 🚀 Vector v2.0.12 Release

Welcome to the most robust and highly polished release of Vector yet! This massive update not only transforms the user downloading experience and fixes theme visibility, but also brings deep stability improvements to our build system, IDE synchronization, and introduces new localizations.

### 🌟 What's New
* **Native Downloader Engine**: Completely stripped out the unreliable Chrome Custom Tabs downloader that caused freezing/ANR on HyperOS. Module assets (APKs, ZIPs) are now downloaded flawlessly in the background using the native Android Download Manager (downloads will directly save to your `Downloads/` folder with proper progress notifications).
* **UI Light Theme Fix**: Fixed a massive readability issue where text inside the Repository and Modules tabs turned invisible/light-grey when the system was set to Light Theme. Strict Material 3 (Monet) colors are now enforced across the board, guaranteeing sharp and highly readable text regardless of your theme preference.
* **Intelligent URL Fallback**: Fixed the "URL not available" error when attempting to open a repository in the browser. The manager now intelligently falls back to the module's source or homepage URL if a specific release link is missing.
* **Internationalization (i18n)**: Introduced full UI translation and localization for the **Serbian (Latin)** language in the Manager App, greatly expanding accessibility for regional users.

### 🛠️ Developer & Build Improvements
* **CMake & AGP Synchronization**: Fully resolved Native C++ build failures in continuous integration pipelines. CMake versions are now strictly enforced natively through the project structure.
* **IDE & Language Server Fixes**: Cleared all false-positive syntax errors and Eclipse JDT/VSCode "Unsupported class file major version 69" issues. The Gradle internal environment is now strictly pinned to JDK 21.
* **Apache Commons Architecture**: Refactored internal code generation paths (`ClassUtilsX` and `SerializationUtilsX`) to comply with strict Java package guidelines, eliminating missing class exceptions.

### ⚙️ Installation
1. Flash the provided `Vector-v2.0.12-Release.zip` module via **Magisk** or KernelSU.
2. Reboot your device.
3. The stealth manager will appear automatically. (If updating from a previous version, the old manager will be seamlessly replaced).


---

🚀 **What's New in v2.0.10** 🚀

🔹 **UI Bug Fix (HyperOS/MIUI)**: Fixed a critical freeze/ANR that occurred when opening the "Assets" dialog in the module repository on Xiaomi devices with HyperOS.
🔹 **Manager Self-Update System**: Fixed the automatic background installation of updates when downloaded via Magisk. The manager will now reliably override the old app without requiring a manual restart.
🔹 **Bug Fix**: Addressed an NPE crash when parsing repositories with missing release assets or empty URL configurations.
🔹 **UI Optimization**: Enhanced the Magisk flashing process interface with a cleaner aesthetic and more verbose steps.

---

🚀 **What's New in v2.0.8** 🚀

🔹 **Ultimate Stealth Architecture (Phase 4)**: The entire core framework and application ID have been renamed to `org.ahmoze.vector` and `Vector-X` respectively, providing 100% immunity against Anti-Cheat mechanisms that scan for the presence of the `org.lsposed.manager` package.
🔹 **Parasitic Manager Removal**: Since Vector-X is now natively stealthy via deep package renaming and Anonymous Remapping, the legacy Parasitic Manager UI (and its popups) have been completely removed for a cleaner, faster experience.
🔹 **General Fixes**: Codebase completely purged of legacy LSPosed strings.

---

🚀 **What's New in v2.0.7** 🚀

🔹 **Stealth Architecture (Phase 3)**: Introduced an advanced C++ memory hiding mechanism (Anonymous Remapping) to evade user-space Anti-Cheat systems.
🔹 **UI Optimization**: Fixed an ANR (Application Not Responding) issue that caused the Vector Manager to freeze when searching for remote modules on the Repository tab.
🔹 **Update System**: OTA updates are now routed through the official Vector-X repository for seamless future releases.
🔹 **Build System**: Cleaned up generated release packages for a better user experience (e.g., `Vector-v2.0.7-Release.zip`).

### 🛠️ Fixes & Improvements
* **Zygisk Stealth Architecture:** Dynamic Binder Randomization and Kotlin IPC Cleanup.
* General stability and UI polish for the update system.
