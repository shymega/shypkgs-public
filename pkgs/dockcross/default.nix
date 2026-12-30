{
  lib,
  fetchFromGitHub,
  stdenv,
  nix-update-script,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "dockcross";
  version = "0-unstable-2026-11-17";

  src = fetchFromGitHub {
    owner = "dockcross";
    repo = finalAttrs.pname;
    rev = "2eda373fc273900aee0ed444662a56f6743ea7af";
    hash = "sha256-n94l6ikDj4TkUrZSqOJIS3zvxXPf9GxW+LcZJutqz2A=";
  };

  dontBuild = true;

  installPhase = ''
    install -Dm755 imagefiles/dockcross.sh $out/bin/dockcross
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    (OCI_EXE=true $out/bin/dockcross --help 2>&1 || true) | grep -F 'Usage: dockcross'
  '';

  passthru.updateScript = nix-update-script {extraArgs = ["--flake" "--version=branch" "--version-regex=(0-unstable-.*)"];};

  meta = with lib; {
    description = "Run commands in the dockcross cross-compiling containers";
    homepage = "https://github.com/dockcross/dockcross";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = finalAttrs.pname;
    platforms = platforms.unix;
  };
})
