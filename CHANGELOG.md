# Changes

## 2026-12-03

- Detect Lua LuCI without Ucode and select the last official Lua-template package, Argon 2.3.2.
- Detect Ucode LuCI and required tools embedded in firmware without OPKG records, then allow the verified Argon 3.2.0 IPK to install with its dependency metadata override.
- Permit its OPKG dependency metadata override only after checking the embedded Lua runtime and jsonfilter.
- Diagnose missing native feeds and dependencies before installing Argon 3.2.0; prefer a compatible native-feed package when available.
- Keep Argon 3.2.0 as the latest verified upstream release; document that centered login layout requires Argon 3.x.

## 2026-11-29

- Verified upstream Argon 3.2.0 IPK and APK v3 packages.
- Migrate installed legacy config plugin before theme installation.
- Reject APK v2 before package changes; preserve native firmware feeds.
- Concise Russian/English README and cover image.
