case "${1:-''}" in
"--clean --update")
	nh clean all
	(cd /etc/nixos && nix flake update)
  nh os boot github:shymega/nixfigs --refresh
  exit
	;;
"--update")
	(cd /etc/nixos && nix flake update)
	;;
"--clean")
	nh clean all 
  nh os boot github:shymega/nixfigs --refresh
	exit
	;;
"--update --clean")
	nh clean all
	(cd /etc/nixos && nix flake update)
	nh os boot github:shymega/nixfigs --refresh
	;;
esac

nh os boot github:shymega/nixfigs --refresh
nh os switch github:shymega/nixfigs --refresh

exit
