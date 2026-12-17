-- Editor options. Targets Neovim 0.13+ only.
-- Only non-default values live here; see `:options` / `:h vim-differences` for defaults.

local opt = vim.opt

-- no remote plugins are used: skip provider probing at startup
vim.g.loaded_python3_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_node_provider = 0

-- keep rust ftplugin from forcing textwidth=99 / 4-space style
vim.g.rust_recommended_style = false

-- encoding: try common CJK encodings when reading legacy files
opt.fileencodings = "ucs-bom,utf-8,gb18030,cp936,big5,euc-jp,euc-kr,latin1"
opt.fileformats = "unix,dos,mac"

-- UI
opt.number = true
opt.cursorline = true
opt.signcolumn = "yes:2" -- two columns: git signs and diagnostics do not hide each other
opt.laststatus = 2
opt.winborder = "rounded" -- border for all floats: hover, signature, diagnostics
opt.pumborder = "rounded"
opt.pummaxwidth = 80
opt.colorcolumn = "+1"
opt.textwidth = 160
opt.list = true
opt.listchars = { tab = "│ ", trail = "•", extends = "❯", precedes = "❮", nbsp = "␣", space = "⋅", eol = "↴" }
opt.wrap = false
opt.linebreak = true
opt.breakindent = true
opt.showbreak = "↪ "
opt.smoothscroll = true
opt.scrolloff = 1
opt.scrolljump = 5
opt.splitbelow = true
opt.splitright = true
opt.inccommand = "split"
opt.confirm = true
opt.mouse = "a"
opt.cmdheight = 2
opt.shortmess:append "c"

-- timing: CursorHold drives LSP document highlight and diagnostics `current_line`
opt.updatetime = 100
opt.timeoutlen = 300

-- search
opt.ignorecase = true
opt.smartcase = true
-- the builtin default is `rg --vimgrep -uu`, which also searches ignored/hidden files
if vim.fn.executable "rg" == 1 then
	opt.grepprg = "rg --vimgrep --smart-case --follow"
end

-- files. 'autoread' is on by default and, since 0.13, backed by fs watchers:
-- buffers reload as soon as an AI agent (or anything else) rewrites the file.
opt.undofile = true
opt.swapfile = false
opt.backup = true
opt.backupdir = vim.fn.stdpath "data" .. "/backup//" -- `//`: full path in the name, no collisions
vim.fn.mkdir(vim.o.backupdir, "p")

-- indentation defaults (per-filetype overrides in core/autocmds.lua)
opt.expandtab = true
opt.tabstop = 4
opt.softtabstop = 4
opt.shiftwidth = 4
opt.shiftround = true

-- folding: treesitter by default, switched to LSP foldingRange on attach
opt.foldmethod = "expr"
opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
opt.foldtext = ""
opt.foldlevelstart = 99

-- insert completion: popup as you type in every buffer (words from open buffers, like the old
-- nvim-cmp buffer source); LSP buffers add the omnifunc source in lsp.lua
opt.completeopt = { "menuone", "noselect", "popup", "fuzzy" }
opt.autocomplete = true
opt.complete = ".,w,b"

-- cmdline completion: show the popup as you type (see `:h cmdline-autocompletion`)
opt.wildmode = { "noselect:lastused", "full" }
opt.wildoptions = { "pum", "fuzzy" }
opt.wildignorecase = true

-- Vim expects a POSIX shell
if vim.o.shell:match "fish$" then
	opt.shell = "sh"
end

-- builtin statusline (file, diagnostics, LSP progress, ruler) with the git branch in front
opt.statusline = "%{get(b:, 'gitsigns_head', '') != '' ? '  ' . b:gitsigns_head . ' ' : ''}" .. vim.o.statusline

-- experimental redesigned message/cmdline UI: no more "Press ENTER" prompts
require("vim._core.ui2").enable {}
