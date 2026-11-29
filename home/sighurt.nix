# /etc/nixos/home/sighurt.nix
# sig's configuration directory is /etc/nixos/sighurt itself, not a store copy: config.toml
# stays writable (sig://config edits it) and sig, which watches the directory, reloads it as
# soon as it is saved. experience.rs there is compiled into sig (modules/sighurt.nix).
{ config, ... }:

{
  xdg.configFile."sighurt".source =
    config.lib.file.mkOutOfStoreSymlink "/etc/nixos/sighurt";
}
