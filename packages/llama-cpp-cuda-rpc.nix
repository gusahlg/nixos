{ pkgs }:

# llama.cpp with CUDA inference and the experimental RPC worker/client.
# Both GPU hosts must use this same derivation so the RPC protocol matches.
#
# The RPC variant is not on any binary cache, so it is always built locally.
# Compile CUDA kernels only for our two cards (RTX 3070 = sm_86,
# RTX 4060 = sm_89) to keep that build short. This is scoped to this package
# on purpose: a global nixpkgs.config.cudaCapabilities would make every other
# CUDA package miss the cache too.
let
  cudaArchitectures = "86;89";
  llamaCpp = pkgs.llama-cpp.override {
    cudaSupport = true;
    rpcSupport = true;
  };
in
llamaCpp.overrideAttrs (old: {
  cmakeFlags =
    builtins.filter (f: !(pkgs.lib.hasPrefix "-DCMAKE_CUDA_ARCHITECTURES" f)) (old.cmakeFlags or [ ])
    ++ [ "-DCMAKE_CUDA_ARCHITECTURES:STRING=${cudaArchitectures}" ];

  postInstall = (old.postInstall or "") + ''
    # Recent releases install ggml-rpc-server directly. Preserve the actual
    # executable under our stable name before replacing either alias.
    if [ ! -x "$out/bin/llama-rpc-server" ]; then
      for candidate in ggml-rpc-server rpc-server; do
        if [ -x "$out/bin/$candidate" ]; then
          cp -L "$out/bin/$candidate" "$out/bin/llama-rpc-server"
          break
        fi
      done
    fi

    if [ ! -x "$out/bin/llama-rpc-server" ]; then
      echo "llama.cpp RPC worker executable was not installed" >&2
      exit 1
    fi

    ln -sfn llama-rpc-server "$out/bin/rpc-server"
    ln -sfn llama-rpc-server "$out/bin/ggml-rpc-server"
  '';
})
