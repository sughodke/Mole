# mole-bin (Nix)

A Nix flake for [tw93/Mole](https://github.com/tw93/Mole) that uses the
prebuilt `analyze` and `status` binaries from each GitHub release instead of
compiling them. The shell scripts come from upstream's source at the same tag.

This branch contains only the packaging. Every Monday a GitHub Actions job
(`.github/workflows/update.yml`) moves it to upstream's latest release, checks
that it builds, and pushes the new hashes. Run it any time from the Actions tab.

## Install

```sh
nix profile add github:sughodke/Mole/nix-release#mole-bin
nix profile upgrade mole-bin   # later, to pick up new releases
```

## Update by hand

```sh
scripts/update.sh            # latest release
scripts/update.sh 1.75.0     # a specific release
nix build .#mole-bin && ./result/bin/mo --version
```

Supported: `x86_64-darwin`, `aarch64-darwin`. License: GPL-3.0 (same as Mole).
