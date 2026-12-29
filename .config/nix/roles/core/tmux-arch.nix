# Arch / Omarchy-adjusted tmux configuration.
#
# This is the Arch counterpart to home/tmux.nix. Omarchy themes the *running*
# tmux server at runtime via `omarchy-theme-set-tmux` (it pushes theme env vars
# and `window-style`/`cursor-colour` with `tmux set-option`, and writes OSC
# sequences into panes). It does not rewrite ~/.config/tmux/tmux.conf. To avoid
# fighting that runtime theming, this module keeps the keybindings, plugins and
# non-color settings but drops the THEMING block and the themed status bar.
#
# Note: `omarchy refresh tmux` *does* overwrite ~/.config/tmux/tmux.conf with
# Omarchy's default, which would replace this Home Manager symlink. Do not run
# it while this module manages tmux.
{
  lib,
  pkgs,
  ...
}: {
  programs.tmux = {
    enable = true;
    terminal = "tmux-256color";
    historyLimit = 100000;
    keyMode = "vi";
    baseIndex = 1;
    mouse = true;
    prefix = "C-a";

    extraConfig = ''
      # Shared with servers (see server/): .config/tmux/common.conf
      ${builtins.readFile ../../../tmux/common.conf}
      # Workstation-only popups
      # Obsidian vault popup which opens `~/Projects/obsidian/notes/plan/daily/{current_date}.md` in Neovim
      bind-key o display-popup -w 80% -h 60% -d ~/Projects/obsidian/notes -T "Obsidian Daily Note" -E "nvim ~/Projects/obsidian/notes/plan/daily/$(date +'%Y-%m-%d').md"

      # Floating calendar popup
      bind-key c display-popup -w 60% -h 40% -T "Calendar" -k "gcal -K .."

      # Jump to Pi agents awaiting attention
      bind-key N run-shell 'pi-waiting --last'
      bind-key C-n display-popup -w 90% -h 70% -T "Awaiting Pi agents" -E 'pi-waiting'

      # -------------------------------------------------
      # THEME (basic)
      # -------------------------------------------------

      # Status bar

      set -g status 2
      set -g status-format[1] ""

      set -g status-position top
      set -g status-justify left
      set -g status-style bg=default,fg=default

      set -g status-left '   #S  ▌  '
      set -g status-left-length 40
      set -g window-status-current-format ' #I:#W#F '

      set -g status-right '#{?client_prefix,PREFIX ,}#{?window_zoomed_flag,ZOOM, } ▌   #P ▌   #h ▌ %H:%M '
      set -g status-right-length 110

      # Pane border colors
      set -g pane-border-lines single
    '';

    plugins = with pkgs.tmuxPlugins; [
      fzf-tmux-url
      vim-tmux-navigator
      yank
    ];
  };

  # Runtime dependencies for the tmux plugins above. Omarchy ships fzf and
  # wl-clipboard, but declaring them keeps the module self-contained.
  home.packages = with pkgs; [
    fzf
    wl-clipboard
  ];

  # Pi awaiting-agent switcher.
  home.file.".local/bin/pi-waiting" = {
    source = ../../home/scripts/pi-waiting;
    executable = true;
  };
}
