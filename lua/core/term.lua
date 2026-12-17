-- Floating terminals on top of the builtin :terminal (replaces FTerm.nvim).

local M = {}

---@type table<string, {buf: integer?, win: integer?}>
local terms = {}

local function open_float(buf, scale)
	local width = math.floor(vim.o.columns * scale)
	local height = math.floor(vim.o.lines * scale)
	return vim.api.nvim_open_win(buf, true, {
		relative = "editor",
		width = width,
		height = height,
		col = math.floor((vim.o.columns - width) / 2),
		row = math.floor((vim.o.lines - height) / 2),
		style = "minimal",
	})
end

--- Toggle a named floating terminal running `cmd` (default: the user's $SHELL;
--- 'shell' is forced to sh for fish users, see core/options.lua).
---@param name string
---@param cmd string|string[]?
---@param scale number? fraction of the editor size
function M.toggle(name, cmd, scale)
	local t = terms[name] or {}
	terms[name] = t

	if t.win and vim.api.nvim_win_is_valid(t.win) then
		vim.api.nvim_win_hide(t.win)
		t.win = nil
		return
	end

	local fresh = not (t.buf and vim.api.nvim_buf_is_valid(t.buf))
	if fresh then
		t.buf = vim.api.nvim_create_buf(false, true)
	end
	t.win = open_float(t.buf, scale or 0.8)
	if fresh then
		local shell = vim.env.SHELL
		vim.fn.jobstart(cmd or (shell and shell ~= "" and { shell }) or vim.o.shell, {
			term = true,
			on_exit = function()
				-- close the float when the program exits (e.g. quitting gitui)
				vim.schedule(function()
					if t.win and vim.api.nvim_win_is_valid(t.win) then
						vim.api.nvim_win_close(t.win, true)
					end
					if t.buf and vim.api.nvim_buf_is_valid(t.buf) then
						vim.api.nvim_buf_delete(t.buf, { force = true })
					end
					t.win, t.buf = nil, nil
				end)
			end,
		})
	end
	vim.cmd.startinsert()
end

function M.setup()
	local map = vim.keymap.set
	map({ "n", "t" }, "<A-i>", function()
		M.toggle "shell"
	end, { desc = "Toggle floating terminal" })
	if vim.fn.executable "gitui" == 1 then
		map({ "n", "t" }, "<A-j>", function()
			M.toggle("gitui", "gitui", 0.9)
		end, { desc = "Toggle gitui" })
	end
end

return M
