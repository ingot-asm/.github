#!/bin/sh
# ci/overlay.sh <framework dir> <deps dir> <package dir>
#
# The downstream check. Until starter and docs install packages with the client
# (P1-4) they build against the framework repository's folders (FRAMEWORK=…),
# which stopped being the source at the split. This replaces each folder with
# that package's main (from deps.sh) — and the package under test with the
# change — so the framework's integration tests, starter and docs run against
# exactly what the packages hold now.
set -eu
FW=$(cd "${1:?usage: overlay.sh <framework dir> <deps dir> <package dir>}" && pwd -P)
DEPS=$(cd "${2:?}" && pwd -P); PKG=$(cd "${3:?}" && pwd -P)
self=$(sed -n 's/^name *= *"\(.*\)".*/\1/p' "$PKG/ingot.toml")
for t in "$FW"/*/ingot.toml; do
    folder=$(dirname "$t")
    name=$(sed -n 's/^name *= *"\(.*\)".*/\1/p' "$t")
    if [ "$name" = "$self" ]; then src=$PKG; else src=$DEPS/${name#ingot/}; fi
    [ -d "$src/.git" ] || { echo "overlay.sh: no checkout of $name at $src" >&2; exit 1; }
    rm -rf "$folder"; mkdir "$folder"
    git -C "$src" archive HEAD | tar -x -C "$folder"   # tracked files only: no vendor/, no CI [paths]
    rm -rf "$folder/LICENSE" "$folder/.gitignore" "$folder/.github" "$folder/prefix-exceptions.txt"   # repository files: the framework keeps its own (tools/prefix-exceptions.txt)
    printf '  %-28s ← %s %s\n' "${folder#$FW/}/" "$name" "$(git -C "$src" log -1 --format=%h)"
done
