# Omarchy-Air: host-specific Home Manager tweaks.
#
# This is the manual-tweak file for this host. Put host-only package
# additions, session variables, theme tweaks and overrides here. It is listed
# last in `homeModules` so `lib.mkForce` / `lib.mkDefault` behave predictably.
# Anything shared with Omarchy-Mini belongs in profiles/arch/ or roles/.
{
  pkgs,
  freefall,
  ...
}: {
  home.packages = [
    # Skydive client; summoned with SUPER+ALT+D (hypr/bindings.lua)
    freefall.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
