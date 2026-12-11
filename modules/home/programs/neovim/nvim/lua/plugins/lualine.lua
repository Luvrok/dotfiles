return {
	"nvim-lualine/lualine.nvim",
	lazy = false,
	config = function()
		-- the desktop palette (lua/theme.lua), not a fixed gruvbox table:
		-- a theme switch is a restart away for the statusline
		local look = require("theme")
		local colors = {
			accent = look.color("sel", "#d65d0e"),
			accent_soft = look.color("sel", "#af3f05"),
			accent_dim = look.color("bg3", "#8f3f1f"),

			fg = look.color("fg", "#ebdbb2"),
			dim = look.color("dim", "#928374"),

			bg_l1 = look.color("bg1", "#121212"),
			bg_l2 = look.color("bg", "#202020"),
			bg_l3 = look.color("bg2", "#282828"),

			red = look.color("red", "#cc241d"),
			green = look.color("green", "#98971a"),
			yellow = look.color("yellow", "#d79921"),
			blue = look.color("blue", "#458588"),
		}

		local theme = {
			normal = {
				a = { bg = colors.accent, fg = colors.fg },
				b = { bg = colors.bg_l3, fg = colors.fg },
				c = { bg = colors.bg_l2, fg = colors.fg },
			},

			insert = {
				a = { bg = colors.green, fg = colors.fg },
				b = { bg = colors.bg_l3, fg = colors.fg },
				c = { bg = colors.bg_l2, fg = colors.fg },
			},

			visual = {
				a = { bg = colors.yellow, fg = colors.fg },
				b = { bg = colors.bg_l2, fg = colors.fg },
				c = { bg = colors.bg_l1, fg = colors.fg },
			},

			command = {
				a = { bg = colors.bg_l3, fg = colors.fg },
				b = { bg = colors.bg_l2, fg = colors.fg },
				c = { bg = colors.bg_l1, fg = colors.fg },
			},

			replace = {
				a = { bg = colors.red, fg = colors.fg },
				b = { bg = colors.bg_l2, fg = colors.fg },
				c = { bg = colors.bg_l1, fg = colors.fg },
			},

			inactive = {
				a = { bg = colors.blue, fg = colors.fg },
				b = { bg = colors.bg_l2, fg = colors.fg },
				c = { bg = colors.bg_l1, fg = colors.fg },
			},
		}

		require("lualine").setup({
			options = {
				icons_enabled = false,
				theme = theme,
				component_separators = { left = "", right = "" },
				section_separators = { left = "", right = "" },
			},
			sections = {
				lualine_x = { "filetype" },
			},
		})
	end,
}
