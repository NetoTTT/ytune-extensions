#!/usr/bin/env bash
# Fetch the latest uBlock Origin Lite (Chromium) release from uBOL-home,
# publish it as a release of this repo and update the "ubol" entry in index.json.
# Requires: gh (authenticated), curl, unzip, zip, sha256sum, python3.
# Usage: scripts/update-ubol.sh [--validated]
#   --validated  mark the new version as already validated (pending_validation=false)
set -euo pipefail

REPO="${REPO:-NetoTTT/ytune-extensions}"
UPSTREAM="uBlockOrigin/uBOL-home"
PY="${PYTHON:-python3}"
VALIDATED=0
[[ "${1:-}" == "--validated" ]] && VALIDATED=1

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
INDEX="$ROOT/index.json"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

VERSION="$(gh api "repos/$UPSTREAM/releases/latest" --jq .tag_name)"
ASSET_URL="$(gh api "repos/$UPSTREAM/releases/latest" \
  --jq '.assets[] | select(.name | test("chromium\\.zip$")) | .browser_download_url' | head -n1)"
[[ -n "$ASSET_URL" ]] || { echo "No Chromium asset in $UPSTREAM $VERSION" >&2; exit 1; }
echo "Latest uBOL: $VERSION ($ASSET_URL)"

TAG="ubol-$VERSION"
FILE="uBOLite_${VERSION}.chromium.zip"
curl -fsSL -o "$WORK/upstream.zip" "$ASSET_URL"

# Ensure manifest.json sits at the zip root.
if unzip -Z1 "$WORK/upstream.zip" | grep -qx 'manifest.json'; then
  cp "$WORK/upstream.zip" "$WORK/$FILE"
else
  mkdir "$WORK/x"; unzip -q "$WORK/upstream.zip" -d "$WORK/x"
  MDIR="$(dirname "$(find "$WORK/x" -name manifest.json -print | awk '{print length, $0}' | sort -n | head -n1 | cut -d' ' -f2-)")"
  [[ -f "$MDIR/manifest.json" ]] || { echo "manifest.json not found in asset" >&2; exit 1; }
  (cd "$MDIR" && zip -qrX "$WORK/$FILE" .)
fi
unzip -p "$WORK/$FILE" manifest.json > "$WORK/manifest.json"

SHA="$(sha256sum "$WORK/$FILE" | cut -d' ' -f1)"
SIZE="$(stat -c %s "$WORK/$FILE" 2>/dev/null || wc -c < "$WORK/$FILE" | tr -d ' ')"
URL="https://github.com/$REPO/releases/download/$TAG/$FILE"
echo "sha256=$SHA size=$SIZE"

# Create the release in this repo if it does not exist yet.
if gh release view "$TAG" -R "$REPO" >/dev/null 2>&1; then
  echo "Release $TAG already exists; verifying asset hash"
  gh release download "$TAG" -R "$REPO" -p "$FILE" -O "$WORK/existing.zip" --clobber
  EXISTING="$(sha256sum "$WORK/existing.zip" | cut -d' ' -f1)"
  if [[ "$EXISTING" != "$SHA" ]]; then
    SHA="$EXISTING"; SIZE="$(stat -c %s "$WORK/existing.zip" 2>/dev/null || wc -c < "$WORK/existing.zip" | tr -d ' ')"
    unzip -p "$WORK/existing.zip" manifest.json > "$WORK/manifest.json"
    echo "Using hash of the existing release asset: $SHA"
  fi
else
  gh release create "$TAG" "$WORK/$FILE" -R "$REPO" --title "uBlock Origin Lite $VERSION" \
    --notes "Unmodified uBlock Origin Lite Chromium build $VERSION, redistributed under GPL-3.0.
Upstream release: https://github.com/$UPSTREAM/releases/tag/$VERSION
Source: https://github.com/gorhill/uBlock/tree/master/platform/mv3
sha256: \`$SHA\`"
fi

"$PY" - "$INDEX" "$WORK/manifest.json" "$VERSION" "$URL" "$SHA" "$SIZE" "$VALIDATED" <<'PYEOF'
import json, sys, datetime
index_path, manifest_path, version, url, sha, size, validated = sys.argv[1:]
with open(index_path, encoding="utf-8") as f:
    index = json.load(f)
with open(manifest_path, encoding="utf-8-sig") as f:
    manifest = json.load(f)
entry = next((e for e in index["extensions"] if e["id"] == "ubol"), None)
if entry is None:
    sys.exit("index.json has no 'ubol' entry")
changed = entry.get("version") != version
entry["version"] = version
entry["package"] = {"url": url, "sha256": sha, "size": int(size)}
entry["permissions"] = manifest.get("permissions", [])
entry["host_permissions"] = manifest.get("host_permissions", [])
if validated == "1":
    entry["pending_validation"] = False
elif changed:
    entry["pending_validation"] = True
if changed or validated == "1":
    index["updated"] = datetime.date.today().isoformat()
with open(index_path, "w", encoding="utf-8", newline="\n") as f:
    json.dump(index, f, indent=2, ensure_ascii=False)
    f.write("\n")
print("version changed" if changed else "version unchanged")
PYEOF
echo "version=$VERSION" >> "${GITHUB_OUTPUT:-/dev/null}"
