# Pimalaya stack (Mode B) -- direct IMAP/SMTP/CardDAV/CalDAV.
# Parallel to aerc/khal/vdirsyncer.
#
# Package split:
# - himalaya (CLI): nixpkgs (2.2.1) -- already bundles zsh completion
# - himalaya-tui, cardamum, calendula, ortie: pulled from flake inputs declared in
#   the top-level flake.nix and surfaced via `extraSpecialArgs.pimalaya`.
#   Each is wrapped here with `overrideAttrs` to add a postInstall step that
#   copies its zsh completion into `share/zsh/site-functions/`. Home Manager's
#   `programs.zsh.enable = true` automatically picks them up via fpath.
{
  config,
  lib,
  pkgs,
  pimalaya,
  ...
}: let
  # Add a zsh completion file alongside the packaged binary so HM/zsh
  # autoload picks it up the same way it does for nixpkgs himalaya.
  pkgsWithCompletion = pkg: tool:
    pkg.overrideAttrs (old: {
      postInstall =
        (old.postInstall or "")
        + ''
          mkdir -p $out/share/zsh/site-functions
          $out/bin/${tool} completion zsh > $out/share/zsh/site-functions/_${tool}
        '';
    });

  cardamum = pkgsWithCompletion pimalaya.cardamum "cardamum";
  calendula = pkgsWithCompletion pimalaya.calendula "calendula";
  himalaya-tui = pkgsWithCompletion pimalaya.himalaya-tui "himalaya-tui";
  ortie = pkgsWithCompletion pimalaya.ortie "ortie";

  # Per-machine pass store for ortie's self-refreshing token; not in git.
  ortieStore = "${config.xdg.dataHome}/ortie-store";
in {
  home.packages = [
    calendula
    cardamum
    himalaya-tui
    ortie
    pkgs.himalaya
  ];

  xdg.configFile."himalaya/config.toml".source = ./himalaya.toml;
  xdg.configFile."cardamum/config.toml".source = ./cardamum.toml;
  xdg.configFile."calendula/config.toml".source = ./calendula.toml;
  xdg.configFile."ortie/config.toml".text =
    builtins.replaceStrings ["@ortieStore@"] [ortieStore] (builtins.readFile ./ortie.toml);

  # Seed the store once from the main one: same GPG recipient, plus the current
  # (still encrypted) token if there is one. Otherwise run `ortie auth get`.
  home.activation.seedOrtieStore = lib.hm.dag.entryAfter ["writeBoundary"] ''
    mainStore="${config.home.homeDirectory}/.password-store"
    if [ ! -e "${ortieStore}/.gpg-id" ] && [ -e "$mainStore/.gpg-id" ]; then
      run mkdir -p -m 700 "${ortieStore}" "${ortieStore}/ortie"
      if [ -e "$mainStore/ortie/google.gpg" ]; then
        run install -m 600 "$mainStore/ortie/google.gpg" "${ortieStore}/ortie/google.gpg"
      fi
      run install -m 600 "$mainStore/.gpg-id" "${ortieStore}/.gpg-id"
    fi
  '';
}
