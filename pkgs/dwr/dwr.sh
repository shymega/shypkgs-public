# Delete workflow runs - dwr
#
# Cancels and deletes every GitHub Actions run of the given repos.
# Usage: dwr <owner/repo>...

JOBS=4 # More than this risks GitHub's secondary rate limits.

delete_runs() {
  local repo=$1 runs active deleted total=0

  while true; do
    runs=$(gh run list --repo "$repo" --limit 500 --json databaseId,status \
      --jq '.[] | "\(.databaseId) \(.status)"') || return 1
    [[ -n $runs ]] || break

    # Only finished runs can be deleted.
    active=$(awk '$2 != "completed" {print $1}' <<<"$runs")
    if [[ -n $active ]]; then
      xargs -P "$JOBS" -I{} gh run cancel {} --repo "$repo" <<<"$active" >/dev/null || true
      sleep 5
    fi

    # shellcheck disable=SC2016 # expanded by the inner shell
    deleted=$(cut -d' ' -f1 <<<"$runs" |
      xargs -P "$JOBS" -I{} sh -c 'gh run delete "$1" --repo "$2" >/dev/null && echo "$1"' _ {} "$repo" |
      wc -l) || true
    total=$((total + deleted))

    if [[ $deleted -eq 0 ]]; then
      echo "$repo: deleted $total runs, but the rest could not be deleted" >&2
      return 1
    fi
  done

  echo "$repo: deleted $total runs"
}

[[ $# -gt 0 ]] || {
  echo "usage: dwr <owner/repo>..." >&2
  exit 1
}

rc=0
for repo in "$@"; do
  delete_runs "$repo" || rc=1
done
exit "$rc"
