-- the yatline colors of the desktop (modules/nixos/appearance): the
-- gruvbox-dark palette, fixed at build time
local yatline_theme = {
	section_separator_open = "",
	section_separator_close = "",
	inverse_separator_open = "",
	inverse_separator_close = "",
	part_separator_open = "",
	part_separator_close = "",

	style_a = {
		fg = "#171717",
		bg_mode = {
			normal = "#a89984",
			select = "#458588",
			un_set = "#fe8019",
		},
	},
	style_b = { bg = "#3a3a3a", fg = "#ebdbb2" },
	style_c = { bg = "#262626", fg = "#a89984" },

	permissions_t_fg = "#98971a",
	permissions_r_fg = "#d79921",
	permissions_w_fg = "#cc241d",
	permissions_x_fg = "#689d6a",
	permissions_s_fg = "#a89984",

	selected = { icon = "󰻭", fg = "#d79921" },
	copied = { icon = "", fg = "#98971a" },
	cut = { icon = "", fg = "#cc241d" },
	files = { icon = "", fg = "#458588" },
	filtereds = { icon = "", fg = "#d3869b" },

	total = { icon = "󰮍", fg = "#d79921" },
	success = { icon = "", fg = "#98971a" },
	failed = { icon = "", fg = "#cc241d" },

	branch_color = "#458588",
	remote_branch_color = "#d3869b",
	tag_color = "#689d6a",
	commit_color = "#d3869b",
	behind_remote_color = "#fe8019",
	ahead_remote_color = "#689d6a",
	stashes_color = "#d3869b",
	state_color = "#cc241d",
	staged_color = "#d79921",
	unstaged_color = "#fe8019",
	untracked_color = "#689d6a",
}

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
	theme = yatline_theme,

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
