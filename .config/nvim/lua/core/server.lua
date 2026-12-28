---| Server profile (vim.g.server) -----------------------------
-- Headless hosts reached over SSH. Yanks travel to the local terminal's
-- clipboard with OSC 52. Paste returns the last yank instead of querying the
-- terminal, which many refuse; use the terminal's paste for local text.

local osc52 = require("vim.ui.clipboard.osc52")
local last = { {}, "v" }

local function copy(reg)
	local send = osc52.copy(reg)
	return function(lines, regtype)
		last = { lines, regtype }
		send(lines)
	end
end

local function paste()
	return last
end

vim.g.clipboard = {
	name = "osc52-copy",
	copy = { ["+"] = copy("+"), ["*"] = copy("*") },
	paste = { ["+"] = paste, ["*"] = paste },
}
