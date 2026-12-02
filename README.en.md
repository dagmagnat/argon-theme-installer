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

For Ucode LuCI, the installer selects **Argon 3.2.0**, the latest official release as of 3 December 2026. Settings are integrated; the old standalone plugin is unnecessary. If installed, the matching migration package goes first. `--theme-only` does not bypass that migration. Back up LuCI settings before upgrading.

Some forks embed LuCI and its dependencies in firmware without registering them in OPKG. For the reported X-WRT 26.10 build, the installer checks the Ucode Bootstrap template, `math.so` and required programs, then installs **Argon 3.2.0** with `--force-depends` to bypass missing dependency records only. It adds no other feeds. If Ucode is absent but older **Lua LuCI** is present, the installer selects the official **Argon 2.3.2** package with Lua templates. Without `curl`, its online wallpapers may not work; it also lacks the **Classic sidebar / Centered card** switch.

## Compatibility

| System | Package |
|---|---|
| OpenWrt / fork with OPKG and compatible LuCI | IPK |
| Ucode LuCI embedded in firmware but absent from OPKG records | Argon 3.2.0 after runtime checks |
| Lua LuCI without Ucode | Argon 2.3.2 with Lua templates |
| OpenWrt / fork with native apk-tools 3.x | APK v3 |
| apk-tools 2.x | Cannot read bundled APK; installation stops |
| Firmware without LuCI / incompatible dependencies | Not guaranteed |

No feed replacement, package-manager replacement, firmware upgrade or blanket package upgrade. Not tested on every router model. The two login layouts shown in Argon 3.x screenshots are available under **System → Argon Config → Login layout** on firmware with Ucode LuCI.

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
