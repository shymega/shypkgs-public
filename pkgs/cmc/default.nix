{
  lib,
  fetchFromGitHub,
  gawk,
  gnugrep,
  gnused,
  makeWrapper,
  openssh,
  procps,
  stdenv,
  nix-update-script,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "cmc";
  version = "1.2.2";

  src = fetchFromGitHub {
    owner = "TimidRobot";
    repo = finalAttrs.pname;
    tag = finalAttrs.version;
    hash = "sha256-BJYXXyj3RmmKG6pficPbsqhDmBwcrHlvQhEK5Ptv1qo=";
  };

  # Fix -l and -X crashing when ControlPath has no %h (e.g. %C).
  patches = [./control-path-without-host.patch];

  nativeBuildInputs = [makeWrapper];

  dontBuild = true;

  # Wrapped from libexec, as cmc prints the basename of $0 in its usage.
  installPhase = ''
    install -Dm755 -t $out/libexec/cmc cmc
    makeWrapper $out/libexec/cmc/cmc $out/bin/cmc \
      --prefix PATH : ${lib.makeBinPath [gawk gnugrep gnused openssh procps]}
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    export HOME=$(mktemp -d)
    mkdir $HOME/.ssh
    echo 'ControlPath ~/.ssh/%r@%h:%p' > $HOME/.ssh/config
    $out/bin/cmc -h | grep -F 'Usage:  cmc '
    $out/bin/cmc -d | grep -F "$HOME/.ssh/*@*:*"
    $out/bin/cmc -l 2>&1 | grep -F 'No ControlMaster connection sockets found.'
  '';

  passthru.updateScript = nix-update-script {extraArgs = ["--flake"];};

  meta = with lib; {
    description = "Eases management of SSH ControlMaster connections";
    homepage = "https://github.com/TimidRobot/cmc";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = finalAttrs.pname;
    platforms = platforms.unix;
  };
})
