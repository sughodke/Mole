final: _prev: {
  mole = final.callPackage ./package.nix { };
  mole-bin = final.callPackage ./package-bin.nix { };
}
