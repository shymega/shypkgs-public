{
  lib,
  git,
  fetchFromGitHub,
  python3Packages,
  nix-update-script,
}:
python3Packages.buildPythonApplication (finalAttrs: {
  pname = "clustergit";
  version = "0-unstable-2026-10-07";
  pyproject = false;

  src = fetchFromGitHub {
    owner = "mnagel";
    repo = finalAttrs.pname;
    rev = "cb5be38630927cb8c493e19878c1b7aca63572a9";
    hash = "sha256-H43zVRwuUV9wH+vVA/VsqrFAbK51YlGL+VNKob9jcUU=";
  };

  # Fix --relative crashing, errors exiting with 0, progress output in
  # pipes, and blank lines in the ignore file excluding every repo.
  patches = [./fixes.patch];

  installPhase = ''
    install -Dm755 -t $out/bin clustergit
  '';

  makeWrapperArgs = ["--prefix" "PATH" ":" (lib.makeBinPath [git])];

  # Upstream's tests need Python 2 and nose.
  doInstallCheck = true;
  installCheckPhase = ''
    export HOME=$(mktemp -d)
    ${lib.getExe git} init -q -b main $HOME/repos/clean
    ${lib.getExe git} init -q -b main $HOME/repos/dirty
    touch $HOME/repos/dirty/untracked
    $out/bin/clustergit -n -d $HOME/repos | tee $HOME/out
    grep -E 'clean +: Clean' $HOME/out
    grep -E 'dirty +: Untracked files' $HOME/out
    $out/bin/clustergit -n -R -d $HOME/repos | grep -E '^clean +: Clean'
    [ "$($out/bin/clustergit -q -C -d $HOME/repos)" = 1 ]
    if $out/bin/clustergit -d $HOME/repos/clean; then exit 1; fi
  '';

  passthru.updateScript = nix-update-script {extraArgs = ["--flake" "--version=branch" "--version-regex=(0-unstable-.*)"];};

  meta = with lib; {
    description = "Run git commands on multiple git clones";
    homepage = "https://github.com/mnagel/clustergit";
    license = licenses.publicDomain;
    maintainers = with maintainers; [shymega];
    mainProgram = finalAttrs.pname;
    platforms = platforms.unix;
  };
})
