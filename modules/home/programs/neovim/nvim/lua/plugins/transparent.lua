return {
	"xiyaowong/transparent.nvim",
	lazy = false,
	priority = 1001,
	init = function()
		-- the plugin keeps its on/off state in a cache file under stdpath
		-- ("data"), not in opts: on a machine without that file the first
		-- require turns it off and the background stays solid. set the flag
		-- before the plugin loads
		vim.g.transparent_enabled = true
	end,
	opts = {
		groups = {
			"Normal",
			"NormalNC",
			"NormalFloat",
		},
		exclude_groups = {
			"CursorLine",
			"CursorLineNr",
			"Visual",
			"VisualNOS",
			"Search",
			"IncSearch",
			"Pmenu",
			"PmenuSel",
			"StatusLine",
			"StatusLineNC",
			"WinSeparator",
			"SignColumn",
			"LineNr",
			"EndOfBuffer",
			"FoldColumn",
		},
	},
}
