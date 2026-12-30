# Approve and merge every open Dependabot PR, oldest first.
#
# Merges with --merge, or --squash then --rebase where that is not possible.
# Works on the current repo, or on $GH_REPO.

settings=$(gh api "repos/{owner}/{repo}" --jq "
  (select(.allow_merge_commit) | \"merge\"),
  (select(.allow_squash_merge) | \"squash\"),
  (select(.allow_rebase_merge) | \"rebase\")")
mapfile -t methods < <(printf "%s" "$settings")

if [[ ${#methods[@]} -eq 0 ]]; then
  echo "No merge methods available; do you have write access?" >&2
  exit 1
fi

# A branch rule can still refuse a method that the repo allows.
merge() {
  local method
  for method in "${methods[@]}"; do
    gh pr merge "--$method" "$1" && return
  done
  return 1
}

prs=$(gh pr list --author app/dependabot --limit 100 --json number --jq "reverse | .[].number")

rc=0
for pr in $prs; do
  if ! { gh pr review --approve "$pr" && merge "$pr"; }; then
    echo "PR $pr was not merged" >&2
    rc=1
  fi
done
exit "$rc"
