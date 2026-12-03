{
  pkgs,
  lib,
  ...
}:
with lib; {
  stylix.enable = true;
  stylix.image = ./static/evangelion-unit-02-3840x2160-14082-modified.png;
  # stylix.base16Scheme = "${pkgs.base16-schemes}/share/themes/catppuccin-mocha.yaml";
  # stylix.base16Scheme = ./colors.yaml;
  stylix.base16Scheme = "${pkgs.runCommand "colors.yaml" {} ''
    ${getExe (pkgs.writers.writeJSBin "stylix-colors" {} (readFile ./colors.js))} \
    | ${getExe (pkgs.yq)} -y \
    > $out
  ''}";
  stylix.polarity = "dark";
}
