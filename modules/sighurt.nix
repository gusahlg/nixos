# /etc/nixos/modules/sighurt.nix
# Sighurt (`sig`), the browser bound to Super+T. Built from the flake input
# sighurtSrc (flake.lock pins the commit).
{ pkgs, sighurtSrc, ... }:

let
  sighurt = pkgs.callPackage ../packages/sighurt.nix {
    src = sighurtSrc;
  };
in
{
  environment.systemPackages = [ sighurt ];
}
