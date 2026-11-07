{ pkgs, ... }:

let
  starStable = import ../packages/star-stable.nix { inherit pkgs; };
in
{
  # Only Louise gets the game. The launcher installs Star Stable into her
  # own Proton prefix (~/.local/share/star-stable/proton) on first start.
  users.users.louise.packages = [ starStable.package ];
}
