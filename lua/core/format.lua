-- Formatting: external CLI formatters where the project standard is not an LSP
-- feature (stylua), LSP formatting otherwise. Replaces formatter.nvim.
--
-- Format-on-save is limited to filetypes with a single canonical style (gofmt,
-- rustfmt, stylua). Everything else is formatted on demand with <leader>F, so
-- saving a hand-edited YAML/JSON file written by an AI agent does not rewrite it.

local M = {}

---@type table<string, fun(path: string): string[]>
local external = {
	lua = function(path)
		return { "stylua", "--search-parent-directories", "--stdin-filepath", path, "-" }
	end,
}

local on_save = { go = true, rust = true, lua = true }

---@param buf integer
---@return boolean ok
local function format_external(buf, cmd)
	if vim.fn.executable(cmd[1]) == 0 then
		return false
	end
	local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	local input = table.concat(lines, "\n") .. "\n"
	local res = vim.system(cmd, { stdin = input, text = true }):wait(5000)
	if res.code ~= 0 then
		vim.notify(("%s failed: %s"):format(cmd[1], vim.trim(res.stderr or "")), vim.log.levels.WARN)
		return true -- formatter exists but rejected the input: don't fall back to LSP
	end
	if res.stdout ~= input then
		local view = vim.fn.winsaveview()
		vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(res.stdout:gsub("\n$", ""), "\n", { plain = true }))
		vim.fn.winrestview(view)
	end
	return true
end

---@param buf integer?
function M.format(buf)
	buf = buf or vim.api.nvim_get_current_buf()
	local make_cmd = external[vim.bo[buf].filetype]
	if make_cmd and format_external(buf, make_cmd(vim.api.nvim_buf_get_name(buf))) then
		return
	end
	if #vim.lsp.get_clients { bufnr = buf, method = "textDocument/formatting" } > 0 then
		vim.lsp.buf.format { bufnr = buf, timeout_ms = 2000 }
	end
end

function M.setup()
	vim.api.nvim_create_autocmd("BufWritePre", {
		group = vim.api.nvim_create_augroup("user.format_on_save", { clear = true }),
		callback = function(args)
			if on_save[vim.bo[args.buf].filetype] and vim.bo[args.buf].modifiable then
				M.format(args.buf)
			end
		end,
	})
	vim.keymap.set("n", "<leader>F", M.format, { desc = "Format buffer" })
end

return M
