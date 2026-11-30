# Plan: Manage Omarchy configs, plugins and themes via dotfiles

## Context

- Dotfiles repo (`~/.dotfiles`) is GNU Stow based. Repo root is the package; `~/.config/X` symlinks to `../.dotfiles/.config/X`. Targets: 2 macOS, 1 NixOS, 2 Omarchy.
- Omarchy-only config lives untracked in `~/.config` (hypr Lua, `omarchy/` shell config, plugins, custom theme, terminal configs).
- `.config/hypr` is ignored in both `.gitignore` and `.stow-local-ignore` (NixOS Home Manager owns it). It must not be un-ignored.
- Goals: (1) capture Omarchy-specific configs, (2) sync plugin installs + dependencies + plugin configs, (3) sync custom theme edits, (4) never break a working machine.
- Chosen approach (from earlier discussion): **separate Stow package(s), `--no-folding`**, plus a small bootstrap/sync layer for things Stow can't do (plugin installs, packages).

## Inventory (this machine: `Omarchy-Air`)

| Item | Path | Treatment |
|---|---|---|
| Hypr Lua overrides | `~/.config/hypr/{input,bindings,looknfeel,autostart,hyprland,omacontrol}.lua`, `hyprsunset.conf`, `xdph.conf` | Track (after diffing vs Omarchy defaults) |
| Monitors | `hypr/monitors.lua` | Per-host package |
| Shell settings | `omarchy/shell.json` (600; machine-written; contains plugin settings inline + calendar IDs), `shell.toml`, `tableau.toml` | Track `shell.toml`, `tableau.toml`; `shell.json` is a risk (see Blockers) |
| Menu/hook ext. | `omarchy/{extensions,hooks}` | Track if differs from defaults |
| Plugin state files | `calendar-sync.json`, `omacontrol.json` (contains read-news state: noisy) | `calendar-sync.json` track; `omacontrol.json` decide |
| Custom theme | `omarchy/themes/magestic-storm/` (`colors.toml`, `icons.theme`, `backgrounds/`, 885K `preview.jpg`, `.aether-managed`); Aether blueprint `~/.config/aether/blueprints/Magestic-Storm.json` | Track |
| Backgrounds | `omarchy/backgrounds` (416K) | Track |
| Terminal/IME | `kitty`, `foot`, `alacritty`, `ghostty`, `fcitx5/{config,conf}`, `chromium-flags.conf`, `mimeapps.list` | Track only if diverging from defaults. `kitty` partly already in root package: check overlap. `fcitx5/profile` machine-written |
| Plugins (git, 10) | `omarchy/plugins/*` (45M): bibek.lock, airplay, launcher, webcam, omacontrol, phone, glyphs, tableau, owee.weather, tmn73.calendar. All clean git checkouts with `origin` remotes | **Do not commit code.** Pin in lockfile |
| Plugin (non-git) | `superwhisper-panel` -> symlink into `/opt/superwhisper/...` | Comes from superwhisper package; exclude |
| **Never track** | `gws-omarchy-calendar/` (OAuth tokens, `client_secret.json`), `doubletake/credentials.json`, `mlx-omarchy/{machine-id,owner-id}`, `*.bak*`, `*.omacontrol.bak`, `*-backup-*`, `*.lock`, `dictation*`, browser profiles | Ignore + secret-scan |
| Plugin deps | `manifest.json` has **no dependency field**; deps live in READMEs (airplay: `doubletake-alchemy-bin` AUR + GStreamer; launcher: Node 22+; calendar: `gws`; phone: python/kdeconnect) | Hand-written package lists |

## Approach

### Repo layout

```
~/.dotfiles/
  omarchy/                         # Stow package: common to all Omarchy machines
    .config/hypr/*.lua
    .config/omarchy/{shell.toml,tableau.toml,calendar-sync.json,extensions/,hooks/,backgrounds/,themes/<custom>/}
    .config/aether/blueprints/
    .local/bin/omarchy-dotfiles-{sync,capture,doctor}
  omarchy-host-<hostname>/         # Stow package per machine (monitors.lua, shell.<host> overrides)
  omarchy-meta/                    # NOT stowed; data for bootstrap
    plugins.tsv                    # id <tab> git url <tab> pinned commit
    packages.pacman.txt            # explicit repo packages (incl. plugin runtime deps)
    packages.aur.txt               # AUR deps (doubletake-alchemy-bin, gws, ...)
    install.sh                     # idempotent bootstrap
```

Install: `stow --no-folding -d ~/.dotfiles -t ~ omarchy omarchy-host-$(hostname)`.

### Isolation from Mac/NixOS (critical)

- Add `^/omarchy` and `^/omarchy-host-.*` and `^/omarchy-meta` to root `.stow-local-ignore` so a root `stow .` never links them.
- Confirm `.gitignore` entries like `.config/hypr/` are path-anchored (a slash in the middle), so `omarchy/.config/hypr/` stays trackable. Verify with `git check-ignore -v`.
- No Nix changes. Nothing in `.config/nix` references the new dirs.

### Plugins

- **Install/sync script** (`install.sh` / `omarchy-dotfiles-sync plugins`): for each row in `plugins.tsv`, skip if `~/.config/omarchy/plugins/<id>` exists, else `omarchy plugin add <url> --yes`, then `git -C <dir> checkout <commit>` (pin). Never `--enable`: enabling is done by the tracked `shell.json` layout.
- **Capture mode** (`omarchy-dotfiles-sync plugins --capture`): regenerate `plugins.tsv` from installed plugins (`git remote get-url origin`, `rev-parse HEAD`). Run after `omarchy plugin update`, then commit. This gives explicit, reviewable version bumps.
- **Dependencies**: `packages.pacman.txt` / `packages.aur.txt` installed with `pacman -S --needed` / `yay -S --needed`. Seed from README review; add a comment per line naming the plugin. `doctor` verifies commands exist (`command -v gws doubletake node`) and Node >= 22.
- **Plugin configs**:
  - Inline settings (weather, calendar layout, omacontrol…) live in `shell.json` bar layout: sync that file (see Blockers).
  - Separate files (`tableau.toml`, `calendar-sync.json`): plain Stow files.
  - Credentials (`gws-omarchy-calendar`, doubletake): **not synced**. `install.sh` prints a post-install checklist (re-auth `gws`, pair doubletake).
- Local-patched plugins: `doctor` flags dirty plugin worktrees before a pin checkout so no work is lost.

### Themes

- Track each custom theme dir under `omarchy/.config/omarchy/themes/<name>/`. Stock themes are not tracked.
- For Aether-generated themes (`.aether-managed`), the blueprint JSON is the real source. Track both the blueprint and the generated theme, since regenerating needs Aether and wallpapers.
- `omarchy-dotfiles-capture <path>`: moves a new file into the right package then restows. Needed because `--no-folding` only links existing files: new files from Aether or the Omarchy UI stay local until captured. `doctor` lists untracked files in tracked dirs.
- Large wallpapers: set a size threshold (e.g. >2 MB each / >20 MB total triggers a Git LFS or external-fetch decision).

### Per-host differences

- `monitors.lua` and any host-specific `shell.json` bits go in `omarchy-host-<hostname>`. Hostnames: `Omarchy-Air` + second machine (TBD). No scripting inside Lua.

## Blockers / risks (resolve before cutover)

| # | Risk | Check / mitigation |
|---|---|---|
| B1 | **Atomic-write clobber**: Omarchy/QML/`jq > tmp && mv` rewrites replace a symlink with a regular file, silently detaching from the repo | Test: with `shell.json` symlinked, change a bar setting in UI + `omarchy-theme-set`, then `ls -l`. If symlink breaks, use **copy mode** for machine-written files (`shell.json`, `fcitx5/profile`): `omarchy-dotfiles-sync pull/push` with diff + confirm, not Stow |
| B2 | `shell.json` is 600, machine-written, and contains personal calendar IDs/emails + per-machine bar differences (battery on laptop vs desktop) | Run secret-scan; decide whether repo is private. Possibly split: shared base + `shell.<host>.json` overlay merged by `jq -s` at sync time |
| B3 | Stow conflicts: real files already at targets | Always `stow -n -v` first; move files manually (not `--adopt`, which overwrites repo content) after backup |
| B4 | Tracked file is actually just Omarchy default (migration-written copies, e.g. foot/ghostty/alacritty all dated 18:42) | `diff` each against `~/omarchy/config` / `/etc/xdg`; track only real deltas, so upstream default improvements still flow |
| B5 | Omarchy version skew between machines (hypr config is Lua; `omarchy plugin` flags, shell schema `monitorsSchema`/`bindingsSchema`) | `doctor` prints `omarchy version` + schema ints; align versions before first sync |
| B6 | Plugin deps not machine-readable | Manual lists; `doctor` verification; re-review on each plugin update |
| B7 | `omarchy-plugin-add` needs git network access, no prompts (`BatchMode`). SSH-only URLs fail | All pinned URLs are https; verify on fresh machine |
| B8 | Pinned commit vs `omarchy plugin update` tracking HEAD: lock drifts | `doctor` reports lock-vs-installed drift; capture step documented |
| B9 | Overlap with existing root package (`kitty`, `.gitignore` for `.config/kitty`?) | `stow -n` both packages; ensure no path is owned twice |
| B10 | Secret leakage | `secret-scan` over `omarchy*` before first commit; `.gitignore` entries added first |
| B11 | `omacontrol.json`, `omarchy-menu.jsonc` etc. may be churned by tools | Track only after B1 test; otherwise copy mode |

## Steps

### Phase 0: Prep (no changes to live system)
- [x] Full backup: `tar czf ~/omarchy-config-backup-$(date +%F).tgz -C ~ .config/hypr .config/omarchy .config/aether .config/{kitty,foot,alacritty,ghostty,fcitx5} .config/chromium-flags.conf .config/mimeapps.list`. Verify with `tar tzf`.
- [x] `git status` clean in `~/.dotfiles`; create branch `feat/omarchy-package`.
- [x] Record baseline: `omarchy version`, `omarchy plugin list --json`, `hyprctl configerrors`, `ls -lR` of `~/.config/{hypr,omarchy}` (saved outside repo).
- [x] Diff each candidate against Omarchy defaults (B4) and list real deltas.
- [x] Run `secret-scan` on candidate files (B10). Decide `shell.json` handling (B2).
- [x] Run B1 symlink-clobber test on a throwaway file/dir copy, then on a real one with immediate backup.

### Phase 1: Scaffolding
- [x] Add ignore rules to `.stow-local-ignore` and `.gitignore` (`*.bak*`, `*.omacontrol.bak`, `*-backup-*`, `*.lock`, `omarchy*/**/gws-*`, `plugins/`).
- [x] Create `omarchy/`, `omarchy-host-<host>/`, `omarchy-meta/` skeleton; commit (`chore(omarchy): scaffold stow packages`).
- [x] Verify Mac/NixOS isolation: `stow -n -v .` shows nothing for omarchy dirs (check on this machine, then on a Mac/NixOS later).

### Phase 2: Hypr (lowest risk, instantly testable)
- [x] Move tracked Lua files into `omarchy/.config/hypr/` (and `monitors.lua` to host package).
- [x] `stow -n --no-folding -v …`, then real stow. `hyprctl reload`, `hyprctl configerrors` must be empty. Commit.

### Phase 3: Omarchy shell config
- [x] Move `shell.toml`, `tableau.toml`, `calendar-sync.json`, hooks/extensions deltas. Restow. Restart shell; confirm bar renders.
- [x] Apply B1 outcome to `shell.json` (symlink vs copy mode). Commit.

### Phase 4: Themes + backgrounds
- [x] Move `themes/magestic-storm`, `backgrounds`, Aether blueprint. Restow.
- [x] `omarchy-theme-set magestic-storm`, then switch to another theme and back. Everything must apply and no symlinks must break. Commit.

### Phase 5: Plugins
- [x] Write `plugins.tsv` via capture mode; write package lists from README review; write `install.sh` and helper scripts (shellcheck clean).
- [x] Dry-run on this machine: script must report "all present, no changes". Commit.
- [x] Test install path in a scratch `HOME` (e.g. `HOME=/tmp/fakehome` with `omarchy plugin add`) or on the 2nd machine first.

### Phase 6: Second Omarchy machine (rollout)
- [ ] Backup there first, same Phase 0 checks. Clone dotfiles, align Omarchy version (B5).
- [ ] `install.sh`: packages -> stow -> plugins. Handle conflicts manually.
- [ ] Re-auth credentialed plugins (checklist). Compare `omarchy plugin list` against baseline.

### Phase 7: Docs
- [x] Add "Omarchy" section to `README.md`: bootstrap, capture workflow, update workflow, rollback.

## Verification

Per-phase gates (all must pass before the next phase):

1. `stow -n -v` shows only expected links, zero conflicts.
2. `git check-ignore -v` confirms tracked files aren't ignored and secrets are.
3. `hyprctl configerrors` empty; keybinds, input (caps->ctrl, compose), monitors work.
4. Shell restart: bar layout identical to baseline screenshot (`omarchy agent look` if available) and `omarchy plugin list --json` identical to baseline.
5. Each plugin opens (calendar auth works, weather loads, tableau layout, launcher opens).
6. Theme round trip (set another, set custom): colors, wallpaper, terminals update.
7. Symlink integrity after tool writes: `find ~/.config/omarchy ~/.config/hypr -type l` unchanged; `git -C ~/.dotfiles status` shows no unexpected drift after normal use and a reboot.
8. Idempotency: run `install.sh` twice; the second run is a no-op.
9. Isolation: on macOS and NixOS, `git pull` + restow shows no new links; NixOS `home-manager`/rebuild unaffected.
10. `shellcheck` on scripts; `secret-scan` clean.

## Rollback

- Per phase: `stow -D --no-folding … <package>` removes only links, then restore files: `tar xzf` backup (or `cp --remove-destination` from `~/.dotfiles/omarchy/...`). `git revert` the phase commit.
- Keep the backup tarball until the second machine is confirmed good for a week.

## Open questions for you

1. Is the dotfiles repo private? (affects `shell.json` calendar IDs and emails.)
2. Second Omarchy machine hostname, and is it on the same Omarchy version?
3. Should the pinned plugin commits be strict pins (reproducible) or "install latest" (simpler)? Default in this plan: pinned, updated via capture.
4. Wallpaper size policy: commit in git, Git LFS, or re-fetch?
5. Is `shell.json` identical across both Omarchy machines (same bar layout), or per-host?
