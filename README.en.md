[Русский](README.md) · [**English**](README.en.md)

<p align="center"><img src="assets/argon-banner.png" alt="Argon Theme Installer" width="1000"></p>

# Argon Theme Installer

Install or update the **Argon LuCI theme** on compatible OpenWrt, ImmortalWrt, X-Wrt and related builds. The script uses native OPKG or APK v3, verifies package SHA-256 and records the previous theme. Compatibility depends on LuCI, dependencies and package format, not firmware branding alone.

## Install or update

One command for OPKG and APK v3, with HTTPS verification:

```sh
wget -O /tmp/argon-install.sh https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh && sh /tmp/argon-install.sh
```

Preview without installing:

```sh
sh /tmp/argon-install.sh --dry-run
```

The theme is pinned to **3.2.0**. Settings are integrated; the old standalone plugin is not needed. If installed, the script installs the matching migration package first, then the theme. Migration failure stops theme installation. `--theme-only` remains compatible but does not bypass required legacy-plugin migration. Back up LuCI settings before upgrading.

## Compatibility

| System | Package |
|---|---|
| OpenWrt / fork with OPKG and compatible LuCI | IPK |
| OpenWrt / fork with native apk-tools 3.x | APK v3 |
| apk-tools 2.x | Cannot read bundled APK; installation stops |
| Firmware without LuCI / incompatible dependencies | Not guaranteed |

No feed replacement, package-manager replacement, firmware upgrade or blanket package upgrade. Not tested on every router model.

## HTTPS troubleshooting

Check the clock and CA certificates. On APK systems:

```sh
date
apk update && apk add ca-bundle ca-certificates
```

Keep TLS verification enabled. If HTTPS cannot be prepared, transfer the full project from your computer and run `sh install.sh --skip-update` locally. This skips downloads/index preparation rather than repairing certificates; missing dependencies may still require internet.

## Other commands

```sh
sh /tmp/argon-install.sh --help
sh /tmp/argon-install.sh --force-online
/etc/init.d/uhttpd restart
```

## Uninstall

```sh
wget -O /tmp/argon-uninstall.sh https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/uninstall.sh && sh /tmp/argon-uninstall.sh
```

Refresh LuCI without cache. The saved previous theme is restored if available; otherwise Bootstrap is used.

[Upstream installation/migration instructions](https://github.com/jerrykuku/luci-theme-argon/blob/v3.2.0/README.md#install) · [Details](GUIDE.en.md)
