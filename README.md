# My Neovim Config

this repo: https://github.com/ttys3/nvim-config

Most code is written by AI agents now. This config is for what is left to do
in Neovim: **reading code, reviewing what changed, and editing config files**.
It leans on what Neovim ships and keeps a short plugin list.

* Neovim **0.13+ only** (no compatibility code for older versions)
* Linux and macOS, same config, no per-OS branches beyond tool detection

## Installation

```shell
git clone https://github.com/ttys3/nvim-config.git ~/.config/nvim
nvim   # vim.pack installs the plugins pinned in nvim-pack-lock.json, then the treesitter parsers
```

External tools: `git`, `rg`, `fd` (telescope), `tree-sitter` CLI and a C compiler
(nvim-treesitter `main` builds parsers), `pnpm` (markdown-preview), `stylua`
(Lua formatting). Language servers are enabled only when their executable is
on `PATH` (see `lua/lsp.lua`); `make lang_go`, `make lang_lua`, ... install them.
Without the `tree-sitter` CLI, startup prints one warning and highlighting falls
back to regex syntax for those filetypes.

```shell
# Fedora
sudo dnf install -y neovim git ripgrep fd-find tree-sitter-cli gcc
# macOS (Homebrew)
brew install neovim git ripgrep fd tree-sitter-cli pnpm stylua
brew install laishulu/homebrew/macism   # optional: input method switching
```

Platform notes:

* Input method switching (vim-barbaric) is enabled when `fcitx5-remote` (Linux)
  or `macism` (macOS) is found, and skipped otherwise.
* Clipboard uses the builtin providers (`wl-copy`/`xclip` on Linux, `pbcopy` on
  macOS, OSC 52 over SSH).
* `<A-i>` / `<A-j>` need the terminal to send Option as Meta on macOS
  (iTerm2: Profiles → Keys → "Esc+"; Ghostty: `macos-option-as-alt = true`;
  Terminal.app: "Use Option as Meta key").
* Dependency sources opened read-only follow `RUSTUP_HOME`, `CARGO_HOME`,
  `GOMODCACHE` / `GOPATH`, defaulting to `~/.rustup`, `~/.cargo`, `~/go/pkg/mod`.

Optional: set an intelephense licence key in your shell rc

```shell
export INTELEPHENSE_LICENCE_KEY="xxxxxx"
```

## Layout

```
init.lua            entry point
lua/core/options.lua    options (only non-defaults)
lua/core/keymaps.lua    global keymaps
lua/core/autocmds.lua   autocmds, filetypes, indent guides, cmdline completion
lua/core/format.lua     stylua / LSP formatting
lua/core/term.lua       floating terminal on :terminal
lua/plugins.lua     vim.pack plugin list + plugin setup
lua/lsp.lua         diagnostics, LSP servers and per-buffer LSP setup
lsp/nomadls.lua     custom server definition
nvim-pack-lock.json plugin revisions (commit it)
```

## Plugins

| Plugin | Why it stays |
| --- | --- |
| nvim-treesitter (`main`) | installs parsers/queries; highlighting itself is builtin |
| telescope.nvim + fzy-native | find files, live grep, git status, symbols |
| gitsigns.nvim | hunks, inline preview, blame: see what an agent changed |
| diffview.nvim | review the whole working tree diff / file history |
| gitlinker.nvim | open a permalink of the current line |
| nvim-lspconfig | server definitions for `vim.lsp.enable()` |
| markdown-preview.nvim | preview AI-written docs (mermaid included) in the browser |
| nvim-autopairs | close brackets / quotes as you type, `end` for lua blocks |
| nvim-surround | `ys` / `cs` / `ds`: add, change, delete surrounding pairs |
| vim-barbaric | switch the input method (fcitx5 / macism) back to English when leaving insert mode |
| nightfox.nvim | colorscheme (nordfox) |

Managing them (or `make pack/u`, `make pack/sync`, `make pack/clean`):

```
:packupdate             review updates, :write to apply
:packupdate ++lockfile  install the revisions from nvim-pack-lock.json
:packdel ++all          delete plugins removed from lua/plugins.lua
```

## Replaced by Neovim builtins

| Removed | Builtin replacement |
| --- | --- |
| lazy.nvim | `vim.pack` (0.12), `:packupdate` / `:packdel` (0.13) |
| nvim-cmp, cmp-*, LuaSnip, friendly-snippets, cmp-tabnine | `vim.lsp.completion` + `'autocomplete'` + `vim.snippet`; the old keys (`<Tab>`/`<CR>` accept, `<C-j>`/`<C-k>`, `<C-Space>`, `<C-d>`/`<C-u>` docs) are mapped again. Popup in every buffer (words from open buffers, LSP items first where a server is attached), not in prompt buffers; no Tabnine source |
| lsp_signature.nvim | `vim.lsp.buf.signature_help()` opened on the server's trigger characters (`(` `,`), refreshed as the cursor moves, closed outside the call (`lua/lsp.lua`); `<C-s>` on demand. No virtual-text parameter hint |
| inc-rename.nvim | `<leader>r` / `grn` / `<F2>` (rename highlights the symbol, no live preview of other occurrences) |
| Comment.nvim, nvim-ts-context-commentstring | `gc` / `gcc` (treesitter-aware), plus `gco` / `gcO` / `gcA` in `core/keymaps.lua`; no block comments (`gb`) |
| mini.bracketed | `[q ]q [b ]b [d ]d ...` default mappings |
| windline.nvim, lsp-progress.nvim | default statusline (diagnostics, LSP progress, busy) with the git branch prepended; mode is shown by 'showmode' |
| neo-tree.nvim | builtin `dir` browser (0.13, read-only, no tree sidebar): `-`, `<leader>f` toggles |
| telescope-undo.nvim | `:Undotree` (`<leader>u`) |
| FTerm.nvim | `:terminal` in a float (`lua/core/term.lua`) |
| indent-blankline.nvim | `'listchars'` `leadmultispace` guides (not drawn on blank lines) |
| local-highlight.nvim | LSP `documentHighlight` on `CursorHold` (only in buffers with an LSP server) |
| vim-markdown | builtin markdown treesitter highlighting |
| formatter.nvim | `lua/core/format.lua` (stylua) + `vim.lsp.buf.format` |
| alpha-nvim | `<leader>o` recent files |
| rustaceanvim | `rust_analyzer` from nvim-lspconfig |
| custom gomod ftdetect/syntax | builtin `gomod` filetype |

Dropped (no builtin equivalent; coding-oriented or cosmetic): neoscroll.nvim (scroll animation), nvim-dap and friends,
nvim-spectre, hop.nvim, vim-easy-align, vim-repeat (nvim-surround repeats with `.` on its own),
nvim-lint, crates.nvim, vim-gomodifytags, vim-go-impl,
nvim-colorizer, nvim-miniyank, clipboard-image, todo-comments, nvim-bqf,
vala.vim, ron.vim, sainnhe/edge.

## Keymaps

Leader is `<Space>`. Builtin LSP defaults are kept: `K`, `grn`, `gra`, `grr`,
`gri`, `grt`, `grx`, `gO`, `<C-s>`, visual `an`/`in` (incremental selection); multicursor: `Q`, `<C-LeftMouse>`.
The old LSP keys are kept too: `gr` (waits 'timeoutlen' for `grn`/`grr`/...), `gi`, `g0`, `gW`, `<leader>D`, `<leader>c`, `<leader>r`, `<leader>wa`/`wr`/`wl`.

| Key | Action |
| --- | --- |
| `<Tab>` (insert) | accept completion (first item if none selected); else next snippet placeholder |
| `<C-j>` / `<C-k>` (insert) | next / previous completion item |
| `<CR>` (insert) | accept completion (first item if none selected), otherwise newline |
| `<C-Space>` / `<C-d>` `<C-u>` (insert) | trigger completion / scroll its documentation |
| `gco` / `gcO` / `gcA` | add comment below / above / at end of line |
| `<leader><leader>` | find files |
| `<leader>g` / `<leader>*` | live grep / grep word under cursor |
| `<leader>b` / `<leader>o` | buffers / recent files |
| `<leader>G` | changed files (git status) |
| `<leader>t` / `<leader>T` | document / workspace symbols |
| `<leader>d` / `<space>e` | buffer diagnostics picker / toggle loclist (warn+) |
| `<leader>V` / `<leader>H` | diffview: working tree / file history |
| `]h` `[h` / `<leader>hp` / `<leader>hb` | next/prev hunk / preview hunk / blame line |
| `<leader>gy` | open git permalink |
| `-` / `<leader>f` | parent directory / current file's directory |
| `<leader>u` | undo tree |
| `gd` / `gD` / `<2-LeftMouse>` | definition / declaration / definition |
| `<leader>a` / `<F2>` `<leader>r` | code action / rename |
| `<leader>F` | format buffer (on save only for go, rust, lua) |
| `<leader>ih` | toggle inlay hints |
| `<leader>md` / `<M-s>` | markdown preview / stop |
| `<A-i>` / `<A-j>` | floating shell / gitui |
| `<leader>cp` | copy relative file path |
| `<leader>y` / `<leader>p` | yank to / paste from system clipboard |

## Build Neovim from source

```
make nvim
```
