#!/usr/bin/env bash
# Idempotent Omarchy bootstrap: packages -> cargo -> stow -> copy-mode files -> plugins -> units -> doctor.
# Usage: omarchy-meta/install.sh [-n]   (-n = dry run, changes nothing)
# Back up first: tar czf ~/omarchy-config-backup-$(date +%F).tgz -C ~ .config/hypr .config/omarchy .config/aether
set -euo pipefail

DOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
export DOTFILES=$DOT
TOOL=$DOT/omarchy/.local/bin/omarchy-dotfiles
DRY=0
if [[ ${1:-} == -n ]]; then DRY=1; fi
N=()
if ((DRY)); then N=(-n); fi

command -v stow >/dev/null || { echo "stow is required" >&2; exit 1; }
command -v omarchy >/dev/null || { echo "omarchy not found: is this an Omarchy machine?" >&2; exit 1; }

echo "### 1/7 packages"
"$TOOL" packages "${N[@]}"

echo "### 2/7 cargo crates (omarchy-meta/cargo.txt)"
"$TOOL" cargo "${N[@]}"

echo "### 3/7 stow"
"$TOOL" stow "${N[@]}"

echo "### 4/7 copy-mode files (only installs missing; never overwrites differing live files)"
if ((DRY)); then
  "$TOOL" copy status || true
else
  "$TOOL" copy pull-missing
  "$TOOL" copy status || true
fi

echo "### 5/7 plugins"
"$TOOL" plugins "${N[@]}"

echo "### 6/7 systemd user units (omarchy-meta/units.txt)"
"$TOOL" units "${N[@]}"

echo "### 7/7 doctor"
"$TOOL" doctor || true

cat <<'MSG'

Manual follow-ups (credentials are never synced):
  - Calendar plugin: GOOGLE_WORKSPACE_CLI_CONFIG_DIR=~/.config/gws-omarchy-calendar gws auth login  (see plugin README)
  - AirPlay: pair receivers in the DoubleTake/AirPlay panel; enable avahi-daemon
  - Phone plugin: pair KDE Connect on the phone
  - Superwhisper: sign in
  - Mailbox tasks + calendar: pass needs the MAILBOX/* entries and an unlocked GPG key.
    Check with: ~/.config/omarchy/plugins/jeridf.mailbox-tasks/scripts/mbx-tasks doctor
    Then: systemctl --user start mirador-calendar-sync.service  (first run discovers the calendar)
MSG
