# Plan: Keep Omarchy-Air and Omarchy-Mini in sync

## Context

- Sync infrastructure already exists (from `plans/omarchy-dotfiles.md`): Stow packages `omarchy/` + `omarchy-host-<host>/`, `omarchy-meta/` (copy-mode files, `plugins.tsv` pins, package lists, `install.sh`), and the `omarchy-dotfiles` CLI (`stow`, `capture`, `plugins`, `copy`, `packages`, `doctor`).
- Nix/Home Manager already has `Omarchy-Air` and `Omarchy-Mini` hosts in `.config/nix`, so it syncs through git. Out of scope here.
- **The real problem is drift and forgetting to capture, not missing plumbing.** `omarchy-dotfiles doctor` on Air today shows:
  - Untracked hypr files: `autostart.lua`, `looknfeel.lua`, `hyprsunset.conf` (`.luarc.json` is editor noise; `xdph.conf` is intentionally untracked).
  - Live `shell.json` differs from the repo (new `tornikegomareli.spaces` widget, `background: opaque`, …).
  - `plugins.tsv` is stale. Seven installed plugins are unpinned (`leoaba.sidecar`, `mtolhuys.fathom`, `sirjul1337.lock-explorer`, `jankeesvw.notification-center`, `tornikegomareli.spaces`, `tristonarmstrong.dictionary`, `vispobish.snitch`) plus your own `jeridf.mailbox-tasks`. Four are pinned but gone (`bibek.lock`, `airplay`, `webcam`, `tableau`), and `launcher` has drifted. `doctor`'s dependency list still checks tools for the removed plugins (`doubletake`, `v4l2-ctl`).
  - Not covered at all: `omarchy/extensions/omarchy-menu.jsonc`, `uwsm/env.d/20-nix`, the Omarchy systemd user units, `lock-designs/Dayline.qml`, and about 66 explicit packages that are neither Omarchy base packages nor in `packages.*.txt` (some of these are host-specific, like the `*-aurora` kernel and firmware).
  - `omarchy-iphone-camera.service` points at a plugin (`io.github.boraoku.ioscam`) that is no longer installed, so the unit is stale.
- Tailscale: Air has Tailscale SSH on (`RunSSH: true`). Mini is offline right now, and SSH to it timed out, so peer checks have to handle "peer away" cleanly.

## Decisions (from Q&A)

| Topic | Decision |
|---|---|
| Surface | CLI + systemd user timer that sends a desktop notification. No bar plugin for now (it could be added later on top of the same `--json`). |
| Apply | Advise, with one-click apply: the notification's **Apply** action opens a floating terminal running `omarchy-dotfiles sync`. Sync shows diffs and backs up first. Nothing is applied silently. |
| Peer | Yes, read the peer's status over Tailscale SSH when it's online. Git (GitHub) stays the only transport; Tailscale is used only to see what's happening on the other machine. |
| Layers | Hypr, shell/copy-mode, themes, plugins (existing) **+ packages, systemd user units, menu extension + uwsm env.d**. |
| Rejected | Direct peer file sync (Syncthing/rsync of `~/.config/omarchy`): it would clobber per-host files, break symlinks, copy plugin `.git` dirs and secrets, and keep no history. |

## Approach

Extend `omarchy-dotfiles` with four subcommands, close the coverage gaps, and add a timer.

1. **`status [--json] [--no-fetch]`**: a read-only, fast summary that refactors the `doctor` checks into data. Categories, each with item lists:
   - `repo`: the result of `git fetch` in the background, then `behind` / `ahead` counts, plus uncommitted changes under `omarchy*/` and `.config/nix/hosts/Omarchy-*`.
   - `uncaptured`: untracked files in watched dirs (`hypr`, `omarchy/{hooks,extensions,lock-designs}`, `uwsm/env.d`, `systemd/user` matching `omarchy-*|mlx-*`), filtered by an ignore list.
   - `copy`: copy-mode files that differ, with a direction hint: `push` when the repo file is unchanged since the last pull (via a stored hash), `pull` when only the repo changed, `conflict` when both changed.
   - `plugins`: missing, unpinned, drifted, dirty, or stale pins.
   - `packages`: `local_only` (explicitly installed, not in Omarchy base lists, our lists, or `packages.ignore.txt`) and `missing` (in our lists but not installed).
   - `units`: listed in `omarchy-meta/units.txt` but not enabled, or enabled but untracked.
   - Exit codes: `0` clean, `1` needs action, `2` error.
2. **`sync`**: guided and interactive; refuses to run without a TTY. Steps: `git pull --ff-only` (aborts if the tree is dirty) → `stow` → per-file copy-mode diff with a `[p]ull / [k]eep local / [s]kip` prompt (pull already backs up) → `plugins` (install missing, `--pin`, offer removal of unlisted ones) → `packages` (show the list and confirm) → units (`daemon-reload`, enable what's listed) → `status`.
3. **`publish`**: the reverse direction. Copy push, `plugins --capture`, offer to add `local_only` packages to a list or to the ignore file, show `git diff --stat`, and commit with a conventional message (`chore(omarchy): sync from <host>`). It does not push automatically; it prints the push command.
4. **`peer [host]`**: resolves the other host from `omarchy-meta/hosts.txt`. Checks `tailscale status --json` for `Online`, then runs `ssh -o BatchMode=yes -o ConnectTimeout=5 <peer> omarchy-dotfiles status --json --no-fetch` and folds the result in as `peer.{online, uncommitted, unpushed, uncaptured}`. If the peer is offline it reports `peer: offline (last seen …)` and is not treated as an error.
5. **`notify`** + **`omarchy-dotsync.timer`**: runs `status --json` plus `peer`, hashes the "actionable" subset, and compares it with `~/.local/state/omarchy-dotfiles/last-notify`. It only notifies when something changes, so it doesn't nag every 30 minutes. It runs `notify-send -A apply=Apply -A details=Details` in the background. **Apply** runs `omarchy-launch-floating-terminal-with-presentation omarchy-dotfiles sync`, and **Details** runs `status` in the same kind of terminal. The timer fires 2 minutes after login, then every 30 minutes.
6. **Menu entry** in `omarchy-menu.jsonc`: `personal.dotsync`, with "Status", "Sync (pull)", and "Publish (push)". This gives an on-demand way in without waiting for the timer.

### Coverage gaps to close (one-time)

- Capture `hypr/autostart.lua`, `looknfeel.lua`, and `hyprsunset.conf` into `omarchy/` (shared). Move them to a host package only if they diverge on Mini.
- Capture `uwsm/env.d/20-nix` and `lock-designs/Dayline.qml` into `omarchy/`.
- `omarchy-menu.jsonc`: run the B1 clobber test first (does Omarchy rewrite it atomically?). If it does, use copy mode (`copy.list`); if not, use Stow.
- Systemd units: move `omarchy-calendar-sync.{service,timer}` and `mlx-report-watch.{service,timer}` into `omarchy/.config/systemd/user/`, replacing `/home/jeridf` with `%h`. Add `omarchy-meta/units.txt` (the units to enable). Drop the stale `omarchy-iphone-camera.service` after you confirm. HM-managed units (gpg-agent, syncthing) are left alone.
- `plugins --capture` to refresh `plugins.tsv`. Trim `doctor`'s dependency list and `packages.*.txt` of the removed plugins' dependencies.
- Packages: triage the ~66 `local_only` packages into `packages.pacman.txt`, `packages.aur.txt`, or `packages.ignore.txt` (host- or hardware-specific: `linux-aurora*`, `*-aurora`, `uboot-aurora`, firmware, `omarchy-dev`, …).

## Files to modify

| Path | Change |
|---|---|
| `omarchy/.local/bin/omarchy-dotfiles` | Add `status`, `sync`, `publish`, `peer`, `notify`; refactor `doctor` to share check functions |
| `omarchy/.config/systemd/user/omarchy-dotsync.{service,timer}` | New |
| `omarchy/.config/systemd/user/{omarchy-calendar-sync,mlx-report-watch}.*` | Captured from live |
| `omarchy/.config/hypr/{autostart,looknfeel}.lua`, `hyprsunset.conf` | Captured |
| `omarchy/.config/uwsm/env.d/20-nix`, `omarchy/.config/omarchy/lock-designs/Dayline.qml` | Captured |
| `omarchy/.config/omarchy/extensions/omarchy-menu.jsonc` or `omarchy-meta/copy/...` | Captured + dotsync menu entries |
| `omarchy-meta/{plugins.tsv,packages.*.txt,copy.list}` | Refreshed |
| `omarchy-meta/{packages.ignore.txt,units.txt,hosts.txt,status.ignore}` | New |
| `omarchy-meta/install.sh` | Add a units step; enable `omarchy-dotsync.timer` |
| `README.md` (Omarchy section) | Day-to-day: `status` / `sync` / `publish` / `peer`; Mini Tailscale SSH setup |

## Reuse

- `omarchy-dotfiles`: `cmd_copy status|push|pull`, `cmd_plugins -n|--pin|--capture`, `cmd_capture`, `cmd_stow`, `cmd_packages`, and the `doctor` checks (dangling links, detached files, `hyprctl configerrors`).
- Copy-mode backups in `~/.local/state/omarchy-dotfiles/backups/`; the new state file lives next to them.
- Omarchy base package lists in `/usr/share/omarchy/install/omarchy-{base,aarch64*,other-aarch64}.packages` (read-only) for the `local_only` diff.
- `omarchy-launch-floating-terminal-with-presentation` for notification actions.
- `.config/nix/home/pi-planning.nix` shows how HM-managed timers are done. We don't use it here: units stay in Stow so the Omarchy layer remains Arch-only.

## Steps

- [ ] **0. Prep**: back up `~/.config/{hypr,omarchy,uwsm,systemd/user}` to a tarball. On Mini: bring it online, `sudo tailscale set --ssh`, and confirm `ssh omarchy-mini true` works from Air.
- [ ] **1. Close gaps on Air**: run the captures above, `plugins --capture`, `copy push` for `shell.json`, the package triage, unit capture with `%h`, and the menu B1 test. Commit in small chunks (`feat(omarchy): capture …`).
- [ ] **2. `status`**: refactor the `doctor` checks into functions that emit records, then add the text and `--json` renderers (via `jq -n`). Keep `doctor` as a thin wrapper.
- [ ] **3. `peer`**: Tailscale online check + SSH with timeouts; merge the result into `status`.
- [ ] **4. `sync` / `publish`**: interactive flows with a TTY guard and a `-n` dry run.
- [ ] **5. `notify` + timer**: state hash, `notify-send` actions, and the units. Add a units step to `install.sh` and enable the timer.
- [ ] **6. Menu entries** in `omarchy-menu.jsonc`.
- [ ] **7. Roll out to Mini**: back up, `git pull`, `omarchy-meta/install.sh -n`, then the real run. Then `omarchy-dotfiles sync`, and re-auth credentialed plugins (calendar).
- [ ] **8. Docs**: README Omarchy section.

## Risks

| Risk | Mitigation |
|---|---|
| A `git fetch` from the timer fails with no SSH agent in the systemd environment | An agent-less fetch works today (`ssh -T git@github.com` succeeds); verify from `systemd-run --user`. On failure, report `repo: fetch failed` and don't notify. |
| Notification fatigue | Notify only when the actionable hash changes; `status.ignore` silences known-OK items |
| `sync` overwrites local edits | Pull is `--ff-only` and refuses a dirty tree; copy-mode is per-file and prompted, with backups |
| Package lists diverge by hardware (Air vs Mini both Apple Silicon, but different firmware/peripherals?) | `packages.ignore.txt` + optional `omarchy-host-<host>/packages.txt` |
| Peer SSH hangs the timer | `ConnectTimeout=5`, `timeout 15`, `BatchMode=yes`; peer optional |
| Omarchy version skew (Air is on `dev`) | `status` reports both versions via `peer` and warns on mismatch |
| `jeridf.mailbox-tasks` origin is SSH | Fine for your own machines; noted in `plugins.tsv` |

## Verification

1. `omarchy-dotfiles status` on Air after Step 1 → `clean` (exit 0). `status --json | jq .` validates.
2. Seed drift: touch a new `~/.config/hypr/test.lua` → status shows `uncaptured` and the timer notifies once (not twice on the next run). Remove the file → no notification.
3. Commit + push a harmless change from Air; on Mini, `status` shows `behind: 1`, the notification appears, and **Apply** opens a terminal running `sync`, which fast-forwards and restows.
4. Edit the bar on Mini without committing; on Air, `omarchy-dotfiles peer` shows `peer.uncaptured/copy: shell.json`.
5. With Mini offline: `peer` prints `offline`, `status` exits normally, and no error notification is sent.
6. `sync -n` and `install.sh -n` make no changes (`git status` and `find ~/.config -newer` are both empty).
7. `shellcheck omarchy/.local/bin/omarchy-dotfiles`; `systemd-analyze --user verify` on the new units; `hyprctl configerrors` is empty after a restow.
