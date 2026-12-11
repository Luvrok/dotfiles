-- the theme of the desktop (modules/nixos/appearance). nix writes the
-- configured one into host.lua; theme-apply rewrites the cache file, and a
-- running nvim switches with apply() (the script calls it over the server
-- socket), so a new shell and a live session end up on the same colorscheme
local M = {}

local function file()
	return (vim.env.XDG_CACHE_HOME or (vim.env.HOME .. "/.cache")) .. "/hypr-theme/theme.json"
end

-- the theme-apply copy, or what nix built in
function M.current()
	local ok, f = pcall(io.open, file(), "r")
	if ok and f then
		local data = f:read("*a")
		f:close()
		local decoded, t = pcall(vim.json.decode, data)
		if decoded and t and t.nvim then
			return t
		end
	end
	return require("host").theme or { nvim = "gruvbox", mode = "dark" }
end

function M.apply()
	local theme = M.current()
	vim.o.background = theme.mode == "light" and "light" or "dark"
	pcall(vim.cmd.colorscheme, theme.nvim)
end

-- the name of the chosen colorscheme, for the spec that sets its own
function M.nvim()
	return M.current().nvim
end

return M
