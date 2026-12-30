{
  buildGoModule,
  lib,
  makeWrapper,
  nm-scripts,
}:
buildGoModule {
  name = "socks-proxy";
  src = ./.;
  vendorHash = "sha256-0gk+1ZLYGw59NoMwGs++mTkagZXBg2VOcK3ed5qriKQ=";

  nativeBuildInputs = [makeWrapper];

  # Finds the DNS server with current-dhcp-dns.
  postInstall = ''
    wrapProgram $out/bin/socks-proxy --prefix PATH : ${lib.makeBinPath [nm-scripts]}
    install -Dm644 -t $out/share/doc/socks-proxy LICENSE
  '';

  meta = with lib; {
    description = "SOCKS5 proxy that resolves names with the DNS server given by DHCP";
    license = licenses.mit;
    maintainers = with maintainers; [shymega];
    mainProgram = "socks-proxy";
    platforms = platforms.linux;
  };
}
