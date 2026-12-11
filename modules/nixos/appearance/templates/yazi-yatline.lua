-- the yatline colors of the desktop theme (modules/nixos/appearance). yazi
-- reads this through ~/.local/state/hypr-theme at start, like its flavor
-- (templates/yazi-yatline.lua in the appearance module fills the tokens)
return {
	-- yatline
	section_separator_open = "",
	section_separator_close = "",
	inverse_separator_open = "",
	inverse_separator_close = "",
	part_separator_open = "",
	part_separator_close = "",

	style_a = {
		fg = "@bg@",
		bg_mode = {
			normal = "@fg2@",
			select = "@blue@",
			un_set = "@orange@",
		},
	},
	style_b = { bg = "@bg3@", fg = "@fg@" },
	style_c = { bg = "@bg2@", fg = "@fg2@" },

	permissions_t_fg = "@green@",
	permissions_r_fg = "@yellow@",
	permissions_w_fg = "@red@",
	permissions_x_fg = "@aqua@",
	permissions_s_fg = "@fg2@",

	selected = { icon = "󰻭", fg = "@yellow@" },
	copied = { icon = "", fg = "@green@" },
	cut = { icon = "", fg = "@red@" },
	files = { icon = "", fg = "@blue@" },
	filtereds = { icon = "", fg = "@purple@" },

	total = { icon = "󰮍", fg = "@yellow@" },
	success = { icon = "", fg = "@green@" },
	failed = { icon = "", fg = "@red@" },

	-- yatline-githead
	branch_color = "@blue@",
	remote_branch_color = "@purple@",
	tag_color = "@aqua@",
	commit_color = "@purple@",
	behind_remote_color = "@orange@",
	ahead_remote_color = "@aqua@",
	stashes_color = "@purple@",
	state_color = "@red@",
	staged_color = "@yellow@",
	unstaged_color = "@orange@",
	untracked_color = "@aqua@",
}
