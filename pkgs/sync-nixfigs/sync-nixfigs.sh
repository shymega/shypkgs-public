if [[ ! -d nixfigs-pkgs ]]; then
  echo "sync-nixfigs: run this from the directory that holds the repos" >&2
  exit 1
fi

export UPDATE=0

if [[ "${*}" =~ "update" ]]; then
    UPDATE=1
fi

CMT_MSG="chore: Update Flake inputs"

# nixfigs-pkgs, nixfigs-helpers and shypkgs-public take each other as
# inputs, so the core repos go twice: once to push, again to lock each
# other's new revisions. Everything else follows nixfigs-pkgs after that.
for repo in nixfigs-{pkgs,helpers} shypkgs-{public,private} nixfigs-{pkgs,helpers} hypr-dotw2k nixfigs-hypr shy{emacs,vim}.nix nixfigs-work-container nixfigs-{secrets,secrets-work,networks,common,devenvs,roles,virtual,virtual-private,homes,work,private,public} nixfigs nixfigs-refactor-mk-v; do
  (direnv deny "$repo" || true
    echo "PROCESSSING FLAKE: shymega/$repo"
    cd "$repo" || exit
    echo "Merging Dependabot PRs for shymega/${repo}..."
    for pr in $(gh pr list --repo "shymega/${repo}" --author "app/dependabot" --state open --json number --jq '.[].number'); do
      echo "Merging Dependabot PR #${pr}..."
      gh pr merge "${pr}" --repo "shymega/${repo}" --squash --auto --delete-branch || true
    done
    echo "Cancelling and deleting workflow runs for shymega/${repo}..."
    for run_id in $(gh run list --repo "shymega/${repo}" --limit 100 --json databaseId --jq '.[].databaseId'); do
      gh run cancel "${run_id}" --repo "shymega/${repo}" || true
      gh run delete "${run_id}" --repo "shymega/${repo}" || true
    done
    if [[ $UPDATE -eq 1 ]]; then
      echo "Update all Flake inputs..."
      nix flake update
    fi
    if [[ $UPDATE -eq 0 ]]; then
      COMPLETED=()
      for input in nixfigs-{pkgs,helpers,pkgs} shypkgs-{public,private} nixfigs-{secrets,secrets-work,helpers,pkgs,networks,common,devenvs,roles,virtual,virtual-private,homes,work,private,public}; do
        if [[ $(jq --arg INPUT "$input" -e ".nodes.root.inputs | keys | any(. == \$INPUT)" flake.lock) == "true" && "${COMPLETED[*]}" != *"${input}"* ]]; then
          echo "Updating Flake input... ${input}"
          nix flake update "${input}"
          COMPLETED+=("$input")
        fi
      done
    fi
    nix fmt || true
    if ! git diff-index --quiet HEAD && [[ "$(git show -s --format=%s)" != "${CMT_MSG}" ]]; then
      git add -A .
      git commit -a --message "${CMT_MSG}" --no-edit --signoff
    elif ! git diff-index --quiet HEAD && [[ "$(git show -s --format=%s)" == "${CMT_MSG}" ]]; then
      git add -A .
      git commit --amend --no-edit --signoff
    fi
    if [[ $UPDATE -eq 1 ]]; then
      git rebase --signoff HEAD~3
    fi
    if [[ "$repo" == "nixfigs-refactor-mk-v" ]]; then
      git push --force origin refactor/mk-v
    else
      git push origin main:main --force
    fi
    echo "FLAKE PROCESSED: shymega/${repo}")
done

(cd nixfigs || exit
  echo "Resetting shymega/nixfigs pre-refactor/mk-v to main..."
  git checkout -B pre-refactor/mk-v
  git reset --hard main
  git checkout main
  git push --force origin pre-refactor/mk-v)

echo "Syncing shymega/nixfigs between nixfigs and nixfigs-refactor-mk-v..."
(cd nixfigs-refactor-mk-v && git push --force origin refactor/mk-v)
(cd nixfigs && git fetch origin +refactor/mk-v:refactor/mk-v)
(cd nixfigs && git push --force origin main:main)
(cd nixfigs-refactor-mk-v && git fetch origin +main:main)

[ "$(hostname -s)" != "FREYR-LINUX" ] && rsync --delete-before -Pavz /home/dzrodriguez/git.shymega.org.uk/shymega/NixOS/ FREYR-LINUX.rnet.rodriguez.org.uk:/home/dzrodriguez/git.shymega.org.uk/shymega/NixOS
[ "$(hostname -s)" != "HEIMDALL-LINUX" ] && rsync --delete-before -Pavz /home/dzrodriguez/git.shymega.org.uk/shymega/NixOS/ HEIMDALL-LINUX.rnet.rodriguez.org.uk:/home/dzrodriguez/git.shymega.org.uk/shymega/NixOS
[ "$(hostname -s)" != "MIMIR-LINUX" ] && rsync --delete-before -Pavz /home/dzrodriguez/git.shymega.org.uk/shymega/NixOS/ MIMIR-LINUX.rnet.rodriguez.org.uk:/home/dzrodriguez/git.shymega.org.uk/shymega/NixOS/
[ "$(hostname -s)" != "MJOLNIR-LINUX" ] && rsync --delete-before -Pavz /home/dzrodriguez/git.shymega.org.uk/shymega/NixOS/ MJOLNIR-LINUX.rnet.rodriguez.org.uk:/home/dzrodriguez/git.shymega.org.uk/shymega/NixOS/
[ "$(hostname -s)" != "ct-lt-2506-nixos" ] && rsync --delete-before -Pavz /home/dzrodriguez/git.shymega.org.uk/shymega/NixOS/ ct-lt-2506-nixos.office.codethink.co.uk:/home/domrodriguez/projects/gitlab.codethink.co.uk/domrodriguez/NixOS/

exit
