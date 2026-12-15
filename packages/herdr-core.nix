{
  lib,
  stdenvNoCC,
  fetchurl,
}:

let
  version = "0.1.23";

  sources = {
    x86_64-linux = {
      target = "linux-x86_64";
      hash = "sha256-wneaGD2NrlGD4Io0krf8sk6V1domOGQoNlqISpwCBm0=";
    };
    aarch64-linux = {
      target = "linux-aarch64";
      hash = "sha256-fqLUo+0dW4uTMx9yZmqr9uIZ3HPBeRqEq0/0pu+TSD0=";
    };
  };

  system = stdenvNoCC.hostPlatform.system;
  source =
    sources.${system} or (throw "herdr-core: unsupported platform ${system}");
in
stdenvNoCC.mkDerivation {
  pname = "herdr-core";
  inherit version;

  src = fetchurl {
    url = "https://releases.herdr.dev/core/${version}/herdr-core-${source.target}.tar.gz";
    inherit (source) hash;
  };

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  dontPatchELF = true;

  installPhase = ''
    runHook preInstall
    mkdir -p unpacked
    tar -xzf "$src" -C unpacked
    install -Dm755 unpacked/herdr-core "$out/bin/herdr-core"
    ln -s herdr-core "$out/bin/hc"
    install -Dm644 unpacked/LICENSE unpacked/THIRD-PARTY-NOTICES -t "$out/share/licenses/herdr-core"
    runHook postInstall
  '';

  meta = {
    description = "Persistent terminal and coding agent backend for Herdr";
    homepage = "https://github.com/herdrdev/herdr-core";
    license = with lib.licenses; [
      asl20
      mit
    ];
    platforms = builtins.attrNames sources;
    mainProgram = "hc";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
