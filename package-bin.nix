{
  lib,
  stdenvNoCC,
  fetchurl,
  src,
}:

# Mole with the Go helpers (analyze, status) taken from the GitHub release
# instead of compiled locally. The shell scripts come from `src`, the upstream
# tree at the same release tag. Version and asset hashes live in
# package-bin.json, which scripts/update.sh rewrites for each release.

let
  release = lib.importJSON ./package-bin.json;
  inherit (stdenvNoCC.hostPlatform) system;

  arch =
    {
      aarch64-darwin = "arm64";
      x86_64-darwin = "amd64";
    }
    .${system} or (throw "mole-bin: unsupported system ${system}");

  fetchHelper =
    name:
    let
      asset = "${name}-darwin-${arch}";
    in
    fetchurl {
      url = "https://github.com/tw93/Mole/releases/download/V${release.version}/${asset}";
      hash = release.hashes.${asset};
    };

  srcVersion =
    let
      line = lib.findFirst (lib.hasPrefix "VERSION=") (throw "mole VERSION assignment not found") (
        lib.splitString "\n" (builtins.readFile "${src}/mole")
      );
    in
    builtins.head (builtins.match ''VERSION="([^"]+)"'' line);
in
assert lib.assertMsg (srcVersion == release.version)
  "mole-bin: source is ${srcVersion} but package-bin.json is ${release.version}; run scripts/update.sh";
stdenvNoCC.mkDerivation {
  pname = "mole-bin";
  inherit (release) version;
  inherit src;

  dontConfigure = true;
  dontBuild = true;
  # Mole depends on macOS Bash 3.2 and BSD tools at runtime.
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/share/mole/bin $out/share/mole/lib

    install -m755 ${fetchHelper "analyze"} $out/share/mole/bin/analyze-go
    install -m755 ${fetchHelper "status"} $out/share/mole/bin/status-go

    cp -r bin/*.sh $out/share/mole/bin/
    cp -r lib/* $out/share/mole/lib/
    cp mole mo $out/share/mole/
    chmod +x $out/share/mole/mole $out/share/mole/mo $out/share/mole/bin/*.sh

    # Pin SCRIPT_DIR so mole finds its lib and bin resources however it is invoked
    substituteInPlace $out/share/mole/mole \
      --replace-fail 'SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"' "SCRIPT_DIR=\"$out/share/mole\""

    ln -s $out/share/mole/mole $out/bin/mole
    ln -s $out/share/mole/mo $out/bin/mo

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    test -x $out/share/mole/bin/analyze-go
    test -x $out/share/mole/bin/status-go
    grep -q 'SCRIPT_DIR="'"$out"'/share/mole"' $out/share/mole/mole
    runHook postInstallCheck
  '';

  meta = {
    description = "Deep clean and optimize your Mac (prebuilt release binaries)";
    homepage = "https://github.com/tw93/Mole";
    license = lib.licenses.gpl3Only;
    sourceProvenance = with lib.sourceTypes; [
      fromSource
      binaryNativeCode
    ];
    platforms = [
      "aarch64-darwin"
      "x86_64-darwin"
    ];
    mainProgram = "mole";
  };
}
