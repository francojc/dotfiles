# DOTFILES

This repository contains my personal dotfiles for configuring my development environment on MacOS/ NixOS/ Omarchy Linux (Mac and VM).

For Debian servers and LXCs, see [server/README.md](server/README.md).

> [!NOTE]
> Before applying the new configurations, it's a good idea to back up your existing dotfiles. You can do this by renaming them or moving them to a backup directory.

# MacOS

## Prerequisites

Before restoring the dotfiles, ensure you have the following installed:

1. **Install Xcode Command Line Tools**:
   Open your terminal and run:

   ```bash
   xcode-select --install
   ```

2. **Install Homebrew**:
   Run the following command in your terminal:

   ```bash
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   ```

3. **Install Nix**:
   Use the following command to install Nix using the Determinate Systems installer for macOS (multi-user install):

   ```bash
   curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
   ```
   Check that your installation was successful by running:

   ```bash
   nix --version
   ```

4. **Bootstrap nix-darwin**:
   After installing Nix, you can bootstrap nix-darwin by running the following commands:

   ```bash
   mkdir -p ~/.config/nix/
   cd ~/.config/nix/
   nix  flake init -t nix-darwin
   sed -i '' "s/simple/$(scutil --get LocalHostName)/" flake.nix
   ```

   You will then need to add `nix.enable = false;` to the `~/.config/nix/flake.nix` file to allow nix-darwin to manage the Nix configuration.

   After that, you can run the following command to install nix-darwin:

   ```bash
   sudo nix run nix-darwin --extra-experimental-features "nix-command flakes" -- switch --flake ~/.config/nix
   ```

   Check to see that the installation was successful by running:

   ```bash
   type darwin-rebuild
   ```

## Restoring Dotfiles

1. Clone the repository:

   ```bash
   git clone --depth 1 https://codeberg.org/shimmy/dotfiles.git ~/.dotfiles
   ```

2. Navigate to the dotfiles directory:

   ```bash
   cd ~/.dotfiles
   ```

3. Remove any existing files that may conflict with the configurations:

   ```bash
   rm -rf ~/.zshrc ~/.zshenv ~/.zsh ~/.config/nix
   ```

4. Make sure the `flake.nix` hostname to match the system hostname:

   To find the hostname, run the following command:

   ```bash
   hostname
   ```

   > [!NOTE]
   > You can update the hostname in macOS running `sudo scutil --set LocalHostName <new-hostname>`. I've also found that running `sudo hostname -s <new-hostname>` can help in some cases.

5. Apply the configurations using the full path to the flake's directory:

   <!-- WARN: the NIXPKGS_ALLOW_UNFREE=1 is a temporary workaround to allow the installation of unfree packages. -->

   ```bash
   NIXPKGS_ALLOW_UNFREE=1 darwin-rebuild switch --flake ~/.dotfiles/.config/nix/#<yourhostname> --impure
   ```

   _Note:_ After a successful switch, you will be able to use the alias `switch` to apply the configurations in the future.

5. Use `stow` to symlink the configurations:

   ```bash
   cd ~/.dotfiles
   stow .
   ```

# NixOS

This repository supports NixOS systems with a modular configuration system and flexible desktop environment profiles that mirror the macOS setup approach.

## Available Host Configurations

This dotfiles repository includes a NixOS host example with a modular desktop environment system:

### `Mini-Rover` Host (Traditional X11 Setup)

- **Desktop Environment**: i3 (X11 window manager)
- **Applications**: Traditional Linux desktop applications
- **Features**: XRDP remote desktop support, X11 compatibility
- **Best for**: Servers, older hardware, remote access scenarios, Mac Mini 2011

> [!NOTE]
> This configuration uses a modular profile system with separate desktop environment configurations in `profiles/nixos/`

## Prerequisites

Before setting up the NixOS configuration, ensure you have the following:

1. **NixOS Installation**: A working NixOS system (minimal installation is sufficient)

2. **Flakes Support**: Enable experimental features by adding to `/etc/nixos/configuration.nix`:

   ```nix
   nix.settings.experimental-features = [ "nix-command" "flakes" ];
   ```

   Then rebuild: `sudo nixos-rebuild switch`

3. **Git**: Install Git if not already available:

   ```bash
   nix-shell -p git
   ```

## Installation Process

1. **Clone the repository**:

   ```bash
   git clone --depth 1 https://codeberg.org/shimmy/dotfiles.git ~/.dotfiles
   ```

2. **Navigate to the dotfiles directory**:

   ```bash
   cd ~/.dotfiles
   ```

3. **Choose your host configuration approach**:

   You can either use one of the existing host configurations or create a new one.

### Option A: Use Existing Host Configuration

4a. **Review available configurations**:

   - Current example: `Mini-Rover` host configuration (i3/X11 setup)
   - Desktop environment profiles available: `sway.nix` (Wayland) and `i3.nix` (X11)

5a. **Update host configuration** (optional):

   Edit `.config/nix/hosts/Mini-Rover/default.nix` to customize:

   ```bash
   nano .config/nix/hosts/Mini-Rover/default.nix
   ```

   Update the username and email:

   ```nix
   username = "yourusername";
   useremail = "your.email@example.com";
   ```

### Option B: Create New Host Configuration

4b. **Generate hardware configuration**:

   ```bash
   sudo nixos-generate-config --show-hardware-config > .config/nix/hosts/$(hostname)/hardware-configuration.nix
   ```

5b. **Create host directory and configuration**:

   ```bash
   mkdir -p .config/nix/hosts/$(hostname)
   ```

   Create `.config/nix/hosts/$(hostname)/default.nix` based on one of the existing examples.

6b. **Update the flake.nix**:

   Add your hostname to the hosts configuration in `.config/nix/flake.nix`:

   ```nix
   hosts = {
     "Macbook-Airborne" = import ./hosts/Macbook-Airborne/default.nix;
     "Mac-Minicore" = import ./hosts/Mac-Minicore/default.nix;
     "Mini-Rover" = import ./hosts/Mini-Rover/default.nix;
     "yourhostname" = import ./hosts/yourhostname/default.nix;  # Add this line
   };
   ```

## Apply Configuration

6. **Build and apply the NixOS configuration**:

   ```bash
   sudo nixos-rebuild switch --flake ~/.dotfiles/.config/nix/#yourhostname
   ```

   Replace `yourhostname` with:
   - `Mini-Rover` for the existing i3/X11 setup
   - Your custom hostname if you created a new configuration

   > [!NOTE]
   > The first build may take longer as it downloads and builds all required packages.

7. **Apply dotfiles symlinks**:

   ```bash
   cd ~/.dotfiles
   stow .
   ```

## Post-Installation

### Desktop Environment Setup

**For i3 (Mini-Rover host)**:

- i3 will be available in your display manager
- XRDP is configured for remote desktop access (port 3389)
- Traditional X11 applications are prioritized
- LightDM display manager included

**For Sway (if using sway.nix profile)**:

- Sway will be available in your display manager
- Waybar and Wofi are pre-configured
- Wayland-compatible applications and XDG portals included

### Application Management

**NixOS uses Flatpak** instead of Homebrew for GUI applications:

- Flatpak is automatically configured and enabled
- Pre-configured remotes include Flathub and Flathub Beta
- Applications are managed through the nix configuration in `modules/nixos/apps.nix`

> [!NOTE]
> The configuration now uses a modular profile system. Desktop environments are defined in `profiles/nixos/` with `sway.nix` for Wayland and `i3.nix` for X11 setups.

### Customization

**Theme Configuration**:

The system uses the theme specified in your host configuration. Available themes:

- `gruvbox` (default)
- `nightfox`
- `arthur`
- `onedark`

**Adding Packages**:

- System packages: Edit `modules/nixos/apps.nix`
- User packages: Edit appropriate files in `home/`
- Flatpak packages: Add to the packages list in `modules/nixos/apps.nix`

### Future Updates

To update your system configuration:

```bash
cd ~/.dotfiles
git pull
sudo nixos-rebuild switch --flake .config/nix/#yourhostname
```

To update packages:

```bash
cd ~/.dotfiles/.config/nix
nix flake update
sudo nixos-rebuild switch --flake ./#yourhostname
```

## Troubleshooting

**Configuration fails to build**:

- Check that your hostname matches the configuration name exactly
- Verify that hardware-configuration.nix exists and is properly formatted
- Ensure experimental features are enabled

**Missing hardware-configuration.nix**:

```bash
sudo nixos-generate-config --show-hardware-config > .config/nix/hosts/yourhostname/hardware-configuration.nix
```

**Permission issues**:

Ensure you're using `sudo` for nixos-rebuild commands and your user is in the `wheel` group.

## Key Differences from macOS Setup

- **Package Management**: Flatpak replaces Homebrew for GUI applications
- **Window Managers**: Sway (Wayland) or i3 (X11) instead of macOS window management
- **Home Directory**: `/home/username` instead of `/Users/username`
- **Build Command**: `nixos-rebuild switch` instead of `darwin-rebuild switch`
- **Modules**: Uses `nixosModules` instead of `darwinModules`

# Omarchy Linux

Omarchy-specific config lives in separate Stow packages that macOS and NixOS never link (they are in `.stow-local-ignore`):

| Path | Purpose |
|---|---|
| `omarchy/` | Shared across Omarchy machines. Stowed with `--no-folding`. |
| `omarchy-host-<hostname>/` | Per-machine files (`monitors.lua`, `shell.toml` text size). |
| `omarchy-meta/` | Not stowed. `plugins.tsv` (pinned plugin commits), `packages.*.txt`, `cargo.txt` (crates built into `~/.local/bin`), `units.txt` (systemd user units to enable), `copy.list` + `copy/` (copy-mode files), `install.sh`. |

Helper: `omarchy-dotfiles` (`omarchy/.local/bin`, linked into `~/.local/bin`). Run `omarchy-dotfiles` for usage.

## Why some files are "copy mode"

Omarchy rewrites some files with `mv tmp file`, which replaces a symlink, and it copies themes with `cp -r`, which copies symlinks verbatim and leaves them dangling in `current/theme`. Those files are real files, synced with `omarchy-dotfiles copy status|push|pull`: `.config/omarchy/shell.json`, custom themes under `.config/omarchy/themes/`, and Aether blueprints.

## Bootstrap a new Omarchy machine

1. Back up: `tar czf ~/omarchy-config-backup-$(date +%F).tgz -C ~ .config/hypr .config/omarchy .config/aether .config/chromium-flags.conf`
2. `git clone <repo> ~/.dotfiles && cd ~/.dotfiles`
3. Create `omarchy-host-$(hostname)/` if the host has its own `monitors.lua` etc. (copy and `git add` the files you want).
4. Move any live file that would collide with a tracked one aside (Stow refuses to overwrite; never use `--adopt`).
5. `omarchy-meta/install.sh -n` (dry run), then `omarchy-meta/install.sh`. It runs packages, cargo crates, Stow, missing copy-mode files, plugins, user units and `doctor`. The first run builds mirador from source (~1–2 min).
6. Re-authenticate credentialed plugins (never synced): `gws auth login` for the calendar, KDE Connect pairing, Superwhisper sign-in.
7. Enable plugins by syncing `shell.json` (`omarchy-dotfiles copy pull`) – `install.sh` only installs missing copies, so pull explicitly when you want the bar layout.

## Day-to-day

| Task | Command |
|---|---|
| Health check | `omarchy-dotfiles doctor` |
| New file Omarchy/Aether created that you want tracked | `omarchy-dotfiles capture [--host] ~/.config/...` |
| After changing bar layout or editing a theme | `omarchy-dotfiles copy status`, then `copy push`, commit |
| On another machine, get those changes | `git pull`, then `omarchy-dotfiles copy pull` (backs up the old file to `~/.local/state/omarchy-dotfiles/backups/`) |
| After `omarchy plugin update` | `omarchy-dotfiles plugins --capture`, review the diff, commit |
| Other machine: apply pinned plugin versions | `omarchy-dotfiles plugins --pin` |
| Add a plugin | `omarchy plugin add <url> --yes`, then `plugins --capture`, add deps to `omarchy-meta/packages.*.txt` |
| Update mirador | `mirador --update` (cargo install in `~/.local`) |

## Mirador dashboard

`mirador` (terminal dashboard) is installed by `omarchy-dotfiles cargo` from `omarchy-meta/cargo.txt`: there is no aarch64 package in pacman, the AUR or nixpkgs. Its config, `.config/mirador/config.toml`, is stowed. mirador writes through symlinks, so `w`, `m` and resizing keep the link. Its data (`~/.local/share/mirador`: notes, watchlist, zones, theme picks) stays per machine.

- The **Mailbox Tasks** tile is `scripts/mirador-panel` from the `jeridf.mailbox-tasks` plugin (pinned in `plugins.tsv`). The plugin command uses an absolute `/home/jeridf/...` path because mirador does not expand `~`.
- The **Agenda** reads `~/.calendars/mirador.ics`, written by `mirador-calendar-sync` (`omarchy/.local/bin`) from the vdirsyncer `mailbox_calendar` pair. The `mirador-calendar-sync.timer` user unit (in `units.txt`) runs it every 15 min. On first run it runs `vdirsyncer discover` itself.
- Both need `pass` with the `MAILBOX/*` entries and an unlocked GPG key. Neither ever prompts: a locked key shows up as a message in the tile and as a failed unit run.
- Gotcha: `systemctl --user disable` on a stowed unit **deletes the Stow symlink** (systemd treats it as a linked unit). To turn the timer off, use `systemctl --user stop` + `mask`, or run `omarchy-dotfiles stow` again before re-enabling.

Plugins' own code is never committed; `plugins.tsv` pins URL + commit. Plugin manifests declare no dependencies, so package lists are curated by hand from the plugin READMEs.

## Rollback

- Unlink: `stow -D --no-folding -d ~/.dotfiles -t ~ omarchy omarchy-host-$(hostname)`, then restore the files from the backup tarball (or `cp --remove-destination` from the repo).
- Copy-mode files: `omarchy-dotfiles copy pull` backs up first; restore from `~/.local/state/omarchy-dotfiles/backups/`.
- `git revert` the relevant commit.

## Never tracked

`gws-omarchy-calendar/` (OAuth tokens), `doubletake/credentials.json`, `mlx-omarchy/` IDs, `*.bak*`, `*-backup-*`, `*.lock`, generated `omarchy/backgrounds/`, `fcitx5/profile`, terminal font overrides (managed by `omarchy font set`), `hypr/xdph.conf` (absolute DoubleTake path).

> [!NOTE]
> The NixOS host config does not interact with these packages. If that machine becomes Omarchy, remove its Home Manager hypr/quickshell modules, then bootstrap as above.

# Debian Servers

Servers get the same bash, Neovim, yazi and starship configs through a small installer, without Nix or Stow. On the server, as the user to set up:

```bash
curl -fsSL -o /tmp/install.sh https://raw.githubusercontent.com/francojc/dotfiles/main/server/install.sh
bash /tmp/install.sh
```

To send later config changes, push to `main` and run `dots-sync` on the server. [server/README.md](server/README.md) covers what is shared, where to make each change, and updating several servers at once.
