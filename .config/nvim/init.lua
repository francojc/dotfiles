---| Neovim Configuration -----------------------------------------
-- Modular configuration for Neovim
-- This file orchestrates loading all configuration modules

---| Providers --------------------------------------
--- Disable
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_python3_provider = 0

---| Host profile ------------------------------------
-- lua/host.lua is per-machine and never synced. Servers set vim.g.server = true
-- there, which skips AI completion and copies to the local clipboard via OSC 52.
if vim.uv.fs_stat(vim.fn.stdpath("config") .. "/lua/host.lua") then
	require("host")
end
if vim.g.server then
	require("core.server")
end

---| Completion ----------------------------------
-- copilot.vim is the default inline completion (keymaps bound after blink.cmp).
if not vim.g.server then
	require("core.copilot").pre_load()
	-- llama.vim (local llama.cpp FIM) stays installed but starts disabled.
	require("core.llama")
end

---| Active Theme (read before plugin loading) ------------
-- Follows Omarchy's active theme (lua/omarchy-theme.lua). Only the active
-- colorscheme plugin loads eagerly; the rest are opt.
local omarchy_theme = require("omarchy-theme")
vim.g.active_colorscheme = omarchy_theme.resolve().cs -- full record: omarchy_theme.current

---| Plugin Management (vim.pack) ---------------------------------
-- Install and declare plugins using Neovim 0.12+ native vim.pack
-- This automatically installs missing plugins on first run
require("plugins-pack")

---| Core Configuration -----------------------------------------
-- Load core settings in order
require("core.options") -- vim.opt settings and diagnostics
require("core.functions") -- helper functions
require("core.autocommands") -- autocommands and autocmds
require("core.keymaps") -- key mappings

---| Plugin Configuration ---------------------------------------
-- Configure eager-loaded plugins
require("plugins-config")
if not vim.g.server then
	require("core.copilot").keymaps() -- after blink.cmp so our <Tab> wins
end
