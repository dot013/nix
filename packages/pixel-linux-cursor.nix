{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  gtk3,
  gitUpdater,
}:
stdenvNoCC.mkDerivation rec {
  pname = "pixel-linux-cursor";
  name = "Pixel-Linux-Cursor";
  version = "fdef33f";

  src = fetchFromGitHub {
    owner = "da0ab";
    repo = "Pixel-Linux-Cursor";
    rev = "fdef33f8c87bff22812048c6060d6f36a12f1aaa";
    hash = "sha256-3D/bv521L/3gSJLGr7TRtb35GaOaL+Sw6Noc72zHMXs=";
  };

  nativeBuildInputs = [gtk3];

  # breeze-icons propagates qtbase
  dontWrapQtApps = true;

  dontDropIconThemeCache = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/icons/${name}
    mv ./index.theme $out/share/icons/${name}
    mv cursors $out/share/icons/${name}/cursors

    for theme in $out/share/icons/*; do
      gtk-update-icon-cache --force $theme
    done

    runHook postInstall
  '';

  passthru.updateScript = gitUpdater {};

  meta = {
    homepage = "https://github.com/da0ab/Pixel-Linux-Cursor";
    license = lib.licenses.bsd3;
    platforms = lib.platforms.linux;
  };
}
