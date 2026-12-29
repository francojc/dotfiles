# Servers

A comfortable bash and Neovim environment for Debian 13 servers and LXCs, using the same config files as the workstations.

| Task | Command | Where |
|---|---|---|
| Set up a server | `install.sh` (below) | On the server |
| Update a server | `dots-sync` | On the server |
| Set up or update several servers | `lxc-sync host...` | On a workstation |

All three run the same script and are safe to rerun. Both commands have `--help`, and `-n` for a dry run.

## Set up a server

Log in to the server as the user you want to set up, then:

```bash
sudo apt install -y curl   # if curl is missing; drop sudo when root
curl -fsSL -o /tmp/install.sh https://raw.githubusercontent.com/francojc/dotfiles/main/server/install.sh
bash /tmp/install.sh -n    # dry run
bash /tmp/install.sh       # install
exec bash -l
```

- Don't run it with `sudo bash`. The setup goes into the current user's home directory, and the script calls `sudo` itself to install packages.
- A user without `sudo` rights can run it once the packages are installed. Run it as root or a `sudo` user first.
- Don't clone the repo by hand. The script makes a partial clone in `~/.dotfiles` and refuses to run on a full one, which protects the workstations.
- Files it replaces are moved to `~/.local/state/dots-server/backup-<time>/`.

## Send config changes to servers

1. Edit and test on a workstation, then commit.
2. Push to `main` on GitHub. Servers only see what is pushed.
3. Run `dots-sync` on each server, or `lxc-sync` from a workstation.
4. Start a new shell on the server (`exec bash -l`).

Servers never update on their own.

### Where to make a change

| To change | Edit |
|---|---|
| Aliases, functions, prompt, shell behavior | `.bashrc`, `.config/bash/`, `.config/starship.toml` (shared) |
| Shell defaults for hosts without Omarchy | `.config/bash/portable.bash`, `.config/bash/inputrc` |
| Neovim settings, keymaps, plugins | `.config/nvim/` (shared) |
| Neovim on servers only | `.config/nvim/lua/core/server.lua`, or check `vim.g.server` |
| Neovim plugin versions | Update plugins on a workstation, then commit `.config/nvim/nvim-pack-lock.json` |
| yazi | `.config/yazi/` (shared) |
| tmux keys and behavior | `.config/tmux/common.conf` (shared, see below) |
| tmux status bar on servers | `server/tmux.conf` |
| Atuin on servers (local history only) | `server/atuin.toml` |
| Debian packages | `PACKAGES` in `server/install.sh` |
| bob, yazi, atuin, ble.sh versions | `server/versions.sh` (version and checksums) |
| Folders that servers check out | `CHECKOUT` in `server/install.sh` |

Shared files also run on servers, so guard anything that needs a tool servers may lack, for example `command -v duf &>/dev/null && alias df='duf'`.

`common.conf` reaches the workstations through the Nix tmux modules, so rebuild there to apply it. On Omarchy, also regenerate `.config/tmux/overrides.conf`; its header has the steps.

## Settings for one server

These files stay on the server and are never synced or overwritten:

| File | Purpose |
|---|---|
| `~/.bashrc.local` | Extra bash settings |
| `~/.config/nvim/lua/host.lua` | Neovim settings; created with `vim.g.server = true` |
| `~/.local/state/dots-server/nvim-channel` | Neovim version for bob, such as `stable` (default: `nightly`) |

## Several servers at once

`lxc-sync` runs the installer over SSH, with keys or passwords:

```bash
lxc-sync -n hermes               # dry run
lxc-sync hermes me@192.168.1.20  # these hosts
lxc-sync                         # every host in server/hosts.txt
```

## Try a branch first

```bash
DOTS_BRANCH=my-branch dots-sync   # switch this server to a pushed branch
DOTS_BRANCH=main dots-sync        # switch back
```

A server stays on its branch until you switch it. Switch back before deleting the branch on GitHub.

## Troubleshooting

- **A Neovim nightly breaks:** run `bob rollback`, or `echo stable > ~/.local/state/dots-server/nvim-channel` and then `dots-sync`.
- **Neovim plugin sync fails:** see `~/.local/state/dots-server/nvim.log`.
- **`dots-sync` can't pull:** look for local edits or commits with `git -C ~/.dotfiles status`. Words added with `zg` in Neovim are kept across updates.
- **No language server features:** servers don't install language servers. Neovim uses any it finds on `PATH`.
