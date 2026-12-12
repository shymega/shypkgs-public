#!/usr/bin/env bash
# Run a flake package's passthru.updateScript the way nixpkgs'
# maintainers/scripts/update.nix does: from the repo root, with the
# UPDATE_NIX_* variables set.
#
# Usage: run-update-script.sh <attr> [system]
set -euo pipefail

attr="$1"
system="${2:-x86_64-linux}"

cd "$(git rev-parse --show-toplevel)"

# Wrap the updateScript (a path, a command list, or {command = ...;}) in a
# shell script so that Nix builds everything it references.
script="$(nix build --impure --no-link --print-out-paths --expr "
  let
    flake = builtins.getFlake (toString ./.);
    pkgs = flake.inputs.nixpkgs.legacyPackages.${system};
    u = flake.packages.${system}.\"${attr}\".updateScript;
  in
    pkgs.writeShellScript \"update-${attr}\"
      (pkgs.lib.escapeShellArgs (map (x: \"\${x}\") (pkgs.lib.toList (u.command or u))))
")"

UPDATE_NIX_ATTR_PATH="$attr" \
  UPDATE_NIX_PNAME="$(nix eval --raw ".#packages.${system}.\"${attr}\".pname" 2>/dev/null || echo "$attr")" \
  UPDATE_NIX_OLD_VERSION="$(nix eval --raw ".#packages.${system}.\"${attr}\".version")" \
  "$script"
