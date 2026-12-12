return {
	"nvim-lualine/lualine.nvim",
	lazy = false,
	config = function()
		-- the statusline takes the desktop palette (lua/theme.lua) and sets itself
		-- up again on every theme switch. the text on a coloured section is
		-- selFg, the text on the accent of the palette
		local look = require("theme")

		local function setup()
			-- gruvbox keeps the greys the statusline was tuned on; the other
			-- schemes take the desktop palette
			local gruvbox = look.nvim() == "gruvbox"
			local colors = {
				accent = look.color("sel", "#d65d0e"),
				accent_soft = look.color("sel", "#af3f05"),
				accent_dim = look.color("bg3", "#8f3f1f"),

				on_accent = gruvbox and "#ebdbb2" or look.color("selFg", "#ebdbb2"),
				fg = look.color("fg", "#ebdbb2"),
				dim = look.color("dim", "#928374"),

				bg_l1 = gruvbox and "#121212" or look.color("bg1", "#121212"),
				bg_l2 = gruvbox and "#202020" or look.color("bg", "#202020"),
				bg_l3 = gruvbox and "#282828" or look.color("bg2", "#282828"),

				red = look.color("red", "#cc241d"),
				green = look.color("green", "#98971a"),
				yellow = look.color("yellow", "#d79921"),
				blue = look.color("blue", "#458588"),
			}

			local theme = {
				normal = {
					a = { bg = colors.accent, fg = colors.on_accent },
					b = { bg = colors.bg_l3, fg = colors.fg },
					c = { bg = colors.bg_l2, fg = colors.fg },
				},

				insert = {
					a = { bg = colors.green, fg = colors.on_accent },
					b = { bg = colors.bg_l3, fg = colors.fg },
					c = { bg = colors.bg_l2, fg = colors.fg },
				},

				visual = {
					a = { bg = colors.yellow, fg = colors.on_accent },
					b = { bg = colors.bg_l2, fg = colors.fg },
					c = { bg = colors.bg_l1, fg = colors.fg },
				},

				command = {
					a = { bg = colors.bg_l3, fg = colors.fg },
					b = { bg = colors.bg_l2, fg = colors.fg },
					c = { bg = colors.bg_l1, fg = colors.fg },
				},

				replace = {
					a = { bg = colors.red, fg = colors.on_accent },
					b = { bg = colors.bg_l2, fg = colors.fg },
					c = { bg = colors.bg_l1, fg = colors.fg },
				},

				inactive = {
					a = { bg = colors.blue, fg = colors.on_accent },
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
		end

		setup()
		vim.api.nvim_create_autocmd("User", { pattern = "DesktopTheme", callback = setup })
	end,
}
