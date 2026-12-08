{
  config,
  pkgs,
  username,
  ...
}: {
  programs = {
    # Enable some useful shells
    zsh = {
      enable = true;
      enableCompletion = true;
      # Cache compinit: only re-audit fpath once per day
      # Skips compaudit on subsequent starts (~1.3s saved per shell)
      completionInit = ''
        autoload -U compinit
        if [[ -n ''${ZDOTDIR:-$HOME}/.zcompdump(#qN.mh+24) ]]; then
          compinit
        else
          compinit -C
        fi
      '';
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;
      defaultKeymap = "viins";
      initContent = ''
        ${builtins.readFile ./aliases.zsh}
        ${builtins.readFile ./functions.zsh}
        ${builtins.readFile ./ai.zsh}
        ${builtins.readFile ./repo.zsh}
        ${builtins.readFile ./fzf.zsh}

        # Custom tool completions (not in carapace registry)
        # Wrapped in functions so zsh-defer can schedule them safely —
        # process substitutions must not be evaluated at parse time
        _comp_koan()   { source <(COMPLETE=zsh koan); }
        _comp_dauber() { command -v dauber &>/dev/null && eval "$(_DAUBER_COMPLETE=source_zsh dauber)"; }
        zsh-defer _comp_koan
        zsh-defer _comp_dauber

        bindkey '^F' autosuggest-accept # Ctrl+F to accept full suggestion
      '';
      profileExtra = ''
        # zprofile
        ulimit -n 10240 # Increase max open files

        # --- Hombrew ---
        # Brew binary (Apple Silicon)
        if [[ -f "/opt/homebrew/bin/brew" ]] then
         eval "$(/opt/homebrew/bin/brew shellenv)"
        fi

        # tirith (pkgs.tirith) if in Nix store
        # /etc/profiles/per-user/francojc/bin/tirith
        if [[ -d "${pkgs.tirith}" ]] then
          eval "$(tirith init --shell zsh)"
        fi

        # --- NPM Global Directory ---
        export NPM_CONFIG_PREFIX="${config.home.homeDirectory}/.npm-global"
        mkdir -p "$NPM_CONFIG_PREFIX"

        # --- PATH ---
        export PATH="${config.home.homeDirectory}/.bin:$PATH" # custom scripts
        export PATH="${config.home.homeDirectory}/.bun/bin:$PATH" # bun global
        export PATH="${config.home.homeDirectory}/.cargo/bin:$PATH" # rust cargo
        export PATH="${config.home.homeDirectory}/.local/bin:$PATH" # pipx python
        export PATH="${config.home.homeDirectory}/.npm-global/bin:$PATH" # npm global
        export PATH="${config.home.homeDirectory}/.orbstack/bin:$PATH" # orbstack
        export PATH="${config.home.homeDirectory}/go/bin:$PATH" # go
        export PATH="${
          if pkgs.stdenv.hostPlatform.isDarwin
          then "${config.home.homeDirectory}/Library/Application Support/bob/nvim-bin"
          else "${config.home.homeDirectory}/.local/share/bob/nvim-bin"
        }:$PATH" # bob-managed Neovim (macOS uses Application Support, not XDG)
        export PATH="/usr/local/sbin:$PATH"

        # --- ENVIRONMENT VARIABLES ---
        export EDITOR='nvim'
        export HOMEBREW_NO_ENV_HINTS=true
        export HOSTNAME=$(hostname)
        export LUA_CPATH=""
        export MANPAGER="less -R"
        export PAGER='bat'
        export USER=$(whoami)
        export VISUAL='nvim'
        export GCAL='-s 1 --iso-week-number=yes'
        export OLLAMA_HOST='100.101.38.4:11434'

        # --- CLI TOOLS ---
        export KETCH_CONFIG="${config.home.homeDirectory}/.config/ketch/config.json"

        # PI_PROVIDER / PI_MODEL are NOT config input: Pi exports them to the
        # shell commands it runs. Set the fresh-session default in
        # ~/.pi/agent/settings.json (defaultProvider / defaultModel).

        # --- PYTHON/UV CONFIGURATION ---
        # Hybrid setup: nix (base) + UV (tools) + homebrew (C libs)
        #
        # UV_PYTHON points to nix Python 3.12 for consistent tool installations
        # Ensures all UV tools use same Python version managed by nix
        export UV_PYTHON="/etc/profiles/per-user/${username}/bin/python3"
        # Set for GUI apps (like Claude Desktop with MCP servers)
        launchctl setenv UV_PYTHON "/etc/profiles/per-user/${username}/bin/python3" 2>/dev/null || true
        launchctl setenv OLLAMA_HOST "100.101.38.4:11434" 2>/dev/null || true
        [[ -n "$LLAMA_API_KEY" ]] && launchctl setenv LLAMA_API_KEY "$LLAMA_API_KEY" 2>/dev/null || true
        # --- PyPi PUBLISH --
        export UV_PUBLISH_USER="Reveal1111"
        export UV_PUBLISH_TOKEN=$PYPI_PUBLISH_TOKEN

        # --- MARKER-PDF C LIBRARY PATHS ---
        # WeasyPrint/Cairo library paths for marker-pdf DOCX/PPTX support
        # Includes both Homebrew and nix libraries
        # Note: Homebrew C libs necessary because UV-installed marker-pdf
        # cannot find nix-isolated libraries due to DYLD security on macOS
        export DYLD_FALLBACK_LIBRARY_PATH="/opt/homebrew/lib:/etc/profiles/per-user/${username}/lib:$DYLD_FALLBACK_LIBRARY_PATH"
        # Set for GUI apps
        launchctl setenv DYLD_FALLBACK_LIBRARY_PATH "/opt/homebrew/lib:/etc/profiles/per-user/${username}/lib" 2>/dev/null || true

        # --- FLATPAK INTEGRATION ---
        # Ensure Flatpak apps can find system fonts and themes
        export XDG_DATA_DIRS="/var/lib/flatpak/exports/share:${config.home.homeDirectory}/.local/share/flatpak/exports/share:/usr/share:$XDG_DATA_DIRS"

        # --- ZSH ---
        # ZSH plugins
        export ZVM_VI_INSERT_ESCAPE_BINDKEY=jj
        export ZVM_KEYTIMEOUT=1 # 1 second

        # Press 'v' in normal mode to open current file in $EDITOR

        autoload edit-command-line
        zle -N edit-command-line
        bindkey -M vicmd v edit-command-line
        export VI_MODE_SET_CURSOR=true

        function zle-keymap-select {
          if [[ $KEYMAP == vicmd ]]; then
            echo -ne '\e[2 q' # block cursor
          else
            echo -ne '\e[6 q' # beam cursor
          fi
        }
        zle -N zle-keymap-select

        # Yank to system clipboard
        function vi-yank-clipboard {
            zli vi-yank
            echo "$CUTBUFFER" | pbcopy -i
          }
        zle -N vi-yank-clipboard
        bindkey -M vicmd y vi-yank-clipboard

        # Set 'pbcopy' if not on darwin
        if [[ "$OSTYPE" != "darwin"* ]]; then
          # Check if xclip is installed
          if command -v xclip &> /dev/null; then
            alias pbcopy='xclip -selection clipboard'
          else
            echo "xclip not found. Please install it to use pbcopy."
          fi
        fi
      '';
      plugins = [
        {
          # Defer slow completions until ZLE is idle (fires after first prompt)
          # Prevents custom tool completions from blocking shell startup
          name = "zsh-defer";
          src = pkgs.zsh-defer;
          file = "share/zsh-defer/zsh-defer.plugin.zsh";
        }
      ];
      shellAliases = {
        # Flatpak aliases (similar to brew workflow)
        flat = "flatpak";
        flat-install = "flatpak install flathub";
        flat-search = "flatpak search";
        flat-list = "flatpak list";
        flat-update = "flatpak update";
        flat-remove = "flatpak uninstall";
        flat-info = "flatpak info";
      };
    };

    # Enable some useful tools
    fzf = {
      enable = true;
      enableZshIntegration = true;
      historyWidget.command = ""; # avoid conflict with atuin
    };
    atuin = {
      enable = true;
      enableZshIntegration = true;
      flags = [
        "--disable-up-arrow" # Disable up arrow to search history, conflicts with zsh-autosuggestions
      ];
    };
    carapace = {
      enable = true; # covers 1000+ standard tools; custom tools handled via zsh-defer
      enableZshIntegration = true;
    };
    direnv = {
      enable = true;
      enableZshIntegration = true;
      nix-direnv.enable = true;
    };
    eza = {
      enable = true;
      enableZshIntegration = true;
    };
    starship = {
      enable = true;
      enableZshIntegration = true;
    };
    zoxide = {
      enable = true;
      enableZshIntegration = true;
    };
  };
}
