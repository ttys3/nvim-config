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
map("n", "<leader>f", "<cmd>edit %:p:h<cr>", { desc = "Browse current file's directory" })

-- builtin undo tree (0.12+)
map("n", "<leader>u", "<cmd>Undotree<cr>", { desc = "Undo tree" })
