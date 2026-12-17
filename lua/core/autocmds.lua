-- Autocommands and filetype tweaks.

local augroup = function(name)
	return vim.api.nvim_create_augroup("user." .. name, { clear = true })
end
local autocmd = vim.api.nvim_create_autocmd

vim.filetype.add {
	extension = {
		-- systemd units outside /etc/systemd (e.g. in a repo)
		automount = "systemd",
		service = "systemd",
		socket = "systemd",
		target = "systemd",
		timer = "systemd",
	},
	pattern = {
		-- nomad job files get their own filetype so only nomad-lsp attaches
		[".*%.nomad%.hcl"] = "nomad",
		[".*%.nomad"] = "nomad",
	},
}

-- only show cursorline in the focused window, and not while inserting
local cursorline = augroup "cursorline"
autocmd({ "InsertLeave", "WinEnter" }, {
	group = cursorline,
	callback = function()
		vim.wo.cursorline = true
	end,
})
autocmd({ "InsertEnter", "WinLeave" }, {
	group = cursorline,
	callback = function()
		vim.wo.cursorline = false
	end,
})

-- jump to the last known cursor position (`:h restore-cursor`)
autocmd("BufReadPost", {
	group = augroup "restore_cursor",
	callback = function(args)
		local ft = vim.bo[args.buf].filetype
		if ft == "gitcommit" or ft == "gitrebase" then
			return
		end
		local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
		if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(args.buf) then
			pcall(vim.api.nvim_win_set_cursor, 0, mark)
		end
	end,
})

-- open dependency sources read-only: reading them is fine, editing them is always a mistake
-- honour RUSTUP_HOME / CARGO_HOME / GOMODCACHE / GOPATH, same defaults on Linux and macOS
local env_dir = function(var, default)
	return vim.fs.normalize(os.getenv(var) or default)
end
local rustup, cargo = env_dir("RUSTUP_HOME", "~/.rustup"), env_dir("CARGO_HOME", "~/.cargo")
local protected = {
	rustup .. "/toolchains/",
	cargo .. "/git/",
	cargo .. "/registry/",
	env_dir("GOMODCACHE", env_dir("GOPATH", "~/go") .. "/pkg/mod") .. "/",
}
autocmd("BufReadPost", {
	group = augroup "protect_deps",
	callback = function(args)
		local path = vim.api.nvim_buf_get_name(args.buf)
		for _, prefix in ipairs(protected) do
			if vim.startswith(path, prefix) then
				vim.bo[args.buf].readonly = true
				vim.bo[args.buf].modifiable = false
				return
			end
		end
	end,
})

-- no completion popup in prompt buffers (telescope's input line), as nvim-cmp did
vim.api.nvim_create_autocmd("InsertEnter", {
	group = vim.api.nvim_create_augroup("user.prompt_nocomplete", { clear = true }),
	callback = function(args)
		if vim.bo[args.buf].buftype == "prompt" then
			vim.bo[args.buf].autocomplete = false
		end
	end,
})

-- strip trailing whitespace on save (markdown uses two trailing spaces as a hard line break)
local keep_trailing = { markdown = true, diff = true, gitcommit = true }
autocmd("BufWritePre", {
	group = augroup "trim_whitespace",
	callback = function(args)
		if keep_trailing[vim.bo[args.buf].filetype] or not vim.bo[args.buf].modifiable then
			return
		end
		local view = vim.fn.winsaveview()
		vim.cmd [[keeppatterns silent! %s/\s\+$//e]]
		vim.cmd [[keeppatterns silent! %s/\%u200b\+$//e]]
		vim.fn.winrestview(view)
	end,
})

-- per-filetype indentation
local indent = augroup "indent"
local function set_indent(patterns, width, expandtab)
	autocmd("FileType", {
		group = indent,
		pattern = patterns,
		callback = function()
			vim.bo.tabstop = width
			vim.bo.softtabstop = width
			vim.bo.shiftwidth = width
			vim.bo.expandtab = expandtab
		end,
	})
end
set_indent({ "go" }, 4, false) -- gofmt: tabs
set_indent({ "lua" }, 2, false) -- matches .stylua.toml
set_indent({ "vim", "xml", "html", "yaml", "json", "jsonc", "dockerfile", "nix", "hcl", "terraform", "nomad" }, 2, true)

autocmd("FileType", {
	group = augroup "commentstring",
	pattern = "nomad",
	callback = function()
		vim.bo.commentstring = "# %s"
	end,
})

-- prose: soft-wrap long lines, hide whitespace markers
autocmd("FileType", {
	group = augroup "prose",
	pattern = { "markdown", "text", "gitcommit" },
	callback = function()
		-- `:setlocal` semantics: vim.wo.x = (`:set`) would also change the global value and
		-- leak into every buffer opened later in this window or in a new split
		vim.wo[0][0].wrap = true
		vim.wo[0][0].list = false
	end,
})

-- indent guides from 'listchars' (replaces indent-blankline): one guide per 'shiftwidth'
local function update_indent_guides()
	local sw = vim.fn.shiftwidth()
	vim.opt_local.listchars:append { leadmultispace = "│" .. string.rep(" ", math.max(sw - 1, 0)) }
end
autocmd({ "BufWinEnter", "FileType" }, { group = augroup "indent_guides", callback = update_indent_guides })
autocmd("OptionSet", {
	group = augroup "indent_guides_opt",
	pattern = { "shiftwidth", "tabstop" },
	callback = update_indent_guides,
})

-- highlight yanked / put text
autocmd({ "TextYankPost", "TextPutPost" }, {
	group = augroup "highlight_op",
	callback = function()
		vim.hl.hl_op { higroup = "IncSearch", timeout = 150 }
	end,
})

-- cmdline completion popup as you type (`:h cmdline-autocompletion`)
autocmd("CmdlineChanged", {
	group = augroup "cmdline_complete",
	pattern = { ":", "/", "?" },
	callback = function()
		vim.fn.wildtrigger()
	end,
})
-- keep <Up>/<Down> for history while the popup is visible
vim.keymap.set("c", "<Up>", function()
	return vim.fn.wildmenumode() == 1 and "<C-e><Up>" or "<Up>"
end, { expr = true })
vim.keymap.set("c", "<Down>", function()
	return vim.fn.wildmenumode() == 1 and "<C-e><Down>" or "<Down>"
end, { expr = true })

-- new file templates: template/new.<ext>
local templates = augroup "file_template"
for _, tmpl in ipairs(vim.fn.glob(vim.fn.stdpath "config" .. "/template/new.*", false, true)) do
	autocmd("BufNewFile", {
		group = templates,
		pattern = "*." .. vim.fn.fnamemodify(tmpl, ":e"),
		callback = function()
			vim.cmd("0read " .. vim.fn.fnameescape(tmpl))
		end,
	})
end
