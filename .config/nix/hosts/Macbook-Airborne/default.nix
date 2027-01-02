# Host-specific configuration for Macbook-Airborne
#
# Thin macOS host. Runs only the Copilot API proxy; local model servers live on
# Mac-Minicore (reached over Tailscale). Real tooling lives on Omarchy-Air.
{
  # System configuration
  system = "aarch64-darwin";

  # User configuration
  username = "ocean";
  useremail = "francojc@wfu.edu";

  # Theme selection for this host
  theme = "gruvbox"; # options: arthur, ayu, blackmetal, catppuccin, gruvbox, iceberg, kanso, nightfox, onedark, tender, tokyonight, vague, vscode

  # Host-specific modules
  hostModules = [
    ../../profiles/darwin/base.nix
    ../../profiles/darwin/minimal.nix
    ../../modules/darwin/copilot-api.nix
    {
      custom.services.copilotApi.enable = true;

      # SuperCmd moved here from profiles/darwin/minimal.nix (dropped on Minicore to save RAM).
      homebrew.taps = [
        {
          name = "supercmdlabs/supercmd";
          trusted = true;
        }
      ];

      # Desktop casks (laptop only; Mac-Minicore is a lean LLM/VM host)
      homebrew.casks = [
        "betterdisplay" # display management (HiDPI scaling, brightness, virtual screens)
        "bettermouse" # 3rd-party mouse tuning (paid license; self-updates)
        "caffeine" # menu bar keep-awake
        "dropbox" # cloud storage
        "helium-browser" # browser (ungoogled-chromium)
        "libreoffice" # office alternative
        "orbstack" # Docker/Linux containers
        "signal" # messaging
        "supercmd" # foss raycast
        "zoom" # video conferencing
      ];
    }
  ];

  # Home Manager modules (see roles/default.nix)
  homeModules = (import ../../roles).mac;
}
