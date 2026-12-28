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
do
  -- Strata forwards launches to its running process, so PID-based rules miss
  -- those windows. Only claim the next Strata window after this shortcut.
  local pending
  hl.on("window.open", function(window)
    if not pending or window.class ~= "io.github.lgse.Strata" then return end
    pending = nil
    local target = "address:" .. window.address
    hl.dispatch(hl.dsp.window.float({ action = "on", window = target }))
    hl.dispatch(hl.dsp.window.center({ window = target }))
  end)

  o.rebind("SUPER + SHIFT + F", "File manager (floating)", function()
    if pending then return end
    local request = {}
    pending = request
    hl.timer(function()
      if pending == request then pending = nil end
    end, { timeout = 3000, type = "oneshot" })
    hl.exec_cmd(o.launch("/usr/bin/strata"))
  end)
end
hl.unbind("SUPER + ALT + SHIFT + F")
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
hl.unbind("SUPER + CTRL + ALT + H")
o.bind("SUPER + CTRL + ALT + H", "Top Left Quarter", "omarchy-shell io.github.hominluo.launcher run cmd:wm-top-left")
hl.unbind("SUPER + CTRL + ALT + L")
o.bind("SUPER + CTRL + ALT + L", "Top Right Quarter", "omarchy-shell io.github.hominluo.launcher run cmd:wm-top-right")
-- <<< io.github.hominluo.launcher managed hotkeys <<<

-- >>> omacontrol bindings (generated; edit them in OmaControl)
hl.unbind("SUPER + CTRL + RETURN")
-- <<< omacontrol bindings

-- >>> Launcher / menu / panel layout
-- Omarchy menu: SUPER+SPACE → SUPER+D (SUPER+SPACE now Launcher)
-- (unbind first: stock SUPER+D is Omavoice, which moves to SUPER+ALT+V)
hl.unbind("SUPER + D")
o.bind("SUPER + D", "Omarchy menu", { menu = "root" })
-- Omavoice disabled: echo canceller garbles the VM mic. Uncomment to re-enable.
-- o.bind("SUPER + ALT + V", "Omavoice", "omarchy-voice toggle")

-- Calendar plugin on SUPER+CTRL+C (was: Capture menu)
o.rebind("SUPER + CTRL + C", "Calendar", { panel = "tmn73.calendar" })
-- Capture menu → CTRL+ALT tier (was: Screenshot; still in Capture menu)
o.rebind("SUPER + CTRL + ALT + C", "Capture menu", { menu = "capture" })

o.bind("SUPER + ALT + T", "CalDAV Tasks", "omarchy-shell jeridf.caldav-tasks toggle")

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

-- >>> Freefall (Skydive client): SUPER+ALT+D opens the bar, or refocuses it if
-- it is already running. Installed by Nix on Omarchy-Air only, so skip the bind
-- on hosts without it.
local freefall_bin = (os.getenv("HOME") or "") .. "/.nix-profile/bin/freefall"
local f_freefall = io.open(freefall_bin, "r")
if f_freefall then
  f_freefall:close()
  o.bind("SUPER + ALT + D", "Freefall", { launch = freefall_bin .. " --mode linux --bar --idle-timeout 180" })
  -- The window is transparent around a rounded pill: no title bar or frame.
  o.window("^freefall-bar$", {
    float = true,
    decorate = false,
    no_shadow = true,
    no_blur = true,
    ["hyprbars:no_bar"] = true,
  })
end
-- <<< Freefall

-- >>> dictation: Right Alt is the Spanish compose key; no push-to-talk on it.
hl.unbind("ALT + Alt_R")
-- <<< dictation

--- PIN at end
--- ...

-- >>> omalt-tab >>>
local omalt_tab_binding = (os.getenv("HOME") or "") .. "/.config/omarchy/plugins/io.github.codesmith28.omalt-tab/hypr/bindings.lua"
local f_omalt = io.open(omalt_tab_binding, "r")
if f_omalt then f_omalt:close(); dofile(omalt_tab_binding) end
-- <<< omalt-tab <<<

-- Switch local workspaces even while gliff has captured the keyboard
o.bind("SUPER + CTRL + ALT + LEFT", "Previous local workspace", hl.dsp.focus({ workspace = "m-1" }), { dont_inhibit = true })
o.bind("SUPER + CTRL + ALT + RIGHT", "Next local workspace", hl.dsp.focus({ workspace = "m+1" }), { dont_inhibit = true })
