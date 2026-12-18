local signs = {
	add = { text = "┃" },
	change = { text = "┃" },
	delete = { text = "_" },
	topdelete = { text = "‾" },
	changedelete = { text = "~" },
	untracked = { text = "┆" },
}

-- a side-by-side diff in its own tab: the chosen revision on the left, the
-- working buffer on the right, unchanged lines folded. gitsigns opens the
-- revision split; the helper closes the tab on the next call and replaces
-- it when another revision is picked
local diff_tab ---@type integer?

local function close_diff()
	if diff_tab and vim.api.nvim_tabpage_is_valid(diff_tab) then
		if vim.api.nvim_get_current_tabpage() == diff_tab then
			vim.cmd("tabclose")
			diff_tab = nil
			return true
		end
		local ok = pcall(vim.cmd, "tabclose " .. vim.api.nvim_tabpage_get_number(diff_tab))
		if ok then
			diff_tab = nil
			return true
		end
	end
	local closed = false
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		local name = vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win))
		if name:match("^gitsigns://") then
			pcall(vim.api.nvim_win_close, win, true)
			closed = true
		end
	end
	if closed then
		diff_tab = nil
		return true
	end
	return false
end

local function show_diff(base)
	if close_diff() and base == nil then
		return
	end
	local src_buf = vim.api.nvim_get_current_buf()
	vim.cmd("tabnew")
	local blank = vim.api.nvim_get_current_buf()
	local tab = vim.api.nvim_get_current_tabpage()
	vim.api.nvim_win_set_buf(0, src_buf)
	if blank ~= src_buf and vim.api.nvim_buf_is_valid(blank) then
		pcall(vim.api.nvim_buf_delete, blank, { force = true })
	end
	diff_tab = tab
	require("gitsigns").diffthis(base or "HEAD", { unified = false })
end

return {
	"lewis6991/gitsigns.nvim",
	event = "BufReadPre",
	opts = {
		signs = signs,
		signs_staged = signs,
		signs_staged_enable = true,
		max_file_length = 40000,
		on_attach = function(buf)
			local gs = require("gitsigns")
			local map = function(mode, lhs, rhs, desc)
				vim.keymap.set(mode, lhs, rhs, { buffer = buf, silent = true, desc = desc })
			end
			map("n", "]h", function()
				gs.nav_hunk("next")
			end, "Next hunk")
			map("n", "[h", function()
				gs.nav_hunk("prev")
			end, "Previous hunk")
			map("n", "<leader>hs", gs.stage_hunk, "Stage hunk")
			map("n", "<leader>hr", gs.reset_hunk, "Reset hunk")
			map("x", "<leader>hs", function()
				gs.stage_hunk({ vim.fn.line("."), vim.fn.line("v") })
			end, "Stage lines")
			map("x", "<leader>hr", function()
				gs.reset_hunk({ vim.fn.line("."), vim.fn.line("v") })
			end, "Reset lines")
			map("n", "<leader>hp", gs.preview_hunk_inline, "Preview hunk")
			map("n", "<leader>hd", function()
				show_diff(nil)
			end, "Diff vs HEAD")
			map("n", "<leader>hl", function()
				Snacks.picker.git_log_file({
					confirm = function(picker, item)
						local commit = item and item.commit
						picker:close()
						if commit then
							vim.schedule(function()
								show_diff(commit)
							end)
						end
					end,
				})
			end, "Diff vs commit")
			map("n", "<leader>hb", function()
				gs.blame_line({ full = true })
			end, "Blame line")
			map({ "o", "x" }, "ih", gs.select_hunk, "Hunk")
		end,
	},
}
