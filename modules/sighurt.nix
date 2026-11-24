# /etc/nixos/modules/sighurt.nix
# Sighurt (`sig`), the browser bound to Super+T, built from the flake input sighurtSrc
# (flake.lock pins the commit; `nix flake update sighurtSrc` moves it to the newest main) with
# the Rust experience in ../sighurt/experience.rs compiled in. config.toml beside it is read at
# run time (home/sighurt.nix).
{ pkgs, sighurtSrc, ... }:

let
  sighurt = pkgs.callPackage ../packages/sighurt.nix {
    src = sighurtSrc;
    experience = ../sighurt/experience.rs;
  };
in
{
  environment.systemPackages = [ sighurt ];
}
