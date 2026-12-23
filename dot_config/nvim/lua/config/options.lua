-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here
vim.opt.termguicolors = true
vim.g.colorscheme = "monokai"

local opt = vim.opt

opt.autowrite = true -- Enable auto write

-- ==========================================================================================================================
vim.o.clipboard = "unnamedplus"

local function paste()
  return {
    vim.fn.split(vim.fn.getreg(""), "\n"),
    vim.fn.getregtype(""),
  }
end

vim.g.clipboard = {
  name = "OSC 52",
  copy = {
    ["+"] = require("vim.ui.clipboard.osc52").copy("+"),
    ["*"] = require("vim.ui.clipboard.osc52").copy("*"),
  },
  paste = {
    ["+"] = paste,
    ["*"] = paste,
  },
}

-- ==========================================================================================================================

-- Sets how neovim will display certain whitespace characters in the editor.
--  See `:help 'list'`
--  and `:help 'listchars'`
vim.opt.list = true
vim.opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }

-- ======== cuda ========

-- ======== cuda ========
-- Set filetype for CUDA files
vim.filetype.add({
  extension = {
    cu = "cuda",
    cuh = "cuda",
  },
})

vim.api.nvim_create_autocmd({ "BufNewFile", "BufRead" }, {
  pattern = { "*.cu", "*.cuh" },
  callback = function(ev)
    vim.opt_local.commentstring = "// %s"
    -- Disable diagnostics for CUDA files to prevent AST errors
    vim.diagnostic.enable(false, { bufnr = ev.buf })
  end,
})

-- -- set the default filetype for cuda files to cuda
-- vim.filetype.add({
--   extension = {
--     cu = "cpp",
--     cuh = "cpp",
--   },
-- })
-- --
-- -- Set global commentstring for cpp, cu, and cuh file types
-- vim.cmd([[
--   autocmd FileType cpp,cu,cuh setlocal commentstring=//\ %s
-- ]])

-- Line wrapping settings
vim.opt.wrap = true          -- Enable line wrap
vim.opt.linebreak = true     -- Wrap at words, not characters
vim.opt.breakindent = true   -- Maintain indent on wrapped lines
