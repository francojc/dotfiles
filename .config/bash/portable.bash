# --- PORTABLE BASE: stands in for omarchy.bash on non-Omarchy hosts ---
# Sourced from ~/.bashrc (interactive shells only). Every tool is optional.

shopt -s histappend
HISTCONTROL=ignoreboth
HISTSIZE=32768
HISTFILESIZE=$HISTSIZE

_path_front "$HOME/.local/bin"
_pin_bob_nvim

if command -v nvim &>/dev/null; then
  export EDITOR=nvim VISUAL=nvim SUDO_EDITOR=nvim
fi

[[ -z ${BASH_COMPLETION_VERSINFO-} && -r /usr/share/bash-completion/bash_completion ]] &&
  source /usr/share/bash-completion/bash_completion

command -v mise &>/dev/null && eval "$(mise activate bash --shims)"
[[ ${TERM-} != dumb ]] && command -v starship &>/dev/null && eval "$(starship init bash --print-full-init)"
command -v zoxide &>/dev/null && eval "$(zoxide init bash)"

# Ctrl-T and Alt-C (atuin takes Ctrl-R later). fzf's own script also works under
# ble.sh; ble's fzf integration can't locate Debian's files.
command -v fzf &>/dev/null && eval "$(fzf --bash)"
