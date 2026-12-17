-- LSP on the builtin client: server definitions come from nvim-lspconfig's
-- lsp/*.lua, local overrides below, custom servers in <config>/lsp/*.lua.
--
-- Builtin default keymaps (`:h lsp-defaults`), so they are not remapped here:
--   K hover · grn rename · gra code action · grr references · gri implementation
--   grt type definition · grx run codelens · gO document symbols
--   <C-s> (insert) signature help · an/in incremental selection

---------------------------------------------------------------------------
-- diagnostics
---------------------------------------------------------------------------
vim.diagnostic.config {
	severity_sort = true,
	virtual_text = { spacing = 2, source = "if_many" },
	float = { source = "if_many" },
	signs = {
		text = {
			[vim.diagnostic.severity.ERROR] = "❌",
			[vim.diagnostic.severity.WARN] = "⚠️",
			[vim.diagnostic.severity.HINT] = "💡",
			[vim.diagnostic.severity.INFO] = "ℹ️",
		},
	},
}

---------------------------------------------------------------------------
-- server overrides (merged over nvim-lspconfig's defaults)
---------------------------------------------------------------------------
local lua_ls_home = vim.fs.normalize "~/.local/share/lua-language-server/bin/lua-language-server"

local overrides = {
	gopls = {
		settings = {
			gopls = {
				usePlaceholders = true,
				completeUnimported = true,
				gofumpt = true,
				staticcheck = true,
				hints = {
					assignVariableTypes = true,
					compositeLiteralFields = true,
					compositeLiteralTypes = true,
					constantValues = true,
					functionTypeParameters = true,
					parameterNames = true,
					rangeVariableTypes = true,
				},
				codelenses = {
					generate = false,
					gc_details = true,
					regenerate_cgo = true,
					tidy = true,
					upgrade_dependency = true,
					vendor = false,
				},
			},
		},
	},
	rust_analyzer = {
		settings = {
			["rust-analyzer"] = {
				cargo = { allFeatures = true },
				check = { command = "clippy" },
				procMacro = { enable = true },
				inlayHints = { lifetimeElisionHints = { enable = "always", useParameterNames = true } },
			},
		},
	},
	lua_ls = {
		-- PATH first, then the self-built copy from `make lang_lua`
		cmd = { vim.fn.executable "lua-language-server" == 1 and "lua-language-server" or lua_ls_home },
		settings = {
			Lua = {
				format = { enable = false }, -- stylua via core/format.lua
				telemetry = { enable = false },
			},
		},
		-- Neovim config / plugin: point lua_ls at the runtime (`:h lsp-lua_ls`-style setup)
		on_init = function(client)
			local root = client.workspace_folders and client.workspace_folders[1] and client.workspace_folders[1].name
			if root and (vim.uv.fs_stat(root .. "/.luarc.json") or vim.uv.fs_stat(root .. "/.luarc.jsonc")) then
				return
			end
			client.config.settings.Lua = vim.tbl_deep_extend("force", client.config.settings.Lua, {
				runtime = { version = "LuaJIT", path = { "lua/?.lua", "lua/?/init.lua" } },
				workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME } },
			})
		end,
	},
	clangd = {
		-- proto files produce include errors under clangd
		filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
	},
	intelephense = {
		init_options = {
			storagePath = vim.fn.stdpath "cache" .. "/intelephense",
			globalStoragePath = vim.fs.normalize "~/.cache/intelephense",
			licenceKey = os.getenv "INTELEPHENSE_LICENCE_KEY" or "",
		},
		settings = { intelephense = { files = { maxSize = 5000000 } } },
	},
	pyright = {
		settings = { python = { workspaceSymbols = { enabled = true } } },
	},
}

for name, cfg in pairs(overrides) do
	vim.lsp.config(name, cfg)
end

-- Servers are enabled only when their executable exists, so a fresh machine
-- starts quietly and picks a server up as soon as it is installed.
local servers = {
	"bashls",
	"clangd",
	"cssls",
	"dockerls",
	"gopls",
	"html",
	"intelephense",
	"jsonls",
	"just",
	"lua_ls",
	"marksman",
	"nomadls", -- <config>/lsp/nomadls.lua
	"pyright",
	"rust_analyzer",
	"taplo",
	"terraformls",
	"ts_ls",
	"yamlls",
}

-- nvim-lspconfig defines these with a function `cmd` (prefers <root>/node_modules/.bin,
-- falls back to PATH), so their executable cannot be read from the config
local fn_cmd_exe = {
	cssls = "vscode-css-language-server",
	html = "vscode-html-language-server",
	jsonls = "vscode-json-language-server",
	ts_ls = "typescript-language-server",
	yamlls = "yaml-language-server",
}

local available = vim.tbl_filter(function(name)
	local cmd = (vim.lsp.config[name] or {}).cmd
	local exe = type(cmd) == "table" and cmd[1] or fn_cmd_exe[name]
	-- any other function cmd (e.g. RPC over a socket) cannot be checked up front
	return exe == nil or vim.fn.executable(exe) == 1
end, servers)
vim.lsp.enable(available)

---------------------------------------------------------------------------
-- per-buffer setup
---------------------------------------------------------------------------
---@param client vim.lsp.Client
---@param buf integer
local function organize_go_imports(client, buf)
	local params = vim.lsp.util.make_range_params(0, client.offset_encoding)
	---@diagnostic disable-next-line: inject-field
	params.context = { only = { "source.organizeImports" }, diagnostics = {} }
	local res = client:request_sync("textDocument/codeAction", params, 1000, buf)
	for _, action in ipairs(res and res.result or {}) do
		if action.edit then
			vim.lsp.util.apply_workspace_edit(action.edit, client.offset_encoding)
		elseif action.command then
			client:exec_cmd(action.command, { bufnr = buf })
		end
	end
end

local sig_timers = {} ---@type table<integer, uv.uv_timer_t> debounce timers of the signature popup

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("user.lsp_attach", { clear = true }),
	callback = function(args)
		local buf = args.buf
		local client = assert(vim.lsp.get_client_by_id(args.data.client_id))

		-- virtual buffers (diffview://, fugitive://, ...) carry a filetype but no real file;
		-- servers such as gopls reject their URIs on every request
		if vim.api.nvim_buf_get_name(buf):match "^%a[%w+.-]*://" then
			vim.schedule(function()
				if vim.api.nvim_buf_is_valid(buf) and vim.lsp.buf_is_attached(buf, client.id) then
					vim.lsp.buf_detach_client(buf, client.id)
				end
			end)
			return
		end

		local map = function(mode, lhs, rhs, desc)
			vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc })
		end

		map("n", "gd", vim.lsp.buf.definition, "Go to definition")
		map("n", "gD", vim.lsp.buf.declaration, "Go to declaration")
		map("n", "<2-LeftMouse>", vim.lsp.buf.definition, "Go to definition")
		map("n", "<C-RightMouse>", "<C-o>", "Jump back")
		map("n", "<LeftMouse><RightMouse>", "<C-o>", "Jump back")
		map("n", "<F2>", vim.lsp.buf.rename, "Rename")
		map("n", "<leader>r", vim.lsp.buf.rename, "Rename")
		map({ "n", "x" }, "<leader>a", vim.lsp.buf.code_action, "Code action")
		map("n", "<leader>c", vim.lsp.codelens.run, "Run codelens")
		map("n", "<leader>D", vim.lsp.buf.type_definition, "Go to type definition")
		-- kept from the old config. `gr` waits 'timeoutlen' for the builtin grn/grr/gra/... first.
		-- `gi` shadows the builtin "insert where insert mode was last stopped"
		map("n", "gr", vim.lsp.buf.references, "References")
		map("n", "gi", vim.lsp.buf.implementation, "Go to implementation")
		map("n", "g0", vim.lsp.buf.document_symbol, "Document symbols")
		map("n", "gW", vim.lsp.buf.workspace_symbol, "Workspace symbols")
		map("n", "<leader>wa", vim.lsp.buf.add_workspace_folder, "Add workspace folder")
		map("n", "<leader>wr", vim.lsp.buf.remove_workspace_folder, "Remove workspace folder")
		map("n", "<leader>wl", function()
			vim.print(vim.lsp.buf.list_workspace_folders())
		end, "List workspace folders")
		map("n", "<leader>ih", function()
			vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = buf }, { bufnr = buf })
		end, "Toggle inlay hints")

		-- completion: builtin LSP completion as the first 'complete' source ('autocomplete' is global)
		if client:supports_method "textDocument/completion" then
			vim.lsp.completion.enable(true, client.id, buf)
			vim.bo[buf].complete = "o,.,w"
		end

		-- show the signature while typing call arguments (replaces lsp_signature.nvim):
		-- opens on the server's trigger characters, follows the cursor, closes outside the call
		local sig = client.server_capabilities.signatureHelpProvider
		if sig then
			local triggers = {}
			for _, c in ipairs(sig.triggerCharacters or {}) do
				triggers[c] = true
			end
			for _, c in ipairs(sig.retriggerCharacters or {}) do
				triggers[c] = true
			end
			local method = "textDocument/signatureHelp"
			local function float()
				local win = vim.b[buf].lsp_floating_preview
				if win and vim.api.nvim_win_is_valid(win) and vim.w[win][method] then
					return win
				end
			end
			local opts = {
				focusable = false,
				silent = true,
				anchor_bias = "above", -- keep the completion menu below free
				close_events = { "InsertLeave", "BufHidden" },
			}
			local function refresh()
				if vim.api.nvim_get_current_buf() ~= buf or vim.fn.mode() ~= "i" then
					return
				end
				vim.lsp.buf_request_all(buf, method, function(c)
					return vim.lsp.util.make_position_params(0, c.offset_encoding)
				end, function(results)
					for _, r in pairs(results) do
						if r.result and r.result.signatures and #r.result.signatures > 0 then
							vim.lsp.buf.signature_help(opts)
							return
						end
					end
					local win = float()
					if win then
						vim.api.nvim_win_close(win, true)
					end
				end)
			end
			local group = vim.api.nvim_create_augroup("user.lsp_signature." .. buf, { clear = true })
			if not sig_timers[buf] then
				sig_timers[buf] = assert(vim.uv.new_timer())
				vim.api.nvim_create_autocmd("BufWipeout", {
					buffer = buf,
					once = true,
					callback = function()
						sig_timers[buf]:close()
						sig_timers[buf] = nil
					end,
				})
			end
			local function debounced()
				sig_timers[buf]:start(100, 0, vim.schedule_wrap(refresh))
			end
			vim.api.nvim_create_autocmd("InsertCharPre", {
				group = group,
				buffer = buf,
				callback = function()
					if triggers[vim.v.char] then
						debounced()
					end
				end,
			})
			vim.api.nvim_create_autocmd("CursorMovedI", {
				group = group,
				buffer = buf,
				callback = function()
					if float() then
						debounced()
					end
				end,
			})
		end

		if client:supports_method "textDocument/inlayHint" then
			vim.lsp.inlay_hint.enable(true, { bufnr = buf })
		end

		if client:supports_method "textDocument/codeLens" then
			vim.lsp.codelens.enable(true, { bufnr = buf, client_id = client.id })
		end

		if client:supports_method "textDocument/foldingRange" then
			local win = vim.fn.bufwinid(buf)
			if win ~= -1 then
				vim.wo[win][0].foldexpr = "v:lua.vim.lsp.foldexpr()"
			end
		end

		-- highlight other references of the symbol under the cursor (replaces local-highlight.nvim)
		if client:supports_method "textDocument/documentHighlight" then
			local group = vim.api.nvim_create_augroup("user.lsp_highlight." .. buf, { clear = true })
			vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
				group = group,
				buffer = buf,
				callback = vim.lsp.buf.document_highlight,
			})
			vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufLeave" }, {
				group = group,
				buffer = buf,
				callback = vim.lsp.buf.clear_references,
			})
		end

		if client.name == "gopls" then
			vim.api.nvim_create_autocmd("BufWritePre", {
				group = vim.api.nvim_create_augroup("user.go_imports." .. buf, { clear = true }),
				buffer = buf,
				callback = function()
					organize_go_imports(client, buf)
				end,
			})
		end
	end,
})

vim.api.nvim_create_autocmd("LspDetach", {
	group = vim.api.nvim_create_augroup("user.lsp_detach", { clear = true }),
	callback = function(args)
		pcall(vim.api.nvim_del_augroup_by_name, "user.lsp_highlight." .. args.buf)
		pcall(vim.api.nvim_del_augroup_by_name, "user.lsp_signature." .. args.buf)
	end,
})

-- diagnostics list: <space>e toggles a loclist of warnings+, <space>ee lists everything
vim.keymap.set("n", "<space>e", function()
	if vim.fn.getloclist(0, { winid = 0 }).winid ~= 0 then
		vim.cmd.lclose()
		return
	end
	local opts = { severity = { min = vim.diagnostic.severity.WARN } }
	if #vim.diagnostic.get(0, opts) == 0 then
		vim.notify "no diagnostics at severity >= WARN"
		return
	end
	vim.diagnostic.setloclist(opts)
end, { desc = "Toggle diagnostics loclist" })
vim.keymap.set("n", "<space>ee", vim.diagnostic.setloclist, { desc = "All diagnostics to loclist" })

-- :LspLog / debugging: LSP_DEBUG=1 nvim
if os.getenv "LSP_DEBUG" then
	vim.lsp.log.set_level "trace"
end
