-- the yatline colors of the desktop theme (modules/nixos/appearance). the
-- file comes through the state link, like the flavor; without it (a fresh
-- home) the gruvbox plugin is the fallback
local function yatline_theme()
	local path = (os.getenv("HOME") or "") .. "/.local/state/hypr-theme/yazi/yatline.lua"
	local ok, colors = pcall(dofile, path)
	if ok and type(colors) == "table" then
		return colors
	end
	return require("yatline-gruvbox"):setup("dark")
end

require("smart-enter"):setup { open_multi = true }

require("bunny"):setup({
  hops = {
    { key = "/",          path = "/",                                    },
    { key = "t",          path = "/tmp",                                 },
    { key = "h",          path = "~/HOME",         desc = "Home"         },
		{ key = "m",          path = "/media/outer-1", desc = "Home"         },
		{ key = "d",          path = "~/HOME/infra/dotfiles", desc = "dotfiles"         },
		{ key = "p",          path = "~/HOME/projects", desc = "projects"         },
    { key = { "l", "s" }, path = "~/.local/share", desc = "Local share"  },
    { key = { "l", "b" }, path = "~/.local/bin",   desc = "Local bin"    },
    { key = { "l", "t" }, path = "~/.local/state", desc = "Local state"  },
    -- key and path attributes are required, desc is optional
  },
  desc_strategy = "path", -- If desc isn't present, use "path" or "filename", default is "path"
  ephemeral = false, -- Enable ephemeral hops, default is true
  tabs = false, -- Enable tab hops, default is true
  notify = false, -- Notify after hopping, default is false
  fuzzy_cmd = "fzf", -- Fuzzy searching command, default is "fzf"
})

require("full-border"):setup({
	set = "plain",
})

require("yatline"):setup({
	theme = yatline_theme(),

	section_separator = { open = "", close = "" },
	part_separator = { open = "", close = "" },
	inverse_separator = { open = "tab", close = "" },

	tab_width = 20,

	show_background = false,

	display_header_line = true,
	display_status_line = true,

	header_line = {
		left = {
			section_a = {
				{
					type = "string",
					custom = false,
					name = "tab_path",
					params = { trimed = false, max_length = 24, trim_length = 10 },
				},
			},
			section_b = {},
			section_c = {},
		},
		right = {
			section_a = {
				{ type = "string", custom = false, name = "date", params = { "%A, %d %B %Y" } },
			},
			section_b = {},
			section_c = {},
		},
	},

	status_line = {
		left = {
			section_a = {
				{ type = "string", custom = false, name = "tab_mode" },
			},
			section_b = {
				{ type = "string", custom = false, name = "hovered_size" },
			},
			section_c = {
				{ type = "string", custom = false, name = "hovered_name" },
			},
		},
		right = {
			section_a = {},
			section_b = {
				{ type = "string", custom = false, name = "cursor_percentage" },
			},
			section_c = {
				{ type = "coloreds", custom = false, name = "permissions" },
			},
		},
	},
})

require("githead"):setup({
	branch_prefix = "on",
	branch_symbol = " ",
	branch_borders = "()",
})
