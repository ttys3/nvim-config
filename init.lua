-- Neovim config for reading code, reviewing changes and editing config files.
-- Targets the latest Neovim (0.13+) only.

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

require "core.options"
require "core.keymaps"
require "core.autocmds"
require "plugins"
require "lsp"
require("core.format").setup()
