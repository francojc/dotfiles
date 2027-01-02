# Headless/appliance tuning (Mac-Minicore only).
#
# Minicore is an LLM server plus a host for the Omarchy-Mini VM, so keep macOS
# background work to a minimum and never sleep (the servers and VM must stay
# reachable over Tailscale). Apple Intelligence itself has no reliable defaults
# key: turn it off in System Settings > Apple Intelligence & Siri.
{
  power.sleep = {
    computer = "never"; # replaces the Caffeine cask
    display = 10;
    harddisk = "never";
  };
  power.restartAfterPowerFailure = true; # come back up as a server after an outage

  system.defaults.CustomUserPreferences = {
    # Siri off (assistant, "Hey Siri"); the menu bar item is hidden in base.nix.
    # WARN: keys known from macOS 13–15; re-check after macOS 27 point releases.
    "com.apple.assistant.support"."Assistant Enabled" = false;
    "com.apple.Siri".VoiceTriggerUserEnabled = false;
  };

  # Power Nap and wake-for-network have no nix-darwin option; set them via pmset.
  system.activationScripts.postActivation.text = ''
    /usr/bin/pmset -a powernap 0
  '';
}
