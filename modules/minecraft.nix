{ pkgs, bedrock-on-linux, ... }:

let
  bol = bedrock-on-linux.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # BedrockOnLinux runs the Windows (GDK) edition with Microsoft account
  # sign-in. Its menu entry is called "BedrockOnLinux"; show it as
  # "Minecraft Bedrock" next to Prism Launcher instead.
  bedrock = pkgs.symlinkJoin {
    name = "minecraft-bedrock";
    paths = [ bol ];
    postBuild = ''
      rm $out/share/applications/bedrock-on-linux.desktop
      sed 's/^Name=BedrockOnLinux$/Name=Minecraft Bedrock/' \
        ${bol}/share/applications/bedrock-on-linux.desktop \
        > $out/share/applications/bedrock-on-linux.desktop
    '';
  };
in
{
  # Only Louise gets the launchers.
  users.users.louise.packages = [
    # Java Edition: Prism Launcher from nixpkgs ships with the JDKs and
    # libraries Minecraft needs on NixOS.
    pkgs.prismlauncher
    bedrock
  ];

  # Keep system Flatpaks (Sober) up to date.
  systemd.services.flatpak-update = {
    description = "Update system Flatpaks";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    path = [ pkgs.flatpak ];
    serviceConfig.Type = "oneshot";
    script = "flatpak update --system --noninteractive";
  };

  systemd.timers.flatpak-update = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
  };
}
