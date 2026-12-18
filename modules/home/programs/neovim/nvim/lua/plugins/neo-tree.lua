-- changed directories use their own highlight (gruvbox.lua) instead of the
-- changed-file color of the work inside them, so folders stand apart
local function name(config, node, state)
	local item = require("neo-tree.sources.common.components").name(config, node, state)
	if node.type == "directory" and node:get_depth() > 1 then
		local status = state.components.git_status({}, node, state)
		local highlight = status and (status.highlight or (status[1] and status[1].highlight))
		if highlight and highlight ~= "NeoTreeGitIgnored" then
			item.highlight = "NeoTreeGitDirectory"
		end
	end
	return item
end

-- file icons come from mini.icons, but the provider gives every glyph the
-- same gray group; the directory glyphs are not colored by the provider
local function file_icon(icon, node)
	if node.type == "file" then
		local ok, icons = pcall(require, "mini.icons")
		if ok then
			local glyph = icons.get("file", node.name)
			if glyph then
				icon.text = glyph
			end
		end
	end
	icon.highlight = node.type == "directory" and "NeoTreeDirectoryIcon" or "NeoTreeFileIcon"
end

return {
	"nvim-neo-tree/neo-tree.nvim",
	branch = "v3.x",
	lazy = false,
	dependencies = {
		"nvim-lua/plenary.nvim",
		"MunifTanjim/nui.nvim",
	},
	keys = {
		{ "<C-n>", ":Neotree toggle left<CR>" },
	},
	opts = {
		window = {
			position = "left",
			width = 40,
		},
		close_if_last_window = true,
		-- the path is above the tree, in bufferline's offset
		hide_root_node = true,
		filesystem = {
			components = {
				name = name,
			},
			filtered_items = {
				visible = true,
				never_show = { ".git" },
			},
			window = {
				mappings = {
					["u"] = "navigate_up",
					["."] = "set_root",
					["q"] = function()
						vim.cmd("confirm qall")
					end,
				},
			},
			follow_current_file = { enabled = true },
		},
		default_component_configs = {
			diagnostics = {
				signs = false,
				symbols = {
					hint = "",
					info = "",
					warn = "",
					error = "E",
				},
			},
			icon = {
				enabled = true,
				provider = file_icon,
				use_filtered_colors = false,
			},
			indent = {
				with_markers = false,
				indent_marker = " ",
				last_indent_marker = " ",
				indent_size = 1,
			},
			git_status = {
				symbols = {
					added = "A",
					modified = "M",
					deleted = "D",
					renamed = "R",
					untracked = "U",
					ignored = "I",
					unstaged = "U",
					staged = "S",
					conflict = "C",
				},
				align = "right",
			},
		},
	},
}
