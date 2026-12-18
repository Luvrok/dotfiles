-- the theme of the desktop (modules/nixos/appearance). nix writes the
-- configured one into host.lua; theme-apply rewrites the cache file, and a
-- running nvim switches with apply() (the script calls it over the server
-- socket), so a new shell and a live session end up on the same colorscheme.
-- the plugins that paint their own colors listen for the User DesktopTheme
-- event apply() fires, and set themselves up again from the palette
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

-- one palette color, read when asked
function M.color(name, fallback)
	local palette = M.current().palette
	return (palette and palette[name]) or fallback
end

-- a colorscheme drawn from the desktop palette, for the themes without an
-- upstream nvim scheme (cursor). the others keep their own scheme
local function desktop()
	local p = M.current().palette or {}
	local function c(name, fallback)
		return p[name] or fallback
	end
	local function hl(group, opts)
		vim.api.nvim_set_hl(0, group, opts)
	end

	vim.cmd("hi clear")
	if vim.fn.exists("syntax_on") == 1 then
		vim.cmd("syntax reset")
	end
	vim.o.termguicolors = true
	vim.g.colors_name = "desktop"

	local fg, bg = c("fg", "#e4e4e4"), c("bg", "#181818")
	local bg1, bg2, bg3 = c("bg1", "#141414"), c("bg2", "#262626"), c("bg3", "#333333")
	local border, fg2, gray, dim = c("border", "#363636"), c("fg2", "#b8b8b8"), c("gray", "#6b6b6b"), c("dim", "#9a9a9a")
	local sel, selFg = c("sel", "#8a8a8a"), c("selFg", "#141414")
	local red, orange, yellow = c("red", "#e34671"), c("orange", "#d2943e"), c("yellow", "#f1b467")
	local green, blue, purple, aqua = c("green", "#3fa266"), c("blue", "#81a1c1"), c("purple", "#aaa0fa"), c("aqua", "#82d2ce")

	hl("Normal", { fg = fg, bg = bg })
	hl("NormalNC", { fg = fg, bg = bg })
	hl("NormalFloat", { fg = fg, bg = bg2 })
	hl("FloatBorder", { fg = border, bg = bg2 })
	hl("FloatTitle", { fg = sel, bg = bg2, bold = true })
	hl("Cursor", { fg = bg, bg = fg })
	hl("CursorLine", { bg = bg2 })
	hl("CursorColumn", { bg = bg2 })
	hl("CursorLineNr", { fg = sel, bold = true })
	hl("LineNr", { fg = gray })
	hl("SignColumn", { bg = bg })
	hl("ColorColumn", { bg = bg1 })
	hl("Visual", { bg = bg3 })
	hl("VisualNOS", { bg = bg3 })
	hl("Search", { fg = selFg, bg = sel })
	hl("IncSearch", { fg = selFg, bg = sel })
	hl("CurSearch", { fg = selFg, bg = sel })
	hl("MatchParen", { fg = sel, bold = true })
	hl("Pmenu", { fg = fg, bg = bg2 })
	hl("PmenuSel", { fg = selFg, bg = sel })
	hl("PmenuSbar", { bg = bg1 })
	hl("PmenuThumb", { bg = bg3 })
	hl("StatusLine", { fg = fg, bg = bg2 })
	hl("StatusLineNC", { fg = dim, bg = bg1 })
	hl("TabLine", { fg = dim, bg = bg1 })
	hl("TabLineSel", { fg = fg, bg = bg2, bold = true })
	hl("Directory", { fg = blue })
	hl("Title", { fg = sel, bold = true })

	hl("Comment", { fg = dim, italic = true })
	hl("Constant", { fg = purple })
	hl("String", { fg = green })
	hl("Character", { fg = green })
	hl("Number", { fg = purple })
	hl("Boolean", { fg = purple })
	hl("Identifier", { fg = fg })
	hl("Function", { fg = blue })
	hl("Statement", { fg = red })
	hl("Keyword", { fg = red })
	hl("Conditional", { fg = red })
	hl("Repeat", { fg = red })
	hl("Label", { fg = red })
	hl("Operator", { fg = fg2 })
	hl("PreProc", { fg = orange })
	hl("Include", { fg = orange })
	hl("Define", { fg = orange })
	hl("Macro", { fg = orange })
	hl("Type", { fg = yellow })
	hl("StorageClass", { fg = yellow })
	hl("Structure", { fg = yellow })
	hl("Special", { fg = aqua })
	hl("SpecialChar", { fg = aqua })
	hl("Delimiter", { fg = fg2 })
	hl("Underlined", { underline = true })
	hl("Error", { fg = red, bold = true })
	hl("Todo", { fg = selFg, bg = sel, bold = true })
	hl("ErrorMsg", { fg = red })
	hl("WarningMsg", { fg = yellow })

	hl("DiagnosticError", { fg = red })
	hl("DiagnosticWarn", { fg = yellow })
	hl("DiagnosticInfo", { fg = blue })
	hl("DiagnosticHint", { fg = aqua })
	hl("DiagnosticOk", { fg = green })
	hl("DiffAdd", { fg = green })
	hl("DiffChange", { fg = yellow })
	hl("DiffDelete", { fg = red })
	hl("DiffText", { fg = orange, bold = true })
end

-- the splits are separated by a one-cell blank, not a bar: the colorscheme
-- gives WinSeparator a background and fillchars.vert is a space, which reads
-- as a grey strip between neo-tree and the buffer. set after every scheme
local function separator()
	vim.api.nvim_set_hl(0, "WinSeparator", { fg = "NONE", bg = "NONE" })
end

-- the mode indicator (modicator.nvim) in the palette too. set after the
-- colorscheme, which clears every group
local function modes()
	local function fg(group, name, fallback)
		vim.api.nvim_set_hl(0, group, { fg = M.color(name, fallback) })
	end
	fg("NormalMode", "sel", "#d65d0e")
	fg("InsertMode", "green", "#98971a")
	fg("VisualMode", "yellow", "#d79921")
	fg("CommandMode", "bg", "#282828")
	fg("ReplaceMode", "red", "#cc241d")
	fg("SelectMode", "blue", "#458588")
end

-- neo-tree: one gray for every icon, and a color of its own for folders
-- with changes, so they do not read as files with the same git status
local function tree()
	local function fg(group, name, fallback)
		vim.api.nvim_set_hl(0, group, { fg = M.color(name, fallback) })
	end
	fg("NeoTreeFileIcon", "dim", "#928374")
	fg("NeoTreeDirectoryIcon", "dim", "#928374")
	fg("NeoTreeGitDirectory", "blue", "#458588")
end

function M.apply()
	local theme = M.current()
	vim.o.background = theme.mode == "light" and "light" or "dark"
	if theme.nvim == "desktop" then
		desktop()
	else
		pcall(vim.cmd.colorscheme, theme.nvim)
	end
	separator()
	modes()
	tree()
	vim.api.nvim_exec_autocmds("User", { pattern = "DesktopTheme" })
end

-- the name of the chosen colorscheme, for the spec that sets its own
function M.nvim()
	return M.current().nvim
end

return M
