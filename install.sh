#!/bin/sh
# OpenWrt Argon universal installer
# Supports OPKG based OpenWrt/ImmortalWrt/X-Wrt and APK based OpenWrt snapshots/25.x+.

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

OPKG_THEME="luci-theme-argon_3.2.0_all.ipk"
OPKG_CONFIG="luci-app-argon-config_3.2.0_all.ipk"
APK_THEME="luci-theme-argon-3.2.0-r1.apk"
APK_CONFIG="luci-app-argon-config-3.2.0-r1.apk"

SHA_OPKG_THEME="82f58fb90815ae94cb1131fb4066f923a5dbfdefb538a5f0d035dbc66bc3e992"
SHA_OPKG_CONFIG="ba9cb63ee3875ef8db96697232f71998941499e5111984002efdab51bc69617d"
SHA_APK_THEME="1cb04a7f3a6dcf292fe76d3771c911d01013fa4da23ddb550314feb927a86c2e"
SHA_APK_CONFIG="ba71654903fb7a7536dbc0a78ffdda87103e3ab13e4df76484602fd9fbc9dd3d"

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
  --force-online     allow extra online dependency recovery if local install fails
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
    if command -v apk >/dev/null 2>&1; then
        echo "apk"
    elif command -v opkg >/dev/null 2>&1; then
        echo "opkg"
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

install_with_opkg() {
    theme="$TMP_DIR/$OPKG_THEME"
    config="$TMP_DIR/$OPKG_CONFIG"
    mkdir -p "$TMP_DIR"
    local_or_download "packages/opkg/$OPKG_THEME" "$theme" "$SHA_OPKG_THEME"
    if config_installed; then
        local_or_download "packages/opkg/$OPKG_CONFIG" "$config" "$SHA_OPKG_CONFIG"
        if [ "$DRY_RUN" = 1 ]; then
            log "DRY-RUN: opkg install $config (migration first)"
        else
            opkg install "$config" || fail "Argon config migration failed; theme not installed."
        fi
    fi
    if [ "$DRY_RUN" = 1 ]; then log "DRY-RUN: opkg install $theme"; return 0; fi
    if opkg install "$theme"; then return 0; fi
    if [ "$FORCE_ONLINE" = 1 ]; then
        opkg update
        opkg install curl jsonfilter luci-lua-runtime luci-compat
        opkg install "$theme"
    else
        fail "opkg install failed. Check dependencies; --force-online can retry native feeds."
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
