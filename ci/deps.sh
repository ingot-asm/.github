#!/bin/sh
# ci/deps.sh <package dir> <deps dir> [--paths]
#
# Clones every other first-party package (packages.txt) at its main into
# <deps dir>/<name>. With --paths, appends a [paths] table to the package's
# ingot.toml so `ingot install` uses those checkouts: the change is tested
# against everyone's main, the way the next release will meet them. Without
# it, `ingot install` resolves released versions (tags), as a user would.
# INGOT_ORG_URL overrides where the repositories are (default github.com/ingot-asm).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd -P)
PKG=$(cd "${1:?usage: deps.sh <package dir> <deps dir> [--paths]}" && pwd -P)
mkdir -p "${2:?}"; DEPS=$(cd "$2" && pwd -P)
ORG=${INGOT_ORG_URL:-https://github.com/ingot-asm}
self=$(sed -n 's/^name *= *"\(.*\)".*/\1/p' "$PKG/ingot.toml")
others=$(grep -v '^#' "$HERE/../packages.txt" | grep . | while read -r r; do [ "ingot/$r" = "$self" ] || echo "$r"; done)
for r in $others; do
    [ -d "$DEPS/$r" ] || git clone -q --depth 1 "$ORG/$r.git" "$DEPS/$r"
    printf '  %-16s %s\n' "$r" "$(git -C "$DEPS/$r" log -1 --format='%h %s')"
done
if [ "${3:-}" = --paths ]; then
    grep -q '^\[paths\]' "$PKG/ingot.toml" && { echo "deps.sh: $self's ingot.toml already has [paths]; a package must not" >&2; exit 1; }
    { echo; echo '[paths]   # CI (ci/deps.sh): every other package at its main'
      for r in $others; do echo "\"ingot/$r\" = \"$DEPS/$r\""; done; } >> "$PKG/ingot.toml"
fi
