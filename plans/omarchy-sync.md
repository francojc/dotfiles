# Plan: Keep Omarchy-Air and Omarchy-Mini in sync

## Context

- Sync infrastructure already exists (from `plans/omarchy-dotfiles.md`): Stow packages `omarchy/` + `omarchy-host-<host>/`, `omarchy-meta/` (copy-mode files, `plugins.tsv` pins, package lists, `cargo.txt`, `units.txt`, `install.sh`), and the `omarchy-dotfiles` CLI (`stow`, `capture`, `plugins`, `copy`, `packages`, `cargo`, `units`, `doctor`).
- Nix/Home Manager already has `Omarchy-Air` and `Omarchy-Mini` hosts in `.config/nix`, so it syncs through git. Out of scope here.
- **The real problem is drift and forgetting to capture or push, not missing plumbing.** Proof: on 2026-12-11 Mini held 3 unpushed commits (plugin pins + `shell.json` from Air, removed-plugin cleanup) while Air's `doctor` reported the very drift those commits fixed.
- State at audit (2026-12-11):
  - Untracked hypr files on both hosts: `autostart.lua`, `looknfeel.lua`, `hyprsunset.conf` are **byte-identical** on Air and Mini, so they go into shared `omarchy/`. `xdph.conf` differs per host and `.luarc.json` is editor noise, so both are ignored.
  - Not covered: `omarchy/extensions/omarchy-menu.jsonc`, `uwsm/env.d/20-nix`, `lock-designs/Dayline.qml`, `mlx-report-watch.{service,timer}`, and ~61 explicit packages on Air that are neither in Omarchy base lists nor ours.
  - `omarchy-iphone-camera.service` is enabled and crash-looping (its plugin `io.github.boraoku.ioscam` is gone).
  - `omarchy-calendar-sync.{service,timer}` are written by the `tmn73.calendar` plugin's own `sync/setup` (hard-coded paths). Not ours to track; stays on the re-auth checklist.
  - Mini lacks `mirador`, `vdirsyncer`, `pass`, the `mirador-calendar-sync.timer`, and 6 plugins (install.sh not re-run since 2026-12-10).
  - Versions: Air `dev (dfd243718)`, kernel `7.3.0-11-1-ARCH`; Mini `4.6.0.r8979`, kernel `7.3.6-50-omarchy`. Both aarch64.
- Tailscale: `omarchy-mini` is reachable; `ssh -o BatchMode=yes omarchy-mini` works from Air.

## Decisions

| Topic | Decision |
|---|---|
| Surface | CLI + systemd user timer that sends a desktop notification. No bar plugin for now (can sit on `status --json` later). |
| Apply | Advise, with one-click apply: the notification's **Apply** action opens a floating terminal running `omarchy-dotfiles sync`. Nothing is applied silently. |
| Peer | Read the peer's status over Tailscale SSH when online. Git (GitHub) stays the only transport. |
| Push | `publish` **pushes after confirmation** (printing the command is how Mini's commits got stranded). `status` treats `ahead` as actionable. |
| Dirty tree | Only Omarchy paths count (`omarchy*/`, `.config/nix/hosts/Omarchy-*`). Unrelated dirt (e.g. `.pi/agent/settings.json`) never blocks; pull uses `--ff-only --autostash`. `publish` commits only Omarchy paths. |
| Units | Track only units whose file lives in the repo. Units from `/usr/lib/systemd/user` (Omarchy's own) and plugin-generated ones are not "untracked". |
| Plugin deps | Move from `doctor`'s hard-coded list into `omarchy-meta/plugin-deps.tsv` (`plugin<TAB>commands`) so removing a plugin removes its checks. `*` = always required. |
| Rejected | Direct peer file sync (Syncthing/rsync of `~/.config/omarchy`): clobbers per-host files, breaks symlinks, copies plugin `.git` and secrets, no history. |

## Approach (MVP first)

### MVP – catches "forgot to capture/push"

1. **`status [--json] [--no-fetch]`**: read-only. Shared check functions emit `category<TAB>item<TAB>detail` records; text and JSON (`jq`) renderers on top. Categories:
   - `repo`: `behind`, `ahead`, `dirty` (Omarchy paths only), `fetch-failed`.
   - `uncaptured`: untracked files in `hypr`, `omarchy/{hooks,extensions,lock-designs}`, `uwsm/env.d`, and repo-style units in `systemd/user`, minus `status.ignore`.
   - `copy`: copy-mode files that differ / are missing.
   - `plugins`: missing, unpinned (installed git plugin not in tsv), drift, dirty.
   - `deps`: missing commands from `plugin-deps.tsv`.
   - `units`: in `units.txt` but not enabled.
   - `hypr`: config errors (finds `HYPRLAND_INSTANCE_SIGNATURE` from `$XDG_RUNTIME_DIR/hypr/` when unset; skipped if no instance, e.g. over SSH).
   - Exit codes: `0` clean, `1` needs action, `2` error.
2. **`peer [host]`**: resolves the other host from `omarchy-meta/hosts.txt` (`Omarchy-Air omarchy-air`, …). Checks Tailscale `Online`, then `timeout 20 ssh -o BatchMode=yes -o ConnectTimeout=5 <peer> '~/.local/bin/omarchy-dotfiles status --json --no-fetch'`. Offline → `peer: offline`, not an error.
3. **`notify`** + **`omarchy-dotsync.{service,timer}`**: runs `status --json` + `peer --json`, hashes the actionable subset, compares to `~/.local/state/omarchy-dotfiles/last-notify`, notifies only on change. `notify-send --wait -A` runs detached (`setsid … &`) with an expiry so the oneshot never hangs. **Apply** → floating terminal with `omarchy-dotfiles sync`; **Details** → `omarchy-dotfiles status; read`. Terminal launcher resolved via `command -v omarchy-launch-floating-terminal-with-presentation`, falling back to `xdg-terminal-exec`. Timer: 2 min after login, then every 30 min.
4. **`doctor`** becomes a thin wrapper over `status` (text) plus the stow dry-run / dangling / detached checks.

### Phase 2

5. **`sync`**: TTY required; `-n` dry run. `git pull --ff-only --autostash` → `stow` → per-file copy-mode `[p]ull / [k]eep / [s]kip` (pull backs up) → `plugins` → `deps`/`packages`/`cargo` (confirm) → `units` → `status`.
6. **`publish`**: `copy push` (prompted per file), `plugins --capture`, show `git diff --stat` for Omarchy paths, commit `chore(omarchy): sync from <host>` with only those paths, then **push after confirm**.
7. **Package triage**: compare Air vs Mini (`pacman -Qqe` over SSH) rather than against base lists. Shared-but-unlisted → `packages.*.txt`; one-host-only → ask; kernel/firmware/`*-aurora` → `packages.ignore.txt`. Time-box: 30 min.
8. **Menu entry** in `omarchy-menu.jsonc` (`personal.dotsync`: Status / Sync / Publish) after the B1 clobber test decides Stow vs copy mode for that file.

## Steps

- [x] **0. Prep**: Mini online; Tailscale SSH from Air works.
- [x] **1. Reconcile**: push Mini's 3 commits; pull on Air; `plugins --capture` on Air (launcher pin).
- [x] **2. Stale unit**: disabled + removed `omarchy-iphone-camera.service` on Air (backup in `~/.local/state/omarchy-dotfiles/backups/units/`); Mini never had it.
- [x] **3. Capture gaps (Air)** (`mlx-report-watch` went to the Air host package + `units.Omarchy-Air.txt`; `shell.json` differed only in formatting, `copy_same` now compares JSON semantically): hypr `autostart.lua`, `looknfeel.lua`, `hyprsunset.conf`; `uwsm/env.d/20-nix`; `lock-designs/Dayline.qml`; `mlx-report-watch.*` (+ `units.txt`); `copy push` for `shell.json`. Small commits.
- [x] **4. MVP** (+ first cut of `sync`/`publish`; `sync` relinks live files identical to the repo): `status`, `peer`, `notify`, timer, `plugin-deps.tsv`, `hosts.txt`, `status.ignore`; `doctor` refactor; `units.txt` gains `omarchy-dotsync.timer`.
- [x] **5. Verify MVP**: shellcheck clean, units verify, Air `status` clean, seeded drift detected, peer online/offline paths, notify fires once then stays quiet, timer enabled on Air.
- [x] **5b. Two-way sync semantics**: per-host base in `~/.local/state/omarchy-dotfiles/base/` (last agreed copy-mode files + `plugins.list`). `status` says which side changed (`changed in repo` / `changed here` / `both`), `sync` only pulls repo-side changes by default and `publish` only pushes local ones; plugin removals propagate (`removed here` → publish drops the pin; `removed from repo` → sync uninstalls); `sync` prunes links into deleted repo files (stopping their units first). Package and unit-list removals stay manual by design.
- [ ] **6. Mini rollout**: `git pull`, `install.sh -n`, then real run. GitHub SSH from Mini confirmed working for `jeridf.mailbox-tasks`. Run `omarchy-dotfiles sync` on Mini (interactive, needs sudo). Re-auth calendar/pass.
- [ ] **7. Phase 2**: `sync`, `publish`, package triage, menu entry.
- [ ] **8. Docs**: README Omarchy section; mark `plans/omarchy-dotfiles.md` superseded.

## Risks

| Risk | Mitigation |
|---|---|
| Timer `git fetch` has no SSH agent | Remote is checked; failure reports `repo: fetch-failed` and does not notify on that alone |
| Notification fatigue | Hash of actionable subset; `status.ignore` |
| `sync` overwrites local edits | `--ff-only --autostash`; copy-mode per-file prompts with backups |
| Peer SSH hangs the timer | `timeout 20`, `ConnectTimeout=5`, `BatchMode=yes`; peer optional |
| Peer reports false Hyprland errors | Signature discovery; skip when no instance |
| Omarchy version skew (Air on `dev`) | `status` reports version; `peer` warns on mismatch |
| `notify-send --wait` blocks the service | Detached with `setsid`; service is oneshot and returns immediately |
| Mini can't clone `jeridf.mailbox-tasks` (SSH URL) | Add Mini's key to GitHub, or switch the remote to https |

## Verification

1. After Step 3, `omarchy-dotfiles status` on Air → clean (exit 0); `status --json | jq .` validates.
2. Seed drift: `touch ~/.config/hypr/test.lua` → `uncaptured`; `notify` fires once, not again on the next run. Remove → clean, no notification.
3. Commit locally without pushing → `status` shows `ahead: 1`.
4. On Air, `omarchy-dotfiles peer` shows Mini's status; with Mini offline (or bogus host) it prints `offline`, exit 0.
5. `shellcheck omarchy/.local/bin/omarchy-dotfiles`; `systemd-analyze --user verify` on new units; `systemctl --user start omarchy-dotsync.service` completes (not stuck "activating").
