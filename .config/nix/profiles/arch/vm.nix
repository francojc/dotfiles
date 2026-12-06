# Arch / Omarchy inside the try-omarchy VM (Omarchy-Mini).
#
# try-omarchy is a stock Omarchy guest plus one package (`try-omarchy`) that
# owns the Mac integrations: software-GL wrappers for kitty/ghostty, the 9p
# shared-folder mount, clipboard/audio/camera bridges. This profile therefore
# stays small; it only records what Home Manager needs to know about the guest.
#
# Not here, on purpose:
#   - kitty software-GL wrapper: try-omarchy installs /usr/lib/try-omarchy/bin/kitty
#     itself, and the Arch hosts do not import home/kitty.nix.
#   - sioyek portal override: already applied on every Linux host in
#     lib/packages/media.nix.
#   - Tailscale, the guest's Nix daemon: installed on the guest, not by HM.
{
  config,
  lib,
  ...
}: {
  home.sessionVariables = {
    # ~/Projects is a plain folder on the guest disk holding git clones
    # (synced via Forgejo). The try-omarchy Mac share (/mnt/mac, 9p) is
    # retired as of 2026-12-06; nothing should depend on it.
    PROJECTS_DIR = "${config.home.homeDirectory}/Projects";
  };

  # Heavy cache directories belong on the guest disk, not the shared folder.
  home.sessionVariables.XDG_CACHE_HOME = lib.mkDefault "${config.home.homeDirectory}/.cache";
}
