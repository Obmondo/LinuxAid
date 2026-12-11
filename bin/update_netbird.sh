#!/bin/bash
#
# Bump every NetBird client version reference in LinuxAid to the latest upstream
# release, including the per-architecture sha256 checksums in Hiera.
#
# Usage: bin/update_netbird.sh
#
# Env:
#   LINUXAID_ROOT  repo root (default: parent directory of this script)
#   KEEP_VERSIONS  number of versions kept in each checksums map (default: 4)

set -euo pipefail

ROOT="${LINUXAID_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
KEEP_VERSIONS="${KEEP_VERSIONS:-4}"
REPO_URL="https://github.com/netbirdio/netbird"

COMMON_DATA="${ROOT}/modules/enableit/common/data"
COMMON_YAML="${COMMON_DATA}/common.yaml"

# netbird release tarball arch => hiera file holding its checksums.
# armv7l nodes use the armv6 tarball (see profile::network::netbird).
declare -A ARCH_FILES=(
    [amd64]="${COMMON_YAML}"
    [arm64]="${COMMON_DATA}/architectures/aarch64.yaml"
    [armv6]="${COMMON_DATA}/architectures/armv7l.yaml"
)

# Files carrying an example 'version = "X.Y.Z"' in Puppet Strings docs
EXAMPLE_FILES=(
    "${ROOT}/modules/enableit/common/manifests/network/netbird.pp"
    "${ROOT}/modules/enableit/profile/manifests/network/netbird.pp"
    "${ROOT}/modules/enableit/common/REFERENCE.md"
    "${ROOT}/modules/enableit/profile/REFERENCE.md"
)
INSTALL_DOC="${ROOT}/docs/guides/netbird-install.md"

die() {
    echo >&2 "ERROR: $*"
    exit 1
}

for cmd in curl awk sed grep; do
    command -v "${cmd}" >/dev/null || die "'${cmd}' is required but not installed"
done

for f in "${ARCH_FILES[@]}" "${EXAMPLE_FILES[@]}" "${INSTALL_DOC}"; do
    [[ -f "${f}" ]] || die "expected file not found: ${f} (set LINUXAID_ROOT?)"
done

# --- Resolve the latest release from the /releases/latest redirect (no API, no token)
location=$(curl -fsSI "${REPO_URL}/releases/latest" | tr -d '\r' | grep -i '^location:' | tail -n1) ||
    die "could not query ${REPO_URL}/releases/latest"
VERSION="${location##*/}"
VERSION="${VERSION#v}"
[[ "${VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
    die "could not parse latest netbird version from redirect: '${location}'"

CURRENT=$(sed -n 's/^common::network::netbird::version:[[:space:]]*//p' "${COMMON_YAML}")
echo "NetBird: current ${CURRENT:-unknown}, latest ${VERSION}"

# --- Fetch and validate all checksums before touching any file
checksums_url="${REPO_URL}/releases/download/v${VERSION}/netbird_${VERSION}_checksums.txt"
checksums=$(curl -fsSL "${checksums_url}") || die "could not download ${checksums_url}"

declare -A SHAS
for arch in "${!ARCH_FILES[@]}"; do
    tarball="netbird_${VERSION}_linux_${arch}.tar.gz"
    sha=$(awk -v f="${tarball}" '$2 == f { print $1 }' <<<"${checksums}")
    [[ "${sha}" =~ ^[0-9a-f]{64}$ ]] || die "no valid sha256 for ${tarball} in ${checksums_url}"
    SHAS[${arch}]="${sha}"
done

# --- Update a hiera checksums map: new version on top, keep at most KEEP_VERSIONS entries
update_checksums() {
    local file="$1" sha="$2" tmp
    grep -q '^common::network::netbird::checksums:' "${file}" ||
        die "no common::network::netbird::checksums key in ${file}"
    tmp=$(mktemp)
    awk -v ver="${VERSION}" -v sha="${sha}" -v keep="${KEEP_VERSIONS}" '
        /^common::network::netbird::checksums:/ {
            print; print "  " ver ": " sha
            inmap = 1; n = 1; next
        }
        inmap && /^  [^ ]+:/ {
            v = $1; sub(/:$/, "", v)
            if (v == ver) next
            if (n < keep) { print; n++ }
            next
        }
        { inmap = 0; print }
    ' "${file}" >"${tmp}"
    cat "${tmp}" >"${file}"
    rm -f "${tmp}"
}

for arch in "${!ARCH_FILES[@]}"; do
    update_checksums "${ARCH_FILES[${arch}]}" "${SHAS[${arch}]}"
done

sed -i -E "s/^(common::network::netbird::version:[[:space:]]*).*/\1${VERSION}/" "${COMMON_YAML}"

# --- Docs and code comments
for f in "${EXAMPLE_FILES[@]}"; do
    sed -i -E "s/(version = \")[0-9]+\.[0-9]+\.[0-9]+(\")/\1${VERSION}\2/" "${f}"
done

# Install guide: version line plus the example checksums map (amd64, top 2 entries)
sed -i -E "s/^([[:space:]]*common::network::netbird::version:[[:space:]]*).*/\1${VERSION}/" "${INSTALL_DOC}"
mapfile -t example_entries < <(
    awk '/^common::network::netbird::checksums:/ { m = 1; next }
         m && /^  [^ ]+:/ { print; if (++n == 2) exit; next }
         m { exit }' "${COMMON_YAML}"
)
tmp=$(mktemp)
awk -v e1="${example_entries[0]:-}" -v e2="${example_entries[1]:-}" '
    /^[[:space:]]*common::network::netbird::checksums:/ {
        print
        match($0, /^[[:space:]]*/); indent = substr($0, 1, RLENGTH)
        if (e1 != "") print indent e1
        if (e2 != "") print indent e2
        inmap = 1; next
    }
    inmap && /^[[:space:]]+[0-9]+\.[0-9]+\.[0-9]+:/ { next }
    { inmap = 0; print }
' "${INSTALL_DOC}" >"${tmp}"
cat "${tmp}" >"${INSTALL_DOC}"
rm -f "${tmp}"

echo "Updated NetBird references to ${VERSION}:"
git -C "${ROOT}" diff --stat -- "${ARCH_FILES[@]}" "${EXAMPLE_FILES[@]}" "${INSTALL_DOC}" || true
