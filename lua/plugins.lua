-- Plugins, managed by the builtin `vim.pack` (`:h vim.pack`).
--
--   :packupdate        review and apply updates (confirm with :write)
--   :packdel ++all     delete plugins no longer listed here
--   nvim-pack-lock.json pins revisions; commit it.
--
-- Scope: reading code, reviewing changes, editing config files. Anything that
-- Neovim now ships (comments, completion, snippets, file browser, undotree,
-- statusline, LSP UI, unimpaired-style mappings, ...) is not duplicated here.

local gh = function(repo)
	return "https://github.com/" .. repo
end

-- build hooks must be registered before vim.pack.add() so they also run on first install
vim.api.nvim_create_autocmd("PackChanged", {
	group = vim.api.nvim_create_augroup("user.pack_hooks", { clear = true }),
	callback = function(ev)
		local name, kind = ev.data.spec.name, ev.data.kind
		if kind ~= "install" and kind ~= "update" then
			return
		end
		-- headless (`make pack/q`) quits right after the update: finish the build first
		local headless = #vim.api.nvim_list_uis() == 0
		if name == "markdown-preview.nvim" then
			-- node deps via pnpm, otherwise the plugin's prebuilt binary (needs curl or wget)
			local app = ev.data.path .. "/app"
			local cmd = { "pnpm", "install" }
			if vim.fn.executable "pnpm" == 0 then
				local version = vim.json.decode(table.concat(vim.fn.readfile(ev.data.path .. "/package.json"), "\n")).version
				cmd = { "bash", "./install.sh", "v" .. version }
			end
			local job = vim.system(cmd, { cwd = app }, function(res)
				if res.code ~= 0 then
					vim.schedule(function()
						vim.notify(("markdown-preview: `%s` failed in %s:\n%s"):format(table.concat(cmd, " "), app, vim.trim(res.stderr or "")), vim.log.levels.ERROR)
					end)
				end
			end)
			if headless then
				job:wait()
			end
		elseif name == "nvim-treesitter" and kind == "update" then
			if not ev.data.active then
				vim.cmd.packadd "nvim-treesitter"
			end
			local task = require("nvim-treesitter").update({}, { summary = true })
			if headless then
				task:wait(300000)
			end
		end
	end,
})

local specs = {
	gh "EdenEast/nightfox.nvim",
	{ src = gh "nvim-treesitter/nvim-treesitter", version = "main" },
	gh "nvim-lua/plenary.nvim",
	gh "nvim-tree/nvim-web-devicons",
	gh "nvim-telescope/telescope.nvim",
	gh "nvim-telescope/telescope-fzy-native.nvim",
	gh "neovim/nvim-lspconfig",
	gh "lewis6991/gitsigns.nvim",
	gh "sindrets/diffview.nvim",
	gh "ruifm/gitlinker.nvim",
	gh "iamcco/markdown-preview.nvim",
	gh "windwp/nvim-autopairs",
	gh "kylechui/nvim-surround",
}
-- input method: back to the Normal-mode input source when leaving insert mode.
-- Linux: fcitx5. macOS: macism (`brew install laishulu/homebrew/macism`); barbaric
-- detects it and uses the input source active at startup as the Normal-mode one.
local ime = vim.fn.executable "fcitx5-remote" == 1 and "fcitx" or vim.fn.executable "macism" == 1 and "macism" or nil
if ime then
	table.insert(specs, gh "rlue/vim-barbaric")
	vim.g.barbaric_ime = ime
	vim.g.barbaric_scope = "buffer"
	if ime == "fcitx" then
		vim.g.barbaric_default = 0
		vim.g.barbaric_fcitx_cmd = "fcitx5-remote"
	end
end

vim.pack.add(specs, { confirm = false })

---------------------------------------------------------------------------
-- editing: bracket pairs, surround (ys / cs / ds)
---------------------------------------------------------------------------
local npairs = require "nvim-autopairs"
-- <CR> is mapped in core/keymaps.lua (completion accept first, then autopairs_cr)
npairs.setup { check_ts = true, map_cr = false }
npairs.add_rules(require "nvim-autopairs.rules.endwise-lua")
require("nvim-surround").setup {}

-- builtin optional packages
vim.cmd.packadd "nvim.undotree"
vim.cmd.packadd "nvim.difftool"

---------------------------------------------------------------------------
-- colorscheme
---------------------------------------------------------------------------
require("nightfox").setup {
	options = { styles = { comments = "italic" } },
}
vim.cmd.colorscheme "nordfox"

---------------------------------------------------------------------------
-- treesitter: nvim-treesitter (main) only installs parsers/queries;
-- highlighting, folding and injections are Neovim's own.
---------------------------------------------------------------------------
local ts_parsers = {
	"bash",
	"css",
	"dockerfile",
	"go",
	"gomod",
	"gosum",
	"hcl",
	"html",
	"javascript",
	"json",
	"just",
	"make",
	"php",
	"proto",
	"python",
	"rust",
	"sql",
	"terraform",
	"toml",
	"tsx",
	"typescript",
	"yaml",
	-- c, lua, vim, vimdoc, query, markdown, markdown_inline, diff ship with Neovim
}
-- building parsers needs the tree-sitter CLI and a C compiler (`brew install tree-sitter-cli`
-- on macOS); without them, say so once instead of failing for every parser
do
	local installed = require("nvim-treesitter").get_installed()
	local missing = vim.tbl_filter(function(lang)
		return not vim.list_contains(installed, lang)
	end, ts_parsers)
	if #missing > 0 then
		if vim.fn.executable "tree-sitter" == 1 then
			require("nvim-treesitter").install(missing) -- async
		else
			vim.notify(("treesitter: %d parsers not installed, `tree-sitter` CLI not found"):format(#missing), vim.log.levels.WARN)
		end
	end
end
vim.treesitter.language.register("hcl", "nomad")

vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("user.treesitter", { clear = true }),
	callback = function(args)
		if not pcall(vim.treesitter.start, args.buf) then
			return -- no parser for this filetype: keep regex syntax
		end
		-- treesitter indent only where an indents query exists. nvim-treesitter ships queries only
		-- for parsers it installs, so the bundled ones (lua, c, vim, markdown, ...) have none and
		-- would indent every new line to column 0; they keep the filetype's indent script
		local lang = vim.treesitter.language.get_lang(vim.bo[args.buf].filetype)
		if lang and #vim.treesitter.query.get_files(lang, "indents") > 0 then
			vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
		end
	end,
})

---------------------------------------------------------------------------
-- telescope: finding and reading
---------------------------------------------------------------------------
-- configured on first use: requiring telescope costs ~10ms of startup
local telescope_ready = false
local function picker(name, opts)
	return function()
		if not telescope_ready then
			local telescope, actions = require "telescope", require "telescope.actions"
			telescope.setup {
				defaults = {
					sorting_strategy = "ascending",
					layout_config = { prompt_position = "top" },
					mappings = {
						i = {
							["<C-j>"] = actions.move_selection_next,
							["<C-k>"] = actions.move_selection_previous,
						},
					},
				},
				pickers = {
					find_files = { prompt_prefix = "🔍 ", hidden = true, file_ignore_patterns = { "^%.git/" } },
					buffers = { ignore_current_buffer = true, sort_mru = true },
				},
			}
			telescope.load_extension "fzy_native"
			telescope_ready = true
		end
		require("telescope.builtin")[name](opts)
	end
end

do
	local map = vim.keymap.set
	map("n", "<leader><leader>", picker "find_files", { desc = "Find files" })
	map("n", "<leader>g", picker "live_grep", { desc = "Live grep" })
	map("n", "<leader>*", picker "grep_string", { desc = "Grep word under cursor" })
	map("n", "<leader>b", picker "buffers", { desc = "Buffers" })
	map("n", "<leader>o", picker "oldfiles", { desc = "Recent files" })
	map("n", "<leader>G", picker "git_status", { desc = "Changed files (git status)" })
	map("n", "<leader>t", picker "lsp_document_symbols", { desc = "Document symbols" })
	map("n", "<leader>T", picker "lsp_dynamic_workspace_symbols", { desc = "Workspace symbols" })
	map("n", "<leader>d", picker("diagnostics", { bufnr = 0 }), { desc = "Buffer diagnostics" })
	map("n", "<leader>fh", picker "help_tags", { desc = "Help tags" })
	map("n", "<leader>'", picker "resume", { desc = "Resume last picker" })
end

---------------------------------------------------------------------------
-- git: see what changed (and who changed it)
---------------------------------------------------------------------------
require("gitsigns").setup {
	signs = {
		add = { text = "┃" },
		change = { text = "┃" },
		delete = { text = "_" },
		topdelete = { text = "‾" },
		changedelete = { text = "~" },
		untracked = { text = "┆" },
	},
	on_attach = function(buf)
		local gs = require "gitsigns"
		local map = function(lhs, rhs, desc)
			vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc })
		end
		map("]h", function()
			gs.nav_hunk "next"
		end, "Next hunk")
		map("[h", function()
			gs.nav_hunk "prev"
		end, "Previous hunk")
		map("<leader>hp", gs.preview_hunk_inline, "Preview hunk")
		map("<leader>hr", gs.reset_hunk, "Reset hunk")
		map("<leader>hb", function()
			gs.blame_line { full = true }
		end, "Blame line")
		map("<leader>hB", gs.blame, "Blame buffer")
	end,
}

-- diffview: default config, commands are defined by its plugin/ script
vim.keymap.set("n", "<leader>V", "<cmd>DiffviewOpen<cr>", { desc = "Review working tree changes" })
vim.keymap.set("n", "<leader>H", "<cmd>DiffviewFileHistory %<cr>", { desc = "File history" })

require("gitlinker").setup {
	callbacks = {
		["gitlab.gnome.org"] = require("gitlinker.hosts").get_gitlab_type_url,
		["code.pterclub.com"] = require("gitlinker.hosts").get_gitea_type_url,
	},
	opts = {
		action_callback = require("gitlinker.actions").open_in_browser,
		print_url = true,
	},
	mappings = "<leader>gy",
}

---------------------------------------------------------------------------
-- markdown: AI writes a lot of it, preview it in the browser (mermaid included)
---------------------------------------------------------------------------
vim.g.mkdp_auto_close = 0
vim.g.mkdp_preview_options = { maid = { theme = "neutral" } }
vim.keymap.set("n", "<leader>md", "<Plug>MarkdownPreview", { desc = "Markdown preview" })
vim.keymap.set("n", "<leader>mt", "<Plug>MarkdownPreviewToggle", { desc = "Toggle markdown preview" })
vim.keymap.set("n", "<M-s>", "<Plug>MarkdownPreviewStop", { desc = "Stop markdown preview" })

require("core.term").setup()
