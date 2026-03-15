{
  lib,
  stdenvNoCC,
  fetchurl,
}:

# Mole with the Go helpers (analyze, status) taken from the GitHub release
# instead of compiled locally. The shell scripts come from this source tree.
# Release version and asset hashes live in package-bin.json, which
# scripts/update-flake-hashes.sh rewrites for each release.

let
  fs = lib.fileset;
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

  treeVersion =
    let
      line = lib.findFirst (lib.hasPrefix "VERSION=") (throw "mole VERSION assignment not found") (
        lib.splitString "\n" (builtins.readFile ./mole)
      );
    in
    builtins.head (builtins.match ''VERSION="([^"]+)"'' line);
in
lib.warnIf (treeVersion != release.version)
  "mole-bin: scripts are ${treeVersion} but release binaries are ${release.version}"
  stdenvNoCC.mkDerivation
  {
    pname = "mole-bin";
    inherit (release) version;

    src = fs.toSource {
      root = ./.;
      fileset = fs.unions [
        (fs.fileFilter (f: f.hasExt "sh") ./bin)
        ./lib
        ./mole
        ./mo
      ];
    };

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

    meta = {
      description = "Deep clean and optimize your Mac (prebuilt release binaries)";
      homepage = "https://mole.fit";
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
