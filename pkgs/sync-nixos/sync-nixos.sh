CLEAN=0
UPDATE=0

[[ " $* " == *" --clean "* ]] && CLEAN=1
[[ " $* " == *" --update "* ]] && UPDATE=1

if [[ $CLEAN -eq 1 ]]; then
  nh clean all
fi
if [[ $UPDATE -eq 1 ]]; then
  (cd /etc/nixos && nix flake update)
fi

if [[ $CLEAN -eq 1 ]]; then
  nh os boot github:shymega/nixfigs --refresh
  exit
fi

nh os boot github:shymega/nixfigs --refresh
nh os switch github:shymega/nixfigs --refresh
