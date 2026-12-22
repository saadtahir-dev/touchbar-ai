#!/bin/bash
# Builds and publishes a GitHub release on this Mac, from a clean copy of a pushed tag.
#
#   scripts/release.sh v0.4.1            test, build, package, publish
#   scripts/release.sh v0.4.1 --dry-run  everything except publishing
#
# Each release, before running it:
#   1. Rewrite docs/RELEASE_NOTES.md for the new version (it becomes the release text).
#   2. Set CFBundleShortVersionString in app/Info.plist to the version.
#   3. Commit, then: git tag vX.Y.Z && git push origin vX.Y.Z
#
# Needs: Xcode command line tools, node, gh (signed in).
set -euo pipefail
TAG="${1:-}"
DRY="${2:-}"
[[ "$TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Usage: $0 vX.Y.Z [--dry-run]" >&2; exit 2; }
[ -z "$DRY" ] || [ "$DRY" = "--dry-run" ] || { echo "Unknown option '$DRY'" >&2; exit 2; }
cd "$(dirname "$0")/.."

git rev-parse -q --verify "refs/tags/$TAG" >/dev/null || { echo "No local tag $TAG" >&2; exit 1; }
LOCAL="$(git rev-parse "$TAG^{commit}")"
# An annotated tag lists its commit as TAG^{}; a light tag lists it as TAG.
git ls-remote origin "refs/tags/$TAG^{}" "refs/tags/$TAG" | cut -f1 | grep -qx "$LOCAL" \
  || { echo "Tag $TAG is not pushed to origin, or points elsewhere there" >&2; exit 1; }

PLIST_VERSION="$(git show "$TAG:app/Info.plist" | plutil -extract CFBundleShortVersionString raw -)"
[ "v$PLIST_VERSION" = "$TAG" ] || { echo "Info.plist says $PLIST_VERSION, tag is $TAG" >&2; exit 1; }

PREV="$(git describe --tags --abbrev=0 "$TAG^" 2>/dev/null || true)"
if [ -n "$PREV" ] && git diff --quiet "$PREV" "$TAG" -- docs/RELEASE_NOTES.md; then
  echo "docs/RELEASE_NOTES.md is unchanged since $PREV" >&2; exit 1
fi

# Pin the repo: with an upstream remote, gh would otherwise pick the original project.
REPO="$(git remote get-url origin | sed -E 's#^(https://github.com/|git@github.com:)##; s#\.git$##')"

if [ -z "$DRY" ]; then
  gh auth status >/dev/null 2>&1 || { echo "gh is not signed in (run: gh auth login)" >&2; exit 1; }
  ! gh release view "$TAG" -R "$REPO" >/dev/null 2>&1 || { echo "Release $TAG already exists" >&2; exit 1; }
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SRC="$WORK/src"
mkdir -p "$SRC"
git archive "$TAG" | tar -x -C "$SRC"

(cd "$SRC" && node --test test/*.test.mjs)
(cd "$SRC" && TBL_ARCH=universal ./scripts/build-app.sh)
ARCHS="$(lipo -archs "$SRC/build/TouchBarLayers.app/Contents/MacOS/TouchBarLayers")"
[[ "$ARCHS" == *arm64* && "$ARCHS" == *x86_64* ]] || { echo "Not universal: $ARCHS" >&2; exit 1; }

PKG="$WORK/pkg/touchbar-layers"
mkdir -p "$PKG/prebuilt"
git archive "$TAG" | tar -x -C "$PKG"
ditto "$SRC/build/TouchBarLayers.app" "$PKG/prebuilt/TouchBarLayers.app"
OUT="$WORK/out"
mkdir -p "$OUT"
(cd "$OUT" && ditto -c -k --keepParent "$PKG" touchbar-layers.zip \
  && shasum -a 256 touchbar-layers.zip | tee touchbar-layers.zip.sha256)

if [ -n "$DRY" ]; then
  mkdir -p build/release
  cp "$OUT"/touchbar-layers.zip* build/release/
  echo "Dry run: not published. Package is in build/release/"
  exit 0
fi

gh release create "$TAG" -R "$REPO" "$OUT/touchbar-layers.zip" "$OUT/touchbar-layers.zip.sha256" \
  --title "TouchBar AI Limits $TAG" --notes-file "$SRC/docs/RELEASE_NOTES.md" --verify-tag
gh release view "$TAG" -R "$REPO" --json url -q .url
