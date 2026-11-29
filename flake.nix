{
  description = "Mole (tw93/Mole) packaged with its prebuilt release binaries";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    # Upstream source at the release tag. Rewritten by scripts/update.sh.
    mole-src = {
      url = "github:tw93/Mole/V1.75.0";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      mole-src,
    }:
    let
      inherit (nixpkgs) lib;
      systems = [
        "aarch64-darwin"
        "x86_64-darwin"
      ];
      forAll = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAll (pkgs: rec {
        mole-bin = pkgs.callPackage ./package-bin.nix { src = mole-src; };
        default = mole-bin;
      });

      overlays.default = final: _prev: {
        mole-bin = final.callPackage ./package-bin.nix { src = mole-src; };
      };
    };
}
