#!/bin/bash
# ci/status.sh — is every package ready to tag? Starts nothing; reads GitHub (gh).
#
# Per package: main's head; the commit CI should have tested (head, stepping
# back over "[skip ci]" commits); the latest run on exactly that commit and its
# jobs. A package is READY when linux and downstream passed there and no other
# package's tested commit is newer than the run (downstream and macOS build
# against every other package's main: a newer one means the result is stale).
# macOS is reported, not required (experimental). Exit 0 when all are READY.
set -u
HERE=$(cd "$(dirname "$0")" && pwd -P)
ORG=${ORG:-ingot-asm}
pkgs=$(grep -v '^#' "$HERE/../packages.txt" | grep .)
declare -A tested tdate head same
for r in $pkgs; do
    # newest first: sha, committer date, first line of the message
    mapfile -t cs < <(gh api "repos/$ORG/$r/commits?per_page=30" --jq '.[] | [.sha, .commit.committer.date, (.commit.message | split("\n")[0])] | @tsv')
    head[$r]=${cs[0]%%$'\t'*}; same[$r]=
    for c in "${cs[@]}"; do
        same[$r]="${same[$r]} ${c%%$'\t'*}"   # head … tested: the same code
        case "$c" in *"[skip ci]"*|*"[ci skip]"*) continue ;; esac
        tested[$r]=${c%%$'\t'*}; rest=${c#*$'\t'}; tdate[$r]=${rest%%$'\t'*}; break
    done
done
newest_other() {   # the newest tested-commit date of every package but $1
    local m="" o; for o in $pkgs; do [ "$o" = "$1" ] && continue; [[ "${tdate[$o]}" > "$m" ]] && m=${tdate[$o]}; done; echo "$m"
}
ready=0 total=0; todo=""
printf '%-16s %-8s %-8s %-10s %-10s %-10s %s\n' package head tested linux downstream macos verdict
for r in $pkgs; do
    total=$((total+1)); sha=${tested[$r]}
    # the newest run on any commit from head back to the tested one ([skip ci]
    # commits between them change no code)
    run=$(for s in ${same[$r]}; do gh api "repos/$ORG/$r/actions/runs?head_sha=$s&per_page=1" --jq '.workflow_runs[0] | select(.) | [.id, .created_at, .status] | @tsv'; done | sort -t$'\t' -k2,2r | head -1)
    l=- d=- m=- verdict=
    if [ -z "$run" ]; then
        verdict="NO RUN on ${sha:0:7}"
    else
        id=${run%%$'\t'*}; rest=${run#*$'\t'}; rdate=${rest%%$'\t'*}; rstat=${rest#*$'\t'}
        while IFS=$'\t' read -r name concl; do
            v=${concl:-pending}
            case "$name" in *linux) l=$v ;; *downstream) d=$v ;; *macos) m=$v ;; esac
        done < <(gh api "repos/$ORG/$r/actions/runs/$id/jobs" --jq '.jobs[] | [.name, (.conclusion // "")] | @tsv')
        no=$(newest_other "$r")
        # macOS is not required: a run still waiting for a Mac counts once
        # linux and downstream are done
        if [ "$rstat" != completed ] && { [ "$l" = pending ] || [ "$l" = - ] || [ "$d" = pending ] || [ "$d" = - ]; }; then verdict="running"
        elif [ "$l" != success ] || [ "$d" != success ]; then verdict="FAILING"
        elif [[ "$no" > "$rdate" ]]; then verdict="STALE (another package changed after this run)"
        else verdict="READY"; ready=$((ready+1)); fi
    fi
    [ "$verdict" = READY ] || todo="$todo $r"
    printf '%-16s %-8s %-8s %-10s %-10s %-10s %s\n' "$r" "${head[$r]:0:7}" "${sha:0:7}" "$l" "$d" "$m" "$verdict"
done
echo
echo "$ready/$total ready to tag"
[ -n "$todo" ] && { echo "re-run:"; echo "  for r in$todo; do gh workflow run tests.yml -R $ORG/\$r; done"; exit 1; }
exit 0
