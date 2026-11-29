{
  description = "sighurt NixOS system";

  nixConfig = {
    extra-substituters = [ "https://cache.nixos-cuda.org" ];
    extra-trusted-public-keys = [
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Keep the Apple Silicon host on the nixpkgs revision tested by the
    # corresponding nixos-apple-silicon release. This avoids changing the
    # package set used by the existing x86_64 hosts.
    nixpkgs-asahi.url =
      "github:NixOS/nixpkgs/e2587caef70cea85dd97d7daab492899902dbf5d";

    apple-silicon = {
      url = "github:nix-community/nixos-apple-silicon/release-2026-07-30";
      inputs.nixpkgs.follows = "nixpkgs-asahi";
    };

    home-manager = {
      # Track unstable alongside nixpkgs, including fish completion support.
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager-asahi = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-asahi";
    };

    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "";
      inputs.home-manager.follows = "";
    };

    concord.url = "github:chojs23/concord";

    # Keep the window-manager implementation pinned independently from this
    # system configuration. The lock file records the exact source revision.
    gharialSrc = {
      url = "github:gusahlg/gharial/828b131d7acd2d830cc8a48ec365aedb4d1f3506";
      flake = false;
    };

    # Meander is the low-level Wayland UI toolkit used by the local bar.
    meanderSrc = {
      url = "github:gusahlg/meander/459767a84641002f1be81ede102e6782efa71f48";
      flake = false;
    };

    # Sighurt, the browser bound to Super+T. Track main; flake.lock pins the commit.
    sighurtSrc = {
      url = "github:gusahlg/sighurt/main";
      flake = false;
    };

    # Minecraft Bedrock keeps the newer nixpkgs required by its steam-run.
    bedrock-on-linux.url = "github:Wyze3306/BedrockOnLinux";

    playit-nixos-module.url = "github:pedorich-n/playit-nixos-module";
  };

  outputs = { self, nixpkgs, nixpkgs-asahi, apple-silicon, home-manager, home-manager-asahi, impermanence, gharialSrc, meanderSrc, sighurtSrc, playit-nixos-module, bedrock-on-linux, ... }@inputs:
  let
    system = "x86_64-linux";
    # Upstream concord's btls-sys/boring-sys build script runs `git init`, but
    # git is not in its nativeBuildInputs, so the sandboxed build fails.
    concordUpstream = inputs.concord;
    concord = concordUpstream // {
      packages = concordUpstream.packages // {
        ${system} = concordUpstream.packages.${system} // {
          default = concordUpstream.packages.${system}.default.override (args:
            let
              craneLib = args.craneLib;
              addGit = a: a // {
                nativeBuildInputs = (a.nativeBuildInputs or [ ]) ++ [ pkgs.git ];
              };
            in {
              craneLib = craneLib // {
                buildDepsOnly = a: craneLib.buildDepsOnly (addGit a);
                buildPackage = a: craneLib.buildPackage (addGit a);
              };
            });
        };
      };
    };
    pkgs = import nixpkgs {
      inherit system;
      # No custom cudaCapabilities: it would make every CUDA package miss
      # cache.nixos-cuda.org. See modules/distributed-gpu.nix.
      config.allowUnfree = true;
    };
  in
  {
    packages.${system} = {
      llama-cpp-cuda-rpc =
        import ./packages/llama-cpp-cuda-rpc.nix { inherit pkgs; };
      pwc-update = import ./scripts/pwc-update.nix { inherit pkgs; };
    };

    # Manual llama.cpp checkout builds (the checklist cmake path) on NixOS.
    devShells.${system}.llama-cpp = pkgs.mkShell.override {
      stdenv = pkgs.cudaPackages.backendStdenv;
    } {
      packages = with pkgs; [
        cmake
        ninja
        git
        pkg-config
        gnumake
        cudaPackages.cuda_nvcc
        cudaPackages.cudatoolkit
        cudaPackages.cuda_cudart
        cudaPackages.libcublas
      ];
      shellHook = ''
        export CUDA_PATH=${pkgs.cudaPackages.cudatoolkit}
        echo "CUDA+RPC llama.cpp shell. From a llama.cpp checkout:"
        echo "  cmake -B build -DGGML_CUDA=ON -DGGML_RPC=ON"
        echo "  cmake --build build -j"
      '';
    };

    nixosConfigurations.sighurt = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";

      specialArgs = { inherit concord gharialSrc meanderSrc sighurtSrc; };

      modules = [
        impermanence.nixosModules.impermanence
        ./hosts/desktop/configuration.nix

        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "backup";
          home-manager.users.gusahlg = import ./home.nix;
        }
      ];
    };

    nixosConfigurations.sighurt-server = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";

      modules = [
        playit-nixos-module.nixosModules.default
        ./hosts/server/configuration.nix
      ];
    };
    nixosConfigurations.louise = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit concord home-manager bedrock-on-linux; };
      modules = [ ./hosts/louise/configuration.nix ];
    };

    nixosConfigurations.macbook = nixpkgs-asahi.lib.nixosSystem {
      system = "aarch64-linux";

      specialArgs = { inherit concord gharialSrc meanderSrc; };

      modules = [
        apple-silicon.nixosModules.apple-silicon-support
        ./hosts/macbook/configuration.nix

        home-manager-asahi.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "backup";
          home-manager.users.gusahlg = import ./home-macbook.nix;
        }
      ];
    };
  };
}
