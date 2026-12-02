#!/bin/sh
# OpenWrt Argon universal installer
# Uses the firmware's native OPKG or APK v3 package manager.

set -eu

REPO_OWNER="${REPO_OWNER:-dagmagnat}"
REPO_NAME="${REPO_NAME:-argon-theme-installer}"
REPO_BRANCH="${REPO_BRANCH:-main}"
BASE_URL="${BASE_URL:-https://raw.githubusercontent.com/${REPO_OWNER}/${REPO_NAME}/${REPO_BRANCH}}"

TMP_DIR="${TMPDIR:-/tmp}/argon-installer.$$"
INSTALL_CONFIG=1
DRY_RUN=0
FORCE_ONLINE=0
UPDATE_LISTS=1
OPKG_ADD_ALL=0
LUA_LUCI_ROOT="${LUA_LUCI_ROOT:-/usr/lib/lua/luci}"

OPKG_THEME="luci-theme-argon_3.2.0_all.ipk"
OPKG_CONFIG="luci-app-argon-config_3.2.0_all.ipk"
OPKG_LUA_THEME="luci-theme-argon_2.3.2-r20250207_all.ipk"
APK_THEME="luci-theme-argon-3.2.0-r1.apk"
APK_CONFIG="luci-app-argon-config-3.2.0-r1.apk"

SHA_OPKG_THEME="82f58fb90815ae94cb1131fb4066f923a5dbfdefb538a5f0d035dbc66bc3e992"
SHA_OPKG_CONFIG="ba9cb63ee3875ef8db96697232f71998941499e5111984002efdab51bc69617d"
SHA_OPKG_LUA_THEME="8836e6bb0f94d610c87a9077fbfbd1681f4f0d17b29d6d3af13a58ca4f504a33"
SHA_APK_THEME="1cb04a7f3a6dcf292fe76d3771c911d01013fa4da23ddb550314feb927a86c2e"
SHA_APK_CONFIG="ba71654903fb7a7536dbc0a78ffdda87103e3ab13e4df76484602fd9fbc9dd3d"

# Read from the control file of the bundled 3.2.0 IPK. Keep in sync on upgrades.
OPKG_THEME_DEPS="libc luci-base wget-ssl ca-bundle jsonfilter ucode-mod-math flock coreutils coreutils-timeout"

log() { printf '%s\n' "[argon] $*"; }
warn() { printf '%s\n' "[argon][warn] $*" >&2; }
fail() { printf '%s\n' "[argon][error] $*" >&2; exit 1; }

usage() {
    cat <<EOF
OpenWrt Argon universal installer

Usage:
  sh install.sh [options]

Options:
  --theme-only       compatibility option; config is integrated, old plugin still migrates
  --force-online     retry opkg update and the package install once on failure
  --skip-update      skip package indexes and automatic OpenWrt 25 CA installation
  --dry-run          print detected system and selected packages without installing
  --base-url URL     override package download base URL
  -h, --help         show this help

Environment:
  REPO_OWNER         GitHub owner, default: ${REPO_OWNER}
  REPO_NAME          GitHub repo, default: ${REPO_NAME}
  REPO_BRANCH        GitHub branch, default: ${REPO_BRANCH}
  BASE_URL           full raw base URL, overrides owner/name/branch
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --theme-only) INSTALL_CONFIG=0 ;;
        --force-online) FORCE_ONLINE=1 ;;
        --skip-update) UPDATE_LISTS=0 ;;
        --dry-run) DRY_RUN=1 ;;
        --base-url) shift; [ "$#" -gt 0 ] || fail "--base-url requires a value"; BASE_URL="$1" ;;
        --base-url=*) BASE_URL="${1#*=}" ;;
        -h|--help) usage; exit 0 ;;
        *) fail "Unknown option: $1" ;;
    esac
    shift
done

cleanup() { rm -rf "$TMP_DIR" 2>/dev/null || true; }
trap cleanup EXIT INT TERM

read_openwrt_info() {
    DISTRIB_ID="unknown"
    DISTRIB_RELEASE="unknown"
    DISTRIB_TARGET="unknown"
    DISTRIB_ARCH="unknown"
    [ -r /etc/openwrt_release ] && . /etc/openwrt_release || true
    if [ "$DISTRIB_ID" = "unknown" ] && [ -r /etc/os-release ]; then
        # shellcheck disable=SC1091
        . /etc/os-release || true
        DISTRIB_ID="${NAME:-unknown}"
        DISTRIB_RELEASE="${VERSION_ID:-unknown}"
    fi
}

detect_pkg_manager() {
    # Some OPKG firmware also ships an unrelated APK binary; OPKG remains native.
    if command -v opkg >/dev/null 2>&1; then
        echo "opkg"
    elif command -v apk >/dev/null 2>&1; then
        echo "apk"
    else
        echo "unknown"
    fi
}

have() { command -v "$1" >/dev/null 2>&1; }

is_openwrt25_apk() {
    [ "$PKG_MANAGER" = "apk" ] || return 1
    case "$DISTRIB_RELEASE" in
        25.*) return 0 ;;
        *) return 1 ;;
    esac
}

https_help() {
    warn "HTTPS failed. Check 'date', internet access and trusted CA certificates."
    warn "If the clock is wrong: /etc/init.d/sysntpd restart; then verify 'date' again."
    warn "On OpenWrt 25/APK: apk update && apk add ca-bundle ca-certificates"
    warn "If APK also fails TLS verification, transfer trusted CA packages and dependencies from a PC."
    warn "If install.sh itself cannot be downloaded, copy the extracted project to /tmp using SCP/SFTP."
}

check_openwrt25_clock() {
    is_openwrt25_apk || return 0
    log "Router time: $(date) (compare with the actual date/time)"
    # A lower bound only: an apparently plausible date does not prove NTP sync.
    clock_year="$(date +%Y)"
    case "$clock_year" in
        ''|*[!0-9]*) warn "Cannot validate the router clock; check it manually." ;;
        *)
            if [ "$clock_year" -lt 2025 ]; then
                warn "The clock predates OpenWrt 25; TLS certificate verification may fail."
                if [ "$DRY_RUN" = "0" ] && [ "$UPDATE_LISTS" = "1" ]; then
                    https_help
                    fail "Correct the router clock before online installation."
                fi
            fi
            ;;
    esac
}

ensure_openwrt25_ca() {
    is_openwrt25_apk || return 0
    if [ "$UPDATE_LISTS" = "0" ]; then
        log "Automatic CA installation skipped by --skip-update"
        return 0
    fi
    if [ "$DRY_RUN" = "1" ]; then
        log "DRY-RUN: ensure ca-bundle and ca-certificates with apk add"
        return 0
    fi
    if apk info -e ca-bundle >/dev/null 2>&1 &&
       apk info -e ca-certificates >/dev/null 2>&1 &&
       [ -s /etc/ssl/certs/ca-certificates.crt ]; then
        log "Trusted CA certificates are already installed"
        return 0
    fi
    log "Installing HTTPS prerequisites: ca-bundle ca-certificates"
    if ! apk add ca-bundle ca-certificates; then
        https_help
        fail "CA installation failed; Argon has not been installed."
    fi
    if [ ! -s /etc/ssl/certs/ca-certificates.crt ]; then
        fail "CA bundle is missing or empty after installation. Check package files; try: apk fix ca-bundle"
    fi
}

refresh_package_lists() {
    [ "$UPDATE_LISTS" = "1" ] || {
        log "Package list update skipped by --skip-update"
        return 0
    }

    if [ "$DRY_RUN" = "1" ]; then
        case "$PKG_MANAGER" in
            opkg) log "DRY-RUN: opkg update" ;;
            apk) log "DRY-RUN: apk update" ;;
        esac
        return 0
    fi

    case "$PKG_MANAGER" in
        opkg)
            log "Updating OPKG package lists: opkg update"
            opkg update || fail "opkg update failed. Check internet access and configured OpenWrt feeds."
            ;;
        apk)
            log "Updating APK package indexes: apk update"
            if ! apk update; then
                is_openwrt25_apk && https_help
                fail "apk update failed. Check internet access and configured OpenWrt repositories."
            fi
            ;;
    esac
}

fetch_file() {
    url="$1"
    out="$2"

    log "Downloading: $url"
    if have uclient-fetch; then
        uclient-fetch -O "$out" "$url" && return 0
    elif have wget; then
        wget -O "$out" "$url" && return 0
    elif have curl; then
        curl -L --fail -o "$out" "$url" && return 0
    else
        fail "wget/curl/uclient-fetch not found"
    fi
    https_help
    fail "Download failed: $url"
}

check_sha256() {
    file="$1"
    expected="$2"
    [ -n "$expected" ] || return 0
    if ! have sha256sum; then
        warn "sha256sum not found; checksum verification skipped"
        return 0
    fi
    actual="$(sha256sum "$file" | awk '{print $1}')"
    [ "$actual" = "$expected" ] || fail "checksum mismatch for $(basename "$file")"
}

local_or_download() {
    rel="$1"
    out="$2"
    sha="$3"

    # If packages are present next to this script, use them. Useful when the repo was copied to /tmp manually.
    script_dir="$(CDPATH= cd -- "$(dirname -- "$0")" 2>/dev/null && pwd || echo .)"
    if [ -f "$script_dir/$rel" ]; then
        cp "$script_dir/$rel" "$out"
    else
        fetch_file "$BASE_URL/$rel" "$out"
    fi
    check_sha256 "$out" "$sha"
}

backup_luci_theme_setting() {
    mkdir -p /etc/argon-installer 2>/dev/null || true
    if have uci && [ ! -f /etc/argon-installer/previous-mediaurlbase ]; then
        uci get luci.main.mediaurlbase >/etc/argon-installer/previous-mediaurlbase 2>/dev/null || true
    fi
}

activate_argon() {
    if have uci; then
        backup_luci_theme_setting
        uci set luci.main.mediaurlbase='/luci-static/argon' || true
        uci commit luci || true
    fi
    rm -f /tmp/luci-indexcache /tmp/luci-indexcache.* 2>/dev/null || true
    rm -rf /tmp/luci-modulecache /tmp/luci-modulecache/ 2>/dev/null || true
    /etc/init.d/rpcd restart 2>/dev/null || killall -HUP rpcd 2>/dev/null || true
    /etc/init.d/uhttpd restart 2>/dev/null || true
}

config_installed() {
    if [ "$PKG_MANAGER" = opkg ]; then
        opkg list-installed luci-app-argon-config 2>/dev/null | grep -q '^luci-app-argon-config '
    else
        apk info -e luci-app-argon-config >/dev/null 2>&1
    fi
}

opkg_install() {
    if [ "$OPKG_ADD_ALL" = 1 ]; then
        opkg --add-arch all:1 install "$@"
    else
        opkg install "$@"
    fi
}

opkg_package_known() {
    # Match the complete package name; a substring match can hide missing feeds.
    opkg list-installed "$1" 2>/dev/null | awk -F ' - ' -v name="$1" '$1 == name { found=1 } END { exit !found }' && return 0
    opkg list "$1" 2>/dev/null | awk -F ' - ' -v name="$1" '$1 == name { found=1 } END { exit !found }'
}

check_opkg_architecture() {
    archs="$(opkg print-architecture 2>/dev/null || true)"
    [ -n "$archs" ] || { warn "opkg did not report package architectures"; return 0; }
    log "OPKG architectures: $(printf '%s' "$archs" | tr '\n' ' ')"
    if ! printf '%s\n' "$archs" | awk '$1 == "arch" && $2 == "all" { found=1 } END { exit !found }'; then
        warn "OPKG does not list the architecture-independent 'all' format. Using it for this install only."
        OPKG_ADD_ALL=1
    fi
}

missing_opkg_dependencies() {
    missing=""
    for dep in $OPKG_THEME_DEPS; do
        if ! opkg_package_known "$dep"; then missing="$missing $dep"; fi
    done
    printf '%s\n' "${missing# }"
}

opkg_failure_help() {
    warn "Run: opkg print-architecture; opkg list-installed luci-base; opkg list luci-base"
    warn "Check the firmware feeds in /etc/opkg/distfeeds.conf and /etc/opkg/customfeeds.conf."
    warn "Use feeds built for this exact firmware and CPU architecture; mixing OpenWrt feeds with X-WRT can break packages."
}

legacy_lua_luci() {
    # Argon 3 ships Ucode templates only. The last official Lua-template
    # release is 2.3.2; its header.htm is required by these older builds.
    [ -f "$LUA_LUCI_ROOT/template.lua" ] &&
    [ -d "$LUA_LUCI_ROOT/view" ] &&
    ! have ucode
}

embedded_ucode_luci() {
    # Some firmware images contain LuCI and all required tools in ROM, while
    # their OPKG database records only packages installed after flashing.
    [ -f /usr/share/ucode/luci/template/themes/bootstrap/header.ut ] &&
    [ -f /usr/lib/ucode/math.so ] &&
    have ucode && have jsonfilter && have wget && have flock && have timeout &&
    ! opkg_package_known luci-base
}

migrate_opkg_config() {
    config_installed || return 0
    config="$TMP_DIR/$OPKG_CONFIG"
    local_or_download "packages/opkg/$OPKG_CONFIG" "$config" "$SHA_OPKG_CONFIG"
    if [ "$DRY_RUN" = 1 ]; then
        log "DRY-RUN: opkg install $config (migration first)"
    else
        opkg_install "$config" || fail "Argon config migration failed; theme not installed."
    fi
}

install_lua_theme() {
    have jsonfilter || fail "Lua LuCI detected, but jsonfilter is missing; the legacy Argon theme needs it."
    opkg_package_known libc || fail "Lua LuCI detected, but libc is not registered in OPKG."
    have curl || warn "curl is unavailable; Argon 2.3.2 online wallpapers may not work."
    warn "This LuCI uses Lua templates and has no ucode. Argon 3.2.0 is incompatible; selecting Argon 2.3.2."
    theme="$TMP_DIR/$OPKG_LUA_THEME"
    mkdir -p "$TMP_DIR"
    local_or_download "packages/opkg/$OPKG_LUA_THEME" "$theme" "$SHA_OPKG_LUA_THEME"
    if [ "$DRY_RUN" = 1 ]; then
        log "DRY-RUN: opkg --force-depends install $theme (LuCI runtime is built into firmware)"
        return 0
    fi
    # Some forks include LuCI in the firmware image without registering
    # luci-lua-runtime with OPKG. Verify files above before bypassing metadata.
    opkg --force-depends install "$theme" || { opkg_failure_help; fail "Lua-compatible Argon installation failed."; }
    log "Installed Argon 2.3.2 for Lua LuCI. Argon 3 login layout modes need Ucode LuCI."
}

install_with_opkg() {
    if legacy_lua_luci; then install_lua_theme; return 0; fi
    theme="$TMP_DIR/$OPKG_THEME"
    mkdir -p "$TMP_DIR"
    local_or_download "packages/opkg/$OPKG_THEME" "$theme" "$SHA_OPKG_THEME"
    check_opkg_architecture
    missing="$(missing_opkg_dependencies)"
    if [ -n "$missing" ]; then
        warn "Bundled Argon 3.2.0 dependencies unavailable from installed packages or configured feeds: $missing"
        if embedded_ucode_luci; then
            warn "Ucode LuCI and required runtime tools are present in firmware but absent from OPKG records."
            migrate_opkg_config
            if [ "$DRY_RUN" = 1 ]; then
                log "DRY-RUN: opkg --force-depends install $theme (verified embedded runtime)"
                return 0
            fi
            opkg --force-depends install "$theme" || { opkg_failure_help; fail "Embedded-Ucode Argon installation failed."; }
            log "Installed Argon 3.2.0 on embedded Ucode LuCI."
            return 0
        fi
        if opkg_package_known luci-theme-argon; then
            log "Trying the Argon package from this firmware's own feed."
            if [ "$DRY_RUN" = 1 ]; then log "DRY-RUN: opkg install luci-theme-argon"; return 0; fi
            opkg_install luci-theme-argon || { opkg_failure_help; fail "Native-feed Argon installation failed."; }
            log "Installed the firmware-feed version; check 'opkg list-installed luci-theme-argon' for its version."
            return 0
        fi
        opkg_failure_help
        fail "The firmware feeds cannot supply this release's dependencies or a compatible Argon package."
    fi
    migrate_opkg_config
    if [ "$DRY_RUN" = 1 ]; then log "DRY-RUN: opkg install $theme"; return 0; fi
    if opkg_install "$theme"; then return 0; fi
    if [ "$FORCE_ONLINE" = 1 ]; then
        opkg update || { opkg_failure_help; fail "opkg update failed on retry."; }
        opkg_install "$theme" || { opkg_failure_help; fail "opkg install failed after retry."; }
    else
        opkg_failure_help
        fail "opkg install failed. --force-online can retry the native feeds."
    fi
}

apk_add_local() { apk add --allow-untrusted "$@"; }

install_with_apk() {
    case "$(apk --version)" in
        *apk-tools\ 3.*) ;;
        *) fail "Argon 3 APK packages require native apk-tools 3.x. Do not replace the firmware package manager." ;;
    esac
    theme="$TMP_DIR/$APK_THEME"
    config="$TMP_DIR/$APK_CONFIG"
    mkdir -p "$TMP_DIR"
    local_or_download "packages/apk/$APK_THEME" "$theme" "$SHA_APK_THEME"
    if config_installed; then
        local_or_download "packages/apk/$APK_CONFIG" "$config" "$SHA_APK_CONFIG"
        if [ "$DRY_RUN" = 1 ]; then
            log "DRY-RUN: apk add --allow-untrusted $config (migration first)"
        else
            apk_add_local "$config" || fail "Argon config migration failed; theme not installed."
        fi
    fi
    if [ "$DRY_RUN" = 1 ]; then log "DRY-RUN: apk add --allow-untrusted $theme"; return 0; fi
    apk_add_local "$theme"
}

read_openwrt_info
PKG_MANAGER="$(detect_pkg_manager)"

log "Firmware: ${DISTRIB_ID} ${DISTRIB_RELEASE}"
log "Target: ${DISTRIB_TARGET}; arch: ${DISTRIB_ARCH}"
log "Package manager: ${PKG_MANAGER}"
log "Base URL: ${BASE_URL}"

# Reject incompatible APK formats before indexes, CA installation or theme changes.
if [ "$PKG_MANAGER" = apk ]; then
    case "$(apk --version)" in *apk-tools\ 3.*) ;; *) fail "Native apk-tools 3.x required for bundled Argon packages." ;; esac
fi
check_openwrt25_clock

case "$PKG_MANAGER" in
    apk|opkg)
        refresh_package_lists
        ;;
    *)
        fail "Neither apk nor opkg was found. This does not look like a supported OpenWrt-like system."
        ;;
esac

ensure_openwrt25_ca

case "$PKG_MANAGER" in
    apk)
        install_with_apk
        ;;
    opkg)
        install_with_opkg
        ;;
    *)
        fail "Neither apk nor opkg was found. This does not look like a supported OpenWrt-like system."
        ;;
esac

if [ "$DRY_RUN" = "0" ]; then
    activate_argon
    log "Done. Argon is installed and selected as LuCI theme. Reopen LuCI or refresh the page."
else
    log "Dry run finished. No changes were made."
fi
