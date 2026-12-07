{
  stdenv,
  makeWrapper,
  jre,
  gtk3,
  makeDesktopItem,
  lib,
}: let
  thunder = stdenv.mkDerivation (finalAttrs: {
    name = "thunder";
    pname = "thunder";
    version = "build-24";

    src = ./thunder.jar;
    nativeBuildInputs = [makeWrapper jre];

    phases = ["installPhase"];

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin $out/share/java
      cp $src $out/share/java/thunder.jar
      makeWrapper ${jre}/bin/java $out/bin/thunder \
        --add-flags "-jar $out/share/java/thunder.jar" \
        --set "_JAVA_AWT_WM_NONREPARENTING" "1" \
        --prefix XDG_DATA_DIRS : "${gtk3}/share/gsettings-schemas/${gtk3.name}"

      runHook postInstall
    '';

    meta = {
      mainProgram = "thunder";
    };
  });
in
  thunder.overrideAttrs {
    postInstall = ''
      mkdir -p $out/share/applications
      cp ${makeDesktopItem {
        inherit (thunder) name;
        exec = lib.getExe thunder;
        desktopName = "GeyserMC Thunder";
        categories = ["Utility" "Application"];
      }}/share/applications/${thunder.name}.desktop $out/share/applications/
    '';
  }
