--| Autocommands -------------------------------------------------
local a = vim.api

-- Create an autocommand group
-- personal group
a.nvim_create_augroup("personal", { clear = true })

-- Remove trailing whitespace on save (non-special buffers only)
a.nvim_create_autocmd("BufWritePre", {
	group = "personal",
	pattern = "*",
	callback = function()
		if vim.bo.buftype ~= "" then
			return
		end
		local pos = vim.api.nvim_win_get_cursor(0)
		local saved_search = vim.fn.getreg("/")
		vim.cmd([[keepjumps %s/\s\+$//e]])
		vim.fn.setreg("/", saved_search)
		vim.api.nvim_win_set_cursor(0, pos)
	end,
})

-- Highlight on yank (non-special buffers only)
a.nvim_create_autocmd("TextYankPost", {
	group = "personal",
	pattern = "*",
	callback = function()
		if vim.bo.buftype ~= "" then
			return
		end
		(vim.hl.hl_op or vim.hl.on_yank)() -- on_yank: Neovim 0.12
	end,
})

-- aerc sets ft=mail for compose buffers, but the body is markdown destined for emailmd rendering. Treat as markdown so treesitter, snippets, and all markdown tooling apply. aerc handles headers in its own UI.
vim.api.nvim_create_autocmd("FileType", {
	group = "personal",
	pattern = "mail",
	callback = function()
		vim.bo.filetype = "markdown"
	end,
})

-- Ensure .qmd files are treated as markdown for navigation and features
a.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
	group = "personal",
	pattern = "*.qmd",
	callback = function()
		-- Set filetype to quarto but ensure markdown features work
		vim.bo.filetype = "quarto"
		-- Enable markdown-like navigation
		vim.bo.define = "^\\s*#\\+\\s*"
	end,
})

-- Simple markdown/quarto heading navigation
a.nvim_create_autocmd("FileType", {
	group = "personal",
	pattern = { "markdown", "quarto" },
	callback = function()
		-- Basic ]] and [[ navigation for headings
		vim.keymap.set(
			"n",
			"]]",
			"/^#\\+\\s.*$<CR>:nohlsearch<CR>zt",
			{ buffer = true, silent = true, desc = "Next heading" }
		)
		vim.keymap.set(
			"n",
			"[[",
			"?^#\\+\\s.*$<CR>:nohlsearch<CR>zt",
			{ buffer = true, silent = true, desc = "Previous heading" }
		)
	end,
})

-- Treesitter heading folds in Markdown and Quarto
-- Neovim 0.12 provides vim.treesitter.foldexpr(); missing parsers yield no folds.
a.nvim_create_autocmd("FileType", {
	group = "personal",
	pattern = { "markdown", "quarto" },
	callback = function()
		vim.opt_local.foldmethod = "expr"
		vim.opt_local.foldexpr = "v:lua.vim.treesitter.foldexpr()"
		vim.opt_local.foldlevel = 99 -- start unfolded
		vim.opt_local.foldenable = true
	end,
})

-- Slime cell delimiter for R, Quarto, Markdown
vim.api.nvim_create_autocmd("FileType", {
	-- limit to only certain filetypes
	pattern = { "r", "quarto", "markdown" },
	callback = function()
		vim.b.slime_cell_delimiter = "```"
	end,
})

-- Spell language management
local function get_project_root()
	local current_file = vim.fn.expand("%:p")
	if current_file == "" then
		return nil
	end
	local path = vim.fn.fnamemodify(current_file, ":h")
	local prev = nil
	while path ~= "" and path ~= "/" do
		if path == prev then
			break
		end
		prev = path
		-- .git is a file in worktrees and submodules, so accept any type
		if vim.uv.fs_stat(path .. "/.git") or vim.uv.fs_stat(path .. "/.nvim_spell_lang") then
			return path
		end
		path = vim.fn.fnamemodify(path, ":h")
	end
	return nil
end

local function load_spell_lang()
	local project_root = get_project_root()
	if not project_root then
		return
	end
	local spell_lang_file = project_root .. "/.nvim_spell_lang"
	if vim.fn.filereadable(spell_lang_file) == 1 then
		local lang = vim.trim(vim.fn.readfile(spell_lang_file)[1])
		vim.opt_local.spelllang = lang
	else
		vim.opt_local.spelllang = "en_us"
	end
end

vim.api.nvim_create_autocmd("BufEnter", {
	callback = function()
		-- Skip special buffers (picker, terminal, etc.)
		local buftype = vim.bo.buftype
		local bufname = vim.api.nvim_buf_get_name(0)

		-- Only run for normal file buffers
		if buftype == "" and bufname ~= "" and not bufname:match("^%s*$") and not bufname:match("^%w+://") then
			load_spell_lang()
		end
	end,
})

-- Disable blink.cmp in Snacks picker buffers
vim.api.nvim_create_autocmd("FileType", {
	group = "personal",
	pattern = "snacks_picker_input",
	callback = function()
		-- Disable blink.cmp for picker input buffers
		vim.b.blink_cmp_enabled = false
	end,
})

-- Spell language command
local function set_spell_lang(lang)
	local project_root = get_project_root()
	if not project_root then
		return
	end
	local spell_lang_file = project_root .. "/.nvim_spell_lang"
	vim.fn.writefile({ lang }, spell_lang_file)
	vim.opt_local.spelllang = lang
end

vim.api.nvim_create_user_command("SpellLang", function()
	vim.ui.select({ "en_us", "es" }, {
		prompt = "Select spell language:",
	}, function(choice)
		if choice then
			set_spell_lang(choice)
		end
	end)
end, {})

-- Plugin management commands (delegate to pack-mgmt module)
local pack = require("core.pack-mgmt")

-- User command for updating plugins (workaround for vim.pack.update() display bug)
vim.api.nvim_create_user_command("PackUpdate", function(opts)
	pack.update_all(opts.bang)
end, { desc = "Update all plugins", bang = true })

-- Check for available updates
vim.api.nvim_create_user_command("PackCheck", function()
	pack.check_updates()
end, { desc = "Check for plugin updates" })

-- Diagnose plugin fetch/connectivity failures
vim.api.nvim_create_user_command("PackDiagnose", function()
	pack.diagnose_fetch_failures()
end, { desc = "Diagnose plugin remote fetch failures" })

-- Update specific plugin
vim.api.nvim_create_user_command("PackUpdatePlugin", function(opts)
	if opts.args and opts.args ~= "" then
		local plugins = vim.pack.get()
		for _, plugin in ipairs(plugins) do
			if plugin.spec.name == opts.args or vim.fn.fnamemodify(plugin.path, ":t") == opts.args then
				pack.update_plugin(plugin.path)
				return
			end
		end
		vim.notify("Plugin not found: " .. opts.args, vim.log.levels.ERROR)
	else
		pack.update_picker()
	end
end, { desc = "Update specific plugin", nargs = "?" })

-- Clean unused plugins
vim.api.nvim_create_user_command("PackClean", function()
	pack.clean()
end, { desc = "Clean unused plugins" })

-- Sync plugins
vim.api.nvim_create_user_command("PackSync", function()
	pack.sync()
end, { desc = "Sync plugins (install + update + clean)" })

-- Show plugin status
vim.api.nvim_create_user_command("PackStatus", function()
	pack.status()
end, { desc = "Show plugin status" })

-- Check for plugin updates on startup (weekly)
vim.api.nvim_create_autocmd("VimEnter", {
	group = "personal",
	once = true,
	callback = function()
		vim.schedule(function()
			if pack.should_check_for_updates() then
				pack.check_updates()
			end
		end)
	end,
})

-- LSP progress indicator via OSC 9;4 terminal escape sequence
a.nvim_create_autocmd("LspProgress", {
	group = "personal",
	callback = function(ev)
		local value = ev.data.params.value or {}
		if not value.kind then
			return
		end

		local status = value.kind == "end" and 0 or 1
		local percent = value.percentage or 0

		local osc_seq = string.format("\27]9;4;%d;%d\a", status, percent)

		if os.getenv("TMUX") then
			osc_seq = string.format("\27Ptmux;\27%s\27\\", osc_seq)
		end

		io.stdout:write(osc_seq)
		io.stdout:flush()
	end,
})
