{
  lib,
  fzf,
  nix-search-tv,
  writeShellApplication,
}:
# Tracks the nix-search-tv in Nixpkgs, so there is no updateScript.
writeShellApplication {
  name = "nix-search";
  runtimeInputs = [fzf nix-search-tv];
  text = ''
    exec bash ${nix-search-tv.src}/nixpkgs.sh "$@"
  '';

  meta = with lib; {
    description = "Fuzzy search for Nix packages, using nix-search-tv and fzf";
    inherit (nix-search-tv.meta) homepage license;
    maintainers = with maintainers; [shymega];
    mainProgram = "nix-search";
    platforms = platforms.unix;
  };
}
