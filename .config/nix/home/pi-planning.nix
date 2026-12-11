# Planning pipeline timers (gather + short draft) for the always-on host.
#
# Replaces the Mac-Minicore crontab documented in the vault at
# .pi/specs/planning-cron.md. Each unit runs
#   .pi/scripts/planning-cron.sh <job> [--prune]
# against the vault clone on the guest disk (~/Projects/obsidian/notes). The
# script syncs with origin (Forgejo) itself. The Try Omarchy 9p share
# (/mnt/mac) is not used: the launcher can drop it between boots.
#
# Failures are never silent: a missing vault fails ExecStartPre, and any
# failure triggers pi-planning-notify@ (critical desktop notification plus an
# ntfy push, so the alert reaches the phone when away from this host).
#
# Prerequisites that Nix cannot provide:
# - `loginctl enable-linger <user>` (run once, needs root) so timers fire with
#   no session.
# - ~/.config/ntfy/pi-planning.env (0600, not in this repo) with NTFY_URL,
#   NTFY_TOPIC and NTFY_TOKEN. Missing file = desktop notification only.
# - A gpg-agent that can answer `pass show API/OPENCODEZEN_API_KEY` without a
#   TTY. The agent cache is lost on reboot: run that command once per boot in a
#   terminal, or the jobs fail with "FATAL pass entry ... unavailable".
{
  config,
  lib,
  pkgs,
  ...
}: let
  home = config.home.homeDirectory;
  vault = "${home}/Projects/obsidian/notes";

  ntfyEnv = "${config.xdg.configHome}/ntfy/pi-planning.env";

  notify = pkgs.writeShellScript "pi-planning-notify" ''
    unit="$1"
    /usr/bin/notify-send --urgency=critical --app-name="Pi planning" \
      "$unit failed" \
      "journalctl --user -u $unit -n 50" || true
    echo "pi-planning: $unit failed" >&2

    # ntfy push. Never fatal: a failed push must not mask the original failure.
    if [ ! -r "${ntfyEnv}" ]; then
      echo "pi-planning: ${ntfyEnv} missing; ntfy push skipped" >&2
      exit 0
    fi
    . "${ntfyEnv}"
    if [ -z "''${NTFY_URL:-}" ] || [ -z "''${NTFY_TOPIC:-}" ] || [ -z "''${NTFY_TOKEN:-}" ]; then
      echo "pi-planning: NTFY_URL/NTFY_TOPIC/NTFY_TOKEN incomplete; ntfy push skipped" >&2
      exit 0
    fi

    # Body: the last run's section of the planning log (it holds the FATAL line;
    # systemd's journal only says "exit-code"). Fall back to the journal.
    job="''${unit#pi-planning-}"
    job="''${job%.service}"
    log="${vault}/.pi/logs/planning-$job.log"
    body="$(mktemp)"
    trap 'rm -f "$body"' EXIT
    {
      echo "$unit failed on $(${pkgs.hostname}/bin/hostname) at $(date '+%a %F %R')"
      echo
      if [ -r "$log" ]; then
        ${pkgs.gawk}/bin/awk '/^=== /{buf=""} {buf=buf $0 "\n"} END{printf "%s", buf}' "$log" \
          | ${pkgs.gnugrep}/bin/grep -v '^PATH=' | tail -n 15
      else
        journalctl --user -u "$unit" -n 15 --no-pager -o cat 2>/dev/null
      fi
    } > "$body"

    # Token goes in via stdin config so it never shows up in ps.
    printf 'header = "Authorization: Bearer %s"\n' "$NTFY_TOKEN" \
      | ${pkgs.curl}/bin/curl -fsS -m 20 --retry 3 --retry-all-errors \
          --config - \
          -H "Title: Pi planning: $job failed" \
          -H "Priority: high" \
          -H "Tags: warning" \
          --data-binary @"$body" \
          "$NTFY_URL/$NTFY_TOPIC" >/dev/null \
      || echo "pi-planning: ntfy push failed" >&2
  '';

  # Home Manager services start with a bare PATH. mise shims carry node.
  path = lib.concatStringsSep ":" [
    "${home}/.bin"
    "${home}/.nix-profile/bin"
    "${home}/.local/share/mise/shims"
    "${home}/.local/bin"
    "/usr/local/bin"
    "/usr/bin"
    "/bin"
  ];

  jobs = {
    # Sunday evening: drafts the following Mon-Sun.
    weekly = {
      calendar = "Sun *-*-* 18:00:00";
      args = "weekly --prune";
    };
    # 1st of the month; day-of-month, not "first Sunday", so it cannot skip.
    monthly = {
      calendar = "*-*-01 05:10:00";
      args = "monthly --prune";
    };
    daily = {
      calendar = "Mon..Fri *-*-* 05:20:00";
      args = "daily";
    };
  };
in {
  systemd.user.services = lib.mapAttrs' (name: job:
    lib.nameValuePair "pi-planning-${name}" {
      Unit = {
        Description = "Pi planning ${name} draft";
        OnFailure = ["pi-planning-notify@%n.service"];
      };
      Service = {
        Type = "oneshot";
        # Fail (not skip) with a clear message when the vault is missing.
        ExecStartPre = "${pkgs.bash}/bin/bash -c 'test -f ${vault}/.pi/scripts/planning-cron.sh || { echo \"vault missing: ${vault}\" >&2; exit 1; }'";
        # "-": let ExecStartPre report a missing vault instead of a bare CHDIR error.
        WorkingDirectory = "-${vault}";
        Environment = [
          "PATH=${path}"
          "PLANNING_VAULT=${vault}"
          "TZ=America/New_York"
          # Task source for the gather: mailbox.org CalDAV Tasks via ~/.bin/tasks-json.
          "REMINDERS_CMD=tasks-json"
        ];
        ExecStart = "${pkgs.bash}/bin/bash ${vault}/.pi/scripts/planning-cron.sh ${job.args}";
        TimeoutStartSec = "30min";
      };
    })
  jobs
  // {
    "pi-planning-notify@" = {
      Unit.Description = "Notify that %i failed";
      Service = {
        Type = "oneshot";
        ExecStart = "${notify} %i";
      };
    };
  };

  systemd.user.timers = lib.mapAttrs' (name: job:
    lib.nameValuePair "pi-planning-${name}" {
      Unit.Description = "Pi planning ${name} schedule";
      Timer = {
        OnCalendar = job.calendar;
        # Fire at next boot if the host was down at the scheduled time.
        Persistent = true;
      };
      Install.WantedBy = ["timers.target"];
    })
  jobs;
}
