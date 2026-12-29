#!/usr/bin/env bash
# Set up or update the shell and Neovim environment on a Debian server.
# Safe to rerun; linked as `dots-sync` on each server. See server/README.md.
set -euo pipefail

DOT=$HOME/.dotfiles
REPO=${DOTS_REPO:-https://github.com/francojc/dotfiles.git}
BRANCH=${DOTS_BRANCH:-}
BIN=$HOME/.local/bin
OPT=$HOME/.local/opt
SHARE=$HOME/.local/share
STATE=$HOME/.local/state/dots-server
BACKUP=$STATE/backup-$(date +%Y%m%d-%H%M%S)
CHECKOUT=(server .spell .config/bash .config/nvim .config/tmux .config/yazi)
PACKAGES=(
  bash-completion bat ca-certificates curl eza fd-find file fzf gawk git jq
  lazygit less procps ripgrep starship tmux tree unzip xz-utils zoxide
)
DRY=0
PULL=1
WARNINGS=()

say() { printf '\033[1m==> %s\033[0m\n' "$*"; }
warn() { WARNINGS+=("$*"); printf 'warning: %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }
run() { if ((DRY)); then printf 'would run: %s\n' "$*"; else "$@"; fi; }
as_root() {
  if ((EUID == 0)); then
    run "$@"
  else
    ((DRY)) || command -v sudo >/dev/null || die "packages are missing and sudo is not installed; connect as root once"
    run sudo "$@"
  fi
}

usage() {
  cat <<'EOF'
Usage: dots-sync [options]

Update this server's shell and Neovim setup: pull the dotfiles from GitHub,
then apply packages, config links, pinned tools, Neovim and its plugins.
Safe to rerun. Files it replaces are backed up first.

Options:
  -n, --dry-run  Print what would change, without changing anything
      --no-pull  Apply the current checkout without pulling
  -h, --help     Show this help

Environment:
  DOTS_BRANCH    Switch to this branch (default: stay on the current one)
  DOTS_REPO      Repository to clone on first install

Per-host files (never synced):
  ~/.bashrc.local                            Extra bash settings
  ~/.config/nvim/lua/host.lua                Neovim settings
  ~/.local/state/dots-server/nvim-channel    Neovim version (default: nightly)

Backups and logs: ~/.local/state/dots-server/
EOF
}

install_packages() {
  local missing=() p
  for p in "${PACKAGES[@]}"; do
    [[ $(dpkg-query -W -f '${db:Status-Status}' "$p" 2>/dev/null) == installed ]] || missing+=("$p")
  done
  ((${#missing[@]})) || return 0
  say "Installing packages: ${missing[*]}"
  as_root apt-get update -qq
  as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "${missing[@]}"
}

update_checkout() {
  if [[ ! -e $DOT ]]; then
    say "Cloning $REPO"
    run git clone -q --filter=blob:none --sparse ${BRANCH:+--branch "$BRANCH"} "$REPO" "$DOT"
    run git -C "$DOT" sparse-checkout set "${CHECKOUT[@]}"
    return
  fi
  git -C "$DOT" rev-parse --git-dir >/dev/null 2>&1 || die "$DOT exists but is not a Git checkout"
  # Never shrink a full checkout (a workstation) to the server subset.
  [[ $(git -C "$DOT" config core.sparseCheckout) == true ]] || die "$DOT is a full checkout; this script is for servers"
  say "Updating $DOT"
  # The laptop owns the lockfile; Neovim may rewrite it here.
  run git -C "$DOT" checkout -q -- .config/nvim/nvim-pack-lock.json
  if [[ -n $BRANCH && $(git -C "$DOT" branch --show-current) != "$BRANCH" ]]; then
    run git -C "$DOT" fetch -q origin
    run git -C "$DOT" switch -q "$BRANCH"
  fi
  run git -C "$DOT" pull -q --no-rebase --ff-only --autostash
  run git -C "$DOT" sparse-checkout set "${CHECKOUT[@]}"
}

# link SOURCE TARGET: symlink, moving anything already there to $BACKUP.
link() {
  [[ $(readlink "$2" || true) == "$1" ]] && return 0
  if [[ -e $2 || -L $2 ]]; then
    local saved=$BACKUP/${2#"$HOME"/}
    echo "backing up $2 to $saved"
    run mkdir -p "$(dirname "$saved")"
    run mv "$2" "$saved"
  fi
  run mkdir -p "$(dirname "$2")"
  run ln -s "$1" "$2"
}

link_configs() {
  say "Linking configs"
  local f
  for f in .bashrc .bash_profile .spell .config/bash .config/nvim .config/yazi .config/starship.toml; do
    link "$DOT/$f" "$HOME/$f"
  done
  link "$DOT/server/tmux.conf" "$HOME/.config/tmux/tmux.conf"
  link "$DOT/server/atuin.toml" "$HOME/.config/atuin/config.toml"
  link "$DOT/server/bob.toml" "$HOME/.config/bob/config.toml"
  link "$DOT/server/install.sh" "$BIN/dots-sync"
  link /usr/bin/batcat "$BIN/bat"
  link /usr/bin/fdfind "$BIN/fd"
}

# Per-host files: created once, never synced or overwritten.
host_files() {
  local host_lua=$DOT/.config/nvim/lua/host.lua
  if [[ ! -e $host_lua ]]; then
    if ((DRY)); then
      echo "would create: $host_lua"
    else
      printf '%s\n' '-- Per-host Neovim settings (not synced).' 'vim.g.server = true' >"$host_lua"
    fi
  fi
}

# fetch NAME VERSION URL SHA256: unpack into $OPT/NAME-VERSION.
# Returns 1 when that version is already installed.
fetch() {
  local name=$1 version=$2 url=$3 sha=$4 dest=$OPT/$1-$2 tmp
  [[ -e $dest ]] && return 1
  say "Installing $name $version"
  if ((DRY)); then
    echo "would download: $url"
    return 1
  fi
  tmp=$(mktemp -d)
  curl -fsSL --retry 3 -o "$tmp/archive" "$url"
  echo "$sha  $tmp/archive" | sha256sum -c --quiet - || die "$name: checksum mismatch"
  mkdir "$tmp/out"
  case $url in
    *.zip) unzip -q "$tmp/archive" -d "$tmp/out" ;;
    *) tar -xf "$tmp/archive" -C "$tmp/out" ;;
  esac
  mkdir -p "$OPT"
  mv "$tmp/out" "$dest"
  rm -r "$tmp"
}

install_tools() {
  local gh=https://github.com
  if fetch bob "$BOB_VERSION" "$gh/MordechaiHadad/bob/releases/download/$BOB_VERSION/$BOB_ASSET.zip" "$BOB_SHA"; then
    install -D -m 755 "$(find "$OPT/bob-$BOB_VERSION" -type f -name bob)" "$BIN/bob"
  fi
  if fetch yazi "$YAZI_VERSION" "$gh/sxyazi/yazi/releases/download/$YAZI_VERSION/$YAZI_ASSET.zip" "$YAZI_SHA"; then
    install -D -m 755 -t "$BIN" "$OPT/yazi-$YAZI_VERSION/$YAZI_ASSET/yazi" "$OPT/yazi-$YAZI_VERSION/$YAZI_ASSET/ya"
  fi
  if fetch atuin "$ATUIN_VERSION" "$gh/atuinsh/atuin/releases/download/$ATUIN_VERSION/$ATUIN_ASSET.tar.gz" "$ATUIN_SHA"; then
    install -D -m 755 "$(find "$OPT/atuin-$ATUIN_VERSION" -type f -name atuin)" "$BIN/atuin"
  fi
  if fetch blesh "$BLESH_VERSION" "$gh/akinomyoga/ble.sh/releases/download/nightly/ble-nightly-$BLESH_VERSION.tar.xz" "$BLESH_SHA"; then
    bash "$(find "$OPT/blesh-$BLESH_VERSION" -maxdepth 2 -name ble.sh)" --install "$SHARE" >/dev/null
  fi

  local nav=$SHARE/tmux/plugins/vim-tmux-navigator
  if [[ $(git -C "$nav" rev-parse HEAD 2>/dev/null) != "$TMUX_NAVIGATOR_REV" ]]; then
    say "Installing vim-tmux-navigator"
    [[ -d $nav ]] || run git clone -q "$gh/christoomey/vim-tmux-navigator" "$nav"
    run git -C "$nav" fetch -q origin
    run git -C "$nav" checkout -q "$TMUX_NAVIGATOR_REV"
  fi
}

# A Neovim problem must not block shell updates, so failures here only warn.
install_neovim() {
  local channel=nightly nvim=$SHARE/bob/nvim-bin/nvim log=$STATE/nvim.log
  [[ -r $STATE/nvim-channel ]] && channel=$(<"$STATE/nvim-channel")
  say "Installing or updating Neovim ($channel) and plugins"
  if ((DRY)); then
    echo "would run: bob use $channel, then sync plugins to nvim-pack-lock.json"
    return 0
  fi
  mkdir -p "$STATE"
  "$BIN/bob" use "$channel" || warn "bob could not install Neovim $channel; keeping the current version"
  if [[ ! -x $nvim ]]; then
    warn "Neovim is not installed"
    return 0
  fi
  # The first start installs plugins; the update moves them to the locked revisions.
  if ! timeout 900 "$nvim" --headless \
    "+lua local ok, err = pcall(vim.pack.update, nil, { target = 'lockfile', force = true }); if not ok then io.stderr:write(err); vim.cmd('cquit 1') end" \
    +qa >"$log" 2>&1; then
    warn "Neovim plugin sync failed; see $log"
  fi
}

main() {
  while (($#)); do
    case $1 in
      -h | --help) usage; return 0 ;;
      -n | --dry-run) DRY=1 ;;
      --no-pull) PULL=0 ;;
      *) die "unknown option: $1 (try --help)" ;;
    esac
    shift
  done
  [[ -r /etc/debian_version ]] || die "this installer supports Debian only"

  install_packages
  if ((PULL)); then
    update_checkout
    if ((DRY)); then
      [[ -r $DOT/server/versions.sh ]] || { echo "(first run: remaining steps need the clone)"; return 0; }
    else
      # Continue with the version just pulled.
      exec bash "$DOT/server/install.sh" --no-pull
    fi
  fi

  # shellcheck source=versions.sh
  source "$DOT/server/versions.sh"
  link_configs
  host_files
  install_tools
  install_neovim

  if ((${#WARNINGS[@]})); then
    say "Finished with warnings"
    printf '  - %s\n' "${WARNINGS[@]}"
    exit 1
  fi
  say "Done. Start a new shell to pick up changes."
}

# Bash parses all of main before running it, so replacing this file mid-run is
# safe, and stdin stays free when the script arrives through `bash -s`.
main "$@" </dev/null
