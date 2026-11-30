#!/usr/bin/env bash
#-------------------------------------------------------------------------------------------------------------
# Copyright (c) 2026 Dmitriy Zharikhin
# Licensed under the MIT License.
#
# Installs the OpenCode CLI (https://opencode.ai) from the official GitHub release assets.
#
# Design notes:
#   - "latest" is resolved through the official update endpoint
#     (https://opencode.ai/update/api/latest/cli/npm), which returns the newest v2 release.
#     GitHub's own "latest" release still points at the v1 line, so it is deliberately not used.
#   - The download is verified against the release's SHA256SUMS; an asset that is not listed, or a
#     mismatching checksum, is a hard error. A failed SHA256SUMS download is a hard error too — an
#     unverified binary is never installed.
#   - The v2 line ships one asset per target: linux/darwin x x64/arm64, with "-baseline" (CPU without
#     AVX2) and "-musl" (Alpine/musl libc) suffixes. The target is auto-detected the same way the
#     official installer detects it.
#   - The release archives carry a single "opencode" binary at their root (a "bin/opencode" layout is
#     accepted as a fallback). No Node.js or npm is involved.
#-------------------------------------------------------------------------------------------------------------
set -euo pipefail

REPO_OWNER="anomalyco"
REPO_NAME="opencode"
OPENCODE_VERSION="${VERSION:-"latest"}"
UPDATE_ENDPOINT="https://opencode.ai/update/api/latest/cli/npm"

if [ "$(id -u)" -ne 0 ]; then
    echo -e 'Script must be run as root. Use sudo, su, or add "USER root" to your Dockerfile before running this script.'
    exit 1
fi

# Clean up apt lists
rm -rf /var/lib/apt/lists/*

# Checks if packages are installed and installs them if not (Debian/Ubuntu)
check_packages() {
    if ! dpkg -s "$@" >/dev/null 2>&1; then
        if [ "$(find /var/lib/apt/lists/* | wc -l)" = "0" ]; then
            echo "Running apt-get update..."
            apt-get update -y
        fi
        apt-get -y install --no-install-recommends "$@"
    fi
}

# Make sure the required tools are present. Debian/Ubuntu and Alpine install them;
# any other base image must ship curl and tar (plus unzip on macOS).
if command -v apt-get >/dev/null 2>&1; then
    check_packages curl ca-certificates tar
elif command -v apk >/dev/null 2>&1; then
    apk add --no-cache curl tar
else
    for tool in curl tar; do
        command -v "$tool" >/dev/null 2>&1 || { echo "ERROR: '$tool' is required but not installed."; exit 1; }
    done
fi

# Determine the OS and architecture
raw_os="$(uname -s)"
os="$(echo "$raw_os" | tr '[:upper:]' '[:lower:]')"
case "$raw_os" in
    Darwin*) os="darwin" ;;
    Linux*) os="linux" ;;
esac

arch="$(uname -m)"
if [ "$arch" = "aarch64" ] || [ "$arch" = "arm64" ]; then
    arch="arm64"
fi
if [ "$arch" = "x86_64" ]; then
    arch="x64"
fi

# Apple Silicon under Rosetta reports x86_64
if [ "$os" = "darwin" ] && [ "$arch" = "x64" ]; then
    rosetta_flag="$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)"
    if [ "$rosetta_flag" = "1" ]; then
        arch="arm64"
    fi
fi

case "$os-$arch" in
    linux-x64 | linux-arm64 | darwin-x64 | darwin-arm64) ;;
    *)
        echo "ERROR: Unsupported OS/architecture: $os/$arch"
        echo "Supported: linux/x64, linux/arm64, darwin/x64, darwin/arm64"
        exit 1
        ;;
esac

# musl (Alpine) assets exist for linux only
is_musl=false
if [ "$os" = "linux" ]; then
    if [ -f /etc/alpine-release ]; then
        is_musl=true
    elif command -v ldd >/dev/null 2>&1 && ldd --version 2>&1 | grep -qi musl; then
        is_musl=true
    fi
fi

# x64 CPUs without AVX2 need the "-baseline" assets
needs_baseline=false
if [ "$arch" = "x64" ]; then
    if [ "$os" = "linux" ] && ! grep -qwi avx2 /proc/cpuinfo 2>/dev/null; then
        needs_baseline=true
    fi
    if [ "$os" = "darwin" ]; then
        avx2="$(sysctl -n hw.optional.avx2_0 2>/dev/null || echo 0)"
        if [ "$avx2" != "1" ]; then
            needs_baseline=true
        fi
    fi
fi

target="$os-$arch"
if [ "$needs_baseline" = "true" ]; then
    target="$target-baseline"
fi
if [ "$is_musl" = "true" ]; then
    target="$target-musl"
fi

if [ "$os" = "darwin" ]; then
    command -v unzip >/dev/null 2>&1 || { echo "ERROR: 'unzip' is required to install on macOS."; exit 1; }
    extension="zip"
else
    extension="tar.gz"
fi

# The CLI links against the C++ runtime. The common glibc base images ship libstdc++6
# already, but bare Alpine (musl) images do not, so the runtime is installed explicitly
# whenever a package manager can provide it.
if [ "$os" = "linux" ]; then
    if command -v apt-get >/dev/null 2>&1; then
        check_packages libstdc++6
    elif command -v apk >/dev/null 2>&1; then
        apk add --no-cache libstdc++ libgcc
    fi
fi

# Resolve the requested version
if [ "$OPENCODE_VERSION" = "latest" ]; then
    echo "Resolving the latest OpenCode release via ${UPDATE_ENDPOINT}..."
    if ! metadata="$(curl -fsSL --max-time 20 "$UPDATE_ENDPOINT")"; then
        echo "ERROR: Failed to fetch the latest version from ${UPDATE_ENDPOINT}."
        echo "Fix: pin the version option (e.g. \"version\": \"2.4.2\") and retry."
        exit 1
    fi
    OPENCODE_VERSION="$(printf '%s' "$metadata" | sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
    if [ -z "$OPENCODE_VERSION" ]; then
        echo "ERROR: Could not parse the latest version from the ${UPDATE_ENDPOINT} response."
        exit 1
    fi
else
    OPENCODE_VERSION="${OPENCODE_VERSION#v}"
fi
echo "Installing OpenCode version: $OPENCODE_VERSION"

asset="opencode-${target}.${extension}"
base_url="https://github.com/${REPO_OWNER}/${REPO_NAME}/releases/download/v${OPENCODE_VERSION}"

# Create temporary directory and clean it up on exit
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "Downloading ${base_url}/${asset}..."
download_ok=false
for attempt in 1 2 3; do
    rm -f "${TMP_DIR}/${asset}"
    if curl -fL --retry 3 --retry-delay 2 -o "${TMP_DIR}/${asset}" "${base_url}/${asset}"; then
        echo "Download successful on attempt ${attempt}"
        download_ok=true
        break
    fi
    echo "Download attempt ${attempt} failed"
    if [ "$attempt" -eq 3 ]; then
        break
    fi
    sleep 2
done
if [ "$download_ok" != "true" ] || [ ! -s "${TMP_DIR}/${asset}" ]; then
    echo "ERROR: Failed to download ${asset} for version ${OPENCODE_VERSION}."
    echo "Check the available assets: https://github.com/${REPO_OWNER}/${REPO_NAME}/releases/tag/v${OPENCODE_VERSION}"
    exit 1
fi

# Verify the download against the release checksums
echo "Verifying SHA-256 checksum..."
if ! curl -fsSL --retry 3 --retry-delay 2 -o "${TMP_DIR}/SHA256SUMS" "${base_url}/SHA256SUMS"; then
    echo "ERROR: Failed to download SHA256SUMS for version ${OPENCODE_VERSION}."
    echo "Refusing to install an unverified binary."
    exit 1
fi
expected="$(awk -v asset="$asset" '$2 == asset { print $1 }' "${TMP_DIR}/SHA256SUMS")"
if [ -z "$expected" ]; then
    echo "ERROR: ${asset} is not listed in the release SHA256SUMS."
    exit 1
fi
if command -v sha256sum >/dev/null 2>&1; then
    actual="$(sha256sum "${TMP_DIR}/${asset}" | awk '{ print $1 }')"
else
    actual="$(shasum -a 256 "${TMP_DIR}/${asset}" | awk '{ print $1 }')"
fi
if [ "$expected" != "$actual" ]; then
    echo "ERROR: SHA-256 mismatch for ${asset}"
    echo "  expected: ${expected}"
    echo "  actual:   ${actual}"
    exit 1
fi
echo "Checksum OK: ${actual}"

echo "Extracting OpenCode..."
if [ "$extension" = "tar.gz" ]; then
    tar -xzf "${TMP_DIR}/${asset}" -C "${TMP_DIR}"
else
    unzip -oq "${TMP_DIR}/${asset}" -d "${TMP_DIR}"
fi

binary=""
for candidate in opencode bin/opencode; do
    if [ -f "${TMP_DIR}/${candidate}" ]; then
        binary="${TMP_DIR}/${candidate}"
        break
    fi
done
if [ -z "$binary" ]; then
    echo "ERROR: Could not find the opencode binary in the archive. Archive contents:"
    ls -la "${TMP_DIR}"
    exit 1
fi

echo "Installing opencode to /usr/local/bin/opencode..."
mkdir -p /usr/local/bin
install -m 0755 "$binary" /usr/local/bin/opencode

# Clean up
rm -rf /var/lib/apt/lists/*

echo "Verifying installation..."
if ! command -v opencode >/dev/null 2>&1; then
    echo "ERROR: opencode was not installed to a PATH location."
    exit 1
fi
opencode --version
echo "OpenCode ${OPENCODE_VERSION} (${target}) installed successfully!"
