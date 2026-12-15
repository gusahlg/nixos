# /etc/nixos/modules/hc-tui.nix
# Installs followcat/hc-tui (unofficial TUI for herdr-core) and herdr-core (hc)
# system-wide so they are available to all users.
{ pkgs, ... }:

let
  herdrCore = pkgs.callPackage ../packages/herdr-core.nix { };
  hcTui = pkgs.callPackage ../packages/hc-tui.nix { };
in
{
  environment.systemPackages = [
    herdrCore
    hcTui
  ];
}
