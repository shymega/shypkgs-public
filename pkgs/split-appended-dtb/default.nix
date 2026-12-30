{
  lib,
  fetchFromGitHub,
  stdenv,
  nix-update-script,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "split-appended-dtb";
  version = "0-unstable-2016-03-22";

  src = fetchFromGitHub {
    owner = "moetayuko";
    repo = finalAttrs.pname;
    rev = "5bb7e034b6ecbaa299499ab834892f53b9978d7e";
    hash = "sha256-gSMKhp0DC2gxi29MHgLsQQSWdBfsA4XytsKjRSA8AnA=";
  };

  buildPhase = ''
    rm split-appended-dtb
    $CC -O2 split-appended-dtb.c -o split-appended-dtb
  '';

  installPhase = ''
    install -Dm755 -t $out/bin split-appended-dtb
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    cd $(mktemp -d)
    { printf 'kernel'; printf '\xd0\x0d\xfe\xed\x00\x00\x00\x0cdata'; } > Image-dtb
    $out/bin/split-appended-dtb Image-dtb
    [ "$(cat kernel)" = kernel ]
    [ "$(stat -c %s dtbdump_*.dtb)" = 12 ]
  '';

  passthru.updateScript = nix-update-script {extraArgs = ["--flake" "--version=branch" "--version-regex=(0-unstable-.*)"];};

  meta = with lib; {
    description = "Split a kernel image with appended DTBs into kernel and DTB files";
    homepage = "https://github.com/moetayuko/split-appended-dtb";
    license = licenses.gpl3Plus;
    maintainers = with maintainers; [shymega];
    mainProgram = finalAttrs.pname;
    platforms = platforms.unix;
  };
})
