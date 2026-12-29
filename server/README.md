# Servers

A comfortable bash and Neovim environment for Debian 13 servers and LXCs, using the same config files as the workstations.

## Use

From a workstation, as root or a user with sudo (passwords are asked for when needed):

```bash
lxc-sync -n myhost   # dry run
lxc-sync myhost      # install or update
lxc-sync me@myhost   # as a specific user
lxc-sync             # every host in server/hosts.txt
```

On the server itself, `dots-sync` pulls from GitHub and applies the changes. Nothing reaches a server until it is pushed. Set `DOTS_BRANCH=name` to use another branch.

## What is shared

| On the server | Source |
|---|---|
| `.bashrc`, `.config/bash`, `.config/nvim`, `.config/yazi`, `.config/starship.toml`, `.spell` | Same files as the workstations, symlinked |
| tmux | `server/tmux.conf`, which reads the shared `.config/tmux/common.conf` |
| Atuin | `server/atuin.toml`: local history only |
| Neovim plugin versions | `.config/nvim/nvim-pack-lock.json` |
| Pinned tools (bob, yazi, atuin, ble.sh) | `server/versions.sh` |

Existing files are moved to `~/.local/state/dots-server/backup-<time>/`.

## Per-host settings (not synced)

- `~/.bashrc.local`: extra bash settings.
- `~/.dotfiles/.config/nvim/lua/host.lua`: created with `vim.g.server = true`.
- `~/.local/state/dots-server/nvim-channel`: a bob version such as `stable`; the default is `nightly`.

If a nightly breaks, run `bob rollback`, or write `stable` to `nvim-channel` and run `dots-sync`.
