{
  lib,
  buildGoModule,
  fetchFromCodeberg,
  installShellFiles,
  scdoc,
  nix-update-script,
}:
buildGoModule (finalAttrs: {
  pname = "chathistorysync";
  version = "0.2.1";

  src = fetchFromCodeberg {
    owner = "emersion";
    repo = finalAttrs.pname;
    tag = "v${finalAttrs.version}";
    hash = "sha256-lMaipKTBOFTmnD099amxhPnpxOgHMFzQG2W3ddSyhAI=";
  };

  vendorHash = "sha256-2IuD3sanS4Rmq0CnBqWTJWx7SJdz2EMdn+8uKhBAC7c=";

  nativeBuildInputs = [installShellFiles scdoc];

  postInstall = ''
    scdoc < chathistorysync.1.scd > chathistorysync.1
    installManPage chathistorysync.1
  '';

  passthru.updateScript = nix-update-script {extraArgs = ["--flake"];};

  meta = with lib; {
    description = "Synchronization tool for IRC chat history";
    homepage = "https://codeberg.org/emersion/chathistorysync";
    license = licenses.agpl3Only;
    maintainers = with maintainers; [shymega];
    mainProgram = finalAttrs.pname;
    platforms = platforms.unix;
  };
})
