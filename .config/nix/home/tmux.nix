{
  pkgs,
  lib,
  theme,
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
      ${builtins.readFile ../../tmux/common.conf}
      # Workstation-only popups
      # Obsidian vault popup which opens `~/Projects/obsidian/notes/weekly/{current_week_number}.md` in Neovim
      bind-key o display-popup -w 80% -h 60% -d ~/Projects/obsidian/notes -T "Obsidian Daily Note" -E "nvim ~/Projects/obsidian/notes/plan/weekly/$(date +'%Y-W%V').md"

      # Floating calendar popup
      bind-key c display-popup -w 60% -h 40% -T "Calendar" -k "gcal -K .."

      # Jump to Pi agents awaiting attention
      bind-key N run-shell 'pi-waiting --last'
      bind-key C-n display-popup -w 90% -h 70% -T "Awaiting Pi agents" -E 'pi-waiting'

      # -------------------------------------------------
      # THEMING (using centralized theme)
      # -------------------------------------------------

      # Status bar

      set -g status 2
      set -g status-format[1] ""

      set -g status-position top # top/bottom
      set -g status-style bg=default,fg='#e8e6e1'
      set -g status-justify left

      # Status bar configuration with theme colors
      set -g status-left '#[fg=${theme.colors.accent},bg=default]   #S #[fg=${theme.colors.yellow},bg=default] ▌  '
      set -g status-left-length 50

      # Window status format with theme colors
      set -g window-status-format '#[fg=${theme.colors.fg3},bg=default] #I #[fg=${theme.colors.fg3},bg=default]#W'
      set -g window-status-current-format '#[fg=${theme.colors.yellow},bg=default] #I #[fg=${theme.colors.yellow}]#W'

      # Right side with theme colors
      set -g status-right '#{?client_prefix,PREFIX ,}#{?window_zoomed_flag,ZOOM, }#[fg=${theme.colors.bright_red}]▌   #P #[fg=${theme.colors.accent}]▌   #h #[fg=${theme.colors.green}]▌ %H:%M #[fg=${theme.colors.yellow}]▌ #(~/.config/tmux/tmux-weather.sh) '
      set -g status-right-length 110
      set -g status-interval 60

      # Pane border colors
      set -g pane-border-lines single
      set -g pane-border-style fg='${theme.colors.bg3}'
      set -g pane-active-border-style fg='${theme.colors.accent}'

      # Message colors
      set -g message-style bg='${theme.colors.accent}',fg='${theme.colors.bg0}'
      set -g message-command-style bg='${theme.colors.yellow}',fg='${theme.colors.bg0}'

      # Window status activity colors
      set -g window-status-activity-style bg='${theme.colors.yellow}',fg='${theme.colors.bg0}'
    '';

    plugins = with pkgs.tmuxPlugins; [
      fzf-tmux-url
      vim-tmux-navigator
      yank
    ];
  };

  # Cached weather script for the status bar.
  xdg.configFile."tmux/tmux-weather.sh" = {
    source = ./tmux-weather.sh;
    executable = true;
  };

  # Pi awaiting-agent switcher.
  home.file.".local/bin/pi-waiting" = {
    source = ./scripts/pi-waiting;
    executable = true;
  };
}
