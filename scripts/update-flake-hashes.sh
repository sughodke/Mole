#!/bin/bash
# Updates package-bin.json (used by package-bin.nix / the mole-bin flake
# package) with the version and asset hashes of a GitHub release.
# Usage: ./scripts/update-flake-hashes.sh [version]
# If no version is given, uses the latest release.

set -euo pipefail

REPO="tw93/Mole"
OUT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/package-bin.json"
ASSETS=(analyze-darwin-amd64 analyze-darwin-arm64 status-darwin-amd64 status-darwin-arm64)

for cmd in gh xxd base64; do
    if ! command -v "$cmd" > /dev/null 2>&1; then
        echo "Error: $cmd is required" >&2
        exit 1
    fi
done

if [[ -n "${1:-}" ]]; then
    VERSION="${1#V}"
else
    VERSION=$(gh api "repos/$REPO/releases/latest" --jq '.tag_name' | sed 's/^V//')
fi

echo "Updating package-bin.json for version $VERSION"

# Asset name -> digest, one "name sha256:hex" pair per line
DIGESTS=$(gh api "repos/$REPO/releases/tags/V${VERSION}" \
    --jq '.assets[] | "\(.name) \(.digest)"')

sri_for() {
    local name="$1" digest hex
    digest=$(awk -v n="$name" '$1 == n { print $2 }' <<< "$DIGESTS")
    hex="${digest#sha256:}"
    if [[ ! "$hex" =~ ^[0-9a-f]{64}$ ]]; then
        echo "Error: no sha256 digest for $name in V$VERSION" >&2
        exit 1
    fi
    printf 'sha256-%s' "$(printf '%s' "$hex" | xxd -r -p | base64)"
}

{
    printf '{\n  "version": "%s",\n  "hashes": {\n' "$VERSION"
    last=$((${#ASSETS[@]} - 1))
    for i in "${!ASSETS[@]}"; do
        sep=","
        [[ $i -eq $last ]] && sep=""
        printf '    "%s": "%s"%s\n' "${ASSETS[$i]}" "$(sri_for "${ASSETS[$i]}")" "$sep"
    done
    printf '  }\n}\n'
} > "$OUT.tmp"
mv "$OUT.tmp" "$OUT"

cat "$OUT"
