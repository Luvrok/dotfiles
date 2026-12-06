-- the chat in the editor talks to the same opencode service as the terminal
-- and the desktop app: the model, the agents, the skills and the permissions
-- are the config in modules/home/programs/opencode. the panel on the right is
-- the regular tui in a terminal, so sessions, file mentions and commands work
-- as usual; ask sends the cursor or the selection as the context (@this).
-- saved files are what opencode reads, save before asking
local opencode_cmd = "opencode"

-- the panel opens on the right and does not steal the focus on start; typing
-- in it goes to the tui, so the terminal mode keys apply there
local term_opts = {
	win = { position = "right", enter = false },
}

return {
	"nickjvandyke/opencode.nvim",
	-- no version: main is the branch that speaks the v2 server api
	keys = {
		{
			"<leader>aa",
			function()
				require("opencode").ask("@this: ")
			end,
			mode = { "n", "x" },
			desc = "Ask OpenCode about this",
		},
		{
			"<leader>as",
			function()
				require("opencode").select()
			end,
			mode = { "n", "x" },
			desc = "OpenCode menu",
		},
		{
			"<leader>at",
			function()
				require("snacks.terminal").toggle(opencode_cmd, term_opts)
			end,
			desc = "Toggle OpenCode panel",
		},
	},
	config = function()
		-- snacks.input and snacks.picker, enabled in snacks.lua, draw ask and
		-- select; a missing server is started in the same right panel
		vim.g.opencode_opts = {
			server = {
				start = function()
					require("snacks.terminal").open(opencode_cmd, term_opts)
				end,
			},
		}
	end,
}
