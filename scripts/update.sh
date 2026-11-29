#!/bin/bash
# Moves this flake to an upstream tw93/Mole release: rewrites the mole-src
# tag in flake.nix, relocks it, and regenerates package-bin.json with the
# release's binary hashes (taken from GitHub's asset digests).
#
# Usage: scripts/update.sh [version]   (default: upstream's latest release)
# Prints "unchanged" and exits 0 when already on that version.
# Needs: nix, gh (authenticated, or GH_TOKEN set), xxd, base64.

set -euo pipefail

REPO="tw93/Mole"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
JSON="$ROOT/package-bin.json"
FLAKE="$ROOT/flake.nix"
ASSETS=(analyze-darwin-amd64 analyze-darwin-arm64 status-darwin-amd64 status-darwin-arm64)

for cmd in nix gh xxd base64; do
    command -v "$cmd" > /dev/null 2>&1 || {
        echo "Error: $cmd is required" >&2
        exit 1
    }
done

if [[ -n "${1:-}" ]]; then
    VERSION="${1#V}"
else
    VERSION=$(gh api "repos/$REPO/releases/latest" --jq '.tag_name')
    VERSION="${VERSION#V}"
fi
if [[ ! "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    echo "Error: unexpected version '$VERSION'" >&2
    exit 1
fi

CURRENT=$(sed -n 's/.*"version": "\([^"]*\)".*/\1/p' "$JSON" 2> /dev/null || true)
if [[ "$CURRENT" == "$VERSION" ]] && grep -q "github:$REPO/V$VERSION\"" "$FLAKE"; then
    echo "unchanged ($VERSION)"
    exit 0
fi
echo "Updating ${CURRENT:-none} -> $VERSION"

DIGESTS=$(gh api "repos/$REPO/releases/tags/V$VERSION" --jq '.assets[] | "\(.name) \(.digest)"')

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
} > "$JSON.tmp"
mv "$JSON.tmp" "$JSON"

# Rewrite the single mole-src URL line (portable across BSD and GNU sed)
sed "s|github:$REPO/V[^\"]*\"|github:$REPO/V$VERSION\"|" "$FLAKE" > "$FLAKE.tmp"
mv "$FLAKE.tmp" "$FLAKE"
grep -q "github:$REPO/V$VERSION\"" "$FLAKE" || {
    echo "Error: failed to rewrite mole-src in flake.nix" >&2
    exit 1
}

nix flake update mole-src --flake "$ROOT"
echo "updated ($VERSION)"
