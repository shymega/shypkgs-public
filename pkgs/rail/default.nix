{
  lib,
  fetchFromGitHub,
  pkg-config,
  rustPlatform,
  sqlite,
  nix-update-script,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rail";
  version = "0.14.3";

  src = fetchFromGitHub {
    owner = "vitosans";
    repo = finalAttrs.pname;
    tag = "v${finalAttrs.version}";
    hash = "sha256-fbzDPhgBxcwtRGjAbBuQAJg34ZBjDRyPN6ABZ+QRZeM=";
  };

  cargoHash = "sha256-eI4sEIxzhww1HBpPMJ3zU/njzk5re2eLssNw3pOx7Ts=";

  nativeBuildInputs = [pkg-config];
  buildInputs = [sqlite];

  # The tests need networking the sandbox lacks; upstream's flake skips them too.
  doCheck = false;

  doInstallCheck = true;
  installCheckPhase = ''
    $out/bin/rail --version | grep -F 'rail ${finalAttrs.version}'
  '';

  passthru.updateScript = nix-update-script {extraArgs = ["--flake"];};

  meta = with lib; {
    description = "Terminal mail client for Gmail and Microsoft 365";
    homepage = "https://github.com/vitosans/rail";
    license = with licenses; [mit asl20];
    maintainers = with maintainers; [shymega];
    mainProgram = finalAttrs.pname;
    platforms = platforms.unix;
  };
})
