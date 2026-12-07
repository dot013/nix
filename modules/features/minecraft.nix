{
  self,
  pkgs,
  ...
}: {
  programs.prismlauncher.enable = true;

  home.packages = [
    self.packages.${pkgs.stdenv.hostPlatform.system}.geysermc-thunder
  ];
}
