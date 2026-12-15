{ pkgs }:

let
  icon = ../assets/star-stable-icon.png;

  installerUrl =
    "https://launcher-release-prod.starstable.com/latest/Star%20Stable%20Online%20Setup.exe";

  # umu 1.4.0 fails to download the Steam Linux Runtime ("Digest mismatched"
  # on latest-public-beta); 1.4.4 downloads the versioned image instead.
  umuUnwrapped = pkgs.umu-launcher-unwrapped.overrideAttrs (old: rec {
    version = "1.4.4";
    src = pkgs.fetchFromGitHub {
      owner = "Open-Wine-Components";
      repo = "umu-launcher";
      tag = version;
      hash = "sha256-0KJtJd0tY8ewoaUIJ+1cIDlr7eRTWLGTpkkNMn60JIY=";
    };
    cargoDeps = pkgs.rustPlatform.fetchCargoVendor {
      inherit src;
      hash = "sha256-f9Me1dCS5GxXN4mADS6Z20M7YnX5ck3JXOXUFhM+h5o=";
    };
  });
  umu = pkgs.umu-launcher.override { umu-launcher-unwrapped = umuUnwrapped; };

  # The Star Stable installer crashes under GE-Proton10-34 (nixpkgs'
  # proton-ge-bin); GE-Proton11-9 installs and runs it.
  geProton = pkgs.fetchzip {
    url = "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/GE-Proton11-9/GE-Proton11-9-x86_64.tar.gz";
    hash = "sha256-1o3sTPdQmIOKkm6qctt9lQfDEMCsysFyVfVK4sfRpw8=";
  };

  launcher = pkgs.writeShellApplication {
    name = "star-stable";
    runtimeInputs = with pkgs; [
      umu
      coreutils
      curl
      libnotify
    ];
    text = ''
      data="''${XDG_DATA_HOME:-$HOME/.local/share}/star-stable"
      export WINEPREFIX="$data/proton"
      export PROTONPATH=${geProton}
      export GAMEID=umu-0
      export STORE=none

      install_dir="$WINEPREFIX/drive_c/Program Files/Star Stable Online"
      launcher_exe="$install_dir/Star Stable Online.exe"

      notify() {
        # Never let a missing notification daemon stop the game.
        notify-send --app-name="Star Stable" --icon=${icon} "$@" || true
      }

      # First start: umu fetches the Steam Linux Runtime, Proton creates the
      # prefix, and the official installer runs silently.
      if [ ! -f "$launcher_exe" ]; then
        notify "Installing Star Stable" \
          "This only happens the first time and takes a few minutes."
        mkdir -p "$data"
        installer="$data/StarStableSetup.exe"

        if ! curl -fL --retry 3 -o "$installer.part" "${installerUrl}"; then
          rm -f "$installer.part"
          notify --urgency=critical "Star Stable could not be installed" \
            "Downloading the installer failed. Check the internet connection and try again."
          exit 1
        fi
        mv "$installer.part" "$installer"

        umu-run "$installer" /S || true
        rm -f "$installer"

        if [ ! -f "$launcher_exe" ]; then
          notify --urgency=critical "Star Stable could not be installed" \
            "The installer did not finish. Try starting Star Stable again."
          exit 1
        fi
      fi

      # Proton brings DXVK and vkd3d-proton itself.
      cd "$install_dir"
      exec umu-run "$launcher_exe" "$@"
    '';
  };

  desktopItem = pkgs.makeDesktopItem {
    name = "star-stable";
    desktopName = "Star Stable";
    genericName = "Star Stable Online";
    comment = "Ride horses and explore Jorvik";
    icon = icon;
    exec = "${launcher}/bin/star-stable";
    terminal = false;
    categories = [ "Game" ];
    keywords = [
      "star"
      "stable"
      "sso"
      "horse"
      "game"
    ];
    extraConfig = {
      SingleMainWindow = "true";
    };
  };

  package = pkgs.symlinkJoin {
    name = "star-stable";
    paths = [
      launcher
      desktopItem
    ];
  };
in
{
  inherit desktopItem launcher package;
}
