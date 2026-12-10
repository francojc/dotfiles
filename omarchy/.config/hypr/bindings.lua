-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })

-- Helium browser
o.rebind("SUPER + SHIFT + RETURN", "Browser", { launch = "helium-browser" })

-- strata-installer: file-manager start
hl.unbind("SUPER + SHIFT + F")
hl.unbind("SUPER + ALT + SHIFT + F")
o.bind("SUPER + SHIFT + F", "File manager", { launch = "/usr/bin/strata" })
o.bind("SUPER + ALT + SHIFT + F", "File manager (cwd)", 'uwsm-app -- /usr/bin/strata "$(omarchy-cmd-terminal-cwd)"')

-- >>> io.github.hominluo.launcher managed hotkeys (edit with: bash ~/.config/omarchy/plugins/io.github.hominluo.launcher/setup.sh --hotkey "...") >>>
hl.unbind("SUPER + SPACE")
o.bind("SUPER + SPACE", "Launcher", "omarchy-shell shell toggle io.github.hominluo.launcher")
hl.unbind("SUPER + CTRL + SHIFT + H")
o.bind("SUPER + CTRL + SHIFT + H", "Bottom Left Quarter", "omarchy-shell io.github.hominluo.launcher run cmd:wm-bottom-left")
hl.unbind("SUPER + CTRL + SHIFT + L")
o.bind("SUPER + CTRL + SHIFT + L", "Bottom Right Quarter", "omarchy-shell io.github.hominluo.launcher run cmd:wm-bottom-right")
hl.unbind("CTRL + ALT + I")
o.bind("CTRL + ALT + I", "Center Half", "omarchy-shell io.github.hominluo.launcher run cmd:wm-center-half")
hl.unbind("CTRL + ALT + H")
o.bind("CTRL + ALT + H", "Left Half", "omarchy-shell io.github.hominluo.launcher run cmd:wm-left-half")
hl.unbind("SUPER + CTRL + M")
o.bind("SUPER + CTRL + M", "Maximize", "omarchy-shell io.github.hominluo.launcher run cmd:wm-maximize")
hl.unbind("CTRL + ALT + L")
o.bind("CTRL + ALT + L", "Right Half", "omarchy-shell io.github.hominluo.launcher run cmd:wm-right-half")
hl.unbind("SUPER + CTRL + H")
o.bind("SUPER + CTRL + H", "Top Left Quarter", "omarchy-shell io.github.hominluo.launcher run cmd:wm-top-left")
hl.unbind("SUPER + CTRL + L")
o.bind("SUPER + CTRL + L", "Top Right Quarter", "omarchy-shell io.github.hominluo.launcher run cmd:wm-top-right")
-- <<< io.github.hominluo.launcher managed hotkeys <<<

-- >>> omacontrol bindings (generated; edit them in OmaControl)
hl.unbind("SUPER + CTRL + RETURN")
-- <<< omacontrol bindings

-- >>> Launcher / menu / panel layout
-- Omarchy menu: SUPER+SPACE → SUPER+D (SUPER+SPACE now Launcher)
o.bind("SUPER + D", "Omarchy menu", { menu = "root" })

-- Calendar plugin on SUPER+CTRL+C (was: Capture menu)
o.rebind("SUPER + CTRL + C", "Calendar", { panel = "tmn73.calendar" })
-- Capture menu → CTRL+ALT tier (was: Screenshot; still in Capture menu)
o.rebind("SUPER + CTRL + ALT + C", "Capture menu", { menu = "capture" })

-- Weather plugin on SUPER+CTRL+W (was: Background switcher)
o.rebind("SUPER + CTRL + W", "Weather", { panel = "owee.weather" })

-- Background switcher on SUPER+CTRL+B (was: Bluetooth); also SUPER+CTRL+SPACE
o.rebind("SUPER + CTRL + B", "Background switcher", { menu = "background" })
-- Bluetooth → SHIFT variant
o.bind("SUPER + CTRL + SHIFT + B", "Bluetooth", { panel = "omarchy.bluetooth" })
-- <<<

-- >>>  jeffery.glyphs binding
o.bind("SUPER + CTRL + G", "Special Characters", "omarchy-shell shell toggle jeffrey.glyphs")
-- <<<

-- >>> dictation: Right Alt is the Spanish compose key; no push-to-talk on it.
hl.unbind("ALT + Alt_R")
-- <<< dictation

--- PIN at end
--- ...
