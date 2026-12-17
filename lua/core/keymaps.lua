-- Global keymaps. Plugin / LSP keymaps live next to their setup.
--
-- Builtin defaults worth knowing (no mapping needed):
--   gc / gcc        comment (treesitter-aware commentstring)
--   [q ]q [b ]b ... quickfix / buffer / ... navigation
--   [d ]d <C-w>d    diagnostics
--   Q, <C-LeftMouse> multicursor (0.13)
--   ZR / :restart   restart Nvim and restore the session (0.13)

local map = vim.keymap.set

-- leave insert mode
for _, lhs in ipairs { "jk", "kj", "JK", "KJ" } do
	map("i", lhs, "<Esc>")
end

-- cursor movement in insert mode
map("i", "<A-h>", "<Left>")
map("i", "<A-j>", "<Down>")
map("i", "<A-k>", "<Up>")
map("i", "<A-l>", "<Right>")
map("i", "<C-h>", "<Left>")
map("i", "<C-l>", "<Right>")

-- completion popup (like the old nvim-cmp setup):
--   <Tab>        accept the selected item, or the first one if none is selected.
--                Only an accept (= <C-y>) applies LSP auto-imports and expands snippets.
--   <C-j>/<C-k>  move through the items
-- Without a popup, <Tab>/<S-Tab> jump between snippet placeholders (the builtin
-- default this overrides) or insert a tab.
local pum = function()
	return vim.fn.pumvisible() == 1
end
map({ "i", "s" }, "<Tab>", function()
	if pum() then
		return vim.fn.complete_info({ "selected" }).selected == -1 and "<C-n><C-y>" or "<C-y>"
	elseif vim.snippet.active { direction = 1 } then
		return "<Cmd>lua vim.snippet.jump(1)<CR>"
	end
	return "<Tab>"
end, { expr = true, silent = true, desc = "Accept completion / next snippet placeholder" })
map({ "i", "s" }, "<S-Tab>", function()
	if pum() then
		return "<C-p>"
	elseif vim.snippet.active { direction = -1 } then
		return "<Cmd>lua vim.snippet.jump(-1)<CR>"
	end
	return "<S-Tab>"
end, { expr = true, silent = true, desc = "Previous completion item / snippet placeholder" })
map("i", "<C-j>", function()
	return pum() and "<C-n>" or "<C-j>"
end, { expr = true, desc = "Next completion item" })
map("i", "<C-k>", function()
	return pum() and "<C-p>" or "<C-k>"
end, { expr = true, desc = "Previous completion item" })
-- <CR> accepts like nvim-cmp's `confirm { select = true }`
map("i", "<CR>", function()
	if pum() then
		return vim.keycode(vim.fn.complete_info({ "selected" }).selected == -1 and "<C-n><C-y>" or "<C-y>")
	end
	local ok, npairs = pcall(require, "nvim-autopairs")
	-- autopairs_cr() already returns termcodes: `{|}` + <CR> opens an indented line between the pair
	return ok and npairs.autopairs_cr() or vim.keycode "<CR>"
end, { expr = true, replace_keycodes = false, desc = "Accept completion / newline" })
map("i", "<C-Space>", function()
	if #vim.lsp.get_clients { bufnr = 0, method = "textDocument/completion" } > 0 then
		vim.lsp.completion.get()
	else
		vim.api.nvim_feedkeys(vim.keycode "<C-n>", "n", false)
	end
end, { desc = "Trigger completion" })
-- scroll the completion documentation window (same directions as the old nvim-cmp maps)
local function scroll_docs(lines, fallback)
	return function()
		local win = pum() and vim.fn.complete_info({ "preview_winid" }).preview_winid
		if win and win > 0 and vim.api.nvim_win_is_valid(win) then
			vim.api.nvim_win_call(win, function()
				vim.cmd(("normal! %d%s"):format(math.abs(lines), vim.keycode(lines > 0 and "<C-e>" or "<C-y>")))
			end)
		else
			vim.api.nvim_feedkeys(vim.keycode(fallback), "n", false)
		end
	end
end
map("i", "<C-u>", scroll_docs(4, "<C-g>u<C-u>"), { desc = "Scroll completion docs down" })
map("i", "<C-d>", scroll_docs(-4, "<C-d>"), { desc = "Scroll completion docs up" })

-- comment lines above / below / at end of line (Comment.nvim's gcO / gco / gcA on top of builtin gc)
map("n", "gco", "o<Esc>Vcx<Esc><Cmd>normal gcc<CR>fxa<BS>", { desc = "Add comment below" })
map("n", "gcO", "O<Esc>Vcx<Esc><Cmd>normal gcc<CR>fxa<BS>", { desc = "Add comment above" })
map("n", "gcA", function()
	local left, right = vim.bo.commentstring:match "^(.-)%%s(.-)$"
	if not left then
		return
	end
	local line = vim.api.nvim_get_current_line():gsub("%s+$", "")
	local text = line .. (line == "" and "" or " ") .. left
	vim.api.nvim_set_current_line(text .. right)
	vim.api.nvim_win_set_cursor(0, { vim.fn.line ".", #text })
	if right == "" then
		vim.cmd "startinsert!"
	else
		vim.cmd.startinsert()
	end
end, { desc = "Add comment at end of line" })

-- windows
map("n", "<leader>vs", "<C-w>v<C-w>l", { desc = "Vertical split" })
map("n", "<leader>hs", "<C-w>s", { desc = "Horizontal split" })
map("n", "<leader>vsa", "<cmd>vert sba<cr>", { desc = "Vertical split all buffers" })
map("n", "<C-h>", "<C-w>h")
map("n", "<C-j>", "<C-w>j")
map("n", "<C-k>", "<C-w>k")
-- <C-l> is also the builtin "clear multicursors" key (0.13): keep both behaviours
map("n", "<C-l>", function()
	vim.api.nvim_buf_clear_namespace(0, vim.api.nvim_create_namespace "nvim.multicursor", 0, -1)
	vim.cmd.wincmd "l"
end)

-- buffers / tabs
map("n", "<up>", "<cmd>bprev<cr>")
map("n", "<down>", "<cmd>bnext<cr>")
map("n", "<right>", "<cmd>tabnext<cr>")
map("n", "<left>", "<cmd>tabprev<cr>")
map({ "n", "x", "o" }, "<leader>tn", "<cmd>tabnew<cr>", { desc = "New tab" })
map({ "n", "x", "o" }, "<leader>tc", "<cmd>tabclose<cr>", { desc = "Close tab" })
for i = 1, 9 do
	map({ "n", "x", "o" }, "<leader>" .. i, i .. "gt", { silent = true })
end
map({ "n", "x", "o" }, "<leader>0", "<cmd>tabonly<cr>", { silent = true })

-- search: very magic, keep matches centered
map({ "n", "x" }, "/", "/\\v")
map({ "n", "x" }, "?", "?\\v")
for _, lhs in ipairs { "n", "N", "*", "#", "g*", "g#", "<C-o>", "<C-i>" } do
	map("n", lhs, lhs .. "zz", { silent = true })
end
map("n", "<BS>", '<cmd>let @/=""<cr>', { desc = "Clear search pattern" })

-- folds: echo the fold level after changing it
for _, lhs in ipairs { "zr", "zm", "zR", "zM" } do
	map("n", lhs, lhs .. "<cmd>echo &foldlevel<cr>")
end

-- keep the selection after indenting
map("x", "<", "<gv")
map("x", ">", ">gv")

-- system clipboard (the unnamed register stays separate)
map({ "n", "x" }, "<leader>y", '"+y', { desc = "Yank to clipboard" })
map("x", "<leader>yy", '"+y', { desc = "Yank to clipboard" })
map("x", "<RightMouse>", '"+y')
map({ "n", "x" }, "<leader>p", '"+gP', { desc = "Paste from clipboard" })
map("n", "Y", "y$")
map("n", "<leader>cp", function()
	local path = vim.fn.expand "%:~:."
	vim.fn.setreg("+", path)
	vim.notify("copied: " .. path)
end, { desc = "Copy relative file path" })

-- toggles
map("n", "<leader>lt", function()
	vim.wo.list = not vim.wo.list
end, { desc = "Toggle list chars" })
map("n", "<leader>tw", function()
	vim.wo.wrap = not vim.wo.wrap
end, { desc = "Toggle wrap" })

-- write / quit
map("n", "<leader>s", "<cmd>w<cr>", { desc = "Write" })
map("x", "<leader>s", ":sort<cr>", { desc = "Sort lines" })
map("n", "<leader>w", "<cmd>wq<cr>", { desc = "Write and quit" })
map("n", "<leader>wq", "<cmd>wq<cr>", { desc = "Write and quit" })
map({ "n", "x", "o" }, "<leader>q", "<cmd>q<cr>", { desc = "Quit window" })
map({ "n", "x", "o" }, "<leader>x", "<cmd>qa!<cr>", { desc = "Quit all, discard changes" })

-- files: builtin read-only directory browser (`:h dir`)
map("n", "-", "<Plug>(nvim-dir-up)", { desc = "Open parent directory" })
-- toggles like the old neo-tree mapping: a second press returns to the file
map("n", "<leader>f", function()
	if vim.bo.filetype == "directory" and vim.fn.bufexists(0) == 1 then
		vim.cmd.buffer "#"
	else
		vim.cmd.edit(vim.fn.fnameescape(vim.fn.expand "%:p:h"))
	end
end, { desc = "Toggle directory listing of the current file" })

-- builtin undo tree (0.12+)
map("n", "<leader>u", "<cmd>Undotree<cr>", { desc = "Undo tree" })
