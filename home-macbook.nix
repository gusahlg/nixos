{ ... }:

{
  # Keep the workstation shell, editor, terminal, browser, Discord TUI,
  # launcher, media, Git and tmux configuration. Desktop monitor rules,
  # gaming integrations, Roblox and Hackatime remain desktop-only.
  # qutebrowser stays the browser here; the desktop uses sig.
  imports = [ ./home/workstation.nix ./home/qutebrowser.nix ];

  # The desktop portal requires an active graphical session.
  systemd.user.targets.river-session.Unit.BindsTo = [ "graphical-session.target" ];
}
