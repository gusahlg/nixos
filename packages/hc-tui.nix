{
  lib,
  stdenvNoCC,
  fetchurl,
}:

let
  version = "0.1.32";

  sources = {
    x86_64-linux = {
      target = "x86_64-unknown-linux-musl";
      hash = "sha256-IF1wizoIBfIs0ckpjy4SdLp9K+S09V6v9cAmQcufi/U=";
    };
    aarch64-linux = {
      target = "aarch64-unknown-linux-musl";
      hash = "sha256-2CkBj7Dss3pmrIsWin3xuoguIQiwN8ywY3qanBSODNk=";
    };
  };

  system = stdenvNoCC.hostPlatform.system;
  source =
    sources.${system} or (throw "hc-tui: unsupported platform ${system}");
in
stdenvNoCC.mkDerivation {
  pname = "hc-tui";
  inherit version;

  src = fetchurl {
    url = "https://github.com/followcat/hc-tui/releases/download/v${version}/hc-tui-${version}-${source.target}.tar.gz";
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
    install -Dm755 unpacked/hc-tui "$out/bin/hc-tui"
    install -Dm644 unpacked/LICENSE unpacked/NOTICE -t "$out/share/licenses/hc-tui"
    install -Dm644 unpacked/README.md -t "$out/share/doc/hc-tui"
    runHook postInstall
  '';

  meta = {
    description = "Unofficial terminal UI for herdr-core (hc)";
    homepage = "https://github.com/followcat/hc-tui";
    license = lib.licenses.asl20;
    platforms = builtins.attrNames sources;
    mainProgram = "hc-tui";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
