[Current instructions](README.en.md). Archived instructions for the older package set below; do not use them for Argon 3 migration.

# Argon Theme Installer

Universal installer for the **LuCI Argon** theme on OpenWrt-like firmware: **OpenWrt**, **ImmortalWrt**, **X-Wrt**, and similar OpenWrt-based builds.

The script automatically detects the package manager on the router:

- if `apk` is available, it installs `.apk` packages for newer OpenWrt/APK-based systems;
- if `opkg` is available, it installs `.ipk` packages for classic OpenWrt/OPKG-based systems.

> Important: `APK` here means the OpenWrt/Alpine package format, **not Android APK**.

## What the installer does

- updates package lists with `opkg update` or `apk update`;
- on OpenWrt 25.x with `apk`, displays the router clock and installs missing `ca-bundle` and `ca-certificates` before downloading theme packages;
- installs `luci-theme-argon`;
- installs `luci-app-argon-config`;
- enables Argon as the active LuCI theme;
- clears LuCI cache;
- restarts `rpcd` and `uhttpd` so the web interface reloads correctly.

## What the installer does NOT do

- it does not replace OpenWrt repositories;
- it does not edit package feeds;
- it does not run `apk upgrade`;
- it does not run `opkg upgrade`;
- it does not upgrade firmware;
- it does not install AmneziaWG/WireGuard or any other VPN packages.

This is intentional: the installer only installs the theme and avoids breaking native package updates.

## Included packages

For OPKG-based systems, for example OpenWrt 23/24:

```text
luci-theme-argon_2.3.2-r20250207_all1.ipk
luci-app-argon-config_0.9_all.ipk
```

For APK-based systems, for example newer OpenWrt 25+ builds:

```text
luci-theme-argon-2.4.3-r20250722.apk
luci-app-argon-config-1.0-r20230608.apk
```

LuCI theme packages are usually not selected by router CPU architecture. For Argon, the important part is the package manager type: `opkg` or `apk`.

## Important note about package list updates

Before installing Argon, the script automatically runs:

```sh
# On OPKG-based systems
opkg update

# On APK-based systems
apk update
```

This is required so the package manager can see current dependencies from the firmware's native repositories. This is **not a firmware upgrade** and **not a mass upgrade of installed packages**. The script does not run `opkg upgrade` or `apk upgrade`.

If you really need to disable package list updates, use `--skip-update`, but this is not recommended for normal installation. This also skips automatic CA installation on OpenWrt 25 to preserve installation from local archives. Missing theme dependencies may still require internet access.

## One-command installation

Connect to the router over SSH and run:

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh)"
```

If your router has `curl` instead of `wget`:

```sh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh)"
```

After installation, refresh LuCI or log in to the web interface again.

## Safe dry run

You can check what the script detects without changing the system:

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh)" -- --dry-run
```

## Install only the theme, without Argon config app

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh)" -- --theme-only
```

## If dependencies are missing

The script already runs `opkg update` or `apk update` before installation. If installation still fails because dependencies are missing, you can run the extended dependency recovery mode:

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh)" -- --force-online
```

This mode does **not** replace repositories. It only uses the package sources already configured in your firmware.

## Uninstall

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/uninstall.sh)"
```

The uninstall script removes `luci-theme-argon` and `luci-app-argon-config`, then restores the previous LuCI theme if it was saved. If no previous theme is found, it falls back to Bootstrap.

## Local installation without GitHub

You can copy the whole project to the router, for example to `/tmp/argon-theme-installer`, and run:

```sh
cd /tmp/argon-theme-installer
sh install.sh
```

In this mode, the script uses local packages from `packages/` and does not download them again.

## install.sh options

```text
--theme-only       install only luci-theme-argon, skip luci-app-argon-config
--force-online     extended dependency recovery mode
--skip-update      skip package indexes and automatic OpenWrt 25 CA installation
--dry-run          show detected system and selected packages without installing
--base-url URL     use another raw URL for package downloads
-h, --help         show help
```

## Troubleshooting

### OpenWrt 25: Invalid SSL certificate

Normal installation runs `apk update`, then checks for `ca-bundle`,
`ca-certificates` and a nonempty `/etc/ssl/certs/ca-certificates.crt`.
Missing CA packages are installed with `apk add ca-bundle ca-certificates`
before downloading Argon. TLS verification remains enabled; downloads no
longer retry with `--no-check-certificate` or `curl -k`.

The router date is displayed. A year before 2025 stops normal online
installation with clock-repair guidance. This only detects an obviously
invalid year; it does not prove time synchronization. Compare with your PC.
If incorrect, run `/etc/init.d/sysntpd restart`, wait 20–30 seconds and check
`date` again. The installer does not change the clock or NTP configuration.

**If downloading `install.sh` itself fails, the script has not started and
cannot fix that download.** First check the time and prepare CA packages:

```sh
date
apk update && apk add ca-bundle ca-certificates
wget -O /tmp/argon-install.sh https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/install.sh && sh /tmp/argon-install.sh
```

Alternatively, extract the ZIP on a PC, copy the entire
`argon-theme-installer-main` folder to `/tmp` using SCP/SFTP, then run:

```sh
cd /tmp/argon-theme-installer-main
sh install.sh
```

If `apk update` also fails certificate verification, installation stops with
diagnostics. Transfer trusted CA packages and their required dependencies for
your firmware from a PC. `sh install.sh --skip-update` uses bundled theme
packages without HTTPS preparation; this bypasses the download rather than
repairing system HTTPS, and missing theme dependencies may still need internet.

`--dry-run` reports the planned CA preparation without installing certificates
or changing the clock. CA preparation applies to `25.*` releases with `apk`;
other versions and OPKG do not get additional packages.

### LuCI did not change after installation

Refresh the page without cache or log in again. You can also restart the web interface:

```sh
/etc/init.d/uhttpd restart
/etc/init.d/rpcd restart
```

### APK installation reports an untrusted package

This is expected for a local package from GitHub. The script uses:

```sh
apk add --allow-untrusted file.apk
```

### LuCI does not open after installation

Connect through SSH and remove the theme:

```sh
sh -c "$(wget -O- https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main/uninstall.sh)"
```

### I use ImmortalWrt or X-Wrt

The script is not hardcoded to one firmware name. It checks for `apk` or `opkg`, so it should work on OpenWrt forks if they use a compatible package manager and LuCI.

## For developers

Environment variables:

```sh
REPO_OWNER="dagmagnat"
REPO_NAME="argon-theme-installer"
REPO_BRANCH="main"
BASE_URL="https://raw.githubusercontent.com/dagmagnat/argon-theme-installer/main"
```

Run from another fork:

```sh
REPO_OWNER="YOUR_GITHUB_USERNAME" REPO_NAME="argon-theme-installer" sh -c "$(wget -O- https://raw.githubusercontent.com/YOUR_GITHUB_USERNAME/argon-theme-installer/main/install.sh)"
```

## Important note about AmneziaWG

AmneziaWG is not included in this installer. It needs a separate installer because VPN/kernel packages depend on target, subtarget, architecture, and kernel version. A LuCI theme like Argon usually does not need that kind of check.
