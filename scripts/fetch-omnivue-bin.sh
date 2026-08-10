#!/usr/bin/env bash
# Resolves the omnivue binary that gets embedded into the .app bundle.
# Lookup order:
#   1. $OMNIVUE_BIN (explicit path)
#   2. A sibling omnivue checkout (../omnivue) — built from source
#   3. The latest omnivue GitHub release (darwin zip for this architecture)
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${OMNIVUE_BIN_OUT:-$REPO_ROOT/.build/omnivue-bin}"
OUT="$OUT_DIR/omnivue"
mkdir -p "$OUT_DIR"

if [[ -n "${OMNIVUE_BIN:-}" && -f "$OMNIVUE_BIN" ]]; then
  cp "$OMNIVUE_BIN" "$OUT"
  chmod +x "$OUT"
  echo "Using omnivue binary from \$OMNIVUE_BIN: $OMNIVUE_BIN" >&2
  exit 0
fi

SIBLING="${OMNIVUE_ROOT:-$REPO_ROOT/../omnivue}"
if [[ -f "$SIBLING/go.mod" ]]; then
  echo "Building omnivue from sibling checkout: $SIBLING" >&2
  (cd "$SIBLING" && go build -o "$OUT" .)
  chmod +x "$OUT"
  exit 0
fi

ARCH="$(uname -m)"
case "$ARCH" in
  arm64) ASSET="omnivue_darwin_arm64.zip" ;;
  x86_64) ASSET="omnivue_darwin_amd64.zip" ;;
  *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac

RELEASE="${OMNIVUE_RELEASE:-latest}"
if [[ "$RELEASE" == "latest" ]]; then
  URL="https://github.com/stevencrawford/omnivue/releases/latest/download/$ASSET"
else
  URL="https://github.com/stevencrawford/omnivue/releases/download/$RELEASE/$ASSET"
fi
echo "Downloading omnivue $RELEASE from GitHub releases: $ASSET" >&2
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
curl -fsSL "$URL" -o "$TMP_DIR/$ASSET"
(cd "$TMP_DIR" && unzip -q -o "$ASSET")
find "$TMP_DIR" -type f -name omnivue -exec cp {} "$OUT" \;
chmod +x "$OUT"
