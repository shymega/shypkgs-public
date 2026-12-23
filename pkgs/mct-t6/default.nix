{
  stdenv,
  lib,
  fetchFromGitHub,
  kernel,
  kernelModuleMakeFlags,
  nix-update-script,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "mct-t6";
  version = "0.2.2";

  # DRM/KMS driver for Magic Control Technology Trigger 6 USB display
  # adapters and docks (0711:5600-561F, 0711:5650-565F), e.g. the
  # "T6 USB Station" (0711:5601) dual-HDMI adapters sold by StarTech.
  src = fetchFromGitHub {
    owner = "projector22";
    repo = "Linux-driver-for-MCT-Trigger-6-USB-displays";
    tag = "v${finalAttrs.version}";
    hash = "sha256-coXlgFZq9/ffLOOJex9v+pAO42byxHFEyZupvXaxdA4=";
  };

  # 7.4 replaced the CRTC `.reset` hook with `.atomic_create_state` and
  # removed `drm_simple_encoder_init()`.
  patches = [./fix-linux-7.4.patch];

  nativeBuildInputs = kernel.moduleBuildDependencies;

  makeFlags =
    kernelModuleMakeFlags
    ++ [
      "KDIR=${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
    ];

  buildFlags = ["modules"];

  # Go through Kbuild's `modules_install` so kernels with CONFIG_MODULE_SIG=y
  # get the per-module `.ko.cer` that nixpkgs' module aggregator requires.
  installPhase = ''
    runHook preInstall
    make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
      M=$PWD/src $makeFlags modules_install \
      INSTALL_MOD_PATH=$out INSTALL_MOD_DIR=extra
    runHook postInstall
  '';

  enableParallelBuilding = true;

  passthru.updateScript = nix-update-script {extraArgs = ["--flake"];};

  meta = {
    description = "Kernel DRM driver for MCT Trigger 6 USB display adapters and docks";
    homepage = "https://github.com/projector22/Linux-driver-for-MCT-Trigger-6-USB-displays";
    license = lib.licenses.gpl2Only;
    maintainers = [];
    platforms = lib.platforms.linux;
  };
})
