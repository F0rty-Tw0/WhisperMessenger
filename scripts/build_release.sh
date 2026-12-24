#!/usr/bin/env bash
# build_release.sh --delete-sources — turn a checkout into what the packager ships:
# minify the Lua files, test them, join them into WhisperMessenger.lua, delete the originals.
# It rewrites and deletes source files, so run it in CI or in a throwaway clone only.
# Needs lua5.1, python and git.

set -euo pipefail

if [ "$#" -ne 1 ] || [ "$1" != "--delete-sources" ]; then
  echo "Error: this rewrites and deletes the source files. In a throwaway clone, run: bash scripts/build_release.sh --delete-sources" >&2
  exit 1
fi

cd "$(dirname "${BASH_SOURCE[0]}")/.."

changes="$(git status --porcelain --untracked-files=normal)"
if [ -n "${changes}" ]; then
  printf 'Error: these uncommitted changes would be lost. Use a throwaway clone.\n%s\n' "${changes}" >&2
  exit 1
fi

LUASRCDIET_REV=e9ceefdd1b3a03bc6c444e8fbb41c506adbbf25f
LOAD_TEST=tests/integration/test_toc_load_order.lua
WORK_DIR="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/build-release.XXXXXX")"
trap 'rm -rf "${WORK_DIR}"' EXIT

echo "== Minify the Lua files"
MINIFIER_DIR="${WORK_DIR}/luasrcdiet"
git clone --quiet https://github.com/jirutka/luasrcdiet.git "${MINIFIER_DIR}"
git -C "${MINIFIER_DIR}" checkout --quiet --detach "${LUASRCDIET_REV}"
# Lists go through files and variables: bash ignores a failure inside <(...).
find Bootstrap.lua Core Locale Model Persistence Transport UI Util \
  -type f -name '*.lua' -print0 >"${WORK_DIR}/sources"
while IFS= read -r -d '' file; do
  LUA_PATH="${MINIFIER_DIR}/?.lua;${MINIFIER_DIR}/?/init.lua;;" \
    lua5.1 "${MINIFIER_DIR}/bin/luasrcdiet" \
    --basic \
    --noopt-emptylines \
    --opt-locals \
    --quiet \
    "${file}" \
    -o "${file}.min"
  mv "${file}.min" "${file}"
done <"${WORK_DIR}/sources"

echo "== Run every Lua test on the minified files"
find tests -type f -name 'test_*.lua' -print0 | sort -z >"${WORK_DIR}/tests"
while IFS= read -r -d '' test_file; do
  lua5.1 tests/run.lua "${test_file}"
done <"${WORK_DIR}/tests"

echo "== Join the files"
python scripts/bundle.py write

echo "== Compare the joined modules with the committed TOC"
# grep fails when the TOC lists no Lua file, so two empty lists can't pass as equal.
expected="$(git show HEAD:WhisperMessenger.toc | sed 's/[[:space:]]*$//' | grep -E '^[^#].*\.lua$')"
joined="$(sed -n 's/^-- file: //p' WhisperMessenger.lua)"
diff <(printf '%s\n' "${expected}") <(printf '%s\n' "${joined}")

echo "== Load the joined file"
lua5.1 tests/run.lua "${LOAD_TEST}"

echo "== Delete the source files"
python scripts/bundle.py delete-sources

echo "== Add the joined file to git, or the packager leaves it out"
git add WhisperMessenger.lua
