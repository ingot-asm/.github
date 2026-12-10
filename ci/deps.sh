#!/bin/sh
# ci/deps.sh <package dir> <deps dir> [--paths | --release]
#
# Clones every other first-party package (packages.txt) at its main into
# <deps dir>/<name>. Then, in ingot.toml, a [paths] table for `ingot install`:
#   --paths    every other package from its main checkout: a branch is tested
#              against everyone's main, the way the next release will meet them
#   --release  only the packages outside this one's [require] chain (its
#              test-only [require-dev] world: foundation, the test host, and what
#              that needs) from main; the [require] chain itself resolves released
#              versions (tags), exactly what a user gets. Without this a tag could
#              never pass before foundation, the top layer, is released.
#   (none)     everything from releases.
# INGOT_ORG_URL overrides where the repositories are (default github.com/ingot-asm).
set -eu
HERE=$(cd "$(dirname "$0")" && pwd -P)
PKG=$(cd "${1:?usage: deps.sh <package dir> <deps dir> [--paths|--release]}" && pwd -P)
mkdir -p "${2:?}"; DEPS=$(cd "$2" && pwd -P)
ORG=${INGOT_ORG_URL:-https://github.com/ingot-asm}
self=$(sed -n 's/^name *= *"\(.*\)".*/\1/p' "$PKG/ingot.toml")
others=$(grep -v '^#' "$HERE/../packages.txt" | grep . | while read -r r; do [ "ingot/$r" = "$self" ] || echo "$r"; done)
for r in $others; do
    [ -d "$DEPS/$r" ] || git clone -q --depth 1 "$ORG/$r.git" "$DEPS/$r"
    printf '  %-16s %s\n' "$r" "$(git -C "$DEPS/$r" log -1 --format='%h %s')"
done
requires() {   # the [require] names of a manifest, "ingot/" stripped; ingot/platform = both platforms
    awk '/^\[/ { s = $1; next } s == "[require]" && /^"/ { n = $1; gsub(/"/, "", n); sub(/^ingot\//, "", n)
        if (n == "platform") print "platform-linux\nplatform-darwin"; else print n }' "$1"
}
case "${3:-}" in
    --paths)   frommain=$others ;;
    --release)
        chain=" "; todo=$(requires "$PKG/ingot.toml")
        while [ -n "$todo" ]; do
            next=
            for r in $todo; do
                case "$chain" in *" $r "*) continue ;; esac
                chain="$chain$r "
                [ -f "$DEPS/$r/ingot.toml" ] && next="$next $(requires "$DEPS/$r/ingot.toml")"
            done
            todo=$next
        done
        frommain=
        for r in $others; do
            case "$chain" in *" $r "*) ;; *) frommain="$frommain $r" ;; esac
        done
        echo "  released ([require] chain):${chain% }"
        echo "  from main (test-only):" $frommain ;;
    *) frommain= ;;
esac
if [ -n "$frommain" ]; then
    grep -q '^\[paths\]' "$PKG/ingot.toml" && { echo "deps.sh: $self's ingot.toml already has [paths]; a package must not" >&2; exit 1; }
    { echo; echo "[paths]   # CI (ci/deps.sh ${3:-}): from main"
      for r in $frommain; do echo "\"ingot/$r\" = \"$DEPS/$r\""; done; } >> "$PKG/ingot.toml"
fi
