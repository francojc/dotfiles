# Arch / Omarchy core user packages: CLI utilities plus the Arch-only extras.
#
# The full list (core + heavy roles) is also available as
# lib/packages/arch.nix, used by the packages.aarch64-linux.<host>-global-tools
# flake outputs. The list is curated so Nix does not shadow Omarchy's pacman
# packages (see lib/packages/arch.nix).
#
# `calinator` comes from a flake input (github:smanookian/calinator), not
# nixpkgs, and is surfaced through `extraSpecialArgs` like `pimalaya`. It is
# the upstream-built derivation, so it cannot be added to lib/packages/arch.nix
# (that list is evaluated against nixpkgs alone for `-global-tools`).
{
  pkgs,
  calinator,
  ...
}: {
  home.packages =
    import ../../lib/packages/cli.nix pkgs
    ++ import ../../lib/packages/arch-extra.nix pkgs
    ++ [
      calinator
    ];
}
