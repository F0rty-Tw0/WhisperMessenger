#!/usr/bin/env bash
#
# Usage: bash scripts/release.sh <version>
# Example: bash scripts/release.sh 1.0.0
##
## Accepts 1.0.0 or v1.0.0 and always normalizes to v-prefixed
## tags and file versions.
##
## Write player notes under '## [Unreleased]' in CHANGELOG.md as you go.
## This script moves them into a dated '## [x.y.z]' section (archiving the
## finished series when a new minor/major opens), bakes them into
## Core/PatchNotes.lua for the in-game What's New dialog, dates and retires
## the "New" labels in Core/NewFeatures.lua, bumps the TOC and Constants.lua
## versions, commits, and tags. It refuses to run when [Unreleased] is empty,
## unless the top section already is this version.

set -euo pipefail

INPUT_VERSION="${1:-}"

if [[ -z "$INPUT_VERSION" ]]; then
  echo "Usage: bash scripts/release.sh <version>"
  echo "Example: bash scripts/release.sh 1.0.0"
  exit 1
fi

if ! [[ "$INPUT_VERSION" =~ ^v?[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Error: Version must be semver (e.g. 1.0.0 or v1.0.0)"
  exit 1
fi

NORMALIZED_VERSION="${INPUT_VERSION#v}"
TAG_VERSION="v${NORMALIZED_VERSION}"

# Ensure working tree is clean
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Error: Working tree is not clean. Commit or stash changes first."
  exit 1
fi

# Ensure tag doesn't already exist
if git show-ref --verify --quiet "refs/tags/${TAG_VERSION}"; then
  echo "Error: Tag '${TAG_VERSION}' already exists."
  exit 1
fi

# Stop on an unreadable "New" label list before any file is edited.
python scripts/new_features.py --check

echo "Releasing WhisperMessenger ${TAG_VERSION}..."

# Fetch live TOC interface numbers from Blizzard's patch CDN, one per flavor
# product. Refuses to release if any required product is unreachable so we
# never ship a stale interface after a WoW patch. TBC is live again as the
# Anniversary realms, under `wow_anniversary` (not the old `wow_tbc`). Wrath
# and Cata Classic are EOL, so those lines are left at whatever the TOC has.
fetch_toc() {
  local product="$1"
  python -c "
import re, sys, urllib.request
try:
    with urllib.request.urlopen('https://us.version.battle.net/v2/products/${product}/versions', timeout=15) as r:
        text = r.read().decode('utf-8', errors='replace')
except Exception as e:
    sys.stderr.write('fetch failed for ${product}: ' + str(e) + '\n')
    sys.exit(1)
for line in text.splitlines():
    if line.startswith('us|'):
        m = re.search(r'\b(\d+)\.(\d+)\.(\d+)\.\d+\b', line)
        if m:
            a, b, c = m.groups()
            print(f'{int(a)}{int(b):02d}{int(c):02d}')
            break
"
}

cdn_die() {
  echo "Error: could not reach https://us.version.battle.net/ for product '$1'."
  echo "       Fix network and retry, or release via GitHub Actions."
  exit 1
}

echo "Fetching live TOC interface numbers from Blizzard CDN..."
TOC_RETAIL=$(fetch_toc wow) || cdn_die wow
TOC_VANILLA=$(fetch_toc wow_classic_era) || cdn_die wow_classic_era
TOC_TBC=$(fetch_toc wow_anniversary) || cdn_die wow_anniversary
TOC_MISTS=$(fetch_toc wow_classic) || cdn_die wow_classic
# WoW: Forever is live under 'wowf'. Never read 'wow_classic_beta' here: it runs
# ahead of the live game, and a number above the player's client marks the addon
# incompatible. Soft-fail: if the fetch fails, warn and keep the TOC's number.
TOC_FOREVER=$(fetch_toc wowf) || true

if [[ -z "$TOC_RETAIL" || -z "$TOC_VANILLA" || -z "$TOC_TBC" || -z "$TOC_MISTS" ]]; then
  echo "Error: could not parse one or more TOC numbers from Blizzard response."
  echo "       retail='${TOC_RETAIL}' vanilla='${TOC_VANILLA}' tbc='${TOC_TBC}' mists='${TOC_MISTS}'"
  exit 1
fi

echo "  retail (Mainline): ${TOC_RETAIL}"
echo "  vanilla:           ${TOC_VANILLA}"
echo "  tbc (anniversary): ${TOC_TBC}"
echo "  mists:            ${TOC_MISTS}"
if [[ -n "$TOC_FOREVER" ]]; then
  echo "  forever:           ${TOC_FOREVER}"
else
  echo "  forever:           skipped (CDN fetch failed, keeping current TOC value)"
fi
echo "  Wrath and Cata: skipped (Classic seasons EOL, no live CDN)"

# Move [Unreleased] notes into this release's section. Runs before any other
# file edit so a missing-notes error leaves the tree untouched.
python scripts/promote_changelog.py --version "${TAG_VERSION}"

# The Forever client ignores the Interface-Forever line and reads only the
# base line, so Forever's number rides there too (comma list). A failed
# Forever fetch keeps the number already in the TOC.
FOREVER_FOR_BASE="${TOC_FOREVER:-$(grep '^## Interface-Forever:' WhisperMessenger.toc | grep -o '[0-9][0-9]*' | head -1)}"
sed -i "s/^## Interface: .*/## Interface: ${TOC_RETAIL}${FOREVER_FOR_BASE:+, ${FOREVER_FOR_BASE}}/" WhisperMessenger.toc
sed -i "s/^## Interface-Mainline: .*/## Interface-Mainline: ${TOC_RETAIL}/" WhisperMessenger.toc
sed -i "s/^## Interface-Vanilla: .*/## Interface-Vanilla: ${TOC_VANILLA}/" WhisperMessenger.toc
sed -i "s/^## Interface-Classic: .*/## Interface-Classic: ${TOC_VANILLA}/" WhisperMessenger.toc
sed -i "s/^## Interface-TBC: .*/## Interface-TBC: ${TOC_TBC}/" WhisperMessenger.toc
sed -i "s/^## Interface-BCC: .*/## Interface-BCC: ${TOC_TBC}/" WhisperMessenger.toc
sed -i "s/^## Interface-Mists: .*/## Interface-Mists: ${TOC_MISTS}/" WhisperMessenger.toc
sed -i "s/^## Interface-MoP: .*/## Interface-MoP: ${TOC_MISTS}/" WhisperMessenger.toc
if [[ -n "$TOC_FOREVER" ]]; then
  sed -i "s/^## Interface-Forever: .*/## Interface-Forever: ${TOC_FOREVER}/" WhisperMessenger.toc
fi

# Update version in TOC
sed -i "s/^## Version: .*/## Version: ${TAG_VERSION}/" WhisperMessenger.toc

# Update version in Constants.lua
sed -i "s/VERSION = \"[^\"]*\"/VERSION = \"${TAG_VERSION}\"/" Core/Constants.lua

# Bake the latest CHANGELOG.md section into the shipped patch notes.
python scripts/gen_patch_notes.py --version "${TAG_VERSION}"

# Date the new settings' "New" labels and retire the old ones.
python scripts/new_features.py

# Commit version + interface bump
git add WhisperMessenger.toc Core/Constants.lua Core/PatchNotes.lua Core/NewFeatures.lua tests/helpers/unlabeled_settings.lua CHANGELOG.md archive/changelog
if git diff --cached --quiet; then
  echo "No TOC or version changes to commit (already up to date)."
else
  git commit -m "release: ${TAG_VERSION}"
fi

# Create annotated tag
git tag -a "${TAG_VERSION}" -m "Release ${TAG_VERSION}"

echo ""
echo "Version bumped and tag created."
echo ""
echo "To publish, push the tag:"
echo "  git push origin master ${TAG_VERSION}"
echo ""
echo "This will trigger the CI pipeline which:"
echo "  1. Runs lint checks"
echo "  2. Packages the addon"
echo "  3. Uploads to CurseForge"
echo "  4. Creates a GitHub Release"
