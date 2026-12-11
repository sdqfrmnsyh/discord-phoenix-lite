# Discord Phoenix Lite - Modification Details

Below are the details of each modification performed by the scripts.

## 1. Telemetry Off (Binary Patch)

**File:** `bin/discord-phoenix`  
**Change:** String `dc-telemetry.net` replaced with `dc-telemetry.off`  
**Offset:** 23144400 (0x16127d0)  
**Effect:** Every time Discord attempts to send telemetry to `dc-telemetry.net`, DNS fails because the `.off` TLD is invalid. The request is not sent.

**Risk:** If Discord performs an integrity check on the binary at startup, the application may fail to launch. If this happens, restore from backup.

## 2. LD_PRELOAD Inject Telemetry Blocker

**File:** `src/inject.c` → `inject.so`  
**Mechanism:** `LD_PRELOAD` forces the dynamic linker to load this shared library before system libraries. This library overrides two functions:

- `getaddrinfo("dc-telemetry.net", ...)` → returns `EAI_FAIL` (DNS lookup fails)
- `connect()` to IP `dc-telemetry.net` on port 80/443 → returns `ECONNREFUSED` (connection refused)

**Effect:** Discord telemetry connections are blocked at the system level. No data is sent to Discord's telemetry server.

**Risk:** Some applications do not like `LD_PRELOAD`. If Discord crashes, disable `LD_PRELOAD` and run the binary directly.

## 3. Krisp Noise Suppression Removed

**File:** `lib/discord-phoenix/krisp-*.kef`  
**Files removed:**
- `krisp-bvc-o-pro-v3.kef` (15 MB)
- `krisp-nc-o-med-v7.kef` (5.8 MB)
- `krisp-nc-o-lite-v1.kef` (2.9 MB)
- `krisp-nc-o-nb-v2.kef` (2.8 MB)
- `krisp-vad-o-v2.kef` (592 KB)

**Effect:** Krisp noise suppression feature in voice calls is not available. Regular voice calls still work normally.

**Saved:** ~27 MB disk space

## 4. Unused Locales Removed

**File:** `modules/discord_cef-0/discord_cef/locales/*.pak`  
**Effect:** Only the system language (detected from `$LANG`) and `en-US` (fallback) are kept. All other locale files are removed.

**Examples:**
- System language Indonesia (`id_ID.UTF-8`) → keeps `id.pak` + `en-US.pak`
- System language Japan (`ja_JP.UTF-8`) → keeps `ja.pak` + `en-US.pak`
- System language English (`en_US.UTF-8`) → keeps `en-US.pak`

**Saved:** Variable (depends on how many locale files existed)

## 5. Crash Handler Replaced with Stub

**File:** `lib/discord-phoenix/discord-desktop-crash-handler`  
**Original:** 8.5 MB ELF binary  
**Stub:** 772 KB, only `exit(0)`

**Effect:** Crash reporting is not sent to Discord/Sentry when the application crashes. The application still runs normally.

**Saved:** ~7.8 MB disk space

**Risk:** No crash report if the application errors.

## Important Notes

1. **Each Discord update will overwrite the binary**, so modifications are lost and must be reapplied.
2. Modifying the binary violates Discord Terms of Service.
3. Always backup before running `install.sh` or `apply.sh`.
4. If there is an error, run `revert.sh` to restore originals.
5. Using a **dump account** is recommended to reduce risk to your main account.