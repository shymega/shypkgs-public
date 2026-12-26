{
  isync,
  withCyrusSaslXoauth2 ? true,
}:
# Version and source follow isync in Nixpkgs.
(isync.override {inherit withCyrusSaslXoauth2;}).overrideAttrs (oldAttrs: {
  pname = "isync-exchange-patched";

  # Upstream's wip/exchange-workarounds-1.5 branch, rebased onto 1.5.1.
  patches = (oldAttrs.patches or []) ++ [./exchange-workarounds.patch];
})
