{
  stdenv,
  lib,
  fetchFromGitHub,
  kernel,
  kernelModuleMakeFlags,
  nix-update-script,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "ms9133";
  version = "3.1.9";

  # MacroSilicon's GPL DRM driver for the MS9132/MS9133/MS9135 USB 3.0
  # display controllers (345f:9132/9133/9135), patched for current kernels.
  src = fetchFromGitHub {
    owner = "bambinounos";
    repo = "ms91xx-linux-drm";
    tag = "v${finalAttrs.version}";
    hash = "sha256-qqP7e2IJaToxn+9ZxKHpwvGi79aX1cG1mwnNSz+v7ec=";
  };

  patches = [
    # Upstream's version guards assume `struct_mutex` lasted until 7.0 and
    # `drm_client_buffer_create_dumb` landed in 6.18; neither holds on 6.18.
    ./fix-linux-6.18-guards.patch
    # 7.4 replaced the CRTC/plane `.reset` hooks with `.atomic_create_state`
    # and moved `drm_fb_helper.h` to `clients/drm_fbdev_helper.h`.
    ./fix-linux-7.4.patch
  ];

  nativeBuildInputs = kernel.moduleBuildDependencies;

  makeFlags =
    kernelModuleMakeFlags
    ++ [
      "KVER=${kernel.modDirVersion}"
      "KDIR=${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
    ];

  hardeningDisable = [
    "format"
    "pic"
  ];

  # Go through Kbuild's `modules_install` rather than copying the .ko files,
  # so kernels with CONFIG_MODULE_SIG=y get the per-module `.ko.cer` that
  # nixpkgs' module aggregator requires.
  installPhase = ''
    runHook preInstall
    make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
      M=$PWD/drm $makeFlags modules_install \
      INSTALL_MOD_PATH=$out INSTALL_MOD_DIR=extra
    runHook postInstall
  '';

  enableParallelBuilding = true;

  passthru.updateScript = nix-update-script {extraArgs = ["--flake"];};

  meta = {
    description = "Kernel DRM driver for MacroSilicon MS9132/MS9133 USB 3.0 display controllers";
    homepage = "https://github.com/bambinounos/ms91xx-linux-drm";
    license = lib.licenses.gpl2Only;
    maintainers = [];
    platforms = lib.platforms.linux;
  };
})
